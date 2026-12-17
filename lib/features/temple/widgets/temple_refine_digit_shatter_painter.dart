import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

part 'temple_refine_shatter_geometry.dart';

/// 绘制受损和崩坏时结算前等级数字的裂纹与碎片
class TempleRefineDigitShatterPainter extends CustomPainter {
  /// 创建旧等级数字裂纹与碎裂绘制器
  ///
  /// [text] 结算前的等级文本
  /// [style] 与完整等级数字一致的排版样式
  /// [textScaler] 当前界面文字缩放设置
  /// [textDirection] 当前文字排版方向
  /// [crackProgress] 0 至 1 的裂纹蔓延进度
  /// [breakProgress] 碎片分离的进度，范围为 0 至 1
  /// [isCollapse] 是否为崩坏结果，崩坏时散落多块碎片，受损时裂成两块
  /// [crackColor] 裂隙高亮与断口边缘色
  /// [shatterTintColor] 数字碎片分离时逐渐过渡到的颜色
  /// [seed] 用于固定同次结算中裂纹与碎片的位置
  const TempleRefineDigitShatterPainter({
    required this.text,
    required this.style,
    required this.textScaler,
    required this.textDirection,
    required this.crackProgress,
    required this.breakProgress,
    required this.isCollapse,
    required this.crackColor,
    required this.shatterTintColor,
    required this.seed,
  });

  /// 结算前的等级文本
  final String text;

  /// 与常规数字一致的排版样式
  final TextStyle style;

  /// 当前界面文字缩放器
  final TextScaler textScaler;

  /// 当前文字排版方向
  final TextDirection textDirection;

  /// 裂纹蔓延进度，范围 0 至 1
  final double crackProgress;

  /// 裂开或碎裂坠落进度，范围 0 至 1
  final double breakProgress;

  /// 是否为崩坏多片碎裂模式
  final bool isCollapse;

  /// 裂隙高亮与断口边缘色
  final Color crackColor;

  /// 碎裂后字形渐暗过渡色
  final Color shatterTintColor;

  /// 用于固定同次结算中裂纹与碎片的位置
  final int seed;

  /// 按动画进度绘制结算前的完整等级数字、裂纹或碎片
  ///
  /// [canvas] 目标画布
  /// [size] 绘制舞台尺寸
  @override
  void paint(Canvas canvas, Size size) {
    final baseColor = style.color ?? Colors.white;
    final currentColor = Color.lerp(
      baseColor,
      shatterTintColor,
      (breakProgress * (isCollapse ? 0.72 : 0.45)).clamp(0.0, 1.0),
    )!;
    final fadeAlpha = isCollapse
        ? (1.0 -
              Curves.easeInQuad.transform(
                ((breakProgress - 0.12) / 0.88).clamp(0.0, 1.0),
              ))
        : (1.0 - Curves.easeInCubic.transform(breakProgress.clamp(0.0, 1.0)));
    if (fadeAlpha <= 0.01) {
      return;
    }

    // 完整数字和碎片共用文字排版，使裂开前后的字形一致
    final glyphPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(color: currentColor.withValues(alpha: fadeAlpha)),
      ),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final breakAmount = isCollapse
        ? breakProgress.clamp(0.0, 1.0)
        : Curves.easeOutCubic.transform(breakProgress.clamp(0.0, 1.0));
    final isBreaking = breakAmount > 0.005;
    final edgePainter = isBreaking
        ? (TextPainter(
            text: TextSpan(
              text: text,
              style: _buildSoftEdgeStyle(
                base: style,
                color: crackColor.withValues(alpha: fadeAlpha * 0.34),
              ),
            ),
            textDirection: textDirection,
            textScaler: textScaler,
            maxLines: 1,
          )..layout())
        : null;

    try {
      final origin = Offset(
        (size.width - glyphPainter.width) * 0.5,
        (size.height - glyphPainter.height) * 0.5,
      );
      final pad = math.max(6.0, glyphPainter.height * 0.08);
      final glyphBounds = Rect.fromLTWH(
        origin.dx - pad,
        origin.dy - pad,
        glyphPainter.width + pad * 2,
        glyphPainter.height + pad * 2,
      );

      if (isCollapse) {
        _paintCollapseShatter(
          canvas: canvas,
          bounds: glyphBounds,
          glyphOrigin: origin,
          glyphPainter: glyphPainter,
          edgePainter: edgePainter,
          baseColor: baseColor,
          fadeAlpha: fadeAlpha,
          t: breakAmount,
        );
      } else {
        _paintDamageSplit(
          canvas: canvas,
          bounds: glyphBounds,
          glyphOrigin: origin,
          glyphPainter: glyphPainter,
          edgePainter: edgePainter,
          baseColor: baseColor,
          fadeAlpha: fadeAlpha,
          splitT: breakAmount,
        );
      }
    } finally {
      edgePainter?.dispose();
      glyphPainter.dispose();
    }
  }

  /// 沿斜向裂纹将受损的等级数字分为两块，并绘制错位淡出的碎片
  ///
  /// [canvas] 目标画布
  /// [bounds] 完整数字的绘制边界
  /// [glyphOrigin] 完整数字的绘制起点
  /// [glyphPainter] 数字文字排版与绘制对象
  /// [edgePainter] 断口边缘的文字绘制对象，可为空
  /// [baseColor] 数字主体颜色
  /// [fadeAlpha] 本帧数字的不透明度
  /// [splitT] 两块碎片分离的进度，范围为 0 至 1
  void _paintDamageSplit({
    required Canvas canvas,
    required Rect bounds,
    required Offset glyphOrigin,
    required TextPainter glyphPainter,
    required TextPainter? edgePainter,
    required Color baseColor,
    required double fadeAlpha,
    required double splitT,
  }) {
    final seam = _buildDamageSeam(bounds);

    if (splitT <= 0.005) {
      _paintIntactGlyphWithMaskedCracks(
        canvas: canvas,
        bounds: bounds,
        glyphOrigin: glyphOrigin,
        glyphPainter: glyphPainter,
        crackPolylines: <List<Offset>>[seam],
        baseColor: baseColor,
        fadeAlpha: fadeAlpha,
        strokeWidth: 2.5,
      );
      return;
    }

    final leftPoly = _polygonShard(<Offset>[
      bounds.topLeft,
      ...seam,
      bounds.bottomLeft,
    ]).path;
    final rightPoly = _polygonShard(<Offset>[
      bounds.topRight,
      bounds.bottomRight,
      ...seam.reversed,
    ]).path;

    final pivot = bounds.center;
    final shift = bounds.height * 0.16 * splitT;
    final pad = shift * 1.45 + 24.0;
    final layerBounds = bounds.inflate(pad);
    _paintSmoothedShardGroup(
      canvas: canvas,
      layerBounds: layerBounds,
      breakAmount: splitT,
      paintPieces: () {
        _paintClippedGlyphPiece(
          canvas: canvas,
          clipPath: leftPoly,
          pivot: pivot,
          offset: Offset(-shift * 0.9, -shift * 0.22 + shift * 0.65 * splitT),
          angle: -0.09 * splitT,
          glyphOrigin: glyphOrigin,
          glyphPainter: glyphPainter,
          edgePainter: edgePainter,
          edgeOffset: const Offset(0.9, 0.6),
        );
        _paintClippedGlyphPiece(
          canvas: canvas,
          clipPath: rightPoly,
          pivot: pivot,
          offset: Offset(shift * 0.95, shift * 0.85),
          angle: 0.11 * splitT,
          glyphOrigin: glyphOrigin,
          glyphPainter: glyphPainter,
          edgePainter: edgePainter,
          edgeOffset: const Offset(-0.9, -0.6),
        );
      },
    );
  }

  /// 绘制崩坏时先出现的裂纹和随后下落的数字碎片
  ///
  /// [canvas] 目标画布
  /// [bounds] 完整数字的绘制边界
  /// [glyphOrigin] 完整数字的绘制起点
  /// [glyphPainter] 数字文字排版与绘制对象
  /// [edgePainter] 断口边缘的文字绘制对象，可为空
  /// [baseColor] 数字主体颜色
  /// [fadeAlpha] 本帧数字的不透明度
  /// [t] 碎片分离的进度，范围为 0 至 1
  void _paintCollapseShatter({
    required Canvas canvas,
    required Rect bounds,
    required Offset glyphOrigin,
    required TextPainter glyphPainter,
    required TextPainter? edgePainter,
    required Color baseColor,
    required double fadeAlpha,
    required double t,
  }) {
    final grid = _buildCollapseGrid(bounds);

    if (t <= 0.005) {
      // 碎片分离前保留完整数字，裂纹只出现在字形内
      _paintIntactGlyphWithMaskedCracks(
        canvas: canvas,
        bounds: bounds,
        glyphOrigin: glyphOrigin,
        glyphPainter: glyphPainter,
        crackPolylines: _buildCollapseCrackEdges(grid),
        baseColor: baseColor,
        fadeAlpha: fadeAlpha,
        strokeWidth: 2.3,
      );
      return;
    }

    final shards = _buildCollapseShards(grid);
    final center = bounds.center;
    final gravity = math.max(260.0, bounds.height * 3.4);
    final padX = 135.0 * t + 36.0;
    final padUp = 86.0 * t + 32.0;
    final padDown = 0.5 * gravity * t * t + 64.0 * t + 40.0;
    final layerBounds = Rect.fromLTRB(
      bounds.left - padX,
      bounds.top - padUp,
      bounds.right + padX,
      bounds.bottom + padDown,
    );

    _paintSmoothedShardGroup(
      canvas: canvas,
      layerBounds: layerBounds,
      breakAmount: t,
      paintPieces: () {
        for (var i = 0; i < shards.length; i++) {
          final shard = shards[i];
          final r1 = _hash(seed * 53 + i * 19 + 3);
          final r2 = _hash(seed * 71 + i * 29 + 7);
          final r3 = _hash(seed * 89 + i * 13 + 11);
          final dir = shard.centroid - center;
          final normX = bounds.width > 0 ? dir.dx / (bounds.width * 0.5) : 0.0;
          final normY = bounds.height > 0
              ? dir.dy / (bounds.height * 0.5)
              : 0.0;

          final vx = normX * (58.0 + r1 * 54.0) + (r2 - 0.5) * 32.0;
          final vy = normY * 32.0 - 26.0 - r2 * 28.0;
          final dx = vx * t;
          final dy = vy * t + 0.5 * gravity * t * t;
          final rot = (normX >= 0 ? 1 : -1) * (0.65 + r3 * 1.45) * t;

          _paintClippedGlyphPiece(
            canvas: canvas,
            clipPath: shard.path,
            pivot: shard.centroid,
            offset: Offset(dx, dy),
            angle: rot,
            glyphOrigin: glyphOrigin,
            glyphPainter: glyphPainter,
            edgePainter: edgePainter,
            edgeOffset: Offset(normX >= 0 ? -1.0 : 1.0, 0.8),
          );
        }
      },
    );
  }

  /// 按设备像素密度对整组运动中的碎片应用模糊，减轻旋转与裁剪产生的锯齿
  ///
  /// [canvas] 目标画布
  /// [layerBounds] 覆盖本帧全部碎片位移范围的离屏矩形
  /// [breakAmount] 当前分离进度，用于在起裂初帧平滑过渡滤镜强度
  /// [paintPieces] 绘制全部碎片切片的回调
  void _paintSmoothedShardGroup({
    required Canvas canvas,
    required Rect layerBounds,
    required double breakAmount,
    required VoidCallback paintPieces,
  }) {
    final rawDpr =
        ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 2.0;
    final dpr = rawDpr.clamp(1.0, 4.0).toDouble();
    // 将物理像素换算为逻辑像素，使不同像素密度下的模糊幅度接近
    final baseSigma = (1.35 / dpr).clamp(0.35, 0.85).toDouble();
    final ramp = ((breakAmount - 0.005) / 0.075).clamp(0.0, 1.0).toDouble();
    final sigma = baseSigma * ramp;
    if (sigma <= 0.05) {
      paintPieces();
      return;
    }
    final blurFilter = ui.ImageFilter.blur(
      sigmaX: sigma,
      sigmaY: sigma,
      tileMode: ui.TileMode.decal,
    );
    canvas.saveLayer(layerBounds, Paint()..imageFilter = blurFilter);
    try {
      paintPieces();
    } finally {
      canvas.restore();
    }
  }

  /// 为彩色断口添加模糊边缘，减轻碎片旋转产生的锯齿
  ///
  /// [base] 与主体数字一致的基础排版样式
  /// [color] 断口边缘着色
  TextStyle _buildSoftEdgeStyle({
    required TextStyle base,
    required Color color,
  }) {
    return TextStyle(
      inherit: base.inherit,
      fontSize: base.fontSize,
      fontWeight: base.fontWeight,
      fontStyle: base.fontStyle,
      letterSpacing: base.letterSpacing,
      wordSpacing: base.wordSpacing,
      textBaseline: base.textBaseline,
      height: base.height,
      leadingDistribution: base.leadingDistribution,
      locale: base.locale,
      fontFamily: base.fontFamily,
      fontFamilyFallback: base.fontFamilyFallback,
      fontFeatures: base.fontFeatures,
      fontVariations: base.fontVariations,
      foreground: Paint()
        ..isAntiAlias = true
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.3),
    );
  }

  /// 绘制尚未分离的等级数字，仅在字形内叠加裂纹
  ///
  /// [canvas] 目标画布
  /// [bounds] 完整数字的绘制边界
  /// [glyphOrigin] 完整数字的绘制起点
  /// [glyphPainter] 数字文字排版与绘制对象
  /// [crackPolylines] 裂纹路径的折线点序列
  /// [baseColor] 数字主体颜色
  /// [fadeAlpha] 本帧数字的不透明度
  /// [strokeWidth] 裂纹描边宽度
  void _paintIntactGlyphWithMaskedCracks({
    required Canvas canvas,
    required Rect bounds,
    required Offset glyphOrigin,
    required TextPainter glyphPainter,
    required List<List<Offset>> crackPolylines,
    required Color baseColor,
    required double fadeAlpha,
    required double strokeWidth,
  }) {
    if (crackProgress <= 0.01) {
      glyphPainter.paint(canvas, glyphOrigin);
      return;
    }

    final grow = Curves.easeOutCubic.transform(crackProgress.clamp(0.0, 1.0));
    final alpha = fadeAlpha.clamp(0.0, 1.0);
    // 在独立图层用 srcATop 将裂纹和光晕限制在字形内
    canvas.saveLayer(bounds, Paint());
    glyphPainter.paint(canvas, glyphOrigin);
    canvas.saveLayer(bounds, Paint()..blendMode = BlendMode.srcATop);
    for (final points in crackPolylines) {
      _paintPolylineCrack(
        canvas: canvas,
        points: points,
        progress: grow,
        alpha: alpha,
        strokeWidth: strokeWidth,
        baseColor: baseColor,
      );
    }
    canvas.restore();
    canvas.restore();
  }

  /// 裁出指定的字形碎片，再围绕支点移动与旋转
  ///
  /// [canvas] 目标画布
  /// [clipPath] 从完整字形裁出单块碎片的路径
  /// [pivot] 碎片旋转的支点
  /// [offset] 碎片的平移量
  /// [angle] 碎片的旋转弧度
  /// [glyphOrigin] 完整数字的绘制起点
  /// [glyphPainter] 数字文字排版与绘制对象
  /// [edgePainter] 断口边缘的文字绘制对象，可为空
  /// [edgeOffset] 断口颜色相对碎片的偏移
  void _paintClippedGlyphPiece({
    required Canvas canvas,
    required Path clipPath,
    required Offset pivot,
    required Offset offset,
    required double angle,
    required Offset glyphOrigin,
    required TextPainter glyphPainter,
    required TextPainter? edgePainter,
    required Offset edgeOffset,
  }) {
    canvas.save();
    canvas.translate(pivot.dx + offset.dx, pivot.dy + offset.dy);
    canvas.rotate(angle);
    canvas.translate(-pivot.dx, -pivot.dy);
    canvas.clipPath(clipPath);
    if (edgePainter != null) {
      edgePainter.paint(canvas, glyphOrigin + edgeOffset);
    }
    glyphPainter.paint(canvas, glyphOrigin);
    canvas.restore();
  }

  /// 按蔓延进度绘制带光晕的折线裂纹
  ///
  /// [canvas] 目标画布
  /// [points] 裂纹依次经过的顶点
  /// [progress] 已绘制的路径长度占比
  /// [alpha] 裂纹的不透明度
  /// [strokeWidth] 裂纹描边宽度
  /// [baseColor] 裂纹颜色
  void _paintPolylineCrack({
    required Canvas canvas,
    required List<Offset> points,
    required double progress,
    required double alpha,
    required double strokeWidth,
    required Color baseColor,
  }) {
    if (points.length < 2 || progress <= 0.01 || alpha <= 0.01) {
      return;
    }
    final path = _partialPolylinePath(points, progress);
    final isBrightGlyph = baseColor.computeLuminance() > 0.45;
    final coreColor = isBrightGlyph
        ? Color.lerp(crackColor, const Color(0xFF18080A), 0.34)!
        : Color.lerp(crackColor, const Color(0xFFFFF7ED), 0.48)!;
    final glowPaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeWidth * 2.2
      ..color = crackColor.withValues(alpha: alpha * 0.65)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.6);
    final corePaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeWidth
      ..color = coreColor.withValues(alpha: alpha * 0.96)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.55);
    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, corePaint);
  }

  /// 在字形、裂纹进度或碎片样式变化时重绘
  ///
  /// [oldDelegate] 上一帧的绘制器
  @override
  bool shouldRepaint(covariant TempleRefineDigitShatterPainter oldDelegate) {
    return oldDelegate.text != text ||
        oldDelegate.style != style ||
        oldDelegate.textScaler != textScaler ||
        oldDelegate.textDirection != textDirection ||
        oldDelegate.crackProgress != crackProgress ||
        oldDelegate.breakProgress != breakProgress ||
        oldDelegate.isCollapse != isCollapse ||
        oldDelegate.crackColor != crackColor ||
        oldDelegate.shatterTintColor != shatterTintColor ||
        oldDelegate.seed != seed;
  }
}

/// 从固定种子生成 0 至 1 的伪随机数
///
/// [value] 用于区分顶点或碎片的整数种子
double _hash(int value) {
  var x = value ^ 0x5DEECE66D;
  x = ((x >> 16) ^ x) * 0x45d9f3b;
  x = ((x >> 16) ^ x) * 0x45d9f3b;
  x = (x >> 16) ^ x;
  return (x & 0x7FFFFFFF) / 0x7FFFFFFF;
}
