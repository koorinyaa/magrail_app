import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';

/// 圣殿排序字段补充展示值
class TempleSortValue {
  /// 创建圣殿排序字段补充展示值
  ///
  /// [label] 排序字段文案，可为空字符串
  /// [icon] 排序字段图标，可为空
  /// [value] 排序字段格式化数值
  const TempleSortValue({this.label = '', this.icon, required this.value});

  /// 格式化星之力，以图标标识字段
  ///
  /// [value] 圣殿星之力
  TempleSortValue.starForces(int value)
    : this(
        icon: Icons.auto_awesome_rounded,
        value: Formatters.groupedNumber(value),
      );

  /// 格式化建塔日期，日期缺失或无效时显示占位
  ///
  /// [value] 接口返回的建塔时间
  TempleSortValue.createDate(String value)
    : this(value: _formatCreateDate(value));

  /// 将建塔时间转换为设备本地日期
  ///
  /// [value] 接口返回的建塔时间
  static String _formatCreateDate(String value) {
    final parsed = TinygrailFormatters.parseServerTime(value);
    return parsed == null
        ? '--'
        : DateFormat('yyyy-MM-dd').format(parsed.toLocal());
  }

  /// 排序字段文案
  final String label;

  /// 排序字段图标
  final IconData? icon;

  /// 排序字段格式化数值
  final String value;
}

/// 圣殿排序字段补充行
class TempleSortValueLine extends StatelessWidget {
  /// 创建圣殿排序字段补充行
  ///
  /// [key] Flutter 组件标识
  /// [value] 当前排序字段展示值
  /// [height] 补充行高度
  const TempleSortValueLine({
    super.key,
    required this.value,
    this.height = defaultHeight,
  });

  /// 常规字号的补充行高度
  static const double defaultHeight = 16;

  /// 补充行高度
  final double height;

  /// 按系统字号计算单行显示需要的高度
  ///
  /// [textScaler] 系统文字缩放规则
  static double heightForTextScaler(TextScaler textScaler) =>
      math.max(defaultHeight, textScaler.scale(11).ceilToDouble() + 1);

  /// 当前排序字段展示值
  final TempleSortValue value;

  /// 构建圣殿排序字段补充行
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = TextStyle(
      color: colorScheme.onSurfaceVariant,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      height: 1,
    );
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (value.icon case final icon?) ...[
              Icon(icon, size: 12, color: colorScheme.onSurfaceVariant),
              const SizedBox(width: 3),
            ],
            Expanded(
              child: Text(
                value.label.isEmpty
                    ? value.value
                    : '${value.label} ${value.value}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
