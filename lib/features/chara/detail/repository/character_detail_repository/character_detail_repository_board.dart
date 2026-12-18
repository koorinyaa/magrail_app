part of '../character_detail_repository.dart';

/// 角色详情董事会查询
extension CharacterDetailRepositoryBoardQueries on CharacterDetailRepository {
  /// 获取角色公开董事会名单中未显示的持股用户
  ///
  /// [characterId] 角色 ID
  /// [page] 从 1 开始的页码
  /// [pageSize] 每页数量
  /// [cancelToken] 取消本次查询
  Future<TinygrailPage<CharacterDetailBoardMember>> fetchHiddenUserPage({
    required int characterId,
    required int page,
    required int pageSize,
    CancelToken? cancelToken,
  }) async {
    final json = await _botRepository.fetchCharacterHiddenUsers(
      characterId: characterId,
      page: page,
      pageSize: pageSize,
      cancelToken: cancelToken,
    );
    final total = json['total'];
    final rawItems = json['items'];
    if (json['page'] != page ||
        json['pageSize'] != pageSize ||
        total is! int ||
        total < 0 ||
        rawItems is! List ||
        rawItems.length > pageSize) {
      throw const FormatException('已隐藏用户的分页数据不完整');
    }

    final items = rawItems
        .map((item) {
          final object = TinygrailResponseParser.asObjectMap(item);
          if (object == null) {
            throw const FormatException('已隐藏用户的身份资料不完整');
          }
          return CharacterDetailBoardMember.fromHiddenUserJson(object);
        })
        .toList(growable: false);
    return TinygrailPage(
      items: items,
      currentPage: page,
      totalPages: (total + pageSize - 1) ~/ pageSize,
      totalItems: total,
      itemsPerPage: pageSize,
    );
  }

  /// 获取角色董事会分页数据
  ///
  /// [characterId] 角色 ID
  /// [page] 页码
  /// [pageSize] 每页数量
  /// [cancelToken] 取消本次用户列表请求
  Future<TinygrailPage<CharacterDetailBoardMember>>
  fetchCharacterBoardMemberPage({
    required int characterId,
    required int page,
    required int pageSize,
    CancelToken? cancelToken,
  }) async {
    final json = await _apiClient.getJson<Map<String, Object?>>(
      'chara/users/$characterId/$page/$pageSize',
      cancelToken: cancelToken,
    );
    final response =
        TinygrailResponse<TinygrailPage<CharacterDetailBoardMember>>.fromJson(
          json,
          (value) {
            final valueJson = TinygrailResponseParser.asObjectMap(value);
            if (valueJson == null) {
              return null;
            }

            return TinygrailPage<CharacterDetailBoardMember>.fromJson(
              valueJson,
              CharacterDetailBoardMember.fromJson,
            );
          },
        );

    final pageData = response.value;
    if (!response.isSuccess || pageData == null) {
      throw StateError(response.message ?? '获取董事会失败');
    }

    return pageData;
  }

  /// 获取角色前十持股用户
  ///
  /// [characterId] 角色 ID
  Future<List<CharacterDetailBoardMember>> fetchCharacterBoardMembers(
    int characterId,
  ) async {
    try {
      final page = await fetchCharacterBoardMemberPage(
        characterId: characterId,
        page: 1,
        pageSize: 10,
      );
      return page.items;
    } catch (_) {
      return const <CharacterDetailBoardMember>[];
    }
  }

  /// 获取角色删除投票记录
  ///
  /// [characterId] 角色 ID
  Future<List<CharacterDetailKillVote>> fetchKillVotes(int characterId) async {
    try {
      final json = await _apiClient.getJson<Map<String, Object?>>(
        'chara/kill/votes/$characterId',
      );
      final response =
          TinygrailResponse<List<CharacterDetailKillVote>>.fromJson(json, (
            value,
          ) {
            return TinygrailResponseParser.asObjectList(
              value,
              CharacterDetailKillVote.fromJson,
            );
          });

      if (!response.isSuccess) {
        return const <CharacterDetailKillVote>[];
      }

      return response.value ?? const <CharacterDetailKillVote>[];
    } catch (_) {
      return const <CharacterDetailKillVote>[];
    }
  }

  /// 投票删除角色
  ///
  /// [characterId] 角色 ID
  /// [reason] 删除理由
  Future<String> voteKillCharacter({
    required int characterId,
    required String reason,
  }) async {
    final json = await _apiClient.postJson<Map<String, Object?>>(
      'chara/kill/vote/$characterId',
      data: reason,
    );
    final response = TinygrailResponse<String>.fromJson(
      json,
      TinygrailResponseParser.asNullableString,
    );

    if (!response.isSuccess) {
      throw StateError(response.message ?? '投票删除失败');
    }

    return response.value ?? response.message ?? '投票删除成功';
  }

  /// 撤回角色删除投票
  ///
  /// [characterId] 角色 ID
  Future<String> revokeKillVote(int characterId) async {
    final json = await _apiClient.postJson<Map<String, Object?>>(
      'chara/kill/vote/$characterId/revoke',
    );
    final response = TinygrailResponse<String>.fromJson(
      json,
      TinygrailResponseParser.asNullableString,
    );

    if (!response.isSuccess) {
      throw StateError(response.message ?? '撤回投票失败');
    }

    return response.value ?? response.message ?? '撤回投票成功';
  }
}
