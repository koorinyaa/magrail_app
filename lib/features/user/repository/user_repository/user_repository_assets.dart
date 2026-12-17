part of '../user_repository.dart';

/// 资产请求所属会话失效时返回的结果
const _changedUserSessionResult = UserAssetsFetchResult.failure('授权状态已变更，请重试');

/// 按授权会话和用户区分的账户余额快照
final class UserSessionBalanceSnapshot {
  /// 创建授权会话的余额快照
  ///
  /// [generation] 所属授权会话编号
  /// [userId] 余额所属用户 ID
  /// [balance] 服务端返回的账户余额，须为有限数，可以为负值
  /// [revision] 用于区分更新先后的余额版本号
  const UserSessionBalanceSnapshot({
    required this.generation,
    required this.userId,
    required this.balance,
    required this.revision,
  });

  /// 所属授权会话编号
  final int generation;

  /// 余额所属用户 ID
  final int userId;

  /// 服务端返回的账户余额，须为有限数，可以为负值
  final double balance;

  /// 用于区分更新先后的余额版本号
  final int revision;
}

/// 从当前用户资产接口读取账户余额
extension UserRepositoryAccountBalance on UserRepository {
  /// 向服务端查询账户 ID 与余额，无法取得有效结果时返回空值
  ///
  /// [sessionGeneration] 本次查询绑定的授权状态编号
  Future<({int userId, double balance})?> readCurrentAccountBalance({
    required int sessionGeneration,
  }) async {
    try {
      final response = await _apiClient.getJsonResponse(
        'chara/user/assets',
        headers: const {'Cache-Control': 'no-cache'},
        expectedSessionGeneration: sessionGeneration,
      );
      final envelope = TinygrailResponseParser.asObjectMap(response.data);
      if (response.statusCode != 200 || envelope?['State'] != 0) {
        return null;
      }
      final profile = TinygrailResponseParser.asObjectMap(envelope?['Value']);
      final userId = int.tryParse(profile?['Id']?.toString() ?? '') ?? 0;
      final rawBalance = profile?['Balance'];
      final balance = switch (rawBalance) {
        num value => value.toDouble(),
        String value => double.tryParse(value),
        _ => null,
      };
      if (userId <= 0 || balance == null || !balance.isFinite) {
        return null;
      }
      return (userId: userId, balance: balance);
    } on ApiException {
      return null;
    }
  }
}

/// 读取用户资产并同步当前会话的账户余额
extension _UserRepositoryAssets on UserRepository {
  /// 请求用户资产，检测到当前会话失效时等待凭据和缓存清理
  ///
  /// [username] 用户名，空值表示当前用户
  Future<UserAssetsFetchResult> _fetchAssets({String? username}) async {
    final isCurrentUserRequest = isCachedCurrentUser(username);
    var sessionGeneration = isCurrentUserRequest
        ? _authRepository.captureSessionGeneration()
        : null;
    if (isCurrentUserRequest) {
      try {
        final hasSession = await _authRepository.hasSession();
        if (!hasSession) {
          return await _handleCurrentUserAuthExpired('请先授权', generation: null);
        }
        final activeGeneration = _authRepository.captureSessionGeneration();
        if (activeGeneration == null ||
            (sessionGeneration != null &&
                sessionGeneration != activeGeneration)) {
          return _changedUserSessionResult;
        }
        sessionGeneration = activeGeneration;
      } catch (_) {
        return _handleCurrentUserAuthExpired(
          '请先授权',
          generation: sessionGeneration,
        );
      }
    }

    // 记录请求发出时的余额版本，以便保留请求期间同步的更新余额
    final startedBalanceRevision = _syncedBalanceRevision;
    final path = username == null || username.isEmpty
        ? 'chara/user/assets'
        : 'chara/user/assets/${_encodeUsername(username)}';

    try {
      final json = await _apiClient.getJson<Map<String, Object?>>(path);
      // 请求完成时先确认归属，旧成功结果和旧鉴权失败都不能修改新会话
      if (isCurrentUserRequest && !_isAssetsSessionCurrent(sessionGeneration)) {
        return _changedUserSessionResult;
      }
      final response = TinygrailResponse<UserDetailProfile>.fromJson(json, (
        value,
      ) {
        final valueJson = TinygrailResponseParser.asObjectMap(value);
        return valueJson == null ? null : UserDetailProfile.fromJson(valueJson);
      });

      final profile = response.value;
      if (!response.isSuccess || profile == null) {
        final message = response.message ?? '获取用户资产失败';
        return isCurrentUserRequest
            ? await _handleCurrentUserAuthExpired(
                message,
                generation: sessionGeneration,
              )
            : UserAssetsFetchResult.failure(message);
      }

      var resolvedProfile = profile;
      if (isCurrentUserRequest && sessionGeneration != null) {
        resolvedProfile = _applyNewerSyncedBalance(
          profile,
          sessionGeneration: sessionGeneration,
          sinceRevision: startedBalanceRevision,
        );
        try {
          await _cacheAssetsWithBalanceOrder(
            resolvedProfile,
            sessionGeneration: sessionGeneration,
            startedAtBalanceRevision: startedBalanceRevision,
          );
        } catch (_) {
          // 缓存写入失败不影响本次接口结果返回
        }
        if (!_isAssetsSessionCurrent(sessionGeneration)) {
          return _changedUserSessionResult;
        }
        resolvedProfile = _applyNewerSyncedBalance(
          resolvedProfile,
          sessionGeneration: sessionGeneration,
          sinceRevision: startedBalanceRevision,
        );
        // 仅上报仍属于当前会话的接口结果
        unawaited(
          _activityReporter.report(
            userId: resolvedProfile.userId,
            username: resolvedProfile.name,
          ),
        );
      }
      return UserAssetsFetchResult.success(resolvedProfile);
    } on ApiException catch (error) {
      if (isCurrentUserRequest && !_isAssetsSessionCurrent(sessionGeneration)) {
        return _changedUserSessionResult;
      }
      if (isCurrentUserRequest &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        return _handleCurrentUserAuthExpired(
          error.message,
          generation: sessionGeneration,
        );
      }
      return UserAssetsFetchResult.failure(error.message);
    } catch (_) {
      return const UserAssetsFetchResult.failure('获取用户资产失败');
    }
  }

  /// 用同一会话和账户在请求开始后同步的余额更新资料
  ///
  /// [profile] 待合并的用户资料
  /// [sessionGeneration] 本次读取绑定的授权会话编号
  /// [sinceRevision] 本次读取开始时的余额发布版本号
  UserDetailProfile _applyNewerSyncedBalance(
    UserDetailProfile profile, {
    required int sessionGeneration,
    required int sinceRevision,
  }) {
    final synced = currentSessionSyncedBalance;
    if (synced == null ||
        profile.userId <= 0 ||
        synced.generation != sessionGeneration ||
        synced.userId != profile.userId ||
        synced.revision <= sinceRevision) {
      return profile;
    }
    return profile.copyWithBalance(synced.balance);
  }

  /// 保存用户资料缓存，保留资产请求期间同步的余额
  ///
  /// [profile] 服务端返回的用户资产资料
  /// [sessionGeneration] 本次读取绑定的授权会话编号，可为空
  /// [startedAtBalanceRevision] 资产请求开始时的余额版本号，可为空
  Future<void> _cacheAssetsWithBalanceOrder(
    UserDetailProfile profile, {
    int? sessionGeneration,
    int? startedAtBalanceRevision,
  }) async {
    final targetGeneration =
        sessionGeneration ?? _authRepository.captureSessionGeneration();
    if (sessionGeneration != null &&
        !_authRepository.isSessionGenerationCurrent(sessionGeneration)) {
      return;
    }

    var effectiveProfile = profile;
    var mergedNewerSync = false;
    if (targetGeneration != null && startedAtBalanceRevision != null) {
      final merged = _applyNewerSyncedBalance(
        profile,
        sessionGeneration: targetGeneration,
        sinceRevision: startedAtBalanceRevision,
      );
      if (!identical(merged, profile)) {
        effectiveProfile = merged;
        mergedNewerSync = true;
      }
    }

    await _enqueueAssetsCacheWrite(() async {
      if (targetGeneration != null &&
          !_authRepository.isSessionGenerationCurrent(targetGeneration)) {
        return;
      }
      var profileToWrite = effectiveProfile;
      if (targetGeneration != null && startedAtBalanceRevision != null) {
        final merged = _applyNewerSyncedBalance(
          profile,
          sessionGeneration: targetGeneration,
          sinceRevision: startedAtBalanceRevision,
        );
        if (!identical(merged, profile)) {
          profileToWrite = merged;
          mergedNewerSync = true;
        }
      }
      await _writeCurrentUserAssetsCache(profileToWrite);
      effectiveProfile = profileToWrite;
    });

    if (targetGeneration != null &&
        !_authRepository.isSessionGenerationCurrent(targetGeneration)) {
      return;
    }

    // 请求期间没有更新的余额时，用本次读取结果替换快照
    final balance = effectiveProfile.balance.toDouble();
    if (!mergedNewerSync &&
        targetGeneration != null &&
        effectiveProfile.userId > 0 &&
        balance.isFinite) {
      final latestSynced = currentSessionSyncedBalance;
      final supersededDuringAwait =
          startedAtBalanceRevision != null &&
          latestSynced != null &&
          latestSynced.generation == targetGeneration &&
          latestSynced.userId == effectiveProfile.userId &&
          latestSynced.revision > startedAtBalanceRevision;
      if (!supersededDuringAwait) {
        _syncedBalanceRevision += 1;
        _syncedBalance = UserSessionBalanceSnapshot(
          generation: targetGeneration,
          userId: effectiveProfile.userId,
          balance: balance,
          revision: _syncedBalanceRevision,
        );
      }
    }
    _notifyChanged();
  }

  /// 同步当前会话的账户余额，只更新属于同一账户的缓存
  ///
  /// [balance] 服务端返回的账户余额，须为有限数，可以为负值
  /// [sessionGeneration] 同步操作所属的授权会话编号
  /// [userId] 余额所属用户 ID
  Future<void> _syncBalanceForSession({
    required double balance,
    required int sessionGeneration,
    required int userId,
  }) async {
    if (!balance.isFinite ||
        userId <= 0 ||
        !_authRepository.isSessionGenerationCurrent(sessionGeneration)) {
      return;
    }

    final nextRevision = ++_syncedBalanceRevision;
    _syncedBalance = UserSessionBalanceSnapshot(
      generation: sessionGeneration,
      userId: userId,
      balance: balance,
      revision: nextRevision,
    );

    await _enqueueAssetsCacheWrite(() async {
      // 写入本地缓存前核对当前会话、版本与缓存归属，避免覆盖其他账号资料
      if (!_authRepository.isSessionGenerationCurrent(sessionGeneration) ||
          _syncedBalanceRevision != nextRevision) {
        return;
      }
      final cached = readCachedCurrentUserAssets();
      if (cached == null || cached.userId != userId) {
        return;
      }
      try {
        await _writeCurrentUserAssetsCache(cached.copyWithBalance(balance));
      } catch (_) {
        // 缓存写入失败时仍用内存中的余额通知页面
      }
    });

    if (!_authRepository.isSessionGenerationCurrent(sessionGeneration)) {
      return;
    }
    _notifyChanged();
  }

  /// 判断资产请求是否仍属于当前有效会话
  ///
  /// [generation] 发出请求时记录的登录状态编号
  bool _isAssetsSessionCurrent(int? generation) {
    return generation != null &&
        _authRepository.isSessionGenerationCurrent(generation);
  }

  /// 清理当前失效会话的缓存
  ///
  /// [message] 会话失效提示
  /// [generation] 失败请求对应的登录状态编号，空值表示无可用的本地登录凭据
  Future<UserAssetsFetchResult> _handleCurrentUserAuthExpired(
    String message, {
    required int? generation,
  }) async {
    if (_authRepository.captureSessionGeneration() != generation) {
      return _changedUserSessionResult;
    }
    await clearCurrentUserAssetsCache();
    if (_authRepository.captureSessionGeneration() != generation) {
      return _changedUserSessionResult;
    }
    unawaited(_activityReporter.report());
    return UserAssetsFetchResult.authExpired(message);
  }

  /// 生成用于记录缓存更新时间的 Unix 毫秒时间戳
  int _cacheUpdatedAtMilliseconds() {
    return DateTime.now().millisecondsSinceEpoch;
  }

  /// 判断缓存是否已过期
  ///
  /// [updatedAtMilliseconds] 缓存更新时间的 Unix 毫秒时间戳
  bool _isCacheExpired(int updatedAtMilliseconds) {
    if (updatedAtMilliseconds <= 0) {
      return true;
    }

    final elapsedMilliseconds =
        DateTime.now().millisecondsSinceEpoch - updatedAtMilliseconds;
    return elapsedMilliseconds >
        UserRepository._currentUserCacheLifetime.inMilliseconds;
  }
}
