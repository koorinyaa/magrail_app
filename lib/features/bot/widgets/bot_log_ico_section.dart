import 'package:flutter/material.dart';
import 'package:magrail_app/features/bot/model/bot_records.dart';

import 'bot_log_parts.dart';
import 'bot_ui_tokens.dart';

/// ICO 注资日志摘要及明细区
class BotIcoLogSection extends StatelessWidget {
  /// 创建 ICO 注资日志摘要及明细区
  ///
  /// [key] Flutter 组件标识
  /// [record] 单条托管记录
  /// [result] ICO 订单结果
  /// [fallback] 无订单明细时的兜底摘要
  /// [expanded] 明细是否已展开
  /// [onToggleExpanded] 切换明细展开状态的回调
  /// [buildCharacter] 日志角色构建器
  const BotIcoLogSection({
    super.key,
    required this.record,
    required this.result,
    required this.fallback,
    required this.expanded,
    required this.onToggleExpanded,
    required this.buildCharacter,
  });

  /// 单条托管记录
  final BotRecord record;

  /// ICO 订单结果
  final BotOrderResult result;

  /// 无订单明细时的兜底摘要
  final String fallback;

  /// 明细是否已展开
  final bool expanded;

  /// 切换明细展开状态的回调
  final VoidCallback onToggleExpanded;

  /// 日志角色构建器
  final BotLogCharacterBuilder buildCharacter;

  /// 构建 ICO 注资日志摘要及明细区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final orders = result.orders;
    final issue = botLogIssue(
      record,
      operationMessages: [
        for (final order in orders)
          if (order.status != BotRecordStatus.succeeded &&
              order.status != BotRecordStatus.skipped)
            order.message,
        if (result.diagnostic case final diagnostic?) diagnostic.message,
      ],
    );
    if (orders.isEmpty) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (result.diagnostic?.character case final character?)
            buildCharacter(character),
          Text(
            issue.isEmpty ? fallback : issue,
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      );
    }

    if (orders.length == 1 && orders.first.status == BotRecordStatus.skipped) {
      final order = orders.first;
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          buildCharacter(order.character),
          Text(
            '自动注资 · 目标 ICO ${order.targetLevel ?? '-'} 级，已达 ICO ${order.reachedLevel ?? '-'} 级，已达目标，无需注资',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      );
    }

    var succeeded = 0;
    var failed = 0;
    var unknown = 0;
    var skipped = 0;
    var confirmedCents = BigInt.zero;
    for (final order in orders) {
      switch (order.status) {
        case BotRecordStatus.succeeded:
          succeeded += 1;
          confirmedCents += BigInt.from(order.amountCents ?? 0);
        case BotRecordStatus.failed:
          failed += 1;
        case BotRecordStatus.unknown:
          unknown += 1;
        case BotRecordStatus.skipped:
        case BotRecordStatus.partial:
          skipped += 1;
      }
    }

    final singleFailureInSummary =
        orders.length == 1 &&
        orders.first.message.trim().isNotEmpty &&
        orders.first.message.trim() == issue;
    final formattedTotal = botFormatBigIntCents(confirmedCents);

    String summary;
    if (succeeded == orders.length) {
      summary = succeeded == 1
          ? '已完成 1 笔注资，投入 $formattedTotal'
          : '已完成 $succeeded 笔注资，共投入 $formattedTotal';
    } else if (succeeded > 0) {
      final tail = <String>[
        if (unknown > 0) '$unknown 笔结果暂无法确认',
        if (failed > 0) '$failed 笔未完成',
        if (skipped > 0) '$skipped 笔已达目标',
      ];
      summary =
          '已完成 $succeeded／${orders.length} 笔注资，已投入 $formattedTotal${tail.isEmpty ? '' : '，${tail.join('，')}'}';
    } else if (orders.length == 1) {
      final only = orders.first;
      summary = issue.isNotEmpty
          ? issue
          : (only.status == BotRecordStatus.failed ? '注资未完成' : '注资结果暂无法确认');
    } else {
      final tail = <String>[
        if (unknown > 0) '$unknown 笔结果暂无法确认',
        if (failed > 0) '$failed 笔未完成',
        if (skipped > 0) '$skipped 笔已达目标',
      ];
      summary =
          '0／${orders.length} 笔注资完成${tail.isEmpty ? '' : '，${tail.join('，')}'}';
    }
    if (orders.length > 1 && issue.isNotEmpty) summary = '$summary，$issue';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          summary,
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        BotLogDetailDisclosure(
          count: orders.length,
          expanded: expanded,
          onToggle: onToggleExpanded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < orders.length; i += 1) ...[
                if (i > 0)
                  Divider(height: 12, thickness: 1, color: palette.border),
                _buildOrderItem(context, orders[i], singleFailureInSummary),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// 构建单笔 ICO 注资明细
  ///
  /// [context] 当前组件树上下文
  /// [order] 单笔注资记录
  /// [singleFailureInSummary] 摘要是否已显示单笔失败原文
  Widget _buildOrderItem(
    BuildContext context,
    BotOrderRecord order,
    bool singleFailureInSummary,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final modeText = switch (order.mode) {
      'anti' => '紧急抢救 · 目标 ${order.fillTarget ?? '-'} 人',
      'target' => '自动注资 · 目标 ICO ${order.targetLevel ?? '-'} 级',
      _ => '全量参与',
    };

    return Wrap(
      spacing: 6,
      runSpacing: 5,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        buildCharacter(order.character),
        Text(
          modeText,
          style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
        ),
        if (order.status == BotRecordStatus.succeeded &&
            order.amountCents != null)
          Text(
            '已投入 ${botFormatCents(order.amountCents!)}',
            style: TextStyle(
              color: palette.warningForeground,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          )
        else if (order.status != BotRecordStatus.skipped &&
            order.amountCents != null)
          Text(
            '计划投入 ${botFormatCents(order.amountCents!)}',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        if (order.reachedLevel != null)
          Text(
            '已达 ICO ${order.reachedLevel} 级',
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
          ),
        if (order.status == BotRecordStatus.skipped)
          Text(
            '已达目标，无需注资',
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
          )
        else if (order.status != BotRecordStatus.succeeded)
          Text(
            singleFailureInSummary
                ? (order.status == BotRecordStatus.failed
                      ? '注资未完成'
                      : '注资结果暂无法确认')
                : (order.message.isNotEmpty
                      ? order.message
                      : (order.status == BotRecordStatus.failed
                            ? '注资未完成'
                            : '注资结果暂无法确认')),
            style: TextStyle(
              color: order.status == BotRecordStatus.failed
                  ? palette.dangerForeground
                  : palette.warningForeground,
              fontSize: 12,
            ),
          ),
      ],
    );
  }
}
