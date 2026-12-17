import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/features/temple/model/temple_refine_v2_models.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet_header.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

/// 提供精炼页面和结算结果在深浅主题下的配色
class TempleRefinePalette {
  /// 创建当前主题下的精炼配色
  ///
  /// [colorScheme] 当前应用主题配色方案
  const TempleRefinePalette(this.colorScheme);

  /// 当前应用主题配色方案
  final ColorScheme colorScheme;

  /// 是否为深色主题
  bool get isDark => colorScheme.brightness == Brightness.dark;

  /// 页面底栏与子抽屉整体背景色
  Color get sheetBackground => isDark
      ? colorScheme.surfaceContainerLow
      : colorScheme.surfaceContainerLowest;

  /// 全屏精炼页面的底色
  Color get immersiveCanvas =>
      isDark ? const Color(0xFF0C0D12) : colorScheme.surfaceContainerLowest;

  /// 全屏精炼操作区的背景色
  Color get immersiveSurface =>
      isDark ? const Color(0xFF171923) : colorScheme.surface;

  /// 悬浮顶栏按钮半透明底色
  Color get floatingControlBackground => isDark
      ? const Color(0xFF0C0D12).withValues(alpha: 0.56)
      : Colors.white.withValues(alpha: 0.78);

  /// 悬浮顶栏按钮细描边色
  Color get floatingControlBorder => isDark
      ? Colors.white.withValues(alpha: 0.16)
      : Colors.black.withValues(alpha: 0.08);

  /// 卡片背景色
  Color get cardSurface =>
      isDark ? colorScheme.surfaceContainer : colorScheme.surface;

  /// 次级分组底色
  Color get subtleSurface => isDark
      ? colorScheme.surfaceContainerHigh
      : colorScheme.surfaceContainerLow;

  /// 卡片与区块细描边色
  Color get border =>
      colorScheme.outlineVariant.withValues(alpha: isDark ? 0.38 : 0.72);

  /// 顶栏与底栏分隔线颜色
  Color get divider =>
      colorScheme.outlineVariant.withValues(alpha: isDark ? 0.28 : 0.45);

  /// 中性按钮与胶囊底色
  Color get neutralChipBackground =>
      colorScheme.onSurface.withValues(alpha: isDark ? 0.10 : 0.06);

  /// 成功结果的前景色
  Color get successForeground =>
      isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);

  /// 成功态柔和背景色
  Color get successBackground =>
      (isDark ? const Color(0xFF22C55E) : const Color(0xFF16A34A)).withValues(
        alpha: isDark ? 0.17 : 0.11,
      );

  /// 奇迹结果的前景色
  Color get miracleForeground =>
      isDark ? const Color(0xFFC084FC) : const Color(0xFF7E22CE);

  /// 奇迹态柔和背景色
  Color get miracleBackground =>
      (isDark ? const Color(0xFFA855F7) : const Color(0xFF9333EA)).withValues(
        alpha: isDark ? 0.18 : 0.11,
      );

  /// 停滞结果的前景色
  Color get stagnateForeground =>
      isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);

  /// 停滞态柔和背景色
  Color get stagnateBackground =>
      (isDark ? const Color(0xFF71717A) : const Color(0xFF71717A)).withValues(
        alpha: isDark ? 0.20 : 0.11,
      );

  /// 警示前景色
  Color get warningForeground =>
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);

  /// 警示态柔和背景色
  Color get warningBackground =>
      (isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706)).withValues(
        alpha: isDark ? 0.18 : 0.12,
      );

  /// 危险状态的前景色
  Color get dangerForeground =>
      isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);

  /// 危险态柔和背景色
  Color get dangerBackground =>
      (isDark ? const Color(0xFFEF4444) : const Color(0xFFDC2626)).withValues(
        alpha: isDark ? 0.18 : 0.11,
      );

  /// 信息提示的前景色
  Color get infoForeground =>
      isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);

  /// 信息态柔和背景色
  Color get infoBackground =>
      (isDark ? const Color(0xFF3B82F6) : const Color(0xFF2563EB)).withValues(
        alpha: isDark ? 0.17 : 0.10,
      );

  /// 精炼主页面 +10 至 +24 级的等级文字颜色
  Color get highRefineLevelForeground =>
      isDark ? const Color(0xFFFFD86A) : const Color(0xFF9F7500);

  /// 按精炼模式解析对应的主题强调色
  ///
  /// [mode] 圣殿精炼模式
  Color colorForMode(TempleRefineMode mode) {
    return switch (mode) {
      TempleRefineMode.normal => colorScheme.primary,
      TempleRefineMode.steady =>
        isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E),
      TempleRefineMode.extreme =>
        isDark ? const Color(0xFFB5ABF3) : const Color(0xFF5144A6),
    };
  }

  /// 按精炼结果解析前景色与柔和背景色
  ///
  /// [outcome] 圣殿精炼结果
  (Color foreground, Color background) colorsForOutcome(
    TempleRefineOutcome outcome,
  ) {
    return switch (outcome) {
      TempleRefineOutcome.miracle => (miracleForeground, miracleBackground),
      TempleRefineOutcome.success => (successForeground, successBackground),
      TempleRefineOutcome.stagnate => (stagnateForeground, stagnateBackground),
      TempleRefineOutcome.damage => (warningForeground, warningBackground),
      TempleRefineOutcome.collapse => (dangerForeground, dangerBackground),
    };
  }

  /// 按精炼结果解析概率条填充色
  ///
  /// [outcome] 圣殿精炼结果
  Color barColorForOutcome(TempleRefineOutcome outcome) {
    return switch (outcome) {
      TempleRefineOutcome.miracle =>
        isDark ? const Color(0xFFA855F7) : const Color(0xFF9333EA),
      TempleRefineOutcome.success =>
        isDark ? const Color(0xFF22C55E) : const Color(0xFF16A34A),
      TempleRefineOutcome.stagnate =>
        isDark ? const Color(0xFF71717A) : const Color(0xFFA1A1AA),
      TempleRefineOutcome.damage =>
        isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706),
      TempleRefineOutcome.collapse =>
        isDark ? const Color(0xFFEF4444) : const Color(0xFFDC2626),
    };
  }
}

/// 为精炼记录和规则提供带拖拽手柄的抽屉框架
class TempleRefineSheetScaffold extends StatelessWidget {
  /// 创建圣殿精炼抽屉框架
  ///
  /// [key] Flutter 组件标识
  /// [title] 顶部居中主标题
  /// [subtitle] 居中标题下方的辅助说明，可为空
  /// [body] 中部可滚动主体内容
  /// [footer] 固定在底部的操作区，可为空
  /// [onClose] 右上角关闭按钮回调
  const TempleRefineSheetScaffold({
    super.key,
    required this.title,
    this.subtitle,
    required this.body,
    this.footer,
    required this.onClose,
  });

  /// 顶部居中主标题
  final String title;

  /// 居中标题下方的辅助说明，可为空
  final String? subtitle;

  /// 中部可滚动主体内容
  final Widget body;

  /// 固定在底部的操作区，可为空
  final Widget? footer;

  /// 右上角关闭按钮回调
  final VoidCallback onClose;

  /// 构建圣殿精炼抽屉框架
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final topBorderColor = colorScheme.outlineVariant.withValues(
      alpha: palette.isDark ? 0.32 : 0.58,
    );

    final topBar = AppCenteredBottomSheetHeader(
      title: title,
      subtitle: subtitle == '' ? null : subtitle,
      onClose: onClose,
      closeButtonBackground: palette.neutralChipBackground,
      dividerColor: palette.divider,
      titleTopPadding: 6,
    );

    final bottomBar = footer == null
        ? null
        : ColoredBox(
            color: palette.sheetBackground,
            child: SafeArea(
              top: false,
              left: false,
              right: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Divider(height: 1, thickness: 1, color: palette.divider),
                  Padding(
                    padding: AppSafeAreaInsets.fromLTRB(
                      context,
                      left: 16,
                      top: 10,
                      right: 16,
                      bottom: 12,
                    ),
                    child: footer!,
                  ),
                ],
              ),
            ),
          );

    // 底部操作栏始终贴合底边，正文保留独立滚动区域
    final content = SheetContentScaffold(
      backgroundColor: Colors.transparent,
      bottomBarVisibility: const BottomBarVisibility.always(
        ignoreBottomInset: true,
      ),
      topBar: topBar,
      body: SizedBox.expand(child: body),
      bottomBar: bottomBar,
    );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.sheetBackground,
          border: Border(top: BorderSide(color: topBorderColor)),
        ),
        child: SafeArea(
          top: false,
          left: false,
          right: false,
          bottom: footer == null,
          child: content,
        ),
      ),
    );
  }
}

/// 圣殿精炼分组卡片容器
class TempleRefineCard extends StatelessWidget {
  /// 创建圣殿精炼分组卡片容器
  ///
  /// [key] Flutter 组件标识
  /// [child] 卡片内容
  /// [padding] 卡片内边距
  /// [backgroundColor] 自定义背景色，可为空
  /// [borderColor] 自定义边框色，可为空
  const TempleRefineCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.backgroundColor,
    this.borderColor,
  });

  /// 卡片内容
  final Widget child;

  /// 卡片内边距
  final EdgeInsetsGeometry padding;

  /// 自定义背景色，可为空
  final Color? backgroundColor;

  /// 自定义边框色，可为空
  final Color? borderColor;

  /// 构建圣殿精炼分组卡片容器
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final palette = TempleRefinePalette(Theme.of(context).colorScheme);
    final resolvedBorder = borderColor ?? palette.border;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? palette.cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: resolvedBorder),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
