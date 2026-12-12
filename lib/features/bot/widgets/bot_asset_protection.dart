import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import 'bot_selection_mark.dart';
import 'bot_setting_fields.dart';
import 'bot_ui_tokens.dart';

/// 道具使用前的资产保护规则选择
class BotAssetProtection extends StatefulWidget {
  /// 创建资产保护规则区
  ///
  /// [mode] 当前草稿选中的规则
  /// [value] 当前规则在草稿中的阈值
  /// [onChanged] 将选中的规则和阈值回填草稿的回调
  const BotAssetProtection({
    super.key,
    required this.mode,
    required this.value,
    required this.onChanged,
  });

  /// 当前草稿选中的规则
  final String mode;

  /// 当前规则在草稿中的阈值
  final int? value;

  /// 将选中的规则和阈值回填草稿的回调
  final void Function(String mode, int value) onChanged;

  /// 创建资产保护规则编辑状态
  @override
  State<BotAssetProtection> createState() => _BotAssetProtectionState();
}

/// 在本次编辑中分别保留两条保护规则的输入
class _BotAssetProtectionState extends State<BotAssetProtection> {
  late final TextEditingController _assetsController;
  late final TextEditingController _damageController;

  /// 用草稿阈值初始化已选规则，其余输入使用各自的默认值
  @override
  void initState() {
    super.initState();
    final assets = (widget.mode == 'assets' ? widget.value : null) ?? 250;
    final damage = (widget.mode == 'damage' ? widget.value : null) ?? 500;
    _assetsController = TextEditingController(
      text: assets < 0 ? '' : assets.toString(),
    );
    _damageController = TextEditingController(
      text: damage < 0 ? '' : damage.toString(),
    );
  }

  /// 释放每条规则的输入控制器
  @override
  void dispose() {
    _assetsController.dispose();
    _damageController.dispose();
    super.dispose();
  }

  /// 构建两张规则卡片及阈值说明
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final palette = BotPalette(colors);
    final descriptionStyle = TextStyle(
      color: colors.onSurfaceVariant,
      fontSize: 12,
      height: 1.4,
    );
    final assetsCard = _buildRuleCard(
      context,
      mode: 'assets',
      title: '保留资产',
      label: '剩余资产',
      minimum: 250,
      description: '使用后剩余资产 ≤ 此值时跳过',
      icon: LucideIcons.shieldPlus,
      controller: _assetsController,
    );
    final damageCard = _buildRuleCard(
      context,
      mode: 'damage',
      title: '限制损坏',
      label: '损坏值',
      minimum: 0,
      description: '使用后损坏值 ≥ 此值时跳过',
      icon: LucideIcons.shieldMinus,
      controller: _damageController,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            '资产保护',
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 600) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: assetsCard),
                  const SizedBox(width: 8),
                  Expanded(child: damageCard),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [assetsCard, const SizedBox(height: 8), damageCard],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          '损坏值为固定资产上限减去固定资产值，超冲时按 0 计算。',
          style: descriptionStyle,
        ),
        if (widget.mode == 'damage' && widget.value == 0) ...[
          const SizedBox(height: 4),
          Text(
            '设为 0 时会跳过所有圣殿。',
            style: descriptionStyle.copyWith(color: palette.dangerForeground),
          ),
        ],
      ],
    );
  }

  /// 构建单条规则的选择卡，只启用选中规则的输入框
  ///
  /// [context] 当前组件树上下文
  /// [mode] 规则在草稿中的标识
  /// [title] 卡片标题
  /// [label] 阈值输入框的浮动标题
  /// [minimum] 阈值允许的最小值
  /// [description] 达到阈值时的跳过条件
  /// [icon] 规则图标
  /// [controller] 当前规则的阈值输入控制器
  Widget _buildRuleCard(
    BuildContext context, {
    required String mode,
    required String title,
    required String label,
    required int minimum,
    required String description,
    required IconData icon,
    required TextEditingController controller,
  }) {
    final colors = Theme.of(context).colorScheme;
    final palette = BotPalette(colors);
    final selected = widget.mode == mode;

    return Material(
      color: selected
          ? colors.primary.withValues(alpha: palette.isDark ? 0.14 : 0.08)
          : palette.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected
              ? colors.primary.withValues(alpha: 0.5)
              : palette.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: selected
            ? null
            : () {
                FocusScope.of(context).unfocus();
                widget.onChanged(mode, int.tryParse(controller.text) ?? -1);
              },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: selected ? colors.primary : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  BotSelectionMark(selected: selected),
                ],
              ),
              const SizedBox(height: 10),
              IgnorePointer(
                ignoring: !selected,
                child: BotTextField(
                  controller: controller,
                  label: label,
                  hintText: '最低 $minimum',
                  enabled: selected,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 16,
                  onChanged: selected
                      ? (text) => widget.onChanged(mode, int.tryParse(text) ?? -1)
                      : null,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                description,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
