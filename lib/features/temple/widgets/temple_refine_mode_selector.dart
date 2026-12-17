import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_palette.dart';

/// 等宽显示精炼模式，窄屏或字号较大时改为纵向排列
class TempleRefineModeSelector extends StatelessWidget {
  /// 创建精炼模式选择器
  ///
  /// [key] Flutter 组件标识
  /// [panel] 当前精炼面板数据
  /// [selectedMode] 当前选中的精炼模式
  /// [disabled] 是否禁止切换模式
  /// [noAnimation] 是否跳过切换过渡动效
  /// [onModeSelected] 选中模式回调
  const TempleRefineModeSelector({
    super.key,
    required this.panel,
    required this.selectedMode,
    required this.disabled,
    this.noAnimation = false,
    required this.onModeSelected,
  });

  /// 当前精炼面板数据
  final TempleRefinePanel panel;

  /// 当前选中的精炼模式
  final TempleRefineMode selectedMode;

  /// 是否禁止切换模式
  final bool disabled;

  /// 是否跳过切换过渡动效
  final bool noAnimation;

  /// 选中模式回调
  final ValueChanged<TempleRefineMode> onModeSelected;

  /// 相邻模式卡片间距
  static const double _slotGap = 8;

  /// 单个模式卡片圆角半径
  static const double _slotBorderRadius = 12;

  /// 横向三列排布时单列最小宽度基准
  static const double _minSlotWidth = 80;

  /// 模式卡片的费用字号
  static const double _priceFontSize = 12;

  /// 为金额和中文状态文案预留一致的第二行高度
  static const double _priceLineHeightFactor = 1.5;

  /// 生成模式卡片的费用文字样式
  ///
  /// [color] 费用文字颜色
  static TextStyle priceTextStyle({required Color color}) {
    return TextStyle(
      color: color,
      fontSize: _priceFontSize,
      fontWeight: FontWeight.w600,
      height: 1.2,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// 构建两行模式卡片，保证加载骨架和真实内容使用相同的版式
  ///
  /// [context] 当前组件树上下文
  /// [palette] 圣殿精炼语义色板
  /// [mode] 精炼模式枚举
  /// [selected] 是否处于选中态
  /// [recommended] 是否展示推荐标签
  /// [noAnimation] 是否跳过状态切换过渡动效
  /// [priceChild] 卡片第二行的费用或状态
  /// [onTap] 点击回调 空值表示禁用交互
  static Widget buildModeSlot({
    required BuildContext context,
    required TempleRefinePalette palette,
    required TempleRefineMode mode,
    required bool selected,
    required bool recommended,
    required bool noAnimation,
    required Widget priceChild,
    VoidCallback? onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final accentColor = palette.colorForMode(mode);
    final isDark = palette.isDark;
    final unselectedBackground = isDark
        ? palette.cardSurface
        : palette.subtleSurface;
    final selectedSurface = isDark
        ? palette.subtleSurface
        : palette.cardSurface;
    final selectedBackground = Color.alphaBlend(
      accentColor.withValues(alpha: isDark ? 0.24 : 0.13),
      selectedSurface,
    );
    final borderColor = selected
        ? accentColor.withValues(alpha: isDark ? 0.52 : 0.44)
        : palette.border;
    final titleColor = selected
        ? Color.lerp(colorScheme.onSurface, accentColor, isDark ? 0.36 : 0.32)!
        : colorScheme.onSurface.withValues(alpha: isDark ? 0.80 : 0.76);
    final badgeBackground = selected
        ? accentColor.withValues(alpha: isDark ? 0.22 : 0.14)
        : palette.neutralChipBackground;
    final badgeForeground = colorScheme.onSurface;
    final radius = BorderRadius.circular(_slotBorderRadius);
    final priceLineHeight =
        MediaQuery.textScalerOf(context).scale(_priceFontSize) *
        _priceLineHeightFactor;

    return Semantics(
      selected: selected,
      child: AnimatedContainer(
        duration: noAnimation
            ? Duration.zero
            : const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected ? selectedBackground : unselectedBackground,
          borderRadius: radius,
          border: Border.all(color: borderColor),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashColor: accentColor.withValues(alpha: 0.14),
            highlightColor: accentColor.withValues(alpha: 0.08),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kMinInteractiveDimension,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            mode.label,
                            maxLines: 1,
                            softWrap: false,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: titleColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                          if (recommended) ...[
                            const SizedBox(width: 3),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: badgeBackground,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 1,
                                ),
                                child: Text(
                                  '推荐',
                                  maxLines: 1,
                                  softWrap: false,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: badgeForeground,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      height: priceLineHeight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: DefaultTextStyle.merge(
                          maxLines: 1,
                          softWrap: false,
                          child: priceChild,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建模式区的标题和卡片组，供加载骨架和正式内容共用
  ///
  /// [context] 当前组件树上下文
  /// [itemCount] 模式卡片数量
  /// [itemBuilder] 按下标构建单个模式卡片
  static Widget buildModeSection({
    required BuildContext context,
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final effectiveScale = math.max(
      1.0,
      MediaQuery.textScalerOf(context).scale(1.0),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, right: 2, bottom: 8),
          child: Text(
            '精炼模式',
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final neededRowWidth =
                _minSlotWidth * effectiveScale * itemCount +
                math.max(0, itemCount - 1) * _slotGap;
            final useVerticalLayout =
                itemCount > 1 && constraints.maxWidth < neededRowWidth;
            if (useVerticalLayout) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var index = 0; index < itemCount; index++) ...[
                    if (index > 0) const SizedBox(height: _slotGap),
                    itemBuilder(context, index),
                  ],
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < itemCount; index++) ...[
                    if (index > 0) const SizedBox(width: _slotGap),
                    Expanded(child: itemBuilder(context, index)),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  /// 展示模式名称、适用的推荐标记和单行费用状态
  ///
  /// [context] 当前组件树上下文
  /// [option] 当前模式的费用与概率
  /// [recommendedMode] 当前阶段推荐的精炼模式
  Widget _buildOptionSlot(
    BuildContext context,
    TempleRefineOption option,
    TempleRefineMode recommendedMode,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final mode = option.mode;
    final selected = mode == selectedMode;
    final recommended = mode == recommendedMode;
    final outOfRange = !option.isCostValid;
    final costColor = outOfRange
        ? palette.dangerForeground
        : selected
        ? colorScheme.onSurface.withValues(alpha: palette.isDark ? 0.90 : 0.84)
        : palette.isDark
        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.82)
        : Color.lerp(
            colorScheme.onSurface,
            colorScheme.onSurfaceVariant,
            0.75,
          )!;
    final costText = outOfRange
        ? '超出上限'
        : Formatters.tinygrailCompactCurrency(option.cost);

    return buildModeSlot(
      context: context,
      palette: palette,
      mode: mode,
      selected: selected,
      recommended: recommended,
      noAnimation: noAnimation,
      priceChild: Text(
        costText,
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.center,
        style: priceTextStyle(color: costColor),
      ),
      onTap: disabled ? null : () => onModeSelected(mode),
    );
  }

  /// 构建精炼模式选择器
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final options = panel.orderedOptions;
    // 受损或低等级推荐极限，高等级推荐稳固，其余推荐普通，保持用户的选择
    final recommendedMode =
        panel.previous == TempleRefineOutcome.damage || panel.refine <= 2
        ? TempleRefineMode.extreme
        : panel.refine >= templeRefineHighLevelRiskThreshold
        ? TempleRefineMode.steady
        : TempleRefineMode.normal;

    return buildModeSection(
      context: context,
      itemCount: options.length,
      itemBuilder: (context, index) =>
          _buildOptionSlot(context, options[index], recommendedMode),
    );
  }
}
