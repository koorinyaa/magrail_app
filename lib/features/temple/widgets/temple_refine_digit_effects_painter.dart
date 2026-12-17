part of 'temple_refine_settlement_animation.dart';

/// 以等级数字中心为基准绘制精炼结算的光带、冲击波和碎屑
class _TempleRefineDigitEffectsPainter extends CustomPainter {
  /// 创建精炼结算的特效绘制器
  ///
  /// [outcome] 服务端返回的本次精炼结果
  /// [elapsedMs] 当前播放已过毫秒数
  /// [timing] 本次结算演出各阶段的时间点
  /// [isStatic] 是否只绘制结算后的静态装饰
  /// [isDark] 是否为深色主题
  /// [accentColor] 本次结果主强调色
  /// [successAccentColor] 成功与两阶段奇迹共用的首段强调色
  /// [outcomeForeground] 本次结果文字前景色
  /// [isPlatinum] 结算后的精炼等级是否为 +25 或以上
  /// [firstBeatPlatinum] 首段显示的精炼等级是否为 +25 或以上
  /// [glyphHeight] 等级数字的排版高度
  /// [seed] 固定粒子位置与运动轨迹的种子
  const _TempleRefineDigitEffectsPainter({
    required this.outcome,
    required this.elapsedMs,
    required this.timing,
    required this.isStatic,
    required this.isDark,
    required this.accentColor,
    required this.successAccentColor,
    required this.outcomeForeground,
    required this.isPlatinum,
    required this.firstBeatPlatinum,
    required this.glyphHeight,
    required this.seed,
  });

  /// 决定特效样式的精炼结果
  final TempleRefineOutcome outcome;

  /// 当前帧距演出开始的毫秒数
  final double elapsedMs;

  /// 用于定位各段特效的时间点
  final _DigitRevealTiming timing;

  /// 是否仅绘制结算后的静态装饰
  final bool isStatic;

  /// 是否使用深色主题的特效强度
  final bool isDark;

  /// 当前结果的强调色
  final Color accentColor;

  /// 成功和两阶段奇迹共同使用的首段强调色
  final Color successAccentColor;

  /// 精炼结果的文字颜色
  final Color outcomeForeground;

  /// 结算后的精炼等级是否为 +25 或以上
  final bool isPlatinum;

  /// 首段显示的精炼等级是否为 +25 或以上
  final bool firstBeatPlatinum;

  /// 等级文字的排版高度，用于定位数字下方的光带
  final double glyphHeight;

  /// 固定同一次结算中粒子的位置与运动轨迹的种子
  final int seed;

  /// 按演出进度绘制当前结果的特效
  ///
  /// [canvas] 目标画布
  /// [size] 用于定位等级数字中心的绘制区域
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final focal = Offset(size.width * 0.5, size.height * 0.5);
    final span = math.max(size.width, glyphHeight * 2.2);

    // 数字落定后在下方淡入水平光带，崩坏结果省略光带
    final calm = isStatic
        ? 1.0
        : _fxNorm(
            elapsedMs,
            timing.revealStamp.toDouble(),
            timing.total.toDouble(),
          );
    if (calm > 0.01 && outcome != TempleRefineOutcome.collapse) {
      final lineColor =
          isPlatinum &&
              (outcome == TempleRefineOutcome.miracle ||
                  outcome == TempleRefineOutcome.success)
          ? Color.lerp(accentColor, const Color(0xFF60A5FA), 0.42)!
          : accentColor;
      _paintGlowLine(
        canvas,
        focal.dx,
        focal.dy + glyphHeight * 0.54,
        math.min(size.width * 0.38, 128.0),
        2.0,
        lineColor.withValues(alpha: calm * (isDark ? 0.34 : 0.24)),
      );
    }

    if (isStatic || elapsedMs >= timing.total) {
      return;
    }
    switch (outcome) {
      case TempleRefineOutcome.miracle:
        _paintMiracle(canvas, focal, span);
      case TempleRefineOutcome.success:
        _paintSuccess(canvas, focal, span);
      case TempleRefineOutcome.stagnate:
        _paintStagnate(canvas, focal, span);
      case TempleRefineOutcome.damage:
        _paintDamage(canvas, focal, span);
      case TempleRefineOutcome.collapse:
        _paintCollapse(canvas, focal, span);
    }
  }

  /// 绘制成功与两阶段奇迹共用的首段上升光带和光点
  ///
  /// [canvas] 目标画布
  /// [focal] 等级数字中心
  /// [span] 用于计算光效范围的参考宽度
  void _paintSharedFirstBeatFx(Canvas canvas, Offset focal, double span) {
    final hi = firstBeatPlatinum
        ? const Color(0xFFBAE6FD)
        : Color.lerp(successAccentColor, Colors.white, isDark ? 0.48 : 0.24)!;

    final streakA = _fxBell(elapsedMs, 0, 210, 540);
    if (streakA > 0.01) {
      _paintUpwardStreaks(
        canvas,
        focal,
        math.min(span * 0.40, 136.0),
        math.max(glyphHeight * 2.2, 194.0),
        _fxNorm(elapsedMs, 0, 540),
        streakA * (isDark ? 0.66 : 0.46),
        successAccentColor,
        hi,
        10,
      );
    }

    final moteT = _fxNorm(elapsedMs, 220, 700);
    if (moteT > 0.0 && moteT < 1.0) {
      final spreadX = math.min(span * 0.36, 130.0);
      for (var i = 0; i < 14; i++) {
        final h1 = _fxHash(seed * 19 + i * 11 + 2);
        final h2 = _fxHash(seed * 29 + i * 17 + 5);
        final h3 = _fxHash(seed * 41 + i * 7 + 9);
        final localT = ((moteT - h3 * 0.22) / 0.78).clamp(0.0, 1.0);
        if (localT <= 0.0 || localT >= 1.0) continue;
        final ease = Curves.easeOutCubic.transform(localT);
        final fade = math.sin(localT * math.pi);
        final x = focal.dx + (h1 - 0.5) * 2 * spreadX;
        final y =
            focal.dy +
            glyphHeight * (0.44 - h2 * 0.22) -
            (glyphHeight * 0.88 + h2 * glyphHeight * 0.72) * ease;
        _paintSoftDot(
          canvas,
          Offset(x, y),
          2.1 + h2 * 2.1,
          (i % 3 == 0 ? hi : successAccentColor).withValues(
            alpha: fade * (isDark ? 0.82 : 0.62),
          ),
        );
      }
    }
  }

  /// 绘制奇迹的后段流光和冲击环，两阶段奇迹先播放成功的首段特效
  ///
  /// [canvas] 目标画布
  /// [focal] 等级数字中心
  /// [span] 用于计算光效范围的参考宽度
  void _paintMiracle(Canvas canvas, Offset focal, double span) {
    final hitMs = (timing.beat2 ?? timing.beat1).toDouble();
    final hi = isPlatinum ? const Color(0xFFBAE6FD) : const Color(0xFFFDE68A);
    if (timing.midLevel != null) {
      _paintSharedFirstBeatFx(canvas, focal, span);
      final surgeA = _fxBell(elapsedMs, 700, 860, 1100);
      if (surgeA > 0.01) {
        _paintUpwardStreaks(
          canvas,
          focal,
          math.min(span * 0.44, 146.0),
          math.max(glyphHeight * 2.4, 210.0),
          _fxNorm(elapsedMs, 700, 1100),
          surgeA * (isDark ? 0.74 : 0.54),
          accentColor,
          hi,
          10,
        );
      }
    } else {
      final streakA = _fxBell(elapsedMs, 0, hitMs * 0.55, hitMs + 220);
      if (streakA > 0.01) {
        _paintUpwardStreaks(
          canvas,
          focal,
          math.min(span * 0.44, 146.0),
          math.max(glyphHeight * 2.4, 210.0),
          _fxNorm(elapsedMs, 0, hitMs + 220),
          streakA * (isDark ? 0.72 : 0.52),
          accentColor,
          hi,
          12,
        );
      }
    }

    final burstT = _fxNorm(elapsedMs, hitMs - 30, hitMs + 700);
    if (burstT > 0.0 && burstT < 1.0) {
      final ease = Curves.easeOutCubic.transform(burstT);
      final fade = 1.0 - Curves.easeInQuad.transform(burstT);
      _paintRing(
        canvas,
        focal,
        glyphHeight * 0.40 + span * 0.46 * ease,
        1.8 + 1.8 * (1.0 - ease),
        hi.withValues(alpha: fade * (isDark ? 0.76 : 0.56)),
      );
      final ring2T = _fxNorm(elapsedMs, hitMs + 60, hitMs + 780);
      if (ring2T > 0.0 && ring2T < 1.0) {
        final e2 = Curves.easeOutCubic.transform(ring2T);
        final f2 = 1.0 - Curves.easeInQuad.transform(ring2T);
        _paintRing(
          canvas,
          focal,
          glyphHeight * 0.34 + span * 0.54 * e2,
          1.6 + 1.2 * (1.0 - e2),
          accentColor.withValues(alpha: f2 * (isDark ? 0.60 : 0.44)),
        );
      }
      final flare = _fxBell(elapsedMs, hitMs - 20, hitMs + 95, hitMs + 540);
      if (flare > 0.01) {
        _paintBeam(
          canvas,
          focal,
          span * (0.30 + 0.16 * ease),
          1.4 + 2.2 * flare,
          0,
          hi.withValues(alpha: flare * (isDark ? 0.66 : 0.46)),
        );
        _paintBeam(
          canvas,
          focal,
          glyphHeight * (0.90 + 0.34 * ease),
          1.3 + 1.6 * flare,
          math.pi * 0.5,
          accentColor.withValues(alpha: flare * (isDark ? 0.52 : 0.36)),
        );
      }
    }

    final sparkT = _fxNorm(elapsedMs, hitMs - 10, hitMs + 860);
    if (sparkT > 0.0 && sparkT < 1.0) {
      final ease = Curves.easeOutQuart.transform(sparkT);
      final fade =
          1.0 -
          Curves.easeInCubic.transform(
            ((sparkT - 0.18) / 0.82).clamp(0.0, 1.0),
          );
      for (var i = 0; i < 16; i++) {
        final h1 = _fxHash(seed * 31 + i * 17 + 1);
        final h2 = _fxHash(seed * 47 + i * 23 + 3);
        final h3 = _fxHash(seed * 59 + i * 13 + 7);
        final angle = (i / 16.0) * math.pi * 2 + (h1 - 0.5) * 0.28;
        final dist =
            glyphHeight * 0.38 + (span * 0.26 + h2 * span * 0.24) * ease;
        final pos =
            focal +
            Offset(math.cos(angle) * dist, math.sin(angle) * dist * 0.84);
        _paintDiamond(
          canvas,
          pos,
          math.max(2.2, (2.6 + h3 * 2.8) * (1.0 - sparkT * 0.35)),
          angle,
          (i.isEven ? hi : accentColor).withValues(
            alpha: fade * (isDark ? 0.86 : 0.66),
          ),
        );
      }
    }
  }

  /// 绘制成功的首段上升特效
  ///
  /// [canvas] 目标画布
  /// [focal] 等级数字中心
  /// [span] 用于计算光效范围的参考宽度
  void _paintSuccess(Canvas canvas, Offset focal, double span) {
    _paintSharedFirstBeatFx(canvas, focal, span);
  }

  /// 绘制停滞时数字上方的光带和碰撞光效
  ///
  /// [canvas] 目标画布
  /// [focal] 等级数字中心
  /// [span] 用于计算光效范围的参考宽度
  void _paintStagnate(Canvas canvas, Offset focal, double span) {
    final lineAlpha = _fxBell(elapsedMs, 60, 270, 900);
    if (lineAlpha <= 0.01) return;
    // 将光带与停滞数字上移后的字形上沿对齐
    final limitY = focal.dy - glyphHeight * 0.42 - 26.0;
    final maxHalfW = math.min(span * 0.44, 152.0);
    final appear = Curves.easeOutCubic.transform(_fxNorm(elapsedMs, 60, 240));
    final lineColor = isDark ? const Color(0xFFD4D4D8) : outcomeForeground;
    _paintGlowLine(
      canvas,
      focal.dx,
      limitY,
      maxHalfW * (0.35 + 0.65 * appear),
      2.4,
      lineColor.withValues(alpha: lineAlpha * (isDark ? 0.74 : 0.60)),
    );

    final hitT = _fxNorm(elapsedMs, 245, 820);
    if (hitT > 0.0 && hitT < 1.0) {
      final ease = Curves.easeOutCubic.transform(hitT);
      final fade = 1.0 - Curves.easeInQuad.transform(hitT);
      final waveSpan = maxHalfW * (0.18 + 0.90 * ease);
      for (final dir in const <double>[-1.0, 1.0]) {
        _paintBeam(
          canvas,
          Offset(focal.dx + dir * waveSpan * 0.64, limitY),
          24.0 * (1.0 - ease * 0.45),
          1.4 + 2.0 * fade,
          0,
          lineColor.withValues(alpha: fade * (isDark ? 0.78 : 0.62)),
        );
      }
      for (var i = 0; i < 8; i++) {
        final dir = i.isEven ? 1.0 : -1.0;
        final h1 = _fxHash(seed * 23 + i * 11 + 4);
        final h2 = _fxHash(seed * 37 + i * 19 + 8);
        final dx = dir * (22.0 + (maxHalfW * 0.80 * h1 + 20.0) * ease);
        final dy = (h2 - 0.5) * 16.0 * ease + 8.0 * ease * ease;
        _paintSoftDot(
          canvas,
          Offset(focal.dx + dx, limitY + dy),
          2.0 + h1 * 1.6,
          lineColor.withValues(alpha: fade * (isDark ? 0.68 : 0.52)),
        );
      }
    }
  }

  /// 绘制受损时的斩痕和散落碎屑
  ///
  /// [canvas] 目标画布
  /// [focal] 等级数字中心
  /// [span] 用于计算光效范围的参考宽度
  void _paintDamage(Canvas canvas, Offset focal, double span) {
    final core = Color.lerp(
      accentColor,
      const Color(0xFFFFF7ED),
      isDark ? 0.58 : 0.32,
    )!;
    final slashT = _fxNorm(elapsedMs, 40, 360);
    if (slashT > 0.0 && slashT < 1.0) {
      final grow = Curves.easeOutExpo.transform((slashT * 2.1).clamp(0.0, 1.0));
      final fade =
          1.0 -
          Curves.easeInQuad.transform(((slashT - 0.28) / 0.72).clamp(0.0, 1.0));
      final halfLen = math.max(glyphHeight * 0.90, span * 0.32) * grow;
      _paintBeam(
        canvas,
        focal,
        halfLen,
        2.2 + 4.4 * fade,
        -0.62,
        accentColor.withValues(alpha: fade * (isDark ? 0.52 : 0.34)),
        blurSigma: 2.2,
      );
      _paintBeam(
        canvas,
        focal,
        halfLen * 0.92,
        1.3 + 1.3 * fade,
        -0.62,
        core.withValues(alpha: fade * (isDark ? 0.94 : 0.78)),
        blurSigma: 0.9,
      );
    }

    final debrisT = _fxNorm(elapsedMs, 185, 940);
    if (debrisT > 0.0 && debrisT < 1.0) {
      _paintDebris(
        canvas,
        focal,
        debrisT,
        14,
        math.max(180.0, glyphHeight * 2.1),
        accentColor,
        core,
        3,
        false,
        isDark ? 0.84 : 0.66,
      );
    }
  }

  /// 绘制崩坏时的冲击环与散落碎屑
  ///
  /// [canvas] 目标画布
  /// [focal] 等级数字中心
  /// [span] 用于计算光效范围的参考宽度
  void _paintCollapse(Canvas canvas, Offset focal, double span) {
    final tenseT = _fxNorm(elapsedMs, 160, 480);
    if (tenseT > 0.0 && tenseT < 1.0) {
      _paintRing(
        canvas,
        focal,
        glyphHeight * (0.96 - 0.30 * Curves.easeInCubic.transform(tenseT)),
        2.0,
        accentColor.withValues(
          alpha: math.sin(tenseT * math.pi) * (isDark ? 0.42 : 0.28),
        ),
      );
    }

    final burstT = _fxNorm(elapsedMs, 480, 940);
    if (burstT > 0.0 && burstT < 1.0) {
      final ease = Curves.easeOutCubic.transform(burstT);
      final fade = 1.0 - Curves.easeInQuad.transform(burstT);
      _paintRing(
        canvas,
        focal,
        glyphHeight * 0.44 + span * 0.44 * ease,
        1.7 + 1.4 * (1.0 - ease),
        accentColor.withValues(alpha: fade * (isDark ? 0.56 : 0.40)),
      );
    }

    final ashT = _fxNorm(elapsedMs, 480, 1460);
    if (ashT > 0.0 && ashT < 1.0) {
      final ash = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF52525B);
      _paintDebris(
        canvas,
        focal,
        ashT,
        22,
        math.max(240.0, glyphHeight * 2.9),
        ash,
        accentColor,
        5,
        true,
        isDark ? 0.74 : 0.60,
      );
    }
  }

  /// 从等级数字中心向外绘制下落的碎屑
  ///
  /// [canvas] 目标画布
  /// [focal] 碎屑的运动起点
  /// [t] 本段动画进度，范围为 0 至 1
  /// [count] 碎屑数量
  /// [gravity] 控制碎屑下落距离的系数
  /// [baseColor] 碎屑主色
  /// [hiColor] 高亮碎屑颜色
  /// [hiEvery] 每隔多少个碎屑使用高亮色
  /// [radial] 是否向四周散开，关闭时优先向两侧移动
  /// [maxAlpha] 淡出前的最大不透明度
  void _paintDebris(
    Canvas canvas,
    Offset focal,
    double t,
    int count,
    double gravity,
    Color baseColor,
    Color hiColor,
    int hiEvery,
    bool radial,
    double maxAlpha,
  ) {
    final fade =
        1.0 - Curves.easeInQuad.transform(((t - 0.18) / 0.82).clamp(0.0, 1.0));
    for (var i = 0; i < count; i++) {
      final h1 = _fxHash(seed * 53 + i * 19 + 1);
      final h2 = _fxHash(seed * 67 + i * 23 + 4);
      final h3 = _fxHash(seed * 79 + i * 11 + 8);
      final double vx;
      final double vy;
      if (radial) {
        final angle = (i / count) * math.pi * 2 + (h1 - 0.5) * 0.35;
        final speed = 40.0 + h2 * 112.0;
        vx = math.cos(angle) * speed;
        vy = math.sin(angle) * speed * 0.65 - 30.0;
      } else {
        final side = i.isEven ? 1.0 : -1.0;
        vx = side * (44.0 + h1 * 94.0);
        vy = (h2 - 0.62) * 108.0;
      }
      final pos = focal + Offset(vx * t, vy * t + 0.5 * gravity * t * t);
      _paintDiamond(
        canvas,
        pos,
        math.max(2.2, (2.3 + h3 * 2.7) * (1.0 - t * 0.28)),
        h2 * math.pi + t * (3.4 + h3 * 3.8) * (vx >= 0 ? 1 : -1),
        (i % hiEvery == 0 ? hiColor : baseColor).withValues(
          alpha: fade * maxAlpha,
        ),
      );
    }
  }

  /// 绘制沿数字两侧上升并逐渐淡出的光带
  ///
  /// [canvas] 目标画布
  /// [focal] 等级数字中心
  /// [spreadX] 光带的横向散布距离
  /// [travelH] 光带的上升距离
  /// [progress] 本段动画进度，范围为 0 至 1
  /// [alpha] 光带不透明度上限
  /// [primary] 光带主色
  /// [secondary] 部分光带的强调色
  /// [count] 光带数量
  void _paintUpwardStreaks(
    Canvas canvas,
    Offset focal,
    double spreadX,
    double travelH,
    double progress,
    double alpha,
    Color primary,
    Color secondary,
    int count,
  ) {
    for (var i = 0; i < count; i++) {
      final h1 = _fxHash(seed * 17 + i * 13 + 1);
      final h2 = _fxHash(seed * 29 + i * 19 + 5);
      final h3 = _fxHash(seed * 41 + i * 7 + 3);
      final side = i.isEven ? 1.0 : -1.0;
      final x = (focal.dx + side * (20.0 + h1 * spreadX)).roundToDouble();
      final phase = (progress * (1.15 + h2 * 0.55) + h3 * 0.45).clamp(0.0, 1.0);
      final yCenter =
          focal.dy +
          travelH * 0.52 -
          travelH * Curves.easeOutCubic.transform(phase);
      final localFade = math.sin(phase * math.pi) * alpha;
      if (localFade <= 0.01) continue;
      final rect = Rect.fromCenter(
        center: Offset(x, yCenter),
        width: 2.6,
        height: 28.0 + h2 * 42.0,
      );
      final color = i % 3 == 0 ? secondary : primary;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1.3)),
        Paint()
          ..isAntiAlias = true
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              color.withValues(alpha: 0.0),
              color.withValues(alpha: localFade),
              color.withValues(alpha: 0.0),
            ],
          ).createShader(rect),
      );
    }
  }

  /// 判断精炼结果、帧进度或绘制样式变化后是否重绘
  ///
  /// [oldDelegate] 上一帧的绘制器
  @override
  bool shouldRepaint(covariant _TempleRefineDigitEffectsPainter oldDelegate) {
    return oldDelegate.outcome != outcome ||
        oldDelegate.elapsedMs != elapsedMs ||
        oldDelegate.isStatic != isStatic ||
        oldDelegate.isDark != isDark ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.successAccentColor != successAccentColor ||
        oldDelegate.isPlatinum != isPlatinum ||
        oldDelegate.firstBeatPlatinum != firstBeatPlatinum ||
        oldDelegate.glyphHeight != glyphHeight ||
        oldDelegate.seed != seed;
  }
}

/// 将当前时间映射到 0 至 1，区间无长度时以结束时间为切换点
///
/// [v] 当前时间
/// [start] 区间开始时间
/// [end] 区间结束时间
double _fxNorm(double v, double start, double end) => end <= start
    ? (v >= end ? 1.0 : 0.0)
    : ((v - start) / (end - start)).clamp(0.0, 1.0);

/// 计算先增强后淡出的特效强度
///
/// [v] 当前时间
/// [start] 开始增强的时间
/// [peak] 达到最大强度的时间
/// [end] 完全淡出的时间
double _fxBell(double v, double start, double peak, double end) {
  if (v <= start || v >= end) return 0.0;
  return v <= peak
      ? Curves.easeOutCubic.transform(_fxNorm(v, start, peak))
      : 1.0 - Curves.easeInQuad.transform(_fxNorm(v, peak, end));
}

/// 从固定种子生成 0 至 1 的伪随机数
///
/// [value] 用于区分粒子的整数种子
double _fxHash(int value) {
  var x = value ^ 0x5DEECE66D;
  x = ((x >> 16) ^ x) * 0x45d9f3b;
  x = ((x >> 16) ^ x) * 0x45d9f3b;
  x = (x >> 16) ^ x;
  return (x & 0x7FFFFFFF) / 0x7FFFFFFF;
}
