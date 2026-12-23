import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_rank_change_badge.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_ranking_format.dart';
import 'package:magrail_app/features/user/widgets/user_avatar.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 番市首富 sliver 列表
class UserWealthRankingSliverList extends StatelessWidget {
  /// 创建番市首富 sliver 列表
  ///
  /// [key] Flutter 组件标识
  /// [items] 服务端已排序的榜单条目
  /// [sortMode] 当前榜单
  /// [isEntrySelf] 判断条目是否属于当前登录本人的回调
  /// [onEntryTap] 点击榜行打开玩家概览的回调
  const UserWealthRankingSliverList({
    super.key,
    required this.items,
    required this.sortMode,
    required this.isEntrySelf,
    required this.onEntryTap,
  });

  /// 服务端已排序的榜单条目
  final List<WealthPlayerEntry> items;

  /// 当前榜单
  final WealthSortMode sortMode;

  /// 判断条目是否属于当前登录本人的回调
  final bool Function(WealthPlayerEntry entry) isEntrySelf;

  /// 点击榜行打开玩家概览的回调
  final ValueChanged<WealthPlayerEntry> onEntryTap;

  /// 构建番市首富 sliver 列表
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return SliverList.separated(
      itemCount: items.length,
      separatorBuilder: (context, index) => const _WealthRankingDivider(),
      itemBuilder: (context, index) {
        final item = items[index];
        return _WealthRankingRow(
          item: item,
          sortMode: sortMode,
          isSelf: isEntrySelf(item),
          onTap: () => onEntryTap(item),
        );
      },
    );
  }
}

/// 番市首富骨架列表
class UserWealthRankingSkeletonList extends StatelessWidget {
  /// 创建番市首富骨架列表
  ///
  /// [key] Flutter 组件标识
  /// [itemCount] 骨架条目数量
  const UserWealthRankingSkeletonList({super.key, this.itemCount = 12});

  /// 骨架条目数量
  final int itemCount;

  /// 构建番市首富骨架列表
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return SliverList.separated(
      itemCount: itemCount,
      separatorBuilder: (context, index) => const _WealthRankingDivider(),
      itemBuilder: (context, index) => const _WealthRankingSkeletonRow(),
    );
  }
}

/// 番市首富单条排行行
class _WealthRankingRow extends StatelessWidget {
  /// 创建番市首富排行行
  ///
  /// [item] 玩家条目
  /// [sortMode] 当前榜单
  /// [isSelf] 是否属于当前登录本人
  /// [onTap] 行点击回调
  const _WealthRankingRow({
    required this.item,
    required this.sortMode,
    required this.isSelf,
    required this.onTap,
  });

  /// 玩家条目
  final WealthPlayerEntry item;

  /// 当前榜单
  final WealthSortMode sortMode;

  /// 是否属于当前登录本人
  final bool isSelf;

  /// 行点击回调
  final VoidCallback onTap;

  /// 构建番市首富排行行
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final rank = item.rankForSort(sortMode);
    final isTopThree = rank != null && rank >= 1 && rank <= 3;
    final rankChange = sortMode == WealthSortMode.assets
        ? item.assetRankChange
        : WealthRankChange.unknown;
    final accountName = item.name.trim();

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: _WealthRankingRowLayout(
          rank: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              rank?.toString() ?? '--',
              style: TextStyle(
                color: isTopThree || isSelf
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
                fontSize: isTopThree ? 18 : 14,
                fontWeight: isTopThree ? FontWeight.w800 : FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          avatar: UserAvatar(
            imageUrl: item.avatar,
            isBanned: false,
            size: _WealthRankingRowLayout.avatarSize,
          ),
          identity: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                spacing: 6,
                children: [
                  Flexible(
                    flex: 2,
                    child: Text(
                      item.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (rankChange.isVisible)
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: WealthRankChangeBadge(change: rankChange),
                      ),
                    ),
                ],
              ),
              if (accountName.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  '@$accountName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
          amount: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              WealthRankingFormat.compactCurrency(
                item.primaryAmountForSort(sortMode),
              ),
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 保持榜单实数据与加载骨架的列位置一致
class _WealthRankingRowLayout extends StatelessWidget {
  /// 创建排行列表的单行布局
  ///
  /// [rank] 榜单名次
  /// [avatar] 用户头像或骨架
  /// [identity] 用户昵称和用户名
  /// [amount] 当前榜单对应的金额
  const _WealthRankingRowLayout({
    required this.rank,
    required this.avatar,
    required this.identity,
    required this.amount,
  });

  /// 头像尺寸，与底部本人概览一致
  static const double avatarSize = 42;

  static const double _horizontalInset =
      AppSafeAreaInsets.primaryPageHorizontal + 12;
  static const double _rankWidth = 28;
  static const double _rankGap = 8;
  static const double _identityGap = 12;

  /// 从文字列起画分割线，使名次和头像区域保持连续
  static const double dividerInset =
      _horizontalInset + _rankWidth + _rankGap + avatarSize + _identityGap;

  /// 榜单名次
  final Widget rank;

  /// 用户头像或骨架
  final Widget avatar;

  /// 用户昵称和用户名
  final Widget identity;

  /// 当前榜单对应的金额
  final Widget amount;

  /// 构建排名、头像、用户信息、金额与箭头
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AppSafeAreaInsets.symmetricHorizontal(
        context,
        horizontal: _horizontalInset,
        vertical: 10,
      ),
      child: Row(
        children: [
          SizedBox(
            width: _rankWidth,
            child: Center(child: rank),
          ),
          const SizedBox(width: _rankGap),
          avatar,
          const SizedBox(width: _identityGap),
          Expanded(flex: 3, child: identity),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerRight,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 116),
                child: amount,
              ),
            ),
          ),
          const SizedBox(width: 2),
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

/// 从头像右侧的文字列开始分隔排行行
class _WealthRankingDivider extends StatelessWidget {
  /// 创建榜单行间分割线
  const _WealthRankingDivider();

  /// 构建行间分割线
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: AppSafeAreaInsets.fromLTRB(
        context,
        left: _WealthRankingRowLayout.dividerInset,
        top: 0,
        right: _WealthRankingRowLayout._horizontalInset,
        bottom: 0,
      ),
      child: Divider(
        height: 1,
        thickness: 0.6,
        color: colors.outlineVariant.withValues(
          alpha: colors.brightness == Brightness.dark ? 0.32 : 0.58,
        ),
      ),
    );
  }
}

/// 沿用排行行列位置的加载骨架
class _WealthRankingSkeletonRow extends StatelessWidget {
  /// 创建番市首富骨架行
  const _WealthRankingSkeletonRow();

  /// 构建与真实内容一致的行骨架
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return const Skeletonizer.zone(
      child: _WealthRankingRowLayout(
        rank: Bone(width: 20, height: 14),
        avatar: Bone.circle(size: _WealthRankingRowLayout.avatarSize),
        identity: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Bone(width: 100, height: 14),
            SizedBox(height: 4),
            Bone(width: 72, height: 11),
          ],
        ),
        amount: Bone(width: 64, height: 14),
      ),
    );
  }
}
