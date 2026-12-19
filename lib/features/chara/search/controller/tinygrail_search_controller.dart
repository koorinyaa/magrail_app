import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/core/utils/user_error_message.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_search_item.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';
import 'package:magrail_app/features/chara/search/model/tinygrail_search_keyword.dart';
import 'package:magrail_app/features/ico/model/ico_character_entry.dart';
import 'package:magrail_app/features/ico/repository/ico_character_repository.dart';
import 'package:magrail_app/features/user/model/user_search_result.dart';
import 'package:magrail_app/features/user/model/user_temple_api_item.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

/// 小圣杯角色、ICO、用户与圣殿搜索状态
class TinygrailSearchController extends ChangeNotifier {
  /// 创建小圣杯搜索控制器
  ///
  /// [characterRepository] 角色详情仓库
  /// [userRepository] 用户仓库
  /// [icoRepository] ICO 角色仓库
  TinygrailSearchController({
    required this._characterRepository,
    required this._userRepository,
    required this._icoRepository,
  });

  final CharacterDetailRepository _characterRepository;
  final UserRepository _userRepository;
  final IcoCharacterRepository _icoRepository;
  // 输入变化、来源切换和页面关闭后，旧请求不再发布结果
  var _requestId = 0;
  var _disposed = false;
  var _searchKeyword = const TinygrailSearchKeyword(
    keyword: '',
    scope: TinygrailSearchScope.all,
  );
  var _isSearching = false;
  var _hasSearched = false;
  var _characterError = '';
  var _templeError = '';
  List<CharacterDetailSearchItem> _characters = const [];
  List<IcoCharacterEntry> _icoCharacters = const [];
  List<UserTempleApiItem> _temples = const [];
  UserSearchResult? _exactUser;
  List<UserSearchResult> _botUsers = const [];
  List<UserSearchResult> _users = const [];

  /// 是否正在等待当前搜索请求
  bool get isSearching => _isSearching;

  /// 当前输入提取后的关键词与查询范围
  TinygrailSearchKeyword get searchKeyword => _searchKeyword;

  /// 是否完成当前关键词搜索
  bool get hasSearched => _hasSearched;

  /// 角色搜索失败文案
  String get characterError => _characterError;

  /// 圣殿搜索失败文案
  String get templeError => _templeError;

  /// 角色搜索结果
  List<CharacterDetailSearchItem> get characters => _characters;

  /// 本地匹配的 ICO 角色，展示在普通角色之前
  List<IcoCharacterEntry> get icoCharacters => _icoCharacters;

  /// 当前用户的圣殿搜索结果
  List<UserTempleApiItem> get temples => _temples;

  /// 合并去重后的用户资料，精确匹配优先，最多显示 5 人
  List<UserSearchResult> get users => _users;

  /// 是否存在可展示的搜索结果
  bool get hasResults =>
      _icoCharacters.isNotEmpty ||
      _characters.isNotEmpty ||
      _temples.isNotEmpty ||
      _users.isNotEmpty;

  /// 按关键词范围并发查询角色、ICO、用户与当前用户圣殿
  ///
  /// [rawKeyword] 搜索框关键词，空值仅查询默认角色列表
  /// [currentUsername] 当前用户 BGM ID，用于查询自己的圣殿
  Future<void> search({
    required String rawKeyword,
    required String currentUsername,
  }) async {
    reset(rawKeyword: rawKeyword);
    final requestId = _requestId;
    final searchKeyword = _searchKeyword;
    final keyword = searchKeyword.keyword;
    _isSearching = true;
    notifyListeners();

    // 每个请求立即接入异常处理，避免并发请求提前失败时产生未处理异常
    await Future.wait<void>([
      if (searchKeyword.searchCharacters) _searchCharacters(requestId, keyword),
      if (searchKeyword.searchCharacters && keyword.isNotEmpty)
        _searchIcoCharacters(requestId, keyword),
      if (searchKeyword.searchCharacters &&
          keyword.isNotEmpty &&
          currentUsername.isNotEmpty)
        _searchTemples(requestId, keyword, currentUsername),
      if (searchKeyword.searchUsers && keyword.isNotEmpty)
        _searchUser(requestId, keyword),
      if (searchKeyword.searchUsers && keyword.isNotEmpty)
        _searchBotUsers(requestId, keyword),
    ]);
    if (!_isCurrent(requestId)) {
      return;
    }

    // 同一角色同时出现在两个接口时，优先展示 ICO 资料
    final seenIds = _icoCharacters.map((item) => item.characterId).toSet();
    _characters = _characters
        .where((item) => seenIds.add(item.characterId))
        .toList(growable: false);
    _mergeUsers();
    _isSearching = false;
    _hasSearched = true;
    notifyListeners();
  }

  /// 清空搜索结果，忽略尚未返回的搜索响应
  ///
  /// [rawKeyword] 新的搜索框输入，用于同步当前查询范围
  void reset({String rawKeyword = ''}) {
    _requestId += 1;
    _searchKeyword = TinygrailSearchKeyword.parse(rawKeyword);
    _isSearching = false;
    _hasSearched = false;
    _characterError = '';
    _templeError = '';
    _characters = const [];
    _icoCharacters = const [];
    _temples = const [];
    _exactUser = null;
    _botUsers = const [];
    _users = const [];
    notifyListeners();
  }

  /// 释放搜索状态并阻止旧请求发布结果
  @override
  void dispose() {
    _disposed = true;
    _requestId += 1;
    super.dispose();
  }

  /// 查询角色并记录当前请求的失败状态
  ///
  /// [requestId] 搜索请求编号，用于忽略过时的搜索结果
  /// [keyword] 角色 ID 或名称
  Future<void> _searchCharacters(int requestId, String keyword) async {
    try {
      final items = await _characterRepository.searchCharacters(
        keyword,
        allowEmptyKeyword: true,
      );
      if (_isCurrent(requestId)) {
        _characters = items;
      }
    } catch (error) {
      if (_isCurrent(requestId)) {
        _characterError = resolveUserErrorMessage(error, fallback: '搜索角色失败');
      }
    }
  }

  /// 获取完整 ICO 列表并按角色名称或 ID 筛选，失败时不影响其他结果
  ///
  /// [requestId] 搜索请求编号，用于忽略过时的搜索结果
  /// [keyword] 已解析的角色 ID 或名称
  Future<void> _searchIcoCharacters(int requestId, String keyword) async {
    try {
      final items = await _icoRepository.fetchEndingSoonCharacters(
        strictIdentity: true,
      );
      if (!_isCurrent(requestId)) {
        return;
      }
      final query = keyword.toLowerCase();
      final seenIds = <int>{};
      _icoCharacters = items
          .where((item) {
            final matches =
                item.characterId.toString().contains(query) ||
                TinygrailFormatters.decodeHtmlEntities(
                  item.name,
                ).toLowerCase().contains(query);
            return item.characterId > 0 &&
                matches &&
                seenIds.add(item.characterId);
          })
          .toList(growable: false);
    } catch (_) {
      // ICO 查询失败时静默忽略，保留其他接口的搜索结果
    }
  }

  /// 查询当前用户圣殿并记录当前请求的失败状态
  ///
  /// [requestId] 搜索请求编号，用于忽略过时的搜索结果
  /// [keyword] 角色 ID 或名称
  /// [username] 当前用户 BGM ID
  Future<void> _searchTemples(
    int requestId,
    String keyword,
    String username,
  ) async {
    try {
      final page = await _userRepository.fetchUserTemplePage(
        username: username,
        keyword: keyword,
        pageSize: 12,
      );
      if (_isCurrent(requestId)) {
        _temples = page.items;
      }
    } catch (error) {
      if (_isCurrent(requestId)) {
        _templeError = resolveUserErrorMessage(error, fallback: '搜索圣殿失败');
      }
    }
  }

  /// 精确查询小圣杯用户，失败时静默忽略
  ///
  /// [requestId] 搜索请求编号，用于忽略过时的搜索结果
  /// [username] BGM ID
  Future<void> _searchUser(int requestId, String username) async {
    try {
      final profile = await _userRepository.findUserProfile(username: username);
      if (_isCurrent(requestId)) {
        _exactUser = profile == null
            ? null
            : UserSearchResult.fromProfile(profile);
      }
    } catch (_) {
      // 用户查询失败时不影响其他搜索结果，也不显示提示
    }
  }

  /// 按关键词查询 Bot 用户目录，失败时静默忽略
  ///
  /// [requestId] 搜索请求编号，用于忽略过时的搜索结果
  /// [keyword] 用户名或昵称关键词
  Future<void> _searchBotUsers(int requestId, String keyword) async {
    try {
      final items = await _userRepository.searchBotUsers(keyword);
      if (_isCurrent(requestId)) {
        _botUsers = items;
      }
    } catch (_) {
      // Bot 用户目录不可用时仍展示小圣杯查询结果
    }
  }

  /// 优先保留精确匹配资料，按用户身份去重后限制展示人数
  void _mergeUsers() {
    final users = <UserSearchResult>[];
    for (final item in [?_exactUser, ..._botUsers]) {
      if (item.username.isEmpty) {
        continue;
      }
      final duplicate = users.any((existing) {
        if (existing.userId != null && item.userId != null) {
          return existing.userId == item.userId;
        }
        return existing.username.toLowerCase() == item.username.toLowerCase();
      });
      if (!duplicate) {
        users.add(item);
        if (users.length == 5) {
          break;
        }
      }
    }
    _users = List<UserSearchResult>.unmodifiable(users);
  }

  /// 判断搜索结果是否仍属于当前任务
  ///
  /// [requestId] 搜索请求编号，用于忽略过时的搜索结果
  bool _isCurrent(int requestId) => !_disposed && requestId == _requestId;
}
