import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:magrail_app/core/network/api_client.dart';
import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/features/duel/model/duel_state.dart';

/// 服务端明确返回的对战错误
class DuelRejected implements Exception {
  /// 保存服务端返回的原因
  ///
  /// [message] 对战操作失败说明
  const DuelRejected(this.message);

  /// 服务端返回的失败原因
  final String message;
}

/// 圣殿对战正式接口
class DuelRepository {
  /// 使用应用已授权的 Tinygrail 客户端
  ///
  /// [_apiClient] Tinygrail API 客户端
  const DuelRepository(this._apiClient);

  final ApiClient _apiClient;

  /// 读取大厅及当前对局
  ///
  /// [generation] 当前授权会话编号
  /// [cancelToken] 关闭读取弹窗时用于取消查询
  Future<DuelLobby> lobby(int generation, CancelToken cancelToken) async {
    final response = await _apiClient.getJsonResponse(
      'duel/lobby',
      expectedSessionGeneration: generation,
      cancelToken: cancelToken,
      followRedirects: false,
    );
    return DuelLobby.fromJson(_value(response));
  }

  /// 从账号近期战报查找已经结束的免费局
  ///
  /// [match] 中断前已知的服务端对局编号
  /// [generation] 当前授权会话编号
  /// [cancelToken] 关闭弹窗时用于取消查询
  Future<String?> historyOutcome(
    String match,
    int generation,
    CancelToken cancelToken,
  ) async {
    final response = await _apiClient.getJsonResponse(
      'duel/history',
      expectedSessionGeneration: generation,
      cancelToken: cancelToken,
      followRedirects: false,
    );
    final envelope = TinygrailResponseParser.asObjectMap(response.data);
    final records = envelope?['Value'];
    if (response.statusCode != 200 ||
        envelope?['State'] != 0 ||
        records is! List) {
      return null;
    }
    for (final entry in records) {
      final record = TinygrailResponseParser.asObjectMap(entry);
      if (record?['id']?.toString() != match) continue;
      final outcome = record?['outcome'];
      if (outcome is num) {
        return outcome > 0
            ? '胜利'
            : outcome < 0
            ? '惜败'
            : '平局';
      }
    }
    return null;
  }

  /// 提交一次对战操作，重复请求由大厅状态恢复
  ///
  /// [operation] 对战接口路径片段
  /// [lobby] 提供当前服务端账户
  /// [seat] 提交时所依据的对局版本
  /// [generation] 当前授权会话编号
  /// [data] 操作所需的参数
  Future<Map<String, Object?>> send(
    String operation,
    DuelLobby lobby,
    DuelSeat seat,
    int generation, {
    Map<String, Object?> data = const {},
  }) async {
    final random = math.Random.secure();
    final requestId = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final response = await _apiClient.postJsonResponse(
      'duel/$operation',
      data: {
        ...data,
        'owner': lobby.owner,
        'revision': seat.revision,
        'requestId': requestId,
      },
      expectedSessionGeneration: generation,
      allowAuthRetry: false,
      followRedirects: false,
    );
    final value = _value(response);
    if (value['repeated'] == true) {
      throw const FormatException('该操作已处理，请核对最新进度');
    }
    return value;
  }

  /// 解析对战响应并保留服务端的明确拒绝原因
  ///
  /// [response] 包含 HTTP 状态与接口响应的结果
  Map<String, Object?> _value(ApiJsonResponse response) {
    final envelope = TinygrailResponseParser.asObjectMap(response.data);
    if (response.statusCode != 200 ||
        envelope == null ||
        envelope['State'] is! num) {
      throw const FormatException('暂时无法确认对战响应');
    }
    final parsed = TinygrailResponse<Map<String, Object?>>.fromJson(
      envelope,
      TinygrailResponseParser.asObjectMap,
    );
    if (!parsed.isSuccess) {
      throw DuelRejected(parsed.message ?? '暂时无法处理对战请求');
    }
    return parsed.value ?? (throw const FormatException('对战响应缺少数据'));
  }
}
