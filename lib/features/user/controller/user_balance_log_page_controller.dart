import 'package:magrail_app/core/controller/tinygrail_paged_list_controller.dart';
import 'package:magrail_app/core/network/tinygrail_page.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_basic_info.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';
import 'package:magrail_app/features/user/model/user_balance_log_api_item.dart';
import 'package:magrail_app/features/user/model/user_balance_log_entry.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

/// 用户资金日志二级页面控制器
class UserBalanceLogPageController
    extends
        TinygrailPagedListController<
          UserBalanceLogEntry,
          UserBalanceLogApiItem
        > {
  /// 创建用户资金日志二级页面控制器
  ///
  /// [repository] 用户仓库
  /// [characterRepository] 批量查询角色名称和头像的仓库
  /// [pageSize] 每页日志数量
  UserBalanceLogPageController({
    required this._repository,
    required this._characterRepository,
    super.pageSize = defaultPageSize,
  });

  /// 用户资金日志默认分页数量
  static const int defaultPageSize = 50;

  final UserRepository _repository;
  final CharacterDetailRepository _characterRepository;

  /// 请求用户资金日志分页数据
  ///
  /// [page] 页码
  /// [pageSize] 每页日志数量
  @override
  Future<TinygrailPage<UserBalanceLogApiItem>> requestPage({
    required int page,
    required int pageSize,
  }) {
    return _repository.fetchUserBalanceLogPage(page: page, pageSize: pageSize);
  }

  /// 转换日志描述，并为当页的角色胶囊发起一次独立查询
  ///
  /// [items] 接口返回日志条目
  @override
  List<UserBalanceLogEntry> convertPageItems(
    List<UserBalanceLogApiItem> items,
  ) {
    final descriptions = items
        .map(UserBalanceLogEntry.parseDescription)
        .toList();
    final characterIds = {
      for (final description in descriptions)
        for (final part in description) ?part.characterId,
    };
    final characters = characterIds.isEmpty
        ? null
        : UserBalanceLogCharacterLookup(_loadCharacters(characterIds.toList()));
    return [
      for (var index = 0; index < items.length; index++)
        UserBalanceLogEntry(
          item: items[index],
          description: descriptions[index],
          characters:
              descriptions[index].any((part) => part.characterId != null)
              ? characters
              : null,
        ),
    ];
  }

  /// 读取角色胶囊的资料，查询失败时由胶囊显示角色 ID 和占位头像
  ///
  /// [ids] 当页引用的角色 ID
  Future<Map<int, CharacterDetailBasicInfo>> _loadCharacters(
    List<int> ids,
  ) async {
    try {
      return await _characterRepository.fetchCharacterBasicInfoList(ids);
    } catch (_) {
      return const {};
    }
  }
}
