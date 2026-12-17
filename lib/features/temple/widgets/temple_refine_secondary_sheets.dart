import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/features/temple/controller/temple_refine_v2_controller.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_odds_card.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_palette.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet.dart';
import 'package:magrail_app/shared/widgets/app_status_chip.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

part 'temple_refine_history_record_card.dart';

/// 列表靠近底部时预加载更早记录的距离，单位为逻辑像素
const double _historyPreloadExtent = 420;

/// 打开圣殿精炼历史二级抽屉，支持拖拽手柄与顶部下拉关闭
///
/// [context] 当前组件树上下文
/// [controller] 精炼页面状态控制器
/// [subtitle] 抽屉副标题（角色编号与名称）
/// [onReauthorize] 抽屉关闭后由主页面打开重新授权流程的回调
Future<void> showTempleRefineHistorySheet(
  BuildContext context, {
  required TempleRefineV2Controller controller,
  required String subtitle,
  required VoidCallback onReauthorize,
}) {
  return showAppBottomSheet<void>(
    context,
    builder: (sheetContext) => _TempleRefineHistorySheet(
      controller: controller,
      subtitle: subtitle,
      onReauthorize: onReauthorize,
      onClose: () => Navigator.of(sheetContext).pop(),
    ),
  );
}

/// 圣殿精炼历史二级抽屉内容
class _TempleRefineHistorySheet extends StatefulWidget {
  /// 创建精炼历史二级抽屉
  ///
  /// [controller] 精炼页面状态控制器
  /// [subtitle] 抽屉副标题
  /// [onReauthorize] 抽屉关闭后由主页面打开重新授权流程的回调
  /// [onClose] 关闭抽屉回调
  const _TempleRefineHistorySheet({
    required this.controller,
    required this.subtitle,
    required this.onReauthorize,
    required this.onClose,
  });

  /// 精炼页面状态控制器
  final TempleRefineV2Controller controller;

  /// 抽屉副标题
  final String subtitle;

  /// 抽屉关闭后由主页面打开重新授权流程的回调
  final VoidCallback onReauthorize;

  /// 关闭抽屉回调
  final VoidCallback onClose;

  /// 创建精炼历史二级抽屉状态
  @override
  State<_TempleRefineHistorySheet> createState() =>
      _TempleRefineHistorySheetState();
}

/// 圣殿精炼历史二级抽屉状态
class _TempleRefineHistorySheetState extends State<_TempleRefineHistorySheet> {
  final Set<int> _expandedRecordIds = <int>{};
  final SheetScrollController _scrollController = SheetScrollController();
  ModalRoute<dynamic>? _route;
  List<TempleRefineRecord>? _lastObservedHistory;
  bool _autoLoadCheckScheduled = false;

  /// 监听滚动位置和精炼记录变化，在列表接近底部时请求下一页
  @override
  void initState() {
    super.initState();
    _lastObservedHistory = widget.controller.history;
    _scrollController.addListener(_maybeLoadMoreHistory);
    widget.controller.addListener(_onControllerChanged);
  }

  /// 订阅当前抽屉路由状态并在路由活跃可见时安排首屏布局检查
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    if (_route?.isActive == true && _route?.isCurrent == true) {
      _scheduleAutoLoadCheck();
    }
  }

  /// 解除监听并释放抽屉滚动控制器
  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _scrollController.removeListener(_maybeLoadMoreHistory);
    _scrollController.dispose();
    super.dispose();
  }

  /// 历史列表引用变化后安排帧末复查，避免追加记录仍不足一屏时停止加载
  void _onControllerChanged() {
    if (!mounted) {
      return;
    }
    final history = widget.controller.history;
    if (identical(history, _lastObservedHistory)) {
      return;
    }
    _lastObservedHistory = history;
    _scheduleAutoLoadCheck();
  }

  /// 在当前帧结束后检查是否需要加载下一页，并请求一帧处理空闲页面
  void _scheduleAutoLoadCheck() {
    if (!mounted || _autoLoadCheckScheduled) {
      return;
    }
    _autoLoadCheckScheduled = true;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      _autoLoadCheckScheduled = false;
      _maybeLoadMoreHistory();
    });
    binding.ensureVisualUpdate();
  }

  /// 在路由可见、滚动位置已就绪且距底部不超过预加载阈值时拉取更早记录
  void _maybeLoadMoreHistory() {
    if (!mounted) {
      return;
    }
    final route = _route ?? ModalRoute.of(context);
    if (route == null || !route.isActive || !route.isCurrent) {
      return;
    }
    final controller = widget.controller;
    if (controller.sessionInvalidated ||
        controller.authExpired ||
        controller.historyError != null ||
        controller.isLoadingMoreHistory ||
        !controller.hasMoreHistory ||
        controller.panel == null ||
        controller.history.isEmpty) {
      return;
    }
    if (!_scrollController.hasClients ||
        _scrollController.positions.length != 1) {
      return;
    }
    final position = _scrollController.position;
    if (!position.hasContentDimensions ||
        !position.hasViewportDimension ||
        position.viewportDimension <= 0 ||
        position.extentAfter > _historyPreloadExtent) {
      return;
    }
    unawaited(controller.loadMoreHistory());
  }

  /// 构建精炼历史二级抽屉
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);

    return TempleRefineSheetScaffold(
      title: '精炼记录',
      subtitle: widget.subtitle,
      onClose: widget.onClose,
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final panel = widget.controller.panel;
          final history = widget.controller.history;
          final listView = ListView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            children: [
              if (widget.controller.sessionInvalidated) ...[
                TempleRefineCard(
                  backgroundColor: palette.dangerBackground,
                  borderColor: palette.dangerForeground.withValues(alpha: 0.35),
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '授权状态已变更，当前记录仅作只读展示，请关闭后重新打开。',
                    style: TextStyle(
                      color: palette.dangerForeground,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.38,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (panel != null) ...[
                _HistorySummaryCard(panel: panel),
                const SizedBox(height: 8),
              ],
              if (history.isEmpty)
                TempleRefineCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 28,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        LucideIcons.inbox,
                        size: 30,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        panel == null
                            ? '暂未获取到精炼记录'
                            : (panel.attempts > 0 ? '暂无可展示的精炼记录' : '暂无精炼记录'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        panel == null
                            ? '请返回主面板刷新精炼状态后查看'
                            : (panel.attempts > 0
                                  ? '当前返回数据中未包含明细，可返回主面板刷新精炼状态后查看'
                                  : (panel.legacy
                                        ? '早期记录不迁入当前列表，完成精炼结算后会显示在这里'
                                        : '精炼完成后可在这里查看记录')),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                for (var index = 0; index < history.length; index++) ...[
                  if (index > 0) const _HistoryListDivider(),
                  _HistoryRecordRow(
                    record: history[index],
                    expanded: _expandedRecordIds.contains(history[index].id),
                    onToggle: () {
                      final id = history[index].id;
                      setState(() {
                        if (!_expandedRecordIds.remove(id)) {
                          _expandedRecordIds.add(id);
                        }
                      });
                    },
                  ),
                ],
                const SizedBox(height: 14),
                if (widget.controller.sessionInvalidated)
                  const SizedBox.shrink()
                else if (widget.controller.authExpired)
                  Column(
                    children: [
                      Text(
                        widget.controller.historyError ?? '授权已过期，请重新授权',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.dangerForeground,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () {
                          // 先关闭当前记录抽屉，再交由主页面上下文打开重新授权页
                          widget.onClose();
                          widget.onReauthorize();
                        },
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('重新授权'),
                      ),
                    ],
                  )
                else if (widget.controller.historyError case final errorText?)
                  Column(
                    children: [
                      Text(
                        errorText,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.dangerForeground,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: widget.controller.isLoadingMoreHistory
                            ? null
                            : () => unawaited(
                                widget.controller.loadMoreHistory(),
                              ),
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('重试加载'),
                      ),
                    ],
                  )
                else if (widget.controller.isLoadingMoreHistory)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Center(
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                else if (widget.controller.hasMoreHistory)
                  const SizedBox.shrink()
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      '已加载全部记录',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ],
          );

          return NotificationListener<ScrollMetricsNotification>(
            onNotification: (notification) {
              if (notification.depth == 0 &&
                  notification.metrics.axis == Axis.vertical &&
                  notification.metrics.extentAfter <= _historyPreloadExtent) {
                _scheduleAutoLoadCheck();
              }
              return false;
            },
            child: SheetScrollable(
              controller: _scrollController,
              child: listView,
            ),
          );
        },
      ),
    );
  }
}

/// 精炼历史列表项之间的细分隔线
class _HistoryListDivider extends StatelessWidget {
  /// 创建精炼历史列表细分隔线
  const _HistoryListDivider();

  /// 构建精炼历史列表细分隔线
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return Divider(
      height: 1,
      thickness: 0.6,
      color: colorScheme.outlineVariant.withValues(alpha: isDark ? 0.32 : 0.56),
    );
  }
}

/// 精炼历史顶部汇总栏，紧凑均分展示累计次数、总花费与最高等级
class _HistorySummaryCard extends StatelessWidget {
  /// 创建精炼历史顶部汇总栏
  ///
  /// [panel] 当前精炼面板数据
  const _HistorySummaryCard({required this.panel});

  /// 当前精炼面板数据
  final TempleRefinePanel panel;

  /// 构建精炼历史顶部汇总栏
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final dividerColor = colorScheme.outlineVariant.withValues(
      alpha: palette.isDark ? 0.32 : 0.56,
    );
    final attemptsText = '${Formatters.groupedNumber(panel.attempts)} 次';
    final totalCostText = Formatters.tinygrailCompactBigIntCurrency(
      panel.totalCost,
    );
    final peakText = '+${panel.peak}';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.subtleSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(1.0);
            if (constraints.maxWidth < 240 || textScale > 1.5) {
              return Wrap(
                spacing: 16,
                runSpacing: 10,
                children: [
                  _SummaryStatItem(
                    label: '累计次数',
                    value: attemptsText,
                    centered: false,
                  ),
                  _SummaryStatItem(
                    label: '总花费',
                    value: totalCostText,
                    centered: false,
                  ),
                  _SummaryStatItem(
                    label: '最高等级',
                    value: peakText,
                    centered: false,
                  ),
                ],
              );
            }

            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _SummaryStatItem(label: '累计次数', value: attemptsText),
                  ),
                  VerticalDivider(
                    width: 16,
                    thickness: 0.6,
                    indent: 4,
                    endIndent: 4,
                    color: dividerColor,
                  ),
                  Expanded(
                    child: _SummaryStatItem(label: '总花费', value: totalCostText),
                  ),
                  VerticalDivider(
                    width: 16,
                    thickness: 0.6,
                    indent: 4,
                    endIndent: 4,
                    color: dividerColor,
                  ),
                  Expanded(
                    child: _SummaryStatItem(label: '最高等级', value: peakText),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 汇总栏内的单项指标
class _SummaryStatItem extends StatelessWidget {
  /// 创建汇总单项指标
  ///
  /// [label] 指标标题
  /// [value] 指标数值
  /// [centered] 是否居中对齐并按可用宽度自适应缩放数值，窄屏折行时为 false
  const _SummaryStatItem({
    required this.label,
    required this.value,
    this.centered = true,
  });

  /// 指标标题
  final String label;

  /// 指标数值
  final String value;

  /// 是否居中对齐并按可用宽度自适应缩放数值
  final bool centered;

  /// 构建汇总单项指标
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final valueText = Text(
      value,
      maxLines: centered ? 1 : null,
      softWrap: !centered,
      textAlign: centered ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 15,
        fontWeight: FontWeight.w800,
        height: 1.2,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    return Column(
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        if (centered)
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: valueText,
          )
        else
          valueText,
      ],
    );
  }
}
