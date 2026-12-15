import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/widgets/character_avatar.dart';
import 'package:magrail_app/features/bot/controller/bot_records_controller.dart';
import 'package:magrail_app/features/bot/model/bot_records.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'bot_primitives.dart';
import 'bot_ui_tokens.dart';

/// 构建日志中的可点击角色或圣殿条目
///
/// [character] 日志记录的角色身份
/// [isTemple] 是否显示当前账户的圣殿封面
typedef BotLogCharacterBuilder =
    Widget Function(BotRecordCharacter character, {bool isTemple});

/// 在日志角色条目显示时读取头像
class BotLogCharacterAvatar extends StatefulWidget {
  /// 创建日志角色头像
  ///
  /// [key] Flutter 组件标识
  /// [controller] 提供当前日志会话的头像查询和缓存
  /// [characterId] 日志中的角色 ID
  const BotLogCharacterAvatar({
    super.key,
    required this.controller,
    required this.characterId,
  });

  /// 当前日志会话的头像查询和缓存
  final BotRecordsController controller;

  /// 日志中的角色 ID
  final String characterId;

  /// 创建头像加载状态
  @override
  State<BotLogCharacterAvatar> createState() => _BotLogCharacterAvatarState();
}

/// 请求当前条目的角色头像
class _BotLogCharacterAvatarState extends State<BotLogCharacterAvatar> {
  /// 条目首次显示时读取头像
  @override
  void initState() {
    super.initState();
    widget.controller.requestAvatar(widget.characterId);
  }

  /// 条目换用其他角色或会话时读取对应头像
  ///
  /// [oldWidget] 更新前的角色条目
  @override
  void didUpdateWidget(covariant BotLogCharacterAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.characterId != oldWidget.characterId ||
        widget.controller != oldWidget.controller) {
      widget.controller.requestAvatar(widget.characterId);
    }
  }

  /// 构建角色头像或加载占位
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final id = widget.characterId;
    if (controller.isAvatarLoading(id)) {
      return Skeletonizer.zone(
        child: Bone(
          width: 22,
          height: 22,
          borderRadius: BorderRadius.circular(11),
        ),
      );
    }
    return CharacterAvatar(
      imageUrl: controller.avatarFor(id),
      size: 22,
      borderRadius: 11,
    );
  }
}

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

/// 取得日志摘要中可展示的业务原因
///
/// [record] 单条托管记录
/// [operationMessages] 失败操作返回的业务说明
String botLogIssue(
  BotRecord record, {
  Iterable<String> operationMessages = const [],
}) {
  final failure = botFirstFailureMessage(record.failures);
  if (failure.isNotEmpty) return failure;
  for (final message in operationMessages) {
    final text = message.trim();
    if (text.isNotEmpty) return text;
  }
  return record.diagnostic?.message.trim() ?? '';
}

/// 展示角色及该角色获得的股份
class BotLogRewardLine extends StatelessWidget {
  /// 创建股份奖励明细
  ///
  /// [reward] 角色及其取得的股份
  /// [buildCharacter] 日志角色构建器
  const BotLogRewardLine({
    super.key,
    required this.reward,
    required this.buildCharacter,
  });

  /// 角色及其取得的股份
  final BotCombinedReward reward;

  /// 日志角色构建器
  final BotLogCharacterBuilder buildCharacter;

  /// 构建股份奖励明细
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
