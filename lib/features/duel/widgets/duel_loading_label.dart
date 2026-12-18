part of 'duel_sheet.dart';

/// 在确认按钮内单行显示对战阶段或局数和回合
class _DuelLoadingLabel extends StatelessWidget {
  /// 创建当前阶段的按钮文案
  ///
  /// [stage] 读取、开局或领奖时的文案
  /// [turn] 正在处理的局数和回合，其他阶段为空
  const _DuelLoadingLabel({required this.stage, required this.turn});

  final String stage;
  final ({int game, int round})? turn;

  /// 为阶段、回合和减少动效状态使用相同的单行排版
  ///
  /// [context] 确认按钮内的组件树上下文
  @override
  Widget build(BuildContext context) {
    final currentTurn = turn;
    final colors = Theme.of(context).colorScheme;
    final style = TextStyle(color: colors.onSurfaceVariant, height: 1.25);
    if (MediaQuery.disableAnimationsOf(context)) {
      final text = currentTurn == null
          ? stage
          : '第 ${currentTurn.game} 局 · 第 ${currentTurn.round} 回合';
      return Text(
        text,
        style: style,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
    }

    return DefaultTextStyle.merge(
      style: style,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DuelLoadingWave(color: colors.onSurfaceVariant),
            const SizedBox(width: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 190),
              transitionBuilder: (child, animation) =>
                  _slideLabel(child, animation, distance: .24),
              child: currentTurn == null
                  ? Text(stage, key: ValueKey(stage), maxLines: 1)
                  : Row(
                      key: const ValueKey('turn'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('第 '),
                        _rollingNumber(currentTurn.game),
                        const Text(' 局 · 第 '),
                        _rollingNumber(currentTurn.round),
                        const Text(' 回合'),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// 只滚动发生变化的数字
  ///
  /// [value] 当前局数或回合
  Widget _rollingNumber(int value) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 220),
    transitionBuilder: (child, animation) =>
        _slideLabel(child, animation, distance: 1),
    child: Text(
      '$value',
      key: ValueKey(value),
      style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
    ),
  );

  /// 从下方进入并从上方退出，裁剪超出单行的内容
  ///
  /// [child] 正在切换的文案或数字
  /// [animation] 该内容进入或退出的进度
  /// [distance] 位移与文字行高之比
  Widget _slideLabel(
    Widget child,
    Animation<double> animation, {
    required double distance,
  }) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      if (animation.value == 1) return child!;
      final progress = Curves.easeOutCubic.transform(animation.value);
      final direction = animation.status == AnimationStatus.reverse ? -1 : 1;
      return ClipRect(
        child: Opacity(
          opacity: animation.value,
          child: FractionalTranslation(
            translation: Offset(0, direction * (1 - progress) * distance),
            child: child,
          ),
        ),
      );
    },
  );
}

/// 用三根错开伸缩的短柱表示对战正在处理
class _DuelLoadingWave extends StatefulWidget {
  /// 创建固定大小的等待指示
  ///
  /// [color] 短柱颜色
  const _DuelLoadingWave({required this.color});

  final Color color;

  /// 创建短柱的动画状态
  @override
  State<_DuelLoadingWave> createState() => _DuelLoadingWaveState();
}

/// 在对战等待期间驱动短柱伸缩
class _DuelLoadingWaveState extends State<_DuelLoadingWave>
    with SingleTickerProviderStateMixin {
  late final _cycle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  )..repeat();

  /// 等待结束后释放动画控制器
  @override
  void dispose() {
    _cycle.dispose();
    super.dispose();
  }

  /// 固定短柱区域的宽高，保持相邻文字位置稳定
  ///
  /// [context] 确认按钮内的组件树上下文
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 14,
    child: AnimatedBuilder(
      animation: _cycle,
      builder: (context, _) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var index = 0; index < 3; index++)
            Container(
              width: 2.5,
              height:
                  9 + 4 * math.sin(2 * math.pi * (_cycle.value - index / 3)),
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: const BorderRadius.all(Radius.circular(2)),
              ),
            ),
        ],
      ),
    ),
  );
}
