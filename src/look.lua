-- The screens' look, after the dialogue boxes and the battle's: solid paper in a bevelled frame over a lip, glossy keys,
-- titles in the leaning outlined face. The kit's shared pieces (K.glass, K.button, K.titlePlate, K.tabTrack, ...) ask
-- here first; each function answers false where it has nothing to draw -- a faint wash, no shader (the headless tests) --
-- and the kit draws its plain form. In the Retro themes the same shader draws on a grid of texels: stepped corners, flat
-- bands, nothing leaning.
--
--   Lk = look(K, deps)   deps: words (src/battle_words.lua's Wd) ; shaders (src/dialogue_shaders.lua) ; log(fmt, ...)
--   Lk.box(b, rad, top, foot, edge, bw, lip, skew, a)   one shaded box, the lip under b ; bw 0: a plate, bevelled
--   Lk.pane(b, rad, a, tint)      a pane: paper in the screen's colour's frame, or a plate of `tint`
--   Lk.key(b, rad, c, a)          a glossy key, its lip inside b -> its face's height
--   Lk.plate(b, rad, c, a, lip)  a chosen row's, a tile's
--   Lk.hero(b, rad, r, g, bl) ; Lk.cell(b, rad, on, edge) ; Lk.night(b, rad, edge, tint)
--   Lk.word(s, x, cy, size, shade, align, box, max, a, ink)   the display face -> false: the caller writes it
--   Lk.tab(s, x, y, w, h, size, on, c)   a tab's words ; Lk.frame(G) once a frame
--   Lk.PAPER[theme]               the paper: its top, its foot, a plain frame
--   Lk.edge(c, key)               the frame of what's drawn over the field (a message's box, its list, the START menu's
--                                 edge): HeartGold's gold, SoulSilver's steel, c in the other themes ;
--                                 key: a key in that colour, dark enough for white words
--   Lk.send(s, k, plate)          a DS theme's shapes' numbers to a shader of S.box's (k: how strong the gloss)
--
-- GARBAGE: a draw makes no tables; the colours sent are written into kept ones.

local min, max, abs, floor = math.min, math.max, math.abs, math.floor
local WHITE, BOARD, SLATE = { 255, 255, 255 }, { 46, 52, 74 }, { 104, 114, 138 }
local PAPER = {
  light = { { 255, 255, 255 }, { 232, 238, 248 }, { 150, 162, 188 } },
  dark = { { 84, 90, 112 }, { 60, 65, 85 }, { 140, 148, 176 } },
  retro = { { 255, 253, 244 }, { 240, 236, 219 }, { 104, 112, 140 } },
  retroDark = { { 60, 70, 120 }, { 45, 54, 96 }, { 112, 128, 184 } },
  oled = { { 24, 26, 33 }, { 8, 9, 13 }, { 74, 80, 100 } },
  -- (after the DS games: ivory in gold, the deep sea in silver ; carbon, and white in carbon)
  heartGold = { { 255, 254, 249 }, { 250, 241, 219 }, { 198, 150, 62 } },
  soulSilver = { { 62, 76, 110 }, { 40, 51, 80 }, { 164, 182, 212 } },
  black = { { 36, 40, 51 }, { 19, 21, 29 }, { 112, 124, 150 } },
  white = { { 255, 255, 255 }, { 230, 234, 242 }, { 58, 64, 82 } },
}
local EDGE, KEY = { heartGold = { 202, 150, 50 }, soulSilver = { 104, 130, 184 } }, { heartGold = { 168, 122, 36 } }
-- (small panes -- a grid's cells, chips -- keep a thinner frame: the big ones lead)
local BIG, SMALL = 1.15, 0.6
-- (the display face's least size, device pixels)
local LEAST = 14

return function(K, deps)
  local Lk = { PAPER = PAPER }
  local Wd, S = deps.words, deps.shaders
  local shs = {}
  local FORM = { 0, 0, 0, 0 }
  local RECT, A, B, C = { 0, 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }

  local function shader()
    local form = K.shape()
    local sh = shs[form or 1]
    if sh == nil then
      local ok, got = pcall(function() return love.graphics.newShader(S.box(nil, true, form)) end)
      -- (the tests' stand-in graphics make a shader of nothing)
      sh = ok and type(got) == "userdata" and got or false
      if not sh and not ok and deps.log then deps.log("the screens' shader: %s", tostring(got)) end
      shs[form or 1] = sh
    end
    return sh
  end
  function Lk.on() return shader() ~= false end
  function Lk.edge(c, key) return key and KEY[K.themeName()] or EDGE[K.themeName()] or c end

  function Lk.send(s, k, plate, waist)
    local form = K.shape()
    if not form then return end
    local dk = K.theme() ~= "light"
    if form == "johto" then
      FORM[1], FORM[2], FORM[3], FORM[4] = 0.07 * k, dk and 0.34 or 0.92, 0.5, waist or 0
    else
      FORM[1], FORM[2], FORM[3], FORM[4] = plate and 1 or 0.42, (dk and 0.20 or 0.07) * k, dk and 0.22 or 0.05, plate and (dk and 0.62 or 0.4) or 0
    end
    s:send("form", FORM)
  end

  local function tone(to, c, k)
    k = (k or 1) / 255
    to[1], to[2], to[3] = min(1, c[1] * k), min(1, c[2] * k), min(1, c[3] * k)
    return to
  end

  function Lk.box(b, rad, top, foot, edge, bw, lip, skew, a, kt, kf)
    local s = shader()
    if not s then return false end
    local G, sc = love.graphics, K.sc
    local X, Y, W, H = K.X(b[1]), K.Y(b[2]), b[3] * sc, b[4] * sc
    if W <= 0 or H <= 0 then return true end
    local retro, px, waist = K.retro(), 0, 0
    if retro then
      px, skew = Wd.texel(), 0
      local x1, y1 = floor((X + W) / px + 0.5) * px, floor((Y + H) / px + 0.5) * px
      X, Y = floor(X / px + 0.5) * px, floor(Y / px + 0.5) * px
      W, H = max(px, x1 - X), max(px, y1 - Y)
      rad, bw = min(3, rad) * px, bw > 0 and px * (bw < 1 and 1 or 2) or 0
      lip = lip > 0 and px * (lip < 1.2 and 1 or 2) or 0
    else
      local form = K.shape()
      if form == "johto" then
        -- (nothing leans. Keys, tabs and titles squared, their corners a quarter of their height: as glossy capsules
        -- they looked like a toy's. A big pane's frame broader, its corners rounder)
        local h = b[4]
        -- ; a message's the keys' own shape, small corners and a waist
        if (skew or 0) ~= 0 then rad, skew = K.corner(h), 0
        elseif bw > 0 and K.saying() then rad, waist = K.corner(h), K.waist(b[3], h) * sc
        elseif bw > 0 then rad = h < 16 and min(rad * 1.25, h * 0.3) or rad * 1.25
        elseif h < 20 then rad = min(rad, K.corner(h)) end
        bw = bw > 1 and bw * 1.25 or bw
      elseif form == "unova" then
        -- (rad is what's cut off a corner: a key's all but to a point, a pane's two)
        if bw > 0 then rad, bw, lip = rad * 1.25, bw > 1 and 0.75 or 0.55, lip * 0.6
        else rad, lip = min(b[4] * (abs(b[3] - b[4]) < b[4] * 0.25 and 0.3 or 0.46), max(rad, min(6, b[4] * 0.34))), lip * 0.8 end
      end
      rad, bw, lip = rad * sc, bw * sc, lip * sc
    end
    skew = skew or 0
    RECT[1], RECT[2], RECT[3], RECT[4] = X, Y, W, H
    s:send("rect", RECT)
    s:send("rad", min(rad, H / 2, W / 2))
    s:send("lip", lip)
    s:send("unit", sc)
    s:send("res", Wd.dpi())
    s:send("px", px)
    s:send("skew", skew)
    s:send("bw", bw)
    s:send("top", tone(A, top, kt))
    s:send("foot", tone(B, foot, kf))
    s:send("edge", tone(C, edge))
    s:send("alpha", (a or 1) * K.getFade())
    -- (the gloss: a key's in full, a small cell's a little, none across a pane of words)
    Lk.send(s, bw <= 0 and 1 or b[4] < 26 and 0.4 or 0, bw <= 0, waist)
    G.setShader(s)
    G.setColor(1, 1, 1, 1)
    local o = abs(skew) * H / 2 + 2
    G.rectangle("fill", X - o, Y - 2, W + o * 2, H + lip + 4)
    G.setShader()
    return true
  end

  local function paper() return PAPER[K.themeName()] or PAPER.light end

  -- (the frame's colour: the screen's, calmed -- a violet or a magenta at full strength shouts)
  function Lk.frame3(P)
    local c = K.accentNow()
    -- (Black's a light in the screen's colour, White's carbon with some of it)
    if K.shape() == "unova" then
      if K.theme() == "light" then return c and K.mix(P[3], c, 0.5) or P[3] end
      return K.mix(c or K.UI.accent, WHITE, 0.3)
    end
    return c and K.mix(c, SLATE, 0.3) or P[3]
  end
  -- (the dark themes' paper takes a little of the screen's colour, or every screen is the same grey ; K.mix keeps
  -- each one made)
  local TINGE = { dark = 0.18, oled = 0.07, soulSilver = 0.16, black = 0.09 }
  local function ground()
    local P = paper()
    local k, c = TINGE[K.themeName()], K.accentNow()
    if not (k and c) then return P[1], P[2], P end
    -- (an orange or a yellow mixed into the slate is a brown: those keep nearly all of the slate, their frame says it)
    local warm = max(0, min(1, (min(c[1], c[2] * 1.6) - c[3]) / 130))
    k = floor(k * (1 - 0.8 * warm) * 50 + 0.5) / 50
    return K.mix(P[1], c, k), K.mix(P[2], c, k), P
  end
  function Lk.pane(b, rad, a, tint)
    if not Lk.on() then return false end
    a = a or 0.5
    -- (a gloss over something of its own, or a faint wash on a dark stage: the kit's)
    if a < 0.4 then return false end
    local small = min(b[3], b[4]) < 26
    local bw, lip = small and SMALL or BIG, small and 0.9 or 1.5
    rad = max(rad or 0, small and 2.6 or 4)
    if tint == nil or (tint[1] >= 250 and tint[2] >= 250 and tint[3] >= 250) then
      if K.held() then return false end
      local top, foot, P = ground()
      return Lk.box(b, rad, top, foot, small and P[3] or Lk.frame3(P), bw, lip, 0, 1)
    end
    return Lk.box(b, rad, tint, tint, tint, 0, lip, 0, a > 0.6 and 1 or a, 1.08, 0.84)
  end

  -- a Pokémon's (a contact's, a job's) picture's panel: its colour r g b (0..1, eased by the caller: numbers), deep
  -- enough for white words, in a lighter frame
  local HERO, RIM = { 0, 0, 0 }, { 0, 0, 0 }
  function Lk.hero(b, rad, r, g, bl)
    if not Lk.on() then return false end
    -- (a yellow made darker is an olive: turned to amber on the way)
    g = g * (1 - 0.3 * max(0, min(r, g) - bl))
    local k = min(1, 0.56 / max(0.01, 0.3 * r + 0.59 * g + 0.11 * bl)) * 255
    HERO[1], HERO[2], HERO[3] = r * k, g * k, bl * k
    for i = 1, 3 do RIM[i] = HERO[i] * 0.72 + 14 end
    local small = min(b[3], b[4]) < 26
    return Lk.box(b, rad, HERO, HERO, RIM, small and SMALL or BIG, small and 0.9 or 1.5, 0, 1, 1.14, 0.78)
  end
  -- a grid's cell or a card among others: paper, its frame plain, the screen's colour when `on`
  function Lk.cell(b, rad, on, edge)
    if not Lk.on() then return false end
    local top, foot, P = ground()
    return Lk.box(b, rad, top, foot, edge or on and Lk.frame3(P) or P[3], on and BIG or SMALL, 0.9, 0, 1)
  end
  -- a dark panel over a picture (the map, R-Bay's stage), the same in every theme: night's paper, `edge` its frame
  function Lk.night(b, rad, edge, tint)
    if not Lk.on() then return false end
    local small = min(b[3], b[4]) < 16
    local P = PAPER.dark
    if tint then return Lk.box(b, rad, tint, tint, tint, 0, small and 0.8 or 1.3, 0, 1, 1.12, 0.84) end
    return Lk.box(b, rad, P[1], P[2], edge or P[3], small and SMALL or 0.9, small and 0.8 or 1.3, 0, 1, 0.92, 0.8)
  end
  -- a phone call's box in the field: night's paper, framed in c, `a` as it comes and goes
  function Lk.call(b, rad, c, a)
    local P = PAPER.dark
    return Lk.box(b, rad, P[1], P[2], c, BIG, 1.5, 0, a, 0.92, 0.8)
  end
  -- (its lip inside b: a row of keys stays where it was)
  function Lk.key(b, rad, c, a)
    local lip = min(1.6, b[4] * 0.13)
    local h = b[4] - lip
    if not Lk.box(K.R(b[1], b[2], b[3], h), min(rad, h / 2), c, c, c, 0, lip, 0, a, 1.1, 0.86) then return false end
    return h
  end

  -- the words on a tab of K.tabTrack's: on its key, or on the dark board round it -> false: the caller's own
  function Lk.tab(s, x, y, w, h, size, on, c)
    return Lk.word(s, x, y + h / 2 - 0.3, Lk.fit(s, size, w - 4), on and c or BOARD, "center", w, nil, on and 1 or 0.74)
  end

  -- (once a frame: a window made again may have wiped the painted words)
  local seenW, seenH
  function Lk.frame(G)
    if not G.getDimensions then return end
    local w, h = G.getDimensions()
    if seenW and (seenW ~= w or seenH ~= h) then Wd.flush() end
    seenW, seenH = w, h
  end
  -- a plate over the paper (a chosen row, a tile): c, bevelled ; no lip of its own unless asked for
  function Lk.plate(b, rad, c, a, lip)
    return Lk.box(b, rad, c, c, c, 0, lip or 0, 0, a, 1.1, 0.9)
  end
  function Lk.word(s, x, cy, size, shade, align, box, w, a, ink)
    if not Lk.on() or not Wd.ready() then return false end
    -- (too small for an outlined face to be read: the text's own, bold)
    if size * K.sc * Wd.dpi() < LEAST then
      local s1 = w and K.fit(s, size, w) or size
      K.themeHold(true)
      K.bold(s, x, cy - s1 * 0.6, s1, ink or WHITE, align, align and box or nil, a or 1)
      K.themeHold(false)
      return true
    end
    Wd.draw(s, x, cy, size, shade, align, box, w, false, (a or 1) * K.getFade(), ink or WHITE)
    return true
  end
  function Lk.width(s, size) return Wd.width(s, size) end
  function Lk.onPaper(c, k) return Wd.onPaper(c, k) end
  function Lk.fit(s, size, w) local tw = Wd.width(s, size) return tw > w and size * w / tw or size end
  return Lk
end
