part of 'temple_asset_refine_sheet_sections.dart';

/// 悬浮在页面顶部安全区边缘的返回与辅助功能栏
class TempleRefineFloatingTopBar extends StatelessWidget {
  /// 创建顶部悬浮返回与辅助功能栏
  ///
  /// [key] Flutter 组件标识
  /// [controller] 精炼页面状态控制器
  /// [onBack] 点击返回按钮回调
  /// [onOpenHistory] 点击记录按钮回调
  /// [onOpenRules] 点击规则按钮回调
  /// [onToggleAnimation] 点击动效开关回调
  const TempleRefineFloatingTopBar({
    super.key,
    required this.controller,
    required this.onBack,
    required this.onOpenHistory,
    required this.onOpenRules,
    required this.onToggleAnimation,
  });

  /// 精炼页面状态控制器
  final TempleRefineV2Controller controller;

  /// 点击返回按钮回调
  final VoidCallback onBack;

  /// 点击记录按钮回调
  final VoidCallback onOpenHistory;

  /// 点击规则按钮回调
  final VoidCallback onOpenRules;

  /// 点击动效开关回调
  final VoidCallback onToggleAnimation;

  /// 构建顶部悬浮返回与辅助功能栏
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);
    final panel = controller.panel;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animHighlighted = !reduceMotion && controller.animationEnabled;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FloatingCircleButton(
              icon: Icons.chevron_left_rounded,
              iconSize: 24,
              palette: palette,
              onPressed: onBack,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 6,
                runSpacing: 6,
                children: [
                  _FloatingPillButton(
                    icon: animHighlighted
                        ? Icons.auto_awesome_rounded
                        : Icons.motion_photos_off_rounded,
                    label: reduceMotion
                        ? (controller.animationEnabled ? '无动画（系统）' : '无动画')
                        : (controller.animationEnabled ? '动画：开' : '无动画'),
                    highlighted: animHighlighted,
                    palette: palette,
                    onPressed: onToggleAnimation,
                  ),
                  _FloatingPillButton(
                    icon: Icons.history_rounded,
                    label: '记录',
                    palette: palette,
                    onPressed: panel == null ? null : onOpenHistory,
                  ),
                  _FloatingPillButton(
                    icon: Icons.menu_book_rounded,
                    label: '规则',
                    palette: palette,
                    onPressed: onOpenRules,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 顶部悬浮圆形半透明图标按钮
class _FloatingCircleButton extends StatelessWidget {
  /// 创建悬浮圆形图标按钮
  ///
  /// [icon] 图标样式
  /// [iconSize] 图标尺寸
  /// [palette] 精炼语义色板
  /// [onPressed] 点击回调，空值表示禁用
  const _FloatingCircleButton({
    required this.icon,
    required this.iconSize,
    required this.palette,
    required this.onPressed,
  });

  /// 图标样式
  final IconData icon;

  /// 图标尺寸
  final double iconSize;

  /// 精炼语义色板
  final TempleRefinePalette palette;

  /// 点击回调，空值表示禁用
  final VoidCallback? onPressed;

  /// 构建悬浮圆形图标按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final disabled = onPressed == null;

    return Opacity(
      opacity: disabled ? 0.50 : 1,
      child: Material(
        color: palette.floatingControlBackground,
        shape: CircleBorder(
          side: BorderSide(color: palette.floatingControlBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 36,
            child: Center(
              child: Icon(icon, size: iconSize, color: colorScheme.onSurface),
            ),
          ),
        ),
      ),
    );
  }
}

/// 顶部悬浮半透明胶囊按钮
class _FloatingPillButton extends StatelessWidget {
  /// 创建悬浮胶囊按钮
  ///
  /// [icon] 左侧图标
  /// [label] 按钮文案
  /// [palette] 精炼语义色板
  /// [onPressed] 点击回调，空值表示禁用
  /// [highlighted] 是否使用主色高亮文字与边框
  const _FloatingPillButton({
    required this.icon,
    required this.label,
    required this.palette,
    required this.onPressed,
    this.highlighted = false,
  });

  /// 左侧图标
  final IconData icon;

  /// 按钮文案
  final String label;

  /// 精炼语义色板
  final TempleRefinePalette palette;

  /// 点击回调，空值表示禁用
  final VoidCallback? onPressed;

  /// 是否使用主色高亮文字与边框
  final bool highlighted;

  /// 构建悬浮胶囊按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final disabled = onPressed == null;
    final fg = highlighted ? colorScheme.primary : colorScheme.onSurface;
    final borderColor = highlighted
        ? colorScheme.primary.withValues(alpha: palette.isDark ? 0.56 : 0.44)
        : palette.floatingControlBorder;
    final labelStyle = TextStyle(
      color: fg,
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      height: 1.15,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );

    return Opacity(
      opacity: disabled ? 0.48 : 1,
      child: Material(
        color: palette.floatingControlBackground,
        shape: StadiumBorder(side: BorderSide(color: borderColor)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(icon, size: 13.5, color: fg),
                  const SizedBox(width: 4),
                  Text(label, style: labelStyle),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 复用正式布局的精炼加载骨架，保持模式选择和概率明细的位置一致
class TempleRefineBodyLoadingSkeleton extends StatelessWidget {
  /// 创建精炼页面首次加载正文骨架
  ///
  /// [key] Flutter 组件标识
  const TempleRefineBodyLoadingSkeleton({super.key});

  /// 构建精炼页面首次加载正文骨架
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = TempleRefinePalette(colorScheme);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TempleRefineModeSelector.buildModeSection(
          context: context,
          itemCount: TempleRefineMode.values.length,
          itemBuilder: (context, index) {
            final mode = TempleRefineMode.values[index];
            return _ModeSkeletonTile(mode: mode, palette: palette);
          },
        ),
        const SizedBox(height: 10),
        const TempleRefineOddsCard(),
      ],
    );
  }
}

/// 使用正式卡片的尺寸为模式名称和费用占位
class _ModeSkeletonTile extends StatelessWidget {
  /// 创建单个模式槽位骨架
  ///
  /// [mode] 精炼模式枚举
  /// [palette] 精炼语义色板
  const _ModeSkeletonTile({required this.mode, required this.palette});

  /// 精炼模式枚举
  final TempleRefineMode mode;

  /// 精炼语义色板
  final TempleRefinePalette palette;

  /// 构建单个模式槽位骨架
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return TempleRefineModeSelector.buildModeSlot(
      context: context,
      palette: palette,
      mode: mode,
      selected: false,
      recommended: false,
      noAnimation: true,
      priceChild: Skeletonizer(
        enabled: true,
        child: Text(
          // 占位文字用于保持加载前后的行高和列宽一致
          Formatters.tinygrailCompactCurrency(100000),
          textAlign: TextAlign.center,
          style: TempleRefineModeSelector.priceTextStyle(
            color: colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

/// 在等级旁显示本次结算的非零等级变化
class _LevelDeltaIndicator extends StatelessWidget {
  /// 创建结算非零等级差值提示
  ///
  /// [delta] 结算最终等级与结算前等级的差值
  /// [palette] 圣殿精炼语义色板
  const _LevelDeltaIndicator({required this.delta, required this.palette});

  /// 结算最终等级与结算前等级的差值
  final int delta;

  /// 圣殿精炼语义色板
  final TempleRefinePalette palette;

  /// 构建结算非零等级差值提示
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    if (delta == 0) {
      return const SizedBox.shrink();
    }

    final isIncrease = delta > 0;
    final color = isIncrease
        ? palette.successForeground
        : palette.dangerForeground;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            isIncrease ? LucideIcons.arrowUp : LucideIcons.arrowDown,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 1),
          Text(
            '${delta.abs()}',
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              height: 1.1,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// 显示固定资产占上限的比例
class _AssetProgressBar extends StatelessWidget {
  /// 创建固定资产占比细进度条
  ///
  /// [progress] 0 至 1 的固定资产占固定资产上限比例
  /// [barColor] 进度条填充色
  /// [trackColor] 进度条底轨颜色
  const _AssetProgressBar({
    required this.progress,
    required this.barColor,
    required this.trackColor,
  });

  /// 0 至 1 的固定资产占固定资产上限比例
  final double progress;

  /// 进度条填充色
  final Color barColor;

  /// 进度条底轨颜色
  final Color trackColor;

  /// 构建固定资产占比细进度条
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 4,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: trackColor),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: progress.clamp(0.0, 1.0),
              child: ColoredBox(color: barColor),
            ),
          ],
        ),
      ),
    );
  }
}
