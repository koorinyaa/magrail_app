part of 'character_detail_board_member_row.dart';

/// 已隐藏用户行，左侧打开用户详情，右侧显示持股查询和结果
class _HiddenUserRow extends StatelessWidget {
  /// 创建已隐藏用户行
  ///
  /// [avatar] 用户头像
  /// [displayName] 用户昵称，缺少昵称时显示用户名
  /// [username] 用于第二行显示的用户名
  /// [stockPill] 持股查询入口或当前结果
  /// [onOpenUser] 打开用户详情的回调
  const _HiddenUserRow({
    required this.avatar,
    required this.displayName,
    required this.username,
    required this.stockPill,
    required this.onOpenUser,
  });

  /// 用户头像
  final Widget avatar;

  /// 用户昵称
  final Widget displayName;

  /// 用户名
  final String username;

  /// 持股查询入口或当前结果
  final Widget stockPill;

  /// 打开用户详情的回调
  final VoidCallback? onOpenUser;

  /// 构建分开响应点击的用户资料与持股区域
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onOpenUser,
                  borderRadius: BorderRadius.circular(16),
                  child: Row(
                    children: [
                      avatar,
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            displayName,
                            const SizedBox(height: 4),
                            Text(
                              '@$username',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colorScheme.onSurfaceVariant,
                                fontSize: 12,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  // 给头像和左侧资料预留空间，避免长持股文案挤占这一列
                  maxWidth: math.max(0.0, constraints.maxWidth - 88),
                ),
                child: FittedBox(
                  alignment: Alignment.centerRight,
                  fit: BoxFit.scaleDown,
                  child: stockPill,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
