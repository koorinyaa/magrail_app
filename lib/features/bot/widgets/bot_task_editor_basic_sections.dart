import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import 'bot_ico_picker_sheet.dart';
import 'bot_lookup_service.dart';
import 'bot_mode_card.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_task_editor_summary_boxes.dart';
import 'bot_ui_tokens.dart';

/// 签到、每周分红与环保刮刮乐任务编辑表单
class BotRewardsTaskForm extends StatelessWidget {
  /// 创建签到与奖励表单
  ///
  /// [key] Flutter 组件标识
  /// [draft] 当前任务草稿字典
  /// [charityOnly] 是否为公益账号模式
  /// [onPatch] 合并草稿字段，接收成功时返回真
  const BotRewardsTaskForm({
    super.key,
    required this.draft,
    required this.charityOnly,
    required this.onPatch,
  });

  /// 当前任务草稿字典
  final Map<String, Object?> draft;

  /// 是否为公益账号模式
  final bool charityOnly;

  /// 合并草稿字段，接收成功时返回真
  final BotDraftChange<Map<String, Object?>> onPatch;

  /// 构建签到与奖励表单
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final dailyState = draft['dailyState'] == true;
    final bonusState = draft['bonusState'] == true;
    final bonusDay = draft['bonusDay'] as int? ?? 6;
    final scratchState = draft['scratchState'] == true;
    final scratchCount = draft['scratchCount'] as int?;

    return BotSettingGroup(
      title: '签到与奖励选项',
      children: [
        BotSettingSwitchRow(
          label: '领取签到奖励',
          value: dailyState,
          onChanged: (value) => onPatch({'dailyState': value}),
        ),
        BotSettingSwitchRow(
          label: '领取每周分红',
          value: bonusState,
          onChanged: (value) => onPatch({'bonusState': value}),
        ),
        if (bonusState)
          BotSettingSelectRow<int>(
            label: '领取时间',
            value: bonusDay,
            options: [
              for (var day = 0; day < botWeekdayLabels.length; day += 1)
                BotSelectOption(value: day, label: botWeekdayLabels[day]),
            ],
            onChanged: (value) => onPatch({'bonusDay': value}),
          ),
        if (!charityOnly)
          BotSettingSelectRow<int>(
            label: '环保刮刮乐',
            description: '每次 ₵1,000，遇到失败或结果未知时停止当天后续购买',
            value: scratchState ? scratchCount : 0,
            options: const [
              BotSelectOption(value: 0, label: '关闭'),
              BotSelectOption(value: 1, label: '每日 1 次'),
              BotSelectOption(value: 2, label: '每日 2 次'),
              BotSelectOption(value: 3, label: '每日 3 次'),
            ],
            onChanged: (value) => onPatch({
              'scratchState': value != 0,
              'scratchCount': value == 0 ? scratchCount : value,
            }),
          ),
      ],
    );
  }
}

/// ICO 自动参与及指定角色自动注资任务编辑表单
class BotIcoTaskForm extends StatelessWidget {
  /// 创建 ICO 任务表单
  ///
  /// [key] Flutter 组件标识
  /// [draft] 当前任务草稿字典
  /// [charityOnly] 是否为公益账号模式
  /// [lastIcoMode] 最近一次选择的非关闭自动参与模式
  /// [amountController] 全量参与每次投入金额输入框控制器
  /// [lookup] 小圣杯查询服务
  /// [onModeSelected] 切换自动参与模式并记录最近模式的回调
  /// [onPatch] 合并草稿字段，接收成功时返回真
  const BotIcoTaskForm({
    super.key,
    required this.draft,
    required this.charityOnly,
    required this.lastIcoMode,
    required this.amountController,
    required this.lookup,
    required this.onModeSelected,
    required this.onPatch,
  });

  /// 当前任务草稿字典
  final Map<String, Object?> draft;

  /// 是否为公益账号模式
  final bool charityOnly;

  /// 最近一次选择的非关闭自动参与模式
  final String lastIcoMode;

  /// 全量参与每次投入金额输入框控制器
  final TextEditingController amountController;

  /// 小圣杯查询服务
  final BotLookupService lookup;

  /// 切换自动参与模式并记录最近模式的回调
  final ValueChanged<String> onModeSelected;

  /// 合并草稿字段，接收成功时返回真
  final BotDraftChange<Map<String, Object?>> onPatch;

  /// 构建 ICO 任务表单
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final mode = draft['mode'] as String? ?? 'off';
    final targets = (draft['targets'] as List? ?? const [])
        .whereType<Map<String, Object?>>()
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BotSettingGroup(
          title: charityOnly ? '自动参与 ICO 选项' : 'ICO 注资选项',
          children: [
            BotSettingSwitchRow(
              label: '自动参与 ICO',
              value: mode != 'off',
              onChanged: (enabled) =>
                  onPatch({'mode': enabled ? lastIcoMode : 'off'}),
            ),
          ],
        ),
        if (mode != 'off') ...[
          const SizedBox(height: 12),
          BotModeCard(
            selected: mode == 'anti',
            icon: LucideIcons.users,
            title: '紧急抢救',
            description:
                '为筹资已达标、参与人数不足的 ICO 补位，每次投入 ${botFormatCents(botIcoMinCents)}',
            onTap: () => onModeSelected('anti'),
          ),
          const SizedBox(height: 8),
          BotModeCard(
            selected: mode == 'regular',
            icon: LucideIcons.circleDollarSign,
            title: '全量参与',
            description: '按 ICO 的结束时间，依次参与你尚未注资的 ICO',
            onTap: () => onModeSelected('regular'),
            extra: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: BotTextField(
                controller: amountController,
                label: '每次投入金额',
                hintText: '最低 5,000',
                prefixText: '₵',
                enabled: mode == 'regular',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                maxLength: 16,
                onChanged: (value) {
                  final parsed = botParseCentsInput(value);
                  onPatch({'amountCents': parsed ?? -1});
                },
              ),
            ),
          ),
        ],
        if (!charityOnly) ...[
          const SizedBox(height: 16),
          BotSurfaceCard(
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
                        '自动注资',
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${targets.length} / $botIcoTargetLimit',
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
                      onPressed: () => showBotIcoPickerSheet(
                        context,
                        initialTargets: targets,
                        lookup: lookup,
                        onChanged: (targets) => onPatch({'targets': targets}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'ICO 结束前 30 分钟角色未达目标等级时，会尝试补投。'
                  '服务波动时，自动注资可能无法完成。最后 10 分钟停止发送注资请求。',
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                if (targets.isEmpty)
                  Text(
                    '尚未添加角色',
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
                      for (final target in targets)
                        BotIcoSummaryChip(target: target, lookup: lookup),
                    ],
                  ),
              ],
            ),
          ),
          if (palette.isDark) const SizedBox(height: 2),
        ],
      ],
    );
  }
}
