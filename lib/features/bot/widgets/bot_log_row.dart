import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:magrail_app/features/bot/controller/bot_records_controller.dart';
import 'package:magrail_app/features/bot/model/bot_records.dart';

import 'bot_log_duel_section.dart';
import 'bot_log_ico_section.dart';
import 'bot_log_order_sections.dart';
import 'bot_log_parts.dart';
import 'bot_log_use_sections.dart';
import 'bot_lookup_service.dart';
import 'bot_primitives.dart';
import 'bot_ui_tokens.dart';

/// 展示单条操作日志的摘要及可展开明细
class BotLogRow extends StatefulWidget {
  /// 创建单条操作日志行
  ///
  /// [key] Flutter 组件标识
  /// [record] 单条托管记录
  /// [controller] 日志控制器，提供角色头像和会话状态
  /// [lookup] 当前账户的圣殿封面查询与缓存
  /// [onOpenCharacter] 点击角色跳转原生角色详情的回调
  const BotLogRow({
    super.key,
    required this.record,
    required this.controller,
    required this.lookup,
    required this.onOpenCharacter,
  });

  /// 单条托管记录
  final BotRecord record;

  /// 日志控制器
  final BotRecordsController controller;

  /// 当前账户的圣殿封面查询与缓存
  final BotLookupService lookup;

  /// 点击角色跳转原生角色详情的回调
  final void Function(String characterId, String name, String avatarUrl)
  onOpenCharacter;

  /// 创建日志行状态
  @override
  State<BotLogRow> createState() => _BotLogRowState();
}

/// 单条操作日志行状态
class _BotLogRowState extends State<BotLogRow> {
  var _expanded = false;

  /// 展开明细时读取其中涉及的圣殿封面
  void _toggleExpanded() {
    final next = !_expanded;
    setState(() => _expanded = next);
    if (next && widget.controller.canRead) {
      final result = widget.record.result;
      final templeCharacters = switch (result) {
        BotUseResult(:final uses) => uses.map((use) => use.character),
        BotOrderResult(type: 'stardust', :final orders) =>
          orders.map((order) => order.target).whereType<BotRecordCharacter>(),
        _ => const <BotRecordCharacter>[],
      };
      final templeIds = templeCharacters
          .map((character) => int.tryParse(character.id))
          .whereType<int>();
      if (templeIds.isNotEmpty) {
        unawaited(widget.lookup.fetchTemplesByIds(templeIds));
      }
    }
  }

  /// 构建单条操作日志行
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final record = widget.record;
    final result = record.result;
    final pendingDuel =
        record.status == BotRecordStatus.unknown &&
        result is BotDuelResult &&
        result.pending;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    botRecordIconWidget(
                      record,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        record.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (record.status != null) ...[
                      const SizedBox(width: 6),
                      BotStatusChip(
                        label: pendingDuel ? '待处理' : record.status!.label,
                        tone: pendingDuel
                            ? BotChipTone.warning
                            : botLogStatusTone(record.status!),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatBotRecordTime(record.date),
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _buildBody(context, record),
        ],
      ),
    );
  }

  /// 按记录类型构建摘要和可展开明细
  ///
  /// [context] 当前组件树上下文
  /// [record] 单条托管记录
  Widget _buildBody(BuildContext context, BotRecord record) {
    final colorScheme = Theme.of(context).colorScheme;
    if (record.task == null) {
      return _LegacyLinkedText(
        message: record.message ?? '',
        onOpenCharacter: (id) {
          if (widget.controller.canRead) {
            widget.onOpenCharacter(id, '', '');
          }
        },
      );
    }

    final result = record.result;
    if (result is BotDuelResult) {
      return BotDuelLogSection(
        record: record,
        result: result,
        fallback: _fallbackTaskMessage(record),
        expanded: _expanded,
        onToggleExpanded: _toggleExpanded,
        buildCharacter: _buildLogCharacter,
      );
    }
    if (result is BotOrderResult && result.type == 'ico') {
      return BotIcoLogSection(
        record: record,
        result: result,
        fallback: _fallbackTaskMessage(record),
        expanded: _expanded,
        onToggleExpanded: _toggleExpanded,
        buildCharacter: _buildLogCharacter,
      );
    }
    if (result is BotOrderResult && result.type == 'buildTemple') {
      return BotBuildTempleLogSection(
        record: record,
        result: result,
        fallback: _fallbackTaskMessage(record),
        expanded: _expanded,
        onToggleExpanded: _toggleExpanded,
        buildCharacter: _buildLogCharacter,
      );
    }
    if (result is BotOrderResult && result.type == 'stardust') {
      return BotStardustLogSection(
        record: record,
        result: result,
        fallback: _fallbackTaskMessage(record),
        expanded: _expanded,
        onToggleExpanded: _toggleExpanded,
        buildCharacter: _buildLogCharacter,
      );
    }
    if (result is BotUseResult && record.task == 'scratch') {
      return BotScratchLogSection(
        record: record,
        result: result,
        expanded: _expanded,
        onToggleExpanded: _toggleExpanded,
        buildCharacter: _buildLogCharacter,
      );
    }
    if (result is BotUseResult) {
      return BotMagicLogSection(
        record: record,
        result: result,
        expanded: _expanded,
        onToggleExpanded: _toggleExpanded,
        buildCharacter: _buildLogCharacter,
      );
    }

    // 签到、分红或无结构化结果时的摘要与可选展开区
    final summary = _fallbackTaskMessage(record);
    final reward =
        result is BotRewardResult &&
            record.status == BotRecordStatus.succeeded &&
            result.amount != null &&
            result.amount!.trim().isNotEmpty
        ? result
        : null;
    final multiFailures = record.failures.length > 1;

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
        if (reward != null)
          BotLogDetailDisclosure(
            count: 1,
            expanded: _expanded,
            onToggle: _toggleExpanded,
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    record.task == 'daily' ? '签到奖励' : '每周分红',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    '获得 ₵${botFormatDecimalAmount(reward.amount!)}',
                    style: TextStyle(
                      color: BotPalette(colorScheme).successForeground,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (multiFailures)
          BotLogDetailDisclosure(
            count: record.failures.length,
            expanded: _expanded,
            onToggle: _toggleExpanded,
            child: BotLogFailureList(failures: record.failures),
          ),
      ],
    );
  }

  /// 构建可跳转角色详情的日志条目，圣殿封面随缓存更新
  ///
  /// [character] 日志角色身份
  /// [isTemple] 是否显示当前账户的圣殿封面
  Widget _buildLogCharacter(
    BotRecordCharacter character, {
    bool isTemple = false,
  }) {
    final avatar = widget.controller.avatarFor(character.id);
    if (!isTemple) {
      return _buildCharacterEntry(context, character, avatarUrl: avatar);
    }
    return ListenableBuilder(
      listenable: widget.lookup,
      builder: (context, child) {
        final id = int.tryParse(character.id);
        final temple = id == null || !widget.controller.canRead
            ? null
            : widget.lookup.cachedTemple(id);
        return _buildCharacterEntry(
          context,
          character,
          avatarUrl: temple?.avatar ?? avatar,
          templeCoverUrl: temple?.cover ?? '',
        );
      },
    );
  }

  /// 构建角色或圣殿图片与名称，点击打开角色详情
  ///
  /// [context] 当前组件树上下文
  /// [character] 日志角色身份
  /// [avatarUrl] 角色头像地址
  /// [templeCoverUrl] 圣殿封面地址，空字符串显示封面占位
  Widget _buildCharacterEntry(
    BuildContext context,
    BotRecordCharacter character, {
    required String avatarUrl,
    String? templeCoverUrl,
  }) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (widget.controller.canRead) {
          widget.onOpenCharacter(character.id, character.name, avatarUrl);
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (templeCoverUrl case final coverUrl?)
              BotTempleThumbnail(coverUrl: coverUrl, height: 24)
            else
              BotLogCharacterAvatar(
                controller: widget.controller,
                characterId: character.id,
              ),
            const SizedBox(width: 6),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: [
                    if (character.name.isNotEmpty)
                      TextSpan(
                        text: '${character.name} ',
                        style: TextStyle(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    TextSpan(text: '#${character.id}'),
                  ],
                ),
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 12,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 生成无结构化明细时的兜底摘要
  ///
  /// [record] 单条托管记录
  String _fallbackTaskMessage(BotRecord record) {
    final failure = botLogIssue(record);
    if (failure.isNotEmpty) {
      return failure;
    }
    if (record.result is BotRewardResult) {
      final text = (record.result as BotRewardResult).text;
      if (text.isNotEmpty) {
        return text;
      }
    }
    return _reasonText(record);
  }

  /// 将服务端 reason 字段映射为用户可读业务说明
  ///
  /// [record] 单条托管记录
  String _reasonText(BotRecord record) {
    final reason = record.reason ?? '';
    if (record.task == 'stardust' && reason == 'unavailable') {
      return '暂无符合条件的角色或可充能的圣殿';
    }
    if (record.task == 'stardust' && reason == 'expired') {
      return '已过周六执行窗口，本轮未执行';
    }
    if (record.task == 'buildTemple' && reason == 'unavailable') {
      return '本轮未执行献祭';
    }
    return switch (reason) {
      'claimed' => '奖励领取成功',
      'targets_reached' => '目标已达到停止条件',
      'rejected' => '未完成，可在小圣杯查看领取情况',
      'not_sent' => '未执行，请检查授权和任务设置',
      'unavailable' => '暂无可领取奖励，本次未执行',
      'unconfirmed' => '领取结果暂无法确认，为避免重复领取，未再次尝试',
      'expired' => '已过当日领取时间，未补领',
      'settings_changed' => '托管设置已更改，原安排已取消',
      'interrupted' => '未买满设定次数，已停止当天后续购买',
      'inventory_empty' => '星光碎片已用完',
      _ => record.status?.label ?? '',
    };
  }
}

/// 历史文本和配置保存文本，支持点击 #角色ID 跳转原生角色详情并托管手势识别器生命周期
class _LegacyLinkedText extends StatefulWidget {
  /// 创建带角色 ID 跳转的历史文本
  ///
  /// [message] 原始日志文本
  /// [onOpenCharacter] 点击角色 ID 时的回调
  const _LegacyLinkedText({
    required this.message,
    required this.onOpenCharacter,
  });

  /// 原始日志文本
  final String message;

  /// 点击角色 ID 时的回调
  final ValueChanged<String> onOpenCharacter;

  /// 创建历史文本状态
  @override
  State<_LegacyLinkedText> createState() => _LegacyLinkedTextState();
}

/// 历史文本分段数据
typedef _LegacyTextSegment = ({String text, TapGestureRecognizer? recognizer});

/// 历史文本状态，统一创建和释放角色链接的点击识别器
class _LegacyLinkedTextState extends State<_LegacyLinkedText> {
  static final RegExp _characterIdRegex = RegExp(r'#(\d+)');

  final List<TapGestureRecognizer> _recognizers = [];
  List<_LegacyTextSegment> _segments = const [];

  /// 初始化分段与手势识别器
  @override
  void initState() {
    super.initState();
    _rebuildSegments();
  }

  /// 文本变化时重建分段并释放旧识别器
  ///
  /// [oldWidget] 更新前的组件配置
  @override
  void didUpdateWidget(covariant _LegacyLinkedText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message) {
      _rebuildSegments();
    }
  }

  /// 释放全部手势识别器
  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  /// 释放已创建的点击识别器
  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  /// 解析角色编号并为每个可点击链接建立受控手势识别器
  void _rebuildSegments() {
    _disposeRecognizers();
    final message = widget.message;
    final segments = <_LegacyTextSegment>[];
    var cursor = 0;

    for (final match in _characterIdRegex.allMatches(message)) {
      if (match.start > cursor) {
        segments.add((
          text: message.substring(cursor, match.start),
          recognizer: null,
        ));
      }
      final id = match.group(1)!;
      final recognizer = TapGestureRecognizer()
        ..onTap = () => widget.onOpenCharacter(id);
      _recognizers.add(recognizer);
      segments.add((text: match.group(0)!, recognizer: recognizer));
      cursor = match.end;
    }
    if (cursor < message.length) {
      segments.add((text: message.substring(cursor), recognizer: null));
    }
    _segments = segments;
  }

  /// 构建带可点击角色编号的富文本
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Text.rich(
      TextSpan(
        style: TextStyle(
          color: colorScheme.onSurfaceVariant,
          fontSize: 13,
          height: 1.45,
        ),
        children: [
          for (final segment in _segments)
            if (segment.recognizer == null)
              TextSpan(text: segment.text)
            else
              TextSpan(
                text: segment.text,
                style: TextStyle(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
                recognizer: segment.recognizer,
              ),
        ],
      ),
    );
  }
}
