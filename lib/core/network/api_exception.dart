import 'package:dio/dio.dart';

/// API 异常类型
enum ApiExceptionKind {
  /// 未分类异常
  unknown,

  /// 连接、发送或接收超时
  timeout,

  /// 网络连接异常
  network,

  /// 证书校验失败
  badCertificate,

  /// 服务端返回错误状态码
  badResponse,

  /// 请求已取消
  cancel,

  /// 请求所属的授权会话已失效
  sessionChanged,
}

/// API 异常
class ApiException implements Exception {
  /// 创建 API 异常
  ///
  /// [message] 错误信息
  /// [statusCode] 服务端响应的 HTTP 状态码，可为空
  /// [kind] 异常类型
  const ApiException({
    required this.message,
    this.statusCode,
    this.kind = ApiExceptionKind.unknown,
  });

  /// 适合展示或记录的错误文案
  final String message;

  /// HTTP 状态码
  final int? statusCode;

  /// 异常类型
  final ApiExceptionKind kind;

  /// 将 Dio 异常归类并生成用户提示
  ///
  /// [error] Dio 异常
  factory ApiException.fromDio(DioException error) {
    final statusCode = error.response?.statusCode;
    final (message, kind) = switch (error.type) {
      DioExceptionType.connectionTimeout => (
        '连接服务器超时，请稍后重试',
        ApiExceptionKind.timeout,
      ),
      DioExceptionType.sendTimeout => (
        '请求发送超时，请稍后重试',
        ApiExceptionKind.timeout,
      ),
      DioExceptionType.receiveTimeout => (
        '服务器响应超时，请稍后重试',
        ApiExceptionKind.timeout,
      ),
      DioExceptionType.badCertificate => (
        '服务器证书校验失败',
        ApiExceptionKind.badCertificate,
      ),
      DioExceptionType.badResponse => (
        _badResponseMessage(statusCode),
        ApiExceptionKind.badResponse,
      ),
      DioExceptionType.cancel => ('请求已取消', ApiExceptionKind.cancel),
      DioExceptionType.connectionError => (
        '网络连接失败，请检查网络后重试',
        ApiExceptionKind.network,
      ),
      DioExceptionType.unknown => ('网络请求失败，请稍后重试', ApiExceptionKind.unknown),
    };

    return ApiException(message: message, statusCode: statusCode, kind: kind);
  }

  /// 返回含状态码、异常类型和提示的调试文本
  @override
  String toString() => 'ApiException($statusCode, $kind): $message';
}

/// 转换 HTTP 失败状态文案
///
/// [statusCode] 服务端响应的 HTTP 状态码，可为空
String _badResponseMessage(int? statusCode) {
  if (statusCode == null) {
    return '服务器响应异常，请稍后重试';
  }

  return switch (statusCode) {
    401 || 403 => '授权已过期，请重新授权',
    404 => '请求的内容不存在',
    429 => '请求过于频繁，请稍后重试',
    >= 500 => '服务器暂时不可用，请稍后重试',
    _ => '服务器响应异常，请稍后重试',
  };
}
