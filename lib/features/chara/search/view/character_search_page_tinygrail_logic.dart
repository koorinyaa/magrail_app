part of 'character_search_page.dart';

/// 小圣杯搜索结果装配与交互
extension _CharacterSearchPageTinygrailLogic on _CharacterSearchPageState {
  /// 构建圣殿、用户与角色结果列表，ICO 排在普通角色之前
  ///
  /// [context] 当前组件树上下文
  Widget _buildTinygrailResultList(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.viewInsets.bottom > 0
        ? mediaQuery.viewInsets.bottom
        : mediaQuery.padding.bottom;
    final search = _tinygrailSearchController;
    final users = search.users;
    final searchCharacters = search.searchKeyword.searchCharacters;

    return ListView(
      controller: _scrollController,
      primary: false,
      padding: EdgeInsets.only(
        bottom: bottomInset + _characterSearchBottomContentPadding,
      ),
      children: [
        if (searchCharacters &&
            (search.temples.isNotEmpty || search.templeError.isNotEmpty)) ...[
          const _CharacterSearchSectionLabel(text: '圣殿'),
          if (search.templeError.isNotEmpty)
            _CharacterSearchInlineWarning(text: search.templeError)
          else
            _CharacterSearchTempleResultList(
              items: search.temples,
              ownerLabel: _cachedCurrentUserDisplayName,
              onTap: _selectTemple,
            ),
          const SizedBox(height: 14),
        ],
        if (users.isNotEmpty) ...[
          const _CharacterSearchSectionLabel(text: '用户'),
          for (var index = 0; index < users.length; index += 1) ...[
            if (index > 0) const _CharacterSearchDivider(),
            UserSearchResultRow(
              profile: users[index],
              onTap: () => _closeSearch(users[index]),
            ),
          ],
          if (searchCharacters) const SizedBox(height: 14),
        ],
        if (!searchCharacters && users.isEmpty)
          const _CharacterSearchEmptyText(text: '未找到该用户'),
        if (searchCharacters) ...[
          const _CharacterSearchSectionLabel(text: '角色'),
          for (
            var index = 0;
            index < search.icoCharacters.length;
            index += 1
          ) ...[
            if (index > 0) const _CharacterSearchDivider(),
            _buildIcoSearchRow(search.icoCharacters[index]),
          ],
          if (search.characterError.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _CharacterSearchInlineWarning(text: search.characterError),
            )
          else if (search.characters.isEmpty && search.icoCharacters.isEmpty)
            const _CharacterSearchEmptyText(text: '未找到相关角色')
          else
            for (
              var index = 0;
              index < search.characters.length;
              index += 1
            ) ...[
              if (index > 0 || search.icoCharacters.isNotEmpty)
                const _CharacterSearchDivider(),
              Builder(
                builder: (context) {
                  final item = search.characters[index];
                  return _CharacterSearchRow(
                    name: item.name,
                    avatarUrl: item.icon,
                    level: item.level,
                    zeroCount: item.zeroCount,
                    secondaryText: _buildSecondaryText(item),
                    onTap: () => _selectCharacter(item),
                  );
                },
              ),
            ],
        ],
      ],
    );
  }

  /// 使用搜索角色行显示 ICO 筹资资料和剩余时间
  ///
  /// [item] 匹配关键词的 ICO 角色
  Widget _buildIcoSearchRow(IcoCharacterEntry item) {
    final prediction = CharacterDetailIcoPrediction.fromTotals(
      total: item.total,
      users: item.users,
    );
    final remainingTime = resolveTinygrailIcoRemainingTime(item.end);
    return _CharacterSearchRow(
      name: item.name,
      avatarUrl: item.icon,
      level: prediction.level,
      secondaryText:
          '${Formatters.tinygrailCurrency(item.total)} / ${Formatters.groupedNumber(item.users)}人',
      trailing: CharacterAssetTrailingChip(
        text: remainingTime.text,
        accentColor: remainingTime.accentColor,
      ),
      onTap: () => _selectIcoCharacter(item),
    );
  }

  /// 选择 ICO 角色并返回角色详情所需资料
  ///
  /// [item] 匹配关键词的 ICO 角色
  void _selectIcoCharacter(IcoCharacterEntry item) {
    if (item.characterId <= 0) {
      return;
    }
    _closeSearch(
      CharacterDetailHistoryItem(
        characterId: item.characterId,
        name: item.name,
        avatarUrl: item.icon,
      ),
    );
  }

  /// 同步当前小圣杯搜索结果到页面
  void _handleTinygrailSearchChanged() {
    if (mounted &&
        !_isClosing &&
        _searchSource == _CharacterSearchSource.tinygrail) {
      _updateSearchState(() {});
    }
  }

  /// 启动当前关键词搜索
  Future<void> _searchTinygrailNow() async {
    _requestId += 1;
    _updateSearchState(() {
      _isSearching = false;
      _errorMessage = '';
      _bangumiResults = const <NextBangumiCharacterSearchItem>[];
      _bangumiSubjectResults = const <NextBangumiSubjectSearchItem>[];
      _bangumiStatuses = const <int, CharacterDetailBasicInfo>{};
      _resetBangumiPagination();
      _resetBangumiSubjectPagination();
    });
    await _tinygrailSearchController.search(
      rawKeyword: _searchController.text,
      currentUsername: _cachedCurrentUserName,
    );
  }
}
