part of 'bot_temple_list_sheet.dart';

/// 为黑白名单的两个页签构建网格和加载状态
extension _TempleListSlivers on _BotTempleListSheetState {
  /// 展示可点选的本人圣殿，并保留加载、分页失败时已有的卡片
  ///
  /// [items] 当前关键词已加载的圣殿
  /// [selectedIds] 名单内的角色 ID 集合
  List<Widget> _buildAllSlivers(
    List<UserTempleApiItem> items,
    Set<String> selectedIds,
  ) {
    final ownerLabel = widget.lookup.templeOwnerLabel;
    final loading = _search.loading || (_search.hasMore && items.isEmpty);
    final failed = _search.error.isNotEmpty;
    if (failed && items.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Center(
            child: AppLoadFailedState(
              message: '请检查网络后重试',
              onActionPressed: _search.retry,
            ),
          ),
        ),
      ];
    }
    if (!loading && items.isEmpty) {
      return [
        _buildTempleListEmpty(
          context,
          _allSearchController.text.trim().isEmpty ? '暂无圣殿' : '未找到匹配圣殿',
        ),
      ];
    }
    return [
      if (items.isNotEmpty)
        UserTempleResponsiveGrid(
          items: items,
          ownerLabel: ownerLabel,
          itemBuilder: (context, item, width) {
            final id = '${item.characterId}';
            final selected = selectedIds.contains(id);
            return BotTempleSelectionCard(
              item: item,
              ownerLabel: ownerLabel,
              width: width,
              selected: selected,
              enabled: selected || selectedIds.length < botTempleListLimit,
              onTap: () => _toggleOne(id),
            );
          },
        ),
      if (loading) UserTempleSkeletonGrid(itemCount: items.isEmpty ? 12 : 3),
      if (failed)
        SliverToBoxAdapter(
          child: Center(
            child: TextButton(
              onPressed: _search.retry,
              child: const Text('加载失败，点击重试'),
            ),
          ),
        ),
    ];
  }

  /// 展示已选网格和资料重试入口
  ///
  /// [context] 当前组件树上下文
  /// [filtered] 当前搜索筛选后的角色 ID
  List<Widget> _buildSelectedSlivers(
    BuildContext context,
    List<String> filtered,
  ) {
    final lookup = widget.lookup;
    return [
      if (botHasFailedTempleLookup(_values, lookup))
        SliverToBoxAdapter(
          child: Padding(
            padding: AppSafeAreaInsets.symmetricHorizontal(
              context,
              horizontal: 16,
            ),
            child: Row(
              children: [
                const Expanded(child: Text('部分已选圣殿资料读取失败')),
                TextButton(
                  onPressed: _retryingSelected
                      ? null
                      : () => unawaited(_ensureSelectedCached(force: true)),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        ),
      if (filtered.isEmpty)
        _buildTempleListEmpty(
          context,
          _selectedSearchController.text.trim().isEmpty ? '尚未选择圣殿' : '未找到匹配圣殿',
        )
      else
        _buildTempleListSelectedGrid(
          ids: filtered,
          lookup: lookup,
          retrying: _retryingSelected,
          onRemove: _toggleOne,
        ),
    ];
  }
}

/// 展示当前页签的空状态
///
/// [context] 当前组件树上下文
/// [message] 无数据或无匹配结果的提示
Widget _buildTempleListEmpty(BuildContext context, String message) {
  return SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}
