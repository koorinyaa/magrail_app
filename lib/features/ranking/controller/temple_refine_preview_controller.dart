import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/network/api_exception.dart';
import 'package:magrail_app/features/ranking/model/ranking_entry.dart';
import 'package:magrail_app/features/ranking/repository/ranking_repository.dart';

/// 排行榜一级页精炼圣殿预览控制器
///
/// 先恢复有效缓存，再请求第 1 页前 5 条数据，不进行分页加载
class TempleRefinePreviewController extends ChangeNotifier {
  /// 创建精炼圣殿预览控制器
  ///
  /// [repository] 管理请求与本地精炼预览缓存的排行榜仓库
  TempleRefinePreviewController({required this._repository}) {
    final cached = _repository.readRefinePreviewCache();
    if (cached != null) {
      _items = cached;
      _hasLoaded = true;
    }
  }

  final RankingRepository _repository;

  List<TempleRefineRankingEntry> _items = const [];
  bool _isInitialized = false;
  bool _hasLoaded = false;
  bool _isLoading = false;
  String? _errorMessage;
  int _activeRequestId = 0;
  Future<String?>? _activeFuture;
  bool _isDisposed = false;

  /// 当前已加载的精炼预览条目
  List<TempleRefineRankingEntry> get items => _items;

  /// 是否正在加载且没有有效缓存或成功响应
  bool get isInitialLoading => _isLoading && !_hasLoaded;

  /// 首次加载失败文案，已有有效缓存或成功响应时为空
  String? get initialErrorMessage => !_hasLoaded ? _errorMessage : null;

  /// 首次初始化时请求最新榜单，有缓存时保留内容并静默刷新
  Future<String?> initialize() {
    if (_isInitialized) return _activeFuture ?? Future.value(null);
    _isInitialized = true;
    return _load();
  }

  /// 刷新精炼预览数据，失败时保留已有条目并返回错误提示
  Future<String?> refresh() {
    return _load();
  }

  /// 执行预览拉取并合并进行中的重复请求
  Future<String?> _load() {
    if (_isDisposed) {
      return Future.value(null);
    }
    final existingFuture = _activeFuture;
    if (existingFuture != null) {
      return existingFuture;
    }
    final requestId = ++_activeRequestId;
    if (!_hasLoaded) {
      _isLoading = true;
      _errorMessage = null;
    }

    // 先登记 activeFuture 再同步通知，避免监听方在回调中重复发起请求
    final completer = Completer<String?>();
    _activeFuture = completer.future;
    _notifySafely();
    if (_isDisposed || requestId != _activeRequestId) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
      return _activeFuture ?? completer.future;
    }

    unawaited(_performLoad(requestId: requestId, completer: completer));
    return completer.future;
  }

  /// 发起单次第 1 页 5 条请求并更新控制器状态
  ///
  /// [requestId] 当前请求编号
  /// [completer] 当前请求对应的完成器
  Future<void> _performLoad({
    required int requestId,
    required Completer<String?> completer,
  }) async {
    String? errorResult;
    try {
      final page = await _repository.fetchRefineRankingPage(
        page: 1,
        pageSize: RankingRepository.refinePreviewPageSize,
        requireComplete: true,
      );
      if (_isDisposed || requestId != _activeRequestId) {
        return;
      }
      _hasLoaded = true;
      _items = List<TempleRefineRankingEntry>.unmodifiable(
        page.items.take(RankingRepository.refinePreviewPageSize),
      );
      _errorMessage = null;
      // 不等待持久化，先展示最新结果；仓库负责处理缓存写入失败
      unawaited(_repository.cacheRefinePreview(_items));
    } on ApiException catch (error) {
      if (error.kind == ApiExceptionKind.cancel ||
          _isDisposed ||
          requestId != _activeRequestId) {
        return;
      }
      errorResult = _recordError(error.message);
    } catch (error) {
      if (_isDisposed || requestId != _activeRequestId) {
        return;
      }
      errorResult = _recordError(_readableError(error));
    } finally {
      if (!_isDisposed && requestId == _activeRequestId) {
        _isLoading = false;
        _activeFuture = null;
        _notifySafely();
      }
      if (!completer.isCompleted) {
        completer.complete(errorResult);
      }
    }
  }

  /// 记录首次失败文案并返回提示给调用方
  ///
  /// [message] 用户可读的错误提示
  String _recordError(String message) {
    if (!_hasLoaded) {
      _errorMessage = message;
    }
    return message;
  }

  /// 将异常对象转换为简洁中文提示
  ///
  /// [error] 原始异常对象
  String _readableError(Object error) {
    if (error is StateError) {
      return error.message;
    }
    return '精炼排行加载失败，请稍后重试';
  }

  /// 在控制器未释放时通知监听方
  void _notifySafely() {
    if (_isDisposed) {
      return;
    }
    notifyListeners();
  }

  /// 释放控制器并使后续未完成响应失效
  @override
  void dispose() {
    _isDisposed = true;
    _activeRequestId += 1;
    _activeFuture = null;
    super.dispose();
  }
}
