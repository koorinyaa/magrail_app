part of 'temple_refine_settlement_animation.dart';

/// 根据精炼结果播放等级数字的升降、回弹或破碎动画
extension _TempleRefineDigitOutcomeWidgets
    on _TempleRefineSettlementAnimationState {
  /// 让升级前的数字下压后向上移出并淡出
  ///
  /// [level] 升级前的精炼等级
  /// [glyphStyle] 等级数字的排版样式
  /// [color] 等级数字颜色
  /// [pressMs] 下压时长，单位为毫秒
  /// [pressY] 向下位移的逻辑像素数
  /// [liftMs] 上升时长，单位为毫秒
  /// [liftY] 上升位移，负值表示向上
  /// [fadeOutDelayMs] 距演出开始多少毫秒后淡出
  /// [fadeOutMs] 淡出时长，单位为毫秒
  /// [pressScale] 下压后的字号缩放比例
  Widget _buildLiftOutDigit({
    required int level,
    required TextStyle glyphStyle,
    required Color color,
    required int pressMs,
    required double pressY,
    required int liftMs,
    required double liftY,
    required int fadeOutDelayMs,
    required int fadeOutMs,
    double pressScale = 1.0,
  }) {
    return _animateReveal(
      _buildCenteredDigit(level: level, glyphStyle: glyphStyle, color: color),
      (a) {
        if (pressScale != 1.0) {
          a.scaleXY(
            delay: 0.ms,
            duration: pressMs.ms,
            begin: 1.0,
            end: pressScale,
          );
        }
        a
            .moveY(delay: 0.ms, duration: pressMs.ms, begin: 0, end: pressY)
            .moveY(
              delay: pressMs.ms,
              duration: liftMs.ms,
              curve: Curves.easeInCubic,
              begin: 0,
              end: liftY,
            )
            .fadeOut(delay: fadeOutDelayMs.ms, duration: fadeOutMs.ms);
      },
    );
  }

  /// 显示升级后的数字，放大后恢复原尺寸并播放扫光
  ///
  /// [level] 待显示的升级后等级
  /// [glyphStyle] 等级数字的排版样式
  /// [color] 等级数字颜色
  /// [enterAt] 入场时刻，单位为毫秒
  /// [peakScale] 放大阶段的最大缩放比例
  /// [slideUp] 是否从下方淡入
  /// [firstShimmerColor] 第一次扫光的颜色
  /// [secondShimmerColor] 第二次扫光的颜色，可为空
  /// [withImpactShake] 是否在入场后播放左右晃动
  Widget _buildUpgradeLandDigit({
    required int level,
    required TextStyle glyphStyle,
    required Color color,
    required int enterAt,
    required double peakScale,
    required bool slideUp,
    required Color firstShimmerColor,
    Color? secondShimmerColor,
    bool withImpactShake = false,
  }) {
    return _animateReveal(
      _buildCenteredDigit(
        level: level,
        glyphStyle: glyphStyle,
        color: color,
        platinumGlow: true,
      ),
      (a) {
        if (slideUp) {
          a
              .fadeIn(delay: enterAt.ms, duration: 120.ms)
              .moveY(
                delay: enterAt.ms,
                duration: 210.ms,
                curve: Curves.easeOutBack,
                begin: 68,
                end: 0,
              );
        }
        a
            .scaleXY(
              delay: enterAt.ms,
              duration: 195.ms,
              curve: Curves.easeOutBack,
              begin: slideUp ? 0.78 : 0.88,
              end: peakScale,
            )
            .scaleXY(
              delay: (enterAt + 195).ms,
              duration: 220.ms,
              curve: Curves.easeOutCubic,
              begin: 1.0,
              end: 1 / peakScale,
            )
            .shimmer(
              delay: (enterAt + 90).ms,
              duration: 420.ms,
              color: firstShimmerColor,
              angle: -0.45,
            );
        if (withImpactShake) {
          a.shakeX(
            delay: (enterAt + 40).ms,
            duration: 180.ms,
            hz: 9,
            amount: 3.5,
          );
        }
        if (secondShimmerColor != null) {
          a.shimmer(
            delay: (enterAt + 340).ms,
            duration: 420.ms,
            color: secondShimmerColor,
            angle: 0.45,
          );
        }
      },
    );
  }

  /// 构建成功与两拍奇迹在 0 至 700ms 共享的首段数字上跃与白扫光轨道，按绝对毫秒确保分岔前一致
  ///
  /// [prevLevel] 结算前等级
  /// [firstLevel] 首拍落定展示的真实等级（成功为最终等级，两拍奇迹为中间级）
  /// [glyphStyle] 首段统一排版样式
  /// [colorScheme] 当前主题配色方案
  /// [palette] 圣殿精炼语义色板
  /// [afterFork] 700ms 分岔点之后追加在首拍数字上的轨道配置，可为空
  List<Widget> _buildSharedUpgradeFirstBeat({
    required int prevLevel,
    required int firstLevel,
    required TextStyle glyphStyle,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    void Function(Animate a)? afterFork,
  }) {
    final (successFg, _) = palette.colorsForOutcome(
      TempleRefineOutcome.success,
    );
    final shimmerColor = Colors.white.withValues(
      alpha: palette.isDark ? 0.78 : 0.90,
    );
    return <Widget>[
      _buildLiftOutDigit(
        level: prevLevel,
        glyphStyle: glyphStyle,
        color: colorScheme.onSurface,
        pressMs: 95,
        pressY: 10,
        pressScale: 0.90,
        liftMs: 185,
        liftY: -76,
        fadeOutDelayMs: 110,
        fadeOutMs: 155,
      ),
      _animateReveal(
        _buildCenteredDigit(
          level: firstLevel,
          glyphStyle: glyphStyle,
          color: successFg,
          platinumGlow: true,
        ),
        (a) {
          a
              .fadeIn(delay: 170.ms, duration: 120.ms)
              .moveY(
                delay: 170.ms,
                duration: 180.ms,
                curve: Curves.easeOutCubic,
                begin: 62,
                end: 0,
              )
              .scaleXY(
                delay: 200.ms,
                duration: 155.ms,
                curve: Curves.easeOutBack,
                begin: 0.84,
                end: 1.14,
              )
              .scaleXY(
                delay: 355.ms,
                duration: 165.ms,
                curve: Curves.easeOutCubic,
                begin: 1.0,
                end: 1 / 1.14,
              )
              .shimmer(
                delay: 260.ms,
                duration: 420.ms,
                color: shimmerColor,
                angle: -0.45,
              );
          afterFork?.call(a);
        },
      ),
    ];
  }

  /// 奇迹两拍递进升阶（存在真实中间级时）：0 至 700ms 共享成功首拍，700ms 后二次蓄压爆跃终级
  ///
  /// [firstBeatStyle] 首段统一排版样式
  /// [finalStyle] 终态等级排版样式
  /// [colorScheme] 当前主题配色方案
  /// [palette] 圣殿精炼语义色板
  /// [accentColor] 奇迹结果主强调色
  /// [midLevel] 服务端真实跨度内的中间等级
  /// [timing] 本次揭晓的关键时间节点
  Widget _buildMiracleTwoBeatStage({
    required TextStyle firstBeatStyle,
    required TextStyle finalStyle,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required Color accentColor,
    required int midLevel,
    required _DigitRevealTiming timing,
  }) {
    final prev = widget.previousLevel;
    final next = widget.finalLevel;
    final (outcomeFg, _) = palette.colorsForOutcome(
      TempleRefineOutcome.miracle,
    );
    final finalAt = timing.finalLevelAt;
    final secondShimmer =
        (isPlatinumTempleRefine(next) ? const Color(0xFFBAE6FD) : accentColor)
            .withValues(alpha: 0.74);

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        ..._buildSharedUpgradeFirstBeat(
          prevLevel: prev,
          firstLevel: midLevel,
          glyphStyle: firstBeatStyle,
          colorScheme: colorScheme,
          palette: palette,
          afterFork: (a) => a
              .scaleXY(delay: 700.ms, duration: 95.ms, begin: 1.0, end: 0.88)
              .moveY(delay: 700.ms, duration: 95.ms, begin: 0, end: 10)
              .moveY(
                delay: 795.ms,
                duration: 150.ms,
                curve: Curves.easeInCubic,
                begin: 0,
                end: -84,
              )
              .fadeOut(delay: 805.ms, duration: 130.ms),
        ),
        _buildUpgradeLandDigit(
          level: next,
          glyphStyle: finalStyle,
          color: outcomeFg,
          enterAt: finalAt,
          peakScale: 1.26,
          slideUp: true,
          firstShimmerColor: const Color(0xFFFDE68A).withValues(alpha: 0.84),
          secondShimmerColor: secondShimmer,
          withImpactShake: true,
        ),
      ],
    );
  }

  /// 成功结果演出：0 至 700ms 与两拍奇迹共享完整首段上跃与白扫光，700ms 后平稳收束
  ///
  /// [glyphStyle] 巨幅等级排版样式
  /// [colorScheme] 当前主题配色方案
  /// [palette] 圣殿精炼语义色板
  /// [timing] 本次揭晓的关键时间节点
  Widget _buildSuccessStage({
    required TextStyle glyphStyle,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required _DigitRevealTiming timing,
  }) {
    final prev = widget.previousLevel;
    final next = widget.finalLevel;
    final (successFg, _) = palette.colorsForOutcome(
      TempleRefineOutcome.success,
    );
    final shimmerColor = Colors.white.withValues(
      alpha: palette.isDark ? 0.78 : 0.90,
    );

    if (prev == next) {
      return _buildUpgradeLandDigit(
        level: next,
        glyphStyle: glyphStyle,
        color: successFg,
        enterAt: timing.finalLevelAt,
        peakScale: 1.14,
        slideUp: false,
        firstShimmerColor: shimmerColor,
      );
    }

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: _buildSharedUpgradeFirstBeat(
        prevLevel: prev,
        firstLevel: next,
        glyphStyle: glyphStyle,
        colorScheme: colorScheme,
        palette: palette,
      ),
    );
  }

  /// 无真实中间级时的奇迹单拍强跃，保持实际等级准确展示
  ///
  /// [firstBeatStyle] 结算前等级排版样式
  /// [finalStyle] 终态等级排版样式
  /// [colorScheme] 当前主题配色方案
  /// [palette] 圣殿精炼语义色板
  /// [accentColor] 奇迹结果主强调色
  /// [timing] 本次揭晓的关键时间节点
  Widget _buildSingleBeatMiracleStage({
    required TextStyle firstBeatStyle,
    required TextStyle finalStyle,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required Color accentColor,
    required _DigitRevealTiming timing,
  }) {
    final prev = widget.previousLevel;
    final next = widget.finalLevel;
    final (outcomeFg, _) = palette.colorsForOutcome(
      TempleRefineOutcome.miracle,
    );
    final firstShimmer = const Color(
      0xFFFDE68A,
    ).withValues(alpha: palette.isDark ? 0.78 : 0.90);
    final secondShimmer = accentColor.withValues(alpha: 0.72);

    if (prev == next) {
      return _buildUpgradeLandDigit(
        level: next,
        glyphStyle: finalStyle,
        color: outcomeFg,
        enterAt: timing.finalLevelAt,
        peakScale: 1.24,
        slideUp: false,
        firstShimmerColor: firstShimmer,
        secondShimmerColor: secondShimmer,
        withImpactShake: true,
      );
    }

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        _buildLiftOutDigit(
          level: prev,
          glyphStyle: firstBeatStyle,
          color: colorScheme.onSurface,
          pressMs: 85,
          pressY: 8,
          liftMs: 190,
          liftY: -78,
          fadeOutDelayMs: 95,
          fadeOutMs: 160,
        ),
        _buildUpgradeLandDigit(
          level: next,
          glyphStyle: finalStyle,
          color: outcomeFg,
          enterAt: timing.finalLevelAt,
          peakScale: 1.24,
          slideUp: true,
          firstShimmerColor: firstShimmer,
          secondShimmerColor: secondShimmer,
          withImpactShake: true,
        ),
      ],
    );
  }

  /// 让等级数字向上移动后弹回原位，保持原等级
  ///
  /// [glyphStyle] 等级数字的排版样式
  /// [colorScheme] 当前主题配色
  /// [palette] 精炼结果配色
  /// [timing] 结算演出各阶段的时间点
  Widget _buildStagnateReboundStage({
    required TextStyle glyphStyle,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required _DigitRevealTiming timing,
  }) {
    final level = widget.finalLevel;
    final (outcomeFg, _) = palette.colorsForOutcome(
      TempleRefineOutcome.stagnate,
    );

    return _animateReveal(
      Stack(
        alignment: Alignment.center,
        children: [
          _animateReveal(
            _buildCenteredDigit(
              level: level,
              glyphStyle: glyphStyle,
              color: colorScheme.onSurface,
            ),
            (a) => a.fadeOut(delay: (timing.beat1 - 15).ms, duration: 170.ms),
          ),
          _animateReveal(
            _buildCenteredDigit(
              level: level,
              glyphStyle: glyphStyle,
              color: outcomeFg,
            ),
            (a) => a.fadeIn(delay: (timing.beat1 - 15).ms, duration: 170.ms),
          ),
        ],
      ),
      (a) => a
          .moveY(
            delay: 0.ms,
            duration: 225.ms,
            curve: Curves.easeOutCubic,
            begin: 0,
            end: -26,
          )
          .scaleXY(delay: 0.ms, duration: 225.ms, begin: 1.0, end: 1.06)
          .moveY(
            delay: 300.ms,
            duration: 260.ms,
            curve: Curves.bounceOut,
            begin: 0,
            end: 26,
          )
          .scaleXY(
            delay: 300.ms,
            duration: 260.ms,
            curve: Curves.easeOutCubic,
            begin: 1.0,
            end: 1 / 1.06,
          ),
    );
  }
}
