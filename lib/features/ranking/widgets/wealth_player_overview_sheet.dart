import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/features/ranking/controller/wealth_ranking_controller.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';
import 'package:magrail_app/features/ranking/repository/ranking_repository.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_asset_lots_sheet.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_player_frozen_funds_sheet.dart';
import 'package:magrail_app/features/ranking/widgets/wealth_ranking_format.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet_header.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

part 'wealth_player_overview_sections.dart';
part 'wealth_player_overview_panels.dart';

/// 打开玩家总资产与周股息概览共用抽屉
///
/// [context] 当前组件树上下文
/// [initialData] 打开时绑定的单一快照概览数据
/// [initialSortMode] 打开抽屉时选中的资产或股息分类
/// [repository] 排行榜仓库
/// [userRepository] 用户仓库
/// [onRefreshOverview] 本人概览刷新回调，返回新快照或错误提示
Future<void> showWealthPlayerOverviewSheet(
  BuildContext context, {
  required WealthOverviewData initialData,
  required WealthSortMode initialSortMode,
  required RankingRepository repository,
  required UserRepository userRepository,
  required Future<({WealthOverviewData? data, String? errorMessage})> Function()
  onRefreshOverview,
}) {
  return showAppBottomSheet<void>(
    context,
    // 使用路由限定的完整高度，分类切换只改变正文的滚动范围
    builder: (sheetContext) => SizedBox.expand(
      child: _WealthPlayerOverviewSheet(
        initialData: initialData,
        initialSortMode: initialSortMode,
        repository: repository,
        userRepository: userRepository,
        onRefreshOverview: onRefreshOverview,
        onClose: () => Navigator.of(sheetContext).pop(),
      ),
    ),
  );
}

/// 玩家总资产与周股息概览抽屉
class _WealthPlayerOverviewSheet extends StatefulWidget {
  /// 创建玩家概览抽屉
  ///
  /// [initialData] 初始快照数据
  /// [initialSortMode] 打开抽屉时选中的资产或股息分类
  /// [repository] 排行榜仓库
  /// [userRepository] 用户仓库
  /// [onRefreshOverview] 本人概览刷新回调
  /// [onClose] 关闭抽屉回调
  const _WealthPlayerOverviewSheet({
    required this.initialData,
    required this.initialSortMode,
    required this.repository,
    required this.userRepository,
    required this.onRefreshOverview,
    required this.onClose,
  });

  /// 初始快照数据
  final WealthOverviewData initialData;

  /// 打开抽屉时选中的资产或股息分类
  final WealthSortMode initialSortMode;

  /// 排行榜仓库
  final RankingRepository repository;

  /// 用户仓库
  final UserRepository userRepository;

  /// 本人概览刷新回调
  final Future<({WealthOverviewData? data, String? errorMessage})> Function()
  onRefreshOverview;

  /// 关闭抽屉回调
  final VoidCallback onClose;

  /// 创建玩家概览抽屉状态
  @override
  State<_WealthPlayerOverviewSheet> createState() =>
      _WealthPlayerOverviewSheetState();
}

/// 玩家概览抽屉状态
class _WealthPlayerOverviewSheetState
    extends State<_WealthPlayerOverviewSheet> {
  final SheetScrollController _scrollController = SheetScrollController();
  WealthOverviewData? _data;
  late WealthSortMode _selectedSortMode;
  bool _isRefreshing = false;
  bool _showFullNumbers = false;

  /// 初始化抽屉状态并监听会话边界
  @override
  void initState() {
    super.initState();
    _data = widget.initialData;
    _selectedSortMode = widget.initialSortMode;
    widget.userRepository.currentUserSessionChanges.addListener(
      _handleSessionChange,
    );
    if (_data?.isSelf == true && !_isCurrentOwner(_data)) {
      _data = null;
    }
  }

  /// 释放滚动控制器与会话监听
  @override
  void dispose() {
    widget.userRepository.currentUserSessionChanges.removeListener(
      _handleSessionChange,
    );
    _scrollController.dispose();
    super.dispose();
  }

  /// 会话变更时立即隐藏本人专属字段
  void _handleSessionChange() {
    if (!mounted || _data?.isSelf != true || _isCurrentOwner(_data)) {
      return;
    }
    setState(() {
      _data = null;
    });
  }

  /// 核对本人概览仍属于当前登录会话
  ///
  /// [data] 当前抽屉或新返回的概览数据，可为空
  bool _isCurrentOwner(WealthOverviewData? data) {
    final generation = data?.sessionGeneration;
    return data?.isSelf == true &&
        generation != null &&
        widget.userRepository.isCurrentUserSessionGenerationCurrent(generation);
  }

  /// 切换当前快照的展示分类并回到内容顶部
  ///
  /// [index] 资产或股息分类在切换器中的位置
  void _handleSortModeSelected(int index) {
    final nextMode = WealthSortMode.values[index];
    if (_selectedSortMode == nextMode) return;
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.position.minScrollExtent);
    }
    setState(() => _selectedSortMode = nextMode);
  }

  /// 切换概览金额格式，资产与股息共用本次打开时的显示状态
  void _toggleNumberDisplayMode() {
    setState(() => _showFullNumbers = !_showFullNumbers);
  }

  /// 刷新本人概览并同步抽屉内显示的单一快照
  Future<({WealthOverviewData? data, String? errorMessage})>
  _refreshOverview() async {
    final current = _data;
    if (!_isCurrentOwner(current)) {
      return (data: null, errorMessage: '登录状态已变更，请重新打开概览');
    }
    if (_isRefreshing) {
      return (data: null, errorMessage: null);
    }
    setState(() => _isRefreshing = true);
    try {
      final result = await widget.onRefreshOverview();
      if (!mounted) {
        return result;
      }
      final next = result.data;
      if (next != null) {
        if (!_isCurrentOwner(next) ||
            current?.sessionGeneration != next.sessionGeneration ||
            current?.player.name.trim() != next.player.name.trim()) {
          return (data: null, errorMessage: '登录状态已变更，请重新打开概览');
        }
        setState(() {
          _data = next;
        });
      }
      return result;
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  /// 构建玩家概览抽屉
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final actionButtonBg = colorScheme.surfaceContainerHighest;
    final data = _data;
    if (data == null) {
      return Material(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: AppCenteredBottomSheetHeader(
            title: '登录状态已变更',
            subtitle: '请重新打开个人概览',
            onClose: widget.onClose,
            closeButtonBackground: actionButtonBg,
          ),
        ),
      );
    }
    final player = data.player;
    final username = player.name.trim();
    final isCurrentOwner = _isCurrentOwner(data);
    final canOpenLots = isCurrentOwner && data.updated.trim().isNotEmpty;
    final selectedIndex = _selectedSortMode == WealthSortMode.dividend ? 1 : 0;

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
              title: player.displayName,
              subtitle: username.isEmpty ? null : '@$username',
              onClose: widget.onClose,
              closeButtonBackground: actionButtonBg,
            ),
            Padding(
              padding: AppSafeAreaInsets.fromLTRB(
                context,
                left: 16,
                top: 4,
                right: 16,
                bottom: 12,
              ),
              child: GlassSegmentedControl(
                segments: const [
                  GlassSegment(label: '资产'),
                  GlassSegment(label: '股息'),
                ],
                selectedIndex: selectedIndex,
                onSegmentSelected: _handleSortModeSelected,
                useOwnLayer: true,
                quality: GlassQuality.minimal,
                height:
                    MediaQuery.textScalerOf(
                      context,
                    ).scale(14).clamp(20, double.infinity) +
                    24,
                backgroundColor: colorScheme.surfaceContainerHigh,
              ),
            ),
            Expanded(
              child: SheetScrollable(
                controller: _scrollController,
                child: ListView(
                  controller: _scrollController,
                  padding: AppSafeAreaInsets.fromLTRB(
                    context,
                    left: 16,
                    top: 0,
                    right: 16,
                    bottom: 16,
                  ),
                  children: [
                    if (_selectedSortMode == WealthSortMode.assets)
                      _AssetsPanel(
                        player: player,
                        showFullNumbers: _showFullNumbers,
                        onToggleNumbers: _toggleNumberDisplayMode,
                        isSelf: isCurrentOwner,
                        canOpenLots: canOpenLots,
                        onOpenFrozen: _openFrozenFunds,
                        onOpenLots: _openAssetLots,
                      )
                    else
                      _DividendPanel(
                        player: player,
                        showFullNumbers: _showFullNumbers,
                        onToggleNumbers: _toggleNumberDisplayMode,
                      ),
                  ],
                ),
              ),
            ),
            if (username.isNotEmpty)
              Padding(
                padding: AppSafeAreaInsets.fromLTRB(
                  context,
                  left: 16,
                  top: 10,
                  right: 16,
                  bottom: 12,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _openUserProfile(username),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text('查看用户主页'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 打开当前本人快照中的冻结资金来源
  void _openFrozenFunds() {
    final data = _data;
    if (data == null || !_isCurrentOwner(data)) {
      AppToast.info(context, text: '登录状态已变更，请重新打开概览');
      return;
    }
    unawaited(
      showWealthFrozenFundsSheet(
        context,
        data: data,
        userRepository: widget.userRepository,
      ),
    );
  }

  /// 打开估值明细抽屉，关闭后保留概览分类和榜单状态
  ///
  /// [kind] 明细类型
  void _openAssetLots(WealthAssetKind kind) {
    final data = _data;
    final generation = data?.sessionGeneration;
    if (data == null || generation == null || !_isCurrentOwner(data)) {
      AppToast.info(context, text: '登录状态已变更，请重新打开概览');
      return;
    }

    unawaited(
      showWealthAssetLotsSheet(
        context,
        repository: widget.repository,
        userRepository: widget.userRepository,
        kind: kind,
        owner: data.player.name,
        snapshotUpdated: data.updated,
        snapshotTotal: kind == WealthAssetKind.stocks
            ? data.player.stocks
            : data.player.temples,
        sessionGeneration: generation,
        onRefreshOverview: _refreshOverview,
      ),
    );
  }

  /// 打开玩家现有用户主页
  ///
  /// [username] 玩家账号名
  void _openUserProfile(String username) {
    final trimmed = username.trim();
    if (trimmed.isEmpty) {
      return;
    }
    context.pushNamed('userDetail', queryParameters: {'username': trimmed});
  }
}
