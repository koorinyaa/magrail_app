import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:magrail_app/features/user/widgets/user_temple_responsive_grid.dart';

/// 在抽屉的滚动视口中按网格展示并排序已选圣殿
class BotSelectedTempleGrid extends StatefulWidget {
  /// 创建可长按排序的已选圣殿网格
  ///
  /// [key] Flutter 组件标识
  /// [ids] 按优先级排列的圣殿角色 ID
  /// [itemBuilder] 按角色 ID 和卡片宽度构建圣殿条目
  /// [onReorder] 传递原下标及移除原项后的插入下标
  const BotSelectedTempleGrid({
    super.key,
    required this.ids,
    required this.itemBuilder,
    required this.onReorder,
  });

  /// 按优先级排列的圣殿角色 ID
  final List<String> ids;

  /// 按角色 ID 和卡片宽度构建圣殿条目
  final Widget Function(BuildContext context, String id, double width)
  itemBuilder;

  /// 传递原下标及移除原项后的插入下标
  final void Function(int oldIndex, int newIndex) onReorder;

  /// 创建网格的拖动与边缘滚动状态
  @override
  State<BotSelectedTempleGrid> createState() => _BotSelectedTempleGridState();
}

/// 在拖动期间跟踪源卡、指针和外层滚动位置
class _BotSelectedTempleGridState extends State<BotSelectedTempleGrid> {
  final _gridKey = GlobalKey();
  EdgeDraggingAutoScroller? _autoScroller;
  String? _draggingId;
  Offset? _dragAnchor;
  Offset? _lastPointer;
  int? _previewIndex;
  List<String>? _initialOrder;

  /// 绑定抽屉正文的纵向滚动视口
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
    if (scrollable == _autoScroller?.scrollable) {
      return;
    }
    _autoScroller?.stopAutoScroll();
    _autoScroller = scrollable == null
        ? null
        : EdgeDraggingAutoScroller(
            scrollable,
            velocityScalar: 50,
            onScrollViewScrolled: _updatePreview,
          );
  }

  /// 外部草稿变化后取消尚未提交的拖动预览
  ///
  /// [oldWidget] 上一次构建的网格
  @override
  void didUpdateWidget(BotSelectedTempleGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_draggingId != null && !listEquals(_initialOrder, widget.ids)) {
      _clearDrag();
    }
  }

  /// 释放网格时停止外层自动滚动
  @override
  void dispose() {
    _autoScroller?.stopAutoScroll();
    super.dispose();
  }

  /// 移动预览槽位，并在指针接近可见边缘时滚动外层视口
  ///
  /// [id] 正在拖动的圣殿角色 ID
  /// [details] 当前拖动位置
  void _updateDrag(String id, DragUpdateDetails details) {
    if (id != _draggingId) {
      return;
    }
    _lastPointer = details.globalPosition;
    _updatePreview();
    final scroller = _autoScroller;
    final viewport = scroller?.scrollable.context.findRenderObject();
    if (scroller == null ||
        viewport is! RenderBox ||
        !viewport.hasSize ||
        viewport.size.isEmpty) {
      return;
    }
    // 以指针附近的区域触发滚动，避免大卡片超过横屏下的可见高度
    scroller.startAutoScrollIfNecessary(
      Rect.fromCenter(
        center: details.globalPosition,
        width: math.min(1.0, viewport.size.width),
        height: math.min(64.0, viewport.size.height),
      ),
    );
  }

  /// 指针移动或视口滚动后，重新确定预览槽位
  void _updatePreview() {
    final pointer = _lastPointer;
    if (!mounted || _draggingId == null || pointer == null) {
      return;
    }
    final index = _slotAt(pointer);
    if (index != null && index != _previewIndex) {
      setState(() => _previewIndex = index);
    }
  }

  /// 按固定网格槽位命中，避免受正在让位的卡片位置影响
  ///
  /// [pointer] 指针的全局坐标
  int? _slotAt(Offset pointer) {
    final grid = _gridKey.currentContext?.findRenderObject();
    if (grid is! RenderBox || !grid.hasSize) {
      return null;
    }
    final viewport = _autoScroller?.scrollable.context.findRenderObject();
    if (viewport is RenderBox &&
        (!viewport.hasSize ||
            !(Offset.zero & viewport.size).contains(
              viewport.globalToLocal(pointer),
            ))) {
      return null;
    }
    final local = grid.globalToLocal(pointer);
    if (!(Offset.zero & grid.size).contains(local)) {
      return null;
    }
    final metrics = _resolveMetrics(grid.size.width);
    final fromStart = Directionality.of(context) == TextDirection.rtl
        ? grid.size.width - local.dx
        : local.dx;
    final columnExtent =
        metrics.cardWidth + UserTempleResponsiveGrid.crossAxisSpacing;
    final row = local.dy ~/ metrics.rowExtent;
    final column = fromStart ~/ columnExtent;
    final index = row * metrics.crossAxisCount + column;
    if (column >= metrics.crossAxisCount ||
        index >= widget.ids.length ||
        fromStart - column * columnExtent >= metrics.cardWidth ||
        local.dy - row * metrics.rowExtent >= metrics.cardHeight) {
      return null;
    }
    return index;
  }

  /// 松手时核对最后位置，有效放下才更新外部草稿
  ///
  /// [details] 放下的圣殿角色 ID 和拖动位置
  void _drop(DragTargetDetails<String> details) {
    final anchor = _dragAnchor;
    if (details.data != _draggingId ||
        anchor == null ||
        !listEquals(_initialOrder, widget.ids)) {
      return;
    }
    // Flutter 返回拖动预览左上角，加回按下位置相对卡片的偏移
    final pointer = details.offset + anchor;
    final sourceIndex = widget.ids.indexOf(details.data);
    final index = _slotAt(pointer);
    if (sourceIndex >= 0 && index != null && index != sourceIndex) {
      widget.onReorder(sourceIndex, index);
    }
  }

  /// 完成或取消拖动并停止外层自动滚动
  ///
  /// [id] 结束拖动的圣殿角色 ID
  void _finishDrag(String id) {
    if (!mounted || id != _draggingId) {
      return;
    }
    setState(_clearDrag);
  }

  /// 停止滚动并清除临时排序状态
  void _clearDrag() {
    _autoScroller?.stopAutoScroll();
    _draggingId = null;
    _dragAnchor = null;
    _lastPointer = null;
    _previewIndex = null;
    _initialOrder = null;
  }

  /// 从父抽屉已扣除留白的可用宽度计算卡片尺寸
  ///
  /// [width] 网格实际可用宽度
  UserTempleGridMetrics _resolveMetrics(double width) {
    return UserTempleResponsiveGrid.resolveMetrics(
      width + UserTempleResponsiveGrid.horizontalPadding * 2,
      0,
    );
  }

  /// 构建卡片按临时优先级平滑让位的已选网格
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    final ids = [...widget.ids];
    final dragging = _draggingId;
    final previewIndex = _previewIndex;
    if (dragging != null &&
        previewIndex != null &&
        previewIndex < ids.length &&
        ids.remove(dragging)) {
      ids.insert(previewIndex, dragging);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final metrics = _resolveMetrics(constraints.maxWidth);
        final columnExtent =
            metrics.cardWidth + UserTempleResponsiveGrid.crossAxisSpacing;
        return DragTarget<String>(
          onWillAcceptWithDetails: (details) =>
              widget.ids.contains(details.data),
          onAcceptWithDetails: _drop,
          builder: (context, _, _) => SizedBox(
            width: constraints.maxWidth,
            height: metrics.gridExtent(ids.length),
            child: Stack(
              key: _gridKey,
              clipBehavior: Clip.none,
              children: [
                for (var index = 0; index < ids.length; index += 1)
                  AnimatedPositionedDirectional(
                    key: ValueKey(ids[index]),
                    duration: duration,
                    curve: Curves.easeInOut,
                    start: (index % metrics.crossAxisCount) * columnExtent,
                    top: (index ~/ metrics.crossAxisCount) * metrics.rowExtent,
                    width: metrics.cardWidth,
                    height: metrics.cardHeight,
                    child: _buildTile(context, ids[index], metrics),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 构建可长按的卡片及拖动期间的等尺寸占位
  ///
  /// [context] 当前组件树上下文
  /// [id] 当前圣殿角色 ID
  /// [metrics] 当前网格的卡片尺寸
  Widget _buildTile(
    BuildContext context,
    String id,
    UserTempleGridMetrics metrics,
  ) {
    final card = widget.itemBuilder(context, id, metrics.cardWidth);
    return LongPressDraggable<String>(
      data: id,
      maxSimultaneousDrags: _draggingId == null ? 1 : 0,
      hitTestBehavior: HitTestBehavior.opaque,
      dragAnchorStrategy: (draggable, context, position) {
        final anchor = childDragAnchorStrategy(draggable, context, position);
        if (_draggingId == null) {
          _dragAnchor = anchor;
        }
        return anchor;
      },
      onDragStarted: () {
        if (_draggingId == null) {
          setState(() {
            _draggingId = id;
            _initialOrder = List<String>.of(widget.ids);
          });
        }
      },
      onDragUpdate: (details) => _updateDrag(id, details),
      onDragCompleted: () => _finishDrag(id),
      onDraggableCanceled: (_, _) => _finishDrag(id),
      feedback: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          width: metrics.cardWidth,
          height: metrics.cardHeight,
          child: card,
        ),
      ),
      childWhenDragging: const SizedBox.expand(),
      child: card,
    );
  }
}
