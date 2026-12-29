-- The Prize Vault: Team Rocket's hoard, where Rocket Tickets buy prizes (the list and the trade are src/slots.lua's:
-- Sl.prizes / Sl.redeem / Sl.refresh; the limited ones change at local midnight). Its keeper is Gholdengo.
--
-- The show: a vault.
--   The wall    steel, a grid of safe-deposit alcoves: a prize lit in each over its price on a brass plate (dark
--               steel while the tickets don't reach it). The limited ones stand apart in crimson velvet behind amber
--               brackets and hazard trim, the time they have left on a crimson tab over the wall; one already
--               claimed is dimmed, a green tick on its plate. Over it the Rocket Tickets held, on a counter of
--               turning digits. The chosen alcove in a gold frame that glides; more rows than it shows: a brass
--               slider, a tab on its foot.
--   The mouth   a round brass collar in a wall of deposit drawers, its heavy door shut as the screen opens -- the
--               hand wheel turns, then it swings open on its hinges (its bolt work showing) --, gold light out of it
--               over the floor; in it the chosen prize on a velvet cushion under a glass bell, in its rarity's light
--               (rays behind the best), bars and coins on shelves behind.
--   The keeper  Gholdengo (the host kit, src/apps/casino_host.lua: env.casinoHs) on his pile of coins by the door:
--               a hello with a hop as the door swings, a remark on the prize the pad rests on by its kind -- an
--               item, a Pokémon, a limited one, one the tickets don't reach, one already claimed --, delight for one
--               redeemed (a hop, coins), a shake of the head for one that can't be. His line in the kit's panel:
--               between him and the mouth where the scene is wide (upright bodies), else along the floor under the
--               prize -- never over the prize's picture at the usual text size, never over anything pressed.
--   The card    the chosen prize's name, rarity, level, the limited ones' tab and time left, its words; at its foot
--               the tickets towards it and Redeem (gold; steel with how many are missing while they don't reach,
--               still pressed: the keeper and a plate say why).
--   Redeeming   the bell lifts, the prize rises into a flare of light, coins fly, the counter turns down (what was
--               spent rising off it), and a green plate on the card says where it went: the Bag, the party, the PC.
--               One that can't be: the button shakes, the bell rattles, a crimson plate says why (tickets missing,
--               no room, already claimed). None of it waits: a press during it acts at once.
--   The Dojo  a glove on a plate at the wall head's right end: Hitmonchan's Dojo next door (src/apps/casino_dojo.lua),
--             B there comes back here
--   buttons  the pad along the wall (L / R a page of it), A redeem, SELECT the Dojo, B back (to where the Vault was
--            opened from)
--   touch    a prize (chosen: never redeemed from the wall), Redeem, Gholdengo, the Dojo; the wheel or a drag scrolls
--            the wall
--
--   window(ctx, env) -> win (hosted by src/apps/casino.lua; env.slots is the model, env.casinoHs the host kit)
--   win.state: cursor, top, cols, rows (the wall), event / say (the keeper's last line: its moment, its words), mood
--   ("hop" | "shake"), note / noteTone / noteIcon (the card's plate), redeemId ; win._test: mv (the motion), L, host
-- Hit args 5000..5902 (5000 + a prize's place, 5900 Redeem, 5901 the keeper, 5902 the Dojo). Every sound it plays is queued as it
-- opens (env.prewarm). Nothing in a draw makes a table, a closure or a string: words are made when they change (a
-- line said, a plate, the minute the limited ones change); a line's panel is measured when the line changes.

local floor, max, min, sin, cos, abs, pi, ceil = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi, math.ceil

local SOUNDS = { { 2, { "SE_SELECT", "SE_FAILURE", "SE_VEND" } }, { 3, { "SE_SHINY" } } }
-- hit args
local CELL, REDEEM, CLERK, DOJO = 5000, 5900, 5901, 5902   -- CELL + the prize's place in the list ; CLERK: the keeper
-- the prizes' rarity, by what they cost: its colour, a deep one of it
local RARITY = {
  { upto = 12, key = "slots.rarity1", c = { 132, 182, 222 }, deep = { 40, 66, 92 } },
  { upto = 45, key = "slots.rarity2", c = { 84, 160, 255 }, deep = { 20, 54, 128 } },
  { upto = 75, key = "slots.rarity3", c = { 182, 108, 255 }, deep = { 70, 28, 132 } },
  { upto = 99999, key = "slots.rarity4", c = { 255, 204, 64 }, deep = { 140, 88, 8 } },
}
local HINTS = { { "A", "hint.redeem" }, { "+", "hint.choose" }, { "L R", "hint.page" }, { "SELECT", "hint.dojo" },
                { "B", "hint.back" } }
local KEEPER = "gholdengo"
local OPEN = 1.96        -- the door's swing, radians (past edge-on: its inner face shows)
local DOOR_T = 0.95      -- seconds from the screen opening until the door stands open
local NOTE_T = 3.0       -- seconds the card's plate (where it went, why not) stays
local LIVE_T = 1.4       -- seconds a redeem's show holds the head's LIVE
-- the vault's colours (held in every theme)
local V = {
  wall = { 26, 29, 38 }, wallTop = { 52, 58, 74 }, wallFoot = { 24, 27, 36 },
  steelHi = { 112, 122, 142 }, steel = { 70, 78, 96 }, steelLo = { 40, 45, 58 }, steelDk = { 16, 18, 25 },
  rivet = { 146, 156, 176 },
  brassHi = { 255, 230, 150 }, brass = { 224, 170, 66 }, brassLo = { 146, 98, 28 }, brassDk = { 74, 48, 14 },
  ink = { 54, 32, 6 },
  cavTop = { 16, 12, 12 }, cavMid = { 44, 28, 14 }, cavFoot = { 84, 54, 18 }, light = { 255, 200, 92 },
  niche = { 12, 13, 20 }, nicheFoot = { 50, 38, 26 },
  limHi = { 176, 40, 60 }, limLo = { 74, 12, 28 }, velTop = { 30, 6, 14 }, velFoot = { 104, 18, 40 },
  velvet = { 164, 26, 52 }, velvetLo = { 84, 10, 28 },
  floorTop = { 46, 50, 64 }, floorFoot = { 14, 15, 21 },
  okDeep = { 12, 62, 36 }, noDeep = { 88, 12, 26 },
}
local DIG = { [0] = "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }
-- the keeper's pile: coins in a mound (dx -1..1 across it, dy 0 its foot .. 1 its top, a size), made once
local PILE = {}
do
  local seed = 11
  local function r()
    seed = (seed * 48271) % 2147483647
    return seed / 2147483647
  end
  local rows = { 8, 7, 5, 4, 2 }
  for row = 1, #rows do
    local n = rows[row]
    for i = 1, n do
      PILE[#PILE + 1] = { dx = (i - (n + 1) / 2) / 4.4 + (r() - 0.5) * 0.1, dy = (row - 1) / #rows + r() * 0.05,
                          s = 0.82 + r() * 0.3 }
    end
  end
end

local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Sl, T = env.K, env.slots, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  local C, RK = Ck.C, Ck.ROCKET
  local Hs = env.casinoHs
  if not Hs and env.casinoHost then
    Hs = env.casinoHost(env, Ck)
    env.casinoHs = Hs
  end
  local W = { title = "Prize Vault", look = Ck.STAGE.prizes or Ck.STAGE.lobby }
  local function session() return ctx.session or (env.session and env.session()) end
  local function now() return env.now and env.now() or 0 end
  local se = Ck.se
  if env.prewarm then
    for _, group in ipairs(SOUNDS) do pcall(env.prewarm, group[2], group[1]) end
  end
  local function G() return K.graphics() end
  local numText = K.textCache(function(n) return tostring(n) end)
  local minusText = K.textCache(function(n) return "-" .. tostring(n) end)
  local levelText = K.textCache(function(n) return T.f("boxes.level", n) end)
  local needText = K.textCache(function(n) return T.f("prizes.need", n) end)
  local progressText = K.textCache(function(k) return tostring(floor(k / 100000)) .. " / " .. tostring(k % 100000) end)
  -- (words made once: the tabs' capitals, a Pokémon's place)
  local function upper(s) return K.upper and K.upper(s) or tostring(s):upper() end
  local LIMITED, TICKETS, MON_DESC = upper(T("prizes.limited")), upper(T("prizes.tickets")), T("prizes.desc.mon")
  local DOJO_WORD = upper(T("casino.game.dojo"))
  -- (the Dojo next door: there while the Casino has it)
  local function dojoOpen()
    return env.casinoGames and env.casinoGames.dojo ~= nil and ctx.casinoOpen ~= nil
  end
  local function toDojo()
    if not dojoOpen() then return false end
    ctx.casinoOpen("dojo")
    return true
  end
  -- Gholdengo
  local host = Hs and Hs.new({ key = KEEPER, words = "host.prizes", name = "host.name.gholdengo", idle = { 14, 24 } }) or nil

  local st = {
    cursor = 1, top = 0, free = false, cols = 4, rows = 2,
    -- (the keeper: what he last said and its moment, how he moves; a remark waiting for the pad to rest)
    say = nil, event = nil, mood = nil, moodAt = -10, remText = nil, remFace = nil, remAt = 0, remNext = nil,
    remEvent = nil, remSaid = -10, remFor = 0, remOn = false,
    -- (a redeem's show, a refusal's; the card's plate)
    redeemAt = -10, redeemId = nil, spent = 0, denyAt = -10, shinyAt = false,
    note = nil, noteAt = -10, noteTone = "ok", noteIcon = "bag",
    limitAt = 0, limitText = nil, limitKey = nil, level = 10, openedAt = now(), helloAt = false, lineTS = 0, lineSc = 0,
    lineH = 4,
  }
  W.state = st
  -- the motion (numbers only): the highlight gliding along the wall, the wall's scroll easing, when the chosen prize
  -- last changed (its pop on the cushion), the tickets' counter turning
  local mv = { lastT = false, dt = 0, cx = false, cy = false, top = 0, cursor = false, curAt = -10, tix = false,
               bubText = false, bubW = 0, bubRoom = 0, bubFs = 3.3, bubBw = 40, bubBh = 12, cols = 0, rows = 0 }
  -- the layout, filled each frame (numbers): the wall's cells, the prize's and the keeper's places (for the coins)
  local L = { ch = 24, px = 0, py = 0, kx = 0, ky = 0, drawn = false }

  -- (the tests' way in)
  W._test = { mv = mv, L = L, host = host }

  local function prizes() return Sl.prizes() end
  local function rarityOf(p)
    for _, r in ipairs(RARITY) do if p.cost <= r.upto then return r end end
    return RARITY[#RARITY]
  end

  -- what Gholdengo says (from actions only: the words are made here, never in a draw), and how he moves
  local function say(event, face, prio, arg, wait)
    st.event = event
    if not host then return end
    local text = Hs.pick(host, event, arg)
    if not text then return end
    st.say = text
    st.remText, st.remOn = nil, false
    if wait then Hs.later(host, text, face, prio, now() + wait) else Hs.show(host, text, face, prio) end
  end
  local function move(mood, anim)
    st.mood, st.moodAt = mood, now()
    if host and anim then Hs.act(host, anim, true) end
  end
  -- (a remark on the prize the pad rests on, by its kind: made now, said once the pad has stood still a moment;
  -- never the same kind twice running within a few seconds, so a walk along the wall isn't a speech)
  local function remark(p)
    if not host then return end
    local have = Sl.tickets()
    local event, face, arg
    if p.claimed then
      event, face = "claimed", "Happy"
    elseif p.cost > have and st.remEvent ~= "far" then
      event, face, arg = "far", "Worried", numText(p.cost - have)
    elseif p.limited then
      event, face, arg = "limited", "Determined", p.name
    elseif p.kind == "mon" then
      event, face, arg = "mon", "Inspired", p.name
    else
      event, face, arg = "item", "Normal", p.name
    end
    local t = now()
    if event == st.remEvent and t - st.remSaid < 6 then
      st.remText = nil
      return
    end
    st.remText, st.remFace, st.remAt, st.remNext, st.remFor = Hs.pick(host, event, arg), face, t + 0.55, event, st.cursor
  end
  -- (the card's plate: where a prize went, why one can't be had)
  local function note(text, tone, icon)
    st.note, st.noteAt, st.noteTone, st.noteIcon = text, now(), tone, icon
  end

  -- (the limited ones: made again when the day turns, looked at once a second; the time to the next change, its
  -- words made when the minute changes; a Pokémon prize's level)
  local function limitTick(force)
    local t = now()
    if not force and t < st.limitAt then return end
    st.limitAt = t + 1
    st.level = Sl.level and Sl.level(session()) or st.level
    if not Sl.refresh then return end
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
    se("ui.move")
    -- (his remark on the prize just left: put away)
    if host and st.remOn and st.remOn ~= i then
      st.remOn = false
      Hs.quiet(host)
    end
    remark(list[i])
    return true
  end

  local function refuse(reason, p, have)
    move("shake")
    st.denyAt = now()
    se("ui.deny")
    if reason == "tickets" then
      local n = numText(max(1, p.cost - have))
      note(T.f("prizes.short", n), "no", "ticket")
      say("short", "Sigh", 2, n)
    elseif reason == "claimed" then
      note(T("reason.slots.claimed"), "no", "check")
      say("taken", "Happy", 2)
    elseif reason == "bag_full" or reason == "no_room" then
      note(T("reason.slots." .. reason), "no", reason == "bag_full" and "bag" or "party")
      say("full", "Surprised", 2)
    else
      note(T("reason.slots.unavailable"), "no", "lock")
      say("unavailable", "Worried", 2)
    end
  end
  local function redeem()
    local list = prizes()
    local p = list[st.cursor]
    if not p then return end
    local have = Sl.tickets()
    if p.claimed then return refuse("claimed", p, have) end
    if have < p.cost then return refuse("tickets", p, have) end
    local ok, where = Sl.redeem(session(), st.cursor)
    if not ok then return refuse(tostring(where), p, have) end
    if env.pad and env.pad.transfer then
      if p.kind == "mon" then pcall(env.pad.transfer, p.id, "in", "ball") else pcall(env.pad.transfer, p.id, "in") end
    end
    local t = now()
    st.redeemAt, st.redeemId, st.spent = t, st.cursor, p.cost
    st.shinyAt = t + 0.35
    st.denyAt = -10
    -- (coins: from under the bell and off the keeper's pile)
    if L.drawn then
      Ck.burst(L.px, L.py, 22)
      Ck.burst(L.kx, L.ky, 14)
    end
    local key = where == "party" and "slots.toParty" or (where == "pc" and "slots.toPc" or "slots.toBag")
    note(T.f(key, p.name), "ok", where == "party" and "party" or (where == "pc" and "pc" or "bag"))
    move("hop", "Hop")
    say("redeem", "Joyous", 3, p.name)
    se("SE_VEND")
  end

  -- ------- buttons and touch

  function W.input(input, nav)
    if host then Hs.tick(host) end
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
    elseif input:wasPressed("l") or input:wasPressed("r") then
      -- (a page of the wall: as many rows as it shows, the same column; never past its ends)
      local page = max(1, st.rows) * st.cols
      local to = st.cursor + (input:wasPressed("r") and page or -page)
      while to < 1 do to = to + st.cols end
      while to > n do to = to - st.cols end
      if to >= 1 and to <= n then choose(to) end
    end
    if input:wasPressed("a") then redeem()
    elseif input:wasPressed("select") then toDojo() end
    return true
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if arg == REDEEM then return redeem() end
    if arg == DOJO then return toDojo() end
    if arg == CLERK then
      move("hop", "Hop")
      se("ui.click")
      return say("poke", "Happy", 2)
    end
    if arg > CELL and arg <= CELL + #prizes() then
      -- (a prize only chosen, never redeemed: that's the Redeem button's alone -- a second tap while browsing
      -- bought it by mistake)
      choose(arg - CELL)
    end
  end

  function W.scroll(dy)
    local n = #prizes()
    local rows = max(1, ceil(n / st.cols))
    st.free = true
    st.top = max(0, min(max(0, rows - st.rows), st.top - dy / max(1, L.ch)))
  end

  local HINTS_NO_DOJO = { HINTS[1], HINTS[2], HINTS[3], HINTS[5] }
  function W.hints() return T.list(dojoOpen() and HINTS or HINTS_NO_DOJO) end
  function W.live() return now() - st.redeemAt < LIVE_T end
  function W.close() end

  -- ------- drawing (no tables made here)

  local glove   -- (the Dojo's mark: below)

  -- (a clip inside the window's own: the scissor there is narrowed, then put back -- K.scissor(nil) would drop it)
  local clip = { x = false, y = 0, w = 0, h = 0, on = false }
  local function clipTo(x, y, w, h)
    local g = G()
    clip.on = false
    if not (g.getScissor and g.intersectScissor) then return end
    clip.x, clip.y, clip.w, clip.h = g.getScissor()
    clip.on = true
    g.intersectScissor(K.X(x), K.Y(y), max(0, w * K.sc), max(0, h * K.sc))
  end
  local function unclip()
    if not clip.on then return end
    clip.on = false
    local g = G()
    if clip.x then g.setScissor(clip.x, clip.y, clip.w, clip.h) else g.setScissor() end
  end
  -- (a small text's size in w units: K.fit never goes under a size that small words are already under)
  local function fit(s, size, w, least)
    local tw = K.width(s, size)
    if tw > w and tw > 0 then return max(least or 2.3, size * w / tw * 0.97) end
    return size
  end

  -- a Rocket Ticket: a gold stub with notched ends
  local function ticket(x, y, s, bg, a)
    a = a or 1
    K.col(C.gold, a)
    K.box("fill", K.R(x, y, s * 1.5, s), s * 0.15)
    local g = G()
    K.col(bg or RK.gunmetal, a)
    g.circle("fill", K.X(x), K.Y(y + s / 2), s * 0.22 * K.sc)
    g.circle("fill", K.X(x + s * 1.5), K.Y(y + s / 2), s * 0.22 * K.sc)
    K.col(C.goldDark, a)
    K.box("fill", K.R(x + s * 0.45, y + s * 0.2, s * 0.6, s * 0.6), s * 0.1)
  end
  -- a tick
  local function check(cx, cy, s, c, a)
    local g = G()
    K.col(c, a)
    g.setLineWidth(max(1, s * 0.42 * K.sc))
    g.line(K.X(cx - s), K.Y(cy), K.X(cx - s * 0.3), K.Y(cy + s * 0.7), K.X(cx + s), K.Y(cy - s * 0.7))
  end
  -- a small word on a chamfered tab as wide as it needs -> its width
  local function tag(text, x, y, h, fill, ink, a)
    local fs = min(3.1, h * 0.66)
    local w = K.width(text, fs) + 3.6
    Ck.chamfer(K.R(x, y, w, h), 1.1, fill, a or 1)
    K.bold(text, x, y + (h - fs * 1.2 * K.textScale()) / 2, fs, ink, "center", w, a)
    return w
  end
  -- the pictures on the card's plate: where a prize went (the Bag, the party, the PC), what's in the way
  local function icon(kind, cx, cy, s, c, a)
    local g = G()
    local X, Y, S = K.X(cx), K.Y(cy), s * K.sc
    K.col(c, a)
    g.setLineWidth(max(1, S * 0.12))
    if kind == "party" then
      -- (a Poké Ball)
      g.circle("line", X, Y, S * 0.46)
      g.line(X - S * 0.46, Y, X - S * 0.16, Y)
      g.line(X + S * 0.16, Y, X + S * 0.46, Y)
      g.circle("line", X, Y, S * 0.15)
    elseif kind == "pc" then
      g.rectangle("line", X - S * 0.46, Y - S * 0.42, S * 0.92, S * 0.62, S * 0.06, S * 0.06)
      g.rectangle("fill", X - S * 0.08, Y + S * 0.2, S * 0.16, S * 0.14)
      g.rectangle("fill", X - S * 0.3, Y + S * 0.34, S * 0.6, S * 0.1)
    elseif kind == "ticket" then
      g.rectangle("line", X - S * 0.48, Y - S * 0.26, S * 0.96, S * 0.52, S * 0.08, S * 0.08)
      g.line(X + S * 0.14, Y - S * 0.26, X + S * 0.14, Y + S * 0.26)
    elseif kind == "check" then
      g.line(X - S * 0.4, Y, X - S * 0.12, Y + S * 0.3, X + S * 0.42, Y - S * 0.3)
    elseif kind == "lock" then
      g.rectangle("fill", X - S * 0.34, Y - S * 0.06, S * 0.68, S * 0.48, S * 0.06, S * 0.06)
      g.arc("line", "open", X, Y - S * 0.08, S * 0.24, pi, 2 * pi)
    else
      -- (a bag: its body, its flap, its strap)
      g.rectangle("line", X - S * 0.38, Y - S * 0.16, S * 0.76, S * 0.6, S * 0.12, S * 0.12)
      g.line(X - S * 0.38, Y + S * 0.04, X + S * 0.38, Y + S * 0.04)
      g.arc("line", "open", X, Y - S * 0.16, S * 0.2, pi, 2 * pi)
    end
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

  -- the tickets' counter: digits on drums, each turning as the number under it goes by (a digit above the ones
  -- turns only as the one below it comes round); the leading noughts dimmed
  local function drawCounter(x, y, fs, v, places)
    local g = G()
    -- (a drum as wide as a digit and a little, as high as a line: no width given to the words -- a digit wider
    -- than its room would be broken onto a second line)
    local gw = K.width("0", fs)
    local dw, dh = gw + fs * 0.16, K.lineH(fs) * 1.3
    local w = places * dw + 1.2
    K.col(RK.obsidian)
    K.box("fill", K.R(x, y, w, dh + 0.8), 1)
    K.ring(K.R(x, y, w, dh + 0.8), 1, V.brassLo, 0.9, 0.3)
    clipTo(x + 0.4, y + 0.4, w - 0.8, dh)
    for k = places - 1, 0, -1 do
      local unit = 10 ^ k
      local q = v / unit
      local whole = floor(q)
      local d = whole % 10
      local frac = q - whole
      local roll = k == 0 and frac or max(0, (frac - (1 - 1 / unit)) * unit)
      local dx = x + 0.6 + (places - 1 - k) * dw
      local lead = k > 0 and v < unit
      local c, a = lead and RK.ash or C.gold, lead and 0.3 or 1
      local tx = dx + (dw - gw) / 2
      K.bold(DIG[d], tx, y + 0.5 - roll * dh, fs, c, nil, nil, a)
      if roll > 0.001 then K.bold(DIG[(d + 1) % 10], tx, y + 0.5 + (1 - roll) * dh, fs, c, nil, nil, a) end
      if k < places - 1 then
        K.col(C.black, 0.55)
        K.box("fill", K.R(dx - 0.12, y + 0.4, 0.24, dh), 0)
      end
    end
    unclip()
    -- (the drums' round: a shade at the top and the foot)
    K.col(C.black, 0.4)
    K.box("fill", K.R(x + 0.4, y + 0.4, w - 0.8, dh * 0.16), 0)
    K.box("fill", K.R(x + 0.4, y + 0.4 + dh * 0.86, w - 0.8, dh * 0.14), 0)
    return w
  end

  -- an alcove: a steel door frame round a lit niche, the prize in it, its price on a brass plate (dark steel while the
  -- tickets don't reach it); a limited one in crimson velvet behind amber brackets, hazard trim along its foot; one
  -- already claimed dimmed, a green tick on its plate
  local function drawCell(p, i, bx, by, cw, ch, clock, tickets)
    local x, y, w, h = bx + 0.7, by + 0.7, cw - 1.4, ch - 1.4
    local chosen = i == st.cursor
    local can = p.cost <= tickets and not p.claimed
    local lim = p.limited
    local rar = rarityOf(p)
    local dim = p.claimed and 0.4 or 1
    local plateH = min(5.4, h * 0.24) + (K.textScale() - 1) * 2.4
    K.col(C.black, 0.4)
    K.box("fill", K.R(x + 0.3, y + 0.7, w, h), 1.6)
    K.grad(K.R(x, y, w, h), 1.6, lim and V.limHi or V.steelHi, lim and V.limLo or V.steelLo)
    local nb = K.R(x + 1, y + 1, w - 2, h - plateH - 2.6)
    K.grad(nb, 0.9, lim and V.velTop or V.niche, lim and V.velFoot or V.nicheFoot)
    -- (its lamp: a slit of light at the top, a pool on its floor in the rarity's colour)
    K.col(lim and RK.amber or V.brassHi, (can and 0.95 or 0.4) * dim)
    K.box("fill", K.R(nb[1] + nb[3] * 0.28, nb[2], nb[3] * 0.44, 0.5), 0)
    Ck.glow(nb[1] + nb[3] / 2, nb[2] + nb[4], nb[3] * 0.6, nb[4] * 0.55, lim and RK.crimson or rar.c,
            (chosen and 0.46 or 0.26) * dim * (can and 1 or 0.6))
    if can then Ck.glow(nb[1] + nb[3] / 2, nb[2], nb[3] * 0.42, nb[4] * 0.7, V.light, chosen and 0.2 or 0.11) end
    local ps = min(nb[3] - 1.2, nb[4] - 0.6)
    local bob = chosen and sin(clock * 5) * 0.4 or 0
    picture(p, nb[1] + nb[3] / 2, nb[2] + nb[4] / 2 + 0.2 + bob, ps, false, (p.claimed and 0.3 or (can and 1 or 0.78)) * K.getFade(), clock)
    if lim then
      Ck.hazard(K.R(nb[1], nb[2] + nb[4] - 0.9, nb[3], 0.9), 0.6 * dim)
      Ck.brackets(K.R(x + 0.3, y + 0.3, w - 0.6, h - 0.6), 2.4, RK.amber, 0.95 * dim)
      if not p.claimed then K.sparkle(x + w - 2.4, y + 2.6, 0.9 + 0.5 * abs(sin(clock * 3 + i)), V.brassHi, 0.9) end
    end
    -- (the plate)
    local pb = K.R(x + 1, y + h - plateH - 1, w - 2, plateH)
    local fs = min(3.5, plateH * 0.64)
    local ty = pb[2] + (plateH - fs * 1.2 * K.textScale()) / 2
    if p.claimed then
      K.col(V.steelDk)
      K.box("fill", pb, 0.8)
      local word = T("slots.claimed")
      local ws = fit(word, min(2.9, fs), pb[3] - 5.4)
      local tw = K.width(word, ws) + 3.4
      check(pb[1] + (pb[3] - tw) / 2 + 1.1, pb[2] + plateH / 2, 1.1, RK.green)
      K.bold(word, pb[1] + (pb[3] - tw) / 2 + 3.4, pb[2] + (plateH - ws * 1.2 * K.textScale()) / 2, ws, RK.green)
    else
      local tt = numText(p.cost)
      local ts = fit(tt, fs, pb[3] - 6.4)
      local tw = K.width(tt, ts) + 4.6
      local tx = pb[1] + (pb[3] - tw) / 2
      -- (a price tag on the alcove's dark sill, not a button: gold words where the tickets reach it)
      if can then
        K.col(RK.obsidian, 0.55)
        K.box("fill", pb, 0.8)
        K.col(V.brass, 0.7)
        K.box("fill", K.R(pb[1] + 1.2, pb[2], pb[3] - 2.4, 0.3), 0)
        ticket(tx, pb[2] + (plateH - 2.4) / 2, 2.4, V.brassHi)
        K.bold(tt, tx + 4.6, ty + (fs - ts) * 0.5, ts, V.brassHi)
      else
        K.col(V.steelDk)
        K.box("fill", pb, 0.8)
        K.ring(pb, 0.8, V.brassLo, 0.6, 0.25)
        ticket(tx, pb[2] + (plateH - 2.4) / 2, 2.4, V.steelDk, 0.55)
        K.bold(tt, tx + 4.6, ty + (fs - ts) * 0.5, ts, V.brass, nil, nil, 0.85)
      end
    end
  end

  -- the wall: the tickets' counter and the limited ones' time left over a grid of alcoves; the chosen one in a gold
  -- frame that glides; more rows above or under: a chevron, a brass slider at its side
  local function drawWall(x, y, w, h, clock)
    local list = prizes()
    local n = #list
    local g = G()
    local gx = K.textScale() - 1
    local tickets = Sl.tickets()
    K.shadow(K.R(x, y, w, h), 2, 1, 0.3)
    Ck.chamfer(K.R(x, y, w, h), 2.6, V.wall, 1, RK.slate, 0.95)
    -- (the head: the counter at the left, the limited ones' tab at the right)
    -- (a phone: a thumb's height for the Dojo's plate, the small words a step bigger)
    local tall = K.tall()
    local hh = tall and K.tap(0) + 1 or 9.4 + gx * 3
    local fs = 4.6
    K.col(RK.obsidian, 0.5)
    K.box("fill", K.R(x + 2.4, y + 0.5, w - 2.9, hh), 0)
    Ck.hazard(K.R(x + 2.6, y + hh + 0.1, w * 0.3, 0.7), 0.5)
    local target = min(99999, max(0, tickets))
    if not mv.tix or K.retro() then mv.tix = target else mv.tix = K.approach(mv.tix, target, mv.dt, 5.5) end
    if abs(mv.tix - target) < 0.04 then mv.tix = target end
    local places = (target >= 10000 or mv.tix >= 10000) and 5 or 4
    local cy = y + (hh - K.lineH(fs) * 1.3 - 0.8) / 2 + 0.5
    ticket(x + 3.4, y + hh / 2 - 1.5, 3.6, V.wall)
    local cw0 = drawCounter(x + 10.4, cy, fs, mv.tix, places)
    local left = x + 10.4 + cw0 + 2
    -- (what was just spent, rising off the counter)
    local rt = now() - st.redeemAt
    if rt >= 0 and rt < 1.2 and st.spent > 0 then
      local e = K.outCubic(rt / 1.2)
      K.bold(minusText(st.spent), left + 0.5, y + hh / 2 - 2.9 - e * 2, 4.6, C.redTop, nil, nil, 1 - e * e * e)
    end
    local right = x + w - 2.4
    -- (the Dojo's plate: a glove, the word; at the right end)
    if dojoOpen() then
      local ds = tall and 3.6 or 2.7
      local dw = K.width(DOJO_WORD, ds) + 9.4
      if right - dw - left > 6 then
        local dh = tall and K.tabH(0) or 5.6 + gx * 2
        local db = K.R(right - dw, tall and y + (hh - dh) / 2 + 0.2 or y + hh / 2 - 2.8 - gx, dw, dh)
        Ck.chamfer(db, 1.4, V.ink, 0.95, V.brass, 0.9)
        glove(db[1] + 3.6, db[2] + db[4] / 2, 2.7, clock)
        K.bold(DOJO_WORD, db[1] + 6.6, db[2] + (db[4] - ds * 1.2 * (tall and 1 or K.textScale())) / 2, ds, V.brassHi)
        K.addHit(db, "win", DOJO)
        right = db[1] - 2
      end
    end
    local limN = Sl.limitedCount and Sl.limitedCount() or 0
    if limN > 0 and st.limitText then
      local ls, ms = 3, tall and 3 or 2.6
      local lw = K.width(st.limitText, ls) + 4
      local tw = K.width(LIMITED, ms) + 4.2
      if right - (lw + tw) - left > 2 then
        local tb = K.R(right - lw - tw, y + hh / 2 - 2.6 - gx, lw + tw, 5.2 + gx * 2)
        Ck.chamfer(tb, 1.4, RK.obsidian, 0.9, RK.crimson, 0.9)
        Ck.chamfer(K.R(tb[1], tb[2], tw, tb[4]), 1.4, RK.crimson, 1)
        K.bold(LIMITED, tb[1], tb[2] + (tb[4] - ms * 1.2 * K.textScale()) / 2, ms, RK.white, "center", tw)
        K.text(st.limitText, tb[1] + tw, tb[2] + (tb[4] - ls * 1.2 * K.textScale()) / 2, ls, RK.amber, "center", lw)
        right = tb[1] - 2
      elseif right - lw - left > 2 then
        local tb = K.R(right - lw, y + hh / 2 - 2.6 - gx, lw, 5.2 + gx * 2)
        Ck.chamfer(tb, 1.4, RK.obsidian, 0.9, RK.crimson, 0.9)
        K.text(st.limitText, tb[1], tb[2] + (tb[4] - ls * 1.2 * K.textScale()) / 2, ls, RK.amber, "center", lw)
        right = tb[1] - 2
      end
    end
    if right - left > 12 and (rt >= 1.2 or rt < 0) then
      local ws = fit(TICKETS, 2.7, max(1, right - left), 1.9)
      if K.width(TICKETS, ws) <= right - left then
        K.bold(TICKETS, left, y + (hh - ws * 1.2 * K.textScale()) / 2 + 0.3, ws, RK.ash)
      end
    end
    -- (the alcoves)
    local gx0, gy, gw, gh = x + 1.6, y + hh + 1.4, w - 3.2, h - hh - 2.6
    local cols = max(2, floor(gw / 20.5))
    local rows = max(1, floor(gh / (21.5 + gx * 4)))
    local total = max(1, ceil(n / cols))
    -- (more rows than it shows: a slider at its side, the rows it shows filling it; room for every row: taller
    -- alcoves, to a point)
    if total > rows then gw = gw - 2.2 end
    local cw = gw / cols
    local ch = total > rows and gh / rows or min(gh / total, cw * 1.45)
    st.cols, st.rows = cols, rows
    follow()
    L.ch = ch
    -- (the first time, or a wall of another shape: there at once, nothing glides)
    if mv.cols ~= cols or mv.rows ~= rows then
      mv.cols, mv.rows, mv.top, mv.cx, mv.cy = cols, rows, st.top, false, false
    end
    mv.top = K.approach(mv.top, st.top, mv.dt, 16)
    local area = K.R(gx0, gy, gw, gh)
    -- (the clip a little past the alcoves: the chosen one's frame goes round its alcove)
    clipTo(gx0 - 1, gy - 1, gw + 2, gh + 2)
    local first = max(0, floor(mv.top)) * cols + 1
    local last = min(n, (floor(mv.top) + rows + 1) * cols)
    local since = clock - st.openedAt
    local oy = gy
    for i = first, last do
      local p = list[i]
      local col, row = (i - 1) % cols, floor((i - 1) / cols)
      local bx, by = gx0 + col * cw, oy + (row - mv.top) * ch
      local e = K.stagger(since, i - first, 0.022, 0.3)
      K.rise(e, 4)
      drawCell(p, i, bx, by, cw, ch, clock, tickets)
      K.settle(e)
      K.addHit(K.R(bx + 0.7, by + 0.7, cw - 1.4, ch - 1.4), "win", CELL + i, area)
    end
    -- (the chosen alcove: a gold frame gliding to it, a light over it; a redeem flashes it)
    if n > 0 then
      local col, row = (st.cursor - 1) % cols, floor((st.cursor - 1) / cols)
      mv.cx = mv.cx and K.approach(mv.cx, col, mv.dt, 20) or col
      mv.cy = mv.cy and K.approach(mv.cy, row, mv.dt, 20) or row
      local hb = K.R(gx0 + mv.cx * cw + 0.5, oy + (mv.cy - mv.top) * ch + 0.5, cw - 1, ch - 1)
      Ck.glow(hb[1] + hb[3] / 2, hb[2] + hb[4] / 2, hb[3] * 0.75, hb[4] * 0.65, C.goldTop, 0.13 + 0.05 * sin(clock * 4))
      K.shine(hb, 2.6, 0.16)
      if rt >= 0 and rt < 0.45 then
        K.col(C.white, 0.5 * (1 - rt / 0.45))
        K.box("fill", hb, 1.6)
      end
      -- (as the wall comes in: the frame after its alcoves)
      local f0 = K.getFade()
      K.setFade(f0 * K.outCubic((since - 0.3) / 0.25))
      Ck.focus(hb, 1.6)
      K.setFade(f0)
    end
    unclip()
    -- (more of it above, under: a shade and a chevron; the slider)
    if total > rows then
      local most = total - rows
      if mv.top > 0.02 then
        K.grad(K.R(gx0, gy, gw, 3), 0, V.wall, V.wall, 0.55)
      end
      if mv.top < most - 0.02 then
        -- (a tab on the wall's foot)
        local tb = K.R(x + w / 2 - 5, y + h - 1.5, 10, 3)
        Ck.chamfer(tb, 1, RK.obsidian, 1, V.brassLo, 0.9)
        K.chevron(x + w / 2, y + h + 0.1 + sin(clock * 4) * 0.25, 1.9, V.brassHi, 2)
      end
      local sx, sh = x + w - 2.9, gh - 1
      K.col(RK.obsidian, 0.8)
      K.box("fill", K.R(sx, gy + 0.5, 1.1, sh), 0.5)
      local th = max(5, sh * rows / total)
      K.grad(K.R(sx, gy + 0.5 + (sh - th) * max(0, min(1, mv.top / most)), 1.1, th), 0.5, V.brassHi, V.brassLo)
    end
  end

  -- a boxing glove, s across, turned a little: the Dojo's mark (its cuff, its thumb, a light on it)
  function glove(cx, cy, s, clock)
    local g = G()
    local X, Y, S = K.X(cx), K.Y(cy), s * K.sc
    local bob = sin(clock * 3) * 0.06 * S
    K.col(V.brassDk)
    g.rectangle("fill", X - S * 0.42, Y + S * 0.18 + bob, S * 0.62, S * 0.36)
    K.col(C.white, 0.9)
    g.rectangle("fill", X - S * 0.42, Y + S * 0.22 + bob, S * 0.62, S * 0.1)
    K.col(C.redTop)
    g.ellipse("fill", X, Y - S * 0.08 + bob, S * 0.5, S * 0.42)
    g.ellipse("fill", X - S * 0.38, Y + S * 0.02 + bob, S * 0.18, S * 0.24)
    K.col(C.white, 0.45)
    g.ellipse("fill", X + S * 0.1, Y - S * 0.24 + bob, S * 0.18, S * 0.1)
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

  -- the back wall's deposit drawers: seams, a brass pull on each (none behind the vault's mouth, nor behind the
  -- keeper: gold on gold)
  local function drawDrawers(x, y, w, h, ocx, ocy, clear, kx, ky, kr)
    local nx, ny = max(1, floor(w / 10.5 + 0.5)), max(1, floor(h / 7 + 0.5))
    local cw, ch = w / nx, h / ny
    K.col(V.steelDk, 0.75)
    for i = 1, nx - 1 do K.box("fill", K.R(x + i * cw - 0.2, y, 0.4, h), 0) end
    for j = 1, ny - 1 do K.box("fill", K.R(x, y + j * ch - 0.2, w, 0.4), 0) end
    K.col(V.steelHi, 0.3)
    for j = 0, ny - 1 do K.box("fill", K.R(x, y + j * ch + 0.2, w, 0.3), 0) end
    local c2 = clear * clear
    for j = 0, ny - 1 do
      for i = 0, nx - 1 do
        local cx, cy = x + (i + 0.5) * cw, y + (j + 0.5) * ch
        local dx, dy = cx - ocx, cy - ocy
        local ex, ey = (cx - kx) / kr, (cy - ky) / (kr * 1.5)
        if dx * dx + dy * dy > c2 and ex * ex + ey * ey > 1 then
          K.col(V.brassLo)
          K.box("fill", K.R(cx - 1.5, cy - 0.3, 3, 1.1), 0.4)
          K.col(V.brassHi, 0.85)
          K.box("fill", K.R(cx - 1.3, cy - 0.3, 2.6, 0.4), 0.2)
        end
      end
    end
  end

  -- the vault's door, hung at hx: a slab Rd units across turned `theta` about its hinges (0 shut over the mouth; past
  -- a quarter turn its inner face shows), `spin` its hand wheel's turn. A circle squeezed across by the turn, its
  -- thickness beside it
  local function drawDoor(hx, cy, Rd, theta, spin)
    local g = G()
    local c, s = cos(theta), sin(theta)
    local k = max(0.05, abs(c))
    local dcx = hx - Rd * c
    local thick = Rd * 0.2 * s
    local front = c >= 0
    local fx = front and dcx + thick / 2 or dcx - thick / 2      -- the face seen
    local ex = front and dcx - thick / 2 or dcx + thick / 2      -- the other one: its edge shows beside it
    local Y, RP = K.Y(cy), Rd * K.sc
    -- (the slab's edge)
    K.col(V.steelDk)
    g.ellipse("fill", K.X(ex), Y, RP * k, RP)
    g.rectangle("fill", K.X(min(fx, ex)), Y - RP, abs(fx - ex) * K.sc, RP * 2)
    K.col(V.steelLo)
    g.rectangle("fill", K.X(min(fx, ex)), Y - RP * 0.62, abs(fx - ex) * K.sc, RP * 1.24)
    g.push()
    g.translate(K.X(fx), Y)
    g.scale(k, 1)
    K.col(V.brassLo)
    g.circle("fill", 0, 0, RP)
    K.col(V.brass)
    g.circle("fill", 0, 0, RP * 0.955)
    K.col(V.steelLo)
    g.circle("fill", 0, 0, RP * 0.86)
    K.col(front and V.steel or V.steelLo)
    g.circle("fill", 0, -RP * 0.025, RP * 0.82)
    K.col(V.steelHi, front and 0.5 or 0.22)
    g.circle("fill", -RP * 0.1, -RP * 0.16, RP * 0.6)
    K.col(front and V.steel or V.steelLo)
    g.circle("fill", 0, 0, RP * 0.56)
    g.setLineWidth(max(1, RP * 0.035))
    K.col(V.steelDk, 0.9)
    g.circle("line", 0, 0, RP * 0.86)
    g.circle("line", 0, 0, RP * 0.56)
    -- (its bolts)
    for i = 0, 11 do
      local a = i * pi / 6 + 0.26
      K.col(V.steelDk, 0.8)
      g.circle("fill", cos(a) * RP * 0.71, sin(a) * RP * 0.71 + RP * 0.012, RP * 0.05)
      K.col(V.rivet)
      g.circle("fill", cos(a) * RP * 0.71, sin(a) * RP * 0.71, RP * 0.04)
    end
    if front then
      -- (the hand wheel: five spokes, a brass rim, a grip at each spoke's end)
      g.setLineWidth(max(1, RP * 0.06))
      for i = 0, 4 do
        local a = spin + i * 2 * pi / 5
        K.col(V.brassLo)
        g.line(0, RP * 0.02, cos(a) * RP * 0.44, sin(a) * RP * 0.44 + RP * 0.02)
        K.col(V.brass)
        g.line(0, 0, cos(a) * RP * 0.44, sin(a) * RP * 0.44)
      end
      g.setLineWidth(max(1, RP * 0.07))
      K.col(V.brassLo)
      g.circle("line", 0, RP * 0.02, RP * 0.4)
      K.col(V.brass)
      g.circle("line", 0, 0, RP * 0.4)
      for i = 0, 4 do
        local a = spin + i * 2 * pi / 5
        K.col(V.brassHi)
        g.circle("fill", cos(a) * RP * 0.47, sin(a) * RP * 0.47, RP * 0.055)
      end
      K.col(V.brassLo)
      g.circle("fill", 0, 0, RP * 0.15)
      K.col(V.brassHi)
      g.circle("fill", -RP * 0.02, -RP * 0.02, RP * 0.1)
    else
      -- (inside: the bolt work -- four bars out to the rim from a brass boss)
      g.setLineWidth(max(1, RP * 0.1))
      for i = 0, 3 do
        local a = i * pi / 2 + pi / 4
        K.col(V.steelDk)
        g.line(cos(a) * RP * 0.2, sin(a) * RP * 0.2 + RP * 0.02, cos(a) * RP * 0.9, sin(a) * RP * 0.9 + RP * 0.02)
        K.col(V.steelHi)
        g.line(cos(a) * RP * 0.2, sin(a) * RP * 0.2, cos(a) * RP * 0.9, sin(a) * RP * 0.9)
      end
      K.col(V.brassLo)
      g.circle("fill", 0, 0, RP * 0.26)
      K.col(V.brass)
      g.circle("fill", 0, 0, RP * 0.2)
      K.col(V.steelDk)
      g.circle("fill", 0, 0, RP * 0.08)
    end
    g.pop()
    -- (a light down its near edge)
    K.col(C.white, 0.22)
    g.setLineWidth(max(1, 0.3 * K.sc))
    g.arc("line", "open", K.X(fx), Y, RP * k, pi * 0.62, pi * 1.3, 16)
  end

  -- the glass bell over the prize, its foot at `base`: a dome on straight sides, a brass knob; lifted and gone as a
  -- prize is redeemed
  local function drawBell(cx, base, bw, bh, a)
    if a <= 0.01 then return end
    local g = G()
    local r = bw / 2
    local X, RP = K.X(cx), r * K.sc
    local top, foot = K.Y(base - bh + r), K.Y(base)
    K.col(C.white, 0.06 * a)
    g.arc("fill", X, top, RP, pi, 2 * pi, 20)
    g.rectangle("fill", X - RP, top, RP * 2, foot - top)
    g.setLineWidth(max(1, 0.3 * K.sc))
    K.col(C.white, 0.5 * a)
    g.arc("line", "open", X, top, RP, pi, 2 * pi, 20)
    g.line(X - RP, top, X - RP, foot)
    g.line(X + RP, top, X + RP, foot)
    K.col(C.white, 0.42 * a)
    g.arc("line", "open", X, top, RP * 0.76, pi * 1.1, pi * 1.42, 8)
    g.line(X - RP * 0.76, top + RP * 0.1, X - RP * 0.76, top + (foot - top) * 0.45)
    K.col(V.brassLo, a)
    g.circle("fill", X, top - RP - 0.2 * K.sc, 1.1 * K.sc)
    K.col(V.brassHi, a)
    g.circle("fill", X - 0.2 * K.sc, top - RP - 0.4 * K.sc, 0.6 * K.sc)
  end

  -- the keeper's pile: coins in a mound `half` units to each side of cx, `tall` high from `foot`
  local function drawPile(cx, foot, half, tall, clock)
    local g = G()
    Ck.glow(cx, foot - tall * 0.4, half * 1.5, tall * 1.6, V.light, 0.2)
    local cr = max(1.1, half * 0.2)
    for i = 1, #PILE do
      local c = PILE[i]
      local X, Y = K.X(cx + c.dx * half * (1 - c.dy * 0.5)), K.Y(foot - c.dy * tall)
      local rx, ry = cr * c.s * K.sc, cr * c.s * 0.42 * K.sc
      K.col(C.coinEdge)
      g.ellipse("fill", X, Y + ry * 0.55, rx, ry)
      K.col(C.coin)
      g.ellipse("fill", X, Y, rx, ry)
      K.col(V.brassHi, 0.8)
      g.ellipse("fill", X - rx * 0.2, Y - ry * 0.25, rx * 0.5, ry * 0.4)
    end
    -- (a glint going over it)
    local k = floor(clock * 1.4) % #PILE + 1
    local c = PILE[k]
    local e = (clock * 1.4) % 1
    K.sparkle(cx + c.dx * half * (1 - c.dy * 0.5), foot - c.dy * tall - 0.6, 1.5 * sin(e * pi), C.white, 0.9)
  end

  -- the height the keeper's line wants in a panel w wide: its lines as the font breaks them (asked when the line
  -- changes, never each frame), under its name's tab
  local function bubbleH(text, w, fs)
    local f = K.font(fs * K.textScale() * K.sc)
    local ok, _, lines = pcall(f.getWrap, f, text, (w - 6.6) * K.sc)
    local n = ok and type(lines) == "table" and max(1, #lines) or max(1, ceil(K.width(text, fs) * 1.08 / max(1, w - 6.6)))
    return n * K.lineH(fs) * 1.18 + 6.4
  end

  -- bars of gold stacked three, two, one, the stack's foot at cx, foot; `u` a bar's length
  local function drawBars(cx, foot, u)
    local bh = u * 0.36
    Ck.glow(cx, foot - bh * 1.5, u * 2.6, bh * 3.4, V.light, 0.16)
    for row = 0, 2 do
      local n = 3 - row
      for i = 0, n - 1 do
        local bx = cx + (i - n / 2) * (u + 0.3)
        local by = foot - (row + 1) * (bh + 0.2)
        K.col(V.brassDk)
        K.box("fill", K.R(bx, by + 0.3, u, bh), 0.3)
        K.grad(K.R(bx, by, u, bh), 0.3, V.brassHi, V.brassLo)
        K.col(C.white, 0.5)
        K.box("fill", K.R(bx + u * 0.12, by + bh * 0.18, u * 0.5, bh * 0.16), 0)
      end
    end
  end

  -- the vault's mouth: the wall of drawers, the brass collar and what's in it -- gold on shelves at the back, the
  -- chosen prize on its cushion under the bell, in a light from above --, the door swung open on its hinges, the
  -- floor with the gold light on it, and the keeper on his pile; his line along the floor
  local function drawStage(x, y, w, h, clock)
    local g = G()
    local list = prizes()
    local p = list[st.cursor]
    local t = now()
    local b = K.R(x, y, w, h)
    K.shadow(b, 1.6, 1, 0.3)
    K.grad(b, 0, V.wallTop, V.wallFoot)
    clipTo(x, y, w, h)
    local floorH = max(4.6, min(7.5, h * 0.14))
    local fy = y + h - floorH
    local keeperW = max(17, min(30, w * 0.25))
    local ring = max(1.8, min(3.2, h * 0.062))
    -- (the mouth: as big as the wall takes, its foot behind the floor. Room beside the keeper for his line: the
    -- mouth at the right, the line between them; else the mouth in the middle, a little smaller and higher, and
    -- the line along the floor under the prize)
    local R = max(8, min((fy - y - 2.6 - ring) / 1.8, (w - keeperW * 0.8 - 3) / 2.6 - ring))
    local spare = max(0, w - (keeperW * 0.8 + 2 * (R + ring) + (R + ring * 0.7) * 0.72 + 2))
    local side = spare >= 44
    local sink = 0.8
    if not side then
      sink = 0.96
      R = max(8, min((fy - y - 2.6 - ring) / (1 + sink), R))
      spare = max(0, w - (keeperW * 0.8 + 2 * (R + ring) + (R + ring * 0.7) * 0.72 + 2))
    end
    local Rd = R + ring * 0.7
    local ocx, ocy = x + keeperW * 0.8 + R + ring + spare * 0.5, fy - R * sink
    if side then ocx = x + w - 2.5 - Rd * 0.72 - R - ring end
    local OX, OY, RP = K.X(ocx), K.Y(ocy), R * K.sc
    -- (the keeper's place: at the left, on his pile; whole pixels -- one more where the nearest left him small and
    -- there's the height for it)
    local sh = Ck.spriteH(KEEPER)
    local px = Ck.snap(max(10, min(h * 0.56, 28)) / sh)
    if px * sh < h * 0.44 and (px + 1 / K.sc) * sh <= h * 0.82 then px = px + 1 / K.sc end
    local half = max(8.5, 12 * px)
    local kx = x + max(half + 1, keeperW * 0.52)
    drawDrawers(x, y, w, fy - y, ocx, ocy, R + ring + 1.5, kx, fy - sh * px * 0.45, half * 1.25)
    -- (a lamp over the mouth)
    Ck.glow(ocx, ocy - R - ring, R * 1.5, R * 0.8, V.light, 0.16)
    -- (the collar: brass round steel round the dark)
    K.col(C.black, 0.45)
    g.circle("fill", OX + 0.4 * K.sc, OY + 0.9 * K.sc, (R + ring + 0.5) * K.sc)
    K.col(V.brassLo)
    g.circle("fill", OX, OY, (R + ring) * K.sc)
    K.col(V.brass)
    g.circle("fill", OX, OY, (R + ring * 0.84) * K.sc)
    K.col(V.brassHi, 0.6)
    g.arc("fill", OX, OY, (R + ring * 0.84) * K.sc, -pi * 0.95, -pi * 0.55, 12)
    K.col(V.steelLo)
    g.circle("fill", OX, OY, (R + ring * 0.42) * K.sc)
    for i = 0, 15 do
      local a = i * pi / 8 + 0.2
      K.col(V.brassDk)
      g.circle("fill", OX + cos(a) * (R + ring * 0.63) * K.sc, OY + sin(a) * (R + ring * 0.63) * K.sc, max(1, ring * 0.13 * K.sc))
    end
    -- (a glint going round the brass)
    K.col(C.white, 0.55)
    g.setLineWidth(max(1, ring * 0.16 * K.sc))
    g.arc("line", "open", OX, OY, (R + ring * 0.63) * K.sc, clock * 0.7, clock * 0.7 + 0.5, 8)
    K.col(V.cavTop)
    g.circle("fill", OX, OY, RP)
    K.col(V.cavMid)
    g.circle("fill", OX, OY + RP * 0.14, RP * 0.82)
    K.col(V.cavFoot, 0.7)
    g.circle("fill", OX, OY + RP * 0.3, RP * 0.56)
    Ck.glow(ocx, ocy + R * 0.2, R * 1.05, R * 0.95, V.light, 0.27 + 0.03 * sin(clock * 2.3))
    -- (the hoard at the back: bars on a shelf at each side, coins under them)
    local sy = ocy - R * 0.02
    for side = -1, 1, 2 do
      K.col(V.brassDk, 0.9)
      K.box("fill", K.R(ocx + side * R * 0.66 - R * 0.28, sy, R * 0.56, 0.5), 0)
      for i = 0, 2 do
        local bw, bh = R * 0.24, R * 0.1
        local bx = ocx + side * R * 0.66 + (i == 2 and -bw / 2 or (i - 1) * (bw + 0.3) + 0.15)
        local by = sy - bh - (i == 2 and bh + 0.25 or 0)
        K.grad(K.R(bx, by, bw, bh), 0.2, V.brassHi, V.brassLo, 0.8)
      end
      for i = 0, 3 do
        K.col(i % 2 == 0 and C.coin or C.coinEdge, 0.75)
        g.ellipse("fill", K.X(ocx + side * R * (0.52 + i * 0.09)), K.Y(ocy + R * (0.5 - (i % 2) * 0.06)), R * 0.1 * K.sc, R * 0.045 * K.sc)
      end
    end
    -- (motes of gold drifting up in the light)
    for i = 0, 4 do
      local u = (clock * 0.11 + i * 0.23) % 1
      K.sparkle(ocx + sin(i * 2.3 + clock * 0.4) * R * 0.62, ocy + R * 0.55 - u * R * 1.15, 0.5 + 0.5 * sin(u * pi),
                V.brassHi, 0.75 * sin(u * pi))
    end
    -- (the light from above; the plinth, its cushion)
    local cush = ocy + R * 0.36
    if g.setBlendMode and not K.retro() then
      g.setBlendMode("add")
      K.col(V.light, 0.1)
      g.polygon("fill", K.X(ocx - R * 0.14), K.Y(ocy - R * 0.97), K.X(ocx + R * 0.14), K.Y(ocy - R * 0.97),
                K.X(ocx + R * 0.56), K.Y(cush), K.X(ocx - R * 0.56), K.Y(cush))
      g.setBlendMode("alpha")
    end
    local pw = R * 0.52
    K.grad(K.R(ocx - pw / 2, cush, pw, fy - cush + 1), 0, V.brass, V.brassDk)
    K.col(V.brassHi, 0.5)
    K.box("fill", K.R(ocx - pw / 2 + pw * 0.14, cush, pw * 0.12, fy - cush + 1), 0)
    K.col(V.brassDk, 0.6)
    K.box("fill", K.R(ocx + pw * 0.26, cush, pw * 0.24, fy - cush + 1), 0)
    K.col(V.brassLo)
    g.ellipse("fill", OX, K.Y(cush + 0.5), R * 0.42 * K.sc, R * 0.1 * K.sc)
    K.col(V.brassHi)
    g.ellipse("fill", OX, K.Y(cush), R * 0.42 * K.sc, R * 0.1 * K.sc)
    K.col(V.velvetLo)
    g.ellipse("fill", OX, K.Y(cush - 0.2), R * 0.36 * K.sc, R * 0.08 * K.sc)
    K.col(V.velvet)
    g.ellipse("fill", OX, K.Y(cush - 0.5), R * 0.33 * K.sc, R * 0.065 * K.sc)
    -- (the prize: in its rarity's light, rays behind the best; a new choice pops in; one redeemed rises into a flare)
    local ps = R * 1.04
    local py = cush - ps * 0.5 - R * 0.05
    local rt = t - st.redeemAt
    local show = rt >= 0 and rt < 2.2 and st.redeemId == st.cursor
    local bellA, bellUp = 1, 0
    if p then
      local rar = rarityOf(p)
      local lift, pop, a = 0, 1, p.claimed and 0.32 or 1
      local chose = clock - mv.curAt
      if chose < 0.4 then pop = 0.72 + 0.28 * K.outBack(chose / 0.32) end
      if show then
        -- (up: 0 .. 0.5 ; held in the light ; down again and the bell back: 1.5 .. 2.2)
        local up = K.outBack(min(1, rt / 0.5))
        local down = K.inOut((rt - 1.5) / 0.6)
        lift = R * 0.2 * (up - down)
        pop = 1 + 0.22 * (up - down)
        bellUp = K.outCubic(min(1, rt / 0.32)) - K.inOut((rt - 1.6) / 0.6)
        bellA = 1 - bellUp
        if p.claimed then a = 1 - 0.68 * K.inOut((rt - 1.3) / 0.7) end
      elseif p.claimed then
        bellA = 0
      end
      -- (a refusal rattles the bell)
      local dn = t - st.denyAt
      local rattle = (dn >= 0 and dn < 0.35) and sin(dn * 60) * 0.5 * (1 - dn / 0.35) or 0
      L.px, L.py = ocx, py
      if rar == RARITY[#RARITY] and not p.claimed then rays(ocx, py, ps * 0.8, clock, rar.c, 0.15) end
      Ck.glow(ocx, py - lift, ps * 0.66, ps * 0.62, p.limited and RK.crimson or rar.c, p.claimed and 0.1 or 0.34)
      if show then
        local e = min(1, rt / 0.9)
        local fl = sin(min(1, rt / 0.7) * pi)
        Ck.glow(ocx, py - lift, ps * (0.7 + e * 0.5), ps * (0.7 + e * 0.5), C.goldTop, 0.6 * fl)
        Ck.glow(ocx, py - lift, ps * 0.5, ps * 0.5, C.white, 0.5 * fl)
        if rt < 1.3 then rays(ocx, py - lift, ps * (0.5 + 0.6 * K.outCubic(e)), clock * 3, C.goldTop, 0.3 * (1 - rt / 1.3)) end
      end
      picture(p, ocx, py - lift + sin(clock * 2) * 0.35, ps * pop, true, a * K.getFade(), clock)
      K.rescissor()
      if p.claimed and not show then
        check(ocx + ps * 0.3, py + ps * 0.26, ps * 0.13, RK.green, 0.95)
      else
        K.sparkle(ocx - ps * 0.44, py - lift - ps * 0.3, 1 + 0.7 * abs(sin(clock * 3)), C.white, 0.9)
        K.sparkle(ocx + ps * 0.42, py - lift + ps * 0.18, 0.9 + 0.6 * abs(sin(clock * 4 + 1)), rar.c, 0.9)
      end
      if show and rt < 1.1 then
        local e = K.outCubic(rt / 1.1)
        for i = 1, 9 do
          local a2 = i * 0.7 + rt * 1.6
          local rr = ps * (0.3 + 0.7 * e)
          K.sparkle(ocx + cos(a2) * rr, py - lift + sin(a2) * rr * 0.8, 1.7 * (1 - e) + 0.3, i % 2 == 0 and C.white or C.goldTop, 1 - e)
        end
      end
      drawBell(ocx + rattle, cush - 0.3 - bellUp * R * 0.75, ps * 1.02, ps * 1.16, bellA)
    end
    -- (the door: shut as the screen opens, its wheel turning, then swung open on its hinges at the right)
    local since = t - st.openedAt
    local swing = K.inOut((since - 0.32) / (DOOR_T - 0.32))
    local hx = ocx + Rd
    for side = -1, 1, 2 do
      K.grad(K.R(hx - 1.2, ocy + side * R * 0.5 - 1.9, 3.2, 3.8), 0.5, V.brassHi, V.brassLo)
      K.col(V.brassDk)
      K.box("fill", K.R(hx - 0.2, ocy + side * R * 0.5 - 0.4, 1.2, 0.8), 0.3)
    end
    drawDoor(hx, ocy, Rd, OPEN * swing, since < 0.45 and K.outCubic(since / 0.45) * 4.4 or 4.4)
    -- (the floor, the gold light out of the mouth across it)
    K.grad(K.R(x, fy, w, floorH), 0, V.floorTop, V.floorFoot)
    K.col(V.brass, 0.9)
    K.box("fill", K.R(x, fy, w, 0.45), 0)
    Ck.hazard(K.R(x, y + h - 1.3, w, 0.9), 0.3)
    Ck.glow(ocx, fy + 0.6, R * 1.25, floorH * 1.3, V.light, 0.3 * swing)
    -- (the keeper on his pile, in a pool of light; a shake of the head: a step to each side)
    -- (room between him and the mouth: bars of gold stacked on the floor)
    if side then drawBars((kx + half + ocx - R - ring) / 2, fy + floorH * 0.42, min(7, floorH * 0.9)) end
    local tall = half * 0.36
    local base = fy + floorH * 0.5
    local foot = base - tall * 0.82
    drawPile(kx, base, half, tall, clock)
    local mt = t - st.moodAt
    local dx = (st.mood == "shake" and mt >= 0 and mt < 0.45) and sin(mt * 42) * 0.9 * (1 - mt / 0.45) or 0
    L.kx, L.ky, L.drawn = kx, foot - sh * px * 0.5, true
    if host then
      Hs.spot(kx, foot + 0.6, half * 1.1)
      if not Hs.sprite(host, kx + dx, foot, px) then Hs.cam(host, kx - half * 0.7, foot - half * 1.5, half * 1.4) end
    end
    K.addHit(K.R(kx - half * 0.8, max(y, foot - sh * px), half * 1.6, min(foot + tall - y, sh * px + tall)), "win", CLERK, b)
    -- (his line, as wide as its words want: beside him where there's room between him and the mouth; else along
    -- the floor -- over the plinth and the door's foot, not the prize: wider, then in smaller words, before it
    -- would reach it. Measured when the line or the room changes)
    if host and Hs.alpha(host) > 0.01 then
      local bx = kx + half * 0.8 + 3.5
      local most = side and ocx - R - ring - 2.5 - bx or x + w - 2 - bx
      local top = side and y + 4.6 or cush + 1.8
      local foot = side and fy - 1 or y + h - 1.6
      if mv.bubText ~= host.text or mv.bubW ~= most or mv.bubRoom ~= foot - top then
        mv.bubText, mv.bubW, mv.bubRoom = host.text, most, foot - top
        local bw = max(min(most, 40), min(most, K.width(host.text, 3.3) + 8.5))
        local fs = 3.3
        local bh = bubbleH(host.text, bw, fs)
        if bh > foot - top and bw < most then bw, bh = most, bubbleH(host.text, most, fs) end
        if bh > foot - top then fs, bh = 2.9, bubbleH(host.text, bw, 2.9) end
        mv.bubBw, mv.bubFs, mv.bubBh = bw, fs, bh
      end
      local bw, fs = mv.bubBw, mv.bubFs
      local bh = min(mv.bubBh, (side and foot or y + h - 1.6) - y - 4.4)
      local by = side and top or foot - bh
      Hs.bubble(host, K.R(bx, by, bw, bh), kx + half * 0.5, by + min(bh - 3, 5.5), fs)
    end
    unclip()
    K.ring(b, 0, RK.slate, 0.95, 0.35)
    Ck.brackets(K.R(x - 0.3, y - 0.3, w + 0.6, h + 0.6), 3.2, V.brass, 0.85)
  end

  -- Redeem: gold while the tickets reach the prize; steel with how many are missing while they don't, or a tick once
  -- it's claimed -- pressed all the same, for the keeper to say why. A refusal shakes it
  local function drawButton(x, y, w, h, p, can, tickets, t)
    local dn = t - st.denyAt
    if dn >= 0 and dn < 0.4 then x = x + sin(dn * 52) * 1.3 * (1 - dn / 0.4) end
    local b = K.R(x, y, w, h)
    if can then
      Ck.button(b, T("slots.redeem"), "gold", false, nil)
      K.shine(b, 2.4, 0.3)
      local rt = t - st.redeemAt
      if rt >= 0 and rt < 0.3 then
        K.col(C.white, 0.6 * (1 - rt / 0.3))
        K.box("fill", b, min(h * 0.38, 3.2))
      end
    else
      K.col(C.black, 0.35)
      K.box("fill", K.R(x, y + 0.7, w, h), 2.4)
      K.grad(b, 2.4, V.steelLo, V.steelDk)
      K.ring(b, 2.4, (dn >= 0 and dn < 0.5) and RK.crimson or RK.slate, 1, 0.35)
      local word = p.claimed and T("slots.claimed") or needText(max(1, p.cost - tickets))
      local fs = K.fit(word, min(4.4, h * 0.5), w - 10)
      local tw = K.width(word, fs) + 5
      local tx = x + (w - tw) / 2
      if p.claimed then
        check(tx + 1.6, y + h / 2, 1.5, RK.green)
        K.bold(word, tx + 5, y + (h - fs * 1.2 * K.textScale()) / 2, fs, RK.green)
      else
        ticket(tx, y + h / 2 - 1.5, 3, V.steelDk, 0.75)
        K.bold(word, tx + 5.4, y + (h - fs * 1.2 * K.textScale()) / 2, fs, RK.ash)
      end
    end
    K.addHit(K.R(x, y - 0.5, w, h + 1), "win", REDEEM)
  end

  -- the chosen prize's card: its name, its rarity (a limited one: its tab and the time left), a Pokémon's level, its
  -- words; at the foot the tickets towards it and Redeem. After a redeem, or a refusal, a plate over its words: where
  -- the prize went, or why not
  local function drawCard(x, y, w, h, clock)
    local list = prizes()
    local p = list[st.cursor]
    local g = G()
    local b = K.R(x, y, w, h)
    K.shadow(b, 2, 1, 0.3)
    Ck.chamfer(b, 2.6, RK.gunmetal, 0.97, RK.slate, 0.95)
    K.col(RK.obsidian, 0.3)
    K.box("fill", K.R(x + 0.5, y + h * 0.55, w - 3.2, h * 0.45 - 0.5), 0)
    if not p then return end
    local t = now()
    local ts = K.textScale()
    local gx = ts - 1
    local rar = rarityOf(p)
    local tickets = Sl.tickets()
    local can = p.cost <= tickets and not p.claimed
    K.col(p.limited and RK.crimson or rar.c, 0.95)
    K.box("fill", K.R(x + 2.8, y + 0.35, w * 0.36, 0.75), 0)
    if p.limited then Ck.hazard(K.R(x + 3.6 + w * 0.36, y + 0.35, w * 0.22, 0.75), 0.7) end
    -- (the foot's row: the tickets towards it, Redeem)
    local rowH = K.tap(9 + gx * 3)
    local by = y + h - rowH - 2
    local bw = max(30, min(60, w * 0.47))
    local lw = w - bw - 8.4
    -- (a new choice: its words settle in)
    local chose = clock - mv.curAt
    local e = chose < 0.5 and K.outCubic((chose - 0.03) / 0.26) or 1
    K.rise(e, 0, 3)
    local ny = y + 2.4
    local ns = K.fit(p.name, 5.2, w - 6)
    K.bold(p.name, x + 3, ny + (5.2 - ns) * 0.5 * ts, ns, RK.white)
    local ph = 4.6 + gx * 3.4
    local ly = ny + 6.9 + gx * 5.6
    local lx = x + 3
    lx = lx + tag(T(rar.key), lx, ly, ph, rar.c, C.bg) + 1.4
    if p.limited then lx = lx + tag(LIMITED, lx, ly, ph, RK.crimson, RK.white) + 1.4 end
    if p.kind == "mon" then
      local lt = levelText(p.level or st.level)
      if x + w - 3 - lx > K.width(lt, 3.5) then
        K.text(lt, lx + 0.6, ly + (ph - 3.5 * 1.2 * ts) / 2, 3.5, RK.ash)
        lx = lx + K.width(lt, 3.5) + 2.6
      end
    end
    if p.limited and st.limitText and not p.claimed then
      local room = x + w - 3 - lx
      if room > 16 then
        local ls = fit(st.limitText, 3.1, room, 2.5)
        if K.width(st.limitText, ls) <= room then
          K.text(st.limitText, lx + 0.4, ly + (ph - ls * 1.2 * ts) / 2, ls, RK.amber)
        end
      end
    end
    -- (its words in what room is left: whole lines only, none cut through)
    local dy = ly + ph + 1.9
    local room = by - 1.2 - dy
    local nt = t - st.noteAt
    local noted = st.note and nt >= 0 and nt < NOTE_T
    local desc = (p.desc and p.desc ~= "") and p.desc or (p.kind == "mon" and MON_DESC or nil)
    if desc and room > 3.4 and not noted then
      if st.lineTS ~= ts or st.lineSc ~= K.sc then
        local f = K.font(3.4 * ts * K.sc)
        local okH, fh = pcall(f.getHeight, f)
        local okK, fk = pcall(f.getLineHeight, f)
        st.lineTS, st.lineSc = ts, K.sc
        st.lineH = okH and type(fh) == "number" and fh / K.sc * (okK and type(fk) == "number" and fk or 1) or K.lineH(3.4) * 1.2
      end
      local lh = st.lineH
      local fitH = floor(room / lh) * lh
      if fitH > 0 then
        clipTo(x, dy, w, fitH)
        K.text(desc, x + 3, dy, 3.4, RK.ash, "left", w - 6, nt < NOTE_T + 0.3 and (nt - NOTE_T) / 0.3 or 1)
        unclip()
      end
    end
    K.settle(e)
    -- (the plate)
    if noted then
      local a = min(1, nt / 0.12) * min(1, (NOTE_T - nt) / 0.3)
      local slide = (1 - K.outCubic(nt / 0.24)) * 5
      local nh = max(9.6 + gx * 5, min(room + 0.4, 12.5 + gx * 6))
      local nb = K.R(x + 2.6 + slide, by - 1 - nh, w - 5.2, nh)
      local ok = st.noteTone == "ok"
      K.col(C.black, 0.35 * a)
      K.box("fill", K.R(nb[1] + 0.5, nb[2] + 0.8, nb[3], nb[4]), 0)
      Ck.chamfer(nb, 1.8, ok and V.okDeep or V.noDeep, 0.98 * a, ok and RK.green or RK.crimson, a)
      K.col(ok and RK.green or RK.crimson, a)
      K.box("fill", K.R(nb[1] + 0.4, nb[2] + 1.9, 0.9, nh - 2.3), 0)
      local is = min(6.4, nh * 0.62)
      icon(st.noteIcon, nb[1] + 2.6 + is / 2, nb[2] + nh / 2, is, RK.white, a)
      local tx = nb[1] + is + 5
      local tw = nb[1] + nb[3] - 2.4 - tx
      -- (in one line where it fits, a little smaller before it's broken in two)
      local fs = 3.6
      if K.width(st.note, fs) > tw then fs = 3.2 end
      if K.width(st.note, fs) <= tw then
        K.bold(st.note, tx, nb[2] + (nh - fs * 1.2 * ts) / 2, fs, RK.white, nil, nil, a)
      else
        K.text(st.note, tx, nb[2] + max(0.5, (nh - 2 * K.lineH(fs) * 1.2) / 2), fs, RK.white, "left", tw, a)
      end
    end
    -- (the tickets towards it: how many of how many over a bar)
    local dn = t - st.denyAt
    local flash = (dn >= 0 and dn < 0.5 and st.noteIcon == "ticket") and (1 - dn / 0.5) or 0
    ticket(x + 3, by + 0.7, 3.2, RK.gunmetal)
    local pt = p.claimed and T("slots.claimed") or progressText(min(tickets, 99999) * 100000 + min(p.cost, 99999))
    local pfs = fit(pt, 3.7, lw - 6, 2.6)
    K.bold(pt, x + 9, by + 0.3 + (3.7 - pfs) * 0.5, pfs, p.claimed and RK.green or (flash > 0.3 and RK.crimson or (can and V.brassHi or RK.ash)))
    local fb = K.R(x + 3, by + rowH - 3.3, lw, 2.3)
    K.col(RK.obsidian)
    K.box("fill", fb, 1.1)
    local f = p.claimed and 1 or min(1, tickets / max(1, p.cost))
    if f > 0 then
      if p.claimed then K.grad(K.R(fb[1], fb[2], fb[3], fb[4]), 1.1, RK.green, V.okDeep)
      else K.grad(K.R(fb[1], fb[2], max(2.3, fb[3] * f), fb[4]), 1.1, can and C.goldTop or V.brass, can and C.goldDark or V.brassDk) end
    end
    K.ring(fb, 1.1, flash > 0 and RK.crimson or RK.slate, flash > 0 and flash or 0.9, 0.25)
    drawButton(x + w - bw - 2.6, by, bw, rowH, p, can, tickets, t)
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
    if host then Hs.step(host) end
    if st.helloAt and t >= st.helloAt then
      st.helloAt = false
      move("hop", "Hop")
    end
    -- (a remark made as the pad moved: said once it has rested; while a bigger line holds, it waits a little)
    if st.remText and t >= st.remAt and host then
      if st.remFor ~= st.cursor then
        st.remText = nil
      elseif Hs.show(host, st.remText, st.remFace, 1) then
        st.say, st.event, st.remEvent, st.remSaid, st.remText, st.remOn = st.remText, st.remNext, st.remNext, t, nil, st.cursor
      elseif t > st.remAt + 2 then
        st.remText = nil
      end
    end
    if st.cursor ~= mv.cursor then
      if mv.cursor then mv.curAt = clock end
      mv.cursor = st.cursor
    end
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local gx = K.textScale() - 1
    local gap = 2.4
    K.themeHold(true)
    if portrait or w < h * 1.15 then
      -- (upright: the vault's mouth on top, the wall under it, the card and Redeem at the foot, by the thumb)
      local sh = max(34, min(58, h * 0.275))
      local ch = max(31, min(44, h * 0.225)) + gx * 22 + K.tap(9 + gx * 3) - (9 + gx * 3)
      drawStage(x, y, w, sh, clock)
      drawWall(x, y + sh + gap, w, h - sh - ch - gap * 2, clock)
      drawCard(x, y + h - ch, w, ch, clock)
    else
      -- (wide: the wall at the left; the vault's mouth over the card at the right)
      local rw = max(76, min(120, w * 0.44))
      local lw = w - rw - gap
      local sh = max(34, min(58, h * 0.53, h - gap - 40 - gx * 30))
      drawWall(x, y, lw, h, clock)
      drawStage(x + lw + gap, y, rw, sh, clock)
      drawCard(x + lw + gap, y + sh + gap, rw, h - sh - gap, clock)
    end
    Ck.particles(clock, body)
    K.themeHold(false)
  end

  -- (opened: the limited ones looked at, the chosen one the dearest the tickets reach, the keeper's hello as the
  -- door swings)
  limitTick(true)
  do
    local have = Sl.tickets()
    for i, p in ipairs(prizes()) do
      if not p.claimed and p.cost <= have then st.cursor = i end
    end
    follow(true)
  end
  st.helloAt = now() + 0.5
  say("hello", "Happy", 2, nil, 0.5)
  return W
end
