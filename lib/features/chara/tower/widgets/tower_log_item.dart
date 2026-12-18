part of 'tower_log_panel.dart';

/// 通天塔日志项
class _TowerLogItem extends StatelessWidget {
  /// 创建通天塔日志项
  ///
  /// [item] 通天塔日志接口条目
  /// [canOpenCharacter] 是否允许从日志打开角色页
  /// [showAttackUser] 是否显示受到攻击日志的用户信息
  const _TowerLogItem({
    required this.item,
    required this.canOpenCharacter,
    required this.showAttackUser,
  });

  /// 通天塔日志接口条目
  final TowerLogApiItem item;

  /// 是否允许从日志打开角色页
  final bool canOpenCharacter;

  /// 是否显示受到攻击日志的用户信息
  final bool showAttackUser;

  /// 构建日志条目，正文空间不足时把时间放在动作下方
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final icon = item.icon.trim();
    final avatarUrl = icon.isEmpty
        ? ''
        : TinygrailAssetUrls.normalizeAvatar(icon);
    final canNavigate = canOpenCharacter && item.characterId > 0;
    final avatarHeroTag = canNavigate
        ? createCharacterDetailAvatarHeroTag(
            characterId: item.characterId,
            avatarUrl: avatarUrl,
            source: item,
          )
        : null;
    final time = TinygrailFormatters.relativeTime(item.logTime);
    final timeStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w500,
      height: 1,
    );
    final timeLabel = Text(time, style: timeStyle, textAlign: TextAlign.end);
    final details = [
      Row(
        children: [
          Flexible(
            child: Text(
              TinygrailFormatters.decodeHtmlEntities(item.characterName),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(width: 6),
          _TowerLogRankBadge(rank: item.rank),
          _TowerLogRankChangeBadge(rank: item.rank, oldRank: item.oldRank),
        ],
      ),
      const SizedBox(height: 4),
      _TowerLogActionButton(
        item: item,
        showUser: item.type != TowerLogFilter.attacked.type || showAttackUser,
      ),
    ];

    return Material(
      color: Colors.transparent,
      child: SizedBox(
        width: double.infinity,
        child: InkWell(
          onTap: canNavigate
              ? () => _handleCharacterTap(context, avatarUrl, avatarHeroTag)
              : null,
          child: Padding(
            padding: AppSafeAreaInsets.symmetricHorizontal(
              context,
              horizontal: _towerLogHorizontalPadding,
              vertical: 8,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                const timeGap = 8.0;
                const chevronWidth = 20.0;
                final timeWidth = _towerLogTextWidth(context, time, timeStyle);
                // 先为角色名和动作留出随字号增长的空间，再决定时间能否同行
                final summaryWidth =
                    MediaQuery.textScalerOf(context).scale(12) * 10;
                final timeFits =
                    constraints.maxWidth >=
                    _towerLogAvatarSize +
                        _towerLogAvatarTextGap +
                        summaryWidth +
                        timeGap +
                        timeWidth +
                        (canOpenCharacter ? chevronWidth : 0);

                return Row(
                  children: [
                    _TowerLogAvatar(
                      imageUrl: avatarUrl,
                      heroTag: avatarHeroTag,
                    ),
                    const SizedBox(width: _towerLogAvatarTextGap),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ...details,
                          if (!timeFits) ...[
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerRight,
                              child: timeLabel,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (timeFits) ...[
                      const SizedBox(width: timeGap),
                      timeLabel,
                    ],
                    if (canOpenCharacter)
                      SizedBox(
                        width: chevronWidth,
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: chevronWidth,
                          color: colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.64,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// 处理角色区域点击
  ///
  /// [context] 当前组件树上下文
  /// [avatarUrl] 角色头像地址
  /// [avatarHeroTag] 入口头像转场标识
  void _handleCharacterTap(
    BuildContext context,
    String avatarUrl,
    String? avatarHeroTag,
  ) {
    openCharacterDetail(
      context,
      characterId: item.characterId,
      name: item.characterName,
      avatarUrl: avatarUrl,
      avatarHeroTag: avatarHeroTag,
    );
  }
}

/// 测量当前系统字号下单行日志文本的宽度
///
/// [context] 用于读取文字方向、默认样式和字号设置的组件树上下文
/// [text] 需要测量的文本
/// [style] 文本样式，可为空
double _towerLogTextWidth(BuildContext context, String text, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// 通天塔日志头像
class _TowerLogAvatar extends StatelessWidget {
  /// 创建通天塔日志头像
  ///
  /// [imageUrl] 头像地址
  /// [heroTag] 头像转场标识
  const _TowerLogAvatar({required this.imageUrl, required this.heroTag});

  /// 头像地址
  final String imageUrl;

  /// 头像转场标识
  final String? heroTag;

  /// 构建通天塔日志头像
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final avatar = CharacterAvatar(
      imageUrl: imageUrl,
      size: _towerLogAvatarSize,
      borderRadius: 12,
    );
    final resolvedHeroTag = heroTag?.trim();
    if (resolvedHeroTag == null || resolvedHeroTag.isEmpty) {
      return avatar;
    }

    return Hero(
      tag: resolvedHeroTag,
      transitionOnUserGestures: true,
      child: avatar,
    );
  }
}

/// 通天塔日志排名徽标
class _TowerLogRankBadge extends StatelessWidget {
  /// 创建通天塔日志排名徽标
  ///
  /// [rank] 通天塔排名
  const _TowerLogRankBadge({required this.rank});

  final int rank;

  /// 构建随系统字号调整高度的排名徽标
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isHighRank = rank > 0 && rank <= 500;

    return Container(
      constraints: const BoxConstraints(minHeight: 16),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isHighRank
            ? colorScheme.primary.withValues(alpha: 0.84)
            : colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        '#$rank',
        style: TextStyle(
          color: isHighRank ? colorScheme.onPrimary : colorScheme.onSurface,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}

/// 通天塔日志排名变化徽标
class _TowerLogRankChangeBadge extends StatelessWidget {
  /// 创建通天塔日志排名变化徽标
  ///
  /// [rank] 当前排名
  /// [oldRank] 变动前排名
  const _TowerLogRankChangeBadge({required this.rank, required this.oldRank});

  /// 当前排名
  final int rank;

  /// 变动前排名
  final int oldRank;

  /// 构建通天塔日志排名变化徽标
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    if (oldRank <= 0 || rank == oldRank) {
      return const SizedBox.shrink();
    }

    final promoted = rank < oldRank;
    final value = (rank - oldRank).abs();
    return NumericChangeBadge(text: '$value', increased: promoted);
  }
}

/// 通天塔日志行为按钮
class _TowerLogActionButton extends StatelessWidget {
  /// 创建通天塔日志行为按钮
  ///
  /// [item] 通天塔日志接口条目
  /// [showUser] 是否显示用户信息并允许打开用户详情
  const _TowerLogActionButton({required this.item, required this.showUser});

  final TowerLogApiItem item;

  /// 是否显示用户信息并允许打开用户详情
  final bool showUser;

  /// 构建通天塔日志行为按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final username = showUser ? item.userName.trim() : '';
    final nickname = showUser
        ? TinygrailFormatters.decodeHtmlEntities(item.nickname)
        : '';
    final displayName = nickname.isEmpty ? username : nickname;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: username.isEmpty
            ? null
            : () => context.pushNamed(
                'userDetail',
                queryParameters: {'username': username},
              ),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: _TowerLogActionText(item: item, displayName: displayName),
        ),
      ),
    );
  }
}

/// 通天塔日志行为文本
class _TowerLogActionText extends StatelessWidget {
  /// 创建通天塔日志行为文本
  ///
  /// [item] 通天塔日志接口条目
  /// [displayName] 用户昵称或用户名，隐藏或缺少用户信息时为空字符串
  const _TowerLogActionText({required this.item, required this.displayName});

  final TowerLogApiItem item;

  /// 用户昵称或用户名，隐藏或缺少用户信息时为空字符串
  final String displayName;

  /// 构建动作、用户及数值，优先给动作和数值留出空间
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final action = _resolveAction();
    final amount = Formatters.groupedNumber(item.amount.abs());
    final amountText = ' ${_resolveAmountText(amount)}';

    final style = TextStyle(
      color: _resolveColor(),
      fontSize: 12,
      fontWeight: FontWeight.w700,
      height: 1.1,
    );

    final actionLabel = Text(action, style: style);
    final amountLabel = Text(amountText, style: style);
    final userLabel = displayName.isEmpty
        ? null
        : Text(
            '@$displayName',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          );
    final showStar = item.type == TowerLogFilter.starUpgrade.type;
    const star = Icon(
      Symbols.star,
      size: 12,
      fill: 1,
      color: Color(0xFFF2B72F),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final requiredWidth =
            _towerLogTextWidth(context, action, style) +
            _towerLogTextWidth(context, amountText, style) +
            (userLabel == null ? 0 : 4) +
            (showStar ? 15 : 0);
        if (constraints.maxWidth < requiredWidth) {
          return Wrap(
            spacing: 4,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              actionLabel,
              ?userLabel,
              amountLabel,
              if (showStar) star,
            ],
          );
        }
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            actionLabel,
            if (userLabel != null) ...[
              const SizedBox(width: 4),
              Flexible(child: userLabel),
            ],
            amountLabel,
            if (showStar) ...[const SizedBox(width: 3), star],
          ],
        );
      },
    );
  }

  /// 解析行为文案
  String _resolveAction() {
    return switch (item.type) {
      0 => '星之力',
      2 => '鲤鱼之眼',
      3 => '精炼成功',
      4 => '精炼失败',
      5 => '星之力',
      1 => '受到攻击',
      _ => '未知',
    };
  }

  /// 解析行为数量文案
  ///
  /// [amount] 格式化后的行为数量
  String _resolveAmountText(String amount) {
    final prefix = switch (item.type) {
      0 || 2 || 3 || 4 || 5 => '+',
      1 => '-',
      _ => '',
    };

    return '$prefix$amount';
  }

  /// 解析行为颜色
  Color _resolveColor() {
    return switch (item.type) {
      0 || 2 || 3 || 5 => const Color(0xFFFF5A91),
      1 || 4 => const Color(0xFF38A8E8),
      _ => const Color(0xFF8A8F98),
    };
  }
}
