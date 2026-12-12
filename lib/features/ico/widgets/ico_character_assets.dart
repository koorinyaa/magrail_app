import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/tinygrail_asset_urls.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/core/utils/tinygrail_ico_time.dart';
import 'package:magrail_app/features/chara/detail/character_detail_hero.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_ico_prediction.dart';
import 'package:magrail_app/features/chara/widgets/character_asset_chips.dart';
import 'package:magrail_app/features/chara/widgets/character_asset_preview_carousel.dart';
import 'package:magrail_app/features/chara/widgets/character_asset_row_components.dart';
import 'package:magrail_app/features/ico/model/ico_character_entry.dart';

/// ICO 角色横向预览栏
class IcoCharacterCarousel extends StatelessWidget {
  /// 创建 ICO 角色横向预览栏
  ///
  /// [key] Flutter 组件标识
  /// [items] ICO 角色预览条目
  /// [isLoading] 是否正在加载
  /// [emptyMessage] 空状态文案
  /// [onIcoTap] ICO 条目点击回调
  const IcoCharacterCarousel({
    super.key,
    required this.items,
    required this.isLoading,
    required this.emptyMessage,
    this.onIcoTap,
  });

  /// ICO 角色预览条目
  final List<IcoCharacterEntry>? items;

  /// 是否正在加载
  final bool isLoading;

  /// 空状态文案
  final String emptyMessage;

  /// ICO 条目点击回调
  final void Function(IcoCharacterEntry item, String? avatarHeroTag)? onIcoTap;

  /// 构建 ICO 角色横向预览栏
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return CharacterAssetPreviewCarousel<IcoCharacterEntry>(
      items: items,
      isLoading: isLoading,
      emptyMessage: emptyMessage,
      skeletonTrailingWidth: 84,
      itemBuilder: (context, item) {
        final avatarUrl = TinygrailAssetUrls.normalizeAvatar(item.icon);
        final avatarHeroTag = createCharacterDetailAvatarHeroTag(
          characterId: item.characterId,
          avatarUrl: avatarUrl,
          source: item,
        );

        return IcoCharacterRow(
          item: item,
          avatarHeroTag: avatarHeroTag,
          onTap: onIcoTap == null
              ? null
              : () => onIcoTap?.call(item, avatarHeroTag),
        );
      },
    );
  }
}

/// ICO 角色 sliver 列表
class IcoCharacterSliverList extends StatelessWidget {
  /// 创建 ICO 角色 sliver 列表
  ///
  /// [key] Flutter 组件标识
  /// [items] ICO 角色条目
  /// [onIcoTap] ICO 条目点击回调
  /// [selectionBuilder] 选择模式下每个条目的标记、可点击状态和选中状态
  const IcoCharacterSliverList({
    super.key,
    required this.items,
    this.onIcoTap,
    this.selectionBuilder,
  });

  /// ICO 角色条目
  final List<IcoCharacterEntry> items;

  /// ICO 条目点击回调
  final void Function(IcoCharacterEntry item, String? avatarHeroTag)? onIcoTap;

  /// 选择模式下每个条目的标记、可点击状态和选中状态
  final ({Widget mark, bool enabled, bool selected}) Function(
    IcoCharacterEntry item,
  )?
  selectionBuilder;

  /// 构建 ICO 角色 sliver 列表
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return SliverFixedExtentList(
      itemExtent: _IcoCharacterListMetrics.itemExtent,
      delegate: SliverChildBuilderDelegate((context, index) {
        final item = items[index];
        final selection = selectionBuilder?.call(item);
        // 一级预览进入二级列表时不做 Hero，列表进入角色详情仍保留独立转场标识
        final avatarHeroTag = selection == null
            ? createCharacterDetailAvatarHeroTag(
                characterId: item.characterId,
                avatarUrl: TinygrailAssetUrls.normalizeAvatar(item.icon),
                source: item,
                heroTagPrefix: 'ico-list-character-detail-avatar',
              )
            : null;
        final enabled = selection?.enabled ?? true;
        final row = IcoCharacterRow(
          item: item,
          avatarHeroTag: avatarHeroTag,
          onTap: !enabled || onIcoTap == null
              ? null
              : () => onIcoTap?.call(item, avatarHeroTag),
          contentPadding: AppSafeAreaInsets.fromLTRB(
            context,
            left: 18,
            top: 0,
            right: 18,
            bottom: 0,
          ),
          tapBorderRadius: BorderRadius.zero,
          selectionMark: selection?.mark,
          isSelected: selection?.selected ?? false,
        );

        return CharacterAssetListItemShell(
          showDivider: index < items.length - 1,
          dividerLeadingInset:
              _IcoCharacterListMetrics.textLeadingInset +
              (selection == null
                  ? 0
                  : _IcoCharacterListMetrics.selectionExtent),
          child: enabled ? row : Opacity(opacity: 0.5, child: row),
        );
      }, childCount: items.length),
    );
  }
}

/// ICO 角色行
class IcoCharacterRow extends StatelessWidget {
  /// 创建 ICO 角色行
  ///
  /// [key] Flutter 组件标识
  /// [item] ICO 角色条目
  /// [avatarHeroTag] 头像转场标识
  /// [onTap] 条目点击回调
  /// [contentPadding] 行内容内边距
  /// [tapBorderRadius] 点击反馈圆角
  /// [selectionMark] 用作候选项时显示在头像左侧的选择标记
  /// [isSelected] 候选项是否已选中
  const IcoCharacterRow({
    super.key,
    required this.item,
    this.avatarHeroTag,
    this.onTap,
    this.contentPadding = const EdgeInsets.symmetric(horizontal: 6),
    this.tapBorderRadius,
    this.selectionMark,
    this.isSelected = false,
  });

  /// ICO 角色条目
  final IcoCharacterEntry item;

  /// 头像转场标识
  final String? avatarHeroTag;

  /// 条目点击回调
  final VoidCallback? onTap;

  /// 行内容内边距
  final EdgeInsetsGeometry contentPadding;

  /// 点击反馈圆角
  final BorderRadius? tapBorderRadius;

  /// 用作候选项时显示的选择标记
  final Widget? selectionMark;

  /// 候选项是否已选中
  final bool isSelected;

  /// 构建 ICO 角色行
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final avatarUrl = TinygrailAssetUrls.normalizeAvatar(item.icon);
    final prediction = CharacterDetailIcoPrediction.fromTotals(
      total: item.total,
      users: item.users,
    );
    final remainingTime = resolveTinygrailIcoRemainingTime(item.end);
    final remainingTimeChip = CharacterAssetTrailingChip(
      text: remainingTime.text,
      accentColor: remainingTime.accentColor,
    );
    final mark = selectionMark;

    return CharacterAssetRowShell(
      name: TinygrailFormatters.decodeHtmlEntities(item.name),
      avatarUrl: avatarUrl,
      avatarHeroTag: avatarHeroTag,
      level: prediction.level,
      metrics: [
        CharacterAssetMetric(
          value:
              '${Formatters.tinygrailCurrency(item.total)} / ${_formatUsers(item.users)}人',
          isValueMuted: true,
        ),
        CharacterAssetMetric(
          value: '${prediction.percent}%',
          isValueMuted: true,
        ),
      ],
      leading: mark == null
          ? null
          : SizedBox(
              width: _IcoCharacterListMetrics.selectionExtent,
              child: Align(alignment: Alignment.centerLeft, child: mark),
            ),
      trailing: remainingTimeChip,
      onTap: onTap,
      backgroundColor: isSelected
          ? colorScheme.primary.withValues(alpha: isDark ? 0.14 : 0.08)
          : Colors.transparent,
      contentPadding: contentPadding,
      tapBorderRadius: tapBorderRadius,
    );
  }

  /// 格式化 ICO 参与人数
  ///
  /// [value] 原始人数
  String _formatUsers(int value) {
    if (value <= 0) {
      return '0';
    }

    return Formatters.groupedNumber(value);
  }
}

/// ICO 角色列表尺寸
final class _IcoCharacterListMetrics {
  /// 禁止创建 ICO 角色列表尺寸实例
  const _IcoCharacterListMetrics._();

  /// 列表条目高度
  static const double itemExtent = 68;

  /// 普通条目左侧留白、头像及头像与文本间距的总宽
  static const double textLeadingInset = 74;

  /// 选择标记宽度与标记到头像的间距
  static const double selectionExtent = 26;
}
