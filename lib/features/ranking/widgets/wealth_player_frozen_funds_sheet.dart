import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/features/ranking/controller/wealth_ranking_controller.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_ranking_format.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet_header.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

/// 打开当前本人快照的冻结资金来源，不额外请求接口
///
/// [context] 当前概览的导航上下文
/// [data] 本人概览快照
/// [userRepository] 用户仓库，用于监听授权会话变化
Future<void> showWealthFrozenFundsSheet(
  BuildContext context, {
  required WealthOverviewData data,
  required UserRepository userRepository,
}) {
  return showAppBottomSheet<void>(
    context,
    builder: (sheetContext) => SizedBox.expand(
      child: _WealthFrozenFundsSheet(
        data: data,
        userRepository: userRepository,
        onClose: () => Navigator.of(sheetContext).pop(),
      ),
    ),
  );
}

/// 展示同一本人快照中的冻结资金来源
class _WealthFrozenFundsSheet extends StatefulWidget {
  /// 创建冻结资金来源抽屉
  ///
  /// [data] 打开抽屉时的本人概览快照
  /// [userRepository] 用户仓库，用于监听授权会话变化
  /// [onClose] 关闭当前抽屉
  const _WealthFrozenFundsSheet({
    required this.data,
    required this.userRepository,
    required this.onClose,
  });

  /// 打开抽屉时的本人概览快照
  final WealthOverviewData data;

  /// 用户仓库，用于监听授权会话变化
  final UserRepository userRepository;

  /// 关闭当前抽屉
  final VoidCallback onClose;

  /// 创建冻结资金来源抽屉状态
  @override
  State<_WealthFrozenFundsSheet> createState() =>
      _WealthFrozenFundsSheetState();
}

/// 在会话变化时隐藏冻结资金来源
class _WealthFrozenFundsSheetState extends State<_WealthFrozenFundsSheet> {
  final SheetScrollController _scrollController = SheetScrollController();
  late bool _hasSessionInvalidated;

  /// 校验快照所属会话并监听后续变化
  @override
  void initState() {
    super.initState();
    _hasSessionInvalidated = !_isCurrentOwner();
    widget.userRepository.currentUserSessionChanges.addListener(
      _handleSessionChange,
    );
  }

  /// 移除会话监听并释放滚动控制器
  @override
  void dispose() {
    widget.userRepository.currentUserSessionChanges.removeListener(
      _handleSessionChange,
    );
    _scrollController.dispose();
    super.dispose();
  }

  /// 检查冻结资金快照仍属于当前已登录本人
  bool _isCurrentOwner() {
    final generation = widget.data.sessionGeneration;
    return widget.data.isSelf &&
        generation != null &&
        widget.userRepository.isCurrentUserSessionGenerationCurrent(generation);
  }

  /// 退出或切换账号后立即隐藏资金数据
  void _handleSessionChange() {
    if (!mounted || _hasSessionInvalidated || _isCurrentOwner()) return;
    setState(() => _hasSessionInvalidated = true);
  }

  /// 构建同一快照下的冻结总额和来源
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final funds = widget.data.funds;
    return Material(
      color: colors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Column(
          children: [
            AppCenteredBottomSheetHeader(
              title: '冻结资金来源',
              onClose: widget.onClose,
              closeButtonBackground: colors.surfaceContainerHighest,
            ),
            Expanded(
              child: SheetScrollable(
                controller: _scrollController,
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    if (_hasSessionInvalidated)
                      const AppLoadFailedSliver(
                        title: '登录状态已变更',
                        message: '请返回重新打开本人概览后查看明细',
                        icon: Icons.lock_outline_rounded,
                        actionLabel: null,
                      )
                    else ...[
                      SliverPadding(
                        padding: AppSafeAreaInsets.fromLTRB(
                          context,
                          left: 16,
                          top: 12,
                          right: 16,
                          bottom: funds == null ? 0 : 24,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '冻结资金合计',
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                WealthRankingFormat.currency(
                                  widget.data.player.frozen,
                                ),
                                style: TextStyle(
                                  color: colors.onSurface,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Divider(
                                height: 1,
                                thickness: 0.6,
                                color: colors.outlineVariant.withValues(
                                  alpha: 0.55,
                                ),
                              ),
                              if (funds != null)
                                _FrozenFundsBreakdown(funds: funds),
                            ],
                          ),
                        ),
                      ),
                      if (funds == null)
                        const SliverToBoxAdapter(
                          child: AppLoadFailedState(
                            title: '暂无冻结资金明细',
                            message: '当前快照未返回冻结资金分项',
                            icon: Icons.inventory_2_outlined,
                            actionLabel: null,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 冻结资金分项明细区块
class _FrozenFundsBreakdown extends StatelessWidget {
  /// 创建冻结资金分项明细区块
  /// [funds] 冻结资金分项数据
  const _FrozenFundsBreakdown({required this.funds});

  /// 冻结资金分项数据
  final WealthFunds funds;

  /// 构建同一快照中的冻结资金来源
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final divider = Divider(
      height: 1,
      thickness: 0.6,
      color: colorScheme.outlineVariant.withValues(alpha: 0.45),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FrozenItemLine(label: '买入委托', amount: funds.bids),
          divider,
          _FrozenItemLine(label: '进行中的 ICO', amount: funds.ico),
          divider,
          _FrozenItemLine(label: '本周竞拍', amount: funds.auctions),
        ],
      ),
    );
  }
}

/// 冻结资金单行条目
class _FrozenItemLine extends StatelessWidget {
  /// 创建冻结资金单行条目
  /// [label] 分项名称
  /// [amount] 分项金额
  const _FrozenItemLine({required this.label, required this.amount});

  /// 分项名称
  final String label;

  /// 分项金额
  final double? amount;

  /// 构建冻结来源的名称和金额
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              label,
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              WealthRankingFormat.currency(amount),
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
