part of 'bot_config_page.dart';

/// 封装配置页的授权、重新核验与全设备取消授权交互
extension _BotConfigPageSessionActions on _BotConfigPageState {
  /// 打开配置并显示入口授权失败的原因
  Future<void> _enterBotConfig() async {
    final entryAuthorization = widget.entryAuthorization;
    await _sessions.enter(entryAuthorization: entryAuthorization);
    if (!mounted ||
        entryAuthorization == null ||
        !widget.authRepository.isSessionGenerationCurrent(
          entryAuthorization.generation,
        )) {
      return;
    }
    final error = _sessions.errorMessage;
    if (error != null) {
      AppToast.error(context, text: error);
    }
  }

  /// 发起原生 MagrailBot 授权
  Future<void> _handleAuthorize() async {
    final generation = widget.authRepository.captureSessionGeneration();
    final userId = _sessions.userId;
    if (_confirmingAuthorization || generation == null || userId == null) {
      return;
    }
    _confirmingAuthorization = true;
    try {
      final confirmed = await confirmBotAuthorization(
        context,
        authRepository: widget.authRepository,
        preferences: widget.preferences,
        authorization: (generation: generation, userId: userId),
      );
      if (!confirmed ||
          !mounted ||
          _sessions.userId != userId ||
          !widget.authRepository.isSessionGenerationCurrent(generation)) {
        return;
      }
      await _sessions.authorize();
      if (!mounted ||
          !widget.authRepository.isSessionGenerationCurrent(generation)) {
        return;
      }
      if (_sessions.state == BotSessionState.valid) {
        AppToast.info(context, text: '授权成功');
      } else if (_sessions.errorMessage != null) {
        AppToast.error(context, text: _sessions.errorMessage!);
      }
    } finally {
      _confirmingAuthorization = false;
    }
  }

  /// 发起主动重新核验小圣杯授权
  Future<void> _handleRefreshSession() async {
    final generation = widget.authRepository.captureSessionGeneration();
    if (_sessions.state == BotSessionState.unknown) {
      await _sessions.recoverAccess();
    } else {
      await _sessions.refresh();
    }
    if (!mounted ||
        (generation != null &&
            !widget.authRepository.isSessionGenerationCurrent(generation))) {
      return;
    }
    if (_sessions.errorMessage != null) {
      AppToast.error(context, text: _sessions.errorMessage!);
    } else if (_sessions.state == BotSessionState.valid) {
      AppToast.info(context, text: '小圣杯授权有效');
    }
  }

  /// 确认并取消全设备授权，成功后退出当前 Bot 页面
  Future<void> _handleRevoke() async {
    final captured = _sessions.session;
    final generation = widget.authRepository.captureSessionGeneration();
    if (_revokingAuthorization || captured == null || generation == null) {
      return;
    }
    final confirmed = await showAppConfirmDialog(
      context,
      title: '取消 MagrailBot 授权',
      message:
          '取消后 bot 将停止使用此账户，所有设备将无法继续访问账户配置。'
          '已保存的配置会保留，之后可以重新授权；未保存的更改会丢失。',
      icon: LucideIcons.unlink,
      cancelText: '返回',
      confirmText: '确认取消授权',
      confirmColor: BotPalette(Theme.of(context).colorScheme).dangerForeground,
    );
    if (!confirmed ||
        !mounted ||
        !_sessions.isCurrent(captured) ||
        !widget.authRepository.isSessionGenerationCurrent(generation)) {
      return;
    }
    _setRevokingAuthorization(true);
    try {
      final revoked = await _sessions.revoke();
      if (!mounted ||
          !widget.authRepository.isSessionGenerationCurrent(generation)) {
        return;
      }
      if (!revoked) {
        AppToast.error(
          context,
          text: _sessions.errorMessage ?? '暂时无法确认取消授权结果，请核对当前状态',
        );
        return;
      }
      _config.discardAfterRevocation(captured.userId);
      AppToast.info(context, text: '已取消该账户全部设备的授权');
      if (ModalRoute.isCurrentOf(context) != true) {
        return;
      }
      // 撤销确认已告知草稿会丢失，直接退出以免重复提示
      _allowPop = true;
      if (context.canPop()) {
        context.pop();
      } else {
        context.goNamed('mainNavigation');
      }
    } finally {
      _setRevokingAuthorization(false);
    }
  }

  /// 日志接口拒绝当前会话或权限时，同步复核会话状态与托管角色
  ///
  /// [captured] 打开日志时捕获的会话
  Future<void> _recheckSessionAndRole(BotSession captured) async {
    await _sessions.recoverAccess();
    if (_sessions.isCurrent(captured) &&
        _sessions.state == BotSessionState.valid) {
      await _config.refresh();
    }
  }
}
