part of 'temple_refine_digit_shatter_painter.dart';

/// 计算破裂数字的裂纹路径和碎片轮廓
extension _TempleRefineShatterGeometry on TempleRefineDigitShatterPainter {
  /// 生成从数字上沿延伸到下沿的斜向裂纹
  ///
  /// [b] 完整数字的绘制边界
  List<Offset> _buildDamageSeam(Rect b) {
    final j1 = (_hash(seed * 17 + 1) - 0.5) * b.width * 0.10;
    final j2 = (_hash(seed * 17 + 2) - 0.5) * b.width * 0.10;
    return <Offset>[
      Offset(b.left + b.width * 0.64, b.top),
      Offset(b.left + b.width * 0.56 + j1, b.top + b.height * 0.34),
      Offset(b.left + b.width * 0.44 + j2, b.top + b.height * 0.67),
      Offset(b.left + b.width * 0.34, b.bottom),
    ];
  }

  /// 扰动内侧网格顶点，外侧顶点沿数字区域边缘排布
  ///
  /// [b] 完整数字的绘制边界
  List<List<Offset>> _buildCollapseGrid(Rect b) {
    const cols = 3;
    const rows = 3;
    final cellW = b.width / cols;
    final cellH = b.height / rows;
    return List<List<Offset>>.generate(rows + 1, (r) {
      return List<Offset>.generate(cols + 1, (c) {
        var x = b.left + c * cellW;
        var y = b.top + r * cellH;
        if (c > 0 && c < cols) {
          x += (_hash(seed * 37 + r * 11 + c * 5 + 1) - 0.5) * 0.44 * cellW;
        }
        if (r > 0 && r < rows) {
          y += (_hash(seed * 41 + r * 13 + c * 7 + 2) - 0.5) * 0.44 * cellH;
        }
        return Offset(x, y);
      });
    });
  }

  /// 按网格切分碎片，将上排和中排的中间格沿对角线分成三角形
  ///
  /// [g] 共享边界顶点的碎片网格
  List<({Path path, Offset centroid})> _buildCollapseShards(
    List<List<Offset>> g,
  ) {
    final shards = <({Path path, Offset centroid})>[];
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        final tl = g[r][c];
        final tr = g[r][c + 1];
        final br = g[r + 1][c + 1];
        final bl = g[r + 1][c];
        if ((r == 1 && c == 1) || (r == 0 && c == 1)) {
          shards.add(_polygonShard(<Offset>[tl, tr, br]));
          shards.add(_polygonShard(<Offset>[tl, br, bl]));
        } else {
          shards.add(_polygonShard(<Offset>[tl, tr, br, bl]));
        }
      }
    }
    return shards;
  }

  /// 沿网格的公共边生成碎片分离前的裂纹
  ///
  /// [g] 共享边界顶点的碎片网格
  List<List<Offset>> _buildCollapseCrackEdges(List<List<Offset>> g) {
    return <List<Offset>>[
      <Offset>[g[1][1], g[0][1]],
      <Offset>[g[1][1], g[1][0]],
      <Offset>[g[1][1], g[2][1], g[3][1]],
      <Offset>[g[1][1], g[1][2], g[1][3]],
      <Offset>[g[1][2], g[0][2]],
      <Offset>[g[1][2], g[2][2], g[3][2]],
      <Offset>[g[2][1], g[2][0]],
      <Offset>[g[2][1], g[2][2], g[2][3]],
      <Offset>[g[1][1], g[2][2]],
      <Offset>[g[0][1], g[1][2]],
    ];
  }

  /// 闭合碎片轮廓并计算其顶点平均位置，供动画旋转使用
  ///
  /// [pts] 按轮廓顺序排列的非空顶点集合
  ({Path path, Offset centroid}) _polygonShard(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    var sumX = pts.first.dx;
    var sumY = pts.first.dy;
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
      sumX += pts[i].dx;
      sumY += pts[i].dy;
    }
    path.close();
    return (path: path, centroid: Offset(sumX / pts.length, sumY / pts.length));
  }

  /// 沿折线截取指定比例长度的路径
  ///
  /// [pts] 折线依次经过的非空顶点集合
  /// [progress] 需要保留的路径长度占比，范围为 0 至 1
  Path _partialPolylinePath(List<Offset> pts, double progress) {
    var totalLen = 0.0;
    final segLens = <double>[];
    for (var i = 0; i < pts.length - 1; i++) {
      final d = (pts[i + 1] - pts[i]).distance;
      segLens.add(d);
      totalLen += d;
    }
    final target = totalLen * progress.clamp(0.0, 1.0);
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    var cursor = 0.0;
    for (var i = 0; i < segLens.length; i++) {
      final seg = segLens[i];
      if (seg <= 0) continue;
      if (cursor + seg <= target) {
        path.lineTo(pts[i + 1].dx, pts[i + 1].dy);
        cursor += seg;
      } else {
        final end = Offset.lerp(
          pts[i],
          pts[i + 1],
          ((target - cursor) / seg).clamp(0.0, 1.0),
        )!;
        path.lineTo(end.dx, end.dy);
        break;
      }
    }
    return path;
  }
}
