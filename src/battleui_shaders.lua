-- What a battle's HP boxes wear (src/apps/battleui_view.lua): a condition's, a gimmick's, low HP, a hit's burst by its
-- type, a cure. Each is one quad round the box, drawn over the last, so they stack.
--   Fx.src(name, form) -> the shader's source ; Fx.names[name] ; form: nil, or a DS theme's shapes -- "johto" | "unova",
--   whose boxes run out to a point at the end facing their Pokemon (`tail`, units ; < 0 the left end): a wing's sweep, or
--   a lightning bolt's edge. Their paper, frame, feathers and shards are S.hp, everything they wear follows the same edge
-- `rect` the box (window units), `unit` a unit of the page, `px` a texel of the Retro themes (0: smooth), `t` seconds,
-- `big` a hit's size (1: as drawn), `k` how strong, `c1` / `c2` its colours, `u` 0..1 a hit's way, `at` where it lands from the box's middle (units).
-- OpenGL ES (Android): WHP as in src/battle_shaders.lua, never a `precision` statement, no uniform in both stages.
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
vec4 position(mat4 transform_projection, vec4 vertex_position) { vPos = vertex_position.xy; return transform_projection * vertex_position; }
#endif
#ifdef PIXEL
uniform WHP vec4 rect; uniform WHP float unit; uniform WHP float rad; uniform WHP float px; uniform WHP float t; uniform float k;
uniform vec3 c1; uniform vec3 c2; uniform WHP float u; uniform WHP vec2 at; uniform WHP float big;
WHP float hash(WHP vec2 p) { WHP vec3 a = fract(vec3(p.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
WHP float h1(WHP float n) { return hash(vec2(n, n * 1.7 + 3.1)); }
WHP float noise(WHP vec2 p) { WHP vec2 i = floor(p); WHP vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y); }
WHP float fbm(WHP vec2 p) { return noise(p) * 0.55 + noise(p * 2.03 + 7.1) * 0.28 + noise(p * 4.1 + 3.7) * 0.17; }
vec4 over(vec4 a, vec3 c, float s) { s = clamp(s, 0.0, 1.0); if (s < 0.004) return a; float o = s + a.a * (1.0 - s); return vec4(o > 0.0 ? (c * s + a.rgb * a.a * (1.0 - s)) / o : c, o); }
#if defined(JOHTO) || defined(UNOVA)
uniform WHP float tail;
#endif
#if defined(JOHTO)
// how far out a sweep is at v 0..1 of its way ; how fast it goes there
WHP float sweep_(WHP float v) { return v * v * (0.30 + 0.70 * v); }
WHP float swift(WHP float v) { return v * (0.60 + 2.10 * v); }
// from the end that runs out to its foot (the box turned so that it's the right one)
WHP float ahead(WHP vec2 p, WHP vec2 h, WHP float T) {
  WHP float v = clamp((p.y + h.y) / (2.0 * h.y), 0.0, 1.0);
  WHP float s = T * swift(v) / (2.0 * h.y);
  return (p.x - h.x + 1.0 - T * sweep_(v)) / sqrt(1.0 + s * s);
}
WHP float sd(WHP vec2 p, WHP vec2 h, WHP float r) {
  WHP float T = abs(tail);
  if (tail < 0.0) p.x = -p.x;
  WHP float dx = p.x > 0.0 ? ahead(p, h, T) : ahead(-p, h, T * 0.24);
  WHP float o = p.x * p.y < 0.0 ? r : 0.7;
  WHP vec2 q = vec2(dx, abs(p.y) - h.y) + o;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - o;
}
#elif defined(UNOVA)
// the bolt's edge: a slant, broken off at half way and gone on further in
WHP float slope(WHP vec2 h, WHP float T) { return T * 1.55 / (2.0 * h.y); }
WHP float ahead(WHP vec2 p, WHP vec2 h, WHP float T) {
  WHP float s = slope(h, T); WHP float n = 1.0 / sqrt(1.0 + s * s);
  WHP float d = (p.x - h.x + 1.0 - s * (p.y + h.y)) * n;
  return min(d + T * 0.55 * n, max(d, p.y - h.y * 0.06));
}
WHP float sd(WHP vec2 p, WHP vec2 h, WHP float r) {
  if (tail < 0.0) p.x = -p.x;
  WHP float T = abs(tail);
  WHP float dx = p.x > 0.0 ? ahead(p, h, T) : (-p.x - h.x - 2.0 + (p.y + h.y) * 0.16) * 0.986;
  WHP float dy = abs(p.y) - h.y;
  WHP float d = max(dx, dy);
  return p.x * p.y < 0.0 ? max(d, (dx + dy + r) * 0.7071) : d;
}
#else
WHP float sd(WHP vec2 p, WHP vec2 h, WHP float r) { WHP vec2 q = abs(p) - h + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
#endif
// how far round the edge a point is, in units, from the top left clockwise
WHP float round_(WHP vec2 p, WHP vec2 h) {
  WHP vec2 e = abs(p) - h;
  if (e.y > e.x) return p.y < 0.0 ? p.x + h.x : 3.0 * h.x + 2.0 * h.y - p.x;
  return p.x > 0.0 ? 2.0 * h.x + h.y + p.y : 4.0 * h.x + 3.0 * h.y - p.y;
}
float seg(WHP vec2 p, WHP vec2 a, WHP vec2 b) { WHP vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
]]
local FOOT = [[
vec4 effect(vec4 c, Image tx, vec2 tc, vec2 sc) {
  WHP vec2 q = vPos;
  if (px > 0.0) q = (floor(q / px) + 0.5) * px;
  WHP vec2 h = rect.zw * 0.5 / unit;
  WHP vec2 p = (q - rect.xy) / unit - h;
  vec4 r = fx(p, h, sd(p, h, rad));
  if (px > 0.0) r.a = floor(r.a * 5.0 + 0.5) / 5.0;
  return vec4(r.rgb, r.a * k);
}
#endif
]]
local S = {}
-- a DS theme's box itself (JOHTO or UNOVA, never without): its paper, its frame, its lip ; past its point two feathers, or
-- shards broken off it ; c1 its Pokemon's type, let into the paper toward the point ; c2 the theme's metal
local HP = [[
uniform vec3 top; uniform vec3 foot; uniform vec3 edge; uniform WHP float res; uniform WHP float lip; uniform WHP float bw; uniform float dark; uniform WHP float aim;
float cover(WHP float d) { return clamp(0.5 - d * unit * res, 0.0, 1.0); }
// what trails behind the point: the i-th one's distance
WHP float trail(WHP vec2 p, WHP vec2 h, WHP float i) {
  if (tail < 0.0) p.x = -p.x;
  WHP float T = abs(tail); WHP float z = h.y / 14.0;
#ifdef JOHTO
  WHP float v = (p.y + h.y) / (2.0 * h.y); WHP float v0 = 0.22 + 0.24 * i;
  WHP float w = (3.7 - 1.1 * i) * z * sqrt(clamp((v - v0) / (1.0 - v0), 0.0, 1.0));
  WHP float d = ahead(p, h, T * (1.0 + 0.10 * i)) - (1.4 + 4.6 * i) * z;
  return max(max(-d, d - w), max(p.y - h.y, (v0 - v) * 2.0 * h.y));
#else
  WHP float s = slope(h, T); WHP float n = 1.0 / sqrt(1.0 + s * s);
  WHP float d = (p.x - h.x + 1.0 - s * (p.y + h.y)) * n - (1.7 + 4.4 * i) * z;
  WHP float w = (3.0 - 1.1 * i) * z;
  WHP float up = max(max(-d, d - w), max(-h.y * (0.72 - 0.5 * i) - p.y, p.y + h.y * 0.10));
  d += T * 0.55 * n;
  return min(up, max(max(-d, d - w), max(h.y * (0.18 + 0.22 * i) - p.y, p.y - h.y * (1.0 - 0.18 * i))));
#endif
}
vec4 effect(vec4 c, Image tx, vec2 tc, vec2 sc) {
  WHP vec2 h = rect.zw * 0.5 / unit;
  WHP vec2 p = (vPos - rect.xy) / unit - h;
  WHP vec2 under = p - vec2(0.0, lip);
  WHP float d = sd(p, h, rad);
  vec4 r = vec4(0.0);
  for (int j = 0; j < 2; j++) {
    WHP float i = 1.0 - float(j);
    vec3 t = i > 0.5 ? c2 : c1;
    r = over(r, t * 0.36, cover(trail(under, h, i)));
    WHP float e = trail(p, h, i);
    r = over(r, t * (1.16 - 0.34 * clamp((p.y + h.y) / (2.0 * h.y), 0.0, 1.0)), cover(e));
    r = over(r, mix(t, vec3(1.0), 0.6), cover(abs(e + 0.45) - 0.22) * cover(e) * 0.55);
  }
  r = over(r, edge * 0.36, cover(sd(under, h, rad)));
  if (aim > 0.0) r = over(r, vec3(0.91, 0.67, 0.12), cover(abs(min(d, sd(under, h, rad)) - aim) - 0.7));
  float cf = cover(d);
  if (cf > 0.0) {
    float v = clamp((p.y + h.y) / (2.0 * h.y), 0.0, 1.0);
    vec3 f = mix(top, foot, v);
    // its type toward the point, in the theme's own pattern: a feather's barbs, or slanted bars
    WHP float x = p.x * (tail < 0.0 ? -1.0 : 1.0);
    WHP float a = -ahead(vec2(x, p.y), h, abs(tail));
    float near = smoothstep(26.0, 1.0, a) * (0.35 + 0.65 * v);
    f = mix(f, c1, near * mix(0.34, 0.46, dark));
#ifdef JOHTO
    WHP float g = fract(a / 3.4) - 0.5;
    f = mix(f, mix(c1, vec3(1.0), 0.25), cover(abs(g) * 3.4 - 0.34) * near * 0.55);
#else
    WHP float g = fract((x - p.y * slope(h, abs(tail))) / 4.4) - 0.5;
    f = mix(f, mix(c1, vec3(1.0), 0.2), cover(abs(g) * 4.4 - 0.9) * near * 0.42);
#endif
    // the frame, lit from above, a fine line inside it
    WHP float m = -d;
    WHP vec2 n = vec2(sd(p + vec2(0.4, 0.0), h, rad) - sd(p - vec2(0.4, 0.0), h, rad), sd(p + vec2(0.0, 0.4), h, rad) - sd(p - vec2(0.0, 0.4), h, rad)) * 1.25;
    float l = clamp(dot(n, vec2(-0.42, -0.91)), -1.0, 1.0);
    f = mix(f, mix(f, vec3(1.0), mix(0.9, 0.30, dark)), cover(m - bw - 0.6) );
    f = mix(f, edge * (1.02 + 0.16 * l) + vec3(0.34) * max(l, 0.0), cover(m - bw));
    f = mix(f, edge * 0.5, cover(m - 0.34) * 0.8);
    r = over(r, f, cf);
  }
  return vec4(r.rgb, r.a * k);
}
#endif
]]
-- fire: tongues along the top edge and the foot, the frame glowing hot, embers
S.burn = [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0);
  // the paper catching from below
  float in_ = clamp(-d, 0.0, 99.0);
  if (d < 0.0) {
    WHP float y = (h.y - p.y);
    WHP float n = fbm(vec2(p.x * 0.09, y * 0.12 - t * 0.9));
    o = over(o, vec3(1.0, 0.42, 0.08), smoothstep(12.0, 0.0, y) * (0.25 + 0.5 * n));
  }
  o = over(o, vec3(1.0, 0.36, 0.05), exp(-abs(d) * abs(d) * 0.16) * (0.55 + 0.25 * sin(t * 5.0 + p.x * 0.1)));
  // tongues, outside, standing on the top edge
  WHP float edge = step(abs(p.x), h.x + 1.0);
  WHP float y = -h.y - p.y + 1.6;
  if (y > -1.0 && abs(p.x) < h.x - 1.5) {
    for (int j = 0; j < 2; j++) {
      WHP float i = float(j);
      WHP float w = 10.0 - 3.0 * i;
      WHP vec2 q = vec2(p.x + (sin(y * 0.55 - t * 5.0 + i) * 0.9) * y * 0.16, y);
      WHP float a = -1.0;
      for (int m = -1; m <= 1; m++) {
        WHP float id = floor(q.x / w) + float(m);
        WHP float cx = (id + 0.5 + (h1(id + i * 31.0) - 0.5) * 0.5) * w;
        WHP float tall = (4.5 + 6.5 * h1(id * 1.3 + 7.0 + i * 5.0)) * (0.72 + 0.28 * sin(t * (2.6 + 2.0 * h1(id)) + id * 2.4)) * (1.0 - 0.25 * i);
        tall *= smoothstep(h.x + 3.0, h.x - 12.0, abs(cx));
        WHP float v = q.y / max(tall, 0.6);
        WHP float hf = w * 0.72 * pow(max(1.0 - v, 0.0), 0.75) * (0.7 + 0.5 * v);
        a = max(a, (hf - abs(q.x - cx)) / (w * 0.7) - max(v - 0.92, 0.0) * 2.4);
      }
      float f = a + (fbm(vec2(q.x * 0.22, q.y * 0.2 - t * 1.7 + i * 5.0)) - 0.5) * 0.4;
      o = over(o, vec3(0.90, 0.16, 0.05), smoothstep(0.0, 0.10, f) * (j == 0 ? 0.92 : 1.0));
      o = over(o, vec3(1.0, 0.52, 0.08), smoothstep(0.18, 0.32, f));
      o = over(o, vec3(1.0, 0.90, 0.46), smoothstep(0.46, 0.62, f - y * 0.02));
    }
  }
  for (int j = 0; j < 8; j++) {
    WHP float i = float(j);
    WHP float life = fract(t * (0.35 + 0.25 * h1(i)) + h1(i + 3.0));
    WHP vec2 c = vec2((h1(i + 5.0) * 2.0 - 1.0) * h.x + sin(t * 2.4 + i * 2.0) * 2.0, -h.y - life * 13.0);
    WHP float l = length(p - c);
    o = over(o, vec3(1.0, 0.78, 0.30), (smoothstep(0.9, 0.35, l) + 0.3 * smoothstep(2.6, 0.0, l)) * (1.0 - life));
  }
  return o;
}
]]
-- ice: a rim of it, snow along the top, icicles off the foot, the paper frosted from the corners, a glint
S.freeze = [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0);
  vec3 ice = vec3(0.62, 0.88, 1.0); vec3 deep = vec3(0.20, 0.56, 0.88);
  if (d < 0.0) {
    WHP vec2 e = h - abs(p);
    WHP float corner = length(max(vec2(26.0, 13.0) - e, 0.0) / vec2(26.0, 13.0));
    // (needles of frost: cells drawn long)
    WHP vec2 g = p * 0.32; WHP vec2 gi = floor(g); WHP float m = 9.0; WHP float m2 = 9.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
      WHP vec2 c = gi + vec2(float(x), float(y)); WHP vec2 r = c + vec2(hash(c), hash(c + 7.7)) - g; WHP float l = dot(r, r);
      if (l < m) { m2 = m; m = l; } else if (l < m2) m2 = l; }
    float line_ = 1.0 - smoothstep(0.0, 0.12, sqrt(m2) - sqrt(m));
    float f = smoothstep(0.35, 1.05, corner + (fbm(p * 0.22) - 0.5) * 0.5);
    o = over(o, ice, f * 0.42);
    o = over(o, vec3(1.0), f * line_ * 0.75);
  }
  o = over(o, mix(deep, ice, clamp(0.5 - p.y / h.y * 0.6, 0.0, 1.0)), smoothstep(2.4, 1.6, abs(d + 0.4)) * 0.95);
  o = over(o, vec3(1.0), smoothstep(0.7, 0.1, abs(d + 1.2)) * smoothstep(0.35, 1.0, noise(vec2(round_(p, h) * 0.16, 2.0))));
  // icicles
  WHP float y = p.y - h.y + 1.2;
  if (y > -0.6 && abs(p.x) < h.x - 2.0) {
    WHP float w = 6.4;
    for (int m = -1; m <= 1; m++) {
      WHP float id = floor(p.x / w) + float(m);
      WHP float cx = (id + 0.5 + (h1(id) - 0.5) * 0.7) * w;
      WHP float len = 2.5 + 8.5 * h1(id * 2.1 + 4.0) * h1(id + 9.0);
      WHP float hf = 2.5 * pow(max(1.0 - y / len, 0.0), 0.8);
      WHP float a = hf - abs(p.x - cx);
      o = over(o, deep, smoothstep(-0.1, 0.35, a) * step(y, len));
      o = over(o, ice, smoothstep(0.30, 0.8, a) * step(y, len));
      o = over(o, vec3(1.0), smoothstep(0.55, 0.15, abs(p.x - cx + hf * 0.35)) * step(y, len * 0.7) * 0.9);
    }
  }
  // snow lying on the top
  WHP float s = -h.y - p.y;
  WHP float cap = 1.0 + 2.6 * noise(vec2(p.x * 0.11, 3.0)) + 0.8 * noise(vec2(p.x * 0.35, 9.0));
  float in_ = smoothstep(h.x, h.x - 6.0, abs(p.x));
  o = over(o, vec3(0.72, 0.88, 1.0), smoothstep(cap * in_ + 0.3, cap * in_ - 0.3, s) * smoothstep(-2.0, -1.4, s) * in_);
  o = over(o, vec3(1.0), smoothstep(cap * in_ + 0.1, cap * in_ - 0.6, s) * smoothstep(-0.9, 0.2, s) * in_);
  // motes, a glint in turn at three places
  for (int j = 0; j < 4; j++) {
    WHP float i = float(j); WHP float ph = fract(t * 0.27 + i * 0.25);
    WHP vec2 c = vec2((h1(i + 2.0) * 2.0 - 1.0) * h.x * 0.95, (h1(i + 6.0) > 0.5 ? 1.0 : -1.0) * h.y * 0.95);
    WHP vec2 r = abs(p - c); float g = exp(-(r.x * r.y) * 6.0) * smoothstep(5.0, 0.0, max(r.x, r.y));
    o = over(o, vec3(1.0), g * smoothstep(0.0, 0.12, ph) * smoothstep(0.34, 0.12, ph));
  }
  return o;
}
]]
-- electricity: arcs running round the frame, jumping off it, the paper flickering
S.para = [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0);
  vec3 hot = vec3(1.0, 0.98, 0.72); vec3 yel = vec3(1.0, 0.80, 0.05);
  WHP float per = 4.0 * (h.x + h.y);
  WHP float s = round_(p, h);
  WHP float tick = floor(t * 14.0);
  o = over(o, yel, exp(-d * d * 0.10) * 0.40);
  if (d < 0.0) o = over(o, yel, 0.10 + 0.12 * step(0.72, h1(tick)));
  for (int j = 0; j < 3; j++) {
    WHP float i = float(j);
    WHP float head = fract(t * (0.16 + 0.05 * i) + i * 0.37) * per;
    WHP float back = mod(head - s, per);
    float on = smoothstep(per * 0.26, per * 0.10, back) * step(0.18, h1(tick + i * 7.0));
    WHP float n = (noise(vec2(s * 0.42, tick * 1.7 + i * 9.0)) - 0.5) * 7.0 + (noise(vec2(s * 1.4, tick * 2.3 + i * 5.0)) - 0.5) * 2.6;
    WHP float l = abs(d - n * 0.75 - 0.4);
    o = over(o, yel, exp(-l * l * 0.9) * on * 0.85);
    o = over(o, hot, smoothstep(0.95, 0.35, l) * on);
  }
  // forks off the edge
  for (int j = 0; j < 4; j++) {
    WHP float i = float(j); WHP float beat = floor(t * 5.0 + i * 0.5); WHP float r = h1(beat + i * 13.0);
    WHP float ph = fract(t * 5.0 + i * 0.5);
    WHP float sx = r > 0.5 ? 1.0 : -1.0; WHP float sy = h1(beat + i * 3.0 + 1.0) > 0.5 ? 1.0 : -1.0;
    WHP vec2 a = vec2(sx * h.x * (0.35 + 0.6 * h1(beat + i)), sy * h.y);
    WHP vec2 b = a + vec2(sx * 2.6, sy * 3.0); WHP vec2 c = b + vec2(-sx * 2.0, sy * 1.2); WHP vec2 e = c + vec2(sx * 2.8, sy * 4.2);
    WHP float l = min(min(seg(p, a, b), seg(p, b, c)), seg(p, c, e));
    float on = step(0.45, h1(beat * 1.3 + i * 5.0)) * smoothstep(1.0, 0.3, ph);
    o = over(o, yel, smoothstep(2.0, 0.2, l) * on * 0.7);
    o = over(o, hot, smoothstep(0.75, 0.3, l) * on);
  }
  return o;
}
]]
-- poison: it runs over the frame and drips off the foot, bubbles climbing through the paper
S.poison = [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0);
  vec3 dark = c1 * 0.55;
  if (d < 0.0) {
    WHP float y = h.y - p.y;
    WHP float sw = 4.0 + 1.6 * sin(p.x * 0.11 + t * 1.3) + 1.0 * sin(p.x * 0.23 - t * 1.9);
    o = over(o, c1, smoothstep(sw + 0.5, sw - 0.5, y) * 0.55);
    o = over(o, c2, smoothstep(0.7, 0.2, abs(y - sw + 0.5)) * 0.7);
    o = over(o, c1, smoothstep(16.0, 0.0, y) * 0.18);
  }
  o = over(o, dark, smoothstep(2.6, 1.9, abs(d)));
  o = over(o, c1, smoothstep(2.0, 1.3, abs(d)));
  o = over(o, c2, smoothstep(0.7, 0.2, abs(d + 0.6)) * smoothstep(0.4, 0.8, noise(vec2(round_(p, h) * 0.12 - t * 0.5, 1.0))));
  // drips
  WHP float y = p.y - h.y;
  if (y > -1.0 && abs(p.x) < h.x - 1.0) {
    WHP float a = 9.0;
    for (int m = -1; m <= 1; m++) {
      WHP float w = 9.0; WHP float id = floor(p.x / w) + float(m);
      WHP float cx = (id + 0.5 + (h1(id) - 0.5) * 0.6) * w;
      WHP float ph = fract(t * (0.16 + 0.10 * h1(id + 2.0)) + h1(id + 5.0));
      WHP float big = 0.4 + 0.6 * h1(id + 8.0);
      WHP float len = (1.5 + 8.0 * smoothstep(0.0, 0.62, ph) * (1.0 - smoothstep(0.62, 0.74, ph))) * big;
      WHP float r = 1.0 + 0.7 * big;
      a = min(a, max(abs(p.x - cx) - r * mix(1.7, 0.75, clamp(y / 2.6, 0.0, 1.0)), y - len));
      a = min(a, length(p - vec2(cx, h.y + len)) - r * 1.12);
      WHP float fall = max(ph - 0.66, 0.0) / 0.34;
      a = min(a, length(p - vec2(cx, h.y + 9.0 * big + fall * fall * 9.0)) - (ph > 0.66 ? r * (1.0 - fall) : 0.0) );
    }
    o = over(o, dark, smoothstep(0.6, 0.1, a - 0.5));
    o = over(o, c1, smoothstep(0.3, -0.2, a));
    o = over(o, c2, smoothstep(-0.7, -1.2, a) * 0.8);
  }
  for (int j = 0; j < 9; j++) {
    WHP float i = float(j); WHP float life = fract(t * (0.14 + 0.12 * h1(i)) + h1(i + 3.0));
    WHP vec2 c = vec2((h1(i + 5.0) * 2.0 - 1.0) * (h.x - 4.0) + sin(t * 1.7 + i) * 1.2, h.y - 2.0 - life * (h.y * 2.0 - 2.0));
    WHP float r = 0.9 + 1.5 * h1(i + 8.0); WHP float l = length(p - c);
    float a = (1.0 - life) * step(d, 0.0) * 0.8;
    o = over(o, c1, smoothstep(r + 0.3, r - 0.3, l) * 0.40 * a);
    o = over(o, c2, smoothstep(0.55, 0.15, abs(l - r + 0.3)) * a);
  }
  return o;
}
]]
-- sleep: night drawn over it, stars, Zs drifting up off its top edge, away from the types' chips at its right end
S.sleep = [[
float zed(WHP vec2 p, WHP float s) { p /= s; WHP float l = min(min(seg(p, vec2(-1.0, -1.0), vec2(1.0, -1.0)), seg(p, vec2(1.0, -1.0), vec2(-1.0, 1.0))), seg(p, vec2(-1.0, 1.0), vec2(1.0, 1.0))); return (l - 0.26) * s; }
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0);
  float br = 0.5 + 0.5 * sin(t * 1.2);
  o = over(o, vec3(0.36, 0.40, 0.86), exp(-d * d * 0.07) * (0.35 + 0.30 * br));
  if (d < 0.0) {
    float n = fbm(vec2(p.x * 0.045 - t * 0.12, p.y * 0.06 + t * 0.03));
    o = over(o, vec3(0.20, 0.22, 0.58), smoothstep(0.3, 0.8, n + p.x / h.x * 0.25) * 0.55 + 0.10);
    for (int j = 0; j < 7; j++) { WHP float i = float(j);
      WHP vec2 c = vec2((h1(i + 1.0) * 1.0) * h.x * 0.95, (h1(i + 4.0) * 2.0 - 1.0) * h.y * 0.85); WHP vec2 r = abs(p - c);
      o = over(o, vec3(1.0, 0.97, 0.80), exp(-r.x * r.y * 9.0) * smoothstep(2.6, 0.0, max(r.x, r.y)) * (0.35 + 0.6 * sin(t * (1.0 + h1(i)) + i * 2.0))); }
  }
  for (int j = 0; j < 3; j++) { WHP float i = float(j); WHP float life = fract(t * 0.24 + i / 3.0);
    WHP vec2 c = vec2(h.x - 31.0 - life * 17.0 + sin(t * 1.6 + i * 2.0) * 1.0, -h.y - 0.5 - life * 6.5);
    WHP float z = zed(p - c, 1.3 + 1.5 * life); float a = smoothstep(0.0, 0.15, life) * smoothstep(1.0, 0.6, life);
    o = over(o, vec3(0.16, 0.16, 0.45), smoothstep(1.0, 0.5, z) * a); o = over(o, vec3(0.86, 0.90, 1.0), smoothstep(0.25, -0.1, z) * a); }
  return o;
}
]]
-- low HP: red drawn in from the left, slowly, as breath
S.low = [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0);
  float b = 0.5 - 0.5 * cos(t * 2.4);
  o = over(o, vec3(1.0, 0.12, 0.16), exp(-max(d, 0.0) * 0.42) * step(0.0, d) * (0.20 + 0.55 * b));
  if (d < 0.0) {
    float g = (p.x + h.x) / (h.x * 2.0);
    float s = smoothstep(0.55 + 0.45 * b, 0.0, g);
    o = over(o, mix(vec3(0.90, 0.04, 0.12), vec3(1.0, 0.30, 0.26), g * 1.6), s * (0.45 + 0.30 * b));
    o = over(o, vec3(1.0, 0.16, 0.18), smoothstep(5.0, 0.0, -d) * (0.25 + 0.55 * b));
  }
  return o;
}
]]
-- Mega: a ribbon of every colour winding round the frame, two strands crossing as the stone's do, light shed from it
S.mega = [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0);
  WHP float s = round_(p, h);
  vec3 c = mix(hue(s * 0.012 - t * 0.22), vec3(1.0), 0.18);
  o = over(o, c, exp(-max(abs(d) - 1.0, 0.0) * 0.42) * (d > 0.0 ? 0.62 : 0.30));
  WHP float per = 4.0 * (h.x + h.y); WHP float w = 6.2831853 * floor(per / 19.0) / per;
  WHP float a = sin(s * w - t * 3.2) * 2.7; WHP float b = -a;
  float front = cos(s * w - t * 3.2);
  vec3 ca = mix(hue(s * 0.012 - t * 0.22 + 0.1), vec3(1.0), 0.25); vec3 cb = mix(hue(s * 0.012 - t * 0.22 + 0.55), vec3(1.0), 0.25);
  WHP float la = abs(d - 0.6 - a); WHP float lb = abs(d - 0.6 - b);
  float lace = fract(s * w / 6.2831853 * 5.0 - t * 0.0);
  if (d - 0.6 > min(a, b) && d - 0.6 < max(a, b)) o = over(o, vec3(1.0), smoothstep(0.10, 0.02, abs(lace - 0.5)) * 0.65);
  if (front > 0.0) { o = over(o, cb * 0.8, smoothstep(1.2, 0.7, lb)); o = over(o, vec3(1.0), smoothstep(1.5, 1.1, la)); o = over(o, ca, smoothstep(1.1, 0.6, la)); }
  else { o = over(o, ca * 0.8, smoothstep(1.2, 0.7, la)); o = over(o, vec3(1.0), smoothstep(1.5, 1.1, lb)); o = over(o, cb, smoothstep(1.1, 0.6, lb)); }
  for (int j = 0; j < 8; j++) { WHP float i = float(j); WHP float ph = fract(t * 0.4 + h1(i));
    WHP vec2 q = vec2((h1(i + 2.0) * 2.0 - 1.0) * (h.x + 4.0), (h1(i + 7.0) > 0.5 ? 1.0 : -1.0) * (h.y + 1.0 + ph * 7.0)); WHP vec2 r = abs(p - q);
    o = over(o, mix(hue(h1(i) + t * 0.1), vec3(1.0), 0.45), exp(-r.x * r.y * 5.0) * smoothstep(3.0, 0.0, max(r.x, r.y)) * sin(ph * 3.14159)); }
  return o;
}
]]
-- Terastal: crystal grown over the frame, each facet lit in turn, the type's colour in it
S.tera = [[
// one row of crystals along the edge: each a point with a lit face and a shaded one
vec4 row(vec4 o, WHP float s, WHP float d, WHP float per, WHP float n, WHP float tall, WHP float seed) {
  WHP float w = per / n; WHP float at = s / w;
  for (int m = -1; m <= 1; m++) {
    WHP float id = mod(floor(at) + float(m), n); WHP float x = (at - floor(at) - float(m) - 0.5 - (h1(id + seed) - 0.5) * 0.7) * w;
    WHP float len = tall * (0.30 + 0.70 * h1(id * 1.7 + seed + 3.0)); WHP float lean = (h1(id + seed + 6.0) - 0.5) * 0.9;
    WHP float y = d + 3.0; WHP float v = y / (len + 3.0); x -= lean * max(y, 0.0);
    WHP float hf = w * (0.50 + 0.30 * h1(id + seed + 9.0)) * (v < 0.62 ? 1.0 : (1.0 - v) / 0.38);
    float in_ = smoothstep(-0.05, 0.30, hf - abs(x)) * step(-0.0, y) * step(v, 1.0);
    WHP float ridge = hf * (0.25 - 0.5 * h1(id + seed + 12.0)); float lit = h1(id + seed + 15.0);
    vec3 f = x < ridge ? mix(c2, vec3(1.0), 0.45 + 0.25 * lit) : mix(c1, c2, 0.10 + 0.35 * lit);
    if (v > 0.62) f = mix(f, x < ridge ? vec3(1.0) : c2, 0.45);
    f = mix(f, hue(lit + s * 0.004 + t * 0.06), 0.22);
    float tw = pow(0.5 + 0.5 * sin(t * (1.1 + lit) + lit * 40.0), 7.0); f = mix(f, vec3(1.0), tw * 0.85);
    o = over(o, c1 * 0.45, smoothstep(-0.75, -0.35, hf - abs(x)) * step(0.0, y) * step(v, 1.04) * 0.9);
    o = over(o, f, in_);
    o = over(o, vec3(1.0), in_ * smoothstep(0.35, 0.10, abs(x - ridge)) * 0.75);
  }
  return o;
}
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0);
  WHP float s = round_(p, h); WHP float per = 4.0 * (h.x + h.y);
  o = over(o, c2, exp(-max(d, 0.0) * 0.22) * step(0.0, d) * 0.55);
  if (d < 0.0) { o = over(o, c2, smoothstep(12.0, 0.0, -d) * 0.34); }
  if (d > -3.4 && d < 12.0) { o = row(o, s, d, per, 34.0, 8.5, 0.0); o = row(o, s, d, per, 46.0, 3.6, 40.0); }
  for (int j = 0; j < 5; j++) { WHP float i = float(j); WHP float ph = fract(t * 0.33 + i * 0.2);
    WHP vec2 c = vec2((h1(i + 2.0) * 2.0 - 1.0) * h.x, (h1(i + 6.0) > 0.5 ? 1.0 : -1.0) * (h.y + 2.0)); WHP vec2 r = abs(p - c);
    o = over(o, vec3(1.0), exp(-(r.x * r.y) * 4.0) * smoothstep(6.0, 0.0, max(r.x, r.y)) * smoothstep(0.0, 0.12, ph) * smoothstep(0.34, 0.12, ph)); }
  return o;
}
]]
-- Dynamax: storm cloud boiling off the frame, red-violet, lightning inside it
S.dynamax = [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0);
  WHP float s = round_(p, h);
  float beat = 0.5 + 0.5 * sin(t * 2.2);
  WHP float n = fbm(vec2(p.x * 0.10 + sin(t * 0.5) * 1.0, p.y * 0.13 + t * 0.75)); WHP float n2 = fbm(vec2(p.x * 0.17 - t * 0.35, p.y * 0.19 + t * 1.05) + 11.0);
  WHP float reach = 4.6 + 8.0 * (n - 0.28) + beat * 1.1;
  float cl = smoothstep(reach, reach - 2.4, d) * step(-1.8, d);
  vec3 c = mix(vec3(0.34, 0.02, 0.20), vec3(0.95, 0.08, 0.36), smoothstep(0.30, 0.66, n2)); c = mix(c, vec3(1.0, 0.55, 0.72), smoothstep(0.62, 0.80, n2));
  o = over(o, vec3(0.95, 0.05, 0.35), exp(-max(d, 0.0) * 0.22) * step(0.0, d) * 0.45);
  o = over(o, c, cl * 0.95);
  o = over(o, vec3(1.0, 0.62, 0.76), smoothstep(0.9, 0.0, abs(d - reach + 1.3)) * step(0.0, d) * 0.55);
  if (d < 0.0) o = over(o, vec3(0.90, 0.04, 0.34), smoothstep(13.0, 0.0, -d) * (0.30 + 0.25 * beat));
  o = over(o, vec3(1.0, 0.20, 0.46), smoothstep(2.2, 1.5, abs(d + 0.4)));
  WHP float tick = floor(t * 9.0);
  WHP float head = h1(floor(t * 1.8)) * 4.0 * (h.x + h.y);
  float on = smoothstep(26.0, 12.0, abs(s - head)) * step(0.4, h1(tick));
  WHP float l = abs(d - 3.0 - (noise(vec2(s * 0.5, tick)) - 0.5) * 7.0);
  o = over(o, vec3(1.0, 0.92, 0.96), smoothstep(0.9, 0.25, l) * on);
  return o;
}
]]
-- Z-Power: rays off the frame, gold, the type's colour burning along it
S.zpower = [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0);
  WHP float s = round_(p, h); WHP float per = 4.0 * (h.x + h.y);
  WHP float a = 0.0;
  for (int j = 0; j < 2; j++) { WHP float i = float(j); WHP float w = per / (28.0 + 18.0 * i); WHP float q = s / w + t * (0.7 - 1.5 * i); WHP float id = mod(floor(q), 28.0 + 18.0 * i);
    WHP float len = (4.0 + 8.0 * h1(id + i * 50.0)) * (0.6 + 0.4 * sin(t * 6.0 + id * 3.0)); float f = (1.0 - abs(fract(q) - 0.5) * 2.0);
    a = max(a, smoothstep(d / len, d / len + 0.35, f) * step(0.0, d) * step(d, len)); }
  o = over(o, c1, exp(-max(d, 0.0) * 0.26) * step(0.0, d) * 0.60);
  o = over(o, mix(vec3(1.0, 0.95, 0.70), c2, clamp(d / 7.0, 0.0, 1.0)), a * 0.95);
  o = over(o, vec3(0.62, 0.36, 0.02), smoothstep(2.6, 2.0, abs(d + 0.2)));
  o = over(o, mix(vec3(1.0, 0.76, 0.16), vec3(1.0, 0.97, 0.72), 0.5 + 0.5 * sin(s * 0.09 - t * 4.0)), smoothstep(1.9, 1.3, abs(d + 0.2)));
  if (d < 0.0) o = over(o, c2, smoothstep(10.0, 0.0, -d) * 0.30);
  return o;
}
]]
-- a hit, `u` 0..1 of its way, at `at` (from the box's middle): a burst of its type's own
local function hit(body) return [[
vec4 fx(WHP vec2 p0, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0); WHP vec2 p = (p0 - at) / big; WHP float r = length(p); WHP float an = atan(p.y, p.x); float f = 1.0 - u; WHP float go = 1.0 - (1.0 - u) * (1.0 - u) * (1.0 - u);
  if (d < 0.0) o = over(o, c1, f * f * 0.62 * min(big, 1.2));
  o = over(o, vec3(1.0), smoothstep(9.0 * f + 0.1, 0.0, r) * f);
]] .. body .. [[
  return o;
}
]] end
S.hit_fire = hit([[
  for (int j = 0; j < 16; j++) { WHP float i = float(j); WHP float a = h1(i) * 6.2832; WHP float sp = 8.0 + 20.0 * h1(i + 4.0); WHP vec2 c = vec2(cos(a), sin(a) * 0.75) * sp * go - vec2(0.0, 9.0 * u * u);
    WHP float R = (2.2 + 2.8 * h1(i + 9.0)) * f; WHP float l = length(p - c) + (noise(p * 0.7 + i) - 0.5) * 1.6;
    o = over(o, vec3(0.88, 0.15, 0.04), smoothstep(R + 0.5, R - 0.2, l)); o = over(o, vec3(1.0, 0.55, 0.08), smoothstep(R * 0.72, R * 0.5, l)); o = over(o, vec3(1.0, 0.93, 0.55), smoothstep(R * 0.42, R * 0.2, l)); }
]])
S.hit_water = hit([[
  WHP float R0 = 20.0 * go; WHP float cr = R0 * (0.95 + 0.05 * sin(an * 7.0 + 1.0) + 0.05 * sin(an * 3.0)); 
  o = over(o, c1, smoothstep(3.4 * f, 2.2 * f, abs(r - cr)) * step(0.02, f)); o = over(o, vec3(0.90, 0.98, 1.0), smoothstep(1.3 * f, 0.5 * f, abs(r - cr + 0.6)) * step(0.02, f));
  for (int j = 0; j < 14; j++) { WHP float i = float(j); WHP float a = -3.1416 * (0.05 + 0.9 * h1(i)); WHP float sp = 16.0 + 18.0 * h1(i + 4.0); WHP vec2 c = vec2(cos(a), sin(a)) * sp * go + vec2(0.0, 22.0 * u * u);
    WHP float R = (1.0 + 1.7 * h1(i + 9.0)) * (1.0 - u * 0.5); WHP float l = length(p - c);
    o = over(o, c1 * 0.8, smoothstep(R + 0.5, R, l) * smoothstep(1.0, 0.7, u)); o = over(o, c2, smoothstep(R * 0.75, R * 0.5, l) * smoothstep(1.0, 0.7, u)); o = over(o, vec3(1.0), smoothstep(R * 0.45, R * 0.2, length(p - c + R * 0.3)) * smoothstep(1.0, 0.7, u)); }
]])
S.hit_electric = hit([[
  WHP float tick = floor(u * 9.0);
  for (int j = 0; j < 7; j++) { WHP float i = float(j); WHP float a = (i + h1(i + tick)) / 7.0 * 6.2832; WHP vec2 e = vec2(cos(a), sin(a) * 0.8); WHP vec2 q = vec2(dot(p, e), dot(p, vec2(-e.y, e.x)));
    WHP float n = (noise(vec2(q.x * 0.35, i * 5.0 + tick)) - 0.5) * 9.0 * clamp(q.x / 8.0, 0.0, 1.0); WHP float len = 26.0 * (0.5 + 0.5 * h1(i + tick * 2.0)) * go;
    float on = step(0.0, q.x) * smoothstep(len, len - 3.0, q.x) * smoothstep(1.0, 0.6, u); WHP float l = abs(q.y - n);
    o = over(o, c1, smoothstep(2.0, 0.4, l) * on * 0.8); o = over(o, vec3(1.0, 1.0, 0.86), smoothstep(0.8, 0.3, l) * on); }
]])
S.hit_shards = hit([[
  for (int j = 0; j < 15; j++) { WHP float i = float(j); WHP float a = h1(i) * 6.2832; WHP float sp = 11.0 + 20.0 * h1(i + 4.0); WHP vec2 c = vec2(cos(a), sin(a) * 0.8) * sp * go + vec2(0.0, 11.0 * u * u);
    WHP float w = a + u * 7.0 * (h1(i + 2.0) - 0.5); WHP vec2 q = p - c; q = vec2(q.x * cos(w) + q.y * sin(w), -q.x * sin(w) + q.y * cos(w)); WHP float R = (1.8 + 3.0 * h1(i + 9.0)) * (1.0 - u * 0.45);
    WHP float l = abs(q.x) * 0.62 + abs(q.y) * 1.5; float v = smoothstep(1.0, 0.72, u);
    o = over(o, c1 * 0.55, smoothstep(R + 0.6, R + 0.1, l) * v); o = over(o, q.y < 0.0 ? mix(c2, vec3(1.0), 0.5) : c1, smoothstep(R, R - 0.4, l) * v); }
]])
S.hit_leaf = hit([[
  for (int j = 0; j < 13; j++) { WHP float i = float(j); WHP float a = h1(i) * 6.2832 + u * 1.6; WHP float sp = 10.0 + 20.0 * h1(i + 4.0); WHP vec2 c = vec2(cos(a), sin(a) * 0.8) * sp * go;
    WHP float w = a + 1.2 + u * 6.0; WHP vec2 q = p - c; q = vec2(q.x * cos(w) + q.y * sin(w), -q.x * sin(w) + q.y * cos(w)); WHP float R = (2.4 + 2.6 * h1(i + 9.0)) * (1.0 - u * 0.4); float v = smoothstep(1.0, 0.72, u);
    WHP float l = abs(q.y) - R * 0.42 * (1.0 - (q.x / R) * (q.x / R)) ; float in_ = step(abs(q.x), R);
    o = over(o, c1 * 0.5, smoothstep(0.6, 0.1, l) * in_ * v); o = over(o, q.y < 0.0 ? c2 : c1, smoothstep(0.1, -0.3, l) * in_ * v); o = over(o, mix(c2, vec3(1.0), 0.5), smoothstep(0.35, 0.1, abs(q.y)) * step(abs(q.x), R * 0.8) * v); }
]])
S.hit_star = hit([[
  WHP float sp = 0.62 + 0.38 * abs(fract(an / 6.2832 * 9.0 + 0.1) - 0.5) * 2.0; WHP float R = 22.0 * go * sp * sp;
  float v = smoothstep(1.0, 0.45, u); o = over(o, c1, smoothstep(R + 0.6, R - 0.2, r) * v); o = over(o, c2, smoothstep(R * 0.76, R * 0.70, r) * v); o = over(o, vec3(1.0, 0.99, 0.93), smoothstep(R * 0.5, R * 0.44, r) * v);
  for (int j = 0; j < 9; j++) { WHP float i = float(j); WHP float a = (i + 0.5 * h1(i)) / 9.0 * 6.2832; WHP vec2 e = vec2(cos(a), sin(a) * 0.85); WHP float q = dot(p, e); WHP float l = abs(dot(p, vec2(-e.y, e.x)));
    o = over(o, vec3(1.0), smoothstep(0.8, 0.2, l) * step(16.0 + 14.0 * go, q + 9.0) * step(q, 16.0 + 14.0 * go) * f); }
]])
-- HP coming back: light climbing the box, small crosses rising
S.heal = [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0); float f = sin(3.14159 * clamp(u, 0.0, 1.0));
  o = over(o, vec3(0.30, 0.95, 0.50), exp(-max(d, 0.0) * 0.40) * step(0.0, d) * 0.55 * f);
  if (d < 0.0) o = over(o, vec3(0.42, 1.0, 0.60), exp(-abs(p.y - h.y + u * h.y * 2.6) * 0.20) * 0.55 * f);
  for (int j = 0; j < 9; j++) { WHP float i = float(j); WHP float life = clamp(u * 1.5 - h1(i) * 0.5, 0.0, 1.0);
    WHP vec2 r = abs(p - vec2((h1(i + 5.0) * 2.0 - 1.0) * h.x, h.y - life * (h.y * 2.0 + 8.0))); WHP float s = (1.1 + 1.0 * h1(i + 8.0)) * big;
    WHP float l = min(max(r.x - s, r.y - s * 0.34), max(r.y - s, r.x - s * 0.34)); float a = sin(3.14159 * life);
    o = over(o, vec3(0.05, 0.42, 0.20), smoothstep(0.7, 0.3, l) * a * 0.7); o = over(o, vec3(0.80, 1.0, 0.86), smoothstep(0.25, -0.05, l) * a); }
  return o;
}
]]
-- a level gained: gold breaking over it
S.level = [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0); float f = 1.0 - u; WHP float s = round_(p, h);
  o = over(o, vec3(1.0, 0.82, 0.24), exp(-max(d, 0.0) * 0.26) * step(0.0, d) * f * 0.85);
  if (d < 0.0) o = over(o, vec3(1.0, 0.88, 0.42), f * f * 0.75);
  WHP float n = fract(s * 0.075); WHP float len = 11.0 * (0.4 + 0.6 * h1(floor(s * 0.075))) * (0.3 + u);
  o = over(o, vec3(1.0, 0.96, 0.72), smoothstep(d / len, d / len + 0.3, 1.0 - abs(n - 0.5) * 2.0) * step(0.0, d) * step(d, len) * f);
  return o;
}
]]
S.hit_ring = hit([[
  for (int j = 0; j < 3; j++) { WHP float i = float(j); WHP float g = clamp(u * 1.5 - i * 0.22, 0.0, 1.0); WHP float R = 28.0 * (1.0 - (1.0 - g) * (1.0 - g)); WHP float wob = sin(an * 5.0 + t * 7.0 + i * 2.0) * 1.3; WHP float w = 3.2 * (1.0 - g);
    float l = abs(r - R - wob); o = over(o, c1, smoothstep(w + 0.6, w * 0.6, l) * step(0.01, g) * (1.0 - g)); o = over(o, c2, smoothstep(w * 0.5, w * 0.1, l) * step(0.01, g) * (1.0 - g)); }
]])
-- a condition gone, `u` 0..1 (its own scene drawn under this, going): the ice cracks and flies, the fire goes out in
-- smoke, the Zs pop, anything else is rinsed off ; sparkles at the end of each
local GLINT = [[
vec4 glints(vec4 o, WHP vec2 p, WHP vec2 h, vec3 c, float from) {
  for (int j = 0; j < 7; j++) { WHP float i = float(j); WHP float v = clamp((u - from - 0.07 * i * (1.0 - from)) / 0.36, 0.0, 1.0);
    WHP vec2 at_ = vec2((h1(i + 21.0) * 2.0 - 1.0) * h.x * 0.94, (mod(i, 2.0) < 0.5 ? -1.0 : 1.0) * h.y * (0.55 + 0.6 * h1(i + 25.0)));
    WHP vec2 r = abs(p - at_); WHP float s = (2.6 + 3.2 * h1(i + 29.0)) * sin(3.14159 * v) + 0.001; WHP float l = sqrt(r.x / s) + sqrt(r.y / s);
    float on = step(0.001, v) * step(v, 0.999);
    o = over(o, c, smoothstep(1.35, 0.95, l) * 0.8 * on); o = over(o, vec3(1.0), smoothstep(0.95, 0.70, l) * on); }
  return o;
}
]]
S.cure_freeze = GLINT .. [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0); vec3 ice = vec3(0.62, 0.88, 1.0); vec3 deep = vec3(0.20, 0.56, 0.88);
  WHP float v = clamp((u - 0.18) / 0.82, 0.0, 1.0);
  if (d < 1.5 && u < 0.18) {
    WHP vec2 g = p * 0.085; WHP vec2 gi = floor(g); WHP float m = 9.0; WHP float m2 = 9.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
      WHP vec2 c = gi + vec2(float(x), float(y)); WHP vec2 r = c + vec2(hash(c), hash(c + 7.7)) - g; WHP float l = length(r);
      if (l < m) { m2 = m; m = l; } else if (l < m2) m2 = l; }
    float on = smoothstep(-h.x, h.x, mix(-h.x, h.x * 3.0, u / 0.18) - abs(p.x));
    o = over(o, deep, smoothstep(0.16, 0.08, m2 - m) * on * 0.8); o = over(o, vec3(1.0), smoothstep(0.08, 0.02, m2 - m) * on);
  }
  if (u >= 0.18) {
    if (d < 0.0) o = over(o, vec3(0.9, 0.97, 1.0), 0.8 * exp(-v * 9.0));
    for (int j = 0; j < 18; j++) { WHP float i = float(j); WHP float sy = mod(i, 2.0) < 0.5 ? -1.0 : 1.0;
      WHP vec2 a = vec2(((floor(i * 0.5) + 0.2 + 0.6 * h1(i)) / 9.0 * 2.0 - 1.0) * h.x, sy * h.y);
      WHP vec2 c = a + vec2(a.x * 0.22 + (h1(i + 3.0) - 0.5) * 14.0, sy * 5.0 - 9.0 * h1(i + 5.0)) * (1.0 - (1.0 - v) * (1.0 - v)) + vec2(0.0, 24.0 * v * v);
      WHP float an = h1(i + 7.0) * 6.28 + v * (h1(i + 9.0) - 0.5) * 11.0; WHP vec2 q = p - c; q = vec2(q.x * cos(an) + q.y * sin(an), q.y * cos(an) - q.x * sin(an)); q.x *= 0.55 + 0.6 * h1(i + 11.0);
      WHP float s = (1.0 + 1.5 * h1(i + 13.0)) * (1.0 - 0.45 * v);
      WHP float l = max(max(q.y, -0.5 * q.y + 0.866 * q.x), -0.5 * q.y - 0.866 * q.x) - s; float al = smoothstep(1.0, 0.62, v);
      o = over(o, deep, smoothstep(0.75, 0.35, l) * al); o = over(o, mix(ice, vec3(1.0), step(0.0, q.x) * 0.75), smoothstep(0.2, -0.15, l) * al); }
  }
  return glints(o, p, h, ice, 0.45);
}
]]
S.cure_burn = GLINT .. [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0); float f = clamp(1.0 - u * 2.4, 0.0, 1.0);
  o = over(o, vec3(1.0, 0.36, 0.05), exp(-d * d * 0.16) * 0.7 * f * f);
  if (d < 0.0) o = over(o, vec3(0.30, 0.30, 0.36), 0.35 * sin(3.14159 * clamp(u * 1.7, 0.0, 1.0)));
  for (int j = 0; j < 13; j++) { WHP float i = float(j); WHP float v = clamp((u - 0.02 - 0.22 * h1(i + 2.0)) / 0.70, 0.0, 1.0); WHP float go = 1.0 - (1.0 - v) * (1.0 - v);
    WHP vec2 c = vec2(((i + 0.5) / 13.0 * 2.0 - 1.0) * h.x * 0.94 + sin(v * 4.0 + i) * 2.2, -h.y + 1.0 - go * (7.0 + 9.0 * h1(i + 4.0)));
    WHP float r = (2.0 + 3.6 * go) * (0.7 + 0.6 * h1(i + 6.0)); WHP float l = length(p - c) - r + (noise(p * 0.34 + vec2(i * 5.0, -t * 1.2)) - 0.5) * 1.7;
    float a = smoothstep(0.0, 0.10, v) * smoothstep(1.0, 0.40, v);
    o = over(o, vec3(0.42, 0.43, 0.50), smoothstep(1.2, -2.2, l) * a * 0.62); o = over(o, vec3(0.86, 0.87, 0.92), smoothstep(0.2, -4.0, l + (p.y - c.y) * 0.45) * a * 0.75); }
  return glints(o, p, h, vec3(1.0, 0.72, 0.30), 0.40);
}
]]
S.cure_sleep = GLINT .. [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0); vec3 day = vec3(1.0, 0.93, 0.62);
  WHP float x = mix(-h.x - 20.0, h.x + 20.0, clamp(u * 1.7, 0.0, 1.0));
  if (d < 0.0) { o = over(o, vec3(0.20, 0.22, 0.58), 0.45 * smoothstep(x - 6.0, x + 14.0, p.x) * clamp(1.0 - u * 1.3, 0.0, 1.0)); o = over(o, day, exp(-abs(p.x - x + p.y * 0.4) * 0.11) * 0.85); }
  o = over(o, day, exp(-abs(d) * 0.55) * exp(-abs(p.x - x) * 0.06) * 0.8);
  for (int j = 0; j < 3; j++) { WHP float i = float(j); WHP float v = clamp((u - 0.04 - i * 0.11) / 0.30, 0.0, 1.0); WHP float go = 1.0 - (1.0 - v) * (1.0 - v);
    WHP vec2 q = p - vec2(h.x - 33.0 - i * 7.5, -h.y - 2.2 - i * 2.4); WHP float r = length(q); WHP float R = 1.6 + (4.0 + i) * go; float a = (1.0 - v) * step(0.001, v);
    WHP float n = abs(fract(atan(q.y, q.x) / 6.28318 * 7.0 + i * 0.3) - 0.5);
    WHP float l = max(abs(r - R) - 1.3 * (1.0 - 0.6 * v), (0.22 - n) * r * 0.9);
    o = over(o, vec3(0.16, 0.16, 0.45), smoothstep(1.0, 0.4, l) * a); o = over(o, vec3(0.90, 0.93, 1.0), smoothstep(0.3, -0.1, l) * a); }
  return glints(o, p, h, day, 0.35);
}
]]
-- (c1 the condition's colour, c2 its lighter one: it runs off from the top, a bright line over what's left)
S.cure_clear = GLINT .. [[
vec4 fx(WHP vec2 p, WHP vec2 h, WHP float d) {
  vec4 o = vec4(0.0); WHP float y = mix(-h.y - 4.0, h.y + 8.0, clamp(u * 1.9, 0.0, 1.0)) + 1.6 * sin(p.x * 0.12 + u * 9.0); float left = smoothstep(y - 0.4, y + 0.6, p.y); float f = clamp(1.0 - u * 1.2, 0.0, 1.0);
  if (d < 0.0) { o = over(o, c1, 0.55 * left * f); o = over(o, vec3(1.0), exp(-max(y - p.y, 0.0) * 0.30) * step(p.y, y) * 0.75); }
  o = over(o, c1, smoothstep(2.2, 1.4, abs(d)) * left * f); o = over(o, c2, smoothstep(1.4, 0.3, abs(p.y - y)) * step(d, 1.0));
  for (int j = 0; j < 10; j++) { WHP float i = float(j); WHP float v = clamp((u - 0.36 - 0.12 * h1(i)) / 0.46, 0.0, 1.0);
    WHP float l = length(p - vec2(((i + 0.5) / 10.0 * 2.0 - 1.0) * h.x * 0.92 + h1(i + 3.0) * 4.0, h.y + 1.0 + v * 7.0 + v * v * 12.0)) - (1.0 + 1.1 * h1(i + 6.0)) * (1.0 - 0.6 * v); float a = step(0.001, v) * (1.0 - v);
    o = over(o, c1 * 0.7, smoothstep(0.8, 0.3, l) * a); o = over(o, c2, smoothstep(0.2, -0.3, l) * a); }
  return glints(o, p, h, c2, 0.30);
}
]]
return { names = S, src = function(n, form)
  local head = (form and "#define " .. form:upper() .. " 1\n" or "") .. HEAD
  if n == "hp" then return head .. HP end
  return head .. S[n] .. FOOT
end }
