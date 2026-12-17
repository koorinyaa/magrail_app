import 'package:flutter/material.dart';

/// 使用调用方传入的颜色显示单行状态标签
class AppStatusChip extends StatelessWidget {
  /// 创建状态胶囊
  ///
  /// [key] Flutter 组件标识
  /// [label] 标签文案
  /// [foreground] 文字和图标颜色
  /// [background] 胶囊背景色
  /// [icon] 左侧图标，可为空
  /// [minHeight] 与相邻元素对齐时使用的最小高度
  /// [borderRadius] 胶囊圆角
  const AppStatusChip({
    super.key,
    required this.label,
    required this.foreground,
    required this.background,
    this.icon,
    this.minHeight = 0,
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
  });

  /// 标签文案
  final String label;

  /// 文字和图标颜色
  final Color foreground;

  /// 胶囊背景色
  final Color background;

  /// 左侧图标，可为空
  final IconData? icon;

  /// 与相邻元素对齐时使用的最小高度
  final double minHeight;

  /// 胶囊圆角
  final BorderRadius borderRadius;

  /// 构建状态胶囊，宽度不足时省略标签末尾
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: background, borderRadius: borderRadius),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon case final iconData?) ...[
                Icon(iconData, size: 11, color: foreground),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
