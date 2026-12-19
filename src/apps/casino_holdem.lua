-- Texas Hold'em: the Casino's poker table (the model is src/casino/holdem.lua, Cs.holdem): no-limit, the player
-- and three computer opponents.
--
-- The show: first the tables (three cards: the blinds and the buy-in, each word on a slanted plate, the card
-- under the cursor lit, dimmed when the R-Chips held can't cover its buy-in; a stack waiting from before: Carry
-- on or Cash out, the chips in a well). Every amount is R-Chips (Ck.money draws the chip mark and the number).
-- Then an oval of blue felt: the player at the bottom with their two cards face up, the three opponents round it (left, across, right; along the top when the window is upright), each a slanted plate
-- with a name and a stack, two card backs (turned over at a showdown, gone when folded), the chips bet this
-- round in front of them, the dealer's button, and what they last did on a small slanted plate in the action's
-- colour that pops in. The board's five cards in the middle, dealt one by one, the pot (and side pots) on a
-- plate over them, rolling to its value. The seat to act is in the table's colour inside a bright rim, a light
-- crossing it; a folded one is dimmed. The opponents act one at a time, about 0.6 s each (A or a tap hurries
-- them); bets fly to the pot when a round ends; at a showdown the hands turn over, the winning five lift, the
-- hand's name slams in on a plate over the board, the winner's plate turns gold, the pot goes to them, and a
-- win of the player's is told across the table with coins. The Retro themes keep boxes, pills and rings.
-- The model decides everything; the window only shows it.
--   buttons  the tables: the pad a table, A sit down, B back to the Casino; the player's turn: Left / Right
--            Fold | Check or Call | Raise, Up / Down the raise's amount, SELECT (or R) the next of least / half
--            the pot / the pot / all-in, A does it, B nothing; the others' turns: A hurries, START skips to the
--            hand's end once folded; between hands: A Deal (Left / Right to Leave), B cashes out
--   touch    a table; Fold, Check / Call, Raise, the arrows by the amount, the amount itself (the next step) or
--            Min / 1/2 / Pot / Max; the table to hurry; Skip; Deal, Leave, Rebuy
--
--   window(ctx, env) -> win (hosted by src/apps/casino.lua)
-- Hit args 5001..5099. Every sound it plays is queued as it opens (env.prewarm).

local floor, max, min, sin, abs = math.floor, math.max, math.min, math.sin, math.abs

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
              raise = "holdem.act.raise", allin = "holdem.act.allin" }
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
local BUB = { fold = C2.fold, check = C2.check, call = C2.call, bet = C2.raise, raise = C2.raise, allin = C2.allin }

local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Cs, T = env.K, env.casino, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  local C, Hd = Ck.C, Cs.holdem
  local look = Ck.STAGE.poker
  local W = { title = "Backroom Hold 'Em", look = look }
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
  }
  W.state = st
  local mv = {
    lastT = nil, dt = 0, stack = { false, false, false, false }, who = { 0, 0, 0, 0 }, pot = nil,
    betSeen = { 0, 0, 0, 0 }, flyAmt = { 0, 0, 0, 0 }, flyT = { -100, -100, -100, -100 }, amount = nil,
    -- (the pot's last value and when it changed -- it pops --, the presets' thumb)
    potWas = 0, potAt = -100, tab = nil,
  }
  -- the table's places, worked out each frame from the body (numbers only)
  local L = {
    x = 0, y = 0, w = 0, h = 0, th = 0, up = false, small = false, u = 1, cx = 0, barY = 0, barH = 12,
    pw = 44, ph = 12.5, ocw = 7.5, och = 10.5, bcw = 12, bch = 17, mcw = 15, mch = 21, chipR = 2.3,
    sx = { 0, 0, 0, 0 }, sy = { 0, 0, 0, 0 }, kx = { 0, 0, 0, 0 }, ky = { 0, 0, 0, 0 }, bx = { 0, 0, 0, 0 },
    by = { 0, 0, 0, 0 }, bal = { 0, 0, 0, 0 }, ux = { 0, 0, 0, 0 }, uy = { 0, 0, 0, 0 }, ual = { 0, 0, 0, 0 },
    uw = { 40, 40, 40, 40 }, bw = { 60, 24, 60, 24 }, potY = 0, boardX = 0, boardY = 0, myX = 0, myY = 0, plateW = 40,
  }
  local toastRec = { text = "", bad = true, t = 0 }
  local function toast(key, bad)
    toastRec.text, toastRec.bad, toastRec.t = T(key), bad == true, now()
    st.toast = toastRec
    se(bad == true and "ui.deny" or "ui.confirm")
  end
  local ticketsText = K.textCache(function(n) return T.f("holdem.tickets", n) end)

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
  end
  local function afterStep(S, ev, t)
    local kind = ev.kind
    if kind == "turn" then
      st.nextAt = nil
    elseif kind == "act" then
      st.bubT[ev.seat] = t
      if not st.quiet then se(ACT_SE[ev.action] or "SE_PIN") end
      st.nextAt = t + (S.seats[1].folded and PACE.folded or PACE.act)
    elseif kind == "street" then
      for b = ev.from, ev.to do st.boardT[b] = st.quiet and t - 1 or t + (b - ev.from) * 0.13 end
      for i = 1, SEATS do
        local p = S.seats[i]
        if not p.folded and not p.allin then st.bubT[i] = -100 end
      end
      if not st.quiet then se("SE_BALL_TRAY_BALL") end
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
  end

  -- ------- what the player does

  -- (a press meant for the hand that just ended isn't a Deal: a moment first, longer when cards were shown)
  local function settled()
    return not st.overT or now() - st.overT >= (st.showT and PACE.again or PACE.againFold)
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
    for b = 1, 5 do st.boardT[b] = -100 end
    mv.pot = 0
    se("SE_BALL_TRAY_ENTER")
  end
  local function leave()
    local cashed, tickets, bought = Hd.leave(session())
    st.screen, st.cursor, st.nextAt, st.mine = "tables", 1, nil, false
    if not cashed then return end
    st.cashT, st.cashAmt = now(), cashed
    st.cashTone = cashed > bought and "win" or (cashed == bought and "push" or "lose")
    st.note = tickets and tickets > 0 and ticketsText(tickets) or nil
    if cashed > bought then Ck.burst(L.cx, L.y + L.h * 0.5, 20) end
    se(cashed > 0 and "SE_M_PAY_DAY" or "ui.back")
  end
  local function sit(i)
    local ok, why = Hd.sit(session(), i)
    if not ok then return toast(REASON[why] or REASON.other, true) end
    st.screen, st.focus, st.cashT, st.note = "table", 1, nil, nil
    st.overT, st.showT, st.resT, st.nextAt, st.mine = nil, nil, nil, nil, false
    for k = 1, SEATS do mv.stack[k], mv.betSeen[k], mv.flyT[k], st.bubT[k] = false, 0, -100, -100 end
    mv.pot = nil
    se("SE_VEND")
  end
  local function carryOn()
    if not Hd.seated() then return end
    st.screen, st.focus, st.cashT, st.note = "table", 1, nil, nil
    st.overT, st.showT, st.resT, st.nextAt, st.mine = nil, nil, nil, nil, false
    for k = 1, SEATS do mv.stack[k], mv.betSeen[k], mv.flyT[k], st.bubT[k] = false, 0, -100, -100 end
    mv.pot = nil
    se("ui.confirm")
  end
  local function rebuy()
    local ok, why = Hd.rebuy(session())
    if not ok then return toast(REASON[why] or REASON.other, true) end
    st.focus = 1
    se("SE_VEND")
  end
  local function acted(ok, why)
    if not ok then return toast(REASON[why] or REASON.other, true) end
    local S = Hd.state()
    local t = now()
    st.bubT[1], st.mine = t, false
    se(ACT_SE[S.seats[1].last] or "SE_PIN")
    st.nextAt = t + PACE.mine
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

  local cur
  local function pressed(k) return cur:wasPressed(k) end
  function W.input(input, nav)
    cur = input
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
    Hd.settle(session())
  end

  -- ------- drawing (no tables made here)

  local function G() return K.graphics() end

  -- where everything goes: the opponents left / across / right of the felt (wide), or along its top (upright)
  local function layout(x, y, w, h)
    local up = h > w * 0.8
    L.x, L.y, L.w, L.h, L.up, L.cx = x, y, w, h, up, x + w / 2
    L.barH = up and 23 or 12
    L.barY = y + h - L.barH + 1.5
    local th = h - L.barH
    L.th = th
    if not up then
      local u = max(1, min(1.3, th / 82))
      L.u, L.small = u, false
      L.pw, L.ph = max(40, min(56, w * 0.2)), 12.5
      L.ocw, L.och = 7.5 * u, 10.5 * u
      L.bcw, L.bch = 12 * u, 17 * u
      L.mcw, L.mch = 15 * u, 21 * u
      L.chipR = 2.3
      local used = 1.2 + L.ph + 1 + 5 + 1 + 6 + 1 + L.bch + 1.5 + 5 + 1.5 + L.mch + 2.5
      local g = max(0, min(6, (th - used) / 5))
      local yy = y + 1.2 + max(0, (th - used - g * 5) / 2)
      -- the one across
      L.sx[3], L.sy[3] = L.cx - L.pw / 2, yy
      L.kx[3], L.ky[3] = L.cx + L.pw / 2 + 1.5, yy + 0.8
      L.ux[3], L.uy[3], L.ual[3], L.uw[3] = L.cx - L.pw / 2 - 2, yy + 3.4, 1, 44
      yy = yy + L.ph + 1 + g
      L.bx[3], L.by[3], L.bal[3] = L.cx, yy + 5, 0
      yy = yy + 5 + 1 + g
      L.potY = yy
      yy = yy + 6 + 1 + g
      L.boardY = yy
      yy = yy + L.bch + 1.5 + g
      L.bx[1], L.by[1], L.bal[1] = L.cx, yy + 5, 0
      yy = yy + 5 + 1.5 + g
      L.myY = yy
      -- the ones at the sides: a bubble, the plate, the cards under it with the bet beside them
      local bh = 5.6 + 1 + L.ph + 1 + L.och * 1.25
      local top = y + max(1, (th - bh) / 2)
      local cardsW = L.ocw * 1.25 * 2 + 1
      L.sx[2], L.sy[2] = x + 1.5, top + 6.6
      L.kx[2], L.ky[2] = x + 3, top + 6.6 + L.ph + 1
      L.bx[2], L.by[2], L.bal[2] = x + 3 + cardsW + 2 + L.chipR, top + 6.6 + L.ph + 1 + L.och * 0.82, -1
      L.ux[2], L.uy[2], L.ual[2], L.uw[2] = x + 2, top, -1, L.pw + 6
      L.sx[4], L.sy[4] = x + w - 1.5 - L.pw, top + 6.6
      L.kx[4], L.ky[4] = x + w - 3 - cardsW, top + 6.6 + L.ph + 1
      L.bx[4], L.by[4], L.bal[4] = x + w - 3 - cardsW - 2 - L.chipR, top + 6.6 + L.ph + 1 + L.och * 0.82, 1
      L.ux[4], L.uy[4], L.ual[4], L.uw[4] = x + w - 2, top, 1, L.pw + 6
      L.bw[2], L.bw[3], L.bw[4] = 26, 60, 26
    else
      local u = max(1, min(1.45, th / 103, w / 114))
      L.u, L.small = u, u < 1.15
      local col = w / 3
      L.pw, L.ph = col - 2, L.small and 10.5 or 12.5
      L.ocw, L.och = 5.6 * u, 8 * u
      L.bcw = min(13 * u, (w - 10 - 6) / 5)
      L.bch = L.bcw * 1.42
      L.mcw, L.mch = 15 * u, 21 * u
      L.chipR = L.small and 1.7 or 2.3
      local cardsW = L.ocw * 1.25 * 2 + 1
      for i = 2, SEATS do
        local cx0 = x + (i - 2) * col
        L.sx[i], L.sy[i] = cx0 + 1, y + 1.5
        L.kx[i], L.ky[i] = cx0 + 2.5, y + 1.5 + L.ph + 1
        L.bx[i], L.by[i], L.bal[i] = cx0 + 2.5 + cardsW + 1.5 + L.chipR, y + 1.5 + L.ph + 1 + L.och * 0.9, -1
        L.ux[i], L.uy[i], L.ual[i], L.uw[i] = cx0 + col / 2, y + 1.5 + L.ph + 1 + L.och * 1.25 + 1, 0, col - 1
        L.bw[i] = col - (2.5 + cardsW + 1.5 + L.chipR * 2 + 1.2) - 1
      end
      local top = y + 1.5 + L.ph + 1 + L.och * 1.25 + 1 + 5.6
      local used = 1.5 + 6 + 1.5 + L.bch + 1.5 + 5.5 + 1.5 + L.mch + 2
      local room = y + th - top
      local g = max(0, min(7, (room - used) / 5))
      local yy = top + 1.5 + g + max(0, (room - used - g * 5) / 2)
      L.potY = yy
      yy = yy + 6 + 1.5 + g
      L.boardY = yy
      yy = yy + L.bch + 1.5 + g
      L.bx[1], L.by[1], L.bal[1] = L.cx, yy + 5, 0
      yy = yy + 5.5 + 1.5 + g
      L.myY = yy
    end
    L.boardX = L.cx - (L.bcw * 5 + 6) / 2
    L.myX = L.cx - (L.mcw * 2 + 1.5) / 2
    L.plateW = min(L.up and 46 or L.pw, x + w - 2 - (L.myX + L.mcw * 2 + 1.5 + 2.5))
    L.ux[1], L.uy[1], L.ual[1], L.uw[1] = L.myX - 2.5, L.myY + L.mch * 0.5, 1, L.myX - 2.5 - x - 1
  end

  -- a rolling readout's number: whole small blinds on its way (numbers seen before, mostly: each new one is a
  -- new text), the amount itself once there
  local function rolling(shown, target, q)
    if shown == target then return target end
    return floor(shown / q + 0.5) * q
  end

  -- a word and maybe an amount on one line, centred in b: a button's face
  local function face(b, word, amount, ink, size)
    local fs = size or min(4.6, b[4] * 0.5)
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

  -- a bubble: a word (and an amount) on a small slanted plate in the action's colour, popping in (a pill in the
  -- Retro themes); al -1: its left at x, 0: centred on x, 1: its right at x
  local function bubble(x, y, al, room, word, amount, c, e)
    if e <= 0 then return end
    local fs = 3.5
    local retro = K.retro()
    local lean = retro and 0 or 2
    local tw = K.width(word, fs)
    local total = tw + (amount and amount > 0 and 1.2 + Ck.moneyW(amount, fs) or 0)
    if total > room - 4 - lean then
      fs = fs * (room - 4 - lean) / total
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

  -- chips and their amount: al -1 the chips at x and the amount to their right, 1 to their left, 0 both centred on x
  local function betAt(x, foot, al, amount, r, room)
    if amount <= 0 then return end
    local fs = L.small and 3.4 or 3.7
    local mw = Ck.moneyW(amount, fs)
    if room and mw > room then
      fs = fs * room / mw
      mw = room
    end
    local cx = x
    if al == 0 then cx = x - (mw + 1.2) / 2 end
    Ck.chips(cx, foot, r, amount, 4)
    local ty = foot - fs - 0.5
    if al > 0 then Ck.money(amount, cx - r - 1.2, ty, fs, C.text, "right")
    else Ck.money(amount, cx + r + 1.2, ty, fs, C.text) end
  end

  -- is this card one of the winner's five?
  local function inBest(S, card)
    if not st.showT or S.winner == 0 then return false end
    local best = S.seats[S.winner].best
    return best[1] == card or best[2] == card or best[3] == card or best[4] == card or best[5] == card
  end
  -- a hole card on its way from the middle of the table (the k-th of the seat's two)
  local function holeCard(S, i, k, x, y, w, h, card, face_, a, t)
    local order = (i - st.sbSeat) % SEATS + (k - 1) * SEATS
    local e = K.outCubic((t - st.dealT - order * 0.06) / 0.24)
    if e <= 0 then return end
    local sx, sy = L.cx - w / 2, L.boardY + (L.bch - h) / 2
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

  -- a seat's plate, slanted: a name and a stack. The seat to act is in the table's colour inside a bright rim, a
  -- light crossing it; the winner's is gold; a folded one dimmed (the Retro themes: a box, a ring round it)
  local function plate(S, i, x, y, w, h, t, dt)
    local p = S.seats[i]
    local b = K.R(x, y, w, h)
    local turn = S.on and S.turn == i
    local out = S.on and p.folded
    local wins = S.phase == "over" and p.won > 0 and st.overT and t - st.overT > PACE.payAt
    local retro = K.retro()
    local lean = retro and 0 or (L.small and 2 or 2.6)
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
    local dealer = S.button == i and (S.on or S.phase == "over")
    local fs = L.small and 3.6 or 3.9
    local name = T(p.name)
    local room = w - 4 - lean - (dealer and 5 or 0)
    local ns = K.fit(name, fs, room)
    K.bold(name, x + 2 + lean, y + 1.1 + (fs - ns) * 0.5, ns, (i == 1 and (retro or not (turn or wins))) and C.gold or C.text)
    -- (the stack rolling; a new face: straight to theirs)
    if mv.who[i] ~= p.person or not mv.stack[i] then mv.who[i], mv.stack[i] = p.person, p.stack end
    mv.stack[i] = Ck.roll(mv.stack[i], p.stack, dt)
    local shown = rolling(mv.stack[i], p.stack, S.sb)
    local sx = x + 2 + lean * 0.4
    if p.allin and S.on then
      K.bold(T("holdem.act.allin"), sx, y + h - fs - 1.4, fs, C2.allin)
    else
      local mw = Ck.money(shown, sx, y + h - fs - 1.4, fs, out and C.soft or C.white)
      -- (how they play, where there's the room)
      local left = w - mw - 6 - lean * 1.2
      if p.style and not L.small and left > 12 then
        local word = T(p.style)
        K.text(word, sx + mw + 2, y + h - 4.6, K.fit(word, 3, left), (turn or wins) and C.text or C.soft, "right", left)
      end
    end
    if out then K.setFade(f) end
    if dealer then dealerAt(x + w - 3.2, y + 3.2, 2.4) end
    if retro then
      if turn then K.ring(K.R(x - 0.6, y - 0.6, w + 1.2, h + 1.2), 3, C2.turn, 0.75 + 0.25 * K.pulse(), 0.8) end
      if wins then K.ring(K.R(x - 0.6, y - 0.6, w + 1.2, h + 1.2), 3, C2.win, 0.75 + 0.25 * K.pulse(), 0.8) end
    end
  end

  -- a seat's bubble: what it did, a newcomer, at the end its hand or its win
  local function seatBubble(S, i, t)
    local p = S.seats[i]
    local x, y, al, room = L.ux[i], L.uy[i], L.ual[i], L.uw[i]
    if S.phase == "over" then
      if not st.overT then return end
      if p.won > 0 then
        local e = K.outBack((t - st.overT - (st.showT and 0.5 or 0.1)) / 0.22)
        bubble(x, y, al, room, T("holdem.act.wins"), p.won, C2.allin, e)
      elseif st.showT and p.shown and not p.folded then
        bubble(x, y, al, room, T(HANDS[p.cat] or HANDS[1]), 0, C2.hand, K.outBack((t - st.showT - 0.5) / 0.22))
      elseif p.folded then
        bubble(x, y, al, room, T(ACT.fold), 0, C2.fold, 1)
      end
      return
    end
    if not S.on then return end
    local e = K.outBack((t - st.bubT[i]) / 0.18)
    if p.folded then
      bubble(x, y, al, room, T(ACT.fold), 0, C2.fold, e)
    elseif st.bubT[i] > -50 and ACT[p.last] then
      local amount = (p.last == "check" or p.last == "fold") and 0 or p.lastAmt
      bubble(x, y, al, room, T(ACT[p.last]), amount, BUB[p.last], e)
    elseif i > 1 and p.fresh == S.hand and S.phase == "preflop" then
      bubble(x, y, al, room, T("holdem.act.new"), 0, C2.new, K.outBack((t - st.dealT) / 0.25))
    end
  end

  -- an opponent: the plate, two cards (backs; faces at a showdown; none once folded), the bet, the bubble
  local function drawSeat(S, i, t, dt)
    local p = S.seats[i]
    plate(S, i, L.sx[i], L.sy[i], L.pw, L.ph, t, dt)
    local kx, ky, cw, ch = L.kx[i], L.ky[i], L.ocw, L.och
    if (S.on or S.phase == "over") and p.inHand and not p.folded then
      if p.shown and st.showT then
        -- (turning over, a little bigger)
        local e = K.inOut((t - st.showT - 0.08 * i) / 0.4)
        local s = 1 + 0.25 * e
        local w2, h2 = cw * s, ch * s
        local a = (S.winner == i or p.won > 0) and 1 or 0.8
        Ck.card(kx, ky, w2, h2, p.c1, e, a)
        Ck.card(kx + w2 + 1, ky, w2, h2, p.c2, e, a)
        if S.winner == i then
          if inBest(S, p.c1) then winRing(kx, ky, w2, h2, t) end
          if inBest(S, p.c2) then winRing(kx + w2 + 1, ky, w2, h2, t) end
        end
      else
        holeCard(S, i, 1, kx, ky, cw, ch, 0, 0, 1, t)
        holeCard(S, i, 2, kx + cw * 0.72, ky, cw, ch, 0, 0, 1, t)
      end
    end
    betAt(L.bx[i], L.by[i], L.bal[i], p.bet, L.chipR, L.bw[i])
    seatBubble(S, i, t)
  end

  -- the player: two cards face up, the plate beside them, the bet over them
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
    plate(S, 1, px, y + (ch - L.ph) / 2, L.plateW, L.ph, t, dt)
    betAt(L.bx[1], L.by[1], L.bal[1], p.bet, L.chipR, L.bw[1])
    seatBubble(S, 1, t)
  end

  -- the pot (and side pots) over the board, the board's five places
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
      local retro = K.retro()
      local total = wordPlateW(word, main, 6.4, fs)
      if sides then
        for k = 2, S.nPots do total = total + 1.5 + wordPlateW(sideWord, S.pots[k], 5.4, ls + 0.3) end
      end
      -- (too long for the table: everything smaller)
      local most = L.w - 6 - r * 2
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

  -- the bar under the table: the player's buttons, the raise's amount; between hands Deal and Leave
  local function drawBar(S, t)
    local x, y, w = L.x, L.barY, L.w
    local rowH, gap = 10, 2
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
        if L.up then wordPlate(T("holdem.folded"), nil, x + 1, sy + 1.8, 6.4, C2.plateTop, C2.plateDeep, 3.8, nil, w - bw - 3) end
      elseif L.up and not mine then
        local word = T("holdem.wait")
        local ww = min(w - 2, wordPlateW(word, nil, 6.4, 3.8))
        wordPlate(word, nil, x + (w - ww) / 2, sy + 1.8, 6.4, C2.plateTop, C2.plateDeep, 3.8, nil, w - 2)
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

  -- the showdown's hand, named on a plate that slams in over the board from the left (gold when it's the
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
    local y = L.boardY - h - 2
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
    local fb = K.R(x, y + 0.5, w, L.th - 1.5)
    Ck.felt(fb, L.up and min(w, L.th) * 0.2 or min(L.th * 0.5, 34), C.feltBlue)
    if S.on and not st.mine then K.addHit(fb, "win", A.HURRY) end
    drawMiddle(S, t, dt)
    for i = 2, SEATS do drawSeat(S, i, t, dt) end
    drawMe(S, t, dt)
    drawFlights(S, t)
    drawHandName(S, t)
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
    local lh, ls, fs, gs = 5.2, 3.3, 4.6, 5.4
    local bw = Ck.moneyW(tb.sb, fs) + Ck.moneyW(tb.bb, fs) + K.width("/", fs) + 2
    if side then
      ty = y + (h - 14) / 2
      local p1 = wordPlate(T("holdem.blinds"), nil, tx, ty, lh, look.plateTop, look.plate, ls)
      local p2 = wordPlate(T("holdem.buyIn"), nil, tx, ty + 8.4, lh, look.plateTop, look.plate, ls)
      local vx = tx + max(p1, p2) + 2
      local left = x + w - 2 - vx
      if bw > left then fs = fs * left / bw end
      local mx = vx + Ck.money(tb.sb, vx, ty + (lh - fs) / 2 - 0.3, fs, C.text)
      K.text("/", mx + 1, ty + (lh - fs) / 2 - 0.3, fs, C.soft)
      Ck.money(tb.bb, mx + 2 + K.width("/", fs), ty + (lh - fs) / 2 - 0.3, fs, C.text)
      local gw = Ck.moneyW(tb.buy, gs)
      if gw > left then gs = gs * left / gw end
      Ck.money(tb.buy, vx, ty + 8.4 + (lh - gs) / 2 - 0.3, gs, C.gold)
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
      local title = T(seat and "holdem.yourSeat" or "holdem.choose")
      local hw = min(w - 4, wordPlateW(title, nil, 7.2, 4.4))
      wordPlate(title, nil, x + (w - hw) / 2, y + 0.6, 7.2, look.plateTop, look.plate, 4.4, nil, w - 4)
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
      Ck.button(K.R(b[1] + 4, b[2] + ph - 14, bw, 11), T("holdem.carryOn"), "gold", st.cursor == 1, A.CARRY)
      Ck.button(K.R(b[1] + 4 + bw + 2, b[2] + ph - 14, bw, 11), T("holdem.cashOut"), "glass", st.cursor == 2, A.CASH)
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
