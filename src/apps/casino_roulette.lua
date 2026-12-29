-- Rapid Spin (once Roulette): the Casino's roulette table (the model is src/casino/roulette.lua, Cs.roulette). A
-- European wheel and the table beside it: chips go on any number of spots, the wheel is spun, the ball runs the
-- other way round and settles into the pocket the model drew when the spin started. Hitmontop hosts
-- (src/apps/casino_host.lua, "host.roulette.*"; the result's line is made at the spin): wide, it has a stage under
-- the wheel -- a brass disc in a pool of light, where it stands in the middle, steps aside to talk (its panel beside
-- it) and twirls while the ball runs, rings of wind round its feet; upright it stands by the wheel and its panel
-- shows over the last numbers (never over the bet), its face in it where it has no room to stand.
--
-- The show: the wheel always turning a little (its 37 wedges in the real order, the numbers written on them
-- when it's big enough to read them), faster when it's spun; the ball on the track, slowing, dropping in
-- with the notes of a rattle running down, a click as it lands. The winning number then fills the wheel's
-- hub in its colour (a gold ring running out from it), a plate with the number in its colour slams in on the
-- result's band across the table, the spots that won light up (a flash, then a light crossing them), coins
-- for a win, the Rocket Tickets a long shot earned on a gold plate under it, and the number joins the strip of
-- the last twelve. The glass themes' look: the bet in a well under its plate, rolling; the last numbers as
-- slanted plates in a well; the chips on a slanted track whose thumb glides to the one chosen (the Retro
-- themes keep square tiles); the sign's bulbs race while the ball runs (W.live). The bets stay on the table for the next spin (dimmed, then cleared, when the R-Chips held can't
-- cover them). Every amount here is R-Chips (Cs.money: the Casino's chips, never the player's Pokédollars). Wide: the wheel at the left, the table at the right. Upright: the wheel above. Small: a little
-- wheel over the table while betting, which takes over the body while it spins and shows the result.
--   buttons  the pad over the spots, the chips and the buttons (one grid, by where they are on the screen),
--            A a chip on the spot (or the chip / button chosen), B a chip back off the spot (nothing on it:
--            back to the lobby), START spin (again: skip the ball's run, as A does), SELECT clear, L / R the
--            chip's value
--   touch    a spot (a chip on it), a chip's tile (its value), Undo (the last chip back), Clear, Spin; a tap
--            while the ball runs skips it
--
--   window(ctx, env) -> win (the Casino hosts it: src/apps/casino.lua)
-- Hit args: 100 + an item (1..49 the model's spots, 50..56 the chips, 57 Undo, 58 Clear, 59 Spin), 190 skip,
-- 191 the result put away (W.HIT).

local floor, max, min, sin, cos, abs, pi = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi
local TAU = pi * 2
local STEP = TAU / 37

-- the notes running down as the ball crosses its last pockets, and every sound the window plays
local NOTES = { "SE_NOTE_C", "SE_NOTE_D", "SE_NOTE_E", "SE_NOTE_F", "SE_NOTE_G", "SE_NOTE_A", "SE_NOTE_B", "SE_NOTE_C_HIGH" }
local SOUNDS = {
  { 2, { "SE_BALL_TRAY_ENTER", "SE_PIN", "SE_BALL_CLICK", NOTES[1], NOTES[2], NOTES[3], NOTES[4], NOTES[5], NOTES[6],
         NOTES[7], NOTES[8] } },
  { 3, { "SE_M_PAY_DAY", "SE_SHINY", "SE_APPLAUSE" } },
  { 4, { "SE_SELECT", "SE_FAILURE", "SE_BALL_TRAY_BALL", "SE_BAG_CURSOR" } },
}

local SPIN_T = 4.6                   -- seconds from the spin to the ball at rest
local SKIP_T = 0.4                   -- ... once skipped
local TURNS, POW = 4, 2.5            -- the ball's turns against the wheel, how it slows (the angle left: k u^POW)
local K_REL = TURNS * TAU / SPIN_T ^ POW
local DROP_FROM, DROP_TO = 1.5, 0.5  -- seconds before the end: off the track, down in the pockets
local TICK_GAP = 0.085               -- the rattle's ticks, no closer than this
local HUSH = 0.5                     -- none while the ball's launch still sounds
local W_IDLE, W_SPIN = 0.3, 2.4      -- the wheel's turn (radians a second): at rest, just spun
local POP = 0.35                     -- the winning number's pop in the hub
local PUT = 0.22                     -- a chip landing on its spot
local PAD = 1.9                      -- the felt's rim
local MIN_LABEL = 2.9                -- a long word on the table: shrunk to this (units, as drawn), then cut
local FLASH = 0.45                   -- the winning spots' flash as the ball lands
-- the things the pad goes over: the model's spots, then the chips, then the buttons
local NSPOTS, CHIP0, UNDO, CLEAR, SPIN, NITEMS = 49, 49, 57, 58, 59, 59   -- (the chips: CHIP0 + 1..7)
local HIT, SKIP, DISMISS = 100, 190, 191
local HISTORY = 12

local RC = {
  red = { 204, 34, 56 }, redLo = { 132, 16, 36 }, black = { 36, 32, 50 }, blackLo = { 16, 14, 26 },
  green = { 30, 164, 88 }, greenLo = { 14, 104, 54 },
  track = { 40, 22, 12 }, trackHi = { 96, 58, 30 }, cone = { 128, 78, 40 }, coneHi = { 176, 118, 66 },
  ball = { 250, 250, 255 }, ballLo = { 170, 172, 190 },
}
local NUM = {}
for n = 0, 36 do NUM[n] = tostring(n) end
local DOZEN_KEY = { "roulette.dozen1", "roulette.dozen2", "roulette.dozen3" }
local REASON = {
  empty = "reason.roulette.empty", spot = "reason.roulette.spot", table = "reason.roulette.table",
  money = "reason.roulette.money", amount = "reason.roulette.amount", busy = "reason.roulette.busy",
}
local HINTS = {
  bet = { { "A", "hint.bet" }, { "START", "hint.spin" }, { "SELECT", "hint.clear" }, { "B", "hint.casino" } },
  on = { { "A", "hint.bet" }, { "B", "hint.takeBack" }, { "START", "hint.spin" }, { "SELECT", "hint.clear" } },
  spin = { { "A", "hint.skip" } },
}
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Cs, T = env.K, env.casino, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  local C, Ro = Ck.C, Cs.roulette
  local CHIPS, WHEEL = Cs.CHIPS, Ro.WHEEL
  local W = { title = "Rapid Spin", look = Ck.STAGE.roulette,
              HIT = { item = HIT, chip = HIT + CHIP0, undo = HIT + UNDO, clear = HIT + CLEAR, spin = HIT + SPIN, skip = SKIP, dismiss = DISMISS } }
  local LOOK = W.look
  local function session() return ctx.session or (env.session and env.session()) end
  local function now() return env.now and env.now() or 0 end
  local se = Ck.se
  if env.prewarm then
    for _, group in ipairs(SOUNDS) do pcall(env.prewarm, group[2], group[1]) end
  end
  -- (a spin never collected -- a window that went without closing: paid before anything else)
  Ro.settle(session())
  local Hs = env.casinoHs
  local host = Hs and Hs.new({ key = "hitmontop", words = "host.roulette", name = "host.name.hitmontop" })
  local FACE = { hello = "Happy", spin = "Normal", longshot = "Inspired", spread = "Happy", color = "Normal", zero = "Inspired",
                 win = "Happy", big = "Inspired", back = "Normal", part = "Normal", lose = "Normal", near = "Normal",
                 zeroHit = "Inspired" }
  local function say(event, prio) if host then Hs.say(host, event, FACE[event], prio) end end
  say("hello", 1)

  -- a pocket's colour on the wheel and the table, and the darker one where the ball lies
  local plateOf, plateLo = {}, {}
  for n = 0, 36 do
    local c = Ro.colorOf(n)
    plateOf[n] = c == "green" and RC.green or (c == "red" and RC.red or RC.black)
    plateLo[n] = c == "green" and RC.greenLo or (c == "red" and RC.redLo or RC.blackLo)
  end

  -- (st.chip 3: the 10-chip of Cs.CHIPS)
  local st = {
    bets = {}, total = 0, chip = 3,cursor = Ro.RED_SPOT, phase = "bet", landAt = 0, n = nil, idx = nil,
    shown = nil, lit = nil, resultAt = -100, wordKey = "roulette.none", tone = "lose", paid = 0, ticketText = nil,
    stale = false, undoSpot = {}, undoVal = {}, undoN = 0, putT = {}, toast = { text = "", bad = false, t = -100 },
    toastOn = false, wheelA = 0, lastJ = nil, tickAt = 0, geo = false, small = false,
  }
  for i = 1, NSPOTS do st.bets[i], st.putT[i] = 0, -100 end
  if Ro.history[1] then st.idx = Ro.wheelIndex(Ro.history[1]) end   -- (the ball where it last came to rest)
  W.state = st
  -- the motion (numbers only): the wheel's speed, the takeover (small), the bet's readout, the focus gliding
  local mv = { lastT = nil, dt = 0, now = 0, w = W_IDLE, big = 0, total = 0, fx = nil, fy = 0, fw = 0, fh = 0, money = 0,
               -- (the chips' thumb, the bet as last drawn and when it changed, the plate's words for what came up)
               chip = nil, bet = 0, betAt = -100, call = nil, hostX = nil }
  -- the layout, made again each frame from the body; where each thing the pad goes over lies (units)
  local L = { wx = 0, wy = 0, wr = 10, bwx = 0, bwy = 0, bwr = 10, ix = 0, iy = 0, iw = 0, ih = 0,
              tx = 0, ty = 0, tw = 0, th = 0, kx = 0, ky = 0, kw = 0, kh = 0, bx = 0, by = 0, bw = 0, bh = 0 }
  local FX, FY, FW, FH = {}, {}, {}, {}
  for i = 1, NITEMS do FX[i], FY[i], FW[i], FH[i] = 0, 0, 0, 0 end

  -- a chip's amount, short: 500, 1k, 2.5k
  local short = K.textCache(function(n)
    if n < 1000 then return tostring(n) end
    if n % 1000 == 0 then return tostring(n / 1000) .. "k" end
    return string.format("%.1fk", n / 1000)
  end)

  -- sounds a moment apart (the engine plays one at a time): a few kept, in order
  local seLater, seTick = K.soundQueue(4, now, se)
  local function toast(text, bad)
    st.toast.text, st.toast.bad, st.toast.t = text, bad, now()
    st.toastOn = true
    se(bad and "ui.deny" or "ui.confirm")
  end

  -- ------- the table's chips

  local function resultOn() return now() - st.resultAt < Ck.RESULT_T end
  local function wipe()
    for i = 1, NSPOTS do st.bets[i] = 0 end
    st.total, st.undoN, st.stale = 0, 0, false
  end
  -- (the result put away; bets the chips held can't cover any more go with it)
  local function dismiss()
    st.resultAt = -100
    if st.stale then wipe() end
  end
  local function put(id)
    dismiss()
    local value = CHIPS[st.chip]
    local ok, reason = Ro.canBet(session(), st.bets, id, value)
    if not ok then return toast(T(REASON[reason] or REASON.amount), true) end
    st.bets[id], st.total, st.lit = st.bets[id] + value, st.total + value, nil
    st.undoN = st.undoN + 1
    st.undoSpot[st.undoN], st.undoVal[st.undoN] = id, value
    st.putT[id] = now()
    se("SE_BALL_TRAY_BALL")
  end
  -- (the i-th chip put down, taken back)
  local function unput(i)
    local id, value = st.undoSpot[i], st.undoVal[i]
    for k = i, st.undoN - 1 do st.undoSpot[k], st.undoVal[k] = st.undoSpot[k + 1], st.undoVal[k + 1] end
    st.undoN = st.undoN - 1
    value = min(value, st.bets[id])
    st.bets[id], st.total, st.lit = st.bets[id] - value, st.total - value, nil
    se("SE_BAG_CURSOR")
  end
  local function undo()
    local had = st.total > 0
    dismiss()
    if st.undoN > 0 then return unput(st.undoN) end
    se(had and "SE_BAG_CURSOR" or "ui.deny")   -- (bets the chips held couldn't cover went with the result)
  end
  -- B on a spot: the last chip that went on it
  local function takeBack(id)
    for i = st.undoN, 1, -1 do
      if st.undoSpot[i] == id then return unput(i) end
    end
    st.total, st.bets[id], st.lit = st.total - st.bets[id], 0, nil
    se("SE_BAG_CURSOR")
  end
  local function clear()
    if st.total <= 0 then return se("ui.deny") end
    dismiss()
    wipe()
    st.lit = nil
    se("SE_BAG_CURSOR")
  end
  local function setChip(i)
    i = max(1, min(#CHIPS, i))
    if i ~= st.chip then
      st.chip = i
      se("ui.option")
    end
  end

  -- ------- the spin

  local function skip()
    if st.phase == "spin" and st.landAt - now() > SKIP_T then
      st.landAt = now() + SKIP_T
      st.lastJ = nil
    end
  end
  local function spin()
    if st.phase == "spin" then return skip() end
    dismiss()
    local ok, round = Ro.spin(session(), st.bets)
    if not ok then return toast(T(REASON[round] or REASON.amount), true) end
    st.phase, st.landAt = "spin", now() + SPIN_T
    st.n, st.idx, st.shown, st.lit, st.lastJ, st.tickAt = round.n, round.index, nil, nil, nil, 0
    st.ticketText = nil
    se("SE_BALL_TRAY_ENTER")
    -- Hitmontop: what's on the table, and (made now, shown as the ball lands) what came of it
    if host then
      local numbers, spots, colours, other = 0, 0, 0, 0
      for id = 1, NSPOTS do
        if st.bets[id] > 0 then
          spots = spots + 1
          if id <= 37 then numbers = numbers + 1
          elseif id == Ro.RED_SPOT or id == Ro.BLACK then colours = colours + 1
          else other = other + 1 end
        end
      end
      local ev = "spin"
      if st.bets[Ro.NUMBER + 1] > 0 and Cs.rng(2) == 1 then ev = "zero"
      elseif spots >= 8 then ev = "spread"
      elseif numbers > 0 and numbers <= 3 and colours + other == 0 then ev = "longshot"
      elseif colours > 0 and numbers + other == 0 then ev = "color" end
      say(ev, 1)
      Hs.act(host, "Twirl")
      local paid, staked = Ro.payout(st.bets, round.n), round.staked
      local out = "lose"
      if paid >= staked * 10 and paid > staked then out = "big"
      elseif paid > staked then out = "win"
      elseif paid == staked then out = "back"
      elseif paid > 0 then out = "part"
      elseif round.n == 0 then out = "zeroHit"
      else
        -- (a number bet one pocket beside the one that came up)
        local i = round.index
        local l, r = Ro.WHEEL[(i - 2) % 37 + 1], Ro.WHEEL[i % 37 + 1]
        if st.bets[Ro.NUMBER + l + 1] > 0 or st.bets[Ro.NUMBER + r + 1] > 0 then out = "near" end
      end
      st.endText, st.endFace = Hs.pick(host, out), FACE[out]
    end
  end
  -- the ball has come to rest: the win paid, the result shown
  local function land()
    local s = session()
    local paid, tickets = Ro.collect(s)
    local staked = Ro.result and Ro.result.staked or st.total
    st.phase, st.resultAt, st.shown, st.lit, st.paid = "bet", now(), st.n, st.n, paid
    if host then
      Hs.act(host, paid > staked and "Hop" or "Idle", paid > staked)
      if st.endText then Hs.show(host, st.endText, st.endFace, 2) end
      st.endText = nil
    end
    if paid > staked then st.wordKey, st.tone = "roulette.win", "win"
    elseif paid == staked then st.wordKey, st.tone = "roulette.back", "push"
    elseif paid > 0 then st.wordKey, st.tone = "roulette.part", "lose"
    else st.wordKey, st.tone = "roulette.none", "lose" end
    st.ticketText = tickets > 0 and T.f("roulette.tickets", tickets) or nil
    local colour = Ro.colorOf(st.n)
    mv.call = colour == "green" and NUM[st.n] or (NUM[st.n] .. "  " .. K.upper(T(colour == "red" and "roulette.red" or "roulette.black")))
    st.stale = Cs.money(s) < st.total
    se("SE_BALL_CLICK")
    if paid > staked then
      local big = paid >= staked * 10
      local cx, cy = L.wx + (L.bwx - L.wx) * mv.big, L.wy + (L.bwy - L.wy) * mv.big
      Ck.burst(cx, cy, big and 40 or 14)
      if big then
        seLater("SE_APPLAUSE", 0.3)
        seLater("SE_SHINY", 1.2)
      else
        seLater("SE_M_PAY_DAY", 0.3)
      end
    end
  end
  -- (from the draw: the rattle as the ball crosses pockets, slower and slower; the landing; stale bets going)
  local function advance(t)
    seTick(t)
    if st.phase == "spin" then
      local u = st.landAt - t
      if u <= 0 then return land() end
      local j = floor(K_REL * u ^ POW / STEP + 0.5)
      if st.lastJ and j < st.lastJ then
        if j < 8 then
          se(NOTES[j + 1])
          st.tickAt = t
        elseif t - st.tickAt >= TICK_GAP and st.landAt - t < SPIN_T - HUSH then
          se("SE_PIN")
          st.tickAt = t
        end
      end
      st.lastJ = j
    elseif st.stale and t - st.resultAt >= Ck.RESULT_T then
      wipe()
      toast(T("reason.roulette.short"), true)
    end
  end

  -- ------- the pad: the nearest thing that way, by where things are drawn

  local function move(dx, dy)
    if not st.geo then return end
    local c = st.cursor
    local ax, ay, aw, ah = FX[c], FY[c], FW[c], FH[c]
    local best, bestScore = nil, 1e9
    for i = 1, NITEMS do
      if i ~= c then
        local bx, by, bw, bh = FX[i], FY[i], FW[i], FH[i]
        local gap, over, off
        if dx ~= 0 then
          gap = dx > 0 and bx - (ax + aw) or ax - (bx + bw)
          over = min(ay + ah, by + bh) - max(ay, by)
          off = abs(by + bh / 2 - ay - ah / 2)
        else
          gap = dy > 0 and by - (ay + ah) or ay - (by + bh)
          over = min(ax + aw, bx + bw) - max(ax, bx)
          off = abs(bx + bw / 2 - ax - aw / 2)
        end
        if gap > -0.05 then
          -- (beside it: its distance; askew: three times how far askew on top)
          local score = gap + (over > 0.5 and 0 or (1 - over) * 3) + off * 0.05
          if score < bestScore - 0.0001 then best, bestScore = i, score end
        end
      end
    end
    if best then
      st.cursor = best
      se("ui.move")
    end
  end
  local function activate(item)
    if item <= NSPOTS then return put(item) end
    if item <= CHIP0 + #CHIPS then return setChip(item - CHIP0) end
    if item == UNDO then return undo() end
    if item == CLEAR then return clear() end
    if item == SPIN then return spin() end
  end

  function W.input(input, nav)
    if host then Hs.tick(host) end
    if st.phase == "spin" then
      if input:wasPressed("a") or input:wasPressed("start") then skip() end
      return true
    end
    if st.small and resultOn() then
      -- (the wheel is over the table: START the same again, anything else puts the result away)
      if input:wasPressed("start") then spin()
      elseif input:wasPressed("a") or input:wasPressed("b") or input:wasPressed("select") or nav.left or nav.right
        or nav.up or nav.down then dismiss() end
      return true
    end
    if input:wasPressed("b") then
      if resultOn() then
        dismiss()
        return true
      end
      local c = st.cursor
      if c <= NSPOTS and st.bets[c] > 0 then
        takeBack(c)
        return true
      end
      return false
    end
    if input:wasPressed("start") then spin()
    elseif input:wasPressed("select") then clear()
    elseif input:wasPressed("a") then activate(st.cursor)
    elseif input:wasPressed("l") then setChip(st.chip - 1)
    elseif input:wasPressed("r") then setChip(st.chip + 1)
    elseif nav.left then move(-1, 0)
    elseif nav.right then move(1, 0)
    elseif nav.up then move(0, -1)
    elseif nav.down then move(0, 1) end
    return true
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if arg == SKIP then return skip() end
    if arg == DISMISS then return dismiss() end
    if st.phase == "spin" then return end
    local item = arg - HIT
    if item >= 1 and item <= NITEMS then
      if item <= CHIP0 + #CHIPS then st.cursor = item end
      activate(item)
    end
  end

  function W.hints()
    if st.phase == "spin" then return T.list(HINTS.spin) end
    local c = st.cursor
    if c <= NSPOTS and st.bets[c] > 0 then return T.list(HINTS.on) end
    return T.list(HINTS.bet)
  end

  -- (the sign's bulbs race while the ball runs)
  function W.live() return st.phase == "spin" end

  -- (closing mid-spin: the round is settled all the same)
  function W.close()
    if st.phase == "spin" then
      st.phase = "bet"
      Ro.settle(session())
    end
  end

  -- ------- drawing (no tables made here)

  local function G() return K.graphics() end

  -- words as part of a picture (a chip's amount): centred, at a size in window pixels, never scaled with the text
  local function artText(s, cx, cy, px, c, a)
    local g = G()
    local f = K.font(px)
    g.setFont(f)
    local x, y = floor(K.X(cx) - f:getWidth(s) / 2 + 0.5), floor(K.Y(cy) - f:getHeight() / 2 + 0.5)
    K.col(C.black, 0.75 * a)
    g.print(s, x + 1, y + 1)
    K.col(c, a)
    g.print(s, x, y)
  end
  local function chipLabel(s, cx, cy, r, a)
    local d = r * 2 * K.sc
    local px = min(d * 0.5, d * 0.94 / (#s * 0.56))
    if px >= 6 then artText(s, cx, cy, px, C.white, a) end
  end

  local function layout(x, y, w, h)
    local g = 2
    local side = w >= h * 1.35
    local small = not side and h < 150
    st.small, L.side = small, side
    L.x0, L.y0, L.h0 = x, y, h
    local px, pw, top, foot = x, w, y, y + h
    local rowH = K.tap((side or small) and 11 or 12)
    L.stageH = 0
    if side then
      local d = max(20, min(h - 2, w * 0.34))
      L.wr, L.wx, L.wy = d / 2, x + d / 2, y + h / 2
      -- (the room under the wheel: Hitmontop's stage, the two centred in the height; a wheel that fills the
      -- height gives up a little of it)
      if host and h - d - 2 < 15 and h - 17 >= 60 then d = h - 17 end
      local spare = h - d - 2
      if host and spare >= 13 then
        local sh = min(spare, 24)
        L.wr, L.wx = d / 2, x + d / 2
        px, pw = x + d + 4, w - d - 4
        local top = y + (h - d - 2 - sh) / 2
        L.wy = top + d / 2
        L.stageX, L.stageY, L.stageW, L.stageH = x, top + d + 2, d, sh
      end
      px, pw = x + d + 4, w - d - 4
      L.ix, L.iy, L.iw, L.ih = px, y, pw, 8
      top = y + 8 + g
    else
      local fixed = (small and 9.6 or K.tap(12)) * 5 + PAD * 2 + rowH * 2 + g * 3
      if small then
        -- (a strip over the table: the little wheel, the bet and the last numbers beside it)
        local strip = max(20, h - fixed)
        local d = min(strip, w * 0.42)
        L.wr, L.wx, L.wy = d / 2, x + d / 2, y + strip / 2
        local ih = min(strip, 28)
        L.ix, L.iy, L.iw, L.ih = x + d + 3, y + (strip - ih) / 2, w - d - 3, ih
        top = y + strip + g
      else
        local room = max(24, h - fixed - 8 - g)
        local d = min(room - 2, w * 0.8)
        -- (a phone: the wheel at the top of its room, what's left over under it for Hitmontop's words)
        L.wr, L.wx, L.wy = d / 2, x + w / 2, K.tall() and y + d / 2 + 1 or y + room / 2
        L.ix, L.iy, L.iw, L.ih = x, y + room, w, 8
        top = y + room + 8 + g
      end
    end
    L.bx, L.by, L.bw, L.bh = px, foot - rowH, pw, rowH
    L.kx, L.ky, L.kw, L.kh = px, foot - rowH * 2 - g, pw, rowH
    L.tx, L.ty, L.tw, L.th = px, top, pw, foot - rowH * 2 - g * 2 - top
    -- (the wheel when it takes the body over)
    local br = min(w, h) / 2 - 3
    L.bwr, L.bwx, L.bwy = br, x + w / 2, y + br + 2
  end

  local function motion(t)
    local dt = mv.dt
    local wTarget, bigTarget = W_IDLE, 0
    if st.phase == "spin" then
      wTarget = W_IDLE + (W_SPIN - W_IDLE) * min(1, (st.landAt - t) / 3)
      if st.small then bigTarget = 1 end
    elseif st.small and t - st.resultAt < Ck.RESULT_T then
      bigTarget = 1
    end
    mv.w = K.approach(mv.w, wTarget, dt, 5)
    mv.big = K.approach(mv.big, bigTarget, dt, 9)
    st.wheelA = (st.wheelA + mv.w * dt) % TAU
    mv.total = Ck.roll(mv.total, st.total, dt)
    mv.chip = mv.chip and K.approach(mv.chip, st.chip, dt, 18) or st.chip
    if st.total ~= mv.bet then mv.bet, mv.betAt = st.total, t end
    mv.money = Cs.money(session())
  end

  -- ------- the wheel

  -- where the ball is: its angle, how far out (of the wheel's radius)
  local function ballAt(t)
    local u = st.phase == "spin" and max(0, st.landAt - t) or 0
    local ang = st.wheelA + (st.idx - 1) * STEP + K_REL * u ^ POW
    local rr
    if u >= DROP_FROM then
      rr = 0.86
    elseif u > DROP_TO then
      local k = (DROP_FROM - u) / (DROP_FROM - DROP_TO)
      rr = 0.86 - 0.35 * K.inOut(k) + sin(k * pi * 3) * 0.035 * (1 - k)
    else
      local k = u / DROP_TO
      rr = 0.51 + abs(sin(k * TAU)) * 0.025 * k
    end
    return ang, rr
  end

  local function drawWheel(cx, cy, R, t, numbersFor)
    local g = G()
    local X, Y, S = K.X(cx), K.Y(cy), R * K.sc
    local turn = st.wheelA
    Ck.glow(cx, cy, R * 1.35, R * 1.35, C.gold, 0.16)
    -- (the bowl: wood, the ball's track, the wheel's gold edge)
    K.col(C.black, 0.4)
    g.circle("fill", X, Y + max(1, S * 0.035), S * 1.01)
    K.col(C.woodLo)
    g.circle("fill", X, Y, S)
    K.col(C.wood)
    g.circle("fill", X, Y, S * 0.965)
    K.col(RC.trackHi)
    g.circle("fill", X, Y, S * 0.915)
    K.col(RC.track)
    g.circle("fill", X, Y, S * 0.895)
    K.col(C.goldDark)
    g.circle("fill", X, Y, S * 0.815)
    -- (the pockets: the ring with the numbers, the darker beds the ball lies in)
    local a0 = turn - STEP / 2
    for i = 1, 37 do
      local s0 = a0 + (i - 1) * STEP
      K.col(plateOf[WHEEL[i]])
      g.arc("fill", "pie", X, Y, S * 0.8, s0, s0 + STEP, 3)
    end
    for i = 1, 37 do
      local s0 = a0 + (i - 1) * STEP
      K.col(plateLo[WHEEL[i]])
      g.arc("fill", "pie", X, Y, S * 0.58, s0, s0 + STEP, 2)
    end
    K.col(C.gold, 0.85)
    g.setLineWidth(max(1, S * 0.012))
    for i = 1, 37 do
      local s0 = a0 + (i - 1) * STEP
      local cs, sn = cos(s0), sin(s0)
      g.line(X + cs * S * 0.43, Y + sn * S * 0.43, X + cs * S * 0.8, Y + sn * S * 0.8)
    end
    g.circle("line", X, Y, S * 0.58)
    g.circle("line", X, Y, S * 0.8)
    -- (the numbers, facing out, when a wedge is wide enough to read one: sized for the wheel at rest in its
    -- place, `numbersFor` its radius there, and scaled with it while it grows or shrinks -- no fonts made on the way)
    local arc = numbersFor * K.sc * 0.69 * STEP
    if arc >= 12 then
      local f = K.font(min(numbersFor * K.sc * 0.13, arc * 0.62))
      local k = R / numbersFor
      g.setFont(f)
      K.col(C.white, 0.96)
      local fh = f:getHeight() / 2
      for i = 1, 37 do
        local s = NUM[WHEEL[i]]
        local s0 = turn + (i - 1) * STEP
        g.print(s, X + cos(s0) * S * 0.69, Y + sin(s0) * S * 0.69, s0 + pi / 2, k, k, f:getWidth(s) / 2, fh)
      end
    end
    -- (the cone and its turret)
    K.col(C.woodLo)
    g.circle("fill", X, Y, S * 0.44)
    K.col(RC.cone)
    g.circle("fill", X, Y, S * 0.415)
    K.col(RC.coneHi, 0.55)
    g.circle("fill", X - S * 0.06, Y - S * 0.07, S * 0.27)
    K.col(C.gold)
    g.setLineWidth(max(1.5, S * 0.035))
    for i = 0, 3 do
      local s0 = turn + i * pi / 2
      local ex, ey = X + cos(s0) * S * 0.3, Y + sin(s0) * S * 0.3
      g.line(X, Y, ex, ey)
      g.circle("fill", ex, ey, max(1.5, S * 0.045))
    end
    K.col(C.goldDark)
    g.circle("fill", X, Y, S * 0.11)
    K.col(C.goldTop)
    g.circle("fill", X, Y, S * 0.075)
    -- (the ball)
    if st.idx then
      local ang, rr = ballAt(t)
      local bx, by, br = X + cos(ang) * S * rr, Y + sin(ang) * S * rr, max(1.8, S * 0.048)
      K.col(C.black, 0.45)
      g.circle("fill", bx + br * 0.25, by + br * 0.4, br)
      K.col(RC.ballLo)
      g.circle("fill", bx, by, br)
      K.col(RC.ball)
      g.circle("fill", bx - br * 0.18, by - br * 0.2, br * 0.72)
    end
    -- (the number that came up: the hub filled with its colour, the number large)
    if st.shown then
      local n = st.shown
      local e = K.outBack((t - st.resultAt) / POP)
      local hr = R * 0.43 * e
      K.col(C.black, 0.45)
      g.circle("fill", X, Y + max(1, S * 0.02), hr * K.sc * 1.04)
      K.col(C.goldTop)
      g.circle("fill", X, Y, hr * K.sc)
      K.col(plateOf[n])
      g.circle("fill", X, Y, hr * K.sc * 0.9)
      K.col(C.white, 0.14)
      g.ellipse("fill", X, Y - hr * K.sc * 0.42, hr * K.sc * 0.62, hr * K.sc * 0.34)
      -- (a gold ring running out from the hub as it lands)
      local k = (t - st.resultAt) / 0.6
      if k > 0 and k < 1 then
        K.col(C.goldTop, (1 - k) * 0.8)
        g.setLineWidth(max(1, S * 0.03 * (1 - k)))
        g.circle("line", X, Y, S * (0.43 + 0.6 * K.outCubic(k)))
      end
      local fs = numbersFor * 0.46 / K.textScale()   -- (a picture's number: not the text's size)
      if e > 0.6 then K.bold(NUM[n], cx - R, cy - fs * 0.62, fs, C.white, "center", R * 2, min(1, (e - 0.6) * 4)) end
    end
  end

  -- ------- the last numbers, the bet

  -- words on one line, whatever their length: centred in `room` from x when they fit, else from its left and
  -- cut at its end (never wrapped onto a second line)
  local function oneLine(label, x, y, fs, room, c, a)
    local tw = K.width(label, fs)
    if tw <= room then return K.bold(label, x + (room - tw) / 2, y, fs, c, nil, nil, a) end
    local g = G()
    if not (g.getScissor and g.intersectScissor) then return K.bold(label, x, y, fs, c, nil, nil, a) end
    local sx, sy, sw, sh = g.getScissor()
    g.intersectScissor(K.X(x), K.Y(y - fs), max(0, room * K.sc), fs * 4 * K.sc)
    K.bold(label, x, y, fs, c, nil, nil, a)
    if sx then g.setScissor(sx, sy, sw, sh) else g.setScissor() end
  end
  -- the size a label is written at in `room`: what fits, shrunk past the kit's smallest for a long word
  local function labelSize(label, size, room)
    local fs = K.fit(label, size, room)
    local tw = K.width(label, fs)
    if tw > room then fs = max(MIN_LABEL / K.textScale(), fs * room / tw) end
    return fs
  end

  -- the last numbers: slanted plates in their colours in a well, the newest rimmed in gold with a light across it
  local function drawHistory(x, y, w, h, rows, t)
    local hist = Ro.history
    local per = HISTORY / rows
    Ck.well(K.R(x, y, w, h), 2)
    local rh = (h - 1.6 - (rows - 1) * 0.8) / rows
    local lean = K.retro() and 0 or rh * 0.3
    local count = per
    if rows == 1 then count = max(3, min(HISTORY, floor((w - 2 - lean) / 7))) end
    local sw = (w - 2 - lean) / count
    local since = t - st.resultAt
    local fresh = min(1, max(0, since / 0.3))
    for i = 1, count * rows do
      local col, row = (i - 1) % count, floor((i - 1) / count)
      local n = hist[i]
      -- (the newest slides in from the left; the others step along)
      local bx = x + 1 + lean / 2 + col * sw + ((i == 1 and n) and (1 - K.outBack(min(1, max(0, since) / 0.3))) * -sw * 0.6 or 0)
      local b = K.R(bx + 0.3, y + 0.8 + row * (rh + 0.8), sw - 0.6, rh)
      if n then
        local a = i == 1 and fresh or 0.86
        if i == 1 then
          K.col(C.gold, a)
          K.slant(K.R(b[1] - 0.5 - lean / 2, b[2] - 0.5, b[3] + 1 + lean, b[4] + 1), lean)
        end
        Ck.plate(K.R(b[1] - lean / 2, b[2], b[3] + lean, b[4]), plateOf[n], plateLo[n], lean, a)
        local fs = K.fit(NUM[n], min(4.4, rh * 0.66), sw - 1.6)
        K.bold(NUM[n], b[1], b[2] + rh / 2 - fs * 0.62, fs, C.white, "center", b[3], a)
        if i == 1 then K.shine(b, 3.4) end
      else
        K.col(C.white, 0.05)
        K.slant(K.R(b[1] - lean / 2, b[2], b[3] + lean, b[4]), lean)
      end
    end
  end
  -- the bet: a well, its name on a plate, the amount rolling to its value (a little pop when it changes)
  local function drawBet(x, y, w, h)
    local b = K.R(x, y, w, h)
    Ck.well(b, 2)
    local shown = floor(mv.total + 0.5)
    local fs = min(4.8, h * 0.6)
    local mw = Ck.moneyW(shown, fs)
    local label = T("roulette.bet")
    local ls = min(3.4, h * 0.44)
    local lh = h - 2.4
    local lw = K.width(label, ls) + 5 + lh * 0.36
    if mw + lw + 4 <= w then Ck.label(label, x + 1.2, y + 1.2, lh, LOOK.plateTop, LOOK.plate, ls) end
    if mw > w - 3 and mw > 0 then fs = fs * (w - 3) / mw end
    -- (a new bet pulses it: grown by the transform round its right edge, laid out at one size -- a font made at
    -- every size the pulse passes through was a hitch)
    local k = 0.84 + 0.16 * K.outBack((mv.now - mv.betAt) / 0.22)
    local ax, ay = x + w - 1.8, y + h / 2
    local G = K.graphics()
    G.push()
    G.translate(K.X(ax), K.Y(ay))
    G.scale(k, k)
    G.translate(-K.X(ax), -K.Y(ay))
    Ck.money(shown, ax, y + (h - fs) / 2 - fs * 0.08, fs, C.gold, "right")
    G.pop()
  end
  local function drawInfo(t)
    local x, y, w, h = L.ix, L.iy, L.iw, L.ih
    if h >= 20 then
      -- (beside the little wheel: the bet over two rows of numbers)
      drawBet(x, y, w, 9)
      drawHistory(x, y + 10.5, w, h - 10.5, 2, t)
    else
      local ww = min(w * 0.42, 46)
      drawBet(x + w - ww, y, ww, h)
      drawHistory(x, y, w - ww - 2, h, 1, t)
    end
  end

  -- ------- the table

  local function spotCell(id, x, y, w, h, label, plate, clock)
    FX[id], FY[id], FW[id], FH[id] = x, y, w, h
    local b = K.R(x + 0.35, y + 0.35, w - 0.7, h - 0.7)
    if plate then
      K.col(plate)
      K.box("fill", b, 1.2)
    end
    K.ring(b, 1.2, C.white, plate and 0.22 or 0.36, 0.3)
    if st.lit and Ro.wins(id, st.lit) then
      -- (a spot that won: gold, a white flash as the ball lands, then a light crossing it now and then)
      K.col(C.gold, 0.34 + 0.18 * sin(clock * 7))
      K.box("fill", b, 1.2)
      local k = (mv.now - st.resultAt) / FLASH
      if k >= 0 and k < 1 then
        K.col(C.white, 0.7 * (1 - k))
        K.box("fill", b, 1.2)
      end
      K.ring(b, 1.2, C.goldTop, 1, 0.6)
      K.shine(b, 2.2, 0.3)
    end
    local bet = st.bets[id]
    local r = min(4.6, min(w, h) * 0.4)
    -- (a chip on it: beside the label in a long box, under it in a tall one, else over it)
    local beside = bet > 0 and K.width(label, 3.6) + 0.6 <= w - r * 2 - 3.4
    local under = bet > 0 and not beside and h >= r * 2 + 9
    if bet <= 0 or beside or under then
      local room = beside and w - r * 2 - 3.4 or w - 1.6
      -- (the numbers all at one size: what fits the widest)
      local fs = labelSize(id <= 37 and "36" or label, min(4.6, h * 0.46), room)
      oneLine(label, x + 0.8, under and y + 1.2 or y + h / 2 - fs * 0.62, fs, room, C.white)
    end
    if bet > 0 then
      local e = K.outBack((mv.now - st.putT[id]) / PUT)
      local a = st.stale and 0.4 or 1
      local ccx = beside and x + w - r - 1.6 or x + w / 2
      local ccy = (under and y + h / 2 + 3 or y + h / 2) - (1 - e) * 3
      local cr = r * (1 + (1 - e) * 0.3)
      Ck.chip(ccx, ccy, cr, bet, a)
      chipLabel(short(bet), ccx, ccy, cr, a)
    end
    if st.phase ~= "spin" then K.addHit(K.R(x, y, w, h), "win", HIT + id) end
  end
  local function drawTable(clock)
    local x, y, w, h = L.tx, L.ty, L.tw, L.th
    Ck.felt(K.R(x, y, w, h), 3, C.felt)
    local gx, gy = x + PAD, y + PAD
    local cw, ch = (w - PAD * 2) / 14, (h - PAD * 2) / 5
    -- (zero at the end, the numbers in threes going up, the columns at the other end)
    spotCell(Ro.NUMBER + 1, gx, gy, cw, ch * 3, NUM[0], RC.green, clock)
    for n = 1, 36 do
      spotCell(Ro.NUMBER + n + 1, gx + (floor((n - 1) / 3) + 1) * cw, gy + (2 - (n - 1) % 3) * ch, cw, ch, NUM[n], plateOf[n], clock)
    end
    for c = 1, 3 do spotCell(Ro.COLUMN + c, gx + 13 * cw, gy + (3 - c) * ch, cw, ch, "2:1", nil, clock) end
    for d = 1, 3 do spotCell(Ro.DOZEN + d, gx + cw + (d - 1) * 4 * cw, gy + 3 * ch, cw * 4, ch, T(DOZEN_KEY[d]), nil, clock) end
    local ey = gy + 4 * ch
    spotCell(Ro.LOW, gx + cw, ey, cw * 2, ch, "1-18", nil, clock)
    spotCell(Ro.EVEN, gx + cw * 3, ey, cw * 2, ch, T("roulette.even"), nil, clock)
    spotCell(Ro.RED_SPOT, gx + cw * 5, ey, cw * 2, ch, T("roulette.red"), RC.red, clock)
    spotCell(Ro.BLACK, gx + cw * 7, ey, cw * 2, ch, T("roulette.black"), RC.black, clock)
    spotCell(Ro.ODD, gx + cw * 9, ey, cw * 2, ch, T("roulette.odd"), nil, clock)
    spotCell(Ro.HIGH, gx + cw * 11, ey, cw * 2, ch, "19-36", nil, clock)
  end

  -- ------- the chips, the buttons, the focus

  -- the chips: on a slanted track, its thumb gliding to the one chosen (square tiles in the Retro themes)
  local function drawChipRow()
    local x, y, w, h = L.kx, L.ky, L.kw, L.kh
    local n = #CHIPS
    local lean = h * 0.32
    K.themeHold(false)
    local slanted = Ck.tabs(x + lean / 2, y, w - lean, h, n, mv.chip or st.chip)
    K.themeHold(true)
    -- (the focus on a chip takes the track's slanted shape: drawFocus)
    L.chipLean = slanted and lean or false
    local gap = slanted and 0 or 1.5
    local tw = slanted and (w - lean - 1) / n or (w - gap * (n - 1)) / n
    local x0 = slanted and x + lean / 2 + 0.5 or x
    local r0 = min(h * 0.38, tw * 0.3)
    local ms = min(4, h * 0.4)
    local words = Ck.moneyW(CHIPS[n], ms) + r0 * 2 + 6 <= tw   -- (room for the amount beside its chip)
    for i = 1, n do
      local item = CHIP0 + i
      local bx = x0 + (i - 1) * (tw + gap)
      FX[item], FY[item], FW[item], FH[item] = bx, y, tw, h
      local b = K.R(bx, y, tw, h)
      local on = st.chip == i
      if not slanted then
        Ck.pane(b, 2.4, on and 0.26 or 0.08, on and 0.6 or 0.25)
        if on then K.ring(b, 2.4, C.gold, 0.95, 0.5) end
      end
      local a = CHIPS[i] > mv.money and 0.4 or 1
      local r = r0 * (on and 1.1 or 1)
      if words then
        Ck.chip(bx + 2.6 + r0, y + h / 2, r, CHIPS[i], a)
        Ck.money(CHIPS[i], bx + r0 * 2 + 4.2, y + (h - ms) / 2 - ms * 0.08, ms, on and (slanted and C.white or C.gold) or C.text, "left")
      else
        Ck.chip(bx + tw / 2, y + h / 2, r, CHIPS[i], a)
        chipLabel(short(CHIPS[i]), bx + tw / 2, y + h / 2, r, a)
      end
      if st.phase ~= "spin" then K.addHit(b, "win", HIT + item) end
    end
  end
  local function drawButtons()
    local x, y, w, h = L.bx, L.by, L.bw, L.bh
    local gap = 2
    local uw = (w - gap * 2) * 0.27
    local sw = w - gap * 2 - uw * 2
    local spinning = st.phase == "spin"
    FX[UNDO], FY[UNDO], FW[UNDO], FH[UNDO] = x, y, uw, h
    FX[CLEAR], FY[CLEAR], FW[CLEAR], FH[CLEAR] = x + uw + gap, y, uw, h
    FX[SPIN], FY[SPIN], FW[SPIN], FH[SPIN] = x + (uw + gap) * 2, y, sw, h
    Ck.button(K.R(x, y, uw, h), T("roulette.undo"), "glass", false, HIT + UNDO, spinning or st.undoN == 0)
    Ck.button(K.R(x + uw + gap, y, uw, h), T("roulette.clear"), "glass", false, HIT + CLEAR, spinning or st.total == 0)
    if spinning then
      Ck.button(K.R(x + (uw + gap) * 2, y, sw, h), T("roulette.skip"), "gold", false, SKIP, false)
    else
      Ck.button(K.R(x + (uw + gap) * 2, y, sw, h), T("roulette.spin"), "gold", false, HIT + SPIN, st.total == 0 or st.stale)
    end
  end
  -- the focus: a gold ring gliding to what the pad is on
  local function drawFocus()
    if st.phase == "spin" then return end
    local c = st.cursor
    local dt = mv.dt
    if not mv.fx or dt <= 0 then
      mv.fx, mv.fy, mv.fw, mv.fh = FX[c], FY[c], FW[c], FH[c]
    else
      mv.fx, mv.fy = K.approach(mv.fx, FX[c], dt, 28), K.approach(mv.fy, FY[c], dt, 28)
      mv.fw, mv.fh = K.approach(mv.fw, FW[c], dt, 28), K.approach(mv.fh, FH[c], dt, 28)
    end
    local rad = c <= NSPOTS and 1.2 or (c <= CHIP0 + #CHIPS and 2.4 or 3.2)
    -- (on the chips' slanted track: a slanted ring round the chip's own slanted tab, as the thumb is drawn)
    local lean = L.chipLean
    if lean and c > CHIP0 and c <= CHIP0 + #CHIPS then
      local g = K.graphics()
      local sc = K.sc
      local x0, y0 = mv.fx - lean / 2 - 0.8, FY[c] + 0.5 - 0.8
      local w0, h0 = mv.fw + lean + 1.6, FH[c] - 1 + 1.6
      local l2 = lean * h0 / (FH[c] - 1)
      K.col(C.white, 0.12)
      K.slant(K.R(x0 + 0.8, y0 + 0.8, w0 - 1.6, h0 - 1.6), lean)
      K.col(C.gold, 0.7 + 0.3 * K.pulse())
      g.setLineWidth(max(1, 0.7 * sc))
      g.polygon("line", K.X(x0 + l2), K.Y(y0), K.X(x0 + w0), K.Y(y0), K.X(x0 + w0 - l2), K.Y(y0 + h0), K.X(x0), K.Y(y0 + h0))
      return
    end
    local b = K.R(mv.fx + 0.35, mv.fy + 0.35, mv.fw - 0.7, mv.fh - 0.7)
    -- (what's chosen: a wash, two slanted bands of light, a light crossing it; white, as the game's red would
    -- be lost on the red numbers and muddy the felt)
    K.col(C.white, 0.12)
    K.box("fill", b, rad)
    K.slash(b, 0.12, 0.08)
    K.shine(b)
    Ck.focus(b, rad)
  end

  -- ------- the result: the band across the table (under the wheel's hub when it has the body), a plate with the
  -- number in its colour slamming in on its corner, the tickets on a gold plate
  local function drawResult(clock, t, x, y, w, h)
    local since = t - st.resultAt
    if since < 0 or since > Ck.RESULT_T then return end
    local ry, rh = L.ty, L.th
    local rx, rw = L.tx, L.tw
    if st.small then
      rx, rw = x, w
      ry = L.bwy + L.bwr * 0.46
      rh = y + h - ry
    elseif L.tx > x + 1 then
      rx, rw = rx + 14, rw - 28   -- (beside the wheel: the band's slanted ends kept on the table)
    end
    Ck.result(K.R(rx, ry, rw, rh), clock, since, T(st.wordKey), st.paid, st.tone)
    local bh = st.paid > 0 and 24 or 16
    local by = ry + (rh - bh) / 2
    local out = min(1, (Ck.RESULT_T - since) / 0.3)
    -- (what came up: its plate, from the left with a knock)
    local call = mv.call
    if call and since > 0.08 then
      local e = K.outBack((since - 0.08) / 0.24)
      local a = min(1, (since - 0.08) / 0.1) * out
      local ph = 8.4
      local fs = K.fit(call, 5.4, rw * 0.5)
      local pw = K.width(call, fs) + 6 + ph * 0.36
      local px = rx + 9 - (1 - e) * 26
      local py = max(ry, by - ph - 0.2)
      local n = st.shown or 0
      if not K.retro() then
        K.col(C.goldTop, a)
        K.slant(K.R(px - 0.6, py - 0.6, pw + 1.2, ph + 1.2), ph * 0.36)
      end
      Ck.plate(K.R(px, py, pw, ph), plateOf[n], plateLo[n], ph * 0.36, a)
      if K.retro() then K.ring(K.R(px, py, pw, ph), 0, C.gold, a, 0.5) end
      K.bold(call, px, py + ph / 2 - fs * 0.62, fs, C.white, "center", pw, a)
      if e >= 1 then K.shine(K.R(px, py, pw, ph), 1.8, 0.35) end
    end
    local text = st.ticketText
    if text then
      local a = min(1, since / 0.3) * out
      local e = K.outBack((since - 0.2) / 0.25)
      local fs = K.fit(text, 4.2, rw - 14)
      local tw = K.width(text, fs) + 9
      -- (under the band; no room there: over its other corner, across from the number's plate)
      local py, px = by + bh + 3, rx + (rw - tw) / 2
      if py + 8 > ry + rh then py, px = by - 6.8, rx + rw - tw - 8 end
      local b = K.R(px, py + (1 - e) * 5, tw, 8)
      Ck.plate(b, C.goldTop, C.goldDark, 2.6, a * min(1, e + 0.2))
      K.bold(text, b[1], b[2] + 4 - fs * 0.62, fs, C.cardInk, "center", tw, a * min(1, e + 0.2))
      K.shine(b, 1.6, 0.4)
    end
  end

  -- Hitmontop. Wide: its stage under the wheel. Upright: by the wheel's foot, its panel over the last numbers
  local STAGE_TOP, STAGE_FOOT = { 214, 170, 86 }, { 120, 84, 34 }
  local function wind(cx, foot, r, t)
    -- (twirling: two rings of wind widening round its feet)
    local g = K.graphics()
    g.setLineWidth(max(1, 0.35 * K.sc))
    for i = 0, 1 do
      local u = (t * 1.8 + i * 0.5) % 1
      K.col(C.white, 0.5 * (1 - u))
      g.ellipse("line", K.X(cx), K.Y(foot), r * (0.5 + u) * K.sc, r * (0.5 + u) * 0.3 * K.sc)
    end
  end
  local function infoPanel(fs, face)
    -- (over the last numbers: beside the bet in one row, under it in two)
    local x, y, w, h = L.ix, L.iy, L.iw, L.ih
    if h >= 20 then y, h = y + 10.5, h - 10.5 else w = w - min(w * 0.42, 46) - 2 end
    local bh = Hs.bubbleH(host, w, fs, face)
    -- (a phone's lines are taller than the strip: grown upwards, off the table)
    if K.tall() then y = min(y, y + h - bh - 2.4) end
    Hs.bubble(host, K.R(x, y + 2.4, w, max(h - 2.4, bh)), nil, nil, fs, 1, face)
  end
  local function drawHost(t)
    if not host then return end
    local spinning = st.phase == "spin"
    local talk = Hs.alpha(host) > 0.01 and mv.big < 0.5
    if L.stageH > 0 then
      local x, y, w, h = L.stageX, L.stageY, L.stageW, L.stageH
      local px = Ck.snap(min(h - 3.5, 22) / 29)
      local half = 12 * px
      local foot = y + h - 2.2
      -- (in the middle of its stage; aside while it talks)
      -- (a stage too narrow for its panel: the panel over the last numbers, as upright)
      local beside = w - half * 2 - 8 >= 44
      local want = (talk and beside) and x + half + 3 or x + w / 2
      mv.hostX = mv.hostX and K.approach(mv.hostX, want, mv.dt, 9) or want
      local cx = mv.hostX
      local g = K.graphics()
      local dr = half * 1.35
      K.col(C.black, 0.4)
      g.ellipse("fill", K.X(cx), K.Y(foot + 1.1), dr * 1.06 * K.sc, dr * 0.3 * K.sc)
      K.col(STAGE_FOOT)
      g.ellipse("fill", K.X(cx), K.Y(foot + 0.7), dr * K.sc, dr * 0.28 * K.sc)
      K.col(STAGE_TOP)
      g.ellipse("fill", K.X(cx), K.Y(foot), dr * K.sc, dr * 0.28 * K.sc)
      K.col(C.white, 0.35)
      g.setLineWidth(max(1, 0.3 * K.sc))
      g.ellipse("line", K.X(cx), K.Y(foot), dr * 0.72 * K.sc, dr * 0.2 * K.sc)
      Hs.spot(cx, foot, dr * 1.2)
      if spinning then wind(cx, foot, dr, t) end
      Hs.sprite(host, cx, foot, px)
      if talk and not beside then
        infoPanel(3.3, nil)
      elseif talk then
        local bx = x + half * 2 + 8
        local bw = x + w - bx
        local fs = 3.4
        local bh = min(h - 3, Hs.bubbleH(host, bw, fs))
        Hs.bubble(host, K.R(bx, y + 2.6 + (h - 3 - bh) / 2, bw, bh), cx + half, foot - h * 0.4, fs)
      end
      return
    end
    local stands = not st.small and not L.side
    if stands then
      local px = Ck.snap(min(L.wr * 0.5, 24) / 29)
      local cx, foot = max(L.x0 + 12 * px + 1, L.wx - L.wr - 4), L.wy + L.wr - 1
      Hs.spot(cx, foot, 14 * px)
      if spinning then wind(cx, foot, 13 * px, t) end
      Hs.sprite(host, cx, foot, px)
    end
    if talk then infoPanel(3.3, (not stands) and 8 or nil) end
  end

  function W.draw(body, clock, portrait)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local t = now()
    mv.dt = mv.lastT and max(0, min(0.05, t - mv.lastT)) or 0
    mv.lastT, mv.now = t, t
    layout(x, y, w, h)
    advance(t)
    motion(t)
    K.themeHold(true)
    drawInfo(t)
    drawTable(clock)
    drawChipRow()
    drawButtons()
    st.geo = true
    drawFocus()
    -- (small: the wheel over everything while it spins and shows what came up)
    local big = mv.big
    if big > 0.01 then
      K.col(C.black, 0.78 * big)
      K.box("fill", K.R(x - 3, y, w + 6, h + 3), 0)
    end
    local e = K.inOut(big)
    local R = L.wr + (L.bwr - L.wr) * e
    drawWheel(L.wx + (L.bwx - L.wx) * e, L.wy + (L.bwy - L.wy) * e, R, t, big > 0.5 and L.bwr or L.wr)
    drawHost(t)
    drawResult(clock, t, x, y, w, h)
    Ck.particles(clock, body)
    K.themeHold(false)
    if st.toastOn and not K.toast(st.toast, clock, body, C.red, C.green, K.UI.hud) then st.toastOn = false end
    if st.phase == "spin" then
      K.addHit(body, "win", SKIP)
    elseif big > 0.5 then
      K.addHit(body, "win", DISMISS)
    end
  end

  return W
end
