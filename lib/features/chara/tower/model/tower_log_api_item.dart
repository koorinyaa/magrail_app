import 'package:magrail_app/core/network/tinygrail_response.dart';

/// 通天塔日志接口条目
///
/// [icon] 角色头像地址
/// [id] 日志 ID
/// [characterId] 角色 ID
/// [characterName] 角色名称
/// [userId] 用户内部 ID
/// [userName] 用户名
/// [nickname] 用户昵称
/// [amount] 数量
/// [fromCharacterId] 来源角色 ID
/// [stars] 星级
/// [starForces] 星之力
/// [rank] 当前排名
/// [oldRank] 变动前排名
/// [loss] 变动损失
/// [logTime] 日志时间
/// [type] 日志类型
class TowerLogApiItem {
  /// 创建通天塔日志接口条目
  ///
  /// [icon] 角色头像地址
  /// [id] 日志 ID
  /// [characterId] 角色 ID
  /// [characterName] 角色名称
  /// [userId] 用户内部 ID
  /// [userName] 用户名
  /// [nickname] 用户昵称
  /// [amount] 数量
  /// [fromCharacterId] 来源角色 ID
  /// [stars] 星级
  /// [starForces] 星之力
  /// [rank] 当前排名
  /// [oldRank] 变动前排名
  /// [loss] 变动损失
  /// [logTime] 日志时间
  /// [type] 日志类型
  const TowerLogApiItem({
    required this.icon,
    required this.id,
    required this.characterId,
    required this.characterName,
    required this.userId,
    required this.userName,
    required this.nickname,
    required this.amount,
    required this.fromCharacterId,
    required this.stars,
    required this.starForces,
    required this.rank,
    required this.oldRank,
    required this.loss,
    required this.logTime,
    required this.type,
  });

  /// 角色头像地址
  final String icon;

  /// 日志 ID
  final int id;

  /// 角色 ID
  final int characterId;

  /// 角色名称
  final String characterName;

  /// 用户内部 ID
  final int userId;

  /// 用户名
  final String userName;

  /// 用户昵称
  final String nickname;

  /// 行为数量
  final int amount;

  /// 来源角色 ID
  final int fromCharacterId;

  /// 星级
  final int stars;

  /// 星之力
  final int starForces;

  /// 当前通天塔排名
  final int rank;

  /// 变动前通天塔排名
  final int oldRank;

  /// 变动损失
  final int loss;

  /// 日志时间
  final String logTime;

  /// 日志类型
  final int type;

  /// 从 JSON 创建通天塔日志接口条目
  ///
  /// [json] 原始条目 JSON
  factory TowerLogApiItem.fromJson(Map<String, Object?> json) {
    return TowerLogApiItem(
      icon: TinygrailResponseParser.asString(json['Icon']),
      id: TinygrailResponseParser.asInt(json['Id']),
      characterId: TinygrailResponseParser.asInt(json['CharacterId']),
      characterName: TinygrailResponseParser.asString(json['CharacterName']),
      userId: TinygrailResponseParser.asInt(json['UserId']),
      userName: TinygrailResponseParser.asString(json['UserName']),
      nickname: TinygrailResponseParser.asString(json['Nickname']),
      amount: TinygrailResponseParser.asInt(json['Amount']),
      fromCharacterId: TinygrailResponseParser.asInt(json['FromCharacterId']),
      stars: TinygrailResponseParser.asInt(json['Stars']),
      starForces: TinygrailResponseParser.asInt(json['StarForces']),
      rank: TinygrailResponseParser.asInt(json['Rank']),
      oldRank: TinygrailResponseParser.asInt(json['OldRank']),
      loss: TinygrailResponseParser.asInt(json['Loss']),
      logTime: TinygrailResponseParser.asString(json['LogTime']),
      type: TinygrailResponseParser.asInt(json['Type']),
    );
  }

  /// 解析 Bot 归档条目并保留实时推送使用的日志 ID
  ///
  /// [json] Bot 接口返回的日志对象，用户及来源角色可为空
  factory TowerLogApiItem.fromArchiveJson(Map<String, Object?> json) {
    final id = _readArchiveInteger(json['id']);
    final characterId = _readArchiveInteger(json['characterId']);
    final type = json['type'];
    final logAt = json['logAt'];
    if (id == null ||
        id <= 0 ||
        characterId == null ||
        characterId <= 0 ||
        type is! int ||
        type < 0 ||
        logAt is! String ||
        DateTime.tryParse(logAt) == null) {
      throw const FormatException('通天塔归档日志数据不完整');
    }

    return TowerLogApiItem(
      icon: TinygrailResponseParser.asString(json['icon']),
      id: id,
      characterId: characterId,
      characterName: TinygrailResponseParser.asString(json['characterName']),
      userId: _readArchiveInteger(json['userId']) ?? 0,
      userName: TinygrailResponseParser.asString(json['username']),
      nickname: TinygrailResponseParser.asString(json['nickname']),
      amount: _readArchiveInteger(json['amount']) ?? 0,
      fromCharacterId: _readArchiveInteger(json['fromCharacterId']) ?? 0,
      stars: _readArchiveInteger(json['stars']) ?? 0,
      starForces: _readArchiveInteger(json['starForces']) ?? 0,
      rank: _readArchiveInteger(json['rank']) ?? 0,
      oldRank: _readArchiveInteger(json['oldRank']) ?? 0,
      loss: _readArchiveInteger(json['loss']) ?? 0,
      logTime: logAt,
      type: type,
    );
  }

  /// 读取整数或十进制整数字符串，保留日志 ID 的精度
  ///
  /// [value] 接口返回的原始整数值
  static int? _readArchiveInteger(Object? value) => switch (value) {
    int number => number,
    String text => int.tryParse(text, radix: 10),
    _ => null,
  };
}
