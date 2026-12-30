-- R//OCKET.EXE's lobby: the terminal of a casino with six shows on. Over a foot with Meowth's ticker and two doors:
--   the directory   every game on a drum that turns round (the chosen one its hero: the game's colour, its host's
--                   face big, its name, who hosts it; the others smaller and dimmer as they're farther; `disp` glides
--                   to the cursor the short way). Upright on a small screen it's a row of six channel buttons, a host's
--                   face on each, the chosen one lit by a frame that glides
--   the monitor     the chosen table live, its room in miniature with its host in it (Rotom nudging a reel from its
--                   dock, Hitmontop twirling on his stage while the wheel turns, Honchkrow dealing under a rafter of
--                   Murkrows that come and go, Meowscarada under the moonlit window with two guests, Passimian and
--                   Cinderace's booth over the runners, Marowak ringside by two fighters). A bezel over it: the channel,
--                   the game, what's on there now (the last number, free spins waiting, a seat kept, the race's number),
--                   LIVE. Another game: the picture rolls over with static, the channel's number up a moment
--   the host's row  under the monitor: the host's face (Hs.cam), its name on a plate with the game's line, and every so
--                   often its invitation in its own voice (the shared speech panel: "host.lobby.<host>.<n>", in turn;
--                   Flame Body Derby's two take turns); the least it takes and PLAY beside it
--   the feed        the Ledger's last entries as rows: an icon by kind (a buy, a cash-out, a round in its game's colour,
--                   a prize, a pawn ...), what it was, won or lost, the amount, how long ago (Cs.ledger: real ones only;
--                   none yet says so), LEDGER to it all. Where there's no room for it, its newest entry on one line
--   the prize drop  the day's dearest limited prize in the Prize Vault on a plinth under a light, what it costs and
--                   when the limited ones change (Sl.refresh's real clock; a prize with no clock gets none)
-- and along the foot Meowth in his box calling the ticker (the best wins, what the tickets are for), then the two
-- places: the Cage (Persian behind its bars) and the Prize Vault (Gholdengo in its door). Upright the two are tiles
-- over the ticker, with what each is for.
-- The shapes: wide (three columns), the Kanto Gear panel (the drum, with the drop under it, beside the monitor),
-- upright and tall (the monitor over the drum and the feed), upright and small (the monitor over the six buttons).
--
--   L = lobby(env, Ck, Cs, st, games, nameKey, tagKey, session)   (src/apps/casino.lua, the host: st its state --
--       cursor, openedAt, clip; games the ids on show; the words' keys by id; session() the save)
--   L.refresh()   what the tags, the feed, the stakes, the drop and the ticker say, read again (the lobby opened, a
--                 game left: never per frame)
--   L.pointer(phase, x, y, id) -> true when it's the drum's: dragged round, flicked to spin on, caught ; L.wheel(dy, x, y)
--                 the mouse's wheel over it ; L.onRow, called as each game passes the middle
--   L.moved()     the cursor moved: Meowth hops (the monitor follows the cursor by itself)
--   L.draw(x, y, w, h, clock, portrait)   hits "win": L.HIT + i a game's row, L.LAUNCH, L.CAGE, L.PRIZES (the Vault's
--       button, the drop), L.LEDGER
--   L.TILE[id]    a game's colour ; L.HOSTS[id] its hosts' sprites ; L._test (the tests': state, hosts, greet)
-- Nothing here makes a table or a string per frame: the feed's and the ticker's words are made in L.refresh, the
-- drop's clock and the feed's "ago" when their minute turns, a host's line is a word already there (T(key)).
-- K.grad keeps a mesh per size: only on boxes whose size doesn't move.

local floor, max, min, sin, cos, abs, pi, ceil = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi, math.ceil

-- The lobby runs interpreted, as Midnight Masquerade does: its draw is six live scenes, the drum and the feed,
-- branching on every game, host and shape, and the JIT kept recording traces through it it couldn't finish -- up to
-- 6 KB a frame on the heap in bursts on the Kanto Gear panel, where interpreted the same frames read 0.1. The draw is
-- a few hundred calls into the kit: nothing the interpreter is slow at.
do
  local jitlib = rawget(_G, "jit")
  if type(jitlib) == "table" and type(jitlib.off) == "function" then jitlib.off(true, true) end
end

local HIT, PRIZES, LAUNCH, CAGE, LEDGER = 9000, 9101, 9102, 9103, 9104
local GAP = 2.2
local FEED_MAX = 8
local CH_T = 0.5                         -- a channel change
local GREET_HOLD, GREET_REST = 7.5, 4.5  -- an invitation up; the name plate between two
-- each game's colour, its hosts (their sprites' keys: faces "<key>_f")
local TILE = {
  slots = { 150, 90, 255 }, roulette = { 232, 60, 80 }, blackjack = { 40, 170, 110 },
  holdem = { 70, 140, 255 }, race = { 255, 150, 50 }, fight = { 240, 60, 70 },
}
local HOSTS = { slots = { "rotom" }, roulette = { "hitmontop" }, blackjack = { "honchkrow" }, holdem = { "meowscarada" },
                race = { "passimian", "cinderace" }, fight = { "marowak" } }
local GREET_FACE = { rotom = { "Happy", "Inspired", "Joyous" }, hitmontop = { "Happy", "Inspired", "Happy" },
                     honchkrow = { "Normal", "Determined", "Happy" }, meowscarada = { "Happy", "Normal", "Inspired" },
                     passimian = { "Normal", "Normal", "Normal" }, cinderace = { "Happy", "Joyous", "Determined" },
                     marowak = { "Determined", "Shouting", "Happy" } }
local FEED_KEY = { buy = "ledger.tag.buy", cash = "ledger.tag.cash", trade = "ledger.tag.trade", pawn = "ledger.tag.pawn",
                   redeem = "ledger.tag.redeem", forfeit = "ledger.tag.forfeit", prize = "ledger.tag.prize",
                   gift = "ledger.tag.gift", dojo = "ledger.tag.dojo" }
local AMBER, GOLD, GOLDHI, GOLDLO = { 255, 196, 84 }, { 252, 204, 60 }, { 255, 232, 130 }, { 170, 116, 16 }
local RED, INK, GREEN = { 214, 36, 56 }, { 40, 36, 52 }, { 36, 150, 86 }
local REDHI, INKHI, GREENHI = { 244, 86, 100 }, { 86, 80, 104 }, { 70, 200, 126 }
local WHITE, BLACK = { 255, 255, 255 }, { 0, 0, 0 }
local SHADE0, SHADE1 = { 0, 0, 0, 0 }, { 0, 0, 0, 0.5 }
-- the feed's icons: a kind's colour
local KIND_C = { buy = { 34, 197, 94 }, cash = { 245, 158, 11 }, trade = { 80, 200, 230 }, pawn = { 217, 30, 54 },
                 redeem = { 34, 197, 94 }, forfeit = { 139, 147, 167 }, prize = { 252, 204, 60 },
                 gift = { 252, 204, 60 }, dojo = { 232, 70, 46 } }
-- the rooms' colours, by game
local PAL = {
  slots = { top = { 78, 40, 150 }, foot = { 26, 12, 62 }, floor = { 44, 22, 92 }, floorLo = { 20, 8, 48 }, line = { 180, 130, 255 },
            cab = { 62, 34, 120 }, cabLo = { 30, 14, 66 }, well = { 12, 6, 30 }, reel = { 250, 246, 255 }, reelLo = { 206, 190, 240 },
            seven = { 130, 70, 240 }, leaf = { 110, 204, 90 }, gem = { 60, 210, 140 }, bolt = { 255, 220, 70 },
            dock = { 80, 220, 240 }, dockLo = { 20, 30, 60 } },
  roulette = { top = { 74, 16, 40 }, foot = { 22, 5, 16 }, fold = { 0, 0, 0 }, wood = { 112, 66, 34 }, woodHi = { 160, 104, 58 },
               woodLo = { 62, 34, 16 }, brass = { 214, 166, 70 }, brassHi = { 255, 226, 140 }, brassLo = { 122, 84, 26 },
               floor = { 40, 10, 24 }, floorLo = { 14, 3, 10 }, rope = { 252, 204, 60 } },
  blackjack = { loft = { 38, 27, 52 }, loftLo = { 14, 10, 22 }, beam = { 104, 72, 52 }, beamLo = { 46, 28, 22 },
                lamp = { 255, 196, 110 }, brass = { 196, 150, 70 }, felt = { 40, 150, 92 }, feltLo = { 12, 78, 48 },
                wood = { 160, 104, 58 }, woodLo = { 62, 34, 16 }, print = { 250, 214, 110 }, feather = { 76, 84, 150 },
                shoe = { 30, 26, 40 }, shoeHi = { 70, 62, 100 } },
  holdem = { top = { 30, 24, 74 }, foot = { 10, 8, 30 }, sky = { 22, 34, 90 }, skyLo = { 60, 80, 160 }, moon = { 255, 246, 214 },
             frame = { 150, 110, 60 }, drape = { 150, 26, 50 }, drapeLo = { 86, 12, 32 }, rope = { 252, 204, 60 },
             felt = { 44, 108, 180 }, feltLo = { 14, 50, 100 }, wood = { 140, 88, 48 }, woodLo = { 62, 34, 16 },
             petal = { 255, 130, 180 }, light = { 255, 214, 130 }, mask = { 240, 210, 120 } },
  race = { sky = { 60, 34, 96 }, skyLo = { 240, 130, 66 }, stand = { 40, 22, 56 }, standLo = { 26, 14, 40 }, window = { 255, 214, 130 },
           dirt = { 176, 120, 74 }, dirtLo = { 118, 76, 46 }, rail = { 250, 244, 232 }, grass = { 70, 130, 70 },
           glass = { 24, 28, 50 }, glassLo = { 70, 48, 58 }, desk = { 14, 16, 22 } },
  fight = { top = { 48, 18, 62 }, foot = { 14, 6, 22 }, crowd = { 58, 30, 78 }, crowd2 = { 40, 20, 56 }, ring = { 156, 40, 46 },
            ringHi = { 200, 70, 66 }, apron = { 96, 20, 30 }, apronLo = { 50, 10, 18 }, rope = { 240, 236, 246 },
            red = { 236, 70, 86 }, blue = { 80, 150, 255 }, desk = { 14, 16, 22 } },
}
-- the mini wheel's pockets (round from the green one), the drum's reels' middle row
local POCKET = { 0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23 }
local RUNNERS = { "78", "77", "78s", "77s" }

return function(env, Ck, Cs, st, games, nameKey, tagKey, session)
  local K, T, C = env.K, env.T, Ck.C
  local RK = Ck.ROCKET
  local Sl = env.slots
  local Hs = env.casinoHs
  local L = { HIT = HIT, PRIZES = PRIZES, LAUNCH = LAUNCH, CAGE = CAGE, LEDGER = LEDGER, TILE = TILE, HOSTS = HOSTS, MEOWTH = 9106 }
  local Sc, D = {}, {}    -- the monitor's scenes by game ; the lobby's parts
  local function G() return K.graphics() end
  local function now() return env.now and env.now() or 0 end
  local numText = K.textCache(function(n) return tostring(n) end)
  local plusText = K.textCache(function(n) return "+" .. tostring(n) end)
  local timesText = K.textCache(function(n) return "×" .. tostring(n) end)
  local raceText = K.textCache(function(n) return T.f("race.race", n) end)

  -- what the tags say (read in L.refresh), the ticker's lines
  local live = { free = false, last = -1, seat = 0, race = 1, top = 0 }
  local best, least = {}, {}
  local news = { n = 0, text = {}, amount = {}, w = {}, total = 0, measured = false }
  -- the feed's rows (made in L.refresh; a row's "ago" again as its minute turns)
  local feed = { n = 0, title = {}, tag = {}, kind = {}, game = {}, chips = {}, tickets = {}, yen = {}, tone = {}, t = {},
                 ago = {}, agoKey = {} }
  -- the prize drop: the prize, whether it's a limited one, the words for when they change (made as the minute turns)
  local drop = { p = false, limited = false, at = -1, key = -1, text = "" }
  -- the motion: the drum's place, Meowth's hop, the last frame's clock; the monitor: what's on it (its index, since
  -- when), what it's rolling over from; when the host next speaks; a scissor kept while a scene narrows it; text sizes'
  -- step on a small screen
  local mv = { disp = 1, lastT = false, hopAt = -10, show = false, showI = 1, tuneAt = 0, from = false, fromAt = 0,
               chAt = -10, chDir = 1, greetAt = false, sx = false, sy = 0, sw = 0, sh = 0, clipped = false, z = 1,
               needW = -1, needS = -1, needH = 0, needZ = 0 }
  -- the hosts: by game { h, h2, said (who spoke last), turn } ; each host's invitations (keys, faces, the next)
  local hosts, greet = {}, {}
  -- words made in L.refresh: a channel's "CH 01", who hosts a game (both names; the first alone)
  local chText, hostLine, hostOne = {}, {}, {}
  -- a game's name in two (broken at the space nearest its middle; B false: one word)
  local nameA, nameB = {}, {}

  for _, id in ipairs(games) do
    local keys = HOSTS[id]
    if Hs and keys then
      local hs = { said = 1, turn = 1 }
      for k, key in ipairs(keys) do
        -- (its lines are shown from here, in turn: the kit never picks one)
        hs[k] = Hs.new({ key = key, name = "host.name." .. key, words = "host.lobby." .. key, idle = false })
        if not greet[key] then
          local g = { n = 0, keys = {}, i = 0 }
          while T and T.has and T.has("host.lobby." .. key .. "." .. (g.n + 1)) do
            g.n = g.n + 1
            g.keys[g.n] = "host.lobby." .. key .. "." .. g.n
          end
          -- (each window starts somewhere else in the three)
          if g.n > 0 then g.i = (os.time() + #key) % g.n end
          greet[key] = g
        end
      end
      hosts[id] = hs
    end
  end

  local function say(text, amount)
    news.n = news.n + 1
    news.text[news.n], news.amount[news.n] = text, amount or false
  end
  -- how long ago, short ("12m": a row has little room); the bucket its words stand for
  local function agoKey(sec)
    if sec < 60 then return 0 end
    if sec < 3600 then return floor(sec / 60) end
    if sec < 86400 then return 1000 + floor(sec / 3600) end
    return 2000 + floor(sec / 86400)
  end
  local function agoText(sec)
    if sec < 60 then return T("casino.feed.now") end
    if sec < 3600 then return T.f("casino.feed.m", floor(sec / 60)) end
    if sec < 86400 then return T.f("casino.feed.h", floor(sec / 3600)) end
    return T.f("casino.feed.d", floor(sec / 86400))
  end
  local function refreshFeed()
    feed.n = 0
    local t = os.time()
    for _, e in ipairs(Cs.ledger and Cs.ledger() or {}) do
      if feed.n >= FEED_MAX then break end
      local kind = tostring(e.kind)
      local chips, tk = tonumber(e.chips) or 0, tonumber(e.tickets) or 0
      local title, tag, tone
      if kind == "round" then
        title = T(nameKey[e.game] or ("casino.game." .. tostring(e.game)))
        tone = chips > 0 and 1 or (chips < 0 and -1 or 0)
        tag = T(tone > 0 and "casino.feed.won" or (tone < 0 and "casino.feed.lost" or "casino.feed.even"))
      else
        tag = FEED_KEY[kind] and T(FEED_KEY[kind]) or kind
        if kind == "buy" or kind == "cash" then title = T("casino.feed.chips")
        elseif kind == "gift" then title = T(e.game == "daily" and "ledger.gift.daily" or "ledger.gift.welcome")
        else title = type(e.name) == "string" and e.name or tag end
        tone = (chips > 0 or kind == "redeem") and 1 or ((chips < 0 or kind == "forfeit") and -1 or 0)
      end
      local i = feed.n + 1
      feed.n = i
      feed.title[i], feed.tag[i], feed.kind[i], feed.game[i] = title, tag, kind, e.game or false
      feed.chips[i], feed.tickets[i], feed.yen[i], feed.tone[i] = chips, tk, tonumber(e.yen) or 0, tone
      local sec = max(0, t - (tonumber(e.t) or t))
      feed.t[i], feed.agoKey[i], feed.ago[i] = tonumber(e.t) or t, agoKey(sec), agoText(sec)
    end
  end
  -- a text cut short with an ellipsis to fit a room (K.fit stops at a floor); kept by slot: made again only when
  -- the words, the size or the room change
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
  local cuts = {}
  local function cut(slot, text, size, room)
    local c = cuts[slot]
    if not c then
      c = { text = false, size = -1, room = -1, out = "" }
      cuts[slot] = c
    end
    if c.text == text and c.size == size and c.room == room then return c.out end
    c.text, c.size, c.room = text, size, room
    c.out = cutTo(text, size, room)
    return c.out
  end
  -- (how many lines a name breaks into in that room, a word at a time; counted again when the name, size or room
  -- changes)
  local broken = { name = false, size = -1, room = -1, n = 1 }
  local function linesOf(name, size, room)
    local c = broken
    if c.name == name and c.size == size and c.room == room then return c.n end
    c.name, c.size, c.room = name, size, room
    local n, line = 1, nil
    for word in name:gmatch("%S+") do
      local with = line and line .. " " .. word or word
      if line and K.boldWidth(with, size) > room then n, line = n + 1, word else line = with end
    end
    c.n = n
    return n
  end
  -- (the drop's prize name: one line when it fits, else broken at a space into two -- "10th Anniversary" / "Latios":
  -- an ellipsis would cut the Pokémon off -- the second cut short only if it still can't fit; made when the name, size
  -- or room changes)
  local dropCut = { name = false, size = -1, room = -1, l1 = "", l2 = "" }
  local function dropLines(name, size, room)
    local c = dropCut
    if c.name == name and c.size == size and c.room == room then return c.l1, c.l2 end
    c.name, c.size, c.room = name, size, room
    if K.boldWidth(name, size) <= room then
      c.l1, c.l2 = name, ""
    else
      -- (the last space that leaves a first line that fits; none: the whole name cut short on one line)
      local at
      for i = #name - 1, 2, -1 do
        if name:byte(i) == 32 and K.boldWidth(name:sub(1, i - 1), size) <= room then at = i; break end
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
  -- where each part was drawn this frame (Meowth's tour shows them: src/apps/casino_tour.lua): L.geo[name] = { x, y,
  -- w, h, f (the frame it was drawn in) } for "games" (the drum or the six buttons), "feed", "cage", "vault",
  -- "meowth" (his box in the ticker); L.geo.f the frame now
  local geo = { f = 0 }
  for _, k in ipairs({ "games", "feed", "cage", "vault", "meowth", "say" }) do geo[k] = { 0, 0, 0, 0, f = -1 } end
  L.geo = geo
  local function mark(name, x, y, w, h)
    local r = geo[name]
    r[1], r[2], r[3], r[4], r.f = x, y, w, h, geo.f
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
    for i, id in ipairs(games) do
      local stt = id ~= "slots" and d.stats[id]
      best[id] = stt and tonumber(stt.best) or 0
      -- (the least it takes: a line's least bet, a chip, the least stake, the smallest table's buy-in)
      local m = Cs[id]
      if id == "slots" then least[id] = Sl and Sl.BETS and Sl.BETS[1] or 1
      elseif id == "roulette" then least[id] = Cs.CHIPS and Cs.CHIPS[1] or 1
      elseif id == "holdem" then least[id] = m and m.TABLES and m.TABLES[1] and m.TABLES[1].buy or 0
      else least[id] = m and m.STAKES and m.STAKES[1] or 1 end
      -- (its name in two lines, its channel, who hosts it)
      local name = T(nameKey[id])
      local at, most
      for p = 2, #name - 1 do
        if name:byte(p) == 32 then
          local m = max(p - 1, #name - p)
          if not most or m < most then at, most = p, m end
        end
      end
      nameA[id], nameB[id] = at and name:sub(1, at - 1) or name, at and name:sub(at + 1) or false
      chText[i] = T.f("casino.ch", tostring(i))
      local hs = hosts[id]
      if hs and hs[1] and hs[1].name then
        hostOne[id] = hs[1].name
        hostLine[id] = (hs[2] and hs[2].name) and T.f("casino.duo", hs[1].name, hs[2].name) or hs[1].name
      else
        hostOne[id], hostLine[id] = false, false
      end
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
    -- (back in the lobby: the host says hello again in a moment)
    mv.greetAt = now() + 0.45
    for _, hs in pairs(hosts) do
      for k = 1, 2 do if hs[k] then Hs.quiet(hs[k]) end end
    end
  end
  function L.moved() mv.hopAt, mv.left = K.t or 0, nil end
  -- (once a second: when the limited prizes change and how long ago a feed's row was, their words made again when
  -- the minute turns)
  local function tick()
    local t = now()
    if t < drop.at then return end
    drop.at = t + 1
    local wall = os.time()
    for i = 1, feed.n do
      local sec = max(0, wall - feed.t[i])
      local key = agoKey(sec)
      if key ~= feed.agoKey[i] then feed.agoKey[i], feed.ago[i] = key, agoText(sec) end
    end
    if not (drop.limited and Sl and Sl.refresh and session) then return end
    local ok, left = pcall(Sl.refresh, session(), wall)
    if not ok or not left then return end
    local hrs, mins = floor(left / 3600), floor(left % 3600 / 60)
    local key = hrs * 60 + mins
    if key ~= drop.key then
      drop.key = key
      drop.text = T.f("slots.limitedIn", hrs > 0 and T.f("slots.hm", hrs, mins) or T.f("slots.m", max(1, mins)))
    end
  end

  -- ------- the hosts' invitations

  -- the chosen game's host says its next line (a word already there: nothing made); the Derby's two take turns
  local function greetNow(id)
    mv.greetAt = false
    local hs = hosts[id]
    if not hs then return end
    local who = hs[2] and hs.turn or 1
    local h = hs[who]
    local g = h and greet[h.key]
    if not g or g.n == 0 then return end
    g.i = g.i % g.n + 1
    local faces = GREET_FACE[h.key]
    if Hs.show(h, T(g.keys[g.i]), faces and faces[g.i] or "Normal", 1, GREET_HOLD) then
      hs.said = who
      if hs[2] then hs.turn = who == 1 and 2 or 1 end
    end
    mv.greetAt = now() + GREET_HOLD + GREET_REST
  end
  -- the monitor follows the cursor: another game, and the picture rolls over to it (the way the drum turned)
  local function tune(id, clock)
    if mv.show == id or not id then return end
    if mv.show then
      local n = #games
      local d = st.cursor - mv.showI
      if d > n / 2 then d = d - n elseif d < -n / 2 then d = d + n end
      mv.from, mv.fromAt, mv.chAt, mv.chDir = mv.show, mv.tuneAt, clock, d >= 0 and 1 or -1
      local was = hosts[mv.show]
      if was then
        for k = 1, 2 do if was[k] then Hs.quiet(was[k]) end end
      end
      mv.greetAt = now() + CH_T * 0.9
    end
    mv.show, mv.showI, mv.tuneAt = id, st.cursor, clock
  end
  -- the drum's place glides to the cursor, the short way round
  -- (held by a finger it's the finger's; flicked, it runs on to the game it was let go for, slowing: mv.left rows to go)
  local function glide(dt, n)
    if mv.hold then return end
    if mv.left then
      local d = mv.left * min(1, dt * 6)
      if abs(mv.left) < 0.01 then d, mv.left = mv.left, nil else mv.left = mv.left - d end
      L.turn(d, n)
      if mv.left then return end
    end
    local diff = st.cursor - mv.disp
    if diff > n / 2 then diff = diff - n elseif diff < -n / 2 then diff = diff + n end
    if abs(diff) < 0.002 then mv.disp = st.cursor
    else mv.disp = (mv.disp - 1 + diff * min(1, dt * 14)) % n + 1 end
  end

  -- the drum turned by some rows; a game past the middle is heard
  function L.turn(d, n)
    mv.disp = (mv.disp - 1 + d) % n + 1
    local near = floor(mv.disp + 0.5)
    if near > n then near = 1 end
    if near ~= mv.near then
      if mv.near and L.onRow then L.onRow() end
      mv.near = near
    end
  end
  -- (seconds of its speed it runs on for ; how fast a speed is forgotten: a finger held still has none left ; units
  -- before a press is a drag ; rows at most)
  local FLICK, FORGET, SLACK, LONGEST = 0.22, 0.05, 2, 9
  local function onDrum(x, y)
    return mv.drumF == geo.f and x >= mv.dx and x < mv.dx + mv.dw and y >= mv.dy and y < mv.dy + mv.dh
  end
  function L.pointer(phase, x, y, id)
    local n = #games
    local p = mv.hold
    if phase == "pressed" then
      if p or n < 2 or not onDrum(x, y) then return p ~= nil and p ~= false end
      -- (still turning: caught where it is, and letting go again opens nothing)
      local turning = mv.left ~= nil
      mv.hold = { id = id, y = y, at = now(), v = 0, from = y, drag = turning }
      mv.left, mv.near = nil, floor(mv.disp + 0.5) > n and 1 or floor(mv.disp + 0.5)
      return true
    end
    -- (no id: whichever it is, let go)
    if not p or (id ~= nil and p.id ~= id) then return false end
    local t = now()
    if phase == "moved" then
      if not p.drag and abs(y - p.from) < SLACK then return true end
      p.drag = true
      local d = (p.y - y) / mv.dstep
      p.v = p.v * math.exp((p.at - t) / FORGET) + d / FORGET
      p.y, p.at = y, t
      L.turn(d, n)
      return true
    end
    mv.hold = false
    if phase == "released" and not p.drag then return false end
    -- the game it comes to rest on: the nearest to where its speed takes it
    local go = phase == "released" and p.v * math.exp((p.at - t) / FORGET) * FLICK or 0
    go = max(-LONGEST, min(LONGEST, go))
    local to = floor(mv.disp + go + 0.5)
    mv.left = to - mv.disp
    st.cursor = (to - 1) % n + 1
    mv.hopAt = K.t or 0
    return true
  end
  -- (a notch is 10; a trackpad's small steps add up)
  function L.wheel(dy, x, y)
    local n = #games
    if mv.hold or n < 2 or not onDrum(x, y) then return false end
    mv.notch = (mv.notch or 0) - dy / 10
    local k = mv.notch < 0 and math.ceil(mv.notch) or floor(mv.notch)
    if k == 0 then return true end
    mv.notch = mv.notch - k
    st.cursor = (st.cursor - 1 + k) % n + 1
    L.moved()
    if L.onRow then L.onRow() end
    return true
  end

  -- ------- small things every part draws with

  local function rect(x, y, w, h, rad) K.box("fill", K.R(x, y, w, h), rad or 0) end
  -- the words' scale (Settings' text size): a line's height at a size; where a text of that size sits in its line
  -- from the line's top; how much lower a smaller text sits to share a bigger one's baseline; a height that grows
  -- most of the way with the words
  local function lineOf(size) return K.lineH(size) * 1.2 end
  local function inLine(top, size) return top + (K.lineH(size) - size) * 0.6 end
  -- (a phone lifts small words the most: there the scale is what the lobby's own sizes get, not a tiny one's)
  local function scaleNow() return K.tall() and K.textScale() or K.lineH(1) end
  local function onBase(big, small) return (big - small) * (0.6 + 0.37 * scaleNow()) end
  local function grown(v) return v * (1 + (scaleNow() - 1) * 0.8) end
  -- the scissor narrowed to a box, and put back (one deep; K.scissor would drop the picture's own)
  local function clipIn(x, y, w, h)
    local g = G()
    if not (g.getScissor and g.intersectScissor) then return end
    local sx, sy, sw, sh = g.getScissor()
    mv.sx, mv.sy, mv.sw, mv.sh, mv.clipped = sx or false, sy or 0, sw or 0, sh or 0, true
    g.intersectScissor(K.X(x), K.Y(y), max(0, w * K.sc), max(0, h * K.sc))
  end
  local function clipOut()
    if not mv.clipped then return end
    mv.clipped = false
    local g = G()
    if mv.sx then g.setScissor(mv.sx, mv.sy, mv.sw, mv.sh) elseif g.setScissor then g.setScissor() end
  end
  -- a portrait's side in units: the biggest whole or half multiple of its 40 pixels under `cap` (crisp); under one
  -- whole, `cap` itself
  local function faceFit(cap)
    local unit = 20 / (K.sc or 1)
    local k = floor(cap / unit + 0.03)
    if k >= 2 then return min(k, 8) * unit end
    return cap
  end
  -- Hs.cam's side so the portrait inside it (its rim: 6%, 0.6 at least) is one of those
  local function camFit(cap)
    local unit = 20 / (K.sc or 1)
    local k = floor(min(cap * 0.88, cap - 1.2) / unit + 0.03)
    if k >= 2 then
      local face = min(k, 8) * unit
      return max(face / 0.88, face + 1.2)
    end
    return cap
  end
  -- a sprite's pixel in units so its idle frame stands about `units` high, on whole screen pixels
  local function pxFor(key, units) return Ck.snap(units / Ck.spriteH(key)) end
  local function monFallback(dex, cx, foot, size)
    local sp = Cs.speciesOf(dex)
    if sp and env.monIcon then pcall(env.monIcon, sp, cx - size / 2, foot - size, size) end
  end
  -- a host standing in its scene: an animation of its own while one runs (`at` seconds into it; loop: for as long as
  -- it's asked), else the host kit's sprite (bobbing as it talks). The second of two faces left when `flip`
  local function hostAt(h, key, cx, foot, px, anim, at, loop, flip)
    if anim and at and at >= 0 and Ck.has(key, anim) and (loop or at < Ck.animLen(key, anim)) then
      Ck.shadow(key, cx, foot, px, 0.9)
      if loop then return Ck.sprite(key, anim, at, cx, foot, px, flip) end
      return Ck.spriteOnce(key, anim, at, cx, foot, px, flip)
    end
    if h then return Hs.sprite(h, cx, foot, px, flip) end
    Ck.shadow(key, cx, foot, px, 0.9)
    return Ck.sprite(key, "Idle", K.t or 0, cx, foot, px, flip)
  end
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
  -- a coin tossed from (x, y): `u` seconds on, the k-th of a handful
  local function coin(x, y, u, k, reach)
    if u <= 0 or u >= 1.1 then return end
    local g = G()
    local vx = ((k * 37) % 11 - 5) / 5 * reach
    local px, py = x + vx * u, y - reach * 1.5 * u + reach * 1.9 * u * u
    local a = min(1, (1.1 - u) * 3)
    local wob = abs(cos(u * 11 + k))
    local r = max(0.55, reach * 0.045)
    K.col(C.coinEdge, a)
    g.ellipse("fill", K.X(px), K.Y(py), max(1, r * 1.3 * wob * K.sc), r * 1.3 * K.sc)
    K.col(C.coin, a)
    g.ellipse("fill", K.X(px), K.Y(py), max(1, r * wob * K.sc), r * K.sc)
  end

  -- ------- the monitor's scenes: each fills its box p, `t` seconds after it came on; hs its hosts

  -- a reel's symbol: a seven, cherries, a gem, a ball, a bolt
  local function reelSym(kind, cx, cy, s, a)
    local g = G()
    local P = PAL.slots
    local X, Y, S = K.X(cx), K.Y(cy), s * K.sc
    if kind == 1 then
      K.bold("7", cx - s, cy - s * 0.62, s, P.seven, "center", s * 2, a)
    elseif kind == 2 then
      K.col(P.leaf, a)
      g.circle("fill", X + S * 0.04, Y - S * 0.3, S * 0.13)
      K.col(C.red, a)
      g.circle("fill", X - S * 0.2, Y + S * 0.08, S * 0.24)
      g.circle("fill", X + S * 0.22, Y + S * 0.16, S * 0.24)
    elseif kind == 3 then
      K.col(P.gem, a)
      g.polygon("fill", X, Y - S * 0.4, X + S * 0.36, Y - S * 0.06, X, Y + S * 0.42, X - S * 0.36, Y - S * 0.06)
      K.col(WHITE, 0.4 * (a or 1))
      g.polygon("fill", X, Y - S * 0.4, X + S * 0.36, Y - S * 0.06, X - S * 0.36, Y - S * 0.06)
    elseif kind == 4 then
      K.col(C.cardFace, a)
      g.circle("fill", X, Y, S * 0.36)
      K.col(C.red, a)
      g.arc("fill", "pie", X, Y, S * 0.36, pi, 2 * pi, 10)
      K.col(INK, a)
      g.rectangle("fill", X - S * 0.36, Y - S * 0.045, S * 0.72, S * 0.09)
      g.circle("fill", X, Y, S * 0.12)
      K.col(C.cardFace, a)
      g.circle("fill", X, Y, S * 0.06)
    else
      K.col(P.bolt, a)
      g.polygon("fill", X + S * 0.12, Y - S * 0.44, X - S * 0.26, Y + S * 0.06, X + S * 0.02, Y + S * 0.06)
      g.polygon("fill", X - S * 0.1, Y + S * 0.44, X + S * 0.28, Y - S * 0.08, X, Y - S * 0.08)
    end
  end
  -- Volt Switch Slots: the machine, Rotom on its dock. The reels stop one short of a line; Rotom zips over, zaps the
  -- reel a stop down, and the line pays
  function Sc.slots(p, t, hs)
    local g = G()
    local P = PAL.slots
    local x, y, w, h = p[1], p[2], p[3], p[4]
    K.grad(p, 0, P.top, P.foot)
    K.slash(p, 0.05, 0.46)
    local fy = y + h * 0.8
    K.grad(K.R(x, fy, w, h * 0.2), 0, P.floor, P.floorLo)
    K.col(P.line, 0.5)
    rect(x, fy, w, 0.3)
    -- the cabinet: five reels of three behind a gold rim, standing on the floor
    local cell = min(h * 0.17, w * 0.098)
    local gap = cell * 0.12
    local step = cell + gap
    local mw, mh = step * 5 - gap, step * 3 - gap
    local mx = max(x + w * 0.36, min(x + w - mw - 5, x + w * 0.62 - mw / 2))
    local my = fy - mh - h * 0.13
    local cyc = 7.4
    local n = floor(t / cyc)
    local ph = t - n * cyc
    local won = ph >= 3.36 and ph < 6.6
    K.col(BLACK, 0.4)
    g.ellipse("fill", K.X(mx + mw / 2), K.Y(fy + h * 0.035), mw * 0.66 * K.sc, h * 0.04 * K.sc)
    Ck.glow(mx + mw / 2, my + mh / 2, mw * 0.95, mh * 1.3, TILE.slots, won and 0.34 or 0.2)
    local cab = K.R(mx - 3, my - 3.2, mw + 6, fy - my + 3.6)
    K.grad(cab, 1.6, P.cab, P.cabLo)
    K.ring(cab, 1.6, GOLD, 0.9, 0.35)
    -- (bulbs along its foot, stepping)
    local bulbs = 7
    for i = 0, bulbs - 1 do
      local on = (i + floor(t * (won and 9 or 2.5))) % 3 == 0
      K.col(on and GOLDHI or GOLDLO)
      g.circle("fill", K.X(mx + mw * (i + 0.5) / bulbs), K.Y(my + mh + (fy - my - mh) * 0.56), (on and 0.75 or 0.55) * K.sc)
    end
    K.col(P.well)
    rect(mx - 1, my - 1, mw + 2, mh + 2, 0.8)
    for i = 0, 4 do
      K.grad(K.R(mx + i * step, my, cell, mh), cell * 0.12, P.reel, P.reelLo)
    end
    -- (the line that pays: the middle row)
    if won then
      K.col(GOLD, 0.3 + 0.2 * sin(t * 12))
      rect(mx - 0.6, my + step - gap * 0.5, mw + 1.2, cell + gap, 0.6)
    end
    local s = cell * 0.82
    for i = 0, 4 do
      local rx = mx + i * step
      local cx = rx + cell / 2
      local stop = 0.8 + i * 0.2
      clipIn(rx, my, cell, mh)
      if ph < stop then
        -- (rolling: the symbols streaming down)
        local pos = ph * 10 + i * 0.37
        local f = pos % 1
        local k = floor(pos)
        for r = -1, 2 do reelSym((i * 2 + r - k) % 5 + 1, cx, my + (r + f) * step + cell / 2, s, 0.7) end
      else
        -- (stopped, with a bounce; the fourth reel's seven one stop up until Rotom knocks it down)
        local bounce = (1 - K.outBack(min(1, (ph - stop) / 0.26))) * -0.32
        local nudge = i == 3 and K.outBack(min(1, max(0, (ph - 2.96) / 0.36))) or 0
        for r = -1, 2 do
          local kind
          if i == 3 then kind = r == 0 and 1 or ((r + n) % 4 + 2)
          else kind = r == 1 and 1 or ((i * 3 + r * 2 + n) % 4 + 2) end
          reelSym(kind, cx, my + (r + bounce + nudge) * step + cell / 2, s, 1)
        end
      end
      clipOut()
      K.ring(K.R(rx, my, cell, mh), cell * 0.12, GOLD, 0.7, 0.25)
    end
    if won then
      K.col(GOLDHI, 0.9)
      rect(mx - 2, my + step + cell / 2 - 0.25, mw + 4, 0.5)
      if floor(t * 6) % 2 == 0 then K.ring(K.R(mx - 1, my - 1, mw + 2, mh + 2), 0.8, WHITE, 0.85, 0.6) end
      for k = 1, 9 do coin(mx + mw * (0.2 + (k % 4) * 0.2), my + mh, ph - 3.36 - k * 0.035, k, h * 0.24) end
      K.sparkle(mx - 2, my - 2, 2.2 + sin(t * 9) * 0.8, GOLDHI, 0.9)
      K.sparkle(mx + mw + 2, my + mh * 0.4, 1.8 + cos(t * 7) * 0.7, WHITE, 0.8)
    end
    -- Rotom: its dock (a ring of light on the floor), then wherever it is
    local key = "rotom"
    local px = pxFor(key, h * 0.36)
    local hx = min(x + w * 0.18, mx - 3 - 14 * px)
    hx = max(hx, x + 13 * px)
    local hy = fy + h * 0.045
    -- (the dock: a drum on the floor, a ring of light on its top, a beam up from it)
    local drx, dry, dh = 12 * px, 3.2 * px, max(1.6, h * 0.05)
    K.col(BLACK, 0.4)
    g.ellipse("fill", K.X(hx), K.Y(hy + dh + 0.6), (drx + 1.4) * K.sc, (dry + 0.6) * K.sc)
    K.col(P.dockLo)
    g.ellipse("fill", K.X(hx), K.Y(hy + dh), drx * K.sc, dry * K.sc)
    rect(hx - drx, hy, drx * 2, dh)
    K.col(P.cab)
    g.ellipse("fill", K.X(hx), K.Y(hy), drx * K.sc, dry * K.sc)
    K.col(P.dock, 0.75 + 0.2 * sin(t * 4))
    g.setLineWidth(max(1, px * 0.9 * K.sc))
    g.ellipse("line", K.X(hx), K.Y(hy), drx * 0.74 * K.sc, dry * 0.7 * K.sc)
    Ck.glow(hx, hy, 16 * px, 6 * px, P.dock, 0.3)
    Ck.glow(hx, hy - 10 * px, 9 * px, 16 * px, P.dock, 0.1 + 0.03 * sin(t * 4))
    -- (it goes to the fourth reel's top cell, over the seven it knocks down)
    local tx, ty = mx + 3 * step + cell / 2, max(my + cell * 0.9, y + 25 * px)
    local ok
    if ph >= 2.2 and ph < 2.75 then
      local e = K.inOut((ph - 2.2) / 0.55)
      ok = Ck.sprite(key, "Walk", t, hx + (tx - hx) * e, hy + (ty - hy) * e - sin(e * pi) * h * 0.1, px, false)
    elseif ph >= 2.75 and ph < 3.4 then
      -- (the zap: a bolt down the reel, flickering)
      if floor(t * 30) % 2 == 0 and ph < 3.2 then
        K.col(P.bolt)
        g.setLineWidth(max(1, 0.5 * K.sc))
        local bx, by, bl = K.X(tx), K.Y(ty), (my + mh - ty) * K.sc
        g.line(bx, by, bx - cell * 0.2 * K.sc, by + bl * 0.3, bx + cell * 0.22 * K.sc, by + bl * 0.55, bx - cell * 0.1 * K.sc, by + bl * 0.8, bx, by + bl)
        Ck.glow(tx, (ty + my + mh) / 2, cell * 1.2, step * 1.6, P.bolt, 0.4)
      end
      ok = Ck.spriteOnce(key, Ck.has(key, "Emit") and "Emit" or "Idle", ph - 2.75, tx, ty, px, false)
    elseif ph >= 3.4 and ph < 3.95 then
      local e = K.inOut((ph - 3.4) / 0.55)
      ok = Ck.sprite(key, "Walk", t, tx + (hx - tx) * e, ty + (hy - ty) * e - sin(e * pi) * h * 0.1, px, true)
    else
      ok = hostAt(hs and hs[1], key, hx, hy, px, "Hop", ph - 3.95)
    end
    if not ok then monFallback(479, hx, hy, h * 0.3) end
  end

  -- Rapid Spin: the wheel turning down to a number, Hitmontop twirling on his brass stage while it does
  function Sc.roulette(p, t, hs)
    local g = G()
    local P = PAL.roulette
    local x, y, w, h = p[1], p[2], p[3], p[4]
    K.grad(p, 0, P.top, P.foot)
    -- (the curtain's folds, a gold rope along its top)
    local folds = max(6, floor(w / 9))
    for i = 0, folds - 1 do
      K.col(BLACK, i % 2 == 0 and 0.16 or 0.05)
      rect(x + w * i / folds, y, w / folds * 0.5, h * 0.74)
    end
    K.col(P.rope, 0.55)
    rect(x, y + h * 0.07, w, 0.4)
    local fy = y + h * 0.74
    K.grad(K.R(x, fy, w, h * 0.26), 0, P.floor, P.floorLo)
    K.col(P.rope, 0.3)
    rect(x, fy, w, 0.3)
    local cyc, spinT = 6.6, 3.2
    local n = floor(t / cyc)
    local ph = t - n * cyc
    local u = min(ph, spinT)
    local turn = (n * (0.35 * cyc + 7.4 * spinT / 2)) + 0.35 * ph + 7.4 * (u - u * u / (2 * spinT))
    -- the wheel on its table
    local R = min(h * 0.3, w * 0.2)
    local cx, cy = x + max(R * 1.3, min(w * 0.32, w * 0.5 - R * 0.6)), y + h * 0.5
    K.col(BLACK, 0.4)
    g.ellipse("fill", K.X(cx), K.Y(fy + h * 0.04), R * 1.25 * K.sc, h * 0.05 * K.sc)
    K.grad(K.R(cx - R * 0.2, cy, R * 0.4, fy - cy + h * 0.03), 0, P.woodHi, P.woodLo)
    local X, Y, RR = K.X(cx), K.Y(cy), R * K.sc
    Ck.glow(cx, cy, R * 1.7, R * 1.7, AMBER, 0.14)
    K.col(P.woodLo)
    g.circle("fill", X, Y, RR * 1.12)
    K.col(P.wood)
    g.circle("fill", X, Y, RR * 1.07)
    K.col(P.brass)
    g.circle("fill", X, Y, RR * 1.01)
    local np = #POCKET
    for i = 0, np - 1 do
      K.col(i == 0 and GREEN or (i % 2 == 0 and INK or RED))
      g.arc("fill", "pie", X, Y, RR * 0.96, turn + i * 2 * pi / np, turn + (i + 1) * 2 * pi / np, 3)
    end
    K.col(P.brassHi, 0.85)
    g.setLineWidth(max(1, 0.3 * K.sc))
    g.circle("line", X, Y, RR * 0.7)
    K.col(P.woodHi)
    g.circle("fill", X, Y, RR * 0.5)
    K.col(P.wood)
    g.circle("fill", X, Y, RR * 0.42)
    K.col(P.brassHi)
    g.setLineWidth(max(1, RR * 0.07))
    g.line(X - cos(turn) * RR * 0.34, Y - sin(turn) * RR * 0.34, X + cos(turn) * RR * 0.34, Y + sin(turn) * RR * 0.34)
    g.line(X + sin(turn) * RR * 0.34, Y - cos(turn) * RR * 0.34, X - sin(turn) * RR * 0.34, Y + cos(turn) * RR * 0.34)
    g.circle("fill", X, Y, RR * 0.13)
    -- (the ball: round the rim the other way, in as the wheel slows, then riding in its pocket)
    local ball = -5.2 * (u - u * u / (2 * spinT)) + n * 1.7
    local landed = ph >= spinT
    local br = RR * (ph < spinT * 0.7 and 0.9 or (0.9 - 0.08 * K.outCubic(min(1, (ph - spinT * 0.7) / (spinT * 0.3)))))
    if landed then ball = ball + 0.35 * (ph - spinT) end
    K.col(BLACK, 0.4)
    g.circle("fill", X + cos(ball) * br + 0.6, Y + sin(ball) * br + 0.8, max(1.5, RR * 0.085))
    K.col(WHITE)
    g.circle("fill", X + cos(ball) * br, Y + sin(ball) * br, max(1.5, RR * 0.085))
    -- (a few chips by it)
    local cr = max(1.3, R * 0.14)
    Ck.chips(cx - R * 1.05, fy + h * 0.1, cr, 1600, 3)
    Ck.chips(cx - R * 1.05 + cr * 2.2, fy + h * 0.14, cr, 520, 2)
    -- Hitmontop on his stage: a brass drum in a pool of light
    local key = "hitmontop"
    local px = pxFor(key, h * 0.34)
    local sx = max(cx + R * 1.12 + 13 * px, min(x + w - 14 * px, x + w * 0.74))
    local foot = fy + h * 0.03
    local srx, sry, sh = 13 * px, 3.6 * px, max(2, h * 0.07)
    K.col(BLACK, 0.4)
    g.ellipse("fill", K.X(sx), K.Y(foot + sh + 0.8), (srx + 1.5) * K.sc, (sry + 0.8) * K.sc)
    K.col(P.brassLo)
    g.ellipse("fill", K.X(sx), K.Y(foot + sh), srx * K.sc, sry * K.sc)
    rect(sx - srx, foot, srx * 2, sh)
    K.col(P.brass)
    rect(sx - srx, foot + sh * 0.3, srx * 2, max(0.3, sh * 0.16))
    g.ellipse("fill", K.X(sx), K.Y(foot), srx * K.sc, sry * K.sc)
    K.col(P.brassHi, 0.85)
    g.ellipse("fill", K.X(sx), K.Y(foot - 0.2), srx * 0.86 * K.sc, sry * 0.8 * K.sc)
    K.col(P.brass)
    g.ellipse("fill", K.X(sx), K.Y(foot), srx * 0.74 * K.sc, sry * 0.66 * K.sc)
    if Hs then Hs.spot(sx, foot, srx * 1.3) end
    local ok
    if not landed then
      -- (rings of wind round him while he spins)
      for k = 0, 1 do
        local f = (t * 1.5 + k * 0.5) % 1
        K.col(WHITE, (1 - f) * 0.5)
        g.setLineWidth(max(1, 0.35 * K.sc))
        g.ellipse("line", K.X(sx), K.Y(foot - 4 * px - f * 6 * px), srx * (0.5 + f * 0.7) * K.sc, sry * (0.5 + f * 0.7) * K.sc)
      end
      ok = hostAt(hs and hs[1], key, sx, foot, px, "Twirl", t, true)
    else
      ok = hostAt(hs and hs[1], key, sx, foot, px, "Hop", ph - spinT)
      -- (the number it came to, over the wheel)
      local idx = floor(((ball - turn) % (2 * pi)) / (2 * pi / np)) % np
      local e = K.outBack(min(1, (ph - spinT) / 0.3))
      local out = ph > cyc - 0.4 and (cyc - ph) / 0.4 or 1
      local lh = max(5, min(7.5, h * 0.16)) * e
      if lh > 2 then
        local word = numText(POCKET[idx + 1])
        local lw = Ck.labelW(word, lh, lh * 0.62)
        local ly = max(y + 1.2, cy - R * 1.12 - lh - 0.8)
        Ck.label(word, cx - lw / 2, ly, lh, idx == 0 and GREENHI or (idx % 2 == 0 and INKHI or REDHI),
          idx == 0 and GREEN or (idx % 2 == 0 and INK or RED), lh * 0.62, out)
        if ph < spinT + 0.5 then K.sparkle(cx + lw / 2 + 1.5, ly, 2.6 * (1 - (ph - spinT) / 0.5) + 0.5, GOLDHI, 1) end
      end
    end
    if not ok then monFallback(237, sx, foot, h * 0.34) end
  end

  -- a card dealt from the shoe at (sx, sy): where it is `since` seconds on its way to (tx, ty)
  local function dealt(sx, sy, tx, ty, cw, ch, card, since, faceUp)
    if since < 0 then return end
    local e = K.outCubic(min(1, since / 0.3))
    local face = faceUp and min(1, max(0, (since - 0.2) / 0.25)) or 0
    Ck.card(sx + (tx - sx) * e, sy + (ty - sy) * e, cw, ch, card, face)
  end
  -- a Murkrow of the rafter: flying in from a side, sitting (a bounce as it lands), flying off (`mode` 1 / 2 / 3;
  -- `since` seconds into it)
  local function rafterBird(p, bx, foot, px, mode, since, i, t)
    local g = G()
    if mode == 2 then
      local hop = (since >= 0 and since < 0.26) and sin(since / 0.26 * pi) * 2.4 * px or 0
      K.col(BLACK, 0.45)
      g.ellipse("fill", K.X(bx), K.Y(foot + 0.2), 3.6 * px * K.sc, 0.9 * px * K.sc)
      Ck.sprite("murkrow", "Idle", t + i * 0.37, bx, foot - hop, px, i % 3 == 0)
      return
    end
    local e = min(1, max(0, since / 0.8))
    local k = mode == 1 and K.outCubic(e) or 1 - e * e
    local left = bx < p[1] + p[3] / 2
    local ox, oy = left and p[1] - 12 * px or p[1] + p[3] + 12 * px, p[2] - 4 * px
    local fx = ox + (bx - ox) * k
    local fy = oy + (foot - oy) * k - sin(k * pi) * 13 * px
    Ck.sprite("murkrow", "FlapAround", t + i * 0.11, fx, fy + 2 * px, px, (left) ~= (mode == 1), min(1, k * 4))
  end
  -- Murder's Count: the loft over the felt -- lamps, a rafter of Murkrows that come and go -- and Honchkrow dealing a
  -- twenty-one under it
  function Sc.blackjack(p, t, hs)
    local g = G()
    local P = PAL.blackjack
    local x, y, w, h = p[1], p[2], p[3], p[4]
    local lh = h * 0.3
    K.grad(K.R(x, y, w, lh), 0, P.loft, P.loftLo)
    K.col(WHITE, 0.035)
    local boards = max(4, floor(w / 10))
    for i = 1, boards - 1 do rect(x + w * i / boards, y, 0.25, lh) end
    -- the felt under it, its wooden rim along the loft's foot
    local ty = y + lh
    K.grad(K.R(x, ty, w, h - lh), 0, P.felt, P.feltLo)
    K.grad(K.R(x, ty, w, max(1.2, h * 0.035)), 0, P.wood, P.woodLo)
    K.col(P.print, 0.2)
    g.setLineWidth(max(1, 0.4 * K.sc))
    g.arc("line", "open", K.X(x + w / 2), K.Y(ty - h * 0.55), h * 1.12 * K.sc, pi * 0.3, pi * 0.7, 28)
    -- the lamps
    local lamps = w > h * 2 and 2 or 1
    local sh = min(3, lh * 0.2)
    for i = 1, lamps do
      local lx = lamps == 1 and x + w / 2 or x + w * (i == 1 and 0.27 or 0.73)
      local glow = 0.2 + 0.03 * sin(t * 1.7 + i * 2.3)
      Ck.glow(lx, y + sh + 1, lh * 2.6, lh * 0.95, P.lamp, glow)
      Ck.glow(lx, ty + (h - lh) * 0.15, w * 0.24, (h - lh) * 0.5, P.lamp, 0.08)
      K.col(P.brass)
      g.polygon("fill", K.X(lx - sh * 0.35), K.Y(y + 1), K.X(lx + sh * 0.35), K.Y(y + 1), K.X(lx + sh), K.Y(y + 1 + sh * 0.7),
        K.X(lx - sh), K.Y(y + 1 + sh * 0.7))
      K.col(P.lamp)
      rect(lx - sh * 0.7, y + 1 + sh * 0.7, sh * 1.4, 0.4)
    end
    -- the rafter and its birds: two of them trade places, turn about
    local by = y + lh - max(2.4, lh * 0.22)
    K.col(BLACK, 0.4)
    rect(x, by + 1.7, w, 0.8)
    K.grad(K.R(x, by, w, 1.8), 0, P.beam, P.beamLo)
    K.col(WHITE, 0.16)
    rect(x, by, w, 0.3)
    local bp = pxFor("murkrow", lh * 0.52)
    local perches = max(4, min(9, floor(w / (17 * bp))))
    local q = t % 14
    for i = 1, perches do
      local bx = x + w * (i - 0.5) / perches
      if i == 2 then
        -- (in at 1, off at 10.6)
        if q >= 1 and q < 1.8 then rafterBird(p, bx, by, bp, 1, q - 1, i, t)
        elseif q >= 1.8 and q < 10.6 then rafterBird(p, bx, by, bp, 2, q - 1.8, i, t)
        elseif q >= 10.6 and q < 11.4 then rafterBird(p, bx, by, bp, 3, q - 10.6, i, t) end
      elseif i == perches - 1 then
        -- (off at 3.6, back at 8)
        if q < 3.6 then rafterBird(p, bx, by, bp, 2, 1, i, t)
        elseif q < 4.4 then rafterBird(p, bx, by, bp, 3, q - 3.6, i, t)
        elseif q >= 8 and q < 8.8 then rafterBird(p, bx, by, bp, 1, q - 8, i, t)
        elseif q >= 8.8 then rafterBird(p, bx, by, bp, 2, q - 8.8, i, t) end
      elseif (i * 5) % 7 ~= 0 then
        rafterBird(p, bx, by, bp, 2, 1, i, t)
      end
    end
    -- (a feather where one left)
    for k = 1, 2 do
      local at = k == 1 and 3.7 or 10.7
      local f = (q - at) / 1.1
      if f >= 0 and f < 1 then
        local fx = x + w * ((k == 1 and perches - 1.5 or 1.5) / perches) + sin(f * 5 + k) * 1.6
        local fyy = by + f * lh * 0.5
        local r = bp * K.sc * 1.3
        K.col(P.feather, (1 - f) * 0.9)
        g.polygon("fill", K.X(fx), K.Y(fyy) - r * 1.6, K.X(fx) + r * 0.7, K.Y(fyy), K.X(fx), K.Y(fyy) + r * 1.6, K.X(fx) - r * 0.7, K.Y(fyy))
      end
    end
    -- the hand: two to the player, two to the dealer (one face down), a twenty-one
    local cyc = 7
    local ph = t % cyc
    local fh = h - lh
    local key = "honchkrow"
    local px = pxFor(key, fh * 0.42)
    local dh = min(fh * 0.3, w * 0.13)
    local dw = dh * 0.7
    local ch = min(fh * 0.36, w * 0.16)
    local cw = ch * 0.7
    local mid = x + w * 0.5
    local hx = mid - dw * 1.2 - 13 * px
    local hfoot = ty + fh * 0.1 + dh
    -- (the shoe)
    local shx, shy = x + w - max(8, w * 0.13), ty + fh * 0.12
    K.col(BLACK, 0.35)
    rect(shx + 0.4, shy + 0.6, w * 0.09, dh * 0.8, 0.8)
    K.grad(K.R(shx, shy, w * 0.09, dh * 0.8), 0.8, P.shoeHi, P.shoe)
    K.col(C.cardBack)
    rect(shx - 0.6, shy + dh * 0.2, 1.2, dh * 0.5, 0.3)
    if Hs then Hs.spot(hx, hfoot, 13 * px) end
    local ok = hostAt(hs and hs[1], key, hx, hfoot, px, ph < 1.4 and "Nod" or "Pose", ph < 1.4 and ph - 0.1 or ph - 2.1)
    if not ok then monFallback(430, hx, hfoot, fh * 0.42) end
    local f0 = K.getFade()
    K.setFade(f0 * (ph > cyc - 0.5 and (cyc - ph) / 0.5 or 1))
    local dy = ty + fh * 0.1
    local py = ty + fh * 0.56
    dealt(shx, shy, mid - dw * 1.05, dy, dw, dh, Cs.card(9, 3), ph - 0.7, true)
    dealt(shx, shy, mid + dw * 0.05, dy, dw, dh, 0, ph - 1.3, false)
    dealt(shx, shy, mid - cw * 0.95, py, cw, ch, Cs.card(14, 1), ph - 0.4, true)
    dealt(shx, shy, mid - cw * 0.1, py - ch * 0.08, cw, ch, Cs.card(13, 2), ph - 1, true)
    if ph > 1.7 then
      local e = K.outBack(min(1, (ph - 1.7) / 0.3))
      local ph2 = max(4.6, min(6.4, ch * 0.4))
      local lx, ly = mid + cw * 0.98, py + ch * 0.2
      if e > 0.3 then
        Ck.label(numText(21), lx, ly, ph2 * e, C.goldTop, C.goldDark, ph2 * 0.62 * e)
        if ph < 2.4 then K.sparkle(lx + ph2 * 1.9, ly, 2.6 * (1 - (ph - 1.7) / 0.7) + 0.6, C.goldTop, 1) end
      end
      Ck.chips(mid - cw * 1.6, py + ch * 0.8, max(1.2, ch * 0.13), 1100, 3)
    end
    K.setFade(f0)
  end

  -- Midnight Masquerade: the moonlit window between its curtains, Meowscarada dealing under it, two guests at the
  -- blue felt, the board turning over
  function Sc.holdem(p, t, hs)
    local g = G()
    local P = PAL.holdem
    local x, y, w, h = p[1], p[2], p[3], p[4]
    local sc = K.sc
    K.grad(p, 0, P.top, P.foot)
    local cyc = 8
    local ph = t % cyc
    -- the window: night sky, the moon, its bars
    local ww, wh = min(w * 0.26, h * 0.62), h * 0.5
    local wx, wy = x + (w - ww) / 2, y + h * 0.07
    Ck.glow(x + w / 2, wy + wh * 0.4, ww * 1.5, wh * 1.2, P.skyLo, 0.2)
    K.col(P.frame)
    rect(wx - 0.8, wy + ww * 0.3, ww + 1.6, wh - ww * 0.3 + 0.8)
    g.ellipse("fill", K.X(wx + ww / 2), K.Y(wy + ww * 0.32), (ww / 2 + 0.8) * sc, (ww * 0.32 + 0.8) * sc)
    K.col(P.sky)
    g.ellipse("fill", K.X(wx + ww / 2), K.Y(wy + ww * 0.32), ww / 2 * sc, ww * 0.32 * sc)
    K.grad(K.R(wx, wy + ww * 0.3, ww, wh - ww * 0.3), 0, P.sky, P.skyLo)
    local mr = ww * 0.19
    Ck.glow(wx + ww * 0.62, wy + wh * 0.32, mr * 2.6, mr * 2.6, P.moon, 0.3)
    K.col(P.moon)
    g.circle("fill", K.X(wx + ww * 0.62), K.Y(wy + wh * 0.32), mr * sc)
    K.col(P.sky, 0.28)
    g.circle("fill", K.X(wx + ww * 0.62 + mr * 0.3), K.Y(wy + wh * 0.32 - mr * 0.2), mr * 0.24 * sc)
    for k = 0, 3 do
      K.col(WHITE, 0.5 + 0.4 * sin(t * 2.3 + k * 1.9))
      rect(wx + ww * (0.14 + ((k * 37) % 23) / 60), wy + wh * (0.2 + ((k * 53) % 31) / 60), 0.4, 0.4)
    end
    K.col(P.frame)
    rect(wx + ww / 2 - 0.3, wy, 0.6, wh)
    rect(wx, wy + wh * 0.55, ww, 0.6)
    rect(wx - 2, wy + wh, ww + 4, 1)
    -- the curtains either side, tied back
    for side = -1, 1, 2 do
      local cx0 = x + w / 2 + side * (ww / 2 + 1)
      local cx1 = cx0 + side * max(5, w * 0.075)
      K.col(P.drapeLo)
      g.polygon("fill", K.X(cx0), K.Y(wy - 2), K.X(cx1), K.Y(wy - 2), K.X(cx1 + side * 1.5), K.Y(wy + wh + 3), K.X(cx0 + side * 2.5), K.Y(wy + wh + 3))
      K.col(P.drape)
      g.polygon("fill", K.X(cx0), K.Y(wy - 2), K.X((cx0 + cx1) / 2), K.Y(wy - 2), K.X(cx1 - side * 0.5), K.Y(wy + wh * 0.6), K.X(cx0 + side * 1.6), K.Y(wy + wh * 0.6))
      K.col(P.rope)
      rect(min(cx0 + side * 1.2, cx1 - side * 0.2), wy + wh * 0.6, abs(cx1 - cx0) - 1.4, 0.6)
    end
    K.col(P.drape)
    rect(wx - max(6, w * 0.085), wy - 3, ww + max(6, w * 0.085) * 2, 2.2, 0.6)
    K.col(P.rope, 0.8)
    rect(wx - max(6, w * 0.085), wy - 1.1, ww + max(6, w * 0.085) * 2, 0.35)
    -- a string of lights along the wall, a candle's glow at each end
    local lights = max(8, floor(w / 7))
    for i = 0, lights do
      local f = i / lights
      if abs(f - 0.5) * w > ww / 2 + max(7, w * 0.1) then
        local ly = y + h * 0.12 + sin(f * pi * 4) * h * 0.02 + h * 0.03
        local on = (i + floor(t * 2)) % 3 ~= 0
        K.col(i % 2 == 0 and P.light or P.petal, on and 0.95 or 0.4)
        g.circle("fill", K.X(x + w * f), K.Y(ly), 0.55 * sc)
        if on then Ck.glow(x + w * f, ly, 2.2, 2.2, P.light, 0.25) end
      end
    end
    -- (a mask on the wall either side, where there's the wall for it: gold, a plume, two dark eyes)
    if w > h * 1.7 then
      for side = -1, 1, 2 do
        local mx, my, ms = x + w / 2 + side * w * 0.36, y + h * 0.34, max(2.2, h * 0.07)
        K.col(P.petal, 0.9)
        g.polygon("fill", K.X(mx + side * ms * 0.5), K.Y(my - ms * 0.3), K.X(mx + side * ms * 1.5), K.Y(my - ms * 1.7), K.X(mx + side * ms * 0.9), K.Y(my))
        K.col(P.mask)
        g.ellipse("fill", K.X(mx), K.Y(my), ms * 1.1 * sc, ms * 0.56 * sc)
        g.polygon("fill", K.X(mx - ms * 0.5), K.Y(my + ms * 0.2), K.X(mx + ms * 0.5), K.Y(my + ms * 0.2), K.X(mx), K.Y(my + ms * 0.95))
        K.col(P.foot)
        g.ellipse("fill", K.X(mx - ms * 0.44), K.Y(my - ms * 0.04), ms * 0.3 * sc, ms * 0.2 * sc)
        g.ellipse("fill", K.X(mx + ms * 0.44), K.Y(my - ms * 0.04), ms * 0.3 * sc, ms * 0.2 * sc)
      end
    end
    -- the table: blue felt in a wooden rim
    local cx, cy = x + w / 2, y + h * 0.9
    local rx, ry = w * 0.45, h * 0.3
    -- the dealer and the guests behind it
    local key = "meowscarada"
    local px = pxFor(key, h * 0.36)
    local dfoot = cy - ry * 0.86
    if Hs then Hs.spot(cx, dfoot + 1, 12 * px) end
    local gp = pxFor("g571", h * 0.3)
    local gx = rx * 0.66
    local gfoot = cy - ry * 0.7
    Ck.shadow("g571", cx - gx, gfoot, gp, 0.8)
    if not Ck.sprite("g571", "Idle", t, cx - gx, gfoot, gp, false) then monFallback(571, cx - gx, gfoot, h * 0.3) end
    Ck.shadow("g302", cx + gx, gfoot, gp, 0.8)
    if not Ck.sprite("g302", "Idle", t + 0.6, cx + gx, gfoot, gp, false) then monFallback(302, cx + gx, gfoot, h * 0.3) end
    local ok = hostAt(hs and hs[1], key, cx, dfoot, px, ph < 2 and "Swing" or "Hop", ph < 2 and ph - 0.25 or ph - 4.1)
    if not ok then monFallback(908, cx, dfoot, h * 0.36) end
    K.col(BLACK, 0.4)
    g.ellipse("fill", K.X(cx), K.Y(cy + 1), (rx + 1) * sc, (ry + 0.6) * sc)
    K.col(P.woodLo)
    g.ellipse("fill", K.X(cx), K.Y(cy), rx * sc, ry * sc)
    K.col(P.wood)
    g.ellipse("fill", K.X(cx), K.Y(cy - 0.5), (rx - 0.6) * sc, (ry - 0.7) * sc)
    K.col(P.feltLo)
    g.ellipse("fill", K.X(cx), K.Y(cy), (rx - 2) * sc, (ry - 1.8) * sc)
    K.col(P.felt)
    g.ellipse("fill", K.X(cx), K.Y(cy + 0.6), (rx - 2.6) * sc, (ry - 2.6) * sc)
    Ck.glow(cx, cy - ry * 0.3, rx * 0.6, ry * 0.6, P.skyLo, 0.22)
    -- the guests' cards, the board (the flop together, the turn, the river), the pot
    local f0 = K.getFade()
    K.setFade(f0 * (ph > cyc - 0.5 and (cyc - ph) / 0.5 or 1))
    local bw = min(w * 0.062, h * 0.13)
    local bh = bw * 1.4
    local hw = bw * 0.62
    for side = -1, 1, 2 do
      if ph > 0.5 then
        local e = K.outCubic(min(1, (ph - 0.5) / 0.3))
        local hx0 = cx + side * gx * e
        local hy0 = dfoot + (gfoot + 1.5 - dfoot) * e
        Ck.card(hx0 - hw * 1.05, hy0, hw, hw * 1.4, 0, 0)
        Ck.card(hx0 + hw * 0.05, hy0 + 0.3, hw, hw * 1.4, 0, 0)
      end
    end
    local bx0 = cx - (bw * 5 + bw * 0.12 * 4) / 2
    local by0 = cy - ry * 0.52
    for i = 1, 5 do
      local at = i <= 3 and 1.3 + (i - 1) * 0.12 or (i == 4 and 2.7 or 3.9)
      if ph > at - 0.2 then
        local face = min(1, max(0, (ph - at) / 0.3))
        Ck.card(bx0 + (i - 1) * bw * 1.12, by0, bw, bh, Cs.card(15 - i, 2), face)
      end
    end
    local cr = max(1.1, bw * 0.3)
    Ck.chips(cx - bw * 3.6, by0 + bh * 0.9, cr, 2600, 4)
    Ck.chips(cx + bw * 3.7, by0 + bh * 0.75, cr, 600, 3)
    if ph > 4.1 and ph < 5.2 then
      local k = ph - 4.1
      K.sparkle(bx0 + bw * 5.4, by0, 3 * (1 - k) + 0.8, C.goldTop, 1 - k * 0.6)
      K.sparkle(bx0 - bw * 0.2, by0 + bh, 2.2 * (1 - k) + 0.6, WHITE, 1 - k)
    end
    K.setFade(f0)
    -- (petals off her cape as the river turns)
    for k = 1, 7 do
      local f = (ph - 4 - k * 0.09) / 1.7
      if f > 0 and f < 1 then
        local pxp = cx + ((k * 29) % 13 - 6) * px * 2.2 + sin(f * 5 + k) * 2
        local pyp = dfoot - 26 * px + f * (30 * px + ry * 0.5)
        local r = max(1, px * 1.3 * sc)
        K.col(P.petal, (1 - f) * 0.95)
        g.polygon("fill", K.X(pxp), K.Y(pyp) - r, K.X(pxp) + r * 0.7, K.Y(pyp), K.X(pxp), K.Y(pyp) + r, K.X(pxp) - r * 0.7, K.Y(pyp))
      end
    end
  end

  -- Flame Body Derby: the booth with its two callers over the stands, the runners down the stretch
  function Sc.race(p, t, hs)
    local g = G()
    local P = PAL.race
    local x, y, w, h = p[1], p[2], p[3], p[4]
    local sc = K.sc
    local hy = y + h * 0.46
    K.grad(K.R(x, y, w, h * 0.46), 0, P.sky, P.skyLo)
    -- the stands along the far rail, their lit windows drifting by
    local speed = 26
    local sy = y + h * 0.26
    K.grad(K.R(x, sy, w, h * 0.2), 0, P.stand, P.standLo)
    local step = 6.5
    local off = (t * speed * 0.22) % step
    K.col(P.window, 0.7)
    for i = 0, floor(w / step) + 1 do
      local wx = x + i * step - off
      rect(wx, sy + h * 0.04, 1.5, 1)
      rect(wx + 3.2, sy + h * 0.105, 1.5, 1)
    end
    for i = 0, floor(w / 26) + 1 do
      local fx = x + i * 26 - (t * speed * 0.22) % 26
      K.col(P.standLo)
      rect(fx, sy - h * 0.07, 0.4, h * 0.07)
      K.col(i % 2 == 0 and RK.crimson or AMBER)
      g.polygon("fill", K.X(fx + 0.4), K.Y(sy - h * 0.07), K.X(fx + 3.4 + sin(t * 6 + i) * 0.4), K.Y(sy - h * 0.05), K.X(fx + 0.4), K.Y(sy - h * 0.03))
    end
    -- the track: turf, the rail and its posts, the dirt
    K.col(P.grass)
    rect(x, hy - 0.4, w, h * 0.05)
    K.grad(K.R(x, hy + h * 0.04, w, h * 0.5), 0, P.dirt, P.dirtLo)
    K.col(P.rail, 0.95)
    rect(x, hy - 1.2, w, 0.5)
    step = 11
    off = (t * speed) % step
    for i = 0, floor(w / step) + 1 do rect(x + i * step - off, hy - 1.2, 0.6, 2.6) end
    K.col(BLACK, 0.1)
    rect(x, hy + h * 0.22, w, 0.3)
    rect(x, hy + h * 0.38, w, 0.3)
    -- (hoof marks sliding by)
    for i = 0, floor(w / 17) + 1 do
      K.col(BLACK, 0.1)
      g.ellipse("fill", K.X(x + i * 17 - (t * speed * 1.2) % 17), K.Y(hy + h * (0.16 + (i % 3) * 0.13)), 1.6 * sc, 0.4 * sc)
    end
    -- the runners, jostling: four of them, the nearest last
    local rp = pxFor("78", h * 0.26)
    for i = 1, 4 do
      local key = RUNNERS[i]
      local foot = hy + h * (0.1 + i * 0.105)
      local cx = x + w * (0.56 + 0.13 * sin(t * 0.6 + i * 2.1) + (i - 2.5) * 0.05)
      for k = 1, 3 do
        local a = (t * 2.4 + k * 0.33 + i * 0.2) % 1
        K.col(P.dirt, 0.6 * (1 - a))
        g.circle("fill", K.X(cx - 11 * rp - a * 7), K.Y(foot - 0.6 - a * 1.8), (0.7 + a * 1.3) * sc)
      end
      Ck.shadow(key, cx, foot + 0.3, rp)
      if not Ck.sprite(key, "Walk", t * 1.8 + i * 0.13, cx, foot, rp, false) then
        monFallback(i % 2 == 0 and 77 or 78, cx, foot + 1.5, h * 0.3)
      end
    end
    -- the near rail
    K.col(P.rail, 0.95)
    rect(x, y + h - 2.6, w, 0.6)
    off = (t * speed * 1.5) % 16
    for i = 0, floor(w / 16) + 1 do rect(x + i * 16 - off, y + h - 2.6, 0.8, 2.6) end
    -- the booth: its roof, the glass with the two behind their desk, ON AIR
    local bw = max(22, min(w * 0.36, h * 0.9))
    local bh = h * 0.42
    local bx, by = x + max(2, w * 0.04), y + h * 0.05
    local roof = max(2, bh * 0.13)
    local desk = max(2.6, bh * 0.2)
    K.col(P.standLo)
    rect(bx + bw * 0.12, by + bh, 1, hy - by - bh)
    rect(bx + bw * 0.88 - 1, by + bh, 1, hy - by - bh)
    K.col(BLACK, 0.4)
    rect(bx + 0.8, by + 1.2, bw, bh)
    Ck.chamfer(K.R(bx, by + 0.6, bw, bh - 0.6), 1.4, RK.gunmetal, 1, RK.slate, 1)
    local gx, gy, gw, gh = bx + 1.2, by + roof + 0.4, bw - 2.4, bh - roof - 0.4 - desk
    K.grad(K.R(gx, gy, gw, gh), 0, P.glass, P.glassLo)
    Ck.glow(gx + gw / 2, gy + gh, gw * 0.6, gh * 0.95, RK.amber, 0.24)
    local hp = Ck.snap(min(0.8, (gh + 5) / 27.5))
    local foot = gy + gh + max(2, min(6, 27 * hp - gh))
    local ph = t % 9
    clipIn(gx, gy, gw, gh + 0.2)
    local ok1 = hostAt(hs and hs[1], "passimian", gx + gw * 0.28, foot, hp, "Swing", ph - 6.2)
    local ok2 = hostAt(hs and hs[2], "cinderace", gx + gw * 0.72, foot, hp, ph < 4 and "Kick" or "Hop", ph < 4 and ph - 2.4 or ph - 7)
    clipOut()
    if not ok1 then monFallback(766, gx + gw * 0.28, gy + gh, gh) end
    if not ok2 then monFallback(815, gx + gw * 0.72, gy + gh, gh) end
    K.slash(K.R(gx, gy, gw, gh), 0.07, 0.16)
    K.ring(K.R(gx, gy, gw, gh), 0, RK.slate, 1, 0.35)
    K.col(RK.slate)
    rect(bx + 0.5, gy + gh, bw - 1, 0.8)
    K.col(P.desk)
    rect(bx + 0.5, gy + gh + 0.8, bw - 1, desk - 1.2)
    for who = 1, 2 do
      local mx = gx + gw * (who == 1 and 0.42 or 0.58)
      K.col(RK.ash)
      rect(mx - 0.15, gy + gh - 2.2, 0.3, 2.2)
      g.circle("fill", K.X(mx), K.Y(gy + gh - 2.5), 0.7 * sc)
    end
    K.col(RK.slate)
    rect(bx - 1, by, bw + 2, roof)
    K.col(RK.amber, 0.9)
    rect(bx - 1, by + roof - 0.4, bw + 2, 0.4)
    local lit = floor(t * 1.6) % 2 == 0
    local lw = min(bw * 0.4, 9)
    if lit then Ck.glow(bx + bw - lw / 2 - 0.6, by + roof * 0.45, lw * 0.8, roof * 1.3, RK.crimson, 0.55) end
    K.col(lit and RK.crimson or RK.gunmetal)
    rect(bx + bw - lw - 0.6, by + 0.3, lw, roof - 0.9, 0.5)
    K.col(WHITE, lit and 1 or 0.5)
    g.circle("fill", K.X(bx + bw - lw + 0.7), K.Y(by + roof * 0.45), 0.45 * sc)
    if roof >= 2.6 then
      local word = T("race.onAir")
      local fs = min(1.9, roof * 0.58)
      if K.width(word, fs) <= lw - 2.4 then K.bold(word, bx + bw - lw + 1.5, by + 0.3 + (roof - 0.9 - fs * 1.2) / 2, fs, WHITE, nil, nil, lit and 1 or 0.5) end
    end
  end

  -- Bone Club: two in the ring trading blows before the crowd, Marowak calling it from his desk at ringside
  function Sc.fight(p, t, hs)
    local g = G()
    local P = PAL.fight
    local x, y, w, h = p[1], p[2], p[3], p[4]
    local sc = K.sc
    K.grad(p, 0, P.top, P.foot)
    local cyc = 3.2
    local beat = t % cyc
    local first = beat < cyc / 2
    local bt = first and beat or beat - cyc / 2
    local atk, def = first and "68" or "143", first and "143" or "68"
    local hit = Ck.hitAt(atk, "Attack")
    local swinging = bt < Ck.animLen(atk, "Attack")
    local hurt = bt > hit and bt < hit + max(0.3, Ck.animLen(def, "Hurt"))
    -- the lights over the ring, the crowd (two rows, up at a hit)
    Ck.glow(x + w * 0.5, y, w * 0.5, h * 0.9, WHITE, 0.07)
    Ck.glow(x + w * 0.3, y, w * 0.2, h * 0.7, P.red, 0.12)
    Ck.glow(x + w * 0.7, y, w * 0.2, h * 0.7, P.blue, 0.12)
    for row = 0, 1 do
      K.col(row == 0 and P.crowd2 or P.crowd)
      local step = 5
      for i = 0, floor(w / step) + 1 do
        local bob = sin(t * (hurt and 14 or 4) + i * 1.7 + row * 2) * (hurt and 0.8 or 0.4)
        g.circle("fill", K.X(x + i * step + row * 2.5), K.Y(y + h * (0.16 + row * 0.1) + bob), 2.4 * sc)
      end
      rect(x, y + h * (0.18 + row * 0.1), w, h * 0.3)
    end
    -- the ring: its canvas, the apron under it, posts and ropes
    local rw = min(w * 0.64, h * 1.6)
    local rx = x + w * 0.6 - rw / 2
    if rx + rw > x + w - 2 then rx = x + w - 2 - rw end
    local top = y + h * 0.56
    local front = y + h * 0.84
    K.col(BLACK, 0.4)
    rect(rx - 1, front, rw + 2, h * 0.16)
    K.col(P.ring)
    g.polygon("fill", K.X(rx + rw * 0.07), K.Y(top), K.X(rx + rw * 0.93), K.Y(top), K.X(rx + rw), K.Y(front), K.X(rx), K.Y(front))
    K.col(P.ringHi, 0.6)
    g.polygon("fill", K.X(rx + rw * 0.2), K.Y(top + (front - top) * 0.2), K.X(rx + rw * 0.8), K.Y(top + (front - top) * 0.2),
      K.X(rx + rw * 0.84), K.Y(front - (front - top) * 0.2), K.X(rx + rw * 0.16), K.Y(front - (front - top) * 0.2))
    K.grad(K.R(rx, front, rw, h * 0.13), 0, P.apron, P.apronLo)
    K.col(WHITE, 0.5)
    rect(rx, front, rw, 0.4)
    local postH = h * 0.26
    for k = 0, 2 do
      K.col(P.rope, 0.6)
      rect(rx + rw * 0.07, top - postH * (0.3 + k * 0.3), rw * 0.86, 0.35)
    end
    K.col(P.red)
    rect(rx + rw * 0.07 - 0.6, top - postH, 1.2, postH, 0.4)
    K.col(P.blue)
    rect(rx + rw * 0.93 - 0.6, top - postH, 1.2, postH, 0.4)
    -- the two of them: one swings, the other takes it, then the other way
    local foot = top + (front - top) * 0.55
    local px = pxFor("68", h * 0.38)
    local ax, bx = rx + rw * 0.33, rx + rw * 0.67
    Ck.shadow("68", ax, foot + 0.3, px)
    Ck.shadow("143", bx, foot + 0.3, px)
    local okA, okB
    if first then
      okA = swinging and Ck.spriteOnce("68", "Attack", bt, ax, foot, px, false) or (not swinging and Ck.sprite("68", "Idle", t, ax, foot, px, false))
      okB = hurt and Ck.spriteOnce("143", "Hurt", bt - hit, bx + 1.2, foot, px, true) or (not hurt and Ck.sprite("143", "Idle", t, bx, foot, px, true))
    else
      okB = swinging and Ck.spriteOnce("143", "Attack", bt, bx, foot, px, true) or (not swinging and Ck.sprite("143", "Idle", t, bx, foot, px, true))
      okA = hurt and Ck.spriteOnce("68", "Hurt", bt - hit, ax - 1.2, foot, px, false) or (not hurt and Ck.sprite("68", "Idle", t, ax, foot, px, false))
    end
    if not okA then monFallback(68, ax, foot + 1.5, h * 0.4) end
    if not okB then monFallback(143, bx, foot + 1.5, h * 0.4) end
    if hurt and bt < hit + 0.24 then
      local k = (bt - hit) / 0.24
      local sx = first and bx - 3 * px or ax + 3 * px
      K.sparkle(sx, foot - 16 * px, 4 * (1 - k) + 1.4, WHITE, 1 - k * 0.5)
      K.sparkle(sx + (first and 2 or -2), foot - 20 * px, 2.4 * (1 - k) + 0.8, GOLDHI, 1 - k)
    end
    -- (the front ropes over their feet)
    K.col(P.rope, 0.85)
    rect(rx + 0.6, front - postH * 0.5, rw - 1.2, 0.4)
    rect(rx + 0.6, front - postH * 0.24, rw - 1.2, 0.4)
    K.col(P.red)
    rect(rx, front - postH * 0.72, 1.5, postH * 0.76, 0.4)
    K.col(P.blue)
    rect(rx + rw - 1.5, front - postH * 0.72, 1.5, postH * 0.76, 0.4)
    -- Marowak at ringside: his desk, a microphone, the bone up at every hit
    local key = "marowak"
    local mp = pxFor(key, h * 0.3)
    local mx = max(x + 19 * mp, min(rx - 4 * mp, x + w * 0.15))
    local dy = y + h * 0.89
    if Hs then Hs.spot(mx, dy, 12 * mp) end
    local ok = hostAt(hs and hs[1], key, mx, dy + 4 * mp, mp, "Swing", (hurt or bt > hit) and bt - hit or -1)
    if not ok then monFallback(105, mx, dy + 2, h * 0.3) end
    local dw = 27 * mp
    K.col(BLACK, 0.4)
    rect(mx - dw / 2 + 0.6, dy + 0.8, dw, y + h - dy)
    Ck.chamfer(K.R(mx - dw / 2, dy, dw, y + h - dy + 2), 1.2, P.desk, 1, RK.amber, 0.8)
    K.col(RK.crimson)
    rect(mx - dw / 2 + 1.4, dy + 1.6, dw - 2.8, 0.5)
    K.col(RK.ash)
    rect(mx + dw * 0.26, dy - 2.6, 0.35, 2.6)
    K.col(RK.amber)
    g.circle("fill", K.X(mx + dw * 0.26 + 0.17), K.Y(dy - 3), 0.8 * sc)
  end

  -- ------- the monitor

  -- a game's tag (what's on there now) from x, hgt high -> its width (0: nothing to say)
  function D.tag(id, x, y, hgt, clock)
    local fs = hgt * 0.62
    if id == "slots" then
      if live.free then return Ck.label(T("slots.freeSpins"), x, y, hgt, C.goldTop, C.goldDark, fs, 0.8 + 0.2 * K.pulse()) end
      if live.top > 0 then return Ck.label(timesText(live.top), x, y, hgt, TILE.slots, K.dark(TILE.slots, 0.45), fs) end
    elseif id == "roulette" then
      local n = live.last
      if n and n >= 0 then
        local color = Cs.roulette.colorOf(n)
        return Ck.label(numText(n), x, y, hgt, color == "red" and REDHI or (color == "green" and GREENHI or INKHI),
          color == "red" and RED or (color == "green" and GREEN or INK), fs)
      end
      return Ck.label("0-36", x, y, hgt, GREENHI, GREEN, fs)
    elseif id == "blackjack" then
      return Ck.label("3 : 2", x, y, hgt, C.goldTop, C.goldDark, fs)
    elseif id == "holdem" then
      if live.seat > 0 then
        local w = Ck.moneyW(live.seat, fs) + 6
        Ck.plate(K.R(x, y, w, hgt), C.goldTop, C.goldDark, hgt * 0.36, 0.8 + 0.2 * K.pulse())
        Ck.money(live.seat, x + 3.2, y + (hgt - fs * 1.2) / 2, fs, C.white)
        return w
      end
      local w = hgt * 3.5
      Ck.plate(K.R(x, y, w, hgt), C.cardFace, C.cardEdge, hgt * 0.36)
      for s = 1, 4 do Ck.suit(s, x + hgt * 0.6 + (s - 1) * hgt * 0.74, y + hgt / 2, hgt * 0.58, 1) end
      return w
    elseif id == "race" then
      return Ck.label(raceText(live.race), x, y, hgt, TILE.race, K.dark(TILE.race, 0.45), fs)
    end
    return 0
  end

  -- the picture: the chosen game's scene; another game: the old one rolls out the way the drum turned, the new in
  -- behind it, static and a bright band over both, the channel's number up for a moment
  function D.picture(p, clock, id)
    local e = (clock - mv.chAt) / CH_T
    local scene = Sc[id]
    K.col(BLACK)
    K.box("fill", p, 0)
    K.scissor(p)
    if mv.from and e >= 0 and e < 1 and Sc[mv.from] then
      local k = K.outBack(min(1, e / 0.7))
      local span = p[4] + 2.4
      local dir = mv.chDir
      Sc[mv.from](K.R(p[1], p[2] - dir * span * k, p[3], p[4]), clock - mv.fromAt, hosts[mv.from])
      if scene then scene(K.R(p[1], p[2] + dir * span * (1 - k), p[3], p[4]), clock - mv.tuneAt, hosts[id]) end
      K.col(BLACK)
      if dir > 0 then rect(p[1], p[2] + span * (1 - k) - 2.4, p[3], 2.4)
      else rect(p[1], p[2] - span * (1 - k) + p[4], p[3], 2.4) end
      -- (static: streaks of snow, thinning out; a band of light rolling down; a flash as it starts)
      local a = (1 - e) * (1 - e)
      local seed = (floor(clock * 60) * 7919) % 104729
      for i = 1, 26 do
        seed = (seed * 1103 + 12347) % 104729
        local ny = p[2] + (seed % 1000) / 1000 * p[4]
        seed = (seed * 1103 + 12347) % 104729
        local nw = p[3] * (0.06 + (seed % 7) * 0.045)
        local nx = p[1] + (seed % 1000) / 1000 * (p[3] - nw)
        K.col(i % 3 == 0 and BLACK or WHITE, a * (0.22 + (seed % 5) * 0.08))
        rect(nx, ny, nw, 0.3 + (seed % 3) * 0.25)
      end
      K.col(WHITE, 0.13 * (1 - e))
      rect(p[1], p[2] + p[4] * ((e * 1.6) % 1), p[3], p[4] * 0.1)
      if e < 0.16 then
        K.col(WHITE, 0.4 * (1 - e / 0.16))
        K.box("fill", p, 0)
      end
    else
      mv.from = false
      if scene then scene(p, clock - mv.tuneAt, hosts[id]) end
    end
    clipOut()
    -- the tube: scan lines, its corners in shade, a glare across the glass
    local g = G()
    if not K.retro() then
      g.setColor(0, 0, 0, 0.1 * K.getFade())
      local y0, y1, x0, pw = K.Y(p[2]), K.Y(p[2] + p[4]), K.X(p[1]), p[3] * K.sc
      local stepPx = max(3, floor(K.sc * 0.7))
      for yy = floor(y0), y1, stepPx do g.rectangle("fill", x0, yy, pw, 1) end
      K.grad(K.R(p[1], p[2], p[3], min(7, p[4] * 0.16)), 0, SHADE1, SHADE0)
      K.grad(K.R(p[1], p[2] + p[4] - min(6, p[4] * 0.14), p[3], min(6, p[4] * 0.14)), 0, SHADE0, SHADE1)
      K.slash(p, 0.035, 0.08)
    end
    -- (the channel's number, as a set shows it)
    local since = clock - mv.chAt
    if since >= 0 and since < 1.5 and chText[st.cursor] then
      local a = since < 1.1 and 1 or 1 - (since - 1.1) / 0.4
      local fs = max(4.6, min(7, p[4] * 0.14))
      local word = chText[st.cursor]
      K.bold(word, p[1], p[2] + 2.2, fs, BLACK, "right", p[3] - 2.6, a * 0.6)
      K.bold(word, p[1], p[2] + 1.7, fs, GREENHI, "right", p[3] - 3.1, a)
    end
    K.scissor(st.clip)
  end

  -- the monitor: a bezel (the channel, the game, what's on there now, LIVE) over the picture
  function D.monitor(b, clock, id)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local z = mv.z
    Ck.chamfer(b, 3, RK.obsidian, 0.96, RK.slate, 1)
    local barH = h >= 34 and grown(6.2 * z) or 0
    if barH > 0 then
      local i = st.cursor
      local cy = y + 1.2
      local tx = x + 3.4
      local right = x + w - 3
      -- (LIVE, at the right: a lamp blinking)
      local word = T("casino.live")
      local lw = K.width(word, 2.9 * z) + 4.6
      K.col(RK.crimson, floor(clock * 2) % 2 == 0 and 1 or 0.35)
      G().circle("fill", K.X(right - lw + 1.3), K.Y(cy + barH / 2), 1 * K.sc)
      K.bold(word, right - lw + 3.6, cy + (barH - 2.9 * z * 1.2) / 2, 2.9 * z, RK.white)
      right = right - lw - 2
      -- (the channel's number is the picture's own, in its corner as the channel changes: not repeated here)
      local name = T(nameKey[id])
      local fs = K.fit(name, 4.1 * z, right - tx)
      if K.width(name, fs) <= right - tx then
        K.bold(name, tx, cy + (barH - fs * 1.2) / 2, fs, RK.white)
        tx = tx + K.width(name, fs) + 3
        -- (what's on there now, then its line where there's still the room)
        if right - tx > 16 then
          local tw = D.tag(id, tx, cy + (barH - 4.6 * z) / 2 + 0.1, 4.6 * z, clock)
          if tw > 0 then tx = tx + tw + 3 end
        end
        local tag = T(tagKey[id])
        if K.width(tag, 2.9 * z) <= right - tx - 2 then
          K.text(tag, tx, cy + (barH - 2.9 * z * 1.2) / 2, 2.9 * z, RK.ash, "right", right - tx)
        end
      end
    end
    local p = K.R(x + 2, y + 1.6 + barH, w - 4, h - 3.6 - barH)
    if p[3] > 4 and p[4] > 4 then D.picture(p, clock, id) end
    K.ring(p, 0, C.white, 0.1, 0.3)
    -- (the game's colour along the picture's top)
    if TILE[id] and barH > 0 then
      K.col(TILE[id], 0.85)
      rect(p[1], p[2] - 0.5, p[3], 0.5)
    end
    Ck.brackets(b, 3.4, RK.crimson, 0.85)
    K.addHit(b, "win", LAUNCH)
  end

  -- ------- the host's row: its face, its plate (the name, the game's line) or its invitation; the least and PLAY

  -- the height every host's every invitation fits a panel w wide at `size` (the row never moves with the line);
  -- made again only when the room, the size or the words' scale change
  local function needH(w, size)
    local ts = K.textScale and K.textScale() or 1
    if mv.needW == w and mv.needS == size and mv.needZ == ts then return mv.needH end
    local room = max(1, w - 6.5)
    local lines = 1
    for _, g in pairs(greet) do
      for i = 1, g.n do lines = max(lines, ceil(K.width(T(g.keys[i]), size) * 1.03 / room)) end
    end
    mv.needW, mv.needS, mv.needZ = w, size, ts
    mv.needH = lines * K.lineH(size) * 1.18 + 6.2
    return mv.needH
  end
  -- (the row's height in a column w wide: the tab over the panel, then the panel)
  function D.hostH(w)
    local z = mv.z
    local cam = camFit(15.6 * z)
    local pw = max(22, min(32, w * 0.27))
    local bw = w - cam - pw - 3.6
    local cap = grown(17.5 * z)
    local need = needH(bw, 3.3 * z)
    local size = 3.3 * z
    -- (a phone: the row as tall as its words need, within reason)
    if K.tall() then cap = max(cap, min(need, 34)) end
    if need > cap then
      size = 2.9 * z
      need = needH(bw, size)
    end
    mv.hostSize = size
    -- (a phone: PLAY a thumb's height under the least it takes)
    if K.tall() then need = max(need, K.tap(0) + lineOf(3.3 * z) + 0.8) end
    return 2.6 + max(cam, min(cap + 2, need))
  end
  function D.play(b, id, clock)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local z = mv.z
    local m = least[id] or 0
    local top = 0
    if m > 0 and h >= 12 then
      -- (the least: "From" / "Buy-in" and the chips)
      local word = T(id == "holdem" and "casino.buyIn" or "casino.from")
      local ws, ms = 2.8 * z, 3.3 * z
      local ww = K.width(word, ws)
      local mw = Ck.moneyW(m, ms)
      if ww + mw + 1.4 <= w then
        local sx = x + (w - ww - mw - 1.4) / 2
        K.text(word, sx, inLine(y, ms) + onBase(ms, ws), ws, RK.ash)
        Ck.money(m, sx + ww + 1.4, inLine(y, ms), ms, RK.amber)
      else
        Ck.money(m, x + w / 2, inLine(y, ms), ms, RK.amber, "center")
      end
      top = lineOf(ms) + 0.6
    end
    local pb = K.R(x, y + top, w, h - top)
    Ck.glow(pb[1] + pb[3] / 2, pb[2] + pb[4] / 2, pb[3] * 0.7, pb[4] * 1.1, RK.crimson, 0.22 + 0.08 * sin(clock * 3))
    Ck.chamfer(pb, 2, RK.crimson, 1, K.light(RK.crimson, 0.4), 0.95)
    K.slash(pb, 0.14, 0.08)
    K.shine(pb, 3.4)
    local word = T("casino.play")
    local ws = K.fit(word, min(4.6 * z, pb[4] * 0.5), pb[3] - 8)
    local wx = pb[1] + (pb[3] - K.width(word, ws) - 3.8) / 2
    K.bold(word, wx, pb[2] + (pb[4] - ws * 1.2) / 2, ws, RK.white)
    local ax, ay = wx + K.width(word, ws) + 1.7, pb[2] + pb[4] / 2
    K.col(RK.white)
    G().polygon("fill", K.X(ax), K.Y(ay - 1.6), K.X(ax + 2.3), K.Y(ay), K.X(ax), K.Y(ay + 1.6))
    K.addHit(pb, "win", LAUNCH)
  end
  function D.host(b, id, clock)
    local x, w, z = b[1], b[3], mv.z
    local py, ph = b[2] + 2.6, b[4] - 2.6
    local hs = hosts[id]
    local h = hs and hs[hs.said or 1]
    -- (its face: the one who spoke last)
    local cam = min(camFit(15.6 * z), ph)
    local pw = max(22, min(32, w * 0.27))
    if h then
      Hs.cam(h, x, py + (ph - cam) / 2, cam)
    else
      Ck.chamfer(K.R(x, py + (ph - cam) / 2, cam, cam), cam * 0.14, RK.gunmetal, 1, RK.slate, 1)
      K.col(TILE[id] or RK.crimson)
      rect(x + cam * 0.3, py + (ph - cam) / 2 + cam * 0.3, cam * 0.4, cam * 0.4, cam * 0.1)
    end
    D.play(K.R(x + w - pw, py, pw, ph), id, clock)
    local bx, bw = x + cam + 1.8, w - cam - pw - 3.6
    -- (the host's face and words: where Meowth says the day's gift, the host quiet meanwhile)
    mark("say", x, py, w - pw - 1.8, ph)
    local up = h and Hs.alpha(h) or 0
    -- its plate while it isn't talking: who hosts, the game's line
    if up < 0.99 then
      local f0 = K.getFade()
      K.setFade(f0 * (1 - up))
      local pb = K.R(bx, py, bw, ph)
      Ck.chamfer(pb, 2.2, RK.gunmetal, 0.95, RK.slate, 0.95)
      K.col(TILE[id] or RK.crimson)
      rect(bx + 0.4, py + 2.4, 0.9, ph - 2.8)
      local cap = T("casino.hostedBy")
      local cw = K.width(cap, 2.5 * z) + 4.4
      Ck.chamfer(K.R(bx + 2.6, py - 2.4, min(bw - 6, cw), 4.4), 1.2, RK.slate, 1, RK.white, 0.18)
      K.bold(cap, bx + 4.8, py - 2.4 + (4.4 - 2.5 * z * 1.2) / 2, 2.5 * z, RK.ash)
      local name = hostLine[id] or T(nameKey[id])
      local tag = T(tagKey[id])
      local room = bw - 7
      local ns = K.fit(name, 4.3 * z, room)
      if K.width(name, ns) > room and hostOne[id] then
        name = hostOne[id]
        ns = K.fit(name, 4.3 * z, room)
      end
      local block = lineOf(ns) + lineOf(3 * z) + 0.4
      local ty = py + 1.6 + max(0, (ph - 1.6 - block) / 2)
      K.bold(name, bx + 3.6, inLine(ty, ns), ns, RK.white)
      K.text(cut(40, tag, 3 * z, room), bx + 3.6, inLine(ty + lineOf(ns) + 0.4, 3 * z), 3 * z, RK.ash)
      K.setFade(f0)
    end
    if h and up > 0.01 and not st.meowthSays then
      Hs.bubble(h, K.R(bx, py, bw, ph), x + cam, py + ph / 2, mv.hostSize or 3.3)
    end
  end

  -- ------- the directory

  -- a game's host's face (both of the Derby's where it's the hero), size units square from x, y: in a dark window
  -- rimmed in the game's colour
  function D.face(id, x, y, s, a, hero)
    local col = TILE[id] or RK.crimson
    local keys = HOSTS[id]
    local hs = hosts[id]
    K.col(RK.obsidian, a)
    rect(x - 0.5, y - 0.5, s + 1, s + 1, 0.8)
    local face = "Normal"
    local who = 1
    if hero and hs then
      who = hs.said or 1
      if hs[who] then face = Hs.face(hs[who]) end
    end
    local key = keys and keys[who]
    if not (key and Ck.portrait(key .. "_f", face, x, y, s, a)) then
      K.col(col, 0.5 * (a or 1))
      rect(x, y, s, s, 0.6)
    end
    K.ring(K.R(x - 0.5, y - 0.5, s + 1, s + 1), 0.8, col, (hero and 1 or 0.7) * (a or 1), 0.4)
    -- (the other of two, small, at its corner)
    if hero and keys and keys[2] then
      local s2 = s * 0.5
      local key2 = keys[who == 1 and 2 or 1]
      local x2, y2 = x + s - s2 * 0.84, y + s - s2 * 0.84
      K.col(RK.obsidian, a)
      rect(x2 - 0.5, y2 - 0.5, s2 + 1, s2 + 1, 0.6)
      if not Ck.portrait(key2 .. "_f", "Normal", x2, y2, s2, a) then
        K.col(col, 0.5 * (a or 1))
        rect(x2, y2, s2, s2, 0.5)
      end
      K.ring(K.R(x2 - 0.5, y2 - 0.5, s2 + 1, s2 + 1), 0.6, col, a, 0.35)
    end
  end
  -- a row of the drum: k how much it's the chosen one (0..1), a how far from it
  function D.row(i, x, ry, w, rh, k, a, small, big, clip)
    local id = games[i]
    local col = TILE[id] or RK.crimson
    local z = mv.z
    local alpha = max(0.42, 1 - a * 0.2)
    local fs = small + (big - small) * k
    if k > 0.02 then
      -- (the chosen one's band: the game's colour, a light at its back)
      local band = K.R(x + 1.4, ry + 0.7, w - 2.8, rh - 1.4)
      Ck.glow(band[1] + band[3] * 0.4, band[2] + band[4] / 2, band[3] * 0.7, band[4] * 1.1, col, 0.2 * k)
      Ck.chamfer(band, 2, col, 0.24 * k, col, k)
      if k > 0.9 then
        K.slash(band, 0.1, 0.6)
        K.chevron(band[1] + band[3] - 2.4, band[2] + band[4] / 2, 2.2, RK.white, 1, 0.9)
      end
    end
    K.col(col, alpha)
    rect(x + 2.6, ry + (rh - fs * 0.86) / 2, 0.9, fs * 0.86)
    local fx, fy = x + 4.8, ry + (rh - fs) / 2
    D.face(id, fx, fy, fs, alpha, k > 0.5)
    local duo = HOSTS[id] and HOSTS[id][2] and k > 0.5
    local tx = fx + fs + 2.6 + (duo and fs * 0.1 or 0)
    local room = x + w - (k > 0.5 and 6.4 or 3) - tx
    local name = T(nameKey[id])
    if room < 8 then
      -- (no room for words)
    elseif k > 0.5 then
      -- the chosen one: its name (on two lines when it's long), who hosts it
      -- (never gone: a finger may hold it halfway between two)
      local ka = min(1, 0.55 + (k - 0.5) * 2)
      local ns = 4.5 * z
      if K.width(name, ns) > room then ns = 3.9 * z end
      local two = K.width(name, ns) > room and nameB[id]
      if two then
        ns = 4.1 * z
        while ns > 3 * z and max(K.width(nameA[id], ns), K.width(nameB[id], ns)) > room do ns = ns - 0.2 end
      elseif K.width(name, ns) > room then
        ns = K.fit(name, ns, room)
      end
      local sub = hostLine[id]
      if sub and K.width(sub, 2.7 * z) > room then sub = hostOne[id] end
      if sub and K.width(sub, 2.7 * z) > room then sub = false end
      local step = K.lineH(ns) * 1.16
      local nh = (two and 2 or 1) * step
      local block = nh + (sub and lineOf(2.7 * z) + 0.7 or 0)
      if block > rh - 1.6 then
        sub = false
        block = nh
      end
      local ty = ry + (rh - block) / 2
      if two then
        K.bold(nameA[id], tx, inLine(ty, ns), ns, RK.white, nil, nil, ka)
        K.bold(nameB[id], tx, inLine(ty + step, ns), ns, RK.white, nil, nil, ka)
      else
        K.bold(name, tx, inLine(ty, ns), ns, RK.white, nil, nil, ka)
      end
      if sub then K.bold(sub, tx, inLine(ty + nh + 0.7, 2.7 * z), 2.7 * z, K.light(col, 0.45), nil, nil, ka) end
    else
      local ka = alpha * min(1, 0.55 + (0.5 - k) * 2)
      local ns = 3.5 * z
      if K.width(name, ns) <= room then
        K.text(name, tx, ry + (rh - ns * 1.2) / 2, ns, RK.ash, nil, nil, ka)
      elseif nameB[id] and rh >= K.lineH(3.1 * z) * 2.28 + 0.2 then
        ns = 3.1 * z
        local step = K.lineH(ns) * 1.14
        local ty = ry + (rh - step * 2) / 2
        K.text(cut(50 + i, nameA[id], ns, room), tx, inLine(ty, ns), ns, RK.ash, nil, nil, ka)
        K.text(cut(60 + i, nameB[id], ns, room), tx, inLine(ty + step, ns), ns, RK.ash, nil, nil, ka)
      else
        K.text(cut(70 + i, name, 3.2 * z, room), tx, ry + (rh - 3.2 * z * 1.2) / 2, 3.2 * z, RK.ash, nil, nil, ka)
      end
    end
    K.addHit(K.R(x, ry, w, rh), "win", HIT + i, clip)
  end
  -- the drum: every game a row, the chosen one in the middle, the others either side (the farthest coming round at
  -- both ends)
  function D.drum(b)
    local n = #games
    local x, y, w, h = b[1], b[2], b[3], b[4]
    mark("games", x, y, w, h)
    Ck.chamfer(b, 2.4, RK.gunmetal, 0.92, RK.slate, 0.9)
    if n == 0 then return end
    local small = faceFit(max(6, min(10.6, w * 0.22, h / 5.2)))
    if 40 / K.sc > small * 1.02 and 40 / K.sc <= min(14, w * 0.2, h / 4.6) then small = 40 / K.sc end
    local big = max(small, faceFit(min(18.6, w * 0.27, h * 0.3)))
    local rowH, heroH = K.tap(small + 2.2), big + 5
    local cy = y + h / 2
    -- (where it is, for the finger on it, and how far a row is)
    mv.drumF, mv.dx, mv.dy, mv.dw, mv.dh, mv.dstep = geo.f, x, y, w, h, (rowH + heroH) / 2
    local clip = K.R(x + 0.6, y + 0.8, w - 1.2, h - 1.6)
    K.scissor(clip)
    for i = 1, n do
      local d = ((i - mv.disp) + n / 2) % n - n / 2
      for pass = 1, (n >= 4 and 2 or 1) do
        local dd = d
        if pass == 2 then dd = d < 0 and d + n or d - n end
        local a = abs(dd)
        local k = a < 1 and 1 - a or 0
        local off = rowH * a + (heroH - rowH) * (a < 1 and (a - a * a / 2) or 0.5)
        local rh = rowH + (heroH - rowH) * k
        local ry = cy + (dd < 0 and -off or off) - rh / 2
        if ry + rh > y + 1 and ry < y + h - 1 then D.row(i, x, ry, w, rh, k, a, small, big, clip) end
      end
    end
    -- (its ends in shade: the rows come out of the dark)
    if not K.retro() then
      local eh = min(8, h * 0.12)
      K.grad(K.R(clip[1], clip[2], clip[3], eh), 0, RK.gunmetal, SHADE0)
      K.grad(K.R(clip[1], clip[2] + clip[4] - eh, clip[3], eh), 0, SHADE0, RK.gunmetal)
    end
    K.scissor(st.clip)
    Ck.brackets(b, 2.6, RK.crimson, 0.55)
  end
  -- the row of six buttons (upright, small): a host's face on each in the game's colour, its number under it; the
  -- chosen one raised and lit, a frame gliding to it (round the ends)
  function D.strip(b)
    local n = #games
    local x, y, w, h = b[1], b[2], b[3], b[4]
    mark("games", x, y, w, h)
    local z = mv.z
    Ck.chamfer(b, 2.4, RK.gunmetal, 0.92, RK.slate, 0.9)
    if n == 0 then return end
    local gap = 1.4
    local tw = (w - 3.6 - gap * (n - 1)) / n
    local numH = h >= 17 and lineOf(2.9 * z) or 0
    local fs = faceFit(max(4, min(tw - 2.2, h - 4.6 - numH)))
    local th = h - 3
    for i = 1, n do
      local id = games[i]
      local col = TILE[id] or RK.crimson
      local d = ((i - mv.disp) + n / 2) % n - n / 2
      local k = max(0, 1 - abs(d))
      local tx = x + 1.8 + (i - 1) * (tw + gap)
      local tile = K.R(tx, y + 1.5, tw, th)
      if k > 0.02 then Ck.glow(tx + tw / 2, y + h / 2, tw * 0.9, h * 0.8, col, 0.3 * k) end
      Ck.chamfer(tile, 1.6, RK.obsidian, 0.9, col, 0.45)
      K.col(col, 0.1 + 0.22 * k)
      rect(tx + 0.3, y + 1.8, tw - 0.6, th - 0.6, 0.6)
      local fy = y + 1.5 + (th - numH - fs) / 2 + 0.2 - k * 0.6
      D.face(id, tx + (tw - fs) / 2, fy, fs, 0.8 + 0.2 * k, false)
      if numH > 0 then
        K.bold(numText(i), tx, inLine(y + 1.5 + th - numH - 0.3, 2.9 * z), 2.9 * z, k > 0.5 and RK.white or RK.ash, "center", tw)
      end
      K.addHit(tile, "win", HIT + i)
    end
    -- (the frame: where the drum is; going round an end it leaves one side and comes in at the other)
    for pass = 1, (mv.disp > n and 2 or 1) do
      local pos = pass == 1 and mv.disp or mv.disp - n
      local fx = x + 1.8 + (pos - 1) * (tw + gap)
      if fx + tw > x and fx < x + w then
        local id = games[st.cursor]
        clipIn(x + 0.4, y, w - 0.8, h)
        Ck.chamfer(K.R(fx - 0.5, y + 1, tw + 1, th + 1), 1.8, nil, 1, RK.white, 0.95)
        Ck.chamfer(K.R(fx, y + 1.5, tw, th), 1.6, nil, 1, TILE[id] or RK.crimson, 1)
        clipOut()
      end
    end
    Ck.brackets(b, 2.6, RK.crimson, 0.55)
  end

  -- ------- the feed

  -- a row's icon, s units square from x, y: a kind's picture on a dark tile rimmed in its colour (a round: its
  -- game's colour, an arrow up or down)
  function D.feedIcon(kind, game, x, y, s, tone)
    local g = G()
    local col = kind == "round" and (TILE[game] or RK.ash) or (KIND_C[kind] or RK.ash)
    local cx, cy = x + s / 2, y + s / 2
    local X, Y, S = K.X(cx), K.Y(cy), s * K.sc
    Ck.chamfer(K.R(x, y, s, s), s * 0.2, RK.obsidian, 1, col, 0.9)
    K.col(col, 0.18)
    rect(x + 0.4, y + 0.4, s - 0.8, s - 0.8, s * 0.1)
    if kind == "round" then
      -- (a chip in the game's colour, won or lost over its corner)
      K.col(col)
      g.circle("fill", X - S * 0.06, Y + S * 0.04, S * 0.27)
      K.col(WHITE, 0.9)
      g.setLineWidth(max(1, S * 0.05))
      g.circle("line", X - S * 0.06, Y + S * 0.04, S * 0.16)
      if tone ~= 0 then
        local up = tone > 0
        local ax, ay = X + S * 0.26, Y - S * 0.2
        K.col(up and RK.green or RK.crimson)
        if up then g.polygon("fill", ax, ay - S * 0.16, ax + S * 0.15, ay + S * 0.1, ax - S * 0.15, ay + S * 0.1)
        else g.polygon("fill", ax, ay + S * 0.16, ax + S * 0.15, ay - S * 0.1, ax - S * 0.15, ay - S * 0.1) end
      end
    elseif kind == "buy" or kind == "cash" then
      -- (a note and a chip: the note first for a buy, the chip first for a cash-out)
      local buy = kind == "buy"
      K.col(buy and RK.green or RK.ash, buy and 0.9 or 0.6)
      g.rectangle("fill", X - S * 0.32, Y - S * 0.2, S * 0.4, S * 0.26, S * 0.04, S * 0.04)
      K.col(RK.obsidian, 0.6)
      g.circle("fill", X - S * 0.12, Y - S * 0.07, S * 0.07)
      Ck.chipMark(cx + s * 0.02, cy - s * 0.12, s * 0.42, buy and 1 or 0.7)
      K.col(col)
      g.setLineWidth(max(1, S * 0.07))
      local d = buy and 1 or -1
      g.line(X - d * S * 0.2, Y + S * 0.3, X + d * S * 0.2, Y + S * 0.3)
      g.polygon("fill", X + d * S * 0.3, Y + S * 0.3, X + d * S * 0.14, Y + S * 0.2, X + d * S * 0.14, Y + S * 0.4)
    elseif kind == "dojo" then
      -- (the Dojo's: a red glove, its white cuff)
      K.col(WHITE, 0.9)
      g.rectangle("fill", X - S * 0.2, Y + S * 0.1, S * 0.3, S * 0.18)
      K.col(col)
      g.ellipse("fill", X + S * 0.02, Y - S * 0.06, S * 0.26, S * 0.22)
      g.ellipse("fill", X - S * 0.2, Y - S * 0.02, S * 0.1, S * 0.13)
    elseif kind == "gift" then
      -- (Meowth's: a chip, a sparkle over it)
      Ck.chipMark(cx - s * 0.04, cy + s * 0.04, s * 0.5, 1)
      K.sparkle(cx + s * 0.26, cy - s * 0.24, s * 0.16, GOLDHI, 0.9)
    elseif kind == "prize" then
      ticket(cx - s * 0.3, cy - s * 0.18, s * 0.4)
      K.sparkle(cx + s * 0.26, cy - s * 0.24, s * 0.16, GOLDHI, 0.9)
    elseif kind == "trade" then
      -- (a gem)
      K.col(col)
      g.polygon("fill", X, Y - S * 0.3, X + S * 0.28, Y - S * 0.06, X, Y + S * 0.32, X - S * 0.28, Y - S * 0.06)
      K.col(WHITE, 0.45)
      g.polygon("fill", X, Y - S * 0.3, X + S * 0.28, Y - S * 0.06, X - S * 0.28, Y - S * 0.06)
    else
      -- (a Poké Ball: held, bought back -- an arrow home --, sold on -- grey)
      local gone = kind == "forfeit"
      K.col(C.cardFace, gone and 0.5 or 1)
      g.circle("fill", X, Y, S * 0.28)
      K.col(gone and RK.ash or C.red)
      g.arc("fill", "pie", X, Y, S * 0.28, pi, 2 * pi, 10)
      K.col(INK)
      g.rectangle("fill", X - S * 0.28, Y - S * 0.035, S * 0.56, S * 0.07)
      g.circle("fill", X, Y, S * 0.1)
      K.col(C.cardFace)
      g.circle("fill", X, Y, S * 0.05)
      if kind == "pawn" then
        K.col(AMBER)
        g.rectangle("fill", X + S * 0.14, Y + S * 0.14, S * 0.22, S * 0.16, S * 0.03, S * 0.03)
      end
    end
  end
  -- a row's amount, its right end at `right` -> its width
  function D.amount(i, right, y, fs)
    local chips, tk, yen = feed.chips[i], feed.tickets[i], feed.yen[i]
    if chips ~= 0 then
      local c = chips > 0 and RK.green or RK.crimson
      local mw = Ck.money(abs(chips), right, y, fs, c, "right")
      local sign = chips > 0 and "+" or "-"
      local sw = K.width(sign, fs)
      K.text(sign, right - mw - sw - 0.4, y, fs, c)
      return mw + sw + 0.4
    elseif tk ~= 0 then
      local tt = numText(abs(tk))
      local tw = K.width(tt, fs)
      K.text(tt, right - tw, y, fs, C.gold)
      ticket(right - tw - fs * 1.5, y + fs * 0.22, fs * 0.76)
      return tw + fs * 1.6
    elseif yen ~= 0 and env.amount then
      return Ck.cash(abs(yen), right, y, fs, RK.ash, "right")
    end
    return 0
  end
  -- a row: its icon; what it was, how long ago; won or lost (the kind), the tickets a long shot paid, the amount
  function D.feedRow(i, x, ry, w, rh)
    local z = mv.z
    local s = min(rh - 1.8, 7.6 * z)
    D.feedIcon(feed.kind[i], feed.game[i], x + 2.2, ry + (rh - s) / 2, s, feed.tone[i])
    local tx = x + 2.2 + s + 2
    local right = x + w - 2.4
    local l1, l2, la = 3.2 * z, 2.5 * z, 3.3 * z
    local top = ry + (rh - lineOf(l1) - lineOf(la) - 0.1) / 2
    local y1 = inLine(top, l1)
    local ago = feed.ago[i]
    local agoW = ago and K.width(ago, l2) or 0
    if agoW > 0 and agoW < (right - tx) * 0.5 then K.text(ago, right - agoW, y1 + onBase(l1, l2), l2, RK.ash)
    else agoW = 0 end
    -- (a long name a little smaller before it's cut short)
    local room = right - agoW - (agoW > 0 and 1.6 or 0) - tx
    local ts = l1
    while ts > 2.8 * z and K.width(feed.title[i], ts) > room do ts = ts - 0.15 end
    K.bold(cut(i, feed.title[i], ts, room), tx, y1 + onBase(l1, ts), ts, RK.white)
    local tone = feed.tone[i]
    local tag = feed.tag[i]
    local y2 = inLine(top + lineOf(l1) + 0.1, la)
    K.bold(tag, tx, y2 + onBase(la, l2), l2, tone > 0 and RK.green or (tone < 0 and K.light(RK.crimson, 0.25) or RK.amber))
    local aw = D.amount(i, right, y2, la)
    if feed.kind[i] == "round" and feed.tickets[i] > 0 then
      local tt = plusText(feed.tickets[i])
      local tw = K.width(tt, l2)
      local ex = right - aw - 2.2 - tw
      if ex - l2 * 1.5 > tx + K.width(tag, l2) + 1.5 then
        K.text(tt, ex, y2 + onBase(la, l2), l2, C.gold)
        ticket(ex - l2 * 1.5, y2 + onBase(la, l2) + l2 * 0.2, l2 * 0.78)
      end
    end
  end
  -- the feed: its title, LEDGER, the rows there's room for
  function D.feed(b)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    mark("feed", x, y, w, h)
    local z = mv.z
    Ck.chamfer(b, 2.4, RK.gunmetal, 0.92, RK.slate, 0.9)
    local cap = T("casino.feed.title")
    local view = T("casino.feed.view")
    local fs = 2.9 * z
    local vw = K.width(view, fs) + 4
    -- (K.fit stops at a floor: a title that still doesn't fit beside the link gives way to it)
    local room = w - vw - 8
    if K.boldWidth(cap, fs) <= room - 1 then K.bold(cap, x + 3, inLine(y + 2.2, fs), fs, RK.ash) end
    K.bold(view, x + w - vw - 3, inLine(y + 2.2, fs), fs, RK.amber)
    K.chevron(x + w - 3.6, y + 2.2 + lineOf(fs) * 0.5, 1.4 * z, RK.amber, 1)
    local headH = 3 + lineOf(fs) + 1.2
    -- (the whole feed is a way to the Ledger, its link first)
    K.addHit(b, "win", LEDGER)
    K.col(RK.slate)
    rect(x + 2, y + headH - 0.3, w - 4, 0.3)
    local ly, lh = y + headH + 0.6, h - headH - 2
    if feed.n == 0 then
      -- (nothing yet: an empty tray, and where to start)
      local e1, e2 = T("casino.feed.empty"), T("casino.feed.emptyHint")
      local my = ly + lh / 2
      if lh >= 30 then
        local s = min(10, lh * 0.24)
        Ck.chamfer(K.R(x + w / 2 - s / 2, my - s - 5, s, s), s * 0.2, RK.obsidian, 1, RK.slate, 1)
        Ck.chipMark(x + w / 2 - s * 0.3, my - s - 5 + s * 0.14, s * 0.6, 0.45)
      end
      K.bold(e1, x + 2, inLine(my - 3, 3.3 * z), K.fit(e1, 3.3 * z, w - 4), RK.white, "center", w - 4)
      K.text(e2, x + 4, inLine(my - 3 + lineOf(3.3 * z) + 0.8, 2.9 * z), 2.9 * z, RK.ash, "center", w - 8)
      return
    end
    local rowH = grown(9.6 * z)
    local rows = max(1, min(feed.n, floor(lh / rowH + 0.08)))
    local rh = min(grown(11.5 * z), lh / rows)
    for i = 1, rows do
      local ry = ly + (i - 1) * rh
      if i > 1 then
        K.col(RK.slate, 0.55)
        rect(x + 3, ry, w - 6, 0.25)
      end
      D.feedRow(i, x, ry, w, rh)
    end
  end
  -- the feed on one line (no room for the rows): the newest entry, LEDGER
  function D.feedLine(b)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    mark("feed", x, y, w, h)
    local z = mv.z
    Ck.chamfer(b, 1.8, RK.gunmetal, 0.92, RK.slate, 0.9)
    local view = T("casino.feed.view")
    local fs = 2.8 * z
    local vw = K.width(view, fs) + 4
    K.bold(view, x + w - vw - 2.4, y + (h - fs * 1.2) / 2, fs, RK.amber)
    K.chevron(x + w - 3, y + h / 2, 1.4 * z, RK.amber, 1)
    K.addHit(b, "win", LEDGER)
    local right = x + w - vw - 5
    local tx = x + 2.6
    if feed.n == 0 then
      K.text(cut(45, T("casino.feed.empty"), fs, right - tx), tx, y + (h - fs * 1.2) / 2, fs, RK.ash)
      return
    end
    local s = h - 2.2
    D.feedIcon(feed.kind[1], feed.game[1], x + 1.6, y + 1.1, s, feed.tone[1])
    tx = x + 1.6 + s + 1.8
    local aw = D.amount(1, right, y + (h - 3.2 * z * 1.2) / 2, 3.2 * z)
    K.bold(cut(46, feed.title[1], 3.1 * z, right - aw - 2 - tx), tx, y + (h - 3.1 * z * 1.2) / 2, 3.1 * z, RK.white)
  end

  -- ------- the prize drop: the prize on a plinth under a light, its name, its cost, when the limited ones change
  function D.drop(b, clock)
    local p = drop.p
    if not p then return end
    local g = G()
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local z = mv.z
    Ck.chamfer(b, 2.4, RK.obsidian, 0.95, RK.amber, 0.8)
    -- (its title; LIMITED on a ribbon when it's one of the day's)
    local word = T("casino.drop")
    local fs = 2.9 * z
    K.bold(word, x + 3, inLine(y + 2, fs), fs, RK.amber)
    local headH = 2 + lineOf(fs) + 0.8
    if drop.limited then
      local lim = T("casino.drop.limited")
      local lw = Ck.labelW(lim, 4.2 * z, 2.5 * z)
      if x + 3 + K.width(word, fs) + 3 + lw <= x + w - 2 then
        Ck.label(lim, x + w - lw - 2, y + 1.7, 4.2 * z, K.light(RK.crimson, 0.2), K.dark(RK.crimson, 0.3), 2.5 * z)
      end
    end
    -- the alcove: a light from above, the plinth, the prize turning a little on it
    local clockH = (drop.limited and drop.text ~= "") and lineOf(2.7 * z) + 1.8 or 0
    local ah = h - headH - 1.6 - clockH
    local aw = min(w * 0.36, ah * 1.15, 22)
    local ax, ay = x + 2.6, y + headH
    local ps = min(aw - 2, ah * 0.74)
    local pcx = ax + aw / 2
    local plinth = ay + ah - max(2, ah * 0.16)
    K.col(RK.gunmetal)
    rect(ax, ay, aw, ah, 1)
    if not K.retro() then
      K.col(AMBER, 0.1)
      g.polygon("fill", K.X(pcx - aw * 0.12), K.Y(ay), K.X(pcx + aw * 0.12), K.Y(ay), K.X(pcx + aw * 0.44), K.Y(plinth), K.X(pcx - aw * 0.44), K.Y(plinth))
    end
    Ck.glow(pcx, plinth - ps * 0.45, ps * 0.8, ps * 0.7, RK.amber, 0.3 + 0.06 * sin(clock * 2))
    K.col(GOLDLO)
    rect(pcx - aw * 0.36, plinth, aw * 0.72, ay + ah - plinth, 0.4)
    K.col(GOLD)
    rect(pcx - aw * 0.42, plinth, aw * 0.84, max(0.5, (ay + ah - plinth) * 0.34), 0.3)
    local bob = sin(clock * 1.6) * 0.5
    if p.kind == "mon" then
      if env.monIcon then pcall(env.monIcon, p.id, pcx - ps / 2, plinth - ps + bob - 0.4, ps, floor(clock * 3) % 2, 1, 1, 1, 1) end
    elseif env.itemIcon then pcall(env.itemIcon, p.id, pcx - ps * 0.4, plinth - ps * 0.86 + bob, ps * 0.8, 1) end
    K.rescissor()
    K.sparkle(pcx + ps * 0.42, plinth - ps * 0.8, 1.6 + sin(clock * 5) * 0.7, GOLDHI, 0.9)
    K.sparkle(pcx - ps * 0.46, plinth - ps * 0.34, 1.1 + cos(clock * 4) * 0.5, WHITE, 0.7)
    K.ring(K.R(ax, ay, aw, ah), 1, RK.amber, 0.45, 0.3)
    -- its name (two lines when it's long), the tickets it costs
    local tx = ax + aw + 2.6
    local room = x + w - 2.6 - tx
    local nm = p.name or "?"
    local ns = 3.5 * z
    local costH = lineOf(3.5 * z) + 0.8
    if K.width(nm, ns) > room * 1.7 then ns = 3.2 * z end
    local lines = linesOf(nm, ns, room - 0.5)
    local cy
    if lines * lineOf(ns) + costH <= ah + 0.5 then
      -- (as its words break)
      local ty = ay + max(0, (ah - lines * lineOf(ns) - costH) / 2)
      if lines == 1 then K.bold(nm, tx, inLine(ty, ns), ns, RK.white) else K.bold(nm, tx, inLine(ty, ns), ns, RK.white, "left", room + 0.5) end
      cy = ty + lines * lineOf(ns) + 0.8
    else
      -- (no room for them all: two, the second cut short)
      ns = min(K.fit(nm, 3.6 * z, room), 3.3 * z)
      local l1, l2 = dropLines(nm, ns, room)
      local n2 = l2 ~= "" and 2 or 1
      local step = K.lineH(ns) * 1.16
      -- (nor for two: the name on one, cut)
      if n2 == 2 and step * 2 + costH > ah + 0.5 then n2, l1 = 1, cut(48, nm, ns, room) end
      local ty = ay + max(0, (ah - n2 * step - costH) / 2)
      K.bold(l1, tx, inLine(ty, ns), ns, RK.white)
      if n2 == 2 then K.bold(l2, tx, inLine(ty + step, ns), ns, RK.white) end
      cy = ty + n2 * step + 0.8
    end
    cy = inLine(cy, 3.5 * z)
    ticket(tx, cy + 3.5 * z * 0.24, 3.5 * z * 0.8)
    K.bold(numText(p.cost or 0), tx + 3.5 * z * 1.5, cy, 3.5 * z, C.gold)
    -- (when the limited ones change: a clock's dot, the words)
    if clockH > 0 then
      local cs = 2.7 * z
      local wy = y + h - clockH - 0.4
      K.col(RK.slate)
      rect(x + 2.6, wy - 0.2, w - 5.2, 0.25)
      local text = cut(47, drop.text, cs, w - 10)
      K.col(RK.amber, 0.6 + 0.4 * K.pulse())
      g.circle("fill", K.X(x + 4), K.Y(wy + 0.6 + lineOf(cs) * 0.5), 0.8 * K.sc)
      K.text(text, x + 6, inLine(wy + 0.6, cs), cs, RK.ash)
    end
    Ck.brackets(b, 2.4, RK.amber, 0.5)
    K.addHit(b, "win", PRIZES)
  end

  -- ------- the foot: Meowth's ticker, the two places

  -- a place's door: its keeper's face in a window (the Cage's behind bars, the Vault's in a bolted door), its name,
  -- and under it (where there's the height) what it's for
  function D.place(b, vault, sub, slot)
    local g = G()
    local x, y, w, h = b[1], b[2], b[3], b[4]
    mark(vault and "vault" or "cage", x, y, w, h)
    local z = mv.z
    local s = faceFit(max(4, h - 2.4))
    if vault then
      Ck.glow(x + w / 2, y + h / 2, w * 0.6, h, RK.amber, 0.16)
      Ck.chamfer(b, 1.8, RK.amber, 0.96, K.light(RK.amber, 0.4), 0.95)
      K.slash(b, 0.12, 0.5)
    else
      Ck.chamfer(b, 1.8, RK.gunmetal, 0.96, RK.crimson, 1)
    end
    local fx, fy = x + 1.6, y + (h - s) / 2
    if w - s - 4 < 12 then fx = x + (w - s) / 2 end
    K.col(RK.obsidian)
    rect(fx - 0.6, fy - 0.6, s + 1.2, s + 1.2, vault and 1.2 or 0.4)
    local ok = Ck.portrait(vault and "gholdengo_f" or "persian_f", vault and "Happy" or "Normal", fx, fy, s, 1)
    if not ok then
      K.col(vault and GOLD or RK.slate)
      rect(fx, fy, s, s, 0.6)
    end
    if vault then
      -- (the door: a steel rim, a bolt at each corner)
      K.ring(K.R(fx - 0.6, fy - 0.6, s + 1.2, s + 1.2), 1.2, K.dark(RK.amber, 0.55), 1, 0.7)
      K.col(GOLDHI)
      for k = 0, 3 do
        g.circle("fill", K.X(fx - 0.1 + (k % 2) * (s + 0.2)), K.Y(fy - 0.1 + floor(k / 2) * (s + 0.2)), 0.5 * K.sc)
      end
    else
      -- (the cage: bars down its window, a counter along its foot)
      K.col(RK.ash, 0.85)
      rect(fx + s * 0.2 - 0.25, fy, 0.5, s)
      rect(fx + s * 0.8 - 0.25, fy, 0.5, s)
      K.col(WHITE, 0.25)
      rect(fx + s * 0.2 - 0.25, fy, 0.18, s)
      rect(fx + s * 0.8 - 0.25, fy, 0.18, s)
      K.ring(K.R(fx - 0.6, fy - 0.6, s + 1.2, s + 1.2), 0.4, RK.slate, 1, 0.5)
      K.col(RK.amber)
      rect(fx - 0.6, fy + s - 0.3, s + 1.2, 0.9)
    end
    local tx = fx + s + 2.4
    local room = x + w - 2 - tx
    if room >= 12 then
      local word = T(vault and "casino.game.prizes" or "casino.game.cage")
      local ink = vault and RK.obsidian or RK.white
      local ws = K.fit(word, 3.7 * z, room)
      local two = sub and h >= lineOf(3.7 * z) + lineOf(2.7 * z) + 1.6
      local ty = y + (h - lineOf(ws) - (two and lineOf(2.7 * z) + 0.3 or 0)) / 2
      K.bold(word, tx, inLine(ty, ws), ws, ink)
      if two then
        K.text(cut(slot, sub, 2.7 * z, room), tx, inLine(ty + lineOf(ws) + 0.3, 2.7 * z), 2.7 * z, vault and K.dark(RK.amber, 0.72) or RK.ash)
      end
    end
    K.addHit(b, "win", vault and PRIZES or CAGE)
  end
  -- Meowth in his box calling the band the news runs along
  function D.ticker(x, y, w, h, clock)
    local z = mv.z
    local bw = min(13, h * 1.25)
    mark("meowth", x, y, bw, h)
    Ck.chamfer(K.R(x, y, bw, h), 1.8, RK.obsidian, 0.95, RK.crimson, 0.85)
    local foot = y + h - 0.9
    local px = max(1, floor((h - 1.4) / Ck.spriteH("52") * K.sc)) / K.sc
    local cx = x + bw / 2
    local since = (K.t or 0) - mv.hopAt
    local ok
    clipIn(x, y - h, bw, h * 2)
    if st.tourOut then
      ok = true
    elseif since >= 0 and since < Ck.animLen("52", "Hop") then ok = Ck.spriteOnce("52", "Hop", since, cx, foot, px, false)
    else ok = Ck.sprite("52", "Idle", clock, cx, foot, px, false) end
    clipOut()
    if not ok then monFallback(52, cx, foot + 1, h) end
    K.addHit(K.R(x, y, bw, h), "win", L.MEOWTH)
    local b = K.R(x + bw + 1.6, y, w - bw - 1.6, h)
    if b[3] < 8 then return end
    Ck.chamfer(b, 1.8, RK.obsidian, 0.9, RK.slate, 0.9)
    local fs = 3.6 * z
    if not news.measured then
      news.total = 0
      for i = 1, news.n do
        local tw = K.width(news.text[i], fs) + (news.amount[i] and Ck.moneyW(news.amount[i], fs) + 2.5 or 0) + 16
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
      local ty = y + (h - fs * 1.2) / 2
      for pass = 0, passes do
        local ix = inner[1] - off + pass * news.total
        for i = 1, news.n do
          local tw = news.w[i]
          if ix + tw > inner[1] and ix < inner[1] + inner[3] then
            K.col(RK.crimson)
            rect(ix + 2.2, y + h / 2 - 0.7, 1.4, 1.4)
            K.text(news.text[i], ix + 8, ty, fs, RK.amber)
            if news.amount[i] then Ck.money(news.amount[i], ix + 8 + K.width(news.text[i], fs) + 2.5, ty, fs, RK.white) end
          end
          ix = ix + tw
        end
      end
      K.scissor(st.clip)
    end
  end
  -- (the drop told on the Vault's tile, where the drop itself has no room)
  local function vaultSub()
    local p = drop.p
    if not p then return T("casino.place.vault") end
    return p.name or T("casino.place.vault")
  end

  -- ------- the shapes

  function D.centre(x, y, w, h, clock, id, line)
    local hh = D.hostH(w)
    local lh = line and grown(8.6 * mv.z) or 0
    local monH = h - hh - GAP - (lh > 0 and lh + GAP or 0)
    D.monitor(K.R(x, y, w, monH), clock, id)
    D.host(K.R(x, y + monH + GAP - 0.4, w, hh + 0.4), id, clock)
    if lh > 0 then D.feedLine(K.R(x, y + h - lh, w, lh)) end
  end

  function L.draw(x, y, w, h, clock, portrait)
    local dt = mv.lastT and max(0, min(0.1, clock - mv.lastT)) or 0
    mv.lastT = clock
    geo.f = geo.f + 1
    local n = #games
    if st.cursor > n then st.cursor = max(1, n) end
    local id = games[st.cursor]
    if not id then return end
    -- (a small screen's units are few pixels: its words a step bigger)
    local sc = K.sc or 4
    mv.z = sc < 2.8 and 1.24 or (sc < 3.7 and 1.14 or 1)
    tune(id, clock)
    glide(dt, n)
    if mv.greetAt and now() >= mv.greetAt then greetNow(id) end
    tick()
    local since = clock - st.openedAt
    local upright = portrait or h > w * 1.15
    local foot = h > 70 and w > 100
    local e = K.stagger(since, 0, 0.05, 0.3)
    K.themeHold(true)
    K.rise(e, 6)
    if upright then
      -- the two places as tiles over the ticker
      local mh = h
      if foot then
        local tile = K.tap(faceFit(13.4) + 3)
        local tk = K.tap(grown(8.6 * mv.z))
        mh = h - tile - tk - GAP * 2
        local half = (w - GAP) / 2
        D.place(K.R(x, y + mh + GAP, half, tile), false, T("casino.place.cage"), 30)
        D.place(K.R(x + half + GAP, y + mh + GAP, half, tile), true, (w >= 140 and mh >= 150) and T("casino.place.vault") or vaultSub(), 31)
        D.ticker(x, y + h - tk, w, tk, clock)
      end
      if w >= 140 and mh >= 150 then
        -- tall: the monitor and the host's row over the drum and the feed
        local hh = D.hostH(w)
        local monH = max(40, min(mh * 0.4, w * 0.5))
        D.monitor(K.R(x, y, w, monH), clock, id)
        D.host(K.R(x, y + monH + GAP - 0.4, w, hh + 0.4), id, clock)
        local ly = y + monH + hh + GAP * 2
        local lh = mh - monH - hh - GAP * 2
        local dw = floor(w * 0.5)
        D.drum(K.R(x, ly, dw, lh))
        local rw = w - dw - GAP
        local dh = (drop.p and lh >= 60) and max(26, min(34, lh * 0.42)) or 0
        D.feed(K.R(x + dw + GAP, ly, rw, lh - (dh > 0 and dh + GAP or 0)))
        if dh > 0 then D.drop(K.R(x + dw + GAP, ly + lh - dh, rw, dh), clock) end
      elseif K.tall() and mh >= 170 then
        -- a phone: the monitor, the host's row, the drum across it (every game by its name, a thumb's row each)
        local hh = D.hostH(w)
        local drumH = min(112, (mh - hh - GAP * 2) * 0.56)
        local monH = mh - hh - drumH - GAP * 2
        D.monitor(K.R(x, y, w, monH), clock, id)
        D.host(K.R(x, y + monH + GAP - 0.4, w, hh + 0.4), id, clock)
        D.drum(K.R(x, y + mh - drumH, w, drumH))
      else
        -- small: the monitor, the host's row, the six buttons
        local hh = D.hostH(w)
        local sh = max(14, min(24, mh * 0.2))
        local monH = max(20, mh - hh - sh - GAP * 2)
        D.monitor(K.R(x, y, w, monH), clock, id)
        D.host(K.R(x, y + monH + GAP - 0.4, w, hh + 0.4), id, clock)
        D.strip(K.R(x, y + mh - sh, w, sh))
      end
    else
      local fh = faceFit(9.9) + 2.6
      local mh = foot and h - fh - GAP or h
      if w >= 190 then
        -- wide: the drum, the monitor over the host's row, the feed over the drop
        local dw = max(46, min(64, floor(w * 0.25)))
        local fw = max(46, min(62, floor(w * 0.255)))
        local cw = w - dw - fw - GAP * 2
        D.drum(K.R(x, y, dw, mh))
        D.centre(x + dw + GAP, y, cw, mh, clock, id, false)
        local rx = x + dw + cw + GAP * 2
        local dh = (drop.p and mh >= 62) and max(26, min(36, mh * 0.42)) or 0
        D.feed(K.R(rx, y, fw, mh - (dh > 0 and dh + GAP or 0)))
        if dh > 0 then D.drop(K.R(rx, y + mh - dh, fw, dh), clock) end
      else
        -- the Kanto Gear panel: the drum (the drop under it) beside the monitor, the feed on a line
        local dw = max(40, min(56, floor(w * 0.34)))
        local dh = (drop.p and mh >= 86) and max(28, min(34, mh * 0.36)) or 0
        D.drum(K.R(x, y, dw, mh - (dh > 0 and dh + GAP or 0)))
        if dh > 0 then D.drop(K.R(x, y + mh - dh, dw, dh), clock) end
        D.centre(x + dw + GAP, y, w - dw - GAP, mh, clock, id, mh >= 80)
      end
      if foot then
        -- (Meowth's ticker, then the two places)
        local fy = y + h - fh
        local z = mv.z
        local b1 = min(w * 0.24, K.width(T("casino.game.cage"), 3.7 * z) + fh + 5)
        local b2 = min(w * 0.27, K.width(T("casino.game.prizes"), 3.7 * z) + fh + 5)
        D.ticker(x, fy, w - b1 - b2 - GAP * 2, fh, clock)
        D.place(K.R(x + w - b1 - b2 - GAP, fy, b1, fh), false, false, 30)
        D.place(K.R(x + w - b2, fy, b2, fh), true, false, 31)
      end
    end
    K.settle(e)
    K.themeHold(false)
  end

  L._test = { mv = mv, hosts = hosts, greet = greet, feed = feed, drop = drop, greetNow = greetNow }
  L.refresh()
  return L
end
