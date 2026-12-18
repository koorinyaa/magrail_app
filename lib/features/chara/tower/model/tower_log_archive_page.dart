import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/features/chara/tower/model/tower_log_api_item.dart';

/// 一页 Bot 通天塔归档日志及其后续查询游标
class TowerLogArchivePage {
  /// 保存当前页日志及服务端返回的游标
  ///
  /// [items] 按日志时间和 ID 倒序排列的日志
  /// [nextCursor] 查询下一页的游标，末页为空
  const TowerLogArchivePage({required this.items, required this.nextCursor});

  /// 当前页的日志
  final List<TowerLogApiItem> items;

  /// 下一页沿用的查询游标，末页为空
  final String? nextCursor;

  /// 解析 Bot 返回的一页日志并核对筛选条件
  ///
  /// [json] 通天塔归档日志响应
  /// [characterId] 本次筛选的角色 ID，可为空
  /// [type] 本次筛选的日志类型，可为空
  factory TowerLogArchivePage.fromJson(
    Map<String, Object?> json, {
    int? characterId,
    int? type,
  }) {
    final rawItems = json['items'];
    final cursor = json['nextCursor'];
    if (rawItems is! List ||
        !json.containsKey('nextCursor') ||
        (cursor != null &&
            (cursor is! String || cursor.isEmpty || rawItems.isEmpty))) {
      throw const FormatException('通天塔归档日志分页无效');
    }

    final items = <TowerLogApiItem>[];
    for (final rawItem in rawItems) {
      final entry = TinygrailResponseParser.asObjectMap(rawItem);
      if (entry == null) {
        throw const FormatException('通天塔归档日志条目无效');
      }

      final item = TowerLogApiItem.fromArchiveJson(entry);
      if ((characterId != null && item.characterId != characterId) ||
          (type != null && item.type != type)) {
        throw const FormatException('通天塔归档日志不符合筛选条件');
      }
      items.add(item);
    }

    return TowerLogArchivePage(items: items, nextCursor: cursor as String?);
  }
}
