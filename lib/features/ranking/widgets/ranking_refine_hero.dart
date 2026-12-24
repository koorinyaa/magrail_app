import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/utils/tinygrail_asset_urls.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/core/widgets/temple_cover_image.dart';
import 'package:magrail_app/features/ranking/model/ranking_entry.dart';
import 'package:skeletonizer/skeletonizer.dart';

part 'ranking_refine_hero_parts.dart';
part 'ranking_refine_hero_states.dart';

/// 排行榜一级页精炼圣殿头图轮播
///
/// 手机端按宽度铺满 3:4 比例，平板与宽屏限制高度并在模糊延展背景中居中展示 3:4 主图
/// 支持横向拖动实时交叉淡变、首尾循环和点击圆点切换，不启用自动轮播
/// 位于页面首个滚动区块时，封面随纵向滚动产生视差
class RankingRefineHero extends StatefulWidget {
  /// 创建精炼圣殿头图轮播
  ///
  /// [key] Flutter 组件标识
  /// [items] 由调用方选取的精炼圣殿预览条目
  /// [isLoading] 是否正在首次加载且尚无数据
  /// [errorMessage] 首次加载失败文案，无错误或已有数据时为空
  /// [onRetry] 首次加载失败时的重试回调
  /// [onOpenFullRanking] 打开完整精炼排行二级页的回调
  const RankingRefineHero({
    super.key,
    required this.items,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onOpenFullRanking,
  });

  /// 由调用方选取的精炼圣殿预览条目
  final List<TempleRefineRankingEntry> items;

  /// 是否正在首次加载且尚无数据
  final bool isLoading;

  /// 首次加载失败文案，无错误或已有数据时为空
  final String? errorMessage;

  /// 首次加载失败时的重试回调
  final VoidCallback onRetry;

  /// 打开完整精炼排行二级页的回调
  final VoidCallback onOpenFullRanking;

  /// 计算当前视口下头图容器高度及是否处于宽屏延展模式
  ///
  /// [width] 当前可用宽度
  /// [viewportHeight] 当前屏幕视口高度
  static ({double height, bool isWide}) resolveMetrics({
    required double width,
    required double viewportHeight,
  }) {
    if (width < 560) {
      return (height: width * 4 / 3, isWide: false);
    }
    final isShortWide = viewportHeight <= 820;
    final ratioHeight = viewportHeight * (isShortWide ? 0.59 : 0.60);
    final maxHeight = isShortWide ? 480.0 : 620.0;
    return (height: ratioHeight.clamp(380.0, maxHeight), isWide: true);
  }

  /// 创建头图轮播状态
  @override
  State<RankingRefineHero> createState() => _RankingRefineHeroState();
}

/// 精炼圣殿头图轮播状态
class _RankingRefineHeroState extends State<RankingRefineHero>
    with SingleTickerProviderStateMixin {
  static const int _fadeDurationMs = 380;
  static const int _rollbackDurationMs = 240;
  static const Color _backdropBaseColor = Color(0xFF0C0D12);

  late final AnimationController _transitionController;
  int _activeIndex = 0;
  int? _targetIndex;
  bool _isDragging = false;
  double _dragDistance = 0;
  double _dragProgress = 0;
  double _animFromProgress = 0;
  double _animToProgress = 0;
  bool _animCommitTarget = false;
  double _lastHeroWidth = 390;

  /// 初始化交叉淡变动画控制器并预取已有的相邻封面
  @override
  void initState() {
    super.initState();
    _transitionController = AnimationController(vsync: this)
      ..addListener(_handleAnimationTick)
      ..addStatusListener(_handleAnimationStatus);
    _scheduleCoverPreload();
  }

  /// 响应列表刷新，校正轮播索引并预取新的封面
  ///
  /// [oldWidget] 更新前的组件配置
  @override
  void didUpdateWidget(covariant RankingRefineHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    final count = widget.items.length;
    if (count == 0) {
      _cancelTransitionState();
      _activeIndex = 0;
      return;
    }
    if (_activeIndex >= count) {
      _activeIndex = 0;
      _cancelTransitionState();
    } else if (_targetIndex != null && _targetIndex! >= count) {
      _cancelTransitionState();
    } else if (count < 2 && (_targetIndex != null || _isDragging)) {
      _cancelTransitionState();
    }
    if (!identical(oldWidget.items, widget.items)) _scheduleCoverPreload();
  }

  /// 首张封面开始渲染后，按相邻优先的顺序预取同一列表的其余封面
  void _scheduleCoverPreload() {
    final items = widget.items;
    if (items.length < 2) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(widget.items, items)) return;
      unawaited(_preloadCovers(items));
    });
  }

  /// 将轮播封面预取到现有磁盘缓存，页面销毁或预览列表更新后停止追加请求
  ///
  /// [items] 本次预取对应的排行榜预览条目列表
  Future<void> _preloadCovers(List<TempleRefineRankingEntry> items) async {
    final activeIndex = _activeIndex;
    final urls =
        {
          for (final index in [
            _wrapIndex(activeIndex + 1, items.length),
            _wrapIndex(activeIndex - 1, items.length),
            ...Iterable<int>.generate(items.length),
          ])
            TinygrailAssetUrls.getLargeCover(items[index].cover),
        }..removeAll([
          '',
          TinygrailAssetUrls.getLargeCover(items[activeIndex].cover),
        ]);
    for (final url in urls) {
      if (!mounted || !identical(widget.items, items)) return;
      try {
        await CachedNetworkImageProvider.defaultCacheManager.getSingleFile(url);
      } catch (_) {
        // 预取失败时，封面显示仍由图片组件处理加载和回退
      }
    }
  }

  /// 释放动画控制器
  @override
  void dispose() {
    _transitionController.dispose();
    super.dispose();
  }

  /// 将索引按条目总数首尾循环归一
  ///
  /// [index] 原始索引
  /// [count] 当前条目总数
  int _wrapIndex(int index, int count) {
    if (count <= 0) {
      return 0;
    }
    return ((index % count) + count) % count;
  }

  /// 计算当前宽度的拖动满进度跨度
  double _dragSpan() => _lastHeroWidth.clamp(180.0, 560.0);

  /// 清理未完成的拖动与交叉动画状态
  void _cancelTransitionState() {
    _transitionController.stop();
    _targetIndex = null;
    _isDragging = false;
    _dragDistance = 0;
    _dragProgress = 0;
    _animFromProgress = 0;
    _animToProgress = 0;
    _animCommitTarget = false;
  }

  /// 在动画播放期间刷新过渡透明度
  void _handleAnimationTick() {
    if (!mounted || _targetIndex == null) {
      return;
    }
    final curved = Curves.easeOutCubic.transform(_transitionController.value);
    final nextProgress = lerpDouble(
      _animFromProgress,
      _animToProgress,
      curved,
    )!;
    if ((nextProgress - _dragProgress).abs() < 0.001) {
      return;
    }
    setState(() {
      _dragProgress = nextProgress;
    });
  }

  /// 动画结束时切换到目标项，回退时保留原项
  ///
  /// [status] 当前动画状态
  void _handleAnimationStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) {
      return;
    }
    setState(() {
      if (_animCommitTarget && _targetIndex != null) {
        _activeIndex = _wrapIndex(_targetIndex!, widget.items.length);
      }
      _targetIndex = null;
      _dragProgress = 0;
      _dragDistance = 0;
      _animCommitTarget = false;
    });
  }

  /// 开始横向拖动时停止上一段动画，并确定当前显示项
  ///
  /// [details] 拖动起始信息
  void _handleHorizontalDragStart(DragStartDetails details) {
    if (widget.items.length < 2) {
      return;
    }
    if (_transitionController.isAnimating && _targetIndex != null) {
      // 快速连续滑动时先提交已发起的目标或保持当前项，避免图层残留
      final settled = _animCommitTarget
          ? _wrapIndex(_targetIndex!, widget.items.length)
          : _activeIndex;
      _transitionController.stop();
      _activeIndex = settled;
      _targetIndex = null;
      _dragProgress = 0;
    }
    _isDragging = true;
    _dragDistance = 0;
    _dragProgress = 0;
  }

  /// 按横向拖动距离实时更新邻近圣殿封面的透明度
  ///
  /// [details] 拖动增量信息
  void _handleHorizontalDragUpdate(DragUpdateDetails details) {
    final count = widget.items.length;
    if (!_isDragging || count < 2) {
      return;
    }
    _dragDistance += details.primaryDelta ?? 0;
    final progress = (_dragDistance.abs() / _dragSpan()).clamp(0.0, 1.0);
    if (_dragDistance == 0) {
      if (_targetIndex != null || _dragProgress != 0) {
        setState(() {
          _targetIndex = null;
          _dragProgress = 0;
        });
      }
      return;
    }
    final direction = _dragDistance < 0 ? 1 : -1;
    final nextTarget = _wrapIndex(_activeIndex + direction, count);
    setState(() {
      _targetIndex = nextTarget;
      _dragProgress = progress;
    });
  }

  /// 松手后根据拖动距离决定继续切换或回退
  ///
  /// [details] 拖动结束信息
  void _handleHorizontalDragEnd(DragEndDetails details) {
    if (!_isDragging) {
      return;
    }
    _isDragging = false;
    final target = _targetIndex;
    final count = widget.items.length;
    if (target == null || count < 2) {
      _resetDragState();
      return;
    }

    final span = _dragSpan();
    final threshold = math.min(84.0, span * 0.22);
    final shouldAdvance = _dragDistance.abs() >= threshold;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final progress = _dragProgress;

    if (shouldAdvance) {
      if (disableAnimations || progress >= 0.999) {
        setState(() {
          _activeIndex = _wrapIndex(target, count);
          _targetIndex = null;
          _dragProgress = 0;
          _dragDistance = 0;
        });
        return;
      }
      final durationMs = math.max(
        140,
        (_fadeDurationMs * (1 - progress)).round(),
      );
      _startOverlayAnimation(
        from: progress,
        to: 1,
        commitTarget: true,
        durationMs: durationMs,
      );
      return;
    }

    if (disableAnimations || progress <= 0.001) {
      _resetDragState();
      return;
    }
    final durationMs = math.max(120, (_rollbackDurationMs * progress).round());
    _startOverlayAnimation(
      from: progress,
      to: 0,
      commitTarget: false,
      durationMs: durationMs,
    );
  }

  /// 手势取消时平滑回退到当前封面
  void _handleHorizontalDragCancel() {
    if (!_isDragging) {
      return;
    }
    _isDragging = false;
    if (_targetIndex == null ||
        _dragProgress <= 0.001 ||
        MediaQuery.disableAnimationsOf(context)) {
      _resetDragState();
      return;
    }
    final durationMs = math.max(
      120,
      (_rollbackDurationMs * _dragProgress).round(),
    );
    _startOverlayAnimation(
      from: _dragProgress,
      to: 0,
      commitTarget: false,
      durationMs: durationMs,
    );
  }

  /// 立即清除拖动候选状态
  void _resetDragState() {
    setState(() {
      _targetIndex = null;
      _dragProgress = 0;
      _dragDistance = 0;
    });
  }

  /// 点击指示器圆点切换至指定圣殿
  ///
  /// [rawIndex] 目标条目下标
  void _goToIndex(int rawIndex) {
    final count = widget.items.length;
    if (count < 2) {
      return;
    }
    final next = _wrapIndex(rawIndex, count);
    if (_isDragging) {
      _handleHorizontalDragCancel();
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _transitionController.stop();
      setState(() {
        _activeIndex = next;
        _targetIndex = null;
        _dragProgress = 0;
        _dragDistance = 0;
      });
      return;
    }
    if (next == _activeIndex && _targetIndex == null) {
      return;
    }
    setState(() {
      _targetIndex = next;
      _dragProgress = 0;
    });
    _startOverlayAnimation(
      from: 0,
      to: 1,
      commitTarget: true,
      durationMs: _fadeDurationMs,
    );
  }

  /// 启动覆盖层透明度过渡动画
  ///
  /// [from] 起始透明度
  /// [to] 结束透明度
  /// [commitTarget] 结束后是否提交目标索引为当前索引
  /// [durationMs] 动画时长，单位为毫秒
  void _startOverlayAnimation({
    required double from,
    required double to,
    required bool commitTarget,
    required int durationMs,
  }) {
    _transitionController.stop();
    _animFromProgress = from;
    _animToProgress = to;
    _animCommitTarget = commitTarget;
    _transitionController.duration = Duration(milliseconds: durationMs);
    _transitionController.forward(from: 0);
  }

  /// 构建精炼圣殿头图轮播
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final viewportHeight = MediaQuery.sizeOf(context).height;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        _lastHeroWidth = width;
        final metrics = RankingRefineHero.resolveMetrics(
          width: width,
          viewportHeight: viewportHeight,
        );

        return SizedBox(
          width: width,
          height: metrics.height,
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
            ),
            child: ColoredBox(
              color: _backdropBaseColor,
              child: _buildHeroFrame(
                context,
                (topInset) => _buildBody(
                  context,
                  isWide: metrics.isWide,
                  topInset: topInset,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 根据加载、失败、空态与就绪状态构建头图主体
  ///
  /// [context] 当前组件树上下文
  /// [isWide] 当前是否处于平板或宽屏延展布局
  /// [topInset] 系统安全区和标题下面的内容起点
  Widget _buildBody(
    BuildContext context, {
    required bool isWide,
    required double topInset,
  }) {
    if (widget.isLoading) {
      return _RefineHeroSkeleton(
        isWide: isWide,
        topInset: topInset,
        onOpenFullRanking: widget.onOpenFullRanking,
      );
    }
    final errorMessage = widget.errorMessage;
    final items = widget.items;
    if (errorMessage != null || items.isEmpty) {
      return _buildMessageState(
        context,
        isWide: isWide,
        topInset: topInset,
        errorMessage: errorMessage,
        onRetry: widget.onRetry,
        onOpenFullRanking: widget.onOpenFullRanking,
      );
    }

    final safeActiveIndex = _wrapIndex(_activeIndex, items.length);
    final rawTarget = _targetIndex;
    final hasTarget =
        rawTarget != null &&
        rawTarget < items.length &&
        rawTarget != safeActiveIndex &&
        _dragProgress > 0.001;
    final displayIndex =
        hasTarget && _animCommitTarget && _transitionController.isAnimating
        ? rawTarget
        : safeActiveIndex;
    final displayItem = items[displayIndex];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: _handleHorizontalDragStart,
      onHorizontalDragUpdate: _handleHorizontalDragUpdate,
      onHorizontalDragEnd: _handleHorizontalDragEnd,
      onHorizontalDragCancel: _handleHorizontalDragCancel,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: _RefineHeroParallax(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _RefineHeroSlide(
                    key: ValueKey<String>(
                      'hero-slide-${items[safeActiveIndex].id}-${items[safeActiveIndex].characterId}',
                    ),
                    item: items[safeActiveIndex],
                    isWide: isWide,
                  ),
                  if (hasTarget)
                    Opacity(
                      opacity: _dragProgress.clamp(0.0, 1.0),
                      child: _RefineHeroSlide(
                        key: ValueKey<String>(
                          'hero-slide-${items[rawTarget].id}-${items[rawTarget].characterId}',
                        ),
                        item: items[rawTarget],
                        isWide: isWide,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 300,
            child: IgnorePointer(child: _HeroBottomScrim()),
          ),
          Positioned(
            top: topInset,
            left: MediaQuery.paddingOf(context).left + (isWide ? 32 : 16),
            right: MediaQuery.paddingOf(context).right + (isWide ? 32 : 16),
            bottom: isWide ? 20 : 16,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                primary: false,
                physics: const ClampingScrollPhysics(),
                child: _RefineHeroContent(
                  item: displayItem,
                  itemCount: items.length,
                  activeIndex: displayIndex,
                  isWide: isWide,
                  onDotTap: _goToIndex,
                  onOpenFullRanking: widget.onOpenFullRanking,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
