import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/update/app_release_info.dart';
import 'package:magrail_app/core/update/app_update_controller.dart';
import 'package:magrail_app/core/widgets/app_confirm_dialog.dart';

// 自动提示与手动入口共用展示状态，关闭后可继续处理较晚返回的新版
final _visibleRelease = ValueNotifier<AppReleaseInfo?>(null);

// 自动提示与手动检查共用重启面板，避免补丁就绪时重复打开
bool _patchReadyDialogVisible = false;

/// 当前更新弹窗展示的版本，未展示时为空
ValueListenable<AppReleaseInfo?> get visibleAppUpdateRelease => _visibleRelease;

/// 提示用户重新打开应用以启用补丁，已有重启面板时不重复显示
///
/// [context] 当前组件树上下文
Future<bool> showAppPatchReadyDialog(BuildContext context) async {
  if (_patchReadyDialogVisible || !context.mounted) return false;

  _patchReadyDialogVisible = true;
  try {
    return await showAppConfirmDialog(
      context,
      title: '更新已准备好',
      message: '完全退出并重新打开 Magrail 后，更新将生效。',
      confirmText: '知道了',
      showCancelButton: false,
      icon: Icons.system_update_alt_rounded,
    );
  } finally {
    _patchReadyDialogVisible = false;
  }
}

/// 显示版本说明，需要完整包更新时提供下载并在关闭后记录暂缓
///
/// [context] 当前组件树上下文
/// [controller] 应用更新控制器
/// [showWhenUpToDate] 无需更新时是否仍显示取得的正式版本说明
Future<bool> showAppUpdateDialog(
  BuildContext context, {
  required AppUpdateController controller,
  bool showWhenUpToDate = false,
}) async {
  if (_visibleRelease.value != null) return false;
  final release = controller.latestRelease;
  final requiresUpdate = controller.hasUpdate;
  try {
    if (release == null || (!requiresUpdate && !showWhenUpToDate)) {
      return false;
    }

    if (!context.mounted) {
      return false;
    }

    _visibleRelease.value = release;
    final accepted = await showAppConfirmDialog(
      context,
      title: requiresUpdate
          ? '发现新版本'
          : compareAppVersions(release.version, controller.currentVersion) == 0
          ? '已是最新版本'
          : '当前无需更新',
      message: '',
      content: _AppUpdateMessage(
        controller: controller,
        release: release,
        requiresUpdate: requiresUpdate,
      ),
      confirmText: requiresUpdate ? '下载最新版本' : '知道了',
      cancelText: '稍后',
      showCancelButton: requiresUpdate,
      icon: Icons.system_update_alt_rounded,
      onConfirm: () async {
        // 补丁下载完成后，跳过打开 GitHub 安装包下载页面
        if (!requiresUpdate || !controller.hasUpdate) return true;
        final opened = await controller.openLatestReleasePage();
        if (!opened && context.mounted) {
          AppToast.error(context, text: '无法打开下载页面，请稍后重试');
        }

        return opened;
      },
    );
    // 仅在仍需完整包更新时记录暂缓，排除补丁就绪导致的自动关闭
    if (requiresUpdate && !accepted && controller.hasUpdate) {
      await controller.deferRelease(release.tagName);
    }
    return accepted;
  } finally {
    if (identical(_visibleRelease.value, release)) _visibleRelease.value = null;
  }
}

/// 显示正式版本说明，补丁就绪时收起面板以显示重启提示
class _AppUpdateMessage extends StatefulWidget {
  /// 创建更新说明
  ///
  /// [controller] 统一更新控制器
  /// [release] 当前面板对应的 GitHub Release
  /// [requiresUpdate] 打开面板时是否需要完整包更新
  const _AppUpdateMessage({
    required this.controller,
    required this.release,
    required this.requiresUpdate,
  });

  /// 统一更新控制器
  final AppUpdateController controller;

  /// 当前面板对应的 GitHub Release
  final AppReleaseInfo release;

  /// 打开面板时是否需要完整包更新
  final bool requiresUpdate;

  /// 创建更新说明状态
  @override
  State<_AppUpdateMessage> createState() => _AppUpdateMessageState();
}

/// 更新说明与当前更新面板的状态协调
class _AppUpdateMessageState extends State<_AppUpdateMessage> {
  /// 监听晚到的补丁状态
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleUpdateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleUpdateChanged());
  }

  /// 只移除当前说明所属面板，不关闭用户后来打开的其他页面
  void _handleUpdateChanged() {
    final controller = widget.controller;
    if (!mounted || controller.isChecking) {
      return;
    }
    if (widget.requiresUpdate
        ? controller.hasUpdate
        : !controller.restartRequired) {
      return;
    }

    final route = ModalRoute.of(context);
    if (route != null && route.isActive) {
      Navigator.of(context).removeRoute(route, false);
    }
  }

  /// 释放面板更新监听
  @override
  void dispose() {
    widget.controller.removeListener(_handleUpdateChanged);
    super.dispose();
  }

  /// 构建更新说明
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return Text(
      _updateMessage(
        currentVersion: widget.controller.currentVersion,
        release: widget.release,
      ),
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        height: 1.45,
      ),
    );
  }
}

/// 构建更新弹窗文案
///
/// [currentVersion] 当前应用版本
/// [release] 最新 Release 信息
String _updateMessage({
  required String currentVersion,
  required AppReleaseInfo release,
}) {
  final body = _compactReleaseBody(release.body);
  final comparison = compareAppVersions(release.version, currentVersion);
  final baseMessage = comparison == 0
      ? '当前版本：$currentVersion'
      : '当前版本：$currentVersion\n'
            '${comparison > 0 ? '最新版本' : '最新正式版本'}：${release.version}';
  if (body.isEmpty) {
    return baseMessage;
  }

  return '$baseMessage\n\n$body';
}

/// 压缩 Release 说明文本
///
/// [body] Release 原始说明
String _compactReleaseBody(String body) {
  final compact = body
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .take(4)
      .join('\n');
  if (compact.length <= 180) {
    return compact;
  }

  return '${compact.substring(0, 180)}...';
}
