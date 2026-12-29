-- Murder's Count: the Casino's blackjack table against the dealer (the model is src/casino/blackjack.lua,
-- Cs.blackjack). Honchkrow deals and talks (src/apps/casino_host.lua): in a pool of light beside the dealer's cards
-- where there's room, else its face in its panel. Over the table, the loft: a dark strip of the room above the felt,
-- two lamps hanging in it, and a rafter (two, one behind the other, where the window is narrow) on which Murkrows
-- keep the count -- Hi-Lo over every card shown since the shoe was fresh -- eight of them at 0, one more for each
-- +1, one fewer for each -1 (none at -8 or below, all 24 perches at +16 or more): a card that turns over sends one
-- flying in from the side (it lands with a little bounce) or off its perch, a beat apart, a feather or two left
-- drifting down. Sitting down finds the shoe already dealt into (Bj.sit), so the flock is any size to start.
--
-- The show: a green felt table. The dealer's hand at the top, the player's below (two after a split: side by
-- side, one over the other when the window is upright or small), each hand's total on a small slanted plate on
-- its edge (a soft one as "7 / 17"; the hand in play's in the table's colour, a bust red, 21 gold; it pops as
-- it changes), the stake as chips beside it, the shoe in the top right corner. Cards slide out of
-- the shoe and turn over as they go; the dealer's hole card stays face down (a short lift when the dealer looks
-- under an Ace or a ten-card) until the player is done, then turns, and the dealer's cards come one at a time.
-- A result slams in over each hand on a slanted plate (Win, Lose, Push, Bust; Blackjack! the biggest, with a
-- light crossing it and sparks), the lost chips leave, the won ones land, and a win is told on the kit's band
-- (over the dealer's cards, or between the rows when upright: never over the player's hands) with a shower
-- of coins. With two hands the one in play lies on a lit pane (Ck.chosen). What a blackjack pays and the
-- dealer's rule are printed on the felt in a gold-lined plate; the stake rolls in its well. The model has
-- decided the round by then; the window only turns the cards, and collects the win when they are shown
-- (closing mid-hand settles it). W.live(): a round is on (the head's bulbs race).
--   buttons  betting and after a round: Left / Right (or Down / Up) the stake, A (or START) Deal -- again at
--            the same stake with one press --, B back to the Casino; a hand: the pad along Hit / Stand /
--            Double / Split (the ones not allowed are passed over), A plays it, B does nothing (never a way
--            to leave a hand, never a stand by mistake)
--   touch    the stake's arrows, Deal; Hit, Stand, Double, Split
--
--   window(ctx, env) -> win (hosted by src/apps/casino.lua)
-- Hit args 4001..4014. Every sound it plays is queued as it opens (env.prewarm).

local floor, max, min, sin, pi = math.floor, math.max, math.min, math.sin, math.pi

local SOUNDS = {
  { 2, { "SE_BAG_CURSOR", "SE_VEND", "SE_BALL_BOUNCE_1" } },
  { 3, { "SE_M_PAY_DAY", "SE_SHINY", "SE_CONTEST_HEART" } },
  { 4, { "SE_SELECT", "SE_FAILURE" } },
}

-- hit args
local STAKE_DOWN, STAKE_UP, DEAL = 4001, 4002, 4003
local BTN = 4010   -- + 1 Hit, 2 Stand, 3 Double, 4 Split
local ACTION = { "hit", "stand", "double", "split" }
local LABEL = { "blackjack.hit", "blackjack.stand", "blackjack.double", "blackjack.split" }
local STYLE = { "green", "red", "gold", "glass" }
local POP = { win = "blackjack.win", lose = "blackjack.lose", push = "blackjack.push", blackjack = "blackjack.blackjack",
              bust = "blackjack.bust" }
local REASON = { money = "reason.blackjack.money", stake = "reason.blackjack.stake", busy = "reason.blackjack.busy",
                 phase = "reason.blackjack.phase", cards = "reason.blackjack.cards" }
local HINTS = {
  bet = { { "A", "hint.deal" }, { "+", "hint.stake" }, { "B", "hint.casino" } },
  play = { { "A", "hint.choose" }, { "+", "hint.move" } },
}

-- the show's timing (seconds)
local GAP = 0.19      -- from one card leaving the shoe to the next
local SLIDE = 0.3     -- a card's way from the shoe
local TURN = 0.26     -- turning over (it starts on the way)
local PEEK = 0.42     -- the dealer's look under the hole card
local BEAT = 0.32     -- between the dealer's cards, and before the results
local SWEEP = 0.26    -- the last round's cards taken away
local AGAIN = 0.35    -- after a round's results before Deal is taken (a press meant for the hand)
-- the layout
local MAXC = 14       -- cards shown in one hand
local CARD_MAX = 40   -- a card's height at most
local BTN_H, BTN2, GAPB = 12, 11, 1.5   -- a button's height in one row, in two; between the two rows
local PILL_H, PILL_Z = 6.4, 5.5         -- a total's pill, the room a row keeps for it
local GAP_MAX = 40    -- between the dealer's row and the player's at most
-- a plain plate's two tones (a total not in play, the prompt), the felt's print, where the sparks round a
-- Blackjack sit (x, y in the plate's half sizes, the twinkle's phase)
local PLATE_TOP, PLATE_DEEP = { 70, 62, 100 }, { 24, 18, 44 }
local PRINT = { 250, 214, 110 }
local SPARKS = { -1.08, -0.9, 0.9, 1.1, -1.05, 1.9, -0.3, 1.5, 3.1, 0.82, 1.2, 4.4, -1.2, 0.7, 5.3, 0.25, -1.6, 2.6 }
-- the rafters: perches (on one beam, or two of half as many where the table's narrow), the flock at a count of 0,
-- a flight, the beat between two; a perched Murkrow's size in its sprite's pixels
local PERCHES, FLOCK0 = 24, 8
local BIRD_W, BIRD_H = 15, 19
local FLY, FLOCK_GAP = 0.75, 0.15
-- the order the perches fill in (spread along both beams: never a clump at one end)
local ORDER = { 4, 17, 9, 22, 1, 14, 7, 20, 11, 24, 3, 16, 6, 19, 12, 13, 2, 21, 8, 15, 5, 23, 10, 18 }
local BEAM_TOP, BEAM_FOOT = { 104, 72, 52 }, { 46, 28, 22 }
local BACK_TOP, BACK_FOOT = { 62, 44, 40 }, { 30, 20, 20 }
local LOFT_TOP, LOFT_FOOT = { 34, 24, 46 }, { 12, 9, 18 }
local LAMP, BRASS, FEATHER = { 255, 196, 110 }, { 196, 150, 70 }, { 76, 84, 150 }
local RIM = { 255, 214, 150 }
local FEATHERS = 14
-- Honchkrow's face for each line
local FACE = { hello = "Normal", deal = "Normal", fresh = "Determined", big = "Inspired", blackjack = "Surprised",
               dealerBlackjack = "Happy", bust = "Happy", dealerBust = "Sigh", win = "Worried", lose = "Happy",
               push = "Normal", double = "Determined", split = "Surprised" }

local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Cs, T = env.K, env.casino, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  local C = Ck.C
  local Bj = Cs.blackjack
  local S = Bj.state()
  local W = { title = "Murder's Count", look = Ck.STAGE.cards }
  local function session() return ctx.session or (env.session and env.session()) end
  local function now() return env.now and env.now() or 0 end
  local se = Ck.se
  if env.prewarm then
    for _, group in ipairs(SOUNDS) do pcall(env.prewarm, group[2], group[1]) end
  end
  -- (a round left open by a window that never closed: settled before anything is shown)
  Bj.settle(session())
  -- the shoe the player sits down at: already dealt into (the count anywhere); Honchkrow
  Bj.sit()
  local Hs = env.casinoHs
  local host = Hs and Hs.new({ key = "honchkrow", words = "host.blackjack", name = "host.name.honchkrow" })
  local function say(event, prio)
    if host then Hs.say(host, event, FACE[event], prio) end
  end
  local function sayLater(event, at, prio)
    if host then Hs.later(host, Hs.pick(host, event), FACE[event], prio or 2, at) end
  end
  -- the flock: each perch's bird (mode 0 none, 1 flying in, 2 perched, 3 flying off; since `at`; from / to `side`)
  local perch = {}
  for i = 1, PERCHES do perch[i] = { mode = 0, at = 0, side = 1 } end
  local flock = { n = 0, nextAt = 0, base = Bj.count() }
  -- (the feathers a flight leaves: a few, used again)
  local feathers, nextFeather = {}, 1
  for i = 1, FEATHERS do feathers[i] = { t0 = -10, x = 0, y = 0, k = 0 } end
  -- (tests: the flock -- perch[i].mode 2 a bird sitting there -- and the count the table shows)
  W.flock = { perch = perch, state = flock }

  -- a result's pill: its colours
  local POP_TOP = { win = C.goldTop, blackjack = C.goldTop, push = C.blue, lose = C.greyTop, bust = C.redTop }
  local POP_FOOT = { win = C.goldDark, blackjack = C.goldDark, push = C.blueDark, lose = C.greyDark, bust = C.redDeep }
  local POP_INK = { win = C.cardInk, blackjack = C.cardInk, push = C.white, lose = C.white, bust = C.white }

  -- what's shown. The phases: "bet" (an empty table), "deal" (the first four cards on their way), "player"
  -- (the buttons), "wait" (a card on its way after a press), "dealer" (the hole card, the dealer's cards, the
  -- beat before the results), "done" (the round on the table, the stake and Deal again)
  local st = {
    phase = "bet", stake = Bj.fit(session(), Bj.last or 100) or Bj.MIN, focus = 1, cols = 4, active = 0,
    readyAt = 0, cardAt = 0, doneAt = 0, endedAt = -10, chipAt = -10, splitAt = -10, sweepAt = -10,
    peekAt = false, resultAt = false, won = 0, natural = false, dealerPop = false,
    popAt = { [0] = false, false, false }, dblAt = { false, false }, toast = nil,
  }
  W.state = st
  -- the cards on the table (0 the dealer's, 1 and 2 the player's hands) and the last round's, being taken
  -- away: two pools made once. A card: when it leaves the shoe, when it starts to turn (false: face down),
  -- where it's heading (eased), where it was last drawn
  local function pool()
    local p = { n = { [0] = 0, 0, 0 } }
    for o = 0, 2 do
      p[o] = {}
      for i = 1, MAXC do p[o][i] = { card = 0, t0 = 0, turnAt = false, x = false, y = false, px = 0, py = 0, face = 0, snd = true } end
    end
    return p
  end
  local cur, old = pool(), pool()
  -- the motion (numbers only), the layout (filled each frame)
  local mv = {
    lastT = false, ch = false, w = 0, h = 0, betting = true, barAt = -10, btn = { 0.4, 0.4, 0.4, 0.4 },
    hx = { [0] = 0, 0, 0 }, hy = { [0] = 0, 0, 0 }, fw = { [0] = 0, 0, 0 }, on = { [0] = false, false, false },
    -- (each total as last shown and when it changed; the stake's number rolling)
    tot = { [0] = false, false, false }, totAt = { [0] = -10, -10, -10 }, stake = false,
  }
  local LOOK = W.look
  local L = {
    two = false, stack = false, barX = 0, barY = 0, barW = 0, fx = 0, fy = 0, fw = 0, fh = 0, ix = 0, iy = 0, iw = 0, ih = 0,
    cw = 14, ch = 20, r = 4, sx = 0, sy = 0, sw = 0, sh = 0, x0 = 0, y0 = 0, stepK = 0.62, gap = 0, bandY = 0,
    hx = { [0] = 0, 0, 0 }, hy = { [0] = 0, 0, 0 }, room = { [0] = 0, 0, 0 }, fan = { [0] = 0, 0, 0 },
  }

  local totalText = K.textCache(function(k)
    if k >= 100 then return tostring(k - 110) .. " / " .. tostring(k - 100) end
    return tostring(k)
  end)

  -- sounds a moment later (the engine plays one at a time): a few kept
  local seLater, seTick = K.soundQueue(3, now, se)

  local toastRec = { text = "", bad = true, t = 0 }
  local function refuse(why)
    toastRec.text, toastRec.bad, toastRec.t = T(REASON[why] or REASON.phase), true, now()
    st.toast = toastRec
    se("ui.deny")
  end

  -- ------- the cards' way

  -- a card leaves the shoe at `at` for a hand -> when it has landed (and turned)
  local function send(o, card, up, at)
    local n = cur.n[o]
    if n >= MAXC then return at end
    n = n + 1
    cur.n[o] = n
    local r = cur[o][n]
    r.card, r.t0, r.turnAt, r.x, r.y, r.snd = card, at, up and at + SLIDE * 0.4 or false, false, false, false
    return at + SLIDE + (up and 0.1 or 0)
  end
  -- the model's cards the table doesn't show yet (a hit, a double, a split's two), one after the other
  local function sync(t)
    for h = 1, S.n do
      local cards = S.hands[h].cards
      while cur.n[h] < #cards and cur.n[h] < MAXC do
        local at = max(t, st.cardAt)
        st.readyAt = max(st.readyAt, send(h, cards[cur.n[h] + 1], true, at))
        st.cardAt = at + GAP
      end
    end
  end
  -- the table cleared: the round on it is taken away (drawn from `old` while it goes)
  local function clearTable(t)
    if cur.n[0] + cur.n[1] + cur.n[2] > 0 then
      cur, old = old, cur
      st.sweepAt = t
    end
    cur.n[0], cur.n[1], cur.n[2] = 0, 0, 0
    st.popAt[0], st.popAt[1], st.popAt[2] = false, false, false
    st.dblAt[1], st.dblAt[2] = false, false
    st.dealerPop, st.resultAt, st.peekAt, st.active = false, false, false, 0
  end

  -- the round decided (the model's done): Honchkrow's line for it made now, shown as the results land
  local function decided()
    if not host or S.phase ~= "dealer" then return end
    local net, ev = S.paid - S.staked, "lose"
    local natural, busts = false, 0
    for i = 1, S.n do
      if S.hands[i].result == "blackjack" then natural = true end
      if S.hands[i].result == "bust" then busts = busts + 1 end
    end
    if natural then ev = "blackjack"
    elseif S.dealerNatural then ev = "dealerBlackjack"
    elseif busts == S.n then ev = "bust"
    elseif net > 0 then ev = S.dealerBust and "dealerBust" or "win"
    elseif net == 0 then ev = "push" end
    st.endText, st.endFace = Hs.pick(host, ev), FACE[ev]
  end

  local function allowed(i)
    local ok, why = Bj.can(ACTION[i], session())
    return ok, (not ok) and why == "money"
  end
  local function refocus()
    local ok, money = allowed(st.focus)
    if not (ok or money) then st.focus = 1 end
  end

  -- the dealer's turn: the hole card turns, then each card the model drew, a beat apart; then the results
  local function beginDealer(t)
    st.phase = "dealer"
    local at = t + 0.3
    cur[0][2].turnAt = at
    seLater("SE_BAG_CURSOR", 0.3)
    at = at + TURN + 0.3
    local d = S.dealer.cards
    for i = 3, #d do at = send(0, d[i], true, at) + BEAT end
    st.doneAt = at
  end
  -- the cards are all shown: the win is collected, each hand's result pops
  local function finishRound(t)
    local s = session()
    Bj.collect(s)
    local net, natural = S.paid - S.staked, false
    for i = 1, S.n do
      local h = S.hands[i]
      if not st.popAt[i] then st.popAt[i] = t end
      if h.result == "blackjack" then natural = true end
      if h.paid > h.stake then Ck.burst(L.hx[i], L.hy[i] + L.ch * 0.4, h.result == "blackjack" and 26 or 14) end
    end
    -- (Honchkrow's line was made when the round was decided: shown now)
    if host and st.endText then
      Hs.show(host, st.endText, st.endFace, 2)
      Hs.act(host, net < 0 and "Pose" or "Nod", true)
      st.endText = nil
    end
    st.dealerPop = S.dealerNatural and "blackjack" or (S.dealerBust and "bust" or false)
    st.popAt[0] = st.dealerPop and t or false
    if net > 0 then
      st.resultAt, st.won, st.natural = t + 0.45, net, natural
      if natural then
        se("SE_SHINY")
        seLater("SE_M_PAY_DAY", 0.45)
      else
        se("SE_M_PAY_DAY")
      end
    elseif net == 0 then
      se("SE_CONTEST_HEART")
    else
      se("SE_BALL_BOUNCE_1")
    end
    st.phase, st.endedAt, st.active = "done", t, 0
    st.stake = Bj.fit(s, st.stake) or Bj.MIN
  end

  -- a perch's place on its beam (the layout's): one rafter, or two (the first half of the perches on the one behind,
  -- half a bird higher, the others between them on the one in front)
  local function beamY(beam)
    local y = L.ry + L.rh - 2.4
    if L.beams == 2 and beam == 1 then y = y - BIRD_H * L.bs / (K.sc or 1) * 0.55 end
    return y
  end
  local function perchAt(i)
    local per = PERCHES / L.beams
    local beam = (L.beams == 1 or i > per) and L.beams or 1
    local step = (L.rw - 8) / (per + (L.beams == 2 and 0.5 or 0))
    local x = L.rx + 4 + step * ((i - 1) % per + 0.5 + ((L.beams == 2 and beam == 2) and 0.5 or 0))
    return x, beamY(beam)
  end
  local function feather(x, y, k)
    local f = feathers[nextFeather]
    nextFeather = nextFeather % FEATHERS + 1
    f.t0, f.x, f.y, f.k = now(), x, y, k
  end
  -- the count as the table shows it: the round's start, and each card face up
  local function shownCount(t)
    local n = flock.base
    for o = 0, 2 do
      for i = 1, cur.n[o] do
        local r = cur[o][i]
        if r.turnAt and t >= r.turnAt + TURN * 0.5 then n = n + Bj.hilo(r.card) end
      end
    end
    return n
  end
  -- birds in or off, a beat apart, till the flock is the count's size
  local function stepFlock(t)
    local want = max(0, min(PERCHES, FLOCK0 + shownCount(t)))
    while flock.n ~= want and t >= flock.nextAt do
      if flock.n < want then
        flock.n = flock.n + 1
        local p = perch[ORDER[flock.n]]
        local x = perchAt(ORDER[flock.n])
        p.mode, p.at, p.side = 1, t, x < L.rx + L.rw / 2 and -1 or 1
      else
        local p = perch[ORDER[flock.n]]
        local x, y = perchAt(ORDER[flock.n])
        flock.n = flock.n - 1
        p.mode, p.at = 3, t
        feather(x - 1, y - 3, 0.3)
        feather(x + 1.5, y - 5, 1.7)
      end
      flock.nextAt = t + FLOCK_GAP
    end
    for i = 1, PERCHES do
      local p = perch[i]
      if (p.mode == 1 or p.mode == 3) and t >= p.at + FLY then
        if p.mode == 1 then
          local x, y = perchAt(i)
          feather(x + 1, y - 4, 2.6)
        end
        p.mode = p.mode == 1 and 2 or 0
      end
    end
  end
  -- (sitting down: the birds already there)
  do
    local want = max(0, min(PERCHES, FLOCK0 + flock.base))
    for k = 1, want do perch[ORDER[k]].mode = 2 end
    flock.n = want
  end
  say("hello", 1)

  W.flock.count = shownCount
  local function advance(t)
    seTick(t)
    stepFlock(t)
    if host then Hs.step(host) end
    for o = 0, 2 do
      for i = 1, cur.n[o] do
        local r = cur[o][i]
        if not r.snd and t >= r.t0 then
          r.snd = true
          se("SE_BAG_CURSOR")
        end
      end
    end
    if st.phase == "deal" or st.phase == "wait" then
      if t >= st.readyAt then
        -- (a bust shows as its card lands)
        for i = 1, S.n do
          if S.hands[i].result == "bust" and not st.popAt[i] then
            st.popAt[i] = t
            se("SE_BALL_BOUNCE_1")
          end
        end
        if S.phase == "player" then
          st.phase, st.active = "player", S.active
          refocus()
        else
          st.active = 0
          beginDealer(t)
        end
      end
    elseif st.phase == "dealer" then
      if t >= st.doneAt then finishRound(t) end
    end
  end

  -- ------- what the player does

  local function stakeIndex(v)
    for i = 1, #Bj.STAKES do
      if Bj.STAKES[i] >= v then return i end
    end
    return #Bj.STAKES
  end
  local function stepStake(d)
    if st.phase ~= "bet" and st.phase ~= "done" then return end
    local t = now()
    local v = Bj.STAKES[stakeIndex(st.stake) + d]
    if not v then return end
    if v > Cs.money(session()) then return refuse("money") end
    st.stake = v
    if st.phase == "done" then
      clearTable(t)
      st.phase = "bet"
    end
    st.chipAt = t
    se("ui.option")
  end

  local function deal()
    if st.phase ~= "bet" and st.phase ~= "done" then return end
    local s, t = session(), now()
    if st.phase == "done" and t < st.endedAt + AGAIN then return end
    local stake = Bj.fit(s, st.stake)
    if not stake then return refuse("money") end
    local ok, why = Bj.deal(s, stake)
    if not ok then return refuse(why) end
    st.stake = stake
    local swept = cur.n[0] > 0
    clearTable(t)
    local at = t + (swept and SWEEP * 0.8 or 0.08)
    send(1, S.hands[1].cards[1], true, at)
    send(0, S.dealer.cards[1], true, at + GAP)
    send(1, S.hands[1].cards[2], true, at + GAP * 2)
    st.readyAt = send(0, S.dealer.cards[2], false, at + GAP * 3) + 0.12
    st.cardAt = at + GAP * 4
    if S.peeked then
      st.peekAt = st.readyAt
      st.readyAt = st.readyAt + PEEK
    end
    st.phase, st.chipAt, st.focus, st.active = "deal", t, 1, 0
    se("SE_VEND")
    -- (the count from here: the round's start; a fresh shoe sends the flock back to its eight)
    flock.base = S.countFrom
    if S.shuffled then say("fresh", 2)
    elseif stake >= 1000 then say("big", 1)
    elseif Cs.rng(3) == 1 then say("deal", 1) end
    if host then Hs.act(host, "Nod", true) end
    decided()
  end

  local function act(i)
    if st.phase ~= "player" then return end
    local s, t = session(), now()
    local h = S.active
    local ok, why = Bj[ACTION[i]](s)
    if not ok then return refuse(why) end
    if i == 3 then say("double", 1) elseif i == 4 then say("split", 1) end
    decided()
    st.cardAt = max(st.cardAt, t)
    if i == 4 then
      -- (the pair's second card becomes the second hand's first, from where it lies)
      local a, b = cur[1][2], cur[2][1]
      b.card, b.t0, b.turnAt, b.x, b.y, b.snd = a.card, a.t0, a.turnAt, a.x, a.y, true
      cur.n[1], cur.n[2] = 1, 1
      st.splitAt, st.cardAt = t, t + 0.16
      se("SE_VEND")
    elseif i == 3 then
      st.dblAt[h], st.cardAt = t, t + 0.16
      se("SE_VEND")
    elseif i == 2 then
      se("ui.confirm")
    end
    sync(t)
    st.phase = "wait"
    advance(t)
  end
  local function press(i)
    if st.phase ~= "player" then return end
    local ok, money = allowed(i)
    if ok then act(i) elseif money then refuse("money") end
  end
  local function moveFocus(d)
    local i = st.focus + d
    local step = d > 0 and 1 or -1
    while i >= 1 and i <= 4 do
      local ok, money = allowed(i)
      if ok or money then
        if i ~= st.focus then
          st.focus = i
          se("ui.move")
        end
        return
      end
      i = i + step
    end
  end

  function W.input(input, nav)
    if host then Hs.tick(host) end
    local p = st.phase
    if p == "bet" or p == "done" then
      if input:wasPressed("b") then return false end
      if nav.left or nav.down then stepStake(-1)
      elseif nav.right or nav.up then stepStake(1)
      elseif input:wasPressed("a") or input:wasPressed("start") then deal() end
      return true
    end
    if p == "player" then
      if nav.left then moveFocus(-1)
      elseif nav.right then moveFocus(1)
      elseif nav.up and st.cols < 4 then moveFocus(-st.cols)
      elseif nav.down and st.cols < 4 then moveFocus(st.cols)
      elseif input:wasPressed("a") then press(st.focus) end
    end
    -- (a hand in play: B is not a way out)
    return true
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if arg == STAKE_DOWN then return stepStake(-1) end
    if arg == STAKE_UP then return stepStake(1) end
    if arg == DEAL then return deal() end
    if arg > BTN and arg <= BTN + 4 and st.phase == "player" then
      local i = arg - BTN
      local ok, money = allowed(i)
      if ok or money then st.focus = i end
      press(i)
    end
  end

  function W.hints()
    if st.phase == "bet" or st.phase == "done" then return T.list(HINTS.bet) end
    return T.list(HINTS.play)
  end

  -- (closed mid-hand: every open hand stands, the dealer plays, the round is paid)
  function W.close()
    Bj.settle(session())
  end
  -- (a round is on, from the deal until it's collected: the sign's bulbs race)
  function W.live() return st.phase ~= "bet" and st.phase ~= "done" end

  -- ------- drawing (no tables made here)

  -- where everything is, from the body: the buttons' bar at the foot (two rows when it's narrow), the felt
  -- over it; on the felt the dealer's row, then the player's (a second one under it for a split when upright)
  local function layout(x, y, w, h, portrait, dt)
    local two = w < 130
    local stack = portrait or w < 150
    L.bh = two and K.tap(BTN2) or BTN_H
    local barH = two and L.bh * 2 + GAPB or BTN_H
    L.two, L.stack = two, stack
    L.barX, L.barY, L.barW = x, y + h - barH, w
    -- (the loft over the table: one rafter of all the perches where the birds fit shoulder to shoulder, else two,
    -- one behind the other; the birds as big as whole pixels allow in about a fifth of the height)
    local sc = K.sc or 1
    local room = h - barH - 2.5
    local beams, bs = 2, 1
    for s1 = 4, 1, -1 do
      local bird = BIRD_H * s1 / sc
      if (w - 8) / PERCHES >= BIRD_W * s1 / sc * 0.62 and bird + 2.5 <= room * 0.21 then beams, bs = 1, s1 break end
      if (w - 8) / (PERCHES / 2) >= BIRD_W * s1 / sc * 0.62 and bird * 1.55 + 2.5 <= room * 0.2 then beams, bs = 2, s1 break end
    end
    local rh = BIRD_H * bs / sc * (beams == 2 and 1.55 or 1) + 2.5
    L.rx, L.ry, L.rw, L.rh, L.beams, L.bs = x, y, w, rh, beams, bs
    local fx, fy, fw, fh = x, y + rh + 1, w, room - rh - 1
    L.fx, L.fy, L.fw, L.fh = fx, fy, fw, fh
    local ix, iy, iw, ih = fx + 4.5, fy + 4, fw - 9, fh - 8
    L.ix, L.iy, L.iw, L.ih = ix, iy, iw, ih
    local hands = cur.n[2] > 0 and 2 or 1
    local rows = (stack and hands == 2) and 3 or 2
    local ch = max(8, min(CARD_MAX, (ih - rows * PILL_Z - (rows - 1) * 1.5) / rows, iw / 5.4 / 0.7))
    -- (a split's third row: the cards shrink to it; a new body: at once)
    if mv.ch and mv.w == w and mv.h == h then ch = K.approach(mv.ch, ch, dt, 12) end
    mv.ch, mv.w, mv.h = ch, w, h
    local cw = ch * 0.7
    local rh = ch + PILL_Z
    local gap = max(0, min(GAP_MAX, (ih - rows * rh) / (rows - 1)))
    local top = iy + max(0, (ih - rows * rh - (rows - 1) * gap) / 2)
    local r = min(4.8, ch * 0.17)
    L.cw, L.ch, L.r, L.gap, L.bandY = cw, ch, r, gap, top + rh
    L.stepK = stack and 0.5 or 0.62
    -- the shoe, in the corner; a card starts under it
    local sw, sh = cw * 0.94, ch * 0.74
    L.sx, L.sy, L.sw, L.sh = ix + iw - sw, iy, sw, sh
    L.x0, L.y0 = L.sx + (sw - cw) / 2, iy + sh - ch * 0.82
    -- the dealer, in the middle of the top
    L.hx[0], L.hy[0], L.room[0] = ix + iw / 2, top, iw - 2 * (sw + 3)
    local side = 4 * r + 6     -- the chips beside a hand: two stacks
    if rows == 3 then
      L.hx[1], L.hx[2] = ix + iw / 2, ix + iw / 2
      L.hy[1], L.hy[2] = top + rh + gap + PILL_Z, top + (rh + gap) * 2 + PILL_Z
      L.room[1] = iw - 2 * side
    elseif hands == 2 then
      L.hx[1], L.hx[2] = ix + iw * 0.26, ix + iw * 0.74
      L.hy[1], L.hy[2] = top + rh + gap + PILL_Z, top + rh + gap + PILL_Z
      L.room[1] = 2 * min(iw * 0.26 - side, iw * 0.24 - 2 * r - 4)
    else
      L.hx[1], L.hx[2] = ix + iw / 2, ix + iw / 2
      L.hy[1], L.hy[2] = top + rh + gap + PILL_Z, top + rh + gap + PILL_Z
      L.room[1] = min(iw - 2 * side, cw * 4.6)
    end
    L.room[1] = max(cw, L.room[1])
    L.room[2] = L.room[1]
  end

  -- one hand's cards: fanned about the hand's middle, each on its way from the shoe, turning over
  local function drawHand(p, o, t, dt)
    local n = p.n[o]
    local cw, ch = L.cw, L.ch
    local step = n > 1 and min(cw * L.stepK, (L.room[o] - cw) / (n - 1)) or 0
    local fan = cw + max(0, n - 1) * step
    L.fan[o] = fan
    -- (the hand's place and width, eased: the pills, the chips and the ring go by them)
    if n == 0 then
      mv.on[o] = false
      return
    end
    if mv.on[o] then
      mv.hx[o] = K.approach(mv.hx[o], L.hx[o], dt, 14)
      mv.hy[o] = K.approach(mv.hy[o], L.hy[o], dt, 14)
      mv.fw[o] = K.approach(mv.fw[o], fan, dt, 14)
    else
      mv.on[o], mv.hx[o], mv.hy[o], mv.fw[o] = true, L.hx[o], L.hy[o], fan
    end
    local x0, y0 = L.hx[o] - fan / 2, L.hy[o]
    for i = 1, n do
      local r = p[o][i]
      if t >= r.t0 then
        local tx = x0 + (i - 1) * step
        r.x = r.x and K.approach(r.x, tx, dt, 14) or tx
        r.y = r.y and K.approach(r.y, y0, dt, 14) or y0
        local e = K.outCubic((t - r.t0) / SLIDE)
        local x = L.x0 + (r.x - L.x0) * e
        local y = L.y0 + (r.y - L.y0) * e - sin(e * pi) * ch * 0.06
        local face = r.turnAt and min(1, max(0, (t - r.turnAt) / TURN)) or 0
        -- (the dealer's look under the hole card)
        if o == 0 and i == 2 and st.peekAt and t >= st.peekAt and t < st.peekAt + PEEK then
          local k = sin((t - st.peekAt) / PEEK * pi)
          x, y = x + k * cw * 0.1, y - k * ch * 0.1
        end
        r.px, r.py, r.face = x, y, face
        Ck.card(x, y, cw, ch, r.card, face)
      end
    end
  end
  -- the last round's cards, taken away to the side
  local function drawOld(t)
    if old.n[0] + old.n[1] + old.n[2] == 0 then return end
    local e = 1 - K.outCubic((t - st.sweepAt) / SWEEP)
    if e <= 0 then
      old.n[0], old.n[1], old.n[2] = 0, 0, 0
      return
    end
    K.rise(e, -4, -18)
    for o = 0, 2 do
      for i = 1, old.n[o] do
        local r = old[o][i]
        Ck.card(r.px, r.py, L.cw, L.ch, r.card, r.face)
      end
    end
    K.settle(e)
  end

  -- a hand's total as it shows (the cards turned up): a number, + 100 when an Ace still counts 11 (nil: none)
  local function shownTotal(o, t, final)
    local sum, aces, n = 0, 0, 0
    for i = 1, cur.n[o] do
      local r = cur[o][i]
      if r.turnAt and t >= r.turnAt + TURN * 0.5 then
        local v = Bj.value(r.card)
        if v == 11 then aces, sum = aces + 1, sum + 1 else sum = sum + v end
        n = n + 1
      end
    end
    if n == 0 then return nil end
    if aces > 0 and sum + 10 <= 21 then
      if final or sum + 10 == 21 then return sum + 10 end
      return sum + 110
    end
    return sum
  end
  -- a hand's total on a small slanted plate: the hand in play's in the table's colour with a light rim, a
  -- bust red, 21 gold, the rest dark; it pops as it changes
  local function totalPlate(o, cx, y, key, t, lit)
    if key ~= mv.tot[o] then mv.tot[o], mv.totAt[o] = key, t end
    local s = totalText(key)
    local n = key % 100
    local fs = 4.2
    local k = 0.7 + 0.3 * K.outBack((t - mv.totAt[o]) / 0.24)
    local h = PILL_H * k
    local lean = h * 0.36
    local w = (max(8, K.width(s, fs) + 4) + lean) * k
    local b = K.R(cx - w / 2, y + (PILL_H - h) / 2, w, h)
    local top, deep, ink = PLATE_TOP, PLATE_DEEP, C.white
    if n > 21 then top, deep = C.redTop, C.redDeep
    elseif n == 21 then top, deep, ink = C.goldTop, C.goldDark, C.cardInk
    elseif lit then top, deep = LOOK.plateTop, LOOK.plate end
    K.col(lit and C.white or C.black, lit and 0.92 or 0.45)
    K.slant(K.R(b[1] - 0.55, b[2] - 0.5, w + 1.1, h + 1), lean * (h + 1) / h)
    Ck.plate(b, top, deep, lean)
    K.bold(s, b[1], b[2] + (h - fs * 1.2) / 2, fs, ink, "center", w)
  end
  -- a result over a hand: a slanted plate slamming in (from big to its size, a flash as it lands); a
  -- Blackjack the biggest: a gold rim, stripes past its ends, a light crossing it, sparks round it
  local function pop(cx, cy, result, at, t, room)
    local since = t - at
    if since < 0 then return end
    local word = T(POP[result])
    local big = result == "blackjack"
    local fs0 = K.fit(word, big and 6.4 or 5.2, room - 10)
    local k = 1 + (1 - K.outCubic(since / 0.2)) * 0.9
    -- (the words' size in eighths: a few fonts, not one a frame)
    local fs = fs0 * floor(k * 8 + 0.5) / 8
    local h = (big and 11.6 or 9.4) * k
    local w = (K.width(word, fs0) + 8) * k + h * 0.36
    local lean = h * 0.36
    local b = K.R(cx - w / 2, cy - h / 2, w, h)
    local top, deep = POP_TOP[result], POP_FOOT[result]
    local f = K.getFade()
    K.setFade(f * min(1, since / 0.08))
    if big then
      Ck.glow(cx, cy, w * 0.8, h * 1.7, C.gold, 0.34 + 0.12 * K.pulse())
      K.col(C.gold, 0.55)
      K.slant(K.R(b[1] + w + 1.2, b[2], 1.6 + lean, h), lean)
      K.slant(K.R(b[1] - 2.8 - lean, b[2], 1.6 + lean, h), lean)
      K.col(C.gold, 0.28)
      K.slant(K.R(b[1] + w + 4, b[2], 1.1 + lean, h), lean)
      K.slant(K.R(b[1] - 5.1 - lean, b[2], 1.1 + lean, h), lean)
    end
    K.col(big and C.gold or C.white, big and 1 or 0.85)
    K.slant(K.R(b[1] - 0.7, b[2] - 0.6, w + 1.4, h + 1.2), lean * (h + 1.2) / h)
    Ck.plate(b, top, deep, lean)
    K.slash(b, 0.2, 0.06)
    K.bold(word, b[1], b[2] + (h - fs * 1.2) / 2, fs, POP_INK[result], "center", w)
    -- (the hit: a flash going out)
    K.col(C.white, 0.6 * max(0, 1 - since / 0.34))
    K.slant(b, lean)
    if big then
      K.shine(b, 1.9, 0.5)
      local live = max(0, min(1, (3.4 - since) / 0.6))
      for i = 0, 5 do
        local tw = max(0, sin(since * 5.5 + SPARKS[i * 3 + 3])) * live
        K.sparkle(cx + SPARKS[i * 3 + 1] * w * 0.5, cy + SPARKS[i * 3 + 2] * h * 0.5, 1.9 * tw, i % 2 == 0 and C.white or C.goldTop,
          0.95 * tw, since * 1.4)
      end
    end
    K.setFade(f)
  end

  -- a stack landing (from `at`)
  local function stackIn(cx, foot, r, amount, at, t)
    local e = K.outCubic((t - at) / 0.28)
    if e <= 0 then return end
    K.rise(e, -7)
    Ck.chips(cx, foot, r, amount, 6)
    K.settle(e)
  end
  -- a hand's chips: the stake at its left (a double's beside it), what it won at its right; lost: taken
  local function drawChips(o, t)
    local h = S.hands[o]
    if not h then return end
    local r = L.r
    local foot = mv.hy[o] + L.ch - 0.4
    local left = mv.hx[o] - mv.fw[o] / 2
    local x1 = left - r - 2.2
    local shown = st.popAt[o]
    if shown and (h.result == "lose" or h.result == "bust") then
      local e = 1 - K.outCubic((t - shown) / 0.45)
      if e > 0 then
        K.rise(e, -10)
        Ck.chips(x1, foot, r, S.stake, 6)
        if h.doubled then Ck.chips(x1 - 2 * r - 0.8, foot, r, S.stake, 6) end
        K.settle(e)
      end
      return
    end
    stackIn(x1, foot, r, S.stake, o == 2 and st.splitAt or st.chipAt, t)
    if h.doubled and st.dblAt[o] then stackIn(x1 - 2 * r - 0.8, foot, r, S.stake, st.dblAt[o], t) end
    if shown and h.paid > h.stake then
      stackIn(mv.hx[o] + mv.fw[o] / 2 + r + 2.2, foot, r, h.paid - h.stake, shown + 0.15, t)
    end
  end

  -- the shoe: a lacquered box, the next card's edge under its mouth
  local function drawShoe()
    local x, y, w, h = L.sx, L.sy, L.sw, L.sh
    local edge = K.R(x + w * 0.1, y + h - 1.2, w * 0.8, 2.6)
    K.grad(edge, 0.8, C.cardBackHi, C.cardBackLo)
    K.ring(edge, 0.8, C.white, 0.8, 0.3)
    local b = K.R(x, y, w, h)
    K.shadow(b, 1.8, 1, 0.4)
    K.grad(b, 1.8, C.smoke, C.bg)
    K.ring(b, 1.8, C.gold, 0.85, 0.4)
    K.ring(K.R(x + 1.4, y + 1.4, w - 2.8, h - 2.8), 1, C.gold, 0.35, 0.25)
    local fs = min(h * 0.46, w * 0.6)
    K.bold("R", x, y + (h - fs) / 2 - fs * 0.1, fs, C.red, "center", w)
  end

  -- the felt's print: what a blackjack pays and the dealer's rule in a gold-lined plate, flat as print (in the
  -- felt's bottom left corner beside the player's hand where there's room, between the rows when upright -- put
  -- away there while Honchkrow talks, its bubble in that place)
  local function drawPrint()
    local pays, rule = T("blackjack.pays"), T("blackjack.rule")
    local gx = K.textScale() - 1
    local h = 12.6 + gx * 5
    local x, y, w
    if L.stack then
      if L.gap < h + 3 or (host and Hs.alpha(host) > 0.01) then return end
      w = min(L.iw - 12, 96)
      x, y = L.ix + (L.iw - w) / 2, L.bandY + (L.gap - h) / 2
    else
      w = min(86, L.hx[1] - L.room[1] / 2 - 4 * L.r - 10 - L.ix)
      if w < 46 then return end
      x, y = L.ix + 2, L.iy + L.ih - h - 0.4
    end
    local lean = h * 0.3
    K.col(PRINT, 0.62)
    K.slant(K.R(x, y, w, h), lean)
    K.col(C.feltLo, 0.97)
    K.slant(K.R(x + 0.6, y + 0.5, w - 1.2, h - 1), lean * (h - 1) / h)
    local room = w - lean - 7
    local mid = y + h * 0.52
    K.bold(pays, x, mid - 5.3 - gx * 1.3, K.fit(pays, 4.2, room), PRINT, "center", w, 0.92)
    K.col(PRINT, 0.4)
    K.box("fill", K.R(x + w * 0.22, mid, w * 0.56, 0.3), 0)
    K.text(rule, x, mid + 1 + gx * 0.9, K.fit(rule, 3.3, room), C.white, "center", w, 0.66)
  end

  -- the bar: the stake and Deal, or the hand's four buttons
  local function drawBar(t, dt)
    local x, y, w = L.barX, L.barY, L.barW
    local betting = st.phase == "bet" or st.phase == "done"
    if betting ~= mv.betting then mv.betting, mv.barAt = betting, t end
    local e = K.outCubic((t - mv.barAt) / 0.2)
    K.rise(e, 3)
    if betting then
      local can = Cs.money(session()) >= Bj.MIN
      local sb, db
      if L.two then
        sb, db = K.R(x, y, w, L.bh), K.R(x, y + L.bh + GAPB, w, L.bh)
      else
        local tw = min(w, 200)
        local x0 = x + (w - tw) / 2
        local sw = tw * 0.5 - 1
        sb, db = K.R(x0, y, sw, BTN_H), K.R(x0 + sw + 2, y, tw - sw - 2, BTN_H)
      end
      -- (the stake rolls to its value in R-Chips, by tens or hundreds on the way when it's that big: a few
      -- amounts made into text, not one a frame; exact once there)
      mv.stake = Ck.roll(mv.stake, st.stake, dt)
      local shown = mv.stake
      if shown ~= st.stake then
        local unit = shown >= 1000 and 100 or (shown >= 100 and 10 or 1)
        shown = floor(shown / unit + 0.5) * unit
      end
      Ck.stepper(sb, shown, false, STAKE_DOWN, STAKE_UP)
      Ck.button(db, T("blackjack.deal"), "gold", true, DEAL, not can)
      -- (dimmed with no chips to stake: a tap still says why)
      if not can then K.addHit(db, "win", DEAL) end
    else
      local playing, waiting = st.phase == "player", st.phase == "wait"
      local cols = L.two and 2 or 4
      st.cols = cols
      local tw = L.two and w or min(w, 216)
      local x0 = x + (w - tw) / 2
      local bw = (tw - (cols - 1) * 2) / cols
      local bh = L.bh
      local f = K.getFade()
      for i = 1, 4 do
        local ok, money = false, false
        if playing then ok, money = allowed(i) end
        local b = K.R(x0 + ((i - 1) % cols) * (bw + 2), y + floor((i - 1) / cols) * (bh + GAPB), bw, bh)
        -- (a card on its way after a press: the buttons as they were, nothing to press)
        local a = waiting and mv.btn[i] or K.approach(mv.btn[i], ok and 1 or 0.4, dt, 16)
        mv.btn[i] = a
        K.setFade(f * a)
        Ck.button(b, T(LABEL[i]), STYLE[i], (playing or waiting) and st.focus == i, (ok or money) and BTN + i or nil)
        K.setFade(f)
      end
    end
    K.settle(e)
  end

  -- the rafters: two beams of dark wood across the felt's top, a Murkrow on each perch the count fills, the ones
  -- coming and going on the wing
  local function drawLoft(t)
    local g = K.graphics()
    local x, y, w, h = L.rx, L.ry, L.rw, L.rh
    local b = K.R(x, y, w, h)
    local sc = K.sc or 1
    local px = L.bs / sc
    K.grad(b, 2.6, LOFT_TOP, LOFT_FOOT)
    -- (the wall's boards, faint)
    K.col(C.white, 0.035)
    local boards = max(4, floor(w / 11))
    for i = 1, boards - 1 do g.rectangle("fill", K.X(x + w * i / boards), K.Y(y + 0.6), max(1, 0.25 * sc), (h - 1.2) * sc) end
    -- the lamps: a cord, a brass shade, the light under it (breathing a little)
    local lamps = w >= 150 and 2 or 1
    local sh = min(3.4, h * 0.2)
    for i = 1, lamps do
      local lx = lamps == 1 and x + w / 2 or x + w * (i == 1 and 0.27 or 0.73)
      local ly = y + 1.4
      local glow = 0.2 + 0.03 * sin(t * 1.7 + i * 2.3)
      Ck.glow(lx, ly + sh, h * 2.6, h * 0.95, LAMP, glow)
      Ck.glow(lx, ly + sh, h * 0.8, h * 0.5, LAMP, glow * 1.3)
      K.col(BRASS, 0.8)
      g.rectangle("fill", K.X(lx - 0.15), K.Y(y), max(1, 0.3 * sc), 1.4 * sc)
      K.col(BRASS)
      g.polygon("fill", K.X(lx - sh * 0.35), K.Y(ly), K.X(lx + sh * 0.35), K.Y(ly), K.X(lx + sh), K.Y(ly + sh * 0.7),
        K.X(lx - sh), K.Y(ly + sh * 0.7))
      K.col(LAMP)
      g.rectangle("fill", K.X(lx - sh * 0.7), K.Y(ly + sh * 0.7), sh * 1.4 * sc, max(1, 0.4 * sc))
    end
    -- the rafters (the one behind darker), the Murkrows on them: the back row first
    for beam = 1, L.beams do
      local by = beamY(beam)
      local back = L.beams == 2 and beam == 1
      K.col(C.black, 0.4)
      g.rectangle("fill", K.X(x + 1.5), K.Y(by + 1.9), (w - 3) * sc, 0.9 * sc)
      K.grad(K.R(x + 1.5, by, w - 3, 2), 0.4, back and BACK_TOP or BEAM_TOP, back and BACK_FOOT or BEAM_FOOT)
      K.col(C.white, back and 0.06 or 0.16)
      g.rectangle("fill", K.X(x + 1.5), K.Y(by), (w - 3) * sc, max(1, 0.3 * sc))
      -- (iron bands near its ends)
      K.col(C.black, 0.5)
      g.rectangle("fill", K.X(x + 4), K.Y(by - 0.2), 1.1 * sc, 2.4 * sc)
      g.rectangle("fill", K.X(x + w - 5.1), K.Y(by - 0.2), 1.1 * sc, 2.4 * sc)
      local per = PERCHES / L.beams
      for i = (beam - 1) * per + 1, beam * per do
        local p = perch[i]
        if p.mode ~= 0 then
          local bx, foot = perchAt(i)
          local a = back and 0.82 or 1
          if p.mode == 2 then
            -- (just landed: a little bounce; a shadow on the wood under it)
            local since = t - p.at - FLY
            local hop = (since >= 0 and since < 0.26) and sin(since / 0.26 * pi) * 1.3 or 0
            K.col(C.black, 0.45)
            g.ellipse("fill", K.X(bx), K.Y(foot + 0.3), 3.6 * px * sc, 0.9 * px * sc)
            Ck.sprite("murkrow", "Idle", t + i * 0.37, bx, foot - hop, px, i % 3 == 0, a)
          else
            -- (on the wing: from the side to its perch, or off it to the side, in an arc over the rafter)
            local e = min(1, max(0, (t - p.at) / FLY))
            local k = p.mode == 1 and K.outCubic(e) or 1 - e * e
            local ox, oy = p.side < 0 and x - 12 or x + w + 12, y - 4
            local fxp = ox + (bx - ox) * k
            local fyp = oy + (foot - oy) * k - sin(k * pi) * BIRD_H * px * 0.7
            local right = (p.side < 0) == (p.mode == 1)
            Ck.sprite("murkrow", "FlapAround", t + i * 0.11, fxp, fyp + 2 * px, px, not right, a * min(1, k * 4))
          end
        end
      end
    end
    -- (the feathers a flight left, drifting down)
    for i = 1, FEATHERS do
      local f = feathers[i]
      local u = (t - f.t0) / 0.9
      if u >= 0 and u < 1 then
        local fxp = f.x + sin(u * 5 + f.k) * 1.6
        local fyp = f.y + u * 7
        local r = 0.9 * px * sc * 1.4
        K.col(FEATHER, (1 - u) * 0.9)
        g.polygon("fill", K.X(fxp), K.Y(fyp) - r * 1.6, K.X(fxp) + r * 0.7, K.Y(fyp), K.X(fxp), K.Y(fyp) + r * 1.6,
          K.X(fxp) - r * 0.7, K.Y(fyp))
      end
    end
    K.ring(b, 2.6, C.black, 0.6, 0.4)
    K.ring(K.R(x + 0.5, y + 0.5, w - 1, h - 1), 2.2, RIM, 0.22, 0.3)
  end
  -- (the lamps' light falling on the felt's top)
  local function drawLampLight(t)
    local lamps = L.rw >= 150 and 2 or 1
    for i = 1, lamps do
      local lx = lamps == 1 and L.rx + L.rw / 2 or L.rx + L.rw * (i == 1 and 0.27 or 0.73)
      Ck.glow(lx, L.fy + 2, L.fw * 0.2, L.fh * 0.3, LAMP, 0.07 + 0.01 * sin(t * 1.7 + i * 2.3))
    end
  end
  -- Honchkrow: in a pool of light at the left of the dealer's cards wherever it fits; its panel in the felt's top
  -- left where there's the room, else between the rows (its face in it when it has no room to stand)
  -- (line: false the sprite, under the cards; true its panel, over everything but the win's band)
  local function drawHost(t, line)
    if not host then return end
    local cw, ch = L.cw, L.ch
    local fan = max(mv.on[0] and mv.fw[0] or 0, cw * 1.6)
    local px = Ck.snap(ch * 0.92 / max(8, Ck.spriteH("honchkrow")))
    local half = 13 * px
    local cx = L.hx[0] - fan / 2 - half - 2.5
    local left = L.ix + 1
    local stands = cx - half >= left
    if not line then
      -- (its panel over its own corner -- the smallest tables, last frame -- while it talks: the panel's face is it)
      if stands and not (mv.hostCorner and Hs.alpha(host) > 0.01) then
        local foot = L.hy[0] + ch * 0.97
        Hs.spot(cx, foot, half * 1.5)
        Hs.sprite(host, cx, foot, px)
      end
      return
    end
    mv.hostCorner = false
    if Hs.alpha(host) <= 0.01 then return end
    local w = cx - half - left - 3.5
    if stands and not L.stack and w >= 46 then
      local fs = w < 64 and 3.4 or 3.8
      local bh = min(Hs.bubbleH(host, w, fs), L.hy[0] + ch - L.iy - 3)
      Hs.bubble(host, K.R(left, L.iy + 3, w, bh), cx - half * 0.7, L.iy + 3 + min(bh * 0.5, ch * 0.3), fs)
      return
    end
    local w2 = min(L.iw - 4, 150)
    local fs, face = 3.4, (not stands) and 11 or nil
    local bh = Hs.bubbleH(host, w2, fs, face)
    -- (between the rows when it fits clear of the totals' plates; else in the felt's corner beside the player's
    -- hand, clear of its chips; else between the rows all the same)
    local clear = L.gap - PILL_Z - PILL_H
    if bh <= clear or L.stack and cur.n[2] > 0 then
      local by = L.bandY + max(0, (L.gap - PILL_Z - bh) / 2)
      Hs.bubble(host, K.R(L.ix + (L.iw - w2) / 2, by, w2, bh), stands and cx or nil, stands and (L.hy[0] + ch) or nil, fs, 1, face)
      return
    end
    local cw2 = L.hx[1] - max(mv.on[1] and mv.fw[1] or 0, cw * 1.6) / 2 - 4 * L.r - 7 - L.ix
    if cw2 >= 44 then
      local w3 = min(cw2, 96)
      local bh3 = Hs.bubbleH(host, w3, fs, face)
      local foot = L.hy[1] + ch
      Hs.bubble(host, K.R(L.ix + 1, max(L.bandY, foot - bh3), w3, bh3), nil, nil, fs, 1, face)
      return
    end
    -- (the smallest tables: over Honchkrow's own corner beside the dealer's cards, its face in the panel)
    local dw = L.hx[0] - fan / 2 - 2 - (L.ix + 1)
    if dw >= 44 then
      mv.hostCorner = true
      local bh4 = min(Hs.bubbleH(host, dw, 3.1, 9), ch + 2)
      Hs.bubble(host, K.R(L.ix + 1, L.hy[0] + (ch - bh4) / 2, dw, bh4), nil, nil, 3.1, 1, 9)
      return
    end
    Hs.bubble(host, K.R(L.ix + (L.iw - w2) / 2, L.bandY + max(0, (L.gap - bh) / 2), w2, bh), nil, nil, fs, 1, face)
  end

  function W.draw(body, clock, portrait)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local t = now()
    local dt = mv.lastT and max(0, min(0.1, clock - mv.lastT)) or 0
    mv.lastT = clock
    layout(x, y, w, h, portrait, dt)
    advance(t)
    K.themeHold(true)
    local felt = K.R(L.fx, L.fy, L.fw, L.fh)
    Ck.felt(felt, 5)
    drawLampLight(t)
    drawLoft(t)
    drawPrint()
    local cw, ch = L.cw, L.ch
    local playing = st.phase == "player" or st.phase == "wait"
    local none = cur.n[1] == 0
    local rad = min(cw, ch) * 0.12
    local retro = K.retro()
    -- (two hands: the one in play on a lit pane, under its cards)
    local lit = playing and cur.n[2] > 0 and st.active
    if lit and lit > 0 and mv.on[lit] and not retro then
      local b = K.R(mv.hx[lit] - mv.fw[lit] / 2 - 2.4, mv.hy[lit] - 1.9, mv.fw[lit] + 4.8, ch + 3.8)
      K.col(C.white, 0.16)
      K.box("fill", b, rad + 1.8)
      Ck.chosen(b, rad + 1.8, 0.42)
      K.ring(b, rad + 1.8, C.white, 0.4 + 0.3 * K.pulse(), 0.45)
    end
    -- the cards: the last round's on their way out, then the dealer's and the player's; the shoe over them
    drawOld(t)
    drawHost(t)
    for o = 0, 2 do drawHand(cur, o, t, dt) end
    drawShoe()
    if none then
      -- (an empty table: the spot printed on the felt, the stake on it, the prompt on a plate)
      local r = min(5.2, ch * 0.2)
      local sx, sy = L.hx[1], L.hy[1] + ch * 0.42
      local g = K.graphics()
      K.col(PRINT, 0.55)
      g.setLineWidth(max(1, 0.4 * K.sc))
      g.circle("line", K.X(sx), K.Y(sy), r * 1.9 * K.sc)
      stackIn(sx, sy + r * 0.9, r, st.stake, st.chipAt, t)
      local prompt = T("blackjack.prompt")
      local ph = 6.2 + (K.textScale() - 1) * 2
      local fs = K.fit(prompt, 3.8, L.iw - 18)
      Ck.label(prompt, sx - (K.width(prompt, fs) + 5 + ph * 0.36) / 2, L.hy[1] + ch - ph + 0.6, ph, PLATE_TOP, PLATE_DEEP, fs)
    end
    for o = 1, 2 do
      if cur.n[o] > 0 then
        local hand = S.hands[o]
        local left, top = mv.hx[o] - mv.fw[o] / 2, mv.hy[o]
        local lost = st.popAt[o] and hand and (hand.result == "lose" or hand.result == "bust")
        if lost or (playing and cur.n[2] > 0 and st.active ~= o) then
          -- (a hand that lost, or the one not in play: in the shade)
          K.col(C.black, lost and min(0.4, (t - st.popAt[o]) * 2) or 0.26)
          K.box("fill", K.R(left, top, mv.fw[o], ch), rad)
        elseif retro and playing and cur.n[2] > 0 then
          -- (the Retro themes: no pane's light; a gold line round the hand in play)
          K.ring(K.R(left - 1, top - 1, mv.fw[o] + 2, ch + 2), rad + 1, C.gold, 0.55 + 0.35 * K.pulse(), 0.6)
        end
        drawChips(o, t)
        local key = shownTotal(o, t, st.phase ~= "wait" and hand and hand.done)
        if key then totalPlate(o, mv.hx[o], top - PILL_Z + 0.3, key, t, playing and st.active == o)
        else mv.tot[o] = false end
      else
        mv.tot[o] = false
      end
    end
    local key = cur.n[0] > 0 and shownTotal(0, t, st.phase == "done")
    if key then totalPlate(0, mv.hx[0], mv.hy[0] + ch - 1.2, key, t, false) else mv.tot[0] = false end
    -- the results, over each hand
    for o = 1, 2 do
      local hand = S.hands[o]
      if cur.n[o] > 0 and st.popAt[o] and hand and hand.result then
        pop(mv.hx[o], mv.hy[o] + ch * 0.5, hand.result, st.popAt[o], t, max(30, L.room[o]))
      end
    end
    if st.dealerPop and st.popAt[0] and cur.n[0] > 0 then
      pop(mv.hx[0], mv.hy[0] + ch * 0.45, st.dealerPop, st.popAt[0], t, max(30, L.room[0]))
    end
    drawHost(t, true)
    drawBar(t, dt)
    Ck.particles(clock, body)
    if st.resultAt and t >= st.resultAt then
      -- (the win's band: between the rows when there's the room, else over the dealer's cards, his total
      -- left to show under it: never over the player's hands and their results)
      local by
      if L.stack and L.gap >= 30 then by = L.bandY + (L.gap - 24) / 2
      else by = max(L.fy + 3, L.hy[0] + ch - 27.4) end
      if not Ck.result(K.R(L.fx, by, L.fw, 24), clock, t - st.resultAt, T(st.natural and "blackjack.blackjack" or "blackjack.youWin"),
        st.won, "win") then
        st.resultAt = false
      end
    end
    if st.toast and not K.toast(st.toast, clock, felt, C.red, C.green, K.UI.hud) then st.toast = nil end
    K.themeHold(false)
  end

  return W
end
