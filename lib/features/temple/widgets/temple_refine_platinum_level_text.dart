import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:magrail_app/core/widgets/temple_cover_border_overlay.dart';

/// 为 +25 及以上的精炼等级数字绘制珠光渐变
/// 启用并成功加载着色器时可播放流光，否则显示静态渐变
class TempleRefinePlatinumLevelText extends StatefulWidget {
  /// 创建用于 +25 或以上精炼等级的珠光文字
  ///
  /// [key] Flutter 组件标识
  /// [text] 待展示的等级文本（如 +25）
  /// [style] 等级文字样式
  /// [isDark] 当前是否为深色主题
  /// [animate] 是否允许播放网格流动动画
  const TempleRefinePlatinumLevelText({
    super.key,
    required this.text,
    required this.style,
    required this.isDark,
    required this.animate,
  });

  /// 待展示的等级文本
  final String text;

  /// 等级文字样式
  final TextStyle style;

  /// 当前是否为深色主题
  final bool isDark;

  /// 是否允许播放网格流动动画
  final bool animate;

  /// 创建珠光文字的绘制状态
  @override
  State<TempleRefinePlatinumLevelText> createState() =>
      _TempleRefinePlatinumLevelTextState();
}

/// 管理珠光着色器的加载和流光动画
class _TempleRefinePlatinumLevelTextState
    extends State<TempleRefinePlatinumLevelText>
    with SingleTickerProviderStateMixin {
  // 留空时使用静态渐变，启用路径前须在安装包中登记着色器
  static const String? _shaderAssetPath = null;
  // static const String? _shaderAssetPath =
  //     'assets/shaders/temple_refine_pearl_ripple.frag';
  static const Duration _meshPeriod = Duration(seconds: 14);

  // 浅色主题使用更小的流动幅度，便于阅读数字
  static const double _darkMeshAmplitude = 0.14;
  static const double _lightMeshAmplitude = 0.055;

  // 两种主题共用珠光渐变中的淡蓝紫、淡紫、粉色与青色
  static final List<Color> _meshPalette = <Color>[
    templePlatinumGradient.colors[7],
    templePlatinumGradient.colors[3],
    templePlatinumGradient.colors[4],
    templePlatinumGradient.colors[6],
  ];

  // 多个等级文字共用片段程序，避免重复加载资源
  static Future<ui.FragmentProgram>? _programFuture;

  late final AnimationController _controller;
  ui.FragmentShader? _shader;
  bool _isRunning = false;

  /// 初始化动画控制器，并在启用资源路径时加载片段着色器
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _meshPeriod);
    final assetPath = _shaderAssetPath;
    if (assetPath != null) {
      unawaited(_loadShaderIfNeeded(assetPath));
    }
  }

  /// 依赖变化时同步系统减少动效与路由可见状态
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationState();
  }

  /// 同步流光周期，并在动效开关变化时更新播放状态
  ///
  /// [oldWidget] 更新前的旧组件配置
  @override
  void didUpdateWidget(covariant TempleRefinePlatinumLevelText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.duration != _meshPeriod) {
      _controller.duration = _meshPeriod;
      if (_isRunning) {
        _controller.repeat();
      }
    }
    if (oldWidget.animate != widget.animate) {
      _syncAnimationState();
    }
  }

  /// 释放动画控制器和着色器
  @override
  void dispose() {
    _controller.dispose();
    _shader?.dispose();
    _shader = null;
    super.dispose();
  }

  /// 加载着色器，失败时继续显示静态渐变
  ///
  /// [assetPath] 已登记的片段着色器资源路径
  Future<void> _loadShaderIfNeeded(String assetPath) async {
    final pending = _programFuture ??= ui.FragmentProgram.fromAsset(assetPath);
    ui.FragmentShader? created;
    try {
      final program = await pending;
      if (!mounted) {
        return;
      }
      created = program.fragmentShader();
      _bindMeshPaletteUniforms(created);
      _shader?.dispose();
      _shader = created;
      created = null;
      _syncAnimationState();
      setState(() {});
    } catch (_) {
      created?.dispose();
      if (identical(_programFuture, pending)) {
        _programFuture = null;
      }
    }
  }

  /// 按着色器中的参数顺序传入珠光色值，颜色通道已乘以透明度
  ///
  /// [shader] 已创建的片段着色器实例
  void _bindMeshPaletteUniforms(ui.FragmentShader shader) {
    var index = 4;
    for (var i = 0; i < 4; i++) {
      final color = _meshPalette[i];
      final alpha = color.a;
      shader.setFloat(index++, color.r * alpha);
      shader.setFloat(index++, color.g * alpha);
      shader.setFloat(index++, color.b * alpha);
      shader.setFloat(index++, alpha);
    }
  }

  /// 着色器就绪且页面与系统允许播放时启动流光，暂停时复位到第一帧
  void _syncAnimationState() {
    final shouldRun =
        _shader != null &&
        widget.animate &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (shouldRun == _isRunning) {
      return;
    }
    _isRunning = shouldRun;
    if (shouldRun) {
      _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = 0.0;
    }
  }

  /// 设置当前帧的文字颜色，着色器不可用时使用静态珠光渐变
  ///
  /// [bounds] 文字遮罩的绘制范围
  /// [phase] 当前网格相位（0 至 1），静止帧固定为 0
  Shader _buildShader(Rect bounds, double phase) {
    final shader = _shader;
    if (shader == null) {
      return templePlatinumGradient.createShader(bounds);
    }
    final amplitude = widget.isDark ? _darkMeshAmplitude : _lightMeshAmplitude;

    // 按着色器的参数顺序更新尺寸、相位和流动幅度
    shader.setFloat(0, bounds.width);
    shader.setFloat(1, bounds.height);
    shader.setFloat(2, phase);
    shader.setFloat(3, amplitude);
    return shader;
  }

  /// 将珠光渐变限制在文字轮廓内
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final label = Text(widget.text, maxLines: 1, style: widget.style);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: label,
        builder: (context, child) {
          final phase = _isRunning ? _controller.value : 0.0;
          // 每帧传入新的着色回调，触发文字遮罩重绘
          return ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => _buildShader(bounds, phase),
            child: child,
          );
        },
      ),
    );
  }
}
