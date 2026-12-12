import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/features/bot/model/bot_models.dart';

import 'bot_ui_tokens.dart';

// Formatters.groupedNumber 内部经 double 缩放 100 倍，超过该阈值改为字符串分组以保留大整数精度
const int _groupedNumberExactLimit = 90000000000000;

/// 格式化北京时间完整日期与时间
///
/// [time] 待格式化的时间点
String botFormatBeijingDateTime(DateTime time) {
  final beijing = time.toUtc().add(const Duration(hours: 8));
  final iso = beijing.toIso8601String();
  return '${iso.substring(0, 10)} ${iso.substring(11, 19)}';
}

/// 按千分位格式化精确整数，常规范围复用应用格式化，大整数保留全部有效数字
///
/// [value] 待格式化的整数值
String botFormatExactInt(int value) {
  if (value.abs() <= _groupedNumberExactLimit) {
    return Formatters.groupedNumber(value);
  }
  final sign = value < 0 ? '-' : '';
  return '$sign${botFormatIntegerString(value.abs().toString())}';
}

/// 格式化目标圣殿的当前资产和上限，未持有时显示占位
///
/// [temple] 已查询的本人圣殿资料
String botFormatTargetTempleAssets(BotTempleOption? temple) {
  if (temple == null) {
    return '— / —';
  }
  final item = temple.userTemple;
  final assets = item?.assets ?? temple.assets.round();
  final sacrifices = item?.sacrifices ?? temple.sacrifices.round();
  return '${botFormatExactInt(assets)} / ${botFormatExactInt(sacrifices)}';
}

/// 将整数分格式化为 Tinygrail 货币文本，保留分位与大整数精度
///
/// [cents] 以分为单位的整数金额
String botFormatCents(int cents) {
  final sign = cents < 0 ? '-' : '';
  final absCents = cents.abs();
  final whole = absCents ~/ 100;
  final fraction = absCents % 100;
  final grouped = botFormatExactInt(whole);
  if (fraction == 0) {
    return '$sign₵$grouped';
  }
  final fractionText = fraction
      .toString()
      .padLeft(2, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '$sign₵$grouped.$fractionText';
}

/// 为金额添加千分位分隔符，保留全部小数位
///
/// [raw] 非负金额字符串
String botFormatDecimalAmount(String raw) {
  final trimmed = raw.trim();
  final match = RegExp(r'^(\d+)(?:\.(\d+))?$').firstMatch(trimmed);
  if (match == null) {
    return trimmed;
  }
  final intText = match.group(1)!;
  final fracText = match.group(2);
  final buffer = StringBuffer();
  for (var index = 0; index < intText.length; index += 1) {
    if (index > 0 && (intText.length - index) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(intText[index]);
  }
  return fracText == null
      ? buffer.toString()
      : '${buffer.toString()}.$fracText';
}

/// 格式化整数字符串并添加千分位
///
/// [raw] 非负整数字符串
String botFormatIntegerString(String raw) {
  final trimmed = raw.trim();
  if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
    return trimmed;
  }
  return botFormatDecimalAmount(trimmed);
}

/// 将用户输入的金额文本解析为整数分，空文本返回空值，格式无效返回 -1
///
/// [raw] 用户输入的 cc 金额文本
int? botParseCentsInput(String raw) {
  final trimmed = raw.trim().replaceAll(',', '');
  if (trimmed.isEmpty) {
    return null;
  }
  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(trimmed);
  if (match == null) {
    return -1;
  }
  final whole = int.tryParse(match.group(1)!);
  if (whole == null || whole > botMaxSafeInt ~/ 100) {
    return -1;
  }
  final fracRaw = match.group(2) ?? '';
  final frac = fracRaw.isEmpty ? 0 : int.parse(fracRaw.padRight(2, '0'));
  final total = whole * 100 + frac;
  return total <= botMaxSafeInt ? total : -1;
}

/// 将整数分格式化为便于编辑的纯数字文本
///
/// [cents] 以分为单位的整数金额
String botCentsToEditableText(int? cents) {
  if (cents == null) {
    return '';
  }
  final whole = cents ~/ 100;
  final frac = cents % 100;
  if (frac == 0) {
    return '$whole';
  }
  final fracText = frac
      .toString()
      .padLeft(2, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '$whole.$fracText';
}

/// 根据筹资总额和参与人数计算当前 ICO 等级
///
/// [totalCents] 筹资总额乘以 100 后的整数值
/// [users] 当前参与人数
int botComputeIcoLevel({required int totalCents, required int users}) {
  if (users < 10 || totalCents < 50000000) {
    return 0;
  }
  var level = 0;
  for (var next = 1; next <= botIcoMaxLevel; next += 1) {
    final minUsers = 10 + 5 * next;
    if (users < minUsers) {
      break;
    }
    final sumSquares =
        BigInt.from(next) *
        BigInt.from(next + 1) *
        BigInt.from(2 * next + 1) ~/
        BigInt.from(6);
    final minCents = BigInt.from(50000000) + sumSquares * BigInt.from(10000000);
    if (BigInt.from(totalCents) < minCents) {
      break;
    }
    level = next;
  }
  return level;
}

/// 解析 ICO 结束时间，无时区后缀按北京时间解释
///
/// [raw] 服务端结束时间文本
DateTime? botParseIcoEndTime(String raw) {
  return TinygrailFormatters.parseServerFutureTime(raw);
}
