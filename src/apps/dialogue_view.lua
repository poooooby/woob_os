-- The dialogue boxes' drawing (what's said and who says it: src/dialogue.lua): a box after the START menu and the touch
-- battle panel -- a bevelled frame over a lip, lettering that leans, one light crossing -- in the player's theme, and for
-- a trainer a scene of their own at its right side (src/dialogue_looks.lua).
--
--   V = view(K, env, deps)   deps: words (src/battle_words.lua's Wd) ; keys (an instance of the battle panel's view: its
--                            buttons) ; shaders (src/dialogue_shaders.lua) ; counter (src/apps/counter_view.lua: lists
--                            on rows, else on keys) ; log(fmt, ...)
--   V.draw(G, vp, area, m, t)   vp the window with the game's picture in it ; area the room over the touch pad | nil
--   V.room(vp, area) -> units the words have across ; V.SIZE, V.STEP (their size, a line's height, before the text size)
--   V.most(vp) -> a list's rows shown at once ; V.pitch() -> one's height, pixels
--   V.hitAt(x, y) -> an answer's number | "box" | a list's "panel", "close", "up", "down" | nil ; V.flush()
--
-- m: text (src/dialogue.lua's page, `book` every page of what's said: lines[i] = { n, runs[j] = { n, cum[k], ink } }), shown (how many letters) ; name ;
--    look ; sign ; arrow ; enter 0..1 ; since (the scene's clock's start)
--    high, foot, wide: a box of its own height, this far off the picture's foot, this wide (a battle's)
--    choices[1..nChoices] (nShow of them from base + 1), sel, cols, pressId, pressK, rise 0..1 ; infos[1..nInfos] { label, value }
--    rows: as rows (src/apps/counter_view.lua: tails, dear, goods, leave, scroll)

local floor, ceil, max, min, sin, abs = math.floor, math.ceil, math.max, math.min, math.sin, math.abs
local WHITE, DARK = { 255, 255, 255 }, { 34, 38, 52 }
local BLUE, GREY, GREEN, RED = { 30, 116, 255 }, { 104, 114, 138 }, { 20, 186, 92 }, { 244, 44, 54 }
local SIZE, STEP = 8.4, 12
local PADX, PADY, LIP, RAD = 11, 8, 2.4, 7.5
local FOOT = 4
local ROLL = 0.15              -- (seconds the words take a line up)
-- (still scenes are held at one moment, a good one)
local HELD = 11.3
-- the paper, by theme: its top and its foot
local PAPER = {
  light = { { 255, 255, 255 }, { 226, 233, 245 } }, dark = { { 52, 55, 68 }, { 30, 32, 42 } }, oled = { { 22, 23, 30 }, { 4, 4, 7 } },
  retro = { { 255, 253, 244 }, { 236, 232, 214 } }, retroDark = { { 48, 56, 98 }, { 30, 36, 66 } },
  heartGold = { { 255, 254, 249 }, { 250, 241, 219 } }, soulSilver = { { 56, 70, 106 }, { 33, 43, 72 } },
  black = { { 38, 42, 54 }, { 17, 19, 27 } }, white = { { 255, 255, 255 }, { 228, 232, 241 } },
}

return function(K, env, deps)
  local V = { SIZE = SIZE, STEP = STEP }
  local Wd, keys, S = deps.words, deps.keys, deps.shaders
  local made, forms = {}, { johto = {}, unova = {} }
  local RECT, A, B, C, D, E = { 0, 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }
  local boxHit = { 0, 0, 0, 0 }
  local clock = 0

  local function shader(name)
    -- (kept by the theme's shapes too: HeartGold's curves, White's cut corners)
    local form = K.shape()
    local of = form and forms[form] or made
    local s = of[name]
    if s == nil then
      local ok, got = pcall(function() return love.graphics.newShader(S.box(name ~= "" and name or nil, nil, form)) end)
      s = ok and got or false
      if not s and deps.log then deps.log("a dialogue box's %s shader: %s", name, tostring(got)) end
      of[name] = s
    end
    return s
  end
  -- (a shader leaves out what a scene never reads)
  local function send(s, name, v) if s:hasUniform(name) then s:send(name, v) end end
  local function tone(to, c) to[1], to[2], to[3] = c[1] / 255, c[2] / 255, c[3] / 255 return to end

  -- (the theme's frame: START's edge has the same ; key: a chosen key's, under white words)
  local function frame(key)
    local Lk = K.look and K.look()
    return Lk and Lk.edge and Lk.edge(BLUE, key) or BLUE
  end

  -- a box: x, y, w, h units ; top, foot its paper, edge its frame's colour ; bw the frame's width (0: a plate) ;
  -- skew ; look (its scene) ; a clear
  local function box(x, y, w, h, rad, top, foot, edge, bw, skew, look, a)
    local G, sc, retro = love.graphics, K.sc, K.retro()
    local s = shader(look and look.scene or "") or shader("")
    if not s then
      K.themeHold(true)
      K.col(edge, a) K.box("fill", K.R(x, y, w, h + LIP), rad)
      K.col(top, a) K.box("fill", K.R(x + bw, y + bw, w - bw * 2, h - bw * 2), max(0, rad - bw))
      K.themeHold(false)
      return
    end
    local form, waist = K.shape(), 0
    if form == "johto" then
      -- (the keys' shape: a small corner, and what's framed drawn in a little at the waist)
      rad, skew = K.corner(h), 0
      if bw > 0 then waist = K.waist(w, h) end
      bw = bw * 1.15
    elseif form == "unova" then
      if bw > 0 then rad, bw = rad * 1.1, max(0.9, bw * 0.62) else rad = min(h * 0.46, max(rad, 5)) end
    end
    local px = Wd.texel()
    local X, Y, W, H = K.X(x), K.Y(y), w * sc, h * sc
    if retro then X, Y, W, H = floor(X / px) * px, floor(Y / px) * px, floor(W / px) * px, floor(H / px) * px end
    RECT[1], RECT[2], RECT[3], RECT[4] = X, Y, W, H
    s:send("rect", RECT)
    s:send("rad", retro and min(3 * px, H / 2) or min(rad * sc, H / 2))
    s:send("lip", retro and 4 * px or LIP * sc)
    s:send("unit", sc)
    s:send("res", Wd.dpi())
    s:send("px", retro and px or 0)
    s:send("skew", skew or 0)
    s:send("bw", retro and (bw > 0 and 2 * px or 0) or bw * sc)
    s:send("top", tone(A, top))
    s:send("foot", tone(B, foot))
    s:send("edge", tone(C, edge))
    s:send("alpha", a)
    if form then
      local Lk = K.look()
      if Lk then Lk.send(s, bw <= 0 and 1 or h < 26 and 0.4 or 0, bw <= 0, waist * sc) end
    end
    if look then
      send(s, "c1", tone(D, look.c1))
      send(s, "c2", tone(E, look.c2))
      local tt = look.live and clock or HELD
      if retro and look.live then tt = floor(tt * 10) / 10 end
      send(s, "t", tt % 3600)
      send(s, "strong", look.live and 0.94 or 0.72)
      send(s, "reach", min(w * 0.56, 122))
    end
    G.setShader(s)
    G.setColor(1, 1, 1, 1)
    local o = abs(skew or 0) * H / 2 + 2 * sc
    G.rectangle("fill", X - o, Y - 2 * sc, W + o * 2, H + (LIP + 4) * sc)
    G.setShader()
  end
  V.box = box

  -- where it goes: the scale, the units across, the middle, the foot (units)
  local function place(vp, area)
    local gw, gh = tonumber(vp.gameWidth) or vp.width, tonumber(vp.gameHeight) or vp.height
    local gs = tonumber(vp.scale) or gw / 240
    local tall = vp.height > vp.width * 1.2
    if tall then
      -- (upright: across the screen, bigger, at the foot of it over the touch pad's buttons)
      local sc = vp.width / 200
      local foot = area and area[2] + area[4] or vp.height - 6
      return sc, 200, vp.width / 2, foot / sc, true
    end
    local foot = min((tonumber(vp.gameY) or 0) + gh, area and area[2] + area[4] or vp.height)
    local w = min(gw, vp.width) / gs
    return gs, w, (tonumber(vp.gameX) or 0) + gw / 2, foot / gs, false
  end
  local function widthOf(room) return min(230, room - 8) end
  function V.room(vp, area)
    local sc, room = place(vp, area)
    return widthOf(room) - PADX * 2 - 7, sc
  end

  local function inkOf(look, dark)
    if look and look.top then return WHITE end
    return dark and WHITE or DARK
  end

  -- (one size for all that's said, by its widest line: a long one is written smaller, never past the box)
  local function sizeFor(tx, room, clear)
    local face = K.width("Mw", SIZE)
    if tx.room ~= room or tx.clear ~= clear or tx.scale ~= K.textScale() or tx.face ~= face then
      local w = 0
      for p = 1, #tx.book do
        local lines = tx.book[p].lines
        for i = 1, #lines do
          local lw = 0
          for j = 1, #lines[i].runs do local r = lines[i].runs[j] lw = lw + K.width(r.cum[r.n], SIZE) end
          w = max(w, lw)
        end
      end
      -- (clear of the symbol at the right too, as long as that doesn't make it small: the symbol gives way then)
      local size = w > room and SIZE * room / w or SIZE
      if clear and w > room - clear then size = min(size, max(SIZE * (room - clear) / w, SIZE * 0.78)) end
      tx.over = clear ~= nil and size * w / SIZE > room - clear + 3
      tx.room, tx.scale, tx.face, tx.clear, tx.size = room, K.textScale(), face, clear, size
    end
    return tx.size
  end
  -- a page that begins, whole, with the line the last one ended with: the words move up to it, those over it out at the
  -- top -> the page they were on, how much of the way is left ; nil: nothing's moving
  local was, wasAt, old, oldAt = nil, -1, nil, -1
  local function same(p, q)
    if p == q then return p.n > 0 end
    if p.n == 0 or p.n ~= q.n or #p.runs ~= #q.runs then return false end
    for i = 1, #p.runs do
      local a, b = p.runs[i], q.runs[i]
      if a.cum[a.n] ~= b.cum[b.n] then return false end
    end
    return true
  end
  local function rolling(tx, shown, t)
    if tx ~= was then
      local n = was and t >= wasAt and t - wasAt < 0.25 and #was.lines or 0
      local first = tx.lines[1]
      old = nil
      if n > 1 and first and shown >= first.n and same(was.lines[n], first) then old, oldAt = was, t end
      was = tx
    end
    wasAt = t
    if not old then return nil end
    local k = (t - oldAt) / ROLL
    if k < 0 or k >= 1 then old = nil return nil end
    return old, 1 - K.outCubic(k)
  end
  local function words(tx, left, last, x, y, step, ink, a, SIZE, dark)
    for i = 1, last do
      if left <= 0 then return end
      local ln = tx.lines[i]
      local px, yy = x, y + (i - 1) * step
      for j = 1, #ln.runs do
        local r = ln.runs[j]
        if left <= 0 then break end
        local n = min(left, r.n)
        if n > 0 then
          K.text(r.cum[n], px, yy, SIZE, r.ink and (dark and r.ink.dark or r.ink.light) or ink, nil, nil, a)
          px = px + K.width(r.cum[r.n], SIZE)
        end
        left = left - r.n
      end
      -- (the line's own end counts as a letter, as it does to the game)
      left = left - 1
    end
  end

  local function plate(name, x, y, look, maxW, a)
    local edge = look and look.edge or frame()
    local h, size = 13, 7.6
    local tw = min(Wd.width(name, size), maxW - 34)
    local lean = K.retro() and 0 or 0.34
    -- (room at both ends: the lean takes some of it, more at the right)
    local w = tw + 28
    if K.shape() == "johto" then K.echo(x + w, y, h, edge, a)
    elseif not K.retro() then
      -- two slashes after it
      for i = 1, 2 do
        K.themeHold(true)
        K.col(edge, a * (i == 1 and 0.75 or 0.4))
        K.slant(K.R(x + w + 0.6 + (i - 1) * 5.2, y + 1.2, 6.6, h - 1), h * lean)
        K.themeHold(false)
      end
    end
    local top = K.themeHold and edge
    box(x, y, w, h, 3, top, edge, edge, 0, lean, nil, a)
    Wd.draw(name, x + 12, y + h / 2, size, edge, nil, nil, maxW - 34, false, a)
    return w
  end

  -- (the New Game screens' boxes, in a page of their own: src/apps/newgame_view.lua)
  V.plate = plate
  function V.time(t) clock = t end
  V.PAPER = PAPER

  local GO = { GREEN, RED }
  local function more(x, y, dir, t)
    local G, k = love.graphics, sin(t * 5) * 0.6 * dir
    K.themeHold(true)
    for i = 1, 2 do
      local s = i == 1 and 4.6 or 3
      K.col(i == 1 and DARK or WHITE)
      G.polygon("fill", K.X(x - s), K.Y(y + k - s * 0.55 * dir), K.X(x + s), K.Y(y + k - s * 0.55 * dir), K.X(x), K.Y(y + k + s * 0.7 * dir))
    end
    K.themeHold(false)
  end
  local km = { sel = 0, focus = true, pressId = nil, pressK = 0, enter = 1 }
  local function answers(m, right, foot, room, tall, vp, area, t, plateEnd)
    local n, base, cols = m.nShow or m.nChoices, m.base or 0, max(1, m.cols or 1)
    local rows = ceil(n / cols)
    local two = m.yesno and n == 2
    local size = tall and 9.4 or 8.2
    local bh, gap = two and (tall and 21 or 17) or (tall and 17 or 14), tall and 6 or 4.6
    -- (a long list made to fit over the words)
    local high = foot - 8
    if area then high = foot - area[2] / K.sc - 6 end
    local each = min(bh + gap, high / rows)
    bh, gap = min(bh, each * 0.78), each - min(bh, each * 0.78)
    size = min(size, bh * 0.56)
    local w = 0
    for i = 1, m.nChoices do w = max(w, Wd.width(m.choices[i], size)) end
    local bw = min(max(tall and 70 or 52, w + 22), (room - 10 - (cols - 1) * 5) / cols)
    km.sel, km.pressId, km.pressK, km.enter = m.sel, m.pressId, m.pressK or 0, m.rise or 1
    keys.reset(km, t)
    local x0 = right - bw * cols - (cols - 1) * 5
    if two and tall then x0 = right - bw end
    -- (a long name's plate reaches under them: over it)
    if plateEnd > x0 then foot = foot - min(8, max(0, high - rows * (bh + gap))) end
    local y0 = foot - rows * (bh + gap)
    for i = 1, n do
      local x = x0 + ((i - 1) % cols) * (bw + 5)
      local y = y0 + floor((i - 1) / cols) * (bh + gap)
      local c = two and GO[i] or i + base == m.sel and frame(true) or GREY
      keys.button(km, i + base, x, y, bw, bh, min(6, bh / 2), c)
      keys.word(m.choices[i + base], x, y + bh / 2, size, c, "center", bw, bw - 8)
    end
    keys.plain()
    -- (more of a long list above, below)
    if base > 0 then more(x0 + bw / 2, y0 - 4.5, -1, t) end
    if base + n < m.nChoices then more(x0 + bw / 2, foot - gap + LIP + 3.5, 1, t) end
  end

  local Cv
  local function info(m, x, y, a, tall, but)
    if Cv then
      for i = 1, m.nInfos do
        if i ~= but then
          Cv.purse(m.infos[i], x, y, nil, tall and 15 or 12.5, tall and 7.4 or 6.4, a)
          y = y + (tall and 21 or 18)
        end
      end
      return
    end
    for i = 1, m.nInfos do
      local v = m.infos[i]
      local size = 7
      local w = max(Wd.width(v.value, size), v.label and K.width(v.label, 5) or 0) + 20
      local h = v.label and 22 or 15
      local P = PAPER[K.themeName()] or PAPER.light
      local dark = not K.pale()
      box(x, y, w, h, 5, P[1], P[2], frame(), 1.7, 0, nil, a)
      K.themeHold(true)
      if v.label then K.text(v.label, x + 8, y + 3.6, 5, dark and WHITE or DARK, nil, nil, 0.72 * a) end
      K.themeHold(false)
      Wd.draw(v.value, x, y + h - (v.label and 6.8 or 7.5), size, nil, "right", w - 9, nil, false, a, dark and WHITE or DARK)
      y = y + h + 7
    end
  end

  local F = {}
  Cv = deps.counter and deps.counter(K, env, { V = V, words = Wd, keys = keys, box = box, more = more, frame = frame,
    PAPER = PAPER, DARK = DARK, LIP = LIP, RAD = RAD }) or nil
  V.counter = Cv
  function V.most(vp) return Cv and Cv.most(vp.height > vp.width * 1.2) or 7 end
  function V.pitch() return Cv and Cv.pitch or 1 end

  function V.draw(G, vp, area, m, t)
    clock = t
    local sc, room, cx, foot, tall = place(vp, area)
    K.place(G, cx - room / 2 * sc, 0, sc, t)
    keys.clear()
    boxHit[3] = 0
    local e = m.enter or 1
    e = 1 - (1 - min(1, max(0, e))) ^ 3
    local a = min(1, e * 1.5) * (m.fade or 1)
    if a <= 0 then return end
    local look, retro = m.look, K.retro()
    local name = K.themeName()
    local dark = not K.pale()
    local bw = m.wide or widthOf(room)
    local x = (room - bw) / 2
    local bottom = foot - (m.foot or FOOT) - LIP + (1 - e) * 16
    local top, plateEnd = bottom, 0
    if m.text then
      local ts = K.textScale()
      local step = STEP * (1 + (ts - 1) * 0.9)
      local n = max(2, #m.text.lines)
      local bh = n * step + PADY * 2 - 1.5
      local more = max(0, (m.high or 0) - bh)
      bh = bh + more
      local wide = bw - PADX * 2 - 7
      local clear = look and (look.mark or look.letter) and 32 or nil
      local SIZE = sizeFor(m.text, wide, clear)
      local ma = clear and m.text.over and a * 0.26 or a
      top = bottom - bh
      local P = PAPER[name] or PAPER.light
      local edge = look and look.edge or m.sign and GREY or frame()
      if not retro then
        K.themeHold(true)
        K.shadow(K.R(x, top + 2.4, bw, bh), RAD, 2, 0.26 * a)
        K.themeHold(false)
      end
      box(x, top, bw, bh, RAD, look and look.top or P[1], look and look.foot or P[2], edge, 2, 0, look, a)
      K.themeHold(true)
      if look and (look.mark or look.letter) then
        local s = min(bh * 0.66, 32)
        local mx, my = x + bw - 31, top + bh / 2
        local float = look.live and sin(t * 1.3) * 0.7 or 0
        if look.letter then
          Wd.draw(look.letter, mx - 14, my, s * 1.02, edge, "center", 28, nil, true, ma)
        elseif K.sprite then
          -- (a disc under it, so the scene never swallows it)
          K.sprite("type" .. look.mark, mx + 0.7, my + float + 0.9, s, 0, DARK, 0.42 * ma)
          K.sprite("type" .. look.mark, mx, my + float, s, 0, WHITE, ma)
        end
      end
      local ty, ink, deep = top + PADY + more / 2 + (step - SIZE) / 2 - 1.6, inkOf(look, dark), dark or look and look.top
      local before, rest = rolling(m.text, m.shown, t)
      if before then
        local up = (#before.lines - 1) * step
        ty = ty + up * rest
        K.clip(K.R(x, top + 2.6, bw, bh - 5.2))
        words(before, 1e6, #before.lines - 1, x + PADX, ty - up, step, ink, a * rest, SIZE, deep)
      end
      words(m.text, m.shown, #m.text.lines, x + PADX, ty, step, ink, a, SIZE, deep)
      if before then K.unclip() end
      if m.arrow and m.nChoices == 0 then
        local ax, ay = x + bw - 10, top + bh - 7.4 + sin(t * 6) * 0.9
        K.col(dark and WHITE or DARK, 0.9 * a)
        G.polygon("fill", K.X(ax - 4.1), K.Y(ay - 2.9), K.X(ax + 4.1), K.Y(ay - 2.9), K.X(ax), K.Y(ay + 3.3))
        K.col(edge, a)
        G.polygon("fill", K.X(ax - 2.6), K.Y(ay - 2.1), K.X(ax + 2.6), K.Y(ay - 2.1), K.X(ax), K.Y(ay + 1.9))
      end
      K.themeHold(false)
      if m.name then plateEnd = x + 7 + plate(m.name, x + 7, top - 8.4, look, bw - 20, a) + (retro and 0 or 12) end
      boxHit[1], boxHit[2], boxHit[3], boxHit[4] = K.X(x), K.Y(top), bw * sc, (bh + LIP) * sc
    end
    local gy = tall and (area and area[2] or 0) / sc + 8 or (tonumber(vp.gameY) or 0) / sc + 6
    if Cv and m.rows and m.nChoices > 0 then
      F.x, F.bw, F.room, F.tall, F.a, F.t, F.gy = x, bw, room, tall, a, t, gy
      F.foot = top + (m.text and 0 or 6)
      if not tall then info(m, x, gy, a, tall, m.purse) end
      Cv.draw(m, F)
      G.setColor(1, 1, 1, 1)
      return
    end
    if m.nInfos > 0 then info(m, x, gy, a, tall) end
    if m.nChoices > 0 then answers(m, x + bw - 1, top - (m.text and 5 or 0), room, tall, vp, area, t, plateEnd) end
    G.setColor(1, 1, 1, 1)
  end

  function V.hitAt(x, y)
    local id = keys.hitAt(x, y)
    if id then return id end
    if boxHit[3] > 0 and x >= boxHit[1] and y >= boxHit[2] and x < boxHit[1] + boxHit[3] and y < boxHit[2] + boxHit[4] then return "box" end
  end
  function V.at(id)
    if id == "box" then return boxHit[1] + boxHit[3] / 2, boxHit[2] + boxHit[4] / 2 end
    return keys.at(id)
  end
  function V.flush() keys.flush() end
  return V
end
