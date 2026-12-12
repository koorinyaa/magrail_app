import 'dart:async';

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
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

part 'bot_temple_list_items.dart';
part 'bot_temple_list_sections.dart';

/// 打开圣殿黑白名单管理抽屉，在全部和已选页签中逐项编辑，最多 1,000 项
///
/// [context] 当前组件树上下文
/// [isWhitelist] 是否为白名单，否则为黑名单
/// [initialIds] 当前已选圣殿角色 ID 列表
/// [lookup] 小圣杯圣殿查询服务
/// [onChanged] 同步名单到配置草稿，接收成功时返回真
Future<void> showBotTempleListSheet(
  BuildContext context, {
  required bool isWhitelist,
  required List<String> initialIds,
  required BotLookupService lookup,
  required BotDraftChange<List<String>> onChanged,
}) {
  return showBotDraftSheet<void>(
    context,
    barrierDismissible: false,
    swipeDismissible: false,
    builder: (sheetContext) => _BotTempleListSheet(
      isWhitelist: isWhitelist,
      initialIds: initialIds,
      lookup: lookup,
      onChanged: onChanged,
    ),
  );
}

/// 移动端圣殿黑白名单管理抽屉
class _BotTempleListSheet extends StatefulWidget {
  /// 创建圣殿名单管理抽屉
  ///
  /// [isWhitelist] 是否为白名单
  /// [initialIds] 初始已选 ID 列表
  /// [lookup] 小圣杯圣殿查询服务
  /// [onChanged] 同步名单到配置草稿，接收成功时返回真
  const _BotTempleListSheet({
    required this.isWhitelist,
    required this.initialIds,
    required this.lookup,
    required this.onChanged,
  });

  final bool isWhitelist;
  final List<String> initialIds;
  final BotLookupService lookup;

  /// 名单变化后回填配置草稿的回调
  final BotDraftChange<List<String>> onChanged;

  /// 创建抽屉状态
  @override
  State<_BotTempleListSheet> createState() => _BotTempleListSheetState();
}

/// 圣殿黑白名单管理抽屉状态
class _BotTempleListSheetState extends State<_BotTempleListSheet> {
  static const _searchControlGap = 10.0;
  // 网格末行留出空间，避免被底部页签和搜索框遮住
  static const _searchClearance =
      GlassDefaults.heightControl +
      _searchControlGap +
      BotSearchFooterLayout.searchClearance;

  final TextEditingController _allSearchController = TextEditingController();
  final TextEditingController _selectedSearchController =
      TextEditingController();
  final _allScrollController = ScrollController();
  final _selectedScrollController = ScrollController();

  late List<String> _values;
  Object? _capturedSessionIdentity;
  late final BotTempleSearchController _search;
  var _showSelectedOnly = false;
  var _retryingSelected = false;

  bool get _isSessionObsolete =>
      !widget.lookup.isSessionIdentityCurrent(_capturedSessionIdentity);

  /// 初始化名单选择并读取首页圣殿
  @override
  void initState() {
    super.initState();
    _capturedSessionIdentity = widget.lookup.currentSessionIdentity;
    _values = botDedupeTempleRoleIds(widget.initialIds);
    _search = BotTempleSearchController(
      lookup: widget.lookup,
      sessionIdentity: _capturedSessionIdentity,
    );
    widget.lookup.addListener(_handleLookupUpdated);
    _allScrollController.addListener(_maybeLoadNextAllPage);
    _search.addListener(_handleSearchUpdated);
    _search.updateQuery('', immediate: true);
    unawaited(_ensureSelectedCached());
  }

  /// 释放控制器与监听
  @override
  void dispose() {
    _search.dispose();
    _allSearchController.dispose();
    _selectedSearchController.dispose();
    _allScrollController.dispose();
    _selectedScrollController.dispose();
    widget.lookup.removeListener(_handleLookupUpdated);
    super.dispose();
  }

  /// 响应缓存回显或会话状态变化
  void _handleLookupUpdated() {
    if (mounted) {
      setState(() {});
    }
  }

  /// 更新候选网格，在加载短页后补足可滚动区域
  void _handleSearchUpdated() {
    setState(() {});
    if (_search.hasMore && !_search.loading && _search.error.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _maybeLoadNextAllPage(),
      );
    }
  }

  /// 批量回显当前已选圣殿的展示信息，忽略预期内的会话失效
  ///
  /// [force] 是否忽略已有缓存重新查询
  Future<void> _ensureSelectedCached({bool force = false}) async {
    if (_isSessionObsolete || _retryingSelected) {
      return;
    }
    final ids = _values
        .map(int.tryParse)
        .whereType<int>()
        .where((id) => !force || widget.lookup.isTempleFailed(id))
        .toList();
    if (ids.isEmpty) {
      return;
    }
    if (force) {
      setState(() => _retryingSelected = true);
    }
    try {
      await widget.lookup.fetchTemplesByIds(ids, forceRefresh: force);
    } finally {
      if (force && mounted) {
        setState(() => _retryingSelected = false);
      }
    }
  }

  /// 本人圣殿列表为空或接近末尾时，尝试加载下一页
  void _maybeLoadNextAllPage() {
    if (!mounted ||
        _showSelectedOnly ||
        _isSessionObsolete ||
        !_allScrollController.hasClients) {
      return;
    }
    final position = _allScrollController.position;
    if (position.hasContentDimensions &&
        (_search.items.isEmpty ||
            position.extentAfter <= botListPreloadExtent)) {
      _search.loadNextPage();
    }
  }

  /// 应用当前页签的关键词并回到顶部
  ///
  /// [query] 当前输入框文本
  /// [immediate] 是否跳过候选搜索防抖
  void _updateQuery(String query, {bool immediate = false}) {
    if (_isSessionObsolete) {
      return;
    }
    final scroll = _showSelectedOnly
        ? _selectedScrollController
        : _allScrollController;
    if (_showSelectedOnly) {
      setState(() {});
    } else {
      _search.updateQuery(query, immediate: immediate);
    }
    if (scroll.hasClients) {
      scroll.jumpTo(scroll.position.minScrollExtent);
    }
  }

  /// 切换页签，保留各自的搜索内容和滚动位置
  ///
  /// [index] 全部为 0，已选为 1
  void _selectTab(int index) {
    final showSelected = index == 1;
    if (_showSelectedOnly == showSelected) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _showSelectedOnly = showSelected);
    if (showSelected) {
      unawaited(_ensureSelectedCached());
    } else {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _maybeLoadNextAllPage(),
      );
    }
  }

  /// 切换单个圣殿的勾选状态并更新配置草稿，保留跨搜索选择
  ///
  /// [id] 圣殿角色 ID 字符串
  void _toggleOne(String id) {
    if (_isSessionObsolete || !BotDraftEditScope.canEdit(context)) {
      return;
    }
    final key = botNormalizeTempleRoleKey(id);
    if (key.isEmpty) {
      return;
    }
    final existingIndex = _values.indexOf(key);
    final next = [..._values];
    if (existingIndex >= 0) {
      next.removeAt(existingIndex);
    } else if (_values.length < botTempleListLimit) {
      next.add(key);
    } else {
      return;
    }
    if (widget.onChanged(next)) {
      setState(() => _values = next);
    }
  }

  /// 构建移动端圣殿黑白名单管理抽屉
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final obsolete = _isSessionObsolete;
    final title = widget.isWhitelist ? '管理圣殿白名单' : '管理圣殿黑名单';

    return BotSheetScaffold(
      title: title,
      subtitle:
          '已选 ${botFormatExactInt(_values.length)} / '
          '${botFormatExactInt(botTempleListLimit)}',
      showDragHandle: false,
      onClose: () => Navigator.of(context).pop(),
      body: obsolete
          ? const Center(child: Text('当前账户会话已变化，请关闭后重新打开'))
          : _buildListBody(context),
    );
  }

  /// 构建可分页网格和悬浮在底部的页签及搜索框
  ///
  /// [context] 当前组件树上下文
  Widget _buildListBody(BuildContext context) {
    final input = _showSelectedOnly
        ? _selectedSearchController
        : _allSearchController;
    final selectedIds = _values.toSet();
    final items = [for (final entry in _search.items) ?entry.userTemple];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;

    return BotSearchFooterLayout(
      content: CustomScrollView(
        key: PageStorageKey<bool>(_showSelectedOnly),
        controller: _showSelectedOnly
            ? _selectedScrollController
            : _allScrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          if (_showSelectedOnly)
            ..._buildSelectedSlivers(
              context,
              botFilterSelectedTempleIds(_values, input.text, widget.lookup),
            )
          else
            ..._buildAllSlivers(items, selectedIds),
          const SliverToBoxAdapter(child: SizedBox(height: _searchClearance)),
        ],
      ),
      searchControls: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassSegmentedControl(
            segments: [
              const GlassSegment(label: '全部'),
              GlassSegment(label: '已选 ${botFormatExactInt(_values.length)}'),
            ],
            selectedIndex: _showSelectedOnly ? 1 : 0,
            onSegmentSelected: _selectTab,
            backgroundColor: isDark
                ? colors.surfaceContainerHigh.withValues(alpha: 0.82)
                : colors.surfaceContainerHighest.withValues(alpha: 0.76),
            useOwnLayer: true,
            quality: GlassQuality.minimal,
          ),
          const SizedBox(height: _searchControlGap),
          CharacterSearchInputBar(
            key: ValueKey(_showSelectedOnly),
            controller: input,
            placeholder: _showSelectedOnly ? '搜索已选圣殿' : '搜索角色 ID 或名称',
            maxLength: _showSelectedOnly ? 40 : 100,
            onClear: input.text.isEmpty
                ? null
                : () {
                    input.clear();
                    _updateQuery('', immediate: true);
                  },
            onChanged: _updateQuery,
            onSubmitted: (query) => _updateQuery(query, immediate: true),
          ),
        ],
      ),
    );
  }
}
