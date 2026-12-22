import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:magrail_app/core/network/api_client.dart';
import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/core/utils/user_error_message.dart';

/// 年度回顾接口返回的业务说明
class AnnualRecapException implements Exception {
  /// 保存可展示的业务说明
  ///
  /// [message] 已清理的服务端说明
  const AnnualRecapException(this.message);

  /// 已清理的服务端说明
  final String message;
}

/// 读取当前账号的年度回顾和海报图片，不持久化个人数据
class AnnualRecapRepository {
  /// 复用小圣杯鉴权客户端
  ///
  /// [apiClient] 带请求队列和会话校验的客户端
  const AnnualRecapRepository(this._apiClient);

  final ApiClient _apiClient;

  // 海报源图仅用于本地绘制，限制单张下载以控制解码和桥接内存
  static const _maximumImageBytes = 10 * 1024 * 1024;

  /// 读取整份回顾，禁用缓存并保留服务端业务说明
  ///
  /// [sessionGeneration] 进入页面时绑定的授权会话编号
  /// [cancelToken] 重试、关闭或账号变化时取消请求
  Future<Map<String, Object?>> fetchReport({
    required int sessionGeneration,
    required CancelToken cancelToken,
  }) async {
    final response = await _apiClient.getJsonResponse(
      'recap/2026',
      headers: const {'Cache-Control': 'no-cache'},
      expectedSessionGeneration: sessionGeneration,
      cancelToken: cancelToken,
      followRedirects: false,
      receiveTimeout: const Duration(seconds: 30),
    );
    final envelope = TinygrailResponseParser.asObjectMap(response.data);
    if (response.statusCode != 200 || envelope?['State'] is! int) {
      throw const FormatException('年度回顾响应无效');
    }
    final report = TinygrailResponseParser.asObjectMap(envelope!['Value']);
    // 业务失败或缺少回顾数据时，优先使用服务端说明作为失败提示
    if (envelope['State'] != 0 || report == null) {
      final message = envelope['Message'];
      throw AnnualRecapException(
        message is String
            ? resolveUserErrorMessage(
                StateError(message),
                fallback: '暂时无法生成年度回顾，请稍后重试',
              )
            : '暂时无法生成年度回顾，请稍后重试',
      );
    }
    return Map<String, Object?>.unmodifiable(report);
  }

  /// 按回顾图片编号读取海报源图，校验类型与文件签名
  ///
  /// [key] 海报源图编号，范围为 0 至 12
  /// [sessionGeneration] 当前回顾所属的授权会话编号
  /// [cancelToken] 图片不再需要、页面关闭或账号变化时取消请求
  Future<Uint8List> fetchPosterImage({
    required int key,
    required int sessionGeneration,
    required CancelToken cancelToken,
  }) async {
    if (key < 0 || key > 12) throw ArgumentError.value(key, 'key');
    final response = await _apiClient.getBytesResponse(
      'recap/2026/poster/$key',
      expectedSessionGeneration: sessionGeneration,
      cancelToken: cancelToken,
      maxBytes: _maximumImageBytes,
    );
    final bytes = response.bytes;
    final type = response.contentType?.split(';').first.trim().toLowerCase();
    final signature = _imageType(bytes);
    if (response.statusCode != 200 || signature == null || type != signature) {
      throw const FormatException('年度回顾图片格式无效');
    }
    return bytes;
  }

  /// 根据图片文件头识别允许解码的类型
  ///
  /// [bytes] 服务端返回的图片字节
  static String? _imageType(Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0d &&
        bytes[5] == 0x0a &&
        bytes[6] == 0x1a &&
        bytes[7] == 0x0a) {
      return 'image/png';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return 'image/jpeg';
    }
    if (bytes.length >= 6 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38 &&
        (bytes[4] == 0x37 || bytes[4] == 0x39) &&
        bytes[5] == 0x61) {
      return 'image/gif';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return null;
  }
}
