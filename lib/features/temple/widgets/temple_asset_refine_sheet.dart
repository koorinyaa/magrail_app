import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/utils/tinygrail_asset_urls.dart';
import 'package:magrail_app/core/widgets/app_load_failed_state.dart';
import 'package:magrail_app/core/widgets/temple_cover_image.dart';
import 'package:magrail_app/features/auth/view/tinygrail_auth_page.dart';
import 'package:magrail_app/features/temple/controller/temple_refine_v2_controller.dart';
import 'package:magrail_app/features/temple/model/temple_asset_card_data.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';
import 'package:magrail_app/features/temple/widgets/temple_asset_refine_sheet_sections.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_footer.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_mode_selector.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_odds_card.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_palette.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_risk_dialog.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_rules_sheet.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_secondary_sheets.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_settlement_animation.dart';
import 'package:magrail_app/features/temple/widgets/temple_refine_status_sections.dart';
import 'package:magrail_app/shared/widgets/app_bottom_blur_surface.dart';

part 'temple_asset_refine_sheet_actions.dart';

/// 从圣殿资产卡片打开全屏精炼页面
///
/// [context] 当前组件树上下文
/// [data] 圣殿资产卡片展示数据
Future<void> openTempleAssetRefinePage(
  BuildContext context, {
  required TempleAssetCardData data,
}) {
  if (data.actionContext == null) {
    AppToast.error(context, text: '缺少操作上下文');
    return Future<void>.value();
  }

  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(builder: (_) => TempleAssetRefinePage(data: data)),
  );
}

/// 展示圣殿精炼资料并处理精炼操作
class TempleAssetRefinePage extends StatefulWidget {
  /// 创建圣殿精炼页面
  ///
  /// [key] Flutter 组件标识
  /// [data] 圣殿资产卡片展示数据
  const TempleAssetRefinePage({super.key, required this.data});

  /// 圣殿资产卡片展示数据
  final TempleAssetCardData data;

  /// 创建管理精炼操作和结果页的状态
  @override
  State<TempleAssetRefinePage> createState() => _TempleAssetRefinePageState();
}

/// 管理精炼确认、结算和结果页的状态
class _TempleAssetRefinePageState extends State<TempleAssetRefinePage> {
  late final TempleRefineV2Controller _controller;
  final ScrollController _scrollController = ScrollController();
  // 记录已滚回顶部的结算序号，同一结果只定位一次
  int _lastPositionedSettlementSequence = 0;
  bool _isHandlingSubmit = false;
  bool _isOpeningAuthPage = false;
  bool _reduceMotion = false;

  // 当前挂载在根导航栈上的全屏结果路由及其会话失效通知源
  PageRoute<void>? _activeResultRoute;
  NavigatorState? _activeResultNavigator;
  ValueNotifier<bool>? _activeResultInvalidated;

  // 通知已失效的确认弹窗关闭，并记录本次页面内免确认的模式
  ValueNotifier<bool>? _activeConfirmDialogInvalidated;
  final Set<TempleRefineMode> _skippedConfirmModes = <TempleRefineMode>{};

  // 记录确认时的面板、模式和会话，防止使用已失效的条件提交
  int _confirmVersion = 0;
  TempleRefinePanel? _lastObservedPanel;
  String? _lastObservedQuote;
  bool? _lastObservedLegacy;
  TempleRefineMode? _lastObservedMode;
  bool _lastObservedRefreshing = false;
  bool _lastObservedSessionInvalidated = false;

  /// 当前是否跳过全屏结算动画（用户关闭结算动画或系统开启减少动效）
  bool get _noAnimationMode => _reduceMotion || !_controller.animationEnabled;

  /// 当前是否正展示全屏精炼结果页
  bool get _hasActiveResultRoute => _activeResultRoute != null;

  /// 创建精炼控制器并读取当前圣殿的精炼状态
  @override
  void initState() {
    super.initState();
    _controller = TempleRefineV2Controller(data: widget.data);
    _controller.addListener(_handleControllerChanged);
    unawaited(_controller.initialize());
  }

  /// 同步系统减少动效设置，并在结果页不再显示时清理演出状态
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion != disableAnimations) {
      _reduceMotion = disableAnimations;
      if (_reduceMotion &&
          _controller.isAnimatingSettlement &&
          !_hasActiveResultRoute &&
          !_isHandlingSubmit) {
        _deferFinishSettlementAnimation(
          expectedSequence: _controller.settlementSequence,
        );
      }
    }
  }

  /// 释放滚动控制器与精炼控制器，并撤除仍挂载的确认弹窗与全屏结果路由
  @override
  void dispose() {
    _invalidateActiveConfirmDialog();
    _invalidateAndDismissActiveResultRoute();
    _scrollController.dispose();
    _controller.removeListener(_handleControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  /// 构建精炼页面的封面、正文和操作区
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: palette.isDark
          ? Brightness.light
          : Brightness.dark,
      statusBarBrightness: palette.isDark ? Brightness.dark : Brightness.light,
    );

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final builtPanel = _controller.panel;
        final builtMode = _controller.selectedMode;
        final builtConfirmVersion = _confirmVersion;
        final isInitialLoading =
            _controller.isLoadingPanel && builtPanel == null;
        final showFooter = isInitialLoading || builtPanel != null;

        final coverUrl = TinygrailAssetUrls.getLargeCover(widget.data.cover);
        final avatarUrl = TinygrailAssetUrls.normalizeAvatar(
          widget.data.avatar,
        );

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: Scaffold(
            backgroundColor: palette.immersiveCanvas,
            extendBody: showFooter,
            // 让封面与播放按钮共用同一个 GIF 播放状态
            body: TempleCoverPlayback(
              coverUrls: [coverUrl],
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: TempleRefineCoverBackdrop(
                      coverUrl: coverUrl,
                      avatarUrl: avatarUrl,
                    ),
                  ),
                  Builder(
                    builder: (bodyContext) =>
                        _buildSceneBody(bodyContext, palette),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TempleRefineFloatingTopBar(
                          controller: _controller,
                          onBack: () => Navigator.of(context).maybePop(),
                          onOpenHistory: _openHistorySheet,
                          onOpenRules: _openRulesSheet,
                          onToggleAnimation: _handleToggleAnimation,
                        ),
                        const SafeArea(
                          top: false,
                          bottom: false,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: TempleCoverPlaybackButton(
                              padding: EdgeInsets.only(top: 2, right: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: !showFooter
                ? null
                : AppBottomBlurSurface(
                    child: Padding(
                      padding: AppSafeAreaInsets.fromLTRB(
                        context,
                        left: 16,
                        top: 9,
                        right: 16,
                        bottom: 11,
                      ),
                      child: Center(
                        heightFactor: 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: TempleRefineFooter(
                            controller: _controller,
                            onSubmit: () => _handleSubmit(
                              expectedConfirmVersion: builtConfirmVersion,
                              expectedPanel: builtPanel,
                              expectedMode: builtMode,
                            ),
                            isBusy: _isHandlingSubmit,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }

  /// 让加载中的骨架和正式内容共用布局，减小数据加载后页面位置的跳动
  ///
  /// [context] 位于 Scaffold body 内的组件树上下文，用于读取包含底栏高度的底部安全边距
  /// [palette] 圣殿精炼语义色板
  Widget _buildSceneBody(BuildContext context, TempleRefinePalette palette) {
    final isInitialLoading =
        _controller.isLoadingPanel && _controller.panel == null;

    if (!isInitialLoading && _controller.panel == null) {
      final isSessionError = _controller.sessionInvalidated;
      final isAuthError = _controller.authExpired;
      final isSubmitting = _controller.isSubmitting;
      return ColoredBox(
        color: palette.immersiveCanvas.withValues(
          alpha: palette.isDark ? 0.86 : 0.90,
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 56, 16, 24),
              child: AppLoadFailedState(
                title: isSessionError
                    ? '授权状态已变更'
                    : (isAuthError
                          ? '授权已过期'
                          : (isSubmitting ? '精炼请求处理中' : '加载精炼面板失败')),
                icon: isSessionError
                    ? Icons.lock_outline_rounded
                    : (isAuthError
                          ? Icons.shield_outlined
                          : (isSubmitting
                                ? Icons.hourglass_top_rounded
                                : Icons.wifi_off_rounded)),
                message: isSessionError
                    ? '当前授权状态已变更，请关闭页面后重新打开'
                    : (isAuthError
                          ? '当前授权已过期，请重新授权后再进行精炼'
                          : (isSubmitting
                                ? '当前圣殿有一笔精炼正在处理，状态未自动同步时可稍后刷新'
                                : (_controller.panelError ??
                                      '暂时无法获取精炼状态，请稍后重试'))),
                actionLabel: isSessionError || isSubmitting
                    ? null
                    : (isAuthError ? '重新授权' : '刷新精炼状态'),
                actionIcon: isAuthError
                    ? Icons.open_in_new_rounded
                    : Icons.refresh_rounded,
                onActionPressed: isSessionError || isSubmitting
                    ? null
                    : (isAuthError
                          ? (_isOpeningAuthPage
                                ? null
                                : () => unawaited(_handleReauthorize()))
                          : _handleRefresh),
              ),
            ),
          ),
        ),
      );
    }

    final currentPanel = _controller.panel;
    final currentOption = _controller.currentOption;
    final revealGap = TempleRefineCoverBackdrop.resolveRevealGap(context);

    return SingleChildScrollView(
      controller: _scrollController,
      physics: const ClampingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: revealGap),
          TempleRefineHeroHud(controller: _controller),
          ColoredBox(
            color: palette.immersiveCanvas,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    10,
                    16,
                    28 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isInitialLoading)
                        const TempleRefineBodyLoadingSkeleton()
                      else ...[
                        if (_hasStatusSection) ...[
                          TempleRefineStatusSection(
                            controller: _controller,
                            onRefresh: _handleRefresh,
                            onReauthorize: _isOpeningAuthPage
                                ? null
                                : () => unawaited(_handleReauthorize()),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (currentPanel != null && currentOption != null) ...[
                          TempleRefineModeSelector(
                            panel: currentPanel,
                            selectedMode: _controller.selectedMode,
                            disabled:
                                _controller.isSubmitting ||
                                _controller.sessionInvalidated,
                            noAnimation: _reduceMotion,
                            onModeSelected: _controller.selectMode,
                          ),
                          const SizedBox(height: 10),
                          TempleRefineOddsCard(
                            option: currentOption,
                            previous: currentPanel.previous,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 是否需要在操作区上方显示状态提示
  bool get _hasStatusSection {
    return _controller.sessionInvalidated ||
        _controller.authExpired ||
        _controller.needsPanelRefresh;
  }

  /// 记录与规则子抽屉副标题展示的角色编号与名称
  String get _subtitle {
    final name = widget.data.characterName.trim();
    if (name.isEmpty) {
      return '#${widget.data.characterId}';
    }
    return '#${widget.data.characterId} 「$name」';
  }

  /// 更新确认弹窗与结果页的状态，并在结果显示完毕后定位到圣殿卡片
  void _handleControllerChanged() {
    if (!mounted) {
      return;
    }
    _syncConfirmationContext();

    if (_controller.sessionInvalidated || !_controller.isSessionCurrent) {
      _skippedConfirmModes.clear();
      _invalidateActiveConfirmDialog();
      _invalidateAndDismissActiveResultRoute();
    }

    final settlement = _controller.lastSettlement;
    final sequence = _controller.settlementSequence;
    if (_controller.isAnimatingSettlement &&
        !_hasActiveResultRoute &&
        !_isHandlingSubmit &&
        (settlement == null || _controller.sessionInvalidated)) {
      _deferFinishSettlementAnimation(expectedSequence: sequence);
      return;
    }
    if (!_hasActiveResultRoute &&
        !_controller.isAnimatingSettlement &&
        settlement != null &&
        !_controller.sessionInvalidated &&
        sequence != _lastPositionedSettlementSequence) {
      _scheduleScrollToTop(expectedSequence: sequence);
    }
  }

  /// 页面仍挂载时更新状态
  ///
  /// [fn] 同步修改页面状态的回调
  void _updateState(VoidCallback fn) {
    if (mounted) {
      setState(fn);
    }
  }

  /// 通知当前风险确认弹窗关闭
  void _invalidateActiveConfirmDialog() {
    final invalidated = _activeConfirmDialogInvalidated;
    if (invalidated != null && !invalidated.value) {
      invalidated.value = true;
    }
  }

  /// 隐藏失效会话的结算结果，并在当前帧结束后仅移除该结果页
  void _invalidateAndDismissActiveResultRoute() {
    final route = _activeResultRoute;
    final navigator = _activeResultNavigator;
    final invalidated = _activeResultInvalidated;
    _activeResultRoute = null;
    _activeResultNavigator = null;
    _activeResultInvalidated = null;

    if (invalidated != null && !invalidated.value) {
      invalidated.value = true;
    }
    if (route == null || navigator == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (navigator.mounted && route.isActive) {
        navigator.removeRoute(route);
      }
    });
  }

  /// 在当前帧结束后清理演出状态，演出已结束时定位到圣殿卡片
  ///
  /// [expectedSequence] 期望解除动效锁的结算序号
  void _deferFinishSettlementAnimation({required int expectedSequence}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _hasActiveResultRoute ||
          _controller.settlementSequence != expectedSequence) {
        return;
      }
      if (_controller.isAnimatingSettlement) {
        _controller.finishSettlementAnimation();
      } else {
        _scrollToTopForUpdatedCard(expectedSequence: expectedSequence);
      }
    });
  }

  /// 在当前帧结束后滚回顶部显示更新后的圣殿卡片
  ///
  /// [expectedSequence] 待定位的结算序号
  void _scheduleScrollToTop({required int expectedSequence}) {
    if (expectedSequence <= 0 ||
        _lastPositionedSettlementSequence == expectedSequence) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToTopForUpdatedCard(expectedSequence: expectedSequence);
    });
  }

  /// 同一次结算首次定位时，将圣殿卡片滚入可视区，系统减少动效时立即定位
  ///
  /// [expectedSequence] 期望定位的结算序号
  void _scrollToTopForUpdatedCard({required int expectedSequence}) {
    if (!mounted ||
        _hasActiveResultRoute ||
        _lastPositionedSettlementSequence == expectedSequence ||
        !_scrollController.hasClients ||
        _controller.sessionInvalidated ||
        _controller.isAnimatingSettlement ||
        _controller.settlementSequence != expectedSequence) {
      return;
    }
    _lastPositionedSettlementSequence = expectedSequence;
    if (_scrollController.offset <= 1) {
      return;
    }
    if (_reduceMotion) {
      _scrollController.jumpTo(0);
      return;
    }
    unawaited(
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
    );
  }
}
