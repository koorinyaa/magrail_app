part of 'wealth_asset_lots_sheet.dart';

/// 展示概览快照中的股票持仓或圣殿资产总估值
class _AssetLotsSummary extends StatelessWidget {
  /// 创建估值明细汇总区
  ///
  /// [totalValue] 概览快照中的该类资产总估值，可为空
  /// [isTemple] 是否为圣殿资产明细
  const _AssetLotsSummary({required this.totalValue, required this.isTemple});

  /// 概览快照中的该类资产总估值，可为空
  final double? totalValue;

  /// 是否为圣殿资产明细
  final bool isTemple;

  /// 构建资产类型、总估值与正文分割线
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: AppSafeAreaInsets.fromLTRB(
        context,
        left: AppSafeAreaInsets.primaryPageHorizontal,
        top: 12,
        right: AppSafeAreaInsets.primaryPageHorizontal,
        bottom: 6,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isTemple ? '圣殿资产合计' : '股票持仓合计',
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Text(
            WealthRankingFormat.currency(totalValue),
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 28,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 16),
          Divider(
            height: 1,
            thickness: 0.6,
            color: colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ],
      ),
    );
  }
}

/// 快照已更新提示条
class _SnapshotMismatchBanner extends StatelessWidget {
  /// 创建快照已更新提示条
  ///
  /// [isRefreshing] 是否正在刷新概览
  /// [onRefreshOverview] 刷新概览回调
  const _SnapshotMismatchBanner({
    required this.isRefreshing,
    required this.onRefreshOverview,
  });

  /// 是否正在刷新概览
  final bool isRefreshing;

  /// 刷新概览回调
  final VoidCallback onRefreshOverview;

  /// 构建快照已更新提示条
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return Padding(
      padding: AppSafeAreaInsets.fromLTRB(
        context,
        left: AppSafeAreaInsets.primaryPageHorizontal,
        top: 4,
        right: AppSafeAreaInsets.primaryPageHorizontal,
        bottom: 8,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(
            0xFFF5A524,
          ).withValues(alpha: isDark ? 0.16 : 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFFF5A524).withValues(alpha: 0.35),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              Text(
                '检测到服务端已生成新快照，已暂停拼接旧分页',
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              TextButton.icon(
                onPressed: isRefreshing ? null : onRefreshOverview,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(isRefreshing ? '正在刷新' : '刷新概览'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 单条估值明细行
class _AssetLotRow extends StatelessWidget {
  /// 创建估值明细行
  ///
  /// [kind] 明细类型
  /// [item] 估值明细条目
  const _AssetLotRow({required this.kind, required this.item});

  /// 明细类型
  final WealthAssetKind kind;

  /// 估值明细条目
  final WealthAssetLot item;

  /// 构建估值明细行
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dividerColor = colorScheme.outlineVariant.withValues(alpha: 0.45);
    final quantity = WealthRankingFormat.quantity(item.quantity);
    final price = WealthRankingFormat.currency(item.price);
    final detailFormula = kind == WealthAssetKind.temples
        ? '$quantity × $price × 50%'
        : '$quantity 股 × $price';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.id > 0
            ? () => openCharacterDetail(
                context,
                characterId: item.id,
                name: item.displayName,
              )
            : null,
        child: Container(
          padding: AppSafeAreaInsets.fromLTRB(
            context,
            left: AppSafeAreaInsets.primaryPageHorizontal,
            top: 12,
            right: AppSafeAreaInsets.primaryPageHorizontal,
            bottom: 12,
          ),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: dividerColor)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        item.displayName,
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '#${item.id}',
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  Text(
                    WealthRankingFormat.compactCurrency(item.value),
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                detailFormula,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 估值明细骨架列表
class _AssetLotSkeletonSliver extends StatelessWidget {
  /// 创建估值明细骨架列表
  const _AssetLotSkeletonSliver();

  /// 构建估值明细骨架列表
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return SliverList.builder(
      itemCount: 10,
      itemBuilder: (context, index) {
        return Skeletonizer.zone(
          child: Padding(
            padding: AppSafeAreaInsets.fromLTRB(
              context,
              left: AppSafeAreaInsets.primaryPageHorizontal,
              top: 12,
              right: AppSafeAreaInsets.primaryPageHorizontal,
              bottom: 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Bone(
                      width: 140,
                      height: 15,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    const Spacer(),
                    Bone(
                      width: 82,
                      height: 15,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Bone(
                  width: 196,
                  height: 12,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
