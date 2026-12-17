part of 'user_detail_controller.dart';

/// 加载用户详情页的角色资产预览并计算同步率
extension _UserDetailControllerOverview on UserDetailController {
  /// 当前用户或被查看用户的资产快照更新时重新计算同步率
  void _onSnapshotCoordinatorChanged() {
    if (_isDisposed || isCurrentUser) {
      return;
    }

    final profile = _profile;
    final currentUser = _repository.readCachedCurrentUserAssets();
    final event = _snapshotCoordinator.lastEvent;
    if (profile == null || currentUser == null || event == null) {
      return;
    }
    final eventUsername = event.username.trim().toLowerCase();
    final isRelevant =
        eventUsername == profile.name.trim().toLowerCase() ||
        eventUsername == currentUser.name.trim().toLowerCase();
    if (isRelevant) {
      unawaited(_refreshSyncRate());
    }
  }

  /// 从两名用户的本地资产快照计算同步率
  Future<void> _refreshSyncRate() async {
    final loadGeneration = ++_syncRateLoadGeneration;
    final profile = _profile;
    final currentUser = _repository.readCachedCurrentUserAssets();
    final isSameUser =
        profile != null &&
        currentUser != null &&
        profile.name.trim().toLowerCase() ==
            currentUser.name.trim().toLowerCase();
    if (_isDisposed || profile == null || currentUser == null || isSameUser) {
      _replaceSyncRate(loadGeneration, null);
      return;
    }

    UserSyncRate? nextSyncRate;
    try {
      final otherSnapshot = await _snapshotCoordinator
          .repositoryFor(isCurrentUser: false)
          .readIdSnapshot(profile.name);
      if (_isDisposed || loadGeneration != _syncRateLoadGeneration) {
        return;
      }
      if (otherSnapshot == null) {
        _replaceSyncRate(loadGeneration, null);
        return;
      }

      final currentSnapshot = await _snapshotCoordinator
          .repositoryFor(isCurrentUser: true)
          .readIdSnapshot(currentUser.name);
      if (_isDisposed || loadGeneration != _syncRateLoadGeneration) {
        return;
      }
      if (currentSnapshot != null) {
        nextSyncRate = UserSyncRate.calculate(
          currentUser: currentSnapshot,
          otherUser: otherSnapshot,
        );
      }
    } catch (_) {
      // 本地快照缺失或不可读时隐藏同步率入口
    }
    _replaceSyncRate(loadGeneration, nextSyncRate);
  }

  /// 替换当前同步率并通知页面
  ///
  /// [loadGeneration] 本次读取的编号，用于丢弃过时结果
  /// [nextSyncRate] 最新同步率，可为空
  void _replaceSyncRate(int loadGeneration, UserSyncRate? nextSyncRate) {
    if (_isDisposed || loadGeneration != _syncRateLoadGeneration) {
      return;
    }
    final previous = _syncRate;
    if (previous?.commonCharacterCount == nextSyncRate?.commonCharacterCount &&
        previous?.commonTempleCount == nextSyncRate?.commonTempleCount &&
        previous?.progress == nextSyncRate?.progress) {
      return;
    }

    _syncRate = nextSyncRate;
    _notifyIfActive();
  }

  /// 请求用户角色资产预览，随后安排完整资产快照刷新
  ///
  /// [username] 用户名
  /// [showSkeleton] 是否显示首次加载骨架
  Future<void> _loadCharaOverview(
    String username, {
    required bool showSkeleton,
  }) async {
    if (_isDisposed || username.isEmpty) {
      return;
    }

    if (_isCharaLoading && _charaOverviewUsername == username) {
      return;
    }

    final loadGeneration = ++_charaLoadGeneration;
    _charaOverviewUsername = username;
    _isCharaLoading = true;
    if (showSkeleton) {
      _isCharaLoadFailed = false;
    }
    _notifyIfActive();

    try {
      final result = await _charaOverviewLoader.load(username: username);
      if (_isDisposed || loadGeneration != _charaLoadGeneration) {
        return;
      }

      if (result.didLoadLinks) {
        _links = List<UserLinkApiItem>.unmodifiable(result.links);
        _linkTotalItems = result.linkTotalItems;
      } else {
        _links ??= const <UserLinkApiItem>[];
      }

      if (result.didLoadTemples) {
        _temples = List<UserTempleApiItem>.unmodifiable(result.temples);
        _templeTotalItems = result.templeTotalItems;
      } else {
        _temples ??= const <UserTempleApiItem>[];
      }

      if (result.didLoadCharacters) {
        _characters = List<UserCharacterApiItem>.unmodifiable(
          result.characters,
        );
        _characterTotalItems = result.characterTotalItems;
      } else {
        _characters ??= const <UserCharacterApiItem>[];
      }

      if (result.didLoadIcos) {
        _icos = List<UserIcoApiItem>.unmodifiable(result.icos);
        _icoTotalItems = result.icoTotalItems;
      } else {
        _icos ??= const <UserIcoApiItem>[];
      }

      _isCharaLoadFailed = result.hasError && _hasNoVisibleCharaOverview;

      final currentUser = _repository.isCachedCurrentUser(username);
      if (!currentUser && _retainedOtherUsername == null) {
        _retainedOtherUsername = username;
        _snapshotCoordinator.retainOtherUser(username);
      }
      // 等预览请求结束后再安排完整快照刷新，避免争用网络
      unawaited(
        _snapshotCoordinator.refreshFromOverview(
          username: username,
          nickname: _profile?.nickname ?? '',
          isCurrentUser: currentUser,
          characterTotalItems: result.didLoadCharacters
              ? result.characterTotalItems
              : null,
          templeTotalItems: result.didLoadTemples
              ? result.templeTotalItems
              : null,
        ),
      );

      // 只在全部区块成功后写缓存，避免缺失区块覆盖上次结果
      if (!result.hasError && _repository.isCachedCurrentUser(username)) {
        final cachedLinks = _links ?? const <UserLinkApiItem>[];
        final cachedTemples = _temples ?? const <UserTempleApiItem>[];
        final cachedCharacters = _characters ?? const <UserCharacterApiItem>[];
        final cachedIcos = _icos ?? const <UserIcoApiItem>[];

        try {
          await _repository.cacheCurrentUserCharaOverview(
            UserCharaOverviewCache(
              username: username,
              links: cachedLinks,
              temples: cachedTemples,
              characters: cachedCharacters,
              icos: cachedIcos,
              linkTotalItems: _linkTotalItems,
              templeTotalItems: _templeTotalItems,
              characterTotalItems: _characterTotalItems,
              icoTotalItems: _icoTotalItems,
            ),
          );
        } catch (_) {
          // 缓存写入失败不影响本次已加载数据展示
        }
        if (_isDisposed || loadGeneration != _charaLoadGeneration) {
          return;
        }
      }
    } catch (_) {
      if (_isDisposed || loadGeneration != _charaLoadGeneration) {
        return;
      }

      _links ??= const <UserLinkApiItem>[];
      _temples ??= const <UserTempleApiItem>[];
      _characters ??= const <UserCharacterApiItem>[];
      _icos ??= const <UserIcoApiItem>[];
      _isCharaLoadFailed = true;
    } finally {
      if (!_isDisposed && loadGeneration == _charaLoadGeneration) {
        _isCharaLoading = false;
        _notifyIfActive();
      }
    }
  }

  /// 是否尚未加载任一角色资产预览
  bool get _hasNoCharaOverview {
    return _links == null &&
        _temples == null &&
        _characters == null &&
        _icos == null;
  }

  /// 是否没有可展示的角色资产预览
  bool get _hasNoVisibleCharaOverview {
    return (_links?.isEmpty ?? true) &&
        (_temples?.isEmpty ?? true) &&
        (_characters?.isEmpty ?? true) &&
        (_icos?.isEmpty ?? true);
  }

  /// 恢复当前用户的角色资产预览缓存
  ///
  /// [username] 用户名
  bool _restoreCachedCharaOverview(String username) {
    final cache = _repository.readCachedCurrentUserCharaOverview(username);
    if (cache == null) {
      return false;
    }

    _links = List<UserLinkApiItem>.unmodifiable(cache.links);
    _temples = List<UserTempleApiItem>.unmodifiable(cache.temples);
    _characters = List<UserCharacterApiItem>.unmodifiable(cache.characters);
    _icos = List<UserIcoApiItem>.unmodifiable(cache.icos);
    _linkTotalItems = cache.linkTotalItems;
    _templeTotalItems = cache.templeTotalItems;
    _characterTotalItems = cache.characterTotalItems;
    _icoTotalItems = cache.icoTotalItems;
    _isCharaLoadFailed = false;
    _charaOverviewUsername = username;
    return true;
  }

  /// 清空已加载的角色资产预览
  ///
  /// [resetGeneration] 是否作废仍在进行的预览请求
  void _clearCharaOverview({bool resetGeneration = true}) {
    if (resetGeneration) {
      _charaLoadGeneration += 1;
    }
    _charaOverviewUsername = null;
    _links = null;
    _temples = null;
    _characters = null;
    _icos = null;
    _linkTotalItems = null;
    _templeTotalItems = null;
    _characterTotalItems = null;
    _icoTotalItems = null;
    _isCharaLoading = false;
    _isCharaLoadFailed = false;
  }
}
