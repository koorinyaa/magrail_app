import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';

/// 番市首富展示格式化工具
final class WealthRankingFormat {
  /// 禁止创建格式化工具实例
  const WealthRankingFormat._();

  /// 格式化可空货币金额，区分缺失、0 与负数
  ///
  /// [value] 金额数值，可为空
  static String currency(double? value) {
    if (value == null) {
      return '--';
    }
    return Formatters.tinygrailCurrency(value);
  }

  /// 格式化缩略货币金额，区分缺失、0 与负数
  ///
  /// [value] 金额数值，可为空
  static String compactCurrency(double? value) {
    if (value == null) {
      return '--';
    }
    return Formatters.tinygrailCompactCurrency(value);
  }

  /// 格式化股数或圣殿资产份数
  ///
  /// [value] 数量，可为空
  static String quantity(num? value) {
    if (value == null) {
      return '--';
    }
    return Formatters.groupedNumber(value);
  }

  /// 格式化占比百分比，仅在总额为正且对应分项存在时返回文本
  ///
  /// [part] 分项金额，可为空
  /// [total] 总额，可为空
  static String? percentage(double? part, double? total) {
    final ratio = WealthPlayerEntry.partRatio(part, total);
    if (ratio == null) {
      return null;
    }
    final percentValue = ratio * 100;
    return '${Formatters.plainDecimal(percentValue, fractionDigits: 1)}%';
  }

  /// 格式化排名显示文案
  ///
  /// [rank] 名次，可为空
  static String rankText(int? rank) {
    if (rank == null || rank <= 0) {
      return '--';
    }
    return '#$rank';
  }
}
