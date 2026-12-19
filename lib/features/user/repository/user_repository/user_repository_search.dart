part of '../user_repository.dart';

/// 用户精确查询与公开目录搜索
mixin _UserRepositorySearch {
  /// Tinygrail API 客户端
  ApiClient get _apiClient;

  /// 公开用户目录查询仓库
  BotRepository get _botRepository;

  /// 编码用户名路径段
  ///
  /// [username] 原始用户名
  String _encodeUsername(String username);

  /// 按 BGM ID 精确查询用户资料，不更新缓存或授权状态
  ///
  /// [username] BGM ID，无资产资料时返回空值，请求失败时抛出异常
  Future<UserDetailProfile?> findUserProfile({required String username}) async {
    final resolvedUsername = username.trim();
    if (resolvedUsername.isEmpty) {
      return null;
    }

    final json = await _apiClient.getJson<Map<String, Object?>>(
      'chara/user/assets/${_encodeUsername(resolvedUsername)}',
    );
    final response = TinygrailResponse<UserDetailProfile>.fromJson(json, (
      value,
    ) {
      final valueJson = TinygrailResponseParser.asObjectMap(value);
      return valueJson == null ? null : UserDetailProfile.fromJson(valueJson);
    });

    // 无资产资料属于未匹配，其他接口失败继续抛出
    if (!response.isSuccess && response.message == '此用户暂无资产信息。') {
      return null;
    }

    final profile = response.value;
    if (!response.isSuccess || profile == null || profile.name.trim().isEmpty) {
      throw StateError(response.message ?? '查询用户资料失败');
    }

    return profile;
  }

  /// 按用户名或昵称查询 Bot 公开目录，不更新本地缓存
  ///
  /// [keyword] 搜索关键词，空白时返回空列表
  Future<List<UserSearchResult>> searchBotUsers(String keyword) async {
    final resolvedKeyword = keyword.trim();
    if (resolvedKeyword.isEmpty) {
      return const [];
    }
    final json = await _botRepository.fetchUserSearch(keyword: resolvedKeyword);
    final items = json['items'];
    if (items is! List) {
      throw const FormatException('用户搜索响应缺少列表');
    }
    return items
        .map((item) {
          final itemJson = TinygrailResponseParser.asObjectMap(item);
          if (itemJson == null) {
            throw const FormatException('用户搜索条目格式无效');
          }
          return UserSearchResult.fromBotJson(itemJson);
        })
        .toList(growable: false);
  }
}
