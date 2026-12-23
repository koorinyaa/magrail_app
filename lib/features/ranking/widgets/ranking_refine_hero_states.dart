part of 'ranking_refine_hero.dart';

/// 为头图状态叠加系统安全区内的页面标题
///
/// [context] 当前组件树上下文
/// [buildContent] 根据标题下方的内容起点构建头图
Widget _buildHeroFrame(
  BuildContext context,
  Widget Function(double) buildContent,
) {
  const titleFontSize = 34.0;
  const titleLineHeight = 1.12;
  final safeArea = MediaQuery.paddingOf(context);
  final titleTop = safeArea.top + 10;
  final titleHeight =
      MediaQuery.textScalerOf(context).scale(titleFontSize) * titleLineHeight;
  final contentTop = titleTop + titleHeight + 12;
  return Stack(
    fit: StackFit.expand,
    children: [
      buildContent(contentTop),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: math.max(128, contentTop + 16),
        child: const IgnorePointer(child: _HeroTopScrim()),
      ),
      Positioned(
        top: titleTop,
        left: safeArea.left + AppSafeAreaInsets.primaryPageHorizontal,
        right: safeArea.right + AppSafeAreaInsets.primaryPageHorizontal,
        child: const IgnorePointer(
          child: Text(
            '排行榜',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: titleFontSize,
              fontWeight: FontWeight.w800,
              height: titleLineHeight,
              shadows: [Shadow(color: Color(0x80000000), blurRadius: 12)],
            ),
          ),
        ),
      ),
    ],
  );
}

/// 头图顶部保护状态栏图标和标题的深色渐变遮罩
class _HeroTopScrim extends StatelessWidget {
  /// 创建头图顶部遮罩
  const _HeroTopScrim();

  /// 构建头图顶部遮罩
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xAD080A0E), Color(0x47080A0E), Color(0x00080A0E)],
          stops: [0.0, 0.56, 1.0],
        ),
      ),
    );
  }
}

/// 精炼圣殿头图首次加载骨架
class _RefineHeroSkeleton extends StatelessWidget {
  /// 创建精炼圣殿头图骨架
  ///
  /// [isWide] 是否处于宽屏延展布局
  /// [topInset] 系统安全区和标题下面的内容起点
  /// [onOpenFullRanking] 打开完整精炼排行二级页的回调
  const _RefineHeroSkeleton({
    required this.isWide,
    required this.topInset,
    required this.onOpenFullRanking,
  });

  /// 是否处于宽屏延展布局
  final bool isWide;

  /// 系统安全区和标题下面的内容起点
  final double topInset;

  /// 打开完整精炼排行二级页的回调
  final VoidCallback onOpenFullRanking;

  /// 构建精炼圣殿头图骨架
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const Skeletonizer.zone(
          effect: ShimmerEffect(
            baseColor: Color(0xFF1A1D26),
            highlightColor: Color(0xFF282C3A),
          ),
          child: Bone(
            width: double.infinity,
            height: double.infinity,
            borderRadius: BorderRadius.zero,
          ),
        ),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 280,
          child: IgnorePointer(child: _HeroBottomScrim()),
        ),
        Positioned(
          top: topInset,
          left: MediaQuery.paddingOf(context).left + (isWide ? 32 : 16),
          right: MediaQuery.paddingOf(context).right + (isWide ? 32 : 16),
          bottom: isWide ? 24 : 20,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SingleChildScrollView(
              primary: false,
              physics: const ClampingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Skeletonizer.zone(
                    effect: const ShimmerEffect(
                      baseColor: Color(0x40FFFFFF),
                      highlightColor: Color(0x70FFFFFF),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Bone(
                          width: 148,
                          height: 32,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        const SizedBox(height: 10),
                        Bone(
                          width: 124,
                          height: 20,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: isWide ? 22 : 20),
                  _RefineRankingButton(onPressed: onOpenFullRanking),
                  SizedBox(height: isWide ? 24 : 20),
                  Skeletonizer.zone(
                    effect: const ShimmerEffect(
                      baseColor: Color(0x40FFFFFF),
                      highlightColor: Color(0x70FFFFFF),
                    ),
                    child: Bone(
                      width: 68,
                      height: 6,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 在头图标题下方构建居中的空态或失败提示
///
/// [context] 当前组件树上下文
/// [isWide] 当前是否处于平板或宽屏延展布局
/// [topInset] 系统安全区和标题下面的内容起点
/// [errorMessage] 加载失败说明，可为空并显示空态
/// [onRetry] 重新加载精炼排行预览
/// [onOpenFullRanking] 加载失败时打开完整精炼排行
Widget _buildMessageState(
  BuildContext context, {
  required bool isWide,
  required double topInset,
  required String? errorMessage,
  required VoidCallback onRetry,
  required VoidCallback onOpenFullRanking,
}) {
  final baseTheme = Theme.of(context);
  final darkOnHeroTheme = baseTheme.copyWith(
    colorScheme: baseTheme.colorScheme.copyWith(
      onSurface: Colors.white,
      onSurfaceVariant: Colors.white.withValues(alpha: 0.72),
      primary: Colors.white,
    ),
  );

  return Padding(
    padding: EdgeInsets.only(top: topInset),
    child: SafeArea(
      top: false,
      bottom: false,
      child: Center(
        child: SingleChildScrollView(
          primary: false,
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            isWide ? 32 : 16,
            8,
            isWide ? 32 : 16,
            16,
          ),
          child: Theme(
            data: darkOnHeroTheme,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (errorMessage != null) ...[
                  AppLoadFailedState(
                    title: '精炼排行加载失败',
                    message: errorMessage,
                    onActionPressed: onRetry,
                  ),
                  const SizedBox(height: 16),
                  _RefineRankingButton(onPressed: onOpenFullRanking),
                ] else ...[
                  Icon(
                    Icons.auto_awesome_outlined,
                    size: 34,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '暂无精炼排行',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '当前没有可展示的圣殿精炼数据',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
