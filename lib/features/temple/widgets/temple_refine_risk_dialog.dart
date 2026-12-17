import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/widgets/app_confirm_dialog.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_odds_card.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_palette.dart';

/// 圣殿精炼高风险确认弹窗的用户选择结果
enum TempleRefineConfirmDecision {
  /// 取消本次提交，不记录免确认状态
  cancelled,

  /// 仅确认本次精炼提交，不记录免确认状态
  confirmOnce,

  /// 确认本次精炼提交，并在本次打开页面期间对当前模式不再确认
  confirmAndSkipMode,
}

/// 判断当前精炼条件是否需要二次确认
///
/// 继承等级的首次精炼必须确认
/// 其余情况在等级达到 +10 或使用极限模式时确认，当前模式已设为免确认时跳过
///
/// [panel] 当前精炼面板
/// [mode] 当前选中的精炼模式
/// [skippedModes] 本次打开页面期间已选择不再确认的模式集合
bool needsTempleRefineConfirm({
  required TempleRefinePanel panel,
  required TempleRefineMode mode,
  required Set<TempleRefineMode> skippedModes,
}) {
  if (panel.legacy) {
    return true;
  }
  final isHighRisk =
      panel.refine >= templeRefineHighLevelRiskThreshold ||
      mode == TempleRefineMode.extreme;
  return isHighRisk && !skippedModes.contains(mode);
}

/// 显示精炼风险提示并返回用户的确认选择
///
/// [context] 当前组件树上下文
/// [characterName] 当前圣殿所属角色名称，为空时显示角色编号
/// [characterId] 当前圣殿所属角色编号
/// [panel] 打开弹窗时的精炼面板
/// [option] 当前模式的费用与概率
/// [invalidatedListenable] 精炼条件或授权会话变化、精炼页退出时的失效通知
Future<TempleRefineConfirmDecision> showTempleRefineRiskDialog(
  BuildContext context, {
  required String characterName,
  required int characterId,
  required TempleRefinePanel panel,
  required TempleRefineOption option,
  required ValueListenable<bool> invalidatedListenable,
}) async {
  final colorScheme = Theme.of(context).colorScheme;
  final palette = TempleRefinePalette(colorScheme);
  final isLightNormal =
      option.mode == TempleRefineMode.normal &&
      colorScheme.brightness == Brightness.light;
  final confirmColor = isLightNormal ? null : palette.colorForMode(option.mode);
  var decision = TempleRefineConfirmDecision.cancelled;

  final confirmed = await showAppConfirmDialog(
    context,
    title: '确认精炼',
    message: '',
    icon: Icons.warning_amber_rounded,
    confirmText: '精炼',
    middleButtonText: '精炼，本次不再确认',
    cancelText: '取消',
    confirmColor: confirmColor,
    content: _TempleRefineRiskDialogContent(
      characterName: characterName,
      characterId: characterId,
      panel: panel,
      option: option,
      invalidatedListenable: invalidatedListenable,
    ),
    onConfirm: () async {
      if (!invalidatedListenable.value) {
        decision = TempleRefineConfirmDecision.confirmOnce;
      }
      return true;
    },
    onMiddleButtonPressed: () async {
      if (!invalidatedListenable.value) {
        decision = TempleRefineConfirmDecision.confirmAndSkipMode;
      }
      return true;
    },
  );

  if (!confirmed || invalidatedListenable.value) {
    return TempleRefineConfirmDecision.cancelled;
  }
  return decision;
}

/// 显示精炼的级别、费用及结果概率，条件失效时关闭弹窗
class _TempleRefineRiskDialogContent extends StatefulWidget {
  /// 创建精炼风险确认弹窗正文
  ///
  /// [characterName] 当前圣殿所属角色名称
  /// [characterId] 当前圣殿所属角色编号
  /// [panel] 打开弹窗时的精炼面板
  /// [option] 当前模式的费用与概率
  /// [invalidatedListenable] 上下文失效通知源
  const _TempleRefineRiskDialogContent({
    required this.characterName,
    required this.characterId,
    required this.panel,
    required this.option,
    required this.invalidatedListenable,
  });

  /// 当前圣殿所属角色名称
  final String characterName;

  /// 当前圣殿所属角色编号
  final int characterId;

  /// 弹窗打开前捕获的精炼面板快照
  final TempleRefinePanel panel;

  /// 当前模式的费用与概率
  final TempleRefineOption option;

  /// 上下文失效通知源
  final ValueListenable<bool> invalidatedListenable;

  /// 创建弹窗正文状态
  @override
  State<_TempleRefineRiskDialogContent> createState() =>
      _TempleRefineRiskDialogContentState();
}

/// 监听精炼条件和授权会话，在失效时关闭当前确认弹窗
class _TempleRefineRiskDialogContentState
    extends State<_TempleRefineRiskDialogContent> {
  ModalRoute<dynamic>? _dialogRoute;
  NavigatorState? _dialogNavigator;
  bool _dismissScheduled = false;

  /// 注册上下文失效监听
  @override
  void initState() {
    super.initState();
    widget.invalidatedListenable.addListener(_handleInvalidatedChanged);
  }

  /// 捕获当前弹窗所属路由与导航器，用于失效时精确移除自身路由
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dialogRoute = ModalRoute.of(context);
    _dialogNavigator = Navigator.of(context);
    if (widget.invalidatedListenable.value) {
      _scheduleSafeDismiss();
    }
  }

  /// 释放上下文失效监听
  @override
  void dispose() {
    widget.invalidatedListenable.removeListener(_handleInvalidatedChanged);
    super.dispose();
  }

  /// 上下文失效时安排移除自身弹窗路由
  void _handleInvalidatedChanged() {
    if (widget.invalidatedListenable.value) {
      _scheduleSafeDismiss();
    }
  }

  /// 在当前帧结束后仅移除该确认弹窗
  void _scheduleSafeDismiss() {
    if (_dismissScheduled) {
      return;
    }
    _dismissScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = _dialogNavigator;
      final route = _dialogRoute;
      if (navigator != null &&
          navigator.mounted &&
          route != null &&
          route.isActive) {
        navigator.removeRoute(route);
      }
    });
  }

  /// 构建精炼风险确认弹窗正文
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final trimmedName = widget.characterName.trim();
    final displayName = trimmedName.isEmpty
        ? '#${widget.characterId}'
        : trimmedName;
    final panel = widget.panel;
    final option = widget.option;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.subtleSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      displayName,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    Text(
                      '${option.mode.label} · 当前 +${panel.refine}',
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '本次消耗 1 固定资产，${Formatters.tinygrailCurrency(option.cost)}',
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        TempleRefineOddsCard(
          option: option,
          previous: panel.previous,
          showSurface: colorScheme.brightness != Brightness.dark,
        ),
      ],
    );
  }
}
