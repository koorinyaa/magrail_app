part of 'temple_asset_refine_sheet.dart';

/// 处理精炼确认、结算、刷新和结果展示
extension _TempleAssetRefinePageActions on _TempleAssetRefinePageState {
  /// 当精炼面板、模式或授权会话变化时，使当前确认弹窗失效
  void _syncConfirmationContext() {
    final panel = _controller.panel;
    final quote = panel?.quote;
    final legacy = panel?.legacy;
    final mode = _controller.selectedMode;
    final refreshing = _controller.isRefreshing;
    final invalidated = _controller.sessionInvalidated;

    final panelReplaced = !identical(panel, _lastObservedPanel);
    final refreshStarted = refreshing && !_lastObservedRefreshing;
    final sessionChanged = invalidated != _lastObservedSessionInvalidated;
    final riskContextChanged =
        panelReplaced ||
        quote != _lastObservedQuote ||
        legacy != _lastObservedLegacy ||
        mode != _lastObservedMode ||
        refreshStarted ||
        sessionChanged;

    _lastObservedPanel = panel;
    _lastObservedQuote = quote;
    _lastObservedLegacy = legacy;
    _lastObservedMode = mode;
    _lastObservedRefreshing = refreshing;
    _lastObservedSessionInvalidated = invalidated;

    if (riskContextChanged) {
      _clearConfirmationState();
    }
  }

  /// 使已打开的确认弹窗失效并推进确认版本号
  ///
  /// [triggerRebuild] 是否同时触发页面重建
  void _clearConfirmationState({bool triggerRebuild = false}) {
    _confirmVersion += 1;
    _invalidateActiveConfirmDialog();
    if (triggerRebuild) {
      _updateState(() {});
    }
  }

  /// 重新读取精炼状态，并在刷新前关闭已失效的确认弹窗
  Future<void> _handleRefresh() async {
    _clearConfirmationState(triggerRebuild: true);
    final feedback = await _controller.refreshPanel();
    if (!mounted || feedback == null) {
      return;
    }
    _showFeedback(feedback);
  }

  /// 切换并保存精炼动画偏好
  Future<void> _handleToggleAnimation() async {
    final nextValue = !_controller.animationEnabled;
    final error = await _controller.setAnimationEnabled(nextValue);
    if (!mounted) {
      return;
    }
    if (error != null) {
      AppToast.error(context, text: error);
      return;
    }
    if (_reduceMotion) {
      AppToast.info(
        context,
        text: nextValue ? '已保存开启精炼动画，当前系统减少动效仍按无动画显示' : '已切换为无动画模式',
      );
      return;
    }
    AppToast.info(context, text: nextValue ? '已开启精炼动画' : '已切换为无动画模式');
  }

  /// 核对精炼条件，按风险决定是否先确认，再提交一次精炼
  /// 结算后按动画设置显示全屏结果或底部提示
  ///
  /// [expectedConfirmVersion] 底栏构建时捕获的确认状态版本号
  /// [expectedPanel] 底栏构建时捕获的精炼面板快照，可为空
  /// [expectedMode] 底栏构建时捕获的精炼模式
  Future<void> _handleSubmit({
    required int expectedConfirmVersion,
    required TempleRefinePanel? expectedPanel,
    required TempleRefineMode expectedMode,
  }) async {
    if (_isHandlingSubmit || _hasActiveResultRoute) {
      return;
    }
    if (!_isSubmissionSnapshotValid(
      expectedConfirmVersion: expectedConfirmVersion,
      expectedPanel: expectedPanel,
      expectedMode: expectedMode,
    )) {
      return;
    }
    if (_controller.sessionInvalidated || !_controller.isSessionCurrent) {
      _skippedConfirmModes.clear();
      _clearConfirmationState(triggerRebuild: true);
      AppToast.error(context, text: '授权状态已变更，请关闭后重新打开');
      return;
    }
    if (!_controller.canSubmit) {
      _clearConfirmationState(triggerRebuild: true);
      final reason = _controller.submitDisabledReason;
      if (reason != null) {
        AppToast.error(context, text: reason);
      }
      return;
    }

    final capturedPanel = expectedPanel!;
    final option = _controller.currentOption;
    if (option == null || option.mode != expectedMode) {
      _clearConfirmationState(triggerRebuild: true);
      return;
    }

    final capturedQuote = capturedPanel.quote;
    final capturedMode = expectedMode;
    final capturedLegacy = capturedPanel.legacy;

    // 先锁定页面按钮，防止确认弹窗打开前再次触发提交
    _updateState(() {
      _isHandlingSubmit = true;
    });

    try {
      final needsConfirm = needsTempleRefineConfirm(
        panel: capturedPanel,
        mode: capturedMode,
        skippedModes: _skippedConfirmModes,
      );
      if (needsConfirm) {
        final dialogInvalidated = ValueNotifier<bool>(false);
        _activeConfirmDialogInvalidated = dialogInvalidated;
        late final TempleRefineConfirmDecision decision;
        try {
          decision = await showTempleRefineRiskDialog(
            context,
            characterName: widget.data.characterName,
            characterId: widget.data.characterId,
            panel: capturedPanel,
            option: option,
            invalidatedListenable: dialogInvalidated,
          );
        } finally {
          if (identical(_activeConfirmDialogInvalidated, dialogInvalidated)) {
            _activeConfirmDialogInvalidated = null;
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            dialogInvalidated.dispose();
          });
        }
        if (!mounted || decision == TempleRefineConfirmDecision.cancelled) {
          return;
        }
        if (_controller.sessionInvalidated || !_controller.isSessionCurrent) {
          _skippedConfirmModes.clear();
          AppToast.error(context, text: '授权状态已变更，请关闭后重新打开');
          return;
        }
        if (!_isSubmissionSnapshotValid(
          expectedConfirmVersion: expectedConfirmVersion,
          expectedPanel: capturedPanel,
          expectedMode: capturedMode,
        )) {
          AppToast.error(context, text: '精炼状态或模式已变更，请重新确认');
          return;
        }
        if (!_controller.canSubmit) {
          final reason = _controller.submitDisabledReason;
          if (reason != null) {
            AppToast.error(context, text: reason);
          }
          return;
        }
        if (decision == TempleRefineConfirmDecision.confirmAndSkipMode) {
          _skippedConfirmModes.add(capturedMode);
        }
      }

      final sequenceBeforeSubmit = _controller.settlementSequence;
      final shouldAnimate = !_noAnimationMode;
      _clearConfirmationState();

      final feedback = await _controller.submitConfirmed(
        mode: capturedMode,
        quote: capturedQuote,
        acceptLegacyRisk: capturedLegacy,
        shouldAnimate: shouldAnimate,
      );
      if (!mounted) {
        return;
      }

      final afterSequence = _controller.settlementSequence;
      final afterSettlement = _controller.lastSettlement;
      final didSettleNow =
          !feedback.isError &&
          !_controller.sessionInvalidated &&
          _controller.isSessionCurrent &&
          afterSettlement != null &&
          afterSequence > sequenceBeforeSubmit;

      if (!didSettleNow) {
        if (_controller.isAnimatingSettlement) {
          _controller.finishSettlementAnimation();
        }
        _showFeedback(feedback);
        return;
      }

      final pageRoute = ModalRoute.of(context);
      final initialAnimate =
          !_noAnimationMode &&
          shouldAnimate &&
          _controller.isAnimatingSettlement;
      if (!initialAnimate) {
        if (_controller.isAnimatingSettlement) {
          _controller.finishSettlementAnimation();
        }
        if (pageRoute?.isActive == true) {
          _scheduleScrollToTop(expectedSequence: afterSequence);
          AppToast.info(
            context,
            text: afterSettlement.record.outcome.settlementLabel,
          );
        }
        return;
      }

      if (pageRoute == null || !pageRoute.isActive || !pageRoute.isCurrent) {
        // 页面被抽屉覆盖或正在退出时，保留当前显示的路由
        _controller.finishSettlementAnimation();
        _showFeedback(feedback);
        return;
      }
      await _presentSettlementResultRoute(
        settlement: afterSettlement,
        sequence: afterSequence,
      );
      if (mounted) {
        _showFeedback(feedback);
      }
    } finally {
      _isHandlingSubmit = false;
      if (mounted) {
        if (!_hasActiveResultRoute && _controller.isAnimatingSettlement) {
          _controller.finishSettlementAnimation();
        }
        _updateState(() {});
      }
    }
  }

  /// 核对确认时记录的面板、模式和版本是否仍有效
  ///
  /// [expectedConfirmVersion] 捕获的确认状态版本号
  /// [expectedPanel] 捕获的精炼面板快照，可为空
  /// [expectedMode] 捕获的精炼模式
  bool _isSubmissionSnapshotValid({
    required int expectedConfirmVersion,
    required TempleRefinePanel? expectedPanel,
    required TempleRefineMode expectedMode,
  }) {
    final latestPanel = _controller.panel;
    return expectedConfirmVersion == _confirmVersion &&
        expectedPanel != null &&
        identical(latestPanel, expectedPanel) &&
        latestPanel?.quote == expectedPanel.quote &&
        latestPanel?.legacy == expectedPanel.legacy &&
        _controller.selectedMode == expectedMode &&
        _controller.currentOption?.mode == expectedMode;
  }

  /// 在根导航器打开全屏结果页，关闭后恢复精炼页面的操作状态
  ///
  /// [settlement] 服务端返回的本次结算结果
  /// [sequence] 本次结算序号
  Future<void> _presentSettlementResultRoute({
    required TempleRefineSettlement settlement,
    required int sequence,
  }) async {
    if (_controller.sessionInvalidated || !_controller.isSessionCurrent) {
      return;
    }
    final navigator = Navigator.of(context, rootNavigator: true);
    final invalidated = ValueNotifier<bool>(false);
    final route = buildTempleRefineSettlementRoute(
      characterName: widget.data.characterName,
      cover: widget.data.cover,
      settlement: settlement,
      settlementSequence: sequence,
      invalidatedListenable: invalidated,
    );
    // 等结果页和它的覆盖层卸载后再释放通知源，使子组件仍可移除监听
    unawaited(route.completed.whenComplete(invalidated.dispose));

    _updateState(() {
      _activeResultRoute = route;
      _activeResultNavigator = navigator;
      _activeResultInvalidated = invalidated;
    });

    try {
      await navigator.push<void>(route);
    } finally {
      if (identical(_activeResultRoute, route)) {
        _activeResultRoute = null;
        _activeResultNavigator = null;
        _activeResultInvalidated = null;
      }
      if (mounted) {
        if (_controller.isAnimatingSettlement) {
          _controller.finishSettlementAnimation();
        }
        if (!_controller.sessionInvalidated &&
            _controller.settlementSequence == sequence) {
          _scheduleScrollToTop(expectedSequence: sequence);
        }
        _updateState(() {});
      }
    }
  }

  /// 打开重新授权页面，授权成功或会话变化时退出精炼并刷新外层资产
  Future<void> _handleReauthorize() async {
    if (_isOpeningAuthPage || !mounted) {
      return;
    }
    final actionContext = widget.data.actionContext;
    if (actionContext == null) {
      return;
    }
    final navigator = Navigator.of(context);
    final pageRoute = ModalRoute.of(context);
    _updateState(() {
      _isOpeningAuthPage = true;
    });

    try {
      final bool? authResult;
      try {
        authResult = await navigator.push<bool>(
          MaterialPageRoute<bool>(
            builder: (_) => TinygrailAuthPage(
              authRepository: actionContext.userRepository.authRepository,
              preferences: actionContext.userRepository.preferences,
              onAuthenticated: () async {
                try {
                  await actionContext.userRepository.fetchUserAssets();
                } catch (_) {
                  // 资料刷新失败不阻断授权完成返回
                }
              },
            ),
          ),
        );
      } catch (_) {
        if (mounted) {
          AppToast.error(context, text: '无法打开授权页面，请稍后重试');
        }
        return;
      }
      if (!mounted) {
        return;
      }

      // 授权页取消后也要检查会话，变化时丢弃原会话的精炼状态
      final sessionChanged =
          _controller.sessionInvalidated || !_controller.isSessionCurrent;
      if (authResult == true || sessionChanged) {
        _skippedConfirmModes.clear();
        _clearConfirmationState();
        unawaited(_refreshOuterAssetsSafely(actionContext));
        if (navigator.mounted && pageRoute != null && pageRoute.isActive) {
          if (pageRoute.isCurrent) {
            navigator.pop();
          } else {
            navigator.removeRoute(pageRoute);
          }
        }
      }
    } finally {
      _isOpeningAuthPage = false;
      if (mounted) {
        _updateState(() {});
      }
    }
  }

  /// 尝试刷新外层圣殿卡片，刷新失败时保留已完成的授权结果
  ///
  /// [actionContext] 圣殿资产卡片操作上下文
  Future<void> _refreshOuterAssetsSafely(
    TempleAssetCardActionContext actionContext,
  ) async {
    try {
      await actionContext.onActionCompleted?.call();
    } catch (_) {
      // 外层页面刷新失败不影响已完成的重新授权流程
    }
  }

  /// 打开精炼记录二级抽屉
  void _openHistorySheet() {
    unawaited(
      showTempleRefineHistorySheet(
        context,
        controller: _controller,
        subtitle: _subtitle,
        onReauthorize: () => unawaited(_handleReauthorize()),
      ),
    );
  }

  /// 打开精炼规则二级抽屉
  void _openRulesSheet() {
    unawaited(showTempleRefineRulesSheet(context, subtitle: _subtitle));
  }

  /// 展示轻提示反馈
  ///
  /// [feedback] 操作反馈结果
  void _showFeedback(TempleRefineSubmitFeedback feedback) {
    final message = feedback.message?.trim();
    if (message == null || message.isEmpty) {
      return;
    }
    if (feedback.isError) {
      AppToast.error(context, text: message);
    } else {
      AppToast.info(context, text: message);
    }
  }
}
