import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/tinygrail_asset_urls.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/core/widgets/character_avatar.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_basic_info.dart';
import 'package:magrail_app/features/user/model/user_balance_log_entry.dart';
import 'package:magrail_app/features/user/widgets/user_asset_record_pill.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 用户资金日志行
class UserBalanceLogRow extends StatelessWidget {
  /// 创建用户资金日志行
  ///
  /// [key] Flutter 组件标识
  /// [entry] 用户资金日志及角色查询
  /// [showFullBalance] 是否显示完整余额
  /// [onCharacterTap] 角色 ID 点击回调
  const UserBalanceLogRow({
    super.key,
    required this.entry,
    required this.showFullBalance,
    this.onCharacterTap,
  });

  /// 用户资金日志及角色查询
  final UserBalanceLogEntry entry;

  /// 是否显示完整余额
  final bool showFullBalance;

  /// 角色 ID 点击回调
  final ValueChanged<int>? onCharacterTap;

  static const Color _increaseColor = Color(0xFFFF5A91);
  static const Color _decreaseColor = Color(0xFF38A8E8);
  static const Color _shareIncreaseColor = Color(0xFF45D216);
  // 变动胶囊超过 1w 时改用 w/e 缩略避免挤占余额
  static const int _compactChangeThreshold = 10000;

  /// 构建用户资金日志行
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final item = entry.item;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        _formatBalance(item.balance),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                    ),
                    if (item.change != 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: UserAssetRecordPill(
                          text: _formatCurrencyChange(item.change),
                          accentColor: item.change > 0
                              ? _increaseColor
                              : _decreaseColor,
                        ),
                      ),
                    if (item.amount != 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: UserAssetRecordPill(
                          text: _formatShareChange(item.amount),
                          accentColor: item.amount > 0
                              ? _shareIncreaseColor
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  TinygrailFormatters.relativeTime(item.logTime),
                  maxLines: 1,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          _BalanceLogDescription(entry: entry, onCharacterTap: onCharacterTap),
        ],
      ),
    );
  }

  /// 格式化余额
  ///
  /// [value] 余额数值
  String _formatBalance(num value) {
    if (showFullBalance) {
      return Formatters.tinygrailCurrency(value);
    }

    return Formatters.tinygrailCompactValue(value, prefix: '₵');
  }

  /// 格式化资金变动
  ///
  /// [value] 资金变动数值
  String _formatCurrencyChange(double value) {
    final sign = value > 0 ? '+' : '-';
    if (value.abs() >= _compactChangeThreshold) {
      return '$sign${Formatters.tinygrailCompactValue(value.abs(), prefix: '₵')}';
    }

    return '$sign${Formatters.tinygrailCurrency(value.abs())}';
  }

  /// 格式化股份变动
  ///
  /// [value] 股份变动数量
  String _formatShareChange(int value) {
    final sign = value > 0 ? '+' : '';
    return Formatters.tinygrailCompactValue(value, prefix: sign);
  }
}

/// 用户资金日志描述
class _BalanceLogDescription extends StatelessWidget {
  /// 创建用户资金日志描述
  ///
  /// [entry] 日志描述片段与当前页的角色查询
  /// [onCharacterTap] 角色 ID 点击回调
  const _BalanceLogDescription({required this.entry, this.onCharacterTap});

  /// 日志描述片段与当前页的角色查询
  final UserBalanceLogEntry entry;

  /// 角色 ID 点击回调
  final ValueChanged<int>? onCharacterTap;

  /// 构建用户资金日志描述
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = TextStyle(
      color: colorScheme.onSurfaceVariant,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 1.25,
    );

    if (entry.description.isEmpty) {
      return Text('--', style: textStyle);
    }

    final lookup = entry.characters;
    if (lookup == null) {
      return Text(entry.description.single.text, style: textStyle);
    }

    final characters = lookup.characters;
    if (characters != null) {
      return _buildParts(textStyle, characters);
    }
    return FutureBuilder<Map<int, CharacterDetailBasicInfo>>(
      future: lookup.completed,
      builder: (context, _) => _buildParts(textStyle, lookup.characters),
    );
  }

  /// 排列普通文本和可点击的角色胶囊
  ///
  /// [textStyle] 普通文本样式
  /// [characters] 已取得的角色资料，等待查询时为空
  Widget _buildParts(
    TextStyle textStyle,
    Map<int, CharacterDetailBasicInfo>? characters,
  ) {
    return Wrap(
      spacing: 3,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final part in entry.description)
          if (part.characterId case final id?)
            _BalanceLogCharacterChip(
              characterId: id,
              character: characters?[id],
              isLoading: characters == null,
              onTap: onCharacterTap == null ? null : () => onCharacterTap!(id),
            )
          else
            Text(part.text, style: textStyle),
      ],
    );
  }
}

/// 显示日志引用的角色，资料未返回时保留胶囊位置
class _BalanceLogCharacterChip extends StatelessWidget {
  /// 创建资金日志角色胶囊
  ///
  /// [characterId] 点击后打开的角色 ID
  /// [character] 已取得的角色资料，可为空
  /// [isLoading] 是否正在查询角色资料
  /// [onTap] 打开角色详情的回调
  const _BalanceLogCharacterChip({
    required this.characterId,
    required this.character,
    required this.isLoading,
    required this.onTap,
  });

  static const _avatarSize = 20.0;
  static const _radius = BorderRadius.all(Radius.circular(999));

  /// 角色 ID
  final int characterId;

  /// 已取得的角色资料，可为空
  final CharacterDetailBasicInfo? character;

  /// 是否正在查询角色资料
  final bool isLoading;

  /// 打开角色详情的回调
  final VoidCallback? onTap;

  /// 构建角色胶囊，保留 ID 并在空间不足时缩略名称
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Skeletonizer.zone(
        child: Bone(width: 124, height: 26, borderRadius: _radius),
      );
    }

    final colorScheme = Theme.of(context).colorScheme;
    final name = TinygrailFormatters.decodeHtmlEntities(
      character?.name ?? '',
    ).trim();
    final icon = character?.icon.trim() ?? '';
    return Material(
      color: colorScheme.surfaceContainerHighest,
      borderRadius: _radius,
      child: InkWell(
        borderRadius: _radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 3, 8, 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CharacterAvatar(
                imageUrl: icon.isEmpty
                    ? ''
                    : TinygrailAssetUrls.normalizeAvatar(icon),
                size: _avatarSize,
                borderRadius: _avatarSize / 2,
              ),
              const SizedBox(width: 5),
              if (name.isNotEmpty)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 124),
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
                  ),
                ),
              Text(
                '#$characterId',
                maxLines: 1,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
