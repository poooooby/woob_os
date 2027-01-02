-- The drawing kit: what a full-window touch screen needs, drawn in "units" on a page laid out for
-- the window (landscape: a page `height` units tall; portrait: `portraitWidth` wide), scaled to
-- its safe area. Lifted from WoobleDex's vending machine screen.
--
-- GARBAGE: the screens draw every frame, so nothing here makes a table or a closure per call once
-- warm: rectangles come from a pool (K.R, valid until the next frame), hit records too, derived
-- colours are memoised (K.mix / light / dark / fade return the same table for the same inputs) and
-- gradient meshes are kept by those colour tables' identity and their size. Callers keep to the
-- same rules: colour constants made once, no table literals in a draw.
--
--   K = Kit(deps)        deps: safeArea() -> x, y, w, h (window pixels) or nil ; fallback(font, px)
--                        (more glyphs under a font: the engine's kana / CJK face) or nil
--   K.frame(G, vp, page, now) -> pw, ph, portrait   starts a frame: the window from the render.hud
--         viewport (vp.width / height), the page in units, K.sc / K.ox / K.oy set, pools emptied
--         page = { height, minWidth, maxWidth, portraitWidth, portraitHeight, portraitAspect }
--   K.R(x, y, w, h) ; K.X(u) ; K.Y(u) ; K.col(c, a) ; K.box(mode, b, rad) ; K.grad(b, rad, top, foot, a)
--   K.gradient(G, x, y, w, h, rad, top, foot, a) (window pixels) ; K.shadow(b, rad, lift, a)
--   K.glow(cx, cy, rx, ry, c, a) ; K.ring(b, rad, c, a, w) ; K.addHit(b, kind, arg, clip) ; K.hits (this frame's, last on top)
--   K.font(px) ; K.width(s, size) ; K.text(s, x, y, size, c, align, w, a) ; K.label(...) (shadowed)
--   K.fit(s, size, w) ; K.scissor(b | nil) ; K.pulse() ; K.textCache(make) ; K.inside(rect, x, y)
--   K.mix / light / dark / fade ; K.WHITE / BLACK
--   K.sprite(name, cx, cy, size, turn, c, a) -> false without the atlas (assets/ui_atlas.png) ;
--   K.ballMark(cx, cy, r, turn, c, a): a Poké Ball's outline, the atlas's or drawn
--   K.haveMark(cx, cy, r, a): a small red and white one, the same in every theme (yours already)
--   K.drawLogo(cx, cy, size, accent, a, soft) (window pixels: the W)
--   K.hints(list, box, keyInk, center, wordColor, keyFill) (wordColor nil: white, shadowed)
--   K.toast(state, clock, area, badColor, goodColor) ; K.repeater(start, every) -> fn(input, key, held)
--   the windows' look (macOS / iOS): K.UI (the system colours: label, secondary, tertiary, separator,
--   grouped, card, sidebar, fill, accent, red, green, ...) ; K.bold(text args) ; K.hairline(x, y, w) /
--   K.vline(x, y, h) ; K.chevron(cx, cy, s, c, dir) ; K.card(b, rad) ; K.selection(b, focused, rad, c) ; K.chosen(b, rad, c, here, kind) -> ink | nil ;
--   K.focusRing(b, rad, a) ; K.button(b, label, "accent" | "danger" | "gray" | "tinted", focused, size) ;
--   K.segmented(x, y, w, h, sel, kind, arg1, words1, arg2, words2 [, arg3, words3]) ; K.dim(b) ;
--   K.sheet(b, rad) ; K.scrollbar(x, y, h, top, visible, total)

return function(deps)
  deps = deps or {}
  local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil
  local K = {}

  local WHITE, BLACK = { 255, 255, 255 }, { 0, 0, 0 }
  K.WHITE, K.BLACK = WHITE, BLACK
  K.safeArea = deps.safeArea

  -- ------- colours: { r, g, b [, a] }, r g b 0..255, a 0..1

  -- derived colours are made once and kept (by their parents and the amount, in 64ths): the same
  -- table every frame, so the meshes can be kept by them. Bounded: past 4000 the store starts over.
  local mixed, mixedCount = {}, 0
  -- (the accent: a colour made from the system blue -- the blue itself, or a mix / fade of it -- is remembered
  -- with what it was made of, so it can be made again from the accent in force: K.accent below)
  local accSrc = setmetatable({}, { __mode = "k" })
  local function isBlue(c) return c[1] == 10 and c[2] == 132 and c[3] == 255 end
  local function memo(a, b, t)
    t = floor(t * 64 + 0.5)
    local byB = mixed[a]
    if not byB then
      byB = {}
      mixed[a] = byB
    end
    local byT = byB[b]
    if not byT then
      byT = {}
      byB[b] = byT
    end
    return byT, t
  end
  local function mix(a, b, t)
    local cache, k = memo(a, b, t)
    local c = cache[k]
    if not c then
      if mixedCount > 4000 then
        mixed, mixedCount = {}, 0
        cache, k = memo(a, b, t)
      end
      t = k / 64
      c = { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t,
            (a[4] or 1) + ((b[4] or 1) - (a[4] or 1)) * t }
      cache[k] = c
      mixedCount = mixedCount + 1
      if isBlue(a) or isBlue(b) or accSrc[a] or accSrc[b] then accSrc[c] = { a, b, t } end
    end
    return c
  end
  local function light(c, t) return mix(c, WHITE, t) end
  local function dark(c, t) return mix(c, BLACK, t) end
  local FADE = {}
  local function fade(c, a)
    local cache, k = memo(c, FADE, a)
    local f = cache[k]
    if not f then
      f = { c[1], c[2], c[3], k / 64 }
      cache[k] = f
      mixedCount = mixedCount + 1
      if accSrc[c] then accSrc[f] = { c, FADE, k / 64 } end
    end
    return f
  end
  K.mix, K.light, K.dark, K.fade = mix, light, dark, fade

  -- ------- the theme: Light (the colours as given), Dark or OLED. Every colour through the kit is seen to
  -- here, each table once per theme (kept, by the table: the same table every frame, so the meshes keep):
  --   a fill (K.col, K.box's colour, gradients): a light grey or white, or a pale tint, goes dark
  --     (white, the cards, to an elevated grey; the window's grounds, near white, to the darkest; OLED
  --     those black), its hue kept; a strong colour, a dark one (shadows, dims) and a faint white (a
  --     highlight, alpha 0.35 and under) stay
  --   ink (texts, rings, rules, chevrons): a dark one goes light (the words to near white, the greys to
  --     mid greys); a strong but deep one (the Mart's gold prices) a lighter shade of itself; a light one,
  --     or a bright strong colour, stays
  -- K.themeHold(true / false): the colours as given while held (a scene with a look of its own: the
  -- Pokémon Center, the market stalls, a dark window); the count starts over each frame
  --
  -- Retro and Retro Dark (themes 3 and 4) are a style too, after the GBA games' own menus: square corners on
  -- whole pixels, flat fills, hard lines and shadows, opaque panels, a striped backdrop (each primitive below has
  -- its retro form, under `retroOn`). Their colours: Retro warms the light neutrals to cream and leaves ink alone;
  -- Retro Dark is the dark mapping pulled to navy. K.styleHold(true / false): the glass style while held (the
  -- Pokémon Center, the wallpaper, the market stalls' scene); K.themeHold alone keeps a scene's
  -- colours and still squares its shapes. Both counts start over each frame.
  --
  -- HeartGold, SoulSilver, Black and White (5 to 8) are styles too, after the DS games' menus: K.shape() -> "johto"
  -- (curves: round frames with a white line inside, a gloss cut on a curve, sheets of one colour laid over each other
  -- behind) or "unova" (angles: corners cut off, rows with pointed ends, fine lit frames, a grid behind), nil in every
  -- other theme and while K.styleHold is on. Their panels and keys are src/look.lua's; `box` cuts its corners in
  -- "unova"; the grounds are src/ground_shaders.lua's. HeartGold and White are light, SoulSilver and Black dark.
  local themeN, themeName, hold = 0, "light", 0
  -- (a dark tone: Dark, OLED, Retro Dark; a retro theme; the retro style in force; its palette)
  local darkN, retroTheme, retroOn, sHold = false, false, false, 0
  -- (per theme: the light end's elevated grey, the grounds' grey, the mid greys' end; Retro Dark's neutrals' hue
  -- and saturation)
  local TONE = { [1] = { e = 0.215, b = 0.145, m = 0.42 }, [2] = { e = 0.105, b = 0.0, m = 0.36 },
                 [4] = { e = 0.24, b = 0.15, m = 0.44, h = 0.625, s = 0.32 },
                 [6] = { e = 0.27, b = 0.17, m = 0.46, h = 0.615, s = 0.28 },
                 [7] = { e = 0.155, b = 0.075, m = 0.40, h = 0.63, s = 0.13 } }
  -- (Retro's neutrals times this: cream)
  local CREAM = { 0.98, 0.965, 0.9 }
  -- (HeartGold's: ivory)
  local IVORY = { 1, 0.985, 0.945 }
  -- the themes whose ink is as given: the light ones
  local PALE = { [0] = true, [3] = true, [5] = true, [8] = true }
  local SHAPES = { [5] = "johto", [6] = "johto", [7] = "unova", [8] = "unova" }
  -- the retro palette, per theme (final colours: drawn as they are). panel / panelHi (raised) / panelLo (sunk),
  -- line (a frame's outer line) / lineHi (its inner one) / lineLo (a soft rule round a card), stripes (the
  -- backdrop's, alpha), shade (a hard shadow's alpha); paneShadow: a shadow under every pane, not only what floats
  local RP = {
    [3] = { panel = { 250, 246, 230 }, panelHi = { 255, 253, 244 }, panelLo = { 232, 227, 208 },
            line = { 56, 64, 88 }, lineHi = { 152, 166, 204 }, lineLo = { 178, 172, 150 }, stripes = 0.2, shade = 0.3,
            paneShadow = false },
    [4] = { panel = { 36, 44, 70 }, panelHi = { 48, 58, 92 }, panelLo = { 24, 30, 48 },
            line = { 8, 10, 20 }, lineHi = { 92, 108, 160 }, lineLo = { 70, 82, 122 }, stripes = 0.12, shade = 0.45,
            paneShadow = false },
  }
  K.RP = RP
  local P = RP[3]
  local toneFill, toneInk = {}, {}
  for i = 1, 8 do
    toneFill[i], toneInk[i] = {}, {}
    setmetatable(toneFill[i], { __mode = "k" })
    setmetatable(toneInk[i], { __mode = "k" })
  end
  local function hsl(r, g, b)
    local mx, mn = math.max(r, g, b), math.min(r, g, b)
    local l = (mx + mn) / 2
    if mx == mn then return 0, 0, l end
    local d = mx - mn
    local s = l > 0.5 and d / (2 - mx - mn) or d / (mx + mn)
    local h
    if mx == r then h = (g - b) / d + (g < b and 6 or 0) elseif mx == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
    return h / 6, s, l
  end
  local function hue(p, q, t)
    if t < 0 then t = t + 1 elseif t > 1 then t = t - 1 end
    if t < 1 / 6 then return p + (q - p) * 6 * t end
    if t < 1 / 2 then return q end
    if t < 2 / 3 then return p + (q - p) * (2 / 3 - t) * 6 end
    return p
  end
  local function fromHsl(h, s, l, a)
    if s == 0 then return { l * 255, l * 255, l * 255, a } end
    local q = l < 0.5 and l * (1 + s) or l + s - l * s
    local p = 2 * l - q
    return { hue(p, q, h + 1 / 3) * 255, hue(p, q, h) * 255, hue(p, q, h - 1 / 3) * 255, a }
  end
  local function fillOf(c)
    local kept = toneFill[themeN][c]
    if kept then return kept end
    local a = c[4] or 1
    local h, s, l = hsl(c[1] / 255, c[2] / 255, c[3] / 255)
    local out = c
    -- (a neutral by its chroma: a pale grey's HSL saturation runs high)
    local grey = (math.max(c[1], c[2], c[3]) - math.min(c[1], c[2], c[3])) < 16
    if themeN == 3 or themeN == 5 then
      local CREAM = themeN == 5 and IVORY or CREAM
      -- (Retro: the light neutrals -- white, the cards, the grounds -- warmed to cream; everything else as given)
      if grey and l >= 0.55 and not (a <= 0.35 and l > 0.85) then
        out = { c[1] * CREAM[1], c[2] * CREAM[2], c[3] * CREAM[3], c[4] }
      end
    elseif l >= 0.55 and not (a <= 0.35 and l > 0.85) and not (s > 0.5 and l < 0.8) then
      local T = TONE[themeN]
      local nl
      if l >= 0.985 then nl = T.e
      elseif l >= 0.95 then nl = T.b + (l - 0.95) / 0.035 * (T.e - T.b)
      else nl = T.b + (0.95 - l) / 0.4 * (T.m - T.b) end
      -- (Retro Dark: the neutrals navy)
      if T.h and grey then out = fromHsl(T.h, T.s, nl, c[4])
      else out = fromHsl(h, s * 0.8, nl, c[4]) end
    end
    toneFill[themeN][c] = out
    return out
  end
  local INK_LUM = 0.3
  local function inkOf(c)
    local kept = toneInk[themeN][c]
    if kept then return kept end
    local h, s, l = hsl(c[1] / 255, c[2] / 255, c[3] / 255)
    local out = c
    if l <= 0.5 and not (s > 0.5 and l > 0.3) then out = fromHsl(h, s, math.max(1 - l * 0.85, s <= 0.5 and 0.83 or 0), c[4])
    elseif s > 0.5 and l > 0.3 and l < 0.48 then
      -- (a strong colour too deep to read on the dark: the Mart's gold prices, a deep green: a lighter shade)
      out = fromHsl(h, s, 0.66, c[4])
    elseif s <= 0.5 and l > 0.5 and l < 0.7 then
      -- (a middle grey, the small words': lighter, the dark themes' grounds have colour in them)
      out = fromHsl(h, s, 0.77, c[4])
    end
    -- (a strong colour still too dark to read on the dark by its luminance -- the screen's colour as words: a
    -- blue or an indigo at a lightness that reads on white is ~2.4:1 on black -- lifted until it reads)
    if s > 0.5 then
      local function ch(v)
        v = v / 255
        return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
      end
      local nl = l
      while 0.2126 * ch(out[1]) + 0.7152 * ch(out[2]) + 0.0722 * ch(out[3]) < INK_LUM and nl < 0.9 do
        nl = math.max(nl, 0.5) + 0.02
        out = fromHsl(h, s, nl, c[4])
      end
    end
    toneInk[themeN][c] = out
    return out
  end
  -- ------- the accent: the system blue ({ 10, 132, 255 }: K.UI.accent and each window's own copy of it) is drawn
  -- as the colour in force -- the window's own: K.backdrop sets it from its first colour, a host from its app's
  -- (K.accent) -- so a chosen row, a focus ring, a link, a tab's thumb take the colour of what's on screen. A
  -- colour made from the blue (a mix, a fade) follows. Kept per accent, by the table; the Retro themes keep the
  -- blue; it starts over each frame.
  local accCur, accKept = nil, nil
  local accBy = setmetatable({}, { __mode = "k" })
  local function accOf(c)
    -- (any other colour is itself, nothing kept for it: only the blue's own are)
    if (c[1] ~= 10 or c[2] ~= 132 or c[3] ~= 255) and not accSrc[c] then return c end
    local out = accKept[c]
    if out then return out end
    out = c
    if isBlue(c) then
      out = (c[4] == nil or c[4] >= 1) and accCur or fade(accCur, c[4])
    else
      local src = accSrc[c]
      if src then
        if src[2] == FADE then out = fade(accOf(src[1]), src[3])
        else out = mix(accOf(src[1]), accOf(src[2]), src[3]) end
      end
    end
    accKept[c] = out
    return out
  end
  -- K.accent(c): the accent from here on (c a kept table, strong enough for white words: K.accentOf makes one) ;
  -- nil: the blue again
  function K.accent(c)
    if c and (retroTheme or isBlue(c)) then c = nil end
    if c == accCur then return end
    accCur = c
    if c then
      local kept = accBy[c]
      if not kept then
        kept = setmetatable({}, { __mode = "k" })
        accBy[c] = kept
      end
      accKept = kept
    end
  end
  -- (the accent in force, nil for the blue: a host keeps a window's for the next frame's toolbar)
  function K.accentNow() return accCur end
  -- (what a colour is under the accent in force: for a caller that sets colours itself)
  function K.accented(c) if accCur then return accOf(c) end return c end
  -- K.accentOf(r, g, b) (0..255) -> a kept colour white words read on, in that colour's hue (a yellow turned
  -- amber); nil for a grey. One of 24, by the hue alone: a window's colour easing from one Pokémon's type to
  -- another's passes a few of them, each made once with whatever is drawn in it (nothing made after that:
  -- an accent per shade made garbage for as long as a colour eased)
  local ACC_HUES = 24
  local accHue = {}
  local function lum(v)
    v = v / 255
    return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
  end
  -- (asked every frame by K.backdrop: what a colour gave is kept by the colour in 32nds, so the conversion below
  -- runs once per shade -- LuaJIT can't compile `hsl` ("register coalescing too complex") and every frame's
  -- try at it left garbage)
  local accKey, accKeyN = {}, 0
  local function hueAccent(r, g, b)
    local h, s, l = hsl(r / 255, g / 255, b / 255)
    if s < 0.26 or l <= 0.12 or l >= 0.93 then return false end
    local k = floor(h * ACC_HUES + 0.5) % ACC_HUES
    local c = accHue[k]
    if c then return c end
    h = k / ACC_HUES
    -- (how warm: 1 at yellow, 0 by red and by green. A warm hue is let brighter than the rest -- a yellow or an
    -- orange held to the blue's brightness is a mustard, a brown -- white words still reading on it in the
    -- SemiBold; the yellows a gold)
    local warm = math.max(0, 1 - math.abs(h - 0.14) / 0.2)
    if h > 0.105 and h < 0.2 then h = 0.115 end
    local limit = 0.25 + 0.17 * warm
    l = 0.56
    local t
    for _ = 1, 30 do
      t = fromHsl(h, 0.9, l)
      if 0.2126 * lum(t[1]) + 0.7152 * lum(t[2]) + 0.0722 * lum(t[3]) <= limit then break end
      l = l - 0.01
    end
    c = { floor(t[1] + 0.5), floor(t[2] + 0.5), floor(t[3] + 0.5) }
    accHue[k] = c
    return c
  end
  function K.accentOf(r, g, b)
    local key = floor(r / 8) * 1024 + floor(g / 8) * 32 + floor(b / 8)
    local c = accKey[key]
    if c == nil then
      c = hueAccent(r, g, b)
      if accKeyN > 4096 then accKey, accKeyN = {}, 0 end
      accKey[key], accKeyN = c, accKeyN + 1
    end
    return c or nil
  end
  -- K.accentFrom(r, g, b) (0..1): the accent from a window's colour, which the window eases from one colour to the
  -- next. Each shade on the way isn't asked for its own accent (blue to orange passed violet, pink and red: the
  -- accent stepped through them): where the colour is heading is told from how it moves -- each channel eased at
  -- one rate (K.approach), it travels a straight line, each frame a share 1 - e^(-rate x dt) of the way left; the
  -- rate is found from the last two steps and their frames' lengths (frames aren't all as long: a guess from the
  -- steps alone overshot, yellow to purple by way of blue), and the rest of the way is the step x e^(-k) / (1 -
  -- e^(-k)), k = rate x dt -- and the accent blends from what shows to that one's accent over ACC_BLEND seconds (16
  -- steps, each kept). The guess wobbles near the end (a frame's length varies, each channel snaps home on its
  -- own): a new destination is taken only when asked twice running and well away from the last one's, or once the
  -- colour has stopped. A grey colour, once stopped: the blue. A call after a gap (another window, its first
  -- frame) takes the colour's accent at once.
  local ACC_NONE = { 10, 132, 254 }   -- (the blue as a target to blend to; not the blue itself: that's remapped)
  local ACC_BLEND = 0.3
  local acc = { r = 0, g = 0, b = 0, t = -10, step = 0, dt = 0, rate = nil, a = nil, b2 = nil, shown = nil, t0 = -10,
                tr = 0, tg = 0, tb = 0, want = nil }
  -- (the easing rate that took a step s2 over dt2 after a step s1 over dt1: s2 / s1 = e^(-r dt1) (1 - e^(-r dt2)) /
  -- (1 - e^(-r dt1)), r between 0.5 and 80 a second, by halving)
  local exp = math.exp
  local function accRate(s1, d1, s2, d2)
    local want = s2 / s1
    local lo, hi = 0.5, 80
    for _ = 1, 22 do
      local r = (lo + hi) / 2
      local e1 = exp(-r * d1)
      local got = e1 * (1 - exp(-r * d2)) / (1 - e1)
      if got > want then lo = r else hi = r end
    end
    return (lo + hi) / 2
  end
  local function accTarget(r, g, b, still)
    local c = K.accentOf(r * 255, g * 255, b * 255)
    if c then return c end
    return still and ACC_NONE or nil
  end
  local function accShow(c) K.accent(c ~= ACC_NONE and c or nil) end
  -- K.accentTo(c): the colour (0..255, a kept table) the window is easing its backdrop to, told before K.backdrop
  -- this frame: its accent is the blend's end, no guessing (every window that eases its colour tells it; a guess
  -- is for one that doesn't)
  local goal, goalT = nil, -10
  function K.accentTo(c) goal, goalT = c, K.t or 0 end
  function K.accentFrom(r, g, b)
    local now = K.t or 0
    local A = acc
    local told = goal and goalT == now and goal or nil
    -- (a second backdrop in the same frame, the same colour: the same accent)
    if now == A.t and A.shown and r == A.r and g == A.g and b == A.b then return accShow(A.shown) end
    local dr, dg, db = r - A.r, g - A.g, b - A.b
    local step = math.sqrt(dr * dr + dg * dg + db * db)
    local still = step < 0.0005
    if now - A.t > 0.3 or now < A.t or not A.shown then
      -- (fresh: the colour's own accent at once)
      local c = told and accTarget(told[1] / 255, told[2] / 255, told[3] / 255, true) or accTarget(r, g, b, true)
      A.a, A.b2, A.shown, A.want, A.t0 = c, c, c, nil, -10
      A.tr, A.tg, A.tb = r, g, b
      A.r, A.g, A.b, A.t, A.step, A.dt, A.rate = r, g, b, now, 0, 0, nil
      return accShow(c)
    end
    -- (where it's heading: here when still or just set off; else the rest of the way at the rate the steps show,
    -- the rate's guesses averaged while the colour keeps moving)
    local tr, tg, tb = r, g, b
    local dt = now - A.t
    if not still and A.step > 0 and A.dt > 0 and dt > 0 then
      local rate = accRate(A.step, A.dt, step, dt)
      rate = A.rate and (A.rate + rate) / 2 or rate
      A.rate = rate
      local e = exp(-rate * dt)
      local f = e / (1 - e)
      if f > 60 then f = 60 end
      tr, tg, tb = r + dr * f, g + dg * f, b + db * f
    elseif still then
      A.rate = nil
    end
    if tr < 0 then tr = 0 elseif tr > 1 then tr = 1 end
    if tg < 0 then tg = 0 elseif tg > 1 then tg = 1 end
    if tb < 0 then tb = 0 elseif tb > 1 then tb = 1 end
    local target
    if told then
      -- (told: that colour's accent, at once)
      target = accTarget(told[1] / 255, told[2] / 255, told[3] / 255, true)
      if target ~= A.b2 then
        A.a, A.b2, A.t0, A.want = A.shown, target, now, nil
        A.tr, A.tg, A.tb = told[1] / 255, told[2] / 255, told[3] / 255
      end
      target = A.b2
    else
      target = accTarget(tr, tg, tb, still)
    end
    if target and target ~= A.b2 then
      local er, eg, eb = tr - A.tr, tg - A.tg, tb - A.tb
      local far = er * er + eg * eg + eb * eb > 0.0025
      if still or (far and A.want == target) then
        A.a, A.b2, A.t0, A.want = A.shown, target, now, nil
        A.tr, A.tg, A.tb = tr, tg, tb
      elseif far then
        A.want = target
      end
    elseif target == A.b2 then
      A.want = nil
      A.tr, A.tg, A.tb = tr, tg, tb
    end
    -- (the blend: eased, in sixteenths)
    local k = (now - A.t0) / ACC_BLEND
    if k < 0 then k = 0 elseif k > 1 then k = 1 end
    k = k * k * (3 - 2 * k)
    k = floor(k * 16 + 0.5) / 16
    local shown
    if k >= 1 or A.a == A.b2 or not A.a then shown = A.b2
    elseif k <= 0 then shown = A.a
    else shown = mix(A.a, A.b2, k) end
    A.shown = shown
    A.r, A.g, A.b, A.t, A.step, A.dt = r, g, b, now, step, dt
    return accShow(shown)
  end
  -- (a colour as the theme has it: a fill's, or ink's)
  local function tf(c)
    if accCur then c = accOf(c) end
    if themeN == 0 or themeN == 8 or hold > 0 then return c end
    return fillOf(c)
  end
  -- (Retro's ink is as given: its panels are light)
  local function ti(c)
    if accCur then c = accOf(c) end
    if PALE[themeN] or hold > 0 then return c end
    return inkOf(c)
  end
  K.toneFill, K.toneInk = tf, ti
  local THEME_N = { light = 0, dark = 1, oled = 2, retro = 3, retroDark = 4, heartGold = 5, soulSilver = 6, black = 7, white = 8 }
  -- (in the order they're offered)
  K.THEME_LIST = { "light", "dark", "oled", "heartGold", "soulSilver", "white", "black", "retro", "retroDark" }
  local shapeOn = nil
  K.THEMES = THEME_N
  function K.setTheme(name)
    name = THEME_N[name] and name or "light"
    themeName = name
    themeN = THEME_N[name]
    darkN = not PALE[themeN]
    retroTheme = themeN == 3 or themeN == 4
    retroOn = retroTheme and sHold == 0
    shapeOn = sHold == 0 and SHAPES[themeN] or nil
    P = RP[themeN] or RP[3]
  end
  -- (the tone the colours are drawn in now: "light", "dark" or "oled" -- Retro is light, Retro Dark dark;
  -- "light" while held) ; K.themeName(): the theme itself ; K.retro(): the retro style in force
  function K.theme()
    if hold > 0 or PALE[themeN] then return "light" end
    return themeN == 2 and "oled" or "dark"
  end
  -- (the theme's own tone, held or not)
  function K.pale() return not darkN end
  function K.shape() return shapeOn end
  -- (the theme's style, held or not: "retro" | "johto" | "unova" | nil -- what a typeface goes by)
  function K.styleOf(name) local n = THEME_N[name] return (n == 3 or n == 4) and "retro" or SHAPES[n] end
  function K.style() return retroTheme and "retro" or SHAPES[themeN] end
  function K.themeName() return themeName end
  function K.retro() return retroOn end
  -- (a scene keeping its own colours: the paper of the theme stays out of it)
  function K.held() return hold > 0 end
  function K.themeHold(on)
    if on then hold = hold + 1 elseif hold > 0 then hold = hold - 1 end
  end
  function K.styleHold(on)
    if on then sHold = sHold + 1 elseif sHold > 0 then sHold = sHold - 1 end
    retroOn = retroTheme and sHold == 0
    shapeOn = sHold == 0 and SHAPES[themeN] or nil
  end

  -- ------- the frame

  local G
  local ox, oy, sc, t0 = 0, 0, 1, 0
  local hits, hitPool, nHitRec = {}, {}, 0
  -- (moving between screens, below: hits not taken while `mute`, the clips' stack in window pixels, a slide's
  -- origins kept, the timings' turn. One table: the factory is short of locals)
  -- (TAP, SLOP: the least a thing to press is tall on a phone, and the least it catches a finger from: K.tap, K.hitAt)
  local MV = { TAP = 14, SLOP = 16, NAV = 13, TAB = 12, z = 1, fd = {}, mute = 0, clipN = 0, cx = {}, cy = {}, cw = {}, ch = {}, slideN = 0, sx = {}, sy = {}, paceI = 0, DITHER_OFF = 0.25,
               -- (a hint's label: the buttons it names -- K.hints)
               HINT_IDS = { A = { "a" }, B = { "b" }, L = { "l" }, R = { "r" }, ["L R"] = { "l", "r" },
                            ["^"] = { "up" }, v = { "down" }, ["<"] = { "left" }, [">"] = { "right" },
                            ["^ v"] = { "up", "down" }, ["< >"] = { "left", "right" },
                            ["+"] = { "up", "down", "left", "right" }, START = { "start" }, SELECT = { "select" } } }
  -- (a font file's bytes, read once and kept: every size made from it shares them -> FileData from deps.fontData, or
  -- nil (headless, the engine's own fonts: the path is used as before))
  function MV.fileData(path)
    local d = MV.fd[path]
    if d == nil then
      d = false
      if deps.fontData then
        local ok, got = pcall(deps.fontData, path)
        if ok and got then d = got end
      end
      MV.fd[path] = d
    end
    return d or nil
  end
  local rects, nRect = {}, 0
  K.hits = hits
  K.sc = 1

  -- a rectangle from the pool (valid until the next frame)
  local function R(x, y, w, h)
    nRect = nRect + 1
    local q = rects[nRect]
    if not q then
      q = {}
      rects[nRect] = q
    end
    q[1], q[2], q[3], q[4] = x, y, w, h
    return q
  end
  K.R = R

  -- the face: deps.fontFile(bold) -> a TTF's path (Inter's Regular and SemiBold, assets/fonts/inter), else LÖVE's
  -- own; the SemiBold while K.bold draws (`heavy`). A face that won't load is LÖVE's own from then on.
  local fonts, boldFonts = {}, {}
  -- (a canvas of one pixel a unit, on a high-DPI device, wants fonts of its own: K.exactFonts)
  local exactFonts, exactBold, exact = {}, {}, false
  local heavy = false
  local faces = {}
  local function faceOf(bold)
    local k = bold and 2 or 1
    if faces[k] == nil then
      faces[k] = false
      if deps.fontFile then
        local ok, path = pcall(deps.fontFile, bold)
        if ok and type(path) == "string" then faces[k] = path end
      end
    end
    return faces[k] or nil
  end
  function K.exactFonts(on) exact = on end
  -- (another face -- Settings > Display > Typeface: deps.metrics() -> its ascent and height in em. Its text is
  -- lifted to sit where Inter's does (`lift`, em of the size, from the top; `liftMid`, centred on a line's height) and
  -- its lines step as Inter's (`lineK`, the fonts' line height))
  local INTER_ASC, INTER_H = 0.97, 1.21
  local lift, liftMid, lineK = 0, 0, 1
  local function measureFace()
    lift, liftMid, lineK = 0, 0, 1
    if not deps.metrics then return end
    local ok, a, h = pcall(deps.metrics)
    a, h = ok and tonumber(a), ok and tonumber(h)
    if not (a and h and h > 0) then return end
    lift = INTER_ASC - a
    liftMid = (INTER_ASC - INTER_H / 2) - (a - h / 2)
    lineK = INTER_H / h
    if math.abs(lift) < 0.005 then lift = 0 end
    if math.abs(liftMid) < 0.005 then liftMid = 0 end
    if math.abs(lineK - 1) < 0.005 then lineK = 1 end
  end
  measureFace()
  -- the face changed: every font made again from it
  function K.resetFaces()
    faces = {}
    fonts, boldFonts, exactFonts, exactBold = {}, {}, {}, {}
    measureFace()
  end
  local function font(px)
    px = max(6, floor(px + 0.5))
    local cache
    if heavy then cache = exact and exactBold or boldFonts else cache = exact and exactFonts or fonts end
    local f = cache[px]
    if not f then
      local face = faceOf(heavy)
      local ok, made
      if face then
        -- (the file read once and shared by every size: a path read the whole face from disk again for each one)
        local src = MV.fileData(face) or face
        if exact then ok, made = pcall(G.newFont, src, px, "normal", 1) else ok, made = pcall(G.newFont, src, px) end
        if not ok then faces[heavy and 2 or 1] = false end
      end
      if not (ok and made) then
        if exact then ok, made = pcall(G.newFont, px, "normal", 1) else ok, made = pcall(G.newFont, px) end
      end
      f = ok and made or G.getFont()
      if ok and made and lineK ~= 1 and made.setLineHeight then pcall(made.setLineHeight, made, lineK) end
      if ok and made and deps.fallback then pcall(deps.fallback, made, px, exact, heavy) end
      cache[px] = f
    end
    return f
  end
  K.font = font
  -- (does the bold have a face of its own: drawn once in it, else twice a hair apart)
  local function hasBold() return faceOf(true) ~= nil end

  local function X(v) return ox + v * sc end
  local function Y(v) return oy + v * sc end
  K.X, K.Y = X, Y
  -- (`fade`: everything drawn through col / grad / glow at that much of itself; K.setFade, reset each
  -- frame: something fading in over a backdrop that isn't one colour)
  local fade = 1
  local function col(c, a)
    c = tf(c or WHITE)
    G.setColor(c[1] / 255, c[2] / 255, c[3] / 255, (a or 1) * (c[4] or 1) * fade)
  end
  K.col = col
  -- (ink: a text's, a ring's, a rule's)
  local function ink(c, a)
    c = ti(c or WHITE)
    G.setColor(c[1] / 255, c[2] / 255, c[3] / 255, (a or 1) * (c[4] or 1) * fade)
  end
  K.ink = ink
  function K.setFade(v) fade = v end
  -- a picture from the mod's atlas (assets/ui_atlas.png, src/ui_atlas.lua: white shapes, the full star gold),
  -- `size` units across its longer side, centred on cx, cy, turned by `turn`, tinted c at a (c false: its own
  -- colours, whatever the theme) -> false when
  -- there's no atlas (headless; deps.atlas() -> image, map failed) or no such picture: the caller draws its own
  local atlas = nil
  local function atlasOf()
    if atlas == nil then
      atlas = false
      if deps.atlas then
        local ok, img, map = pcall(deps.atlas)
        if ok and img and type(map) == "table" then atlas = { img = img, map = map, quads = {} } end
      end
    end
    return atlas or nil
  end
  -- (capL / capR: a pill's ends, in its heights; a name always sliced the same way)
  local function quadOf(A, name, e, part, capL, capR)
    local key = part and (name .. part) or name
    local q = A.quads[key]
    if not q then
      if part then
        -- (a slice of the picture itself, its cell's margins left out: "L" its left end, "M" a column from its
        -- middle, "R" its right end)
        local px, py = e[1] + floor((e[3] - e[6]) / 2), e[2] + floor((e[4] - e[7]) / 2)
        local ph = e[7]
        local lw, rw = floor(ph * capL + 0.5), floor(ph * capR + 0.5)
        if part == "L" then q = love.graphics.newQuad(px, py, lw, ph, A.map.w, A.map.h)
        elseif part == "R" then q = love.graphics.newQuad(px + e[6] - rw, py, rw, ph, A.map.w, A.map.h)
        else q = love.graphics.newQuad(px + lw, py, 1, ph, A.map.w, A.map.h) end
      else
        q = love.graphics.newQuad(e[1], e[2], e[3], e[4], A.map.w, A.map.h)
      end
      A.quads[key] = q
    end
    return q
  end
  -- (in the colour already set)
  local function spriteHere(name, cx, cy, size, turn)
    local A = atlasOf()
    local e = A and A.map[name]
    if not e then return false end
    local k = size * sc / e[5]
    G.draw(A.img, quadOf(A, name, e), X(cx), Y(cy), turn or 0, k, k, e[3] / 2, e[4] / 2)
    return true
  end
  function K.sprite(name, cx, cy, size, turn, c, a)
    local A = atlasOf()
    if not (A and A.map[name]) then return false end
    if c == false then G.setColor(1, 1, 1, (a or 1) * fade) else col(c, a) end
    return spriteHere(name, cx, cy, size, turn)
  end
  -- a picture's width over its height (nil without it): to lay one out by its height
  function K.spriteAspect(name)
    local A = atlasOf()
    local e = A and A.map[name]
    return e and e[6] / e[7] or nil
  end
  -- a picture `h` units tall with its top left at x, y, as wide as it is (c false: its own colours) -> its width,
  -- or false without it
  function K.spriteAt(name, x, y, h, c, a)
    local asp = K.spriteAspect(name)
    if not asp then return false end
    local w = h * asp
    if not K.sprite(name, x + w / 2, y + h / 2, asp >= 1 and w or h, 0, c, a) then return false end
    return w
  end
  -- a pill-shaped picture stretched to w units: its ends kept (capL / capR of its height: default a square at the
  -- left, half that at the right, as the matchup chips' disc wants), a column from its middle stretched between
  -- (c false: its own colours) -> false without it
  function K.sprite3(name, x, y, w, h, c, a, capL, capR)
    local A = atlasOf()
    local e = A and A.map[name]
    if not e then return false end
    capL, capR = capL or 1, capR or 0.5
    if c == false then G.setColor(1, 1, 1, (a or 1) * fade) else col(c, a) end
    local k = h * sc / e[7]
    local lw, rw = floor(e[7] * capL + 0.5) * k / sc, floor(e[7] * capR + 0.5) * k / sc
    local mid = max(0, w - lw - rw)
    G.draw(A.img, quadOf(A, name, e, "L", capL, capR), X(x), Y(y), 0, k, k)
    if mid > 0 then G.draw(A.img, quadOf(A, name, e, "M", capL, capR), X(x + lw), Y(y), 0, mid * sc, k) end
    G.draw(A.img, quadOf(A, name, e, "R", capL, capR), X(x + lw + mid), Y(y), 0, k, k)
    return true
  end
  -- a four-pointed sparkle, its arms r units from cx, cy, turned: the atlas's, else two thin diamonds crossed (love's
  -- filled polygons have to be convex)
  function K.sparkle(cx, cy, r, c, a, turn)
    if r <= 0 or K.sprite("star4", cx, cy, r * 2, turn, c, a) then return end
    col(c, a)
    local x, y, s, t = X(cx), Y(cy), r * sc, turn or 0
    local ca, sa, w = math.cos(t), math.sin(t), r * sc * 0.26
    G.polygon("fill", x + ca * s, y + sa * s, x - sa * w, y + ca * w, x - ca * s, y - sa * s, x + sa * w, y - ca * w)
    G.polygon("fill", x - sa * s, y + ca * s, x - ca * w, y - sa * w, x + sa * s, y - ca * s, x + ca * w, y + sa * w)
  end
  -- a Poké Ball's outline, r units round cx, cy, turned (the watermark behind a page): the atlas's, else drawn
  local HAVE = { red = { 226, 58, 60 }, white = { 252, 252, 252 }, line = { 34, 34, 42 } }
  function K.haveMark(cx, cy, r, a)
    K.themeHold(true)
    local px, py, pr = X(cx), Y(cy), r * sc
    -- (its dark edge a filled disc under it: no line's width to get lost at this size)
    col(HAVE.line, a)
    G.circle("fill", px, py, pr)
    local pi = r * sc * 0.84
    col(HAVE.red, a)
    G.arc("fill", px, py, pi, math.pi, 2 * math.pi)
    col(HAVE.white, a)
    G.arc("fill", px, py, pi, 0, math.pi)
    col(HAVE.line, a)
    G.rectangle("fill", px - pi, py - pr * 0.1, pi * 2, pr * 0.2)
    G.circle("fill", px, py, pr * 0.36)
    col(HAVE.white, a)
    G.circle("fill", px, py, pr * 0.2)
    K.themeHold(false)
  end
  function K.ballMark(cx, cy, r, turn, c, a)
    if K.sprite("ball", cx, cy, r * 2, turn, c, a) then return end
    local pr = r * sc
    G.push()
    G.translate(X(cx), Y(cy))
    G.rotate(turn or 0)
    col(c, a)
    G.setLineWidth(max(1, r * 0.11 * sc))
    G.circle("line", 0, 0, pr)
    G.line(-pr, 0, -pr * 0.36, 0)
    G.line(pr * 0.36, 0, pr, 0)
    G.circle("line", 0, 0, pr * 0.3)
    G.circle("fill", 0, 0, pr * 0.14)
    G.pop()
  end
  function K.getFade() return fade end
  -- motion (the glass windows'; numbers only, nothing made): eases of t in 0..1, a value followed
  -- smoothly whatever the frame rate, something settling in (K.rise(e, dy, dx): `(1 - e) * dy` lower,
  -- `dx` across, at `e` of itself, until K.settle(e)), the i-th of a group rising in `since` seconds after
  -- it started (`each` apart, `dur` long)
  local function clamp01(t) return t < 0 and 0 or (t > 1 and 1 or t) end
  function K.outCubic(t)
    t = clamp01(t)
    local u = 1 - t
    return 1 - u * u * u
  end
  function K.outBack(t)
    t = clamp01(t)
    local u = t - 1
    return 1 + 2.70158 * u * u * u + 1.70158 * u * u
  end
  function K.inOut(t)
    t = clamp01(t)
    return t < 0.5 and 4 * t * t * t or 1 - (-2 * t + 2) ^ 3 / 2
  end
  function K.approach(cur, target, dt, rate)
    local v = cur + (target - cur) * (1 - math.exp(-dt * rate))
    if math.abs(target - v) < 0.002 then return target end
    return v
  end
  local FADES, riseDepth = {}, 0
  function K.rise(e, dy, dx)
    if e >= 1 then return end
    riseDepth = riseDepth + 1
    FADES[riseDepth] = fade
    fade = fade * (e > 0 and e or 0)
    G.push()
    -- (retro: on whole pixels, or every snapped edge under it lands between two)
    if retroOn then G.translate(floor((1 - e) * (dx or 0) * sc + 0.5), floor((1 - e) * (dy or 0) * sc + 0.5))
    else G.translate((1 - e) * (dx or 0) * sc, (1 - e) * (dy or 0) * sc) end
  end
  function K.settle(e)
    if e >= 1 then return end
    fade = FADES[riseDepth]
    riseDepth = riseDepth - 1
    G.pop()
  end
  -- (no cutoff on `since`: a branch flipping mid-measure made LuaJIT compile a trace inside a garbage check)
  function K.stagger(since, i, each, dur) return K.outCubic((since - i * each) / dur) end
  -- (Black / White's box: its corners cut off, `d` window pixels; a small square one -- a dot, a knob -- an octagon. Its
  -- edges smoothed by a line of the same colour just inside them)
  function MV.cut(mode, x, y, w, h, d)
    if w <= 0 or h <= 0 then return end
    local s = min(w, h)
    d = min(d, s / 2)
    if d > s * 0.4 and math.abs(w - h) < s * 0.2 then d = s * 0.29 end
    if s < 3 then return G.rectangle(mode, x, y, w, h) end
    if mode == "line" then
      G.polygon("line", x + d, y, x + w - d, y, x + w, y + d, x + w, y + h - d, x + w - d, y + h, x + d, y + h, x, y + h - d, x, y + d)
      return
    end
    x, y, w, h = x + 0.5, y + 0.5, w - 1, h - 1
    d = min(d, (min(w, h) - 0.1) / 2)
    G.polygon("fill", x + d, y, x + w - d, y, x + w, y + d, x + w, y + h - d, x + w - d, y + h, x + d, y + h, x, y + h - d, x, y + d)
    G.setLineWidth(1)
    G.polygon("line", x + d, y, x + w - d, y, x + w, y + d, x + w, y + h - d, x + w - d, y + h, x + d, y + h, x, y + h - d, x, y + d)
  end
  local function box(mode, b, rad)
    if retroOn then
      -- (retro: square, its edges on whole pixels -- the edges, not the size, so neighbours still meet; a thin
      -- one keeps a pixel)
      local x0, y0 = floor(X(b[1]) + 0.5), floor(Y(b[2]) + 0.5)
      local x1, y1 = floor(X(b[1] + b[3]) + 0.5), floor(Y(b[2] + b[4]) + 0.5)
      if b[3] > 0 and x1 <= x0 then x1 = x0 + 1 end
      if b[4] > 0 and y1 <= y0 then y1 = y0 + 1 end
      if mode == "line" then G.rectangle("line", x0 + 0.5, y0 + 0.5, x1 - x0 - 1, y1 - y0 - 1)
      else G.rectangle(mode, x0, y0, x1 - x0, y1 - y0) end
      return
    end
    if shapeOn == "unova" and rad and rad > 0 then return MV.cut(mode, X(b[1]), Y(b[2]), b[3] * sc, b[4] * sc, rad * sc) end
    G.rectangle(mode, X(b[1]), Y(b[2]), b[3] * sc, b[4] * sc, (rad or 0) * sc, (rad or 0) * sc)
  end
  K.box = box
  -- a slanted bar inside b, in the colour set: its left and right edges lean by l and r units (the top to the
  -- right of the foot when positive, as "/"; 0: upright; r nil: as l). Its edges smoothed by a line of the same
  -- colour (LOVE fills a polygon without smoothing). Retro: the box
  -- (a key's, a tab's, a title's corner in HeartGold / SoulSilver, h its height)
  function K.corner(h) return min(4, h * 0.24) end
  -- (how far a message's box is drawn in, top and foot, half way along: as those keys are)
  function K.waist(w, h) return min(2.1, h * 0.052, w * 0.03) end
  -- between K.say(true) and K.say(false), what's framed is a message's box -- a question, a menu over the page, a
  -- notification -- and takes that shape (src/look.lua) ; K.saying()
  function K.say(on) MV.say = on end
  function K.saying() return MV.say == true end
  -- (K.glass, as a message's)
  function K.sayGlass(b, rad, a, tint, sheen, edge)
    MV.say = true
    K.glass(b, rad, a, tint, sheen, edge)
    MV.say = false
  end
  local function slant(b, l, r)
    if retroOn then return box("fill", b) end
    -- (HeartGold / SoulSilver: nothing leans, squared as their keys are ; a bar's ends round)
    if shapeOn == "johto" then
      local s = min(b[3], b[4])
      return box("fill", b, s < 4 and s / 2 or K.corner(s))
    end
    l = l or 0
    r = r or l
    local x0, y0, x1, y1 = X(b[1]), Y(b[2]), X(b[1] + b[3]), Y(b[2] + b[4])
    local tl, bl = x0 + (l > 0 and l or 0) * sc, x0 - (l < 0 and l or 0) * sc
    local tr, br = x1 + (r < 0 and r or 0) * sc, x1 - (r > 0 and r or 0) * sc
    G.polygon("fill", tl, y0, tr, y0, br, y1, bl, y1)
    G.setLineWidth(1)
    G.polygon("line", tl, y0, tr, y0, br, y1, bl, y1)
  end
  K.slant = slant
  -- a slanted light crossing b now and then (a chosen row, a filled button): clipped to b, fading at its ends
  local function shine(b, every, a)
    if retroOn or not (G.getScissor and G.intersectScissor) then return end
    every = every or 2.8
    -- (the same steps every frame, the light see-through between its crossings: a path taken only now and then
    -- is compiled late, a spike in the tests' garbage readings)
    local k = min(1, ((K.t or 0) % every) / 0.75)
    local sx, sy, sw, sh = G.getScissor()
    G.intersectScissor(X(b[1]), Y(b[2]), max(0, b[3] * sc), max(0, b[4] * sc))
    local bw, lean = max(4, b[4] * 0.9), b[4] * 0.6
    local x = b[1] - bw - lean + (b[3] + bw + lean) * k
    G.setColor(1, 1, 1, (a or 0.22) * math.sin(math.pi * k) * fade)
    local y0, y1 = Y(b[2]), Y(b[2] + b[4])
    G.polygon("fill", X(x + lean), y0, X(x + lean + bw), y0, X(x + bw), y1, X(x), y1)
    if sx then G.setScissor(sx, sy, sw, sh) else G.setScissor() end
  end
  K.shine = shine
  -- two slanted bands of light down a pane, as "/" (behind a Pokémon's picture, at a chosen card's end): the wide
  -- one's foot `at` of the way across b (0..1), a thin one after it; `a` the wide one's alpha; e (0..1, nil:
  -- there) slides them in from the left. Clipped to b, kept clear of its corners. Nothing in the Retro themes
  function K.slash(b, a, at, e)
    if shapeOn == "johto" then return MV.rings(b, a, at, e) end
    if retroOn or not (G.getScissor and G.intersectScissor) then return end
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local lean = h * 0.45
    local bw = min(w * 0.3, h * 0.62)
    local thin = bw * 0.2
    local x0 = min(x + w * (at or 0.1), x + w - 4 - bw - lean - thin * 2.2)
    if x0 < x + 3 then return end
    e = e or 1
    x0 = x0 - (1 - e) * bw
    a = (a or 0.16) * e * fade
    local sx, sy, sw, sh = G.getScissor()
    G.intersectScissor(X(x), Y(y), max(0, w * sc), max(0, h * sc))
    local y0, y1 = Y(y), Y(y + h)
    G.setColor(1, 1, 1, a)
    G.polygon("fill", X(x0 + lean), y0, X(x0 + lean + bw), y0, X(x0 + bw), y1, X(x0), y1)
    local x1 = x0 + bw + thin * 1.2
    G.setColor(1, 1, 1, a * 0.7)
    G.polygon("fill", X(x1 + lean), y0, X(x1 + lean + thin), y0, X(x1 + thin), y1, X(x1), y1)
    if sx then G.setScissor(sx, sy, sw, sh) else G.setScissor() end
  end
  -- (HeartGold / SoulSilver: a Poke Ball's rings instead, off the pane's lower corner)
  function MV.rings(b, a, at, e)
    if not (G.getScissor and G.intersectScissor) then return end
    local w, h = b[3] * sc, b[4] * sc
    local R1 = min(w * 0.42, h * 0.78) * (0.8 + 0.2 * (e or 1))
    local cx, cy = X(b[1]) + w * (0.86 - (at or 0.1) * 0.3), Y(b[2]) + h * 0.80
    local sx, sy, sw, sh = G.getScissor()
    G.intersectScissor(X(b[1]) + sc, Y(b[2]) + sc, max(0, w - 2 * sc), max(0, h - 2 * sc))
    G.setColor(1, 1, 1, (a or 0.16) * 0.85 * (e or 1) * fade)
    G.setLineWidth(max(1, R1 * 0.16))
    G.circle("line", cx, cy, R1, 48)
    G.setLineWidth(max(1, R1 * 0.10))
    G.circle("line", cx, cy, R1 * 0.34, 32)
    G.setLineWidth(max(1, R1 * 0.12))
    G.line(cx - R1 * 0.92, cy + R1 * 0.25, cx - R1 * 0.38, cy + R1 * 0.10)
    G.line(cx + R1 * 0.38, cy - R1 * 0.10, cx + R1 * 0.92, cy - R1 * 0.25)
    if sx then G.setScissor(sx, sy, sw, sh) else G.setScissor() end
  end
  -- (a colour as it is, whatever the theme: the retro palette's)
  local function raw(c, a)
    G.setColor(c[1] / 255, c[2] / 255, c[3] / 255, (a or 1) * (c[4] or 1) * fade)
  end
  -- (white or black, whatever its alpha: a sheen's or a shade's ends)
  local function plain(c)
    return c[1] == c[2] and c[2] == c[3] and (c[1] >= 250 or c[1] <= 5)
  end
  -- a frame's line just inside b (window pixels wide), in the colour set: four bars, on whole pixels
  local function frameLine(b, inset, lw)
    local x0, y0 = floor(X(b[1]) + 0.5) + inset, floor(Y(b[2]) + 0.5) + inset
    local x1, y1 = floor(X(b[1] + b[3]) + 0.5) - inset, floor(Y(b[2] + b[4]) + 0.5) - inset
    if x1 - x0 < lw * 2 or y1 - y0 < lw * 2 then
      if x1 > x0 and y1 > y0 then G.rectangle("fill", x0, y0, x1 - x0, y1 - y0) end
      return
    end
    G.rectangle("fill", x0, y0, x1 - x0, lw)
    G.rectangle("fill", x0, y1 - lw, x1 - x0, lw)
    G.rectangle("fill", x0, y0 + lw, lw, y1 - y0 - lw * 2)
    G.rectangle("fill", x1 - lw, y0 + lw, lw, y1 - y0 - lw * 2)
  end
  -- (a frame line's width: half a unit, a pixel at least)
  local function lineW() return max(1, floor(sc * 0.5 + 0.5)) end

  -- a rounded rectangle's outline, as points (rad 0: its corners); only when a mesh is made
  local CORNERS = { {}, {}, {}, {} }
  local function roundPoints(w, h, rad)
    rad = max(0, min(rad, w / 2, h / 2))
    local seg = rad > 0 and (shapeOn == "unova" and 1 or max(2, min(10, ceil(rad / 1.5)))) or 0
    local pts, hp = {}, math.pi / 2
    CORNERS[1][1], CORNERS[1][2] = w - rad, rad
    CORNERS[2][1], CORNERS[2][2] = w - rad, h - rad
    CORNERS[3][1], CORNERS[3][2] = rad, h - rad
    CORNERS[4][1], CORNERS[4][2] = rad, rad
    for k, c in ipairs(CORNERS) do
      local a0 = -hp + (k - 1) * hp
      for i = 0, seg do
        local a = a0 + (seg == 0 and 0 or hp * i / seg)
        pts[#pts + 1] = { c[1] + math.cos(a) * rad, c[2] + math.sin(a) * rad }
      end
    end
    return pts
  end

  -- a rounded rectangle shaded from `top` to `foot` (window pixels): a fan mesh, kept by its
  -- colours (the same tables every frame: constants or mix()'s) and size; flat without meshes
  local meshes, meshCount = {}, 0
  local function gradient(g, x, y, w, h, rad, top, foot, alpha)
    if w <= 0 or h <= 0 then return end
    if retroOn then
      -- (retro: no shading. A sheen or a shade -- white or black at both ends, see-through -- isn't drawn; one
      -- colour fading out is that colour, flat, at its mean; two colours are their mix)
      if plain(top) and plain(foot) and ((top[4] or 1) < 1 or (foot[4] or 1) < 1) then
        -- (but a light from above -- white at the top to black at the foot, over a pane in a type's colour with
        -- white words on it: the pane a shade deeper, flat)
        if top[1] >= 250 and foot[1] <= 5 and (foot[4] or 1) > 0 then
          g.setColor(0, 0, 0, min(0.3, (foot[4] or 1) * 1.5) * (alpha or 1) * fade)
          local x0, y0 = floor(x + 0.5), floor(y + 0.5)
          g.rectangle("fill", x0, y0, max(1, floor(x + w + 0.5) - x0), max(1, floor(y + h + 0.5) - y0))
        end
        return
      end
      local c = mix(tf(top), tf(foot), 0.5)
      g.setColor(c[1] / 255, c[2] / 255, c[3] / 255, (c[4] or 1) * (alpha or 1) * fade)
      local x0, y0 = floor(x + 0.5), floor(y + 0.5)
      g.rectangle("fill", x0, y0, max(1, floor(x + w + 0.5) - x0), max(1, floor(y + h + 0.5) - y0))
      return
    end
    top, foot = tf(top), tf(foot)
    local byFoot = meshes[top]
    if not byFoot then
      byFoot = {}
      meshes[top] = byFoot
    end
    local bySize = byFoot[foot]
    if not bySize then
      bySize = {}
      byFoot[foot] = bySize
    end
    -- (Black / White: what would be a circle is an octagon, as MV.cut's)
    if shapeOn == "unova" and rad > min(w, h) * 0.4 and math.abs(w - h) < min(w, h) * 0.2 then rad = min(w, h) * 0.29 end
    local key = floor(w * 2) + floor(h * 2) * 16384 + floor(rad * 2) * 268435456 + (shapeOn == "unova" and 2 ^ 48 or 0)
    local m = bySize[key]
    if m == nil then
      local function vertex(px, py)
        local c = mix(top, foot, py / h)
        return { px, py, 0, 0, c[1] / 255, c[2] / 255, c[3] / 255, c[4] }
      end
      local verts = { vertex(w / 2, h / 2) }
      for _, p in ipairs(roundPoints(w, h, rad)) do verts[#verts + 1] = vertex(p[1], p[2]) end
      verts[#verts + 1] = verts[2]
      local ok, made = pcall(g.newMesh, verts, "fan", "static")
      m = ok and made or false
      if meshCount > 400 then
        meshes, meshCount = {}, 0
        bySize = {}
        meshes[top] = { [foot] = bySize }
      end
      bySize[key], meshCount = m, meshCount + 1
    end
    if m then
      g.setColor(1, 1, 1, (alpha or 1) * fade)
      g.draw(m, x, y)
    else
      local c = mix(top, foot, 0.5)
      g.setColor(c[1] / 255, c[2] / 255, c[3] / 255, (c[4] or 1) * (alpha or 1) * fade)
      g.rectangle("fill", x, y, w, h, rad, rad)
    end
  end
  K.gradient = gradient
  local function grad(b, rad, top, foot, alpha)
    gradient(G, X(b[1]), Y(b[2]), b[3] * sc, b[4] * sc, (rad or 0) * sc, top, foot, alpha)
  end
  K.grad = grad
  -- a soft light (additive), rx x ry units round cx, cy; nothing without meshes
  -- (an image where one can be made: LÖVE batches a run of them, which a mesh never is; the mesh else.
  -- K.glowBegin() / K.glowEnd() round a run set the blend mode once for all of it: a particle effect's
  -- hundreds of lights were as many blend switches and as many draws)
  local GLOW = { mesh = nil, img = nil, half = 1, on = 0 }
  local function glowArt()
    local li = love and love.image
    if li and li.newImageData and G.newImage then
      local ok, img = pcall(function()
        local n = 64
        local d = li.newImageData(n, n)
        local h = n / 2
        for j = 0, n - 1 do
          for i = 0, n - 1 do
            local dx, dy = (i + 0.5 - h) / h, (j + 0.5 - h) / h
            d:setPixel(i, j, 1, 1, 1, max(0, 1 - math.sqrt(dx * dx + dy * dy)))
          end
        end
        return G.newImage(d)
      end)
      if ok and img then
        GLOW.img, GLOW.half = img, 32
        return
      end
    end
    local v = { { 0, 0, 0, 0, 1, 1, 1, 1 } }
    for i = 0, 28 do
      local t = i / 28 * 2 * math.pi
      v[#v + 1] = { math.cos(t), math.sin(t), 0, 0, 1, 1, 1, 0 }
    end
    local ok, m = pcall(G.newMesh, v, "fan", "static")
    GLOW.mesh = ok and m or false
    GLOW.img = false
  end
  function K.glowBegin()
    if GLOW.on == 0 and not retroOn then G.setBlendMode("add") end
    GLOW.on = GLOW.on + 1
  end
  function K.glowEnd()
    if GLOW.on <= 0 then return end
    GLOW.on = GLOW.on - 1
    if GLOW.on == 0 and not retroOn then G.setBlendMode("alpha") end
  end
  function K.glow(cx, cy, rx, ry, c, a)
    -- (retro: no soft lights)
    if retroOn then return end
    if GLOW.img == nil then glowArt() end
    local art = GLOW.img or GLOW.mesh
    if not art then return end
    local run = GLOW.on > 0
    if not run then G.setBlendMode("add") end
    c = c or WHITE
    if accCur then c = accOf(c) end
    G.setColor(c[1] / 255, c[2] / 255, c[3] / 255, (a or 1) * (c[4] or 1) * fade)
    local s = sc / GLOW.half
    G.draw(art, X(cx), Y(cy), 0, rx * s, ry * s, GLOW.img and GLOW.half or 0, GLOW.img and GLOW.half or 0)
    if not run then G.setBlendMode("alpha") end
  end
  -- a soft shadow under b, `lift` units down
  function K.shadow(b, rad, lift, a)
    if retroOn then
      -- (retro: a hard one, a unit down and right, as an L -- never under the panel, which may be fading in. Only
      -- under what floats (a sheet, a popover, a toast: the stronger shadows), unless P.paneShadow)
      if (a or 0.18) < 0.12 and not P.paneShadow then return end
      local d = max(1, floor(sc + 0.5))
      local x0, y0 = floor(X(b[1]) + 0.5), floor(Y(b[2]) + 0.5)
      local x1, y1 = floor(X(b[1] + b[3]) + 0.5), floor(Y(b[2] + b[4]) + 0.5)
      G.setColor(0, 0, 0, P.shade * fade)
      G.rectangle("fill", x1, y0 + d, d, y1 - y0)
      G.rectangle("fill", x0 + d, y1, x1 - x0 - d, d)
      return
    end
    for i = 1, 3 do
      local s = i * 0.7
      col(BLACK, (a or 0.18) / 3)
      box("fill", R(b[1] - s * 0.6, b[2] - s * 0.4 + lift, b[3] + s * 1.2, b[4] + s * 1.2), (rad or 0) + s)
    end
  end
  local function ring(b, rad, c, a, w)
    if retroOn then
      -- (retro: a square line on whole pixels. A thin white one -- a pane's bright edge, made by hand -- is the
      -- frame's line: white would be lost on cream)
      c = c or WHITE
      if (w or 1) <= 0.5 and plain(c) and c[1] >= 250 then
        raw(darkN and hold == 0 and P.lineHi or P.line, (a or 1) >= 0.4 and 1 or 0.55)
        frameLine(b, 0, lineW())
      else
        ink(c, a)
        frameLine(b, 0, max(1, floor((w or 1) * sc * 0.6 + 0.5)))
      end
      return
    end
    ink(c, a)
    G.setLineWidth(max(1, (w or 1) * sc))
    box("line", b, rad)
  end
  K.ring = ring

  -- a tappable rectangle (units), clipped to `clip`; records kept and filled again each frame
  function K.addHit(b, kind, arg, clip)
    if MV.mute > 0 then return end
    local x, y, w, h = X(b[1]), Y(b[2]), b[3] * sc, b[4] * sc
    if clip then
      local cx, cy, cw, ch = X(clip[1]), Y(clip[2]), clip[3] * sc, clip[4] * sc
      local x2, y2 = min(x + w, cx + cw), min(y + h, cy + ch)
      x, y = max(x, cx), max(y, cy)
      w, h = x2 - x, y2 - y
      if w <= 0 or h <= 0 then return end
    end
    nHitRec = nHitRec + 1
    local rec = hitPool[nHitRec]
    if not rec then
      rec = {}
      hitPool[nHitRec] = rec
    end
    rec[1], rec[2], rec[3], rec[4], rec.kind, rec.arg = x, y, w, h, kind, arg
    hits[#hits + 1] = rec
  end
  -- keep only the hits of `kind` (a sheet over everything)
  function K.keepHits(kind)
    local n = 0
    for i = 1, #hits do
      if hits[i].kind == kind then
        n = n + 1
        hits[n] = hits[i]
      end
    end
    for i = #hits, n + 1, -1 do hits[i] = nil end
  end
  -- the hit under x, y (window pixels) among `list` (n of them, last on top). On a phone a small control is caught
  -- from a little outside too, as if it were MV.SLOP units each way: the nearest one drawn over whatever the
  -- finger is really on; a big thing under the finger (a card, a list's row) is only passed over for one of those
  function K.hitAt(list, n, x, y, scale)
    local s = scale or sc
    local least = MV.lift and MV.SLOP * s or 0
    local on = nil
    local best, bd = nil, nil
    for i = n or #list, 1, -1 do
      local h = list[i]
      if x >= h[1] and y >= h[2] and x < h[1] + h[3] and y < h[2] + h[4] then
        on = h
        break
      end
      if least > 0 and (h[3] < least or h[4] < least) then
        local gx, gy = max(0, (least - h[3]) / 2), max(0, (least - h[4]) / 2)
        local dx = max(0, h[1] - x, x - h[1] - h[3])
        local dy = max(0, h[2] - y, y - h[2] - h[4])
        if dx <= gx and dy <= gy then
          local d = dx * dx + dy * dy
          if not bd or d < bd then best, bd = h, d end
        end
      end
    end
    if on and (not best or on[3] < least or on[4] < least) then return on end
    return best or on
  end
  function K.inside(q, x, y) return x >= q[1] and y >= q[2] and x < q[1] + q[3] and y < q[2] + q[4] end

  -- ♀ / ♂: the fonts have neither (NIDORAN♀ drew a box), so a text with one is split once into runs and
  -- signs (kept, bounded; false: no sign after all) and each sign drawn as a mark in the text's colour.
  -- So is the Game Boy games' PkMn (their <PK><MN> tiles): K.PKMN in a text (a private-use character)
  -- draws as the small staggered P K M N
  local SIGN = "\226\153"
  local PKMN = "\238\128\128"
  K.PKMN = PKMN
  local SIGN_F, SIGN_M = { 255, 85, 140 }, { 60, 135, 255 }
  local signCache, signCount = {}, 0
  local function signsOf(s)
    local p = signCache[s]
    if p ~= nil then return p end
    if signCount > 300 then signCache, signCount = {}, 0 end
    local runs, sex, plain, i, from, nG, nP = {}, {}, {}, 1, 1, 0, 0
    while true do
      local at, atP = s:find(SIGN, i, true), s:find(PKMN, i, true)
      if atP and (not at or atP < at) then
        runs[#runs + 1] = s:sub(from, atP - 1)
        plain[#plain + 1] = runs[#runs]
        plain[#plain + 1] = "PkMn"
        sex[#runs], nP = "P", nP + 1
        from, i = atP + 3, atP + 3
      elseif at then
        local b = s:byte(at + 2)
        if b == 128 or b == 130 then
          runs[#runs + 1] = s:sub(from, at - 1)
          plain[#plain + 1] = runs[#runs]
          sex[#runs], nG = b == 128 and "F" or "M", nG + 1
          from = at + 3
        end
        i = at + 3
      else
        break
      end
    end
    if #runs == 0 then
      p = false
    else
      runs[#runs + 1] = s:sub(from)
      plain[#plain + 1] = runs[#runs]
      p = { runs = runs, sex = sex, plain = table.concat(plain), nG = nG, nP = nP }
    end
    signCache[s], signCount = p, signCount + 1
    return p
  end
  local function signed(s)
    if type(s) ~= "string" or not (s:find(SIGN, 1, true) or s:find(PKMN, 1, true)) then return nil end
    return signsOf(s) or nil
  end
  -- (a sign's width in a text of `size` units, its gap before included)
  local function signW(size) return size * 0.7 end
  -- (PkMn's: its four small letters, each tucked in under the one before)
  local PK_K, PK_ADV = 0.62, 0.86
  local function pkW(size) return font(size * PK_K * sc):getWidth("PKMN") / sc * PK_ADV + size * 0.1 end
  local function marksW(p, size) return p.nG * signW(size) + (p.nP > 0 and p.nP * pkW(size) or 0) end
  -- (PkMn drawn at x in a text of `size` at y, in the colour set; the text's font f set back after)
  local PK_CH = { "P", "K", "M", "N" }
  local function pkLetters(x, y, size, f)
    local sf = font(size * PK_K * sc)
    G.setFont(sf)
    local cx = x + size * 0.05
    for k = 1, 4 do
      local ch = PK_CH[k]
      -- (P and M high, K and N low, as the tiles have them)
      G.print(ch, X(cx), Y(y + (k % 2 == 1 and size * 0.06 or size * 0.38)))
      cx = cx + sf:getWidth(ch) / sc * PK_ADV
    end
    G.setFont(f)
  end
  -- a ♀ ("F") or ♂ ("M") s units tall, its top left at x, y, in the colour set
  local function sexLines(sex, x, y, s)
    -- (the atlas's sign, in the colour set, in the box the lines take)
    if spriteHere(sex == "F" and "female" or "male", x + s * 0.42, y + s * 0.5, s * 0.82, 0) then return end
    G.setLineWidth(max(1, s * 0.15 * sc))
    local r = s * 0.27
    local cx = x + r + s * 0.06
    if sex == "F" then
      local cy = y + s * 0.34
      G.circle("line", X(cx), Y(cy), r * sc)
      G.line(X(cx), Y(cy + r), X(cx), Y(cy + r + s * 0.36))
      G.line(X(cx - s * 0.15), Y(cy + r + s * 0.18), X(cx + s * 0.15), Y(cy + r + s * 0.18))
    else
      local cy = y + s * 0.62
      local d = r * 0.72
      local tx, ty = cx + d + s * 0.26, cy - d - s * 0.26
      G.circle("line", X(cx), Y(cy), r * sc)
      G.line(X(cx + d), Y(cy - d), X(tx), Y(ty))
      G.line(X(tx), Y(ty), X(tx - s * 0.2), Y(ty))
      G.line(X(tx), Y(ty), X(tx), Y(ty + s * 0.2))
    end
  end
  -- a ♀ / ♂ mark ("F" | "M", either case) s units tall at x, y, in c (default the sign's own pink / blue)
  function K.sexMark(sex, x, y, s, a, c)
    local f = sex == "F" or sex == "f"
    col(c or (f and SIGN_F or SIGN_M), a)
    local lw = G.getLineWidth and G.getLineWidth() or 1
    sexLines(f and "F" or "M", x, y, s)
    G.setLineWidth(lw)
  end
  -- does s carry a ♀ / ♂ (a name that shows its own sign: no separate mark beside it, as the games do)
  function K.hasSign(s)
    local p = signed(s)
    return p ~= nil and p.nG > 0
  end

  -- the player's text size (Settings > Display or the mod option, set by main.lua): every text drawn this
  -- much bigger and measured at it (K.width, K.fit), so what's laid out after a text moves with it and
  -- a fitted text still fits; it grows round its line's middle, so a centred line stays centred, and a
  -- line given a width it fitted at 1x shrinks back into it rather than wrap or run over
  local TS = 1
  function K.setTextScale(v) TS = max(1, min(1.6, tonumber(v) or 1)) end
  -- (the size set, alone: what to put back after another. K.textScale() has a phone's own lift in it as well)
  function K.textSet() return TS end
  -- (what a text of `size` units is drawn at. On a phone (MV.lift, set by K.frame) small text is lifted towards a
  -- readable size, the smaller the more -- 3.2 units to 4.5, 4.6 to 5.4, 6.4 and up as they are -- so captions can
  -- be read and still look like captions; the player's text size counts for a little less on top of that.
  -- K.textAt(s): exactly s times as big, whatever the player's or the phone's; nil back)
  local overTS = nil
  local LIFT_AT, LIFT = 6.4, 0.42
  local function eff(size)
    if overTS then return size * overTS end
    size = size * MV.z
    if MV.lift then return (size < LIFT_AT and size + (LIFT_AT - size) * LIFT or size) * (1 + (TS - 1) * 0.5) end
    return size * TS
  end
  -- (the size drawn at `e`: eff's other way)
  local function uneff(e)
    if overTS then return e / overTS end
    if MV.lift then
      e = e / (1 + (TS - 1) * 0.5)
      if e < LIFT_AT then e = (e - LIFT_AT * LIFT) / (1 - LIFT) end
      return max(0.1, e / MV.z)
    end
    return e / TS / MV.z
  end
  function K.textAt(s) overTS = s end
  -- (a page of reading matter a step bigger as it's drawn, over the above: K.textZoom(1.2) .. K.textZoom(1))
  function K.textZoom(z) MV.z = z or 1 end
  -- (how much bigger than drawn at 100% on a big screen a window's small text is: what its extra room is made of)
  function K.textScale() return eff(3.8) / 3.8 end
  -- (a line's height at a size: a stacked line's step, as big as its text is drawn)
  function K.lineH(size) return eff(size) end

  -- (a string's width in a font, kept: a screen of text measured the same words hundreds of times a frame. By
  -- the font -- weak, so fonts let go by K.resetFaces go with theirs -- then the string; 4000 at most, all
  -- forgotten past that)
  local WID = setmetatable({}, { __mode = "k" })
  local widN = 0
  local function fontWidth(f, s)
    local byF = WID[f]
    if not byF then
      byF = {}
      WID[f] = byF
    end
    local w = byF[s]
    if w == nil then
      w = f:getWidth(s)
      if widN >= 4000 then
        for k in pairs(WID) do WID[k] = nil end
        widN = 0
        byF = {}
        WID[f] = byF
      end
      byF[s], widN = w, widN + 1
    end
    return w
  end
  -- (a text's width at exactly `size`)
  local function measure(s, size)
    local p = signed(s)
    if p then
      local f, n = font(size * sc), 0
      for i = 1, #p.runs do n = n + fontWidth(f, p.runs[i]) end
      return n / sc + marksW(p, size)
    end
    return fontWidth(font(size * sc), s) / sc
  end
  local function width(s, size) return measure(s, eff(size)) end
  K.width = width
  -- (a text with signs: on one line, runs and marks in turn; a wrapped one without its signs)
  local function signedText(p, f, x, y, size, align, w)
    local tw = 0
    for i = 1, #p.runs do tw = tw + f:getWidth(p.runs[i]) / sc end
    tw = tw + marksW(p, size)
    if align and w and tw > w + 0.01 then
      G.printf(p.plain, X(x), Y(y), w * sc, align)
      return
    end
    local cx = x
    if align == "center" then cx = x + (w - tw) / 2 elseif align == "right" then cx = x + w - tw end
    local lw = G.getLineWidth and G.getLineWidth() or 1
    local ms = size * 0.78
    for i = 1, #p.runs do
      local run = p.runs[i]
      if run ~= "" then
        G.print(run, X(cx), Y(y))
        cx = cx + f:getWidth(run) / sc
      end
      local sx = p.sex[i]
      if sx == "P" then
        pkLetters(cx, y, size, f)
        cx = cx + pkW(size)
      elseif sx then
        sexLines(sx, cx + size * 0.14, y + size * 0.16, ms)
        cx = cx + signW(size)
      end
    end
    G.setLineWidth(lw)
  end
  -- the text audit (the tests' text-size check; K.audit = { n = 0 } turns it on, nil off): each text's
  -- ink this frame (units) and the clip it was drawn in, read by K.auditIssues
  K.audit = nil
  -- (an overlay starts: a dim, a sheet, a toast, a window's own banner; texts under it and over it aren't
  -- compared)
  function K.auditLayer()
    local A = K.audit
    if A then A.layer = (A.layer or 0) + 1 end
  end
  local function auditText(s, x, y, size, align, w, f, a)
    local A = K.audit
    if (a or 1) * fade < 0.05 or s == "" then return end
    local tw, lines = measure(s, size), 1
    if align and w and tw > w + 0.01 then
      local ok, _, ls = pcall(f.getWrap, f, tostring(s), w * sc)
      lines = ok and type(ls) == "table" and math.max(1, #ls) or math.ceil(tw / math.max(1, w))
      tw = w
    end
    local x1 = x
    if align == "center" and w then x1 = x + (w - tw) / 2 elseif align == "right" and w then x1 = x + w - tw end
    local lh = size * 1.2
    local okH, fh = pcall(f.getHeight, f)
    if okH and tonumber(fh) then lh = fh / sc end
    local cx, cy, cw, ch
    if G.getScissor then cx, cy, cw, ch = G.getScissor() end
    A.n = A.n + 1
    A[A.n] = { s = tostring(s), x1 = x1, y1 = y + size * 0.22, x2 = x1 + tw, y2 = y + (lines - 1) * lh + size * 1.02,
               lines = lines, size = size, layer = A.layer or 0,
               cx1 = cx and (cx - ox) / sc, cy1 = cy and (cy - oy) / sc,
               cx2 = cx and (cx + cw - ox) / sc, cy2 = cy and (cy + ch - oy) / sc }
  end
  -- what the audit saw, as { kind, text, other } records: "overlap" (two texts' ink crossing; a text and
  -- its shadow or bold twin aren't counted), "clipX" / "clipY" (a text out past the clip it was drawn
  -- in), "wrap" (a text in more lines than `prev` had it, when given)
  function K.auditIssues(A)
    local out = {}
    for i = 1, A.n do
      local t = A[i]
      if t.cx1 then
        if t.x1 < t.cx1 - 0.4 or t.x2 > t.cx2 + 0.4 then
          -- (all of it out of the clip: not drawn at all, a list's row off its end)
          if t.x2 > t.cx1 and t.x1 < t.cx2 and t.y2 > t.cy1 and t.y1 < t.cy2 then out[#out + 1] = { "clipX", t.s } end
        end
        if (t.y1 < t.cy1 - 0.4 or t.y2 > t.cy2 + 0.4) and t.y2 > t.cy1 and t.y1 < t.cy2 then out[#out + 1] = { "clipY", t.s } end
      end
      for j = i + 1, A.n do
        local u = A[j]
        local twin = t.s == u.s and math.abs(t.x1 - u.x1) < 1.2 and math.abs(t.y1 - u.y1) < 1.2
        if not twin and t.layer == u.layer then
          local ix = math.min(t.x2, u.x2) - math.max(t.x1, u.x1)
          local iy = math.min(t.y2, u.y2) - math.max(t.y1, u.y1)
          if ix > 0.5 and iy > 0.5 then
            -- (both shown in the same clip; a text drawn where another is clipped away isn't an overlap)
            local vis = function(r, px, py)
              return not r.cx1 or (px >= r.cx1 and px <= r.cx2 and py >= r.cy1 and py <= r.cy2)
            end
            local mx, my = (math.max(t.x1, u.x1) + math.min(t.x2, u.x2)) / 2, (math.max(t.y1, u.y1) + math.min(t.y2, u.y2)) / 2
            if vis(t, mx, my) and vis(u, mx, my) then out[#out + 1] = { "overlap", t.s, u.s } end
          end
        end
      end
    end
    return out
  end

  local function text(s, x, y, size, c, align, w, a)
    local big = eff(size)
    if big ~= size then
      -- (a line that fitted its width at 1x stays on one line, in it)
      if align and w then
        local w1 = measure(s, size)
        if w1 <= w + 0.01 then
          -- (fonts come in whole pixels: stepped down until it truly fits, never under its 1x size)
          local wb = measure(s, big)
          local k = 0
          while wb > w and big > size and k < 4 do
            big = max(size, big * w / wb * 0.985)
            wb, k = measure(s, big), k + 1
          end
        end
      end
      y = y - (big - size) * 0.6
      size = big
    end
    if lift ~= 0 then y = y + lift * size end
    local f = font(size * sc)
    G.setFont(f)
    ink(c, a)
    if K.audit then auditText(s, x, y, size, align, w, f, a) end
    local p = signed(s)
    if p then
      signedText(p, f, x, y, size, align, w)
      return f
    end
    -- (retro: on whole pixels, as a pixel face wants)
    local tx, ty = X(x), Y(y)
    if retroOn then tx, ty = floor(tx + 0.5), floor(ty + 0.5) end
    if align then
      G.printf(s, tx, ty, w * sc, align)
    else
      G.print(s, tx, ty)
    end
    return f
  end
  K.text = text
  -- a type's badge: the atlas's blank pill in the type's colour, its name written on it in the bold face,
  -- upper-case, white, in any language. K.typeBadgeW(name, h) -> its width `h` units tall, or nil without the atlas
  -- (the callers draw their own pills then) ; K.typeBadge(name, c, x, y, h, a) -> its width, or false
  local BADGE_CAP, BADGE_TEXT, BADGE_PAD = 0.42, 0.54, 0.5
  -- (upper-case, the accented Latin letters and æ ø å too: UTF-8's C3 A0..BE -> C3 80..9E, but ÷; kept per name)
  local uppers, nUppers = {}, 0
  local function upper(s)
    local u = uppers[s]
    if not u then
      u = s:upper():gsub("\195([\160-\190])", function(ch)
        local c = ch:byte()
        if c == 183 then return "\195" .. ch end
        return "\195" .. string.char(c - 32)
      end)
      if nUppers > 400 then uppers, nUppers = {}, 0 end
      uppers[s], nUppers = u, nUppers + 1
    end
    return u
  end
  K.upper = upper
  local function badgeW(name, h)
    heavy = hasBold()
    local tw = measure(upper(name or ""), h * BADGE_TEXT)
    heavy = false
    return max(h * 1.8, tw + h * BADGE_PAD * 2)
  end
  -- each type's colour by its id (0 Normal .. 17 Dark, 9 the ???, 18 Fairy): the one table every window reads
  K.TYPE = {
    [0] = { 168, 168, 120 }, [1] = { 192, 48, 40 }, [2] = { 168, 144, 240 }, [3] = { 160, 64, 160 },
    [4] = { 224, 192, 104 }, [5] = { 184, 160, 56 }, [6] = { 168, 184, 32 }, [7] = { 112, 88, 152 },
    [8] = { 184, 184, 208 }, [9] = { 104, 160, 144 }, [10] = { 240, 128, 48 }, [11] = { 104, 144, 240 },
    [12] = { 120, 200, 80 }, [13] = { 248, 208, 48 }, [14] = { 248, 88, 136 }, [15] = { 152, 216, 216 },
    [16] = { 112, 56, 248 }, [17] = { 112, 88, 72 }, [18] = { 238, 153, 172 },
  }
  function K.typeBadgeW(name, h)
    if not K.spriteAspect("typeBadge") then return nil end
    return badgeW(name, h)
  end
  function K.typeBadge(name, c, x, y, h, a)
    if not K.spriteAspect("typeBadge") then return false end
    local w = badgeW(name, h)
    -- (the type's colour as given, whatever the theme: the Dark themes turn a pale fill dark, and Steel's, Normal's
    -- and Ice's are pale -- their badges came out near black)
    hold = hold + 1
    if retroOn then
      -- (retro: a square tag in the type's colour, a darker line round it)
      col(c, a)
      box("fill", R(x, y, w, h))
      G.setColor(0, 0, 0, 0.32 * (a or 1) * fade)
      frameLine(R(x, y, w, h), 0, max(1, floor(sc * 0.3 + 0.5)))
    else
      K.sprite3("typeBadge", x, y, w, h, c, a, BADGE_CAP, BADGE_CAP)
    end
    hold = hold - 1
    heavy = hasBold()
    local f = font(h * BADGE_TEXT * sc)
    heavy = false
    G.setFont(f)
    ink(WHITE, a)
    local s = upper(name or "")
    -- (centred on its line's height: another face's lifted to sit as Inter's does)
    local ty = y + (h - f:getHeight() / sc) / 2 + liftMid * h * BADGE_TEXT
    if K.audit then auditText(s, x, ty, h * BADGE_TEXT, "center", w, f, a) end
    G.printf(s, X(x), floor(Y(ty) + 0.5), w * sc, "center")
    if not hasBold() then G.printf(s, X(x) + 0.55, floor(Y(ty) + 0.5), w * sc, "center") end
    return w
  end
  -- text that sits on colour: a faint shadow under it
  function K.label(s, x, y, size, c, align, w, a)
    hold = hold + 1
    text(s, x, y + 0.5, size, BLACK, align, w, 0.22 * (a or 1))
    hold = hold - 1
    return text(s, x, y, size, c, align, w, a)
  end
  -- (the title face's size against the text's: Retro's and HeartGold's stand taller)
  local function nameSize(size) return size * (retroOn and 0.87 or shapeOn == "johto" and 0.91 or 1.02) end
  -- a Pokémon's name on its big card: the title face, outlined in a dark tone of the card's own colour c (a table
  -- that stays the same: the painted word is kept by it) ; no wider than w ; pale: the card is the theme's paper, not
  -- its colour -> how wide it is, its outline too. Without that face, bold.
  function K.nameTitle(s, x, y, size, c, w, a, pale)
    local lk = K.look()
    if lk then
      local fs = lk.fit(s, nameSize(size), w)
      if lk.word(s, x, y + size * 0.62, fs, pale and lk.onPaper(c, 0.46) or c, nil, nil, nil, a) then return lk.width(s, fs) + 0.5 end
    end
    local fs = K.fit(s, size, w - 2)
    if not pale then
      hold = hold + 1
      K.bold(s, x, y + 0.5, fs, BLACK, nil, nil, 0.22 * (a or 1))
      hold = hold - 1
    end
    K.bold(s, x, y, fs, pale and K.UI.ink or WHITE, nil, nil, a)
    return K.boldWidth(s, fs)
  end
  -- (how wide K.nameTitle writes it, to centre it)
  function K.nameTitleW(s, size, w)
    local lk = K.look()
    if lk then return lk.width(s, lk.fit(s, nameSize(size), w)) + 0.5 end
    return K.boldWidth(s, K.fit(s, size, w - 2))
  end
  -- a font size that fits s in w units at the text size (smaller only; never under 3.5 units drawn)
  function K.fit(s, size, w)
    local tw = width(s, size)
    if w and tw > w and tw > 0 then
      local floorS = min(size, uneff(3.5))
      local fs = max(floorS, uneff(eff(size) * w / tw * 0.97))
      -- (fonts come in whole pixels: a step or two more where the rounding still left it too wide)
      local k = 0
      while k < 3 and fs > floorS and width(s, fs) > w do
        fs, k = max(floorS, uneff(eff(fs) * 0.95)), k + 1
      end
      return fs
    end
    return size
  end
  function K.scissor(b)
    local n = MV.clipN
    if n > 0 then
      -- (inside a clip -- a screen sliding in, a value swiping: never past it)
      local cx, cy, cw, ch = MV.cx[n], MV.cy[n], MV.cw[n], MV.ch[n]
      if not b then return G.setScissor(cx, cy, cw, ch) end
      local x, y = max(cx, X(b[1])), max(cy, Y(b[2]))
      local x2, y2 = min(cx + cw, X(b[1] + b[3])), min(cy + ch, Y(b[2] + b[4]))
      return G.setScissor(x, y, max(0, x2 - x), max(0, y2 - y))
    end
    if b then G.setScissor(X(b[1]), Y(b[2]), max(0, b[3] * sc), max(0, b[4] * sc)) else G.setScissor() end
  end
  -- the scissor there is, set again: after anything that drew into a canvas in the middle of a draw
  -- (WoobleSpritePack making a frame, the engine a picture, ours painting an icon). LÖVE's pop puts
  -- the scissor back while that canvas is still bound, so the GL scissor is worked out for the canvas
  -- and clips everything after it (the Pokédex's page flashed empty 8 times a second) until the
  -- next setScissor, though getScissor reads right
  function K.rescissor()
    if not (G and G.getScissor) then return end
    local x, y, w, h = G.getScissor()
    if x then G.setScissor(x, y, w, h) else G.setScissor() end
  end
  function K.pulse() return 0.7 + 0.3 * math.sin(K.t * 6) end

  -- values as text, kept (bounded)
  function K.textCache(make)
    local cache, count = {}, 0
    return function(n)
      local v = cache[n]
      if not v then
        if count > 500 then cache, count = {}, 0 end
        v = make(n)
        cache[n], count = v, count + 1
      end
      return v
    end
  end

  -- held D-pad: true on the press, then after `start` steps every `every` (the game's menus)
  function K.repeater(start, every)
    return function(input, key, held)
      if input:wasPressed(key) then
        held[key] = 0
        return true
      end
      local okD, down = pcall(input.isDown, input, key)
      if not (okD and down) then
        held[key] = nil
        return false
      end
      held[key] = (held[key] or 0) + 1
      local n = held[key] - start
      return n >= 0 and n % every == 0
    end
  end

  -- the screens' look (src/look.lua), once there's one: the shared pieces below ask it first
  function K.setLook(l) MV.look = l end
  function K.look() return MV.look and MV.look.on() and MV.look or nil end

  -- start a frame: the page laid out on the window's safe area -> pw, ph (units), portrait
  function K.frame(g, vp, page, clock)
    G = g
    if MV.look then MV.look.frame(g) end
    nRect, nHitRec, fade, riseDepth, hold, sHold = 0, 0, 1, 0, 0, 0
    MV.mute, MV.clipN, MV.slideN, MV.glassK, MV.caught = 0, 0, 0, nil, false
    MV.hkOn = false
    retroOn, accCur, shapeOn = retroTheme, nil, SHAPES[themeN]
    for i = #hits, 1, -1 do hits[i] = nil end
    local ww = tonumber(vp.width) or (tonumber(vp.gameX) or 0) * 2 + (tonumber(vp.gameWidth) or 240)
    local wh = tonumber(vp.height) or (tonumber(vp.gameY) or 0) * 2 + (tonumber(vp.gameHeight) or 160)
    local ax, ay, aw, ah = 0, 0, ww, wh
    local area = vp.area
    if area then
      -- (an area handed in, window pixels: the part of the screen the touch buttons leave -- src/shell.lua)
      ax, ay, aw, ah = area[1], area[2], area[3], area[4]
    elseif deps.safeArea and not vp.noSafeArea then
      local ok, sx, sy, sw, sh = pcall(deps.safeArea)
      if ok and tonumber(sx) and tonumber(sy) and tonumber(sw) and tonumber(sh) then
        -- (inside the window the hud was handed)
        local x2, y2 = min(ww, sx + sw), min(wh, sy + sh)
        sx, sy = max(0, sx), max(0, sy)
        if x2 - sx > ww * 0.5 and y2 - sy > wh * 0.5 then ax, ay, aw, ah = sx, sy, x2 - sx, y2 - sy end
      end
    end
    local portrait = aw / ah < page.portraitAspect
    local pw, ph
    local side, touch = false, false
    if portrait then
      -- (page.tallWidth: a phone's own width, narrower -- the PC's bezels thinner there)
      local wide, high = page.portraitWidth, page.portraitHeight
      if page.phone and ah > aw * 1.6 then
        wide, high = (page.tallWidth or wide) / MV.phoneScale, high * (page.tallWidth and 0.93 or 1) / MV.phoneScale
      elseif page.phone then
        -- (never narrower than its layouts were made for)
        wide, high = wide / min(1, MV.scale), high / MV.scale
      end
      sc = min(aw / wide, ah / high)
      pw, ph = aw / sc, ah / sc
    else
      -- (page.sideHeight: a phone on its side played by touch alone, its page shorter so that all of it is bigger)
      side = page.phone == true and aw > ah * 1.7 and MV.phone ~= nil and MV.phone() == true
      touch = side
      local f = page.phone and (side and MV.phoneScale or MV.scale) or 1
      -- (Large never shorter than page.least: the PC's monitor and shelf take their room first)
      sc = min(ah / max((side and page.sideHeight or page.height) / f, page.least or 0), aw / page.minWidth)
      pw, ph = min(page.maxWidth / min(1, f), aw / sc), ah / sc
      -- (Large on any other screen: a page about as short as that phone's, so laid out as one)
      if f > 1 and not side and ph <= page.sideHeight * 1.1 then side = true end
    end
    ox, oy = ax + (aw - pw * sc) / 2, ay
    -- (a phone: a tall screen held upright, or one on its side played by touch alone. K.tall(): upright)
    MV.tall = page.phone == true and portrait and ph > pw * 1.6
    MV.side = side
    MV.big = MV.tall or side
    MV.lift = MV.tall or touch
    overTS, MV.z = nil, 1
    K.sc, K.ox, K.oy, K.ww, K.wh = sc, ox, oy, ww, wh
    K.t = clock or 0
    return pw, ph, portrait
  end
  -- a phone held upright (this frame) ; the least a thing to press is tall there: K.tap(h) -> h, or MV.TAP on a phone
  -- (a row, a button, a tab: the same everywhere) ; K.setPhone(fn): playing on a phone by touch alone (main.lua)
  function K.tall() return MV.tall == true end
  function K.big() return MV.big == true end
  -- K.side(): on its side, played by touch alone; the least there is less, its page being shorter
  function K.side() return MV.side == true end
  function K.tap(h) return MV.tall and max(h, MV.TAP) or MV.side and max(h, MV.TAP - 2) or h end
  -- (a strip of tabs)
  function K.tabH(h) return MV.tall and max(h, MV.TAB) or MV.side and max(h, MV.TAB) or h end
  function K.setPhone(fn) MV.phone = fn end
  -- the UI's scale ("small" / "normal" / "large"): any screen's, and a phone's -- upright, or on its side by touch
  -- alone -- which has less room to give (options uiScale, phoneScale). Pages with `phone` alone: the PC, WoobPad, the
  -- full-screen menus; not the Kanto Gear's nor the panels over the game, sized by its picture (K.panelScale: a battle's
  -- health boxes, which have room to be smaller or bigger)
  MV.SCALES, MV.PHONE_SCALES = { small = 0.87, large = 1.16 }, { small = 0.9, large = 1.08 }
  MV.scale, MV.phoneScale = 1, 1
  function K.setScale(any, phone)
    MV.scale, MV.phoneScale = MV.SCALES[any] or 1, MV.PHONE_SCALES[phone] or 1
  end
  -- (which of the two by the window's shape, as K.frame does)
  function K.panelScale(vp)
    local w, h = tonumber(vp.width) or 0, tonumber(vp.height) or 0
    if h > w * 1.6 or w > h * 1.7 and MV.phone ~= nil and MV.phone() == true then return MV.phoneScale end
    return MV.scale
  end
  -- a stepper's - / + held down repeats (touch has no Up / Down for tens): `h = K.newHold()` once; while
  -- drawing, `K.holdBegin(h)` then `K.holdZone(h, rect, d)` per button; the window's pointer hands its
  -- presses to `K.holdPointer(h, phase, x, y, id, scroll)` (a window with a pointer gets its drags there, not
  -- as scrolls: `scroll(dy)` keeps its list scrolling); `K.holdStep(h, fn)` once a frame calls fn(d) after
  -- 0.4 s, every 0.09 s, fn(10 * d) after eight. A release after repeats is used (no tap after it).
  local HOLD_WAIT, HOLD_EVERY, HOLD_TENS = 0.4, 0.09, 8
  function K.newHold() return { n = 0, zx = {}, zy = {}, zw = {}, zh = {}, zd = {}, d = nil, id = nil, reps = 0 } end
  function K.holdBegin(h) h.n = 0 end
  function K.holdZone(h, r, d)
    local i = h.n + 1
    h.n = i
    h.zx[i], h.zy[i], h.zw[i], h.zh[i], h.zd[i] = r[1], r[2], r[3], r[4], d
  end
  function K.holdPointer(h, phase, x, y, id, scroll)
    if phase == "pressed" then
      h.d, h.id, h.reps, h.y0, h.ly, h.drag = nil, id, 0, y, y, false
      for i = h.n, 1, -1 do
        if x >= h.zx[i] and x < h.zx[i] + h.zw[i] and y >= h.zy[i] and y < h.zy[i] + h.zh[i] then
          h.d, h.next = h.zd[i], (K.t or 0) + HOLD_WAIT
          break
        end
      end
      return false
    elseif phase == "moved" then
      if h.id ~= id then return false end
      if not h.drag and math.abs(y - (h.y0 or y)) > 4 then
        h.drag = true
        h.d = nil
      end
      if h.drag and scroll and h.ly then scroll(y - h.ly) end
      h.ly = y
      return false
    elseif phase == "released" or phase == "cancelled" then
      if h.id ~= id then return false end
      local used = h.d ~= nil and h.reps > 0
      h.d, h.id, h.drag = nil, nil, false
      return used
    end
    return false
  end
  function K.holdStep(h, fn)
    local d = h.d
    if not d or (K.t or 0) < h.next then return end
    h.reps = h.reps + 1
    fn(h.reps > HOLD_TENS and d * 10 or d)
    h.next = (K.t or 0) + HOLD_EVERY
  end

  -- start a frame at a scale of our own: units from x, y (window pixels), `scale` pixels each (the
  -- field's banner, in the game's own pixels)
  function K.place(g, x, y, scale, clock)
    G = g
    if MV.look then MV.look.frame(g) end
    nRect, nHitRec, fade, sHold = 0, 0, 1, 0
    MV.mute, MV.clipN, MV.slideN, MV.say = 0, 0, 0, false
    MV.big, MV.tall, MV.side, MV.lift, overTS, MV.z = false, false, false, false, nil, 1
    retroOn, accCur, shapeOn = retroTheme, nil, SHAPES[themeN]
    for i = #hits, 1, -1 do hits[i] = nil end
    sc, ox, oy = scale, x, y
    K.sc, K.ox, K.oy = sc, ox, oy
    K.t = clock or 0
  end
  -- the transform alone, the frame's pools and hits kept (a host drawing a window zoomed:
  -- set, draw, set back) -> the one it replaced
  function K.transform(nsc, nox, noy)
    local psc, pox, poy = sc, ox, oy
    sc, ox, oy = nsc, nox, noy
    K.sc, K.ox, K.oy = sc, ox, oy
    return psc, pox, poy
  end
  function K.graphics() return G end
  -- the graphics stack's depth now (nil where it can't be told: headless) ; K.unwind(d): popped back to it -- after a
  -- draw that errored between a push and its pop, so its canvas, shader or scissor don't stay in force for the rest
  -- of the frame and the stack doesn't grow a level a frame
  function K.depth(g)
    g = g or G
    local f = g and g.getStackDepth
    if type(f) ~= "function" then return nil end
    local ok, d = pcall(f)
    return ok and tonumber(d) or nil
  end
  function K.unwind(d, g)
    g = g or G
    if not d then return end
    for _ = 1, 64 do
      local now = K.depth(g)
      if not now or now <= d then return end
      g.pop()
    end
  end

  -- ------- moving between screens (DEVELOPMENT.md "Moving between screens"): a screen opened over another comes
  -- in as a drawer from the side while the one under it darkens and gives a little; backing out is the same
  -- backwards. Numbers and kept meshes only: nothing made in a draw.
  --   K.pace(kind) -> seconds, 0.10 .. 0.30: each kind's own length ("push" a screen in, "back" one out, "swipe" a
  --                   value, "tab", "sheet", "pop"), a little different each time it's asked
  --   tr = K.newTurn() ; K.turn(tr, dir, clock, kind): started (dir 1: a screen over this one, -1: back out) ;
  --   K.turning(tr, clock) -> how far, 0 .. 1 eased | nil when still
  --   K.clip(b) .. K.unclip(): nothing drawn past b until then, whatever scissors are set between (they nest)
  --   K.slide(b, dx, dy) .. K.slideEnd(): everything between drawn dx, dy units across, clipped to b
  --   K.mute(true) .. K.mute(false): no hits taken between (the screen underneath)
  --   K.vignette(b, k): b darkened towards its edges, k of the way (the screen underneath)
  --   K.edgeShade(x, y, h, k): the shadow a drawer's left edge at x casts on what's under it
  --   Retro: the same drawer, gliding as smoothly, dressed a Game Boy Advance's way -- K.vignette is a dither,
  --   K.edgeShade the panels' two-line edge and a hard shadow, K.landFlash(b, p) the frame's flash as it lands
  local PACE = { push = 0.25, back = 0.2, swipe = 0.14, tab = 0.16, sheet = 0.2, pop = 0.15 }
  local PACE_VARY = { 1, 0.88, 1.07, 0.94, 1.1, 0.82, 1.03 }
  function K.pace(kind)
    MV.paceI = MV.paceI % #PACE_VARY + 1
    return max(0.1, min(0.3, (PACE[kind] or 0.18) * PACE_VARY[MV.paceI]))
  end
  function K.newTurn() return { dir = 0, at = -10, dur = 0.2, pop = 0 } end
  function K.turn(tr, dir, clock, kind)
    tr.dir, tr.at, tr.dur = dir, clock, K.pace(kind or (dir > 0 and "push" or "back"))
    -- (a screen that came in settles: its own backdrop takes the glass's place, a moment more)
    tr.pop = dir > 0 and K.pace("pop") or 0
  end
  -- -> how far it has moved (0 .. 1, eased), how much of its own backdrop the moving screen shows (0: glass) | nil
  -- when still. One move, nothing joined end to end (glass all the way and then a pop read as two steps: the owner,
  -- 2026-12-11): coming in, its backdrop eases in over the glass from a third of the way through the whole of it
  -- (the glide and tr.pop after), so it's already on its way as the screen lands and done a moment later; going
  -- out, it eases to glass over the first part of the way
  function K.turning(tr, clock)
    if tr.dir == 0 then return nil end
    local t = (clock - tr.at) / tr.dur
    if t < 0 then
      tr.dir = 0
      return nil
    end
    if tr.dir > 0 then
      local u = (clock - tr.at) / (tr.dur + tr.pop)
      if u >= 1 then
        tr.dir = 0
        return nil
      end
      local o = max(0, (u - 0.3) / 0.7)
      return t >= 1 and 1 or K.outCubic(t), o * o * (3 - 2 * o)
    end
    if t >= 1 then
      tr.dir = 0
      return nil
    end
    local o = min(1, t / 0.6)
    return K.outCubic(t), 1 - o * o * (3 - 2 * o)
  end
  -- the glass (the Light / Dark / OLED themes, with canvases and shaders: src/frost.lua, handed in by main.lua): the
  -- screen moving over another is frosted glass over it -- what's under it, blurred, shows through its backdrop --
  -- until it settles and its own backdrop pops in.
  --   K.glassCatch() -> true: what's drawn until K.glassCaught() (the screen underneath) is kept, blurred
  --   K.glassOver(k) .. K.glassOver(nil): the K.backdrop drawn between is that glass, its own at k (0 .. 1) over it
  function K.setMoveFrost(fr) MV.fr = fr end
  function K.glassCatch()
    MV.caught, MV.catching = false, false
    if retroOn or not MV.fr then return false end
    local ok, yes = pcall(MV.fr.begin, G)
    MV.catching = ok and yes == true
    return MV.catching
  end
  function K.glassCaught()
    if not MV.catching then return end
    MV.catching = false
    MV.caught = pcall(MV.fr.finish, G) == true
  end
  function K.glassOver(k) MV.glassK = k end
  -- (the glass's window-sized canvases let go: a window that turns pages, closed -- made again on the next turn)
  function K.glassRelease()
    MV.caught, MV.catching = false, false
    if MV.fr and MV.fr.release then pcall(MV.fr.release) end
  end
  function K.clip(b)
    local x, y, w, h = X(b[1]), Y(b[2]), max(0, b[3] * sc), max(0, b[4] * sc)
    local n = MV.clipN
    if n > 0 then
      local x2, y2 = min(MV.cx[n] + MV.cw[n], x + w), min(MV.cy[n] + MV.ch[n], y + h)
      x, y = max(MV.cx[n], x), max(MV.cy[n], y)
      w, h = max(0, x2 - x), max(0, y2 - y)
    end
    n = n + 1
    MV.clipN, MV.cx[n], MV.cy[n], MV.cw[n], MV.ch[n] = n, x, y, w, h
    G.setScissor(x, y, w, h)
  end
  function K.unclip()
    local n = max(0, MV.clipN - 1)
    MV.clipN = n
    if n > 0 then G.setScissor(MV.cx[n], MV.cy[n], MV.cw[n], MV.ch[n]) else G.setScissor() end
  end
  function K.slide(b, dx, dy)
    K.clip(b)
    local n = MV.slideN + 1
    MV.slideN, MV.sx[n], MV.sy[n] = n, ox, oy
    -- (on whole pixels: text and the retro themes' snapped edges stay sharp while it moves)
    ox, oy = ox + floor(dx * sc + 0.5), oy + floor((dy or 0) * sc + 0.5)
    K.ox, K.oy = ox, oy
  end
  function K.slideEnd()
    local n = MV.slideN
    if n < 1 then return end
    ox, oy = MV.sx[n], MV.sy[n]
    K.ox, K.oy = ox, oy
    MV.slideN = n - 1
    K.unclip()
  end
  -- ------- a finger sideways over a window (win.swipe(phase, dx, x, y), units): "begin" -> true when the window
  -- takes one starting at x, y; then "moved", and "released" or "cancelled". The hosts' half (src/desktop.lua,
  -- src/townmap.lua): t is the finger's own record; its first 4 units say which way it goes, for good -- up or
  -- down stays a scroll. -> true while the finger is a swipe's
  function K.swipeMove(t, win, dx, dy, x, y)
    if not t.axis then
      local ax, ay = math.abs(dx), math.abs(dy)
      if ax <= 4 and ay <= 4 then return false end
      t.axis = "y"
      if win.swipe and ax > ay * 1.3 then
        local ok, took = pcall(win.swipe, "begin", 0, x, y)
        if ok and took then t.axis = "x" end
      end
    end
    if t.axis ~= "x" then return false end
    pcall(win.swipe, "moved", dx, x, y)
    return true
  end
  function K.swipeEnd(t, win, phase, dx, x, y)
    if t.axis ~= "x" then return false end
    if win and win.swipe then pcall(win.swipe, phase, dx, x, y) end
    return true
  end
  -- the window's half: o keeps the page's offset (K.swipeX, for the draw). Let go past 24 units, turn(1 the next |
  -- -1 the one before) -> true when it turned: the new page comes in from that side; else it springs back
  function K.swipeTo(o, phase, dx, clock, turn)
    if phase == "moved" then
      o.dragX = dx
      return
    end
    o.dragX = nil
    local d = phase == "released" and (dx <= -24 and 1 or dx >= 24 and -1) or nil
    o.slideFrom, o.slideAt = d and turn(d) and d * 48 or dx, clock
  end
  function K.swipeX(o, clock)
    if o.dragX then return o.dragX end
    if not o.slideAt then return 0 end
    local e = K.outCubic((clock - o.slideAt) / 0.22)
    if e >= 1 then return 0 end
    return o.slideFrom * (1 - e)
  end
  function K.mute(on) MV.mute = max(0, MV.mute + (on and 1 or -1)) end
  -- (the vignette: a ring of black from clear in the middle to dark at the edges, over an even dim; the edge's
  -- shade a strip from clear to dark. Flat without meshes and in the retro themes)
  -- (retro: no soft dim -- a dither over the screen underneath, one pixel in four, then a checkerboard once the
  -- drawer is most of the way over it; two 2 x 2 pictures repeated through one kept quad, half a unit a dot. Flat
  -- without pictures. None at all under the drawer's last quarter: the glide eases, so a drawer backing out is
  -- all but gone long before its move ends, and a dither held until then popped off after it -- the owner,
  -- 2026-12-11)
  local function dither(b, k)
    if k <= MV.DITHER_OFF then return end
    if MV.d25 == nil then
      MV.d25 = false
      local li = love and love.image
      if li and li.newImageData and G.newImage and G.newQuad then
        local ok = pcall(function()
          local function make(both)
            local d = li.newImageData(2, 2)
            d:setPixel(0, 0, 1, 1, 1, 1)
            d:setPixel(1, 0, 1, 1, 1, 0)
            d:setPixel(0, 1, 1, 1, 1, 0)
            d:setPixel(1, 1, 1, 1, 1, both and 1 or 0)
            local im = G.newImage(d)
            im:setWrap("repeat", "repeat")
            im:setFilter("nearest", "nearest")
            return im
          end
          MV.d25, MV.d50, MV.dq = make(false), make(true), G.newQuad(0, 0, 2, 2, 2, 2)
        end)
        if not ok then MV.d25 = false end
      end
    end
    if not MV.d25 then
      G.setColor(0, 0, 0, 0.3 * k * fade)
      return box("fill", b, 0)
    end
    local s = max(1, floor(sc * 0.5 + 0.5))
    local x0, y0 = floor(X(b[1]) + 0.5), floor(Y(b[2]) + 0.5)
    MV.dq:setViewport(0, 0, (floor(X(b[1] + b[3]) + 0.5) - x0) / s, (floor(Y(b[2] + b[4]) + 0.5) - y0) / s)
    G.setColor(0, 0, 0, (darkN and hold == 0 and 0.8 or 0.62) * fade)
    G.draw(k > 0.6 and MV.d50 or MV.d25, MV.dq, x0, y0, 0, s, s)
  end
  function K.vignette(b, k)
    if k <= 0 then return end
    if retroOn then return dither(b, k) end
    G.setColor(0, 0, 0, 0.3 * k * fade)
    box("fill", b, 0)
    if MV.vig == nil then
      local v = {}
      for i = 0, 40 do
        local t = i / 40 * 2 * math.pi
        local c, s = math.cos(t), math.sin(t)
        local r = 0.5 / max(math.abs(c), math.abs(s))
        v[#v + 1] = { 0.5 + c * r, 0.5 + s * r, 0, 0, 0, 0, 0, 1 }
        v[#v + 1] = { 0.5 + c * 0.24, 0.5 + s * 0.24, 0, 0, 0, 0, 0, 0 }
      end
      local ok, m = pcall(G.newMesh, v, "strip", "static")
      MV.vig = ok and m or false
    end
    if not MV.vig then return end
    G.setColor(1, 1, 1, 0.55 * k * fade)
    G.draw(MV.vig, X(b[1]), Y(b[2]), 0, b[3] * sc, b[4] * sc)
  end
  function K.edgeShade(x, y, h, k)
    if k <= 0 then return end
    if retroOn then
      -- (retro: the drawer's own edge -- the panels' two lines, dark outside and light inside -- and a hard shadow
      -- a unit wide beside it, a unit down)
      local d = max(1, floor(sc + 0.5))
      local lw = max(1, floor(sc * 0.4 + 0.5))
      local x0, y0, hh = floor(X(x) + 0.5), floor(Y(y) + 0.5), floor(h * sc + 0.5)
      G.setColor(0, 0, 0, P.shade * fade)
      G.rectangle("fill", x0 - lw - d, y0 + d, d, hh - d)
      raw(P.line)
      G.rectangle("fill", x0 - lw, y0, lw, hh)
      raw(P.lineHi)
      G.rectangle("fill", x0, y0, lw, hh)
      return
    end
    if MV.edge == nil then
      local ok, m = pcall(G.newMesh, { { 0, 0, 0, 0, 0, 0, 0, 0 }, { 1, 0, 0, 0, 0, 0, 0, 1 },
                                       { 1, 1, 0, 0, 0, 0, 0, 1 }, { 0, 1, 0, 0, 0, 0, 0, 0 } }, "fan", "static")
      MV.edge = ok and m or false
    end
    if not MV.edge then return end
    G.setColor(1, 1, 1, 0.38 * k * fade)
    G.draw(MV.edge, X(x - 7), Y(y), 0, 7 * sc, h * sc)
  end
  -- (retro: a screen that has just landed -- `p` 0 .. 1 through its settling -- flashes its frame, light, for the
  -- first half: the beat the glass themes get from their backdrop popping in)
  function K.landFlash(b, p)
    if not retroOn or p >= 0.8 then return end
    local lw = max(1, floor(sc * 0.6 + 0.5))
    local x0, y0 = floor(X(b[1]) + 0.5), floor(Y(b[2]) + 0.5)
    local x1, y1 = floor(X(b[1] + b[3]) + 0.5), floor(Y(b[2] + b[4]) + 0.5)
    raw(P.panelHi)
    G.rectangle("fill", x0, y0, x1 - x0, lw)
    G.rectangle("fill", x0, y1 - lw, x1 - x0, lw)
    G.rectangle("fill", x0, y0, lw, y1 - y0)
    G.rectangle("fill", x1 - lw, y0, lw, y1 - y0)
  end

  -- ------- pieces

  -- the W: four slanted strokes folded like a ribbon (the outer two in `accent`, the inner two
  -- lighter, under them), over a soft glow; centred on cx, cy (window pixels), `size` wide
  local STROKES = { { 0, 0.25, 0, 1 }, { 0.25, 0.5, 1, 0.3 }, { 0.5, 0.75, 0.3, 1 }, { 0.75, 1, 1, 0 } }
  local STROKE_ORDER, OUTER = { 2, 3, 1, 4 }, { 1, 4 }
  local logoQuad = { 0, 0, 0, 0, 0, 0, 0, 0 }
  local lw, lh, lx0, ly0, lth, lslant
  local function quad(sx)
    local span = lw - lth - lslant
    local ax, ay = lx0 + sx[1] * span + (1 - sx[3]) * lslant, ly0 + sx[3] * lh
    local bx, by = lx0 + sx[2] * span + (1 - sx[4]) * lslant, ly0 + sx[4] * lh
    local q = logoQuad
    q[1], q[2], q[3], q[4], q[5], q[6], q[7], q[8] = ax, ay, ax + lth, ay, bx + lth, by, bx, by
    return q
  end
  function K.drawLogo(cx, cy, size, accent, a, soft)
    if a <= 0 then return end
    lw, lh = size, size * 0.62
    lx0, ly0 = cx - lw / 2, cy - lh / 2
    lth, lslant = lw * 0.17, lw * 0.07
    soft = soft or light(accent, 0.45)
    for i = 3, 1, -1 do
      G.setColor(accent[1] / 255, accent[2] / 255, accent[3] / 255, 0.07 * a)
      G.push()
      G.translate(cx, cy)
      G.scale(1 + i * 0.07, 1 + i * 0.1)
      G.translate(-cx, -cy)
      for _, sx in ipairs(STROKES) do G.polygon("fill", quad(sx)) end
      G.pop()
    end
    G.setColor(0, 0, 0, 0.3 * a)
    G.push()
    G.translate(size * 0.02, size * 0.03)
    for _, sx in ipairs(STROKES) do G.polygon("fill", quad(sx)) end
    G.pop()
    for _, i in ipairs(STROKE_ORDER) do
      local c = (i == 1 or i == 4) and accent or soft
      G.setColor(c[1] / 255, c[2] / 255, c[3] / 255, a)
      G.polygon("fill", quad(STROKES[i]))
    end
    G.setColor(1, 1, 1, 0.35 * a)
    G.setLineWidth(max(1, size * 0.012))
    for _, i in ipairs(OUTER) do
      local q = quad(STROKES[i])
      G.line(q[1], q[2], q[7], q[8])
    end
  end

  -- the button hints: { { key, words }, ... } in `hb` (units), wrapping onto more lines; centred
  -- when `center`; keyInk the key caps' letters
  -- the hints along a screen's foot: each a button and what it does. The button is the player's own on what they're
  -- playing with (src/hint_keys.lua, handed in by main.lua: K.setHintKeys) -- on a keyboard the key it's bound to
  -- as a keycap (square, with its side showing under it; an arrow key its arrow, all four the arrow keys' block);
  -- on a controller that button's shape (a round face button, the D-pad's cross with its arms lit, a flat bar for
  -- a shoulder, a pill for START / SELECT) -- so a key and a button never look alike; on the touch pad, or for a
  -- label that names no button, the plain cap with the label. A label names its buttons: A, B, L R, ^ v, < >, +,
  -- START, SELECT (HINT_IDS)
  function K.setHintKeys(fn) MV.hk = fn end
  -- are the hints shown at all (the option Button Hints, playing by touch: main.lua's fn()); hosts give their strip
  -- to the window while they're not
  function K.setHintsShown(fn) MV.hkShown = fn end
  function K.hintsShown() return MV.hkShown == nil or MV.hkShown() ~= false end
  local HN = {}
  function HN.fill(keyFill, k)
    if darkN and hold == 0 then
      -- (dark: a faint light cap, so it shows on any dark bar, OLED's black too)
      hold = hold + 1
      col(WHITE, 0.16 * k)
      hold = hold - 1
    else
      col(keyFill or WHITE, 0.9 * k)
    end
  end
  function HN.arrow(cx, cy, s, dir, c)
    ink(c)
    G.setLineWidth(max(1, s * 0.22 * sc))
    local h, d = s * 0.5 * sc, s * 0.3 * sc
    local x, y = X(cx), Y(cy)
    if dir == "up" then G.line(x - h, y + d, x, y - d, x + h, y + d)
    elseif dir == "down" then G.line(x - h, y - d, x, y + d, x + h, y - d)
    elseif dir == "left" then G.line(x + d, y - h, x - d, y, x + d, y + h)
    else G.line(x - d, y - h, x + d, y, x - d, y + h) end
  end
  -- (a keycap: its side under it -- a darker shade of the cap, on a light bar or a dark one -- its top a square
  -- with a fine edge)
  function HN.cap(x, y, w, h, keyInk, keyFill)
    local side = R(x, y + h * 0.2, w, h * 0.8)
    G.setColor(0, 0, 0, 0.34 * fade)
    box("fill", side, 1.4)
    HN.fill(keyFill, 0.5)
    box("fill", side, 1.4)
    HN.fill(keyFill, 1)
    box("fill", R(x, y, w, h * 0.84), 1.4)
    ring(R(x, y, w, h * 0.84), 1.4, keyInk, 0.3, 0.3)
  end
  function HN.keyW(s) return max(8, width(s, 4.3) + 4.4) end
  -- one button of a label -> its width; drawn at x, y when `draw`
  function HN.one(id, dev, N, x, y, keyInk, keyFill, draw)
    if dev == "keys" then
      local dir, s = N.arrow[id], N.key[id]
      local w = dir and 8 or HN.keyW(s)
      if draw then
        HN.cap(x, y, w, 8, keyInk, keyFill)
        if dir then HN.arrow(x + w / 2, y + 3.4, 3, dir, keyInk)
        else text(s, x, y + 0.9, 4.3, keyInk, "center", w) end
      end
      return w
    end
    local kind, s = N.kind[id], N.pad[id]
    if kind == "face" then
      if draw then
        HN.fill(keyFill, 1)
        G.circle("fill", X(x + 4), Y(y + 4), 4 * sc)
        ink(keyInk, 0.6)
        G.setLineWidth(max(1, 0.5 * sc))
        G.circle("line", X(x + 4), Y(y + 4), 3.7 * sc)
        K.bold(s, x, y + 1.25, 4.6, keyInk, "center", 8)
      end
      return 8
    elseif kind == "dpad" then
      if draw then
        local cx, cy = x + 4, y + 4
        HN.fill(keyFill, 1)
        box("fill", R(cx - 1.5, y, 3, 8), 0.7)
        box("fill", R(x, cy - 1.5, 8, 3), 0.7)
        local arm = N.arm[id]
        ink(keyInk, 0.9)
        if arm == "up" then box("fill", R(cx - 1, y + 0.5, 2, 2.4), 0.4)
        elseif arm == "down" then box("fill", R(cx - 1, y + 5.1, 2, 2.4), 0.4)
        elseif arm == "left" then box("fill", R(x + 0.5, cy - 1, 2.4, 2), 0.4)
        else box("fill", R(x + 5.1, cy - 1, 2.4, 2), 0.4) end
      end
      return 8
    elseif kind == "shoulder" then
      local w = max(11, width(s, 4.2) + 6)
      if draw then
        local b = R(x, y + 0.9, w, 6.2)
        HN.fill(keyFill, 1)
        box("fill", b, 1.6)
        ring(b, 1.6, keyInk, 0.6, 0.45)
        K.bold(s, x, y + 0.9 + (6.2 - 4.2 * 1.2) / 2, 4.2, keyInk, "center", w)
      end
      return w
    end
    -- (a pill: START, SELECT, a button with no shape of its own)
    local w = max(10, width(s or "?", 3.5) + 5.5)
    if draw then
      local b = R(x, y + 1.2, w, 5.6)
      HN.fill(keyFill, 1)
      box("fill", b, 2.8)
      ring(b, 2.8, keyInk, 0.6, 0.45)
      text(s or "?", x, y + 1.2 + (5.6 - 3.5 * 1.2) / 2, 3.5, keyInk, "center", w)
    end
    return w
  end
  -- a hint's key (label: the spec's "A", "L R", "^ v" ...) -> its width; drawn at x, y when `draw`
  function HN.key(label, x, y, keyInk, keyFill, draw)
    local ids = MV.HINT_IDS[label]
    local dev, N
    if ids and MV.hk then
      if MV.hkOn then dev, N = MV.hkDev, MV.hkN else dev, N = MV.hk() end
    end
    -- (every button of it must be known on this device: else the plain cap)
    if dev then
      for i = 1, #ids do
        local id = ids[i]
        if dev == "keys" then
          if not N.key[id] then dev = nil break end
        elseif not N.kind[id] then
          dev = nil
          break
        end
      end
    end
    if not dev then
      local kw = max(8, width(label, 4.5) + 4)
      if draw then
        HN.fill(keyFill, 1)
        box("fill", R(x, y, kw, 8), 4)
        text(label, x, y + 1.4, 4.5, keyInk, "center", kw)
      end
      return kw
    end
    local n = #ids
    if dev == "pad" then
      -- (directions all on the D-pad: one cross, those arms lit)
      local all = n > 1
      for i = 1, n do if N.kind[ids[i]] ~= "dpad" then all = false end end
      if all then
        if draw then
          HN.one(ids[1], dev, N, x, y, keyInk, keyFill, true)
          ink(keyInk, 0.9)
          local cx, cy = x + 4, y + 4
          for i = 2, n do
            local arm = N.arm[ids[i]]
            if arm == "up" then box("fill", R(cx - 1, y + 0.5, 2, 2.4), 0.4)
            elseif arm == "down" then box("fill", R(cx - 1, y + 5.1, 2, 2.4), 0.4)
            elseif arm == "left" then box("fill", R(x + 0.5, cy - 1, 2.4, 2), 0.4)
            else box("fill", R(x + 5.1, cy - 1, 2.4, 2), 0.4) end
          end
        end
        return 8
      end
    elseif n == 4 then
      -- (all four on the arrow keys: their block, the up key over the other three)
      local all = true
      for i = 1, n do if not N.arrow[ids[i]] then all = false end end
      if all then
        local kw, kh, g = 3.8, 3.8, 0.4
        if draw then
          for i = 1, n do
            local dir = N.arrow[ids[i]]
            local kx = x + (dir == "left" and 0 or (dir == "right" and 2 * (kw + g) or kw + g))
            local ky = y + (dir == "up" and 0 or kh + g)
            HN.cap(kx, ky, kw, kh, keyInk, keyFill)
            HN.arrow(kx + kw / 2, ky + kh * 0.4, 1.7, dir, keyInk)
          end
        end
        return kw * 3 + g * 2
      end
    end
    local w = 0
    for i = 1, n do
      if i > 1 then w = w + 1 end
      w = w + HN.one(ids[i], dev, N, x + w, y, keyInk, keyFill, draw)
    end
    return w
  end
  -- (a list's width on one line, as K.hints lays it out)
  -- (the device and its names asked once for a whole row of hints: each key asked again was the engine's inputs
  -- looked through again, twice a key. -> whether this call asked, to let go after)
  local function hkHold()
    if MV.hkOn or not MV.hk then return false end
    MV.hkDev, MV.hkN = MV.hk()
    MV.hkOn = true
    return true
  end
  function K.hintsWidth(list)
    local own = hkHold()
    local n = 0
    for i = 1, #list do
      local h = list[i]
      n = n + HN.key(h[1], 0, 0, nil, nil, false) + 2 + width(h[2], 5) + 6
    end
    if own then MV.hkOn = false end
    return n - 6
  end
  function K.hints(list, hb, keyInk, center, wordColor, keyFill)
    local own = hkHold()
    -- (a row too narrow for its one line: the whole line a little smaller, so its last one -- the way back -- shows)
    if hb[4] < 18 then
      local need = K.hintsWidth(list)
      if need > hb[3] then
        local k = max(0.66, hb[3] / (need + 0.5))
        local s0, x0, y0 = sc, ox, oy
        local bx, by, bw, bh = hb[1], hb[2], hb[3], hb[4]
        sc = s0 * k
        ox, oy = x0 + bx * s0 - bx * sc, y0 + (by + 4 * (1 - k)) * s0 - by * sc
        K.sc, K.ox, K.oy = sc, ox, oy
        hb = R(bx, by, bw / k, bh)
        local ok, err = pcall(HN.row, list, hb, keyInk, center, wordColor, keyFill)
        sc, ox, oy = s0, x0, y0
        K.sc, K.ox, K.oy = sc, ox, oy
        if own then MV.hkOn = false end
        if not ok then error(err, 0) end
        return
      end
    end
    HN.row(list, hb, keyInk, center, wordColor, keyFill)
    if own then MV.hkOn = false end
  end
  function HN.row(list, hb, keyInk, center, wordColor, keyFill)
    local hx, hy = hb[1], hb[2]
    if center then hx = hb[1] + max(0, (hb[3] - K.hintsWidth(list)) / 2) end
    for _, h in ipairs(list) do
      local kw = HN.key(h[1], 0, 0, nil, nil, false)
      local tw = width(h[2], 5)
      if hx > hb[1] and hx + kw + 2 + tw > hb[1] + hb[3] then hx, hy = hb[1], hy + 10 end
      if hy + 8 <= hb[2] + hb[4] + 0.5 then
        HN.key(h[1], hx, hy, keyInk, keyFill, true)
        if wordColor then
          text(h[2], hx + kw + 2, hy + 1.2, 5, wordColor)
        else
          K.label(h[2], hx + kw + 2, hy + 1.2, 5, WHITE)
        end
      end
      hx = hx + kw + 2 + tw + 6
    end
  end

  -- a quiet line of small words at the foot of a page (`foot`: the page's lower edge), on two rows where it's too
  -- long for one (upright at a phone's text size: rather two rows than words drawn small) -> the height it took, for
  -- what's above it to leave
  function K.footNote(s, x, foot, w, c)
    local size = 3.5
    local row = 4.6 * K.textScale()
    local rows = width(s, size) > w and 2 or 1
    if rows == 1 then
      text(s, x, foot - row - 1.2, size, c, "center", w, 0.72)
    else
      -- (at the size it's drawn at, or `text` would shrink it back to one row)
      local was, big = overTS, eff(K.fit(s, size, w * 1.9))
      overTS = 1
      text(s, x, foot - row * 2 - 1.2, big, c, "center", w, 0.72)
      overTS = was
    end
    return row * rows + 0.6
  end

  -- a toast pill near the foot of `area` (units): state = { text, bad, t }; -> false once gone
  function K.toast(state, clock, area, badColor, goodColor, ink)
    K.auditLayer()
    local age = clock - state.t
    local a = age < 2.2 and min(1, age / 0.15 + 0.01) or max(0, 1 - (age - 2.2) / 0.4)
    if a <= 0 then return false end
    local tw2 = min(area[3] - 10, width(state.text, 5.5) + 20)
    local tb = R(area[1] + (area[3] - tw2) / 2, area[2] + area[4] - 17 + (1 - min(1, age / 0.15)) * 4, tw2, 12)
    local rad = shapeOn == "johto" and K.corner(12) or 6
    K.shadow(tb, rad, 1, 0.25 * a)
    col(state.bad and badColor or ink, 0.94 * a)
    box("fill", tb, rad)
    col(state.bad and WHITE or goodColor, a)
    G.circle("fill", X(tb[1] + 6.5), Y(tb[2] + 6), 1.8 * sc)
    local fs = K.fit(state.text, 5.5, tb[3] - 14)
    text(state.text, tb[1] + 6, tb[2] + 2.6 + (5.5 - fs) * 0.5, fs, WHITE, "center", tb[3] - 8, a)
    return true
  end

  -- ------- the windows' look (macOS / iOS): one palette and the controls every window shares

  local UI = {
    label = { 28, 28, 30 }, secondary = { 92, 95, 110 }, tertiary = { 134, 138, 154 },
    separator = { 60, 60, 67, 0.16 }, grouped = { 242, 242, 247 }, card = { 255, 255, 255 },
    sidebar = { 232, 232, 237 }, fill = { 118, 118, 128, 0.13 }, fillOn = { 118, 118, 128, 0.22 },
    accent = { 10, 132, 255 }, red = { 255, 59, 48 }, green = { 52, 199, 89 }, orange = { 255, 149, 0 },
    yellow = { 255, 189, 46 }, toolbar = { 252, 252, 253 }, toolbarFoot = { 240, 240, 244 },
    accentSoft = { 10, 132, 255, 0.13 }, hud = { 36, 36, 40 },
  }
  K.UI = UI

  -- text a touch heavier (drawn twice, under a pixel apart): titles, the chosen segment
  function K.bold(s, x, y, size, c, align, w, a)
    if hasBold() then
      heavy = true
      local ok, f = pcall(text, s, x, y, size, c, align, w, a)
      heavy = false
      if not ok then error(f, 0) end
      return f
    end
    text(s, x, y, size, c, align, w, a)
    -- (retro: texts sit on whole pixels, so the second a whole one along)
    return text(s, x + (retroOn and 1 or 0.55) / sc, y, size, c, align, w, a)
  end
  -- (K.bold's own width: the SemiBold runs a little wider than K.width's face)
  function K.boldWidth(s, size)
    heavy = hasBold()
    local ok, w = pcall(width, s, size)
    heavy = false
    return ok and w or 0
  end
  -- a one-pixel rule (a list's separator), across or down
  function K.hairline(x, y, w, c, a)
    ink(c or UI.separator, a)
    G.rectangle("fill", X(x), floor(Y(y)), w * sc, max(1, 0.25 * sc))
  end
  function K.vline(x, y, h, c, a)
    ink(c or UI.separator, a)
    G.rectangle("fill", floor(X(x)), Y(y), max(1, 0.25 * sc), h * sc)
  end
  -- a chevron `s` units tall centred on cx, cy: dir 1 right, -1 left, 2 down
  function K.chevron(cx, cy, s, c, dir, a)
    ink(c, a)
    G.setLineWidth(max(1, s * 0.17 * sc))
    local h, d = s * 0.5, s * 0.28
    local x, y = X(cx), Y(cy)
    if dir == 2 then
      G.line(x - h * sc, y - d * sc, x, y + d * sc, x + h * sc, y - d * sc)
    else
      G.line(x - dir * d * sc, y - h * sc, x + dir * d * sc, y, x - dir * d * sc, y + h * sc)
    end
  end
  -- a white rounded card on the grouped ground
  function K.card(b, rad)
    col(UI.card)
    box("fill", b, rad or 4)
    if retroOn then
      raw((hold > 0 and RP[3] or P).lineLo)
      frameLine(b, 0, max(1, floor(sc * 0.25 + 0.5)))
    end
  end
  -- a screen's title on a slanted plate in the accent, white, two slanted stripes after it (the glass themes):
  -- K.titlePlate(title, x, y, w, h, size, align) -> true, the plate's right end ; in w from x, at the left or
  -- ("center") in its middle; false in the Retro themes and where there's no room: the caller writes its title
  function K.titlePlate(title, x, y, w, h, size, align)
    if (retroOn and not K.look()) or not title or title == "" then return false end
    local lean = h * 0.36
    local fs = K.fit(title, size, w - lean * 2 - 14)
    local tw = width(title, fs)
    local pw = tw + 7 + lean
    if pw + 8 > w then return false end
    local px = align == "center" and x + (w - pw) / 2 or x
    local lk = K.look()
    if lk then
      local c = K.accented(UI.accent)
      pw = lk.width(title, fs) + 9 + lean
      if pw + 8 > w then fs = fs * (w - 17 - lean) / (pw - 9 - lean) pw = w - 8 end
      px = align == "center" and x + (w - pw) / 2 or x
      hold = hold + 1
      if shapeOn == "johto" then K.echo(px + pw - lean * 0.5, y + 0.4, h, c)
      elseif not shapeOn then
        raw(c, 0.6)
        slant(R(px + pw - lean * 0.5 + 1.6, y + 0.6, 2.6 + lean, h), lean)
        raw(c, 0.3)
        slant(R(px + pw - lean * 0.5 + 5.6, y + 0.6, 1.6 + lean, h), lean)
      end
      hold = hold - 1
      if shapeOn == "unova" then MV.stepLine(px + pw, y, h, align ~= "center" and x + w or px + pw + 26, c) end
      lk.box(R(px + lean * 0.5, y, pw - lean, h), 1.6, c, c, c, 0, 1.3, shapeOn ~= "unova" and 0.36 or 0, 1, 1.1, 0.88)
      lk.word(title, px, y + h / 2, fs, c, "center", pw, pw - 6 - lean)
      return true, px + pw + 7
    end
    col(UI.accent, 0.45)
    slant(R(px + pw - lean + 1.4, y, 2.2 + lean, h), lean)
    col(UI.accent, 0.2)
    slant(R(px + pw - lean + 5, y, 1.4 + lean, h), lean)
    col(UI.accent)
    slant(R(px, y, pw, h), lean)
    K.bold(title, px + lean * 0.5 + 3.5, y + (h - fs * 1.2) / 2, fs, WHITE)
    return true, px + pw + 7
  end
  -- a list row's highlight: the accent while its list has the focus, grey when it doesn't
  function K.selection(b, focused, rad, c) return K.chosen(b, rad or 2.5, c, focused) end
  -- K.deep(c) -> c, dark enough for white words on it (3.4 to 1 ; kept per colour)
  local deepOf = setmetatable({}, { __mode = "k" })
  local function linear(v)
    v = v / 255
    return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
  end
  function K.deep(c)
    local got = deepOf[c]
    if got and got[4] == c[1] and got[5] == c[2] and got[6] == c[3] then return got end
    got = got or {}
    got[1], got[2], got[3], got[4], got[5], got[6] = c[1], c[2], c[3], c[1], c[2], c[3]
    for _ = 1, 60 do
      if 1.05 / (0.2126 * linear(got[1]) + 0.7152 * linear(got[2]) + 0.0722 * linear(got[3]) + 0.05) >= 3.4 then break end
      got[1], got[2], got[3] = got[1] * 0.97, got[2] * 0.97, got[3] * 0.97
    end
    deepOf[c] = got
    return got
  end
  -- what's chosen, the same on every screen. K.chosen(b, rad, c, here, kind) -> the ink of everything on it (nil: its
  -- own). here: the cursor is on it, a filled key in c (nil: the screen's colour) with white words ; else it's still
  -- chosen while a menu over it or another pane is used: tinted, a bar at both ends. kind: nil a row ; "cell" one that
  -- stands on a picture (a white line round it) ; "card" ; "night" a row on a dark pane in any theme
  function K.chosen(b, rad, c, here, kind)
    c = c or UI.accent
    if here then
      c = K.deep(K.accented(c))
      if not (MV.look and K.look() and K.look().plate(b, rad, c)) then
        col(c)
        box("fill", b, rad)
        shine(b)
      end
      if kind == "cell" then ring(b, rad, WHITE, 1, 0.8) end
      return WHITE
    end
    col(c, (darkN or kind == "night") and 0.36 or kind and 0.3 or 0.2)
    box("fill", b, rad)
    if kind == "cell" then
      ring(b, rad, WHITE, 0.95, 0.6)
      return nil
    end
    local top = min(2, b[4] * 0.2)
    col(c, 1)
    box("fill", R(b[1] + 0.5, b[2] + top, 1, b[4] - top * 2), 0.5)
    box("fill", R(b[1] + b[3] - 1.5, b[2] + top, 1, b[4] - top * 2), 0.5)
    return nil
  end
  -- the keyboard-focus ring macOS draws round a control
  function K.focusRing(b, rad, a)
    if K.look() then
      -- (breathing out from the control)
      local o = 1.1 + 0.35 * math.sin((K.t or 0) * 5)
      if shapeOn then return MV.shapeRing(b, rad or 0, o, a or 1) end
      ring(R(b[1] - o, b[2] - o, b[3] + o * 2, b[4] + o * 2), (rad or 0) + o, UI.accent, a or 1, 1)
      return
    end
    ring(R(b[1] - 1, b[2] - 1, b[3] + 2, b[4] + 2), (rad or 0) + 1, UI.accent, (a or 1) * 0.6, 0.9)
  end
  -- a capsule button: style "accent" | "danger" (filled) | "gray" (a grey fill, dark words) |
  -- "tinted" (a pale accent fill, accent words); `focused` rings it
  function K.button(b, label, style, focused, size)
    local rad = min(b[4] / 2, 3.2)
    local lk = K.look()
    if lk then
      local strong = style == "accent" or style == "danger"
      local c = style == "danger" and UI.red or (strong or style == "tinted") and K.accented(UI.accent) or MV.slate()
      if focused then K.focusRing(b, rad) end
      local h = lk.key(b, rad, c, 1)
      size = size or 4.6
      if MV.tall and b[4] >= 12 then size = max(size, 5.6) end
      lk.word(label, b[1], b[2] + h / 2, lk.fit(label, size, b[3] - 5), c, "center", b[3])
      return
    end
    if style == "accent" or style == "danger" then
      col(style == "danger" and UI.red or UI.accent)
    elseif style == "tinted" then
      col(UI.accentSoft)
    else
      col(UI.fill)
    end
    box("fill", b, rad)
    if retroOn then
      -- (retro: a hard edge -- a filled one's its own colour darker, a plain one's the frame line)
      if style == "accent" or style == "danger" then G.setColor(0, 0, 0, 0.38 * fade)
      else raw((hold > 0 and RP[3] or P).line, 0.7) end
      frameLine(b, 0, max(1, floor(sc * 0.3 + 0.5)))
    end
    if focused then K.focusRing(b, rad) end
    -- (a filled one under the focus: the slanted light crossing it)
    if focused and (style == "accent" or style == "danger") then shine(R(b[1] + rad, b[2], b[3] - rad * 2, b[4])) end
    size = size or 4.6
    if MV.tall and b[4] >= 12 then size = max(size, 5.6) end
    local fs = K.fit(label, size, b[3] - 3)
    local ink = (style == "accent" or style == "danger") and WHITE or (style == "tinted" and UI.accent or UI.label)
    K.bold(label, b[1], b[2] + (b[4] - fs * 1.2) / 2, fs, ink, "center", b[3])
  end
  -- the parts every screen's top is made of, the same everywhere: a pill (Close, Sort, Classic; `back`: a way back,
  -- an arrow before its word) and a round arrow (the one before, the one after). On a phone upright they're
  -- MV.NAV tall, a thumb's; else as tall as the screen asks. K.navH(h) -> their height ; K.pillW(label, h, back)
  -- ; K.pill(label, x, y, h, kind, arg, back, on) -> its width ; K.arrowPill(dir, x, y, h, kind, arg, off): dir
  -- "up" | "down" | "left" | "right", `off` nowhere to go
  MV.NIGHT = { { 46, 52, 74 }, { 62, 70, 96 } }
  MV.OFF, MV.OFF_DARK = { 176, 184, 202 }, { 98, 104, 126 }
  MV.SLATE = { 118, 128, 156 }
  K.SLATE = MV.SLATE
  -- (a plain key's colour, a tab board's two: each theme's own)
  MV.PLAIN = { [5] = { 222, 146, 30 }, [6] = { 112, 132, 170 }, [7] = { 72, 68, 106 }, [8] = { 74, 82, 104 } }
  MV.BOARD = { [5] = { { 54, 60, 68 }, { 78, 87, 94 } }, [6] = { { 20, 28, 50 }, { 36, 48, 78 } },
               [7] = { { 10, 11, 16 }, { 30, 33, 43 } }, [8] = { { 36, 40, 52 }, { 62, 68, 86 } } }
  function MV.slate() return MV.PLAIN[themeN] or MV.SLATE end
  K.slate = MV.slate
  -- (Black / White: the line that runs on from a title's plate, low, then up a step on a slant and on)
  function MV.stepLine(x, y, h, x1, c)
    local c1 = darkN and light(c, 0.35) or c
    local y0, y1, m = y + h - 0.2, y + h * 0.42, x + (x1 - x) * 0.34
    if x1 - x < h then return end
    m = min(m, x1 - h * 0.6)
    raw(c1, 0.95)
    G.setLineWidth(max(1, 0.6 * sc))
    G.line(X(x - 1.5), Y(y0), X(m), Y(y0), X(m + (y0 - y1)), Y(y1), X(x1), Y(y1))
  end
  -- HeartGold / SoulSilver's plates: two arcs off a round right end (at x, y down h), a Pokegear's signal
  function K.echo(x, y, h, c, a)
    for i = 1, 2 do
      raw(c, (a or 1) * (i == 1 and 0.7 or 0.35))
      local w = h * (i == 1 and 0.16 or 0.1)
      box("fill", R(x + h * (i == 1 and 0.14 or 0.42), y, w, h), w / 2)
    end
  end
  -- the ring round what's chosen: HeartGold / SoulSilver's red one with a white line in it ; Black / White's, a lit
  -- line with a fainter one round it
  MV.RED = { 240, 58, 52 }
  function MV.shapeRing(b, rad, o, a)
    if shapeOn == "johto" then
      -- (round a squared key; a circle's stays one)
      if b[4] < 20 and rad < min(b[3], b[4]) * 0.49 then rad = min(rad, b[4] * 0.26) end
      raw(MV.RED, a)
      G.setLineWidth(max(1, 1.25 * sc))
      box("line", R(b[1] - o, b[2] - o, b[3] + o * 2, b[4] + o * 2), rad + o)
      raw(WHITE, a * 0.85)
      G.setLineWidth(max(1, 0.4 * sc))
      box("line", R(b[1] - o + 0.75, b[2] - o + 0.75, b[3] + o * 2 - 1.5, b[4] + o * 2 - 1.5), max(0, rad + o - 0.75))
      return
    end
    local c = darkN and light(K.accented(UI.accent), 0.62) or K.accented(UI.accent)
    rad = max(rad, min(6, b[4] * 0.34))
    raw(c, a * 0.28)
    G.setLineWidth(max(1, 2.2 * sc))
    box("line", R(b[1] - o - 0.4, b[2] - o - 0.4, b[3] + o * 2 + 0.8, b[4] + o * 2 + 0.8), rad + o)
    raw(c, a)
    G.setLineWidth(max(1, 0.7 * sc))
    box("line", R(b[1] - o, b[2] - o, b[3] + o * 2, b[4] + o * 2), rad + o)
  end
  -- K.key(b, label, c, on, focused, size) -> true: a glossy key in c (nil: slate), its lip inside b, `label` in the
  -- display face (nil: the caller writes on it) ; off, a pale key asleep. false without the look: the caller's own
  function K.key(b, label, c, on, focused, size)
    local lk = K.look()
    if not lk then return false end
    local rad = min(b[4] / 2, 3.4)
    c = on == false and (darkN and MV.OFF_DARK or MV.OFF) or c and K.accented(c) or MV.slate()
    if focused then K.focusRing(b, rad) end
    local h = lk.key(b, rad, c, 1)
    if label then lk.word(label, b[1], b[2] + h / 2, lk.fit(label, size or 4.6, b[3] - 5), c, "center", b[3], nil, on == false and 0.7 or 1) end
    return true
  end
  -- K.cap(b, plain, go) -> true: a keyboard's key (a letter's; else Delete's, space's; `go` in the accent)
  MV.CAP = {
    light = { 232, 235, 243 }, lightGrey = { 184, 190, 206 }, dark = { 116, 124, 152 }, darkGrey = { 82, 88, 110 },
  }
  function K.cap(b, plain, go)
    local lk = K.look()
    if not lk then return false end
    local f = MV.CAP
    return lk.key(b, 2, go and K.accented(UI.accent) or (darkN and (plain and f.dark or f.darkGrey)
      or (plain and f.light or f.lightGrey)), 1) ~= false
  end
  -- K.plate(b, rad, c, a) -> true: a bevelled plate over a pane, in c (a chosen row) ; false without the look
  function K.plate(b, rad, c, a)
    local lk = K.look()
    return lk ~= nil and lk.plate(b, rad, K.accented(c), a)
  end
  -- K.hero(b, rad, r, g, bl), K.cell(b, rad, on, edge), K.night(b, rad, edge, tint) (src/look.lua) -> true ; false
  -- without the look: the caller's own
  function K.hero(b, rad, r, g, bl) local lk = MV.look return lk ~= nil and lk.hero(b, rad, r, g, bl) end
  function K.cell(b, rad, on, edge) local lk = MV.look return lk ~= nil and lk.cell(b, rad, on, edge) end
  function K.night(b, rad, edge, tint) local lk = MV.look return lk ~= nil and lk.night(b, rad, edge, tint) end
  -- K.wash(b, rad, a) -> true: a chosen row whose list isn't being used, or one ringed, tinted in the screen's colour
  -- (white showed on glass; on paper it's lost) ; false without the look
  function K.wash(b, rad, a)
    if not K.look() then return false end
    col(UI.accent, a or 0.14)
    box("fill", b, rad)
    return true
  end
  function K.navH(h) return MV.tall and MV.NAV or MV.side and max(h, MV.NAV - 2) or h end
  -- the ways back and a bar's words as keys: on a phone, and on a wide screen wherever the look's shader draws
  function K.keyed() return MV.tall == true or K.look() ~= nil and K.look() ~= false end
  function MV.pillSize(h) return h >= 11 and 5.6 or 4.2 end
  function K.pillW(label, h, back)
    local s = MV.pillSize(h)
    -- (as wide as the lettering it's drawn in: Retro's pixels run wider than the text's face)
    local lk = K.look()
    return (lk and max(width(label, s), lk.width(label, s)) or width(label, s)) + h * 0.86 + (back and s * 0.9 or 0)
  end
  function MV.pillFace(b, on, off)
    if K.key(b, nil, (on or off == nil) and UI.accent or nil, not off) then return true end
    col(on and UI.accent or WHITE, on and 0.95 or 0.55)
    box("fill", b, b[4] / 2)
    ring(b, b[4] / 2, WHITE, 0.8, 0.3)
  end
  function K.pill(label, x, y, h, kind, arg, back, on)
    local s = MV.pillSize(h)
    local w = K.pillW(label, h, back)
    local b = R(x, y, w, h)
    local lead = back and s * 0.9 or 0
    if MV.pillFace(b, on) then
      local lk, c = K.look(), K.accented(UI.accent)
      local cy = y + (h - min(1.6, h * 0.13)) / 2
      if back then K.chevron(x + h * 0.4 + s * 0.12, cy, s * 0.86, WHITE, -1) end
      lk.word(label, x + h * 0.3 + lead, cy, lk.fit(label, s, w - h * 0.6 - lead), c, "center", w - h * 0.6 - lead)
      if kind then K.addHit(b, kind, arg) end
      return w
    end
    local c = on and WHITE or UI.accent
    if back then K.chevron(x + h * 0.4 + s * 0.12, y + h / 2, s * 0.86, c, -1) end
    text(label, x + h * 0.43 + lead, y + (h - s * 1.2) / 2, s, c)
    if kind then K.addHit(b, kind, arg) end
    return w
  end
  MV.ARROW = { up = -math.pi / 2, down = math.pi / 2, left = math.pi, right = 0 }
  function K.arrowPill(dir, x, y, h, kind, arg, off)
    local b = R(x, y, h, h)
    local keyed = MV.pillFace(b, false, off and true or false)
    local a, cx, cy = MV.ARROW[dir], X(x + h / 2), Y(y + h / 2 - (keyed and min(0.8, h * 0.065) or 0))
    local r = h * 0.2 * sc
    local ca, sa = math.cos(a), math.sin(a)
    if keyed then raw(WHITE, off and 0.6 or 1) else ink(off and UI.tertiary or UI.accent, off and 0.5 or 1) end
    G.setLineWidth(max(1, h * (keyed and 0.1 or 0.075) * sc))
    -- (a chevron turned: its tip ahead, its arms back and out)
    local tx, ax, ay = r * 0.55, -r * 0.45, r
    G.line(cx + ax * ca - ay * sa, cy + ax * sa + ay * ca, cx + tx * ca, cy + tx * sa,
      cx + ax * ca + ay * sa, cy + ax * sa - ay * ca)
    if kind and not off then K.addHit(b, kind, arg) end
  end
  -- the segmented control: up to three segments (each its hit arg and words), `sel` raised
  function K.segmented(x, y, w, h, sel, kind, a1, l1, a2, l2, a3, l3)
    local n = a3 and 3 or 2
    local tb = R(x, y, w, h)
    local rad = min(h / 2, 2.6)
    -- (the glass themes: a slanted track, the chosen segment a slanted tab in the accent, its words white)
    local lean = h * 0.32
    col(UI.fill)
    if retroOn then
      box("fill", tb, rad)
      raw((hold > 0 and RP[3] or P).line, 0.7)
      frameLine(tb, 0, max(1, floor(sc * 0.3 + 0.5)))
    else
      slant(R(x - lean / 2, y, w + lean, h), lean)
    end
    local sw = (w - 1) / n
    for i = 1, n do
      local sb = R(x + 0.5 + (i - 1) * sw, y + 0.5, sw, h - 1)
      local label = i == 1 and l1 or (i == 2 and l2 or l3)
      local fs = K.fit(label, 4.3, sw - 2)
      local ty = sb[2] + (sb[4] - fs * 1.2) / 2
      if i == sel and not retroOn then
        col(UI.accent)
        slant(R(sb[1] - lean / 2, sb[2], sb[3] + lean, sb[4]), lean)
        K.bold(label, sb[1], ty, fs, WHITE, "center", sb[3])
      elseif i == sel then
        col(BLACK, 0.1)
        box("fill", R(sb[1], sb[2] + 0.3, sb[3], sb[4]), rad - 0.5)
        col(WHITE)
        box("fill", sb, rad - 0.5)
        K.bold(label, sb[1], ty, fs, UI.label, "center", sb[3])
      else
        if retroOn and i > 1 and i - 1 ~= sel then K.vline(sb[1], sb[2] + 1.5, sb[4] - 3) end
        text(label, sb[1], ty, fs, UI.label, "center", sb[3])
      end
      K.addHit(sb, kind, i == 1 and a1 or (i == 2 and a2 or a3))
    end
  end
  -- frosted glass (the Pokédex, Condition): a pane of `tint` (white) at `a` (0.5), a sheen down from its
  -- top edge at `sheen` (1) of itself, a bright edge at `edge` (0.8); nothing behind it is blurred, so it
  -- sits over soft things (K.backdrop)
  local SHEEN_TOP, SHEEN_FOOT = { 255, 255, 255, 0.55 }, { 255, 255, 255, 0 }
  -- a retro panel in b: what a pane of glass is in the retro themes. Its fill by how solid the glass was -- none at
  -- all (a gloss over something of its own colour): a bevel, light along the top and dark along the foot; faint
  -- (under 0.4, what sits on a dark stage with white words): the same see-through wash, flat; then sunk, plain,
  -- raised (0.88 up) -- and its frame, a dark line
  -- outside and a light one inside (one line where a unit is under a pixel and a half). A dark tint keeps its
  -- colour, solid, its frame from it. `kind` "sunk" | "raised" | "float" (raised, with the hard shadow) overrides.
  local function retroPanel(b, a, tint, kind)
    a = a or 0.5
    local Pp = hold > 0 and RP[3] or P
    local lw = lineW()
    if a <= 0.02 and not kind then
      local x0, y0 = floor(X(b[1]) + 0.5), floor(Y(b[2]) + 0.5)
      local x1, y1 = floor(X(b[1] + b[3]) + 0.5), floor(Y(b[2] + b[4]) + 0.5)
      G.setColor(1, 1, 1, 0.35 * fade)
      G.rectangle("fill", x0, y0, x1 - x0, lw)
      G.setColor(0, 0, 0, 0.3 * fade)
      G.rectangle("fill", x0, y1 - lw, x1 - x0, lw)
      return
    end
    if kind == "float" or P.paneShadow then K.shadow(b, 0, 1, 0.3) end
    if a < 0.4 and not kind then
      col(tint or WHITE, a)
      box("fill", b)
      G.setColor(1, 1, 1, 0.3 * fade)
      frameLine(b, 0, max(1, floor(lw / 2)))
      return
    end
    if tint == nil or (plain(tint) and tint[1] >= 250) then
      local fill = Pp.panel
      if kind == "sunk" or (not kind and a < 0.48) then fill = Pp.panelLo
      elseif kind == "raised" or kind == "float" or a >= 0.88 then fill = Pp.panelHi end
      raw(fill)
      box("fill", b)
      raw(Pp.line)
      frameLine(b, 0, lw)
      if sc >= 1.5 then
        raw(Pp.lineHi)
        frameLine(b, lw, lw)
      end
      return
    end
    -- (a tint: solid, the frame its own colour darker outside and lighter inside; a light one the palette's)
    local f = tf(tint)
    -- (a bright strong tint -- a type's yellow behind white words: a shade deeper, as the glass's shading made it)
    if f[1] * 0.3 + f[2] * 0.59 + f[3] * 0.11 > 150
        and math.max(f[1], f[2], f[3]) - math.min(f[1], f[2], f[3]) > 60 then
      f = dark(f, 0.2)
    end
    G.setColor(f[1] / 255, f[2] / 255, f[3] / 255, fade)
    box("fill", b)
    local deep = f[1] * 0.3 + f[2] * 0.59 + f[3] * 0.11 < 120
    raw(deep and dark(f, 0.55) or Pp.line)
    frameLine(b, 0, lw)
    if sc >= 1.5 then
      raw(deep and light(f, 0.24) or Pp.lineHi)
      frameLine(b, lw, lw)
    end
  end
  -- K.panel(b, kind, tint) -> true: a retro panel drawn ("sunk" | "raised" | "float" | nil: plain); false outside
  -- the retro style: the caller draws its glass
  function K.panel(b, kind, tint)
    if not retroOn then return false end
    retroPanel(b, 0.6, tint, kind)
    return true
  end
  function K.glass(b, rad, a, tint, sheen, edge)
    if MV.look and MV.look.pane(b, rad, a, tint) then return end
    if retroOn then return retroPanel(b, a, tint) end
    K.shadow(b, rad, 1.2, 0.07)
    col(tint or WHITE, a or 0.5)
    box("fill", b, rad)
    -- (dark: the sheen a faint light from the top, the edge dimmer; as given, not darkened)
    local dk = darkN and hold == 0
    hold = hold + 1
    grad(R(b[1], b[2], b[3], min(b[4], 16)), rad, SHEEN_TOP, SHEEN_FOOT, (sheen or 1) * (dk and 0.16 or 1))
    ring(b, rad, WHITE, (edge or 0.8) * (dk and 0.28 or 1), 0.35)
    hold = hold - 1
  end
  -- (a menu over other words: the same pane with nothing showing through)
  function K.menuGlass(b, rad)
    MV.say = true
    local ours = MV.look and MV.look.pane(b, rad, 1)
    MV.say = false
    if ours then return end
    if not retroOn then
      for _ = 1, 3 do
        col(WHITE, 1)
        box("fill", b, rad)
      end
    end
    return K.glass(b, rad, 1)
  end
  -- the backdrop glass sits on: a pale wash of the first colour with four soft lights drifting slowly
  -- over b (the first colour, the second, a violet, a pink); colours 0..1, numbers only
  local blobMesh
  local function blob(cx, cy, rx, ry, r, g, bl, a)
    if darkN and hold == 0 then a = a * (themeN == 2 and 0.4 or 0.8) end
    G.setColor(r, g, bl, a * fade)
    G.draw(blobMesh, X(cx), Y(cy), 0, rx * sc, ry * sc)
  end
  -- (retro: a flat muted wash of the first colour and diagonal stripes of the second over it, a unit a texel,
  -- sliding slowly: one small repeating picture through one kept quad; flat where pictures can't be made)
  local stripes, stripeQuad
  local STRIPE = 16
  local function stripesOf()
    if stripes == nil then
      stripes = false
      local li = love and love.image
      if li and li.newImageData and G.newImage and G.newQuad then
        local ok, img = pcall(function()
          local d = li.newImageData(STRIPE, STRIPE)
          for j = 0, STRIPE - 1 do
            for i = 0, STRIPE - 1 do
              d:setPixel(i, j, 1, 1, 1, ((i + j) % 8) < 4 and 1 or 0)
            end
          end
          local im = G.newImage(d)
          im:setWrap("repeat", "repeat")
          im:setFilter("nearest", "nearest")
          return im
        end)
        local okQ, q = pcall(G.newQuad, 0, 0, STRIPE, STRIPE, STRIPE, STRIPE)
        if ok and img and okQ and q then stripes, stripeQuad = img, q end
      end
    end
    return stripes
  end
  local function stripeLayer(b, clock, r, g, bl, a)
    local img = stripesOf()
    if not img then return end
    local s = max(1, floor(sc + 0.5))
    local x0, y0 = floor(X(b[1]) + 0.5), floor(Y(b[2]) + 0.5)
    local wq, hq = (floor(X(b[1] + b[3]) + 0.5) - x0) / s, (floor(Y(b[2] + b[4]) + 0.5) - y0) / s
    local off = floor((clock or 0) * 5) % STRIPE
    stripeQuad:setViewport(off, STRIPE - off, wq, hq)
    G.setColor(r, g, bl, a * fade)
    G.draw(img, stripeQuad, x0, y0, 0, s, s)
  end
  -- a window's two colours for a dark ground, a yellow turned to a gold -> them, how yellow (0..1)
  function MV.amber(r, g, bl, r2, g2, b2)
    local k = max(0, min(1, (min(r, g) - bl) * 1.6))
    return r, g * (1 - 0.2 * k), bl * (1 - 0.7 * k),
      r2 + (0.95 - r2) * 0.7 * k, g2 + (0.52 - g2) * 0.7 * k, b2 + (0.08 - b2) * 0.7 * k, k
  end
  local function retroBackdrop(b, clock, r, g, bl, r2, g2, b2)
    local dk = darkN and hold == 0
    local wm = 0
    if dk then r, g, bl, r2, g2, b2, wm = MV.amber(r, g, bl, r2, g2, b2) end
    if dk then G.setColor(0.11 + r * (0.32 + 0.06 * wm), 0.12 - 0.03 * wm + g * 0.32, 0.16 - 0.12 * wm + bl * 0.32, fade)
    else G.setColor(0.86 + (r - 0.86) * 0.42, 0.85 + (g - 0.85) * 0.42, 0.8 + (bl - 0.8) * 0.42, fade) end
    box("fill", b)
    local Pp = hold > 0 and RP[3] or P
    if dk then stripeLayer(b, clock, 0.2 + r2 * 0.55, 0.2 + g2 * 0.55, 0.25 - 0.2 * wm + b2 * 0.55, Pp.stripes)
    else stripeLayer(b, clock, r2 * 0.75 + 0.2, g2 * 0.75 + 0.2, b2 * 0.75 + 0.2, Pp.stripes) end
  end
  -- K.stripes(b, clock, c, a) -> true: the retro stripes alone, in c at a, over a ground a screen filled itself
  -- (R-Bay, Slots, a night stage); false outside the retro style
  function K.stripes(b, clock, c, a)
    if not retroOn then return false end
    stripeLayer(b, clock, c[1] / 255, c[2] / 255, c[3] / 255, a or 0.12)
    return true
  end
  -- (the glass themes' pattern over the lights: two wide slanted bands of light crossing slowly, and a field of
  -- dots in the window's colour thinning out from the top right corner, drifting. The dots: one small repeating
  -- picture through one kept four-corner mesh, its corners set each frame (numbers only); none where pictures
  -- or meshes can't be made)
  local dots, dotMesh
  local DOT, DOT_CELL = 32, 7
  local function dotsOf()
    if dots == nil then
      dots = false
      local li = love and love.image
      if li and li.newImageData and G.newImage and G.newMesh then
        local ok, img = pcall(function()
          local d = li.newImageData(DOT, DOT)
          for j = 0, DOT - 1 do
            for i = 0, DOT - 1 do
              -- (two dots a cell, staggered; edges a pixel soft)
              local d1 = math.sqrt((i + 0.5 - 8) ^ 2 + (j + 0.5 - 8) ^ 2)
              local d2 = math.sqrt((i + 0.5 - 24) ^ 2 + (j + 0.5 - 24) ^ 2)
              local a = max(0, min(1, 5.2 - min(d1, d2)))
              d:setPixel(i, j, 1, 1, 1, a)
            end
          end
          local im = G.newImage(d)
          im:setWrap("repeat", "repeat")
          im:setFilter("linear", "linear")
          return im
        end)
        local okM, m = pcall(G.newMesh, { { 0, 0, 0, 0, 1, 1, 1, 1 }, { 1, 0, 1, 0, 1, 1, 1, 1 },
          { 1, 1, 1, 1, 1, 1, 1, 1 }, { 0, 1, 0, 1, 1, 1, 1, 1 } }, "fan", "dynamic")
        if ok and img and okM and m and m.setVertex and m.setTexture then
          m:setTexture(img)
          dots, dotMesh = img, m
        end
      end
    end
    return dots
  end
  local function patternLayer(b, clock, r, g, bl, dk)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    -- (the bands, leaning as "/")
    local lean = h * 0.5
    for i = 0, 1 do
      local bw = w * (i == 0 and 0.2 or 0.07)
      local px = x - bw - lean + (((clock or 0) * (i == 0 and 0.014 or 0.021) + (i == 0 and 0.34 or 0.71)) % 1) * (w + bw + lean)
      G.setColor(1, 1, 1, (dk and 0.035 or 0.2) * fade)
      G.polygon("fill", X(px + lean), Y(y), X(px + lean + bw), Y(y), X(px + bw), Y(y + h), X(px), Y(y + h))
    end
    if not dotsOf() then return end
    local u0, v0 = ((clock or 0) * 0.011) % 1, ((clock or 0) * 0.007) % 1
    local un, vn = w / DOT_CELL, h / DOT_CELL
    local pw, ph = w * sc, h * sc
    dotMesh:setVertex(1, 0, 0, u0, v0, 1, 1, 1, 0.3)
    dotMesh:setVertex(2, pw, 0, u0 + un, v0, 1, 1, 1, 1)
    dotMesh:setVertex(3, pw, ph, u0 + un, v0 + vn, 1, 1, 1, 0.22)
    dotMesh:setVertex(4, 0, ph, u0, v0 + vn, 1, 1, 1, 0)
    if dk then G.setColor(0.25 + r * 0.75, 0.25 + g * 0.75, 0.25 + bl * 0.75, 0.16 * fade)
    else G.setColor(r * 0.9, g * 0.9, bl * 0.9, 0.3 * fade) end
    G.draw(dotMesh, X(x), Y(y))
  end
  -- K.pattern(b, clock, r, g, bl, dark): the backdrop's bands and dots alone (r g bl 0..1), over a ground the
  -- window drew itself (the Casino's stage); nothing in the Retro themes
  function K.pattern(b, clock, r, g, bl, dark)
    if retroOn then return end
    patternLayer(b, clock, r, g, bl, dark)
  end
  -- (the DS themes' ground: src/ground_shaders.lua, set by K.setGrounds) -> false: none can be made here
  MV.grounds, MV.gsent = {}, { { 0, 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0, 0 } }
  MV.RIM = { [5] = { 0.93, 0.76, 0.40 }, [6] = { 0.74, 0.83, 0.96 }, [7] = { 1, 1, 1 }, [8] = { 1, 1, 1 } }
  function K.setGrounds(src, log) MV.gsrc, MV.glog = src, log end
  function MV.ground(b, clock, r, g, bl, r2, g2, b2, dk, cx, cy, rad, glow)
    local name = cx and "court" or shapeOn
    local s = MV.grounds[name]
    if s == nil then
      local ok, got = false, nil
      if MV.gsrc then ok, got = pcall(function() return love.graphics.newShader(MV.gsrc[name]) end) end
      s = ok and type(got) == "userdata" and got or false
      if MV.gsrc and not ok and MV.glog then MV.glog("the theme's ground: %s", tostring(got)) end
      MV.grounds[name] = s
    end
    if not s then return false end
    local S, rim = MV.gsent, MV.RIM[themeN]
    S[1][1], S[1][2], S[1][3], S[1][4] = X(b[1]), Y(b[2]), b[3] * sc, b[4] * sc
    S[2][1], S[2][2], S[2][3] = r, g, bl
    S[3][1], S[3][2], S[3][3] = r2, g2, b2
    s:send("rect", S[1])
    s:send("unit", sc)
    s:send("res", not exact and G.getDPIScale and G.getDPIScale() or 1)
    s:send("t", (clock or 0) % 3600)
    s:send("c1", S[2])
    if cx then
      S[5][1], S[5][2], S[5][3], S[5][4] = cx - b[1], cy - b[2], rad, glow or 0
      s:send("mid", S[5])
    elseif shapeOn == "johto" then s:send("c2", S[3]) end
    if shapeOn == "johto" then
      S[4][1], S[4][2], S[4][3] = rim[1], rim[2], rim[3]
      s:send("rim", S[4])
    end
    s:send("dark", dk and 1 or 0)
    s:send("alpha", fade)
    G.setShader(s)
    G.setColor(1, 1, 1, 1)
    G.rectangle("fill", S[1][1], S[1][2], S[1][3], S[1][4])
    G.setShader()
    return true
  end
  -- K.court(b, clock, r, g, bl, cx, cy, rad, glow) -> true: HeartGold / SoulSilver's ground for the touch keys, a battle
  -- court round cx, cy (page units), its button lit by `glow` (0..1) ; false in every other theme: the caller's own
  function K.court(b, clock, r, g, bl, cx, cy, rad, glow)
    if shapeOn ~= "johto" then return false end
    K.scissor(b)
    if not MV.ground(b, clock, r, g, bl, r, g, bl, darkN and hold == 0, cx, cy, rad, glow) then return false end
    K.accentFrom(r, g, bl)
    return true
  end
  function K.backdrop(b, clock, r, g, bl, r2, g2, b2)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    K.scissor(b)
    if retroOn then return retroBackdrop(b, clock, r, g, bl, r2, g2, b2) end
    -- (the window's colour is the accent from here on)
    K.accentFrom(r, g, bl)
    -- (dark: a deep wash of the colour, OLED black; the lights dimmer over it)
    local dk = darkN and hold == 0
    -- (a yellow made dark is an olive, and mixed with a grey, a violet or a pink it's mud: an amber on the dark, its
    -- ground without the grey, every light on it warm. `wm`: how yellow the window is)
    local wm = 0
    if dk then r, g, bl, r2, g2, b2, wm = MV.amber(r, g, bl, r2, g2, b2) end
    -- (a screen moving over another: the blurred screen under it and a wash, then its own backdrop at `gk` over
    -- that -- no change of size with it: it only comes clear)
    local gk, f0 = MV.glassK, fade
    if gk and MV.caught then
      pcall(MV.fr.draw, G, X(x), Y(y), w * sc, h * sc, 0, fade)
      local v = dk and 0.06 or 1
      G.setColor(v, v, v, (dk and 0.34 or 0.3) * fade)
      box("fill", b)
      if gk <= 0 then return end
      fade = fade * gk
    end
    if shapeOn and MV.ground(b, clock, r, g, bl, r2, g2, b2, dk) then
      fade = f0
      return
    end
    if themeN == 2 and dk then
      G.setColor(0, 0, 0, fade)
    elseif dk then
      G.setColor(0.13 + r * (0.34 + 0.06 * wm), 0.13 - 0.04 * wm + g * 0.34, 0.15 - 0.12 * wm + bl * 0.34, fade)
    else
      G.setColor(0.93 + (r - 0.93) * 0.3, 0.93 + (g - 0.93) * 0.3, 0.95 + (bl - 0.95) * 0.3, fade)
    end
    box("fill", b)
    if blobMesh == nil then
      local v = { { 0, 0, 0, 0, 1, 1, 1, 1 } }
      for i = 0, 32 do
        local t = i / 32 * 2 * math.pi
        v[#v + 1] = { math.cos(t), math.sin(t), 0, 0, 1, 1, 1, 0 }
      end
      local ok, m = pcall(G.newMesh, v, "fan", "static")
      blobMesh = ok and m or false
    end
    if not blobMesh then
      fade = f0
      return
    end
    local sin, cos = math.sin, math.cos
    blob(x + w * (0.74 + 0.07 * sin(clock * 0.11)), y + h * (0.22 + 0.08 * cos(clock * 0.09)), w * 0.5, h * 0.62,
      r, g, bl, 0.9)
    blob(x + w * (0.24 + 0.08 * cos(clock * 0.07)), y + h * (0.82 + 0.06 * sin(clock * 0.1)), w * 0.46, h * 0.6,
      r2, g2, b2, 0.75)
    blob(x + w * (0.48 + 0.1 * sin(clock * 0.05 + 1)), y + h * (0.5 + 0.1 * cos(clock * 0.06)), w * 0.3, h * 0.45,
      0.55 + 0.45 * wm, 0.5 + 0.14 * wm, 1 - 0.9 * wm, 0.38)
    blob(x + w * (0.08 + 0.05 * cos(clock * 0.08)), y + h * (0.1 + 0.06 * sin(clock * 0.12)), w * 0.28, h * 0.4,
      1, 0.62 - 0.17 * wm, 0.7 - 0.6 * wm, 0.36)
    patternLayer(b, clock, r, g, bl, dk)
    fade = f0
  end
  -- K.tabTrack(x, y, w, h, n, shown) -> true: a strip of n tabs' slanted glass track drawn, its thumb a slanted
  -- tab in the accent at `shown` (1 .. n, eased by the caller): the words on the thumb are white. false in the
  -- Retro themes: the caller draws its own
  function K.tabTrack(x, y, w, h, n, shown, own)
    if retroOn and not K.look() then return false end
    local dk = darkN and hold == 0
    local sw = (w - 1) / n
    local tx = x + 0.5 + (shown - 1) * sw
    local lean = h * 0.32
    local lk = K.look()
    if lk then
      -- (a dark board, the chosen tab a key on it)
      local c, night = own or K.accented(UI.accent), MV.BOARD[themeN] or MV.NIGHT
      lk.box(R(x + lean * 0.2, y, w - lean * 0.4, h), 1.6, night[1], night[2], night[1], 0, 0, 0.32, 1)
      lk.box(R(tx + lean * 0.2, y + 0.4, sw - lean * 0.4, h - 1.6), 1.4, c, c, c, 0, 0.9, 0.32, 1, 1.12, 0.88)
      return true
    end
    hold = hold + 1
    col(dk and BLACK or WHITE, dk and 0.45 or 0.4)
    slant(R(x - lean / 2, y, w + lean, h), lean)
    hold = hold - 1
    col(BLACK, 0.14)
    slant(R(tx - lean / 2 + 0.3, y + 0.9, sw + lean, h - 1), lean)
    col(UI.accent)
    slant(R(tx - lean / 2, y + 0.5, sw + lean, h - 1), lean)
    return true
  end
  -- a glass switch of two, three or four: its white thumb slides to `shown` (1 .. n, eased by the caller);
  -- each segment a hit of `kind`, args a1 .. a4 (the fourth after `size`)
  function K.glassSwitch(x, y, w, h, shown, kind, a1, l1, a2, l2, a3, l3, size, a4, l4, a5, l5)
    local n = a5 and 5 or (a4 and 4 or (a3 and 3 or 2))
    local rad = h / 2
    local tb = R(x, y, w, h)
    -- (dark: a dark track and a lighter thumb, as given)
    local dk = darkN and hold == 0
    local sw = (w - 1) / n
    local tx = x + 0.5 + (shown - 1) * sw
    if retroOn and not K.look() then
      -- (retro: a sunk track, the thumb a raised tab)
      retroPanel(tb, 0.6, nil, "sunk")
      retroPanel(R(tx, y, sw + 1, h), 0.6, nil, "raised")
    else
      -- (a slanted track of glass, the thumb a slanted tab in the accent sliding under the words)
      K.tabTrack(x, y, w, h, n, shown)
    end
    for i = 1, n do
      local label = i == 1 and l1 or (i == 2 and l2 or (i == 3 and l3 or (i == 4 and l4 or l5)))
      local sb = R(x + 0.5 + (i - 1) * sw, y + 0.5, sw, h - 1)
      local fs = K.fit(label, size or 4.3, sw - 2)
      local ty = sb[2] + (sb[4] - fs * 1.2) / 2
      local lk = K.look()
      if lk then
        lk.tab(label, sb[1], y, sb[3], h, size or 4.3, math.abs(shown - i) < 0.5, K.accented(UI.accent))
      elseif math.abs(shown - i) < 0.5 then
        K.bold(label, sb[1], ty, fs, retroOn and UI.label or WHITE, "center", sb[3])
      else
        text(label, sb[1], ty, fs, UI.secondary, "center", sb[3])
      end
      K.addHit(sb, kind, i == 1 and a1 or (i == 2 and a2 or (i == 3 and a3 or (i == 4 and a4 or a5))))
    end
  end
  -- sounds a moment apart (the engine plays one at a time): K.soundQueue(n, now, play) -> later(name, delay), tick(t),
  -- made once with the window. n waiting at most; one more asked for plays the soonest at once to make room (it was
  -- dropped before)
  function K.soundQueue(n, now, play)
    local name, at = {}, {}
    local function later(s, delay)
      local soon
      for i = 1, n do
        if not name[i] then
          name[i], at[i] = s, now() + (delay or 0)
          return
        end
        if not soon or at[i] < at[soon] then soon = i end
      end
      pcall(play, name[soon])
      name[soon], at[soon] = s, now() + (delay or 0)
    end
    local function tick(t)
      for i = 1, n do
        if name[i] and t >= at[i] then
          local s = name[i]
          name[i] = nil
          pcall(play, s)
        end
      end
    end
    return later, tick
  end
  -- a quantity stepped by d between 1 and top: held at the ends, or -- wrap, the game's own Bag -- a single step past
  -- one end coming round to the other (tens still stop at the end)
  function K.stepQty(n, d, top, wrap)
    top = max(1, top or 1)
    if wrap and (d == 1 or d == -1) then return (n - 1 + d) % top + 1 end
    return max(1, min(top, n + d))
  end
  -- an on / off switch (iOS's), 14 x 8 units with its top left at x, y: k is where its knob is (0 off .. 1 on, eased
  -- by the caller), the track easing from grey glass to green, the knob stretching as it slides; retro, a square
  -- knob in a square track. Settings and OPTIONS both: one switch for the same option
  function K.switch(x, y, k)
    k = max(0, min(1, k or 0))
    local b = R(x, y, 14, 8)
    G.setColor((120 + (52 - 120) * k) / 255, (120 + (199 - 120) * k) / 255, (128 + (89 - 128) * k) / 255,
      (0.3 + 0.7 * k) * fade)
    box("fill", b, 4)
    if retroOn then
      local kb = R(x + 0.8 + (14 - 1.6 - 6.4) * k, y + 0.8, 6.4, 6.4)
      col(WHITE)
      box("fill", kb)
      ring(kb, 0, BLACK, 0.45, 0.3)
      return
    end
    ring(b, 4, WHITE, 0.75 - 0.45 * k, 0.3)
    local kw = 6.6 + 1.8 * math.sin(math.pi * k)
    local kx = x + 0.7 + (14 - 1.4 - kw) * k
    col(BLACK, 0.14)
    box("fill", R(kx, y + 1.1, kw, 6.6), 3.3)
    col(WHITE)
    box("fill", R(kx, y + 0.7, kw, 6.6), 3.3)
  end
  -- a sheet or popover over a dimmed window: the dim, then the card with its shadow
  function K.dim(b, a)
    K.auditLayer()
    col(BLACK, a or 0.22)
    box("fill", b)
  end
  function K.sheet(b, rad)
    K.auditLayer()
    rad = rad or 6
    if retroOn and not K.look() then return retroPanel(b, 1, nil, "float") end
    K.shadow(b, rad, 1.6, 0.3)
    MV.say = true
    local ours = MV.look and MV.look.pane(b, rad, 1)
    MV.say = false
    if ours then return end
    col(UI.card)
    box("fill", b, rad)
    ring(b, rad, BLACK, 0.06, 0.4)
  end
  -- a thin scroll indicator at the right of a list
  function K.scrollbar(x, y, h, top, visible, total)
    if total <= visible then return end
    local bh = max(6, h * visible / total)
    local by = y + (h - bh) * (top / max(1, total - visible))
    col(BLACK, 0.22)
    box("fill", R(x - 1.6, by + 0.5, 1.1, bh - 1), 0.55)
  end

  return K
end
