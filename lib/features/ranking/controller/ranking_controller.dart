import 'package:magrail_app/core/controller/tinygrail_paged_list_controller.dart';
import 'package:magrail_app/core/network/tinygrail_page.dart';
import 'package:magrail_app/features/ranking/model/ranking_entry.dart';
import 'package:magrail_app/features/ranking/repository/ranking_repository.dart';

/// 圣殿精炼排行分页控制器
class TempleRefineRankingController
    extends
        TinygrailPagedListController<
          TempleRefineRankingEntry,
          TempleRefineRankingEntry
        > {
  /// 创建圣殿精炼排行分页控制器
  ///
  /// [repository] 排行榜仓库
  /// [pageSize] 每页条目数量
  TempleRefineRankingController({
    required this._repository,
    super.pageSize = defaultPageSize,
  });

  /// 精炼排行默认分页数量
  static const int defaultPageSize = 20;

  final RankingRepository _repository;

  /// 请求精炼排行分页数据
  ///
  /// [page] 页码
  /// [pageSize] 每页条目数量
  @override
  Future<TinygrailPage<TempleRefineRankingEntry>> requestPage({
    required int page,
    required int pageSize,
  }) {
    return _repository.fetchRefineRankingPage(page: page, pageSize: pageSize);
  }

  /// 转换精炼排行展示条目
  ///
  /// [items] 接口返回条目
  @override
  List<TempleRefineRankingEntry> convertPageItems(
    List<TempleRefineRankingEntry> items,
  ) {
    return items;
  }
}
