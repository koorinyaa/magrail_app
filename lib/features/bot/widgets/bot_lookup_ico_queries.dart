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
        now.difference(_icoCatalogLoadedAt!) <
            BotLookupService._icoCacheDuration;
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
      endTime: botParseIcoEndTime(entry.end),
    );
    _scheduleIcoTargetExpiry();
  }

  /// 在已知截止时间到点时更新显示，并复查刚到期的 ICO
  void _scheduleIcoTargetExpiry() {
    final now = DateTime.now();
    DateTime? next;
    for (final target in _icoTargetCache.values) {
      final deadline = target.endTime;
      if (deadline != null &&
          target.status != BotIcoTargetStatus.ended &&
          deadline.isAfter(now) &&
          (next == null || deadline.isBefore(next))) {
        next = deadline;
      }
    }
    if (next == _scheduledIcoExpiry) {
      return;
    }
    _icoExpiryTimer?.cancel();
    _scheduledIcoExpiry = next;
    if (next == null) {
      _icoExpiryTimer = null;
      return;
    }
    final scheduled = next;
    _icoExpiryTimer = Timer(scheduled.difference(now), () {
      _icoExpiryTimer = null;
      _scheduledIcoExpiry = null;
      final now = DateTime.now();
      final due = [
        for (final target in _icoTargetCache.values)
          if (target.endTime case final deadline?)
            if (!deadline.isBefore(scheduled) &&
                !deadline.isAfter(now) &&
                target.status == BotIcoTargetStatus.pendingReview)
              <String, Object?>{
                'icoId': target.icoId,
                'characterId': target.characterId,
              },
      ];
      _scheduleIcoTargetExpiry();
      if (due.isNotEmpty) {
        unawaited(fetchIcoTargetStates(due));
      }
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
    final pending = <({int icoId, int characterId, DateTime? deadline})>[];
    for (final target in targets) {
      final icoId = target['icoId'] as int?;
      final characterId = target['characterId'] as int?;
      if (icoId == null ||
          icoId <= 0 ||
          characterId == null ||
          characterId <= 0) {
        continue;
      }
      final savedEnd = target['endAt'];
      final deadline = savedEnd is String ? DateTime.tryParse(savedEnd) : null;
      final cached = _icoTargetCache[icoId];
      final existing = cached?.characterId == characterId ? cached : null;
      final knownDeadline = existing?.endTime;
      final needsDeadline =
          deadline != null &&
          (knownDeadline == null || deadline.isAfter(knownDeadline));
      if (existing?.status == BotIcoTargetStatus.ended) {
        continue;
      }
      if ((forceRefresh ||
              existing?.status != BotIcoTargetStatus.ongoing ||
              needsDeadline) &&
          _icoTargetRequests.add(icoId)) {
        pending.add((
          icoId: icoId,
          characterId: characterId,
          deadline: deadline,
        ));
      }
    }
    if (pending.isEmpty) {
      return;
    }

    for (
      var start = 0;
      start < pending.length;
      start += BotLookupService._batchSize
    ) {
      final batch = pending
          .skip(start)
          .take(BotLookupService._batchSize)
          .toList(growable: false);
      final cachedAtStart = {
        for (final target in batch) target.icoId: _icoTargetCache[target.icoId],
      };
      final charIds = batch
          .map((item) => item.characterId)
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
        for (final target in batch) {
          final previous = _icoTargetCache[target.icoId];
          _icoTargetCache[target.icoId] = _resolveIcoTargetLookup(
            icoId: target.icoId,
            charId: target.characterId,
            info: basics[target.characterId],
            previous: previous?.characterId == target.characterId
                ? previous
                : null,
            savedDeadline: target.deadline,
          );
        }
      } catch (_) {
        if (!_isCurrent(binding.session, binding.version)) {
          return;
        }
        for (final target in batch) {
          final previous = _icoTargetCache[target.icoId];
          if (!identical(previous, cachedAtStart[target.icoId])) {
            continue;
          }
          _icoTargetCache[target.icoId] = _resolveIcoTargetLookup(
            icoId: target.icoId,
            charId: target.characterId,
            info: null,
            previous: previous?.characterId == target.characterId
                ? previous
                : null,
            savedDeadline: target.deadline,
          );
        }
      } finally {
        if (binding.version == _bindingVersion) {
          _icoTargetRequests.removeAll(batch.map((target) => target.icoId));
        }
      }
    }
    _scheduleIcoTargetExpiry();
    _notifySafe();
  }

  /// 根据角色资料核对 ICO 状态，缺少角色或募集资料时保留上次读到的资料
  ///
  /// [icoId] 目标 ICO 募集记录 ID
  /// [charId] 目标角色 ID
  /// [info] 批量基础资料返回条目，缺失时为空
  /// [previous] 同笔募集先前缓存的资料
  /// [savedDeadline] MagrailBot 配置中的截止时间，可为空
  BotIcoLookup _resolveIcoTargetLookup({
    required int icoId,
    required int charId,
    required CharacterDetailBasicInfo? info,
    required BotIcoLookup? previous,
    required DateTime? savedDeadline,
  }) {
    final name = info?.name.trim() ?? '';
    final avatar = _normalizeIcon(info?.icon ?? '');
    final ico = info?.icoInfo;
    final current = ico?.id == icoId ? ico : null;
    final liveDeadline = botParseIcoEndTime(current?.end ?? '');
    final deadline = liveDeadline ?? savedDeadline ?? previous?.endTime;
    // 角色缺项或查不到募集状态时，结束时间只用于展示和安排复查
    final status = switch (info?.pageType) {
      CharacterDetailPageType.trade => BotIcoTargetStatus.ended,
      CharacterDetailPageType.ico
          when ico != null && ico.id > 0 && ico.id != icoId =>
        BotIcoTargetStatus.ended,
      CharacterDetailPageType.ico when current != null && deadline != null =>
        BotIcoTargetStatus.ongoing,
      _ => BotIcoTargetStatus.unavailable,
    };
    return BotIcoLookup(
      icoId: icoId,
      characterId: charId,
      name: name.isEmpty ? (previous?.name ?? '') : name,
      avatarUrl: avatar.isEmpty ? (previous?.avatarUrl ?? '') : avatar,
      status: status,
      totalCents: current == null
          ? (previous?.totalCents ?? 0)
          : _toNonNegativeCents(current.total),
      users: current?.users ?? previous?.users ?? 0,
      endTime: deadline,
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
