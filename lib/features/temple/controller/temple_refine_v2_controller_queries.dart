part of 'temple_refine_v2_controller.dart';

/// 精炼面板查询与历史记录分页
extension TempleRefineV2ControllerQueries on TempleRefineV2Controller {
  /// 手动更新当前精炼面板与提交凭证
  Future<TempleRefineSubmitFeedback?> refreshPanel() async {
    if (sessionInvalidated) {
      return const TempleRefineSubmitFeedback(
        isError: true,
        message: '授权状态已变更，请关闭后重新打开',
      );
    }
    if (_isRefreshing || isSubmitting) {
      return null;
    }

    final errorMessage = await _loadPanel(
      isInitialLoad: _panel == null,
      syncOuterState: true,
    );
    if (errorMessage != null) {
      return TempleRefineSubmitFeedback(isError: true, message: errorMessage);
    }
    return null;
  }

  /// 以已加载的最旧记录 ID 为起点，查询更早的精炼记录
  Future<void> loadMoreHistory() async {
    final generation = _sessionGeneration;
    final currentPanel = _panel;
    if (generation == null ||
        sessionInvalidated ||
        _isLoadingMoreHistory ||
        !_hasMoreHistory ||
        currentPanel == null ||
        _history.isEmpty) {
      return;
    }
    if (_history.length >= currentPanel.attempts) {
      _hasMoreHistory = false;
      _notifyIfActive();
      return;
    }

    final beforeId = _history.last.id;
    if (beforeId <= 0) {
      _hasMoreHistory = false;
      _notifyIfActive();
      return;
    }

    final historyEpoch = _historyEpoch;
    _historyCancelToken?.cancel('replaced');
    final cancelToken = CancelToken();
    _historyCancelToken = cancelToken;
    _isLoadingMoreHistory = true;
    _historyError = null;
    _notifyIfActive();

    try {
      final page = await _actionContext.magicRepository.fetchRefineV2History(
        characterId: _data.characterId,
        beforeId: beforeId,
        sessionGeneration: generation,
        cancelToken: cancelToken,
      );
      if (_isDisposed ||
          cancelToken.isCancelled ||
          historyEpoch != _historyEpoch ||
          !isSessionCurrent) {
        if (!isSessionCurrent) {
          _sessionInvalidated = true;
        }
        return;
      }

      if (page.isEmpty) {
        _hasMoreHistory = false;
        return;
      }

      var smallestPageId = page.first.id;
      final existingIds = <int>{for (final item in _history) item.id};
      final added = <TempleRefineRecord>[];
      for (final item in page) {
        if (item.id < smallestPageId) {
          smallestPageId = item.id;
        }
        if (item.id < beforeId && existingIds.add(item.id)) {
          added.add(item);
        }
      }

      // 空页、游标未前进或已达到总次数时停止继续翻页
      if (added.isEmpty || smallestPageId >= beforeId) {
        _hasMoreHistory = false;
        return;
      }

      final merged = <TempleRefineRecord>[..._history, ...added]
        ..sort((a, b) => b.id.compareTo(a.id));
      _history = List<TempleRefineRecord>.unmodifiable(merged);
      final latestAttempts = _panel?.attempts ?? currentPanel.attempts;
      if (_history.length >= latestAttempts) {
        _hasMoreHistory = false;
      }
    } on ApiException catch (error) {
      if (_isDisposed ||
          cancelToken.isCancelled ||
          historyEpoch != _historyEpoch ||
          error.kind == ApiExceptionKind.cancel) {
        return;
      }
      if (error.kind == ApiExceptionKind.sessionChanged) {
        _sessionInvalidated = true;
      } else if (error.statusCode == 401 || error.statusCode == 403) {
        _authExpired = true;
        _historyError = '授权已过期，请重新授权';
      } else {
        _historyError = error.message;
      }
    } catch (error) {
      if (_isDisposed ||
          cancelToken.isCancelled ||
          historyEpoch != _historyEpoch) {
        return;
      }
      _historyError = resolveUserErrorMessage(error, fallback: '加载更多精炼记录失败');
    } finally {
      if (!_isDisposed && historyEpoch == _historyEpoch) {
        _isLoadingMoreHistory = false;
        _notifyIfActive();
      }
    }
  }

  /// 读取精炼面板，手动刷新时可同步共享余额与入口圣殿卡片
  ///
  /// [isInitialLoad] 是否为首屏加载
  /// [syncOuterState] 是否刷新入口卡片并在余额未被其他请求更新时同步余额
  Future<String?> _loadPanel({
    required bool isInitialLoad,
    bool syncOuterState = false,
  }) async {
    final generation = _sessionGeneration;
    if (generation == null || sessionInvalidated) {
      _sessionInvalidated = true;
      _isLoadingPanel = false;
      _isRefreshing = false;
      _notifyIfActive();
      return '授权状态已变更，请关闭后重新打开';
    }

    final tracker = TempleRefineSubmissionTracker.instance;
    final startedTempleVersion = tracker.templeMutationVersion(
      generation,
      _data.characterId,
    );
    final startedSessionVersion = tracker.sessionSubmissionVersion(generation);
    final readBalance = tracker.canReadPanelBalance(generation);
    final userRepository = _actionContext.userRepository;
    final startedBalanceRevision = userRepository.balanceSyncRevision;
    final requestSerial = ++_panelRequestSerial;
    _activeGetCancelToken?.cancel('replaced');
    final cancelToken = CancelToken();
    _activeGetCancelToken = cancelToken;

    if (isInitialLoad) {
      _isLoadingPanel = true;
    } else {
      _isRefreshing = true;
    }
    _panelError = null;
    _notifyIfActive();

    try {
      final fetched = await _actionContext.magicRepository.fetchRefineV2Panel(
        characterId: _data.characterId,
        sessionGeneration: generation,
        cancelToken: cancelToken,
      );
      if (_isDisposed ||
          cancelToken.isCancelled ||
          requestSerial != _panelRequestSerial) {
        return null;
      }
      if (!isSessionCurrent) {
        _sessionInvalidated = true;
        return '授权状态已变更，请关闭后重新打开';
      }

      final latestTempleVersion = tracker.templeMutationVersion(
        generation,
        _data.characterId,
      );
      final templeMutatedDuringGet =
          isSubmitting || latestTempleVersion != startedTempleVersion;
      final canApplyBalance =
          readBalance &&
          !templeMutatedDuringGet &&
          tracker.canReadPanelBalance(generation) &&
          tracker.sessionSubmissionVersion(generation) == startedSessionVersion;
      final ownerUserId = _resolvePanelOwnerUserId(fetched);
      if (ownerUserId > 0) {
        _ownerUserId ??= ownerUserId;
      }
      if (canApplyBalance) {
        _confirmedPanelBalance = fetched.balance;
        _panelBalanceRevision = startedBalanceRevision;
      }

      _applyLoadedPanel(fetched, replaceHistory: true);
      _panelError = null;
      _authExpired = false;
      // 同一角色结算中或状态已变更时，查询结果不能作为提交凭证
      _quoteRequiresRefresh = templeMutatedDuringGet;
      _observedTempleMutationVersion = latestTempleVersion;
      if (syncOuterState && !templeMutatedDuringGet) {
        unawaited(
          _syncBalanceAndOuterStateSafely(
            fetched,
            generation: generation,
            ownerUserId: ownerUserId,
            syncBalance:
                canApplyBalance &&
                userRepository.balanceSyncRevision == startedBalanceRevision,
          ),
        );
      }
      return null;
    } on ApiException catch (error) {
      if (_isDisposed ||
          cancelToken.isCancelled ||
          requestSerial != _panelRequestSerial ||
          error.kind == ApiExceptionKind.cancel) {
        return null;
      }
      if (error.kind == ApiExceptionKind.sessionChanged) {
        _sessionInvalidated = true;
        return '授权状态已变更，请关闭后重新打开';
      }
      if (error.statusCode == 401 || error.statusCode == 403) {
        _authExpired = true;
      }
      _panelError = error.message;
      return error.message;
    } on TempleRefineBusinessException catch (error) {
      if (_isDisposed ||
          cancelToken.isCancelled ||
          requestSerial != _panelRequestSerial) {
        return null;
      }
      _panelError = error.message;
      return error.message;
    } catch (error) {
      if (_isDisposed ||
          cancelToken.isCancelled ||
          requestSerial != _panelRequestSerial) {
        return null;
      }
      final message = resolveUserErrorMessage(error, fallback: '获取精炼面板失败');
      _panelError = message;
      return message;
    } finally {
      if (!_isDisposed && requestSerial == _panelRequestSerial) {
        _isLoadingPanel = false;
        _isRefreshing = false;
        _notifyIfActive();
      }
    }
  }

  /// 将最新面板写入本地状态并按 ID 去重合并历史记录
  ///
  /// [nextPanel] 最新面板数据
  /// [replaceHistory] 是否以面板自带记录作为新一轮分页起点
  void _applyLoadedPanel(
    TempleRefinePanel nextPanel, {
    required bool replaceHistory,
  }) {
    _panel = nextPanel;
    _historyError = null;
    if (replaceHistory) {
      _historyEpoch += 1;
      _historyCancelToken?.cancel('panel_replaced');
      _isLoadingMoreHistory = false;
      // 重新读取面板时清除上次结算的等级差值
      _lastSettledLevelDelta = null;
    }

    final byId = <int, TempleRefineRecord>{};
    if (!replaceHistory) {
      for (final item in _history) {
        byId[item.id] = item;
      }
    }
    for (final item in nextPanel.history) {
      byId[item.id] = item;
    }
    final merged = byId.values.toList()..sort((a, b) => b.id.compareTo(a.id));
    _history = List<TempleRefineRecord>.unmodifiable(merged);
    _hasMoreHistory =
        nextPanel.attempts > _history.length && _history.isNotEmpty;
  }

  /// 读取余额所属用户 ID，优先使用已确认的账号 ID，其次取当前圣殿的历史记录
  ///
  /// [panel] 最新读取的精炼面板快照
  int _resolvePanelOwnerUserId(TempleRefinePanel panel) {
    final existing = _ownerUserId;
    if (existing != null && existing > 0) {
      return existing;
    }
    final expectedTempleId = _data.templeId;
    for (final record in panel.history) {
      if (record.characterId != _data.characterId || record.userId <= 0) {
        continue;
      }
      if (expectedTempleId != null &&
          expectedTempleId > 0 &&
          record.templeId > 0 &&
          record.templeId != expectedTempleId) {
        continue;
      }
      return record.userId;
    }
    return 0;
  }
}
