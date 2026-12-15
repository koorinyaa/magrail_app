import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/utils/tinygrail_asset_urls.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';

import '../model/bot_records.dart';
import '../model/bot_session.dart';
import '../repository/bot_repository.dart';

/// 操作日志的筛选、分页及当前会话保护
class BotRecordsController extends ChangeNotifier {
  /// 创建当前 Bot 会话专用的日志查询
  ///
  /// [_repository] Bot 请求仓库
  /// [_session] 打开日志时的有效会话
  /// [_isSessionCurrent] 当前账户及会话是否仍与页面绑定一致
  /// [role] 当前托管权限角色
  /// [initialTask] 任务入口预选的筛选值
  /// [_onSessionChanged] 服务端拒绝当前会话时重新核对权限与账户的回调
  /// [_sessionChanges] 账户或会话变化通知
  /// [_characterRepository] 查询角色头像的仓库
  BotRecordsController({
    required this._repository,
    required this._session,
    required this._isSessionCurrent,
    required String role,
    String? initialTask,
    this._onSessionChanged,
    this._sessionChanges,
    this._characterRepository,
  }) : availableTasks = Map.unmodifiable({
         for (final entry in botRecordTaskLabels.entries)
           if (role != 'charity' ||
               const {'rewards', 'daily', 'bonus', 'ico'}.contains(entry.key))
             entry.key: entry.value,
       }) {
    if (availableTasks.containsKey(initialTask)) _task = initialTask;
    _sessionChanges?.addListener(_checkSession);
  }

  final BotRepository _repository;
  final BotSession _session;
  final bool Function() _isSessionCurrent;
  final VoidCallback? _onSessionChanged;
  final Listenable? _sessionChanges;
  final CharacterDetailRepository? _characterRepository;
  final Map<int, String> _avatars = {};
  final Set<int> _avatarRequests = {};
  final List<int> _queuedAvatarIds = [];
  bool _loadingAvatars = false;
  final Map<String, BotRecord> _records = {};
  bool _disposed = false;
  bool _invalidated = false;
  CancelToken? _pending;
  int? _retryPage;
  String? _retrySnapshot;
  BotRecordsPage? _page;
  String? _error;
  String? _task;
  BotRecordStatus? _status;
  String? _from;
  String? _to;

  /// 当前角色可选的任务筛选值
  final Map<String, String> availableTasks;

  /// 当前会话是否仍可使用
  bool get canRead => !_disposed && !_invalidated && _isSessionCurrent();

  /// 最近成功读取的批次及其分页范围
  BotRecordsPage? get page => canRead ? _page : null;

  /// 当前筛选范围已加载的记录，按服务端顺序累计
  Iterable<BotRecord> get records => canRead ? _records.values : const [];

  /// 本次查询失败的业务提示
  String? get error => _error;

  /// 是否正在读取记录
  bool get isLoading => _pending != null;

  /// 是否正在读取下一批记录
  bool get isLoadingMore => isLoading && (_retryPage ?? 1) > 1;

  /// 当前分页范围内是否还有未读取的记录
  bool get canLoadMore {
    final current = page;
    return current != null && current.page < current.totalPages;
  }

  /// 任务类型筛选值
  String? get task => _task;

  /// 任务结果筛选值
  BotRecordStatus? get status => _status;

  /// 北京时间起始日期
  String? get from => _from;

  /// 北京时间截止日期
  String? get to => _to;

  /// 角色头像地址，查询失败或缺失时交由组件显示占位
  ///
  /// [id] 日志中的角色 ID
  String avatarFor(String id) =>
      canRead ? (_avatars[int.tryParse(id)] ?? '') : '';

  /// 角色头像资料是否正在读取
  ///
  /// [id] 日志中的角色 ID
  bool isAvatarLoading(String id) =>
      canRead && _avatarRequests.contains(int.tryParse(id));

  /// 切换任务筛选并重新读取首页
  ///
  /// [task] 允许的任务值，空值表示全部任务
  Future<bool> setTask(String? task) {
    _task = task;
    return _load(1, reset: true);
  }

  /// 切换结果筛选并重新读取首页
  ///
  /// [status] 执行状态，空值表示全部结果
  Future<bool> setStatus(BotRecordStatus? status) {
    _status = status;
    return _load(1, reset: true);
  }

  /// 切换日期筛选并重新读取首页
  ///
  /// [from] 北京时间起始日期
  /// [to] 北京时间截止日期
  Future<bool> setDates({required String? from, required String? to}) {
    _from = from;
    _to = to;
    return _load(1, reset: true);
  }

  /// 重新获取首页及分页范围
  Future<bool> refresh() => _load(1);

  /// 使用第一页保存的分页范围追加下一批记录
  Future<bool> loadNextPage() {
    final current = page;
    if (current == null ||
        isLoading ||
        _error != null ||
        current.page >= current.totalPages) {
      return Future.value(false);
    }
    return _load(current.page + 1, snapshot: current.snapshot);
  }

  /// 按原页码和分页范围重试，分页范围失效时重新读取第一页
  Future<bool> retry() {
    if (isLoading) return Future.value(false);
    final number = _retryPage ?? 1;
    final snapshot = _retrySnapshot;
    return _load(number, snapshot: snapshot);
  }

  /// 关闭、筛选变化或账户失效时放弃请求，保留同一查询范围的分页边界
  ///
  /// [number] 目标页码
  /// [snapshot] 首次查询得到的记录编号上界
  /// [reset] 筛选变化时是否丢弃旧结果
  Future<bool> _load(int number, {String? snapshot, bool reset = false}) async {
    if (!canRead) {
      _checkSession();
      return false;
    }
    _pending?.cancel();
    final token = CancelToken();
    _pending = token;
    _retryPage = number;
    _retrySnapshot = snapshot;
    _error = null;
    if (reset) {
      _page = null;
      _records.clear();
    }
    notifyListeners();
    try {
      final data = await _repository.request(
        '/bot/v1/records',
        session: _session,
        cancelToken: token,
        query: {
          'page': number,
          'limit': 20,
          'task': ?_task,
          'status': ?_status?.name,
          'from': ?_from,
          'to': ?_to,
          'snapshot': ?snapshot,
        },
      );
      if (!_isCurrent(token)) return false;
      final page = BotRecordsPage.fromJson(
        data,
        userId: _session.userId,
        requestedPage: number,
        expectedSnapshot: snapshot,
      );
      if (number == 1) _records.clear();
      // 分页范围固定编号上界，按记录编号合并可防止跨批次重复展示
      for (final record in page.items) {
        _records.putIfAbsent(record.id, () => record);
      }
      _page = page;
      return true;
    } on BotApiException catch (error) {
      if (!_isCurrent(token)) return false;
      if (const {
        'login-required',
        'login-expired',
        'login-changed',
        'forbidden',
      }.contains(error.reason)) {
        _invalidate();
        _onSessionChanged?.call();
      } else if (error.statusCode == 400 && snapshot != null) {
        _retryPage = null;
        _retrySnapshot = null;
        _error = '日志分页范围已失效，重试将从头加载';
      } else {
        _error = error.message;
      }
      return false;
    } on FormatException {
      if (_isCurrent(token)) _error = '操作日志暂时无法显示，请重试';
      return false;
    } finally {
      if (identical(_pending, token)) {
        _pending = null;
        if (!_disposed) notifyListeners();
      }
    }
  }

  /// 统一核对筛选请求和会话是否仍有效
  ///
  /// [token] 当前分页请求的取消标记
  bool _isCurrent(CancelToken token) => canRead && identical(_pending, token);

  /// 为已显示的角色排队读取头像，同一批布局中的角色合并请求
  ///
  /// [id] 日志中的角色 ID
  void requestAvatar(String id) {
    final characterId = int.tryParse(id);
    if (_characterRepository == null ||
        !canRead ||
        characterId == null ||
        characterId <= 0 ||
        _avatars.containsKey(characterId) ||
        !_avatarRequests.add(characterId)) {
      return;
    }
    _queuedAvatarIds.add(characterId);
    if (!_loadingAvatars) {
      _loadingAvatars = true;
      scheduleMicrotask(() => unawaited(_loadQueuedAvatars()));
    }
  }

  /// 按批次读取角色头像，日志分页独立加载
  Future<void> _loadQueuedAvatars() async {
    final repository = _characterRepository;
    const batchSize = 24;
    try {
      if (repository == null) return;
      // 按批读取新出现的角色，在滚动和展开明细时共用同一队列
      while (canRead && _queuedAvatarIds.isNotEmpty) {
        final batch = _queuedAvatarIds.take(batchSize).toList();
        _queuedAvatarIds.removeRange(0, batch.length);
        try {
          final profiles = await repository.fetchCharacterBasicInfoList(
            batch,
            requireSuccess: true,
          );
          if (!canRead) return;
          for (final id in batch) {
            final avatar = profiles[id]?.icon.trim() ?? '';
            _avatars[id] = avatar.isEmpty
                ? ''
                : TinygrailAssetUrls.normalizeAvatar(avatar);
          }
        } catch (_) {
          // 网络失败时允许角色条目重新显示后再次读取
        } finally {
          _avatarRequests.removeAll(batch);
          if (canRead) notifyListeners();
        }
      }
    } finally {
      _loadingAvatars = false;
    }
  }

  /// 会话失效时清空旧日志，并取消尚未完成的日志请求
  void _checkSession() {
    if (!_disposed && !_invalidated && !_isSessionCurrent()) {
      _invalidate();
    }
  }

  /// 清理当前日志会话持有的敏感记录和加载状态
  void _invalidate() {
    _invalidated = true;
    _pending?.cancel();
    _pending = null;
    _page = null;
    _records.clear();
    _error = null;
    _avatars.clear();
    _avatarRequests.clear();
    _queuedAvatarIds.clear();
    notifyListeners();
  }

  /// 关闭日志页时取消请求并解除监听
  @override
  void dispose() {
    _disposed = true;
    _sessionChanges?.removeListener(_checkSession);
    _pending?.cancel();
    super.dispose();
  }
}
