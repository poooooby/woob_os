-- A battle's screen drawn (what's in it: src/battleui.lua): the HP boxes, their words and marks, what they wear
-- (src/battleui_shaders.lua), the commands, the moves, whom a move is for, a level's stats. What's said and its answers are the dialogue
-- boxes' own drawing (src/apps/dialogue_view.lua).
--
--   V = view(K, env, deps)   deps: words (Wd) ; keys (an instance of the battle panel's view: its buttons) ;
--                            dialogue (an instance of the dialogue boxes' view) ; shaders ; log(fmt, ...)
--   V.box(m, t)              one HP box, K placed on the game's 240 x 160 ; V.menu(m, t) ; V.stats(m, L, t) ; V.flush()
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
-- (three a side: how much of a box's paper is there, how much of what it wears)
local SEEN, WORN = 0.42, 0.62
local PAPER = {
  light = { { 255, 255, 255 }, { 226, 234, 246 } }, dark = { { 52, 56, 70 }, { 28, 30, 42 } }, oled = { { 22, 22, 26 }, { 0, 0, 0 } },
  retro = { { 250, 250, 252 }, { 220, 228, 240 } }, retroDark = { { 44, 52, 92 }, { 26, 30, 60 } },
  heartGold = { { 255, 254, 249 }, { 250, 241, 219 } }, soulSilver = { { 56, 70, 106 }, { 33, 43, 72 } },
  black = { { 38, 42, 54 }, { 17, 19, 27 } }, white = { { 255, 255, 255 }, { 228, 232, 241 } },
}
-- a condition: its word, its colour, its scene, that scene's colours
local COND = {
  { "slp", { 92, 100, 190 }, "sleep" }, { "psn", { 150, 62, 190 }, "poison", { 158, 62, 198 }, { 226, 150, 250 } },
  { "brn", { 232, 78, 32 }, "burn" }, { "frz", { 60, 164, 220 }, "freeze" }, { "par", { 226, 164, 0 }, "para" },
  { "tox", { 104, 30, 150 }, "poison", { 96, 24, 140 }, { 200, 90, 255 } },
}
-- a condition gone: its scene, that scene's colours
local CURES = { { "cure_sleep" }, { "cure_clear", { 158, 62, 198 }, { 226, 150, 250 } }, { "cure_burn" }, { "cure_freeze" },
  { "cure_clear", { 255, 200, 20 }, { 255, 246, 176 } }, { "cure_clear", { 96, 24, 140 }, { 200, 90, 255 } } }
local CURE = 1.05   -- (seconds)
local MEND = { 0, 214, 84 }
-- the types by the game's numbers (18: Fairy)
local TYPE = { [0] = { 144, 148, 120 }, { 200, 62, 44 }, { 110, 140, 226 }, { 160, 64, 168 }, { 206, 160, 62 }, { 176, 146, 60 },
  { 132, 160, 24 }, { 104, 86, 156 }, { 120, 130, 156 }, { 90, 160, 140 }, { 240, 100, 30 }, { 44, 124, 240 }, { 62, 168, 60 },
  { 236, 172, 0 }, { 240, 70, 128 }, { 60, 176, 196 }, { 96, 60, 236 }, { 88, 70, 62 }, { 236, 110, 190 } }
local FOE, MINE, LOW, GOLD, BLUE = { 104, 116, 142 }, { 30, 116, 255 }, { 226, 40, 54 }, { 232, 172, 30 }, { 60, 168, 255 }
-- (the power-up beside the moves ; its keys' numbers as the touch panel's)
local GIM = { mega = { 222, 44, 142 }, z = { 250, 176, 0 }, ultra = { 112, 88, 250 }, tera = { 70, 190, 220 }, dynamax = { 226, 18, 84 } }
local BACK, GIMMICK, NEXT = 9, 11, 12
local CAP_R, CAP_L = { { "R", "" } }, { { "L", "" } }
local MALE, FEMALE = { 40, 120, 240 }, { 240, 74, 130 }
local BARS = { { { 104, 236, 120 }, { 22, 170, 84 } }, { { 255, 222, 92 }, { 240, 150, 16 } }, { { 255, 120, 104 }, { 222, 30, 48 } } }
local UP, DOWN = { 30, 150, 84 }, { 214, 50, 60 }
local EXP = { 60, 168, 255 }

return function(K, env, deps)
  local V = { TYPE = TYPE, COND = COND, SIZE = { foe = { 106, 28 }, mine = { 106, 36 }, slim = { 98, 21 }, trio = { 78, 18 } } }
  -- (m.trio: three a side, a narrow one the Pokemon behind it show through)
  local function sizeOf(m) return m.trio and V.SIZE.trio or m.slim and V.SIZE.slim or m.foe and V.SIZE.foe or V.SIZE.mine end
  V.sizeOf = sizeOf
  local Wd, keys, D, S = deps.words, deps.keys, deps.dialogue, deps.shaders
  local made, forms = {}, { johto = {}, unova = {} }
  -- the DS themes' boxes run out to a point at the end facing their Pokémon: how far, units (< 0: the left end)
  local tailNow = 0
  local function tailOf(m, h)
    local form = K.shape()
    return form and (m.foe and 1 or -1) * h * (form == "johto" and 0.62 or 0.50) or 0
  end
  local RECT, A, B, AT = { 0, 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0 }
  local function shader(name)
    local form = K.shape()
    local of = form and forms[form] or made
    local s = of[name]
    if s == nil then
      local ok, got = pcall(function() return love.graphics.newShader(S.src(name, form)) end)
      s = ok and got or false
      if not s and deps.log then deps.log("a battle box's %s: %s", name, tostring(got)) end
      of[name] = s
    end
    return s
  end
  local function send(s, n, v) if s:hasUniform(n) then s:send(n, v) end end
  -- a scene round a box ; false: none can be made here (the box's edge says it then)
  local function wear(name, x, y, w, h, t, k, c1, c2, u, ax, ay, big)
    local s = S.names[name] and shader(name)
    if not s then return false end
    local G, sc, retro = love.graphics, K.sc, K.retro()
    local px = retro and Wd.texel() or 0
    RECT[1], RECT[2], RECT[3], RECT[4] = K.X(x), K.Y(y), w * sc, h * sc
    if retro then t = floor(t * 12) / 12 end
    c1, c2 = c1 or WHITE, c2 or WHITE
    for i = 1, 3 do A[i], B[i] = c1[i] / 255, c2[i] / 255 end
    AT[1], AT[2] = ax or 0, ay or 0
    send(s, "rect", RECT) send(s, "unit", sc) send(s, "rad", retro and 1.5 or K.shape() and 4 or 6) send(s, "px", px)
    send(s, "tail", tailNow)
    send(s, "t", t % 3600) send(s, "k", k or 1) send(s, "u", u or 0) send(s, "c1", A) send(s, "c2", B) send(s, "at", AT)
    big = big or 1
    send(s, "big", big)
    G.setShader(s)
    G.setColor(1, 1, 1, 1)
    local m = (u and floor(34 * max(1, big)) or 16) + math.ceil(math.abs(tailNow))
    G.rectangle("fill", K.X(x - m), K.Y(y - m), (w + m * 2) * sc, (h + m * 2) * sc)
    G.setShader()
    return true
  end

  -- a DS theme's box itself -> false: none can be made here
  local METAL = { heartGold = { 226, 170, 44 }, soulSilver = { 196, 208, 228 }, black = { 232, 238, 250 }, white = { 62, 68, 84 } }
  local function plain(m, x, y, w, h, P, edge, bw, a)
    local s = K.shape() and shader("hp")
    if not s then return false end
    local G, sc = love.graphics, K.sc
    local ty, metal = TYPE[m.types and m.types[1] or -1] or edge, METAL[K.themeName()] or WHITE
    RECT[1], RECT[2], RECT[3], RECT[4] = K.X(x), K.Y(y), w * sc, h * sc
    for i = 1, 3 do A[i], B[i] = ty[i] / 255, metal[i] / 255 end
    send(s, "rect", RECT) send(s, "unit", sc) send(s, "rad", 4) send(s, "tail", tailNow)
    send(s, "res", Wd.dpi()) send(s, "lip", 2.4) send(s, "bw", bw) send(s, "dark", K.pale() and 0 or 1) send(s, "k", a)
    send(s, "c1", A) send(s, "c2", B)
    -- (a double battle's target: a line round all of it, breathing)
    send(s, "aim", m.aim and 2.6 + sin(K.t * 7) * 0.6 or 0)
    for i = 1, 3 do A[i], B[i] = P[1][i] / 255, P[2][i] / 255 end
    send(s, "top", A) send(s, "foot", B)
    for i = 1, 3 do A[i] = edge[i] / 255 end
    send(s, "edge", A)
    G.setShader(s)
    G.setColor(1, 1, 1, 1)
    -- (Johto's outer feather comes down 1.33 of the height past the end)
    local out = h * 1.42
    G.rectangle("fill", K.X(x - out), K.Y(y - 5), (w + out * 2) * sc, (h + 12) * sc)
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

  -- ------- how a hit lands. One's weight 0..1: how much of its HP it took, how well its type did, a critical one; how
  -- fast by the kind of attack: a blow's bar drops at once and the box is knocked away, a burn's or a poison's runs down
  local SLOW = { [3] = true, [7] = true, [10] = true, [11] = true, [12] = true, [14] = true, [18] = true }
  -- how long the hit's sound stays loud, seconds: a super effective one's, any other's (each generation's own sounds)
  V.LOUD = { 0.5, 0.35 }
  -- h: n, crit ; top its most HP, eff 10 = as usual, ty the type (nil: unknown), cond: a condition's, between turns
  function V.weigh(h, top, eff, ty, cond)
    local w = min(1, h.n / max(1, top)) ^ 0.7
    if eff and eff > 0 then w = w + (eff >= 40 and 0.24 or eff >= 20 and 0.14 or eff < 5 and -0.2 or eff < 10 and -0.12 or 0) end
    if h.crit then w = w + 0.15 end
    if cond then w = w * 0.7 end
    w = max(0.04, min(1, w))
    h.w, h.slow = w, cond or SLOW[ty or 0] or false
    h.life = (h.slow and 0.6 or 0.45) + (h.slow and 0.8 or 0.75) * w
    h.fall = h.slow and 0.28 + 0.42 * w or 0.14 + 0.24 * w
    -- (its burst: by how much it took, and nothing else but a critical one's; a scratch a spark, half its HP all over the box)
    h.big = 0.36 + 1.4 * min(1, h.n / max(1, top)) ^ 0.8 + (h.crit and 0.15 or 0)
    -- (super effective, critical: the box quakes, whatever it took)
    h.quake = (eff and eff >= 40 and 1.3 or eff and eff >= 20 and 1 or 0) + (h.crit and 1 or 0)
    h.quake = min(1.7, h.quake)
    h.loud = V.LOUD[eff and eff >= 20 and 1 or 2]
    if h.quake > 0 then h.life = max(h.life, h.loud) end
  end
  -- HP back: how much, how much of its most
  function V.mend(m, n)
    m.healN = max(0, floor(n + 0.5))
    m.healW = min(1, n / max(1, m.max or 1)) ^ 0.7
  end
  -- its condition gone while the same Pokémon stands there, in the same battle, not fainted: m.cure 0..1, m.cureOf which
  function V.watch(m, mon, battle, t)
    if m.condMon ~= mon or m.condIn ~= battle then m.condMon, m.condIn, m.cureAt = mon, battle, nil
    elseif m.condWas and not m.cond and m.hp > 0 then m.cureOf, m.cureAt = m.condWas, t
    elseif m.cond then m.cureAt = nil end
    m.condWas = m.cond
    local u = m.cureAt and max(0, t - m.cureAt) / CURE
    m.cure = u and u < 1 and u or nil
    if not m.cure then m.cureAt = nil end
  end
  -- how far down the bar is, k 0..1 of its time: a blow's most at once, the rest settling ; the slow ones' steady
  function V.fallen(h, k)
    k = max(0, min(1, k))
    if h.slow then return k * k * (3 - 2 * k) * 0.4 + k * 0.6 end
    return 1 - (1 - k) * (1 - k) * (1 - k)
  end

  -- ------- fainted: its box, painted once as it was, goes. V.leave(m, t) -> false once it's gone. K is on its page
  --   pop: swells, then shrinks to nothing ; slide: sinks behind its own foot ; shatter: breaks up, the pieces falling
  --   and fading. Which: by what felled it (m.exit, for the tests)
  V.LEAVE = { pop = 0.42, slide = 0.42, shatter = 0.95 }
  function V.exit(m)
    local h = m.hitNow
    if not h or not h.to or h.to > 0 then return "pop" end
    -- (no move's: a condition, the weather, a seed)
    if not h.move then return "slide" end
    if h.crit or h.eff and h.eff >= 20 or h.from >= m.max then return "shatter" end
    return "pop"
  end
  local AROUND, COLS, ROWS = 14, 11, 5   -- (room round it: more where it runs out to a point)
  local shards
  local function forget(m)
    if m.still then pcall(m.still.release, m.still) end
    m.still, m.leftAt = nil, nil
  end
  V.forget = forget
  local function rnd(i, k) local v = sin(i * 127.1 + k * 311.7) * 43758.5453 return v - floor(v) end
  local function still(m, t, w, h)
    local G, sc, ox, oy = love.graphics, K.sc, K.ox, K.oy
    local ok, cv = pcall(G.newCanvas, max(1, floor((w + AROUND * 2) * sc)), max(1, floor((h + AROUND * 2) * sc)))
    if not ok or not cv then return false end
    local old = G.getCanvas()
    local a, b, c, d = G.getScissor()
    G.setCanvas(cv)
    G.setScissor()
    G.clear(0, 0, 0, 0)
    K.place(G, (AROUND - m.x) * sc, (AROUND - m.y) * sc, sc, t)
    m.hit, m.heal, m.level, m.aim = nil, nil, nil, nil
    local a0 = m.a
    m.a = 1
    local fine, why = pcall(V.box, m, t)
    m.a = a0
    G.setCanvas(old)
    if a then G.setScissor(a, b, c, d) end
    K.place(G, ox, oy, sc, t)
    if not fine then
      cv:release()
      error(why, 0)
    end
    m.still = cv
    return true
  end
  local function broken(m, u, w, h, G)
    local n = COLS * ROWS * 6
    if not shards then shards = G.newMesh(n, "triangles", "stream") end
    local sc, W, H = K.sc, w + AROUND * 2, h + AROUND * 2
    local go, a = 1 - (1 - u) ^ 2.6, (m.a or 1) * (u < 0.35 and 1 or 1 - (u - 0.35) / 0.65)
    local v = 0
    -- (a corner of the grid, moved a little: the edges between pieces aren't a chequerboard's)
    local function gx(i, j) return i <= 0 and 0 or i >= COLS and 1 or (i + (rnd(i + j * 31, 1) - 0.5) * 0.7) / COLS end
    local function gy(i, j) return j <= 0 and 0 or j >= ROWS and 1 or (j + (rnd(i + j * 31, 2) - 0.5) * 0.7) / ROWS end
    for j = 0, ROWS - 1 do
      for i = 0, COLS - 1 do
        local x0, y0, x1, y1 = gx(i, j), gy(i, j), gx(i + 1, j), gy(i + 1, j)
        local x2, y2, x3, y3 = gx(i + 1, j + 1), gy(i + 1, j + 1), gx(i, j + 1), gy(i, j + 1)
        for half = 0, 1 do
          local s = (j * COLS + i) * 2 + half
          local ax, ay, bx, by, cx, cy = x0, y0, x1, y1, x2, y2
          if half == 1 then bx, by, cx, cy = x2, y2, x3, y3 end
          local mx, my = (ax + bx + cx) / 3, (ay + by + cy) / 3
          local far = 0.55 + 0.9 * rnd(s, 3)
          local dx = ((mx - 0.5) * 62 + (rnd(s, 4) - 0.5) * 22) * go * far
          local dy = ((my - 0.5) * 46 - 9 * rnd(s, 5)) * go * far + 44 * u * u
          local turn, z = (rnd(s, 6) - 0.5) * 9 * u, 1 - 0.45 * u
          local co, si = math.cos(turn) * z, sin(turn) * z
          for q = 1, 3 do
            local px, py = q == 1 and ax or q == 2 and bx or cx, q == 1 and ay or q == 2 and by or cy
            local rx, ry = (px - mx) * W, (py - my) * H
            v = v + 1
            shards:setVertex(v, ((mx * W + dx + rx * co - ry * si) - W / 2) * sc, ((my * H + dy + rx * si + ry * co) - H / 2) * sc, px, py, a, a, a, a)
          end
        end
      end
    end
    shards:setTexture(m.still)
    G.draw(shards, K.X(m.x + w / 2), K.Y(m.y + h / 2))
  end
  function V.leave(m, t)
    local size = sizeOf(m)
    local w, h = size[1], size[2]
    local G = love.graphics
    AROUND = K.shape() and 28 or 14
    if not m.leftAt then
      m.leftAt, m.exit = t, V.exit(m)
      if not still(m, t, w, h) then m.still = nil end
    end
    local how = m.exit
    local u = (t - m.leftAt) / V.LEAVE[how]
    if u >= 1 or not m.still then
      forget(m)
      return false
    end
    local a, z, white = m.a or 1, 1, 0
    if how == "pop" then
      if u < 0.36 then z = 1 + 0.16 * sin(u / 0.36 * math.pi / 2) white = u / 0.36 * 0.5
      else local k = (u - 0.36) / 0.64 z, white = 1.16 * (1 - k * k * k), 0.5 + 0.5 * k end
    end
    G.setBlendMode("alpha", "premultiplied")
    if how == "shatter" then
      white = max(0, 1 - u / 0.16)
      G.setColor(1, 1, 1, 1)
      broken(m, u, w, h, G)
    elseif how == "slide" then
      -- (down through its own foot, as its Pokémon went)
      local p1, p2, p3, p4 = G.getScissor()
      local x0, y0, cw, ch = K.X(m.x - AROUND), K.Y(m.y - AROUND), (w + AROUND * 2) * K.sc, (h + AROUND + 1) * K.sc
      if p1 then G.intersectScissor(x0, max(0, y0), cw, max(0, ch)) else G.setScissor(x0, max(0, y0), max(0, cw), max(0, ch + min(0, y0))) end
      G.setColor(a, a, a, a)
      G.draw(m.still, x0, K.Y(m.y - AROUND + (h + AROUND) * u * u * (1.3 - 0.3 * u)))
      if p1 then G.setScissor(p1, p2, p3, p4) else G.setScissor() end
    else
      G.setColor(a, a, a, a)
      G.draw(m.still, K.X(m.x + w / 2), K.Y(m.y + h / 2), 0, z, z, m.still:getWidth() / 2, m.still:getHeight() / 2)
    end
    if white > 0 then
      -- (lit as it goes: the same picture again, added)
      G.setBlendMode("add", "premultiplied")
      local l = white * 0.55 * a
      G.setColor(l, l, l, 0)
      G.draw(m.still, K.X(m.x + w / 2), K.Y(m.y + h / 2), 0, z, z, m.still:getWidth() / 2, m.still:getHeight() / 2)
    end
    G.setBlendMode("alpha", "alphamultiply")
    G.setColor(1, 1, 1, 1)
    return true
  end

  function V.box(m, t)
    local size = sizeOf(m)
    local w, h, x, y, a = size[1], size[2], m.x, m.y, m.a or 1
    if a <= 0 then return end
    local slim, hit = m.slim, m.hit
    local cond = m.cond and COND[m.cond]
    if hit then
      -- (a blow knocks it away and rattles it, the harder the farther; the slow kinds rock it)
      local s, f = hit.u * hit.life, (1 - hit.u) * (1 - hit.u)
      if hit.slow then
        f = f * (0.8 + 3 * hit.w)
        x, y = x + sin(s * 17) * f, y + sin(s * 12 + 1) * 0.5 * f
      else
        local knock = 9 * hit.w * hit.w * max(0, 1 - s / 0.22) ^ 2 * min(1, s / 0.03)
        f = f * (0.9 + 5.6 * hit.w)
        x, y = x + sin(s * 46) * f + (m.foe and -knock or knock), y + sin(s * 37 + 1) * 0.5 * f + (m.foe and -knock or knock) * 0.4
      end
      -- (with the sound: whole while it's loud, gone as it dies away)
      local q = hit.quake > 0 and s < hit.loud and hit.quake * (1 - (s / hit.loud) ^ 2) or 0
      if q > 0 then x, y = x + sin(s * 74) * 1.8 * q, y + sin(s * 61 + 2) * 1.5 * q end
    end
    m.low = not m.balls and m.hp > 0 and m.hp / m.max <= 0.2
    local edge = edgeOf(m, cond)
    local P = PAPER[K.themeName()] or PAPER.light
    tailNow = tailOf(m, h)
    -- behind it, then the paper, then in it and over its frame: low HP, the gimmick, the condition
    if m.wear then wear(m.wear, x, y, w, h, t, m.trio and a * WORN or a, m.c1, m.c2) end
    -- (three a side: clear enough to see who's behind it ; whole while it's the one aimed at)
    local trio = m.trio
    local pa = trio and not m.aim and a * SEEN or a
    if not plain(m, x, y, w, h, P, edge, trio and 0.9 or slim and 1.2 or 1.5, pa) then
      tailNow = 0
      D.box(x, y, w, h, slim and 5 or 6, P[1], P[2], edge, trio and 1 or slim and 1.5 or 1.8, 0, nil, pa)
    end
    if m.low then wear("low", x, y, w, h, t, a) end
    if m.wear then wear(m.wear, x, y, w, h, t, (trio and WORN or 0.9) * a, m.c1, m.c2) end
    if cond then wear(cond[3], x, y, w, h, t, trio and a * WORN or a, cond[4], cond[5]) end
    local cure = m.cure and not cond and COND[m.cureOf]
    if cure then
      -- (what it wore goes: the ice all at once, as it breaks)
      local k = m.cureOf == 4 and (m.cure < 0.18 and 1 or 0) or max(0, 1 - m.cure * 4)
      if k > 0 then wear(cure[3], x, y, w, h, t, a * k, cure[4], cure[5]) end
    end
    if m.level then wear("level", x, y, w, h, t, a, nil, nil, m.level) end

    K.themeHold(true)
    if m.aim and tailNow == 0 then
      -- (a double battle's target: a frame round it, breathing)
      local g = 2.4 + sin(t * 7) * 0.8
      K.col(GOLD, a)
      love.graphics.setLineWidth(1.4 * K.sc)
      love.graphics.rectangle("line", K.X(x - g), K.Y(y - g), (w + g * 2) * K.sc, (h + g * 2) * K.sc, K.retro() and 0 or (K.shape() == "unova" and 2 or 7) * K.sc)
      love.graphics.setLineWidth(1)
    end
    local pad = trio and 4.4 or slim and 6.4 or 8
    local shade, edge = edge, Wd.onPaper(edge)
    local ns, ls = trio and 5.9 or slim and 6.3 or 7.6, trio and 4.9 or slim and 5.2 or 6.4
    local ny = y + (trio and 5.4 or slim and 6.4 or 8.6)
    local lw = m.lv and Wd.width("Lv", ls) + spread(m.lv, ls) + 0.4 or 0
    local room = w - pad * 2 - lw - (m.sex and ns + 1 or 0) - 3
    local nw = min(Wd.width(m.name, ns), room)
    Wd.draw(m.name, x + pad, ny, ns, edge, nil, nil, room, false, a)
    if m.sex then K.sprite(m.sex == "m" and "male" or "female", x + pad + nw + ns * 0.6, ny - 0.2, ns * 0.84, 0, m.sex == "m" and MALE or FEMALE, a) end
    if m.lv then
      local at = number(m.lv, x + w - pad + 1, ny + 0.2, ls, edge, false, a)
      Wd.draw("Lv", at - Wd.width("Lv", ls), ny + 0.2, ls, edge, nil, nil, nil, false, a)
    end
    local by, bh, bx = y + (trio and 10 or slim and 11.6 or 16.2), trio and 4.8 or slim and 5.4 or 6.6, x + pad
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
    elseif cure and m.cure < 0.35 then
      -- (its tag shrinks away, the bar growing back over it)
      local k = 1 - (m.cure / 0.35) ^ 2
      local cw = (slim and 14 or 19) * k
      pill(cure[2], bx - 1, by - (slim and 0.5 or 0.8), cw, bh + (slim and 1 or 1.6), 2.2, a * k)
      bx, bw = bx + cw + k, bw - cw - k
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
    local ds = trio and 7.4 or slim and 8.6 or 10.6
    for i = 1, m.nTypes or 0 do disc(m.types[i], x + w - (slim and 7 or 9) - (m.nTypes - i) * (ds + 1), y - (slim and 0.6 or 1.4), ds, a) end
    if m.mark then plate(m.mark, x + (slim and 6 or 7), y - (slim and 4.6 or 5.6), slim and 3.9 or 4.7, shade, a) end
    -- its stats raised and lowered: a column beside it, to the picture's middle
    local cx, cy = m.foe and x + w + 4 or x - 4, y + 1.5
    -- (clear of its point: further out where they reach down to it)
    cx = cx + tailNow * ((slim or (m.nChips or 0) > 2) and 1.35 or 0.95)
    for i = 1, min(m.nChips or 0, slim and 4 or 6) do
      local c = m.chips[i]
      local cw = plate(c.text, cx, cy, 4.6, c.up and UP or DOWN, a, not m.foe)
      if i % (slim and 2 or 3) == 0 then cx, cy = cx + (m.foe and 1 or -1) * (max(cw, 20) + 2), y + 1.5 else cy = cy + 9.2 end
    end
    if hit then
      local k = max(0, min(1, m.hp / m.max))
      local ax, ay = bx + bw * k - (x + w / 2), by + bh / 2 - (y + h / 2)
      wear("hit_" .. hit.fx, x, y, w, h, t, a, hit.c1, hit.c2, hit.u, ax, ay, hit.big)
      local up = 1 - (1 - min(1, hit.u * 2.2)) ^ 3
      local ha = a * (hit.u > 0.8 and (1 - hit.u) / 0.2 or 1)
      local s = (slim and 8.4 or 11) * (0.78 + 0.5 * hit.w) * (hit.crit and 1.15 or 1) * (1.3 - 0.3 * up)
      s = floor(s * 2 + 0.5) / 2
      local mid = max(x + 20, min(x + w - 16, x + w / 2 + ax))
      -- (a foe's flies up off its box; ours stays on it, the picture over it kept clear)
      local yy = m.foe and by - up * (slim and 9 or 15) or by + 8 - up * 9
      if hit.n and hit.n > 0 and V.numbers ~= false then
        local nw2 = spread(hit.n, s)
        local at = number(hit.n, mid + nw2 / 2, yy, s, hit.c1, true, ha)
        Wd.draw("-", at - Wd.width("-", s), yy, s, hit.c1, nil, nil, nil, true, ha)
      end
      if hit.word then Wd.draw(hit.word, x, m.foe and y + h + 6.5 or y - (slim and 5 or 7), 6, hit.c1, "center", w, w - 4, false, ha) end
    elseif m.heal then
      local mw = m.healW or 0.5
      wear("heal", x, y, w, h, t, a, nil, nil, m.heal, nil, nil, 0.75 + 0.7 * mw)
      if (m.healN or 0) > 0 and V.numbers ~= false then
        local up = 1 - (1 - min(1, m.heal * 2.2)) ^ 3
        local ha = a * (m.heal > 0.8 and (1 - m.heal) / 0.2 or 1)
        local s = floor((slim and 8.4 or 11) * (0.78 + 0.5 * mw) * (1.25 - 0.25 * up) * 2 + 0.5) / 2
        local mid = max(x + 20, min(x + w - 16, bx + bw * max(0, min(1, m.hp / m.max))))
        local yy = m.foe and by - up * (slim and 9 or 15) or by + 8 - up * 9
        local at = number(m.healN, mid + spread(m.healN, s) / 2, yy, s, MEND, true, ha)
        Wd.draw("+", at - Wd.width("+", s), yy, s, MEND, nil, nil, nil, true, ha)
      end
    end
    if cure then
      local c = CURES[m.cureOf]
      wear(c[1], x, y, w, h, t, a, c[2], c[3], m.cure)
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
  local lit, tint, litAt, frameC = { 0, 0, 0, 0, 0, 0 }, { {}, {}, {}, {}, {}, {} }, 0, { 46, 112, 246 }
  local function wake(i, c, on, dt)
    lit[i] = lit[i] + ((on and 1 or 0) - lit[i]) * min(1, dt * 16)
    local k, d, to = lit[i], deep(c), tint[i]
    for n = 1, 3 do to[n] = d[n] + (c[n] - d[n]) * k end
    if on then for n = 1, 3 do frameC[n] = frameC[n] + (c[n] - frameC[n]) * min(1, dt * 12) end end
    return to, k
  end
  -- the keys on a framed board: cut from its frame's own curve, their row's top or foot drawn in as the frame is (Johto) ;
  -- the lit one no bigger than leaves its ring inside the frame
  local curveX, curveW, curveD = 0, 1, 0
  local function board(x, w, h) curveX, curveW, curveD = x, w, K.shape() == "johto" and K.waist(w, h) or 0 end
  local function curve(row, rows)
    if curveD > 0 then keys.bow(row == 1 and -curveD or -0.001, row == rows and curveD or 0, curveX, curveW) end
  end
  local function grow(k) return K.retro() and 0 or k * (K.shape() and 0.35 or 1.1) end
  -- what a move is, put in words (battlepad_view.lua's)
  V.tell = keys.tell
  -- (m.dead: a command that can't be had ; m.extras[1..2] with m.nExtras: keys 5 and 6 at the moves' right, by name)
  -- (m.L its page ; m.order: which command each key is, 1 FIGHT 2 the Bag 3 POKéMON 4 RUN, where the game has them in
  -- another order ; m.pics: a key's own picture)
  -- the power-up to pick, right of the moves: lit once it is, R on it ; more than one: the way on to the next, L
  local function gimKey(m, L, kh, gw, f, a)
    local g, lines = m.gim, m.gimLines
    local x, y, w, h = L.w - 4.6 - gw + 1.6, L.y + 3.8, gw - 1.6, kh * 2 + 3
    local nh = g.n > 1 and kh * 0.72 or 0
    if nh > 0 then h = h - nh - 1.6 end
    local tera = g.kind == "tera" and TYPE[g.type] and g.type or nil
    local c = tera and TYPE[tera] or GIM[g.kind] or GIM.mega
    local shade = g.on and c or deep(c)
    local caps = K.hintsShown()
    curve(1, nh > 0 and 2 or 1)
    keys.button(km, GIMMICK, x, y, w, h, 4.8, shade, tera and "type" or "burst", tera, h * 1.05, 0.5, 0.5, g.on and 0.42 or 0.24,
      g.on and 0.72 + 0.28 * K.pulse() or nil)
    local drop, clear = keys.key()
    local n, size = lines[2] and 2 or 1, 6 * f
    -- (R under the words ; on the corner of the shorter key it is when there's more than one)
    local under = caps and nh == 0
    local cy = y + (under and h - 8.6 or h) / 2 + (under and 0.8 or 0)
    for i = 1, n do keys.word(lines[i], x + 1, cy + (i - (n + 1) / 2) * size * 1.12, size, shade, "center", w - 2, w - 5, false, g.on and 1 or 0.8) end
    local function cap(list, cx, top)
      K.themeHold(true)
      K.hints(list, K.R(cx - K.hintsWidth(list) / 2 + 1, top + drop, 20, 8), DARK)
      K.themeHold(false)
    end
    if caps and clear > 0.9 then cap(CAP_R, under and x + w / 2 or x + w - 4, under and y + h - 10 or y - 3) end
    if nh > 0 then
      curve(2, 2)
      keys.button(km, NEXT, x, y + h + 1.6, w, nh, min(4.8, nh / 2), BLUE, "turn", nil, nh * 0.8, caps and 0.26 or 0.5, 0.5, 0.95)
      if caps and clear > 0.9 then cap(CAP_L, x + w * 0.68, y + h + 1.6 + (nh - 8) / 2) end
    end
  end
  -- the way back, at the keys' left (m.back its word, nil: none ; x its left): played by touch with no B on the screen
  local BACK_ROOM = 25
  local function backKey(m, L, kh, x, f)
    local y, w, h = L.y + 3.8, BACK_ROOM - 1.6, kh * 2 + 3
    curve(1, 1)
    keys.button(km, BACK, x, y, w, h, 4.8, FOE, "back", nil, 11 * f, 0.5, 0.36, 0.95)
    keys.word(m.back, x, y + h * 0.70, 5.8 * f, FOE, "center", w, w - 4)
  end
  -- how well a move does, on a plate at ex, ey (word nil: an arrow)
  local function effMark(eff, effWord, ex, ey, ew, eh, ea)
    K.themeHold(true)
    pill(WHITE, ex - 0.6, ey - 0.6, ew + 1.2, eh + 1.2, 2.2, ea)
    pill(EFF[eff], ex, ey, ew, eh, 1.8, ea)
    if effWord or eff == 0 then Wd.draw(effWord or "0×", ex, ey + eh / 2, ew < 17 and 3.6 or 4.1, EFF[eff], "center", ew, ew - 1, false, ea)
    else
      -- (Limited: better or worse, not by how much)
      local s = eff > 1 and -1 or 1
      K.col(WHITE, ea)
      love.graphics.polygon("fill", K.X(ex + ew / 2 - 2.9), K.Y(ey + eh / 2 - 1.3 * s), K.X(ex + ew / 2 + 2.9), K.Y(ey + eh / 2 - 1.3 * s), K.X(ex + ew / 2), K.Y(ey + eh / 2 + 1.7 * s))
    end
    K.themeHold(false)
  end
  -- whom a move is for, as they stand: theirs over ours, one that can't be had asleep and no key, nobody there an empty
  -- place (m.targets[1..cols * 2] { n, sp, on, foe, k (how well it does), word } ; m.cols 2 | 3 a side ; m.whole: it's for all of them at once)
  local function aims(m, L, kh, t, dt, a)
    D.box(2, L.y, L.w - 4, L.h, 7.5, NIGHT[1], NIGHT[2], frameC, 2, 0, nil, a)
    board(2, L.w - 4, L.h)
    local cols, back = m.cols or 2, m.back and BACK_ROOM or 0
    local kw = (L.w - 13.2 - back - 1.6 * (cols - 1)) / cols
    local f = min(1 + (kh / 15 - 1) * 0.6, 1.3)
    if back > 0 then backKey(m, L, kh, 6.6, f) end
    local last = cols * 2 + 1
    for o = 1, last do
      local i = o == last and m.sel or o
      local v = m.targets[i]
      if v and (o == last or i ~= m.sel) then
        local on = v.on and (m.whole or i == m.sel) or false
        local c, k = wake(i, not v.on and FOE or v.foe and LOW or MINE, on, dt)
        local g = grow(k)
        local x, y = 6.6 + back + (i - 1) % cols * (kw + 1.6) - g, L.y + 3.8 + floor((i - 1) / cols) * (kh + 3) - g
        local w, h = kw + g * 2, kh + g * 2
        if v.n then
          local there = v.on and 1 or 0.5
          curve(i > cols and 2 or 1, 2)
          keys.button(km, v.on and i or nil, x, y, w, h, 4.8, c, "ball", nil, h * 1.1, 0.9, 0.56, 0.12 + 0.06 * k, m.whole and v.on and 1 or nil)
          local drop, clear = keys.key()
          local size = min(h + 3, 19 * f)
          if env.monIcon and v.sp then env.monIcon(v.sp, x + 2.5, y + h / 2 - size * 0.56 + drop, size, 0, 1, 1, 1, there * clear * a) end
          local mark = v.on and v.k and EFF[v.k] and (cols > 2 and 14 or 17) or 0
          keys.word(v.n, x + size + 4, y + h / 2, (cols > 2 and 5.6 or 6.6) * f + 0.4 * k, c, nil, nil, w - size - 9 - (mark > 0 and mark + 3 or 0), false, there)
          if mark > 0 then effMark(v.k, v.word, x + w - mark - 5, y + h / 2 - 2.7 + drop, mark, 5.4, a * clear) end
        else pill(WELL, x, y, w, h, 4.8, 0.5 * a) end
      end
    end
  end
  -- (m.ball: the last Ball's key at the commands' right ; the question's box that much narrower, its words with it)
  V.BALL_ROOM = 20
  function V.menu(m, t)
    local L = m.L or GBA
    local P = PAPER[K.themeName()] or PAPER.light
    local ink = K.pale() and DARK or WHITE
    local a, dt = m.a or 1, max(0, min(0.1, t - litAt))
    litAt = t
    km.sel, km.enter, km.pressId, km.pressK = m.sel, m.enter or 1, m.pressId, m.pressK or 0
    keys.reset(km, t)
    local retro = K.retro()
    local kh = (L.h - 12) / 2
    if m.kind == "command" then
      local aw, gw = L.ask, m.ball and 28.6 or 0
      if gw > 0 and aw > 0 then aw = aw - V.BALL_ROOM end
      local bx = aw > 0 and aw + 4.5 or 2
      local bw = L.w - 2 - bx
      local back = m.back and BACK_ROOM or 0
      local kw = (bw - 10.5 - gw - back) / 2
      local f = min(kh / 15, kw / 60, 1.35)
      if aw > 0 then
        D.box(2, L.y, aw, L.h, 7.5, P[1], P[2], MINE, 2, 0, nil, a)
        K.themeHold(true)
        local n = #m.ask
        local step = m.askSize * 1.42
        for i = 1, n do K.text(m.ask[i], 12, L.y + L.h / 2 - n * step / 2 + (i - 1) * step + (step - m.askSize) / 2 - 1.2, m.askSize, ink, nil, nil, a) end
        K.themeHold(false)
      end
      D.box(bx, L.y, bw, L.h, 7.5, NIGHT[1], NIGHT[2], frameC, 2, 0, nil, a)
      board(bx, bw, L.h)
      if back > 0 then backKey(m, L, kh, bx + 4.5, min(1 + (kh / 15 - 1) * 0.6, 1.3)) end
      if gw > 0 then
        curve(1, 1)
        keys.throwKey(km, m.ball, bx + bw - gw - 2.8, L.y + 3.8, gw - 1.6, kh * 2 + 3, 4.8, min(1.3, 1 + (kh / 15 - 1) * 0.6))
      end
      -- (the lit one last, over its neighbours)
      for o = 1, 5 do
        local i = o == 5 and m.sel or o
        if o == 5 or i ~= m.sel then
          local o2 = not m.safari and m.order and m.order[i] or i
          local c, k = wake(i, m.dead and m.dead[i] and FOE or CMD[o2], i == m.sel, dt)
          local g = grow(k)
          local x, y = bx + 4.5 + back + (i - 1) % 2 * (kw + 1.6) - g, L.y + 3.8 + floor((i - 1) / 2) * (kh + 3) - g
          local w, h = kw + g * 2, kh + g * 2
          local pic = m.pics and m.pics[i] or (m.safari and SAFARI or ART)[o2]
          curve(i > 2 and 2 or 1, 2)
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
    elseif m.kind == "target" then aims(m, L, kh, t, dt, a)
    else
      D.box(2, L.y, L.w - 4, L.h, 7.5, NIGHT[1], NIGHT[2], frameC, 2, 0, nil, a)
      board(2, L.w - 4, L.h)
      -- (a triple battle's step to the middle, a rotation battle's two behind: a column of their own)
      local side = (m.nExtras or 0) > 0 and 38 or 0
      local gw = m.gim and m.gim.kind and 40 or 0
      local back = m.back and BACK_ROOM or 0
      local kw = (L.w - 14.8 - side - gw - back) / 2
      if back > 0 then backKey(m, L, kh, 6.6, min(1 + (kh / 15 - 1) * 0.6, 1.3)) end
      if gw > 0 then gimKey(m, L, kh, gw, min(1 + (kh / 15 - 1) * 0.6, 1.3), a) end
      local f = min(1 + (kh / 15 - 1) * 0.6, 1.3)
      for j = 1, m.nExtras or 0 do
        local word, i = m.extras[j], 4 + j
        if word ~= "" then
          local on = i == m.sel
          if on then for n = 1, 3 do frameC[n] = frameC[n] + (MINE[n] - frameC[n]) * min(1, dt * 12) end end
          local g = on and grow(1) or 0
          local h = (m.nExtras == 1 and kh * 2 + 3 or kh) + g * 2
          local x, y, w = L.w - 4.6 - gw - side + 1.6 - g, L.y + 3.8 + (j - 1) * (kh + 3) - g, side - 1.6 + g * 2
          local c = on and MINE or deep(MINE)
          curve(j, m.nExtras)
          keys.button(km, i, x, y, w, h, 4.8, c, nil, nil, 0, 0.5, 0.5, on and 1 or 0.62)
          keys.word(word, x + 2, y + h / 2, 5.4 * f, c, "center", w - 4, w - 5)
        end
      end
      -- (beside the PP, the same room on each of the four)
      local room = 0
      for i = 1, m.n do room = max(room, m.moves[i].none and 0 or Wd.width(m.moves[i].pp, 4.3 * f)) end
      -- (a square corner lets them nearer the edge)
      local edge = kw < 84 and 4 or retro and 4.4 or 6
      room = kw - 20 - edge - min(44, room)
      for o = 1, 5 do
        local i = o == 5 and m.sel or o
        if (o == 5 or i ~= m.sel) and i <= m.n then
          local v = m.moves[i]
          local c, k = wake(i, (v.none or v.off) and FOE or TYPE[v.type] or TYPE[0], i == m.sel, dt)
          local g = grow(k)
          local x, y = 6.6 + back + (i - 1) % 2 * (kw + 1.6) - g, L.y + 3.8 + floor((i - 1) / 2) * (kh + 3) - g
          local w, h = kw + g * 2, kh + g * 2
          local drawn = not v.none and v.type ~= 9 and v.type <= 18
          curve(i > 2 and 2 or 1, 2)
          keys.button(km, i, x, y, w, h, 4.8, c, drawn and "type" or nil, v.type, h * (0.72 + 0.08 * k) / f, 0.085 * 112.6 / kw, 0.5, 0.62 + 0.38 * k, nil, m.from == i)
          if not v.none then
            -- (the round face's letters are taller: a little further apart)
            local apart = K.shape() == "johto" and 0.55 * f or 0
            -- (how well it does beside its name ; on a narrower key, others beside the moves, smaller and over its edge)
            local slight = kw < 84
            local there = v.eff and EFF[v.eff] and true or false
            local ew, eh = there and (slight and 14 or 17) or 0, slight and 4.6 or 5.4
            local right, low = x + w - edge, y + h / 2 + 4.3 * f + apart
            keys.word(v.name, x + 19, y + h / 2 - 1.8 * f - apart, 6.6 * f + 0.4 * k, c, nil, nil, w - 26 - (slight and 0 or ew))
            keys.word(v.pp, x + 19, low, 4.3 * f, c, nil, nil, 44)
            keys.facts(v, right, low, 4.3 * f, c, room, a)
            if there and not slight then
              local drop, clear = keys.key()
              effMark(v.eff, v.effWord, right - ew, y + h / 2 - 1.8 * f - apart - eh / 2 + drop, ew, eh, a * clear)
            end
          end
        end
      end
      -- (the plates on the narrower keys' edges, over the lit one's)
      if kw < 84 then
        for i = 1, m.n do
          local v = m.moves[i]
          if v.eff and EFF[v.eff] and not v.none then
            effMark(v.eff, v.effWord, 6.6 + back + (i - 1) % 2 * (kw + 1.6) + kw - 18, L.y + 1.2 + floor((i - 1) / 2) * (kh + 3), 14, 4.6, a)
          end
        end
      end
    end
    keys.plain()
    love.graphics.setColor(1, 1, 1, 1)
  end

  -- a level's stats: how much each went up, then what they are. The level on a gold plate over the box's edge, each stat
  -- a row in its own colour, coming in one after another and counting up
  -- (m: rows { label, n, plus, c (STAT's) }, n how many, lv)
  -- (the summary's hues, deep enough for white words)
  local STAT = { hp = { 226, 58, 58 }, atk = { 232, 112, 36 }, def = { 204, 154, 10 }, spa = { 76, 120, 240 }, spd = { 52, 160, 66 },
                 spe = { 226, 80, 146 }, spc = { 134, 92, 232 } }
  local ROW, HEAD = 11.2, 9.5
  local PLATE = { { 250, 176, 24 }, { 214, 122, 4 } }
  local statAt, statFrom, statPlus = -10, 0, nil
  function V.stats(m, L, t)
    local P = PAPER[K.themeName()] or PAPER.light
    local w, n = 90, m.n or 6
    local x, y = (L or GBA).w - w - 4, 8
    local h = HEAD + n * ROW + 3
    -- (up anew, or its other page)
    if t - statAt > 0.3 or statPlus ~= m[1].plus then statFrom, statPlus = t, m[1].plus end
    statAt = t
    local since = t - statFrom
    D.box(x, y, w, h, 7, P[1], P[2], GOLD, 2, 0, nil, 1)
    K.themeHold(true)
    local retro = K.retro()
    for i = 1, n do
      local r, k = m[i], max(0, min(1, (since - (i - 1) * 0.045) / 0.22))
      k = 1 - (1 - k) ^ 3
      local c = STAT[r.c] or STAT.hp
      local ry, dx = y + HEAD + (i - 1) * ROW, (1 - k) * 3.5
      local rh = ROW - 1.4
      local cy = ry + rh / 2
      pill(c, x + 5 + dx, ry, w - 10, rh, 2.6, 0.24 * k)
      pill(c, x + 5 + dx, ry, 2.4, rh, retro and 0 or 1.2, k)
      local size = 6.8
      -- (as many as it takes: a small gain is there at once)
      local shown = floor(math.abs(r.n) * min(1, k * 1.05) + 0.5)
      local ink = Wd.onPaper(r.plus and UP or c, 0.46)
      local at = number(shown, x + w - 8.5 + dx, cy, size, ink, false, k)
      if r.plus then
        at = at - Wd.width("+", size)
        Wd.draw(r.n < 0 and "-" or "+", at, cy, size, ink, nil, nil, nil, false, k)
      end
      Wd.draw(r.label, x + 10.5 + dx, cy, 5.8, Wd.onPaper(c, 0.46), nil, nil, at - x - dx - 13, false, k)
    end
    -- the plate, its arrows up
    if m.lv then
      local lw = Wd.width("Lv", 6) + 2
      local nw, d = 0, max(0, floor(m.lv))
      repeat nw, d = nw + Wd.width(DIGIT[d % 10], 7.4), floor(d / 10) until d == 0
      local pw = lw + nw + 24
      local px, py = x + (w - pw) / 2, y - 5.5
      D.box(px, py, pw, 12.5, 4, PLATE[1], PLATE[2], WHITE, 0.9, 0, nil, 1)
      Wd.draw("Lv", px + 12, py + 6.4, 6, PLATE[2], nil, nil, nil, false, 1)
      number(m.lv, px + pw - 12, py + 6.2, 7.4, PLATE[2], false, 1)
      K.col(WHITE, 1)
      local G, up = love.graphics, max(0, math.sin(t * 5)) * 0.9
      for s = -1, 1, 2 do
        local ax, ay = px + pw / 2 + s * (pw / 2 - 6.6), py + 6.3 - up
        G.polygon("fill", K.X(ax - 2.6), K.Y(ay + 1.9), K.X(ax + 2.6), K.Y(ay + 1.9), K.X(ax), K.Y(ay - 2.3))
      end
    end
    K.themeHold(false)
    love.graphics.setColor(1, 1, 1, 1)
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
