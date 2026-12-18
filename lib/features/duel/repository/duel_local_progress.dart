import 'dart:convert';

import 'package:magrail_app/core/network/tinygrail_response.dart';
import 'package:magrail_app/core/storage/app_preferences.dart';

/// 当前账户最近一次对战的恢复资料
class DuelLocalProgress {
  /// 读取该账号的本地对战记录
  ///
  /// [preferences] 应用本地偏好设置
  /// [owner] 对战大厅返回的账户 ID
  DuelLocalProgress(this._preferences, this._owner) {
    final raw = _preferences.readDuelProgress(_owner);
    if (raw == null) return;
    final json = TinygrailResponseParser.asObjectMap(jsonDecode(raw));
    if (json == null) throw const FormatException('无法读取上次对战的进度');
    purchaseRevision = json['purchaseRevision'] as int?;
    purchaseReceipt = json['purchaseReceipt'] as String?;
    claimTicket = json['claimTicket'] as String?;
    claimMatch = json['claimMatch'] as String?;
    seenReceipt = json['seenReceipt'] as String?;
    salesReceipt = json['salesReceipt'] as String?;
    quotesTicket = json['quotesTicket'] as String?;
    quotesMatch = json['quotesMatch'] as String?;
    final sales =
        TinygrailResponseParser.asObjectMap(json['sales']) ?? const {};
    for (final entry in sales.entries) {
      final id = int.tryParse(entry.key);
      final amount = entry.value;
      if (id != null && amount is int) soldAmounts[id] = amount;
    }
    final quotes =
        TinygrailResponseParser.asObjectMap(json['quotes']) ?? const {};
    for (final entry in quotes.entries) {
      final id = int.tryParse(entry.key);
      final values = entry.value;
      if (id != null &&
          values is List &&
          values.length == 2 &&
          values[0] is num &&
          values[1] is int) {
        bids[id] = (
          price: (values[0] as num).toDouble(),
          amount: values[1] as int,
        );
      }
    }
  }

  final AppPreferences _preferences;
  final int _owner;
  Future<void> _write = Future.value();

  /// 购票前的对局版本，开局结果未确认时用于核对大厅
  int? purchaseRevision;

  /// 购票前可见的最近一张回执，可为空
  String? purchaseReceipt;

  /// App 上次处理的对战票，可为空
  String? claimTicket;

  /// App 提交领奖时对应的对局编号，可为空
  String? claimMatch;

  /// 已展示过的最近一张回执
  String? seenReceipt;

  /// 保存了出售状态的回执
  String? salesReceipt;

  /// 按角色保存已提交的股数，零表示出售结果未确认
  final soldAmounts = <int, int>{};

  /// 买盘快照所属的票号，可为空
  String? quotesTicket;

  /// 买盘快照所属的对局编号，可为空
  String? quotesMatch;

  /// 按角色保存已核对的单价及该价位股数
  final bids = <int, ({double price, int amount})>{};

  /// 按调用顺序持久化，避免同一回执的出售记录互相覆盖
  Future<void> save() {
    final data = jsonEncode({
      'purchaseRevision': purchaseRevision,
      'purchaseReceipt': purchaseReceipt,
      'claimTicket': claimTicket,
      'claimMatch': claimMatch,
      'seenReceipt': seenReceipt,
      'salesReceipt': salesReceipt,
      'quotesTicket': quotesTicket,
      'quotesMatch': quotesMatch,
      'sales': soldAmounts.map((id, amount) => MapEntry('$id', amount)),
      'quotes': bids.map((id, bid) => MapEntry('$id', [bid.price, bid.amount])),
    });
    final saving = _write.then(
      (_) => _preferences.saveDuelProgress(_owner, data),
    );
    _write = saving.then<void>((_) {}, onError: (Object _) {});
    return saving;
  }
}
