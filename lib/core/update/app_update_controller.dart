import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/storage/app_preferences.dart';
import 'package:magrail_app/core/update/app_content_version.dart';
import 'package:magrail_app/core/update/app_patch_updater.dart';
import 'package:magrail_app/core/update/app_release_info.dart';
import 'package:magrail_app/core/update/app_update_repository.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

final _latestReleasePageUrl = Uri.parse(
  'https://github.com/koorinyaa/magrail_app/releases/latest',
);

// 同一版本暂缓后 24 小时内不再自动提示，手动检查不受影响
const _promptRecordLifetime = Duration(hours: 24);

// 每项检查最多等待 15 秒，补丁超时后开始检查 GitHub 安装包
const _updateCheckTimeout = Duration(seconds: 15);

/// 应用更新检查结果
final class AppUpdateCheckResult {
  /// 创建应用更新检查结果
  ///
  /// [currentVersion] 当前应用版本
  /// [latestRelease] 最新 Release 信息
  /// [hasUpdate] 是否存在可更新版本
  /// [restartRequired] 是否有代码变更等待下次完整启动
  /// [checkFailed] 是否未能从两个来源取得正式版本，不能确认已是最新版
  const AppUpdateCheckResult({
    required this.currentVersion,
    required this.latestRelease,
    required this.hasUpdate,
    required this.restartRequired,
    required this.checkFailed,
  });

  /// 当前应用版本
  final String currentVersion;

  /// 最新 Release 信息
  final AppReleaseInfo? latestRelease;

  /// 是否存在可更新版本
  final bool hasUpdate;

  /// 是否有更新或回滚等待下次完整启动
  final bool restartRequired;

  /// 是否未能确认最新正式版本
  final bool checkFailed;
}

/// 应用更新控制器
class AppUpdateController extends ChangeNotifier {
  /// 创建应用更新控制器
  ///
  /// [repository] 双源应用更新仓库
  /// [preferences] 本地偏好设置
  AppUpdateController({
    required AppUpdateRepository repository,
    required AppPreferences preferences,
  }) : _repository = repository,
       _preferences = preferences {
    _patchUpdater.addListener(_handlePatchChanged);
  }

  final AppUpdateRepository _repository;
  final AppPreferences _preferences;
  final _patchUpdater = AppPatchUpdater();
  Future<AppUpdateCheckResult>? _activeCheck;
  AppReleaseInfo? _latestRelease;
  String? _installedVersion;
  bool _isChecking = false;
  bool _disposed = false;
  // 首个新版返回后另一个来源可能仍在读取，新的检查开始后忽略上一批响应
  int _checkRevision = 0;

  /// 是否正在检查更新
  bool get isChecking => _isChecking;

  /// 当前运行代码的内容版本，用于与 GitHub 标签比较
  String get currentVersion => appContentVersion;

  /// 系统记录的基础包版本及构建号，补丁不会改变该值
  String? get installedVersion => _installedVersion;

  /// 当前进程实际运行的补丁号，空值表示基础包代码
  int? get currentPatch => _patchUpdater.currentPatch;

  /// 是否仍在后台准备补丁，查询 GitHub 时仍可继续下载
  bool get isPreparingPatch => _patchUpdater.isChecking;

  /// 是否有更新或回滚需要下次完整启动生效
  bool get restartRequired => _patchUpdater.restartRequired;

  /// 是否需要重启以撤回当前补丁
  bool get rollbackPending => _patchUpdater.rollbackPending;

  /// 是否需要在设置入口显示更新标记
  bool get hasUpdateNotice => hasUpdate || restartRequired;

  /// 最新 Release 信息
  AppReleaseInfo? get latestRelease => _latestRelease;

  /// 是否需要提示通过 GitHub 安装包更新
  bool get hasUpdate => !_isChecking && _needsFullUpdate();

  /// 是否有高于当前运行版本的 GitHub 安装包可供下载
  bool get hasNewerFullRelease =>
      !_isChecking && _needsFullUpdate(allowRollback: false);

  /// 判断是否需要提供 GitHub 安装包
  ///
  /// [allowRollback] 是否在补丁回滚时提供 GitHub 安装包
  bool _needsFullUpdate({bool allowRollback = true}) {
    final release = _latestRelease;
    return release != null &&
        !_patchUpdater.updatePending &&
        ((allowRollback && rollbackPending) ||
            compareAppVersions(release.version, currentVersion) > 0);
  }

  /// 优先检查补丁，补丁未就绪时再通过两个来源检查完整包
  Future<AppUpdateCheckResult> checkForUpdate() {
    return _activeCheck ??= Future.microtask(_runUpdateCheck).whenComplete(() {
      _activeCheck = null;
    });
  }

  /// 判断当前新版本是否需要自动提示
  Future<bool> shouldShowAutomaticPrompt() async {
    final release = _latestRelease;
    if (release == null || !hasUpdate) {
      return false;
    }
    if (rollbackPending) return true;

    final promptedTag = _preferences.lastPromptedReleaseTag;
    final promptedAtMilliseconds =
        _preferences.lastPromptedReleaseTagSavedAtMilliseconds;
    if (promptedTag != release.tagName || promptedAtMilliseconds == null) {
      return true;
    }

    final promptedAt = DateTime.fromMillisecondsSinceEpoch(
      promptedAtMilliseconds,
    );
    final isExpired =
        DateTime.now().difference(promptedAt) >= _promptRecordLifetime;
    if (isExpired) {
      await _preferences.clearLastPromptedReleaseTag();
      return true;
    }

    return false;
  }

  /// 记录用户暂缓的版本和关闭时间，供自动提示判断间隔
  ///
  /// [tagName] 用户关闭的更新弹窗对应的版本标签
  Future<void> deferRelease(String tagName) {
    if (_disposed) return Future<void>.value();
    return _preferences.setLastPromptedReleaseTag(
      tagName: tagName,
      savedAt: DateTime.now(),
    );
  }

  /// 打开 GitHub 最新 Release 页面
  Future<bool> openLatestReleasePage() {
    return launchUrl(
      _latestRelease?.htmlUrl ?? _latestReleasePageUrl,
      mode: LaunchMode.externalApplication,
    );
  }

  /// 取得基础包版本供关于页面展示，读取失败不阻断网络检查
  Future<void> loadInstalledVersion() async {
    if (_installedVersion != null || _disposed) return;

    try {
      final info = await PackageInfo.fromPlatform();
      if (_disposed) return;
      _installedVersion = info.buildNumber.isEmpty
          ? info.version
          : '${info.version}+${info.buildNumber}';
      _notify();
    } catch (_) {
      // 内容版本独立于平台包信息，仍可判断是否需要更新
    }
  }

  /// 重新进入前台时核对引擎已经完成的下载，不额外发起网络请求
  Future<void> refreshPatchState() => _patchUpdater.refreshState();

  /// 等待补丁检查或超时，再并行查询完整包发布信息
  Future<AppUpdateCheckResult> _runUpdateCheck() async {
    _isChecking = true;
    final revision = ++_checkRevision;
    // 每轮独立汇总版本，避免已撤回的较高版本滞留到下一轮
    _latestRelease = null;
    _notify();
    unawaited(loadInstalledVersion());
    var releaseCheckFailed = false;

    try {
      if (!_patchUpdater.updatePending) {
        await _patchUpdater.checkForUpdate().timeout(
          _updateCheckTimeout,
          onTimeout: () {
            // 超时后补丁继续下载，下载完成时收起 GitHub 安装包提示
          },
        );
      }

      if (!_disposed && !_patchUpdater.updatePending) {
        try {
          await _repository.fetchLatestRelease(
            currentVersion: currentVersion,
            onRelease: (release) {
              if (_disposed || revision != _checkRevision) return;
              final previous = _latestRelease;
              if (previous == null ||
                  compareAppVersions(release.version, previous.version) > 0) {
                _latestRelease = release;
                _notify();
              }
            },
          );
        } catch (_) {
          releaseCheckFailed = true;
        }
      }

      return AppUpdateCheckResult(
        currentVersion: currentVersion,
        latestRelease: _latestRelease,
        hasUpdate: _needsFullUpdate(),
        restartRequired: restartRequired,
        checkFailed: releaseCheckFailed,
      );
    } finally {
      _isChecking = false;
      _notify();
    }
  }

  /// 将补丁的晚到状态同步到更新入口和已经打开的更新面板
  void _handlePatchChanged() {
    _notify();
  }

  /// 仅在控制器有效时通知页面
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// 释放更新通知，后台引擎请求仍由补丁更新器处理
  @override
  void dispose() {
    _disposed = true;
    _patchUpdater.removeListener(_handlePatchChanged);
    _patchUpdater.dispose();
    super.dispose();
  }
}
