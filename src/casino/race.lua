-- Rapidash Racing, the Casino's race track: six Rapidash and Ponyta over 400 m, bet on to win or to place
-- and watched as it's run. A race is a simulation in tenths of a second. The field runs as a pack until the
-- turn for home -- the front-runners a little up on the pace, the closers a little down, those behind towed
-- along in the leader's slipstream -- and then it's the run to the post: the front-runners fade, the closers
-- kick, and class and each runner's form on the day tell. A gust drifts every two seconds, and now and then
-- something happens to a runner: a stumble, a burst, being boxed in behind a neighbour, a late charge. The
-- odds are made for the card by running that same simulation Rc.SIMS times for its field: 0.88 / the chance
-- (a 12% margin, as race betting has), between x1.1 and x60, to a tenth. The race is run when the bet is
-- placed; the window only plays it back, and the win is held until it has (Rc.collect), or the window closes
-- (Rc.settle).
--
--   Rc = race(Cs, deps)   (src/casino.lua makes it: Cs.race)
--   Rc.STABLE   the racers: { name (a proper noun: never translated), key (the sprite: "78" Rapidash, "78s",
--               "77" Ponyta, "77s"), dex, cls (its pace on an average day, about 1), style (1 front-runner,
--               2 steady, 3 closer), cons (how much its form varies, in % of pace) }
--   Rc.STYLE { "front", "steady", "closer" } ; Rc.LANES 6 ; Rc.DIST 400 (m) ; Rc.DT 0.1 (s a step) ;
--   Rc.MAX_T 40 (s: a race is over by then) ; Rc.LENGTH 2.4 (m) ; Rc.BASE (m/s) ; Rc.SIMS (per card) ;
--   Rc.STAKES { 1 .. 5000 } (the stepper's, in R-Chips) ; Rc.MIN_STAKE, Rc.MAX_STAKE ; Rc.MARGIN 0.88 ;
--   Rc.SHAPE (the race's shape: the pack, the turn for home, the kick and the fade; see below)
--   Rc.card() -> the next race, its odds made: { no, ready = true, runners = { [lane 1..6] = { id (in STABLE),
--               name, key, dex, style, cls, cons, pWin, pPlace (the chances found), win, place (the odds: 4.2),
--               win10, place10 (in tenths) } } }   (the same one until a race is run or Rc.next())
--   Rc.draft() -> the next race as far as it's made: the runners at once, the odds when `ready` (`runs`
--               of Rc.SIMS done) ;
--   Rc.prepare(n, seconds) -> ready   up to n more runs towards its odds (stopping early past `seconds` of
--               work): a window spreads the runs over its frames rather than stall on Rc.card()
--   Rc.next() -> a new draft (passing on a race without betting; nil while a race's win is held)
--   Rc.oddsOf(chance) -> the odds in tenths (11 .. 600)
--   Rc.pays(stake, odds10) -> what a win pays (the stake x the odds, rounded down to a whole chip)
--   Rc.least(odds10) -> stake, its step in Rc.STAKES   the least a win at those odds pays more than (1 chip at
--               x1.5 pays 1, only the stake back: 2 at least there; 10 at x1.1); Rc.bet refuses a stake under it
--   Rc.chances(card, n, win, place) -> win, place   n runs of the field, nothing recorded: each lane's share of
--               wins and of first-two finishes (the arrays are filled and returned; made when nil)
--   Rc.run(card, record) -> first, second (lanes)   one race; record: Rc.rec is filled (see Rc.bet)
--   Rc.bet(s, kind, lane, stake) -> true, race | false, reason   kind "win" | "place"; the stake is taken and
--               the race run and recorded (stakes in R-Chips: Cs.take / Cs.pay). race = { card, bet = { kind, lane, stake, odds10 }, won, pays,
--               steps (samples: pos[lane][k] is the lane's metres at (k - 1) * DT; they run on past the post),
--               pos, fin = { [lane] = seconds }, order = { lanes, first to last }, rank = { [lane] = place },
--               margin = { [place] = lengths behind the one in front }, time (the winner's), endT (the last
--               one's), events (how many) + evT / evKind / evLane / evDur (1 stumble, 2 burst, 3 boxed in,
--               4 late charge), calls (how many) + callT / callKind / callA / callB (the commentary's cues, in
--               order: "off", "front", "lead" (a from b), "stumble", "burst", "boxed", "charge", "trail" (a
--               is last), "half" (a leads b), "stretch", "closing" (a on b), "clear", "duel" (a and b), then
--               "wins" | "easy" | "photo" (a beat b)) }
--               The arrays are the model's own, used again by the next recorded race.
--   Rc.collect(s) -> pays, tickets   the held win paid (once) and the round counted (Cs.record) ; 0, 0 without
--   Rc.settle(s) -> pays, tickets    the same, for a window closed mid-race
--   Rc.bank(s) -> pays   the held win paid and counted at once (the game saving: Cs.settleAll); Rc.collect then
--       returns the same and pays nothing again
--   Rc.pending() -> a race's result is held ; Rc.race -> the last race run by Rc.bet
--   reasons: lang "reason.race.<reason>" ("money" (not enough chips) | "stake" (out of the steps' range, or under
--               Rc.least) | "busy" | "runner" | "odds": not made yet)
--   kept in the save: Cs.data().race = { n = races run } (the next race's number)

local floor, max, min = math.floor, math.max, math.min

local LANES = 6
local DIST, DT, BASE, LENGTH = 400, 0.1, 16.4, 2.4
local MAX_T = 40
local MAX_STEPS = 400
local COAST = 25                  -- steps recorded after the last one is past the post
local SIMS = 600
local MARGIN = 0.88
local ODDS_MIN, ODDS_MAX = 11, 600
-- (R-Chips: 1 is ₽10)
local MIN_STAKE, MAX_STAKE = 1, 5000
local STAKES = { 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000 }
local FRONT, STEADY, CLOSER = 1, 2, 3
local STYLE = { "front", "steady", "closer" }
local STUMBLE, BURST, BOXED, CHARGE = 1, 2, 3, 4

-- the race's shape (p: 0 at the gate, 1 at the post). Until TURN the field runs as a pack: a front-runner a
-- little up on the pace, a closer a little down, whoever is behind towed along in the leader's slipstream
-- (DRAFT a metre behind it, DRAFT_MAX at most) and a leader out on its own with the wind to itself (WIND).
-- From TURN it's the run to the post: the front-runner fades (to FF down), the closer kicks (to CK up), and
-- class and form, which count for little in the pack (E0), count for most (up to E1: about 1 over the race)
local SHAPE = { TURN = 0.6, FS = 0.012, FF = 0.036, CS = 0.012, CK = 0.042, E_FROM = 0.55, E0 = 0.3, E1 = 3.4,
                DRAFT = 0.003, DRAFT_MAX = 0.024, WIND = 0.006, DRAFT_UNTIL = 0.72 }
local OUT = { 0.24, 0.19, 0.15 }  -- out of the gate: how fast each style gets up to its pace
local GUST, GUST_STEPS, GUST_EASE = 0.058, 20, 0.12
-- what can happen, checked once a second for each runner: its chance, how long it lasts, its pace meanwhile
local P_STUMBLE, P_BURST, P_BOXED = 0.010, 0.012, 0.05
local P_CHARGE = { 0.012, 0.035, 0.085 }
local EV_DUR = { 0.9, 1.6, 1.4, 2.8 }
local EV_PACE = { 0.60, 1.11, 0.94, 1.085 }
local EV_REST = 2.0
local CHARGE_FROM = 0.66
-- the commentary: how far apart its cues are kept, each kind's weight when two come together
local CALL_GAP, CALL_MIN = 1.5, 0.8
local PRIO = { off = 5, front = 3, lead = 3, stumble = 4, burst = 2, boxed = 1, charge = 3, trail = 1, half = 2,
               stretch = 3, closing = 3, clear = 3, duel = 4, wins = 6, easy = 6, photo = 6 }
local EV_CALL = { "stumble", "burst", "boxed", "charge" }

local STABLE = {
  { name = "Wildfire", key = "78", dex = 78, cls = 1.012, style = FRONT, cons = 0.9 },
  { name = "Ember Dash", key = "78", dex = 78, cls = 1.008, style = STEADY, cons = 0.6 },
  { name = "Hot Streak", key = "78", dex = 78, cls = 1.006, style = CLOSER, cons = 1.0 },
  { name = "Solar Flare", key = "78", dex = 78, cls = 1.002, style = FRONT, cons = 1.3 },
  { name = "Quicksilver", key = "78s", dex = 78, cls = 1.011, style = CLOSER, cons = 1.2 },
  { name = "Ghost Flame", key = "78s", dex = 78, cls = 1.004, style = STEADY, cons = 0.8 },
  { name = "Scorcher", key = "78", dex = 78, cls = 0.998, style = FRONT, cons = 1.6 },
  { name = "Cinder", key = "77", dex = 77, cls = 0.996, style = CLOSER, cons = 1.1 },
  { name = "Kindle", key = "77", dex = 77, cls = 0.994, style = STEADY, cons = 0.7 },
  { name = "Little Spark", key = "77", dex = 77, cls = 0.990, style = FRONT, cons = 1.2 },
  { name = "Blue Blazes", key = "77s", dex = 77, cls = 1.000, style = STEADY, cons = 1.0 },
  { name = "Will-o'-Wisp", key = "77s", dex = 77, cls = 0.988, style = CLOSER, cons = 1.8 },
}

return function(Cs, deps)
  local Rc = { STABLE = STABLE, STYLE = STYLE, LANES = LANES, DIST = DIST, DT = DT, MAX_T = MAX_T, LENGTH = LENGTH,
               BASE = BASE, SIMS = SIMS, STAKES = STAKES, MIN_STAKE = MIN_STAKE, MAX_STAKE = MAX_STAKE, MARGIN = MARGIN,
               SHAPE = SHAPE }

  -- ------- the simulation: every array is kept and used again
  local pos, vel, dev, gust, gustTo = {}, {}, {}, {}, {}
  local evKind, evEnd, evFree, charged, fin = {}, {}, {}, {}, {}
  local sty = {}
  local rec = { pos = {}, steps = 0, events = 0, evT = {}, evKind = {}, evLane = {}, evDur = {},
                calls = 0, callT = {}, callKind = {}, callA = {}, callB = {} }
  for i = 1, LANES do rec.pos[i] = {} end
  Rc.rec = rec

  local function start(card)
    local runners = card.runners
    for i = 1, LANES do
      local r = runners[i]
      pos[i], vel[i] = 0, 0
      sty[i] = r.style
      -- (its form on the day: four dice, about a normal one; with its class, how far off the par pace it is)
      dev[i] = r.cls - 1 + (Cs.random() + Cs.random() + Cs.random() + Cs.random() - 2) * 1.732 * r.cons * 0.01
      gust[i], gustTo[i] = 0, (Cs.random() - 0.5) * 2 * GUST
      evKind[i], evEnd[i], evFree[i], charged[i], fin[i] = 0, 0, 2, false, 0
    end
  end

  -- one step from k * DT: -> how many are past the post
  local function step(k, record)
    local t = k * DT
    local done = 0
    local TURN, FS, FF, CS, CK = SHAPE.TURN, SHAPE.FS, SHAPE.FF, SHAPE.CS, SHAPE.CK
    local E_FROM, E0, E1 = SHAPE.E_FROM, SHAPE.E0, SHAPE.E1
    local DRAFT, DRAFT_MAX, WIND, DRAFT_UNTIL = SHAPE.DRAFT, SHAPE.DRAFT_MAX, SHAPE.WIND, SHAPE.DRAFT_UNTIL
    local lead, second = -1, -1
    for i = 1, LANES do
      local x = pos[i]
      if x > lead then lead, second = x, lead
      elseif x > second then second = x end
    end
    for i = 1, LANES do
      local x = pos[i]
      if fin[i] > 0 then
        -- (past the post: easing down)
        local v = max(6, vel[i] * 0.975)
        vel[i], pos[i] = v, x + v * DT
        done = done + 1
      else
        local p = x / DIST
        local s = sty[i]
        local m = 1
        if s == FRONT then
          m = p < TURN and 1 + FS or 1 + FS - (FS + FF) * (p - TURN) / (1 - TURN)
        elseif s == CLOSER then
          m = p < TURN and 1 - CS or 1 - CS + (CS + CK) * (p - TURN) / (1 - TURN)
        end
        m = m * (1 + dev[i] * (p < E_FROM and E0 or E0 + (E1 - E0) * (p - E_FROM) / (1 - E_FROM)))
        if (k + i * 3) % GUST_STEPS == 0 then gustTo[i] = (Cs.random() - 0.5) * 2 * GUST end
        local g = gust[i] + (gustTo[i] - gust[i]) * GUST_EASE
        gust[i] = g
        local ek = evKind[i]
        if ek ~= 0 and t >= evEnd[i] then
          ek = 0
          evKind[i] = 0
        end
        if ek == 0 and (k + i) % 10 == 0 and t >= evFree[i] then
          local r = Cs.random()
          if r < P_STUMBLE then
            ek = STUMBLE
          elseif r < P_STUMBLE + P_BURST then
            ek = BURST
          else
            r = (r - P_STUMBLE - P_BURST) / (1 - P_STUMBLE - P_BURST)
            -- (boxed in: a neighbour just in front)
            local boxed = false
            if i > 1 then
              local d = pos[i - 1] - x
              boxed = d > 0.4 and d < 3.5
            end
            if not boxed and i < LANES then
              local d = pos[i + 1] - x
              boxed = d > 0.4 and d < 3.5
            end
            if boxed and r < P_BOXED then
              ek = BOXED
            elseif p > CHARGE_FROM and not charged[i] and r > 1 - P_CHARGE[s] then
              ek = CHARGE
              charged[i] = true
            end
          end
          if ek ~= 0 then
            evKind[i], evEnd[i], evFree[i] = ek, t + EV_DUR[ek], t + EV_DUR[ek] + EV_REST
            if record then
              local n = rec.events + 1
              rec.events = n
              rec.evT[n], rec.evKind[n], rec.evLane[n], rec.evDur[n] = t, ek, i, EV_DUR[ek]
            end
          end
        end
        if p < DRAFT_UNTIL then
          local d = lead - x
          if d > 0 then m = m + min(DRAFT_MAX, DRAFT * d)
          elseif x - second > 1.5 then m = m - WIND end
        end
        local want = BASE * m * (1 + g)
        if ek ~= 0 then want = want * EV_PACE[ek] end
        local v0 = vel[i]
        local v = v0 + (want - v0) * (ek == STUMBLE and 0.8 or (t < 2 and OUT[s] or 0.35))
        local nx = x + v * DT
        if nx >= DIST then
          fin[i] = t + (DIST - x) / v
          done = done + 1
        end
        pos[i], vel[i] = nx, v
      end
    end
    return done
  end

  local function run(card, record)
    start(card)
    local P = rec.pos
    if record then
      rec.events = 0
      for i = 1, LANES do P[i][1] = 0 end
    end
    local need = record and LANES or 2
    local k, done = 0, 0
    while k < MAX_STEPS do
      done = step(k, record)
      k = k + 1
      if record then
        for i = 1, LANES do P[i][k + 1] = pos[i] end
      end
      if done >= need then break end
    end
    if record then
      -- (a race that ran out of time: the rest placed by where they were. Then on past the post a while)
      for i = 1, LANES do
        if fin[i] <= 0 then fin[i] = MAX_T + (DIST - pos[i]) / BASE end
      end
      for _ = 1, COAST do
        step(k, false)
        k = k + 1
        for i = 1, LANES do P[i][k + 1] = pos[i] end
      end
      rec.steps = k + 1
    end
    -- the first two home
    local a, b = 0, 0
    for i = 1, LANES do
      local f = fin[i]
      if f > 0 then
        if a == 0 or f < fin[a] then a, b = i, a
        elseif b == 0 or f < fin[b] then b = i end
      end
    end
    if a == 0 or b == 0 then
      -- (not two home in the time there is: by how far they got)
      for i = 1, LANES do
        if i ~= a and (b == 0 or pos[i] > pos[b]) then b = i end
      end
      if a == 0 then
        a, b = b, 0
        for i = 1, LANES do
          if i ~= a and (b == 0 or pos[i] > pos[b]) then b = i end
        end
      end
    end
    return a, b
  end
  Rc.run = run

  function Rc.chances(card, n, win, place)
    win, place = win or {}, place or {}
    for i = 1, LANES do win[i], place[i] = 0, 0 end
    for _ = 1, n do
      local a, b = run(card, false)
      win[a], place[a], place[b] = win[a] + 1, place[a] + 1, place[b] + 1
    end
    for i = 1, LANES do win[i], place[i] = win[i] / n, place[i] / n end
    return win, place
  end

  function Rc.oddsOf(chance)
    if not chance or chance <= 0 then return ODDS_MAX end
    return max(ODDS_MIN, min(ODDS_MAX, floor(MARGIN / chance * 10 + 0.5)))
  end
  local function pays(stake, odds10) return floor(stake * odds10 / 10) end
  Rc.pays = pays
  -- (a short price on a small stake rounds down to the stake itself: the least stake a win gains on. The odds
  -- stay what they are, and the house's edge with them)
  function Rc.least(odds10)
    for i = 1, #STAKES do
      if pays(STAKES[i], odds10) > STAKES[i] then return STAKES[i], i end
    end
    return STAKES[#STAKES], #STAKES
  end

  -- ------- the card
  local card
  local wins, places = {}, {}
  local held
  local function racesRun()
    local d = Cs.data()
    if type(d.race) ~= "table" then d.race = { n = 0 } end
    return d.race
  end
  function Rc.draft()
    if card then return card end
    -- (the racers whose kind the game has; the whole stable if that leaves too few)
    local pool = {}
    for i = 1, #STABLE do
      if Cs.has(STABLE[i].dex) then pool[#pool + 1] = i end
    end
    if #pool < LANES then
      pool = {}
      for i = 1, #STABLE do pool[i] = i end
    end
    local c = { no = (tonumber(racesRun().n) or 0) + 1, runners = {}, ready = false, runs = 0 }
    for lane = 1, LANES do
      local j = Cs.rng(#pool)
      local id = pool[j]
      pool[j] = pool[#pool]
      pool[#pool] = nil
      local r = STABLE[id]
      c.runners[lane] = { id = id, name = r.name, key = r.key, dex = r.dex, style = r.style, cls = r.cls, cons = r.cons }
      wins[lane], places[lane] = 0, 0
    end
    card = c
    return c
  end
  -- the odds: the field run SIMS times. One win and two places are counted in beforehand, shared out evenly:
  -- a chance is never nothing, and a long shot's odds aren't flattered by a lucky count
  function Rc.prepare(n, seconds)
    local c = Rc.draft()
    if c.ready then return true end
    local t0 = seconds and os.clock()
    for _ = 1, min(n or SIMS, SIMS - c.runs) do
      local a, b = run(c, false)
      wins[a], places[a], places[b] = wins[a] + 1, places[a] + 1, places[b] + 1
      c.runs = c.runs + 1
      if t0 and os.clock() - t0 > seconds then break end
    end
    if c.runs < SIMS then return false end
    for lane = 1, LANES do
      local r = c.runners[lane]
      r.pWin = (wins[lane] + 1) / (SIMS + LANES)
      r.pPlace = (places[lane] + 2) / (SIMS + LANES)
      r.win10, r.place10 = Rc.oddsOf(r.pWin), Rc.oddsOf(r.pPlace)
      r.win, r.place = r.win10 / 10, r.place10 / 10
    end
    c.ready = true
    return true
  end
  function Rc.card()
    Rc.prepare()
    return card
  end

  -- ------- a race for chips
  function Rc.pending() return held ~= nil end
  function Rc.next()
    if held then return nil end
    card = nil
    return Rc.draft()
  end

  local function addCall(t, kind, a, b)
    local n = rec.calls + 1
    rec.calls = n
    rec.callT[n], rec.callKind[n], rec.callA[n], rec.callB[n] = t, kind, a, b or 0
  end
  -- the commentary's cues, from the race as recorded: the leader settling, each change of lead (held half a
  -- second), what happened to whom, the halfway mark, the stretch, a duel near the post, the finish
  local function makeCalls(race)
    local P, steps = rec.pos, rec.steps
    rec.calls = 0
    addCall(0, "off", 0)
    for n = 1, rec.events do addCall(rec.evT[n], EV_CALL[rec.evKind[n]], rec.evLane[n]) end
    local lead, cand, since = 0, 0, 0
    local trail, half, stretch, closing, duel = false, false, false, false, false
    local winT = race.time
    for k = 1, steps do
      local t = (k - 1) * DT
      if t >= winT then break end
      local a, b = 1, 0
      for i = 2, LANES do
        if P[i][k] > P[a][k] then a, b = i, a
        elseif b == 0 or P[i][k] > P[b][k] then b = i end
      end
      if b == 0 then b = 2 end
      local x = P[a][k]
      if lead == 0 then
        if t >= 2.4 then
          lead = a
          addCall(t, "front", a, b)
        end
      elseif a ~= lead then
        if cand ~= a then cand, since = a, k end
        if k - since >= 4 and x - P[lead][k] > 0.2 then
          addCall(t, "lead", a, lead)
          lead, cand = a, 0
        end
      else
        cand = 0
      end
      if not trail and x >= DIST * 0.3 then
        trail = true
        local last = 1
        for i = 2, LANES do
          if P[i][k] < P[last][k] then last = i end
        end
        addCall(t, "trail", last, a)
      end
      if not half and x >= DIST * 0.5 then
        half = true
        addCall(t, "half", a, b)
      end
      if not stretch and x >= DIST * 0.74 then
        stretch = true
        addCall(t, "stretch", a, b)
      end
      if not closing and x >= DIST * 0.84 then
        closing = true
        -- (the second one within three metres and gaining: it's closing; the leader well away: it's clear)
        local gap, was = x - P[b][k], P[a][k - 5] - P[b][k - 5]
        if gap < 3 and gap < was then addCall(t, "closing", b, a)
        elseif gap >= 3 then addCall(t, "clear", a, b) end
      end
      if not duel and x >= DIST * 0.92 and x - P[b][k] < 0.8 then
        duel = true
        addCall(t, "duel", a, b)
      end
    end
    local m = race.margin[2]
    addCall(winT, m < 0.25 and "photo" or (m > 4 and "easy" or "wins"), race.order[1], race.order[2])
    -- in order of time (few: an insertion sort), then thinned: a cue too soon after the last is dropped, or
    -- takes its place when it weighs more
    local T, Kd, A, B = rec.callT, rec.callKind, rec.callA, rec.callB
    local n = rec.calls
    for i = 2, n do
      local t, kd, a, b = T[i], Kd[i], A[i], B[i]
      local j = i - 1
      while j >= 1 and T[j] > t do
        T[j + 1], Kd[j + 1], A[j + 1], B[j + 1] = T[j], Kd[j], A[j], B[j]
        j = j - 1
      end
      T[j + 1], Kd[j + 1], A[j + 1], B[j + 1] = t, kd, a, b
    end
    local kept = 0
    for i = 1, n do
      local keep, over = kept == 0, false
      if not keep then
        local gap = T[i] - T[kept]
        if gap >= CALL_GAP then
          keep = true
        elseif PRIO[Kd[i]] > PRIO[Kd[kept]] then
          keep, over = true, gap < CALL_MIN and kept > 1
        end
      end
      if keep then
        if not over then kept = kept + 1 end
        T[kept], Kd[kept], A[kept], B[kept] = T[i], Kd[i], A[i], B[i]
      end
    end
    rec.calls = kept
  end

  function Rc.bet(s, kind, lane, stake)
    if held then return false, "busy" end
    local c = Rc.draft()
    if not c.ready then return false, "odds" end
    local r = c.runners[lane]
    if not r or (kind ~= "win" and kind ~= "place") then return false, "runner" end
    stake = tonumber(stake)
    if not stake or stake ~= floor(stake) or stake < MIN_STAKE or stake > MAX_STAKE then return false, "stake" end
    local odds10 = kind == "win" and r.win10 or r.place10
    if pays(stake, odds10) <= stake then return false, "stake" end
    if not Cs.take(s, stake) then return false, "money" end
    run(c, true)
    local race = { card = c, steps = rec.steps, dt = DT, dist = DIST, pos = rec.pos, fin = {}, order = {}, rank = {},
                   margin = {}, bet = { kind = kind, lane = lane, stake = stake, odds10 = odds10 } }
    for i = 1, LANES do race.fin[i], race.order[i] = fin[i], i end
    -- (first to last: by their times; an insertion sort)
    local order = race.order
    for i = 2, LANES do
      local l = order[i]
      local j = i - 1
      while j >= 1 and fin[order[j]] > fin[l] do
        order[j + 1] = order[j]
        j = j - 1
      end
      order[j + 1] = l
    end
    race.margin[1] = 0
    for place = 1, LANES do
      race.rank[order[place]] = place
      if place > 1 then race.margin[place] = (fin[order[place]] - fin[order[place - 1]]) * BASE / LENGTH end
    end
    race.time, race.endT = fin[order[1]], fin[order[LANES]]
    race.won = order[1] == lane or (kind == "place" and order[2] == lane)
    race.pays = race.won and pays(stake, odds10) or 0
    makeCalls(race)
    race.events, race.evT, race.evKind, race.evLane, race.evDur = rec.events, rec.evT, rec.evKind, rec.evLane, rec.evDur
    race.calls, race.callT, race.callKind, race.callA, race.callB = rec.calls, rec.callT, rec.callKind, rec.callA, rec.callB
    held = race
    Rc.race = race
    card = nil
    local d = racesRun()
    d.n = (tonumber(d.n) or 0) + 1
    Cs.keep()
    return true, race
  end

  -- (the held race paid and counted now, still being shown: the game saving. Collect hands back the same)
  function Rc.bank(s)
    local race = held
    if not race or race.banked then return 0 end
    race.banked = true
    if race.pays > 0 then Cs.pay(s, race.pays) end
    race.tickets = Cs.record("race", race.bet.stake, race.pays)
    return race.pays
  end
  function Rc.collect(s)
    local race = held
    if not race then return 0, 0 end
    Rc.bank(s)
    held = nil
    race.paid = true
    return race.pays, race.tickets
  end
  Rc.settle = Rc.collect

  return Rc
end
