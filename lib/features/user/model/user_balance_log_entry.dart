import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_basic_info.dart';
import 'package:magrail_app/features/user/model/user_balance_log_api_item.dart';

/// 资金日志描述中的普通文本或角色引用
typedef UserBalanceLogDescriptionPart = ({String text, int? characterId});

/// 资金日志条目及胶囊展示需要的角色资料
class UserBalanceLogEntry {
  /// 创建资金日志展示条目
  ///
  /// [item] 接口返回的资金日志
  /// [description] 经展示规则处理后的描述片段
  /// [characters] 同一页共用的角色资料查询，无角色时为空
  const UserBalanceLogEntry({
    required this.item,
    required this.description,
    required this.characters,
  });

  static const _characterPattern = r'#(\d+)(?:「[^」\r\n]*」)?';
  static final _characterReference = RegExp(_characterPattern);
  static final _duelTicket = RegExp(
    r'^(圣殿对战(?:购票|缺额退款|超时退款)?) [0-9a-f]{32}'
    '(?= $_characterPattern'
    r'$|$)',
    caseSensitive: false,
  );
  static const _duelChargePrefix = '圣殿对战充能 ';

  /// 接口返回的资金日志
  final UserBalanceLogApiItem item;

  /// 按显示顺序排列的描述片段
  final List<UserBalanceLogDescriptionPart> description;

  /// 按角色 ID 索引的资料查询，无角色时为空
  final UserBalanceLogCharacterLookup? characters;

  /// 隐藏对战票号并识别可替换为胶囊的角色引用
  ///
  /// [item] 接口返回的资金日志
  static List<UserBalanceLogDescriptionPart> parseDescription(
    UserBalanceLogApiItem item,
  ) {
    var text = TinygrailFormatters.decodeHtmlEntities(
      item.description,
    ).replaceFirstMapped(_duelTicket, (match) => match[1]!);
    if (text.startsWith('$_duelChargePrefix#') && item.relatedId > 0) {
      // 圣殿对战充能时，RelatedId 是被消耗卡牌对应的角色 ID
      // Description 中的 #ID 对应获得充能的主将
      text =
          '$_duelChargePrefix#${item.relatedId} → '
          '${text.substring(_duelChargePrefix.length)}';
    }

    final parts = <UserBalanceLogDescriptionPart>[];
    var offset = 0;
    for (final match in _characterReference.allMatches(text)) {
      final characterId = int.tryParse(match[1]!);
      if (characterId == null || characterId <= 0) {
        continue;
      }
      if (offset < match.start) {
        parts.add((
          text: text.substring(offset, match.start),
          characterId: null,
        ));
      }
      parts.add((text: match[0]!, characterId: characterId));
      offset = match.end;
    }
    if (offset < text.length) {
      parts.add((text: text.substring(offset), characterId: null));
    }
    return parts;
  }
}

/// 保存同页的角色查询结果，日志行重新进入可见范围时可直接读取
class UserBalanceLogCharacterLookup {
  /// 记录共用的角色查询及返回结果
  ///
  /// [request] 同页角色资料查询，失败时返回空映射
  UserBalanceLogCharacterLookup(
    Future<Map<int, CharacterDetailBasicInfo>> request,
  ) {
    completed = request.then((characters) => _characters = characters);
  }

  /// 等待并保存角色资料
  late final Future<Map<int, CharacterDetailBasicInfo>> completed;

  Map<int, CharacterDetailBasicInfo>? _characters;

  /// 按角色 ID 索引的资料，等待查询时为空
  Map<int, CharacterDetailBasicInfo>? get characters => _characters;
}
