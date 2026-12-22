import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/auth/tinygrail_auth_repository.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/storage/app_preferences.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/user_error_message.dart';
import 'package:magrail_app/core/widgets/app_confirm_dialog.dart';
import 'package:magrail_app/features/auth/view/tinygrail_auth_page.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';
import 'package:magrail_app/features/chara/model/tinygrail_character_reward_item.dart';
import 'package:magrail_app/features/duel/controller/duel_controller.dart';
import 'package:magrail_app/features/duel/model/duel_state.dart';
import 'package:magrail_app/features/duel/repository/duel_repository.dart';
import 'package:magrail_app/features/scratch_ticket/widgets/scratch_ticket_result_sheet.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

part 'duel_loading_label.dart';
part 'duel_reward_sheet.dart';

bool _entryOpen = false;

enum _DuelDestination { reward, next, authorize }

/// 从个人页打开圣殿对战确认框
///
/// [context] 个人页导航上下文
/// [repository] 对战接口
/// [userRepository] 个人账户和余额仓库
/// [characterRepository] 角色详情及出售仓库
/// [auth] 当前授权会话
/// [preferences] 本地恢复记录
Future<void> showDuelSheet(
  BuildContext context, {
  required DuelRepository repository,
  required UserRepository userRepository,
  required CharacterDetailRepository characterRepository,
  required TinygrailAuthRepository auth,
  required AppPreferences preferences,
}) async {
  if (_entryOpen) {
    AppToast.info(context, text: '正在处理上次对战，请稍后再试');
    return;
  }
  _entryOpen = true;
  var showLastReceipt = true;
  try {
    while (true) {
      final controller = DuelController(
        repository,
        userRepository,
        auth,
        preferences,
      );
      _DuelDestination? destination;
      try {
        if (!context.mounted) return;
        unawaited(controller.load(showLastReceipt: showLastReceipt));
        destination = await showAppConfirmDialogRoute<_DuelDestination>(
          context,
          builder: (_) => _DuelConfirmation(controller: controller),
        );
        if (!context.mounted || destination == null) return;
        if (destination == _DuelDestination.reward &&
            controller.result != null) {
          final receipt = controller.result!;
          final canContinue = await _showRewardSheet(
            context,
            controller,
            characterRepository,
            receipt,
          );
          if (controller.isSessionCurrent) {
            await controller.acknowledge(receipt);
          }
          if (!canContinue) return;
          destination = _DuelDestination.next;
        }
      } finally {
        controller.close();
        await controller.activeOperation;
        controller.dispose();
      }

      if (destination == _DuelDestination.authorize && context.mounted) {
        final authorized = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(
            builder: (_) => TinygrailAuthPage(
              authRepository: auth,
              preferences: preferences,
              onAuthenticated: () async {
                try {
                  await userRepository.fetchUserAssets();
                } catch (_) {
                  // 对战打开时会再读取当前会话
                }
              },
            ),
          ),
        );
        if (authorized != true) return;
      }
      showLastReceipt = destination != _DuelDestination.next;
    }
  } catch (_) {
    if (context.mounted) AppToast.error(context, text: '暂时无法打开圣殿对战');
  } finally {
    _entryOpen = false;
  }
}

enum _DuelAction {
  start,
  advance,
  show,
  check,
  refresh,
  authorize,
  close,
  next,
}

typedef _DuelPrompt = ({
  String title,
  String message,
  String label,
  _DuelAction action,
});

/// 根据大厅、对局和回执状态显示单按钮确认框
class _DuelConfirmation extends StatefulWidget {
  /// 绑定对战控制器
  ///
  /// [controller] 当前对战流程
  const _DuelConfirmation({required this.controller});
  final DuelController controller;

  /// 创建确认框状态
  @override
  State<_DuelConfirmation> createState() => _DuelConfirmationState();
}

/// 保存正在执行的确认内容以避免加载时跳动
class _DuelConfirmationState extends State<_DuelConfirmation> {
  _DuelPrompt? _confirmed;

  /// 显示当前可执行的主要动作
  ///
  /// [context] 确认框的组件树上下文
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      final prompt = controller.busy
          ? _confirmed ?? _prompt('圣殿对战', '', '', _DuelAction.refresh)
          : _currentPrompt();
      final multiplier = controller.maximumMultiplier;
      return PopScope<_DuelDestination>(
        canPop: !controller.battling,
        child: AppConfirmDialog(
          title: prompt.title,
          message: prompt.message,
          icon: Icons.casino_outlined,
          confirmText: prompt.label,
          confirmEnabled: !controller.busy,
          confirmChild: controller.busy
              ? _DuelLoadingLabel(
                  stage: controller.stage,
                  turn: controller.turn,
                )
              : null,
          showCancelButton: false,
          onConfirm: () async {
            if (!controller.busy) unawaited(_perform(prompt, multiplier));
            return false;
          },
        ),
      );
    },
  );

  /// 按活动对局、待领奖和购票条件生成主操作
  _DuelPrompt _currentPrompt() {
    final state = widget.controller;
    if (state.needsAuthorization) {
      return _prompt('需要授权', '请重新授权后查看当前对战。', '重新授权', _DuelAction.authorize);
    }
    if (state.problem case final problem?) {
      return state.needsCheck
          ? _prompt('对战进度待核对', problem, '核对进度', _DuelAction.check)
          : _prompt('暂时无法读取对战状态', problem, '重新读取', _DuelAction.refresh);
    }
    if (state.result case final receipt?) {
      final roles = receipt.rows.where((row) => row.held > 0).length;
      return _prompt(
        receipt.isRefund ? '对战票已退款' : '对战已结算',
        receipt.isRefund
            ? '已退回 ${Formatters.tinygrailCurrency(receipt.refund)}'
            : '获得 $roles 个角色 · ${Formatters.groupedNumber(receipt.held)} 股',
        '查看结果',
        _DuelAction.show,
      );
    }
    if (state.freeResult case final result?) {
      return _prompt(
        result,
        state.freeChallenge ? '主动挑战已完成' : '免费练习已完成',
        state.canContinueAfterFree ? '继续对战' : '完成',
        state.canContinueAfterFree ? _DuelAction.next : _DuelAction.close,
      );
    }
    final seat = state.seat;
    if (seat == null) return _prompt('圣殿对战', '', '重新读取', _DuelAction.refresh);
    return switch (seat.phase) {
      DuelPhase.playing => _prompt(
        seat.units > 0
            ? '继续 ${seat.units} 倍对战'
            : seat.game!.challenge
            ? '继续主动挑战'
            : '继续免费练习',
        '第 ${seat.attempts + 1} 局 · 第 ${seat.game!.round} 回合\n'
            '${seat.units > 0 ? '继续使用原票，无需再次付费。' : '本局无股份奖励。'}',
        '继续对战',
        _DuelAction.advance,
      ),
      DuelPhase.retry when state.lobby?.accepting != true => _prompt(
        '暂时无法再战',
        '恢复开局后可继续使用原票。',
        '重新检查',
        _DuelAction.refresh,
      ),
      DuelPhase.retry => _prompt(
        '使用原票再战',
        '${seat.units} 倍 · 已完成 ${seat.attempts} / 3 局\n本次无需再次付费。',
        '继续对战',
        _DuelAction.advance,
      ),
      DuelPhase.pending => _prompt(
        '奖励待领取',
        '本次奖励将全部保留。',
        '领取奖励',
        _DuelAction.advance,
      ),
      DuelPhase.idle => _purchasePrompt(),
    };
  }

  /// 显示最新额度、余额及用户要确认的实际费用
  _DuelPrompt _purchasePrompt() {
    final state = widget.controller;
    final lobby = state.lobby!;
    final blocked = !lobby.paid
        ? '奖励对战暂未开放'
        : !lobby.accepting
        ? '暂时停止新开对局'
        : !lobby.selling
        ? '暂时停止购票'
        : null;
    if (blocked != null) {
      return _prompt(blocked, '', '重新检查', _DuelAction.refresh);
    }
    if (lobby.remaining == 0) {
      return _prompt('今日对战额度已用完', '', '关闭', _DuelAction.close);
    }
    if (state.balance == null) {
      return _prompt('暂时无法读取余额', '', '重新读取', _DuelAction.refresh);
    }
    final balance = Formatters.tinygrailCurrency(state.balance!);
    final multiplier = state.maximumMultiplier;
    const price = DuelController.ticketPrice;
    if (multiplier <= 0) {
      return _prompt(
        '余额不足',
        '当前余额 $balance，开局至少需要 ${Formatters.tinygrailCurrency(price)}。',
        '关闭',
        _DuelAction.close,
      );
    }
    final shares = Formatters.groupedNumber(
      multiplier * DuelController.sharesPerTicket,
    );
    final cost = Formatters.tinygrailCurrency(multiplier * price);
    final purchase = '消耗 $cost 开始 $multiplier 倍对战，最多获得 $shares 股';
    final terms = multiplier < lobby.remaining
        ? '今日剩余 ${lobby.remaining} 份 · 余额 $balance\n本次$purchase'
        : purchase;
    final notice = state.purchaseNotice;
    return _prompt(
      '开始 $multiplier 倍对战',
      notice == null ? terms : '$notice\n$terms',
      '开始对战',
      _DuelAction.start,
    );
  }

  /// 执行用户确认的操作并在需要时直接展示奖励
  ///
  /// [prompt] 用户确认时的弹窗内容
  /// [multiplier] 用户确认时的倍率
  Future<void> _perform(_DuelPrompt prompt, int multiplier) async {
    final controller = widget.controller;
    switch (prompt.action) {
      case _DuelAction.close:
        Navigator.of(context).pop();
        return;
      case _DuelAction.authorize:
        Navigator.of(context).pop(_DuelDestination.authorize);
        return;
      case _DuelAction.next:
        Navigator.of(context).pop(_DuelDestination.next);
        return;
      case _DuelAction.show:
        Navigator.of(context).pop(_DuelDestination.reward);
        return;
      default:
        _confirmed = prompt;
    }
    await switch (prompt.action) {
      _DuelAction.start => controller.start(multiplier),
      _DuelAction.advance => controller.continueExisting(),
      _DuelAction.check => controller.load(resume: true),
      _ => controller.load(),
    };
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (controller.result != null &&
        (prompt.action == _DuelAction.start ||
            prompt.action == _DuelAction.advance ||
            prompt.action == _DuelAction.check)) {
      Navigator.of(context).pop(_DuelDestination.reward);
    }
  }

  /// 组装确认框文案和动作
  ///
  /// [title] 标题
  /// [message] 说明
  /// [label] 主按钮文案
  /// [action] 确认动作
  _DuelPrompt _prompt(
    String title,
    String message,
    String label,
    _DuelAction action,
  ) => (title: title, message: message, label: label, action: action);
}
