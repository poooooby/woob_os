-- The touch battle panel's drawing (its state and the game's side of it: src/battlepad.lua). A panel under the battle on
-- an upright screen, after HeartGold / SoulSilver's lower screen: FIGHT across the middle with the Pokémon on it, the Bag
-- and the Pokémon either side of a lower RUN; the four moves in their types' colours; whom to aim at; a question's
-- answers; and, while the turn plays, a turning ball to tap the words along with.
--
--   V = view(K, env, deps)   deps: words (src/battle_words.lua's Wd) ; shaders ; log(fmt, ...)
--   V.draw(G, vp, area, m, t)   area { x, y, w, h } window units, the panel's own to its last safe row ; vp the window
--   V.hitAt(x, y) -> id | nil   window units: a button's id (the scene's own, below) ; V.inside(x, y)
--   V.flush()
--   the same buttons for another panel (src/apps/startpad_view.lua, an instance of its own): V.begin(G, vp, area, m, t,
--   page) -> pw, ph ; V.button / V.word / V.ground / V.hit / V.frameAt(top) ; m as below (sel, focus, pressId, pressK,
--   enter, sweep, c1, c2)
--
-- m, the state drawn (kept by the caller, the same table every frame):
--   scene "command" | "moves" | "target" | "choice" | "wait" ; sel (1..n), focus (its ring shown: buttons in use)
--   pressId, pressK 0..1 ; enter 0..1 the scene's buttons rising in ; sweep 0..1 | nil the light's way across
--   c1, c2 the ground's colours ; mine, foes the party's balls: "ok" | "hurt" | "out", foes nil in the wild
--   labels[1..4] FIGHT, BAG, POKéMON, RUN (a Safari's own) ; sp the Pokémon on FIGHT ; back (a word) ; canBack
--   moves[i] { n, t (type), tn (its name), pp, empty, k, none (no button) } ; nMoves
--   targets[1..4] { n, sp, on, k, foe } (the foes above, as they stand; ours below) ; cols 3: three a side, [1..6]
--   extras[1..2], nExtras: keys beside a move's BACK (Black / White: a triple battle's Shift, a rotation battle's two behind)
--   dead[1..4] a command that's there but can't be had
--   choices, nChoices ; waiting (words to tap on) ; tap (the word) ; cut (a gimmick's scene plays), skip (its word) ; eff "detailed" | "limited" | "off"
--   effWords { up, down, none }
--   gim { kind, on, type, n } the gimmick to pick (src/battle_gimmicks.lua), gimWord its name ; hold (the hint by the
--   balls: hold a move to put it elsewhere) ; from (the move picked up, or nil) ; aux (START's word on a command, or nil)
-- Ids: command 1 FIGHT 2 BAG 3 POKéMON 4 RUN ; moves / target / choice 1..n ; 9 back ; 10 the whole panel (wait) ;
--      5, 6 the extras ; 11 the gimmick ; 12 the next one ; 13 START

local floor, max, min, sqrt, pi = math.floor, math.max, math.min, math.sqrt, math.pi
local WHITE, NIGHT, BLACK = { 255, 255, 255 }, { 16, 16, 26 }, { 0, 0, 0 }
local RED, GOLD, GREEN, BLUE, GREY = { 244, 44, 54 }, { 255, 160, 0 }, { 20, 186, 92 }, { 30, 116, 255 }, { 88, 100, 128 }
local OFF = { 128, 136, 156 }
-- (Normal's own colour turns olive when it's made brighter)
local NORMAL = { 164, 158, 152 }
local PAGE = { portraitAspect = 99, portraitWidth = 180, portraitHeight = 86, height = 100, minWidth = 180, maxWidth = 180 }
local CONTENT = 208          -- the widest the buttons get (a squarer screen)
local LIP, TALL = 2.4, 118   -- the lip under a button ; from this height the panel is a tall one
local BACK, ALL, GIMMICK, NEXT, AUX, BALL = 9, 10, 11, 12, 13, 14
local TEAL = { 0, 158, 150 }
local CAP_SELECT = { { "SELECT", "" } }
-- (each gimmick's colour; Terastallization's its type's)
local GIM = { mega = { 222, 44, 142 }, z = { 250, 176, 0 }, ultra = { 112, 88, 250 }, dynamax = { 226, 18, 84 },
              tera = { 40, 190, 200 } }

-- how well a move does: detailed, the number ; limited, words (super, not very, none)
local EFF = {
  [4] = { "4×", { 255, 214, 0 }, { 60, 36, 0 } }, [2] = { "2×", { 16, 176, 80 } }, [1] = { "1×", { 92, 102, 124 } },
  [0.5] = { "0.5×", { 232, 92, 20 } }, [0.25] = { "0.25×", { 200, 40, 30 } }, [0] = { "0×", { 34, 36, 48 } },
}
local LIMITED = { [4] = "up", [2] = "up", [0.5] = "down", [0.25] = "down", [0] = "none" }
local LIMITED_AS = { up = 2, down = 0.5, none = 0 }

return function(K, env, deps)
  local V = { EFF = EFF, LIMITED = LIMITED, BACK = BACK, ALL = ALL, GIMMICK = GIMMICK, NEXT = NEXT, AUX = AUX, BALL = BALL }
  local Wd = deps.words
  local hits, nHits = {}, 0
  local bounds = { 0, 0, 0, 0 }
  local rects, nRect = {}, 0
  local function log(fmt, ...) if deps.log then deps.log(fmt, ...) end end

  -- (this frame's: the sweep's line, the clock, how far the scene has come in, the buttons drawn so far)
  local sweepAt, clock, enter, nKey = -1e5, 0, 1, 0
  local keyDrop, keyE = 0, 1

  -- a type's colour with more life in it (kept per colour)
  local vivid = {}
  local function vib(c)
    local v = vivid[c]
    if not v then
      local l = c[1] * 0.3 + c[2] * 0.59 + c[3] * 0.11
      v = {}
      for i = 1, 3 do v[i] = max(0, min(255, l * 0.96 + (c[i] - l) * 1.42)) end
      vivid[c] = v
    end
    return v
  end

  -- the shaders, made the first time (false: none here -- plain buttons then)
  local sh = {}
  local function shader(name)
    if sh[name] == nil then
      local ok, s = pcall(function() return love.graphics.newShader(deps.shaders[name]) end)
      if not (ok and s) then
        if not ok then log("the battle panel's %s shader: %s", name, tostring(s)) end
        s = false
      end
      sh[name] = s
    end
    return sh[name]
  end

  -- a picture set into a button, painted once, white, into a square: smooth, or small for the retro grid
  local arts, blank = {}, nil
  local function sub(t, k)
    local v = t[k]
    if v == nil then v = {} t[k] = v end
    return v
  end
  local function art(kind, id, n)
    local of = sub(sub(arts, kind), id or 0)
    local c = of[n]
    if c then return c end
    local G = love.graphics
    c = G.newCanvas(n, n, { dpiscale = 1 })
    local old = G.getCanvas()
    G.push("all")
    G.origin()
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    G.setCanvas(c)
    G.clear(0, 0, 0, 0)
    G.setColor(1, 1, 1, 1)
    local ok, err = pcall(function()
      if kind == "ball" then
        local r = n * 0.47
        G.circle("fill", n / 2, n / 2, r)
        G.setBlendMode("replace")
        G.setColor(0, 0, 0, 0)
        G.rectangle("fill", 0, n * 0.46, n, n * 0.08)
        G.circle("fill", n / 2, n / 2, r * 0.38)
        G.setColor(1, 1, 1, 1)
        G.circle("fill", n / 2, n / 2, r * 0.22)
        G.setBlendMode("alpha")
      elseif kind == "bag" then
        -- (a backpack, solid: its handle, its flap's edge and a pocket with a clasp cut out)
        G.setLineWidth(n * 0.085)
        G.arc("line", "open", n / 2, n * 0.19, n * 0.12, pi, pi * 2)
        G.rectangle("fill", n * 0.20, n * 0.16, n * 0.60, n * 0.80, n * 0.20)
        G.rectangle("fill", n * 0.07, n * 0.50, n * 0.10, n * 0.36, n * 0.05)
        G.rectangle("fill", n * 0.83, n * 0.50, n * 0.10, n * 0.36, n * 0.05)
        G.setBlendMode("replace")
        G.setColor(0, 0, 0, 0)
        G.rectangle("fill", n * 0.20, n * 0.43, n * 0.60, n * 0.065)
        G.rectangle("fill", n * 0.30, n * 0.58, n * 0.40, n * 0.28, n * 0.07)
        G.setColor(1, 1, 1, 1)
        G.rectangle("fill", n * 0.355, n * 0.635, n * 0.29, n * 0.17, n * 0.03)
        G.rectangle("fill", n * 0.44, n * 0.38, n * 0.12, n * 0.16, n * 0.03)
        G.setBlendMode("alpha")
      elseif kind == "burst" then
        -- (rays round a core)
        for i = 0, 11 do
          local a, r = i * pi / 6, i % 2 == 0 and n * 0.48 or n * 0.36
          G.polygon("fill", n / 2 + math.cos(a) * r, n / 2 + math.sin(a) * r, n / 2 + math.cos(a + 0.2) * n * 0.2,
            n / 2 + math.sin(a + 0.2) * n * 0.2, n / 2 + math.cos(a - 0.2) * n * 0.2, n / 2 + math.sin(a - 0.2) * n * 0.2)
        end
        G.circle("fill", n / 2, n / 2, n * 0.17)
      elseif kind == "turn" then
        -- (two arrows round: on to the next)
        G.setLineWidth(n * 0.11)
        for i = 0, 1 do
          local a = i * pi
          G.arc("line", "open", n / 2, n / 2, n * 0.30, a + 0.45, a + 2.5)
          local x, y = n / 2 + math.cos(a + 2.75) * n * 0.30, n / 2 + math.sin(a + 2.75) * n * 0.30
          local c, s = math.cos(a + 2.75 + pi / 2), math.sin(a + 2.75 + pi / 2)
          G.polygon("fill", x + c * n * 0.17, y + s * n * 0.17, x - s * n * 0.16 - c * n * 0.05, y + c * n * 0.16 - s * n * 0.05,
            x + s * n * 0.16 - c * n * 0.05, y - c * n * 0.16 - s * n * 0.05)
        end
      elseif kind == "back" then
        -- (an arrow to the left)
        G.polygon("fill", n * 0.06, n / 2, n * 0.50, n * 0.12, n * 0.50, n * 0.88)
        G.rectangle("fill", n * 0.46, n * 0.36, n * 0.46, n * 0.28, n * 0.05)
      elseif kind == "run" then
        for i = 0, 2 do
          local x, w, h = n * (0.02 + i * 0.29), n * 0.17, n * 0.36
          local t = h * 0.62
          G.polygon("fill", x, n / 2 - h, x + w, n / 2 - h, x + w + t, n / 2, x + t, n / 2)
          G.polygon("fill", x + t, n / 2, x + w + t, n / 2, x + w, n / 2 + h, x, n / 2 + h)
        end
      elseif kind == "glyph" then
        if deps.glyph then deps.glyph(G, id, n / 2, n / 2, n * 1.34, 1, BLACK) end
      elseif env.typeArt then
        -- (the kit's units, about this square's middle)
        local cx, cy, s = (n / 2 - K.ox) / K.sc, (n / 2 - K.oy) / K.sc, n * 0.94 / K.sc
        if kind == "pocket" then env.typeArt.pocket(id, cx, cy, s, 0, WHITE, 1)
        else env.typeArt.type(id, cx, cy, s, 0, WHITE, 1) end
      end
    end)
    G.setCanvas(old)
    G.pop()
    K.rescissor()
    if not ok then log("the battle panel's picture: %s", tostring(err)) end
    -- (an app's picture paints its holes in its tile's colour: black here, then let through)
    if kind == "glyph" then
      local okD, im = pcall(function()
        local d = c:newImageData()
        d:mapPixel(function(_, _, r, _, _, a) return 1, 1, 1, a * r end)
        return G.newImage(d)
      end)
      if okD and im then
        c:release()
        c = im
      end
    end
    local f = n < 80 and "nearest" or "linear"
    c:setFilter(f, f)
    of[n] = c
    return c
  end

  local RECT, TONE, ART = { 0, 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0, 0 }
  local function hit(id, x, y, w, h)
    nHits = nHits + 1
    local r = hits[nHits]
    if not r then r = {} hits[nHits] = r end
    r[1], r[2], r[3], r[4], r[5] = x, y, w, h, id
  end
  -- HeartGold / SoulSilver's keys are curved: each drawn in at the waist a little ; after bow(top, foot, x, w), the
  -- next one rides a wave across x .. x + w instead, the court's own -- its top `top` units up in the middle, its foot
  -- `foot`, the words after it with it ; after V.flat(), it's a plain rounded rectangle (a page's last row: BACK, SAVE,
  -- CLOSE and what's beside them). Nothing in another theme
  local WAVE, WAIST = 6, 0.05  -- (FIGHT's foot and the row under it ; of a key's height)
  local BOW, bowT, bowF, bowX, bowW = { 0, 1, 0, 0 }, nil, 0, 0, 1
  local function bow(top, foot, x, w)
    if K.shape() == "johto" then bowT, bowF, bowX, bowW = top, foot, x + w / 2, w / 2 end
  end
  local function flat() bow(0, 0, 0, 2) end
  -- a button x, y, w, h (units), in colour c: `kind` / `id` its picture, `size` units across, its middle at ax, ay of
  -- the button, `aa` strong. Its hit, its press and its ring from m by `n` (nil: neither). Leaves how far its words go
  -- down with it in keyDrop, and how clear it is in keyE
  -- (`lit`: its ring on, whatever the controller's on ; `down`: held down)
  local function button(m, n, x, y, w, h, rad, c, kind, id, size, ax, ay, aa, lit, down)
    local G, sc, retro = love.graphics, K.sc, K.retro()
    if V.tone then c = V.tone(c) end
    nKey = nKey + 1
    -- (the seventh and on come in together: all there by the end, however many keys)
    local e = max(0, min(1, enter * 1.6 - min(6, nKey) * 0.09))
    e = 1 - (1 - e) ^ 3
    local dy = (1 - e) * 9
    local press = down and 1 or n and m.pressId == n and m.pressK or 0
    local X, Y, W, H = K.X(x), K.Y(y + dy), w * sc, h * sc
    if n then hit(n, K.X(x), K.Y(y), W, H + LIP * sc) end
    local form = K.shape()
    local s = shader(retro and "PIXEL" or form == "johto" and "GLASS_JOHTO" or form == "unova" and "GLASS_UNOVA" or "GLASS")
    -- (squarer: a small corner ; or how much is cut off each one)
    if form == "johto" then rad = min(h * 0.2, rad * 0.42) elseif form == "unova" then rad = min(h * 0.42, rad * 1.1) end
    local px = Wd.texel()
    keyE = e
    keyDrop = dy + press * (retro and 5 * px / sc or LIP)
    local over = 0
    if form == "johto" then
      local bt, bf, bx, bw = bowT, bowF, bowX, bowW
      if bt then
        over = max(0, bt)
        -- (top < 0: its top a waist's arc, a whole board's ; else the wave)
        local u = max(-1, min(1, (x + w / 2 - bx) / bw))
        local up = (bt < 0 and 1 - u * u or 0.5 + 0.5 * math.cos(math.pi * u)) * (bt + bf) / 2
        keyDrop = keyDrop - up
        ay = (ay or 0.5) - up / h
      else
        bf, bx, bw = min(1.9, h * WAIST), x + w / 2, w / 2
        bt = -bf
      end
      bowT = nil
      BOW[1], BOW[2], BOW[3], BOW[4] = K.X(bx), bw * sc, bt * sc, bf * sc
    end
    if not s then
      K.themeHold(true)
      K.col(c, e)
      K.box("fill", K.R(x, y + keyDrop, w, h), rad)
      K.themeHold(false)
      return
    end
    if retro then
      X, Y, W, H = floor(X / px) * px, floor(Y / px) * px, floor(W / px) * px, floor(H / px) * px
    elseif e > 0.95 and form ~= "johto" then
      K.themeHold(true)
      K.shadow(K.R(x, y + 2.4, w, h), rad, 1.8 - press, 0.2)
      K.themeHold(false)
    end
    local pic, as = blank, (size or h) * sc
    if kind then
      pic = art(kind, id, retro and max(8, floor(as / px)) or 256)
      if retro then as = pic:getWidth() * px end
    elseif not pic then
      blank = G.newCanvas(2, 2, { dpiscale = 1 })
      pic = blank
    end
    ART[1], ART[2], ART[3], ART[4] = X + (ax or 0.8) * W - as / 2, Y + (ay or 0.5) * H - as / 2, as, as
    if retro then ART[1], ART[2] = floor(ART[1] / px) * px, floor(ART[2] / px) * px end
    RECT[1], RECT[2], RECT[3], RECT[4] = X, Y, W, H
    TONE[1], TONE[2], TONE[3] = c[1] / 255, c[2] / 255, c[3] / 255
    s:send("rect", RECT)
    s:send("tone", TONE)
    s:send("press", press)
    s:send("sweep", sweepAt)
    s:send("wide", 13 * sc)
    s:send("focus", lit or n and m.focus and m.sel == n and 1 or 0)
    s:send("alpha", e)
    s:send("art", pic)
    s:send("artBox", ART)
    s:send("artA", kind and (aa or 0.24) or 0)
    if retro then
      s:send("px", px)
      s:send("lip", 5)
    else
      s:send("rad", rad * sc)
      s:send("lip", LIP * sc)
      s:send("unit", sc)
      s:send("res", Wd.dpi())
      if form == "johto" then s:send("bow", BOW) end
    end
    G.setShader(s)
    G.setColor(1, 1, 1, 1)
    local o = 3 * sc
    G.rectangle("fill", X - o, Y - o - over * sc, W + o * 2, H + o * 2 + (LIP + over) * sc)
    G.setShader()
  end
  local function word(s, x, cy, size, shade, align, box, w, big, a, ink)
    Wd.draw(s, x, cy + keyDrop, size, V.tone and shade and V.tone(shade) or shade, align, box, w, big, (a or 1) * keyE, ink)
  end

  -- ------- what a move is: its class (0 physical, 1 special, 2 status), its power, its accuracy
  -- put in words by who reads the moves, never while it's drawn. A class of nil: nothing's said (a power-up's move: its
  -- strength isn't the one it's made of)
  function V.tell(v, class, power, acc)
    power, acc = tonumber(power) or 0, tonumber(acc) or 0
    v.class = class
    -- (a power that changes each time, one that can't miss: a dash ; a status move has no power to speak of)
    v.power = class and class ~= 2 and (power > 1 and ("%d"):format(power) or "—") or nil
    v.acc = class and (acc > 0 and ("%d%%"):format(acc) or class ~= 2 and "—") or nil
  end
  -- drawn up to x, each in a column of its own, so they stand under one another from key to key ; or from x on (`on`), one
  -- after the other. As many of the three as there's room for, the class the last to go
  function V.facts(v, x, cy, size, c, room, a, on)
    local M = Wd.mark
    if not (v.class and M) then return end
    local big = size * 1.3
    local mw = M.size(big)
    local pw, aw = Wd.width(on and v.power or "100", size), Wd.width(on and v.acc or "100%", size)
    -- (closer together before one of them goes)
    local near = room < mw + pw + aw + size * 0.96
    pw, aw = pw + size * (near and 0.1 or 0.24), aw + size * (near and 0.36 or 0.72)
    if on and not v.power then pw = 0 end
    if room < mw + pw + aw then aw = 0 end
    if room < mw + pw then pw = 0 end
    if room < mw then return end
    if not on then x = x - mw - pw - aw end
    if aw > 0 and v.acc then word(v.acc, x + mw + pw, cy, size, c, "right", aw, nil, false, a) end
    if pw > 0 and v.power then word(v.power, x + mw, cy, size, c, "right", pw, nil, false, a) end
    M.draw(v.class, x + mw / 2, cy + keyDrop, big, (a or 1) * keyE)
  end

  -- ------- the party's balls
  local TOP = { ok = { 0.98, 0.20, 0.22 }, hurt = { 1, 0.70, 0.08 }, out = { 0.42, 0.45, 0.53 } }
  local ballPix = {}
  -- (retro: n dots across, once)
  local function ballImage(st, n)
    local of = sub(ballPix, st)
    if of[n] ~= nil then return of[n] end
    local ok, im = pcall(function()
      local d, top, low, h = love.image.newImageData(n, n), TOP[st], st == "out" and 0.62 or 1, (n - 1) / 2
      d:mapPixel(function(x, y)
        local r = sqrt((x - h) ^ 2 + (y - h) ^ 2)
        if r > h + 0.35 then return 0, 0, 0, 0 end
        if r <= 1.1 then return low, low, low, 1 end
        if r > h - 0.75 or y == h or r < 2.3 then return 0.10, 0.10, 0.16, 1 end
        if y < h then return top[1], top[2], top[3], 1 end
        return low, low, low, 1
      end)
      local i = love.graphics.newImage(d)
      i:setFilter("nearest", "nearest")
      return i
    end)
    of[n] = ok and im or false
    return of[n]
  end
  local function ball(cx, cy, r, st, small)
    local G = love.graphics
    local x, y, p = K.X(cx), K.Y(cy), r * K.sc
    local im = K.retro() and ballImage(st, small and 11 or 13)
    if im then
      local k, n = Wd.texel(), im:getWidth()
      G.setColor(1, 1, 1, 1)
      G.draw(im, Wd.snap(x - n * k / 2), Wd.snap(y - n * k / 2), 0, k, k)
      return
    end
    local top, low = TOP[st], st == "out" and 0.62 or 1
    G.setColor(0.10, 0.11, 0.16, 1)
    G.circle("fill", x, y, p)
    local q = p * 0.84
    G.setColor(top[1], top[2], top[3], 1)
    G.arc("fill", x, y, q, pi, pi * 2)
    G.setColor(low, low, low, 1)
    G.arc("fill", x, y, q, 0, pi)
    G.setColor(0.10, 0.11, 0.16, 1)
    G.rectangle("fill", x - q, y - p * 0.1, q * 2, p * 0.2)
    G.circle("fill", x, y, p * 0.33)
    G.setColor(low, low, low, 1)
    G.circle("fill", x, y, p * 0.19)
  end
  V.ball = ball
  local function row(list, x, y, size, step, right)
    for i = 1, 6 do
      local cx = right and x - (6 - i) * step or x + (i - 1) * step
      if list[i] then ball(cx, y, size / 2, list[i], right)
      else
        if K.retro() then love.graphics.setColor(1, 1, 1, 0.22) else K.col(K.UI.secondary, 0.3) end
        K.box("fill", K.R(cx - 1.1, y - 1.1, 2.2, 2.2), 1.1)
      end
    end
  end

  -- ------- the ground: the whole of the window under the picture, `full` units down to its foot (from `y0`, or 0)
  local C1, C2 = { 0, 0, 0 }, { 0, 0, 0 }
  local COURT, court = 0.46, false   -- (how far down the court's middle is ; one was drawn)
  local function courtR(ph) return min(ph * 0.3, 44) end
  local function ground(m, x0, w, full, ph, tall, y0)
    y0 = y0 or 0
    local G = love.graphics
    local c1, c2 = m.c1, m.c2
    local s = K.retro() and shader("GROUND")
    if s then
      local px = Wd.texel()
      RECT[1], RECT[2], RECT[3], RECT[4] = K.X(x0), K.Y(y0), w * K.sc, full * K.sc
      for i = 1, 3 do C1[i], C2[i] = c1[i] / 255, c2[i] / 255 end
      s:send("px", px)
      s:send("rect", RECT)
      s:send("c1", C1)
      s:send("c2", C2)
      s:send("shift", floor(clock * 5) % 28)
      s:send("dark", K.themeName() == "retro" and 0 or 1)
      s:send("headH", floor((tall and 14 or 11.5) * K.sc / px))
      G.setShader(s)
      G.setColor(1, 1, 1, 1)
      G.rectangle("fill", RECT[1], RECT[2], RECT[3], RECT[4])
      G.setShader()
      return
    end
    -- (HeartGold / SoulSilver: a court with no colour of its own, the same on both sides, its button blinking for a tap)
    local glow = m.scene == "wait" and (m.waiting and K.pulse() or 0.18) or 0
    court = K.court(K.R(x0, y0, w, full), clock, c1[1] / 255, c1[2] / 255, c1[3] / 255, x0 + w / 2, ph * COURT, courtR(ph), glow)
    if court then
      K.scissor()
      K.themeHold(true)
      K.grad(K.R(x0, y0, w, 4), 0, V.SEAM, V.CLEAR, 0.6)
      K.themeHold(false)
      return
    end
    K.backdrop(K.R(x0, y0, w, full), clock, c1[1] / 255, c1[2] / 255, c1[3] / 255, c2[1] / 255, c2[2] / 255, c2[3] / 255)
    K.scissor()
    if K.retro() then return end
    K.ballMark(x0 + w / 2, ph * 0.56, min(ph * 0.6, 78), 0, K.UI.label, 0.045)
    K.themeHold(true)
    K.grad(K.R(x0, y0, w, 4), 0, V.SEAM, V.CLEAR, 1)
    K.themeHold(false)
  end
  V.SEAM, V.CLEAR = { 0, 0, 0, 0.3 }, { 0, 0, 0, 0 }

  -- the buttons' room: its top and height
  local function frame(ph, tall)
    local top, foot = tall and 19 or 14.5, ph - (tall and 11 or 5.5)
    local h = min(foot - top, 114)
    return top + (foot - top - h) * 0.35, h
  end

  -- the Pokémon on FIGHT: its drawn pixels (not its frame's 64 x 64) centred on cx, cy, inside w x h
  local function mon(sp, cx, cy, w, h)
    local D = env.dexSprite
    if not (sp and D) then return end
    local G = love.graphics
    local r = D.measure and D.measure(sp)
    local x0, y0, x1, y1 = -0.4, -0.4, 0.4, 0.4
    if r then x0, y0, x1, y1 = r.fx0, r.fy0, r.fx1, r.fy1 end
    if x1 - x0 < 0.02 or y1 - y0 < 0.02 then x0, y0, x1, y1 = -0.4, -0.4, 0.4, 0.4 end
    local size = min(w / (x1 - x0), h / (y1 - y0), h * 1.5)
    -- (halves of its own pixels, so its art stays crisp)
    local step = 32 / (K.sc * Wd.dpi())
    size = max(step, floor(size / step) * step)
    local foot, aw = cy + (y1 - y0) / 2 * size, (x1 - x0) * size
    if K.retro() then
      -- (standing on a plate, as in the battle)
      local p = Wd.texel()
      local rx, ry = floor(max(aw * 0.75, 16) * K.sc / p), 6
      local bx, by = floor(K.X(cx) / p) * p, floor(K.Y(foot) / p) * p
      for j = -ry, ry do
        local hw = floor(rx * sqrt(max(0, 1 - (j / (ry + 0.5)) ^ 2)))
        if j > ry - 3 then G.setColor(0.45, 0.03, 0.08, keyE) else G.setColor(1, 0.52, 0.42, keyE) end
        G.rectangle("fill", bx - hw * p, by + (j - 1) * p, hw * 2 * p, p)
      end
    else
      G.setColor(0, 0, 0, 0.26 * keyE)
      G.ellipse("fill", K.X(cx), K.Y(foot - 0.6), aw * 0.46 * K.sc, 1.7 * K.sc)
    end
    D.draw(sp, cx - (x0 + x1) / 2 * size, cy - (y0 + y1) / 2 * size, size, clock, 0, 1, keyE, V.shiny == true, nil, true)
    K.rescissor()
  end

  -- ------- FIGHT / BAG / RUN / POKéMON
  local cur               -- (the state being drawn: for the getters below, made once)
  local ORDER = { 2, 3, 4 }
  local function smallLabel(i) return cur.labels[ORDER[i]] end
  -- the last Ball again (src/lastball.lua): its picture, how many are left, the chance it has ; grey while it can't be
  -- thrown. Standing, the words under the picture ; lying, beside it ; f: the words' size. SELECT on it where the
  -- buttons' names are shown
  function V.throwKey(m, o, x, y, w, h, rad, f)
    local c = o.off and GREY or TEAL
    button(m, BALL, x, y, w, h, rad, c)
    local cap = K.hintsShown()
    local lying = w > h * 1.12
    local top = cap and 3.4 * f or 0
    local size = lying and 8.4 * f or min(w * 0.42, (h - top) * 0.33)
    local s = lying and min(w * 0.46, (h - top) * 0.80) or min(w * 0.74, (h - top) * (o.oddsText and 0.54 or 0.64))
    local px, py, cx, cw
    if lying then px, py, cx, cw = x + w * 0.27 - s / 2, y + top + (h - top - s) / 2, x + w * 0.52, w * 0.44
    else px, py, cx, cw = x + (w - s) / 2, y + top + (cap and -0.4 or 1.2) * f, x, w end
    if env.itemIcon then env.itemIcon(o.id, px, py + keyDrop, s, keyE * (o.off and 0.5 or 1)) end
    if lying then
      local cy = y + top + (h - top) / 2
      word(o.text, cx, o.oddsText and cy - size * 0.52 or cy, size, c, "center", cw, cw)
      if o.oddsText then word(o.oddsText, cx, cy + size * 0.58, size * 0.84, c, "center", cw, cw, false, 0.86) end
    else
      local low = y + h - 1.6 * f
      if o.oddsText then
        word(o.oddsText, cx, low - size * 0.40, size * 0.80, c, "center", cw, cw - 3, false, 0.86)
        low = low - size * 0.72
      end
      word(o.text, cx, low - size * 0.46, size, c, "center", cw, cw - 3)
    end
    if cap and keyE > 0.9 then
      K.themeHold(true)
      local wide = K.hintsWidth(CAP_SELECT)
      K.hints(CAP_SELECT, K.R(x + w / 2 - wide / 2 + 1, y - 3.6 + keyDrop, wide + 4, 8), NIGHT)
      K.themeHold(false)
    end
  end

  local function command(m, x0, w, ph, tall)
    local top, h = frame(ph, tall)
    local retro = K.retro()
    local fh, gap = h * 0.54, tall and 8 or 6
    local fw = w - 24
    local safari = m.sp == nil
    -- (the last Ball at FIGHT's right, as wide as the key under it)
    local ball = not safari and m.ball or nil
    if ball then fw = (w - 28) / 3 * 2 + 2 end
    bow(0, WAVE, x0, w)
    button(m, 1, x0 + 12, top, fw, fh, 9, RED, "ball", nil, fh * 1.5, 0.79, 0.52, retro and 0.2 or 0.13)
    word(m.labels[1], x0 + (safari and 12 or 14), top + fh / 2, tall and 27 or 22, RED, "center",
      safari and fw or fw * 0.6, fw * (safari and 0.8 or 0.54), true)
    if not safari then
      mon(m.sp, x0 + 12 + fw * 0.79, top + fh / 2 + keyDrop - (retro and 1.5 or 0), fw * 0.34, fh * 0.76)
    end
    local y, bh, bw = top + fh + gap, h - fh - gap, (w - 28) / 3
    if ball then
      bow(0, WAVE, x0, w)
      V.throwKey(m, ball, x0 + 8 + 2 * (bw + 6), top, bw - 4, fh, 9, tall and 1.35 or 1.15)
    end
    local size = Wd.fit(tall and 11.5 or 10.4, bw - 5, smallLabel, 3)
    local aa = retro and 0.34 or 0.3
    for i = 1, 3 do
      local id = i == 1 and 2 or i == 2 and 4 or 3
      local x = x0 + 8 + (i - 1) * (bw + 6)
      local yy, hh = i == 2 and y + bh * 0.2 or y, i == 2 and bh * 0.8 or bh
      -- (HeartGold / SoulSilver: RUN's at the top of the wave, as tall as the others)
      if K.shape() == "johto" then yy, hh = y, bh end
      bow(WAVE, WAVE * 0.6, x0, w)
      local c = m.dead and m.dead[id] and OFF or i == 1 and GOLD or i == 2 and BLUE or GREEN
      button(m, id, x, yy, bw, hh, 7, c, i == 1 and "pocket" or i == 2 and "run" or "ball", i == 1 and "ITEMS" or nil,
        hh * 1.12, 0.79, 0.66, aa)
      word(m.labels[id], x, yy + hh * 0.5, size, c, "center", bw, bw - 4)
    end
  end

  -- a tag clipped on a button's top right corner, clear of its words
  local function tag(m, k, right, y)
    if not k or m.eff == "off" or enter < 0.75 then return end
    local limited = m.eff ~= "detailed"
    local how = limited and LIMITED[k] or nil
    if limited and not how then return end
    local st = EFF[limited and LIMITED_AS[how] or k]
    if not st then return end
    local s = limited and m.effWords[how] or st[1]
    local size, h = limited and 5 or 6.8, limited and 7.6 or 8.6
    local w = min(Wd.width(s, size), 78) + 6
    local x = right - w + 1.5
    y = y + keyDrop
    K.themeHold(true)
    if K.retro() then
      local p = Wd.texel() / K.sc
      K.col(NIGHT)
      K.box("fill", K.R(x - p, y - p, w + p * 2, h + p * 2))
      K.col(st[2])
      K.box("fill", K.R(x, y, w, h))
      K.col(WHITE, 0.45)
      K.box("fill", K.R(x, y, w, p))
    else
      K.col(NIGHT, 0.3)
      K.slant(K.R(x + 0.5, y + 1, w, h), 2.2)
      K.col(WHITE)
      K.slant(K.R(x - 0.8, y - 0.8, w + 1.6, h + 1.6), 2.4)
      K.col(st[2])
      K.slant(K.R(x, y, w, h), 2.2)
    end
    K.themeHold(false)
    Wd.draw(s, x, y + h / 2, size, nil, "center", w, 78, false, 1, st[3] or WHITE)
  end

  -- two by two over a wide BACK: its top, a button's height and width, the gap, BACK's height ; `more`: a row under it
  local function grid(ph, tall, w, more)
    local top, h = frame(ph, tall)
    local ch, gap = tall and 17 or 12.5, tall and 7 or 5.4
    if more then h = h - ch - gap end
    return top + 1.5, (h - ch - gap * 2 - 1.5) / 2, (w - 22) / 2, gap, ch
  end
  local function back(m, x0, y, w, ch, tall)
    flat()
    button(m, BACK, x0 + 8, y, w - 16, ch, min(7, ch / 2), GREY)
    word(m.back, x0 + 8, y + ch / 2, tall and 9.4 or 8.6, GREY, "center", w - 16, w * 0.6)
  end
  -- BACK, and beside it the gimmick to pick -- lit once it is -- and the way on to the next where there are more
  local dimmed = {}
  local function dim(c)
    local d = dimmed[c]
    if not d then
      d = {}
      for i = 1, 3 do d[i] = c[i] * 0.5 + 34 end
      dimmed[c] = d
    end
    return d
  end
  local function gimKey(m, x, y, gw, ch, tall)
    local g, gap, rad = m.gim, 5, min(7, ch / 2)
    local nw = g.n > 1 and ch * 1.35 or 0
    if nw > 0 then gw = gw - nw - gap end
    local c = g.kind == "tera" and g.type and K.TYPE[g.type] and vib(K.TYPE[g.type]) or GIM[g.kind] or GIM.mega
    local shown = g.on and c or dim(c)
    local tera = g.kind == "tera" and g.type and K.TYPE[g.type]
    flat()
    button(m, GIMMICK, x, y, gw, ch, rad, shown, tera and "type" or "burst", tera and g.type or nil, ch * 1.5, 0.86, 0.5,
      g.on and 0.42 or 0.2, g.on and 0.72 + 0.28 * K.pulse() or nil)
    -- (where the whole of it would be too small to read: MEGA)
    local size = tall and 10 or 9
    local text = m.gimShort and Wd.width(m.gimWord, size) * 0.6 > gw - 10 and m.gimShort or m.gimWord
    word(text, x, y + ch / 2, size, shown, "center", gw, gw - 10, false, g.on and 1 or 0.86)
    if nw > 0 then
      flat()
      button(m, NEXT, x + gw + gap, y, nw, ch, rad, BLUE, "turn", nil, ch * 0.92, 0.5, 0.5, 0.95)
    end
  end
  -- (with a triple or a rotation battle's own keys there: a row of its own where the screen has one, else in line)
  local function gimApart(m, tall) return tall and (m.nExtras or 0) > 0 and m.gim and m.gim.kind ~= nil and not m.from end
  local function backRow(m, x0, y, w, ch, tall)
    local g = m.gim
    if (m.nExtras or 0) > 0 then
      local rad, gap, n = min(7, ch / 2), 5, m.nExtras
      local inLine = g and g.kind and not tall
      local gw = inLine and 46 + (g.n > 1 and ch * 1.35 + gap or 0) or 0
      if inLine then
        gimKey(m, x0 + w - 8 - gw, y, gw, ch, tall)
        w = w - gw - gap
      elseif g and g.kind then gimKey(m, x0 + 8, y + ch + 7, w - 16, ch, tall) end
      local bw = (w - 16 - gap * n) / (n + 1)
      flat()
      button(m, BACK, x0 + 8, y, bw, ch, rad, GREY)
      word(m.back, x0 + 8, y + ch / 2, tall and 9 or 8, GREY, "center", bw, bw - 6)
      for i = 1, n do
        if m.extras[i] ~= "" then
          local x = x0 + 8 + (bw + gap) * i
          flat()
          button(m, 4 + i, x, y, bw, ch, rad, BLUE, "turn", nil, ch * 0.92, 0.88, 0.5, 0.4)
          word(m.extras[i], x, y + ch / 2, tall and 9 or 8, BLUE, "center", bw, bw - 6)
        end
      end
      return
    end
    if not (g and g.kind) or m.from then return back(m, x0, y, w, ch, tall) end
    local rad, gap = min(7, ch / 2), 5
    local bw = (w - 16) * 0.33
    flat()
    button(m, BACK, x0 + 8, y, bw, ch, rad, GREY)
    word(m.back, x0 + 8, y + ch / 2, tall and 9 or 8, GREY, "center", bw, bw - 6)
    gimKey(m, x0 + 8 + bw + gap, y, w - 16 - bw - gap, ch, tall)
  end
  local function moveName(i) return cur.moves[i].n end
  local function moves(m, x0, w, ph, tall)
    local top, mh, mw, gap, ch = grid(ph, tall, w, gimApart(m, tall))
    -- (`low`: a double battle on a shorter screen, or a power-up's row of its own under a triple battle's keys;
    -- `big`: room for the tall screen's sizes, else the name comes down onto its type and PP)
    local low, big = mh < 23, tall and mh >= 29
    local size = Wd.fit(big and 11.4 or low and 8.8 or 10, mw - 10, moveName, m.nMoves)
    local tagY = tall and 2.8 or 3.4
    for i = 1, 4 do
      local x, y = x0 + 8 + ((i - 1) % 2) * (mw + 6), top + floor((i - 1) / 2) * (mh + gap)
      local v = i <= m.nMoves and not m.moves[i].none and m.moves[i] or nil
      if v then
        local c = v.empty and OFF or v.t == 0 and NORMAL or vib(K.TYPE[v.t] or OFF)
        -- (one picked up to go elsewhere stays down)
        button(m, i, x, y, mw, mh, 7, c, "type", v.t, mh * 1.06, 0.80, 0.56, 0.3, nil, m.from == i)
        local a = v.empty and 0.72 or 1
        -- (its type over its name, where there's room for three lines ; else its colour and picture say it)
        local three = mh >= 27
        word(v.n, x + 5.5, y + mh * (three and 0.47 or low and 0.39 or 0.44), size, c, nil, nil, mw - 9, false, a)
        local by = y + mh - (big and 7.4 or low and 4.6 or 5.4)
        local pw = Wd.width(v.pp, 6.8)
        if three or not v.class then word(v.tn, x + 5.5, three and y + (big and 7 or 5.6) or by, three and 5 or 6, c, nil, nil, max(20, mw - 15 - pw), false, a * (three and 0.86 or 1)) end
        V.facts(v, x + 5.5, by, 6.2, c, mw - 15 - pw, a, true)
        word(v.pp, x, by, 6.8, c, "right", mw - 6, nil, false, a)
        if not m.from then tag(m, v.k, x + mw, y - tagY) end
      else
        if K.retro() then K.panel(K.R(x, y, mw, mh), "sunk") else K.glass(K.R(x, y, mw, mh), 7, 0.22) end
      end
    end
    backRow(m, x0, top + (mh + gap) * 2, w, ch, tall)
  end
  local function target(m, x0, w, ph, tall)
    local top, mh, mw, gap, ch = grid(ph, tall, w)
    -- (three a side: narrower, the picture over the name)
    local cols = m.cols or 2
    local three = cols == 3
    if three then mw = (w - 26) / 3 end
    for i = 1, cols * 2 do
      local v = m.targets[i]
      local x, y = x0 + 8 + ((i - 1) % cols) * (mw + (three and 5 or 6)), top + floor((i - 1) / cols) * (mh + gap)
      if v.n then
        local c = v.on and (v.foe and RED or BLUE) or OFF
        button(m, v.on and i or nil, x, y, mw, mh, 7, c, "ball", nil, mh * 1.2, 0.84, 0.6, 0.13)
        if env.monIcon and v.sp then env.monIcon(v.sp, three and x + mw / 2 - 11 or x + 3, three and y + (mh - 8) / 2 - 12.5 + keyDrop or y + mh / 2 - 14 + keyDrop, three and 22 or 25, 0, 1, 1, 1, (v.on and 1 or 0.45) * keyE) end
        if three then word(v.n, x, y + mh - 6, 7.4, c, "center", mw, mw - 6, false, v.on and 1 or 0.6)
        else word(v.n, x + 29, y + mh / 2, 9.6, c, nil, nil, mw - 35, false, v.on and 1 or 0.6) end
        if v.on then tag(m, v.k, x + mw, y - 2.8) end
      elseif K.retro() then K.panel(K.R(x, y, mw, mh), "sunk")
      else K.glass(K.R(x, y, mw, mh), 7, 0.22) end
    end
    back(m, x0, top + (mh + gap) * 2, w, ch, tall)
  end
  local function choiceWord(i) return cur.choices[i] end
  local TWO, MANY = { GREEN, RED }, { BLUE, GREEN, GOLD, RED, GREY, BLUE }
  local function choice(m, x0, w, ph, tall)
    local top, h = frame(ph, tall)
    local n = m.nChoices
    if n <= 2 then
      local bw = (w - 32) / 2
      h = h * 0.74
      local y = top + (tall and 14 or 8)
      local size = Wd.fit(tall and 22 or 19, bw - 12, choiceWord, n)
      for i = 1, n do
        local x, c = x0 + 12 + (i - 1) * (bw + 8), TWO[i]
        bow(0, WAVE, x0, w)
        button(m, i, x, y, bw, h, 9, c, "ball", nil, h * 1.1, 0.78, 0.64, 0.16)
        word(m.choices[i], x, y + h / 2, size, c, "center", bw, bw - 10, true)
      end
      return
    end
    local rows, gap = math.ceil(n / 2), tall and 6 or 4
    local bh, bw = (h - gap * (rows - 1)) / rows, (w - 22) / 2
    local size = Wd.fit(tall and 11 or 9.4, bw - 10, choiceWord, n)
    for i = 1, n do
      local x, y, c = x0 + 8 + ((i - 1) % 2) * (bw + 6), top + floor((i - 1) / 2) * (bh + gap), MANY[(i - 1) % 6 + 1]
      button(m, i, x, y, bw, bh, 7, c)
      word(m.choices[i], x, y + bh / 2, size, c, "center", bw, bw - 8)
    end
  end
  local DUSK = { 60, 50, 60 }
  local function wait(m, x0, w, ph, tall)
    local cy = ph * 0.53
    local ink = K.pale() and not K.retro() and DUSK or WHITE
    local wy = cy + (tall and 31 or 23)
    if court then wy = ph * COURT + courtR(ph) + (tall and 13 or 11)
    else
      K.themeHold(true)
      K.ballMark(x0 + w / 2, cy, tall and 21 or 16, clock * 0.6, ink, m.waiting and 0.4 or 0.22)
      K.themeHold(false)
    end
    if m.waiting then
      Wd.draw(m.cut and m.skip or m.tap, x0, wy, 7, nil, "center", w, w - 20, false, 0.62 + 0.18 * K.pulse(), ink)
    end
    hit(ALL, bounds[1], bounds[2], bounds[3], bounds[4])
  end
  local SCENES = { command = command, moves = moves, target = target, choice = choice, wait = wait }

  local VP = { width = 0, height = 0, area = nil }
  function V.draw(G, vp, area, m, t)
    cur, clock, nHits, nKey = m, t, 0, 0
    enter = m.enter or 1
    VP.width, VP.height, VP.area = vp.width, vp.height, area
    local pw, ph = K.frame(G, VP, PAGE, t)
    keyDrop, keyE = 0, 1
    local tall, retro = ph > TALL, K.retro()
    bounds[1], bounds[2], bounds[3], bounds[4] = 0, area[2], vp.width, vp.height - area[2]
    -- (the ground runs the window's whole width and past the last safe row; the buttons stay in the middle)
    local sc = K.sc
    ground(m, -K.ox / sc, vp.width / sc, (vp.height - K.oy) / sc, ph, tall)
    local w = min(pw, CONTENT)
    local x0 = (pw - w) / 2
    -- (the sweep, d of its way: window units along the same slant for every button)
    local lean = retro and 0.5 or 0.55
    sweepAt = m.sweep and K.X(x0) + K.Y(0) * lean + (-40 + m.sweep * (w + ph * lean + 90)) * sc or -1e5
    local hy = tall and (retro and 6.2 or 9) or (retro and 5 or 7)
    if m.mine and m.balls ~= false then row(m.mine, x0 + 13, hy, 7.6, 9.8) end
    if m.foes then row(m.foes, x0 + w - 13, hy, 5.8, 7.8, true) end
    -- (between the balls: a double battle's second Pokémon's way back to the first one's turn, and what START does)
    if m.scene == "command" and (m.canBack or m.aux) then
      local both = m.canBack and m.aux
      local bw = both and 26 or 34
      local x = x0 + (m.foes and w - 85 or w / 2) - (both and bw + 1.5 or bw / 2)
      if not m.foes then x = min(x, x0 + w - 8 - (both and bw * 2 + 3 or bw)) end
      if m.canBack then
        button(m, BACK, x, hy - 5, bw, 10, 5, GREY)
        word(m.back, x, hy, 6.4, GREY, "center", bw, bw - 4)
        x = x + bw + 3
      end
      if m.aux then
        button(m, AUX, x, hy - 5, bw, 10, 5, GREY)
        word(m.aux, x, hy, 6.4, GREY, "center", bw, bw - 4)
      end
      nKey = 0
    elseif m.scene == "moves" and m.hold then
      keyDrop, keyE = 0, 1
      Wd.draw(m.hold, x0 + 62, hy, 4.6, nil, "center", w - 112, w - 114, false, 0.62, retro and WHITE or K.UI.label)
    end
    SCENES[m.scene](m, x0, w, ph, tall)
    V.sc, V.pw, V.ph = sc, pw, ph
  end

  function V.begin(G, vp, area, m, t, page)
    cur, clock, nHits, nKey = m, t, 0, 0
    enter = m.enter or 1
    VP.width, VP.height, VP.area = vp.width, vp.height, area
    local pw, ph = K.frame(G, VP, page or PAGE, t)
    keyDrop, keyE = 0, 1
    local lean = K.retro() and 0.5 or 0.55
    sweepAt = m.sweep and K.X(0) + K.Y(0) * lean + (-40 + m.sweep * (pw + ph * lean + 90)) * K.sc or -1e5
    return pw, ph
  end
  V.button, V.word, V.ground, V.hit, V.flat, V.bow = button, word, ground, hit, flat, bow
  -- (another drawing's own frame, its units already set: only the buttons begun again)
  function V.reset(m, t)
    cur, clock, nHits, nKey, enter = m, t, 0, 0, m.enter or 1
    keyDrop, keyE, sweepAt = 0, 1, -1e5
  end
  function V.clear() nHits = 0 end
  function V.setBounds(x, y, w, h) bounds[1], bounds[2], bounds[3], bounds[4] = x, y, w, h end
  -- (how far down the last button's words go with it, and how clear it is)
  function V.key() return keyDrop, keyE end
  function V.plain() keyDrop, keyE = 0, 1 end

  function V.inside(x, y)
    return x >= bounds[1] and y >= bounds[2] and x < bounds[1] + bounds[3] and y < bounds[2] + bounds[4]
  end
  function V.hitAt(x, y)
    for i = nHits, 1, -1 do
      local r = hits[i]
      if x >= r[1] and y >= r[2] and x < r[1] + r[3] and y < r[2] + r[4] then return r[5] end
    end
    return nil
  end
  -- (a button's middle, by its id: the tests and drivers)
  function V.at(id)
    for i = 1, nHits do
      local r = hits[i]
      if r[5] == id then return r[1] + r[3] / 2, r[2] + r[4] / 2 end
    end
  end
  function V.flush()
    Wd.flush()
    for _, ids in pairs(arts) do
      for _, of in pairs(ids) do for n, c in pairs(of) do c:release() of[n] = nil end end
    end
    if blank then blank:release() blank = nil end
  end
  return V
end
