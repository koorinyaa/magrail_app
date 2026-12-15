part of 'bot_records.dart';

/// 托管记录中的结构化执行结果
sealed class BotRecordResult {
  /// 创建任务结果模型
  const BotRecordResult();

  /// 解析服务端支持的日志结果
  ///
  /// [value] 结构化执行结果对象，可为空
  static BotRecordResult? fromJson(Object? value) {
    if (value == null) return null;
    final data = _object(value);
    if (data['version'] != 1) _invalid();
    return switch (data['type']) {
      'reward' => BotRewardResult._(
        _text(data['text']),
        data['amount'] == null ? null : _amountText(data['amount']),
      ),
      'scratch' || 'magic' => BotUseResult._fromJson(data),
      'duel' => BotDuelResult._fromJson(data),
      'ico' => BotOrderResult._(
        'ico',
        _objects(
          data['orders'],
        ).map(BotOrderRecord._ico).toList(growable: false),
        diagnostic: _icoDiagnostic(data['diagnostic']),
      ),
      'buildTemple' => BotOrderResult._(
        'buildTemple',
        _objects(
          data['orders'],
        ).map(BotOrderRecord._buildTemple).toList(growable: false),
      ),
      'stardust' => BotOrderResult._(
        'stardust',
        _objects(
          data['orders'],
        ).map(BotOrderRecord._stardust).toList(growable: false),
      ),
      _ => _invalid(),
    };
  }
}

/// 读取非负金额，保留原始金额文本
///
/// [value] 接口返回的金额文本
/// [allowEmpty] 是否允许用空字符串表示金额缺失
String _amountText(Object? value, {bool allowEmpty = false}) {
  final amount = _text(value);
  if (allowEmpty && amount.isEmpty) return amount;
  if (!RegExp(r'^[0-9]+(?:\.[0-9]+)?$').hasMatch(amount)) _invalid();
  return amount;
}

/// 签到或分红文本和精确金额
final class BotRewardResult extends BotRecordResult {
  /// 创建已确认的奖励记录
  ///
  /// [text] 服务端奖励说明
  /// [amount] 奖励金额文本，无法确认金额时为空
  const BotRewardResult._(this.text, this.amount);

  /// 服务端奖励说明
  final String text;

  /// 奖励金额文本，无法确认金额时为空
  final String? amount;
}

/// 刮刮乐和道具任务的次数、执行明细及奖励
final class BotUseResult extends BotRecordResult {
  /// 创建道具或刮刮乐结果
  ///
  /// [requestedCount] 计划操作次数
  /// [completedCount] 明确完成次数
  /// [unknownCount] 结果未确认次数
  /// [rewardsComplete] 已确认的奖励明细是否完整
  /// [targetMode] 道标目标模式
  /// [rewards] 已确认奖励
  /// [uses] 道具执行明细
  const BotUseResult._({
    required this.requestedCount,
    required this.completedCount,
    required this.unknownCount,
    required this.rewardsComplete,
    required this.targetMode,
    required this.rewards,
    required this.uses,
  });

  /// 解析道具或刮刮乐结果
  ///
  /// [data] 任务结果对象
  factory BotUseResult._fromJson(Map<String, Object?> data) {
    final requestedCount = _wholeNumber(data['requestedCount']);
    final completedCount = _wholeNumber(data['completedCount']);
    final unknownCount = _wholeNumber(data['unknownCount']);
    final rewardsComplete = data['rewardsComplete'];
    if (requestedCount < 1 ||
        completedCount + unknownCount > requestedCount ||
        rewardsComplete is! bool) {
      _invalid();
    }
    return BotUseResult._(
      requestedCount: requestedCount,
      completedCount: completedCount,
      unknownCount: unknownCount,
      rewardsComplete: rewardsComplete,
      targetMode: _optionalText(data['targetMode']),
      rewards: _recordRewards(data['rewards']),
      uses: [
        if (data['type'] == 'magic')
          for (final use in _objects(data['uses'])) BotUseRecord._fromJson(use),
      ],
    );
  }

  /// 计划操作次数
  final int requestedCount;

  /// 明确完成次数
  final int completedCount;

  /// 结果未确认次数
  final int unknownCount;

  /// 已确认的奖励明细是否完整
  final bool rewardsComplete;

  /// 道标目标模式，其他任务为空
  final String targetMode;

  /// 已确认奖励及对应角色
  final List<BotRecordReward> rewards;

  /// 逐次道具操作
  final List<BotUseRecord> uses;
}

/// 一次道具操作的消耗对象和结果
final class BotUseRecord {
  /// 解析道具操作明细
  ///
  /// [data] 一次已发送的道具操作
  BotUseRecord._fromJson(Map<String, Object?> data)
    : ordinal = _wholeNumber(data['ordinal']),
      character = _character(data),
      status = BotRecordStatus.parse(data['status']),
      cost = _optionalNumber(data['cost']),
      target = data['targetCharacterId'] == null
          ? null
          : (
              id: _id(data['targetCharacterId']),
              name: _optionalText(data['targetName']),
            ),
      text = _optionalText(data['text']);

  /// 该次操作的序号
  final int ordinal;

  /// 消耗圣殿所属角色
  final BotRecordCharacter character;

  /// 该次操作的结果
  final BotRecordStatus status;

  /// 已确认消耗点数
  final int? cost;

  /// 指定任务的目标角色
  final BotRecordCharacter? target;

  /// 服务端整理的获得说明
  final String text;
}

/// 日志记录中的角色身份
typedef BotRecordCharacter = ({String id, String name});

/// 日志记录中的角色与已获得股数
typedef BotRecordReward = ({BotRecordCharacter character, String amount});

/// 读取角色 ID 和允许为空的显示名称
///
/// [data] 含角色信息的结构化对象
BotRecordCharacter _character(Map<String, Object?> data) =>
    (id: _id(data['characterId']), name: _text(data['name']));

/// 读取角色奖励，股数保留为字符串
///
/// [value] 结构化结果中的奖励数组
List<BotRecordReward> _recordRewards(Object? value) => [
  for (final reward in _objects(value))
    (character: _character(reward), amount: _id(reward['amount'])),
];

/// ICO 注资发送前的原因和目标资料
typedef BotIcoDiagnostic = ({
  String reason,
  String message,
  String? icoId,
  BotRecordCharacter? character,
});

/// 读取 ICO 发送前诊断
///
/// [value] ICO 结果中的诊断对象，可为空
BotIcoDiagnostic? _icoDiagnostic(Object? value) {
  if (value == null) return null;
  final data = _object(value);
  final icoId = data['icoId'];
  final characterId = data['characterId'];
  return (
    reason: _text(data['reason']),
    message: _text(data['message']).trim(),
    icoId: icoId == null ? null : _id(icoId),
    character: characterId == null ? null : _character(data),
  );
}

/// 以逐笔明细为主的执行结果
final class BotOrderResult extends BotRecordResult {
  /// 创建托管订单结果
  ///
  /// [type] 结果任务标识
  /// [orders] 逐笔执行明细
  /// [diagnostic] ICO 发送前诊断，可为空
  const BotOrderResult._(this.type, this.orders, {this.diagnostic});

  /// 结果任务标识
  final String type;

  /// 逐笔执行明细
  final List<BotOrderRecord> orders;

  /// ICO 发送前诊断，可为空
  final BotIcoDiagnostic? diagnostic;
}

/// ICO 注资、献祭或充能的一笔执行结果
final class BotOrderRecord {
  /// 解析 ICO 注资明细
  ///
  /// [data] 一笔注资明细
  BotOrderRecord._ico(Map<String, Object?> data)
    : this._(
        character: _character(data),
        status: BotRecordStatus.parse(data['status']),
        message: _text(data['message']),
        icoId: _id(data['icoId']),
        mode: _text(data['mode']),
        amountCents: _wholeNumber(data['amountCents']),
        targetLevel: _optionalNumber(data['targetLevel']),
        reachedLevel: _optionalNumber(data['reachedLevel']),
        fillTarget: _optionalNumber(data['fillTarget']),
      );

  /// 解析献祭明细
  ///
  /// [data] 一笔献祭明细
  BotOrderRecord._buildTemple(Map<String, Object?> data)
    : this._(
        character: _character(data),
        status: BotRecordStatus.parse(data['status']),
        message: _text(data['message']),
        mode: _text(data['stage']),
        shares: _id(data['shares']),
        amountCents: _optionalNumber(data['balanceCents']),
        items: [
          for (final item in _objects(data['items']))
            (name: _text(item['name']), count: _wholeNumber(item['count'])),
        ],
      );

  /// 解析充能明细
  ///
  /// [data] 一笔充能明细
  BotOrderRecord._stardust(Map<String, Object?> data)
    : this._(
        character: (id: _id(data['sourceId']), name: _text(data['sourceName'])),
        status: BotRecordStatus.parse(data['status']),
        message: _text(data['message']),
        target: (id: _id(data['templeId']), name: _text(data['templeName'])),
        shares: _id(data['shares']),
        circulation: _wholeNumber(data['circulation']),
      );

  /// 创建单笔执行结果
  ///
  /// [character] 注资、献祭目标或充能来源角色
  /// [status] 单笔执行结果
  /// [message] 服务端整理的业务提示
  /// [icoId] ICO 募集记录编号
  /// [mode] 注资模式或献祭阶段
  /// [amountCents] 注资金额或献祭返还金额，单位为分
  /// [targetLevel] 目标 ICO 等级
  /// [reachedLevel] 复查确认的 ICO 等级
  /// [fillTarget] 紧急抢救目标人数
  /// [target] 充能目标圣殿所属角色
  /// [shares] 提交的股份数量
  /// [circulation] 充能来源筛选时的实时流通
  /// [items] 献祭掉落
  const BotOrderRecord._({
    required this.character,
    required this.status,
    required this.message,
    this.icoId,
    this.mode,
    this.amountCents,
    this.targetLevel,
    this.reachedLevel,
    this.fillTarget,
    this.target,
    this.shares,
    this.circulation,
    this.items = const [],
  });

  /// 注资、献祭目标或充能来源角色
  final BotRecordCharacter character;

  /// 单笔执行结果
  final BotRecordStatus status;

  /// 服务端整理的业务提示
  final String message;

  /// ICO 募集记录编号
  final String? icoId;

  /// 注资模式或献祭阶段
  final String? mode;

  /// 注资金额或献祭返还金额，单位为分
  final int? amountCents;

  /// 目标 ICO 等级
  final int? targetLevel;

  /// 复查确认的 ICO 等级
  final int? reachedLevel;

  /// 紧急抢救目标人数
  final int? fillTarget;

  /// 充能目标圣殿所属角色
  final BotRecordCharacter? target;

  /// 提交的股份数量
  final String? shares;

  /// 充能来源筛选时的实时流通
  final int? circulation;

  /// 献祭掉落
  final List<({String name, int count})> items;
}
