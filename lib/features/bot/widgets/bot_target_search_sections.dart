part of 'bot_target_search_sheet.dart';

// 为角色行左侧圆形选择标记预留宽度
const _selectionExtent = 26.0;

/// 构建角色历史和候选结果区块
extension _BotTargetSearchSections on _BotTargetSearchSheetState {
  /// 在默认角色列表上方显示可横滑的历史卡片
  ///
  /// [context] 当前组件树上下文
  Widget _buildRecentTargets(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final horizontal = AppSafeAreaInsets.symmetricHorizontal(
      context,
      horizontal: 18,
    );
    final history = _recentNames.entries.toList(growable: false);
    final isFisheye = widget.isFisheye;
    final radius = BorderRadius.circular(14);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: horizontal.add(const EdgeInsets.only(top: 12, bottom: 6)),
          child: Row(
            children: [
              Expanded(child: _targetSectionTitle(context, '最近使用')),
              if (_recentFailed)
                BotActionButton(
                  label: '重试',
                  compact: true,
                  variant: BotButtonVariant.ghost,
                  onPressed: () => unawaited(_loadRecentTargets()),
                ),
            ],
          ),
        ),
        if (_recentLoading || history.isNotEmpty)
          SnappingHorizontalListView(
            height: UserCharacterAssetSliverList.itemExtent + 10,
            itemCount: _recentLoading ? 2 : history.length,
            itemExtent: isFisheye ? 206 : 230,
            separatorExtent: 8,
            padding: horizontal.add(const EdgeInsets.symmetric(vertical: 4)),
            itemBuilder: (context, index) {
              if (_recentLoading) {
                return BotSurfaceCard(
                  padding: EdgeInsets.zero,
                  borderRadius: 14,
                  child: CharacterAssetRowSkeleton(
                    showLevel: false,
                    metricCount: isFisheye ? 1 : 2,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                );
              }
              final entry = history[index];
              final item = _recentDetails[entry.key] ??
                  BotCharacterLookup(
                    characterId: entry.key,
                    name: '',
                    avatarUrl: '',
                    state: BotCharacterState.failed,
                  );
              return BotSurfaceCard(
                padding: EdgeInsets.zero,
                borderRadius: 14,
                child: ClipRRect(
                  borderRadius: radius,
                  child: _buildCandidate(
                    context,
                    item,
                    showDivider: false,
                    recent: true,
                    fallbackName: entry.value,
                  ),
                ),
              );
            },
          ),
        if (_recentFailed)
          Padding(
            padding: horizontal.add(const EdgeInsets.only(bottom: 8)),
            child: Text(
              history.isEmpty
                  ? '最近使用暂时无法读取'
                  : '部分角色资料暂时无法读取',
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
            ),
          ),
      ],
    );
  }

  /// 构建默认角色列表标题
  ///
  /// [context] 当前组件树上下文
  Widget _buildDefaultTargetTitle(BuildContext context) {
    return SliverPadding(
      padding: AppSafeAreaInsets.symmetricHorizontal(context, horizontal: 18)
          .add(const EdgeInsets.only(top: 12, bottom: 4)),
      sliver: SliverToBoxAdapter(
        child: _targetSectionTitle(context, widget.isFisheye ? '幻想乡' : '我的角色'),
      ),
    );
  }

  /// 构建历史与默认列表的分区标题
  ///
  /// [context] 当前组件树上下文
  /// [label] 分区标题
  Widget _targetSectionTitle(BuildContext context, String label) {
    return Text(
      label,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  /// 以用户角色页的列表样式呈现当前候选及搜索状态
  ///
  /// [context] 当前组件树上下文
  Widget _buildResults(BuildContext context) {
    final count = _displayCount;
    if (count == 0 &&
        (_loading || (_query.isEmpty && _hasMore && !_failed))) {
      return const CharacterAssetSkeletonSliverList(
        itemHorizontalPadding: 18 + _selectionExtent,
        contentPadding: EdgeInsets.zero,
      );
    }
    if (count == 0 && _failed) {
      return AppLoadFailedSliver(
        message: '请检查网络后重试',
        onActionPressed: _retry,
      );
    }
    if (count == 0) {
      final String message;
      if (_query.isEmpty) {
        message = widget.isFisheye ? '幻想乡暂无角色' : '暂无角色';
      } else {
        message = '未找到匹配角色';
      }
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    final list = SliverFixedExtentList(
      itemExtent: UserCharacterAssetSliverList.itemExtent,
      delegate: SliverChildBuilderDelegate(
        (context, index) => _buildCandidate(
          context,
          _candidates[index],
          showDivider: index < count - 1,
        ),
        childCount: count,
      ),
    );
    if (_query.isNotEmpty && !_loading && !_failed) {
      return list;
    }
    return SliverMainAxisGroup(
      slivers: [
        list,
        PaginationFooterSliver(
          isLoadingMore: _loading,
          hasLoadMoreError: _failed,
          canLoadMore: _query.isEmpty ? _hasMore : count < _candidates.length,
          completedLabel: '没有更多角色了',
          onRetry: _retry,
        ),
      ],
    );
  }

  /// 构建共用的候选角色行，历史中保留暂不可选的角色
  ///
  /// [context] 当前组件树上下文
  /// [item] 角色查询结果
  /// [showDivider] 是否显示行尾分隔线
  /// [recent] 是否为横滑历史卡片
  /// [fallbackName] 查询资料无名称时使用的历史名称
  Widget _buildCandidate(
    BuildContext context,
    BotCharacterLookup item, {
    required bool showDivider,
    bool recent = false,
    String fallbackName = '',
  }) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final id = '${item.characterId}';
    final selected = _selected.containsKey(id);
    final trade = item.state == BotCharacterState.trade;
    final enabled = selected || (trade && _selected.length < widget.limit);
    final name = TinygrailFormatters.decodeHtmlEntities(
      item.name.isEmpty ? fallbackName : item.name,
    );
    final gensokyoAmount = item.gensokyoAmount;
    final userTotal = item.userTotal;
    final level = item.level;
    final row = CharacterAssetRowShell(
      name: name.isEmpty && !recent ? '未知角色' : name,
      avatarUrl: item.avatarUrl,
      level: !recent && level != null && level >= 0 ? level : null,
      zeroCount: item.zeroCount,
      metrics: [
        if (!trade)
          CharacterAssetMetric(
            value: switch (item.state) {
              BotCharacterState.ico => 'ICO 中',
              BotCharacterState.initial => '未上市',
              _ => '资料读取失败',
            },
            isValueMuted: true,
          )
        else if (!widget.isFisheye) ...[
          if (userTotal != null)
            CharacterAssetMetric(
              value: '',
              valueWidget: buildCharacterAssetAmountPill(
                context,
                text: '${botFormatExactInt(userTotal)}股',
              ),
            ),
          CharacterAssetMetric(
            value: recent && widget.lookup.isTempleFailed(item.characterId)
                ? '圣殿读取失败'
                : botFormatTargetTempleAssets(
                    widget.lookup.cachedTemple(item.characterId),
                  ),
            isValueMuted: true,
          ),
        ] else if (gensokyoAmount != null)
          CharacterAssetMetric(
            label: '幻想乡',
            value: '${Formatters.groupedNumber(gensokyoAmount)} 股',
            isValueMuted: true,
          ),
      ],
      leading: SizedBox(
        width: _selectionExtent,
        child: Align(
          alignment: Alignment.centerLeft,
          child: BotSelectionMark(selected: selected),
        ),
      ),
      onTap: enabled ? () => _toggle(item) : null,
      backgroundColor: selected
          ? colors.primary.withValues(alpha: isDark ? 0.14 : 0.08)
          : Colors.transparent,
      contentPadding: recent
          ? const EdgeInsets.symmetric(horizontal: 10)
          : AppSafeAreaInsets.symmetricHorizontal(context, horizontal: 18),
      tapBorderRadius: recent ? BorderRadius.circular(14) : BorderRadius.zero,
    );
    return CharacterAssetListItemShell(
      showDivider: showDivider,
      dividerLeadingInset: 74 + _selectionExtent,
      child: enabled ? row : Opacity(opacity: 0.5, child: row),
    );
  }
}
