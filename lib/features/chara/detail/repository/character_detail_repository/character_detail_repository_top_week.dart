part of '../character_detail_repository.dart';

/// 读取已上市角色的每周萌王历史
extension CharacterDetailRepositoryTopWeekQueries on CharacterDetailRepository {
  /// 查询最近一次上榜的计划采样时间
  ///
  /// [characterId] 角色 ID
  /// [before] 仅查询该时点之前的快照，可为空
  /// [cancelToken] 用于取消本次查询，可为空
  Future<DateTime?> fetchLatestTopWeekSlot({
    required int characterId,
    DateTime? before,
    CancelToken? cancelToken,
  }) async {
    final json = await _botRepository.fetchCharacterTopWeekSnapshots(
      characterId: characterId,
      pageSize: 1,
      to: before,
      cancelToken: cancelToken,
    );
    final page = CharacterTopWeekPage.fromJson(json, characterId: characterId);
    return page.samples.firstOrNull?.slot;
  }

  /// 读取该角色在指定周内的全部上榜快照，按时间升序返回
  ///
  /// [characterId] 角色 ID
  /// [weekStart] 北京时间周日零点对应的 UTC 时点
  /// [cancelToken] 用于取消本周的查询和分页，可为空
  Future<List<CharacterTopWeekSample>> fetchTopWeekSamples({
    required int characterId,
    required DateTime weekStart,
    CancelToken? cancelToken,
  }) async {
    final weekEnd = weekStart.add(const Duration(days: 7));
    final samples = <CharacterTopWeekSample>[];
    String? cursor;
    var upperBound = weekEnd;
    do {
      final json = await _botRepository.fetchCharacterTopWeekSnapshots(
        characterId: characterId,
        pageSize: 100,
        from: weekStart,
        to: weekEnd,
        cursor: cursor,
        cancelToken: cancelToken,
      );
      final page = CharacterTopWeekPage.fromJson(
        json,
        characterId: characterId,
      );
      // 保证每条记录都在本周内，且时间早于上一条记录
      for (final sample in page.samples) {
        if (sample.slot.isBefore(weekStart) ||
            !sample.slot.isBefore(upperBound)) {
          throw const FormatException('萌王快照时间无效');
        }
        upperBound = sample.slot;
        samples.add(sample);
      }
      cursor = page.nextCursor;
      if (cursor != null &&
          DateTime.tryParse(cursor) != page.samples.lastOrNull?.slot) {
        throw const FormatException('萌王记录分页游标无效');
      }
    } while (cursor != null);
    return samples.reversed.toList(growable: false);
  }
}
