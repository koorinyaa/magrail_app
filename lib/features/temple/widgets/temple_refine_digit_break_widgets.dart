part of 'temple_refine_settlement_animation.dart';

/// 构建受损和崩坏的等级数字动画
extension _TempleRefineDigitBreakWidgets
    on _TempleRefineSettlementAnimationState {
  /// 在等级区域绘制结算前数字的裂纹和碎片，供受损和崩坏共用
  ///
  /// [context] 用于读取文字缩放与排版方向的上下文
  /// [stageSize] 等级数字与碎片所在的绘制区域
  /// [prevLevel] 结算前的精炼等级
  /// [glyphStyle] 等级数字的排版样式
  /// [colorScheme] 当前主题配色
  /// [timing] 结算演出各阶段的时间点
  /// [isCollapse] 是否按崩坏结果把数字分成多块
  /// [crackColor] 裂纹颜色
  /// [shatterTintColor] 碎片分离后的渐变目标颜色
  /// [crackStartMs] 裂纹开始蔓延的时刻，单位为毫秒
  /// [crackSpanMs] 裂纹蔓延时长，单位为毫秒
  /// [breakStartMs] 碎片开始分离的时刻，单位为毫秒
  /// [breakSpanMs] 碎片分离时长，单位为毫秒
  /// [shakeDelayMs] 碎片叠层开始左右晃动的时刻，单位为毫秒
  /// [shakeDurationMs] 左右晃动时长，单位为毫秒
  /// [shakeHz] 左右晃动的频率，单位为赫兹
  /// [shakeAmount] 左右晃动的位移幅度
  /// [seed] 用于固定同次演出中裂纹位置和碎片方向的种子
  Widget _buildShatterOverlay({
    required BuildContext context,
    required Size stageSize,
    required int prevLevel,
    required TextStyle glyphStyle,
    required ColorScheme colorScheme,
    required _DigitRevealTiming timing,
    required bool isCollapse,
    required Color crackColor,
    required Color shatterTintColor,
    required int crackStartMs,
    required double crackSpanMs,
    required int breakStartMs,
    required double breakSpanMs,
    required int shakeDelayMs,
    required int shakeDurationMs,
    required double shakeHz,
    required double shakeAmount,
    required int seed,
  }) {
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);

    return _animateReveal(
      AnimatedBuilder(
        animation: _revealController,
        builder: (context, _) {
          final elapsed = _revealController.value * timing.total;
          final crackP = ((elapsed - crackStartMs) / crackSpanMs).clamp(
            0.0,
            1.0,
          );
          final breakP = ((elapsed - breakStartMs) / breakSpanMs).clamp(
            0.0,
            1.0,
          );
          if (breakP >= 1.0) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            size: stageSize,
            painter: TempleRefineDigitShatterPainter(
              text: '+$prevLevel',
              style: glyphStyle.copyWith(color: colorScheme.onSurface),
              textScaler: textScaler,
              textDirection: textDirection,
              crackProgress: crackP,
              breakProgress: breakP,
              isCollapse: isCollapse,
              crackColor: crackColor,
              shatterTintColor: shatterTintColor,
              seed: seed,
            ),
          );
        },
      ),
      (a) => a.shakeX(
        delay: shakeDelayMs.ms,
        duration: shakeDurationMs.ms,
        hz: shakeHz,
        amount: shakeAmount,
      ),
    );
  }

  /// 受损时让结算前的数字裂开，显示结算后等级
  ///
  /// [context] 用于读取文字缩放与排版方向的上下文
  /// [stageSize] 等级数字与碎片所在的绘制区域
  /// [glyphStyle] 等级数字的排版样式
  /// [colorScheme] 当前主题配色
  /// [palette] 精炼结果配色
  /// [accentColor] 裂纹使用的结果强调色
  /// [timing] 结算演出各阶段的时间点
  Widget _buildDamageCrackDropStage({
    required BuildContext context,
    required Size stageSize,
    required TextStyle glyphStyle,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required Color accentColor,
    required _DigitRevealTiming timing,
  }) {
    final prev = widget.previousLevel;
    final next = widget.finalLevel;
    final (outcomeFg, _) = palette.colorsForOutcome(TempleRefineOutcome.damage);
    final dropAt = timing.finalLevelAt;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        _animateReveal(
          _buildCenteredDigit(
            level: next,
            glyphStyle: glyphStyle,
            color: outcomeFg,
          ),
          (a) => a
              .fadeIn(delay: dropAt.ms, duration: 170.ms)
              .moveY(
                delay: dropAt.ms,
                duration: 240.ms,
                curve: Curves.easeOutCubic,
                begin: prev == next ? 0 : -42,
                end: 0,
              )
              .shakeX(
                delay: (dropAt + 55).ms,
                duration: 240.ms,
                hz: 8,
                amount: 6.5,
              ),
        ),
        _buildShatterOverlay(
          context: context,
          stageSize: stageSize,
          prevLevel: prev,
          glyphStyle: glyphStyle,
          colorScheme: colorScheme,
          timing: timing,
          isCollapse: false,
          crackColor: accentColor,
          shatterTintColor: outcomeFg,
          crackStartMs: 40,
          crackSpanMs: 175.0,
          breakStartMs: 220,
          breakSpanMs: 400.0,
          shakeDelayMs: 95,
          shakeDurationMs: 200,
          shakeHz: 11,
          shakeAmount: 6.0,
          seed: widget.settlementSequence * 13 + prev + 5,
        ),
      ],
    );
  }

  /// 崩坏时让结算前的数字碎裂下落，再显示结算后等级
  ///
  /// [context] 用于读取文字缩放与排版方向的上下文
  /// [stageSize] 等级数字与碎片所在的绘制区域
  /// [glyphStyle] 等级数字的排版样式
  /// [colorScheme] 当前主题配色
  /// [palette] 精炼结果配色
  /// [accentColor] 裂纹使用的结果强调色
  /// [timing] 结算演出各阶段的时间点
  Widget _buildCollapseShatterStage({
    required BuildContext context,
    required Size stageSize,
    required TextStyle glyphStyle,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required Color accentColor,
    required _DigitRevealTiming timing,
  }) {
    final prev = widget.previousLevel;
    final next = widget.finalLevel;
    final (outcomeFg, _) = palette.colorsForOutcome(
      TempleRefineOutcome.collapse,
    );
    final ashTint = palette.isDark
        ? const Color(0xFF71717A)
        : const Color(0xFF52525B);

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        _animateReveal(
          _buildCenteredDigit(
            level: next,
            glyphStyle: glyphStyle,
            color: outcomeFg,
          ),
          (a) => a
              .fadeIn(
                delay: timing.finalLevelAt.ms,
                duration: 300.ms,
                curve: Curves.easeOutCubic,
              )
              .scaleXY(
                delay: timing.finalLevelAt.ms,
                duration: 320.ms,
                curve: Curves.easeOutCubic,
                begin: 0.86,
                end: 1.0,
              ),
        ),
        // 40..320ms 蔓延字形内赤纹，320..480ms 顿帧蓄压，480..1240ms 真实字形 11 片翻滚坠落
        _buildShatterOverlay(
          context: context,
          stageSize: stageSize,
          prevLevel: prev,
          glyphStyle: glyphStyle,
          colorScheme: colorScheme,
          timing: timing,
          isCollapse: true,
          crackColor: accentColor,
          shatterTintColor: ashTint,
          crackStartMs: 40,
          crackSpanMs: 280.0,
          breakStartMs: 480,
          breakSpanMs: 760.0,
          shakeDelayMs: 180,
          shakeDurationMs: 360,
          shakeHz: 14,
          shakeAmount: 7.0,
          seed: widget.settlementSequence * 19 + prev * 3 + 7,
        ),
      ],
    );
  }
}
