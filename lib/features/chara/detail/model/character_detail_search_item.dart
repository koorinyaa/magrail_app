import 'package:magrail_app/core/network/tinygrail_response.dart';

/// 角色搜索结果条目
final class CharacterDetailSearchItem {
  /// 创建角色搜索结果条目
  ///
  /// [characterId] 角色 ID
  /// [name] 角色名称
  /// [icon] 角色头像地址
  /// [level] 角色等级
  /// [zeroCount] ST 等级
  /// [stars] 角色星级
  /// [starForces] 星之力
  /// [userTotal] 当前用户持股数量，未返回时为空
  /// [userAmount] 当前用户可用活股数量，未返回时为空
  /// [sacrifices] 当前用户固定资产上限，未返回时为空
  const CharacterDetailSearchItem({
    required this.characterId,
    required this.name,
    required this.icon,
    required this.level,
    required this.zeroCount,
    required this.stars,
    required this.starForces,
    int? userTotal,
    int? userAmount,
    int? sacrifices,
  }) : reportedUserTotal = userTotal,
       reportedUserAmount = userAmount,
       reportedSacrifices = sacrifices;

  /// 角色 ID
  final int characterId;

  /// 角色名称
  final String name;

  /// 角色头像地址
  final String icon;

  /// 角色等级
  final int level;

  /// ST 等级
  final int zeroCount;

  /// 角色星级
  final int stars;

  /// 星之力数值
  final int starForces;

  /// 当前用户持股数量，未返回时为 0
  int get userTotal => reportedUserTotal ?? 0;

  /// 当前用户可用活股数量，未返回时为 0
  int get userAmount => reportedUserAmount ?? 0;

  /// 当前用户固定资产上限，未返回时为 0
  int get sacrifices => reportedSacrifices ?? 0;

  /// 搜索接口返回的本人总持股，缺失时为空
  final int? reportedUserTotal;

  /// 搜索接口返回的本人可用活股，缺失时为空
  final int? reportedUserAmount;

  /// 搜索接口返回的本人固定资产上限，缺失时为空
  final int? reportedSacrifices;

  /// 从 JSON 创建角色搜索结果条目
  ///
  /// [json] 原始搜索结果 JSON
  factory CharacterDetailSearchItem.fromJson(Map<String, Object?> json) {
    final characterId = TinygrailResponseParser.asInt(json['CharacterId']);

    return CharacterDetailSearchItem(
      characterId: characterId > 0
          ? characterId
          : TinygrailResponseParser.asInt(json['Id']),
      name: TinygrailResponseParser.asString(json['Name']),
      icon: TinygrailResponseParser.asString(json['Icon']),
      level: TinygrailResponseParser.asInt(json['Level']),
      zeroCount: TinygrailResponseParser.asInt(json['ZeroCount']),
      stars: TinygrailResponseParser.asInt(json['Stars']),
      starForces: TinygrailResponseParser.asInt(json['StarForces']),
      userTotal: _parseAssetAmount(json['UserTotal']),
      userAmount: _parseAssetAmount(json['UserAmount']),
      sacrifices: _parseAssetAmount(json['Sacrifices']),
    );
  }

  /// 沿用资产金额的整数转换，保留缺失与实际零值的区别
  ///
  /// [value] 角色搜索接口返回的资产字段值
  static int? _parseAssetAmount(Object? value) => switch (value) {
    int amount => amount,
    double amount when amount.isFinite => amount.toInt(),
    String amount => int.tryParse(amount),
    _ => null,
  };
}
