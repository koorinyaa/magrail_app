import 'package:flutter/material.dart';
import 'package:magrail_app/features/temple/controller/temple_refine_v2_controller.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_palette.dart';

/// 显示授权变更、授权过期、刷新进度或刷新失败提示
class TempleRefineStatusSection extends StatelessWidget {
  /// 创建圣殿精炼状态提示区
  ///
  /// [key] Flutter 组件标识
  /// [controller] 精炼页面状态控制器
  /// [onRefresh] 点击错误区刷新精炼状态按钮回调
  /// [onReauthorize] 点击授权过期区重新授权按钮回调，正在打开授权页时为空
  const TempleRefineStatusSection({
    super.key,
    required this.controller,
    required this.onRefresh,
    required this.onReauthorize,
  });

  /// 精炼页面状态控制器
  final TempleRefineV2Controller controller;

  /// 点击错误区刷新精炼状态按钮回调
  final VoidCallback onRefresh;

  /// 点击授权过期区重新授权按钮回调，可为空
  final VoidCallback? onReauthorize;

  /// 构建圣殿精炼状态提示区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final panel = controller.panel;

    if (controller.sessionInvalidated) {
      return _RefineStatusBanner(
        backgroundColor: palette.dangerBackground,
        foregroundColor: palette.dangerForeground,
        leading: Icon(
          Icons.lock_outline_rounded,
          size: 18,
          color: palette.dangerForeground,
        ),
        message: '授权状态已变更，请关闭精炼页面后重新打开。',
      );
    }
    if (controller.authExpired) {
      return _RefineStatusBanner(
        backgroundColor: palette.dangerBackground,
        foregroundColor: palette.dangerForeground,
        leading: Icon(
          Icons.shield_outlined,
          size: 18,
          color: palette.dangerForeground,
        ),
        message: '当前授权已过期，请重新授权后再继续精炼。',
        actionLabel: '重新授权',
        onAction: onReauthorize,
      );
    }
    // 结算进度由底部按钮显示
    if (controller.isSubmitting || !controller.needsPanelRefresh) {
      return const SizedBox.shrink();
    }

    final isRefreshing = controller.isRefreshing || controller.isLoadingPanel;
    if (isRefreshing) {
      return _RefineStatusBanner(
        backgroundColor: palette.subtleSurface,
        foregroundColor: colorScheme.onSurfaceVariant,
        borderColor: palette.border,
        leading: Padding(
          padding: const EdgeInsets.only(top: 1),
          child: SizedBox.square(
            dimension: 15,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        message: '正在刷新精炼状态，请稍候…',
      );
    }

    return _RefineStatusBanner(
      backgroundColor: palette.dangerBackground,
      foregroundColor: palette.dangerForeground,
      leading: Icon(
        Icons.error_outline_rounded,
        size: 17,
        color: palette.dangerForeground,
      ),
      message: _resolveRefreshErrorMessage(panel),
      actionLabel: '刷新精炼状态',
      onAction: onRefresh,
    );
  }

  /// 生成已有面板需要刷新时的错误说明文案
  ///
  /// [panel] 当前精炼面板快照，可为空
  String _resolveRefreshErrorMessage(TempleRefinePanel? panel) {
    final error = controller.panelError?.trim();
    if (error != null && error.isNotEmpty) {
      return error;
    }
    if (panel != null && panel.quote.isEmpty) {
      return '精炼数据不完整，请刷新精炼状态后再试。';
    }
    return '当前精炼状态已失效，请刷新精炼状态后再试。';
  }
}

/// 显示精炼状态及可用的刷新或重新授权操作
class _RefineStatusBanner extends StatelessWidget {
  /// 创建通用精炼状态横幅
  ///
  /// [backgroundColor] 横幅底色
  /// [foregroundColor] 文字与默认边框强调色
  /// [leading] 左侧状态图标或加载指示器
  /// [message] 状态说明文案
  /// [borderColor] 自定义边框色，为空时使用 [foregroundColor] 的低透明度描边
  /// [actionLabel] 底部操作按钮文案，为空时不展示按钮
  /// [onAction] 点击操作按钮回调，为空时按钮禁用
  const _RefineStatusBanner({
    required this.backgroundColor,
    required this.foregroundColor,
    required this.leading,
    required this.message,
    this.borderColor,
    this.actionLabel,
    this.onAction,
  });

  /// 横幅底色
  final Color backgroundColor;

  /// 文字与默认边框强调色
  final Color foregroundColor;

  /// 左侧状态图标或加载指示器
  final Widget leading;

  /// 状态说明文案
  final String message;

  /// 自定义边框色，可为空
  final Color? borderColor;

  /// 底部操作按钮文案，为空时不展示按钮
  final String? actionLabel;

  /// 点击操作按钮回调，为空时按钮禁用
  final VoidCallback? onAction;

  /// 构建通用精炼状态横幅
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return TempleRefineCard(
      backgroundColor: backgroundColor,
      borderColor: borderColor ?? foregroundColor.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: foregroundColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
