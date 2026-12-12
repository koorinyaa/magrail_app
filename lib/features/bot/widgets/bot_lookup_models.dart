import 'package:magrail_app/features/bot/model/bot_models.dart';

import 'bot_formatters.dart';

/// 当前托管会话不可用或已切换账户时抛出的预期异常
class BotSessionInvalidatedException implements Exception {
  /// 创建会话失效异常
  ///
  /// [message] 异常说明文案
  const BotSessionInvalidatedException([this.message = '当前托管会话不可用']);

  /// 异常说明文案
  final String message;

  /// 返回异常可读文本
  @override
  String toString() => 'BotSessionInvalidatedException: $message';
}

/// 角色在托管配置中的上市与读取状态
enum BotCharacterState {
  /// 已上市可交易
  trade,

  /// 正在进行 ICO
  ico,

  /// 未上市
  initial,

  /// 读取失败，不冒充未上市
  failed,
}

/// 角色回显与搜索展示模型
class BotCharacterLookup {
  /// 创建角色回显与搜索展示模型
  ///
  /// [characterId] 角色数字 ID
  /// [name] 角色名称，允许为空
  /// [avatarUrl] 标准化后的头像地址
  /// [state] 角色上市或读取状态
  /// [level] 角色等级，未知时为空
  /// [zeroCount] ST 等级
  /// [userTotal] 本人总持股
  /// [userAmount] 本人可用活股
  /// [sacrifices] 本人固定资产上限
  /// [gensokyoAmount] 幻想乡可用活股
  const BotCharacterLookup({
    required this.characterId,
    required this.name,
    required this.avatarUrl,
    required this.state,
    this.level,
    this.zeroCount = 0,
    this.userTotal,
    this.userAmount,
    this.sacrifices,
    this.gensokyoAmount,
  });

  /// 角色数字 ID
  final int characterId;

  /// 角色名称，允许为空
  final String name;

  /// 标准化后的头像地址
  final String avatarUrl;

  /// 角色上市或读取状态
  final BotCharacterState state;

  /// 角色等级，未知时为空
  final int? level;

  /// ST 等级
  final int zeroCount;

  /// 本人总持股
  final int? userTotal;

  /// 本人可用活股
  final int? userAmount;

  /// 本人固定资产上限
  final int? sacrifices;

  /// 幻想乡可用活股
  final int? gensokyoAmount;
}

/// ICO 目标当前核对状态
enum BotIcoTargetStatus {
  /// 正在进行中
  ongoing,

  /// 已明确确认结束
  ended,

  /// 暂时读取失败或字段不完整，可重试
  unavailable,
}

/// ICO 候选或已选目标回显资料
class BotIcoLookup {
  /// 创建 ICO 回显资料
  ///
  /// [icoId] ICO 募集记录 ID
  /// [characterId] 角色 ID
  /// [name] 角色名称，允许为空
  /// [avatarUrl] 标准化头像地址
  /// [status] 接口核对时的状态
  /// [totalCents] 当前已筹资金额，单位为分
  /// [users] 当前参与人数
  /// [endRaw] 原始结束时间文本
  /// [endTime] 解析后的结束时间点
  const BotIcoLookup({
    required this.icoId,
    required this.characterId,
    required this.name,
    required this.avatarUrl,
    required this._status,
    this.totalCents = 0,
    this.users = 0,
    this.endRaw = '',
    this.endTime,
  });

  /// ICO 募集记录 ID
  final int icoId;

  /// 角色 ID
  final int characterId;

  /// 角色名称，允许为空
  final String name;

  /// 标准化头像地址
  final String avatarUrl;

  final BotIcoTargetStatus _status;

  /// 当前核对状态，已知结束时间到达后立即按已结束展示
  BotIcoTargetStatus get status {
    final end = endTime;
    if (_status == BotIcoTargetStatus.ongoing &&
        end != null &&
        !end.isAfter(DateTime.now())) {
      return BotIcoTargetStatus.ended;
    }
    return _status;
  }

  /// 当前已筹资金额，单位为分
  final int totalCents;

  /// 当前参与人数
  final int users;

  /// 原始结束时间文本
  final String endRaw;

  /// 解析后的结束时间点
  final DateTime? endTime;

  /// 按筹资额与参与人数计算的当前 ICO 等级
  int get icoLevel =>
      botComputeIcoLevel(totalCents: totalCents, users: users);
}

/// 圣殿分页查询结果
class BotTempleSearchPage {
  /// 创建圣殿分页查询结果
  ///
  /// [items] 本页圣殿条目
  /// [page] 当前页码
  /// [totalPages] 总页数
  const BotTempleSearchPage({
    required this.items,
    required this.page,
    required this.totalPages,
  });

  /// 本页圣殿条目
  final List<BotTempleOption> items;

  /// 当前页码
  final int page;

  /// 总页数
  final int totalPages;

  /// 是否还有下一页
  bool get hasMore => page < totalPages;
}

/// 按角色数字 ID 去重并合并圣殿列表，避免翻页偏移产生重复项
///
/// [existing] 已有圣殿列表
/// [incoming] 新增圣殿列表
/// [reset] 是否忽略已有列表从头合并
List<BotTempleOption> botMergeUniqueTemples(
  List<BotTempleOption> existing,
  List<BotTempleOption> incoming, {
  required bool reset,
}) {
  final seen = <int>{};
  final merged = <BotTempleOption>[];
  if (!reset) {
    for (final item in existing) {
      if (item.characterId > 0 && seen.add(item.characterId)) {
        merged.add(item);
      }
    }
  }
  for (final item in incoming) {
    if (item.characterId > 0 && seen.add(item.characterId)) {
      merged.add(item);
    }
  }
  return merged;
}
