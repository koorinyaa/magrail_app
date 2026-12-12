import 'package:magrail_app/core/utils/tinygrail_asset_urls.dart';
import 'package:magrail_app/features/user/model/user_temple_api_item.dart';

/// MagrailBot 圣殿选择项
class BotTempleOption {
  /// 创建 MagrailBot 圣殿选择项
  ///
  /// [characterId] 圣殿角色 ID
  /// [name] 圣殿角色名称
  /// [assets] 固定资产当前值
  /// [sacrifices] 固定资产上限
  /// [avatar] 圣殿所属角色的头像地址
  /// [cover] 圣殿小尺寸封面地址
  /// [userTemple] 含连接和资产资料的原始圣殿条目
  const BotTempleOption({
    required this.characterId,
    required this.name,
    required this.assets,
    required this.sacrifices,
    this.avatar = '',
    this.cover = '',
    this.userTemple,
  });

  /// 从本人圣殿接口构建选择项和缩略图地址
  ///
  /// [item] 小圣杯返回的本人圣殿资料
  factory BotTempleOption.fromUserTemple(UserTempleApiItem item) {
    final avatar = item.avatar.trim();
    return BotTempleOption(
      characterId: item.characterId,
      name: item.name,
      assets: item.assets.toDouble(),
      sacrifices: item.sacrifices.toDouble(),
      avatar: avatar.isEmpty ? '' : TinygrailAssetUrls.normalizeAvatar(avatar),
      cover: TinygrailAssetUrls.getSmallCover(item.cover.trim()),
      userTemple: item,
    );
  }

  /// 圣殿角色 ID
  final int characterId;

  /// 圣殿角色名称
  final String name;

  /// 固定资产当前值
  final double assets;

  /// 固定资产上限
  final double sacrifices;

  /// 圣殿所属角色的头像地址
  final String avatar;

  /// 圣殿小尺寸封面地址
  final String cover;

  /// 含连接和资产资料的原始圣殿条目
  final UserTempleApiItem? userTemple;
}
