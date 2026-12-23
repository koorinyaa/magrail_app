import 'dart:async';

import 'package:flutter/material.dart';
import 'package:magrail_app/core/widgets/paged_sliver_state.dart';
import 'package:magrail_app/core/widgets/tinygrail_paged_sliver_page.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';
import 'package:magrail_app/features/oos/repository/tinygrail_oos_repository.dart';
import 'package:magrail_app/features/ranking/controller/ranking_controller.dart';
import 'package:magrail_app/features/ranking/model/ranking_entry.dart';
import 'package:magrail_app/features/ranking/repository/ranking_repository.dart';
import 'package:magrail_app/features/ranking/widgets/temple_refine_ranking_sliver_grid.dart';
import 'package:magrail_app/features/temple/model/temple_asset_dialog_source.dart';
import 'package:magrail_app/features/temple/repository/temple_asset_magic_repository.dart';
import 'package:magrail_app/features/temple/repository/temple_repository.dart';
import 'package:magrail_app/features/temple/widgets/temple_asset_dialog.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

/// 完整精炼排行二级页面
///
/// 独立创建每页 20 条的分页控制器，与一级页预览数据隔离
class TempleRefineRankingPage extends StatefulWidget {
  /// 创建完整精炼排行二级页面
  ///
  /// [key] Flutter 组件标识
  /// [repository] 排行榜仓库
  /// [characterDetailRepository] 角色详情仓库
  /// [templeRepository] 圣殿仓库
  /// [magicRepository] 圣殿资产魔法道具仓库
  /// [oosRepository] Tinygrail OOS 仓库
  /// [userRepository] 用户仓库
  const TempleRefineRankingPage({
    super.key,
    required this.repository,
    required this.characterDetailRepository,
    required this.templeRepository,
    required this.magicRepository,
    required this.oosRepository,
    required this.userRepository,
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

  /// 创建完整精炼排行二级页面状态
  @override
  State<TempleRefineRankingPage> createState() =>
      _TempleRefineRankingPageState();
}

/// 完整精炼排行二级页面状态
class _TempleRefineRankingPageState extends State<TempleRefineRankingPage> {
  late final TempleRefineRankingController _controller;

  /// 初始化独立的精炼排行分页控制器
  @override
  void initState() {
    super.initState();
    _controller = TempleRefineRankingController(repository: widget.repository)
      ..initialize();
  }

  /// 释放精炼排行分页控制器
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 构建完整精炼排行二级页面
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return TinygrailPagedSliverPage<
      TempleRefineRankingEntry,
      TempleRefineRankingEntry
    >(
      controller: _controller,
      title: '精炼排行',
      loadingSliver: const TempleRefineRankingSkeletonGrid(),
      emptySliverBuilder: (context, controller) {
        return const PagedSliverState(
          title: '暂无精炼排行',
          message: '当前没有可展示的精炼排行',
          icon: Icons.auto_awesome_outlined,
        );
      },
      contentSliversBuilder: (context, items, onItemBuilt) {
        return [
          TempleRefineRankingSliverGrid(
            items: items,
            onItemBuilt: onItemBuilt,
            onAssetTap: _openTempleAssetDialog,
          ),
        ];
      },
      completedLabel: '没有更多精炼排行了',
    );
  }

  /// 打开精炼排行圣殿资产弹窗
  ///
  /// [item] 精炼排行条目
  void _openTempleAssetDialog(TempleRefineRankingEntry item) {
    final currentUserName =
        widget.userRepository.readCachedCurrentUserAssets()?.name ?? '';

    unawaited(
      showTempleAssetCardDialogFromSource(
        context,
        source: TempleAssetDialogSource(
          ownerName: item.name,
          ownerNickname: item.displayNickname,
          characterId: item.characterId,
        ),
        characterRepository: widget.characterDetailRepository,
        templeRepository: widget.templeRepository,
        magicRepository: widget.magicRepository,
        oosRepository: widget.oosRepository,
        userRepository: widget.userRepository,
        currentUserName: currentUserName,
      ),
    );
  }
}
