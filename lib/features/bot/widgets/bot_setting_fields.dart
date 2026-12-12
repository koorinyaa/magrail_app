import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import 'bot_sheet_scaffold.dart';
import 'bot_ui_tokens.dart';

/// 设置项分组标题及子项容器
class BotSettingGroup extends StatelessWidget {
  /// 创建设置项分组
  ///
  /// [key] Flutter 组件标识
  /// [title] 分组标题
  /// [children] 分组内的设置行
  const BotSettingGroup({
    super.key,
    required this.title,
    required this.children,
  });

  /// 分组标题
  final String title;

  /// 分组内的设置行
  final List<Widget> children;

  /// 构建设置项分组
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            title,
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.cardSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i += 1) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 14,
                    endIndent: 14,
                    color: palette.border,
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 用于启用或停用 Bot 设置的开关行
class BotSettingSwitchRow extends StatelessWidget {
  /// 创建设置开关行
  ///
  /// [key] Flutter 组件标识
  /// [label] 主标题
  /// [description] 可选辅助说明
  /// [detail] 可选附加内容区
  /// [value] 当前开关状态
  /// [disabled] 是否禁用交互
  /// [onChanged] 开关变化回调
  const BotSettingSwitchRow({
    super.key,
    required this.label,
    this.description,
    this.detail,
    required this.value,
    this.disabled = false,
    required this.onChanged,
  });

  /// 主标题
  final String label;

  /// 可选辅助说明
  final String? description;

  /// 可选附加内容区
  final Widget? detail;

  /// 当前开关状态
  final bool value;

  /// 是否禁用交互
  final bool disabled;

  /// 开关变化回调
  final ValueChanged<bool> onChanged;

  /// 构建设置开关行
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (description != null && description!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        description!,
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Switch(
                value: value,
                onChanged: disabled ? null : onChanged,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                thumbColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return null;
                  }
                  return colorScheme.onSurfaceVariant.withValues(
                    alpha: isDark ? 0.92 : 0.78,
                  );
                }),
                trackColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return null;
                  }
                  return colorScheme.onSurfaceVariant.withValues(
                    alpha: isDark ? 0.24 : 0.16,
                  );
                }),
                trackOutlineColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return null;
                  }
                  return colorScheme.outlineVariant.withValues(
                    alpha: isDark ? 0.72 : 0.44,
                  );
                }),
              ),
            ],
          ),
          if (detail != null) ...[
            const SizedBox(height: 8),
            detail!,
          ],
        ],
      ),
    );
  }
}

/// 可选项条目数据
class BotSelectOption<T> {
  /// 创建可选项条目
  ///
  /// [value] 选项实际值
  /// [label] 展示文案
  /// [subtitle] 可选辅助说明
  const BotSelectOption({
    required this.value,
    required this.label,
    this.subtitle,
  });

  /// 选项实际值
  final T value;

  /// 展示文案
  final String label;

  /// 可选辅助说明
  final String? subtitle;
}

/// 显示当前选项，点击后打开抽屉选择设置值
class BotSettingSelectRow<T> extends StatelessWidget {
  /// 创建设置单选行
  ///
  /// [key] Flutter 组件标识
  /// [label] 主标题
  /// [description] 可选辅助说明
  /// [value] 当前选中值
  /// [placeholder] 未选中时的占位文案
  /// [options] 候选项列表
  /// [disabled] 是否禁用
  /// [onChanged] 选中值变化回调
  const BotSettingSelectRow({
    super.key,
    required this.label,
    this.description,
    required this.value,
    this.placeholder = '请选择',
    required this.options,
    this.disabled = false,
    required this.onChanged,
  });

  /// 主标题
  final String label;

  /// 可选辅助说明
  final String? description;

  /// 当前选中值
  final T? value;

  /// 未选中时的占位文案
  final String placeholder;

  /// 候选项列表
  final List<BotSelectOption<T>> options;

  /// 是否禁用
  final bool disabled;

  /// 选中值变化回调
  final ValueChanged<T> onChanged;

  /// 构建设置单选行
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selected = options.cast<BotSelectOption<T>?>().firstWhere(
      (item) => item?.value == value,
      orElse: () => null,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: disabled
            ? null
            : () async {
                final picked = await showBotOptionSheet<T>(
                  context,
                  title: label,
                  options: options,
                  selectedValue: value,
                );
                if (picked != null &&
                    context.mounted &&
                    BotDraftEditScope.canEdit(context)) {
                  onChanged(picked);
                }
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (description != null && description!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        description!,
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 168),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        selected?.label ?? placeholder,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 带浮动标签的 Bot 数字与文本输入框
class BotTextField extends StatelessWidget {
  /// 创建 Bot 输入框
  ///
  /// [key] Flutter 组件标识
  /// [controller] 文本控制器
  /// [label] 输入框的浮动标签
  /// [hintText] 占位提示
  /// [prefixText] 可选前缀文本
  /// [prefixIcon] 可选前缀图标
  /// [suffix] 可选后缀组件
  /// [enabled] 是否可编辑
  /// [keyboardType] 键盘类型
  /// [inputFormatters] 输入限制器
  /// [maxLength] 最大字符长度
  /// [onChanged] 文本变化回调
  const BotTextField({
    super.key,
    required this.controller,
    this.label,
    this.hintText,
    this.prefixText,
    this.prefixIcon,
    this.suffix,
    this.enabled = true,
    this.keyboardType,
    this.inputFormatters,
    this.maxLength,
    this.onChanged,
  });

  /// 文本控制器
  final TextEditingController controller;

  /// 输入框的浮动标签
  final String? label;

  /// 占位提示
  final String? hintText;

  /// 可选前缀文本
  final String? prefixText;

  /// 可选前缀图标
  final IconData? prefixIcon;

  /// 可选后缀组件
  final Widget? suffix;

  /// 是否可编辑
  final bool enabled;

  /// 键盘类型
  final TextInputType? keyboardType;

  /// 输入限制器
  final List<TextInputFormatter>? inputFormatters;

  /// 最大字符长度
  final int? maxLength;

  /// 文本变化回调
  final ValueChanged<String>? onChanged;

  /// 构建带浮动标签的输入框
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final fillColor = isDark
        ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.38)
        : colorScheme.surfaceContainerLowest;
    final borderColor = colorScheme.outlineVariant.withValues(
      alpha: isDark ? 0.24 : 0.52,
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: borderColor),
    );
    final fieldLabel = label == '' ? null : label;
    final editor = context
        .dependOnInheritedWidgetOfExactType<BotDraftEditScope>();

    return TextField(
      controller: controller,
      enabled: enabled && (editor?.editable ?? true),
      keyboardType: keyboardType,
      inputFormatters: editor == null
          ? inputFormatters
          : [
              ...?inputFormatters,
              // 权限变化与重建之间，拒绝输入法仍发送的编辑事件
              TextInputFormatter.withFunction(
                (oldValue, newValue) => editor.editable ? newValue : oldValue,
              ),
            ],
      maxLength: maxLength,
      onChanged: onChanged,
      style: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 15,
        fontWeight: FontWeight.w800,
      ),
      decoration: InputDecoration(
        counterText: '',
        isDense: true,
        labelText: fieldLabel,
        // 保留空值时的金额限制与其他占位提示
        floatingLabelBehavior: fieldLabel == null || hintText == null
            ? FloatingLabelBehavior.auto
            : FloatingLabelBehavior.always,
        labelStyle: TextStyle(
          color: colorScheme.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.focused)
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        hintText: hintText,
        hintStyle: TextStyle(
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        prefixText: prefixText,
        prefixStyle: TextStyle(
          color: colorScheme.onSurfaceVariant,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        prefixIcon: prefixIcon == null
            ? null
            : Icon(
                prefixIcon,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
        suffixIcon: suffix,
        filled: true,
        fillColor: fillColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: colorScheme.primary, width: 1.4),
        ),
        disabledBorder: border.copyWith(
          borderSide: BorderSide(
            color: borderColor.withValues(alpha: borderColor.a * 0.5),
          ),
        ),
      ),
    );
  }
}
