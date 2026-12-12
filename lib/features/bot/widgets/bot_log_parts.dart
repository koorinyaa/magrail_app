import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/features/bot/model/bot_records.dart';

import 'bot_primitives.dart';
import 'bot_ui_tokens.dart';

/// 构建日志中的可点击角色或圣殿条目
///
/// [character] 日志记录的角色身份
/// [isTemple] 是否显示当前账户的圣殿封面
typedef BotLogCharacterBuilder =
    Widget Function(BotRecordCharacter character, {bool isTemple});

/// 合并后的单角色确认股份奖励
typedef BotCombinedReward = ({BotRecordCharacter character, String amount});

/// 按角色使用大整数精确合并已确认的掉落股份，避免超长股数精度丢失
///
/// [rewards] 同条日志内的已确认角色股份列表
List<BotCombinedReward> combineBotRecordRewards(
  List<({BotRecordCharacter character, String amount})> rewards,
) {
  final combined = <String, ({BotRecordCharacter character, BigInt amount})>{};
  for (final reward in rewards) {
    final parsed = BigInt.tryParse(reward.amount.trim()) ?? BigInt.zero;
    final previous = combined[reward.character.id];
    combined[reward.character.id] = (
      character: reward.character,
      amount: (previous?.amount ?? BigInt.zero) + parsed,
    );
  }
  return [
    for (final entry in combined.values)
      (character: entry.character, amount: entry.amount.toString()),
  ];
}

/// 使用大整数精确格式化以分为单位的 Tinygrail 货币，避免大额汇总溢出
///
/// [cents] 以分为单位的精确大整数金额
String botFormatBigIntCents(BigInt cents) {
  final sign = cents.isNegative ? '-' : '';
  final absCents = cents.abs();
  final hundred = BigInt.from(100);
  final whole = absCents ~/ hundred;
  final fraction = (absCents % hundred).toInt();
  final grouped = botFormatIntegerString(whole.toString());
  if (fraction == 0) {
    return '$sign₵$grouped';
  }
  final fractionText = fraction
      .toString()
      .padLeft(2, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '$sign₵$grouped.$fractionText';
}

/// 映射日志任务状态为胶囊色调
///
/// [status] 任务执行状态
BotChipTone botLogStatusTone(BotRecordStatus status) {
  return switch (status) {
    BotRecordStatus.succeeded => BotChipTone.success,
    BotRecordStatus.partial => BotChipTone.warning,
    BotRecordStatus.failed => BotChipTone.danger,
    BotRecordStatus.unknown => BotChipTone.warning,
    BotRecordStatus.skipped => BotChipTone.neutral,
  };
}

/// 返回日志明细状态的前景色
///
/// [colors] 当前应用主题配色
/// [status] 明细执行状态
Color botLogStatusForeground(ColorScheme colors, BotRecordStatus status) {
  final palette = BotPalette(colors);
  return switch (status) {
    BotRecordStatus.succeeded => palette.successForeground,
    BotRecordStatus.partial ||
    BotRecordStatus.unknown => palette.warningForeground,
    BotRecordStatus.failed => palette.dangerForeground,
    BotRecordStatus.skipped => colors.onSurfaceVariant,
  };
}

/// 提取按序号排列的首条非空失败原因
///
/// [failures] 按操作序号索引的失败原因
String botFirstFailureMessage(Map<int, String> failures) {
  if (failures.isEmpty) {
    return '';
  }
  final entries = failures.entries.toList()
    ..sort((a, b) => a.key.compareTo(b.key));
  for (final entry in entries) {
    final trimmed = entry.value.trim();
    if (trimmed.isNotEmpty) {
      return trimmed;
    }
  }
  return '';
}

/// 可折叠的结构化日志明细面板
class BotLogDetailDisclosure extends StatelessWidget {
  /// 创建可折叠的结构化日志明细面板
  ///
  /// [key] Flutter 组件标识
  /// [count] 明细条数
  /// [expanded] 当前是否已展开
  /// [onToggle] 切换展开状态的回调
  /// [child] 展开后展示的明细内容
  const BotLogDetailDisclosure({
    super.key,
    required this.count,
    required this.expanded,
    required this.onToggle,
    required this.child,
  });

  /// 明细条数
  final int count;

  /// 当前是否已展开
  final bool expanded;

  /// 切换展开状态的回调
  final VoidCallback onToggle;

  /// 展开后展示的明细内容
  final Widget child;

  /// 构建可折叠明细面板
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '查看明细（$count）',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                    size: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (expanded) ...[
          const SizedBox(height: 6),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.subtleSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.border),
            ),
            child: Padding(padding: const EdgeInsets.all(10), child: child),
          ),
        ],
      ],
    );
  }
}

/// 按操作序号排列的失败明细列表
class BotLogFailureList extends StatelessWidget {
  /// 创建按操作序号排列的失败明细列表
  ///
  /// [key] Flutter 组件标识
  /// [failures] 按操作序号索引的失败原因
  const BotLogFailureList({super.key, required this.failures});

  /// 按操作序号索引的失败原因
  final Map<int, String> failures;

  /// 构建失败明细列表
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final entries = failures.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < entries.length; i += 1) ...[
          if (i > 0) Divider(height: 12, thickness: 1, color: palette.border),
          Text(
            '第 ${entries[i].key} 次：${entries[i].value.trim().isEmpty ? '操作未完成' : entries[i].value.trim()}',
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
