import 'dart:async';

import 'package:flutter/material.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/core/widgets/pagination_footer.dart';
import 'package:magrail_app/features/chara/detail/character_detail_navigation.dart';
import 'package:magrail_app/features/ranking/controller/wealth_asset_lots_controller.dart';
import 'package:magrail_app/features/ranking/controller/wealth_ranking_controller.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';
import 'package:magrail_app/features/ranking/repository/ranking_repository.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_ranking_format.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet_header.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

part 'wealth_asset_lots_sheet_parts.dart';

/// 在当前概览上方打开本人股票持仓或圣殿资产估值抽屉
///
/// [context] 当前概览的导航上下文
/// [repository] 排行榜仓库
/// [userRepository] 用户仓库，用于校验当前登录会话
/// [kind] 股票持仓或圣殿资产明细类型
/// [owner] 当前快照所属的本人账号
/// [snapshotUpdated] 当前概览绑定的服务端快照时间
/// [snapshotTotal] 同一概览快照中的该类资产总估值，可为空
/// [sessionGeneration] 当前概览绑定的授权会话编号
/// [onRefreshOverview] 快照更新时重新读取本人概览的回调
Future<void> showWealthAssetLotsSheet(
  BuildContext context, {
  required RankingRepository repository,
  required UserRepository userRepository,
  required WealthAssetKind kind,
  required String owner,
  required String snapshotUpdated,
  required double? snapshotTotal,
  required int sessionGeneration,
  required Future<({WealthOverviewData? data, String? errorMessage})> Function()
  onRefreshOverview,
}) {
  return showAppBottomSheet<void>(
    context,
    builder: (sheetContext) => SizedBox.expand(
      child: _WealthAssetLotsSheet(
        repository: repository,
        userRepository: userRepository,
        kind: kind,
        owner: owner,
        snapshotUpdated: snapshotUpdated,
        snapshotTotal: snapshotTotal,
        sessionGeneration: sessionGeneration,
        onRefreshOverview: onRefreshOverview,
        onClose: () => Navigator.of(sheetContext).pop(),
      ),
    ),
  );
}

/// 本人股票持仓或圣殿资产估值明细抽屉
class _WealthAssetLotsSheet extends StatefulWidget {
  /// 创建估值明细抽屉
  ///
  /// [repository] 排行榜仓库
  /// [userRepository] 用户仓库
  /// [kind] 明细类型
  /// [owner] 打开概览时的本人账号名
  /// [snapshotUpdated] 打开概览时的服务端快照时间
  /// [snapshotTotal] 同一概览快照中的该类资产总估值，可为空
  /// [sessionGeneration] 打开概览时的授权会话编号
  /// [onRefreshOverview] 快照不一致时触发的刷新概览回调
  /// [onClose] 关闭当前明细抽屉
  const _WealthAssetLotsSheet({
    required this.repository,
    required this.userRepository,
    required this.kind,
    required this.owner,
    required this.snapshotUpdated,
    required this.snapshotTotal,
    required this.sessionGeneration,
    required this.onRefreshOverview,
    required this.onClose,
  });

  /// 排行榜仓库
  final RankingRepository repository;

  /// 用户仓库
  final UserRepository userRepository;

  /// 明细类型
  final WealthAssetKind kind;

  /// 打开概览时的本人账号名
  final String owner;

  /// 打开概览时的服务端快照时间
  final String snapshotUpdated;

  /// 同一概览快照中的该类资产总估值，可为空
  final double? snapshotTotal;

  /// 打开概览时的授权会话编号
  final int sessionGeneration;

  /// 快照不一致时触发的刷新概览回调
  final Future<({WealthOverviewData? data, String? errorMessage})> Function()
  onRefreshOverview;

  /// 关闭当前明细抽屉
  final VoidCallback onClose;

  /// 创建估值明细抽屉状态
  @override
  State<_WealthAssetLotsSheet> createState() => _WealthAssetLotsSheetState();
}

/// 估值明细抽屉状态
class _WealthAssetLotsSheetState extends State<_WealthAssetLotsSheet> {
  final SheetScrollController _scrollController = SheetScrollController();
  late final WealthAssetLotsController _controller;
  bool _isRefreshingOverview = false;
  double? _snapshotTotal;

  /// 初始化估值明细控制器并从第 1 页加载
  @override
  void initState() {
    super.initState();
    _snapshotTotal = widget.snapshotTotal;
    _controller = WealthAssetLotsController(
      repository: widget.repository,
      userRepository: widget.userRepository,
      kind: widget.kind,
      owner: widget.owner,
      snapshotUpdated: widget.snapshotUpdated,
      sessionGeneration: widget.sessionGeneration,
    );
    unawaited(_controller.loadFirstPage());
  }

  /// 释放估值明细控制器
  @override
  void dispose() {
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// 构建固定标题下的分页估值明细
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Column(
          children: [
            AppCenteredBottomSheetHeader(
              title: widget.kind.title,
              onClose: widget.onClose,
              closeButtonBackground: colorScheme.surfaceContainerHighest,
            ),
            Expanded(
              child: SheetScrollable(
                controller: _scrollController,
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (context, child) {
                    final items = _controller.items;
                    final isStateOnly =
                        _controller.hasSessionInvalidated ||
                        (_controller.hasSnapshotMismatch && items.isEmpty) ||
                        (!_controller.isInitialLoading &&
                            (_controller.initialErrorMessage != null ||
                                items.isEmpty));

                    return RefreshIndicator(
                      onRefresh: _handleRefresh,
                      child: CustomScrollView(
                        controller: _scrollController,
                        primary: false,
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          if (!_controller.hasSessionInvalidated)
                            SliverToBoxAdapter(
                              child: _AssetLotsSummary(
                                totalValue: _snapshotTotal,
                                isTemple:
                                    widget.kind == WealthAssetKind.temples,
                              ),
                            ),
                          if (_controller.hasSessionInvalidated)
                            const AppLoadFailedSliver(
                              title: '登录状态已变更',
                              message: '请返回重新打开本人概览后查看明细',
                              icon: Icons.lock_outline_rounded,
                              actionLabel: null,
                            )
                          else if (_controller.hasSnapshotMismatch &&
                              items.isEmpty)
                            AppLoadFailedSliver(
                              title: '榜单快照已更新',
                              message: _isRefreshingOverview
                                  ? '正在获取最新概览和估值明细'
                                  : '请刷新概览以获取同一快照下的最新估值明细',
                              icon: Icons.update_rounded,
                              actionLabel: '刷新概览',
                              onActionPressed: _isRefreshingOverview
                                  ? null
                                  : _handleRefreshOverview,
                            )
                          else if (_controller.isInitialLoading)
                            const _AssetLotSkeletonSliver()
                          else if (_controller.initialErrorMessage != null)
                            AppLoadFailedSliver(
                              message: _controller.initialErrorMessage!,
                              onActionPressed: () =>
                                  unawaited(_controller.loadFirstPage()),
                            )
                          else if (items.isEmpty)
                            AppLoadFailedSliver(
                              title: widget.kind == WealthAssetKind.temples
                                  ? '暂无圣殿估值明细'
                                  : '暂无股票持仓明细',
                              message: '当前快照下没有可展示的明细记录',
                              icon: Icons.inventory_2_outlined,
                              actionLabel: null,
                            )
                          else ...[
                            if (_controller.hasSnapshotMismatch)
                              SliverToBoxAdapter(
                                child: _SnapshotMismatchBanner(
                                  isRefreshing: _isRefreshingOverview,
                                  onRefreshOverview: _handleRefreshOverview,
                                ),
                              ),
                            SliverList.builder(
                              itemCount: items.length,
                              itemBuilder: (context, index) {
                                final item = items[index];
                                if (index >=
                                        items.length -
                                            1 -
                                            _controller.itemPreloadThreshold &&
                                    _controller.canLoadMore &&
                                    !_controller.isLoadingMore &&
                                    _controller.loadMoreErrorMessage == null) {
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (mounted) {
                                      unawaited(_controller.loadNextPage());
                                    }
                                  });
                                }
                                return _AssetLotRow(
                                  kind: widget.kind,
                                  item: item,
                                );
                              },
                            ),
                            if (!_controller.hasSnapshotMismatch)
                              SliverToBoxAdapter(
                                child: PaginationFooter(
                                  isLoadingMore: _controller.isLoadingMore,
                                  hasLoadMoreError:
                                      _controller.loadMoreErrorMessage != null,
                                  canLoadMore: _controller.canLoadMore,
                                  completedLabel: '已展示全部估值明细',
                                  onRetry: () =>
                                      unawaited(_controller.loadNextPage()),
                                ),
                              ),
                          ],
                          if (!isStateOnly)
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 24),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 下拉刷新明细，遇到快照变化时引导刷新概览
  Future<void> _handleRefresh() async {
    // 概览刷新会重新加载明细，避免下拉取消该请求并提前报告成功
    if (_isRefreshingOverview) {
      return;
    }
    if (_controller.hasSnapshotMismatch) {
      await _handleRefreshOverview();
      return;
    }
    final ok = await _controller.refresh();
    if (!mounted || _isRefreshingOverview || ok) {
      return;
    }
    if (_controller.hasSnapshotMismatch) {
      AppToast.info(context, text: '榜单已更新，请刷新概览');
      return;
    }
    if (_controller.hasSessionInvalidated) {
      AppToast.info(context, text: '登录状态已变更');
      return;
    }
    AppToast.error(
      context,
      text: _controller.initialErrorMessage ?? '刷新失败，请稍后重试',
    );
  }

  /// 刷新本人概览并从第 1 页重新读取同一快照的明细
  Future<void> _handleRefreshOverview() async {
    if (_isRefreshingOverview) {
      return;
    }
    setState(() => _isRefreshingOverview = true);
    try {
      final result = await widget.onRefreshOverview();
      if (!mounted) {
        return;
      }
      final data = result.data;
      if (data == null ||
          data.sessionGeneration == null ||
          data.updated.isEmpty) {
        AppToast.error(context, text: result.errorMessage ?? '刷新概览失败');
        return;
      }
      // 总估值随概览快照一起替换，不与明细重新加载前的旧总额混用
      _snapshotTotal = widget.kind == WealthAssetKind.stocks
          ? data.player.stocks
          : data.player.temples;
      await _controller.applyNewSnapshot(
        owner: data.player.name,
        updated: data.updated,
        sessionGeneration: data.sessionGeneration!,
      );
      if (!mounted) {
        return;
      }
      if (_controller.hasSessionInvalidated) {
        AppToast.info(context, text: '登录状态已变更');
      } else if (_controller.hasSnapshotMismatch) {
        AppToast.info(context, text: '榜单已再次更新，请刷新概览');
      } else if (_controller.initialErrorMessage case final message?) {
        AppToast.error(context, text: message);
      } else if (!_controller.isInitialLoading) {
        AppToast.info(context, text: '已更新到最新快照');
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshingOverview = false);
      }
    }
  }
}
