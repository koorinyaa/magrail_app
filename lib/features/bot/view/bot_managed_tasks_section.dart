import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/features/bot/controller/bot_config_controller.dart';
import 'package:magrail_app/features/bot/model/bot_task_config.dart';
import 'package:magrail_app/features/bot/widgets/bot_general_settings_sheet.dart';
import 'package:magrail_app/features/bot/widgets/bot_lookup_service.dart';
import 'package:magrail_app/features/bot/widgets/bot_sheet_scaffold.dart';
import 'package:magrail_app/features/bot/widgets/bot_task_card.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'bot_config_page_helpers.dart';

/// 读取会话或托管配置时显示任务列表占位
class BotManagedTasksSkeleton extends StatelessWidget {
  /// 创建托管任务列表骨架
  ///
  /// [key] Flutter 组件标识
  const BotManagedTasksSkeleton({super.key});

  /// 构建任务标题、操作区和卡片的占位
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return Skeletonizer.zone(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Bone.text(width: 116, fontSize: 17),
                ),
              ),
              const SizedBox(width: 8),
              Bone(
                width: 62,
                height: 34,
                borderRadius: BorderRadius.circular(17),
              ),
              const SizedBox(width: 8),
              Bone(
                width: 78,
                height: 34,
                borderRadius: BorderRadius.circular(17),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < 2; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: BotSurfaceCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Bone.square(
                          size: 36,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Bone.text(width: 108, fontSize: 15),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Bone.text(width: 156, fontSize: 13),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Bone.square(
                          size: 34,
                          borderRadius: BorderRadius.circular(17),
                        ),
                        const SizedBox(width: 8),
                        Bone.square(
                          size: 34,
                          borderRadius: BorderRadius.circular(17),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 托管任务标题栏、空态卡片与整卡长按拖拽排序列表
class BotManagedTasksSection extends StatelessWidget {
  /// 创建托管任务列表区块
  ///
  /// [key] Flutter 组件标识
  /// [config] Bot 配置控制器
  /// [charityOnly] 是否为公益账号模式
  /// [lookup] 小圣杯查询服务
  /// [isTaskActive] 判断任务在当前草稿中是否应展示的回调
  /// [isTaskSaved] 判断单张任务卡片是否与已保存基线一致的回调
  /// [onOpenGeneralSettings] 打开统一时间与总开关抽屉的回调
  /// [onOpenAddTask] 打开新增任务目录的回调
  /// [onConfigureTask] 打开单个任务编辑抽屉的回调
  /// [onOpenTaskLogs] 打开单任务操作日志的回调
  /// [onRemoveTask] 从草稿中移除单个任务的回调
  /// [onReorderTasks] 拖动调整任务顺序的回调
  /// [onRetryLoad] 读取失败时重试加载配置的回调
  /// [onOpenCharacter] 点击角色胶囊跳转原生角色详情的回调
  const BotManagedTasksSection({
    super.key,
    required this.config,
    required this.charityOnly,
    required this.lookup,
    required this.isTaskActive,
    required this.isTaskSaved,
    required this.onOpenGeneralSettings,
    required this.onOpenAddTask,
    required this.onConfigureTask,
    required this.onOpenTaskLogs,
    required this.onRemoveTask,
    required this.onReorderTasks,
    required this.onRetryLoad,
    required this.onOpenCharacter,
  });

  /// Bot 配置控制器
  final BotConfigController config;

  /// 是否为公益账号模式
  final bool charityOnly;

  /// 小圣杯查询服务
  final BotLookupService lookup;

  /// 判断任务在当前草稿中是否应展示的回调
  final bool Function(BotTaskConfig draft, BotTask task, bool charityOnly)
  isTaskActive;

  /// 判断单张任务卡片是否与已保存基线一致的回调
  final bool Function(BotTaskConfig draft, BotTask task, bool charityOnly)
  isTaskSaved;

  /// 打开统一时间与总开关抽屉的回调
  final VoidCallback onOpenGeneralSettings;

  /// 打开新增任务目录的回调
  final VoidCallback onOpenAddTask;

  /// 打开单个任务编辑抽屉的回调
  final void Function(BotTask task, Map<String, Object?> settings)
  onConfigureTask;

  /// 打开单任务操作日志的回调
  final ValueChanged<BotTask> onOpenTaskLogs;

  /// 从草稿中移除单个任务的回调
  final ValueChanged<BotTask> onRemoveTask;

  /// 拖动调整任务顺序的回调
  final ValueChanged<List<BotTask>> onReorderTasks;

  /// 读取失败时重试加载配置的回调
  final VoidCallback onRetryLoad;

  /// 点击角色胶囊跳转原生角色详情的回调
  final void Function(String characterId, String name, String avatarUrl)
  onOpenCharacter;

  /// 构建任务管理区块
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final draft = config.draft;

    if (config.loading && draft == null) {
      return const BotManagedTasksSkeleton();
    }
    if (draft == null) {
      return AppLoadFailedState(
        message: config.message ?? '托管配置暂时无法读取，请重试',
        onActionPressed: onRetryLoad,
      );
    }

    final visibleTasks = [
      for (final task in draft.taskOrder)
        if (isTaskActive(draft, task, charityOnly)) task,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '托管任务',
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '已托管 ${visibleTasks.length} 项',
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BotGeneralSettingsButton(
                  startTime: draft.startTime,
                  automationEnabled: config.automationEnabled,
                  disabled: !config.editable,
                  onPressed: onOpenGeneralSettings,
                ),
                const SizedBox(width: 8),
                BotActionButton(
                  label: '添加任务',
                  icon: LucideIcons.plus,
                  variant: BotButtonVariant.primary,
                  compact: true,
                  onPressed: config.editable ? onOpenAddTask : null,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (visibleTasks.isEmpty)
          BotSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: Column(
              children: [
                Icon(
                  LucideIcons.listChecks,
                  size: 28,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 10),
                Text(
                  '尚无托管任务',
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '点击“添加任务”，选择希望交给 bot 的任务',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            // 拖动预览沿用卡片自身的圆角和阴影
            proxyDecorator: (child, _, _) =>
                Material(type: MaterialType.transparency, child: child),
            itemCount: visibleTasks.length,
            onReorderItem: (oldIndex, newIndex) {
              if (!config.editable) {
                return;
              }
              final reordered = List<BotTask>.from(visibleTasks);
              final moved = reordered.removeAt(oldIndex);
              reordered.insert(newIndex, moved);
              onReorderTasks(reordered);
            },
            itemBuilder: (context, index) {
              final task = visibleTasks[index];
              final settings = draft.settingsFor(task);
              final needsCompletion =
                  botTaskDraftValidationError(
                    draft: draft,
                    baseline: config.savedConfig,
                    task: task,
                    charityOnly: charityOnly,
                  ) !=
                  null;
              final needsConfirmation =
                  !charityOnly &&
                  task == BotTask.rewards &&
                  settings['scratchState'] == true &&
                  settings['scratchCount'] == null;
              final card = Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BotTaskCard(
                  task: task,
                  settings: settings,
                  configured: isTaskSaved(draft, task, charityOnly),
                  needsCompletion: needsCompletion,
                  needsConfirmation: needsConfirmation,
                  charityOnly: charityOnly,
                  disabled: !config.editable,
                  lookup: lookup,
                  onConfigure: () => onConfigureTask(task, settings),
                  onOpenLogs: () => onOpenTaskLogs(task),
                  onRemove: () => onRemoveTask(task),
                  onOpenCharacter: onOpenCharacter,
                ),
              );

              if (!config.editable || visibleTasks.length < 2) {
                return KeyedSubtree(
                  key: ValueKey('task-${task.name}'),
                  child: card,
                );
              }
              return ReorderableDelayedDragStartListener(
                key: ValueKey('task-${task.name}'),
                index: index,
                child: card,
              );
            },
          ),
      ],
    );
  }
}
