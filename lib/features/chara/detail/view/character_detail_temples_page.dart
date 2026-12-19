import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/core/widgets/paged_sliver_state.dart';
import 'package:magrail_app/core/widgets/secondary_page_sliver_app_bar.dart';
import 'package:magrail_app/features/chara/detail/character_detail_navigation.dart';
import 'package:magrail_app/features/chara/detail/controller/character_detail_collections_controller.dart';
import 'package:magrail_app/features/chara/detail/controller/character_detail_temples_page_controller.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_temple_item.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_temple_sort.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';
import 'package:magrail_app/features/chara/detail/widgets/character_detail_collections_grid.dart';
import 'package:magrail_app/features/chara/search/widgets/character_search_input_bar.dart';
import 'package:magrail_app/features/oos/repository/tinygrail_oos_repository.dart';
import 'package:magrail_app/features/temple/model/temple_asset_dialog_source.dart';
import 'package:magrail_app/features/temple/repository/temple_asset_magic_repository.dart';
import 'package:magrail_app/features/temple/repository/temple_repository.dart';
import 'package:magrail_app/features/temple/widgets/temple_asset_dialog.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';
import 'package:magrail_app/shared/widgets/horizontal_filter_bar.dart';

/// 角色固定资产二级页面
class CharacterDetailTemplesPage extends StatefulWidget {
  /// 创建角色固定资产二级页面
  ///
  /// [key] Flutter 组件标识
  /// [characterId] 角色 ID
  /// [characterName] 角色名称
  /// [avatarUrl] 角色头像地址
  /// [repository] 角色详情仓库
  /// [templeRepository] 圣殿仓库
  /// [magicRepository] 圣殿资产魔法道具仓库
  /// [oosRepository] Tinygrail OOS 仓库
  /// [userRepository] 用户仓库
  /// [collectionsController] 一级页面共享的公开展示区控制器
  /// [currentUserName] 当前登录用户名
  const CharacterDetailTemplesPage({
    super.key,
    required this.characterId,
    required this.characterName,
    required this.avatarUrl,
    required this.repository,
    required this.templeRepository,
    required this.magicRepository,
    required this.oosRepository,
    required this.userRepository,
    this.collectionsController,
    this.currentUserName = '',
  });

  /// 角色 ID
  final int characterId;

  /// 角色名称
  final String characterName;

  /// 角色头像地址
  final String avatarUrl;

  /// 角色详情仓库
  final CharacterDetailRepository repository;

  /// 圣殿仓库
  final TempleRepository templeRepository;

  /// 圣殿资产魔法道具仓库
  final TempleAssetMagicRepository magicRepository;

  /// Tinygrail OOS 仓库
  final TinygrailOosRepository oosRepository;

  /// 用户仓库
  final UserRepository userRepository;

  /// 一级页面共享的公开展示区控制器
  final CharacterDetailCollectionsController? collectionsController;

  /// 当前登录用户名
  final String currentUserName;

  /// 创建角色固定资产二级页面状态
  @override
  State<CharacterDetailTemplesPage> createState() =>
      _CharacterDetailTemplesPageState();
}

/// 角色固定资产二级页面状态
class _CharacterDetailTemplesPageState
    extends State<CharacterDetailTemplesPage> {
  late final CharacterDetailTemplesPageController _controller;
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();

  /// 初始化角色固定资产二级页面状态
  @override
  void initState() {
    super.initState();
    _controller = CharacterDetailTemplesPageController(
      collectionsController: widget.collectionsController,
    );
  }

  /// 释放角色固定资产二级页面状态
  @override
  void dispose() {
    _searchController.dispose();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 构建角色固定资产二级页面
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final safePadding = MediaQuery.paddingOf(context);
    final bottomContentPadding =
        CharacterSearchInputBar.height + 48 + safePadding.bottom;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              return CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SecondaryPageSliverAppBar(
                    title: _title,
                    bottom: _buildSortToolbar(),
                  ),
                  if (_controller.items.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.only(bottom: bottomContentPadding),
                      sliver: _controller.isSearching
                          ? const PagedSliverState(
                              title: '未找到圣殿',
                              message: '没有符合搜索条件的圣殿',
                              icon: Icons.search_off_rounded,
                            )
                          : const PagedSliverState(
                              title: '暂无圣殿',
                              message: '当前角色没有可展示的圣殿',
                              icon: Icons.account_balance_outlined,
                            ),
                    )
                  else ...[
                    CharacterDetailTempleGrid(
                      items: _controller.items,
                      sort: _controller.sort,
                      fallbackCharacterName: widget.characterName,
                      onCharacterTap: _openCharacter,
                      onOwnerTap: _openOwner,
                      onAssetTap: _openTempleAssetCard,
                      onLinkedAssetTap: _openLinkedTempleAssetCard,
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(height: bottomContentPadding),
                    ),
                  ],
                ],
              );
            },
          ),
          Positioned(
            left: safePadding.left + 20,
            right: safePadding.right + 20,
            bottom: safePadding.bottom + 14,
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchController,
              builder: (context, input, _) => CharacterSearchInputBar(
                controller: _searchController,
                placeholder: '搜索用户昵称或用户名',
                onChanged: _searchOwners,
                onClear: input.text.isEmpty ? null : _clearSearch,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建排序栏，在当前字段旁显示升降序方向
  PreferredSizeWidget _buildSortToolbar() {
    final directionIcon = _controller.isAscending
        ? LucideIcons.chevronUp
        : LucideIcons.chevronDown;
    return HorizontalFilterBar(
      children: [
        for (final sort in CharacterDetailTempleSort.values)
          HorizontalFilterChip(
            label: sort.label,
            isSelected: sort == _controller.sort,
            trailingIcon: sort == _controller.sort ? directionIcon : null,
            onPressed: () => _selectSort(sort),
          ),
      ],
    );
  }

  /// 更新排序并回到列表顶部
  ///
  /// [sort] 用户选中的排序字段
  void _selectSort(CharacterDetailTempleSort sort) {
    _scrollToTop();
    _controller.selectSort(sort);
  }

  /// 按圣殿拥有者筛选并回到列表顶部
  ///
  /// [keyword] 搜索框输入的昵称或用户名
  void _searchOwners(String keyword) {
    _scrollToTop();
    _controller.searchOwners(keyword);
  }

  /// 清空关键词并恢复完整的圣殿列表
  void _clearSearch() {
    _searchController.clear();
    _searchOwners('');
  }

  /// 回到圣殿列表顶部
  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  /// 页面标题
  String get _title {
    final name = TinygrailFormatters.decodeHtmlEntities(
      widget.characterName,
    ).trim();
    return name.isEmpty ? '角色圣殿' : '$name的圣殿';
  }

  /// 打开固定资产角色详情
  ///
  /// [item] 角色详情圣殿条目
  void _openCharacter(CharacterDetailTempleItem item) {
    if (item.characterId <= 0 || item.characterId == widget.characterId) {
      return;
    }

    openCharacterDetail(
      context,
      characterId: item.characterId,
      name: _routeCharacterName(item),
    );
  }

  /// 打开固定资产拥有者详情
  ///
  /// [item] 角色详情圣殿条目
  void _openOwner(CharacterDetailTempleItem item) {
    final username = item.ownerName.trim();
    if (username.isEmpty) {
      return;
    }

    context.pushNamed('userDetail', queryParameters: {'username': username});
  }

  /// 打开圣殿资产卡片弹窗
  ///
  /// [item] 角色详情圣殿条目
  void _openTempleAssetCard(CharacterDetailTempleItem item) {
    unawaited(
      showTempleAssetCardDialogFromSource(
        context,
        source: _sourceForTemple(item),
        characterRepository: widget.repository,
        templeRepository: widget.templeRepository,
        magicRepository: widget.magicRepository,
        oosRepository: widget.oosRepository,
        userRepository: widget.userRepository,
        currentUserName: widget.currentUserName,
      ),
    );
  }

  /// 打开 LINK 圣殿资产卡片弹窗
  ///
  /// [ownerItem] 提供拥有者字段的角色圣殿条目
  /// [linkedItem] 提供角色字段的 LINK 圣殿条目
  void _openLinkedTempleAssetCard(
    CharacterDetailTempleItem ownerItem,
    CharacterDetailTempleItem linkedItem,
  ) {
    unawaited(
      showTempleAssetCardDialogFromSource(
        context,
        source: _sourceForTemple(
          ownerItem,
          characterId: linkedItem.characterId,
        ),
        characterRepository: widget.repository,
        templeRepository: widget.templeRepository,
        magicRepository: widget.magicRepository,
        oosRepository: widget.oosRepository,
        userRepository: widget.userRepository,
        currentUserName: widget.currentUserName,
      ),
    );
  }

  /// 创建圣殿资产弹窗入口数据
  ///
  /// [item] 角色详情圣殿条目
  /// [characterId] 覆盖打开的角色 ID
  TempleAssetDialogSource _sourceForTemple(
    CharacterDetailTempleItem item, {
    int? characterId,
  }) {
    final resolvedCharacterId =
        characterId ??
        (item.characterId > 0 ? item.characterId : widget.characterId);

    return TempleAssetDialogSource(
      ownerName: item.ownerName,
      ownerNickname: item.ownerNickname,
      characterId: resolvedCharacterId,
    );
  }

  /// 获取角色跳转名称
  ///
  /// [item] 角色详情圣殿条目
  String? _routeCharacterName(CharacterDetailTempleItem item) {
    final name = item.characterName.trim();
    if (name.isNotEmpty) {
      return name;
    }

    if (item.characterId == widget.characterId) {
      final currentName = widget.characterName.trim();
      return currentName.isEmpty ? null : currentName;
    }

    return null;
  }
}
