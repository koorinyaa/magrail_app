part of 'temple_cover_image.dart';

/// 为封面及其按钮共享播放状态，嵌套卡片沿用外层 LINK 状态
class TempleCoverPlayback extends StatefulWidget {
  /// 创建封面播放区域
  ///
  /// [key] Flutter 组件标识
  /// [coverUrls] 当前封面地址，变化时恢复为静止状态
  /// [child] 包含封面与播放按钮的卡片
  const TempleCoverPlayback({
    super.key,
    required this.coverUrls,
    required this.child,
  });

  /// 当前封面地址
  final List<String> coverUrls;

  /// 包含封面与播放按钮的卡片
  final Widget child;

  /// 创建并管理卡片的播放状态
  @override
  State<TempleCoverPlayback> createState() => _TempleCoverPlaybackState();
}

/// 随卡片创建、替换和释放播放状态
class _TempleCoverPlaybackState extends State<TempleCoverPlayback> {
  late _TempleCoverPlaybackController _controller =
      _TempleCoverPlaybackController(widget.coverUrls);
  Animation<double>? _coveringAnimation;
  bool _routeIsCurrent = true;
  bool _animationsEnabled = true;

  /// 按卡片所在页面的动画状态暂停解码，不受封面内部 Hero 占位影响
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updatePlaybackActivity();
  }

  /// 封面变化后废弃原播放状态和加载回调
  ///
  /// [oldWidget] 上一次的封面配置
  @override
  void didUpdateWidget(TempleCoverPlayback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(widget.coverUrls, oldWidget.coverUrls)) {
      _controller.dispose();
      _controller = _TempleCoverPlaybackController(widget.coverUrls);
      _updatePlaybackActivity();
    }
  }

  /// 同步页面动画设置，查看大图时冻结 LINK 时间轴
  void _updatePlaybackActivity() {
    final route = _controller.usesSharedTimeline
        ? ModalRoute.of(context)
        : null;
    final animation = route?.secondaryAnimation;
    if (_coveringAnimation != animation) {
      _coveringAnimation?.removeStatusListener(_handleCoveringAnimation);
      _coveringAnimation = animation;
      animation?.addStatusListener(_handleCoveringAnimation);
    }
    _routeIsCurrent = route?.isCurrent ?? true;
    _animationsEnabled =
        TickerMode.valuesOf(context).enabled &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    _applyPlaybackActivity();
  }

  /// 在覆盖路由的退场动画结束后重新检查播放条件
  ///
  /// [status] 覆盖路由的动画状态
  void _handleCoveringAnimation(AnimationStatus status) {
    _applyPlaybackActivity();
  }

  /// 同步当前页面是否可推进封面播放
  void _applyPlaybackActivity() {
    _controller.setActive(
      _animationsEnabled &&
          _routeIsCurrent &&
          (_coveringAnimation?.isDismissed ?? true),
    );
  }

  /// 复用外层 LINK 状态，单独卡片建立自己的播放区域
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    if (_TempleCoverPlaybackScope.maybeOf(context) != null) return widget.child;
    return _TempleCoverPlaybackScope(
      controller: _controller,
      child: widget.child,
    );
  }

  /// 释放播放状态并忽略尚未执行的加载通知
  @override
  void dispose() {
    _coveringAnimation?.removeStatusListener(_handleCoveringAnimation);
    _controller.dispose();
    super.dispose();
  }
}

/// 记录当前卡片内 GIF 加载结果与共享播放状态
class _TempleCoverPlaybackController extends ChangeNotifier {
  /// 创建卡片播放控制器，双 GIF 使用统一的首帧加载条件和时间轴
  ///
  /// [coverUrls] 卡片中实际展示的封面地址
  _TempleCoverPlaybackController(List<String> coverUrls) {
    final gifs = coverUrls
        .where(TinygrailAssetUrls.isGifCover)
        .map(TinygrailAssetUrls.getSmallCover)
        .toList();
    if (gifs.length > 1) _linkedGifUrls.addAll(gifs);
  }

  final Set<String> _linkedGifUrls = {};
  final Map<String, _TempleCoverFrames> _frames = {};
  final Map<String, bool> _ready = {};
  final Map<String, bool> _pendingReady = {};
  final Stopwatch _clock = Stopwatch();
  Duration _elapsedBeforeResume = Duration.zero;
  Timer? _frameTimer;
  int? _frameCallbackId;
  bool _disposed = false;
  bool _isPlaying = false;
  bool _isActive = true;

  /// 是否由 LINK 卡片统一推进 GIF 帧
  bool get usesSharedTimeline => _linkedGifUrls.isNotEmpty;

  /// 当前卡片是否请求播放
  bool get isPlaying => _isPlaying;

  /// 判断指定 GIF 是否可播放，LINK 需先确定两侧的首帧加载结果
  ///
  /// [coverUrl] 指定封面地址，空值表示当前播放区域的任意 GIF
  bool isReady(String? coverUrl) {
    if (!_linkedGifUrls.every(_ready.containsKey)) return false;
    return coverUrl == null
        ? _ready.containsValue(true)
        : _ready[coverUrl] == true;
  }

  /// 同一卡片的相同 GIF 共用解码流，封面重建时继续显示已有帧
  ///
  /// [coverUrl] GIF 原图地址
  _TempleCoverFrames framesFor(String coverUrl) {
    return _frames.putIfAbsent(
      coverUrl,
      () => _TempleCoverFrames(
        coverUrl: coverUrl,
        isPlaying: _isPlaying && _isActive,
        onReadyChanged: (ready) => updateReady(coverUrl, ready),
        onFrameDecoded: usesSharedTimeline ? _scheduleSharedFrame : null,
      ),
    );
  }

  /// 页面停止动画时暂停所有解码流，保留用户选择的播放状态
  ///
  /// [active] 卡片所在页面是否允许播放动画
  void setActive(bool active) {
    if (_disposed || _isActive == active) return;
    _isActive = active;
    _updatePlayback();
  }

  /// 延迟合并图片构建期间的加载结果，避免在构建中刷新其他组件
  ///
  /// [coverUrl] 加载结果所属封面
  /// [ready] 是否已成功加载图片帧
  void updateReady(String coverUrl, bool ready) {
    if (_disposed || (_pendingReady[coverUrl] ?? _ready[coverUrl]) == ready) {
      return;
    }
    final scheduled = _pendingReady.isNotEmpty;
    _pendingReady[coverUrl] = ready;
    if (scheduled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed) return;
      _ready.addAll(_pendingReady);
      _pendingReady.clear();
      if (!_ready.containsValue(true)) _isPlaying = false;
      _updatePlayback();
      notifyListeners();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// 同步切换当前卡片内所有 GIF 的播放与暂停
  void toggle() {
    if (_disposed || !isReady(null)) return;
    _isPlaying = !_isPlaying;
    _updatePlayback();
    notifyListeners();
  }

  /// 同步封面解码状态和卡片时间轴
  void _updatePlayback() {
    final playing = _isPlaying && _isActive;
    for (final frames in _frames.values) {
      frames.setPlaying(playing);
    }
    if (!usesSharedTimeline) return;
    if (playing) {
      _scheduleSharedFrame();
    } else {
      _pauseSharedClock();
    }
  }

  /// 等到最早的帧切换时间，再在同一个绘制帧推进两侧
  void _scheduleSharedFrame() {
    if (_disposed ||
        !_isPlaying ||
        !_isActive ||
        _frameTimer != null ||
        _frameCallbackId != null) {
      return;
    }

    final frameAt = _nextSharedFrameAt();
    if (frameAt == null) {
      _pauseSharedClock();
      return;
    }

    final delay = frameAt - (_elapsedBeforeResume + _clock.elapsed);
    if (!_clock.isRunning &&
        delay <= Duration.zero &&
        _hasPendingFrameAt(frameAt)) {
      return;
    }
    _clock.start();

    void schedulePaint() {
      _frameTimer = null;
      _frameCallbackId = WidgetsBinding.instance.scheduleFrameCallback((_) {
        _frameCallbackId = null;
        _presentSharedFrames(frameAt);
      });
    }

    if (delay > Duration.zero) {
      _frameTimer = Timer(delay, schedulePaint);
    } else {
      schedulePaint();
    }
  }

  /// 获取两侧 GIF 最早需要切换的时间点
  Duration? _nextSharedFrameAt() {
    Duration? earliest;
    for (final frames in _frames.values) {
      final next = frames.nextFrameAt;
      if (next != null && (earliest == null || next < earliest)) {
        earliest = next;
      }
    }
    return earliest;
  }

  /// 判断同一切换位置是否还有未完成的解码
  ///
  /// [frameAt] 最早需要推进的时间点
  bool _hasPendingFrameAt(Duration frameAt) => _frames.values.any(
    (frames) => frames.nextFrameAt == frameAt && !frames.hasNextFrame,
  );

  /// 同时发布本次时间点的帧，解码滞后时冻结两侧的播放时钟
  ///
  /// [frameAt] 本次绘制的首个切换时间点
  void _presentSharedFrames(Duration frameAt) {
    final elapsed = _elapsedBeforeResume + _clock.elapsed;
    Duration? dueAt = frameAt;
    while (dueAt != null && dueAt <= elapsed) {
      if (_hasPendingFrameAt(dueAt)) {
        _pauseSharedClock(at: dueAt);
        return;
      }
      for (final frames in _frames.values) {
        if (frames.nextFrameAt == dueAt) frames.presentNextFrame();
      }
      dueAt = _nextSharedFrameAt();
    }
    _scheduleSharedFrame();
  }

  /// 冻结 LINK 的共同播放位置并取消尚未执行的帧任务
  ///
  /// [at] 指定解码等待时停下的位置，空值保留当前播放时间
  void _pauseSharedClock({Duration? at}) {
    _clock.stop();
    if (at != null) {
      _elapsedBeforeResume = at;
      _clock.reset();
    }
    _frameTimer?.cancel();
    _frameTimer = null;
    final callbackId = _frameCallbackId;
    if (callbackId != null) {
      WidgetsBinding.instance.cancelFrameCallbackWithId(callbackId);
      _frameCallbackId = null;
    }
  }

  /// 忽略已经离开卡片的图片加载结果
  @override
  void dispose() {
    _disposed = true;
    _pauseSharedClock();
    for (final frames in _frames.values) {
      frames.dispose();
    }
    _frames.clear();
    super.dispose();
  }
}

/// 向同一卡片的图片与独立操作按钮提供播放状态
class _TempleCoverPlaybackScope
    extends InheritedNotifier<_TempleCoverPlaybackController> {
  /// 创建卡片播放状态作用域
  ///
  /// [controller] 当前卡片共享的播放状态
  /// [child] 卡片内容
  const _TempleCoverPlaybackScope({
    required _TempleCoverPlaybackController controller,
    required super.child,
  }) : super(notifier: controller);

  /// 读取最近的卡片播放状态并监听变化
  ///
  /// [context] 当前组件树上下文
  static _TempleCoverPlaybackController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_TempleCoverPlaybackScope>()
        ?.notifier;
  }
}

/// 仅在 GIF 加载成功后显示的独立播放按钮
class TempleCoverPlaybackButton extends StatelessWidget {
  /// 创建封面播放按钮
  ///
  /// [key] Flutter 组件标识
  /// [coverUrl] 指定 GIF 地址，空值控制当前区域的任意 GIF
  /// [padding] 按钮显示时占用的外侧留白
  /// [dimension] 圆形按钮直径
  const TempleCoverPlaybackButton({
    super.key,
    this.coverUrl,
    this.padding = EdgeInsets.zero,
    this.dimension = 28,
  });

  /// 指定 GIF 地址，空值控制当前区域的任意 GIF
  final String? coverUrl;

  /// 按钮显示时占用的外侧留白
  final EdgeInsetsGeometry padding;

  /// 圆形按钮直径
  final double dimension;

  /// 构建位于卡片点击层上方的播放入口
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final playback = _TempleCoverPlaybackScope.maybeOf(context);
    if (playback == null || !playback.isReady(coverUrl)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: padding,
      child: Material(
        color: Colors.black.withValues(alpha: 0.28),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: playback.toggle,
          customBorder: const CircleBorder(),
          splashColor: Colors.white.withValues(alpha: 0.12),
          highlightColor: Colors.white.withValues(alpha: 0.06),
          child: SizedBox.square(
            dimension: dimension,
            child: Icon(
              playback.isPlaying ? LucideIcons.pause : LucideIcons.play,
              size: dimension / 2,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
