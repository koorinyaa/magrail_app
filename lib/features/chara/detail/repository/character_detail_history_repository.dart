import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/storage/app_preferences.dart';

import '../model/character_detail_history_item.dart';

/// 在角色详情页之间共享最近浏览记录并保存到本地
class CharacterDetailHistoryRepository extends ChangeNotifier {
  /// 读取已有的最近浏览记录
  ///
  /// [preferences] 保存角色浏览历史的本地偏好设置
  CharacterDetailHistoryRepository({required this._preferences}) {
    _items = _readHistory();
  }

  static const int _maxItems = 10;
  final AppPreferences _preferences;
  List<CharacterDetailHistoryItem> _items =
      const <CharacterDetailHistoryItem>[];
  // 按变化顺序保存，避免较早的写入覆盖新记录
  Future<void> _pendingSave = Future<void>.value();
  bool _notificationScheduled = false;
  bool _isDisposed = false;

  /// 按最近打开顺序排列的角色，最多保留十个且不能由调用方修改
  List<CharacterDetailHistoryItem> get items => _items;

  /// 将打开的角色移到最前并补全入口缺少的资料
  ///
  /// [item] 本次打开的角色资料
  CharacterDetailHistoryItem recordOpened(CharacterDetailHistoryItem item) {
    if (item.characterId <= 0) return item;
    final index = _items.indexWhere(
      (cached) => cached.characterId == item.characterId,
    );
    final resolved = item.mergeWith(index < 0 ? null : _items[index]);
    _items = List<CharacterDetailHistoryItem>.unmodifiable(
      [
        resolved,
        ..._items.where((cached) => cached.characterId != item.characterId),
      ].take(_maxItems),
    );
    _persistHistory();
    _scheduleNotification();
    return resolved;
  }

  /// 补全已有历史的资料，不改变顺序或重新加入已移除的角色
  ///
  /// [item] 接口或入口提供的角色资料
  void updateMetadata(CharacterDetailHistoryItem item) {
    final index = _items.indexWhere(
      (cached) => cached.characterId == item.characterId,
    );
    if (index < 0) return;
    final cached = _items[index];
    final resolved = item.mergeWith(cached);
    if (resolved.name == cached.name &&
        resolved.avatarUrl == cached.avatarUrl) {
      return;
    }
    final nextItems = _items.toList();
    nextItems[index] = resolved;
    _items = List<CharacterDetailHistoryItem>.unmodifiable(nextItems);
    _persistHistory();
    _scheduleNotification();
  }

  /// 释放共享历史的通知监听，已排队的本地保存仍会完成
  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  /// 合并同一轮变化，避免页面初始化期间触发其他页面重建
  void _scheduleNotification() {
    if (_notificationScheduled) return;
    _notificationScheduled = true;
    scheduleMicrotask(() {
      _notificationScheduled = false;
      if (!_isDisposed) notifyListeners();
    });
  }

  /// 读取已有缓存，忽略无效及重复角色
  List<CharacterDetailHistoryItem> _readHistory() {
    final rawCache = _preferences.characterDetailHistoryCache;
    if (rawCache == null || rawCache.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(rawCache);
      if (decoded is! List) return const [];
      final seenIds = <int>{};
      final items = <CharacterDetailHistoryItem>[];
      for (final rawItem in decoded) {
        if (rawItem is! Map) continue;
        final item = CharacterDetailHistoryItem.fromJson(
          Map<String, Object?>.from(rawItem),
        );
        if (item.characterId <= 0 || !seenIds.add(item.characterId)) continue;
        items.add(item);
        if (items.length >= _maxItems) break;
      }
      return List<CharacterDetailHistoryItem>.unmodifiable(items);
    } catch (_) {
      return const [];
    }
  }

  /// 顺序保存历史，写入失败时保留本次运行中的记录
  void _persistHistory() {
    final encoded = jsonEncode(
      _items.map((item) => item.toJson()).toList(growable: false),
    );
    _pendingSave = _pendingSave.then((_) async {
      try {
        await _preferences.setCharacterDetailHistoryCache(encoded);
      } catch (_) {
        // 本地写入失败不阻止浏览，下次历史变化时再次保存
      }
    });
  }
}
