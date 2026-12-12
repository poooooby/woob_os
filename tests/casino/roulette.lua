-- Roulette's checks (run by tests/casino_test.lua: luajit mods/woob_os/tests/casino_test.lua firered roulette).
-- The model's rules exactly (the wheel, the 49 spots, what each pays, each spot's return over the 37
-- pockets: 36/37), the limits, a spin's money (taken at the spin, held, paid once, settled when a window
-- closes mid-spin), the tickets, a long seeded run through spin / collect; then the window by buttons and
-- by taps through whole rounds, the pad reaching everything, every body size, the garbage in each phase,
-- its sounds and words. CASINO_NOTES=1 prints what was measured (the run's return, the garbage).
return function(H)
  local T, Cs, K, s = H.T, H.Cs, H.K, H.s
  local Ro = Cs.roulette
  T.check(type(Ro) == "table", "roulette: the model is there")
  if type(Ro) ~= "table" then return end
  local floor = math.floor
  local function note(fmt, ...) if os.getenv("CASINO_NOTES") then print(("  roulette: " .. fmt):format(...)) end end

  -- ------- the wheel and the spots
  local seen, distinct = {}, 0
  for i = 1, #Ro.WHEEL do
    local n = Ro.WHEEL[i]
    if n >= 0 and n <= 36 and not seen[n] then seen[n], distinct = true, distinct + 1 end
  end
  T.check(#Ro.WHEEL == 37 and distinct == 37 and Ro.WHEEL[1] == 0 and Ro.WHEEL[2] == 32 and Ro.WHEEL[37] == 26
    and Ro.wheelIndex(0) == 1 and Ro.wheelIndex(26) == 37 and Ro.wheelIndex(17) == 9, "roulette: 37 pockets in the wheel's order")
  local reds, blacks = 0, 0
  for n = 1, 36 do
    if Ro.colorOf(n) == "red" then reds = reds + 1 elseif Ro.colorOf(n) == "black" then blacks = blacks + 1 end
  end
  T.check(reds == 18 and blacks == 18 and Ro.colorOf(0) == "green" and Ro.colorOf(1) == "red" and Ro.colorOf(2) == "black"
    and Ro.colorOf(36) == "red" and Ro.colorOf(35) == "black" and Ro.colorOf(19) == "red" and Ro.colorOf(10) == "black",
    "roulette: 18 red, 18 black, a green zero")
  -- (the wheel never has two of a colour side by side but across the zero)
  local alternate = true
  for i = 2, 36 do if Ro.colorOf(Ro.WHEEL[i]) == Ro.colorOf(Ro.WHEEL[i + 1]) then alternate = false end end
  T.check(alternate, "roulette: red and black alternate round the wheel")

  local COUNT = { number = 1, red = 18, black = 18, odd = 18, even = 18, low = 18, high = 18, dozen = 12, column = 12 }
  local PAYS = { number = 35, red = 1, black = 1, odd = 1, even = 1, low = 1, high = 1, dozen = 2, column = 2 }
  local okSpots, zeroOutside = #Ro.SPOTS == 49, false
  for id, sp in ipairs(Ro.SPOTS) do
    if sp.id ~= id or sp.count ~= COUNT[sp.kind] or sp.pays ~= PAYS[sp.kind] then okSpots = false end
    if sp.kind ~= "number" and sp.covers[0] then zeroOutside = true end
  end
  T.check(okSpots, "roulette: 49 spots, each covering and paying what its kind does")
  T.check(not zeroOutside, "roulette: zero is in no outside bet")
  T.check(Ro.SPOTS[1].n == 0 and Ro.SPOTS[37].n == 36 and Ro.SPOTS[Ro.NUMBER + 17 + 1].covers[17]
    and Ro.wins(Ro.RED_SPOT, 1) and not Ro.wins(Ro.RED_SPOT, 2) and Ro.wins(Ro.BLACK, 2) and Ro.wins(Ro.ODD, 35)
    and Ro.wins(Ro.EVEN, 36) and not Ro.wins(Ro.EVEN, 0) and Ro.wins(Ro.LOW, 18) and not Ro.wins(Ro.LOW, 19)
    and Ro.wins(Ro.HIGH, 19) and Ro.wins(Ro.DOZEN + 1, 12) and Ro.wins(Ro.DOZEN + 2, 13) and Ro.wins(Ro.DOZEN + 3, 36)
    and Ro.wins(Ro.COLUMN + 1, 34) and Ro.wins(Ro.COLUMN + 2, 17) and Ro.wins(Ro.COLUMN + 3, 3) and not Ro.wins(Ro.COLUMN + 3, 34),
    "roulette: the spots cover the right numbers")
  -- the dozens and the columns each split 1..36 in three
  local split = true
  for n = 1, 36 do
    local d, c = 0, 0
    for k = 1, 3 do
      if Ro.wins(Ro.DOZEN + k, n) then d = d + 1 end
      if Ro.wins(Ro.COLUMN + k, n) then c = c + 1 end
    end
    if d ~= 1 or c ~= 1 then split = false end
  end
  T.check(split, "roulette: every number is in one dozen and one column")

  -- ------- what a spot pays, and its return: exactly 36/37
  T.eq(Ro.payout({ [Ro.NUMBER + 17 + 1] = 100 }, 17), 3600, "roulette: a number pays 35 to 1")
  T.eq(Ro.payout({ [Ro.NUMBER + 17 + 1] = 100 }, 18), 0, "roulette: a number that didn't come up pays nothing")
  T.eq(Ro.payout({ [Ro.RED_SPOT] = 100 }, 1), 200, "roulette: red pays 1 to 1")
  T.eq(Ro.payout({ [Ro.DOZEN + 2] = 100 }, 13), 300, "roulette: a dozen pays 2 to 1")
  T.eq(Ro.payout({ [Ro.COLUMN + 1] = 100 }, 34), 300, "roulette: a column pays 2 to 1")
  T.eq(Ro.payout({ [Ro.NUMBER + 1] = 100, [Ro.RED_SPOT] = 500, [Ro.EVEN] = 500, [Ro.LOW] = 500, [Ro.DOZEN + 1] = 500, [Ro.COLUMN + 1] = 500 }, 0),
    3600, "roulette: zero pays only itself")
  T.eq(Ro.payout({ [Ro.NUMBER + 17 + 1] = 200, [Ro.BLACK] = 1000, [Ro.DOZEN + 2] = 300, [Ro.COLUMN + 2] = 300, [Ro.RED_SPOT] = 400 }, 17),
    7200 + 2000 + 900 + 900, "roulette: several spots, each paid by itself")
  T.eq(Ro.total({ [1] = 100, [38] = 500, [49] = 1000 }), 1600, "roulette: the table's total")
  local exact, one = true, {}
  for id = 1, 49 do
    one[id] = 100
    local back = 0
    for n = 0, 36 do back = back + Ro.payout(one, n) end
    one[id] = nil
    if back ~= 3600 then exact = false end   -- (3,700 staked over the 37 pockets)
  end
  T.check(exact, "roulette: every spot returns exactly 36/37 (97.30%) over the 37 pockets")

  -- ------- the limits
  s.money = 999999
  local bets = {}
  T.check(Ro.canBet(s, bets, Ro.RED_SPOT, 50000), "roulette: 50,000 on a spot is allowed")
  bets[Ro.RED_SPOT] = 50000
  local ok, why = Ro.canBet(s, bets, Ro.RED_SPOT, 100)
  T.check(not ok and why == "spot", "roulette: no more than 50,000 on one spot")
  bets[Ro.BLACK], bets[Ro.ODD], bets[Ro.EVEN] = 50000, 50000, 49900
  T.check(Ro.canBet(s, bets, Ro.EVEN, 100), "roulette: 200,000 on the table is allowed")
  ok, why = Ro.canBet(s, bets, Ro.LOW, 500)
  T.check(not ok and why == "table", "roulette: no more than 200,000 on the table")
  s.money = 1000
  bets = { [Ro.RED_SPOT] = 900 }
  T.check(Ro.canBet(s, bets, Ro.BLACK, 100), "roulette: the whole wallet may be staked")
  ok, why = Ro.canBet(s, bets, Ro.BLACK, 500)
  T.check(not ok and why == "money", "roulette: never more than the wallet")
  ok, why = Ro.canBet(s, bets, Ro.BLACK, 0)
  T.check(not ok and why == "amount", "roulette: a chip is a whole amount")
  ok, why = Ro.canBet(s, bets, 50, 100)
  T.check(not ok and why == "amount", "roulette: only the table's spots take chips")

  -- ------- a spin's money
  Ro.settle(s)
  s.money = 50000
  ok, why = Ro.spin(s, {})
  T.check(not ok and why == "empty" and s.money == 50000, "roulette: no spin on an empty table, nothing taken")
  ok, why = Ro.spin(s, { [Ro.RED_SPOT] = 50100 })
  T.check(not ok and why == "spot" and s.money == 50000, "roulette: a spot past its most is refused")
  ok, why = Ro.spin(s, { [Ro.RED_SPOT] = 30000, [Ro.BLACK] = 30000 })
  T.check(not ok and why == "money" and s.money == 50000, "roulette: a table past the wallet is refused")
  s.money = 999999
  ok, why = Ro.spin(s, { [38] = 50000, [39] = 50000, [40] = 50000, [41] = 50000, [42] = 100 })
  T.check(not ok and why == "table" and s.money == 999999, "roulette: a table past its most is refused")
  ok, why = Ro.spin(s, { [38] = 150.5 })
  T.check(not ok and why == "amount", "roulette: a bet that isn't whole is refused")
  s.money = 50000
  local plays0, hist0 = Cs.stats("roulette").plays, #Ro.history
  H.rng({ 18 })   -- (the pocket is Cs.rng(37) - 1: 17)
  local round
  bets = { [Ro.NUMBER + 17 + 1] = 500, [Ro.RED_SPOT] = 1000, [Ro.DOZEN + 2] = 500 }
  ok, round = Ro.spin(s, bets)
  T.check(ok and round.n == 17 and round.color == "black" and round.index == 9 and round.staked == 2000 and round.paid == 18000 + 1500,
    "roulette: a spin draws the pocket and works out the win")
  T.eq(s.money, 48000, "roulette: the whole stake is taken when the wheel spins")
  T.check(Ro.pending() == round and #Ro.history == hist0, "roulette: the win is held, the number not yet in the history")
  ok, why = Ro.spin(s, bets)
  T.check(not ok and why == "busy" and s.money == 48000, "roulette: no second spin while one is held")
  local paid, tickets = Ro.collect(s)
  T.check(paid == 19500 and tickets == 0 and s.money == 67500, "roulette: the win is paid when collected")
  local p2, t2 = Ro.collect(s)
  T.check(p2 == 0 and t2 == 0 and s.money == 67500 and Ro.pending() == nil, "roulette: and only once")
  T.check(Ro.result.n == 17 and Ro.result.staked == 2000 and Ro.result.paid == 19500 and Ro.history[1] == 17
    and #Ro.history == math.min(12, hist0 + 1), "roulette: the result and the history are kept")
  T.eq(Cs.stats("roulette").plays, plays0 + 1, "roulette: one round counted")
  -- zero: every outside bet lost
  s.money = 50000
  H.rng({ 1 })
  ok, round = Ro.spin(s, { [Ro.RED_SPOT] = 1000, [Ro.BLACK] = 1000, [Ro.ODD] = 1000, [Ro.EVEN] = 1000, [Ro.LOW] = 1000,
    [Ro.HIGH] = 1000, [Ro.DOZEN + 1] = 1000, [Ro.COLUMN + 3] = 1000 })
  T.check(ok and round.n == 0 and round.color == "green" and round.paid == 0, "roulette: zero loses every outside bet")
  Ro.collect(s)
  T.eq(s.money, 42000, "roulette: a lost stake stays lost")
  -- a long shot: Rocket Tickets
  s.money = 50000
  local held = Cs.tickets()
  H.rng({ 24 })
  Ro.spin(s, { [Ro.NUMBER + 23 + 1] = 1000 })
  T.eq(Cs.tickets(), held, "roulette: no tickets before the ball has landed")
  paid, tickets = Ro.collect(s)
  T.check(paid == 36000 and tickets == 2 and Cs.tickets() == held + 2 and s.money == 85000 and Ro.result.tickets == 2,
    "roulette: a number hit on 1,000 wins Rocket Tickets (" .. tostring(tickets) .. ")")
  H.rng({ 24 })
  Ro.spin(s, { [Ro.NUMBER + 23 + 1] = 500 })
  paid, tickets = Ro.collect(s)
  T.check(paid == 18000 and tickets == 0, "roulette: none under 1,000")
  -- settle: what a window closing mid-spin calls
  s.money = 10000
  H.rng({ 2 })
  Ro.spin(s, { [Ro.RED_SPOT] = 4000 })
  Ro.settle(s)
  T.check(s.money == 14000 and Ro.pending() == nil, "roulette: settle pays a win that was decided")
  H.rng({ 3 })
  Ro.spin(s, { [Ro.RED_SPOT] = 4000 })
  Ro.settle(s)
  T.check(s.money == 10000 and Ro.pending() == nil, "roulette: settle doesn't give a lost stake back")
  -- the game saving mid-spin (Cs.settleAll): the win paid and counted now, the ball still running; the landing
  -- then tells the same and pays nothing again
  s.money = 10000
  local plays1 = Cs.stats("roulette").plays
  H.rng({ 24 })
  Ro.spin(s, { [Ro.NUMBER + 23 + 1] = 1000 })
  local tickets1 = Cs.tickets()
  local written = { money = s.money }
  local banked = Cs.settleAll(s, written)
  T.check(banked == 36000 and s.money == 45000 and written.money == 45000 and Ro.pending() ~= nil
    and Cs.stats("roulette").plays == plays1 + 1 and Cs.tickets() == tickets1 + 2,
    "roulette: the game saving mid-spin: the win paid and counted now (the save's wallet too), the spin still held to show")
  paid, tickets = Ro.collect(s)
  T.check(paid == 36000 and tickets == 2 and s.money == 45000 and Ro.pending() == nil and Ro.result.paid == 36000
    and Ro.history[1] == 23 and Cs.stats("roulette").plays == plays1 + 1 and Cs.tickets() == tickets1 + 2,
    "roulette: the ball lands: the same win told, nothing paid or counted twice")
  T.check(Cs.settleAll(s, written) == 0 and s.money == 45000, "roulette: (nothing left to settle)")
  -- the history: the last twelve, the newest first
  for i = 1, 14 do
    H.rng({ i + 1 })
    Ro.spin(s, { [Ro.BLACK] = 100 })
    Ro.collect(s)
  end
  T.check(#Ro.history == 12 and Ro.history[1] == 14 and Ro.history[2] == 13 and Ro.history[12] == 3, "roulette: the last twelve numbers, the newest first")

  -- ------- a long run through spin / collect (a seeded generator of our own): the money adds up, the return
  -- is near 36/37
  local seed = 20261204
  local function lcg(n)
    seed = (seed * 1103515245 + 12345) % 2147483648
    local r = floor(seed / 65536) % 32768
    if n then return r % n + 1 end
    return r / 32768
  end
  H.rng(lcg)
  local staked, back, conserved, counts = 0, 0, true, {}
  local table1 = {}
  local SPINS = 60000
  for _ = 1, SPINS do
    for id = 1, 49 do table1[id] = 0 end
    for _ = 1, 3 do
      local id = lcg(49)
      table1[id] = table1[id] + lcg(5) * 100
    end
    s.money = 500000
    local okS, r = Ro.spin(s, table1)
    local mid = s.money
    local got = Ro.collect(s)
    if not okS or mid ~= 500000 - r.staked or s.money ~= mid + got or got ~= Ro.payout(table1, r.n) then conserved = false end
    staked, back = staked + r.staked, back + got
    counts[r.n] = (counts[r.n] or 0) + 1
  end
  H.rng(nil)
  T.check(conserved, "roulette: over " .. SPINS .. " spins the stake goes out and the win comes in, nothing else")
  local rtp = back / staked
  note("%d spins returned %.3f%% (staked %d, back %d)", SPINS, rtp * 100, staked, back)
  T.check(rtp > 0.93 and rtp < 1.015, ("roulette: the run returned %.2f%% (36/37 is 97.30%%)"):format(rtp * 100))
  local low, high = math.huge, 0
  for n = 0, 36 do
    low, high = math.min(low, counts[n] or 0), math.max(high, counts[n] or 0)
  end
  T.check(low > SPINS / 37 * 0.85 and high < SPINS / 37 * 1.15, "roulette: every pocket comes up (" .. low .. " to " .. high .. " times)")

  -- ------- the window
  local HIT, CHIP, UNDO, CLEAR, SPIN, SKIP, DISMISS = 100, 149, 157, 158, 159, 190, 191
  local function spot(n) return HIT + Ro.NUMBER + n + 1 end
  local realSe = H.env.se
  s.money = 50000
  local W, sub = H.open("roulette")
  T.check(sub ~= nil and sub.look == H.env.ck.STAGE.roulette and W.state.id == "roulette", "roulette: its window opens in the Casino")
  if not sub then return end
  local st = sub.state
  T.check(sub.HIT.item == HIT and sub.HIT.chip == CHIP and sub.HIT.undo == UNDO and sub.HIT.clear == CLEAR and sub.HIT.spin == SPIN
    and sub.HIT.skip == SKIP and sub.HIT.dismiss == DISMISS, "roulette: its hit args")
  H.draw(W, false, 30)
  local all = true
  for id = 1, 49 do if not H.hasHit(HIT + id) then all = false end end
  for i = 1, 7 do if not H.hasHit(CHIP + i) then all = false end end
  T.check(all, "roulette: a hit for every spot and every chip")
  T.check(not H.hasHit(SPIN) and not H.hasHit(UNDO) and not H.hasHit(CLEAR), "roulette: Spin, Undo and Clear are off on an empty table")

  -- by buttons: a chip on red, a chosen chip, START
  T.eq(st.cursor, Ro.RED_SPOT, "roulette: the pad starts on red")
  T.check(type(sub.live) == "function" and sub.live() == false, "roulette: not live while betting")
  H.press(W, "a")
  T.check(st.bets[Ro.RED_SPOT] == 100 and st.total == 100 and s.money == 50000, "roulette: A puts a chip on the spot (nothing taken yet)")
  H.draw(W, false, 2)
  T.check(H.hasHit(SPIN) and H.hasHit(UNDO) and H.hasHit(CLEAR), "roulette: Spin, Undo and Clear with a chip down")
  H.go(W, "up")
  T.eq(st.cursor, Ro.DOZEN + 2, "roulette: up from red, the second dozen")
  H.go(W, "up")
  local n = st.cursor - 1
  T.check(st.cursor <= 37 and n % 3 == 1 and n >= 13 and n <= 24, "roulette: up again, a number of that dozen's bottom row (" .. n .. ")")
  H.go(W, "up") H.go(W, "up")
  T.check(st.cursor - 1 == n + 2, "roulette: up the three rows")
  for _ = 1, 14 do H.go(W, "left") end
  T.eq(st.cursor, Ro.NUMBER + 1, "roulette: left to the zero at the end")
  H.go(W, "right")
  T.eq(st.cursor, Ro.NUMBER + 2 + 1, "roulette: right from zero, the middle row")
  for _ = 1, 14 do H.go(W, "right") end
  T.eq(st.cursor, Ro.COLUMN + 2, "roulette: right to the columns' end")
  for _ = 1, 4 do H.go(W, "down") end
  T.check(st.cursor > 49 and st.cursor <= 56, "roulette: down from the table, the chips (" .. st.cursor .. ")")
  local tile = st.cursor - 49
  H.press(W, "a")
  T.eq(st.chip, tile, "roulette: A on a chip's tile chooses its value")
  H.go(W, "down")
  T.eq(st.cursor, 59, "roulette: down again, Spin")
  H.go(W, "left")
  T.eq(st.cursor, 58, "roulette: left of it, Clear")
  H.go(W, "left")
  T.eq(st.cursor, 57, "roulette: and Undo")
  H.press(W, "r")
  T.eq(st.chip, math.min(7, tile + 1), "roulette: R the next chip up")
  for _ = 1, 7 do H.press(W, "l") end
  T.eq(st.chip, 1, "roulette: L down to the smallest")
  -- (the pad reaches everything: from each thing, the four ways; all 59 found from red)
  local reach, queue = { [Ro.RED_SPOT] = true }, { Ro.RED_SPOT }
  local qi = 1
  H.env.se = function() end
  while queue[qi] do
    for _, dir in ipairs({ "left", "right", "up", "down" }) do
      st.cursor = queue[qi]
      sub.input(H.input(), H.nav(dir))
      if not reach[st.cursor] then
        reach[st.cursor] = true
        queue[#queue + 1] = st.cursor
      end
    end
    qi = qi + 1
  end
  H.env.se = realSe
  T.eq(#queue, 59, "roulette: the pad reaches every spot, chip and button")
  -- and back the way it came, for every pair side by side in the number grid
  local back2 = true
  for n1 = 1, 33 do
    st.cursor = Ro.NUMBER + n1 + 1
    sub.input(H.input(), H.nav("right"))
    if st.cursor ~= Ro.NUMBER + n1 + 3 + 1 then back2 = false end
    sub.input(H.input(), H.nav("left"))
    if st.cursor ~= Ro.NUMBER + n1 + 1 then back2 = false end
  end
  T.check(back2, "roulette: right and left along a row of numbers go one column")

  -- B: a chip back off the spot; nothing on it: not ours (the Casino goes back to the lobby)
  st.cursor = Ro.RED_SPOT
  T.check(sub.input(H.input({ "b" }), H.NONE) == true and st.bets[Ro.RED_SPOT] == 0 and st.total == 0, "roulette: B takes the chip back off the spot")
  T.check(sub.input(H.input({ "b" }), H.NONE) == false, "roulette: B with nothing to take back isn't used")
  st.cursor = 59
  T.check(sub.input(H.input({ "b" }), H.NONE) == false, "roulette: nor on a button")
  -- START on an empty table: refused
  H.press(W, "start")
  T.check(st.phase == "bet" and st.toastOn and s.money == 50000, "roulette: START on an empty table says so")

  -- a whole round by buttons: 500 on 17 and 100 on black, 17 comes up
  st.cursor, st.chip = Ro.NUMBER + 17 + 1, 4
  H.press(W, "a")
  st.cursor, st.chip = Ro.BLACK, 3
  H.press(W, "a")
  H.rng({ 18 })
  H.press(W, "start")
  T.check(st.phase == "spin" and s.money == 49400 and st.n == 17, "roulette: START spins; the stake is taken")
  T.check(sub.live() == true, "roulette: the sign's bulbs race while the ball runs (live)")
  H.draw(W, false, 30)
  T.check(H.hasHit(SKIP) and not H.hasHit(spot(5)) and not H.hasHit(CHIP + 1), "roulette: while the ball runs only a skip")
  T.check(sub.input(H.input({ "b" }), H.NONE) == true and st.phase == "spin", "roulette: B mid-spin stays at the table")
  H.press(W, "select")
  T.eq(st.total, 600, "roulette: SELECT mid-spin clears nothing")
  H.pass(2, W)
  T.check(st.phase == "spin" and s.money == 49400 and Ro.history[1] ~= 17, "roulette: the ball still runs after two seconds")
  H.pass(3, W)
  T.check(st.phase == "bet" and s.money == 49400 + 18000 + 200 and st.shown == 17 and st.lit == 17 and Ro.history[1] == 17,
    "roulette: the ball lands in about 4.6 seconds; the win is paid, the number shown")
  T.check(st.tone == "win" and st.paid == 18200, "roulette: the result's banner is a win's")
  T.check(st.total == 600 and st.bets[Ro.BLACK] == 100, "roulette: the bets stay on the table")
  -- the same again: one press; A skips the ball's run
  H.rng({ 2 })
  local before = s.money
  H.press(W, "start")
  T.check(st.phase == "spin" and s.money == before - 600, "roulette: START again spins the same bets")
  H.draw(W, false, 20)
  H.press(W, "a")
  H.pass(0.6, W)
  T.check(st.phase == "bet" and st.shown == 1 and s.money == before - 600 and st.tone == "lose" and st.paid == 0,
    "roulette: A skips the ball's run; a lost stake stays lost")
  H.pass(3, W)
  -- SELECT clears
  H.press(W, "select")
  T.check(st.total == 0 and st.bets[Ro.BLACK] == 0 and st.lit == nil, "roulette: SELECT clears the table")

  -- by taps alone: a chip's value, chips on spots, Undo, Clear, Spin, a tap to skip
  H.draw(W, false, 2)
  W.tap(CHIP + 5)
  T.eq(st.chip, 5, "roulette: a tap on a chip's tile chooses it")
  W.tap(spot(7)) W.tap(spot(7)) W.tap(HIT + Ro.DOZEN + 1)
  T.check(st.bets[Ro.NUMBER + 7 + 1] == 2000 and st.bets[Ro.DOZEN + 1] == 1000 and st.total == 3000 and st.cursor == Ro.DOZEN + 1,
    "roulette: a tap on a spot puts a chip on it")
  W.tap(UNDO)
  T.check(st.bets[Ro.DOZEN + 1] == 0 and st.total == 2000, "roulette: Undo takes the last chip back")
  W.tap(UNDO)
  T.check(st.bets[Ro.NUMBER + 7 + 1] == 1000 and st.total == 1000, "roulette: and the one before")
  W.tap(CLEAR)
  T.check(st.total == 0 and st.undoN == 0, "roulette: Clear takes them all")
  W.tap(CHIP + 4) W.tap(HIT + Ro.RED_SPOT) W.tap(HIT + Ro.ODD)
  before = s.money
  H.rng({ 4 })   -- (3: red, odd)
  W.tap(SPIN)
  T.check(st.phase == "spin" and s.money == before - 1000, "roulette: a tap on Spin spins")
  W.tap(spot(9))
  T.eq(st.total, 1000, "roulette: no chips go down while the ball runs")
  H.draw(W, false, 10)
  W.tap(SKIP)
  H.pass(0.6, W)
  T.check(st.phase == "bet" and st.shown == 3 and s.money == before + 1000, "roulette: a tap skips the ball's run; both spots paid")
  -- (a chip put down while the banner still shows: the banner goes, the chip is down)
  W.tap(spot(9))
  T.check(st.bets[Ro.NUMBER + 9 + 1] == 500 and st.resultAt < 0 and st.lit == nil, "roulette: the next chip puts the result away")
  W.tap(CLEAR)

  -- the limits, as the window keeps them
  s.money = 300000
  W.tap(CHIP + 7)
  for _ = 1, 6 do W.tap(spot(20)) end
  T.check(st.bets[Ro.NUMBER + 20 + 1] == 50000 and st.toastOn, "roulette: the window stops a spot at 50,000")
  for _, id in ipairs({ Ro.RED_SPOT, Ro.BLACK, Ro.ODD }) do
    for _ = 1, 5 do W.tap(HIT + id) end
  end
  T.eq(st.total, 200000, "roulette: 200,000 on the table")
  W.tap(HIT + Ro.EVEN)
  T.check(st.total == 200000 and st.bets[Ro.EVEN] == 0, "roulette: and no more")
  W.tap(CLEAR)
  s.money = 250
  W.tap(CHIP + 3)
  W.tap(spot(1)) W.tap(spot(1)) W.tap(spot(1))
  T.check(st.total == 200 and st.bets[Ro.NUMBER + 1 + 1] == 200, "roulette: never more chips than the wallet holds")

  -- bets the wallet can't cover after a spin: dimmed, then cleared
  H.rng({ 1 })
  H.press(W, "start")
  H.pass(5, W)
  T.check(st.phase == "bet" and s.money == 50 and st.stale and st.total == 200, "roulette: bets the wallet can't cover stay, dimmed")
  H.draw(W, false, 2)
  T.check(not H.hasHit(SPIN), "roulette: Spin is off for them")
  H.pass(3, W)
  T.check(not st.stale and st.total == 0 and st.toastOn, "roulette: then they clear")

  -- closing mid-spin: the round is settled (a win paid, a loss kept)
  s.money = 50000
  W.tap(CHIP + 5) W.tap(spot(30))
  H.rng({ 31 })
  W.tap(SPIN)
  H.draw(W, false, 30)
  T.check(st.phase == "spin" and s.money == 49000, "roulette: (a spin under way)")
  W.tap(9100)
  T.check(W.state.sub == nil and s.money == 49000 + 36000 and Ro.pending() == nil and Ro.history[1] == 30,
    "roulette: leaving mid-spin pays the win that was decided")
  W, sub = H.open("roulette")
  st = sub.state
  H.draw(W, false, 5)
  W.tap(CHIP + 5) W.tap(spot(30))
  H.rng({ 2 })
  H.press(W, "start")
  H.draw(W, false, 30)
  W.close()
  T.check(s.money == 49000 + 36000 - 1000 and Ro.pending() == nil and Ro.history[1] == 1, "roulette: closing mid-spin keeps the loss")

  -- ------- every body: wide, 4:3, upright, small; nothing outside it, no two spots over each other
  local SIZES = { { 264, 108, "wide" }, { 204, 108, "4:3" }, { 164, 210, "upright" }, { 120, 140, "small" } }
  for _, size in ipairs(SIZES) do
    s.money = 50000
    W, sub = H.open("roulette")
    st = sub.state
    local bw, bh, name = size[1], size[2], size[3]
    H.drawIn(W, bw, bh, 20)
    T.eq(st.small, name == "small", "roulette (" .. name .. "): the little wheel only in the small body")
    local rects, inside, big = {}, true, true
    for i = 1, #K.hits do
      local h = K.hits[i]
      if h.kind == "win" and h.arg > HIT and h.arg <= HIT + 59 then
        rects[h.arg - HIT] = h
        if h[1] < K.X(0) - 0.5 or h[2] < K.Y(0) - 0.5 or h[1] + h[3] > K.X(bw) + 0.5 or h[2] + h[4] > K.Y(bh) + 0.5 then inside = false end
        if h[3] < 7.5 * K.sc or h[4] < 9 * K.sc then big = false end
      end
    end
    local found = 0
    for id = 1, 56 do if rects[id] then found = found + 1 end end
    T.check(found == 56 and inside, "roulette (" .. name .. "): every spot and chip on the screen, inside the body")
    T.check(big, "roulette (" .. name .. "): each big enough for a finger")
    local apart = true
    for a = 1, 56 do
      for b = a + 1, 56 do
        local p, q = rects[a], rects[b]
        if p and q and p[1] < q[1] + q[3] - 0.5 and q[1] < p[1] + p[3] - 0.5 and p[2] < q[2] + q[4] - 0.5 and q[2] < p[2] + p[4] - 0.5 then
          apart = false
        end
      end
    end
    T.check(apart, "roulette (" .. name .. "): no two of them over each other")
    -- a round in this body, by taps: chips, the spin drawn all the way, the result, the next bet
    W.tap(CHIP + 4) W.tap(spot(11)) W.tap(HIT + Ro.BLACK) W.tap(HIT + Ro.COLUMN + 2)
    H.drawIn(W, bw, bh, 20)
    H.rng({ 12 })
    W.tap(SPIN)
    H.drawIn(W, bw, bh, 150)
    T.check(st.phase == "spin" and H.hasHit(SKIP), "roulette (" .. name .. "): the ball runs")
    H.drawIn(W, bw, bh, 150)
    T.check(st.phase == "bet" and st.shown == 11 and s.money == 50000 - 1500 + 18000 + 1000 + 1500, "roulette (" .. name .. "): it lands and pays")
    H.drawIn(W, bw, bh, 30)
    if name == "small" then
      T.check(H.hasHit(DISMISS), "roulette (small): the wheel has the body while the result shows; a tap puts it away")
      W.tap(DISMISS)
      H.drawIn(W, bw, bh, 40)
      T.check(not H.hasHit(DISMISS) and H.hasHit(spot(5)), "roulette (small): the table is back")
    end
    H.drawIn(W, bw, bh, 200)
    T.check(H.hasHit(SPIN) and st.total == 1500, "roulette (" .. name .. "): ready for the same again")
    W.close()
  end
  -- (small, by buttons: START the same again straight from the result; any other button puts it away)
  s.money = 50000
  W, sub = H.open("roulette")
  st = sub.state
  H.drawIn(W, 120, 140, 10)
  H.press(W, "a")
  H.rng({ 2 })
  H.press(W, "start")
  H.drawIn(W, 120, 140, 290)
  T.check(st.phase == "bet" and st.shown == 1 and st.resultAt > 0, "roulette (small): a result showing")
  H.press(W, "a")
  T.check(st.resultAt < 0 and st.total == 100, "roulette (small): A puts the result away (no chip goes down unseen)")
  H.rng({ 3 })
  H.press(W, "start")
  H.drawIn(W, 120, 140, 290)
  H.rng({ 2 })
  H.press(W, "start")
  T.check(st.phase == "spin", "roulette (small): START from the result spins the same again")
  W.close()

  -- ------- garbage: betting, the ball running, the result, after it; wide and small
  H.env.se = function() end   -- (the engine's sound isn't the draw's)
  for _, size in ipairs({ { 260, 130, "wide" }, { 115, 138, "small" }, { 164, 210, "upright" } }) do
    s.money = 500000
    W, sub = H.open("roulette")
    st = sub.state
    local bw, bh, name = size[1], size[2], size[3]
    local function frame() H.drawIn(W, bw, bh) end
    H.drawIn(W, bw, bh, 10)
    W.tap(CHIP + 5) W.tap(spot(17)) W.tap(spot(0)) W.tap(HIT + Ro.RED_SPOT) W.tap(HIT + Ro.DOZEN + 2) W.tap(HIT + Ro.COLUMN + 1)
    W.tap(CHIP + 7) W.tap(HIT + Ro.BLACK) W.tap(spot(36))
    -- (a first round warms everything: the fonts, the traces)
    H.rng({ 18 })
    W.tap(SPIN)
    H.drawIn(W, bw, bh, 480)
    H.drawIn(W, bw, bh, 200)
    local kb = H.garbageOf(100, frame)
    note("%s, betting: %.3f KB a frame", name, kb)
    T.check(kb < 0.3, ("roulette (%s): betting, %.2f KB a frame"):format(name, kb))
    H.rng({ 18 })
    W.tap(SPIN)
    H.drawIn(W, bw, bh, 40)
    kb = H.garbageOf(50, frame)
    T.check(st.phase == "spin", "roulette (" .. name .. "): (measured while the ball ran)")
    note("%s, the ball running: %.3f KB a frame", name, kb)
    T.check(kb < 0.3, ("roulette (%s): the ball running, %.2f KB a frame"):format(name, kb))
    H.drawIn(W, bw, bh, 50)
    T.check(st.phase == "bet" and H.now() - st.resultAt < H.env.ck.RESULT_T, "roulette (" .. name .. "): (the result showing)")
    kb = H.garbageOf(25, frame)
    note("%s, the result: %.3f KB a frame", name, kb)
    T.check(kb < 0.3, ("roulette (%s): the result, %.2f KB a frame"):format(name, kb))
    H.drawIn(W, bw, bh, 120)
    kb = H.garbageOf(60, frame)
    note("%s, after it: %.3f KB a frame", name, kb)
    T.check(kb < 0.3, ("roulette (%s): after it, %.2f KB a frame"):format(name, kb))
    W.close()
  end
  H.env.se = realSe

  -- ------- its sounds and words
  local missing, named = H.sounds("roulette")
  T.check(named >= 8 and #missing == 0, "roulette: every sound it plays is queued as it opens (missing: " .. table.concat(missing, ", ") .. ")")
  missing, named = H.words({ "src/apps/casino_roulette.lua", "src/casino/roulette.lua" }, { "roulette", "hint", "reason" })
  for _, r in ipairs({ "empty", "spot", "table", "money", "amount", "busy", "short" }) do
    named = named + 1
    if not H.en["reason.roulette." .. r] then missing[#missing + 1] = "reason.roulette." .. r end
  end
  T.check(named >= 25 and #missing == 0, "roulette: its words are in English (missing: " .. table.concat(missing, ", ") .. ")")
  local hints = sub.hints()
  T.check(type(hints) == "table" and #hints >= 3, "roulette: hints for the buttons")
  s.money = 50000
end
