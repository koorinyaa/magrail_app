import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/auth/tinygrail_auth_repository.dart';
import 'package:magrail_app/core/network/api_exception.dart';
import 'package:magrail_app/core/utils/user_error_message.dart';
import 'package:magrail_app/features/user/recap/repository/annual_recap_repository.dart';

/// 管理年度回顾加载、重试及账号变化后的数据清理
class AnnualRecapController extends ChangeNotifier {
  /// 创建与回顾页面同生命周期的状态控制器
  ///
  /// [repository] 年度回顾和海报图片仓库
  /// [authRepository] 当前小圣杯授权状态
  AnnualRecapController({
    required this._repository,
    required this._authRepository,
  }) {
    _authRepository.sessionChanges.addListener(_handleSessionChanged);
  }

  final AnnualRecapRepository _repository;
  final TinygrailAuthRepository _authRepository;
  final Set<CancelToken> _imageRequests = {};
  CancelToken? _reportRequest;
  int _revision = 0;
  int? _sessionGeneration;
  bool _closed = false;
  bool _loading = false;
  bool _needsAuthorization = false;
  Map<String, Object?>? _report;
  String? _errorMessage;

  /// 是否正在读取当前回顾
  bool get loading => _loading;

  /// 本次读取的回顾数据，尚未成功或会话失效时为空
  Map<String, Object?>? get report => _report;

  /// 当前页面的失败说明，可为空
  String? get errorMessage => _errorMessage;

  /// 是否需要通过现有授权入口恢复登录
  bool get needsAuthorization => _needsAuthorization;

  /// 本次回顾绑定的授权会话编号，未登录时为空
  int? get sessionGeneration => _sessionGeneration;

  /// 重新读取当前账号的回顾，取消此前请求并清除旧数据
  Future<void> load() async {
    if (_closed) return;
    final revision = ++_revision;
    _cancelRequests();
    _sessionGeneration = _authRepository.captureSessionGeneration();
    _loading = true;
    _needsAuthorization = false;
    _report = null;
    _errorMessage = null;
    notifyListeners();
    try {
      final hasSession = await _authRepository.hasSession();
      if (!_isCurrent(revision)) return;
      final generation = _authRepository.captureSessionGeneration();
      if (!hasSession || generation == null) {
        _invalidateSession('请先登录小圣杯后查看年度回顾');
        return;
      }
      _sessionGeneration = generation;
      final cancelToken = CancelToken();
      _reportRequest = cancelToken;
      final report = await _repository.fetchReport(
        sessionGeneration: generation,
        cancelToken: cancelToken,
      );
      if (!_isCurrent(revision) ||
          !_authRepository.isSessionGenerationCurrent(generation)) {
        return;
      }
      _report = report;
    } catch (error) {
      if (!_isCurrent(revision)) return;
      if (_isAuthorizationFailure(error)) {
        _invalidateSession('登录状态已失效，请重新授权');
        return;
      }
      _errorMessage = switch (error) {
        AnnualRecapException() => error.message,
        ApiException(statusCode: 403) => '加载失败，请检查登录状态或稍后重试。',
        ApiException(statusCode: 404 || 503) => '年度回顾服务暂时不可用，请稍后重试',
        _ => resolveUserErrorMessage(error, fallback: '年度回顾加载失败，请稍后重试'),
      };
    } finally {
      if (_isCurrent(revision)) {
        _loading = false;
        _reportRequest = null;
        notifyListeners();
      }
    }
  }

  /// 读取当前报告的海报图片，失败时允许网页降级为圣杯图案
  ///
  /// [key] 0 至 12 的图片编号
  /// [cancelToken] 网页取消等待或页面销毁时使用的取消令牌
  Future<Uint8List?> loadPoster(
    int key, {
    required CancelToken cancelToken,
  }) async {
    final generation = _sessionGeneration;
    final revision = _revision;
    if (_closed ||
        _report == null ||
        generation == null ||
        key < 0 ||
        key > 12) {
      return null;
    }
    _imageRequests.add(cancelToken);
    try {
      final bytes = await _repository.fetchPosterImage(
        key: key,
        sessionGeneration: generation,
        cancelToken: cancelToken,
      );
      if (!_isCurrent(revision) ||
          cancelToken.isCancelled ||
          !_authRepository.isSessionGenerationCurrent(generation)) {
        return null;
      }
      return bytes;
    } catch (error) {
      if (_isCurrent(revision) && _isAuthorizationFailure(error)) {
        _invalidateSession('登录状态已失效，请重新授权');
      }
      return null;
    } finally {
      _imageRequests.remove(cancelToken);
    }
  }

  /// 判断响应是否仍属于当前页面的这次读取
  ///
  /// [revision] 请求启动时记录的读取编号
  bool _isCurrent(int revision) => !_closed && revision == _revision;

  /// 判断请求是否因授权失效而无法继续
  ///
  /// [error] 仓库返回的异常
  bool _isAuthorizationFailure(Object error) =>
      error is ApiException &&
      (error.statusCode == 401 ||
          error.kind == ApiExceptionKind.sessionChanged);

  /// 账号变化后立即清空个人数据，不自动读取后来登录的账号
  void _handleSessionChanged() {
    final generation = _sessionGeneration;
    if (_closed ||
        generation == null ||
        _authRepository.isSessionGenerationCurrent(generation)) {
      return;
    }
    _invalidateSession('登录状态已变更，请重新打开年度回顾');
  }

  /// 取消正在处理的请求并使所有旧响应失效
  ///
  /// [message] 当前会话不可继续时的说明
  void _invalidateSession(String message) {
    _revision++;
    _cancelRequests();
    _sessionGeneration = null;
    _report = null;
    _loading = false;
    _needsAuthorization = true;
    _errorMessage = message;
    notifyListeners();
  }

  /// 取消报告和图片请求，释放页面关闭或重试后不再需要的资源
  void _cancelRequests() {
    _reportRequest?.cancel();
    _reportRequest = null;
    for (final token in _imageRequests.toList()) {
      token.cancel();
    }
    _imageRequests.clear();
  }

  /// 移除会话监听并取消尚未完成的请求
  @override
  void dispose() {
    _closed = true;
    _revision++;
    _authRepository.sessionChanges.removeListener(_handleSessionChanged);
    _cancelRequests();
    _report = null;
    super.dispose();
  }
}
