part of 'temple_refine_secondary_sheets.dart';

/// 显示单次精炼的花费、结果及时间，展开后查看概率明细
class _HistoryRecordRow extends StatelessWidget {
  /// 创建可展开的精炼记录行
  ///
  /// [record] 单条历史记录
  /// [expanded] 是否展开详情
  /// [onToggle] 点击切换展开状态回调
  const _HistoryRecordRow({
    required this.record,
    required this.expanded,
    required this.onToggle,
  });

  /// 单条历史记录
  final TempleRefineRecord record;

  /// 是否展开详情
  final bool expanded;

  /// 点击切换展开状态回调
  final VoidCallback onToggle;

  /// 选择模式胶囊的文字颜色，浅色主题的普通模式混入深色以提高对比度
  ///
  /// [mode] 精炼模式
  /// [palette] 精炼语义色板
  /// [colorScheme] 当前主题配色方案
  Color _resolveModeTextColor(
    TempleRefineMode mode,
    TempleRefinePalette palette,
    ColorScheme colorScheme,
  ) {
    final baseColor = palette.colorForMode(mode);
    if (mode != TempleRefineMode.normal || palette.isDark) {
      return baseColor;
    }
    return Color.lerp(colorScheme.onSurface, baseColor, 0.56) ?? baseColor;
  }

  /// 估算单行文本宽度，用于决定结果、等级变化与时间是否同行展示
  ///
  /// [context] 当前组件树上下文
  /// [text] 待测文本
  /// [style] 文本样式
  double _measureSingleLineWidth(
    BuildContext context,
    String text,
    TextStyle style,
  ) {
    final resolvedStyle = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(text: text, style: resolvedStyle),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// 构建精炼记录及其可展开的概率明细
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final (outcomeForeground, _) = palette.colorsForOutcome(record.outcome);
    final modeColor = _resolveModeTextColor(record.mode, palette, colorScheme);
    final modeBackground = modeColor.withValues(
      alpha: palette.isDark ? 0.18 : 0.11,
    );
    final costText = Formatters.tinygrailCurrency(record.cost);
    final levelText = '+${record.previousLevel} → +${record.finalLevel}';
    final timeText = TinygrailFormatters.relativeTime(record.logTime);

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    costText,
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  AppStatusChip(
                    label: record.mode.label,
                    foreground: modeColor,
                    background: modeBackground,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final outcomeStyle = TextStyle(
                    color: outcomeForeground,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  );
                  final levelStyle = TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  );
                  final timeStyle = TextStyle(
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.62),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  );
                  final outcomeWidget = Text(
                    record.outcome.label,
                    style: outcomeStyle,
                  );
                  final levelWidget = Text(levelText, style: levelStyle);
                  final timeWidget = Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        LucideIcons.clock3,
                        size: 12,
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.58,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          timeText,
                          textAlign: TextAlign.right,
                          style: timeStyle,
                        ),
                      ),
                    ],
                  );
                  final trailingWidget = Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(child: timeWidget),
                      const SizedBox(width: 4),
                      Icon(
                        expanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.72,
                        ),
                      ),
                    ],
                  );
                  final singleLineWidth =
                      _measureSingleLineWidth(
                        context,
                        record.outcome.label,
                        outcomeStyle,
                      ).ceilToDouble() +
                      8 +
                      _measureSingleLineWidth(
                        context,
                        levelText,
                        levelStyle,
                      ).ceilToDouble() +
                      10 +
                      16 +
                      _measureSingleLineWidth(
                        context,
                        timeText,
                        timeStyle,
                      ).ceilToDouble() +
                      4 +
                      18;

                  if (singleLineWidth <= constraints.maxWidth) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        outcomeWidget,
                        const SizedBox(width: 8),
                        levelWidget,
                        const SizedBox(width: 10),
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: trailingWidget,
                          ),
                        ),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [outcomeWidget, levelWidget],
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: trailingWidget,
                      ),
                    ],
                  );
                },
              ),
              if (expanded) ...[
                const SizedBox(height: 10),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.subtleSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: TempleRefineOddsCard.actualOnly(
                      odds: record.odds,
                      title: '概率明细',
                      showSurface: false,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
