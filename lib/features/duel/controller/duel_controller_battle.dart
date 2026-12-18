part of 'duel_controller.dart';

/// 提交开局、推进回合并领取当前对战奖励
extension _DuelBattle on DuelController {
  // 单票最多三局，每局最多八个回合，另为原票开局保留操作次数
  static const _maxActions = 32;

  /// 根据已有票或新票发送一次开局请求
  ///
  /// [units] 新局或原票的倍率
  /// [hero] 大厅或原局主将
  Future<void> _start(int units, int hero) async {
    final value = await _send('start', {
      'hero': hero,
      'auto': true,
      'units': units,
    });
    _applySeat(value);
  }

  /// 末回合响应丢失时按对局编号从战报恢复免费局结果
  ///
  /// [game] 中断前服务端提供的对局资料
  Future<void> _recoverFreeResult(DuelGame game) async {
    freeChallenge = game.challenge;
    freeResult = '对局已完成';
    try {
      freeResult =
          await repository.historyOutcome(game.id!, _generation!, _reads) ??
          freeResult;
    } catch (_) {
      // 战报不可用时仍可结束已经回到大厅的免费局
    }
    _requireSession();
    canContinueAfterFree = await checkNextPaid();
  }

  /// 按阶段推进回合，待领奖时直接走全部保留
  Future<void> _drive() async {
    for (var submitted = 0; submitted < _maxActions; submitted++) {
      _requireSession();
      final current = seat!;
      switch (current.phase) {
        case DuelPhase.pending:
          await _claim(current);
          return;
        case DuelPhase.idle:
          return;
        case DuelPhase.retry:
          if (lobby?.accepting != true) return;
          _showStage('正在开局', inBattle: true);
          await _start(current.units, current.game?.heroId ?? lobby!.hero);
          if (seat!.ticket != current.ticket) {
            throw const FormatException('暂时无法确认原票对战');
          }
        case DuelPhase.playing:
          _showStage(
            '正在对战',
            inBattle: true,
            round: (game: current.attempts + 1, round: current.game!.round),
          );
          final value = await _send('action', {
            'auto': true,
            'boost': false,
            'change': false,
          });
          _applySeat(value);
          if (current.units == 0 && seat!.phase == DuelPhase.idle) {
            final resolved = TinygrailResponseParser.asObjectMap(value['turn']);
            freeResult =
                duelOutcome(resolved?['players']) ??
                seat!.game?.outcome ??
                '对局已完成';
            freeChallenge = current.game!.challenge;
            _showStage('正在读取对战状态');
            canContinueAfterFree = await checkNextPaid();
            return;
          }
      }
      if (seat!.revision <= current.revision) {
        throw const FormatException('对局尚未推进，请核对最新进度');
      }
    }
    throw const FormatException('请核对最新对局进度');
  }

  /// 确认全保留人数、股数和 hash 后领取当前票
  ///
  /// [current] 已进入待领奖的对局
  Future<void> _claim(DuelSeat current) async {
    _showStage('正在领取奖励');
    final first = await _quote(current, const []);
    final keep = first.rows.map((row) => row.id).toList();
    final quote = keep.isEmpty ? first : await _quote(current, keep);
    if (!quote.keepsAll ||
        quote.rows.length != keep.length ||
        quote.rows.any((row) => !keep.contains(row.id))) {
      throw const FormatException('暂时无法确认全部保留的股数');
    }
    local.claimTicket = local.quotesTicket = current.ticket;
    local.claimMatch = local.quotesMatch = current.game!.id;
    local.bids.clear();
    for (final row in quote.rows) {
      final item = row.toItem();
      if (item.canSell) {
        local.bids[row.id] = (price: item.sellPrice, amount: item.sellAmount);
      }
    }
    await local.save();
    final value = await _send('claim', {'keep': keep, 'quote': quote.hash});
    _applySeat(value);
    final receipt = seat!.receipt;
    if (receipt == null || !_matchesClaim(receipt)) {
      throw const FormatException('暂时无法确认本次结算回执');
    }
    result = receipt;
    if (!completedExisting) unawaited(_syncBalance());
  }

  /// 获取当前票的结算报价并校对对局是否仍可领奖
  ///
  /// [current] 开始领奖时的对局
  /// [keep] 要保留的角色 ID
  Future<DuelQuote> _quote(DuelSeat current, List<int> keep) async {
    final value = await _send('preview', {'keep': keep});
    if (value['state'] != null) _applySeat(value);
    if (seat!.phase != DuelPhase.pending ||
        seat!.ticket != current.ticket ||
        seat!.game?.id != current.game?.id) {
      throw const FormatException('待领奖对局已更新，请核对最新进度');
    }
    return DuelQuote.fromJson(value);
  }
}
