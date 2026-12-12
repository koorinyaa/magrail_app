part of 'bot_target_picker_sheet.dart';

/// 读取任务草稿中的角色 ID，兼容仅保存 ID 的鲤鱼之眼目标
///
/// [item] 目标角色草稿
String _targetId(Object item) =>
    item is String ? item : (item as Map)['characterId'] as String;

/// 复制目标列表与其中的规则字典
///
/// [source] 原始目标列表
List<Object> _copyTargets(List<Object> source) {
  return [
    for (final item in source)
      item is Map ? Map<String, Object?>.from(item) : item,
  ];
}

/// 按任务类型创建新增目标草稿项
///
/// [kind] 目标角色所属任务类型
/// [characterId] 角色 ID 字符串
Object _createTargetDraftEntry(BotTargetPickerKind kind, String characterId) {
  switch (kind) {
    case BotTargetPickerKind.fisheye:
      return characterId;
    case BotTargetPickerKind.buildTemple:
      return <String, Object?>{
        'characterId': characterId,
        'capacity': 500,
        'reserve': 0,
      };
    case BotTargetPickerKind.guidepost:
      return <String, Object?>{
        'characterId': characterId,
        'stockLimit': null,
        'capacityLimit': null,
        'stopMode': 'or',
      };
  }
}

/// 校验目标草稿列表，返回错误文案或空值
///
/// [kind] 目标角色所属任务类型
/// [draft] 当前目标草稿列表
String? _validateTargetDraft(BotTargetPickerKind kind, List<Object> draft) {
  if (kind == BotTargetPickerKind.buildTemple) {
    final valid = draft.every(
      (item) =>
          item is Map<String, Object?> && botIsValidBuildTempleTarget(item),
    );
    return valid ? null : '请检查每个角色的目标固定资产上限和保留持股';
  }
  if (kind == BotTargetPickerKind.guidepost) {
    for (final item in draft) {
      if (item is! Map<String, Object?>) {
        return '请检查每个目标角色的停止条件';
      }
      final stock = item['stockLimit'];
      final cap = item['capacityLimit'];
      if ((stock != null &&
              (stock is! int || stock < 0 || stock > botMaxSafeInt)) ||
          (cap != null && (cap is! int || cap < 0 || cap > botMaxSafeInt))) {
        return '请检查每个目标角色的停止条件';
      }
    }
  }
  return null;
}

/// 检查已选目标中是否存在角色或圣殿资料读取失败项
///
/// [selectedIds] 当前已选角色 ID 列表
/// [lookup] 小圣杯查询服务
/// [isFisheye] 是否为鲤鱼之眼模式
bool _hasTargetReadError(
  List<String> selectedIds,
  BotLookupService lookup, {
  required bool isFisheye,
}) {
  return selectedIds.any((id) {
    final parsed = int.tryParse(id);
    if (parsed == null) {
      return false;
    }
    final info = lookup.cachedCharacter(parsed, forFisheye: isFisheye);
    return info?.state == BotCharacterState.failed ||
        (!isFisheye &&
            info?.state == BotCharacterState.trade &&
            lookup.isTempleFailed(parsed));
  });
}

/// 构建已选目标优先级列表区块
///
/// [context] 当前组件树上下文
/// [kind] 目标角色所属任务类型
/// [draft] 当前目标草稿列表
/// [lookup] 小圣杯查询服务
/// [buildTempleRepair] 自动建塔模式是否开启补塔
/// [obsolete] 当前抽屉会话是否已失效
/// [onOpenSearch] 打开角色搜索抽屉的回调，空值表示不可添加
/// [onReorder] 拖动调整顺序回调
/// [onRuleChanged] 更新单条目标规则回调
/// [onRemove] 移除单条目标回调
List<Widget> _buildTargetSelectedSlivers(
  BuildContext context, {
  required BotTargetPickerKind kind,
  required List<Object> draft,
  required BotLookupService lookup,
  required bool buildTempleRepair,
  required bool obsolete,
  required VoidCallback? onOpenSearch,
  required void Function(int oldIndex, int newIndex) onReorder,
  required void Function(int index, Map<String, Object?> next) onRuleChanged,
  required ValueChanged<int> onRemove,
}) {
  final colorScheme = Theme.of(context).colorScheme;
  final isBuildTemple = kind == BotTargetPickerKind.buildTemple;

  return [
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                draft.isEmpty ? '已选角色' : '已选角色（长按拖动调整优先级）',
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
                compact: true,
                onPressed: onOpenSearch,
              ),
            ],
          ],
        ),
      ),
    ),
    if (draft.isEmpty)
      SliverToBoxAdapter(
        child: BotSurfaceCard(
          padding: const EdgeInsets.symmetric(vertical: 18),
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
                isBuildTemple ? '尚未添加建塔目标' : '尚未添加目标角色',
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
      )
    else
      SliverReorderableList(
        itemCount: draft.length,
        onReorderItem: onReorder,
        // 保留卡片自身的圆角和阴影
        proxyDecorator: (child, _, _) =>
            Material(type: MaterialType.transparency, child: child),
        itemBuilder: (context, index) {
          final raw = draft[index];
          final id = _targetId(raw);
          return ReorderableDelayedDragStartListener(
            key: ValueKey('target-$id'),
            index: index,
            enabled: !obsolete,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _TargetSelectedCard(
                kind: kind,
                characterId: id,
                rule: raw is Map<String, Object?> ? raw : null,
                lookup: lookup,
                buildTempleRepair: buildTempleRepair,
                enabled: !obsolete,
                onRuleChanged: (next) => onRuleChanged(index, next),
                onRemove: () => onRemove(index),
              ),
            ),
          );
        },
      ),
  ];
}
