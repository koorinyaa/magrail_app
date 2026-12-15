part of 'bot_ico_picker_sheet.dart';

/// 已选 ICO 自动注资目标编辑卡片
class _SelectedIcoCard extends StatefulWidget {
  /// 创建已选 ICO 自动注资目标卡片
  ///
  /// [key] Flutter 组件标识
  /// [target] 当前自动注资目标字典
  /// [lookup] 小圣杯查询服务
  /// [enabled] 是否允许编辑与移除
  /// [onChanged] 目标变更回调
  /// [onRemove] 移除回调
  const _SelectedIcoCard({
    super.key,
    required this.target,
    required this.lookup,
    required this.enabled,
    required this.onChanged,
    required this.onRemove,
  });

  final Map<String, Object?> target;
  final BotLookupService lookup;
  final bool enabled;
  final ValueChanged<Map<String, Object?>> onChanged;
  final VoidCallback onRemove;

  /// 创建卡片状态
  @override
  State<_SelectedIcoCard> createState() => _SelectedIcoCardState();
}

/// 已选 ICO 自动注资目标卡片状态
class _SelectedIcoCardState extends State<_SelectedIcoCard> {
  late final TextEditingController _levelController;
  late final TextEditingController _budgetController;

  /// 初始化等级与预算输入框
  @override
  void initState() {
    super.initState();
    final budgetCents = widget.target['budgetCents'] as int?;
    _levelController = TextEditingController(
      text: '${widget.target['level'] ?? 1}',
    );
    _budgetController = TextEditingController(
      text: budgetCents == -1
          ? widget.target['budgetInput'] as String? ?? ''
          : botCentsToEditableText(budgetCents),
    );
  }

  /// 释放控制器
  @override
  void dispose() {
    _levelController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  /// 构建已选 ICO 自动注资目标卡片
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final icoId = widget.target['icoId'] as int;
    final charId = widget.target['characterId'] as int;
    final info = widget.lookup.cachedIcoTarget(icoId);
    final savedEnd = widget.target['endAt'];
    final endTime =
        info?.endTime ??
        (savedEnd is String ? DateTime.tryParse(savedEnd) : null);
    final status = info?.status;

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
                size: 36,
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
                          '#$charId',
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        if (status == BotIcoTargetStatus.ended) ...[
                          const SizedBox(width: 6),
                          const BotStatusChip(
                            label: '已结束',
                            tone: BotChipTone.neutral,
                          ),
                        ] else if (status ==
                            BotIcoTargetStatus.pendingReview) ...[
                          const SizedBox(width: 6),
                          const BotStatusChip(
                            label: '待核对',
                            tone: BotChipTone.warning,
                          ),
                        ] else if (status ==
                            BotIcoTargetStatus.unavailable) ...[
                          const SizedBox(width: 6),
                          const BotStatusChip(
                            label: '状态暂不可查',
                            tone: BotChipTone.warning,
                          ),
                        ] else if (info != null) ...[
                          const SizedBox(width: 6),
                          LevelBadge(level: info.icoLevel, isCompact: true),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    if (info == null)
                      Text(
                        '读取中…',
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      )
                    else if (status == BotIcoTargetStatus.ongoing)
                      Text(
                        '${botFormatExactInt(info.users)} 人 · 已筹 ${botFormatCents(info.totalCents)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      )
                    else
                      Text(
                        'ICO #$icoId',
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    if (endTime != null && status != BotIcoTargetStatus.ended)
                      Text(
                        botFormatBeijingDateTime(endTime),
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
          const SizedBox(height: 10),
          Divider(height: 1, thickness: 1, color: palette.border),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: BotTextField(
                  controller: _levelController,
                  label: '目标 ICO 等级',
                  hintText: '1～$botIcoMaxLevel',
                  enabled: widget.enabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 3,
                  onChanged: (value) {
                    widget.onChanged({
                      ...widget.target,
                      'level': int.tryParse(value.trim()) ?? 0,
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BotTextField(
                  controller: _budgetController,
                  label: '注资上限',
                  hintText: '不限',
                  prefixText: '₵',
                  enabled: widget.enabled,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  maxLength: 16,
                  onChanged: (value) {
                    final cents = botParseCentsInput(value);
                    widget.onChanged({
                      ...widget.target,
                      'budgetCents': cents,
                      // 仅在草稿中记住无效输入，保存配置时只序列化正式字段
                      'budgetInput': cents == -1 ? value : null,
                    });
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
