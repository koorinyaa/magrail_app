import 'package:dio/dio.dart';
import 'package:magrail_app/features/bot/model/bot_session.dart';

/// MagrailBot 专用请求仓库
class BotRepository {
  /// MagrailBot 正式服务地址
  static const String baseUrl = 'https://api.fuyuake.top';

  /// 创建 MagrailBot 请求仓库，禁止跟随重定向
  BotRepository()
    : _dio = Dio(
        BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 12),
          sendTimeout: const Duration(seconds: 25),
          receiveTimeout: const Duration(seconds: 30),
          followRedirects: false,
          responseType: ResponseType.json,
        ),
      );

  final Dio _dio;

  /// 向当前 MagrailBot 服务发起 JSON 请求
  ///
  /// [path] 服务内 API 路径
  /// [method] HTTP 方法
  /// [session] 当前 Bot 会话
  /// [body] JSON 请求正文
  /// [query] 接口定义的查询参数
  /// [configScope] 配置草稿建立时的权限范围
  /// [cancelToken] 请求取消标记
  Future<Map<String, Object?>> request(
    String path, {
    String method = 'GET',
    BotSession? session,
    Map<String, Object?>? body,
    Map<String, Object?>? query,
    String? configScope,
    CancelToken? cancelToken,
  }) async {
    if (!path.startsWith('/auth/') && !path.startsWith('/bot/')) {
      throw const BotApiException(message: 'MagrailBot 请求路径无效');
    }
    try {
      final response = await _dio.request<Object?>(
        path,
        data: body,
        queryParameters: query,
        cancelToken: cancelToken,
        options: Options(
          method: method,
          headers: {
            'Accept': 'application/json',
            if (session != null)
              'Authorization': 'Bearer ${session.accessToken}',
            if (session != null &&
                !const {'/auth/app/authorize', '/auth/session'}.contains(path))
              'MagrailBot-Account': '${session.userId}',
            'MagrailBot-Config-Scope': ?configScope,
          },
          contentType: body == null ? null : Headers.jsonContentType,
        ),
      );
      final data = response.data;
      if (data is Map<String, Object?> && !data.containsKey('error'))
        return data;
      throw BotApiException.fromResponse(
        data,
        response.statusCode,
        mayHaveWritten: method != 'GET',
      );
    } on DioException catch (error) {
      final response = error.response;
      throw BotApiException.fromResponse(
        response?.data,
        response?.statusCode,
        mayHaveWritten:
            method != 'GET' && error.type != DioExceptionType.badCertificate,
      );
    }
  }
}

/// 可安全用于界面提示的 Bot 请求失败
class BotApiException implements Exception {
  /// 创建不携带原始请求或响应的异常
  ///
  /// [message] 用户可见提示
  /// [reason] 服务端错误标识
  /// [statusCode] HTTP 状态码
  /// [isUnconfirmed] 请求可能已写入但结果未知
  const BotApiException({
    required this.message,
    this.reason,
    this.statusCode,
    this.isUnconfirmed = false,
  });

  /// 从服务端的安全业务错误字段提取提示
  ///
  /// [data] JSON 响应
  /// [statusCode] HTTP 状态码
  /// [mayHaveWritten] 请求是否可能产生写入
  factory BotApiException.fromResponse(
    Object? data,
    int? statusCode, {
    required bool mayHaveWritten,
  }) {
    final error = data is Map ? data['error'] : null;
    final reason = error is Map && error['reason'] is String
        ? error['reason'] as String
        : null;
    final message = error is Map && error['message'] is String
        ? error['message'] as String
        : null;
    final unconfirmed =
        mayHaveWritten &&
        (reason == 'save-unconfirmed' ||
            reason == 'login-unconfirmed' ||
            reason == 'logout-unconfirmed' ||
            reason == 'request-timeout' ||
            (reason == null &&
                (statusCode == null ||
                    statusCode >= 500 ||
                    (statusCode >= 200 && statusCode < 300))));
    return BotApiException(
      message:
          message ??
          (unconfirmed ? '操作结果暂时无法确认，请刷新核对' : '暂时无法连接 MagrailBot，请重试'),
      reason: reason,
      statusCode: statusCode,
      isUnconfirmed: unconfirmed,
    );
  }

  /// 用户可见提示
  final String message;

  /// 服务端错误标识
  final String? reason;

  /// HTTP 状态码
  final int? statusCode;

  /// 是否须重新读取结果后才允许重试写入
  final bool isUnconfirmed;

  /// 返回可安全展示的错误说明
  @override
  String toString() => message;
}
