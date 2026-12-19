import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';

/// 判断两个时间是否是相邻计划采样点，供折线跳过缺少记录的时段
///
/// [previous] 较早的计划采样时间
/// [next] 较晚的计划采样时间
bool areAdjacentTopWeekSlots(DateTime previous, DateTime next) {
  // 按 MagrailBot 的采集计划判断相邻时间，周末部分时段的采样间隔更短
  final beijing = TinygrailFormatters.beijingCalendarTime(previous);
  final interval = switch ((beijing.weekday, beijing.hour, beijing.minute)) {
    (DateTime.friday, 23, _) => 30,
    (DateTime.saturday, < 18, _) => 30,
    (DateTime.saturday, < 22, _) => 10,
    (DateTime.saturday, 22, _) || (DateTime.saturday, 23, < 30) => 5,
    (DateTime.saturday, _, _) => 1,
    (DateTime.sunday, 0, < 30) => 5,
    _ => 60,
  };
  return next.difference(previous) == Duration(minutes: interval);
}

/// 单个角色在一份每周萌王榜单中的记录
class CharacterTopWeekSample {
  /// 创建指定角色的一次上榜记录
  ///
  /// [slot] 计划采样时间
  /// [observedAt] 实际采样时间
  /// [rank] 总榜名次
  /// [price] 当前评估价
  /// [extra] 溢出金额
  /// [auctionShares] 竞拍股数
  /// [valhallaShares] 英灵殿股数，可为负值
  /// [bidderCount] 竞拍人数
  const CharacterTopWeekSample._({
    required this.slot,
    required this.observedAt,
    required this.rank,
    required this.price,
    required this.extra,
    required this.auctionShares,
    required this.valhallaShares,
    required this.bidderCount,
  });

  /// 计划采样时间，用于图表定位
  final DateTime slot;

  /// 实际采样时间
  final DateTime observedAt;

  /// 当时在总榜中的名次
  final int rank;

  /// 接口返回的当前评估价，保留十进制文本供详情展示
  final String price;

  /// 接口返回的溢出金额，保留十进制文本供详情展示
  final String extra;

  /// 竞拍股数
  final int auctionShares;

  /// 英灵殿股数，可为负值
  final int valhallaShares;

  /// 竞拍人数
  final int bidderCount;

  /// 从按角色过滤的快照读取数据
  ///
  /// [json] 含采样时间和一条角色记录的快照
  /// [characterId] 本次查询的角色 ID
  factory CharacterTopWeekSample.fromJson(
    Map<String, Object?> json, {
    required int characterId,
  }) {
    final entries = json['entries'];
    final entry = entries is List && entries.length == 1
        ? TinygrailResponseParser.asObjectMap(entries.single)
        : null;
    final slot = _readTime(json['slot']);
    final observedAt = _readTime(json['observedAt']);
    if (entry == null ||
        entry['characterId'] != '$characterId' ||
        slot == null ||
        observedAt == null) {
      throw const FormatException('萌王快照缺少当前角色或采样时间');
    }
    return CharacterTopWeekSample._(
      slot: slot,
      observedAt: observedAt,
      rank: _readCount(entry['rank'], minimum: 1),
      price: _readAmount(entry['price']),
      extra: _readAmount(entry['extra']),
      auctionShares: _readCount(entry['auctionShares']),
      // 英灵殿股数允许为负，仅校验整数类型，其他统计值仍保留各自下限
      valhallaShares: _readCount(entry['valhallaShares'], minimum: null),
      bidderCount: _readCount(entry['bidderCount']),
    );
  }

  /// 读取接口中的带时区时间
  ///
  /// [value] RFC 3339 时间字符串
  static DateTime? _readTime(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toUtc() : null;

  /// 读取整数统计值
  ///
  /// [value] 接口原始整数
  /// [minimum] 允许的最小值，可为空，为空时仅校验整数类型
  static int _readCount(Object? value, {int? minimum = 0}) {
    if (value is! int || (minimum != null && value < minimum)) {
      throw const FormatException('萌王快照的计数无效');
    }
    return value;
  }

  /// 校验金额格式并保留原文，供详情精确显示
  ///
  /// [value] 接口返回的十进制字符串
  static String _readAmount(Object? value) {
    if (value is! String ||
        !RegExp(r'^-?[0-9]+(?:\.[0-9]+)?$').hasMatch(value) ||
        double.tryParse(value)?.isFinite != true) {
      throw const FormatException('萌王快照的金额无效');
    }
    return value;
  }
}

/// 指定角色的萌王记录接口分页
class CharacterTopWeekPage {
  /// 创建一页上榜记录并保存下一页游标
  ///
  /// [samples] 当前页的快照
  /// [nextCursor] 下一页游标，可为空
  const CharacterTopWeekPage._(this.samples, this.nextCursor);

  /// 按计划采样时间倒序排列的快照
  final List<CharacterTopWeekSample> samples;

  /// 查询更早快照的游标，末页为空
  final String? nextCursor;

  /// 从接口响应读取一页记录
  ///
  /// [json] 接口响应体
  /// [characterId] 本次查询的角色 ID
  factory CharacterTopWeekPage.fromJson(
    Map<String, Object?> json, {
    required int characterId,
  }) {
    final items = json['items'];
    final nextCursor = json['nextCursor'];
    if (items is! List ||
        (nextCursor != null && (nextCursor is! String || items.isEmpty))) {
      throw const FormatException('萌王记录分页格式无效');
    }
    final samples = items
        .map((item) {
          final sample = TinygrailResponseParser.asObjectMap(item);
          if (sample == null) {
            throw const FormatException('萌王快照格式无效');
          }
          return CharacterTopWeekSample.fromJson(
            sample,
            characterId: characterId,
          );
        })
        .toList(growable: false);
    return CharacterTopWeekPage._(samples, nextCursor as String?);
  }
}
