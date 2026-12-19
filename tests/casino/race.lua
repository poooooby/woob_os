-- Flame Body Derby's checks (run by tests/casino_test.lua: luajit mods/woob_os/tests/casino_test.lua <game> race).
-- The model (src/casino/race.lua): the odds' bounds, the card, a race's record against its result, the return
-- to the player (each bet's expected return by a large run of the same field as the truth), the chips (the least
-- stake a win gains on; the player's Pokédollars never touched), the tickets, settling on a close, the same race
-- from the same dice; the race's own dice (a seed, one race); the cheer (the same up to it, new after; a push, a
-- distraction, a burst, a stumble caught; three a race; nothing after its runner is home or the win is banked)
-- and what it's worth, measured with seeded bots (cheering well: about a tenth more wins, 95-97% back; back to
-- back: worse than quiet). The booth's words (three of every call at least, the pairs, the shouts). The window
-- (src/apps/casino_race.lua): a whole round by buttons and by taps with its cheers, one voice at a time, every
-- body, the garbage in each phase, its sounds and words.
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
  local baseWin, basePlace = 0.88, 0.88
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
    baseWin, basePlace = rw, rp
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

  -- ------- the race's own dice: a seed gives one race, whatever the casino's dice do meanwhile
  settleAll()
  local CH = Rc.CHEER
  local rec = Rc.rec
  local times = {}
  local function sigOf()
    local sum = 0
    for l = 1, LANES do
      for k = 1, rec.steps, 5 do sum = sum + rec.pos[l][k] * (l + k) end
    end
    local sig = ("%d|%.5f|%d"):format(rec.steps, sum, rec.events)
    for l = 1, LANES do sig = sig .. ("|%.5f"):format(rec.fin[l]) end
    for n = 1, rec.events do sig = sig .. ("|%d:%d@%.1f"):format(rec.evLane[n], rec.evKind[n], rec.evT[n]) end
    return sig
  end
  do
    H.rng(dice(31))
    Rc.next()
    local c = Rc.card()
    local a1, b1 = Rc.trial(c, 777001, nil, times, 0)
    local s1 = sigOf()
    T.check(a1 ~= b1 and rec.fin[a1] > 0 and rec.fin[a1] < rec.fin[b1] and rec.cheers == 0, "a trial: the first two home, nothing cheered")
    H.rng(dice(99))          -- (other dice at the casino: the race doesn't look at them)
    local thrown = 0
    local rng0, random0 = Cs.rng, Cs.random
    Cs.rng = function(n) thrown = thrown + 1 return rng0(n) end
    Cs.random = function() thrown = thrown + 1 return random0() end
    local a2, b2 = Rc.trial(c, 777001, nil, times, 0)
    local s2 = sigOf()
    Rc.trial(c, 777002, nil, times, 0)
    local s3 = sigOf()
    T.check(a1 == a2 and b1 == b2 and s1 == s2 and thrown == 0, "a seed gives the same race again, without a throw of the casino's dice")
    T.check(s3 ~= s1, "another seed, another race")
    local before = thrown
    Rc.run(c, false)
    T.check(thrown == before + 1, "one of the odds' runs: a single throw of the casino's dice (its seed)")
    Cs.rng, Cs.random = rng0, random0
  end

  -- ------- the cheer: the race run again from its seed, the same up to the cheer, new after it
  -- (the bet's race from a seed of our choosing: the casino's one throw at the bet is its seed)
  local function betOn(seed, lane, kind)
    settleAll()
    H.chips(5000)
    H.rng({ seed })
    local okB, race = Rc.bet(s, kind or "win", lane, 100)
    H.rng(nil)
    return okB and race or nil
  end
  local function snap(race, upTo)
    local out = {}
    for l = 1, LANES do
      out[l] = {}
      for k = 1, race.steps do out[l][k] = race.pos[l][k] end
    end
    out.steps, out.fin, out.time = race.steps, {}, race.time
    for l = 1, LANES do out.fin[l] = race.fin[l] end
    out.events = {}
    for n = 1, race.events do
      if race.evT[n] < upTo then out.events[#out.events + 1] = ("%d:%d@%.1f"):format(race.evLane[n], race.evKind[n], race.evT[n]) end
    end
    return out
  end
  -- (the same before `t`: every lane's samples up to it, what happened before it; -> the same, the cheered lane differs after)
  local function sameUntil(race, was, t, lane)
    local k0 = floor(t / DT) + 1
    local same, moved = true, false
    for l = 1, LANES do
      for k = 1, math.min(k0, race.steps, was.steps) do
        if race.pos[l][k] ~= was[l][k] then same = false end
      end
    end
    for k = k0 + 1, math.min(race.steps, was.steps) do
      if race.pos[lane][k] ~= was[lane][k] then moved = true end
    end
    local n = 0
    for i = 1, race.events do
      if race.evT[i] < t then
        n = n + 1
        if was.events[n] ~= ("%d:%d@%.1f"):format(race.evLane[i], race.evKind[i], race.evT[i]) then same = false end
      end
    end
    return same, moved
  end
  H.rng(dice(4711))
  Rc.next()
  Rc.card()
  do
    T.check(Rc.cheersLeft() == 0 and select(2, Rc.cheer(s, 5)) == "none", "no race held: nothing to cheer")
    local race = betOn(1234567, 3)
    T.check(race and race.seed == 1234567 and race.cheers == 0 and Rc.cheersLeft() == 3, "a bet: the race's seed kept, three cheers to use")
    local chips = H.chips()
    local okC, why = Rc.cheer(s, -0.5)
    T.check(not okC and why == "gate" and race.cheers == 0, "before the off: no cheer")
    -- (a push: anywhere before the stretch)
    local was = snap(race, 5.03)
    okC, why = Rc.cheer(s, 5.03)
    local same, moved = sameUntil(race, was, 5.03, 3)
    T.check(okC and why == "push" and race.cheers == 1 and race.cheerKind[1] == "push" and race.cheerT[1] == 5.03 and Rc.cheersLeft() == 2,
      "a cheer out in the country: a push (" .. tostring(why) .. ")")
    T.check(same and moved, "the race is the same up to the cheer, and its runner's run is new after it")
    T.check(Rc.race == race and Rc.pending() and H.chips() == chips, "the same race held, nothing staked or paid by a cheer")
    local ahead = race.pos[3][floor(7 / DT) + 1] - was[3][floor(7 / DT) + 1]
    note(ahead > 0 and ahead < 0.2, ("a push gains a little (%.3f m after 2 s)"):format(ahead))
    -- (back to back: a distraction, and it costs)
    was = snap(race, 5.5)
    okC, why = Rc.cheer(s, 5.5)
    same, moved = sameUntil(race, was, 5.5, 3)
    local behind = was[3][floor(8 / DT) + 1] - race.pos[3][floor(8 / DT) + 1]
    T.check(okC and why == "distract" and race.cheers == 2 and race.cheerKind[2] == "distract" and same and moved,
      "a cheer within " .. CH.GAP .. " s of the last: a distraction")
    note(behind > 0.1 and behind < 1.5, ("a distraction costs (%.3f m)"):format(behind))
    -- (down the stretch: a burst, and its runner home sooner)
    local tb
    for k = 1, race.steps do
      if race.pos[3][k] >= DIST * CH.STRETCH then tb = (k - 1) * DT + 0.02 break end
    end
    was = snap(race, tb)
    okC, why = Rc.cheer(s, tb)
    same, moved = sameUntil(race, was, tb, 3)
    T.check(okC and why == "burst" and race.cheers == 3 and same and moved and race.fin[3] < was.fin[3] and Rc.cheersLeft() == 0,
      ("a cheer down the stretch: a burst, home sooner (%.3f s)"):format(was.fin[3] - race.fin[3]))
    okC, why = Rc.cheer(s, tb + 3)
    T.check(not okC and why == "none" and race.cheers == 3, "three a race: no fourth")
    -- (the result's tables are the new run's, the held win with them)
    local fine4 = race.time == race.fin[race.order[1]] and race.won == (race.order[1] == 3) and race.pays == (race.won and 100 * race.bet.odds10 / 10 or 0)
    for place = 1, LANES do
      if race.rank[race.order[place]] ~= place then fine4 = false end
      if place > 1 and race.fin[race.order[place]] < race.fin[race.order[place - 1]] then fine4 = false end
    end
    for i = 2, race.calls do
      if race.callT[i] < race.callT[i - 1] then fine4 = false end
    end
    T.check(fine4 and race.callKind[1] == "off" and race.callA[race.calls] == race.order[1], "after the cheers: the order, the times, the cues and the held win agree")
    local pays = Rc.collect(s)
    T.check(pays == race.pays and H.chips() == chips + race.pays, "and that's what the race pays")
    -- (the same cheers, the same race: by the seam)
    H.rng(dice(4711))
    Rc.next()
    local c = Rc.card()
    times[1], times[2], times[3] = 5.03, 5.5, tb
    local a = Rc.trial(c, 1234567, 3, times, 3)
    T.check(a == race.order[1] and rec.cheers == 3 and rec.cheerKind[1] == "push" and rec.cheerKind[2] == "distract" and rec.cheerKind[3] == "burst"
      and math.abs(rec.fin[3] - race.fin[3]) < 1e-9, "the same seed and cheers: the same race again")
  end
  -- a stumble caught: found by trying seeds for one where the lane trips
  do
    H.rng(dice(4712))
    Rc.next()
    local c = Rc.card()
    local seed, at
    for sd = 1000, 1400 do
      Rc.trial(c, sd, nil, times, 0)
      for n = 1, rec.events do
        if rec.evLane[n] == 2 and rec.evKind[n] == 1 and rec.evT[n] > 3 and rec.evT[n] < 15 then seed, at = sd, rec.evT[n] break end
      end
      if seed then break end
    end
    T.check(seed ~= nil, "(a race where lane 2 stumbles)")
    if seed then
      local race = betOn(seed, 2, "place")
      local was = snap(race, at + 0.3)
      local n0
      for n = 1, race.events do
        if race.evLane[n] == 2 and race.evKind[n] == 1 and race.evT[n] == at then n0 = n end
      end
      local dur0 = race.evDur[n0]
      local okC, why = Rc.cheer(s, at + 0.3)
      local same, moved = sameUntil(race, was, at + 0.3, 2)
      local k2 = floor((at + 2.5) / DT) + 1
      T.check(okC and why == "steady" and same and moved and race.evT[n0] == at and race.evDur[n0] < dur0 and race.evDur[n0] <= 0.45,
        ("a cheer for a stumbling runner: steadied, the stumble cut short (%.1f of %.1f s)"):format(race.evDur[n0], dur0))
      note(race.pos[2][k2] - was[2][k2] > 0.8, ("and metres saved (%.2f m)"):format(race.pos[2][k2] - was[2][k2]))
      -- (its runner home: nothing more to cheer; the game saving: the result is fixed)
      okC, why = Rc.cheer(s, race.fin[2] + 0.1)
      T.check(not okC and why == "home" and race.cheers == 1, "its runner past the post: no cheer")
      local held = race.pays
      Cs.settleAll(s, { money = 0 })
      okC, why = Rc.cheer(s, at + 5)
      T.check(not okC and why == "over" and race.cheers == 1 and race.pays == held and Rc.cheersLeft() == 0, "the win banked (the game saved mid-race): no cheer changes it")
      Rc.collect(s)
    end
    H.rng(nil)
  end

  -- ------- the cheer, measured: seeded bots on the same races -- one quiet, one that cheers well (a stumble
  -- caught 0.4 s in, the rest spaced out down the stretch), one that cheers three times back to back
  do
    local function reachT(lane, p, from)
      local P = rec.pos[lane]
      for k = math.max(1, floor(from / DT) + 1), rec.steps do
        if (k - 1) * DT >= rec.fin[lane] then return nil end
        if P[k] >= DIST * p then return math.max(from, (k - 1) * DT) end
      end
    end
    local function stumbleT(lane, from)
      for n = 1, rec.events do
        if rec.evLane[n] == lane and rec.evKind[n] == 1 then
          local t = rec.evT[n] + 0.4
          if t >= from and t < rec.evT[n] + rec.evDur[n] then return t end
        end
      end
    end
    -- (both start from the quiet race, just run: Rc.rec is it)
    local function good(c, seed, lane, a, b)
      local n, from = 0, 0
      while n < CH.MAX do
        local t, tb = stumbleT(lane, from), reachT(lane, CH.STRETCH, from)
        if tb and (not t or tb < t) then t = tb end
        if not t then break end
        n = n + 1
        times[n] = t
        a, b = Rc.trial(c, seed, lane, times, n)
        from = t + CH.GAP + 0.05
      end
      return a, b, n
    end
    local function spam(c, seed, lane, t)
      times[1], times[2], times[3] = t, t + 0.3, t + 0.6
      return Rc.trial(c, seed, lane, times, 3)
    end
    local CARDS, EACH = 24, 80
    local d2 = dice(20261218)
    H.rng(d2)
    local bets, used = 0, 0
    local win = { quiet = 0, good = 0, spam = 0 }
    local back = { quiet = 0, good = 0, spam = 0 }
    local placed = { quiet = 0, good = 0, spam = 0 }
    local backP = { quiet = 0, good = 0, spam = 0 }
    local function count(key, a, b, lane, r)
      if a == lane then win[key], back[key] = win[key] + 1, back[key] + r.win end
      if a == lane or b == lane then placed[key], backP[key] = placed[key] + 1, backP[key] + r.place end
    end
    for _ = 1, CARDS do
      Rc.next()
      local c = Rc.card()
      for lane = 1, LANES do
        local r = c.runners[lane]
        for _ = 1, EACH do
          local seed = d2(2147483646)
          bets = bets + 1
          local a, b = Rc.trial(c, seed, nil, times, 0)
          count("quiet", a, b, lane, r)
          local ts = reachT(lane, CH.STRETCH + 0.01, 0) or 1
          local n
          a, b, n = good(c, seed, lane, a, b)
          used = used + n
          count("good", a, b, lane, r)
          a, b = spam(c, seed, lane, ts)
          count("spam", a, b, lane, r)
        end
      end
    end
    H.rng(nil)
    local lift, liftP = win.good / win.quiet, placed.good / placed.quiet
    local more = back.good / back.quiet
    note(lift > 1.05 and lift < 1.16, ("cheering well wins about a tenth more often: x%.3f (%d of %d bets against %d quiet; Place x%.3f; %.2f cheers a race)"):format(
      lift, win.good, bets, win.quiet, liftP, used / bets))
    -- (the return: the lift in wins on the Win bets' return measured above over 50,000 runs -- what was paid
    -- at these bets' own odds says the same more loosely: a long shot or two swing it)
    local ret, retP = baseWin * lift, basePlace * liftP
    note(ret > 0.935 and ret < 0.985 and retP > 0.93 and retP < 0.985, ("and returns %.1f%% on Win bets (%.1f%% quiet), %.1f%% on Place (%.1f%%); by what these bets paid: x%.3f, x%.3f"):format(
      ret * 100, baseWin * 100, retP * 100, basePlace * 100, more, backP.good / backP.quiet))
    local drop = win.spam / win.quiet
    note(drop < 0.97 and back.spam < back.quiet and placed.spam < placed.quiet and backP.spam < backP.quiet,
      ("cheering back to back is worse than keeping quiet: x%.3f the wins, %.1f%% back"):format(drop, baseWin * drop * 100))
    T.check(ret < 1 and retP < 1 and more < 1.2, "the house keeps its edge against the best cheering")
  end

  -- ------- the booth's words: Passimian's calls, Cinderace's quips, the pairs, the shouts
  local en = H.en
  local function variants(prefix)
    local n = 0
    while en[prefix .. "." .. (n + 1)] do n = n + 1 end
    return n
  end
  do
    local CALLS = { "off", "front", "lead", "stumble", "burst", "boxed", "charge", "trail", "half", "stretch", "closing", "clear",
                    "duel", "wins", "easy", "photo" }
    local short, total, bad = {}, 0, {}
    local function family(prefix, least, most)
      local n = variants(prefix)
      total = total + n
      if n < least then short[#short + 1] = prefix .. " (" .. n .. ")" end
      for i = 1, n do
        local text = en[prefix .. "." .. i]
        local _, subs = text:gsub("%%s", "")
        local _, pct = text:gsub("%%", "")
        if pct ~= subs or subs > most or #text > 78 or #text < 4 then bad[#bad + 1] = prefix .. "." .. i end
      end
      return n
    end
    for _, kind in ipairs(CALLS) do
      family("host.race.pa." .. kind, 3, 2)
      family("host.race.ci." .. kind, 3, 2)
    end
    family("host.race.pa.chargeRail", 3, 2)
    family("host.race.pa.ready", 3, 0)
    for _, ev in ipairs({ "cheer", "steady", "distract", "idle" }) do
      family("host.race.pa." .. ev, 3, 1)
      family("host.race.ci." .. ev, 3, 1)
    end
    for _, ev in ipairs({ "long", "fav", "pick", "place", "won", "wonLong", "lost", "close" }) do family("host.race.ci." .. ev, 3, 1) end
    family("host.race.pa.official", 3, 3)
    local p1, a1 = family("host.race.pa.banter", 6, 0), family("host.race.ci.answer", 6, 0)
    local p2, a2 = family("host.race.ci.banter", 6, 0), family("host.race.pa.answer", 6, 0)
    local shouts = family("race.shout", 4, 1)
    note(#short == 0, "three variants at least of every call, quip and remark (short: " .. table.concat(short, ", ") .. ")")
    note(#bad == 0, "every line takes the names it's given and fits its panel (not: " .. table.concat(bad, ", ") .. ")")
    note(p1 == a1 and p2 == a2 and p1 + p2 >= 12, ("the pairs: a line and its answer (%d + %d)"):format(p1, p2))
    note(total >= 200 and shouts >= 4, ("a large mix: %d lines for the booth and the stands"):format(total))
    for i = 1, shouts do
      if not en["race.shout." .. i]:find("%%s") then T.check(false, "a shout without its runner's name: " .. i) end
    end
    for _, kind in ipairs({ "steady", "burst", "push", "distract" }) do
      T.check(type(en["race.cheered." .. kind]) == "string", "the button's word for a cheer that was a " .. kind)
    end
  end

  -- ------- the window. (Words still to be merged into lang/en.lua -- CASINO_WORDS -- are lent to it: the
  -- booth's lines are counted from what English has)
  local env = H.env
  local realT, realHost, lent = env.T, env.casinoHs, false
  if realT and realT.has and not realT.has("host.race.pa.off.1") and en["host.race.pa.off.1"] then
    local T2 = setmetatable({}, { __index = realT, __call = function(_, k)
      local v = realT(k)
      if v == k and en[k] then return en[k] end
      return v
    end })
    T2.has = function(k) return realT.has(k) or en[k] ~= nil end
    T2.f = function(k, ...) return string.format(T2(k), ...) end
    env.T, env.casinoHs, lent = T2, nil, true
  end
  local Hs
  local function giveBack()
    if lent then env.T, env.casinoHs, lent = realT, realHost, false end
  end

  -- ------- the window: a whole round by buttons
  settleAll()
  H.chips(5000)
  local RUNNER, KIND, STAKE_DOWN, STAKE_UP, BET, NEXT, SKIP, AGAIN, CHEER = 100, 200, 211, 212, 213, 214, 220, 221, 222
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
  -- (frames until the race is `rt` seconds in)
  local function untilRt(W, st, rt, portrait)
    for _ = 1, 4000 do
      if st.phase ~= "race" or H.now() - st.t0 >= rt then break end
      H.draw(W, portrait)
    end
    return st.phase == "race"
  end
  local W, sub = H.open("race")
  Hs = env.casinoHs
  T.check(sub ~= nil and sub.look ~= nil and sub.state.phase == "card", "the window opens at the card")
  local st = sub.state
  T.check(Hs ~= nil and type(st.hosts) == "table" and st.hosts[1] and st.hosts[2] and st.hosts[1].name ~= st.hosts[2].name,
    "the booth's two: Passimian and Cinderace, each with a name")
  H.draw(W)
  T.check(not H.hasHit(BET) or st.card.ready, "no Bet & Race before the odds are up")
  T.check(untilReady(W, st), "the odds come up over a few frames")
  H.draw(W, false, 30)
  local allHits = H.hasHit(KIND + 1) and H.hasHit(KIND + 2) and H.hasHit(STAKE_DOWN) and H.hasHit(STAKE_UP) and H.hasHit(BET) and H.hasHit(NEXT)
  for lane = 1, LANES do allHits = allHits and H.hasHit(RUNNER + lane) end
  T.check(allHits and not H.hasHit(CHEER), "touch: every runner, Win | Place, the stake's arrows, Bet & Race, Next race")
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
  local race = st.race
  local tBet = H.now()
  T.check(race.bet.lane == lane and race.bet.kind == (kind == 1 and "win" or "place") and race.bet.stake == stake, "the bet as chosen")
  T.check(H.press(W, "b") and W.state.sub == sub and st.phase == "race", "B during a race does nothing")
  -- (in the gates: the booth sets the scene; nothing to cheer yet)
  H.draw(W, false, 20)
  T.check(H.hasHit(SKIP) and not H.hasHit(CHEER), "touch: the race can be skipped; no Cheer before the off")
  T.check(st.spoken >= 1 and #st.caption > 3 and (st.capWho == 1 or st.capWho == 2), "in the gates the booth has a word (" .. st.caption .. ")")
  H.press(W, "a")
  T.check(race.cheers == 0 and st.phase == "race" and H.now() - st.denyAt < 0.1, "A in the gates: nothing to cheer, the race not skipped")
  local hints = W.hints()
  T.check(type(hints) == "table" and #hints == 2 and hints[1][1] == "A" and hints[2][1] == "START", "hints during the race: A cheers, START skips")
  -- (the whole race watched: every frame one voice at most in the booth, the lines as things happen)
  local lines, last, frames2, both, callers = 0, "", 0, 0, { 0, 0 }
  local cheered = {}
  local function watch(portrait)
    H.draw(W, portrait)
    frames2 = frames2 + 1
    if Hs.talking(st.hosts[1]) and Hs.talking(st.hosts[2]) then both = both + 1 end
    if st.caption ~= last then
      last = st.caption
      if #last > 3 then lines, callers[st.capWho] = lines + 1, callers[st.capWho] + 1 end
    end
  end
  while st.phase == "race" and H.now() - st.t0 < 4 do watch(false) end
  T.check(H.hasHit(CHEER) and H.hasHit(SKIP), "touch: Cheer, once they're off")
  -- a cheer by A: the race goes on from where it was, the shout names the runner, the button says how it went
  local rt0 = H.now() - st.t0
  local k0 = floor(rt0 / DT) + 1
  local x0 = {}
  for l = 1, LANES do x0[l] = race.pos[l][k0] end
  local spoken0 = st.spoken
  H.press(W, "a")
  local same = st.race == race and st.phase == "race"
  for l = 1, LANES do same = same and race.pos[l][k0] == x0[l] end
  local kind1 = race.cheerKind[1]
  T.check(same and race.cheers == 1 and (kind1 == "push" or kind1 == "steady") and math.abs(race.cheerT[1] - rt0) < 1e-9, "A: a cheer, the race going on from where it was")
  T.check(st.cheerWord == "race.cheered." .. tostring(kind1) and st.cheerGood and st.shout:find(race.card.runners[lane].name, 1, true) ~= nil
    and H.now() - st.shoutAt < 0.1, "the shout names the runner, the button says how it went (" .. st.shout .. ")")
  T.check(math.abs(st.endShow - (math.min(race.endT, race.fin[race.order[3]] + 1) + 0.6)) < 1e-9, "the finish's time is the new run's")
  for _ = 1, 18 do watch(false) end
  H.press(W, "a")
  T.check(race.cheers == 2 and race.cheerKind[2] == "distract" and st.cheerWord == "race.cheered.distract" and not st.cheerGood,
    "A again at once: a distraction, and the button says so")
  T.check(st.spoken > spoken0, "the booth has something to say about it (" .. st.caption .. ")")
  for _ = 1, 200 do watch(frames2 % 240 >= 120) end
  -- (the third by touch; then there are none)
  W.tap(CHEER)
  T.check(race.cheers == 3 and st.phase == "race", "a tap on Cheer: the third")
  for _ = 1, 150 do watch(false) end
  local deny0 = st.denyAt
  H.press(W, "a")
  W.tap(CHEER)
  T.check(race.cheers == 3 and st.phase == "race" and st.denyAt > deny0, "none left: A and Cheer do nothing more (and never skip)")
  H.draw(W, false, 2)
  T.check(not H.hasHit(CHEER) and H.hasHit(SKIP), "its three used, the button is put out")
  while st.phase == "race" and frames2 < 3000 do watch(frames2 % 240 >= 120) end
  local took = H.now() - tBet
  note(st.phase == "finish" and took > 20 and took < 34, ("the race plays for its time (%.1f s)"):format(took))
  note(lines >= 7 and callers[1] >= 4 and callers[2] >= 1, ("the booth calls it as things happen (%d lines: Passimian %d, Cinderace %d)"):format(lines, callers[1], callers[2]))
  T.check(both == 0, "one voice at a time: never both panels up (" .. both .. " frames)")
  T.check(not Rc.pending() and st.pays == race.pays and H.chips() == 5000 - stake + race.pays, "the finish: the bet settled once, as the cheered race ended")
  H.draw(W, false, 20)
  T.check(H.hasHit(AGAIN) and not H.hasHit(CHEER), "touch: Next race at the finish")
  T.check(H.press(W, "b") and W.state.sub == sub, "B at the finish stays in the game")
  -- (the result: Cinderace to the player, then Passimian's official word; then they pass the time)
  local said0, heard = st.spoken, {}
  for _ = 1, 60 * 9 do
    H.draw(W, false)
    if st.caption ~= last then last, heard[#heard + 1] = st.caption, st.capWho end
  end
  T.check(st.spoken >= said0 + 1 and heard[#heard] == 1 and st.caption:find(race.card.runners[race.order[2]].name, 1, true) ~= nil,
    "the result from the booth: Passimian's official word names them (" .. st.caption .. ")")
  local idle0 = st.spoken
  for _ = 1, 60 * 20 do
    sub.input(H.input(), H.NONE)
    H.draw(W, false)
  end
  T.check(st.spoken > idle0 and st.phase == "finish", "waiting at the result, the booth passes the time (" .. st.caption .. ")")
  H.press(W, "a")
  H.draw(W, false, 2)
  if st.phase == "finish" then H.press(W, "a") end
  T.check(st.phase == "card" and st.card ~= race.card and st.card.no == race.card.no + 1 and H.chips() == 5000 - stake + race.pays, "A: the next race's card")
  T.check(not Hs.talking(st.hosts[1]) and not Hs.talking(st.hosts[2]), "the booth is quiet at the card")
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
  local BODIES = { { 264, 108 }, { 204, 108 }, { 164, 210 }, { 120, 140 }, { 152, 108 } }
  for _, size in ipairs(BODIES) do H.drawIn(W, size[1], size[2], 12) end
  stake = Rc.STAKES[st.stake]
  W.tap(BET)
  T.check(st.phase == "race" and H.chips() == 5000 - stake, "a tap on Bet & Race")
  for _, size in ipairs(BODIES) do
    H.drawIn(W, size[1], size[2], 40)
    T.check(H.hasHit(SKIP), "Skip in a body of " .. size[1] .. " x " .. size[2])
  end
  untilRt(W, st, 2.5)
  for _, size in ipairs(BODIES) do
    H.drawIn(W, size[1], size[2], 6)
    T.check(H.hasHit(CHEER) and H.hasHit(SKIP), "Cheer and Skip in a body of " .. size[1] .. " x " .. size[2])
    if st.race.cheers < 2 then W.tap(CHEER) end
    H.drawIn(W, size[1], size[2], 30)
  end
  T.check(st.phase == "race" and st.race.cheers == 2, "the race drawn in every body, cheered in two")
  W.tap(SKIP)
  race = st.race
  T.check(st.phase == "finish" and not Rc.pending() and H.chips() == 5000 - stake + race.pays, "a tap skips to the finish: settled")
  H.draw(W, false, 3)
  T.check(st.capWho == 1 and st.caption:find(race.card.runners[race.order[1]].name, 1, true) ~= nil,
    "skipped: the booth is at the winner's call (" .. st.caption .. ")")
  for _, size in ipairs(BODIES) do H.drawIn(W, size[1], size[2], 12) end
  H.draw(W, false, 200)
  W.tap(AGAIN)
  T.check(st.phase == "card" and st.card.no == race.card.no + 1, "a tap on Next race: the next card")

  -- ------- START skips; closed mid-race: settled all the same
  T.check(untilReady(W, st), "the next card's odds")
  stake = Rc.STAKES[st.stake]
  local before = H.chips()
  H.press(W, "start")
  T.check(st.phase == "race" and Rc.pending(), "START: Bet & Race")
  untilRt(W, st, 3)
  H.press(W, "start")
  race = st.race
  T.check(st.phase == "finish" and not Rc.pending() and race.cheers == 0 and H.chips() == before - stake + race.pays, "START during the race: skipped to the finish, settled")
  H.draw(W, false, 200)
  H.press(W, "a")
  if st.phase == "finish" then H.press(W, "a") end
  T.check(untilReady(W, st), "the next card's odds")
  before = H.chips()
  stake = Rc.STAKES[st.stake]
  H.press(W, "start")
  untilRt(W, st, 6)
  H.press(W, "a")
  race = st.race
  T.check(race.cheers == 1 and Rc.pending(), "(a race on, cheered once)")
  W.close()
  T.check(not Rc.pending() and H.chips() == before - stake + race.pays and race.paid, "closed mid-race: the bet settled (a win paid, a loss kept)")
  local m = H.chips()
  T.check(Rc.collect(s) == 0 and H.chips() == m and s.money == 50000, "and never paid twice (the Pokédollars untouched)")

  -- ------- garbage, in each phase (wide and upright). (Of eight readings, the quietest: this part has run a great
  -- deal of the model by now -- the bots' races -- and LuaJIT's code cache, filled, is flushed now and then, its
  -- traces made again on the heap over the next frames; and in a race things keep happening, each a path compiled
  -- as it's first taken. A draw that makes garbage every frame shows in every reading)
  H.chips(5000)
  W, sub = H.open("race")
  st = sub.state
  untilReady(W, st)
  H.draw(W, false, 200)
  local kb = H.garbageOf(30, function() H.draw(W, false) end, 8)
  note(kb < 0.3, ("the card's draw: %.2f KB a frame"):format(kb))
  H.draw(W, true, 60)
  kb = H.garbageOf(30, function() H.draw(W, true) end, 8)
  note(kb < 0.3, ("the card's draw, upright: %.2f KB a frame"):format(kb))
  H.press(W, "start")
  H.draw(W, false, 260)
  kb = H.garbageOf(30, function() H.draw(W, false) end, 8)
  note(kb < 0.3 and st.phase == "race", ("the race's draw: %.2f KB a frame"):format(kb))
  -- (a cheer just made: the shout up, the button's word, the runner's sparks. A first one beforehand: what a
  -- cheer shows is drawn by paths LuaJIT compiles as they're first taken)
  H.press(W, "a")
  H.draw(W, false, 130)
  H.press(W, "a")
  H.draw(W, false, 3)
  kb = H.garbageOf(10, function() H.draw(W, false) end, 6)
  local showing = st.race.cheers == 2 and st.cheerGood and H.now() - st.shoutAt < 1.4
  if kb >= 0.3 then
    -- (a shout is up a second and a half, a code cache's flush is felt for longer: the third cheer, then)
    H.draw(W, false, 130)
    H.press(W, "a")
    H.draw(W, false, 3)
    kb = math.min(kb, H.garbageOf(10, function() H.draw(W, false) end, 6))
    showing = showing and st.race.cheers == 3 and H.now() - st.shoutAt < 1.4
  end
  note(kb < 0.3 and st.phase == "race" and showing, ("the race's draw, a cheer showing: %.2f KB a frame"):format(kb))
  -- (upright first drawn a while: the order's rows and the plates take paths LuaJIT compiles late)
  H.draw(W, true, 150)
  kb = H.garbageOf(25, function() H.draw(W, true) end, 8)
  note(kb < 0.3 and st.phase == "race", ("the race's draw, upright: %.2f KB a frame"):format(kb))
  untilPhase(W, st, "finish")
  H.draw(W, false, 220)
  kb = H.garbageOf(30, function() H.draw(W, false) end, 8)
  note(kb < 0.3 and st.phase == "finish", ("the finish's draw: %.2f KB a frame"):format(kb))
  H.draw(W, true, 40)
  kb = H.garbageOf(30, function() H.draw(W, true) end, 8)
  note(kb < 0.3, ("the finish's draw, upright: %.2f KB a frame"):format(kb))
  W.close()
  settleAll()
  giveBack()

  -- ------- its sounds and words
  local missing, named = H.sounds("race")
  note(named >= 10 and #missing == 0, "every sound it plays is queued as it opens (missing: " .. table.concat(missing, ", ") .. ")")
  missing, named = H.words({ "src/apps/casino_race.lua", "src/casino/race.lua" }, { "race", "hint", "reason" })
  for _, code in ipairs({ "money", "stake", "busy", "runner", "odds" }) do
    named = named + 1
    if not H.en["reason.race." .. code] then missing[#missing + 1] = "reason.race." .. code end
  end
  note(named >= 45 and #missing == 0, "its words are in English (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
  local names = {}
  for _, r in ipairs(Rc.STABLE) do names[r.name] = true end
  local count = 0
  for _ in pairs(names) do count = count + 1 end
  T.check(count == #Rc.STABLE and count >= 12, "a dozen racers, each its own name (" .. count .. ")")
  s.money = 50000
  H.chips(5000)
end
