import 'dart:convert';

import 'package:magrail_app/features/bot/model/bot_task_config.dart';
import 'package:magrail_app/features/bot/widgets/bot_task_validation.dart';

/// 配置主页卡片预览的预加载计划，每类最多预加载 2 项
class BotCardPreloadPlan {
  /// 创建卡片预览预加载计划
  ///
  /// [signature] 用于去重判断的签名文本
  /// [templeIds] 需要回显的圣殿角色 ID 集合
  /// [targetIds] 需要回显持股与状态的目标角色 ID 集合
  /// [fisheyeIds] 需要按鲤鱼之眼口径回显的角色 ID 集合
  /// [icoTargets] 需要回显状态的 ICO 自动注资目标列表
  const BotCardPreloadPlan({
    required this.signature,
    required this.templeIds,
    required this.targetIds,
    required this.fisheyeIds,
    required this.icoTargets,
  });

  /// 用于去重判断的签名文本
  final String signature;

  /// 需要回显的圣殿角色 ID 集合
  final Set<int> templeIds;

  /// 需要回显持股与状态的目标角色 ID 集合
  final Set<int> targetIds;

  /// 需要按鲤鱼之眼口径回显的角色 ID 集合
  final Set<int> fisheyeIds;

  /// 需要回显状态的 ICO 自动注资目标列表
  final List<Map<String, Object?>> icoTargets;
}

/// 根据当前草稿提取任务卡片前 2 项预览所需的预加载集合
///
/// [draft] 当前配置草稿
/// [userId] 当前绑定会话的数字账户 ID
/// [charityOnly] 是否为公益账号模式
BotCardPreloadPlan buildBotCardPreloadPlan(
  BotTaskConfig draft, {
  required int userId,
  required bool charityOnly,
}) {
  // 每张任务卡片最多展示 2 个预览胶囊，预加载上限与展示保持一致
  const previewLimit = 2;
  final templeIds = <int>{};
  final targetIds = <int>{};
  final fisheyeIds = <int>{};
  final icoTargets = <Map<String, Object?>>[];
  final icoKeys = <String>[];

  for (final task in BotTask.values) {
    if (!draft.includes(task) || (charityOnly && !task.allowedForCharity)) {
      continue;
    }
    final settings = draft.settingsFor(task);
    if (task == BotTask.stardust ||
        ((task == BotTask.chaos ||
                task == BotTask.guidepost ||
                task == BotTask.fisheye) &&
            settings['automatic'] != true)) {
      for (final id in (settings['temples'] as List? ?? const []).take(
        previewLimit,
      )) {
        final parsed = id is String ? int.tryParse(id) : null;
        if (parsed != null) {
          templeIds.add(parsed);
        }
      }
    }
    if (task == BotTask.guidepost && settings['targetMode'] == 'targets') {
      for (final item in (settings['targets'] as List? ?? const []).take(
        previewLimit,
      )) {
        final parsed = item is Map && item['characterId'] is String
            ? int.tryParse(item['characterId'] as String)
            : null;
        if (parsed != null) {
          targetIds.add(parsed);
        }
      }
    } else if (task == BotTask.buildTemple) {
      for (final item in (settings['targets'] as List? ?? const []).take(
        previewLimit,
      )) {
        final parsed = item is Map && item['characterId'] is String
            ? int.tryParse(item['characterId'] as String)
            : null;
        if (parsed != null) {
          targetIds.add(parsed);
          if (settings['repair'] == true) {
            templeIds.add(parsed);
          }
        }
      }
    } else if (task == BotTask.fisheye) {
      for (final id in (settings['targets'] as List? ?? const []).take(
        previewLimit,
      )) {
        final parsed = id is String ? int.tryParse(id) : null;
        if (parsed != null) {
          fisheyeIds.add(parsed);
        }
      }
    } else if (task == BotTask.ico && !charityOnly) {
      for (final item
          in (settings['targets'] as List? ?? const [])
              .whereType<Map<String, Object?>>()
              .take(previewLimit)) {
        icoTargets.add(item);
        icoKeys.add('${item['icoId']}:${item['characterId']}');
      }
    }
  }

  final signature = jsonEncode([
    userId,
    templeIds.toList()..sort(),
    targetIds.toList()..sort(),
    fisheyeIds.toList()..sort(),
    icoKeys,
  ]);
  return BotCardPreloadPlan(
    signature: signature,
    templeIds: templeIds,
    targetIds: targetIds,
    fisheyeIds: fisheyeIds,
    icoTargets: icoTargets,
  );
}

/// 判断某任务在当前草稿中是否应展示为已托管卡片
///
/// [draft] 当前配置草稿
/// [task] 任务类型
/// [charityOnly] 是否为公益账号模式
bool isBotTaskActive(BotTaskConfig draft, BotTask task, bool charityOnly) {
  if (charityOnly && !task.allowedForCharity) {
    return false;
  }
  if (task == BotTask.rewards) {
    final settings = draft.settingsFor(BotTask.rewards);
    return settings['dailyState'] == true ||
        settings['bonusState'] == true ||
        (!charityOnly && settings['scratchState'] == true);
  }
  return draft.includes(task);
}

/// 校验待保存的新任务或已修改的任务，沿用服务器已接受的未修改设置
///
/// [draft] 当前配置草稿
/// [baseline] 服务端最后确认的配置
/// [task] 待校验的任务类型
/// [charityOnly] 是否为公益账号模式
String? botTaskDraftValidationError({
  required BotTaskConfig draft,
  required BotTaskConfig? baseline,
  required BotTask task,
  required bool charityOnly,
}) {
  if (!isBotTaskActive(draft, task, charityOnly)) {
    return null;
  }
  final settings = draft.settingsFor(task);
  if (baseline != null &&
      baseline.includes(task) &&
      jsonEncode(settings) == jsonEncode(baseline.settingsFor(task))) {
    return null;
  }
  return botTaskValidationError(task, settings, charityOnly: charityOnly);
}

/// 找出保存前需要补齐的首个任务，顺序与页面任务列表一致
///
/// [draft] 当前配置草稿
/// [baseline] 服务端最后确认的配置
/// [charityOnly] 是否为公益账号模式
({BotTask task, String message})? findBotConfigDraftError(
  BotTaskConfig draft, {
  required BotTaskConfig? baseline,
  required bool charityOnly,
}) {
  for (final task in draft.taskOrder) {
    final error = botTaskDraftValidationError(
      draft: draft,
      baseline: baseline,
      task: task,
      charityOnly: charityOnly,
    );
    if (error != null) {
      return (task: task, message: error);
    }
  }
  return null;
}

/// 判断单张任务卡片是否与已保存基线一致
///
/// [draft] 当前配置草稿
/// [baseline] 已保存配置基线
/// [savedAt] 最近保存时间，空值表示配置尚未保存
/// [task] 任务类型
/// [charityOnly] 是否为公益账号模式
bool isBotTaskSaved({
  required BotTaskConfig draft,
  required BotTaskConfig? baseline,
  required DateTime? savedAt,
  required BotTask task,
  required bool charityOnly,
}) {
  if (baseline == null || savedAt == null) {
    return false;
  }
  if (task == BotTask.rewards) {
    final cur = draft.settingsFor(BotTask.rewards);
    final saved = baseline.settingsFor(BotTask.rewards);
    return cur['dailyState'] == saved['dailyState'] &&
        cur['bonusState'] == saved['bonusState'] &&
        (charityOnly || cur['scratchState'] == saved['scratchState']) &&
        (cur['bonusState'] != true || cur['bonusDay'] == saved['bonusDay']) &&
        (charityOnly ||
            cur['scratchState'] != true ||
            (saved['scratchCount'] != null &&
                cur['scratchCount'] == saved['scratchCount']));
  }
  if (!baseline.includes(task)) {
    return false;
  }
  return jsonEncode(draft.settingsFor(task)) ==
      jsonEncode(baseline.settingsFor(task));
}

/// 生成新增任务时的初始编辑设置字典
///
/// [draft] 当前配置草稿
/// [task] 待新增的任务类型
/// [charityOnly] 是否为公益账号模式
Map<String, Object?> buildBotInitialTaskSettings(
  BotTaskConfig draft,
  BotTask task, {
  required bool charityOnly,
}) {
  if (task != BotTask.rewards) {
    return task.initialSettings();
  }
  final current = draft.settingsFor(BotTask.rewards);
  return {
    ...current,
    if (charityOnly) ...{
      'scratchState': false,
      'scratchCount': null,
    } else
      'scratchCount': current['scratchCount'] ?? 3,
  };
}
