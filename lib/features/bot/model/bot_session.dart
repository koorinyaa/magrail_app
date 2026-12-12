/// Bot 授权核验状态
enum BotSessionState {
  /// 当前设备未建立会话
  anonymous,

  /// 小圣杯授权有效
  valid,

  /// 暂时无法确认小圣杯授权
  unknown,

  /// 小圣杯授权已失效
  expired,
}

/// 当前设备持有的 Bot 会话及已核验身份
class BotSession {
  /// 创建当前设备的会话绑定
  ///
  /// [userId] 已核验的小圣杯数字账户 ID
  /// [username] 小圣杯用户名
  /// [nickname] 已核验账户的昵称，允许为空
  /// [accessToken] 当前设备的 Bot Bearer
  const BotSession({
    required this.userId,
    required this.username,
    required this.nickname,
    required this.accessToken,
  });

  /// 已核验的小圣杯数字账户 ID
  final int userId;

  /// 小圣杯用户名
  final String username;

  /// 已核验账户的昵称，仅用于展示
  final String nickname;

  /// 当前设备的 Bot Bearer
  final String accessToken;
}
