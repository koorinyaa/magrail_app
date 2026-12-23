import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';

/// 番市首富排序方式
enum WealthSortMode {
  /// 按总资产排序
  assets(apiValue: 'assets', label: '总资产'),

  /// 按税前周股息排序
  dividend(apiValue: 'dividend', label: '税前股息');

  /// 创建番市首富排序方式
  ///
  /// [apiValue] 服务端 sort 查询参数值
  /// [label] 界面展示名称
  const WealthSortMode({required this.apiValue, required this.label});

  /// 服务端 sort 查询参数值
  final String apiValue;

  /// 界面展示名称
  final String label;
}

/// 资产榜较昨日排名变化类型
enum WealthRankChangeKind {
  /// 缺少有效的昨日排名数据
  unknown,

  /// 明确无昨日排名且当前位列资产榜前 100 名
  newlyListed,

  /// 与昨日排名一致
  steady,

  /// 较昨日排名上升
  up,

  /// 较昨日排名下降
  down,
}

/// 资产榜较昨日排名变化
final class WealthRankChange {
  /// 创建资产榜排名变化
  ///
  /// [kind] 变化类型
  /// [delta] 排名变化绝对值，仅上升或下降时有效
  const WealthRankChange({required this.kind, this.delta = 0});

  /// 无有效变化数据的常量
  static const WealthRankChange unknown = WealthRankChange(
    kind: WealthRankChangeKind.unknown,
  );

  /// 变化类型
  final WealthRankChangeKind kind;

  /// 排名变化绝对值，仅上升或下降时有效
  final int delta;

  /// 仅在新上榜、排名上升或排名下降时显示标签
  bool get isVisible => switch (kind) {
    WealthRankChangeKind.newlyListed ||
    WealthRankChangeKind.up ||
    WealthRankChangeKind.down => true,
    WealthRankChangeKind.steady || WealthRankChangeKind.unknown => false,
  };
}

/// 本人冻结资金分项
final class WealthFunds {
  /// 创建本人冻结资金分项
  ///
  /// [bids] 买入委托冻结金额，可为空
  /// [ico] 进行中的 ICO 冻结金额，可为空
  /// [auctions] 本周竞拍冻结金额，可为空
  const WealthFunds({
    required this.bids,
    required this.ico,
    required this.auctions,
  });

  /// 买入委托冻结金额，可为空
  final double? bids;

  /// 进行中的 ICO 冻结金额，可为空
  final double? ico;

  /// 本周竞拍冻结金额，可为空
  final double? auctions;

  /// 从 JSON 解析冻结资金分项
  ///
  /// [json] 服务端 Funds 字段 JSON
  factory WealthFunds.fromJson(Map<String, Object?> json) {
    return WealthFunds(
      bids: _asNullableDouble(json['Bids']),
      ico: _asNullableDouble(json['Ico']),
      auctions: _asNullableDouble(json['Auctions']),
    );
  }
}

/// 番市首富玩家条目
final class WealthPlayerEntry {
  /// 创建番市首富玩家条目
  ///
  /// [name] 玩家账号名
  /// [nickname] 玩家昵称
  /// [avatar] 玩家头像地址
  /// [assetRank] 总资产排名，可为空
  /// [dividendRank] 税前周股息排名，可为空
  /// [lastIndex] 昨日资产排名，0 表示明确新上榜，缺失时为空
  /// [assets] 总资产，可为空
  /// [balance] 可用余额，可为空
  /// [frozen] 冻结资金，可为空
  /// [stocks] 股票持仓估值，可为空
  /// [temples] 圣殿资产估值，可为空
  /// [share] 税前周股息，可为空
  /// [stockDividend] 持股股息，可为空
  /// [templeDividend] 圣殿股息，可为空
  /// [taxReturn] 新股返税，可为空
  /// [tax] 个人所得税，可为空
  const WealthPlayerEntry({
    required this.name,
    required this.nickname,
    required this.avatar,
    required this.assetRank,
    required this.dividendRank,
    required this.lastIndex,
    required this.assets,
    required this.balance,
    required this.frozen,
    required this.stocks,
    required this.temples,
    required this.share,
    required this.stockDividend,
    required this.templeDividend,
    required this.taxReturn,
    required this.tax,
  });

  /// 玩家账号名
  final String name;

  /// 玩家昵称
  final String nickname;

  /// 玩家头像地址
  final String avatar;

  /// 总资产排名，可为空
  final int? assetRank;

  /// 税前周股息排名，可为空
  final int? dividendRank;

  /// 昨日资产排名，0 表示明确无昨日排名，缺失时为空
  final int? lastIndex;

  /// 总资产，可为空
  final double? assets;

  /// 可用余额，可为空
  final double? balance;

  /// 冻结资金，可为空
  final double? frozen;

  /// 股票持仓估值，可为空
  final double? stocks;

  /// 圣殿资产估值，可为空
  final double? temples;

  /// 税前周股息，可为空
  final double? share;

  /// 持股股息，可为空
  final double? stockDividend;

  /// 圣殿股息，可为空
  final double? templeDividend;

  /// 新股返税，可为空
  final double? taxReturn;

  /// 个人所得税，可为空
  final double? tax;

  /// 玩家展示名称，昵称为空时回退至账号名
  String get displayName {
    final decoded = TinygrailFormatters.decodeHtmlEntities(nickname).trim();
    if (decoded.isNotEmpty) {
      return decoded;
    }
    final trimmedName = name.trim();
    return trimmedName.isNotEmpty ? trimmedName : '未命名玩家';
  }

  /// 预计税后收入，仅在税前股息与个人所得税均存在时计算
  double? get estimatedAfterTaxDividend {
    final currentShare = share;
    final currentTax = tax;
    if (currentShare == null || currentTax == null) {
      return null;
    }
    return currentShare - currentTax;
  }

  /// 读取指定榜单的名次
  ///
  /// [sortMode] 当前榜单
  int? rankForSort(WealthSortMode sortMode) {
    return switch (sortMode) {
      WealthSortMode.assets => assetRank,
      WealthSortMode.dividend => dividendRank,
    };
  }

  /// 读取指定榜单的总资产或税前股息
  ///
  /// [sortMode] 当前榜单
  double? primaryAmountForSort(WealthSortMode sortMode) {
    return switch (sortMode) {
      WealthSortMode.assets => assets,
      WealthSortMode.dividend => share,
    };
  }

  /// 计算资产榜较昨日变化，股息榜不使用该指标
  WealthRankChange get assetRankChange {
    final previous = lastIndex;
    final current = assetRank;
    if (previous == null || previous < 0 || current == null || current <= 0) {
      return WealthRankChange.unknown;
    }
    // 只有明确 0 且名列资产榜前 100 名时才标为新上榜
    if (previous == 0) {
      return current <= 100
          ? const WealthRankChange(kind: WealthRankChangeKind.newlyListed)
          : WealthRankChange.unknown;
    }
    final delta = previous - current;
    if (delta == 0) {
      return const WealthRankChange(kind: WealthRankChangeKind.steady);
    }
    if (delta > 0) {
      return WealthRankChange(kind: WealthRankChangeKind.up, delta: delta);
    }
    return WealthRankChange(
      kind: WealthRankChangeKind.down,
      delta: delta.abs(),
    );
  }

  /// 计算分项占总额比例，仅总额为正且对应分项存在时返回
  ///
  /// [part] 分项金额，可为空
  /// [total] 总额，可为空
  static double? partRatio(double? part, double? total) {
    if (part == null || total == null || total <= 0) {
      return null;
    }
    return part / total;
  }

  /// 从 JSON 解析玩家条目
  ///
  /// [json] 服务端玩家条目 JSON
  factory WealthPlayerEntry.fromJson(Map<String, Object?> json) {
    return WealthPlayerEntry(
      name: TinygrailResponseParser.asString(json['Name']),
      nickname: TinygrailResponseParser.asString(json['Nickname']),
      avatar: TinygrailResponseParser.asString(json['Avatar']),
      assetRank: _asNullablePositiveInt(json['AssetRank']),
      dividendRank: _asNullablePositiveInt(json['DividendRank']),
      lastIndex: _asNullableInt(json['LastIndex']),
      assets: _asNullableDouble(json['Assets']),
      balance: _asNullableDouble(json['Balance']),
      frozen: _asNullableDouble(json['Frozen']),
      stocks: _asNullableDouble(json['Stocks']),
      temples: _asNullableDouble(json['Temples']),
      share: _asNullableDouble(json['Share']),
      stockDividend: _asNullableDouble(json['StockDividend']),
      templeDividend: _asNullableDouble(json['TempleDividend']),
      taxReturn: _asNullableDouble(json['TaxReturn']),
      tax: _asNullableDouble(json['Tax']),
    );
  }
}

/// 番市首富单榜快照
final class WealthBoardSnapshot {
  /// 创建番市首富单榜快照
  ///
  /// [updated] 服务端快照时间字符串
  /// [mine] 同一快照内的本人概览，可为空
  /// [funds] 同一快照内的本人冻结资金分项，可为空
  /// [items] 服务端已排序的榜单条目
  /// [sessionGeneration] 获取该快照时的授权会话编号，匿名时为空
  const WealthBoardSnapshot({
    required this.updated,
    required this.mine,
    required this.funds,
    required this.items,
    required this.sessionGeneration,
  });

  /// 服务端快照时间字符串
  final String updated;

  /// 同一快照内的本人概览，可为空
  final WealthPlayerEntry? mine;

  /// 同一快照内的本人冻结资金分项，可为空
  final WealthFunds? funds;

  /// 服务端已排序的榜单条目
  final List<WealthPlayerEntry> items;

  /// 获取该快照时的授权会话编号，匿名时为空
  final int? sessionGeneration;

  /// 返回移除本人私有数据后的公开快照副本
  WealthBoardSnapshot withoutPrivateData() {
    if (mine == null && funds == null && sessionGeneration == null) {
      return this;
    }
    return WealthBoardSnapshot(
      updated: updated,
      mine: null,
      funds: null,
      items: items,
      sessionGeneration: null,
    );
  }

  /// 从服务端响应 Value 解析快照
  ///
  /// [json] 服务端 Value JSON
  /// [sessionGeneration] 发起请求时的授权会话编号，匿名时为空
  factory WealthBoardSnapshot.fromJson({
    required Map<String, Object?> json,
    required int? sessionGeneration,
  }) {
    final mineJson = TinygrailResponseParser.asObjectMap(json['Mine']);
    final fundsJson = TinygrailResponseParser.asObjectMap(json['Funds']);
    final items =
        TinygrailResponseParser.asObjectList<WealthPlayerEntry>(
          json['Items'],
          WealthPlayerEntry.fromJson,
        ) ??
        const <WealthPlayerEntry>[];

    return WealthBoardSnapshot(
      updated: TinygrailResponseParser.asString(json['Updated']).trim(),
      mine: mineJson == null ? null : WealthPlayerEntry.fromJson(mineJson),
      funds: fundsJson == null ? null : WealthFunds.fromJson(fundsJson),
      items: items,
      sessionGeneration: sessionGeneration,
    );
  }
}

/// 本人估值明细类型
enum WealthAssetKind {
  /// 股票持仓估值明细
  stocks(pathSegment: 'stocks', title: '股票持仓估值'),

  /// 圣殿资产估值明细
  temples(pathSegment: 'temples', title: '圣殿资产估值');

  /// 创建本人估值明细类型
  ///
  /// [pathSegment] 服务端路径段
  /// [title] 详情页标题
  const WealthAssetKind({required this.pathSegment, required this.title});

  /// 服务端路径段
  final String pathSegment;

  /// 详情页标题
  final String title;
}

/// 本人估值明细条目
final class WealthAssetLot {
  /// 创建本人估值明细条目
  ///
  /// [id] 角色 ID
  /// [name] 角色名称
  /// [quantity] 持股数或圣殿现存资产份数，可为空
  /// [price] 角色参考价，可为空
  /// [value] 服务端计算的估值结果，直接展示，可为空
  const WealthAssetLot({
    required this.id,
    required this.name,
    required this.quantity,
    required this.price,
    required this.value,
  });

  /// 角色 ID
  final int id;

  /// 角色名称
  final String name;

  /// 持股数或圣殿现存资产份数，可为空
  final num? quantity;

  /// 角色参考价，可为空
  final double? price;

  /// 服务端计算的估值结果，直接展示，可为空
  final double? value;

  /// 解码后的角色展示名称
  String get displayName {
    final decoded = TinygrailFormatters.decodeHtmlEntities(name).trim();
    return decoded.isEmpty ? '角色 #$id' : decoded;
  }

  /// 从 JSON 解析估值明细条目
  ///
  /// [json] 服务端条目 JSON
  factory WealthAssetLot.fromJson(Map<String, Object?> json) {
    return WealthAssetLot(
      id: TinygrailResponseParser.asInt(json['Id']),
      name: TinygrailResponseParser.asString(json['Name']),
      quantity: _asNullableNum(json['Quantity']),
      price: _asNullableDouble(json['Price']),
      value: _asNullableDouble(json['Value']),
    );
  }
}

/// 本人估值明细分页响应
final class WealthAssetLotPage {
  /// 创建本人估值明细分页响应
  ///
  /// [owner] 数据所属玩家账号名
  /// [updated] 数据所属快照时间
  /// [total] 明细总条目数
  /// [pageSize] 每页条目数
  /// [items] 当前页明细条目
  const WealthAssetLotPage({
    required this.owner,
    required this.updated,
    required this.total,
    required this.pageSize,
    required this.items,
  });

  /// 数据所属玩家账号名
  final String owner;

  /// 数据所属快照时间
  final String updated;

  /// 明细总条目数
  final int total;

  /// 每页条目数
  final int pageSize;

  /// 当前页明细条目
  final List<WealthAssetLot> items;

  /// 从 JSON 解析估值明细分页响应
  ///
  /// [json] 服务端 Value JSON
  factory WealthAssetLotPage.fromJson(Map<String, Object?> json) {
    return WealthAssetLotPage(
      owner: TinygrailResponseParser.asString(json['Owner']).trim(),
      updated: TinygrailResponseParser.asString(json['Updated']).trim(),
      total: TinygrailResponseParser.asInt(json['Total']),
      pageSize: TinygrailResponseParser.asInt(json['PageSize']),
      items:
          TinygrailResponseParser.asObjectList<WealthAssetLot>(
            json['Items'],
            WealthAssetLot.fromJson,
          ) ??
          const <WealthAssetLot>[],
    );
  }
}

/// 解析金额，缺失或不是有限数值时返回 null
///
/// [value] 原始 JSON 值
double? _asNullableDouble(Object? value) {
  if (value == null) {
    return null;
  }
  final double? parsed = switch (value) {
    double v => v,
    int v => v.toDouble(),
    String v => double.tryParse(v.trim()),
    _ => null,
  };
  if (parsed == null || !parsed.isFinite) {
    return null;
  }
  return parsed;
}

/// 解析数量，缺失或不是有限数值时返回 null
///
/// [value] 原始 JSON 值
num? _asNullableNum(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is double) {
    return value.isFinite ? value : null;
  }
  if (value is String) {
    final trimmed = value.trim();
    final intVal = int.tryParse(trimmed);
    if (intVal != null) {
      return intVal;
    }
    final doubleVal = double.tryParse(trimmed);
    return doubleVal != null && doubleVal.isFinite ? doubleVal : null;
  }
  return null;
}

/// 将 JSON 数值转换为整数，缺失或无效时返回 null
///
/// [value] 原始 JSON 值
int? _asNullableInt(Object? value) {
  if (value == null) {
    return null;
  }
  return switch (value) {
    int v => v,
    double v => v.isFinite ? v.toInt() : null,
    String v => int.tryParse(v.trim()),
    _ => null,
  };
}

/// 将任意 JSON 值转换为大于 0 的可空 int
///
/// [value] 原始 JSON 值
int? _asNullablePositiveInt(Object? value) {
  final parsed = _asNullableInt(value);
  return parsed != null && parsed > 0 ? parsed : null;
}
