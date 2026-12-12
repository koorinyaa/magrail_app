import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/features/bot/model/bot_models.dart';

import 'bot_lookup_service.dart';
import 'bot_selected_temple_grid.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_temple_search_sheet.dart';
import 'bot_temple_selection_card.dart';
import 'bot_temple_selection_helpers.dart';
import 'bot_ui_tokens.dart';

part 'bot_temple_priority_sections.dart';

/// 打开抽屉，选择消耗或充能圣殿并调整使用顺序
///
/// [context] 当前组件树上下文
/// [templeLabel] 圣殿用途，如消耗圣殿或充能圣殿
/// [initialIds] 当前已选圣殿角色 ID 列表
/// [lookup] 小圣杯圣殿查询服务
/// [loadRecentTemples] 读取 Bot 最近使用圣殿的回调
/// [onChanged] 同步圣殿选择与优先级到配置草稿，接收成功时返回真
/// [maxCount] 允许选择的最大圣殿数量
Future<void> showBotTemplePrioritySheet(
  BuildContext context, {
  required String templeLabel,
  required List<String> initialIds,
  required BotLookupService lookup,
  required Future<List<BotTempleOption>> Function() loadRecentTemples,
  required BotDraftChange<List<String>> onChanged,
  int maxCount = botManualSelectionLimit,
}) {
  return showBotDraftSheet<void>(
    context,
    barrierDismissible: false,
    swipeDismissible: false,
    builder: (sheetContext) => _BotTemplePrioritySheet(
      templeLabel: templeLabel,
      initialIds: initialIds,
      lookup: lookup,
      loadRecentTemples: loadRecentTemples,
      onChanged: onChanged,
      maxCount: maxCount,
    ),
  );
}

/// 指定圣殿优先级配置抽屉主体
class _BotTemplePrioritySheet extends StatefulWidget {
  /// 创建指定圣殿优先级配置抽屉
  ///
  /// [templeLabel] 圣殿用途
  /// [initialIds] 初始圣殿 ID 列表
  /// [lookup] 小圣杯查询服务
  /// [loadRecentTemples] 加载最近使用圣殿回调
  /// [onChanged] 同步圣殿选择与优先级到配置草稿，接收成功时返回真
  /// [maxCount] 最大可选数量
  const _BotTemplePrioritySheet({
    required this.templeLabel,
    required this.initialIds,
    required this.lookup,
    required this.loadRecentTemples,
    required this.onChanged,
    required this.maxCount,
  });

  /// 圣殿用途
  final String templeLabel;
  final List<String> initialIds;
  final BotLookupService lookup;
  final Future<List<BotTempleOption>> Function() loadRecentTemples;

  /// 选中项或优先级变化后回填配置草稿的回调
  final BotDraftChange<List<String>> onChanged;

  final int maxCount;

  /// 创建抽屉状态
  @override
  State<_BotTemplePrioritySheet> createState() =>
      _BotTemplePrioritySheetState();
}

/// 指定圣殿优先级配置抽屉状态
class _BotTemplePrioritySheetState extends State<_BotTemplePrioritySheet> {
  late List<String> _selectedIds;
  Object? _capturedSessionIdentity;
  var _retryingSelectedDetails = false;

  bool get _isSessionObsolete =>
      !widget.lookup.isSessionIdentityCurrent(_capturedSessionIdentity);

  /// 捕获当前账户会话并加载已选圣殿资料
  @override
  void initState() {
    super.initState();
    _capturedSessionIdentity = widget.lookup.currentSessionIdentity;
    _selectedIds = botDedupeTempleRoleIds(widget.initialIds);
    widget.lookup.addListener(_handleLookupUpdated);
    unawaited(_loadSelectedDetails());
  }

  /// 释放圣殿查询监听
  @override
  void dispose() {
    widget.lookup.removeListener(_handleLookupUpdated);
    super.dispose();
  }

  /// 响应缓存回显或会话状态变化
  void _handleLookupUpdated() {
    if (mounted) {
      setState(() {});
    }
  }

  /// 拉取已选圣殿的最新资料，忽略预期内的会话失效
  ///
  /// [force] 是否忽略已有缓存重新查询
  Future<void> _loadSelectedDetails({bool force = false}) async {
    if (_isSessionObsolete) {
      return;
    }
    final ids = _selectedIds.map(int.tryParse).whereType<int>().toList();
    if (ids.isEmpty) {
      return;
    }
    if (force) {
      if (_retryingSelectedDetails) {
        return;
      }
      setState(() => _retryingSelectedDetails = true);
    }
    try {
      await widget.lookup.fetchTemplesByIds(ids, forceRefresh: force);
    } on BotSessionInvalidatedException {
      return;
    } on StateError {
      return;
    } catch (_) {
      return;
    } finally {
      if (force && mounted) {
        setState(() => _retryingSelectedDetails = false);
      }
    }
  }

  /// 打开独立搜索抽屉并将每次选择同步到配置草稿
  Future<void> _openSearch() async {
    if (_isSessionObsolete || !BotDraftEditScope.canEdit(context)) {
      return;
    }
    await showBotTempleSearchSheet(
      context,
      initialIds: _selectedIds,
      lookup: widget.lookup,
      loadRecentTemples: widget.loadRecentTemples,
      maxCount: widget.maxCount,
      onChanged: _applySelection,
    );
  }

  /// 移除已选圣殿并更新配置草稿
  ///
  /// [id] 圣殿所属角色 ID 字符串
  void _removeTemple(String id) {
    if (!_selectedIds.contains(id)) {
      return;
    }
    _applySelection([..._selectedIds]..remove(id));
  }

  /// 页面草稿接收新顺序后更新已选网格
  ///
  /// [ids] 拟写入页面草稿的有序角色 ID 列表
  bool _applySelection(List<String> ids) {
    if (!mounted ||
        _isSessionObsolete ||
        !BotDraftEditScope.canEdit(context) ||
        !widget.onChanged(ids)) {
      return false;
    }
    setState(() => _selectedIds = ids);
    return true;
  }

  /// 构建指定圣殿优先级配置抽屉
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final obsolete = _isSessionObsolete;
    final hasFailedSelected =
        !obsolete && botHasFailedTempleLookup(_selectedIds, widget.lookup);
    final palette = BotPalette(Theme.of(context).colorScheme);

    return BotSheetScaffold(
      title: '配置${widget.templeLabel}',
      subtitle: obsolete ? null : '${_selectedIds.length} / ${widget.maxCount}',
      showDragHandle: false,
      onClose: () => Navigator.of(context).pop(),
      body: CustomScrollView(
        primary: false,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            sliver: obsolete
                ? SliverToBoxAdapter(
                    child: Text(
                      '当前账户会话已变化，请关闭后重新打开',
                      style: TextStyle(
                        color: palette.warningForeground,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : _buildPrioritySelectedSliver(
                    context,
                    templeLabel: widget.templeLabel,
                    draft: _selectedIds,
                    lookup: widget.lookup,
                    hasFailedSelected: hasFailedSelected,
                    retryingDetails: _retryingSelectedDetails,
                    onOpenSearch: _openSearch,
                    onRetryDetails: () =>
                        unawaited(_loadSelectedDetails(force: true)),
                    onReorder: (oldIndex, newIndex) {
                      if (oldIndex == newIndex) {
                        return;
                      }
                      final ids = [..._selectedIds];
                      final item = ids.removeAt(oldIndex);
                      ids.insert(newIndex, item);
                      _applySelection(ids);
                    },
                    onRemove: _removeTemple,
                  ),
          ),
        ],
      ),
    );
  }
}
