import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_temple_item.dart';

/// 角色圣殿二级页面可用的排序字段
enum CharacterDetailTempleSort {
  /// 按固定资产上限排序
  assets('资产值'),

  /// 按圣殿星之力排序
  starForces('星之力'),

  /// 按精炼等级排序
  refine('精炼'),

  /// 按建塔时间排序
  create('建塔日期'),

  /// 按固定资产上限与当前值的差额排序
  damaged('受损度');

  /// 创建角色圣殿排序字段
  ///
  /// [label] 排序按钮显示的文字
  const CharacterDetailTempleSort(this.label);

  /// 排序按钮显示的文字
  final String label;

  /// 读取排序数值，建塔时间解析失败时按最早时间处理
  ///
  /// [item] 当前角色的圣殿或 LINK 主卡
  int valueFor(CharacterDetailTempleItem item) => switch (this) {
    CharacterDetailTempleSort.assets => item.sacrifices,
    CharacterDetailTempleSort.damaged => item.sacrifices - item.assets,
    CharacterDetailTempleSort.starForces => item.starForces,
    CharacterDetailTempleSort.refine => item.refine,
    CharacterDetailTempleSort.create =>
      TinygrailFormatters.parseServerTime(
            item.create,
          )?.millisecondsSinceEpoch ??
          0,
  };
}
