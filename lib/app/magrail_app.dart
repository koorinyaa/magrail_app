import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/update/app_update_dialog.dart';
import 'package:magrail_app/features/chara/detail/character_detail_navigation.dart';
import 'package:magrail_app/features/clipboard/controller/clipboard_detail_controller.dart';
import 'package:magrail_app/features/clipboard/model/clipboard_detail_target.dart';
import 'package:magrail_app/features/clipboard/widgets/clipboard_detail_dialog.dart';

import 'bootstrap.dart';
import 'router/app_router.dart';
import 'theme/app_material_theme.dart';

// 采用 Cupertino 支持集确保 Android 与 iOS 文本操作菜单都有对应翻译
final List<Locale> _flutterSupportedLocales = <Locale>[
  const Locale('en'),
  const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  for (final languageCode in kCupertinoSupportedLanguages)
    if (languageCode != 'en' && languageCode != 'zh') Locale(languageCode),
];

/// Magrail 根组件
class MagrailApp extends StatefulWidget {
  /// 创建根组件
  ///
  /// [key] Flutter 组件标识
  /// [dependencies] 应用依赖集合
  /// [themeMode] 启动时覆盖本地偏好的主题模式
  const MagrailApp({
    super.key,
    required this.dependencies,
    ThemeMode? themeMode,
  }) : _themeMode = themeMode;

  /// 应用依赖集合
  final AppDependencies dependencies;
  final ThemeMode? _themeMode;

  /// 创建根组件状态
  @override
  State<MagrailApp> createState() => _MagrailAppState();
}

/// Magrail 根组件状态
class _MagrailAppState extends State<MagrailApp> {
  late final GlobalKey<NavigatorState> _rootNavigatorKey;
  late final GoRouter _router;
  late final ClipboardDetailController _clipboardDetailController;
  late final AppLifecycleListener _appLifecycleListener;
  late ThemeMode _themeMode;
  var _startupUpdateChecked = false;
  var _patchReadyNotified = false;
  // 同一进程每个版本只自动展示 1 次，手动展示也纳入去重
  final Set<String> _shownReleaseTags = {};
  bool _presentingReleaseNotice = false;

  /// 初始化根组件状态
  @override
  void initState() {
    super.initState();
    _themeMode = widget._themeMode ?? widget.dependencies.preferences.themeMode;
    _rootNavigatorKey = GlobalKey<NavigatorState>();
    widget.dependencies.updateController.addListener(_handleUpdateStateChanged);
    visibleAppUpdateRelease.addListener(_handleReleaseDialogChanged);
    _clipboardDetailController = ClipboardDetailController(
      characterRepository: widget.dependencies.repositories.characterDetail,
      userRepository: widget.dependencies.repositories.user,
      preferences: widget.dependencies.preferences,
      onMatched: _confirmClipboardDetail,
    );
    _router = createAppRouter(
      dependencies: widget.dependencies,
      rootNavigatorKey: _rootNavigatorKey,
      observers: [_clipboardDetailController],
      onThemeModeChanged: _handleThemeModeChanged,
    );
    _appLifecycleListener = AppLifecycleListener(
      onResume: _handleAppResumed,
      onHide: _clipboardDetailController.pause,
      onPause: _clipboardDetailController.pause,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _clipboardDetailController.resume();
      unawaited(widget.dependencies.mirrorRepository.refresh());
      unawaited(_checkForStartupUpdate());
      unawaited(_refreshCurrentUserStateSilently(preloadAssets: true));
    });
  }

  /// 释放根组件状态
  @override
  void dispose() {
    visibleAppUpdateRelease.removeListener(_handleReleaseDialogChanged);
    _appLifecycleListener.dispose();
    _clipboardDetailController.dispose();
    _router.dispose();
    widget.dependencies.repositories.characterDetailHistory.dispose();
    widget.dependencies.updateController.removeListener(
      _handleUpdateStateChanged,
    );
    widget.dependencies.updateController.dispose();
    widget.dependencies.userAssetSnapshotCoordinator.dispose();
    super.dispose();
  }

  /// 构建根组件
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Magrail',
      debugShowCheckedModeBanner: false,
      theme: AppMaterialTheme.light(),
      darkTheme: AppMaterialTheme.dark(),
      themeMode: _themeMode,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: _flutterSupportedLocales,
      builder: (context, child) {
        final brightness = _resolveBrightness(context);

        return Actions(
          actions: <Type, Action<Intent>>{
            EditableTextTapOutsideIntent:
                CallbackAction<EditableTextTapOutsideIntent>(
                  onInvoke: _unfocusEditableText,
                ),
          },
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: _buildSystemOverlayStyle(brightness),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      routerConfig: _router,
    );
  }

  /// 启动检查完成后复用自动提醒入口，失败不阻断剪贴板处理
  Future<void> _checkForStartupUpdate() async {
    try {
      await widget.dependencies.updateController.checkForUpdate();
    } catch (_) {
      // 启动检查失败不影响应用正常使用
    } finally {
      _startupUpdateChecked = true;
      await _showPendingReleaseNotice();
      unawaited(_clipboardDetailController.presentPending());
    }
  }

  /// 记录实际展示的版本，弹窗关闭后核对尚未提醒的较晚版本
  void _handleReleaseDialogChanged() {
    final release = visibleAppUpdateRelease.value;
    if (release != null) {
      _shownReleaseTags.add(release.tagName);
    } else {
      scheduleMicrotask(_showPendingReleaseNotice);
    }
  }

  /// 在前台按版本去重并检查暂缓记录，保留较晚新版的提醒机会
  Future<void> _showPendingReleaseNotice() async {
    if (!mounted ||
        !_startupUpdateChecked ||
        _presentingReleaseNotice ||
        visibleAppUpdateRelease.value != null) {
      return;
    }
    final controller = widget.dependencies.updateController;
    final release = controller.latestRelease;
    final context = _rootNavigatorKey.currentContext;
    if (release == null ||
        !controller.hasUpdate ||
        _shownReleaseTags.contains(release.tagName) ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        context == null ||
        !context.mounted) {
      return;
    }
    _presentingReleaseNotice = true;
    try {
      final shouldPrompt = await controller.shouldShowAutomaticPrompt();
      if (!mounted ||
          !context.mounted ||
          !shouldPrompt ||
          !controller.hasUpdate ||
          controller.latestRelease?.tagName != release.tagName ||
          _shownReleaseTags.contains(release.tagName) ||
          visibleAppUpdateRelease.value != null ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      await showAppUpdateDialog(context, controller: controller);
    } catch (_) {
      // 自动提醒失败不阻断页面，仍可通过关于页手动检查
    } finally {
      _presentingReleaseNotice = false;
      if (mounted && controller.latestRelease?.tagName != release.tagName) {
        scheduleMicrotask(_showPendingReleaseNotice);
      }
    }
  }

  /// 每次运行只提示一次待生效的补丁状态，后台完成时延至重新进入前台
  void _handleUpdateStateChanged() {
    if (_startupUpdateChecked) scheduleMicrotask(_showPendingReleaseNotice);
    final controller = widget.dependencies.updateController;
    if (_patchReadyNotified ||
        controller.isChecking ||
        !controller.restartRequired) {
      return;
    }

    // 等 GitHub 安装包提示收起后，再打开重启提示
    scheduleMicrotask(_showPendingPatchNotice);
  }

  /// 在前台显示补丁重启提示，展示前重新检查补丁和页面状态
  void _showPendingPatchNotice() {
    if (!mounted) return;

    final controller = widget.dependencies.updateController;
    final context = _rootNavigatorKey.currentContext;
    if (_patchReadyNotified ||
        controller.isChecking ||
        !controller.restartRequired ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        context == null ||
        !context.mounted) {
      return;
    }

    _patchReadyNotified = true;
    if (controller.rollbackPending) {
      AppToast.info(context, text: '更新已撤回，请完全退出后重新打开');
      return;
    }

    unawaited(showAppPatchReadyDialog(context));
  }

  /// 静默恢复当前用户并上报活跃状态
  ///
  /// [preloadAssets] 是否同时预加载当前用户资产来源
  Future<void> _refreshCurrentUserStateSilently({
    required bool preloadAssets,
  }) async {
    final userRepository = widget.dependencies.repositories.user;
    try {
      if (!await userRepository.hasCurrentUserSession()) {
        await widget.dependencies.activityReporter.report();
        return;
      }

      var profile = userRepository.readCachedCurrentUserAssets();
      profile ??= (await userRepository.fetchUserAssets()).profile;
      if (profile == null || profile.name.trim().isEmpty) {
        return;
      }

      await widget.dependencies.activityReporter.report(
        userId: profile.userId,
        username: profile.name,
      );
      if (!preloadAssets) {
        return;
      }

      await widget.dependencies.userAssetSnapshotCoordinator.preloadCurrentUser(
        username: profile.name,
        nickname: profile.nickname,
      );
    } catch (_) {
      // 当前用户恢复或活跃统计失败不影响应用正常使用
    }
  }

  /// 处理应用重新进入前台
  void _handleAppResumed() {
    unawaited(widget.dependencies.updateController.refreshPatchState());
    _handleUpdateStateChanged();
    _clipboardDetailController.resume();
    unawaited(widget.dependencies.mirrorRepository.refresh());
    unawaited(_refreshCurrentUserStateSilently(preloadAssets: false));
  }

  /// 确认剪切板匹配结果并在前台打开详情
  ///
  /// [target] 已精确匹配的角色或用户
  /// [onShown] 确认面板展示后保存去重记录
  Future<bool> _confirmClipboardDetail(
    ClipboardDetailTarget target,
    VoidCallback onShown,
  ) async {
    final context = _rootNavigatorKey.currentContext;
    if (!mounted ||
        !_startupUpdateChecked ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        context == null ||
        !context.mounted) {
      return false;
    }

    final confirmed = await showClipboardDetailDialog(
      context,
      target: target,
      onShown: onShown,
    );
    if (!confirmed ||
        !mounted ||
        !context.mounted ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return true;
    }

    switch (target) {
      case ClipboardCharacterTarget(:final character):
        openCharacterDetail(
          context,
          characterId: character.characterId,
          name: character.name,
          avatarUrl: character.icon,
        );
      case ClipboardUserTarget(:final user):
        _router.pushNamed(
          'userDetail',
          queryParameters: {'username': user.name},
        );
    }
    return true;
  }

  /// 解析当前系统栏亮暗模式
  ///
  /// [context] 当前组件树上下文
  Brightness _resolveBrightness(BuildContext context) {
    return switch (_themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
  }

  /// 处理应用主题模式变化
  ///
  /// [themeMode] 新的应用主题模式
  void _handleThemeModeChanged(ThemeMode themeMode) {
    if (!mounted || _themeMode == themeMode) {
      return;
    }

    setState(() {
      _themeMode = themeMode;
    });
  }

  /// 处理输入框外部点击意图
  ///
  /// [intent] 输入框外部点击意图
  Object? _unfocusEditableText(EditableTextTapOutsideIntent intent) {
    intent.focusNode.unfocus();
    return null;
  }

  /// 构建系统栏样式
  ///
  /// [brightness] 当前亮暗模式
  SystemUiOverlayStyle _buildSystemOverlayStyle(Brightness brightness) {
    final isDark = brightness == Brightness.dark;

    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: isDark
          ? Brightness.light
          : Brightness.dark,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarContrastEnforced: false,
    );
  }
}
