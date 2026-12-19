import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/features/chara/detail/controller/character_detail_collections_controller.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_temple_item.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_temple_sort.dart';

/// 角色固定资产二级页面控制器
class CharacterDetailTemplesPageController extends ChangeNotifier {
  /// 创建角色固定资产二级页面控制器
  ///
  /// [collectionsController] 一级页面共享的公开展示区控制器
  CharacterDetailTemplesPageController({this._collectionsController}) {
    _collectionsController?.addListener(_updateItems);
    _updateItems();
  }

  final CharacterDetailCollectionsController? _collectionsController;
  var _sort = CharacterDetailTempleSort.assets;
  var _isAscending = false;
  var _searchKeyword = '';
  var _items = const <CharacterDetailTempleItem>[];

  /// 当前排序字段
  CharacterDetailTempleSort get sort => _sort;

  /// 当前排序是否为升序
  bool get isAscending => _isAscending;

  /// 是否正在按拥有者筛选圣殿
  bool get isSearching => _searchKeyword.isNotEmpty;

  /// 符合搜索条件且按当前字段排列的圣殿与 LINK
  List<CharacterDetailTempleItem> get items => _items;

  /// 选择新字段时使用降序，再次选择当前字段时切换方向
  ///
  /// [sort] 用户选中的排序字段
  void selectSort(CharacterDetailTempleSort sort) {
    _isAscending = sort == _sort && !_isAscending;
    _sort = sort;
    _updateItems();
  }

  /// 按拥有者昵称或用户名筛选，忽略大小写和开头的 @
  ///
  /// [keyword] 搜索框输入的文字
  void searchOwners(String keyword) {
    final query = keyword.trim().toLowerCase();
    final normalized = query.startsWith('@')
        ? query.substring(1).trim()
        : query;
    if (_searchKeyword == normalized) {
      return;
    }

    _searchKeyword = normalized;
    _updateItems();
  }

  /// 筛选并排列圣殿，数值相同时保留源列表中的相对顺序
  void _updateItems() {
    final merged = _collectionsController?.mergedTemples ?? const [];
    final entries = [
      for (final (index, item) in merged.indexed)
        if (_matchesOwner(item))
          (index: index, item: item, value: _sort.valueFor(item)),
    ];
    entries.sort((a, b) {
      final order = _isAscending
          ? a.value.compareTo(b.value)
          : b.value.compareTo(a.value);
      return order == 0 ? a.index.compareTo(b.index) : order;
    });
    _items = List.unmodifiable(entries.map((entry) => entry.item));
    notifyListeners();
  }

  /// 判断拥有者的用户名或解码后的昵称是否包含搜索词
  ///
  /// [item] 当前角色的圣殿或 LINK
  bool _matchesOwner(CharacterDetailTempleItem item) {
    return _searchKeyword.isEmpty ||
        item.ownerName.toLowerCase().contains(_searchKeyword) ||
        TinygrailFormatters.decodeHtmlEntities(
          item.ownerNickname,
        ).toLowerCase().contains(_searchKeyword);
  }

  /// 释放角色固定资产二级页面控制器
  @override
  void dispose() {
    _collectionsController?.removeListener(_updateItems);
    super.dispose();
  }
}
