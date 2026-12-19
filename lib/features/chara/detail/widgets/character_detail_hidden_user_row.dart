part of 'character_detail_board_member_row.dart';

/// 已隐藏用户行，整行响应用户点击，持股胶囊独立响应查询
class _HiddenUserRow extends StatelessWidget {
  /// 创建已隐藏用户行
  ///
  /// [avatar] 用户头像
  /// [displayName] 用户昵称，缺少昵称时显示用户名
  /// [username] 用于第二行显示的用户名
  /// [stockPill] 持股查询入口或当前结果
  /// [onOpenUser] 打开用户详情的回调
  /// [contentPadding] 波纹区域内的内容留白
  /// [tapBorderRadius] 点击反馈圆角
  const _HiddenUserRow({
    required this.avatar,
    required this.displayName,
    required this.username,
    required this.stockPill,
    required this.onOpenUser,
    required this.contentPadding,
    required this.tapBorderRadius,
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

  /// 波纹区域内的内容留白
  final EdgeInsetsGeometry contentPadding;

  /// 点击反馈圆角
  final BorderRadius tapBorderRadius;

  /// 构建整行用户波纹，持股胶囊保留独立的点击反馈
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpenUser,
        borderRadius: tapBorderRadius,
        child: Padding(
          padding: contentPadding,
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                Expanded(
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
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    // 给头像和左侧资料预留空间，避免长持股文案挤占这一列
                    maxWidth: math.max(0.0, constraints.maxWidth - 88),
                  ),
                  child: FittedBox(
                    alignment: Alignment.centerRight,
                    fit: BoxFit.scaleDown,
                    // 已查询或正在查询时仍由持股区域接收点击，避免转而打开用户详情
                    child: GestureDetector(onTap: () {}, child: stockPill),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
