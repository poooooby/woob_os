-- A battle's screen drawn (what's in it: src/battleui.lua): the HP boxes, their words and marks, what they wear
-- (src/battleui_shaders.lua), the commands, the moves, a level's stats. What's said and its answers are the dialogue
-- boxes' own drawing (src/apps/dialogue_view.lua).
--
--   V = view(K, env, deps)   deps: words (Wd) ; keys (an instance of the battle panel's view: its buttons) ;
--                            dialogue (an instance of the dialogue boxes' view) ; shaders ; log(fmt, ...)
--   V.box(m, t)              one HP box, K placed on the game's 240 x 160 ; V.menu(m, t) ; V.stats(m, t) ; V.flush()
--   V.SIZE.foe / mine / slim   { w, h }
--
-- A page L (menu, ground, stats): { w, y, h, ground, ask } -- its width, the board's top and height, the ground's top,
-- the question's width (0: none) ; nil: the GBA games' 240 x 160. The Game Boy games' are src/gb/battleui.lua's.
--
-- m of a box: id, foe, slim, x, y ; name, sex "m" | "f" | nil, lv, hp, max, ghost (the bar's trailing end), exp, cond, tag
--   (another mod's condition's word), caught, balls (the Safari Zone's), wear, c1, c2, mark (its word), types[1..nTypes],
--   chips[1..nChips] { text, up } ; hit { fx, u, c1, c2, n, word, crit } ; heal, level 0..1 | nil ; a clear

local floor, max, min, sin = math.floor, math.max, math.min, math.sin
local WHITE, DARK, WELL = { 255, 255, 255 }, { 22, 26, 40 }, { 20, 24, 38 }
local PAPER = {
  light = { { 255, 255, 255 }, { 226, 234, 246 } }, dark = { { 52, 56, 70 }, { 28, 30, 42 } }, oled = { { 22, 22, 26 }, { 0, 0, 0 } },
  retro = { { 250, 250, 252 }, { 220, 228, 240 } }, retroDark = { { 44, 52, 92 }, { 26, 30, 60 } },
}
-- a condition: its word, its colour, its scene, that scene's colours
local COND = {
  { "slp", { 92, 100, 190 }, "sleep" }, { "psn", { 150, 62, 190 }, "poison", { 158, 62, 198 }, { 226, 150, 250 } },
  { "brn", { 232, 78, 32 }, "burn" }, { "frz", { 60, 164, 220 }, "freeze" }, { "par", { 226, 164, 0 }, "para" },
  { "tox", { 104, 30, 150 }, "poison", { 96, 24, 140 }, { 200, 90, 255 } },
}
-- the types by the game's numbers (18: Fairy)
local TYPE = { [0] = { 144, 148, 120 }, { 200, 62, 44 }, { 110, 140, 226 }, { 160, 64, 168 }, { 206, 160, 62 }, { 176, 146, 60 },
  { 132, 160, 24 }, { 104, 86, 156 }, { 120, 130, 156 }, { 90, 160, 140 }, { 240, 100, 30 }, { 44, 124, 240 }, { 62, 168, 60 },
  { 236, 172, 0 }, { 240, 70, 128 }, { 60, 176, 196 }, { 96, 60, 236 }, { 88, 70, 62 }, { 236, 110, 190 } }
local FOE, MINE, LOW, GOLD, BLUE = { 104, 116, 142 }, { 30, 116, 255 }, { 226, 40, 54 }, { 232, 172, 30 }, { 60, 168, 255 }
local MALE, FEMALE = { 40, 120, 240 }, { 240, 74, 130 }
local BARS = { { { 104, 236, 120 }, { 22, 170, 84 } }, { { 255, 222, 92 }, { 240, 150, 16 } }, { { 255, 120, 104 }, { 222, 30, 48 } } }
local UP, DOWN = { 30, 150, 84 }, { 214, 50, 60 }
local EXP = { 60, 168, 255 }

return function(K, env, deps)
  local V = { TYPE = TYPE, COND = COND, SIZE = { foe = { 106, 28 }, mine = { 106, 36 }, slim = { 98, 21 } } }
  local Wd, keys, D, S = deps.words, deps.keys, deps.dialogue, deps.shaders
  local made = {}
  local RECT, A, B, AT = { 0, 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0 }
  local function shader(name)
    local s = made[name]
    if s == nil then
      local ok, got = pcall(function() return love.graphics.newShader(S.src(name)) end)
      s = ok and got or false
      if not s and deps.log then deps.log("a battle box's %s: %s", name, tostring(got)) end
      made[name] = s
    end
    return s
  end
  local function send(s, n, v) if s:hasUniform(n) then s:send(n, v) end end
  -- a scene round a box ; false: none can be made here (the box's edge says it then)
  local function wear(name, x, y, w, h, t, k, c1, c2, u, ax, ay)
    local s = S.names[name] and shader(name)
    if not s then return false end
    local G, sc, retro = love.graphics, K.sc, K.retro()
    local px = retro and Wd.texel() or 0
    RECT[1], RECT[2], RECT[3], RECT[4] = K.X(x), K.Y(y), w * sc, h * sc
    if retro then t = floor(t * 12) / 12 end
    c1, c2 = c1 or WHITE, c2 or WHITE
    for i = 1, 3 do A[i], B[i] = c1[i] / 255, c2[i] / 255 end
    AT[1], AT[2] = ax or 0, ay or 0
    send(s, "rect", RECT) send(s, "unit", sc) send(s, "rad", retro and 1.5 or 6) send(s, "px", px)
    send(s, "t", t % 3600) send(s, "k", k or 1) send(s, "u", u or 0) send(s, "c1", A) send(s, "c2", B) send(s, "at", AT)
    G.setShader(s)
    G.setColor(1, 1, 1, 1)
    local m = u and 34 or 16
    G.rectangle("fill", K.X(x - m), K.Y(y - m), (w + m * 2) * sc, (h + m * 2) * sc)
    G.setShader()
    return true
  end

  -- a number, a digit at a time (each painted once: a bar running down shows a new one every frame)
  local DIGIT = {}
  for i = 0, 9 do DIGIT[i] = tostring(i) end
  local function spread(n, size)
    local w, k = 0, max(0, floor(n))
    repeat w, k = w + Wd.width(DIGIT[k % 10], size), floor(k / 10) until k == 0
    return w
  end
  -- (from its right end leftwards) -> where it starts
  local function number(n, right, cy, size, shade, big, a)
    local k = max(0, floor(n))
    repeat
      local d = DIGIT[k % 10]
      right = right - Wd.width(d, size)
      Wd.draw(d, right, cy, size, shade, nil, nil, nil, big, a)
      k = floor(k / 10)
    until k == 0
    return right
  end

  local function pill(c, x, y, w, h, r, a) K.col(c, a) K.box("fill", K.R(x, y, w, h), K.retro() and 0 or r) end
  local function bar(x, y, w, h, m, a)
    local r, retro = h / 2, K.retro()
    pill(WELL, x, y, w, h, r, a)
    local k, g = max(0, min(1, m.hp / m.max)), max(0, min(1, max(m.ghost or 0, m.hp) / m.max))
    local iw, ih = w - 2, h - 2
    if g > k then pill(WHITE, x + 1, y + 1, max(ih, iw * g), ih, r - 1, a) end
    if k <= 0 then return end
    -- (the game's own steps: over half, over a fifth)
    local c = BARS[k > 0.5 and 1 or k > 0.2 and 2 or 3]
    local fw = max(ih, iw * k)
    pill(c[2], x + 1, y + 1, fw, ih, r - 1, a)
    pill(c[1], x + 1, y + 1, fw, ih * 0.55, max(0, r - 1.4), a)
    pill(WHITE, x + 2.2, y + 1.5, max(0.1, fw - 2.6), 0.7, 0.35, 0.55 * a)
  end
  local function disc(ty, cx, cy, s, a)
    local c = TYPE[ty]
    if not c then return end
    if K.retro() then pill(WHITE, cx - s / 2, cy - s / 2, s, s, 0, a) pill(c, cx - s / 2 + 0.8, cy - s / 2 + 0.8, s - 1.6, s - 1.6, 0, a)
    else
      pill(DARK, cx - s / 2, cy - s / 2 + 0.9, s, s, s / 2, 0.4 * a)
      pill(WHITE, cx - s / 2, cy - s / 2, s, s, s / 2, a)
      pill(c, cx - s / 2 + 0.9, cy - s / 2 + 0.9, s - 1.8, s - 1.8, s / 2 - 0.9, a)
    end
    if ty ~= 9 then K.sprite("type" .. ty, cx, cy, s * 0.7, 0, WHITE, a) end
  end
  local function plate(word, x, y, size, c, a, right)
    local w, h = Wd.width(word, size) + 7, size + 2.6
    if right then x = x - w end
    pill(DARK, x, y + 0.9, w, h, 2, 0.45 * a)
    pill(c, x, y, w, h, 2, a)
    Wd.draw(word, x, y + h / 2, size, c, "center", w, nil, false, a)
    return w
  end

  local function edgeOf(m, cond)
    if m.wear == "dynamax" then return V.STORM elseif m.wear == "zpower" then return GOLD
    elseif m.wear and m.c1 then return m.c1
    elseif cond then return cond[2]
    elseif m.low then return LOW end
    return m.foe and FOE or MINE
  end
  V.STORM = { 226, 30, 92 }

  function V.box(m, t)
    local size = m.slim and V.SIZE.slim or m.foe and V.SIZE.foe or V.SIZE.mine
    local w, h, x, y, a = size[1], size[2], m.x, m.y, m.a or 1
    if a <= 0 then return end
    local slim, hit = m.slim, m.hit
    local cond = m.cond and COND[m.cond]
    if hit then
      local f = (1 - hit.u) * (1 - hit.u) * (hit.crit and 1.7 or 1)
      x, y = x + sin(hit.u * 34) * 3.2 * f, y + sin(hit.u * 27 + 1) * 1.5 * f
    end
    m.low = not m.balls and m.hp > 0 and m.hp / m.max <= 0.2
    local edge = edgeOf(m, cond)
    local P = PAPER[K.themeName()] or PAPER.light
    -- behind it, then the paper, then in it and over its frame: low HP, the gimmick, the condition
    if m.wear then wear(m.wear, x, y, w, h, t, a, m.c1, m.c2) end
    D.box(x, y, w, h, slim and 5 or 6, P[1], P[2], edge, slim and 1.5 or 1.8, 0, nil, a)
    if m.low then wear("low", x, y, w, h, t, a) end
    if m.wear then wear(m.wear, x, y, w, h, t, 0.9 * a, m.c1, m.c2) end
    if cond then wear(cond[3], x, y, w, h, t, a, cond[4], cond[5]) end
    if m.level then wear("level", x, y, w, h, t, a, nil, nil, m.level) end

    K.themeHold(true)
    if m.aim then
      -- (a double battle's target: a frame round it, breathing)
      local g = 2.4 + sin(t * 7) * 0.8
      K.col(GOLD, a)
      love.graphics.setLineWidth(1.4 * K.sc)
      love.graphics.rectangle("line", K.X(x - g), K.Y(y - g), (w + g * 2) * K.sc, (h + g * 2) * K.sc, K.retro() and 0 or 7 * K.sc)
      love.graphics.setLineWidth(1)
    end
    local pad = slim and 6.4 or 8
    local ns, ls = slim and 6.3 or 7.6, slim and 5.2 or 6.4
    local ny = y + (slim and 6.4 or 8.6)
    local lw = m.lv and Wd.width("Lv", ls) + spread(m.lv, ls) + 0.4 or 0
    local room = w - pad * 2 - lw - (m.sex and ns + 1 or 0) - 3
    local nw = min(Wd.width(m.name, ns), room)
    Wd.draw(m.name, x + pad, ny, ns, edge, nil, nil, room, false, a)
    if m.sex then K.sprite(m.sex == "m" and "male" or "female", x + pad + nw + ns * 0.6, ny - 0.2, ns * 0.84, 0, m.sex == "m" and MALE or FEMALE, a) end
    if m.lv then
      local at = number(m.lv, x + w - pad + 1, ny + 0.2, ls, edge, false, a)
      Wd.draw("Lv", at - Wd.width("Lv", ls), ny + 0.2, ls, edge, nil, nil, nil, false, a)
    end
    local by, bh, bx = y + (slim and 11.6 or 16.2), slim and 5.4 or 6.6, x + pad
    local bw = w - pad * 2 + 1
    if m.balls then
      -- (the Safari Zone: no HP, the balls left)
      if a > 0.5 then keys.ball(x + pad + 7, by + 5.6, 7, "ok") end
      number(m.balls, x + w - pad + 1, by + 5.6, 12, edge, true, a)
      K.themeHold(false)
      return
    end
    local word = cond and m.condWord or m.tag
    if word then
      local cw = slim and 14 or 19
      pill(cond and cond[2] or FOE, bx - 1, by - (slim and 0.5 or 0.8), cw, bh + (slim and 1 or 1.6), 2.2, a)
      Wd.draw(word, bx - 1, by + bh / 2, slim and 3.9 or 4.9, cond and cond[2] or FOE, "center", cw, cw - 2, false, a)
      bx, bw = bx + cw + 1, bw - cw - 1
    elseif m.caught then
      if a > 0.5 then keys.ball(bx + 2.4, by + bh / 2, slim and 2.8 or 3.3, "ok", true) end
      bx, bw = bx + 7, bw - 7
    end
    local nsz = slim and 5 or 6.6
    if not m.foe and slim then
      -- (a double battle's: the numbers at the bar's end)
      local maxW = spread(m.max, nsz)
      local rw = maxW * 2 + Wd.width("/", nsz)
      local at = number(m.max, x + w - pad + 1, by + bh / 2, nsz, edge, false, a)
      at = at - Wd.width("/", nsz)
      Wd.draw("/", at, by + bh / 2, nsz, edge, nil, nil, nil, false, a)
      number(m.hp + 0.001, at, by + bh / 2, nsz, edge, false, a)
      bw = bw - rw - 2
    end
    bar(bx, by, bw, bh, m, a)
    if not m.foe and not slim then
      local hy = y + 28.2
      local at = number(m.max, x + w - pad + 1, hy, nsz, edge, false, a)
      at = at - Wd.width("/", nsz)
      Wd.draw("/", at, hy, nsz, edge, nil, nil, nil, false, a)
      number(m.hp + 0.001, at, hy, nsz, edge, false, a)
      if m.exp then
        pill(WELL, x + pad, y + 27, 42, 2.8, 1.4, a)
        if m.exp > 0 then pill(EXP, x + pad + 0.5, y + 27.5, max(1.8, 41 * min(1, m.exp)), 1.8, 0.9, a) end
      end
    end
    -- the marks, on its top edge: the types at its right, what it has become at its left
    local ds = slim and 8.6 or 10.6
    for i = 1, m.nTypes or 0 do disc(m.types[i], x + w - (slim and 7 or 9) - (m.nTypes - i) * (ds + 1), y - (slim and 0.6 or 1.4), ds, a) end
    if m.mark then plate(m.mark, x + (slim and 6 or 7), y - (slim and 4.6 or 5.6), slim and 3.9 or 4.7, edge, a) end
    -- its stats raised and lowered: a column beside it, to the picture's middle
    local cx, cy = m.foe and x + w + 4 or x - 4, y + 1.5
    for i = 1, min(m.nChips or 0, slim and 4 or 6) do
      local c = m.chips[i]
      local cw = plate(c.text, cx, cy, 4.6, c.up and UP or DOWN, a, not m.foe)
      if i % (slim and 2 or 3) == 0 then cx, cy = cx + (m.foe and 1 or -1) * (max(cw, 20) + 2), y + 1.5 else cy = cy + 9.2 end
    end
    if hit then
      local k = max(0, min(1, m.hp / m.max))
      local ax, ay = bx + bw * k - (x + w / 2), by + bh / 2 - (y + h / 2)
      wear("hit_" .. hit.fx, x, y, w, h, t, a, hit.c1, hit.c2, hit.u, ax, ay)
      local up = 1 - (1 - min(1, hit.u * 2.2)) ^ 3
      local ha = a * (hit.u > 0.8 and (1 - hit.u) / 0.2 or 1)
      local s = (slim and 8.4 or 11) * (hit.crit and 1.25 or 1) * (1.3 - 0.3 * up)
      s = floor(s * 2 + 0.5) / 2
      local mid = max(x + 20, min(x + w - 16, x + w / 2 + ax))
      -- (a foe's flies up off its box; ours stays on it, the picture over it kept clear)
      local yy = m.foe and by - up * (slim and 9 or 15) or by + 8 - up * 9
      if hit.n and hit.n > 0 then
        local nw2 = spread(hit.n, s)
        local at = number(hit.n, mid + nw2 / 2, yy, s, hit.c1, true, ha)
        Wd.draw("-", at - Wd.width("-", s), yy, s, hit.c1, nil, nil, nil, true, ha)
      end
      if hit.word then Wd.draw(hit.word, x, m.foe and y + h + 6.5 or y - (slim and 5 or 7), 6, hit.c1, "center", w, w - 4, false, ha) end
    elseif m.heal then
      wear("heal", x, y, w, h, t, a, nil, nil, m.heal)
    end
    K.themeHold(false)
  end

  -- the ground under the battle's picture, where the game's own box was: the colours of the Pokémon out, deep, two
  -- slanted bands across it (not where WoobleView's scene goes on under the box)
  local GBA = { w = 240, y = 112.8, h = 42, ground = 112, ask = 103 }
  function V.ground(c, a, L)
    L = L or GBA
    local G, sc = love.graphics, K.sc
    -- (gx, gy, gw, gh: a ground of its own, wider or higher than the page: the Game Boy games')
    local X, Y, w, h = K.X(L.gx or 0), K.Y(L.gy or L.ground), (L.gw or L.w) * sc, (L.gh or L.h + 6) * sc
    K.themeHold(true)
    for i = 0, 7 do
      local k = 0.40 - i * 0.032
      G.setColor((c[1] * k + 12) / 255, (c[2] * k + 14) / 255, (c[3] * k + 24) / 255, a)
      G.rectangle("fill", X, Y + i * h / 8, w, h / 8 + 1)
    end
    G.setColor(1, 1, 1, 0.055 * a)
    G.polygon("fill", X + 26 * sc, Y, X + 58 * sc, Y, X + 34 * sc, Y + h, X + 2 * sc, Y + h)
    local far = X + w - 44 * sc
    G.polygon("fill", far, Y, far + 16 * sc, Y, far - 8 * sc, Y + h, far - 24 * sc, Y + h)
    G.setColor(1, 1, 1, 0.16 * a)
    G.rectangle("fill", X, Y, w, max(1, 0.5 * sc))
    K.themeHold(false)
  end

  -- ------- the commands, the moves: keys on a dark board, the one the game's cursor is on lit in its own colour and a
  -- little bigger, the rest deep ; the board's frame goes over to its colour
  local km = { sel = 0, focus = true, pressK = 0, enter = 1 }
  local NIGHT = { { 40, 45, 66 }, { 15, 17, 29 } }
  local CMD = { { 240, 52, 52 }, { 244, 150, 10 }, { 28, 172, 84 }, { 46, 112, 246 } }
  -- (its picture: a fist, the Bag, a Poké Ball, away)
  local ART = { { "type", 1 }, { "bag" }, { "ball" }, { "run" } }
  local SAFARI = { { "ball" }, { "pocket", "BERRY_POUCH" }, { "burst" }, { "run" } }
  local PIP = { ok = { 96, 240, 130 }, hurt = { 255, 206, 74 }, out = { 96, 102, 122 } }
  local EFF = { [4] = UP, [2] = UP, [0.5] = { 226, 120, 20 }, [0.25] = { 226, 120, 20 }, [0] = { 90, 96, 112 } }
  -- a colour asleep (kept per colour)
  local asleep = {}
  local function deep(c)
    local d = asleep[c]
    if not d then
      d = { c[1] * 0.44 + 14, c[2] * 0.44 + 16, c[3] * 0.44 + 28 }
      asleep[c] = d
    end
    return d
  end
  -- each key's colour and size between asleep and lit, eased
  local lit, tint, litAt, frameC = { 0, 0, 0, 0 }, { {}, {}, {}, {} }, 0, { 46, 112, 246 }
  local function wake(i, c, on, dt)
    lit[i] = lit[i] + ((on and 1 or 0) - lit[i]) * min(1, dt * 16)
    local k, d, to = lit[i], deep(c), tint[i]
    for n = 1, 3 do to[n] = d[n] + (c[n] - d[n]) * k end
    if on then for n = 1, 3 do frameC[n] = frameC[n] + (c[n] - frameC[n]) * min(1, dt * 12) end end
    return to, k
  end
  -- (m.L its page ; m.order: which command each key is, 1 FIGHT 2 the Bag 3 POKéMON 4 RUN, where the game has them in
  -- another order ; m.pics: a key's own picture)
  function V.menu(m, t)
    local L = m.L or GBA
    local P, name = PAPER[K.themeName()] or PAPER.light, K.themeName()
    local ink = (name == "light" or name == "retro") and DARK or WHITE
    local a, dt = m.a or 1, max(0, min(0.1, t - litAt))
    litAt = t
    km.sel, km.enter, km.pressId, km.pressK = m.sel, m.enter or 1, m.pressId, m.pressK or 0
    keys.reset(km, t)
    local retro = K.retro()
    local kh = (L.h - 12) / 2
    if m.kind == "command" then
      local bx = L.ask > 0 and L.ask + 4.5 or 2
      local bw = L.w - 2 - bx
      local kw = (bw - 10.5) / 2
      local f = min(kh / 15, kw / 60, 1.35)
      if L.ask > 0 then
        D.box(2, L.y, L.ask, L.h, 7.5, P[1], P[2], MINE, 2, 0, nil, a)
        K.themeHold(true)
        local n = #m.ask
        local step = m.askSize * 1.42
        for i = 1, n do K.text(m.ask[i], 12, L.y + L.h / 2 - n * step / 2 + (i - 1) * step + (step - m.askSize) / 2 - 1.2, m.askSize, ink, nil, nil, a) end
        K.themeHold(false)
      end
      D.box(bx, L.y, bw, L.h, 7.5, NIGHT[1], NIGHT[2], frameC, 2, 0, nil, a)
      -- (the lit one last, over its neighbours)
      for o = 1, 5 do
        local i = o == 5 and m.sel or o
        if o == 5 or i ~= m.sel then
          local o2 = not m.safari and m.order and m.order[i] or i
          local c, k = wake(i, CMD[o2], i == m.sel, dt)
          local g = retro and 0 or k * 1.1
          local x, y = bx + 4.5 + (i - 1) % 2 * (kw + 1.6) - g, L.y + 3.8 + floor((i - 1) / 2) * (kh + 3) - g
          local w, h = kw + g * 2, kh + g * 2
          local pic = m.pics and m.pics[i] or (m.safari and SAFARI or ART)[o2]
          keys.button(km, i, x, y, w, h, 4.8, c, pic[1], pic[2], min(h, w * 0.29) * (0.74 + 0.10 * k), 0.155, 0.5, 0.62 + 0.38 * k)
          local pips = o2 == 3 and m.party
          keys.word(m.labels[i], x + w * 0.29, y + h / 2 - (pips and 1.8 * f or 0), 7.4 * f + 0.5 * k, c, "center", w * 0.68, w * 0.65)
          if pips then
            local drop, clear = keys.key()
            K.themeHold(true)
            for j = 1, 6 do
              local p = PIP[m.party[j] or ""]
              pill(p or DARK, x + w * 0.63 + ((j - 3.5) * 4.6 - 1.4) * f, y + h - 4.4 * f + drop, 2.8 * f, 1.9 * f, 0.9 * f, (p and 0.75 + 0.25 * k or 0.35) * clear * a)
            end
            K.themeHold(false)
          end
        end
      end
    else
      D.box(2, L.y, L.w - 4, L.h, 7.5, NIGHT[1], NIGHT[2], frameC, 2, 0, nil, a)
      local kw = (L.w - 14.8) / 2
      local f = min(1 + (kh / 15 - 1) * 0.6, 1.3)
      for o = 1, 5 do
        local i = o == 5 and m.sel or o
        if (o == 5 or i ~= m.sel) and i <= m.n then
          local v = m.moves[i]
          local c, k = wake(i, (v.none or v.off) and FOE or TYPE[v.type] or TYPE[0], i == m.sel, dt)
          local g = retro and 0 or k * 1.1
          local x, y = 6.6 + (i - 1) % 2 * (kw + 1.6) - g, L.y + 3.8 + floor((i - 1) / 2) * (kh + 3) - g
          local w, h = kw + g * 2, kh + g * 2
          local drawn = not v.none and v.type ~= 9 and v.type <= 18
          keys.button(km, i, x, y, w, h, 4.8, c, drawn and "type" or nil, v.type, h * (0.72 + 0.08 * k) / f, 0.085 * 112.6 / kw, 0.5, 0.62 + 0.38 * k, nil, m.from == i)
          if not v.none then
            keys.word(v.name, x + 19, y + h / 2 - 1.8 * f, 6.6 * f + 0.4 * k, c, nil, nil, w - 26)
            keys.word(v.pp, x + 19, y + h / 2 + 4.3 * f, 4.3 * f, c, nil, nil, 44)
            if v.eff and EFF[v.eff] then
              local drop, clear = keys.key()
              K.themeHold(true)
              local ex, ey, ea = x + w - 23, y + h - 7.4 + drop, a * clear
              pill(WHITE, ex - 0.6, ey - 0.6, 18.2, 6.6, 2.2, ea)
              pill(EFF[v.eff], ex, ey, 17, 5.4, 1.8, ea)
              if v.effWord or v.eff == 0 then Wd.draw(v.effWord or "0×", ex, ey + 2.7, 4.1, EFF[v.eff], "center", 17, 16, false, ea)
              else
                -- (Limited: better or worse, not by how much)
                local s = v.eff > 1 and -1 or 1
                K.col(WHITE, ea)
                love.graphics.polygon("fill", K.X(ex + 5.6), K.Y(ey + 2.7 - 1.3 * s), K.X(ex + 11.4), K.Y(ey + 2.7 - 1.3 * s), K.X(ex + 8.5), K.Y(ey + 2.7 + 1.7 * s))
              end
              K.themeHold(false)
            end
          end
        end
      end
    end
    keys.plain()
    love.graphics.setColor(1, 1, 1, 1)
  end

  -- a level's stats: how much each went up, then what they are
  function V.stats(m, L)
    local P, name = PAPER[K.themeName()] or PAPER.light, K.themeName()
    local ink = (name == "light" or name == "retro") and DARK or WHITE
    local x, y, w, n = (L or GBA).w - 94, 6, 88, m.n or 6
    D.box(x, y, w, n * 11 + 8, 7, P[1], P[2], GOLD, 2, 0, nil, 1)
    K.themeHold(true)
    for i = 1, n do
      local r, cy = m[i], y + 1 + i * 11
      K.text(r.label, x + 10, cy - 4.4, 7, ink, nil, 48, 1)
      local at = number(math.abs(r.n), x + w - 9, cy, 7, r.plus and UP or GOLD, false, 1)
      if r.plus then Wd.draw(r.n < 0 and "-" or "+", at - Wd.width("+", 7), cy, 7, UP) end
    end
    K.themeHold(false)
  end

  -- a side's Poké Balls, as the battle begins and between two Pokémon (b as the game draws it: src/battleui.lua)
  local BALL = { ok = { 1, 1 }, status = { 1, 1 }, faint = { 0.4, 1 }, empty = { 0, 0 } }
  function V.bar(b, a)
    local opts = b.opts or b
    a = a * (tonumber(opts.alpha) or 1)
    if a <= 0 then return end
    local P = PAPER[K.themeName()] or PAPER.light
    local x = b.foe and b.x + b.ox - 79 or b.x + b.ox + 19
    if not opts.extended then D.box(x, b.y - 9.5, 68, 12, 5, P[1], P[2], b.foe and FOE or MINE, 1.4, 0, nil, a) end
    K.themeHold(true)
    for i = 1, 6 do
      if not (opts.ballHidden and opts.ballHidden[i]) then
        local kind = b.balls and b.balls[i] or "empty"
        local ox = opts.ballOx and (opts.ballOx[i] or 0) or b.ox
        local cx = b.foe and b.x + ox - 20 - 10 * (6 - i) or b.x + ox + 28 + 10 * (i - 1)
        local k = BALL[kind] or BALL.ok
        if k[1] == 0 then pill(FOE, cx - 1.4, b.y - 4.9, 2.8, 2.8, 1.4, 0.7 * a)
        else
          if a > 0.35 then keys.ball(cx, b.y - 3.5, 3.9, kind == "faint" and "out" or kind == "status" and "hurt" or "ok", true) end
        end
      end
    end
    K.themeHold(false)
  end

  function V.clear() keys.clear() end
  function V.at(id) return keys.at(id) end
  function V.hitAt(x, y) return keys.hitAt(x, y) end
  function V.flush() keys.flush() D.flush() end
  V.words, V.dialogue = Wd, D
  return V
end
