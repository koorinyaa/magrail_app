import 'package:flutter/material.dart';

import 'bot_selection_mark.dart';
import 'bot_ui_tokens.dart';

/// 展示可点选的 Bot 任务模式及选中状态
class BotModeCard extends StatelessWidget {
  /// 创建可显示选中状态和附加操作的模式单选卡片
  ///
  /// [key] Flutter 组件标识
  /// [selected] 当前模式是否已选中
  /// [icon] 标题左侧图标
  /// [title] 模式标题
  /// [description] 模式说明
  /// [onTap] 点击切换至当前模式的回调
  /// [descriptionSpacing] 标题与说明之间的间距
  /// [extra] 说明下方的输入或管理操作
  const BotModeCard({
    super.key,
    required this.selected,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
    this.descriptionSpacing = 6,
    this.extra,
  });

  /// 当前模式是否已选中
  final bool selected;

  /// 标题左侧图标
  final IconData icon;

  /// 模式标题
  final String title;

  /// 模式说明
  final String description;

  /// 点击切换至当前模式的回调
  final VoidCallback onTap;

  /// 标题与说明之间的间距
  final double descriptionSpacing;

  /// 说明下方的输入或管理操作
  final Widget? extra;

  /// 构建模式卡片的底色、边框和选中反馈
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    return Material(
      color: selected
          ? colorScheme.primary.withValues(alpha: palette.isDark ? 0.14 : 0.08)
          : palette.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected
              ? colorScheme.primary.withValues(alpha: 0.5)
              : palette.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: selected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  BotSelectionMark(selected: selected),
                ],
              ),
              SizedBox(height: descriptionSpacing),
              Text(
                description,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              ?extra,
            ],
          ),
        ),
      ),
    );
  }
}
