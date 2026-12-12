import 'dart:async';

import 'package:flutter/material.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/features/chara/search/widgets/character_search_input_bar.dart';
import 'package:magrail_app/features/ico/model/ico_character_entry.dart';
import 'package:magrail_app/features/ico/widgets/ico_character_assets.dart';

import 'bot_lookup_service.dart';
import 'bot_search_footer.dart';
import 'bot_selection_mark.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_ui_tokens.dart';

/// 打开进行中 ICO 搜索抽屉，每次勾选变化立即更新注资目标
///
/// [context] 当前注资配置抽屉上下文
/// [initialTargets] 进入搜索时的注资草稿
/// [lookup] 当前账户的小圣杯查询服务
/// [onChanged] 提交当前会话的目标选择，接收成功时返回真
Future<void> showBotIcoSearchSheet(
  BuildContext context, {
  required List<Map<String, Object?>> initialTargets,
  required BotLookupService lookup,
  required BotDraftChange<List<Map<String, Object?>>> onChanged,
}) {
  return showBotDraftSheet<void>(
    context,
    barrierDismissible: false,
    swipeDismissible: false,
    builder: (_) => _BotIcoSearchSheet(
      initialTargets: initialTargets,
      lookup: lookup,
      onChanged: onChanged,
    ),
  );
}

/// 在独立抽屉内搜索和选择进行中的 ICO
class _BotIcoSearchSheet extends StatefulWidget {
  /// 创建进行中 ICO 搜索抽屉
  ///
  /// [initialTargets] 打开时已选的注资目标
  /// [lookup] 当前账户的小圣杯查询服务
  /// [onChanged] 提交当前会话的目标选择，接收成功时返回真
  const _BotIcoSearchSheet({
    required this.initialTargets,
    required this.lookup,
    required this.onChanged,
  });

  final List<Map<String, Object?>> initialTargets;
  final BotLookupService lookup;
  final BotDraftChange<List<Map<String, Object?>>> onChanged;

  /// 创建 ICO 搜索与选择状态
  @override
  State<_BotIcoSearchSheet> createState() => _BotIcoSearchSheetState();
}

/// 管理 ICO 搜索、列表展开与选择状态
class _BotIcoSearchSheetState extends State<_BotIcoSearchSheet> {
  // 距列表末尾达到预加载距离时，从当前查询结果追加 40 条
  static const _pageSize = 40;

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  late final Object? _sessionIdentity;
  late List<Map<String, Object?>> _targets;
  var _candidates = const <IcoCharacterEntry>[];
  var _visibleCount = _pageSize;
  var _requestId = 0;
  var _loading = true;
  var _failed = false;
  var _waitingForLayout = false;
  Timer? _debounce;

  /// 当前选择是否仍属于打开抽屉时的会话
  bool get _isSessionCurrent =>
      widget.lookup.isSessionIdentityCurrent(_sessionIdentity);

  /// 复制已有选择并加载进行中的 ICO 目录
  @override
  void initState() {
    super.initState();
    _sessionIdentity = widget.lookup.currentSessionIdentity;
    _targets = [...widget.initialTargets];
    widget.lookup.addListener(_onLookupChanged);
    _scrollController.addListener(_revealMore);
    unawaited(_load());
  }

  /// 释放搜索计时器、控制器与会话监听
  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    widget.lookup.removeListener(_onLookupChanged);
    super.dispose();
  }

  /// 会话失效时停止显示原账户的候选
  void _onLookupChanged() {
    if (mounted && !_isSessionCurrent) {
      _debounce?.cancel();
      setState(() {});
    }
  }

  /// 输入变化后等待短暂停顿查询，期间隐藏旧关键词的结果
  ///
  /// [keyword] 当前输入的搜索关键词
  void _onSearchChanged(String keyword) {
    _debounce?.cancel();
    _requestId += 1;
    setState(() => _loading = true);
    _debounce = Timer(const Duration(milliseconds: 220), () {
      unawaited(_load());
    });
  }

  /// 从缓存目录查找匹配项，仅采用当前会话和当前关键词的结果
  ///
  /// [forceRefresh] 是否重新请求 ICO 目录
  Future<void> _load({bool forceRefresh = false}) async {
    _debounce?.cancel();
    if (!_isSessionCurrent) {
      return;
    }
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _failed = false;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    try {
      final candidates = await widget.lookup.searchOngoingIcos(
        _searchController.text,
        forceRefresh: forceRefresh,
      );
      if (!mounted || requestId != _requestId || !_isSessionCurrent) {
        return;
      }
      setState(() {
        _candidates = candidates;
        _visibleCount = _pageSize;
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealMore());
    } catch (_) {
      if (mounted && requestId == _requestId && _isSessionCurrent) {
        setState(() {
          _failed = true;
          _loading = false;
        });
      }
    }
  }

  /// 展开下一批本地候选，并等待列表布局更新后再检查滚动位置
  void _revealMore() {
    if (!mounted ||
        !_isSessionCurrent ||
        _loading ||
        _failed ||
        _waitingForLayout ||
        !_scrollController.hasClients ||
        _visibleCount >= _candidates.length) {
      return;
    }
    final position = _scrollController.position;
    if (position.hasContentDimensions &&
        position.extentAfter <= botListPreloadExtent) {
      _waitingForLayout = true;
      setState(() => _visibleCount += _pageSize);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _waitingForLayout = false;
        _revealMore();
      });
    }
  }

  /// 切换候选项，并在重新选中时沿用已有的注资参数
  ///
  /// [entry] 当前关键词匹配的 ICO 条目
  void _toggle(IcoCharacterEntry entry) {
    if (!_isSessionCurrent || !BotDraftEditScope.canEdit(context)) {
      return;
    }
    final selectedIndex = _targets.indexWhere((t) => t['icoId'] == entry.id);
    final next = [..._targets];
    if (selectedIndex >= 0) {
      next.removeAt(selectedIndex);
      if (widget.onChanged(next)) {
        setState(() => _targets = next);
      }
      return;
    }
    final endTime = botParseIcoEndTime(entry.end);
    if (_targets.length >= botIcoTargetLimit ||
        _targets.any((t) => t['characterId'] == entry.characterId) ||
        endTime == null ||
        !endTime.isAfter(DateTime.now())) {
      return;
    }
    final existing = widget.initialTargets
        .where((target) => target['icoId'] == entry.id)
        .firstOrNull;
    next.add(
      existing ??
          {
            'icoId': entry.id,
            'characterId': entry.characterId,
            'level': 1,
            'budgetCents': null,
          },
    );
    if (!widget.onChanged(next)) {
      return;
    }
    setState(() => _targets = next);
    if (existing == null) {
      widget.lookup.seedIcoLookup(entry);
    }
  }

  /// 构建搜索栏与复用 App ICO 列表行的候选列表
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final current = _isSessionCurrent;

    return BotSheetScaffold(
      title: '搜索进行中的 ICO',
      subtitle: current ? '${_targets.length} / $botIcoTargetLimit' : null,
      showDragHandle: false,
      onClose: () => Navigator.of(context).pop(),
      body: !current
          ? const Center(child: Text('当前账户会话已变化，请关闭后重新打开'))
          : BotSearchFooterLayout(
              content: _buildResults(context),
              searchControls: CharacterSearchInputBar(
                controller: _searchController,
                placeholder: '搜索角色 ID 或名称',
                maxLength: 100,
                onClear: _searchController.text.isEmpty
                    ? null
                    : () {
                        _searchController.clear();
                        unawaited(_load());
                      },
                onChanged: _onSearchChanged,
              ),
            ),
    );
  }

  /// 显示当前搜索结果及对应的加载、失败或空列表状态
  ///
  /// [context] 当前组件树上下文
  Widget _buildResults(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (_failed) {
      return Padding(
        padding: const EdgeInsets.only(
          bottom: BotSearchFooterLayout.searchClearance,
        ),
        child: Center(
          child: SingleChildScrollView(
            child: AppLoadFailedState(
              message: '请检查网络后重试',
              onActionPressed: () => unawaited(_load(forceRefresh: true)),
            ),
          ),
        ),
      );
    }
    if (_candidates.isEmpty) {
      return Center(
        child: Text(
          _searchController.text.trim().isEmpty ? '暂无进行中的 ICO' : '未找到匹配角色',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final selectedIcoIds = _targets.map((target) => target['icoId']).toSet();
    final selectedCharacterIds = _targets
        .map((target) => target['characterId'])
        .toSet();
    return CustomScrollView(
      controller: _scrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.only(
            bottom: BotSearchFooterLayout.searchClearance,
          ),
          sliver: IcoCharacterSliverList(
            items: _candidates.take(_visibleCount).toList(growable: false),
            onIcoTap: (entry, _) => _toggle(entry),
            selectionBuilder: (entry) {
              final selected = selectedIcoIds.contains(entry.id);
              return (
                mark: BotSelectionMark(selected: selected),
                selected: selected,
                enabled:
                    selected ||
                    (_targets.length < botIcoTargetLimit &&
                        !selectedCharacterIds.contains(entry.characterId)),
              );
            },
          ),
        ),
      ],
    );
  }
}
