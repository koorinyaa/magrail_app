part of 'scratch_ticket_result_sheet.dart';

/// 单个角色的奖励卡片
class _ResultCard extends StatelessWidget {
  /// 创建单个角色的奖励卡片
  ///
  /// [item] 角色卡片条目
  /// [onSold] 卖出成功回调
  /// [heroTag] 图片 Hero 标识
  /// [actionBuilder] 构建可出售角色的操作区
  const _ResultCard({
    required this.item,
    required this.onSold,
    required this.heroTag,
    required this.actionBuilder,
  });

  /// 角色卡片条目
  final TinygrailCharacterRewardItem item;

  /// 卖出成功回调
  final ValueChanged<TinygrailCharacterRewardItem> onSold;

  /// 图片 Hero 标识
  final String heroTag;

  /// 构建可出售角色的操作区
  final RewardActionBuilder actionBuilder;

  /// 构建单个角色的奖励卡片
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TinygrailCharacterRewardCard(
            item: item,
            heroTag: heroTag,
            enableCoverPreview: true,
          ),
          if (item.canSell) ...[
            const SizedBox(height: 8),
            actionBuilder(item, () => onSold(item)),
          ],
        ],
      ),
    );
  }
}

/// 角色奖励卡片操作按钮
class ScratchTicketResultActionButton extends StatelessWidget {
  /// 创建角色奖励卡片操作按钮
  ///
  /// [label] 按钮文案
  /// [onPressed] 点击回调
  /// [key] Flutter 组件标识
  const ScratchTicketResultActionButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  /// 按钮文案
  final String label;

  /// 点击回调
  final VoidCallback? onPressed;

  /// 构建角色奖励卡片操作按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isEnabled = onPressed != null;

    return Material(
      color: isEnabled
          ? colorScheme.primary
          : colorScheme.surfaceContainerHighest.withValues(alpha: 0.68),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          height: 34,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isEnabled
                    ? colorScheme.onPrimary
                    : colorScheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
