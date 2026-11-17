shader_type canvas_item;

void fragment() {
    vec2 p = (UV - vec2(0.5)) * vec2(1.0, 1.5);
    float radiance = exp(-dot(p, p) * 13.0);
    float ring = exp(-abs(length(p) - 0.39) * 16.0) * 0.18;
    COLOR = vec4(0.015, 0.43, 0.72, (radiance * 0.14 + ring * 0.07));
}
