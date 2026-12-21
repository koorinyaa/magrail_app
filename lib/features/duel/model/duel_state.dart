import 'dart:math' as math;

import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/features/chara/model/tinygrail_character_reward_item.dart';

/// 服务端记录的对局阶段
enum DuelPhase {
  /// 当前无进行中的对局
  idle,

  /// 等待推进当前回合
  playing,

  /// 可用原票开始下一局
  retry,

  /// 当前票的奖励待领取
  pending,
}

/// 大厅提供的授权账户、购票条件和对局
class DuelLobby {
  /// 解析大厅响应并检查是否可继续读写对局
  ///
  /// [json] 大厅响应 Value
  DuelLobby.fromJson(Map<String, Object?> json)
    : owner = TinygrailResponseParser.asInt(_object(json['Player'])['Id']),
      accepting = json['accepting'] == true,
      selling = json['selling'] == true,
      paid = json['paid'] == true,
      remaining = _nonnegative(json['remaining']),
      hero = _hero(json['Heroes']),
      seat = DuelSeat.fromJson(_object(json['state'])) {
    if (json['online'] != true || owner <= 0) {
      throw const FormatException('对战服务暂不可用');
    }
  }

  /// 大厅所属的账户 ID
  final int owner;

  /// 是否接受开局及原票再战
  final bool accepting;

  /// 是否在售新票
  final bool selling;

  /// 付费对战是否开放
  final bool paid;

  /// 当日剩余可购买的票数
  final int remaining;

  /// 默认出战主将 ID
  final int hero;

  /// 当前对局
  final DuelSeat seat;

  /// 选择小圣杯大厅的默认主将，空列表使用见习主将
  ///
  /// [value] 大厅提供的主将列表
  static int _hero(Object? value) {
    final heroes = TinygrailResponseParser.asObjectList(
      value,
      (hero) => TinygrailResponseParser.asInt(hero['Id']),
    );
    return heroes?.firstOrNull ?? 0;
  }
}

/// 当前对局及服务端保留的最近一张回执
class DuelSeat {
  /// 解析当前阶段、版本及票号
  ///
  /// [json] 大厅或操作响应的 state
  DuelSeat.fromJson(Map<String, Object?> json)
    : phase = switch (json['phase']) {
        'idle' => DuelPhase.idle,
        'playing' => DuelPhase.playing,
        'retry' => DuelPhase.retry,
        'pending' => DuelPhase.pending,
        _ => throw const FormatException('暂时无法识别当前对战状态'),
      },
      revision = _nonnegative(json['revision']),
      units = _nonnegative(json['units']),
      attempts = _nonnegative(json['attempts']),
      ticket = _identifier(json['ticket']),
      game = switch (TinygrailResponseParser.asObjectMap(json['game'])) {
        final game? => DuelGame.fromJson(game),
        null => null,
      },
      receipt = _readReceipt(json['receipt']) {
    if ((phase == DuelPhase.playing || phase == DuelPhase.pending) &&
        (game == null || game!.id == null || game!.round <= 0)) {
      throw const FormatException('对局进度缺少回合资料');
    }
    if ((phase == DuelPhase.pending ||
            phase == DuelPhase.retry ||
            (phase == DuelPhase.playing && units > 0)) &&
        (ticket == null || units <= 0)) {
      throw const FormatException('对局进度缺少对战票');
    }
  }

  /// 当前对局阶段
  final DuelPhase phase;

  /// 请求时提交的对局版本
  final int revision;

  /// 原票倍率，免费局为零
  final int units;

  /// 原票已经完成的局数
  final int attempts;

  /// 当前对战票，可为空
  final String? ticket;

  /// 当前或刚完成的对局，可为空
  final DuelGame? game;

  /// 最近一张结算回执，可为空
  final DuelReceipt? receipt;

  /// 读取最近一张回执，旧回执缺字段时仍可继续当前对局
  ///
  /// [value] 服务端保留的最近回执
  static DuelReceipt? _readReceipt(Object? value) {
    final json = TinygrailResponseParser.asObjectMap(value);
    if (json == null) return null;
    try {
      return DuelReceipt.fromJson(json);
    } on FormatException {
      return null;
    }
  }
}

/// 服务端保存的当前对局信息
class DuelGame {
  /// 解析对战编号、回合和挑战类型
  ///
  /// [json] 对局的 game 对象
  DuelGame.fromJson(Map<String, Object?> json)
    : id = _identifier(json['id']),
      round = _nonnegative(json['round']),
      challenge = json['challenge'] == true,
      heroId = _gameHero(json['players']),
      outcome = duelOutcome(json['players']);

  /// 服务端对局编号
  final String? id;

  /// 当前回合
  final int round;

  /// 是否为主动挑战
  final bool challenge;

  /// 原局我方主将
  final int? heroId;

  /// 用双方能量表示的结果，可为空
  final String? outcome;

  /// 读取原局我方主将
  ///
  /// [players] 对局里双方的数据
  static int? _gameHero(Object? players) {
    if (players is! List || players.isEmpty) return null;
    final player = TinygrailResponseParser.asObjectMap(players.first);
    final hero = TinygrailResponseParser.asObjectMap(player?['hero']);
    return hero == null ? null : TinygrailResponseParser.asInt(hero['Id']);
  }
}

/// 根据服务端返回的双方终局能量给出结果
///
/// [players] 回合结算或对局里的双方数据
String? duelOutcome(Object? players) {
  if (players is! List || players.length != 2) return null;
  final first = TinygrailResponseParser.asObjectMap(players[0])?['hp'];
  final second = TinygrailResponseParser.asObjectMap(players[1])?['hp'];
  if (first is! num || second is! num) return null;
  return first > second
      ? '胜利'
      : first < second
      ? '惜败'
      : '平局';
}

/// 领奖或退款后由服务端返回的结算回执
class DuelReceipt {
  /// 读取实际到账及其对应对局
  ///
  /// [json] 操作响应或大厅里的结算回执
  DuelReceipt.fromJson(Map<String, Object?> json)
    : ticket =
          _identifier(json['id']) ?? (throw const FormatException('结算回执缺少对战票')),
      match = _identifier(json['match']),
      held = _nonnegative(json['held']),
      refund = _nonnegative(json['refund']),
      _hasHero = json['hero'] != null,
      rows = _rewardRows(json['rows']);

  /// 已完成结算的票号
  final String ticket;

  /// 达标局编号，退款时可为空
  final String? match;

  /// 已到账股数
  final int held;

  /// 实际退款金额
  final int refund;
  final bool _hasHero;

  /// 各角色的奖励分配结果
  final List<DuelReward> rows;

  /// 回执是否只记录对战票退款
  bool get isRefund => !_hasHero && rows.isEmpty && refund > 0;
}

/// 一次领奖预览及确认所需的校验码
class DuelQuote {
  /// 读取预览结果及对应的 hash
  ///
  /// [json] 预览接口返回的 Value
  DuelQuote.fromJson(Map<String, Object?> json)
    : hash =
          _identifier(json['hash']) ??
          (throw const FormatException('无法确认本次奖励')),
      locked = _nonnegative(_object(json['quote'])['locked']),
      held = _nonnegative(_object(json['quote'])['held']),
      rows = _rewardRows(_object(json['quote'])['rows']),
      handled =
          _nonnegative(_object(json['quote'])['filled']) +
          _nonnegative(_object(json['quote'])['funded']) +
          _nonnegative(_object(json['quote'])['consumed']) +
          _nonnegative(_object(json['quote'])['shards']);

  /// 提交领奖请求时使用的报价校验码
  final String hash;

  /// 预留待分配的股数
  final int locked;

  /// 报价预计保留的股数
  final int held;

  /// 报价中出售、融资、充能或碎片消耗的合计，用于校验全部保留
  final int handled;

  /// 各角色的奖励分配预览
  final List<DuelReward> rows;

  /// 核对每个角色的股份都会到账
  bool get keepsAll =>
      handled == 0 &&
      held == locked &&
      rows.fold(0, (sum, row) => sum + row.held) == held &&
      rows.every((row) => row.held == row.count);
}

/// 回执中的一项角色奖励
class DuelReward {
  /// 读取角色展示资料、股数和对局买盘快照
  ///
  /// [json] 奖励预览或结算回执中的条目
  DuelReward.fromJson(Map<String, Object?> json)
    : card = _object(json['card']),
      count = _nonnegative(json['count']),
      held = _nonnegative(json['held']);

  /// 服务端返回的角色资料及买盘快照
  final Map<String, Object?> card;

  /// 分配给该角色的总股数
  final int count;

  /// 预览保留或回执到账的股数
  final int held;

  /// 角色 ID
  int get id => TinygrailResponseParser.asInt(card['Id']);

  /// 生成奖励卡片，使用本对局最高买价对应的股数
  ///
  /// [preview] 同一张票和对局的报价条目，可为空
  TinygrailCharacterRewardItem toItem({({double price, int amount})? preview}) {
    final bids = card['Bids'];
    var price = bids == null ? preview?.price ?? 0.0 : 0.0;
    var available = bids == null ? preview?.amount ?? 0 : 0;
    if (bids is List) {
      for (final entry in bids) {
        final bid = TinygrailResponseParser.asObjectMap(entry);
        final nextPrice = TinygrailResponseParser.asDouble(bid?['Price']);
        final amount = TinygrailResponseParser.asInt(bid?['Amount']);
        if (!nextPrice.isFinite || nextPrice <= 0 || amount <= 0) continue;
        if (nextPrice > price) {
          price = nextPrice;
          available = amount;
        } else if (nextPrice == price) {
          available += amount;
        }
      }
    }
    return TinygrailCharacterRewardItem(
      id: id,
      name: TinygrailResponseParser.asString(card['Name']),
      cover: TinygrailResponseParser.asString(card['Icon']),
      level: TinygrailResponseParser.asInt(card['Level']),
      currentPrice: TinygrailResponseParser.asDouble(card['Price']),
      amount: held,
      sellPrice: price,
      sellAmount: math.min(held, available),
      rate: 0,
      financePrice: 0,
    );
  }
}

/// 读取结构化响应对象
///
/// [value] 接口返回的对象
Map<String, Object?> _object(Object? value) =>
    TinygrailResponseParser.asObjectMap(value) ??
    (throw const FormatException('对战响应缺少数据'));

/// 读取接口约定的非负计数
///
/// [value] 服务端返回的计数
int _nonnegative(Object? value) {
  if (value is num && value.isFinite && value >= 0 && value == value.round()) {
    return value.toInt();
  }
  throw const FormatException('对战响应中的数量无效');
}

/// 读取票号、对局号或校验码
///
/// [value] 接口标识，可为空
String? _identifier(Object? value) => switch (value) {
  final String text when text.isNotEmpty => text,
  final int number when number > 0 => number.toString(),
  _ => null,
};

/// 读取角色奖励并校验角色 ID 唯一
///
/// [value] 预览或结算回执中的 rows
List<DuelReward> _rewardRows(Object? value) {
  final rows = TinygrailResponseParser.asObjectList(value, DuelReward.fromJson);
  final ids = <int>{};
  if (rows == null || rows.any((row) => row.id <= 0 || !ids.add(row.id))) {
    throw const FormatException('对战奖励缺少角色资料');
  }
  return rows;
}
