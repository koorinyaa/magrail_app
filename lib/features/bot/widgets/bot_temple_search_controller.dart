import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:magrail_app/features/bot/model/bot_models.dart';

import 'bot_lookup_service.dart';

/// 管理同一账户的圣殿关键词搜索与分页
class BotTempleSearchController extends ChangeNotifier {
  /// 创建圣殿搜索控制器，首次查询由调用方发起
  ///
  /// [lookup] 小圣杯圣殿查询服务
  /// [sessionIdentity] 打开选择器时的会话标识
  BotTempleSearchController({
    required this._lookup,
    required this._sessionIdentity,
  });

  final BotLookupService _lookup;
  final Object? _sessionIdentity;
  Timer? _debounce;
  var _keyword = '';
  var _items = const <BotTempleOption>[];
  var _page = 1;
  var _hasMore = false;
  var _loading = false;
  var _error = '';
  var _requestId = 0;
  var _disposed = false;

  /// 当前关键词已加载的圣殿
  List<BotTempleOption> get items => _items;

  /// 当前结果是否还有下一页
  bool get hasMore => _hasMore;

  /// 是否正在等待或执行当前查询
  bool get loading => _loading;

  /// 搜索失败时的提示文案
  String get error => _error;

  bool get _isCurrent =>
      !_disposed && _lookup.isSessionIdentityCurrent(_sessionIdentity);

  /// 忽略旧关键词的搜索结果，从第一页查询新关键词
  ///
  /// [keyword] 搜索输入内容
  /// [immediate] 是否立即查询，输入时默认等待短暂停顿
  void updateQuery(String keyword, {bool immediate = false}) {
    if (!_isCurrent) {
      return;
    }
    _debounce?.cancel();
    _requestId += 1;
    _keyword = keyword;
    _items = const [];
    _page = 1;
    _hasMore = false;
    _loading = true;
    _error = '';
    if (immediate) {
      unawaited(_loadPage(1));
    } else {
      notifyListeners();
      _debounce = Timer(
        const Duration(milliseconds: 350),
        () => unawaited(_loadPage(1)),
      );
    }
  }

  /// 在当前页加载成功后追加下一页
  void loadNextPage() {
    if (_hasMore && !_loading && _error.isEmpty) {
      unawaited(_loadPage(_page + 1));
    }
  }

  /// 重试失败的页，并保留已经加载的圣殿
  void retry() {
    if (!_loading && _error.isNotEmpty) {
      unawaited(_loadPage(_hasMore ? _page + 1 : 1));
    }
  }

  /// 查询指定页，关键词或账户变化后忽略查询结果
  ///
  /// [page] 从 1 开始的查询页码
  Future<void> _loadPage(int page) async {
    if (!_isCurrent) {
      return;
    }
    final requestId = ++_requestId;
    final keyword = _keyword;
    _loading = true;
    _error = '';
    notifyListeners();
    try {
      final result = await _lookup.searchOwnTemples(
        keyword: keyword,
        page: page,
      );
      if (!_isCurrent || requestId != _requestId) {
        return;
      }
      if (result.hasMore && result.page != page) {
        throw const FormatException('圣殿列表页码无效');
      }
      _items = botMergeUniqueTemples(_items, result.items, reset: page == 1);
      _page = result.page;
      _hasMore = result.hasMore;
    } catch (_) {
      if (!_isCurrent || requestId != _requestId) {
        return;
      }
      _error = '圣殿列表暂时无法读取';
    }
    _loading = false;
    notifyListeners();
  }

  /// 停止防抖计时并忽略尚未完成的查询
  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }
}
