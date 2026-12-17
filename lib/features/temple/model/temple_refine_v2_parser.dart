import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';

/// 圣殿精炼协议或响应结构异常
final class TempleRefineProtocolException implements Exception {
  /// 创建圣殿精炼协议异常
  ///
  /// [message] 适合提示或排查的错误说明
  const TempleRefineProtocolException(this.message);

  /// 错误说明
  final String message;

  /// 返回调试文本
  @override
  String toString() => 'TempleRefineProtocolException: $message';
}

/// 圣殿精炼接口返回的业务错误（HTTP 200 且 State 为 1）
final class TempleRefineBusinessException implements Exception {
  /// 创建圣殿精炼业务错误
  ///
  /// [message] 适合提示的服务端错误文案
  const TempleRefineBusinessException(this.message);

  /// 适合提示的服务端错误文案
  final String message;

  /// 返回调试文本
  @override
  String toString() => 'TempleRefineBusinessException: $message';
}

/// 精炼接口的字段解析与校验
final class TempleRefineJsonParser {
  /// 禁止实例化
  const TempleRefineJsonParser._();

  /// 读取 JSON 对象并将 key 转成字符串
  ///
  /// [raw] 待校验原始值
  /// [fieldName] 字段名称
  static Map<String, Object?> requireObjectMap(Object? raw, String fieldName) {
    final json = TinygrailResponseParser.asObjectMap(raw);
    if (json == null) {
      throw TempleRefineProtocolException('$fieldName 字段格式无效');
    }
    return json;
  }

  /// 读取整数并按传入的上下限校验
  ///
  /// [json] 原始对象
  /// [key] 字段名称
  /// [min] 最小允许值，可为空
  /// [max] 最大允许值，可为空
  static int requireStrictInt(
    Map<String, Object?> json,
    String key, {
    int? min,
    int? max,
  }) {
    final raw = json[key];
    if (raw is! int) {
      throw TempleRefineProtocolException('$key 字段不是有效整数');
    }
    if (min != null && raw < min) {
      throw TempleRefineProtocolException('$key 字段超出下限');
    }
    if (max != null && raw > max) {
      throw TempleRefineProtocolException('$key 字段超出上限');
    }
    return raw;
  }

  /// 读取有限数值，保留可能为负的账户余额
  ///
  /// [json] 原始对象
  /// [key] 字段名称
  static double requireStrictFiniteDouble(
    Map<String, Object?> json,
    String key,
  ) {
    final raw = json[key];
    final double value;
    if (raw is int) {
      value = raw.toDouble();
    } else if (raw is double) {
      value = raw;
    } else {
      throw TempleRefineProtocolException('$key 字段不是有效数值');
    }
    if (!value.isFinite) {
      throw TempleRefineProtocolException('$key 字段不是有限数值');
    }
    return value;
  }

  /// 读取布尔值，其他类型视为响应异常
  ///
  /// [json] 原始对象
  /// [key] 字段名称
  static bool requireStrictBool(Map<String, Object?> json, String key) {
    final raw = json[key];
    if (raw is! bool) {
      throw TempleRefineProtocolException('$key 字段不是有效布尔值');
    }
    return raw;
  }

  /// 读取字符串，可要求内容非空
  ///
  /// [json] 原始对象
  /// [key] 字段名称
  /// [allowEmpty] 是否允许空字符串
  static String requireStrictString(
    Map<String, Object?> json,
    String key, {
    required bool allowEmpty,
  }) {
    final raw = json[key];
    if (raw is! String) {
      throw TempleRefineProtocolException('$key 字段不是有效字符串');
    }
    if (!allowEmpty && raw.trim().isEmpty) {
      throw TempleRefineProtocolException('$key 字段不能为空');
    }
    return raw;
  }

  /// 读取上次精炼结果，null 表示没有上次结果，0 表示奇迹
  ///
  /// [json] 面板原始对象
  static TempleRefineOutcome? requirePreviousOutcome(
    Map<String, Object?> json,
  ) {
    if (!json.containsKey('Previous')) {
      throw const TempleRefineProtocolException('缺少 Previous 字段');
    }
    final raw = json['Previous'];
    if (raw == null) {
      return null;
    }
    if (raw is! int) {
      throw const TempleRefineProtocolException('Previous 字段不是有效结果编号');
    }
    final outcome = TempleRefineOutcome.fromCode(raw);
    if (outcome == null) {
      throw const TempleRefineProtocolException('Previous 字段超出结果范围');
    }
    return outcome;
  }

  /// 将面板的十进制累计费用字符串解析为大整数
  ///
  /// [json] 面板原始对象
  /// [key] 字段名称
  static BigInt requirePanelTotalCost(Map<String, Object?> json, String key) {
    final raw = json[key];
    if (raw is! String || !RegExp(r'^[0-9]+$').hasMatch(raw)) {
      throw TempleRefineProtocolException('$key 字段不是有效整数字符串');
    }
    return BigInt.parse(raw);
  }

  /// 将历史记录中的累计费用转换为文本，精确的累计金额以面板为准
  ///
  /// [json] 记录原始对象
  /// [key] 字段名称
  static String requireRecordTotalCostText(
    Map<String, Object?> json,
    String key,
  ) {
    final raw = json[key];
    if (raw is int) {
      if (raw < 0) {
        throw TempleRefineProtocolException('$key 字段不能为负数');
      }
      return raw.toString();
    }
    if (raw is double) {
      if (!raw.isFinite || raw < 0) {
        throw TempleRefineProtocolException('$key 字段不是有效非负数值');
      }
      if (raw == raw.truncateToDouble() && raw <= 9007199254740991) {
        return raw.toInt().toString();
      }
      return raw.toString();
    }
    if (raw is String &&
        RegExp(r'^[0-9]+(?:\.[0-9]+)?$').hasMatch(raw.trim())) {
      return raw.trim();
    }
    throw TempleRefineProtocolException('$key 字段不是有效累计费用');
  }

  /// 读取五种结果的整数概率，每项为 0 至 100，合计为 100
  ///
  /// [raw] 概率数组原始值
  /// [fieldName] 字段名称
  static List<int> requireOddsArray(Object? raw, String fieldName) {
    if (raw is! List || raw.length != 5) {
      throw TempleRefineProtocolException('$fieldName 必须包含 5 项概率');
    }
    return _validateOdds(raw, fieldName);
  }

  /// 读取逗号分隔的五种结果概率，每项为 0 至 100 的整数，合计为 100
  ///
  /// [raw] 概率字符串原始值
  /// [fieldName] 字段名称
  static List<int> requireOddsCsv(Object? raw, String fieldName) {
    if (raw is! String || !RegExp(r'^[0-9]+(,[0-9]+){4}$').hasMatch(raw)) {
      throw TempleRefineProtocolException('$fieldName 概率文本格式无效');
    }
    return _validateOdds(raw.split(',').map(int.tryParse), fieldName);
  }

  /// 校验每项概率和总和，并返回不可修改的列表
  ///
  /// [odds] 已核对项数的概率序列
  /// [fieldName] 用于报告解析错误的字段名称
  static List<int> _validateOdds(Iterable<Object?> odds, String fieldName) {
    final values = <int>[];
    var sum = 0;
    for (final value in odds) {
      if (value is! int || value < 0 || value > 100) {
        throw TempleRefineProtocolException('$fieldName 包含非法概率值');
      }
      values.add(value);
      sum += value;
    }
    if (sum != 100) {
      throw TempleRefineProtocolException('$fieldName 概率总和必须为 100');
    }
    return List<int>.unmodifiable(values);
  }
}
