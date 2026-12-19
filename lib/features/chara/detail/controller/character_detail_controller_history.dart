part of 'character_detail_controller.dart';

/// 角色详情历史数据操作
extension _CharacterDetailControllerHistory on CharacterDetailController {
  /// 使用请求结果更新角色资料，并补全共享历史
  ///
  /// [item] 请求返回的角色资料
  /// [pageType] 请求返回后解析出的页面类型
  /// [icoInfo] 请求返回的 ICO 头部资料
  void _updateCharacterInfo(
    CharacterDetailHistoryItem item, {
    required CharacterDetailPageType pageType,
    CharacterDetailIcoInfo? icoInfo,
  }) {
    if (!_pageTypes.containsKey(item.characterId)) return;
    _pageTypes[item.characterId] = pageType;
    if (pageType != CharacterDetailPageType.trade) {
      _tradeHeaders.remove(item.characterId);
      _userAssets.remove(item.characterId);
    }
    if (pageType == CharacterDetailPageType.ico && icoInfo != null) {
      _icoInfos[item.characterId] = icoInfo;
    } else {
      _icoInfos.remove(item.characterId);
    }

    final current = _current;
    if (current?.characterId == item.characterId) {
      _current = item.mergeWith(current);
    }
    _historyRepository.updateMetadata(item);
    _notifyIfActive();
  }

  /// 同步其他详情页补全的历史资料，不改变本页正在浏览的角色
  void _handleHistoryChanged() {
    final current = _current;
    if (current != null) {
      for (final item in history) {
        if (item.characterId == current.characterId) {
          _current = item.mergeWith(current);
          break;
        }
      }
    }
    _notifyIfActive();
  }
}
