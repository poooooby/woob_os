-- The title menu's backdrops (src/apps/titlemenu_view.lua): each game's own weather behind its legend, painted into a
-- canvas a third of the window's size and drawn up. One quad; what moves is `t`.
--
--   S.src(name) -> the source ; name in S.SCENES
--
-- A scene: vec3 scene(vec2 q, vec2 s, float t) -- q from the foot's middle, y up, the window's shorter side 1 ; s the
-- window's size the same way ; `sun` where the legend stands. c1 the deep colour, c2 the bright one, c3 the light.
-- `steps` > 0: Retro, that many shades, dithered on the canvas's own dots.
--
-- OpenGL ES (Android): WHP for what needs more than mediump, never a `precision` statement, no uniform in both stages.
local HEAD = [[
#ifdef GL_ES
#if defined(VERTEX) || defined(GL_FRAGMENT_PRECISION_HIGH)
#define WHP highp
#else
#define WHP mediump
#endif
#else
#define WHP
#endif
varying WHP vec2 vPos;
#ifdef VERTEX
vec4 position(mat4 transform_projection, vec4 vertex_position) {
  vPos = vertex_position.xy;
  return transform_projection * vertex_position;
}
#endif
#ifdef PIXEL
uniform WHP vec2 size; uniform WHP vec2 sun; uniform WHP float t; uniform float steps;
uniform vec3 c1; uniform vec3 c2; uniform vec3 c3;
WHP float hash(WHP vec2 p) {
  WHP vec3 a = fract(vec3(p.xyx) * 0.1031);
  a += dot(a, a.yzx + 33.33);
  return fract((a.x + a.y) * a.z);
}
WHP float noise(WHP vec2 p) {
  WHP vec2 i = floor(p); WHP vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
WHP float fbm(WHP vec2 p) {
  return noise(p) * 0.52 + noise(p * 2.03 + 7.1) * 0.27 + noise(p * 4.1 + 3.7) * 0.14 + noise(p * 8.3 + 1.9) * 0.07;
}
// sparks adrift: one to a cell of `n` a unit, going `v`
float motes(WHP vec2 q, WHP float n, WHP vec2 v, WHP float r) {
  WHP vec2 p = q * n - v * t * n;
  WHP vec2 i = floor(p);
  WHP float h = hash(i);
  WHP vec2 c = vec2(0.5) + 0.34 * vec2(sin(t * (0.6 + h) + h * 40.0), cos(t * (0.5 + h) + h * 70.0));
  float on = step(0.52, h) * (0.55 + 0.45 * sin(t * (1.5 + h * 3.0) + h * 90.0));
  return on * smoothstep(r, 0.0, length(fract(p) - c));
}
]]

local FOOT = [[
float bayer2(vec2 a) { return mod(a.x * 2.0 + a.y * 3.0 - 2.0 * a.x * a.y, 4.0); }
vec4 effect(vec4 c, Image tx, vec2 tc, vec2 sc) {
  WHP vec2 p = floor(vPos) + 0.5;
  WHP float m = min(size.x, size.y);
  vec3 f = scene(vec2(p.x - size.x * 0.5, size.y - p.y) / m, size / m, t);
  f = clamp(f, 0.0, 1.0);
  if (steps > 0.0) {
    vec2 a = mod(floor(p), 4.0);
    float b = (bayer2(mod(a, 2.0)) * 4.0 + bayer2(floor(a * 0.5)) + 0.5) / 16.0;
    f = floor(f * steps + b) / steps;
  } else f += (hash(p + fract(t) * 61.0) - 0.5) / 128.0;
  return vec4(f, 1.0);
}
#endif
]]

local SCENES = {}

-- a wall of fire from the foot, embers off it, its glow behind the legend
SCENES.fire = [[
vec3 scene(WHP vec2 q, WHP vec2 s, WHP float t) {
  vec3 f = mix(c1 * 0.75, c1 * 0.22, clamp(q.y / s.y, 0.0, 1.0));
  WHP float d = length(q - sun);
  f += c2 * 0.55 * smoothstep(0.85, 0.0, d) * (0.88 + 0.12 * sin(t * 3.1));
  for (int k = 0; k < 2; k++) {
    WHP float i = float(k);
    WHP vec2 p = vec2(q.x * (2.6 + i * 1.3) + i * 9.0 + sin(q.y * 4.0 - t * 1.3 + i) * 0.16, q.y * (1.9 + i * 0.7) - t * (0.75 + i * 0.45));
    WHP float w = fbm(p + 0.8 * vec2(fbm(p * 1.4 + 4.0) - 0.5, 0.0));
    float v = w * 1.75 - q.y / (0.62 - i * 0.20) - 0.10 + 0.10 * sin(q.x * 3.0 + t * 0.6 + i * 2.0);
    vec3 b = mix(c1 * 1.1, c2 * 0.92, smoothstep(0.0, 0.42, v));
    b = mix(b, c3, smoothstep(0.46, 1.10, v) * (0.35 + 0.35 * i));
    f = mix(f, b, smoothstep(0.0, 0.16, v) * 0.92);
  }
  f += c3 * motes(q, 5.0, vec2(0.03, 0.17), 0.09) + c2 * motes(q + 3.0, 8.0, vec2(-0.02, 0.26), 0.13);
  return f;
}
]]

-- the open sea under a sun or a moon (`sun`): its light broken on the swell all the way down
SCENES.sea = [[
vec3 scene(WHP vec2 q, WHP vec2 s, WHP float t) {
  WHP float hz = s.y * 0.40;
  WHP float d = length(q - sun);
  vec3 sky = mix(c2 * 0.85, c1 * 0.55, clamp((q.y - hz) / (s.y - hz) * 1.1, 0.0, 1.0));
  sky += c3 * (0.50 * smoothstep(0.75, 0.05, d) + 0.10 * smoothstep(1.5, 0.2, d));
  WHP float cl = fbm(vec2(q.x * 1.3 + t * 0.03, (q.y - hz) * 4.2));
  sky = mix(sky, c3 * 0.80 + c2 * 0.2, smoothstep(0.52, 0.86, cl) * 0.42 * smoothstep(hz, hz + 0.25, q.y));
  sky += c3 * step(0.992, hash(floor(q * 90.0))) * smoothstep(0.3, 1.0, (q.y - hz)) * 0.6;
  if (q.y > hz) return sky;
  WHP float z = 0.10 / (hz - q.y + 0.03);
  WHP vec2 p = vec2(q.x * z * 5.0, z * 7.0 + t * 0.8);
  WHP float w = noise(p) + 0.5 * noise(p * 2.3 + vec2(t * 0.7, 0.0)) + 0.25 * noise(p * 5.1 - vec2(t, 0.0));
  float k = clamp((hz - q.y) / hz, 0.0, 1.0);
  vec3 f = mix(c2 * 0.62, c1 * 0.42, k) * (0.72 + 0.36 * w);
  float path = smoothstep(0.16 + 0.42 * k, 0.0, abs(q.x - sun.x));
  f += c3 * smoothstep(1.02, 1.42, w) * (0.16 + 0.95 * path) + c3 * path * 0.10;
  // the swells near the foot, one before another, their crests lit
  for (int j = 0; j < 3; j++) {
    WHP float i = float(j);
    WHP float y = 0.21 - i * 0.075 + sin(q.x * (3.2 - i * 0.5) + t * (0.55 + 0.2 * i) + i * 2.0) * 0.022
      + sin(q.x * 7.1 - t * 0.9 + i) * 0.008;
    WHP float u = y - q.y;
    float a = smoothstep(0.0, 0.006, u);
    vec3 b = mix(c2, c1, 0.42 + 0.22 * i) * (0.80 - clamp(u * 2.4, 0.0, 0.5));
    f = mix(f, b + c3 * 0.6 * smoothstep(0.014, 0.0, u), a * 0.9);
  }
  return f;
}
]]

-- a storm over deep water: sheets of rain, the swell heaving, the legend's glow under it all
SCENES.rain = [[
vec3 scene(WHP vec2 q, WHP vec2 s, WHP float t) {
  WHP float cl = fbm(vec2(q.x * 1.4 - t * 0.05, q.y * 2.6 + t * 0.02));
  vec3 f = mix(c1 * 0.9, c1 * 0.35, clamp(q.y / s.y, 0.0, 1.0)) + c2 * 0.30 * cl * smoothstep(s.y * 0.35, s.y, q.y);
  f += c2 * 0.75 * smoothstep(0.80, 0.0, length((q - sun) * vec2(0.8, 1.0)));
  WHP float g = floor(t * 0.31);
  float fl = step(0.55, hash(vec2(g, 3.0))) * exp(-fract(t * 0.31) * 9.0);
  f += c3 * 0.35 * fl * smoothstep(0.4, 0.8, cl);
  for (int k = 0; k < 3; k++) {
    WHP float i = float(k);
    WHP vec2 p = vec2(q.x * (26.0 - 7.0 * i) + q.y * (5.0 - i), q.y * (2.6 - 0.5 * i) + t * (3.6 + i * 1.1));
    WHP float h = hash(floor(p) + i * 17.0);
    WHP vec2 r = fract(p);
    f += c3 * step(0.70, h) * smoothstep(0.10, 0.0, abs(r.x - 0.5)) * smoothstep(0.0, 0.7, r.y) * (0.13 + 0.09 * i);
  }
  for (int j = 0; j < 4; j++) {
    WHP float i = float(j);
    WHP float y = 0.42 - i * 0.105 + sin(q.x * (2.3 + i * 0.4) + t * (0.8 + 0.22 * i) + i * 1.9) * (0.040 - i * 0.004)
      + (noise(vec2(q.x * 5.0 + t * 0.9, i * 7.0)) - 0.5) * 0.045;
    WHP float u = y - q.y;
    float a = smoothstep(0.0, 0.006, u);
    vec3 b = mix(c2 * 0.62, c1 * 0.55, 0.30 + 0.20 * i) * (1.0 - clamp(u * 1.8, 0.0, 0.55));
    WHP float n = noise(vec2(q.x * 9.0 + t, u * 26.0 - t * 1.2));
    f = mix(f, b + c3 * (0.62 * smoothstep(0.016, 0.0, u) + 0.12 * smoothstep(0.72, 1.0, n) * smoothstep(0.12, 0.0, u)), a);
  }
  return f;
}
]]

-- light through a canopy, leaves coming down through it
SCENES.leaves = [[
WHP float leaf(WHP vec2 q, WHP float n, WHP float v, WHP float sd) {
  WHP vec2 p = vec2(q.x * n + sin(q.y * 3.0 + t * 0.6 + sd) * 0.5, q.y * n + t * v);
  WHP vec2 i = floor(p);
  WHP float h = hash(i + sd);
  if (h < 0.62) return 0.0;
  WHP float a = t * (0.7 + h) + h * 30.0;
  WHP vec2 r = fract(p) - 0.5 - 0.2 * vec2(sin(a), cos(a * 0.7));
  r = vec2(r.x * cos(a) - r.y * sin(a), r.x * sin(a) + r.y * cos(a));
  r.y /= 0.35 + 0.30 * abs(sin(a * 1.3));
  return smoothstep(0.17, 0.12, length(r) + 0.35 * abs(r.x) * step(0.0, r.x));
}
vec3 scene(WHP vec2 q, WHP vec2 s, WHP float t) {
  vec3 f = mix(c1 * 0.55, c2 * 0.62, clamp(q.y / s.y, 0.0, 1.0));
  WHP vec2 o = q - vec2(sun.x + 0.35, s.y + 0.35);
  WHP float a = atan(o.x, -o.y);
  float ray = 0.62 * noise(vec2(a * 7.0 + t * 0.05, 1.0)) + 0.38 * noise(vec2(a * 17.0 - t * 0.09, 5.0));
  f += c3 * smoothstep(0.42, 0.88, ray) * 0.62 * smoothstep(s.y * 1.55, 0.1, length(o));
  f += c3 * 0.34 * smoothstep(0.75, 0.0, length(q - sun));
  WHP float top = fbm(vec2(q.x * 3.4 + sin(t * 0.4) * 0.05, q.y * 3.4)) * 0.42 + 0.02;
  f = mix(f, c1 * 0.32, smoothstep(0.02, -0.02, s.y - q.y - top * 0.55));
  WHP float gr = 0.11 + 0.05 * noise(vec2(q.x * 26.0 + sin(t + q.x * 4.0) * 0.5, 2.0)) + 0.05 * sin(q.x * 2.0 + 1.0);
  f = mix(f, c1 * 0.40, smoothstep(0.004, -0.004, q.y - gr));
  f = mix(f, c2 * 0.75, leaf(q, 6.5, 0.42, 3.0) * 0.55);
  f = mix(f, mix(c2, c3, 0.45), leaf(q, 4.0, 0.34, 11.0) * 0.85);
  return f + c3 * 0.6 * motes(q, 6.0, vec2(0.02, 0.03), 0.07);
}
]]

-- thunderheads lit from inside, forks of lightning, sparks in the air
SCENES.bolt = [[
float fork(WHP vec2 q, WHP float x, WHP float sd, WHP float w) {
  WHP float k = (noise(vec2(q.y * 5.0, sd)) - 0.5) * 0.42 + (noise(vec2(q.y * 17.0, sd + 5.0)) - 0.5) * 0.13;
  WHP float d = abs(q.x - x - k);
  return smoothstep(w, w * 0.25, d) + 0.30 * smoothstep(0.17, 0.0, d);
}
vec3 scene(WHP vec2 q, WHP vec2 s, WHP float t) {
  WHP vec2 p = vec2(q.x * 1.5 + t * 0.04, q.y * 2.3);
  WHP float cl = fbm(p + 0.6 * fbm(p * 1.6 - t * 0.04));
  vec3 f = mix(c1 * 0.30, c1 * 1.05, cl) + c2 * 0.42 * smoothstep(0.80, 0.0, length(q - sun));
  f = mix(f, c2 * 0.9, smoothstep(0.52, 0.86, cl) * 0.42);
  for (int j = 0; j < 2; j++) {
    WHP float i = float(j);
    WHP float r = t * (0.42 + 0.13 * i) + i * 0.47;
    WHP float g = floor(r);
    WHP float u = fract(r);
    float on = step(0.30, hash(vec2(g, 9.0 + i))) * exp(-u * 7.0) * (0.55 + 0.45 * step(0.5, fract(u * 9.0)));
    WHP float x = (hash(vec2(g, 1.0 + i)) - 0.5) * s.x * 0.9;
    f += c2 * 0.35 * on * smoothstep(0.3, 0.8, cl);
    if (on > 0.02) f += mix(c2, vec3(1.0), 0.6) * fork(q, x, g * 3.7 + i * 11.0, 0.014) * on;
  }
  return f + c3 * (motes(q, 6.0, vec2(0.04, 0.05), 0.08) + 0.7 * motes(q + 4.0, 11.0, vec2(-0.05, 0.12), 0.10));
}
]]

-- a dawn's rays wheeling behind the legend, a rainbow round it, gold dust, cloud at the foot
SCENES.rays = [[
vec3 scene(WHP vec2 q, WHP vec2 s, WHP float t) {
  WHP vec2 o = q - sun;
  WHP float d = length(o);
  vec3 f = mix(c2 * 0.92, c1 * 0.62, clamp(q.y / s.y * 0.75 + d * 0.22, 0.0, 1.0));
  WHP float a = atan(o.y, o.x);
  float r1 = smoothstep(0.1, 0.9, 0.5 + 0.5 * sin(a * 12.0 + t * 0.22)), r2 = smoothstep(0.2, 1.0, 0.5 + 0.5 * sin(a * 7.0 - t * 0.31));
  f += c3 * (r1 * 0.20 + r2 * 0.17) * smoothstep(1.7, 0.15, d);
  f += c3 * 0.62 * smoothstep(0.62, 0.0, d);
  WHP float b = (d - 0.56) / 0.115;
  vec3 bow = clamp(abs(mod(b * 4.4 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
  f = mix(f, bow * 0.55 + 0.45, smoothstep(0.0, 0.25, b) * smoothstep(1.0, 0.75, b) * 0.36 * smoothstep(-0.35, 0.25, o.y));
  WHP float cl = fbm(vec2(q.x * 1.8 - t * 0.05, q.y * 3.6)) + 0.30 - q.y * 1.75;
  f = mix(f, mix(c3, c2, clamp(q.y * 2.2, 0.0, 1.0)), smoothstep(0.32, 0.62, cl) * 0.72);
  return f + (c3 + 0.2) * (motes(q, 5.0, vec2(0.02, -0.03), 0.09) + 0.7 * motes(q + 5.0, 9.0, vec2(-0.03, -0.05), 0.11));
}
]]

-- the northern lights in curtains over a still lake, stars, frost in the air
SCENES.aurora = [[
vec3 sky(WHP vec2 q, WHP vec2 s, WHP float t) {
  vec3 f = mix(c1 * 0.95, c1 * 0.26, clamp(q.y / s.y, 0.0, 1.0));
  f += c3 * step(0.990, hash(floor(q * 80.0))) * (0.35 + 0.35 * sin(t * 2.0 + hash(floor(q * 80.0) + 3.0) * 60.0));
  for (int k = 0; k < 3; k++) {
    WHP float i = float(k);
    WHP float x = q.x * (1.3 + 0.35 * i) + i * 4.0;
    WHP float y = s.y * (0.46 + 0.13 * i) + (noise(vec2(x * 1.2 + t * 0.12, i * 5.0)) - 0.5) * 0.30 + sin(x * 1.1 - t * 0.10) * 0.05;
    WHP float u = q.y - y;
    float fold = 0.45 + 0.55 * noise(vec2(x * 9.0 + sin(t * 0.3 + x * 2.0), t * 0.35 + i));
    float a = smoothstep(-0.03, 0.02, u) * smoothstep(0.52, 0.0, u) * fold;
    f += mix(c2, c3 * vec3(0.72, 0.55, 1.0), clamp(u * 2.4, 0.0, 1.0)) * a * 0.62;
  }
  return f + c2 * 0.42 * smoothstep(0.72, 0.0, length(q - sun));
}
vec3 scene(WHP vec2 q, WHP vec2 s, WHP float t) {
  WHP float hz = s.y * 0.24;
  WHP float hill = hz + 0.075 * noise(vec2(q.x * 3.0 + 2.0, 1.0)) + 0.03 * noise(vec2(q.x * 11.0, 4.0));
  vec3 f;
  if (q.y > hz) f = mix(sky(q, s, t), c1 * 0.30, smoothstep(0.003, -0.003, q.y - hill));
  else {
    WHP float k = hz - q.y;
    WHP float w = (noise(vec2(q.x * 7.0, k * 46.0 + t * 0.7)) - 0.5) * (0.02 + k * 0.30);
    f = sky(vec2(q.x + w, hz + k * 2.4 + w), s, t) * vec3(0.62, 0.70, 0.78) + c2 * 0.05;
    f = mix(f, c1 * 0.30, smoothstep(0.05, 0.0, k) * 0.7);
  }
  return f + c3 * 0.8 * motes(q, 7.0, vec2(0.02, -0.04), 0.07);
}
]]

-- ground splitting over magma, heat above it, embers up
SCENES.magma = [[
WHP vec2 cell(WHP vec2 p) {
  WHP vec2 i = floor(p); WHP vec2 f = fract(p);
  WHP float a = 8.0; WHP float b = 8.0;
  for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
    WHP vec2 g = vec2(float(x), float(y));
    WHP vec2 r = g + 0.5 + 0.38 * vec2(sin(hash(i + g) * 6.28 + t * 0.12), cos(hash(i + g + 9.0) * 6.28 + t * 0.10)) - f;
    WHP float d = dot(r, r);
    if (d < a) { b = a; a = d; } else if (d < b) b = d;
  }
  return vec2(sqrt(a), sqrt(b));
}
vec3 scene(WHP vec2 q, WHP vec2 s, WHP float t) {
  WHP float hz = s.y * 0.40;
  WHP float d = length(q - sun);
  if (q.y > hz + 0.035 * noise(vec2(q.x * 8.0, 2.0)) + 0.10 * noise(vec2(q.x * 2.2 + 3.0, 7.0))) {
    WHP float sm = fbm(vec2(q.x * 1.6 + t * 0.03, q.y * 2.1 - t * 0.10));
    vec3 f = mix(c2 * 0.62, c1 * 0.30, clamp((q.y - hz) / (s.y - hz) * 1.25, 0.0, 1.0));
    f = mix(f, c1 * 0.20, smoothstep(0.42, 0.85, sm) * 0.75);
    f += c2 * 0.72 * smoothstep(0.80, 0.0, d);
    return f + c3 * motes(q, 5.0, vec2(0.02, 0.15), 0.08) + c2 * motes(q + 4.0, 8.0, vec2(-0.02, 0.22), 0.12);
  }
  WHP float z = 0.34 / (hz + 0.10 - q.y);
  WHP vec2 p = vec2(q.x * z * 2.9, z * 3.6);
  WHP vec2 e = cell(p + 0.16 * noise(p * 3.0));
  WHP float g = e.y - e.x;
  float beat = 0.72 + 0.28 * sin(t * 1.3 + noise(p * 0.7) * 9.0);
  float near = clamp((hz - q.y) / hz, 0.0, 1.0);
  vec3 f = c1 * (0.20 + 0.22 * noise(p * 5.0)) + c1 * 0.18 * smoothstep(0.10, 0.4, g);
  f = mix(f, c2 * 1.05, smoothstep(0.24, 0.0, g) * beat * 0.85);
  f = mix(f, c3, smoothstep(0.075, 0.0, g) * beat);
  f += c2 * 0.45 * (1.0 - near) * (1.0 - near);
  return f + c3 * motes(q, 6.0, vec2(0.01, 0.2), 0.08);
}
]]

-- above the weather: the sky's edge, stars over it, cloud tearing by underneath, wind
SCENES.sky = [[
vec3 scene(WHP vec2 q, WHP vec2 s, WHP float t) {
  float h = clamp(q.y / s.y, 0.0, 1.0);
  vec3 f = mix(c2 * 0.95, c1 * 0.25, smoothstep(0.20, 0.95, h));
  f += c3 * 0.55 * exp(-abs(q.y - s.y * 0.36 - q.x * q.x * 0.05) * 9.0);
  f += c3 * step(0.988, hash(floor(q * 85.0))) * smoothstep(0.55, 0.95, h) * 0.8;
  WHP float d = length(q - sun);
  f += c2 * 0.50 * smoothstep(0.80, 0.0, d);
  // two rings of light, slowly round it
  WHP vec2 o = (q - sun) * vec2(1.0, 1.35);
  WHP float r = length(o);
  WHP float a = atan(o.y, o.x);
  f += c3 * 0.55 * smoothstep(0.012, 0.0, abs(r - 0.52)) * smoothstep(0.1, 0.9, 0.5 + 0.5 * sin(a * 3.0 + t * 0.7));
  f += c2 * 0.9 * smoothstep(0.007, 0.0, abs(r - 0.60)) * smoothstep(0.2, 0.9, 0.5 + 0.5 * sin(a * 5.0 - t * 0.5));
  for (int k = 0; k < 4; k++) {
    WHP float i = float(k);
    WHP float y = s.y * (0.34 - 0.095 * i);
    WHP vec2 p = vec2(q.x * (2.3 - 0.36 * i) + t * (0.10 + 0.09 * i) + i * 7.0, (q.y - y) * (4.6 - 0.6 * i));
    WHP float c = fbm(p) + (y - q.y) * 3.0;
    float m = smoothstep(0.40, 0.72, c);
    f = mix(f, mix(c2 * 0.55 + c1 * 0.18, c3, smoothstep(0.25, -0.10, y - q.y) * (0.34 + 0.16 * i)), m * 0.86);
  }
  WHP vec2 w = vec2(q.x * 1.1 + t * 1.5, q.y * 34.0);
  f += c3 * smoothstep(0.80, 1.0, noise(w)) * 0.16 * smoothstep(0.0, 0.4, h);
  return f;
}
]]

-- each game's: its scene, its three colours, its main key's colour, its legend (a National number)
local LOOKS = {
  red = { "fire", { 110, 14, 22 }, { 244, 74, 24 }, { 255, 206, 92 }, { 226, 34, 40 }, 6 },
  firered = { "fire", { 122, 18, 14 }, { 255, 92, 20 }, { 255, 216, 104 }, { 236, 56, 22 }, 6 },
  blue = { "sea", { 14, 42, 120 }, { 52, 138, 232 }, { 226, 242, 255 }, { 30, 98, 236 }, 9 },
  leafgreen = { "leaves", { 14, 84, 44 }, { 88, 190, 70 }, { 244, 250, 160 }, { 30, 160, 62 }, 3 },
  yellow = { "bolt", { 58, 48, 96 }, { 236, 168, 30 }, { 255, 238, 120 }, { 240, 158, 0 }, 25 },
  gold = { "rays", { 164, 62, 34 }, { 244, 170, 56 }, { 255, 238, 176 }, { 224, 132, 8 }, 250 },
  silver = { "sea", { 20, 26, 74 }, { 82, 106, 176 }, { 226, 234, 255 }, { 84, 104, 176 }, 249 },
  heartgold = { "rays", { 150, 52, 30 }, { 246, 176, 52 }, { 255, 240, 184 }, { 222, 134, 10 }, 250 },
  soulsilver = { "sea", { 18, 28, 82 }, { 92, 122, 196 }, { 232, 240, 255 }, { 88, 112, 190 }, 249 },
  black = { "fire", { 30, 24, 34 }, { 226, 84, 40 }, { 255, 224, 168 }, { 214, 70, 34 }, 643 },
  white = { "bolt", { 30, 46, 84 }, { 92, 170, 234 }, { 236, 248, 255 }, { 34, 126, 214 }, 644 },
  crystal = { "aurora", { 18, 34, 92 }, { 52, 206, 204 }, { 214, 246, 255 }, { 24, 150, 190 }, 245 },
  ruby = { "magma", { 92, 18, 22 }, { 242, 66, 22 }, { 255, 214, 96 }, { 208, 24, 40 }, 383 },
  sapphire = { "rain", { 12, 34, 96 }, { 34, 112, 214 }, { 206, 234, 255 }, { 24, 78, 214 }, 382 },
  emerald = { "sky", { 8, 58, 66 }, { 38, 178, 122 }, { 222, 255, 206 }, { 8, 150, 92 }, 384 },
}

-- the game's own logo at any size: its dots kept square and even, an edge a window pixel wide between two of them
-- (texSize the picture's, dots ; k window pixels to a dot)
local LOGO = [[
#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
#define WHP highp
#else
#define WHP mediump
#endif
#else
#define WHP
#endif
#ifdef PIXEL
uniform WHP vec2 texSize; uniform WHP float k;
vec4 effect(vec4 c, Image tx, vec2 tc, vec2 sc) {
  WHP vec2 p = tc * texSize;
  WHP vec2 d = fract(p) - 0.5;
  WHP float r = 0.5 - 0.5 / max(k, 1.0);
  WHP vec2 q = (d - clamp(d, -r, r)) * max(k, 1.0) + 0.5;
  return Texel(tx, (floor(p) + q) / texSize) * c;
}
#endif
]]

return { SCENES = SCENES, LOOKS = LOOKS, LOGO = LOGO, src = function(name) return HEAD .. SCENES[name] .. FOOT end }
