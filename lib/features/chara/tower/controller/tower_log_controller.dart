import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/features/chara/tower/model/tower_log_api_item.dart';
import 'package:magrail_app/features/chara/tower/model/tower_log_filter.dart';
import 'package:magrail_app/features/chara/tower/repository/tower_log_realtime_client.dart';
import 'package:magrail_app/features/chara/tower/repository/tower_repository.dart';

/// 管理通天塔日志筛选、历史分页和全站日志实时更新
class TowerLogController extends ChangeNotifier {
  /// 创建通天塔日志控制器
  ///
  /// [repository] 通天塔仓库
  /// [characterId] 仅查询该角色的日志，为空时查询全站并接收实时推送
  TowerLogController({required this._repository, this.characterId}) {
    if (characterId == null) {
      _realtimeClient = TowerLogRealtimeClient(onLog: receiveRealtimeLog);
    }
  }

  // 待显示的推送超过上限时改为提示刷新，避免列表滚动位置频繁变化
  static const int _realtimeMergeLimit = 60;
  // 筛选和刷新共用最近收到的推送，超出缓存上限时淘汰最早收到的日志
  static const int _realtimeCacheLimit = 300;

  // 跳过重复记录时限制单次请求页数，避免连续自动查询占用网络
  static const int _maxPagesPerLoad = 3;
  static const int _globalPageSize = 30;
  // Bot 游标接口每页最多返回 50 条，用于计算预加载距离
  static const int _archivePageSize = 50;

  final TowerRepository _repository;
  TowerLogRealtimeClient? _realtimeClient;
  CancelToken? _pageRequest;

  final _historyItems = <TowerLogApiItem>[];
  final _historyIds = <int>{};
  final _recentRealtime = <int, TowerLogApiItem>{};
  List<TowerLogApiItem> _realtimeItems = const [];
  int _realtimeUpdateCount = 0;
  // 全站页码会随新日志移动，从本次首页查询开始统计新增推送
  int _globalRealtimeCount = 0;

  // 游标仅适用于当前筛选，刷新或切换类型时清空
  final _archiveCursors = <String>{};
  String? _nextCursor;
  int _nextPage = 1;
  bool _hasMore = false;

  TowerLogFilter _filter = TowerLogFilter.all;
  bool _isLoadingMore = false;
  bool _disposed = false;
  (int, String?)? _lastPreloadPosition;
  bool _needsManualLoad = false;
  Object? _initialError;
  Object? _loadMoreError;

  /// 当前筛选的角色 ID，可为空
  final int? characterId;

  /// 当前日志类型筛选
  TowerLogFilter get filter => _filter;

  /// 角色日志和全站分类日志使用 Bot 的游标分页
  bool get _usesArchive => characterId != null || _filter.type != null;

  /// 是否存在大量实时更新
  bool get hasLargeRealtimeUpdate => _realtimeUpdateCount > _realtimeMergeLimit;

  /// 当前类型在已加载范围内尚未收录的推送数量
  int get realtimeUpdateCount => _realtimeUpdateCount;

  /// 已展示的实时日志
  List<TowerLogApiItem> get realtimeItems => _realtimeItems;

  /// 已展示的历史日志
  List<TowerLogApiItem> get historyItems => List.unmodifiable(_historyItems);

  /// 是否正在请求首页
  bool get isInitialLoading => _pageRequest != null && !_isLoadingMore;

  /// 是否正在请求下一页
  bool get isLoadingMore => _isLoadingMore;

  /// 全站页码分页是否需要刷新后才能继续
  bool get isPaginationExpired =>
      !_usesArchive && _globalRealtimeCount > _realtimeMergeLimit;

  /// 是否还能继续加载
  bool get canLoadMore => _hasMore && !isPaginationExpired;

  /// 连续跳过重复页面后，是否等待用户手动继续加载
  bool get needsManualLoad => _needsManualLoad && canLoadMore;

  /// 首页请求错误，可为空
  Object? get initialError => _initialError;

  /// 下一页请求错误，可为空
  Object? get loadMoreError => _loadMoreError;

  /// 加载首页，完成后在全站入口启动实时连接
  Future<void> initialize() => refreshLatest();

  /// 按新类型重新加载，取消上一个筛选条件的查询
  ///
  /// [filter] 用户选中的类型筛选
  Future<void> selectFilter(TowerLogFilter filter) async {
    if (_disposed || filter == _filter) {
      return;
    }

    _filter = filter;
    _resetHistory();
    await _loadHistory(firstPage: true);
  }

  /// 缓存全站推送并更新当前类型的实时日志
  ///
  /// [item] SignalR 推送的日志条目
  void receiveRealtimeLog(TowerLogApiItem item) {
    if (_disposed ||
        characterId != null ||
        item.id <= 0 ||
        _recentRealtime.containsKey(item.id)) {
      return;
    }

    _recentRealtime[item.id] = item;
    if (_recentRealtime.length > _realtimeCacheLimit) {
      _recentRealtime.remove(_recentRealtime.keys.first);
    }

    final type = _filter.type;
    if (type != null && item.type != type) {
      return;
    }
    if (!_usesArchive && !_historyIds.contains(item.id)) {
      _globalRealtimeCount++;
    }
    _updateRealtimeItems(keepVisibleOnOverflow: true);
    notifyListeners();
  }

  /// 刷新到最新日志，保留 Bot 可能尚未归档的实时条目
  Future<void> refreshLatest() async {
    if (_disposed || isInitialLoading) {
      return;
    }

    _resetHistory();
    await _loadHistory(firstPage: true);
    if (!_disposed) {
      // 刷新后可重试尚未建立的实时连接
      unawaited(_realtimeClient?.start());
    }
  }

  /// 加载或重试当前筛选的下一页
  Future<void> loadNextPage() async {
    if (!_disposed && _pageRequest == null && canLoadMore) {
      await _loadHistory(firstPage: false);
    }
  }

  /// 在列表接近末尾时预加载，分页失败后等待用户重试
  ///
  /// [index] 已构建的历史日志下标
  void handleHistoryItemBuilt(int index) {
    final count = _historyItems.length;
    final pageSize = _usesArchive ? _archivePageSize : _globalPageSize;
    final position = (_nextPage, _nextCursor);
    if (_disposed ||
        !canLoadMore ||
        _pageRequest != null ||
        loadMoreError != null ||
        needsManualLoad ||
        count == 0 ||
        _lastPreloadPosition == position ||
        index < count - 1 - pageSize ~/ 2) {
      return;
    }

    _lastPreloadPosition = position;
    unawaited(loadNextPage());
  }

  /// 关闭页面时取消查询和实时连接
  @override
  void dispose() {
    _disposed = true;
    _pageRequest?.cancel();
    unawaited(_realtimeClient?.stop());
    super.dispose();
  }

  /// 清空历史分页和当前展示的推送，重新查询后从推送缓存合并
  void _resetHistory() {
    _pageRequest?.cancel();
    _historyItems.clear();
    _historyIds.clear();
    _archiveCursors.clear();
    _nextCursor = null;
    _nextPage = 1;
    _hasMore = false;
    _initialError = null;
    _loadMoreError = null;
    _lastPreloadPosition = null;
    _needsManualLoad = false;
    _globalRealtimeCount = 0;
    _realtimeItems = const [];
    _realtimeUpdateCount = 0;
  }

  /// 查询当前筛选的历史日志，切换或关闭后丢弃旧响应
  ///
  /// [firstPage] 是否正在加载首页
  Future<void> _loadHistory({required bool firstPage}) async {
    final token = CancelToken();
    _pageRequest = token;
    _isLoadingMore = !firstPage;
    _loadMoreError = null;
    _needsManualLoad = false;
    notifyListeners();

    try {
      final initialCount = _historyItems.length;
      final pageLimit = firstPage ? 1 : _maxPagesPerLoad;
      final targetCount = _usesArchive ? 1 : _globalPageSize;
      for (var count = 0; count < pageLimit; count++) {
        if (_usesArchive) {
          await _loadArchivePage(token);
        } else {
          await _loadGlobalPage(token);
        }
        if (!_isCurrentRequest(token) ||
            !canLoadMore ||
            _historyItems.length - initialCount >= targetCount) {
          return;
        }
      }
      _needsManualLoad = !firstPage && _historyItems.length == initialCount;
    } catch (error) {
      if (_isCurrentRequest(token)) {
        if (firstPage) {
          _initialError = error;
        } else {
          _loadMoreError = error;
        }
      }
    } finally {
      if (_isCurrentRequest(token)) {
        _pageRequest = null;
        _isLoadingMore = false;
        _updateRealtimeItems();
        notifyListeners();
      }
    }
  }

  /// 按当前筛选和服务端游标读取一页 Bot 归档
  ///
  /// [token] 用于取消本次查询的标记
  Future<void> _loadArchivePage(CancelToken token) async {
    final page = await _repository.fetchTowerLogArchivePage(
      characterId: characterId,
      type: _filter.type,
      cursor: _nextCursor,
      cancelToken: token,
    );
    if (!_isCurrentRequest(token)) {
      return;
    }

    final cursor = page.nextCursor;
    if (cursor != null && !_archiveCursors.add(cursor)) {
      throw const FormatException('通天塔日志分页游标重复');
    }
    _nextCursor = cursor;
    _hasMore = cursor != null;
    _appendHistory(page.items);
  }

  /// 读取一页全站日志并保存下一页页码
  ///
  /// [token] 用于取消本次查询的标记
  Future<void> _loadGlobalPage(CancelToken token) async {
    final page = await _repository.fetchTowerLogPage(
      page: _nextPage,
      pageSize: _globalPageSize,
      cancelToken: token,
    );
    if (!_isCurrentRequest(token)) {
      return;
    }

    _nextPage++;
    _hasMore = page.items.isNotEmpty && _nextPage <= page.totalPages;
    _appendHistory(page.items);
  }

  /// 按日志 ID 去重并保持历史记录的分页顺序
  ///
  /// [items] 服务端返回的日志
  void _appendHistory(List<TowerLogApiItem> items) {
    for (final item in items) {
      if (_historyIds.add(item.id)) {
        _historyItems.add(item);
      }
    }
  }

  /// 从缓存选取当前类型尚未被历史列表收录的推送
  ///
  /// [keepVisibleOnOverflow] 超出展示上限时是否保留当前可见的推送
  void _updateRealtimeItems({bool keepVisibleOnOverflow = false}) {
    final type = _filter.type;
    // 历史还有下一页时，较旧的推送留在缓存中，等翻页覆盖其时间范围
    final oldest = _hasMore && _historyItems.isNotEmpty
        ? _historyItems.last
        : null;
    final oldestTime = oldest == null
        ? null
        : TinygrailFormatters.parseServerTime(oldest.logTime);
    final pending = <TowerLogApiItem>[];
    for (final item in _recentRealtime.values) {
      if ((type != null && item.type != type) ||
          _historyIds.contains(item.id)) {
        continue;
      }
      if (oldest != null) {
        final time = TinygrailFormatters.parseServerTime(item.logTime);
        final order = time != null && oldestTime != null
            ? time.compareTo(oldestTime)
            : 0;
        if (order < 0 || (order == 0 && item.id < oldest.id)) {
          continue;
        }
      }
      pending.add(item);
    }

    _realtimeUpdateCount = pending.length;
    if (!keepVisibleOnOverflow || !hasLargeRealtimeUpdate) {
      _realtimeItems = List.unmodifiable(
        pending.reversed.take(_realtimeMergeLimit),
      );
    }
  }

  /// 判断响应是否仍属于当前筛选和分页请求
  ///
  /// [token] 发出请求时保存的取消标记
  bool _isCurrentRequest(CancelToken token) =>
      !_disposed && identical(_pageRequest, token);
}
