import 'package:calendar_date_picker2/calendar_date_picker2.dart';
import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import 'bot_sheet_scaffold.dart';
import 'bot_ui_tokens.dart';

/// 打开日期范围抽屉，关闭时返回空值，清除后完成时返回空的起止日期
///
/// [context] 当前组件树上下文
/// [from] 当前起始日期，格式为 YYYY-MM-DD
/// [to] 当前截止日期，格式为 YYYY-MM-DD
Future<({String? from, String? to})?> showBotBeijingDateRangeSheet(
  BuildContext context, {
  required String? from,
  required String? to,
}) {
  return showAppBottomSheet<({String? from, String? to})>(
    context,
    builder: (_) => _BeijingDateRangeSheet(
      today: DateUtils.dateOnly(
        DateTime.now().toUtc().add(const Duration(hours: 8)),
      ),
      initialStart: DateTime.tryParse(from ?? ''),
      initialEnd: DateTime.tryParse(to ?? ''),
    ),
  );
}

/// 使用 Bot 主题与操作区的日期范围抽屉
class _BeijingDateRangeSheet extends StatefulWidget {
  /// 创建日期范围抽屉
  ///
  /// [today] 当前北京时间日期
  /// [initialStart] 已应用的起始日期
  /// [initialEnd] 已应用的截止日期
  const _BeijingDateRangeSheet({
    required this.today,
    required this.initialStart,
    required this.initialEnd,
  });

  final DateTime today;
  final DateTime? initialStart;
  final DateTime? initialEnd;

  /// 创建日期范围抽屉状态
  @override
  State<_BeijingDateRangeSheet> createState() => _BeijingDateRangeSheetState();
}

/// 管理日期筛选草稿和月历显示月份
class _BeijingDateRangeSheetState extends State<_BeijingDateRangeSheet> {
  late List<DateTime> _dates;
  late DateTime _displayedMonth;

  /// 载入当前筛选，相同的起止日期在月历中只选中一天
  @override
  void initState() {
    super.initState();
    _dates = [
      ?widget.initialStart,
      if (widget.initialEnd != widget.initialStart) ?widget.initialEnd,
    ];
    _displayedMonth = _dates.firstOrNull ?? widget.today;
  }

  /// 返回日期本身的年月日，保留日志接口使用的北京时间日期
  ///
  /// [date] 月历选中的日期
  String? _dateText(DateTime? date) => date?.toIso8601String().substring(0, 10);

  /// 提交日期区间，单日使用相同的起止日期
  void _apply() {
    Navigator.of(context).pop((
      from: _dateText(_dates.firstOrNull),
      to: _dateText(_dates.lastOrNull),
    ));
  }

  /// 构建月历及日期范围操作区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final palette = BotPalette(colors);
    final dayStyle = TextStyle(
      color: colors.onSurface,
      fontSize: 13,
      fontWeight: FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return BotSheetScaffold(
      title: '日期范围',
      onClose: () => Navigator.of(context).pop(),
      onConfirm: _apply,
      body: SingleChildScrollView(
        primary: true,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: CalendarDatePicker2(
          config: CalendarDatePicker2Config(
            calendarType: CalendarDatePicker2Type.range,
            currentDate: widget.today,
            rangeBidirectional: true,
            firstDayOfWeek: 0,
            weekdayLabels: [
              for (final day in botWeekdayLabels) day.substring(1),
            ],
            weekdayLabelTextStyle: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
            controlsTextStyle: TextStyle(
              color: colors.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            // 由组件在月历和年份列表之间切换
            disableMonthPicker: true,
            centerAlignModePicker: true,
            modePickerTextHandler: ({required monthDate, isMonthPicker}) =>
                '${monthDate.year} 年 ${monthDate.month} 月',
            customModePickerIcon: const Icon(LucideIcons.chevronDown, size: 16),
            lastMonthIcon: const Icon(LucideIcons.chevronLeft, size: 18),
            nextMonthIcon: const Icon(LucideIcons.chevronRight, size: 18),
            dayMaxWidth: 38,
            dayBorderRadius: BorderRadius.circular(10),
            dayTextStyle: dayStyle,
            todayTextStyle: dayStyle.copyWith(fontWeight: FontWeight.w700),
            selectedDayTextStyle: dayStyle.copyWith(
              color: colors.onPrimary,
              fontWeight: FontWeight.w700,
            ),
            selectedDayHighlightColor: colors.primary,
            selectedRangeHighlightColor: colors.primary.withValues(
              alpha: palette.isDark ? 0.22 : 0.16,
            ),
            selectedRangeDayTextStyle: dayStyle,
          ),
          displayedMonthDate: _displayedMonth,
          onDisplayedMonthChanged: (month) => _displayedMonth = month,
          value: _dates,
          onValueChanged: (dates) => setState(() => _dates = dates),
        ),
      ),
      footer: BotActionButton(
        label: '清除',
        variant: BotButtonVariant.secondary,
        onPressed: _dates.isEmpty ? null : () => setState(() => _dates = []),
      ),
    );
  }
}
