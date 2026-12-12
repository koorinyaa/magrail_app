import 'package:flutter/material.dart';
import 'package:magrail_app/core/theme/app_blur_style.dart';

/// 贴合屏幕底边的半透明模糊浮窗外壳
class AppBottomBlurSurface extends StatelessWidget {
  /// 创建带顶部圆角和底部安全区的模糊浮窗
  ///
  /// [key] Flutter 组件标识
  /// [child] 浮窗内容及其内边距
  const AppBottomBlurSurface({super.key, required this.child});

  /// 浮窗内容及其内边距
  final Widget child;

  /// 构建随主题变化的模糊表面
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    const borderRadius = BorderRadius.vertical(top: Radius.circular(22));

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: AppBlurStyle.filter,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppBlurStyle.surfaceColor(context),
            borderRadius: borderRadius,
            border: Border(
              top: BorderSide(
                color: colorScheme.outlineVariant.withValues(
                  alpha: isDark ? 0.24 : 0.42,
                ),
                width: 0.7,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.14),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: SafeArea(
            left: false,
            right: false,
            top: false,
            child: child,
          ),
        ),
      ),
    );
  }
}
