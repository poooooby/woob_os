-- The Dojo's checks (run by tests/casino_test.lua: luajit mods/woob_os/tests/casino_test.lua <game> dojo).
-- The model (src/dojo.lua): a pack's points and price, a stat to 252, Gen 3's 510 in all, the R-Chips taken and in the
-- Ledger, refused without them / for an Egg / a full stat, the stats made again with the HP missing kept, Reset; the
-- Game Boy games' Stat Exp on the same scale (a model made with gen 2 over a stand-in Pokémon). The window
-- (src/apps/casino_dojo.lua): the Vault's way in (its plate, SELECT) and B back, the party with L / R and a tap, a stat
-- with up / down, a pack with left / right, A trains (the set's punches land, the bag swings), Reset twice, Hitmonchan's
-- lines, every shape, the garbage, its sounds and words.
return function(H)
  local T, s, Cs, X, en = H.T, H.s, H.Cs, H.X, H.en
  local Dj = H.env.dojo
  T.check(Dj ~= nil and H.env.casinoGames.dojo ~= nil, "the Dojo is made (model and window)")
  if not (Dj and H.env.casinoGames.dojo) then return end
  local Party = require("src.core.game3.party")
  local Bx = X._test.bx

  -- ------- the model
  s.party = {}
  Party.giveMon(s, 25, 30)
  Party.giveMon(s, 4, 20)
  local mon = s.party[1]
  mon.evs = { hp = 0, atk = 0, def = 0, spa = 0, spd = 0, spe = 0 }
  require("src.core.game3.pokemon").applyStats(mon, s)
  T.eq(#Dj.STATS, 6, "Gen 3: six stats")
  T.eq(Dj.TOTAL, 510, "Gen 3: 510 in all")
  local n, cost = Dj.quote(mon, 2, 10)
  T.check(n == 10 and cost == 500, "a pack of 10: 500 R-Chips")
  n, cost = Dj.quote(mon, 2, "max")
  T.check(n == 252 and cost == 252 * 50, "MAX: to 252, 50 R-Chips a point")
  H.chips(100000)
  local atk0 = mon.attack
  mon.hp = mon.maxHp - 5
  local ok, got, paid = Dj.train(s, mon, 2, 50)
  T.check(ok and got == 50 and paid == 2500 and mon.evs.atk == 50 and H.chips() == 97500, "+50 Attack: the EVs, 2,500 R-Chips")
  T.check(mon.attack > atk0, "the stats made again: Attack rose (" .. tostring(atk0) .. " -> " .. tostring(mon.attack) .. ")")
  local e = H.ledger()[1]
  T.check(e and e.kind == "dojo" and e.game == "train" and e.chips == -2500 and e.n == 50 and type(e.name) == "string",
    "in the Ledger: the Dojo, the points, the name")
  -- (HP: the missing kept)
  local hp0 = mon.maxHp
  ok = Dj.train(s, mon, 1, "max")
  T.check(ok and mon.evs.hp == 252 and mon.maxHp > hp0 and mon.maxHp - mon.hp == 5, "HP trained: the 5 missing stay missing")
  T.check(not select(1, Dj.train(s, mon, 1, 10)) and select(2, Dj.train(s, mon, 1, 10)) == "full", "a full stat: refused")
  T.eq(Dj.quote(mon, 1, 10), 0, "a full stat: no pack")
  ok = Dj.train(s, mon, 6, "max")
  T.check(ok and mon.evs.spe == 208, "MAX near 510: what's left (208)")
  T.eq(Dj.total(mon), 50 + 252 + 208, "510 in all, reached")
  local ok2, why = Dj.train(s, mon, 3, 10)
  T.check(not ok2 and why == "capped", "past 510: refused as capped")
  -- (no chips)
  mon = s.party[2]
  mon.evs = { hp = 0, atk = 0, def = 0, spa = 0, spd = 0, spe = 0 }
  H.chips(499)
  ok2, why = Dj.train(s, mon, 4, 10)
  T.check(not ok2 and why == "chips" and mon.evs.spa == 0 and H.chips() == 499, "short of chips: nothing trained, nothing taken")
  -- (reset)
  ok2, why = Dj.reset(s, mon)
  T.check(not ok2 and why == "empty", "reset with no training: refused")
  T.eq(Dj.resetCost(mon), nil, "nothing to reset: no price")
  mon = s.party[1]
  H.chips(2499)
  T.check(not Dj.reset(s, mon) and Dj.total(mon) == 510, "reset short of chips: refused")
  H.chips(3000)
  local max0 = mon.maxHp
  mon.hp = mon.maxHp
  ok = Dj.reset(s, mon)
  T.check(ok and Dj.total(mon) == 0 and H.chips() == 500 and mon.maxHp < max0 and mon.hp == mon.maxHp,
    "reset: every stat to 0, 2,500 R-Chips, a full Pokémon stays full")
  e = H.ledger()[1]
  T.check(e and e.kind == "dojo" and e.game == "reset" and e.chips == -2500, "reset: in the Ledger")
  -- (an Egg; someone gone)
  local egg = s.party[2]
  local isEgg0 = egg.isEgg
  egg.isEgg = true
  if Bx.forget then Bx.forget(egg) end
  H.chips(5000)
  ok2, why = Dj.train(s, egg, 1, 10)
  T.check(not ok2 and why == "egg", "an Egg: refused")
  egg.isEgg = isEgg0
  if Bx.forget then Bx.forget(egg) end
  ok2, why = Dj.train(s, { evs = {} }, 1, 10)
  T.check(not ok2 and why == "gone", "a Pokémon not in the party: refused")

  -- ------- the Game Boy games' scale (a model of its own over a stand-in party)
  do
    local fake = { statExp = { hp = 0, attack = 100, defense = 0, speed = 0, special = 0 }, stats = { hp = 50 }, hp = 40 }
    local made = 0
    local gbx = { party = function() return { fake } end, info = function() return { name = "GB", egg = false } end }
    local Dg = dofile("mods/woob_os/src/dojo.lua")({ casino = Cs, gen = 2, bx = gbx,
      refresh = function(m) made = made + 1; m.stats.hp = 50 + math.floor(math.sqrt(m.statExp.hp) / 4) end })
    T.eq(#Dg.STATS, 5, "Game Boy: five stats")
    T.eq(Dg.TOTAL, nil, "Game Boy: no total")
    T.eq(Dg.points(fake, 2), 10, "Game Boy: 100 Stat Exp is 10 points")
    H.chips(100000)
    T.check(Dg.train(s, fake, 2, 10) and fake.statExp.attack == 400 and Dg.points(fake, 2) == 20, "+10: 20 points, 400 Stat Exp")
    T.check(Dg.train(s, fake, 1, "max") and fake.statExp.hp == 252 * 252 and made == 2, "MAX: 252 points, the stats made again")
    T.check(fake.stats.hp - fake.hp == 10, "the HP missing kept")
    for i = 3, 5 do Dg.train(s, fake, i, "max") end
    T.eq(Dg.total(fake), 252 * 4 + 20, "no total on the Game Boy games: every stat to 252")
    T.check(Dg.reset(s, fake) and Dg.total(fake) == 0 and fake.statExp.attack == 0, "reset: all to 0")
  end

  -- ------- the window
  s.party = {}
  Party.giveMon(s, 25, 30)
  Party.giveMon(s, 4, 20)
  Party.giveMon(s, 7, 18)
  for _, m in ipairs(s.party) do m.evs = { hp = 0, atk = 0, def = 0, spa = 0, spd = 0, spe = 0 } end
  H.chips(50000)
  -- (the way in: the Vault's SELECT, B back to it)
  local W, sub = H.open("prizes")
  H.draw(W, false, 2)
  T.check(H.hasHit(5902), "the Vault: the Dojo's plate")
  T.check(H.press(W, "select") and W.state.id == "dojo" and W.state.back == "prizes", "the Vault's SELECT: the Dojo")
  H.draw(W, false, 2)
  H.press(W, "b")
  T.check(W.state.id == "prizes", "B: back to the Vault")
  W.tap(5902)
  T.check(W.state.id == "dojo", "the Vault's plate: the Dojo")
  W.close()
  W, sub = H.open("dojo")
  T.check(sub ~= nil and sub.state ~= nil, "the Dojo opens")
  if not sub then return end
  local st = sub.state
  local host = sub._test.host
  H.draw(W, false, 30)
  T.check(host and host.text ~= "", "Hitmonchan's hello")
  for i = 1, 3 do T.check(H.hasHit(6000 + i), "a tap on Pokémon " .. i) end
  for i = 1, 6 do T.check(H.hasHit(6100 + i), "a tap on stat " .. i) end
  for k = 1, 3 do T.check(H.hasHit(6200 + k), "a tap on pack " .. k) end
  T.check(H.hasHit(6300) and H.hasHit(6301) and H.hasHit(6250), "Reset's, Hitmonchan's and the Train button's taps")
  T.eq(st.mon, 1, "the first Pokémon chosen")
  H.press(W, "r")
  T.eq(st.mon, 2, "R: the next Pokémon")
  T.check(host.text:find(sub._test.party[2].name, 1, true) ~= nil, "Hitmonchan names it")
  H.press(W, "l")
  T.eq(st.mon, 1, "L: back")
  st.row = 1
  H.go(W, "down")
  T.eq(st.row, 2, "down: the next stat")
  H.go(W, "right")
  T.eq(st.pack, 2, "right: the +50 pack")
  local mon1 = s.party[1]
  local chips0 = H.chips()
  H.press(W, "a")
  T.check(mon1.evs.atk == 50 and H.chips() == chips0 - 2500, "A: +50 Attack, 2,500 R-Chips")
  T.check(st.showHits == 5, "a set of five punches")
  H.draw(W, false, 1)
  local ang0 = math.abs(sub._test.mv.ang)
  H.draw(W, false, 60)
  T.eq(st.showDone, 5, "every punch landed")
  T.check(sub._test.mv.ang ~= 0 or ang0 ~= 0, "the bag swung")
  -- (MAX on HP by taps: the row, the pack -- chosen only -- then the button)
  W.tap(6101)
  W.tap(6203)
  T.check(st.row == 1 and st.pack == 3 and mon1.evs.hp == 0, "a tap on HP, on MAX: chosen, nothing trained yet")
  W.tap(6250)
  T.eq(mon1.evs.hp, 252, "the Train button: HP to 252")
  H.draw(W, false, 90)
  -- (short of chips: refused, its plate)
  H.chips(10)
  st.row = 3
  st.pack = 1
  H.press(W, "a")
  T.check(mon1.evs.def == 0 and st.noteTone == "no", "no chips: refused, a red plate")
  -- (Reset: twice)
  H.chips(5000)
  st.row = #Dj.STATS + 1
  H.press(W, "a")
  T.check(Dj.total(mon1) > 0 and H.chips() == 5000, "Reset: the first A only asks")
  H.press(W, "a")
  T.check(Dj.total(mon1) == 0 and H.chips() == 2500, "Reset: the second A resets")
  -- (by touch: the row chosen, the button twice)
  mon1.evs.atk = 20
  H.chips(5000)
  st.row = 1
  W.tap(6300)
  T.eq(st.row, #Dj.STATS + 1, "a tap on Reset's row: chosen")
  W.tap(6250)
  T.check(Dj.total(mon1) == 20, "the button once: only asks")
  W.tap(6250)
  T.check(Dj.total(mon1) == 0 and H.chips() == 2500, "the button again: reset")
  H.draw(W, false, 90)
  W.tap(6301)
  T.check(host.anim == "Hop" and host.text ~= "", "a tap on Hitmonchan: a hop, a line")
  -- (every shape)
  local shapes = { { 260, 130 }, { 300, 150 }, { 115, 138 }, { 160, 260 }, { 200, 108 }, { 150, 120 } }
  for _, sh in ipairs(shapes) do
    local okD, err = pcall(H.drawIn, W, sh[1], sh[2], 20)
    T.check(okD, ("drawn at %d x %d (%s)"):format(sh[1], sh[2], tostring(err)))
  end
  -- (the garbage, while a set plays)
  H.drawIn(W, 260, 130, 120)
  local kb = H.garbageOf(100, function() H.drawIn(W, 260, 130) end, 8)
  T.check(kb < 0.5, ("the Dojo's draw: %.2f KB a frame"):format(kb))
  st.row, st.pack = 4, 1
  H.press(W, "a")
  kb = H.garbageOf(20, function() H.drawIn(W, 260, 130) end, 8)
  T.check(kb < 0.5, ("the Dojo's draw during a set: %.2f KB a frame"):format(kb))
  kb = H.garbageOf(100, function() H.drawIn(W, 115, 138) end, 8)
  T.check(kb < 0.5, ("the Dojo's draw upright: %.2f KB a frame"):format(kb))
  W.close()
  -- (its sounds and words)
  local missing, named = H.sounds("dojo")
  T.check(named >= 4 and #missing == 0, "the Dojo's sounds are queued on open (missing: " .. table.concat(missing, ", ") .. ")")
  local miss, count = H.words({ "src/apps/casino_dojo.lua", "src/dojo.lua" }, { "dojo", "hint", "dex", "casino" })
  T.check(count >= 10 and #miss == 0, "the Dojo's words are in English (missing: " .. table.concat(miss, ", ") .. ")")
  local lines = { "hello", "pick", "train", "big", "max", "full", "capped", "empty", "poor", "egg", "resetAsk", "reset",
                  "poke", "idle" }
  local noLine = {}
  for _, ev in ipairs(lines) do
    if not en["host.dojo." .. ev .. ".1"] then noLine[#noLine + 1] = ev end
  end
  T.check(#noLine == 0 and en["host.name.hitmonchan"] ~= nil, "Hitmonchan's lines (missing: " .. table.concat(noLine, ", ") .. ")")
  for _, k in ipairs({ "ledger.tag.dojo", "ledger.dojo.train", "ledger.dojo.reset", "reason.dojo.chips" }) do
    T.check(en[k] ~= nil, k .. " is in English")
  end
end
