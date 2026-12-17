import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/network/api_exception.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/user_error_message.dart';
import 'package:magrail_app/features/temple/controller/temple_refine_submission_tracker.dart';
import 'package:magrail_app/features/temple/model/temple_asset_card_data.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';

export 'temple_refine_submission_tracker.dart';

part 'temple_refine_v2_controller_queries.dart';
part 'temple_refine_v2_controller_settlement.dart';

/// 圣殿精炼页面状态控制器
class TempleRefineV2Controller extends ChangeNotifier {
  /// 创建圣殿精炼页面状态控制器
  ///
  /// [data] 入口圣殿卡片数据，须包含精炼操作上下文
  TempleRefineV2Controller({required TempleAssetCardData data})
    : _data = data,
      _actionContext = data.actionContext!,
      _sessionGeneration = data.actionContext!.userRepository
          .captureCurrentUserSessionGeneration(),
      _animationEnabled = data
          .actionContext!
          .userRepository
          .preferences
          .templeRefineAnimationEnabled {
    _initializeOwnerAndSession();
    _actionContext.userRepository.currentUserSessionChanges.addListener(
      _handleSessionChanged,
    );
    _actionContext.userRepository.addListener(_notifyIfActive);
    TempleRefineSubmissionTracker.instance.addListener(_handleTrackerChanged);
  }

  final TempleAssetCardData _data;
  final TempleAssetCardActionContext _actionContext;
  final int? _sessionGeneration;
  CancelToken? _activeGetCancelToken;
  CancelToken? _historyCancelToken;
  // 面板请求序号用于忽略旧响应，历史版本在分页起点变化时更新
  int _panelRequestSerial = 0;
  int _historyEpoch = 0;
  int? _ownerUserId;

  TempleRefinePanel? _panel;
  // 记录最后确认的面板余额及其版本，用于与账户共享余额比较
  double? _confirmedPanelBalance;
  int _panelBalanceRevision = 0;
  TempleRefineMode _selectedMode = TempleRefineMode.normal;
  List<TempleRefineRecord> _history = const <TempleRefineRecord>[];
  bool _hasMoreHistory = false;
  bool _isLoadingPanel = true;
  bool _isRefreshing = false;
  bool _isLoadingMoreHistory = false;
  bool _authExpired = false;
  bool _sessionInvalidated = false;
  // 提交失败或同一圣殿已变更时，要求重新读取提交凭证
  bool _quoteRequiresRefresh = false;
  bool _isAnimatingSettlement = false;
  bool _animationEnabled;
  bool _isDisposed = false;
  bool _ownsInFlightSubmission = false;
  bool _observedInFlight = false;
  int _observedTempleMutationVersion = 0;
  String? _panelError;
  String? _historyError;
  TempleRefineSettlement? _lastSettlement;
  int _settlementSequence = 0;
  int? _lastSettledLevelDelta;

  /// 打开精炼页时的圣殿卡片数据
  TempleAssetCardData get data => _data;

  /// 当前最新精炼面板数据，尚未加载成功时为空
  TempleRefinePanel? get panel => _panel;

  /// 用最近确认的账户余额展示并校验费用，余额尚未确认时为空
  double? get balance {
    final shared = _actionContext.userRepository.currentSessionSyncedBalance;
    if (shared != null &&
        shared.generation == _sessionGeneration &&
        shared.userId == _ownerUserId &&
        (_confirmedPanelBalance == null ||
            shared.revision > _panelBalanceRevision)) {
      return shared.balance;
    }
    return _confirmedPanelBalance;
  }

  /// 当前选中的精炼模式
  TempleRefineMode get selectedMode => _selectedMode;

  /// 当前已加载且按 ID 降序去重后的历史记录
  List<TempleRefineRecord> get history => _history;

  /// 是否仍有更早的历史记录可加载
  bool get hasMoreHistory => _hasMoreHistory;

  /// 是否正在首次加载精炼面板
  bool get isLoadingPanel => _isLoadingPanel;

  /// 是否正在刷新已加载的精炼面板
  bool get isRefreshing => _isRefreshing;

  /// 是否正在加载更早历史记录
  bool get isLoadingMoreHistory => _isLoadingMoreHistory;

  /// 当前是否明确收到未授权错误
  bool get authExpired => _authExpired;

  /// 打开面板时绑定的授权会话是否已变更或失效
  bool get sessionInvalidated => _sessionInvalidated || !isSessionCurrent;

  /// 是否正在播放结算短动画
  bool get isAnimatingSettlement => _isAnimatingSettlement;

  /// 用户保存的精炼动效偏好开关
  bool get animationEnabled => _animationEnabled;

  /// 首次或刷新面板失败的错误文案，可为空
  String? get panelError => _panelError;

  /// 精炼数据是否需要手动刷新
  bool get needsPanelRefresh {
    if (sessionInvalidated || _authExpired || isSubmitting) {
      return false;
    }
    if (_panelError != null && _panelError!.isNotEmpty) {
      return true;
    }
    if (_quoteRequiresRefresh) {
      return true;
    }
    final currentPanel = _panel;
    return currentPanel != null && currentPanel.quote.isEmpty;
  }

  /// 历史分页加载失败的错误文案，可为空
  String? get historyError => _historyError;

  /// 当前页面最近一次已完成的结算结果，可为空
  TempleRefineSettlement? get lastSettlement => _lastSettlement;

  /// 结算结果递增序号，用于驱动单次短动画
  int get settlementSequence => _settlementSequence;

  /// 本页面上次结算的等级差值（finalLevel - previousLevel），未结算或刷新后为空
  int? get lastSettledLevelDelta => _lastSettledLevelDelta;

  /// 当前展示的精炼等级（面板优先，未加载时回退入口卡片数据）
  int get displayRefine => _panel?.refine ?? _data.refine;

  /// 当前展示的圣殿固定资产
  int get displayAssets => _panel?.assets ?? _data.assets;

  /// 当前展示的圣殿固定资产上限
  int get displaySacrifices => _panel?.sacrifices ?? _data.sacrifices;

  /// 当前会话与圣殿是否存在进行中的精炼提交
  bool get isSubmitting {
    final generation = _sessionGeneration;
    if (generation == null) {
      return false;
    }
    return TempleRefineSubmissionTracker.instance.isInFlight(
      generation,
      _data.characterId,
    );
  }

  /// 打开面板时记录的授权会话是否仍然有效
  bool get isSessionCurrent {
    final generation = _sessionGeneration;
    return generation != null &&
        _actionContext.userRepository.isCurrentUserSessionGenerationCurrent(
          generation,
        );
  }

  /// 当前模式的费用与概率，面板未就绪时为空
  TempleRefineOption? get currentOption {
    final currentPanel = _panel;
    if (currentPanel == null) {
      return null;
    }
    return currentPanel.optionFor(_selectedMode);
  }

  /// 当前不能提交精炼的明确原因，可提交时返回空值
  String? get submitDisabledReason {
    if (sessionInvalidated) {
      return '授权状态已变更，请关闭后重新打开';
    }
    if (_authExpired) {
      return '授权已过期，请重新授权后再试';
    }
    if (isSubmitting) {
      return '正在等待本次结算结果';
    }
    if (_isAnimatingSettlement) {
      return '正在展示本次结算结果';
    }
    if (_isLoadingPanel || _isRefreshing) {
      return '正在刷新精炼状态，请稍候';
    }
    if (_panelError != null && _panelError!.isNotEmpty) {
      return _panelError;
    }
    if (_quoteRequiresRefresh) {
      return '当前精炼状态已失效，请先刷新精炼状态';
    }
    final currentPanel = _panel;
    if (currentPanel == null) {
      return '精炼状态尚未加载完成，请先刷新';
    }
    if (currentPanel.quote.isEmpty) {
      return '精炼数据不完整，请刷新后重试';
    }
    final option = currentPanel.optionFor(_selectedMode);
    if (!option.isCostValid) {
      return '当前模式的费用超出上限，暂不可精炼';
    }
    return _assetOrBalanceRestrictionReason(currentPanel, option);
  }

  /// 当前是否允许发起精炼确认与提交
  bool get canSubmit => submitDisabledReason == null;

  /// 返回底栏的固定资产不足、固定资产上限不足或余额不足提示
  /// 无需提示时返回空值
  String? get footerRestrictionReason {
    if (sessionInvalidated ||
        _authExpired ||
        isSubmitting ||
        _isAnimatingSettlement ||
        _isLoadingPanel ||
        _isRefreshing ||
        needsPanelRefresh) {
      return null;
    }
    final currentPanel = _panel;
    if (currentPanel == null || currentPanel.quote.isEmpty) {
      return null;
    }
    final option = currentPanel.optionFor(_selectedMode);
    if (!option.isCostValid) {
      return null;
    }
    return _assetOrBalanceRestrictionReason(currentPanel, option);
  }

  /// 校验圣殿资产门槛与账户余额限制，满足条件时返回空值
  ///
  /// [currentPanel] 当前精炼面板
  /// [option] 当前模式的费用与概率
  String? _assetOrBalanceRestrictionReason(
    TempleRefinePanel currentPanel,
    TempleRefineOption option,
  ) {
    final lowAssets = currentPanel.assets < templeRefineMinimumAssets;
    final lowSacrifices = currentPanel.sacrifices < templeRefineMinimumAssets;
    final minAssetsText = Formatters.groupedNumber(templeRefineMinimumAssets);
    if (lowAssets) {
      return '固定资产不足 $minAssetsText（当前 '
          '${Formatters.groupedNumber(currentPanel.assets)}）';
    }
    if (lowSacrifices) {
      return '固定资产上限须达到 $minAssetsText 才能精炼（当前 '
          '${Formatters.groupedNumber(currentPanel.sacrifices)}）';
    }
    final availableBalance = balance;
    if (availableBalance != null && availableBalance < option.cost) {
      final shortage = option.cost - availableBalance;
      return '余额不足，还差 ${Formatters.tinygrailCurrency(shortage)}';
    }
    return null;
  }

  /// 用当前授权会话读取精炼页面的初始状态
  Future<void> initialize() async {
    final generation = _sessionGeneration;
    if (generation == null || sessionInvalidated) {
      _sessionInvalidated = true;
      _isLoadingPanel = false;
      _notifyIfActive();
      return;
    }

    TempleRefineSubmissionTracker.instance.pruneInactiveSessions(generation);
    await _loadPanel(isInitialLoad: true);
  }

  /// 切换当前选中的精炼模式
  ///
  /// [mode] 目标精炼模式
  void selectMode(TempleRefineMode mode) {
    if (_selectedMode == mode || isSubmitting) {
      return;
    }
    _selectedMode = mode;
    _notifyIfActive();
  }

  /// 更新并持久化精炼结算动效偏好
  ///
  /// [enabled] 是否启用结算短动画
  Future<String?> setAnimationEnabled(bool enabled) async {
    if (_animationEnabled == enabled) {
      return null;
    }
    _animationEnabled = enabled;
    if (!enabled && _isAnimatingSettlement) {
      _isAnimatingSettlement = false;
    }
    _notifyIfActive();
    try {
      await _actionContext.userRepository.preferences
          .setTempleRefineAnimationEnabled(enabled);
      return null;
    } catch (_) {
      _animationEnabled = !enabled;
      _notifyIfActive();
      return '保存动效设置失败，请重试';
    }
  }

  /// 结束结算演出，保留已经应用的结算结果
  void finishSettlementAnimation() {
    if (!_isAnimatingSettlement) {
      return;
    }
    _isAnimatingSettlement = false;
    _notifyIfActive();
  }

  /// 释放控制器，并取消尚未结束的精炼面板和历史记录查询
  /// 已提交的精炼请求继续处理，直到请求结束前仍禁止对同一角色重复提交
  @override
  void dispose() {
    _isDisposed = true;
    _actionContext.userRepository.currentUserSessionChanges.removeListener(
      _handleSessionChanged,
    );
    _actionContext.userRepository.removeListener(_notifyIfActive);
    TempleRefineSubmissionTracker.instance.removeListener(
      _handleTrackerChanged,
    );
    _activeGetCancelToken?.cancel('disposed');
    _historyCancelToken?.cancel('disposed');
    super.dispose();
  }

  /// 核对圣殿归属，并记录当前提交状态和圣殿变更序号
  void _initializeOwnerAndSession() {
    final generation = _sessionGeneration;
    final cardUserId = _data.userId > 0 ? _data.userId : null;
    final cached = _actionContext.userRepository.readCachedCurrentUserAssets();
    final expectedName = _actionContext.currentUserName.trim();
    final cachedUserId =
        cached != null &&
            cached.userId > 0 &&
            (expectedName.isEmpty || cached.name.trim() == expectedName)
        ? cached.userId
        : null;
    if (cardUserId != null &&
        cachedUserId != null &&
        cardUserId != cachedUserId) {
      _sessionInvalidated = true;
    } else {
      _ownerUserId = cardUserId ?? cachedUserId;
      _sessionInvalidated = generation == null;
    }
    if (generation != null) {
      final tracker = TempleRefineSubmissionTracker.instance;
      _observedInFlight = isSubmitting;
      _observedTempleMutationVersion = tracker.templeMutationVersion(
        generation,
        _data.characterId,
      );
    }
  }

  /// 监听小圣杯授权会话变化，换号或取消授权后立即冻结当前面板
  void _handleSessionChanged() {
    if (_isDisposed) {
      return;
    }
    final activeGeneration = _actionContext.userRepository
        .captureCurrentUserSessionGeneration();
    TempleRefineSubmissionTracker.instance.pruneInactiveSessions(
      activeGeneration,
    );
    if (!isSessionCurrent) {
      _sessionInvalidated = true;
      _activeGetCancelToken?.cancel('session_changed');
      _historyCancelToken?.cancel('session_changed');
      _isLoadingPanel = false;
      _isRefreshing = false;
      _isLoadingMoreHistory = false;
      _isAnimatingSettlement = false;
      _lastSettledLevelDelta = null;
      _notifyIfActive();
    }
  }

  /// 同步当前角色的提交状态，其他入口的精炼结束后重新读取面板
  void _handleTrackerChanged() {
    final generation = _sessionGeneration;
    if (_isDisposed || generation == null) {
      return;
    }
    final tracker = TempleRefineSubmissionTracker.instance;
    if (_ownsInFlightSubmission) {
      _observedInFlight = isSubmitting;
      _observedTempleMutationVersion = tracker.templeMutationVersion(
        generation,
        _data.characterId,
      );
      _notifyIfActive();
      return;
    }

    final currentlyInFlight = isSubmitting;
    final templeVersion = tracker.templeMutationVersion(
      generation,
      _data.characterId,
    );

    final inFlightChanged = currentlyInFlight != _observedInFlight;
    final templeMutatedExternally =
        templeVersion != _observedTempleMutationVersion;
    final externalFinished = _observedInFlight && !currentlyInFlight;

    _observedInFlight = currentlyInFlight;
    _observedTempleMutationVersion = templeVersion;

    if (templeMutatedExternally || externalFinished) {
      _quoteRequiresRefresh = true;
      if (!sessionInvalidated && !currentlyInFlight) {
        unawaited(_loadPanel(isInitialLoad: _panel == null));
        return;
      }
    }
    if (inFlightChanged || templeMutatedExternally || externalFinished) {
      _notifyIfActive();
    }
  }

  /// 通知仍处于活跃状态的监听者
  void _notifyIfActive() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }
}
