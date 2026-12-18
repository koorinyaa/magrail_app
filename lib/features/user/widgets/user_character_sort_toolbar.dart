import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/features/user/assets/model/user_character_snapshot_query.dart';
import 'package:magrail_app/features/user/controller/user_character_snapshot_page_controller.dart';
import 'package:magrail_app/shared/widgets/horizontal_filter_bar.dart';

/// 用户角色排序工具栏
class UserCharacterSortToolbar extends StatelessWidget
    implements PreferredSizeWidget {
  /// 排序工具栏高度
  static const double toolbarHeight = HorizontalFilterBar.toolbarHeight;

  /// 创建用户角色排序工具栏
  ///
  /// [key] Flutter 组件标识
  /// [controller] 用户角色快照控制器
  /// [isCurrentUser] 是否为当前登录用户
  /// [onSortSelected] 排序选择回调
  const UserCharacterSortToolbar({
    super.key,
    required this.controller,
    required this.isCurrentUser,
    required this.onSortSelected,
  });

  /// 用户角色快照控制器
  final UserCharacterSnapshotPageController controller;

  /// 是否为当前登录用户
  final bool isCurrentUser;

  /// 排序选择回调
  final ValueChanged<UserCharacterSnapshotSort> onSortSelected;

  /// 固定区域尺寸
  @override
  Size get preferredSize => const Size.fromHeight(toolbarHeight);

  /// 构建用户角色排序工具栏
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, child) {
        final sort = controller.sort;
        final directionIcon =
            controller.direction == UserCharacterSnapshotSortDirection.ascending
            ? LucideIcons.chevronUp
            : LucideIcons.chevronDown;

        return HorizontalFilterBar(
          children: [
            for (final option in UserCharacterSnapshotSort.values.where(
              (option) =>
                  isCurrentUser ||
                  option != UserCharacterSnapshotSort.totalDividend,
            ))
              HorizontalFilterChip(
                label: option.label,
                isSelected: sort == option,
                trailingIcon:
                    sort == option &&
                        (isCurrentUser ||
                            option != UserCharacterSnapshotSort.holdings)
                    ? directionIcon
                    : null,
                onPressed:
                    !isCurrentUser &&
                        sort == UserCharacterSnapshotSort.holdings &&
                        option == UserCharacterSnapshotSort.holdings
                    ? null
                    : () => onSortSelected(option),
              ),
          ],
        );
      },
    );
  }
}
