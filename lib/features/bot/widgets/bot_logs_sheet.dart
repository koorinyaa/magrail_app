import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/features/bot/controller/bot_records_controller.dart';
import 'package:magrail_app/features/bot/model/bot_records.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

import 'bot_beijing_date_sheet.dart';
import 'bot_log_row.dart';
import 'bot_logs_controls.dart';
import 'bot_lookup_service.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_ui_tokens.dart';

/// 打开操作日志抽屉
///
/// [context] 当前组件树上下文
/// [controller] 已绑定当前会话的日志控制器
/// [lookup] 当前账户的圣殿封面查询与缓存
/// [onOpenCharacter] 点击角色跳转原生角色详情的回调
Future<void> showBotLogsSheet(
  BuildContext context, {
  required BotRecordsController controller,
  required BotLookupService lookup,
  required FutureOr<void> Function(
    String characterId,
    String name,
    String avatarUrl,
  )
  onOpenCharacter,
}) {
  return showAppBottomSheet<void>(
    context,
    builder: (sheetContext) => _BotLogsSheet(
      controller: controller,
      lookup: lookup,
      onOpenCharacter: onOpenCharacter,
    ),
  );
}

/// 移动端操作日志底部抽屉
class _BotLogsSheet extends StatefulWidget {
  /// 创建操作日志底部抽屉
  ///
  /// [controller] 日志控制器
  /// [lookup] 当前账户的圣殿封面查询与缓存
  /// [onOpenCharacter] 点击角色跳转回调
  const _BotLogsSheet({
    required this.controller,
    required this.lookup,
    required this.onOpenCharacter,
  });

  /// 日志控制器
  final BotRecordsController controller;

  /// 当前账户的圣殿封面查询与缓存
  final BotLookupService lookup;

  /// 点击角色跳转回调
  final FutureOr<void> Function(
    String characterId,
    String name,
    String avatarUrl,
  )
  onOpenCharacter;

  /// 创建抽屉状态
  @override
  State<_BotLogsSheet> createState() => _BotLogsSheetState();
}

/// 移动端操作日志底部抽屉状态
class _BotLogsSheetState extends State<_BotLogsSheet> {
  final SheetScrollController _scrollController = SheetScrollController();
  ModalRoute<dynamic>? _route;
  var _closingOwnRoute = false;
  BotRecordsPage? _lastLoadedPage;

  /// 初始化日志查询并监听会话变化
  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    widget.controller.addListener(_handleControllerChanged);
    unawaited(widget.controller.refresh());
  }

  /// 订阅当前抽屉路由状态，当上层路由返回且会话已失效时自动关闭自身
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    if (!widget.controller.canRead) {
      _closeOwnRouteIfCurrent();
    } else if (_route?.isCurrent == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleScroll());
    }
  }

  /// 释放滚动控制器并解除监听
  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _scrollController.dispose();
    super.dispose();
  }

  /// 响应日志分页变化与会话失效，不盲目关闭嵌套弹窗路由
  void _handleControllerChanged() {
    if (!mounted) {
      return;
    }
    if (!widget.controller.canRead) {
      _lastLoadedPage = null;
      setState(() {});
      _closeOwnRouteIfCurrent();
      return;
    }
    final currentPage = widget.controller.page;
    final receivedPage =
        currentPage != null && !identical(currentPage, _lastLoadedPage);
    _lastLoadedPage = currentPage;
    setState(() {});
    if (receivedPage) {
      // 等新批次参与布局后检查剩余高度，首批内容不足一屏时也能继续读取
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(currentPage, widget.controller.page)) {
          return;
        }
        if (currentPage.page == 1 && _scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
        _handleScroll();
      });
    }
  }

  /// 在列表尾部进入预加载范围时读取下一批日志
  void _handleScroll() {
    if (!mounted ||
        _route?.isCurrent != true ||
        !_scrollController.hasClients) {
      return;
    }
    final controller = widget.controller;
    final position = _scrollController.position;
    if (controller.canLoadMore &&
        !controller.isLoading &&
        controller.error == null &&
        position.hasContentDimensions &&
        position.extentAfter <= botListPreloadExtent) {
      unawaited(controller.loadNextPage());
    }
  }

  /// 仅当日志抽屉自身处于栈顶时关闭当前路由，避免误关日期或筛选弹窗
  void _closeOwnRouteIfCurrent() {
    if (_closingOwnRoute || !mounted) {
      return;
    }
    final route = _route ?? ModalRoute.of(context);
    if (route == null || !route.isActive || !route.isCurrent) {
      return;
    }
    _closingOwnRoute = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !route.isActive || !route.isCurrent) {
        _closingOwnRoute = false;
        return;
      }
      Navigator.of(context).pop();
    });
  }

  /// 打开任务类型筛选抽屉并在返回后再次核对会话有效性
  Future<void> _pickTask() async {
    final controller = widget.controller;
    if (!controller.canRead) {
      return;
    }
    final options = <BotSelectOption<String>>[
      const BotSelectOption(value: '', label: '全部任务'),
      for (final entry in controller.availableTasks.entries)
        BotSelectOption(value: entry.key, label: entry.value),
    ];
    final picked = await showBotOptionSheet<String>(
      context,
      title: '任务类型',
      options: options,
      selectedValue: controller.task ?? '',
    );
    if (!mounted) {
      return;
    }
    if (!controller.canRead) {
      setState(() {});
      _closeOwnRouteIfCurrent();
      return;
    }
    if (picked != null) {
      unawaited(controller.setTask(picked.isEmpty ? null : picked));
    }
  }

  /// 打开执行结果筛选抽屉并在返回后再次核对会话有效性
  Future<void> _pickStatus() async {
    final controller = widget.controller;
    if (!controller.canRead) {
      return;
    }
    final options = <BotSelectOption<String>>[
      const BotSelectOption(value: '', label: '全部结果'),
      for (final status in BotRecordStatus.values)
        BotSelectOption(value: status.name, label: status.filterLabel),
    ];
    final picked = await showBotOptionSheet<String>(
      context,
      title: '结果',
      options: options,
      selectedValue: controller.status?.name ?? '',
    );
    if (!mounted) {
      return;
    }
    if (!controller.canRead) {
      setState(() {});
      _closeOwnRouteIfCurrent();
      return;
    }
    if (picked != null) {
      final next = picked.isEmpty
          ? null
          : BotRecordStatus.values.byName(picked);
      unawaited(controller.setStatus(next));
    }
  }

  /// 打开北京时间日期范围抽屉，在返回后核对会话并一次应用两端
  Future<void> _pickDateRange() async {
    final controller = widget.controller;
    if (!controller.canRead) {
      return;
    }
    final picked = await showBotBeijingDateRangeSheet(
      context,
      from: controller.from,
      to: controller.to,
    );
    if (!mounted) {
      return;
    }
    if (!controller.canRead) {
      setState(() {});
      _closeOwnRouteIfCurrent();
      return;
    }
    if (picked == null ||
        (picked.from == controller.from && picked.to == controller.to)) {
      return;
    }
    unawaited(controller.setDates(from: picked.from, to: picked.to));
  }

  /// 安全打开角色详情并在返回后核对会话有效性，避免失效会话触发跳转或滞留旧抽屉
  ///
  /// [characterId] 角色编号
  /// [name] 角色名称
  /// [avatarUrl] 角色头像地址
  Future<void> _openCharacter(
    String characterId,
    String name,
    String avatarUrl,
  ) async {
    final controller = widget.controller;
    if (!controller.canRead) {
      return;
    }
    try {
      await widget.onOpenCharacter(characterId, name, avatarUrl);
    } finally {
      if (mounted && !controller.canRead) {
        setState(() {});
        _closeOwnRouteIfCurrent();
      }
    }
  }

  /// 构建移动端操作日志底部抽屉
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final canRead = controller.canRead;

    return BotSheetScaffold(
      title: '操作日志',
      onClose: () => Navigator.of(context).pop(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFilters(enabled: canRead),
          Divider(height: 1, thickness: 1, color: palette.border),
          Expanded(child: _buildListContent(context, canRead: canRead)),
        ],
      ),
    );
  }

  /// 构建顶部任务类型、结果状态和北京时间日期筛选区
  ///
  /// [enabled] 当前会话是否允许交互
  Widget _buildFilters({required bool enabled}) {
    final controller = widget.controller;
    final taskLabel = controller.task == null
        ? '全部任务'
        : (controller.availableTasks[controller.task] ?? '全部任务');
    final statusLabel = controller.status?.filterLabel ?? '全部结果';
    final from = controller.from;
    final to = controller.to;
    final dateLabel = switch ((from, to)) {
      (final String start, final String end) when start == end => start,
      (final String start, final String end) => '$start 至 $end',
      (final String start, null) => '$start 起',
      (null, final String end) => '截至 $end',
      (null, null) => '日期范围',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: BotLogFilterPill(
                  label: taskLabel,
                  icon: LucideIcons.listFilter,
                  active: controller.task != null,
                  onTap: enabled ? () => unawaited(_pickTask()) : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BotLogFilterPill(
                  label: statusLabel,
                  icon: LucideIcons.circleCheck,
                  active: controller.status != null,
                  onTap: enabled ? () => unawaited(_pickStatus()) : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          BotLogFilterPill(
            label: dateLabel,
            icon: LucideIcons.calendar,
            active: from != null || to != null,
            onTap: enabled ? () => unawaited(_pickDateRange()) : null,
          ),
        ],
      ),
    );
  }

  /// 构建日志主体列表及会话失效、加载、失败、空状态
  ///
  /// [context] 当前组件树上下文
  /// [canRead] 当前会话是否仍有效
  Widget _buildListContent(BuildContext context, {required bool canRead}) {
    final controller = widget.controller;
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    if (!canRead) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '当前会话已变更，请重新打开操作日志',
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 13),
          ),
        ),
      );
    }

    final items = controller.records;
    if (controller.isLoading && controller.page == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (controller.error != null && items.isEmpty && !controller.canLoadMore) {
      return Center(
        child: AppLoadFailedState(
          message: controller.error!,
          actionLabel: '重试',
          onActionPressed: () => unawaited(controller.retry()),
        ),
      );
    }
    if (items.isEmpty && !controller.canLoadMore) {
      final hasFilters =
          controller.task != null ||
          controller.status != null ||
          controller.from != null ||
          controller.to != null;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            hasFilters ? '没有符合筛选条件的记录' : '暂时没有配置或任务记录',
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 13),
          ),
        ),
      );
    }

    // 合并相邻同日记录，包括分在不同批次的记录
    final groups = <({String day, List<BotRecord> items})>[];
    for (final record in items) {
      final day = formatBotRecordTime(record.date, dateOnly: true);
      if (groups.isNotEmpty && groups.last.day == day) {
        groups.last.items.add(record);
      } else {
        groups.add((day: day, items: [record]));
      }
    }

    return Stack(
      children: [
        SheetScrollable(
          controller: _scrollController,
          child: ListView.separated(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            itemCount: groups.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (index == groups.length) {
                return BotLogsPaginationFooter(controller: controller);
              }
              final group = groups[index];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 2, bottom: 6),
                    child: Text(
                      group.day,
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.cardSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < group.items.length; i += 1) ...[
                          if (i > 0)
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: palette.border,
                            ),
                          BotLogRow(
                            key: ValueKey('log-${group.items[i].id}'),
                            record: group.items[i],
                            controller: controller,
                            lookup: widget.lookup,
                            onOpenCharacter: (id, name, avatarUrl) =>
                                unawaited(_openCharacter(id, name, avatarUrl)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        if (controller.isLoading && !controller.isLoadingMore)
          Positioned.fill(
            child: ColoredBox(
              color: palette.sheetBackground.withValues(alpha: 0.65),
              child: const Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
      ],
    );
  }
}
