-- The Casino's lobby: the floor the player walks onto. Each game is a door with a scene of it playing behind
-- glass in a neon frame -- the slot's reels rolling and stopping, the wheel turning with its ball, a blackjack
-- being dealt, a board of five cards turning over to a royal flush, Rapidash and Ponyta jostling down the
-- stretch, two fighters trading blows in the ring -- its name on a slanted plate, a small tag saying what's on
-- there now (the last number, free spins waiting, a seat kept at the Hold'em table, the race's number, LIVE),
-- and the best win made at it. Two spotlights sweep the floor; along the foot a ticker runs the house's news
-- (the best wins, what the tickets are for), called by Meowth, who hops when the cursor moves; at its end the Prize
-- Center's button (a ticket and its name on a gold plate), the pad's place after the doors.
--
--   L = lobby(env, Ck, Cs, st, games, nameKey, tagKey)   (src/apps/casino.lua, the host: st its state --
--       cursor, cols, openedAt, clip; games the ids on show; the words' keys by id)
--   L.refresh()   what the tags and the ticker say, read again (the lobby opened, a game left: never per frame)
--   L.moved()     the cursor moved: Meowth hops
--   L.draw(x, y, w, h, clock, portrait)   the tiles (hits "win", L.HIT + i), the ticker, the Prize Center's button
--       (hit "win", L.PRIZES; st.prizeShown while there's room for it), the lights
--   L.TILE[id]    a game's colour
-- Nothing here makes a table or a string per frame: the ticker's lines are made in L.refresh.

local floor, max, min, sin, cos, abs, pi, ceil = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi, math.ceil

local HIT, PRIZES = 9000, 9101
local TICKER_H, GAP = 7.5, 2.6
-- each game's colour, and its scene's ground (top, foot)
local TILE = {
  slots = { 150, 90, 255 }, roulette = { 232, 60, 80 }, blackjack = { 40, 170, 110 },
  holdem = { 70, 140, 255 }, race = { 255, 150, 50 }, fight = { 240, 60, 70 },
}
local BG = {
  slots = { { 70, 36, 140 }, { 22, 10, 56 } }, roulette = { { 34, 120, 76 }, { 10, 52, 34 } },
  blackjack = { { 30, 130, 80 }, { 8, 60, 38 } }, holdem = { { 34, 92, 170 }, { 12, 40, 92 } },
  race = { { 86, 44, 96 }, { 240, 128, 62 } }, fight = { { 44, 16, 58 }, { 16, 6, 24 } },
}
local FADE0, FADE1 = { 8, 4, 18, 0 }, { 8, 4, 18, 0.9 }
local AMBER, LED = { 255, 196, 84 }, { 20, 10, 6, 0.86 }
local RED, INK, GREEN = { 214, 36, 56 }, { 40, 36, 52 }, { 36, 150, 86 }
local REDHI, INKHI, GREENHI = { 244, 86, 100 }, { 86, 80, 104 }, { 70, 200, 126 }
local DIRT, DIRTLO, RAIL = { 176, 120, 74 }, { 118, 76, 46 }, { 250, 244, 232 }
local STAND, WINDOW = { 40, 22, 56 }, { 255, 214, 130 }
local CROWD, CROWD2, RING, RINGHI, ROPE = { 58, 30, 78 }, { 44, 22, 62 }, { 150, 38, 44 }, { 196, 66, 62 }, { 240, 236, 246 }
local REEL, REELLO = { 250, 246, 255 }, { 206, 190, 240 }
local GEM, LEAF = { 60, 210, 140 }, { 110, 204, 90 }

return function(env, Ck, Cs, st, games, nameKey, tagKey)
  local K, T, C = env.K, env.T, Ck.C
  local Sl = env.slots
  local L = { HIT = HIT, PRIZES = PRIZES, TILE = TILE }
  local function G() return K.graphics() end
  local numText = K.textCache(function(n) return tostring(n) end)
  local timesText = K.textCache(function(n) return "×" .. tostring(n) end)
  local raceText = K.textCache(function(n) return T.f("race.race", n) end)

  -- what the tags say (read in L.refresh), the ticker's lines, Meowth's hop
  local live = { free = false, last = -1, seat = 0, race = 1, top = 0 }
  local best = {}
  local news = { n = 0, text = {}, amount = {}, w = {}, total = 0, measured = false }
  local hopAt = -10

  local function say(text, amount)
    news.n = news.n + 1
    news.text[news.n], news.amount[news.n] = text, amount or false
  end
  function L.refresh()
    local free = Sl and Sl.freeState and Sl.freeState()
    live.free = free and (tonumber(free.left) or 0) > 0 or false
    local ro = Cs.roulette
    live.last = ro and ro.history and ro.history[1] or -1
    local d = Cs.data()
    live.seat = type(d.holdem) == "table" and tonumber(d.holdem.stack) or 0
    live.race = (type(d.race) == "table" and tonumber(d.race.n) or 0) + 1
    local pays = Sl and Sl.PAYS and Sl.PAYS[Sl.ROCKET or 8]
    live.top = pays and pays.x and pays.x[3] or 0
    for _, id in ipairs(games) do
      local stt = id ~= "slots" and d.stats[id]
      best[id] = stt and tonumber(stt.best) or 0
    end
    news.n, news.measured = 0, false
    say(T("casino.news.welcome"))
    if live.free then say(T("casino.news.free")) end
    if live.seat > 0 then say(T("casino.news.seat"), live.seat) end
    for _, id in ipairs(games) do
      if (best[id] or 0) > 0 then say(T.f("casino.news.best", T(nameKey[id])), best[id]) end
    end
    say(T("casino.news.tickets"))
    say(T("casino.news.prizes"))
  end
  function L.moved() hopAt = K.t or 0 end

  local function monFallback(dex, cx, foot, size)
    local sp = Cs.speciesOf(dex)
    if sp and env.monIcon then pcall(env.monIcon, sp, cx - size / 2, foot - size, size) end
  end

  -- ------- the scenes (each fills its box p, clipped to it)

  -- a reel's symbol: a 7, cherries, a gem, the Rocket's bar
  local function reelSym(kind, cx, cy, s, a)
    local g = G()
    if kind == 1 then
      K.bold("7", cx - s, cy - s * 0.62, s, C.red, "center", s * 2, a)
    elseif kind == 2 then
      K.col(LEAF, a)
      g.circle("fill", K.X(cx + s * 0.04), K.Y(cy - s * 0.3), s * 0.13 * K.sc)
      K.col(C.red, a)
      g.circle("fill", K.X(cx - s * 0.2), K.Y(cy + s * 0.08), s * 0.24 * K.sc)
      g.circle("fill", K.X(cx + s * 0.22), K.Y(cy + s * 0.16), s * 0.24 * K.sc)
    elseif kind == 3 then
      K.col(GEM, a)
      g.polygon("fill", K.X(cx), K.Y(cy - s * 0.4), K.X(cx + s * 0.36), K.Y(cy - s * 0.06), K.X(cx), K.Y(cy + s * 0.42),
        K.X(cx - s * 0.36), K.Y(cy - s * 0.06))
    else
      K.col(C.gold, a)
      K.box("fill", K.R(cx - s * 0.4, cy - s * 0.22, s * 0.8, s * 0.44), s * 0.08)
      K.bold("R", cx - s, cy - s * 0.26, s * 0.42, C.red, "center", s * 2, a)
    end
  end
  local function picSlots(p, clock, hot)
    local x, y, w, h = p[1], p[2], p[3], p[4]
    -- (the reels between the tag's row and the words)
    local top, bot = y + min(9.4, h * 0.24), y + h * 0.7
    local rh = max(6, min(bot - top - 2.4, w * 0.27))
    local rw = rh / 1.25
    local gap = rw * 0.14
    local x0 = x + (w - rw * 3 - gap * 2) / 2
    local y0 = top + (bot - top - rh) / 2
    local cyc = hot and 3.4 or 5
    local phase = clock % cyc
    local n = floor(clock / cyc)
    local jackpot = n % 3 == 0
    -- (the cabinet's window)
    K.col(C.black, 0.4)
    K.box("fill", K.R(x0 - 2.2, y0 - 2.2, rw * 3 + gap * 2 + 4.4, rh + 4.4), 2)
    K.ring(K.R(x0 - 2.2, y0 - 2.2, rw * 3 + gap * 2 + 4.4, rh + 4.4), 2, C.gold, 0.95, 0.5)
    for i = 0, 2 do
      local r = K.R(x0 + i * (rw + gap), y0, rw, rh)
      K.grad(r, rw * 0.1, REEL, REELLO)
      local stop = cyc * 0.24 + i * cyc * 0.11
      K.scissor(r)
      if phase < stop then
        local pos = phase * 9 + i * 0.37
        local f = pos % 1
        local k = floor(pos)
        reelSym((k + i) % 4 + 1, r[1] + rw / 2, r[2] + rh * (0.5 + f), rw * 0.8, 0.75)
        reelSym((k + i + 1) % 4 + 1, r[1] + rw / 2, r[2] + rh * (f - 0.5), rw * 0.8, 0.75)
      else
        local e = K.outBack(min(1, (phase - stop) / 0.28))
        reelSym(jackpot and 1 or (n * 7 + i * 3) % 4 + 1, r[1] + rw / 2, r[2] + rh * (0.5 - (1 - e) * 0.3), rw * 0.8, 1)
      end
      K.scissor(p)
      K.ring(r, rw * 0.1, C.gold, 0.8, 0.3)
    end
    -- (three sevens: the window flashes)
    if jackpot and phase > cyc * 0.5 and floor(clock * 6) % 2 == 0 then
      Ck.glow(x + w / 2, y0 + rh / 2, rw * 2.6, rh * 1.1, C.gold, 0.4)
      K.ring(K.R(x0 - 2.2, y0 - 2.2, rw * 3 + gap * 2 + 4.4, rh + 4.4), 2, C.white, 0.9, 0.7)
    end
  end

  local function picRoulette(p, clock, hot)
    local g = G()
    local x, y, w, h = p[1], p[2], p[3], p[4]
    local r = h * 0.5
    local cx, cy = x + min(w * 0.3, r * 0.95), y + h * 0.44
    local X, Y, R = K.X(cx), K.Y(cy), r * K.sc
    local turn = clock * (hot and 1.5 or 0.5)
    K.col(C.woodLo)
    g.circle("fill", X, Y, R * 1.1)
    K.col(C.goldDark)
    g.circle("fill", X, Y, R * 1.03)
    local n = 18
    for i = 0, n - 1 do
      K.col(i == 0 and GREEN or (i % 2 == 0 and INK or RED))
      g.arc("fill", "pie", X, Y, R, turn + i * 2 * pi / n, turn + (i + 1) * 2 * pi / n, 3)
    end
    K.col(C.gold, 0.9)
    g.setLineWidth(max(1, 0.3 * K.sc))
    g.circle("line", X, Y, R * 0.72)
    K.col(C.woodHi)
    g.circle("fill", X, Y, R * 0.5)
    K.col(C.gold)
    g.setLineWidth(max(1, R * 0.07))
    g.line(X - cos(turn) * R * 0.36, Y - sin(turn) * R * 0.36, X + cos(turn) * R * 0.36, Y + sin(turn) * R * 0.36)
    g.line(X + sin(turn) * R * 0.36, Y - cos(turn) * R * 0.36, X - sin(turn) * R * 0.36, Y + cos(turn) * R * 0.36)
    g.circle("fill", X, Y, R * 0.14)
    local bt = -clock * (hot and 2.6 or 1.1)
    local br = R * (0.86 + 0.04 * sin(clock * 3))
    K.col(C.white)
    g.circle("fill", X + cos(bt) * br, Y + sin(bt) * br, max(1.5, R * 0.09))
    -- (the table beside it: a few numbers' boxes, chips on two)
    local tx = cx + r * 1.22
    local tw = x + w - 2.5 - tx
    if tw > 12 then
      local cols = max(2, min(5, floor(tw / 6)))
      local cw, ch = tw / cols, min(7, h * 0.17)
      local ty = y + h * 0.44 - ch * 1.5
      for row = 0, 2 do
        for col = 0, cols - 1 do
          local b = K.R(tx + col * cw + 0.3, ty + row * ch + 0.3, cw - 0.6, ch - 0.6)
          K.col((row + col) % 2 == 0 and RED or INK)
          K.box("fill", b, 0.8)
        end
      end
      K.ring(K.R(tx, ty, tw, ch * 3), 1, C.white, 0.35, 0.3)
      local bob = hot and abs(sin(clock * 4)) * 0.8 or 0
      Ck.chip(tx + cw * 0.5, ty + ch * 0.5 - bob, min(cw, ch) * 0.42, 500)
      Ck.chip(tx + cw * (cols - 0.5), ty + ch * 2.5, min(cw, ch) * 0.42, 1000)
    end
  end

  -- a card dealt from the corner: where it is `e` of the way (0..1) to x, y
  local function dealt(p, tx, ty, cw, ch, card, since, faceUp)
    if since < 0 then return end
    local e = K.outCubic(min(1, since / 0.3))
    local sx, sy = p[1] + p[3] - cw, p[2] - ch * 0.6
    local face = faceUp and min(1, max(0, (since - 0.2) / 0.25)) or 0
    Ck.card(sx + (tx - sx) * e, sy + (ty - sy) * e, cw, ch, card, face)
  end
  local function picBlackjack(p, clock, hot)
    local g = G()
    local x, y, w, h = p[1], p[2], p[3], p[4]
    -- (the felt's printed arc)
    K.col(C.white, 0.14)
    g.setLineWidth(max(1, 0.5 * K.sc))
    g.arc("line", "open", K.X(x + w / 2), K.Y(y - h * 0.9), h * 1.5 * K.sc, pi * 0.3, pi * 0.7, 24)
    local cyc = hot and 4.2 or 6
    local t = clock % cyc
    local fadeOut = t > cyc - 0.5 and (cyc - t) / 0.5 or 1
    local ch = h * 0.34
    local cw = ch * 0.7
    local dh = ch * 0.74
    local dw = dh * 0.7
    local cx = x + w * 0.54
    local f0 = K.getFade()
    K.setFade(f0 * fadeOut)
    -- (two to the player, two to the dealer, one of his face down)
    dealt(p, cx - dw * 1.05, y + h * 0.04, dw, dh, Cs.card(9, 3), t - 0.5, true)
    dealt(p, cx + dw * 0.05, y + h * 0.04, dw, dh, 0, t - 1.1, false)
    dealt(p, cx - cw * 0.95, y + h * 0.33, cw, ch, Cs.card(14, 1), t - 0.2, true)
    dealt(p, cx - cw * 0.1, y + h * 0.3, cw, ch, Cs.card(13, 2), t - 0.8, true)
    if t > 1.5 then
      local e = K.outBack(min(1, (t - 1.5) / 0.3))
      local lw = 9 * e
      local lx, ly = cx + cw * 1.02, y + h * 0.36
      Ck.plate(K.R(lx, ly, lw + 3, 6.2 * e), C.goldTop, C.goldDark, 2, e)
      if e > 0.6 then K.bold(numText(21), lx + 1.2, ly + 0.9, 4.2, C.white, "center", lw, e) end
      if t < 2.1 then K.sparkle(lx + lw + 3, ly, 2.4 * (1 - (t - 1.5) / 0.6) + 0.6, C.goldTop, 1) end
    end
    K.setFade(f0)
  end

  local function picHoldem(p, clock, hot)
    local x, y, w, h = p[1], p[2], p[3], p[4]
    local n = 5
    local cw = min((w - 6) / (n + 0.5), h * 0.25)
    local ch = cw * 1.4
    local x0 = x + (w - cw * n - cw * 0.1 * (n - 1)) / 2
    local y0 = y + min(9, h * 0.22)
    local cyc = hot and 4.6 or 6.5
    local t = clock % cyc
    local fadeOut = t > cyc - 0.5 and (cyc - t) / 0.5 or 1
    local f0 = K.getFade()
    K.setFade(f0 * fadeOut)
    for i = 1, n do
      -- (the flop together, the turn, the river)
      local at = i <= 3 and 0.4 + (i - 1) * 0.12 or (i == 4 and 1.7 or 2.8)
      local face = min(1, max(0, (t - at) / 0.3))
      Ck.card(x0 + (i - 1) * cw * 1.1, y0, cw, ch, Cs.card(15 - i, 2), face)
    end
    if t > 3.1 and t < 4.1 then
      local k = (t - 3.1)
      K.sparkle(x0 + cw * 4.9, y0 + ch * 0.1, 3.4 * (1 - k) + 0.8, C.goldTop, 1 - k * 0.6)
      K.sparkle(x0 + cw * 0.4, y0 + ch * 0.9, 2.4 * (1 - k) + 0.6, C.white, 1 - k)
    end
    K.setFade(f0)
    -- (the pot, and a stack either side)
    local r = min(h * 0.06, w * 0.04)
    local foot = min(y0 + ch + r * 3.4, y + h * 0.72)
    Ck.chips(x + w * 0.62, foot, r, 20500, 5)
    Ck.chips(x + w * 0.62 + r * 2.3, foot + r * 0.3, r, 6100, 4)
    Ck.chips(x + w * 0.62 + r * 4.6, foot, r, 1600, 3)
  end

  local RACERS = { "78", "77", "78s" }
  local function picRace(p, clock, hot)
    local x, y, w, h = p[1], p[2], p[3], p[4]
    local speed = hot and 30 or 16
    -- (the stands against the dusk, their lit windows drifting by)
    local sy = y + h * 0.1
    K.col(STAND)
    K.box("fill", K.R(x, sy, w, h * 0.16), 0)
    local step = 7
    local off = (clock * speed * 0.2) % step
    K.col(WINDOW, 0.75)
    for i = 0, floor(w / step) + 1 do
      local wx = x + i * step - off
      K.box("fill", K.R(wx, sy + h * 0.035, 1.6, 1.1), 0)
      K.box("fill", K.R(wx + 3.4, sy + h * 0.09, 1.6, 1.1), 0)
    end
    -- (the dirt, the rail and its posts)
    local ty = y + h * 0.26
    K.grad(K.R(x, ty, w, y + h - ty), 0, DIRT, DIRTLO)
    K.col(RAIL, 0.9)
    K.box("fill", K.R(x, ty - 1.4, w, 0.5), 0)
    step = 10
    off = (clock * speed) % step
    for i = 0, floor(w / step) + 1 do K.box("fill", K.R(x + i * step - off, ty - 1.4, 0.6, 2.4), 0) end
    K.col(C.black, 0.12)
    K.box("fill", K.R(x, ty + (y + h - ty) * 0.36, w, 0.3), 0)
    K.box("fill", K.R(x, ty + (y + h - ty) * 0.68, w, 0.3), 0)
    -- (three down the stretch, jostling)
    local g = G()
    local px = Ck.snap(min(h * 0.3 / Ck.spriteH("78"), 1.1))
    for i = 1, 3 do
      local foot = y + h * (0.36 + i * 0.1)
      local cx = x + w * (0.5 + 0.1 * sin(clock * 0.7 + i * 2.1) + (i - 2) * 0.2)
      local key = RACERS[i]
      -- (dust behind)
      for k = 1, 3 do
        local a = ((clock * 2.4 + k * 0.33 + i * 0.2) % 1)
        K.col(DIRT, 0.5 * (1 - a))
        g.circle("fill", K.X(cx - 5 * px * 2 - a * 6), K.Y(foot - 0.6 - a * 1.6), (0.7 + a * 1.2) * K.sc)
      end
      Ck.shadow(key, cx, foot + 0.3, px)
      if not Ck.sprite(key, "Walk", clock * (hot and 2 or 1.5) + i * 0.13, cx, foot, px, false) then
        monFallback(i == 2 and 77 or 78, cx, foot + 1.5, h * 0.3)
      end
    end
  end

  local function picFight(p, clock, hot)
    local g = G()
    local x, y, w, h = p[1], p[2], p[3], p[4]
    -- (the crowd, two rows bobbing)
    for row = 0, 1 do
      K.col(row == 0 and CROWD2 or CROWD)
      local step = 5.2
      for i = 0, floor(w / step) + 1 do
        local bob = sin(clock * (hot and 7 or 3) + i * 1.7 + row * 2) * 0.5
        g.circle("fill", K.X(x + i * step + row * 2.6), K.Y(y + h * (0.12 + row * 0.1) + bob), 2.5 * K.sc)
      end
      K.box("fill", K.R(x, y + h * (0.14 + row * 0.1), w, h * 0.3), 0)
    end
    -- (the ring: its floor, posts and ropes)
    local fy = y + h * 0.62
    K.col(RING)
    g.ellipse("fill", K.X(x + w / 2), K.Y(fy), w * 0.47 * K.sc, h * 0.2 * K.sc)
    K.col(RINGHI, 0.7)
    g.ellipse("fill", K.X(x + w / 2), K.Y(fy), w * 0.34 * K.sc, h * 0.13 * K.sc)
    K.col(ROPE, 0.55)
    K.box("fill", K.R(x + w * 0.07, y + h * 0.4, w * 0.86, 0.4), 0)
    K.box("fill", K.R(x + w * 0.07, y + h * 0.47, w * 0.86, 0.4), 0)
    K.col(C.red)
    K.box("fill", K.R(x + w * 0.07 - 0.6, y + h * 0.36, 1.2, h * 0.26), 0.4)
    K.col(C.blue)
    K.box("fill", K.R(x + w * 0.93 - 0.6, y + h * 0.36, 1.2, h * 0.26), 0.4)
    -- (the two of them trading blows: one swings, the other takes it, then the other way)
    local foot = y + h * 0.67
    local px = Ck.snap(min(h * 0.36 / 30, 1.2))
    local ax, bx = x + w * 0.31, x + w * 0.69
    local cyc = hot and 2.2 or 3.4
    local beat = clock % cyc
    local first = beat < cyc / 2
    local bt = first and beat or beat - cyc / 2
    local atk, def = first and "68" or "143", first and "143" or "68"
    local hit = Ck.hitAt(atk, "Attack")
    local swinging = bt < Ck.animLen(atk, "Attack")
    local hurt = bt > hit and bt < hit + max(0.3, Ck.animLen(def, "Hurt"))
    Ck.shadow("68", ax, foot + 0.3, px)
    Ck.shadow("143", bx, foot + 0.3, px)
    local okA, okB
    if first then
      okA = swinging and Ck.spriteOnce("68", "Attack", bt, ax, foot, px, false) or (not swinging and Ck.sprite("68", "Idle", clock, ax, foot, px, false))
      okB = hurt and Ck.spriteOnce("143", "Hurt", bt - hit, bx + 1.2, foot, px, true) or (not hurt and Ck.sprite("143", "Idle", clock, bx, foot, px, true))
    else
      okB = swinging and Ck.spriteOnce("143", "Attack", bt, bx, foot, px, true) or (not swinging and Ck.sprite("143", "Idle", clock, bx, foot, px, true))
      okA = hurt and Ck.spriteOnce("68", "Hurt", bt - hit, ax - 1.2, foot, px, false) or (not hurt and Ck.sprite("68", "Idle", clock, ax, foot, px, false))
    end
    if not okA then monFallback(68, ax, foot + 1.5, h * 0.4) end
    if not okB then monFallback(143, bx, foot + 1.5, h * 0.4) end
    if hurt and bt < hit + 0.22 then
      local k = (bt - hit) / 0.22
      K.sparkle(first and bx - 3 or ax + 3, foot - h * 0.2, 4 * (1 - k) + 1.2, C.white, 1 - k * 0.5)
    end
  end
  local PIC = { slots = picSlots, roulette = picRoulette, blackjack = picBlackjack, holdem = picHoldem, race = picRace, fight = picFight }

  -- ------- a tile's tag: what's on there now (top left; returns nothing)
  local function drawTag(id, x, y, clock)
    local hgt = 5.8
    if id == "slots" then
      if live.free then
        Ck.label(T("slots.freeSpins"), x, y, hgt, C.goldTop, C.goldDark, 3.3, 0.8 + 0.2 * K.pulse())
      elseif live.top > 0 then
        Ck.label(timesText(live.top), x, y, hgt, TILE.slots, K.dark(TILE.slots, 0.45), 3.6)
      end
    elseif id == "roulette" then
      local n = live.last
      if n and n >= 0 then
        local color = Cs.roulette.colorOf(n)
        Ck.label(numText(n), x, y, hgt, color == "red" and REDHI or (color == "green" and GREENHI or INKHI),
          color == "red" and RED or (color == "green" and GREEN or INK), 3.8)
      else
        Ck.label("0-36", x, y, hgt, GREENHI, GREEN, 3.4)
      end
    elseif id == "blackjack" then
      Ck.label("3 : 2", x, y, hgt, C.goldTop, C.goldDark, 3.6)
    elseif id == "holdem" then
      if live.seat > 0 then
        local w = Ck.moneyW(live.seat, 3.6) + 7
        Ck.plate(K.R(x, y, w, hgt), C.goldTop, C.goldDark, 2.1, 0.8 + 0.2 * K.pulse())
        Ck.money(live.seat, x + 3.6, y + 1, 3.6, C.white)
      else
        Ck.plate(K.R(x, y, 21, hgt), C.cardFace, C.cardEdge, 2.1)
        for s = 1, 4 do Ck.suit(s, x + 3.6 + (s - 1) * 4.4, y + hgt / 2, 3.4, 1) end
      end
    elseif id == "race" then
      Ck.label(raceText(live.race), x, y, hgt, TILE.race, K.dark(TILE.race, 0.45), 3.4)
    elseif id == "fight" then
      local word = T("casino.live")
      local w = K.width(word, 3.4) + 10.5
      Ck.plate(K.R(x, y, w, hgt), REDHI, RED, 2.1)
      K.themeHold(true)
      K.col(C.white, floor(clock * 2) % 2 == 0 and 1 or 0.35)
      G().circle("fill", K.X(x + 4), K.Y(y + hgt / 2), 1.1 * K.sc)
      K.bold(word, x + 6.4, y + (hgt - 3.4 * 1.2) / 2, 3.4, C.white)
      K.themeHold(false)
    end
  end

  -- ------- the ticker along the foot, Meowth calling it
  local function drawTicker(x, y, w, clock)
    local mw = 15
    local b = K.R(x + mw, y, w - mw, TICKER_H)
    K.themeHold(true)
    K.col(LED)
    K.box("fill", b, 1.8)
    K.ring(b, 1.8, C.gold, 0.5, 0.3)
    if not news.measured then
      news.total = 0
      for i = 1, news.n do
        local tw = K.width(news.text[i], 3.8) + (news.amount[i] and Ck.moneyW(news.amount[i], 3.8) + 2.5 or 0) + 16
        news.w[i] = tw
        news.total = news.total + tw
      end
      news.measured = true
    end
    if news.total > 0 then
      local inner = K.R(b[1] + 1.5, b[2], b[3] - 3, b[4])
      K.scissor(inner)
      local off = (clock * 11) % news.total
      local passes = ceil(inner[3] / news.total) + 1
      local ty = y + (TICKER_H - 3.8 * 1.2) / 2
      for pass = 0, passes do
        local ix = inner[1] - off + pass * news.total
        for i = 1, news.n do
          local tw = news.w[i]
          if ix + tw > inner[1] and ix < inner[1] + inner[3] then
            K.sparkle(ix + 3, y + TICKER_H / 2, 1.5, C.gold, 0.9)
            K.text(news.text[i], ix + 8, ty, 3.8, AMBER)
            if news.amount[i] then Ck.money(news.amount[i], ix + 8 + K.width(news.text[i], 3.8) + 2.5, ty, 3.8, C.white) end
          end
          ix = ix + tw
        end
      end
      K.scissor(st.clip)
    end
    K.themeHold(false)
    -- (Meowth at its head: a hop when the cursor moves)
    local foot = y + TICKER_H - 0.4
    local px = Ck.snap(min(13 / Ck.spriteH("52"), 1))
    local cx = x + mw / 2
    local since = (K.t or 0) - hopAt
    Ck.shadow("52", cx, foot, px, 0.8)
    local ok
    if since >= 0 and since < Ck.animLen("52", "Hop") then ok = Ck.spriteOnce("52", "Hop", since, cx, foot, px, false)
    else ok = Ck.sprite("52", "Idle", clock, cx, foot, px, false) end
    if not ok then monFallback(52, cx, foot + 1, 10) end
  end

  -- the Prize Center's button: a gold plate, a ticket on it, the name; lit and framed when the pad is on it
  local function drawPrizeButton(x, y, w, h, clock, hot)
    K.themeHold(true)
    Ck.glow(x + w / 2, y + h / 2, w * 0.6, h * 1.2, C.gold, hot and 0.36 + 0.08 * sin(clock * 4) or 0.12)
    local b = K.R(x, y, w, h)
    K.shadow(b, 1.8, hot and 1.2 or 0.6, 0.35)
    K.grad(b, 1.8, C.goldTop, C.goldDark)
    Ck.glaze(b, 1.8)
    if hot then K.shine(b, 1.8, 0.2) end
    local s = h * 0.5
    K.col(C.red)
    K.box("fill", K.R(x + 2.2, y + (h - s) / 2, s * 1.5, s), s * 0.15)
    K.col(C.goldTop)
    K.box("fill", K.R(x + 2.2 + s * 0.45, y + (h - s) / 2 + s * 0.2, s * 0.6, s * 0.6), s * 0.1)
    local word = T("casino.game.prizes")
    local fs = K.fit(word, 3.8, w - s * 1.5 - 5.4)
    K.bold(word, x + s * 1.5 + 3.6, y + (h - fs * 1.2) / 2, fs, C.cardInk)
    K.themeHold(false)
    if hot then Ck.focus(b, 1.8) end
    K.addHit(b, "win", PRIZES)
  end

  -- two spotlights sweeping the floor
  local function drawLights(x, y, w, h, clock)
    if K.retro() then return end
    local g = G()
    if not g.setBlendMode then return end
    g.setBlendMode("add")
    K.themeHold(true)
    for i = 0, 1 do
      local ax = x + w * (i == 0 and 0.16 or 0.84)
      local swing = sin(clock * (i == 0 and 0.31 or 0.27) + i * 2.4) * 0.5 + (i == 0 and 0.25 or -0.25)
      local bx = ax + swing * h * 1.1
      local half = h * 0.2
      K.col(i == 0 and C.goldTop or C.violetHi, 0.07)
      g.polygon("fill", K.X(ax - 1.5), K.Y(y - 2), K.X(ax + 1.5), K.Y(y - 2), K.X(bx + half), K.Y(y + h), K.X(bx - half), K.Y(y + h))
    end
    K.themeHold(false)
    g.setBlendMode("alpha")
  end

  function L.draw(x, y, w, h, clock, portrait)
    local n = #games
    local cols = (portrait or w < h * 1.25) and 2 or 3
    if n <= 2 then cols = n end
    st.cols = cols
    local rows = ceil(n / cols)
    local ticker = h > 84 and w > 100
    local gh = ticker and h - TICKER_H - GAP or h
    local tw, th = (w - GAP * (cols - 1)) / cols, (gh - GAP * (rows - 1)) / rows
    local since = clock - st.openedAt
    drawLights(x, y, w, h, clock)
    for i = 1, n do
      local id = games[i]
      local col, row = (i - 1) % cols, floor((i - 1) / cols)
      local e = K.stagger(since, i - 1, 0.045, 0.32)
      local hot = i == st.cursor
      local b = K.R(x + col * (tw + GAP), y + row * (th + GAP), tw, th)
      local tint = TILE[id]
      local bg = BG[id]
      K.rise(e, 7)
      K.themeHold(true)
      -- (the neon's light behind, the scene's ground)
      Ck.glow(b[1] + tw / 2, b[2] + th / 2, tw * 0.72, th * 0.8, tint, hot and 0.42 + 0.1 * sin(clock * 4) or 0.16)
      K.shadow(b, 2.2, hot and 1.8 or 0.8, 0.4)
      K.grad(b, 2.2, bg[1], bg[2])
      local p = K.R(b[1] + 0.9, b[2] + 0.9, tw - 1.8, th - 1.8)
      K.scissor(p)
      PIC[id](p, clock + i * 0.7, hot)
      K.scissor(p)
      -- (the foot darkens under the words; the chosen one: light down it and across it)
      K.grad(K.R(p[1], p[2] + p[4] * 0.6, p[3], p[4] * 0.4), 0, FADE0, FADE1)
      if hot then
        K.slash(p, 0.1, 0.62)
        K.shine(p, 3.4, 0.16)
      else
        K.col(C.bg, 0.18)
        K.box("fill", p, 0)
      end
      K.scissor(st.clip)
      -- (the frame: a neon line in the game's colour, a thin bright one inside)
      K.ring(b, 2.2, K.light(tint, 0.3), hot and 1 or 0.6, hot and 0.9 or 0.6)
      K.ring(K.R(b[1] + 1, b[2] + 1, tw - 2, th - 2), 1.4, C.white, hot and 0.3 or 0.1, 0.25)
      K.themeHold(false)
      -- (the words: the name on a slanted plate, its line, the best win made here)
      local tall = th > 44
      local name = T(nameKey[id])
      local fs = K.fit(name, 4.8, tw - 12)
      local ny = b[2] + th - (tall and 14 or 8.6)
      local pw
      if K.retro() then
        K.bold(name, b[1] + 3, ny + 3.4 - fs * 0.62, fs, C.white)
        pw = K.width(name, fs) + 4
      else
        pw = Ck.label(name, b[1] + 2.4, ny, 6.6, K.light(tint, 0.1), K.dark(tint, hot and 0.25 or 0.45), fs)
      end
      if tall then
        local tag = T(tagKey[id])
        K.text(tag, b[1] + 3.2, b[2] + th - 6.2, K.fit(tag, 3.3, tw - 6), C.soft)
      end
      local won = best[id] or 0
      if won > 0 then
        local mw = Ck.moneyW(won, 3.5)
        if tw - pw - 6 > mw + 7 then
          K.sparkle(b[1] + tw - 4.5 - mw - 2.4, ny + 3.4, 1.7, C.gold, 1)
          Ck.money(won, b[1] + tw - 3.5, ny + 1.5, 3.5, C.goldTop, "right")
        end
      end
      if tw > 46 then drawTag(id, b[1] + 2.4, b[2] + 2.4, clock) end
      -- (the chosen one says PLAY)
      if hot and tw > 56 and not K.retro() then
        local word = T("casino.play")
        local lw = K.width(word, 3.5) + 5 + 5.8 * 0.36
        Ck.label(word, b[1] + tw - 2.4 - lw, b[2] + 2.4, 5.8, C.goldTop, C.goldDark, 3.5, 0.8 + 0.2 * K.pulse())
      end
      K.settle(e)
      if hot then Ck.focus(b, 2.2) end
      K.addHit(b, "win", HIT + i)
    end
    -- (the ticker, the Prize Center's button at its end; without room for them the pad stays on the doors)
    st.prizeShown = ticker
    if ticker then
      local bw = min(w * 0.36, K.width(T("casino.game.prizes"), 3.8) + TICKER_H * 0.75 + 6.4)
      drawTicker(x, y + h - TICKER_H, w - bw - GAP, clock)
      drawPrizeButton(x + w - bw, y + h - TICKER_H, bw, TICKER_H, clock, st.cursor == n + 1)
    elseif st.cursor > n then
      st.cursor = n
    end
  end

  L.refresh()
  return L
end
