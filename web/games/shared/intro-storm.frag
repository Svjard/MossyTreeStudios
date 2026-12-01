// Colors use premultiplied alpha.
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
uniform vec2 resolution;
uniform float elapsed;
uniform float strike_time;
float hash21(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float rain(vec2 p, vec2 scale, float speed, float blur_radius, float seed, float pixel) {
    vec2 grid = vec2(p.x + p.y * 0.24, p.y) * scale;
    float column = floor(grid.x);
    grid.y -= elapsed * speed * mix(0.75, 1.25, hash21(vec2(column, seed)));
    grid.y += hash21(vec2(column, seed + 1.0));
    vec2 cell = floor(grid);
    float random = hash21(cell + seed);
    vec2 local = fract(grid);
    float radius = clamp(pixel * scale.x, blur_radius, 0.45);
    float x = mix(radius, 1.0 - radius, hash21(cell + seed * 2.0));
    float length = mix(0.26, 0.73, random);
    float progress = local.y / length;
    float streak = smoothstep(0.0, 0.62, progress) * (1.0 - smoothstep(0.62, 1.0, progress));
    // A wide, feathered profile keeps the drop soft across its entire width.
    float distance = abs(local.x - x) / radius;
    float line = exp(-4.0 * distance * distance) * (1.0 - smoothstep(0.65, 1.0, distance));
    return line * streak * smoothstep(0.12, 0.84, random);
}

float jagged(float y, float segments, float seed) {
    float row = floor(y * segments);
    return mix(hash21(vec2(row, seed)), hash21(vec2(row + 1.0, seed)), fract(y * segments)) - 0.5;
}

float trunk_x(float y) {
    return mix(0.86, 0.60, y) + jagged(y, 8.0, 5.0) * 0.19
        + jagged(y, 34.0, 23.0) * 0.059 + jagged(y, 96.0, 81.0) * 0.012;
}

float bolt(float distance, float pixel) {
    return 0.76 * exp(-distance / max(0.0013, pixel))
        + 0.26 * exp(-distance * 150.0) + 0.11 * exp(-distance * 35.0);
}

float branch(vec2 uv, float start, float end, float spread, float seed, float aspect, float pixel) {
    float progress = clamp((uv.y - start) / (end - start), 0.0, 1.0);
    float x = trunk_x(start) + progress * spread
        + (jagged(uv.y, 45.0, seed) - jagged(start, 45.0, seed)) * 0.04;
    float taper = step(start, uv.y) * (1.0 - smoothstep(0.55, 1.0, progress));
    return taper * bolt(abs(uv.x - x) * aspect, pixel);
}

void main() {
    vec2 uv = vec2(gl_FragCoord.x, resolution.y - gl_FragCoord.y) / resolution;
    float aspect = resolution.x / resolution.y;
    float pixel = (1.0 / resolution.y);
    vec2 p = vec2(uv.x * aspect, uv.y);
    float fade = smoothstep(0.0, 0.38, elapsed);
    float rain_far = rain(p, vec2(131.0, 21.0), 14.0, 0.21, 13.0, pixel);
    float rain_mid = rain(p, vec2(83.0, 13.0), 17.0, 0.25, 29.0, pixel);
    float rain_near = rain(p, vec2(43.0, 8.0), 14.0, 0.29, 63.0, pixel);
    float drops = fade * (rain_far * 0.31 + rain_mid * 0.39 + rain_near * 0.45);

    float age = elapsed - strike_time;
    float flash = step(0.0, age) * exp(-max(age, 0.0) * 8.0);
    float channel = 0.0;
    if (age >= 0.0 && age < 0.65) {
        channel = bolt(abs(uv.x - trunk_x(uv.y)) * aspect, pixel);
        channel += 0.64 * branch(uv, 0.18, 0.59, -0.23, 11.0, aspect, pixel);
        channel += 0.57 * branch(uv, 0.43, 0.87, 0.27, 31.0, aspect, pixel);
        channel += 0.40 * branch(uv, 0.61, 0.94, -0.26, 71.0, aspect, pixel);
        channel *= exp(-age * 10.0);
    }

    float light = fade * 0.075 + flash * 0.34;
    float rain_alpha = drops * 0.72;
    float alpha = min(1.0, rain_alpha + light + channel);
    vec3 rgb = rain_alpha * vec3(0.50, 0.52, 0.54) * (0.82 + 0.18 * flash)
        + fade * vec3(0.016, 0.026, 0.043)
        + flash * vec3(0.16, 0.23, 0.34)
        + channel * vec3(0.70, 0.84, 1.0);
    gl_FragColor = vec4(min(rgb, vec3(alpha)), alpha);
}

