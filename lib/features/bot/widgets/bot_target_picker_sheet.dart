import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/widgets/character_avatar.dart';
import 'package:magrail_app/core/widgets/level_badge.dart';
import 'package:magrail_app/features/bot/controller/bot_config_controller.dart';
import 'package:magrail_app/features/bot/model/bot_models.dart';

import 'bot_lookup_service.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_target_search_sheet.dart';
import 'bot_ui_tokens.dart';

part 'bot_target_picker_items.dart';
part 'bot_target_picker_sections.dart';

/// 目标角色选择器的任务模式
enum BotTargetPickerKind {
  /// 虚空道标指定目标，最多 10 个，带活股/资产上限与停止条件
  guidepost,

  /// 鲤鱼之眼目标，最多 10 个，按幻想乡可用活股筛选
  fisheye,

  /// 自动建塔目标，最多 50 个，带目标固定资产上限与保留总持股
  buildTemple,
}

/// 打开目标角色选择与优先级配置抽屉
///
/// [context] 当前组件树上下文
/// [kind] 目标角色所属任务类型
/// [initialTargets] 初始目标列表，鲤鱼之眼为字符串列表，其余为字典列表
/// [lookup] 小圣杯查询服务
/// [onChanged] 同步目标与规则到页面草稿，接收成功时返回真
/// [recentTargetConfig] 提供当前道具的历史查询和账户权限，未提供时隐藏历史分区
/// [buildTempleRepair] 自动建塔模式是否开启自动补塔，用于达标展示
Future<void> showBotTargetPickerSheet(
  BuildContext context, {
  required BotTargetPickerKind kind,
  required List<Object> initialTargets,
  required BotLookupService lookup,
  required BotDraftChange<List<Object>> onChanged,
  BotConfigController? recentTargetConfig,
  bool buildTempleRepair = false,
}) {
  return showBotDraftSheet<void>(
    context,
    barrierDismissible: false,
    swipeDismissible: false,
    builder: (sheetContext) => _BotTargetPickerSheet(
      kind: kind,
      initialTargets: initialTargets,
      lookup: lookup,
      onChanged: onChanged,
      recentTargetConfig: recentTargetConfig,
      buildTempleRepair: buildTempleRepair,
    ),
  );
}

/// 目标角色选择与优先级配置抽屉
class _BotTargetPickerSheet extends StatefulWidget {
  /// 创建目标角色选择抽屉
  ///
  /// [kind] 任务类型
  /// [initialTargets] 初始目标列表
  /// [lookup] 小圣杯查询服务
  /// [onChanged] 同步目标与规则到页面草稿，接收成功时返回真
  /// [recentTargetConfig] 当前道具的历史查询和账户权限
  /// [buildTempleRepair] 自动建塔是否开启补塔
  const _BotTargetPickerSheet({
    required this.kind,
    required this.initialTargets,
    required this.lookup,
    required this.onChanged,
    required this.recentTargetConfig,
    required this.buildTempleRepair,
  });

  final BotTargetPickerKind kind;
  final List<Object> initialTargets;
  final BotLookupService lookup;
  final BotDraftChange<List<Object>> onChanged;

  /// 当前道具的历史查询和账户权限，自动建塔未提供
  final BotConfigController? recentTargetConfig;

  final bool buildTempleRepair;

  /// 创建抽屉状态
  @override
  State<_BotTargetPickerSheet> createState() => _BotTargetPickerSheetState();
}

/// 目标角色选择与优先级配置抽屉状态
class _BotTargetPickerSheetState extends State<_BotTargetPickerSheet> {
  final _scrollController = ScrollController();
  late List<Object> _targets;
  Object? _capturedSessionIdentity;

  bool get _isFisheye => widget.kind == BotTargetPickerKind.fisheye;
  bool get _isBuildTemple => widget.kind == BotTargetPickerKind.buildTemple;
  int get _limit =>
      _isBuildTemple ? botBuildTempleTargetLimit : botManualSelectionLimit;
  bool get _isSessionObsolete =>
      !widget.lookup.isSessionIdentityCurrent(_capturedSessionIdentity);

  List<String> get _selectedIds => [
    for (final item in _targets) _targetId(item),
  ];

  /// 初始化已选目标并读取角色资料
  @override
  void initState() {
    super.initState();
    _capturedSessionIdentity = widget.lookup.currentSessionIdentity;
    _targets = _copyTargets(widget.initialTargets);
    widget.lookup.addListener(_handleLookupUpdated);
    unawaited(_refreshSelected(force: false));
  }

  /// 释放控制器与监听
  @override
  void dispose() {
    _scrollController.dispose();
    widget.lookup.removeListener(_handleLookupUpdated);
    super.dispose();
  }

  /// 打开搜索并同步勾选变化，返回时批量补齐新增目标的资料
  Future<void> _openSearch() async {
    if (_isSessionObsolete ||
        !BotDraftEditScope.canEdit(context) ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    FocusScope.of(context).unfocus();
    final targetsAtOpen = {for (final item in _targets) _targetId(item): item};
    await showBotTargetSearchSheet(
      context,
      initialIds: targetsAtOpen.keys.toList(),
      lookup: widget.lookup,
      isFisheye: _isFisheye,
      limit: _limit,
      recentTargetConfig: widget.recentTargetConfig,
      onChanged: (selection) => _applySelection(selection, targetsAtOpen),
    );
    if (mounted &&
        !_isSessionObsolete &&
        !_isFisheye &&
        _selectedIds.any((id) => !targetsAtOpen.containsKey(id))) {
      unawaited(_refreshSelected(force: false));
    }
  }

  /// 合并搜索选择，保留已有目标顺序并返回草稿接收结果
  ///
  /// [selection] 最新选中的角色与候选资料
  /// [targetsAtOpen] 搜索抽屉打开时的已选目标
  bool _applySelection(
    Map<String, BotCharacterLookup?> selection,
    Map<String, Object> targetsAtOpen,
  ) {
    if (!mounted ||
        _isSessionObsolete ||
        !BotDraftEditScope.canEdit(context)) {
      return false;
    }

    final existingIds = _selectedIds.toSet();
    final added = [
      for (final entry in selection.entries)
        if (!existingIds.contains(entry.key)) entry,
    ];
    final next = [
      for (final item in _targets)
        if (selection.containsKey(_targetId(item))) item,
      for (final entry in added)
        targetsAtOpen[entry.key] ??
            _createTargetDraftEntry(widget.kind, entry.key),
    ];
    if (next.length == _targets.length && added.isEmpty) {
      return true;
    }
    if (!_applyTargets(next)) {
      return false;
    }
    // 幻想乡股数取自本次选择，本人角色候选可补齐尚未缓存的持股资料
    for (final entry in added) {
      final info = entry.value;
      if (info == null) {
        continue;
      }
      final cached = widget.lookup.cachedCharacter(info.characterId);
      if (_isFisheye ||
          cached == null ||
          (cached.userTotal == null && info.userTotal != null)) {
        widget.lookup.seedCharacterLookup(info, forFisheye: _isFisheye);
      }
    }
    return true;
  }

  /// 响应缓存回显或会话状态变化
  void _handleLookupUpdated() {
    if (mounted) {
      setState(() {});
    }
  }

  /// 拉取已选目标角色的状态、持股与圣殿信息，忽略预期内的会话失效
  ///
  /// [force] 是否强制忽略缓存刷新
  Future<void> _refreshSelected({required bool force}) async {
    if (_isSessionObsolete) {
      return;
    }
    final ids = _selectedIds.map(int.tryParse).whereType<int>().toList();
    if (ids.isEmpty) {
      return;
    }
    try {
      await widget.lookup.fetchCharacterStates(
        ids,
        includeHoldings: !_isFisheye,
        forFisheye: _isFisheye,
        forceRefresh: force,
      );
      if (!mounted || _isFisheye || _isSessionObsolete) {
        return;
      }
      final tradeIds = <int>[
        for (final id in ids)
          if (widget.lookup.cachedCharacter(id)?.state ==
              BotCharacterState.trade)
            id,
      ];
      if (tradeIds.isNotEmpty) {
        await widget.lookup.fetchTemplesByIds(tradeIds, forceRefresh: force);
      }
    } on BotSessionInvalidatedException {
      return;
    } on StateError {
      return;
    } catch (_) {
      return;
    }
  }

  /// 更新指定索引的目标规则
  ///
  /// [index] 目标在草稿中的索引
  /// [updated] 更新后的目标字典
  void _updateTarget(int index, Map<String, Object?> updated) {
    _applyTargets([..._targets]..[index] = updated);
  }

  /// 页面草稿接收目标顺序和规则后更新已选卡片
  ///
  /// [targets] 拟写入页面草稿的目标列表
  bool _applyTargets(List<Object> targets) {
    if (!mounted ||
        _isSessionObsolete ||
        !BotDraftEditScope.canEdit(context) ||
        !widget.onChanged(targets)) {
      return false;
    }
    setState(() => _targets = targets);
    return true;
  }

  /// 构建目标角色选择与优先级配置抽屉
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final obsolete = _isSessionObsolete;
    final hasReadError =
        !obsolete &&
        _hasTargetReadError(_selectedIds, widget.lookup, isFisheye: _isFisheye);

    final validationError = obsolete
        ? null
        : _validateTargetDraft(widget.kind, _targets);

    return BotSheetScaffold(
      title: '配置目标角色',
      subtitle: '${_targets.length} / $_limit',
      showDragHandle: false,
      onClose: () => Navigator.of(context).pop(),
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (obsolete) ...[
                        Text(
                          '当前账户会话已变化，请关闭后重新打开',
                          style: TextStyle(
                            color: palette.warningForeground,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (_isFisheye)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '按优先级选择有幻想乡活股且有满足条件圣殿的目标',
                                style: TextStyle(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: 12,
                                  height: 1.4,
                                ),
                              ),
                            ),
                            if (_targets.isNotEmpty && !obsolete)
                              IconButton(
                                onPressed: () => unawaited(
                                  _refreshSelected(force: true),
                                ),
                                icon: Icon(
                                  LucideIcons.refreshCw,
                                  size: 15,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      if (hasReadError) ...[
                        if (_isFisheye) const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '部分目标资料读取失败',
                                style: TextStyle(
                                  color: palette.dangerForeground,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            BotActionButton(
                              label: '重试',
                              variant: BotButtonVariant.ghost,
                              compact: true,
                              onPressed: () => unawaited(
                                _refreshSelected(force: true),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (_isFisheye || obsolete || hasReadError)
                        const SizedBox(height: 16),
                    ],
                  ),
                ),
                ..._buildTargetSelectedSlivers(
                  context,
                  kind: widget.kind,
                  draft: _targets,
                  lookup: widget.lookup,
                  buildTempleRepair: widget.buildTempleRepair,
                  obsolete: obsolete,
                  onOpenSearch: obsolete ? null : _openSearch,
                  onReorder: (oldIndex, newIndex) {
                    final targets = [..._targets];
                    final moved = targets.removeAt(oldIndex);
                    targets.insert(newIndex, moved);
                    _applyTargets(targets);
                  },
                  onRuleChanged: _updateTarget,
                  onRemove: (index) => _applyTargets(
                    [..._targets]..removeAt(index),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      footer: validationError == null
          ? null
          : Text(
              validationError,
              style: TextStyle(
                color: palette.dangerForeground,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }
}
