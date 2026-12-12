import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/widgets/temple_card.dart';
import 'package:magrail_app/features/user/model/user_temple_api_item.dart';
import 'package:magrail_app/features/user/widgets/user_temple_card.dart';
import 'package:magrail_app/features/user/widgets/user_temple_responsive_grid.dart';

import 'bot_primitives.dart';
import 'bot_selection_mark.dart';
import 'bot_ui_tokens.dart';

/// 在圣殿配置中展示封面、资产及选择状态
class BotTempleSelectionCard extends StatelessWidget {
  /// 创建圣殿选择卡片
  ///
  /// [key] Flutter 组件标识
  /// [item] 用户圣殿接口条目
  /// [ownerLabel] 卡片上显示的所属用户名称
  /// [width] 卡片宽度
  /// [selected] 圣殿是否已选中
  /// [enabled] 是否允许选择，达到数量上限的候选降低不透明度
  /// [onTap] 切换选择的回调
  /// [onRemove] 移除圣殿的回调
  const BotTempleSelectionCard({
    super.key,
    required this.item,
    required this.ownerLabel,
    required this.width,
    this.selected = false,
    this.enabled = true,
    this.onTap,
    this.onRemove,
  });

  /// 用户圣殿接口条目
  final UserTempleApiItem item;

  /// 卡片上显示的所属用户名称
  final String ownerLabel;

  /// 卡片宽度
  final double width;

  /// 圣殿是否已选中
  final bool selected;

  /// 是否允许选择
  final bool enabled;

  /// 切换选择的回调
  final VoidCallback? onTap;

  /// 移除圣殿的回调
  final VoidCallback? onRemove;

  /// 按用户圣殿卡片的尺寸计算高度
  ///
  /// [width] 卡片宽度
  static double heightForWidth(double width) =>
      UserTempleCard.heightForWidth(width);

  /// 构建可选择或移除的圣殿卡片
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final radius = BorderRadius.circular(24);
    final remove = onRemove;

    return SizedBox(
      width: width,
      height: heightForWidth(width),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: enabled ? 1 : 0.55,
            child: UserTempleCard(
              item: item,
              ownerLabel: ownerLabel,
              width: width,
              isPreview: true,
              showLinkedCover: false,
            ),
          ),
          if (selected)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: IgnorePointer(
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(
                        alpha: isDark ? 0.14 : 0.08,
                      ),
                      borderRadius: radius,
                      border: Border.all(color: colors.primary, width: 1.5),
                    ),
                  ),
                ),
              ),
            ),
          if (enabled && onTap != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 3 / 4,
                  child: Material(
                    type: MaterialType.transparency,
                    borderRadius: radius,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(onTap: onTap, borderRadius: radius),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap,
                  ),
                ),
              ],
            ),
          if (selected || remove != null)
            PositionedDirectional(
              end: 8,
              top: 8,
              child: remove != null
                  ? TempleCardEntryButton(
                      icon: LucideIcons.x,
                      onPressed: remove,
                    )
                  : const IgnorePointer(
                      child: BotSelectionMark(selected: true),
                    ),
            ),
        ],
      ),
    );
  }
}

/// 已选圣殿资料暂不可用时保留其网格位置的占位卡
class BotSelectedTemplePlaceholder extends StatelessWidget {
  /// 创建加载中、读取失败或未持有的圣殿占位卡
  ///
  /// [key] Flutter 组件标识
  /// [characterId] 已选圣殿的角色 ID
  /// [loading] 是否正在读取圣殿资料
  /// [failed] 圣殿资料是否读取失败
  /// [onRemove] 移除圣殿的回调，为空时隐藏移除按钮
  const BotSelectedTemplePlaceholder({
    super.key,
    required this.characterId,
    required this.loading,
    required this.failed,
    this.onRemove,
  });

  /// 已选圣殿的角色 ID
  final String characterId;

  /// 是否正在读取圣殿资料
  final bool loading;

  /// 圣殿资料是否读取失败
  final bool failed;

  /// 移除圣殿的回调，为空时隐藏移除按钮
  final VoidCallback? onRemove;

  /// 构建圆角占位、状态和移除按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final palette = BotPalette(Theme.of(context).colorScheme);
    final remove = onRemove;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (loading)
          const UserTempleCardSkeleton()
        else
          BotSurfaceCard(
            borderRadius: 24,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('#$characterId', textAlign: TextAlign.center),
                  const SizedBox(height: 6),
                  Text(
                    failed ? '资料读取失败' : '当前未持有此圣殿',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: failed ? palette.dangerForeground : null,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (remove != null)
          PositionedDirectional(
            top: 8,
            end: 8,
            child: TempleCardEntryButton(
              icon: LucideIcons.x,
              onPressed: remove,
            ),
          ),
      ],
    );
  }
}
