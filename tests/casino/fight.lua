-- The Casino's Live Fights: run by tests/casino_test.lua (luajit mods/woob_os/tests/casino_test.lua firered fight).
-- The model: the roster (and a Red / Blue / Yellow one made by hand, maxDex 151), the level 50 stats, the type
-- chart on the chosen attack, the odds' bounds and the card's three kinds, the timeline's consistency over
-- hundreds of recorded bouts (and how often each wildcard fires), the return on favourites and underdogs
-- (each bout fought out 300 times with the Casino's dice, here a seeded generator), the R-Chips conserved (the
-- player's Pokédollars never touched), settle on a close. The window by buttons and by taps through whole bouts, wide and upright, its garbage in each
-- phase, its sounds and words. FIGHT_NUMBERS=1 prints what was measured.

return function(H)
  local T, Cs, s, K = H.T, H.Cs, H.s, H.K
  local Fi = Cs.fight
  T.check(type(Fi) == "table", "fight: the model is there (Cs.fight)")
  if type(Fi) ~= "table" then return end
  local F = Fi.F
  local floor, max, min = math.floor, math.max, math.min
  local SAY = os.getenv("FIGHT_NUMBERS")
  local function say(...) if SAY then print("  fight:", ...) end end

  -- the dice: a seeded generator of its own (the same run every time)
  local seed = 20261204
  local function dice(n)
    seed = seed * 48271 % 2147483647
    local r = seed / 2147483647
    if n then return min(n, floor(r * n) + 1) end
    return r
  end
  H.rng(dice)
  local function counts()
    local st = Cs.stats("fight")
    return st.plays, st.staked, st.won
  end

  -- ------- the roster
  local roster = Fi.roster()
  local okRoster, sorted = #roster >= 60, true
  for i, dex in ipairs(roster) do
    if not (F.STATS[dex] and Cs.pmd[tostring(dex)] and Cs.has(dex)) then okRoster = false end
    if i > 1 and roster[i - 1] >= dex then sorted = false end
    local rec = Cs.pmd[tostring(dex)]
    for _, anim in ipairs({ "Idle", "Walk", "Attack", "Hurt", "Sleep", "Charge", "Hop" }) do
      if not (rec and rec.anims[anim]) then okRoster = false end
    end
  end
  T.check(okRoster and sorted, "the roster: every fighter with stats, a sprite and its seven animations (" .. #roster .. ")")
  -- (a Red / Blue / Yellow casino, made by hand: only the first 151)
  do
    local make = loadfile("mods/woob_os/src/casino.lua")
    local ok, Cs1 = pcall(function()
      return make()(function(name)
        local got, m = pcall(require, name)
        return got and m or nil
      end, { maxDex = 151, pmd = Cs.pmd, load = function(path)
        local f = loadfile("mods/woob_os/" .. path)
        return f and f()
      end })
    end)
    T.check(ok and type(Cs1) == "table" and type(Cs1.fight) == "table", "a casino with maxDex 151 has its fights (" .. tostring(Cs1) .. ")")
    if ok and Cs1 and Cs1.fight then
      local want = 0
      for dex in pairs(F.STATS) do if dex <= 151 and Cs.pmd[tostring(dex)] then want = want + 1 end end
      local r1, all = Cs1.fight.roster(), true
      for _, dex in ipairs(r1) do if dex > 151 then all = false end end
      T.check(all and #r1 == want and want >= 30, "its roster is the first 151's fighters (" .. #r1 .. " of " .. want .. ")")
      Cs1.rng, Cs1.random = dice, function() return dice() end
      local card = Cs1.fight.card()
      local in151 = #card == 3
      for i = 1, 3 do
        if not card[i] or card[i].f[1].dex > 151 or card[i].f[2].dex > 151 then in151 = false end
      end
      T.check(in151, "its card is fought by them alone")
    end
  end

  -- ------- a fighter: the level 50 stats, the grade
  T.check(Fi.stat(90, 31, true) == 165 and Fi.stat(90, 0, true) == 150 and Fi.stat(130, 31) == 150 and Fi.stat(130, 0) == 135
    and Fi.stat(55, 15) == 67 and Fi.stat(20, 0, true) == 80, "the stats' formula at level 50 (no EVs, a neutral nature)")
  local champ = Fi.make(68, { 31, 31, 31, 31, 31, 31 })
  T.check(champ.hp == 165 and champ.atk == 150 and champ.def == 100 and champ.spa == 85 and champ.spd == 105 and champ.spe == 75
    and champ.t1 == 1 and champ.t2 == nil and champ.key == "68" and champ.name == Cs.nameOf(68) and champ.ivSum == 186
    and champ.grade == 5, "Machamp with perfect IVs: 165 / 150 / 100 / 85 / 105 / 75, five stars")
  local runt = Fi.make(129, { 0, 0, 0, 0, 0, 0 })
  T.check(runt.hp == 80 and runt.atk == 15 and runt.spe == 85 and runt.grade == 1, "Magikarp with none: 80 HP, 15 Attack, one star")
  local grades = true
  for sum = 1, 186 do if Fi.grade(sum) < Fi.grade(sum - 1) then grades = false end end
  T.check(grades and Fi.grade(0) == 1 and Fi.grade(93) == 3 and Fi.grade(186) == 5, "the IVs' grade: one to five stars by their sum")
  local rolled = true
  for _ = 1, 200 do
    local f = Fi.make(roster[dice(#roster)])
    for i = 1, 6 do if f.ivs[i] < 0 or f.ivs[i] > 31 or f.ivs[i] % 1 ~= 0 then rolled = false end end
  end
  T.check(rolled, "rolled IVs are 0..31")

  -- ------- the attack: the better type through the chart, the better side
  local function mk(dex) return Fi.make(dex, { 15, 15, 15, 15, 15, 15 }) end
  local function power(a, b, phys, stab, mult)
    local ratio = phys and a.atk / b.def or a.spa / b.spd
    return (22 * 60 * ratio / 50 + 2) * (stab and 1.5 or 1) * mult
  end
  local function near(a, b) return math.abs(a - b) < 1e-9 end
  local a, b = mk(68), mk(143)
  local ty, mult, stab, phys, pw = Fi.attack(a, b)
  T.check(ty == 1 and mult == 2 and stab and phys and near(pw, power(a, b, true, true, 2)), "Machamp on Snorlax: Fighting, super effective, same-type, physical")
  a, b = mk(25), mk(76)
  ty, mult, stab, phys, pw = Fi.attack(a, b)
  T.check(ty == 0 and mult == 0.5 and not stab and near(pw, power(a, b, phys, false, 0.5)), "Pikachu on Golem: Electric does nothing, so a plain Normal hit (not very effective, no bonus)")
  a, b = mk(143), mk(94)
  ty, mult, stab, phys, pw = Fi.attack(a, b)
  T.check(ty == nil and mult == 1 and not stab and near(pw, power(a, b, phys, false, 1)), "Snorlax on Gengar: Normal does nothing either, so a bare scrap")
  a, b = mk(94), mk(143)
  ty, mult, stab, phys = Fi.attack(a, b)
  T.check(ty == 3 and mult == 1 and stab and not phys, "Gengar on Snorlax: Poison (Ghost does nothing), special")
  a, b = mk(6), mk(3)
  ty, mult, stab = Fi.attack(a, b)
  T.check(mult == 2 and stab and (ty == 10 or ty == 2), "Charizard on Venusaur: super effective")
  a, b = mk(3), mk(6)
  ty, mult = Fi.attack(a, b)
  T.check(ty == 3 and mult == 1, "Venusaur on Charizard: Poison (Grass is a quarter)")
  a, b = mk(112), mk(130)
  ty, mult = Fi.attack(a, b)
  T.check(ty == 5 and mult == 2, "Rhydon on Gyarados: Rock (Ground can't reach it)")
  a, b = mk(65), mk(68)
  ty, mult, stab, phys = Fi.attack(a, b)
  T.check(ty == 14 and mult == 2 and not phys, "Alakazam on Machamp: Psychic, with its Sp. Atk")
  T.check(F.eff(13, 4) == 0 and F.eff(10, 12) == 2 and F.eff(11, 12) == 0.5 and F.against(12, 10, 2) == 0.25 and F.against(15, 16, 2) == 4,
    "the chart: nothing, double, half, a quarter, four times")
  -- (the type decides the bout: the same two with the chart for and against)
  local bout = Fi.match(mk(68), mk(143))
  T.check(bout.side[1].mult == 2 and bout.side[2].mult == 1 and bout.edge == 1 and bout.side[1].dmg / bout.side[2].dmg > 1.5
    and near(bout.side[1].dmg / bout.side[2].dmg, bout.side[1].power / bout.side[2].power),
    "a bout's hits keep the attacks' strengths (one scale for both)")

  -- ------- a matchup priced: the odds' bounds, the same matchup always alike
  local okOdds, okChance, okKind = true, true, true
  for _ = 1, 120 do
    local x, y = roster[dice(#roster)], roster[dice(#roster)]
    if x ~= y then
      local m = Fi.match(Fi.make(x), Fi.make(y), 200)
      for i = 1, 2 do
        local p, o = m.chance[i], m.odds[i]
        if o < 105 or o > 2500 or o % 1 ~= 0 then okOdds = false end
        if o ~= max(105, min(2500, floor(92 / p + 0.5))) then okOdds = false end
        if p <= 0 or p >= 1 then okChance = false end
      end
      if not near(m.chance[1] + m.chance[2], 1) then okChance = false end
      local top = max(m.chance[1], m.chance[2])
      if m.kind ~= (top < 0.62 and "close" or (top < 0.795 and "clear" or "david")) then okKind = false end
      if m.lop < 0 or m.lop > 1 or (m.fav ~= 1 and m.fav ~= 2) or m.ratio < 1 then okKind = false end
    end
  end
  T.check(okOdds, "the odds: 0.92 over the chance, to two decimals, never under ×1.05 or over ×25")
  T.check(okChance and okKind, "the chances add up to 1; a bout's kind by its favourite's")
  local m1 = Fi.match(Fi.make(59, { 1, 2, 3, 4, 5, 6 }), Fi.make(130, { 6, 5, 4, 3, 2, 1 }))
  local used = 0
  H.rng(function(n)
    used = used + 1
    return dice(n)
  end)
  local m2 = Fi.match(Fi.make(59, { 1, 2, 3, 4, 5, 6 }), Fi.make(130, { 6, 5, 4, 3, 2, 1 }))
  H.rng(dice)
  T.check(m1.chance[1] == m2.chance[1] and m1.odds[1] == m2.odds[1] and m1.odds[2] == m2.odds[2] and used == 0,
    "the same matchup is always priced alike, and pricing it uses none of the Casino's dice")
  T.check(Fi.pays(m1, 1, 100) == floor(100 * m1.odds[1] / 100) and Fi.pays(m1, 2, 30) == floor(30 * m1.odds[2] / 100),
    "a win pays the stake times the odds, rounded down")

  -- ------- the card: three bouts, one of each kind
  local kinds, inBand, offered, distinct, cards = { close = 0, clear = 0, david = 0 }, 0, true, true, 25
  local topOf = { close = 0, clear = 0, david = 0 }
  for _ = 1, cards do
    local card = Fi.card()
    T.check(#card == 3, "three bouts on the card")
    local seen = {}
    for i = 1, 3 do
      local bt = card[i]
      local top = max(bt.chance[1], bt.chance[2])
      local band = Fi.BAND[Fi.KINDS[i]]
      if bt.kind == Fi.KINDS[i] and top >= band[1] and top <= band[2] then inBand = inBand + 1 end
      kinds[bt.kind] = (kinds[bt.kind] or 0) + 1
      topOf[Fi.KINDS[i]] = topOf[Fi.KINDS[i]] + top
      if top > 0.95 or min(bt.chance[1], bt.chance[2]) < 0.05 then offered = false end
      for j = 1, 2 do
        if seen[bt.f[j].dex] then distinct = false end
        seen[bt.f[j].dex] = true
      end
    end
    for i = 1, 3 do Fi.deal(i) end
  end
  T.check(inBand >= cards * 3 - 3, ("the card: a close fight (50-60%%), a clear favourite (64-79%%), a long shot (80-93%%): %d of %d in their bands")
    :format(inBand, cards * 3))
  T.check(offered, "no bout with a side under 5%")
  T.check(distinct, "six different fighters on a card")
  say(("the card's favourites: close %.1f%%, clear %.1f%%, long shot %.1f%%"):format(topOf.close / cards * 100, topOf.clear / cards * 100, topOf.david / cards * 100))
  T.check(Fi.card() == Fi.card(), "the card stays as it is until a bout is fought")

  -- ------- the timeline: consistent, and how often each wildcard fires
  local fired, bouts, bad, times, atLimit = {}, 0, nil, {}, 0
  local dogWins, dogOut = 0, 0
  for _ = 1, 110 do
    local card = Fi.card()
    for i = 1, 3 do
      local bt = card[i]
      local winner, seconds, ev = Fi.simulate(bt, true)
      bouts = bouts + 1
      times[#times + 1] = seconds
      local hp1, hp2, last, outs = bt.f[1].hp, bt.f[2].hp, 0, 0
      local kindsHere = {}
      for n, e in ipairs(ev) do
        kindsHere[e.kind] = true
        if e.t < last or e.t > Fi.LIMIT then bad = bad or "time out of order" end
        last = e.t
        if e.hp1 > hp1 or e.hp2 > hp2 or e.hp1 < 0 or e.hp2 < 0 then bad = bad or "HP rose" end
        if e.kind == "hit" or e.kind == "counter" then
          local drop = e.who == 1 and hp2 - e.hp2 or hp1 - e.hp1
          local own = e.who == 1 and hp1 - e.hp1 or hp2 - e.hp2
          if drop ~= e.dmg or e.dmg < 1 or own ~= 0 then bad = bad or "a hit's damage isn't its HP" end
        elseif e.hp1 ~= hp1 or e.hp2 ~= hp2 then
          bad = bad or ("HP changed on " .. e.kind)
        end
        hp1, hp2 = e.hp1, e.hp2
        if (e.kind == "ko" or e.kind == "time") and n ~= #ev then bad = bad or "something after the end" end
        if (e.kind == "nap" or e.kind == "idle" or e.kind == "showoff") and e.who == bt.fav then outs = outs + 1 end
      end
      for k in pairs(kindsHere) do fired[k] = (fired[k] or 0) + 1 end
      local fin = ev[#ev]
      if fin.kind == "ko" then
        local left = fin.who == 1 and hp1 or hp2
        local other = fin.who == 1 and hp2 or hp1
        if left ~= 0 or other <= 0 or winner ~= 3 - fin.who then bad = bad or "a knockout without a loser at 0" end
      elseif fin.kind == "time" then
        atLimit = atLimit + 1
        local s1, s2 = hp1 / bt.f[1].hp, hp2 / bt.f[2].hp
        if fin.t ~= Fi.LIMIT or winner ~= 3 - fin.who or (s1 ~= s2 and winner ~= (s1 > s2 and 1 or 2)) then bad = bad or "the time limit's winner" end
      else
        bad = bad or "no end"
      end
      if seconds ~= fin.t then bad = bad or "the bout's length" end
      if winner ~= bt.fav then
        dogWins = dogWins + 1
        if outs > 0 then dogOut = dogOut + 1 end
      end
      Fi.deal(i)
    end
  end
  T.check(not bad, "the timelines hold together: in order, HP only falling by the hits' damage, one end, the winner its own (" .. tostring(bad) .. ")")
  table.sort(times)
  local function q(p) return times[max(1, floor(#times * p))] end
  T.check(q(0.5) >= 18 and q(0.5) <= 30 and q(0.05) >= 14 and q(0.95) <= 38 and atLimit <= bouts * 0.03,
    ("a bout lasts about 18 to 35 seconds (5%% %.1f, half %.1f, 95%% %.1f, longest %.1f; %d of %d to the limit)")
      :format(q(0.05), q(0.5), q(0.95), times[#times], atLimit, bouts))
  local line = {}
  for _, k in ipairs({ "nap", "idle", "showoff", "wind", "slip", "fright", "crowd", "miss", "counter", "splash", "wake" }) do
    line[#line + 1] = ("%s %d%%"):format(k, floor((fired[k] or 0) / bouts * 100 + 0.5))
  end
  say(("%d bouts, each wildcard in: %s"):format(bouts, table.concat(line, ", ")))
  say(("the numbers' underdog won %d; in %d of them the favourite had drifted off"):format(dogWins, dogOut))
  T.check((fired.nap or 0) > 0 and (fired.idle or 0) > 0 and (fired.showoff or 0) > 0 and (fired.wind or 0) > 0 and (fired.slip or 0) > 0
    and (fired.crowd or 0) > 0 and (fired.fright or 0) > 0 and (fired.miss or 0) > 0, "every wildcard fires (" .. table.concat(line, ", ") .. ")")
  local drift = ((fired.nap or 0) + (fired.idle or 0) + (fired.showoff or 0)) / bouts
  T.check(drift > 0.15 and drift < 1.2 and dogOut >= dogWins * 0.3, "a favourite drifts off often enough to matter, not in every bout")
  -- (the quirks: Magikarp splashes and flails, Wobbuffet hits back, Slaking loafs more than anyone)
  local function tally(dexA, dexB, n)
    local m = Fi.match(Fi.make(dexA), Fi.make(dexB), 300)
    local got = {}
    for _ = 1, n do
      local _, _, ev = Fi.simulate(m, true)
      for _, e in ipairs(ev) do
        local k = e.flail and "flail" or e.kind
        if e.who == 1 then got[k] = (got[k] or 0) + 1 end
      end
    end
    return got, m
  end
  local karp, karpBout = tally(129, 59, 60)
  T.check((karp.splash or 0) > (karp.hit or 0) * 1.5 and (karp.flail or 0) > 0, "Magikarp mostly splashes, and flails now and then")
  T.check(karpBout.chance[1] < 0.3 and karpBout.fav == 2, "and the odds know it's a long shot (" .. floor(karpBout.chance[1] * 100) .. "%)")
  local wob = tally(202, 68, 40)
  T.check((wob.counter or 0) > 40, "Wobbuffet hits back what it takes")
  local slak = tally(289, 241, 60)
  local taur = tally(128, 241, 60)
  T.check((slak.nap or 0) + (slak.idle or 0) + (slak.showoff or 0) > 3 * ((taur.nap or 0) + (taur.idle or 0) + (taur.showoff or 0)) + 20,
    "Slaking loafs far more than another would")

  -- ------- the return: every bout fought out 300 times with the Casino's dice
  local back = { fav = 0, dog = 0 }
  local byKind = { close = { 0, 0 }, clear = { 0, 0 }, david = { 0, 0 } }
  local nBouts, off = 0, 0
  for _ = 1, 50 do
    local card = Fi.card()
    for i = 1, 3 do
      local bt = card[i]
      local wins, n = 0, 300
      for _ = 1, n do
        if Fi.simulate(bt) == 1 then wins = wins + 1 end
      end
      local f = bt.chance[1] >= bt.chance[2] and 1 or 2
      local p = { wins / n, 1 - wins / n }
      back.fav = back.fav + p[f] * bt.odds[f] / 100
      back.dog = back.dog + p[3 - f] * bt.odds[3 - f] / 100
      byKind[Fi.KINDS[i]][1] = byKind[Fi.KINDS[i]][1] + p[f] * bt.odds[f] / 100
      byKind[Fi.KINDS[i]][2] = byKind[Fi.KINDS[i]][2] + p[3 - f] * bt.odds[3 - f] / 100
      off = off + math.abs(p[1] - bt.chance[1])
      nBouts = nBouts + 1
      Fi.deal(i)
    end
  end
  local favBack, dogBack = back.fav / nBouts, back.dog / nBouts
  T.check(favBack > 0.86 and favBack < 0.97, ("the return on favourites: %.1f%%"):format(favBack * 100))
  T.check(dogBack > 0.86 and dogBack < 0.97, ("the return on underdogs: %.1f%%"):format(dogBack * 100))
  T.check(off / nBouts < 0.035, ("the odds' chances are what happens (off by %.1f points a bout)"):format(off / nBouts * 100))
  say(("the return over %d bouts x 300: favourites %.1f%%, underdogs %.1f%%"):format(nBouts, favBack * 100, dogBack * 100))
  for _, k in ipairs(Fi.KINDS) do
    say(("  %s: its favourite %.1f%%, its underdog %.1f%%"):format(k, byKind[k][1] / 50 * 100, byKind[k][2] / 50 * 100))
    T.check(byKind[k][1] / 50 > 0.84 and byKind[k][1] / 50 < 0.99 and byKind[k][2] / 50 > 0.8 and byKind[k][2] / 50 < 1.02,
      ("the return on a %s bout: %.1f%% / %.1f%%"):format(k, byKind[k][1] / 50 * 100, byKind[k][2] / 50 * 100))
  end

  -- ------- the stake, in R-Chips
  H.chips(5000)
  local p0, st0, w0 = counts()
  T.check(Fi.result() == nil and Fi.collect(s) == nil, "nothing to collect before a bet")
  local r, why = Fi.bet(s, 1, 1, 0.5)
  T.check(r == nil and why == "stake" and H.chips() == 5000, "a stake under 1 chip is refused")
  r, why = Fi.bet(s, 1, 1, 6000)
  T.check(r == nil and why == "stake" and H.chips() == 5000, "a stake over 5,000 chips is refused")
  r, why = Fi.bet(s, 4, 1, 100)
  T.check(r == nil and why == "bout" and H.chips() == 5000, "a bout that isn't on the card is refused")
  r, why = Fi.bet(s, 1, 3, 100)
  T.check(r == nil and why == "bout" and H.chips() == 5000, "a side that isn't there is refused")
  H.chips(40)
  r, why = Fi.bet(s, 1, 1, 50)
  T.check(r == nil and why == "money" and H.chips() == 40 and Fi.result() == nil, "not enough chips: nothing taken, no bout")
  H.chips(5000)
  T.check(Fi.STAKES[1] == 1 and Fi.STAKES[#Fi.STAKES] == 5000 and Fi.MIN == 1 and Fi.MAX == 5000, "the stakes: 1 to 5,000 chips")
  for _, chip in ipairs(Cs.CHIPS) do
    local found = false
    for _, v in ipairs(Fi.STAKES) do found = found or v == chip end
    T.check(found, "the stakes have the chip " .. chip)
  end
  -- (a win and a loss, each counted once)
  local wonOnce, lostOnce = false, false
  for _ = 1, 200 do
    if wonOnce and lostOnce then break end
    local card = Fi.card()
    local was = card[2]
    local m0 = H.chips()
    local pp, ss, ww = counts()
    r, why = Fi.bet(s, 2, 1, 200)
    T.check(r ~= nil and H.chips() == m0 - 200 and Fi.result() == r, "a bet takes its stake and holds the bout (" .. tostring(why) .. ")")
    if not r then break end
    T.check(r.bout == was and r.side == 1 and r.stake == 200 and r.pays == floor(200 * was.odds[1] / 100)
      and r.won == (r.winner == 1) and #r.events > 4 and r.events[#r.events].t == r.seconds, "the result: its bout, its pick, what a win pays, its timeline")
    local again, busy = Fi.bet(s, 3, 1, 100)
    T.check(again == nil and busy == "busy" and H.chips() == m0 - 200, "no second bet while one is being fought")
    local pp1 = counts()
    T.check(pp1 == pp, "nothing counted until it's collected")
    local paid, tickets = Fi.collect(s)
    local pp2, ss2, ww2 = counts()
    if r.won then
      wonOnce = true
      T.check(paid == r.pays and H.chips() == m0 - 200 + r.pays, "a win pays the stake times the odds")
    else
      lostOnce = true
      T.check(paid == 0 and H.chips() == m0 - 200, "a loss pays nothing")
    end
    T.check(pp2 == pp + 1 and ss2 == ss + 200 and ww2 == ww + paid and tickets == Cs.ticketsFor(200, paid), "the round is counted once")
    T.check(Fi.result() == nil and Fi.collect(s) == nil and H.chips() == m0 - 200 + paid, "and can't be collected twice")
    T.check(Fi.card()[2] ~= was and Fi.card()[2] ~= nil, "a new bout takes its place on the card")
    H.chips(5000)
  end
  T.check(wonOnce and lostOnce, "a pick wins some and loses some")
  -- (a long shot's win gives Rocket Tickets)
  local long
  for _ = 1, 400 do
    local card = Fi.card()
    local bt = card[3]
    local side = bt.odds[1] >= bt.odds[2] and 1 or 2
    if bt.odds[side] >= 1000 then
      H.chips(5000)
      local res = Fi.bet(s, 3, side, 500)
      local before = Cs.tickets()
      local paid, tickets = Fi.collect(s)
      if res.won then
        long = paid == floor(500 * bt.odds[side] / 100) and tickets == 5 and Cs.tickets() == before + 5
        break
      end
    else
      Fi.deal(3)
    end
  end
  T.check(long == true, "a ×10 long shot coming in gives a Rocket Ticket per 100 chips staked")
  -- (settle: a window closed mid-bout neither loses a win nor dodges a loss)
  local settledWin, settledLoss = false, false
  for _ = 1, 200 do
    if settledWin and settledLoss then break end
    H.chips(5000)
    local res = Fi.bet(s, 1, 2, 100)
    local pp = counts()
    Fi.settle(s)
    local pp2 = counts()
    if res.won then
      settledWin = settledWin or (H.chips() == 4900 + res.pays and pp2 == pp + 1)
    else
      settledLoss = settledLoss or (H.chips() == 4900 and pp2 == pp + 1)
    end
    T.check(Fi.result() == nil, "settled: nothing held")
  end
  T.check(settledWin and settledLoss, "settle pays a win that was decided and keeps a lost stake")
  -- (the game saving mid-bout, Cs.settleAll: a win paid and counted now, the bout still to be shown; the knockout
  -- then tells the same and pays nothing again)
  local bankedWin = false
  for _ = 1, 200 do
    H.chips(5000)
    local res = Fi.bet(s, 1, 2, 100)
    if res and res.won then
      local pp, tk = counts(), Cs.tickets()
      local written = { money = s.money }
      local banked = Cs.settleAll(s, written)
      local now = H.chips()
      local paid, tickets = Fi.collect(s)
      bankedWin = banked == res.pays and now == 4900 + res.pays and written.money == s.money and counts() == pp + 1
        and paid == res.pays and tickets == Cs.ticketsFor(100, res.pays) and H.chips() == now and Cs.tickets() == tk + tickets
      break
    elseif res then
      Fi.collect(s)
    end
  end
  T.check(bankedWin, "the game saving mid-bout: the win paid and counted then, its collect telling the same without paying twice")
  T.check(Cs.settleAll(s) == 0, "(nothing held: nothing settled)")

  -- (a win always pays more than the stake: ×1.05 .. ×1.09 on 10 chips would round down to the 10 itself, and
  -- a single chip pays more back only from ×2)
  do
    local bt = Fi.card()[1]
    local o1, o2 = bt.odds[1], bt.odds[2]
    local everyWin, leastOk = true, true
    for o = 105, 2500 do
      bt.odds[1] = o
      local least, step = Fi.least(bt, 1)
      if Fi.STAKES[step] ~= least or Fi.pays(bt, 1, least) <= least
        or (step > 1 and Fi.pays(bt, 1, Fi.STAKES[step - 1]) > Fi.STAKES[step - 1]) then leastOk = false end
      for _, stake in ipairs(Fi.STAKES) do
        if stake >= least and Fi.pays(bt, 1, stake) <= stake then everyWin = false end
      end
    end
    local leastAt = true
    for _, row in ipairs({ { 105, 20 }, { 109, 20 }, { 110, 10 }, { 119, 10 }, { 120, 5 }, { 149, 5 }, { 150, 2 },
                           { 199, 2 }, { 200, 1 }, { 2500, 1 } }) do
      bt.odds[1] = row[1]
      if Fi.least(bt, 1) ~= row[2] then leastAt = false end
    end
    bt.odds[1] = 105
    T.check(leastOk and leastAt, "the least stake a win pays more than: 20 chips at ×1.05 .. ×1.09, 10 from ×1.10, 5 from ×1.20, 2 from ×1.50, 1 from ×2")
    T.check(everyWin, "from it up every stake's win gains at least a chip, at every price from ×1.05 to ×25")
    H.chips(5000)
    r, why = Fi.bet(s, 1, 1, 10)
    T.check(r == nil and why == "stake" and H.chips() == 5000 and Fi.result() == nil, "10 chips on a ×1.05 favourite is refused: a win would only hand it back")
    r, why = Fi.bet(s, 1, 1, 19)
    T.check(r == nil and why == "stake" and H.chips() == 5000, "(so is 19 there: 19.95 rounds down to the 19)")
    bt.odds[1] = 109
    r = Fi.bet(s, 1, 1, 20)
    T.check(r ~= nil and r.pays == 21 and H.chips() == 4980, "20 chips at ×1.09 is taken: a win pays 21")
    Fi.collect(s)
    bt.odds[1], bt.odds[2] = o1, o2
  end
  -- (the chips conserved over many rounds: they move by exactly what was paid less what was staked; the
  -- player's Pokédollars not at all. A stake under the pick's least is raised to it, so every round is fought)
  H.chips(50000)
  s.money = 12345
  local staked, paidAll, rounds = 0, 0, 0
  for i = 1, 150 do
    local stake = Fi.STAKES[dice(5)]
    local slot, side = dice(3), dice(2)
    stake = max(stake, (Fi.least(Fi.card()[slot], side)))
    local m0 = H.chips()
    local res = Fi.bet(s, slot, side, stake)
    if res then
      rounds = rounds + 1
      staked = staked + stake
      local paid = (i % 2 == 0) and Fi.collect(s) or Fi.settle(s)
      paidAll = paidAll + paid
      if H.chips() ~= m0 - stake + paid then off = -1 end
    end
  end
  T.check(off >= 0 and H.chips() == 50000 - staked + paidAll and rounds == 150, "the chips conserved over 150 rounds (" .. rounds .. ")")
  T.check(s.money == 12345, "the table never touches the player's Pokédollars")
  s.money = 50000
  local p9, st9, w9 = counts()
  T.check(p9 > p0 and st9 > st0 and w9 >= w0, "the fights' counts are kept (Cs.stats)")

  -- ------- the window
  H.chips(5000)
  local PICK, DOWN, UP, BET, SKIP, AGAIN = 100, 201, 202, 203, 204, 205
  local W, sub = H.open("fight")
  T.check(sub ~= nil and sub.look ~= nil, "the window opens with its stage")
  local st = sub.state
  H.draw(W, false, 40)
  T.check(st.mode == "card" and H.hasHit(PICK + 1) and H.hasHit(PICK + 6) and H.hasHit(DOWN) and H.hasHit(UP) and H.hasHit(BET),
    "the card: a hit on every fighter, the stake's arrows and Bet & Fight")
  H.draw(W, true, 20)
  T.check(H.hasHit(PICK + 1) and H.hasHit(PICK + 6) and H.hasHit(DOWN) and H.hasHit(UP) and H.hasHit(BET), "upright too")
  for _, size in ipairs({ { 258, 94 }, { 198, 94 }, { 158, 196 }, { 114, 126 } }) do
    H.drawIn(W, size[1] + 6, size[2] + 14, 5)
    T.check(H.hasHit(BET) and H.hasHit(PICK + 6), ("the card draws in a %d x %d body"):format(size[1], size[2]))
  end
  -- by buttons: the pad through the bouts and the sides, then the stake
  T.check(st.bout == 1 and st.side == 1 and st.focus == "bout", "it starts on the first bout's first fighter")
  H.go(W, "right")
  T.check(st.side == 2, "Right: the other fighter")
  H.go(W, "down")
  H.go(W, "down")
  T.check(st.bout == 3 and st.focus == "bout", "Down: the next bouts")
  H.go(W, "down")
  T.check(st.focus == "stake" and st.bout == 3, "Down again: the stake")
  local stake0 = st.stake
  H.go(W, "right")
  T.check(st.stake == stake0 + 1, "Right on the stake: more")
  H.go(W, "left")
  H.go(W, "left")
  T.check(st.stake == stake0 - 1, "Left: less")
  H.press(W, "r")
  T.check(st.stake == stake0, "R: more (a shortcut)")
  H.press(W, "l")
  H.press(W, "r")
  H.go(W, "up")
  T.check(st.focus == "bout" and st.bout == 3, "Up: back to the bouts")
  H.go(W, "up")
  H.go(W, "left")
  T.check(st.bout == 2 and st.side == 1, "the pad picks a bout and a side")
  -- (a pick at ×1.05: the stake never under the least a win there pays more than)
  do
    local bt = Fi.card()[st.bout]
    local o, was = bt.odds[st.side], st.stake
    bt.odds[st.side] = 105
    st.stake = 1
    H.draw(W, false, 2)
    T.check(Fi.STAKES[st.stake] == 20, "a pick at ×1.05: the stake shown is 20 chips at least (a 10-chip win would only hand it back)")
    st.focus = "stake"
    H.go(W, "left")
    H.draw(W, false, 1)
    T.check(Fi.STAKES[st.stake] == 20, "(the stake's Left never takes it under)")
    bt.odds[st.side] = o
    st.stake, st.focus = was, "bout"
    H.draw(W, false, 1)
  end
  -- (B at the card: the lobby's)
  H.press(W, "b")
  T.check(W.state.sub == nil, "B on the card: back to the lobby")
  W, sub = H.open("fight")
  st = sub.state
  H.draw(W, false, 10)
  T.check(sub.input(H.input({ "b" }), H.NONE) == false, "the window leaves the card's B to the host")
  -- a whole bout by buttons
  st.bout, st.side = 2, 1
  local m0, cash0 = H.chips(), s.money
  local stakeNow = Fi.STAKES[st.stake]
  T.check(sub.live() == false, "the card: no bout on (the head's bulbs idle)")
  T.check(stakeNow == 100, "the stake starts at 100 chips (₽1,000's worth, as it did)")
  H.press(W, "a")
  T.check(st.mode == "fight" and H.chips() == m0 - stakeNow and Fi.result() ~= nil and s.money == cash0,
    "A: the stake is taken in chips (the Pokédollars untouched) and the bout begins")
  T.check(sub.live() == true, "a bout is on: the window says so (W.live)")
  local res = st.res
  -- (every event a line, made when the bet was placed -- but an exchange quicker than a line can be read is one
  -- line: the later hits, misses and counters in it have none, and no two exchange lines come under 1.8 s apart)
  local texts, quick, folded, last = true, true, 0, nil
  for _, e in ipairs(res.events) do
    if type(e.pre) ~= "number" or e.pre > e.t then texts = false end
    local exch = (e.kind == "hit" and not e.crit and not e.flail) or e.kind == "miss" or e.kind == "counter"
    if e.text == nil then
      if not exch then texts = false end
      folded = folded + 1
    elseif type(e.text) ~= "string" or e.text == "" then
      texts = false
    elseif exch then
      if last and last.exch and e.t - last.t < 1.8 then quick = false end
    end
    if e.text then last = e end
  end
  T.check(texts, "every event has its line, made when the bet was placed (only a quick exchange's later blows fold)")
  T.check(quick, ("the commentary: no two exchange lines under 1.8 s apart (%d blows folded into the line before)"):format(folded))
  T.check(sub.input(H.input({ "b" }), H.NONE) == true and st.mode == "fight" and W.state.sub ~= nil, "B during a fight does nothing")
  H.draw(W, false, 30)
  T.check(H.hasHit(SKIP), "a tap anywhere skips")
  local frames = 30
  while st.mode == "fight" and frames < 60 * 50 do
    H.draw(W, frames % 240 < 120, 1)
    frames = frames + 1
  end
  T.check(st.mode == "over" and math.abs(frames / 60 - res.seconds) < 0.3, ("the bout plays in real time (%.1f s shown, %.1f s fought)"):format(frames / 60, res.seconds))
  T.check(Fi.result() == nil and H.chips() == m0 - stakeNow + (res.won and res.pays or 0) and st.won == res.won and st.paid == (res.won and res.pays or 0)
    and s.money == cash0,
    "the knockout collects: a win paid, a loss not")
  H.pass(1.5, W)
  T.check(H.hasHit(AGAIN), "afterwards a tap goes on")
  H.pass(3.5, W)
  H.press(W, "a")
  T.check(st.mode == "card" and st.res == nil and sub.live() == false, "A: back to the card")
  H.draw(W, false, 30)
  -- a whole bout by taps, skipped
  W.tap(PICK + 4)
  T.check(st.bout == 2 and st.side == 2, "a tap on a fighter picks it")
  W.tap(PICK + 5)
  T.check(st.bout == 3 and st.side == 1, "another")
  local before = st.stake
  W.tap(UP)
  T.check(st.stake == before + 1, "the stake's arrow: more")
  W.tap(DOWN)
  W.tap(DOWN)
  T.check(st.stake == before - 1, "less")
  m0 = H.chips()
  stakeNow = Fi.STAKES[st.stake]
  W.tap(BET)
  T.check(st.mode == "fight" and H.chips() == m0 - stakeNow, "a tap on Bet & Fight: the bout begins")
  res = st.res
  H.pass(1.5, W, true)
  W.tap(SKIP)
  T.check(st.mode == "fight" and st.ft >= res.seconds - 0.5, "a tap skips to the last blow")
  H.pass(0.6, W, true)
  T.check(st.mode == "over" and H.chips() == m0 - stakeNow + (res.won and res.pays or 0), "and the bout ends as it was fought")
  H.pass(2, W, true)
  T.check(H.hasHit(AGAIN), "upright: a tap goes on")
  W.tap(AGAIN)
  T.check(st.mode == "card", "back to the card by a tap")
  -- (skipping by A; the stake never more than the wallet)
  H.chips(35)
  H.draw(W, false, 5)
  st.stake = 9
  H.draw(W, false, 2)
  T.check(Fi.STAKES[st.stake] == 20, "the stake is never more than the chips held (35: 20)")
  H.press(W, "a")
  T.check(st.mode == "fight" and H.chips() == 15, "a small bet")
  H.pass(1, W)
  H.press(W, "a")
  H.pass(0.7, W)
  T.check(st.mode == "over", "A skips")
  H.press(W, "a")
  T.check(st.mode == "over", "a press meant to skip doesn't dismiss the result before it shows")
  H.pass(1.5, W)
  H.press(W, "b")
  T.check(st.mode == "card" and W.state.sub ~= nil, "B afterwards: the card (not the lobby)")
  H.chips(0)
  H.draw(W, false, 5)
  T.check(not H.hasHit(BET), "with no chips for the smallest stake the button is off")
  H.press(W, "a")
  T.check(st.mode == "card" and H.chips() == 0 and st.toast ~= nil, "and A says so")
  -- (chips enough for some stakes, but not the least a win on the pick pays more than: off too)
  do
    local bt = Fi.card()[st.bout]
    local o = bt.odds[st.side]
    bt.odds[st.side] = 105
    H.chips(15)
    st.toast = nil
    H.draw(W, false, 2)
    T.check(not H.hasHit(BET), "15 chips on a ×1.05 pick (its least is 20): the button is off")
    H.press(W, "a")
    T.check(st.mode == "card" and H.chips() == 15 and st.toast ~= nil, "and A says so")
    bt.odds[st.side] = o
  end
  -- a window closed mid-bout settles
  H.chips(5000)
  W, sub = H.open("fight")
  st = sub.state
  H.draw(W, false, 5)
  local closedWin, closedLoss = false, false
  for _ = 1, 60 do
    if closedWin and closedLoss then break end
    H.chips(5000)
    if st.mode ~= "card" then break end
    H.press(W, "a")
    local held = Fi.result()
    H.pass(0.5, W)
    W.close()
    if held and held.won then closedWin = closedWin or H.chips() == 5000 - held.stake + held.pays
    elseif held then closedLoss = closedLoss or H.chips() == 5000 - held.stake end
    T.check(Fi.result() == nil, "closed: nothing held")
    W, sub = H.open("fight")
    st = sub.state
    H.draw(W, false, 2)
  end
  T.check(closedWin and closedLoss, "closing the window mid-bout pays a win and keeps a loss")

  -- ------- garbage, in each phase
  -- (the lowest of up to four H.garbageOf readings, done at the first quiet one: this far into a long run
  -- LuaJIT's trace cache fills and is flushed, and the traces made again land on the heap for a while. With
  -- the JIT off every reading is the harness's own 0.07 KB)
  local function garbage(n, fn)
    local best = math.huge
    for _ = 1, 4 do
      best = min(best, H.garbageOf(n, fn))
      if best < 0.15 then break end
    end
    return best
  end
  H.chips(5000)
  H.draw(W, false, 200)
  local kb = garbage(120, function() H.draw(W, false) end)
  T.check(kb < 0.3, ("the card's draw: %.2f KB a frame"):format(kb))
  H.draw(W, true, 100)
  kb = garbage(120, function() H.draw(W, true) end)
  T.check(kb < 0.3, ("the card's draw, upright: %.2f KB a frame"):format(kb))
  -- (a bout long enough to be measured while it's fought: 150 frames to warm, up to sixteen readings of 30)
  local function longBout()
    for _ = 1, 60 do
      H.chips(5000)
      H.press(W, "a")
      if st.mode == "fight" and st.res.seconds > 12 then return true end
      H.pass(0.2, W)
      H.press(W, "a")
      H.pass(2, W)
      H.press(W, "a")
      H.draw(W, false, 2)
    end
    return false
  end
  -- (the engine's own sound play is left out of it: headless it makes a table a sound)
  local realSe = H.env.se
  H.env.se = function() end
  T.check(longBout() and st.mode == "fight", "a bout to measure")
  H.draw(W, false, 150)
  kb = garbage(30, function() H.draw(W, false) end)
  T.check(st.mode == "fight", "still fighting while measured")
  T.check(kb < 0.3, ("the fight's draw: %.2f KB a frame"):format(kb))
  H.press(W, "a")
  H.pass(4.5, W, true)
  T.check(st.mode == "over", "over")
  kb = garbage(120, function() H.draw(W, true) end)
  T.check(kb < 0.3, ("afterwards, upright: %.2f KB a frame"):format(kb))
  H.press(W, "a")
  -- (a fight upright)
  H.draw(W, true, 3)
  T.check(longBout() and st.mode == "fight", "another")
  H.draw(W, true, 150)
  kb = garbage(30, function() H.draw(W, true) end)
  T.check(st.mode == "fight" and kb < 0.3, ("the fight's draw, upright: %.2f KB a frame"):format(kb))
  H.env.se = realSe
  W.close()
  T.check(Fi.result() == nil, "closed at the end: settled")

  -- ------- sounds and words
  local missing, named = H.sounds("fight")
  T.check(named >= 15 and #missing == 0, "every sound the window plays is queued as it opens (missing: " .. table.concat(missing, ", ") .. ")")
  missing, named = H.words({ "src/apps/casino_fight.lua", "src/casino/fight.lua" }, { "fight", "hint", "reason" })
  T.check(named >= 40 and #missing == 0, "the window's words are in English (missing: " .. table.concat(missing, ", ") .. ")")
  local types = true
  for dex in pairs(F.STATS) do
    local row = F.STATS[dex]
    if not H.en["type." .. row[7]] or (row[8] and not H.en["type." .. row[8]]) then types = false end
  end
  T.check(types, "every fighter's type has its word")
  H.rng(nil)
end
