import 'package:magrail_app/features/bot/model/bot_task_config.dart';

import 'bot_ui_tokens.dart';

/// 校验单个任务设置是否满足保存配置所需的协议与业务约束
///
/// [task] 正在编辑的任务类型
/// [settings] 任务设置字典
/// [charityOnly] 是否为公益账号模式
String? botTaskValidationError(
  BotTask task,
  Map<String, Object?> settings, {
  required bool charityOnly,
}) {
  switch (task) {
    case BotTask.rewards:
      final daily = settings['dailyState'] == true;
      final bonus = settings['bonusState'] == true;
      final scratch = !charityOnly && settings['scratchState'] == true;
      if (!daily && !bonus && !scratch) {
        return '请至少选择一项托管内容';
      }
      final bonusDay = settings['bonusDay'];
      if (bonus && (bonusDay is! int || bonusDay < 0 || bonusDay > 6)) {
        return '请选择领取时间';
      }
      final scratchCount = settings['scratchCount'];
      if (scratch &&
          (scratchCount is! int || scratchCount < 1 || scratchCount > 3)) {
        return '请选择每日购买次数';
      }
      return null;
    case BotTask.ico:
      final mode = settings['mode'] as String? ?? 'off';
      final amountCents = settings['amountCents'];
      final targets = (settings['targets'] as List? ?? const [])
          .whereType<Map<String, Object?>>()
          .toList();
      if (charityOnly && mode == 'off') {
        return '请开启自动参与 ICO';
      }
      if (!charityOnly && targets.length > botIcoTargetLimit) {
        return '最多保留 $botIcoTargetLimit 个角色，请移除多余的角色';
      }
      if (!charityOnly && mode == 'off' && targets.isEmpty) {
        return '请开启自动参与 ICO，或为自动注资添加角色';
      }
      if (amountCents is! int ||
          amountCents < botIcoMinCents ||
          amountCents > botMaxSafeInt) {
        return charityOnly ? '请检查投入金额' : '请检查投入金额、目标 ICO 等级和角色注资上限';
      }
      if (!charityOnly) {
        final icoIds = <int>{};
        final charIds = <int>{};
        for (final target in targets) {
          final icoId = target['icoId'];
          final characterId = target['characterId'];
          final level = target['level'];
          final budgetCents = target['budgetCents'];
          if (icoId is! int ||
              icoId <= 0 ||
              !icoIds.add(icoId) ||
              characterId is! int ||
              characterId <= 0 ||
              !charIds.add(characterId) ||
              level is! int ||
              level < 1 ||
              level > botIcoMaxLevel ||
              (budgetCents != null &&
                  (budgetCents is! int ||
                      budgetCents < botIcoMinCents ||
                      budgetCents > botMaxSafeInt))) {
            return '请检查投入金额、目标 ICO 等级和角色注资上限';
          }
        }
      }
      return null;
    case BotTask.stardust:
      final temples = _validIdStrings(settings['temples']);
      if (temples == null ||
          temples.isEmpty ||
          temples.length > botManualSelectionLimit) {
        return '请选择 1～$botManualSelectionLimit 个不同的充能圣殿';
      }
      return null;
    case BotTask.buildTemple:
      final rawTargets = settings['targets'];
      if (rawTargets is! List ||
          rawTargets.isEmpty ||
          rawTargets.length > botBuildTempleTargetLimit) {
        return '请选择 1～$botBuildTempleTargetLimit 个不同的目标角色，并检查上限和保留持股';
      }
      final seen = <String>{};
      for (final raw in rawTargets) {
        if (raw is! Map) {
          return '请选择 1～$botBuildTempleTargetLimit 个不同的目标角色，并检查上限和保留持股';
        }
        final id = raw['characterId'];
        final capacity = raw['capacity'];
        final reserve = raw['reserve'];
        if (id is! String ||
            !_isPositiveDecimalId(id) ||
            !seen.add(id) ||
            capacity is! int ||
            capacity < 500 ||
            capacity > botMaxSafeInt ||
            reserve is! int ||
            reserve < 0 ||
            reserve > botMaxSafeInt) {
          return '请选择 1～$botBuildTempleTargetLimit 个不同的目标角色，并检查上限和保留持股';
        }
      }
      return null;
    case BotTask.chaos:
    case BotTask.guidepost:
    case BotTask.fisheye:
      final count = settings['count'];
      final maxCount = task == BotTask.guidepost
          ? 5
          : (task == BotTask.chaos ? 3 : 1);
      if (count is! int || count < 1 || count > maxCount) {
        return '请选择每日使用次数';
      }
      final automatic = settings['automatic'] == true;
      final temples = _validIdStrings(settings['temples']);
      if (temples == null ||
          (!automatic && temples.isEmpty) ||
          temples.length > botManualSelectionLimit) {
        return '请选择 1～$botManualSelectionLimit 个消耗圣殿';
      }
      final skipMode = settings['skipMode'];
      final skipValue = settings['skipValue'];
      final minSkip = skipMode == 'damage' ? 0 : 250;
      if (skipValue is! int ||
          skipValue < minSkip ||
          skipValue > botMaxSafeInt) {
        return skipMode == 'damage' ? '损坏值阈值不能小于 0' : '剩余资产阈值不能低于 250';
      }
      final blacklist = _validIdStrings(settings['blacklist']);
      final whitelist = _validIdStrings(settings['whitelist']);
      if (blacklist == null ||
          blacklist.length > botTempleListLimit ||
          whitelist == null ||
          whitelist.length > botTempleListLimit) {
        return '圣殿名单不能超过 $botTempleListLimit 个';
      }
      if (task == BotTask.guidepost) {
        final targetMode = settings['targetMode'] as String? ?? 'targets';
        if (targetMode == 'targets') {
          final rawTargets = settings['targets'];
          if (rawTargets is! List ||
              rawTargets.isEmpty ||
              rawTargets.length > botManualSelectionLimit) {
            return '请选择 1～$botManualSelectionLimit 个不同的目标角色，并检查停止条件';
          }
          final seen = <String>{};
          for (final raw in rawTargets) {
            if (raw is! Map) {
              return '请选择 1～$botManualSelectionLimit 个不同的目标角色，并检查停止条件';
            }
            final id = raw['characterId'];
            final stockLimit = raw['stockLimit'];
            final capacityLimit = raw['capacityLimit'];
            final stopMode = raw['stopMode'];
            if (id is! String ||
                !_isPositiveDecimalId(id) ||
                !seen.add(id) ||
                (stockLimit != null &&
                    (stockLimit is! int ||
                        stockLimit < 0 ||
                        stockLimit > botMaxSafeInt)) ||
                (capacityLimit != null &&
                    (capacityLimit is! int ||
                        capacityLimit < 0 ||
                        capacityLimit > botMaxSafeInt)) ||
                (stopMode != 'or' && stopMode != 'and')) {
              return '请选择 1～$botManualSelectionLimit 个不同的目标角色，并检查停止条件';
            }
          }
        }
      }
      if (task == BotTask.fisheye) {
        final targets = _validIdStrings(settings['targets']);
        if (targets == null ||
            targets.isEmpty ||
            targets.length > botManualSelectionLimit) {
          return '请选择 1～$botManualSelectionLimit 个不同的目标角色';
        }
      }
      return null;
  }
}

/// 校验单个自动注资目标字段是否合法
///
/// [target] 自动注资目标字典
bool botIsValidIcoTarget(Map<String, Object?> target) {
  final icoId = target['icoId'];
  final characterId = target['characterId'];
  final level = target['level'];
  final budgetCents = target['budgetCents'];
  return icoId is int &&
      icoId > 0 &&
      characterId is int &&
      characterId > 0 &&
      level is int &&
      level >= 1 &&
      level <= botIcoMaxLevel &&
      (budgetCents == null ||
          (budgetCents is int &&
              budgetCents >= botIcoMinCents &&
              budgetCents <= botMaxSafeInt));
}

/// 校验单个自动建塔目标字段是否合法
///
/// [target] 自动建塔目标字典
bool botIsValidBuildTempleTarget(Map<String, Object?> target) {
  final id = target['characterId'];
  final capacity = target['capacity'];
  final reserve = target['reserve'];
  return id is String &&
      _isPositiveDecimalId(id) &&
      capacity is int &&
      capacity >= 500 &&
      capacity <= botMaxSafeInt &&
      reserve is int &&
      reserve >= 0 &&
      reserve <= botMaxSafeInt;
}

/// 判断虚空道标目标按当前已读取资料是否已达标
///
/// [rule] 虚空道标目标规则
/// [userAmount] 当前本人可用活股
/// [sacrifices] 当前固定资产上限
bool botGuidepostTargetReached({
  required Map<String, Object?> rule,
  required int userAmount,
  required int sacrifices,
}) {
  final stockLimit = rule['stockLimit'] as int?;
  final capacityLimit = rule['capacityLimit'] as int?;
  if (stockLimit == null && capacityLimit == null) {
    return false;
  }
  final stockReached = stockLimit != null && userAmount >= stockLimit;
  final capacityReached = capacityLimit != null && sacrifices >= capacityLimit;
  if (stockLimit != null && capacityLimit != null) {
    return rule['stopMode'] == 'and'
        ? stockReached && capacityReached
        : stockReached || capacityReached;
  }
  return stockReached || capacityReached;
}

/// 判断自动建塔目标按当前资料是否已达标
///
/// [target] 自动建塔目标规则
/// [sacrifices] 当前固定资产上限
/// [repair] 是否启用自动补塔
/// [templeAssets] 当前圣殿固定资产值
bool botBuildTempleTargetReached({
  required Map<String, Object?> target,
  required int sacrifices,
  required bool repair,
  int? templeAssets,
}) {
  final capacity = target['capacity'] as int? ?? 500;
  if (sacrifices < capacity) {
    return false;
  }
  if (!repair) {
    return true;
  }
  if (templeAssets == null) {
    return false;
  }
  return templeAssets >= sacrifices;
}

/// 校验编号列表，格式无效或存在重复项时返回空值
///
/// [raw] 待检查列表
List<String>? _validIdStrings(Object? raw) {
  if (raw is! List) {
    return null;
  }
  final seen = <String>{};
  final result = <String>[];
  for (final item in raw) {
    if (item is! String || !_isPositiveDecimalId(item) || !seen.add(item)) {
      return null;
    }
    result.add(item);
  }
  return result;
}

/// 判断编号是否仅由数字组成且首位非零
///
/// [value] 待检查文本
bool _isPositiveDecimalId(String value) =>
    RegExp(r'^[1-9][0-9]*$').hasMatch(value);
