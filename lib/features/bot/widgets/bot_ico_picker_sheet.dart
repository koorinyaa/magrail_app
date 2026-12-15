import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/widgets/character_avatar.dart';
import 'package:magrail_app/core/widgets/level_badge.dart';

import 'bot_ico_search_sheet.dart';
import 'bot_lookup_service.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_ui_tokens.dart';

part 'bot_ico_picker_items.dart';

/// 打开 ICO 自动注资目标配置抽屉，最多 5 个角色，按添加顺序展示不提供拖动排序
///
/// [context] 当前组件树上下文
/// [initialTargets] 当前已选自动注资目标列表
/// [lookup] 小圣杯查询服务
/// [onChanged] 同步注资目标到页面草稿，接收成功时返回真
Future<void> showBotIcoPickerSheet(
  BuildContext context, {
  required List<Map<String, Object?>> initialTargets,
  required BotLookupService lookup,
  required BotDraftChange<List<Map<String, Object?>>> onChanged,
}) {
  return showBotDraftSheet<void>(
    context,
    barrierDismissible: false,
    swipeDismissible: false,
    builder: (sheetContext) => _BotIcoPickerSheet(
      initialTargets: initialTargets,
      lookup: lookup,
      onChanged: onChanged,
    ),
  );
}

/// ICO 自动注资目标配置抽屉主体
class _BotIcoPickerSheet extends StatefulWidget {
  /// 创建 ICO 自动注资目标配置抽屉
  ///
  /// [initialTargets] 初始自动注资目标列表
  /// [lookup] 小圣杯查询服务
  /// [onChanged] 同步注资目标到页面草稿，接收成功时返回真
  const _BotIcoPickerSheet({
    required this.initialTargets,
    required this.lookup,
    required this.onChanged,
  });

  final List<Map<String, Object?>> initialTargets;
  final BotLookupService lookup;
  final BotDraftChange<List<Map<String, Object?>>> onChanged;

  /// 创建抽屉状态
  @override
  State<_BotIcoPickerSheet> createState() => _BotIcoPickerSheetState();
}

/// ICO 自动注资目标配置抽屉状态
class _BotIcoPickerSheetState extends State<_BotIcoPickerSheet> {
  late List<Map<String, Object?>> _targets;
  Object? _capturedSessionIdentity;

  bool get _isSessionObsolete =>
      !widget.lookup.isSessionIdentityCurrent(_capturedSessionIdentity);

  /// 初始化已选目标并核对其状态
  @override
  void initState() {
    super.initState();
    _capturedSessionIdentity = widget.lookup.currentSessionIdentity;
    _targets = [for (final item in widget.initialTargets) Map.of(item)];
    widget.lookup.addListener(_handleLookupUpdated);
    unawaited(_refreshSelectedStates(force: false));
  }

  /// 释放控制器与监听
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

  /// 核对已选 ICO 目标的最新状态，忽略预期内的会话失效
  ///
  /// [force] 是否忽略已有缓存重新核对
  Future<void> _refreshSelectedStates({required bool force}) async {
    if (_targets.isEmpty || _isSessionObsolete) {
      return;
    }
    try {
      await widget.lookup.fetchIcoTargetStates(_targets, forceRefresh: force);
    } on BotSessionInvalidatedException {
      return;
    } on StateError {
      return;
    } catch (_) {
      return;
    }
  }

  /// 打开搜索并同步勾选变化，保留现有角色的注资参数
  Future<void> _openSearch() async {
    if (_isSessionObsolete ||
        !BotDraftEditScope.canEdit(context) ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    FocusScope.of(context).unfocus();
    await showBotIcoSearchSheet(
      context,
      initialTargets: _targets,
      lookup: widget.lookup,
      onChanged: _applyTargets,
    );
  }

  /// 页面草稿接收注资目标后更新已选卡片
  ///
  /// [targets] 拟写入页面草稿的目标列表
  bool _applyTargets(List<Map<String, Object?>> targets) {
    if (!mounted ||
        _isSessionObsolete ||
        !BotDraftEditScope.canEdit(context) ||
        !widget.onChanged(targets)) {
      return false;
    }
    setState(() => _targets = targets);
    return true;
  }

  /// 返回当前目标错误提示，页面保存前会再次校验
  String? get _validationError {
    if (_targets.length > botIcoTargetLimit) {
      return '最多保留 $botIcoTargetLimit 个角色，请移除多余的角色';
    }
    if (!_targets.every(botIsValidIcoTarget)) {
      return '请检查每个角色的目标 ICO 等级和注资上限';
    }
    return null;
  }

  /// 构建 ICO 自动注资目标配置抽屉
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final obsolete = _isSessionObsolete;
    final hasUnresolved =
        !obsolete &&
        _targets.any((t) {
          final icoId = t['icoId'] as int?;
          final status = icoId == null
              ? null
              : widget.lookup.cachedIcoTarget(icoId)?.status;
          return status == BotIcoTargetStatus.unavailable ||
              status == BotIcoTargetStatus.pendingReview;
        });
    final validationError = obsolete ? null : _validationError;

    return BotSheetScaffold(
      title: '配置自动注资',
      subtitle: '${_targets.length} / $botIcoTargetLimit',
      showDragHandle: false,
      onClose: () => Navigator.of(context).pop(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
          if (hasUnresolved) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    '部分 ICO 状态待核对',
                    style: TextStyle(
                      color: palette.warningForeground,
                      fontSize: 12,
                    ),
                  ),
                ),
                BotActionButton(
                  label: '重试',
                  variant: BotButtonVariant.ghost,
                  compact: true,
                  onPressed: () =>
                      unawaited(_refreshSelectedStates(force: true)),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  '已选角色',
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!obsolete) ...[
                const SizedBox(width: 8),
                BotActionButton(
                  label: '添加角色',
                  icon: LucideIcons.plus,
                  variant: BotButtonVariant.primary,
                  compact: true,
                  onPressed: _openSearch,
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          if (_targets.isEmpty)
            BotSurfaceCard(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                '尚未添加角色',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
            )
          else
            for (var index = 0; index < _targets.length; index += 1) ...[
              _SelectedIcoCard(
                key: ValueKey('ico-target-${_targets[index]['icoId']}'),
                target: _targets[index],
                lookup: widget.lookup,
                enabled: !obsolete,
                onChanged: (next) {
                  final targets = [..._targets]..[index] = next;
                  _applyTargets(targets);
                },
                onRemove: () {
                  _applyTargets([..._targets]..removeAt(index));
                },
              ),
              const SizedBox(height: 8),
            ],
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
