part of 'bot_lookup_service.dart';

/// 目标角色默认列表、关键词搜索和候选资产查询
extension BotLookupServiceTargetQueries on BotLookupService {
  /// 按历史中的角色 ID 重新核对上市状态与对应持股
  ///
  /// [characterIds] Bot 服务器返回的最近使用角色 ID，最多 20 项
  /// [forFisheye] 是否读取幻想乡可用活股，其余情况读取本人持股
  Future<Map<int, BotCharacterLookup>> fetchRecentTargetDetails(
    Iterable<int> characterIds, {
    required bool forFisheye,
  }) {
    return _fetchCharacterStateBatch(
      _requireBinding(),
      characterIds.toList(),
      includeHoldings: !forFisheye,
      forFisheye: forFisheye,
    );
  }

  /// 分页读取默认目标角色，沿用本人角色或幻想乡角色池的接口顺序
  ///
  /// [page] 页码，从 1 开始
  /// [forFisheye] 是否读取幻想乡角色池及其持股数量
  /// [includeHoldings] 默认列表是否附带本人持股和固定资产上限
  Future<({List<BotCharacterLookup> items, bool hasMore})>
  fetchTargetCharacterPage({
    required int page,
    required bool forFisheye,
    bool includeHoldings = false,
  }) async {
    final binding = _requireBinding();
    final result = await userRepository.fetchUserCharacterPage(
      username: forFisheye
          ? characterPoolGensokyoUsername
          : binding.session.username,
      page: page,
      pageSize: BotLookupService._batchSize,
    );
    _assertBindingStillCurrent(binding);
    final hasMore = page < result.totalPages;
    if (hasMore && result.currentPage != page) {
      throw const FormatException('目标角色列表页码无效');
    }
    final showHoldings = includeHoldings && !forFisheye;
    return (
      items: [
        for (final item in result.items)
          if (item.characterId > 0)
            BotCharacterLookup(
              characterId: item.characterId,
              name: item.name,
              avatarUrl: _normalizeIcon(item.icon),
              state: BotCharacterState.trade,
              level: item.level,
              zeroCount: item.zeroCount,
              userTotal: showHoldings ? item.userTotal : null,
              userAmount: showHoldings ? item.userAmount : null,
              sacrifices: showHoldings ? item.sacrifices : null,
              gensokyoAmount: forFisheye ? item.state : null,
            ),
      ],
      hasMore: hasMore,
    );
  }

  /// 批量补充目标候选的本人圣殿资料，失败时由调用方重试
  ///
  /// [items] 当前展示批次的候选角色，最多 24 项
  Future<void> fetchTargetCandidateTemples(
    List<BotCharacterLookup> items,
  ) async {
    final binding = _requireBinding();
    final ids = items.map((item) => item.characterId).toSet();
    if (items.length > BotLookupService._batchSize ||
        ids.any((id) => id <= 0)) {
      throw const FormatException('候选角色范围无效');
    }
    if (items.isEmpty) {
      return;
    }

    // 查询成功但未返回该角色的圣殿时，也会缓存空结果
    await fetchTemplesByIds(
      ids.where((id) => !hasTempleCache(id) || isTempleFailed(id)),
      forceRefresh: true,
    );
    _assertBindingStillCurrent(binding);
    if (ids.any(isTempleFailed)) {
      throw StateError('候选圣殿资料暂时无法读取');
    }
  }

  /// 搜索已上市目标角色，不对同批搜索结果重复请求 chara/list
  ///
  /// [keyword] 搜索关键词或角色 ID
  /// [forFisheye] 为鲤鱼之眼搜索时补充幻想乡活股，完整查询后无记录则显示 0 股
  /// [includeHoldings] 是否保留搜索接口返回的本人持股数据
  Future<List<BotCharacterLookup>> searchListedCharacters(
    String keyword, {
    bool forFisheye = false,
    bool includeHoldings = false,
  }) async {
    final binding = _requireBinding();
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) {
      return const [];
    }
    final items = await characterRepository.searchCharacters(trimmed);
    _assertBindingStillCurrent(binding);
    if (items.isEmpty) {
      return const [];
    }

    if (!forFisheye) {
      return [
        for (final item in items)
          BotCharacterLookup(
            characterId: item.characterId,
            name: item.name,
            avatarUrl: _normalizeIcon(item.icon),
            state: BotCharacterState.trade,
            level: item.level,
            zeroCount: item.zeroCount,
            userTotal: includeHoldings ? item.reportedUserTotal : null,
            userAmount: includeHoldings ? item.reportedUserAmount : null,
            sacrifices: includeHoldings ? item.reportedSacrifices : null,
          ),
      ];
    }

    // 鲤鱼之眼按每批最多 24 个角色查询幻想乡可用活股，保留关键词匹配项
    final amounts = <int, int>{};
    final ids = items.map((item) => item.characterId).toList(growable: false);
    for (
      var start = 0;
      start < ids.length;
      start += BotLookupService._batchSize
    ) {
      final batch = ids
          .skip(start)
          .take(BotLookupService._batchSize)
          .toList(growable: false);
      final batchAmounts = await userRepository.fetchGensokyoAmounts(batch);
      _assertBindingStillCurrent(binding);
      amounts.addAll(batchAmounts);
    }

    return [
      for (final item in items)
        BotCharacterLookup(
          characterId: item.characterId,
          name: item.name,
          avatarUrl: _normalizeIcon(item.icon),
          state: BotCharacterState.trade,
          level: item.level,
          zeroCount: item.zeroCount,
          gensokyoAmount: amounts[item.characterId] ?? 0,
        ),
    ];
  }
}
