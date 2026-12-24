part of 'wealth_player_overview_sheet.dart';

/// 资产或股息的分项数据，用于构成图和明细列表
class _WealthCompositionPart {
  /// 创建构成项
  /// [label] 项目名称
  /// [amount] 服务端返回的金额，可为空
  /// [color] 对应图例与指示点的颜色
  /// [actionHint] 可点击行显示的短操作提示，可为空
  /// [onTap] 点击整行的回调，可为空
  const _WealthCompositionPart({
    required this.label,
    required this.amount,
    required this.color,
    this.actionHint,
    this.onTap,
  });

  /// 项目名称
  final String label;

  /// 服务端返回的金额，可为空
  final double? amount;

  /// 对应图例与指示点的颜色
  final Color color;

  /// 可点击行显示的短操作提示，可为空
  final String? actionHint;

  /// 点击整行的回调，可为空
  final VoidCallback? onTap;
}

/// 资产和股息分项的主题配色
class _WealthSeriesPalette {
  /// 创建配色集合
  /// [balance] 可用余额与新股返税颜色
  /// [frozen] 冻结资金颜色
  /// [stocks] 股票持仓与持股股息颜色
  /// [temples] 圣殿资产与圣殿股息颜色
  const _WealthSeriesPalette({
    required this.balance,
    required this.frozen,
    required this.stocks,
    required this.temples,
  });

  /// 可用余额与新股返税颜色
  final Color balance;

  /// 冻结资金颜色
  final Color frozen;

  /// 股票持仓与持股股息颜色
  final Color stocks;

  /// 圣殿资产与圣殿股息颜色
  final Color temples;

  /// 从当前上下文主题解析配色
  /// [context] 构建上下文
  factory _WealthSeriesPalette.of(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return _WealthSeriesPalette(
      balance: isDark ? const Color(0xFF7AB39F) : const Color(0xFF6B9E8C),
      frozen: isDark ? const Color(0xFFD1AA73) : const Color(0xFFC49B63),
      stocks: theme.colorScheme.primary,
      temples: isDark ? const Color(0xFF8EA3BF) : const Color(0xFF7C8EA6),
    );
  }
}

/// 等宽数字字体特性
const List<FontFeature> _wealthTabularFigures = [FontFeature.tabularFigures()];

/// 判断总额是否可用于计算占比与展示构成图
/// [total] 服务端返回的总额
bool _hasPositiveFiniteTotal(double? total) {
  return total != null && total.isFinite && total > 0;
}

/// 计算构成条的绘图分母，分项合计超出总额时按合计等比缩放
/// [total] 服务端返回的总额
/// [parts] 待绘制的构成项，金额缺失、负数或无法计算时返回空值
double? _resolveCompositionTotal(
  double? total,
  List<_WealthCompositionPart> parts,
) {
  if (!_hasPositiveFiniteTotal(total) || parts.isEmpty) {
    return null;
  }
  var sum = 0.0;
  for (final part in parts) {
    final amount = part.amount;
    if (amount == null || !amount.isFinite || amount < 0) {
      return null;
    }
    sum += amount;
  }
  if (!sum.isFinite || sum <= 0) {
    return null;
  }
  return sum > total! ? sum : total;
}

/// 获取单项相对总额的格式化占比文本
/// [amount] 单项金额，可为空
/// [total] 服务端返回的总额，可为空
String? _formatPartPercentage(double? amount, double? total) {
  if (!_hasPositiveFiniteTotal(total) || amount == null || !amount.isFinite) {
    return null;
  }
  return WealthRankingFormat.percentage(amount, total);
}

/// 展示顶部总额、榜单排名胶囊以及可选的堆叠构成条与图例
class _WealthSummarySection extends StatelessWidget {
  /// 创建顶部汇总区域
  /// [title] 总额标题
  /// [rankLabel] 榜单排名胶囊文本
  /// [total] 服务端返回的总额，可为空
  /// [parts] 用于绘制构成条和图例的数据列表
  /// [showFullNumbers] 是否显示完整金额
  /// [onToggleNumbers] 切换概览金额格式的回调
  const _WealthSummarySection({
    required this.title,
    required this.rankLabel,
    required this.total,
    required this.parts,
    required this.showFullNumbers,
    required this.onToggleNumbers,
  });

  /// 总额标题
  final String title;

  /// 榜单排名胶囊文本
  final String rankLabel;

  /// 服务端返回的总额，可为空
  final double? total;

  /// 构成项列表
  final List<_WealthCompositionPart> parts;

  /// 是否显示完整金额
  final bool showFullNumbers;

  /// 切换概览金额格式的回调
  final VoidCallback onToggleNumbers;

  /// 构建总额、名次、构成条和图例
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final mutedColor = colorScheme.onSurfaceVariant;
    final compositionTotal = _resolveCompositionTotal(total, parts);
    final dividerColor = colorScheme.outlineVariant.withValues(alpha: 0.55);

    return Container(
      padding: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: dividerColor, width: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        color: mutedColor,
                        height: 1.25,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        rankLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.primary,
                          height: 1.25,
                          fontFeatures: _wealthTabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: colorScheme.primary.withValues(alpha: 0.12),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onToggleNumbers,
                  customBorder: const CircleBorder(),
                  child: SizedBox.square(
                    dimension: 32,
                    child: Icon(
                      Icons.swap_horiz_rounded,
                      size: 17,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            showFullNumbers
                ? WealthRankingFormat.currency(total)
                : WealthRankingFormat.compactCurrency(total),
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
              height: 1.15,
              fontFeatures: _wealthTabularFigures,
            ),
          ),
          if (compositionTotal != null) ...[
            const SizedBox(height: 14),
            _WealthCompositionBar(
              scaleTotal: compositionTotal,
              parts: parts,
              trackColor: colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.7,
              ),
            ),
            const SizedBox(height: 10),
            _WealthCompositionLegend(
              total: total!,
              parts: parts,
              textColor: mutedColor,
            ),
          ],
        ],
      ),
    );
  }
}

/// 按绘图分母排列各分项，合计超出服务端总额时等比缩放
class _WealthCompositionBar extends StatelessWidget {
  /// 创建堆叠构成条
  /// [scaleTotal] 服务端总额与分项合计的较大值，须为有限正数
  /// [parts] 金额完整、有限、非负且合计为有限正数的构成项列表
  /// [trackColor] 分项合计小于服务端总额时露出的底色
  const _WealthCompositionBar({
    required this.scaleTotal,
    required this.parts,
    required this.trackColor,
  });

  /// 色块宽度的计算分母，取服务端总额与分项合计的较大值
  final double scaleTotal;

  /// 构成项列表
  final List<_WealthCompositionPart> parts;

  /// 构成条底色
  final Color trackColor;

  /// 在可用宽度内按实际比例排列分段
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: ColoredBox(
        color: trackColor,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            if (!width.isFinite || width <= 0) {
              return const SizedBox.shrink();
            }
            final segments = parts.where((part) => part.amount! > 0).toList();
            var remaining = width;
            final children = <Widget>[];
            for (var i = 0; i < segments.length; i++) {
              final part = segments[i];
              final segmentWidth = (width * (part.amount! / scaleTotal)).clamp(
                0.0,
                remaining,
              );
              remaining -= segmentWidth;
              children.add(
                SizedBox(
                  width: segmentWidth,
                  height: 8,
                  child: Padding(
                    // 分隔位于分段内部，避免累计分隔宽度挤掉末尾色块
                    padding: EdgeInsets.only(
                      right: i < segments.length - 1 && segmentWidth > 2
                          ? 1
                          : 0,
                    ),
                    child: ColoredBox(color: part.color),
                  ),
                ),
              );
            }
            return SizedBox(height: 8, child: Row(children: children));
          },
        ),
      ),
    );
  }
}

/// 紧随构成条的紧凑换行图例
class _WealthCompositionLegend extends StatelessWidget {
  /// 创建图例列表
  /// [total] 大于 0 且有限的总额
  /// [parts] 构成项列表
  /// [textColor] 图例文字颜色
  const _WealthCompositionLegend({
    required this.total,
    required this.parts,
    required this.textColor,
  });

  /// 服务端总额
  final double total;

  /// 构成项列表
  final List<_WealthCompositionPart> parts;

  /// 图例文字颜色
  final Color textColor;

  /// 构建可随宽度换行的分项图例
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final part in parts)
          _WealthLegendItem(
            part: part,
            percentage: _formatPartPercentage(part.amount, total),
            textColor: textColor,
          ),
      ],
    );
  }
}

/// 单个图例项
class _WealthLegendItem extends StatelessWidget {
  /// 创建单个图例项
  /// [part] 构成项
  /// [percentage] 格式化后的占比文本，可为空
  /// [textColor] 文字颜色
  const _WealthLegendItem({
    required this.part,
    required this.percentage,
    required this.textColor,
  });

  /// 构成项
  final _WealthCompositionPart part;

  /// 格式化后的占比文本，可为空
  final String? percentage;

  /// 文字颜色
  final Color textColor;

  /// 构建颜色标记、分项名称和实际比例
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final label = percentage == null ? part.label : '${part.label} $percentage';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: part.color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: textColor,
              height: 1.25,
              fontFeatures: _wealthTabularFigures,
            ),
          ),
        ),
      ],
    );
  }
}
