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
-- (an update's notice stays out of the way)
if X and X._test and X._test.env.notice then X._test.env.notice.WAIT = math.huge end
local K, env, Cs, Sl = X._test.kit, X._test.env, X._test.casino, X._test.slots
local Settings = X._test.settings
Settings.cache = { read = function() return nil end, write = function() end }
-- (the theme its own, not the local options': the Retro themes' counters change at once)
K.setTheme("light")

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
-- (Meowth's tour: seen, unless a check says otherwise -- never the real Settings)
local tourSeen, tourMarks = true, 0
env.casinoTourSeen = function() return tourSeen end
env.casinoTourMark = function() tourMarks = tourMarks + 1 end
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
  -- (its words still to be merged into lang/en.lua -- CASINO_WORDS/lobby.lua -- count as English here, and are lent
  -- to the mod's own T while the lobby is tested: the hosts' invitations are counted from what English has)
  local lobbyWords, unlend = nil, nil
  do
    local dir = os.getenv("CASINO_WORDS")
    local chunk = dir and loadfile(dir .. "/lobby.lua")
    local ok, extra = pcall(chunk or error)
    if ok and type(extra) == "table" then
      lobbyWords = extra
      for k, v in pairs(extra) do if en[k] == nil then en[k] = v end end
      local Tm = env.T
      if Tm and Tm.has and not Tm.has("host.lobby.rotom.1") then
        local has0, f0, mt = Tm.has, Tm.f, getmetatable(Tm)
        local call0 = mt.__call
        Tm.has = function(k) return extra[k] ~= nil or has0(k) end
        Tm.f = function(k, ...)
          if extra[k] then return string.format(extra[k], ...) end
          return f0(k, ...)
        end
        mt.__call = function(self, k)
          local v = extra[k]
          if v then return v end
          return call0(self, k)
        end
        unlend = function() Tm.has, Tm.f, mt.__call = has0, f0, call0 end
      end
    end
  end
  -- (the lobby itself, caught as the window makes it: its hosts, its feed, what's on its monitor)
  local Lb
  local realLobby = env.casinoLobby
  env.casinoLobby = function(...)
    Lb = realLobby(...)
    return Lb
  end
  local W = H.open()
  env.casinoLobby = realLobby
  T.check(W.title == "R//OCKET.EXE" and W.state.sub == nil, "R//OCKET.EXE opens at its lobby")
  H.draw(W, false, 30)
  T.check(H.hasHit(9001), "a tile for each game")
  T.check(not H.press(W, "b"), "B in the lobby: the window's to close")
  -- Meowth's tour: the first time the lobby's drawn, never again; A walks it through, B ends it; his box plays it again
  do
    tourSeen, tourMarks = false, 0
    local W3 = H.open()
    T.check(W3.tour ~= nil and not W3.tour.active(), "the tour: not before the lobby's been drawn")
    H.draw(W3, false, 2)
    local S3 = W3.tour._test.state
    T.check(W3.tour.active() and tourMarks == 1 and W3.state.tourOut, "the tour: on at the first sight of the lobby, marked seen, Meowth out of his box")
    local names = {}
    for _, stop in ipairs(W3.tour._test.stops) do names[#names + 1] = stop.id end
    T.eq(table.concat(names, " "), "hello cage vault feed games again gift bye", "the tour: its stops in order (wide: every part; the first: the welcome)")
    local chips0, d0 = Cs.money(s), Cs.data()
    T.check(not H.press(W3, "b") == false and W3.state.sub == nil, "the tour: B doesn't close the Casino")
    H.draw(W3, false, 120)
    T.check(W3.tour.active() and W3.tour._test.stops[S3.stop].id == "gift", "the first tour: B goes to the welcome")
    T.eq(Cs.money(s) - chips0, Cs.WELCOME, "the welcome: Cs.WELCOME on the house, as he says so")
    T.check(d0.welcomed == true and Cs.ledger()[1].kind == "gift" and Cs.ledger()[1].game == "welcome",
            "the welcome: kept in the save, in the Ledger")
    T.check(W3.tour._test.stops[S3.stop] and Cs.welcome(s) == 0, "the welcome: once a save")
    H.press(W3, "b")
    H.draw(W3, false, 120)
    T.check(not W3.tour.active() and not W3.state.tourOut, "the tour: B ends it, Meowth back in his box")
    T.eq(Cs.money(s) - chips0, Cs.WELCOME, "the welcome: given once")
    -- (again from his box, and walked through to the end by A)
    T.check(H.hasHit(9106), "the tour: Meowth's box can be tapped")
    W3.tap(9106)
    H.draw(W3, false, 2)
    T.check(W3.tour.active() and tourMarks == 1, "the tour: his box plays it again (still seen once)")
    names = {}
    for _, stop in ipairs(W3.tour._test.stops) do names[#names + 1] = stop.id end
    T.eq(table.concat(names, " "), "hello cage vault feed games again bye", "the tour again: no welcome")
    local chips1 = Cs.money(s)
    local presses, lit = 0, 0
    while W3.tour.active() and presses < 40 do
      H.draw(W3, false, 70)
      if S3.hole then lit = lit + 1 end
      H.press(W3, "a")
      presses = presses + 1
    end
    H.draw(W3, false, 120)
    T.check(not W3.tour.active() and presses >= 9 and lit >= 5, ("the tour: walked through by A (%d presses, %d parts lit)"):format(presses, lit))
    T.eq(Cs.money(s), chips1, "the tour again: nothing given")
    T.check(H.press(W3, "a") and W3.state.sub ~= nil, "the tour over: the lobby's own buttons again")
    W3.close()
    -- (a second Casino: seen, it doesn't play)
    local W4 = H.open()
    tourSeen = true
    H.draw(W4, false, 5)
    T.check(not W4.tour.active(), "the tour: seen, never again on its own")
    W4.close()
    -- garbage while it plays
    tourSeen = false
    local W5 = H.open()
    H.draw(W5, false, 90)
    local kb = H.garbageOf(60, function() H.draw(W5, false) end)
    T.check(W5.tour.active() and kb < 0.3, ("the tour: %.2f KB a frame while it plays"):format(kb))
    W5.close()
    -- (the first tour, the window closed before the welcome: given all the same)
    local d = Cs.data()
    d.welcomed = nil
    local chips2 = Cs.money(s)
    local W6 = H.open()
    H.draw(W6, false, 2)
    T.check(W6.tour.active(), "a first tour")
    W6.close()
    T.check(Cs.money(s) - chips2 == Cs.WELCOME and d.welcomed == true, "the window closed mid-tour: the welcome given")
    tourSeen = true
    -- Meowth's day: the lobby's first opening on a day, Cs.DAILY from his box; not again that day
    d.giftDay = Cs.dayOf(os.time() - 86400)
    local chips3 = Cs.money(s)
    local W7 = H.open()
    H.draw(W7, false, 30)
    T.check(not W7.tour.active() and Cs.money(s) - chips3 == Cs.DAILY and d.giftDay == Cs.dayOf(),
            "a new day: Cs.DAILY on the house, the tour not played")
    T.check(Cs.ledger()[1].kind == "gift" and Cs.ledger()[1].game == "daily", "the day's gift: in the Ledger")
    local hs = W7.tour._test.host
    T.check(hs and hs.text:find(tostring(Cs.DAILY), 1, true) ~= nil, "Meowth says so (" .. tostring(hs and hs.text) .. ")")
    local kb7 = H.garbageOf(60, function() H.draw(W7, false) end)
    T.check(kb7 < 0.3, ("the day's gift: %.2f KB a frame while he says so"):format(kb7))
    W7.close()
    local W8 = H.open()
    H.draw(W8, false, 30)
    T.eq(Cs.money(s) - chips3, Cs.DAILY, "the same day again: nothing more")
    W8.close()
    T.eq(Cs.daily(s, os.time()), 0, "Cs.daily: once a day")
  end
  -- the head in the title strip's place: [< EXIT] in the lobby closes the app; a game's is [< LOBBY]
  T.check(W.ownTitle == true, "the Casino draws its own title strip (no desktop strip and close button over it)")
  T.check(H.hasHit(9105) and not H.hasHit(9100), "the lobby's head: [< EXIT]")
  do
    local closed = 0
    local ctx2 = { session = s, closeWindow = function() closed = closed + 1 end }
    local W2 = casinoWindow(ctx2, env)
    H.draw(W2, false, 5)
    W2.tap(9105)
    T.eq(closed, 1, "[< EXIT]: the app closes")
    W2.open("roulette")
    H.draw(W2, false, 5)
    T.check(H.hasHit(9100) and not H.hasHit(9105), "a game's head: [< LOBBY]")
    W2.tap(9100)
    T.check(W2.state.sub == nil and closed == 1, "[< LOBBY]: back to the lobby, the app still open")
    W2.close()
  end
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
  -- (Volt Switch Slots has no way to the Vault of its own: R / L stay on the machine)
  W.tap(9001)
  H.draw(W, false, 10)
  H.press(W, "r")
  H.press(W, "l")
  T.check(W.state.id == "slots" and W.state.sub ~= nil, "Volt Switch Slots' L / R: still the machine")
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
  -- ------- the lobby's own screen: the hosts on its monitor, the channel change, the feed, every shape
  T.check(type(Lb) == "table" and type(Lb._test) == "table" and W.state.sub == nil, "the lobby is there, back at it")
  local Hs = env.casinoHs
  local lt = Lb._test
  local function at(i)
    W.state.cursor = i
    H.draw(W, false, 2)
  end
  local function idAt(i)
    local n = 0
    for _, id in ipairs(Cs.GAMES) do
      if env.casinoGames[id] and (id == "slots" or Cs[id]) then
        n = n + 1
        if n == i then return id end
      end
    end
  end
  local function indexOf(want)
    for i = 1, games do if idAt(i) == want then return i end end
  end
  -- every game has its host: a sprite and faces for each, three invitations at least in its own voice
  local hostsOk, linesOk, lineN, longest = true, true, 0, 0
  local seen = {}
  for i = 1, games do
    local id = idAt(i)
    local keys = Lb.HOSTS[id]
    if type(keys) ~= "table" or #keys < 1 or not lt.hosts[id] then
      hostsOk = false
      T.check(false, "no host for " .. tostring(id))
    else
      for k, key in ipairs(keys) do
        if not (Cs.pmd[key] and Cs.pmd[key].anims.Idle and Cs.pmd[key .. "_f"] and Cs.pmd[key .. "_f"].anims.Normal) then
          hostsOk = false
          T.check(false, "no sprite or face for " .. key)
        end
        if not en["host.name." .. key] or not (lt.hosts[id][k] and lt.hosts[id][k].name) then
          hostsOk = false
          T.check(false, "no name for " .. key)
        end
        local n = 0
        while en["host.lobby." .. key .. "." .. (n + 1)] do
          n = n + 1
          local line = en["host.lobby." .. key .. "." .. n]
          longest = math.max(longest, #line)
          if seen[line] or line:find("%%") then linesOk = false end
          seen[line] = true
        end
        lineN = lineN + n
        if n < 3 or not lt.greet[key] or lt.greet[key].n ~= n then
          linesOk = false
          T.check(false, ("%s: %d invitations in English, %s in the lobby"):format(key, n, tostring(lt.greet[key] and lt.greet[key].n)))
        end
      end
    end
  end
  T.check(hostsOk, "the lobby: a host for every game, a sprite, faces and a name for each")
  T.check(linesOk and lineN >= 21 and longest <= 60,
    ("the lobby: three invitations a host at least, each its own, none long (%d lines, the longest %d letters)"):format(lineN, longest))
  T.check(Lb.HOSTS.race and #Lb.HOSTS.race == 2, "Flame Body Derby has its two")
  -- the drum under a finger: dragged, flicked, caught, tapped, wheeled
  do
    at(1)
    H.pass(1.5, W)
    local mv = lt.mv
    T.check(mv.drumF == Lb.geo.f, "the drum: drawn (this shape has it)")
    local x, y, row = mv.dx + mv.dw / 2, mv.dy + mv.dh / 2, mv.dstep
    local function to(phase, yy, id) return W.pointer(phase, x, yy, id or 1) end
    T.check(to("pressed", y) and not to("released", y) and W.state.cursor == 1, "a press that never moved: a tap's, not the drum's")
    T.check(not W.pointer("pressed", mv.dx - 5, y, 1), "a press beside the drum: not its")
    W.pointer("released", mv.dx - 5, y, 1)
    to("pressed", y)
    for i = 1, 24 do to("moved", y - row * 2.3 * i / 24) H.draw(W, false, 1) end
    T.check(math.abs(mv.disp - 3.3) < 0.01 and W.state.cursor == 1 and lt.mv.show == idAt(1),
      ("dragged up 2.3 rows: it follows (%.2f), the game not picked yet"):format(mv.disp))
    H.pass(0.3, W)
    T.check(math.abs(mv.disp - 3.3) < 0.01, "held still: it stays")
    T.check(to("released", y - row * 2.3) and W.state.cursor == 3, "let go: the nearest game")
    H.pass(1.5, W)
    T.check(mv.disp == 3 and not mv.left and lt.mv.show == idAt(3), "it comes to rest on it, and the monitor shows it")
    -- (stopped, then a last small move: the speed from before is forgotten)
    at(1)
    H.pass(1.5, W)
    to("pressed", y)
    for i = 1, 5 do to("moved", y - row * 0.3 * i) H.draw(W, false, 1) end
    H.pass(0.3, W)
    to("moved", y - row * 1.9)
    H.pass(0.2, W)
    to("released", y - row * 1.9)
    T.check(W.state.cursor == 3, "stopped before letting go: no run-on (game " .. W.state.cursor .. ")")
    H.pass(1.5, W)
    -- (a flick runs on past where the finger left it, round the end)
    to("pressed", y)
    for i = 1, 5 do to("moved", y + row * 0.25 * i) H.draw(W, false, 1) end
    to("released", y + row * 1.25)
    local went = mv.left
    T.check(went and went < -1.5, "flicked down: it runs on (" .. tostring(went) .. " rows)")
    local target = W.state.cursor
    H.draw(W, false, 3)
    T.check(to("pressed", y) and not mv.left and to("released", y), "pressed while it turns: caught, and no tap")
    H.pass(1.5, W)
    T.check(mv.disp == W.state.cursor and target >= 1 and target <= games, "at rest on a game")
    -- (another finger's no matter; a game opened under a held finger lets it go)
    to("pressed", y, 1)
    to("moved", y - row, 1)
    T.check(not to("moved", y - row * 3, 2), "another finger doesn't turn it")
    W.open(idAt(1))
    T.check(not mv.hold, "a game opened with a finger on the drum: let go")
    W.pointer("released", x, y, 1)
    W.leave()
    H.draw(W, false, 2)
    T.check(W.state.sub == nil and to("pressed", y) and not to("released", y), "back in the lobby: the drum answers again")
    at(1)
    H.pass(1.5, W)
    W.scroll(-10, K.ox + x * K.sc, K.oy + y * K.sc)
    T.check(W.state.cursor == 2, "the mouse's wheel over it: the next game")
    W.scroll(10, K.ox + x * K.sc, K.oy + y * K.sc)
    W.scroll(10, K.ox + (mv.dx - 5) * K.sc, K.oy + y * K.sc)
    T.check(W.state.cursor == 1, "and back; beside it, nothing")
    at(2)   -- (the first game's host has yet to speak, for the checks below)
    H.pass(1.5, W)
  end
  -- the chosen game's host invites, in turn; another game: the picture rolls over, the old host stops, the new one speaks
  if Hs and hostsOk and linesOk then
    at(1)
    local first = idAt(1)
    local h1 = lt.hosts[first][1]
    H.pass(1.2, W)
    T.check(lt.mv.show == first and Hs.talking(h1) and seen[h1.text], "the lobby: the chosen game's host says its invitation (" .. tostring(h1.text) .. ")")
    local said = h1.text
    H.pass(9, W)
    T.check(not Hs.talking(h1), "its invitation is put away after a while (the plate with its name shows)")
    H.pass(5, W)
    T.check(Hs.talking(h1) and seen[h1.text] and h1.text ~= said, "then it says another (" .. tostring(h1.text) .. ")")
    -- (down: the next game; the picture rolls over from the old one, the way the drum turned)
    H.go(W, "down")
    H.draw(W, false, 2)
    local second = idAt(2)
    T.check(W.state.cursor == 2 and lt.mv.show == second and lt.mv.from == first and lt.mv.chDir == 1,
      "the lobby: another game and the monitor rolls over to it (from " .. tostring(lt.mv.from) .. ")")
    T.check(not Hs.talking(h1), "the old game's host stops talking")
    H.pass(0.3, W)
    T.check(lt.mv.from == first, "(the roll takes a moment)")
    H.pass(0.9, W)
    local h2 = lt.hosts[second][1]
    T.check(lt.mv.from == false and Hs.talking(h2) and seen[h2.text], "the roll done, the new host invites (" .. tostring(h2.text) .. ")")
    H.go(W, "up")
    H.go(W, "up")
    H.draw(W, false, 2)
    T.check(W.state.cursor == games and lt.mv.show == idAt(games) and lt.mv.chDir == -1, "up past the first: round to the last, rolling the other way")
    H.pass(1, W)
    -- (the Derby's two take turns)
    local ri = indexOf("race")
    if ri then
      at(ri)
      H.pass(1.2, W)
      local hs = lt.hosts.race
      local who1 = hs.said
      T.check(Hs.talking(hs[who1]) and not Hs.talking(hs[who1 == 1 and 2 or 1]), "the Derby: one of the two invites")
      H.pass(13, W)
      T.check(hs.said ~= who1 and Hs.talking(hs[hs.said]), "the Derby: then the other")
    end
    -- (a game opened and left: the host says hello again)
    at(1)
    H.pass(1, W)
    W.tap(9102)
    H.draw(W, false, 5)
    W.tap(9100)
    T.check(not Hs.talking(h1), "(back from a game: quiet a moment)")
    H.pass(1, W)
    T.check(Hs.talking(h1), "back in the lobby: the host invites again")
  end
  -- the feed: the Ledger's newest entries, a row each; none: it says so and still draws
  do
    store.data.casino.ledger = nil
    Lb.refresh()
    H.draw(W, false, 3)
    T.check(lt.feed.n == 0 and H.hasHit(9104), "the feed: nothing yet (the Ledger still a tap away)")
    Cs.buyIn(s, 200)
    Cs.record("roulette", 100, 350)
    Cs.record("blackjack", 50, 0)
    Cs.record("race", 100, 100)
    Cs.log("prize", nil, 0, { name = "Master Ball", tickets = -250 })
    Cs.log("pawn", nil, 800, { name = "Snorlax", dex = 143 })
    Cs.cashOut(s, 120)
    local Lg = H.ledger()
    Lg[#Lg].t = Lg[#Lg].t - 7500
    Lb.refresh()
    local f = lt.feed
    T.check(f.n == 7 and f.kind[1] == "cash" and f.chips[1] == -120 and f.kind[2] == "pawn" and f.title[2] == "Snorlax"
      and f.kind[3] == "prize" and f.tickets[3] == -250 and f.title[3] == "Master Ball", "the feed: the newest first, what each was")
    T.check(f.kind[4] == "round" and f.game[4] == "race" and f.tone[4] == 0 and f.tag[4] == en["casino.feed.even"]
      and f.tone[5] == -1 and f.tag[5] == en["casino.feed.lost"] and f.tone[6] == 1 and f.tag[6] == en["casino.feed.won"]
      and f.title[6] == en["casino.game.roulette"], "the feed: a round is its game, won, lost or even")
    T.check(f.ago[1] == en["casino.feed.now"] and f.ago[7] == en["casino.feed.h"]:format(2), "the feed: how long ago (" .. tostring(f.ago[7]) .. ")")
    for _ = 1, 12 do Cs.record("fight", 10, 0) end
    Lb.refresh()
    T.check(lt.feed.n == 8, "the feed: eight rows at most")
    H.draw(W, false, 3)
    store.data.casino.ledger = nil
    Lb.refresh()
  end
  -- the prize drop is one of the Vault's prizes (the dearest limited one, when there are any)
  do
    local list = Sl.prizes()
    local d = lt.drop
    if #list > 0 then
      local isOne = false
      for _, p in ipairs(list) do if p == d.p then isOne = true end end
      T.check(isOne and (not d.limited or (Sl.limitedCount and Sl.limitedCount() > 0)), "the prize drop: one of the Prize Vault's prizes")
    else
      T.check(d.p == false, "no prizes: no prize drop")
    end
  end
  -- every shape: the rows and the ways out each has (wide, the Kanto Gear panel, upright and tall, upright and small)
  local function shape(w, h, name, rows, ledger)
    W.state.cursor = 1
    H.drawIn(W, w, h, 3)
    local got = 0
    for i = 1, games do if H.hasHit(9000 + i) then got = got + 1 end end
    T.check(got >= rows and H.hasHit(9001) and H.hasHit(9002) and H.hasHit(9000 + games),
      ("%s: the chosen game's row and its neighbours' (%d of %d rows)"):format(name, got, games))
    T.check(H.hasHit(9102) and H.hasHit(9101) and H.hasHit(9103), name .. ": PLAY, the Vault and the Cage")
    T.check(H.hasHit(9104) == ledger, name .. (ledger and ": the Ledger" or ": no room for the feed"))
  end
  shape(260, 130, "wide", 5, true)
  shape(204, 108, "4:3", 5, true)
  shape(152, 120, "the Kanto Gear panel", 3, true)
  shape(164, 210, "upright", 3, true)
  shape(120, 140, "upright, small", games, false)
  shape(115, 138, "upright, smaller", games, false)
  -- (a body with no room for the foot still draws, and still plays)
  H.drawIn(W, 96, 64, 3)
  T.check(H.hasHit(9102) and H.hasHit(9001), "a tiny body: a row and PLAY")
  -- the lobby's draw makes no garbage once warm: every shape, every host's every line shown once first
  if Hs and lt.greetNow then
    for _ = 1, 4 do
      for i = 1, games do
        at(i)
        lt.greetNow(idAt(i))
        H.draw(W, false, 2)
        H.draw(W, true, 2)
        H.drawIn(W, 164, 210, 2)
        H.drawIn(W, 152, 120, 2)
      end
    end
  end
  W.state.cursor = 1
  H.draw(W, false, 200)
  local kb = H.garbageOf(120, function() H.draw(W, false) end)
  T.check(kb < 0.3, ("the lobby's draw: %.2f KB a frame"):format(kb))
  H.draw(W, true, 100)
  kb = H.garbageOf(120, function() H.draw(W, true) end)
  T.check(kb < 0.3, ("the lobby's draw, upright: %.2f KB a frame"):format(kb))
  H.drawIn(W, 164, 210, 100)
  kb = H.garbageOf(120, function() H.drawIn(W, 164, 210) end)
  T.check(kb < 0.3, ("the lobby's draw, upright and tall: %.2f KB a frame"):format(kb))
  H.drawIn(W, 152, 120, 100)
  kb = H.garbageOf(120, function() H.drawIn(W, 152, 120) end)
  T.check(kb < 0.3, ("the lobby's draw, the Kanto Gear panel: %.2f KB a frame"):format(kb))
  -- (and while the cursor goes round: the picture rolling over, the hosts speaking)
  local step = 0
  kb = H.garbageOf(240, function()
    step = step + 1
    if step % 40 == 0 then H.go(W, "down") end
    H.draw(W, false)
  end)
  T.check(kb < 0.3, ("the lobby's draw, going round the games: %.2f KB a frame"):format(kb))
  W.state.cursor = 1
  -- its words
  local missing, named = H.words({ "src/apps/casino.lua", "src/casino.lua", "src/apps/casino_lobby.lua" },
    { "casino", "hint", "ledger", "slots", "race" })
  for _, id in ipairs(Cs.GAMES) do
    named = named + 2
    if not en["casino.game." .. id] then missing[#missing + 1] = "casino.game." .. id end
    if not en["casino.tag." .. id] then missing[#missing + 1] = "casino.tag." .. id end
  end
  T.check(named >= 40 and #missing == 0, "the lobby's words are in English (missing: " .. table.concat(missing, ", ") .. ")")
  T.check(lobbyWords == nil or (env.T.has and env.T.has("casino.hostedBy")),
    "the lobby's new words are the mod's English for it (until they're merged: CASINO_WORDS=<their folder>)")
  W.close()
  if unlend then unlend() end
end

-- ------- each table
for _, part in ipairs({ "slots", "roulette", "blackjack", "holdem", "race", "fight", "prizes", "cage", "dojo" }) do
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
