import 'package:magrail_app/core/network/tinygrail_response.dart';

/// Tinygrail 通用分页数据
class TinygrailPage<T> {
  /// 创建 Tinygrail 通用分页数据
  ///
  /// [items] 当前页条目
  /// [currentPage] 当前页码
  /// [totalPages] 总页数
  /// [totalItems] 总条目数
  /// [itemsPerPage] 每页条目数量
  /// [hasNextPage] 是否还有下一页，接口未提供时为空
  /// [snapshotId] 后续页沿用的快照 ID，可为空
  const TinygrailPage({
    required this.items,
    required this.currentPage,
    required this.totalPages,
    required this.totalItems,
    required this.itemsPerPage,
    this.hasNextPage,
    this.snapshotId,
  });

  /// 当前页条目
  final List<T> items;

  /// 当前页码
  final int currentPage;

  /// 总页数
  final int totalPages;

  /// 总条目数
  final int totalItems;

  /// 每页条目数量
  final int itemsPerPage;

  /// 是否还有下一页，接口未提供时为空
  final bool? hasNextPage;

  /// 后续页沿用的快照 ID
  final int? snapshotId;

  /// 从 JSON 创建 Tinygrail 通用分页数据
  ///
  /// [json] 原始分页 JSON
  /// [itemFromJson] 分页条目转换函数
  factory TinygrailPage.fromJson(
    Map<String, Object?> json,
    T Function(Map<String, Object?> json) itemFromJson,
  ) {
    final hasNextPage = json['HasNextPage'];
    final snapshotId = TinygrailResponseParser.asInt(json['SnapshotId']);
    return TinygrailPage(
      items:
          TinygrailResponseParser.asObjectList(json['Items'], itemFromJson) ??
          <T>[],
      currentPage: TinygrailResponseParser.asInt(json['CurrentPage']),
      totalPages: TinygrailResponseParser.asInt(json['TotalPages']),
      totalItems: TinygrailResponseParser.asInt(json['TotalItems']),
      itemsPerPage: TinygrailResponseParser.asInt(json['ItemsPerPage']),
      hasNextPage: hasNextPage is bool ? hasNextPage : null,
      snapshotId: snapshotId > 0 ? snapshotId : null,
    );
  }
}
