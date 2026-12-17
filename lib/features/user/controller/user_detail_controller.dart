import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:magrail_app/features/user/assets/controller/user_asset_snapshot_coordinator.dart';
import 'package:magrail_app/features/user/controller/user_action_resolver.dart';
import 'package:magrail_app/features/user/controller/user_chara_overview_loader.dart';
import 'package:magrail_app/features/user/model/user_action_entry.dart';
import 'package:magrail_app/features/user/model/user_assets_fetch_result.dart';
import 'package:magrail_app/features/user/model/user_character_api_item.dart';
import 'package:magrail_app/features/user/model/user_chara_overview_cache.dart';
import 'package:magrail_app/features/user/model/user_detail_profile.dart';
import 'package:magrail_app/features/user/model/user_ico_api_item.dart';
import 'package:magrail_app/features/user/model/user_link_api_item.dart';
import 'package:magrail_app/features/user/model/user_sync_rate.dart';
import 'package:magrail_app/features/user/model/user_temple_api_item.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

part 'user_detail_controller_overview.dart';

/// 用户详情页控制器
class UserDetailController extends ChangeNotifier {
  /// 创建用户详情页控制器
  ///
  /// [repository] 用户仓库
  /// [snapshotCoordinator] 用户资产快照全局协调器
  /// [username] 用户名，不传时展示当前登录用户
  UserDetailController({
    required UserRepository repository,
    required UserAssetSnapshotCoordinator snapshotCoordinator,
    String? username,
  }) : _repository = repository,
       _snapshotCoordinator = snapshotCoordinator,
       _charaOverviewLoader = UserCharaOverviewLoader(repository: repository),
       _username = username {
    _repository.addListener(_handleUserRepositoryChanged);
    _snapshotCoordinator.addListener(_handleSnapshotCoordinatorChanged);
  }

  final UserRepository _repository;
  final UserAssetSnapshotCoordinator _snapshotCoordinator;
  final UserCharaOverviewLoader _charaOverviewLoader;
  final UserActionResolver _actionResolver = const UserActionResolver();
  final String? _username;

  UserDetailProfile? _profile;
  // 记录资料所属会话和已显示的余额版本，避免旧余额或其他账号的余额覆盖当前值
  int? _profileSessionGeneration;
  int _lastAppliedBalanceRevision = 0;
  // 当前角色资产预览归属用户，用于账号切换时放行新请求并丢弃旧响应
  String? _charaOverviewUsername;
  List<UserLinkApiItem>? _links;
  List<UserTempleApiItem>? _temples;
  List<UserCharacterApiItem>? _characters;
  List<UserIcoApiItem>? _icos;
  int? _linkTotalItems;
  int? _templeTotalItems;
  int? _characterTotalItems;
  int? _icoTotalItems;
  UserSyncRate? _syncRate;
  String? _errorMessage;
  bool _isLoading = false;
  bool _isRefreshing = false;
  bool _isCharaLoading = false;
  bool _isCharaLoadFailed = false;
  bool _isAuthExpired = false;
  bool _isInitialized = false;
  bool _isDisposed = false;
  int _failureNotificationToken = 0;
  // 用户资料失效或重新加载时递增，用于丢弃旧资产预览响应
  int _charaLoadGeneration = 0;
  int _syncRateLoadGeneration = 0;
  String? _retainedOtherUsername;

  /// 用户资产资料
  UserDetailProfile? get profile => _profile;

  /// 用户连接预览
  List<UserLinkApiItem>? get links => _links;

  /// 用户圣殿预览
  List<UserTempleApiItem>? get temples => _temples;

  /// 用户角色预览
  List<UserCharacterApiItem>? get characters => _characters;

  /// 用户 ICO 预览
  List<UserIcoApiItem>? get icos => _icos;

  /// 用户连接总数
  int? get linkTotalItems => _linkTotalItems;

  /// 用户圣殿总数
  int? get templeTotalItems => _templeTotalItems;

  /// 用户角色总数
  int? get characterTotalItems => _characterTotalItems;

  /// 用户 ICO 总数
  int? get icoTotalItems => _icoTotalItems;

  /// 当前查看用户与登录用户的资产同步率
  UserSyncRate? get syncRate => _syncRate;

  /// 加载错误文案
  String? get errorMessage => _errorMessage;

  /// 是否正在首次加载
  bool get isLoading => _isLoading;

  /// 是否正在刷新已有用户资料
  bool get isRefreshing => _isRefreshing;

  /// 是否正在加载用户角色资产预览
  bool get isCharaLoading => _isCharaLoading;

  /// 用户角色资产预览是否加载失败
  bool get isCharaLoadFailed => _isCharaLoadFailed;

  /// 当前用户资产请求是否需要重新授权
  bool get isAuthExpired => _isAuthExpired;

  /// 是否已完成首次初始化
  bool get isInitialized => _isInitialized;

  /// 刷新失败提示版本
  int get failureNotificationToken => _failureNotificationToken;

  /// 是否正在查看当前登录用户
  bool get isCurrentUser => _repository.isCachedCurrentUser(_username);

  /// 恢复当前用户的缓存资料并刷新详情页
  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }

    _isInitialized = true;

    if (_username == null || _username.isEmpty) {
      final cached = _repository.readCachedCurrentUserAssets();
      if (cached != null) {
        final generation = _repository.captureCurrentUserSessionGeneration();
        final synced = _repository.currentSessionSyncedBalance;
        var initialProfile = cached;
        if (generation != null &&
            synced != null &&
            synced.generation == generation &&
            synced.userId == cached.userId) {
          initialProfile = cached.copyWithBalance(synced.balance);
          _lastAppliedBalanceRevision = synced.revision;
        } else {
          _lastAppliedBalanceRevision = _repository.balanceSyncRevision;
        }
        _profileSessionGeneration = generation;
        _profile = initialProfile;
        _restoreCachedCharaOverview(initialProfile.name);
        _notifyIfActive();
        await refresh(silent: true);
        return;
      }
    }

    await refresh();
  }

  /// 重新请求用户资料和资产预览，保留请求期间收到的更新余额
  ///
  /// [silent] 是否在刷新期间保留已有内容和错误状态
  Future<void> refresh({bool silent = false}) async {
    if (_isDisposed || _isLoading || _isRefreshing) {
      return;
    }

    final shouldShowInitialLoading = !silent && _profile == null;
    _isLoading = shouldShowInitialLoading;
    _isRefreshing = !shouldShowInitialLoading;
    if (!silent) {
      _errorMessage = null;
      _isAuthExpired = false;
    }
    _notifyIfActive();

    final startedBalanceRevision = _repository.balanceSyncRevision;
    var sessionGeneration = isCurrentUser
        ? _repository.captureCurrentUserSessionGeneration()
        : null;
    final result = await _repository.fetchUserAssets(username: _username);
    if (_isDisposed) {
      return;
    }

    if (result.status == UserAssetsFetchStatus.success) {
      final profile = result.profile;
      if (profile == null) {
        _errorMessage = '获取用户资产失败';
        _isLoading = false;
        _isRefreshing = false;
        _notifyIfActive();
        return;
      }

      if (_discardStaleProfile(sessionGeneration)) {
        return;
      }
      var nextProfile = profile;
      final previousProfileName = _profile?.name;
      if (_repository.isCachedCurrentUser(_username)) {
        sessionGeneration ??= _repository.captureCurrentUserSessionGeneration();
        final holidayName = await _repository.fetchHolidayName();
        if (_isDisposed || _discardStaleProfile(sessionGeneration)) {
          return;
        }

        nextProfile = nextProfile.copyWithHoliday(
          showHoliday: holidayName != null && holidayName.isNotEmpty,
          holidayName: holidayName,
        );
        if (sessionGeneration != null) {
          nextProfile = _repository.applyNewerSyncedBalance(
            nextProfile,
            sessionGeneration: sessionGeneration,
            sinceRevision: startedBalanceRevision,
          );
        }
        try {
          await _repository.cacheCurrentUserAssets(
            nextProfile,
            sessionGeneration: sessionGeneration,
            startedAtBalanceRevision: startedBalanceRevision,
          );
        } catch (_) {
          // 节日状态缓存失败不影响当前用户资料展示
        }
        if (_isDisposed || _discardStaleProfile(sessionGeneration)) {
          return;
        }
        if (sessionGeneration != null) {
          nextProfile = _repository.applyNewerSyncedBalance(
            nextProfile,
            sessionGeneration: sessionGeneration,
            sinceRevision: startedBalanceRevision,
          );
        }
        _profileSessionGeneration = sessionGeneration;
        _lastAppliedBalanceRevision =
            _repository.currentSessionSyncedBalance?.revision ??
            _repository.balanceSyncRevision;
      } else {
        _profileSessionGeneration = null;
        _lastAppliedBalanceRevision = 0;
      }

      if (previousProfileName != nextProfile.name) {
        _syncRateLoadGeneration += 1;
        _syncRate = null;
      }
      _profile = nextProfile;
      _errorMessage = null;
      _isAuthExpired = false;
      _isLoading = false;
      if (previousProfileName != null &&
          previousProfileName != nextProfile.name) {
        _clearCharaOverview();
      }
      if (_repository.isCachedCurrentUser(_username) && _hasNoCharaOverview) {
        _restoreCachedCharaOverview(nextProfile.name);
      }
      _notifyIfActive();
      unawaited(_refreshSyncRate());
      await _loadCharaOverview(
        nextProfile.name,
        showSkeleton: _hasNoCharaOverview,
      );
    } else if (result.status == UserAssetsFetchStatus.authExpired) {
      _clearLoadedUserData();
      _errorMessage = result.message ?? '授权已过期';
      _isAuthExpired = true;
    } else if (result.status == UserAssetsFetchStatus.failure) {
      final message = result.message ?? '获取用户资产失败';
      _errorMessage = message;
      _isAuthExpired = false;
      if (_profile != null) {
        _failureNotificationToken += 1;
      }
    }

    _isLoading = false;
    _isRefreshing = false;
    _notifyIfActive();
  }

  /// 会话发生变更时丢弃资料并结束刷新
  ///
  /// [generation] 刷新开始时的授权会话编号，可为空
  bool _discardStaleProfile(int? generation) {
    if (generation == null ||
        _repository.isCurrentUserSessionGenerationCurrent(generation)) {
      return false;
    }
    _isLoading = false;
    _isRefreshing = false;
    _notifyIfActive();
    return true;
  }

  /// 构建当前可见操作入口
  List<UserActionEntry> visibleActions() {
    final profile = _profile;
    if (profile == null) {
      return const [];
    }

    final cachedUser = _repository.readCachedCurrentUserAssets();
    final isCurrentUserRequest = _username == null || _username.isEmpty;
    return _actionResolver.resolve(
      profile: profile,
      cachedUser: cachedUser,
      isCurrentUserRequest: isCurrentUserRequest,
      showSyncRate: _syncRate != null,
    );
  }

  /// 刷新用户角色资产预览
  Future<void> refreshCharaOverview() async {
    final profile = _profile;
    if (profile == null) {
      return;
    }

    await _loadCharaOverview(
      profile.name,
      showSkeleton: _hasNoVisibleCharaOverview,
    );
  }

  /// 释放用户详情页控制器
  @override
  void dispose() {
    _isDisposed = true;
    _syncRateLoadGeneration += 1;
    _repository.removeListener(_handleUserRepositoryChanged);
    _snapshotCoordinator.removeListener(_handleSnapshotCoordinatorChanged);
    final retainedOtherUsername = _retainedOtherUsername;
    if (retainedOtherUsername != null) {
      _snapshotCoordinator.releaseOtherUser(retainedOtherUsername);
    }
    super.dispose();
  }

  /// 仅应用属于当前资料会话和用户的更新余额
  void _handleUserRepositoryChanged() {
    if (_isDisposed || !isCurrentUser) {
      return;
    }

    final profile = _profile;
    final profileGeneration = _profileSessionGeneration;
    if (profile == null ||
        profile.userId <= 0 ||
        profileGeneration == null ||
        !_repository.isCurrentUserSessionGenerationCurrent(profileGeneration)) {
      return;
    }

    final synced = _repository.currentSessionSyncedBalance;
    if (synced == null ||
        synced.generation != profileGeneration ||
        synced.userId != profile.userId ||
        synced.revision <= _lastAppliedBalanceRevision) {
      return;
    }

    _lastAppliedBalanceRevision = synced.revision;
    if (profile.balance.toDouble() == synced.balance) {
      return;
    }

    _profile = profile.copyWithBalance(synced.balance);
    _notifyIfActive();
  }

  /// 响应用户资产快照任务完成事件
  void _handleSnapshotCoordinatorChanged() {
    _onSnapshotCoordinatorChanged();
  }

  /// 清空已加载的用户资料和角色资产预览
  void _clearLoadedUserData() {
    _charaLoadGeneration += 1;
    _syncRateLoadGeneration += 1;
    _profile = null;
    _profileSessionGeneration = null;
    _lastAppliedBalanceRevision = 0;
    _syncRate = null;
    _isAuthExpired = false;
    _clearCharaOverview(resetGeneration: false);
  }

  /// 通知仍挂载的监听者
  void _notifyIfActive() {
    if (_isDisposed) {
      return;
    }

    notifyListeners();
  }
}
