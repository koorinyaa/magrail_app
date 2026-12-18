part of 'duel_sheet.dart';

/// 展示对战回执及可继续对战的入口
///
/// [context] 当前导航上下文
/// [controller] 回执所属的对战控制器
/// [characterRepository] 角色资料和委托仓库
/// [receipt] 与本次对局匹配的结算回执
Future<bool> _showRewardSheet(
  BuildContext context,
  DuelController controller,
  CharacterDetailRepository characterRepository,
  DuelReceipt receipt,
) async {
  if (!controller.isSessionCurrent) return false;
  if (receipt.isRefund) {
    await showAppConfirmDialog(
      context,
      title: '对战票已退款',
      message: '已退回 ${Formatters.tinygrailCurrency(receipt.refund)}',
      confirmText: '关闭',
      showCancelButton: false,
      icon: LucideIcons.receipt,
    );
    return false;
  }

  final local = controller.local;
  if (local.salesReceipt != receipt.ticket) {
    local.salesReceipt = receipt.ticket;
    local.soldAmounts.clear();
  }
  final sameQuote =
      local.quotesTicket == receipt.ticket &&
      local.quotesMatch == receipt.match;
  final items = receipt.rows.where((row) => row.held > 0).map((row) {
    final item = row.toItem(preview: sameQuote ? local.bids[row.id] : null);
    final sold = local.soldAmounts[row.id];
    if (sold == null) return item;
    return item.copyWith(
      amount: (item.amount - sold).clamp(0, item.amount),
      sellPrice: 0,
      sellAmount: 0,
    );
  }).toList();
  final next = controller.completedExisting ? controller.checkNextPaid() : null;
  final outstanding = <Future<void>>[];
  try {
    return await showScratchTicketResultSheet(
          context,
          title: '圣殿对战奖励',
          shareTotal: receipt.held,
          items: items,
          summary: receipt.refund > 0
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '缺额退款 ${Formatters.tinygrailCurrency(receipt.refund)}',
                    textAlign: TextAlign.center,
                  ),
                )
              : null,
          actionBuilder: (item, onSold) => _DuelSaleAction(
            controller: controller,
            repository: characterRepository,
            item: item,
            onSold: onSold,
            track: outstanding.add,
          ),
          footer: next == null
              ? null
              : FutureBuilder<bool>(
                  future: next,
                  builder: (context, snapshot) {
                    if (snapshot.data != true) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text('继续对战'),
                      ),
                    );
                  },
                ),
        ) ??
        false;
  } finally {
    await Future.wait(outstanding);
  }
}

/// 对战奖励的单次卖出确认
class _DuelSaleAction extends StatefulWidget {
  /// 创建奖励卡片的出售操作
  ///
  /// [controller] 当前回执所属的对战控制器
  /// [repository] 角色详情和委托仓库
  /// [item] 当前奖励卡片及可出售股数
  /// [onSold] 更新卡片股数
  /// [track] 登记已开始的操作以等待保存完成
  const _DuelSaleAction({
    required this.controller,
    required this.repository,
    required this.item,
    required this.onSold,
    required this.track,
  });

  final DuelController controller;
  final CharacterDetailRepository repository;
  final TinygrailCharacterRewardItem item;
  final VoidCallback onSold;
  final ValueChanged<Future<void>> track;

  /// 创建出售按钮状态
  @override
  State<_DuelSaleAction> createState() => _DuelSaleActionState();
}

/// 管理该卡片的卖出操作和底部提示
class _DuelSaleActionState extends State<_DuelSaleAction> {
  bool _busy = false;
  bool _hidden = false;

  /// 显示卖出单价和可出售股数
  ///
  /// [context] 当前卡片的组件树上下文
  @override
  Widget build(BuildContext context) {
    if (_hidden) return const SizedBox.shrink();
    final item = widget.item;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScratchTicketResultActionButton(
          label: _busy
              ? '出售中'
              : '出售 ${Formatters.tinygrailCurrency(item.sellPrice)}',
          onPressed: _busy ? null : () => widget.track(_confirm()),
        ),
        if (!_busy)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '可出售 ${Formatters.groupedNumber(item.sellAmount)} 股',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  /// 经用户确认后只提交一次普通卖出委托
  Future<void> _confirm() async {
    final item = widget.item;
    final controller = widget.controller;
    final local = controller.local;
    final generation = controller.generation;
    if (_busy || generation == null || local.soldAmounts.containsKey(item.id)) {
      return;
    }
    setState(() => _busy = true);
    try {
      final confirmed = await showAppConfirmDialog(
        context,
        title: '确认出售',
        message:
            '${item.name} #${item.id}\n'
            '${Formatters.tinygrailCurrency(item.sellPrice)} · '
            '${Formatters.groupedNumber(item.sellAmount)} 股',
        confirmText: '确认出售',
        showCancelButton: false,
        icon: LucideIcons.tag,
      );
      if (!confirmed || !mounted) return;
      if (!controller.isSessionCurrent) {
        AppToast.error(context, text: '授权已变更，请重新打开对战');
        return;
      }

      // 委托响应丢失或 App 退出时，重开回执仍保留该角色的提交记录
      local.soldAmounts[item.id] = 0;
      try {
        await local.save();
      } catch (_) {
        local.soldAmounts.remove(item.id);
        if (mounted) AppToast.error(context, text: '暂时无法保存出售记录');
        return;
      }

      try {
        await widget.repository.askCharacter(
          characterId: item.id,
          price: item.sellPrice,
          amount: item.sellAmount,
          sessionGeneration: generation,
        );
      } on StateError catch (error) {
        local.soldAmounts.remove(item.id);
        await _saveSaleResult();
        if (mounted) {
          AppToast.error(
            context,
            text: resolveUserErrorMessage(error, fallback: '出售失败'),
          );
        }
        return;
      } catch (_) {
        _hidden = true;
        if (mounted) AppToast.error(context, text: '出售结果未确认，请到角色交易页查看');
        return;
      }

      local.soldAmounts[item.id] = item.sellAmount;
      await _saveSaleResult();
      if (mounted) widget.onSold();
      if (controller.isSessionCurrent) {
        unawaited(
          controller.userRepository.fetchUserAssets().then<void>(
            (_) {},
            onError: (Object _) {},
          ),
        );
      }
    } catch (_) {
      if (mounted) AppToast.error(context, text: '暂时无法出售');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 尽量更新本地出售明细，提交前的记录继续防止重复卖出
  Future<void> _saveSaleResult() async {
    try {
      await widget.controller.local.save();
    } catch (_) {
      // 保留提交前已经写入的记录，后续打开仍可防止重复卖出
    }
  }
}
