part of 'bot_temple_list_sheet.dart';

/// 构建已选圣殿的自适应网格，资料缺失的条目保留位置和移除入口
///
/// [ids] 当前筛选后的已选角色 ID
/// [lookup] 当前账户的圣殿缓存
/// [retrying] 是否正在重试读取失败的条目
/// [onRemove] 移除指定圣殿的回调
Widget _buildTempleListSelectedGrid({
  required List<String> ids,
  required BotLookupService lookup,
  required bool retrying,
  required ValueChanged<String> onRemove,
}) {
  final ownerLabel = lookup.templeOwnerLabel;
  return SliverLayoutBuilder(
    builder: (context, constraints) {
      final metrics = UserTempleResponsiveGrid.resolveMetrics(
        constraints.crossAxisExtent,
        AppSafeAreaInsets.horizontalSum(context),
      );
      return SliverPadding(
        padding: AppSafeAreaInsets.fromLTRB(
          context,
          left: UserTempleResponsiveGrid.horizontalPadding,
          top: UserTempleResponsiveGrid.topPadding,
          right: UserTempleResponsiveGrid.horizontalPadding,
          bottom: 0,
        ),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: metrics.crossAxisCount,
            mainAxisSpacing: UserTempleResponsiveGrid.mainAxisSpacing,
            crossAxisSpacing: UserTempleResponsiveGrid.crossAxisSpacing,
            childAspectRatio: metrics.childAspectRatio,
          ),
          delegate: SliverChildBuilderDelegate((context, index) {
            final id = ids[index];
            final parsed = int.tryParse(id);
            final item = parsed == null
                ? null
                : lookup.cachedTemple(parsed)?.userTemple;
            if (item != null) {
              return BotTempleSelectionCard(
                key: ValueKey(id),
                item: item,
                ownerLabel: ownerLabel,
                width: metrics.cardWidth,
                onRemove: () => onRemove(id),
              );
            }
            final failed = parsed != null && lookup.isTempleFailed(parsed);
            final loading =
                parsed != null &&
                parsed > 0 &&
                !lookup.hasTempleCache(parsed) &&
                (!failed || retrying);
            return BotSelectedTemplePlaceholder(
              key: ValueKey(id),
              characterId: id,
              loading: loading,
              failed: failed,
              onRemove: () => onRemove(id),
            );
          }, childCount: ids.length),
        ),
      );
    },
  );
}
