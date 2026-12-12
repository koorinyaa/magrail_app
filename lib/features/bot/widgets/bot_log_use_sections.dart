import 'package:flutter/material.dart';
import 'package:magrail_app/features/bot/model/bot_records.dart';

import 'bot_log_parts.dart';
import 'bot_ui_tokens.dart';

/// 混沌魔方、虚空道标与鲤鱼之眼日志摘要及明细区
class BotMagicLogSection extends StatelessWidget {
  /// 创建魔法道具日志摘要及明细区
  ///
  /// [key] Flutter 组件标识
  /// [record] 单条托管记录
  /// [result] 道具执行结构化结果
  /// [expanded] 明细是否已展开
  /// [onToggleExpanded] 切换明细展开状态的回调
  /// [buildCharacter] 日志角色构建器
  const BotMagicLogSection({
    super.key,
    required this.record,
    required this.result,
    required this.expanded,
    required this.onToggleExpanded,
    required this.buildCharacter,
  });

  /// 单条托管记录
  final BotRecord record;

  /// 道具执行结构化结果
  final BotUseResult result;

  /// 明细是否已展开
  final bool expanded;

  /// 切换明细展开状态的回调
  final VoidCallback onToggleExpanded;

  /// 日志角色构建器
  final BotLogCharacterBuilder buildCharacter;

  /// 解析道具任务未满次数时的业务说明，保留虚空道标补全图鉴语义
  String _explanation() {
    final reason = record.reason ?? '';
    if (reason == 'targets_reached' && result.targetMode == 'collection') {
      return '暂无待补全的角色';
    }
    if (reason == 'unavailable' && result.targetMode == 'collection') {
      return '暂无符合条件的角色或可用圣殿';
    }
    if (reason == 'unavailable' && record.task != 'chaos') {
      return '没有符合条件的目标与消耗圣殿';
    }
    return switch (reason) {
      'unavailable' => '没有符合条件的消耗圣殿',
      'targets_reached' => '所有目标已达到停止条件',
      'not_sent' => '未执行，请检查授权和任务设置，或稍后查看圣殿',
      'rejected' => '使用未完成，已停止当天后续使用',
      'settings_changed' => '设置已更改，原使用安排已取消',
      'expired' => '已过当日执行时间，未补用',
      _ => '已停止当天后续使用',
    };
  }

  /// 构建魔法道具日志摘要及明细区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final failureMessage = botFirstFailureMessage(record.failures);
    final summaryTail = failureMessage.isNotEmpty
        ? '，$failureMessage'
        : (result.completedCount < result.requestedCount
              ? '，${_explanation()}'
              : '');

    final pendingTargets = <String, BotRecordCharacter>{};
    for (final use in result.uses) {
      final target = use.target;
      if (target != null &&
          !result.rewards.any((item) => item.character.id == target.id)) {
        pendingTargets[target.id] = target;
      }
    }

    final consumed =
        <
          String,
          ({
            BotRecordCharacter character,
            BigInt cost,
            int failed,
            int unknown,
          })
        >{};
    for (final use in result.uses) {
      final prev =
          consumed[use.character.id] ??
          (
            character: use.character,
            cost: BigInt.zero,
            failed: 0,
            unknown: 0,
          );
      var cost = prev.cost;
      var failed = prev.failed;
      var unknown = prev.unknown;
      if (use.status == BotRecordStatus.succeeded && use.cost != null) {
        cost += BigInt.from(use.cost!);
      } else if (use.status == BotRecordStatus.unknown) {
        unknown += 1;
      } else if (use.status == BotRecordStatus.failed) {
        failed += 1;
      }
      consumed[use.character.id] = (
        character: prev.character,
        cost: cost,
        failed: failed,
        unknown: unknown,
      );
    }

    final consumedList = consumed.values.toList(growable: false);
    final combinedRewards = combineBotRecordRewards(result.rewards);
    final useTexts = [
      for (final use in result.uses)
        if (use.text.trim().isNotEmpty) use,
    ];
    final detailRows = <Widget>[
      for (final item in consumedList)
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              buildCharacter(item.character, isTemple: true),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (item.cost > BigInt.zero)
                    Text(
                      '消耗固定资产 ${botFormatIntegerString(item.cost.toString())} 点',
                      style: TextStyle(
                        color: palette.warningForeground,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  if (item.unknown > 0)
                    Text(
                      '结果未知${item.unknown > 1 ? ' ×${item.unknown}' : ''}',
                      style: TextStyle(
                        color: palette.warningForeground,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  if (item.failed > 0)
                    Text(
                      '未完成${item.failed > 1 ? ' ×${item.failed}' : ''}',
                      style: TextStyle(
                        color: palette.dangerForeground,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      for (final reward in combinedRewards)
        _CharacterRewardLine(
          reward: reward,
          buildCharacter: buildCharacter,
        ),
      for (final target in pendingTargets.values)
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              buildCharacter(target),
              Text(
                '目标',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      for (final use in useTexts)
        Text(
          use.text,
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      if (record.failures.isNotEmpty)
        BotLogFailureList(failures: record.failures),
    ];

    final detailCount =
        consumedList.length +
        combinedRewards.length +
        pendingTargets.length +
        useTexts.length +
        record.failures.length;
    final partialRewardNotice =
        !result.rewardsComplete &&
        result.unknownCount == 0 &&
        result.completedCount > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '已完成 ${result.completedCount}／${result.requestedCount} 次使用$summaryTail',
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        if (result.unknownCount > 0) ...[
          const SizedBox(height: 3),
          Text(
            '${result.unknownCount} 次使用结果暂无法确认，已停止当天后续使用',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
        if (detailCount > 0)
          BotLogDetailDisclosure(
            count: detailCount,
            expanded: expanded,
            onToggle: onToggleExpanded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (partialRewardNotice) ...[
                  Text(
                    '部分奖励明细暂无法确认，以下仅展示已确认的奖励',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                for (var i = 0; i < detailRows.length; i += 1) ...[
                  if (i > 0)
                    Divider(height: 12, thickness: 1, color: palette.border),
                  detailRows[i],
                ],
              ],
            ),
          )
        else if (partialRewardNotice) ...[
          const SizedBox(height: 4),
          Text(
            '部分奖励明细暂无法确认，以下仅展示已确认的奖励',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}

/// 环保刮刮乐日志摘要及明细区
class BotScratchLogSection extends StatelessWidget {
  /// 创建环保刮刮乐日志摘要及明细区
  ///
  /// [key] Flutter 组件标识
  /// [record] 单条托管记录
  /// [result] 刮刮乐执行结构化结果
  /// [expanded] 明细是否已展开
  /// [onToggleExpanded] 切换明细展开状态的回调
  /// [buildCharacter] 日志角色构建器
  const BotScratchLogSection({
    super.key,
    required this.record,
    required this.result,
    required this.expanded,
    required this.onToggleExpanded,
    required this.buildCharacter,
  });

  /// 单条托管记录
  final BotRecord record;

  /// 刮刮乐执行结构化结果
  final BotUseResult result;

  /// 明细是否已展开
  final bool expanded;

  /// 切换明细展开状态的回调
  final VoidCallback onToggleExpanded;

  /// 日志角色构建器
  final BotLogCharacterBuilder buildCharacter;

  /// 解析刮刮乐未买满时的业务说明
  String _explanation() {
    return switch (record.reason) {
      'rejected' => '购买未完成，已停止当天后续购买',
      'not_sent' => '尚未购买，请检查授权和任务设置',
      'expired' => '已过当日购买时间，未补买',
      'settings_changed' => '设置已更改，原购买安排已取消',
      _ => '已停止当天后续购买',
    };
  }

  /// 构建刮刮乐日志摘要及明细区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final failureMessage = botFirstFailureMessage(record.failures);
    final combinedRewards = combineBotRecordRewards(result.rewards);
    final detailCount = combinedRewards.length + record.failures.length;
    final partialRewardNotice =
        !result.rewardsComplete &&
        result.unknownCount == 0 &&
        result.completedCount > 0;

    final summaryTail = failureMessage.isNotEmpty
        ? '，$failureMessage'
        : (result.completedCount < result.requestedCount
              ? '，${_explanation()}'
              : (combinedRewards.isNotEmpty
                    ? '，获得 ${combinedRewards.length} 个角色的股份'
                    : ''));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '已完成 ${result.completedCount}／${result.requestedCount} 次购买$summaryTail',
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        if (result.unknownCount > 0) ...[
          const SizedBox(height: 3),
          Text(
            '${result.unknownCount} 次购买结果暂无法确认，已停止当天后续购买',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
        if (detailCount > 0)
          BotLogDetailDisclosure(
            count: detailCount,
            expanded: expanded,
            onToggle: onToggleExpanded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (partialRewardNotice) ...[
                  Text(
                    '部分奖励明细暂无法确认，以下仅展示已确认的奖励',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                for (var i = 0; i < combinedRewards.length; i += 1) ...[
                  if (i > 0)
                    Divider(height: 12, thickness: 1, color: palette.border),
                  _CharacterRewardLine(
                    reward: combinedRewards[i],
                    buildCharacter: buildCharacter,
                  ),
                ],
                if (record.failures.isNotEmpty) ...[
                  if (combinedRewards.isNotEmpty)
                    Divider(height: 12, thickness: 1, color: palette.border),
                  BotLogFailureList(failures: record.failures),
                ],
              ],
            ),
          )
        else if (partialRewardNotice) ...[
          const SizedBox(height: 4),
          Text(
            '部分奖励明细暂无法确认，以下仅展示已确认的奖励',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}

/// 单条合并后的角色股份奖励行，超长股数自动换行不溢出
class _CharacterRewardLine extends StatelessWidget {
  /// 创建角色股份奖励行
  ///
  /// [reward] 合并后的单角色股份奖励
  /// [buildCharacter] 日志角色构建器
  const _CharacterRewardLine({
    required this.reward,
    required this.buildCharacter,
  });

  /// 合并后的单角色股份奖励
  final BotCombinedReward reward;

  /// 日志角色构建器
  final BotLogCharacterBuilder buildCharacter;

  /// 构建角色股份奖励行
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final palette = BotPalette(Theme.of(context).colorScheme);

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          buildCharacter(reward.character),
          Text(
            '获得 ${botFormatIntegerString(reward.amount)} 股',
            style: TextStyle(
              color: palette.successForeground,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
