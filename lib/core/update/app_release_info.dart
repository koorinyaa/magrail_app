/// GitHub Release 更新信息
final class AppReleaseInfo {
  /// 创建 GitHub Release 更新信息
  ///
  /// [tagName] Release 标签名
  /// [version] 用于版本比较和展示的版本号
  /// [name] Release 标题
  /// [body] Release 说明
  /// [htmlUrl] Release 页面地址
  /// [publishedAt] Release 发布时间
  const AppReleaseInfo({
    required this.tagName,
    required this.version,
    required this.name,
    required this.body,
    required this.htmlUrl,
    required this.publishedAt,
  });

  /// Release 标签名
  final String tagName;

  /// 用于版本比较和展示的版本号
  final String version;

  /// Release 标题
  final String name;

  /// Release 说明
  final String body;

  /// Release 页面地址
  final Uri htmlUrl;

  /// Release 发布时间
  final DateTime? publishedAt;
}

/// 比较两个版本号大小
///
/// [left] 左侧版本号
/// [right] 右侧版本号
int compareAppVersions(String left, String right) {
  final leftParts = _versionParts(left);
  final rightParts = _versionParts(right);
  final maxLength = leftParts.length > rightParts.length
      ? leftParts.length
      : rightParts.length;

  for (var index = 0; index < maxLength; index += 1) {
    final leftPart = index < leftParts.length ? leftParts[index] : 0;
    final rightPart = index < rightParts.length ? rightParts[index] : 0;
    if (leftPart != rightPart) {
      return leftPart.compareTo(rightPart);
    }
  }

  return 0;
}

/// 解析版本号数字段
///
/// [version] 版本号文本
List<int> _versionParts(String version) {
  final normalized = version.trim().split('+').first;
  final withoutPrefix = normalized.startsWith('v') || normalized.startsWith('V')
      ? normalized.substring(1)
      : normalized;
  return withoutPrefix.split('.').map(_leadingNumber).toList(growable: false);
}

/// 读取版本号分段开头的数字
///
/// [value] 版本号分段文本
int _leadingNumber(String value) {
  final match = RegExp(r'^\d+').firstMatch(value.trim());
  return int.tryParse(match?.group(0) ?? '') ?? 0;
}
