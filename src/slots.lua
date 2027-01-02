-- Volt Switch Slots (once Rocket Slots), the model behind the Casino's slot machine: a five-reel video slot played with
-- R-Chips (the Casino's wallet, Sl.wallet: src/casino.lua hands itself over; without it, the money), and a prize
-- corner. 1, 5, 10 or 20 lines are played, the bet on each; a line pays for three, four or five of
-- a kind from the left. Ditto is wild (it stands in for anything but Bonus; reels 2 to 4 only). Bonus
-- counts anywhere on the reels: three or more pay on the whole bet and give free spins, whose wins are
-- tripled and which can give more. The rarer wins drop Rocket Tickets too, which the prize corner
-- trades for TMs, rare items and a few Pokémon. The outcome is drawn when the spin starts (stopping
-- the reels is only shown). Tickets, free spins and the machine's counts are kept in the save
-- (mod.save "slots"), so they rewind with the money they came from.
--
--   Sl = slots(engine, deps)   deps: save (mod.save), rng(n) -> 1..n, eventRng(n) -> 1..n, badges(s) -> 0..8
--   Sl.BETS { 1, 2, 5, 10, 20, 50, 100 } (R-Chips a line)   Sl.SYMBOLS   Sl.REELS (five strips of symbol numbers)
--   Sl.WILD, Sl.BONUS, Sl.ROCKET   Sl.PAYS[sym] = { x = { 3, 4, 5 of a kind: × the bet }, t = { tickets for each 5 chips bet } } (a smaller
--       bet's share kept in the save as `bits`, chips of bet, and counted with the next win: no ticket is lost to rounding)
--   Sl.wallet   { money(s), take(s, n), pay(s, n), log(kind, game, chips, extra) } (the Casino's: src/casino.lua)
--   Sl.BONUS_PAY[n], Sl.FREE[n] (n Bonus: × the whole bet, free spins)   Sl.FREE_MULT
--   Sl.LINES (each line's row on each reel: -1 top, 0 middle, 1 bottom)   Sl.LINE_SETS { 1, 5, 10, 20 }
--   Sl.at(r, stop, row) -> the symbol on reel r at that row when it stops at `stop`
--   Sl.payout(a, b, c, d, e) -> × the bet, tickets per 5 chips, jackpot, the symbol, how many (the line)
--   Sl.linePay(a, b, c, d, e) -> the same on the grid: with wilds in front (a Volt Switch's reel) they stand for the
--       first symbol after them, or pay as Rotoms by themselves, whichever is more
--   Sl.bonusOn(stops) -> how many Bonus show
--   Sl.spin(s, level, lines) -> true, result | false, "money"   (the bet × the lines taken, nothing on
--       a free spin, which keeps the bet that won it; the win held back until Sl.collect(s), when the
--       reels have stopped, so the money doesn't tell before)
--       result = { stops = { 1..30 x5 }, level, lines, won = { × per line } x20, count = { how many in
--       a row } x20, sym = { the line's symbol } x20, symbol (the best paid), scatters, free (a free
--       spin), mult, freeAdded, pays, tickets, jackpot, freeTotal (the last free spin: what they won) }
--       and, with Rotom's events: grid0 / grid = { { top, middle, bottom } x5 } (what the reels land on -- the stops,
--       the frozen cells over them -- and what they show after the event: the pays are counted on `grid`),
--       base (what the spin would have paid without its event), event (false | "nudge" | "charge" | "volt" | "mow" |
--       "wash" | "heat" | "wind" | "cold"), ev (the event's details: below), volt (a Volt Switch's respin: its own
--       stops, grid0, grid, wild = { reel }, switched, won / count / sym, scatters, symbol, pays), charge (the symbol paying
--       double this spin, or false), chargeLeft, heat (the Hot Streak's × on this spin; 1 without), heatNext (its ×
--       for the next spin; 0: over), heatLeft, frozen = { 15 cells: frozen during this spin }, coldLeft
--   Sl.collect(s) -> pays, tickets (the held win, paid once; 0, 0 without one) ; Sl.result (the last)
--   Sl.bank(s) -> pays   the held win paid and counted at once (the game saving: the Casino's Cs.settleAll);
--       Sl.collect then returns the same and pays nothing again
--   Sl.cheat() (the window's code: Sl.CHEAT_SPINS free spins on the next spin, for this run) ; Sl.cheatArmed()
--   Sl.freeState() -> { left, level, lines, total } | nil
--   Rotom's events (at most one a spin, chosen as it starts and played back by the window; their dice are
--   Sl.eventRng(n) -> 1..n, never Sl.rng: a spin's five stops stay five). What's kept is in the save beside the free
--   spins: Sl.charged() -> { sym, left } | nil ; Sl.heat() -> { mult, left } | nil ; Sl.cold() -> { left, cells =
--   { 15: a symbol or 0 } } | nil. Sl.RATE[event] = { chances in 10,000 spins where it can happen, by the lines
--   played: 1 | 5 | 10 | 20 } (twice that in free spins); Sl.EVENTS their order on the dice.
--   Sl.forceEvent(kind | nil) (tests, the preview: the next spin where it can happen has it)
--     nudge  a reel one stop up or down would pay more (no Bonus moved): one of those ways, any of them, is pushed.
--            ev.reel, ev.dir, ev.stop
--     charge any spin, none running: one of the six better symbols (never cherries or Poké Balls) pays double for
--            Sl.CHARGE_SPINS spins, this one the first. ev.sym
--     volt   any spin: after it, a respin of its own (stops from the events' dice): Rotom takes one of the three
--            middle reels (volt.switched), which turns wild whole, as does any of them a Rotom lands on (then it
--            takes none); paid on top of the spin's own
--     mow    a losing spin: 1 to 3 of the lines played, every cell on them spun again. ev.n, ev.lines[1..3]
--     wash   a line one or two cells short of three in a row (its first symbol, then something else on reel 2,
--            reel 3 or both; not frozen, not a Bonus, not part of a win): one of those lines, the cells that don't
--            fit coming out its symbol at 1 in 2, else whatever the reel gives. ev.line, ev.sym, ev.n,
--            ev.reels[1..2], ev.hit[1..2]
--     heat   any spin, none running: Sl.HEAT_SPINS spins, this one the first, a win × 2, each win after another one
--            more (Sl.HEAT_MAX at most), a loss one less (never under 2)
--     wind   a losing spin: the low symbols (cherries, Poké Balls) blown off, the rest dropping, new ones falling in;
--            up to Sl.GUSTS times, stopping at a win. ev.gusts, ev.g[k] (the grid after gust k), ev.blown[k][cell],
--            ev.fall[k][cell] (rows it fell)
--     cold   a Wild or a Rotom shows, none frozen: those cells stay for the next Sl.COLD_SPINS spins. ev.cells[cell]
--     (a cell's number: (reel - 1) * 3 + row, rows 1 top .. 3 bottom)
--   Sl.speciesOf(symbol) -> the engine's species for a Pokémon symbol (kept)
--   Sl.prizes() -> { { kind = "item" | "mon", id, cost, name, level } ... }   (made once)
--   Sl.redeem(s, i) -> true, where ("bag" | "party" | "pc") | false, reason
--   Sl.tickets() ; Sl.addTickets(n) ; Sl.stats() -> { spins, bet, won, jackpots }
--   reasons: lang/*.lua "reason.slots.<reason>" ("money" | "tickets" | "bag_full" | "no_room" | "unavailable")
--   deps.port (the Game Boy games: src/gb/port.lua -- the wallet, the Bag, the Pokémon) with deps.prizes (their
--   prize corner: { kind = "item", id = "NUGGET", cost } | { kind = "mon", dex, cost })
--   deps.moveNum(name) -> a move's number the game's constants don't have (WoobleDex's newer moves: "NIGHT_SLASH")
--   deps.origin (src/origin.lua: where a prize Pokémon is from, on Gen 3)
--   deps.battleBond() -> WoobleDex's exports.abilities.giveBattleBond, or nil (no Ash-Greninja without it)

local floor, max, min = math.floor, math.max, math.min

local MAX_MONEY = 999999

-- the symbols, commonest to rarest: what's drawn on the reel (a picture the window draws itself -- `art`:
-- cherries, a gem, a 7 --, an item's picture, a Pokémon's icon by its National Dex number, or the Rocket R),
-- then the wild and the Bonus. Each its own shape and colour: four Balls in a row were hard to tell apart
local SYMBOLS = {
  { art = "cherry" }, { item = 4 }, { art = "gem" }, { item = 68 }, { dex = 25 }, { dex = 52 }, { art = "seven" },
  { rocket = true }, { dex = 132, wild = true }, { bonus = true },
}
local ROCKET, WILD, BONUS = 8, 9, 10
-- three, four, five of a kind from the left: × the bet, and tickets for every 5 chips bet (₽50 before R-Chips)
local PAYS = {
  { x = { 4, 10, 25 }, t = { 0, 0, 1 } }, { x = { 5, 15, 45 }, t = { 0, 0, 2 } },
  { x = { 8, 25, 90 }, t = { 0, 1, 3 } }, { x = { 12, 50, 150 }, t = { 0, 1, 5 } },
  { x = { 20, 75, 250 }, t = { 1, 2, 8 } }, { x = { 30, 125, 500 }, t = { 1, 3, 12 } },
  { x = { 50, 250, 1000 }, t = { 2, 6, 25 } }, { x = { 60, 300, 2500 }, t = { 3, 15, 100 } },
}
-- n Bonus anywhere: × the whole bet, and free spins; a free spin's wins are tripled
local BONUS_PAY = { [3] = 2, [4] = 10, [5] = 50 }
local FREE = { [3] = 12, [4] = 18, [5] = 30 }
local FREE_MULT = 3
-- each reel: thirty stops in its own order. Over the rules' return (tests walk every combination):
-- 68.7% from the lines, 2.1% Bonus pays, 25.1% free spins = 95.9%
local REELS = {
  { 2, 8, 1, 7, 4, 2, 3, 1, 4, 3, 5, 4, 5, 2, 1, 3, 10, 1, 6, 2, 1, 3, 1, 2, 3, 2, 1, 8, 2, 1 },
  { 1, 2, 1, 2, 4, 1, 5, 4, 6, 1, 10, 4, 3, 2, 3, 9, 1, 3, 2, 3, 7, 1, 3, 2, 8, 1, 2, 9, 1, 5 },
  { 1, 5, 4, 6, 2, 6, 7, 9, 1, 4, 1, 3, 2, 3, 2, 1, 8, 3, 2, 4, 5, 9, 1, 3, 1, 10, 1, 2, 1, 2 },
  { 1, 5, 2, 1, 4, 9, 6, 4, 1, 2, 1, 2, 3, 9, 1, 4, 8, 1, 2, 3, 2, 3, 2, 1, 3, 5, 10, 1, 3, 7 },
  { 3, 4, 1, 2, 1, 2, 4, 1, 2, 1, 3, 8, 6, 1, 2, 5, 1, 3, 8, 3, 1, 5, 4, 3, 7, 2, 1, 10, 1, 2 },
}
local BETS = { 1, 2, 5, 10, 20, 50, 100 }
local TICKET_BET = 5
-- (the bets before ₽10 / ₽20 / ₽200 came, 2026-12-10: a free spin kept then carries its bet's place in them)
local OLD_BETS = { 3, 4, 6, 7 }
-- the twenty lines (rows on reels 1 to 5)
local LINES = {
  { 0, 0, 0, 0, 0 }, { -1, -1, -1, -1, -1 }, { 1, 1, 1, 1, 1 }, { -1, 0, 1, 0, -1 }, { 1, 0, -1, 0, 1 },
  { 0, -1, -1, -1, 0 }, { 0, 1, 1, 1, 0 }, { -1, -1, 0, 1, 1 }, { 1, 1, 0, -1, -1 }, { 0, 1, 0, -1, 0 },
  { 0, -1, 0, 1, 0 }, { -1, 0, 0, 0, -1 }, { 1, 0, 0, 0, 1 }, { -1, 0, -1, 0, -1 }, { 1, 0, 1, 0, 1 },
  { 0, 0, -1, 0, 0 }, { 0, 0, 1, 0, 0 }, { -1, -1, 1, -1, -1 }, { 1, 1, -1, 1, 1 }, { -1, 1, -1, 1, -1 },
}
local LINE_SETS = { 1, 5, 10, 20 }
local NREELS = #REELS

-- Rotom's events: their order on the dice, and each one's chances in 10,000 spins where it can happen, by the lines
-- played (1 | 5 | 10 | 20: a line's events are worth more of a small bet, so they come less often there). Tuned by
-- long simulations (40 million paid spins a column; tests/casino/slots.lua measures it again): each event's share of
-- the return is about nudge 0.5%, charge 0.5%, volt 0.75%, mow 0.5%, wash 0.5%, heat 0.45%, wind 0.3%, cold 0.4% --
-- the machine's own 95.9% and these make about 99.85%, whatever the lines
local EVENTS = { "nudge", "charge", "volt", "mow", "wash", "heat", "wind", "cold" }
local RATE = {
  nudge = { 9, 15, 24, 35 }, charge = { 63, 65, 66, 66 }, volt = { 13, 13, 13, 13 },
  mow = { 38, 55, 83, 128 }, wash = { 4, 15, 26, 37 }, heat = { 9, 8, 6, 5 },
  wind = { 5, 9, 15, 29 }, cold = { 9, 9, 9, 9 },
}
local DICE = 10000
local CHARGE_SPINS, HEAT_SPINS, HEAT_MAX, COLD_SPINS, GUSTS = 10, 4, 5, 3, 3
local LOW = 2                        -- (the low symbols: cherries and Poké Balls, 1 and 2)
local NCELLS = NREELS * 3

-- the prize corner: items by id, Pokémon by National Dex number; tickets each
local PRIZES = {
  { kind = "item", id = 110, cost = 5 }, { kind = "item", id = 68, cost = 8 }, { kind = "item", id = 69, cost = 12 },
  { kind = "mon", dex = 63, cost = 20 }, { kind = "mon", dex = 35, cost = 20 },
  { kind = "item", id = 301, cost = 30 }, { kind = "item", id = 312, cost = 30 }, { kind = "item", id = 323, cost = 30 },
  { kind = "item", id = 314, cost = 40 }, { kind = "mon", dex = 123, cost = 45 }, { kind = "mon", dex = 127, cost = 45 },
  { kind = "item", id = 303, cost = 50 }, { kind = "mon", dex = 147, cost = 75 }, { kind = "mon", dex = 137, cost = 100 },
  { kind = "item", id = 1, cost = 300 },
}

-- the limited prizes (src/slots.lua's "limited" section). The specials: each game's event tickets (the
-- flags the game's own distribution sets: the ferry's first; where the harbor is), and event Pokémon as
-- they were given out (OT, ID, level, moves, held item; Serebii's event pages)
local LILYCOVE, VERMILION = "slots.harbor.lilycove", "slots.harbor.vermilion"
local SPECIALS = {
  { key = "eon", cost = 250, ticket = { item = "ITEM_EON_TICKET", where = { all = LILYCOVE },
    flags = { emerald = { "FLAG_ENABLE_SHIP_SOUTHERN_ISLAND" }, ruby = { "FLAG_SYS_HAS_EON_TICKET" },
              sapphire = { "FLAG_SYS_HAS_EON_TICKET" } } } },
  { key = "mystic", cost = 250, ticket = { item = "ITEM_MYSTIC_TICKET", where = { emerald = LILYCOVE, all = VERMILION },
    flags = { emerald = { "FLAG_ENABLE_SHIP_NAVEL_ROCK", "FLAG_RECEIVED_MYSTIC_TICKET" },
              firered = { "FLAG_ENABLE_SHIP_NAVEL_ROCK", "FLAG_RECEIVED_MYSTIC_TICKET" },
              leafgreen = { "FLAG_ENABLE_SHIP_NAVEL_ROCK", "FLAG_RECEIVED_MYSTIC_TICKET" } } } },
  { key = "aurora", cost = 250, ticket = { item = "ITEM_AURORA_TICKET", where = { emerald = LILYCOVE, all = VERMILION },
    flags = { emerald = { "FLAG_ENABLE_SHIP_BIRTH_ISLAND", "FLAG_RECEIVED_AURORA_TICKET" },
              firered = { "FLAG_ENABLE_SHIP_BIRTH_ISLAND", "FLAG_RECEIVED_AURORA_TICKET" },
              leafgreen = { "FLAG_ENABLE_SHIP_BIRTH_ISLAND", "FLAG_RECEIVED_AURORA_TICKET" } } } },
  { key = "oldSeaMap", cost = 250, ticket = { item = "ITEM_OLD_SEA_MAP", where = { all = LILYCOVE },
    flags = { emerald = { "FLAG_ENABLE_SHIP_FARAWAY_ISLAND", "FLAG_RECEIVED_OLD_SEA_MAP" } } } },
  { key = "auraMew", cost = 400, dex = 151, ot = "Aura", id = 20078, level = 10, fateful = true, moves = { "POUND", "TRANSFORM" } },
  -- (seeds: its cartridges gave out a few hundred Mew, over and over; these are eight of them, src/origin.lua)
  { key = "mystryMew", cost = 400, dex = 151, ot = "MYSTRY", id = 6930, level = 10, fateful = true, moves = { "POUND", "TRANSFORM" },
    seeds = { 0x0095EBBA, 0x077B5585, 0x0F0A2FE1, 0x1C565650, 0x246CFF43, 0x2BE27122, 0x344660BE, 0x369F3CC8 } },
  { key = "spaceDeoxys", cost = 500, dex = 386, ot = "SPACE C", id = 10, level = 70, fateful = true,
    moves = { "COSMIC_POWER", "RECOVER", "PSYCHO_BOOST", "HYPER_BEAM" } },
  { key = "doelDeoxys", cost = 500, dex = 386, ot = "DOEL", id = 28606, level = 70, fateful = true,
    moves = { "COSMIC_POWER", "RECOVER", "PSYCHO_BOOST", "HYPER_BEAM" } },
  -- Ash-Greninja, as the Sun / Moon Special Demo gave it (2016): OT Ash, ID 131017 (a newer game's six digits: the
  -- trainer ID 65481 with secret ID 1), Lv. 36, male, Battle Bond, a Poké Ball, any nature, IVs not fixed. Only with
  -- WoobleDex (Greninja, its newer moves, Battle Bond: `battleBond`)
  { key = "ashGreninja", cost = 600, dex = 658, ot = "Ash", id = 65481, sid = 1, shownId = "131017", level = 36,
    fateful = true, gender = "M", battleBond = true, moves = { "WATER_SHURIKEN", "AERIAL_ACE", "DOUBLE_TEAM", "NIGHT_SLASH" } },
}
-- the 10th Anniversary ("10 ANIV", ID 00010, level 70) Pokémon, each with its own moves and item
local function aniv(dex, item, a, b, c, d)
  return { key = "aniv" .. dex, cost = 350, dex = dex, ot = "10 ANIV", id = 10, level = 70, item = item, moves = { a, b, c, d } }
end
local ANIV = {
  aniv(145, nil, "AGILITY", "DETECT", "DRILL_PECK", "CHARGE"),
  aniv(197, nil, "FAINT_ATTACK", "MEAN_LOOK", "SCREECH", "MOONLIGHT"),
  aniv(248, nil, "THRASH", "SCARY_FACE", "CRUNCH", "EARTHQUAKE"),
  aniv(157, nil, "QUICK_ATTACK", "FLAME_WHEEL", "SWIFT", "FLAMETHROWER"),
  aniv(245, nil, "GUST", "AURORA_BEAM", "MIST", "MIRROR_COAT"),
  aniv(243, nil, "QUICK_ATTACK", "SPARK", "REFLECT", "CRUNCH"),
  aniv(25, "LIGHT_BALL", "THUNDERBOLT", "THUNDER", "LIGHT_SCREEN", "AGILITY"),
  aniv(146, nil, "AGILITY", "ENDURE", "FLAMETHROWER", "SAFEGUARD"),
  aniv(381, "SOUL_DEW", "LUSTER_PURGE", "PSYCHIC", "RECOVER", "DRAGON_DANCE"),
  aniv(380, "SOUL_DEW", "MIST_BALL", "PSYCHIC", "RECOVER", "CHARM"),
  aniv(196, nil, "PSYBEAM", "PSYCH_UP", "PSYCHIC", "MORNING_SUN"),
  aniv(244, nil, "FIRE_SPIN", "STOMP", "FLAMETHROWER", "SWAGGER"),
  aniv(149, nil, "AGILITY", "SAFEGUARD", "WING_ATTACK", "OUTRAGE"),
  aniv(6, nil, "WING_ATTACK", "SLASH", "DRAGON_RAGE", "FIRE_SPIN"),
  aniv(1, nil, "SWEET_SCENT", "GROWTH", "SOLAR_BEAM", "SYNTHESIS"),
  aniv(257, nil, "BLAZE_KICK", "SLASH", "MIRROR_MOVE", "SKY_UPPERCUT"),
  aniv(9, nil, "PROTECT", "RAIN_DANCE", "SKULL_BASH", "HYDRO_PUMP"),
  aniv(144, nil, "AGILITY", "MIND_READER", "ICE_BEAM", "REFLECT"),
  aniv(65, nil, "FUTURE_SIGHT", "CALM_MIND", "PSYCHIC", "TRICK"),
  aniv(359, nil, "DOUBLE_TEAM", "SLASH", "FUTURE_SIGHT", "PERISH_SONG"),
}
-- sought-after Pokémon (at the prize corner's level) and held items, a new one each day
local HIGH_MONS = {
  { key = "m371", dex = 371, cost = 175 }, { key = "m374", dex = 374, cost = 175 }, { key = "m246", dex = 246, cost = 175 },
  { key = "m131", dex = 131, cost = 150 }, { key = "m143", dex = 143, cost = 150 }, { key = "m142", dex = 142, cost = 150 },
  { key = "m133", dex = 133, cost = 125 }, { key = "m359", dex = 359, cost = 125 }, { key = "m349", dex = 349, cost = 125 },
  { key = "m113", dex = 113, cost = 125 }, { key = "m175", dex = 175, cost = 125 },
  { key = "m1", dex = 1, cost = 150 }, { key = "m4", dex = 4, cost = 150 }, { key = "m7", dex = 7, cost = 150 },
  { key = "m152", dex = 152, cost = 150 }, { key = "m155", dex = 155, cost = 150 }, { key = "m158", dex = 158, cost = 150 },
  { key = "m252", dex = 252, cost = 150 }, { key = "m255", dex = 255, cost = 150 }, { key = "m258", dex = 258, cost = 150 },
}
local HIGH_ITEMS = {
  { key = "leftovers", id = "ITEM_LEFTOVERS", cost = 125 }, { key = "luckyEgg", id = "ITEM_LUCKY_EGG", cost = 125 },
  { key = "choiceBand", id = "ITEM_CHOICE_BAND", cost = 150 }, { key = "shellBell", id = "ITEM_SHELL_BELL", cost = 100 },
  { key = "focusBand", id = "ITEM_FOCUS_BAND", cost = 100 }, { key = "scopeLens", id = "ITEM_SCOPE_LENS", cost = 75 },
  { key = "amuletCoin", id = "ITEM_AMULET_COIN", cost = 100 }, { key = "expShare", id = "ITEM_EXP_SHARE", cost = 100 },
  { key = "kingsRock", id = "ITEM_KINGS_ROCK", cost = 75 }, { key = "quickClaw", id = "ITEM_QUICK_CLAW", cost = 75 },
  { key = "brightPowder", id = "ITEM_BRIGHT_POWDER", cost = 75 }, { key = "ppMax", id = "ITEM_PP_MAX", cost = 60 },
  { key = "sacredAsh", id = "ITEM_SACRED_ASH", cost = 150 },
}
local HIGH_ITEMS_GB = {
  { key = "leftovers", id = "LEFTOVERS", cost = 125 }, { key = "luckyEgg", id = "LUCKY_EGG", cost = 125 },
  { key = "amuletCoin", id = "AMULET_COIN", cost = 100 }, { key = "expShare", id = "EXP_SHARE", cost = 100 },
  { key = "kingsRock", id = "KINGS_ROCK", cost = 75 }, { key = "quickClaw", id = "QUICK_CLAW", cost = 75 },
  { key = "scopeLens", id = "SCOPE_LENS", cost = 75 }, { key = "focusBand", id = "FOCUS_BAND", cost = 100 },
  { key = "expAll", id = "EXP_ALL", cost = 125 }, { key = "ppUp", id = "PP_UP", cost = 50 },
  { key = "maxElixer", id = "MAX_ELIXER", cost = 75 },
}

return function(engine, deps)
  deps = deps or {}
  local Sl = { BETS = BETS, SYMBOLS = SYMBOLS, REELS = REELS, PAYS = PAYS, ROCKET = ROCKET, WILD = WILD, BONUS = BONUS,
               BONUS_PAY = BONUS_PAY, FREE = FREE, FREE_MULT = FREE_MULT,
               LINES = LINES, LINE_SETS = LINE_SETS, store = deps.save, rng = deps.rng, eventRng = deps.eventRng,
               EVENTS = EVENTS, RATE = RATE, CHARGE_SPINS = CHARGE_SPINS, HEAT_SPINS = HEAT_SPINS, HEAT_MAX = HEAT_MAX,
               COLD_SPINS = COLD_SPINS, GUSTS = GUSTS, LOW = LOW,
               SPECIALS = SPECIALS, ANIV = ANIV, HIGH_MONS = HIGH_MONS, HIGH_ITEMS = HIGH_ITEMS, HIGH_ITEMS_GB = HIGH_ITEMS_GB,
               -- (tests: moveNum / battleBond stood in for)
               deps = deps }

  local loose
  local function data()
    local store = Sl.store
    local d = store and store:get("slots") or loose
    if type(d) ~= "table" then
      d = { tickets = 0, stats = { spins = 0, bet = 0, won = 0, jackpots = 0 } }
      if store then store:set("slots", d) else loose = d end
    end
    d.tickets = tonumber(d.tickets) or 0
    d.stats = d.stats or { spins = 0, bet = 0, won = 0, jackpots = 0 }
    -- (kept before the bets' new steps: free spins' bet moved to its place among them)
    if d.v ~= 2 and d.v ~= 3 then
      if type(d.free) == "table" then d.free.level = OLD_BETS[tonumber(d.free.level) or 1] or 3 end
      d.v = 2
    end
    -- (kept before R-Chips: the counts and a ticket's share in Pokédollars, now in chips; free spins keep their
    -- bet's step)
    if d.v == 2 then
      local sd = d.stats
      sd.bet = floor((tonumber(sd.bet) or 0) / 10)
      sd.won = floor((tonumber(sd.won) or 0) / 10)
      d.bits = floor((tonumber(d.bits) or 0) / 10)
      d.v = 3
    end
    return d
  end
  local function save(d) if Sl.store then Sl.store:set("slots", d) end end
  function Sl.tickets() return data().tickets end
  -- (the Casino's other tables: a long shot's win there gives tickets too)
  function Sl.addTickets(n)
    n = floor(tonumber(n) or 0)
    if n <= 0 then return end
    local d = data()
    d.tickets = (tonumber(d.tickets) or 0) + n
    save(d)
  end
  function Sl.stats() return data().stats end
  -- (tests and the probe lend tickets)
  function Sl.setTickets(n)
    local d = data()
    d.tickets = max(0, floor(n))
    save(d)
  end

  -- what the line pays: × the bet, tickets per ₽50, the jackpot, its symbol, how many in a row
  -- (from the left, wilds standing in; reel 1 has none, so the first symbol is the line's)
  function Sl.payout(a, b, c, d, e)
    if a == WILD or a == BONUS then return 0, 0, false, nil, 0 end
    if not ((b == a or b == WILD) and (c == a or c == WILD)) then return 0, 0, false, nil, 0 end
    local n = 3
    if d == a or d == WILD then
      n = 4
      if e == a or e == WILD then n = 5 end
    end
    local pay = PAYS[a]
    return pay.x[n - 2], pay.t[n - 2], a == ROCKET and n == 5, a, n
  end

  function Sl.at(r, stop, row)
    local reel = REELS[r]
    return reel[(stop - 1 + row) % #reel + 1]
  end

  local function roll(n)
    if Sl.rng then return Sl.rng(n) end
    local R = love and love.math and love.math.random
    return R and R(1, n) or math.random(1, n)
  end
  local Port = deps.port
  local function money(s)
    local W = Sl.wallet
    if W then return W.money(s) end
    if Port then return Port.money(s) end
    return max(0, floor(tonumber(s and s.money) or 0))
  end
  local function takeMoney(s, n)
    local W = Sl.wallet
    if W then return W.take(s, n) end
    if money(s) < n then return false end
    if Port then Port.setMoney(s, money(s) - n) else s.money = money(s) - n end
    return true
  end
  local function payMoney(s, n)
    local W = Sl.wallet
    if W then return W.pay(s, n) end
    if Port then
      Port.pay(s, n)
    else
      local Prize = engine("src.core.game3.battle.prize")
      if Prize and Prize.apply then Prize.apply(s, n) else s.money = min(MAX_MONEY, money(s) + n) end
    end
  end
  local function log(kind, game, chips, extra)
    local W = Sl.wallet
    if W and W.log then pcall(W.log, kind, game, chips, extra) end
  end

  local function newGrid()
    local g = {}
    for r = 1, NREELS do g[r] = { 1, 1, 1 } end
    return g
  end
  local function newFlags(v)
    local f = {}
    for k = 1, NCELLS do f[k] = v end
    return f
  end
  local function newEval(r)
    r.won, r.count, r.sym = {}, {}, {}
    for l = 1, #LINES do r.won[l], r.count[l], r.sym[l] = 0, 0, false end
    return r
  end
  local function newResult()
    local r = newEval({ stops = {}, level = 1, lines = 1, symbol = nil, scatters = 0, free = false,
                        mult = 1, freeAdded = 0, pays = 0, tickets = 0, jackpot = false, freeTotal = nil, bits = 0, cost = 0,
                        grid0 = newGrid(), grid = newGrid(), base = 0, event = false, charge = false, chargeLeft = 0,
                        heat = 1, heatNext = 0, heatLeft = 0, frozen = newFlags(false), coldLeft = 0 })
    for i = 1, NREELS do r.stops[i] = 1 end
    -- (an event's details, and a Volt Switch's respin: made once, filled by the event)
    r.ev = { reel = 0, dir = 0, stop = 0, sym = 0, n = 0, line = 0, lines = { 0, 0, 0 }, reels = { 0, 0 }, hit = { false, false },
             gusts = 0, g = { newGrid(), newGrid(), newGrid() },
             blown = { newFlags(false), newFlags(false), newFlags(false) }, fall = { newFlags(0), newFlags(0), newFlags(0) },
             cells = newFlags(false) }
    r.volt = newEval({ stops = { 1, 1, 1, 1, 1 }, grid0 = newGrid(), grid = newGrid(), wild = { false, false, false, false, false },
                       switched = 0, scatters = 0, pays = 0, symbol = nil })
    return r
  end
  local result = newResult()
  Sl.result = result
  local held = false
  local cheat = false
  Sl.CHEAT_SPINS = 12
  function Sl.cheat() cheat = true end
  function Sl.cheatArmed() return cheat end

  function Sl.freeState()
    local f = data().free
    return type(f) == "table" and (tonumber(f.left) or 0) > 0 and f or nil
  end
  -- what Rotom's events keep (each nil once its spins are over)
  local function kept(v) return type(v) == "table" and (tonumber(v.left) or 0) > 0 and v or nil end
  function Sl.charged()
    local c = kept(data().charge)
    return c and PAYS[c.sym] and c or nil
  end
  function Sl.heat()
    local h = kept(data().heat)
    if h then h.mult = max(2, min(HEAT_MAX, floor(tonumber(h.mult) or 2))) end
    return h
  end
  function Sl.cold()
    local c = kept(data().cold)
    return c and type(c.cells) == "table" and c or nil
  end

  -- (the held win paid and counted now, the reels still turning: the game saving. Collect hands back the same)
  local banked = false
  function Sl.bank(s)
    if not held or banked then return 0 end
    banked = true
    local pays, tickets = result.pays, result.tickets
    if pays > 0 and s then payMoney(s, pays) end
    -- (the ledger: the spin's net, a free spin's only when it won)
    if s and (pays > 0 or not result.free) then
      log("round", "slots", pays - result.cost, tickets > 0 and { tickets = tickets } or nil)
    end
    local d = data()
    if tickets > 0 then d.tickets = d.tickets + tickets end
    d.bits = result.bits
    -- (the free spins' running total; the last one ends them)
    if type(d.free) == "table" then
      d.free.total = (tonumber(d.free.total) or 0) + pays
      if (tonumber(d.free.left) or 0) <= 0 then
        result.freeTotal = d.free.total
        d.free = nil
      end
    end
    save(d)
    return s and pays or 0
  end
  function Sl.collect(s)
    if not held then return 0, 0 end
    Sl.bank(s)
    held, banked = false, false
    return result.pays, result.tickets
  end

  -- how many Bonus show on the reels at these stops (at most one a reel)
  function Sl.bonusOn(stops)
    local n = 0
    for r = 1, NREELS do
      for row = -1, 1 do
        if Sl.at(r, stops[r], row) == BONUS then
          n = n + 1
          break
        end
      end
    end
    return n
  end

  -- ------- the grid: what the reels show (three cells a reel, top to bottom), and what it pays

  -- (the events' dice: never the stops')
  local function eroll(n)
    if Sl.eventRng then return Sl.eventRng(n) end
    local R = love and love.math and love.math.random
    return R and R(1, n) or math.random(1, n)
  end
  -- a reel's three cells at a stop; the frozen ones (cells: 15, a symbol or 0) stay what they are
  local function column(col, r, stop, cells)
    local reel = REELS[r]
    local n = #reel
    for i = 1, 3 do
      local f = cells and cells[(r - 1) * 3 + i] or 0
      col[i] = f ~= 0 and f or reel[(stop + i - 3) % n + 1]
    end
  end
  local function copyGrid(from, to)
    for r = 1, NREELS do
      local a, b = from[r], to[r]
      b[1], b[2], b[3] = a[1], a[2], a[3]
    end
  end
  -- a line on the grid: Sl.payout, and (a Volt Switch can make reel 1 wild) wilds in front standing for the first
  -- symbol after them, or by themselves for Rotoms, whichever pays more
  local function linePay(a, b, c, d, e)
    if a ~= WILD then return Sl.payout(a, b, c, d, e) end
    local k, s = 5, ROCKET
    if b ~= WILD then k, s = 1, b elseif c ~= WILD then k, s = 2, c elseif d ~= WILD then k, s = 3, d
    elseif e ~= WILD then k, s = 4, e end
    local bx, bt, bj, bn = 0, 0, false, 0
    if k >= 3 then
      local pay = PAYS[ROCKET]
      bx, bt, bj, bn = pay.x[k - 2], pay.t[k - 2], k == 5, k
    end
    if k < 5 and s ~= BONUS then
      local x, t, j, sym, n = Sl.payout(s, b, c, d, e)
      if x > bx then return x, t, j, sym, n end
    end
    if bn == 0 then return 0, 0, false, nil, 0 end
    return bx, bt, bj, ROCKET, bn
  end
  Sl.linePay = linePay
  -- the lines played on a grid, into out.won / count / sym (charge: a symbol paying double)
  --   -> the lines' × summed, the tickets' worth (per bet), the jackpot, the best paid symbol, how many reels show a Bonus
  local function evaluate(g, lines, out, charge)
    local total, worth, jackpot, symbol, bestX = 0, 0, false, nil, 0
    local won, count, sym = out.won, out.count, out.sym
    local g1, g2, g3, g4, g5 = g[1], g[2], g[3], g[4], g[5]
    for l = 1, #LINES do
      if l <= lines then
        local row = LINES[l]
        local x, t, j, a, n = linePay(g1[row[1] + 2], g2[row[2] + 2], g3[row[3] + 2], g4[row[4] + 2], g5[row[5] + 2])
        if x > 0 and a == charge then x = x * 2 end
        won[l], count[l], sym[l] = x, n, a or false
        total, worth = total + x, worth + t
        if j then jackpot = true end
        if x > bestX then symbol, bestX = a, x end
      else
        won[l], count[l], sym[l] = 0, 0, false
      end
    end
    local sc = 0
    for r = 1, NREELS do
      local c = g[r]
      if c[1] == BONUS or c[2] == BONUS or c[3] == BONUS then sc = sc + 1 end
    end
    return total, worth, jackpot, symbol, sc
  end
  -- (the lines' × alone: an event trying something out)
  local function lineTotal(g, lines, charge)
    local total = 0
    local g1, g2, g3, g4, g5 = g[1], g[2], g[3], g[4], g[5]
    for l = 1, lines do
      local row = LINES[l]
      local x, _, _, a = linePay(g1[row[1] + 2], g2[row[2] + 2], g3[row[3] + 2], g4[row[4] + 2], g5[row[5] + 2])
      if x > 0 and a == charge then x = x * 2 end
      total = total + x
    end
    return total
  end
  local function hasBonus(c) return c[1] == BONUS or c[2] == BONUS or c[3] == BONUS end

  -- ------- Rotom's events. Each: can it happen on this grid? Then it changes result.grid and fills result.ev

  local scratch = { 1, 1, 1 }
  local mark = newFlags(false)
  local E = {}
  -- Nudge: a reel one stop up or down pays more (no Bonus moved in or out): one of those ways, any of them
  function E.nudge(res, lines, cells, charge, base)
    local g, stops, ev = res.grid, res.stops, res.ev
    local pick = 0
    -- (twice over the ten ways: counted, then the one drawn made)
    for pass = 1, 2 do
      local n = 0
      for r = 1, NREELS do
        local col = g[r]
        local a, b, c = col[1], col[2], col[3]
        local bonus = hasBonus(col)
        for dir = -1, 1, 2 do
          column(col, r, stops[r] + dir, cells)
          if hasBonus(col) == bonus and lineTotal(g, lines, charge) > base then
            n = n + 1
            if n == pick then
              ev.reel, ev.dir, ev.stop = r, dir, (stops[r] + dir - 1) % #REELS[r] + 1
              return true
            end
          end
        end
        col[1], col[2], col[3] = a, b, c
      end
      if n == 0 then return false end
      pick = eroll(n)
    end
    return false
  end
  -- Overcharge: a symbol of the pay ladder, double for a while (the caller keeps it)
  function E.charge(res, lines, cells, charge)
    if charge then return false end
    res.ev.sym = LOW + eroll(#PAYS - LOW)
    return true
  end
  -- Volt Switch: any spin (the respin itself is made by the spin, after this one is counted)
  function E.volt() return true end
  -- Mow: a losing spin; 1 to 3 of the lines played, their cells spun again (the frozen ones stay)
  function E.mow(res, lines, cells, charge, base, scatters)
    if base > 0 or scatters >= 3 then return false end
    local g, ev = res.grid, res.ev
    local n = min(lines, eroll(3))
    for k = 1, NCELLS do mark[k] = false end
    ev.n = n
    for i = 1, 3 do ev.lines[i] = 0 end
    for i = 1, n do
      local l = eroll(lines)
      for _ = 1, lines do
        if l ~= ev.lines[1] and l ~= ev.lines[2] then break end
        l = l % lines + 1
      end
      ev.lines[i] = l
      local row = LINES[l]
      for r = 1, NREELS do
        local k = (r - 1) * 3 + row[r] + 2
        if not mark[k] and not (cells and cells[k] ~= 0) then
          mark[k] = true
          g[r][row[r] + 2] = REELS[r][eroll(#REELS[r])]
        end
      end
    end
    return true
  end
  -- Wash: a line one or two cells short of three in a row -- its first symbol, then something else on reel 2,
  -- reel 3 or both. One of those lines (any of them); the cells that don't fit come out its symbol at 1 in 2
  local function washable(res, g, l, cells)
    if res.won[l] > 0 then return 0 end
    local row = LINES[l]
    local s = g[1][row[1] + 2]
    if s == BONUS or s == WILD then return 0 end
    local off = 0
    for r = 2, 3 do
      local c = g[r][row[r] + 2]
      if c ~= s and c ~= WILD then
        local k = (r - 1) * 3 + row[r] + 2
        if c == BONUS or mark[k] or (cells and cells[k] ~= 0) then return 0 end
        off = off + 1
      end
    end
    return off
  end
  function E.wash(res, lines, cells)
    local g, ev = res.grid, res.ev
    -- (the cells a win stands on: never washed)
    for k = 1, NCELLS do mark[k] = false end
    for l = 1, lines do
      if res.won[l] > 0 then
        local row = LINES[l]
        for r = 1, res.count[l] do mark[(r - 1) * 3 + row[r] + 2] = true end
      end
    end
    local n = 0
    for l = 1, lines do if washable(res, g, l, cells) > 0 then n = n + 1 end end
    if n == 0 then return false end
    local pick, line = eroll(n), 0
    for l = 1, lines do
      if washable(res, g, l, cells) > 0 then
        pick = pick - 1
        if pick == 0 then line = l break end
      end
    end
    local row = LINES[line]
    local s = g[1][row[1] + 2]
    ev.line, ev.sym, ev.n = line, s, 0
    ev.reels[1], ev.reels[2], ev.hit[1], ev.hit[2] = 0, 0, false, false
    for r = 2, 3 do
      local c = g[r][row[r] + 2]
      if c ~= s and c ~= WILD then
        local i = ev.n + 1
        ev.n = i
        local hit = eroll(2) == 1
        ev.reels[i], ev.hit[i] = r, hit
        g[r][row[r] + 2] = hit and s or REELS[r][eroll(#REELS[r])]
      end
    end
    return true
  end
  -- Hot Streak: any spin, none running (the caller keeps it)
  function E.heat(res, lines, cells, charge, base, scatters, heat)
    return not heat
  end
  -- Tailwind: a losing spin with something to blow; up to three gusts, stopping at a win
  function E.wind(res, lines, cells, charge, base, scatters)
    if base > 0 or scatters >= 3 then return false end
    local g, ev = res.grid, res.ev
    local function low()
      for r = 1, NREELS do
        for i = 1, 3 do
          if g[r][i] <= LOW and not (cells and cells[(r - 1) * 3 + i] ~= 0) then return true end
        end
      end
      return false
    end
    if not low() then return false end
    ev.gusts = 0
    for gust = 1, GUSTS do
      local blown, fall = ev.blown[gust], ev.fall[gust]
      for r = 1, NREELS do
        local col = g[r]
        local gone = 0
        for i = 1, 3 do
          local k = (r - 1) * 3 + i
          blown[k] = col[i] <= LOW and not (cells and cells[k] ~= 0)
          fall[k] = 0
          if blown[k] then gone = gone + 1 end
        end
        if gone > 0 then
          -- (what stays drops into the free cells from the bottom; new ones fall in over them)
          local to = 3
          for i = 3, 1, -1 do
            local k = (r - 1) * 3 + i
            if not blown[k] and not (cells and cells[k] ~= 0) then
              while to > 1 and cells and cells[(r - 1) * 3 + to] ~= 0 do to = to - 1 end
              scratch[to], fall[(r - 1) * 3 + to] = col[i], to - i
              to = to - 1
            end
          end
          for i = to, 1, -1 do
            local k = (r - 1) * 3 + i
            if not (cells and cells[k] ~= 0) then
              scratch[i], fall[k] = REELS[r][eroll(#REELS[r])], gone
            end
          end
          for i = 1, 3 do
            if not (cells and cells[(r - 1) * 3 + i] ~= 0) then col[i] = scratch[i] end
          end
        end
      end
      copyGrid(g, ev.g[gust])
      ev.gusts = gust
      local sc = 0
      for r = 1, NREELS do if hasBonus(g[r]) then sc = sc + 1 end end
      if sc >= 3 or lineTotal(g, lines, charge) > 0 or not low() then break end
    end
    return true
  end
  -- Cold Storage: a Wild or a Rotom shows and nothing is frozen (the caller keeps the cells)
  function E.cold(res, lines, cells)
    if cells then return false end
    local g, ev, any = res.grid, res.ev, false
    for r = 1, NREELS do
      for i = 1, 3 do
        local c = g[r][i]
        local on = c == WILD or c == ROCKET
        ev.cells[(r - 1) * 3 + i] = on
        any = any or on
      end
    end
    return any
  end

  local force
  function Sl.forceEvent(kind) force = E[kind] and kind or nil end
  -- the spin's event: one roll of the events' dice, each event a band of it (twice as wide in free spins); the one
  -- rolled happens if it can
  local function pickEvent(lines, free)
    if force then return force end
    local u = eroll(DICE)
    local at = lines <= 1 and 1 or (lines <= 5 and 2 or (lines <= 10 and 3 or 4))
    local k = free and 2 or 1
    local acc = 0
    for i = 1, #EVENTS do
      acc = acc + (Sl.RATE[EVENTS[i]][at] or 0) * k
      if u <= acc then return EVENTS[i] end
    end
    return nil
  end

  function Sl.spin(s, level, lines)
    Sl.collect(s)
    if not s then return false, "money" end
    local d = data()
    local free = Sl.freeState()
    local cost = 0
    if free then
      level, lines = free.level, free.lines
      free.left = free.left - 1
    end
    local bet = BETS[level] or BETS[1]
    lines = max(1, min(#LINES, floor(tonumber(lines) or 1)))
    if not free then
      cost = bet * lines
      if not takeMoney(s, cost) then return false, "money" end
    end
    local st = result.stops
    for r = 1, NREELS do st[r] = roll(#REELS[r]) end
    local mult = free and FREE_MULT or 1
    -- (what's kept from spins before: frozen cells, a charged symbol, a hot streak)
    local cold, charge, heat = Sl.cold(), Sl.charged(), Sl.heat()
    local cells = cold and cold.cells or nil
    local chargeSym = charge and charge.sym or false
    local g = result.grid
    for r = 1, NREELS do column(result.grid0[r], r, st[r], cells) end
    copyGrid(result.grid0, g)
    for k = 1, NCELLS do result.frozen[k] = cells ~= nil and cells[k] ~= 0 end
    local total, worth, jackpot, symbol, scatters = evaluate(g, lines, result, chargeSym)
    result.base = (total * bet + (BONUS_PAY[scatters] or 0) * bet * lines) * mult * (heat and heat.mult or 1)
    -- the event: rolled, then only if it can happen on this spin
    local kind = pickEvent(lines, free ~= nil)
    if kind and not E[kind](result, lines, cells, chargeSym, total, scatters, heat) then kind = nil end
    if kind == force then force = nil end
    if kind == "charge" then
      charge = { sym = result.ev.sym, left = CHARGE_SPINS }
      d.charge, chargeSym = charge, charge.sym
    elseif kind == "heat" then
      heat = { mult = 2, left = HEAT_SPINS }
      d.heat = heat
    end
    if kind then total, worth, jackpot, symbol, scatters = evaluate(g, lines, result, chargeSym) end
    local heatMult = heat and heat.mult or 1
    local pays = total * bet
    -- (Bonus, on the whole bet)
    local added = FREE[scatters] or 0
    if added > 0 then pays = pays + BONUS_PAY[scatters] * bet * lines end
    pays = pays * mult * heatMult
    worth = worth * bet
    -- (a Volt Switch: a respin of its own, counted the same way and paid on top)
    local v = result.volt
    v.pays = 0
    if kind == "volt" then
      local any = false
      for r = 1, NREELS do
        v.stops[r] = eroll(#REELS[r])
        column(v.grid0[r], r, v.stops[r], cells)
        local c = v.grid0[r]
        v.wild[r] = r >= 2 and r <= 4 and (c[1] == ROCKET or c[2] == ROCKET or c[3] == ROCKET)
        any = any or v.wild[r]
      end
      v.switched = 0
      if not any then
        v.switched = 1 + eroll(3)
        v.wild[v.switched] = true
      end
      copyGrid(v.grid0, v.grid)
      for r = 1, NREELS do
        if v.wild[r] then
          local c = v.grid[r]
          c[1], c[2], c[3] = WILD, WILD, WILD
        end
      end
      local vt, vw, vj, vs, vsc = evaluate(v.grid, lines, v, chargeSym)
      local vp = vt * bet
      local more = FREE[vsc] or 0
      if more > 0 then vp = vp + BONUS_PAY[vsc] * bet * lines end
      v.pays, v.scatters, v.symbol = vp * mult * heatMult, vsc, vs
      pays, worth, added = pays + v.pays, worth + vw * bet, added + more
      jackpot = jackpot or vj
    end
    if cheat then
      cheat = false
      added = added + Sl.CHEAT_SPINS
    end
    if added > 0 then
      if free then free.left = free.left + added
      else d.free = { left = added, level = level, lines = lines, total = 0 } end
    end
    -- (what's kept moves on a spin: the streak warmer for a win and cooler for a loss, the charge and the frost
    -- one spin shorter; new frost for the spins after this one)
    result.charge, result.chargeLeft = chargeSym, 0
    if charge then
      charge.left = charge.left - 1
      result.chargeLeft = charge.left
      if charge.left <= 0 then d.charge = nil end
    end
    result.heat, result.heatNext, result.heatLeft = heatMult, 0, 0
    if heat then
      heat.left = heat.left - 1
      heat.mult = pays > 0 and min(HEAT_MAX, heat.mult + 1) or max(2, heat.mult - 1)
      if heat.left <= 0 then d.heat = nil else result.heatNext, result.heatLeft = heat.mult, heat.left end
    end
    result.coldLeft = 0
    if cold then
      cold.left = cold.left - 1
      result.coldLeft = cold.left
      if cold.left <= 0 then d.cold = nil end
    end
    if kind == "cold" then
      local kc = {}
      for k = 1, NCELLS do kc[k] = result.ev.cells[k] and g[floor((k - 1) / 3) + 1][(k - 1) % 3 + 1] or 0 end
      d.cold = { left = COLD_SPINS, cells = kc }
      result.coldLeft = COLD_SPINS
    end
    local sd = d.stats
    sd.spins, sd.bet, sd.won = (sd.spins or 0) + 1, (sd.bet or 0) + cost, (sd.won or 0) + pays
    if jackpot then sd.jackpots = (sd.jackpots or 0) + 1 end
    save(d)
    result.level, result.lines, result.symbol, result.scatters = level, lines, symbol, scatters
    result.free, result.mult, result.freeAdded, result.freeTotal = free ~= nil, mult, added, nil
    result.event = kind or false
    -- (tickets for each 5 chips of a winning line's bet; what's short of one carried to the next)
    local bits = (tonumber(d.bits) or 0) + worth
    local tickets = floor(bits / TICKET_BET)
    result.pays, result.tickets, result.jackpot, result.bits = pays, tickets, jackpot, bits - tickets * TICKET_BET
    result.cost = cost
    held = true
    return true, result
  end

  local speciesFor = {}
  function Sl.speciesOf(i)
    local sp = speciesFor[i]
    if sp == nil then
      local P = engine("src.core.game3.pokemon")
      local dex = SYMBOLS[i] and SYMBOLS[i].dex
      local ok, got
      if Port then ok, got = true, dex and Port.species(dex) else ok, got = pcall(P and P.speciesFromNational or error, dex) end
      sp = ok and got or false
      speciesFor[i] = sp
    end
    return sp or nil
  end

  -- ------- the prize corner

  -- (a name in the game's capitals, as the list shows them: "PP MAX" -> "PP Max", "TM24 THUNDERBOLT" ->
  -- "TM24 Thunderbolt", "HO-OH" -> "Ho-Oh", "MR. MIME" -> "Mr. Mime"; an abbreviation or a word with a
  -- digit kept)
  local titled = deps.titled or (deps.T and deps.T.titled) or tostring
  Sl.titled = titled

  local prizes
  -- (the Game Boy games' prize corner: their own items and the Pokémon there are)
  local function portPrizes()
    local out = {}
    for _, p in ipairs(deps.prizes or {}) do
      local e = { kind = p.kind, cost = p.cost }
      if p.kind == "item" then
        local id = Port.item(p.id)
        if id and (deps.hasItem == nil or deps.hasItem(id)) then
          e.id, e.name, e.desc = id, Port.itemName(id), Port.itemDesc(id)
          if deps.tmMove then
            local mv = deps.tmMove(id)
            if mv then e.name = e.name .. " " .. mv end
          end
          out[#out + 1] = e
        end
      else
        local sp = Port.species(p.dex)
        if sp then
          e.id, e.name, e.desc = sp, Port.name(sp), ""
          out[#out + 1] = e
        end
      end
    end
    return out
  end
  local function basePrizes()
    if prizes then return prizes end
    if Port then
      local out = portPrizes()
      if #out > 0 then prizes = out end
      return out
    end
    local P, I = engine("src.core.game3.pokemon"), engine("src.core.game3.items_data")
    local out = {}
    for _, p in ipairs(PRIZES) do
      local e = { kind = p.kind, cost = p.cost }
      if p.kind == "item" then
        local ok, info = pcall(I and I.info or error, p.id)
        if ok and info and info.name then
          e.id, e.name = p.id, titled(info.name)
          e.desc = ((info.description or ""):gsub("\\n", " "):gsub("\\p", " "):gsub("\n", " "))
          -- (a TM: its move's name after the number, as the TM Case shows it)
          local okT, tm = pcall(I.isTm or error, p.id)
          if okT and tm and P and P.moveFromTmItem and P.moveName then
            local okM, mv = pcall(function() return P.moveName(P.moveFromTmItem(p.id)) end)
            if okM and mv and mv ~= "" then e.name = e.name .. " " .. titled(mv) end
          end
          out[#out + 1] = e
        end
      else
        local ok, sp = pcall(P and P.speciesFromNational or error, p.dex)
        local okN, name = pcall(P and P.name or error, ok and sp or 0)
        if ok and sp and okN and name then
          e.id, e.name, e.desc = sp, titled(name), ""
          out[#out + 1] = e
        end
      end
    end
    if #out > 0 then prizes = out end
    return out
  end
  -- a Pokémon prize's level: grows with the badges
  function Sl.level(s)
    local b = deps.badges and deps.badges(s) or 0
    return min(100, 10 + 3 * (tonumber(b) or 0))
  end

  -- ------- the limited prizes: four that change at local midnight, the same all day for this save
  -- (seeded by its playthrough and the day, so reloading never rerolls them). A special (an event
  -- ticket or a named event Pokémon) and a 10th Anniversary Pokémon, each once per save; a sought-after
  -- Pokémon and a held item, once per day. A ticket sets what the game's own distribution sets (the
  -- ticket, the ferry's flag, its "received" flag), so the harbor sails; an event Pokémon has the
  -- event's OT, ID, level, moves and item, met in a fateful encounter (Mew and Deoxys obey)

  -- (a key -> a number, then a pick from it: the day's choice. Park-Miller steps: every product stays
  -- under 2^53, so no low bits are lost to the doubles)
  local function hash(...)
    local h = 1
    for i = 1, select("#", ...) do
      local v = tostring((select(i, ...)))
      for k = 1, #v do h = (h * 48271 + v:byte(k)) % 2147483647 end
      h = (h * 48271 + 101) % 2147483647
    end
    for _ = 1, 4 do h = (h * 48271) % 2147483647 end
    return h
  end
  local function claimed(d) d.claimed = type(d.claimed) == "table" and d.claimed or {} return d.claimed end
  local function C(kind, name)
    local ok, id = pcall(deps.const or error, kind, name)
    return ok and tonumber(id) or nil
  end
  local function flagOn(name)
    local ok, on = pcall(deps.flag or error, name)
    return ok and on == true
  end
  local function gameOf() return deps.gameId and deps.gameId() or "" end
  local function ticketFlags(t, g) return t.flags[g] or t.flags.all end

  -- a ticket is had once its ferry's flag is set; an event Pokémon once it's claimed
  local function isClaimed(s, e, d)
    if e.ticket then
      local fl = ticketFlags(e.ticket, gameOf())
      return fl and flagOn(fl[1]) or false
    end
    return claimed(d)[e.key] ~= nil
  end

  -- a move's number: the game's constants, else a mod's move (WoobleDex's Water Shuriken, Night Slash)
  local function moveNum(mv)
    local num = C("moves", "MOVE_" .. mv)
    if num then return num end
    local ok, n = pcall(deps.moveNum or error, mv)
    return ok and tonumber(n) or nil
  end
  -- (Battle Bond's giver, WoobleDex's; nil without it)
  local function battleBond()
    local ok, f = pcall(deps.battleBond or error)
    return ok and type(f) == "function" and f or nil
  end
  local function eventDesc(e, sp)
    local P = engine("src.core.game3.pokemon")
    local names = {}
    for i, mv in ipairs(e.moves or {}) do
      local num = moveNum(mv)
      local ok, n = pcall(P and P.moveName or error, num)
      names[i] = ok and n and n ~= "" and titled(n) or mv
    end
    local T = deps.T
    if not T then return "" end
    local s = T.f("slots.event.desc", e.ot, e.shownId or ("%05d"):format(e.id), e.level, table.concat(names, ", "))
    if e.battleBond then s = s .. " " .. T("slots.event.battleBond") end
    return s
  end
  local function speciesName(sp)
    if Port then return Port.name(sp) end
    local P = engine("src.core.game3.pokemon")
    local ok, n = pcall(P and P.name or error, sp)
    if not (ok and n) then return "?" end
    return titled(n)
  end
  local function speciesOfDex(dex)
    if Port then return Port.species(dex) end
    local P = engine("src.core.game3.pokemon")
    local ok, sp = pcall(P and P.speciesFromNational or error, dex)
    return ok and sp or nil
  end
  local function itemEntry(id, cost)
    if Port then
      local pid = Port.item(id)
      if not (pid and (deps.hasItem == nil or deps.hasItem(pid))) then return nil end
      return { kind = "item", id = pid, cost = cost, name = Port.itemName(pid), desc = Port.itemDesc(pid) or "" }
    end
    local num = C("items", id)
    local I = engine("src.core.game3.items_data")
    local ok, info = pcall(I and I.info or error, num)
    if not (num and ok and info and info.name) then return nil end
    return { kind = "item", id = num, cost = cost, name = titled(info.name),
             desc = ((info.description or ""):gsub("\\n", " "):gsub("\\p", " "):gsub("\n", " ")) }
  end

  -- the day's four, by the playthrough's seed and the day; claimed ones say so
  local limited, limitedDay, limitedFor = nil, nil, nil
  local function build(s, day)
    local g, d = gameOf(), data()
    local seed = deps.seed and deps.seed(s) or 1
    local T = deps.T
    local out = {}
    local function pick(list, slot, ok)
      local left = {}
      for _, e in ipairs(list) do if ok(e) then left[#left + 1] = e end end
      if #left == 0 then return nil end
      return left[hash(seed, day, slot) % #left + 1]
    end
    local function add(e, entry, daily)
      if not entry then return end
      entry.limited, entry.key = true, daily and (e.key .. "@" .. day) or e.key
      entry.claimed = daily and claimed(d)[entry.key] ~= nil or isClaimed(s, e, d)
      entry.special = e
      out[#out + 1] = entry
    end
    if not Port then
      -- (the special: a ticket this game's harbor takes, or a named event Pokémon)
      local sp = pick(Sl.SPECIALS, "special", function(e)
        if e.ticket and not ticketFlags(e.ticket, g) then return false end
        if e.ticket and not C("items", e.ticket.item) then return false end
        -- (a Pokémon only where the game has it, its moves and, for Ash-Greninja, Battle Bond)
        if e.dex and not speciesOfDex(e.dex) then return false end
        if e.battleBond and not battleBond() then return false end
        for _, mv in ipairs(e.moves or {}) do if not moveNum(mv) then return false end end
        return not isClaimed(s, e, d)
      end)
      if sp and sp.ticket then
        local entry = itemEntry(sp.ticket.item, sp.cost)
        if entry then
          entry.desc = entry.desc .. " " .. (T and T(sp.ticket.where[g] or sp.ticket.where.all) or "")
          add(sp, entry)
        end
      elseif sp then
        local spc = speciesOfDex(sp.dex)
        if spc then
          add(sp, { kind = "mon", id = spc, cost = sp.cost, level = sp.level, event = true,
                    name = T and T.f("slots.event." .. sp.key, speciesName(spc)) or speciesName(spc), desc = eventDesc(sp, spc) })
        end
      end
      -- (a 10th Anniversary Pokémon)
      local an = pick(Sl.ANIV, "aniv", function(e) return claimed(d)[e.key] == nil end)
      local anSp = an and speciesOfDex(an.dex)
      if anSp then
        add(an, { kind = "mon", id = anSp, cost = an.cost, level = an.level, event = true,
                  name = T and T.f("slots.event.aniv", speciesName(anSp)) or speciesName(anSp), desc = eventDesc(an, anSp) })
      end
    end
    -- (a sought-after Pokémon and a held item, once each this day)
    local mon = pick(Sl.HIGH_MONS, "mon", function(e) return speciesOfDex(e.dex) ~= nil end)
    if mon then
      local spc = speciesOfDex(mon.dex)
      add(mon, { kind = "mon", id = spc, cost = mon.cost, name = speciesName(spc), desc = "" }, true)
    end
    local items = Port and Port.gen < 4 and Sl.HIGH_ITEMS_GB or Sl.HIGH_ITEMS
    local it = pick(items, "item", function(e) return itemEntry(e.id, e.cost) ~= nil end)
    if it then add(it, itemEntry(it.id, it.cost), true) end
    -- (yesterday's daily claims forgotten)
    for k in pairs(claimed(d)) do
      local at = tostring(k):match("@(%-?%d+)$")
      if at and tonumber(at) ~= day then claimed(d)[k] = nil end
    end
    return out
  end

  local list
  -- the day's limited prizes made again when the day turns (or the save changes): call it now and
  -- then (the window: once a second), never per frame -> the seconds until the next turn
  function Sl.refresh(s, t)
    t = t or os.time()
    local day = deps.day and deps.day(t) or floor(t / 86400)
    if s and (day ~= limitedDay or s ~= limitedFor or not limited) then
      limited, limitedDay, limitedFor, list = build(s, day), day, s, nil
    end
    return deps.untilNext and deps.untilNext(t) or (86400 - t % 86400)
  end
  function Sl.prizes()
    if list then return list end
    local base = basePrizes()
    if not limited then return base end
    list = {}
    for _, p in ipairs(limited) do list[#list + 1] = p end
    for _, p in ipairs(base) do list[#list + 1] = p end
    return list
  end
  function Sl.limitedCount() return limited and #limited or 0 end

  -- an event Pokémon as the event gave it: made on a scratch session with the event's trainer, then
  -- its moves, item, met in a fateful encounter; never shiny; its gender when the event's was fixed; its
  -- personality, IVs and the trainer's gender as the event's came (one of the cartridge's 386: src/origin.lua)
  local function eventMon(e, sp)
    local Party, P = engine("src.core.game3.party"), engine("src.core.game3.pokemon")
    if not (Party and P) then return nil end
    local mon
    local evPid, evIvs, evGender
    if deps.origin and e.dex <= 386 then evPid, evIvs, evGender = deps.origin.event(e, roll(2147483646)) end
    for _ = 1, 32 do
      local scratch = { party = {}, name = e.ot, trainerId = e.id, secretId = e.sid or 0,
                        dex = { seen = {}, owned = {}, caught = {} }, gender = 0 }
      local pid = evPid or (roll(65536) - 1) * 65536 + (roll(65536) - 1)
      local okG, gender = pcall(P.gender, sp, pid)
      if not e.gender or (okG and gender == e.gender) then
        local ok, given, _, m = pcall(Party.giveMon, scratch, sp, e.level, nil, { fixedPersonality = pid })
        if ok and given and type(m) == "table" then
          local okS, shiny = pcall(P.isShiny, m)
          if not (okS and shiny) then mon = m break end
        end
      end
    end
    if not mon then return nil end
    mon.ot, mon.otName, mon.otId, mon.otSecretId, mon.otGender = e.ot, e.ot, e.id, e.sid or 0, evGender or 0
    if evIvs then mon.ivs = evIvs end
    for i, mv in ipairs(e.moves or {}) do
      local num = moveNum(mv)
      if not num then return nil end
      if P.replaceMove then pcall(P.replaceMove, mon, i, num) end
    end
    if e.item then
      local item = C("items", "ITEM_" .. e.item)
      if item then mon.item, mon.heldItem = item, item end
    end
    mon.metLocation, mon.metLevel, mon.language, mon.modernFatefulEncounter = 0xFF, e.level, 2, e.fateful or false
    if evPid then mon.metGame = 2 end  -- (Ruby: the games' events were made there)
    -- (Battle Bond: WoobleDex's, its hidden ability for good; without it, no Ash-Greninja)
    if e.battleBond then
      local give = battleBond()
      local okB, done = pcall(give or error, mon)
      if not (okB and done) then return nil end
    end
    mon.hp = nil
    pcall(P.applyStats, mon)
    mon.hp = mon.maxHp
    return mon
  end
  -- a Pokémon to the player: the party, else the PC; seen and caught in the Pokédex
  local function place(s, mon, sp)
    local where
    s.party = s.party or {}
    if #s.party < 6 then
      s.party[#s.party + 1] = mon
      where = "party"
    else
      local St = engine("src.core.game3.storage")
      local ok, sent = pcall(St and St.sendMonToPC or error, s, mon)
      where = ok and sent and "pc" or nil
    end
    if where then
      local Dex = engine("src.core.game3.dex")
      s.dex = s.dex or { seen = {}, owned = {}, caught = {} }
      pcall(Dex and Dex.handleSetPokedexFlag or error, s.dex, sp, true, mon.personality)
    end
    return where
  end

  function Sl.redeem(s, i)
    local p = Sl.prizes()[i]
    if not (s and p) then return false, "tickets" end
    local d = data()
    if p.claimed then return false, "claimed" end
    if d.tickets < p.cost then return false, "tickets" end
    local where
    local e = p.limited and p.special
    if e and e.ticket then
      -- (the ticket and the flags its distribution sets)
      local Bag = engine("src.core.game3.bag")
      if not Bag then return false, "bag_full" end
      s.bag = s.bag or Bag.new()
      local okC, can = pcall(Bag.canAdd, s.bag, p.id, 1)
      if not (okC and can) then return false, "bag_full" end
      local okA, added = pcall(Bag.add, s.bag, p.id, 1)
      if not (okA and added) then return false, "bag_full" end
      for _, f in ipairs(ticketFlags(e.ticket, gameOf()) or {}) do pcall(deps.setFlag or error, f, true) end
      where = "bag"
    elseif e and e.ot then
      -- (nothing made: WoobleDex refused Battle Bond, a move or the Pokémon itself)
      local mon = eventMon(e, p.id)
      if not mon then return false, "unavailable" end
      where = place(s, mon, p.id)
      if not where then return false, "no_room" end
    elseif Port then
      if p.kind == "item" then
        if not (Port.canGive(s, p.id, 1) and Port.giveItem(s, p.id, 1)) then return false, "bag_full" end
        where = "bag"
      else
        local mon = Port.make(p.id, Sl.level(s))
        where = mon and Port.give(s, mon) or nil
        if not where then return false, "no_room" end
      end
    elseif p.kind == "item" then
      local Bag = engine("src.core.game3.bag")
      if not Bag then return false, "bag_full" end
      s.bag = s.bag or Bag.new()
      local okC, can = pcall(Bag.canAdd, s.bag, p.id, 1)
      if not (okC and can) then return false, "bag_full" end
      local okA, added = pcall(Bag.add, s.bag, p.id, 1)
      if not (okA and added) then return false, "bag_full" end
      where = "bag"
    else
      local Party = engine("src.core.game3.party")
      local level, Or = Sl.level(s), deps.origin
      local P = engine("src.core.game3.pokemon")
      local okS, sid = pcall(P and P.playerSecretId or error, s)
      local pid = Or and Or.personality(p.id, nil, s.trainerId, okS and sid, false) or nil
      local ok, code, mon
      if pid and Party and Party.giveMon then
        local _
        ok, _, code, mon = pcall(Party.giveMon, s, p.id, level, nil, { toPC = true, fixedPersonality = pid })
      else
        ok, code, mon = pcall(Party and Party.giveMonToPlayer or error, s, p.id, level)
      end
      if not ok or code == nil or code == 2 then return false, "no_room" end
      if Or then Or.stamp(mon, nil, true) end
      where = code == 0 and "party" or "pc"
    end
    d.tickets = d.tickets - p.cost
    if p.limited then
      claimed(d)[p.key] = true
      p.claimed = true
    end
    save(d)
    log("prize", nil, 0, { tickets = -p.cost, name = p.name, dex = p.kind == "mon" and p.dex or nil })
    return true, where
  end

  return Sl
end
