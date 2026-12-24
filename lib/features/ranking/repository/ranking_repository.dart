import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:magrail_app/core/network/api_client.dart';
import 'package:magrail_app/core/network/tinygrail_page.dart';
import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/core/storage/app_preferences.dart';
import 'package:magrail_app/features/ranking/model/ranking_entry.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';

/// 排行榜仓库
class RankingRepository {
  /// 创建排行榜仓库
  ///
  /// [apiClient] Tinygrail API 客户端
  /// [preferences] 保存精炼排行预览的本地偏好设置
  const RankingRepository({
    required this._apiClient,
    required this._preferences,
  });

  /// 一级页精炼预览请求与缓存的最大条目数
  static const int refinePreviewPageSize = 5;

  // 预览缓存从成功响应时起保留 7 天，每次进入页面仍请求最新榜单
  static const Duration _refinePreviewCacheLifetime = Duration(days: 7);

  final ApiClient _apiClient;
  final AppPreferences _preferences;

  /// 同步读取有效的精炼预览缓存，空列表表示已缓存的空榜
  List<TempleRefineRankingEntry>? readRefinePreviewCache() {
    try {
      final rawCache = _preferences.refineRankingPreviewCache;
      if (rawCache == null) return null;

      final decoded = TinygrailResponseParser.asObjectMap(jsonDecode(rawCache));
      final savedAt = decoded?['UpdatedAt'];
      final rawItems = decoded?['Items'];
      final now = DateTime.now().millisecondsSinceEpoch;
      if (savedAt is! int ||
          savedAt <= 0 ||
          savedAt > now ||
          now - savedAt >= _refinePreviewCacheLifetime.inMilliseconds ||
          rawItems is! List ||
          rawItems.length > refinePreviewPageSize) {
        throw const FormatException('精炼排行缓存失效');
      }

      final items = <TempleRefineRankingEntry>[];
      final seenTempleIds = <int>{};
      for (final rawItem in rawItems) {
        final json = TinygrailResponseParser.asObjectMap(rawItem);
        final item = json == null
            ? null
            : TempleRefineRankingEntry.fromCacheJson(json);
        if (item == null ||
            item.rank != items.length + 1 ||
            !seenTempleIds.add(item.id)) {
          throw const FormatException('精炼排行缓存条目不完整');
        }
        items.add(item);
      }
      return List<TempleRefineRankingEntry>.unmodifiable(items);
    } catch (_) {
      unawaited(_persistRefinePreviewCache(null));
      return null;
    }
  }

  /// 覆盖缓存成功取得的精炼预览，空列表同样覆盖旧榜单
  ///
  /// [items] 第 1 页的精炼排行条目，最多保存前 5 条
  Future<void> cacheRefinePreview(List<TempleRefineRankingEntry> items) {
    final value = jsonEncode({
      'UpdatedAt': DateTime.now().millisecondsSinceEpoch,
      'Items': items
          .take(refinePreviewPageSize)
          .map((item) => item.toCacheJson())
          .toList(growable: false),
    });
    return _persistRefinePreviewCache(value);
  }

  /// 保存或清理预览缓存，存储失败不阻断榜单展示
  ///
  /// [value] 序列化后的预览，空值表示清理
  Future<void> _persistRefinePreviewCache(String? value) async {
    try {
      await _preferences.saveRefineRankingPreviewCache(value);
    } catch (_) {
      // 本地缓存不可用时继续使用网络结果，下次进入页面重新请求
    }
  }

  /// 获取精炼排行分页数据
  ///
  /// [page] 页码
  /// [pageSize] 每页条目数量
  /// [requireComplete] 是否校验状态码、列表和条目标识，供预览缓存使用
  Future<TinygrailPage<TempleRefineRankingEntry>> fetchRefineRankingPage({
    int page = 1,
    int pageSize = 20,
    bool requireComplete = false,
  }) async {
    final json = await _apiClient.getJson<Map<String, Object?>>(
      'chara/refine/temple/$page/$pageSize',
    );
    // 预览响应不完整时保留已有缓存，不能将缺失状态码当作成功空榜
    if (requireComplete && json['State'] is! int) {
      throw StateError('精炼排行数据格式异常');
    }
    final response =
        TinygrailResponse<TinygrailPage<TempleRefineRankingEntry>>.fromJson(
          json,
          (value) => _parseRefinePage(
            value,
            fallbackPage: page,
            requireComplete: requireComplete,
          ),
        );

    final pageData = response.value;
    if (!response.isSuccess || pageData == null) {
      throw StateError(response.message ?? '获取精炼排行失败');
    }

    return pageData;
  }

  /// 获取番市首富榜单快照或本人概览快照
  ///
  /// [sort] 榜单排序方式
  /// [mineOnly] 是否仅请求本人概览，匿名调用不得开启
  /// [expectedSessionGeneration] 发起请求时的授权会话编号，匿名时为空
  /// [cancelToken] 请求取消令牌
  Future<WealthBoardSnapshot> fetchWealthBoard({
    required WealthSortMode sort,
    bool mineOnly = false,
    int? expectedSessionGeneration,
    CancelToken? cancelToken,
  }) async {
    if (mineOnly && expectedSessionGeneration == null) {
      throw StateError('请先登录后再查看个人概览');
    }
    final queryParameters = <String, Object?>{
      'sort': sort.apiValue,
      if (mineOnly) 'mineOnly': true,
    };
    final apiResponse = await _apiClient.getJsonResponse(
      'chara/wealth',
      queryParameters: queryParameters,
      headers: const {'Cache-Control': 'no-cache'},
      expectedSessionGeneration: expectedSessionGeneration,
      cancelToken: cancelToken,
    );
    final json = TinygrailResponseParser.asObjectMap(apiResponse.data);
    if (json == null || json['State'] is! int) {
      throw StateError('资产数据格式异常');
    }
    final response = TinygrailResponse<Map<String, Object?>>.fromJson(
      json,
      TinygrailResponseParser.asObjectMap,
    );
    final valueJson = response.value;
    if (!response.isSuccess || valueJson == null) {
      throw StateError(response.message ?? '资产数据暂不可用');
    }
    if (!mineOnly && valueJson['Items'] is! List) {
      throw StateError('资产数据格式异常');
    }
    final snapshot = WealthBoardSnapshot.fromJson(
      json: valueJson,
      sessionGeneration: expectedSessionGeneration,
    );
    return expectedSessionGeneration == null
        ? snapshot.withoutPrivateData()
        : snapshot;
  }

  /// 获取本人股票持仓或圣殿资产估值明细分页数据
  ///
  /// [kind] 明细类型
  /// [page] 页码
  /// [expectedSessionGeneration] 发起请求时的授权会话编号
  /// [cancelToken] 请求取消令牌
  Future<WealthAssetLotPage> fetchWealthAssetLots({
    required WealthAssetKind kind,
    required int page,
    required int expectedSessionGeneration,
    CancelToken? cancelToken,
  }) async {
    final apiResponse = await _apiClient.getJsonResponse(
      'chara/wealth/mine/${kind.pathSegment}/$page',
      headers: const {'Cache-Control': 'no-cache'},
      expectedSessionGeneration: expectedSessionGeneration,
      cancelToken: cancelToken,
    );
    final json = TinygrailResponseParser.asObjectMap(apiResponse.data);
    if (json == null || json['State'] is! int) {
      throw StateError('估值明细格式异常');
    }
    final response = TinygrailResponse<Map<String, Object?>>.fromJson(
      json,
      TinygrailResponseParser.asObjectMap,
    );
    final valueJson = response.value;
    if (!response.isSuccess || valueJson == null) {
      throw StateError(response.message ?? '估值明细暂不可用');
    }
    final lots = WealthAssetLotPage.fromJson(valueJson);
    if (valueJson['Items'] is! List ||
        valueJson['Total'] is! int ||
        lots.total < 0 ||
        (lots.total > 0 && lots.pageSize <= 0)) {
      throw StateError('估值明细格式异常');
    }
    return lots;
  }

  /// 解析精炼排行分页
  ///
  /// [value] 响应 Value 字段
  /// [fallbackPage] 请求页码
  /// [requireComplete] 是否拒绝缺少列表、重复标识或无效条目的响应
  TinygrailPage<TempleRefineRankingEntry>? _parseRefinePage(
    Object? value, {
    required int fallbackPage,
    required bool requireComplete,
  }) {
    final valueJson = TinygrailResponseParser.asObjectMap(value);
    if (valueJson == null) {
      return null;
    }

    final currentPage = TinygrailResponseParser.asInt(valueJson['CurrentPage']);
    final resolvedPage = currentPage > 0 ? currentPage : fallbackPage;
    final itemsPerPage = TinygrailResponseParser.asInt(
      valueJson['ItemsPerPage'],
    );
    final resolvedPageSize = itemsPerPage > 0 ? itemsPerPage : 20;
    final rawItems = valueJson['Items'];
    final items = <TempleRefineRankingEntry>[];
    final seenTempleIds = <int>{};
    if (rawItems is! List) {
      if (requireComplete) return null;
    } else {
      for (var index = 0; index < rawItems.length; index += 1) {
        final itemJson = TinygrailResponseParser.asObjectMap(rawItems[index]);
        if (itemJson == null) {
          if (requireComplete) return null;
          continue;
        }
        final item = TempleRefineRankingEntry.fromJson(
          itemJson,
          rank: (resolvedPage - 1) * resolvedPageSize + index + 1,
        );
        if (requireComplete &&
            (item.id <= 0 ||
                item.characterId <= 0 ||
                item.level < 0 ||
                item.refine < 0 ||
                !seenTempleIds.add(item.id))) {
          return null;
        }
        items.add(item);
      }
    }
    return TinygrailPage<TempleRefineRankingEntry>(
      items: items,
      currentPage: resolvedPage,
      totalPages: TinygrailResponseParser.asInt(valueJson['TotalPages']),
      totalItems: TinygrailResponseParser.asInt(valueJson['TotalItems']),
      itemsPerPage: resolvedPageSize,
    );
  }
}
