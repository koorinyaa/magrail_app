part of 'bot_temple_priority_sheet.dart';

/// 构建已选圣殿优先级排序区
///
/// [context] 当前组件树上下文
/// [templeLabel] 圣殿用途，如充能圣殿或消耗圣殿
/// [draft] 当前已选圣殿角色 ID 列表
/// [lookup] 小圣杯圣殿查询服务
/// [hasFailedSelected] 是否存在读取失败的已选圣殿
/// [retryingDetails] 是否正在重试网格中读取失败的圣殿
/// [onOpenSearch] 打开独立搜索抽屉的回调
/// [onRetryDetails] 重试读取已选圣殿资料回调
/// [onReorder] 拖动调整优先级顺序回调
/// [onRemove] 移除指定圣殿回调
Widget _buildPrioritySelectedSliver(
  BuildContext context, {
  required String templeLabel,
  required List<String> draft,
  required BotLookupService lookup,
  required bool hasFailedSelected,
  required bool retryingDetails,
  required VoidCallback onOpenSearch,
  required VoidCallback onRetryDetails,
  required void Function(int oldIndex, int newIndex) onReorder,
  required ValueChanged<String> onRemove,
}) {
  final colorScheme = Theme.of(context).colorScheme;

  /// 根据可用资料构建已选条目并保留读取失败或未持有的位置
  ///
  /// [context] 当前组件树上下文
  /// [id] 已选圣殿对应的角色 ID
  /// [width] 网格卡片宽度
  Widget buildItem(BuildContext context, String id, double width) {
    final parsedId = int.tryParse(id);
    final cached = parsedId == null ? null : lookup.cachedTemple(parsedId);
    final failed = parsedId != null && lookup.isTempleFailed(parsedId);
    final missing =
        parsedId != null && lookup.hasTempleCache(parsedId) && cached == null;
    if (cached?.userTemple case final item?) {
      return BotTempleSelectionCard(
        item: item,
        ownerLabel: lookup.templeOwnerLabel,
        width: width,
        onRemove: () => onRemove(id),
      );
    }

    final unavailable = missing || parsedId == null || parsedId <= 0;
    return BotSelectedTemplePlaceholder(
      characterId: id,
      loading: !unavailable && (!failed || retryingDetails),
      failed: failed,
      onRemove: () => onRemove(id),
    );
  }

  final header = Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              '已选圣殿（长按拖动调整优先级）',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (hasFailedSelected)
            BotActionButton(
              label: '重试',
              variant: BotButtonVariant.ghost,
              compact: true,
              onPressed: retryingDetails ? null : onRetryDetails,
            ),
          const SizedBox(width: 8),
          BotActionButton(
            label: '添加圣殿',
            icon: LucideIcons.plus,
            compact: true,
            onPressed: onOpenSearch,
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (draft.isEmpty)
        BotSurfaceCard(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.inbox,
                size: 34,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 10),
              Text(
                '尚未添加$templeLabel',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
    ],
  );

  if (draft.isEmpty) {
    return SliverToBoxAdapter(child: header);
  }

  return SliverMainAxisGroup(
    slivers: [
      SliverToBoxAdapter(child: header),
      SliverToBoxAdapter(
        child: BotSelectedTempleGrid(
          ids: draft,
          itemBuilder: buildItem,
          onReorder: onReorder,
        ),
      ),
    ],
  );
}
