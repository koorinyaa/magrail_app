import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:magrail_app/core/network/api_client.dart';
import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/features/chara/model/tinygrail_character_reward_item.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';

/// 圣殿资产魔法道具仓库
final class TempleAssetMagicRepository {
  /// 创建圣殿资产魔法道具仓库
  ///
  /// [apiClient] Tinygrail API 客户端
  const TempleAssetMagicRepository({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  /// 使用混沌魔方
  ///
  /// [consumeCharacterId] 消耗固定资产的角色 ID
  Future<TinygrailCharacterRewardItem> useChaosCube({
    required int consumeCharacterId,
  }) {
    return _submitDrawAction(
      path: 'magic/chaos/$consumeCharacterId',
      fallbackMessage: '混沌魔方使用失败',
    );
  }

  /// 使用虚空道标
  ///
  /// [consumeCharacterId] 消耗固定资产的角色 ID
  /// [targetCharacterId] 获得股份的目标角色 ID
  Future<TinygrailCharacterRewardItem> useGuidepost({
    required int consumeCharacterId,
    required int targetCharacterId,
  }) {
    return _submitDrawAction(
      path: 'magic/guidepost/$consumeCharacterId/$targetCharacterId',
      fallbackMessage: '虚空道标使用失败',
    );
  }

  /// 使用鲤鱼之眼
  ///
  /// [consumeCharacterId] 消耗固定资产的角色 ID
  /// [targetCharacterId] 从幻想乡转移的目标角色 ID
  Future<String> useFisheye({
    required int consumeCharacterId,
    required int targetCharacterId,
  }) {
    return _submitStringAction(
      path: 'magic/fisheye/$consumeCharacterId/$targetCharacterId',
      fallbackMessage: '鲤鱼之眼使用失败',
      successMessage: '鲤鱼之眼使用成功',
    );
  }

  /// 使用星光碎片
  ///
  /// [consumeCharacterId] 消耗活股的角色 ID
  /// [targetCharacterId] 补填或降塔的目标角色 ID
  /// [amount] 消耗数量
  /// [isDownSacrifices] 是否降低固定资产上限
  Future<String> useStardust({
    required int consumeCharacterId,
    required int targetCharacterId,
    required int amount,
    bool isDownSacrifices = false,
  }) {
    final actionPath = isDownSacrifices ? 'magic/stardust2' : 'magic/stardust';
    return _submitStringAction(
      path: '$actionPath/$consumeCharacterId/$targetCharacterId/$amount/false',
      fallbackMessage: '星光碎片使用失败',
      successMessage: '星光碎片使用成功',
    );
  }

  /// 使用闪光结晶
  ///
  /// [consumeCharacterId] 发起攻击的圣殿角色 ID
  /// [targetCharacterId] 被攻击的目标角色 ID
  Future<String> useStarbreak({
    required int consumeCharacterId,
    required int targetCharacterId,
  }) {
    return _submitStringAction(
      path: 'magic/starbreak/$consumeCharacterId/$targetCharacterId',
      fallbackMessage: '闪光结晶使用失败',
      successMessage: '闪光结晶使用成功',
    );
  }

  /// 转换圣殿星之力
  ///
  /// [characterId] 角色 ID
  /// [amount] 转换数量
  Future<String> convertStarForces({
    required int characterId,
    required int amount,
  }) {
    return _submitStringAction(
      path: 'chara/star/$characterId/$amount',
      fallbackMessage: '星之力转换失败',
      successMessage: '星之力转换成功',
    );
  }

  static const Map<String, Object?> _refineGetHeaders = <String, Object?>{
    'Accept': 'application/json',
    'Cache-Control': 'no-cache',
  };

  static const Map<String, Object?> _refinePostHeaders = <String, Object?>{
    'Accept': 'application/json',
  };

  /// 读取圣殿精炼面板，要求服务端返回最新状态
  ///
  /// [characterId] 圣殿对应的角色 ID
  /// [sessionGeneration] 打开精炼页时绑定的授权会话编号
  /// [cancelToken] 本次请求的取消令牌，可为空
  Future<TempleRefinePanel> fetchRefineV2Panel({
    required int characterId,
    required int sessionGeneration,
    CancelToken? cancelToken,
  }) async {
    if (characterId <= 0) {
      throw StateError('缺少有效的圣殿角色 ID');
    }

    final response = await _apiClient.getJsonResponse(
      'magic/refine/v2/$characterId',
      headers: _refineGetHeaders,
      expectedSessionGeneration: sessionGeneration,
      cancelToken: cancelToken,
    );
    final panel = TinygrailResponseParser.asObjectMap(
      _parseRefineV2SuccessValue(response),
    );
    if (panel == null) {
      throw const TempleRefineProtocolException('精炼面板数据格式无效');
    }
    return TempleRefinePanel.fromJson(panel);
  }

  /// 读取指定记录 ID 之前的精炼历史
  ///
  /// [characterId] 圣殿对应的角色 ID
  /// [beforeId] 当前已加载最旧一条记录的正整数 ID
  /// [sessionGeneration] 打开精炼页时绑定的授权会话编号
  /// [cancelToken] 本次请求的取消令牌，可为空
  Future<List<TempleRefineRecord>> fetchRefineV2History({
    required int characterId,
    required int beforeId,
    required int sessionGeneration,
    CancelToken? cancelToken,
  }) async {
    if (characterId <= 0) {
      throw StateError('缺少有效的圣殿角色 ID');
    }
    if (beforeId <= 0) {
      throw StateError('历史记录游标必须为正整数');
    }

    final response = await _apiClient.getJsonResponse(
      'magic/refine/v2/$characterId',
      queryParameters: <String, Object?>{'before': beforeId},
      headers: _refineGetHeaders,
      expectedSessionGeneration: sessionGeneration,
      cancelToken: cancelToken,
    );
    final value = _parseRefineV2SuccessValue(response);
    if (value is! List) {
      throw const TempleRefineProtocolException('精炼历史数据格式无效');
    }

    return List<TempleRefineRecord>.unmodifiable(
      value.map((rawItem) {
        final record = TinygrailResponseParser.asObjectMap(rawItem);
        if (record == null) {
          throw const TempleRefineProtocolException('精炼历史条目格式无效');
        }
        return TempleRefineRecord.fromJson(record);
      }),
    );
  }

  /// 提交一次精炼请求，并核对结算记录中的圣殿、账号和精炼模式
  /// 收到 401 时不自动切换凭据重发
  ///
  /// [characterId] 圣殿对应的角色 ID
  /// [mode] 本次确认提交的精炼模式
  /// [quote] 最新精炼面板返回的提交凭证，须原样回传
  /// [acceptLegacyRisk] 用户是否已确认继承等级的首次精炼风险
  /// [sessionGeneration] 打开精炼页时绑定的授权会话编号
  /// [expectedUserId] 已验证的当前账号用户 ID，可为空
  /// [expectedTempleId] 当前圣殿 ID，可为空
  Future<TempleRefineSettlement> submitRefineV2({
    required int characterId,
    required TempleRefineMode mode,
    required String quote,
    required bool acceptLegacyRisk,
    required int sessionGeneration,
    int? expectedUserId,
    int? expectedTempleId,
  }) async {
    if (characterId <= 0) {
      throw StateError('缺少有效的圣殿角色 ID');
    }
    if (quote.isEmpty) {
      throw StateError('精炼数据不完整，请刷新后重试');
    }

    // 精炼结算会扣费，禁止鉴权拦截器在 401 时用令牌自动重发
    final response = await _apiClient.postJsonResponse(
      'magic/refine/v2/$characterId',
      data: <String, Object?>{
        'Mode': mode.code,
        'Quote': quote,
        'AcceptLegacyRisk': acceptLegacyRisk,
      },
      headers: _refinePostHeaders,
      expectedSessionGeneration: sessionGeneration,
      allowAuthRetry: false,
    );
    final value = TinygrailResponseParser.asObjectMap(
      _parseRefineV2SuccessValue(response),
    );
    if (value == null) {
      throw const TempleRefineProtocolException('精炼结算返回格式无效');
    }
    final panel = TempleRefinePanel.fromJson(value);
    if (panel.history.isEmpty) {
      throw const TempleRefineProtocolException('结算响应缺少最新精炼记录');
    }
    final latestRecord = panel.history.first;
    if (latestRecord.characterId != characterId) {
      throw const TempleRefineProtocolException('结算记录与当前圣殿不匹配');
    }
    if (latestRecord.userId <= 0 ||
        (expectedUserId != null &&
            expectedUserId > 0 &&
            latestRecord.userId != expectedUserId)) {
      throw const TempleRefineProtocolException('结算记录与当前账号不匹配');
    }
    if (expectedTempleId != null &&
        expectedTempleId > 0 &&
        latestRecord.templeId > 0 &&
        latestRecord.templeId != expectedTempleId) {
      throw const TempleRefineProtocolException('结算记录与当前圣殿不匹配');
    }
    if (latestRecord.mode != mode) {
      throw const TempleRefineProtocolException('结算记录与所选模式不匹配');
    }

    return TempleRefineSettlement(panel: panel, record: latestRecord);
  }

  /// 读取精炼接口响应的 Value 字段，要求 HTTP 状态码为 200 且 State 为 0
  /// State 为 1 时抛出业务错误，缺少数据或其他状态按协议异常处理
  ///
  /// [response] 包含 HTTP 状态码的原始接口响应
  Object _parseRefineV2SuccessValue(ApiJsonResponse response) {
    if (response.statusCode != 200) {
      throw const TempleRefineProtocolException('精炼接口返回异常状态');
    }

    final Object? decoded;
    if (response.data is Map) {
      decoded = response.data;
    } else if (response.data is String) {
      try {
        decoded = jsonDecode(response.data! as String);
      } catch (_) {
        throw const TempleRefineProtocolException('精炼接口响应无法解析');
      }
    } else {
      throw const TempleRefineProtocolException('精炼接口响应格式无效');
    }

    final json = TinygrailResponseParser.asObjectMap(decoded);
    if (json == null) {
      throw const TempleRefineProtocolException('精炼接口响应不是有效对象');
    }

    final rawState = json['State'];
    if (rawState is! int) {
      throw const TempleRefineProtocolException('精炼接口缺少有效 State 字段');
    }
    if (rawState == 1) {
      final rawMessage = json['Message'];
      final trimmed = rawMessage is String ? rawMessage.trim() : '';
      throw TempleRefineBusinessException(
        trimmed.isNotEmpty ? trimmed : '精炼操作未完成',
      );
    }
    if (rawState != 0) {
      throw const TempleRefineProtocolException('精炼接口返回未知业务状态');
    }

    final value = json['Value'];
    if (value == null) {
      throw const TempleRefineProtocolException('精炼接口缺少有效 Value 数据');
    }
    return value;
  }

  /// 提交抽取类魔法道具
  ///
  /// [path] API 路径
  /// [fallbackMessage] 接口失败兜底文案
  Future<TinygrailCharacterRewardItem> _submitDrawAction({
    required String path,
    required String fallbackMessage,
  }) async {
    final json = await _apiClient.postJson<Map<String, Object?>>(path);
    final response = TinygrailResponse<TinygrailCharacterRewardItem>.fromJson(
      json,
      (value) {
        final valueJson = TinygrailResponseParser.asObjectMap(value);
        if (valueJson == null) {
          return null;
        }

        return TinygrailCharacterRewardItem.fromJson(valueJson);
      },
    );

    final result = response.value;
    if (!response.isSuccess || result == null) {
      throw StateError(response.message ?? fallbackMessage);
    }

    return result;
  }

  /// 提交返回文本的圣殿资产魔法道具操作
  ///
  /// [path] API 路径
  /// [fallbackMessage] 接口失败兜底文案
  /// [successMessage] 接口成功兜底文案
  Future<String> _submitStringAction({
    required String path,
    required String fallbackMessage,
    required String successMessage,
  }) async {
    final json = await _apiClient.postJson<Map<String, Object?>>(path);
    final response = TinygrailResponse<String>.fromJson(
      json,
      TinygrailResponseParser.asNullableString,
    );

    if (!response.isSuccess) {
      throw StateError(response.message ?? fallbackMessage);
    }

    return response.value ?? response.message ?? successMessage;
  }
}
