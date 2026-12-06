precision mediump float;

uniform vec2 resolution;
uniform float elapsed;

void main() {
  vec2 point = (gl_FragCoord.xy - resolution * vec2(0.52, 0.53)) / resolution.y;
  float radius = length(point);
  float angle = atan(point.y, point.x);
  float time = min(elapsed / 0.7, 1.0);
  float fade = 1.0 - smoothstep(0.06, 1.0, time);

  float waveRadius = 0.05 + 0.67 * time;
  float ring = 1.0 - smoothstep(0.005, 0.036, abs(radius - waveRadius));
  float core = exp(-radius * (11.0 + 6.0 * time)) * exp(-14.0 * time);

  float sector = (angle + 3.141593) * 4.45634;
  float seed = fract(sin(floor(sector) * 12.73 + 7.91) * 437.58);
  float streak = 1.0 - smoothstep(0.018, 0.085, abs(fract(sector) - 0.5));
  float sparkRadius = 0.035 + time * (0.3 + 0.76 * seed);
  float sparks = streak * (1.0 - smoothstep(0.01, 0.09, abs(radius - sparkRadius)));

  float heat = clamp(core * 2.0 + ring * 0.62 + sparks, 0.0, 1.0);
  vec3 color = mix(vec3(1.0, 0.19, 0.04), vec3(1.0, 0.93, 0.66), heat);
  float alpha = fade * clamp(core * 2.4 + ring * 0.68 + sparks * 0.9, 0.0, 0.92);
  gl_FragColor = vec4(color * alpha, alpha);
}
