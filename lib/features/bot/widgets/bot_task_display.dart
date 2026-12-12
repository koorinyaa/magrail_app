import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/features/bot/model/bot_records.dart';
import 'package:magrail_app/features/bot/model/bot_task_config.dart';
import 'package:magrail_app/features/temple/model/temple_asset_magic_assets.dart';

import 'bot_ui_tokens.dart';

/// 读取任务目录展示名称
///
/// [task] 托管任务类型
String botTaskDisplayName(BotTask task) {
  return switch (task) {
    BotTask.rewards => '签到与奖励',
    BotTask.ico => 'ICO',
    BotTask.chaos => '混沌魔方',
    BotTask.guidepost => '虚空道标',
    BotTask.fisheye => '鲤鱼之眼',
    BotTask.stardust => '星光碎片',
    BotTask.buildTemple => '自动建塔',
  };
}

/// 读取任务目录说明文案
///
/// [task] 托管任务类型
/// [charityOnly] 是否为公益账号模式
String botTaskDescription(BotTask task, {required bool charityOnly}) {
  return switch (task) {
    BotTask.rewards =>
      charityOnly ? '领取签到奖励和每周分红' : '领取签到奖励和每周分红\n刮刮乐',
    BotTask.ico =>
      charityOnly ? '自动参与 ICO\n紧急抢救或全量参与' : '自动参与 ICO\n指定角色自动注资',
    BotTask.chaos => '设置消耗圣殿的选择方式',
    BotTask.guidepost => '设置消耗圣殿与目标角色',
    BotTask.fisheye => '设置消耗圣殿与目标角色\n每周六暂停',
    BotTask.stardust => '每周六使用符合条件的 ST3 活股充能',
    BotTask.buildTemple => '设定目标自动建塔与补塔',
  };
}

/// 构建托管任务图标，道具图片铺满图标区域
///
/// [task] 托管任务类型
/// [size] 图标区域边长
/// [radius] 图标区域圆角半径
/// [color] 矢量图标颜色
/// [backgroundColor] 矢量图标底色
Widget botTaskIconWidget(
  BotTask task, {
  required double size,
  required double radius,
  required Color color,
  required Color backgroundColor,
}) {
  final borderRadius = BorderRadius.circular(radius);
  final magicAsset = switch (task) {
    BotTask.chaos => TempleAssetMagicAssets.chaosCubeIcon,
    BotTask.guidepost => TempleAssetMagicAssets.guidepostIcon,
    BotTask.fisheye => TempleAssetMagicAssets.fisheyeIcon,
    BotTask.stardust => TempleAssetMagicAssets.stardustIcon,
    _ => null,
  };
  if (magicAsset != null) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: Image.asset(
        magicAsset,
        width: size,
        height: size,
        fit: BoxFit.cover,
      ),
    );
  }
  final iconData = switch (task) {
    BotTask.rewards => LucideIcons.gift,
    BotTask.ico => LucideIcons.rocket,
    BotTask.buildTemple => LucideIcons.blocks,
    _ => LucideIcons.sparkles,
  };
  return DecoratedBox(
    decoration: BoxDecoration(
      color: backgroundColor,
      borderRadius: borderRadius,
    ),
    child: SizedBox.square(
      dimension: size,
      child: Center(child: Icon(iconData, size: 20, color: color)),
    ),
  );
}

/// 构建操作日志条目的装饰图标
///
/// [record] 单条托管记录
/// [color] 矢量图标颜色
Widget botRecordIconWidget(BotRecord record, {Color? color}) {
  final task = record.task;
  if (task == null) {
    return Icon(
      record.label == '配置保存' ? LucideIcons.settings2 : LucideIcons.gift,
      size: 16,
      color: color,
    );
  }
  final magicAsset = switch (task) {
    'chaos' => TempleAssetMagicAssets.chaosCubeIcon,
    'guidepost' => TempleAssetMagicAssets.guidepostIcon,
    'fisheye' => TempleAssetMagicAssets.fisheyeIcon,
    'stardust' => TempleAssetMagicAssets.stardustIcon,
    _ => null,
  };
  if (magicAsset != null) {
    return ClipOval(
      child: Image.asset(
        magicAsset,
        width: 16,
        height: 16,
        fit: BoxFit.cover,
      ),
    );
  }
  final iconData = switch (task) {
    'ico' => LucideIcons.rocket,
    'buildTemple' => LucideIcons.blocks,
    _ => LucideIcons.gift,
  };
  return Icon(iconData, size: 16, color: color);
}

/// 生成托管卡片上的紧凑摘要文案
///
/// [task] 任务类型
/// [settings] 任务配置字典
/// [includeTemple] 是否在摘要中包含圣殿数量说明
/// [charityOnly] 是否为公益账号模式
String botTaskSummary(
  BotTask task,
  Map<String, Object?> settings, {
  required bool includeTemple,
  required bool charityOnly,
}) {
  if (task == BotTask.rewards) {
    final parts = <String>[];
    if (settings['dailyState'] == true) {
      parts.add('领取签到奖励');
    }
    if (settings['bonusState'] == true) {
      final day = settings['bonusDay'] as int? ?? 6;
      final dayText =
          day >= 0 && day < botWeekdayLabels.length ? botWeekdayLabels[day] : '';
      parts.add('每周分红 · $dayText');
    }
    if (!charityOnly && settings['scratchState'] == true) {
      final count = settings['scratchCount'] as int?;
      parts.add(count == null ? '刮刮乐 · 待确认购买次数' : '刮刮乐 · 每日 $count 次');
    }
    return parts.join('\n');
  }
  if (task == BotTask.buildTemple) {
    final fridayOnly = settings['fridayOnly'] == true;
    final buildFirst = settings['buildFirst'] == true;
    final schedule = fridayOnly ? '周五献祭' : '每日献祭 · 周六暂停';
    return buildFirst ? '$schedule · 先建一级圣殿' : schedule;
  }
  if (task == BotTask.stardust) {
    return '每周六执行';
  }
  if (task == BotTask.ico) {
    final mode = settings['mode'] as String? ?? 'off';
    final amountCents = settings['amountCents'] as int? ?? botIcoMinCents;
    if (mode == 'anti') {
      return '紧急抢救 · 每次 ${botFormatCents(botIcoMinCents)}';
    }
    if (mode == 'regular') {
      return '全量参与 · 每次 ${botFormatCents(amountCents)}';
    }
    return '';
  }

  final parts = <String>[];
  if (task == BotTask.guidepost && settings['targetMode'] == 'collection') {
    parts.add('补全图鉴');
    if (settings['skipST3'] == true) {
      parts.add('跳过 ST3');
    }
  }
  final automatic = settings['automatic'] == true;
  final temples = (settings['temples'] as List? ?? const []).cast<String>();
  if (includeTemple) {
    parts.add(automatic ? '自动选择圣殿' : '指定 ${temples.length} 个圣殿');
  }
  final count = settings['count'] as int? ?? 1;
  parts.add('每日 $count 次');
  if (task == BotTask.fisheye) {
    parts.add('每周六暂停');
  }
  if (automatic && settings['excludeOvercharged'] == true) {
    parts.add('不使用超冲圣殿');
  }
  if (automatic && settings['requireRefined'] == true) {
    parts.add('仅精炼 ≥ 10');
  }
  final skipMode = settings['skipMode'] as String? ?? 'assets';
  final skipValue = settings['skipValue'] as int? ?? 250;
  parts.add(
    skipMode == 'assets'
        ? '使用后资产 ≤ ${botFormatExactInt(skipValue)} 时跳过'
        : '使用后损坏 ≥ ${botFormatExactInt(skipValue)} 时跳过',
  );
  if (automatic) {
    final listMode = settings['listMode'] as String? ?? 'blacklist';
    final whitelist = (settings['whitelist'] as List? ?? const []);
    final blacklist = (settings['blacklist'] as List? ?? const []);
    if (listMode == 'whitelist') {
      parts.add(
        whitelist.isNotEmpty
            ? '仅使用白名单 ${whitelist.length} 个圣殿'
            : '白名单为空，暂不执行',
      );
    } else if (blacklist.isNotEmpty) {
      parts.add('排除 ${blacklist.length} 个圣殿');
    }
  }
  return parts.join(' · ');
}
