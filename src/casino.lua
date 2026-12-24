-- The Casino: what its tables share, and the tables' models. Rocket Slots (src/slots.lua) is one of its
-- games and keeps its own model; the others are made here from src/casino/<game>.lua, each handed this
-- table for the wallet, the dice and the counts.
--
--   Cs = casino(engine, deps)   deps: save (mod.save), load(path) -> a file's chunk result (a model's
--                               factory), slots (Sl: the tickets are its), port (the Game Boy games:
--                               src/gb/port.lua), pmd (src/pmd_data.lua), maxDex (151 | 251 | nil: all)
--   Cs.GAMES   { "slots", "roulette", "blackjack", "holdem", "race", "fight" } (the lobby's order)
--   Cs.CHIPS   { 1, 5, 10, 50, 100, 500, 1000 }: what a table's stake is counted in (R-Chips)
--   R-Chips: every table plays in them, never the player's Pokédollars. The Cage (src/cage.lua) changes one for
--   the other: 1 R-Chip = Cs.RATE (₽10); chips cashed back pay Cs.CUT (5%) less. The chips are kept in the save
--   (Cs.data().chips), so they rewind with it as the money they came from does.
--   Cs.money(s) -> the R-Chips held ; Cs.take(s, n) -> true | false (not enough: nothing taken) ; Cs.pay(s, n)
--       (s: the session, as it was when these were Pokédollars; nil: nothing)
--   Cs.cash(s) -> the player's Pokédollars ; Cs.takeCash(s, n) -> true | false ; Cs.payCash(s, n) (past the
--       wallet's ₽999,999 the rest goes where the game's own prize money goes: the Bank)
--   Cs.buyIn(s, chips) -> true, ₽ paid | false, "money"   chips bought at the rate
--   Cs.cashOut(s, chips) -> true, ₽ paid | false, "chips"   chips sold back, the cut kept (rounded down)
--   Cs.cashFor(chips) -> what cashing them out pays
--   The ledger: Cs.log(kind, game, chips, extra) one entry { t (os.time), kind, game, chips (+ / -), yen, tickets,
--       name } at the front of Cs.data().ledger (Cs.LEDGER at most); kinds "round" (Cs.record: a round's net
--       result), "buy" / "cash" (the Cage's cash), "trade" (valuables), "pawn" / "redeem" / "forfeit" (a pawned
--       Pokémon), "prize" (the Prize Vault: tickets spent), "gift" (Meowth's). Cs.ledger() -> the entries, newest first
--   Meowth's gifts: Cs.welcome(s, t) (Cs.WELCOME, once a save: his first tour's end) ; Cs.daily(s, t) (Cs.DAILY, the
--       lobby's first opening on a calendar day) -> the chips given, or 0 ; Cs.dayOf(t) -> yyyymmdd
--   Cs.rng(n) -> 1..n ; Cs.random() -> [0, 1)   (love.math's; a test swaps either)
--   Cards: a card is 1..52. Cs.rankOf(card) -> 2..14 (11 Jack, 12 Queen, 13 King, 14 Ace) ;
--       Cs.suitOf(card) -> 1 spades, 2 hearts, 3 diamonds, 4 clubs ; Cs.card(rank, suit) ;
--       Cs.shuffle(deck, decks) fills `deck` with `decks` (1) packs in a new order (Cs.rng) -> deck
--   Cs.record(game, staked, paid) -> tickets   one round's count (plays, staked, won, the best win), kept
--       in mod.save "casino"; a long shot's win gives Rocket Tickets (Cs.ticketsFor)
--   Cs.ticketsFor(staked, paid) -> n   10x the stake or more: 1 per 100 R-Chips staked; 30x or more: 2
--   Cs.stats(game) -> { plays, staked, won, best } ; Cs.tickets() -> the Rocket Tickets held
--   Cs.data() -> the kept table (a model keeps what must rewind with the save under its own name:
--       Cs.data().holdem ...) ; Cs.keep() writes it
--   Cs.speciesOf(dex) -> the game's species for a National Dex number, or nil (not on this game)
--   Cs.nameOf(dex) -> its name as shown ("Mr. Mime") ; Cs.has(dex) ; Cs.dexOf(species) -> its National Dex number
--   Cs.pmd -> the sprites' data (src/pmd_data.lua) or {}
--   Cs.roulette / Cs.blackjack / Cs.holdem / Cs.race / Cs.fight   the models (nil when a file is missing)
--   Cs.store (the save: a test swaps it)
--   Cs.settleAll(s, save) -> paid   for a save being written (save.writing: the event's save): each table's
--       decided round paid and counted now (its model's bank(s); the window's collect then pays nothing again),
--       a void round's stake given back; on Gen 3 the save's wallet set again from the session
--   Cs.hold(game, n) ; Cs.void(s, game) -> given back   a stake for a round still being played, kept in the save
--       (nil / 0: none); given back by a model that finds it with no round of its own (a save loaded)
--
-- A model is `return function(Cs, deps) ... return M end`. Money is taken when a round starts and paid
-- when it's settled; a model that shows its result later holds the win until the window collects it
-- (as Sl.collect), and settles by itself when the window closes mid-round. Such a model has bank(s) -> paid too:
-- the held win paid and counted at once, its collect later returning the same without paying it again
-- (Cs.settleAll).

local floor, max, min = math.floor, math.max, math.min

local MAX_MONEY = 999999
local MAX_CHIPS = 9999999
local RATE, CUT = 10, 0.05
local LEDGER = 50
-- (the save's casino table: 3 since R-Chips -- a table kept before it counted Pokédollars)
local VERSION = 3
local GAMES = { "slots", "roulette", "blackjack", "holdem", "race", "fight" }
local CHIPS = { 1, 5, 10, 50, 100, 500, 1000 }

return function(engine, deps)
  deps = deps or {}
  local Port = deps.port
  local Cs = { GAMES = GAMES, CHIPS = CHIPS, RATE = RATE, CUT = CUT, LEDGER = LEDGER, MAX_CHIPS = MAX_CHIPS,
               store = deps.save, pmd = deps.pmd or {} }

  -- ------- the dice
  function Cs.rng(n)
    local R = love and love.math and love.math.random
    return R and R(n) or math.random(n)
  end
  function Cs.random()
    local R = love and love.math and love.math.random
    return R and R() or math.random()
  end

  -- ------- cards
  function Cs.rankOf(card) return (card - 1) % 13 + 2 end
  function Cs.suitOf(card) return floor((card - 1) / 13) + 1 end
  function Cs.card(rank, suit) return (suit - 1) * 13 + rank - 1 end
  function Cs.shuffle(deck, decks)
    decks = decks or 1
    local n = 52 * decks
    for i = 1, n do deck[i] = (i - 1) % 52 + 1 end
    for i = #deck, n + 1, -1 do deck[i] = nil end
    for i = n, 2, -1 do
      local j = Cs.rng(i)
      deck[i], deck[j] = deck[j], deck[i]
    end
    return deck
  end

  -- ------- what's kept
  -- (a table kept before R-Chips counted Pokédollars: its counts, Hold'em's stack and pot, a held stake moved
  -- over at the rate -- the stack and pot rounded up, so nobody loses a Pokédollar to it; a stake held then is
  -- given back as the Pokédollars it was, `openYen`)
  local function moveToChips(d)
    for _, st in pairs(d.stats) do
      if type(st) == "table" then
        st.staked = floor((tonumber(st.staked) or 0) / RATE)
        st.won = floor((tonumber(st.won) or 0) / RATE)
        st.best = floor((tonumber(st.best) or 0) / RATE)
      end
    end
    local h = d.holdem
    if type(h) == "table" then
      if type(h.stack) == "number" then h.stack = math.ceil(h.stack / RATE) end
      if type(h.pot) == "number" then h.pot = math.ceil(h.pot / RATE) end
      if type(h.bought) == "number" then h.bought = math.ceil(h.bought / RATE) end
    end
    if type(d.open) == "table" then
      d.openYen, d.open = d.open, nil
    end
  end
  -- (read from the save each time, as it may have been loaded again; kept loose without one)
  local loose
  function Cs.data()
    local store = Cs.store
    local d = store and store:get("casino") or loose
    if type(d) ~= "table" then
      d = { stats = {}, chips = 0, v = VERSION }
      if store then store:set("casino", d) else loose = d end
    end
    if type(d.stats) ~= "table" then d.stats = {} end
    if d.v ~= VERSION then
      moveToChips(d)
      d.v = VERSION
    end
    if type(d.chips) ~= "number" then d.chips = 0 end
    return d
  end
  function Cs.keep()
    if Cs.store then Cs.store:set("casino", Cs.data()) end
  end

  -- ------- the player's Pokédollars (the Cage's side of the counter)
  function Cs.cash(s)
    if not s then return 0 end
    if Port then return tonumber(Port.money(s)) or 0 end
    return tonumber(s.money) or 0
  end
  function Cs.takeCash(s, n)
    n = max(0, floor(tonumber(n) or 0))
    if not s or Cs.cash(s) < n then return false end
    if Port then Port.setMoney(s, Cs.cash(s) - n) else s.money = Cs.cash(s) - n end
    return true
  end
  function Cs.payCash(s, n)
    n = max(0, floor(tonumber(n) or 0))
    if not s or n <= 0 then return end
    if Port then
      Port.pay(s, n)
    else
      local Prize = engine and engine("src.core.game3.battle.prize")
      if Prize and Prize.apply then Prize.apply(s, n) else s.money = min(MAX_MONEY, Cs.cash(s) + n) end
    end
  end

  -- ------- the R-Chips (what every table plays with)
  function Cs.money(s)
    if not s then return 0 end
    return max(0, floor(Cs.data().chips))
  end
  function Cs.take(s, n)
    n = max(0, floor(tonumber(n) or 0))
    if not s or Cs.money(s) < n then return false end
    local d = Cs.data()
    d.chips = d.chips - n
    Cs.keep()
    return true
  end
  function Cs.pay(s, n)
    n = max(0, floor(tonumber(n) or 0))
    if not s or n <= 0 then return end
    local d = Cs.data()
    d.chips = min(MAX_CHIPS, d.chips + n)
    Cs.keep()
  end

  -- ------- Meowth's gifts, on the house: WELCOME at the end of his first tour (once a save: d.welcomed), DAILY the
  -- first time the lobby opens on a day (d.giftDay, the device's calendar day; the welcome's day counts as given).
  -- Each in the Ledger as kind "gift", its game "welcome" / "daily". -> the chips given, or 0
  Cs.WELCOME, Cs.DAILY = 500, 100
  local function dayOf(t)
    local d = os.date("*t", tonumber(t) or os.time())
    return d.year * 10000 + d.month * 100 + d.day
  end
  Cs.dayOf = dayOf
  function Cs.welcome(s, t)
    local d = Cs.data()
    if not s or d.welcomed then return 0 end
    d.welcomed, d.giftDay = true, dayOf(t)
    Cs.pay(s, Cs.WELCOME)
    Cs.log("gift", "welcome", Cs.WELCOME)
    return Cs.WELCOME
  end
  function Cs.daily(s, t)
    local d = Cs.data()
    local day = dayOf(t)
    if not s or d.giftDay == day then return 0 end
    d.giftDay = day
    Cs.pay(s, Cs.DAILY)
    Cs.log("gift", "daily", Cs.DAILY)
    return Cs.DAILY
  end

  -- ------- the ledger
  function Cs.log(kind, game, chips, extra)
    local d = Cs.data()
    if type(d.ledger) ~= "table" then d.ledger = {} end
    local L = d.ledger
    local e = { t = os.time(), kind = kind, game = game, chips = floor(tonumber(chips) or 0) }
    if type(extra) == "table" then
      e.yen, e.tickets, e.name, e.dex, e.n = extra.yen, extra.tickets, extra.name, extra.dex, extra.n
    end
    table.insert(L, 1, e)
    for i = #L, LEDGER + 1, -1 do L[i] = nil end
    Cs.keep()
    return e
  end
  local EMPTY = {}
  function Cs.ledger()
    local L = Cs.data().ledger
    return type(L) == "table" and L or EMPTY
  end

  -- ------- buying chips, cashing them back
  function Cs.cashFor(chips)
    chips = max(0, floor(tonumber(chips) or 0))
    return floor(chips * RATE * (1 - CUT) + 1e-9)
  end
  function Cs.buyIn(s, chips)
    chips = max(0, floor(tonumber(chips) or 0))
    local yen = chips * RATE
    if not s or chips <= 0 then return false, "money" end
    if Cs.money(s) + chips > MAX_CHIPS then return false, "full" end
    if not Cs.takeCash(s, yen) then return false, "money" end
    Cs.pay(s, chips)
    Cs.log("buy", nil, chips, { yen = -yen })
    return true, yen
  end
  function Cs.cashOut(s, chips)
    chips = max(0, floor(tonumber(chips) or 0))
    if not s or chips <= 0 or not Cs.take(s, chips) then return false, "chips" end
    local yen = Cs.cashFor(chips)
    Cs.payCash(s, yen)
    Cs.log("cash", nil, -chips, { yen = yen })
    return true, yen
  end

  function Cs.ticketsFor(staked, paid)
    if staked <= 0 or paid < staked * 10 then return 0 end
    return floor(staked / 100) * (paid >= staked * 30 and 2 or 1)
  end
  function Cs.stats(game)
    local all = Cs.data().stats
    local st = all[game]
    if type(st) ~= "table" then
      st = { plays = 0, staked = 0, won = 0, best = 0 }
      all[game] = st
    end
    return st
  end
  function Cs.record(game, staked, paid)
    local st = Cs.stats(game)
    st.plays = (tonumber(st.plays) or 0) + 1
    st.staked = (tonumber(st.staked) or 0) + staked
    st.won = (tonumber(st.won) or 0) + paid
    if paid - staked > (tonumber(st.best) or 0) then st.best = paid - staked end
    Cs.keep()
    local t = Cs.ticketsFor(staked, paid)
    if t > 0 and deps.slots and deps.slots.addTickets then deps.slots.addTickets(t) else t = 0 end
    Cs.log("round", game, paid - staked, t > 0 and { tickets = t } or nil)
    return t
  end
  function Cs.tickets() return deps.slots and deps.slots.tickets and deps.slots.tickets() or 0 end

  -- ------- a round open while the game saves
  -- (a stake out of the wallet for a round the player is still playing, kept beside the counts: a save written
  -- then and loaded has no round to finish, and the model that finds it there with no round of its own gives it
  -- back -- the round void, not lost)
  function Cs.hold(game, n)
    local d = Cs.data()
    if type(d.open) ~= "table" then
      if not n or n <= 0 then return end
      d.open = {}
    end
    d.open[game] = (n and n > 0) and n or nil
    Cs.keep()
  end
  function Cs.void(s, game)
    local d = Cs.data()
    -- (a stake held before R-Chips: given back as the Pokédollars it was)
    local y = type(d.openYen) == "table" and d.openYen or nil
    if y and y[game] ~= nil and s then
      local n = max(0, floor(tonumber(y[game]) or 0))
      y[game] = nil
      if next(y) == nil then d.openYen = nil end
      Cs.keep()
      if n > 0 then Cs.payCash(s, n) end
    end
    local o = type(d.open) == "table" and d.open or nil
    if not o or o[game] == nil then return 0 end
    local n = max(0, floor(tonumber(o[game]) or 0))
    o[game] = nil
    Cs.keep()
    if n > 0 then Cs.pay(s, n) end
    return n
  end
  -- every table's round settled for a save being written: a round already decided (a spin, a hand the dealer
  -- has played, a race, a bout, Rocket Slots' reels) is paid and counted now -- the window still shows it as it
  -- goes, and its collect hands back the same and pays nothing again; a stake held for a round the save had no
  -- way to finish is given back. A hand still being played (Blackjack's, Hold'em's) isn't taken from the player:
  -- its stake is in the save already (Cs.hold, Hold'em's `pot`), void when that save is loaded. `save`: the table
  -- being written; on Gen 3 it was made from the session before the event, so its wallet is set again here.
  -- -> what was paid. Safe at any time; nothing open, nothing done.
  function Cs.settleAll(s, save)
    if not s then return 0 end
    local paid = 0
    local function bank(m)
      if type(m) ~= "table" or type(m.bank) ~= "function" then return end
      local ok, n = pcall(m.bank, s)
      if ok and type(n) == "number" then paid = paid + n
      elseif not ok and deps.log then deps.log("casino: a round wasn't settled (%s)", tostring(n)) end
    end
    bank(deps.slots)
    for i = 2, #GAMES do bank(Cs[GAMES[i]]) end
    if not Port and type(save) == "table" and save ~= s and save.money ~= nil then save.money = Cs.cash(s) end
    return paid
  end

  -- ------- Pokémon: the game's species for a National Dex number, its name as the game writes it
  local speciesFor, nameFor = {}, {}
  local titled = deps.titled or tostring
  function Cs.speciesOf(dex)
    local sp = speciesFor[dex]
    if sp == nil then
      sp = false
      if not deps.maxDex or dex <= deps.maxDex then
        if Port then
          local ok, got = pcall(Port.species, dex)
          sp = ok and got or false
        else
          local P = engine and engine("src.core.game3.pokemon")
          local ok, got = pcall(P and P.speciesFromNational or error, dex)
          sp = ok and got or false
        end
      end
      speciesFor[dex] = sp
    end
    return sp or nil
  end
  function Cs.has(dex) return Cs.speciesOf(dex) ~= nil end
  -- (a species' dex number: its fighter's sprite, by the Dojo)
  local dexFor = {}
  function Cs.dexOf(sp)
    sp = tonumber(sp)
    if not sp then return nil end
    local dex = dexFor[sp]
    if dex == nil then
      local ok, got
      if Port then ok, got = pcall(Port.dex, sp)
      else
        local P = engine and engine("src.core.game3.pokemon")
        ok, got = pcall(P and P.national or error, sp)
      end
      dex = ok and tonumber(got) or false
      dexFor[sp] = dex
    end
    return dex or nil
  end
  function Cs.nameOf(dex)
    local name = nameFor[dex]
    if name == nil then
      local sp = Cs.speciesOf(dex)
      name = false
      if sp then
        local ok, got
        if Port then
          ok, got = pcall(Port.name, sp)
        else
          local P = engine and engine("src.core.game3.pokemon")
          ok, got = pcall(P and P.name or error, sp)
        end
        if ok and type(got) == "string" and got ~= "" then name = titled(got) end
      end
      nameFor[dex] = name
    end
    return name or ("No. " .. tostring(dex))
  end

  -- (Volt Switch Slots plays from the same R-Chips)
  if deps.slots then deps.slots.wallet = Cs end

  -- ------- the tables
  for i = 2, #GAMES do
    local id = GAMES[i]
    local make = deps.load and deps.load("src/casino/" .. id .. ".lua")
    if type(make) == "function" then
      local ok, model = pcall(make, Cs, deps)
      if ok and type(model) == "table" then Cs[id] = model
      elseif deps.log then deps.log("casino: %s didn't start (%s)", id, tostring(model)) end
    end
  end

  return Cs
end
