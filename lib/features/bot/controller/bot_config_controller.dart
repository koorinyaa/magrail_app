import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:magrail_app/features/bot/controller/bot_session_controller.dart';
import 'package:magrail_app/features/bot/model/bot_models.dart';
import 'package:magrail_app/features/bot/model/bot_session.dart';
import 'package:magrail_app/features/bot/model/bot_task_config.dart';
import 'package:magrail_app/features/bot/repository/bot_repository.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';

/// 当前 Bot 账户的配置草稿、角色权限与写入状态
class BotConfigController extends ChangeNotifier {
  /// 创建配置控制器并监听账户变化
  ///
  /// [sessions] 当前账户的 Bot 会话
  /// [repository] Bot 接口仓库
  /// [users] 已拥有圣殿的查询仓库
  BotConfigController(this.sessions, this.repository, this.users) {
    sessions.addListener(_sessionChanged);
  }

  /// 当前账户的 Bot 会话控制器
  final BotSessionController sessions;

  /// Bot 接口仓库
  final BotRepository repository;

  /// 小圣杯查询仓库
  final UserRepository users;

  BotSession? _binding;
  CancelToken _requests = CancelToken();
  bool _disposed = false;
  bool _loaded = false;
  bool _loading = false;
  bool _saving = false;
  bool _toggling = false;
  bool _rebuildDraft = false;
  bool _verifyPendingWrite = false;
  int _draftPermissionVersion = 0;
  String? _role;
  bool _banned = false;
  bool _enabled = false;
  String? _scope;
  String? _message;
  DateTime? _savedAt;
  BotTaskConfig? _baseline;
  BotTaskConfig? _draft;

  /// 当前账户可保留的配置草稿
  BotTaskConfig? get draft => _draft;

  /// 当前账户最后一次经服务端确认的配置，用于核对草稿中的变化
  BotTaskConfig? get savedConfig => _baseline;

  /// 当前已确认配置的保存时间，默认配置尚未保存
  DateTime? get savedAt => _savedAt;

  /// 服务端确认的当前账户角色
  String? get role => _role;

  /// 当前账户是否被封禁
  bool get banned => _banned;

  /// 托管总开关最后确认状态
  bool get automationEnabled => _enabled;

  /// 当前正在读取配置
  bool get loading => _loading;

  /// 当前正在提交配置
  bool get saving => _saving;

  /// 当前正在提交总开关
  bool get toggling => _toggling;

  /// 当前配置与权限提示
  String? get message => _message;

  /// 是否允许从当前权限下重新建立配置草稿
  bool get requiresNewDraft => _rebuildDraft;

  /// 已核对权限的版本，供已打开的编辑抽屉识别权限变化
  int get draftPermissionVersion => _draftPermissionVersion;

  /// 当前草稿是否含未保存设置
  bool get dirty =>
      _draft != null &&
      _baseline != null &&
      jsonEncode(_draft!.toJson(charityOnly: _scope == 'charity')) !=
          jsonEncode(_baseline!.toJson(charityOnly: _scope == 'charity'));

  /// 当前账户能否修改本地草稿，前台会话续期期间仍可编辑
  bool get canChangeDraft {
    final binding = _binding;
    return binding != null &&
        sessions.isCurrent(binding) &&
        sessions.state == BotSessionState.valid &&
        _loaded &&
        !_loading &&
        !_saving &&
        !_toggling &&
        !_rebuildDraft &&
        !_verifyPendingWrite &&
        !_banned;
  }

  /// 当前会话能否保存配置或修改托管总开关
  bool get editable => canChangeDraft && !sessions.isBusy;

  /// 更新草稿中的用户操作结果并确认是否接受
  ///
  /// [value] 编辑器返回的新配置草稿
  bool change(BotTaskConfig value) {
    if (!canChangeDraft) return false;
    _draft = value;
    notifyListeners();
    return true;
  }

  /// 恢复本页最后核对的配置，不提交网络请求
  void restoreDraft() {
    final baseline = _baseline;
    if (baseline != null && dirty) change(baseline);
  }

  /// 核对当前 Bot 会话，会话变化时取消旧请求，并按账户决定是否保留草稿
  void _sessionChanged() {
    final session = sessions.session;
    final previous = _binding;
    if (session == null &&
        previous != null &&
        sessions.userId == previous.userId &&
        (sessions.state == BotSessionState.expired ||
            sessions.state == BotSessionState.anonymous)) {
      _requests.cancel();
      _requests = CancelToken();
      _loading = _saving = _toggling = _loaded = false;
      notifyListeners();
      return;
    }
    if (!identical(_binding, session)) {
      final keepDraft = session != null && session.userId == previous?.userId;
      _requests.cancel();
      _requests = CancelToken();
      _binding = session;
      _loaded = _loading = _saving = _toggling = false;
      if (!keepDraft) {
        _resetConfiguration();
      }
      if (session != null && !sessions.isBusy) refresh();
    } else if (session != null &&
        !_loaded &&
        !_loading &&
        !sessions.isBusy &&
        _message == null) {
      refresh();
    }
    notifyListeners();
  }

  /// 本机撤销成功后丢弃当前账户草稿，避免退出时再次提示保存
  ///
  /// [userId] 已确认撤销的数字账户
  void discardAfterRevocation(int userId) {
    if (sessions.userId != userId ||
        sessions.state != BotSessionState.anonymous) {
      return;
    }
    _requests.cancel();
    _requests = CancelToken();
    _binding = null;
    _loading = _saving = _toggling = _loaded = false;
    _resetConfiguration();
    notifyListeners();
  }

  /// 清空旧账户的草稿、基线和权限
  void _resetConfiguration() {
    _draft = _baseline = null;
    _savedAt = null;
    _scope = _role = _message = null;
    _banned = _enabled = _rebuildDraft = _verifyPendingWrite = false;
    _draftPermissionVersion += 1;
  }

  /// 读取账户权限与托管配置，默认保留未保存草稿
  ///
  /// [replaceDraft] 是否用服务器配置重建编辑草稿
  Future<void> refresh({bool replaceDraft = false}) async {
    final binding = _binding;
    if (binding == null ||
        _loading ||
        _saving ||
        _toggling ||
        !sessions.isCurrent(binding)) {
      return;
    }
    final request = _requests;
    final keepDraft = (dirty || _rebuildDraft) && !replaceDraft;
    _loading = true;
    _message = null;
    notifyListeners();
    try {
      final access = await repository.request(
        '/bot/access',
        session: binding,
        cancelToken: request,
      );
      if (!_isCurrent(binding, request)) return;
      _applyAccess(access);
      if (sessions.state != BotSessionState.valid || _banned) {
        _loaded = false;
        return;
      }
      final results = await Future.wait([
        repository.request(
          '/bot/config',
          session: binding,
          cancelToken: request,
        ),
        repository.request(
          '/bot/automation',
          session: binding,
          cancelToken: request,
        ),
      ]);
      if (!_isCurrent(binding, request)) return;
      final record = results[0];
      final config = _parseConfig(record, binding);
      _enabled = _parseAutomation(results[1], binding);
      final scope = _role == 'charity' ? 'charity' : 'full';
      _rebuildDraft = keepDraft && (_rebuildDraft || _scope != scope);
      if (!keepDraft) {
        _baseline = _draft = config;
        _savedAt = _parseSavedAt(record);
        _scope = scope;
      } else if (_verifyPendingWrite && !_rebuildDraft) {
        _baseline = config;
        _savedAt = _parseSavedAt(record);
      }
      _verifyPendingWrite = false;
      _loaded = true;
    } catch (error) {
      if (_isCurrent(binding, request)) {
        _loaded = false;
        await _handleFailure(error);
      }
    } finally {
      if (_isCurrent(binding, request)) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// 直接保存当前草稿并采用服务器实际保存的配置
  Future<bool> save() async {
    final binding = _binding;
    final draft = _draft;
    final scope = _scope;
    if (binding == null || draft == null || scope == null || !editable)
      return false;
    final request = _requests;
    _saving = true;
    _message = null;
    notifyListeners();
    var readBack = false;
    try {
      final json = await repository.request(
        '/bot/config',
        method: 'PUT',
        session: binding,
        configScope: scope,
        cancelToken: request,
        body: draft.toJson(charityOnly: scope == 'charity'),
      );
      if (!_isCurrent(binding, request)) return false;
      _baseline = _draft = _parseConfig(json, binding);
      _savedAt = _parseSavedAt(json);
      return true;
    } catch (error) {
      if (!_isCurrent(binding, request)) return false;
      readBack =
          error is! BotApiException ||
          error.isUnconfirmed ||
          error.reason == 'forbidden' ||
          error.reason == 'config-changed';
      _verifyPendingWrite = readBack;
      if (error is BotApiException && error.reason == 'config-changed') {
        _rebuildDraft = true;
      }
      await _handleFailure(error);
      return false;
    } finally {
      if (_isCurrent(binding, request)) {
        _saving = false;
        notifyListeners();
        if (readBack) await _verifyWrite(binding, request);
      }
    }
  }

  /// 独立写入托管总开关，保留当前编辑草稿
  ///
  /// [enabled] 用户确认后的托管总开关
  Future<bool> setAutomation(bool enabled) async {
    final binding = _binding;
    if (binding == null || !editable) return false;
    final request = _requests;
    _toggling = true;
    _message = null;
    notifyListeners();
    var readBack = false;
    try {
      final json = await repository.request(
        '/bot/automation',
        method: 'PUT',
        session: binding,
        cancelToken: request,
        body: {'enabled': enabled},
      );
      if (!_isCurrent(binding, request)) return false;
      _enabled = _parseAutomation(json, binding);
      return true;
    } catch (error) {
      if (!_isCurrent(binding, request)) return false;
      readBack =
          error is! BotApiException ||
          error.isUnconfirmed ||
          error.reason == 'forbidden' ||
          error.reason == 'config-changed';
      _verifyPendingWrite = readBack;
      await _handleFailure(error);
      return false;
    } finally {
      if (_isCurrent(binding, request)) {
        _toggling = false;
        notifyListeners();
        if (readBack) await _verifyWrite(binding, request);
      }
    }
  }

  /// 读取最近使用记录并按角色 ID 筛选仍持有的圣殿
  Future<List<BotTempleOption>> loadRecentTemples() async {
    final binding = _binding;
    if (binding == null) return [];
    final request = _requests;
    final data = await repository.request(
      '/bot/temples/recent',
      session: binding,
      cancelToken: request,
    );
    if (!_isCurrent(binding, request)) return [];
    _checkOwner(data, binding);
    final raw = data['items'];
    if (raw is! List) throw const FormatException('最近使用圣殿格式无效');
    final candidates = <int>{};
    for (final item in raw) {
      if (item is! Map ||
          item['characterId'] is! String ||
          item['name'] is! String) {
        throw const FormatException('最近使用圣殿格式无效');
      }
      final id = int.tryParse(item['characterId'] as String);
      if (id != null && id > 0) candidates.add(id);
    }
    if (candidates.isEmpty) return [];
    final temples = await users.fetchUserTemplePage(
      username: binding.username,
      characterIds: candidates.toList(),
      requireComplete: true,
    );
    if (!_isCurrent(binding, request)) return [];
    if (temples.items.any((temple) => temple.userId != binding.userId)) {
      throw const FormatException('最近使用圣殿的账户不一致');
    }
    final byId = {
      for (final temple in temples.items) temple.characterId: temple,
    };
    return [
      for (final id in candidates)
        if (byId[id] case final temple?) BotTempleOption.fromUserTemple(temple),
    ];
  }

  /// 读取当前账户按发送时间倒序排列的道具目标历史
  ///
  /// [task] 提供历史接口的虚空道标或鲤鱼之眼任务
  Future<Map<int, String>> loadRecentTargets(BotTask task) async {
    final path = switch (task) {
      BotTask.guidepost => '/bot/guidepost/targets/recent',
      BotTask.fisheye => '/bot/fisheye/targets/recent',
      _ => throw ArgumentError.value(task, 'task'),
    };
    final binding = _binding;
    final request = _requests;
    final roleAtRequest = _role;
    if (binding == null ||
        sessions.state != BotSessionState.valid ||
        !_isCurrent(binding, request)) {
      throw StateError('当前托管会话不可用');
    }
    if (roleAtRequest == null || roleAtRequest == 'charity' || _banned) {
      throw StateError('当前账户无法查看目标历史');
    }

    final Map<String, Object?> data;
    try {
      data = await repository.request(
        path,
        session: binding,
        cancelToken: request,
      );
    } on BotApiException catch (error) {
      if (_isCurrent(binding, request)) {
        if (error.statusCode == 401 ||
            error.reason == 'login-changed' ||
            error.reason == 'account-mismatch') {
          await sessions.recoverAccess();
        } else if (error.statusCode == 403) {
          await refresh();
        }
      }
      rethrow;
    }
    if (!_isCurrent(binding, request) || _role != roleAtRequest || _banned) {
      throw StateError('当前托管账户已变化');
    }
    _checkOwner(data, binding);

    final raw = data['items'];
    // 接口最多返回 20 条，插入顺序即服务端的发送时间顺序
    if (raw is! List || raw.length > 20) {
      throw const FormatException('最近使用角色格式无效');
    }
    final history = <int, String>{};
    for (final item in raw) {
      final rawId = item is Map ? item['characterId'] : null;
      final name = item is Map ? item['name'] : null;
      final id = rawId is String ? int.tryParse(rawId, radix: 10) : null;
      if (id == null ||
          id <= 0 ||
          id.toString() != rawId ||
          name is! String ||
          history.containsKey(id)) {
        throw const FormatException('最近使用角色格式无效');
      }
      history[id] = name;
    }
    return history;
  }

  /// 获取道标图鉴统计
  Future<Map<String, Object?>> loadGuidepostCollection() async {
    final binding = _binding;
    if (binding == null) return {};
    final request = _requests;
    final data = await repository.request(
      '/bot/guidepost/collection',
      session: binding,
      cancelToken: request,
    );
    if (!_isCurrent(binding, request)) return {};
    _checkOwner(data, binding);
    return data;
  }

  /// 核对读取权限及未知写入结果，保留原操作提示
  ///
  /// [binding] 发起写入时的会话
  /// [request] 当前配置请求的取消标记
  Future<void> _verifyWrite(BotSession binding, CancelToken request) async {
    final original = _message;
    await refresh();
    if (_isCurrent(binding, request) && _message == null) {
      _message = original;
      notifyListeners();
    }
  }

  /// 转换服务失败并对已变化的会话重新核对
  ///
  /// [error] 请求 Bot 接口或解析响应时发生的异常
  Future<void> _handleFailure(Object error) async {
    _message = error is BotApiException ? error.message : '暂时无法确认托管配置，请刷新核对';
    if (error is BotApiException &&
        (error.reason == 'login-changed' ||
            error.reason == 'login-expired' ||
            error.reason == 'login-required')) {
      await sessions.recoverAccess();
    }
  }

  /// 解析当前账户可管理的任务范围
  ///
  /// [data] 服务端返回的权限对象
  void _applyAccess(Map<String, Object?> data) {
    final role = data['role'];
    final banned = data['banned'];
    if (role is! String ||
        !const {'user', 'admin', 'charity'}.contains(role) ||
        banned is! bool) {
      throw const FormatException('托管权限格式无效');
    }
    if (role != _role || banned != _banned) {
      _draftPermissionVersion += 1;
    }
    _role = role;
    _banned = banned;
  }

  /// 从指定账户的返回记录中读取托管配置
  ///
  /// [data] 配置记录
  /// [binding] 请求绑定账户
  BotTaskConfig _parseConfig(Map<String, Object?> data, BotSession binding) {
    _checkOwner(data, binding);
    final config = data['config'];
    if (config is! Map<String, Object?>)
      throw const FormatException('托管配置格式无效');
    return BotTaskConfig.fromJson(config);
  }

  /// 读取与已核对配置对应的保存时间
  ///
  /// [data] 服务端返回的配置记录
  DateTime? _parseSavedAt(Map<String, Object?> data) {
    final value = data['updatedAt'];
    return value is String ? DateTime.tryParse(value) : null;
  }

  /// 从指定账户的返回记录中读取托管总开关
  ///
  /// [data] 总开关记录
  /// [binding] 请求绑定账户
  bool _parseAutomation(Map<String, Object?> data, BotSession binding) {
    _checkOwner(data, binding);
    final enabled = data['enabled'];
    if (enabled is! bool) throw const FormatException('托管开关格式无效');
    return enabled;
  }

  /// 校验服务器响应的数字账户归属
  ///
  /// [data] 带账户归属的业务响应
  /// [binding] 请求捕获的当前会话
  void _checkOwner(Map<String, Object?> data, BotSession binding) {
    if (data['userId'] != binding.userId)
      throw const FormatException('托管账户已变化');
  }

  /// 判断读取或写入结果是否仍属于当前页面账户
  ///
  /// [binding] 发出请求时捕获的会话
  /// [request] 发出请求时捕获的取消标记
  bool _isCurrent(BotSession binding, CancelToken request) =>
      !_disposed &&
      identical(request, _requests) &&
      sessions.isCurrent(binding);

  /// 移除会话监听并取消尚未完成的配置请求
  @override
  void dispose() {
    _disposed = true;
    sessions.removeListener(_sessionChanged);
    _requests.cancel();
    super.dispose();
  }
}
