import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_palette.dart';
import 'package:magrail_app/shared/widgets/app_status_chip.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 显示精炼结果的概率分布和明细，概率尚未加载时保留骨架
class TempleRefineOddsCard extends StatelessWidget {
  /// 创建当前精炼模式的概率明细
  ///
  /// [key] Flutter 组件标识
  /// [option] 当前选中模式方案，为空时展示首次加载骨架
  /// [previous] 服务端返回的上一次结果，首轮或加载中为空
  /// [showSurface] 是否绘制卡片自身的不透明背景填充与外框，为 false 时透出父容器底色
  /// [title] 区块标题文案，默认展示概率明细
  /// [padding] 内容区内边距，为空时沿用默认卡片内边距
  const TempleRefineOddsCard({
    super.key,
    this.option,
    this.previous,
    this.showSurface = true,
    this.title = '概率明细',
    this.padding,
  }) : _actualOdds = null,
       _showStateBadge = true;

  /// 使用历史记录保存的实际概率展示明细
  ///
  /// [key] Flutter 组件标识
  /// [odds] 历史记录当次实际使用的五项概率百分比数组
  /// [title] 区块标题文案，默认展示本次实际概率
  /// [showSurface] 是否绘制卡片自身的不透明背景填充与外框，为 false 时透出父容器底色
  /// [padding] 内容区内边距，为空时沿用默认卡片内边距
  const TempleRefineOddsCard.actualOnly({
    super.key,
    required List<int> odds,
    this.title = '本次实际概率',
    this.showSurface = false,
    this.padding,
  }) : option = null,
       previous = null,
       _actualOdds = odds,
       _showStateBadge = false;

  /// 当前选中模式方案，为空时展示首次加载骨架
  final TempleRefineOption? option;

  /// 服务端返回的上一次结果，首轮或加载中为空
  final TempleRefineOutcome? previous;

  /// 是否绘制卡片自身的不透明背景填充与外框，为 false 时透出父容器底色
  final bool showSurface;

  /// 区块标题文案
  final String title;

  /// 内容区内边距，为空时沿用默认卡片内边距
  final EdgeInsetsGeometry? padding;

  /// 仅实际概率模式下直接传入的五项实际概率百分比数组
  final List<int>? _actualOdds;

  /// 是否在标题栏展示状态胶囊
  final bool _showStateBadge;

  /// 构建实际概率分布条及各结果的概率
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final currentOption = option;
    final actualOdds = currentOption?.odds ?? _actualOdds;
    final baseOdds = currentOption?.baseOdds;
    final isLoading = actualOdds == null;
    final titleText = Text(
      title,
      style: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
      ),
    );
    final stateBadge = _showStateBadge
        ? _buildStateBadge(
            colorScheme: colorScheme,
            palette: palette,
            isLoading: isLoading,
          )
        : null;

    final content = Padding(
      padding: padding ?? const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stateBadge != null)
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                if (constraints.maxWidth < 180 || textScale > 1.6) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      titleText,
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: stateBadge,
                      ),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: titleText),
                    const SizedBox(width: 8),
                    stateBadge,
                  ],
                );
              },
            )
          else
            titleText,
          const SizedBox(height: 9),
          if (actualOdds != null)
            _OddsDistributionBar(odds: actualOdds, palette: palette)
          else
            const Skeletonizer.zone(
              child: Bone(
                width: double.infinity,
                height: 7,
                borderRadius: BorderRadius.all(Radius.circular(999)),
              ),
            ),
          const SizedBox(height: 10),
          for (
            var index = 0;
            index < TempleRefineOutcome.values.length;
            index++
          ) ...[
            if (index > 0)
              Divider(height: 12, thickness: 1, color: palette.divider),
            _buildOutcomeRow(
              colorScheme: colorScheme,
              palette: palette,
              outcome: TempleRefineOutcome.values[index],
              basePercent: baseOdds != null && index < baseOdds.length
                  ? baseOdds[index]
                  : null,
              actualPercent: actualOdds != null && index < actualOdds.length
                  ? actualOdds[index]
                  : null,
            ),
          ],
        ],
      ),
    );

    if (!showSurface) {
      return content;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.immersiveSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: content,
    );
  }

  /// 在概率明细旁显示当前状态，加载时显示等高的骨架
  ///
  /// [colorScheme] 当前主题配色方案
  /// [palette] 精炼语义色板
  /// [isLoading] 是否处于首次加载阶段
  Widget _buildStateBadge({
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required bool isLoading,
  }) {
    if (isLoading) {
      return Skeletonizer(
        enabled: true,
        child: AppStatusChip(
          label: '初始状态',
          foreground: colorScheme.onSurfaceVariant,
          background: palette.neutralChipBackground,
        ),
      );
    }
    final active = previous;
    if (active == null) {
      return AppStatusChip(
        label: '初始状态',
        foreground: colorScheme.onSurfaceVariant,
        background: palette.neutralChipBackground,
      );
    }
    final (fg, bg) = palette.colorsForOutcome(active);
    return AppStatusChip(
      label: active.nextStateName,
      foreground: fg,
      background: bg,
    );
  }

  /// 显示该结果的等级影响、实际概率和非零概率变化
  ///
  /// [colorScheme] 当前主题配色方案
  /// [palette] 精炼语义色板
  /// [outcome] 精炼结果枚举
  /// [basePercent] 基础概率百分比，用于计算差值，历史仅实际概率模式或首次加载阶段为空
  /// [actualPercent] 本次实际概率百分比，首次加载骨架阶段为空
  Widget _buildOutcomeRow({
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required TempleRefineOutcome outcome,
    required int? basePercent,
    required int? actualPercent,
  }) {
    final (fg, _) = palette.colorsForOutcome(outcome);
    final isLoading = actualPercent == null;
    final delta = (isLoading || basePercent == null)
        ? 0
        : actualPercent - basePercent;
    // 用绿色表示概率增加，红色表示概率减少
    final deltaColor = delta > 0
        ? palette.successForeground
        : palette.dangerForeground;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: palette.barColorForOutcome(outcome),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                outcome.label,
                style: TextStyle(
                  color: fg,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                outcome.levelDeltaText,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (delta != 0) ...[
              Icon(
                delta > 0 ? LucideIcons.arrowUp : LucideIcons.arrowDown,
                size: 11,
                color: deltaColor,
              ),
              const SizedBox(width: 2),
              Text(
                delta > 0 ? '+$delta%' : '$delta%',
                style: TextStyle(
                  color: deltaColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
            ],
            Skeletonizer(
              enabled: isLoading,
              child: Text(
                '${actualPercent ?? 50}%',
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 五段式实际概率堆叠分布条
class _OddsDistributionBar extends StatelessWidget {
  /// 创建五段式概率分布条
  ///
  /// [odds] 五项实际概率整数数组
  /// [palette] 精炼语义色板
  const _OddsDistributionBar({required this.odds, required this.palette});

  /// 五项实际概率整数数组
  final List<int> odds;

  /// 精炼语义色板
  final TempleRefinePalette palette;

  /// 构建五段式概率分布条
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 7,
        child: Row(
          children: [
            for (var index = 0; index < odds.length; index++)
              if (odds[index] > 0)
                Expanded(
                  flex: odds[index],
                  child: ColoredBox(
                    color: palette.barColorForOutcome(
                      TempleRefineOutcome.values[index],
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
