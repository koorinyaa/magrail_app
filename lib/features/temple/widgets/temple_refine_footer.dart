import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/features/temple/controller/temple_refine_v2_controller.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_palette.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 显示精炼费用、账户余额和提交操作
class TempleRefineFooter extends StatelessWidget {
  /// 创建精炼页面底部操作栏
  ///
  /// [key] Flutter 组件标识
  /// [controller] 精炼页面状态控制器
  /// [onSubmit] 点击精炼按钮的提交回调，已绑定当前面板、模式与确认版本号
  /// [isBusy] 是否正在处理确认弹窗或精炼提交以防止重复触发
  const TempleRefineFooter({
    super.key,
    required this.controller,
    required this.onSubmit,
    this.isBusy = false,
  });

  /// 精炼页面状态控制器
  final TempleRefineV2Controller controller;

  /// 点击精炼按钮的提交回调
  final VoidCallback onSubmit;

  /// 是否正在处理确认弹窗或精炼提交
  final bool isBusy;

  /// 构建精炼页面底部操作栏
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final restrictionReason = controller.footerRestrictionReason;
    final panel = controller.panel;
    final balance = controller.balance;
    final option = controller.currentOption;
    final isInitialLoading = controller.isLoadingPanel && panel == null;
    final buttonBg = palette.colorForMode(controller.selectedMode);
    final buttonFg =
        controller.selectedMode == TempleRefineMode.normal && !palette.isDark
        ? colorScheme.onPrimary
        : ThemeData.estimateBrightnessForColor(buttonBg) == Brightness.dark
        ? Colors.white
        : Colors.black;
    final buttonEnabled = !isInitialLoading && controller.canSubmit && !isBusy;
    final showFundsSummary = !controller.sessionInvalidated && panel != null;
    final showRestriction = !isInitialLoading && restrictionReason != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isInitialLoading)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Skeletonizer(
              enabled: true,
              child: _buildFundsSummaryWrap(
                colorScheme: colorScheme,
                // 用同样的文字布局保持加载前后的底栏高度一致
                costText: '消耗 1 固定资产，${Formatters.tinygrailCurrency(100000)}',
                balanceText:
                    '账户余额：${Formatters.tinygrailCompactCurrency(1000000)}',
              ),
            ),
          )
        else if (showFundsSummary)
          Padding(
            padding: EdgeInsets.only(bottom: showRestriction ? 6 : 8),
            child: _buildFundsSummaryWrap(
              colorScheme: colorScheme,
              costText: option != null && option.isCostValid
                  ? '消耗 1 固定资产，${Formatters.tinygrailCurrency(option.cost)}'
                  : null,
              balanceText:
                  '账户余额：${balance == null ? '—' : Formatters.tinygrailCompactCurrency(balance)}',
            ),
          ),
        if (showRestriction)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: palette.dangerForeground,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    restrictionReason,
                    style: TextStyle(
                      color: palette.dangerForeground,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        FilledButton(
          onPressed: buttonEnabled ? onSubmit : null,
          style: FilledButton.styleFrom(
            backgroundColor: buttonBg,
            foregroundColor: buttonFg,
            disabledBackgroundColor: colorScheme.onSurface.withValues(
              alpha: 0.12,
            ),
            disabledForegroundColor: colorScheme.onSurface.withValues(
              alpha: 0.38,
            ),
            minimumSize: const Size.fromHeight(46),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (controller.isSubmitting || isInitialLoading) ...[
                SizedBox.square(
                  dimension: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  _buttonLabel(
                    option: option,
                    isInitialLoading: isInitialLoading,
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 为加载骨架和正式内容共用消耗与余额的排版
  ///
  /// [colorScheme] 当前主题配色方案
  /// [costText] 本次消耗文案，费用无效时为空
  /// [balanceText] 缩略余额文案
  Widget _buildFundsSummaryWrap({
    required ColorScheme colorScheme,
    required String? costText,
    required String balanceText,
  }) {
    final costStyle = TextStyle(
      color: colorScheme.onSurface,
      fontSize: 12,
      fontWeight: FontWeight.w700,
      height: 1.35,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final balanceStyle = TextStyle(
      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.78),
      fontSize: 12,
      fontWeight: FontWeight.w700,
      height: 1.1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final balanceTextWidget = Text(
      balanceText,
      textAlign: TextAlign.right,
      style: balanceStyle,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (costText == null) {
          return SizedBox(width: double.infinity, child: balanceTextWidget);
        }
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        // 窄屏或大字号下固定分两行，避免骨架占位与实际金额位数差异导致底栏高度跳动
        final stackLines = constraints.maxWidth < 360 || textScale > 1.2;
        if (stackLines) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(costText, style: costStyle),
              const SizedBox(height: 3),
              balanceTextWidget,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: Text(costText, style: costStyle)),
            const SizedBox(width: 12),
            balanceTextWidget,
          ],
        );
      },
    );
  }

  /// 生成当前状态对应的主按钮文案
  ///
  /// [option] 当前选中模式方案，可为空
  /// [isInitialLoading] 是否处于首次面板加载阶段
  String _buttonLabel({
    required TempleRefineOption? option,
    required bool isInitialLoading,
  }) {
    if (isInitialLoading) return '加载中…';
    if (controller.sessionInvalidated) return '授权状态已变更';
    if (controller.authExpired) return '授权已过期';
    if (controller.isSubmitting) return '正在结算…';
    if (controller.needsPanelRefresh || option == null) {
      return '暂不可精炼';
    }
    if (!option.isCostValid) {
      return '费用超出上限';
    }
    return '开始精炼';
  }
}
