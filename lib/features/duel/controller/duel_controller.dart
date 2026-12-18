import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/auth/tinygrail_auth_repository.dart';
import 'package:magrail_app/core/network/api_exception.dart';
import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/core/storage/app_preferences.dart';
import 'package:magrail_app/core/utils/user_error_message.dart';
import 'package:magrail_app/features/duel/model/duel_state.dart';
import 'package:magrail_app/features/duel/repository/duel_local_progress.dart';
import 'package:magrail_app/features/duel/repository/duel_repository.dart';
import 'package:magrail_app/features/user/model/user_assets_fetch_result.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

part 'duel_controller_battle.dart';

/// 按服务端状态完成对战，达到领奖条件后立即领取
class DuelController extends ChangeNotifier {
  /// 创建与当前弹窗同生命周期的对战控制器
  ///
  /// [repository] 正式对战接口
  /// [userRepository] 当前账号资产和余额
  /// [auth] 当前授权会话
  /// [preferences] 对战恢复记录
  DuelController(
    this.repository,
    this.userRepository,
    this.auth,
    this.preferences,
  );

  /// 单份对战票费用
  static const ticketPrice = 1000;

  /// 单份对战票的奖励股数上限
  static const sharesPerTicket = 200;

  /// 正式对战接口
  final DuelRepository repository;

  /// 当前账户资产和余额
  final UserRepository userRepository;

  /// 当前 Tinygrail 授权仓库
  final TinygrailAuthRepository auth;

  /// 对战恢复记录的本地存储
  final AppPreferences preferences;
  final _reads = CancelToken();
  DuelLocalProgress? _local;
  int? _generation;
  bool _closed = false;
  bool _resume = false;
  Future<void> _operation = Future.value();

  /// 最近成功读取的大厅
  DuelLobby? lobby;

  /// 当前服务端对局
  DuelSeat? seat;

  /// 确认购票时使用的账户余额
  double? balance;

  /// 当前应展示的结算回执
  DuelReceipt? result;

  /// 免费局或主动挑战的结果文案
  String? freeResult;

  /// 刚结束的免费对局是否为主动挑战
  bool freeChallenge = false;

  /// 免费对局结束后是否可以购买新票
  bool canContinueAfterFree = false;

  /// 当前回执是否来自进入弹窗前已有的票
  bool completedExisting = true;

  /// 当前流程的错误提示
  String? problem;

  /// 购票被拒后展示在新确认框中的原因
  String? purchaseNotice;

  /// 当前会话是否需要重新授权
  bool needsAuthorization = false;

  /// 是否应重新读取当前进度
  bool needsCheck = false;

  /// 是否正在处理确认框操作
  bool busy = false;

  /// 是否正在开局或推进回合，决定能否关闭确认框
  bool battling = false;

  /// 当前加载文案
  String stage = '正在读取对战状态';

  /// 代打期间正在处理的局数和回合
  ({int game, int round})? turn;

  /// 弹窗关闭后等待已发出的写操作结束，避免同一时间重复打开对战
  Future<void> get activeOperation => _operation;

  /// 当前授权会话编号
  int? get generation => _generation;

  /// 当前账号的对战恢复记录
  DuelLocalProgress get local => _local!;

  /// 当前授权仍与弹窗加载账户一致
  bool get isSessionCurrent =>
      _generation != null && auth.isSessionGenerationCurrent(_generation!);

  /// 根据余额和剩余额度计算可确认的最大倍率
  int get maximumMultiplier => math
      .min(lobby?.remaining ?? 0, (balance ?? 0) ~/ ticketPrice)
      .clamp(0, 3)
      .toInt();

  /// 当前是否允许购买新票
  bool get canPurchase =>
      seat?.phase == DuelPhase.idle && _allowsPurchase(lobby);

  /// 首次读取大厅，或从异常状态核对最新进度
  ///
  /// [resume] 是否继续此前已由用户确认的对战
  /// [showLastReceipt] 空闲时是否展示尚未查看的回执
  Future<void> load({bool resume = false, bool showLastReceipt = true}) =>
      _run(() async {
        _showStage(resume ? '正在核对进度' : '正在读取对战状态');
        _resume = resume && _resume;
        final hasSession = await auth.hasSession();
        final generation = auth.captureSessionGeneration();
        if (!hasSession || generation == null) throw const _DuelAuthorization();
        if (_generation != null && _generation != generation) {
          throw const _DuelAuthorization();
        }
        _generation = generation;
        final recoveringTicket = _resume ? local.claimTicket : null;
        final oldFree =
            _resume && seat?.units == 0 && seat?.phase == DuelPhase.playing
            ? seat?.game
            : null;
        await _load(
          allowBalance: oldFree == null,
          showLastReceipt: showLastReceipt && oldFree == null,
        );
        if (oldFree?.id != null &&
            seat?.phase == DuelPhase.idle &&
            problem == null) {
          await _recoverFreeResult(oldFree!);
          return;
        }
        final sameDuel = recoveringTicket != null
            ? recoveringTicket == seat?.ticket
            : oldFree?.id != null &&
                  seat?.ticket == null &&
                  oldFree!.id == seat?.game?.id;
        if (sameDuel &&
            result == null &&
            problem == null &&
            _canAdvance(seat!.phase)) {
          await _drive();
        }
      }, mutation: resume);

  /// 使用用户已确认的倍率购票并开始对战
  ///
  /// [multiplier] 确认框里展示的倍率
  Future<void> start(int multiplier) => _run(() async {
    if (!canPurchase || multiplier <= 0 || multiplier > maximumMultiplier) {
      return;
    }
    completedExisting = false;
    purchaseNotice = null;
    _resume = true;
    final previous = seat!;
    _showStage('正在开局', inBattle: true);
    local.purchaseRevision = previous.revision;
    local.purchaseReceipt = previous.receipt?.ticket;
    try {
      await local.save();
    } catch (_) {
      local.purchaseRevision = null;
      local.purchaseReceipt = null;
      rethrow;
    }
    if (_closed || !isSessionCurrent) {
      await _clearPurchaseMarker();
      _requireSession();
    }
    try {
      await _start(multiplier, lobby!.hero);
    } on DuelRejected catch (error) {
      await _recoverRejectedPurchase(error);
      return;
    } on ApiException catch (error) {
      if (_isAuthorizationError(error)) await _clearPurchaseMarker();
      rethrow;
    }
    if (seat!.ticket == null ||
        seat!.ticket == previous.ticket ||
        seat!.units != multiplier) {
      throw const FormatException('暂时无法确认本次开局');
    }
    local.claimTicket = seat!.ticket;
    local.claimMatch = null;
    await _clearPurchaseMarker();
    unawaited(_syncBalance());
    await _drive();
  }, mutation: true);

  /// 接手已有对局，或领取已经待领取的奖励
  Future<void> continueExisting() => _run(() async {
    completedExisting = true;
    _resume = true;
    if (seat?.ticket case final ticket? when local.claimTicket != ticket) {
      local.claimTicket = ticket;
      local.claimMatch = null;
      await local.save();
    }
    await _drive();
  }, mutation: true);

  /// 检查旧局结束后是否仍有付费额度及余额
  Future<bool> checkNextPaid() async {
    if (_closed || !isSessionCurrent) return false;
    try {
      final values = await Future.wait<Object>([
        repository.lobby(_generation!, _reads),
        userRepository.fetchUserAssets(),
      ]);
      final next = values[0] as DuelLobby;
      final assets = values[1] as UserAssetsFetchResult;
      final profile = assets.profile;
      return !_closed &&
          isSessionCurrent &&
          next.owner == lobby?.owner &&
          next.seat.phase == DuelPhase.idle &&
          _allowsPurchase(next) &&
          profile?.userId == next.owner &&
          (profile?.balance ?? 0) >= ticketPrice;
    } catch (_) {
      return false;
    }
  }

  /// 记录用户已查看回执
  ///
  /// [receipt] 已经展示的同账号回执
  Future<void> acknowledge(DuelReceipt receipt) async {
    local.seenReceipt = receipt.ticket;
    if (_matchesClaim(receipt)) local.claimTicket = local.claimMatch = null;
    await local.save();
  }

  /// 取消只读查询并停止继续提交后续回合
  void close() {
    _closed = true;
    _reads.cancel();
  }

  /// 阻止重复执行并为失败的对战提供恢复入口
  ///
  /// [action] 要执行的完整操作流程
  /// [mutation] 流程是否可能提交对战操作
  Future<void> _run(Future<void> Function() action, {bool mutation = false}) {
    if (busy || _closed) return Future.value();
    final future = _execute(action, mutation);
    if (mutation) _operation = future;
    return future;
  }

  /// 统一更新按钮状态并保留授权检查
  ///
  /// [action] 要执行的完整操作流程
  /// [mutation] 流程是否可能提交对战操作
  Future<void> _execute(Future<void> Function() action, bool mutation) async {
    busy = true;
    problem = null;
    needsCheck = false;
    needsAuthorization = false;
    _emit();
    try {
      await action();
    } catch (error) {
      if (_closed) return;
      needsAuthorization =
          error is _DuelAuthorization ||
          (_generation != null && !isSessionCurrent) ||
          (error is ApiException &&
              (error.kind == ApiExceptionKind.sessionChanged ||
                  _isAuthorizationError(error)));
      needsCheck = mutation && !needsAuthorization;
      problem = switch (error) {
        DuelRejected(:final message) => message,
        FormatException(:final message) => message,
        _ => resolveUserErrorMessage(error, fallback: '暂时无法读取对战状态'),
      };
    } finally {
      busy = false;
      battling = false;
      turn = null;
      _emit();
    }
  }

  /// 通过大厅恢复服务端状态，需要新票时才读取余额
  ///
  /// [allowBalance] 当前流程是否需要展示付费确认
  /// [showLastReceipt] 空闲时是否展示尚未查看的回执
  Future<void> _load({
    required bool allowBalance,
    bool showLastReceipt = true,
  }) async {
    _requireSession();
    final next = await repository.lobby(_generation!, _reads);
    _requireSession();
    if (lobby != null && lobby!.owner != next.owner) {
      throw const _DuelAuthorization();
    }
    lobby = next;
    seat = next.seat;
    _local ??= DuelLocalProgress(preferences, next.owner);
    result = null;
    freeResult = null;
    canContinueAfterFree = false;
    final nextSeat = next.seat;
    final latest = nextSeat.receipt;
    if (local.purchaseRevision != null) {
      final recovered =
          nextSeat.ticket != null ||
          (latest != null &&
              latest.ticket != local.purchaseReceipt &&
              nextSeat.revision > local.purchaseRevision!);
      if (recovered) {
        if (nextSeat.ticket != null) {
          local.claimTicket = nextSeat.ticket;
          local.claimMatch = null;
        }
        await _clearPurchaseMarker();
      } else {
        problem = '仍在等待服务端确认上次开局';
        needsCheck = true;
        return;
      }
    }

    if (showLastReceipt &&
        nextSeat.phase == DuelPhase.idle &&
        latest != null &&
        latest.ticket != local.seenReceipt &&
        (local.claimTicket == null || _matchesClaim(latest))) {
      result = latest;
      unawaited(_syncBalance());
      return;
    }
    if (nextSeat.phase == DuelPhase.idle &&
        local.claimTicket != null &&
        (latest == null || !_matchesClaim(latest))) {
      // 新回执可能已被其他端的后续对局覆盖
      local.claimTicket = local.claimMatch = null;
      if (latest != null) local.seenReceipt = latest.ticket;
      await local.save();
      problem = '暂时无法读取本次结算回执';
      needsCheck = true;
      return;
    }

    if (allowBalance &&
        nextSeat.phase == DuelPhase.idle &&
        _allowsPurchase(next)) {
      final assets = await userRepository.fetchUserAssets();
      _requireSession();
      if (assets.status == UserAssetsFetchStatus.authExpired) {
        throw const _DuelAuthorization();
      }
      final profile = assets.profile;
      if (profile == null ||
          profile.userId != next.owner ||
          !profile.balance.isFinite) {
        throw DuelRejected(assets.message ?? '暂时无法读取余额');
      }
      balance = profile.balance.toDouble();
    }
  }

  /// 明确拒绝后读取最新大厅，按新的余额和额度重新确认
  ///
  /// [error] 服务端返回的拒绝原因
  Future<void> _recoverRejectedPurchase(DuelRejected error) async {
    _showStage('正在核对进度');
    await _clearPurchaseMarker();
    await _load(allowBalance: true);
    if (problem == null &&
        seat?.phase == DuelPhase.idle &&
        result == null &&
        maximumMultiplier > 0) {
      purchaseNotice = error.message;
    }
  }

  /// 判断回执是否属于正在恢复的票及最后一次对局
  ///
  /// [receipt] 大厅或领奖返回的回执
  bool _matchesClaim(DuelReceipt receipt) =>
      receipt.ticket == local.claimTicket &&
      (local.claimMatch == null ||
          receipt.match == local.claimMatch ||
          receipt.isRefund);

  /// 提交对战请求并再次检查授权归属
  ///
  /// [operation] 对战接口操作名
  /// [data] 当前操作参数
  Future<Map<String, Object?>> _send(
    String operation,
    Map<String, Object?> data,
  ) async {
    _requireSession();
    final value = await repository.send(
      operation,
      lobby!,
      seat!,
      _generation!,
      data: data,
    );
    _requireSession();
    return value;
  }

  /// 使用服务端返回的状态推进当前对局
  ///
  /// [value] 对战操作的响应 Value
  void _applySeat(Map<String, Object?> value) {
    final json = TinygrailResponseParser.asObjectMap(value['state']);
    if (json == null) throw const FormatException('对战响应缺少进度');
    seat = DuelSeat.fromJson(json);
  }

  /// 清除已经确认的开局记录
  Future<void> _clearPurchaseMarker() async {
    local.purchaseRevision = null;
    local.purchaseReceipt = null;
    await local.save();
  }

  /// 在购票或领奖后异步更新当前账户余额
  Future<void> _syncBalance() async {
    if (!isSessionCurrent) return;
    try {
      await userRepository.fetchUserAssets();
    } catch (_) {
      // 资产刷新失败不影响已收到的对战结果
    }
  }

  /// 判断当前阶段是否可从用户已确认的流程继续
  ///
  /// [phase] 服务端返回的阶段
  bool _canAdvance(DuelPhase phase) =>
      phase == DuelPhase.playing ||
      phase == DuelPhase.pending ||
      (phase == DuelPhase.retry && lobby?.accepting == true);

  /// 判断服务端是否允许购买新票
  ///
  /// [value] 最新大厅信息，可为空
  bool _allowsPurchase(DuelLobby? value) =>
      value != null &&
      value.paid &&
      value.selling &&
      value.accepting &&
      value.remaining > 0;

  /// 判断服务端是否明确拒绝当前授权
  ///
  /// [error] 请求返回的 HTTP 异常
  bool _isAuthorizationError(ApiException error) => switch (error.statusCode) {
    302 || 401 || 403 => true,
    _ => false,
  };

  /// 检查弹窗和授权会话仍可用
  void _requireSession() {
    if (_closed || !isSessionCurrent) throw const _DuelAuthorization();
  }

  /// 更新按钮阶段和防关闭状态
  ///
  /// [label] 当前加载文案
  /// [inBattle] 是否正在开局或推进回合
  /// [round] 当前局数和回合，可为空
  void _showStage(
    String label, {
    bool inBattle = false,
    ({int game, int round})? round,
  }) {
    stage = label;
    battling = inBattle;
    turn = round;
    _emit();
  }

  /// 只在弹窗仍打开时更新界面
  void _emit() {
    if (!_closed) notifyListeners();
  }
}

/// 表示授权过期、切换或已关闭对战
class _DuelAuthorization implements Exception {
  const _DuelAuthorization();
}
