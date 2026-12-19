-- Standalone: luajit mods/woob_os/tests/casino_test.lua [game] [part] (from the gen1recomp root; needs that
-- cart imported, FireRed by default).
--
-- The Casino: what its tables share (the wallet, the dice, the counts, the tickets, cards), the lobby (the app
-- that was Rocket Slots: a game opened, the way back, the Prize Center's ways in), and each part's own checks in
-- tests/casino/<part>.lua (roulette, blackjack, holdem, race, fight, prizes): a chunk returning function(H). `part`
-- runs that one alone. CASINO_WORDS=<dir>: words still to be merged into lang/en.lua (<part>.lua there, a
-- table of key -> English) count as English.
--
-- H (the harness): T (tests.modkit), GAME, X (the mod's exports), Cs (env.casino), K (the kit), env, s (the
-- session: s.money its Pokédollars), store (the casino's save: store.data), en (English's words),
--   H.chips(n) -> the R-Chips held (n: set them first; every table plays in them) ; H.ledger() -> Cs.ledger()
--   H.open(id) -> host, sub      a new Casino window with that game open (nil: the lobby)
--   H.draw(win, portrait, n)     n frames (1) of the host, a 60th of a second each; body 260 x 130 or 115 x 138
--   H.drawIn(win, w, h, n)       the same in a body of that size (upright when taller than wide)
--   H.pass(seconds, win, portrait)   that long, drawn every frame
--   H.input(keys) / H.nav(dir)   what win.input takes: H.input({ "a" }) ; H.nav("left") ; H.NONE
--   H.press(win, key) ; H.go(win, dir)      one press / one step of the pad, through the host
--   H.rng(list | fn | nil)       script the dice: a list is handed out in order through Cs.rng (clamped to
--                                1..n), then the real dice; a function(n) is Cs.rng (n nil: Cs.random); nil:
--                                the real ones again
--   H.garbageOf(n, fn [, most]) -> KB a call (the lowest of four; of up to `most`, done at the first quiet one)   H.readFile(path under the mod)
--   H.sounds(id) -> missing, named   every "SE_..." src/apps/casino_<id>.lua names against what it queued
--   H.words(files, prefixes) -> missing, named   every "prefix.key" the files name against English
--   H.hits() -> this frame's "win" hit args ; H.hasHit(arg) ; H.now() the clock
package.path = "./?.lua;./?/init.lua;" .. package.path

local T = require("tests.modkit")
local GAME = arg[1] or "firered"
local ONLY = arg[2]

local clock = 100
local function noop() end
local fontOf = {}
local function newFont(px, size)
  if type(px) ~= "number" then px = size or 12 end  -- (a face's file or its data, then its size)
  local f = fontOf[px]
  if not f then
    f = { getWidth = function(_, s) return #tostring(s) * px * 0.55 end, getHeight = function() return px * 1.2 end,
          getWrap = function(_, s) return 0, { s } end }
    fontOf[px] = f
  end
  return f
end
local G = setmetatable({ newFont = newFont, getFont = function() return newFont(12) end,
                         newMesh = function() error("no meshes headless") end },
                       { __index = function() return noop end })
love = { timer = { getTime = function() return clock end }, graphics = G }

require("src.core.GameVersion").set(GAME)
do
  local CacheBlob = require("src.import.CacheBlob")
  require("src.core.game3.dataset").cache = function()
    return {
      read = function(_, rel)
        local f = io.open(GAME .. "/" .. rel, "rb")
        if not f then return nil end
        local bytes = f:read("*a")
        f:close()
        return CacheBlob.decode(rel, bytes)
      end,
      exists = function(_, rel)
        local f = io.open(GAME .. "/" .. rel, "rb")
        if f then f:close() end
        return f ~= nil
      end,
    }
  end
end

local run = T.sdk.loadMods({ "mods/woob_os" }, { data = {}, generation = 3 })
T.eq(#run.errors, 0, "loads clean (" .. tostring(run.errors[1]) .. ")")
run.loader.events:emit("game.ready", {})
local X = run.loader.exports.woob_os
local K, env, Cs, Sl = X._test.kit, X._test.env, X._test.casino, X._test.slots
local Settings = X._test.settings
Settings.cache = { read = function() return nil end, write = function() end }

local Storage, Bag = require("src.core.game3.storage"), require("src.core.game3.bag")
local ItemsData = require("src.core.game3.items_data")
local s = { name = "WOS", playerName = "WOS", bag = Bag.new(), storage = Storage.new(), party = {}, money = 50000 }
ItemsData.ensureModel(s)
s.trainerId, s.secretId = 4321, 8765
s.dex = { seen = {}, owned = {}, caught = {} }
s.meta = { playthroughId = "casino-run" }
require("src.core.game3.runtime").getSession = function() return s end

local store = { data = {} }
function store.get(self, k) return self.data[k] end
function store.set(self, k, v) self.data[k] = v end
T.check(Cs ~= nil and Sl ~= nil, "the casino and its slots are there")
Cs.store, Sl.store = store, store

local function readFile(path)
  local f = io.open("mods/woob_os/" .. path, "rb")
  if not f then return nil end
  local text = f:read("*a")
  f:close()
  return text
end
local en = (function()
  local chunk = loadstring(readFile("lang/en.lua") or "return {}", "en")
  local t = chunk and setfenv(chunk, {})() or {}
  t = t.strings or t
  local dir = os.getenv("CASINO_WORDS")
  if dir then
    for _, g in ipairs({ "roulette", "blackjack", "holdem", "race", "fight" }) do
      local f = loadfile(dir .. "/" .. g .. ".lua")
      local ok, more = pcall(f or error)
      if ok and type(more) == "table" then for k, v in pairs(more) do t[k] = v end end
    end
  end
  return t
end)()

local NONE = {}
local H = { T = T, GAME = GAME, X = X, Cs = Cs, K = K, env = env, s = s, store = store, en = en, NONE = NONE, readFile = readFile }
function H.now() return clock end
function H.chips(n)
  if n then
    Cs.data().chips = n
    Cs.keep()
  end
  return Cs.money(s)
end
function H.ledger() return Cs.ledger() end
function H.input(press)
  local p = {}
  for _, k in ipairs(press or {}) do p[k] = true end
  return { wasPressed = function(_, k) return p[k] == true end, isDown = function(_, k) return p[k] == true end }
end
function H.nav(dir) return setmetatable({ [dir] = true }, { __index = NONE }) end
local VP = { width = 480, height = 320 }
local PAGE = { height = 160, minWidth = 200, maxWidth = 300, portraitWidth = 160, portraitHeight = 260, portraitAspect = 0.9 }
function H.drawIn(win, w, h, n)
  for _ = 1, n or 1 do
    clock = clock + 1 / 60
    K.frame(G, VP, PAGE, clock)
    win.draw({ 0, 0, w, h }, clock, h > w)
  end
end
function H.draw(win, portrait, n)
  if portrait then return H.drawIn(win, 115, 138, n) end
  return H.drawIn(win, 260, 130, n)
end
function H.pass(seconds, win, portrait) H.draw(win, portrait, math.max(1, math.floor(seconds * 60 + 0.5))) end
function H.press(win, key) return win.input(H.input({ key }), NONE) end
function H.go(win, dir) return win.input(H.input(), H.nav(dir)) end
function H.hits()
  local out = {}
  for i = 1, #K.hits do if K.hits[i].kind == "win" then out[#out + 1] = K.hits[i].arg end end
  return out
end
function H.hasHit(arg)
  for i = 1, #K.hits do if K.hits[i].kind == "win" and K.hits[i].arg == arg then return true end end
  return false
end
local realRng, realRandom = Cs.rng, Cs.random
function H.rng(src)
  if type(src) == "function" then
    Cs.rng, Cs.random = function(n) return src(n) end, function() return src(nil) end
  elseif type(src) == "table" then
    local i = 0
    Cs.rng = function(n)
      i = i + 1
      if src[i] then return math.max(1, math.min(n, src[i])) end
      return realRng(n)
    end
    Cs.random = realRandom
  else
    Cs.rng, Cs.random = realRng, realRandom
  end
end
-- (headless the engine's glyph draw allocates -- no font: the money's sign is stubbed while measuring)
local FrlgFont = require("src.ui.game3.frlg_font")
function H.garbageOf(n, fn, most)
  local realGlyph = FrlgFont.drawGlyph
  FrlgFont.drawGlyph = function() return 7 end
  -- (the lowest of four readings; `most`: of up to that many, done at the first quiet one -- late in the whole run
  -- LuaJIT's code cache fills and is flushed, and the traces made again land on the heap for a while: a part alone
  -- never shows it, as in gb_test; a draw that makes garbage each frame still shows it in every reading. Not for a
  -- check that needs the window still in a passing state when it's done: more readings, more frames)
  local best = math.huge
  for i = 1, most or 4 do
    collectgarbage("collect")
    collectgarbage("stop")
    local kb = collectgarbage("count")
    for _ = 1, n do fn() end
    best = math.min(best, (collectgarbage("count") - kb) / n)
    collectgarbage("restart")
    if most and best < 0.05 then break end
  end
  FrlgFont.drawGlyph = realGlyph
  return best
end
local casinoWindow = env.casinoWindow
local queued = {}
function H.open(id)
  local ctx = { session = s, resume = id and { state = { game = id } } or nil }
  local prewarm0 = env.prewarm
  queued = {}
  env.prewarm = function(names) for _, n in ipairs(names) do queued[n] = true end end
  local win = casinoWindow(ctx, env)
  env.prewarm = prewarm0
  return win, win.state.sub
end
function H.sounds(id)
  H.open(id)
  local src = readFile("src/apps/casino_" .. id .. ".lua") or ""
  local missing, named = {}, 0
  for n in src:gmatch('"(SE_[%u%d_]+)"') do
    named = named + 1
    if not queued[n] then missing[#missing + 1] = n end
  end
  return missing, named
end
function H.words(files, prefixes)
  local want = {}
  for _, p in ipairs(prefixes) do want[p] = true end
  local missing, named = {}, 0
  for _, file in ipairs(files) do
    local src = readFile(file) or ""
    for key in src:gmatch('"([%a][%w_]*%.[%w_%.]+)"') do
      if want[key:match("^(%a+)")] and not key:match("%.$") and not key:match("%.lua$") then
        named = named + 1
        if not en[key] then missing[#missing + 1] = key end
      end
    end
  end
  return missing, named
end

-- ------- what the tables share
if not ONLY then
  T.check(type(casinoWindow) == "function", "the Casino's window is there")
  -- the R-Chips: the tables' wallet, in the save, never the Pokédollars
  s.money = 50000
  H.chips(100)
  T.check(Cs.money(s) == 100 and not Cs.take(s, 150) and H.chips() == 100, "R-Chips: not enough, nothing taken")
  T.check(Cs.take(s, 40) and H.chips() == 60 and s.money == 50000, "R-Chips: a stake taken, the Pokédollars untouched")
  Cs.pay(s, 90)
  T.eq(H.chips(), 150, "R-Chips: a win paid")
  T.check(store.data.casino.chips == 150 and Cs.money(nil) == 0, "R-Chips: kept in the save (mod.save \"casino\")")
  -- the Cage's side: buying in, cashing out (5% kept, rounded down), the ledger
  local L0 = #H.ledger()
  T.check(Cs.buyIn(s, 25) and s.money == 50000 - 250 and H.chips() == 175, "buying in: 25 R-Chips for ₽250")
  T.check(not Cs.buyIn(s, 10000) and s.money == 49750 and H.chips() == 175, "buying in past the wallet: refused, nothing moved")
  local ok, yen = Cs.cashOut(s, 75)
  T.check(ok and yen == 712 and s.money == 49750 + 712 and H.chips() == 100,
    "cashing out: 75 chips pay ₽712 (₽750 less 5%, rounded down) (" .. tostring(yen) .. ")")
  T.check(not Cs.cashOut(s, 101) and H.chips() == 100, "cashing out more than held: refused")
  T.eq(Cs.cashFor(1), 9, "one chip cashed: ₽9")
  local Ld = H.ledger()
  T.check(#Ld == L0 + 2 and Ld[1].kind == "cash" and Ld[1].chips == -75 and Ld[1].yen == 712 and Ld[2].kind == "buy"
    and Ld[2].chips == 25 and Ld[2].yen == -250 and type(Ld[1].t) == "number", "the ledger: the buy-in and the cash-out, newest first")
  s.money = 999000
  H.chips(20000)
  Cs.cashOut(s, 10000)
  T.check(s.money <= 999999, "cashing out: the wallet never past its most (" .. s.money .. ")")
  s.money = 50000
  H.chips(5000)
  -- the counts and the tickets
  T.eq(Cs.ticketsFor(100, 900), 0, "tickets: nothing under ten times the stake")
  T.eq(Cs.ticketsFor(100, 1000), 1, "tickets: one per 100 R-Chips staked at ten times")
  T.eq(Cs.ticketsFor(500, 18000), 10, "tickets: two per 100 at thirty times")
  T.eq(Cs.ticketsFor(50, 1800), 0, "tickets: none for a stake under 100")
  local before = Cs.tickets()
  local got = Cs.record("roulette", 200, 7200)
  T.check(got == 4 and Cs.tickets() == before + 4, "a long shot's win gives Rocket Tickets (" .. tostring(got) .. ")")
  local st = Cs.stats("roulette")
  T.check(st.plays == 1 and st.staked == 200 and st.won == 7200 and st.best == 7000, "a round's counts kept")
  T.check(store.data.casino and store.data.casino.stats.roulette == st, "in the save (mod.save \"casino\")")
  Ld = H.ledger()
  T.check(Ld[1].kind == "round" and Ld[1].game == "roulette" and Ld[1].chips == 7000 and Ld[1].tickets == 4,
    "the ledger: the round's net, its tickets")
  -- (never more than its most, the oldest dropped)
  for i = 1, Cs.LEDGER + 5 do Cs.log("round", "race", i) end
  T.check(#H.ledger() == Cs.LEDGER and H.ledger()[1].chips == Cs.LEDGER + 5, "the ledger: " .. Cs.LEDGER .. " at most, newest first")
  store.data.casino.ledger = nil
  T.check(#H.ledger() == 0, "the ledger: empty with nothing done")
  -- a save kept before R-Chips: its counts, Hold'em's seat and a held stake moved over (nothing lost)
  do
    local was = store.data.casino
    store.data.casino = { stats = { roulette = { plays = 3, staked = 1500, won = 4205, best = 2705 } },
                          holdem = { table = 2, stack = 1234, bought = 1000, pot = 15, v = 2 }, open = { blackjack = 300 } }
    local d = Cs.data()
    T.check(d.v == 3 and d.chips == 0 and d.stats.roulette.staked == 150 and d.stats.roulette.won == 420
      and d.stats.roulette.best == 270, "an old save: its counts in R-Chips")
    T.check(d.holdem.stack == 124 and d.holdem.pot == 2 and d.holdem.bought == 100, "an old save: Hold'em's stack and pot rounded up to chips")
    s.money = 1000
    T.check(Cs.void(s, "blackjack") == 0 and s.money == 1300 and H.chips() == 0, "an old save: a stake held then given back as Pokédollars")
    store.data.casino = was
    s.money = 50000
  end
  -- cards
  T.check(Cs.rankOf(1) == 2 and Cs.rankOf(13) == 14 and Cs.suitOf(13) == 1 and Cs.suitOf(14) == 2 and Cs.rankOf(52) == 14
    and Cs.suitOf(52) == 4 and Cs.card(14, 1) == 13 and Cs.card(2, 4) == 40, "cards: 1..52, ranks 2..14, four suits")
  local deck = Cs.shuffle({}, 2)
  local count, moved = {}, 0
  for i, c in ipairs(deck) do
    count[c] = (count[c] or 0) + 1
    if c ~= (i - 1) % 52 + 1 then moved = moved + 1 end
  end
  local whole = #deck == 104
  for c = 1, 52 do if count[c] ~= 2 then whole = false end end
  T.check(whole and moved > 60, "a shuffled shoe: every card of both packs, in a new order")
  -- the species there are
  T.check(Cs.has(25) and Cs.nameOf(25) == "Pikachu", "a Pokémon's name as shown (" .. tostring(Cs.nameOf(25)) .. ")")
  T.check(next(Cs.pmd) ~= nil and Cs.pmd["68"] and Cs.pmd["68"].anims.Attack and Cs.pmd["78"].anims.Walk,
    "the sprites' data (src/pmd_data.lua)")
  local files = 0
  for key, rec in pairs(Cs.pmd) do
    local f = io.open("mods/woob_os/" .. rec.file, "rb")
    if f then f:close() files = files + 1 else T.check(false, "no sheet for " .. key) end
  end
  T.check(files >= 60, "a sheet for every sprite (" .. files .. ")")

  -- the game saving with a round open (Cs.settleAll, on save.writing): Rocket Slots' reels here; each table's in
  -- its part
  do
    H.chips(10000)
    local won
    for _ = 1, 400 do
      local ok, r = Sl.spin(s, 1, 20)
      if ok and r.pays > 0 then won = r break end
      Sl.collect(s)
    end
    T.check(won ~= nil, "(a winning spin)")
    if won then
      local m, tk, cash = H.chips(), Sl.tickets(), s.money
      local written = { money = cash }
      local banked = Cs.settleAll(s, written)
      T.check(banked == won.pays and H.chips() == m + won.pays and s.money == cash and written.money == cash
        and Sl.tickets() == tk + won.tickets, "the game saving with the reels turning: Volt Switch Slots' win paid now, in R-Chips")
      local pays, tickets = Sl.collect(s)
      T.check(pays == won.pays and tickets == won.tickets and H.chips() == m + won.pays and Sl.tickets() == tk + won.tickets,
        "the reels stop: the same win told, nothing paid twice")
      local Lr = H.ledger()[1]
      T.check(Lr and Lr.kind == "round" and Lr.game == "slots" and Lr.chips == won.pays - won.cost, "the spin in the ledger, its net")
    end
    T.check(Cs.settleAll(s, { money = 1 }) == 0 and Cs.settleAll(nil) == 0, "nothing open: nothing settled")
    if store.data.slots then store.data.slots.free = nil end
    -- (a slots save kept before R-Chips: its counts in chips, a free spin's bet step kept)
    local was = store.data.slots
    store.data.slots = { tickets = 7, v = 2, bits = 47, stats = { spins = 9, bet = 1230, won = 999, jackpots = 0 },
                         free = { left = 3, level = 4, lines = 5, total = 0 } }
    local sd = Sl.stats()
    T.check(store.data.slots.v == 3 and sd.bet == 123 and sd.won == 99 and store.data.slots.bits == 4
      and Sl.freeState().level == 4 and Sl.tickets() == 7, "an old slots save: its counts in R-Chips, the free spins' bet kept")
    store.data.slots = was
    s.money = 50000
    H.chips(5000)
  end

  -- ------- the lobby
  local W = H.open()
  T.check(W.title == "R//OCKET.EXE" and W.state.sub == nil, "R//OCKET.EXE opens at its lobby")
  H.draw(W, false, 30)
  T.check(H.hasHit(9001), "a tile for each game")
  T.check(not H.press(W, "b"), "B in the lobby: the window's to close")
  -- Rocket Slots, by buttons; B there comes back
  T.check(H.press(W, "a") and W.state.id == "slots" and W.state.sub ~= nil, "A: the first game opens (Rocket Slots)")
  H.draw(W, false, 30)
  T.check(H.hasHit(9100), "a way back on the screen")
  T.check(H.press(W, "b") and W.state.sub == nil, "B: back to the lobby")
  W.tap(9001)
  T.check(W.state.id == "slots", "a tap on its tile opens it")
  W.tap(9100)
  T.check(W.state.sub == nil, "a tap on the round arrow: back")
  T.check(H.press(W, "start") and W.state.id == "prizes" and W.state.sub ~= nil and W.state.back == nil, "START: the Prize Center")
  H.draw(W, false, 20)
  T.check(H.hasHit(9100), "the Prize Center: a way back on the screen")
  T.check(H.press(W, "b") and W.state.sub == nil, "B: from the Prize Center back to the lobby")
  -- (the directory: the pad round it, from the last back to the first; the Cage, the Vault and the Ledger)
  H.draw(W, false, 2)
  local games = 0
  for _, id in ipairs(Cs.GAMES) do if env.casinoGames[id] and (id == "slots" or Cs[id]) then games = games + 1 end end
  W.state.cursor = 1
  for _ = 1, games - 1 do H.go(W, "down") end
  T.eq(W.state.cursor, games, "down the directory to the last game")
  H.go(W, "down")
  T.eq(W.state.cursor, 1, "down from the last: round to the first")
  H.go(W, "up")
  T.eq(W.state.cursor, games, "up from the first: round to the last")
  W.state.cursor = 1
  H.draw(W, false, 2)
  T.check(H.hasHit(9101) and H.hasHit(9102) and H.hasHit(9103) and H.hasHit(9104),
    "the lobby: the Vault, PLAY, the Cage and the Ledger")
  W.tap(9002)
  T.check(W.state.cursor == 2 and W.state.sub == nil, "a tap on another game's row: chosen, not opened")
  local second = W.state.cursor
  W.tap(9002)
  T.check(W.state.sub ~= nil, "a second tap: it opens")
  local opened = W.state.id
  W.tap(9100)
  T.eq(W.state.cursor, second, "(back: the same game chosen)")
  W.tap(9102)
  T.check(W.state.sub ~= nil and W.state.id == opened, "PLAY opens the chosen game")
  W.tap(9100)
  W.state.cursor = 1
  if env.casinoGames.cage then
    T.check(H.press(W, "select") and W.state.id == "cage", "SELECT: the Cage")
    H.press(W, "b")
    T.check(H.press(W, "r") and W.state.id == "cage" and W.state.sub.state.tab == 4, "R: the Cage at its Ledger")
    H.press(W, "b")
    W.tap(9104)
    T.check(W.state.id == "cage" and W.state.sub.state.tab == 4, "LEDGER: the Cage at its Ledger")
    W.tap(9100)
    W.tap(9103)
    T.check(W.state.id == "cage" and W.state.sub.state.tab == 1, "the Cage's button: the Cage at its Cash")
    W.tap(9100)
  end
  W.tap(9101)
  T.check(W.state.id == "prizes", "a tap on the Vault's button: the Prize Vault")
  W.tap(9100)
  -- (from Rocket Slots: its own button; back to it after)
  W.tap(9001)
  H.draw(W, false, 10)
  T.check(H.press(W, "r") and W.state.id == "prizes" and W.state.back == "slots", "Rocket Slots' R: the Prize Center")
  T.check(H.press(W, "b") and W.state.id == "slots" and W.state.sub ~= nil, "B there: back to Rocket Slots")
  W.tap(9100)
  W.state.cursor = 1
  H.draw(W, true, 20)
  T.check(H.hasHit(9001) and H.hasHit(9000 + games), "upright: every game's row")
  for i = 1, games do
    W.state.cursor = i
    W.tap(9000 + i)
    T.check(W.state.sub ~= nil, "opens: " .. tostring(W.state.id))
    H.draw(W, false, 20)
    H.draw(W, true, 20)
    if W.state.sub then W.tap(9100) end
  end
  -- (the lobby's draw makes no garbage once warm)
  H.draw(W, false, 200)
  local kb = H.garbageOf(120, function() H.draw(W, false) end)
  T.check(kb < 0.3, ("the lobby's draw: %.2f KB a frame"):format(kb))
  -- its words
  local missing, named = H.words({ "src/apps/casino.lua", "src/casino.lua" }, { "casino", "hint" })
  for _, id in ipairs(Cs.GAMES) do
    named = named + 2
    if not en["casino.game." .. id] then missing[#missing + 1] = "casino.game." .. id end
    if not en["casino.tag." .. id] then missing[#missing + 1] = "casino.tag." .. id end
  end
  T.check(named >= 15 and #missing == 0, "the lobby's words are in English (missing: " .. table.concat(missing, ", ") .. ")")
  W.close()
end

-- ------- each table
for _, part in ipairs({ "slots", "roulette", "blackjack", "holdem", "race", "fight", "prizes", "cage" }) do
  if not ONLY or ONLY == part then
    local chunk = loadfile("mods/woob_os/tests/casino/" .. part .. ".lua")
    if chunk then
      s.money = 50000
      H.chips(5000)
      H.rng(nil)
      local ok, err = pcall(function() chunk()(H) end)
      T.check(ok, part .. ": its checks ran (" .. tostring(err) .. ")")
    elseif ONLY then
      T.check(false, "no tests/casino/" .. part .. ".lua")
    end
  end
end

T.finish("woob_os casino (" .. GAME .. ")")
