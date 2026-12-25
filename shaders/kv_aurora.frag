#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uDark;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  vec2 p = uv - vec2(0.5);
  float t = uTime * 6.2831853;

  float blobA = 0.55 + 0.18 * sin(t + p.x * 4.2);
  float blobB = 0.48 + 0.16 * cos(t * 0.82 + p.y * 3.6);
  float d1 = length(p - vec2(0.12 * sin(t), 0.08 * cos(t * 0.9)));
  float d2 = length(p - vec2(-0.16 * cos(t * 0.7), 0.14 * sin(t * 1.1)));
  float glow = smoothstep(blobA, 0.04, d1) * 0.55 + smoothstep(blobB, 0.06, d2) * 0.42;

  float sweep = 0.5 + 0.5 * sin((uv.x + uv.y) * 7.0 - t * 1.4);
  float sheen = pow(sweep, 8.0) * 0.22;

  vec3 cool = mix(vec3(0.18, 0.22, 0.34), vec3(0.72, 0.78, 0.92), uDark);
  vec3 warm = mix(vec3(0.42, 0.36, 0.28), vec3(0.86, 0.80, 0.70), 1.0 - uDark);
  vec3 color = mix(cool, warm, 0.35 + 0.25 * sin(t + uv.x * 3.0));
  float edge = smoothstep(0.72, 0.18, length(p));
  float alpha = clamp((glow * (uDark > 0.5 ? 0.28 : 0.16) + sheen) * edge, 0.0, 0.32);
  fragColor = vec4(color * alpha, alpha);
}
