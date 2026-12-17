import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/features/bot/controller/bot_config_controller.dart';
import 'package:magrail_app/features/bot/controller/bot_session_controller.dart';
import 'package:magrail_app/features/bot/model/bot_session.dart';
import 'package:magrail_app/features/bot/model/bot_task_config.dart';
import 'package:magrail_app/features/bot/widgets/bot_lookup_service.dart';
import 'package:magrail_app/features/bot/widgets/bot_session_views.dart';
import 'package:magrail_app/features/bot/widgets/bot_sheet_scaffold.dart';
import 'package:magrail_app/features/bot/widgets/bot_ui_tokens.dart';
import 'package:magrail_app/shared/widgets/app_bottom_blur_surface.dart';

import 'bot_managed_tasks_section.dart';

/// MagrailBot 配置主页主体展示区，按会话与权限状态切换引导或任务列表
class BotConfigPageBody extends StatelessWidget {
  /// 创建配置主页主体展示区
  ///
  /// [key] Flutter 组件标识
  /// [sessions] Bot 会话控制器
  /// [config] Bot 配置控制器
  /// [lookup] 小圣杯查询服务
  /// [isTaskActive] 判断任务在当前草稿中是否应展示的回调
  /// [isTaskSaved] 判断单张任务卡片是否与已保存基线一致的回调
  /// [onRetryEnter] 重试进入与核验小圣杯账户的回调
  /// [onAuthorize] 发起授权或重新授权的回调
  /// [onRefreshSession] 主动重新核验会话的回调
  /// [onOpenLogs] 打开操作日志抽屉的回调
  /// [onOpenGeneralSettings] 打开统一时间与总开关抽屉的回调
  /// [onOpenAddTask] 打开新增任务目录的回调
  /// [onConfigureTask] 打开单个任务编辑抽屉的回调
  /// [onRemoveTask] 从草稿中移除单个任务的回调
  /// [onReorderTasks] 拖动调整任务顺序的回调
  /// [onRefreshConfig] 刷新托管配置的回调
  /// [onOpenCharacter] 点击角色胶囊跳转原生角色详情的回调
  const BotConfigPageBody({
    super.key,
    required this.sessions,
    required this.config,
    required this.lookup,
    required this.isTaskActive,
    required this.isTaskSaved,
    required this.onRetryEnter,
    required this.onAuthorize,
    required this.onRefreshSession,
    required this.onOpenLogs,
    required this.onOpenGeneralSettings,
    required this.onOpenAddTask,
    required this.onConfigureTask,
    required this.onRemoveTask,
    required this.onReorderTasks,
    required this.onRefreshConfig,
    required this.onOpenCharacter,
  });

  /// Bot 会话控制器
  final BotSessionController sessions;

  /// Bot 配置控制器
  final BotConfigController config;

  /// 小圣杯查询服务
  final BotLookupService lookup;

  /// 判断任务在当前草稿中是否应展示的回调
  final bool Function(BotTaskConfig draft, BotTask task, bool charityOnly)
  isTaskActive;

  /// 判断单张任务卡片是否与已保存基线一致的回调
  final bool Function(BotTaskConfig draft, BotTask task, bool charityOnly)
  isTaskSaved;

  /// 重试进入与核验小圣杯账户的回调
  final VoidCallback onRetryEnter;

  /// 发起授权或重新授权的回调
  final VoidCallback onAuthorize;

  /// 主动重新核验会话的回调
  final VoidCallback onRefreshSession;

  /// 打开操作日志抽屉的回调
  final void Function({String? initialTask}) onOpenLogs;

  /// 打开统一时间与总开关抽屉的回调
  final VoidCallback onOpenGeneralSettings;

  /// 打开新增任务目录的回调
  final VoidCallback onOpenAddTask;

  /// 打开单个任务编辑抽屉的回调
  final void Function(BotTask task, Map<String, Object?> settings)
  onConfigureTask;

  /// 从草稿中移除单个任务的回调
  final ValueChanged<BotTask> onRemoveTask;

  /// 拖动调整任务顺序的回调
  final ValueChanged<List<BotTask>> onReorderTasks;

  /// 刷新托管配置的回调
  final void Function({bool replaceDraft}) onRefreshConfig;

  /// 点击角色胶囊跳转原生角色详情的回调
  final void Function(String characterId, String name, String avatarUrl)
  onOpenCharacter;

  /// 构建配置主页主体区域
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    if (sessions.isBusy && sessions.session == null && config.draft == null) {
      return const BotManagedTasksSkeleton();
    }

    if (!sessions.hasTinygrailAccount) {
      return BotSessionGateCard(
        icon: LucideIcons.userX,
        title: '无法读取当前小圣杯账户',
        message: sessions.errorMessage ?? '请先授权小圣杯账号后再进入 MagrailBot。',
        primaryLabel: '重试',
        primaryLoading: sessions.isBusy,
        onPrimaryPressed: onRetryEnter,
      );
    }

    final anonymous = sessions.state == BotSessionState.anonymous;
    if (anonymous && config.draft == null) {
      return BotSessionGateCard(
        icon: LucideIcons.bot,
        title: '授权 MagrailBot',
        message:
            sessions.errorMessage ??
            '授权后可在本机管理每日签到、每周分红、道具托管、ICO 注资与自动建塔配置，并查看执行日志。',
        primaryLabel: '立即授权',
        primaryLoading: sessions.isBusy,
        onPrimaryPressed: onAuthorize,
      );
    }

    final authorizationExpired =
        anonymous || sessions.state == BotSessionState.expired;
    BotNoticeBanner? authorizationNotice;
    if (authorizationExpired || sessions.state == BotSessionState.unknown) {
      final icon = authorizationExpired
          ? LucideIcons.keyRound
          : LucideIcons.wifiOff;
      final actionLabel = authorizationExpired ? '重新授权' : '检查授权';
      final onAction = authorizationExpired ? onAuthorize : onRefreshSession;
      final message = authorizationExpired
          ? '授权已失效，重新授权后可继续使用。'
          : '暂时无法确认授权状态，恢复后可继续编辑。';
      if (config.draft == null) {
        return BotSessionGateCard(
          icon: icon,
          title: authorizationExpired ? '授权已失效' : '暂时无法确认授权状态',
          message: authorizationExpired ? '重新授权后可继续使用。' : '授权恢复后可继续编辑配置。',
          primaryLabel: actionLabel,
          primaryLoading: sessions.isBusy,
          onPrimaryPressed: onAction,
          secondaryLabel: authorizationExpired ? null : '重新授权',
          onSecondaryPressed: authorizationExpired ? null : onAuthorize,
        );
      }
      authorizationNotice = BotNoticeBanner(
        text: message,
        tone: authorizationExpired ? BotChipTone.danger : BotChipTone.warning,
        icon: icon,
        action: BotActionButton(
          label: actionLabel,
          variant: BotButtonVariant.secondary,
          compact: true,
          loading: sessions.isBusy,
          onPressed: sessions.isBusy ? null : onAction,
        ),
      );
    }

    final charityOnly = config.role == 'charity';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (authorizationNotice != null) ...[
          authorizationNotice,
          const SizedBox(height: 12),
        ],
        if (config.banned) ...[
          const BotNoticeBanner(
            text: '当前账号已封禁，全部任务已停用',
            tone: BotChipTone.danger,
            icon: LucideIcons.ban,
          ),
          const SizedBox(height: 14),
          BotSessionGateCard(
            icon: LucideIcons.scrollText,
            title: '历史操作日志仍可查看',
            message: '账号封禁期间无法添加或修改托管任务，可继续查看本人历史执行记录。',
            primaryLabel: '查看操作日志',
            onPrimaryPressed: () => onOpenLogs(),
          ),
        ] else ...[
          if (charityOnly) ...[
            const BotNoticeBanner(
              text: '当前账号为公益账号，部分任务已停用',
              tone: BotChipTone.warning,
              icon: LucideIcons.heartHandshake,
            ),
            const SizedBox(height: 12),
          ],
          if (config.requiresNewDraft) ...[
            BotNoticeBanner(
              text: '账户权限范围已变化，当前草稿已保留，重新读取后方可继续保存',
              tone: BotChipTone.warning,
              icon: LucideIcons.shieldAlert,
              action: BotActionButton(
                label: '重新读取',
                variant: BotButtonVariant.secondary,
                compact: true,
                onPressed: config.loading
                    ? null
                    : () => onRefreshConfig(replaceDraft: true),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (config.message != null && config.draft != null) ...[
            BotNoticeBanner(
              text: config.message!,
              tone: BotChipTone.danger,
              icon: LucideIcons.circleAlert,
              action: BotActionButton(
                label: '刷新核对',
                variant: BotButtonVariant.ghost,
                compact: true,
                onPressed: config.loading ? null : () => onRefreshConfig(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          BotManagedTasksSection(
            config: config,
            charityOnly: charityOnly,
            lookup: lookup,
            isTaskActive: isTaskActive,
            isTaskSaved: isTaskSaved,
            onOpenGeneralSettings: onOpenGeneralSettings,
            onOpenAddTask: onOpenAddTask,
            onConfigureTask: onConfigureTask,
            onOpenTaskLogs: (task) => onOpenLogs(initialTask: task.name),
            onRemoveTask: onRemoveTask,
            onReorderTasks: onReorderTasks,
            onRetryLoad: () => onRefreshConfig(),
            onOpenCharacter: onOpenCharacter,
          ),
        ],
      ],
    );
  }
}

/// 显示保存状态与还原／保存操作的底部浮窗
class BotConfigBottomSaveBar extends StatelessWidget {
  /// 创建底部保存操作栏
  ///
  /// [key] Flutter 组件标识
  /// [config] Bot 配置控制器
  /// [onRestore] 点击还原更改的回调
  /// [onSave] 点击保存配置的回调
  const BotConfigBottomSaveBar({
    super.key,
    required this.config,
    required this.onRestore,
    required this.onSave,
  });

  /// Bot 配置控制器
  final BotConfigController config;

  /// 点击还原更改的回调
  final VoidCallback onRestore;

  /// 点击保存配置的回调
  final VoidCallback onSave;

  /// 构建底部保存浮窗及当前草稿状态
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final dirty = config.dirty;
    final savedAt = config.savedAt;
    final statusText = dirty
        ? '有尚未保存的更改'
        : (savedAt != null
              ? '已保存 · ${botFormatBeijingDateTime(savedAt)}'
              : '尚未保存');
    final canSave = config.editable && (dirty || savedAt == null);
    const restoreLabel = '还原更改';
    const saveLabel = '保存配置';
    const buttonGap = 8.0;
    final restoreButton = BotActionButton(
      label: restoreLabel,
      variant: BotButtonVariant.secondary,
      compact: true,
      onPressed: dirty && !config.saving && config.editable ? onRestore : null,
    );
    final saveButton = BotActionButton(
      label: saveLabel,
      variant: BotButtonVariant.primary,
      compact: true,
      loading: config.saving,
      onPressed: canSave ? onSave : null,
    );

    return AppBottomBlurSurface(
      child: Padding(
        padding: AppSafeAreaInsets.fromLTRB(
          context,
          left: 16,
          top: 10,
          right: 16,
          bottom: 10,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              statusText,
              style: TextStyle(
                color: dirty
                    ? palette.warningForeground
                    : colorScheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: buttonGap),
            LayoutBuilder(
              builder: (context, constraints) {
                final buttonWidth = (constraints.maxWidth - buttonGap) / 2;
                // 使用紧凑按钮的文字样式和内边距，并为保存进度预留宽度
                final labelStyle = Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                    );
                final painter = TextPainter(
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                  locale: Localizations.maybeLocaleOf(context),
                  maxLines: 1,
                );
                painter.text = TextSpan(text: restoreLabel, style: labelStyle);
                painter.layout();
                final restoreWidth = painter.width + 2 * 13;
                painter.text = TextSpan(text: saveLabel, style: labelStyle);
                painter.layout();
                final saveWidth = painter.width + 2 * 13 + 14 + 6;
                painter.dispose();

                if (buttonWidth < restoreWidth || buttonWidth < saveWidth) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      restoreButton,
                      const SizedBox(height: buttonGap),
                      saveButton,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: restoreButton),
                    const SizedBox(width: buttonGap),
                    Expanded(child: saveButton),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
