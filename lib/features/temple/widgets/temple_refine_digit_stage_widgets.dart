part of 'temple_refine_settlement_animation.dart';

/// 布局全屏结果页并绘制各阶段的等级数字
extension _TempleRefineDigitStageWidgets
    on _TempleRefineSettlementAnimationState {
  /// 构建全屏精炼结果页，为内容和关闭按钮预留安全区
  ///
  /// [context] 用于测量屏幕尺寸与文字的上下文
  /// [colorScheme] 当前主题配色
  /// [palette] 精炼结果配色
  Widget _buildFullScreenResultView(
    BuildContext context,
    ColorScheme colorScheme,
    TempleRefinePalette palette,
  ) {
    final accentColor = palette.barColorForOutcome(widget.outcome);
    final (outcomeFg, _) = palette.colorsForOutcome(widget.outcome);
    final isPlatinum = isPlatinumTempleRefine(widget.finalLevel);

    return PopScope(
      canPop: _canClose,
      child: Material(
        type: MaterialType.canvas,
        color: palette.isDark
            ? const Color(0xFF0A0C12)
            : colorScheme.surfaceContainerLowest,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final screenW = constraints.maxWidth;
            final screenH = constraints.maxHeight;
            final mediaPadding = MediaQuery.paddingOf(context);
            final isShort = screenH < 560;
            final maxW = math.max(160.0, math.min(screenW - 40.0, 380.0));
            final metrics = _resolveGlyphMetrics(
              context: context,
              maxWidth: maxW,
              isCompact: isShort,
            );
            final stageH = math.max(
              metrics.glyphHeight * (isShort ? 1.55 : 2.10),
              isShort ? 120.0 : 196.0,
            );
            final headerReserve = isShort ? 48.0 : 66.0;
            final bottomReserve = 48.0 + (isShort ? 20.0 : 28.0);
            final safeBodyH = math.max(
              0.0,
              screenH -
                  mediaPadding.top -
                  mediaPadding.bottom -
                  headerReserve -
                  bottomReserve,
            );
            final digitCenterY =
                mediaPadding.top +
                headerReserve +
                safeBodyH * 0.5 -
                (isShort ? 34.0 : 48.0);
            final focalAlignY = screenH > 0
                ? ((digitCenterY / screenH) * 2.0 - 1.0)
                      .clamp(-0.5, 0.4)
                      .toDouble()
                : -0.06;
            // 用结算前的等级作为种子，使成功与奇迹首段的粒子位置一致
            final fxSeed = widget.previousLevel * 31 + 17;
            final successAccent = palette.barColorForOutcome(
              TempleRefineOutcome.success,
            );
            final firstBeatPlatinum = isPlatinumTempleRefine(_firstBeatLevel);

            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: _buildFullScreenBackdrop(
                    colorScheme: colorScheme,
                    palette: palette,
                    accentColor: accentColor,
                    isPlatinum: isPlatinum,
                    focalAlignY: focalAlignY,
                  ),
                ),
                SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          isShort ? 10 : 18,
                          24,
                          isShort ? 4 : 8,
                        ),
                        child: _buildTopTitleHeader(
                          isCompact: isShort,
                          colorScheme: colorScheme,
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            physics: const ClampingScrollPhysics(),
                            padding: EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: isShort ? 6 : 14,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: maxW,
                                  height: stageH,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    clipBehavior: Clip.none,
                                    children: [
                                      AnimatedBuilder(
                                        animation: _revealController,
                                        builder: (context, _) {
                                          return CustomPaint(
                                            size: Size(maxW, stageH),
                                            painter:
                                                _TempleRefineDigitEffectsPainter(
                                                  outcome: widget.outcome,
                                                  elapsedMs: _isStaticReady
                                                      ? _timing.total.toDouble()
                                                      : _revealController
                                                                .value *
                                                            _timing.total,
                                                  timing: _timing,
                                                  isStatic: _isStaticReady,
                                                  isDark: palette.isDark,
                                                  accentColor: accentColor,
                                                  successAccentColor:
                                                      successAccent,
                                                  outcomeForeground: outcomeFg,
                                                  isPlatinum: isPlatinum,
                                                  firstBeatPlatinum:
                                                      firstBeatPlatinum,
                                                  glyphHeight:
                                                      metrics.glyphHeight,
                                                  seed: fxSeed,
                                                ),
                                          );
                                        },
                                      ),
                                      _buildHeroDigitStage(
                                        context: context,
                                        stageSize: Size(maxW, stageH),
                                        firstBeatStyle: metrics.firstBeatStyle,
                                        finalStyle: metrics.finalStyle,
                                        colorScheme: colorScheme,
                                        palette: palette,
                                        accentColor: accentColor,
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(height: isShort ? 8 : 14),
                                _buildOutcomeStamp(
                                  isCompact: isShort,
                                  colorScheme: colorScheme,
                                  palette: palette,
                                  outcome: widget.outcome,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          8,
                          24,
                          isShort ? 12 : 20,
                        ),
                        child: Center(
                          child: _buildCloseButton(
                            colorScheme: colorScheme,
                            palette: palette,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 分别计算首段和结算后等级的字号，避免位数变化提前改变首段大小
  ///
  /// [context] 当前组件树上下文
  /// [maxWidth] 舞台可用最大宽度
  /// [isCompact] 是否处于短屏紧凑高度
  ({TextStyle firstBeatStyle, TextStyle finalStyle, double glyphHeight})
  _resolveGlyphMetrics({
    required BuildContext context,
    required double maxWidth,
    required bool isCompact,
  }) {
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    final baseFontSize = isCompact ? 80.0 : 108.0;
    final inherited = DefaultTextStyle.of(context).style;
    final candidateStyle = inherited.merge(
      TextStyle(
        fontSize: baseFontSize,
        fontWeight: FontWeight.w900,
        letterSpacing: -2.6,
        height: 1.0,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final availableW = math.max(96.0, maxWidth - 24.0);

    /// 将试排文字缩放到可用宽度内
    ///
    /// [probeText] 用于计算字号的等级文本
    ({TextStyle style, double height}) fitForText(String probeText) {
      /// 测量试排文字的实际尺寸
      ///
      /// [style] 用于测量的排版样式
      Size measure(TextStyle style) {
        final painter = TextPainter(
          text: TextSpan(text: probeText, style: style),
          textDirection: textDirection,
          textScaler: textScaler,
          maxLines: 1,
        )..layout();
        try {
          return painter.size;
        } finally {
          painter.dispose();
        }
      }

      final initialSize = measure(candidateStyle);
      final ratio = initialSize.width > availableW
          ? (availableW / initialSize.width).clamp(0.40, 1.0)
          : 1.0;
      if (ratio >= 1.0) {
        return (style: candidateStyle, height: initialSize.height);
      }
      final fitted = candidateStyle.copyWith(
        fontSize: baseFontSize * ratio,
        letterSpacing: -2.6 * ratio,
      );
      return (style: fitted, height: measure(fitted).height);
    }

    final prevText = '+${widget.previousLevel}';
    final firstText = '+$_firstBeatLevel';
    final finalText = '+${widget.finalLevel}';
    final firstProbe = prevText.length >= firstText.length
        ? prevText
        : firstText;
    final firstFitted = fitForText(firstProbe);
    final finalFitted = finalText.length <= firstProbe.length
        ? firstFitted
        : fitForText(finalText);
    return (
      firstBeatStyle: firstFitted.style,
      finalStyle: finalFitted.style,
      glyphHeight: firstFitted.height,
    );
  }

  /// 播放等级数字的结算动画，结束后保留最终等级
  ///
  /// [context] 当前组件树上下文
  /// [stageSize] 数字舞台尺寸
  /// [firstBeatStyle] 结算前与首段等级使用的排版样式
  /// [finalStyle] 终态等级使用的排版样式
  /// [colorScheme] 当前主题配色方案
  /// [palette] 圣殿精炼语义色板
  /// [accentColor] 本次结果主强调色
  Widget _buildHeroDigitStage({
    required BuildContext context,
    required Size stageSize,
    required TextStyle firstBeatStyle,
    required TextStyle finalStyle,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required Color accentColor,
  }) {
    if (_isStaticReady) {
      final (outcomeFg, _) = palette.colorsForOutcome(widget.outcome);
      return _buildCenteredDigit(
        level: widget.finalLevel,
        glyphStyle: finalStyle,
        color: outcomeFg,
        platinumGlow:
            widget.outcome == TempleRefineOutcome.miracle ||
            widget.outcome == TempleRefineOutcome.success,
      );
    }

    return switch (widget.outcome) {
      TempleRefineOutcome.miracle when _timing.midLevel != null =>
        _buildMiracleTwoBeatStage(
          firstBeatStyle: firstBeatStyle,
          finalStyle: finalStyle,
          colorScheme: colorScheme,
          palette: palette,
          accentColor: accentColor,
          midLevel: _timing.midLevel!,
          timing: _timing,
        ),
      TempleRefineOutcome.success => _buildSuccessStage(
        glyphStyle: firstBeatStyle,
        colorScheme: colorScheme,
        palette: palette,
        timing: _timing,
      ),
      TempleRefineOutcome.miracle => _buildSingleBeatMiracleStage(
        firstBeatStyle: firstBeatStyle,
        finalStyle: finalStyle,
        colorScheme: colorScheme,
        palette: palette,
        accentColor: accentColor,
        timing: _timing,
      ),
      TempleRefineOutcome.stagnate => _buildStagnateReboundStage(
        glyphStyle: finalStyle,
        colorScheme: colorScheme,
        palette: palette,
        timing: _timing,
      ),
      TempleRefineOutcome.damage => _buildDamageCrackDropStage(
        context: context,
        stageSize: stageSize,
        glyphStyle: firstBeatStyle,
        colorScheme: colorScheme,
        palette: palette,
        accentColor: accentColor,
        timing: _timing,
      ),
      TempleRefineOutcome.collapse => _buildCollapseShatterStage(
        context: context,
        stageSize: stageSize,
        glyphStyle: firstBeatStyle,
        colorScheme: colorScheme,
        palette: palette,
        accentColor: accentColor,
        timing: _timing,
      ),
    };
  }

  /// 居中显示等级数字，复用测量字号时使用的排版样式
  ///
  /// [level] 需要显示的精炼等级
  /// [glyphStyle] 等级数字的排版样式
  /// [color] 等级数字颜色
  /// [platinumGlow] 精炼等级达到 +25 或以上时是否添加光晕
  Widget _buildCenteredDigit({
    required int level,
    required TextStyle glyphStyle,
    required Color color,
    bool platinumGlow = false,
  }) {
    final isPlatinum = platinumGlow && isPlatinumTempleRefine(level);
    return Center(
      child: Text(
        '+$level',
        maxLines: 1,
        textAlign: TextAlign.center,
        style: glyphStyle.copyWith(
          color: color,
          shadows: isPlatinum
              ? <Shadow>[
                  Shadow(
                    color: const Color(0xFF93C5FD).withValues(alpha: 0.58),
                    blurRadius: 22,
                  ),
                ]
              : null,
        ),
      ),
    );
  }
}

/// 复用项目图片缓存读取 GIF 封面并仅解码首帧，加载中或失败时保持空视图
class _GifFirstFrameImage extends StatefulWidget {
  /// 创建 GIF 首帧静态背景图组件
  ///
  /// [key] 组件标识
  /// [coverUrl] 已规范化的 GIF 封面地址
  const _GifFirstFrameImage({super.key, required this.coverUrl});

  /// 已规范化的 GIF 封面地址
  final String coverUrl;

  /// 创建负责解码 GIF 首帧的状态
  @override
  State<_GifFirstFrameImage> createState() => _GifFirstFrameImageState();
}

/// 持有单帧 GIF 图像并负责异步加载与安全释放
class _GifFirstFrameImageState extends State<_GifFirstFrameImage> {
  ui.Image? _firstFrame;

  /// 启动 GIF 首帧的异步解码
  @override
  void initState() {
    super.initState();
    unawaited(_decodeFirstFrame());
  }

  /// 从图片缓存读取文件并解码 GIF 首帧
  Future<void> _decodeFirstFrame() async {
    ui.Codec? codec;
    try {
      final file = await CachedNetworkImageProvider.defaultCacheManager
          .getSingleFile(widget.coverUrl);
      if (!mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      if (!mounted) {
        buffer.dispose();
        return;
      }
      codec = await PaintingBinding.instance.instantiateImageCodecWithSize(
        buffer,
      );
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _firstFrame = frame.image);
    } catch (_) {
      // 读取或解码失败时保持空白，仅展示底层光效背景
    } finally {
      codec?.dispose();
    }
  }

  /// 在当前帧结束后释放图像，避免绘制阶段仍引用已释放的资源
  @override
  void dispose() {
    final image = _firstFrame;
    _firstFrame = null;
    if (image != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => image.dispose());
    }
    super.dispose();
  }

  /// 显示已解码的首帧，加载中和失败时沿用底层背景
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final image = _firstFrame;
    if (image == null) return const SizedBox.shrink();
    return RawImage(
      image: image,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
    );
  }
}
