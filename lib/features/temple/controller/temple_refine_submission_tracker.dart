import 'package:flutter/foundation.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

/// 精炼提交或刷新操作的即时反馈结果
final class TempleRefineSubmitFeedback {
  /// 创建精炼操作反馈结果
  ///
  /// [isError] 是否使用错误提示样式
  /// [message] 提示文案，空值表示无需弹出轻提示
  const TempleRefineSubmitFeedback({required this.isError, this.message});

  /// 是否使用错误提示样式
  final bool isError;

  /// 提示文案，可为空
  final String? message;
}

/// 跟踪各入口的精炼提交，按授权会话和角色 ID 防止重复提交
/// 不同角色仍可并发精炼，页面关闭后请求继续结算
final class TempleRefineSubmissionTracker extends ChangeNotifier {
  /// 创建供各精炼页面共用的提交跟踪器
  TempleRefineSubmissionTracker._();

  /// 各精炼页面共用的提交跟踪器
  static final TempleRefineSubmissionTracker instance =
      TempleRefineSubmissionTracker._();

  // 记录尚未返回的请求，用于拦截同一会话下同一角色的重复提交
  final Set<(int, int)> _inFlightSubmissions = <(int, int)>{};
  final Map<(int, int), int> _templeMutationVersions = <(int, int), int>{};
  final Map<int, int> _sessionSubmissionVersions = <int, int>{};
  // 同一会话的并发结算全部返回后读取一次账户余额，读取中暂不发起另一轮
  final Set<int> _pendingBalanceRefreshes = <int>{};
  final Set<int> _activeBalanceRefreshes = <int>{};

  /// 判断指定会话与角色是否存在进行中的精炼提交
  ///
  /// [sessionGeneration] 授权状态编号
  /// [characterId] 角色 ID
  bool isInFlight(int sessionGeneration, int characterId) {
    return _inFlightSubmissions.contains((sessionGeneration, characterId));
  }

  /// 判断该授权会话是否还有未结束的精炼请求
  ///
  /// [sessionGeneration] 授权状态编号
  bool _hasInFlightSubmission(int sessionGeneration) {
    return _inFlightSubmissions.any((key) => key.$1 == sessionGeneration);
  }

  /// 读取圣殿的变更序号，让其他入口识别需要刷新的精炼面板
  ///
  /// [sessionGeneration] 授权状态编号
  /// [characterId] 角色 ID
  int templeMutationVersion(int sessionGeneration, int characterId) {
    return _templeMutationVersions[(sessionGeneration, characterId)] ?? 0;
  }

  /// 返回该会话开始提交的次数，用于识别读取余额期间发起的新请求
  ///
  /// [sessionGeneration] 授权状态编号
  int sessionSubmissionVersion(int sessionGeneration) {
    return _sessionSubmissionVersions[sessionGeneration] ?? 0;
  }

  /// 判断并发精炼是否还需从账户接口读取共享余额
  ///
  /// [sessionGeneration] 授权状态编号
  bool _needsBalanceRefresh(int sessionGeneration) {
    return _pendingBalanceRefreshes.contains(sessionGeneration);
  }

  /// 判断是否可以开始读取精炼面板中的共享余额
  ///
  /// [sessionGeneration] 授权状态编号
  bool canReadPanelBalance(int sessionGeneration) {
    return !_hasInFlightSubmission(sessionGeneration) &&
        !_needsBalanceRefresh(sessionGeneration);
  }

  /// 记录本次精炼请求，同一授权会话下该角色还有未结束的请求时返回 false
  ///
  /// [sessionGeneration] 授权状态编号
  /// [characterId] 角色 ID
  bool tryStartSubmission(int sessionGeneration, int characterId) {
    final key = (sessionGeneration, characterId);
    if (_inFlightSubmissions.contains(key)) {
      return false;
    }
    if (_hasInFlightSubmission(sessionGeneration)) {
      _pendingBalanceRefreshes.add(sessionGeneration);
    }
    _inFlightSubmissions.add(key);
    _sessionSubmissionVersions[sessionGeneration] =
        sessionSubmissionVersion(sessionGeneration) + 1;
    notifyListeners();
    return true;
  }

  /// 释放指定角色的提交锁，并按结算情况递增圣殿变更序号
  ///
  /// [sessionGeneration] 授权状态编号
  /// [characterId] 角色 ID
  /// [didMutateTemple] 圣殿状态是否已变更或无法确认，需提示其他入口刷新
  int finishSubmission(
    int sessionGeneration,
    int characterId, {
    bool didMutateTemple = false,
  }) {
    final key = (sessionGeneration, characterId);
    _inFlightSubmissions.remove(key);
    if (didMutateTemple) {
      _templeMutationVersions[key] = (_templeMutationVersions[key] ?? 0) + 1;
    }
    notifyListeners();
    return templeMutationVersion(sessionGeneration, characterId);
  }

  /// 等并发结算全部返回后查询一次当前账户余额，页面退出后也可完成
  ///
  /// [sessionGeneration] 本轮精炼绑定的授权状态编号
  /// [userRepository] 负责账户读取和共享余额发布的仓库
  Future<void> refreshSharedBalance(
    int sessionGeneration,
    UserRepository userRepository,
  ) async {
    if (!_needsBalanceRefresh(sessionGeneration) ||
        _hasInFlightSubmission(sessionGeneration) ||
        !userRepository.isCurrentUserSessionGenerationCurrent(
          sessionGeneration,
        ) ||
        !_activeBalanceRefreshes.add(sessionGeneration)) {
      return;
    }
    try {
      while (_needsBalanceRefresh(sessionGeneration) &&
          !_hasInFlightSubmission(sessionGeneration) &&
          userRepository.isCurrentUserSessionGenerationCurrent(
            sessionGeneration,
          )) {
        final startedAt = sessionSubmissionVersion(sessionGeneration);
        final result = await userRepository.readCurrentAccountBalance(
          sessionGeneration: sessionGeneration,
        );
        if (!userRepository.isCurrentUserSessionGenerationCurrent(
          sessionGeneration,
        )) {
          _pendingBalanceRefreshes.remove(sessionGeneration);
          return;
        }
        // 读取余额期间若有新的精炼请求，丢弃本次响应，等所有精炼请求结束后再查
        if (sessionSubmissionVersion(sessionGeneration) != startedAt) {
          continue;
        }

        _pendingBalanceRefreshes.remove(sessionGeneration);
        if (result == null) {
          return;
        }
        await userRepository.syncCurrentUserBalance(
          balance: result.balance,
          sessionGeneration: sessionGeneration,
          userId: result.userId,
        );
      }
    } finally {
      _activeBalanceRefreshes.remove(sessionGeneration);
    }
  }

  /// 清理不属于当前授权会话的旧锁与变更版本号
  ///
  /// [activeSessionGeneration] 当前有效的授权状态编号，可为空
  void pruneInactiveSessions(int? activeSessionGeneration) {
    final beforeCount = _inFlightSubmissions.length;
    _inFlightSubmissions.removeWhere(
      (key) => key.$1 != activeSessionGeneration,
    );
    final changed = _inFlightSubmissions.length != beforeCount;
    _templeMutationVersions.removeWhere(
      (key, _) => key.$1 != activeSessionGeneration,
    );
    _sessionSubmissionVersions.removeWhere(
      (generation, _) => generation != activeSessionGeneration,
    );
    _pendingBalanceRefreshes.removeWhere(
      (generation) => generation != activeSessionGeneration,
    );
    if (changed) {
      notifyListeners();
    }
  }
}
