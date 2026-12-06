#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif

uniform vec2 resolution;
uniform float density;
uniform float elapsed;

float hash(vec2 point) {
  vec3 seed = fract(vec3(point.xyx) * vec3(0.1031, 0.1030, 0.0973));
  seed += dot(seed, seed.yzx + 19.19);
  return fract((seed.x + seed.y) * seed.z);
}

float noise(vec2 point) {
  vec2 cell = floor(point);
  vec2 blend = smoothstep(0.0, 1.0, fract(point));
  return mix(
    mix(hash(cell), hash(cell + vec2(1.0, 0.0)), blend.x),
    mix(hash(cell + vec2(0.0, 1.0)), hash(cell + 1.0), blend.x),
    blend.y
  );
}

vec3 stars(vec2 pixel, vec2 axis, float spacing, vec2 drift, float radius, float intensity) {
  vec2 plane = pixel + elapsed * drift;
  vec2 grid = vec2(dot(plane, axis), dot(plane, vec2(-axis.y, axis.x))) / spacing;
  vec2 cell = floor(grid);
  float brightness = hash(cell + 23.0);
  if (hash(cell + 41.0) < 0.36) return vec3(0.0);
  float margin = (radius * 1.25 + 0.65) / spacing;
  vec2 center = mix(vec2(margin), vec2(1.0 - margin), vec2(hash(cell), hash(cell + 71.0)));
  float distanceToStar = length((fract(grid) - center) * spacing);
  float size = radius * mix(0.65, 1.25, brightness);
  float core = 1.0 - smoothstep(size * 0.25, size + 0.65, distanceToStar);
  float twinkle = 0.72 + 0.28 * cos(elapsed * (0.8 + brightness) + brightness * 22.0);
  vec3 tint = mix(vec3(0.53, 0.72, 1.0), vec3(1.0, 0.9, 0.78), step(0.86, brightness));
  return tint * core * mix(0.35, 1.0, brightness) * twinkle * intensity;
}

vec3 galaxy(vec2 uv, vec2 aspect) {
  vec2 offset = (uv - vec2(0.79, 0.66)) * aspect;
  vec2 disc = mat2(0.88, -0.48, 0.48, 0.88) * offset;
  disc /= vec2(0.36, 0.17);
  float radius = length(disc);
  if (radius > 1.13) return vec3(0.0);

  float angle = atan(disc.y, disc.x + 0.00001);
  float clouds = noise(disc * 11.0) * 0.65 + noise(disc * 28.0) * 0.35;
  float spiral = 0.5 + 0.5 * cos(angle * 3.0 - log(radius + 0.12) * 6.5 + clouds * 1.8 + elapsed * 0.09);
  float rim = 1.0 - smoothstep(0.43, 1.13, radius);
  float arms = pow(spiral, 3.5) * rim * (0.32 + clouds * 0.68);
  float halo = exp(-radius * 4.5) * rim;
  float nucleus = exp(-radius * 16.0);
  vec3 armColor = mix(vec3(0.65, 0.30, 0.76), vec3(0.20, 0.49, 0.92), smoothstep(0.16, 0.86, radius));
  return armColor * arms * 0.85 + vec3(0.54, 0.31, 0.66) * halo * 0.7
    + vec3(1.0, 0.82, 0.60) * nucleus;
}

vec3 shootingStar(vec2 uv, vec2 aspect) {
  float cycle = (elapsed + 1.55) / 3.8;
  float progress = fract(cycle);
  if (progress < 0.52 || progress > 0.76) return vec3(0.0);

  float eventIndex = floor(cycle);
  float travel = (progress - 0.52) / 0.24;
  vec2 start = vec2(0.55 + 0.37 * hash(vec2(eventIndex, 7.0)), 0.78 + 0.22 * hash(vec2(eventIndex, 3.0)));
  vec2 direction = normalize(vec2(-0.88, -0.48));
  vec2 head = start * aspect + direction * travel * 0.68;
  vec2 offset = uv * aspect - head;
  float tailDistance = -dot(offset, direction);
  float perpendicular = abs(offset.x * direction.y - offset.y * direction.x);
  float tail = exp(-perpendicular * 340.0) * exp(-max(tailDistance, 0.0) * 17.0)
    * step(0.0, tailDistance) * (1.0 - smoothstep(0.13, 0.28, tailDistance));
  float glow = exp(-length(offset) * 270.0);
  float fade = smoothstep(0.0, 0.16, travel) * (1.0 - smoothstep(0.68, 1.0, travel));
  return (vec3(0.31, 0.67, 1.0) * tail + vec3(0.83, 0.95, 1.0) * glow) * fade;
}

void main() {
  vec2 uv = gl_FragCoord.xy / resolution;
  vec2 aspect = resolution / min(resolution.x, resolution.y);
  vec2 pixel = gl_FragCoord.xy / density;
  vec3 color = galaxy(uv, aspect);
  color += stars(pixel, vec2(0.96, 0.28), 25.0, vec2(4.5, 1.6), 0.55, 0.35);
  color += stars(pixel + 19.0, vec2(0.80, -0.60), 46.0, vec2(10.0, 3.1), 0.78, 0.57);
  color += stars(pixel + 93.0, vec2(0.60, 0.80), 81.0, vec2(19.0, 5.3), 1.15, 0.88);
  color += shootingStar(uv, aspect);
  color = min(color, 1.0);
  gl_FragColor = vec4(color, max(max(color.r, color.g), color.b));
}
