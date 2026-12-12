import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/widgets/app_bottom_sheet_drag_handle.dart';
import 'package:magrail_app/features/bot/controller/bot_config_controller.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

import 'bot_setting_fields.dart';
import 'bot_ui_tokens.dart';

export 'package:magrail_app/shared/widgets/app_bottom_sheet.dart';
export 'bot_primitives.dart';
export 'bot_setting_fields.dart';

/// 将候选修改交给父草稿，并返回是否已接受
typedef BotDraftChange<T> = bool Function(T value);

/// 将打开编辑器时的会话与权限校验传给其子抽屉
class BotDraftEditScope extends InheritedNotifier<BotConfigController> {
  /// 创建跟随配置状态更新的权限检查
  ///
  /// [editor] 当前配置控制器和编辑器绑定校验
  /// [child] 当前任务的编辑抽屉
  BotDraftEditScope._({required this.editor, required super.child})
    : super(notifier: editor.config);

  /// 当前配置控制器和编辑器绑定校验
  final ({BotConfigController config, bool Function() isCurrent}) editor;

  /// 当前编辑器允许接收草稿修改
  bool get editable => editor.isCurrent() && editor.config.canChangeDraft;

  /// 立即核对当前编辑权限，非编辑抽屉沿用原有交互
  ///
  /// [context] 发起修改的组件上下文
  static bool canEdit(BuildContext context) =>
      context.getInheritedWidgetOfExactType<BotDraftEditScope>()?.editable ??
      true;
}

/// 打开抽屉，并把当前编辑器的权限校验传入新路由
///
/// [context] 发起打开操作的组件上下文
/// [builder] 新抽屉的内容构建器
/// [barrierDismissible] 是否允许点击遮罩关闭
/// [swipeDismissible] 是否允许拖动关闭
/// [editor] 根任务编辑器的控制器和会话校验，子抽屉沿用来源编辑器
Future<T?> showBotDraftSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool swipeDismissible = true,
  ({BotConfigController config, bool Function() isCurrent})? editor,
}) {
  final inherited = context.getInheritedWidgetOfExactType<BotDraftEditScope>();
  final binding = editor ?? inherited?.editor;
  if (binding != null &&
      (!binding.isCurrent() || !binding.config.canChangeDraft)) {
    return Future<T?>.value();
  }
  return showAppBottomSheet<T>(
    context,
    barrierDismissible: barrierDismissible,
    swipeDismissible: swipeDismissible,
    builder: binding == null
        ? builder
        : (_) => BotDraftEditScope._(
            editor: binding,
            child: Builder(builder: builder),
          ),
  );
}

/// 带固定标题区、键盘避让与固定操作区的底部抽屉框架
class BotSheetScaffold extends StatelessWidget {
  /// 创建底部抽屉框架
  ///
  /// [key] Flutter 组件标识
  /// [title] 抽屉主标题
  /// [subtitle] 居中标题下方的辅助信息
  /// [showDragHandle] 是否显示顶部拖动条
  /// [body] 中部主体内容
  /// [footer] 底部固定操作区
  /// [onClose] 关闭按钮点击回调
  /// [onConfirm] 左侧确认按钮点击回调，空值表示隐藏按钮
  /// [confirmEnabled] 是否启用确认按钮
  const BotSheetScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.showDragHandle = true,
    required this.body,
    this.footer,
    required this.onClose,
    this.onConfirm,
    this.confirmEnabled = true,
  });

  /// 抽屉主标题
  final String title;

  /// 居中标题下方的辅助信息
  final String? subtitle;

  /// 是否显示顶部拖动条
  final bool showDragHandle;

  /// 中部主体内容
  final Widget body;

  /// 底部固定操作区
  final Widget? footer;

  /// 关闭按钮点击回调
  final VoidCallback onClose;

  /// 左侧确认按钮点击回调，空值表示隐藏按钮
  final VoidCallback? onConfirm;

  /// 是否启用确认按钮
  final bool confirmEnabled;

  /// 构建底部抽屉框架
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final editor = context
        .dependOnInheritedWidgetOfExactType<BotDraftEditScope>();
    final obsolete = editor?.editor.isCurrent() == false;
    final editable = editor?.editable ?? true;
    final topBorderColor = colorScheme.outlineVariant.withValues(
      alpha: palette.isDark ? 0.32 : 0.58,
    );
    final dividerColor = colorScheme.outlineVariant.withValues(
      alpha: palette.isDark ? 0.28 : 0.45,
    );

    final topBar = Column(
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
            top: 10,
            right: 16,
            bottom: 12,
          ),
          child: _buildHeader(context, editable: editable),
        ),
        Divider(height: 1, thickness: 1, color: dividerColor),
      ],
    );

    final bottomBar = footer == null
        ? null
        : ColoredBox(
            color: palette.sheetBackground,
            child: SafeArea(
              top: false,
              left: false,
              right: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Divider(height: 1, thickness: 1, color: dividerColor),
                  Padding(
                    padding: AppSafeAreaInsets.fromLTRB(
                      context,
                      left: 20,
                      top: 12,
                      right: 20,
                      bottom: 12,
                    ),
                    child: IgnorePointer(ignoring: !editable, child: footer!),
                  ),
                ],
              ),
            ),
          );

    // 底部操作栏通过 always + ignoreBottomInset 始终贴合可见底边并保留正文占位
    final content = SheetContentScaffold(
      backgroundColor: Colors.transparent,
      bottomBarVisibility: const BottomBarVisibility.always(
        ignoreBottomInset: true,
      ),
      topBar: topBar,
      body: SizedBox.expand(
        child: obsolete
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    '当前账户会话或权限已变化，请关闭后重新打开',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.warningForeground),
                  ),
                ),
              )
            : editor == null
            ? body
            : IgnorePointer(
                ignoring: !editable,
                child: ExcludeFocus(excluding: !editable, child: body),
              ),
      ),
      bottomBar: obsolete ? null : bottomBar,
    );
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.sheetBackground,
          border: Border(top: BorderSide(color: topBorderColor)),
        ),
        // 操作区出现或收起时保持表单的滚动和键盘焦点
        child: SafeArea(
          top: false,
          left: false,
          right: false,
          bottom: footer == null || obsolete,
          child: content,
        ),
      ),
    );
  }

  /// 构建居中标题，两侧保留相同宽度以对齐标题栏操作
  ///
  /// [context] 当前组件树上下文
  /// [editable] 当前编辑器是否允许应用修改
  Widget _buildHeader(BuildContext context, {required bool editable}) {
    final colorScheme = Theme.of(context).colorScheme;
    Widget? leading;
    if (onConfirm != null) {
      leading = IconButton.filled(
        onPressed: confirmEnabled && editable
            ? () {
                if (BotDraftEditScope.canEdit(context)) onConfirm?.call();
              }
            : null,
        icon: const Icon(LucideIcons.check, size: 20),
        style: IconButton.styleFrom(
          fixedSize: const Size.square(44),
          padding: EdgeInsets.zero,
          shape: const CircleBorder(),
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
        ),
      );
    }
    return Row(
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
          child: Center(child: _BotSheetCloseButton(onPressed: onClose)),
        ),
      ],
    );
  }
}

/// Bot 抽屉标题栏右侧的圆形关闭按钮
class _BotSheetCloseButton extends StatelessWidget {
  /// 创建抽屉关闭按钮
  ///
  /// [onPressed] 关闭按钮点击回调
  const _BotSheetCloseButton({required this.onPressed});

  /// 关闭按钮点击回调
  final VoidCallback onPressed;

  /// 构建抽屉关闭按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    return IconButton.filled(
      onPressed: onPressed,
      icon: const Icon(LucideIcons.x, size: 20),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        padding: EdgeInsets.zero,
        shape: const CircleBorder(),
        backgroundColor: palette.neutralChipBackground,
        foregroundColor: colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// 打开单选抽屉，选中后立即返回选项值
///
/// [context] 当前组件树上下文
/// [title] 选项抽屉标题
/// [options] 候选项列表
/// [selectedValue] 当前选中值
Future<T?> showBotOptionSheet<T>(
  BuildContext context, {
  required String title,
  required List<BotSelectOption<T>> options,
  required T? selectedValue,
}) {
  return showBotDraftSheet<T>(
    context,
    builder: (sheetContext) => BotSheetScaffold(
      title: title,
      onClose: () => Navigator.of(sheetContext).pop(),
      body: ListView(
        primary: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
          if (options.isNotEmpty)
            BotOptionGroup<T>(
              options: options,
              selectedValue: selectedValue,
              onSelected: (value) {
                if (BotDraftEditScope.canEdit(sheetContext)) {
                  Navigator.of(sheetContext).pop(value);
                }
              },
            ),
        ],
      ),
    ),
  );
}

/// 显示候选项和当前选中项的单选列表
class BotOptionGroup<T> extends StatelessWidget {
  /// 创建分组选项列表
  ///
  /// [key] Flutter 组件标识
  /// [options] 候选项列表
  /// [selectedValue] 当前选中值
  /// [onSelected] 选项点击回调，空值表示禁用交互
  const BotOptionGroup({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onSelected,
  });

  /// 候选项列表
  final List<BotSelectOption<T>> options;

  /// 当前选中值
  final T? selectedValue;

  /// 选项点击回调，空值表示禁用交互
  final ValueChanged<T>? onSelected;

  /// 构建分组选项及选中标记
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    final select = onSelected;
    return Material(
      color: palette.isDark
          ? colorScheme.surfaceContainer
          : palette.cardSurface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (index, option) in options.indexed) ...[
            if (index > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 14,
                endIndent: 14,
                color: palette.border,
              ),
            InkWell(
              onTap: select == null ? null : () => select(option.value),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            option.label,
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (option.subtitle case final subtitle?
                              when subtitle.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: TextStyle(
                                color: colorScheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (option.value == selectedValue) ...[
                      const SizedBox(width: 10),
                      Icon(
                        LucideIcons.check,
                        size: 16,
                        color: colorScheme.primary,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
