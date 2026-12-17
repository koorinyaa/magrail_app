import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_palette.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet.dart';
import 'package:magrail_app/shared/widgets/app_status_chip.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

/// 打开精炼规则抽屉，支持下拉关闭
///
/// [context] 当前组件树上下文
/// [subtitle] 抽屉副标题（角色编号与名称）
Future<void> showTempleRefineRulesSheet(
  BuildContext context, {
  required String subtitle,
}) {
  return showAppBottomSheet<void>(
    context,
    builder: (sheetContext) => _TempleRefineRulesSheet(
      subtitle: subtitle,
      onClose: () => Navigator.of(sheetContext).pop(),
    ),
  );
}

/// 展示精炼门槛、模式费用和上次结果对概率的影响
class _TempleRefineRulesSheet extends StatefulWidget {
  /// 创建精炼规则二级抽屉
  ///
  /// [subtitle] 抽屉副标题
  /// [onClose] 关闭抽屉回调
  const _TempleRefineRulesSheet({
    required this.subtitle,
    required this.onClose,
  });

  /// 抽屉副标题
  final String subtitle;

  /// 关闭抽屉回调
  final VoidCallback onClose;

  /// 创建精炼规则二级抽屉状态
  @override
  State<_TempleRefineRulesSheet> createState() =>
      _TempleRefineRulesSheetState();
}

/// 精炼规则二级抽屉状态
class _TempleRefineRulesSheetState extends State<_TempleRefineRulesSheet> {
  final SheetScrollController _scrollController = SheetScrollController();

  /// 释放抽屉滚动控制器
  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 构建精炼规则二级抽屉
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final assetMinimum = Formatters.groupedNumber(templeRefineMinimumAssets);
    final startingCost = Formatters.tinygrailCurrency(10000);

    final body = SheetScrollable(
      controller: _scrollController,
      child: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        children: [
          _RulesCard(
            title: '精炼条件与费用',
            children: [
              Text(
                '固定资产和固定资产上限都达到 $assetMinimum 才能精炼。'
                '每次精炼消耗 1 固定资产。',
              ),
              const SizedBox(height: 10),
              _modeRule(
                TempleRefineMode.normal,
                palette,
                '+0 时费用为 $startingCost。'
                '等级每高一级，费用就在前一级的基础上增加 20%。',
              ),
              const SizedBox(height: 6),
              _modeRule(
                TempleRefineMode.steady,
                palette,
                '费用为普通的 1.5 倍，降低奇迹和崩坏的概率。'
                '从 +10 起，额外从停滞概率中转出最多 8%，'
                '加到成功概率上。这个效果可与上次结果带来的效果叠加。',
              ),
              const SizedBox(height: 6),
              _modeRule(
                TempleRefineMode.extreme,
                palette,
                '费用为普通的 1.2 倍，提高奇迹和崩坏的概率。',
              ),
            ],
          ),
          const SizedBox(height: 12),
          _RulesCard(
            title: '上次结果如何影响本次概率',
            children: [
              const Text('每座圣殿单独记录上次精炼结果，只影响这座圣殿下一次精炼的概率。'),
              const SizedBox(height: 6),
              const Text(
                '一项概率原本有多少，最多就能转出多少。'
                '转出的部分会等量加到另一项概率上。',
              ),
              const SizedBox(height: 8),
              _outcomeTable(palette),
            ],
          ),
        ],
      ),
    );

    return TempleRefineSheetScaffold(
      title: '精炼规则',
      subtitle: widget.subtitle,
      onClose: widget.onClose,
      body: body,
    );
  }

  /// 展示精炼模式名称和费用规则
  ///
  /// [mode] 精炼模式
  /// [palette] 当前主题的精炼语义色板
  /// [description] 该模式的费用与概率规则
  Widget _modeRule(
    TempleRefineMode mode,
    TempleRefinePalette palette,
    String description,
  ) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '${mode.label}　',
            style: TextStyle(
              color: palette.colorForMode(mode),
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(text: description),
        ],
      ),
    );
  }

  /// 构建状态、上次结果与本次概率变化表格
  ///
  /// [palette] 当前主题的精炼语义色板
  Widget _outcomeTable(TempleRefinePalette palette) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        final labelColumnsWidth = textScaler.scale(11) * 4 + 40;
        final effectColumnWidth = textScaler.scale(12.5) * 5 + 6;
        final stackLabels =
            constraints.maxWidth < labelColumnsWidth + effectColumnWidth;
        final headerStyle = TextStyle(
          color: palette.colorScheme.onSurface,
          fontWeight: FontWeight.w700,
        );

        return Table(
          columnWidths: {
            0: MinColumnWidth(
              const IntrinsicColumnWidth(),
              FractionColumnWidth(stackLabels ? 0.34 : 0.3),
            ),
            if (!stackLabels)
              1: const MinColumnWidth(
                IntrinsicColumnWidth(),
                FractionColumnWidth(0.3),
              ),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          border: TableBorder(
            horizontalInside: BorderSide(color: palette.divider),
          ),
          children: [
            TableRow(
              children: [
                _tableCell(
                  Text(stackLabels ? '状态\n上次' : '状态', style: headerStyle),
                ),
                if (!stackLabels) _tableCell(Text('上次', style: headerStyle)),
                _tableCell(
                  Text(
                    '本次概率变化',
                    textAlign: TextAlign.right,
                    style: headerStyle,
                  ),
                  trailingSpace: 6,
                ),
              ],
            ),
            for (final outcome in TempleRefineOutcome.values)
              _outcomeRow(outcome, palette, stackLabels: stackLabels),
          ],
        );
      },
    );
  }

  /// 用结果配色区分状态胶囊与上次结果
  ///
  /// [outcome] 上次精炼结果
  /// [palette] 当前主题的精炼语义色板
  /// [stackLabels] 表格空间不足时将状态和上次结果放在同一列
  TableRow _outcomeRow(
    TempleRefineOutcome outcome,
    TempleRefinePalette palette, {
    required bool stackLabels,
  }) {
    final (foreground, background) = palette.colorsForOutcome(outcome);
    final stateBadge = Align(
      alignment: Alignment.centerLeft,
      child: AppStatusChip(
        label: outcome.nextStateName,
        foreground: foreground,
        background: background,
      ),
    );
    final previousResult = Text(
      outcome.label,
      style: TextStyle(
        color: foreground,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    );

    return TableRow(
      children: [
        if (stackLabels)
          _tableCell(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [stateBadge, previousResult],
            ),
          )
        else ...[
          _tableCell(stateBadge),
          _tableCell(previousResult),
        ],
        _tableCell(Text(outcome.nextStateEffect), trailingSpace: 6),
      ],
    );
  }

  /// 为表格单元格留出行间距和列间距
  ///
  /// [child] 单元格内容
  /// [trailingSpace] 单元格右侧留白
  Widget _tableCell(Widget child, {double trailingSpace = 12}) {
    return Padding(
      padding: EdgeInsets.fromLTRB(0, 8, trailingSpace, 8),
      child: child,
    );
  }
}

/// 展示同一主题下的一组精炼规则
class _RulesCard extends StatelessWidget {
  /// 创建规则分块卡片
  ///
  /// [title] 分块标题
  /// [children] 规则正文与表格
  const _RulesCard({required this.title, required this.children});

  /// 分块标题
  final String title;

  /// 规则正文与表格
  final List<Widget> children;

  /// 构建规则分块卡片
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return TempleRefineCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          DefaultTextStyle.merge(
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              height: 1.42,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}
