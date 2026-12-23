import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/network/api_exception.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';
import 'package:magrail_app/features/ranking/repository/ranking_repository.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

/// 本人股票持仓或圣殿资产估值明细分页控制器
class WealthAssetLotsController extends ChangeNotifier {
  /// 创建估值明细分页控制器
  ///
  /// [repository] 排行榜仓库
  /// [userRepository] 用户仓库，用于校验当前登录会话
  /// [kind] 明细类型
  /// [owner] 打开概览时的本人账号名
  /// [snapshotUpdated] 打开概览时的快照时间
  /// [sessionGeneration] 打开概览时的授权会话编号
  WealthAssetLotsController({
    required this._repository,
    required this._userRepository,
    required this.kind,
    required String owner,
    required String snapshotUpdated,
    required this._sessionGeneration,
  }) : _owner = owner.trim(),
       _snapshotUpdated = snapshotUpdated.trim() {
    _userRepository.currentUserSessionChanges.addListener(_handleSessionChange);
  }

  final RankingRepository _repository;
  final UserRepository _userRepository;

  /// 明细类型
  final WealthAssetKind kind;

  final String _owner;
  String _snapshotUpdated;
  final int _sessionGeneration;

  final List<WealthAssetLot> _items = <WealthAssetLot>[];
  int _nextPage = 1;
  int _pageSize = 20;
  bool _hasMore = true;
  bool _isInitialLoading = false;
  bool _isLoadingMore = false;
  String? _initialErrorMessage;
  String? _loadMoreErrorMessage;
  int? _failedPage;
  bool _hasSnapshotMismatch = false;
  bool _hasSessionInvalidated = false;
  int _requestId = 0;
  CancelToken? _cancelToken;
  bool _isDisposed = false;

  /// 已加载的估值明细条目
  List<WealthAssetLot> get items => List.unmodifiable(_items);

  /// 按服务端每页数量的一半向上取整，作为下一页预加载的提前条目数
  int get itemPreloadThreshold => (_pageSize / 2).ceil();

  /// 是否正在首次加载第 1 页
  bool get isInitialLoading => _isInitialLoading;

  /// 是否正在追加下一页
  bool get isLoadingMore => _isLoadingMore;

  /// 是否还有更多页可请求
  bool get canLoadMore =>
      _hasMore && !_hasSnapshotMismatch && !_hasSessionInvalidated;

  /// 首屏加载失败提示，可为空
  String? get initialErrorMessage => _initialErrorMessage;

  /// 追加分页失败提示，可为空
  String? get loadMoreErrorMessage => _loadMoreErrorMessage;

  /// 是否检测到服务端快照已更新
  bool get hasSnapshotMismatch => _hasSnapshotMismatch;

  /// 是否因退出或切换账号使当前明细失效
  bool get hasSessionInvalidated => _hasSessionInvalidated;

  /// 从第 1 页开始读取明细
  Future<void> loadFirstPage() {
    if (_isDisposed) {
      return Future<void>.value();
    }
    if (!_isSessionCurrent()) {
      _invalidateSession();
      return Future<void>.value();
    }
    if (_items.isNotEmpty || _isInitialLoading) {
      return Future<void>.value();
    }
    return _fetchPage(1, isFirstPage: true);
  }

  /// 追加下一页或重试上次失败的当前页
  Future<void> loadNextPage() {
    if (_isDisposed ||
        _isInitialLoading ||
        _isLoadingMore ||
        _hasSnapshotMismatch ||
        _hasSessionInvalidated) {
      return Future<void>.value();
    }
    final targetPage = _failedPage ?? _nextPage;
    if (_failedPage == null && !_hasMore) {
      return Future<void>.value();
    }
    return _fetchPage(
      targetPage,
      isFirstPage: targetPage == 1 && _items.isEmpty,
    );
  }

  /// 切换为刷新概览后的新快照并从第 1 页重新请求
  ///
  /// [owner] 新概览所属账号名
  /// [updated] 新概览快照时间
  /// [sessionGeneration] 新概览授权会话编号
  Future<void> applyNewSnapshot({
    required String owner,
    required String updated,
    required int sessionGeneration,
  }) {
    if (_isDisposed || _hasSessionInvalidated) {
      return Future<void>.value();
    }
    if (!_isSessionCurrent() ||
        owner.trim() != _owner ||
        sessionGeneration != _sessionGeneration) {
      _invalidateSession();
      return Future<void>.value();
    }
    _cancelActiveRequest();
    _snapshotUpdated = updated.trim();
    _items.clear();
    _nextPage = 1;
    _hasMore = true;
    _initialErrorMessage = null;
    _loadMoreErrorMessage = null;
    _failedPage = null;
    _hasSnapshotMismatch = false;
    return _fetchPage(1, isFirstPage: true);
  }

  /// 下拉刷新当前快照的明细，请求被替换或取消时返回失败
  Future<bool> refresh() async {
    if (_isDisposed || _hasSessionInvalidated) {
      return false;
    }
    if (!_isSessionCurrent()) {
      _invalidateSession();
      return false;
    }
    if (_hasSnapshotMismatch) {
      return false;
    }
    _cancelActiveRequest();
    _items.clear();
    _nextPage = 1;
    _hasMore = true;
    _initialErrorMessage = null;
    _loadMoreErrorMessage = null;
    _failedPage = null;
    _notifySafely();
    final requestId = _requestId + 1;
    await _fetchPage(1, isFirstPage: true);
    return !_isDisposed &&
        requestId == _requestId &&
        _initialErrorMessage == null &&
        !_hasSnapshotMismatch &&
        !_hasSessionInvalidated;
  }

  /// 释放控制器并取消未完成请求
  @override
  void dispose() {
    _isDisposed = true;
    _userRepository.currentUserSessionChanges.removeListener(
      _handleSessionChange,
    );
    _cancelActiveRequest();
    super.dispose();
  }

  /// 请求指定页，校验登录会话、账号和快照时间
  ///
  /// [page] 目标页码
  /// [isFirstPage] 是否为首屏加载
  Future<void> _fetchPage(int page, {required bool isFirstPage}) async {
    if (!_isSessionCurrent()) {
      _invalidateSession();
      return;
    }
    if (_owner.isEmpty) {
      _invalidateSession();
      return;
    }

    final requestId = ++_requestId;
    final cancelToken = CancelToken();
    _cancelToken = cancelToken;
    if (isFirstPage) {
      _isInitialLoading = true;
      _initialErrorMessage = null;
    } else {
      _isLoadingMore = true;
      _loadMoreErrorMessage = null;
    }
    _notifySafely();

    try {
      final result = await _repository.fetchWealthAssetLots(
        kind: kind,
        page: page,
        expectedSessionGeneration: _sessionGeneration,
        cancelToken: cancelToken,
      );
      if (_isDisposed || requestId != _requestId) {
        return;
      }
      if (!_isSessionCurrent()) {
        _invalidateSession();
        return;
      }
      if (result.owner != _owner) {
        _invalidateSession();
        return;
      }
      if (result.updated != _snapshotUpdated) {
        _hasSnapshotMismatch = true;
        _failedPage = null;
        _loadMoreErrorMessage = null;
        if (isFirstPage) {
          _initialErrorMessage = null;
        }
        return;
      }

      _pageSize = result.pageSize > 0 ? result.pageSize : _pageSize;
      _items.addAll(result.items);
      _failedPage = null;
      _loadMoreErrorMessage = null;
      _nextPage = page + 1;
      final totalPages = _pageSize > 0
          ? (result.total / _pageSize).ceil()
          : page;
      _hasMore = result.items.isNotEmpty && page < totalPages;
    } on DioException catch (error) {
      if (CancelToken.isCancel(error) ||
          _isDisposed ||
          requestId != _requestId) {
        return;
      }
      _recordFailure(
        ApiException.fromDio(error).message,
        page: page,
        isFirstPage: isFirstPage,
      );
    } on ApiException catch (error) {
      if (error.kind == ApiExceptionKind.cancel ||
          _isDisposed ||
          requestId != _requestId) {
        return;
      }
      if (error.kind == ApiExceptionKind.sessionChanged) {
        _invalidateSession();
        return;
      }
      _recordFailure(error.message, page: page, isFirstPage: isFirstPage);
    } catch (error) {
      if (_isDisposed || requestId != _requestId) {
        return;
      }
      final message = error is StateError ? error.message : '估值明细加载失败，请稍后重试';
      _recordFailure(message, page: page, isFirstPage: isFirstPage);
    } finally {
      if (!_isDisposed && requestId == _requestId) {
        _isInitialLoading = false;
        _isLoadingMore = false;
        _cancelToken = null;
        _notifySafely();
      }
    }
  }

  /// 记录失败状态，追加失败时保留已加载数据并记录失败页码
  ///
  /// [message] 用户可读错误文案
  /// [page] 失败的页码
  /// [isFirstPage] 是否为首屏加载
  void _recordFailure(
    String message, {
    required int page,
    required bool isFirstPage,
  }) {
    if (isFirstPage) {
      _initialErrorMessage = message;
    } else {
      _failedPage = page;
      _loadMoreErrorMessage = message;
    }
  }

  /// 校验当前登录会话是否与打开明细时一致
  bool _isSessionCurrent() {
    return _userRepository.isCurrentUserSessionGenerationCurrent(
      _sessionGeneration,
    );
  }

  /// 监听全局会话变化，及时清除私有明细并取消旧请求
  void _handleSessionChange() {
    if (_isDisposed || _isSessionCurrent()) {
      return;
    }
    _invalidateSession();
  }

  /// 标记会话失效并清空已加载的私有条目
  void _invalidateSession() {
    _cancelActiveRequest();
    _items.clear();
    _hasMore = false;
    _isInitialLoading = false;
    _isLoadingMore = false;
    _initialErrorMessage = null;
    _loadMoreErrorMessage = null;
    _failedPage = null;
    _hasSessionInvalidated = true;
    _notifySafely();
  }

  /// 取消当前正在执行的请求
  void _cancelActiveRequest() {
    _requestId += 1;
    _cancelToken?.cancel();
    _cancelToken = null;
  }

  /// 在控制器未释放时派发状态更新
  void _notifySafely() {
    if (_isDisposed) {
      return;
    }
    notifyListeners();
  }
}
