import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/auth/tinygrail_auth_repository.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/storage/app_preferences.dart';
import 'package:magrail_app/core/storage/secure_storage.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/widgets/app_confirm_dialog.dart';
import 'package:magrail_app/core/widgets/secondary_page_sliver_app_bar.dart';
import 'package:magrail_app/features/bot/controller/bot_config_controller.dart';
import 'package:magrail_app/features/bot/controller/bot_records_controller.dart';
import 'package:magrail_app/features/bot/controller/bot_session_controller.dart';
import 'package:magrail_app/features/bot/model/bot_session.dart';
import 'package:magrail_app/features/bot/model/bot_task_config.dart';
import 'package:magrail_app/features/bot/repository/bot_repository.dart';
import 'package:magrail_app/features/bot/widgets/bot_general_settings_sheet.dart';
import 'package:magrail_app/features/bot/widgets/bot_logs_sheet.dart';
import 'package:magrail_app/features/bot/widgets/bot_lookup_service.dart';
import 'package:magrail_app/features/bot/widgets/bot_task_catalog_sheet.dart';
import 'package:magrail_app/features/bot/widgets/bot_task_editor_sheet.dart';
import 'package:magrail_app/features/bot/widgets/bot_ui_tokens.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';
import 'package:magrail_app/features/ico/repository/ico_character_repository.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

import 'bot_config_page_helpers.dart';
import 'bot_config_page_sections.dart';

part 'bot_config_page_session_actions.dart';
part 'bot_config_page_task_actions.dart';

/// 为当前小圣杯登录读取或请求 MagrailBot 授权确认
///
/// [context] 当前组件树上下文
/// [authRepository] 用于核对当前登录是否仍有效的小圣杯授权仓库
/// [preferences] 授权确认记录
/// [authorization] 当前小圣杯账户 ID 和登录状态编号
Future<bool> confirmBotAuthorization(
  BuildContext context, {
  required TinygrailAuthRepository authRepository,
  required AppPreferences preferences,
  required ({int generation, int userId}) authorization,
}) async {
  final (generation: generation, userId: userId) = authorization;
  try {
    final currentInstance = await authRepository.readSessionInstanceId(generation);
    final acknowledged = currentInstance != null &&
        await preferences.hasBotAuthorizationAcknowledgement(
          userId,
          currentInstance,
        );
    if (!context.mounted ||
        !authRepository.isSessionGenerationCurrent(generation)) {
      return false;
    }
    if (acknowledged) return true;

    final confirmed = await showAppConfirmDialog(
      context,
      title: '授权 MagrailBot',
      message:
          '允许 MagrailBot 使用当前小圣杯账户，按你保存的配置执行托管任务。关闭页面不影响已开启的托管。',
      icon: LucideIcons.shieldAlert,
      cancelText: '取消',
      confirmText: '授权',
    );
    if (!confirmed || !context.mounted) return false;

    final confirmedInstance = await authRepository.readSessionInstanceId(
      generation,
      createIfMissing: true,
    );
    if (confirmedInstance == null || !context.mounted) return false;
    await preferences.acknowledgeBotAuthorization(userId, confirmedInstance);
  } catch (_) {
    if (context.mounted) {
      AppToast.error(context, text: '暂时无法确认 MagrailBot 授权，请重试');
    }
    return false;
  }
  return context.mounted && authRepository.isSessionGenerationCurrent(generation);
}

/// MagrailBot 原生配置主页面
class BotConfigPage extends StatefulWidget {
  /// 创建 MagrailBot 原生配置主页面
  ///
  /// [key] Flutter 组件标识
  /// [authRepository] 小圣杯会话与凭据仓库
  /// [secureStorage] Bot 会话安全存储
  /// [preferences] 当前小圣杯登录的 Bot 授权确认记录
  /// [repository] MagrailBot 请求仓库
  /// [characterRepository] 角色搜索与基础资料仓库
  /// [userRepository] 用户圣殿与持股仓库
  /// [icoRepository] 进行中 ICO 目录仓库
  /// [entryAuthorization] 从用户页打开 Bot 时核对的小圣杯账户 ID 和登录状态编号
  const BotConfigPage({
    super.key,
    required this.authRepository,
    required this.secureStorage,
    required this.preferences,
    required this.repository,
    required this.characterRepository,
    required this.userRepository,
    required this.icoRepository,
    this.entryAuthorization,
  });

  /// 小圣杯会话与凭据仓库
  final TinygrailAuthRepository authRepository;

  /// Bot 会话安全存储
  final SecureStorage secureStorage;

  /// 当前小圣杯登录的 Bot 授权确认记录
  final AppPreferences preferences;

  /// MagrailBot 请求仓库
  final BotRepository repository;

  /// 角色搜索与基础资料仓库
  final CharacterDetailRepository characterRepository;

  /// 用户圣殿与持股仓库
  final UserRepository userRepository;

  /// 进行中 ICO 目录仓库
  final IcoCharacterRepository icoRepository;

  /// 仅用户入口打开页面时附带的授权确认
  final ({int generation, int userId})? entryAuthorization;

  /// 创建配置页状态
  @override
  State<BotConfigPage> createState() => _BotConfigPageState();
}

/// MagrailBot 原生配置主页面状态
class _BotConfigPageState extends State<BotConfigPage>
    with WidgetsBindingObserver {
  late final BotSessionController _sessions;
  late final BotConfigController _config;
  late final BotLookupService _lookup;

  // 跟踪当前绑定会话与已预加载草稿签名，会话切换时立即清空防止跨账户串用
  BotSession? _boundSession;
  String? _preloadedDraftSignature;

  // 跟踪返回确认弹窗与已批准退出态，避免重复弹窗或二次触发拦截
  var _confirmingDiscard = false;
  var _allowPop = false;
  var _confirmingAuthorization = false;
  var _revokingAuthorization = false;

  // 编辑过程中由各抽屉读取自己的可见资料，关闭后再预加载主页卡片
  var _editingTask = false;

  // 跟踪是否推入了非 Bot 页面（如角色详情），避免返回前台时误计 Bot 活跃
  var _nonBotRouteDepth = 0;

  /// 初始化会话、配置和小圣杯查询服务，并注册生命周期观察者
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessions = BotSessionController(
      authRepository: widget.authRepository,
      userRepository: widget.userRepository,
      repository: widget.repository,
      secureStorage: widget.secureStorage,
      preferences: widget.preferences,
    );
    _config = BotConfigController(
      _sessions,
      widget.repository,
      widget.userRepository,
    );
    _lookup = BotLookupService(
      userRepository: widget.userRepository,
      characterRepository: widget.characterRepository,
      icoRepository: widget.icoRepository,
    );
    _sessions.addListener(_handleStateChanged);
    _config.addListener(_handleStateChanged);
    _lookup.addListener(_handleLookupChanged);
    unawaited(_enterBotConfig());
  }

  /// 释放所有控制器与生命周期监听
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessions.removeListener(_handleStateChanged);
    _config.removeListener(_handleStateChanged);
    _lookup.removeListener(_handleLookupChanged);
    _lookup.dispose();
    _config.dispose();
    _sessions.dispose();
    super.dispose();
  }

  /// 应用真正从后台切回可见的 Bot 页面或日志抽屉时记录一次主动活跃
  ///
  /// [state] 应用生命周期状态
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _nonBotRouteDepth > 0) {
      return;
    }
    if (_sessions.state == BotSessionState.valid && !_sessions.isBusy) {
      unawaited(_sessions.recordActivity());
    }
  }

  /// 同步会话绑定到查询服务，会话变化或草稿清空时重置预加载键，并按需预加载卡片预览资料
  void _handleStateChanged() {
    if (!mounted) {
      return;
    }
    final currentSession = _sessions.session;
    if (!identical(_boundSession, currentSession)) {
      _boundSession = currentSession;
      _preloadedDraftSignature = null;
    }
    _lookup.bindSession(
      currentSession,
      isSessionCurrent: (session) =>
          _sessions.state == BotSessionState.valid &&
          _sessions.isCurrent(session),
    );
    if (_config.draft == null) {
      _preloadedDraftSignature = null;
    }
    _scheduleCardPreload();
    setState(() {});
  }

  /// 响应缓存资料回显完成
  void _handleLookupChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  /// 仅预加载各任务卡片实际展示的前 2 项圣殿、目标与 ICO 资料
  void _scheduleCardPreload() {
    if (_editingTask) {
      return;
    }
    final draft = _config.draft;
    final session = _sessions.session;
    if (draft == null ||
        session == null ||
        _sessions.state != BotSessionState.valid ||
        _config.banned) {
      return;
    }
    final plan = buildBotCardPreloadPlan(
      draft,
      userId: session.userId,
      charityOnly: _config.role == 'charity',
    );
    if (plan.signature == _preloadedDraftSignature) {
      return;
    }
    _preloadedDraftSignature = plan.signature;

    if (plan.templeIds.isNotEmpty) {
      unawaited(_lookup.fetchTemplesByIds(plan.templeIds));
    }
    if (plan.targetIds.isNotEmpty) {
      unawaited(
        _lookup.fetchCharacterStates(plan.targetIds, includeHoldings: true),
      );
    }
    if (plan.fisheyeIds.isNotEmpty) {
      unawaited(
        _lookup.fetchCharacterStates(plan.fisheyeIds, forFisheye: true),
      );
    }
    if (plan.icoTargets.isNotEmpty) {
      unawaited(_lookup.fetchIcoTargetStates(plan.icoTargets));
    }
  }

  /// 更新取消授权期间的页面交互状态
  ///
  /// [revoking] 是否正在等待撤销结果
  void _setRevokingAuthorization(bool revoking) {
    if (mounted) {
      setState(() => _revokingAuthorization = revoking);
    }
  }

  /// 处理返回，由用户选择保存草稿或放弃后退出
  Future<void> _handleBackPressed() async {
    if (_allowPop || _confirmingDiscard || _revokingAuthorization) {
      return;
    }
    if (!_config.dirty) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => _confirmingDiscard = true);
    try {
      final canSave = _config.editable;
      final captured = _sessions.session;
      var saveBeforeLeaving = false;
      final leave = await showAppConfirmDialog(
        context,
        title: '有尚未保存的更改',
        message: canSave
            ? '退出前要保存托管配置吗？'
            : '当前暂时无法保存托管配置，放弃保存后修改将丢失。',
        icon: LucideIcons.triangleAlert,
        showCancelButton: false,
        confirmText: canSave ? '保存并退出' : '放弃保存',
        middleButtonText: canSave ? '放弃保存' : null,
        confirmColor: canSave
            ? null
            : BotPalette(Theme.of(context).colorScheme).dangerForeground,
        onConfirm: canSave
            ? () async {
                saveBeforeLeaving = true;
                return true;
              }
            : null,
      );
      if (!leave || !mounted || ModalRoute.isCurrentOf(context) != true) {
        return;
      }
      if (saveBeforeLeaving &&
          (captured == null ||
              !_sessions.isCurrent(captured) ||
              !await _handleSave())) {
        return;
      }
      if (!mounted || ModalRoute.isCurrentOf(context) != true) {
        return;
      }
      _allowPop = true;
      if (context.canPop()) {
        context.pop();
      } else {
        context.goNamed('mainNavigation');
      }
    } finally {
      if (mounted) {
        setState(() => _confirmingDiscard = false);
      }
    }
  }

  /// 校验并直接提交当前配置草稿，结果通过页面提示反馈
  Future<bool> _handleSave() async {
    final captured = _sessions.session;
    final draft = _config.draft;
    if (captured == null || draft == null || !_config.editable) {
      return false;
    }
    final error = findBotConfigDraftError(
      draft,
      baseline: _config.savedConfig,
      charityOnly: _config.role == 'charity',
    );
    if (error != null) {
      AppToast.error(
        context,
        text: '${botTaskDisplayName(error.task)}：${error.message}',
      );
      return false;
    }
    final ok = await _config.save();
    if (!mounted || !_sessions.isCurrent(captured)) {
      return false;
    }
    if (ok) {
      AppToast.info(context, text: '保存成功');
    } else {
      AppToast.error(context, text: _config.message ?? '保存失败，请重试');
    }
    return ok;
  }

  /// 打开操作日志底部抽屉，同时绑定会话与角色并在变更时撤下旧结果
  ///
  /// [initialTask] 预选任务标识，空值表示全部记录
  Future<void> _openLogs({String? initialTask}) async {
    final session = _sessions.session;
    final role = _config.role;
    if (_revokingAuthorization ||
        _confirmingDiscard ||
        session == null ||
        role == null ||
        _sessions.state != BotSessionState.valid) {
      return;
    }
    if (!_sessions.isBusy) {
      unawaited(_sessions.recordActivity());
    }
    final changes = Listenable.merge([_sessions, _config]);
    final recordsController = BotRecordsController(
      repository: widget.repository,
      session: session,
      isSessionCurrent: () =>
          _sessions.isCurrent(session) && _config.role == role,
      role: role,
      initialTask: initialTask,
      onSessionChanged: () => unawaited(_recheckSessionAndRole(session)),
      sessionChanges: changes,
      characterRepository: widget.characterRepository,
    );
    try {
      await showBotLogsSheet(
        context,
        controller: recordsController,
        lookup: _lookup,
        onOpenCharacter: _openCharacterDetail,
      );
    } finally {
      recordsController.dispose();
    }
  }

  /// 从 Bot 卡片或日志跳转原生角色详情，期间暂停前台活跃记录
  ///
  /// [characterId] 角色 ID 文本
  /// [name] 角色名称
  /// [avatarUrl] 头像地址
  Future<void> _openCharacterDetail(
    String characterId,
    String name,
    String avatarUrl,
  ) async {
    if (_revokingAuthorization || _confirmingDiscard) {
      return;
    }
    _nonBotRouteDepth += 1;
    try {
      await context.pushNamed(
        'characterDetail',
        queryParameters: {
          'characterId': characterId,
          if (name.isNotEmpty) 'name': name,
          if (avatarUrl.isNotEmpty) 'avatarUrl': avatarUrl,
        },
      );
    } finally {
      _nonBotRouteDepth = (_nonBotRouteDepth - 1).clamp(0, 999);
    }
  }

  /// 构建 MagrailBot 主页面
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final canOpenLogs =
        _sessions.state == BotSessionState.valid &&
        _sessions.session != null &&
        _config.role != null;
    final canRevoke = _sessions.session != null;
    final showSaveBar =
        _sessions.state == BotSessionState.valid &&
        !_config.banned &&
        _config.draft != null;

    return PopScope(
      canPop: !_revokingAuthorization &&
          (_allowPop || (!_confirmingDiscard && !_config.dirty)),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_allowPop && _config.dirty) {
          unawaited(_handleBackPressed());
        }
      },
      child: Scaffold(
        extendBody: showSaveBar,
        bottomNavigationBar: showSaveBar
            ? BotConfigBottomSaveBar(
                config: _config,
                onRestore: _config.restoreDraft,
                onSave: () => unawaited(_handleSave()),
              )
            : null,
        body: CustomScrollView(
          slivers: [
            SecondaryPageSliverAppBar(
              title: 'MagrailBot',
              onBackPressed: () => unawaited(_handleBackPressed()),
              actions: [
                if (canOpenLogs)
                  IconButton(
                    onPressed: () => unawaited(_openLogs()),
                    icon: Icon(
                      LucideIcons.scrollText,
                      size: 20,
                      color: colorScheme.onSurface,
                    ),
                  ),
                if (canRevoke)
                  IconButton(
                    onPressed: _sessions.isBusy || _confirmingDiscard
                        ? null
                        : () => unawaited(_handleRevoke()),
                    icon: const Icon(LucideIcons.unlink, size: 20),
                  ),
                if (!canOpenLogs && !canRevoke)
                  const SizedBox(width: kToolbarHeight),
              ],
            ),
            SliverPadding(
              padding: AppSafeAreaInsets.fromLTRB(
                context,
                left: 16,
                top: 12,
                right: 16,
                bottom: showSaveBar ? 20 : 28,
              ),
              sliver: SliverToBoxAdapter(
                child: BotConfigPageBody(
                  sessions: _sessions,
                  config: _config,
                  lookup: _lookup,
                  isTaskActive: isBotTaskActive,
                  isTaskSaved: (draft, task, charityOnly) =>
                      isBotTaskSaved(
                        draft: draft,
                        baseline: _config.savedConfig,
                        savedAt: _config.savedAt,
                        task: task,
                        charityOnly: charityOnly,
                      ),
                  onRetryEnter: () => unawaited(_enterBotConfig()),
                  onAuthorize: () => unawaited(_handleAuthorize()),
                  onRefreshSession: () =>
                      unawaited(_handleRefreshSession()),
                  onOpenLogs: ({initialTask}) =>
                      unawaited(_openLogs(initialTask: initialTask)),
                  onOpenGeneralSettings: () =>
                      unawaited(_openGeneralSettings()),
                  onOpenAddTask: () => unawaited(_openAddTaskFlow()),
                  onConfigureTask: (task, settings) => unawaited(
                    _openTaskEditor(
                      task: task,
                      initialSettings: settings,
                    ),
                  ),
                  onRemoveTask: (task) {
                    final draft = _config.draft;
                    if (draft != null && _config.editable) {
                      _config.change(draft.withTask(task, null));
                    }
                  },
                  onReorderTasks: (reordered) {
                    final draft = _config.draft;
                    if (draft != null && _config.editable) {
                      _config.change(draft.withTaskOrder(reordered));
                    }
                  },
                  onRefreshConfig: ({replaceDraft = false}) => unawaited(
                    _config.refresh(replaceDraft: replaceDraft),
                  ),
                  onOpenCharacter: _openCharacterDetail,
                ),
              ),
            ),
            // Scaffold 将浮窗实际高度计入正文的底部安全区
            if (showSaveBar)
              const SliverSafeArea(
                top: false,
                left: false,
                right: false,
                sliver: SliverToBoxAdapter(child: SizedBox.shrink()),
              ),
          ],
        ),
      ),
    );
  }
}
