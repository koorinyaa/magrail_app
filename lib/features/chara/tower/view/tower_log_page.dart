import 'dart:async';

import 'package:flutter/material.dart';
import 'package:magrail_app/core/storage/app_preferences.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/features/chara/tower/controller/tower_log_controller.dart';
import 'package:magrail_app/features/chara/tower/model/tower_log_filter.dart';
import 'package:magrail_app/features/chara/tower/repository/tower_repository.dart';
import 'package:magrail_app/features/chara/tower/widgets/tower_log_panel.dart';

/// 通天塔日志二级页面
class TowerLogPage extends StatefulWidget {
  /// 创建通天塔日志二级页面
  ///
  /// [key] Flutter 组件标识
  /// [repository] 通天塔仓库
  /// [preferences] 用于判断是否允许显示受到攻击日志的用户信息
  /// [characterId] 需要查看的角色 ID，为空时显示全站日志
  /// [characterName] 角色名称，用于标题栏，可为空
  const TowerLogPage({
    super.key,
    required this.repository,
    required this.preferences,
    this.characterId,
    this.characterName,
  });

  /// 通天塔仓库
  final TowerRepository repository;

  /// 用于判断是否显示受到攻击日志的用户信息
  final AppPreferences preferences;

  /// 需要查看的角色 ID，可为空
  final int? characterId;

  /// 标题栏显示的角色名称，可为空
  final String? characterName;

  /// 创建通天塔日志二级页面状态
  @override
  State<TowerLogPage> createState() => _TowerLogPageState();
}

/// 通天塔日志二级页面状态
class _TowerLogPageState extends State<TowerLogPage> {
  late final TowerLogController _controller;
  final ScrollController _scrollController = ScrollController();

  /// 初始化通天塔日志二级页面状态
  @override
  void initState() {
    super.initState();
    _controller = TowerLogController(
      repository: widget.repository,
      characterId: widget.characterId,
    )..initialize();
  }

  /// 释放通天塔日志二级页面状态
  @override
  void dispose() {
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// 构建通天塔日志二级页面
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    // 返回此页时重新读取设置，已打开的日志页也能反映开关变化
    ModalRoute.isCurrentOf(context);
    final colorScheme = Theme.of(context).colorScheme;
    final characterId = widget.characterId;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: TowerLogPanel(
        controller: _controller,
        scrollController: _scrollController,
        onHistoryItemBuilt: _handleHistoryItemBuilt,
        onFilterSelected: _selectFilter,
        showAttackUser: widget.preferences.canUseHiddenFeatures,
        characterLabel: characterId == null
            ? null
            : TinygrailFormatters.characterLabel(
                characterId,
                widget.characterName ?? '',
              ),
      ),
    );
  }

  /// 切换类型并回到列表顶部
  ///
  /// [filter] 用户选中的筛选项
  void _selectFilter(TowerLogFilter filter) {
    if (filter == _controller.filter) {
      return;
    }

    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    unawaited(_controller.selectFilter(filter));
  }

  /// 处理历史日志条目构建触发的分页预加载
  ///
  /// [index] 当前构建的历史日志下标
  void _handleHistoryItemBuilt(int index) {
    final filter = _controller.filter;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || filter != _controller.filter) {
        return;
      }

      _controller.handleHistoryItemBuilt(index);
    });
  }
}
