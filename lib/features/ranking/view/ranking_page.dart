import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/widgets/page_section_sliver.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';
import 'package:magrail_app/features/oos/repository/tinygrail_oos_repository.dart';
import 'package:magrail_app/features/ranking/controller/temple_refine_preview_controller.dart';
import 'package:magrail_app/features/ranking/controller/wealth_ranking_controller.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';
import 'package:magrail_app/features/ranking/repository/ranking_repository.dart';
import 'package:magrail_app/features/ranking/view/temple_refine_ranking_page.dart';
import 'package:magrail_app/features/ranking/widgets/ranking_refine_hero.dart';
import 'package:magrail_app/features/ranking/widgets/ranking_wealth_preview_section.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_player_overview_sheet.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_ranking_tab_view.dart';
import 'package:magrail_app/features/temple/repository/temple_asset_magic_repository.dart';
import 'package:magrail_app/features/temple/repository/temple_repository.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

/// 排行榜一级页面
class RankingPage extends StatefulWidget {
  /// 创建排行榜一级页面
  ///
  /// [key] Flutter 组件标识
  /// [repository] 排行榜仓库
  /// [characterDetailRepository] 角色详情仓库
  /// [templeRepository] 圣殿仓库
  /// [magicRepository] 圣殿资产魔法道具仓库
  /// [oosRepository] Tinygrail OOS 仓库
  /// [userRepository] 用户仓库
  /// [bottomContentPadding] 滚动内容底部额外预留高度
  /// [scrollResetToken] 滚动位置重置信号
  /// [scrollToTopToken] 平滑滚动到顶部信号
  const RankingPage({
    super.key,
    required this.repository,
    required this.characterDetailRepository,
    required this.templeRepository,
    required this.magicRepository,
    required this.oosRepository,
    required this.userRepository,
    this.bottomContentPadding = 0,
    this.scrollResetToken = 0,
    this.scrollToTopToken = 0,
  });

  /// 排行榜仓库
  final RankingRepository repository;

  /// 角色详情仓库
  final CharacterDetailRepository characterDetailRepository;

  /// 圣殿仓库
  final TempleRepository templeRepository;

  /// 圣殿资产魔法道具仓库
  final TempleAssetMagicRepository magicRepository;

  /// Tinygrail OOS 仓库
  final TinygrailOosRepository oosRepository;

  /// 用户仓库
  final UserRepository userRepository;

  /// 滚动内容底部额外预留高度
  final double bottomContentPadding;

  /// 滚动位置重置信号
  final int scrollResetToken;

  /// 平滑滚动到顶部信号
  final int scrollToTopToken;

  /// 创建排行榜一级页面状态
  @override
  State<RankingPage> createState() => _RankingPageState();
}

/// 排行榜一级页面状态
class _RankingPageState extends State<RankingPage> {
  final ScrollController _scrollController = ScrollController();
  late final TempleRefinePreviewController _refinePreviewController;
  late final WealthRankingController _wealthController;

  /// 初始化精炼预览与财富榜控制器，并行发起首屏请求
  @override
  void initState() {
    super.initState();
    _refinePreviewController = TempleRefinePreviewController(
      repository: widget.repository,
    );
    _wealthController = WealthRankingController(
      repository: widget.repository,
      userRepository: widget.userRepository,
    );
    // 进入页面时并行发起精炼预览、资产榜与股息榜请求
    unawaited(_refinePreviewController.initialize());
    unawaited(_wealthController.loadBoard(WealthSortMode.assets));
    unawaited(_wealthController.loadBoard(WealthSortMode.dividend));
  }

  /// 响应平滑回顶信号
  ///
  /// [oldWidget] 更新前的组件配置
  @override
  void didUpdateWidget(covariant RankingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollToTopToken == widget.scrollToTopToken) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      final position = _scrollController.position;
      if (position.pixels <= position.minScrollExtent) {
        return;
      }
      _scrollController.animateTo(
        position.minScrollExtent,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// 释放页面与数据控制器
  @override
  void dispose() {
    _scrollController.dispose();
    _refinePreviewController.dispose();
    _wealthController.dispose();
    super.dispose();
  }

  /// 构建排行榜一级页面
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        ),
        child: RefreshIndicator(
          edgeOffset: MediaQuery.paddingOf(context).top,
          displacement: 40,
          onRefresh: _handleRefresh,
          child: CustomScrollView(
            key: PageStorageKey<String>(
              'ranking-home-${widget.scrollResetToken}',
            ),
            controller: _scrollController,
            primary: false,
            // 下拉通过越界通知触发刷新，避免 iOS 回弹将头图拉离屏幕顶部
            physics: const AlwaysScrollableScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: ListenableBuilder(
                  listenable: _refinePreviewController,
                  builder: (context, child) {
                    return RankingRefineHero(
                      items: _refinePreviewController.items,
                      isLoading: _refinePreviewController.isInitialLoading,
                      errorMessage:
                          _refinePreviewController.initialErrorMessage,
                      onRetry: () =>
                          unawaited(_refinePreviewController.refresh()),
                      onOpenFullRanking: _openRefineRankingPage,
                    );
                  },
                ),
              ),
              PageSectionSliver(
                title: '资产排行',
                topSpacing: 14,
                onHeaderTap: () =>
                    _openWealthBoardPage(WealthSortMode.assets, '资产排行'),
                child: ListenableBuilder(
                  listenable: _wealthController,
                  builder: (context, child) {
                    final snapshot = _wealthController.snapshotFor(
                      WealthSortMode.assets,
                    );
                    return RankingWealthPreviewSection(
                      sortMode: WealthSortMode.assets,
                      items: snapshot?.items ?? const [],
                      isLoading: _wealthController.isInitialLoadingFor(
                        WealthSortMode.assets,
                      ),
                      errorMessage: _wealthController.initialErrorMessageFor(
                        WealthSortMode.assets,
                      ),
                      onRetry: () => unawaited(
                        _wealthController.loadBoard(
                          WealthSortMode.assets,
                          forceRefresh: true,
                        ),
                      ),
                      onAvatarTap: (entry) => unawaited(
                        _openWealthOverviewSheet(
                          entry,
                          snapshot!,
                          WealthSortMode.assets,
                        ),
                      ),
                    );
                  },
                ),
              ),
              PageSectionSliver(
                title: '股息排行',
                topSpacing: 20,
                onHeaderTap: () =>
                    _openWealthBoardPage(WealthSortMode.dividend, '股息排行'),
                child: ListenableBuilder(
                  listenable: _wealthController,
                  builder: (context, child) {
                    final snapshot = _wealthController.snapshotFor(
                      WealthSortMode.dividend,
                    );
                    return RankingWealthPreviewSection(
                      sortMode: WealthSortMode.dividend,
                      items: snapshot?.items ?? const [],
                      isLoading: _wealthController.isInitialLoadingFor(
                        WealthSortMode.dividend,
                      ),
                      errorMessage: _wealthController.initialErrorMessageFor(
                        WealthSortMode.dividend,
                      ),
                      onRetry: () => unawaited(
                        _wealthController.loadBoard(
                          WealthSortMode.dividend,
                          forceRefresh: true,
                        ),
                      ),
                      onAvatarTap: (entry) => unawaited(
                        _openWealthOverviewSheet(
                          entry,
                          snapshot!,
                          WealthSortMode.dividend,
                        ),
                      ),
                    );
                  },
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height:
                      24 +
                      widget.bottomContentPadding +
                      MediaQuery.paddingOf(context).bottom,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 并行刷新精炼预览、资产榜与股息榜，汇总失败信息后提示
  Future<void> _handleRefresh() async {
    final errors = await Future.wait<String?>([
      _refinePreviewController.refresh(),
      _wealthController.loadBoard(WealthSortMode.assets, forceRefresh: true),
      _wealthController.loadBoard(WealthSortMode.dividend, forceRefresh: true),
    ]);
    if (!mounted) {
      return;
    }
    final messages = errors
        .whereType<String>()
        .where((message) => message.trim().isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (messages.isEmpty) {
      return;
    }
    AppToast.error(
      context,
      text: messages.length == 1 ? messages.first : '部分排行榜刷新失败，请稍后重试',
    );
  }

  /// 打开完整精炼排行二级页面
  void _openRefineRankingPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => TempleRefineRankingPage(
          repository: widget.repository,
          characterDetailRepository: widget.characterDetailRepository,
          templeRepository: widget.templeRepository,
          magicRepository: widget.magicRepository,
          oosRepository: widget.oosRepository,
          userRepository: widget.userRepository,
        ),
      ),
    );
  }

  /// 使用预览条目所属快照打开共用玩家详情抽屉
  ///
  /// [entry] 点击头像对应的玩家条目
  /// [snapshot] 条目所属榜单快照
  /// [sortMode] 来源榜单及抽屉默认分类
  Future<void> _openWealthOverviewSheet(
    WealthPlayerEntry entry,
    WealthBoardSnapshot snapshot,
    WealthSortMode sortMode,
  ) {
    return showWealthPlayerOverviewSheet(
      context,
      initialData: _wealthController.buildOverviewForEntry(
        entry,
        snapshot,
        sortMode,
      ),
      initialSortMode: sortMode,
      repository: widget.repository,
      userRepository: widget.userRepository,
      onRefreshOverview: () =>
          _wealthController.refreshOwnOverview(sort: sortMode),
    );
  }

  /// 打开完整资产或股息排行二级页面，与一级页共用控制器
  ///
  /// [sortMode] 目标榜单
  /// [title] 页面顶部标题
  void _openWealthBoardPage(WealthSortMode sortMode, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => WealthRankingTabView(
          sortMode: sortMode,
          title: title,
          controller: _wealthController,
          repository: widget.repository,
          userRepository: widget.userRepository,
        ),
      ),
    );
  }
}
