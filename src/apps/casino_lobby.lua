-- R//OCKET.EXE's lobby: Team Rocket's terminal. Three zones over a ticker:
--   the game directory   all six names on a drum that turns round (the chosen one in a crimson band in the middle,
--                        the others smaller and dimmer as they're farther; `disp` glides to the cursor the short way)
--   the monitor          the chosen game's scene playing, large, in a chamfered frame with crimson brackets: the slot's
--                        reels rolling and stopping, the wheel turning with its ball, a blackjack being dealt, a board
--                        of five cards turning over, Rapidash and Ponyta down the stretch, two fighters in the ring;
--                        its name and line over the top, and under it a strip -- what's on there now (the last
--                        number, free spins waiting, a seat kept at the Hold 'Em table, the race's number, LIVE), the
--                        least it takes, PLAY
--   the account feed     the Ledger's last entries (Cs.ledger: real ones only; none yet says so), LEDGER to it all;
--                        under it the prize drop: the day's dearest limited prize in the Prize Vault and when the
--                        limited ones change (Sl.refresh's real clock; a prize with no clock gets none)
-- and along the foot Meowth in his box calling the ticker (the best wins, what the tickets are for), the Cage's and
-- the Prize Vault's buttons. Narrow (the Kanto Gear panel): the directory and the monitor. Upright: the monitor over
-- the directory, the feed under them when there's room.
--
--   L = lobby(env, Ck, Cs, st, games, nameKey, tagKey, session)   (src/apps/casino.lua, the host: st its state --
--       cursor, openedAt, clip; games the ids on show; the words' keys by id; session() the save)
--   L.refresh()   what the tags, the feed, the stakes, the drop and the ticker say, read again (the lobby opened, a
--                 game left: never per frame)
--   L.moved()     the cursor moved: Meowth hops, the monitor flicks over
--   L.draw(x, y, w, h, clock, portrait)   hits "win": L.HIT + i a game's row, L.LAUNCH, L.CAGE, L.PRIZES (the Vault's
--       button, the drop), L.LEDGER
--   L.TILE[id]    a game's colour
-- Nothing here makes a table or a string per frame: the feed's and the ticker's words are made in L.refresh, the
-- drop's clock when its minute turns.

local floor, max, min, sin, cos, abs, pi, ceil = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi, math.ceil

local HIT, PRIZES, LAUNCH, CAGE, LEDGER = 9000, 9101, 9102, 9103, 9104
local TICKER_H, GAP = 9, 2.6
local FEED_MAX = 8
-- each scene was made for a door, words over its top and foot: the part of its box (top, foot) the monitor shows
local FRAME = { slots = { 0.06, 0.8 }, roulette = { 0, 1 }, blackjack = { 0, 0.8 }, holdem = { 0, 0.76 },
                race = { 0.06, 0.9 }, fight = { 0.06, 0.88 } }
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

return function(env, Ck, Cs, st, games, nameKey, tagKey, session)
  local K, T, C = env.K, env.T, Ck.C
  local RK = Ck.ROCKET
  local Sl = env.slots
  local L = { HIT = HIT, PRIZES = PRIZES, LAUNCH = LAUNCH, CAGE = CAGE, LEDGER = LEDGER, TILE = TILE }
  local function G() return K.graphics() end
  local function now() return env.now and env.now() or 0 end
  local numText = K.textCache(function(n) return tostring(n) end)
  local timesText = K.textCache(function(n) return "×" .. tostring(n) end)
  local raceText = K.textCache(function(n) return T.f("race.race", n) end)

  -- what the tags say (read in L.refresh), the ticker's lines, Meowth's hop
  local live = { free = false, last = -1, seat = 0, race = 1, top = 0 }
  local best, least = {}, {}
  local news = { n = 0, text = {}, amount = {}, w = {}, total = 0, measured = false }
  -- the feed: its lines' words, chips, tickets (made in L.refresh)
  local feed = { n = 0, text = {}, chips = {}, tickets = {}, cut = {}, cutS = {}, cutW = {} }
  -- the prize drop: the prize, whether it's a limited one, the words for when they change (made as the minute turns)
  local drop = { p = false, limited = false, at = -1, key = -1, text = "" }
  -- the motion: the drum's place, Meowth's hop / the monitor's flick, the last frame's clock
  local mv = { disp = 1, lastT = false, hopAt = -10 }

  local function say(text, amount)
    news.n = news.n + 1
    news.text[news.n], news.amount[news.n] = text, amount or false
  end
  local FEED_KEY = { buy = "ledger.tag.buy", cash = "ledger.tag.cash", trade = "ledger.tag.trade", pawn = "ledger.tag.pawn",
                     redeem = "ledger.tag.redeem", forfeit = "ledger.tag.forfeit", prize = "ledger.tag.prize" }
  local function refreshFeed()
    feed.n = 0
    for _, e in ipairs(Cs.ledger and Cs.ledger() or {}) do
      if feed.n >= FEED_MAX then break end
      local text
      if e.kind == "round" then text = T("casino.game." .. tostring(e.game))
      elseif FEED_KEY[e.kind] then text = T(FEED_KEY[e.kind])
      else text = tostring(e.kind) end
      feed.n = feed.n + 1
      feed.text[feed.n], feed.chips[feed.n], feed.tickets[feed.n] = text, tonumber(e.chips) or 0, tonumber(e.tickets) or 0
      feed.cut[feed.n] = false
    end
  end
  -- (a row's words shortened with an ellipsis to fit beside its amount: K.fit stops at a floor. Made again only when
  -- the room or the size changes)
  local function feedText(i, size, room)
    if feed.cut[i] and feed.cutS[i] == size and feed.cutW[i] == room then return feed.cut[i] end
    local text = feed.text[i]
    if K.width(text, size) > room then
      local n = #text
      repeat
        n = n - 1
        while n > 0 and text:byte(n + 1) and text:byte(n + 1) >= 0x80 and text:byte(n + 1) < 0xC0 do n = n - 1 end
        text = feed.text[i]:sub(1, n) .. "…"
      until n <= 1 or K.width(text, size) <= room
    end
    feed.cut[i], feed.cutS[i], feed.cutW[i] = text, size, room
    return text
  end
  -- (the drop's prize name: one line when it fits, else broken at a space into two -- "10th Anniversary" / "Latios":
  -- an ellipsis would cut the Pokémon off -- the second cut short only if it still can't fit; made when the name, size
  -- or room changes)
  local dropCut = { name = false, size = -1, room = -1, l1 = "", l2 = "" }
  local function cutTo(text, size, room)
    if K.width(text, size) <= room then return text end
    local n = #text
    local out = text
    repeat
      n = n - 1
      while n > 0 and text:byte(n + 1) and text:byte(n + 1) >= 0x80 and text:byte(n + 1) < 0xC0 do n = n - 1 end
      out = text:sub(1, n) .. "…"
    until n <= 1 or K.width(out, size) <= room
    return out
  end
  local function dropLines(name, size, room)
    local c = dropCut
    if c.name == name and c.size == size and c.room == room then return c.l1, c.l2 end
    c.name, c.size, c.room = name, size, room
    if K.width(name, size) <= room then
      c.l1, c.l2 = name, ""
    else
      -- (the last space that leaves a first line that fits; none: the whole name cut short on one line)
      local at
      for i = #name - 1, 2, -1 do
        if name:byte(i) == 32 and K.width(name:sub(1, i - 1), size) <= room then at = i; break end
      end
      if at then
        c.l1, c.l2 = name:sub(1, at - 1), cutTo(name:sub(at + 1), size, room)
      else
        c.l1, c.l2 = cutTo(name, size, room), ""
      end
    end
    return c.l1, c.l2
  end
  -- (the drop: the dearest of the day's limited prizes, else the dearest prize there is)
  local function refreshDrop()
    drop.p, drop.limited, drop.key = false, false, -1
    if not (Sl and Sl.prizes) then return end
    if Sl.refresh and session then pcall(Sl.refresh, session(), os.time()) end
    local ok, list = pcall(Sl.prizes)
    if not ok or type(list) ~= "table" then return end
    local lim = Sl.limitedCount and Sl.limitedCount() or 0
    for i, p in ipairs(list) do
      local isLim = i <= lim
      if (isLim or lim == 0) and (not drop.p or (p.cost or 0) > (drop.p.cost or 0)) then drop.p, drop.limited = p, isLim end
    end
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
      -- (the least it takes: a line's least bet, a chip, the least stake, the smallest table's buy-in)
      local m = Cs[id]
      if id == "slots" then least[id] = Sl and Sl.BETS and Sl.BETS[1] or 1
      elseif id == "roulette" then least[id] = Cs.CHIPS and Cs.CHIPS[1] or 1
      elseif id == "holdem" then least[id] = m and m.TABLES and m.TABLES[1] and m.TABLES[1].buy or 0
      else least[id] = m and m.STAKES and m.STAKES[1] or 1 end
    end
    news.n, news.measured = 0, false
    say(T("casino.news.welcome"))
    if live.free then say(T("casino.news.free")) end
    if live.seat > 0 then say(T("casino.news.seat"), live.seat) end
    for _, id in ipairs(games) do
      if (best[id] or 0) > 0 then say(T.f("casino.news.best", T(nameKey[id])), best[id]) end
    end
    say(T("casino.news.tickets"))
    say(T("casino.news.cage"))
    say(T("casino.news.prizes"))
    refreshFeed()
    refreshDrop()
    drop.at = -1
  end
  function L.moved() mv.hopAt = K.t or 0 end
  -- (once a second: when the limited prizes change, its words made again when the minute turns)
  local function dropTick()
    local t = now()
    if t < drop.at then return end
    drop.at = t + 1
    if not (drop.limited and Sl and Sl.refresh and session) then return end
    local ok, left = pcall(Sl.refresh, session(), os.time())
    if not ok or not left then return end
    local hrs, mins = floor(left / 3600), floor(left % 3600 / 60)
    local key = hrs * 60 + mins
    if key ~= drop.key then
      drop.key = key
      drop.text = T.f("slots.limitedIn", hrs > 0 and T.f("slots.hm", hrs, mins) or T.f("slots.m", max(1, mins)))
    end
  end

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

  -- ------- the ticker along the foot: Meowth in his box calling it, the Cage's and the Vault's buttons

  -- a Rocket Ticket: a gold stub with notched ends
  local function ticket(x, y, s, a)
    K.col(C.gold, a)
    K.box("fill", K.R(x, y, s * 1.5, s), s * 0.15)
    local g = G()
    K.col(RK.obsidian, a)
    g.circle("fill", K.X(x), K.Y(y + s / 2), s * 0.22 * K.sc)
    g.circle("fill", K.X(x + s * 1.5), K.Y(y + s / 2), s * 0.22 * K.sc)
    K.col(C.goldDark, a)
    K.box("fill", K.R(x + s * 0.45, y + s * 0.2, s * 0.6, s * 0.6), s * 0.1)
  end

  local function drawTicker(x, y, w, clock)
    local bw = 13
    -- (Meowth's box)
    K.themeHold(true)
    local box = K.R(x, y, bw, TICKER_H)
    Ck.chamfer(box, 1.8, RK.obsidian, 0.95, RK.crimson, 0.85)
    K.themeHold(false)
    local foot = y + TICKER_H - 0.8
    local px = Ck.snap(min(11 / Ck.spriteH("52"), 1))
    local cx = x + bw / 2
    local since = (K.t or 0) - mv.hopAt
    local ok
    if since >= 0 and since < Ck.animLen("52", "Hop") then ok = Ck.spriteOnce("52", "Hop", since, cx, foot, px, false)
    else ok = Ck.sprite("52", "Idle", clock, cx, foot, px, false) end
    if not ok then monFallback(52, cx, foot + 1, 9) end
    -- (the band the news runs along)
    local b = K.R(x + bw + 1.6, y, w - bw - 1.6, TICKER_H)
    K.themeHold(true)
    Ck.chamfer(b, 1.8, RK.obsidian, 0.9, RK.slate, 0.9)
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
            K.col(RK.crimson)
            K.box("fill", K.R(ix + 2.2, y + TICKER_H / 2 - 0.7, 1.4, 1.4), 0)
            K.text(news.text[i], ix + 8, ty, 3.8, RK.amber)
            if news.amount[i] then Ck.money(news.amount[i], ix + 8 + K.width(news.text[i], 3.8) + 2.5, ty, 3.8, RK.white) end
          end
          ix = ix + tw
        end
      end
      K.scissor(st.clip)
    end
    K.themeHold(false)
  end
  -- a quick way: a chamfered button, its word; `gold`: amber filled, else crimson-edged
  local function quick(b, word, gold, arg)
    K.themeHold(true)
    if gold then
      Ck.chamfer(b, 1.8, RK.amber, 0.95, K.light(RK.amber, 0.3), 0.9)
      K.slash(b, 0.12, 0.08)
    else
      Ck.chamfer(b, 1.8, RK.gunmetal, 0.95, RK.crimson, 1)
    end
    local fs = K.fit(word, 3.6, b[3] - 3)
    K.bold(word, b[1], b[2] + (b[4] - fs) / 2 - fs * 0.12, fs, gold and RK.obsidian or RK.white, "center", b[3])
    K.themeHold(false)
    K.addHit(b, "win", arg)
  end

  -- ------- the directory: the drum of names
  local function drawDirectory(b, dt)
    local n = #games
    local x, y, w, h = b[1], b[2], b[3], b[4]
    K.themeHold(true)
    Ck.chamfer(b, 2.4, RK.gunmetal, 0.92, RK.slate, 0.9)
    K.themeHold(false)
    if n == 0 then return end
    -- (the drum's place glides to the cursor, the short way round)
    local diff = st.cursor - mv.disp
    if diff > n / 2 then diff = diff - n elseif diff < -n / 2 then diff = diff + n end
    if abs(diff) < 0.002 then mv.disp = st.cursor
    else mv.disp = (mv.disp - 1 + diff * min(1, dt * 14)) % n + 1 end
    local slots = max(1, n)
    local rh = min(13, (h - 3) / slots)
    local py = y + (h - rh * slots) / 2
    local mid = floor((slots - 1) / 2 + 0.5)
    local clip = K.R(x + 0.6, py, w - 1.2, rh * slots)
    -- (the band: the middle row)
    local band = K.R(x + 1.6, py + mid * rh + 0.4, w - 3.2, rh - 0.8)
    K.themeHold(true)
    Ck.chamfer(band, 1.6, RK.crimson, 0.24, RK.crimson, 1)
    Ck.glow(band[1] + band[3] / 2, band[2] + band[4] / 2, band[3] * 0.6, band[4] * 1.2, RK.crimson, 0.18)
    K.chevron(band[1] + band[3] - 2.6, band[2] + band[4] / 2, 2, RK.crimson, -1)
    K.themeHold(false)
    K.scissor(clip)
    local fs0 = min(4.8, rh * 0.46)
    for i = 1, n do
      local d = ((i - mv.disp) + n / 2) % n - n / 2
      -- (a row going out of one end comes in at the other)
      for pass = 1, 2 do
        local dd = pass == 1 and d or (d >= n / 2 - 1 and d - n or (d < -n / 2 + 1 and d + n or nil))
        if dd then
          local ry = py + (mid + dd) * rh
          if ry + rh > py and ry < py + rh * slots then
            local far = abs(dd)
            local a = max(0.42, 1 - far * 0.17)
            local fs = fs0 * (1 - min(0.22, far * 0.07))
            local indent = min(5, far * far * 0.8)
            local id = games[i]
            local name = T(nameKey[id])
            local on = far < 0.5
            local tx = x + 6.5 + indent
            K.themeHold(true)
            K.col(TILE[id], a)
            K.box("fill", K.R(tx - 3, ry + rh / 2 - fs * 0.45, 1.1, fs * 0.9), 0)
            K.themeHold(false)
            local size = K.fit(name, fs, w - (tx - x) - 6)
            local ty = ry + (rh - size) / 2 - size * 0.12
            if on then K.bold(name, tx, ty, size, RK.white)
            else K.text(name, tx, ty, size, RK.ash, nil, nil, a) end
            if pass == 1 then K.addHit(K.R(x, ry, w, rh), "win", HIT + i, clip) end
          end
        end
      end
    end
    K.scissor(st.clip)
    Ck.brackets(b, 2.6, RK.crimson, 0.55)
  end

  -- ------- the monitor: the chosen game playing, its name over it, the strip under it
  local function drawMonitor(b, clock)
    local n = #games
    local id = games[st.cursor]
    if not id then return end
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local stripH = h >= 50 and 11 or 0
    local fb = K.R(x, y, w, h - stripH - (stripH > 0 and 1.6 or 0))
    K.themeHold(true)
    Ck.chamfer(fb, 3, RK.obsidian, 0.95, RK.slate, 1)
    -- (its name and line in a band over the screen, when it's tall enough)
    local nameH = fb[4] >= 44 and 8.4 or 0
    if nameH > 0 then
      local name = T(nameKey[id])
      local tag = T(tagKey[id])
      local fs = K.fit(name, 4.8, fb[3] * 0.62)
      K.bold(name, fb[1] + 3.4, fb[2] + 1.6 + (nameH - fs) / 2 - fs * 0.1, fs, RK.white)
      local room = fb[3] - K.width(name, fs) - 11
      local ts = K.fit(tag, 3.2, room)
      if room > 24 and K.width(tag, ts) <= room then
        K.text(tag, fb[1] + 3.4, fb[2] + 2 + (nameH - ts) / 2, ts, RK.ash, "right", fb[3] - 6.8)
      end
    end
    local p = K.R(fb[1] + 2.2, fb[2] + 2.2 + nameH, fb[3] - 4.4, fb[4] - 4.4 - nameH)
    local bg = BG[id]
    K.grad(p, 0, bg[1], bg[2])
    K.scissor(p)
    local fr = FRAME[id]
    local sh = p[4] / (fr[2] - fr[1])
    PIC[id](K.R(p[1], p[2] - fr[1] * sh, p[3], sh), clock, true)
    K.scissor(p)
    -- (a new one: a flick through black)
    local since = (K.t or 0) - mv.hopAt
    if since >= 0 and since < 0.22 then
      K.col(C.black, 0.85 * (1 - since / 0.22))
      K.box("fill", p, 0)
    end
    K.scissor(st.clip)
    K.ring(p, 0, C.white, 0.08, 0.3)
    K.themeHold(false)
    Ck.brackets(fb, 3.4, RK.crimson, 0.85)
    K.addHit(fb, "win", LAUNCH)
    if stripH <= 0 then return end
    -- (the strip: what's on there now, the least it takes, PLAY)
    local sy = y + h - stripH
    K.themeHold(true)
    Ck.chamfer(K.R(x, sy, w, stripH), 2, RK.gunmetal, 0.95, RK.slate, 0.9)
    K.themeHold(false)
    local tagW = (w > 90) and 26 or 0
    if tagW > 0 then drawTag(id, x + 2.6, sy + (stripH - 5.8) / 2, clock) end
    local pw = min(30, w * 0.28)
    local pb = K.R(x + w - pw - 1.6, sy + 1.4, pw, stripH - 2.8)
    K.themeHold(true)
    Ck.chamfer(pb, 1.8, RK.crimson, 1, K.light(RK.crimson, 0.35), 0.9)
    K.slash(pb, 0.12, 0.08)
    local word = T("casino.play")
    local ws = K.fit(word, 4, pb[3] - 7)
    local wx = pb[1] + (pb[3] - K.width(word, ws) - 3.6) / 2
    K.bold(word, wx, pb[2] + (pb[4] - ws) / 2 - ws * 0.12, ws, RK.white)
    local ax = wx + K.width(word, ws) + 1.6
    G().polygon("fill", K.X(ax), K.Y(pb[2] + pb[4] / 2 - 1.5), K.X(ax + 2.2), K.Y(pb[2] + pb[4] / 2), K.X(ax), K.Y(pb[2] + pb[4] / 2 + 1.5))
    K.themeHold(false)
    K.addHit(pb, "win", LAUNCH)
    -- (the least: "From" / "Buy-in" and the chips)
    local m = least[id] or 0
    if m > 0 then
      local word2 = T(id == "holdem" and "casino.buyIn" or "casino.from")
      local mw = Ck.moneyW(m, 3.8)
      local rx = pb[1] - 3
      local lw = K.width(word2, 3.2)
      if rx - mw - lw - 2 > x + tagW + 4 then
        Ck.money(m, rx, sy + (stripH - 3.8) / 2 - 0.4, 3.8, RK.amber, "right")
        K.text(word2, rx - mw - 1.6 - lw, sy + (stripH - 3.2) / 2 - 0.2, 3.2, RK.ash)
      end
    end
  end

  -- ------- the feed: the Ledger's last entries; the prize drop under it
  local function drawFeed(b, withDrop, clock)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local dh = (withDrop and drop.p) and min(27, h * 0.42) or 0
    local fb = K.R(x, y, w, h - (dh > 0 and dh + 2 or 0))
    K.themeHold(true)
    Ck.chamfer(fb, 2.4, RK.gunmetal, 0.92, RK.slate, 0.9)
    -- (the title, LEDGER)
    local cap = T("casino.feed.title")
    local view = T("casino.feed.view")
    local vw = K.width(view, 3) + 4
    -- (K.fit stops at a floor: a title that still doesn't fit beside the link gives way to it)
    local room = fb[3] - vw - 8
    local cs = K.fit(cap, 3, room)
    if K.width(cap, cs) <= room then K.bold(cap, fb[1] + 3, fb[2] + 2.2, cs, RK.ash) end
    K.bold(view, fb[1] + fb[3] - vw - 3, fb[2] + 2.2, 3, RK.amber)
    K.chevron(fb[1] + fb[3] - 3.6, fb[2] + 4, 1.4, RK.amber, 1)
    K.addHit(K.R(fb[1] + fb[3] - vw - 6, fb[2], vw + 6, 8), "win", LEDGER)
    K.col(RK.slate)
    K.box("fill", K.R(fb[1] + 2, fb[2] + 7.6, fb[3] - 4, 0.3), 0)
    local ly, lh = fb[2] + 8.6, fb[4] - 10
    if feed.n == 0 then
      local e1, e2 = T("casino.feed.empty"), T("casino.feed.emptyHint")
      K.bold(e1, fb[1] + 2, ly + lh / 2 - 6, K.fit(e1, 3.4, fb[3] - 4), RK.white, "center", fb[3] - 4)
      K.text(e2, fb[1] + 4, ly + lh / 2 - 0.6, 3, RK.ash, "center", fb[3] - 8)
    else
      -- (as many rows as there's room for at a size that reads)
      local rows = max(1, min(feed.n, floor(lh / 6.6)))
      local rh = min(8, lh / rows)
      for i = 1, rows do
        local ry = ly + (i - 1) * rh
        local chips, tk = feed.chips[i], feed.tickets[i]
        local fs = min(3.6, rh * 0.5)
        local amountW
        if chips ~= 0 then
          local c = chips > 0 and RK.green or RK.crimson
          local mw = Ck.money(abs(chips), fb[1] + fb[3] - 3, ry + (rh - fs) / 2 - 0.3, fs, c, "right")
          local sign = chips > 0 and "+" or "-"
          K.text(sign, fb[1] + fb[3] - 3.6 - mw - K.width(sign, fs), ry + (rh - fs) / 2 - 0.3, fs, c)
          amountW = mw + K.width(sign, fs) + 1
        elseif tk ~= 0 then
          local tt = numText(abs(tk))
          local tw = K.width(tt, fs)
          K.text(tt, fb[1] + fb[3] - 3 - tw, ry + (rh - fs) / 2 - 0.3, fs, C.gold)
          ticket(fb[1] + fb[3] - 3 - tw - fs * 1.7, ry + rh / 2 - fs * 0.38, fs * 0.76)
          amountW = tw + fs * 1.9
        else amountW = 0 end
        local room = fb[3] - amountW - 9
        local ls = K.fit(feed.text[i], fs, room)
        K.text(feedText(i, ls, room), fb[1] + 3, ry + (rh - fs) / 2 - 0.3, ls, RK.white)
      end
    end
    K.themeHold(false)
    if dh <= 0 or not drop.p then return end
    -- (the prize drop)
    dropTick()
    local db = K.R(x, y + h - dh, w, dh)
    K.themeHold(true)
    Ck.chamfer(db, 2.4, RK.obsidian, 0.94, RK.amber, 0.75)
    local word = T("casino.drop")
    local wsz = K.fit(word, 3, db[3] * 0.5)
    K.bold(word, db[1] + 3, db[2] + 2, wsz, RK.amber)
    if drop.limited and drop.text ~= "" then
      -- (when it changes, beside the title only where both fit: K.fit stops at a floor, and a longer one wrapped onto the
      -- prize's name -- Japanese; the Prize Vault says it too)
      local room = db[3] - 9 - K.width(word, wsz)
      local tsz = K.fit(drop.text, 2.8, room)
      if K.width(drop.text, tsz) <= room then
        K.text(drop.text, db[1] + 3, db[2] + 2.2, tsz, RK.ash, "right", db[3] - 6)
      end
    end
    K.themeHold(false)
    local p = drop.p
    local ps = min(14, dh - 9)
    local px, py = db[1] + 3, db[2] + 7.6
    Ck.glow(px + ps / 2, py + ps / 2, ps * 0.8, ps * 0.7, RK.amber, 0.22)
    if p.kind == "mon" then
      if env.monIcon then pcall(env.monIcon, p.id, px, py, ps, floor(clock * 3) % 2, 1, 1, 1, 1) end
    elseif env.itemIcon then pcall(env.itemIcon, p.id, px + ps * 0.1, py + ps * 0.1, ps * 0.8, 1) end
    K.rescissor()
    K.themeHold(true)
    local tx = px + ps + 2.4
    local nm = p.name or "?"
    local room = db[1] + db[3] - tx - 3
    local ns = K.fit(nm, 3.8, room)
    local l1, l2 = dropLines(nm, ns, room)
    local cy = py + 5.4
    if l2 ~= "" then
      -- (two lines: a little smaller, the cost under both)
      ns = min(ns, 3.4)
      l1, l2 = dropLines(nm, ns, room)
      K.bold(l1, tx, py - 0.4, ns, RK.white)
      if l2 ~= "" then K.bold(l2, tx, py - 0.4 + ns * 1.12, ns, RK.white) end
      cy = py - 0.4 + ns * 2.3
    else
      K.bold(l1, tx, py + 0.4, ns, RK.white)
    end
    local ct = numText(p.cost or 0)
    ticket(tx, cy + 0.9, 3)
    K.text(ct, tx + 5.6, cy, 3.6, C.gold)
    K.themeHold(false)
    Ck.brackets(db, 2.4, RK.amber, 0.5)
    K.addHit(db, "win", PRIZES)
  end

  function L.draw(x, y, w, h, clock, portrait)
    local dt = mv.lastT and max(0, min(0.1, clock - mv.lastT)) or 0
    mv.lastT = clock
    local n = #games
    if st.cursor > n then st.cursor = max(1, n) end
    local since = clock - st.openedAt
    -- (the ticker along the foot, when there's the room)
    local ticker = h > 70 and w > 100
    local mh = ticker and h - TICKER_H - GAP or h
    local upright = portrait or h > w * 1.15
    local e = K.stagger(since, 0, 0.05, 0.3)
    K.rise(e, 6)
    if upright then
      -- the monitor over the directory, the feed under them when there's room
      local monH = min(mh * 0.4, w * 0.62)
      local dirH = min(n * 10.5 + 4, mh - monH - GAP)
      drawMonitor(K.R(x, y, w, monH), clock)
      drawDirectory(K.R(x, y + monH + GAP, w, dirH), dt)
      local rest = mh - monH - dirH - GAP * 2
      if rest >= 30 then drawFeed(K.R(x, y + monH + dirH + GAP * 2, w, rest), rest >= 66, clock) end
    elseif w >= 190 then
      -- the three zones
      local dw, fw = floor(w * 0.26), floor(w * 0.27)
      local cw = w - dw - fw - GAP * 2
      drawDirectory(K.R(x, y, dw, mh), dt)
      drawMonitor(K.R(x + dw + GAP, y, cw, mh), clock)
      drawFeed(K.R(x + dw + cw + GAP * 2, y, fw, mh), mh >= 70, clock)
    else
      -- narrow: the directory and the monitor
      local dw = floor(w * 0.38)
      drawDirectory(K.R(x, y, dw, mh), dt)
      drawMonitor(K.R(x + dw + GAP, y, w - dw - GAP, mh), clock)
    end
    K.settle(e)
    if ticker then
      -- (the Cage's and the Vault's buttons at the ticker's end)
      local w1, w2 = T("casino.game.cage"), T("casino.game.prizes")
      local b1 = min(w * 0.18, K.width(w1, 3.6) + 7)
      local b2 = min(w * 0.22, K.width(w2, 3.6) + 7)
      local ty = y + h - TICKER_H
      drawTicker(x, ty, w - b1 - b2 - GAP * 2, clock)
      quick(K.R(x + w - b1 - b2 - GAP, ty, b1, TICKER_H), w1, false, CAGE)
      quick(K.R(x + w - b2, ty, b2, TICKER_H), w2, true, PRIZES)
    end
  end

  L.refresh()
  return L
end
