part of 'temple_asset_refine_sheet_sections.dart';

/// 有新结算且记录了结算前等级时，在单行区域内纵向滚动数字
class _HeroRefineLevelTransition extends StatefulWidget {
  /// 创建当前精炼等级垂直滚轮过渡组件
  ///
  /// [refine] 当前精炼等级
  /// [previousRefine] 上一次结算前的精炼等级，为空时不播放滚动过渡
  /// [settlementSequence] 结算递增序号，仅序号变化时触发单次滚动
  /// [animatePlatinum] 精炼等级达到 +25 或以上时是否允许播放流光
  const _HeroRefineLevelTransition({
    required this.refine,
    required this.previousRefine,
    required this.settlementSequence,
    required this.animatePlatinum,
  });

  /// 差 1 级时的数字滚轮时长
  static const Duration _singleStepDuration = Duration(milliseconds: 320);

  /// 差 2 级时的数字滚轮时长
  static const Duration _doubleStepDuration = Duration(milliseconds: 560);

  /// 超过 2 级后每增加 1 个采样步长的增量时长（毫秒）
  static const int _extraStepDurationMs = 50;

  /// 大跨度跳变时的最大数字滚轮时长
  static const Duration _maxRollDuration = Duration(milliseconds: 860);

  /// 滚轮单次动画允许跨越的最大采样步数，避免大跨度生成过多中间状态
  static const int _maxReelSteps = 12;

  /// 数字滚动的缓动曲线
  static const Curve _rollCurve = Curves.fastOutSlowIn;

  /// 当前精炼等级
  final int refine;

  /// 上一次结算前的精炼等级，为空时不播放滚动过渡
  final int? previousRefine;

  /// 结算递增序号，用于识别新一次结算
  final int settlementSequence;

  /// 精炼等级达到 +25 或以上时是否允许播放流光
  final bool animatePlatinum;

  /// 按滚动步数计算播放时长，限制大跨度变化的总时长
  ///
  /// [stepCount] 本次滚轮需要跨越的采样步数
  static Duration _resolveDuration(int stepCount) {
    if (stepCount <= 1) {
      return _singleStepDuration;
    }
    if (stepCount == 2) {
      return _doubleStepDuration;
    }
    final extraMs = (stepCount - 2) * _extraStepDurationMs;
    final totalMs = math.min(
      _doubleStepDuration.inMilliseconds + extraMs,
      _maxRollDuration.inMilliseconds,
    );
    return Duration(milliseconds: totalMs);
  }

  /// 生成从结算前到结算后的滚动等级，变化跨度大时跳过部分中间值
  ///
  /// [fromRefine] 滚动起始精炼等级
  /// [toRefine] 滚动目标精炼等级
  static List<int> _buildReelSteps(int fromRefine, int toRefine) {
    final diff = toRefine - fromRefine;
    final stepCount = math.min(diff.abs(), _maxReelSteps);
    return List<int>.generate(stepCount + 1, (index) {
      if (index == 0) {
        return fromRefine;
      }
      if (index == stepCount) {
        return toRefine;
      }
      return fromRefine + ((diff * index) / stepCount).round();
    }, growable: false);
  }

  /// 解析滚轮数字槽位的最大宽度占位文本，避免位数变化引起水平裁切或中途抖动
  ///
  /// [fromRefine] 滚动起始精炼等级
  /// [toRefine] 滚动目标精炼等级
  static String _resolveWidthAnchorDigits(int fromRefine, int toRefine) {
    final fromDigits = '$fromRefine';
    final toDigits = '$toRefine';
    return fromDigits.length >= toDigits.length ? fromDigits : toDigits;
  }

  /// 创建精炼等级垂直滚轮过渡状态
  @override
  State<_HeroRefineLevelTransition> createState() =>
      _HeroRefineLevelTransitionState();
}

/// [_HeroRefineLevelTransition] 的动画状态管理
class _HeroRefineLevelTransitionState extends State<_HeroRefineLevelTransition>
    with SingleTickerProviderStateMixin {
  /// 滚轮过渡动画控制器
  late final AnimationController _controller;

  /// 带缓动曲线的归一化滚动进度动画
  late final CurvedAnimation _curvedProgress;

  /// 当前正在播放的滚轮采样序列，完成后清空
  List<int>? _reelSteps;

  /// 初始化滚轮动画控制器与缓动进度动画
  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: _HeroRefineLevelTransition._singleStepDuration,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            _reelSteps = null;
            if (mounted) {
              setState(() {});
            }
          }
        });
    _curvedProgress = CurvedAnimation(
      parent: _controller,
      curve: _HeroRefineLevelTransition._rollCurve,
    );
  }

  /// 依赖变化时响应系统减少动效开关，开启时立即中止进行中的滚轮动画
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _cancelTransition();
    }
  }

  /// 监听结算序号与等级变化，仅在新结算到达且未禁用动效时播放一次垂直滚轮过渡
  ///
  /// [oldWidget] 更新前的组件配置
  @override
  void didUpdateWidget(covariant _HeroRefineLevelTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    final fromRefine = widget.previousRefine;
    if (MediaQuery.disableAnimationsOf(context) ||
        fromRefine == null ||
        fromRefine == widget.refine) {
      _cancelTransition();
      return;
    }
    if (widget.settlementSequence != oldWidget.settlementSequence) {
      final steps = _HeroRefineLevelTransition._buildReelSteps(
        fromRefine,
        widget.refine,
      );
      _reelSteps = steps;
      _controller.duration = _HeroRefineLevelTransition._resolveDuration(
        steps.length - 1,
      );
      _controller.forward(from: 0);
      return;
    }
    final steps = _reelSteps;
    if (steps != null &&
        (steps.first != fromRefine || steps.last != widget.refine)) {
      _cancelTransition();
    }
  }

  /// 取消并重置当前进行中的等级滚轮过渡
  void _cancelTransition() {
    _reelSteps = null;
    if (_controller.isAnimating || _controller.value != 0) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  /// 释放动画控制器与缓动曲线资源
  @override
  void dispose() {
    _curvedProgress.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// 构建固定在左侧的加号前缀，跨色阶滚动时平滑衔接当前与下一个等级配色
  ///
  /// [currentValue] 当前滚出槽位对应的精炼等级
  /// [nextValue] 即将滚入槽位对应的精炼等级
  /// [fraction] 当前单步插值进度（0 至 1）
  /// [colorScheme] 当前主题配色方案
  /// [palette] 圣殿精炼语义色板
  Widget _buildStablePlusSign({
    required int currentValue,
    required int nextValue,
    required double fraction,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
  }) {
    final dominantValue = fraction < 0.5 ? currentValue : nextValue;
    if (isPlatinumTempleRefine(dominantValue)) {
      return TempleRefinePlatinumLevelText(
        text: '+',
        style: _HeroRefineLevelDisplay._resolveTextStyle(
          refine: dominantValue,
          colorScheme: colorScheme,
          palette: palette,
        ),
        isDark: palette.isDark,
        animate: false,
      );
    }
    final currentStyle = _HeroRefineLevelDisplay._resolveTextStyle(
      refine: currentValue,
      colorScheme: colorScheme,
      palette: palette,
    );
    final nextStyle = _HeroRefineLevelDisplay._resolveTextStyle(
      refine: nextValue,
      colorScheme: colorScheme,
      palette: palette,
    );
    final blendedColor =
        !isPlatinumTempleRefine(currentValue) &&
            !isPlatinumTempleRefine(nextValue)
        ? Color.lerp(currentStyle.color, nextStyle.color, fraction)
        : (fraction < 0.5 ? currentStyle.color : nextStyle.color);
    return Text(
      '+',
      maxLines: 1,
      softWrap: false,
      style: currentStyle.copyWith(color: blendedColor),
    );
  }

  /// 在滚轮中显示单个等级的数字和对应配色
  ///
  /// [refine] 当前槽位展示的精炼等级
  /// [colorScheme] 当前主题配色方案
  /// [palette] 圣殿精炼语义色板
  Widget _buildReelDigits({
    required int refine,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
  }) {
    final style = _HeroRefineLevelDisplay._resolveTextStyle(
      refine: refine,
      colorScheme: colorScheme,
      palette: palette,
    );
    final digits = '$refine';
    if (!isPlatinumTempleRefine(refine)) {
      return Text(digits, maxLines: 1, softWrap: false, style: style);
    }
    return TempleRefinePlatinumLevelText(
      text: digits,
      style: style,
      isDark: palette.isDark,
      animate: false,
    );
  }

  /// 构建当前精炼等级或其单行裁切垂直滚轮过渡视图
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final steps = _reelSteps;
    if (MediaQuery.disableAnimationsOf(context) ||
        steps == null ||
        !_controller.isAnimating) {
      return _HeroRefineLevelDisplay(
        refine: widget.refine,
        animatePlatinum: widget.animatePlatinum,
      );
    }

    final fromRefine = steps.first;
    final toRefine = steps.last;
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final totalSteps = steps.length - 1;
    final isIncreasing = toRefine > fromRefine;
    final widthAnchorDigits =
        _HeroRefineLevelTransition._resolveWidthAnchorDigits(
          fromRefine,
          toRefine,
        );
    final anchorStyle = _HeroRefineLevelDisplay._resolveTextStyle(
      refine: toRefine,
      colorScheme: colorScheme,
      palette: palette,
    );

    return Semantics(
      label: '+${widget.refine}',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _curvedProgress,
        builder: (context, _) {
          final progress = _curvedProgress.value.clamp(0.0, 1.0);
          final scaled = progress * totalSteps;
          final stepIndex = scaled.floor().clamp(0, totalSteps - 1);
          final fraction = (scaled - stepIndex).clamp(0.0, 1.0);
          final currentValue = steps[stepIndex];
          final nextValue = steps[stepIndex + 1];
          final currentOffsetY = isIncreasing ? -fraction : fraction;
          final nextOffsetY = isIncreasing ? 1.0 - fraction : fraction - 1.0;

          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildStablePlusSign(
                currentValue: currentValue,
                nextValue: nextValue,
                fraction: fraction,
                colorScheme: colorScheme,
                palette: palette,
              ),
              ClipRect(
                child: Stack(
                  alignment: Alignment.centerLeft,
                  clipBehavior: Clip.hardEdge,
                  children: [
                    // 用最宽的等级文本固定滚动区域的宽度和行高
                    IgnorePointer(
                      child: Visibility(
                        visible: false,
                        maintainSize: true,
                        maintainAnimation: true,
                        maintainState: true,
                        child: Text(
                          widthAnchorDigits,
                          maxLines: 1,
                          softWrap: false,
                          style: anchorStyle,
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionalTranslation(
                          translation: Offset(0, currentOffsetY),
                          child: _buildReelDigits(
                            refine: currentValue,
                            colorScheme: colorScheme,
                            palette: palette,
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionalTranslation(
                          translation: Offset(0, nextOffsetY),
                          child: _buildReelDigits(
                            refine: nextValue,
                            colorScheme: colorScheme,
                            palette: palette,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
