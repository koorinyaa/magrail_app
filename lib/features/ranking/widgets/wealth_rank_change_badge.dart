import 'package:flutter/material.dart';
import 'package:magrail_app/features/ranking/model/wealth_ranking_models.dart';

/// 资产榜较昨日排名变化徽标
class WealthRankChangeBadge extends StatelessWidget {
  /// 创建排名变化徽标
  ///
  /// [key] Flutter 组件标识
  /// [change] 资产榜排名变化
  const WealthRankChangeBadge({super.key, required this.change});

  /// 资产榜排名变化
  final WealthRankChange change;

  /// 构建资产榜升降或新上榜标签
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (change.kind) {
      WealthRankChangeKind.newlyListed => ('new', const Color(0xFF45D216)),
      WealthRankChangeKind.up => ('+${change.delta}', const Color(0xFFFF658D)),
      WealthRankChangeKind.down => (
        '-${change.delta}',
        const Color(0xFF65BCFF),
      ),
      WealthRankChangeKind.steady ||
      WealthRankChangeKind.unknown => ('', Colors.transparent),
    };
    if (label.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 14),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            height: 1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
