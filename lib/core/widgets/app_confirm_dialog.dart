import 'package:flutter/material.dart';

part 'app_confirm_dialog_actions.dart';

/// 显示应用通用确认面板
///
/// [context] 当前组件树上下文
/// [title] 面板标题
/// [message] 面板说明，传入空文本时不显示
/// [content] 面板自定义内容
/// [contentPadding] 面板自定义内容内边距
/// [middleButtonText] 确认按钮和取消按钮之间的按钮文案
/// [cancelText] 取消按钮文案
/// [confirmText] 确认按钮文案
/// [showCancelButton] 是否显示取消按钮
/// [showConfirmButton] 是否显示确认按钮
/// [icon] 标题图标
/// [iconWidget] 标题自定义图标
/// [confirmColor] 确认按钮背景色
/// [onConfirm] 确认前执行的异步回调
/// [onMiddleButtonPressed] 中间按钮点击前执行的异步回调
Future<bool> showAppConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  Widget? content,
  EdgeInsetsGeometry? contentPadding,
  String? middleButtonText,
  String cancelText = '取消',
  String confirmText = '确认',
  bool showCancelButton = true,
  bool showConfirmButton = true,
  IconData? icon,
  Widget? iconWidget,
  Color? confirmColor,
  Future<bool> Function()? onConfirm,
  Future<bool> Function()? onMiddleButtonPressed,
}) async {
  final result = await showAppConfirmDialogRoute<bool>(
    context,
    builder: (_) => AppConfirmDialog(
      title: title,
      message: message,
      content: content,
      contentPadding: contentPadding,
      middleButtonText: middleButtonText,
      cancelText: cancelText,
      confirmText: confirmText,
      showCancelButton: showCancelButton,
      showConfirmButton: showConfirmButton,
      icon: icon,
      iconWidget: iconWidget,
      confirmColor: confirmColor,
      onConfirm: onConfirm,
      onMiddleButtonPressed: onMiddleButtonPressed,
    ),
  );
  return result ?? false;
}

/// 使用确认面板的遮罩、布局和转场显示自定义内容
///
/// [context] 用于打开路由和读取主题的组件树上下文
/// [builder] 构建确认面板内容并决定何时可以关闭
Future<T?> showAppConfirmDialogRoute<T extends Object?>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final isDark = Theme.of(context).colorScheme.brightness == Brightness.dark;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.62 : 0.48),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, _, _) {
      final viewInsets = MediaQuery.viewInsetsOf(context);
      return Material(
        type: MaterialType.transparency,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.only(bottom: viewInsets.bottom),
          child: SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Builder(builder: builder),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final fadeAnimation = animation.drive(
        CurveTween(curve: Curves.easeOutCubic),
      );
      final slideAnimation = animation.drive(
        Tween<Offset>(
          begin: const Offset(0, 0.16),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
      );
      final scaleAnimation = animation.drive(
        Tween<double>(
          begin: 0.98,
          end: 1,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
      );

      return FadeTransition(
        opacity: fadeAnimation,
        child: SlideTransition(
          position: slideAnimation,
          child: ScaleTransition(scale: scaleAnimation, child: child),
        ),
      );
    },
  );
}

/// 应用通用确认面板
class AppConfirmDialog extends StatelessWidget {
  /// 创建应用通用确认面板
  ///
  /// [key] Flutter 组件标识
  /// [title] 面板标题
  /// [message] 面板说明，传入空文本时不显示
  /// [content] 面板自定义内容
  /// [contentPadding] 面板自定义内容内边距
  /// [middleButtonText] 确认按钮和取消按钮之间的按钮文案
  /// [cancelText] 取消按钮文案
  /// [confirmText] 确认按钮文案
  /// [confirmChild] 确认按钮自定义内容，可为空
  /// [confirmEnabled] 是否可点击确认按钮
  /// [showCancelButton] 是否显示取消按钮
  /// [showConfirmButton] 是否显示确认按钮
  /// [icon] 标题图标
  /// [iconWidget] 标题自定义图标
  /// [confirmColor] 确认按钮背景色
  /// [onConfirm] 确认前执行的异步回调
  /// [onMiddleButtonPressed] 中间按钮点击前执行的异步回调
  const AppConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    this.content,
    this.contentPadding,
    this.middleButtonText,
    this.cancelText = '取消',
    this.confirmText = '确认',
    this.confirmChild,
    this.confirmEnabled = true,
    this.showCancelButton = true,
    this.showConfirmButton = true,
    this.icon,
    this.iconWidget,
    this.confirmColor,
    this.onConfirm,
    this.onMiddleButtonPressed,
  });

  /// 面板标题
  final String title;

  /// 面板说明，空文本不显示
  final String message;

  /// 面板自定义内容
  final Widget? content;

  /// 面板自定义内容内边距
  final EdgeInsetsGeometry? contentPadding;

  /// 确认按钮和取消按钮之间的按钮文案
  final String? middleButtonText;

  /// 取消按钮文案
  final String cancelText;

  /// 确认按钮文案
  final String confirmText;

  /// 提交或查询时替换确认按钮的文字
  final Widget? confirmChild;

  /// 是否允许触发确认操作
  final bool confirmEnabled;

  /// 是否显示取消按钮
  final bool showCancelButton;

  /// 是否显示确认按钮
  final bool showConfirmButton;

  /// 标题图标
  final IconData? icon;

  /// 标题自定义图标
  final Widget? iconWidget;

  /// 确认按钮背景色
  final Color? confirmColor;

  /// 确认前执行的异步回调
  final Future<bool> Function()? onConfirm;

  /// 中间按钮点击前执行的异步回调
  final Future<bool> Function()? onMiddleButtonPressed;

  /// 构建应用通用确认面板
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final hasMessage = message.trim().isNotEmpty;
    final hasHeader =
        title.trim().isNotEmpty || icon != null || iconWidget != null;
    final panelRadius = BorderRadius.circular(24);
    final backgroundColor = isDark
        ? colorScheme.surfaceContainerHigh
        : colorScheme.surfaceContainerLowest;
    final borderColor = colorScheme.outlineVariant.withValues(
      alpha: isDark ? 0.32 : 0.54,
    );
    const defaultContentPadding = EdgeInsets.fromLTRB(24, 24, 24, 24);
    final actionButtons = _AppConfirmDialogActionButtons(
      cancelText: cancelText,
      confirmText: confirmText,
      confirmChild: confirmChild,
      confirmEnabled: confirmEnabled,
      showCancelButton: showCancelButton,
      showConfirmButton: showConfirmButton,
      confirmColor: confirmColor,
      middleButtonText: middleButtonText,
      onConfirm: onConfirm,
      onMiddleButtonPressed: onMiddleButtonPressed,
    );
    final customContentPadding = contentPadding;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: panelRadius,
            border: Border.all(color: borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.18),
                blurRadius: 28,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: panelRadius,
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: customContentPadding == null
                  ? Padding(
                      padding: defaultContentPadding,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (hasHeader)
                            _AppConfirmDialogHeader(
                              title: title,
                              icon: icon,
                              iconWidget: iconWidget,
                            ),
                          if (hasMessage) ...[
                            if (hasHeader) const SizedBox(height: 14),
                            Text(
                              message,
                              style: TextStyle(
                                color: colorScheme.onSurfaceVariant,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                height: 1.45,
                              ),
                            ),
                          ],
                          if (content != null) ...[
                            if (hasHeader || hasMessage)
                              const SizedBox(height: 16),
                            content!,
                          ],
                          const SizedBox(height: 20),
                          actionButtons,
                        ],
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (hasHeader || hasMessage)
                          Padding(
                            padding: defaultContentPadding,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (hasHeader)
                                  _AppConfirmDialogHeader(
                                    title: title,
                                    icon: icon,
                                    iconWidget: iconWidget,
                                  ),
                                if (hasMessage) ...[
                                  if (hasHeader) const SizedBox(height: 14),
                                  Text(
                                    message,
                                    style: TextStyle(
                                      color: colorScheme.onSurfaceVariant,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        if (content != null)
                          Padding(
                            padding: customContentPadding,
                            child: content!,
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                          child: actionButtons,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 应用确认面板标题区
class _AppConfirmDialogHeader extends StatelessWidget {
  /// 创建应用确认面板标题区
  ///
  /// [title] 面板标题
  /// [icon] 标题图标
  /// [iconWidget] 标题自定义图标
  const _AppConfirmDialogHeader({
    required this.title,
    required this.icon,
    required this.iconWidget,
  });

  /// 面板标题
  final String title;

  /// 标题图标
  final IconData? icon;

  /// 标题自定义图标
  final Widget? iconWidget;

  /// 构建应用确认面板标题区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final icon = this.icon;
    final iconWidget = this.iconWidget;
    final hasTitle = title.trim().isNotEmpty;
    final hasIcon = iconWidget != null || icon != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (iconWidget != null)
          iconWidget
        else if (icon != null)
          DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Icon(icon, size: 20, color: colorScheme.onSurface),
            ),
          ),
        if (hasIcon && hasTitle) const SizedBox(height: 18),
        if (hasTitle)
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              height: 1.18,
            ),
          ),
      ],
    );
  }
}
