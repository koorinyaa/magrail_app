import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:magrail_app/core/auth/bangumi_mirror_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 本地偏好设置
class AppPreferences extends ChangeNotifier {
  /// 创建本地偏好设置
  ///
  /// [_preferences] SharedPreferences 实例
  /// [botAuthorizationFile] 使用 Bot 授权时提供的持久记录文件
  AppPreferences(this._preferences, {this._botAuthorizationFile})
    : _useBangumiMirror = _preferences.getBool(_useBangumiMirrorKey) ?? false,
      _customBangumiMirrorHost = _preferences.getString(_bangumiMirrorHostKey);

  final SharedPreferences _preferences;
  final File? _botAuthorizationFile;

  /// 读取该账户近期对战的恢复记录
  ///
  /// [owner] 对战大厅返回的账户 ID
  String? readDuelProgress(int owner) =>
      _preferences.getString('duel_progress_$owner');

  /// 保存该账户近期对战的恢复记录
  ///
  /// [owner] 对战大厅返回的账户 ID
  /// [value] 要保存的恢复资料
  Future<void> saveDuelProgress(int owner, String value) async {
    if (!await _preferences.setString('duel_progress_$owner', value)) {
      throw StateError('无法保存对战进度');
    }
  }

  /// 读取角色实际流通缓存
  ///
  /// [characterId] 角色 ID
  String? readCharacterCirculation(int characterId) {
    return _preferences.getString('character_circulation_$characterId');
  }

  /// 保存角色实际流通缓存并检查持久化结果
  ///
  /// [characterId] 角色 ID
  /// [value] 完整计算结果的 JSON，空值表示删除
  Future<void> saveCharacterCirculation(int characterId, String? value) async {
    final key = 'character_circulation_$characterId';
    final saved = value == null
        ? await _preferences.remove(key)
        : await _preferences.setString(key, value);
    if (!saved) throw StateError('实际流通缓存保存失败');
  }

  static const _prefersDarkModeKey = 'prefers_dark_mode';
  static const _themeModeKey = 'theme_mode';
  static const _useBangumiMirrorKey = 'use_bangumi_mirror';
  static const _bangumiMirrorHostKey = 'bangumi_custom_mirror_host';
  // 镜像设置写入成功后才用于请求，避免保存失败时提前切换域名
  bool _useBangumiMirror;
  String? _customBangumiMirrorHost;
  bool _isSavingMirror = false;
  String _defaultBangumiMirrorHost = BangumiMirrorConfig.defaultHost;
  static const _currentUserAssetsCacheKey = 'tinygrail_current_user_assets';
  static const _currentUserCharaOverviewCacheKey =
      'tinygrail_current_user_chara_overview';
  static const _refineRankingPreviewCacheKey =
      'tinygrail_refine_ranking_preview';
  // 缓存清理与保存按调用顺序落盘，避免旧清理覆盖新榜单
  Future<void> _refineRankingPreviewWrite = Future<void>.value();
  static const _characterDetailHistoryCacheKey =
      'tinygrail_character_detail_history';
  static const _hiddenFeaturesEnabledKey = 'hidden_features_enabled';
  static const _revealPrivateUserHoldingsEnabledKey =
      'reveal_private_user_holdings_enabled';
  static const _useLiquidGlassKey = 'use_liquid_glass';
  static const _showBotActionKey = 'show_bot_action';

  /// 精炼结算动效开关在本地偏好设置中的 key
  static const _templeRefineAnimationEnabledKey =
      'temple_refine_animation_enabled';
  static const _lastPromptedReleaseTagKey = 'last_prompted_release_tag';
  static const _lastPromptedReleaseTagSavedAtKey =
      'last_prompted_release_tag_saved_at';
  static const _lastActivityReportKey = 'last_activity_report_key';
  static const _clipboardDetailStateKey = 'clipboard_detail_state';
  // 读取和内部复制共用一条记录，按调用顺序保存以免旧写入覆盖新内容
  static Future<void> _clipboardStateWrite = Future<void>.value();

  /// 最近一次剪切板内容摘要及处理状态，记录无效时返回空值
  ({String fingerprint, bool isHandled})? get clipboardDetailState {
    try {
      final value = _preferences.getString(_clipboardDetailStateKey);
      if (value == null) return null;
      final json = jsonDecode(value);
      if (json is! Map<String, dynamic>) return null;
      final fingerprint = json['fingerprint'];
      final isHandled = json['isHandled'];
      if (fingerprint is! String ||
          !RegExp(r'^[0-9a-f]{64}$').hasMatch(fingerprint) ||
          isHandled is! bool) {
        return null;
      }
      return (fingerprint: fingerprint, isHandled: isHandled);
    } catch (_) {
      // 损坏的去重记录不阻止后续读取和提示
      return null;
    }
  }

  /// 覆盖保存剪切板去重记录并检查持久化结果
  ///
  /// [fingerprint] 最近读取或内部复制的内容摘要
  /// [isHandled] 是否已展示确认面板或由应用内部复制
  Future<void> saveClipboardDetailState({
    required String fingerprint,
    required bool isHandled,
  }) {
    final value = jsonEncode({
      'fingerprint': fingerprint,
      'isHandled': isHandled,
    });
    final saving = _clipboardStateWrite.then((_) async {
      final saved = await _preferences.setString(
        _clipboardDetailStateKey,
        value,
      );
      if (!saved) throw StateError('剪切板去重记录保存失败');
    });
    _clipboardStateWrite = saving.then<void>((_) {}, onError: (Object _) {});
    return saving;
  }

  /// 读取应用主题模式
  ThemeMode get themeMode {
    final value = _preferences.getString(_themeModeKey);
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => _legacyThemeMode,
    };
  }

  /// 保存应用主题模式
  ///
  /// [value] 应用主题模式
  Future<void> setThemeMode(ThemeMode value) {
    return _preferences.setString(_themeModeKey, value.name);
  }

  /// 读取旧版深色模式偏好
  ThemeMode get _legacyThemeMode {
    final prefersDarkMode = _preferences.getBool(_prefersDarkModeKey);
    if (prefersDarkMode == null) {
      return ThemeMode.system;
    }

    return prefersDarkMode ? ThemeMode.dark : ThemeMode.light;
  }

  /// 是否启用 Bangumi 镜像，关闭时使用 Bangumi 源站，小圣杯图片 CDN 不受影响
  bool get useBangumiMirror => _useBangumiMirror;

  /// 最近有效配置中的默认镜像域名
  String get defaultBangumiMirrorHost => _defaultBangumiMirrorHost;

  /// 自定义地址优先，未设置时使用最近有效的默认地址
  String get effectiveBangumiMirrorHost =>
      BangumiMirrorConfig.normalizeHost(bangumiMirrorHost) ??
      defaultBangumiMirrorHost;

  /// 更新已通过校验的默认配置，不覆盖自定义域名
  ///
  /// [host] 从本地缓存或远端配置读取的域名
  void updateDefaultBangumiMirrorHost(String host) {
    final normalized = BangumiMirrorConfig.normalizeHost(host);
    if (normalized == null || normalized == _defaultBangumiMirrorHost) {
      return;
    }
    _defaultBangumiMirrorHost = normalized;
    notifyListeners();
  }

  /// 保存镜像总开关，不改变已保存的自定义地址
  ///
  /// [value] 是否启用镜像
  Future<void> setUseBangumiMirror(bool value) async {
    if (_isSavingMirror) {
      throw StateError('镜像设置正在保存');
    }
    _isSavingMirror = true;
    final previousValue = _useBangumiMirror;
    try {
      final saved = await _preferences.setBool(_useBangumiMirrorKey, value);
      if (!saved) {
        throw StateError('保存镜像开关失败');
      }
      _useBangumiMirror = value;
    } catch (_) {
      await _preferences.setBool(_useBangumiMirrorKey, previousValue);
      rethrow;
    } finally {
      _isSavingMirror = false;
      notifyListeners();
    }
  }

  /// 读取用户保存的自定义域名，未设置时为空
  String? get bangumiMirrorHost {
    return _customBangumiMirrorHost;
  }

  /// 保存自定义镜像域名，空字符串清除覆盖并恢复默认地址
  ///
  /// [value] 自定义域名，空字符串表示使用默认配置
  Future<void> setBangumiMirrorHost(String value) async {
    final host = BangumiMirrorConfig.normalizeHost(value);
    if (value.trim().isNotEmpty && host == null) {
      throw ArgumentError('无效的镜像地址');
    }
    if (_isSavingMirror) {
      throw StateError('镜像设置正在保存');
    }
    _isSavingMirror = true;
    final previousHost = bangumiMirrorHost;
    try {
      final saved = host == null
          ? await _preferences.remove(_bangumiMirrorHostKey)
          : await _preferences.setString(_bangumiMirrorHostKey, host);
      if (!saved) {
        throw StateError('保存镜像地址失败');
      }
      _customBangumiMirrorHost = host;
    } catch (_) {
      if (previousHost == null) {
        await _preferences.remove(_bangumiMirrorHostKey);
      } else {
        await _preferences.setString(_bangumiMirrorHostKey, previousHost);
      }
      rethrow;
    } finally {
      _isSavingMirror = false;
      notifyListeners();
    }
  }

  /// 读取当前登录用户资产缓存
  String? get currentUserAssetsCache {
    return _preferences.getString(_currentUserAssetsCacheKey);
  }

  /// 保存当前登录用户资产缓存
  ///
  /// [value] 序列化后的用户资产数据
  Future<void> setCurrentUserAssetsCache(String value) {
    return _preferences.setString(_currentUserAssetsCacheKey, value);
  }

  /// 清除当前登录用户资产缓存
  Future<void> clearCurrentUserAssetsCache() {
    return _preferences.remove(_currentUserAssetsCacheKey);
  }

  /// 读取当前登录用户角色资产预览缓存
  String? get currentUserCharaOverviewCache {
    return _preferences.getString(_currentUserCharaOverviewCacheKey);
  }

  /// 保存当前登录用户角色资产预览缓存
  ///
  /// [value] 序列化后的角色资产预览数据
  Future<void> setCurrentUserCharaOverviewCache(String value) {
    return _preferences.setString(_currentUserCharaOverviewCacheKey, value);
  }

  /// 清除当前登录用户角色资产预览缓存
  Future<void> clearCurrentUserCharaOverviewCache() {
    return _preferences.remove(_currentUserCharaOverviewCacheKey);
  }

  /// 读取精炼排行预览缓存
  String? get refineRankingPreviewCache {
    return _preferences.getString(_refineRankingPreviewCacheKey);
  }

  /// 顺序保存精炼排行预览缓存，写入失败时传递异常
  ///
  /// [value] 序列化后的精炼排行预览，空值表示清除缓存
  Future<void> saveRefineRankingPreviewCache(String? value) {
    final saving = _refineRankingPreviewWrite.then((_) async {
      final saved = value == null
          ? await _preferences.remove(_refineRankingPreviewCacheKey)
          : await _preferences.setString(_refineRankingPreviewCacheKey, value);
      if (!saved) throw StateError('精炼排行缓存保存失败');
    });
    _refineRankingPreviewWrite = saving.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    return saving;
  }

  /// 读取角色详情打开历史缓存
  String? get characterDetailHistoryCache {
    return _preferences.getString(_characterDetailHistoryCacheKey);
  }

  /// 保存角色详情打开历史缓存
  ///
  /// [value] 序列化后的角色详情打开历史
  Future<void> setCharacterDetailHistoryCache(String value) {
    return _preferences.setString(_characterDetailHistoryCacheKey, value);
  }

  /// 清除角色详情打开历史缓存
  Future<void> clearCharacterDetailHistoryCache() {
    return _preferences.remove(_characterDetailHistoryCacheKey);
  }

  /// 隐藏功能开关是否已在关于页解锁
  bool get hiddenFeaturesEnabled {
    return _preferences.getBool(_hiddenFeaturesEnabledKey) ?? false;
  }

  /// 保存隐藏功能开关的解锁状态
  ///
  /// [value] 是否已解锁隐藏功能开关
  Future<void> setHiddenFeaturesEnabled(bool value) {
    return _preferences.setBool(_hiddenFeaturesEnabledKey, value);
  }

  /// 隐藏功能的开关状态，沿用未公开用户持股的保存值
  bool get revealPrivateUserHoldingsEnabled {
    return _preferences.getBool(_revealPrivateUserHoldingsEnabledKey) ?? false;
  }

  /// 是否已解锁并开启隐藏功能
  bool get canUseHiddenFeatures =>
      hiddenFeaturesEnabled && revealPrivateUserHoldingsEnabled;

  /// 保存隐藏功能的开关状态
  ///
  /// [value] 是否启用已解锁的隐藏功能
  Future<void> setRevealPrivateUserHoldingsEnabled(bool value) {
    return _preferences.setBool(_revealPrivateUserHoldingsEnabledKey, value);
  }

  /// 读取液态玻璃开关状态
  bool get useLiquidGlass {
    return _preferences.getBool(_useLiquidGlassKey) ?? true;
  }

  /// 保存液态玻璃开关状态
  ///
  /// [value] 是否启用液态玻璃
  Future<void> setUseLiquidGlass(bool value) {
    return _preferences.setBool(_useLiquidGlassKey, value);
  }

  /// 读取 Bot 入口显示状态
  bool get showBotAction {
    return _preferences.getBool(_showBotActionKey) ?? false;
  }

  /// 保存 Bot 入口显示状态
  ///
  /// [value] 是否在当前用户页显示 Bot 入口
  Future<void> setShowBotAction(bool value) {
    return _preferences.setBool(_showBotActionKey, value);
  }

  /// 从持久存储核对当前登录是否已确认 Bot 授权
  ///
  /// [userId] 已核验的小圣杯数字账户 ID
  /// [sessionInstanceId] 当前持久的小圣杯登录标识
  Future<bool> hasBotAuthorizationAcknowledgement(
    int userId,
    String sessionInstanceId,
  ) async {
    final file = _botAuthorizationFile;
    if (file == null) return false;
    try {
      return await file.readAsString(encoding: latin1) ==
          '$userId:$sessionInstanceId';
    } on PathNotFoundException {
      return false;
    }
  }

  /// 保存当前登录期间的 Bot 授权确认
  ///
  /// [userId] 已核验的小圣杯数字账户 ID
  /// [sessionInstanceId] 当前持久的小圣杯登录标识
  Future<void> acknowledgeBotAuthorization(
    int userId,
    String sessionInstanceId,
  ) {
    return _writeBotAuthorizationAcknowledgement('$userId:$sessionInstanceId');
  }

  /// 清除 Bot 授权确认并核对持久存储，以便发起远端撤销
  Future<void> clearBotAuthorizationAcknowledgement() {
    return _writeBotAuthorizationAcknowledgement('');
  }

  /// 等待记录写入磁盘并回读核对，避免进程退出后恢复已撤销的同意
  ///
  /// [value] 账户 ID 与持久登录标识，空字符串表示未确认
  Future<void> _writeBotAuthorizationAcknowledgement(String value) async {
    final file = _botAuthorizationFile;
    if (file == null) throw StateError('Bot 授权记录不可用');
    await file.writeAsString(value, flush: true);
    if (await file.readAsString() != value) {
      throw StateError('更新 Bot 授权记录失败');
    }
  }

  /// 读取精炼结算动效开关，未设置时默认启用
  bool get templeRefineAnimationEnabled {
    return _preferences.getBool(_templeRefineAnimationEnabledKey) ?? true;
  }

  /// 保存精炼结算动效开关，写入成功后通知监听者
  ///
  /// [value] 是否启用圣殿精炼结算动效
  Future<void> setTempleRefineAnimationEnabled(bool value) async {
    final saved = await _preferences.setBool(
      _templeRefineAnimationEnabledKey,
      value,
    );
    if (!saved) {
      throw StateError('保存精炼动效设置失败');
    }
    notifyListeners();
  }

  /// 读取上次暂缓更新的版本标签
  String? get lastPromptedReleaseTag {
    return _preferences.getString(_lastPromptedReleaseTagKey);
  }

  /// 读取上次暂缓更新的时间
  int? get lastPromptedReleaseTagSavedAtMilliseconds {
    return _preferences.getInt(_lastPromptedReleaseTagSavedAtKey);
  }

  /// 保存暂缓更新的版本标签和时间
  ///
  /// [tagName] Release 标签名
  /// [savedAt] 保存时间
  Future<void> setLastPromptedReleaseTag({
    required String tagName,
    required DateTime savedAt,
  }) async {
    await _preferences.setString(_lastPromptedReleaseTagKey, tagName);
    await _preferences.setInt(
      _lastPromptedReleaseTagSavedAtKey,
      savedAt.millisecondsSinceEpoch,
    );
  }

  /// 清除暂缓更新的版本标签和时间
  Future<void> clearLastPromptedReleaseTag() async {
    await _preferences.remove(_lastPromptedReleaseTagKey);
    await _preferences.remove(_lastPromptedReleaseTagSavedAtKey);
  }

  /// 读取上次成功活跃上报的去重键
  String? get lastActivityReportKey {
    return _preferences.getString(_lastActivityReportKey);
  }

  /// 保存成功活跃上报的去重键
  ///
  /// [value] UTC+8 日期、账号、平台和版本组成的去重键
  Future<void> setLastActivityReportKey(String value) {
    return _preferences.setString(_lastActivityReportKey, value);
  }
}
