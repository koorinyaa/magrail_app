import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

/// 显示卡片的圆形选中标记
class BotSelectionMark extends StatelessWidget {
  /// 创建卡片的圆形选中标记
  ///
  /// [key] Flutter 组件标识
  /// [selected] 卡片是否已选中
  const BotSelectionMark({super.key, required this.selected});

  /// 卡片是否已选中
  final bool selected;

  /// 构建圆形选中标记
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? colors.primary : Colors.transparent,
        border: Border.all(
          color: selected ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: selected
          ? Icon(LucideIcons.check, size: 14, color: colors.onPrimary)
          : null,
    );
  }
}
