import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/features/chara/top_week/model/character_top_week_history.dart';
import 'package:magrail_app/features/chara/widgets/character_pill_tab_bar.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 切换查看当前角色的名次、溢出金额和竞拍人数
class CharacterTopWeekHistoryChart extends StatefulWidget {
  /// 创建支持点按和横向拖动选点的萌王记录图表
  ///
  /// [key] Flutter 组件标识
  /// [weekStart] 本周起点的 UTC 时点
  /// [samples] 按采样时间升序排列的当前角色快照，至少有一条
  /// [selected] 当前选中的快照
  /// [onSelected] 选中其他快照时的回调
  const CharacterTopWeekHistoryChart({
    super.key,
    required DateTime this.weekStart,
    required this.samples,
    required CharacterTopWeekSample this.selected,
    required ValueChanged<CharacterTopWeekSample> this.onSelected,
  });

  /// 创建与有记录时等高的图表骨架
  ///
  /// [key] Flutter 组件标识
  const CharacterTopWeekHistoryChart.loading({super.key})
    : weekStart = null,
      samples = const [],
      selected = null,
      onSelected = null;

  /// 本周起点的 UTC 时点，加载时为空
  final DateTime? weekStart;

  /// 当前角色按采样时间升序排列的上榜记录
  final List<CharacterTopWeekSample> samples;

  /// 当前选中的榜单快照，加载时为空
  final CharacterTopWeekSample? selected;

  /// 选中其他采样时间时的回调，加载时为空
  final ValueChanged<CharacterTopWeekSample>? onSelected;

  /// 创建萌王记录图表状态
  @override
  State<CharacterTopWeekHistoryChart> createState() =>
      _CharacterTopWeekHistoryChartState();
}

/// 保存当前指标，切换时沿用已经选中的采样点
class _CharacterTopWeekHistoryChartState
    extends State<CharacterTopWeekHistoryChart> {
  var _series = _TopWeekSeries.rank;

  /// 构建指标切换栏和当前指标的折线图
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final samples = widget.samples;
    final weekStart = widget.weekStart;
    final isLoading = weekStart == null;
    final textScaler = MediaQuery.textScalerOf(context);
    final axisStyle = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
      fontSize: 10,
    );
    final gapBefore = <int>{
      for (var index = 1; index < samples.length; index++)
        if (!areAdjacentTopWeekSlots(
          samples[index - 1].slot,
          samples[index].slot,
        ))
          index,
    };
    final isolatedX = <double>{
      for (var index = 0; index < samples.length; index++)
        if ((index == 0 || gapBefore.contains(index)) &&
            (index == samples.length - 1 || gapBefore.contains(index + 1)))
          _x(samples[index]),
    };
    final dateFormat = DateFormat('M/d');
    final weekDate = isLoading
        ? null
        : TinygrailFormatters.beijingCalendarTime(weekStart);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 16, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 切换指标时使用相同的纵轴宽度，使选中时点的位置保持一致
            final axisWidth = math.min(
              textScaler.scale(52) + 6,
              constraints.maxWidth * 0.31,
            );
            final dateTitles = SideTitles(
              showTitles: true,
              interval: constraints.maxWidth - axisWidth < 160 ? 3 : 2,
              maxIncluded: false,
              reservedSize: textScaler.scale(12) + 10,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                space: 6,
                fitInside: SideTitleFitInsideData.fromTitleMeta(
                  meta,
                  distanceFromEdge: 0,
                ),
                child: Text(
                  dateFormat.format(
                    weekDate!.add(Duration(days: value.round())),
                  ),
                  style: axisStyle,
                ),
              ),
            );

            /// 将触点换算成绘图区的横坐标并更新选中时点
            ///
            /// [x] 触点在图表中的横坐标
            void selectAt(double x) =>
                _selectAt(x - axisWidth, constraints.maxWidth - axisWidth);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Skeletonizer(
                  enabled: isLoading,
                  child: DefaultTabController(
                    length: _TopWeekSeries.values.length,
                    initialIndex: _series.index,
                    animationDuration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : null,
                    child: CharacterPillTabBar(
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      tabs: [
                        for (final series in _TopWeekSeries.values)
                          Tab(
                            height: math.max(30, textScaler.scale(12) + 12),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(series.label, maxLines: 1),
                            ),
                          ),
                      ],
                      onTap: (index) {
                        final series = _TopWeekSeries.values[index];
                        if (series != _series) {
                          setState(() => _series = series);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 224 + dateTitles.reservedSize,
                  child: isLoading
                      ? const Skeletonizer.zone(
                          child: Bone(width: double.infinity, uniRadius: 10),
                        )
                      : GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (details) =>
                              selectAt(details.localPosition.dx),
                          onHorizontalDragStart: (details) =>
                              selectAt(details.localPosition.dx),
                          onHorizontalDragUpdate: (details) =>
                              selectAt(details.localPosition.dx),
                          child: LineChart(
                            _chartData(
                              series: _series,
                              colors: colors,
                              axisWidth: axisWidth,
                              axisStyle: axisStyle,
                              dateTitles: dateTitles,
                              gapBefore: gapBefore,
                              isolatedX: isolatedX,
                            ),
                            duration: Duration.zero,
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 配置单个指标的纵轴、折线和同步选中标记
  ///
  /// [series] 当前绘制的指标
  /// [colors] 当前主题色板
  /// [axisWidth] 纵轴宽度
  /// [axisStyle] 坐标轴刻度样式
  /// [dateTitles] 日期横轴刻度
  /// [gapBefore] 与前一个时点之间缺少快照的条目下标
  /// [isolatedX] 没有相邻采样点的横坐标
  LineChartData _chartData({
    required _TopWeekSeries series,
    required ColorScheme colors,
    required double axisWidth,
    required TextStyle? axisStyle,
    required SideTitles dateTitles,
    required Set<int> gapBefore,
    required Set<double> isolatedX,
  }) {
    final samples = widget.samples;
    final values = samples.map(series.plotValue).toList(growable: false);
    final axis = series.axisFor(values);
    final selectedX = _x(widget.selected!);
    final color = series.color(colors.brightness);
    final isAmount = series == _TopWeekSeries.extra;
    final isBidderCount = series == _TopWeekSeries.bidderCount;
    final grid = FlLine(
      color: colors.outlineVariant.withValues(
        alpha: isBidderCount ? 0.34 : 0.55,
      ),
      strokeWidth: 1,
    );
    final showZeroLine = isAmount && values.any((value) => value < 0);

    return LineChartData(
      minX: 0,
      maxX: DateTime.daysPerWeek.toDouble(),
      minY: axis.min,
      maxY: axis.max,
      baselineY: axis.baseline,
      borderData: FlBorderData(show: false),
      gridData: FlGridData(
        drawVerticalLine: false,
        horizontalInterval: axis.interval,
        checkToShowHorizontalLine: (value) =>
            !showZeroLine || value.abs() > axis.interval * 0.0001,
        getDrawingHorizontalLine: (_) => grid,
      ),
      titlesData: FlTitlesData(
        rightTitles: const AxisTitles(),
        topTitles: const AxisTitles(),
        bottomTitles: AxisTitles(sideTitles: dateTitles),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: axisWidth,
            interval: axis.interval,
            minIncluded: false,
            maxIncluded: false,
            getTitlesWidget: (value, meta) => SideTitleWidget(
              meta: meta,
              space: 6,
              fitInside: SideTitleFitInsideData.fromTitleMeta(
                meta,
                distanceFromEdge: 0,
              ),
              child: SizedBox(
                width: math.max(0, axisWidth - 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(series.axisLabel(value), style: axisStyle),
                ),
              ),
            ),
          ),
        ),
      ),
      extraLinesData: ExtraLinesData(
        horizontalLines: [
          if (showZeroLine)
            HorizontalLine(y: 0, color: colors.outline, strokeWidth: 1),
        ],
        verticalLines: [
          VerticalLine(
            x: selectedX,
            color: colors.outline,
            strokeWidth: 1,
            dashArray: const [3, 4],
          ),
        ],
      ),
      // 由外层处理横向手势，纵向手势交给抽屉滚动
      lineTouchData: const LineTouchData(enabled: false),
      lineBarsData: [
        LineChartBarData(
          spots: [
            for (var index = 0; index < samples.length; index++) ...[
              if (gapBefore.contains(index)) FlSpot.nullSpot,
              FlSpot(_x(samples[index]), values[index]),
            ],
          ],
          color: color,
          barWidth: isBidderCount ? 1.5 : 2,
          isCurved: isBidderCount,
          // 降低曲线平滑度，避免采样密集时折线向较早的时间折回
          curveSmoothness: 0.14,
          preventCurveOverShooting: isBidderCount,
          preventCurveOvershootingThreshold: 0,
          isStrokeCapRound: true,
          isStrokeJoinRound: true,
          isStepLineChart: series == _TopWeekSeries.rank,
          // 名次在下一个采样点处才改变，保留缺失区间的断线
          lineChartStepData: const LineChartStepData(
            stepDirection: LineChartStepData.stepDirectionForward,
          ),
          // 金额的正负区间各自填色至零线，避免面积跨过零值
          belowBarData: isAmount
              ? BarAreaData(
                  show: true,
                  applyCutOffY: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [color.withValues(alpha: 0.16), Colors.transparent],
                  ),
                )
              : null,
          aboveBarData: showZeroLine
              ? BarAreaData(
                  show: true,
                  applyCutOffY: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, color.withValues(alpha: 0.16)],
                  ),
                )
              : null,
          dotData: FlDotData(
            checkToShowDot: (spot, _) =>
                spot.x == selectedX || isolatedX.contains(spot.x),
            getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
              radius: spot.x == selectedX ? 4 : 2.5,
              color: color,
              strokeColor: colors.surfaceContainerLow,
              strokeWidth: spot.x == selectedX ? 1.5 : 0,
            ),
          ),
        ),
      ],
    );
  }

  /// 用距周起点的天数定位样本，保留一天之内的采样间隔
  ///
  /// [sample] 要定位的角色快照
  double _x(CharacterTopWeekSample sample) =>
      sample.slot.difference(widget.weekStart!).inSeconds /
      Duration.secondsPerDay;

  /// 选中计划采样时间距触点最近的快照
  ///
  /// [x] 触点在绘图区的横坐标
  /// [width] 绘图区宽度
  void _selectAt(double x, double width) {
    if (width <= 0) {
      return;
    }
    final samples = widget.samples;
    final target = (x / width).clamp(0.0, 1.0) * DateTime.daysPerWeek;
    var nearest = samples.first;
    var distance = (_x(nearest) - target).abs();
    for (final sample in samples.skip(1)) {
      final candidateDistance = (_x(sample) - target).abs();
      if (candidateDistance < distance) {
        nearest = sample;
        distance = candidateDistance;
      }
    }
    if (nearest != widget.selected) {
      widget.onSelected?.call(nearest);
    }
  }
}

/// 萌王记录各图的名称、颜色和纵轴规则
enum _TopWeekSeries {
  /// 总榜名次
  rank('名次', Color(0xFF6D28D9), Color(0xFFC4B5FD)),

  /// 溢出金额
  extra('溢出金额', Color(0xFF0F766E), Color(0xFF5EEAD4)),

  /// 竞拍人数
  bidderCount('竞拍人数', Color(0xFFB45309), Color(0xFFFCD34D));

  /// 创建图表指标
  ///
  /// [label] 图表标题
  /// [_lightColor] 日间折线颜色
  /// [_darkColor] 夜间折线颜色
  const _TopWeekSeries(this.label, this._lightColor, this._darkColor);

  /// 图表标题
  final String label;
  final Color _lightColor;
  final Color _darkColor;

  /// 按当前主题选择折线颜色
  ///
  /// [brightness] 当前主题亮度
  Color color(Brightness brightness) =>
      brightness == Brightness.dark ? _darkColor : _lightColor;

  /// 取当前指标的纵坐标，名次取负值使第 1 名处于最上方
  ///
  /// [sample] 一次上榜快照
  double plotValue(CharacterTopWeekSample sample) => switch (this) {
    rank => -sample.rank.toDouble(),
    extra => double.parse(sample.extra),
    bidderCount => sample.bidderCount.toDouble(),
  };

  /// 按业务单位显示纵轴刻度
  ///
  /// [value] 绘图区数值
  String axisLabel(double value) => switch (this) {
    rank => Formatters.groupedNumber(-value.round()),
    extra => Formatters.tinygrailCompactCurrency(value),
    bidderCount => Formatters.groupedNumber(value.round()),
  };

  /// 根据当周范围计算刻度，名次和人数始终使用整数间隔
  ///
  /// [values] 当前指标在整周采样时点的绘图数值
  ({double min, double max, double baseline, double interval}) axisFor(
    List<double> values,
  ) {
    final baseline = this == rank ? -1.0 : 0.0;
    final low = values.fold(this == rank ? -2.0 : 0.0, math.min);
    final high = values.fold(baseline, math.max);
    final minStep = this == extra ? 0.01 : 1.0;
    final targetStep = math.max((high - low) / 3, minStep);
    final magnitude = math
        .pow(10, (math.log(targetStep) / math.ln10).floor())
        .toDouble();
    final unit = switch (targetStep / magnitude) {
      <= 1 => 1,
      <= 2 => 2,
      <= 5 => 5,
      _ => 10,
    };
    final interval = math.max(magnitude * unit, minStep);
    final first = baseline + ((low - baseline) / interval).floor() * interval;
    final last = baseline + ((high - baseline) / interval).ceil() * interval;
    // 上下预留少量空间，避免边界值的选中点贴住图表边缘
    final padding = interval * 0.22;
    return (
      min: first - padding,
      max: math.max(last, first + interval) + padding,
      baseline: baseline,
      interval: interval,
    );
  }
}
