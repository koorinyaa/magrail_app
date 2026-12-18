import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/core/widgets/paged_sliver_state.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';
import 'package:magrail_app/features/chara/top_week/model/character_top_week_history.dart';
import 'package:magrail_app/features/chara/top_week/widgets/character_top_week_history_chart.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet_header.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

/// 在底部抽屉显示当前角色的萌王记录
///
/// [context] 角色详情页上下文
/// [repository] 角色详情仓库
/// [characterId] 需要查询的角色 ID
/// [characterName] 抽屉副标题所显示的角色名
Future<void> showCharacterTopWeekHistorySheet(
  BuildContext context, {
  required CharacterDetailRepository repository,
  required int characterId,
  required String characterName,
}) {
  return showAppBottomSheet<void>(
    context,
    builder: (context) => _CharacterTopWeekHistorySheet(
      repository: repository,
      characterId: characterId,
      characterName: characterName,
    ),
  );
}

/// 角色萌王记录抽屉及周次查询入口
class _CharacterTopWeekHistorySheet extends StatefulWidget {
  /// 创建指定角色的萌王记录抽屉
  ///
  /// [repository] 角色详情仓库
  /// [characterId] 角色 ID
  /// [characterName] 当前角色名称
  const _CharacterTopWeekHistorySheet({
    required this.repository,
    required this.characterId,
    required this.characterName,
  });

  /// 角色详情仓库
  final CharacterDetailRepository repository;

  /// 查询的角色 ID
  final int characterId;

  /// 当前角色名称
  final String characterName;

  /// 创建抽屉状态
  @override
  State<_CharacterTopWeekHistorySheet> createState() =>
      _CharacterTopWeekHistorySheetState();
}

/// 管理周次切换和选中的快照
class _CharacterTopWeekHistorySheetState
    extends State<_CharacterTopWeekHistorySheet> {
  final _cancelToken = CancelToken();
  final _scrollController = SheetScrollController();
  // 已加载的周次从新到旧排列，切回这些周次时直接使用已有数据
  final _weeks = <({DateTime start, List<CharacterTopWeekSample> samples})>[];
  var _weekIndex = 0;
  var _loading = false;
  var _loadFailed = false;
  var _canLoadEarlier = true;
  CharacterTopWeekSample? _selected;

  /// 打开抽屉时查找最近一次上榜记录所在周
  @override
  void initState() {
    super.initState();
    unawaited(_loadWeek());
  }

  /// 关闭抽屉时取消尚未结束的查询
  @override
  void dispose() {
    _cancelToken.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  /// 加载查询范围内最近有上榜记录的一周，失败时保留当前图表
  ///
  /// [before] 查询较早周次时传入当前周的起点
  Future<void> _loadWeek({DateTime? before}) async {
    if (_loading) {
      return;
    }
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final latestSlot = await widget.repository.fetchLatestTopWeekSlot(
        characterId: widget.characterId,
        before: before,
        cancelToken: _cancelToken,
      );
      if (!mounted) {
        return;
      }
      if (latestSlot == null) {
        setState(() => _canLoadEarlier = false);
        return;
      }
      final start = TinygrailFormatters.beijingWeekStart(latestSlot);
      final samples = await widget.repository.fetchTopWeekSamples(
        characterId: widget.characterId,
        weekStart: start,
        cancelToken: _cancelToken,
      );
      if (!mounted) {
        return;
      }
      if (samples.isEmpty) {
        throw StateError('萌王记录暂未就绪');
      }
      setState(() {
        _weeks.add((start: start, samples: samples));
        _weekIndex = _weeks.length - 1;
        _selected = samples.last;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      if (_weeks.isEmpty) {
        setState(() => _loadFailed = true);
      } else {
        AppToast.error(context, text: '获取更早的萌王记录失败，请重试');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  /// 显示上一个有记录的周次，优先使用本次打开时已经取得的数据
  void _showEarlierWeek() {
    final earlierIndex = _weekIndex + 1;
    if (earlierIndex < _weeks.length) {
      _selectWeek(earlierIndex);
    } else {
      unawaited(_loadWeek(before: _weeks[_weekIndex].start));
    }
  }

  /// 切换到已取得的周次并定位到该周最后一次采样
  ///
  /// [index] 已加载周次的索引
  void _selectWeek(int index) {
    setState(() {
      _weekIndex = index;
      _selected = _weeks[index].samples.last;
    });
  }

  /// 构建可下拉关闭的角色萌王记录抽屉
  ///
  /// [context] 抽屉内的组件树上下文
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox.expand(
        child: Column(
          children: [
            AppCenteredBottomSheetHeader(
              title: '萌王记录',
              subtitle: TinygrailFormatters.characterLabel(
                widget.characterId,
                widget.characterName,
              ),
              onClose: () => Navigator.of(context).pop(),
              closeButtonBackground: colors.surfaceContainerHighest,
              dividerColor: colors.outlineVariant,
            ),
            Expanded(
              child: SheetScrollable(
                controller: _scrollController,
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [_buildContentSliver(context)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 根据加载结果显示记录、骨架、空状态或首屏错误
  ///
  /// [context] 抽屉内的组件树上下文
  Widget _buildContentSliver(BuildContext context) {
    if (_weeks.isEmpty && !_loading) {
      if (_loadFailed) {
        return AppLoadFailedSliver(
          message: '获取萌王记录失败，请重试',
          onActionPressed: () => unawaited(_loadWeek()),
        );
      }
      return const PagedSliverState(
        title: '暂无萌王记录',
        message: '当前角色没有可展示的萌王记录',
        icon: Icons.inbox_rounded,
      );
    }

    return SliverPadding(
      padding: AppSafeAreaInsets.fromLTRB(
        context,
        left: 16,
        top: 10,
        right: 16,
        bottom: 16 + MediaQuery.paddingOf(context).bottom,
      ),
      sliver: SliverList.list(children: _buildContent(context)),
    );
  }

  /// 构建周次、图表和采样详情，首次加载时显示骨架
  ///
  /// [context] 抽屉内的组件树上下文
  List<Widget> _buildContent(BuildContext context) {
    final week = _weeks.isEmpty ? null : _weeks[_weekIndex];
    final selected = _selected;
    final canShowEarlier = _weekIndex + 1 < _weeks.length || _canLoadEarlier;
    return [
      Row(
        children: [
          IconButton(
            onPressed: !_loading && canShowEarlier ? _showEarlierWeek : null,
            icon: _loading && week != null
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Skeletonizer(
              enabled: week == null,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  week == null ? '0000/00/00 – 00/00' : _weekLabel(week.start),
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: !_loading && _weekIndex > 0
                ? () => _selectWeek(_weekIndex - 1)
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (week == null)
        const CharacterTopWeekHistoryChart.loading()
      else
        CharacterTopWeekHistoryChart(
          weekStart: week.start,
          samples: week.samples,
          selected: selected ?? week.samples.last,
          onSelected: (sample) => setState(() => _selected = sample),
        ),
      const SizedBox(height: 16),
      _TopWeekSampleDetails(sample: selected),
    ];
  }

  /// 格式化周次范围，跨年时显示起止年份
  ///
  /// [weekStart] 本周起点
  String _weekLabel(DateTime weekStart) {
    final firstDay = TinygrailFormatters.beijingCalendarTime(weekStart);
    final lastDay = firstDay.add(const Duration(days: 6));
    final startLabel = DateFormat('yyyy/MM/dd').format(firstDay);
    final endLabel = DateFormat(
      firstDay.year == lastDay.year ? 'MM/dd' : 'yyyy/MM/dd',
    ).format(lastDay);
    return '$startLabel – $endLabel';
  }
}

/// 当前选中的采样时间和各项萌王数据
class _TopWeekSampleDetails extends StatelessWidget {
  /// 创建快照详情
  ///
  /// [sample] 选中的上榜快照，加载时为空
  const _TopWeekSampleDetails({this.sample});

  /// 选中时点的角色数据，可为空
  final CharacterTopWeekSample? sample;

  /// 展示选中时点的完整数据
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sample = this.sample;
    final titleStyle = theme.textTheme.titleSmall;
    final labelStyle = TextStyle(color: colors.onSurfaceVariant, fontSize: 12);
    const valueStyle = TextStyle(fontWeight: FontWeight.w600);
    final defaultStyle = DefaultTextStyle.of(context).style;
    final textScaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);

    /// 固定单行高度以避免骨架切换时跳动，长文本按可用宽度缩小
    ///
    /// [text] 当前文案或骨架占位文字
    /// [style] 该行使用的文本样式
    Widget detailLine(String text, TextStyle? style) {
      final resolvedStyle = defaultStyle.merge(style);
      final painter = TextPainter(
        text: TextSpan(text: '0', style: resolvedStyle),
        textDirection: direction,
        textScaler: textScaler,
      );
      final height = painter.preferredLineHeight;
      painter.dispose();
      return SizedBox(
        height: height,
        child: FittedBox(
          alignment: AlignmentDirectional.centerStart,
          fit: BoxFit.scaleDown,
          child: Text(text, style: resolvedStyle, maxLines: 1),
        ),
      );
    }

    final values = [
      ('名次', sample == null ? null : '第 ${sample.rank} 名'),
      (
        '溢出金额',
        sample == null
            ? null
            : Formatters.tinygrailCurrencyFromDecimal(sample.extra),
      ),
      (
        '竞拍人数',
        sample == null ? null : Formatters.groupedNumber(sample.bidderCount),
      ),
      (
        '当前评估价',
        sample == null
            ? null
            : Formatters.tinygrailCurrencyFromDecimal(sample.price),
      ),
      (
        '竞拍股数',
        sample == null ? null : Formatters.groupedNumber(sample.auctionShares),
      ),
      (
        '英灵殿股数',
        sample == null ? null : Formatters.groupedNumber(sample.valhallaShares),
      ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Skeletonizer(
          enabled: sample == null,
          ignoreContainers: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              detailLine(
                sample == null
                    ? '00月00日 00:00:00'
                    : DateFormat('M月d日 HH:mm:ss').format(
                        TinygrailFormatters.beijingCalendarTime(
                          sample.observedAt,
                        ),
                      ),
                titleStyle,
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) => Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    for (final (label, value) in values)
                      SizedBox(
                        width: (constraints.maxWidth - 12) / 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            detailLine(label, labelStyle),
                            detailLine(value ?? '12,345', valueStyle),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
