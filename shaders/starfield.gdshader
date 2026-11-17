shader_type canvas_item;
// One shader for Main Menu + Settings. Works with the GL Compatibility renderer.
// Layered stars, two procedural galaxies and occasional meteors.
uniform float star_brightness : hint_range(0.1, 2.0) = 1.0;
uniform float drift_speed : hint_range(0.0, 1.0) = 0.22;
uniform float motion_factor : hint_range(0.0, 1.0) = 1.0;
uniform float meteor_brightness : hint_range(0.0, 3.0) = 1.0;

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

vec3 star_layer(vec2 coords, float density, float seed, float cutoff, float time_value) {
    vec2 grid = coords * density + vec2(time_value * 0.07, time_value * 0.028);
    vec2 cell = floor(grid);
    vec2 local = fract(grid) - 0.5;
    float chance = hash21(cell + vec2(seed, seed * 1.63));
    float exists = step(cutoff, chance);
    vec2 shift = vec2(hash21(cell + seed * 2.31), hash21(cell + seed * 4.87)) * 0.54 - 0.27;
    vec2 d = local - shift;
    float r = length(d);
    float category = hash21(cell + seed * 8.92);
    // Most stars are very faint pinpoints. A few are large and bright.
    float strength = mix(0.12, 0.56, category * category);
    float brilliant = step(0.94, category);
    strength += brilliant * 0.78;
    float radius = mix(0.014, 0.038, category);
    float pixel = 0.65 * max(fwidth(grid.x), fwidth(grid.y));
    float core = 1.0 - smoothstep(0.0, max(pixel, radius), r);
    float halo = 1.0 - smoothstep(0.01, mix(0.12, 0.21, category), r);
    float cross = (exp(-abs(d.x) * 50.0) * exp(-abs(d.y) * 9.0) +
                   exp(-abs(d.x) * 9.0) * exp(-abs(d.y) * 50.0));
    float twinkle = 0.79 + 0.21 * sin(time_value * (1.1 + chance * 2.1) + category * 25.0);
    float glow = exists * (core * strength + halo * (0.025 + 0.18 * brilliant) + cross * brilliant * 0.09) * twinkle;
    vec3 tint = mix(vec3(0.40, 0.68, 1.0), vec3(1.0, 0.93, 0.81), hash21(cell + seed * 10.6));
    return tint * glow;
}

float dust_noise(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
               mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + 1.0), f.x), f.y);
}

vec3 spiral_galaxy(vec2 p) {
    p = mat2(vec2(0.85, 0.53), vec2(-0.53, 0.85)) * p;
    p.y *= 1.22;
    float r = length(p);
    if (r >= 1.20) {
        return vec3(0.0);
    }
    float cloud = dust_noise(p * 13.0) * 0.65 + dust_noise(p * 48.0) * 0.35;
    float angle = atan(p.y, p.x + 0.0001);
    float winding = 2.0 * angle - 3.9 * log(0.15 + r) + 0.9 * cloud;
    float arm = 0.5 + 0.5 * cos(winding);
    float lane = 0.5 + 0.5 * cos(winding - 0.72);
    float envelope = exp(-2.6 * r) * (1.0 - smoothstep(0.63, 1.20, r));
    float dust = envelope * (0.17 + 2.65 * pow(arm, 4.0)) * (0.48 + cloud);
    dust *= 1.0 - 0.62 * pow(lane, 18.0) * smoothstep(0.08, 0.34, r);
    float knots = pow(dust_noise(p * 83.0), 7.0) * dust * 2.5;
    float core = 0.74 * exp(-13.0 * r) + 0.22 * exp(-5.9 * r);
    return vec3(0.26, 0.43, 0.87) * dust
        + vec3(1.0, 0.24, 0.53) * knots
        + vec3(1.0, 0.73, 0.53) * core;
}

vec3 edge_on_galaxy(vec2 p) {
    p = mat2(vec2(0.97, -0.24), vec2(0.24, 0.97)) * p;
    if (abs(p.x) >= 1.12 || abs(p.y) >= 0.54) {
        return vec3(0.0);
    }
    float grain = dust_noise(p * vec2(58.0, 90.0));
    float disk_length = 1.0 - smoothstep(0.06, 1.12, abs(p.x));
    float edge = 1.0 - smoothstep(0.30, 0.54, abs(p.y));
    float disk = exp(-abs(p.y) * 19.0) * disk_length * (0.45 + grain);
    float bulge = exp(-length(p * vec2(4.5, 11.0))) * disk_length;
    float lane = exp(-abs(p.y - 0.012 * sin(p.x * 6.0)) * 90.0) * (0.46 + grain * 0.32);
    return edge * (vec3(0.41, 0.30, 0.83) * disk * 0.45
        + vec3(1.0, 0.76, 0.47) * bulge * 0.8) * (1.0 - lane);
}

float meteor(vec2 p, float t, float period, float seed, float aspect) {
    // A deterministic event per period. No particles, texture or CPU spawning.
    float cycle = floor(t / period);
    float phase = fract(t / period);
    float spawn = step(0.27, hash21(vec2(cycle, seed * 3.0)));
    // Each meteor only occupies a ~0.6 s window of its 8-15 s cycle.
    float active = smoothstep(0.0, 0.008, phase) * (1.0 - smoothstep(0.052, 0.077, phase));
    float travel = clamp(phase * period * aspect * 1.7, 0.0, aspect * 1.8);
    vec2 origin = vec2(mix(-0.49 * aspect, 0.03 * aspect, hash21(vec2(cycle + 7.0, seed))),
                       mix(-0.47, 0.09, hash21(vec2(seed + 11.0, cycle))));
    vec2 dir = normalize(vec2(0.9, 0.46));
    vec2 head = origin + dir * travel;
    float backward = clamp(dot(head - p, dir), 0.0, min(0.42, aspect * 0.52));
    float perpendicular = length(p - (head - dir * backward));
    float taper = exp(-backward * 8.0);
    float core = exp(-perpendicular * 295.0) * taper;
    float halo = exp(-perpendicular * 49.0) * taper;
    return (core + halo * 0.24) * active * spawn;
}

void fragment() {
    vec2 uv = SCREEN_UV;
    float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
    vec2 p = vec2((uv.x - 0.5) * aspect, uv.y - 0.5);
    float t = TIME * motion_factor;
    vec3 col = mix(vec3(0.003, 0.009, 0.020), vec3(0.006, 0.019, 0.044), uv.y);

    // Soft blue haze varies by location but remains understated.
    vec2 haze_coord = (p - vec2(0.12, -0.02)) * vec2(1.0, 1.9);
    float haze = exp(-dot(haze_coord, haze_coord) * 4.3);
    col += vec3(0.009, 0.034, 0.079) * haze;

    float short_side = min(1.0, aspect);
    float spiral_y = mix(-0.26, -0.18, smoothstep(0.6, 1.15, aspect));
    col += spiral_galaxy((p - vec2(-0.28 * aspect, spiral_y)) / (short_side * 0.32)) * 0.82;
    col += edge_on_galaxy((p - vec2(0.29 * aspect, 0.26)) / (short_side * 0.20)) * 0.79;

    float drift = t * drift_speed;
    col += star_layer(p + vec2(0.13, 0.11), 78.0, 15.0, 0.77, drift * 0.29) * 0.57 * star_brightness;
    col += star_layer(p + vec2(0.32, 0.69), 137.0, 51.0, 0.78, drift * 0.51) * 0.63 * star_brightness;
    col += star_layer(p + vec2(0.51, 0.32), 212.0, 96.0, 0.81, drift) * 0.55 * star_brightness;

    // Interleaved rare streaks, brighter at the head and fading along the tail.
    float streak = meteor(p, t, 9.1, 13.0, aspect) + meteor(p, t + 3.4, 14.7, 43.0, aspect);
    col += streak * vec3(0.45, 0.80, 1.0) * meteor_brightness;
    COLOR = vec4(col, 1.0);
}
