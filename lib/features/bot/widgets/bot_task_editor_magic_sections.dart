import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/features/bot/controller/bot_config_controller.dart';
import 'package:magrail_app/features/bot/model/bot_task_config.dart';

import 'bot_asset_protection.dart';
import 'bot_lookup_service.dart';
import 'bot_mode_card.dart';
import 'bot_sheet_scaffold.dart';
import 'bot_target_picker_sheet.dart';
import 'bot_task_editor_summary_boxes.dart';
import 'bot_temple_list_sheet.dart';
import 'bot_temple_priority_sheet.dart';
import 'bot_ui_tokens.dart';

/// 混沌魔方、虚空道标与鲤鱼之眼任务编辑表单
class BotMagicTaskForm extends StatelessWidget {
  /// 创建魔法道具任务编辑表单
  ///
  /// [key] Flutter 组件标识
  /// [task] 道具任务类型
  /// [draft] 当前任务草稿字典
  /// [config] 配置控制器，用于读取最近使用圣殿
  /// [lookup] 小圣杯查询服务
  /// [collectionData] 虚空道标图鉴进度数据
  /// [collectionLoading] 图鉴进度是否加载中
  /// [collectionError] 图鉴进度加载失败文案
  /// [onReloadCollection] 重新读取图鉴进度的回调
  /// [onPatch] 合并草稿字段，接收成功时返回真
  const BotMagicTaskForm({
    super.key,
    required this.task,
    required this.draft,
    required this.config,
    required this.lookup,
    required this.collectionData,
    required this.collectionLoading,
    required this.collectionError,
    required this.onReloadCollection,
    required this.onPatch,
  });

  /// 道具任务类型
  final BotTask task;

  /// 当前任务草稿字典
  final Map<String, Object?> draft;

  /// 配置控制器，用于读取最近使用圣殿
  final BotConfigController config;

  /// 小圣杯查询服务
  final BotLookupService lookup;

  /// 虚空道标图鉴进度数据
  final Map<String, Object?>? collectionData;

  /// 图鉴进度是否加载中
  final bool collectionLoading;

  /// 图鉴进度加载失败文案
  final String collectionError;

  /// 重新读取图鉴进度的回调
  final VoidCallback onReloadCollection;

  /// 合并草稿字段，接收成功时返回真
  final BotDraftChange<Map<String, Object?>> onPatch;

  /// 构建魔法道具任务表单
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isGuidepost = task == BotTask.guidepost;
    final isChaos = task == BotTask.chaos;
    final isFisheye = task == BotTask.fisheye;
    final automatic = draft['automatic'] == true;
    final collection = isGuidepost && draft['targetMode'] == 'collection';
    final count = draft['count'] as int? ?? (isGuidepost ? 5 : 3);
    final temples = (draft['temples'] as List? ?? const []).cast<String>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BotSettingGroup(
          title: isGuidepost ? '道标选项' : '道具选项',
          children: [
            if (isFisheye)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Text(
                  '鲤鱼之眼每日最多使用 1 次，每周六暂停执行。',
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
            if (isChaos || isGuidepost)
              BotSettingSelectRow<int>(
                label: '每日使用次数',
                description: isChaos
                    ? '每次消耗 10 点固定资产，遇到失败或结果未知时停止当天后续使用'
                    : '每次消耗 100 点固定资产，遇到失败或结果未知时停止当天后续使用',
                value: count,
                options: [
                  for (var n = 1; n <= (isGuidepost ? 5 : 3); n += 1)
                    BotSelectOption(value: n, label: '$n 次'),
                ],
                onChanged: (value) => onPatch({'count': value}),
              ),
            BotSettingSwitchRow(
              label: '自动选择消耗圣殿',
              description: isGuidepost
                  ? '从符合条件的圣殿中，优先选择角色等级较低的圣殿'
                  : '从符合条件的圣殿中按规则自动选择消耗圣殿',
              value: automatic,
              onChanged: (value) => onPatch({'automatic': value}),
            ),
            if (automatic) ...[
              BotSettingSwitchRow(
                label: '排除超冲圣殿',
                description: '不使用固定资产值高于上限的圣殿。',
                value: draft['excludeOvercharged'] == true,
                onChanged: (value) => onPatch({'excludeOvercharged': value}),
              ),
              BotSettingSwitchRow(
                label: '只使用精炼 ≥ 10 的圣殿',
                description: '自动选择时要求精炼等级至少 10',
                value: draft['requireRefined'] == true,
                onChanged: (value) => onPatch({'requireRefined': value}),
              ),
            ],
            if (isGuidepost) ...[
              BotSettingSwitchRow(
                label: '补全图鉴',
                description: '补齐当前未持股的角色',
                value: collection,
                detail: collection
                    ? _BotCollectionProgressDetail(
                        count: count,
                        skipST3: draft['skipST3'] == true,
                        data: collectionData,
                        loading: collectionLoading,
                        error: collectionError,
                        onRetry: onReloadCollection,
                      )
                    : null,
                onChanged: (enabled) {
                  final accepted = onPatch({
                    'targetMode': enabled ? 'collection' : 'targets',
                  });
                  if (accepted && enabled) {
                    onReloadCollection();
                  }
                },
              ),
              if (collection)
                BotSettingSwitchRow(
                  label: '跳过 ST3 角色',
                  description: '补全图鉴时跳过 ST3 角色',
                  value: draft['skipST3'] == true,
                  onChanged: (value) => onPatch({'skipST3': value}),
                ),
            ],
          ],
        ),
        if (!automatic) ...[
          const SizedBox(height: 16),
          BotTempleSummaryBox(
            title: '消耗圣殿',
            ids: temples,
            lookup: lookup,
            onConfigure: () => showBotTemplePrioritySheet(
              context,
              templeLabel: '消耗圣殿',
              initialIds: temples,
              lookup: lookup,
              loadRecentTemples: config.loadRecentTemples,
              onChanged: (ids) => onPatch({'temples': ids}),
            ),
          ),
        ],
        if ((isGuidepost && !collection) || isFisheye) ...[
          const SizedBox(height: 16),
          BotTargetSummaryBox(
            kind: isGuidepost
                ? BotTargetPickerKind.guidepost
                : BotTargetPickerKind.fisheye,
            rawTargets: (draft['targets'] as List? ?? const []).cast<Object>(),
            maxCount: botManualSelectionLimit,
            lookup: lookup,
            onConfigure: () => showBotTargetPickerSheet(
              context,
              kind: isGuidepost
                  ? BotTargetPickerKind.guidepost
                  : BotTargetPickerKind.fisheye,
              initialTargets: (draft['targets'] as List? ?? const [])
                  .cast<Object>(),
              lookup: lookup,
              recentTargetConfig: config,
              onChanged: (targets) => onPatch({'targets': targets}),
            ),
          ),
        ],
        const SizedBox(height: 16),
        BotAssetProtection(
          key: const ValueKey('asset-protection'),
          mode: draft['skipMode'] as String? ?? 'assets',
          value: draft['skipValue'] as int?,
          onChanged: (mode, value) =>
              onPatch({'skipMode': mode, 'skipValue': value}),
        ),
        if (automatic) ...[
          const SizedBox(height: 16),
          _buildTempleListModeSection(context),
        ],
      ],
    );
  }

  /// 构建自动选殿黑白名单模式与管理入口
  ///
  /// [context] 当前组件树上下文
  Widget _buildTempleListModeSection(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final listMode = draft['listMode'] as String? ?? 'blacklist';
    final blacklist = (draft['blacklist'] as List? ?? const []).cast<String>();
    final whitelist = (draft['whitelist'] as List? ?? const []).cast<String>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            '名单模式',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        _BotTempleListModeCard(
          selected: listMode == 'blacklist',
          title: '黑名单',
          description: '自动选择时排除名单内的圣殿',
          icon: LucideIcons.shieldBan,
          selectedCount: blacklist.length,
          onSelect: () => onPatch({'listMode': 'blacklist'}),
          onManage: () => showBotTempleListSheet(
            context,
            isWhitelist: false,
            initialIds: blacklist,
            lookup: lookup,
            onChanged: (ids) => onPatch({'blacklist': ids}),
          ),
        ),
        const SizedBox(height: 8),
        _BotTempleListModeCard(
          selected: listMode == 'whitelist',
          title: '白名单',
          description: '只从名单内自动选择，仍须满足资产保护；名单为空时不执行',
          icon: LucideIcons.shieldCheck,
          selectedCount: whitelist.length,
          onSelect: () => onPatch({'listMode': 'whitelist'}),
          onManage: () => showBotTempleListSheet(
            context,
            isWhitelist: true,
            initialIds: whitelist,
            lookup: lookup,
            onChanged: (ids) => onPatch({'whitelist': ids}),
          ),
        ),
      ],
    );
  }
}

/// 黑白名单模式单选卡片
class _BotTempleListModeCard extends StatelessWidget {
  /// 创建黑白名单模式卡片
  ///
  /// [selected] 是否已选中该模式
  /// [title] 模式标题
  /// [description] 模式说明
  /// [icon] 左侧图标
  /// [selectedCount] 当前名单条目数量
  /// [onSelect] 点击切换模式的回调
  /// [onManage] 点击管理名单按钮的回调
  const _BotTempleListModeCard({
    required this.selected,
    required this.title,
    required this.description,
    required this.icon,
    required this.selectedCount,
    required this.onSelect,
    required this.onManage,
  });

  final bool selected;
  final String title;
  final String description;
  final IconData icon;
  final int selectedCount;
  final VoidCallback onSelect;
  final VoidCallback onManage;

  /// 构建黑白名单模式卡片
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return BotModeCard(
      selected: selected,
      icon: icon,
      title: title,
      description: description,
      onTap: onSelect,
      descriptionSpacing: 5,
      extra: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '已选 ${Formatters.groupedNumber(selectedCount)} / 1,000',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
            BotActionButton(
              label: '管理名单',
              variant: BotButtonVariant.secondary,
              compact: true,
              onPressed: onManage,
            ),
          ],
        ),
      ),
    );
  }
}

/// 虚空道标补全图鉴的进度与预计天数说明
class _BotCollectionProgressDetail extends StatelessWidget {
  /// 创建图鉴进度展示组件
  ///
  /// [count] 当前草稿每日道标次数
  /// [skipST3] 是否跳过 ST3 角色
  /// [data] 已加载的图鉴统计字典
  /// [loading] 是否正在读取图鉴进度
  /// [error] 读取失败时的错误提示
  /// [onRetry] 点击重试按钮的回调
  const _BotCollectionProgressDetail({
    required this.count,
    required this.skipST3,
    required this.data,
    required this.loading,
    required this.error,
    required this.onRetry,
  });

  final int count;
  final bool skipST3;
  final Map<String, Object?>? data;
  final bool loading;
  final String error;
  final VoidCallback onRetry;

  /// 构建图鉴进度与预计天数文案
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (loading) {
      return Text(
        '正在读取图鉴进度…',
        style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
      );
    }
    if (error.isNotEmpty) {
      return Row(
        children: [
          Expanded(
            child: Text(
              error,
              style: TextStyle(
                color: BotPalette(colorScheme).dangerForeground,
                fontSize: 12,
              ),
            ),
          ),
          BotActionButton(
            label: '重试',
            variant: BotButtonVariant.ghost,
            compact: true,
            onPressed: onRetry,
          ),
        ],
      );
    }
    final resolved = data;
    if (resolved == null) {
      return const SizedBox.shrink();
    }
    final total = resolved['total'] as int;
    final remaining = resolved['remaining'] as int;
    final remainingST3 = resolved['remainingST3'] as int;

    var status = '暂无可统计的图鉴角色';
    if (total > 0) {
      // 向下截断保留一位小数，避免未补全时四舍五入显示 100%
      final percentTenths = ((total - remaining) * 1000) ~/ total;
      final percentText = percentTenths % 10 == 0
          ? '${percentTenths ~/ 10}'
          : '${percentTenths ~/ 10}.${percentTenths % 10}';
      status =
          '图鉴完成率 $percentText%，还差 ${Formatters.groupedNumber(remaining)} 个角色';
    }
    final pendingST3 = skipST3 ? 0 : remainingST3;
    final pending = remaining + pendingST3;
    String line;
    if (pending == 0) {
      line = total > 0 ? '$status，已补全' : status;
    } else {
      final summary = pendingST3 > 0
          ? '$status，另有 ${Formatters.groupedNumber(pendingST3)} 个 ST3 待处理'
          : status;
      final safeCount = count > 0 ? count : 1;
      final days = (pending + safeCount - 1) ~/ safeCount;
      line =
          '$summary，按每日 $safeCount 次预计至少 ${Formatters.groupedNumber(days)} 天';
    }
    return Text(
      line,
      style: TextStyle(
        color: colorScheme.onSurfaceVariant,
        fontSize: 12,
        height: 1.45,
      ),
    );
  }
}
