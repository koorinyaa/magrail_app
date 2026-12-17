import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/widgets/app_bottom_sheet_drag_handle.dart';

/// 应用底部抽屉标题
class AppBottomSheetHeader extends StatelessWidget {
  /// 创建带标准图标的底部抽屉标题
  ///
  /// [key] Flutter 组件标识
  /// [icon] 标题图标
  /// [title] 主标题
  /// [subtitle] 副标题
  /// [iconColor] 图标强调色
  const AppBottomSheetHeader({
    super.key,
    required IconData icon,
    required this.title,
    required this.subtitle,
    this.iconColor,
  }) : _icon = icon,
       _leading = null;

  /// 创建带自定义左侧图标的底部抽屉标题
  ///
  /// [key] Flutter 组件标识
  /// [leading] 自定义左侧图标
  /// [title] 主标题
  /// [subtitle] 副标题
  const AppBottomSheetHeader.customLeading({
    super.key,
    required Widget leading,
    required this.title,
    required this.subtitle,
  }) : _icon = null,
       _leading = leading,
       iconColor = null;

  final IconData? _icon;
  final Widget? _leading;

  /// 主标题
  final String title;

  /// 副标题
  final String subtitle;

  /// 图标强调色
  final Color? iconColor;

  /// 构建应用底部抽屉标题
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final resolvedIconColor = iconColor ?? colorScheme.primary;
    final leading = _leading;

    return Row(
      children: [
        SizedBox.square(
          dimension: 44,
          child:
              leading ??
              DecoratedBox(
                decoration: BoxDecoration(
                  color: resolvedIconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(_icon, size: 24, color: resolvedIconColor),
              ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  height: 1.12,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 带居中标题、可选拖拽手柄和右侧关闭按钮的抽屉标题栏
class AppCenteredBottomSheetHeader extends StatelessWidget {
  /// 创建居中的底部抽屉标题栏
  ///
  /// [key] Flutter 组件标识
  /// [title] 居中主标题
  /// [subtitle] 主标题下方的辅助说明，可为空
  /// [leading] 左侧操作按钮，可为空
  /// [onClose] 关闭按钮点击回调
  /// [closeButtonBackground] 关闭按钮背景色
  /// [dividerColor] 标题栏底部分隔线颜色
  /// [showDragHandle] 是否显示顶部拖拽手柄
  /// [titleTopPadding] 标题行距拖拽手柄或抽屉顶部的间距
  const AppCenteredBottomSheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    required this.onClose,
    required this.closeButtonBackground,
    required this.dividerColor,
    this.showDragHandle = true,
    this.titleTopPadding = 10,
  });

  /// 居中主标题
  final String title;

  /// 主标题下方的辅助说明，可为空
  final String? subtitle;

  /// 左侧操作按钮，可为空
  final Widget? leading;

  /// 关闭按钮点击回调
  final VoidCallback onClose;

  /// 关闭按钮背景色
  final Color closeButtonBackground;

  /// 标题栏底部分隔线颜色
  final Color dividerColor;

  /// 是否显示顶部拖拽手柄
  final bool showDragHandle;

  /// 标题行距拖拽手柄或抽屉顶部的间距
  final double titleTopPadding;

  /// 构建标题栏，左右操作区等宽以保持标题居中
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showDragHandle)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: AppBottomSheetDragHandle(),
          ),
        Padding(
          padding: AppSafeAreaInsets.fromLTRB(
            context,
            left: 16,
            top: titleTopPadding,
            right: 16,
            bottom: 12,
          ),
          child: Row(
            children: [
              SizedBox(
                width: kMinInteractiveDimension,
                child: Center(child: leading),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle case final text?)
                        Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: kMinInteractiveDimension,
                child: Center(
                  child: IconButton.filled(
                    onPressed: onClose,
                    icon: const Icon(LucideIcons.x, size: 20),
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(44),
                      padding: EdgeInsets.zero,
                      shape: const CircleBorder(),
                      backgroundColor: closeButtonBackground,
                      foregroundColor: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, thickness: 1, color: dividerColor),
      ],
    );
  }
}
