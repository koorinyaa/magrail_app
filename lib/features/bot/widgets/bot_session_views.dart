import 'package:flutter/material.dart';

import 'bot_sheet_scaffold.dart';
import 'bot_ui_tokens.dart';

/// 权限限制横幅，展示封禁或公益账号提示
class BotNoticeBanner extends StatelessWidget {
  /// 创建权限限制或状态横幅
  ///
  /// [key] Flutter 组件标识
  /// [text] 横幅文案
  /// [tone] 提示色调
  /// [icon] 左侧图标
  /// [action] 可选右侧操作按钮
  const BotNoticeBanner({
    super.key,
    required this.text,
    required this.tone,
    required this.icon,
    this.action,
  });

  /// 横幅文案
  final String text;

  /// 提示色调
  final BotChipTone tone;

  /// 左侧图标
  final IconData icon;

  /// 可选右侧操作按钮
  final Widget? action;

  /// 构建权限限制横幅
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final palette = BotPalette(Theme.of(context).colorScheme);
    final (bg, fg) = switch (tone) {
      BotChipTone.danger => (palette.dangerBackground, palette.dangerForeground),
      BotChipTone.warning => (
        palette.warningBackground,
        palette.warningForeground,
      ),
      BotChipTone.success => (
        palette.successBackground,
        palette.successForeground,
      ),
      _ => (palette.subtleSurface, Theme.of(context).colorScheme.onSurface),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withValues(alpha: 0.18)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 17, color: fg),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: fg,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),
            if (action != null) ...[
              const SizedBox(width: 8),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// 未授权、核验失败、已失效或封禁状态的整页引导卡片
class BotSessionGateCard extends StatelessWidget {
  /// 创建会话引导卡片
  ///
  /// [key] Flutter 组件标识
  /// [icon] 中心图标
  /// [title] 标题
  /// [message] 说明文本
  /// [primaryLabel] 主按钮文案
  /// [primaryLoading] 主按钮是否加载中
  /// [onPrimaryPressed] 主按钮点击回调
  /// [secondaryLabel] 可选次按钮文案
  /// [onSecondaryPressed] 可选次按钮点击回调
  const BotSessionGateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.primaryLabel,
    this.primaryLoading = false,
    this.onPrimaryPressed,
    this.secondaryLabel,
    this.onSecondaryPressed,
  });

  /// 中心图标
  final IconData icon;

  /// 标题
  final String title;

  /// 说明文本
  final String message;

  /// 主按钮文案
  final String? primaryLabel;

  /// 主按钮是否加载中
  final bool primaryLoading;

  /// 主按钮点击回调
  final VoidCallback? onPrimaryPressed;

  /// 可选次按钮文案
  final String? secondaryLabel;

  /// 可选次按钮点击回调
  final VoidCallback? onSecondaryPressed;

  /// 构建会话引导卡片
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    return BotSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      borderRadius: 16,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(
                alpha: palette.isDark ? 0.16 : 0.12,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(icon, size: 24, color: colorScheme.primary),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          if (primaryLabel != null || secondaryLabel != null) ...[
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (primaryLabel != null)
                  BotActionButton(
                    label: primaryLabel!,
                    variant: BotButtonVariant.primary,
                    loading: primaryLoading,
                    onPressed: primaryLoading ? null : onPrimaryPressed,
                  ),
                if (secondaryLabel != null)
                  BotActionButton(
                    label: secondaryLabel!,
                    variant: BotButtonVariant.secondary,
                    onPressed: primaryLoading ? null : onSecondaryPressed,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
