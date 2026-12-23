import 'package:dio/dio.dart';
import 'package:magrail_app/core/network/api_client.dart';
import 'package:magrail_app/core/network/tinygrail_page.dart';
import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/features/ranking/model/ranking_entry.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';

/// 排行榜仓库
class RankingRepository {
  /// 创建排行榜仓库
  ///
  /// [apiClient] Tinygrail API 客户端
  const RankingRepository({required this._apiClient});

  final ApiClient _apiClient;

  /// 获取精炼排行分页数据
  ///
  /// [page] 页码
  /// [pageSize] 每页条目数量
  Future<TinygrailPage<TempleRefineRankingEntry>> fetchRefineRankingPage({
    int page = 1,
    int pageSize = 20,
  }) async {
    final json = await _apiClient.getJson<Map<String, Object?>>(
      'chara/refine/temple/$page/$pageSize',
    );
    final response =
        TinygrailResponse<TinygrailPage<TempleRefineRankingEntry>>.fromJson(
          json,
          (value) => _parseRefinePage(value, fallbackPage: page),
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
  TinygrailPage<TempleRefineRankingEntry>? _parseRefinePage(
    Object? value, {
    required int fallbackPage,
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
    if (rawItems is List) {
      for (var index = 0; index < rawItems.length; index += 1) {
        final itemJson = TinygrailResponseParser.asObjectMap(rawItems[index]);
        if (itemJson == null) {
          continue;
        }
        items.add(
          TempleRefineRankingEntry.fromJson(
            itemJson,
            rank: (resolvedPage - 1) * resolvedPageSize + index + 1,
          ),
        );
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
