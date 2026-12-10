part of 'temple_cover_image.dart';

/// 由卡片持有 GIF 当前帧，供单张播放或 LINK 时间轴显示
class _TempleCoverFrames extends ChangeNotifier {
  /// 创建当前卡片专用的 GIF 解码状态并异步读取缓存文件
  ///
  /// [coverUrl] GIF 原图地址
  /// [isPlaying] 首帧加载后是否继续播放
  /// [onReadyChanged] 首帧加载成功或解码失败时通知播放控制器
  /// [onFrameDecoded] LINK 下一帧解码完成后通知卡片安排显示
  _TempleCoverFrames({
    required String coverUrl,
    required this._isPlaying,
    required this._onReadyChanged,
    required this._onFrameDecoded,
  }) {
    unawaited(_load(coverUrl));
  }

  final ValueChanged<bool> _onReadyChanged;
  final VoidCallback? _onFrameDecoded;
  ImageStream? _stream;
  ImageStreamCompleterHandle? _keepAlive;
  ui.Codec? _codec;
  ui.FrameInfo? _nextFrame;
  Duration? _nextFrameAt;
  int? _framesRemaining;
  bool _isDecoding = false;
  ImageInfo? _image;
  late final ImageStreamListener _listener = ImageStreamListener(
    _handleFrame,
    onError: _handleError,
  );
  bool _isPlaying;
  bool _isListening = false;
  bool _hasError = false;
  bool _disposed = false;

  /// 当前封面显示的帧，由当前状态负责释放
  ImageInfo? get image => _image;

  /// 文件加载或后续帧解码是否失败
  bool get hasError => _hasError;

  /// 下一帧在 LINK 时间轴中的显示位置
  Duration? get nextFrameAt => _nextFrameAt;

  /// 下一帧已经解码，可在时间轴到达时显示
  bool get hasNextFrame => _nextFrame != null;

  /// 复用磁盘图片缓存，为当前卡片建立独立于大图及其他卡片的解码流
  ///
  /// [coverUrl] GIF 原图地址
  Future<void> _load(String coverUrl) async {
    ui.Codec? codec;
    try {
      final file = await CachedNetworkImageProvider.defaultCacheManager
          .getSingleFile(coverUrl);
      if (_disposed) return;
      final bytes = await file.readAsBytes();
      if (_disposed) return;
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      if (_disposed) {
        buffer.dispose();
        return;
      }
      codec = await PaintingBinding.instance.instantiateImageCodecWithSize(
        buffer,
      );
      if (_disposed) {
        codec.dispose();
        return;
      }

      if (_onFrameDecoded != null) {
        final frameCount = codec.frameCount;
        final repetitions = codec.repetitionCount;
        _framesRemaining = frameCount == 1
            ? 1
            : (repetitions == -1 ? null : frameCount * (repetitions + 1));
        _codec = codec;
        codec = null;
        await _decodeSharedFrame();
        return;
      }

      // 解码器交由 Flutter 管理帧时序和释放，相同 URL 不复用全局动画流
      final completer = MultiFrameImageStreamCompleter(
        codec: SynchronousFuture(codec),
        scale: 1,
        debugLabel: coverUrl,
      );
      codec = null;
      _stream = ImageStream()..setCompleter(completer);
      _keepAlive = completer.keepAlive();
      // 默认静止也需要监听到首帧，之后保活并停止监听以暂停解码
      _startListening();
    } catch (error, stackTrace) {
      codec?.dispose();
      _handleError(error, stackTrace);
    }
  }

  /// 同步用户播放状态，暂停时保留解码器与当前帧
  ///
  /// [playing] 当前卡片是否允许继续播放
  void setPlaying(bool playing) {
    if (_disposed || _hasError || _isPlaying == playing) return;
    _isPlaying = playing;
    if (_onFrameDecoded != null) {
      if (playing) unawaited(_decodeSharedFrame());
      return;
    }
    if (playing) {
      _startListening();
    } else if (_image != null) {
      _stopListening();
    }
  }

  /// 为 LINK 预解码一帧，保留当前帧直到卡片统一推进
  Future<void> _decodeSharedFrame() async {
    final codec = _codec;
    if (codec == null || _isDecoding || _nextFrame != null) return;
    _isDecoding = true;
    try {
      final frame = await codec.getNextFrame();
      if (_disposed) {
        frame.image.dispose();
        return;
      }
      _nextFrame = frame;
      if (_image == null) {
        _presentSharedFrame(Duration.zero);
      } else {
        _onFrameDecoded!();
      }
    } catch (error, stackTrace) {
      _handleError(error, stackTrace);
    } finally {
      _isDecoding = false;
      if (_disposed) codec.dispose();
    }
  }

  /// 到达当前封面的显示时间后发布下一帧并开始预解码
  void presentNextFrame() {
    _presentSharedFrame(_nextFrameAt!);
    if (_isPlaying) unawaited(_decodeSharedFrame());
  }

  /// 发布 LINK 帧并按 GIF 的帧时长和循环次数计算下一个切换位置
  ///
  /// [elapsed] 此帧在共同时间轴上的显示位置
  void _presentSharedFrame(Duration elapsed) {
    final frame = _nextFrame!;
    _nextFrame = null;
    final remaining = _framesRemaining;
    if (remaining != null) _framesRemaining = remaining - 1;
    if (_framesRemaining == 0) {
      _nextFrameAt = null;
      _codec?.dispose();
      _codec = null;
    } else {
      // GIF 的帧延时以百分之一秒为单位，零延时使用最小正值以推进时间轴
      final duration = frame.duration == Duration.zero
          ? const Duration(milliseconds: 10)
          : frame.duration;
      _nextFrameAt = elapsed + duration;
    }
    _handleFrame(ImageInfo(image: frame.image), false);
  }

  /// 订阅当前帧，恢复订阅时可立即收到暂停前保存的帧
  void _startListening() {
    if (_disposed || _hasError || _isListening || _stream == null) return;
    _isListening = true;
    _stream!.addListener(_listener);
  }

  /// 停止接收新帧，保留当前解码流以便继续播放
  void _stopListening() {
    if (!_isListening) return;
    _isListening = false;
    // 暂停后仍可能有一帧正在解码，保留一次性错误处理避免异常外泄
    _stream!.completer!.addEphemeralErrorListener(_handleError);
    _stream!.removeListener(_listener);
  }

  /// 接收当前卡片的下一帧，并在绘制结束后释放旧帧
  ///
  /// [image] 当前监听者拥有的图片帧
  /// [synchronousCall] 是否在订阅时同步返回缓存帧
  void _handleFrame(ImageInfo image, bool synchronousCall) {
    if (_disposed || _hasError) {
      image.dispose();
      return;
    }
    final firstFrame = _image == null;
    final previous = _image;
    _image = image;
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
    if (!_isPlaying) _stopListening();
    if (firstFrame) _onReadyChanged(true);
    notifyListeners();
  }

  /// 解码失败后停止播放并通知封面使用失败回退
  ///
  /// [error] 图片加载或解码异常
  /// [stackTrace] 异常堆栈
  void _handleError(Object error, StackTrace? stackTrace) {
    if (_disposed || _hasError) return;
    _hasError = true;
    _stopListening();
    _nextFrameAt = null;
    _codec?.dispose();
    _codec = null;
    _onReadyChanged(false);
    notifyListeners();
  }

  /// 释放当前帧和解码流，晚到的文件读取结果由加载流程丢弃
  @override
  void dispose() {
    _disposed = true;
    _stopListening();
    _keepAlive?.dispose();
    _keepAlive = null;
    _stream = null;
    // 正在解码的编解码器由对应的异步回调释放
    if (!_isDecoding) _codec?.dispose();
    _codec = null;
    _nextFrame?.image.dispose();
    _nextFrame = null;
    final previous = _image;
    _image = null;
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
    super.dispose();
  }
}
