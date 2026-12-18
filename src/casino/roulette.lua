-- Roulette, the model behind the Casino's roulette table: a European wheel, 37 pockets (0 to 36, one green
-- zero). Chips go on any number of spots; the whole stake is taken when the wheel spins and the pocket is
-- drawn then (the ball's run is only shown). Every amount is R-Chips (Cs.money / take / pay: the Casino's
-- chips, never the player's Pokédollars). The win is held back until the ball has landed (Ro.collect),
-- so the chips don't tell before; a window closed mid-spin settles it (Ro.settle). Every spot returns
-- exactly 36/37 of what's put on it (97.3%): a number pays 35 to 1 and covers one pocket of 37, the even
-- chances pay 1 to 1 and cover 18, a dozen or a column pays 2 to 1 and covers 12. Zero loses every outside
-- bet. Nothing is kept in the save but the Casino's own counts (Cs.record); the history is this run's.
--
--   Ro = roulette(Cs, deps)   (made by src/casino.lua: Cs.roulette)
--   Ro.WHEEL    the pockets clockwise from 0 (37 numbers) ; Ro.wheelIndex(n) -> 1..37, n's place on it
--   Ro.RED      [n] = true for the 18 red numbers ; Ro.colorOf(n) -> "green" | "red" | "black"
--   Ro.SPOTS    the 49 spots, each { id, kind, n, pays, covers = { [number] = true }, count }:
--                 1..37   kind "number", n = 0..36 (the spot of a number is n + 1), pays 35
--                 38..43  "red", "black", "odd", "even", "low" (1-18), "high" (19-36), pays 1
--                 44..46  "dozen", n = 1..3 (1-12, 13-24, 25-36), pays 2
--                 47..49  "column", n = 1..3 (1 4 7 .., 2 5 8 .., 3 6 9 ..), pays 2
--   Ro.NUMBER (0: + n + 1), Ro.RED_SPOT, Ro.BLACK, Ro.ODD, Ro.EVEN, Ro.LOW, Ro.HIGH, Ro.DOZEN (43: + 1..3),
--   Ro.COLUMN (46: + 1..3)   the spots' numbers
--   Ro.MAX_SPOT 5000, Ro.MAX_TABLE 20000   the most R-Chips on one spot, on the table
--   bets: a table, bets[spot] = the R-Chips on it (nil / 0: none). The window's; never kept here.
--   Ro.total(bets) ; Ro.wins(spot, n) ; Ro.payout(bets, n) -> what comes back when n comes up (a winning
--       spot's stake and its win: stake x (pays + 1))
--   Ro.canBet(s, bets, spot, amount) -> true | false, reason   may `amount` more go on that spot?
--   Ro.spin(s, bets) -> true, round | false, reason   the stake taken, the pocket drawn (Cs.rng(37) - 1);
--       round = { n, color, index (its place on the wheel), staked, paid }, held until:
--   Ro.collect(s) -> paid, tickets   the held win paid, the round counted (Cs.record: a long shot's Rocket
--       Tickets), the number put in the history; 0, 0 without one
--   Ro.settle(s)   the same, for a window closing mid-spin ; Ro.pending() -> the held round or nil
--   Ro.bank(s) -> paid   the held round paid and counted at once (the game saving: Cs.settleAll); Ro.collect then
--       returns the same and pays nothing again
--   Ro.result   the last round collected: { n, color, index, staked, paid, tickets } (nil before one)
--   Ro.history  the last Ro.HISTORY (12) numbers, the newest first
--   reasons: lang/*.lua "reason.roulette.<reason>": "empty" (nothing on the table), "spot" (past the most
--       on one spot), "table" (past the most on the table), "money" (more than the R-Chips held), "amount" (not a
--       whole positive amount), "busy" (a spin still to be collected)

local floor = math.floor

local WHEEL = { 0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14,
                31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26 }
local RED_LIST = { 1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36 }
local MAX_SPOT, MAX_TABLE, HISTORY = 5000, 20000, 12   -- (R-Chips)
local NUMBER, RED_SPOT, BLACK, ODD, EVEN, LOW, HIGH, DOZEN, COLUMN = 0, 38, 39, 40, 41, 42, 43, 43, 46
local NSPOTS = 49

return function(Cs, deps)
  local Ro = {
    WHEEL = WHEEL, RED = {}, SPOTS = {}, MAX_SPOT = MAX_SPOT, MAX_TABLE = MAX_TABLE, HISTORY = HISTORY,
    NUMBER = NUMBER, RED_SPOT = RED_SPOT, BLACK = BLACK, ODD = ODD, EVEN = EVEN, LOW = LOW, HIGH = HIGH,
    DOZEN = DOZEN, COLUMN = COLUMN, history = {}, result = nil,
  }
  local RED, SPOTS = Ro.RED, Ro.SPOTS
  for i = 1, #RED_LIST do RED[RED_LIST[i]] = true end
  local place = {}
  for i = 1, #WHEEL do place[WHEEL[i]] = i end

  function Ro.colorOf(n)
    if n == 0 then return "green" end
    return RED[n] and "red" or "black"
  end
  function Ro.wheelIndex(n) return place[n] end

  -- ------- the spots
  local function spot(id, kind, n, pays, has)
    local covers, count = {}, 0
    for k = 0, 36 do
      if has(k) then covers[k], count = true, count + 1 end
    end
    SPOTS[id] = { id = id, kind = kind, n = n, pays = pays, covers = covers, count = count }
  end
  for n = 0, 36 do spot(NUMBER + n + 1, "number", n, 35, function(k) return k == n end) end
  spot(RED_SPOT, "red", nil, 1, function(k) return RED[k] == true end)
  spot(BLACK, "black", nil, 1, function(k) return k > 0 and not RED[k] end)
  spot(ODD, "odd", nil, 1, function(k) return k % 2 == 1 end)
  spot(EVEN, "even", nil, 1, function(k) return k > 0 and k % 2 == 0 end)
  spot(LOW, "low", nil, 1, function(k) return k >= 1 and k <= 18 end)
  spot(HIGH, "high", nil, 1, function(k) return k >= 19 end)
  for d = 1, 3 do spot(DOZEN + d, "dozen", d, 2, function(k) return k > (d - 1) * 12 and k <= d * 12 end) end
  for c = 1, 3 do spot(COLUMN + c, "column", c, 2, function(k) return k > 0 and (k - 1) % 3 + 1 == c end) end

  function Ro.wins(id, n)
    local sp = SPOTS[id]
    return sp ~= nil and sp.covers[n] == true
  end
  function Ro.total(bets)
    local sum = 0
    for id = 1, NSPOTS do sum = sum + (bets[id] or 0) end
    return sum
  end
  function Ro.payout(bets, n)
    local back = 0
    for id = 1, NSPOTS do
      local on = bets[id] or 0
      if on > 0 and SPOTS[id].covers[n] then back = back + on * (SPOTS[id].pays + 1) end
    end
    return back
  end

  -- ------- the limits
  local function whole(v) return type(v) == "number" and v >= 0 and v == floor(v) end
  function Ro.canBet(s, bets, id, amount)
    if not SPOTS[id] or not whole(amount) or amount <= 0 then return false, "amount" end
    if (bets[id] or 0) + amount > MAX_SPOT then return false, "spot" end
    local total = Ro.total(bets) + amount
    if total > MAX_TABLE then return false, "table" end
    if total > Cs.money(s) then return false, "money" end
    return true
  end
  -- (the whole table, as it stands)
  local function check(s, bets)
    local total = 0
    for id = 1, NSPOTS do
      local on = bets[id] or 0
      if not whole(on) then return false, "amount" end
      if on > MAX_SPOT then return false, "spot" end
      total = total + on
    end
    if total <= 0 then return false, "empty" end
    if total > MAX_TABLE then return false, "table" end
    if total > Cs.money(s) then return false, "money" end
    return total
  end

  -- ------- a spin: decided here, shown by the window, paid when it has shown it
  local round = { n = 0, color = "green", index = 1, staked = 0, paid = 0 }
  local last = { n = 0, color = "green", index = 1, staked = 0, paid = 0, tickets = 0 }
  local held, banked, bankedTickets = false, false, 0
  function Ro.pending() return held and round or nil end
  function Ro.spin(s, bets)
    if held then return false, "busy" end
    local total, reason = check(s, bets)
    if not total then return false, reason end
    if not Cs.take(s, total) then return false, "money" end
    local n = Cs.rng(37) - 1
    round.n, round.color, round.index = n, Ro.colorOf(n), place[n]
    round.staked, round.paid = total, Ro.payout(bets, n)
    held, banked = true, false
    return true, round
  end
  -- (the held round paid and counted now, the ball still running: the game saving. Collect hands back the same)
  function Ro.bank(s)
    if not held or banked then return 0 end
    banked = true
    if round.paid > 0 then Cs.pay(s, round.paid) end
    bankedTickets = Cs.record("roulette", round.staked, round.paid) or 0
    return round.paid
  end
  function Ro.collect(s)
    if not held then return 0, 0 end
    Ro.bank(s)
    held, banked = false, false
    local tickets = bankedTickets
    last.n, last.color, last.index = round.n, round.color, round.index
    last.staked, last.paid, last.tickets = round.staked, round.paid, tickets
    Ro.result = last
    local h = Ro.history
    table.insert(h, 1, round.n)
    for i = #h, HISTORY + 1, -1 do h[i] = nil end
    return round.paid, tickets
  end
  function Ro.settle(s) return Ro.collect(s) end

  return Ro
end
