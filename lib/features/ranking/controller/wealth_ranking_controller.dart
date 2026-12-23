import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/network/api_exception.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';
import 'package:magrail_app/features/ranking/repository/ranking_repository.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

/// 玩家概览抽屉使用的单一快照数据
final class WealthOverviewData {
  /// 创建玩家概览快照数据
  ///
  /// [player] 玩家概览条目
  /// [updated] 所属服务端快照时间
  /// [isSelf] 是否属于当前登录本人
  /// [funds] 本人冻结资金分项，仅本人且同快照存在时有值
  /// [sessionGeneration] 本人快照对应的授权会话编号，公开数据可为空
  const WealthOverviewData({
    required this.player,
    required this.updated,
    required this.isSelf,
    required this.funds,
    required this.sessionGeneration,
  });

  /// 玩家概览条目
  final WealthPlayerEntry player;

  /// 所属服务端快照时间
  final String updated;

  /// 是否属于当前登录本人
  final bool isSelf;

  /// 本人冻结资金分项，仅本人且同快照存在时有值
  final WealthFunds? funds;

  /// 本人快照对应的授权会话编号，公开数据可为空
  final int? sessionGeneration;
}

/// 单榜缓存与请求状态
final class _WealthBoardSlot {
  WealthBoardSnapshot? snapshot;
  bool isLoading = false;
  bool isRefreshing = false;
  String? errorMessage;
  int activeRequestId = 0;
  CancelToken? cancelToken;
  Future<String?>? activeFuture;
}

/// 番市首富双榜与本人概览状态控制器
class WealthRankingController extends ChangeNotifier {
  /// 创建番市首富状态控制器
  ///
  /// [repository] 排行榜仓库
  /// [userRepository] 用户仓库，用于监听登录会话边界与核对账号归属
  WealthRankingController({
    required this._repository,
    required this._userRepository,
  }) {
    _lastSessionGeneration = _userRepository
        .captureCurrentUserSessionGeneration();
    _userRepository.currentUserSessionChanges.addListener(_handleSessionChange);
  }

  final RankingRepository _repository;
  final UserRepository _userRepository;
  final Map<WealthSortMode, _WealthBoardSlot> _slots = {
    WealthSortMode.assets: _WealthBoardSlot(),
    WealthSortMode.dividend: _WealthBoardSlot(),
  };

  WealthBoardSnapshot? _ownOverviewSnapshot;
  bool _isRefreshingOverview = false;
  int _ownOverviewRequestId = 0;
  CancelToken? _ownOverviewCancelToken;
  int? _lastSessionGeneration;
  bool _hasInitialized = false;
  bool _isDisposed = false;

  /// 读取指定榜单的快照，可为空
  ///
  /// [mode] 目标榜单
  WealthBoardSnapshot? snapshotFor(WealthSortMode mode) =>
      _slots[mode]!.snapshot;

  /// 判断指定榜单是否正在首屏加载且尚无缓存
  ///
  /// [mode] 目标榜单
  bool isInitialLoadingFor(WealthSortMode mode) {
    final slot = _slots[mode]!;
    return slot.isLoading && slot.snapshot == null;
  }

  /// 读取指定榜单首屏加载失败文案，有缓存时不返回
  ///
  /// [mode] 目标榜单
  String? initialErrorMessageFor(WealthSortMode mode) {
    final slot = _slots[mode]!;
    return slot.snapshot == null ? slot.errorMessage : null;
  }

  /// 是否正在单独刷新本人概览
  bool get isRefreshingOverview => _isRefreshingOverview;

  /// 当前是否存在可用登录会话
  bool get isSignedIn =>
      _userRepository.captureCurrentUserSessionGeneration() != null;

  /// 读取当前登录会话的本人概览，优先使用指定榜单的快照
  ///
  /// [mode] 本人概览优先使用的榜单
  WealthOverviewData? ownOverviewFor(WealthSortMode mode) {
    final currentGeneration = _userRepository
        .captureCurrentUserSessionGeneration();
    if (currentGeneration == null) {
      return null;
    }

    final boardSnapshot = _slots[mode]!.snapshot;
    final dedicated = _ownOverviewSnapshot;

    // 若主动刷新过较新的本人快照且会话一致，优先使用独立本人快照
    if (dedicated != null &&
        dedicated.sessionGeneration == currentGeneration &&
        dedicated.mine != null) {
      if (boardSnapshot == null ||
          boardSnapshot.sessionGeneration != currentGeneration ||
          boardSnapshot.mine == null ||
          dedicated.updated == boardSnapshot.updated) {
        return WealthOverviewData(
          player: dedicated.mine!,
          updated: dedicated.updated,
          isSelf: true,
          funds: dedicated.funds,
          sessionGeneration: currentGeneration,
        );
      }
      final dedicatedTime = dedicated.updated;
      final boardTime = boardSnapshot.updated;
      if (dedicatedTime.compareTo(boardTime) >= 0) {
        return WealthOverviewData(
          player: dedicated.mine!,
          updated: dedicated.updated,
          isSelf: true,
          funds: dedicated.funds,
          sessionGeneration: currentGeneration,
        );
      }
    }

    if (boardSnapshot != null &&
        boardSnapshot.sessionGeneration == currentGeneration &&
        boardSnapshot.mine != null) {
      return WealthOverviewData(
        player: boardSnapshot.mine!,
        updated: boardSnapshot.updated,
        isSelf: true,
        funds: boardSnapshot.funds,
        sessionGeneration: currentGeneration,
      );
    }

    // 退回到另一榜单已缓存的同会话本人快照，避免切换排序后本人摘要消失
    for (final slot in _slots.values) {
      final candidate = slot.snapshot;
      if (candidate != null &&
          candidate.sessionGeneration == currentGeneration &&
          candidate.mine != null) {
        return WealthOverviewData(
          player: candidate.mine!,
          updated: candidate.updated,
          isSelf: true,
          funds: candidate.funds,
          sessionGeneration: currentGeneration,
        );
      }
    }
    return null;
  }

  /// 判断榜单条目是否属于当前已登录本人
  ///
  /// [entry] 榜单条目
  /// [mode] 当前榜单
  bool isEntrySelf(WealthPlayerEntry entry, WealthSortMode mode) {
    final own = ownOverviewFor(mode);
    if (own == null) {
      return false;
    }
    final ownName = own.player.name.trim();
    return ownName.isNotEmpty && ownName == entry.name.trim();
  }

  /// 为榜单行构建单一快照的玩家概览数据
  ///
  /// [entry] 点击的榜单条目
  /// [boardSnapshot] 该条目所属的榜单快照
  /// [mode] 当前榜单
  WealthOverviewData buildOverviewForEntry(
    WealthPlayerEntry entry,
    WealthBoardSnapshot boardSnapshot,
    WealthSortMode mode,
  ) {
    final currentGeneration = _userRepository
        .captureCurrentUserSessionGeneration();
    final own = ownOverviewFor(mode);
    final isSelf =
        own != null &&
        own.player.name.trim().isNotEmpty &&
        own.player.name.trim() == entry.name.trim();
    final funds = boardSnapshot.sessionGeneration == currentGeneration
        ? boardSnapshot.funds
        : null;

    return WealthOverviewData(
      player: entry,
      updated: boardSnapshot.updated,
      isSelf: isSelf,
      funds: isSelf
          ? funds ?? (own.updated == boardSnapshot.updated ? own.funds : null)
          : null,
      sessionGeneration: isSelf ? currentGeneration : null,
    );
  }

  /// 加载或刷新指定榜单，重复触发时复用进行中的请求
  ///
  /// [mode] 目标榜单
  /// [forceRefresh] 是否强制重新请求
  Future<String?> loadBoard(WealthSortMode mode, {bool forceRefresh = false}) {
    if (_isDisposed) {
      return Future.value(null);
    }
    _hasInitialized = true;
    final slot = _slots[mode]!;
    final existingFuture = slot.activeFuture;
    if (existingFuture != null) {
      return existingFuture;
    }
    if (!forceRefresh && slot.snapshot != null) {
      return Future.value(null);
    }

    final requestId = ++slot.activeRequestId;
    final cancelToken = CancelToken();
    final requestGeneration = _userRepository
        .captureCurrentUserSessionGeneration();
    slot.cancelToken = cancelToken;
    if (slot.snapshot == null) {
      slot.isLoading = true;
      slot.errorMessage = null;
    } else {
      slot.isRefreshing = true;
    }

    // 先登记 activeFuture 再同步通知，避免监听方在回调中重复发起请求
    final completer = Completer<String?>();
    slot.activeFuture = completer.future;
    _notifySafely();
    if (_isDisposed || requestId != slot.activeRequestId) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
      return slot.activeFuture ?? completer.future;
    }

    unawaited(
      _performLoadBoard(
        mode,
        slot,
        requestId: requestId,
        cancelToken: cancelToken,
        requestGeneration: requestGeneration,
        completer: completer,
      ),
    );
    return completer.future;
  }

  /// 执行单榜网络请求并维护槽位状态
  ///
  /// [mode] 目标榜单
  /// [slot] 对应榜单状态槽位
  /// [requestId] 当前请求编号
  /// [cancelToken] 当前请求取消令牌
  /// [requestGeneration] 发起请求时的会话编号，匿名时为空
  /// [completer] 当前请求对应的完成器
  Future<void> _performLoadBoard(
    WealthSortMode mode,
    _WealthBoardSlot slot, {
    required int requestId,
    required CancelToken cancelToken,
    required int? requestGeneration,
    required Completer<String?> completer,
  }) async {
    String? errorResult;
    try {
      final snapshot = await _repository.fetchWealthBoard(
        sort: mode,
        expectedSessionGeneration: requestGeneration,
        cancelToken: cancelToken,
      );
      if (_isDisposed || requestId != slot.activeRequestId) {
        return;
      }

      final currentGeneration = _userRepository
          .captureCurrentUserSessionGeneration();
      // 若请求期间会话发生变化，丢弃私有部分，只保留公开榜数据
      final resolvedSnapshot = requestGeneration != currentGeneration
          ? snapshot.withoutPrivateData()
          : snapshot;
      slot.snapshot = resolvedSnapshot;
      slot.errorMessage = null;
      if (resolvedSnapshot.sessionGeneration == currentGeneration &&
          resolvedSnapshot.mine != null) {
        final dedicated = _ownOverviewSnapshot;
        if (dedicated != null &&
            dedicated.sessionGeneration == currentGeneration &&
            dedicated.updated != resolvedSnapshot.updated &&
            resolvedSnapshot.updated.compareTo(dedicated.updated) >= 0) {
          _ownOverviewSnapshot = null;
        }
      }
    } on DioException catch (error) {
      if (CancelToken.isCancel(error) ||
          _isDisposed ||
          requestId != slot.activeRequestId) {
        return;
      }
      errorResult = _handleBoardError(
        slot,
        ApiException.fromDio(error).message,
      );
    } on ApiException catch (error) {
      if (error.kind == ApiExceptionKind.cancel ||
          error.kind == ApiExceptionKind.sessionChanged ||
          _isDisposed ||
          requestId != slot.activeRequestId) {
        return;
      }
      errorResult = _handleBoardError(slot, error.message);
    } catch (error) {
      if (_isDisposed || requestId != slot.activeRequestId) {
        return;
      }
      errorResult = _handleBoardError(slot, _readableError(error));
    } finally {
      if (!_isDisposed && requestId == slot.activeRequestId) {
        slot.isLoading = false;
        slot.isRefreshing = false;
        slot.cancelToken = null;
        slot.activeFuture = null;
        _notifySafely();
      }
      if (!completer.isCompleted) {
        completer.complete(errorResult);
      }
    }
  }

  /// 单独刷新本人概览快照（使用 mineOnly=true）
  ///
  /// 匿名时不发送本人专用请求，返回包含新快照与错误提示的结果
  /// [sort] 刷新本人概览时使用的排序方式
  Future<({WealthOverviewData? data, String? errorMessage})>
  refreshOwnOverview({required WealthSortMode sort}) async {
    if (_isDisposed) {
      return (data: null, errorMessage: null);
    }
    final generation = _userRepository.captureCurrentUserSessionGeneration();
    if (generation == null) {
      return (data: null, errorMessage: '请先登录后再查看个人概览');
    }
    final hasSession = await _userRepository.hasCurrentUserSession();
    if (_isDisposed) {
      return (data: null, errorMessage: null);
    }
    final verifiedGeneration = _userRepository
        .captureCurrentUserSessionGeneration();
    if (!hasSession ||
        verifiedGeneration == null ||
        verifiedGeneration != generation) {
      return (data: null, errorMessage: '登录状态已变更，请重试');
    }

    _ownOverviewCancelToken?.cancel();
    final cancelToken = CancelToken();
    final requestId = ++_ownOverviewRequestId;
    _ownOverviewCancelToken = cancelToken;
    _isRefreshingOverview = true;
    _notifySafely();

    try {
      final snapshot = await _repository.fetchWealthBoard(
        sort: sort,
        mineOnly: true,
        expectedSessionGeneration: verifiedGeneration,
        cancelToken: cancelToken,
      );
      if (_isDisposed || requestId != _ownOverviewRequestId) {
        return (data: null, errorMessage: null);
      }
      if (!_userRepository.isCurrentUserSessionGenerationCurrent(
        verifiedGeneration,
      )) {
        return (data: null, errorMessage: '登录状态已变更，请重新打开概览');
      }
      final mine = snapshot.mine;
      if (mine == null) {
        return (data: null, errorMessage: '暂无个人排名数据，请稍后再试');
      }

      _ownOverviewSnapshot = snapshot;
      return (
        data: WealthOverviewData(
          player: mine,
          updated: snapshot.updated,
          isSelf: true,
          funds: snapshot.funds,
          sessionGeneration: verifiedGeneration,
        ),
        errorMessage: null,
      );
    } on DioException catch (error) {
      if (CancelToken.isCancel(error) ||
          _isDisposed ||
          requestId != _ownOverviewRequestId) {
        return (data: null, errorMessage: null);
      }
      return (data: null, errorMessage: ApiException.fromDio(error).message);
    } on ApiException catch (error) {
      if (error.kind == ApiExceptionKind.cancel ||
          _isDisposed ||
          requestId != _ownOverviewRequestId) {
        return (data: null, errorMessage: null);
      }
      return (data: null, errorMessage: error.message);
    } catch (error) {
      if (_isDisposed || requestId != _ownOverviewRequestId) {
        return (data: null, errorMessage: null);
      }
      return (data: null, errorMessage: _readableError(error));
    } finally {
      if (!_isDisposed && requestId == _ownOverviewRequestId) {
        _isRefreshingOverview = false;
        _ownOverviewCancelToken = null;
        _notifySafely();
      }
    }
  }

  /// 释放控制器并取消未完成的请求
  @override
  void dispose() {
    _isDisposed = true;
    _userRepository.currentUserSessionChanges.removeListener(
      _handleSessionChange,
    );
    _ownOverviewCancelToken?.cancel();
    for (final slot in _slots.values) {
      slot.cancelToken?.cancel();
    }
    super.dispose();
  }

  /// 监听认证会话边界变化，及时清除私有数据并取消旧会话请求
  void _handleSessionChange() {
    if (_isDisposed) {
      return;
    }
    final nextGeneration = _userRepository
        .captureCurrentUserSessionGeneration();
    if (nextGeneration == _lastSessionGeneration) {
      return;
    }
    _lastSessionGeneration = nextGeneration;

    _ownOverviewRequestId += 1;
    _ownOverviewCancelToken?.cancel();
    _ownOverviewCancelToken = null;
    _isRefreshingOverview = false;
    _ownOverviewSnapshot = null;

    for (final slot in _slots.values) {
      // 同时取消旧会话请求与旧匿名请求，避免匿名请求占位阻止新会话拉取本人数据
      final hasActiveRequest =
          slot.activeFuture != null ||
          slot.cancelToken != null ||
          slot.isLoading ||
          slot.isRefreshing;
      if (hasActiveRequest) {
        slot.activeRequestId += 1;
        slot.cancelToken?.cancel();
        slot.cancelToken = null;
        slot.activeFuture = null;
        slot.isLoading = false;
        slot.isRefreshing = false;
      }
      final existing = slot.snapshot;
      if (existing != null) {
        slot.snapshot = existing.withoutPrivateData();
      }
    }

    _notifySafely();
    if (_hasInitialized) {
      for (final mode in _slots.keys) {
        unawaited(loadBoard(mode, forceRefresh: nextGeneration != null));
      }
    }
  }

  /// 记录单榜错误并在已有缓存时保留旧数据
  ///
  /// [slot] 目标榜单槽位
  /// [message] 用户可读错误文案
  String _handleBoardError(_WealthBoardSlot slot, String message) {
    if (slot.snapshot == null) {
      slot.errorMessage = message;
    }
    return message;
  }

  /// 将异常转换为中文提示
  ///
  /// [error] 原始异常对象
  String _readableError(Object error) {
    if (error is StateError) {
      return error.message;
    }
    return '资产数据加载失败，请稍后重试';
  }

  /// 在控制器未释放时派发状态更新
  void _notifySafely() {
    if (_isDisposed) {
      return;
    }
    notifyListeners();
  }
}
