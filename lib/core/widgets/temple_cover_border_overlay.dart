import 'package:flutter/material.dart';

/// 圣殿封面边框和等级胶囊开始使用珠光渐变的精炼等级
const int templePlatinumRefineThreshold = 25;

/// 判断精炼等级是否为 +25 或以上
///
/// [refine] 当前圣殿精炼等级
bool isPlatinumTempleRefine(int refine) =>
    refine >= templePlatinumRefineThreshold;

/// 圣殿封面边框、等级胶囊和精炼等级文字共用的珠光渐变
const LinearGradient templePlatinumGradient = LinearGradient(
  begin: Alignment(-0.82, -0.57),
  end: Alignment(0.82, 0.57),
  colors: <Color>[
    Color(0xFF93A6CF),
    Color(0xFFC5F7FF),
    Color(0xFFFFFFFF),
    Color(0xFFC4B5FD),
    Color(0xFFFFD5EC),
    Color(0xFFFFF9DF),
    Color(0xFF91E6EF),
    Color(0xFFABB5EC),
  ],
  stops: <double>[0.0, 0.16, 0.27, 0.42, 0.56, 0.68, 0.84, 1.0],
);

/// 等级胶囊使用珠光渐变时的文字颜色
const Color templePlatinumLabelForeground = Color(0xFF232B48);

/// 根据圣殿等级选取普通胶囊的底色
///
/// [level] 圣殿等级
Color templeLevelThemeColor(int level) {
  return switch (level) {
    2 => const Color(0xFFEAB308),
    3 => const Color(0xFFA855F7),
    _ => const Color(0xFF9CA3AF),
  };
}

/// 显示精炼等级，未精炼时显示圣殿等级
/// 精炼等级达到 +25 或以上时使用珠光渐变
class TempleLevelBadge extends StatelessWidget {
  /// 创建圣殿共用等级胶囊
  ///
  /// [key] Flutter 组件标识
  /// [templeLevel] 圣殿等级
  /// [refine] 当前圣殿精炼等级
  /// [height] 胶囊高度
  /// [minWidth] 胶囊最小宽度
  /// [horizontalPadding] 胶囊左右内边距
  /// [fontSize] 胶囊字号
  const TempleLevelBadge({
    super.key,
    required this.templeLevel,
    required this.refine,
    this.height = 24,
    this.minWidth = 30,
    this.horizontalPadding = 10,
    this.fontSize = 11,
  });

  /// 圣殿等级
  final int templeLevel;

  /// 当前圣殿精炼等级
  final int refine;

  /// 胶囊高度
  final double height;

  /// 胶囊最小宽度
  final double minWidth;

  /// 胶囊左右内边距
  final double horizontalPadding;

  /// 胶囊字号
  final double fontSize;

  /// 构建圣殿共用等级胶囊
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final isPlatinum = isPlatinumTempleRefine(refine);
    final labelText = refine > 0 ? '+$refine' : '$templeLevel';

    return Container(
      height: height,
      constraints: BoxConstraints(minWidth: minWidth),
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isPlatinum
            ? null
            : templeLevelThemeColor(templeLevel).withValues(alpha: 0.78),
        gradient: isPlatinum ? templePlatinumGradient : null,
        borderRadius: BorderRadius.circular(999),
        boxShadow: isPlatinum
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x59172042),
                  blurRadius: 3,
                  offset: Offset(0, 1),
                ),
              ]
            : <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.07),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Text(
        labelText,
        style: TextStyle(
          color: isPlatinum ? templePlatinumLabelForeground : Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
    );
  }
}

/// 为圣殿封面绘制边框，精炼等级达到 +25 或以上时使用珠光渐变
class TempleCoverBorderOverlay extends StatelessWidget {
  /// 创建圣殿封面共用边框覆盖层
  ///
  /// [key] Flutter 组件标识
  /// [refine] 当前圣殿精炼等级
  /// [borderRadius] 封面圆角
  /// [platinumBorderWidth] 珠光描边宽度
  /// [standardBorderWidth] 普通边框描边宽度
  /// [showStandardBorder] 精炼等级低于 +25 时是否绘制普通浅色边框
  const TempleCoverBorderOverlay({
    super.key,
    required this.refine,
    required this.borderRadius,
    this.platinumBorderWidth = 2.6,
    this.standardBorderWidth = 0.75,
    this.showStandardBorder = true,
  });

  /// 当前圣殿精炼等级
  final int refine;

  /// 封面圆角
  final BorderRadius borderRadius;

  /// 珠光描边宽度
  final double platinumBorderWidth;

  /// 普通边框描边宽度
  final double standardBorderWidth;

  /// 精炼等级低于 +25 时是否绘制普通浅色边框
  final bool showStandardBorder;

  /// 构建圣殿封面共用边框覆盖层
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    if (!isPlatinumTempleRefine(refine)) {
      if (!showStandardBorder) {
        return const SizedBox.shrink();
      }
      return IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.40),
              width: standardBorderWidth,
            ),
          ),
        ),
      );
    }

    return IgnorePointer(
      child: CustomPaint(
        painter: _TemplePlatinumBorderPainter(
          borderRadius: borderRadius,
          strokeWidth: platinumBorderWidth,
        ),
      ),
    );
  }
}

/// 为圣殿封面绘制珠光边框
class _TemplePlatinumBorderPainter extends CustomPainter {
  /// 创建圣殿封面的珠光边框绘制器
  ///
  /// [borderRadius] 封面圆角
  /// [strokeWidth] 描边宽度
  const _TemplePlatinumBorderPainter({
    required this.borderRadius,
    required this.strokeWidth,
  });

  /// 封面圆角
  final BorderRadius borderRadius;

  /// 描边宽度
  final double strokeWidth;

  /// 绘制珠光描边与内侧高光细线
  ///
  /// [canvas] 绘制画布
  /// [size] 封面尺寸
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    final rect = Offset.zero & size;
    final outerRRect = borderRadius.toRRect(rect).deflate(strokeWidth / 2);
    final outerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = templePlatinumGradient.createShader(rect);
    canvas.drawRRect(outerRRect, outerPaint);

    final innerRRect = borderRadius.toRRect(rect).deflate(strokeWidth + 0.4);
    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75
      ..color = Colors.white.withValues(alpha: 0.65);
    canvas.drawRRect(innerRRect, innerPaint);
  }

  /// 在封面圆角或描边宽度变化时重绘边框
  ///
  /// [oldDelegate] 上一次绘制器实例
  @override
  bool shouldRepaint(_TemplePlatinumBorderPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
