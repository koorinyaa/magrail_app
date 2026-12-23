part of 'wealth_player_overview_sheet.dart';

/// 展示玩家资产总览、构成比例与分项明细入口
class _AssetsPanel extends StatelessWidget {
  /// 创建资产总览面板
  /// [player] 玩家财富数据
  /// [showFullNumbers] 是否显示完整金额
  /// [onToggleNumbers] 切换概览金额格式的回调
  /// [isSelf] 当前玩家是否为登录用户本人
  /// [canOpenLots] 是否允许查看持仓分项
  /// [onOpenFrozen] 点击冻结资金明细行时的回调
  /// [onOpenLots] 点击股票或圣殿分项行时的回调
  const _AssetsPanel({
    required this.player,
    required this.showFullNumbers,
    required this.onToggleNumbers,
    required this.isSelf,
    required this.canOpenLots,
    required this.onOpenFrozen,
    required this.onOpenLots,
  });

  /// 当前展示的玩家财富数据
  final WealthPlayerEntry player;

  /// 是否显示完整金额
  final bool showFullNumbers;

  /// 切换概览金额格式的回调
  final VoidCallback onToggleNumbers;

  /// 是否为登录用户本人
  final bool isSelf;

  /// 是否允许打开股票或圣殿分项
  final bool canOpenLots;

  /// 打开冻结资金明细的回调
  final VoidCallback onOpenFrozen;

  /// 打开对应资产类型分项的回调
  final ValueChanged<WealthAssetKind> onOpenLots;

  /// 构建总资产构成和本人明细入口
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final palette = _WealthSeriesPalette.of(context);
    final total = player.assets;
    final parts = <_WealthCompositionPart>[
      _WealthCompositionPart(
        label: '可用余额',
        amount: player.balance,
        color: palette.balance,
      ),
      _WealthCompositionPart(
        label: '冻结资金',
        amount: player.frozen,
        color: palette.frozen,
        actionHint: isSelf ? '明细' : null,
        onTap: isSelf ? onOpenFrozen : null,
      ),
      _WealthCompositionPart(
        label: '股票持仓',
        amount: player.stocks,
        color: palette.stocks,
        actionHint: canOpenLots ? '明细' : null,
        onTap: canOpenLots ? () => onOpenLots(WealthAssetKind.stocks) : null,
      ),
      _WealthCompositionPart(
        label: '圣殿资产',
        amount: player.temples,
        color: palette.temples,
        actionHint: canOpenLots ? '明细' : null,
        onTap: canOpenLots ? () => onOpenLots(WealthAssetKind.temples) : null,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WealthSummarySection(
          title: '总资产',
          rankLabel: '资产榜 ${WealthRankingFormat.rankText(player.assetRank)}',
          total: total,
          parts: parts,
          showFullNumbers: showFullNumbers,
          onToggleNumbers: onToggleNumbers,
        ),
        _WealthLedgerSection(
          total: total,
          parts: parts,
          showFullNumbers: showFullNumbers,
        ),
      ],
    );
  }
}

/// 展示玩家税前股息总览、构成比例、明细与预计税额
class _DividendPanel extends StatelessWidget {
  /// 创建股息总览面板
  /// [player] 玩家财富数据
  /// [showFullNumbers] 是否显示完整金额
  /// [onToggleNumbers] 切换概览金额格式的回调
  const _DividendPanel({
    required this.player,
    required this.showFullNumbers,
    required this.onToggleNumbers,
  });

  /// 当前展示的玩家财富数据
  final WealthPlayerEntry player;

  /// 是否显示完整金额
  final bool showFullNumbers;

  /// 切换概览金额格式的回调
  final VoidCallback onToggleNumbers;

  /// 构建股息构成和独立的预计税额
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final palette = _WealthSeriesPalette.of(context);
    final total = player.share;
    final parts = <_WealthCompositionPart>[
      _WealthCompositionPart(
        label: '持股股息',
        amount: player.stockDividend,
        color: palette.stocks,
      ),
      _WealthCompositionPart(
        label: '圣殿股息',
        amount: player.templeDividend,
        color: palette.temples,
      ),
      _WealthCompositionPart(
        label: '新股返税',
        amount: player.taxReturn,
        color: palette.balance,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WealthSummarySection(
          title: '税前股息',
          rankLabel: '股息榜 ${WealthRankingFormat.rankText(player.dividendRank)}',
          total: total,
          parts: parts,
          showFullNumbers: showFullNumbers,
          onToggleNumbers: onToggleNumbers,
        ),
        _WealthLedgerSection(
          total: total,
          parts: parts,
          showFullNumbers: showFullNumbers,
        ),
        if (player.tax != null || player.estimatedAfterTaxDividend != null)
          _DividendTaxSection(
            tax: player.tax,
            afterTaxDividend: player.estimatedAfterTaxDividend,
            showFullNumbers: showFullNumbers,
          ),
      ],
    );
  }
}

/// 展示构成明细行的紧凑账本区域
class _WealthLedgerSection extends StatelessWidget {
  /// 创建账本明细区域
  /// [total] 服务端返回的总额，可为空
  /// [parts] 需要逐行展示的构成项列表
  /// [showFullNumbers] 是否显示完整金额
  const _WealthLedgerSection({
    required this.total,
    required this.parts,
    required this.showFullNumbers,
  });

  /// 服务端返回的总额，可为空
  final double? total;

  /// 构成项列表
  final List<_WealthCompositionPart> parts;

  /// 是否显示完整金额
  final bool showFullNumbers;

  /// 构建连续明细行和分割线
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final dividerColor = Theme.of(
      context,
    ).colorScheme.outlineVariant.withValues(alpha: 0.45);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          _WealthLedgerRow(
            part: parts[i],
            percentage: _formatPartPercentage(parts[i].amount, total),
            showFullNumbers: showFullNumbers,
          ),
          if (i < parts.length - 1)
            Divider(height: 1, thickness: 0.6, color: dividerColor),
        ],
      ],
    );
  }
}

/// 单条账本明细行，支持可点击反馈以及窄屏大字号换行
class _WealthLedgerRow extends StatelessWidget {
  /// 创建账本明细行
  /// [part] 当前行对应的构成项
  /// [percentage] 格式化后的占比文本，可为空
  /// [showFullNumbers] 是否显示完整金额
  const _WealthLedgerRow({
    required this.part,
    required this.percentage,
    required this.showFullNumbers,
  });

  /// 构成项
  final _WealthCompositionPart part;

  /// 格式化后的占比文本，可为空
  final String? percentage;

  /// 是否显示完整金额
  final bool showFullNumbers;

  /// 构建分项金额、占比和可选点击入口
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final mutedColor = colorScheme.onSurfaceVariant;
    final textScaler = MediaQuery.textScalerOf(context);
    final isActionable = part.onTap != null;

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final shouldStack =
            constraints.maxWidth < 260 || textScaler.scale(14) >= 20;

        final labelGroup = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: part.color,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    part.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: colorScheme.onSurface,
                      height: 1.3,
                    ),
                  ),
                  if (isActionable && part.actionHint != null) ...[
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          part.actionHint!,
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.primary,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(width: 1),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 14,
                          color: colorScheme.primary,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        );

        final amountGroup = Column(
          crossAxisAlignment: shouldStack
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.end,
          children: [
            Text(
              showFullNumbers
                  ? WealthRankingFormat.currency(part.amount)
                  : WealthRankingFormat.compactCurrency(part.amount),
              textAlign: shouldStack ? TextAlign.start : TextAlign.end,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
                height: 1.25,
                fontFeatures: _wealthTabularFigures,
              ),
            ),
            if (percentage != null) ...[
              const SizedBox(height: 2),
              Text(
                percentage!,
                textAlign: shouldStack ? TextAlign.start : TextAlign.end,
                style: TextStyle(
                  fontSize: 12,
                  color: mutedColor,
                  height: 1.2,
                  fontFeatures: _wealthTabularFigures,
                ),
              ),
            ],
          ],
        );

        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: shouldStack
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      labelGroup,
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.only(left: 18),
                        child: amountGroup,
                      ),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: labelGroup),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * 0.56,
                        ),
                        child: amountGroup,
                      ),
                    ],
                  ),
          ),
        );
      },
    );

    if (!isActionable) {
      return content;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: part.onTap, child: content),
    );
  }
}

/// 独立展示个人所得税与预计税后收入的区块
class _DividendTaxSection extends StatelessWidget {
  /// 创建税额区块
  /// [tax] 个人所得税，可为空
  /// [afterTaxDividend] 预计税后收入，可为空
  /// [showFullNumbers] 是否显示完整金额
  const _DividendTaxSection({
    required this.tax,
    required this.afterTaxDividend,
    required this.showFullNumbers,
  });

  /// 个人所得税，可为空
  final double? tax;

  /// 预计税后收入，可为空
  final double? afterTaxDividend;

  /// 是否显示完整金额
  final bool showFullNumbers;

  /// 构建构成明细下方的税额与税后收入
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dividerColor = colorScheme.outlineVariant.withValues(alpha: 0.55);

    return Container(
      padding: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: dividerColor, width: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tax != null)
            _DividendTaxRow(
              label: '个人所得税',
              value: showFullNumbers
                  ? WealthRankingFormat.currency(tax)
                  : WealthRankingFormat.compactCurrency(tax),
              labelColor: colorScheme.onSurfaceVariant,
              valueColor: colorScheme.onSurfaceVariant,
              valueSize: 14,
              valueWeight: FontWeight.w500,
            ),
          if (tax != null && afterTaxDividend != null)
            const SizedBox(height: 8),
          if (afterTaxDividend != null)
            _DividendTaxRow(
              label: '预计税后收入',
              value: showFullNumbers
                  ? WealthRankingFormat.currency(afterTaxDividend)
                  : WealthRankingFormat.compactCurrency(afterTaxDividend),
              labelColor: colorScheme.onSurface,
              valueColor: colorScheme.primary,
              valueSize: 17,
              valueWeight: FontWeight.w700,
            ),
        ],
      ),
    );
  }
}

/// 税额区块内的单行标签与金额展示
class _DividendTaxRow extends StatelessWidget {
  /// 创建税额单行
  /// [label] 左侧标题
  /// [value] 格式化后的金额文本
  /// [labelColor] 标题颜色
  /// [valueColor] 金额颜色
  /// [valueSize] 金额字号
  /// [valueWeight] 金额字重
  const _DividendTaxRow({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
    required this.valueSize,
    required this.valueWeight,
  });

  /// 左侧标题
  final String label;

  /// 格式化后的金额文本
  final String value;

  /// 标题颜色
  final Color labelColor;

  /// 金额颜色
  final Color valueColor;

  /// 金额字号
  final double valueSize;

  /// 金额字重
  final FontWeight valueWeight;

  /// 构建可随宽度和字号换行的税额
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final shouldStack =
            constraints.maxWidth < 260 || textScaler.scale(14) >= 20;
        final labelWidget = Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: labelColor,
            height: 1.3,
          ),
        );
        final valueWidget = Text(
          value,
          textAlign: shouldStack ? TextAlign.start : TextAlign.end,
          style: TextStyle(
            fontSize: valueSize,
            fontWeight: valueWeight,
            color: valueColor,
            height: 1.25,
            fontFeatures: _wealthTabularFigures,
          ),
        );

        if (shouldStack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [labelWidget, const SizedBox(height: 2), valueWidget],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(child: labelWidget),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * 0.58,
              ),
              child: valueWidget,
            ),
          ],
        );
      },
    );
  }
}
