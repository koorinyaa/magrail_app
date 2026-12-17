part of '../temple_asset_magic_action_sheet.dart';

/// 圣殿资产魔法道具确认预览
class _TempleAssetMagicTemplePreview extends StatelessWidget {
  /// 创建魔法道具确认中的当前圣殿
  ///
  /// [data] 当前圣殿资产卡片展示数据
  const _TempleAssetMagicTemplePreview({required this.data});

  /// 当前圣殿资产卡片展示数据
  final TempleAssetCardData data;

  /// 在道具确认页显示当前圣殿封面、等级和资产进度
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final coverUrl = TinygrailAssetUrls.getSmallCover(data.cover);
    final avatarUrl = TinygrailAssetUrls.normalizeAvatar(data.avatar);
    final progress = !data.hasTemple || data.sacrifices <= 0
        ? 0.0
        : (data.assets / data.sacrifices).clamp(0.0, 1.0).toDouble();
    final progressColor = templeLevelThemeColor(data.level);
    final trackColor = colorScheme.onSurfaceVariant.withValues(
      alpha: isDark ? 0.24 : 0.14,
    );
    final assetLabel = data.hasTemple
        ? '${Formatters.groupedNumber(data.assets)} / '
              '${Formatters.groupedNumber(data.sacrifices)}'
        : '-- / --';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.center,
          child: SizedBox(
            width: 96,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 128,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.14 : 0.08,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          TempleCoverImage(
                            coverUrl: coverUrl,
                            avatarUrl: avatarUrl,
                            placeholderIconSize: 24,
                          ),
                          if (data.hasTemple)
                            Positioned(
                              left: 6,
                              top: 6,
                              child: TempleLevelBadge(
                                templeLevel: data.level,
                                refine: data.refine,
                                height: 20,
                                minWidth: 26,
                                horizontalPadding: 8,
                                fontSize: 10,
                              ),
                            ),
                          if (data.hasTemple)
                            Positioned.fill(
                              child: TempleCoverBorderOverlay(
                                refine: data.refine,
                                borderRadius: BorderRadius.circular(12),
                                platinumBorderWidth: 2.2,
                                showStandardBorder: false,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  assetLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 4,
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 4,
                      backgroundColor: trackColor,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        progressColor.withValues(alpha: isDark ? 0.92 : 0.86),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 魔法道具确认中的目标角色
class _TempleAssetMagicTargetPreview extends StatelessWidget {
  /// 创建魔法道具确认中的目标角色
  ///
  /// [target] 已选择的目标角色
  /// [stockText] 目标角色胶囊文案
  const _TempleAssetMagicTargetPreview({required this.target, this.stockText});

  /// 已选择的目标角色
  final CharacterDetailSearchItem target;

  /// 目标角色胶囊文案
  final String? stockText;

  /// 构建魔法道具确认中的目标角色
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final stockText =
        this.stockText ?? '持股 ${Formatters.groupedNumber(target.userTotal)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.center,
          child: CharacterAvatar(
            imageUrl: TinygrailAssetUrls.normalizeAvatar(target.icon),
            size: 56,
            borderRadius: 18,
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.center,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(
                alpha: colorScheme.brightness == Brightness.dark ? 0.32 : 0.68,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              child: Text(
                stockText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
