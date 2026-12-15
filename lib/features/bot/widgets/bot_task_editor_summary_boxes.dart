import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import 'bot_lookup_service.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_target_picker_sheet.dart';
import 'bot_ui_tokens.dart';

/// 任务编辑器中的圣殿选择摘要卡片，展示已选圣殿胶囊并打开排序抽屉
class BotTempleSummaryBox extends StatelessWidget {
  /// 创建圣殿选择摘要卡片
  ///
  /// [key] Flutter 组件标识
  /// [title] 区块标题
  /// [ids] 当前已选圣殿 ID 列表
  /// [lookup] 小圣杯查询服务
  /// [onConfigure] 点击配置按钮的回调
  const BotTempleSummaryBox({
    super.key,
    required this.title,
    required this.ids,
    required this.lookup,
    required this.onConfigure,
  });

  /// 区块标题
  final String title;

  /// 当前已选圣殿 ID 列表
  final List<String> ids;

  /// 小圣杯查询服务
  final BotLookupService lookup;

  /// 点击配置按钮的回调
  final VoidCallback onConfigure;

  /// 构建圣殿选择摘要卡片
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return BotSurfaceCard(
      padding: const EdgeInsets.all(12),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.galleryVerticalEnd,
                size: 16,
                color: colorScheme.onSurfaceVariant,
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
              Text(
                '${ids.length} / $botManualSelectionLimit',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 8),
              BotActionButton(
                label: '配置',
                icon: LucideIcons.settings2,
                variant: BotButtonVariant.secondary,
                compact: true,
                onPressed: onConfigure,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (ids.isEmpty)
            Text(
              '尚未添加$title',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final id in ids) _buildTempleChip(id)],
            ),
        ],
      ),
    );
  }

  /// 构建单个圣殿摘要胶囊
  ///
  /// [id] 圣殿角色 ID 字符串
  Widget _buildTempleChip(String id) {
    final parsed = int.tryParse(id);
    final temple = parsed == null ? null : lookup.cachedTemple(parsed);
    final failed = parsed != null && lookup.isTempleFailed(parsed);
    final unowned =
        parsed != null && lookup.hasTempleCache(parsed) && temple == null;
    return BotCharacterChip(
      characterId: id,
      name: temple?.name ?? '',
      templeCoverUrl: temple?.cover ?? '',
      badgeLabel: failed ? '读取失败' : (unowned ? '未持有' : null),
      badgeTone: failed ? BotChipTone.danger : BotChipTone.warning,
    );
  }
}

/// 任务编辑器中的目标角色选择摘要卡片，支持道标、鲤鱼与建塔目标展示
class BotTargetSummaryBox extends StatelessWidget {
  /// 创建目标角色选择摘要卡片
  ///
  /// [key] Flutter 组件标识
  /// [kind] 目标选择器类型
  /// [rawTargets] 已选目标列表
  /// [maxCount] 最大数量上限
  /// [lookup] 小圣杯查询服务
  /// [buildTempleRepair] 自动建塔是否开启补塔
  /// [onConfigure] 点击配置按钮的回调
  const BotTargetSummaryBox({
    super.key,
    required this.kind,
    required this.rawTargets,
    required this.maxCount,
    required this.lookup,
    this.buildTempleRepair = false,
    required this.onConfigure,
  });

  /// 目标选择器类型
  final BotTargetPickerKind kind;

  /// 已选目标列表
  final List<Object> rawTargets;

  /// 最大数量上限
  final int maxCount;

  /// 小圣杯查询服务
  final BotLookupService lookup;

  /// 自动建塔是否开启补塔
  final bool buildTempleRepair;

  /// 点击配置按钮的回调
  final VoidCallback onConfigure;

  /// 构建目标角色选择摘要卡片
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isFisheye = kind == BotTargetPickerKind.fisheye;

    return BotSurfaceCard(
      padding: const EdgeInsets.all(12),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.crosshair,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '目标角色',
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${rawTargets.length} / $maxCount',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 8),
              BotActionButton(
                label: '配置',
                icon: LucideIcons.settings2,
                variant: BotButtonVariant.secondary,
                compact: true,
                onPressed: onConfigure,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (rawTargets.isEmpty)
            Text(
              '尚未添加目标角色',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final raw in rawTargets)
                  _buildTargetChip(raw, isFisheye: isFisheye),
              ],
            ),
        ],
      ),
    );
  }

  /// 构建单个目标角色摘要胶囊
  ///
  /// [raw] 原始目标项
  /// [isFisheye] 是否为鲤鱼之眼任务
  Widget _buildTargetChip(Object raw, {required bool isFisheye}) {
    final id = raw is String ? raw : (raw as Map)['characterId'] as String;
    final parsed = int.tryParse(id);
    final info = parsed == null
        ? null
        : lookup.cachedCharacter(parsed, forFisheye: isFisheye);
    final temple = (parsed == null || isFisheye)
        ? null
        : lookup.cachedTemple(parsed);
    final templeFailed =
        parsed != null && !isFisheye && lookup.isTempleFailed(parsed);
    var reached = false;
    if (info != null &&
        info.state == BotCharacterState.trade &&
        !templeFailed &&
        raw is Map<String, Object?>) {
      if (kind == BotTargetPickerKind.guidepost &&
          info.userAmount != null &&
          info.sacrifices != null) {
        reached = botGuidepostTargetReached(
          rule: raw,
          userAmount: info.userAmount!,
          sacrifices: info.sacrifices!,
        );
      } else if (kind == BotTargetPickerKind.buildTemple &&
          info.sacrifices != null) {
        reached = botBuildTempleTargetReached(
          target: raw,
          sacrifices: info.sacrifices!,
          repair: buildTempleRepair,
          templeAssets: temple?.assets.round(),
        );
      }
    }
    final (badge, tone) = switch (info?.state) {
      BotCharacterState.ico => ('ICO', BotChipTone.accent),
      BotCharacterState.initial => ('未上市', BotChipTone.neutral),
      BotCharacterState.failed => ('读取失败', BotChipTone.danger),
      _ => (null, BotChipTone.neutral),
    };
    return BotCharacterChip(
      characterId: id,
      name: info?.name ?? '',
      avatarUrl: info?.avatarUrl ?? '',
      reached: reached,
      badgeLabel: badge,
      badgeTone: tone,
    );
  }
}

/// 单个 ICO 自动注资目标的摘要胶囊
class BotIcoSummaryChip extends StatelessWidget {
  /// 创建 ICO 自动注资摘要胶囊
  ///
  /// [key] Flutter 组件标识
  /// [target] 自动注资目标字典
  /// [lookup] 小圣杯查询服务
  const BotIcoSummaryChip({
    super.key,
    required this.target,
    required this.lookup,
  });

  /// 自动注资目标字典
  final Map<String, Object?> target;

  /// 小圣杯查询服务
  final BotLookupService lookup;

  /// 构建 ICO 自动注资摘要胶囊
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final icoId = target['icoId'] as int;
    final charId = '${target['characterId']}';
    final info = lookup.cachedIcoTarget(icoId);
    final (badge, tone) = switch (info?.status) {
      BotIcoTargetStatus.ended => ('已结束', BotChipTone.neutral),
      BotIcoTargetStatus.pendingReview => ('待核对', BotChipTone.warning),
      BotIcoTargetStatus.unavailable => ('状态暂不可查', BotChipTone.warning),
      _ => (null, BotChipTone.neutral),
    };
    return BotCharacterChip(
      characterId: charId,
      name: info?.name ?? '',
      avatarUrl: info?.avatarUrl ?? '',
      badgeLabel: badge,
      badgeTone: tone,
    );
  }
}
