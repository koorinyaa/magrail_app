import 'package:magrail_app/core/auth/bangumi_mirror_config.dart';

/// Tinygrail 资源地址工具
class TinygrailAssetUrls {
  /// 禁用实例化
  const TinygrailAssetUrls._();

  static const String _cdnBaseUrl = 'https://tinygrail.mange.cn/';
  static const String _ossBaseUrl =
      'https://tinygrail.oss-cn-hangzhou.aliyuncs.com/';
  static const String _defaultAvatarUrl =
      'https://lain.bgm.tv/pic/user/l/icon.jpg';
  static const Set<String> _bangumiHosts = {'bgm.tv', 'bangumi.tv', 'chii.in'};
  static final RegExp _bangumiCharacterImage = RegExp(
    r'^https://api\.bgm\.tv/v0/characters/([1-9]\d{0,8})/image\?type=small$',
  );
  static final RegExp _bangumiPicture = RegExp(
    r'^https://lain\.bgm\.tv/'
    r'((?:r/[1-9]\d{1,3}/)?pic/(?:crt|user|cover)/'
    r'(?:[\w-]{1,32}/){1,6}[\w-]{1,160}\.(?:jpe?g|png|gif|webp))'
    r'(?:[?#].*)?$',
  );

  static bool _useBangumiMirror = false;
  static String _bangumiMirrorHost = BangumiMirrorConfig.defaultHost;

  /// 配置 Bangumi 镜像域名
  ///
  /// [useMirror] 是否将 Bangumi 页面、API 和小圣杯图片 CDN 未覆盖的地址替换为 Bangumi 镜像
  /// [mirrorHost] Bangumi 镜像域名
  static void configureBangumiMirror({
    required bool useMirror,
    String? mirrorHost,
  }) {
    _useBangumiMirror = useMirror;
    _bangumiMirrorHost = BangumiMirrorConfig.resolveHost(mirrorHost);
  }

  /// 判断封面是否为 GIF，兼容缩略后缀、查询参数和片段
  ///
  /// [cover] 封面地址
  static bool isGifCover(String cover) {
    return RegExp(
      r'\.gif(?:!w\d+)?(?:[?#]|$)',
      caseSensitive: false,
    ).hasMatch(cover);
  }

  /// 获取圣殿封面地址
  ///
  /// [cover] 原始封面地址
  /// [size] 封面尺寸
  static String getCover(
    String cover, {
    TinygrailCoverSize size = TinygrailCoverSize.large,
  }) {
    if (cover.isEmpty) {
      return '';
    }

    var normalizedCover = _normalizeHttps(cover);
    final isGif = isGifCover(normalizedCover);
    if (isGif) {
      normalizedCover = normalizedCover.replaceFirstMapped(
        RegExp(r'(\.gif)!w\d+(?=[?#]|$)', caseSensitive: false),
        (match) => match[1]!,
      );
    }
    final width = size == TinygrailCoverSize.small ? '150' : '480';
    final suffix = isGif ? '' : '!w$width';

    if (normalizedCover.contains('/crt/')) {
      if (size == TinygrailCoverSize.large &&
          normalizedCover.contains('/crt/m/')) {
        return normalizeBangumiImageUrl(
          normalizedCover.replaceFirst('/m/', '/l/'),
        );
      }

      if (size == TinygrailCoverSize.small &&
          normalizedCover.contains('/crt/g/')) {
        return normalizeBangumiImageUrl(
          normalizedCover.replaceFirst('/g/', '/m/'),
        );
      }

      return normalizeBangumiImageUrl(normalizedCover);
    }

    if (normalizedCover.startsWith(_ossBaseUrl)) {
      return '$_cdnBaseUrl${normalizedCover.substring(_ossBaseUrl.length)}$suffix';
    }

    if (normalizedCover.startsWith('/cover')) {
      return '$_cdnBaseUrl$normalizedCover$suffix';
    }

    return normalizeBangumiImageUrl(normalizedCover);
  }

  /// 获取大尺寸圣殿封面地址
  ///
  /// [cover] 原始封面地址
  static String getLargeCover(String cover) {
    return getCover(cover, size: TinygrailCoverSize.large);
  }

  /// 获取小尺寸圣殿封面地址
  ///
  /// [cover] 原始封面地址
  static String getSmallCover(String cover) {
    return getCover(cover, size: TinygrailCoverSize.small);
  }

  /// 标准化头像地址
  ///
  /// [avatar] 原始头像地址
  static String normalizeAvatar(String avatar) {
    if (avatar.isEmpty) {
      return normalizeBangumiImageUrl(_defaultAvatarUrl);
    }

    if (avatar.startsWith(_ossBaseUrl)) {
      return '$_cdnBaseUrl${avatar.substring(_ossBaseUrl.length)}!w120';
    }

    if (avatar.startsWith('/avatar')) {
      return '$_cdnBaseUrl$avatar!w120';
    }

    return normalizeBangumiImageUrl(avatar);
  }

  /// 优先将受支持的公开图片转换为小圣杯 CDN 地址
  ///
  /// [url] 原始图片地址，未匹配时沿用镜像开关，已转换的 CDN 地址保持不变
  static String normalizeBangumiImageUrl(String url) {
    final normalized = _normalizeHttps(url);
    final character = _bangumiCharacterImage.firstMatch(normalized);
    if (character != null) {
      return '${_cdnBaseUrl}bgm/character/${character[1]}/small.jpg';
    }

    final picture = _bangumiPicture.firstMatch(normalized);
    if (picture != null) {
      // 小圣杯图片 CDN 按公开图片路径读取，不转交源地址的查询参数和片段
      return '${_cdnBaseUrl}bgm/${picture[1]}';
    }

    return _applyBangumiMirror(normalized);
  }

  /// 按镜像开关标准化 Bangumi 页面和 API 地址
  ///
  /// [url] 原始页面或 API 地址
  static String normalizeBangumiUrl(String url) {
    return _applyBangumiMirror(_normalizeHttps(url));
  }

  /// 标准化 HTTPS 地址
  ///
  /// [url] 原始资源地址
  static String _normalizeHttps(String url) {
    if (url.startsWith('//')) {
      return 'https:$url';
    }

    return url.replaceFirst('http://', 'https://');
  }

  /// 替换 Bangumi 资源域名
  ///
  /// [url] 标准化后的资源地址
  static String _applyBangumiMirror(String url) {
    if (!_useBangumiMirror) {
      return url;
    }

    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) {
      return url;
    }

    final mirrorHost = _resolveBangumiMirrorHost(uri.host);
    if (mirrorHost == null) {
      return url;
    }

    return uri.replace(host: mirrorHost).toString();
  }

  /// 解析 Bangumi 镜像域名
  ///
  /// [host] 资源地址域名
  static String? _resolveBangumiMirrorHost(String host) {
    final normalizedHost = host.toLowerCase();
    for (final domain in _bangumiHosts) {
      if (normalizedHost == domain) {
        return _bangumiMirrorHost;
      }

      final suffix = '.$domain';
      if (normalizedHost.endsWith(suffix)) {
        final subdomain = normalizedHost.substring(
          0,
          normalizedHost.length - suffix.length,
        );
        return '$subdomain.$_bangumiMirrorHost';
      }
    }

    return null;
  }
}

/// Tinygrail 圣殿封面尺寸
enum TinygrailCoverSize {
  /// 小尺寸 150px
  small,

  /// 大尺寸 480px
  large,
}
