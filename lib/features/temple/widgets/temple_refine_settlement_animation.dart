import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/tinygrail_asset_urls.dart';
import 'package:magrail_app/core/widgets/temple_card.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_digit_shatter_painter.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_palette.dart';

part 'temple_refine_digit_break_widgets.dart';
part 'temple_refine_digit_effects_painter.dart';
part 'temple_refine_digit_outcome_widgets.dart';
part 'temple_refine_digit_stage_widgets.dart';
part 'temple_refine_effect_shapes_painter.dart';
part 'temple_refine_settlement_details.dart';

/// 创建覆盖精炼页面的全屏结果路由
///
/// [characterName] 当前圣殿所属角色名称，为空时显示角色编号
/// [cover] 当前圣殿原始封面地址，用于全屏柔焦背景展示，为空或加载失败时仅显示光效背景
/// [settlement] 服务端返回的本次完整结算结果（包含记录与结算后面板）
/// [settlementSequence] 本次结算序号，用于固定同一次受损或崩坏演出中的裂纹与碎片位置
/// [invalidatedListenable] 会话失效或精炼页退出的通知源，触发后隐藏结算结果并允许关闭
PageRoute<void> buildTempleRefineSettlementRoute({
  required String characterName,
  required String cover,
  required TempleRefineSettlement settlement,
  required int settlementSequence,
  required ValueListenable<bool> invalidatedListenable,
}) {
  return PageRouteBuilder<void>(
    opaque: true,
    barrierDismissible: false,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (routeContext, animation, secondaryAnimation) {
      return TempleRefineSettlementAnimation(
        characterName: characterName,
        cover: cover,
        settlement: settlement,
        settlementSequence: settlementSequence,
        invalidatedListenable: invalidatedListenable,
      );
    },
  );
}

/// 展示服务端返回的精炼结果，播放结束后保留结果页供用户手动关闭
class TempleRefineSettlementAnimation extends StatefulWidget {
  /// 创建圣殿精炼全屏结果页
  ///
  /// [key] 组件标识
  /// [characterName] 当前圣殿所属角色名称，为空时显示角色编号
  /// [cover] 当前圣殿原始封面地址，用于全屏柔焦背景展示，为空或加载失败时仅显示光效背景
  /// [settlement] 服务端返回的本次完整结算结果
  /// [settlementSequence] 本次结算序号，用于固定同一次受损或崩坏演出中的裂纹与碎片位置
  /// [invalidatedListenable] 会话失效或宿主页面释放时的通知源，可为空
  const TempleRefineSettlementAnimation({
    super.key,
    required this.characterName,
    required this.cover,
    required this.settlement,
    required this.settlementSequence,
    this.invalidatedListenable,
  });

  /// 当前圣殿所属角色名称
  final String characterName;

  /// 当前圣殿原始封面地址
  final String cover;

  /// 服务端返回的本次完整结算结果
  final TempleRefineSettlement settlement;

  /// 本次结算序号
  final int settlementSequence;

  /// 会话失效或宿主页面释放时的通知源，可为空
  final ValueListenable<bool>? invalidatedListenable;

  /// 当前圣殿所属角色编号
  int get characterId => settlement.record.characterId;

  /// 本次提交所选精炼模式
  TempleRefineMode get mode => settlement.record.mode;

  /// 服务端返回的精炼结果
  TempleRefineOutcome get outcome => settlement.record.outcome;

  /// 服务端记录的结算前等级
  int get previousLevel => settlement.record.previousLevel;

  /// 服务端记录的结算后等级
  int get finalLevel => settlement.record.finalLevel;

  /// 创建圣殿精炼全屏结果页状态
  @override
  State<TempleRefineSettlementAnimation> createState() =>
      _TempleRefineSettlementAnimationState();
}

/// 精炼结果动画各阶段的时间点，单位为毫秒
typedef _DigitRevealTiming = ({
  int? midLevel,
  int beat1,
  int? beat2,
  int finalLevelAt,
  int revealStamp,
  int total,
});

/// 控制精炼结果的单次播放，并响应系统减少动效设置
class _TempleRefineSettlementAnimationState
    extends State<TempleRefineSettlementAnimation>
    with SingleTickerProviderStateMixin {
  static const int _sharedForkMs = 700;

  late final _DigitRevealTiming _timing;
  late final AnimationController _revealController;

  bool _didInitPlayback = false;
  bool _isStaticReady = false;
  bool _isInvalidated = false;
  bool _hasRequestedClose = false;

  /// 静止结果页或会话失效提示下才允许手动关闭与系统返回
  bool get _canClose => _isStaticReady || _isInvalidated;

  /// 成功与存在中间等级的奇迹共用升级动画首段
  bool get _usesSharedUpgradeFirstBeat =>
      widget.outcome == TempleRefineOutcome.success ||
      (widget.outcome == TempleRefineOutcome.miracle &&
          _timing.midLevel != null);

  /// 用于计算首段字号和光效颜色的等级，优先使用奇迹的中间等级
  int get _firstBeatLevel => _timing.midLevel ?? widget.finalLevel;

  /// 计算结果动画的时长并监听授权状态与播放进度
  @override
  void initState() {
    super.initState();
    _timing = _resolveTiming(widget.outcome);
    _isInvalidated = widget.invalidatedListenable?.value ?? false;
    widget.invalidatedListenable?.addListener(_handleInvalidatedChanged);
    _revealController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _timing.total),
    )..addStatusListener(_handleRevealStatus);
  }

  /// 启用系统减少动效时直接显示结算结果，播放中启用时立即结束动画
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!_didInitPlayback) {
      _didInitPlayback = true;
      if (_isInvalidated) {
        _isStaticReady = true;
        _revealController.value = 1.0;
        return;
      }
      if (reduceMotion) {
        _isStaticReady = true;
        _revealController.value = 1.0;
        return;
      }
      _revealController.forward(from: 0);
      return;
    }

    if (reduceMotion && !_isStaticReady) {
      _revealController.stop();
      _revealController.value = 1.0;
      _isStaticReady = true;
    }
  }

  /// 监听源变化时改为监听当前页面的授权状态
  ///
  /// [oldWidget] 更新前的结果页配置
  @override
  void didUpdateWidget(covariant TempleRefineSettlementAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.invalidatedListenable != widget.invalidatedListenable) {
      oldWidget.invalidatedListenable?.removeListener(
        _handleInvalidatedChanged,
      );
      widget.invalidatedListenable?.addListener(_handleInvalidatedChanged);
      _handleInvalidatedChanged();
    }
  }

  /// 解除授权与播放状态监听，并释放动画控制器
  @override
  void dispose() {
    widget.invalidatedListenable?.removeListener(_handleInvalidatedChanged);
    _revealController.removeStatusListener(_handleRevealStatus);
    _revealController.dispose();
    super.dispose();
  }

  /// 响应会话失效或宿主页面释放，立即停播并隐藏旧结果
  void _handleInvalidatedChanged() {
    final nextInvalidated = widget.invalidatedListenable?.value ?? false;
    if (!nextInvalidated || _isInvalidated) {
      return;
    }
    _revealController.stop();
    if (!mounted) {
      _isInvalidated = true;
      _isStaticReady = true;
      return;
    }
    setState(() {
      _isInvalidated = true;
      _isStaticReady = true;
    });
  }

  /// 根据结算结果与等级跨度确定各阶段的时间
  ///
  /// [outcome] 服务端返回的精炼结果
  _DigitRevealTiming _resolveTiming(TempleRefineOutcome outcome) {
    final diff = widget.finalLevel - widget.previousLevel;
    final mid = outcome == TempleRefineOutcome.miracle && diff >= 2
        ? widget.previousLevel + (diff ~/ 2)
        : null;

    return switch (outcome) {
      TempleRefineOutcome.miracle when mid != null => (
        midLevel: mid,
        beat1: 220,
        beat2: 880,
        finalLevelAt: 820,
        revealStamp: 1160,
        total: 1920,
      ),
      TempleRefineOutcome.miracle => (
        midLevel: null,
        beat1: 240,
        beat2: 520,
        finalLevelAt: 180,
        revealStamp: 580,
        total: 1480,
      ),
      TempleRefineOutcome.success => (
        midLevel: null,
        beat1: 220,
        beat2: null,
        finalLevelAt: 170,
        revealStamp: 720,
        total: 1380,
      ),
      TempleRefineOutcome.stagnate => (
        midLevel: null,
        beat1: 270,
        beat2: null,
        finalLevelAt: 270,
        revealStamp: 560,
        total: 1260,
      ),
      TempleRefineOutcome.damage => (
        midLevel: null,
        beat1: 160,
        beat2: 460,
        finalLevelAt: 380,
        revealStamp: 720,
        total: 1500,
      ),
      TempleRefineOutcome.collapse => (
        midLevel: null,
        beat1: 190,
        beat2: 520,
        finalLevelAt: 1060,
        revealStamp: 1240,
        total: 1850,
      ),
    };
  }

  /// 在播放结束后展示静止结果并允许返回
  ///
  /// [status] 动画控制器的当前状态
  void _handleRevealStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _isStaticReady || !mounted) {
      return;
    }
    _revealController.stop();
    setState(() {
      _isStaticReady = true;
    });
  }

  /// 响应底部关闭按钮，仅静止结果页或会话失效时允许退出
  void _handleCloseTap() {
    if (!_canClose || _hasRequestedClose || !mounted) {
      return;
    }
    _hasRequestedClose = true;
    unawaited(Navigator.of(context).maybePop());
  }

  /// 将局部效果绑定到同一个播放进度，使多个组件同步
  ///
  /// [child] 应用动画的组件
  /// [configure] 配置该组件动画效果的回调
  Widget _animateReveal(Widget child, void Function(Animate a) configure) {
    if (_isStaticReady) {
      return child;
    }
    final animate = child.animate(
      controller: _revealController,
      autoPlay: false,
    );
    configure(animate);
    return animate.effect(delay: Duration.zero, duration: _timing.total.ms);
  }

  /// 在静态的模糊封面与遮罩上叠加随结果变化的光晕和暗角
  ///
  /// [colorScheme] 当前主题配色方案
  /// [palette] 圣殿精炼语义色板
  /// [accentColor] 本次结果主强调色
  /// [isPlatinum] 结算后的精炼等级是否为 +25 或以上
  /// [focalAlignY] 径向光域在全屏高度中的垂直对齐位置
  Widget _buildFullScreenBackdrop({
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required Color accentColor,
    required bool isPlatinum,
    required double focalAlignY,
  }) {
    final isDark = palette.isDark;
    final baseBg = isDark
        ? const Color(0xFF0A0C12)
        : colorScheme.surfaceContainerLowest;
    final finalAura =
        isPlatinum &&
            (widget.outcome == TempleRefineOutcome.miracle ||
                widget.outcome == TempleRefineOutcome.success)
        ? Color.lerp(accentColor, const Color(0xFF60A5FA), 0.42)!
        : accentColor;
    final successAccent = palette.barColorForOutcome(
      TempleRefineOutcome.success,
    );
    final firstAura = isPlatinumTempleRefine(_firstBeatLevel)
        ? Color.lerp(successAccent, const Color(0xFF60A5FA), 0.42)!
        : successAccent;
    final coverUrl = TinygrailAssetUrls.getSmallCover(widget.cover);

    // 封面与轻柔焦固定在独立静态 RepaintBoundary，避免动画逐帧重算模糊
    final staticCoverBase = RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: baseBg),
          if (coverUrl.isNotEmpty) ...[
            ClipRect(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: 9.0,
                  sigmaY: 9.0,
                  tileMode: TileMode.clamp,
                ),
                child: Opacity(
                  opacity: isDark ? 0.34 : 0.24,
                  child: TinygrailAssetUrls.isGifCover(coverUrl)
                      ? _GifFirstFrameImage(
                          key: ValueKey<String>(coverUrl),
                          coverUrl: coverUrl,
                        )
                      : CachedNetworkImage(
                          imageUrl: coverUrl,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          fadeInDuration: Duration.zero,
                          fadeOutDuration: Duration.zero,
                          placeholder: (_, _) => const SizedBox.shrink(),
                          errorWidget: (_, _, _) => const SizedBox.shrink(),
                        ),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    baseBg.withValues(alpha: isDark ? 0.56 : 0.72),
                    baseBg.withValues(alpha: isDark ? 0.34 : 0.54),
                    baseBg.withValues(alpha: isDark ? 0.78 : 0.88),
                  ],
                  stops: const <double>[0.0, 0.46, 1.0],
                ),
              ),
            ),
          ],
        ],
      ),
    );

    /// 按播放时间构建本帧的结果光晕与暗角
    ///
    /// [elapsedMs] 距离动画开始的毫秒数
    Widget buildOutcomeGlow(double elapsedMs) {
      var auraColor = finalAura;
      var auraAlpha = isDark ? 0.24 : 0.14;
      Color? vignetteTint;
      var vignetteAlpha = 0.0;
      var collapseDimAlpha = 0.0;
      final collapseTint = isDark
          ? const Color(0xFF020306)
          : const Color(0xFF0F172A);

      if (!_isStaticReady) {
        if (_usesSharedUpgradeFirstBeat) {
          if (elapsedMs <= _sharedForkMs) {
            // 成功与两阶段奇迹在首段共用绿色光晕和亮度变化
            auraColor = firstAura;
            auraAlpha =
                (isDark ? 0.22 : 0.13) +
                _fxBell(elapsedMs, 140, 300, _sharedForkMs.toDouble()) *
                    (isDark ? 0.16 : 0.10);
          } else if (widget.outcome == TempleRefineOutcome.success) {
            auraColor = firstAura;
            auraAlpha = isDark ? 0.22 : 0.13;
          } else {
            final shift = Curves.easeOutCubic.transform(
              _fxNorm(elapsedMs, _sharedForkMs.toDouble(), 880),
            );
            auraColor = Color.lerp(firstAura, finalAura, shift)!;
            auraAlpha =
                (isDark ? 0.22 : 0.13) +
                _fxBell(elapsedMs, 840, 990, 1580) * (isDark ? 0.26 : 0.16);
          }
        } else {
          switch (widget.outcome) {
            case TempleRefineOutcome.miracle:
              final hit = (_timing.beat2 ?? _timing.beat1).toDouble();
              auraAlpha +=
                  _fxBell(elapsedMs, hit - 40, hit + 110, hit + 660) *
                  (isDark ? 0.24 : 0.14);
            case TempleRefineOutcome.success:
              break;
            case TempleRefineOutcome.stagnate:
              auraAlpha =
                  (isDark ? 0.16 : 0.09) +
                  _fxBell(elapsedMs, 180, 270, 600) * 0.07;
            case TempleRefineOutcome.damage:
              final pulse = _fxBell(elapsedMs, 110, 230, 560);
              auraAlpha = (isDark ? 0.18 : 0.11) + pulse * 0.12;
              vignetteTint = accentColor;
              vignetteAlpha = pulse * (isDark ? 0.24 : 0.12);
            case TempleRefineOutcome.collapse:
              final dip = _fxBell(elapsedMs, 0, 420, 1260);
              auraAlpha = (isDark ? 0.14 : 0.08) * (1.0 - dip * 0.55);
              vignetteTint = collapseTint;
              vignetteAlpha =
                  (isDark ? 0.26 : 0.10) +
                  _fxBell(elapsedMs, 20, 440, 1400) * (isDark ? 0.44 : 0.20);
              collapseDimAlpha = dip * (isDark ? 0.32 : 0.12);
          }
        }
      } else if (widget.outcome == TempleRefineOutcome.collapse) {
        auraAlpha = isDark ? 0.11 : 0.07;
        vignetteTint = collapseTint;
        vignetteAlpha = isDark ? 0.30 : 0.12;
      }

      final center = Alignment(0, focalAlignY);

      /// 以等级数字为中心绘制径向渐变
      ///
      /// [radius] 相对绘制区域短边的渐变半径
      /// [colors] 从中心向外使用的颜色顺序
      /// [stops] 各颜色对应的渐变位置
      Widget radialOverlay(
        double radius,
        List<Color> colors,
        List<double> stops,
      ) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: radius,
            colors: colors,
            stops: stops,
          ),
        ),
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          if (collapseDimAlpha > 0.01)
            ColoredBox(color: collapseTint.withValues(alpha: collapseDimAlpha)),
          radialOverlay(
            0.85,
            <Color>[
              auraColor.withValues(alpha: auraAlpha),
              auraColor.withValues(alpha: auraAlpha * 0.26),
              auraColor.withValues(alpha: 0.0),
            ],
            const <double>[0.0, 0.48, 1.0],
          ),
          if (vignetteTint != null && vignetteAlpha > 0.01)
            radialOverlay(
              1.05,
              <Color>[
                vignetteTint.withValues(alpha: 0.0),
                vignetteTint.withValues(alpha: vignetteAlpha * 0.42),
                vignetteTint.withValues(alpha: vignetteAlpha),
              ],
              const <double>[0.28, 0.72, 1.0],
            ),
        ],
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        staticCoverBase,
        if (_isStaticReady)
          buildOutcomeGlow(_timing.total.toDouble())
        else
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _revealController,
              builder: (context, _) =>
                  buildOutcomeGlow(_revealController.value * _timing.total),
            ),
          ),
      ],
    );
  }

  /// 显示当前结算结果，授权状态失效时改为显示关闭提示
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    if (_isInvalidated) {
      return _buildSessionInvalidatedView(colorScheme, palette);
    }
    return _buildFullScreenResultView(context, colorScheme, palette);
  }
}
