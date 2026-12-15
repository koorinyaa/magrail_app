import 'package:flutter/material.dart';
import 'package:magrail_app/features/bot/model/bot_records.dart';

import 'bot_log_parts.dart';
import 'bot_primitives.dart';
import 'bot_ui_tokens.dart';

/// 对战尚有进度待核对时显示的说明
const _pendingMessage = '圣殿对战尚未结束，稍后继续核对';

/// 展示圣殿对战日志的执行进度、对局和结算
class BotDuelLogSection extends StatelessWidget {
  /// 创建圣殿对战日志内容
  ///
  /// [key] Flutter 组件标识
  /// [record] 单条托管记录
  /// [result] 对战结果
  /// [fallback] 缺少对战明细和原因时使用的任务摘要
  /// [expanded] 是否展开明细
  /// [onToggleExpanded] 切换明细的回调
  /// [buildCharacter] 奖励角色条目的构建方法
  const BotDuelLogSection({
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

  /// 对战结果
  final BotDuelResult result;

  /// 缺少对战明细和原因时使用的任务摘要
  final String fallback;

  /// 是否展开明细
  final bool expanded;

  /// 切换明细的回调
  final VoidCallback onToggleExpanded;

  /// 奖励角色条目的构建方法
  final BotLogCharacterBuilder buildCharacter;

  /// 构建对战摘要和可展开明细
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final palette = BotPalette(colors);
    final tickets = result.tickets;
    final rewards = combineBotRecordRewards([
      for (final ticket in tickets) ...ticket.rewards,
    ]);
    final events = result.events
        .map((event) => event.trim())
        .where((event) => event.isNotEmpty)
        .toList();
    final issue = botLogIssue(record);
    final summary = _summary(
      rewardCount: rewards.length,
      issue: issue,
      firstEvent: events.firstOrNull,
    );
    final pendingInSummary = tickets.isEmpty && issue.isEmpty && events.isEmpty;
    final detailEvents = tickets.isEmpty && issue.isEmpty && events.length == 1
        ? const <String>[]
        : events;
    final detailCount =
        tickets.length +
        rewards.length +
        detailEvents.length +
        record.failures.length;
    final detailStyle = TextStyle(
      color: colors.onSurfaceVariant,
      fontSize: 12,
      height: 1.4,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(summary, style: detailStyle.copyWith(fontSize: 13, height: 1.45)),
        if (result.pending && !pendingInSummary)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(_pendingMessage, style: detailStyle),
          ),
        if (detailCount > 0)
          BotLogDetailDisclosure(
            count: detailCount,
            expanded: expanded,
            onToggle: onToggleExpanded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: ListTile.divideTiles(
                color: palette.border,
                tiles:
                    [
                      for (final ticket in tickets)
                        _buildTicket(ticket, detailStyle, palette),
                      for (final reward in rewards)
                        BotLogRewardLine(
                          reward: reward,
                          buildCharacter: buildCharacter,
                        ),
                      for (final event in detailEvents)
                        Text(event, style: detailStyle),
                      if (record.failures.isNotEmpty)
                        BotLogFailureList(failures: record.failures),
                    ].map(
                      (child) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: child,
                      ),
                    ),
              ).toList(),
            ),
          ),
      ],
    );
  }

  /// 汇总购票、接手对局和已确认奖励
  ///
  /// [rewardCount] 获得股份的角色数
  /// [issue] 首条失败原因或诊断说明
  /// [firstEvent] 首条非空执行说明，可为空
  String _summary({
    required int rewardCount,
    required String issue,
    required String? firstEvent,
  }) {
    final tickets = result.tickets;
    if (tickets.isEmpty) {
      if (issue.isNotEmpty) return issue;
      if (firstEvent != null) return firstEvent;
      return result.pending ? _pendingMessage : (_outcome() ?? fallback);
    }

    final parts = <String>[];
    if (tickets.length == 1) {
      final ticket = tickets.single;
      final action = ticket.purchased ? '购票' : '接手已有对局';
      parts.add(ticket.units > 0 ? '$action ${ticket.units} 份' : action);
    } else {
      var takeoverUnits = 0;
      var purchasedUnits = 0;
      for (final ticket in tickets) {
        if (ticket.purchased) {
          purchasedUnits += ticket.units;
        } else {
          takeoverUnits += ticket.units;
        }
      }
      parts.add(
        takeoverUnits > 0 && purchasedUnits > 0
            ? '接手 $takeoverUnits 份、购票 $purchasedUnits 份'
            : '共处理 ${tickets.length} 张对战票',
      );
    }

    final held = tickets.fold(0, (total, ticket) => total + ticket.held);
    if (rewardCount > 0) {
      parts.add('获得 $rewardCount 个角色的股份');
    } else if (held > 0) {
      parts.add('保留 ${botFormatExactInt(held)} 股');
    } else if (tickets.any(
      (ticket) => ticket.status == 'refunded' || _hasAmount(ticket.refund),
    )) {
      parts.add('已退款');
    }

    final allFinished = tickets.every(
      (ticket) => switch (ticket.status) {
        'claimed' || 'succeeded' || 'refunded' => true,
        _ => false,
      },
    );
    if (issue.isNotEmpty) {
      parts.add(issue);
    } else if (!allFinished) {
      final explanation = firstEvent ?? (result.pending ? null : _outcome());
      if (explanation != null) parts.add(explanation);
    }
    return parts.join('，');
  }

  /// 返回对战专用的结束说明，无对应原因时返回空值
  String? _outcome() {
    return switch (record.reason) {
      'unavailable' => '当前暂无可参与的对战或剩余额度',
      'not_sent' => '未执行，请检查授权和任务设置',
      'unconfirmed' => '对战结果暂无法确认，已停止后续操作',
      'expired' => '已过当日执行时间，未补打',
      'settings_changed' => '托管设置已更改，原安排已取消',
      'interrupted' => '本轮对战未全部完成',
      'rejected' => '对战未完成',
      _ => null,
    };
  }

  /// 展示单张对战票的主将、对局及结算
  ///
  /// [ticket] 对战票明细
  /// [style] 日志明细文字样式
  /// [palette] 当前主题的业务配色
  Widget _buildTicket(
    BotDuelTicket ticket,
    TextStyle style,
    BotPalette palette,
  ) {
    final action = ticket.purchased ? '新购票' : '接手对局';
    final title = ticket.units > 0 ? '$action ${ticket.units} 份' : action;
    final hero = ticket.heroName.trim();
    final (status, tone) = switch (ticket.status) {
      'claimed' => ('已领奖', BotChipTone.success),
      'succeeded' => ('已完成', BotChipTone.success),
      'refunded' => ('已退款', BotChipTone.neutral),
      'playing' => ('进行中', BotChipTone.warning),
      'retry' => ('待再战', BotChipTone.warning),
      'pending' => ('待处理', BotChipTone.warning),
      'unknown' => ('结果未知', BotChipTone.warning),
      'failed' => ('未完成', BotChipTone.danger),
      'skipped' => ('未处理', BotChipTone.neutral),
      _ => (ticket.status.trim(), BotChipTone.neutral),
    };
    final matches = ticket.matches
        .map(_matchText)
        .where((match) => match.isNotEmpty)
        .toList();
    final details = [
      if (matches.length == 1)
        '对局 ${matches.single}'
      else if (matches.isNotEmpty)
        '对局 ${matches.length} 场（${matches.join(' / ')}）',
      if (ticket.held > 0) '保留 ${botFormatExactInt(ticket.held)} 股',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              title,
              style: style.copyWith(color: palette.colorScheme.onSurface),
            ),
            if (hero.isNotEmpty) Text('· 主将 $hero', style: style),
            if (status.isNotEmpty) BotStatusChip(label: status, tone: tone),
            if (_hasAmount(ticket.fee))
              Text(
                '票价 ₵${botFormatDecimalAmount(ticket.fee)}',
                style: ticket.purchased
                    ? style.copyWith(color: palette.warningForeground)
                    : style,
              ),
            if (_hasAmount(ticket.refund))
              Text(
                '退款 ₵${botFormatDecimalAmount(ticket.refund)}',
                style: style.copyWith(color: palette.successForeground),
              ),
          ],
        ),
        if (details.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(details.join(' · '), style: style),
          ),
      ],
    );
  }

  /// 根据服务端记录显示回合数和对局结果
  ///
  /// [match] 单局结果
  String _matchText(BotDuelMatch match) {
    final outcome = switch (match.outcome) {
      'won' || 'win' => '胜',
      'lost' || 'lose' => '负',
      'draw' || 'tie' => '平',
      'pending' => '待领奖',
      'retry' => '再战',
      'claimed' => '已领奖',
      'aborted' => '中断',
      'unknown' => '未知',
      _ => match.outcome.trim(),
    };
    if (match.rounds == 0) return outcome;
    return outcome.isEmpty
        ? '${match.rounds} 回合'
        : '${match.rounds} 回合·$outcome';
  }

  /// 判断记录是否提供大于零的金额
  ///
  /// [amount] 模型核验后的金额文本
  bool _hasAmount(String amount) => RegExp(r'[1-9]').hasMatch(amount);
}
