-- The grounds of the themes after the DS games (src/ui_kit.lua, K.backdrop): one quad, painted by a shader.
--
--   Gs.johto   HeartGold / SoulSilver's: a Poke Ball's outline in the middle, sheets on long curves along the foot, the same
--              to the left as to the right ; day: porcelain with a little of the screen's colour, its lines gold ; dark:
--              deep in the screen's colour, its lines silver, the Pokegear's field of dots
--   Gs.unova   Black / White's: a grid, its crossings marked, light running along its lines, angled plates in the corner
--              with a halftone at their edge
--
--   Gs.court   HeartGold / SoulSilver's under the touch keys: a battle court, the same to the left as to the right, on
--              porcelain in gold lines or on slate in silver ones -- no colour of its own, for the keys have theirs ; mid:
--              the middle of its circle, its radius, how lit the button in it is
--
-- rect: the box (the drawing's own units) ; unit: a page unit in them ; res: device pixels to one ; t seconds ; c1, c2
-- the screen's two colours ; rim: the theme's metal ; dark 0 | 1 ; alpha. OpenGL ES (Android): as in
-- src/dialogue_shaders.lua -- WHP for what needs more than mediump, no `precision` statement, no uniform in both stages.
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
uniform WHP vec4 rect; uniform WHP float unit; uniform WHP float res; uniform WHP float t;
uniform vec3 c1; uniform vec3 c2; uniform vec3 rim; uniform float dark; uniform float alpha;
float ink(WHP float d) { return clamp(0.5 - d * res * unit, 0.0, 1.0); }
WHP float h1(WHP float n) { return fract(sin(n * 12.9898 + 4.1) * 437.585); }
]]

local Gs = {}

Gs.johto = HEAD .. [[
vec4 effect(vec4 c, Image tx, vec2 tc, vec2 sc) {
  WHP vec2 p = (vPos - rect.xy) / unit;
  WHP float w = rect.z / unit; WHP float h = rect.w / unit;
  WHP vec2 q = p - vec2(w * 0.5, h * 0.47);
  q.x = abs(q.x);
  WHP float R = min(min(w, h) * 0.40, 78.0);
  WHP float d = length(q);
  // (day: porcelain with a little of the screen's colour, less of an orange or a yellow -- those are a tan)
  float warm = clamp((min(c1.r, c1.g * 1.6) - c1.b) * 2.0, 0.0, 1.0);
  // (night: deep in the screen's colour, an orange or a yellow -- a brown there -- mostly slate)
  vec3 n1 = mix(c1, vec3(0.20, 0.30, 0.50), 0.80 * warm);
  vec3 n2 = mix(c2, vec3(0.20, 0.30, 0.50), 0.80 * warm);
  vec3 paper = mix(mix(vec3(0.984, 0.980, 0.972), c1, 0.17 - 0.10 * warm), n1 * 0.26 + vec3(0.050, 0.070, 0.125), dark);
  vec3 deep = mix(paper * vec3(0.958, 0.956, 0.953), mix(n1, n2, 0.1) * 0.36 + vec3(0.040, 0.060, 0.115), dark);
  vec3 line = mix(mix(rim * vec3(0.92, 0.90, 0.88), c1, 0.12 - 0.08 * warm), mix(paper * 1.8, rim, 0.34), dark);
  WHP float far = length(q / vec2(w, h) * vec2(1.6, 1.5));
  vec3 f = paper * (1.01 - mix(0.025, 0.30, dark) * smoothstep(0.2, 1.15, far));
  // the ball in the middle, a ring round it, a line out to either side
  float ball = ink(d - R) * (1.0 - ink(abs(q.y) - R * 0.075)) * (1.0 - ink(d - R * 0.30));
  f = mix(f, deep, ball * mix(0.72, 0.62, dark));
  f = mix(f, line, ink(abs(d - R) - 0.5) * mix(0.48, 0.55, dark));
  f = mix(f, line, ink(abs(d - R * 0.22) - 0.45) * mix(0.48, 0.55, dark));
  f = mix(f, line, ink(abs(d - R - 6.0) - 0.22) * 0.4);
  f = mix(f, line, ink(abs(q.y) - 0.26) * step(R + 6.0, d) * 0.45);
  // sheets along the foot on long curves, each over the one before, the same to the left as to the right
  for (int k = 0; k < 3; k++) {
    WHP float i = float(k);
    WHP float y = h * (0.74 + 0.095 * i) - min(h, w * 0.62) * (0.060 - 0.013 * i) * (1.0 + 0.22 * sin(t * 0.13 + i * 1.7)) * cos(q.x / w * (6.2 + 2.4 * i));
    WHP float s = p.y - y;
    float in_ = clamp(0.5 + s * res * unit, 0.0, 1.0);
    f *= 1.0 - (1.0 - in_) * exp(min(s, 0.0) / 5.0) * mix(0.035, 0.22, dark);
    vec3 g = mix(paper * (0.990 - 0.014 * i), mix(n1, n2, 0.12 * i) * (0.32 + 0.05 * i) + vec3(0.040, 0.060, 0.115), dark);
    f = mix(f, g, in_ * mix(0.86, 0.92, dark));
    f = mix(f, line, ink(abs(s) - 0.28) * mix(0.50, 0.42 - 0.07 * i, dark));
  }
  // (night: the Pokegear's dots, thinning out from the top, at both sides)
  if (dark > 0.5) {
    WHP vec2 g = fract(vec2(q.x, p.y) / 3.2) - 0.5;
    f += (n1 * 0.3 + vec3(0.10)) * ink(length(g) * 3.2 - 0.42) * smoothstep(h * 0.42, 0.0, p.y) * smoothstep(w * 0.14, w * 0.5, q.x) * 0.55;
  }
  return vec4(f, alpha);
}
#endif
]]

Gs.unova = HEAD .. [[
vec4 effect(vec4 c, Image tx, vec2 tc, vec2 sc) {
  WHP vec2 p = (vPos - rect.xy) / unit;
  WHP float w = rect.z / unit; WHP float h = rect.w / unit;
  float v = p.y / h;
  vec3 f = mix(mix(vec3(0.955, 0.962, 0.975), c1, 0.05 + 0.10 * v), vec3(0.028, 0.032, 0.046) + c1 * (0.035 + 0.15 * v * v), dark);
  // the plates: two leaning bands off the top right corner, a halftone where the wide one ends
  WHP float u = (w - p.x) + p.y * 0.62;
  WHP float wide = min(w, h) * 0.62;
  vec3 plate = mix(mix(vec3(1.0), c1, 0.24), c1 * 0.20 + vec3(0.02, 0.024, 0.036), dark);
  f = mix(f, plate, ink(u - wide) * 0.86);
  f = mix(f, plate, ink(abs(u - wide - 7.0) - 1.6) * 0.7);
  WHP vec2 hg = vec2(p.x + p.y * 0.62, p.y) / 3.4;
  WHP vec2 hc = fract(hg + vec2(0.5 * mod(floor(hg.y), 2.0), 0.0)) - 0.5;
  WHP float near = clamp(1.0 - (wide - u) / (wide * 0.7), 0.0, 1.0);
  f = mix(f, mix(c1, c1 * 0.8 + vec3(0.1), dark), ink((length(hc) - 0.40 * near) * 3.4) * step(u, wide) * mix(0.20, 0.30, dark) * near);
  // the grid
  WHP float cell = 15.0;
  WHP vec2 g = p / cell + vec2(0.30, 0.45);
  WHP vec2 n = floor(g + 0.5);
  WHP vec2 a = abs(g - n) * cell;
  vec3 wire = mix(vec3(0.62, 0.66, 0.74), vec3(0.34, 0.38, 0.47) + c1 * 0.12, dark);
  float ln = max(ink(a.x - 0.13), ink(a.y - 0.13));
  f = mix(f, wire, ln * mix(0.34, 0.40, dark));
  // a light along each few lines, now and then
  for (int k = 0; k < 2; k++) {
    WHP float along = k == 0 ? p.x : p.y; WHP float off = k == 0 ? a.y : a.x;
    WHP float id = k == 0 ? n.y : n.x + 40.0; WHP float len = k == 0 ? w : h;
    WHP float sp = 16.0 + 14.0 * h1(id + 3.0);
    WHP float gap = len * (1.7 + 1.6 * h1(id));
    WHP float at = mod(t * sp + h1(id + 7.0) * gap, gap) - 20.0;
    WHP float b = at - along;
    float glow = step(0.0, b) * exp(-b / 9.0) * step(0.42, h1(id + 11.0));
    f = mix(f, mix(c1, c1 * 0.6 + vec3(0.45), dark), glow * (ink(off - 0.28) + 0.20 * exp(-off * off * 0.7) * dark));
  }
  // the crossings: a small lozenge
  f = mix(f, mix(wire * 0.92, wire * 1.5, dark), ink((a.x + a.y) - 0.95) * mix(0.75, 0.85, dark));
  return vec4(f, alpha);
}
#endif
]]

Gs.court = HEAD .. [[
uniform WHP vec4 mid;
vec4 effect(vec4 c, Image tx, vec2 tc, vec2 sc) {
  WHP vec2 p = (vPos - rect.xy) / unit;
  WHP float w = rect.z / unit; WHP float h = rect.w / unit;
  WHP vec2 q = p - mid.xy; WHP float R = mid.z;
  q.x = abs(q.x);
  WHP float d = length(q);
  vec3 paper = mix(mix(vec3(0.962, 0.960, 0.955), c1, 0.025), mix(vec3(0.118, 0.145, 0.212), c1, 0.02), dark);
  vec3 deep = mix(paper * vec3(0.928, 0.926, 0.924), paper * 1.32 + vec3(0.012), dark);
  vec3 line = mix(rim * vec3(0.90, 0.88, 0.86), mix(paper * 1.7, rim, 0.30), dark);
  // lit in the middle, falling off alike to both sides
  WHP float far = length(q / vec2(w, h) * vec2(1.7, 1.5));
  vec3 f = paper * (1.02 - mix(0.075, 0.34, dark) * smoothstep(0.25, 1.15, far));
  // sheets along the foot, the same to the left as to the right
  for (int k = 0; k < 2; k++) {
    WHP float i = float(k);
    WHP float y = h * (0.865 + 0.075 * i) - (h * 0.045 - 0.012 * h * i) * (1.0 + 0.22 * sin(t * 0.16 + i * 1.4)) * cos(q.x / w * (5.4 + 2.6 * i));
    WHP float s = p.y - y;
    f = mix(f, deep * (1.0 - 0.035 * i), clamp(0.5 + s * res * unit, 0.0, 1.0) * mix(0.62, 0.5, dark));
    f = mix(f, line, ink(abs(s) - 0.28) * mix(0.55, 0.42, dark));
  }
  // the court: its circle, the line across it, the ball's button in the middle
  float in_ = ink(d - R);
  float bar = ink(abs(q.y) - R * 0.075);
  float hub = ink(d - R * 0.30);
  f = mix(f, deep, in_ * (1.0 - bar) * (1.0 - hub) * mix(0.75, 0.62, dark));
  f = mix(f, line, ink(abs(d - R) - 0.55) * 0.85);
  // (waiting for a tap: the button's light comes and goes)
  f = mix(f, mix(rim, mix(rim, vec3(1.0), 0.25), dark), ink(d - R * 0.22) * mid.w * 0.75);
  f += rim * exp(-max(d - R * 0.22, 0.0) / 5.0) * step(R * 0.22, d) * mid.w * mix(-0.02, 0.22, dark);
  f = mix(f, line, ink(abs(d - R * 0.22) - 0.5) * 0.85);
  f = mix(f, line, ink(abs(d - R - 5.0) - 0.22) * 0.6);
  f = mix(f, line, ink(abs(q.y) - 0.28) * step(R + 5.0, d) * 0.6);
  return vec4(f, alpha);
}
#endif
]]

return Gs
