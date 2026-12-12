import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/widgets/pagination_footer.dart';
import 'package:magrail_app/features/bot/controller/bot_records_controller.dart';

import 'bot_primitives.dart';
import 'bot_ui_tokens.dart';

/// 操作日志顶部紧凑筛选按钮
class BotLogFilterPill extends StatelessWidget {
  /// 创建筛选胶囊按钮
  ///
  /// [key] Flutter 组件标识
  /// [label] 当前显示文案
  /// [icon] 左侧图标
  /// [active] 是否已激活筛选
  /// [onTap] 点击回调，空值表示禁用
  const BotLogFilterPill({
    super.key,
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  /// 当前显示文案
  final String label;

  /// 左侧图标
  final IconData icon;

  /// 是否已激活筛选
  final bool active;

  /// 点击回调
  final VoidCallback? onTap;

  /// 构建筛选胶囊按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    return Opacity(
      opacity: onTap == null ? 0.52 : 1,
      child: Material(
        color: active
            ? colorScheme.primary.withValues(
                alpha: palette.isDark ? 0.16 : 0.10,
              )
            : palette.subtleSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: active
                ? colorScheme.primary.withValues(alpha: 0.45)
                : palette.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: active
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active
                          ? colorScheme.primary
                          : colorScheme.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  LucideIcons.chevronDown,
                  size: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 日志列表尾部的追加进度、失败重试与加载完成提示
class BotLogsPaginationFooter extends StatelessWidget {
  /// 创建日志分页状态提示
  ///
  /// [key] Flutter 组件标识
  /// [controller] 当前会话的日志控制器
  const BotLogsPaginationFooter({super.key, required this.controller});

  /// 当前会话的日志控制器
  final BotRecordsController controller;

  /// 构建当前批次之后的加载状态及失败操作
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final error = controller.error;
    if (error == null) {
      return PaginationFooter(
        isLoadingMore: controller.isLoadingMore,
        hasLoadMoreError: false,
        canLoadMore: controller.canLoadMore,
        completedLabel: '没有更多日志了',
        onRetry: () => unawaited(controller.retry()),
      );
    }

    final palette = BotPalette(Theme.of(context).colorScheme);
    return Row(
      children: [
        Expanded(
          child: Text(
            error,
            style: TextStyle(color: palette.dangerForeground, fontSize: 12),
          ),
        ),
        BotActionButton(
          label: '重试',
          variant: BotButtonVariant.ghost,
          compact: true,
          onPressed: () => unawaited(controller.retry()),
        ),
      ],
    );
  }
}
