import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 为主导航底栏采样后方内容，并在图片更新后重新判断明暗
class MainNavigationGlassBody extends StatelessWidget {
  /// 创建主导航画面采样区域
  ///
  /// [key] Flutter 组件标识
  /// [backgroundColor] 内容未覆盖区域的页面背景色
  /// [content] 铺满页面的内容，不包含底栏
  /// [navigation] 悬浮在内容上方的底栏，不参与采样
  const MainNavigationGlassBody({
    super.key,
    required this.backgroundColor,
    required this.content,
    required this.navigation,
  });

  /// 内容未覆盖区域的页面背景色
  final Color backgroundColor;

  /// 铺满页面的内容，不包含底栏
  final Widget content;

  /// 悬浮在内容上方的底栏，不参与采样
  final Widget navigation;

  /// 构建底栏与内容共用的采样作用域
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return GlassContentAwareScope(
      backgroundColor: backgroundColor,
      child: Stack(
        children: [
          Positioned.fill(
            child: _MainNavigationContentObserver(
              child: GlassContentAwareContent(
                child: ColoredBox(color: backgroundColor, child: content),
              ),
            ),
          ),
          navigation,
        ],
      ),
    );
  }
}

/// 观察内容的绘制变化，补充滚动之外的图片更新通知
class _MainNavigationContentObserver extends SingleChildRenderObjectWidget {
  /// 创建内容绘制观察组件
  ///
  /// [child] 需要观察的页面内容
  const _MainNavigationContentObserver({required super.child});

  /// 创建内容绘制观察对象
  ///
  /// [context] 当前组件树上下文
  @override
  _RenderMainNavigationContentObserver createRenderObject(
    BuildContext context,
  ) {
    return _RenderMainNavigationContentObserver(
      onContentChanged: GlassContentAwareScope.maybeOf(context)?.requestSample,
    );
  }

  /// 更新内容所属作用域的采样回调
  ///
  /// [context] 当前组件树上下文
  /// [renderObject] 已创建的内容绘制观察对象
  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMainNavigationContentObserver renderObject,
  ) {
    renderObject.onContentChanged = GlassContentAwareScope.maybeOf(
      context,
    )?.requestSample;
  }
}

/// 合并图片绘制与淡入变化，内容静止时停止请求采样
class _RenderMainNavigationContentObserver extends RenderRepaintBoundary {
  /// 创建内容绘制观察对象
  ///
  /// [onContentChanged] 合并画面更新后请求重新采样的回调，可为空
  _RenderMainNavigationContentObserver({required this.onContentChanged});

  /// 合并画面更新后请求重新采样的回调，可为空
  VoidCallback? onContentChanged;

  // 与作用域默认的滚动采样间隔一致，GIF 连续换帧时也只合并发送通知
  static const _sampleInterval = Duration(milliseconds: 180);
  List<Object?> _paintSnapshot = const [];
  VoidCallback? _removeCompositionCallback;
  Timer? _sampleTimer;

  /// 绑定内容图层的合成观察回调
  ///
  /// [oldLayer] 可复用的内容图层，可为空
  @override
  OffsetLayer updateCompositedLayer({
    required covariant OffsetLayer? oldLayer,
  }) {
    final contentLayer = super.updateCompositedLayer(oldLayer: oldLayer);
    _observeLayer(contentLayer);
    return contentLayer;
  }

  /// 重新挂载时恢复保留图层的观察
  ///
  /// [owner] 管理当前渲染树的管线
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    final contentLayer = layer;
    if (contentLayer != null) _observeLayer(contentLayer);
  }

  /// 离开渲染树时取消尚未执行的通知并释放图层观察
  @override
  void detach() {
    _stopObserving();
    super.detach();
  }

  /// 释放延迟通知与图层观察
  @override
  void dispose() {
    _stopObserving();
    super.dispose();
  }

  /// 为当前内容图层注册唯一的合成回调
  ///
  /// [contentLayer] 需要观察的内容图层
  void _observeLayer(ContainerLayer contentLayer) {
    _removeCompositionCallback?.call();
    _removeCompositionCallback = contentLayer.addCompositionCallback(
      _handleComposition,
    );
  }

  /// 仅在绘制记录或图片淡入透明度变化后安排采样
  ///
  /// [contentLayer] 本次参与合成的内容图层
  void _handleComposition(Layer contentLayer) {
    if (!attached || !contentLayer.attached) return;
    final snapshot = <Object?>[];
    _collectPaintSnapshot(contentLayer, snapshot);
    // 采样本身也会合成图层，只比较实际画面变化，避免采样不断触发自身
    if (listEquals(_paintSnapshot, snapshot)) return;
    _paintSnapshot = snapshot;
    _sampleTimer ??= Timer(_sampleInterval, () {
      _sampleTimer = null;
      if (attached) onContentChanged?.call();
    });
  }

  /// 收集嵌套绘制边界内的图片绘制记录与淡入透明度
  ///
  /// [contentLayer] 当前遍历到的内容图层
  /// [snapshot] 按图层顺序保存的画面记录
  void _collectPaintSnapshot(Layer contentLayer, List<Object?> snapshot) {
    if (contentLayer is PictureLayer) {
      snapshot.add(contentLayer.picture);
    } else if (contentLayer is OpacityLayer) {
      snapshot.add(contentLayer);
      snapshot.add(contentLayer.alpha);
    }
    if (contentLayer is ContainerLayer) {
      var child = contentLayer.firstChild;
      while (child != null) {
        _collectPaintSnapshot(child, snapshot);
        child = child.nextSibling;
      }
    }
  }

  /// 清理尚未执行的采样请求和保留的画面记录
  void _stopObserving() {
    _sampleTimer?.cancel();
    _sampleTimer = null;
    _removeCompositionCallback?.call();
    _removeCompositionCallback = null;
    _paintSnapshot = const [];
  }
}
