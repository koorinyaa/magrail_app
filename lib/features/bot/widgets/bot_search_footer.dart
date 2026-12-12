import 'package:flutter/material.dart';
import 'package:magrail_app/features/chara/search/widgets/character_search_input_bar.dart';

/// 将 Bot 搜索栏悬浮在抽屉内容底部，并避开两侧系统安全区
class BotSearchFooterLayout extends StatelessWidget {
  /// 创建带悬浮搜索栏的抽屉布局
  ///
  /// [content] 搜索结果、列表或状态内容
  /// [searchControls] 搜索栏及上方可选的页签控件
  /// [key] 用于标识组件
  const BotSearchFooterLayout({
    required this.content,
    required this.searchControls,
    super.key,
  });

  static const _bottomInset = 14.0;
  static const _horizontalInset = 20.0;

  /// 单行搜索栏所需的底部留白，含结果末行的 16 dp 点击间距
  static const searchClearance =
      CharacterSearchInputBar.height + _bottomInset + 16;

  /// 位于悬浮搜索栏下方的内容
  final Widget content;

  /// 与输入框处于同一点击区域的搜索控件
  final Widget searchControls;

  /// 构建搜索内容和悬浮控件
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        content,
        Positioned(
          left: padding.left + _horizontalInset,
          right: padding.right + _horizontalInset,
          bottom: _bottomInset,
          child: TextFieldTapRegion(child: searchControls),
        ),
      ],
    );
  }
}
