#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uDark;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  vec2 p = uv - vec2(0.5);
  float t = uTime * 3.1415926;
  float flow = sin(uv.y * 4.2 + t * 0.65) * 0.045 + cos(uv.x * 3.4 - t * 0.5) * 0.03;
  p += vec2(flow, flow * 0.6);

  float blobA = 0.58 + 0.14 * sin(t * 0.7 + p.x * 3.2);
  float blobB = 0.50 + 0.12 * cos(t * 0.55 + p.y * 2.8);
  float d1 = length(p - vec2(0.10 * sin(t * 0.6), 0.07 * cos(t * 0.5)));
  float d2 = length(p - vec2(-0.14 * cos(t * 0.45), 0.12 * sin(t * 0.7)));
  float glow = smoothstep(blobA, 0.05, d1) * 0.52 + smoothstep(blobB, 0.07, d2) * 0.40;

  float sweep = 0.5 + 0.5 * sin((uv.x + uv.y) * 4.4 - t * 0.8);
  float sheen = pow(sweep, 7.0) * 0.16;

  vec3 cool = mix(vec3(0.18, 0.22, 0.34), vec3(0.72, 0.78, 0.92), uDark);
  vec3 warm = mix(vec3(0.42, 0.36, 0.28), vec3(0.86, 0.80, 0.70), 1.0 - uDark);
  vec3 color = mix(cool, warm, 0.35 + 0.25 * sin(t + uv.x * 3.0));
  float edge = smoothstep(0.72, 0.18, length(p));
  float alpha = clamp((glow * (uDark > 0.5 ? 0.28 : 0.16) + sheen) * edge, 0.0, 0.32);
  fragColor = vec4(color * alpha, alpha);
}
