#version 460 core

#include <flutter/runtime_effect.glsl>

// 为 +25 及以上的精炼等级文字绘制流动珠光
uniform vec2 uSize;
uniform float uPhase;
uniform float uAmplitude;
uniform vec4 uColor0;
uniform vec4 uColor1;
uniform vec4 uColor2;
uniform vec4 uColor3;

out vec4 fragColor;

vec4 evalMesh1D(float t, float splitPos, vec4 c0, vec4 c1, vec4 c2) {
  if (t <= splitPos) {
    float u = clamp(t / max(splitPos, 0.0001), 0.0, 1.0);
    return mix(c0, c1, smoothstep(0.0, 1.0, u));
  }
  float u = clamp((t - splitPos) / max(1.0 - splitPos, 0.0001), 0.0, 1.0);
  return mix(c1, c2, smoothstep(0.0, 1.0, u));
}

void main() {
  vec2 pos = FlutterFragCoord().xy;
  vec2 safeSize = max(uSize, vec2(1.0));
  vec2 uv = clamp(pos / safeSize, vec2(0.0), vec2(1.0));

  // 使用整数倍频率，使动画循环的首尾衔接
  float theta = uPhase * 6.28318530718;

  // 让横向和纵向的渐变分界随像素位置与动画相位变化，使颜色在字形内流动
  float splitX = 0.5 + uAmplitude * (
    0.78 * sin(theta + uv.y * 2.6) + 0.32 * cos(2.0 * theta - uv.y * 1.9)
  );
  float splitY = 0.5 + uAmplitude * (
    0.78 * cos(theta - uv.x * 2.4) + 0.32 * sin(2.0 * theta + uv.x * 2.1)
  );

  // 轻微偏移采样坐标，使颜色过渡呈波纹状
  vec2 warp = vec2(
    sin(uv.y * 3.8 + theta) * 0.62 + cos(uv.x * 3.1 - 2.0 * theta) * 0.38,
    cos(uv.x * 3.6 - theta) * 0.62 + sin(uv.y * 3.3 + 2.0 * theta) * 0.38
  ) * (uAmplitude * 0.52);
  vec2 sampleUv = clamp(uv + warp, vec2(0.0), vec2(1.0));

  // 先在每行的三个颜色控制点之间插值，再沿纵向混合三行颜色
  vec4 row0 = evalMesh1D(sampleUv.x, splitX, uColor0, uColor3, uColor2);
  vec4 row1 = evalMesh1D(sampleUv.x, splitX, uColor3, uColor2, uColor1);
  vec4 row2 = evalMesh1D(sampleUv.x, splitX, uColor1, uColor0, uColor3);
  fragColor = evalMesh1D(sampleUv.y, splitY, row0, row1, row2);
}
