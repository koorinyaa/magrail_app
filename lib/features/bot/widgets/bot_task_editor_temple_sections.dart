import 'package:flutter/material.dart';
import 'package:magrail_app/features/bot/controller/bot_config_controller.dart';

import 'bot_lookup_service.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_target_picker_sheet.dart';
import 'bot_task_editor_summary_boxes.dart';
import 'bot_temple_priority_sheet.dart';
import 'bot_ui_tokens.dart';

/// 星光碎片任务编辑表单
class BotStardustTaskForm extends StatelessWidget {
  /// 创建星光碎片任务表单
  ///
  /// [key] Flutter 组件标识
  /// [draft] 当前任务草稿字典
  /// [config] 配置控制器，用于读取最近使用圣殿
  /// [lookup] 小圣杯查询服务
  /// [onPatch] 合并草稿字段，接收成功时返回真
  const BotStardustTaskForm({
    super.key,
    required this.draft,
    required this.config,
    required this.lookup,
    required this.onPatch,
  });

  /// 当前任务草稿字典
  final Map<String, Object?> draft;

  /// 配置控制器，用于读取最近使用圣殿
  final BotConfigController config;

  /// 小圣杯查询服务
  final BotLookupService lookup;

  /// 合并草稿字段，接收成功时返回真
  final BotDraftChange<Map<String, Object?>> onPatch;

  /// 构建星光碎片任务表单
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final temples = (draft['temples'] as List? ?? const []).cast<String>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '每周六筛选实时流通低于 7,000 的 ST3 角色，按优先级为所选圣殿充能',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        BotTempleSummaryBox(
          title: '充能圣殿',
          ids: temples,
          lookup: lookup,
          onConfigure: () => showBotTemplePrioritySheet(
            context,
            templeLabel: '充能圣殿',
            initialIds: temples,
            lookup: lookup,
            loadRecentTemples: config.loadRecentTemples,
            onChanged: (ids) => onPatch({'temples': ids}),
          ),
        ),
      ],
    );
  }
}

/// 自动建塔任务编辑表单
class BotBuildTempleTaskForm extends StatelessWidget {
  /// 创建自动建塔任务表单
  ///
  /// [key] Flutter 组件标识
  /// [draft] 当前任务草稿字典
  /// [lookup] 小圣杯查询服务
  /// [onPatch] 合并草稿字段，接收成功时返回真
  const BotBuildTempleTaskForm({
    super.key,
    required this.draft,
    required this.lookup,
    required this.onPatch,
  });

  /// 当前任务草稿字典
  final Map<String, Object?> draft;

  /// 小圣杯查询服务
  final BotLookupService lookup;

  /// 合并草稿字段，接收成功时返回真
  final BotDraftChange<Map<String, Object?>> onPatch;

  /// 构建自动建塔任务表单
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final repair = draft['repair'] == true;
    final rawTargets = (draft['targets'] as List? ?? const []).cast<Object>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BotSettingGroup(
          title: '建塔选项',
          children: [
            BotSettingSwitchRow(
              label: '周五献祭',
              description: '将达到目标上限所需的建塔献祭集中到周五执行',
              value: draft['fridayOnly'] == true,
              onChanged: (value) => onPatch({'fridayOnly': value}),
            ),
            BotSettingSwitchRow(
              label: '先建一级圣殿',
              description: '活股足够时，优先将圣殿建至 500 点上限',
              value: draft['buildFirst'] == true,
              onChanged: (value) => onPatch({'buildFirst': value}),
            ),
            BotSettingSwitchRow(
              label: '自动补塔',
              description: '固定资产上限达标后，继续修复受损圣殿',
              value: repair,
              onChanged: (value) => onPatch({'repair': value}),
            ),
          ],
        ),
        const SizedBox(height: 16),
        BotTargetSummaryBox(
          kind: BotTargetPickerKind.buildTemple,
          rawTargets: rawTargets,
          maxCount: botBuildTempleTargetLimit,
          lookup: lookup,
          buildTempleRepair: repair,
          onConfigure: () => showBotTargetPickerSheet(
            context,
            kind: BotTargetPickerKind.buildTemple,
            initialTargets: rawTargets,
            lookup: lookup,
            buildTempleRepair: repair,
            onChanged: (targets) => onPatch({'targets': targets}),
          ),
        ),
      ],
    );
  }
}
