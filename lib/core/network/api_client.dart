import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:magrail_app/core/auth/tinygrail_auth_repository.dart';

import 'api_exception.dart';

/// 保留 HTTP 状态码和响应数据，供调用方同时检查传输与业务结果
class ApiJsonResponse {
  /// 创建 JSON 响应
  ///
  /// [statusCode] 服务端返回的 HTTP 状态码
  /// [data] 服务端返回的原始响应体
  const ApiJsonResponse({required this.statusCode, required this.data});

  /// 服务端返回的 HTTP 状态码
  final int? statusCode;

  /// 服务端返回的原始响应体
  final Object? data;
}

/// 保留二进制响应的状态码、内容类型和字节
class ApiBytesResponse {
  /// 创建二进制响应
  ///
  /// [statusCode] 服务端返回的 HTTP 状态码
  /// [contentType] 服务端声明的内容类型，可为空
  /// [bytes] 收到的响应字节
  const ApiBytesResponse({
    required this.statusCode,
    required this.contentType,
    required this.bytes,
  });

  /// 服务端返回的 HTTP 状态码
  final int? statusCode;

  /// 服务端声明的内容类型，可为空
  final String? contentType;

  /// 收到的响应字节
  final Uint8List bytes;
}

/// Tinygrail API 客户端
class ApiClient {
  /// 创建 API 客户端
  ///
  /// [_dio] Dio 实例
  /// [_readSessionGeneration] 读取当前授权会话编号，供发送前校验请求归属
  ApiClient(this._dio, {required this._readSessionGeneration}) {
    // 在鉴权拦截器选择凭据后再次校验，避免旧请求使用后来切换的账号
    _dio.interceptors.add(
      InterceptorsWrapper(onRequest: _validateRequestSession),
    );
  }

  // 服务端最多允许 10 个并发，业务请求限制为 8 个，为授权等直连请求留出余量
  static const int _maxConcurrentRequests = 8;
  // 仅共享客户端请求携带会话标记，授权直连请求继续使用现有流程
  static const String _sessionGenerationKey = 'magrailSessionGeneration';

  final Dio _dio;
  final int? Function() _readSessionGeneration;
  // GET 与 POST 共用名额，释放时优先交给已排队的请求
  final Queue<Completer<void>> _waitingRequests = Queue<Completer<void>>();
  int _activeRequestCount = 0;

  /// 排队发送 GET 请求并返回响应数据
  ///
  /// [T] 期望的响应数据类型
  /// [path] API 路径
  /// [queryParameters] URL 查询参数
  /// [cancelToken] 本次 GET 请求的取消令牌
  Future<T> getJson<T>(
    String path, {
    Map<String, Object?>? queryParameters,
    CancelToken? cancelToken,
  }) async {
    final response = await _runQueued<Response<T>>(
      (sessionGeneration) => _dio.get<T>(
        path,
        options: Options(extra: {_sessionGenerationKey: sessionGeneration}),
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      ),
      cancelToken: cancelToken,
    );
    return response.data as T;
  }

  /// 排队发送 GET 请求并返回 HTTP 状态码和响应数据
  ///
  /// [path] API 路径
  /// [queryParameters] URL 查询参数
  /// [headers] 附加请求头
  /// [expectedSessionGeneration] 请求所属的授权会话编号，可为空
  /// [cancelToken] 本次 GET 请求的取消令牌
  /// [followRedirects] 是否跟随服务端重定向
  /// [receiveTimeout] 本次接收超时，可为空，为空时沿用客户端配置
  Future<ApiJsonResponse> getJsonResponse(
    String path, {
    Map<String, Object?>? queryParameters,
    Map<String, Object?>? headers,
    int? expectedSessionGeneration,
    CancelToken? cancelToken,
    bool followRedirects = true,
    Duration? receiveTimeout,
  }) async {
    final response = await _runQueued<Response<Object?>>(
      (sessionGeneration) => _dio.get<Object?>(
        path,
        options: Options(
          headers: headers,
          followRedirects: followRedirects,
          receiveTimeout: receiveTimeout,
          extra: _buildResponseExtra(
            sessionGeneration: sessionGeneration,
            expectedSessionGeneration: expectedSessionGeneration,
            allowAuthRetry: true,
          ),
        ),
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      ),
      expectedSessionGeneration: expectedSessionGeneration,
      cancelToken: cancelToken,
    );
    return ApiJsonResponse(
      statusCode: response.statusCode,
      data: response.data,
    );
  }

  /// 排队读取有大小限制的二进制响应，禁止跟随重定向
  ///
  /// [path] API 路径
  /// [expectedSessionGeneration] 本次请求所属的授权会话编号
  /// [cancelToken] 排队和接收期间使用的取消令牌
  /// [maxBytes] 响应字节数上限，超过后取消请求，须为正数
  /// [receiveTimeout] 本次接收超时，默认 15 秒
  Future<ApiBytesResponse> getBytesResponse(
    String path, {
    required int expectedSessionGeneration,
    required CancelToken cancelToken,
    required int maxBytes,
    Duration receiveTimeout = const Duration(seconds: 15),
  }) async {
    if (maxBytes <= 0) throw ArgumentError.value(maxBytes, 'maxBytes');
    var exceeded = false;
    try {
      final response = await _runQueued<Response<List<int>>>(
        (sessionGeneration) => _dio.get<List<int>>(
          path,
          options: Options(
            responseType: ResponseType.bytes,
            followRedirects: false,
            receiveTimeout: receiveTimeout,
            headers: const {'Cache-Control': 'no-cache'},
            extra: _buildResponseExtra(
              sessionGeneration: sessionGeneration,
              expectedSessionGeneration: expectedSessionGeneration,
              allowAuthRetry: true,
            ),
          ),
          cancelToken: cancelToken,
          onReceiveProgress: (received, total) {
            // 及时终止超大响应，避免完成下载后才发现超出内存预算
            if (received > maxBytes || total > maxBytes) {
              exceeded = true;
              cancelToken.cancel();
            }
          },
        ),
        expectedSessionGeneration: expectedSessionGeneration,
        cancelToken: cancelToken,
      );
      if (expectedSessionGeneration != _readSessionGeneration()) {
        throw const ApiException(
          message: '授权状态已变更，请重试',
          kind: ApiExceptionKind.sessionChanged,
        );
      }
      final bytes = response.data;
      if (exceeded || bytes == null || bytes.length > maxBytes) {
        throw const FormatException('图片数据无效或超出大小限制');
      }
      return ApiBytesResponse(
        statusCode: response.statusCode,
        contentType: response.headers.value(Headers.contentTypeHeader),
        bytes: Uint8List.fromList(bytes),
      );
    } catch (_) {
      if (exceeded) {
        throw const FormatException('图片超出大小限制');
      }
      rethrow;
    }
  }

  /// 排队发送 POST JSON 请求并返回响应数据
  ///
  /// [T] 期望的响应数据类型
  /// [path] API 路径
  /// [data] 请求体数据，会在发送前序列化为 JSON
  /// [queryParameters] URL 查询参数
  Future<T> postJson<T>(
    String path, {
    Object? data,
    Map<String, Object?>? queryParameters,
  }) async {
    final encodedData = data == null ? null : jsonEncode(data);
    final response = await _runQueued<Response<T>>(
      (sessionGeneration) => _dio.post<T>(
        path,
        data: encodedData,
        options: Options(
          contentType: Headers.jsonContentType,
          extra: {_sessionGenerationKey: sessionGeneration},
        ),
        queryParameters: queryParameters,
      ),
    );
    return response.data as T;
  }

  /// 排队发送 POST JSON 请求并返回 HTTP 状态码和响应数据
  ///
  /// [path] API 路径
  /// [data] 请求体数据，会在发送前序列化为 JSON
  /// [queryParameters] URL 查询参数
  /// [headers] 附加请求头
  /// [expectedSessionGeneration] 请求所属的授权会话编号，可为空
  /// [allowAuthRetry] Cookie 验证失败后是否允许改用访问令牌重发
  /// [followRedirects] 是否跟随服务端重定向
  Future<ApiJsonResponse> postJsonResponse(
    String path, {
    Object? data,
    Map<String, Object?>? queryParameters,
    Map<String, Object?>? headers,
    int? expectedSessionGeneration,
    bool allowAuthRetry = true,
    bool followRedirects = true,
  }) async {
    final encodedData = data == null ? null : jsonEncode(data);
    final response = await _runQueued<Response<Object?>>(
      (sessionGeneration) => _dio.post<Object?>(
        path,
        data: encodedData,
        options: Options(
          contentType: Headers.jsonContentType,
          headers: headers,
          followRedirects: followRedirects,
          extra: _buildResponseExtra(
            sessionGeneration: sessionGeneration,
            expectedSessionGeneration: expectedSessionGeneration,
            allowAuthRetry: allowAuthRetry,
          ),
        ),
        queryParameters: queryParameters,
      ),
      expectedSessionGeneration: expectedSessionGeneration,
    );
    return ApiJsonResponse(
      statusCode: response.statusCode,
      data: response.data,
    );
  }

  /// 写入会话校验与凭据重试所需的请求标记
  ///
  /// [sessionGeneration] 排队时绑定的授权会话编号
  /// [expectedSessionGeneration] 调用方指定的授权会话编号，可为空
  /// [allowAuthRetry] Cookie 验证失败后是否允许改用访问令牌重发
  Map<String, Object?> _buildResponseExtra({
    required int? sessionGeneration,
    required int? expectedSessionGeneration,
    required bool allowAuthRetry,
  }) {
    return <String, Object?>{
      _sessionGenerationKey: sessionGeneration,
      TinygrailAuthRepository.requestGenerationExtraKey:
          ?expectedSessionGeneration,
      if (!allowAuthRetry)
        TinygrailAuthRepository.disableAuthRetryExtraKey: true,
    };
  }

  /// 取得请求名额，核对授权会话后发送，完成或失败均释放名额
  ///
  /// [R] 请求返回值的类型
  /// [request] 取得名额后发送的请求
  /// [expectedSessionGeneration] 调用方指定的授权会话编号，可为空
  /// [cancelToken] 排队与发送期间使用的取消令牌
  Future<R> _runQueued<R>(
    Future<R> Function(int? sessionGeneration) request, {
    int? expectedSessionGeneration,
    CancelToken? cancelToken,
  }) async {
    final currentGeneration = _readSessionGeneration();
    if (expectedSessionGeneration != null &&
        expectedSessionGeneration != currentGeneration) {
      throw const ApiException(
        message: '授权状态已变更，请重试',
        kind: ApiExceptionKind.sessionChanged,
      );
    }
    final sessionGeneration = expectedSessionGeneration ?? currentGeneration;
    try {
      await _acquireRequestSlot(cancelToken);
      try {
        final cancelError = cancelToken?.cancelError;
        if (cancelError != null) throw cancelError;
        // 排队期间退出或切换会话后，不再携带新会话凭据发送旧请求
        if (sessionGeneration != _readSessionGeneration()) {
          throw const ApiException(
            message: '授权状态已变更，请重试',
            kind: ApiExceptionKind.sessionChanged,
          );
        }
        return await request(sessionGeneration);
      } finally {
        // 成功、异常、超时及发送期间取消均需释放名额
        _releaseRequestSlot();
      }
    } on DioException catch (error) {
      final sessionError = error.error;
      if (sessionError is ApiException) throw sessionError;
      throw ApiException.fromDio(error);
    }
  }

  /// 在凭据选择完成后阻止会话已变更的请求发送
  ///
  /// [options] 包含共享客户端会话标记的请求配置
  /// [handler] Dio 请求拦截处理器
  void _validateRequestSession(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    if (options.extra.containsKey(_sessionGenerationKey) &&
        options.extra[_sessionGenerationKey] != _readSessionGeneration()) {
      handler.reject(
        DioException(
          requestOptions: options,
          error: const ApiException(
            message: '授权状态已变更，请重试',
            kind: ApiExceptionKind.sessionChanged,
          ),
        ),
      );
      return;
    }
    handler.next(options);
  }

  /// 等待可用请求名额，排队取消时立即移出队列
  ///
  /// [cancelToken] 本次请求的取消令牌
  Future<void> _acquireRequestSlot(CancelToken? cancelToken) async {
    final cancelError = cancelToken?.cancelError;
    if (cancelError != null) throw cancelError;
    if (_activeRequestCount < _maxConcurrentRequests) {
      _activeRequestCount += 1;
      return;
    }

    final waiter = Completer<void>();
    _waitingRequests.addLast(waiter);
    unawaited(
      cancelToken?.whenCancel.then((error) {
        if (_waitingRequests.remove(waiter)) waiter.completeError(error);
      }),
    );
    await waiter.future;
  }

  /// 按排队顺序移交名额，无人排队时归还名额并减少占用计数
  void _releaseRequestSlot() {
    if (_waitingRequests.isNotEmpty) {
      _waitingRequests.removeFirst().complete();
    } else {
      _activeRequestCount -= 1;
    }
  }
}
