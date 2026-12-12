import 'package:flutter/material.dart';
import 'package:magrail_app/features/temple/model/temple_asset_magic_assets.dart';

export 'bot_formatters.dart';
export 'bot_task_display.dart';
export 'bot_task_validation.dart';

/// 配置数值允许的最大安全整数上限
const int botMaxSafeInt = 9007199254740991;

/// ICO 单笔最低注资金额为 ₵5,000
const int botIcoMinCents = 500000;

/// ICO 自动注资最大目标数量
const int botIcoTargetLimit = 5;

/// ICO 自动注资最高目标等级
const int botIcoMaxLevel = 600;

/// 自动建塔最大目标数量
const int botBuildTempleTargetLimit = 50;

/// 圣殿黑白名单最大条目数
const int botTempleListLimit = 1000;

/// 道具任务指定圣殿与目标最大数量
const int botManualSelectionLimit = 10;

/// 沿用通天塔榜单的预加载距离，在列表末尾前 420 dp 追加下一批
const double botListPreloadExtent = 420;

/// 星期展示文案，与协议 0 至 6 一致
const List<String> botWeekdayLabels = [
  '周日',
  '周一',
  '周二',
  '周三',
  '周四',
  '周五',
  '周六',
];

/// 按掉落名称映射本地魔法道具图标路径
const Map<String, String> botDropAssetPaths = {
  '混沌魔方': TempleAssetMagicAssets.chaosCubeIcon,
  '虚空道标': TempleAssetMagicAssets.guidepostIcon,
  '鲤鱼之眼': TempleAssetMagicAssets.fisheyeIcon,
  '星光碎片': TempleAssetMagicAssets.stardustIcon,
  '闪光结晶': TempleAssetMagicAssets.starbreakIcon,
};

/// Bot 界面语义色板，兼容浅色与深色主题
class BotPalette {
  /// 创建当前主题对应的语义色板
  ///
  /// [colorScheme] 当前应用主题配色方案
  const BotPalette(this.colorScheme);

  /// 当前应用主题配色方案
  final ColorScheme colorScheme;

  /// 是否为深色主题
  bool get isDark => colorScheme.brightness == Brightness.dark;

  /// 卡片表面背景色
  Color get cardSurface =>
      isDark ? colorScheme.surfaceContainerLow : colorScheme.surface;

  /// 次级块背景色
  Color get subtleSurface =>
      isDark ? colorScheme.surfaceContainer : colorScheme.surfaceContainerLow;

  /// 底部抽屉背景色
  Color get sheetBackground => isDark
      ? colorScheme.surfaceContainerLow
      : colorScheme.surfaceContainerLowest;

  /// 克制描边色
  Color get border =>
      colorScheme.outlineVariant.withValues(alpha: isDark ? 0.42 : 0.72);

  /// 成功态前景色
  Color get successForeground =>
      isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);

  /// 成功态柔和背景色
  Color get successBackground =>
      (isDark ? const Color(0xFF22C55E) : const Color(0xFF16A34A)).withValues(
        alpha: isDark ? 0.16 : 0.11,
      );

  /// 警示态前景色
  Color get warningForeground =>
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);

  /// 警示态柔和背景色
  Color get warningBackground =>
      (isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706)).withValues(
        alpha: isDark ? 0.16 : 0.12,
      );

  /// 危险态前景色
  Color get dangerForeground =>
      isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);

  /// 危险态柔和背景色
  Color get dangerBackground =>
      (isDark ? const Color(0xFFEF4444) : const Color(0xFFDC2626)).withValues(
        alpha: isDark ? 0.16 : 0.11,
      );

  /// 中性胶囊背景色
  Color get neutralChipBackground =>
      colorScheme.onSurface.withValues(alpha: isDark ? 0.10 : 0.06);
}
