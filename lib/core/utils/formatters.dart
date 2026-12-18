import 'package:intl/intl.dart';

/// 格式化工具
class Formatters {
  /// 禁用实例化
  const Formatters._();

  static const int _tenThousand = 10000;
  static const int _hundredMillion = 100000000;
  static const String _tinygrailCurrencySymbol = '₵';
  static final BigInt _tenThousandBigInt = BigInt.from(_tenThousand);
  static final BigInt _hundredMillionBigInt = BigInt.from(_hundredMillion);
  static final BigInt _hundredBigInt = BigInt.from(100);

  /// 常规货币数字格式
  static final NumberFormat currency = NumberFormat('#,##0.##');

  /// 常规缩略数字格式
  static final NumberFormat compact = NumberFormat.compact();
  static final NumberFormat _compactNumber = NumberFormat('0.##');
  static final NumberFormat _groupedNumber = NumberFormat('#,##0.##');

  /// 格式化 Tinygrail 货币
  ///
  /// [value] 货币数值
  static String tinygrailCurrency(num value) {
    return '$_tinygrailCurrencySymbol${_formatTruncatedDecimal(value, currency)}';
  }

  /// 格式化 Tinygrail 金额，超过两位的小数直接截去
  ///
  /// [value] 不含千分位和指数的十进制金额
  static String tinygrailCurrencyFromDecimal(String value) {
    final parts = value.split('.');
    final integer = parts.first.startsWith('-')
        ? parts.first.substring(1)
        : parts.first;
    final fraction = parts.length == 2 ? parts.last : '';
    final displayFraction =
        (fraction.length > 2 ? fraction.substring(0, 2) : fraction)
            .replaceFirst(RegExp(r'0+$'), '');
    final symbols = currency.symbols;
    final grouped = integer.replaceAll(
      RegExp(r'\B(?=(\d{3})+$)'),
      symbols.GROUP_SEP,
    );
    final sign =
        value.startsWith('-') && (integer != '0' || displayFraction.isNotEmpty)
        ? symbols.MINUS_SIGN
        : '';
    final decimal = displayFraction.isEmpty
        ? ''
        : '${symbols.DECIMAL_SEP}$displayFraction';
    return '$_tinygrailCurrencySymbol$sign$grouped$decimal';
  }

  /// 格式化数字千分组
  ///
  /// [value] 原始数值
  static String groupedNumber(num value) {
    return _formatTruncatedDecimal(value, _groupedNumber);
  }

  /// 格式化纯数字小数并移除末尾零
  ///
  /// [value] 原始数值
  /// [fractionDigits] 最大小数位数
  static String plainDecimal(num value, {int fractionDigits = 2}) {
    return value
        .toStringAsFixed(fractionDigits)
        .replaceFirst(RegExp(r'\.?0+$'), '');
  }

  /// 按小圣杯的单位缩略金额，并在数值前加上货币符号
  ///
  /// [value] 货币数值
  static String tinygrailCompactCurrency(num value) {
    return tinygrailCompactValue(value, prefix: _tinygrailCurrencySymbol);
  }

  /// 按小圣杯的万与亿单位缩略大整数金额，用整数运算截取最多两位小数
  ///
  /// [value] 需要保留整数精度的金额
  static String tinygrailCompactBigIntCurrency(BigInt value) {
    final amount = value.abs();
    final prefix = value.isNegative
        ? '-$_tinygrailCurrencySymbol'
        : _tinygrailCurrencySymbol;
    if (amount < _tenThousandBigInt) {
      final digits = amount.toString();
      // 万以下的金额最多需要一个千分位分隔符
      final grouped = digits.length == 4
          ? '${digits[0]},${digits.substring(1)}'
          : digits;
      return '$prefix$grouped';
    }

    final useHundredMillions = amount >= _hundredMillionBigInt;
    final unit = useHundredMillions
        ? _hundredMillionBigInt
        : _tenThousandBigInt;
    final suffix = useHundredMillions ? 'e' : 'w';
    final scaledHundredths = (amount * _hundredBigInt) ~/ unit;
    final integerPart = scaledHundredths ~/ _hundredBigInt;
    final fractionPart = (scaledHundredths % _hundredBigInt).toInt();
    final String fractionText;
    if (fractionPart == 0) {
      fractionText = '';
    } else if (fractionPart % 10 == 0) {
      fractionText = '.${fractionPart ~/ 10}';
    } else {
      fractionText = '.${fractionPart.toString().padLeft(2, '0')}';
    }
    return '$prefix$integerPart$fractionText$suffix';
  }

  /// 格式化 Tinygrail 数值缩略
  ///
  /// [value] 原始数值
  /// [prefix] 前缀文本
  static String tinygrailCompactValue(num value, {String prefix = ''}) {
    if (value.abs() < _tenThousand) {
      return '$prefix${_formatTruncatedDecimal(value, _compactNumber)}';
    }

    if (value.abs() >= _hundredMillion) {
      return '$prefix${_formatTruncatedUnit(value, _hundredMillion)}e';
    }

    return '$prefix${_formatTruncatedUnit(value, _tenThousand)}w';
  }

  /// 按单位截断并保留两位小数
  ///
  /// [value] 原始数值
  /// [unit] 缩略单位
  static String _formatTruncatedUnit(num value, int unit) {
    return _formatTruncatedDecimal(value / unit, _compactNumber);
  }

  /// 截断小数后按指定格式输出
  ///
  /// [value] 原始数值
  /// [format] 数字格式
  static String _formatTruncatedDecimal(num value, NumberFormat format) {
    return format.format(_truncateFraction(value, 2));
  }

  /// 按指定小数位截断数值
  ///
  /// [value] 原始数值
  /// [fractionDigits] 保留小数位数
  static num _truncateFraction(num value, int fractionDigits) {
    num scale = 1;
    for (var index = 0; index < fractionDigits; index += 1) {
      scale *= 10;
    }

    final truncatedValue = (value * scale).truncate() / scale;
    return truncatedValue == 0 ? 0 : truncatedValue;
  }
}
