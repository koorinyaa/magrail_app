import 'dart:async';

import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/core/widgets/snapping_horizontal_list_view.dart';
import 'package:magrail_app/features/bot/model/bot_models.dart';
import 'package:magrail_app/features/chara/search/widgets/character_search_input_bar.dart';
import 'package:magrail_app/features/user/model/user_temple_api_item.dart';
import 'package:magrail_app/features/user/widgets/user_temple_responsive_grid.dart';

import 'bot_lookup_service.dart';
import 'bot_search_footer.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_temple_search_controller.dart';
import 'bot_temple_selection_card.dart';
import 'bot_temple_selection_helpers.dart';
import 'bot_ui_tokens.dart';

/// 打开当前账户的圣殿搜索抽屉，点选后立即回填选择
///
/// [context] 当前优先级配置抽屉上下文
/// [initialIds] 父抽屉中已选的圣殿角色 ID
/// [lookup] 当前账户的小圣杯查询服务
/// [loadRecentTemples] 读取最近使用圣殿的回调
/// [maxCount] 允许选择的最大圣殿数
/// [onChanged] 同步圣殿选择到父抽屉，接收成功时返回真
Future<void> showBotTempleSearchSheet(
  BuildContext context, {
  required List<String> initialIds,
  required BotLookupService lookup,
  required Future<List<BotTempleOption>> Function() loadRecentTemples,
  required int maxCount,
  required BotDraftChange<List<String>> onChanged,
}) {
  return showBotDraftSheet<void>(
    context,
    barrierDismissible: false,
    swipeDismissible: false,
    builder: (_) => _BotTempleSearchSheet(
      initialIds: initialIds,
      lookup: lookup,
      loadRecentTemples: loadRecentTemples,
      maxCount: maxCount,
      onChanged: onChanged,
    ),
  );
}

/// 搜索当前账户的圣殿并管理本次添加或移除
class _BotTempleSearchSheet extends StatefulWidget {
  /// 创建圣殿搜索抽屉
  ///
  /// [initialIds] 打开时已经选中的圣殿角色 ID
  /// [lookup] 当前账户的小圣杯查询服务
  /// [loadRecentTemples] 读取最近使用圣殿的回调
  /// [maxCount] 允许选择的最大圣殿数
  /// [onChanged] 同步圣殿选择到父抽屉，接收成功时返回真
  const _BotTempleSearchSheet({
    required this.initialIds,
    required this.lookup,
    required this.loadRecentTemples,
    required this.maxCount,
    required this.onChanged,
  });

  final List<String> initialIds;
  final BotLookupService lookup;
  final Future<List<BotTempleOption>> Function() loadRecentTemples;
  final int maxCount;

  /// 点选或取消选中时更新父抽屉的回调
  final BotDraftChange<List<String>> onChanged;

  /// 创建圣殿搜索与选择状态
  @override
  State<_BotTempleSearchSheet> createState() => _BotTempleSearchSheetState();
}

/// 维护搜索关键词、分页滚动和本次选择
class _BotTempleSearchSheetState extends State<_BotTempleSearchSheet> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late final Object? _sessionIdentity;
  late List<String> _selectedIds;
  late final BotTempleSearchController _search;
  var _recentItems = const <BotTempleOption>[];
  var _recentLoading = false;
  var _recentFailed = false;

  bool get _isCurrent =>
      widget.lookup.isSessionIdentityCurrent(_sessionIdentity);

  /// 初始化选中项并搜索当前账户的首批圣殿
  @override
  void initState() {
    super.initState();
    _sessionIdentity = widget.lookup.currentSessionIdentity;
    _selectedIds = botDedupeTempleRoleIds(widget.initialIds);
    _search = BotTempleSearchController(
      lookup: widget.lookup,
      sessionIdentity: _sessionIdentity,
    );
    widget.lookup.addListener(_onLookupChanged);
    _scroll.addListener(_maybeLoadNextPage);
    _search.addListener(_onSearchUpdated);
    _search.updateQuery('', immediate: true);
    unawaited(_loadRecentTemples());
  }

  /// 释放搜索计时、输入、滚动控制器与会话监听
  @override
  void dispose() {
    widget.lookup.removeListener(_onLookupChanged);
    _search.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// 隐藏已失效账户的搜索结果与点选操作
  void _onLookupChanged() {
    if (mounted && !_isCurrent) {
      setState(() {});
    }
  }

  /// 更新搜索界面，并在短页布局完成后检查是否继续追加
  void _onSearchUpdated() {
    setState(() {});
    if (_search.hasMore && !_search.loading && _search.error.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadNextPage());
    }
  }

  /// 接近结果末尾时追加当前搜索的下一页
  void _maybeLoadNextPage() {
    if (!mounted || !_isCurrent || !_scroll.hasClients) {
      return;
    }
    final position = _scroll.position;
    // 空页继续请求，骨架自身的高度不计入预加载距离
    if (position.hasContentDimensions &&
        (_search.items.every((item) => item.userTemple == null) ||
            position.extentAfter <= botListPreloadExtent)) {
      _search.loadNextPage();
    }
  }

  /// 更新搜索关键词并回到网格顶部
  ///
  /// [keyword] 搜索输入内容
  /// [immediate] 是否跳过输入防抖
  void _updateQuery(String keyword, {bool immediate = false}) {
    if (!_isCurrent) {
      return;
    }
    _search.updateQuery(keyword, immediate: immediate);
    if (_scroll.hasClients) {
      _scroll.jumpTo(_scroll.position.minScrollExtent);
    }
  }

  /// 清空搜索框并重新读取首批圣殿
  void _clearSearch() {
    _input.clear();
    _updateQuery('', immediate: true);
  }

  /// 读取仍持有的最近使用圣殿，账户切换后丢弃旧结果
  Future<void> _loadRecentTemples() async {
    if (!_isCurrent || _recentLoading) {
      return;
    }
    setState(() {
      _recentLoading = true;
      _recentFailed = false;
    });
    try {
      final items = await widget.loadRecentTemples();
      if (mounted && _isCurrent) {
        setState(() {
          _recentItems = items;
          _recentLoading = false;
        });
      }
    } catch (_) {
      if (mounted && _isCurrent) {
        setState(() {
          _recentLoading = false;
          _recentFailed = true;
        });
      }
    }
  }

  /// 移除或追加选中圣殿，并将当前选择回填到父抽屉
  ///
  /// [id] 圣殿所属角色 ID
  void _toggle(String id) {
    if (!_isCurrent || !BotDraftEditScope.canEdit(context)) {
      return;
    }
    final selectedIndex = _selectedIds.indexOf(id);
    final next = [..._selectedIds];
    if (selectedIndex >= 0) {
      next.removeAt(selectedIndex);
    } else if (_selectedIds.length < widget.maxCount) {
      next.add(id);
    } else {
      return;
    }
    if (!widget.onChanged(next)) {
      return;
    }
    setState(() => _selectedIds = next);
    if (selectedIndex < 0) {
      widget.lookup.cacheRecentTemples(
        _recentItems.where((item) => '${item.characterId}' == id),
      );
    }
  }

  /// 构建最近使用及搜索结果共用的分区标题
  ///
  /// [context] 当前组件树上下文
  /// [title] 分区名称
  /// [trailing] 标题右侧的操作按钮
  Widget _buildSectionTitle(
    BuildContext context,
    String title, {
    Widget? trailing,
  }) {
    return Padding(
      padding: AppSafeAreaInsets.fromLTRB(
        context,
        left: 12,
        top: 12,
        right: 12,
        bottom: 6,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  /// 构建最近使用横滑区，确认无可展示的圣殿时返回空值
  ///
  /// [context] 当前组件树上下文
  /// [selectedIds] 当前已选的角色 ID
  Widget? _buildRecentTemples(BuildContext context, Set<String> selectedIds) {
    final colors = Theme.of(context).colorScheme;
    const width = 140.0;
    final temples = _recentItems
        .map((item) => item.userTemple)
        .nonNulls
        .toList();
    if (temples.isEmpty && !_recentLoading && !_recentFailed) {
      return null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionTitle(
          context,
          '最近使用的圣殿',
          trailing: _recentFailed
              ? BotActionButton(
                  label: '重试',
                  variant: BotButtonVariant.ghost,
                  compact: true,
                  onPressed: () => unawaited(_loadRecentTemples()),
                )
              : null,
        ),
        if (_recentLoading || temples.isNotEmpty)
          SnappingHorizontalListView(
            height: BotTempleSelectionCard.heightForWidth(width) + 12,
            itemCount: _recentLoading ? 3 : temples.length,
            itemExtent: width,
            separatorExtent: 10,
            padding: AppSafeAreaInsets.symmetricHorizontal(
              context,
              horizontal: 12,
              vertical: 6,
            ),
            itemBuilder: (context, index) => _recentLoading
                ? const UserTempleCardSkeleton()
                : _buildCandidate(temples[index], width, selectedIds),
          )
        else if (_recentFailed)
          Padding(
            padding: AppSafeAreaInsets.symmetricHorizontal(
              context,
              horizontal: 12,
              vertical: 6,
            ),
            child: Text(
              '最近使用的圣殿暂时无法读取',
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
            ),
          ),
      ],
    );
  }

  /// 构建搜索与最近使用的点选卡片
  ///
  /// [item] 用户圣殿条目
  /// [width] 卡片宽度
  /// [selectedIds] 当前已选的角色 ID
  Widget _buildCandidate(
    UserTempleApiItem item,
    double width,
    Set<String> selectedIds,
  ) {
    final id = '${item.characterId}';
    final selected = selectedIds.contains(id);
    final enabled = selected || _selectedIds.length < widget.maxCount;
    return BotTempleSelectionCard(
      item: item,
      ownerLabel: widget.lookup.templeOwnerLabel,
      width: width,
      selected: selected,
      enabled: enabled,
      onTap: () => _toggle(id),
    );
  }

  /// 构建圣殿搜索网格和底部浮动输入框
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final current = _isCurrent;
    return BotSheetScaffold(
      title: '搜索我的圣殿',
      subtitle: current ? '${_selectedIds.length} / ${widget.maxCount}' : null,
      showDragHandle: false,
      onClose: () => Navigator.of(context).pop(),
      body: !current
          ? const Center(child: Text('当前账户会话已变化，请关闭后重新打开'))
          : BotSearchFooterLayout(
              content: CustomScrollView(
                controller: _scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: _buildResults(context),
              ),
              searchControls: CharacterSearchInputBar(
                controller: _input,
                placeholder: '搜索角色 ID 或名称',
                maxLength: 100,
                onClear: _input.text.isEmpty ? null : _clearSearch,
                onChanged: _updateQuery,
                onSubmitted: (keyword) =>
                    _updateQuery(keyword, immediate: true),
              ),
            ),
    );
  }

  /// 构建分页网格，首次失败与追加失败分别提供重试
  ///
  /// [context] 当前组件树上下文
  List<Widget> _buildResults(BuildContext context) {
    final items = [for (final item in _search.items) ?item.userTemple];
    final selectedIds = _selectedIds.toSet();
    final isFiltering = _input.text.trim().isNotEmpty;
    final recentContent = isFiltering
        ? null
        : _buildRecentTemples(context, selectedIds);
    final recent = recentContent == null
        ? null
        : SliverToBoxAdapter(child: recentContent);
    final title = SliverToBoxAdapter(
      child: _buildSectionTitle(context, '搜索结果'),
    );
    final loading = _search.loading || (_search.hasMore && items.isEmpty);
    if (items.isEmpty && (!loading || _search.error.isNotEmpty)) {
      final Widget status;
      if (_search.error.isNotEmpty) {
        status = AppLoadFailedState(
          message: '请检查网络后重试',
          onActionPressed: _search.retry,
        );
      } else {
        status = Text(
          isFiltering ? '未找到匹配圣殿' : '暂无圣殿',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        );
      }
      return [
        ?recent,
        title,
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.only(
              bottom: BotSearchFooterLayout.searchClearance,
            ),
            child: Center(child: status),
          ),
        ),
      ];
    }

    return [
      ?recent,
      title,
      if (items.isNotEmpty)
        UserTempleResponsiveGrid(
          items: items,
          ownerLabel: widget.lookup.templeOwnerLabel,
          itemBuilder: (context, item, width) =>
              _buildCandidate(item, width, selectedIds),
        ),
      if (loading) UserTempleSkeletonGrid(itemCount: items.isEmpty ? 12 : 3),
      if (_search.error.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: TextButton(
                onPressed: _search.retry,
                child: const Text('加载失败，点击重试'),
              ),
            ),
          ),
        ),
      const SliverToBoxAdapter(
        child: SizedBox(height: BotSearchFooterLayout.searchClearance),
      ),
    ];
  }
}
