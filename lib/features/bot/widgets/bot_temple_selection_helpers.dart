import 'bot_lookup_service.dart';

/// 将圣殿角色 ID 归一化为数字字符串，用于跨列表去重比较
///
/// [rawId] 原始角色 ID 字符串
String botNormalizeTempleRoleKey(String rawId) {
  final parsed = int.tryParse(rawId.trim());
  return parsed != null && parsed > 0 ? '$parsed' : rawId.trim();
}

/// 按数字角色 ID 去重并保留原始顺序
///
/// [rawIds] 待去重的角色 ID 列表
List<String> botDedupeTempleRoleIds(Iterable<String> rawIds) {
  final seen = <String>{};
  final result = <String>[];
  for (final rawId in rawIds) {
    final key = botNormalizeTempleRoleKey(rawId);
    if (key.isEmpty || !seen.add(key)) {
      continue;
    }
    result.add(key);
  }
  return result;
}

/// 按关键词筛选已选圣殿角色 ID，支持匹配角色 ID 与缓存中的角色名称
///
/// [selectedIds] 当前已选圣殿角色 ID 列表
/// [query] 搜索关键词
/// [lookup] 小圣杯圣殿查询服务
List<String> botFilterSelectedTempleIds(
  List<String> selectedIds,
  String query,
  BotLookupService lookup,
) {
  final trimmed = query.trim();
  if (trimmed.isEmpty) {
    return selectedIds;
  }
  final lowerQuery = trimmed.toLowerCase();
  return selectedIds
      .where((id) {
        if (id.contains(trimmed)) {
          return true;
        }
        final parsed = int.tryParse(id);
        final cached = parsed == null ? null : lookup.cachedTemple(parsed);
        return cached != null && cached.name.toLowerCase().contains(lowerQuery);
      })
      .toList(growable: false);
}

/// 判断给定角色 ID 列表中是否存在圣殿资料读取失败项
///
/// [ids] 待检查的角色 ID 列表
/// [lookup] 小圣杯圣殿查询服务
bool botHasFailedTempleLookup(Iterable<String> ids, BotLookupService lookup) {
  return ids.any((id) {
    final parsed = int.tryParse(id);
    return parsed != null && lookup.isTempleFailed(parsed);
  });
}
