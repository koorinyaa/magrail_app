import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/theme/app_blur_style.dart';
import 'package:magrail_app/core/utils/image_saver.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 在本地网页中展示报告，只开放海报取图和相册保存
class AnnualRecapWebView extends StatefulWidget {
  /// 创建绑定单份报告的本地网页
  ///
  /// [key] 报告变化时用于重建网页
  /// [report] 当前账号的完整报告
  /// [safeInsets] 系统安全区，只约束网页内容，星空背景仍铺满屏幕
  /// [loadPoster] 按服务端图片编号读取图片，取消令牌只属于本次取图
  /// [isSessionCurrent] 判断报告所属登录会话是否仍有效
  /// [onRendered] 网页完成首屏布局并经过绘制帧后的回调
  /// [onError] 网页加载或渲染失败后的回调
  const AnnualRecapWebView({
    super.key,
    required this.report,
    required this.safeInsets,
    required this.loadPoster,
    required this.isSessionCurrent,
    required this.onRendered,
    required this.onError,
  });

  /// 当前账号的完整报告
  final Map<String, Object?> report;

  /// 系统安全区，旋转屏幕后同步到网页内容边距
  final EdgeInsets safeInsets;

  /// 按限定编号获取海报图片
  final Future<Uint8List?> Function(int key, {required CancelToken cancelToken})
  loadPoster;

  /// 报告所属会话是否仍有效
  final bool Function() isSessionCurrent;

  /// 网页完成首屏布局并经过绘制帧后的回调
  final VoidCallback onRendered;

  /// 网页加载或渲染失败后的回调
  final VoidCallback onError;

  /// 创建网页状态
  @override
  State<AnnualRecapWebView> createState() => _AnnualRecapWebViewState();
}

/// 管理本地文档和只服务该文档的消息通道
class _AnnualRecapWebViewState extends State<AnnualRecapWebView> {
  static const _asset = 'assets/web/annual_recap/index.html';
  // 1080×1920 PNG 的未压缩像素约 8 MiB，额外空间用于编码差异
  static const _maximumPngBytes = 12 * 1024 * 1024;
  static int _nextSession = 0;
  final int _session = ++_nextSession;
  final Map<int, CancelToken> _images = {};
  late final WebViewController _web;
  Timer? _loadingTimeout;
  bool _started = false;
  bool _failed = false;
  bool _saving = false;

  /// 初始化本地回顾页面，限制页面导航并设置加载超时
  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF060D21))
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) => _isLocalDocument(request.url)
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
          onWebResourceError: (error) {
            if (error.isForMainFrame == true) _fail();
          },
        ),
      );
    _loadingTimeout = Timer(const Duration(seconds: 20), _fail);
    unawaited(_open());
  }

  /// 建立消息通道后加载本地入口，平台初始化失败时显示重试
  Future<void> _open() async {
    try {
      await _web.addJavaScriptChannel(
        'MagrailRecap',
        onMessageReceived: (message) => unawaited(_receive(message.message)),
      );
      if (_active) await _web.loadFlutterAsset(_asset);
    } catch (_) {
      _fail();
    }
  }

  /// 判断是否仍可接受当前文档的消息和异步结果
  bool get _active => mounted && !_failed && widget.isSessionCurrent();

  /// 安全区变化后更新内容留白，保持背景与 WebView 一起铺满
  ///
  /// [oldWidget] 更新前的网页配置
  @override
  void didUpdateWidget(covariant AnnualRecapWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_started && oldWidget.safeInsets != widget.safeInsets) {
      unawaited(_updateSafeInsets());
    }
  }

  /// 将原生安全区传给页面布局，避免 WebView 外侧出现纯色边框
  Future<void> _updateSafeInsets() async {
    if (!_active) return;
    final insets = widget.safeInsets;
    final variables = {
      '--safe-top': '${insets.top + 12}px',
      '--safe-right': '${insets.right + 16}px',
      '--safe-bottom': '${insets.bottom + 12}px',
      '--safe-left': '${insets.left + 16}px',
    };
    try {
      await _web.runJavaScript(
        'for (const [key, value] of Object.entries(${jsonEncode(variables)})) '
        '{ document.documentElement.style.setProperty(key, value); }',
      );
    } catch (_) {
      _fail();
    }
  }

  /// 仅允许打开打包的回顾文档，禁止跳转后继续调用原生通道
  ///
  /// [url] 网页请求导航的地址
  bool _isLocalDocument(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.scheme == 'file' &&
        uri.path.endsWith('/$_asset') &&
        !uri.hasQuery;
  }

  /// 校验消息来源会话和参数后执行限定操作
  ///
  /// [source] 本地网页传来的 JSON 消息
  Future<void> _receive(String source) async {
    if (!_active || source.length > _maximumPngBytes * 4 ~/ 3 + 1024) return;
    try {
      final message = jsonDecode(source);
      if (message is! Map<String, dynamic>) return;
      if (!_started && message['type'] == 'error') {
        _fail();
        return;
      }
      if (message['type'] == 'ready') {
        if (_started) return;
        _started = true;
        final closeSurface = AppBlurStyle.surfaceColor(context);
        final argb = closeSurface.toARGB32().toRadixString(16).padLeft(8, '0');
        final closeColor = '#${argb.substring(2)}${argb.substring(0, 2)}';
        await _updateSafeInsets();
        // iOS 当前加载方式的文件读取范围限于网页目录，共用 Logo 由原生读取后传入
        final logo = await rootBundle.load(
          'assets/images/tinygrail/tinygrail_logo.png',
        );
        if (!_active) return;
        final logoUrl =
            'data:image/png;base64,${base64Encode(logo.buffer.asUint8List(logo.offsetInBytes, logo.lengthInBytes))}';
        await _web.runJavaScript(
          'document.documentElement.style.setProperty("--close-surface", "$closeColor");'
          'document.documentElement.style.setProperty("--close-blur", "${AppBlurStyle.sigma}px");'
          'document.querySelector("#recap-logo").src = ${jsonEncode(logoUrl)};'
          'window.MagrailRecapPage.start(${jsonEncode(widget.report)}, $_session);',
        );
        return;
      }
      if (!_started || message['session'] != _session) return;
      switch (message['type']) {
        case 'rendered':
          _loadingTimeout?.cancel();
          widget.onRendered();
          return;
        case 'error':
          _fail();
          return;
        case 'image':
          final id = _messageId(message['id']);
          final key = message['key'];
          if (id != null && key is int && key >= 0 && key <= 12) {
            await _loadImage(id, key);
          }
          return;
        case 'cancelImage':
          final id = _messageId(message['id']);
          _images.remove(id)?.cancel();
          return;
        case 'save':
          final id = _messageId(message['id']);
          if (id != null)
            await _saveImage(id, message['data'], message['name']);
          return;
      }
    } catch (_) {
      _fail();
    }
  }

  /// 校验消息编号为正整数且不超过允许上限
  ///
  /// [value] 消息中的编号
  int? _messageId(Object? value) =>
      value is int && value > 0 && value <= 1000000000 ? value : null;

  /// 从固定接口取图，失败时交给网页继续使用圣杯图案
  ///
  /// [id] 图片请求编号
  /// [key] 服务端支持的图片编号
  Future<void> _loadImage(int id, int key) async {
    if (_images.containsKey(id) || _images.length >= 4) {
      await _resolve(id, null);
      return;
    }
    final cancel = CancelToken();
    _images[id] = cancel;
    String? data;
    try {
      // 海报源图由 App 携带登录凭据请求，网页仅接收图片数据
      final bytes = await widget.loadPoster(key, cancelToken: cancel);
      if (bytes != null && !cancel.isCancelled && _active) {
        final mime = switch (bytes[0]) {
          0x89 => 'image/png',
          0xFF => 'image/jpeg',
          0x47 => 'image/gif',
          _ => 'image/webp',
        };
        data = 'data:$mime;base64,${base64Encode(bytes)}';
      }
    } catch (_) {
      // 单张海报图片失败不影响已经读取的年度报告
    } finally {
      _images.remove(id);
    }
    if (!cancel.isCancelled) await _resolve(id, data);
  }

  /// 校验 Canvas 导出的 PNG，保存结果通过共用提示反馈
  ///
  /// [id] 保存操作编号
  /// [encoded] PNG 的 Base64 内容，不包含 data URL 前缀
  /// [name] 海报名称，作为文件名的一部分
  Future<void> _saveImage(int id, Object? encoded, Object? name) async {
    if (_saving) {
      await _resolve(id, false);
      return;
    }
    _saving = true;
    var saved = false;
    try {
      if (encoded is! String ||
          encoded.isEmpty ||
          encoded.length > _maximumPngBytes * 4 ~/ 3) {
        throw const FormatException('海报数据大小无效');
      }
      final bytes = base64Decode(encoded);
      const signature = [137, 80, 78, 71, 13, 10, 26, 10];
      if (bytes.length < signature.length ||
          bytes.length > _maximumPngBytes ||
          !Iterable.generate(
            signature.length,
          ).every((i) => bytes[i] == signature[i])) {
        throw const FormatException('海报不是 PNG 图片');
      }
      if (!_active) return;
      final result = await saveImageBytesToGallery(
        bytes,
        imageName: _imageName(name),
      );
      saved = result.isSuccess;
      if (mounted && _active) {
        AppToast.show(
          context,
          text: result.message,
          variant: saved ? AppToastVariant.info : AppToastVariant.error,
        );
      }
    } catch (_) {
      if (mounted && _active) {
        AppToast.error(
          context,
          text: encoded == '' ? '海报生成失败，请重试' : '海报保存失败，请重试',
        );
      }
    } finally {
      _saving = false;
      await _resolve(id, saved);
    }
  }

  /// 清理海报名称并附加时间戳，避免路径字符和同名覆盖
  ///
  /// [value] 网页传入的海报名称
  String _imageName(Object? value) {
    final cleaned = (value is String ? value : 'annual_recap')
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
        .trim();
    final label = cleaned.isEmpty
        ? 'annual_recap'
        : String.fromCharCodes(cleaned.runes.take(60));
    return 'tinygrail_2026_${label}_${DateTime.now().microsecondsSinceEpoch}';
  }

  /// 只向当前本地文档返回结果，关闭或会话失效后丢弃
  ///
  /// [id] 等待结果的网页请求编号
  /// [value] 图片 data URL、空值或保存是否成功
  Future<void> _resolve(int id, Object? value) async {
    if (!_active) return;
    try {
      await _web.runJavaScript(
        'window.MagrailRecapPage.resolve($id, ${jsonEncode(value)}, $_session);',
      );
    } catch (_) {
      _fail();
    }
  }

  /// 页面无法继续使用时取消加载与取图，只报告 1 次错误
  void _fail() {
    if (!mounted || _failed) return;
    _failed = true;
    _loadingTimeout?.cancel();
    for (final token in _images.values) {
      token.cancel();
    }
    _images.clear();
    widget.onError();
  }

  /// 销毁文档时取消异步任务并解绑原生消息通道
  @override
  void dispose() {
    _failed = true;
    _loadingTimeout?.cancel();
    for (final token in _images.values) {
      token.cancel();
    }
    _images.clear();
    unawaited(
      _web.removeJavaScriptChannel('MagrailRecap').catchError((Object _) {}),
    );
    super.dispose();
  }

  /// 构建本地 WebView，页面大小由外层安全区约束
  ///
  /// [context] 当前组件上下文
  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _web);
}
