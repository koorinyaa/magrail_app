import 'dart:async';

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/theme/glass_theme_helpers.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/theme/app_blur_style.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/core/widgets/paged_sliver_state.dart';
import 'package:magrail_app/core/widgets/secondary_page_refresh_view.dart';
import 'package:magrail_app/features/ranking/controller/wealth_ranking_controller.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';
import 'package:magrail_app/features/ranking/repository/ranking_repository.dart';
import 'package:magrail_app/features/ranking/widgets/user_wealth_ranking_sliver_list.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_player_overview_sheet.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_rank_change_badge.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_ranking_format.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_rules_sheet.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';
import 'package:magrail_app/features/user/widgets/user_avatar.dart';
import 'package:magrail_app/features/user/widgets/user_profile_card_components.dart';

part 'wealth_ranking_tab_controls.dart';

/// 完整资产或股息排行二级页面
///
/// 复用一级页传入的 [WealthRankingController]，共享资产榜和股息榜的快照与进行中的请求
class WealthRankingTabView extends StatefulWidget {
  /// 创建完整资产或股息排行二级页面
  ///
  /// [key] Flutter 组件标识
  /// [title] 页面顶部标题
  /// [sortMode] 当前展示的榜单
  /// [controller] 与一级页共用的番市首富状态控制器
  /// [repository] 排行榜仓库
  /// [userRepository] 用户仓库
  const WealthRankingTabView({
    super.key,
    required this.title,
    required this.sortMode,
    required this.controller,
    required this.repository,
    required this.userRepository,
  });

  /// 页面顶部标题
  final String title;

  /// 当前展示的榜单
  final WealthSortMode sortMode;

  /// 与一级页共用的番市首富状态控制器
  final WealthRankingController controller;

  /// 排行榜仓库
  final RankingRepository repository;

  /// 用户仓库
  final UserRepository userRepository;

  /// 创建完整资产或股息排行二级页面状态
  @override
  State<WealthRankingTabView> createState() => _WealthRankingTabViewState();
}

/// 完整资产或股息排行二级页面状态
class _WealthRankingTabViewState extends State<WealthRankingTabView> {
  /// 确保目标榜单已开始加载，若已有快照或请求进行中则直接复用
  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.loadBoard(widget.sortMode));
  }

  /// 构建完整资产或股息排行二级页面
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, child) {
        final controller = widget.controller;
        final activeSort = widget.sortMode;
        final snapshot = controller.snapshotFor(activeSort);
        final items = snapshot?.items ?? const <WealthPlayerEntry>[];
        final ownOverview = controller.ownOverviewFor(activeSort);
        final isInitialLoading = controller.isInitialLoadingFor(activeSort);
        final initialErrorMessage = controller.initialErrorMessageFor(
          activeSort,
        );
        final isStateOnly =
            !isInitialLoading && (initialErrorMessage != null || items.isEmpty);

        return Scaffold(
          backgroundColor: colorScheme.surface,
          extendBody: true,
          body: Builder(
            builder: (context) {
              // Scaffold 将实际底栏高度计入正文的底部安全距离，列表可滚过底栏后方
              final bottomInset = MediaQuery.paddingOf(context).bottom;
              return SecondaryPageRefreshView(
                title: widget.title,
                actions: [
                  SizedBox(
                    width: kToolbarHeight,
                    child: Center(
                      child: IconButton(
                        onPressed: () =>
                            unawaited(showWealthRulesSheet(context)),
                        icon: const Icon(LucideIcons.circleHelp, size: 20),
                      ),
                    ),
                  ),
                ],
                onRefresh: _handleRefresh,
                slivers: [
                  if (ownOverview == null && controller.isSignedIn)
                    SliverToBoxAdapter(
                      child: _WealthMineUnavailable(
                        isRefreshingOverview: controller.isRefreshingOverview,
                        onRefreshOverview: () => unawaited(_handleRefreshOwn()),
                      ),
                    ),
                  if (isInitialLoading)
                    const UserWealthRankingSkeletonList()
                  else if (initialErrorMessage != null)
                    AppLoadFailedSliver(
                      message: initialErrorMessage,
                      onActionPressed: () => unawaited(
                        controller.loadBoard(activeSort, forceRefresh: true),
                      ),
                    )
                  else if (items.isEmpty)
                    const PagedSliverState(
                      title: '暂无番市首富',
                      message: '当前快照下没有可展示的玩家排行',
                      icon: Icons.account_balance_wallet_outlined,
                    )
                  else ...[
                    UserWealthRankingSliverList(
                      items: items,
                      sortMode: activeSort,
                      isEntrySelf: (entry) =>
                          controller.isEntrySelf(entry, activeSort),
                      onEntryTap: (entry) => unawaited(
                        _openOverviewSheet(
                          controller.buildOverviewForEntry(
                            entry,
                            snapshot!,
                            activeSort,
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 4),
                        child: Text(
                          '没有更多排行了',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (!isStateOnly || ownOverview != null)
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: bottomInset + (ownOverview == null ? 24 : 16),
                      ),
                    ),
                ],
              );
            },
          ),
          bottomNavigationBar: ownOverview == null
              ? null
              : _WealthMineFloatingSummary(
                  sortMode: activeSort,
                  overview: ownOverview,
                  onTap: () {
                    // 打开抽屉前重新读取当前会话的快照，避免沿用界面尚未重建的旧数据
                    final current = controller.ownOverviewFor(activeSort);
                    if (current != null &&
                        current.sessionGeneration ==
                            ownOverview.sessionGeneration) {
                      unawaited(_openOverviewSheet(current));
                    }
                  },
                ),
        );
      },
    );
  }

  /// 下拉刷新当前榜单，失败时保留旧列表和旧时间并提示
  Future<void> _handleRefresh() async {
    final error = await widget.controller.loadBoard(
      widget.sortMode,
      forceRefresh: true,
    );
    if (!mounted || error == null) {
      return;
    }
    AppToast.error(context, text: error);
  }

  /// 刷新本人概览快照
  Future<void> _handleRefreshOwn() async {
    final result = await widget.controller.refreshOwnOverview(
      sort: widget.sortMode,
    );
    if (!mounted) {
      return;
    }
    if (result.errorMessage != null) {
      AppToast.error(context, text: result.errorMessage!);
      return;
    }
    if (result.data != null) {
      AppToast.info(context, text: '已更新本人概览');
    }
  }

  /// 打开玩家概览共用抽屉
  ///
  /// [overview] 单一快照对应的玩家概览数据
  Future<void> _openOverviewSheet(WealthOverviewData overview) {
    return showWealthPlayerOverviewSheet(
      context,
      initialData: overview,
      initialSortMode: widget.sortMode,
      repository: widget.repository,
      userRepository: widget.userRepository,
      onRefreshOverview: () =>
          widget.controller.refreshOwnOverview(sort: widget.sortMode),
    );
  }
}
