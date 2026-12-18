import 'package:dio/dio.dart';
import 'package:magrail_app/core/network/api_client.dart';
import 'package:magrail_app/core/network/tinygrail_page.dart';
import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/features/bot/repository/bot_repository.dart';
import 'package:magrail_app/features/chara/tower/model/tower_api_item.dart';
import 'package:magrail_app/features/chara/tower/model/tower_log_api_item.dart';
import 'package:magrail_app/features/chara/tower/model/tower_log_archive_page.dart';

/// 通天塔仓库
class TowerRepository {
  /// 创建通天塔仓库
  ///
  /// [apiClient] Tinygrail API 客户端
  /// [botRepository] 用于读取通天塔日志归档的 Bot 仓库
  const TowerRepository({
    required this._apiClient,
    required this._botRepository,
  });

  final ApiClient _apiClient;
  final BotRepository _botRepository;

  /// 获取通天塔角色列表
  ///
  /// [page] 页码
  /// [pageSize] 每页条目数量
  Future<List<TowerApiItem>> fetchTowerItems({
    int page = 1,
    int pageSize = 24,
  }) async {
    final json = await _apiClient.getJson<Map<String, Object?>>(
      'chara/babel/$page/$pageSize',
    );
    final response = TinygrailResponse<List<TowerApiItem>>.fromJson(
      json,
      (value) =>
          TinygrailResponseParser.asObjectList(value, TowerApiItem.fromJson),
    );

    if (!response.isSuccess) {
      throw StateError(response.message ?? '获取通天塔数据失败');
    }

    return response.value ?? const <TowerApiItem>[];
  }

  /// 获取通天塔日志分页数据
  ///
  /// [page] 页码
  /// [pageSize] 每页条目数量
  /// [cancelToken] 用于取消本次查询，可为空
  Future<TinygrailPage<TowerLogApiItem>> fetchTowerLogPage({
    int page = 1,
    int pageSize = 30,
    CancelToken? cancelToken,
  }) async {
    final json = await _apiClient.getJson<Map<String, Object?>>(
      'chara/star/log/$page/$pageSize',
      cancelToken: cancelToken,
    );
    final response = TinygrailResponse<TinygrailPage<TowerLogApiItem>>.fromJson(
      json,
      (value) {
        final valueJson = TinygrailResponseParser.asObjectMap(value);
        if (valueJson == null) {
          return null;
        }
        return TinygrailPage.fromJson(valueJson, TowerLogApiItem.fromJson);
      },
    );

    if (!response.isSuccess || response.value == null) {
      throw StateError(response.message ?? '获取通天塔日志失败');
    }

    return response.value!;
  }

  /// 从 Bot 读取符合筛选条件的通天塔归档日志
  ///
  /// [characterId] 角色 ID，可为空，角色 ID 和日志类型至少提供一项
  /// [type] 日志类型，0 为星之力，可为空
  /// [cursor] 由相同筛选条件的上一页返回，查首页时为空
  /// [cancelToken] 用于取消本次查询，可为空
  Future<TowerLogArchivePage> fetchTowerLogArchivePage({
    int? characterId,
    int? type,
    String? cursor,
    CancelToken? cancelToken,
  }) async {
    final json = await _botRepository.fetchTowerLogArchivePage(
      characterId: characterId,
      type: type,
      cursor: cursor,
      cancelToken: cancelToken,
    );
    return TowerLogArchivePage.fromJson(
      json,
      characterId: characterId,
      type: type,
    );
  }
}
