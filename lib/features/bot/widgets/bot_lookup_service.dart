import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/utils/tinygrail_asset_urls.dart';
import 'package:magrail_app/features/bot/model/bot_models.dart';
import 'package:magrail_app/features/bot/model/bot_session.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_basic_info.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';
import 'package:magrail_app/features/chara/pool/controller/character_pool_controller.dart';
import 'package:magrail_app/features/ico/model/ico_character_entry.dart';
import 'package:magrail_app/features/ico/repository/ico_character_repository.dart';
import 'package:magrail_app/features/user/model/user_character_api_item.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

import 'bot_formatters.dart';
import 'bot_lookup_models.dart';

export 'bot_lookup_models.dart';

part 'bot_lookup_ico_queries.dart';
part 'bot_lookup_target_queries.dart';

/// 捕获的会话与绑定版本快照
class _SessionBinding {
  /// 创建会话绑定快照
  ///
  /// [session] 发起操作时捕获的会话
  /// [version] 发起操作时的会话绑定版本号
  const _SessionBinding(this.session, this.version);

  final BotSession session;
  final int version;
}

/// 一次成功的圣殿查询结果，圣殿为空表示已确认未持有
class _TempleCacheEntry {
  /// 保存一次成功查询的结果，供并发请求辨别缓存是否已被更新
  ///
  /// [temple] 当前账户的圣殿，未持有时为空
  _TempleCacheEntry(this.temple);

  /// 已确认的圣殿资料，未持有时为空
  final BotTempleOption? temple;
}

/// 查询小圣杯数据并按会话缓存结果
class BotLookupService extends ChangeNotifier {
  /// 创建小圣杯查询服务
  ///
  /// [userRepository] 用户圣殿与持股仓库
  /// [characterRepository] 角色搜索与基础资料仓库
  /// [icoRepository] 进行中 ICO 目录仓库
  BotLookupService({
    required this.userRepository,
    required this.characterRepository,
    required this.icoRepository,
  });

  /// 用户圣殿与持股仓库
  final UserRepository userRepository;

  /// 角色搜索与基础资料仓库
  final CharacterDetailRepository characterRepository;

  /// 进行中 ICO 目录仓库
  final IcoCharacterRepository icoRepository;

  // 每批精准查询上限 24，遵循小圣杯接口分页限制
  static const int _batchSize = 24;

  // 进行中 ICO 目录按需缓存 30 秒，不做后台定时轮询
  static const Duration _icoCacheDuration = Duration(seconds: 30);

  BotSession? _session;
  bool Function(BotSession)? _isSessionCurrent;
  var _bindingVersion = 0;

  final Map<int, _TempleCacheEntry> _templeCache = {};
  final Set<int> _templeFailed = {};
  final Map<int, BotCharacterLookup> _characterCache = {};
  final Map<int, BotCharacterLookup> _fisheyeCache = {};
  final Map<int, BotIcoLookup> _icoTargetCache = {};
  final Set<int> _icoTargetRequests = {};

  List<IcoCharacterEntry>? _icoCatalog;
  DateTime? _icoCatalogLoadedAt;
  Timer? _icoExpiryTimer;
  DateTime? _scheduledIcoExpiry;
  bool _disposed = false;

  /// 圣殿卡片上显示的所属用户名称，优先使用昵称
  String get templeOwnerLabel {
    final session = _currentBindingOrNull()?.session;
    if (session == null) {
      return '';
    }
    final nickname = session.nickname.trim();
    return '@${nickname.isNotEmpty ? nickname : session.username}';
  }

  /// 当前会话绑定标识，供弹窗检测账户切换或会话失效
  Object? get currentSessionIdentity {
    final binding = _currentBindingOrNull();
    if (binding == null) {
      return null;
    }
    return (
      binding.version,
      binding.session.userId,
      binding.session.username,
      binding.session.accessToken,
    );
  }

  /// 判断弹窗打开时捕获的会话标识是否仍然有效
  ///
  /// [capturedIdentity] 打开弹窗时读取的会话绑定标识
  bool isSessionIdentityCurrent(Object? capturedIdentity) {
    return capturedIdentity != null &&
        capturedIdentity == currentSessionIdentity;
  }

  /// 更新当前绑定的 Bot 会话，账户或凭据变化时递增绑定版本并清空私有缓存
  ///
  /// [session] 当前已核验会话
  /// [isSessionCurrent] 检查会话是否仍为当前账户的回调
  void bindSession(
    BotSession? session, {
    required bool Function(BotSession) isSessionCurrent,
  }) {
    final changed = !_isSameSession(_session, session);
    _session = session;
    _isSessionCurrent = isSessionCurrent;
    if (changed) {
      _bindingVersion += 1;
      clearCaches();
    }
  }

  /// 清空当前账户全部内存查询缓存
  void clearCaches() {
    _templeCache.clear();
    _templeFailed.clear();
    _characterCache.clear();
    _fisheyeCache.clear();
    _icoTargetCache.clear();
    _icoTargetRequests.clear();
    _icoExpiryTimer?.cancel();
    _icoExpiryTimer = null;
    _scheduledIcoExpiry = null;
    _icoCatalog = null;
    _icoCatalogLoadedAt = null;
    _notifySafe();
  }

  /// 读取已缓存的圣殿资料，空值表示尚未查询或已确认未持有
  ///
  /// [characterId] 角色 ID
  BotTempleOption? cachedTemple(int characterId) =>
      _templeCache[characterId]?.temple;

  /// 判断圣殿 ID 是否已有查询结果
  ///
  /// [characterId] 角色 ID
  bool hasTempleCache(int characterId) => _templeCache.containsKey(characterId);

  /// 将已核对归属的最近圣殿用于选择回显，保留已经查询过的结果
  ///
  /// [items] 从当前账户的最近记录中选中的圣殿
  void cacheRecentTemples(Iterable<BotTempleOption> items) {
    final binding = _currentBindingOrNull();
    if (binding == null) {
      return;
    }
    for (final item in items) {
      if (item.userTemple?.userId == binding.session.userId &&
          !_templeCache.containsKey(item.characterId)) {
        _templeCache[item.characterId] = _TempleCacheEntry(item);
        _templeFailed.remove(item.characterId);
      }
    }
  }

  /// 判断圣殿 ID 最近一次读取是否失败
  ///
  /// [characterId] 角色 ID
  bool isTempleFailed(int characterId) => _templeFailed.contains(characterId);

  /// 读取已缓存的角色回显资料
  ///
  /// [characterId] 角色 ID
  /// [forFisheye] 是否读取鲤鱼之眼视图的缓存
  BotCharacterLookup? cachedCharacter(
    int characterId, {
    bool forFisheye = false,
  }) => forFisheye ? _fisheyeCache[characterId] : _characterCache[characterId];

  /// 读取已缓存的 ICO 目标和核对状态
  ///
  /// [icoId] ICO 募集记录 ID
  BotIcoLookup? cachedIcoTarget(int icoId) => _icoTargetCache[icoId];

  /// 按关键词分页搜索当前账户的圣殿并校验归属
  ///
  /// [keyword] 用户输入的搜索关键词
  /// [page] 页码，从 1 开始
  Future<BotTempleSearchPage> searchOwnTemples({
    required String keyword,
    required int page,
  }) async {
    final binding = _requireBinding();
    final result = await userRepository.fetchUserTemplePage(
      username: binding.session.username,
      page: page,
      pageSize: _batchSize,
      keyword: keyword.trim(),
    );
    _assertBindingStillCurrent(binding);
    if (result.items.any((temple) => temple.userId != binding.session.userId)) {
      throw const FormatException('圣殿资料与当前账户不一致');
    }
    final mapped = botMergeUniqueTemples(
      const [],
      result.items.map(BotTempleOption.fromUserTemple).toList(growable: false),
      reset: true,
    );
    for (final item in mapped) {
      _templeCache[item.characterId] = _TempleCacheEntry(item);
      _templeFailed.remove(item.characterId);
    }
    return BotTempleSearchPage(
      items: mapped,
      page: result.currentPage,
      totalPages: result.totalPages,
    );
  }

  /// 按角色 ID 列表以 24 为批次精准读取当前账户的圣殿
  ///
  /// 读取失败时保留同一批角色在请求发出后写入的成功结果
  ///
  /// [characterIds] 需回显的角色 ID 列表
  /// [forceRefresh] 是否忽略已有缓存重新查询
  Future<void> fetchTemplesByIds(
    Iterable<int> characterIds, {
    bool forceRefresh = false,
  }) async {
    final binding = _currentBindingOrNull();
    if (binding == null) {
      return;
    }
    final ids = characterIds
        .where((id) => id > 0)
        .toSet()
        .where(
          (id) =>
              forceRefresh ||
              (!_templeCache.containsKey(id) && !_templeFailed.contains(id)),
        )
        .toList(growable: false);
    if (ids.isEmpty) {
      return;
    }

    final previousEntries = {for (final id in ids) id: _templeCache[id]};
    var changed = false;
    for (var start = 0; start < ids.length; start += _batchSize) {
      final batch = ids.skip(start).take(_batchSize).toList(growable: false);
      try {
        final page = await userRepository.fetchUserTemplePage(
          username: binding.session.username,
          characterIds: batch,
          requireComplete: true,
        );
        if (!_isCurrent(binding.session, binding.version)) {
          return;
        }
        if (page.items.any(
          (temple) => temple.userId != binding.session.userId,
        )) {
          throw const FormatException('圣殿资料与当前账户不一致');
        }
        final byId = {
          for (final item in page.items)
            item.characterId: BotTempleOption.fromUserTemple(item),
        };
        for (final id in batch) {
          _templeCache[id] = _TempleCacheEntry(byId[id]);
          _templeFailed.remove(id);
        }
        changed = true;
      } catch (_) {
        if (!_isCurrent(binding.session, binding.version)) {
          return;
        }
        for (final id in batch) {
          // 其他查询可能已成功回填这一角色，包含已确认未持有的结果
          if (identical(previousEntries[id], _templeCache[id]) &&
              _templeFailed.add(id)) {
            changed = true;
          }
        }
      }
    }
    if (changed) {
      _notifySafe();
    }
  }

  /// 批量回显目标角色的上市状态、本人持股或幻想乡可用活股
  ///
  /// [characterIds] 目标角色 ID 列表
  /// [includeHoldings] 是否读取本人持股与固定资产上限
  /// [forFisheye] 是否读取幻想乡可用活股
  /// [forceRefresh] 是否忽略已有缓存重新读取
  Future<void> fetchCharacterStates(
    Iterable<int> characterIds, {
    bool includeHoldings = false,
    bool forFisheye = false,
    bool forceRefresh = false,
  }) async {
    final binding = _currentBindingOrNull();
    if (binding == null) {
      return;
    }
    final cache = forFisheye ? _fisheyeCache : _characterCache;
    final ids = characterIds
        .where((id) => id > 0)
        .toSet()
        .where((id) {
          if (forceRefresh) {
            return true;
          }
          final existing = cache[id];
          if (existing == null || existing.state == BotCharacterState.failed) {
            return true;
          }
          if (includeHoldings &&
              existing.state == BotCharacterState.trade &&
              (existing.userTotal == null ||
                  existing.userAmount == null ||
                  existing.sacrifices == null)) {
            return true;
          }
          return false;
        })
        .toList(growable: false);
    if (ids.isEmpty) {
      return;
    }

    var changed = false;
    for (var start = 0; start < ids.length; start += _batchSize) {
      final batch = ids.skip(start).take(_batchSize).toList(growable: false);
      try {
        final details = await _fetchCharacterStateBatch(
          binding,
          batch,
          includeHoldings: includeHoldings,
          forFisheye: forFisheye,
        );
        if (!_isCurrent(binding.session, binding.version)) {
          return;
        }
        cache.addAll(details);
        changed = true;
      } catch (_) {
        if (!_isCurrent(binding.session, binding.version)) {
          return;
        }
        for (final id in batch) {
          final previous = cache[id];
          cache[id] = BotCharacterLookup(
            characterId: id,
            name: previous?.name ?? '',
            avatarUrl: previous?.avatarUrl ?? '',
            state: BotCharacterState.failed,
          );
        }
        changed = true;
      }
    }
    if (changed) {
      _notifySafe();
    }
  }

  /// 批量核对指定角色的当前状态及持股，返回独立于共享缓存的结果
  ///
  /// [binding] 请求发起时的账户会话
  /// [ids] 本批角色 ID
  /// [includeHoldings] 是否查询本人持股及固定资产上限
  /// [forFisheye] 是否查询幻想乡可用活股
  Future<Map<int, BotCharacterLookup>> _fetchCharacterStateBatch(
    _SessionBinding binding,
    List<int> ids, {
    required bool includeHoldings,
    required bool forFisheye,
  }) async {
    final basics = await characterRepository.fetchCharacterBasicInfoList(
      ids,
      requireSuccess: true,
    );
    _assertBindingStillCurrent(binding);
    final tradeIds = [
      for (final id in ids)
        if (basics[id]?.pageType == CharacterDetailPageType.trade) id,
    ];

    Map<int, UserCharacterApiItem>? holdings;
    Map<int, int>? gensokyo;
    if (tradeIds.isNotEmpty && includeHoldings) {
      final page = await userRepository.fetchUserCharacterPage(
        username: binding.session.username,
        characterIds: tradeIds,
        requireComplete: true,
      );
      _assertBindingStillCurrent(binding);
      holdings = {for (final item in page.items) item.characterId: item};
    }
    if (tradeIds.isNotEmpty && forFisheye) {
      gensokyo = await userRepository.fetchGensokyoAmounts(tradeIds);
      _assertBindingStillCurrent(binding);
    }

    final details = <int, BotCharacterLookup>{};
    for (final id in ids) {
      final info = basics[id];
      final state = switch (info?.pageType) {
        CharacterDetailPageType.trade => BotCharacterState.trade,
        CharacterDetailPageType.ico => BotCharacterState.ico,
        _ => BotCharacterState.initial,
      };
      final isTrade = state == BotCharacterState.trade;
      final holding = holdings?[id];
      details[id] = BotCharacterLookup(
        characterId: id,
        name: info?.name ?? '',
        avatarUrl: _normalizeIcon(info?.icon ?? ''),
        state: state,
        level: isTrade ? info?.tradeHeader?.level : null,
        zeroCount: isTrade ? (info?.tradeHeader?.zeroCount ?? 0) : 0,
        userTotal: isTrade && includeHoldings
            ? (holding?.userTotal ?? 0)
            : null,
        userAmount: isTrade && includeHoldings
            ? (holding?.userAmount ?? 0)
            : null,
        sacrifices: isTrade && includeHoldings
            ? (holding?.sacrifices ?? 0)
            : null,
        gensokyoAmount: isTrade && forFisheye ? (gensokyo?[id] ?? 0) : null,
      );
    }
    return details;
  }

  /// 将搜索结果中的角色资料写入本地缓存
  ///
  /// [item] 已选中的角色资料
  /// [forFisheye] 是否写入鲤鱼之眼缓存
  void seedCharacterLookup(BotCharacterLookup item, {bool forFisheye = false}) {
    if (_currentBindingOrNull() == null) {
      return;
    }
    final cache = forFisheye ? _fisheyeCache : _characterCache;
    cache[item.characterId] = item;
  }

  /// 读取当前有效会话绑定快照，无效时返回空值
  _SessionBinding? _currentBindingOrNull() {
    final session = _session;
    final version = _bindingVersion;
    if (session == null || !_isCurrent(session, version)) {
      return null;
    }
    return _SessionBinding(session, version);
  }

  /// 读取并校验当前有效会话绑定快照
  _SessionBinding _requireBinding() {
    final binding = _currentBindingOrNull();
    if (binding == null) {
      throw const BotSessionInvalidatedException('当前托管会话不可用');
    }
    return binding;
  }

  /// 确认请求返回时仍属于发起请求时的账户会话绑定
  ///
  /// [binding] 发起请求时捕获的会话绑定快照
  void _assertBindingStillCurrent(_SessionBinding binding) {
    if (!_isCurrent(binding.session, binding.version)) {
      throw const BotSessionInvalidatedException('当前账户已变化');
    }
  }

  /// 判断指定会话与绑定版本是否仍与当前绑定一致且有效
  ///
  /// [session] 发起请求时捕获的会话
  /// [bindingVersion] 发起请求时捕获的会话绑定版本号
  bool _isCurrent(BotSession session, [int? bindingVersion]) {
    final current = _session;
    final checker = _isSessionCurrent;
    if (_disposed || current == null || checker == null) {
      return false;
    }
    if (bindingVersion != null && bindingVersion != _bindingVersion) {
      return false;
    }
    if (!_isSameSession(current, session)) {
      return false;
    }
    return checker(session);
  }

  /// 比较两个会话是否指向同一账户与凭据
  ///
  /// [a] 第一个会话
  /// [b] 第二个会话
  bool _isSameSession(BotSession? a, BotSession? b) {
    if (identical(a, b)) {
      return true;
    }
    if (a == null || b == null) {
      return false;
    }
    return a.userId == b.userId &&
        a.username == b.username &&
        a.accessToken == b.accessToken;
  }

  /// 安全通知监听方，避免在已释放状态下触发异常
  void _notifySafe() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// 标准化角色头像地址，空值保留为空字符串
  ///
  /// [raw] 原始头像地址
  String _normalizeIcon(String raw) {
    final trimmed = raw.trim();
    return trimmed.isEmpty ? '' : TinygrailAssetUrls.normalizeAvatar(trimmed);
  }

  /// 释放查询服务并取消等待中的 ICO 到期通知
  @override
  void dispose() {
    _disposed = true;
    _icoExpiryTimer?.cancel();
    super.dispose();
  }
}
