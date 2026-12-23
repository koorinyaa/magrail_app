part of 'wealth_ranking_tab_view.dart';

/// 固定在列表底部的本人排行浮条，整条可点击打开详情抽屉
class _WealthMineFloatingSummary extends StatelessWidget {
  /// 创建底部本人排行浮条
  ///
  /// [sortMode] 当前榜单对应的排名类型
  /// [overview] 当前会话内的本人概览
  /// [onTap] 打开本人概览抽屉的回调
  const _WealthMineFloatingSummary({
    required this.sortMode,
    required this.overview,
    required this.onTap,
  });

  /// 当前榜单对应的排名类型
  final WealthSortMode sortMode;

  /// 当前会话内的本人概览
  final WealthOverviewData overview;

  /// 打开本人概览抽屉的回调
  final VoidCallback onTap;

  /// 构建固定使用最低玻璃特效的底部本人排行浮条
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final glassSettings = GlassThemeHelpers.resolveSettings(context).copyWith(
      blur: AppBlurStyle.sigma,
      glassColor: AppBlurStyle.surfaceColor(context),
    );

    return SafeArea(
      top: false,
      left: false,
      right: false,
      child: Padding(
        padding: AppSafeAreaInsets.fromLTRB(
          context,
          left: AppSafeAreaInsets.primaryPageHorizontal,
          top: 8,
          right: AppSafeAreaInsets.primaryPageHorizontal,
          bottom: 10,
        ),
        child: GlassContainer(
          shape: const LiquidRoundedRectangle(borderRadius: 999),
          quality: GlassQuality.minimal,
          useOwnLayer: true,
          settings: glassSettings,
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: _buildOverviewContent(context),
          ),
        ),
      ),
    );
  }

  /// 构建有本人概览时的浮条内容
  ///
  /// [context] 当前组件树上下文
  Widget _buildOverviewContent(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final player = overview.player;
    final rank = player.rankForSort(sortMode);
    final rankChange =
        sortMode == WealthSortMode.assets && rank != null && rank <= 100
        ? player.assetRankChange
        : WealthRankChange.unknown;
    final rawUpdated = overview.updated.trim();
    final relativeUpdated = rawUpdated.isEmpty
        ? ''
        : TinygrailFormatters.relativeTime(rawUpdated, showSeconds: true);
    final amountText = WealthRankingFormat.compactCurrency(
      player.primaryAmountForSort(sortMode),
    );

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final placeAmountBelow =
                constraints.maxWidth < 270 ||
                MediaQuery.textScalerOf(context).scale(14.5) > 19;
            final amount = Text(
              amountText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            );
            return Row(
              children: [
                UserAvatar(imageUrl: player.avatar, isBanned: false, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            flex: 2,
                            child: Text(
                              player.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colorScheme.onSurface,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (rank != null) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              flex: rankChange.isVisible ? 2 : 1,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: MediaQuery.withClampedTextScaling(
                                  maxScaleFactor: 1.25,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      UserProfileRankBadge(
                                        rank: rank,
                                        isCompact: true,
                                      ),
                                      if (rankChange.isVisible) ...[
                                        const SizedBox(width: 4),
                                        WealthRankChangeBadge(
                                          change: rankChange,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (relativeUpdated.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          '更新于 $relativeUpdated',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      if (placeAmountBelow) amount,
                    ],
                  ),
                ),
                if (!placeAmountBelow) ...[
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 116),
                    child: amount,
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 已登录且尚无本人概览时显示的提示及刷新入口
class _WealthMineUnavailable extends StatelessWidget {
  /// 创建本人概览提示
  ///
  /// [isRefreshingOverview] 是否正在请求本人概览
  /// [onRefreshOverview] 刷新本人概览的回调
  const _WealthMineUnavailable({
    required this.isRefreshingOverview,
    required this.onRefreshOverview,
  });

  /// 是否正在请求本人概览
  final bool isRefreshingOverview;

  /// 刷新本人概览的回调
  final VoidCallback onRefreshOverview;

  /// 构建已登录且暂无本人快照时的提示与刷新入口
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: AppSafeAreaInsets.symmetricHorizontal(
        context,
        horizontal: AppSafeAreaInsets.primaryPageHorizontal,
        vertical: 8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '暂无个人排名快照',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: isRefreshingOverview ? null : onRefreshOverview,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(isRefreshingOverview ? '正在刷新' : '刷新概览'),
          ),
        ],
      ),
    );
  }
}
