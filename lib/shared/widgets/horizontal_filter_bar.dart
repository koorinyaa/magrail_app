import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';

/// 支持横向滚动的顶部筛选栏
class HorizontalFilterBar extends StatelessWidget
    implements PreferredSizeWidget {
  /// 筛选栏高度
  static const double toolbarHeight = 44;

  /// 创建顶部筛选栏
  ///
  /// [key] Flutter 组件标识
  /// [children] 按显示顺序排列的筛选项
  const HorizontalFilterBar({super.key, required this.children});

  /// 按显示顺序排列的筛选项
  final List<Widget> children;

  /// 顶部栏预留的大小
  @override
  Size get preferredSize => const Size.fromHeight(toolbarHeight);

  /// 绘制筛选栏分割线和可滚动的按钮行
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: preferredSize.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.32),
            ),
          ),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: AppSafeAreaInsets.fromLTRB(
              context,
              left: 12,
              top: 6,
              right: 12,
              bottom: 8,
            ),
            child: Row(spacing: 6, children: children),
          ),
        ),
      ),
    );
  }
}

/// 顶部筛选栏中的单个选项
class HorizontalFilterChip extends StatelessWidget {
  /// 创建筛选选项
  ///
  /// [key] Flutter 组件标识
  /// [label] 选项文案
  /// [isSelected] 是否选中
  /// [onPressed] 点击回调，可为空
  /// [trailingIcon] 文字右侧的图标，可为空
  const HorizontalFilterChip({
    super.key,
    required this.label,
    required this.isSelected,
    this.onPressed,
    this.trailingIcon,
  });

  /// 选项文案
  final String label;

  /// 是否选中
  final bool isSelected;

  /// 点击回调，可为空
  final VoidCallback? onPressed;

  /// 文字右侧的图标，可为空
  final IconData? trailingIcon;

  /// 绘制选项并突出选中状态
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final backgroundColor = isSelected
        ? colorScheme.primary.withValues(alpha: 0.1)
        : Colors.transparent;
    final foregroundColor = isSelected
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant;
    final borderRadius = BorderRadius.circular(8);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: borderRadius,
        child: Ink(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: borderRadius,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: foregroundColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (trailingIcon case final icon?) ...[
                const SizedBox(width: 4),
                Icon(icon, size: 13, color: foregroundColor),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
