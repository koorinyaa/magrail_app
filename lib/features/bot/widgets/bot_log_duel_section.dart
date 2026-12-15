import 'package:flutter/material.dart';
import 'package:magrail_app/features/bot/model/bot_records.dart';

import 'bot_log_parts.dart';
import 'bot_ui_tokens.dart';

/// 展示圣殿对战日志的执行进度、对局和结算
class BotDuelLogSection extends StatelessWidget {
  /// 创建圣殿对战日志内容
  ///
  /// [key] Flutter 组件标识
  /// [record] 单条托管记录
  /// [result] 对战结果
  /// [expanded] 是否展开明细
  /// [onToggleExpanded] 切换明细的回调
  /// [buildCharacter] 奖励角色条目的构建方法
  const BotDuelLogSection({
    super.key,
    required this.record,
    required this.result,
    required this.expanded,
    required this.onToggleExpanded,
    required this.buildCharacter,
  });

  /// 单条托管记录
  final BotRecord record;

  /// 对战结果
  final BotDuelResult result;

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
    final held = tickets.fold(0, (total, ticket) => total + ticket.held);
    final issue = botLogIssue(record);
    final progress = issue.isNotEmpty
        ? issue
        : result.pending
        ? '圣殿对战尚未结束，稍后继续核对'
        : tickets.isEmpty && events.isNotEmpty
        ? events.first
        : _outcome();
    final summary = [
      if (tickets.isNotEmpty) '本轮有 ${tickets.length} 张对战票',
      if (rewards.isNotEmpty)
        '获得 ${rewards.length} 个角色的股份'
      else if (held > 0)
        '保留 ${botFormatExactInt(held)} 股',
      if (tickets.any((ticket) => _hasAmount(ticket.refund))) '已退款',
      if (progress.isNotEmpty) progress,
    ].join('，');
    final detailCount =
        tickets.length +
        rewards.length +
        events.length +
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
                      for (final event in events)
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

  /// 返回当前对战的结束说明
  String _outcome() {
    return switch (record.reason) {
      'unavailable' => '当前暂无可参与的对战或剩余额度',
      'not_sent' => '未执行，请检查授权和任务设置',
      'unconfirmed' => '对战结果暂无法确认',
      'expired' => '已过当日执行时间',
      'settings_changed' => '托管设置已更改，原安排已取消',
      'interrupted' => '本轮对战未全部完成',
      'rejected' => '对战未完成',
      _ => record.status?.label ?? '',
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
    final action = ticket.purchased ? '新购对战票' : '对战票';
    final title = ticket.units > 0 ? '$action ${ticket.units} 份' : action;
    final status = switch (ticket.status) {
      'claimed' => '已领奖',
      'refunded' => '已退款',
      'playing' => '进行中',
      'retry' => '待再战',
      'pending' => '待处理',
      'skipped' => '未处理',
      _ => '结果未知',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            Text('$title · $status', style: style),
            if (ticket.heroName.trim().isNotEmpty)
              Text('主将 ${ticket.heroName}', style: style),
            if (_hasAmount(ticket.fee))
              Text(
                ticket.purchased
                    ? '购票花费 ₵${botFormatDecimalAmount(ticket.fee)}'
                    : '票价参考 ₵${botFormatDecimalAmount(ticket.fee)}',
                style: ticket.purchased
                    ? style.copyWith(color: palette.warningForeground)
                    : style,
              ),
            if (_hasAmount(ticket.refund))
              Text(
                '退款 ₵${botFormatDecimalAmount(ticket.refund)}',
                style: style.copyWith(color: palette.successForeground),
              ),
            if (ticket.held > 0)
              Text('保留 ${botFormatExactInt(ticket.held)} 股', style: style),
          ],
        ),
        for (var index = 0; index < ticket.matches.length; index += 1)
          Text(
            '第 ${index + 1} 局 · ${_matchText(ticket.matches[index])}',
            style: style,
          ),
      ],
    );
  }

  /// 根据服务端记录显示回合数与胜负
  ///
  /// [match] 单局结果
  String _matchText(BotDuelMatch match) {
    final outcome = switch (match.outcome) {
      'won' => '胜',
      'lost' => '负',
      'draw' => '平',
      _ => '结果未知',
    };
    return match.rounds > 0 ? '${match.rounds} 回合 · $outcome' : outcome;
  }

  /// 判断记录是否提供大于零的金额
  ///
  /// [amount] 模型核验后的金额文本
  bool _hasAmount(String amount) => RegExp(r'[1-9]').hasMatch(amount);
}
