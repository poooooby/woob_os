-- The grounds of the themes after the DS games (src/ui_kit.lua, K.backdrop): one quad, painted by a shader.
--
--   Gs.johto   HeartGold / SoulSilver's: one colour, sheets of it cut on long S-curves and laid over each other, a Poke
--              Ball turning slowly in the corner ; dark: the Pokegear's arcs, their rims lit, a field of dots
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
// a sheet's upper edge at x: a long S
WHP float edge(WHP float x, WHP float w, WHP float h, WHP float at, WHP float amp, WHP float ph) {
  WHP float u = x / w;
  return h * (at + amp * sin(u * 4.4 + ph + sin(t * 0.10 + ph) * 0.35) + amp * 0.35 * sin(u * 8.0 - ph * 2.0 + t * 0.06));
}
vec4 effect(vec4 c, Image tx, vec2 tc, vec2 sc) {
  WHP vec2 p = (vPos - rect.xy) / unit;
  WHP float w = rect.z / unit; WHP float h = rect.w / unit;
  vec3 day = mix(vec3(1.0), c1, 0.40);
  vec3 night = c1 * 0.26 + vec3(0.050, 0.070, 0.125);
  vec3 f = mix(day * (1.04 - 0.05 * p.y / h), night * (1.18 - 0.34 * p.y / h), dark);
  vec3 lit = mix(mix(vec3(1.0), rim, 0.12), rim, dark);
  // the ball, on the sheet behind
  WHP vec2 bc = vec2(w * 0.88, h * 0.86);
  WHP float R = min(w, h) * 0.56;
  WHP float an = t * 0.035 - 0.62;
  WHP vec2 q = p - bc;
  q = vec2(q.x * cos(an) + q.y * sin(an), q.y * cos(an) - q.x * sin(an));
  WHP float d = length(q);
  float ball = ink(d - R) * (1.0 - ink(abs(q.y) - R * 0.085) * ink(R * 0.24 - d)) * (1.0 - ink(abs(d - R * 0.28) - R * 0.045));
  // the sheets, each over the one before: its edge lit, a soft shade thrown up over the last
  for (int k = 0; k < 3; k++) {
    WHP float i = float(k);
    WHP float y = edge(p.x, w, h, 0.36 + 0.25 * i, 0.105 - 0.018 * i, 0.5 + i * 1.7);
    WHP float s = p.y - y;
    float in_ = clamp(0.5 + s * 0.75 * res * unit, 0.0, 1.0);
    f *= 1.0 - (1.0 - in_) * exp(min(s, 0.0) / 5.0) * mix(0.085, 0.26, dark);
    vec3 g = mix(mix(vec3(1.0), mix(c1, c2, 0.16 * i), 0.46 + 0.085 * i), (mix(c1, c2, 0.24 * i)) * (0.32 + 0.05 * i) + vec3(0.040, 0.060, 0.115), dark);
    g *= 1.0 + 0.055 * exp(-max(s, 0.0) / 16.0);
    f = mix(f, g, in_);
    if (k == 1) f = mix(f, mix(f * 0.90, f * 1.0 + vec3(0.040, 0.052, 0.075), dark), ball * 0.85);
    float line = ink(abs(s - 0.55) - mix(0.38, 0.26, dark));
    f = mix(f, lit, line * mix(0.72, 0.42 - 0.09 * i, dark));
  }
  // (night: the Pokegear's dots, thinning out from the top)
  if (dark > 0.5) {
    WHP vec2 g = fract(p / 3.2) - 0.5;
    f += (c1 * 0.3 + vec3(0.10)) * ink(length(g) * 3.2 - 0.42) * smoothstep(h * 0.42, 0.0, p.y) * smoothstep(w * 0.25, w, p.x) * 0.55;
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
