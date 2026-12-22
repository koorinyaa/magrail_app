import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

/// 在当前导航栈打开带背景叠层转场与单一停靠点的底部抽屉
///
/// [context] 当前组件树上下文
/// [builder] 抽屉正文构建器
/// [barrierDismissible] 是否允许点击遮罩关闭
/// [swipeDismissible] 是否允许拖动抽屉和下拉关闭
/// [physics] 抽屉的拖动规则，默认在滚动边缘停止
Future<T?> showAppBottomSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool swipeDismissible = true,
  SheetPhysics physics = const ClampingSheetPhysics(),
}) => Navigator.of(context).push<T>(
  _createAppBottomSheetRoute<T>(
    context,
    builder: builder,
    barrierDismissible: barrierDismissible,
    swipeDismissible: swipeDismissible,
    physics: physics,
  ),
);

/// 在声明式导航中复用共用抽屉的转场、高度与手势规则
class AppBottomSheetPage<T> extends Page<T> {
  /// 创建抽屉页面
  ///
  /// [key] 导航页面标识
  /// [child] 抽屉内容
  /// [swipeDismissible] 是否允许下拉关闭
  const AppBottomSheetPage({
    super.key,
    required this.child,
    this.swipeDismissible = true,
  });

  /// 抽屉内容
  final Widget child;

  /// 是否允许下拉关闭
  final bool swipeDismissible;

  /// 按共用规则创建抽屉路由
  ///
  /// [context] 当前导航上下文
  @override
  Route<T> createRoute(BuildContext context) => _createAppBottomSheetRoute<T>(
    context,
    builder: (_) => child,
    swipeDismissible: swipeDismissible,
    settings: this,
  );
}

/// 为命令式与声明式入口创建相同的抽屉路由
///
/// [context] 当前导航上下文
/// [builder] 抽屉正文构建器
/// [barrierDismissible] 是否允许点击遮罩关闭
/// [swipeDismissible] 是否允许下拉关闭
/// [physics] 抽屉拖动规则
/// [settings] 声明式导航页面配置，可为空
Route<T> _createAppBottomSheetRoute<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool swipeDismissible = true,
  SheetPhysics physics = const ClampingSheetPhysics(),
  RouteSettings? settings,
}) {
  final barrierLabel = MaterialLocalizations.of(
    context,
  ).modalBarrierDismissLabel;
  const fullDetent = SheetOffset(1);

  return _AppBottomSheetRoute<T>(
    settings: settings,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierLabel,
    swipeDismissible: swipeDismissible,
    viewportBuilder: (viewportContext, preferredTopInset, child) {
      final mediaQuery = MediaQuery.of(viewportContext);
      final viewInsetsBottom = mediaQuery.viewInsets.bottom;
      final maxTopPadding = math.max(
        0.0,
        mediaQuery.size.height - viewInsetsBottom,
      );
      final topPadding = math.min(preferredTopInset, maxTopPadding);

      // 由视口统一承接顶部安全留白与底部键盘避让，避免抽屉内部重复叠加底部内边距
      return SheetViewport(
        padding: EdgeInsets.only(top: topPadding, bottom: viewInsetsBottom),
        child: child,
      );
    },
    builder: (sheetContext) {
      final mediaQuery = MediaQuery.of(sheetContext);
      const topGap = 32.0;
      final isLandscape = mediaQuery.orientation == Orientation.landscape;
      final availableHeight = math.max(
        0.0,
        mediaQuery.size.height - mediaQuery.viewPadding.top - topGap,
      );
      final fraction = isLandscape ? 0.92 : 0.9;
      final maxHeight = availableHeight
          .clamp(0.0, mediaQuery.size.height * fraction)
          .toDouble();

      return Sheet(
        initialOffset: fullDetent,
        snapGrid: const SheetSnapGrid.single(snap: fullDetent),
        physics: physics,
        scrollConfiguration: swipeDismissible
            ? const SheetScrollConfiguration()
            : SheetScrollConfiguration.disabled,
        dragConfiguration: swipeDismissible
            ? const SheetDragConfiguration()
            : SheetDragConfiguration.disabled,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          // 抽屉库使用独立的 Material 类型，Flutter 控件需要自己的 Material 祖先
          child: Material(
            type: MaterialType.transparency,
            child: Builder(builder: builder),
          ),
        ),
      );
    },
  );
}

/// 标记正在由抽屉管理叠层转场的背景页面
class AppBottomSheetBackdrop extends InheritedWidget {
  /// 标记抽屉下方的页面转场
  ///
  /// [child] 背景页面的原转场组件
  const AppBottomSheetBackdrop._({required super.child});

  /// 判断当前页面是否正在参与抽屉叠层转场
  ///
  /// [context] 页面转场组件的上下文
  static bool isActive(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppBottomSheetBackdrop>() !=
      null;

  /// 标记仅随抽屉转场的接入和移除而变化
  ///
  /// [oldWidget] 上一次构建的标记
  @override
  bool updateShouldNotify(AppBottomSheetBackdrop oldWidget) => false;
}

/// 将背景页面标记限制在抽屉委托转场的范围内
class _AppBottomSheetRoute<T> extends CupertinoModalSheetRoute<T> {
  /// 创建参与共用叠层转场的抽屉路由
  ///
  /// [settings] 导航页面配置，可为空
  /// [builder] 抽屉正文构建器
  /// [viewportBuilder] 抽屉视口构建器
  /// [barrierDismissible] 是否允许点击遮罩关闭
  /// [barrierLabel] 遮罩语义文案
  /// [swipeDismissible] 是否允许下拉关闭
  _AppBottomSheetRoute({
    super.settings,
    required super.builder,
    required super.viewportBuilder,
    required super.barrierDismissible,
    required super.barrierLabel,
    required super.swipeDismissible,
  });

  /// 在原有委托转场中标记背景页，保留抽屉库的缩放和裁剪
  @override
  DelegatedTransitionBuilder? get delegatedTransition {
    final transition = super.delegatedTransition;
    if (transition == null) {
      return null;
    }
    return (context, animation, secondaryAnimation, allowSnapshotting, child) {
      // 先合成整页的模糊与混合图层，再由外层圆角裁剪，避免背景露出直角
      return transition(
        context,
        animation,
        secondaryAnimation,
        allowSnapshotting,
        child == null
            ? null
            : ClipRect(
                clipBehavior: Clip.antiAliasWithSaveLayer,
                child: AppBottomSheetBackdrop._(child: child),
              ),
      );
    };
  }
}
