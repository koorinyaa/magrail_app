import 'temple_refine_v2_parser.dart';

export 'temple_refine_v2_parser.dart'
    show TempleRefineBusinessException, TempleRefineProtocolException;

/// 圣殿精炼所需固定资产与固定资产上限门槛
const int templeRefineMinimumAssets = 2500;

/// 触发高阶精炼风险确认的当前等级门槛
const int templeRefineHighLevelRiskThreshold = 10;

/// 圣殿精炼模式
enum TempleRefineMode {
  /// 普通精炼
  normal(code: 0, label: '普通'),

  /// 稳固精炼
  steady(code: 1, label: '稳固'),

  /// 极限精炼
  extreme(code: 2, label: '极限');

  /// 创建圣殿精炼模式
  ///
  /// [code] 协议模式编号
  /// [label] 模式名称
  const TempleRefineMode({required this.code, required this.label});

  /// 协议模式编号
  final int code;

  /// 模式名称
  final String label;

  /// 按协议整数编号解析精炼模式，无效编号返回空值
  ///
  /// [code] 协议模式编号
  static TempleRefineMode? fromCode(int code) {
    return switch (code) {
      0 => TempleRefineMode.normal,
      1 => TempleRefineMode.steady,
      2 => TempleRefineMode.extreme,
      _ => null,
    };
  }
}

/// 圣殿精炼结果
enum TempleRefineOutcome {
  /// 奇迹
  miracle(
    code: 0,
    label: '奇迹',
    levelDeltaText: '+2',
    nextStateName: '神眷',
    nextStateEffect: '从成功概率中转出最多 10%，加到奇迹概率上。',
  ),

  /// 成功
  success(
    code: 1,
    label: '成功',
    levelDeltaText: '+1',
    nextStateName: '顺势',
    nextStateEffect:
        '从崩坏概率中转出最多 5%，加到成功概率上。'
        '崩坏概率为 0% 时，改从停滞概率中转出，上限仍为 5%。',
  ),

  /// 停滞
  stagnate(
    code: 2,
    label: '停滞',
    levelDeltaText: '不变',
    nextStateName: '领悟',
    nextStateEffect: '从停滞概率中转出最多 8%，加到成功概率上。',
  ),

  /// 受损
  damage(
    code: 3,
    label: '受损',
    levelDeltaText: '-1',
    nextStateName: '逆境',
    nextStateEffect: '将崩坏概率的一半（向下取整）转给奇迹。',
  ),

  /// 崩坏
  collapse(
    code: 4,
    label: '崩坏',
    levelDeltaText: '归零',
    nextStateName: '余烬',
    nextStateEffect: '从停滞概率中转出最多 5%，加到奇迹概率上。',
  );

  /// 创建圣殿精炼结果
  ///
  /// [code] 协议结果编号与概率数组下标
  /// [label] 结果名称
  /// [levelDeltaText] 等级变化文案
  /// [nextStateName] 影响下一次结算的状态名称
  /// [nextStateEffect] 下一次状态效果说明
  const TempleRefineOutcome({
    required this.code,
    required this.label,
    required this.levelDeltaText,
    required this.nextStateName,
    required this.nextStateEffect,
  });

  /// 协议结果编号与概率数组下标
  final int code;

  /// 结果名称
  final String label;

  /// 等级变化文案
  final String levelDeltaText;

  /// 全屏结算胶囊和无动画结算通知共用的结果文案
  String get settlementLabel => '$label · $levelDeltaText';

  /// 影响下一次结算的状态名称
  final String nextStateName;

  /// 下一次状态效果说明
  final String nextStateEffect;

  /// 按协议整数编号解析精炼结果，无效编号返回空值
  ///
  /// [code] 协议结果编号
  static TempleRefineOutcome? fromCode(int code) {
    return switch (code) {
      0 => TempleRefineOutcome.miracle,
      1 => TempleRefineOutcome.success,
      2 => TempleRefineOutcome.stagnate,
      3 => TempleRefineOutcome.damage,
      4 => TempleRefineOutcome.collapse,
      _ => null,
    };
  }
}

/// 单个精炼模式的费用与概率
final class TempleRefineOption {
  /// 创建单个精炼模式方案
  ///
  /// [mode] 精炼模式
  /// [cost] 当前模式的精炼费用，0 表示费用超出上限
  /// [baseOdds] 各精炼结果的基础概率，以百分比表示
  /// [odds] 本次精炼各结果的实际概率，以百分比表示
  const TempleRefineOption({
    required this.mode,
    required this.cost,
    required this.baseOdds,
    required this.odds,
  });

  /// 精炼模式
  final TempleRefineMode mode;

  /// 当前模式的精炼费用，0 表示费用超出上限
  final int cost;

  /// 基础概率百分比数组，下标对应 [TempleRefineOutcome.code]
  final List<int> baseOdds;

  /// 实际概率百分比数组，下标对应 [TempleRefineOutcome.code]
  final List<int> odds;

  /// 当前模式是否提供有效费用
  bool get isCostValid => cost > 0;

  /// 解析精炼模式，校验费用和概率
  ///
  /// [json] 服务端返回的方案 JSON 对象
  factory TempleRefineOption.fromJson(Map<String, Object?> json) {
    final modeCode = TempleRefineJsonParser.requireStrictInt(
      json,
      'Mode',
      min: 0,
      max: 2,
    );
    final mode = TempleRefineMode.fromCode(modeCode);
    if (mode == null) {
      throw const TempleRefineProtocolException('精炼模式字段无效');
    }
    return TempleRefineOption(
      mode: mode,
      cost: TempleRefineJsonParser.requireStrictInt(json, 'Cost', min: 0),
      baseOdds: TempleRefineJsonParser.requireOddsArray(
        json['BaseOdds'],
        'BaseOdds',
      ),
      odds: TempleRefineJsonParser.requireOddsArray(json['Odds'], 'Odds'),
    );
  }
}

/// 单条圣殿精炼历史记录
final class TempleRefineRecord {
  /// 创建单条圣殿精炼历史记录
  ///
  /// [id] 记录 64 位整数 ID
  /// [templeId] 圣殿 ID
  /// [userId] 用户 ID
  /// [characterId] 角色 ID
  /// [previousLevel] 结算前精炼等级
  /// [finalLevel] 结算后精炼等级
  /// [peak] 记录当时的最高等级
  /// [mode] 本次使用的精炼模式
  /// [outcome] 本次结算结果
  /// [cost] 本次实际扣费
  /// [totalCostText] 本条记录对应的累计费用文本，来源为浮点数时受原值精度限制
  /// [attempts] 记录当时的累计次数
  /// [odds] 本次结算实际使用的 5 项概率百分比
  /// [logTime] 服务端记录时间原文
  const TempleRefineRecord({
    required this.id,
    required this.templeId,
    required this.userId,
    required this.characterId,
    required this.previousLevel,
    required this.finalLevel,
    required this.peak,
    required this.mode,
    required this.outcome,
    required this.cost,
    required this.totalCostText,
    required this.attempts,
    required this.odds,
    required this.logTime,
  });

  /// 记录 64 位整数 ID
  final int id;

  /// 圣殿 ID
  final int templeId;

  /// 用户 ID
  final int userId;

  /// 角色 ID
  final int characterId;

  /// 结算前精炼等级
  final int previousLevel;

  /// 结算后精炼等级
  final int finalLevel;

  /// 记录当时的最高等级
  final int peak;

  /// 本次使用的精炼模式
  final TempleRefineMode mode;

  /// 本次结算结果
  final TempleRefineOutcome outcome;

  /// 本次实际扣费
  final int cost;

  /// 本条记录对应的累计费用文本
  final String totalCostText;

  /// 记录当时的累计次数
  final int attempts;

  /// 本次结算实际使用的 5 项概率百分比
  final List<int> odds;

  /// 服务端记录时间原文
  final String logTime;

  /// 解析精炼记录并校验结果编号和概率
  ///
  /// [json] 服务端返回的记录 JSON 对象
  factory TempleRefineRecord.fromJson(Map<String, Object?> json) {
    final modeCode = TempleRefineJsonParser.requireStrictInt(
      json,
      'Mode',
      min: 0,
      max: 2,
    );
    final outcomeCode = TempleRefineJsonParser.requireStrictInt(
      json,
      'Outcome',
      min: 0,
      max: 4,
    );
    final mode = TempleRefineMode.fromCode(modeCode);
    final outcome = TempleRefineOutcome.fromCode(outcomeCode);
    if (mode == null || outcome == null) {
      throw const TempleRefineProtocolException('精炼记录模式或结果无效');
    }
    // 接口约定本次抽取的随机数为 0 至 99
    TempleRefineJsonParser.requireStrictInt(json, 'Roll', min: 0, max: 99);

    return TempleRefineRecord(
      id: TempleRefineJsonParser.requireStrictInt(json, 'Id', min: 1),
      templeId: TempleRefineJsonParser.requireStrictInt(
        json,
        'TempleId',
        min: 0,
      ),
      userId: TempleRefineJsonParser.requireStrictInt(json, 'UserId', min: 0),
      characterId: TempleRefineJsonParser.requireStrictInt(
        json,
        'CharacterId',
        min: 1,
      ),
      previousLevel: TempleRefineJsonParser.requireStrictInt(
        json,
        'PreviousLevel',
        min: 0,
      ),
      finalLevel: TempleRefineJsonParser.requireStrictInt(
        json,
        'FinalLevel',
        min: 0,
      ),
      peak: TempleRefineJsonParser.requireStrictInt(json, 'Peak', min: 0),
      mode: mode,
      outcome: outcome,
      cost: TempleRefineJsonParser.requireStrictInt(json, 'Cost', min: 0),
      totalCostText: TempleRefineJsonParser.requireRecordTotalCostText(
        json,
        'TotalCost',
      ),
      attempts: TempleRefineJsonParser.requireStrictInt(
        json,
        'Attempts',
        min: 0,
      ),
      odds: TempleRefineJsonParser.requireOddsCsv(json['Odds'], 'Odds'),
      logTime: TempleRefineJsonParser.requireStrictString(
        json,
        'LogTime',
        allowEmpty: false,
      ),
    );
  }
}

/// 圣殿精炼 v2 面板数据
final class TempleRefinePanel {
  /// 创建圣殿精炼 v2 面板数据
  ///
  /// [refine] 当前精炼等级
  /// [assets] 当前圣殿固定资产
  /// [sacrifices] 当前圣殿固定资产上限
  /// [balance] 当前资金余额，结算后已包含本次扣费
  /// [quote] 服务端返回的精炼提交凭证，提交时须原样回传
  /// [legacy] 是否仍需确认继承等级的首次精炼风险
  /// [previous] 影响本次概率的上一次结果，首次精炼时为空
  /// [peak] 历史最高等级，仅作记录且不保底
  /// [totalCost] 累计精炼费用，以整数保存
  /// [attempts] 累计结算次数
  /// [optionsByMode] 以精炼模式为 key 的费用与概率
  /// [history] 接口返回的最近一页精炼记录，最新记录在首位
  const TempleRefinePanel({
    required this.refine,
    required this.assets,
    required this.sacrifices,
    required this.balance,
    required this.quote,
    required this.legacy,
    required this.previous,
    required this.peak,
    required this.totalCost,
    required this.attempts,
    required this.optionsByMode,
    required this.history,
  });

  /// 当前精炼等级
  final int refine;

  /// 当前圣殿固定资产
  final int assets;

  /// 当前圣殿固定资产上限
  final int sacrifices;

  /// 当前资金余额，结算后已包含本次扣费
  final double balance;

  /// 服务端返回的精炼提交凭证
  final String quote;

  /// 是否仍需确认继承等级的首次精炼风险
  final bool legacy;

  /// 影响本次概率的上一次结果，可为空
  final TempleRefineOutcome? previous;

  /// 历史最高等级，仅作记录且不保底
  final int peak;

  /// 累计精炼费用，以整数保存
  final BigInt totalCost;

  /// 累计结算次数
  final int attempts;

  /// 以精炼模式为 key 的费用与概率
  final Map<TempleRefineMode, TempleRefineOption> optionsByMode;

  /// 接口返回的最近一页精炼记录
  final List<TempleRefineRecord> history;

  /// 读取指定模式的费用和概率
  ///
  /// [mode] 目标精炼模式
  TempleRefineOption optionFor(TempleRefineMode mode) {
    final option = optionsByMode[mode];
    if (option == null) {
      throw TempleRefineProtocolException('缺少${mode.label}模式的精炼数据');
    }
    return option;
  }

  /// 按固定顺序（普通、稳固、极限）返回所有模式方案
  List<TempleRefineOption> get orderedOptions => List.unmodifiable([
    optionFor(TempleRefineMode.normal),
    optionFor(TempleRefineMode.steady),
    optionFor(TempleRefineMode.extreme),
  ]);

  /// 解析精炼面板，校验三种模式的方案和历史记录
  ///
  /// [json] 服务端返回的面板 JSON 对象
  factory TempleRefinePanel.fromJson(Map<String, Object?> json) {
    final rawOptions = json['Options'];
    if (rawOptions is! List || rawOptions.length != 3) {
      throw const TempleRefineProtocolException('精炼方案列表结构无效');
    }
    final optionsByMode = <TempleRefineMode, TempleRefineOption>{};
    for (final rawItem in rawOptions) {
      final option = TempleRefineOption.fromJson(
        TempleRefineJsonParser.requireObjectMap(rawItem, 'Options'),
      );
      if (optionsByMode.containsKey(option.mode)) {
        throw const TempleRefineProtocolException('精炼方案模式重复');
      }
      optionsByMode[option.mode] = option;
    }
    for (final mode in TempleRefineMode.values) {
      if (!optionsByMode.containsKey(mode)) {
        throw const TempleRefineProtocolException('精炼方案缺少必要模式');
      }
    }

    final rawHistory = json['History'];
    if (rawHistory is! List) {
      throw const TempleRefineProtocolException('精炼历史列表结构无效');
    }
    final history = <TempleRefineRecord>[
      for (final rawRecord in rawHistory)
        TempleRefineRecord.fromJson(
          TempleRefineJsonParser.requireObjectMap(rawRecord, 'History'),
        ),
    ];

    return TempleRefinePanel(
      refine: TempleRefineJsonParser.requireStrictInt(json, 'Refine', min: 0),
      assets: TempleRefineJsonParser.requireStrictInt(json, 'Assets', min: 0),
      sacrifices: TempleRefineJsonParser.requireStrictInt(
        json,
        'Sacrifices',
        min: 0,
      ),
      balance: TempleRefineJsonParser.requireStrictFiniteDouble(
        json,
        'Balance',
      ),
      quote: TempleRefineJsonParser.requireStrictString(
        json,
        'Quote',
        allowEmpty: true,
      ),
      legacy: TempleRefineJsonParser.requireStrictBool(json, 'Legacy'),
      previous: TempleRefineJsonParser.requirePreviousOutcome(json),
      peak: TempleRefineJsonParser.requireStrictInt(json, 'Peak', min: 0),
      totalCost: TempleRefineJsonParser.requirePanelTotalCost(
        json,
        'TotalCost',
      ),
      attempts: TempleRefineJsonParser.requireStrictInt(
        json,
        'Attempts',
        min: 0,
      ),
      optionsByMode: Map<TempleRefineMode, TempleRefineOption>.unmodifiable(
        optionsByMode,
      ),
      history: List<TempleRefineRecord>.unmodifiable(history),
    );
  }
}

/// 单次精炼结算成功结果，由面板及其最新记录组成
final class TempleRefineSettlement {
  /// 创建单次精炼结算成功结果
  ///
  /// [panel] 服务端返回的结算后面板
  /// [record] 本次结算生成的最新历史记录（History[0]）
  const TempleRefineSettlement({required this.panel, required this.record});

  /// 服务端返回的结算后面板
  final TempleRefinePanel panel;

  /// 本次结算生成的最新历史记录
  final TempleRefineRecord record;
}
