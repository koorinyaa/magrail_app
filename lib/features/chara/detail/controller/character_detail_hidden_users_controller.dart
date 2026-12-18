import 'package:dio/dio.dart';
import 'package:magrail_app/core/controller/tinygrail_paged_list_controller.dart';
import 'package:magrail_app/core/network/tinygrail_page.dart';
import 'package:magrail_app/features/chara/detail/controller/character_detail_board_page_controller.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_board_member.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';

/// 按页加载当前角色的已隐藏用户
class CharacterDetailHiddenUsersController
    extends
        TinygrailPagedListController<
          CharacterDetailBoardMember,
          CharacterDetailBoardMember
        > {
  /// 创建已隐藏用户列表控制器
  ///
  /// [repository] 角色详情仓库
  /// [characterId] 角色 ID
  /// [cancelToken] 抽屉关闭时取消未完成的查询
  CharacterDetailHiddenUsersController({
    required this._repository,
    required this._characterId,
    required this._cancelToken,
  }) : super(pageSize: CharacterDetailBoardPageController.defaultPageSize);

  final CharacterDetailRepository _repository;
  final int _characterId;
  final CancelToken _cancelToken;

  /// 从 MagrailBot 读取一页已隐藏用户
  ///
  /// [page] 从 1 开始的页码
  /// [pageSize] 每页条目数
  @override
  Future<TinygrailPage<CharacterDetailBoardMember>> requestPage({
    required int page,
    required int pageSize,
  }) {
    return _repository.fetchHiddenUserPage(
      characterId: _characterId,
      page: page,
      pageSize: pageSize,
      cancelToken: _cancelToken,
    );
  }

  /// 保留服务端的用户顺序
  ///
  /// [items] 当前页的用户
  @override
  List<CharacterDetailBoardMember> convertPageItems(
    List<CharacterDetailBoardMember> items,
  ) {
    return items;
  }
}
