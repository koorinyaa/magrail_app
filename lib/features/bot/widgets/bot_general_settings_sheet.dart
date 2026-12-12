import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/features/bot/controller/bot_config_controller.dart';
import 'package:magrail_app/features/bot/model/bot_session.dart';

import 'bot_sheet_scaffold.dart';
import 'bot_ui_tokens.dart';

/// 标题区统一开始时间与托管总开关触发按钮
class BotGeneralSettingsButton extends StatelessWidget {
  /// 创建通用设置触发按钮
  ///
  /// [key] Flutter 组件标识
  /// [startTime] 当前草稿中的北京时间整点
  /// [automationEnabled] 当前自动托管总开关状态
  /// [disabled] 是否禁用点击
  /// [onPressed] 点击回调
  const BotGeneralSettingsButton({
    super.key,
    required this.startTime,
    required this.automationEnabled,
    required this.disabled,
    required this.onPressed,
  });

  /// 当前草稿中的北京时间整点
  final String startTime;

  /// 当前自动托管总开关状态
  final bool automationEnabled;

  /// 是否禁用点击
  final bool disabled;

  /// 点击回调
  final VoidCallback onPressed;

  /// 构建通用设置触发按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    return Opacity(
      opacity: disabled ? 0.5 : 1,
      child: Material(
        color: palette.neutralChipBackground,
        borderRadius: BorderRadius.circular(999),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: disabled ? null : onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 34),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.clock3,
                    size: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    startTime,
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (!automationEnabled) ...[
                    const SizedBox(width: 5),
                    Text(
                      '已暂停',
                      style: TextStyle(
                        color: palette.warningForeground,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(width: 4),
                  Icon(
                    LucideIcons.chevronDown,
                    size: 13,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 打开托管任务时间与独立自动托管总开关抽屉
///
/// [context] 当前组件树上下文
/// [config] 当前配置控制器，用于即时切换自动托管总开关
/// [startTime] 当前草稿中的统一开始时间
/// [onStartTimeSelected] 请求页面接受新开始时间的回调
/// [session] 打开抽屉时捕获的账户会话，默认读取控制器当前会话
/// [role] 打开抽屉时捕获的账户角色，默认读取控制器当前角色
Future<void> showBotGeneralSettingsSheet(
  BuildContext context, {
  required BotConfigController config,
  required String startTime,
  required BotDraftChange<String> onStartTimeSelected,
  BotSession? session,
  String? role,
}) {
  final capturedSession = session ?? config.sessions.session;
  final capturedRole = role ?? config.role;
  return showAppBottomSheet<void>(
    context,
    builder: (sheetContext) => _BotGeneralSettingsSheet(
      config: config,
      capturedSession: capturedSession,
      capturedRole: capturedRole,
      startTime: startTime,
      onStartTimeSelected: onStartTimeSelected,
    ),
  );
}

/// 托管任务通用设置抽屉
class _BotGeneralSettingsSheet extends StatefulWidget {
  /// 创建通用设置抽屉
  ///
  /// [config] 配置控制器
  /// [capturedSession] 打开抽屉时捕获的账户会话
  /// [capturedRole] 打开抽屉时捕获的账户角色
  /// [startTime] 当前草稿开始时间
  /// [onStartTimeSelected] 请求页面接受新开始时间的回调
  const _BotGeneralSettingsSheet({
    required this.config,
    required this.capturedSession,
    required this.capturedRole,
    required this.startTime,
    required this.onStartTimeSelected,
  });

  final BotConfigController config;
  final BotSession? capturedSession;
  final String? capturedRole;
  final String startTime;
  /// 请求页面接受新开始时间的回调
  final BotDraftChange<String> onStartTimeSelected;

  /// 创建抽屉状态
  @override
  State<_BotGeneralSettingsSheet> createState() =>
      _BotGeneralSettingsSheetState();
}

/// 托管任务通用设置抽屉状态
class _BotGeneralSettingsSheetState extends State<_BotGeneralSettingsSheet> {
  static final _timeOptions = List<BotSelectOption<String>>.generate(24, (hour) {
    final time = '${hour.toString().padLeft(2, '0')}:00';
    return BotSelectOption(
      value: time,
      label: time,
      subtitle: hour == 0 ? '不可选择' : null,
    );
  });

  ModalRoute<dynamic>? _route;
  var _closingOwnRoute = false;

  /// 检查抽屉打开时捕获的账户会话与角色是否仍为当前有效绑定
  bool get _isBoundCurrent {
    final capturedSession = widget.capturedSession;
    final capturedRole = widget.capturedRole;
    if (capturedSession == null || capturedRole == null) {
      return false;
    }
    return widget.config.sessions.isCurrent(capturedSession) &&
        widget.config.role == capturedRole;
  }

  /// 注册配置与会话监听
  @override
  void initState() {
    super.initState();
    widget.config.addListener(_handleStateChanged);
    widget.config.sessions.addListener(_handleStateChanged);
  }

  /// 订阅当前抽屉路由状态并在已失效时安全关闭自身
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    if (!_isBoundCurrent) {
      _closeOwnRouteIfCurrent();
    }
  }

  /// 解除配置与会话监听
  @override
  void dispose() {
    widget.config.removeListener(_handleStateChanged);
    widget.config.sessions.removeListener(_handleStateChanged);
    super.dispose();
  }

  /// 响应会话、角色或开关状态变化，失效时隐藏旧内容并安全关闭自身抽屉
  void _handleStateChanged() {
    if (!mounted) {
      return;
    }
    setState(() {});
    if (!_isBoundCurrent) {
      _closeOwnRouteIfCurrent();
    }
  }

  /// 仅当通用设置抽屉自身处于栈顶时关闭当前路由，避免误关上层路由
  void _closeOwnRouteIfCurrent() {
    if (_closingOwnRoute || !mounted) {
      return;
    }
    final route = _route ?? ModalRoute.of(context);
    if (route == null || !route.isActive || !route.isCurrent) {
      return;
    }
    _closingOwnRoute = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !route.isActive || !route.isCurrent) {
        _closingOwnRoute = false;
        return;
      }
      Navigator.of(context).pop();
    });
  }

  /// 立即提交自动托管总开关变更，不改变配置草稿状态
  ///
  /// [next] 目标开关状态
  Future<void> _toggleAutomation(bool next) async {
    if (!_isBoundCurrent || !widget.config.editable) {
      return;
    }
    final ok = await widget.config.setAutomation(next);
    if (!mounted || !_isBoundCurrent) {
      return;
    }
    if (ok) {
      AppToast.info(
        context,
        text: next ? '已开启自动托管' : '已暂停自动托管',
      );
    } else {
      AppToast.error(
        context,
        text: widget.config.message ?? '托管总开关更新失败，请重试',
      );
    }
  }

  /// 选择北京时间整点开始时间，禁止选择 00:00 高峰期
  ///
  /// [time] 候选整点文本
  void _selectTime(String time) {
    if (!_isBoundCurrent || !widget.config.editable) {
      return;
    }
    if (time == '00:00') {
      AppToast.error(context, text: '0 点为小圣杯服务器高峰期，不可选择');
      return;
    }
    if (!widget.onStartTimeSelected(time)) return;
    final route = _route ?? ModalRoute.of(context);
    if (route != null && route.isActive && route.isCurrent) {
      Navigator.of(context).pop();
    }
  }

  /// 构建通用设置抽屉
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isCurrent = _isBoundCurrent;

    if (!isCurrent) {
      return BotSheetScaffold(
        title: '托管任务设置',
        onClose: () => Navigator.of(context).pop(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              '当前会话已变更，请重新打开托管任务设置',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          ),
        ),
      );
    }

    final editable = widget.config.editable;
    final enabled = widget.config.automationEnabled;

    return BotSheetScaffold(
      title: '托管任务设置',
      onClose: () => Navigator.of(context).pop(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: BotSurfaceCard(
              padding: EdgeInsets.zero,
              borderRadius: 14,
              child: BotSettingSwitchRow(
                label: '自动托管',
                value: enabled,
                disabled: !editable || widget.config.toggling,
                onChanged: (next) => unawaited(_toggleAutomation(next)),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              primary: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                BotOptionGroup<String>(
                  options: _timeOptions,
                  selectedValue: widget.startTime,
                  onSelected: editable ? _selectTime : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
