part of 'bot_target_picker_sheet.dart';

/// 已选目标角色卡片，支持内联编辑虚空道标或自动建塔参数
class _TargetSelectedCard extends StatefulWidget {
  /// 创建已选目标角色卡片
  ///
  /// [kind] 任务类型
  /// [characterId] 角色 ID 字符串
  /// [rule] 当前目标规则字典，鲤鱼之眼为空
  /// [lookup] 小圣杯查询服务
  /// [buildTempleRepair] 自动建塔是否开启补塔
  /// [enabled] 是否允许编辑与移除
  /// [onRuleChanged] 规则变更回调
  /// [onRemove] 移除回调
  const _TargetSelectedCard({
    required this.kind,
    required this.characterId,
    required this.rule,
    required this.lookup,
    required this.buildTempleRepair,
    required this.enabled,
    required this.onRuleChanged,
    required this.onRemove,
  });

  final BotTargetPickerKind kind;
  final String characterId;
  final Map<String, Object?>? rule;
  final BotLookupService lookup;
  final bool buildTempleRepair;
  final bool enabled;
  final ValueChanged<Map<String, Object?>> onRuleChanged;
  final VoidCallback onRemove;

  /// 创建卡片状态
  @override
  State<_TargetSelectedCard> createState() => _TargetSelectedCardState();
}

/// 已选目标角色卡片状态
class _TargetSelectedCardState extends State<_TargetSelectedCard> {
  late final TextEditingController _firstController;
  late final TextEditingController _secondController;

  /// 初始化内联数值控制器
  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    if (widget.kind == BotTargetPickerKind.guidepost) {
      _firstController = TextEditingController(
        text: rule?['stockLimit'] == null ? '' : '${rule!['stockLimit']}',
      );
      _secondController = TextEditingController(
        text: rule?['capacityLimit'] == null ? '' : '${rule!['capacityLimit']}',
      );
    } else if (widget.kind == BotTargetPickerKind.buildTemple) {
      final capacity = rule?['capacity'];
      _firstController = TextEditingController(
        text: capacity == -1 ? '' : '${capacity ?? 500}',
      );
      _secondController = TextEditingController(
        text: rule?['reserve'] == null ? '0' : '${rule!['reserve']}',
      );
    } else {
      _firstController = TextEditingController();
      _secondController = TextEditingController();
    }
  }

  /// 释放文本控制器
  @override
  void dispose() {
    _firstController.dispose();
    _secondController.dispose();
    super.dispose();
  }

  /// 构建已选目标角色卡片
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final isFisheye = widget.kind == BotTargetPickerKind.fisheye;
    final parsedId = int.tryParse(widget.characterId);
    final info = parsedId == null
        ? null
        : widget.lookup.cachedCharacter(parsedId, forFisheye: isFisheye);
    final temple = (parsedId == null || isFisheye)
        ? null
        : widget.lookup.cachedTemple(parsedId);
    final templeFailed =
        parsedId != null &&
        !isFisheye &&
        widget.lookup.isTempleFailed(parsedId);

    var reached = false;
    if (info != null &&
        info.state == BotCharacterState.trade &&
        !templeFailed &&
        widget.rule != null) {
      if (widget.kind == BotTargetPickerKind.guidepost &&
          info.userAmount != null &&
          info.sacrifices != null) {
        reached = botGuidepostTargetReached(
          rule: widget.rule!,
          userAmount: info.userAmount!,
          sacrifices: info.sacrifices!,
        );
      } else if (widget.kind == BotTargetPickerKind.buildTemple &&
          info.sacrifices != null) {
        reached = botBuildTempleTargetReached(
          target: widget.rule!,
          sacrifices: info.sacrifices!,
          repair: widget.buildTempleRepair,
          templeAssets: temple?.assets.round(),
        );
      }
    }

    final statusBadge = switch (info?.state) {
      BotCharacterState.ico => const LevelBadge.ico(isCompact: true),
      BotCharacterState.initial => const LevelBadge.unlisted(isCompact: true),
      BotCharacterState.failed => const BotStatusChip(
        label: '读取失败',
        tone: BotChipTone.danger,
      ),
      BotCharacterState.trade when info?.level != null && info!.level! >= 0 =>
        LevelBadge(
          level: info.level!,
          zeroCount: info.zeroCount,
          isCompact: true,
        ),
      _ => null,
    };

    return BotSurfaceCard(
      padding: const EdgeInsets.all(10),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CharacterAvatar(
                imageUrl: info?.avatarUrl ?? '',
                size: 34,
                borderRadius: 999,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (info != null && info.name.isNotEmpty) ...[
                          Flexible(
                            child: Text(
                              info.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colorScheme.onSurface,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          '#${widget.characterId}',
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        if (reached) ...[
                          const SizedBox(width: 5),
                          Icon(
                            LucideIcons.circleCheck,
                            size: 14,
                            color: palette.successForeground,
                          ),
                        ],
                        if (statusBadge != null) ...[
                          const SizedBox(width: 6),
                          statusBadge,
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _subtitleText(info, temple, templeFailed),
                      maxLines: isFisheye ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: widget.enabled ? widget.onRemove : null,
                icon: Icon(
                  LucideIcons.x,
                  size: 16,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (widget.kind == BotTargetPickerKind.guidepost &&
              widget.rule != null) ...[
            const SizedBox(height: 10),
            Divider(height: 1, thickness: 1, color: palette.border),
            const SizedBox(height: 10),
            _buildGuidepostFields(context, widget.rule!),
          ],
          if (widget.kind == BotTargetPickerKind.buildTemple &&
              widget.rule != null) ...[
            const SizedBox(height: 10),
            Divider(height: 1, thickness: 1, color: palette.border),
            const SizedBox(height: 10),
            _buildBuildTempleFields(widget.rule!),
          ],
        ],
      ),
    );
  }

  /// 生成角色资料副标题
  ///
  /// [info] 角色回显资料
  /// [temple] 本人圣殿的缓存资料
  /// [templeFailed] 圣殿资料是否读取失败
  String _subtitleText(
    BotCharacterLookup? info,
    BotTempleOption? temple,
    bool templeFailed,
  ) {
    if (info == null) {
      return '读取中…';
    }
    if (info.state != BotCharacterState.trade) {
      return switch (info.state) {
        BotCharacterState.ico => 'ICO 中，本次将跳过',
        BotCharacterState.initial => '未上市，本次将跳过',
        BotCharacterState.failed => '资料读取失败',
        BotCharacterState.trade => '',
      };
    }
    if (widget.kind == BotTargetPickerKind.fisheye) {
      return info.gensokyoAmount != null
          ? '幻想乡 ${botFormatExactInt(info.gensokyoAmount!)} 股'
          : '';
    }
    final userTotal = info.userTotal;
    final templeText = templeFailed
        ? '读取失败'
        : !widget.lookup.hasTempleCache(info.characterId)
        ? '读取中…'
        : botFormatTargetTempleAssets(temple);
    return [
      if (userTotal != null) '${botFormatExactInt(userTotal)}股',
      templeText,
    ].join(' · ');
  }

  /// 构建虚空道标目标停止阈值编辑区
  ///
  /// [context] 当前组件树上下文
  /// [rule] 当前目标规则字典
  Widget _buildGuidepostFields(
    BuildContext context,
    Map<String, Object?> rule,
  ) {
    final hasBoth = rule['stockLimit'] != null && rule['capacityLimit'] != null;
    final stopMode = rule['stopMode'] as String? ?? 'or';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: BotTextField(
                controller: _firstController,
                label: '活股达到',
                hintText: '不限',
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 16,
                onChanged: (value) {
                  final trimmed = value.trim();
                  widget.onRuleChanged({
                    ...rule,
                    'stockLimit': trimmed.isEmpty
                        ? null
                        : (int.tryParse(trimmed) ?? -1),
                  });
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: BotTextField(
                controller: _secondController,
                label: '圣殿上限达到',
                hintText: '不限',
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 16,
                onChanged: (value) {
                  final trimmed = value.trim();
                  widget.onRuleChanged({
                    ...rule,
                    'capacityLimit': trimmed.isEmpty
                        ? null
                        : (int.tryParse(trimmed) ?? -1),
                  });
                },
              ),
            ),
          ],
        ),
        if (hasBoth) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '停止条件',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              _ModeToggleChip(
                label: '任一条件',
                selected: stopMode == 'or',
                enabled: widget.enabled,
                onTap: () => widget.onRuleChanged({...rule, 'stopMode': 'or'}),
              ),
              const SizedBox(width: 6),
              _ModeToggleChip(
                label: '全部条件',
                selected: stopMode == 'and',
                enabled: widget.enabled,
                onTap: () => widget.onRuleChanged({...rule, 'stopMode': 'and'}),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// 构建自动建塔目标上限与保留持股编辑区
  ///
  /// [rule] 当前建塔目标字典
  Widget _buildBuildTempleFields(Map<String, Object?> rule) {
    return Row(
      children: [
        Expanded(
          child: BotTextField(
            controller: _firstController,
            label: '目标固定资产上限',
            hintText: '最低 500',
            enabled: widget.enabled,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 16,
            onChanged: (value) {
              widget.onRuleChanged({
                ...rule,
                'capacity': int.tryParse(value.trim()) ?? -1,
              });
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: BotTextField(
            controller: _secondController,
            label: '保留持股',
            hintText: '0',
            enabled: widget.enabled,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 16,
            onChanged: (value) {
              final trimmed = value.trim();
              widget.onRuleChanged({
                ...rule,
                'reserve': trimmed.isEmpty ? 0 : (int.tryParse(trimmed) ?? -1),
              });
            },
          ),
        ),
      ],
    );
  }
}

/// 停止条件紧凑单选胶囊
class _ModeToggleChip extends StatelessWidget {
  /// 创建停止条件单选胶囊
  ///
  /// [label] 胶囊文案
  /// [selected] 是否选中
  /// [enabled] 是否可点击
  /// [onTap] 点击回调
  const _ModeToggleChip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  /// 构建单选胶囊
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    return Material(
      color: selected
          ? colorScheme.primary.withValues(alpha: palette.isDark ? 0.18 : 0.12)
          : palette.subtleSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: selected
              ? colorScheme.primary.withValues(alpha: 0.45)
              : palette.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
