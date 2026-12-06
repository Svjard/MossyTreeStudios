precision mediump float;
uniform vec2 resolution;
uniform float age;
uniform float seed;

float random(float i) {
  return fract(sin(i * 18.73 + seed) * 437.51);
}

void main() {
  // Work in screen pixels, with y increasing downward from the button edge.
  vec2 p = vec2(gl_FragCoord.x, resolution.y - gl_FragCoord.y - 16.0);
  float edge = clamp(p.x, 224.0, resolution.x - 224.0);
  float glow = exp(-length(p - vec2(edge, 0.0)) * .19 - age * 17.0);
  for (int i = 0; i < 44; i++) {
    float id = float(i);
    float lane = (id + random(id)) / 44.0;
    vec2 source = vec2(mix(224.0, resolution.x - 224.0, lane), 0.0);
    vec2 speed = vec2((mod(id, 2.0) * 2.0 - 1.0) * mix(110.0, 250.0, random(id + 51.0)),
                      mix(12.0, 42.0, random(id + 97.0)));
    float t = max(0.0, age - .09 * random(id + 145.0));
    vec2 tip = source + speed * t + vec2(0.0, 22.0 * t * t);
    vec2 trail = (speed + vec2(0.0, 44.0 * t)) * min(t, .055);
    vec2 delta = tip - p;
    float along = clamp(dot(delta, trail) / max(dot(trail, trail), .01), 0.0, 1.0);
    float d = length(delta - along * trail);
    float fade = 1.0 - smoothstep(.22, .47 + .38 * random(id + 193.0), t);
    glow += (1.45 * exp(-d * .78) + .30 * exp(-d * .16)) * fade * (1.0 - .55 * along);
  }
  float alpha = min(glow, 1.0);
  vec3 color = mix(vec3(1.0, .22, .015), vec3(1.0, .95, .68), smoothstep(.15, 1.25, glow));
  gl_FragColor = vec4(color * alpha, alpha);
}
