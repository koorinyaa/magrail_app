import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/widgets/level_badge.dart';
import 'package:magrail_app/core/widgets/temple_cover_border_overlay.dart';
import 'package:magrail_app/core/widgets/temple_cover_image.dart';

export 'package:magrail_app/core/widgets/temple_cover_border_overlay.dart';

/// 圣殿卡片
class TempleCard extends StatelessWidget {
  /// 创建圣殿卡片
  ///
  /// [key] Flutter 组件标识
  /// [width] 卡片宽度
  /// [borderRadius] 卡片圆角
  /// [coverUrl] 圣殿封面地址
  /// [avatarUrl] 封面缺失或加载失败时使用的头像地址
  /// [characterName] 角色名称
  /// [characterLevel] 角色等级
  /// [zeroCount] ST 等级
  /// [ownerLabel] 圣殿所属用户的显示名称，可为空字符串
  /// [templeLevel] 圣殿等级
  /// [refine] 精炼等级
  /// [starForces] 圣殿星之力
  /// [heroTag] 图片 Hero 标识
  /// [showCharacterInfo] 是否显示角色名称和等级
  /// [showOwnerInfo] 是否显示所属用户名称和星之力标记
  /// [showPlaybackButton] 是否显示封面播放按钮
  /// [onTap] 卡片点击回调
  /// [onCharacterTap] 角色名称和等级点击回调
  /// [onUserTap] 用户昵称点击回调
  /// [onAssetTap] 圣殿资产入口点击回调
  /// [onLinkTap] 圣殿 LINK 入口点击回调
  const TempleCard({
    super.key,
    required this.coverUrl,
    required this.avatarUrl,
    required this.characterName,
    required this.characterLevel,
    required this.zeroCount,
    this.ownerLabel = '',
    required this.templeLevel,
    required this.refine,
    required this.starForces,
    this.width = 180,
    this.borderRadius = 24,
    this.heroTag,
    this.showCharacterInfo = true,
    this.showOwnerInfo = true,
    this.showPlaybackButton = true,
    this.onTap,
    this.onCharacterTap,
    this.onUserTap,
    this.onAssetTap,
    this.onLinkTap,
  });

  /// 卡片宽度
  final double width;

  /// 卡片圆角
  final double borderRadius;

  /// 圣殿封面地址
  final String coverUrl;

  /// 封面缺失或加载失败时使用的头像地址
  final String avatarUrl;

  /// 角色名称
  final String characterName;

  /// 角色等级
  final int characterLevel;

  /// ST 等级
  final int zeroCount;

  /// 圣殿所属用户的显示名称，可为空字符串
  final String ownerLabel;

  /// 圣殿等级
  final int templeLevel;

  /// 精炼等级
  final int refine;

  /// 圣殿星之力
  final int starForces;

  /// 图片 Hero 标识
  final String? heroTag;

  /// 是否显示角色名称和等级
  final bool showCharacterInfo;

  /// 是否显示所属用户名称和星之力标记
  final bool showOwnerInfo;

  /// 是否显示封面播放按钮
  final bool showPlaybackButton;

  /// 卡片点击回调
  final VoidCallback? onTap;

  /// 角色名称和等级点击回调
  final VoidCallback? onCharacterTap;

  /// 用户昵称点击回调
  final VoidCallback? onUserTap;

  /// 圣殿资产入口点击回调
  final VoidCallback? onAssetTap;

  /// 圣殿 LINK 入口点击回调
  final VoidCallback? onLinkTap;

  /// 构建圣殿卡片
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final isPlatinum = isPlatinumTempleRefine(refine);

    final card = SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              if (isPlatinum)
                BoxShadow(
                  color: const Color(0xFF93C5FD).withValues(alpha: 0.28),
                  blurRadius: 12,
                  spreadRadius: 0.5,
                ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.07),
                blurRadius: 6,
                offset: const Offset(4, 3),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 2,
                offset: const Offset(1, 1),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                _buildImageLayer(),
                if (showCharacterInfo || showOwnerInfo) _buildReadingOverlay(),
                Positioned(
                  left: 12,
                  top: 12,
                  child: TempleLevelBadge(
                    templeLevel: templeLevel,
                    refine: refine,
                  ),
                ),
                if (onTap case final tapCallback?)
                  Positioned.fill(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: tapCallback,
                        splashColor: Colors.white.withValues(alpha: 0.12),
                        highlightColor: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Column(
                    children: [
                      if (onAssetTap case final callback?)
                        TempleCardEntryButton(
                          icon: LucideIcons.walletCards,
                          onPressed: callback,
                        ),
                      if (onAssetTap != null && onLinkTap != null)
                        const SizedBox(height: 8),
                      if (onLinkTap case final callback?)
                        TempleCardEntryButton(
                          icon: LucideIcons.link,
                          onPressed: callback,
                        ),
                      if (showPlaybackButton)
                        TempleCoverPlaybackButton(
                          padding: EdgeInsets.only(
                            top: onAssetTap != null || onLinkTap != null
                                ? 8
                                : 0,
                          ),
                        ),
                    ],
                  ),
                ),
                _buildRoleInfo(),
                Positioned.fill(
                  child: TempleCoverBorderOverlay(
                    refine: refine,
                    borderRadius: radius,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return TempleCoverPlayback(coverUrls: [coverUrl], child: card);
  }

  /// 构建封面图片，并在提供标识时启用图片过渡动画
  Widget _buildImageLayer() {
    final image = TempleCoverImage(coverUrl: coverUrl, avatarUrl: avatarUrl);

    final tag = heroTag;
    return Positioned.fill(
      child: tag == null ? image : Hero(tag: tag, child: image),
    );
  }

  /// 加深封面底部以提高文字可读性
  Widget _buildReadingOverlay() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 114,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF2F2830).withValues(alpha: 0),
              const Color(0xFF2F2830).withValues(alpha: 0.29),
              const Color(0xFF2F2830).withValues(alpha: 0.50),
            ],
            stops: const [0, 0.58, 1],
          ),
        ),
      ),
    );
  }

  /// 按卡片配置显示角色信息与所属用户
  Widget _buildRoleInfo() {
    if (!showCharacterInfo && !showOwnerInfo) {
      return const SizedBox.shrink();
    }

    final characterContent = SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                characterName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                  height: 1.05,
                ),
              ),
            ),
            const SizedBox(width: 7),
            LevelBadge(level: characterLevel, zeroCount: zeroCount),
          ],
        ),
      ),
    );

    final ownerText = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
      child: Text(
        ownerLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.80),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final content = Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, showOwnerInfo ? 18 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showCharacterInfo) ...[
            if (onCharacterTap case final tapCallback?)
              Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  onTap: tapCallback,
                  borderRadius: BorderRadius.circular(10),
                  splashColor: Colors.white.withValues(alpha: 0.10),
                  highlightColor: Colors.white.withValues(alpha: 0.05),
                  child: characterContent,
                ),
              )
            else
              characterContent,
            if (showOwnerInfo) const SizedBox(height: 4),
          ],
          if (showOwnerInfo)
            Row(
              children: [
                Expanded(
                  child: onUserTap != null
                      ? Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          child: InkWell(
                            onTap: onUserTap,
                            borderRadius: BorderRadius.circular(8),
                            splashColor: Colors.white.withValues(alpha: 0.10),
                            highlightColor: Colors.white.withValues(
                              alpha: 0.05,
                            ),
                            child: ownerText,
                          ),
                        )
                      : ownerText,
                ),
                const SizedBox(width: 8),
                _TempleCardStarBadge(highlighted: starForces >= 10000),
              ],
            ),
        ],
      ),
    );

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: onTap != null
          ? Listener(
              // 底部信息区拦截空白处的点击，避免误开封面
              behavior: HitTestBehavior.opaque,
              child: content,
            )
          : content,
    );
  }
}

/// 圣殿卡片入口按钮
class TempleCardEntryButton extends StatelessWidget {
  /// 创建圣殿卡片入口按钮
  ///
  /// [key] Flutter 组件标识
  /// [icon] 入口图标
  /// [onPressed] 点击回调
  const TempleCardEntryButton({
    super.key,
    required this.icon,
    required this.onPressed,
  });

  /// 入口图标
  final IconData icon;

  /// 点击回调
  final VoidCallback onPressed;

  /// 构建圣殿卡片入口按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.28),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        splashColor: Colors.white.withValues(alpha: 0.12),
        highlightColor: Colors.white.withValues(alpha: 0.06),
        child: SizedBox.square(
          dimension: 28,
          child: Icon(icon, size: 14, color: Colors.white),
        ),
      ),
    );
  }
}

/// 圣殿卡片星之力徽标
class _TempleCardStarBadge extends StatelessWidget {
  /// 创建圣殿卡片星之力徽标
  ///
  /// [highlighted] 是否高亮
  const _TempleCardStarBadge({required this.highlighted});

  /// 是否高亮
  final bool highlighted;

  /// 构建圣殿卡片星之力徽标
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return Icon(
      highlighted ? Icons.star_rounded : Icons.star_border_rounded,
      color: const Color(0xFFFFD25A),
      size: 20,
      shadows: [
        Shadow(
          color: Colors.black.withValues(alpha: 0.09),
          offset: const Offset(0, 1),
          blurRadius: 3,
        ),
      ],
    );
  }
}
