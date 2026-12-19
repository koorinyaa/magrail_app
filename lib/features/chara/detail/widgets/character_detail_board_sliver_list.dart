import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_board_member.dart';
import 'package:magrail_app/features/chara/detail/model/character_detail_temple_item.dart';
import 'package:magrail_app/features/chara/detail/widgets/character_detail_board_member_row.dart';
import 'package:magrail_app/features/chara/widgets/character_asset_row_components.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 角色董事会 sliver 列表
class CharacterDetailBoardSliverList extends StatelessWidget {
  /// 创建角色董事会 sliver 列表
  ///
  /// [key] Flutter 组件标识
  /// [items] 董事会成员
  /// [totalShares] 角色流通股份
  /// [templeFor] 成员圣殿查询回调，可为空
  /// [showSerialNumber] 是否显示带序号的董事会行，关闭时显示已隐藏用户行
  /// [onItemBuilt] 条目构建回调
  /// [onMemberTap] 成员点击回调
  /// [onTempleTap] 圣殿数据点击回调
  /// [onRevealStock] 未公开持股查询回调
  const CharacterDetailBoardSliverList({
    super.key,
    required this.items,
    required this.totalShares,
    this.templeFor,
    this.showSerialNumber = true,
    this.onItemBuilt,
    this.onMemberTap,
    this.onTempleTap,
    this.onRevealStock,
  });

  /// 董事会成员
  final List<CharacterDetailBoardMember> items;

  /// 角色流通股份
  final int totalShares;

  /// 成员圣殿查询回调，可为空
  final CharacterDetailTempleItem? Function(CharacterDetailBoardMember member)?
  templeFor;

  /// 是否显示带序号的董事会行，关闭时显示已隐藏用户行
  final bool showSerialNumber;

  /// 条目构建回调
  final ValueChanged<int>? onItemBuilt;

  /// 成员点击回调
  final ValueChanged<CharacterDetailBoardMember>? onMemberTap;

  /// 圣殿数据点击回调
  final ValueChanged<CharacterDetailTempleItem>? onTempleTap;

  /// 未公开持股查询回调
  final CharacterDetailBoardMemberStockResolver? onRevealStock;

  /// 构建角色董事会 sliver 列表
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return SliverFixedExtentList(
      itemExtent: showSerialNumber
          ? _BoardSliverListMetrics.itemExtent
          : _BoardSliverListMetrics.hiddenUserItemExtent(context),
      delegate: SliverChildBuilderDelegate((context, index) {
        final item = items[index];
        final temple = templeFor?.call(item);

        onItemBuilt?.call(index);
        return CharacterAssetListItemShell(
          key: ValueKey((item.id, index)),
          showDivider: index < items.length - 1,
          // 分割线从昵称左侧起始，董事会列表需计入头像前的序号宽度
          dividerLeadingInset: showSerialNumber ? 109 : 70,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: CharacterDetailBoardMemberRow(
              member: item,
              serialNumber: showSerialNumber ? index + 1 : null,
              totalShares: totalShares,
              temple: temple,
              onTap: onMemberTap == null ? null : () => onMemberTap!(item),
              onTempleTap: temple == null || onTempleTap == null
                  ? null
                  : () => onTempleTap!(temple),
              onRevealStock: onRevealStock,
              // 将水平留白放入点击区域，完整列表的波纹与用户角色列表一样铺满整行
              contentPadding: AppSafeAreaInsets.fromLTRB(
                context,
                left: 18,
                top: 0,
                right: 18,
                bottom: 0,
              ),
              tapBorderRadius: BorderRadius.zero,
            ),
          ),
        );
      }, childCount: items.length),
    );
  }
}

/// 角色董事会骨架 sliver 列表
class CharacterDetailBoardSkeletonSliverList extends StatelessWidget {
  /// 创建角色董事会骨架 sliver 列表
  ///
  /// [key] Flutter 组件标识
  /// [itemCount] 骨架条目数量
  /// [showBoardDetails] 是否显示序号、圣殿、排名和最后活跃时间的骨架
  const CharacterDetailBoardSkeletonSliverList({
    super.key,
    this.itemCount = 20,
    this.showBoardDetails = true,
  });

  /// 骨架条目数量
  final int itemCount;

  /// 是否显示完整的董事会行骨架
  final bool showBoardDetails;

  /// 构建角色董事会骨架 sliver 列表
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return SliverFixedExtentList(
      itemExtent: showBoardDetails
          ? _BoardSliverListMetrics.itemExtent
          : _BoardSliverListMetrics.hiddenUserItemExtent(context),
      delegate: SliverChildBuilderDelegate((context, index) {
        return _BoardSliverListItem(
          child: _BoardMemberRowSkeleton(showBoardDetails: showBoardDetails),
        );
      }, childCount: itemCount),
    );
  }
}

/// 董事会成员行骨架
class _BoardMemberRowSkeleton extends StatelessWidget {
  /// 创建董事会成员行骨架
  ///
  /// [showBoardDetails] 是否显示序号、圣殿、排名和最后活跃时间的骨架
  const _BoardMemberRowSkeleton({required this.showBoardDetails});

  /// 是否显示完整的董事会行骨架
  final bool showBoardDetails;

  /// 构建董事会成员行骨架
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return Skeletonizer.zone(
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              if (showBoardDetails) ...[
                Bone(
                  width: 26,
                  height: 18,
                  borderRadius: BorderRadius.circular(6),
                ),
                const SizedBox(width: 13),
              ],
              Bone(
                width: 44,
                height: 44,
                borderRadius: BorderRadius.circular(999),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Bone(
                            width: 92,
                            height: 14,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        if (showBoardDetails) ...[
                          const SizedBox(width: 5),
                          Bone(
                            width: 34,
                            height: 13,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          const Spacer(),
                          Bone(
                            width: 54,
                            height: 10,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Bone(
                      width: showBoardDetails ? 118 : 72,
                      height: 9,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    if (showBoardDetails) ...[
                      const SizedBox(height: 3),
                      Bone(
                        width: 96,
                        height: 9,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ],
                  ],
                ),
              ),
              if (!showBoardDetails) ...[
                const SizedBox(width: 12),
                Bone(
                  width: 54,
                  height: 18,
                  borderRadius: BorderRadius.circular(999),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 董事会列表条目外层
class _BoardSliverListItem extends StatelessWidget {
  /// 创建董事会列表条目外层
  ///
  /// [child] 条目主体
  const _BoardSliverListItem({required this.child});

  /// 条目主体
  final Widget child;

  /// 构建董事会列表条目外层
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AppSafeAreaInsets.fromLTRB(
        context,
        left: 12,
        top: 0,
        right: 12,
        bottom: 4,
      ),
      child: child,
    );
  }
}

/// 董事会 sliver 列表尺寸
final class _BoardSliverListMetrics {
  /// 禁止创建董事会 sliver 列表尺寸实例
  const _BoardSliverListMetrics._();

  /// 列表条目高度
  static const double itemExtent = 68;

  /// 为放大后的昵称和用户名增加行高，加载骨架使用同一尺寸
  ///
  /// [context] 提供系统字号设置的组件树上下文
  static double hiddenUserItemExtent(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final nameHeight = (scaler.scale(14) * 1.05).ceilToDouble();
    final usernameHeight = (scaler.scale(12) * 1.1).ceilToDouble();
    // 为两行之间和条目底部留出间距，并给字形预留少量空间
    return math.max(itemExtent, nameHeight + usernameHeight + 12);
  }
}
