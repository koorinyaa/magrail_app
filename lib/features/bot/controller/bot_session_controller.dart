import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:magrail_app/core/auth/tinygrail_auth_repository.dart';
import 'package:magrail_app/core/storage/app_preferences.dart';
import 'package:magrail_app/core/storage/secure_storage.dart';
import 'package:magrail_app/features/bot/model/bot_session.dart';
import 'package:magrail_app/features/bot/repository/bot_repository.dart';
import 'package:magrail_app/features/user/model/user_detail_profile.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

/// 管理当前小圣杯账户的独立 Bot 会话
class BotSessionController extends ChangeNotifier {
  /// 创建会话控制器并监听小圣杯账户切换
  ///
  /// [authRepository] 小圣杯会话及凭据来源
  /// [userRepository] 当前小圣杯账户核验入口
  /// [repository] Bot 服务请求仓库
  /// [secureStorage] Bot 会话安全存储
  /// [preferences] 当前小圣杯登录的 Bot 授权确认记录
  BotSessionController({
    required TinygrailAuthRepository authRepository,
    required UserRepository userRepository,
    required this._repository,
    required SecureStorage secureStorage,
    required this._preferences,
  }) : _auth = authRepository,
       _users = userRepository,
       _storage = secureStorage {
    _auth.sessionChanges.addListener(_accountChanged);
  }

  final TinygrailAuthRepository _auth;
  final UserRepository _users;
  final BotRepository _repository;
  final SecureStorage _storage;
  final AppPreferences _preferences;
  UserDetailProfile? _identity;
  int? _tinygrailGeneration;
  BotSession? _binding;
  BotSessionState _state = BotSessionState.anonymous;
  String? _error;
  CancelToken? _operation;
  // 活跃请求独立于会话操作，界面可继续编辑和保存
  CancelToken? _activityRequest;
  bool _disposed = false;

  /// 当前小圣杯账户的有效或待核验会话
  BotSession? get session =>
      _state == BotSessionState.valid || _state == BotSessionState.unknown
      ? _binding
      : null;

  /// Bot 核验状态
  BotSessionState get state => _state;

  /// 是否正在处理会话操作
  bool get isBusy => _operation != null;

  /// 适合显示的会话错误提示
  String? get errorMessage => _error;

  /// 是否已确认当前小圣杯数字账户
  bool get hasTinygrailAccount => _identity != null;

  /// 已核验的当前小圣杯数字账户 ID
  int? get userId => _identity?.userId;

  /// 检查业务响应是否仍属于当前账户及当前 Bot 会话
  ///
  /// [session] 请求发出时捕获的绑定
  bool isCurrent(BotSession session) {
    final generation = _tinygrailGeneration;
    return !_disposed &&
        identical(session, this.session) &&
        generation != null &&
        _auth.isSessionGenerationCurrent(generation);
  }

  /// 核验当前账户后进入配置，用户入口附带授权确认时提交本机最新凭据
  ///
  /// [entryAuthorization] 进入托管配置时校验的小圣杯账户 ID 和授权会话编号，可为空
  Future<void> enter({
    ({int generation, int userId})? entryAuthorization,
  }) => _run((operation) async {
    if (_identity == null) {
      if (!await _auth.hasSession() || !_current(operation)) return;
      final generation = _auth.captureSessionGeneration();
      if (generation == null) return;
      _tinygrailGeneration = generation;
      final result = await _users.fetchUserAssets();
      if (!_current(operation) || !_auth.isSessionGenerationCurrent(generation))
        return;
      final profile = result.profile;
      if (profile == null || profile.userId <= 0) {
        throw BotApiException(message: result.message ?? '暂时无法核验小圣杯账户');
      }
      _identity = profile;
    }
    final identity = _identity!;
    if (entryAuthorization != null &&
        (entryAuthorization.generation != _tinygrailGeneration ||
            entryAuthorization.userId != identity.userId)) {
      throw const BotApiException(message: '小圣杯授权已变化，请重新打开 MagrailBot');
    }
    final token = await _storage.read(_key(identity.userId));
    if (!_current(operation)) return;
    if (token != null && token.isNotEmpty && _binding?.accessToken != token) {
      _binding = BotSession(
        userId: identity.userId,
        username: identity.name,
        nickname: identity.nickname,
        accessToken: token,
      );
    }
    if (entryAuthorization != null) {
      await _authorize(operation);
      return;
    }
    final binding = _binding;
    if (binding == null) return;
    await _check(operation, binding);
    if (_current(operation) && _state == BotSessionState.valid) {
      await _activity(operation, binding);
    }
  }, recoverSessionOnFailure: entryAuthorization != null);

  /// 交付当前账户凭据，由 Bot 核验并建立当前设备会话
  Future<void> authorize() => _run(_authorize);

  /// 为已核验的小圣杯账户提交当前凭据并保存 Bot 会话
  ///
  /// [operation] 当前授权操作
  Future<void> _authorize(CancelToken operation) async {
    final generation = _tinygrailGeneration;
    final identity = _identity;
    if (generation == null || identity == null) return;
    final instanceId = await _auth.readSessionInstanceId(generation);
    if (!_current(operation)) return;
    if (instanceId == null ||
        !await _preferences.hasBotAuthorizationAcknowledgement(
          identity.userId,
          instanceId,
        )) {
      throw const BotApiException(message: '请先确认 MagrailBot 授权');
    }
    if (!_current(operation)) return;
    final credentials = await _auth.readBotAuthorizationCredentials(generation);
    if (!_current(operation)) return;
    final previous = _binding;
    final json = await _repository.request(
      '/auth/app/authorize',
      method: 'POST',
      session: previous,
      cancelToken: operation,
      body: {
        if (credentials.cookie != null) 'cookie': credentials.cookie,
        if (credentials.token != null) 'token': credentials.token,
      },
    );
    if (!_current(operation)) return;
    final token = json['accessToken'];
    final account = json['identity'];
    if (json['state'] != 'valid' ||
        json['tokenType'] != 'Bearer' ||
        account is! Map ||
        account['id'] != identity.userId ||
        token is! String ||
        token.isEmpty) {
      throw const BotApiException(message: '托管授权返回的账户或会话无效');
    }
    final binding = BotSession(
      userId: identity.userId,
      username: identity.name,
      nickname: identity.nickname,
      accessToken: token,
    );
    // 先保存凭据，避免界面已授权但下次进入无法恢复会话
    if (_current(operation)) {
      await _storage.write(_key(identity.userId), token);
      await _applySnapshot(operation, binding, json);
    }
  }

  /// 为有效会话记录前台使用，同一时间只发送一次活跃请求
  Future<void> recordActivity() async {
    final binding = session;
    if (_state != BotSessionState.valid ||
        binding == null ||
        _operation != null ||
        _activityRequest != null ||
        !isCurrent(binding)) {
      return;
    }
    final request = _activityRequest = CancelToken();
    try {
      // 续期由服务端完成，活跃响应中的授权状态可能早于当前会话状态
      await _sendActivity(request, binding);
    } on BotApiException catch (error) {
      if (!request.isCancelled &&
          isCurrent(binding) &&
          const {
            'login-required',
            'login-changed',
            'login-expired',
          }.contains(error.reason)) {
        await _recheckActivitySession(request, binding);
      }
    } finally {
      if (identical(_activityRequest, request)) _activityRequest = null;
    }
  }

  /// 由用户主动重新核验小圣杯授权
  Future<void> refresh() => _run((operation) async {
    final binding = _binding;
    if (binding == null) return;
    final json = await _repository.request(
      '/auth/refresh',
      method: 'POST',
      session: binding,
      body: {},
      cancelToken: operation,
    );
    await _applySnapshot(operation, binding, json);
    if (_current(operation) && _state == BotSessionState.valid) {
      await _activity(operation, binding);
    }
  });

  /// 查询现有会话以处理账户变化或结果未知
  Future<void> recoverAccess() => _run((operation) async {
    final binding = _binding;
    if (binding != null) await _check(operation, binding);
  });

  /// 撤销该账户的全部 Bot 会话并核对未知结果
  Future<bool> revoke() async {
    final generation = _tinygrailGeneration;
    var revoked = false;
    await _run((operation) async {
      final binding = _binding;
      if (binding == null) return;
      try {
        // 每次撤销前都等待持久确认清除，避免下次进入时恢复已撤销的授权
        await _preferences.clearBotAuthorizationAcknowledgement();
      } catch (_) {
        if (_current(operation)) _error = '未发起取消授权，请稍后重试';
        return;
      }
      if (!_current(operation)) return;
      try {
        final json = await _repository.request(
          '/auth/revoke',
          method: 'POST',
          session: binding,
          body: {},
          cancelToken: operation,
        );
        if (json['state'] != 'anonymous') {
          throw const BotApiException(
            message: '暂时无法确认取消授权结果',
            isUnconfirmed: true,
          );
        }
        await _applySnapshot(operation, binding, json);
      } on BotApiException catch (error) {
        if (!error.isUnconfirmed || !_current(operation)) rethrow;
        _state = BotSessionState.unknown;
        await _check(operation, binding);
        if (_current(operation) && _state != BotSessionState.anonymous) rethrow;
      }
      revoked = _current(operation) && _state == BotSessionState.anonymous;
    });
    return revoked &&
        generation != null &&
        _auth.isSessionGenerationCurrent(generation);
  }

  /// 按服务与数字账户隔离当前设备的凭据
  ///
  /// [userId] 已核验的小圣杯账户 ID
  String _key(int userId) =>
      'magrailbot_session_${BotRepository.baseUrl}_$userId';

  /// 查询会话的实际归属与状态
  ///
  /// [operation] 当前会话操作
  /// [binding] 原有设备会话
  Future<void> _check(CancelToken operation, BotSession binding) async {
    final json = await _readSession(operation, binding);
    await _applySnapshot(operation, binding, json);
  }

  /// 读取服务端会话快照
  ///
  /// [request] 用于取消此次查询的标记
  /// [binding] 要查询的设备会话
  Future<Map<String, Object?>> _readSession(
    CancelToken request,
    BotSession binding,
  ) => _repository.request(
    '/auth/session',
    session: binding,
    cancelToken: request,
  );

  /// 查询会话状态，按接口返回的失效结果更新授权状态
  ///
  /// [request] 当前活跃请求的取消标记
  /// [binding] 发起活跃请求时的设备会话
  Future<void> _recheckActivitySession(
    CancelToken request,
    BotSession binding,
  ) async {
    try {
      final json = await _readSession(request, binding);
      if (request.isCancelled || !isCurrent(binding)) return;
      final state = json['state'];
      final account = json['identity'];
      final accountChanged =
          state == 'valid' &&
          account is Map &&
          account['id'] is int &&
          account['id'] != binding.userId;
      if (state == 'anonymous' || state == 'expired' || accountChanged) {
        await _run((operation) => _applySnapshot(operation, binding, json));
      }
    } on BotApiException {
      // 查询失败时保留当前授权状态，等待下次主动使用
    }
  }

  /// 记录主动使用并更新授权状态
  ///
  /// [operation] 当前会话操作
  /// [binding] 已核验设备会话
  Future<void> _activity(CancelToken operation, BotSession binding) async {
    final json = await _sendActivity(operation, binding);
    await _applySnapshot(operation, binding, json);
  }

  /// 向服务端记录一次前台使用并顺延会话期限
  ///
  /// [request] 用于取消此次请求的标记
  /// [binding] 要续期的设备会话
  Future<Map<String, Object?>> _sendActivity(
    CancelToken request,
    BotSession binding,
  ) => _repository.request(
    '/auth/activity',
    method: 'POST',
    session: binding,
    body: {},
    cancelToken: request,
  );

  /// 校验响应账户再发布会话状态，匿名会话移出安全存储
  ///
  /// [operation] 当前会话操作
  /// [binding] 发出请求时的设备会话
  /// [json] Bot 会话快照
  Future<void> _applySnapshot(
    CancelToken operation,
    BotSession binding,
    Map<String, Object?> json,
  ) async {
    if (!_current(operation)) return;
    final state = BotSessionState.values.asNameMap()[json['state']];
    final account = json['identity'];
    if (state == null) {
      throw const BotApiException(message: '托管会话响应格式无效');
    }
    if ((state == BotSessionState.valid || account != null) &&
        (account is! Map || account['id'] != binding.userId)) {
      _binding = null;
      _state = BotSessionState.anonymous;
      await _storage.delete(_key(binding.userId));
      throw const BotApiException(message: '托管会话与当前小圣杯账户不一致');
    }
    _state = state;
    _binding = state == BotSessionState.anonymous ? null : binding;
    if (_binding == null) await _storage.delete(_key(binding.userId));
  }

  /// 串行处理会话操作，拦截旧账户结果并只展示安全错误
  ///
  /// [action] 在当前会话操作中执行的回调
  /// [recoverSessionOnFailure] 入口更新失败后是否回查原有会话
  Future<void> _run(
    Future<void> Function(CancelToken) action, {
    bool recoverSessionOnFailure = false,
  }) async {
    if (_disposed || _operation != null) return;
    _cancelActivity();
    final operation = _operation = CancelToken();
    _error = null;
    notifyListeners();
    try {
      await action(operation);
    } catch (error) {
      if (!_current(operation)) return;
      _error = error is BotApiException ? error.message : '暂时无法处理托管授权，请重试';
      if ((recoverSessionOnFailure ||
              (error is BotApiException &&
                  {
                    'login-required',
                    'login-changed',
                  }.contains(error.reason))) &&
          _binding != null) {
        final previous = _binding!;
        try {
          await _check(operation, previous);
        } catch (_) {
          if (_current(operation)) _state = BotSessionState.unknown;
        }
      } else if (error is BotApiException &&
          error.reason == 'login-expired' &&
          _binding != null) {
        _state = BotSessionState.expired;
      } else if (_binding != null && _state != BotSessionState.expired) {
        _state = BotSessionState.unknown;
      }
    } finally {
      if (_current(operation)) {
        _operation = null;
        notifyListeners();
      }
    }
  }

  /// 判断操作当前是否仍有效
  ///
  /// [operation] 异步请求捕获的操作
  bool _current(CancelToken operation) =>
      !_disposed && identical(operation, _operation);

  /// 取消记录前台使用的请求及随后的会话核验
  void _cancelActivity() {
    _activityRequest?.cancel();
    _activityRequest = null;
  }

  /// 小圣杯账户变更时，取消旧会话尚未完成的操作并清除当前身份
  void _accountChanged() {
    if (_disposed) return;
    final generation = _auth.captureSessionGeneration();
    if (generation != null && _tinygrailGeneration == null) {
      // 授权回调在当前微任务内结束后再读取新账户
      scheduleMicrotask(() => unawaited(enter()));
      return;
    }
    if (_tinygrailGeneration == null || _tinygrailGeneration == generation) {
      return;
    }
    _operation?.cancel();
    _operation = null;
    _cancelActivity();
    _tinygrailGeneration = null;
    _identity = null;
    _binding = null;
    _error = null;
    _state = BotSessionState.anonymous;
    notifyListeners();
  }

  /// 移除账户监听，取消尚未完成的会话操作和活跃请求
  @override
  void dispose() {
    _disposed = true;
    _auth.sessionChanges.removeListener(_accountChanged);
    _operation?.cancel();
    _cancelActivity();
    super.dispose();
  }
}
