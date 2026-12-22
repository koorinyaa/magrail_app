import 'dart:async';

import 'package:dio/dio.dart';
import 'package:magrail_app/core/update/app_release_info.dart';

const _latestReleaseApiUrl =
    'https://api.github.com/repos/koorinyaa/magrail_app/releases/latest';
const _latestReleaseCdnUrl =
    'https://cdn.jsdelivr.net/gh/koorinyaa/magrail_app@main/update/latest.json';

/// 并行读取 GitHub 和 jsDelivr 的正式发布信息
class AppUpdateRepository {
  /// 创建更新仓库
  ///
  /// [dio] 用于读取两个发布来源的客户端
  const AppUpdateRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  /// 任一来源发现新版时返回，较晚的有效响应继续通知调用方
  ///
  /// [currentVersion] 当前运行版本，用于决定是否提前返回
  /// [onRelease] 每个来源成功读取正式版本后的回调，可能在方法返回后调用
  Future<void> fetchLatestRelease({
    required String currentVersion,
    required void Function(AppReleaseInfo release) onRelease,
  }) {
    final completed = Completer<void>();
    var remaining = 2;
    var succeeded = false;

    /// 读取单个来源并汇总完成状态，失败不打断另一个来源
    ///
    /// [url] 发布信息地址
    Future<void> read(String url) async {
      try {
        final release = await _fetch(url).timeout(const Duration(seconds: 15));
        succeeded = true;
        if (release != null) {
          onRelease(release);
          // 已确认新版后立即交给界面，另一个来源仍可补充更高版本
          if (!completed.isCompleted &&
              compareAppVersions(release.version, currentVersion) > 0) {
            completed.complete();
          }
        }
      } catch (_) {
        // 两个来源独立失败，只有全部失败才报告检查失败
      } finally {
        remaining--;
        if (remaining == 0 && !completed.isCompleted) {
          if (succeeded) {
            completed.complete();
          } else {
            completed.completeError(StateError('检查更新失败'));
          }
        }
      }
    }

    unawaited(read(_latestReleaseApiUrl));
    unawaited(read(_latestReleaseCdnUrl));
    return completed.future;
  }

  /// 读取并校验单个来源的正式发布信息
  ///
  /// [url] 发布信息地址
  Future<AppReleaseInfo?> _fetch(String url) async {
    final response = await _dio.get<Object?>(
      url,
      options: Options(
        headers: const {'Accept': 'application/vnd.github+json'},
      ),
    );
    final data = response.data;
    if (data is! Map<String, Object?>) throw StateError('检查更新失败');
    if (data['draft'] == true || data['prerelease'] == true) return null;
    final tagName = data['tag_name'];
    final name = data['name'];
    final body = data['body'];
    final htmlUrl = data['html_url'];
    if (tagName is! String ||
        !RegExp(r'^v?\d+\.\d+\.\d+$').hasMatch(tagName) ||
        (name != null && name is! String) ||
        (body != null && body is! String) ||
        htmlUrl is! String) {
      throw StateError('检查更新失败');
    }
    final releaseUrl = Uri.tryParse(htmlUrl);
    if (releaseUrl == null ||
        releaseUrl.scheme != 'https' ||
        releaseUrl.host != 'github.com' ||
        releaseUrl.userInfo.isNotEmpty ||
        releaseUrl.hasQuery ||
        releaseUrl.hasFragment ||
        releaseUrl.path != '/koorinyaa/magrail_app/releases/tag/$tagName') {
      throw StateError('检查更新失败');
    }
    return AppReleaseInfo(
      tagName: tagName,
      version: tagName.startsWith('v') ? tagName.substring(1) : tagName,
      name: name as String? ?? '',
      body: body as String? ?? '',
      htmlUrl: releaseUrl,
      publishedAt: DateTime.tryParse(data['published_at'] as String? ?? ''),
    );
  }
}
