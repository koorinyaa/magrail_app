part of 'bot_config_page.dart';

/// 组织托管任务设置和新增任务的页面交互
extension _BotConfigPageTaskActions on _BotConfigPageState {
  /// 打开通用时间与总开关设置抽屉
  Future<void> _openGeneralSettings() async {
    final captured = _sessions.session;
    final capturedRole = _config.role;
    final draft = _config.draft;
    if (captured == null ||
        capturedRole == null ||
        draft == null ||
        !_config.editable) {
      return;
    }
    await showBotGeneralSettingsSheet(
      context,
      config: _config,
      session: captured,
      role: capturedRole,
      startTime: draft.startTime,
      onStartTimeSelected: (time) {
        final draft = _config.draft;
        return _sessions.isCurrent(captured) &&
            _config.role == capturedRole &&
            _config.editable &&
            draft != null &&
            _config.change(draft.withStartTime(time));
      },
    );
  }

  /// 打开任务目录并衔接新增任务编辑抽屉
  Future<void> _openAddTaskFlow() async {
    final captured = _sessions.session;
    final capturedRole = _config.role;
    final draft = _config.draft;
    if (captured == null ||
        capturedRole == null ||
        draft == null ||
        !_config.editable) {
      return;
    }
    final charityOnly = capturedRole == 'charity';
    final added = {
      for (final task in BotTask.values)
        if (isBotTaskActive(draft, task, charityOnly)) task,
    };
    final picked = await showBotTaskCatalogSheet(
      context,
      addedTasks: added,
      charityOnly: charityOnly,
    );
    if (picked == null ||
        !mounted ||
        !_sessions.isCurrent(captured) ||
        _config.role != capturedRole ||
        !_config.editable) {
      return;
    }
    final latestDraft = _config.draft;
    if (latestDraft == null) {
      return;
    }
    await _openTaskEditor(
      task: picked,
      initialSettings: buildBotInitialTaskSettings(
        latestDraft,
        picked,
        charityOnly: charityOnly,
      ),
    );
  }

  /// 打开单个任务编辑抽屉，在会话和权限一致时同步更新页面草稿
  ///
  /// [task] 目标任务类型
  /// [initialSettings] 初始设置字典
  Future<void> _openTaskEditor({
    required BotTask task,
    required Map<String, Object?> initialSettings,
  }) async {
    final captured = _sessions.session;
    final capturedRole = _config.role;
    if (captured == null ||
        capturedRole == null ||
        !_config.editable ||
        _editingTask) {
      return;
    }
    _editingTask = true;
    try {
      await showBotTaskEditorSheet(
        context,
        task: task,
        initialSettings: initialSettings,
        charityOnly: capturedRole == 'charity',
        config: _config,
        lookup: _lookup,
        onChanged: (updated) {
          if (!mounted ||
              !_sessions.isCurrent(captured) ||
              _config.role != capturedRole ||
              !_config.canChangeDraft) {
            return false;
          }
          final draft = _config.draft;
          return draft != null && _config.change(draft.withTask(task, updated));
        },
      );
    } finally {
      _editingTask = false;
      if (mounted) {
        _scheduleCardPreload();
      }
    }
  }
}
