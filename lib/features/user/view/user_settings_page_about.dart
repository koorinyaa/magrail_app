part of 'user_settings_page.dart';

/// 关于二级页面
class _AboutPage extends StatefulWidget {
  /// 创建关于二级页面
  ///
  /// [preferences] 本地偏好设置
  /// [updateController] 应用更新控制器
  /// [onHiddenFeaturesChanged] 隐藏功能状态变化回调
  const _AboutPage({
    required this.preferences,
    required this.updateController,
    required this.onHiddenFeaturesChanged,
  });

  /// 本地偏好设置
  final AppPreferences preferences;

  /// 应用更新控制器
  final AppUpdateController updateController;

  /// 隐藏功能状态变化回调
  final ValueChanged<bool> onHiddenFeaturesChanged;

  /// 创建关于二级页面状态
  @override
  State<_AboutPage> createState() => _AboutPageState();
}

/// 关于二级页面状态
class _AboutPageState extends State<_AboutPage> {
  bool _isCheckingUpdate = false;
  // 手动检查期间保留已有下载按钮的位置，完成后按本轮结果更新
  bool _hadDownloadBeforeCheck = false;
  int _appIconTapCount = 0;
  double _appIconTurns = 0;
  bool _hiddenFeaturesEnabled = false;
  bool _isTogglingHiddenFeatures = false;

  /// 初始化关于二级页面状态
  @override
  void initState() {
    super.initState();
    unawaited(widget.updateController.loadInstalledVersion());
    unawaited(widget.updateController.refreshPatchState());
    _hiddenFeaturesEnabled = widget.preferences.hiddenFeaturesEnabled;
    _appIconTurns = _hiddenFeaturesEnabled ? 0.5 : 0;
  }

  /// 构建关于二级页面
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      body: CustomScrollView(
        slivers: [
          const SecondaryPageSliverAppBar(title: '关于'),
          SliverFillRemaining(
            hasScrollBody: false,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  56,
                  24,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _handleAppIconPressed,
                      child: AnimatedRotation(
                        turns: _appIconTurns,
                        duration: const Duration(milliseconds: 520),
                        curve: Curves.easeInOutCubic,
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: SvgPicture.asset(
                            _appIconAsset,
                            width: 64,
                            height: 64,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      _appName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    AnimatedBuilder(
                      animation: widget.updateController,
                      builder: (context, child) {
                        final version = widget.updateController.currentVersion;

                        return Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: _isCheckingUpdate
                                ? null
                                : _handleVersionPressed,
                            borderRadius: BorderRadius.circular(999),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              child: Text(
                                _isCheckingUpdate ? '正在检查更新' : '版本 $version',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    AnimatedBuilder(
                      animation: widget.updateController,
                      builder: (context, child) {
                        final controller = widget.updateController;
                        final installedVersion = controller.installedVersion;
                        final patch = controller.currentPatch;
                        if (installedVersion == null) {
                          return const SizedBox.shrink();
                        }

                        return Text(
                          '基础包 $installedVersion'
                          '${patch == null ? '' : ' ($patch)'}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        );
                      },
                    ),
                    AnimatedBuilder(
                      animation: widget.updateController,
                      builder: (context, child) {
                        final showDownload = _isCheckingUpdate
                            ? _hadDownloadBeforeCheck
                            : widget.updateController.hasNewerFullRelease;
                        if (!showDownload) {
                          return const SizedBox.shrink();
                        }

                        return Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: TextButton.icon(
                            onPressed: _isCheckingUpdate
                                ? null
                                : _openLatestReleasePage,
                            icon: const Icon(Icons.download_rounded, size: 18),
                            label: const Text('下载最新版本'),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      child: _SettingsSurface(
                        child: _SettingsActionTile(
                          leadingIcon: SvgPicture.asset(
                            _githubIconAsset,
                            width: 22,
                            height: 22,
                            colorFilter: ColorFilter.mode(
                              colorScheme.onSurface,
                              BlendMode.srcIn,
                            ),
                          ),
                          label: _projectGithubLabel,
                          trailingIcon: Icons.open_in_new_rounded,
                          onPressed: _openProjectGithubPage,
                        ),
                      ),
                    ),
                    const Spacer(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 处理应用图标彩蛋点击
  Future<void> _handleAppIconPressed() async {
    if (_isTogglingHiddenFeatures) {
      return;
    }

    _appIconTapCount += 1;
    if (_appIconTapCount < 10) {
      return;
    }

    final nextValue = !_hiddenFeaturesEnabled;
    setState(() {
      _appIconTapCount = 0;
      _isTogglingHiddenFeatures = true;
    });

    try {
      if (!nextValue) {
        await widget.preferences.setRevealPrivateUserHoldingsEnabled(false);
      }
      await widget.preferences.setHiddenFeaturesEnabled(nextValue);
      if (!mounted) {
        return;
      }

      setState(() {
        _hiddenFeaturesEnabled = nextValue;
        _appIconTurns = nextValue ? 0.5 : 0;
      });
      widget.onHiddenFeaturesChanged(nextValue);
      AppToast.info(context, text: nextValue ? '隐藏功能开关已解锁' : '隐藏功能已关闭');
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, text: '保存设置失败，请稍后重试');
    } finally {
      if (mounted) {
        setState(() {
          _isTogglingHiddenFeatures = false;
        });
      }
    }
  }

  /// 手动检查更新并显示结果，检查期间只替换版本号文案
  Future<void> _handleVersionPressed() async {
    if (_isCheckingUpdate) return;

    setState(() {
      _hadDownloadBeforeCheck = widget.updateController.hasNewerFullRelease;
      _isCheckingUpdate = true;
    });

    try {
      late final AppUpdateCheckResult result;
      try {
        result = await widget.updateController.checkForUpdate();
      } finally {
        // 网络检查结束后恢复入口，弹窗收尾不再修改后续检查的状态
        if (mounted) {
          setState(() {
            _isCheckingUpdate = false;
          });
        }
      }
      if (!mounted) {
        return;
      }

      if (result.hasUpdate) {
        await showAppUpdateDialog(context, controller: widget.updateController);
      } else if (widget.updateController.restartRequired) {
        if (widget.updateController.rollbackPending) {
          AppToast.info(context, text: '更新已撤回，请完全退出后重新打开');
        } else {
          await showAppPatchReadyDialog(context);
        }
      } else if (result.checkFailed) {
        AppToast.error(context, text: '检查未完成，请稍后重试');
      } else if (widget.updateController.isPreparingPatch) {
        AppToast.info(context, text: '后台更新尚未完成，请稍后再试');
      } else if (result.latestRelease != null) {
        await showAppUpdateDialog(
          context,
          controller: widget.updateController,
          showWhenUpToDate: true,
        );
      } else {
        AppToast.error(context, text: '检查未完成，请稍后重试');
      }
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, text: '检查更新失败，请稍后重试');
    }
  }

  /// 打开项目 GitHub 页面
  Future<void> _openProjectGithubPage() async {
    final opened = await launchUrl(
      _projectGithubUrl,
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      AppToast.error(context, text: '无法打开 GitHub 页面，请稍后重试');
    }
  }

  /// 打开最新版本下载页面
  Future<void> _openLatestReleasePage() async {
    final opened = await widget.updateController.openLatestReleasePage();
    if (!opened && mounted) {
      AppToast.error(context, text: '无法打开下载页面，请稍后重试');
    }
  }
}
