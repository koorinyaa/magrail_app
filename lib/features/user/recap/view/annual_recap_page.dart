import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/app/theme/app_material_theme.dart';
import 'package:magrail_app/core/auth/tinygrail_auth_repository.dart';
import 'package:magrail_app/core/storage/app_preferences.dart';
import 'package:magrail_app/core/theme/app_blur_style.dart';
import 'package:magrail_app/core/widgets/paged_sliver_state.dart';
import 'package:magrail_app/features/auth/view/tinygrail_auth_page.dart';
import 'package:magrail_app/features/user/recap/controller/annual_recap_controller.dart';
import 'package:magrail_app/features/user/recap/repository/annual_recap_repository.dart';
import 'package:magrail_app/features/user/recap/widgets/annual_recap_web_view.dart';

/// 展示当前账号的年度回顾，并处理读取与授权失败
class AnnualRecapPage extends StatefulWidget {
  /// 创建年度回顾页面
  ///
  /// [key] 组件标识
  /// [repository] 年度回顾与海报图片仓库
  /// [authRepository] 当前登录会话
  /// [preferences] 重新授权时使用的 Bangumi 镜像配置
  const AnnualRecapPage({
    super.key,
    required this.repository,
    required this.authRepository,
    required this.preferences,
  });

  /// 年度回顾与海报图片仓库
  final AnnualRecapRepository repository;

  /// 当前登录会话
  final TinygrailAuthRepository authRepository;

  /// 重新授权时使用的 Bangumi 镜像配置
  final AppPreferences preferences;

  /// 创建页面状态
  @override
  State<AnnualRecapPage> createState() => _AnnualRecapPageState();
}

/// 协调数据读取、网页显示和重新授权
class _AnnualRecapPageState extends State<AnnualRecapPage> {
  late final AnnualRecapController _controller;
  bool _rendered = false;
  bool _renderFailed = false;
  bool _authorizing = false;

  /// 绑定当前会话后读取报告
  @override
  void initState() {
    super.initState();
    _controller = AnnualRecapController(
      repository: widget.repository,
      authRepository: widget.authRepository,
    )..addListener(_handleDataChanged);
    unawaited(_controller.load());
  }

  /// 关闭页面时取消请求并解绑会话通知
  @override
  void dispose() {
    _controller.removeListener(_handleDataChanged);
    _controller.dispose();
    super.dispose();
  }

  /// 报告被清除时同步移除网页，防止继续展示其他会话的数据
  void _handleDataChanged() {
    if (!mounted) return;
    setState(() {
      if (_controller.report == null) {
        _rendered = false;
        _renderFailed = false;
      }
    });
  }

  /// 重新读取报告并重建本地网页
  void _retry() {
    setState(() {
      _rendered = false;
      _renderFailed = false;
    });
    unawaited(_controller.load());
  }

  /// 通过现有授权页面恢复会话，返回后重新读取本人报告
  Future<void> _authorize() async {
    if (_authorizing) return;
    setState(() => _authorizing = true);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (context) => TinygrailAuthPage(
            authRepository: widget.authRepository,
            preferences: widget.preferences,
          ),
        ),
      );
      if (mounted) _retry();
    } finally {
      if (mounted) setState(() => _authorizing = false);
    }
  }

  /// 关闭当前年度回顾，返回进入前的页面
  void _close() => Navigator.of(context).pop();

  /// 构建由抽屉承载的回顾正文，原生关闭按钮不参与网页触摸
  ///
  /// [context] 当前组件上下文
  @override
  Widget build(BuildContext context) {
    final report = _controller.report;
    final error = _controller.errorMessage;
    final hasError = error != null || _renderFailed;
    final showLoading = _controller.loading || (report != null && !_rendered);
    final insets = MediaQuery.viewPaddingOf(context);
    // 抽屉视口已避开状态栏，网页只接收实际仍需避让的侧边和底部
    final contentInsets = EdgeInsets.fromLTRB(
      insets.left,
      0,
      insets.right,
      insets.bottom,
    );
    return Theme(
      data: AppMaterialTheme.dark(),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Material(
          color: const Color(0xFF060E21),
          child: SizedBox.expand(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (!hasError && report != null)
                  AnnualRecapWebView(
                    key: ObjectKey(report),
                    report: report,
                    safeInsets: contentInsets,
                    loadPoster: _controller.loadPoster,
                    isSessionCurrent: () {
                      final generation = _controller.sessionGeneration;
                      return generation != null &&
                          widget.authRepository.isSessionGenerationCurrent(
                            generation,
                          );
                    },
                    onRendered: () {
                      if (mounted) setState(() => _rendered = true);
                    },
                    onError: () {
                      if (mounted) setState(() => _renderFailed = true);
                    },
                  ),
                if (hasError || showLoading)
                  ColoredBox(
                    color: const Color(0xFF060E21),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        68,
                        16,
                        insets.bottom + 12,
                      ),
                      child: hasError
                          ? CustomScrollView(
                              slivers: [
                                PagedSliverState(
                                  title: _controller.needsAuthorization
                                      ? '需要重新授权'
                                      : '暂时无法查看年度回顾',
                                  message: error ?? '页面显示失败，请重试',
                                  icon: Icons.auto_awesome_outlined,
                                  actionLabel: _authorizing
                                      ? null
                                      : _controller.needsAuthorization
                                      ? '重新授权'
                                      : '重试',
                                  onActionPressed: _authorizing
                                      ? null
                                      : _controller.needsAuthorization
                                      ? () => unawaited(_authorize())
                                      : _retry,
                                ),
                              ],
                            )
                          : const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(),
                                  SizedBox(height: 20),
                                  Text('正在整理你的年度足迹…'),
                                ],
                              ),
                            ),
                    ),
                  ),
                Positioned(
                  top: 12,
                  right: insets.right + 16,
                  child: Builder(
                    builder: (context) => ClipOval(
                      child: BackdropFilter(
                        filter: AppBlurStyle.filter,
                        child: IconButton(
                          onPressed: _close,
                          icon: const Icon(LucideIcons.x, size: 20),
                          style: IconButton.styleFrom(
                            fixedSize: const Size.square(44),
                            padding: EdgeInsets.zero,
                            shape: const CircleBorder(),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            backgroundColor: AppBlurStyle.surfaceColor(context),
                            foregroundColor: const Color(0xFFF4F4F5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
