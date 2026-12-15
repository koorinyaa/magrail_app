part of 'bot_records.dart';

/// 圣殿对战的票据、执行说明及处理状态
final class BotDuelResult extends BotRecordResult {
  /// 读取圣殿对战结果
  ///
  /// [data] 结构化对战结果
  BotDuelResult._fromJson(Map<String, Object?> data)
    : pending = _duelFlag(data['pending']),
      tickets = [
        for (final ticket in _objects(data['tickets']))
          BotDuelTicket._fromJson(ticket),
      ],
      events = switch (data['events']) {
        final List events => events.map(_text).toList(growable: false),
        _ => _invalid(),
      };

  /// 是否还有对局进度待处理或待核对
  final bool pending;

  /// 有奖对战的票据
  final List<BotDuelTicket> tickets;

  /// 服务端记录的执行说明
  final List<String> events;
}

/// 单张有奖对战票及其对局和结算记录
final class BotDuelTicket {
  /// 读取单张有奖票的记录
  ///
  /// [data] 有奖票明细
  BotDuelTicket._fromJson(Map<String, Object?> data)
    : units = _wholeNumber(data['units']),
      purchased = _duelFlag(data['purchased']),
      heroName = _text(data['heroName']),
      status = _text(data['status']),
      held = _wholeNumber(data['held']),
      fee = _amountText(data['fee'], allowEmpty: true),
      refund = _amountText(data['refund'], allowEmpty: true),
      rewards = _recordRewards(data['rewards']),
      matches = [
        for (final match in _objects(data['matches']))
          BotDuelMatch._fromJson(match),
      ];

  /// 票包含的份数
  final int units;

  /// 本次托管是否确认购买了这张票
  final bool purchased;

  /// 主将名称，资料缺失时为空
  final String heroName;

  /// 服务端记录的票据状态
  final String status;

  /// 结算确认保留的总股数
  final int held;

  /// 票价，金额缺失时为空，接手已有票时仅供参考
  final String fee;

  /// 已确认退款，金额缺失时为空
  final String refund;

  /// 结算确认保留的角色股份
  final List<BotRecordReward> rewards;

  /// 可查询的对局明细，恢复后可能只保留结算
  final List<BotDuelMatch> matches;
}

/// 单局有奖对战的已记录回合和结果
final class BotDuelMatch {
  /// 读取单局结果
  ///
  /// [data] 单局对战明细
  BotDuelMatch._fromJson(Map<String, Object?> data)
    : rounds = _wholeNumber(data['rounds']),
      outcome = _text(data['outcome']);

  /// 记录中的回合数
  final int rounds;

  /// 服务端记录的胜负结果
  final String outcome;
}

/// 读取对战记录中的布尔字段
///
/// [value] 接口字段
bool _duelFlag(Object? value) => value is bool ? value : _invalid();
