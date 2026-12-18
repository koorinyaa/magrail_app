import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/features/chara/model/tinygrail_character_reward_item.dart';
import 'package:magrail_app/features/chara/widgets/tinygrail_character_reward_card.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet_header.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

part 'scratch_ticket_result_sheet_card.dart';
part 'scratch_ticket_result_sheet_grid.dart';

/// 构建单个角色奖励的操作区
///
/// [item] 当前角色和可出售数量
/// [onSold] 卖出成功后更新卡片
typedef RewardActionBuilder =
    Widget Function(TinygrailCharacterRewardItem item, VoidCallback onSold);

/// 显示角色卡片奖励抽屉
///
/// [context] 当前组件树上下文
/// [title] 抽屉标题
/// [items] 角色卡片条目
/// [shareTotal] 到账总股数，可为空
/// [summary] 奖励摘要，可为空
/// [actionBuilder] 构建可出售角色的操作区
/// [footer] 抽屉底部操作，可为空
Future<bool?> showScratchTicketResultSheet(
  BuildContext context, {
  required String title,
  required List<TinygrailCharacterRewardItem> items,
  int? shareTotal,
  Widget? summary,
  required RewardActionBuilder actionBuilder,
  Widget? footer,
}) => showAppBottomSheet<bool>(
  context,
  builder: (_) => _RewardSheet(
    title: title,
    items: items,
    shareTotal: shareTotal,
    summary: summary,
    actionBuilder: actionBuilder,
    footer: footer,
  ),
);

/// 共用的奖励角色列表
class _RewardSheet extends StatefulWidget {
  /// 创建奖励抽屉内容
  ///
  /// [title] 抽屉标题
  /// [items] 奖励条目
  /// [shareTotal] 到账总股数，可为空
  /// [summary] 奖励摘要，可为空
  /// [actionBuilder] 构建可出售角色的操作区
  /// [footer] 抽屉底部操作，可为空
  const _RewardSheet({
    required this.title,
    required this.items,
    this.shareTotal,
    this.summary,
    required this.actionBuilder,
    this.footer,
  });

  final String title;
  final List<TinygrailCharacterRewardItem> items;
  final int? shareTotal;
  final Widget? summary, footer;
  final RewardActionBuilder actionBuilder;

  /// 创建奖励列表状态
  @override
  State<_RewardSheet> createState() => _RewardSheetState();
}

/// 管理奖励列表滚动和出售后的股数
class _RewardSheetState extends State<_RewardSheet> {
  final _scroll = SheetScrollController();
  late final _items = widget.items.toList();

  /// 释放奖励列表的滚动控制器
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// 构建奖励标题、列表和底部操作
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final count = '获得 ${_items.length} 个角色';
    final total = widget.shareTotal;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: dark
              ? colors.surfaceContainerLow
              : colors.surfaceContainerLowest,
          border: Border(
            top: BorderSide(
              color: colors.outlineVariant.withValues(alpha: dark ? .32 : .58),
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          left: false,
          right: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCenteredBottomSheetHeader(
                title: widget.title,
                subtitle: total == null
                    ? count
                    : '$count · ${Formatters.groupedNumber(total)} 股',
                onClose: () => Navigator.of(context).pop(),
                closeButtonBackground: colors.surfaceContainerHighest,
                dividerColor: colors.outlineVariant,
              ),
              ?widget.summary,
              Flexible(
                child: SheetScrollable(
                  controller: _scroll,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    padding: AppSafeAreaInsets.fromLTRB(
                      context,
                      left: 16,
                      top: 12,
                      right: 16,
                      bottom: 16,
                    ),
                    child: _ResultGrid(
                      items: _items,
                      actionBuilder: widget.actionBuilder,
                      onSold: _handleSold,
                    ),
                  ),
                ),
              ),
              ?widget.footer,
            ],
          ),
        ),
      ),
    );
  }

  /// 扣除已提交卖出委托的股数并收起出售入口
  ///
  /// [item] 完成出售操作的卡片
  void _handleSold(TinygrailCharacterRewardItem item) {
    final index = _items.indexOf(item);
    if (index < 0) return;
    setState(() {
      _items[index] = item.copyWith(
        amount: (item.amount - item.sellAmount).clamp(0, item.amount),
        sellPrice: 0,
        sellAmount: 0,
      );
    });
  }
}
