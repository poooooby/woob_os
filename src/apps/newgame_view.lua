-- The New Game screens drawn (their state: src/newgame.lua): the title's own weather (src/title_shaders.lua) over the
-- whole window, a stage in it with a light on whoever is there, what the professor says in a box of the dialogue's kind
-- (src/apps/dialogue_view.lua), the answers on keys -- beside the stage on a wide screen, under the words on a tall one.
--
--   P = view(K, env, deps)   deps: V (an instance of the battle panel's view: its keys), words (Wd), looks (the title
--                            shaders' LOOKS), title (src/apps/titlemenu_view.lua's P: its backdrop), talk (a dialogue
--                            view), port, keyboard (Kb)
--   P.draw(G, vp, sx, sy, sw, sh, m, t)   the safe area, window units ; P.tall(vp) ; P.reset(t) ; P.rest() ; P.flush()
--   P.hitAt(x, y) -> P.ID's, 1..n an answer ; P.at(id)

local floor, ceil, max, min, sin, cos, pi, exp = math.floor, math.ceil, math.max, math.min, math.sin, math.cos, math.pi, math.exp
local WHITE, INK, DARK, NIGHT = { 255, 255, 255 }, { 34, 32, 52 }, { 26, 28, 40 }, { 10, 14, 52 }
local GREY, BLUE, PINK, RED, GREEN = { 88, 100, 128 }, { 30, 116, 255 }, { 240, 64, 132 }, { 214, 40, 60 }, { 20, 170, 88 }
local SUN, MOON = { 255, 214, 96 }, { 226, 234, 255 }
local PAGE = { portraitAspect = 0.9, portraitWidth = 150, portraitHeight = 236, height = 160, minWidth = 214, maxWidth = 330,
               phone = true, sideHeight = 138 }
local ID = { NEXT = 31, BACK = 32, UP = 33, DOWN = 34, ALL = 40, KEY = 100 }
local WHO = { "prof", "rival", "boy", "girl" }
local SIZE, STEP = 9, 13
local ROLL = 0.15                  -- (seconds the words take a line up)

return function(K, env, deps)
  local V, Wd, Tk, port, Kb = deps.V, deps.words, deps.talk, deps.port, deps.keyboard
  local P = { ID = ID, PAGE = PAGE }

  function P.tall(vp)
    local w, h = tonumber(vp.width) or 1, tonumber(vp.height) or 1
    return w / h < PAGE.portraitAspect
  end

  -- what moves: each person's place and how far in they are ; the floor ; the box ; the Pokémon and its ball
  local cast = {}
  for _, id in ipairs(WHO) do cast[id] = { k = 0, x = 0, lit = 1, on = false } end
  local last, floorY, boxK, shownH, ballAt, monAt, monOut, monK, pageOf, pageAt, pageDir, hourK
  function P.reset(t)
    for _, id in ipairs(WHO) do cast[id].k, cast[id].on = 0, false end
    last, floorY, boxK, shownH, ballAt, monAt, monOut, monK, pageOf, pageAt, pageDir, hourK = t, nil, 0, nil, nil, nil, nil, 0, nil, t, 1, nil
  end
  P.reset(0)
  function P.rest()
    if env.dexSprite then pcall(env.dexSprite.stop) end
    if deps.title.rest then deps.title.rest() end
  end

  local function light() return K.pale() end

  -- ------- the stage
  local glow
  local function glowMesh()
    if glow == nil then
      local v = { { 0, 0, 0, 0, 1, 1, 1, 1 } }
      for i = 0, 48 do
        local a = i / 48 * 2 * pi
        v[#v + 1] = { cos(a), sin(a), 0, 0, 1, 1, 1, 0 }
      end
      local ok, g = pcall(love.graphics.newMesh, v, "fan", "static")
      glow = ok and g or false
    end
    return glow
  end
  local function shine(cx, cy, rx, ry, c, a)
    local G, g = love.graphics, glowMesh()
    if not g or type(g) ~= "userdata" or a <= 0 then return end
    G.setBlendMode("add")
    G.setColor(c[1] / 255, c[2] / 255, c[3] / 255, a)
    G.draw(g, K.X(cx), K.Y(cy), 0, rx * K.sc, ry * K.sc)
    G.setBlendMode("alpha")
  end
  -- the disc they stand on, lit from above
  local function platform(look, cx, y, r, a, t)
    if a <= 0.01 then return end
    local G, retro = love.graphics, K.retro()
    local bright, key = look[4], look[5]
    K.themeHold(true)
    if retro then
      local px = Wd.texel() / K.sc * 2
      local n = max(3, floor(r * 0.23 / px))
      for ring = 1, 2 do
        K.col(ring == 1 and DARK or key, (ring == 1 and 0.55 or 0.95) * a)
        for i = -n, n - 1 do
          local f = 1 - ((i + 0.5) / n) ^ 2
          local w = floor((ring == 1 and r or r * 0.86) * f ^ 0.5 / px) * px
          local k = ring == 1 and 1 or 0.80
          G.rectangle("fill", K.X(cx - w), K.Y(y + i * px * k + (ring == 1 and px or 0)), w * 2 * K.sc, px * K.sc * k + 1)
        end
      end
    else
      K.col(DARK, 0.42 * a)
      G.ellipse("fill", K.X(cx), K.Y(y + 2.2), r * K.sc, r * 0.24 * K.sc, 48)
      K.col(key, 0.92 * a)
      G.ellipse("fill", K.X(cx), K.Y(y), r * K.sc, r * 0.24 * K.sc, 48)
      K.col(bright, 0.42 * a)
      G.ellipse("fill", K.X(cx), K.Y(y), r * 0.80 * K.sc, r * 0.18 * K.sc, 48)
      G.setLineWidth(max(1, 0.8 * K.sc))
      K.col(WHITE, (0.55 + 0.2 * sin(t * 2)) * a)
      G.ellipse("line", K.X(cx), K.Y(y), r * 0.90 * K.sc, r * 0.21 * K.sc, 48)
    end
    K.themeHold(false)
    shine(cx, y, r * 1.5, r * 0.5, bright, 0.34 * a)
  end
  local function beam(cx, y, r, c, a)
    local G = love.graphics
    if a <= 0.01 or K.retro() then return end
    G.setBlendMode("add")
    for i = 1, 3 do
      local w = r * (1.05 - i * 0.22)
      G.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 0.045 * a)
      G.polygon("fill", K.X(cx - w * 0.28), K.Y(-30), K.X(cx + w * 0.28), K.Y(-30), K.X(cx + w), K.Y(y), K.X(cx - w), K.Y(y))
    end
    G.setBlendMode("alpha")
  end
  local function ball(cx, cy, r, turn, open)
    local G, seg = love.graphics, K.retro() and 10 or 28
    local x, y, q = K.X(cx), K.Y(cy), r * K.sc
    G.push()
    G.translate(x, y)
    G.rotate(turn)
    G.setColor(0.10, 0.11, 0.16, 1)
    G.circle("fill", 0, 0, q * 1.14, seg)
    G.setColor(0.96, 0.20, 0.22, 1)
    G.arc("fill", 0, -open * q * 0.5, q, pi, 2 * pi, seg)
    G.setColor(1, 1, 1, 1)
    G.arc("fill", 0, open * q * 0.3, q, 0, pi, seg)
    G.setColor(0.10, 0.11, 0.16, 1)
    G.rectangle("fill", -q, -q * 0.12, q * 2, q * 0.24)
    G.circle("fill", 0, 0, q * 0.36, seg)
    G.setColor(1, 1, 1, 1)
    G.circle("fill", 0, 0, q * 0.2, seg)
    G.pop()
  end

  local speciesOf, spOf, feet = nil, nil, 0.47
  local function pokemon(look, r, cx, foot, size, dt, t)
    if r.ball and not ballAt then ballAt = t end
    if r.mon and not monAt then
      monAt, monOut = t, nil
      local ok, sp = pcall(port.species)
      sp = ok and sp or nil
      spOf = sp
      if spOf and env.dexSprite then
        pcall(env.dexSprite.start, spOf, false)
        -- (its own feet on the ground, not its picture's foot)
        local okM, b = pcall(env.dexSprite.measure, spOf)
        feet = okM and type(b) == "table" and b.fy1 or 0.47
      end
    end
    if not r.mon and monAt and not monOut then monOut = t end
    -- (out of the light: with whoever let it out)
    monK = K.approach(monK, r.mon and 1 or 0, dt, r.mon and 9 or 8)
    if not r.mon and not r.ball and monK < 0.02 then ballAt, monAt, monOut, monK = nil, nil, nil, 0 end
    local bx, by = cx, foot - 3
    if r.mon or monK > 0.02 then
      local e = t - monAt
      local pop = K.outBack(min(1, e / 0.42))
      if monOut then pop = monK end
      local a = monOut and monK or min(1, e / 0.12)
      if spOf and env.dexSprite then
        shine(cx, foot, size * 0.42, size * 0.10, look[4], 0.4 * a)
        env.dexSprite.draw(spOf, cx, foot - size * feet * max(0.05, pop), size, t, e > 0.5 and monAt + 0.5 or nil, max(0.05, pop), a)
        K.rescissor()
      end
      -- (the flash it comes out in, its stars)
      if e < 0.7 and not monOut then
        local f = 1 - e / 0.7
        shine(cx, foot - size * 0.4, size * (0.5 + e), size * (0.5 + e), WHITE, 0.9 * f)
        K.themeHold(true)
        for i = 1, 8 do
          local q = i / 8 * 2 * pi + 0.3
          local d = size * (0.25 + 0.55 * K.outCubic(e / 0.7))
          K.sparkle(cx + cos(q) * d, foot - size * 0.42 + sin(q) * d * 0.8, 4.4 * f, i % 2 == 0 and WHITE or look[4], f, e * 3)
        end
        K.themeHold(false)
      end
    end
    if r.ball then
      -- (thrown down from their hand, a bounce, still)
      local e = min(1, (t - ballAt) / 0.5)
      if monAt then ball(bx, by - 2, 4.6, 0, 0)
      else
        local hop = e < 0.7 and sin(e / 0.7 * pi * 0.5 + pi * 0.5) or 0.22 * sin((e - 0.7) / 0.3 * pi)
        ball(bx + (1 - e) * 26, by - hop * 44, 4.6, (1 - e) * 9, 0)
      end
    end
  end

  -- ------- what's said
  local fitOf, fitRoom, fitScale, fitFace, fitSize
  local function sizeFor(r, room)
    local face = K.width("Mw", SIZE)
    if fitOf ~= r.bookId or fitRoom ~= room or fitScale ~= K.textScale() or fitFace ~= face then
      local w = 0
      for i = 1, r.nBook do w = max(w, K.width(r.book[i], SIZE)) end
      fitOf, fitRoom, fitScale, fitFace = r.bookId, room, K.textScale(), face
      fitSize = w > room and SIZE * room / w or SIZE
    end
    return fitSize
  end
  -- a page that begins, whole, with the line the last one ended with: the words move up to it -> how many lines go out at
  -- the top (old[1..n]), how much of the way is left ; nil: nothing's moving
  local was, nWas, wasAt, old, nOld, oldAt = {}, 0, -1, {}, 0, -1
  local function rolling(r, t)
    local first = r.lines[1]
    if nWas > 1 and t >= wasAt and t - wasAt < 0.25 and first == was[nWas] and first ~= was[1] then
      nOld, oldAt = nWas - 1, t
      for i = 1, nOld do old[i] = was[i] end
    end
    nWas, wasAt = r.nLines, t
    for i = 1, nWas do was[i] = r.lines[i] end
    local k = (t - oldAt) / ROLL
    if nOld < 1 or k < 0 or k >= 1 then nOld = 0 return nil end
    return nOld, 1 - K.outCubic(k)
  end
  local scene = { scene = "rays", c1 = nil, c2 = nil, edge = nil, live = true }
  local function says(m, look, x, y, w, h, a, t)
    local r = m.r
    local paper = Tk.PAPER[K.themeName()] or Tk.PAPER.light
    scene.c1, scene.c2, scene.edge = look[3], look[4], look[5]
    if not K.retro() then
      K.themeHold(true)
      K.shadow(K.R(x, y + 2.4, w, h), 8, 2.4, 0.28 * a)
      K.themeHold(false)
    end
    Tk.box(x, y, w, h, 8, paper[1], paper[2], look[5], 2, 0, scene, a)
    Tk.plate(m.title or m.prof, x + 7, y - 8.4, scene, w - 20, a)
    local size = sizeFor(r, w - 26)
    local step = STEP * (1 + (K.textScale() - 1) * 0.9)
    local n = max(2, r.nLines)
    local y0 = y + (h - n * step) / 2 + (step - size) / 2 + 0.2
    local ink = light() and DARK or WHITE
    local out, rest = rolling(r, t)
    K.themeHold(true)
    if out then
      y0 = y0 + out * step * rest
      K.clip(K.R(x, y + 2.6, w, h - 5.2))
      for i = 1, out do K.text(old[i], x + 12, y0 + (i - 1 - out) * step, size, ink, nil, nil, a * rest) end
    end
    for i = 1, r.nLines do K.text(r.lines[i], x + 12, y0 + (i - 1) * step, size, ink, nil, nil, a) end
    if out then K.unclip() end
    if r.arrow and r.nItems == 0 then
      local G = love.graphics
      local ax, ay = x + w - 11, y + h - 7.6 + sin(t * 6) * 0.9
      K.col(light() and DARK or WHITE, 0.9 * a)
      G.polygon("fill", K.X(ax - 4.1), K.Y(ay - 2.9), K.X(ax + 4.1), K.Y(ay - 2.9), K.X(ax), K.Y(ay + 3.3))
      K.col(look[5], a)
      G.polygon("fill", K.X(ax - 2.6), K.Y(ay - 2.1), K.X(ax + 2.6), K.Y(ay - 2.1), K.X(ax), K.Y(ay + 1.9))
    end
    K.themeHold(false)
  end

  -- ------- the answers
  local M0
  local function wordAt(i) return M0.words[i] end
  local function toneOf(r, i, look)
    if r.menu == "yesno" then return i == 1 and GREEN or RED end
    if r.menu == "gender" then return i == 1 and BLUE or PINK end
    if i == 1 or r.menu == "topics" and i == 2 then return look[5] end
    return GREY
  end
  local function key(m, look, i, x, y, w, h, size)
    local c = toneOf(m.r, i, look)
    local main = m.r.menu == "names" and i == 1
    V.button(m, i, x, y, w, h, min(8, h / 2.6), c, main and "ball" or nil, nil, h * 1.5, 0.90, 0.5, 0.2)
    V.word(m.words[i], x, y + h / 2, size, c, "center", w, w - 8)
  end
  -- wide: a column at the left, its foot at `foot`
  local function column(m, look, x, foot, w, top)
    local n = m.r.nItems
    local gap = 4
    local kh = min(24, max(14, (foot - top - (n - 1) * gap) / n))
    if n <= 2 then kh = min(28, max(kh, K.tap(22))) end
    M0 = m
    local size = Wd.fit(min(11.5, kh * 0.5), w - 14, wordAt, n)
    for i = 1, n do key(m, look, i, x, foot - (n - i + 1) * (kh + gap) + gap, w, kh, size) end
  end
  -- tall: two side by side ; a list's first the whole width
  local function pairs2(m, look, x, y, w, h)
    local n, gap = m.r.nItems, 5
    local first = n > 2 and n % 2 == 1
    local lines = first and 1 + (n - 1) / 2 or ceil(n / 2)
    local kh = min(34, (h - (lines - 1) * gap) / lines)
    local kw = (w - gap) / 2
    M0 = m
    local size = Wd.fit(min(12, kh * 0.46), kw - 12, wordAt, n)
    for i = 1, n do
      if first and i == 1 then key(m, look, 1, x, y, w, kh, min(13, size * 1.15))
      else
        local j = first and i - 2 or i - 1
        key(m, look, i, x + (j % 2) * (kw + gap), y + (floor(j / 2) + (first and 1 or 0)) * (kh + gap), kw, kh, size)
      end
    end
  end

  -- ------- the pages: the buttons, the world
  local CAP = { a = "A", b = "B", start = "START", select = "SELECT", lr = "L R" }
  local function cap(m, look, btn, cx, cy, s)
    if btn == "dpad" then
      K.themeHold(true)
      for i = 1, 2 do
        local g = i == 1 and 1 or 0
        K.col(i == 1 and DARK or look[5])
        local a, b = s * 0.36 + g, s * 1.02 + g * 2
        K.box("fill", K.R(cx - a / 2, cy - b / 2, a, b), i == 1 and 2 or 1.6)
        K.box("fill", K.R(cx - b / 2, cy - a / 2, b, a), i == 1 and 2 or 1.6)
      end
      K.col(WHITE, 0.85)
      local G = love.graphics
      for i = 0, 3 do
        local q = i * pi / 2
        local px, py, u, v = cx + cos(q) * s * 0.36, cy + sin(q) * s * 0.36, cos(q) * s * 0.08, sin(q) * s * 0.08
        G.polygon("fill", K.X(px + u), K.Y(py + v), K.X(px - u - v), K.Y(py - v + u), K.X(px - u + v), K.Y(py - v - u))
      end
      K.themeHold(false)
      return
    end
    local round = btn == "a" or btn == "b"
    local w, h = round and s or s * 1.36, round and s or s * 0.62
    local c = btn == "a" and look[5] or btn == "b" and RED or GREY
    V.button(m, nil, cx - w / 2, cy - h / 2, w, h, round and s / 2 or h / 2.4, c)
    V.word(CAP[btn], cx - w / 2, cy, round and s * 0.56 or h * 0.42, c, "center", w, w - 4, round)
    V.plain()
  end
  local function wraps(s, size, w) return ceil(K.width(s, size) / w * 1.07) end
  local function pageCard(m, look, pw, ph, t)
    local r, tall = m.r, m.tall
    if (r.nRows or 0) < 1 then return end
    local G = love.graphics
    local id = r.kind == "guide" and r.page or 10 + r.page
    if pageOf ~= id then pageDir = (pageOf and id < pageOf) and -1 or 1 pageOf, pageAt = id, t end
    local e = K.outCubic(min(1, (t - pageAt) / 0.34))
    local pad = tall and 8 or 10
    local bh = K.tap(tall and 26 or 21)
    local x, w = pad, pw - pad * 2
    local y, foot = tall and 34 or 24, ph - pad - bh - 7
    local ink = light() and INK or WHITE
    -- (who the world's about, beside its words)
    if r.kind == "world" and env.dexSprite and env.speciesOf then
      if speciesOf == nil then
        local ok, sp = pcall(env.speciesOf, port.worldSpecies())
        speciesOf = ok and sp or false
        if speciesOf then pcall(env.dexSprite.start, speciesOf, false) end
      end
      local s = tall and min(pw * 0.62, (foot - y) * 0.42) or min(pw * 0.30, foot - y)
      local cx, fy = tall and pw / 2 or pad + s * 0.52, tall and y + s * 0.96 or foot - 6
      platform(look, cx, fy, s * 0.5, m.enterPage, t)
      if speciesOf then
        env.dexSprite.draw(speciesOf, cx, fy - s * 0.46, s, t, pageAt, 1, m.enterPage)
        K.rescissor()
      end
      if tall then y = y + s + 14 else x, w = x + s + 10, w - s - 10 end
    end
    if tall then foot = min(foot, y + 190) end
    -- the title, over it
    K.themeHold(true)
    Wd.draw(r.kind == "guide" and m.guide or m.world, tall and 0 or pad + 1, tall and 18 or 13, tall and 14 or 14, INK, tall and "center" or nil, tall and pw or nil, pw - 60, true, m.enterPage)
    for i = 1, r.pages do
      local on = i == r.page
      K.col(WHITE, on and 1 or 0.38)
      local dx = tall and pw / 2 + (i - (r.pages + 1) / 2) * 9 or pw - pad - (r.pages - i) * 9 - 4
      K.box("fill", K.R(dx - (on and 3.4 or 1.8), tall and ph - pad - bh - 5 or 11, on and 6.8 or 3.6, 3.6), 1.8)
    end
    K.themeHold(false)
    if tall then foot = min(foot, ph - pad - bh - 11) end
    K.accent(look[5])
    K.setFade(m.enterPage)
    K.themeHold(true)
    K.shadow(K.R(x, y + 2, w, foot - y), 9, 3, 0.32)
    K.themeHold(false)
    K.glass(K.R(x, y, w, foot - y), 9, 0.96)
    local dx = (1 - e) * 26 * pageDir
    K.setFade(e)
    local n = r.nRows or 1
    local capW = n > 1 and r.rows[1].btn and (tall and 34 or 40) or 0
    local tx, tw = x + 10 + capW, w - 20 - capW
    local rh = (foot - y - 8) / n
    local size = tall and 9.6 or 9.2
    for i = 1, n do
      local s = size
      while s > 4.6 and wraps(r.rows[i].text, s, tw) * s * 1.24 > rh - 5 do s = s - 0.3 end
      size = s
    end
    for i = 1, n do
      local ry = y + 4 + (i - 1) * rh
      if i > 1 then
        K.col(ink, 0.13)
        G.rectangle("fill", K.X(x + 10), K.Y(ry), (w - 20) * K.sc, max(1, 0.5 * K.sc))
      end
      if capW > 0 then cap(m, look, r.rows[i].btn, x + 9 + capW / 2 - 3 + dx * 0.4, ry + rh / 2, min(24, rh * 0.62)) end
      local lines = wraps(r.rows[i].text, size, tw)
      K.text(r.rows[i].text, tx + dx, ry + (rh - lines * size * 1.22) / 2, size, ink, "left", tw)
    end
    K.setFade(1)
    K.accent(nil)
    -- the keys
    V.hit(ID.ALL, 0, 0, K.ww or 1e5, K.wh or 1e5)
    local by, kw = ph - pad - bh, tall and (pw - pad * 2 - 5) / 2 or 74
    if r.back then
      V.button(m, ID.BACK, tall and pad or pw - pad - kw * 2 - 5, by, kw, bh, 7, GREY)
      V.word(m.back, tall and pad or pw - pad - kw * 2 - 5, by + bh / 2, 11, GREY, "center", kw, kw - 8)
    end
    local nx, nw = pw - pad - kw, kw
    if tall and not r.back then nx, nw = pad, pw - pad * 2 end
    V.button(m, ID.NEXT, nx, by, nw, bh, 7, look[5], "ball", nil, bh * 1.4, 0.88, 0.5, 0.2)
    V.word(m.next, nx, by + bh / 2, 12, look[5], "center", nw, nw - 10)
  end

  -- ------- the clock
  local digits = K.textCache(function(n) return tostring(n) end)
  local two = K.textCache(function(n) return ("%02d"):format(n) end)
  local function sky(m, pw, floorAt, t, dt)
    local r = m.r
    local h = (r.hour or 10) + (r.minute or 0) / 60
    -- (the short way round midnight)
    if not hourK then hourK = h end
    local d = (h - hourK + 12) % 24 - 12
    hourK = (hourK + d * (1 - exp(-dt * 7))) % 24
    local night = max(0, min(1, (hourK < 12 and 6.5 - hourK or hourK - 17.5) / 2))
    local G = love.graphics
    G.setColor(NIGHT[1] / 255, NIGHT[2] / 255, NIGHT[3] / 255, 0.72 * night)
    G.rectangle("fill", 0, 0, K.ww or 1e5, K.wh or 1e5)
    if night > 0.05 then
      K.themeHold(true)
      for i = 1, 22 do
        local sx, sy = (i * 61.8) % pw, (i * 37.3) % (floorAt * 0.8)
        K.sparkle(sx, sy, 0.9 + (i % 3) * 0.5, WHITE, night * (0.45 + 0.4 * sin(t * (1 + i % 4 * 0.4) + i)), 0)
      end
      K.themeHold(false)
    end
    -- (each crosses in its own twelve hours: the sun from six, the moon from eighteen)
    for i = 1, 2 do
      local p = ((hourK - (i == 1 and 6 or 18)) % 24) / 12
      if p < 1.06 or p > 23.3 / 12 then
        if p > 1.5 then p = p - 2 end
        local x, y = pw * (0.08 + 0.84 * p), floorAt * (0.92 - 0.78 * sin(max(0, min(1, p)) * pi))
        local c = i == 1 and SUN or MOON
        shine(x, y, 34, 34, c, 0.6)
        K.themeHold(true)
        K.col(c)
        G.circle("fill", K.X(x), K.Y(y), 9 * K.sc, K.retro() and 10 or 40)
        if i == 2 then
          K.col(NIGHT, 0.20)
          G.circle("fill", K.X(x - 3), K.Y(y - 2), 2.2 * K.sc, 16)
          G.circle("fill", K.X(x + 3.4), K.Y(y + 2.4), 1.6 * K.sc, 16)
        end
        K.themeHold(false)
      end
    end
  end
  local function clockCard(m, look, cx, y, w, h)
    local r = m.r
    local ink = light() and INK or WHITE
    local x = cx - w / 2
    K.accent(look[5])
    K.themeHold(true)
    K.shadow(K.R(x, y + 2, w, h), 9, 3, 0.32)
    K.themeHold(false)
    K.glass(K.R(x, y, w, h), 9, 0.96)
    K.accent(nil)
    local set = r.phase
    local kw = set and K.tap(24) or 0
    local tw = w - 16 - (set and kw + 6 or 0)
    local big = min(h * 0.42, 30, tw * 0.26)
    local hh = (r.hour or 0) % 12
    if hh == 0 then hh = 12 end
    local ty = y + h * (r.value and 0.44 or 0.5)
    -- (the part being set in the game's colour, the other waiting)
    Wd.draw(":", x + 8, ty, big, nil, "center", tw, nil, false, 0.6, ink)
    local half = tw / 2 - big * 0.34
    Wd.draw(digits(hh), x + 8, ty, big, nil, "right", half, half, false, set == "minute" and 0.45 or 1, set == "hour" and look[5] or ink)
    Wd.draw(two(r.minute or 0), x + 8 + tw / 2 + big * 0.34, ty, big, nil, nil, nil, half, false, set == "hour" and 0.45 or 1, set == "minute" and look[5] or ink)
    if r.value then K.bold(r.value, x + 8, y + h * 0.76, K.fit(r.value, 8.6, tw), ink, "center", tw, 0.85) end
    if set then
      local kh = (h - 16 - 5) / 2
      for i = 1, 2 do
        local id, ky = i == 1 and ID.UP or ID.DOWN, y + 8 + (i - 1) * (kh + 5)
        V.button(m, id, x + w - 8 - kw, ky, kw, kh, 6, look[5])
        local drop = V.key()
        local ax, ay, s = x + w - 8 - kw / 2, ky + kh / 2 + drop, min(6, kh * 0.28)
        local d = i == 1 and -1 or 1
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.polygon("fill", K.X(ax - s), K.Y(ay - s * 0.5 * d), K.X(ax + s), K.Y(ay - s * 0.5 * d), K.X(ax), K.Y(ay + s * 0.7 * d))
      end
      V.plain()
    end
  end

  -- ------- the page
  local VP, AREA = { width = 0, height = 0 }, { 0, 0, 1, 1 }
  local kbHits = 0
  function P.draw(G, vp, sx, sy, sw, sh, m, t)
    local look = deps.looks[m.game] or deps.looks.emerald
    local r = m.r
    local dt = max(0, min(0.1, t - (last or t)))
    last = t
    m.c1, m.c2 = look[5], look[3]
    VP.width, VP.height = vp.width, vp.height
    AREA[1], AREA[2], AREA[3], AREA[4] = sx, sy, sw, sh
    m.enterPage = K.outCubic(m.enter)
    local came = m.enter
    m.enter = r.menu and m.menuAt and min(1, (t - m.menuAt) / 0.45) or came
    local pw, ph = V.begin(G, VP, AREA, m, t, PAGE)
    m.enter = came
    V.setBounds(0, 0, vp.width, vp.height)
    Tk.time(t)
    kbHits = 0
    local tall = m.tall
    local pad = tall and 8 or 10
    local speech = r.kind ~= "guide" and r.kind ~= "world"

    -- where the box, the keyboard and the floor are
    local ts = K.textScale() - 1
    local boxH = 2 * STEP * (1 + ts * 0.9) + 17
    if r.nBook > 0 and r.nLines > 2 then boxH = boxH + (r.nLines - 2) * STEP end
    local boxW = tall and pw - pad * 2 or min(250, pw - pad * 2)
    local under = tall and min(112, ph * 0.31) or 0
    local boxY = ph - pad - 2 - boxH - under
    local kbW = tall and pw - 8 or min(230, pw - pad * 2)
    local kbH = r.naming and Kb.height(kbW) or 0
    local kbY = ph - 5 - kbH
    local wantFloor = r.naming and kbY - (tall and 30 or 17) or boxY - (tall and 16 or 13)
    floorY = floorY and K.approach(floorY, wantFloor, dt, 9) or wantFloor
    local tallest = tall and min(pw * 0.86, (wantFloor - 22)) or min(ph * 0.66, wantFloor - 8)
    shownH = shownH and K.approach(shownH, tallest, dt, 9) or tallest

    local side = not tall and r.menu ~= nil and r.kind ~= "clock"
    local cx = side and pw * 0.68 or pw / 2
    deps.title.backdrop(G, vp, look, K.X(pw / 2), K.Y(floorY - shownH * 0.45), t)
    if speech and r.kind == "clock" then sky(m, pw, floorY, t, dt) end
    V.hit(ID.ALL, 0, 0, vp.width, vp.height)

    if speech then
      -- the people
      local gone = r.gone or 0
      local gap = tall and pw * 0.24 or min(pw * 0.15, shownH * 0.42)
      local me = r.female and "girl" or "boy"
      for _, id in ipairs(WHO) do
        local c = cast[id]
        local on = r.kind == "speech" and (r.who == id or r.who == "player" and (id == me or r.both and (id == "boy" or id == "girl")))
        local x = cx
        if r.both and r.who == "player" then x = cx + (id == "boy" and -gap or gap) end
        if r.mon or r.ball then x = tall and pw * 0.67 or x + (id == "prof" and shownH * 0.16 or 0) end
        if on and c.k < 0.02 then c.x, c.lit = x + (r.both and (id == "boy" and -14 or 14) or 26), 1 end
        c.k = K.approach(c.k, on and 1 or 0, dt, on and 6 or 9)
        if on then c.x = K.approach(c.x, x, dt, 8) end
        c.lit = K.approach(c.lit, (not r.both or id == me) and 1 or 0.42, dt, 12)
        c.on = on
      end
      for _, id in ipairs(WHO) do
        local c = cast[id]
        if c.k > 0.01 then
          local a = c.k * (1 - gone)
          beam(c.x, floorY, shownH * 0.62, look[4], a * c.lit)
          platform(look, c.x, floorY, shownH * (r.both and 0.36 or 0.44), a * (0.4 + 0.6 * c.lit), t)
        end
      end
      for _, id in ipairs(WHO) do
        local c = cast[id]
        if c.k > 0.01 then
          if gone > 0 then shine(c.x, floorY - shownH * 0.4, shownH * (0.3 + gone), shownH * (0.3 + gone), WHITE, gone) end
          port.draw(id == "boy" and "player" or id == "girl" and "player" or id, id == "girl", c.x, floorY + 1 - gone * shownH * 0.22, shownH, c.k * (gone > 0.9 and 1 - (gone - 0.9) * 10 or 1), gone > 0 and 1 - gone * 0.72 or nil, c.lit)
          if r.both then V.hit(id == "boy" and 1 or 2, K.X(c.x - gap), K.Y(floorY - shownH), gap * 2 * K.sc, (shownH + 8) * K.sc) end
        end
      end
      pokemon(look, r, r.alone and cx or tall and pw * 0.26 or cx - shownH * 0.64, floorY + 3, tall and min(pw * 0.52, shownH * 0.8) or shownH * 0.92, dt, t)

      -- what's said
      boxK = K.approach(boxK, r.nLines > 0 and not r.naming and gone == 0 and 1 or 0, dt, 14)
      if boxK > 0.02 and r.nLines > 0 then
        says(m, look, (pw - boxW) / 2, boxY + (1 - boxK) * 14, boxW, boxH, boxK, t)
        if tall and r.arrow and r.nItems == 0 then
          K.themeHold(true)
          Wd.draw(m.tap, 0, boxY + boxH + under * 0.45, 9, nil, "center", pw, pw - 30, false, 0.6 + 0.25 * K.pulse(), WHITE)
          K.themeHold(false)
        end
      end
      if r.kind == "clock" then
        local h = tall and 84 or min(74, boxY - 9 - K.tap(19) - 14)
        clockCard(m, look, pw / 2, tall and floorY - 30 - h or min((boxY - 9 - h) / 2 + 2, boxY - 5 - K.tap(19) - 5 - h), tall and pw - pad * 2 or 168, h)
      end
      if r.menu and r.nItems > 0 and not r.naming then
        if tall then pairs2(m, look, pad, boxY + boxH + 8, pw - pad * 2, under - 6)
        elseif r.kind == "clock" then
          local w = (min(150, pw * 0.5) - 5) / 2
          local x = (pw - boxW) / 2 + boxW - w * 2 - 5
          local kh = K.tap(19)
          for i = 1, 2 do key(m, look, i, x + (i - 1) * (w + 5), boxY - kh - 5, w, kh, 10.5) end
        else column(m, look, pad + 2, boxY - 13, max(74, min(104, pw * 0.34)), 10) end
      end
      if r.naming and m.kb then
        local e = K.outCubic(min(1, (t - m.kbAt) / 0.34))
        local x, y = (pw - kbW) / 2, kbY + (1 - e) * (kbH + 20)
        K.accent(look[5])
        Kb.draw(m.kb, x, y, kbW, t, ID.KEY, m.kbOk, r.seed ~= "" and r.seed or nil)
        K.accent(nil)
        Tk.plate(r.rival and m.rivalName or m.yourName, x + 6, y - 12.4, scene, kbW - 20, e)
        kbHits = #K.hits
      end
    else
      boxK = 0
      pageCard(m, look, pw, ph, t)
    end

    -- in from the dark, out into the light
    if m.enter < 1 then
      G.setColor(0, 0, 0, (1 - m.enter) ^ 2)
      G.rectangle("fill", 0, 0, vp.width, vp.height)
    end
    local w = max(r.white or 0, (r.gone or 0) ^ 4)
    if w > 0 then
      G.setColor(1, 1, 1, w)
      G.rectangle("fill", 0, 0, vp.width, vp.height)
    end
    G.setColor(1, 1, 1, 1)
  end

  function P.hitAt(x, y)
    if kbHits > 0 then
      local h = K.hitAt(K.hits, kbHits, x, y)
      local arg = h and h.kind == "win" and tonumber(h.arg)
      if arg and arg > ID.KEY then return arg end
      return nil
    end
    return V.hitAt(x, y)
  end
  function P.at(id)
    if id > ID.KEY then
      for i = 1, kbHits do
        local h = K.hits[i]
        if h.arg == id then return h[1] + h[3] / 2, h[2] + h[4] / 2 end
      end
      return nil
    end
    return V.at(id)
  end
  function P.flush() V.flush() if deps.title.flush then deps.title.flush() end end
  return P
end
