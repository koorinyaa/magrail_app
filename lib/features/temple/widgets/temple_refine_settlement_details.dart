part of 'temple_refine_settlement_animation.dart';

/// 构建结果页的角色信息、结算摘要与关闭操作
extension _TempleRefineSettlementDetails
    on _TempleRefineSettlementAnimationState {
  /// 在顶部显示角色名称与精炼模式，名称为空时显示角色编号
  ///
  /// [isCompact] 是否处于短屏紧凑高度
  /// [colorScheme] 当前主题配色方案
  Widget _buildTopTitleHeader({
    required bool isCompact,
    required ColorScheme colorScheme,
  }) {
    final trimmedName = widget.characterName.trim();
    final displayName = trimmedName.isEmpty
        ? '#${widget.characterId}'
        : trimmedName;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          displayName,
          textAlign: TextAlign.center,
          maxLines: isCompact ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: isCompact ? 15 : 17,
            fontWeight: FontWeight.w800,
            height: 1.22,
          ),
        ),
        SizedBox(height: isCompact ? 2 : 4),
        Text(
          '${widget.mode.label}精炼',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            height: 1.15,
          ),
        ),
      ],
    );
  }

  /// 显示精炼结果、等级变化、下次精炼状态和本次消耗
  ///
  /// [isCompact] 是否处于短屏紧凑高度
  /// [colorScheme] 当前主题配色方案
  /// [palette] 圣殿精炼语义色板
  /// [outcome] 服务端返回的本次精炼结果
  Widget _buildOutcomeStamp({
    required bool isCompact,
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
    required TempleRefineOutcome outcome,
  }) {
    final (outcomeFg, outcomeBg) = palette.colorsForOutcome(outcome);
    final delayMs = _timing.revealStamp;
    final beginY = switch (outcome) {
      TempleRefineOutcome.miracle || TempleRefineOutcome.success => 12.0,
      TempleRefineOutcome.stagnate => 0.0,
      TempleRefineOutcome.damage || TempleRefineOutcome.collapse => -10.0,
    };
    final record = widget.settlement.record;
    final levelChangeText = widget.previousLevel == widget.finalLevel
        ? '当前等级维持 +${widget.finalLevel}'
        : '+${widget.previousLevel} → +${widget.finalLevel}';
    final metaStyle = TextStyle(
      color: colorScheme.onSurfaceVariant,
      fontSize: isCompact ? 11.5 : 12.5,
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
      height: 1.35,
    );

    /// 构建结果摘要的居中文案
    ///
    /// [text] 需要显示的摘要
    /// [maxLines] 文案允许占用的最大行数
    Widget metaText(String text, {int maxLines = 1}) => Text(
      text,
      textAlign: TextAlign.center,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: metaStyle,
    );

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 16 : 22,
            vertical: isCompact ? 6 : 8,
          ),
          decoration: BoxDecoration(
            color: outcomeBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: outcomeFg.withValues(alpha: palette.isDark ? 0.56 : 0.38),
              width: 1.25,
            ),
          ),
          child: Text(
            outcome.settlementLabel,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: outcomeFg,
              fontSize: isCompact ? 14 : 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
              height: 1.15,
            ),
          ),
        ),
        SizedBox(height: isCompact ? 6 : 10),
        Text(
          levelChangeText,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: isCompact ? 13 : 14.5,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
            height: 1.2,
          ),
        ),
        SizedBox(height: isCompact ? 6 : 9),
        Text(
          '下一次 · ${outcome.nextStateName}',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: outcomeFg,
            fontSize: isCompact ? 12.5 : 13.5,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 3),
        metaText(
          '消耗 ${Formatters.tinygrailCurrency(record.cost)} 和 1 固定资产',
          maxLines: 2,
        ),
      ],
    );

    if (_isStaticReady) {
      return content;
    }
    return _animateReveal(content, (a) {
      a.fadeIn(delay: delayMs.ms, duration: 220.ms, curve: Curves.easeOutCubic);
      if (beginY != 0) {
        a.moveY(delay: delayMs.ms, duration: 220.ms, begin: beginY, end: 0);
      }
    });
  }

  /// 播放时为关闭按钮保留位置，避免结果显示后数字位置跳动
  ///
  /// [colorScheme] 当前主题配色
  /// [palette] 用于判断深浅主题的精炼色板
  Widget _buildCloseButton({
    required ColorScheme colorScheme,
    required TempleRefinePalette palette,
  }) {
    return Visibility(
      visible: _isStaticReady,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 184, maxWidth: 280),
        child: FilledButton(
          onPressed: _isStaticReady ? _handleCloseTap : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size(184, 48),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            shape: const StadiumBorder(),
            backgroundColor: palette.isDark
                ? colorScheme.surfaceContainerHighest
                : colorScheme.onSurface,
            foregroundColor: palette.isDark
                ? colorScheme.onSurface
                : colorScheme.surface,
          ),
          child: const Text(
            '关闭',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }

  /// 显示授权状态变化的提示，避免继续展示旧会话的精炼结果
  ///
  /// [colorScheme] 当前主题配色
  /// [palette] 用于判断深浅主题的精炼色板
  Widget _buildSessionInvalidatedView(
    ColorScheme colorScheme,
    TempleRefinePalette palette,
  ) {
    return PopScope(
      canPop: true,
      child: Material(
        type: MaterialType.canvas,
        color: palette.isDark
            ? const Color(0xFF0A0C12)
            : colorScheme.surfaceContainerLowest,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 36,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 12),
                Text(
                  '当前授权状态已变更',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _handleCloseTap,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(160, 46),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('关闭'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
