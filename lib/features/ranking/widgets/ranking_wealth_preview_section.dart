import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_ranking_format.dart';
import 'package:magrail_app/features/user/widgets/user_avatar.dart';
import 'package:magrail_app/features/user/widgets/user_profile_card_components.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 排行榜一级页资产或股息横向用户预览区
///
/// 展示前 10 位用户的头像、居中昵称与排名徽标及缩略金额
class RankingWealthPreviewSection extends StatelessWidget {
  /// 创建资产或股息横向用户预览区
  ///
  /// [key] Flutter 组件标识
  /// [sortMode] 对应的榜单
  /// [items] 服务端已排序的榜单条目，组件内部截取前 10 条
  /// [isLoading] 是否正在首次加载且尚无缓存
  /// [errorMessage] 首次加载失败文案，无错误或已有数据时为空
  /// [onRetry] 首次加载失败时的重试回调
  /// [onAvatarTap] 点击用户头像时打开该玩家详情的回调
  const RankingWealthPreviewSection({
    super.key,
    required this.sortMode,
    required this.items,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onAvatarTap,
  });

  static const int _previewLimit = 10;
  static const int _skeletonCount = 5;
  static const double _itemWidth = 100;
  static const double _itemGap = 12;
  static const double _avatarSize = 80;

  /// 对应的榜单
  final WealthSortMode sortMode;

  /// 服务端已排序的榜单条目，组件内部截取前 10 条
  final List<WealthPlayerEntry> items;

  /// 是否正在首次加载且尚无缓存
  final bool isLoading;

  /// 首次加载失败文案，无错误或已有数据时为空
  final String? errorMessage;

  /// 首次加载失败时的重试回调
  final VoidCallback onRetry;

  /// 点击用户头像时打开该玩家详情的回调
  final ValueChanged<WealthPlayerEntry> onAvatarTap;

  /// 构建资产或股息横向用户预览区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const _WealthPreviewSkeletonStrip();
    }

    final message = errorMessage;
    if (message != null) {
      return Padding(
        padding: AppSafeAreaInsets.fromLTRB(
          context,
          left: AppSafeAreaInsets.previewHorizontal,
          top: 4,
          right: AppSafeAreaInsets.previewHorizontal,
          bottom: 4,
        ),
        child: AppLoadFailedState(message: message, onActionPressed: onRetry),
      );
    }

    final previewItems = items.take(_previewLimit).toList(growable: false);
    if (previewItems.isEmpty) {
      final colorScheme = Theme.of(context).colorScheme;
      return Padding(
        padding: AppSafeAreaInsets.fromLTRB(
          context,
          left: AppSafeAreaInsets.previewHorizontal,
          top: 20,
          right: AppSafeAreaInsets.previewHorizontal,
          bottom: 20,
        ),
        child: Text(
          '当前快照暂无可展示的用户',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: AppSafeAreaInsets.fromLTRB(
        context,
        left: AppSafeAreaInsets.previewHorizontal,
        top: 6,
        right: AppSafeAreaInsets.previewHorizontal,
        bottom: 4,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < previewItems.length; i += 1) ...[
            if (i > 0) const SizedBox(width: _itemGap),
            _WealthPreviewItem(
              entry: previewItems[i],
              sortMode: sortMode,
              onAvatarTap: () => onAvatarTap(previewItems[i]),
            ),
          ],
        ],
      ),
    );
  }
}

/// 单个横向用户预览条目
class _WealthPreviewItem extends StatelessWidget {
  /// 创建单个横向用户预览条目
  ///
  /// [entry] 玩家榜单条目
  /// [sortMode] 当前榜单
  /// [onAvatarTap] 点击用户头像时的回调
  const _WealthPreviewItem({
    required this.entry,
    required this.sortMode,
    required this.onAvatarTap,
  });

  /// 玩家榜单条目
  final WealthPlayerEntry entry;

  /// 当前榜单
  final WealthSortMode sortMode;

  /// 点击用户头像时的回调
  final VoidCallback onAvatarTap;

  /// 构建单个横向用户预览条目
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final rank = entry.rankForSort(sortMode);
    final amountText = WealthRankingFormat.compactCurrency(
      entry.primaryAmountForSort(sortMode),
    );

    return SizedBox(
      width: RankingWealthPreviewSection._itemWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            children: [
              UserAvatar(
                imageUrl: entry.avatar,
                isBanned: false,
                size: RankingWealthPreviewSection._avatarSize,
              ),
              // 透明材质叠在头像上方，使图片加载后仍能显示圆形点击反馈
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onAvatarTap,
                    customBorder: const CircleBorder(),
                    splashColor: colorScheme.onSurface.withValues(alpha: 0.12),
                    highlightColor: colorScheme.onSurface.withValues(
                      alpha: 0.08,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Text(
                  entry.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    height: 1.32,
                  ),
                ),
              ),
              if (rank != null) ...[
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: UserProfileRankBadge(rank: rank, isCompact: true),
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            amountText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.3,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// 横向用户预览区首次加载骨架
class _WealthPreviewSkeletonStrip extends StatelessWidget {
  /// 创建横向用户预览区骨架
  const _WealthPreviewSkeletonStrip();

  /// 构建横向用户预览区骨架
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      padding: AppSafeAreaInsets.fromLTRB(
        context,
        left: AppSafeAreaInsets.previewHorizontal,
        top: 6,
        right: AppSafeAreaInsets.previewHorizontal,
        bottom: 4,
      ),
      child: Skeletonizer.zone(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (
              var i = 0;
              i < RankingWealthPreviewSection._skeletonCount;
              i += 1
            ) ...[
              if (i > 0)
                const SizedBox(width: RankingWealthPreviewSection._itemGap),
              SizedBox(
                width: RankingWealthPreviewSection._itemWidth,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Bone.circle(
                      size: RankingWealthPreviewSection._avatarSize,
                    ),
                    const SizedBox(height: 8),
                    Bone(
                      width: 72,
                      height: 13,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    const SizedBox(height: 5),
                    Bone(
                      width: 56,
                      height: 11,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
