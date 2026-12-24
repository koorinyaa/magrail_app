import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';

/// 圣殿精炼排行条目
final class TempleRefineRankingEntry {
  /// 创建圣殿精炼排行条目
  ///
  /// [nickname] 用户昵称
  /// [name] 用户名
  /// [avatar] 用户头像地址
  /// [characterLevel] 角色等级
  /// [zeroCount] ST 等级
  /// [characterName] 角色名称
  /// [id] 圣殿 ID
  /// [characterId] 角色 ID
  /// [cover] 圣殿封面地址
  /// [level] 圣殿等级
  /// [starForces] 星之力
  /// [refine] 精炼等级
  /// [lastActiveDate] 最近活跃时间
  /// [rank] 当前排名
  const TempleRefineRankingEntry({
    required this.nickname,
    required this.name,
    required this.avatar,
    required this.characterLevel,
    required this.zeroCount,
    required this.characterName,
    required this.id,
    required this.characterId,
    required this.cover,
    required this.level,
    required this.starForces,
    required this.refine,
    required this.lastActiveDate,
    required this.rank,
  });

  /// 用户昵称
  final String nickname;

  /// 用户名
  final String name;

  /// 用户头像地址
  final String avatar;

  /// 角色等级
  final int characterLevel;

  /// ST 等级
  final int zeroCount;

  /// 角色名称
  final String characterName;

  /// 圣殿 ID
  final int id;

  /// 角色 ID
  final int characterId;

  /// 圣殿封面地址
  final String cover;

  /// 圣殿等级
  final int level;

  /// 星之力
  final int starForces;

  /// 精炼等级
  final int refine;

  /// 最近活跃时间
  final String lastActiveDate;

  /// 当前排名
  final int rank;

  /// 用户展示名称
  String get displayNickname {
    final decoded = TinygrailFormatters.decodeHtmlEntities(nickname).trim();
    return decoded.isEmpty ? name : decoded;
  }

  /// 角色展示名称
  String get displayCharacterName {
    return TinygrailFormatters.decodeHtmlEntities(characterName).trim();
  }

  /// 从 JSON 创建精炼排行条目
  ///
  /// [json] 原始条目 JSON
  /// [rank] 当前排名
  factory TempleRefineRankingEntry.fromJson(
    Map<String, Object?> json, {
    required int rank,
  }) {
    return TempleRefineRankingEntry(
      nickname: TinygrailResponseParser.asString(json['Nickname']),
      name: TinygrailResponseParser.asString(json['Name']),
      avatar: TinygrailResponseParser.asString(json['Avatar']),
      characterLevel: TinygrailResponseParser.asInt(json['CharacterLevel']),
      zeroCount: TinygrailResponseParser.asInt(json['ZeroCount']),
      characterName: TinygrailResponseParser.asString(json['CharacterName']),
      id: TinygrailResponseParser.asInt(json['Id']),
      characterId: TinygrailResponseParser.asInt(json['CharacterId']),
      cover: TinygrailResponseParser.asString(json['Cover']),
      level: TinygrailResponseParser.asInt(json['Level']),
      starForces: TinygrailResponseParser.asInt(json['StarForces']),
      refine: TinygrailResponseParser.asInt(json['Refine']),
      lastActiveDate: TinygrailResponseParser.asString(
        json['LastActiveDate'] ?? json['LastActive'],
      ),
      rank: rank,
    );
  }

  /// 从本地缓存 JSON 创建精炼排行条目，字段或标识无效时返回空值
  ///
  /// [json] 本地缓存条目
  static TempleRefineRankingEntry? fromCacheJson(Map<String, Object?> json) {
    const requiredStringKeys = [
      'Nickname',
      'Name',
      'Avatar',
      'CharacterName',
      'Cover',
      'LastActiveDate',
    ];
    const requiredIntKeys = [
      'CharacterLevel',
      'ZeroCount',
      'Id',
      'CharacterId',
      'Level',
      'StarForces',
      'Refine',
      'Rank',
    ];
    if (requiredStringKeys.any((key) => json[key] is! String) ||
        requiredIntKeys.any((key) => json[key] is! int)) {
      return null;
    }

    final entry = TempleRefineRankingEntry.fromJson(
      json,
      rank: json['Rank']! as int,
    );
    if (entry.id <= 0 ||
        entry.characterId <= 0 ||
        entry.rank <= 0 ||
        entry.level < 0 ||
        entry.refine < 0) {
      return null;
    }
    return entry;
  }

  /// 转换为精炼排行本地缓存 JSON
  Map<String, Object?> toCacheJson() {
    return {
      'Nickname': nickname,
      'Name': name,
      'Avatar': avatar,
      'CharacterLevel': characterLevel,
      'ZeroCount': zeroCount,
      'CharacterName': characterName,
      'Id': id,
      'CharacterId': characterId,
      'Cover': cover,
      'Level': level,
      'StarForces': starForces,
      'Refine': refine,
      'LastActiveDate': lastActiveDate,
      'Rank': rank,
    };
  }
}
