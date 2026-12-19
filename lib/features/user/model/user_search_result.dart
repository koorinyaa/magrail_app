import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/features/user/model/user_detail_profile.dart';

/// 用户搜索行与详情跳转所需资料
class UserSearchResult {
  /// 创建用户搜索结果
  ///
  /// [userId] 数字用户 ID，未返回时为空
  /// [username] 用于打开用户详情的用户名
  /// [nickname] 昵称，可为空字符串
  /// [avatar] 头像地址，可为空字符串
  /// [rank] 小圣杯排名，未返回时为空
  /// [isBanned] 是否已知处于小圣杯封禁状态
  const UserSearchResult({
    this.userId,
    required this.username,
    required this.nickname,
    required this.avatar,
    this.rank,
    this.isBanned = false,
  });

  /// 数字用户 ID，未返回时为空
  final int? userId;

  /// 用于打开用户详情的用户名
  final String username;

  /// 昵称，可为空字符串
  final String nickname;

  /// 头像地址，可为空字符串
  final String avatar;

  /// 小圣杯排名，未返回时为空
  final int? rank;

  /// 是否已知处于小圣杯封禁状态
  final bool isBanned;

  /// 从小圣杯精确查询结果提取搜索资料
  ///
  /// [profile] 小圣杯用户资料
  factory UserSearchResult.fromProfile(UserDetailProfile profile) {
    return UserSearchResult(
      userId: profile.userId > 0 ? profile.userId : null,
      username: profile.name.trim(),
      nickname: profile.nickname,
      avatar: profile.avatar,
      rank: profile.rank,
      isBanned: profile.isBanned,
    );
  }

  /// 从 Bot 用户目录读取身份，缺少有效头像时使用 Bangumi 用户头像
  ///
  /// [json] Bot 用户搜索返回的条目
  factory UserSearchResult.fromBotJson(Map<String, Object?> json) {
    final rawId = json['id'];
    final userId = rawId is String ? int.tryParse(rawId) : null;
    final username = json['username'];
    final nickname = json['nickname'];
    final avatar = json['avatar'];
    if (userId == null ||
        userId <= 0 ||
        username is! String ||
        username.trim().isEmpty ||
        nickname is! String ||
        avatar is! String) {
      throw const FormatException('用户搜索资料不完整');
    }

    final name = username.trim();
    final avatarUrl = avatar.startsWith('//') ? 'https:$avatar' : avatar;
    final uri = Uri.tryParse(avatarUrl);
    final hasAvatar =
        uri != null &&
        uri.scheme == 'https' &&
        const {
          'lain.bgm.tv',
          'bgm.tv',
          'bangumi.tv',
          'tinygrail.com',
        }.contains(uri.host.toLowerCase());
    return UserSearchResult(
      userId: userId,
      username: name,
      nickname: TinygrailFormatters.decodeHtmlEntities(nickname),
      avatar: hasAvatar
          ? avatarUrl
          : Uri(
              scheme: 'https',
              host: 'api.bgm.tv',
              pathSegments: ['v0', 'users', name, 'avatar'],
              queryParameters: {'type': 'small'},
            ).toString(),
    );
  }
}
