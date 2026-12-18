part of 'app_confirm_dialog.dart';

/// 应用确认面板操作按钮区
class _AppConfirmDialogActionButtons extends StatefulWidget {
  /// 创建应用确认面板操作按钮区
  ///
  /// [cancelText] 取消按钮文案
  /// [confirmText] 确认按钮文案
  /// [confirmChild] 确认按钮自定义内容，可为空
  /// [confirmEnabled] 是否可点击确认按钮
  /// [showCancelButton] 是否显示取消按钮
  /// [showConfirmButton] 是否显示确认按钮
  /// [confirmColor] 确认按钮背景色
  /// [middleButtonText] 确认按钮和取消按钮之间的按钮文案
  /// [onConfirm] 确认前执行的异步回调
  /// [onMiddleButtonPressed] 中间按钮点击前执行的异步回调
  const _AppConfirmDialogActionButtons({
    required this.cancelText,
    required this.confirmText,
    required this.confirmChild,
    required this.confirmEnabled,
    required this.showCancelButton,
    required this.showConfirmButton,
    required this.confirmColor,
    required this.middleButtonText,
    required this.onConfirm,
    required this.onMiddleButtonPressed,
  });

  /// 取消按钮文案
  final String cancelText;

  /// 确认按钮文案
  final String confirmText;

  /// 确认按钮自定义内容
  final Widget? confirmChild;

  /// 是否允许触发确认操作
  final bool confirmEnabled;

  /// 是否显示取消按钮
  final bool showCancelButton;

  /// 是否显示确认按钮
  final bool showConfirmButton;

  /// 确认按钮背景色
  final Color? confirmColor;

  /// 确认按钮和取消按钮之间的按钮文案
  final String? middleButtonText;

  /// 确认前执行的异步回调
  final Future<bool> Function()? onConfirm;

  /// 中间按钮点击前执行的异步回调
  final Future<bool> Function()? onMiddleButtonPressed;

  /// 创建应用确认面板操作按钮区状态
  @override
  State<_AppConfirmDialogActionButtons> createState() =>
      _AppConfirmDialogActionButtonsState();
}

/// 应用确认面板操作按钮区状态
class _AppConfirmDialogActionButtonsState
    extends State<_AppConfirmDialogActionButtons> {
  var _isConfirming = false;

  /// 构建应用确认面板操作按钮区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final resolvedConfirmColor = widget.confirmColor ?? colorScheme.primary;
    final confirmForegroundColor = widget.confirmColor == null
        ? colorScheme.onPrimary
        : _resolveForegroundColor(resolvedConfirmColor);
    final cancelBackgroundColor = colorScheme.onSurface.withValues(
      alpha: isDark ? 0.12 : 0.07,
    );
    final cancelButtonStyle = TextButton.styleFrom(
      foregroundColor: colorScheme.onSurface,
      backgroundColor: cancelBackgroundColor,
      minimumSize: const Size.fromHeight(40),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      textStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        height: 1,
      ),
    );
    final middleButtonText = widget.middleButtonText?.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showConfirmButton)
          FilledButton(
            style: FilledButton.styleFrom(
              foregroundColor: confirmForegroundColor,
              backgroundColor: resolvedConfirmColor,
              minimumSize: const Size.fromHeight(40),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
            onPressed: _isConfirming || !widget.confirmEnabled
                ? null
                : () => _handleConfirm(context),
            child: widget.confirmChild ?? Text(widget.confirmText),
          ),
        if (middleButtonText != null && middleButtonText.isNotEmpty) ...[
          const SizedBox(height: 6),
          TextButton(
            style: cancelButtonStyle,
            onPressed: _isConfirming
                ? null
                : () => _handleMiddleButtonPressed(context),
            child: Text(middleButtonText),
          ),
        ],
        if (widget.showCancelButton) ...[
          if (widget.showConfirmButton ||
              (middleButtonText != null && middleButtonText.isNotEmpty))
            const SizedBox(height: 6),
          TextButton(
            style: cancelButtonStyle,
            onPressed: _isConfirming
                ? null
                : () => Navigator.of(context).pop(false),
            child: Text(widget.cancelText),
          ),
        ],
      ],
    );
  }

  /// 处理确认按钮点击
  ///
  /// [context] 当前组件树上下文
  Future<void> _handleConfirm(BuildContext context) async {
    final onConfirm = widget.onConfirm;
    if (onConfirm == null) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _isConfirming = true;
    });
    final shouldClose = await onConfirm();
    if (!mounted) {
      return;
    }

    setState(() {
      _isConfirming = false;
    });
    if (shouldClose && context.mounted) {
      Navigator.of(context).pop(true);
    }
  }

  /// 处理中间按钮点击
  ///
  /// [context] 当前组件树上下文
  Future<void> _handleMiddleButtonPressed(BuildContext context) async {
    final onMiddleButtonPressed = widget.onMiddleButtonPressed;
    if (onMiddleButtonPressed == null) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _isConfirming = true;
    });
    final shouldClose = await onMiddleButtonPressed();
    if (!mounted) {
      return;
    }

    setState(() {
      _isConfirming = false;
    });
    if (shouldClose && context.mounted) {
      Navigator.of(context).pop(true);
    }
  }

  /// 解析按钮前景色
  ///
  /// [backgroundColor] 按钮背景色
  Color _resolveForegroundColor(Color backgroundColor) {
    return ThemeData.estimateBrightnessForColor(backgroundColor) ==
            Brightness.dark
        ? Colors.white
        : Colors.black;
  }
}
