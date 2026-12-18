import 'package:flutter/material.dart';

/// 角色页面带圆角选中底色的标签栏
class CharacterPillTabBar extends StatelessWidget {
  /// 创建由上层 TabController 管理的标签栏
  ///
  /// [key] Flutter 组件标识
  /// [tabs] 与控制器一一对应的标签
  /// [onTap] 点击标签时收到对应的索引
  /// [labelPadding] 单个标签的内边距，省略时沿用 TabBar 默认值
  const CharacterPillTabBar({
    super.key,
    required this.tabs,
    this.onTap,
    this.labelPadding,
  });

  /// 与控制器一一对应的标签
  final List<Widget> tabs;

  /// 点击标签时收到对应的索引，可为空
  final ValueChanged<int>? onTap;

  /// 单个标签的内边距，可为空
  final EdgeInsetsGeometry? labelPadding;

  /// 构建包含圆角背景与选中标签的切换栏
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(999);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(
          alpha: isDark ? 0.36 : 0.58,
        ),
        borderRadius: radius,
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: TabBar(
          tabs: tabs,
          onTap: onTap,
          labelPadding: labelPadding,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          splashBorderRadius: radius,
          indicator: BoxDecoration(
            color: isDark ? colorScheme.surfaceContainerHigh : Colors.white,
            borderRadius: radius,
          ),
          labelColor: colorScheme.onSurface,
          unselectedLabelColor: colorScheme.onSurfaceVariant,
          labelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }
}
