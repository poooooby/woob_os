-- Volt Switch Slots with Rotom's events (tests/casino_test.lua runs it: `casino_test.lua firered slots`; SLOTS_SAY=1
-- prints the returns measured and the draw's garbage).
-- The model (src/slots.lua): the grid, each event's rule with its dice scripted, what's kept in the save, the money,
-- the return by a long seeded run. The window (src/apps/slots.lua, src/apps/slots_rotom.lua): every event played
-- back by buttons, the shapes it's drawn in, its garbage, sounds and words.
return function(H)
  local T, Cs, K, env, s, store, en = H.T, H.Cs, H.K, H.env, H.s, H.store, H.en
  local Sl = H.X._test.slots
  local W_, B_, R_ = Sl.WILD, Sl.BONUS, Sl.ROCKET
  local rng0, eventRng0, store0, wallet0 = Sl.rng, Sl.eventRng, Sl.store, Sl.wallet
  local rate0 = {}
  for k, v in pairs(Sl.RATE) do rate0[k] = { v[1], v[2], v[3], v[4] } end
  local function rates(mult)
    for k, v in pairs(Sl.RATE) do for i = 1, 4 do v[i] = rate0[k][i] * mult end end
  end
  local function lcg(seed)
    return function(n)
      seed = (seed * 48271) % 2147483647
      return math.floor(seed / 2147483647 * n) + 1
    end
  end
  -- (dice handed out from a list, then the most they can show: no event rolled)
  local function dice(list)
    local i = 0
    return function(n)
      i = i + 1
      return math.max(1, math.min(n, list[i] or n))
    end
  end
  local NONE_ROLLED = function(n) return n end
  local queue = {}
  local stopsAsked = 0
  local function scripted() Sl.rng = function() stopsAsked = stopsAsked + 1 return table.remove(queue, 1) or 1 end end
  -- (these symbols on the middle row; `up`: reels whose symbol sits one stop above it instead)
  local function at(r, sym) for i, v in ipairs(Sl.REELS[r]) do if v == sym then return i end end end
  local function stopsFor(a, b, c, d, e) queue = { at(1, a), at(2, b), at(3, c), at(4, d), at(5, e) } end
  local function fresh()
    store.data.slots = nil
    Sl.forceEvent(nil)
    H.chips(100000)
    Sl.collect(s)
  end
  -- what a grid pays, counted here: the lines' × (a charged symbol double) and the Bonus on the whole bet
  local function payOf(res, g, lines, bet)
    local total, sc = 0, 0
    for l = 1, lines do
      local row = Sl.LINES[l]
      local x, _, _, a = Sl.linePay(g[1][row[1] + 2], g[2][row[2] + 2], g[3][row[3] + 2], g[4][row[4] + 2], g[5][row[5] + 2])
      if x > 0 and a == res.charge then x = x * 2 end
      total = total + x
    end
    for r = 1, 5 do if g[r][1] == B_ or g[r][2] == B_ or g[r][3] == B_ then sc = sc + 1 end end
    return total * bet + (Sl.BONUS_PAY[sc] or 0) * bet * lines, sc
  end
  local function expected(res)
    local bet = Sl.BETS[res.level]
    local pays = payOf(res, res.grid, res.lines, bet)
    if res.event == "volt" then pays = pays + payOf(res, res.volt.grid, res.lines, bet) end
    return pays * res.mult * res.heat
  end
  local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
  end
  local function differ(a, b)
    local n, cells = 0, {}
    for r = 1, 5 do for i = 1, 3 do if a[r][i] ~= b[r][i] then n = n + 1 cells[(r - 1) * 3 + i] = true end end end
    return n, cells
  end

  -- ------- the base game: the grid is the stops, the pays what the lines always paid, no event without its dice
  fresh()
  Sl.eventRng = NONE_ROLLED
  do
    local dice5, same, events = lcg(77), true, 0
    Sl.rng = dice5
    for _ = 1, 400 do
      local ok, res = Sl.spin(s, 1, 20)
      local pays = 0
      for l = 1, 20 do
        local row = Sl.LINES[l]
        pays = pays + Sl.payout(Sl.at(1, res.stops[1], row[1]), Sl.at(2, res.stops[2], row[2]), Sl.at(3, res.stops[3], row[3]),
          Sl.at(4, res.stops[4], row[4]), Sl.at(5, res.stops[5], row[5]))
      end
      local sc = Sl.bonusOn(res.stops)
      pays = (pays + (Sl.BONUS_PAY[sc] or 0) * 20) * res.mult
      for r = 1, 5 do for i = 1, 3 do same = same and res.grid[r][i] == Sl.at(r, res.stops[r], i - 2) and res.grid0[r][i] == res.grid[r][i] end end
      same = same and ok and pays == res.pays and res.base == res.pays and res.heat == 1 and not res.charge
      if res.event then events = events + 1 end
      Sl.collect(s)
    end
    T.check(same and events == 0, "the machine without events: the grid is the stops, the lines pay what they always did")
    if store.data.slots then store.data.slots.free = nil end
  end
  -- a line with wilds in front (a Volt Switch's reel 1): they stand for what follows, or pay as Rotoms
  T.eq(Sl.linePay(W_, 5, 5, 1, 2), Sl.PAYS[5].x[1], "a wild in front: three of what follows")
  T.eq(Sl.linePay(W_, W_, W_, 1, 2), Sl.PAYS[R_].x[1], "three wilds in front, then nothing: three Rotoms")
  T.eq(Sl.linePay(W_, W_, 7, 7, 7), Sl.PAYS[7].x[3], "wilds, then three 7s: five 7s")
  T.eq(Sl.linePay(W_, W_, W_, 1, 1), Sl.PAYS[R_].x[1], "three wilds and two cherries: the better of five cherries and three Rotoms")
  T.eq(Sl.linePay(W_, B_, 5, 5, 5), 0, "a Bonus after one wild: nothing")
  do
    local _, _, j, sym, n = Sl.linePay(W_, W_, W_, W_, W_)
    T.check(j and sym == R_ and n == 5, "five wilds: the jackpot")
    T.eq(Sl.linePay(5, W_, 5, 1, 2), Sl.payout(5, W_, 5, 1, 2), "no wild in front: as ever")
  end

  -- ------- each event, its dice scripted. The stops' dice are asked five numbers a spin, whatever happens
  scripted()
  local function spin(lines, level)
    local chips, asked = H.chips(), stopsAsked
    local ok, res = Sl.spin(s, level or 1, lines or 1)
    local held = H.chips()
    local pays = Sl.collect(s)
    return res, ok and stopsAsked - asked == 5 and held == chips - res.cost and H.chips() == chips - res.cost + pays
      and pays == res.pays and res.pays == expected(res)
  end
  -- Nudge: Pikachu, Pikachu, and the third one stop above the line
  fresh()
  do
    local above = at(3, 5) % 30 + 1
    queue = { at(1, 5), at(2, 5), above, at(4, 1), at(5, 2) }
    Sl.forceEvent("nudge")
    Sl.eventRng = dice({ 1 })
    local res, right = spin(1)
    local n = differ(res.grid0, res.grid)
    T.check(right and res.event == "nudge" and res.ev.reel == 3 and res.base == 0 and res.pays == Sl.PAYS[5].x[1]
      and res.grid[3][2] == 5 and n >= 1 and res.ev.stop == at(3, 5), "Nudge: the reel one stop off is pushed, the line pays ("
      .. tostring(res.event) .. " reel " .. tostring(res.ev.reel) .. ", " .. tostring(res.pays) .. ")")
    stopsFor(1, 2, 3, 4, 5)
    Sl.forceEvent("nudge")
    local r2 = spin(1)
    T.check(r2.event ~= "nudge" or r2.pays > r2.base, "Nudge only where a push pays more")
    Sl.forceEvent(nil)
    -- (a Bonus is never pushed in or out: two showing, the third one stop away)
    queue = { at(1, B_), at(2, B_), at(3, B_) % 30 + 2, at(4, 1), at(5, 2) }
    Sl.forceEvent("nudge")
    local r3 = spin(1)
    T.check(r3.scatters == 2 and r3.freeAdded == 0, "Nudge never brings a Bonus in (" .. r3.scatters .. " showing)")
    Sl.forceEvent(nil)
  end
  -- Overcharge: a symbol of the six better ones, double for ten spins, this one the first
  fresh()
  do
    stopsFor(5, 5, 5, 1, 2)
    Sl.forceEvent("charge")
    Sl.eventRng = dice({ 3 })
    local res, right = spin(1)
    T.check(right and res.event == "charge" and res.ev.sym == 5 and res.charge == 5 and res.pays == Sl.PAYS[5].x[1] * 2
      and res.chargeLeft == Sl.CHARGE_SPINS - 1, "Overcharge: Pikachu pays double from this spin (" .. tostring(res.pays) .. ")")
    local c = Sl.charged()
    T.check(c and c.sym == 5 and c.left == 9 and store.data.slots.charge == c, "kept in the save, nine spins left")
    Sl.eventRng = NONE_ROLLED
    stopsFor(4, 4, 4, 1, 2)
    local r2, right2 = spin(1)
    T.check(right2 and r2.charge == 5 and r2.pays == Sl.PAYS[4].x[1], "another symbol pays as ever")
    Sl.forceEvent("charge")
    stopsFor(1, 2, 3, 4, 5)
    local r3 = spin(1)
    T.check(r3.event ~= "charge", "no second charge while one runs")
    Sl.forceEvent(nil)
    local all = true
    for i = 1, 7 do
      stopsFor(5, 5, 5, 1, 2)
      local r, ok = spin(1)
      all = all and ok and r.pays == Sl.PAYS[5].x[1] * 2 and r.chargeLeft == 7 - i
    end
    T.check(all and Sl.charged() == nil and store.data.slots.charge == nil, "ten spins, then it's over")
    stopsFor(5, 5, 5, 1, 2)
    local r4 = spin(1)
    T.check(not r4.charge and r4.pays == Sl.PAYS[5].x[1], "and Pikachu pays what it pays")
    local low = true
    for roll = 1, 6 do
      fresh()
      stopsFor(1, 2, 3, 4, 5)
      Sl.forceEvent("charge")
      Sl.eventRng = dice({ roll })
      local r = spin(1)
      low = low and r.ev.sym == Sl.LOW + roll
    end
    T.check(low, "never cherries or Poké Balls: the six better symbols")
  end
  -- Volt Switch: a respin from the events' dice, Rotom taking a middle reel
  fresh()
  do
    stopsFor(1, 2, 3, 4, 5)
    Sl.forceEvent("volt")
    -- (the respin: Pikachu, anything, Pikachu, cherries, a Poké Ball on the line; no Rotom lands; it takes reel 2)
    Sl.eventRng = dice({ at(1, 5), at(2, 1), at(3, 5), at(4, 1), at(5, 2), 1 })
    local res, right = spin(1)
    local v = res.volt
    T.check(right and res.event == "volt" and v.switched == 2 and v.wild[2] and not v.wild[1] and not v.wild[3]
      and v.grid[2][1] == W_ and v.grid[2][2] == W_ and v.grid[2][3] == W_ and v.grid[1][2] == 5,
      "Volt Switch: the respin's stops from the events' dice, Rotom takes reel 2, all of it wild")
    T.check(v.pays == Sl.PAYS[5].x[1] and res.pays == v.pays and res.base == 0, "its win paid on top of the spin's own ("
      .. tostring(v.pays) .. ")")
    -- (a Rotom lands on reel 3: that reel goes wild, Rotom takes none)
    fresh()
    stopsFor(4, 4, 4, 1, 2)
    Sl.forceEvent("volt")
    Sl.eventRng = dice({ at(1, 7), at(2, 7), at(3, R_), at(4, 1), at(5, 2) })
    local r2, right2 = spin(1)
    T.check(right2 and r2.volt.switched == 0 and r2.volt.wild[3] and not r2.volt.wild[2] and not r2.volt.wild[4]
      and r2.pays == Sl.PAYS[4].x[1] + Sl.PAYS[7].x[1], "a Rotom on a middle reel: that reel wild; both spins paid ("
      .. tostring(r2.pays) .. ")")
    -- (a Rotom on reel 1 or 5 stays a Rotom)
    fresh()
    stopsFor(1, 2, 3, 4, 5)
    Sl.forceEvent("volt")
    Sl.eventRng = dice({ at(1, R_), at(2, 1), at(3, 2), at(4, 1), at(5, R_), 3 })
    local r3 = spin(1)
    T.check(not r3.volt.wild[1] and not r3.volt.wild[5] and r3.volt.switched == 4 and r3.volt.wild[4], "only the middle reels turn wild")
  end
  -- Mow: a losing spin, the cells of its lines spun again
  fresh()
  do
    stopsFor(1, 2, 3, 4, 5)
    Sl.forceEvent("mow")
    -- (one line, the first; its five cells: Pikachu x3, cherries, a Poké Ball)
    Sl.eventRng = dice({ 1, 1, at(1, 5), at(2, 5), at(3, 5), at(4, 1), at(5, 2) })
    local res, right = spin(5)
    local n, cells = differ(res.grid0, res.grid)
    local onLine = true
    for k in pairs(cells) do onLine = onLine and (k - 1) % 3 + 1 == 2 end
    T.check(right and res.event == "mow" and res.ev.n == 1 and res.ev.lines[1] == 1 and res.base == 0 and onLine
      and res.grid[1][2] == 5 and res.grid[3][2] == 5 and res.won[1] == Sl.PAYS[5].x[1],
      "Mow: the line's cells spun again, the others left (" .. n .. " changed)")
    stopsFor(5, 5, 5, 1, 2)
    Sl.forceEvent("mow")
    local r2 = spin(1)
    T.check(r2.event ~= "mow", "Mow: only after a loss")
    Sl.forceEvent(nil)
    -- (twenty lines: one to three of them, never the same one twice, only their cells changed)
    local counts, apart, theirs, mows = {}, true, true, 0
    Sl.rng, Sl.eventRng = lcg(15), lcg(16)
    for _ = 1, 400 do
      fresh()
      Sl.forceEvent("mow")
      local _, r = Sl.spin(s, 1, 20)
      if r.event == "mow" then
        mows = mows + 1
        local l, n = r.ev.lines, r.ev.n
        counts[n] = true
        apart = apart and (n < 2 or l[1] ~= l[2]) and (n < 3 or (l[3] ~= l[1] and l[3] ~= l[2]))
        local _, cells = differ(r.grid0, r.grid)
        for k in pairs(cells) do
          local on = false
          for i = 1, n do on = on or Sl.LINES[l[i]][math.floor((k - 1) / 3) + 1] + 2 == (k - 1) % 3 + 1 end
          theirs = theirs and on
        end
      end
      Sl.collect(s)
    end
    T.check(mows > 50 and counts[1] and counts[2] and counts[3] and not counts[4] and apart and theirs,
      "Mow: one to three different lines, only their cells spun again (" .. mows .. " mows)")
    scripted()
  end
  -- Wash: Pikachu, cherries, Pikachu -- the cherries come out Pikachu at 1 in 2
  fresh()
  do
    stopsFor(5, 1, 5, 1, 2)
    Sl.forceEvent("wash")
    Sl.eventRng = dice({ 1, 1 })
    local res, right = spin(1)
    T.check(right and res.event == "wash" and res.ev.line == 1 and res.ev.sym == 5 and res.ev.n == 1 and res.ev.reels[1] == 2
      and res.ev.hit[1] and res.grid[2][2] == 5 and res.pays == Sl.PAYS[5].x[1] and res.base == 0,
      "Wash: the cell that didn't fit comes out the line's symbol (" .. tostring(res.pays) .. ")")
    stopsFor(5, 1, 5, 1, 2)
    Sl.forceEvent("wash")
    Sl.eventRng = dice({ 1, 2, at(2, 3) })
    local r2, right2 = spin(1)
    T.check(right2 and r2.event == "wash" and not r2.ev.hit[1] and r2.grid[2][2] == 3 and r2.pays == 0,
      "or whatever the reel gives: nothing won")
    stopsFor(5, 1, 2, 5, 5)
    Sl.forceEvent("wash")
    Sl.eventRng = dice({ 1, 1, 1 })
    local r3, right3 = spin(1)
    T.check(right3 and r3.event == "wash" and r3.ev.n == 2 and r3.grid[2][2] == 5 and r3.grid[3][2] == 5
      and r3.pays == Sl.PAYS[5].x[3], "two cells short: both washed (and the line pays for all it shows)")
    stopsFor(5, B_, 5, 1, 2)
    Sl.forceEvent("wash")
    local r4 = spin(1)
    T.check(r4.event ~= "wash", "a Bonus is never washed away")
    Sl.forceEvent(nil)
  end
  -- Hot Streak: four spins, a win x2 then one more for each win in a row, a loss one less
  fresh()
  do
    local P5 = Sl.PAYS[5].x[1]
    stopsFor(5, 5, 5, 1, 2)
    Sl.forceEvent("heat")
    local r1, ok1 = spin(1)
    T.check(ok1 and r1.event == "heat" and r1.heat == 2 and r1.pays == P5 * 2 and r1.heatNext == 3 and r1.heatLeft == Sl.HEAT_SPINS - 1,
      "Hot Streak: this spin's win doubled, the next one's tripled (" .. tostring(r1.pays) .. ")")
    local hs = Sl.heat()
    T.check(hs and hs.mult == 3 and hs.left == 3 and store.data.slots.heat == hs, "kept in the save")
    Sl.eventRng = NONE_ROLLED
    stopsFor(1, 2, 3, 4, 5)
    local r2, ok2 = spin(1)
    T.check(ok2 and r2.heat == 3 and r2.pays == 0 and r2.heatNext == 2, "a loss: a step cooler")
    stopsFor(5, 5, 5, 1, 2)
    local r3, ok3 = spin(1)
    T.check(ok3 and r3.heat == 2 and r3.pays == P5 * 2 and r3.heatNext == 3, "a win: warmer again")
    stopsFor(5, 5, 5, 1, 2)
    local r4, ok4 = spin(1)
    T.check(ok4 and r4.heat == 3 and r4.pays == P5 * 3 and r4.heatNext == 0 and Sl.heat() == nil and store.data.slots.heat == nil,
      "the fourth spin: tripled, and the streak is over")
    stopsFor(5, 5, 5, 1, 2)
    local r5 = spin(1)
    T.check(r5.heat == 1 and r5.pays == P5, "then wins pay what they pay")
    -- (never past x5, never under x2)
    fresh()
    store.data.slots = { tickets = 0, v = 3, stats = { spins = 0, bet = 0, won = 0, jackpots = 0 }, heat = { mult = 5, left = 3 } }
    stopsFor(5, 5, 5, 1, 2)
    local r6 = spin(1)
    T.check(r6.heat == 5 and r6.pays == P5 * 5 and r6.heatNext == Sl.HEAT_MAX, "x5 at most")
    store.data.slots.heat = { mult = 2, left = 3 }
    stopsFor(1, 2, 3, 4, 5)
    local r7 = spin(1)
    T.check(r7.heat == 2 and r7.heatNext == 2, "x2 at least")
  end
  -- Tailwind: the low symbols off, the rest dropping, new ones falling in, up to three gusts
  fresh()
  do
    stopsFor(1, 2, 3, 4, 5)
    Sl.forceEvent("wind")
    Sl.eventRng = lcg(3)
    local res, right = spin(5)
    local ev = res.ev
    local g0, fine = res.grid0, right and res.event == "wind" and ev.gusts >= 1 and ev.gusts <= Sl.GUSTS and res.base == 0
    for k = 1, ev.gusts do
      local g1 = ev.g[k]
      for r = 1, 5 do
        local kept, after = {}, {}
        for i = 1, 3 do
          local cell = (r - 1) * 3 + i
          fine = fine and ev.blown[k][cell] == (g0[r][i] <= Sl.LOW)
          if g0[r][i] > Sl.LOW then kept[#kept + 1] = g0[r][i] end
        end
        -- (what stayed is at the reel's foot, in the same order)
        for i = 3 - #kept + 1, 3 do after[#after + 1] = g1[r][i] end
        for i = 1, #kept do fine = fine and kept[i] == after[i] end
      end
      if k < ev.gusts then fine = fine and payOf(res, g1, res.lines, 1) == 0 end
      g0 = g1
    end
    for r = 1, 5 do for i = 1, 3 do fine = fine and res.grid[r][i] == ev.g[ev.gusts][r][i] end end
    T.check(fine, "Tailwind: cherries and Poké Balls blown off, the rest dropped to the reel's foot, gust after gust ("
      .. tostring(ev.gusts) .. " gusts, " .. tostring(res.pays) .. " won)")
    stopsFor(5, 5, 5, 1, 2)
    Sl.forceEvent("wind")
    local r2 = spin(1)
    T.check(r2.event ~= "wind", "Tailwind: only after a loss")
    Sl.forceEvent(nil)
    -- (it stops at a win: many gusts, none goes on past one)
    local stopped, tried = true, 0
    Sl.rng, Sl.eventRng = lcg(21), lcg(22)
    for _ = 1, 300 do
      fresh()
      Sl.forceEvent("wind")
      local ok, r = Sl.spin(s, 1, 20)
      if r.event == "wind" then
        tried = tried + 1
        for k = 1, r.ev.gusts - 1 do stopped = stopped and payOf(r, r.ev.g[k], 20, 1) == 0 end
      end
      Sl.collect(s)
    end
    T.check(stopped and tried > 50, "Tailwind stops at the first gust that wins (" .. tried .. " tried)")
    scripted()
  end
  -- Cold Storage: the Wilds and Rotoms showing stay for three spins
  fresh()
  do
    stopsFor(1, W_, 3, 4, 5)
    Sl.forceEvent("cold")
    Sl.eventRng = NONE_ROLLED
    local res, right = spin(1)
    local frozen, n = res.ev.cells, 0
    local fits = true
    for k = 1, 15 do
      local sym = res.grid[math.floor((k - 1) / 3) + 1][(k - 1) % 3 + 1]
      fits = fits and frozen[k] == (sym == W_ or sym == R_)
      if frozen[k] then n = n + 1 end
    end
    local c = Sl.cold()
    T.check(right and res.event == "cold" and fits and n >= 1 and frozen[5] and c and c.left == Sl.COLD_SPINS and c.cells[5] == W_
      and store.data.slots.cold == c and res.coldLeft == 3, "Cold Storage: every Wild and Rotom showing is kept (" .. n .. " cells)")
    -- (the next three spins: the wild still there, whatever the reel stops at; it joins a line)
    stopsFor(5, 1, 5, 1, 2)
    local r1, ok1 = spin(1)
    T.check(ok1 and r1.frozen[5] and r1.grid0[2][2] == W_ and r1.pays == Sl.PAYS[5].x[1] and r1.coldLeft == 2,
      "the next spin: the Wild is still there, and stands in on the line")
    Sl.forceEvent("cold")
    stopsFor(1, 2, 3, 4, 5)
    local r2 = spin(1)
    T.check(r2.event ~= "cold" and r2.frozen[5], "nothing more frozen while it lasts")
    Sl.forceEvent(nil)
    -- (a Nudge leaves a frozen cell where it is)
    queue = { at(1, 5), at(2, 1) % 30 + 1, at(3, 5), at(4, 1), at(5, 2) }
    Sl.forceEvent("nudge")
    Sl.eventRng = dice({ 1 })
    local r3 = spin(1)
    T.check(r3.grid[2][2] == W_ and r3.coldLeft == 0 and Sl.cold() == nil and store.data.slots.cold == nil,
      "three spins, a pushed reel or not: then it thaws")
    Sl.forceEvent(nil)
    Sl.eventRng = NONE_ROLLED
    stopsFor(5, 1, 5, 1, 2)
    local r4 = spin(1)
    T.check(not r4.frozen[5] and r4.grid0[2][2] == 1 and r4.pays == 0, "and the reel shows what it stops at")
  end
  -- what's kept rewinds with the save
  fresh()
  do
    stopsFor(1, W_, 3, 4, 5)
    Sl.forceEvent("cold")
    spin(1)
    stopsFor(1, 2, 3, 4, 5)
    Sl.forceEvent("heat")
    spin(1)
    stopsFor(1, 2, 3, 4, 5)
    Sl.forceEvent("charge")
    spin(1)
    local kept = copy(store.data.slots)
    T.check(kept.cold and kept.heat and kept.charge, "the frost, the streak and the charge together in the save")
    for _ = 1, 12 do
      stopsFor(1, 2, 3, 4, 5)
      spin(1)
    end
    T.check(not Sl.cold() and not Sl.heat() and not Sl.charged(), "(all run out)")
    store.data.slots = kept
    T.check(Sl.cold().left == kept.cold.left and Sl.heat().mult == kept.heat.mult and Sl.charged().sym == kept.charge.sym,
      "an older save put back: they are as they were")
  end

  -- ------- every spin's pays are what its grid shows, the money right, whatever events come (many times as often)
  fresh()
  do
    rates(12)
    Sl.rng, Sl.eventRng = lcg(404), lcg(505)
    local right, seen, n = true, {}, 0
    for i = 1, 6000 do
      local lines = Sl.LINE_SETS[i % 4 + 1]
      local chips = H.chips()
      local ok, res = Sl.spin(s, 1, lines)
      local pays = Sl.collect(s)
      if not (ok and pays == res.pays and res.pays == expected(res) and H.chips() == chips - res.cost + pays) then
        right = false
        T.check(false, ("spin %d (%s): %s paid, %s by its grid"):format(i, tostring(res.event), tostring(res.pays), tostring(expected(res))))
        break
      end
      if res.event then
        seen[res.event] = (seen[res.event] or 0) + 1
        n = n + 1
        -- (an event that changes a spin never makes it worse)
        if res.event ~= "charge" and res.event ~= "heat" and res.event ~= "cold" and res.pays < res.base then right = false end
      end
      for k = 1, 15 do
        if res.frozen[k] and res.grid[math.floor((k - 1) / 3) + 1][(k - 1) % 3 + 1] ~= res.grid0[math.floor((k - 1) / 3) + 1][(k - 1) % 3 + 1]
            and res.event ~= "volt" then
          right = false
        end
      end
      if H.chips() < 1000 then H.chips(100000) end
    end
    local all = true
    for _, e in ipairs(Sl.EVENTS) do all = all and (seen[e] or 0) > 0 end
    T.check(right and all, ("6000 spins with events twelve times as often: every win is what the grid shows, paid once, never less than before the event, a frozen cell never moved (%d events)"):format(n))
    rates(1)
  end

  -- ------- the return: a long seeded run by the lines played (its own wallet and save: nothing of the player's)
  do
    local mem = { data = {} }
    function mem.get(self, k) return self.data[k] end
    function mem.set(self, k, v) self.data[k] = v end
    local paid = 0
    Sl.store = mem
    Sl.wallet = { money = function() return 1e9 end, take = function() return true end, pay = function(_, n) paid = paid + n end }
    local who = {}
    local function run(lines, n, seed, events)
      mem.data = {}
      paid = 0
      Sl.rng, Sl.eventRng = lcg(seed * 7919 + 13), events and lcg(seed * 104729 + 71) or NONE_ROLLED
      local cost, spins, count = 0, 0, 0
      for _ = 1, n do
        repeat
          local _, res = Sl.spin(who, 1, lines)
          spins, cost = spins + 1, cost + res.cost
          if res.event then count = count + 1 end
        until not Sl.freeState()
      end
      Sl.collect(who)
      return paid / cost * 100, count / spins * 100
    end
    local base = run(20, 400000, 11, false)
    T.check(base > 93 and base < 99, ("the machine alone over 400,000 spins: %.1f%% back"):format(base))
    local line = {}
    local fine, lively = true, true
    for i, lines in ipairs(Sl.LINE_SETS) do
      local rtp, events = run(lines, 1500000, 11, true)
      line[#line + 1] = ("%d lines %.2f%% (an event in %.1f%% of spins)"):format(lines, rtp, events)
      fine = fine and rtp >= 97 and rtp <= 103
      lively = lively and events > 0.8 and events < 8
    end
    T.check(fine, "with Rotom's events, 1.5 million spins each: " .. table.concat(line, ", "))
    T.check(lively, "events come now and then, by the lines played")
    -- (SLOTS_SAY=1: the numbers, said)
    if os.getenv("SLOTS_SAY") then print(("the machine alone %.2f%%; with events: %s"):format(base, table.concat(line, ", "))) end
    Sl.store, Sl.wallet = store0, wallet0
  end

  -- ------- the window
  Sl.store = store
  fresh()
  H.chips(50000)
  Sl.rng, Sl.eventRng = lcg(9), NONE_ROLLED
  local queued = {}
  local prewarm0 = env.prewarm
  local host, sub = H.open("slots")
  local st = sub and sub.state
  T.check(sub and sub.title == "Volt Switch Slots" and sub.rotom ~= nil, "Volt Switch Slots opens, Rotom with it")
  local Ro = sub.rotom
  local function frames(n) for _ = 1, n or 1 do host.input(H.input(), H.NONE) H.draw(host) end end
  local function settle(most)
    for i = 1, most or 3000 do
      if not st.spinning then return i end
      frames(1)
    end
    return false
  end
  -- Rotom comes in, says hello, goes home
  frames(20)
  T.check(Ro.actor.placed and (Ro.actor.kind == "mid" or Ro.actor.moving), "Rotom comes in to the middle of the reels")
  frames(60)
  T.check(Ro.host and Ro.host.text ~= "" and Ro.talk.talking(Ro.host), "and says hello (" .. tostring(Ro.host and Ro.host.text) .. ")")
  frames(240)
  T.check(Ro.actor.kind == "home" and not Ro.actor.moving and Ro.actor.form == "rotom", "then goes to its dock")
  -- the bet: a word about it, once it's settled
  do
    local before = Ro.host.text
    Ro.talk.quiet(Ro.host)
    H.go(host, "right")
    H.go(host, "right")
    frames(70)
    T.check(Ro.host.text ~= before and Ro.talk.talking(Ro.host), "a bigger bet: Rotom has a word (" .. Ro.host.text .. ")")
    H.go(host, "left")
    H.go(host, "left")
  end
  -- every event played back by buttons: the reels stop, the event plays, the cells end as the model has them, paid once
  local function cellsAre(g)
    for r = 1, 5 do for i = 1, 3 do if Ro.cell(r, i, H.now()) ~= g[r][i] then return false end end end
    return true
  end
  local shows = {}
  for _, kind in ipairs(Sl.EVENTS) do
    fresh()
    H.chips(50000)
    Sl.rng, Sl.eventRng = lcg(31), lcg(32)
    Sl.forceEvent(kind)
    local found, pre, sawEvent, sawPlate = false, false, false, false
    for _ = 1, 80 do
      settle()
      frames(20)
      local chips = H.chips()
      H.press(host, "a")
      local res = Sl.result
      if res.event == kind then
        found = true
        pre = st.holdUntil > H.now()
        for _ = 1, 3000 do
          if not st.spinning then break end
          sawEvent = sawEvent or st.phase == "event"
          sawPlate = sawPlate or Ro.play.plate == kind
          frames(1)
        end
        local g = kind == "volt" and res.volt.grid or res.grid
        shows[kind] = not st.spinning and cellsAre(g) and H.chips() == chips - res.cost + res.pays and sawPlate
          and (pre or sawEvent) and (res.pays == 0 or (st.win and st.win.pays == res.pays))
        break
      end
    end
    T.check(found and shows[kind], "the window plays " .. kind .. ": its plate, its show, the cells as the model left them, the win paid once")
    if kind == "charge" then
      local sym, left = Ro.charge()
      T.check(pre and sym == Sl.result.ev.sym and left == Sl.CHARGE_SPINS - 1, "Overcharge plays while the reels turn; the ladder shows the symbol and its spins")
    elseif kind == "heat" then
      local mult, left = Ro.heatShown()
      frames(90)
      T.check(pre and mult == Sl.result.heatNext and left == Sl.HEAT_SPINS - 1 and Ro.actor.form == "rotom_heat",
        "Hot Streak: Heat Rotom at home by the meter, the x it stands at (" .. tostring(mult) .. ")")
    elseif kind == "cold" then
      local any = false
      for r = 1, 5 do for i = 1, 3 do any = any or Ro.frozen(r, i) ~= 0 end end
      T.check(any, "Cold Storage: the frozen cells stay frosted")
      Sl.forceEvent(nil)
      Sl.eventRng = NONE_ROLLED
      for _ = 1, 3 do
        frames(30)
        H.press(host, "a")
        settle()
      end
      any = false
      for r = 1, 5 do for i = 1, 3 do any = any or Ro.frozen(r, i) ~= 0 end end
      T.check(not any and Sl.cold() == nil, "three spins on: thawed")
    end
    frames(120)
    T.check(Ro.actor.kind == "home" and not Ro.actor.hidden, "Rotom is back on its dock after " .. kind)
  end
  -- A cuts an event's show short; the result is the same
  do
    fresh()
    H.chips(50000)
    Sl.rng, Sl.eventRng = lcg(31), lcg(32)
    Sl.forceEvent("mow")
    local done = false
    for _ = 1, 80 do
      settle()
      frames(20)
      local chips = H.chips()
      H.press(host, "a")
      if Sl.result.event == "mow" then
        for _ = 1, 600 do
          if st.phase == "event" then break end
          frames(1)
        end
        local t0 = H.now()
        frames(6)
        H.press(host, "a")
        frames(3)
        done = not st.spinning and H.now() - t0 < 0.4 and cellsAre(Sl.result.grid) and H.chips() == chips - Sl.result.cost + Sl.result.pays
        break
      end
    end
    T.check(done, "A during an event: straight to its end, the same cells, the same pay")
    -- (Overcharge plays before the reels stop: A can't stop them under it)
    fresh()
    H.chips(50000)
    Sl.forceEvent("charge")
    settle()
    frames(30)
    H.press(host, "a")
    frames(5)
    H.press(host, "a")
    frames(2)
    T.check(Sl.result.event == "charge" and st.spinning and not st.stopped[1], "A while Overcharge plays: the reels keep turning")
    settle()
    Sl.forceEvent(nil)
  end
  -- two Bonus down, a reel held back: Rotom goes over to watch it come, and home again (it changes nothing)
  do
    fresh()
    H.chips(50000)
    Sl.eventRng = NONE_ROLLED
    scripted()
    settle()
    frames(60)
    queue = { at(1, B_), at(2, B_), at(3, 1), at(4, 2), at(5, 3) }
    local chips = H.chips()
    H.press(host, "a")
    local watched = false
    for _ = 1, 900 do
      if not st.spinning then break end
      watched = watched or (Ro.actor.kind == "watch" and Ro.actor.ka == 3)
      frames(1)
    end
    local res = Sl.result
    frames(90)
    T.check(watched and res.scatters == 2 and not res.event and H.chips() == chips - res.cost + res.pays
      and Ro.actor.kind == "home" and not Ro.actor.moving, "a held reel: Rotom watches it land, then goes home")
  end
  -- closing in the middle of an event: paid all the same, nothing left spinning
  do
    fresh()
    H.chips(50000)
    Sl.rng, Sl.eventRng = lcg(31), lcg(32)
    Sl.forceEvent("volt")
    frames(30)
    local chips = H.chips()
    H.press(host, "a")
    for _ = 1, 600 do
      if st.phase == "event" then break end
      frames(1)
    end
    frames(30)
    local res = Sl.result
    sub.close()
    T.check(res.event == "volt" and not st.spinning and H.chips() == chips - res.cost + res.pays, "closed during a Volt Switch: its win paid")
    Sl.forceEvent(nil)
  end
  host.close()

  -- its shapes: wide, upright, the Kanto Gear's small panel; the pay table's second page; the Prize Vault's button
  Sl.rng, Sl.eventRng = lcg(9), NONE_ROLLED
  fresh()
  H.chips(50000)
  host, sub = H.open("slots")
  st = sub.state
  Ro = sub.rotom
  local function framesIn(w, h, n) for _ = 1, n or 1 do host.input(H.input(), H.NONE) H.drawIn(host, w, h) end end
  do
    local okW = pcall(framesIn, 260, 130, 30)
    local hitW = H.hasHit(2005) and H.hasHit(2003) and H.hasHit(2004) and H.hasHit(2008) and H.hasHit(2009) and H.hasHit(2006) and not H.hasHit(2002)
    local ladder = st.geo.ladOn
    local okU = pcall(framesIn, 115, 138, 30)
    local hitU = H.hasHit(2005) and H.hasHit(2003) and H.hasHit(2004) and H.hasHit(2008) and H.hasHit(2009) and H.hasHit(2006)
    local okT = pcall(framesIn, 164, 210, 30)
    local okG = pcall(framesIn, 152, 120, 30)
    local hitG = H.hasHit(2005) and H.hasHit(2003) and H.hasHit(2004) and H.hasHit(2008) and H.hasHit(2009) and H.hasHit(2006)
    local wideG = st.geo.rh > 40 and not st.geo.ladOn
    T.check(okW and okU and okT and okG, "draws wide, upright, tall and in the Kanto Gear's panel")
    T.check(hitW and hitU and hitG and ladder, "SPIN, the bet's arrows, LINES, AUTO and the pay table in each, no Prize Vault button")
    T.check(wideG, ("the Kanto Gear's panel: the reels beside their controls, tall enough (%.0f units)"):format(st.geo.rh))
    -- (the reels never under the controls: SPIN's and the reels' hits apart)
    framesIn(260, 130, 2)
    local g = st.geo
    T.check(g.bandY + g.bandH <= g.ry + 0.01 and g.homeX > g.bandX and g.homeX < g.rx + g.rw, "the marquee over the reels, the dock in it")
    H.press(host, "start")
    framesIn(260, 130, 20)
    T.check(st.table and st.page == 1 and H.hasHit(2201) and H.hasHit(2202), "START: the pay table, its two tabs")
    H.go(host, "right")
    framesIn(260, 130, 20)
    T.check(st.page == 2, "Right: Rotom's tricks")
    local okP = pcall(framesIn, 115, 138, 10)
    host.tap(2201)
    T.check(okP and st.page == 1 and st.table, "a tab's tap: back to the pays")
    host.tap(2005)
    T.check(not st.table, "a tap elsewhere shuts it")
  end
  -- Auto, free spins and the code still run, with events on
  do
    Sl.rng, Sl.eventRng = lcg(61), lcg(62)
    rates(10)
    H.chips(50000)
    local chips = H.chips()
    H.press(host, "select")
    local spun, stuck = 0, false
    for _ = 1, 12 do
      local n = 0
      while not st.spinning and n < 600 do framesIn(260, 130, 1) n = n + 1 end
      stuck = stuck or not st.spinning
      settle()
      spun = spun + 1
    end
    H.press(host, "select")
    T.check(not stuck and st.auto == false and Sl.stats().spins >= 12, "Auto: twelve spins by themselves through whatever events came")
    settle()
    for _ = 1, 2000 do
      if not Sl.freeState() and not st.spinning then break end
      framesIn(260, 130, 1)
    end
    rates(1)
    Sl.eventRng = NONE_ROLLED
    for _, k in ipairs({ "up", "up", "down", "down", "left", "right", "left", "right", "start" }) do
      H.press(host, k)
      framesIn(260, 130, 2)
    end
    T.check(Sl.cheatArmed() and not st.table, "the code still arms")
    H.press(host, "a")
    T.check(Sl.result.freeAdded == Sl.CHEAT_SPINS, "and gives its free spins")
    for _ = 1, 30000 do
      if not Sl.freeState() and not st.spinning then break end
      framesIn(260, 130, 1)
    end
    T.check(not Sl.freeState() and not st.spinning, "which all run")
    framesIn(260, 130, 400)
  end
  -- the garbage: at rest with Rotom home; with a streak, a charge and frost showing; during an event's show
  do
    Sl.eventRng = NONE_ROLLED
    fresh()
    H.chips(50000)
    framesIn(260, 130, 300)
    -- (the draw alone: this file's own stand-in for the buttons makes a table a call)
    local idle = H.garbageOf(120, function() H.drawIn(host, 260, 130) end, 8)
    scripted()
    stopsFor(1, W_, 3, 4, 5)
    Sl.forceEvent("cold")
    H.press(host, "a")
    settle()
    stopsFor(1, 2, 3, 4, 5)
    Sl.forceEvent("heat")
    H.press(host, "a")
    settle()
    stopsFor(1, 2, 3, 4, 5)
    Sl.forceEvent("charge")
    H.press(host, "a")
    settle()
    framesIn(260, 130, 200)
    local m, l = Ro.heatShown()
    T.check(m >= 2 and (Ro.charge()) > 0 and Ro.frozen(2, 2) ~= 0, "(a streak, a charge and frost at once)")
    local kept = H.garbageOf(100, function() H.drawIn(host, 260, 130) end, 8)
    local keptU = H.garbageOf(100, function() H.drawIn(host, 115, 138) end, 8)
    -- (an event's show: Tailwind, the busiest -- frames from inside it, spun again for each reading)
    local function showOf(kind, stops)
      local best = math.huge
      for _ = 1, 4 do
        fresh()
        H.chips(50000)
        Sl.rng, Sl.eventRng = lcg(31), lcg(32)
        Sl.forceEvent(kind)
        for _ = 1, 80 do
          settle()
          framesIn(260, 130, 20)
          H.press(host, "a")
          if Sl.result.event == kind then break end
        end
        for _ = 1, 900 do
          if st.phase == "event" then break end
          framesIn(260, 130, 1)
        end
        framesIn(260, 130, 12)
        local kb = H.garbageOf(30, function() H.drawIn(host, 260, 130) end, 1)
        best = math.min(best, kb)
        settle()
      end
      Sl.forceEvent(nil)
      return best
    end
    local wind, mow, wash, volt = showOf("wind"), showOf("mow"), showOf("wash"), showOf("volt")
    T.check(idle < 0.3 and kept < 0.3 and keptU < 0.3 and wind < 0.3 and mow < 0.3 and wash < 0.3 and volt < 0.3,
      ("Volt Switch Slots' draw: %.2f at rest, %.2f / %.2f (upright) with a streak, a charge and frost, %.2f in a Tailwind, %.2f a Mow, %.2f a Wash, %.2f a Volt Switch KB a frame"):format(
        idle, kept, keptU, wind, mow, wash, volt))
    if os.getenv("SLOTS_SAY") then print(("draw KB a frame: %.3f rest, %.3f / %.3f kept, %.3f wind, %.3f mow, %.3f wash, %.3f volt"):format(idle, kept, keptU, wind, mow, wash, volt)) end
  end
  host.close()

  -- its sounds: every one either file names, queued as the machine opens (the tease's first, as before)
  do
    env.prewarm = function(names, priority)
      for _, n in ipairs(names) do
        if not queued[n] or priority < queued[n] then queued[n] = priority end
      end
    end
    local okS, w = pcall(env.casinoGames.slots, { session = s }, env)
    env.prewarm = prewarm0
    local missing, named = {}, 0
    for _, file in ipairs({ "src/apps/slots.lua", "src/apps/slots_rotom.lua" }) do
      for n in (H.readFile(file) or ""):gmatch('"(SE_[%u%d_]+)"') do
        named = named + 1
        if not queued[n] then missing[#missing + 1] = n end
      end
    end
    T.check(okS and named >= 35 and #missing == 0, "every sound the machine and Rotom play is queued as it opens (" .. named
      .. " named; missing: " .. table.concat(missing, ", ") .. ")")
    T.check(queued.SE_NOTE_C_HIGH == 2 and queued.SE_M_THUNDERBOLT > 2, "the spin's and the tease's first, Rotom's after")
    if okS and w and w.close then w.close() end
  end
  -- its words: every key named is English's; every family of Rotom's lines has three or more, and none is left over
  do
    local missing, named = H.words({ "src/apps/slots.lua", "src/apps/slots_rotom.lua", "src/slots.lua" }, { "slots", "host", "hint", "reason", "casino" })
    T.check(named >= 60 and #missing == 0, "the machine's words are in English (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
    local thin, fam = {}, 0
    for event, prefix in pairs(Ro.SAYS) do
      fam = fam + 1
      local n = 0
      while en[prefix .. (n + 1)] do n = n + 1 end
      if n < 3 or prefix ~= "host.slots." .. event .. "." then thin[#thin + 1] = event end
    end
    local stray = {}
    for k in pairs(en) do
      local event = k:match("^host%.slots%.([%a]+)%.%d+$")
      if k:find("^host%.slots%.") and not (event and Ro.SAYS[event]) then stray[#stray + 1] = k end
    end
    T.check(fam >= 25 and #thin == 0 and #stray == 0, ("Rotom's lines: %d families, three or more of each (thin: %s; no family: %s)"):format(
      fam, table.concat(thin, ", "), table.concat(stray, ", ")))
    local long = {}
    for k, v in pairs(en) do
      if k:find("^host%.slots%.") and #v > 64 then long[#long + 1] = k end
    end
    T.check(#long == 0, "each short enough for its panel (too long: " .. table.concat(long, ", ") .. ")")
    local plates = true
    for _, kind in ipairs(Sl.EVENTS) do
      plates = plates and en["slots.ev." .. kind] ~= nil and en["slots.rule." .. kind] ~= nil
        and (en["slots.note." .. kind] ~= nil) and Ro.NAME[kind] == "slots.ev." .. kind
    end
    T.check(plates and en["slots.note.mow1"] ~= nil, "every event has its name, its plate's note and its rule")
  end

  -- (as it was)
  Sl.rng, Sl.eventRng, Sl.store, Sl.wallet = rng0, eventRng0, store0, wallet0
  rates(1)
  Sl.forceEvent(nil)
  store.data.slots = nil
end
