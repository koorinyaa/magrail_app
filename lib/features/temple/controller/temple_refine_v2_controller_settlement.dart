part of 'temple_refine_v2_controller.dart';

/// 圣殿精炼 v2 结算提交与结果同步扩展
extension TempleRefineV2ControllerSettlement on TempleRefineV2Controller {
  /// 核对授权会话、提交凭证和模式后发起一次精炼结算
  ///
  /// [mode] 用户确认时的精炼模式
  /// [quote] 用户确认时的精炼提交凭证
  /// [acceptLegacyRisk] 用户是否已确认继承等级的首次精炼风险
  /// [shouldAnimate] 本次是否播放结算动画，已考虑系统减少动态效果设置
  Future<TempleRefineSubmitFeedback> submitConfirmed({
    required TempleRefineMode mode,
    required String quote,
    required bool acceptLegacyRisk,
    required bool shouldAnimate,
  }) async {
    final generation = _sessionGeneration;
    if (generation == null || sessionInvalidated) {
      _sessionInvalidated = true;
      _notifyIfActive();
      return const TempleRefineSubmitFeedback(
        isError: true,
        message: '授权状态已变更，请关闭后重新打开',
      );
    }

    final currentPanel = _panel;
    if (currentPanel == null ||
        currentPanel.quote != quote ||
        _selectedMode != mode) {
      return const TempleRefineSubmitFeedback(
        isError: true,
        message: '精炼状态或模式已变更，请重新确认',
      );
    }
    if (currentPanel.legacy && !acceptLegacyRisk) {
      return const TempleRefineSubmitFeedback(
        isError: true,
        message: '请先明确确认旧继承等级风险',
      );
    }
    final disabledReason = submitDisabledReason;
    if (disabledReason != null) {
      return TempleRefineSubmitFeedback(isError: true, message: disabledReason);
    }

    final tracker = TempleRefineSubmissionTracker.instance;
    if (!tracker.tryStartSubmission(generation, _data.characterId)) {
      return const TempleRefineSubmitFeedback(
        isError: true,
        message: '已有精炼请求正在处理，请勿重复提交',
      );
    }

    final submissionVersion = tracker.sessionSubmissionVersion(generation);
    _ownsInFlightSubmission = true;
    // 提交前取消尚未完成的面板查询，避免旧响应覆盖结算结果
    _panelRequestSerial += 1;
    _activeGetCancelToken?.cancel('submitting');
    _isLoadingPanel = false;
    _isRefreshing = false;
    _panelError = null;
    _lastSettledLevelDelta = null;
    _notifyIfActive();

    try {
      final settlement = await _actionContext.magicRepository.submitRefineV2(
        characterId: _data.characterId,
        mode: mode,
        quote: quote,
        acceptLegacyRisk: currentPanel.legacy ? acceptLegacyRisk : false,
        sessionGeneration: generation,
        expectedUserId: _ownerUserId,
        expectedTempleId: _data.templeId,
      );

      // 即使结算返回时用户已切换会话，也不得将旧会话结果应用到新账号
      if (!_actionContext.userRepository.isCurrentUserSessionGenerationCurrent(
        generation,
      )) {
        tracker.finishSubmission(generation, _data.characterId);
        _sessionInvalidated = true;
        _notifyIfActive();
        return const TempleRefineSubmitFeedback(
          isError: true,
          message: '授权状态已变更，未应用旧账号结果',
        );
      }

      // 单次结算可直接更新余额，并发结算的响应只更新各自的圣殿
      _ownerUserId ??= settlement.record.userId;
      _applySettledPanel(settlement: settlement, shouldAnimate: shouldAnimate);
      _observedTempleMutationVersion = tracker.finishSubmission(
        generation,
        _data.characterId,
        didMutateTemple: true,
      );
      final publishBalance =
          tracker.canReadPanelBalance(generation) &&
          tracker.sessionSubmissionVersion(generation) == submissionVersion;
      if (publishBalance) {
        _confirmedPanelBalance = settlement.panel.balance;
        _panelBalanceRevision =
            _actionContext.userRepository.balanceSyncRevision;
      }
      unawaited(
        _syncBalanceAndOuterStateSafely(
          settlement.panel,
          generation: generation,
          ownerUserId: settlement.record.userId,
          syncBalance: publishBalance,
        ),
      );
      _notifyIfActive();
      return const TempleRefineSubmitFeedback(isError: false);
    } on ApiException catch (error) {
      return _handleSubmitApiError(error: error, generation: generation);
    } on TempleRefineBusinessException catch (error) {
      return _handleSubmitFailure(
        generation: generation,
        message: error.message,
      );
    } on TempleRefineProtocolException catch (error) {
      return _handleSubmitFailure(
        generation: generation,
        message: error.message,
      );
    } catch (error) {
      return _handleSubmitFailure(
        generation: generation,
        message: resolveUserErrorMessage(error, fallback: '精炼提交失败，请刷新精炼状态'),
      );
    } finally {
      _ownsInFlightSubmission = false;
      unawaited(
        tracker.refreshSharedBalance(generation, _actionContext.userRepository),
      );
    }
  }

  /// 按授权会话变更、授权过期或其他提交错误更新页面状态
  ///
  /// [error] 捕获到的 API 异常
  /// [generation] 绑定授权状态编号
  TempleRefineSubmitFeedback _handleSubmitApiError({
    required ApiException error,
    required int generation,
  }) {
    final tracker = TempleRefineSubmissionTracker.instance;
    if (error.kind == ApiExceptionKind.sessionChanged ||
        !_actionContext.userRepository.isCurrentUserSessionGenerationCurrent(
          generation,
        )) {
      tracker.finishSubmission(generation, _data.characterId);
      _sessionInvalidated = true;
      _notifyIfActive();
      return const TempleRefineSubmitFeedback(
        isError: true,
        message: '授权状态已变更，请关闭后重新打开',
      );
    }

    final statusCode = error.statusCode;
    if (statusCode == 401 || statusCode == 403) {
      _authExpired = true;
      _quoteRequiresRefresh = true;
      tracker.finishSubmission(generation, _data.characterId);
      _notifyIfActive();
      return const TempleRefineSubmitFeedback(
        isError: true,
        message: '授权已过期，请重新授权',
      );
    }

    return _handleSubmitFailure(generation: generation, message: error.message);
  }

  /// 提交失败时释放请求锁，面板手动刷新成功后才能再次提交
  ///
  /// [generation] 绑定授权状态编号
  /// [message] 展示给用户的错误说明
  TempleRefineSubmitFeedback _handleSubmitFailure({
    required int generation,
    required String message,
  }) {
    final tracker = TempleRefineSubmissionTracker.instance;
    if (!_actionContext.userRepository.isCurrentUserSessionGenerationCurrent(
      generation,
    )) {
      tracker.finishSubmission(generation, _data.characterId);
      _sessionInvalidated = true;
      _notifyIfActive();
      return const TempleRefineSubmitFeedback(
        isError: true,
        message: '授权状态已变更，请关闭后重新打开',
      );
    }

    // 将面板标为待刷新，保留错误提示，避免在结算结果不明时重复扣费
    _quoteRequiresRefresh = true;
    _panelError = message;
    _observedTempleMutationVersion = tracker.finishSubmission(
      generation,
      _data.characterId,
      didMutateTemple: true,
    );
    _notifyIfActive();
    return TempleRefineSubmitFeedback(isError: true, message: message);
  }

  /// 应用结算成功后的完整面板与最新记录
  ///
  /// [settlement] 服务端返回的结算结果
  /// [shouldAnimate] 是否播放本次结算动画
  void _applySettledPanel({
    required TempleRefineSettlement settlement,
    required bool shouldAnimate,
  }) {
    if (_isDisposed) {
      return;
    }
    _applyLoadedPanel(settlement.panel, replaceHistory: false);
    _lastSettlement = settlement;
    _settlementSequence += 1;
    _lastSettledLevelDelta =
        settlement.record.finalLevel - settlement.record.previousLevel;
    _isAnimatingSettlement = shouldAnimate && _animationEnabled;
    _quoteRequiresRefresh = false;
    _panelError = null;
    _authExpired = false;
    // 崩坏归零后将默认选中的模式切回普通
    if (settlement.record.outcome == TempleRefineOutcome.collapse) {
      _selectedMode = TempleRefineMode.normal;
    }
    _notifyIfActive();
  }

  /// 按本次请求的校验结果更新共享余额，并请求刷新入口圣殿卡片
  ///
  /// [settledPanel] 最新面板数据
  /// [generation] 本次操作绑定的授权状态编号
  /// [ownerUserId] 结算记录校验通过的账户用户 ID
  /// [syncBalance] 是否用面板余额更新当前账户的共享余额
  Future<void> _syncBalanceAndOuterStateSafely(
    TempleRefinePanel settledPanel, {
    required int generation,
    required int ownerUserId,
    required bool syncBalance,
  }) async {
    if (syncBalance && ownerUserId > 0) {
      try {
        await _actionContext.userRepository.syncCurrentUserBalance(
          balance: settledPanel.balance,
          sessionGeneration: generation,
          userId: ownerUserId,
        );
      } catch (_) {
        // 余额同步失败不覆盖已生效的结算结果
      }
    }
    // 余额写入异步完成后再次确认会话未变更，避免旧会话回调刷新新账号页面
    if (!_actionContext.userRepository.isCurrentUserSessionGenerationCurrent(
      generation,
    )) {
      return;
    }
    try {
      await _actionContext.onActionCompleted?.call();
    } catch (_) {
      // 外层页面资产刷新失败不把已结算操作显示为失败
    }
  }
}
