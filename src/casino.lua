-- The Casino: what its tables share, and the tables' models. Rocket Slots (src/slots.lua) is one of its
-- games and keeps its own model; the others are made here from src/casino/<game>.lua, each handed this
-- table for the wallet, the dice and the counts.
--
--   Cs = casino(engine, deps)   deps: save (mod.save), load(path) -> a file's chunk result (a model's
--                               factory), slots (Sl: the tickets are its), port (the Game Boy games:
--                               src/gb/port.lua), pmd (src/pmd_data.lua), maxDex (151 | 251 | nil: all)
--   Cs.GAMES   { "slots", "roulette", "blackjack", "holdem", "race", "fight" } (the lobby's order)
--   Cs.CHIPS   { 100, 500, 1000, 5000, 10000 }: what a table's stake is counted in
--   Cs.money(s) ; Cs.take(s, n) -> true | false (not enough: nothing taken) ; Cs.pay(s, n) (past the
--       wallet's ₽999,999 the rest goes where the game's own prize money goes: the Bank)
--   Cs.rng(n) -> 1..n ; Cs.random() -> [0, 1)   (love.math's; a test swaps either)
--   Cards: a card is 1..52. Cs.rankOf(card) -> 2..14 (11 Jack, 12 Queen, 13 King, 14 Ace) ;
--       Cs.suitOf(card) -> 1 spades, 2 hearts, 3 diamonds, 4 clubs ; Cs.card(rank, suit) ;
--       Cs.shuffle(deck, decks) fills `deck` with `decks` (1) packs in a new order (Cs.rng) -> deck
--   Cs.record(game, staked, paid) -> tickets   one round's count (plays, staked, won, the best win), kept
--       in mod.save "casino"; a long shot's win gives Rocket Tickets (Cs.ticketsFor)
--   Cs.ticketsFor(staked, paid) -> n   10x the stake or more: 1 per ₽1,000 staked; 30x or more: 2
--   Cs.stats(game) -> { plays, staked, won, best } ; Cs.tickets() -> the Rocket Tickets held
--   Cs.data() -> the kept table (a model keeps what must rewind with the save under its own name:
--       Cs.data().holdem ...) ; Cs.keep() writes it
--   Cs.speciesOf(dex) -> the game's species for a National Dex number, or nil (not on this game)
--   Cs.nameOf(dex) -> its name as shown ("Mr. Mime") ; Cs.has(dex)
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
local GAMES = { "slots", "roulette", "blackjack", "holdem", "race", "fight" }
local CHIPS = { 10, 50, 100, 500, 1000, 5000, 10000 }

return function(engine, deps)
  deps = deps or {}
  local Port = deps.port
  local Cs = { GAMES = GAMES, CHIPS = CHIPS, store = deps.save, pmd = deps.pmd or {} }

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

  -- ------- the wallet
  function Cs.money(s)
    if not s then return 0 end
    if Port then return tonumber(Port.money(s)) or 0 end
    return tonumber(s.money) or 0
  end
  function Cs.take(s, n)
    n = max(0, floor(tonumber(n) or 0))
    if not s or Cs.money(s) < n then return false end
    if Port then Port.setMoney(s, Cs.money(s) - n) else s.money = Cs.money(s) - n end
    return true
  end
  function Cs.pay(s, n)
    n = max(0, floor(tonumber(n) or 0))
    if not s or n <= 0 then return end
    if Port then
      Port.pay(s, n)
    else
      local Prize = engine and engine("src.core.game3.battle.prize")
      if Prize and Prize.apply then Prize.apply(s, n) else s.money = min(MAX_MONEY, Cs.money(s) + n) end
    end
  end

  -- ------- what's kept
  -- (read from the save each time, as it may have been loaded again; kept loose without one)
  local loose
  function Cs.data()
    local store = Cs.store
    local d = store and store:get("casino") or loose
    if type(d) ~= "table" then
      d = { stats = {} }
      if store then store:set("casino", d) else loose = d end
    end
    if type(d.stats) ~= "table" then d.stats = {} end
    return d
  end
  function Cs.keep()
    if Cs.store then Cs.store:set("casino", Cs.data()) end
  end

  function Cs.ticketsFor(staked, paid)
    if staked <= 0 or paid < staked * 10 then return 0 end
    return floor(staked / 1000) * (paid >= staked * 30 and 2 or 1)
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
    if not Port and type(save) == "table" and save ~= s and save.money ~= nil then save.money = Cs.money(s) end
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
