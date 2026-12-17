import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/widgets/temple_card.dart';
import 'package:magrail_app/core/widgets/temple_cover_image.dart';
import 'package:magrail_app/features/temple/controller/temple_refine_v2_controller.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_mode_selector.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_odds_card.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_palette.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_platinum_level_text.dart';
import 'package:skeletonizer/skeletonizer.dart';

part 'temple_refine_level_transition.dart';
part 'temple_refine_scene_widgets.dart';

/// 将圣殿封面固定在精炼页面背景，正文可以独立滚动
class TempleRefineCoverBackdrop extends StatelessWidget {
  /// 创建固定背景圣殿封面层
  ///
  /// [key] Flutter 组件标识
  /// [coverUrl] 已规范化的圣殿封面地址
  /// [avatarUrl] 封面缺失或加载失败时使用的角色头像地址
  const TempleRefineCoverBackdrop({
    super.key,
    required this.coverUrl,
    required this.avatarUrl,
  });

  /// 已规范化的圣殿封面地址
  final String coverUrl;

  /// 封面缺失或加载失败时使用的角色头像地址
  final String avatarUrl;

  /// 根据可用屏幕高度计算封面显示区域
  ///
  /// [context] 当前组件树上下文
  static double resolveBackdropHeight(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final topInset = MediaQuery.paddingOf(context).top;
    if (screenHeight < 680) {
      return math.max(264.0, screenHeight * 0.48);
    }
    return (screenHeight * 0.56)
        .clamp(360.0, 520.0 + topInset * 0.5)
        .toDouble();
  }

  /// 计算滚动正文顶部的留白高度，使角色信息与封面底部渐变衔接
  ///
  /// [context] 当前组件树上下文
  static double resolveRevealGap(BuildContext context) {
    final backdropHeight = resolveBackdropHeight(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final minClearTop =
        topInset + (screenWidth < 360 || textScale > 1.15 ? 96.0 : 56.0);
    return math.max(minClearTop, backdropHeight - 188.0);
  }

  /// 构建固定背景圣殿封面层
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final palette = TempleRefinePalette(Theme.of(context).colorScheme);
    final canvasBg = palette.immersiveCanvas;
    final topInset = MediaQuery.paddingOf(context).top;
    final backdropHeight = resolveBackdropHeight(context);

    return ColoredBox(
      color: canvasBg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: backdropHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                TempleCoverImage(
                  coverUrl: coverUrl,
                  avatarUrl: avatarUrl,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  placeholderIconSize: 48,
                ),
                // 用顶部渐变提高状态栏和控制按钮在亮色封面上的对比度
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: topInset + 84,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            canvasBg.withValues(
                              alpha: palette.isDark ? 0.68 : 0.72,
                            ),
                            canvasBg.withValues(
                              alpha: palette.isDark ? 0.24 : 0.28,
                            ),
                            canvasBg.withValues(alpha: 0.0),
                          ],
                          stops: const <double>[0.0, 0.56, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
                // 让封面逐渐过渡到页面底色，减弱深浅主题下的分界
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: palette.isDark
                              ? <Color>[
                                  canvasBg.withValues(alpha: 0.0),
                                  canvasBg.withValues(alpha: 0.03),
                                  canvasBg.withValues(alpha: 0.11),
                                  canvasBg.withValues(alpha: 0.27),
                                  canvasBg.withValues(alpha: 0.52),
                                  canvasBg.withValues(alpha: 0.80),
                                  canvasBg,
                                ]
                              : <Color>[
                                  canvasBg.withValues(alpha: 0.0),
                                  canvasBg.withValues(alpha: 0.04),
                                  canvasBg.withValues(alpha: 0.14),
                                  canvasBg.withValues(alpha: 0.33),
                                  canvasBg.withValues(alpha: 0.60),
                                  canvasBg.withValues(alpha: 0.86),
                                  canvasBg,
                                ],
                          stops: const <double>[
                            0.18,
                            0.34,
                            0.48,
                            0.62,
                            0.76,
                            0.90,
                            1.0,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 显示圣殿所属角色、精炼等级和固定资产
class TempleRefineHeroHud extends StatelessWidget {
  /// 创建圣殿精炼页面角色信息区
  ///
  /// [key] Flutter 组件标识
  /// [controller] 精炼页面状态控制器
  const TempleRefineHeroHud({super.key, required this.controller});

  /// 精炼页面状态控制器
  final TempleRefineV2Controller controller;

  /// 构建圣殿精炼页面角色信息区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final data = controller.data;
    final panel = controller.panel;
    final refine = controller.displayRefine;
    final assets = controller.displayAssets;
    final sacrifices = controller.displaySacrifices;
    final lowAssets =
        assets < templeRefineMinimumAssets ||
        sacrifices < templeRefineMinimumAssets;
    final progress = sacrifices <= 0
        ? 0.0
        : (assets / sacrifices).clamp(0.0, 1.0).toDouble();
    final levelColor = templeLevelThemeColor(data.level);
    final trimmedName = data.characterName.trim();
    final characterIdText = '#${data.characterId}';
    final assetsText =
        '${Formatters.groupedNumber(assets)} / '
        '${Formatters.groupedNumber(sacrifices)}';
    final canvasBg = palette.immersiveCanvas;
    final invalidated = controller.sessionInvalidated;
    final levelDelta = invalidated ? null : controller.lastSettledLevelDelta;
    final lastSettlement = invalidated ? null : controller.lastSettlement;
    final previousRefine =
        !controller.animationEnabled &&
            !MediaQuery.disableAnimationsOf(context) &&
            lastSettlement != null &&
            levelDelta != null &&
            levelDelta != 0 &&
            lastSettlement.record.finalLevel == refine
        ? lastSettlement.record.previousLevel
        : null;
    final levelBlock = _buildLevelBlock(
      colorScheme: colorScheme,
      palette: palette,
      refine: refine,
      previousRefine: previousRefine,
      settlementSequence: controller.settlementSequence,
      animatePlatinum: controller.animationEnabled,
      panel: panel,
      isLoadingPanel: controller.isLoadingPanel,
      levelDelta: levelDelta,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        // 正文顶部渐变与固定封面衔接，减弱滚动时的分界
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            canvasBg.withValues(alpha: 0.0),
            canvasBg.withValues(alpha: palette.isDark ? 0.05 : 0.07),
            canvasBg.withValues(alpha: palette.isDark ? 0.18 : 0.24),
            canvasBg.withValues(alpha: palette.isDark ? 0.44 : 0.54),
            canvasBg.withValues(alpha: palette.isDark ? 0.76 : 0.84),
            canvasBg,
          ],
          stops: const <double>[0.0, 0.18, 0.36, 0.56, 0.78, 1.0],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 56, 16, 0),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                final stackAssets =
                    constraints.maxWidth < 304 || textScale > 1.2;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (trimmedName.isEmpty)
                      Text(
                        characterIdText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      )
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: Text(
                              trimmedName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colorScheme.onSurface,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            characterIdText,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 6),
                    if (stackAssets) ...[
                      levelBlock,
                      const SizedBox(height: 6),
                      Text(
                        assetsText,
                        style: TextStyle(
                          color: lowAssets
                              ? palette.dangerForeground
                              : colorScheme.onSurface,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ] else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          levelBlock,
                          const SizedBox(width: 12),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text(
                                assetsText,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  color: lowAssets
                                      ? palette.dangerForeground
                                      : colorScheme.onSurface,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 10),
                    _AssetProgressBar(
                      progress: progress,
                      barColor: lowAssets
                          ? palette.dangerForeground
                          : levelColor,
                      trackColor: colorScheme.onSurfaceVariant.withValues(
                        alpha: palette.isDark ? 0.24 : 0.16,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// 显示当前等级、非零等级变化和最高等级，加载时为最高等级保留同样的空间
  ///
  /// [colorScheme] 当前主题配色方案
  /// [palette] 圣殿精炼语义色板
  /// [refine] 当前精炼等级
  /// [previousRefine] 上一次结算前的精炼等级，无切换过渡时为空
  /// [settlementSequence] 结算递增序号，用于识别新一次结算并触发过渡
  /// [animatePlatinum] 精炼等级达到 +25 或以上时是否允许播放流光
  /// [panel] 当前精炼面板快照，未加载完成时为空
  /// [isLoadingPanel] 是否处于首次加载面板阶段
  /// [levelDelta] 本页面上次结算的等级差值，未结算、无变动或刷新后不展示变动提示
  Widget _buildLevelBlock({
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required int refine,
    required int? previousRefine,
    required int settlementSequence,
    required bool animatePlatinum,
    required TempleRefinePanel? panel,
    required bool isLoadingPanel,
    required int? levelDelta,
  }) {
    final showPeak = panel != null || isLoadingPanel;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 6,
          runSpacing: 2,
          children: [
            _HeroRefineLevelTransition(
              refine: refine,
              previousRefine: previousRefine,
              settlementSequence: settlementSequence,
              animatePlatinum: animatePlatinum,
            ),
            if (levelDelta != null && levelDelta != 0)
              _LevelDeltaIndicator(delta: levelDelta, palette: palette),
          ],
        ),
        if (showPeak) ...[
          const SizedBox(height: 3),
          Skeletonizer(
            enabled: panel == null,
            child: Text(
              panel != null ? '历史最高等级 +${panel.peak}' : '历史最高等级 +00',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.25,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 当前精炼等级展示，+10 至 +24 使用高阶金色，+25 及以上使用珠光渐变文字
class _HeroRefineLevelDisplay extends StatelessWidget {
  /// 创建当前精炼等级展示
  ///
  /// [refine] 当前精炼等级
  /// [animatePlatinum] 精炼等级达到 +25 或以上时是否允许播放流光
  const _HeroRefineLevelDisplay({
    required this.refine,
    required this.animatePlatinum,
  });

  /// 当前精炼等级
  final int refine;

  /// 精炼等级达到 +25 或以上时是否允许播放流光
  final bool animatePlatinum;

  /// 解析指定精炼等级对应的数字文字样式
  ///
  /// [refine] 目标精炼等级
  /// [colorScheme] 当前主题配色方案
  /// [palette] 圣殿精炼语义色板
  static TextStyle _resolveTextStyle({
    required int refine,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
  }) {
    final isPlatinum = isPlatinumTempleRefine(refine);
    final isHighLevel = refine >= templeRefineHighLevelRiskThreshold;
    return TextStyle(
      color: isPlatinum
          ? Colors.white
          : (isHighLevel
                ? palette.highRefineLevelForeground
                : colorScheme.onSurface),
      fontSize: 38,
      fontWeight: FontWeight.w900,
      height: 1.0,
      letterSpacing: -1.2,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }

  /// 构建当前精炼等级展示
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final isPlatinum = isPlatinumTempleRefine(refine);
    final labelText = '+$refine';
    final textStyle = _resolveTextStyle(
      refine: refine,
      colorScheme: colorScheme,
      palette: palette,
    );

    if (!isPlatinum) {
      return Text(labelText, maxLines: 1, style: textStyle);
    }

    return TempleRefinePlatinumLevelText(
      text: labelText,
      style: textStyle,
      isDark: palette.isDark,
      animate: animatePlatinum,
    );
  }
}
