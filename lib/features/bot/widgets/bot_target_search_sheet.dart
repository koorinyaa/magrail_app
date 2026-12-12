import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/core/widgets/pagination_footer_sliver.dart';
import 'package:magrail_app/core/widgets/snapping_horizontal_list_view.dart';
import 'package:magrail_app/features/bot/controller/bot_config_controller.dart';
import 'package:magrail_app/features/bot/model/bot_task_config.dart';
import 'package:magrail_app/features/chara/search/widgets/character_search_input_bar.dart';
import 'package:magrail_app/features/chara/widgets/character_asset_chips.dart';
import 'package:magrail_app/features/chara/widgets/character_asset_row_components.dart';
import 'package:magrail_app/features/chara/widgets/character_asset_row_skeleton.dart';
import 'package:magrail_app/features/chara/widgets/character_asset_skeleton_sliver_list.dart';
import 'package:magrail_app/features/user/widgets/user_asset_sliver_lists.dart';

import 'bot_lookup_service.dart';
import 'bot_search_footer.dart';
import 'bot_selection_mark.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_ui_tokens.dart';

part 'bot_target_search_sections.dart';

/// 打开角色搜索抽屉，逐项同步已选角色与其搜索资料
///
/// [context] 目标配置抽屉上下文
/// [initialIds] 配置草稿中已选的角色 ID
/// [lookup] 当前账户的小圣杯查询服务
/// [isFisheye] 是否默认显示幻想乡列表并回显幻想乡股数，其余任务显示本人持股和圣殿
/// [limit] 当前任务允许选择的最大角色数量
/// [recentTargetConfig] 提供当前道具的历史查询和账户权限
/// [onChanged] 提交当前会话的目标选择，接收成功时返回真
Future<void> showBotTargetSearchSheet(
  BuildContext context, {
  required List<String> initialIds,
  required BotLookupService lookup,
  required bool isFisheye,
  required int limit,
  required BotConfigController? recentTargetConfig,
  required BotDraftChange<Map<String, BotCharacterLookup?>> onChanged,
}) {
  return showBotDraftSheet<void>(
    context,
    barrierDismissible: false,
    swipeDismissible: false,
    builder: (_) => _BotTargetSearchSheet(
      initialIds: initialIds,
      lookup: lookup,
      isFisheye: isFisheye,
      limit: limit,
      recentTargetConfig: recentTargetConfig,
      onChanged: onChanged,
    ),
  );
}

/// 浏览默认列表或按关键词搜索目标角色
class _BotTargetSearchSheet extends StatefulWidget {
  /// 创建目标角色搜索抽屉
  ///
  /// [initialIds] 打开抽屉时已选的角色 ID
  /// [lookup] 当前账户的小圣杯查询服务
  /// [isFisheye] 是否默认显示幻想乡列表并回显幻想乡股数，其余任务显示本人持股和圣殿
  /// [limit] 选择数量上限
  /// [recentTargetConfig] 当前道具的历史查询和账户权限
  /// [onChanged] 提交当前会话的目标选择，接收成功时返回真
  const _BotTargetSearchSheet({
    required this.initialIds,
    required this.lookup,
    required this.isFisheye,
    required this.limit,
    required this.recentTargetConfig,
    required this.onChanged,
  });

  final List<String> initialIds;
  final BotLookupService lookup;
  final bool isFisheye;
  final int limit;

  /// 当前道具的历史查询和账户权限，未提供时省去历史分区
  final BotConfigController? recentTargetConfig;

  final BotDraftChange<Map<String, BotCharacterLookup?>> onChanged;

  /// 创建搜索与选择状态
  @override
  State<_BotTargetSearchSheet> createState() => _BotTargetSearchSheetState();
}

/// 管理默认列表分页、关键词搜索和选择状态
class _BotTargetSearchSheetState extends State<_BotTargetSearchSheet> {
  // 搜索接口一次返回匹配项，每批展示 24 行以沿用目标候选的展开节奏
  static const _batchSize = 24;
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  late final Object? _sessionIdentity;
  late final String? _openedRole;
  late Map<String, BotCharacterLookup?> _selected;
  Timer? _debounce;
  var _query = '';
  var _candidates = const <BotCharacterLookup>[];
  var _visibleCount = _batchSize;
  var _nextPage = 1;
  var _hasMore = true;
  var _requestId = 0;
  var _loading = false;
  var _failed = false;
  var _waitingForLayout = false;
  var _obsolete = false;

  // 历史在当前抽屉内复用，查询词变化只切换可见分区
  var _recentNames = const <int, String>{};
  var _recentDetails = const <int, BotCharacterLookup>{};
  var _recentLoading = false;
  var _recentFailed = false;

  bool get _isSessionCurrent {
    final config = widget.recentTargetConfig;
    return !_obsolete &&
        widget.lookup.isSessionIdentityCurrent(_sessionIdentity) &&
        (config == null ||
            (_openedRole != null &&
                config.role == _openedRole &&
                !config.banned));
  }

  int get _displayCount => _query.isEmpty
      ? _candidates.length
      : math.min(_visibleCount, _candidates.length);

  /// 复制已选身份并加载默认列表与当前道具的历史
  @override
  void initState() {
    super.initState();
    _sessionIdentity = widget.lookup.currentSessionIdentity;
    _openedRole = widget.recentTargetConfig?.role;
    _selected = {for (final id in widget.initialIds) id: null};
    widget.lookup.addListener(_onLookupChanged);
    widget.recentTargetConfig?.addListener(_onLookupChanged);
    _scrollController.addListener(_revealMore);
    unawaited(_loadDefaultPage());
    unawaited(_loadRecentTargets());
  }

  /// 释放控制器、搜索防抖和账户监听
  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    widget.lookup.removeListener(_onLookupChanged);
    widget.recentTargetConfig?.removeListener(_onLookupChanged);
    super.dispose();
  }

  /// 会话或权限范围变化时废弃此前的目标历史
  void _onLookupChanged() {
    if (mounted && !_obsolete && !_isSessionCurrent) {
      _debounce?.cancel();
      setState(() {
        _obsolete = true;
        _recentNames = const {};
        _recentDetails = const {};
        _recentLoading = false;
        _recentFailed = false;
      });
    }
  }

  /// 查询当前道具的历史顺序，再按 ID 批量核对角色与资产
  Future<void> _loadRecentTargets() async {
    final config = widget.recentTargetConfig;
    if (config == null || !_isSessionCurrent || _recentLoading) {
      return;
    }
    setState(() {
      _recentLoading = true;
      _recentFailed = false;
      _recentNames = const {};
      _recentDetails = const {};
    });
    try {
      final names = await config.loadRecentTargets(
        widget.isFisheye ? BotTask.fisheye : BotTask.guidepost,
      );
      if (!mounted || !_isSessionCurrent) {
        return;
      }
      _recentNames = names;
      if (names.isEmpty) {
        return;
      }
      final details = await widget.lookup.fetchRecentTargetDetails(
        names.keys,
        forFisheye: widget.isFisheye,
      );
      if (!mounted || !_isSessionCurrent) {
        return;
      }
      _recentDetails = details;
      if (!widget.isFisheye) {
        await widget.lookup.fetchTargetCandidateTemples([
          for (final item in details.values)
            if (item.state == BotCharacterState.trade) item,
        ]);
      }
    } catch (_) {
      if (mounted && _isSessionCurrent) {
        _recentFailed = true;
      }
    } finally {
      if (mounted && _isSessionCurrent) {
        setState(() => _recentLoading = false);
      }
    }
  }

  /// 输入变化时立即让旧请求失效，清空关键词时重新加载默认列表
  ///
  /// [keyword] 当前输入的搜索内容
  /// [immediate] 是否跳过输入防抖
  void _updateQuery(String keyword, {bool immediate = false}) {
    if (!_isSessionCurrent) {
      return;
    }
    _debounce?.cancel();
    final requestId = ++_requestId;
    final query = keyword.trim();
    setState(() {
      _query = query;
      _loading = query.isNotEmpty;
      _failed = false;
      _candidates = const [];
      _visibleCount = widget.isFisheye ? _batchSize : 0;
      _nextPage = 1;
      _hasMore = true;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    if (query.isEmpty) {
      unawaited(_loadDefaultPage());
      return;
    }
    if (immediate) {
      unawaited(_search(query, requestId));
    } else {
      _debounce = Timer(const Duration(milliseconds: 350), () {
        unawaited(_search(query, requestId));
      });
    }
  }

  /// 请求默认列表的下一页，失败时保留已加载角色及重试页码
  Future<void> _loadDefaultPage() async {
    if (!_isSessionCurrent || _query.isNotEmpty || _loading || !_hasMore) {
      return;
    }
    final requestId = _requestId;
    final page = _nextPage;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final result = await widget.lookup.fetchTargetCharacterPage(
        page: page,
        forFisheye: widget.isFisheye,
        includeHoldings: !widget.isFisheye,
      );
      if (!_canApply(requestId)) {
        return;
      }
      if (!widget.isFisheye) {
        await widget.lookup.fetchTargetCandidateTemples(result.items);
      }
      if (!_canApply(requestId)) {
        return;
      }
      final seen = {for (final item in _candidates) item.characterId};
      setState(() {
        _candidates = [
          ..._candidates,
          for (final item in result.items)
            if (seen.add(item.characterId)) item,
        ];
        _nextPage = page + 1;
        _hasMore = result.hasMore;
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealMore());
    } catch (_) {
      if (_canApply(requestId)) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  /// 查询当前关键词的候选，忽略旧查询或上一个账户的结果
  ///
  /// [query] 当前查询的非空关键词
  /// [requestId] 输入变化时分配的查询编号
  Future<void> _search(String query, int requestId) async {
    if (!_isSessionCurrent) {
      return;
    }
    try {
      final candidates = await widget.lookup.searchListedCharacters(
        query,
        forFisheye: widget.isFisheye,
        includeHoldings: !widget.isFisheye,
      );
      if (!_canApply(requestId)) {
        return;
      }
      setState(() {
        _candidates = candidates;
        _loading = false;
      });
      if (!widget.isFisheye && _candidates.isNotEmpty) {
        unawaited(_appendResultsWithTemples());
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) => _revealMore());
      }
    } catch (_) {
      if (_canApply(requestId)) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  /// 判断查询结果是否仍属于当前关键词和账户会话
  ///
  /// [requestId] 跟随关键词变化递增的请求编号
  bool _canApply(int requestId) =>
      mounted && requestId == _requestId && _isSessionCurrent;

  /// 只补齐即将展示的一批候选的圣殿，失败时保留前面已展示的批次
  Future<void> _appendResultsWithTemples() async {
    if (!_isSessionCurrent ||
        _query.isEmpty ||
        _loading ||
        _visibleCount >= _candidates.length) {
      return;
    }
    final requestId = _requestId;
    final start = _visibleCount;
    final end = math.min(start + _batchSize, _candidates.length);
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      await widget.lookup.fetchTargetCandidateTemples(
        _candidates.sublist(start, end),
      );
      if (!_canApply(requestId)) {
        return;
      }
      setState(() {
        _visibleCount = end;
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealMore());
    } catch (_) {
      if (_canApply(requestId)) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  /// 接近末尾时请求默认列表下一页或展开已有的关键词结果
  void _revealMore() {
    if (!mounted ||
        !_isSessionCurrent ||
        _waitingForLayout ||
        _loading ||
        _failed ||
        !_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (!position.hasContentDimensions ||
        (_candidates.isNotEmpty &&
            position.extentAfter > botListPreloadExtent)) {
      return;
    }
    if (_query.isEmpty) {
      unawaited(_loadDefaultPage());
    } else if (!widget.isFisheye) {
      unawaited(_appendResultsWithTemples());
    } else if (_visibleCount < _candidates.length) {
      _waitingForLayout = true;
      setState(() => _visibleCount += _batchSize);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _waitingForLayout = false;
        _revealMore();
      });
    }
  }

  /// 重试默认列表、道标资产批次或关键词查询的失败请求
  void _retry() {
    if (_query.isEmpty) {
      unawaited(_loadDefaultPage());
    } else if (!widget.isFisheye && _candidates.isNotEmpty) {
      unawaited(_appendResultsWithTemples());
    } else {
      _updateQuery(_query, immediate: true);
    }
  }

  /// 切换候选项，满额时仍允许取消已选角色
  ///
  /// [item] 默认列表、关键词搜索或最近使用中的候选角色
  void _toggle(BotCharacterLookup item) {
    if (!_isSessionCurrent || !BotDraftEditScope.canEdit(context)) {
      return;
    }
    final id = '${item.characterId}';
    final next = Map.of(_selected);
    if (_selected.containsKey(id)) {
      next.remove(id);
    } else if (item.state == BotCharacterState.trade &&
        _selected.length < widget.limit) {
      next[id] = item;
    } else {
      return;
    }
    if (widget.onChanged(next)) {
      setState(() => _selected = next);
    }
  }

  /// 构建独立的搜索结果和底部浮动搜索框
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final current = _isSessionCurrent;
    return BotSheetScaffold(
      title: '搜索角色',
      subtitle: current ? '${_selected.length} / ${widget.limit}' : null,
      showDragHandle: false,
      onClose: () => Navigator.of(context).pop(),
      body: current
          ? BotSearchFooterLayout(
              content: CustomScrollView(
                controller: _scrollController,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.only(
                      bottom: BotSearchFooterLayout.searchClearance,
                    ),
                    sliver: _query.isEmpty && widget.recentTargetConfig != null
                        ? SliverMainAxisGroup(
                            slivers: [
                              if (_recentLoading ||
                                  _recentFailed ||
                                  _recentNames.isNotEmpty)
                                SliverToBoxAdapter(
                                  child: _buildRecentTargets(context),
                                ),
                              _buildDefaultTargetTitle(context),
                              _buildResults(context),
                            ],
                          )
                        : _buildResults(context),
                  ),
                ],
              ),
              searchControls: CharacterSearchInputBar(
                controller: _searchController,
                placeholder: '搜索角色 ID 或名称',
                maxLength: 100,
                onChanged: _updateQuery,
                onSubmitted: (value) => _updateQuery(value, immediate: true),
                onClear: _searchController.text.isEmpty
                    ? null
                    : () {
                        _searchController.clear();
                        _updateQuery('');
                      },
              ),
            )
          : const Center(child: Text('当前账户会话或权限已变化，请关闭后重新打开')),
    );
  }
}
