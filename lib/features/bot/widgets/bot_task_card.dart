import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/features/bot/model/bot_task_config.dart';

import 'bot_lookup_service.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_ui_tokens.dart';

/// 配置页中的单张托管任务卡片，支持整卡长按拖动排序、配置、单任务日志和移除
class BotTaskCard extends StatelessWidget {
  /// 创建托管任务卡片
  ///
  /// [key] Flutter 组件标识
  /// [task] 托管任务类型
  /// [settings] 当前草稿中该任务的设置字典
  /// [configured] 当前草稿是否与已保存基线一致
  /// [needsCompletion] 当前修改是否缺少保存所需的有效设置
  /// [needsConfirmation] 刮刮乐是否处于待确认次数状态
  /// [charityOnly] 是否为公益账号模式
  /// [disabled] 是否禁用编辑操作
  /// [lookup] 小圣杯查询服务
  /// [onConfigure] 点击配置按钮的回调
  /// [onOpenLogs] 点击单任务日志按钮的回调
  /// [onRemove] 点击移除按钮的回调
  /// [onOpenCharacter] 点击角色胶囊跳转角色详情的回调
  const BotTaskCard({
    super.key,
    required this.task,
    required this.settings,
    required this.configured,
    required this.needsCompletion,
    required this.needsConfirmation,
    required this.charityOnly,
    required this.disabled,
    required this.lookup,
    required this.onConfigure,
    required this.onOpenLogs,
    required this.onRemove,
    required this.onOpenCharacter,
  });

  /// 托管任务类型
  final BotTask task;

  /// 当前草稿中该任务的设置字典
  final Map<String, Object?> settings;

  /// 当前草稿是否与已保存基线一致
  final bool configured;

  /// 当前修改是否缺少保存所需的有效设置
  final bool needsCompletion;

  /// 刮刮乐是否处于待确认次数状态
  final bool needsConfirmation;

  /// 是否为公益账号模式
  final bool charityOnly;

  /// 是否禁用编辑操作
  final bool disabled;

  /// 小圣杯查询服务
  final BotLookupService lookup;

  /// 点击配置按钮的回调
  final VoidCallback onConfigure;

  /// 点击单任务日志按钮的回调
  final VoidCallback onOpenLogs;

  /// 点击移除按钮的回调
  final VoidCallback onRemove;

  /// 点击角色胶囊跳转角色详情的回调
  final void Function(String characterId, String name, String avatarUrl)
  onOpenCharacter;

  /// 构建托管任务卡片
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    final manualTemples = _manualTemples();
    final templeLabel = task == BotTask.stardust ? '充能圣殿' : '消耗圣殿';
    final summary = botTaskSummary(
      task,
      settings,
      includeTemple: manualTemples.isEmpty,
      charityOnly: charityOnly,
    );
    final statusLabel = switch ((needsCompletion, needsConfirmation, configured)) {
      (true, _, _) => '待补齐',
      (_, true, _) => '待确认',
      (_, _, true) => '已配置',
      _ => '待保存',
    };
    final statusTone = needsCompletion || needsConfirmation || !configured
        ? BotChipTone.warning
        : BotChipTone.success;

    return BotSurfaceCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              botTaskIconWidget(
                task,
                size: 36,
                radius: 10,
                color: colorScheme.onSurfaceVariant,
                backgroundColor: palette.subtleSurface,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  botTaskDisplayName(task),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              BotStatusChip(label: statusLabel, tone: statusTone),
            ],
          ),
          if (manualTemples.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildTemplePreview(context, templeLabel, manualTemples),
          ],
          if (_hasTargetPreview()) ...[
            const SizedBox(height: 10),
            _buildTargetPreview(context),
          ],
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              summary,
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ],
          if (!charityOnly && task == BotTask.ico) ...[
            const SizedBox(height: 10),
            _buildIcoTargetPreview(context),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              BotActionButton(
                icon: LucideIcons.settings2,
                variant: BotButtonVariant.secondary,
                compact: true,
                onPressed: disabled ? null : onConfigure,
              ),
              const SizedBox(width: 8),
              BotActionButton(
                icon: LucideIcons.scrollText,
                variant: BotButtonVariant.ghost,
                compact: true,
                onPressed: onOpenLogs,
              ),
              const Spacer(),
              _CompactRemoveButton(
                disabled: disabled,
                onPressed: onRemove,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 提取需要展示胶囊预览的手动指定圣殿 ID 列表
  List<String> _manualTemples() {
    if (task == BotTask.stardust) {
      return (settings['temples'] as List? ?? const []).cast<String>();
    }
    if ((task == BotTask.chaos ||
            task == BotTask.guidepost ||
            task == BotTask.fisheye) &&
        settings['automatic'] != true) {
      return (settings['temples'] as List? ?? const []).cast<String>();
    }
    return const [];
  }

  /// 判断卡片是否需要展示目标角色预览
  bool _hasTargetPreview() {
    if (task == BotTask.guidepost) {
      return settings['targetMode'] == 'targets';
    }
    return task == BotTask.fisheye || task == BotTask.buildTemple;
  }

  /// 展示部分指定圣殿，并标注其余圣殿的数量
  ///
  /// [context] 当前组件树上下文
  /// [label] 区块小标题
  /// [ids] 圣殿角色 ID 列表
  Widget _buildTemplePreview(
    BuildContext context,
    String label,
    List<String> ids,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final shown = ids.take(2).toList(growable: false);
    final remaining = ids.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 11),
        ),
        const SizedBox(height: 5),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final id in shown) _templeChip(id),
            if (remaining > 0)
              BotStatusChip(
                label: '+$remaining',
                minHeight: BotCharacterChip.minHeight,
                borderRadius: BotCharacterChip.templeBorderRadius,
              ),
          ],
        ),
      ],
    );
  }

  /// 构建单个圣殿预览胶囊
  ///
  /// [id] 圣殿角色 ID 字符串
  Widget _templeChip(String id) {
    final parsed = int.tryParse(id);
    final temple = parsed == null ? null : lookup.cachedTemple(parsed);
    final failed = parsed != null && lookup.isTempleFailed(parsed);
    final unowned =
        parsed != null && lookup.hasTempleCache(parsed) && temple == null;
    final name = temple?.name ?? '';
    final avatar = temple?.avatar ?? '';

    return BotCharacterChip(
      characterId: id,
      name: name,
      templeCoverUrl: temple?.cover ?? '',
      badgeLabel: failed ? '读取失败' : (unowned ? '未持有' : null),
      badgeTone: failed ? BotChipTone.danger : BotChipTone.warning,
      onTap: () => onOpenCharacter(id, name, avatar),
    );
  }

  /// 展示部分目标角色，并标注其余角色的数量
  ///
  /// [context] 当前组件树上下文
  Widget _buildTargetPreview(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final rawTargets = settings['targets'] as List? ?? const [];
    if (rawTargets.isEmpty) {
      return const SizedBox.shrink();
    }
    final isFisheye = task == BotTask.fisheye;
    final repair = settings['repair'] == true;
    final shown = rawTargets.take(2).toList(growable: false);
    final remaining = rawTargets.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '目标角色',
          style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 11),
        ),
        const SizedBox(height: 5),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final raw in shown) _targetChip(raw, isFisheye, repair),
            if (remaining > 0)
              BotStatusChip(
                label: '+$remaining',
                minHeight: BotCharacterChip.minHeight,
              ),
          ],
        ),
      ],
    );
  }

  /// 构建单个目标角色预览胶囊
  ///
  /// [raw] 原始目标字符串或规则字典
  /// [isFisheye] 是否为鲤鱼之眼任务
  /// [repair] 自动建塔是否开启补塔
  Widget _targetChip(Object raw, bool isFisheye, bool repair) {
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
      if (task == BotTask.guidepost &&
          info.userAmount != null &&
          info.sacrifices != null) {
        reached = botGuidepostTargetReached(
          rule: raw,
          userAmount: info.userAmount!,
          sacrifices: info.sacrifices!,
        );
      } else if (task == BotTask.buildTemple && info.sacrifices != null) {
        reached = botBuildTempleTargetReached(
          target: raw,
          sacrifices: info.sacrifices!,
          repair: repair,
          templeAssets: temple?.assets.round(),
        );
      }
    }

    final (badgeLabel, badgeTone) = switch (info?.state) {
      BotCharacterState.ico => ('ICO', BotChipTone.accent),
      BotCharacterState.initial => ('未上市', BotChipTone.neutral),
      BotCharacterState.failed => ('读取失败', BotChipTone.danger),
      _ => (null, BotChipTone.neutral),
    };

    final name = info?.name ?? '';
    final avatar = info?.avatarUrl ?? '';
    return BotCharacterChip(
      characterId: id,
      name: name,
      avatarUrl: avatar,
      reached: reached,
      badgeLabel: badgeLabel,
      badgeTone: badgeTone,
      onTap: () => onOpenCharacter(id, name, avatar),
    );
  }

  /// 构建 ICO 自动注资角色预览胶囊
  ///
  /// [context] 当前组件树上下文
  Widget _buildIcoTargetPreview(BuildContext context) {
    final targets = (settings['targets'] as List? ?? const [])
        .whereType<Map<String, Object?>>()
        .toList(growable: false);
    if (targets.isEmpty) {
      return const SizedBox.shrink();
    }
    final colorScheme = Theme.of(context).colorScheme;
    final shown = targets.take(2).toList(growable: false);
    final hidden = targets.skip(2).toList(growable: false);
    final endedHidden = hidden.where((t) {
      final icoId = t['icoId'] as int?;
      return icoId != null &&
          lookup.cachedIcoTarget(icoId)?.status == BotIcoTargetStatus.ended;
    }).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '自动注资',
          style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 11),
        ),
        const SizedBox(height: 5),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final target in shown) _icoChip(target),
            if (hidden.isNotEmpty)
              BotStatusChip(
                label: endedHidden > 0
                    ? '+${hidden.length} · $endedHidden 个已结束'
                    : '+${hidden.length}',
                minHeight: BotCharacterChip.minHeight,
              ),
          ],
        ),
      ],
    );
  }

  /// 构建单个 ICO 自动注资角色胶囊
  ///
  /// [target] 自动注资目标字典
  Widget _icoChip(Map<String, Object?> target) {
    final icoId = target['icoId'] as int;
    final charId = '${target['characterId']}';
    final info = lookup.cachedIcoTarget(icoId);
    final (badge, tone) = switch (info?.status) {
      BotIcoTargetStatus.ended => ('已结束', BotChipTone.neutral),
      BotIcoTargetStatus.unavailable => ('状态暂不可查', BotChipTone.warning),
      _ => (null, BotChipTone.neutral),
    };
    final name = info?.name ?? '';
    final avatar = info?.avatarUrl ?? '';
    return BotCharacterChip(
      characterId: charId,
      name: name,
      avatarUrl: avatar,
      badgeLabel: badge,
      badgeTone: tone,
      onTap: () => onOpenCharacter(charId, name, avatar),
    );
  }
}

/// 卡片右下角紧凑移除按钮
class _CompactRemoveButton extends StatelessWidget {
  /// 创建紧凑移除按钮
  ///
  /// [disabled] 是否禁用
  /// [onPressed] 点击回调
  const _CompactRemoveButton({
    required this.disabled,
    required this.onPressed,
  });

  final bool disabled;
  final VoidCallback onPressed;

  /// 构建紧凑移除按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    return Opacity(
      opacity: disabled ? 0.45 : 1,
      child: Material(
        color: Colors.transparent,
        shape: CircleBorder(
          side: BorderSide(color: palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: disabled ? null : onPressed,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(
              LucideIcons.x,
              size: 16,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
