-- Rapidash Racing, in the Casino (the model is src/casino/race.lua, Cs.race): six Rapidash and Ponyta over
-- 400 m, bet on to win or to place and watched as it's run.
--
-- The card: the six runners as rows (the lane's numbered cloth, the racer standing, its name and style, its
-- Win and Place odds), Win | Place, the stake, what the bet would pay, Bet & Race, and Next race to pass. The
-- odds come up a moment after the runners: the model runs the field a few hundred times for them, a few runs a
-- frame (and the next card's while a race is shown).
-- The race: the track from the side, six lanes, the camera on the leader (kept towards the right; the post
-- comes into view and stops there), the stands sliding by slowly, the rails and the distance posts with the
-- track, the near rail faster. Each runner gallops at its own pace under its lane's cloth, dust behind it,
-- pitched forward on a stumble, streaks on a burst, three hops for the winner past the post; the player's has
-- a gold arrow over it and its lane lit. Above (below,
-- when upright): the whole course as a strip with six numbered dots (lined up in their order when they're
-- close), the commentary's line, and when upright the running order with the names.
-- The race was run when the bet was placed: every sentence of the commentary is made then, and shown at its time.
-- The finish: the first three with their margins, the bet won or lost, the banner and its coins, the tickets.
-- The glass themes' look (the Retro themes keep the plain one): the chosen row lit (Ck.chosen), the lane numbers
-- slanted saddle-cloth plates, headings and readouts' words on plates, Win | Place a slanted track (Ck.tabs),
-- the commentary on a plate that slides as its line changes, "And they're off!" and the winner's line on plates
-- that slam in over the stands, 1st / 2nd / 3rd on gold, silver and bronze plates, Won / Lost on green / red.
--   buttons  the card: Up / Down a runner (past the ends: the stake, then the buttons), Left / Right Win |
--            Place (on the stake: less / more; on the buttons: the other one), SELECT Win | Place, A or START
--            Bet & Race (A on Next race: the next card), L / R the stake, B the Casino
--            the race: A or START skips to the finish ; the finish: A the next race
--   touch    a runner's row, Win | Place, the stake's arrows, Bet & Race, Next race; the track (or Skip) to
--            skip; Next race at the finish
--
--   window(ctx, env) -> win (the Casino hosts it: src/apps/casino.lua)

local floor, max, min, sin, abs, exp, pi = math.floor, math.max, math.min, math.sin, math.abs, math.exp, math.pi

-- every sound the window plays, by when it's needed (queued when it opens)
local SOUNDS = {
  { 2, { "SE_PIN", "SE_BALL_CLICK", "SE_BALL_BOUNCE_1", "SE_APPLAUSE" } },
  { 3, { "SE_M_PAY_DAY", "SE_SHINY", "SE_BALL_TRAY_ENTER" } },
  { 4, { "SE_SELECT", "SE_FAILURE", "SE_BAG_CURSOR" } },
}
local GATE = 1.8                 -- seconds in the gates before the off
local HOOF = 0.3                 -- seconds between hoofbeats
local SHOW_AFTER = 1.0           -- the finish comes up this long after the third one home
local STUMBLE_T = 0.6            -- seconds a stumbling runner is pitched forward
-- hit args
local RUNNER, KIND, STAKE_DOWN, STAKE_UP, BET, NEXT, SKIP, AGAIN = 100, 200, 211, 212, 213, 214, 220, 221

-- each lane's cloth and the number on it (a race's saddle cloths: red, white, blue, yellow, green, black)
local LANE_C = { { 222, 48, 62 }, { 240, 240, 240 }, { 52, 110, 228 }, { 250, 208, 50 }, { 52, 170, 90 }, { 34, 30, 44 } }
local LANE_INK = { { 255, 255, 255 }, { 34, 30, 44 }, { 255, 255, 255 }, { 34, 30, 44 }, { 255, 255, 255 }, { 250, 208, 50 } }
-- the track at night
local TR = {
  skyTop = { 22, 16, 54 }, skyFoot = { 96, 46, 66 }, stand = { 20, 13, 38 }, standHi = { 50, 34, 80 },
  lamp = { 255, 226, 150 }, hedge = { 30, 92, 56 }, dirtA = { 150, 98, 58 }, dirtB = { 138, 88, 50 },
  dirtDark = { 92, 56, 30 }, rail = { 244, 240, 232 }, fore = { 36, 22, 16 }, dust = { 232, 204, 166 },
  post = { 226, 54, 60 }, gate = { 44, 40, 60 }, amber = { 255, 170, 40 },
}
local MEDAL = { { 252, 204, 60 }, { 206, 212, 226 }, { 222, 148, 92 } }
-- the first three's plates: gold, silver, bronze (the lit half, the plate)
local MEDAL_TOP = { { 255, 230, 120 }, { 228, 232, 242 }, { 236, 164, 110 } }
local MEDAL_DEEP = { { 216, 158, 26 }, { 150, 158, 178 }, { 168, 98, 52 } }
local MOMENT_T = 1.3             -- seconds "And they're off!" stays up
local STYLE_KEY = { "race.style.front", "race.style.steady", "race.style.closer" }
local TIP_KEY = { "race.tip.front", "race.tip.steady", "race.tip.closer" }
local KIND_KEY = { "race.win", "race.place" }
local KIND_ID = { "win", "place" }
local POS_KEY = { "race.pos1", "race.pos2", "race.pos3" }
local CALL = {
  off = "race.call.off", front = "race.call.front", lead = "race.call.lead", stumble = "race.call.stumble",
  burst = "race.call.burst", boxed = "race.call.boxed", charge = "race.call.charge", trail = "race.call.trail",
  half = "race.call.half", stretch = "race.call.stretch", closing = "race.call.closing", clear = "race.call.clear",
  duel = "race.call.duel", wins = "race.call.wins", easy = "race.call.easy", photo = "race.call.photo",
}
local REASON = {
  money = "reason.race.money", stake = "reason.race.stake", busy = "reason.race.busy", runner = "reason.race.runner",
  odds = "reason.race.odds",
}
local HINTS = {
  card = { { "A", "hint.betRace" }, { "SELECT", "hint.winPlace" }, { "B", "hint.casino" } },
  race = { { "A", "hint.skip" } },
  finish = { { "A", "hint.nextRace" } },
}
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Cs, T = env.K, env.casino, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  local Rc = Cs.race
  local C = Ck.C
  local LANES, DIST, DT, BASE, STAKES = Rc.LANES, Rc.DIST, Rc.DT, Rc.BASE, Rc.STAKES
  local LOOK = Ck.STAGE.race
  local W = { title = "Rapidash Racing", pad = true, look = LOOK }
  local function session() return ctx.session or (env.session and env.session()) end
  local function now() return env.now and env.now() or 0 end
  local function G() return K.graphics() end
  if env.prewarm then
    for _, group in ipairs(SOUNDS) do pcall(env.prewarm, group[2], group[1]) end
  end

  local st = {
    phase = "card", card = nil, lane = 1, kind = 1, stake = 7, focus = "list", cardAt = 0, readyAt = nil, raceName = "",
    race = nil, t0 = 0, endShow = 0, lines = {}, line = 0, lineAt = -10, belled = false, cheered = false, ticks = 0,
    hoofAt = 0, loudAt = -10, finAt = nil, pays = 0, tickets = 0, burst = false, margins = {}, timeText = "", toast = nil,
  }
  W.state = st
  -- what moves (numbers only): each lane's place on the track, its pace, its stride, its place in the order
  local mv = {
    lastT = nil, dt = 0, kind = 1, pay = nil, x = {}, v = {}, anim = {}, key = {}, ord = {}, rank = {}, col = {}, row = {},
    hop = {}, fast = {}, clip = nil, past = 9, dot = {}, kindSeen = 1, kindAt = -10, paySeen = nil, payAt = -10,
  }
  for lane = 1, LANES do
    mv.x[lane], mv.v[lane], mv.anim[lane], mv.key[lane], mv.ord[lane], mv.rank[lane] = 0, 0, lane * 0.13, 0, lane, lane
    mv.col[lane], mv.row[lane], mv.hop[lane], mv.fast[lane] = 0, lane - 1, -1, false
  end
  -- how far a racer's nose is in front of its middle, in its sprite's pixels
  local NOSE = {}
  for _, r in ipairs(Rc.STABLE) do
    local rec = Cs.pmd and Cs.pmd[r.key]
    NOSE[r.key] = rec and rec.anims and rec.anims.Walk and rec.anims.Walk.w * 0.4 or 12
  end
  local HOP_T = Ck.animLen("78", "Hop")

  local numText = K.textCache(function(n) return tostring(n) end)
  local oddsText = K.textCache(function(n10) return "×" .. string.format("%.1f", n10 / 10) end)
  local ticketText = K.textCache(function(n) return T.f("race.tickets", n) end)

  local function sfx(name, loud)
    Ck.se(name)
    if loud then st.loudAt = now() end
  end
  local function toast(text, bad)
    st.toast = { text = text, bad = bad, t = now() }
    sfx(bad and "ui.deny" or "ui.confirm", true)
  end

  -- ------- the card

  -- the most the chips held can stake: its place in the stepper (0: not even the least)
  local function reach()
    local money, n = Cs.money(session()), 0
    for i = 1, #STAKES do
      if STAKES[i] <= money then n = i end
    end
    return n
  end
  -- the least a win on the chosen bet pays more than: its place in the stepper (Rc.least: 1 chip at x1.5 would
  -- only hand the stake back)
  local function low()
    local c = st.card
    if not (c and c.ready) then return 1 end
    local r = c.runners[st.lane]
    local _, i = Rc.least(st.kind == 1 and r.win10 or r.place10)
    return i
  end
  -- the stake as it stands: the one chosen, raised to the least, kept to what's held
  local function stepNow()
    return max(1, min(max(st.stake, low()), reach()))
  end
  local function openCard()
    st.phase, st.card = "card", Rc.draft()
    st.cardAt = now()
    st.readyAt = st.card.ready and st.cardAt or nil
    st.raceName = T.f("race.race", st.card.no)
    st.stake = max(1, min(st.stake, reach()))
    st.finAt, st.race = nil, nil
    mv.pay = nil
  end
  local function setLane(l)
    if l < 1 or l > LANES or l == st.lane then return end
    st.lane = l
    sfx("SE_BAG_CURSOR")
  end
  local function setKind(k)
    if k == st.kind then return end
    st.kind = k
    sfx("ui.option")
  end
  -- (d: a step more or less than the stake as it stands)
  local function setStake(d)
    local top, lo = reach(), low()
    local was = stepNow()
    if top < lo then return sfx("ui.deny") end
    local i = max(lo, min(was + d, top))
    st.stake = i
    if i == was then return sfx("ui.deny") end
    sfx("SE_BAG_CURSOR")
  end

  -- a margin in lengths, in words
  local function marginText(m)
    if m < 0.08 then return T("race.margin.nose") end
    if m < 0.25 then return T("race.margin.head") end
    if m < 0.45 then return T("race.margin.neck") end
    if m < 0.8 then return T("race.margin.half") end
    if m < 1.25 then return T("race.margin.one") end
    local n = floor(m * 2 + 0.5) / 2
    return T.f("race.margin.lengths", n == floor(n) and tostring(floor(n)) or string.format("%.1f", n))
  end

  -- the race is run (the model's): everything said about it is made now, and shown at its time
  local function startRace(race)
    local runners = race.card.runners
    st.phase, st.race = "race", race
    st.t0 = now() + GATE
    st.endShow = min(race.endT, race.fin[race.order[3]] + SHOW_AFTER) + 0.6
    for i = 1, race.calls do
      local kind, a, b = race.callKind[i], race.callA[i], race.callB[i]
      local key = CALL[kind]
      if kind == "charge" and a <= LANES / 2 then key = "race.call.chargeRail" end
      st.lines[i] = T.f(key, runners[a] and runners[a].name or "", runners[b] and runners[b].name or "")
    end
    st.line, st.lineAt = 0, now()
    st.margins[2], st.margins[3] = marginText(race.margin[2]), marginText(race.margin[3])
    st.timeText = T.f("race.time", string.format("%.1f", race.time))
    st.belled, st.cheered, st.ticks, st.hoofAt = false, false, 0, 0
    st.finAt, st.pays, st.tickets, st.burst = nil, 0, 0, false
    for lane = 1, LANES do
      mv.x[lane], mv.v[lane], mv.ord[lane], mv.rank[lane] = 0, 0, lane, lane
      mv.col[lane], mv.row[lane] = -1, -1
    end
  end
  local function betNow()
    local s = session()
    if reach() < low() then return toast(T(REASON.money), true) end
    local ok, race = Rc.bet(s, KIND_ID[st.kind], st.lane, STAKES[stepNow()])
    if not ok then return toast(T(REASON[race] or REASON.stake), true) end
    sfx("ui.confirm", true)
    startRace(race)
  end
  local function passRace()
    if not Rc.next() then return end
    openCard()
    sfx("ui.page")
  end

  -- ------- the race, as it's shown

  -- the result is in: the win paid, the round counted
  local function finish()
    if st.phase ~= "race" then return end
    st.phase, st.finAt = "finish", now()
    st.line = st.race.calls
    st.pays, st.tickets = Rc.collect(session())
    st.burst = st.pays > 0
    if st.pays > 0 then sfx(st.tickets > 0 and "SE_SHINY" or "SE_M_PAY_DAY", true)
    elseif not st.cheered then sfx("SE_APPLAUSE", true) end
    st.cheered = true
  end
  local function skip()
    if st.phase ~= "race" then return end
    st.t0 = now() - st.endShow
    finish()
  end
  -- the next race's card (the finish's A)
  local function again()
    if st.phase ~= "finish" then return end
    -- (the banner first: a press while it shows only puts it away)
    if now() - st.finAt < Ck.RESULT_T then
      st.finAt = now() - Ck.RESULT_T
      return
    end
    openCard()
    sfx("ui.click")
  end

  -- one frame of the race at `rt` seconds from the off: the bell, the commentary's line, the sounds, the end
  local function advance(t, rt)
    local race = st.race
    if rt < 0 then
      -- (in the gates: two ticks, then the bell)
      local n = rt > -0.6 and 2 or (rt > -1.2 and 1 or 0)
      if n > st.ticks then
        st.ticks = n
        sfx("SE_BAG_CURSOR", true)
      end
      return
    end
    if not st.belled then
      st.belled = true
      sfx("SE_PIN", true)
    end
    while st.line < race.calls and race.callT[st.line + 1] <= rt do
      st.line, st.lineAt = st.line + 1, t
      if race.callKind[st.line] == "stumble" then sfx("SE_BALL_BOUNCE_1", true) end
    end
    if rt >= race.time and not st.cheered then
      st.cheered = true
      sfx("SE_APPLAUSE", true)
    elseif rt < race.time and t - st.hoofAt >= HOOF and t - st.loudAt >= 0.5 then
      st.hoofAt = t
      sfx("SE_BALL_CLICK")
    end
    if rt >= st.endShow then finish() end
  end

  -- where every runner is at rt, and how fast
  local function sample(rt)
    local race = st.race
    local P, steps = race.pos, race.steps
    local k = rt > 0 and rt / DT or 0
    local i = floor(k)
    local f = k - i
    i = i + 1
    for lane = 1, LANES do
      local p = P[lane]
      local x, v = p[steps], 0
      if i < steps then
        local a, b = p[i], p[i + 1]
        x, v = a + (b - a) * f, rt > 0 and (b - a) / DT or 0
      end
      if x > DIST then
        -- (past the post they pull up, still in the picture: the winner the furthest on)
        local room = max(3, mv.past - race.rank[lane] * 0.6)
        local k2 = exp(-(x - DIST) / room)
        x, v = DIST + room * (1 - k2), v * k2
      end
      mv.x[lane], mv.v[lane] = x, v
    end
    -- the order: by where they are, and past the post by when they got there
    for lane = 1, LANES do
      local fin = race.fin[lane]
      mv.key[lane] = rt >= fin and DIST + 1000 - fin or mv.x[lane]
    end
    local ord = mv.ord
    for n = 2, LANES do
      local l = ord[n]
      local kv = mv.key[l]
      local j = n - 1
      while j >= 1 and mv.key[ord[j]] < kv do
        ord[j + 1] = ord[j]
        j = j - 1
      end
      ord[j + 1] = l
    end
    for n = 1, LANES do mv.rank[ord[n]] = n end
  end

  -- ------- buttons

  function W.input(input, nav)
    local a, start = input:wasPressed("a"), input:wasPressed("start")
    if st.phase == "race" then
      if a or start then skip() end
      return true
    end
    if st.phase == "finish" then
      if a or start or input:wasPressed("b") then again() end
      return true
    end
    if input:wasPressed("b") then return false end
    local f = st.focus
    if start then betNow()
    elseif a then
      if f == "next" then passRace() else betNow() end
    elseif input:wasPressed("select") then setKind(3 - st.kind)
    elseif input:wasPressed("l") then setStake(-1)
    elseif input:wasPressed("r") then setStake(1)
    elseif nav.up then
      if f == "list" then
        if st.lane > 1 then setLane(st.lane - 1) else st.focus = "bet" sfx("SE_BAG_CURSOR") end
      else
        st.focus = f == "stake" and "list" or "stake"
        if f == "stake" then st.lane = LANES end
        sfx("SE_BAG_CURSOR")
      end
    elseif nav.down then
      if f == "list" then
        if st.lane < LANES then setLane(st.lane + 1) else st.focus = "stake" sfx("SE_BAG_CURSOR") end
      else
        st.focus = f == "stake" and "bet" or "list"
        if f ~= "stake" then st.lane = 1 end
        sfx("SE_BAG_CURSOR")
      end
    elseif nav.left or nav.right then
      if f == "list" then setKind(nav.left and 1 or 2)
      elseif f == "stake" then setStake(nav.left and -1 or 1)
      else
        st.focus = nav.left and "bet" or "next"
        if st.focus ~= f then sfx("SE_BAG_CURSOR") end
      end
    end
    return true
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if st.phase == "race" then return skip() end
    if st.phase == "finish" then
      if arg == AGAIN or arg == SKIP then again() end
      return
    end
    if arg > RUNNER and arg <= RUNNER + LANES then
      st.focus = "list"
      return setLane(arg - RUNNER)
    end
    if arg == KIND + 1 or arg == KIND + 2 then return setKind(arg - KIND) end
    if arg == STAKE_DOWN then return setStake(-1) end
    if arg == STAKE_UP then return setStake(1) end
    if arg == BET then return betNow() end
    if arg == NEXT then return passRace() end
  end

  function W.hints() return T.list(HINTS[st.phase] or HINTS.card) end
  -- (a race being run: the sign's bulbs race)
  function W.live() return st.phase == "race" end

  -- (closed mid-race: the bet is settled all the same)
  function W.close()
    if Rc.pending() then Rc.settle(session()) end
  end

  -- ------- drawing (no tables made here)

  local function mid(y, h, fs) return y + (h - fs) / 2 - fs * 0.1 end
  -- the units to a sprite's pixel that keep a racer within `tall` units, on whole screen pixels (one at least)
  local function fitPx(tall, most)
    return max(1, floor(min(tall / 26, most or 9) * K.sc + 0.02)) / K.sc
  end
  local function moneyFit(n, size, room)
    local w = Ck.moneyW(n, size)
    if w > room and w > 0 then return size * room / w end
    return size
  end
  -- a lane's cloth: its colour, its number
  local function cloth(lane, x, y, s)
    local b = K.R(x, y, s, s)
    K.col(LANE_C[lane])
    K.box("fill", b, s * 0.2)
    K.ring(b, s * 0.2, C.white, 0.55, 0.25)
    local fs = s * 0.8
    K.bold(numText(lane), x, mid(y, s, fs), fs, LANE_INK[lane], "center", s)
  end
  -- the same as a slanted saddle-cloth plate (the card's, the order's, the result's; the square one in Retro)
  local function plateCloth(lane, x, y, s)
    if K.retro() then return cloth(lane, x, y, s) end
    local lean = s * 0.3
    local c = LANE_C[lane]
    K.col(C.black, 0.35)
    K.slant(K.R(x - lean / 2 + 0.4, y + 0.6, s + lean, s), lean)
    K.col(lane == LANES and C.grey or K.dark(c, 0.3))
    K.slant(K.R(x - lean / 2 - 0.35, y - 0.35, s + lean + 0.7, s + 0.7), lean * (s + 0.7) / s)
    K.col(c)
    K.slant(K.R(x - lean / 2, y, s + lean, s), lean)
    K.col(C.white, lane == LANES and 0.12 or 0.22)
    K.slant(K.R(x, y, s + lean / 2, s / 2), lean / 2)
    local fs = s * 0.8
    K.bold(numText(lane), x, mid(y, s, fs), fs, LANE_INK[lane], "center", s)
  end
  -- a word on a slanted plate, centred on cx: -> its width (ink: white unless given; `most`: the room it has)
  local function tag(text, cx, y, h, top, deep, size, ink, most, a)
    local lean = h * 0.36
    local fs = K.fit(text, size, (most or 999) - 5 - lean)
    local w = K.width(text, fs) + 5 + lean
    Ck.plate(K.R(cx - w / 2, y, w, h), top, deep, lean, a)
    K.bold(text, cx - w / 2, mid(y, h, fs), fs, ink or C.white, "center", w, a)
    return w
  end
  -- the same from its left edge (right: from its right edge)
  local function tagAt(text, x, y, h, top, deep, size, ink, most, right)
    local lean = h * 0.36
    local fs = K.fit(text, size, (most or 999) - 5 - lean)
    local w = K.width(text, fs) + 5 + lean
    if right then x = x - w end
    Ck.plate(K.R(x, y, w, h), top, deep, lean)
    K.bold(text, x, mid(y, h, fs), fs, ink or C.white, "center", w)
    return w
  end
  -- a racer: its sprite, or (no sheet) the game's icon, or an oval
  local function racer(r, anim, t, cx, foot, px, once)
    local ok
    if once then ok = Ck.spriteOnce(r.key, anim, t, cx, foot, px, false)
    else ok = Ck.sprite(r.key, anim, t, cx, foot, px, false) end
    if ok then return end
    local size = Ck.spriteH(r.key) * px * 1.2
    local sp = Cs.speciesOf(r.dex)
    if sp and env.monIcon then
      pcall(env.monIcon, sp, cx - size / 2, foot - size, size)
    else
      K.col(r.dex == 78 and C.goldTop or C.gold)
      G().ellipse("fill", K.X(cx), K.Y(foot - size * 0.4), size * 0.5 * K.sc, size * 0.34 * K.sc)
    end
  end

  -- Win | Place: a slanted track, its thumb in the game's colour sliding to the one chosen (Retro: a sunk
  -- track, a gold thumb)
  local function drawSwitch(x, y, w, h, dt)
    mv.kind = K.approach(mv.kind, st.kind, dt, 18)
    local half = (w - 1) / 2
    -- (the slanted track's ends lean past its box: drawn a little in, the hits as they were)
    local slanted = Ck.tabs(x + 1.6, y, w - 3.2, h, 2, mv.kind)
    if not slanted then
      local rad = h * 0.34
      Ck.well(K.R(x, y, w, h), rad)
      local thumb = K.R(x + 0.5 + (mv.kind - 1) * half, y + 0.6, half, h - 1.2)
      K.grad(thumb, rad, C.goldTop, C.goldDark)
      Ck.glaze(thumb, rad)
    end
    for k = 1, 2 do
      local label = T(KIND_KEY[k])
      local sb = K.R(x + 0.5 + (k - 1) * half, y, half, h)
      local fs = K.fit(label, 4.4, half - 4)
      if abs(mv.kind - k) < 0.5 then K.bold(label, sb[1], mid(y, h, fs), fs, slanted and C.white or C.cardInk, "center", half)
      elseif slanted then K.label(label, sb[1], mid(y, h, fs), fs, C.text, "center", half, 0.85)
      else K.text(label, sb[1], mid(y, h, fs), fs, C.soft, "center", half) end
      K.addHit(sb, "win", KIND + k)
    end
  end
  -- a readout's word on a small plate over its well
  local function wellWord(key, x, y, w)
    local word = T(key)
    if K.retro() then return K.text(word, x, y - 4.4, K.fit(word, 3.2, w), C.soft, "center", w) end
    tag(word, x + w / 2, y - 5, 4.4, LOOK.plateTop, LOOK.plate, 3.1, nil, w)
  end
  -- what the bet would pay, in a well (its word above it, as the stake's): rolling to its value, a light
  -- crossing it as it changes
  local function drawPays(x, y, w, h, t, target)
    local b = K.R(x, y, w, h)
    Ck.well(b, 2.4)
    wellWord("race.pays", x, y, w)
    if target ~= mv.paySeen then mv.paySeen, mv.payAt = target, t end
    local k = (t - mv.payAt) / 0.45
    if k < 1 and target > 0 then
      K.col(K.UI.accent, 0.3 * (1 - k))
      K.box("fill", b, 2.4)
    end
    local n = floor((mv.pay or 0) + 0.5)
    local fs = moneyFit(n, min(5.2, h * 0.6), w - 4)
    Ck.money(n, x + w / 2, y + (h - fs) / 2 - fs * 0.08, fs, C.goldTop, "center")
  end
  -- the chosen runner, out for a walk: its name, its style in a line
  local function drawHero(x, y, w, h, clock)
    local r = st.card.runners[st.lane]
    Ck.pane(K.R(x, y, w, h), 3, 0.12)
    K.col(TR.dirtA, 0.5)
    K.box("fill", K.R(x + 2, y + h - 6, w - 4, 4.2), 1.6)
    local px = fitPx(h - 7, min(1.1, w * 0.3 / 36))
    local cx = x + 4 + 18 * px
    local foot = y + h - 3.4
    Ck.shadow(r.key, cx, foot + 0.3, px)
    racer(r, "Walk", clock * 1.5, cx, foot, px)
    local tx = cx + 18 * px + 2.5
    local room = x + w - 3 - tx
    plateCloth(st.lane, tx + 1, y + 3, 6)
    if room < 26 then return end
    local fs = K.fit(r.name, 5, room - 9.5)
    K.bold(r.name, tx + 9.5, mid(y + 3, 6, fs), fs, C.text)
    local word = T(STYLE_KEY[r.style])
    if K.retro() then K.bold(word, tx, y + 11, K.fit(word, 3.8, room), C.gold)
    else tagAt(word, tx, y + 10.4, 5, LOOK.plateTop, LOOK.plate, 3.5, nil, room) end
    if h >= 26 then
      local tip = T(TIP_KEY[r.style])
      K.text(tip, tx, y + 16.5, K.fit(tip, 3.4, room), C.soft)
    end
  end

  -- the runners' rows
  local function drawRows(x, y, w, h, clock, t, compact)
    local card = st.card
    local hh = 6.5
    local rh = min(19, (h - hh) / LANES)
    local colW = compact and 22 or min(24, max(17, w * 0.16))
    local xPlace = x + w - 1.5 - colW
    local xWin = compact and xPlace or xPlace - colW
    -- (the race and the columns' heads on plates: the chosen bet's in the game's colour)
    local retro = K.retro()
    if retro then K.bold(st.raceName, x + 1, y + 0.6, K.fit(st.raceName, 4.4, w * 0.4), C.gold)
    else tagAt(st.raceName, x + 0.5, y + 0.4, 5.4, LOOK.plateTop, LOOK.plate, 3.9, nil, w * 0.42) end
    for k = 1, 2 do
      if not compact or k == st.kind then
        local word = T(KIND_KEY[k])
        local hx = (k == 1 and not compact) and xWin or xPlace
        if retro then
          K.text(word, hx, y + 1.4, K.fit(word, 3.6, colW - 1), k == st.kind and C.gold or C.soft, "center", colW)
        elseif k == st.kind then
          tag(word, hx + colW / 2, y + 0.6, 5, LOOK.plateTop, LOOK.plate, 3.5, nil, colW)
        else
          tag(word, hx + colW / 2, y + 0.6, 5, C.greyDark, C.smoke, 3.5, C.soft, colW)
        end
      end
    end
    if st.kind ~= mv.kindSeen then mv.kindSeen, mv.kindAt = st.kind, t end
    local pop = K.outBack(min(1, (t - mv.kindAt) / 0.22))
    local since = t - st.cardAt
    local sprite = not compact and rh >= 10.5
    local cs = min(8, rh - 3.4)
    for lane = 1, LANES do
      local r = card.runners[lane]
      local by = y + hh + (lane - 1) * rh
      local b = K.R(x, by + 0.5, w, rh - 1)
      local sel = lane == st.lane
      local e = K.stagger(since, lane - 1, 0.045, 0.28)
      K.rise(e, 5)
      Ck.pane(b, 2.4, sel and 0.2 or 0.08, sel and 0.5 or 0.25)
      if sel then
        if retro then
          K.col(C.gold, 0.16)
          K.box("fill", b, 2.4)
        else
          Ck.chosen(b, 2.4, 0.26)
        end
      end
      plateCloth(lane, x + 2.6, by + (rh - cs) / 2, cs)
      local nx = x + 3.2 + cs + 2.5
      if sprite then
        local px = fitPx(rh + 0.5, 0.72)
        local foot = by + rh - 1.8
        Ck.shadow(r.key, nx + 19 * px, foot + 0.2, px, 0.7)
        racer(r, sel and "Walk" or "Idle", sel and clock * 1.3 or clock + lane * 0.43, nx + 19 * px, foot, px)
        nx = nx + 38 * px + 1.5
      end
      local room = xWin - nx - 1.5
      local fs = K.fit(r.name, compact and 4.2 or 4.6, room)
      if rh >= 11.5 * K.textScale() then
        K.bold(r.name, nx, by + rh / 2 - fs * 1.1, fs, C.text)
        local word = T(STYLE_KEY[r.style])
        K.text(word, nx, by + rh / 2 + 0.4, K.fit(word, 3.3, room), C.soft)
      else
        K.bold(r.name, nx, mid(by, rh, fs), fs, C.text)
      end
      if card.ready then
        -- (the odds, coming up one row after another)
        local e2 = K.stagger(t - (st.readyAt or 0), lane - 1, 0.04, 0.22)
        K.rise(e2, 2.5)
        for k = 1, 2 do
          if not compact or k == st.kind then
            local ot = oddsText(k == 1 and r.win10 or r.place10)
            local ox = (k == 1 and not compact) and xWin or xPlace
            if k == st.kind then
              -- (the chosen bet's odds: bright, on a dark plate, settling in as the bet changes)
              local ph = min(7.4, rh - 2.4)
              if not retro then
                K.col(C.well)
                K.slant(K.R(ox + 1, by + (rh - ph) / 2 + (1 - pop) * 1.5, colW - 2, ph), ph * 0.3)
              end
              K.bold(ot, ox, mid(by, rh, 4.8) + (1 - pop) * 1.5, K.fit(ot, 4.8, colW - 4), sel and C.goldTop or C.gold, "center", colW)
            else
              K.text(ot, ox, mid(by, rh, 4.1), K.fit(ot, 4.1, colW - 1), C.soft, "center", colW)
            end
          end
        end
        K.settle(e2)
      else
        -- (not up yet: three dots, one after the other)
        local g = G()
        for j = 0, 2 do
          K.col(C.soft, 0.35 + 0.45 * max(0, sin(clock * 7 - j * 1.1 - lane * 0.5)))
          g.circle("fill", K.X(xPlace + colW / 2 + (j - 1) * 2.6), K.Y(by + rh / 2), 0.7 * K.sc)
        end
      end
      K.settle(e)
      if sel and st.focus == "list" then Ck.focus(b, 2.4) end
      K.addHit(b, "win", RUNNER + lane)
    end
  end

  -- Win | Place, the stake, what it pays, the two buttons: down the side (wide) or across the foot
  local function drawControls(x, y, w, h, clock, t, dt, side)
    local card = st.card
    local r = card.runners[st.lane]
    local most = reach()
    local stake = STAKES[stepNow()]
    local pays = card.ready and Rc.pays(stake, st.kind == 1 and r.win10 or r.place10) or 0
    mv.pay = Ck.roll(mv.pay, pays, dt)
    local off = not card.ready or most < low()
    if side then
      local cy = y
      local hero = h - 56
      if hero >= 20 then
        drawHero(x, y, w, hero, clock)
        cy = y + hero + 2
      else
        cy = y + max(0, (h - 52) / 2)
      end
      drawSwitch(x, cy, w, 10, dt)
      cy = cy + 15.5
      local sw = floor(w * 0.54)
      Ck.stepper(K.R(x, cy, sw, 10), stake, st.focus == "stake", STAKE_DOWN, STAKE_UP)
      wellWord("race.stake", x, cy, sw)
      drawPays(x + sw + 2, cy, w - sw - 2, 10, t, pays)
      cy = cy + 13
      Ck.button(K.R(x, cy, w, 12), T("race.bet"), "gold", st.focus == "bet", BET, off)
      Ck.button(K.R(x, cy + 14, w, 9.5), T("race.next"), "glass", st.focus == "next", NEXT)
    else
      drawSwitch(x, y, w, 9.5, dt)
      local sw = floor(w * 0.54)
      Ck.stepper(K.R(x, y + 15, sw, 10), stake, st.focus == "stake", STAKE_DOWN, STAKE_UP)
      wellWord("race.stake", x, y + 15, sw)
      drawPays(x + sw + 2, y + 15, w - sw - 2, 10, t, pays)
      local bw = floor(w * 0.58)
      Ck.button(K.R(x, y + 27.5, bw, 11.5), T("race.bet"), "gold", st.focus == "bet", BET, off)
      Ck.button(K.R(x + bw + 2, y + 27.5, w - bw - 2, 11.5), T("race.next"), "glass", st.focus == "next", NEXT)
    end
  end

  local function drawCard(x, y, w, h, clock, t, dt, upright)
    if not upright then
      local lw = floor(w * 0.6)
      drawRows(x, y, lw, h, clock, t, false)
      drawControls(x + lw + 3, y, w - lw - 3, h, clock, t, dt, true)
      return
    end
    -- (upright: the rows, the chosen one out for a walk where there's the height, the controls at the foot)
    local ch = 39
    local room = h - ch - 2
    local rowsH = min(room, 6.5 + LANES * 19)
    local hero = room - rowsH - 2
    if hero < 22 then rowsH, hero = room, 0 end
    drawRows(x, y, w, rowsH, clock, t, w < 140)
    if hero > 0 then drawHero(x, y + rowsH + 2, w, hero, clock) end
    drawControls(x, y + h - ch, w, ch, clock, t, dt, false)
  end

  -- ------- the track

  local function drawTrack(tx, ty, tw, th, rt, clock, dt)
    local race = st.race
    local runners = race.card.runners
    local mine, winner = race.bet.lane, race.order[1]
    local g = G()
    local sc = K.sc
    local S = max(2.3, min(4.4, tw / 60))                 -- units a metre
    local backH = max(8, min(14, th * 0.2))
    local railH = max(4, min(8, th * 0.1))
    local lanesY, lanesH = ty + backH, th - backH - railH
    local laneH = lanesH / LANES
    -- the camera: the leader towards the right (from the left third at the gate), stopping as the post comes in
    local lead = 0
    for lane = 1, LANES do
      if mv.x[lane] > lead then lead = mv.x[lane] end
    end
    local cam = lead - (0.3 + 0.38 * K.inOut(max(0, min(1, rt / 3.5)))) * tw / S
    local stop = DIST - 0.8 * tw / S
    mv.past = min(10, 0.16 * tw / S)
    if cam > stop - 6 then cam = stop - 6 * exp(-(cam - (stop - 6)) / 6) end
    K.scissor(K.R(tx, ty, tw, th))
    -- the sky, the stands going by slowly, their lights (a crowd: livelier at the finish)
    K.grad(K.R(tx, ty, tw, backH), 0, TR.skyTop, TR.skyFoot)
    local cheer = rt >= race.time and rt < race.time + 4
    local per = 64
    local shift = cam * S * 0.35
    local base = floor(shift / per)
    local off = shift - base * per
    for n = 0, floor(tw / per) + 1 do
      local bx = tx - off + n * per
      K.col(TR.stand)
      g.rectangle("fill", K.X(bx + 6), K.Y(ty + backH * 0.24), 46 * sc, backH * 0.76 * sc)
      K.col(TR.standHi)
      g.rectangle("fill", K.X(bx + 4), K.Y(ty + backH * 0.17), 50 * sc, max(1, backH * 0.08 * sc))
      local id = base + n
      for j = 0, 8 do
        local hop = cheer and abs(sin(clock * 7 + j * 2.1 + id)) * backH * 0.07 or 0
        K.col(TR.lamp, 0.4 + 0.3 * sin(clock * (cheer and 9 or 2.2) + j * 1.7 + id * 0.9))
        g.rectangle("fill", K.X(bx + 9 + j * 4.8), K.Y(ty + backH * (0.42 + (j % 2) * 0.17) - hop), max(1, 1.2 * sc), max(1, 1.2 * sc))
      end
    end
    -- the hedge and the far rail, its posts five metres apart
    K.col(TR.hedge)
    g.rectangle("fill", K.X(tx), K.Y(lanesY - 2.4), tw * sc, 2.4 * sc + 1)
    K.col(TR.rail, 0.9)
    g.rectangle("fill", K.X(tx), K.Y(lanesY - 3.4), tw * sc, max(1, 0.45 * sc))
    for m = math.ceil(cam / 5) * 5, cam + tw / S, 5 do
      g.rectangle("fill", K.X(tx + (m - cam) * S), K.Y(lanesY - 3.4), max(1, 0.4 * sc), 3 * sc)
    end
    -- the lanes: the dirt, marks in it going by, the player's lane lit
    for lane = 1, LANES do
      local ly = lanesY + (lane - 1) * laneH
      K.col(lane % 2 == 1 and TR.dirtA or TR.dirtB)
      g.rectangle("fill", K.X(tx), K.Y(ly), tw * sc, laneH * sc + 1)
      if lane == mine then
        K.col(C.gold, 0.14)
        g.rectangle("fill", K.X(tx), K.Y(ly), tw * sc, laneH * sc)
      end
      local s2 = cam * S + lane * 9.7
      local b2 = floor(s2 / 27)
      local o2 = s2 - b2 * 27
      K.col(TR.dirtDark, 0.35)
      for n = 0, floor(tw / 27) + 1 do
        g.rectangle("fill", K.X(tx - o2 + n * 27), K.Y(ly + laneH * (0.3 + 0.4 * ((b2 + n + lane) % 2))), 3.2 * sc, max(1, 0.4 * sc))
      end
      if lane > 1 then
        K.col(C.white, 0.13)
        g.rectangle("fill", K.X(tx), K.Y(ly), tw * sc, max(1, 0.25 * sc))
      end
    end
    -- the distance posts: how far to go
    for m = 100, DIST - 100, 100 do
      local mx = tx + (m - cam) * S
      if mx > tx - 8 and mx < tx + tw + 8 then
        K.col(TR.rail)
        g.rectangle("fill", K.X(mx - 0.3), K.Y(ty + 5), max(1, 0.6 * sc), (lanesY - ty - 5) * sc)
        local sb = K.R(mx - 5, ty + 0.8, 10, 4.8)
        K.col(C.smoke)
        K.box("fill", sb, 1.2)
        K.ring(sb, 1.2, C.gold, 0.8, 0.25)
        K.bold(numText(DIST - m), sb[1], mid(sb[2], sb[4], 3.4), 3.4, C.gold, "center", sb[3])
      end
    end
    -- the gate: a frame across the lanes, its lamp red, amber, then green
    local gx = tx + (0.3 - cam) * S
    if gx > tx - 4 and gx < tx + tw + 2 then
      K.col(TR.gate, 0.92)
      g.rectangle("fill", K.X(gx), K.Y(lanesY - 5), 1.2 * sc, (lanesH + 5) * sc)
      for lane = 1, LANES do
        K.col(LANE_C[lane])
        g.rectangle("fill", K.X(gx - 0.5), K.Y(lanesY + (lane - 1) * laneH + 0.6), 2.2 * sc, 1.6 * sc)
      end
      K.col(rt < -0.6 and C.red or (rt < 0 and TR.amber or C.green))
      g.circle("fill", K.X(gx + 0.6), K.Y(lanesY - 6), 1.7 * sc)
    end
    -- the post and its line, chequered
    local fx = tx + (DIST - cam) * S
    if fx > tx - 8 and fx < tx + tw + 2 then
      local q = laneH / 3
      K.col(C.white, 0.92)
      g.rectangle("fill", K.X(fx), K.Y(lanesY), 2 * q * sc, lanesH * sc)
      K.col(C.black, 0.85)
      for n = 0, LANES * 3 - 1 do
        g.rectangle("fill", K.X(fx + (n % 2) * q), K.Y(lanesY + n * q), q * sc, q * sc)
      end
      K.col(TR.post)
      g.rectangle("fill", K.X(fx - 0.5), K.Y(ty + 2), 1 * sc, (lanesY - ty - 2) * sc)
      K.col(C.white)
      g.circle("fill", K.X(fx), K.Y(ty + 3), 2.3 * sc)
      K.col(TR.post)
      g.circle("fill", K.X(fx), K.Y(ty + 3), 1.4 * sc)
    end
    -- what's happening to whom just now: a stumble, a burst's streaks
    for lane = 1, LANES do mv.hop[lane], mv.fast[lane] = -1, false end
    for n = 1, race.events do
      local et, ek = race.evT[n], race.evKind[n]
      if rt >= et and rt < et + race.evDur[n] then
        if ek == 1 then
          if rt < et + STUMBLE_T then mv.hop[race.evLane[n]] = et end
        elseif ek ~= 3 then
          mv.fast[race.evLane[n]] = true
        end
      end
    end
    -- the runners, the far lane first
    local px = Ck.snap(laneH * 1.5 / 27)
    local cs = max(3.4, min(5, laneH * 0.44))
    for lane = 1, LANES do
      local r = runners[lane]
      local v = mv.v[lane]
      mv.anim[lane] = mv.anim[lane] + dt * (0.8 + 1.5 * v / BASE)
      local tall = Ck.spriteH(r.key) * px
      local cx = tx + (mv.x[lane] - cam) * S - NOSE[r.key] * px
      local foot = lanesY + lane * laneH - laneH * 0.2
      if cx > tx - 16 and cx < tx + tw + 16 then
        Ck.shadow(r.key, cx, foot + 0.3, px)
        if rt > 0 and v > 5 then
          for j = 0, 2 do
            local ph = (mv.anim[lane] * 1.7 + j / 3) % 1
            K.col(TR.dust, (1 - ph) * 0.42)
            g.circle("fill", K.X(cx - NOSE[r.key] * px - ph * 6), K.Y(foot - 0.4 - ph * 2.2), (0.5 + ph * 1.1) * sc)
          end
        end
        if mv.fast[lane] then
          K.col(C.white, 0.55)
          for j = 0, 2 do
            local ph = (clock * 3 + j * 0.37) % 1
            g.rectangle("fill", K.X(cx - NOSE[r.key] * px - 3 - ph * 7), K.Y(foot - tall * (0.25 + 0.22 * j)), (3 + j) * sc, max(1, 0.35 * sc))
          end
        end
        local hopping = false
        if rt <= 0 then
          racer(r, "Idle", clock + lane * 0.4, cx, foot, px)
        elseif mv.hop[lane] >= 0 then
          -- (a stumble: pitched forward over its feet a moment, dirt flying, then up again)
          local u = (rt - mv.hop[lane]) / STUMBLE_T
          local dip = sin(pi * u)
          K.col(TR.dust, 0.55 * (1 - u))
          for j = 0, 3 do
            g.circle("fill", K.X(cx + NOSE[r.key] * px * 0.5 + j * 1.3 - u * 2), K.Y(foot - u * (2 + j * 1.2)), (0.8 + u * 0.9) * sc)
          end
          g.push()
          g.translate(K.X(cx), K.Y(foot))
          g.rotate(0.45 * dip)
          g.translate(-K.X(cx), -K.Y(foot))
          racer(r, "Walk", mv.anim[lane], cx, foot + dip * 0.5, px)
          g.pop()
        elseif lane == winner and rt >= race.time + 0.15 and rt < race.time + 0.15 + HOP_T * 3 then
          -- (the winner, past the post: three hops)
          hopping = true
          racer(r, "Hop", rt - race.time - 0.15, cx, foot, px)
        elseif v < 0.5 then
          racer(r, "Idle", clock + lane * 0.4, cx, foot, px)
        else
          racer(r, "Walk", mv.anim[lane], cx, foot, px)
        end
        if not hopping then cloth(lane, cx - cs / 2 - px, foot - tall * 0.5 - cs / 2, cs) end
        if lane == mine then
          -- (the player's: a gold arrow over it, edged dark so it shows against the flames)
          local ax, ay = K.X(cx), K.Y(foot - tall - 1.2 + sin(clock * 6) * 0.6)
          local u = sc * 2.5
          K.col(C.black, 0.75)
          g.polygon("fill", ax - u * 1.25, ay - u * 1.55, ax + u * 1.25, ay - u * 1.55, ax, ay + u * 0.35)
          K.col(C.gold)
          g.polygon("fill", ax - u * 0.85, ay - u * 1.3, ax + u * 0.85, ay - u * 1.3, ax, ay - u * 0.1)
        end
      elseif cx <= tx - 16 then
        -- (left behind the picture: its cloth at the edge)
        cloth(lane, tx + 1, foot - cs - 0.4, cs)
        K.chevron(tx + cs + 2.6, foot - cs / 2 - 0.4, 2.6, C.white, -1)
      end
    end
    -- the near rail, going by faster
    local ry = lanesY + lanesH
    K.col(TR.fore)
    g.rectangle("fill", K.X(tx), K.Y(ry), tw * sc, railH * sc + 1)
    K.col(TR.rail)
    g.rectangle("fill", K.X(tx), K.Y(ry + railH * 0.22), tw * sc, max(1, 0.6 * sc))
    local s3 = cam * S * 1.3
    local o3 = s3 - floor(s3 / 26) * 26
    for n = 0, floor(tw / 26) + 1 do
      g.rectangle("fill", K.X(tx - o3 + n * 26), K.Y(ry + railH * 0.22), max(1, 0.9 * sc), railH * 0.78 * sc + 1)
    end
    K.scissor(mv.clip)
    K.ring(K.R(tx, ty, tw, th), 0, C.white, 0.22, 0.3)
  end

  -- the whole course: a rail lit as far as the leader, the quarters, the gate and the chequered post at its
  -- ends, six numbered dots (the leader's on top)
  local function drawStrip(x, y, w, h)
    local mine = st.race.bet.lane
    local g = G()
    local sc = K.sc
    Ck.well(K.R(x, y, w, h), 2.4)
    local r = min(2.5, h * 0.3)
    local gap = r * 2 + 0.3
    local x0 = x + 3.5 + r + gap * (LANES - 1)
    local flag = min(4.5, h - 4)
    local len = x + w - 3.5 - flag - r - 0.8 - x0
    local cy = y + h / 2
    local lead = 0
    for lane = 1, LANES do lead = max(lead, mv.x[lane]) end
    lead = min(1, lead / DIST)
    K.col(C.white, 0.2)
    K.box("fill", K.R(x0, cy - 0.5, len, 1), 0.5)
    K.col(K.UI.accent, 0.95)
    K.box("fill", K.R(x0, cy - 0.5, len * lead, 1), 0.5)
    K.col(C.white, 0.45)
    for q = 1, 3 do K.slant(K.R(x0 + len * q / 4 - 0.6, cy - 1.7, 1.2, 3.4), 0.7) end
    -- (the gate: a plate in the game's colour; the post: a chequered square in a gold line)
    Ck.plate(K.R(x0 - 2.4, cy - 2.4, 2.6, 4.8), LOOK.plateTop, LOOK.plate, 1)
    local fx, fy, q = x0 + len + r + 0.8, cy - flag / 2, flag / 3
    K.col(C.gold)
    K.box("fill", K.R(fx - 0.4, fy - 0.4, flag + 0.8, flag + 0.8), 0.6)
    K.col(C.white)
    K.box("fill", K.R(fx, fy, flag, flag), 0.3)
    K.col(C.cardInk)
    for n = 0, 3 do
      local cxn, cyn = n < 2 and 1 or (n == 2 and 0 or 2), n == 0 and 0 or (n == 1 and 2 or 1)
      g.rectangle("fill", K.X(fx + cxn * q), K.Y(fy + cyn * q), q * sc, q * sc)
    end
    -- (each where it is, but never under the one in front: close together they line up in their order)
    local fs = r * 1.35
    local before = x0 + len + gap
    for n = 1, LANES do
      local lane = mv.ord[n]
      before = min(x0 + len * max(0, min(1, mv.x[lane] / DIST)), before - gap)
      mv.dot[lane] = before
    end
    for n = LANES, 1, -1 do
      local lane = mv.ord[n]
      local dx = mv.dot[lane]
      K.col(lane == mine and C.gold or C.bg)
      g.circle("fill", K.X(dx), K.Y(cy), (r + (lane == mine and 0.75 or 0.4)) * sc)
      K.col(LANE_C[lane])
      g.circle("fill", K.X(dx), K.Y(cy), r * sc)
      K.col(C.white, lane == LANES and 0.1 or 0.2)
      g.ellipse("fill", K.X(dx), K.Y(cy - r * 0.45), r * 0.62 * sc, r * 0.32 * sc)
      K.bold(numText(lane), dx - r, cy - fs / 2 - fs * 0.1, fs, LANE_INK[lane], "center", r * 2)
    end
  end

  -- the commentary's line on a slanted plate (the game's colour its edge, two stripes past its end): the plate
  -- slides and the line wipes in as it changes
  local function drawCall(x, y, w, h, t)
    local line = st.line > 0 and st.lines[st.line] or T("race.call.ready")
    local k = min(1, (t - st.lineAt) / 0.26)
    local e = K.outCubic(k)
    if K.retro() then
      Ck.pane(K.R(x, y, w, h), 2.4, 0.14)
      local fs = K.fit(line, 4.6, w - 6)
      K.rise(e, 2.5)
      K.bold(line, x + 3, mid(y, h, fs), fs, C.text, "center", w - 6)
      K.settle(e)
      return
    end
    local lean = h * 0.4
    local pw = w - 6.4 - 4
    local px = x + 4 * K.outBack(k)
    K.col(C.black, 0.3)
    K.slant(K.R(px + 0.5, y + 0.7, pw, h), lean)
    K.col(K.UI.accent, 0.45)
    K.slant(K.R(px + pw - lean + 1.4, y, 2.2 + lean, h), lean)
    K.col(K.UI.accent, 0.2)
    K.slant(K.R(px + pw - lean + 5, y, 1.4 + lean, h), lean)
    K.col(K.UI.accent)
    K.slant(K.R(px, y, pw, h), lean)
    local ih = h - 1.4
    local il = lean * ih / h
    local ib = K.R(px + 0.9 + (lean - il) / 2, y + 0.7, pw - 1.8 - (lean - il), ih)
    K.col(C.bg, 0.94)
    K.slant(ib, il)
    K.col(K.UI.accent, 0.5 * (1 - e))
    K.slant(ib, il)
    K.slash(ib, 0.1, 0.03)
    local fs = K.fit(line, 4.6, pw - lean * 2 - 6)
    K.bold(line, px + lean, mid(y, h, fs) + (1 - e) * 1.5, fs, C.text, "center", pw - lean * 2, 0.25 + 0.75 * e)
  end

  -- a big moment over the stands, on a plate that slams in: "And they're off!", and at the post the winner
  -- (its cloth and its name, in gold; the commentary's line says how: "Photo finish!")
  local function drawMoment(tx, ty, tw, th, rt)
    local race = st.race
    local line, since, left = nil, 0, 1
    local finish = false
    if rt >= 0 and rt < MOMENT_T then
      line, since, left = st.lines[1], rt, (MOMENT_T - rt) / 0.25
    elseif rt >= race.time and st.phase == "race" then
      line, since, finish = race.card.runners[race.order[1]].name, rt - race.time, true
    end
    if not line then return end
    local h = min(10, max(8, min(14, th * 0.2)) + 1)
    local room = tw - 34
    local cs = finish and h * 0.62 or 0
    local size = K.fit(line, h * 0.62, room - 8 - h * 0.4 - cs)
    local lean = h * 0.4
    local w = K.width(line, size) + 7 + lean + (finish and cs + 2.5 or 0)
    local cx, cy = tx + 30 + room / 2, ty + 1 + h / 2
    local k = min(1, since / 0.24)
    local a = min(1, since / 0.07, left)
    local scale = 1 + 0.8 * (1 - K.outBack(k))
    local g = G()
    g.push()
    g.translate(K.X(cx), K.Y(cy))
    g.scale(scale, scale)
    g.translate(-K.X(cx), -K.Y(cy))
    local b = K.R(cx - w / 2, cy - h / 2, w, h)
    local top, deep = finish and C.goldTop or LOOK.plateTop, finish and C.goldDark or LOOK.plate
    K.col(deep, 0.5 * a)
    K.slant(K.R(b[1] + w - lean + 1.6, b[2], 2.2 + lean, h), lean)
    K.slant(K.R(b[1] - 3.8, b[2], 2.2 + lean, h), lean)
    K.col(C.white, a)
    K.slant(K.R(b[1] - 0.6, b[2] - 0.5, w + 1.2, h + 1), lean * (h + 1) / h)
    Ck.plate(b, top, deep, lean, a)
    if finish then
      plateCloth(race.order[1], b[1] + lean * 0.5 + 3.5, cy - cs / 2, cs)
      K.bold(line, b[1] + lean * 0.5 + 6 + cs, mid(b[2], h, size), size, C.cardInk, nil, nil, a)
    else
      K.bold(line, b[1], mid(b[2], h, size), size, C.white, "center", w, a)
    end
    K.col(C.white, 0.7 * (1 - k) * a)
    K.slant(b, lean)
    g.pop()
  end

  -- the running order as rows with the names, sliding as places change: one column, or two of three
  local function drawOrder(x, y, w, h, dt)
    local runners = st.race.card.runners
    local mine = st.race.bet.lane
    local cols = h >= LANES * 9 and 1 or 2
    local rows = LANES / cols
    local cw, rh = (w - (cols - 1) * 2) / cols, min(13, h / rows)
    for n = LANES, 1, -1 do
      local lane = mv.ord[n]
      local tc, tr = floor((n - 1) / rows), (n - 1) % rows
      if mv.row[lane] < 0 then mv.col[lane], mv.row[lane] = tc, tr end
      mv.col[lane], mv.row[lane] = K.approach(mv.col[lane], tc, dt, 10), K.approach(mv.row[lane], tr, dt, 10)
      local bx, by = x + mv.col[lane] * (cw + 2), y + mv.row[lane] * rh
      local b = K.R(bx, by + 0.4, cw, rh - 0.8)
      K.col(C.smoke, 0.9)
      K.box("fill", b, 2)
      Ck.pane(b, 2, lane == mine and 0.2 or 0.08)
      if lane == mine then
        if K.retro() then
          K.col(C.gold, 0.26)
          K.box("fill", b, 2)
        else
          Ck.chosen(b, 2, 0.34)
        end
        K.ring(b, 2, C.gold, 0.8, 0.3)
      end
      -- (its place: the leader's on a gold plate)
      if n == 1 and not K.retro() then
        local ph = min(5.4, rh - 2.6)
        Ck.plate(K.R(bx + 1, by + (rh - ph) / 2, 5.6, ph), C.goldTop, C.goldDark, ph * 0.3)
        K.bold(numText(n), bx + 1, mid(by, rh, 3.8), 3.8, C.cardInk, "center", 5.6)
      else
        K.bold(numText(n), bx + 1.3, mid(by, rh, 4), 4, n == 1 and C.gold or C.soft, "center", 5)
      end
      local s = min(6.4, rh - 2.4)
      plateCloth(lane, bx + 8.8, by + (rh - s) / 2, s)
      local name = runners[lane].name
      local fs = K.fit(name, 4.3, cw - s - 13)
      K.bold(name, bx + 11.5 + s, mid(by, rh, fs), fs, C.text)
    end
  end

  -- the finish: the first three and their margins, the bet, the tickets, the way on
  local function drawBoard(x, y, w, h, clock, t)
    local race = st.race
    local runners = race.card.runners
    local bet = race.bet
    local e = K.outCubic(min(1, (t - st.finAt) / 0.3))
    local rh = max(7.5, min(16, (h - 8.5 - 10 - 11.5 - 5) / 3))
    h = min(h, 8.5 + rh * 3 + 27)
    local b = K.R(x, y, w, h)
    K.rise(e, 6)
    K.col(C.smoke, 0.88)
    K.box("fill", b, 3)
    Ck.pane(b, 3, 0.1, 0.4)
    local ix, iw = x + 3, w - 6
    local retro = K.retro()
    local word = T("race.result")
    if retro then K.bold(word, ix, y + 1.8, K.fit(word, 4.8, iw * 0.5), C.gold)
    else tagAt(word, ix - 0.5, y + 1.5, 5.6, LOOK.plateTop, LOOK.plate, 4, nil, iw * 0.5) end
    K.text(st.raceName, ix, y + 2.5, K.fit(st.raceName, 3.6, iw * 0.4), C.soft, "right", iw)
    local top = y + 8.5
    local sprite = rh >= 11 and iw >= 110
    for p = 1, 3 do
      local lane = race.order[p]
      local r = runners[lane]
      local ry = top + (p - 1) * rh
      local rb = K.R(ix, ry + 0.4, iw, rh - 0.8)
      Ck.well(rb, 2)
      if lane == bet.lane then
        if retro then
          K.col(C.gold, 0.2)
          K.box("fill", rb, 2)
        else
          Ck.chosen(rb, 2, 0.3)
        end
      end
      -- (its place on a plate: gold, silver, bronze)
      local pw = T(POS_KEY[p])
      if retro then
        K.bold(pw, ix + 1.5, mid(ry, rh, 4.2), K.fit(pw, 4.2, 10), MEDAL[p])
      else
        local ph = min(6.2, rh - 2.4)
        Ck.plate(K.R(ix + 1.2, ry + (rh - ph) / 2, 12.4, ph), MEDAL_TOP[p], MEDAL_DEEP[p], ph * 0.32)
        local ps = K.fit(pw, 3.9, 9)
        K.bold(pw, ix + 1.2, mid(ry, rh, ps), ps, C.cardInk, "center", 12.4)
      end
      local cs = min(7, rh - 2.6)
      plateCloth(lane, ix + 15.4, ry + (rh - cs) / 2, cs)
      local nx = ix + 18 + cs
      if sprite then
        local px = fitPx(rh + 0.5, 0.72)
        racer(r, "Idle", clock + p * 0.5, nx + 19 * px, ry + rh - 1.6, px)
        nx = nx + 38 * px + 1.5
      end
      local note = p == 1 and st.timeText or st.margins[p]
      local nw = min(iw * 0.36, K.width(note, 3.6) + 1)
      local fs = K.fit(r.name, 4.6, ix + iw - 3 - nw - nx)
      K.bold(r.name, nx, mid(ry, rh, fs), fs, C.text)
      local ns = K.fit(note, 3.6, nw)
      K.text(note, ix + iw - 2 - nw, mid(ry, rh, ns), ns, C.soft, "right", nw)
    end
    -- the bet: its runner's cloth, Win or Place and its odds; won (and what) or lost
    local by = top + 3 * rh + 1.5
    Ck.pane(K.R(ix, by, iw, 10), 2, 0.16)
    plateCloth(bet.lane, ix + 2.8, by + 1.75, 6.5)
    local kw = T(KIND_KEY[bet.kind == "win" and 1 or 2])
    local ks = K.fit(kw, 4.2, iw * 0.24)
    K.bold(kw, ix + 12, mid(by, 10, ks), ks, C.text)
    K.text(oddsText(bet.odds10), ix + 13.5 + K.width(kw, ks), mid(by, 10, 4), 4, C.soft)
    -- (won, and what, or lost: the word on a plate, green or red)
    if st.pays > 0 then
      local ms = moneyFit(st.pays, 5, iw * 0.34)
      local mw = Ck.money(st.pays, ix + iw - 2.5, mid(by, 10, ms) + ms * 0.02, ms, C.goldTop, "right")
      local ww = T("race.betWon")
      if retro then K.bold(ww, ix + iw * 0.4, mid(by, 10, 4), K.fit(ww, 4, iw * 0.6 - mw - 6), C.green, "right", iw * 0.6 - mw - 5)
      else tagAt(ww, ix + iw - 4.5 - mw, by + 2.3, 5.4, C.greenTop, C.greenDark, 3.7, nil, iw * 0.3, true) end
    else
      local lw = T("race.betLost")
      if retro then K.bold(lw, ix, mid(by, 10, 4.2), K.fit(lw, 4.2, iw * 0.4), C.redTop, "right", iw - 3)
      else tagAt(lw, ix + iw - 2, by + 2.3, 5.4, C.redTop, C.redDeep, 3.7, nil, iw * 0.4, true) end
    end
    -- the tickets a long shot gave, and on to the next race
    local bw = min(iw, max(46, iw * 0.45))
    local fy = by + 12
    local fh = min(11.5, y + h - 1.5 - fy)
    if st.tickets > 0 then
      local tt = ticketText(st.tickets)
      if retro then K.bold(tt, ix + 1, mid(fy, fh, 3.8), K.fit(tt, 3.8, iw - bw - 4), C.gold)
      else tagAt(tt, ix, fy + (fh - 5.6) / 2, 5.6, C.goldTop, C.goldDark, 3.5, C.cardInk, iw - bw - 3) end
    end
    Ck.button(K.R(ix + iw - bw, fy, bw, fh), T("race.next"), "gold", true, AGAIN)
    K.settle(e)
  end

  local function drawRace(x, y, w, h, clock, t, dt, upright)
    local rt = t - st.t0
    local done = st.phase == "finish"
    sample(rt)
    if not done then K.addHit(mv.clip, "win", SKIP) end
    if upright then
      -- (upright: the track on top; the strip, the commentary and the order under it, or the result)
      local th = floor(h * 0.5)
      drawTrack(x, y, w, th, rt, clock, dt)
      drawMoment(x, y, w, th, rt)
      local by = y + th + 2
      if done then
        drawBoard(x, by, w, h - th - 2, clock, t)
      else
        drawStrip(x, by, w, 9.5)
        drawCall(x, by + 11, w, 9, t)
        drawOrder(x, by + 21.5, w, h - th - 23.5, dt)
      end
    else
      drawStrip(x, y, w, 9)
      drawCall(x, y + 10.5, w, 8.5, t)
      local ty = y + 20.5
      drawTrack(x, ty, w, h - 20.5, rt, clock, dt)
      drawMoment(x, ty, w, h - 20.5, rt)
      if done then drawBoard(x + 2, ty + 1.5, min(w * 0.62, 170), h - 23.5, clock, t) end
    end
    if not done then
      -- (a tap anywhere skips; so does this)
      Ck.button(K.R(x + 2, upright and y + 1.5 or y + 22, 24, 9), T("hint.skip"), "glass", false, SKIP)
    end
  end

  function W.draw(body, clock, portrait)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local t = now()
    local dt = mv.lastT and max(0, min(0.1, t - mv.lastT)) or 0
    mv.lastT, mv.dt, mv.clip = t, dt, body
    local upright = h > w * 0.85
    -- the odds: a few runs of the field a frame (the next card's while a race is shown)
    if st.phase == "card" then
      if not st.card.ready and Rc.prepare(60, 0.004) then
        st.readyAt = t
        sfx("SE_BALL_TRAY_ENTER")
      end
    else
      if not Rc.draft().ready then Rc.prepare(4, 0.002) end
      if st.phase == "race" then advance(t, t - st.t0) end
    end
    K.themeHold(true)
    if st.phase == "card" then
      drawCard(x, y, w, h, clock, t, dt, upright)
    else
      drawRace(x, y, w, h, clock, t, dt, upright)
      if st.phase == "finish" then
        if st.burst then
          st.burst = false
          Ck.burst(x + w / 2, y + h / 2, 30)
        end
        local won = st.pays > 0
        if Ck.result(body, clock, t - st.finAt, T(won and "race.won" or "race.lost"), st.pays, won and "win" or "lose") then
          K.addHit(body, "win", SKIP)
        end
      end
    end
    Ck.particles(clock, body)
    if st.toast and not K.toast(st.toast, t, K.R(x, y, w, h), C.red, C.green, K.UI.hud) then st.toast = nil end
    K.themeHold(false)
    K.scissor(body)
  end

  -- (a race left unsettled -- it shouldn't be: the window settles as it closes -- is paid before the first card)
  if Rc.pending() then Rc.settle(session()) end
  openCard()
  return W
end
