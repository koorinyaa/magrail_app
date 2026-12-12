import 'package:flutter/material.dart';
import 'package:magrail_app/features/bot/model/bot_task_config.dart';

import 'bot_sheet_scaffold.dart';
import 'bot_ui_tokens.dart';

/// 打开任务目录，显示任务及其当前添加状态
///
/// [context] 当前组件树上下文
/// [addedTasks] 当前草稿中已包含的任务集合
/// [charityOnly] 是否为公益账号模式
Future<BotTask?> showBotTaskCatalogSheet(
  BuildContext context, {
  required Set<BotTask> addedTasks,
  required bool charityOnly,
}) {
  final visibleTasks = [
    for (final task in BotTask.values)
      if (!charityOnly || task.allowedForCharity) task,
  ];

  return showAppBottomSheet<BotTask>(
    context,
    builder: (sheetContext) {
      final colorScheme = Theme.of(sheetContext).colorScheme;
      final palette = BotPalette(colorScheme);

      return BotSheetScaffold(
        title: '添加任务',
        onClose: () => Navigator.of(sheetContext).pop(),
        body: ListView.separated(
          primary: true,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          itemCount: visibleTasks.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final task = visibleTasks[index];
            final added = addedTasks.contains(task);
            final cardSurface = palette.isDark
                ? colorScheme.surfaceContainer
                : colorScheme.surface;

            return Opacity(
              opacity: added ? 0.58 : 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: cardSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: palette.isDark
                      ? Border.all(
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.24,
                          ),
                        )
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: palette.isDark ? 0.14 : 0.025,
                      ),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: added
                        ? null
                        : () => Navigator.of(sheetContext).pop(task),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          botTaskIconWidget(
                            task,
                            size: 40,
                            radius: 14,
                            color: added
                                ? colorScheme.onSurfaceVariant
                                : colorScheme.primary,
                            backgroundColor: added
                                ? palette.subtleSurface
                                : colorScheme.primary.withValues(alpha: 0.12),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      botTaskDisplayName(task),
                                      style: TextStyle(
                                        color: colorScheme.onSurface,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (added) ...[
                                      const SizedBox(width: 8),
                                      const BotStatusChip(
                                        label: '已添加',
                                        tone: BotChipTone.neutral,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  botTaskDescription(
                                    task,
                                    charityOnly: charityOnly,
                                  ),
                                  style: TextStyle(
                                    color: colorScheme.onSurfaceVariant,
                                    fontSize: 12,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!added) ...[
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    },
  );
}
