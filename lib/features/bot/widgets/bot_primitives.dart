import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/utils/tinygrail_asset_urls.dart';
import 'package:magrail_app/core/widgets/character_avatar.dart';
import 'package:magrail_app/core/widgets/temple_cover_image.dart';

import 'bot_ui_tokens.dart';

/// 状态标签色调类型
enum BotChipTone {
  /// 中性
  neutral,

  /// 强调色
  accent,

  /// 成功态
  success,

  /// 警示态
  warning,

  /// 危险态
  danger,
}

/// 按钮外观变体
enum BotButtonVariant {
  /// 主强调按钮
  primary,

  /// 次级中性按钮
  secondary,

  /// 轻描边按钮
  ghost,

  /// 危险操作按钮
  danger,
}

/// Bot 页面和抽屉共用的操作按钮
class BotActionButton extends StatelessWidget {
  /// 创建操作按钮
  ///
  /// [key] Flutter 组件标识
  /// [label] 按钮文字，省略时使用圆形图标按钮
  /// [icon] 按钮图标，纯图标按钮时必填
  /// [variant] 按钮视觉变体
  /// [compact] 是否使用紧凑高度
  /// [loading] 是否显示加载指示器
  /// [customColor] 危险操作按钮的自定义背景色
  /// [onPressed] 点击回调，空值表示禁用
  const BotActionButton({
    super.key,
    this.label,
    this.icon,
    this.variant = BotButtonVariant.primary,
    this.compact = false,
    this.loading = false,
    this.customColor,
    required this.onPressed,
  }) : assert(label != null || icon != null);

  /// 按钮文字，空值表示纯图标按钮
  final String? label;

  /// 可选左侧图标
  final IconData? icon;

  /// 按钮视觉变体
  final BotButtonVariant variant;

  /// 是否使用紧凑高度
  final bool compact;

  /// 是否显示加载指示器
  final bool loading;

  /// 危险操作按钮的自定义背景色
  final Color? customColor;

  /// 点击回调
  final VoidCallback? onPressed;

  /// 构建操作按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final disabled = onPressed == null || loading;
    final buttonLabel = label;
    final height = compact ? 34.0 : 40.0;

    final Color bg;
    final Color fg;
    BorderSide? side;
    switch (variant) {
      case BotButtonVariant.primary:
        bg = colorScheme.primary;
        fg = colorScheme.onPrimary;
      case BotButtonVariant.secondary:
        bg = colorScheme.onSurface.withValues(
          alpha: palette.isDark ? 0.12 : 0.07,
        );
        fg = colorScheme.onSurface;
      case BotButtonVariant.ghost:
        bg = Colors.transparent;
        fg = colorScheme.onSurfaceVariant;
        side = BorderSide(
          color: colorScheme.outlineVariant.withValues(
            alpha: palette.isDark ? 0.36 : 0.54,
          ),
        );
      case BotButtonVariant.danger:
        bg = customColor ?? palette.dangerForeground;
        fg = customColor == null
            ? colorScheme.onError
            : _resolveContrastForeground(bg, colorScheme.onError);
    }

    final indicator = loading
        ? SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        : icon == null
        ? null
        : Icon(
            icon,
            size: buttonLabel == null ? 16 : (compact ? 14 : 15),
            color: fg,
          );

    return Opacity(
      opacity: disabled ? 0.52 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: side ?? BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: disabled ? null : onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: buttonLabel == null
                ? SizedBox.square(
                    dimension: height,
                    child: Center(child: indicator),
                  )
                : Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 13 : 16,
                      vertical: compact ? 6 : 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (indicator != null) ...[
                          indicator,
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            buttonLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: fg,
                              fontSize: compact ? 12 : 13,
                              fontWeight: compact
                                  ? FontWeight.w700
                                  : FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  /// 选择与按钮背景对比度更高的前景色
  ///
  /// [background] 按钮背景色
  /// [darkFallback] 与白色比较的主题前景色，亮度过高时改用黑色
  Color _resolveContrastForeground(Color background, Color darkFallback) {
    final bgLum = background.computeLuminance();
    final whiteContrast = 1.05 / (bgLum + 0.05);
    final darkCandidate = darkFallback.computeLuminance() < 0.2
        ? darkFallback
        : Colors.black;
    final darkContrast =
        (bgLum + 0.05) / (darkCandidate.computeLuminance() + 0.05);
    return whiteContrast >= darkContrast ? Colors.white : darkCandidate;
  }
}

/// 卡片表面分组组件
class BotSurfaceCard extends StatelessWidget {
  /// 创建卡片表面分组组件
  ///
  /// [key] Flutter 组件标识
  /// [child] 卡片内部内容
  /// [padding] 卡片内边距
  /// [borderColor] 自定义边框色
  /// [backgroundColor] 自定义背景色
  /// [borderRadius] 圆角半径
  const BotSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderColor,
    this.backgroundColor,
    this.borderRadius = 16,
  });

  /// 卡片内部内容
  final Widget child;

  /// 卡片内边距
  final EdgeInsetsGeometry padding;

  /// 自定义边框色
  final Color? borderColor;

  /// 自定义背景色
  final Color? backgroundColor;

  /// 圆角半径
  final double borderRadius;

  /// 构建卡片表面分组组件
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final resolvedBorderColor =
        borderColor ??
        (palette.isDark
            ? colorScheme.outlineVariant.withValues(alpha: 0.24)
            : null);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? palette.cardSurface,
        borderRadius: BorderRadius.circular(borderRadius),
        border: resolvedBorderColor == null
            ? null
            : Border.all(color: resolvedBorderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: palette.isDark ? 0.14 : 0.025,
            ),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// 柔和状态胶囊标签
class BotStatusChip extends StatelessWidget {
  /// 创建柔和状态胶囊标签
  ///
  /// [key] Flutter 组件标识
  /// [label] 标签文字
  /// [tone] 语义色调
  /// [icon] 可选左侧图标
  /// [minHeight] 胶囊最小高度，用于与相邻的预览胶囊对齐
  /// [borderRadius] 标签圆角，默认使用全圆角
  const BotStatusChip({
    super.key,
    required this.label,
    this.tone = BotChipTone.neutral,
    this.icon,
    this.minHeight = 0,
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
  });

  /// 标签文字
  final String label;

  /// 语义色调
  final BotChipTone tone;

  /// 可选左侧图标
  final IconData? icon;

  /// 胶囊最小高度
  final double minHeight;

  /// 标签圆角
  final BorderRadius borderRadius;

  /// 构建柔和状态胶囊标签
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);
    final (bg, fg) = switch (tone) {
      BotChipTone.neutral => (
        palette.neutralChipBackground,
        colorScheme.onSurfaceVariant,
      ),
      BotChipTone.accent => (
        colorScheme.primary.withValues(alpha: palette.isDark ? 0.18 : 0.12),
        colorScheme.primary,
      ),
      BotChipTone.success => (
        palette.successBackground,
        palette.successForeground,
      ),
      BotChipTone.warning => (
        palette.warningBackground,
        palette.warningForeground,
      ),
      BotChipTone.danger => (
        palette.dangerBackground,
        palette.dangerForeground,
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: borderRadius,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 11, color: fg),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 以圣殿卡片的纵横比显示紧凑封面，GIF 默认停在首帧
class BotTempleThumbnail extends StatelessWidget {
  /// 创建 3:4 圣殿封面缩略图
  ///
  /// [key] Flutter 组件标识
  /// [coverUrl] 小尺寸封面地址，缺失时使用圣殿占位
  /// [height] 封面显示高度
  const BotTempleThumbnail({
    super.key,
    required this.coverUrl,
    required this.height,
  });

  /// 小尺寸封面地址
  final String coverUrl;

  /// 封面显示高度
  final double height;

  /// 构建圣殿封面及其占位
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final cover = TempleCoverImage(
      coverUrl: coverUrl,
      avatarUrl: '',
      placeholderIconSize: height / 2,
    );
    return SizedBox(
      width: height * 3 / 4,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: TinygrailAssetUrls.isGifCover(coverUrl)
            ? TempleCoverPlayback(coverUrls: [coverUrl], child: cover)
            : cover,
      ),
    );
  }
}

/// 展示角色头像或圣殿封面及状态标记的紧凑胶囊
class BotCharacterChip extends StatelessWidget {
  /// 创建紧凑角色展示胶囊
  ///
  /// [key] Flutter 组件标识
  /// [characterId] 角色 ID 文本
  /// [name] 角色名称，允许为空字符串
  /// [avatarUrl] 头像地址
  /// [templeCoverUrl] 圣殿封面地址，空字符串显示封面占位，空值显示角色头像
  /// [badgeLabel] 可选状态标记文案
  /// [badgeTone] 状态标记色调
  /// [reached] 是否显示达标勾选
  /// [onTap] 点击角色时的回调
  const BotCharacterChip({
    super.key,
    required this.characterId,
    required this.name,
    this.avatarUrl = '',
    this.templeCoverUrl,
    this.badgeLabel,
    this.badgeTone = BotChipTone.neutral,
    this.reached = false,
    this.onTap,
  });

  static const double _imageHeight = 20;
  static const double _verticalPadding = 3;

  /// 预览胶囊的基础高度，供同排的计数标签对齐
  static const double minHeight = _imageHeight + _verticalPadding * 2;

  /// 圣殿预览和同组计数标签使用的小圆角
  static const BorderRadius templeBorderRadius = BorderRadius.all(
    Radius.circular(6),
  );

  /// 角色 ID 文本
  final String characterId;

  /// 角色名称
  final String name;

  /// 头像地址
  final String avatarUrl;

  /// 圣殿封面地址，空值表示使用角色头像
  final String? templeCoverUrl;

  /// 可选状态标记文案
  final String? badgeLabel;

  /// 状态标记色调
  final BotChipTone badgeTone;

  /// 是否显示达标勾选
  final bool reached;

  /// 点击角色时的回调
  final VoidCallback? onTap;

  /// 构建紧凑角色展示胶囊
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = BotPalette(colorScheme);

    final content = DecoratedBox(
      decoration: BoxDecoration(
        color: palette.subtleSurface,
        borderRadius: templeCoverUrl == null
            ? const BorderRadius.all(Radius.circular(999))
            : templeBorderRadius,
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          4,
          _verticalPadding,
          8,
          _verticalPadding,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (templeCoverUrl case final coverUrl?)
              BotTempleThumbnail(coverUrl: coverUrl, height: _imageHeight)
            else
              CharacterAvatar(
                imageUrl: avatarUrl,
                size: _imageHeight,
                borderRadius: 999,
              ),
            const SizedBox(width: 6),
            if (name.isNotEmpty) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 112),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                '#$characterId',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (reached) ...[
              const SizedBox(width: 4),
              Icon(
                LucideIcons.circleCheck,
                size: 13,
                color: palette.successForeground,
              ),
            ],
            if (badgeLabel != null && badgeLabel!.isNotEmpty) ...[
              const SizedBox(width: 5),
              BotStatusChip(label: badgeLabel!, tone: badgeTone),
            ],
          ],
        ),
      ),
    );

    if (onTap == null) {
      return content;
    }
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: content,
    );
  }
}
