import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:magrail_app/core/controller/tinygrail_paged_list_controller.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/core/widgets/paged_sliver_state.dart';
import 'package:magrail_app/core/widgets/pagination_footer_sliver.dart';
import 'package:magrail_app/features/bot/repository/bot_repository.dart';
import 'package:magrail_app/features/chara/detail/controller/character_detail_hidden_users_controller.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_board_member.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';
import 'package:magrail_app/features/chara/detail/widgets/character_detail_board_sliver_list.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet_header.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

/// 已上市角色的已隐藏用户抽屉
class CharacterDetailHiddenUsersSheet extends StatefulWidget {
  /// 创建已隐藏用户抽屉
  ///
  /// [key] Flutter 组件标识
  /// [repository] 角色详情仓库
  /// [characterId] 查询名单和用户持股的角色 ID
  /// [totalShares] 用于显示持股比例的流通股数
  /// [onMemberTap] 打开用户详情的回调
  const CharacterDetailHiddenUsersSheet({
    super.key,
    required this.repository,
    required this.characterId,
    required this.totalShares,
    required this.onMemberTap,
  });

  /// 角色详情仓库
  final CharacterDetailRepository repository;

  /// 当前角色 ID
  final int characterId;

  /// 当前角色流通股数
  final int totalShares;

  /// 打开用户详情的回调
  final ValueChanged<CharacterDetailBoardMember> onMemberTap;

  /// 创建抽屉状态
  @override
  State<CharacterDetailHiddenUsersSheet> createState() =>
      _CharacterDetailHiddenUsersSheetState();
}

/// 管理抽屉内的分页和持股查询
class _CharacterDetailHiddenUsersSheetState
    extends State<CharacterDetailHiddenUsersSheet> {
  final _cancelToken = CancelToken();
  final _scrollController = SheetScrollController();
  late final CharacterDetailHiddenUsersController _controller;

  /// 打开抽屉时加载第一页
  @override
  void initState() {
    super.initState();
    _controller = CharacterDetailHiddenUsersController(
      repository: widget.repository,
      characterId: widget.characterId,
      cancelToken: _cancelToken,
    )..initialize();
  }

  /// 关闭抽屉时取消尚未结束的名单和持股查询
  @override
  void dispose() {
    _cancelToken.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 构建已隐藏用户抽屉
  ///
  /// [context] 抽屉内部的组件树上下文
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height,
        width: double.infinity,
        child: Column(
          children: [
            AppCenteredBottomSheetHeader(
              title: '已隐藏用户',
              onClose: () => Navigator.of(context).pop(),
              closeButtonBackground: colors.surfaceContainerHighest,
              dividerColor: colors.outlineVariant,
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _controller,
                builder: (context, _) => SheetScrollable(
                  controller: _scrollController,
                  child: CustomScrollView(
                    controller: _scrollController,
                    slivers: [
                      ..._buildListSlivers(),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 12 + MediaQuery.paddingOf(context).bottom,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建列表的首屏、分页、空名单和失败状态
  List<Widget> _buildListSlivers() {
    if (_controller.isInitialLoading) {
      return [
        const CharacterDetailBoardSkeletonSliverList(showBoardDetails: false),
      ];
    }
    if (_controller.initialError case final error?) {
      final source = error is TinygrailPagedListException
          ? error.source
          : error;
      return [
        AppLoadFailedSliver(
          message: source is BotApiException && source.statusCode == 503
              ? '已隐藏用户名单暂不可用，请稍后重试'
              : '获取已隐藏用户名单失败，请重试',
          onActionPressed: _controller.refresh,
        ),
      ];
    }

    final items = _controller.items;
    if (items.isEmpty) {
      return const [
        PagedSliverState(
          title: '暂无已隐藏用户',
          message: '当前没有可展示的已隐藏用户',
          icon: Icons.groups_2_outlined,
        ),
      ];
    }

    // 名单在翻页时可能更新，按用户 ID 去重，避免重复展示
    final visibleItems = <int, CharacterDetailBoardMember>{
      for (final item in items) item.id: item,
    }.values.toList(growable: false);
    final duplicateCount = items.length - visibleItems.length;
    return [
      CharacterDetailBoardSliverList(
        items: visibleItems,
        totalShares: widget.totalShares,
        showSerialNumber: false,
        onItemBuilt: (index) {
          if (_controller.loadMoreError == null) {
            // 换算为去重前的下标，让预加载按可见列表的剩余条目触发
            _controller.handleItemBuilt(index + duplicateCount);
          }
        },
        onMemberTap: widget.onMemberTap,
        onRevealStock: _revealMemberStock,
      ),
      PaginationFooterSliver(
        isLoadingMore: _controller.isLoadingMore,
        hasLoadMoreError: _controller.loadMoreError != null,
        canLoadMore: _controller.canLoadMore,
        completedLabel: '没有更多已隐藏用户了',
        onRetry: _controller.loadNextPage,
      ),
    ];
  }

  /// 点击后查询该用户在当前角色上的总持股
  ///
  /// [member] 名单中的用户
  Future<int?> _revealMemberStock(CharacterDetailBoardMember member) {
    return widget.repository.fetchUserCharacterHoldingTotal(
      widget.characterId,
      member.name,
      cancelToken: _cancelToken,
    );
  }
}
