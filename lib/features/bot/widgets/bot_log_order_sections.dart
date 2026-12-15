import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/features/bot/model/bot_records.dart';

import 'bot_log_parts.dart';
import 'bot_ui_tokens.dart';

/// 自动建塔献祭日志摘要及明细区
class BotBuildTempleLogSection extends StatelessWidget {
  /// 创建自动建塔献祭日志摘要及明细区
  ///
  /// [key] Flutter 组件标识
  /// [record] 单条托管记录
  /// [result] 献祭订单结果
  /// [fallback] 无订单明细时的兜底摘要
  /// [expanded] 明细是否已展开
  /// [onToggleExpanded] 切换明细展开状态的回调
  /// [buildCharacter] 日志角色构建器
  const BotBuildTempleLogSection({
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

  /// 献祭订单结果
  final BotOrderResult result;

  /// 无订单明细时的兜底摘要
  final String fallback;

  /// 明细是否已展开
  final bool expanded;

  /// 切换明细展开状态的回调
  final VoidCallback onToggleExpanded;

  /// 日志角色构建器
  final BotLogCharacterBuilder buildCharacter;

  /// 构建自动建塔献祭日志摘要及明细区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final orders = result.orders;
    if (orders.isEmpty) {
      return Text(
        fallback,
        style: TextStyle(
          color: colorScheme.onSurfaceVariant,
          fontSize: 13,
          height: 1.45,
        ),
      );
    }

    var succeeded = 0;
    var failed = 0;
    var unknown = 0;
    var confirmedShares = BigInt.zero;
    var confirmedRefundCents = BigInt.zero;
    var totalDrops = BigInt.zero;
    for (final order in orders) {
      if (order.status == BotRecordStatus.succeeded) {
        succeeded += 1;
        confirmedShares += BigInt.tryParse(order.shares ?? '0') ?? BigInt.zero;
        if (order.amountCents != null) {
          confirmedRefundCents += BigInt.from(order.amountCents!);
        }
      } else if (order.status == BotRecordStatus.failed) {
        failed += 1;
      } else {
        unknown += 1;
      }
      for (final item in order.items) {
        totalDrops += BigInt.from(item.count);
      }
    }

    final issue = botLogIssue(
      record,
      operationMessages: orders
          .where((order) => order.status != BotRecordStatus.succeeded)
          .map((order) => order.message),
    );
    final singleFailureInSummary =
        orders.length == 1 &&
        orders.first.message.trim().isNotEmpty &&
        orders.first.message.trim() == issue;

    String summary;
    if (succeeded == orders.length) {
      final parts = <String>[
        '已完成 $succeeded 笔献祭，共献祭 ${botFormatIntegerString(confirmedShares.toString())} 股',
        if (confirmedRefundCents > BigInt.zero)
          '返还 ${botFormatBigIntCents(confirmedRefundCents)}',
        if (totalDrops > BigInt.zero)
          '获得 ${botFormatIntegerString(totalDrops.toString())} 件道具',
      ];
      summary = parts.join('，');
    } else if (succeeded > 0) {
      final tail = <String>[
        if (unknown > 0) '$unknown 笔结果未确认',
        if (failed > 0) '$failed 笔未完成',
      ];
      summary =
          '已完成 $succeeded／${orders.length} 笔献祭，已献祭 ${botFormatIntegerString(confirmedShares.toString())} 股${tail.isEmpty ? '' : '，${tail.join('，')}'}';
    } else if (orders.length == 1) {
      final only = orders.first;
      summary = issue.isNotEmpty
          ? issue
          : (only.status == BotRecordStatus.failed ? '献祭未完成' : '献祭结果未确认');
    } else {
      final tail = <String>[
        if (unknown > 0) '$unknown 笔结果未确认',
        if (failed > 0) '$failed 笔未完成',
      ];
      summary =
          '0／${orders.length} 笔献祭完成${tail.isEmpty ? '' : '，${tail.join('，')}'}';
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

  /// 构建单笔献祭明细
  ///
  /// [context] 当前组件树上下文
  /// [order] 单笔献祭记录
  /// [singleFailureInSummary] 摘要是否已展示单笔失败原文
  Widget _buildOrderItem(
    BuildContext context,
    BotOrderRecord order,
    bool singleFailureInSummary,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final sharesText = botFormatIntegerString(order.shares ?? '0');

    return Wrap(
      spacing: 6,
      runSpacing: 5,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        buildCharacter(order.character),
        Text(
          order.mode == 'repair' ? '补塔' : '建塔',
          style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
        ),
        if (order.status == BotRecordStatus.succeeded)
          Text(
            '已献祭 $sharesText 股',
            style: TextStyle(
              color: palette.warningForeground,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          )
        else
          Text(
            '计划献祭 $sharesText 股',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        if (order.amountCents != null)
          Text(
            '返还 ${botFormatCents(order.amountCents!)}',
            style: TextStyle(
              color: order.status == BotRecordStatus.succeeded
                  ? palette.successForeground
                  : colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: order.status == BotRecordStatus.succeeded
                  ? FontWeight.w700
                  : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        for (final drop in order.items) _buildDropTag(context, drop),
        if (order.status != BotRecordStatus.succeeded)
          Text(
            singleFailureInSummary
                ? (order.status == BotRecordStatus.failed ? '献祭未完成' : '献祭结果未确认')
                : (order.message.isNotEmpty
                      ? order.message
                      : (order.status == BotRecordStatus.failed
                            ? '献祭未完成'
                            : '献祭结果未确认')),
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

  /// 构建献祭掉落道具标签，超长名称或数量自动换行
  ///
  /// [context] 当前组件树上下文
  /// [drop] 掉落道具名称和数量
  Widget _buildDropTag(BuildContext context, ({String name, int count}) drop) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final dropName = drop.name.trim();
    final asset = botDropAssetPaths[dropName];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (asset != null)
          ClipOval(
            child: Image.asset(
              asset,
              width: 15,
              height: 15,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Icon(
                LucideIcons.packageOpen,
                size: 14,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          Icon(
            LucideIcons.packageOpen,
            size: 14,
            color: colorScheme.onSurfaceVariant,
          ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            '获得 ${dropName.isEmpty ? '道具' : dropName} ×${Formatters.groupedNumber(drop.count)}',
            style: TextStyle(
              color: palette.successForeground,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

/// 星光碎片充能日志摘要及明细区
class BotStardustLogSection extends StatelessWidget {
  /// 创建星光碎片充能日志摘要及明细区
  ///
  /// [key] Flutter 组件标识
  /// [record] 单条托管记录
  /// [result] 星光碎片订单结果
  /// [fallback] 无订单明细时的兜底摘要
  /// [expanded] 明细是否已展开
  /// [onToggleExpanded] 切换明细展开状态的回调
  /// [buildCharacter] 日志角色构建器
  const BotStardustLogSection({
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

  /// 星光碎片订单结果
  final BotOrderResult result;

  /// 无订单明细时的兜底摘要
  final String fallback;

  /// 明细是否已展开
  final bool expanded;

  /// 切换明细展开状态的回调
  final VoidCallback onToggleExpanded;

  /// 日志角色构建器
  final BotLogCharacterBuilder buildCharacter;

  /// 构建星光碎片充能日志摘要及明细区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final orders = result.orders;
    if (orders.isEmpty) {
      return Text(
        fallback,
        style: TextStyle(
          color: colorScheme.onSurfaceVariant,
          fontSize: 13,
          height: 1.45,
        ),
      );
    }

    final succeeded = orders
        .where((o) => o.status == BotRecordStatus.succeeded)
        .length;
    final issue = botLogIssue(
      record,
      operationMessages: orders
          .where((order) => order.status != BotRecordStatus.succeeded)
          .map((order) => order.message),
    );
    final parts = <String>[
      succeeded == orders.length
          ? '已完成 $succeeded 笔充能'
          : '已完成 $succeeded／${orders.length} 笔充能',
      if (issue.isNotEmpty)
        issue
      else ...[
        if (record.reason == 'unconfirmed') '充能结果暂无法确认，本轮已停止',
        if (record.reason == 'interrupted') '本轮部分操作未完成',
        if (record.reason == 'inventory_empty') '星光碎片已用完',
      ],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          parts.join('，'),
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
                _buildOrderItem(context, orders[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// 构建单笔星光碎片充能明细
  ///
  /// [context] 当前组件树上下文
  /// [order] 单笔充能记录
  Widget _buildOrderItem(BuildContext context, BotOrderRecord order) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            buildCharacter(order.character),
            Text(
              '→',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            if (order.target != null)
              buildCharacter(order.target!, isTemple: true),
            Text(
              order.status.label,
              style: TextStyle(
                color: botLogStatusForeground(colorScheme, order.status),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '提交 ${botFormatIntegerString(order.shares ?? '0')} 股 · 流通 ${Formatters.groupedNumber(order.circulation ?? 0)}',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 11,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        if (order.message.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            order.message,
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ],
    );
  }
}
