-- The Prize Center: the Casino's prize counter, where Rocket Tickets buy prizes (the list and the trade are
-- src/slots.lua's: Sl.prizes / Sl.redeem / Sl.refresh; the limited ones change at local midnight).
--
-- The show: an arcade's prize counter. Behind it a lit wall of shelves, a prize in each cubby with its price on a
-- ticket tag (the limited ones first, in a violet light; one already claimed dimmed under a red CLAIMED); in front
-- the counter, its glass front lit and the Prize Center's sign on it in bulbs, the ticket counter's readout on top,
-- and the clerk behind it (the game's own clerk sprite, env.clerk) saying what's going on in a bubble: a hop for a
-- prize handed over, a shake of the head for one the tickets don't reach. The chosen prize stands in a lit display
-- case beside the counter on a turning stand, big, in its rarity's light (rays behind the best), its card under it:
-- the name, the rarity, the level, the limited ones' time left, its words, the tickets towards it and Redeem.
--   buttons  the pad along the wall, A redeem, B back (to where the Prize Center was opened from)
--   touch    a prize (again: redeem it), Redeem, the clerk; the wheel or a drag along the wall scrolls it
--
--   window(ctx, env) -> win (hosted by src/apps/casino.lua; env.slots is the model)
-- Hit args 5000..5901. Every sound it plays is queued as it opens (env.prewarm). Nothing in a draw makes a table, a
-- closure or a string: words are made when they change (a line said, the minute the limited ones change).

local floor, max, min, sin, cos, abs, pi, ceil = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi, math.ceil

local SOUNDS = { { 2, { "SE_SELECT", "SE_FAILURE", "SE_VEND" } }, { 3, { "SE_SHINY" } } }
-- hit args
local CELL, REDEEM, CLERK = 5000, 5900, 5901   -- CELL + the prize's place in the list
-- the prizes' rarity, by what they cost: its colour
local RARITY = {
  { upto = 12, key = "slots.rarity1", c = { 120, 170, 210 } },
  { upto = 45, key = "slots.rarity2", c = { 70, 150, 255 } },
  { upto = 75, key = "slots.rarity3", c = { 170, 90, 255 } },
  { upto = 99999, key = "slots.rarity4", c = { 252, 196, 40 } },
}
local HINTS = { { "A", "hint.redeem" }, { "+", "hint.choose" }, { "B", "hint.back" } }
local SAY_T = 4.2        -- seconds a line stays in the bubble
local CONF_N = 64        -- the confetti's pool
-- the room's colours
local WALL_TOP, WALL_FOOT = { 46, 26, 78 }, { 22, 12, 42 }
local CUBBY, CUBBY_HI = { 16, 9, 32 }, { 64, 40, 104 }
local SHELF_TOP, SHELF_FOOT, NEON = { 196, 146, 96 }, { 104, 62, 34 }, { 90, 220, 255 }
local STAFF_TOP, STAFF_FOOT = { 30, 16, 52 }, { 16, 8, 30 }
local DESK_TOP, DESK_FOOT, DESK_EDGE = { 66, 30, 92 }, { 26, 10, 44 }, { 255, 196, 70 }
local TAG, TAG_INK, SOLD = { 255, 246, 220 }, { 60, 36, 10 }, { 214, 36, 56 }
local BUBBLE, BUBBLE_INK = { 255, 255, 255 }, { 34, 30, 48 }
local LCD, LCD_INK = { 20, 36, 26 }, { 120, 255, 160 }
local CONFETTI = { { 252, 204, 60 }, { 232, 40, 72 }, { 70, 150, 255 }, { 255, 92, 170 }, { 80, 220, 230 }, { 64, 214, 122 },
                   { 170, 90, 255 }, { 255, 255, 255 } }

local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Sl, T = env.K, env.slots, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  local C = Ck.C
  local W = { title = "Prize Center", look = Ck.STAGE.prizes or Ck.STAGE.lobby }
  local function session() return ctx.session or (env.session and env.session()) end
  local function now() return env.now and env.now() or 0 end
  local se = Ck.se
  if env.prewarm then
    for _, group in ipairs(SOUNDS) do pcall(env.prewarm, group[2], group[1]) end
  end
  local function G() return K.graphics() end
  local numText = K.textCache(function(n) return tostring(n) end)
  local levelText = K.textCache(function(n) return T.f("boxes.level", n) end)
  local progressText = K.textCache(function(k) return tostring(floor(k / 100000)) .. " / " .. tostring(k % 100000) end)

  local st = {
    cursor = 1, top = 0, free = false, cols = 4, rows = 2, say = nil, sayAt = -10, sayW = 0, sayN = 1, sayOf = nil,
    sayTS = 0, mood = nil, moodAt = -10, redeemAt = -10, redeemId = nil, shinyAt = false, limitAt = 0, limitText = nil,
    limitKey = nil, openedAt = now(), lineTS = 0, lineSc = 0, lineH = 4,
  }
  W.state = st
  -- the motion (numbers only): the highlight gliding along the wall, the wall's scroll easing, when the chosen prize
  -- last changed (its pop in the case)
  local mv = { lastT = false, dt = 0, cx = false, cy = false, top = 0, cursor = false, curAt = -10 }
  -- the layout, filled each frame (numbers)
  local L = { wx = 0, wy = 0, ww = 0, wh = 0, cw = 20, ch = 24, px = 0, py = 0 }
  -- the confetti: a fixed pool
  local P = {}
  for i = 1, CONF_N do P[i] = { live = false, x = 0, y = 0, vx = 0, vy = 0, t0 = 0, life = 1, c = 1, spin = 0 } end

  local function prizes() return Sl.prizes() end
  local function rarityOf(p)
    for _, r in ipairs(RARITY) do if p.cost <= r.upto then return r end end
    return RARITY[#RARITY]
  end

  -- what the clerk says (from actions only: the words are made here, never in a draw), and how
  local function say(text, mood, sound)
    st.say, st.sayAt, st.sayOf = text, now(), nil
    st.mood, st.moodAt = mood, now()
    if sound then se(sound) end
  end
  -- (the limited ones: made again when the day turns, looked at once a second; the time to the next change, its
  -- words made when the minute changes)
  local function limitTick(force)
    if not Sl.refresh then return end
    local t = now()
    if not force and t < st.limitAt then return end
    st.limitAt = t + 1
    local left = Sl.refresh(session(), os.time())
    if not left then return end
    local hrs, mins = floor(left / 3600), floor(left % 3600 / 60)
    local key = hrs * 60 + mins
    if key ~= st.limitKey then
      st.limitKey = key
      st.limitText = T.f("slots.limitedIn", hrs > 0 and T.f("slots.hm", hrs, mins) or T.f("slots.m", max(1, mins)))
    end
  end

  -- the chosen prize kept in view on the wall, unless the wall was scrolled by hand since the last press
  local function follow(force)
    if force then st.free = false end
    local n = #prizes()
    st.cursor = max(1, min(st.cursor, max(1, n)))
    local rows = max(1, ceil(n / st.cols))
    if not st.free then
      local row = floor((st.cursor - 1) / st.cols)
      if row >= st.top + st.rows then st.top = row - st.rows + 1 end
      if row < st.top then st.top = row end
    end
    st.top = max(0, min(st.top, max(0, rows - st.rows)))
  end
  local function choose(i)
    local list = prizes()
    if not list[i] or i == st.cursor then return false end
    st.cursor = i
    follow(true)
    se("SE_SELECT")
    local p = list[i]
    if p.limited and not p.claimed and now() - st.sayAt > 2 then say(T("prizes.say.limited"), nil) end
    return true
  end

  local function confetti(x, y)
    local made = 0
    for i = 1, CONF_N do
      local p = P[i]
      if not p.live then
        local a = (i / CONF_N) * pi * 2 + sin(i * 3.3) * 0.3
        local v = 30 + (i * 29 % 45)
        p.live, p.x, p.y, p.vx, p.vy, p.t0 = true, x, y, cos(a) * v, sin(a) * v - 25, now()
        p.life, p.c, p.spin = 1.4 + (i % 5) * 0.12, i % #CONFETTI + 1, i % 7
        made = made + 1
        if made >= 56 then break end
      end
    end
  end

  local function redeem()
    local list = prizes()
    local p = list[st.cursor]
    if not p then return end
    if p.claimed then return say(T("prizes.say.claimed"), "shake", "SE_FAILURE") end
    local have = Sl.tickets()
    if have < p.cost then return say(T.f("prizes.say.short", numText(p.cost - have)), "shake", "SE_FAILURE") end
    local ok, where = Sl.redeem(session(), st.cursor)
    if not ok then return say(T("reason.slots." .. tostring(where)), "shake", "SE_FAILURE") end
    if env.pad and env.pad.transfer then
      if p.kind == "mon" then pcall(env.pad.transfer, p.id, "in", "ball") else pcall(env.pad.transfer, p.id, "in") end
    end
    st.redeemAt, st.redeemId = now(), st.cursor
    st.shinyAt = now() + 0.35
    confetti(L.px, L.py)
    local key = where == "party" and "slots.toParty" or (where == "pc" and "slots.toPc" or "slots.toBag")
    say(T.f(key, p.name), "hop", "SE_VEND")
  end

  -- ------- buttons and touch

  function W.input(input, nav)
    if input:wasPressed("b") then return false end
    local n = #prizes()
    local c = st.cursor
    if nav.left then c = c - 1
    elseif nav.right then c = c + 1
    elseif nav.up then c = c - st.cols
    elseif nav.down then c = c + st.cols end
    if c ~= st.cursor then
      if c >= 1 and c <= n then choose(c)
      elseif nav.down and c > n and floor((n - 1) / st.cols) > floor((st.cursor - 1) / st.cols) then choose(n) end
    end
    if input:wasPressed("a") then redeem() end
    return true
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if arg == REDEEM then return redeem() end
    if arg == CLERK then return say(T("prizes.say.hello"), "hop") end
    if arg > CELL and arg <= CELL + #prizes() then
      local i = arg - CELL
      if i == st.cursor then return redeem() end
      choose(i)
    end
  end

  function W.scroll(dy)
    local n = #prizes()
    local rows = max(1, ceil(n / st.cols))
    st.free = true
    st.top = max(0, min(max(0, rows - st.rows), st.top - dy / max(1, L.ch)))
  end

  function W.hints() return T.list(HINTS) end
  function W.live() return now() - st.redeemAt < 1.4 end
  function W.close() end

  -- ------- drawing (no tables made here)

  -- a Rocket Ticket: a gold stub with notched ends
  local function ticket(x, y, s, bg, a)
    a = a or 1
    K.col(C.gold, a)
    K.box("fill", K.R(x, y, s * 1.5, s), s * 0.15)
    local g = G()
    K.col(bg or C.bg, a)
    g.circle("fill", K.X(x), K.Y(y + s / 2), s * 0.22 * K.sc)
    g.circle("fill", K.X(x + s * 1.5), K.Y(y + s / 2), s * 0.22 * K.sc)
    K.col(C.goldDark, a)
    K.box("fill", K.R(x + s * 0.45, y + s * 0.2, s * 0.6, s * 0.6), s * 0.1)
  end

  -- a prize's picture: a Pokémon's icon (its two frames stepping while chosen) or picture, an item's
  local function picture(p, cx, cy, size, big, a, clock)
    if p.kind == "mon" then
      if big and env.monPic and env.monPic(p.id, cx - size / 2, cy - size / 2, size, a) then
        K.rescissor()
        return
      end
      K.rescissor()
      if env.monIcon then
        local frame = (big or p == prizes()[st.cursor]) and floor(clock * 4) % 2 or 0
        local ok, drawn = pcall(env.monIcon, p.id, cx - size / 2, cy - size / 2, size, frame, 1, 1, 1, a)
        if ok and drawn ~= false then return end
      end
      -- (no menu icon -- a species from another mod: its picture, smaller)
      if not big and env.monPic then
        env.monPic(p.id, cx - size * 0.45, cy - size * 0.45, size * 0.9, a)
        K.rescissor()
      end
    elseif env.itemIcon then
      local s = size * 0.8
      pcall(env.itemIcon, p.id, cx - s / 2, cy - s / 2, s, a)
    end
  end

  -- the wall: a cubby for each prize on lit shelves, its price on a tag; the chosen one in a gold frame
  local function drawWall(x, y, w, h, clock)
    local list = prizes()
    local n = #list
    local g = G()
    K.shadow(K.R(x, y, w, h), 2.4, 1, 0.35)
    K.grad(K.R(x, y, w, h), 2.4, WALL_TOP, WALL_FOOT)
    -- (the panels' seams and a light from above)
    for i = 1, 3 do
      K.col(C.black, 0.18)
      K.box("fill", K.R(x + w * i / 4 - 0.2, y + 1, 0.4, h - 2), 0)
    end
    Ck.glow(x + w / 2, y, w * 0.55, h * 0.35, C.goldTop, 0.14)
    local cols = max(2, floor((w - 4) / 21))
    local cw = (w - 4) / cols
    local ch = min(30, max(22, cw * 1.18))
    local rows = max(1, floor((h - 2) / ch))
    -- (a second row whenever the wall is tall enough for two short ones: one tall row hides most of the prizes)
    if rows == 1 and h - 2 >= 40 then rows = 2 end
    ch = (h - 2) / rows
    st.cols, st.rows = cols, rows
    follow()
    L.wx, L.wy, L.ww, L.wh, L.cw, L.ch = x, y, w, h, cw, ch
    mv.top = mv.lastT and K.approach(mv.top, st.top, mv.dt, 16) or st.top
    local clip = K.R(x + 1, y + 1, w - 2, h - 2)
    K.scissor(clip)
    local first = max(0, floor(mv.top)) * cols + 1
    local last = min(n, (floor(mv.top) + rows + 1) * cols)
    local since = clock - st.openedAt
    -- (the shelves: a plank under each row, its front edge lit)
    for r = floor(mv.top), floor(mv.top) + rows do
      local sy = y + 1 + (r - mv.top + 1) * ch - 2.4
      if sy > y and sy < y + h + 2 then
        K.grad(K.R(x + 1, sy, w - 2, 2.4), 0.4, SHELF_TOP, SHELF_FOOT)
        K.col(NEON, 0.55 + 0.15 * sin(clock * 2 + r))
        K.box("fill", K.R(x + 1, sy + 1.9, w - 2, 0.5), 0)
      end
    end
    for i = first, last do
      local p = list[i]
      local col, row = (i - 1) % cols, floor((i - 1) / cols)
      local bx, by = x + 2 + col * cw, y + 1 + (row - mv.top) * ch
      local cb = K.R(bx + 0.8, by + 0.8, cw - 1.6, ch - 3.8)
      local e = K.stagger(since, i - first, 0.02, 0.3)
      K.rise(e, 4)
      local rar = rarityOf(p)
      local can = p.cost <= Sl.tickets() and not p.claimed
      -- (the cubby: dark, lit in the rarity's colour from inside; a limited one violet)
      K.grad(cb, 1.4, CUBBY_HI, CUBBY)
      Ck.glow(cb[1] + cb[3] / 2, cb[2] + cb[4] * 0.45, cb[3] * 0.45, cb[4] * 0.4, p.limited and C.violetHi or rar.c,
              p.claimed and 0.06 or 0.2)
      if p.limited then K.ring(cb, 1.4, C.violetHi, p.claimed and 0.3 or 0.8, 0.4) end
      local ps = min(cb[3] - 3, cb[4] - 7.5)
      local bob = (i == st.cursor) and sin(clock * 5) * 0.5 or 0
      picture(p, cb[1] + cb[3] / 2, cb[2] + 1.2 + ps / 2 + bob, ps, false, (p.claimed and 0.35 or 1) * K.getFade(), clock)
      -- (the tag: the price on a paper tag; a claimed one: CLAIMED across it in red)
      local tg = K.R(cb[1] + 1.2, cb[2] + cb[4] - 5.6, cb[3] - 2.4, 4.6)
      if p.claimed then
        K.col(SOLD, 0.9)
        K.box("fill", tg, 1)
        local word = T("slots.claimed")
        K.bold(word, tg[1], tg[2] + 0.5, K.fit(word, 3.2, tg[3] - 1), C.white, "center", tg[3])
      else
        K.col(TAG, can and 1 or 0.7)
        K.box("fill", tg, 1)
        local tt = numText(p.cost)
        local fs = K.fit(tt, 3.4, tg[3] - 6)
        local tw = K.width(tt, fs) + 5
        ticket(tg[1] + (tg[3] - tw) / 2, tg[2] + 1.2, 2.2, TAG, can and 1 or 0.6)
        K.bold(tt, tg[1] + (tg[3] - tw) / 2 + 4, tg[2] + 0.45 + (3.4 - fs) * 0.5, fs, TAG_INK, nil, nil, can and 1 or 0.6)
      end
      if p.limited and not p.claimed then K.sparkle(cb[1] + cb[3] - 1.6, cb[2] + 1.6, 1 + 0.5 * abs(sin(clock * 3 + i)), C.violetHi, 0.9) end
      K.settle(e)
      K.addHit(cb, "win", CELL + i, clip)
    end
    -- (the chosen cubby: a gold frame gliding to it, a light down it)
    if n > 0 then
      local col, row = (st.cursor - 1) % cols, floor((st.cursor - 1) / cols)
      mv.cx = mv.cx and K.approach(mv.cx, col, mv.dt, 20) or col
      mv.cy = mv.cy and K.approach(mv.cy, row, mv.dt, 20) or row
      local hb = K.R(x + 2 + mv.cx * cw + 0.4, y + 1 + (mv.cy - mv.top) * ch + 0.4, cw - 0.8, ch - 3)
      Ck.glow(hb[1] + hb[3] / 2, hb[2] + hb[4] / 2, hb[3] * 0.7, hb[4] * 0.6, C.goldTop, 0.18 + 0.06 * sin(clock * 4))
      K.shine(hb, 1.6, 0.14)
      Ck.focus(hb, 1.6)
    end
    K.scissor(nil)
    K.scrollbar(x + w - 1.6, y + 1, h - 2, mv.top, rows, max(rows, ceil(n / cols)))
    K.ring(K.R(x, y, w, h), 2.4, C.gold, 0.4, 0.4)
  end

  -- the clerk: the game's sprite at whole pixels, behind the counter; a hop for a prize handed over, a shake of the
  -- head for a no, a look along the wall now and then, a nod while a line is new
  -- (sized to the staff's strip, waist up: the figure's rows in its frame are measured once per sprite -- the
  -- games' and the sprite mods' frames differ: Gen 3's figure is rows 11 to 30 of 32, a Game Boy one fills its 16
  -- -- and its last quarter goes behind the counter)
  local figure = setmetatable({}, { __mode = "k" })
  local function figureOf(spr, sw0, sh0)
    local f = figure[spr]
    if f then return f end
    local tall = sh0 > sw0 * 1.5
    f = { top = tall and floor(sh0 * 11 / 32) or 0, bottom = tall and floor(sh0 * 31 / 32) or sh0 }
    local g = G()
    local okC, cv = pcall(g.newCanvas or error, sw0, sh0, { dpiscale = 1 })   -- (its pixels are read)
    if okC and cv and cv.newImageData and g.push then
      g.push("all")
      local drawn = pcall(function()
        g.setCanvas(cv)
        g.origin()
        g.clear(0, 0, 0, 0)
        g.setColor(1, 1, 1, 1)
        g.draw(spr.image, spr.quads[0], 0, 0)
      end)
      g.pop()
      K.rescissor()
      local ok, data = false, nil
      if drawn then ok, data = pcall(cv.newImageData, cv) end
      if ok and data and data.getPixel then
        local first, last
        for yy = 0, sh0 - 1 do
          for xx = 0, sw0 - 1 do
            local _, _, _, a = data:getPixel(xx, yy)
            if a > 0.5 then
              first, last = first or yy, yy
              break
            end
          end
        end
        if first then f.top, f.bottom = first, last + 1 end
      end
    end
    figure[spr] = f
    return f
  end
  local function drawClerk(cx, top, counterY, clock)
    local spr = env.clerk and env.clerk()
    local sw0, sh0 = spr and (spr.width or spr.w), spr and (spr.height or spr.h)
    if not (spr and spr.image and spr.quads and sw0 and sh0) then return counterY - (counterY - top) * 0.7, 4 end
    local g = G()
    local fig = figureOf(spr, sw0, sh0)
    local fh = max(1, fig.bottom - fig.top)
    local empty, hide = fig.top, sh0 - fig.bottom + fh * 0.25
    local px = max(1, floor((counterY - top) * K.sc / (sh0 - empty - hide) + 0.5))
    local foot = counterY + hide * px / K.sc
    local t = now() - st.moodAt
    local frame, flip, lift = 0, false, 0
    if st.mood == "hop" and t < 0.7 then
      lift = abs(sin(t / 0.35 * pi)) * 2.4 * (1 - t / 1.4)
    elseif st.mood == "shake" and t < 0.6 then
      frame, flip = 2, floor(t / 0.12) % 2 == 1
    else
      local q = clock % 9
      if q > 6.4 and q < 7.3 then frame = 2 elseif q >= 7.3 and q < 8.2 then frame, flip = 2, true end
    end
    if frame >= (spr.frameCount or 1) or not spr.quads[frame] then frame, flip = 0, false end
    local sw, sh = sw0 * px, sh0 * px
    local nod = (now() - st.sayAt < 0.8 and floor(clock * 7) % 2 == 1) and px or 0
    local X = floor(K.X(cx) - sw / 2 + 0.5)
    local Y = floor(K.Y(foot - lift) - sh + 0.5) + nod
    g.setColor(1, 1, 1, K.getFade())
    if flip then g.draw(spr.image, spr.quads[frame], X + sw, Y, 0, -px, px)
    else g.draw(spr.image, spr.quads[frame], X, Y, 0, px, px) end
    local hitTop = max(top, foot - sh / K.sc)
    K.addHit(K.R(cx - sw / K.sc / 2, hitTop, sw / K.sc, counterY - hitTop), "win", CLERK)
    return foot - (sh0 - empty) * px / K.sc * 0.76, sw / K.sc * 0.4
  end

  -- what the clerk says: a white bubble by the head, its tail to the clerk, as tall as its lines (measured when the
  -- line or the size changes), fading after a while
  local function drawBubble(hx, hy, room, clock)
    local text = st.say
    local age = now() - st.sayAt
    if not text or age > SAY_T or room < 24 then return end
    local a = min(1, age / 0.15) * min(1, (SAY_T - age) / 0.4)
    local size = 3.6
    local bw = min(room, max(24, K.width(text, size) + 7))
    if st.sayOf ~= text or st.sayTS ~= K.textScale() or st.sayW ~= bw then
      local f = K.font(size * K.textScale() * K.sc)
      local ok, _, lines = pcall(f.getWrap, f, text, (bw - 6) * K.sc)
      st.sayOf, st.sayTS, st.sayW = text, K.textScale(), bw
      st.sayN = ok and type(lines) == "table" and max(1, #lines) or 2
    end
    local bh = 3.4 + st.sayN * K.lineH(size) * 1.2
    local pop = age < 0.25 and 0.85 + 0.15 * K.outBack(age / 0.25) or 1
    local by = hy - bh * 0.5
    local f0 = K.getFade()
    K.setFade(f0 * a)
    local g = G()
    K.col(C.black, 0.3)
    K.box("fill", K.R(hx + 0.5, by + 0.8, bw * pop, bh), 3)
    K.col(BUBBLE)
    K.box("fill", K.R(hx, by, bw * pop, bh), 3)
    g.polygon("fill", K.X(hx + 0.4), K.Y(hy - 1.6), K.X(hx + 0.4), K.Y(hy + 1.6), K.X(hx - 2.6), K.Y(hy + 0.4))
    if pop >= 1 then K.text(text, hx + 3, by + 1.6, size, BUBBLE_INK, "left", bw - 6) end
    K.setFade(f0)
  end

  -- the counter: the staff's side (a dark strip, the clerk from the chest up), its lit top, the glass front with the
  -- sign in bulbs, the ticket counter's readout on top
  local function drawCounter(x, y, w, up, h, clock)
    K.grad(K.R(x, y, w, up), 0, STAFF_TOP, STAFF_FOOT)
    local cx = x + min(20, w * 0.16)
    -- (the clerk stands behind the counter, seen from the waist up: the head just under the wall's foot, the rest
    -- hidden by the counter's front, drawn after; a light on them from above)
    Ck.glow(cx, y + up * 0.55, 16, up * 0.6, C.goldTop, 0.16)
    local headY, half = drawClerk(cx, y + 2.5, y + up, clock)
    -- (the ticket counter: a small machine on the top, its readout the tickets there are)
    local mw, mh = 15, 9
    local mx, my = x + w - mw - 3, y + up - mh + 0.8
    K.shadow(K.R(mx, my, mw, mh), 1.2, 0.8, 0.3)
    K.grad(K.R(mx, my, mw, mh), 1.2, C.greyTop, C.greyDark)
    K.col(LCD)
    local lb = K.R(mx + 1.2, my + 1.2, mw - 2.4, 4)
    K.box("fill", lb, 0.6)
    local tt = numText(Sl.tickets())
    K.text(tt, lb[1], lb[2] + 0.4, K.fit(tt, 3, lb[3] - 1), LCD_INK, "right", lb[3] - 0.6)
    K.col(C.black, 0.5)
    K.box("fill", K.R(mx + 3, my + mh - 2.6, mw - 6, 1), 0.4)
    ticket(mx + mw / 2 - 2.2, my + mh - 3.4 + sin(clock * 3) * 0.3, 2.6, C.greyDark)
    -- (the top: a lit edge; the front: glass, the sign)
    local fy = y + up
    K.col(DESK_EDGE)
    K.box("fill", K.R(x, fy, w, 1.2), 0.4)
    K.grad(K.R(x, fy + 1.2, w, h - 1.2), 0, DESK_TOP, DESK_FOOT)
    Ck.pane(K.R(x + 2, fy + 2.6, w - 4, h - 4.2), 1.6, 0.08, 0.35)
    for i = 0, 5 do
      local lx = x + 2 + (w - 4) * (i + 0.5) / 6
      Ck.glow(lx, fy + h - 2, 3, 2, i % 2 == 0 and NEON or C.pink, 0.3 + 0.2 * sin(clock * 3 + i * 1.3))
    end
    local word = T("casino.game.prizes")
    local sw = min(w - 8, K.width(word, 4.4) + 18)
    local sh = min(8, h - 3.5)
    if sh >= 6 then Ck.sign(word, x + (w - sw) / 2, fy + (h - sh) / 2 + 0.6, sw, sh, clock, W.look, W.live(), "center") end
    -- (the bubble: by the clerk's head, over the staff's strip and the wall's foot)
    drawBubble(cx + half + 2, headY, w - (cx + half + 2 - x) - mw - 6, clock)
  end

  -- rays behind the best prizes, turning
  local function rays(cx, cy, r, clock, c, a)
    local g = G()
    K.col(c, a)
    for i = 0, 7 do
      local t = clock * 0.5 + i * pi / 4
      g.polygon("fill", K.X(cx), K.Y(cy), K.X(cx + cos(t - 0.12) * r), K.Y(cy + sin(t - 0.12) * r),
                K.X(cx + cos(t + 0.12) * r), K.Y(cy + sin(t + 0.12) * r))
    end
  end

  -- the display case: the chosen prize on a turning stand under a spotlight, behind glass
  local function drawCase(x, y, w, h, clock)
    local list = prizes()
    local p = list[st.cursor]
    local g = G()
    K.shadow(K.R(x, y, w, h), 2.6, 1.2, 0.4)
    K.grad(K.R(x, y, w, h), 2.6, CUBBY_HI, CUBBY)
    local cx = x + w / 2
    local standY = y + h - min(7, h * 0.16)
    -- (the spotlight from above)
    if g.setBlendMode and not K.retro() then
      g.setBlendMode("add")
      K.col(C.goldTop, 0.1)
      g.polygon("fill", K.X(cx - 2), K.Y(y), K.X(cx + 2), K.Y(y), K.X(cx + w * 0.36), K.Y(standY), K.X(cx - w * 0.36), K.Y(standY))
      g.setBlendMode("alpha")
    end
    -- (the stand: an ellipse with a light going round its rim)
    local rx, ry = min(w * 0.34, h * 0.5), min(2.6, h * 0.06)
    K.col(C.black, 0.4)
    g.ellipse("fill", K.X(cx), K.Y(standY + ry * 0.7), rx * 1.05 * K.sc, ry * 1.2 * K.sc)
    K.col(C.gold)
    g.ellipse("fill", K.X(cx), K.Y(standY), rx * K.sc, ry * K.sc)
    K.col(C.goldTop)
    g.ellipse("fill", K.X(cx), K.Y(standY - ry * 0.25), rx * 0.92 * K.sc, ry * 0.7 * K.sc)
    local ang = clock * 1.6
    K.col(C.white, 0.85)
    g.circle("fill", K.X(cx + cos(ang) * rx * 0.8), K.Y(standY - ry * 0.25 + sin(ang) * ry * 0.55), max(1, 0.6 * K.sc))
    if p then
      local rar = rarityOf(p)
      local ps = min(w * 0.62, (standY - y) * 0.82)
      local py = standY - ps * 0.52 - ry
      L.px, L.py = cx, py
      if rar == RARITY[#RARITY] then rays(cx, py, ps * 0.85, clock, rar.c, 0.16) end
      Ck.glow(cx, py, ps * 0.62, ps * 0.6, p.limited and C.violetHi or rar.c, 0.34)
      -- (a new choice pops in; a redeemed one gives a bounce)
      local chose = clock - mv.curAt
      local pop = chose < 0.4 and 0.7 + 0.3 * K.outBack(chose / 0.32) or 1
      local since = now() - st.redeemAt
      if st.redeemId == st.cursor and since >= 0 and since < 0.5 then pop = 1 + 0.3 * sin(since / 0.5 * pi) end
      -- (bobbing on the turning stand; drawn without a transform: a Pokémon's picture may be made in a canvas first)
      picture(p, cx, py + sin(clock * 2) * 0.6, ps * pop, true, (p.claimed and 0.4 or 1) * K.getFade(), clock)
      K.rescissor()
      K.sparkle(cx - ps * 0.45, py - ps * 0.35, 1.2 + 0.8 * abs(sin(clock * 3)), C.white, 0.9)
      K.sparkle(cx + ps * 0.42, py + ps * 0.2, 1 + 0.7 * abs(sin(clock * 4 + 1)), rar.c, 0.9)
    end
    -- (the glass: a sheen, a light crossing it, the gold frame)
    Ck.pane(K.R(x, y, w, h), 2.6, 0.05, 0.45)
    K.slash(K.R(x, y, w, h), 0.07, 0.3)
    K.ring(K.R(x, y, w, h), 2.6, C.gold, 0.55, 0.45)
  end

  -- the chosen prize's card: its name, rarity, level, the limited ones' time left, its words, the tickets towards
  -- it and Redeem
  local function drawCard(x, y, w, h, clock)
    local list = prizes()
    local p = list[st.cursor]
    Ck.pane(K.R(x, y, w, h), 2.6, 0.12, 0.35)
    if not p then return end
    local gx = K.textScale() - 1
    local rar = rarityOf(p)
    local chose = clock - mv.curAt
    local e = chose < 0.5 and K.outCubic((chose - 0.04) / 0.28) or 1
    K.rise(e, 0, 4)
    local ns = K.fit(p.name, 4.8, w - 6)
    K.bold(p.name, x + 3, y + 2.2 + (4.8 - ns) * 0.5, ns, C.text)
    local ly = y + 8.2 + gx * 2.4
    local rw = K.width(T(rar.key), 3.3) + 3.4
    K.col(rar.c)
    K.box("fill", K.R(x + 3, ly - 0.3, rw, 4.4 + gx * 3.3), 2.2)
    K.text(T(rar.key), x + 3, ly + 0.2, 3.3, C.bg, "center", rw)
    local lx = x + 3 + rw + 2
    if p.kind == "mon" then
      local lt = levelText(p.level or Sl.level(session()))
      K.text(lt, lx, ly + 0.1, 3.8, C.soft)
      lx = lx + K.width(lt, 3.8) + 2.5
    end
    if p.limited and st.limitText and x + w - 3 - lx > 10 then
      K.text(st.limitText, lx, ly + 0.3, K.fit(st.limitText, 3.4, x + w - 3 - lx), C.violetHi)
    end
    -- (the tickets towards it, then Redeem at the foot; its words in what room is left)
    local btnH = 9
    local by = y + h - btnH - 2.4
    local barY = by - 8.6 - gx * 2
    local dy = ly + 6.4 + gx * 3.3
    if p.desc and p.desc ~= "" and barY - dy > 4 then
      -- (a line as the font spaces them when it wraps, measured when the text size or the scale changes: whole
      -- lines only, none cut through)
      if st.lineTS ~= K.textScale() or st.lineSc ~= K.sc then
        local f = K.font(3.5 * K.textScale() * K.sc)
        local okH, fh = pcall(f.getHeight, f)
        local okK, fk = pcall(f.getLineHeight, f)
        st.lineTS, st.lineSc = K.textScale(), K.sc
        st.lineH = okH and type(fh) == "number" and fh / K.sc * (okK and type(fk) == "number" and fk or 1) or K.lineH(3.5) * 1.2
      end
      local lh = st.lineH
      local room = floor((barY - 1 - dy) / lh) * lh
      if room > 0 then
        K.scissor(K.R(x, dy, w, room))
        K.text(p.desc, x + 3, dy, 3.5, C.soft, "left", w - 6)
        K.scissor(nil)
      end
    end
    local tickets = Sl.tickets()
    local fb = K.R(x + 3, barY, w - 6, 3)
    K.col(C.black, 0.4)
    K.box("fill", fb, 1.5)
    local f = p.claimed and 1 or min(1, tickets / max(1, p.cost))
    if f > 0 then K.grad(K.R(fb[1], fb[2], max(3, fb[3] * f), fb[4]), 1.5, C.goldTop, C.goldDark) end
    ticket(x + 3, barY + 4, 3)
    if not p.claimed then
      K.text(progressText(min(tickets, 99999) * 100000 + min(p.cost, 99999)), x + 8.2, barY + 3.6, 3.6, f >= 1 and C.gold or C.soft)
    end
    K.settle(e)
    local can = p.cost <= tickets and not p.claimed
    Ck.button(K.R(x + 3, by, w - 6, btnH), T(p.claimed and "slots.claimed" or "slots.redeem"), can and "gold" or "glass", false,
              REDEEM, not can and p.claimed)
  end

  local function drawConfetti(clock, body)
    local g = G()
    for i = 1, CONF_N do
      local p = P[i]
      if p.live then
        local age = now() - p.t0
        if age > p.life or age < 0 or p.y > body[2] + body[4] + 6 then
          p.live = false
        else
          p.vy = p.vy + 90 * mv.dt
          p.x, p.y = p.x + p.vx * mv.dt, p.y + p.vy * mv.dt
          p.vx = p.vx * (1 - min(1, mv.dt * 1.5))
          local a = min(1, (p.life - age) * 3)
          local wob = abs(cos(clock * 8 + p.spin))
          K.col(CONFETTI[p.c], a)
          g.rectangle("fill", K.X(p.x - 0.9 * wob), K.Y(p.y - 0.6), max(1, 1.8 * wob * K.sc), max(1, 1.2 * K.sc))
        end
      end
    end
  end

  function W.draw(body, clock, portrait)
    local t = now()
    mv.dt = mv.lastT and max(0, min(0.1, t - mv.lastT)) or 0
    mv.lastT = t
    limitTick()
    if st.shinyAt and t >= st.shinyAt then
      st.shinyAt = false
      se("SE_SHINY")
    end
    if st.cursor ~= mv.cursor then
      if mv.cursor then mv.curAt = clock end
      mv.cursor = st.cursor
    end
    local x, y, w, h = body[1], body[2], body[3], body[4]
    K.themeHold(true)
    if portrait or w < h * 1.15 then
      -- (upright: the wall on top, the counter under it, the case and its card side by side at the foot)
      local up = min(30, max(20, h * 0.14))
      local ch = min(15, max(11, h * 0.07))
      local caseH = min(58, max(40, h * 0.3))
      local wallH = h - up - ch - caseH - 3
      drawWall(x, y, w, wallH, clock)
      drawCounter(x, y + wallH, w, up, ch, clock)
      local cy = y + h - caseH
      local cw = min(w * 0.42, caseH * 1.1)
      drawCase(x, cy, cw, caseH, clock)
      drawCard(x + cw + 2.5, cy, w - cw - 2.5, caseH, clock)
    else
      -- (wide: the wall over the counter on the left, the case and its card on the right)
      local gap = 3
      local rw = min(118, max(74, w * 0.34))
      local lw = w - rw - gap
      local up = min(34, max(22, h * 0.29))
      local ch = min(16, max(11, h * 0.13))
      local wallH = h - up - ch
      drawWall(x, y, lw, wallH, clock)
      drawCounter(x, y + wallH, lw, up, ch, clock)
      local rx = x + lw + gap
      local caseH = min(h * 0.42, rw * 0.8)
      drawCase(rx, y, rw, caseH, clock)
      drawCard(rx, y + caseH + 2.5, rw, h - caseH - 2.5, clock)
    end
    drawConfetti(clock, body)
    K.themeHold(false)
  end

  -- (opened: the limited ones looked at, the clerk says hello, the chosen one the first the tickets reach)
  limitTick(true)
  do
    local have = Sl.tickets()
    for i, p in ipairs(prizes()) do
      if not p.claimed and p.cost <= have then st.cursor = i end
    end
    follow(true)
  end
  say(T("prizes.say.hello"), "hop")
  return W
end
