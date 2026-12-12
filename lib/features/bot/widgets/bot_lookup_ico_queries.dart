part of 'bot_lookup_service.dart';

/// ICO 目录搜索与已选目标状态核对方法
extension BotLookupServiceIcoQueries on BotLookupService {
  /// 搜索进行中的 ICO，按需缓存完整目录 30 秒，单独的 # 返回空结果
  ///
  /// [keyword] 搜索关键词
  /// [forceRefresh] 是否忽略短期缓存重新拉取
  Future<List<IcoCharacterEntry>> searchOngoingIcos(
    String keyword, {
    bool forceRefresh = false,
  }) async {
    final binding = _requireBinding();
    final query = keyword.trim().toLowerCase();
    if (query == '#') {
      return const [];
    }
    final now = DateTime.now();
    final cacheValid =
        !forceRefresh &&
        _icoCatalog != null &&
        _icoCatalogLoadedAt != null &&
        now.difference(_icoCatalogLoadedAt!) < BotLookupService._icoCacheDuration;
    List<IcoCharacterEntry> catalog;
    if (cacheValid) {
      catalog = _icoCatalog!;
    } else {
      catalog = await icoRepository.fetchEndingSoonCharacters(
        strictIdentity: true,
      );
      _assertBindingStillCurrent(binding);
      _icoCatalog = catalog;
      _icoCatalogLoadedAt = DateTime.now();
    }

    final filterNow = DateTime.now();
    final strippedId = query.startsWith('#') ? query.substring(1) : query;
    final results = <IcoCharacterEntry>[];
    for (final entry in catalog) {
      // 候选 ICO 必须同时具备正整数记录 ID、角色 ID 及可解析的未来结束时间
      if (entry.id <= 0 || entry.characterId <= 0) {
        continue;
      }
      final endTime = botParseIcoEndTime(entry.end);
      if (endTime == null || !endTime.isAfter(filterNow)) {
        continue;
      }
      if (query.isNotEmpty) {
        final nameMatch = entry.name.toLowerCase().contains(query);
        final idMatch =
            '${entry.characterId}'.contains(strippedId) ||
            '${entry.id}'.contains(strippedId);
        if (!nameMatch && !idMatch) {
          continue;
        }
      }
      results.add(entry);
    }
    return results;
  }

  /// 缓存搜索中选定的 ICO 资料，供注资配置卡片立即展示
  ///
  /// [entry] 当前会话下选定的进行中 ICO 条目
  void seedIcoLookup(IcoCharacterEntry entry) {
    if (_currentBindingOrNull() == null) {
      return;
    }
    _icoTargetCache[entry.id] = BotIcoLookup(
      icoId: entry.id,
      characterId: entry.characterId,
      name: entry.name,
      avatarUrl: _normalizeIcon(entry.icon),
      status: BotIcoTargetStatus.ongoing,
      totalCents: _toNonNegativeCents(entry.total),
      users: entry.users,
      endRaw: entry.end,
      endTime: botParseIcoEndTime(entry.end),
    );
    _scheduleIcoTargetExpiry();
  }

  /// 为缓存中最近的 ICO 截止时间安排一次通知，所有监听方共用同一计时器
  void _scheduleIcoTargetExpiry() {
    DateTime? next;
    for (final target in _icoTargetCache.values) {
      final deadline = target.endTime;
      if (deadline != null &&
          target.status == BotIcoTargetStatus.ongoing &&
          (next == null || deadline.isBefore(next))) {
        next = deadline;
      }
    }
    final scheduled = _scheduledIcoExpiry;
    if (next == null || (scheduled != null && !next.isBefore(scheduled))) {
      return;
    }
    _icoExpiryTimer?.cancel();
    _scheduledIcoExpiry = next;
    _icoExpiryTimer = Timer(next.difference(DateTime.now()), () {
      _icoExpiryTimer = null;
      _scheduledIcoExpiry = null;
      _scheduleIcoTargetExpiry();
      _notifySafe();
    });
  }

  /// 核对已选 ICO 目标当前状态，区分进行中、已确认结束与暂不可查
  ///
  /// [targets] 已选自动注资目标列表
  /// [forceRefresh] 是否忽略已有缓存重新核对
  Future<void> fetchIcoTargetStates(
    List<Map<String, Object?>> targets, {
    bool forceRefresh = false,
  }) async {
    final binding = _currentBindingOrNull();
    if (binding == null) {
      return;
    }
    final pending = <Map<String, Object?>>[];
    for (final target in targets) {
      final icoId = target['icoId'] as int?;
      final characterId = target['characterId'] as int?;
      if (icoId == null ||
          icoId <= 0 ||
          characterId == null ||
          characterId <= 0) {
        continue;
      }
      final existing = _icoTargetCache[icoId];
      if (forceRefresh ||
          existing == null ||
          existing.status == BotIcoTargetStatus.unavailable) {
        pending.add(target);
      }
    }
    if (pending.isEmpty) {
      return;
    }

    var changed = false;
    for (
      var start = 0;
      start < pending.length;
      start += BotLookupService._batchSize
    ) {
      final batch = pending
          .skip(start)
          .take(BotLookupService._batchSize)
          .toList(growable: false);
      final charIds = batch
          .map((item) => item['characterId'] as int)
          .toSet()
          .toList(growable: false);
      try {
        final basics = await characterRepository.fetchCharacterBasicInfoList(
          charIds,
          requireSuccess: true,
        );
        if (!_isCurrent(binding.session, binding.version)) {
          return;
        }
        final now = DateTime.now();
        for (final target in batch) {
          final icoId = target['icoId'] as int;
          final charId = target['characterId'] as int;
          final previous = _icoTargetCache[icoId];
          final prevName =
              previous != null && previous.characterId == charId
                  ? previous.name
                  : '';
          final prevAvatar =
              previous != null && previous.characterId == charId
                  ? previous.avatarUrl
                  : '';
          final info = basics[charId];
          _icoTargetCache[icoId] = _resolveIcoTargetLookup(
            icoId: icoId,
            charId: charId,
            info: info,
            prevName: prevName,
            prevAvatar: prevAvatar,
            now: now,
          );
        }
        changed = true;
      } catch (_) {
        if (!_isCurrent(binding.session, binding.version)) {
          return;
        }
        for (final target in batch) {
          final icoId = target['icoId'] as int;
          final charId = target['characterId'] as int;
          final previous = _icoTargetCache[icoId];
          final sameChar = previous != null && previous.characterId == charId;
          // 保留已知截止时间或已确认结束的状态，以便继续正确回显
          if (sameChar &&
              (previous.endTime != null ||
                  previous.status == BotIcoTargetStatus.ended)) {
            continue;
          }
          _icoTargetCache[icoId] = BotIcoLookup(
            icoId: icoId,
            characterId: charId,
            name: sameChar ? previous.name : '',
            avatarUrl: sameChar ? previous.avatarUrl : '',
            status: BotIcoTargetStatus.unavailable,
          );
          changed = true;
        }
      }
    }
    if (changed) {
      _scheduleIcoTargetExpiry();
      _notifySafe();
    }
  }

  /// 根据 chara/list 返回结果判定已选 ICO 目标状态，缺失记录或无效结束时间判为暂不可查
  ///
  /// [icoId] 目标 ICO 募集记录 ID
  /// [charId] 目标角色 ID
  /// [info] 批量基础资料返回条目，缺失时为空
  /// [prevName] 先前缓存的角色名称
  /// [prevAvatar] 先前缓存的头像地址
  /// [now] 当前核对时间点
  BotIcoLookup _resolveIcoTargetLookup({
    required int icoId,
    required int charId,
    required CharacterDetailBasicInfo? info,
    required String prevName,
    required String prevAvatar,
    required DateTime now,
  }) {
    if (info == null) {
      // chara/list 缺失记录不冒充已结束，保留身份并允许重试
      return BotIcoLookup(
        icoId: icoId,
        characterId: charId,
        name: prevName,
        avatarUrl: prevAvatar,
        status: BotIcoTargetStatus.unavailable,
      );
    }

    final resolvedName = info.name.isNotEmpty ? info.name : prevName;
    final resolvedAvatar = info.icon.trim().isNotEmpty
        ? _normalizeIcon(info.icon)
        : prevAvatar;

    if (info.pageType == CharacterDetailPageType.trade) {
      return BotIcoLookup(
        icoId: icoId,
        characterId: charId,
        name: resolvedName,
        avatarUrl: resolvedAvatar,
        status: BotIcoTargetStatus.ended,
      );
    }

    if (info.pageType != CharacterDetailPageType.ico) {
      return BotIcoLookup(
        icoId: icoId,
        characterId: charId,
        name: resolvedName,
        avatarUrl: resolvedAvatar,
        status: BotIcoTargetStatus.unavailable,
      );
    }

    final icoInfo = info.icoInfo;
    if (icoInfo == null || icoInfo.id <= 0) {
      return BotIcoLookup(
        icoId: icoId,
        characterId: charId,
        name: resolvedName,
        avatarUrl: resolvedAvatar,
        status: BotIcoTargetStatus.unavailable,
      );
    }

    if (icoInfo.id != icoId) {
      // 角色已进入另一条明确有效的 ICO 募集记录，原记录已结束
      return BotIcoLookup(
        icoId: icoId,
        characterId: charId,
        name: resolvedName,
        avatarUrl: resolvedAvatar,
        status: BotIcoTargetStatus.ended,
      );
    }

    final totalCents = _toNonNegativeCents(icoInfo.total);
    final endTime = botParseIcoEndTime(icoInfo.end);
    if (endTime == null) {
      // 结束时间缺失或无法解析时判为暂不可查，不误标结束也不冒充进行中
      return BotIcoLookup(
        icoId: icoId,
        characterId: charId,
        name: resolvedName,
        avatarUrl: resolvedAvatar,
        status: BotIcoTargetStatus.unavailable,
        totalCents: totalCents,
        users: icoInfo.users,
        endRaw: icoInfo.end,
      );
    }

    return BotIcoLookup(
      icoId: icoId,
      characterId: charId,
      name: resolvedName,
      avatarUrl: resolvedAvatar,
      status: endTime.isAfter(now)
          ? BotIcoTargetStatus.ongoing
          : BotIcoTargetStatus.ended,
      totalCents: totalCents,
      users: icoInfo.users,
      endRaw: icoInfo.end,
      endTime: endTime,
    );
  }

  /// 将接口返回的浮点筹资额转换为非负整数分
  ///
  /// [amount] 接口筹资额数值
  int _toNonNegativeCents(double amount) {
    if (!amount.isFinite || amount <= 0) {
      return 0;
    }
    return (amount * 100).round();
  }
}
