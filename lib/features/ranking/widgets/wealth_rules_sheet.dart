import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet_header.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

/// 打开番市首富排名规则抽屉
///
/// [context] 当前组件树上下文
Future<void> showWealthRulesSheet(BuildContext context) {
  return showAppBottomSheet<void>(
    context,
    builder: (sheetContext) => SizedBox.expand(
      child: _WealthRulesSheet(onClose: () => Navigator.of(sheetContext).pop()),
    ),
  );
}

/// 按资产和股息分类展示排名规则的抽屉
class _WealthRulesSheet extends StatefulWidget {
  /// 创建规则抽屉
  ///
  /// [onClose] 关闭抽屉回调
  const _WealthRulesSheet({required this.onClose});

  /// 关闭抽屉回调
  final VoidCallback onClose;

  /// 创建规则抽屉状态
  @override
  State<_WealthRulesSheet> createState() => _WealthRulesSheetState();
}

/// 规则分类与正文滚动状态
class _WealthRulesSheetState extends State<_WealthRulesSheet> {
  final SheetScrollController _scrollController = SheetScrollController();
  int _selectedIndex = 0;

  /// 切换规则分类并将正文回到顶部
  ///
  /// [index] 资产或股息在分段控件中的位置
  void _selectTab(int index) {
    if (_selectedIndex == index) {
      return;
    }
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.position.minScrollExtent);
    }
    setState(() => _selectedIndex = index);
  }

  /// 释放正文滚动控制器
  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 构建固定标题、分类切换和独立滚动正文
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return Material(
      color: colorScheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Column(
          children: [
            AppCenteredBottomSheetHeader(
              title: '排名规则',
              onClose: widget.onClose,
              closeButtonBackground: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.06),
            ),
            Padding(
              padding: AppSafeAreaInsets.fromLTRB(
                context,
                left: 16,
                top: 4,
                right: 16,
                bottom: 12,
              ),
              child: GlassSegmentedControl(
                segments: const [
                  GlassSegment(label: '资产'),
                  GlassSegment(label: '股息'),
                ],
                selectedIndex: _selectedIndex,
                onSegmentSelected: _selectTab,
                useOwnLayer: true,
                quality: GlassQuality.minimal,
                height:
                    MediaQuery.textScalerOf(
                      context,
                    ).scale(14).clamp(20, double.infinity) +
                    24,
                backgroundColor: colorScheme.surfaceContainerHigh,
              ),
            ),
            Expanded(
              child: SheetScrollable(
                controller: _scrollController,
                child: ListView(
                  controller: _scrollController,
                  padding: AppSafeAreaInsets.fromLTRB(
                    context,
                    left: 20,
                    top: 12,
                    right: 20,
                    bottom: 24,
                  ),
                  children: _selectedIndex == 0
                      ? _buildAssetRules()
                      : _buildDividendRules(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建资产构成、参考价和时间折价规则
  List<Widget> _buildAssetRules() {
    const steps = [
      '取最近 21 根有有效成交的 5 分钟 K 线。',
      '每根 K 线以成交额除以成交量得出均价，再按时间折价。',
      '成交量越大权重越高，每根最多按 100 股计算。',
      '将折后价格从低到高排列，累计权重首次达到一半时的价格即为参考价。',
    ];
    return [
      _buildSectionTitle('总资产'),
      _buildEquation('总资产 = 可用余额 + 冻结资金 + 股票持仓 + 圣殿资产'),
      _buildLedgerRow('股票持仓', '持股总数 × 参考价'),
      _buildLedgerRow('圣殿资产', '有效圣殿现存资产 × 参考价 × 50%', showDivider: false),
      _buildSectionDivider(),
      _buildSectionTitle('参考价'),
      for (var index = 0; index < steps.length; index += 1)
        _buildStep(index + 1, steps[index]),
      const SizedBox(height: 16),
      _buildSectionTitle('时间折价示例', isSecondary: true),
      _buildParagraph('以均价 ${Formatters.tinygrailCurrency(100)} 的一根 K 线为例：'),
      _buildLedgerRow('7 天后', '约 ${Formatters.tinygrailCurrency(96.39)}'),
      _buildLedgerRow('90 天后', Formatters.tinygrailCurrency(75)),
      _buildLedgerRow(
        '长期',
        '趋近 ${Formatters.tinygrailCurrency(50)}',
        showDivider: false,
      ),
      const SizedBox(height: 8),
      _buildParagraph('没有有效 K 线时，按非负现价的一半估算。'),
      const SizedBox(height: 16),
      _buildFormula(
        title: '时间折价公式',
        expression: LayoutBuilder(
          builder: (context, constraints) {
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('折价系数 ='),
                const Text('0.5 +'),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                  child: IntrinsicWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('45', textAlign: TextAlign.center),
                        Divider(
                          height: 10,
                          thickness: 1,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        const Text(
                          '90 + 已过整小时数 ÷ 24',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        note: '每根 K 线分别计算。',
      ),
    ];
  }

  /// 构建股息构成、结算股数、新股返税与快照差异说明
  List<Widget> _buildDividendRules() {
    final colorScheme = Theme.of(context).colorScheme;
    return [
      _buildSectionTitle('税前股息'),
      _buildEquation('税前股息 = 持股股息 + 圣殿股息 + 新股返税'),
      _buildLedgerRow(
        '持股股息',
        '按每周结算时记录的股数计算；本周买卖后的持仓可能与结算股数不同。',
        stacked: true,
      ),
      _buildLedgerRow('圣殿股息', '按有效且等级大于 0 的圣殿现存资产计算。', stacked: true),
      _buildLedgerRow(
        '新股返税',
        '上市未满 84 天的新股另计返税。',
        stacked: true,
        showDivider: false,
      ),
      const SizedBox(height: 16),
      _buildFormula(
        title: '新股返税公式',
        expression: Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('返税金额 ='),
            const Text('结算股数'),
            Text('× ${Formatters.groupedNumber(500000)}'),
            const Text('÷ 角色总股数'),
            const Text('÷ 12'),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.only(left: 10),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: colorScheme.outlineVariant)),
        ),
        child: _buildParagraph('榜单使用快照，股息预测使用实时数据，两者可能随角色排名、精炼和圣殿资产变化而不同。'),
      ),
    ];
  }

  /// 构建规则分区标题
  ///
  /// [title] 分区名称
  /// [isSecondary] 是否为分区内的次级标题
  Widget _buildSectionTitle(String title, {bool isSecondary = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isSecondary ? 8 : 12),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: isSecondary ? 13.5 : 15,
          fontWeight: isSecondary ? FontWeight.w600 : FontWeight.w700,
          height: 1.4,
        ),
      ),
    );
  }

  /// 构建规则说明正文
  ///
  /// [text] 说明内容
  Widget _buildParagraph(String text) {
    return Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 13,
        height: 1.55,
      ),
    );
  }

  /// 构建资产或股息构成等式
  ///
  /// [text] 构成等式文本
  Widget _buildEquation(String text) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: colorScheme.primary, width: 2)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          height: 1.55,
        ),
      ),
    );
  }

  /// 构建计价说明、股息说明或折价示例行
  ///
  /// [label] 行标题
  /// [value] 行内说明或金额
  /// [stacked] 是否将说明放在标题下方
  /// [showDivider] 是否显示行尾分割线
  Widget _buildLedgerRow(
    String label,
    String value, {
    bool stacked = false,
    bool showDivider = true,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(bottom: BorderSide(color: colorScheme.outlineVariant))
            : null,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isStacked =
              stacked ||
              constraints.maxWidth < 300 ||
              MediaQuery.textScalerOf(context).scale(13) > 17;
          final title = Text(
            label,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.55,
            ),
          );
          final description = Text(
            value,
            textAlign: isStacked ? TextAlign.start : TextAlign.end,
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.55,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );
          if (isStacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title, const SizedBox(height: 3), description],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              const SizedBox(width: 16),
              Expanded(child: description),
            ],
          );
        },
      ),
    );
  }

  /// 构建参考价计算步骤
  ///
  /// [number] 步骤编号
  /// [text] 步骤说明
  Widget _buildStep(int number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$number',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.7,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: _buildParagraph(text)),
        ],
      ),
    );
  }

  /// 构建分区间的留白与分割线
  Widget _buildSectionDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Divider(
        height: 1,
        color: Theme.of(context).colorScheme.outlineVariant,
      ),
    );
  }

  /// 构建直接展示的计算公式
  ///
  /// [title] 公式名称
  /// [expression] 保持运算顺序并可换行的公式内容
  /// [note] 公式补充说明，可为空
  Widget _buildFormula({
    required String title,
    required Widget expression,
    String? note,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 10),
          DefaultTextStyle(
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.55,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            child: expression,
          ),
          if (note != null) ...[
            const SizedBox(height: 8),
            _buildParagraph(note),
          ],
        ],
      ),
    );
  }
}
