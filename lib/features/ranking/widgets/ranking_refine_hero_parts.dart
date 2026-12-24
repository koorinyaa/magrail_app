part of 'ranking_refine_hero.dart';

/// 为页面首个头图的图片层添加纵向滚动视差
class _RefineHeroParallax extends StatelessWidget {
  /// 创建头图图片视差层
  ///
  /// [child] 当前封面与切换中的目标封面，须铺满头图区域
  const _RefineHeroParallax({required this.child});

  /// 当前封面与切换中的目标封面
  final Widget child;

  /// 按外层实际滚动位置绘制图片，保留前景信息的正常滚动速度
  ///
  /// [context] 头图图片层的组件树上下文
  @override
  Widget build(BuildContext context) {
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    return ClipRect(
      child: _RefineHeroParallaxOffset(
        position: position,
        child: RepaintBoundary(child: child),
      ),
    );
  }
}

/// 将页面滚动位置传给头图图片的绘制对象
class _RefineHeroParallaxOffset extends SingleChildRenderObjectWidget {
  /// 创建头图图片的绘制位移
  ///
  /// [position] 页面外层滚动位置
  /// [child] 需要平移的封面图片组
  const _RefineHeroParallaxOffset({
    required this.position,
    required super.child,
  });

  /// 页面外层滚动位置
  final ScrollPosition position;

  /// 创建直接读取滚动位置的图片绘制对象
  ///
  /// [context] 当前组件树上下文
  @override
  _RenderRefineHeroParallaxOffset createRenderObject(BuildContext context) {
    return _RenderRefineHeroParallaxOffset(position);
  }

  /// 更新图片绘制所依赖的滚动位置
  ///
  /// [context] 当前组件树上下文
  /// [renderObject] 已创建的图片绘制对象
  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRefineHeroParallaxOffset renderObject,
  ) {
    renderObject.updatePosition(position);
  }
}

/// 随视口重绘读取当前滚动位置，包含布局期间的自动位置校正
class _RenderRefineHeroParallaxOffset extends RenderProxyBox {
  /// 创建头图图片绘制对象
  ///
  /// [position] 页面外层滚动位置
  _RenderRefineHeroParallaxOffset(ScrollPosition position)
    : _position = position;

  ScrollPosition _position;

  /// 更新外层滚动位置并重绘图片位移
  ///
  /// [position] 当前页面使用的外层滚动位置
  void updatePosition(ScrollPosition position) {
    if (identical(_position, position)) return;
    _position = position;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  /// 补偿页面位移的 30%，下拉时不反向补偿
  Offset get _paintOffset => Offset(
    0,
    _position.hasPixels ? math.max(0.0, _position.pixels) * 0.3 : 0.0,
  );

  /// 在视口布局完成后使用实际滚动位置绘制封面
  ///
  /// [context] 当前绘制上下文
  /// [offset] 图片组在父级中的绘制起点
  @override
  void paint(PaintingContext context, Offset offset) {
    // 视口滚动和内容尺寸变化都会重绘，此层不设重绘边界，以读取布局校正后的位移
    super.paint(context, offset + _paintOffset);
  }

  /// 将图片的点击检测坐标与绘制位移对齐
  ///
  /// [result] 点击检测结果
  /// [position] 当前绘制对象内的点击位置
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return result.addWithPaintOffset(
      offset: _paintOffset,
      position: position,
      hitTest: (result, position) =>
          super.hitTestChildren(result, position: position),
    );
  }

  /// 将图片坐标转换与绘制位移对齐
  ///
  /// [child] 封面图片组的绘制对象
  /// [transform] 从图片组到父级的坐标变换
  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final offset = _paintOffset;
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
  }
}

/// 单张精炼圣殿头图图层
///
/// 窄屏直接铺满 3:4 封面，宽屏在模糊暗化同源背景上居中展示 3:4 主图
class _RefineHeroSlide extends StatelessWidget {
  /// 创建单张精炼圣殿头图图层
  ///
  /// [key] Flutter 组件标识
  /// [item] 精炼圣殿条目
  /// [isWide] 是否使用宽屏延展布局
  const _RefineHeroSlide({super.key, required this.item, required this.isWide});

  /// 精炼圣殿条目
  final TempleRefineRankingEntry item;

  /// 是否使用宽屏延展布局
  final bool isWide;

  /// 构建单张头图图层
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final coverUrl = TinygrailAssetUrls.getLargeCover(item.cover);
    final avatarUrl = TinygrailAssetUrls.normalizeAvatar(item.avatar);
    final foreground = TempleCoverImage(
      coverUrl: coverUrl,
      avatarUrl: avatarUrl,
      fit: BoxFit.cover,
      alignment: const Alignment(0, -0.35),
      placeholderIconSize: 56,
    );

    if (!isWide) {
      return foreground;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: ClipRect(
            child: Transform.scale(
              scale: 1.08,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    Colors.black.withValues(alpha: 0.38),
                    BlendMode.darken,
                  ),
                  child: TempleCoverImage(
                    coverUrl: coverUrl,
                    avatarUrl: avatarUrl,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.36),
                    placeholderIconSize: 56,
                  ),
                ),
              ),
            ),
          ),
        ),
        Center(
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) {
                return const LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Colors.transparent,
                    Colors.black,
                    Colors.black,
                    Colors.transparent,
                  ],
                  stops: [0.0, 0.10, 0.90, 1.0],
                ).createShader(bounds);
              },
              child: foreground,
            ),
          ),
        ),
      ],
    );
  }
}

/// 头图底部保护角色信息与操作按钮的深色渐变遮罩
class _HeroBottomScrim extends StatelessWidget {
  /// 创建头图底部遮罩
  const _HeroBottomScrim();

  /// 构建头图底部遮罩
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = isDark
        ? const [
            Color(0x000C0D12),
            Color(0x420C0D12),
            Color(0xAD0C0D12),
            Color(0xE60C0D12),
            Color(0xF50C0D12),
          ]
        : const [
            Color(0x000C0E14),
            Color(0x240C0E14),
            Color(0x700C0E14),
            Color(0xBD0C0E14),
            Color(0xEB0C0E14),
          ];

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: const [0.0, 0.26, 0.56, 0.80, 1.0],
        ),
      ),
    );
  }
}

/// 头图底部居中的角色信息、精炼等级、名次胶囊、按钮与圆点指示器
class _RefineHeroContent extends StatelessWidget {
  /// 创建头图底部内容区
  ///
  /// [item] 当前展示的精炼圣殿条目
  /// [itemCount] 当前轮播条目总数
  /// [activeIndex] 当前高亮圆点下标
  /// [isWide] 是否处于宽屏延展布局
  /// [onDotTap] 点击指示圆点切换索引的回调
  /// [onOpenFullRanking] 打开完整精炼排行二级页的回调
  const _RefineHeroContent({
    required this.item,
    required this.itemCount,
    required this.activeIndex,
    required this.isWide,
    required this.onDotTap,
    required this.onOpenFullRanking,
  });

  /// 当前展示的精炼圣殿条目
  final TempleRefineRankingEntry item;

  /// 当前轮播条目总数
  final int itemCount;

  /// 当前高亮圆点下标
  final int activeIndex;

  /// 是否处于宽屏延展布局
  final bool isWide;

  /// 点击指示圆点切换索引的回调
  final ValueChanged<int> onDotTap;

  /// 打开完整精炼排行二级页的回调
  final VoidCallback onOpenFullRanking;

  /// 构建头图底部内容区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final titleFontSize = isWide ? 36.0 : 30.0;
    final levelFontSize = isWide ? 21.0 : 18.0;
    final displayName = item.displayCharacterName.isEmpty
        ? '角色 #${item.characterId}'
        : item.displayCharacterName;
    final holderName = item.displayNickname.trim();
    final rankLabel = item.rank > 0 ? '第 ${item.rank} 名' : '精炼榜';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: titleFontSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  height: 1.12,
                  shadows: const [
                    Shadow(
                      color: Color(0x70000000),
                      blurRadius: 16,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '+${item.refine}',
              maxLines: 1,
              style: TextStyle(
                color: Colors.white,
                fontSize: levelFontSize,
                fontWeight: FontWeight.w800,
                height: 1.12,
                fontFeatures: const [FontFeature.tabularFigures()],
                shadows: const [
                  Shadow(
                    color: Color(0x6B000000),
                    blurRadius: 12,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              constraints: const BoxConstraints(minHeight: 20),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0x29F5C451),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0x57FFE096), width: 0.9),
              ),
              child: Text(
                rankLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFFFE6A8),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (holderName.isNotEmpty) ...[
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  '@$holderName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.84),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                    shadows: const [
                      Shadow(
                        color: Color(0x70000000),
                        blurRadius: 8,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: isWide ? 22 : 20),
        _RefineRankingButton(onPressed: onOpenFullRanking),
        SizedBox(height: isWide ? 22 : 18),
        if (itemCount > 1)
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < itemCount; i += 1)
                _HeroDot(isActive: i == activeIndex, onTap: () => onDotTap(i)),
            ],
          ),
      ],
    );
  }
}

/// 精炼排行白色主按钮
class _RefineRankingButton extends StatelessWidget {
  /// 创建精炼排行按钮
  ///
  /// [onPressed] 点击回调
  const _RefineRankingButton({required this.onPressed});

  /// 点击回调
  final VoidCallback onPressed;

  /// 构建精炼排行按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.30),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 28, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    '精炼排行',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFF0D1017),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
                SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: Color(0xFF0D1017),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 头图底部单个轮播指示点
class _HeroDot extends StatelessWidget {
  /// 创建轮播指示点
  ///
  /// [isActive] 是否为当前高亮项
  /// [onTap] 点击指示点回调
  const _HeroDot({required this.isActive, required this.onTap});

  /// 是否为当前高亮项
  final bool isActive;

  /// 点击指示点回调
  final VoidCallback onTap;

  /// 构建轮播指示点
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 6),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          width: isActive ? 18 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive
                ? Colors.white
                : Colors.white.withValues(alpha: 0.36),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}
