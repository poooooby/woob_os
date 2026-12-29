-- Midnight Masquerade: the Casino's Texas Hold'em table (the model is src/casino/holdem.lua, Cs.holdem): no-limit,
-- the player and three guests of the masquerade, Meowscarada dealing.
--
-- The room: a dim backroom at midnight along the table's far side -- a plum wall with a damask, a tall window with
-- the moon in it between crimson curtains, candles in sconces, masks hung on the wall, a string of lights. Under it
-- the oval of blue felt.
--   Meowscarada (the dealer; src/apps/casino_host.lua, words host.holdem.*) stands at the top of the oval on the
-- dealer's stand, the deck beside it: the cards fly out from there. It only comments -- the deal (a spin: Swing),
-- the flop / turn / river, an all-in, the showdown, who took the pot, the player's win or bust, a newcomer, idle --
-- and throws petals over a big pot. Its panel: left of it in the wall (wide), or beside it once it has stepped
-- aside (upright, small).
--   The guests: the model's fourteen (Hd.PEOPLE: a Pokémon each, PMD SpriteCollab's "g<dex>" sprite and "g<dex>_f"
-- portraits). A seat is the guest's face in a bracketed frame (Hs.cam) -- the face follows what it does: a raise
-- Determined / Happy, a careful one's call Worried, a fold Sigh, an all-in Shouting, a win Joyous, a big pot lost
-- Angry / Crying, a bluff shown Surprised --, two cards beside it (backs; turned over at a showdown; gone once
-- folded), a plate with its name, stack and style under it, its chips and what it last did on a small slanted
-- plate in front of it. Where there's the room (wide, and a tall upright window) the guest itself sits in a
-- high-backed chair behind the table's far rim, in the light when it's its turn, dimmed once folded, hopping when
-- it wins, dropping in when it sits down.
--   What they say (words holdem.say.<style>.<event>.<n>; a voice per style: wild cocky, tight cold, loose cheerful
-- and clueless, steady dry): about one action in three and always the big moments (an all-in, a win, a big pot
-- lost, a bad beat, a bluff shown, the player's all-in, the player winning big, sitting down), one guest at a
-- time, in a bubble at its seat -- under it beside the board (wide), in the row under the seats (tall) -- or, where
-- there's no room at the seat (small windows), in the dealer's panel with its face and name. The lines are drawn
-- with the window's own dice by what was DONE, never by a card: they give nothing away. Nothing said changes the
-- game.
--
-- The table: the player at the bottom with their two cards face up, the board's five cards in the middle, dealt
-- one by one, the pot (and side pots) on a plate, rolling to its value. The seat to act is in the table's colour
-- inside a bright rim; a folded one is dimmed. The opponents act one at a time, about 0.6 s each (A or a tap
-- hurries them); bets fly to the pot when a round ends; at a showdown the hands turn over, the winning five lift,
-- the hand's name slams in on a plate, the winner's plate turns gold, the pot goes to them, and a win of the
-- player's is told across the table with coins. The Retro themes keep boxes, pills and rings.
-- The model decides everything; the window only shows it.
--   buttons  the tables: the pad a table, A sit down, B back to the Casino; the player's turn: Left / Right
--            Fold | Check or Call | Raise, Up / Down the raise's amount, SELECT (or R) the next of least / half
--            the pot / the pot / all-in, A does it, B nothing; the others' turns: A hurries, START skips to the
--            hand's end once folded; between hands: A Deal (Left / Right to Leave), B cashes out
--   touch    a table; Fold, Check / Call, Raise, the arrows by the amount, the amount itself (the next step) or
--            Min / 1/2 / Pot / Max; the table to hurry; Skip; Deal, Leave, Rebuy
--
--   window(ctx, env) -> win (hosted by src/apps/casino.lua)
--   win.state: the show's (screen, cursor, focus, amount, mine, ...) and the talk's, for the tests: said (the
--       guests' lines so far), acts (the opponents' actions seen), dSaid (the dealer's lines), talkSeat / talkEvent
--       (the guest's last line), dEvent (the dealer's last), petals (thrown so far)
--   win._test: seams for the tests and the previews -- guest(seat, event, prio) / dealer(event, prio, name) a line
--       now, show(seat | 0, text, face) any words, dice(fn | nil) the talk's own dice, guests / host the hosts,
--       faces, layout (the table's places as last laid out)
-- Hit args 5001..5099. Every sound it plays is queued as it opens (env.prewarm).

local floor, max, min, sin, cos, abs, pi = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi

-- The window runs interpreted, as its model does. A table's draw branches with every seat, card and bubble, and
-- the 32-bit JIT the tests run on kept recording long traces through it and the kit's calls that it couldn't
-- finish ("register coalescing too complex"), a little garbage each try: 1 KB a frame and more while hands were
-- played, where interpreted the same frames read as an idle table's. The draw is a few hundred calls into the
-- kit: nothing the interpreter is slow at.
do
  local jitlib = rawget(_G, "jit")
  if type(jitlib) == "table" and type(jitlib.off) == "function" then jitlib.off(true, true) end
end

local SOUNDS = {
  { 2, { "SE_BALL_TRAY_ENTER", "SE_BALL_TRAY_BALL", "SE_PIN", "SE_BAG_CURSOR", "SE_BALL_CLICK" } },
  { 3, { "SE_CONTEST_HEART", "SE_M_PAY_DAY", "SE_APPLAUSE" } },
  { 4, { "SE_SELECT", "SE_FAILURE", "SE_VEND" } },
}
-- hit args
local A = { TABLE = 5000, CARRY = 5010, CASH = 5011, FOLD = 5021, CALL = 5022, RAISE = 5023, LESS = 5024, MORE = 5025,
            NEXT = 5026, PRESET = 5030, DEAL = 5041, LEAVE = 5042, REBUY = 5043, HURRY = 5050, SKIP = 5051 }
-- the show's timing (seconds)
local PACE = { act = 0.6, mine = 0.4, deal = 0.95, flop = 1.0, street = 0.8, folded = 0.4, show = 1.0, fly = 0.34,
               pay = 0.5, payAt = 0.55, again = 1.1, againFold = 0.4 }
local SEATS = 4
local HANDS = { "holdem.hand.1", "holdem.hand.2", "holdem.hand.3", "holdem.hand.4", "holdem.hand.5", "holdem.hand.6",
                "holdem.hand.7", "holdem.hand.8", "holdem.hand.9", "holdem.hand.10" }
local ACT = { fold = "holdem.act.fold", check = "holdem.act.check", call = "holdem.act.call", bet = "holdem.act.bet",
              raise = "holdem.act.raise", allin = "holdem.act.allin", sb = "holdem.act.blind", bb = "holdem.act.blind" }
local ACT_SE = { fold = "SE_BAG_CURSOR", check = "SE_BALL_CLICK", call = "SE_PIN", bet = "SE_PIN", raise = "SE_PIN",
                 allin = "SE_CONTEST_HEART" }
local PRESETS = { "holdem.min", "holdem.half", "holdem.potBet", "holdem.max" }
local REASON = { money = "reason.holdem.money", seated = "reason.holdem.seated", amount = "reason.holdem.amount",
                 closed = "reason.holdem.closed", other = "reason.holdem.other" }
local HINTS = {
  tables = { { "A", "hint.sit" }, { "B", "hint.casino" } },
  seat = { { "A", "hint.ok" }, { "B", "hint.casino" } },
  turn = { { "A", "hint.ok" }, { "+", "hint.raiseAmount" }, { "SELECT", "hint.preset" } },
  watch = { { "A", "hint.hurry" } },
  folded = { { "A", "hint.hurry" }, { "START", "hint.skip" } },
  over = { { "A", "hint.ok" }, { "B", "hint.cashOut" } },
}
-- its own colours
local C2 = {
  turn = { 120, 236, 255 }, win = { 252, 204, 60 }, plate = { 12, 22, 52 }, slot = { 255, 255, 255, 0.1 },
  fold = { 92, 96, 120 }, check = { 70, 110, 170 }, call = { 54, 128, 220 }, raise = { 214, 52, 76 }, allin = { 236, 170, 30 },
  new = { 60, 170, 110 }, hand = { 40, 50, 86 }, lost = { 236, 120, 130 }, won = { 110, 232, 150 },
  -- (the plates: a seat's, the winner's, the pot's foot, the bar's words by how the hand went)
  plateTop = { 50, 68, 124 }, plateDeep = { 18, 28, 68 }, winTop = { 226, 164, 36 }, winDeep = { 146, 92, 10 },
  potDeep = { 10, 30, 84 }, wonTop = { 56, 186, 108 }, wonDeep = { 20, 112, 62 }, lostTop = { 226, 70, 90 },
  lostDeep = { 140, 24, 48 },
}
local BUB = { fold = C2.fold, check = C2.check, call = C2.call, bet = C2.raise, raise = C2.raise, allin = C2.allin,
              sb = C2.check, bb = C2.check }
-- the room's
local RM = {
  wallTop = { 62, 24, 76 }, wallFoot = { 26, 13, 46 }, panelTop = { 40, 18, 52 }, panelFoot = { 18, 9, 30 },
  gold = { 232, 186, 92 }, goldDim = { 150, 110, 48 }, skyTop = { 12, 16, 56 }, skyFoot = { 64, 50, 132 },
  moon = { 252, 246, 216 }, moonDim = { 222, 212, 180 }, star = { 255, 250, 230 }, frame = { 96, 62, 30 },
  curtain = { 168, 26, 54 }, curtainHi = { 212, 56, 80 }, curtainLo = { 96, 10, 34 }, candle = { 246, 238, 214 },
  flame = { 255, 196, 84 }, lamp = { 255, 178, 84 }, chairTop = { 156, 28, 50 }, chairFoot = { 84, 12, 32 },
  chairIn = { 112, 16, 38 }, wood = { 74, 42, 22 }, woodHi = { 128, 80, 42 }, woodLo = { 40, 22, 12 },
  baize = { 22, 60, 116 }, mask1 = { 236, 196, 96 }, mask2 = { 86, 196, 200 }, mask3 = { 238, 234, 244 },
  plume1 = { 214, 52, 76 }, plume2 = { 150, 100, 240 }, petal = { 255, 128, 176 }, leaf = { 120, 214, 120 },
  light1 = { 255, 214, 110 }, light2 = { 240, 84, 110 }, light3 = { 96, 214, 220 },
}
local LIGHTS = { RM.light1, RM.light2, RM.light3 }
local MASKS = { RM.mask3, RM.mask2, RM.mask1, RM.plume1 }
local PLUMES = { RM.plume2, RM.plume1, RM.plume2, RM.mask1 }
-- a style's colour (the mark on a guest's plate)
local STYLE_C = { wild = { 240, 76, 100 }, tight = { 124, 200, 255 }, loose = { 255, 180, 70 }, steady = { 100, 218, 154 } }
-- a guest's face by what it just did or what just happened to it, per style (PMD portraits' names): `lose` a big pot
-- lost, `out` a small one, `beat` a good hand beaten, `bluff` shown with nothing, `hero` the player's all-in, `big`
-- the player winning big
local FACE = {
  wild = { check = "Normal", call = "Normal", raise = "Happy", fold = "Sigh", allin = "Shouting", win = "Joyous",
           lose = "Angry", out = "Sigh", beat = "Angry", bluff = "Surprised", hero = "Inspired", big = "Angry",
           sit = "Happy", idle = "Normal" },
  tight = { check = "Normal", call = "Worried", raise = "Determined", fold = "Sigh", allin = "Shouting", win = "Joyous",
            lose = "Angry", out = "Sigh", beat = "Stunned", bluff = "Surprised", hero = "Surprised", big = "Worried",
            sit = "Normal", idle = "Normal" },
  loose = { check = "Happy", call = "Happy", raise = "Happy", fold = "Sigh", allin = "Shouting", win = "Joyous",
            lose = "Crying", out = "Sigh", beat = "Crying", bluff = "Surprised", hero = "Surprised", big = "Inspired",
            sit = "Joyous", idle = "Normal" },
  steady = { check = "Normal", call = "Normal", raise = "Determined", fold = "Sigh", allin = "Shouting", win = "Joyous",
             lose = "Crying", out = "Sigh", beat = "Pain", bluff = "Surprised", hero = "Surprised", big = "Happy",
             sit = "Happy", idle = "Normal" },
}
-- the dealer's face for each thing it says, and how long a line that another follows stays
local DFACE = { hello = "Happy", deal = "Normal", flop = "Happy", turn = "Normal", river = "Determined", allin = "Surprised",
                mine = "Inspired", show = "Shouting", take = "Normal", win = "Happy", big = "Joyous", bust = "Worried",
                new = "Happy", rebuy = "Happy", idle = "Normal" }
local PETALS = 26
local TALK_1_IN = 3    -- a guest says something about one action in this many

local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Cs, T = env.K, env.casino, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  local C, Hd = Ck.C, Cs.holdem
  local RK = Ck.ROCKET
  local look = Ck.STAGE.poker
  local W = { title = "Midnight Masquerade", look = look }
  local function session() return ctx.session or (env.session and env.session()) end
  local function se(name) Ck.se(name) end
  local function now() return env.now and env.now() or 0 end
  if env.prewarm then
    for _, group in ipairs(SOUNDS) do pcall(env.prewarm, group[2], group[1]) end
  end
  -- (a hand left on by a window that never closed -- a reset under the Kanto Gear's: settled before anything is
  -- shown, as the other tables do; this window would never step it, and Carry on would sit at it for good)
  if Hd.state().on then Hd.settle(session()) end

  local st = {
    screen = "tables", cursor = 1, focus = 1, amount = 0, mine = false, nextAt = nil, quiet = false,
    dealT = -100, overT = nil, showT = nil, resT = nil, resAmt = 0, resBig = false, resDone = true, sbSeat = 1,
    bubT = { -100, -100, -100, -100 }, boardT = { -100, -100, -100, -100, -100 }, toast = nil,
    cashT = nil, cashAmt = 0, cashTone = "push", note = nil, openT = now(),
    -- (the talk: counts and the last lines, the dealer's last and when, when the next idle word may come)
    said = 0, acts = 0, dSaid = 0, petals = 0, talkSeat = 0, talkEvent = nil, dEvent = nil, dAt = -100, dPrio = 0, idleAt = now() + 9,
  }
  W.state = st
  local mv = {
    lastT = nil, dt = 0, stack = { false, false, false, false }, who = { 0, 0, 0, 0 }, pot = nil,
    betSeen = { 0, 0, 0, 0 }, flyAmt = { 0, 0, 0, 0 }, flyT = { -100, -100, -100, -100 }, amount = nil,
    -- (the pot's last value and when it changed -- it pops --, the presets' thumb)
    potWas = 0, potAt = -100, tab = nil,
    -- (the guests' sprites: sat down at, a win's hop from, an all-in's shake from; the dealer: where it stands,
    -- a bounce from)
    inT = { -100, -100, -100, -100 }, hopT = { -100, -100, -100, -100 }, shakeT = { -100, -100, -100, -100 },
    dealX = nil, dealHop = -100, dim = { 0, 0, 0, 0 },
  }
  -- the table's places, worked out each frame from the body (numbers only)
  local L = {
    x = 0, y = 0, w = 0, h = 0, th = 0, up = false, cols = false, spr = false, one = false, small = false, u = 1, cx = 0,
    barY = 0, barH = 12, fy = 0, fh = 0, R = 0, tier = 0, px = 0.6, dealX = 0, dealFoot = 0, asideX = 0, deckX = 0, deckY = 0,
    cmX = 0, cmY = 0, cmW = 0, cmH = 0, cs = 12, mw = 30, mh = 22, ph = 8.6, ocw = 7.5, och = 10.5, bcw = 12, bch = 17,
    mcw = 15, mch = 21, chipR = 2.3, bandY = 0, bandH = 0,
    mx = { 0, 0, 0, 0 }, my = { 0, 0, 0, 0 }, gx = { 0, 0, 0, 0 }, gfoot = { 0, 0, 0, 0 },
    bx = { 0, 0, 0, 0 }, by = { 0, 0, 0, 0 }, bw = { 60, 24, 24, 24 }, ux = { 0, 0, 0, 0 }, uy = { 0, 0, 0, 0 },
    ual = { 0, 0, 0, 0 }, uw = { 40, 40, 40, 40 }, sbx = { 0, 0, 0, 0 }, sby = { 0, 0, 0, 0 }, sbw = { 0, 0, 0, 0 },
    sbh = { 0, 0, 0, 0 }, sal = { 0, -1, -1, 1 },
    potY = 0, potMost = 100, boardX = 0, boardY = 0, myX = 0, myY = 0, plateW = 40, plateY = 0,
  }
  local toastRec = { text = "", bad = true, t = 0 }
  local function toast(key, bad)
    toastRec.text, toastRec.bad, toastRec.t = T(key), bad == true, now()
    st.toast = toastRec
    se(bad == true and "ui.deny" or "ui.confirm")
  end
  local ticketsText = K.textCache(function(n) return T.f("holdem.tickets", n) end)

  -- ------- the dealer, the guests and what they say (made where the game acts, never in a draw)

  local Hs = env.casinoHs
  local dealer = Hs and Hs.new({ key = "meowscarada", words = "host.holdem", name = "host.name.meowscarada", idle = false })
  -- (a host for each of the model's people: its sprite, its portraits, its style's words; its name for the panel's
  -- tab where its line is shown there)
  local guests, gKind, gWords, gTab = {}, {}, {}, {}
  for k, row in ipairs(Hd.PEOPLE) do
    gKind[k], gWords[k] = row[2], "holdem.say." .. row[2]
    if Hs then
      local g = Hs.new({ key = "g" .. tostring(row[3]), words = gWords[k], name = row[1], idle = false })
      gTab[k], g.name = g.name, nil
      guests[k] = g
    end
  end
  -- (the window's own dice: the talk never draws from the table's)
  local seed = (floor((os.time() % 100000) * 13 + (os.clock() * 1000) % 1000) % 2147483646) + 1
  local function rnd(n)
    seed = (seed * 48271) % 2147483647
    return floor(seed / 2147483647 * n) + 1
  end
  -- a variant of "<words>.<event>.<n>", never one of the last three said for it (with three or fewer: never the last)
  local hist = {}
  local function pick(words, event, arg)
    local prefix = words .. "." .. event .. "."
    local h = hist[prefix]
    if not h then
      local n = 0
      while T.has and T.has(prefix .. (n + 1)) do n = n + 1 end
      h = { n = n, r1 = 0, r2 = 0, r3 = 0 }
      hist[prefix] = h
    end
    local n = h.n
    if n == 0 then return nil end
    local i = rnd(n)
    if n > 1 then
      -- (one said lately: the next along that wasn't)
      for _ = 1, n do
        if i ~= h.r1 and (n <= 3 or (i ~= h.r2 and i ~= h.r3)) then break end
        i = i % n + 1
      end
    end
    h.r3, h.r2, h.r1 = h.r2, h.r1, i
    return T.f(prefix .. i, arg)
  end

  local talk = { host = nil, seat = 0, at = -100, prio = 0 }
  local function guestAt(S, i)
    local k = S.seats[i].person
    if k and k > 0 then return guests[k], k end
    return nil, 0
  end
  -- a guest's face from now on (until the next thing): what it did, what happened to it
  local function mood(S, i, m)
    local g, k = guestAt(S, i)
    if g then g.rest = FACE[gKind[k]][m] or "Normal" end
  end
  -- seat i says its style's line for the event: prio 1 a word in passing, 2 a big moment. One guest at a time: a
  -- word in passing never cuts in on a line just begun
  local function guestSay(S, i, event, prio)
    if st.quiet or not Hs then return false end
    local g, k = guestAt(S, i)
    if not g then return false end
    local t = now()
    prio = prio or 1
    local cur = talk.host
    if cur and cur ~= g and Hs.talking(cur) then
      if prio < talk.prio or (prio < 2 and t - talk.at < 1.3) then return false end
    end
    -- (one panel for everybody: the dealer's line isn't cut short by a word in passing)
    if L.one and dealer and Hs.talking(dealer) and (prio < st.dPrio or (prio < 2 and t - st.dAt < 1.6)) then return false end
    local text = pick(gWords[k], event)
    if not text then return false end
    local face = FACE[gKind[k]][event] or "Normal"
    if not Hs.show(g, text, face, prio) then return false end
    if cur and cur ~= g then Hs.quiet(cur) end
    if L.one and dealer then Hs.quiet(dealer) end
    g.rest = face
    talk.host, talk.seat, talk.at, talk.prio = g, i, t, prio
    st.said, st.talkSeat, st.talkEvent = st.said + 1, i, event
    st.idleAt = t + 10 + rnd(8)
    return true
  end
  local function dealerSay(event, prio, arg, hold)
    if st.quiet or not dealer then return false end
    local t = now()
    prio = prio or 1
    -- (a line showing is cut short only by a bigger one, or by one as big once it has been read)
    if Hs.talking(dealer) and (prio < st.dPrio or (prio < 2 and t - st.dAt < 1.5)
      or (prio == st.dPrio and prio < 3 and t - st.dAt < 1.1)) then return false end
    if L.one and talk.host and Hs.talking(talk.host) and prio < talk.prio then return false end
    local text = pick("host.holdem", event, arg)
    if not text then return false end
    if not Hs.show(dealer, text, DFACE[event] or "Normal", prio, hold) then return false end
    if L.one and talk.host then Hs.quiet(talk.host) end
    st.dAt, st.dPrio, st.dEvent, st.dSaid = t, prio, event, st.dSaid + 1
    st.idleAt = t + 10 + rnd(8)
    return true
  end
  -- lines and faces waiting for their moment (a hand's end is told as its cards turn): a fixed pool
  local Q = {}
  for i = 1, 14 do Q[i] = { on = false, at = 0, seat = 0, m = "", speak = false, prio = 1, arg = nil } end
  local function later(at, seat, m, speak, prio, arg)
    for i = 1, #Q do
      local q = Q[i]
      if not q.on then
        q.on, q.at, q.seat, q.m, q.speak, q.prio, q.arg = true, at, seat, m, speak, prio or 1, arg
        return
      end
    end
  end
  local function clearLater()
    for i = 1, #Q do Q[i].on = false end
  end
  -- Meowscarada's petals (a fixed pool): thrown over a big pot
  local petal = {}
  for i = 1, PETALS do petal[i] = { on = false, x = 0, y = 0, vx = 0, vy = 0, t0 = -100, life = 1, k = i } end
  local function petals(n)
    local t = now()
    local x, y = mv.dealX or L.dealX, L.dealFoot - 14 * L.px
    local made = 0
    for i = 1, PETALS do
      local p = petal[i]
      if not p.on or t - p.t0 > p.life then
        local a = ((i * 0.618 + made * 0.29) % 1) * pi
        local v = 16 + (i * 7 % 15)
        p.on, p.x, p.y, p.vx, p.vy, p.t0, p.life = true, x, y, cos(a) * v * 1.5, -sin(a) * v - 5, t, 1.5 + (i % 4) * 0.22
        made = made + 1
        if made >= n then break end
      end
    end
  end
  -- the dealer's flourish: a bounce; petals too over something big
  local function flourish(big)
    mv.dealHop = now()
    if big then
      petals(big == true and 18 or big)
      st.petals = st.petals + 1
    end
  end
  local function runLater(t)
    for i = 1, #Q do
      local q = Q[i]
      if q.on and t >= q.at then
        q.on = false
        local S = Hd.state()
        if q.seat == 0 then
          if q.m == "petals" then flourish(true)
          else dealerSay(q.m, q.prio, q.arg) end
        elseif S.seated then
          mood(S, q.seat, q.m)
          if q.m == "win" then mv.hopT[q.seat] = t end
          if q.speak then guestSay(S, q.seat, q.m, q.prio) end
        end
      end
    end
  end
  -- (seams, for the tests and the previews: a guest's line, the dealer's, one for later, the guests' hosts)
  local rnd0 = rnd
  W._test = { guest = function(i, event, prio) return guestSay(Hd.state(), i, event, prio) end, dealer = dealerSay,
              later = later, guests = guests, host = dealer, faces = FACE, layout = L,
              dice = function(fn) rnd = fn or rnd0 end,
              -- (any words, for a picture: seat i's, 0 the dealer's)
              show = function(i, text, face)
                if not Hs then return end
                if i == 0 then
                  Hs.show(dealer, text, face or "Happy", 3)
                  st.dAt, st.dPrio = now(), 3
                else
                  local g = guestAt(Hd.state(), i)
                  if g then
                    Hs.show(g, text, face or "Happy", 3)
                    talk.host, talk.seat, talk.at, talk.prio = g, i, now(), 3
                  end
                end
              end }
  -- one of the guests (still in the hand when `inHand`), by the window's dice; 0: none
  local function someGuest(S, inHand)
    local first = rnd(3)
    for k = 0, 2 do
      local i = 2 + (first + k) % 3
      local p = S.seats[i]
      if not inHand or (p.inHand and not p.folded) then return i end
    end
    return 0
  end

  -- ------- the game, advanced from the draw

  local function handOver(S, t, show)
    st.overT, st.showT, st.nextAt, st.mine, st.focus = t, show and t or nil, nil, false, 1
    st.resT, st.resDone = nil, true
    if S.won > 0 then
      st.resT, st.resAmt, st.resDone = t + (show and PACE.show or PACE.payAt), S.won, false
      st.resBig = show or S.won >= S.bb * 10
    elseif not st.quiet then
      se("SE_SELECT")
    end
    -- the faces and the talk, as the cards turn (a hand skipped to its end: the faces at once, nothing said)
    local at = st.quiet and t or t + (show and 0.95 or 0.3)
    local winner = S.winner
    local loser, loserM, loserRank = 0, nil, 0
    for i = 2, SEATS do
      local p = S.seats[i]
      if p.inHand and p.person > 0 then
        if p.won > 0 then
          later(at, i, "win", (not st.quiet) and i == winner, 2)
        elseif show and not p.folded then
          local m, rank = "out", 0
          if p.aggr and p.cat <= 1 then m, rank = "bluff", 3
          elseif p.cat >= 3 then m, rank = "beat", 2
          elseif p.total >= S.bb * 10 then m, rank = "lose", 1 end
          if rank > loserRank then loser, loserM, loserRank = i, m, rank end
          later(at, i, m, false)
        end
      end
    end
    if st.quiet then
      runLater(t)
      return
    end
    local bigWin = S.won > 0 and S.net >= S.bb * 10
    -- (the one who lost it has a word after the winner's; the player's big win: someone says so. Wide, the
    -- player's banner lies over their bubbles' place: once it has gone)
    local lineAt = at + 0.15
    if st.resT and st.resBig and not L.cols then lineAt = st.resT + Ck.RESULT_T - 0.5 end
    if loser > 0 then
      later((winner > 1) and at + 2.3 or lineAt, loser, loserM, true, 2)
    elseif bigWin then
      local i = someGuest(S, false)
      if i > 0 then later(lineAt + 0.35, i, "big", true, 2) end
    end
    -- Meowscarada: the showdown called, then who took it
    if show then
      dealerSay("show", 2, nil, 1.7)
      flourish(false)
    end
    local at2 = t + (show and 1.75 or 0.45)
    if S.busted then
      later(at2 + 0.3, 0, "bust", false, 3)
    elseif S.won > 0 then
      if bigWin then
        later(at2, 0, "big", false, 3)
        later(st.resT or at2, 0, "petals", false)
      elseif show or rnd(2) == 1 then
        later(at2, 0, "win", false, 2)
      end
    elseif winner > 1 and (show or rnd(2) == 1) then
      later(at2, 0, "take", false, 2, T(S.seats[winner].name))
    end
  end
  local function afterStep(S, ev, t)
    local kind = ev.kind
    if kind == "turn" then
      st.nextAt = nil
    elseif kind == "act" then
      local i, action = ev.seat, ev.action
      st.bubT[i] = t
      if not st.quiet then se(ACT_SE[action] or "SE_PIN") end
      st.nextAt = t + (S.seats[1].folded and PACE.folded or PACE.act)
      if i > 1 then
        -- the guest's face; a word about one time in three, an all-in always (and the dealer's after it)
        local m = action == "bet" and "raise" or action
        st.acts = st.acts + 1
        mood(S, i, m)
        if action == "allin" then
          mv.shakeT[i] = t
          guestSay(S, i, "allin", 2)
          if not st.quiet then later(t + 1.0, 0, "allin", false, 2, T(S.seats[i].name)) end
        elseif rnd(TALK_1_IN) == 1 then
          guestSay(S, i, m, 1)
        end
      end
    elseif kind == "street" then
      for b = ev.from, ev.to do st.boardT[b] = st.quiet and t - 1 or t + (b - ev.from) * 0.13 end
      for i = 1, SEATS do
        local p = S.seats[i]
        if not p.folded and not p.allin then
          st.bubT[i] = -100
          if i > 1 then mood(S, i, "idle") end
        end
      end
      if not st.quiet then
        se("SE_BALL_TRAY_BALL")
        if ev.street == "flop" and dealer then Hs.act(dealer, "Swing", true) else flourish(false) end
        if rnd(100) <= (ev.street == "flop" and 70 or (ev.street == "turn" and 45 or 60)) then dealerSay(ev.street, 1) end
      end
      st.nextAt = t + (ev.street == "flop" and PACE.flop or PACE.street)
    else
      handOver(S, t, kind == "showdown")
    end
  end
  local function step(t)
    local S = Hd.state()
    local ev = Hd.step()
    if not ev then
      st.nextAt = nil
      return
    end
    afterStep(S, ev, t)
  end
  local function tick(t)
    if st.screen ~= "table" then return end
    local S = Hd.state()
    if not S.seated then
      st.screen, st.cursor = "tables", 1
      return
    end
    if S.on and st.nextAt and t >= st.nextAt then step(t) end
    local mine = S.on and S.turn == 1 and t - st.dealT > 0.5
    if mine and not st.mine then
      st.focus, st.amount = 2, S.minRaise
      st.nextAt = nil
    end
    st.mine = mine
    if mine then st.amount = max(S.minRaise, min(S.maxRaise, st.amount)) end
    -- (a win told: its coins and its sound when the banner starts)
    if st.resT and not st.resDone and t >= st.resT then
      st.resDone = true
      Ck.burst(L.cx, L.myY, st.resBig and 26 or 8)
      se(st.resAmt >= S.bb * 50 and "SE_APPLAUSE" or "SE_M_PAY_DAY")
    end
    runLater(t)
  end

  -- ------- what the player does

  -- (a press meant for the hand that just ended isn't a Deal: a moment first, longer when cards were shown)
  local function settled()
    return not st.overT or now() - st.overT >= (st.showT and PACE.again or PACE.againFold)
  end
  -- (sitting down, carrying on: everybody's face at rest, nobody mid-word)
  local function fresh(S, t)
    clearLater()
    talk.host, talk.seat, talk.prio = nil, 0, 0
    for i = 2, SEATS do
      local g = guestAt(S, i)
      if g then
        g.rest = "Normal"
        Hs.quiet(g)
      end
      mv.inT[i], mv.hopT[i], mv.shakeT[i] = t + (i - 2) * 0.12, -100, -100
    end
    st.idleAt = t + 9 + rnd(6)
  end
  local function deal()
    if not settled() then return end
    local ok = Hd.deal()
    if not ok then return toast(REASON.other, true) end
    local S = Hd.state()
    local t = now()
    st.dealT, st.nextAt, st.overT, st.showT, st.resT, st.resDone, st.mine = t, t + PACE.deal, nil, nil, nil, true, false
    st.sbSeat = S.sbSeat
    for i = 1, SEATS do st.bubT[i], mv.flyT[i], mv.betSeen[i] = -100, -100, 0 end
    st.bubT[S.sbSeat], st.bubT[S.bbSeat] = t + 0.25, t + 0.33
    for b = 1, 5 do st.boardT[b] = -100 end
    mv.pot = 0
    se("SE_BALL_TRAY_ENTER")
    -- the dealer's spin; everybody's face at rest, the last hand's words over; a newcomer told and saying hello,
    -- else a word for the deal
    clearLater()
    if dealer then
      Hs.act(dealer, "Swing", true)
      Hs.quiet(dealer)
    end
    if talk.host then Hs.quiet(talk.host) end
    st.dPrio, talk.prio = 0, 0
    local newcomer = 0
    for i = 2, SEATS do
      mood(S, i, "idle")
      mv.hopT[i], mv.shakeT[i] = -100, -100
      if S.seats[i].fresh == S.hand and S.hand > 1 then
        newcomer = i
        mv.inT[i] = t
        mood(S, i, "sit")
      end
    end
    if newcomer > 0 then
      dealerSay("new", 2, T(S.seats[newcomer].name))
      later(t + 1.3, newcomer, "sit", true, 2)
    elseif rnd(100) <= 55 then
      dealerSay("deal", 1)
    end
  end
  local function leave()
    local cashed, tickets, bought = Hd.leave(session())
    st.screen, st.cursor, st.nextAt, st.mine = "tables", 1, nil, false
    clearLater()
    if not cashed then return end
    st.cashT, st.cashAmt = now(), cashed
    st.cashTone = cashed > bought and "win" or (cashed == bought and "push" or "lose")
    st.note = tickets and tickets > 0 and ticketsText(tickets) or nil
    if cashed > bought then Ck.burst(L.cx, L.y + L.h * 0.5, 20) end
    se(cashed > 0 and "SE_M_PAY_DAY" or "ui.back")
  end
  local function atTable(hello)
    local S = Hd.state()
    local t = now()
    st.screen, st.focus, st.cashT, st.note = "table", 1, nil, nil
    st.overT, st.showT, st.resT, st.nextAt, st.mine = nil, nil, nil, nil, false
    for k = 1, SEATS do mv.stack[k], mv.betSeen[k], mv.flyT[k], st.bubT[k] = false, 0, -100, -100 end
    mv.pot, mv.dealX = nil, nil
    fresh(S, t)
    -- Meowscarada's welcome, then one of the guests'
    if dealer then
      Hs.quiet(dealer)
      st.dAt, st.dPrio = -100, 0
    end
    if hello then
      dealerSay("hello", 2)
      local i = someGuest(S, false)
      if i > 0 then later(t + 2.2, i, "sit", true, 1) end
    end
  end
  local function sit(i)
    local ok, why = Hd.sit(session(), i)
    if not ok then return toast(REASON[why] or REASON.other, true) end
    atTable(true)
    se("SE_VEND")
  end
  local function carryOn()
    if not Hd.seated() then return end
    atTable(true)
    se("ui.confirm")
  end
  local function rebuy()
    local ok, why = Hd.rebuy(session())
    if not ok then return toast(REASON[why] or REASON.other, true) end
    st.focus = 1
    se("SE_VEND")
    dealerSay("rebuy", 2)
  end
  local function acted(ok, why)
    if not ok then return toast(REASON[why] or REASON.other, true) end
    local S = Hd.state()
    local t = now()
    st.bubT[1], st.mine = t, false
    se(ACT_SE[S.seats[1].last] or "SE_PIN")
    st.nextAt = t + PACE.mine
    -- (the player's all-in: the dealer calls it, one of those still in has a word)
    if S.seats[1].last == "allin" then
      dealerSay("mine", 2)
      flourish(false)
      local i = someGuest(S, true)
      if i > 0 then later(t + 0.8, i, "hero", true, 2) end
    end
  end
  local function fold() acted(Hd.act("fold")) end
  local function call() acted(Hd.act("call")) end
  local function raise()
    local S = Hd.state()
    if not S.canRaise then return toast(REASON.closed, true) end
    acted(Hd.act("raise", st.amount))
  end
  -- the raise's steps: a big blind at a time, bigger ones as it grows (whole chips at every table)
  local function stepOf(S, n)
    local k = n / S.bb
    return S.bb * (k >= 100 and 10 or (k >= 40 and 5 or (k >= 16 and 2 or 1)))
  end
  local function nudge(d)
    local S = Hd.state()
    if not (st.mine and S.canRaise) then return end
    local n, was = st.amount, st.amount
    local s = stepOf(S, d > 0 and n or n - 1)
    if d > 0 then n = floor(n / s) * s + s else n = math.ceil(n / s) * s - s end
    st.amount = max(S.minRaise, min(S.maxRaise, n))
    st.focus = 3
    if st.amount ~= was then se("ui.option") end
  end
  -- least, half the pot, the pot, everything ("the pot": the call, and the pot after it again)
  local function presetOf(S, k)
    if k == 1 then return S.minRaise end
    if k == 4 then return S.maxRaise end
    local after = S.pot + S.toCall
    local n = S.bet + after * (k == 2 and 0.5 or 1)
    n = floor(n / S.sb + 0.5) * S.sb
    return max(S.minRaise, min(S.maxRaise, n))
  end
  local function preset(k)
    local S = Hd.state()
    if not (st.mine and S.canRaise) then return end
    st.amount, st.focus = presetOf(S, k), 3
    se("ui.option")
  end
  local function nextPreset()
    local S = Hd.state()
    if not (st.mine and S.canRaise) then return end
    for k = 1, 4 do
      if presetOf(S, k) > st.amount then return preset(k) end
    end
    preset(1)
  end
  local function moveFocus(d)
    local S = Hd.state()
    local n = st.focus + d
    if n == 3 and not S.canRaise then n = st.focus end
    n = max(1, min(3, n))
    if n ~= st.focus then
      st.focus = n
      se("ui.move")
    end
  end
  local function hurry()
    if st.nextAt then st.nextAt = now() end
  end
  -- (folded: straight to the hand's end)
  local function skip()
    local S = Hd.state()
    if not (S.on and S.seats[1].folded) then return end
    local t = now()
    st.quiet = true
    for _ = 1, 200 do
      if not S.on then break end
      local ev = Hd.step()
      if not ev then break end
      afterStep(S, ev, t)
    end
    st.quiet = false
    se("ui.click")
  end
  -- a word while nothing happens (between hands, the player thinking): the dealer's or a guest's, now and then
  local function chatter()
    if st.screen ~= "table" or not Hs then return end
    local t = now()
    if t < st.idleAt then return end
    local S = Hd.state()
    if not S.seated or (S.on and not st.mine) or (st.overT and t - st.overT < 4)
      or (dealer and Hs.talking(dealer)) or (talk.host and Hs.talking(talk.host)) then
      st.idleAt = t + 2
      return
    end
    st.idleAt = t + 11 + rnd(9)
    if rnd(5) <= 2 then
      dealerSay("idle", 0)
    else
      local i = 1 + rnd(3)
      if not (S.on and S.seats[i].folded) then guestSay(S, i, "idle", 0) end
    end
  end

  local cur
  local function pressed(k) return cur:wasPressed(k) end
  function W.input(input, nav)
    cur = input
    chatter()
    if st.screen == "tables" then
      if pressed("b") then return false end
      local seated = Hd.seated()
      local n = seated and 2 or #Hd.TABLES
      local d = (nav.left or nav.up) and -1 or ((nav.right or nav.down) and 1 or 0)
      if d ~= 0 then
        local c = max(1, min(n, st.cursor + d))
        if c ~= st.cursor then
          st.cursor = c
          se("ui.move")
        end
      elseif pressed("a") then
        if not seated then sit(st.cursor) elseif st.cursor == 1 then carryOn() else leave() end
      end
      return true
    end
    local S = Hd.state()
    if S.on then
      if st.mine then
        if nav.left then moveFocus(-1)
        elseif nav.right then moveFocus(1)
        elseif nav.up then nudge(1)
        elseif nav.down then nudge(-1)
        elseif pressed("select") or pressed("r") then nextPreset()
        elseif pressed("l") then preset(1)
        elseif pressed("a") then
          if st.focus == 1 then fold() elseif st.focus == 2 then call() else raise() end
        end
      elseif pressed("a") then hurry()
      elseif pressed("start") then skip()
      end
      return true   -- (B: never a way out of a hand)
    end
    if pressed("b") then
      leave()
    elseif nav.left or nav.right then
      st.focus = st.focus == 1 and 2 or 1
      se("ui.move")
    elseif pressed("a") or pressed("start") then
      if st.focus == 2 then leave() elseif S.busted then rebuy() else deal() end
    end
    return true
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if st.screen == "tables" then
      if arg == A.CARRY then return carryOn() end
      if arg == A.CASH then return leave() end
      if arg > A.TABLE and arg <= A.TABLE + #Hd.TABLES and not Hd.seated() then
        st.cursor = arg - A.TABLE
        return sit(st.cursor)
      end
      return
    end
    local S = Hd.state()
    if S.on then
      if st.mine then
        if arg == A.FOLD then return fold() end
        if arg == A.CALL then return call() end
        if arg == A.RAISE then return raise() end
        if arg == A.LESS then return nudge(-1) end
        if arg == A.MORE then return nudge(1) end
        if arg == A.NEXT then return nextPreset() end
        if arg > A.PRESET and arg <= A.PRESET + 4 then return preset(arg - A.PRESET) end
        return
      end
      if arg == A.SKIP then return skip() end
      if arg == A.HURRY then return hurry() end
      return
    end
    if arg == A.DEAL then return deal() end
    if arg == A.REBUY then return rebuy() end
    if arg == A.LEAVE then return leave() end
  end

  function W.hints()
    if st.screen == "tables" then return T.list(Hd.seated() and HINTS.seat or HINTS.tables) end
    local S = Hd.state()
    if S.on then
      if st.mine then return T.list(HINTS.turn) end
      return T.list(S.seats[1].folded and HINTS.folded or HINTS.watch)
    end
    return T.list(HINTS.over)
  end

  -- (the head's bulbs race while a hand is being played)
  function W.live() return st.screen == "table" and Hd.state().on end

  -- (closing: a hand on is given up and played out by the model; the stack stays in the save)
  function W.close()
    st.nextAt, st.mine = nil, false
    clearLater()
    Hd.settle(session())
  end

  -- ------- drawing (no tables made here)

  local function G() return K.graphics() end

  -- where everything goes. Wide: the room along the top with the dealer in its middle and the guests in their
  -- chairs (one at the left end, two right of the dealer), each one's seat under it on the felt, the board beside
  -- them. Upright or narrow (`cols`): the seats in three columns along the felt's top, the dealer over them; a tall
  -- one has the guests in their chairs under the dealer's gallery (`spr`) and a row for their bubbles, a small one
  -- neither (`one`: everybody's words in the dealer's panel)
  local function layout(x, y, w, h)
    local up = h > w * 0.8
    local cols = up or w < 180
    local cx = x + w / 2
    L.x, L.y, L.w, L.h, L.up, L.cols, L.cx = x, y, w, h, up, cols, cx
    L.barH = up and K.tap(10) * 2 + 3 or 12
    L.barY = y + h - L.barH + 1.5
    local th = h - L.barH
    L.th = th
    local r = 2.3
    local ph = 8.6
    local fy, fh, u
    if not cols then
      -- the dealer about a quarter of the table's height, on whole pixels; the room as tall as it needs
      local px = Ck.snap(max(11, th * 0.24) / 29)
      local R = max(min(21, th * 0.27), min(th * 0.4, 29 * px + 4.5))
      fy, fh = y + R - 3, th - R + 2.5
      u = max(0.7, min(1.12, (fh - 19.5) / 38, (w / 2 - 69.5) / 30))
      L.u, L.small, L.spr, L.one, L.px, L.R, L.tier = u, false, true, false, px, R, R
      L.bcw, L.bch, L.mcw, L.mch = 12 * u, 17 * u, 15 * u, 21 * u
      local half = (L.bcw * 5 + 6) / 2
      local mw = max(24, min(32, (w / 2 - half - 9.5) / 2))
      local cs = min(12.5, mw * 0.43)
      L.mw, L.cs, L.ph = mw, cs, ph
      L.ocw = min(8, (mw - cs - 2.3) / 2)
      L.och = min(cs, L.ocw * 1.4)
      L.mh = cs + 1 + ph
      -- the seats: the left end, right of the board, the right end
      local my = fy + 3.8
      L.mx[2], L.mx[4] = x + 3.5, x + w - 3.5 - mw
      local base = cx + half + 3
      L.mx[3] = base + max(0, min(8, (L.mx[4] - 3 - mw - base) * 0.4))
      local ty = my + L.mh + 0.9
      -- the middle: the pot under the dealer, the board, the player's cards at the foot
      local spare = max(0, fh - 19.5 - 38 * u)
      L.potY = fy + 7 + spare * 0.3
      L.boardY = L.potY + 8 + spare * 0.3
      L.myY = fy + fh - 1.5 - L.mch
      L.plateY = L.myY + L.mch - 12.5
      for i = 2, SEATS do
        L.my[i], L.gx[i], L.gfoot[i] = my, L.mx[i] + mw / 2, fy + 1.6
        L.bx[i], L.by[i] = L.mx[i] + r + 0.3, ty + 5.2
        L.ux[i], L.uy[i], L.ual[i], L.uw[i] = L.mx[i], ty, -1, mw + 1.5
        L.sby[i], L.sbh[i] = ty + 6.5, L.plateY - 0.8 - (ty + 6.5)
        -- (a low window: no room for two lines under its tag -- its bubble over its own tag while it talks)
        if L.sbh[i] < 12.2 then L.sby[i], L.sbh[i] = ty - 0.3, L.plateY - 0.8 - (ty - 0.3) end
      end
      L.uw[2] = mw + max(0, min(22, cx - half - 3 - L.mx[2] - mw))
      L.uw[4] = mw
      L.sal[2], L.sbx[2], L.sbw[2] = -1, L.mx[2], min(66, cx - half - 2.5 - L.mx[2])
      L.sal[3], L.sbx[3], L.sbw[3] = -1, L.mx[3], min(66, x + w - 3 - L.mx[3])
      L.sal[4], L.sbx[4], L.sbw[4] = 1, L.mx[4] + mw, min(66, L.mx[4] + mw - (cx + half + 2.5))
      L.potMost = 2 * min(cx - (L.mx[2] + mw + 3), L.mx[3] - 3 - cx)
      -- the dealer at the top of the oval; its panel in the wall at its left
      L.dealX, L.asideX, L.dealFoot = cx, cx, fy + 0.8
      L.cmX = L.gx[2] + 11.5
      L.cmW = cx - 16 * px - 3 - L.cmX
      L.cmY = y + 3.4
      L.cmH = fy + 5 - L.cmY
      L.bandY, L.bandH = 0, 0
    else
      local px = Ck.snap(max(13, min(19.5, th * 0.17)) / 29)
      -- (the dealer's part of the room: as tall as the dealer, never too low for a line's panel)
      local tier1 = max(min(19, th * 0.2), 29 * px + 4.5)
      local spr = th >= 138 and w >= 138
      local R = tier1 + (spr and 30 * px + 1.5 or 0)
      fy, fh = y + R - 3, th - R + 2.5
      local cs = spr and 16 or 11
      local band = spr and 14 or 0
      if spr then ph = K.tall() and 11.6 or 10.4 end
      local fixed = 4 + cs + 1 + ph + 6.5 + 1.2 + 1 + 6.4 + 1 + 1.5 + band
      u = max(0.7, min(up and 1.4 or 1, (fh - fixed) / 39.46, w / (K.tall() and 92 or 114)))
      L.u, L.small, L.spr, L.one, L.px, L.R, L.tier = u, u < 1.15, spr, not spr, px, R, tier1
      L.bcw = min(13 * u, (w - 16) / 5)
      L.bch = L.bcw * 1.42
      L.mcw, L.mch = 15 * u, 21 * u
      local col = w / 3
      local mw = max(22, min(spr and 46 or 32, col - 3))
      L.mw, L.cs, L.ph = mw, cs, ph
      L.ocw = min(spr and 10.5 or 9, (mw - cs - 2.3) / 2)
      L.och = min(cs, L.ocw * 1.4)
      L.mh = cs + 1 + ph
      local spare = max(0, fh - fixed - L.bch - L.mch)
      local g = min(K.tall() and 12 or 6, spare / (spr and 5 or 4))
      local my = fy + 4 + (spr and g * 0.5 or 0)
      local ty = my + L.mh + 0.9
      local yy = ty + 5.6 + 1.2 + g
      L.bandY, L.bandH = yy, band
      if spr then yy = yy + band + g end
      L.boardY = yy
      yy = yy + L.bch + 1 + g
      L.potY = yy
      L.myY = fy + fh - 1.5 - L.mch
      L.plateY = L.myY + (L.mch - 12.5) / 2
      for i = 2, SEATS do
        local x0 = x + (i - 2) * col + (col - mw) / 2
        L.mx[i], L.my[i], L.gx[i], L.gfoot[i] = x0, my, x0 + mw / 2, fy + 1.6
        L.bx[i], L.by[i] = x0 + r + 0.3, ty + 5.2
        L.ux[i], L.uy[i], L.ual[i], L.uw[i] = x0, ty, -1, mw + (col - mw) / 2 - 0.5
        L.sby[i], L.sbh[i], L.sbw[i] = yy, band, min(w - 4, 124)
      end
      L.sal[2], L.sbx[2] = -1, x + 2
      L.sal[3], L.sbx[3] = 0, cx
      L.sal[4], L.sbx[4] = 1, x + w - 2
      for i = 2, SEATS do L.sby[i] = L.bandY end
      L.potMost = w - 8
      -- the dealer over the middle seat (a tall window: on the gallery over the guests); aside for its panel
      L.dealX, L.asideX = cx, x + 2.5 + 16 * px
      L.dealFoot = spr and (y + tier1 - 2.4) or (fy + 0.8)
      L.cmX = L.asideX + 16 * px + 3.5
      L.cmW = x + w - 2 - L.cmX
      L.cmY = y + 3.4
      L.cmH = (spr and (y + tier1 - 3) or (fy - 0.4)) - L.cmY
    end
    L.fy, L.fh, L.chipR = fy, fh, (L.small and cols) and 1.9 or r
    L.deckX, L.deckY = cx + 13 * L.px + 3.4, L.dealFoot - 5.2
    L.boardX = cx - (L.bcw * 5 + 6) / 2
    L.myX = cx - (L.mcw * 2 + 1.5) / 2
    L.plateW = min(L.up and 46 or max(40, min(56, w * 0.2)), x + w - 2 - (L.myX + L.mcw * 2 + 1.5 + 2.5))
    -- the player's, at their cards' left: what they did and their bet under it; wide, the bet on top (narrow: it
    -- stays clear of a guest's bubble beside the board) and what they did by the cards' foot
    L.ux[1], L.ual[1], L.uw[1] = L.myX - 2.5, 1, L.myX - 2.5 - x - 1
    L.bx[1] = L.myX - 2.5 - L.chipR
    if cols then
      L.uy[1], L.by[1], L.bw[1] = L.myY + 0.4, L.myY + L.mch - 1.2, L.myX - 6 - L.chipR * 2 - x
    else
      L.uy[1], L.by[1] = L.myY + L.mch - 6.2, L.myY + min(9, L.mch - 7.5)
      L.bw[1] = max(7, L.myX - 3.7 - L.chipR * 2 - (L.boardX - 1))
    end
    -- (where a guest's words are in the dealer's panel, its name is on the panel's tab)
    for k = 1, #gTab do
      local g = guests[k]
      local name = L.one and gTab[k] or nil
      if g and g.name ~= name then g.name, g.mText = name, nil end
    end
  end

  -- a rolling readout's number: whole small blinds on its way (numbers seen before, mostly: each new one is a
  -- new text), the amount itself once there
  local function rolling(shown, target, q)
    if shown == target then return target end
    return floor(shown / q + 0.5) * q
  end

  -- a word and maybe an amount on one line, centred in b: a button's face
  local function face(b, word, amount, ink, size)
    local fs = size or min((K.tall() and b[4] >= 12) and 5.6 or 4.6, b[4] * 0.5)
    local tw = K.width(word, fs)
    local total = tw + (amount and 1.4 + Ck.moneyW(amount, fs) or 0)
    if total > b[3] - 3 then
      fs = fs * (b[3] - 3) / total
      tw = K.width(word, fs)
      total = tw + (amount and 1.4 + Ck.moneyW(amount, fs) or 0)
    end
    local x0, ty = b[1] + (b[3] - total) / 2, b[2] + (b[4] - fs) / 2 - fs * 0.1
    K.bold(word, x0, ty, fs, ink)
    if amount then Ck.money(amount, x0 + tw + 1.4, ty, fs, ink) end
  end
  local function actButton(b, word, amount, style, focused, arg, off)
    if amount and not off then
      Ck.button(b, " ", style, focused, arg, off)
      face(b, word, amount, style == "gold" and C.cardInk or C.white)
    else
      Ck.button(b, word, style, focused, arg, off)
    end
  end

  -- a word (and an amount) on a slanted plate h tall in two tones, its left at x -> its width. `ink` the
  -- amount's colour (nil: white); `room`: the most it may take (the text made smaller to fit)
  local function wordPlate(word, amount, x, y, h, top, deep, size, ink, room, a)
    local lean = K.retro() and 0 or h * 0.36
    local ww = K.width(word, size)
    local total = ww + (amount and 1.4 + Ck.moneyW(amount, size) or 0)
    if room and total + 5 + lean > room then
      size = size * max(0.5, (room - 5 - lean) / total)
      ww = K.width(word, size)
      total = ww + (amount and 1.4 + Ck.moneyW(amount, size) or 0)
    end
    local w = total + 5 + lean
    Ck.plate(K.R(x, y, w, h), top, deep, lean, a)
    local tx, ty = x + lean * 0.5 + 2.5, y + (h - size) / 2 - size * 0.1
    K.bold(word, tx, ty, size, C.white, nil, nil, a)
    if amount then Ck.money(amount, tx + ww + 1.4, ty, size, ink or C.white) end
    return w
  end
  local function wordPlateW(word, amount, h, size)
    return K.width(word, size) + (amount and 1.4 + Ck.moneyW(amount, size) or 0) + 5 + (K.retro() and 0 or h * 0.36)
  end

  -- a tag: a word (and an amount) on a small slanted plate in the action's colour, popping in (a pill in the
  -- Retro themes); al -1: its left at x, 0: centred on x, 1: its right at x
  local function tag(x, y, al, room, word, amount, c, e)
    if e <= 0 then return end
    local fs = 3.5
    local retro = K.retro()
    local lean = retro and 0 or 2
    local tw = K.width(word, fs)
    local total = tw + (amount and amount > 0 and 1.2 + Ck.moneyW(amount, fs) or 0)
    if total > room - 4 - lean then
      fs = fs * max(0.3, (room - 4 - lean) / total)
      tw = K.width(word, fs)
      total = tw + (amount and amount > 0 and 1.2 + Ck.moneyW(amount, fs) or 0)
    end
    local w = total + 4 + lean
    local bx = al < 0 and x or (al > 0 and x - w or x - w / 2)
    K.rise(e, 1.6)
    local b = K.R(bx, y, w, 5.6)
    if retro then
      K.col(C.black, 0.3)
      K.box("fill", K.R(bx, y + 0.5, w, 5.6), 2.6)
      K.col(c, 0.96)
      K.box("fill", b, 2.6)
      K.ring(b, 2.6, C.white, 0.3, 0.3)
    else
      Ck.plate(b, K.light(c, 0.22), c, lean)
    end
    local ink = c == C2.allin and C.cardInk or C.white
    local tx = bx + 2 + lean * 0.5
    K.bold(word, tx, y + (5.6 - fs) / 2 - fs * 0.1, fs, ink)
    if amount and amount > 0 then Ck.money(amount, tx + tw + 1.2, y + (5.6 - fs) / 2 - fs * 0.1, fs, ink) end
    K.settle(e)
  end

  -- the player's chips and their amount at its left
  local function betAt(x, foot, amount, r, room)
    if amount <= 0 then return end
    local fs = L.small and 3.4 or 3.7
    local mw = Ck.moneyW(amount, fs)
    if room and mw > room then
      fs = fs * room / mw
    end
    Ck.chips(x, foot, r, amount, 4)
    Ck.money(amount, x - r - 1.2, foot - fs - 0.5, fs, C.text, "right")
  end

  -- is this card one of the winner's five?
  local function inBest(S, card)
    if not st.showT or S.winner == 0 then return false end
    local best = S.seats[S.winner].best
    return best[1] == card or best[2] == card or best[3] == card or best[4] == card or best[5] == card
  end
  -- a hole card on its way from the dealer's deck (the k-th of the seat's two)
  local function holeCard(S, i, k, x, y, w, h, card, face_, a, t)
    local order = (i - st.sbSeat) % SEATS + (k - 1) * SEATS
    local e = K.outCubic((t - st.dealT - 0.16 - order * 0.06) / 0.26)
    if e <= 0 then return end
    local sx, sy = L.deckX - w / 2, L.deckY
    Ck.card(sx + (x - sx) * e, sy + (y - sy) * e, w, h, card, face_, a * min(1, e * 3))
  end
  local function winRing(x, y, w, h, t)
    local e = K.outCubic((t - st.showT - 0.55) / 0.3)
    if e > 0 then K.ring(K.R(x - 0.5, y - 0.5, w + 1, h + 1), min(w, h) * 0.14, C2.win, e * (0.75 + 0.25 * K.pulse()), 0.7) end
  end

  -- the dealer's button
  local function dealerAt(cx, cy, r)
    local g = G()
    K.col(C.black, 0.4)
    g.circle("fill", K.X(cx), K.Y(cy + 0.4), r * K.sc)
    K.col(C.cardFace)
    g.circle("fill", K.X(cx), K.Y(cy), r * K.sc)
    K.col(C.goldDark)
    g.setLineWidth(max(1, 0.3 * K.sc))
    g.circle("line", K.X(cx), K.Y(cy), r * K.sc)
    K.bold("D", cx - r, cy - r * 0.72, r * 1.3, C.cardInk, "center", r * 2)
  end

  -- a seat's plate, slanted: a name and a stack (a guest's: its style's mark, the word where there's the room).
  -- The seat to act is in the table's colour inside a bright rim, a light crossing it; the winner's is gold; a
  -- folded one dimmed (the Retro themes: a box, a ring round it)
  local function plate(S, i, x, y, w, h, t, dt)
    local p = S.seats[i]
    local b = K.R(x, y, w, h)
    local turn = S.on and S.turn == i
    local out = S.on and p.folded
    local wins = S.phase == "over" and p.won > 0 and st.overT and t - st.overT > PACE.payAt
    local retro = K.retro()
    local low = h < 10
    local lean = retro and 0 or (low and 1.7 or (L.small and 2 or 2.6))
    if turn then Ck.glow(x + w / 2, y + h / 2, w * 0.8, h * 1.5, C2.turn, 0.35) end
    if wins then Ck.glow(x + w / 2, y + h / 2, w * 0.8, h * 1.5, C2.win, 0.4) end
    local f = K.getFade()
    if out then K.setFade(f * 0.5) end
    if retro then
      K.col(C2.plate, 0.78)
      K.box("fill", b, 2.4)
      Ck.pane(b, 2.4, turn and 0.2 or 0.08, turn and 0.6 or 0.3)
    else
      if turn or wins then
        K.col(turn and C2.turn or C2.win, 0.75 + 0.25 * K.pulse())
        K.slant(K.R(x - 0.8, y - 0.8, w + 1.6, h + 1.6), lean)
      end
      if wins then Ck.plate(b, C2.winTop, C2.winDeep, lean)
      elseif turn then Ck.plate(b, look.plateTop, look.plate, lean)
      else Ck.plate(b, C2.plateTop, C2.plateDeep, lean) end
      if turn or wins then K.shine(K.R(x + lean, y, w - lean * 2, h), turn and 1.8 or 2.4) end
    end
    local dealer_ = S.button == i and (S.on or S.phase == "over")
    local fs = low and 3.5 or (L.small and 3.6 or 3.9)
    -- (a phone at a bigger text size: both lines inside the plate)
    if K.tall() then
      for _ = 1, 8 do if K.lineH(fs) * 2.05 > h then fs = fs - 0.3 end end
    end
    local name = T(p.name)
    local pad = low and 1.6 or 2
    local room = w - pad * 2 - lean - (dealer_ and 4.6 or 0)
    local ns = min(fs, K.fit(name, fs, room))
    if K.width(name, ns) > room then ns = ns * room / K.width(name, ns) end
    K.bold(name, x + pad + lean, y + (low and 0.45 or 1.1) + (fs - ns) * 0.5, ns, (i == 1 and (retro or not (turn or wins))) and C.gold or C.text)
    -- (the stack rolling; a new face: straight to theirs)
    if mv.who[i] ~= p.person or not mv.stack[i] then mv.who[i], mv.stack[i] = p.person, p.stack end
    mv.stack[i] = Ck.roll(mv.stack[i], p.stack, dt)
    local shown = rolling(mv.stack[i], p.stack, S.sb)
    local sx = x + pad + lean * 0.4
    local sy = y + h - fs - (low and 0.95 or 1.4)
    if p.allin and S.on then
      K.bold(T("holdem.act.allin"), sx, sy, fs, C2.allin)
    else
      local mw = Ck.money(shown, sx, sy, fs, out and C.soft or C.white)
      -- (how they play: the style's colour, its word where there's the room)
      local sc = p.kind and STYLE_C[p.kind]
      local left = w - mw - pad * 2 - lean * 1.2 - 1.6
      if sc then
        local g = G()
        local px, py, pr = x + w - pad - lean * 0.6 - 0.9, sy + fs * 0.62, 1.05
        K.col(sc, out and 0.6 or 1)
        g.polygon("fill", K.X(px), K.Y(py - pr), K.X(px + pr), K.Y(py), K.X(px), K.Y(py + pr), K.X(px - pr), K.Y(py))
        if p.style and left > 9 then
          -- (on one line: smaller to fit, left out when it would be too small to read)
          local word = T(p.style)
          local ws = 3
          local ww = K.width(word, ws)
          if ww > left - 3.4 then ws = K.tall() and 0 or ws * (left - 3.4) / ww end
          if ws >= 2.3 then K.text(word, px - pr - 1 - K.width(word, ws), sy + (fs - ws) * 0.62, ws, (turn or wins) and C.text or C.soft) end
        end
      end
    end
    if out then K.setFade(f) end
    if dealer_ then dealerAt(x + w - (low and 2.7 or 3.2), y + (low and 2.6 or 3.2), low and 2 or 2.4) end
    if retro then
      if turn then K.ring(K.R(x - 0.6, y - 0.6, w + 1.2, h + 1.2), 3, C2.turn, 0.75 + 0.25 * K.pulse(), 0.8) end
      if wins then K.ring(K.R(x - 0.6, y - 0.6, w + 1.2, h + 1.2), 3, C2.win, 0.75 + 0.25 * K.pulse(), 0.8) end
    end
  end

  -- a seat's tag: what it did, a newcomer, at the end its hand or its win (a guest's: after its chips, in front
  -- of its seat)
  local function seatTag(S, i, t)
    local p = S.seats[i]
    local x, y, al, room = L.ux[i], L.uy[i], L.ual[i], L.uw[i]
    if i > 1 and p.bet > 0 and S.on then
      local d = L.chipR * 2 + 1.2
      x, room = x + d, room - d
    end
    if S.phase == "over" then
      if not st.overT then return end
      if p.won > 0 then
        local e = K.outBack((t - st.overT - (st.showT and 0.5 or 0.1)) / 0.22)
        tag(x, y, al, room, T("holdem.act.wins"), p.won, C2.allin, e)
      elseif st.showT and p.shown and not p.folded then
        tag(x, y, al, room, T(HANDS[p.cat] or HANDS[1]), 0, C2.hand, K.outBack((t - st.showT - 0.5) / 0.22))
      elseif p.folded then
        tag(x, y, al, room, T(ACT.fold), 0, C2.fold, 1)
      end
      return
    end
    if not S.on then return end
    local e = K.outBack((t - st.bubT[i]) / 0.18)
    if p.folded then
      tag(x, y, al, room, T(ACT.fold), 0, C2.fold, e)
    elseif i > 1 and p.fresh == S.hand and S.hand > 1 and S.phase == "preflop" and (p.last == nil or p.last == "sb" or p.last == "bb") then
      tag(x, y, al, room, T("holdem.act.new"), 0, C2.new, K.outBack((t - st.dealT) / 0.25))
    elseif st.bubT[i] > -50 and ACT[p.last] then
      local amount = (p.last == "check" or p.last == "fold") and 0 or p.lastAmt
      tag(x, y, al, room, T(ACT[p.last]), amount, BUB[p.last], e)
    end
  end

  -- a guest's seat on the felt: its face in a frame (the frame in the table's colour when it's to act), its two
  -- cards beside it (backs; faces at a showdown; none once folded), the plate under them, its chips and its tag
  local function drawSeat(S, i, t, dt)
    local p = S.seats[i]
    local g = guestAt(S, i)
    local x0, y0, cs, mw = L.mx[i], L.my[i], L.cs, L.mw
    local live = S.on or S.phase == "over"
    local out = S.on and p.folded
    local turn = S.on and S.turn == i
    local wins = S.phase == "over" and p.won > 0 and st.overT and t - st.overT > PACE.payAt
    if turn then Ck.glow(x0 + cs / 2, y0 + cs / 2, cs * 1.2, cs * 1.2, C2.turn, 0.4) end
    if wins then Ck.glow(x0 + cs / 2, y0 + cs / 2, cs * 1.2, cs * 1.2, C2.win, 0.45) end
    if g then
      Hs.cam(g, x0, y0, cs, out and 0.5 or 1)
    else
      K.col(RK.slate, 0.9)
      K.box("fill", K.R(x0, y0, cs, cs), 1.2)
    end
    if turn or wins then
      K.ring(K.R(x0 - 0.7, y0 - 0.7, cs + 1.4, cs + 1.4), 1.2, turn and C2.turn or C2.win, 0.75 + 0.25 * K.pulse(), 0.6)
    end
    -- (talking: the voice's three bars at the frame's corner)
    if g and Hs.speaking(g) then
      local gg = G()
      K.col(RK.crimson, 0.95)
      K.box("fill", K.R(x0 + cs - 4.6, y0 - 1.2, 5.4, 3.4), 0.8)
      for k = 0, 2 do
        local bh = 0.7 + 1.5 * (0.5 + 0.5 * sin(t * (17 + k * 5) + k * 2.1))
        K.col(C.white, 0.95)
        gg.rectangle("fill", K.X(x0 + cs - 3.7 + k * 1.35), K.Y(y0 + 1.6 - bh), 0.75 * K.sc, bh * K.sc)
      end
    end
    local cw, ch = L.ocw, L.och
    local kx = x0 + cs + 1.5 + max(0, (mw - cs - 1.5 - cw * 2 - 0.8) / 2)
    local ky = y0 + cs - ch
    if live and p.inHand and not p.folded then
      if p.shown and st.showT then
        local e = K.inOut((t - st.showT - 0.08 * i) / 0.4)
        local a = (S.winner == i or p.won > 0) and 1 or 0.8
        Ck.card(kx, ky, cw, ch, p.c1, e, a)
        Ck.card(kx + cw + 0.8, ky, cw, ch, p.c2, e, a)
        if S.winner == i then
          if inBest(S, p.c1) then winRing(kx, ky, cw, ch, t) end
          if inBest(S, p.c2) then winRing(kx + cw + 0.8, ky, cw, ch, t) end
        end
      else
        holeCard(S, i, 1, kx, ky, cw, ch, 0, 0, 1, t)
        holeCard(S, i, 2, kx + cw + 0.8, ky, cw, ch, 0, 0, 1, t)
      end
    end
    plate(S, i, x0, y0 + cs + 1, mw, L.ph, t, dt)
    if p.bet > 0 then Ck.chips(L.bx[i], L.by[i], L.chipR, p.bet, 4) end
    seatTag(S, i, t)
  end

  -- the player: two cards face up, the plate beside them, the bet and what they did at their left
  local function drawMe(S, t, dt)
    local p = S.seats[1]
    local x, y, cw, ch = L.myX, L.myY, L.mcw, L.mch
    local dealt = (S.on or S.phase == "over") and p.inHand
    if dealt then
      local a = p.folded and 0.4 or 1
      local lift1, lift2 = 0, 0
      if st.showT and S.winner == 1 then
        local e = K.outBack((t - st.showT - 0.55) / 0.3)
        if inBest(S, p.c1) then lift1 = e * 1.6 end
        if inBest(S, p.c2) then lift2 = e * 1.6 end
      end
      holeCard(S, 1, 1, x, y - lift1, cw, ch, p.c1, 1, a, t)
      holeCard(S, 1, 2, x + cw + 1.5, y - lift2, cw, ch, p.c2, 1, a, t)
      if st.showT and S.winner == 1 then
        if lift1 > 0 then winRing(x, y - lift1, cw, ch, t) end
        if lift2 > 0 then winRing(x + cw + 1.5, y - lift2, cw, ch, t) end
      end
    else
      K.ring(K.R(x, y, cw, ch), cw * 0.12, C.white, 0.14, 0.3)
      K.ring(K.R(x + cw + 1.5, y, cw, ch), cw * 0.12, C.white, 0.14, 0.3)
    end
    local px = x + cw * 2 + 1.5 + 2.5
    plate(S, 1, px, L.plateY, L.plateW, 12.5, t, dt)
    betAt(L.bx[1], L.by[1], p.bet, L.chipR, L.bw[1])
    seatTag(S, 1, t)
  end

  -- the pot (and side pots) on its plate, the board's five places
  local function drawMiddle(S, t, dt)
    -- (the pot: every chip in the middle, this round's bets too; side pots, once swept in, told apart)
    local target = S.on and S.pot or 0
    local sides = S.on and S.nPots > 1
    if sides then
      for k = 2, S.nPots do target = target - S.pots[k] end
    end
    if S.phase == "over" and st.overT then
      target = 0
      if t - st.overT < PACE.payAt then
        for i = 1, SEATS do target = target + S.seats[i].won end
      end
    end
    mv.pot = Ck.roll(mv.pot, target, dt)
    local shown = rolling(mv.pot or 0, target, S.sb)
    local y = L.potY
    if mv.potWas ~= target then mv.potWas, mv.potAt = target, t end
    -- (at a showdown the pot's place is the hand's name's a moment later)
    if (S.on or shown > 0) and not (st.showT and t - st.showT > 0.7) then
      local fs, ls = 4.6, 3.6
      local word, sideWord = T("holdem.pot"), T("holdem.side")
      local main = shown
      local r = L.chipR
      local total = wordPlateW(word, main, 6.4, fs)
      if sides then
        for k = 2, S.nPots do total = total + 1.5 + wordPlateW(sideWord, S.pots[k], 5.4, ls + 0.3) end
      end
      -- (too long for its place: everything smaller)
      local most = max(30, L.potMost - r * 2 - 2)
      if total > most then
        local k = most / total
        fs, ls, total = fs * k, ls * k, most
      end
      local x = L.cx - total / 2 + (main > 0 and r + 1 or 0)
      if main > 0 then Ck.chips(x - r - 1.5, y + 5.6, r, main, 4) end
      -- (a value that just changed lifts a little)
      local k = (t - mv.potAt) / 0.25
      local py = y - ((k >= 0 and k < 1) and (1 - k) * (1 - k) * 1.1 or 0)
      x = x + wordPlate(word, main, x, py - 0.2, 6.4, look.plate, C2.potDeep, fs, C.gold)
      if sides then
        for k2 = 2, S.nPots do
          x = x + 1.5 + wordPlate(sideWord, S.pots[k2], x + 1.5, y + 0.4, 5.4, C2.plateTop, C2.plateDeep, ls + 0.3, C.goldTop)
        end
      end
    end
    -- the board
    local cw, ch = L.bcw, L.bch
    for b = 1, 5 do
      local x0 = L.boardX + (b - 1) * (cw + 1.5)
      local card = S.board[b]
      if (S.on or S.phase == "over") and b <= S.nBoard and card > 0 then
        local e = K.outCubic((t - st.boardT[b]) / 0.22)
        if e > 0 then
          local lift, a = 0, 1
          if st.showT then
            if inBest(S, card) then lift = K.outBack((t - st.showT - 0.55) / 0.3) * 1.6
            elseif t - st.showT > 0.55 then a = 0.62 end
          end
          Ck.card(x0, L.boardY - (1 - e) * 5 - lift, cw, ch, card, K.inOut((t - st.boardT[b] - 0.08) / 0.24), a * min(1, e * 2.5))
          if lift > 0 then winRing(x0, L.boardY - lift, cw, ch, t) end
        else
          K.ring(K.R(x0, L.boardY, cw, ch), cw * 0.12, C.white, 0.12, 0.3)
        end
      else
        K.ring(K.R(x0, L.boardY, cw, ch), cw * 0.12, C.white, 0.12, 0.3)
      end
    end
  end

  -- chips on their way: a round's bets to the pot, the pot to whoever won it
  local function drawFlights(S, t)
    local px, py = L.cx, L.potY + 5.6
    for i = 1, SEATS do
      local bet = S.seats[i].bet
      if bet == 0 and mv.betSeen[i] > 0 then mv.flyAmt[i], mv.flyT[i] = mv.betSeen[i], t end
      mv.betSeen[i] = bet
      local k = (t - mv.flyT[i]) / PACE.fly
      if k >= 0 and k < 1 then
        local e = K.outCubic(k)
        Ck.chips(L.bx[i] + (px - L.bx[i]) * e, L.by[i] + (py - L.by[i]) * e, L.chipR, mv.flyAmt[i], 4)
      end
      if S.phase == "over" and st.overT and S.seats[i].won > 0 then
        local k2 = (t - st.overT - PACE.payAt) / PACE.pay
        if k2 >= 0 and k2 < 1 then
          local e = K.inOut(k2)
          Ck.chips(px + (L.bx[i] - px) * e, py + (L.by[i] - py) * e, L.chipR, S.seats[i].won, 5)
        end
      end
    end
  end

  -- ------- the room

  -- a small four-pointed shape (the damask, a star, a petal): a diamond rx by ry round cx, cy, turned by `turn`
  local function diamond(g, cx, cy, rx, ry, turn)
    local X, Y, sc = K.X(cx), K.Y(cy), K.sc
    if turn then
      local c, s = cos(turn), sin(turn)
      g.polygon("fill", X - s * -ry * sc, Y + c * -ry * sc, X + c * rx * sc, Y + s * rx * sc, X - s * ry * sc, Y + c * ry * sc,
        X - c * rx * sc, Y - s * rx * sc)
    else
      g.polygon("fill", X, Y - ry * sc, X + rx * sc, Y, X, Y + ry * sc, X - rx * sc, Y)
    end
  end
  -- a mask hung on the wall: a domino with two eyes, a plume at one side, a ribbon to its nail
  local function wallMask(g, cx, cy, s, c, plume, flip)
    local sc = K.sc
    local d = flip and -1 or 1
    K.col(RM.goldDim, 0.7)
    g.setLineWidth(max(1, 0.2 * sc))
    g.line(K.X(cx - s * 0.9), K.Y(cy - s * 0.1), K.X(cx), K.Y(cy - s * 1.25), K.X(cx + s * 0.9), K.Y(cy - s * 0.1))
    -- (the plume: three feathers fanned from the brow)
    K.col(plume, 0.95)
    g.polygon("fill", K.X(cx + d * s * 0.55), K.Y(cy - s * 0.2), K.X(cx + d * s * 1.5), K.Y(cy - s * 1.25), K.X(cx + d * s * 0.95), K.Y(cy - s * 0.05))
    K.col(K.light(plume, 0.3), 0.95)
    g.polygon("fill", K.X(cx + d * s * 0.6), K.Y(cy - s * 0.2), K.X(cx + d * s * 1.05), K.Y(cy - s * 1.45), K.X(cx + d * s * 0.85), K.Y(cy - s * 0.15))
    -- (the mask: two lobes and a bridge, the eyes cut out of it)
    K.col(C.black, 0.35)
    g.ellipse("fill", K.X(cx), K.Y(cy + s * 0.22), s * 1.1 * sc, s * 0.55 * sc)
    K.col(c)
    g.ellipse("fill", K.X(cx - s * 0.5), K.Y(cy), s * 0.62 * sc, s * 0.5 * sc)
    g.ellipse("fill", K.X(cx + s * 0.5), K.Y(cy), s * 0.62 * sc, s * 0.5 * sc)
    g.polygon("fill", K.X(cx - s * 0.5), K.Y(cy - s * 0.42), K.X(cx + s * 0.5), K.Y(cy - s * 0.42), K.X(cx + s * 0.32), K.Y(cy + s * 0.3),
      K.X(cx), K.Y(cy + s * 0.56), K.X(cx - s * 0.32), K.Y(cy + s * 0.3))
    K.col(K.light(c, 0.45), 0.8)
    g.ellipse("fill", K.X(cx - s * 0.5), K.Y(cy - s * 0.2), s * 0.42 * sc, s * 0.16 * sc)
    g.ellipse("fill", K.X(cx + s * 0.5), K.Y(cy - s * 0.2), s * 0.42 * sc, s * 0.16 * sc)
    K.col(RM.wallFoot)
    g.ellipse("fill", K.X(cx - s * 0.48), K.Y(cy + s * 0.04), s * 0.3 * sc, s * 0.17 * sc)
    g.ellipse("fill", K.X(cx + s * 0.48), K.Y(cy + s * 0.04), s * 0.3 * sc, s * 0.17 * sc)
  end
  -- a sconce: a brass arm, a candle, its flame and its light on the wall
  local function sconce(g, cx, cy, t, k)
    local sc = K.sc
    local flick = 0.5 + 0.5 * sin(t * 7.3 + k * 2.1) * sin(t * 3.1 + k)
    Ck.glow(cx, cy - 2.6, 11, 9, RM.lamp, 0.2 + 0.05 * flick)
    Ck.glow(cx, cy - 2.8, 4, 4, RM.flame, 0.3 + 0.1 * flick)
    K.col(RM.goldDim)
    g.rectangle("fill", K.X(cx - 0.25), K.Y(cy + 0.4), max(1, 0.5 * sc), 2.2 * sc)
    K.col(RM.gold)
    g.polygon("fill", K.X(cx - 1.7), K.Y(cy - 0.1), K.X(cx + 1.7), K.Y(cy - 0.1), K.X(cx + 1), K.Y(cy + 0.8), K.X(cx - 1), K.Y(cy + 0.8))
    K.col(RM.candle)
    g.rectangle("fill", K.X(cx - 0.42), K.Y(cy - 2.2), 0.84 * sc, 2.2 * sc)
    K.col(RM.flame)
    g.ellipse("fill", K.X(cx), K.Y(cy - 3 - 0.15 * flick), 0.5 * sc, (0.85 + 0.15 * flick) * sc)
    K.col(C.white, 0.8)
    g.ellipse("fill", K.X(cx), K.Y(cy - 2.8), 0.2 * sc, 0.4 * sc)
  end
  -- a string of little lights hung between two points, sagging; every other one twinkling
  local function garland(g, x1, x2, y, sag, t)
    local n = max(3, floor(abs(x2 - x1) / 3.4))
    local sc = K.sc
    K.col(RM.goldDim, 0.45)
    g.setLineWidth(1)
    local lx, ly = x1, y
    for i = 1, n do
      local k = i / n
      local px, py = x1 + (x2 - x1) * k, y + sag * 4 * k * (1 - k)
      g.line(K.X(lx), K.Y(ly), K.X(px), K.Y(py))
      lx, ly = px, py
    end
    for i = 1, n - 1 do
      local k = i / n
      local px, py = x1 + (x2 - x1) * k, y + sag * 4 * k * (1 - k) + 0.5
      local c = LIGHTS[i % 3 + 1]
      local tw = 0.6 + 0.4 * sin(t * 2.2 + i * 1.9)
      Ck.glow(px, py, 2.2, 2.2, c, 0.3 * tw)
      K.col(c, 0.55 + 0.45 * tw)
      g.circle("fill", K.X(px), K.Y(py), 0.48 * sc)
    end
  end
  -- a curtain drawn back at one side of the window: gathered at a gold tie, its folds darker
  local function curtain(g, xo, xi, y, h)
    -- (xo: its outer edge, xi: how far over the window it hangs at the top)
    local tie = y + h * 0.6
    local waist = xo + (xi - xo) * 0.42
    local foot = xo + (xi - xo) * 0.62
    K.col(RM.curtain)
    g.polygon("fill", K.X(xo), K.Y(y), K.X(xi), K.Y(y), K.X(waist), K.Y(tie), K.X(xo), K.Y(tie))
    g.polygon("fill", K.X(xo), K.Y(tie), K.X(waist), K.Y(tie), K.X(foot), K.Y(y + h), K.X(xo), K.Y(y + h))
    K.col(RM.curtainHi, 0.9)
    g.polygon("fill", K.X(xo + (xi - xo) * 0.5), K.Y(y), K.X(xo + (xi - xo) * 0.7), K.Y(y), K.X(xo + (waist - xo) * 0.75), K.Y(tie),
      K.X(xo + (waist - xo) * 0.5), K.Y(tie))
    K.col(RM.curtainLo, 0.9)
    g.polygon("fill", K.X(xo + (xi - xo) * 0.16), K.Y(y), K.X(xo + (xi - xo) * 0.3), K.Y(y), K.X(xo + (waist - xo) * 0.3), K.Y(tie),
      K.X(xo + (waist - xo) * 0.12), K.Y(tie))
    g.polygon("fill", K.X(xo + (waist - xo) * 0.3), K.Y(tie), K.X(xo + (waist - xo) * 0.55), K.Y(tie), K.X(xo + (foot - xo) * 0.5), K.Y(y + h),
      K.X(xo + (foot - xo) * 0.25), K.Y(y + h))
    K.col(RM.gold)
    g.polygon("fill", K.X(xo), K.Y(tie - 0.7), K.X(waist), K.Y(tie - 0.7), K.X(waist), K.Y(tie + 0.7), K.X(xo), K.Y(tie + 0.7))
  end
  -- the window: the midnight sky, the moon and its stars behind gold bars, an arch over it
  local function moonWindow(g, cx, y, ww, wh, t)
    local sc = K.sc
    local arch = min(wh * 0.3, ww * 0.26)
    local x = cx - ww / 2
    -- (the frame's shadow, the sky under the arch and in it)
    K.col(C.black, 0.4)
    g.rectangle("fill", K.X(x - 0.9), K.Y(y + arch), (ww + 1.8) * sc, (wh - arch + 0.6) * sc)
    g.ellipse("fill", K.X(cx), K.Y(y + arch), (ww / 2 + 0.9) * sc, (arch + 0.7) * sc)
    K.col(RM.skyTop)
    g.ellipse("fill", K.X(cx), K.Y(y + arch), ww / 2 * sc, arch * sc)
    K.grad(K.R(x, y + arch, ww, wh - arch), 0, RM.skyTop, RM.skyFoot)
    -- (the moon: off to one side, clear of the dealer's head; its light; a few stars)
    local mr = min(wh * 0.2, ww * 0.11)
    local mx, my = cx + ww * 0.29, y + wh * 0.34
    Ck.glow(mx, my, mr * 3.4, mr * 3.4, RM.moon, 0.2 + 0.03 * sin(t * 0.7))
    Ck.glow(cx, y + wh * 0.7, ww * 0.6, wh * 0.6, RM.skyFoot, 0.2)
    K.col(RM.moon)
    g.circle("fill", K.X(mx), K.Y(my), mr * sc)
    K.col(RM.moonDim, 0.7)
    g.circle("fill", K.X(mx - mr * 0.3), K.Y(my - mr * 0.2), mr * 0.24 * sc)
    g.circle("fill", K.X(mx + mr * 0.34), K.Y(my + mr * 0.3), mr * 0.17 * sc)
    for i = 1, 7 do
      local fx, fy = ((i * 0.37 + 0.11) % 1), ((i * 0.61 + 0.23) % 1)
      local sx, sy = x + 1.5 + fx * (ww - 3), y + arch * 0.6 + fy * (wh - arch) * 0.62
      if abs(sx - mx) > mr * 1.5 or abs(sy - my) > mr * 1.5 then
        K.col(RM.star, 0.35 + 0.45 * (0.5 + 0.5 * sin(t * (1.1 + i * 0.23) + i * 1.7)))
        diamond(g, sx, sy, 0.42, 0.6)
      end
    end
    -- (the bars and the frame)
    K.col(RM.frame)
    local bar = max(1, 0.42 * sc)
    g.rectangle("fill", K.X(x + ww / 3) - bar / 2, K.Y(y + arch * 0.08), bar, (wh - arch * 0.08) * sc)
    g.rectangle("fill", K.X(x + ww * 2 / 3) - bar / 2, K.Y(y + arch * 0.08), bar, (wh - arch * 0.08) * sc)
    g.rectangle("fill", K.X(x), K.Y(y + arch) - bar / 2, ww * sc, bar)
    K.col(RM.gold)
    g.setLineWidth(max(1, 0.5 * sc))
    g.line(K.X(x), K.Y(y + wh), K.X(x), K.Y(y + arch))
    g.line(K.X(x + ww), K.Y(y + wh), K.X(x + ww), K.Y(y + arch))
    local lx, ly = x, y + arch
    for i = 1, 12 do
      local a = pi - pi * i / 12
      local px, py = cx + cos(a) * ww / 2, y + arch - sin(a) * arch
      g.line(K.X(lx), K.Y(ly), K.X(px), K.Y(py))
      lx, ly = px, py
    end
    K.col(RM.goldDim)
    g.rectangle("fill", K.X(x - 1.2), K.Y(y + wh - 0.2), (ww + 2.4) * sc, 0.9 * sc)
  end

  -- the backroom along the table's far side: the wall and its damask, the window with the moon between its
  -- curtains, sconces and masks where the wall is bare, lights strung along the top, dust in the candlelight.
  -- Cut to its own rect (the Casino's head is right over it)
  local function drawRoom(t)
    local g = G()
    local x, y, w = L.x, L.y, L.w
    local h = L.fy + 3 - y
    local sc = K.sc
    local cx = L.cx
    local sx, sy, sw, sh
    if g.getScissor then sx, sy, sw, sh = g.getScissor() end
    if g.intersectScissor then g.intersectScissor(K.X(x), K.Y(y), w * sc, h * sc) end
    local tier = L.tier
    K.grad(K.R(x, y, w, h), 0, RM.wallTop, RM.wallFoot)
    -- (the damask: a lattice of small diamonds, faint)
    K.col(RM.gold, 0.075)
    local step = 7
    local rows = floor((tier - 2) / step)
    for row = 0, rows do
      local yy = y + 3 + row * step
      local off = (row % 2) * step / 2
      local i = 0
      while off + i * step < w do
        diamond(g, x + 2 + off + i * step, yy, 0.9, 1.35)
        i = i + 1
      end
    end
    -- (the window behind the dealer, the curtains drawn back at its sides, a pelmet over them)
    local ww = max(26, min(54, w * 0.26))
    local wy, wh = y + 2.2, tier - 3.4
    moonWindow(g, cx, wy, ww, wh, t)
    curtain(g, cx - ww / 2 - 4.2, cx - ww / 2 + ww * 0.2, wy - 1.2, wh + 1.6)
    curtain(g, cx + ww / 2 + 4.2, cx + ww / 2 - ww * 0.2, wy - 1.2, wh + 1.6)
    K.col(RM.curtainLo)
    g.rectangle("fill", K.X(cx - ww / 2 - 5.4), K.Y(y), (ww + 10.8) * sc, 2 * sc)
    K.col(RM.curtain)
    for i = 0, 4 do
      g.ellipse("fill", K.X(cx - ww / 2 - 5.4 + (ww + 10.8) * (i + 0.5) / 5), K.Y(y + 1.6), (ww + 10.8) / 10 * sc, 1.9 * sc)
    end
    K.col(RM.gold)
    g.rectangle("fill", K.X(cx - ww / 2 - 5.4), K.Y(y + 1.5), (ww + 10.8) * sc, max(1, 0.35 * sc))
    -- (the bare wall at each side: a sconce, masks where there's the room; the lights strung over them)
    local half = ww / 2 + 6
    for side = -1, 1, 2 do
      local inner = cx + side * half
      local outer = side < 0 and x + 1 or x + w - 1
      local span = abs(outer - inner)
      local mid = (inner + outer) / 2
      local cy = y + min(tier * 0.52, 12)
      if span >= 16 then
        garland(g, inner, outer, y + 1.4, min(2.4, tier * 0.12), t + side)
        if span >= 52 then
          sconce(g, mid, cy + 1.5, t, side + 2)
          wallMask(g, mid - side * span * 0.27, cy, 2.7, side < 0 and RM.mask1 or RM.mask2, side < 0 and RM.plume1 or RM.plume2, side > 0)
          wallMask(g, mid + side * span * 0.27, cy + 0.6, 2.4, RM.mask3, side < 0 and RM.plume2 or RM.plume1, side < 0)
        elseif span >= 30 then
          sconce(g, mid - side * span * 0.2, cy + 1.5, t, side + 2)
          wallMask(g, mid + side * span * 0.2, cy, 2.6, side < 0 and RM.mask1 or RM.mask2, side < 0 and RM.plume1 or RM.plume2, side > 0)
        else
          sconce(g, mid, cy + 1.5, t, side + 2)
        end
      end
    end
    -- (a tall window: the gallery the dealer walks, a rail of dark wood, the panelled wall under it)
    if L.cols and L.spr then
      local gy = y + tier - 2.6
      K.grad(K.R(x, gy + 2.2, w, h - tier + 0.4), 0, RM.panelTop, RM.panelFoot)
      K.col(RM.gold, 0.12)
      local n = max(3, floor(w / 26))
      for i = 0, n - 1 do
        K.ring(K.R(x + 2 + i * (w - 4) / n + 1, gy + 4.4, (w - 4) / n - 2, h - tier - 5), 0.6, RM.gold, 0.16, 0.25)
      end
      K.col(C.black, 0.45)
      g.rectangle("fill", K.X(x), K.Y(gy + 2.2), w * sc, 1.1 * sc)
      K.grad(K.R(x, gy, w, 2.2), 0, RM.woodHi, RM.woodLo)
      K.col(RM.gold, 0.8)
      g.rectangle("fill", K.X(x), K.Y(gy), w * sc, max(1, 0.3 * sc))
    end
    -- (dust in the candlelight)
    for i = 1, 9 do
      local k = (i * 0.137 + t * 0.011 * (1 + i % 3)) % 1
      local dx, dy = x + k * w, y + tier * (0.18 + 0.6 * ((i * 0.31) % 1)) + sin(t * 0.6 + i) * 1.2
      K.col(RM.light1, 0.1 + 0.1 * sin(t * 1.3 + i * 2.2))
      g.circle("fill", K.X(dx), K.Y(dy), 0.3 * sc)
    end
    if sx then g.setScissor(sx, sy, sw, sh) elseif g.setScissor then g.setScissor() end
  end

  -- a guest's chair behind the rim: a high velvet back in a gold frame
  local function chair(g, cx, foot, px)
    local w, h = 23 * px, 26 * px
    local x, y = cx - w / 2, foot - h
    K.col(C.black, 0.35)
    K.box("fill", K.R(x + 0.5, y + 0.6, w, h), 2.4)
    K.grad(K.R(x, y, w, h), 2.4, RM.chairTop, RM.chairFoot)
    K.col(RM.chairIn, 0.9)
    K.box("fill", K.R(x + 1.6, y + 1.6, w - 3.2, h - 1.6), 1.4)
    K.ring(K.R(x, y, w, h), 2.4, RM.gold, 0.85, 0.35)
    K.col(RM.gold)
    g.circle("fill", K.X(x + 1.1), K.Y(y + 0.9), 0.75 * K.sc)
    g.circle("fill", K.X(x + w - 1.1), K.Y(y + 0.9), 0.75 * K.sc)
    K.col(RM.goldDim, 0.8)
    for i = 0, 2 do g.circle("fill", K.X(cx + (i - 1) * w * 0.22), K.Y(y + 4.2), 0.32 * K.sc) end
  end
  -- the guests in their chairs behind the table's far rim (drawn before the table: its rim hides their feet)
  local function drawGuests(S, t)
    if not (L.spr and Hs) then return end
    local g = G()
    local px = L.px
    local sx, sy, sw, sh
    if g.getScissor then sx, sy, sw, sh = g.getScissor() end
    if g.intersectScissor then g.intersectScissor(K.X(L.x), K.Y(L.y), L.w * K.sc, (L.fy + 3 - L.y) * K.sc) end
    for i = 2, SEATS do
      local p = S.seats[i]
      local h = guestAt(S, i)
      local cx, foot = L.gx[i], L.gfoot[i]
      chair(g, cx, foot, px)
      local dim = K.approach(mv.dim[i], (S.on and p.folded) and 1 or 0, mv.dt, 7)
      mv.dim[i] = dim
      if dim > 0.01 then
        K.col(RM.wallFoot, 0.66 * dim)
        K.box("fill", K.R(cx - 11.5 * px, foot - 26 * px, 23 * px, 26 * px), 2.4)
      end
      if h then
        local turn = S.on and S.turn == i
        local out = S.on and p.folded
        local wins = S.phase == "over" and p.won > 0 and st.overT and t - st.overT > PACE.payAt
        if turn then
          Ck.glow(cx, foot - 12 * px, 20 * px, 22 * px, RM.light1, 0.3 + 0.06 * K.pulse())
        elseif wins then
          Ck.glow(cx, foot - 12 * px, 20 * px, 22 * px, C2.win, 0.3)
        end
        -- (sitting down: dropping in; a win: two hops; an all-in: a shake; folded: sunk a little, dimmed)
        local a, dx, dy = 1 - 0.5 * dim, 0, 1.2 * dim
        local e = (t - mv.inT[i]) / 0.5
        if e < 0 then a = 0
        elseif e < 1 then
          a = a * min(1, e * 2.5)
          dy = dy - (1 - K.outBack(e)) * 9
        end
        local k = (t - mv.hopT[i]) / 0.8
        if k >= 0 and k < 1 then dy = dy - abs(sin(k * pi * 2)) * 3.2 * (1 - k) end
        k = (t - mv.shakeT[i]) / 0.45
        if k >= 0 and k < 1 then dx = sin(k * 38) * 1.1 * (1 - k) end
        if a > 0 then Hs.sprite(h, cx + dx, foot + dy, px, false, a) end
      end
    end
    if sx then g.setScissor(sx, sy, sw, sh) elseif g.setScissor then g.setScissor() end
  end

  -- is a line showing in the dealer's panel (where everybody's words are there: anybody's)?
  local function panelOn()
    if dealer and Hs.alpha(dealer) > 0.01 then return true end
    return L.one and talk.host ~= nil and Hs.alpha(talk.host) > 0.01
  end
  -- Meowscarada at the top of the oval: the dealer's stand with the deck on it, the dealer in a pool of light
  -- (aside while its panel is up, where the panel is beside it), a bounce on a flourish
  local function drawDealer(t, dt)
    if not dealer then return end
    local g = G()
    local px, sc = L.px, K.sc
    local foot = L.dealFoot
    local cx = L.cx
    -- the stand: a half round of dark wood with a brass edge, a pad of baize; the deck at its right
    K.col(C.black, 0.4)
    g.ellipse("fill", K.X(cx), K.Y(foot + 1.1), 17 * px * 1.25 * sc, 3.6 * sc)
    K.col(RM.woodLo)
    g.ellipse("fill", K.X(cx), K.Y(foot + 0.5), 17 * px * 1.2 * sc, 3.3 * sc)
    K.col(RM.wood)
    g.ellipse("fill", K.X(cx), K.Y(foot - 0.1), 17 * px * 1.2 * sc, 3.1 * sc)
    K.col(RM.baize)
    g.ellipse("fill", K.X(cx), K.Y(foot - 0.1), 17 * px * 1.02 * sc, 2.4 * sc)
    K.col(RM.gold, 0.85)
    g.setLineWidth(max(1, 0.3 * sc))
    g.ellipse("line", K.X(cx), K.Y(foot - 0.1), 17 * px * 1.2 * sc, 3.1 * sc)
    local want = (L.cols and panelOn()) and L.asideX or L.dealX
    mv.dealX = mv.dealX and K.approach(mv.dealX, want, dt, 9) or want
    local dx = mv.dealX
    Hs.spot(dx, foot, 15 * px)
    local k = (t - mv.dealHop) / 0.5
    local hop = (k >= 0 and k < 1) and abs(sin(k * pi * 2)) * 2.2 * (1 - k) or 0
    Hs.sprite(dealer, dx, foot - hop, px)
    -- (the deck: three cards' worth, a gold line on the top one)
    local kx, ky, cw, ch = L.deckX - 2.4, L.deckY, 4.8, 6.2
    for i = 2, 0, -1 do
      K.col(i == 0 and C.cardBack or C.cardBackLo)
      K.box("fill", K.R(kx + i * 0.3, ky + i * 0.45, cw, ch), 0.7)
    end
    K.ring(K.R(kx, ky, cw, ch), 0.7, C.white, 0.85, 0.3)
    K.ring(K.R(kx + 0.9, ky + 0.9, cw - 1.8, ch - 1.8), 0.4, C.gold, 0.8, 0.25)
  end
  -- (its petals: pink ones and a leaf now and then, turning as they fall)
  local function drawPetals(t)
    local g = G()
    local sx, sy, sw, sh
    if g.getScissor then sx, sy, sw, sh = g.getScissor() end
    if g.intersectScissor then g.intersectScissor(K.X(L.x), K.Y(L.y), L.w * K.sc, L.h * K.sc) end
    for i = 1, PETALS do
      local p = petal[i]
      if p.on then
        local age = t - p.t0
        if age < 0 or age > p.life then
          p.on = false
        else
          local x = p.x + p.vx * age * (1 - age * 0.25) + sin(age * 4 + p.k) * 1.6
          local y = p.y + p.vy * age + 17 * age * age
          K.col(p.k % 4 == 0 and RM.leaf or RM.petal, min(1, (p.life - age) * 2.2))
          diamond(g, x, y, 0.75, 1.5, age * (3 + p.k % 3) + p.k)
        end
      end
    end
    if sx then g.setScissor(sx, sy, sw, sh) elseif g.setScissor then g.setScissor() end
  end

  -- a line's panel: as wide as its words want, `most` at most -- one line where it fits, else two even ones (all
  -- of `most` when that makes three) -- and as tall as the lines the font makes of it. Worked out when the line or
  -- the room changes and kept (the font's wrap makes a table) -> its width, its height
  local fits = {}
  local function wrapN(h, bw, fs, facePx)
    local f = K.font and K.font(fs * (K.textScale and K.textScale() or 1) * K.sc)
    if not (f and f.getWrap) then return 1 end
    local _, lines = f:getWrap(h.text, max(1, (bw - 6.2 - (facePx and facePx + 1.8 or 0)) * K.sc))
    return type(lines) == "table" and max(1, #lines) or 1
  end
  local function fitPanel(h, most, fs, least, facePx, small)
    local m = fits[h]
    if not m then
      m = { text = false, most = 0, fs = 0, face = 0, named = false, sc = 0, bw = 0, bh = 0, use = fs }
      fits[h] = m
    end
    local face, named = facePx or 0, h.name ~= nil
    if m.text ~= h.text or m.most ~= most or m.fs ~= fs or m.face ~= face or m.named ~= named or m.sc ~= K.sc then
      local pad = 8 + (facePx and facePx + 2.5 or 0)
      local tw = K.width(h.text, fs) * 1.05
      local bw, n
      least = min(least, most)
      if tw + pad <= most then
        bw = max(least, tw + pad)
        n = wrapN(h, bw, fs, facePx)
      else
        bw = max(least, min(most, tw * 0.6 + pad + 2))
        n = wrapN(h, bw, fs, facePx)
        if n > 2 and bw < most then
          bw = most
          n = wrapN(h, bw, fs, facePx)
        end
      end
      -- (three lines: in the smaller size when that saves one)
      local use = fs
      if n > 2 and small then
        local n2 = wrapN(h, bw, small, facePx)
        if n2 < n then n, use = n2, small end
      end
      local bh = n * K.lineH(use) * 1.18 + (named and 6.2 or 4.6)
      if facePx then bh = max(bh, facePx + 4) end
      m.text, m.most, m.fs, m.face, m.named, m.sc, m.bw, m.bh, m.use = h.text, most, fs, face, named, K.sc, bw, bh, use
    end
    return m.bw, m.bh, m.use
  end
  -- what's being said: a guest's bubble at its seat, Meowscarada's panel by it (small windows: one panel, whoever
  -- talks, a guest's face and name in it)
  local function drawSpeech(S, t)
    if not Hs then return end
    local px = L.px
    if L.one then
      -- one panel beside the dealer, who has stepped aside
      local h, guest = dealer, false
      if talk.host and Hs.alpha(talk.host) > 0.01 and (not dealer or talk.at >= st.dAt or Hs.alpha(dealer) <= 0.01) then
        h, guest = talk.host, true
      end
      if not h or Hs.alpha(h) <= 0.01 then return end
      local facePx = guest and max(6, min(10, L.cmH - 5)) or nil
      local bw, bh, fs = fitPanel(h, L.cmW, 3.1, 44, facePx, 2.8)
      local by = L.cmY + max(0, (L.cmH - bh) * 0.4)
      if guest then Hs.bubble(h, K.R(L.cmX, by, bw, bh), nil, nil, fs, 1, facePx)
      else Hs.bubble(h, K.R(L.cmX, by, bw, bh), (mv.dealX or L.asideX) + 9 * px, by + bh * 0.5, fs) end
      return
    end
    -- the guests': under their seats
    for i = 2, SEATS do
      local h = guestAt(S, i)
      -- (in a row they share: the one talking now alone)
      if h and Hs.alpha(h) > 0.01 and (not L.cols or h == talk.host) then
        local bw, bh, fs = fitPanel(h, L.sbw[i], 3.2, 18, nil, 2.9)
        local al = L.sal[i]
        local bx = al < 0 and L.sbx[i] or (al > 0 and L.sbx[i] - bw or L.sbx[i] - bw / 2)
        local by = L.sby[i] + (L.cols and max(0, (L.sbh[i] - bh) * 0.3) or 0)
        Hs.bubble(h, K.R(bx, by, bw, bh), L.mx[i] + L.cs * 0.5, by - 3, fs)
      end
    end
    -- the dealer's: at its left in the wall (wide), beside it on the gallery (tall)
    if dealer and Hs.alpha(dealer) > 0.01 then
      local bw, bh, fs = fitPanel(dealer, L.cmW, 3.3, 40, nil, 3)
      if L.cols then
        local by = L.cmY + max(0, (L.cmH - bh) * 0.4)
        Hs.bubble(dealer, K.R(L.cmX, by, bw, bh), (mv.dealX or L.asideX) + 9 * px, by + bh * 0.5, fs)
      else
        local by = L.cmY + max(0, (min(L.cmH, L.R - 4) - bh) * 0.4)
        Hs.bubble(dealer, K.R(L.cmX + L.cmW - bw, by, bw, bh), L.dealX - 9 * px, by + min(bh * 0.5, 7), fs)
      end
    end
  end

  -- the bar under the table: the player's buttons, the raise's amount; between hands Deal and Leave
  local function drawBar(S, t)
    local x, y, w = L.x, L.barY, L.w
    local rowH, gap = L.up and K.tap(10) or 10, 2
    local y2 = L.up and y + rowH + 1.5 or y
    if S.on then
      local mine = st.mine
      local folded = S.seats[1].folded
      -- the three buttons
      local fw, cw, rw, bx
      local presetsW = 0
      if L.up then
        fw = (w - gap * 2) * 0.28
        cw = (w - gap * 2) * 0.38
        rw = w - gap * 2 - fw - cw
        bx = x
      else
        presetsW = w >= 240 and 66 or 0
        local unit = (w - gap * (presetsW > 0 and 4 or 3) - presetsW) / 174
        fw, cw, rw, bx = 30 * unit, 50 * unit, 38 * unit, x
      end
      local off = not mine
      actButton(K.R(bx, y2, fw, rowH), T("holdem.fold"), nil, "red", mine and st.focus == 1, A.FOLD, off)
      if mine and S.toCall > 0 then
        actButton(K.R(bx + fw + gap, y2, cw, rowH), T(S.toCall >= S.seats[1].stack and "holdem.callAll" or "holdem.call"), S.toCall, "green", st.focus == 2, A.CALL, off)
      else
        actButton(K.R(bx + fw + gap, y2, cw, rowH), T(mine and "holdem.check" or "holdem.call"), nil, "green", mine and st.focus == 2, A.CALL, off)
      end
      local canRaise = mine and S.canRaise
      local word = "holdem.raise"
      if canRaise then
        if st.amount >= S.maxRaise then word = "holdem.allin" elseif S.bet == 0 then word = "holdem.bet" end
      end
      actButton(K.R(bx + fw + cw + gap * 2, y2, rw, rowH), T(word), nil, "gold", mine and st.focus == 3, A.RAISE, not canRaise)
      -- the amount and its steps
      local sx, sy, sw
      if L.up then
        sx, sy = x, y
        presetsW = (w - gap) * 0.54
        sw = w - gap - presetsW
      else
        sx, sy = bx + fw + cw + rw + gap * 3, y
        sw = w - (sx - x) - (presetsW > 0 and presetsW + gap or 0)
      end
      if canRaise then
        mv.amount = Ck.roll(mv.amount, st.amount, mv.dt)
        local sb = K.R(sx, sy, sw, rowH)
        Ck.stepper(sb, rolling(mv.amount, st.amount, S.sb), st.focus == 3)
        local third = sw / 3
        K.addHit(K.R(sx, sy - 1, third, rowH + 2), "win", A.LESS)
        K.addHit(K.R(sx + third, sy - 1, third, rowH + 2), "win", A.NEXT)
        K.addHit(K.R(sx + third * 2, sy - 1, third, rowH + 2), "win", A.MORE)
        if presetsW > 0 then
          -- (Min / 1/2 / Pot / Max: a slanted track, its thumb on the step the amount has reached; glass
          -- buttons in the Retro themes)
          local px = sx + sw + gap
          local at = 1
          for k = 2, 4 do if st.amount >= presetOf(S, k) then at = k end end
          mv.tab = K.approach(mv.tab or at, at, mv.dt, 16)
          local tabs = Ck.tabs(px + 2, sy + 1, presetsW - 4, rowH - 2, 4, mv.tab)
          local pw = tabs and (presetsW - 5) / 4 or (presetsW - 1.5 * 3) / 4
          for k = 1, 4 do
            if tabs then
              local label = T(PRESETS[k])
              local ls = K.fit(label, 4, pw - 1.5)
              local lx, ly = px + 2.5 + (k - 1) * pw, sy + (rowH - ls) / 2 - ls * 0.1
              if abs(mv.tab - k) < 0.5 then K.bold(label, lx, ly, ls, C.white, "center", pw)
              else K.text(label, lx, ly, ls, C.text, "center", pw) end
              K.addHit(K.R(lx, sy, pw, rowH), "win", A.PRESET + k)
            else
              Ck.button(K.R(px + (k - 1) * (pw + 1.5), sy, pw, rowH), T(PRESETS[k]), "glass", false, A.PRESET + k)
            end
          end
        end
      elseif folded then
        local bw = min(46, L.up and w * 0.4 or sw + (presetsW > 0 and presetsW + gap or 0))
        Ck.button(K.R(x + w - bw, sy, bw, rowH), T("holdem.skip"), "glass", false, A.SKIP)
        if L.up then wordPlate(T("holdem.folded"), nil, x + 1, sy + (rowH - 6.4) / 2, 6.4, C2.plateTop, C2.plateDeep, 3.8, nil, w - bw - 3) end
      elseif L.up and not mine then
        local word2 = T("holdem.wait")
        local ww = min(w - 2, wordPlateW(word2, nil, 6.4, 3.8))
        wordPlate(word2, nil, x + (w - ww) / 2, sy + (rowH - 6.4) / 2, 6.4, C2.plateTop, C2.plateDeep, 3.8, nil, w - 2)
      end
      return
    end
    -- between hands
    local bw = L.up and (w - gap) / 2 or min(50, w * 0.22)
    local bx = L.up and x or x + w - bw * 2 - gap
    if S.busted then
      local can = Cs.money(session()) >= S.buy
      actButton(K.R(bx, y2, bw, rowH), T("holdem.rebuy"), S.buy, "gold", st.focus == 1, A.REBUY, not can)
      if not can and st.focus == 1 then Ck.focus(K.R(bx, y2, bw, rowH), 3.2) end
    else
      Ck.button(K.R(bx, y2, bw, rowH), T("holdem.deal"), "gold", st.focus == 1, A.DEAL)
    end
    Ck.button(K.R(bx + bw + gap, y2, bw, rowH), T("holdem.leave"), "glass", st.focus == 2, A.LEAVE)
    -- what the last hand did, or what's played for: on a plate
    local tx, room = x + 1, (L.up and w or bx - x) - 3
    local ph, ps = 6.8, 4
    local ty = y + (rowH - ph) / 2
    if S.busted then
      wordPlate(T("holdem.busted"), nil, tx, ty, ph, C2.lostTop, C2.lostDeep, ps, nil, room)
    elseif S.phase == "over" and S.net ~= 0 then
      local won = S.net > 0
      wordPlate(T(won and "holdem.won" or "holdem.lost"), abs(S.net), tx, ty, ph, won and C2.wonTop or C2.lostTop,
        won and C2.wonDeep or C2.lostDeep, ps + 0.3, C.white, room)
    else
      local pw = wordPlate(T("holdem.blinds"), nil, tx, ty, ph, look.plateTop, look.plate, ps, nil, room * 0.5)
      local fs = 4.4
      local left = room - pw - 2
      local vw = Ck.moneyW(S.sb, fs) + Ck.moneyW(S.bb, fs) + K.width("/", fs) + 2
      if vw > left then fs = fs * left / vw end
      local my = y + (rowH - fs) / 2 - fs * 0.1
      local mx = tx + pw + 2
      mx = mx + Ck.money(S.sb, mx, my, fs, C.text)
      K.text("/", mx + 1, my, fs, C.soft)
      Ck.money(S.bb, mx + 1 + K.width("/", fs) + 1, my, fs, C.text)
    end
  end

  -- the showdown's hand, named on a plate that slams in at the pot's place from the left (gold when it's the
  -- player's), a light crossing it
  local function drawHandName(S, t)
    if not (st.showT and S.phase == "over" and S.winner > 0) then return end
    local k = (t - st.showT - 0.75) / 0.26
    if k <= 0 then return end
    local word = T(HANDS[S.seats[S.winner].cat] or HANDS[1])
    local h = L.small and 6.8 or 8
    local fs = K.fit(word, h * 0.6, L.bcw * 5)
    local retro = K.retro()
    local lean = retro and 0 or h * 0.4
    local w = K.width(word, fs) + 8 + lean
    local a = min(1, k * 3)
    local x = L.cx - w / 2 - (1 - K.outBack(k)) * 22
    local y = L.potY + (6.4 - h) / 2 - 0.9
    local mine = S.winner == 1
    if mine then Ck.glow(L.cx, y + h / 2, w * 0.7, h * 1.8, C2.win, 0.4 * a) end
    local b = K.R(x, y, w, h)
    if retro then
      K.col(mine and C2.winDeep or look.plate, a)
      K.box("fill", b, 0)
      K.ring(b, 0, C.white, 0.5 * a, 0.3)
    else
      K.col(C.white, 0.85 * a)
      K.slant(K.R(x - 0.6, y - 0.6, w + 1.2, h + 1.2), lean)
      Ck.plate(b, mine and C2.winTop or look.plateTop, mine and C2.winDeep or look.plate, lean, a)
      K.shine(K.R(x + lean, y, w - lean * 2, h), 2.2)
    end
    K.bold(word, x, y + (h - fs) / 2 - fs * 0.1, fs, C.white, "center", w, a)
  end

  local function drawTable(body, clock, t, dt)
    local S = Hd.state()
    local x, y, w, h = body[1], body[2], body[3], body[4]
    layout(x, y, w, h)
    drawRoom(t)
    -- (tall: the dealer on its gallery behind the guests; else it stands at the rim, in front of it)
    if L.cols and L.spr then drawDealer(t, dt) end
    drawGuests(S, t)
    local fb = K.R(x, L.fy, w, L.fh - 1)
    Ck.felt(fb, L.up and min(w, L.fh) * 0.2 or min(L.fh * 0.5, 34), C.feltBlue)
    -- (the candles' light on the felt's far side)
    Ck.glow(L.cx, L.fy + 2, w * 0.34, L.fh * 0.36, RM.lamp, 0.07)
    if S.on and not st.mine then K.addHit(K.R(x, y, w, L.th), "win", A.HURRY) end
    if not (L.cols and L.spr) then drawDealer(t, dt) end
    drawMiddle(S, t, dt)
    for i = 2, SEATS do drawSeat(S, i, t, dt) end
    drawMe(S, t, dt)
    drawFlights(S, t)
    drawHandName(S, t)
    drawSpeech(S, t)
    drawPetals(t)
    drawBar(S, t)
    if st.resT and st.resBig and t >= st.resT then
      -- (across the foot of the table, over the player's own cards: the board, the hand's name and the hands
      -- shown stay readable above it)
      if not Ck.result(K.R(x, y + L.th - 28, w, 28), clock, t - st.resT, T("holdem.youWin"), st.resAmt, "win") then st.resT = nil end
    end
  end

  -- a table's card: the blinds and the buy-in, a few chips
  local function tableCard(b, i, focused, can, clock)
    local tb = Hd.TABLES[i]
    local f = K.getFade()
    if not can then K.setFade(f * 0.45) end
    K.shadow(b, 3.4, focused and 1.6 or 0.8, 0.35)
    Ck.pane(b, 3.4, focused and 0.2 or 0.1, focused and 0.5 or 0.3)
    K.col(C.feltBlue, focused and 0.5 or 0.3)
    K.box("fill", b, 3.4)
    if focused then Ck.chosen(b, 3.4) end
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local side = w > h * 1.7   -- (a wide card: the chips at its left, the words beside them)
    local r = side and min(4, h * 0.16) or min(4, w * 0.07, h * 0.09)
    local tx, ty, tw
    if side then
      local cx0 = x + 4 + r
      Ck.chips(cx0, y + h * 0.5 + r * 1.6, r, tb.buy, 5)
      Ck.chips(cx0 + r * 2.3, y + h * 0.5 + r * 1.6, r, tb.bb * 3, 3)
      tx, ty, tw = cx0 + r * 3.6 + 3, y + max(1.5, (h - 21) / 2), x + w - (cx0 + r * 3.6 + 3) - 2
    else
      local foot = y + min(h * 0.4, r * 4.6) + 2
      Ck.chips(x + w / 2 - r * 2.3, foot, r, tb.bb * 3, 3)
      Ck.chips(x + w / 2, foot, r, tb.buy, 5)
      Ck.chips(x + w / 2 + r * 2.3, foot, r, tb.sb * 4, 3)
      tx, ty, tw = x + 2, foot + max(1.5, (y + h - foot - 22) / 2), w - 4
    end
    -- the blinds and the buy-in, each word on a plate: beside its amount in a wide card, over it in a tall one
    local lh, ls, fs, gs, step = 5.2, 3.3, 4.6, 5.4, 8.4
    if side and K.tall() then lh, ls, fs, gs, step = 7, 4.4, 5.8, 6.8, 11 end
    local bw = Ck.moneyW(tb.sb, fs) + Ck.moneyW(tb.bb, fs) + K.width("/", fs) + 2
    if side then
      ty = y + (h - step - (step > 9 and lh or 5.6)) / 2
      local p1 = wordPlate(T("holdem.blinds"), nil, tx, ty, lh, look.plateTop, look.plate, ls)
      local p2 = wordPlate(T("holdem.buyIn"), nil, tx, ty + step, lh, look.plateTop, look.plate, ls)
      local vx = tx + max(p1, p2) + 2
      local left = x + w - 2 - vx
      if bw > left then fs = fs * left / bw end
      local mx = vx + Ck.money(tb.sb, vx, ty + (lh - fs) / 2 - 0.3, fs, C.text)
      K.text("/", mx + 1, ty + (lh - fs) / 2 - 0.3, fs, C.soft)
      Ck.money(tb.bb, mx + 2 + K.width("/", fs), ty + (lh - fs) / 2 - 0.3, fs, C.text)
      local gw = Ck.moneyW(tb.buy, gs)
      if gw > left then gs = gs * left / gw end
      Ck.money(tb.buy, vx, ty + step + (lh - gs) / 2 - 0.3, gs, C.gold)
    else
      ty = ty - 1
      local p1 = wordPlateW(T("holdem.blinds"), nil, lh, ls)
      wordPlate(T("holdem.blinds"), nil, tx + (tw - p1) / 2, ty, lh, look.plateTop, look.plate, ls)
      if bw > tw then fs, bw = fs * tw / bw, tw end
      local mx = tx + (tw - bw) / 2
      mx = mx + Ck.money(tb.sb, mx, ty + 6, fs, C.text)
      K.text("/", mx + 1, ty + 6, fs, C.soft)
      Ck.money(tb.bb, mx + 2 + K.width("/", fs), ty + 6, fs, C.text)
      local p2 = wordPlateW(T("holdem.buyIn"), nil, lh, ls)
      wordPlate(T("holdem.buyIn"), nil, tx + (tw - p2) / 2, ty + 12.2, lh, look.plateTop, look.plate, ls)
      local gw = Ck.moneyW(tb.buy, gs)
      if gw > tw then gs = gs * tw / gw end
      Ck.money(tb.buy, tx + tw / 2, ty + 18.2, gs, C.gold, "center")
    end
    -- (a mask in the card's foot where it has the room: every table its own)
    local free = side and 0 or (y + h - (ty + 24.5))
    if free >= 9 then
      wallMask(G(), x + w / 2, y + h - free / 2 + 0.6, min(3.4, free * 0.3), MASKS[i] or RM.mask1, PLUMES[i] or RM.plume1, i % 2 == 0)
    end
    if not can then K.setFade(f) end
    if focused then Ck.focus(b, 3.4) end
    K.addHit(b, "win", A.TABLE + i)
  end

  local function drawTables(body, clock, t)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    L.cx, L.x, L.y, L.w, L.h = x + w / 2, x, y, w, h
    local seat = Hd.seated()
    local since = t - st.openT
    local head = h > 70 and 9.5 or 0
    if head > 0 then
      -- (Meowscarada's welcome: its face by the title, the masquerade's lights strung over them)
      local title = T(seat and "holdem.yourSeat" or "holdem.choose")
      local cam = dealer and 8.4 or 0
      local hw = min(w - 6 - cam, wordPlateW(title, nil, 7.2, 4.4))
      local x0 = x + (w - hw - cam - (cam > 0 and 1.6 or 0)) / 2
      local gg = G()
      garland(gg, x + 1, x0 - 2, y + 0.8, 1.6, t)
      garland(gg, x0 + cam + hw + 4, x + w - 1, y + 0.8, 1.6, t + 1)
      if dealer then Hs.cam(dealer, x0, y, cam) end
      wordPlate(title, nil, x0 + cam + (cam > 0 and 1.6 or 0), y + 0.6, 7.2, look.plateTop, look.plate, 4.4, nil, w - 6 - cam)
    end
    if seat then
      -- a stack waiting from before
      local tb = Hd.TABLES[seat.table]
      local pw, ph = min(w, 150), min(h - head, 66)
      local b = K.R(x + (w - pw) / 2, y + head + (h - head - ph) / 2, pw, ph)
      K.shadow(b, 3.4, 1, 0.35)
      Ck.pane(b, 3.4, 0.12, 0.35)
      K.col(C.feltBlue, 0.35)
      K.box("fill", b, 3.4)
      local cy = b[2] + 3
      local fs = 4.4
      local word = T("holdem.blinds")
      local lw = wordPlateW(word, nil, 5.6, 3.5)
      local total = lw + 2 + Ck.moneyW(tb.sb, fs) + Ck.moneyW(tb.bb, fs) + K.width("/", fs) + 2
      local mx = b[1] + (pw - total) / 2
      wordPlate(word, nil, mx, cy, 5.6, look.plateTop, look.plate, 3.5)
      mx = mx + lw + 2
      mx = mx + Ck.money(tb.sb, mx, cy + 0.4, fs, C.text)
      K.text("/", mx + 1, cy + 0.4, fs, C.soft)
      Ck.money(tb.bb, mx + 2 + K.width("/", fs), cy + 0.4, fs, C.text)
      -- the chips waiting: their word on a plate, the amount in a well
      local mid = b[2] + (ph - 12) / 2 + 2
      local word2 = T("holdem.yourChips")
      local w2 = wordPlateW(word2, nil, 5.4, 3.4)
      wordPlate(word2, nil, b[1] + (pw - w2) / 2, mid - 7.4, 5.4, C2.plateTop, C2.plateDeep, 3.4)
      local r = 2.6
      local gs = 7.4
      local gw = Ck.moneyW(seat.stack, gs)
      local ww = min(pw - 8, gw + r * 2 + 12)
      Ck.well(K.R(b[1] + (pw - ww) / 2, mid - 0.8, ww, 10), 2.6)
      Ck.chips(b[1] + (pw - ww) / 2 + r + 3, mid + 8, r, seat.stack, 4)
      Ck.money(seat.stack, b[1] + pw / 2 + r, mid + 0.9, gs, C.gold, "center")
      local bw = (pw - 8 - 2) / 2
      local bh = K.tap(11)
      Ck.button(K.R(b[1] + 4, b[2] + ph - 3 - bh, bw, bh), T("holdem.carryOn"), "gold", st.cursor == 1, A.CARRY)
      Ck.button(K.R(b[1] + 4 + bw + 2, b[2] + ph - 3 - bh, bw, bh), T("holdem.cashOut"), "glass", st.cursor == 2, A.CASH)
    else
      local n = #Hd.TABLES
      local across = w > h * 1.1
      local gap = 3
      local held = Cs.money(session())   -- (R-Chips)
      for i = 1, n do
        local e = K.stagger(since, i - 1, 0.05, 0.3)
        local b
        if across then
          local cw = min(86, (w - gap * (n - 1)) / n)
          local x0 = x + (w - cw * n - gap * (n - 1)) / 2
          b = K.R(x0 + (i - 1) * (cw + gap), y + head, cw, min(h - head, 74))
        else
          local ch = min(52, (h - head - gap * (n - 1)) / n)
          b = K.R(x, y + head + (i - 1) * (ch + gap), w, ch)
        end
        K.rise(e, 5)
        tableCard(b, i, st.cursor == i, held >= Hd.TABLES[i].buy, clock)
        K.settle(e)
      end
    end
    -- the sitting counted out
    if st.cashT then
      if not Ck.result(body, clock, t - st.cashT, T("holdem.cashedOut"), st.cashAmt, st.cashTone) then st.cashT, st.note = nil, nil end
      if st.note and st.cashT then
        local nw = min(w - 4, wordPlateW(st.note, nil, 7, 4.2))
        wordPlate(st.note, nil, x + (w - nw) / 2, y + h / 2 + 15.5, 7, C2.winTop, C2.winDeep, 4.2, nil, w - 4)
      end
    end
  end

  function W.draw(body, clock, portrait)
    local t = now()
    mv.dt = mv.lastT and max(0, min(0.1, t - mv.lastT)) or 0
    mv.lastT = t
    tick(t)
    K.themeHold(true)
    if st.screen == "table" then
      drawTable(body, clock, t, mv.dt)
    else
      drawTables(body, clock, t)
    end
    Ck.particles(clock, body)
    K.themeHold(false)
    if st.toast and not K.toast(st.toast, clock, body, C.red, C.green, K.UI.hud) then st.toast = nil end
  end

  return W
end
