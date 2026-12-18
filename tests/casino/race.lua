-- Rapidash Racing's checks (run by tests/casino_test.lua: luajit mods/woob_os/tests/casino_test.lua <game> race).
-- The model (src/casino/race.lua): the odds' bounds, the card, a race's record against its result, the return
-- to the player (each bet's expected return by a large run of the same field as the truth), the chips (the least
-- stake a win gains on; the player's Pokédollars never touched), the tickets, settling on a close, the same race from the same dice. The window (src/apps/casino_race.lua): a
-- whole round by buttons and by taps, every body, the garbage in each phase, its sounds and words.
return function(H)
  local T, Cs, s = H.T, H.Cs, H.s
  local Rc = Cs.race
  T.check(type(Rc) == "table", "race: the model is there")
  if type(Rc) ~= "table" then return end
  local LANES, DIST, DT = Rc.LANES, Rc.DIST, Rc.DT
  local floor = math.floor
  -- (CASINO_SAY=1 prints what was measured: the odds seen, the times, the return, the garbage)
  local say = os.getenv("CASINO_SAY")
  local function note(ok, msg)
    T.check(ok, msg)
    if say then print((ok and "  ok    " or "  FAIL  ") .. msg) end
  end

  -- dice of our own (Park-Miller): the same numbers every run
  local function dice(seed)
    return function(n)
      seed = (seed * 48271) % 2147483647
      local u = seed / 2147483647
      if n then return floor(u * n) + 1 end
      return u
    end
  end
  local function settleAll()
    if Rc.pending() then Rc.settle(s) end
  end

  -- ------- the odds
  T.check(Rc.oddsOf(0.88) == 11 and Rc.oddsOf(1) == 11, "odds: never under x1.1")
  T.check(Rc.oddsOf(0.01) == 600 and Rc.oddsOf(0) == 600 and Rc.oddsOf(nil) == 600, "odds: never over x60")
  T.check(Rc.oddsOf(0.2) == 44 and Rc.oddsOf(0.5) == 18 and Rc.oddsOf(0.1) == 88, "odds: 0.88 / the chance, to a tenth")

  -- ------- the card: six different racers, the odds within their bounds
  H.rng(dice(20261204))
  local okCards, okOdds, lowest, highest = true, true, 999, 0
  for _ = 1, 12 do
    Rc.next()
    local card = Rc.card()
    local seen = {}
    if not card.ready or #card.runners ~= LANES then okCards = false end
    for lane = 1, LANES do
      local r = card.runners[lane]
      local racer = Rc.STABLE[r.id]
      if seen[r.id] or not racer or racer.name ~= r.name or not Cs.has(r.dex) or not Cs.pmd[r.key] then okCards = false end
      seen[r.id] = true
      for _, o in ipairs({ r.win10, r.place10 }) do
        if o ~= floor(o) or o < 11 or o > 600 then okOdds = false end
        lowest, highest = math.min(lowest, o), math.max(highest, o)
      end
      if r.place10 > r.win10 or r.win ~= r.win10 / 10 or r.place ~= r.place10 / 10 then okOdds = false end
      if not (r.pWin > 0 and r.pWin < 1 and r.pPlace >= r.pWin and r.pPlace < 1) then okOdds = false end
    end
  end
  note(okCards, "a card: six different racers of the stable, each a kind the game has, with a sprite")
  note(okOdds, ("the odds: tenths within x1.1 .. x60, Place never over Win (x%.1f .. x%.1f seen)"):format(lowest / 10, highest / 10))
  -- (the odds a few runs at a time, as the window makes them)
  local draft = Rc.next()
  T.check(draft and not draft.ready and draft.runners[LANES] and draft.runners[1].win == nil, "a draft: the runners at once, no odds yet")
  local ok, why = Rc.bet(s, "win", 1, 100)
  T.check(not ok and why == "odds" and H.chips() == 5000, "no bet before the odds are up")
  T.check(Rc.prepare(10) == false and draft.runs == 10, "the odds: ten runs of the field, not ready")
  local frames = 0
  while not Rc.prepare(50) and frames < 100 do frames = frames + 1 end
  T.check(draft.ready and draft.runs == Rc.SIMS and Rc.card() == draft and draft.runners[3].win10 >= 11, "the odds: ready after Rc.SIMS runs")

  -- ------- a race's record: against its result, within its time
  local fine, why2 = true, ""
  local fastest, slowest, longest = 99, 0, 0
  local function fail(msg) fine, why2 = false, msg end
  for _ = 1, 60 do
    local card = Rc.card()
    local a, b = Rc.run(card, true)
    local rec = Rc.rec
    local P = rec.pos
    local cross = {}
    for lane = 1, LANES do
      for k = 2, rec.steps do
        if P[lane][k] < P[lane][k - 1] then fail("a runner going backwards") end
        if not cross[lane] and P[lane][k] >= DIST then cross[lane] = k end
      end
      if not cross[lane] then fail("a runner never home") end
      if P[lane][1] ~= 0 then fail("not from the gate") end
    end
    if fine then
      for lane = 1, LANES do
        if lane ~= a and cross[lane] < cross[a] then fail("the winner wasn't first past the post") end
        if lane ~= a and lane ~= b and cross[lane] < cross[b] then fail("the second wasn't second past the post") end
      end
      local t = (cross[a] - 1) * DT
      fastest, slowest = math.min(fastest, t), math.max(slowest, t)
      for lane = 1, LANES do longest = math.max(longest, (cross[lane] - 1) * DT) end
    end
    Rc.next()
  end
  T.check(fine, "a recorded race agrees with its result (" .. why2 .. ")")
  note(fastest >= 20 and slowest <= 28 and longest < Rc.MAX_T,
    ("a race is won in 20 to 28 s and over within its time (won in %.1f .. %.1f s, the last home by %.1f s)"):format(fastest, slowest, longest))

  -- ------- the return: each bet's expected return, a long run of the same field as the truth
  do
    local CARDS, TRUTH = 20, 2500
    local win, place = {}, {}
    local rw, rp, n = 0, 0, 0
    local favW, favN, longW, longN = 0, 0, 0, 0
    for _ = 1, CARDS do
      Rc.next()
      local card = Rc.card()
      Rc.chances(card, TRUTH, win, place)
      local sw, sp = 0, 0
      for lane = 1, LANES do
        local r = card.runners[lane]
        rw, rp, n = rw + win[lane] * r.win, rp + place[lane] * r.place, n + 1
        sw, sp = sw + win[lane], sp + place[lane]
        if r.win10 >= 100 then longW, longN = longW + win[lane] * r.win, longN + 1
        elseif r.win10 < 40 then favW, favN = favW + win[lane] * r.win, favN + 1 end
      end
      if math.abs(sw - 1) > 1e-9 or math.abs(sp - 2) > 1e-9 then fail("chances that don't add up") end
    end
    rw, rp = rw / n, rp / n
    note(rw > 0.80 and rw < 0.93, ("Win bets return %.1f%% (over %d bets; under x4: %.1f%%, x10 and over: %.1f%%)"):format(
      rw * 100, n, favW / math.max(1, favN) * 100, longW / math.max(1, longN) * 100))
    note(rp > 0.80 and rp < 0.93, ("Place bets return %.1f%%"):format(rp * 100))
    T.check(fine, "the chances add up: one winner, two placed (" .. why2 .. ")")
  end

  -- ------- the least stake a win gains on: a short price rounds a small stake's win down to the stake itself
  do
    local fine3 = Rc.least(11) == 10 and select(2, Rc.least(11)) == 4 and Rc.least(12) == 5 and Rc.least(13) == 5
      and Rc.least(15) == 2 and Rc.least(19) == 2 and Rc.least(20) == 1 and Rc.least(600) == 1
    local every = true
    for o = 11, 600 do
      local least, step = Rc.least(o)
      if Rc.STAKES[step] ~= least or (step > 1 and Rc.pays(Rc.STAKES[step - 1], o) > Rc.STAKES[step - 1]) then fine3 = false end
      for _, stake in ipairs(Rc.STAKES) do
        if stake >= least and Rc.pays(stake, o) <= stake then every = false end
      end
    end
    T.check(fine3, "the least stake a win pays more than: 10 at x1.1, 5 at x1.2 .. x1.3, 2 at x1.5, 1 from x2")
    T.check(every, "from it up every stake's win gains at least a chip, at every price from x1.1 to x60")
  end

  -- ------- chips: the stake out at once, the win in once, nothing lost or doubled; the Pokédollars untouched
  settleAll()
  s.money = 50000
  H.chips(5000)
  local card = Rc.card()
  ok, why = Rc.bet(s, "win", 1, 0)
  T.check(not ok and why == "stake" and H.chips() == 5000, "a stake under the least: refused, nothing taken")
  ok, why = Rc.bet(s, "win", 1, 6000)
  T.check(not ok and why == "stake" and H.chips() == 5000, "a stake over the most: refused")
  ok, why = Rc.bet(s, "win", 1, 15.5)
  T.check(not ok and why == "stake", "a stake that isn't whole: refused")
  ok, why = Rc.bet(s, "win", 9, 10)
  T.check(not ok and why == "runner", "no such runner: refused")
  ok, why = Rc.bet(s, "show", 1, 10)
  T.check(not ok and why == "runner", "no such bet: refused")
  do
    -- (a price a 1-chip win would only hand back: refused, nothing taken)
    local r1 = card.runners[1]
    local was1 = r1.win10
    r1.win10 = 15
    local okL, whyL = Rc.bet(s, "win", 1, 1)
    r1.win10 = was1
    T.check(not okL and whyL == "stake" and H.chips() == 5000 and not Rc.pending() and Rc.card() == card,
      "1 chip at x1.5 (a win would only hand it back): refused, nothing taken")
  end
  H.chips(40)
  ok, why = Rc.bet(s, "win", 1, 50)
  T.check(not ok and why == "money" and H.chips() == 40 and not Rc.pending() and Rc.card() == card, "not enough chips: refused, the card kept")
  H.chips(5000)
  local plays0 = Cs.stats("race").plays
  local wonSeen, lostSeen, placedSeen, conserved, counted = false, false, false, true, true
  local races = 0
  while races < 80 and not (wonSeen and lostSeen and placedSeen) do
    races = races + 1
    local c = Rc.card()
    local kind = races % 2 == 0 and "place" or "win"
    -- (the favourite: it wins often enough to see both ends soon)
    local lane = 1
    for l = 2, LANES do
      if c.runners[l].win10 < c.runners[lane].win10 then lane = l end
    end
    local before, staked0, won0 = H.chips(), Cs.stats("race").staked, Cs.stats("race").won
    local okB, race = Rc.bet(s, kind, lane, 100)
    if not okB or H.chips() ~= before - 100 or not Rc.pending() then conserved = false break end
    local busy, reason = Rc.bet(s, "win", 1, 10)
    if busy or reason ~= "busy" or Rc.next() ~= nil then conserved = false end
    local first, second = race.order[1], race.order[2]
    local should = first == lane or (kind == "place" and second == lane)
    local odds10 = kind == "win" and c.runners[lane].win10 or c.runners[lane].place10
    local due = should and floor(100 * odds10 / 10) or 0
    if race.won ~= should or race.pays ~= due or race.bet.odds10 ~= odds10 then conserved = false end
    local mid = H.chips()
    local pays = Rc.collect(s)
    if pays ~= due or H.chips() ~= mid + due or Rc.pending() then conserved = false end
    local again, tk = Rc.collect(s)
    if again ~= 0 or tk ~= 0 or H.chips() ~= mid + due then conserved = false end
    if Cs.stats("race").staked ~= staked0 + 100 or Cs.stats("race").won ~= won0 + due then counted = false end
    -- (the result's own tables agree with each other)
    for place = 1, LANES do
      if race.rank[race.order[place]] ~= place then conserved = false end
      if place > 1 and (race.fin[race.order[place]] < race.fin[race.order[place - 1]] or race.margin[place] < 0) then conserved = false end
    end
    if race.callKind[1] ~= "off" or race.callA[race.calls] ~= first then conserved = false end
    for i = 2, race.calls do
      if race.callT[i] < race.callT[i - 1] then conserved = false end
    end
    if should then
      wonSeen = true
      if kind == "place" and second == lane then placedSeen = true end
    else
      lostSeen = true
    end
  end
  T.check(conserved, "a bet: the stake out when it's placed, the win (the stake x the odds, rounded down) in once, a loss nothing")
  note(wonSeen and lostSeen and placedSeen, "Win pays on first, Place on first or second (seen in " .. races .. " races)")
  T.check(counted and Cs.stats("race").plays == plays0 + races, "each race counted once (plays, staked, won)")
  T.check(Rc.card() ~= card and Rc.card().no == card.no + races, "a new card after each race, numbered on")

  -- ------- the same dice, the same race; and a long shot's win gives Rocket Tickets
  local function replay(seed, lane, odds10)
    settleAll()
    H.rng(dice(seed))
    Rc.next()
    local c = Rc.card()
    if odds10 then c.runners[lane].win10 = odds10 end
    local _, race = Rc.bet(s, "win", lane, 200)
    local sum = 0
    for l = 1, LANES do
      for k = 1, race.steps, 7 do sum = sum + race.pos[l][k] * (l + k) end
    end
    local sig = table.concat(race.order, ",") .. ("|%.6f|%.4f|%d|%d"):format(race.time, sum, race.calls, race.events)
    for l = 1, LANES do sig = sig .. "|" .. c.runners[l].name .. ":" .. c.runners[l].place10 end
    return race, sig
  end
  H.chips(5000)
  local race1, sig1 = replay(4242, 1)
  Rc.collect(s)
  local race2, sig2 = replay(4242, 1)
  Rc.collect(s)
  T.check(sig1 == sig2, "the same dice give the same card and the same race")
  local _, sig3 = replay(4243, 1)
  Rc.collect(s)
  T.check(sig3 ~= sig1, "other dice, another race")
  local winner = race2.order[1]
  local tickets0 = Cs.tickets()
  H.chips(5000)
  local race3 = replay(4242, winner, 300)
  T.check(race3.order[1] == winner and race3.won and race3.pays == 6000, "a x30 winner for 200 chips pays 6,000")
  local pays, tickets = Rc.collect(s)
  T.check(pays == 6000 and tickets == Cs.ticketsFor(200, 6000) and tickets == 4 and Cs.tickets() == tickets0 + 4,
    "a long shot's win gives Rocket Tickets (" .. tostring(tickets) .. ")")
  -- the game saving mid-race (Cs.settleAll): the win paid and counted now, the race still to be shown; its end
  -- then tells the same and pays nothing again
  H.chips(5000)
  local race4 = replay(4242, winner, 300)
  local plays4, tickets4 = Cs.stats("race").plays, Cs.tickets()
  local written = { money = 0 }
  local banked = Cs.settleAll(s, written)
  T.check(banked == 6000 and H.chips() == 10800 and written.money == 50000 and Rc.pending() and Cs.stats("race").plays == plays4 + 1
    and Cs.tickets() == tickets4 + 4, "the game saving mid-race: the win paid and counted now (the save's wallet the session's ₽), the race still held")
  pays, tickets = Rc.collect(s)
  T.check(pays == 6000 and tickets == 4 and H.chips() == 10800 and not Rc.pending() and race4.paid and Cs.stats("race").plays == plays4 + 1
    and Cs.tickets() == tickets4 + 4, "the race's end: the same win told, nothing paid or counted twice")
  H.rng(nil)
  T.check(s.money == 50000, "the player's Pokédollars untouched by every race (staked, won, paid, banked): " .. tostring(s.money))

  -- ------- the window: a whole round by buttons
  settleAll()
  H.chips(5000)
  local RUNNER, KIND, STAKE_DOWN, STAKE_UP, BET, NEXT, SKIP, AGAIN = 100, 200, 211, 212, 213, 214, 220, 221
  local function untilReady(W, st)
    for _ = 1, 900 do
      H.draw(W)
      if st.card.ready then return true end
    end
    return false
  end
  local function untilPhase(W, st, phase, most, portrait)
    for _ = 1, most or 3000 do
      if st.phase == phase then return true end
      H.draw(W, portrait)
    end
    return st.phase == phase
  end
  local W, sub = H.open("race")
  T.check(sub ~= nil and sub.look ~= nil and sub.state.phase == "card", "the window opens at the card")
  local st = sub.state
  H.draw(W)
  T.check(not H.hasHit(BET) or st.card.ready, "no Bet & Race before the odds are up")
  T.check(untilReady(W, st), "the odds come up over a few frames")
  H.draw(W, false, 30)
  local allHits = H.hasHit(KIND + 1) and H.hasHit(KIND + 2) and H.hasHit(STAKE_DOWN) and H.hasHit(STAKE_UP) and H.hasHit(BET) and H.hasHit(NEXT)
  for lane = 1, LANES do allHits = allHits and H.hasHit(RUNNER + lane) end
  T.check(allHits, "touch: every runner, Win | Place, the stake's arrows, Bet & Race, Next race")
  T.check(type(W.hints()) == "table" and #W.hints() >= 2, "hints at the card")
  -- (the pad: the runners, then the stake, then the buttons, round and round)
  T.check(st.lane == 1 and st.focus == "list", "the first runner chosen")
  H.go(W, "down")
  H.go(W, "down")
  T.check(st.lane == 3, "Down: the next runner")
  H.go(W, "right")
  T.check(st.kind == 2, "Right on a runner: Place")
  H.go(W, "left")
  T.check(st.kind == 1, "Left: Win")
  H.press(W, "select")
  T.check(st.kind == 2, "SELECT: Win | Place")
  for _ = 1, 3 do H.go(W, "down") end
  T.check(st.lane == 6 and st.focus == "list", "down to the last runner")
  H.go(W, "down")
  T.check(st.focus == "stake", "past the last runner: the stake")
  local stake0 = st.stake
  H.go(W, "right")
  T.check(st.stake == stake0 + 1, "Right on the stake: more")
  H.go(W, "left")
  H.go(W, "left")
  T.check(st.stake == stake0 - 1, "Left: less")
  H.press(W, "r")
  T.check(st.stake == stake0, "R: more (a shortcut)")
  H.go(W, "down")
  T.check(st.focus == "bet", "Down: Bet & Race")
  H.go(W, "right")
  T.check(st.focus == "next", "Right: Next race")
  local no = st.card.no
  local was = st.card
  H.press(W, "a")
  T.check(st.card ~= was and st.card.no == no and st.phase == "card" and H.chips() == 5000, "A on Next race: another card, nothing staked")
  T.check(untilReady(W, st), "its odds come up")
  H.go(W, "left")
  H.go(W, "up")
  T.check(st.focus == "stake", "Up from the buttons: the stake")
  H.go(W, "up")
  T.check(st.focus == "list" and st.lane == 6, "Up again: the last runner")
  for _ = 1, 5 do H.go(W, "up") end
  H.go(W, "up")
  T.check(st.focus == "bet", "Up from the first runner: the buttons")
  H.go(W, "down")
  T.check(st.focus == "list" and st.lane == 1, "Down from the buttons: the first runner")
  -- (the stake never over the chips held, never under the least a win on the chosen bet gains on)
  H.chips(70)
  for _ = 1, 9 do H.press(W, "r") end
  T.check(Rc.STAKES[st.stake] == 50, "the stake stops at what the chips held cover (" .. tostring(Rc.STAKES[st.stake]) .. ")")
  H.chips(5000)
  for _ = 1, 11 do H.press(W, "l") end
  do
    local r = st.card.runners[st.lane]
    local least = Rc.least(st.kind == 1 and r.win10 or r.place10)
    T.check(Rc.STAKES[st.stake] == least, "L down to the smallest stake a win there gains on (" .. tostring(least) .. " chips)")
    -- (a short price: 1 chip would only come back; the stepper stops above it)
    local was1 = r.place10
    r.place10, st.kind = 15, 2
    for _ = 1, 3 do H.press(W, "l") end
    T.check(Rc.STAKES[st.stake] >= 2, "at x1.5 the stake stays 2 chips at least (" .. tostring(Rc.STAKES[st.stake]) .. ")")
    r.place10 = was1
  end
  for _ = 1, 6 do
    if Rc.STAKES[st.stake] < 50 then H.press(W, "r") end
  end
  local stake = Rc.STAKES[st.stake]
  T.check(stake == 50, "the stake set to 50")
  H.go(W, "down")
  local lane, kind = st.lane, st.kind
  T.check(H.press(W, "a") and st.phase == "race" and H.chips() == 5000 - stake and Rc.pending(), "A: the stake taken, the race on")
  T.check(st.race.bet.lane == lane and st.race.bet.kind == (kind == 1 and "win" or "place") and st.race.bet.stake == stake, "the bet as chosen")
  T.check(H.press(W, "b") and W.state.sub == sub and st.phase == "race", "B during a race does nothing")
  H.draw(W, false, 30)
  T.check(H.hasHit(SKIP), "touch: the race can be skipped")
  T.check(type(W.hints()) == "table" and #W.hints() >= 1, "hints during the race")
  local lines, last, frames2 = 0, -1, 0
  while st.phase == "race" and frames2 < 3000 do
    H.draw(W, frames2 % 240 >= 120)
    frames2 = frames2 + 1
    if st.line ~= last then
      last = st.line
      if st.line > 0 and type(st.lines[st.line]) == "string" and #st.lines[st.line] > 3 then lines = lines + 1 end
    end
  end
  note(st.phase == "finish" and frames2 > 60 * 20 and frames2 < 60 * 34, ("the race plays for its time (%.1f s)"):format(frames2 / 60))
  note(lines >= 5, "the commentary changes as things happen (" .. lines .. " lines)")
  local race = st.race
  T.check(not Rc.pending() and st.pays == race.pays and H.chips() == 5000 - stake + race.pays, "the finish: the bet settled once")
  H.draw(W, false, 20)
  T.check(H.hasHit(AGAIN), "touch: Next race at the finish")
  T.check(H.press(W, "b") and W.state.sub == sub, "B at the finish stays in the game")
  H.draw(W, false, 200)
  H.press(W, "a")
  H.draw(W, false, 2)
  if st.phase == "finish" then H.press(W, "a") end
  T.check(st.phase == "card" and st.card ~= race.card and st.card.no == race.card.no + 1 and H.chips() == 5000 - stake + race.pays, "A: the next race's card")
  H.draw(W, false, 10)
  T.check(H.press(W, "b") and W.state.sub == nil, "B at the card: back to the lobby")
  W.close()

  -- ------- by taps, skipping; every body
  H.chips(5000)
  W, sub = H.open("race")
  st = sub.state
  T.check(untilReady(W, st), "by touch: the odds come up")
  W.tap(RUNNER + 4)
  T.check(st.lane == 4 and st.focus == "list", "a tap on a row chooses its runner")
  W.tap(KIND + 2)
  T.check(st.kind == 2, "a tap on Place")
  W.tap(KIND + 1)
  local i0 = st.stake
  W.tap(STAKE_UP)
  W.tap(STAKE_UP)
  W.tap(STAKE_DOWN)
  T.check(st.kind == 1 and st.stake == i0 + 1, "taps on the stake's arrows")
  was = st.card
  W.tap(NEXT)
  T.check(st.card ~= was and st.phase == "card", "a tap on Next race")
  T.check(untilReady(W, st), "its odds come up")
  for _, size in ipairs({ { 264, 108 }, { 204, 108 }, { 164, 210 }, { 120, 140 } }) do H.drawIn(W, size[1], size[2], 12) end
  stake = Rc.STAKES[st.stake]
  W.tap(BET)
  T.check(st.phase == "race" and H.chips() == 5000 - stake, "a tap on Bet & Race")
  for _, size in ipairs({ { 264, 108 }, { 204, 108 }, { 164, 210 }, { 120, 140 } }) do H.drawIn(W, size[1], size[2], 40) end
  T.check(st.phase == "race", "the race drawn in every body")
  W.tap(SKIP)
  race = st.race
  T.check(st.phase == "finish" and not Rc.pending() and H.chips() == 5000 - stake + race.pays, "a tap skips to the finish: settled")
  for _, size in ipairs({ { 264, 108 }, { 204, 108 }, { 164, 210 }, { 120, 140 } }) do H.drawIn(W, size[1], size[2], 12) end
  H.draw(W, false, 200)
  W.tap(AGAIN)
  T.check(st.phase == "card" and st.card.no == race.card.no + 1, "a tap on Next race: the next card")

  -- ------- closed mid-race: settled all the same
  T.check(untilReady(W, st), "the next card's odds")
  local before = H.chips()
  stake = Rc.STAKES[st.stake]
  H.press(W, "start")
  T.check(st.phase == "race" and Rc.pending(), "START: Bet & Race")
  H.draw(W, false, 90)
  race = st.race
  W.close()
  T.check(not Rc.pending() and H.chips() == before - stake + race.pays and race.paid, "closed mid-race: the bet settled (a win paid, a loss kept)")
  local m = H.chips()
  T.check(Rc.collect(s) == 0 and H.chips() == m and s.money == 50000, "and never paid twice (the Pokédollars untouched)")

  -- ------- garbage, in each phase (wide and upright)
  H.chips(5000)
  W, sub = H.open("race")
  st = sub.state
  untilReady(W, st)
  H.draw(W, false, 200)
  local kb = H.garbageOf(60, function() H.draw(W, false) end)
  note(kb < 0.3, ("the card's draw: %.2f KB a frame"):format(kb))
  H.draw(W, true, 60)
  kb = H.garbageOf(60, function() H.draw(W, true) end)
  note(kb < 0.3, ("the card's draw, upright: %.2f KB a frame"):format(kb))
  H.press(W, "start")
  H.draw(W, false, 260)
  kb = H.garbageOf(90, function() H.draw(W, false) end)
  note(kb < 0.3 and st.phase == "race", ("the race's draw: %.2f KB a frame"):format(kb))
  -- (upright first drawn a while: the order's rows and the plates take paths LuaJIT compiles late)
  H.draw(W, true, 150)
  kb = H.garbageOf(50, function() H.draw(W, true) end)
  note(kb < 0.3 and st.phase == "race", ("the race's draw, upright: %.2f KB a frame"):format(kb))
  untilPhase(W, st, "finish")
  H.draw(W, false, 220)
  kb = H.garbageOf(60, function() H.draw(W, false) end)
  note(kb < 0.3 and st.phase == "finish", ("the finish's draw: %.2f KB a frame"):format(kb))
  H.draw(W, true, 40)
  kb = H.garbageOf(60, function() H.draw(W, true) end)
  note(kb < 0.3, ("the finish's draw, upright: %.2f KB a frame"):format(kb))
  W.close()
  settleAll()

  -- ------- its sounds and words
  local missing, named = H.sounds("race")
  note(named >= 8 and #missing == 0, "every sound it plays is queued as it opens (missing: " .. table.concat(missing, ", ") .. ")")
  missing, named = H.words({ "src/apps/casino_race.lua", "src/casino/race.lua" }, { "race", "hint", "reason" })
  for _, code in ipairs({ "money", "stake", "busy", "runner", "odds" }) do
    named = named + 1
    if not H.en["reason.race." .. code] then missing[#missing + 1] = "reason.race." .. code end
  end
  note(named >= 50 and #missing == 0, "its words are in English (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
  local names = {}
  for _, r in ipairs(Rc.STABLE) do names[r.name] = true end
  local count = 0
  for _ in pairs(names) do count = count + 1 end
  T.check(count == #Rc.STABLE and count >= 12, "a dozen racers, each its own name (" .. count .. ")")
  s.money = 50000
  H.chips(5000)
end
