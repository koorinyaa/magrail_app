import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:magrail_app/features/bot/controller/bot_config_controller.dart';
import 'package:magrail_app/features/bot/model/bot_session.dart';
import 'package:magrail_app/features/bot/model/bot_task_config.dart';

import 'bot_lookup_service.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_task_editor_basic_sections.dart';
import 'bot_task_editor_magic_sections.dart';
import 'bot_task_editor_temple_sections.dart';
import 'bot_ui_tokens.dart';

/// 打开任务编辑抽屉时捕获的账户会话与权限绑定快照
class _BotSessionBinding {
  /// 创建会话与权限绑定快照
  ///
  /// [session] 打开抽屉时捕获的 Bot 会话
  /// [role] 打开抽屉时捕获的账户角色
  /// [permissionVersion] 打开抽屉时的权限版本
  /// [lookupIdentity] 打开抽屉时捕获的小圣杯查询会话标识
  const _BotSessionBinding({
    required this.session,
    required this.role,
    required this.permissionVersion,
    required this.lookupIdentity,
  });

  final BotSession session;
  final String role;
  final int permissionVersion;
  final Object lookupIdentity;

  /// 判断打开抽屉时捕获的会话、角色与查询绑定是否仍然有效
  ///
  /// [config] 当前配置控制器
  /// [lookup] 小圣杯查询服务
  bool isCurrent({
    required BotConfigController config,
    required BotLookupService lookup,
  }) {
    return config.sessions.isCurrent(session) &&
        config.role == role &&
        config.draftPermissionVersion == permissionVersion &&
        lookup.isSessionIdentityCurrent(lookupIdentity);
  }
}

/// 打开托管任务的设置抽屉，修改即时写入配置页草稿
///
/// [context] 当前组件树上下文
/// [task] 正在编辑的任务类型
/// [initialSettings] 初始任务设置字典
/// [charityOnly] 是否为公益账号模式
/// [config] 配置控制器，用于读取最近使用圣殿与图鉴进度
/// [lookup] 小圣杯查询服务
/// [onChanged] 将当前完整任务设置写入配置页草稿的回调
Future<void> showBotTaskEditorSheet(
  BuildContext context, {
  required BotTask task,
  required Map<String, Object?> initialSettings,
  required bool charityOnly,
  required BotConfigController config,
  required BotLookupService lookup,
  required BotDraftChange<Map<String, Object?>> onChanged,
}) {
  final session = config.sessions.session;
  final role = config.role;
  final lookupIdentity = lookup.currentSessionIdentity;
  if (session == null ||
      role == null ||
      lookupIdentity == null ||
      !config.sessions.isCurrent(session) ||
      !lookup.isSessionIdentityCurrent(lookupIdentity)) {
    return Future<void>.value();
  }
  final binding = _BotSessionBinding(
    session: session,
    role: role,
    permissionVersion: config.draftPermissionVersion,
    lookupIdentity: lookupIdentity,
  );
  return showBotDraftSheet<void>(
    context,
    barrierDismissible: false,
    editor: (
      config: config,
      isCurrent: () => binding.isCurrent(config: config, lookup: lookup),
    ),
    builder: (sheetContext) => _BotTaskEditorSheet(
      task: task,
      initialSettings: initialSettings,
      charityOnly: charityOnly,
      config: config,
      lookup: lookup,
      binding: binding,
      onChanged: onChanged,
    ),
  );
}

/// 单个托管任务编辑抽屉主体
class _BotTaskEditorSheet extends StatefulWidget {
  /// 创建任务编辑抽屉
  ///
  /// [task] 任务类型
  /// [initialSettings] 初始设置
  /// [charityOnly] 是否为公益账号模式
  /// [config] 配置控制器
  /// [lookup] 小圣杯查询服务
  /// [binding] 打开抽屉时捕获的账户会话与权限绑定快照
  /// [onChanged] 将当前完整任务设置写入配置页草稿的回调
  const _BotTaskEditorSheet({
    required this.task,
    required this.initialSettings,
    required this.charityOnly,
    required this.config,
    required this.lookup,
    required this.binding,
    required this.onChanged,
  });

  final BotTask task;
  final Map<String, Object?> initialSettings;
  final bool charityOnly;
  final BotConfigController config;
  final BotLookupService lookup;
  final _BotSessionBinding binding;

  /// 请求配置页接收任务的完整设置
  final BotDraftChange<Map<String, Object?>> onChanged;

  /// 创建抽屉状态
  @override
  State<_BotTaskEditorSheet> createState() => _BotTaskEditorSheetState();
}

/// 单个托管任务编辑抽屉状态
class _BotTaskEditorSheetState extends State<_BotTaskEditorSheet> {
  late Map<String, Object?> _settings;
  late String _lastIcoMode;
  TextEditingController? _icoAmountController;

  // 用请求序号判断图鉴查询是否已经过时，会话失效时也忽略查询结果
  Map<String, Object?>? _collectionData;
  var _collectionLoading = false;
  var _collectionError = '';
  var _collectionRequestId = 0;

  bool get _isObsolete =>
      !widget.binding.isCurrent(config: widget.config, lookup: widget.lookup);

  /// 读取当前任务设置并初始化输入框控制器
  @override
  void initState() {
    super.initState();
    _settings = _deepCopyMap(widget.initialSettings);
    final rawMode = _settings['mode'] as String? ?? 'off';
    _lastIcoMode = rawMode == 'off' ? 'anti' : rawMode;
    if (widget.task == BotTask.ico) {
      final amount = _settings['amountCents'] as int? ?? botIcoMinCents;
      _icoAmountController = TextEditingController(
        text: botCentsToEditableText(amount < 0 ? null : amount),
      );
    }
    widget.lookup.addListener(_handleDependencyUpdated);
    widget.config.addListener(_handleDependencyUpdated);
    widget.config.sessions.addListener(_handleDependencyUpdated);
    if (!_isObsolete) {
      if (widget.task == BotTask.guidepost &&
          _settings['targetMode'] == 'collection') {
        unawaited(_loadCollectionProgress());
      }
      unawaited(_preloadSummaries());
    }
  }

  /// 释放控制器与监听
  @override
  void dispose() {
    _icoAmountController?.dispose();
    widget.lookup.removeListener(_handleDependencyUpdated);
    widget.config.removeListener(_handleDependencyUpdated);
    widget.config.sessions.removeListener(_handleDependencyUpdated);
    super.dispose();
  }

  /// 深拷贝任务设置字典
  ///
  /// [source] 原始字典
  Map<String, Object?> _deepCopyMap(Map<String, Object?> source) {
    return jsonDecode(jsonEncode(source)) as Map<String, Object?>;
  }

  /// 响应缓存回显、配置角色或账户会话变化，绑定失效时清理旧瞬时状态
  void _handleDependencyUpdated() {
    if (!mounted) {
      return;
    }
    if (_isObsolete) {
      _collectionRequestId += 1;
      setState(() {
        _collectionData = null;
        _collectionLoading = false;
        _collectionError = '';
      });
      return;
    }
    setState(() {});
  }

  /// 预拉取当前任务中已选圣殿、目标或 ICO 的展示资料
  Future<void> _preloadSummaries() async {
    if (_isObsolete) {
      return;
    }
    final temples = (_settings['temples'] as List? ?? const [])
        .whereType<String>()
        .map(int.tryParse)
        .whereType<int>()
        .toList();
    if (temples.isNotEmpty) {
      unawaited(widget.lookup.fetchTemplesByIds(temples));
    }
    if (widget.task == BotTask.guidepost ||
        widget.task == BotTask.fisheye ||
        widget.task == BotTask.buildTemple) {
      final rawTargets = _settings['targets'] as List? ?? const [];
      final ids = [
        for (final item in rawTargets)
          int.tryParse(
            item is String ? item : ((item as Map)['characterId'] as String),
          ),
      ].whereType<int>().toList();
      if (ids.isNotEmpty) {
        unawaited(
          widget.lookup.fetchCharacterStates(
            ids,
            includeHoldings: widget.task != BotTask.fisheye,
            forFisheye: widget.task == BotTask.fisheye,
          ),
        );
      }
    }
    if (widget.task == BotTask.ico && !widget.charityOnly) {
      final targets = (_settings['targets'] as List? ?? const [])
          .whereType<Map<String, Object?>>()
          .toList();
      if (targets.isNotEmpty) {
        unawaited(widget.lookup.fetchIcoTargetStates(targets));
      }
    }
  }

  /// 读取虚空道标图鉴进度，会话失效或目标角色变化后忽略查询结果
  Future<void> _loadCollectionProgress() async {
    if (_isObsolete) {
      return;
    }
    final requestId = ++_collectionRequestId;
    setState(() {
      _collectionLoading = true;
      _collectionError = '';
    });
    try {
      final data = await widget.config.loadGuidepostCollection();
      if (!mounted || _isObsolete || requestId != _collectionRequestId) {
        return;
      }
      final total = data['total'];
      final remaining = data['remaining'];
      final remainingST3 = data['remainingST3'];
      if (total is! int ||
          total < 0 ||
          remaining is! int ||
          remaining < 0 ||
          remaining > total ||
          remainingST3 is! int ||
          remainingST3 < 0) {
        throw const FormatException('图鉴统计格式无效');
      }
      setState(() {
        _collectionData = data;
        _collectionLoading = false;
      });
    } catch (_) {
      if (!mounted || _isObsolete || requestId != _collectionRequestId) {
        return;
      }
      setState(() {
        _collectionError = '图鉴进度暂时无法读取';
        _collectionLoading = false;
      });
    }
  }

  /// 主草稿接受任务字段后才更新当前表单
  ///
  /// [patch] 待写入的字段集合
  bool _patch(Map<String, Object?> patch) {
    if (!mounted || _isObsolete || !widget.config.canChangeDraft) {
      return false;
    }
    if (patch.entries.every((entry) => _settings[entry.key] == entry.value)) {
      return true;
    }
    final next = {..._settings, ...patch};
    if (!widget.onChanged(_deepCopyMap(next))) {
      return false;
    }
    setState(() => _settings = next);
    return true;
  }

  /// 构建任务编辑底部抽屉
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final obsolete = _isObsolete;
    final title = botTaskDisplayName(widget.task);
    final validationError =
        !obsolete && widget.config.draft?.includes(widget.task) == true
        ? botTaskValidationError(
            widget.task,
            _settings,
            charityOnly: widget.charityOnly,
          )
        : null;

    return BotSheetScaffold(
      title: title,
      onClose: () => Navigator.of(context).pop(),
      body: ListView(
        primary: true,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
        children: [_buildTaskForm()],
      ),
      footer: validationError == null
          ? null
          : Text(
              validationError,
              style: TextStyle(
                color: palette.dangerForeground,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }

  /// 按任务类型分发对应表单区块组件
  Widget _buildTaskForm() {
    return switch (widget.task) {
      BotTask.rewards => BotRewardsTaskForm(
        draft: _settings,
        charityOnly: widget.charityOnly,
        onPatch: _patch,
      ),
      BotTask.ico => BotIcoTaskForm(
        draft: _settings,
        charityOnly: widget.charityOnly,
        lastIcoMode: _lastIcoMode,
        amountController: _icoAmountController!,
        lookup: widget.lookup,
        onModeSelected: (mode) {
          if (_patch({'mode': mode})) _lastIcoMode = mode;
        },
        onPatch: _patch,
      ),
      BotTask.stardust => BotStardustTaskForm(
        draft: _settings,
        config: widget.config,
        lookup: widget.lookup,
        onPatch: _patch,
      ),
      BotTask.buildTemple => BotBuildTempleTaskForm(
        draft: _settings,
        lookup: widget.lookup,
        onPatch: _patch,
      ),
      BotTask.chaos ||
      BotTask.guidepost ||
      BotTask.fisheye => BotMagicTaskForm(
        task: widget.task,
        draft: _settings,
        config: widget.config,
        lookup: widget.lookup,
        collectionData: _collectionData,
        collectionLoading: _collectionLoading,
        collectionError: _collectionError,
        onReloadCollection: () {
          if (_isObsolete) {
            return;
          }
          unawaited(_loadCollectionProgress());
        },
        onPatch: _patch,
      ),
    };
  }
}
