import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 最低特效档位的共用玻璃开关
class AppSwitch extends StatelessWidget {
  /// 创建功能开关
  ///
  /// [key] Flutter 组件标识
  /// [value] 当前是否启用
  /// [onChanged] 状态变化回调，可为空，空值时禁用
  const AppSwitch({super.key, required this.value, required this.onChanged});

  /// 当前是否启用
  final bool value;

  /// 状态变化回调，可为空，空值时禁用
  final ValueChanged<bool>? onChanged;

  /// 构建跟随应用主题的开关及禁用状态
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;

    // 玻璃开关不接受空回调，禁用时同时阻止触摸与键盘操作
    return ExcludeFocus(
      excluding: !enabled,
      child: AbsorbPointer(
        absorbing: !enabled,
        child: Opacity(
          opacity: enabled ? 1 : 0.38,
          child: SizedBox(
            width: 58,
            height: 40,
            child: Center(
              child: GlassSwitch(
                value: value,
                onChanged: (nextValue) => onChanged?.call(nextValue),
                activeColor: Theme.of(context).colorScheme.primary,
                quality: GlassQuality.minimal,
                enableHaptics: false,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
