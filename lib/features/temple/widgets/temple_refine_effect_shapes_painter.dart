part of 'temple_refine_settlement_animation.dart';

/// 将光带对齐像素行并柔化边缘，减轻细线移动时的闪烁
///
/// [canvas] 目标画布
/// [cx] 光带中心横坐标
/// [y] 光带中心纵坐标
/// [halfW] 光带宽度的一半
/// [h] 光带高度
/// [color] 光带中心颜色
void _paintGlowLine(
  Canvas canvas,
  double cx,
  double y,
  double halfW,
  double h,
  Color color,
) {
  final alignedY = y.roundToDouble();
  final rect = Rect.fromLTWH(cx - halfW, alignedY - h * 0.5, halfW * 2, h);
  final shader = LinearGradient(
    colors: <Color>[
      color.withValues(alpha: 0.0),
      color,
      color.withValues(alpha: 0.0),
    ],
  ).createShader(rect);
  canvas.drawRect(
    rect.inflate(1.2),
    Paint()
      ..isAntiAlias = true
      ..shader = shader
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
  );
  canvas.drawRect(
    rect,
    Paint()
      ..isAntiAlias = true
      ..shader = shader,
  );
}

/// 绘制带模糊外缘的圆环
///
/// [canvas] 目标画布
/// [c] 圆环中心
/// [r] 圆环半径
/// [w] 描边宽度
/// [color] 描边颜色
void _paintRing(Canvas canvas, Offset c, double r, double w, Color color) {
  final safeW = math.max(1.6, w);
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = safeW * 2.2
      ..color = color.withValues(alpha: color.a * 0.34)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0),
  );
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = safeW
      ..color = color,
  );
}

/// 绘制带模糊边缘的梭形光束
///
/// [canvas] 目标画布
/// [c] 光束中心
/// [halfLen] 光束长度的一半
/// [halfThick] 控制光束粗细的半高
/// [angle] 绕中心旋转的弧度
/// [color] 光束颜色
/// [blurSigma] 边缘模糊的标准差
void _paintBeam(
  Canvas canvas,
  Offset c,
  double halfLen,
  double halfThick,
  double angle,
  Color color, {
  double blurSigma = 0.9,
}) {
  if (halfLen <= 1.0 || halfThick <= 0.4) return;
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(angle);
  final path = Path()
    ..moveTo(-halfLen, 0)
    ..quadraticBezierTo(0, -halfThick, halfLen, 0)
    ..quadraticBezierTo(0, halfThick, -halfLen, 0)
    ..close();
  canvas.drawPath(
    path,
    Paint()
      ..isAntiAlias = true
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurSigma),
  );
  canvas.restore();
}

/// 绘制旋转的菱形碎屑并柔化边缘
///
/// [canvas] 目标画布
/// [c] 碎屑中心
/// [r] 控制碎屑大小的半径
/// [angle] 绕中心旋转的弧度
/// [color] 碎屑颜色
void _paintDiamond(
  Canvas canvas,
  Offset c,
  double r,
  double angle,
  Color color,
) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(angle);
  final path = Path()
    ..moveTo(0, -r * 1.25)
    ..lineTo(r * 0.78, 0)
    ..lineTo(0, r * 1.25)
    ..lineTo(-r * 0.78, 0)
    ..close();
  canvas.drawPath(
    path,
    Paint()
      ..isAntiAlias = true
      ..color = color
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.7),
  );
  canvas.restore();
}

/// 绘制带模糊边缘的光点
///
/// [canvas] 目标画布
/// [c] 光点中心
/// [r] 光点半径
/// [color] 光点颜色
void _paintSoftDot(Canvas canvas, Offset c, double r, Color color) {
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..isAntiAlias = true
      ..color = color
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.8),
  );
}
