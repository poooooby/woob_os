-- HeartGold / SoulSilver's models (src/gen4/*.lua, src/ds/apps.lua) over the real cart: Boxes, the Bag, Mail, the
-- Mart, the port and the play-tied apps. Needs HeartGold imported (skipped without it).
--   luajit mods/woob_os/tests/gen4_models_test.lua [heartgold|soulsilver]  (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_models_test: skipped (HeartGold isn't imported)") return end
f0:close()
local cart = Cart.new(function(path)
  local f = io.open(GAME .. "/" .. Cart.fileFor(path), "rb")
  if not f then return nil end
  local d = f:read("*a")
  f:close()
  return d
end, GAME)

local n, bad = 0, 0
local function check(what, ok, more)
  n = n + 1
  if not ok then bad = bad + 1 print("FAIL " .. what .. (more ~= nil and "  (" .. tostring(more) .. ")" or "")) end
end
math.randomseed(7)

local function player()
  local p = require("tests.gen4.support.goldenrod_save")(0, 155)
  p.version = GAME
  -- (what every Continue does to a save)
  require("src.core.game4.SaveCheck").prepare(cart, p)
  return p
end
local Dialogue = require("src.core.game4.Dialogue")
local game = { cart = cart, version = GAME, player = player(), dialogue = Dialogue.new(cart), time = 0,
               effect = function() end }
local cried = 0
game.audio = { cry = function() cried = cried + 1 end, effect = function() end }

local function load(path)
  local f = assert(loadfile(ROOT .. path))
  local ok, v = pcall(f)
  return ok and v or nil
end
local errors = {}
local H = { gen = 4, game = function() return game end, session = function() return game.player end }
function H.engine(name)
  -- (the loader gives a mod this generation's modules only)
  local other = tonumber(name:match("gen(%d)") or name:match("game(%d)"))
  if other and other ~= 4 then errors[name] = "another generation's" return nil end
  local ok, m = pcall(require, name)
  if not ok and not name:find("^love") then errors[name] = m end
  return ok and type(m) == "table" and m or nil
end
function H.naming(screen, done) H.asked = screen screen.onAccept = done end
local T = load("src/i18n.lua")({ read = function(path) local f = io.open(ROOT .. path, "rb") if not f then return nil end
  local d = f:read("*a") f:close() return d end,
  list = function() return { "en.lua", "de.lua", "fr.lua", "es.lua", "it.lua", "ja.lua", "nb.lua", "pt-br.lua" } end,
  log = function() end })
T.set("en")

-- mod.save as the loader keeps one: tables by reference
local store = {}
local mod = { id = "woob_os", assets = {}, save = { get = function(_, k) return store[k] end, set = function(_, k, v) store[k] = v end },
              events = { on = function() end } }
local env = { now = os.clock, K = { rescissor = function() end, TYPE = {} }, se = function() end }
local posted = {}
local shared, G4 = {}, {}
for _, k in ipairs({ "bank", "auction", "slots", "gts", "swarm", "journal", "challenges", "errands", "news" }) do
  shared[k] = load("src/" .. k .. ".lua")
end
for _, k in ipairs({ "data", "art", "port", "boxes", "items", "mail", "mart", "hall", "play", "dex", "phone", "radio", "photos", "capsules" }) do
  G4[k] = load("src/gen4/" .. k .. ".lua")
end
local Play = load("src/ds/apps.lua")({ mod = mod, env = env, host = H, kit = env.K, T = T, settings = nil,
  option = function(_, d) return d end, load = load, warn = function(...) print("warn", string.format(...)) end,
  notify = function(kind, data, _, app) posted[#posted + 1] = { kind, data, app } end, game = G4, shared = shared, windows = {} })
check("the models are made", Play ~= nil)
for _, k in ipairs({ "gd", "port", "bx", "inv", "mb", "hall", "mart", "bank", "auction", "slots", "casino", "gts", "cage",
                     "dojo", "swarm", "journal", "challenges", "errands", "news", "owned" }) do check("env." .. k, env[k] ~= nil) end
local Gd, Pt, Bx, Inv, Mb, Mt = env.gd, env.port, env.bx, env.inv, env.mb, env.mart
local I = require("src.core.game4.Inventory")
local p = game.player

-- ------- facts
check("a species' name", Gd.speciesName(25) == "Pikachu", Gd.speciesName(25))
check("a move's", Gd.moveName(1) == "Pound", Gd.moveName(1))
check("an item's", Gd.itemName("I17") == "Potion", Gd.itemName("I17"))
check("a machine names its move", Gd.itemName("I340"):find("^TM13 Ice Beam") ~= nil, Gd.itemName("I340"))
check("types by Gen 3's numbers", Gd.typesOf(6)[1].id == 10 and Gd.typesOf(6)[2].id == 2)
check("a type in WoobOS's words", Gd.typeName(13) == T("type.13"))
for name, id in pairs(Gd.ID) do check("item " .. name, Gd.item(Gd.key(id)) ~= nil, id) end
-- (every Gen 3 item number translated is the item of the same name)
do
  local WORDS = { [68] = "Rare Candy", [110] = "Nugget", [1] = "Master Ball", [4] = "Poké Ball", [13] = "Potion",
    [14] = "Antidote", [19] = "Full Restore", [22] = "Super Potion", [24] = "Revive", [34] = "Ether", [69] = "PP Up", [45] = "Sacred Ash",
    [83] = "Super Repel", [85] = "Escape Rope", [98] = "Leaf Stone", [103] = "TinyMushroom", [111] = "Heart Scale", [133] = "Cheri Berry",
    [142] = "Sitrus Berry", [167] = "Belue Berry", [168] = "Liechi Berry", [174] = "Starf Berry", [71] = "PP Max", [80] = "Poké Doll" }
  for g3, word in pairs(WORDS) do
    check("Gen 3's item " .. g3 .. " is " .. word, Pt.itemName(g3) == word, Pt.itemName(g3))
  end
  for g3 in pairs(Pt.ITEM) do check("item " .. g3 .. " here", Gd.item(Pt.item(g3)) ~= nil) end
end
-- (every item number the shared models give away has one here)
for _, file in ipairs({ "challenges", "errands", "gts", "slots" }) do
  local src = io.open(ROOT .. "src/" .. file .. ".lua", "rb"):read("*a")
  for num in src:gmatch("item = (%d+)") do check(file .. " gives item " .. num, Pt.item(tonumber(num)) ~= nil and Gd.item(Pt.item(tonumber(num))) ~= nil) end
end
for _, e in ipairs(env.slots.HIGH_ITEMS) do check("a sought-after " .. e.id, Gd.item(Pt.item(e.id)) ~= nil) end

-- ------- making and giving
local mon = Pt.make(25, 12, { shiny = true })
check("a shiny made", mon and Pt.shiny(mon) and mon.level == 12 and #mon.moves > 0 and Gd.hp(mon) > 0)
check("a plain one", not Pt.shiny(Pt.make(25, 12, {})))
local st = Pt.make(1, 30, { ot = "Red", otId = 4242, ivs = { hp = 31, atk = 1, def = 2, spa = 3, spd = 4, spe = 5 } })
check("a stranger's, with its IVs", st.ot == "Red" and st.otId == 4242 and Pt.ivsOf(st).hp == 31 and Pt.ivsOf(st).spa == 3 and Pt.ivsOf(st).spe == 5)
check("it's strange to the player, hatched near the Day Care", st.otId == 4242 and st.eggLocation == 2000 and st.metLocation == 182)
-- (a save with one of ours in it is one the engine takes)
local function valid(why)
  local ok, C = pcall(require, "src.core.game4.SaveCheck")
  if not ok then return end
  local fine, reason = C.check(cart, p, game.world)
  check("the engine takes the save after " .. why, fine, reason)
end
p.party = { p.party[1], unpack(p.party, 2) }
while #p.party > 2 do p.party[#p.party] = nil end
p.box = {}
Bx.reload()
check("into the party", Pt.give(p, mon) == "party" and p.party[#p.party] == mon and p.caught["25"] ~= nil)
while #p.party < 6 do Pt.give(p, Pt.make(16 + #p.party, 9, {})) end
local seventh = Pt.make(129, 9, {})
check("into the open box", Pt.give(p, seventh) == "pc" and seventh.pcSlot == (Bx.current(p) - 1) * 30 + 1)
check("found there", Bx.boxMons(p, Bx.current(p))[1] == seventh and Bx.count(p, Bx.current(p)) == 1)
valid("giving")
local before = Gd.level(mon)
check("EXP levels it up", Pt.addExp(p, mon, 20000) > 0 and Gd.level(mon) > before)
check("a trade evolution", Pt.tradeTarget(Pt.make(64, 20, {})) == 65)
check("Onix without its Metal Coat", Pt.tradeTarget(Pt.make(95, 20, {})) == nil)
do
  local o = Pt.make(95, 20, {})
  o.item = Gd.ID.METAL_COAT
  check("with it", Pt.tradeTarget(o) == 208)
  check("and evolved", Pt.evolve(p, o, 208) and o.species == 208, o.species)
end

-- ------- Boxes
do
  local function party(i) return Bx.addr("party", i) end
  local function box(b, i) return Bx.addr("box", i, b) end
  local a = p.party[3]
  local before = #p.party
  local held = assert(Bx.take(p, { party(3) }))
  check("taken from the party", held.n == 1 and #p.party == before - 1)
  check("put in a box", Bx.place(p, held, box(4, 17)) and Bx.get(p, box(4, 17)) == a and a.pcSlot == 3 * 30 + 17)
  a.hp = 1
  held = assert(Bx.take(p, { box(4, 17) }))
  check("out again, no box place left on it", a.pcSlot == nil and #p.box == 1)
  a.hp = 1
  check("into another box: healed", Bx.place(p, held, box(18, 30)) and Gd.hp(a) == Gd.maxHp(a), Gd.hp(a))
  valid("a move to a box")
  held = Bx.take(p, { party(2) })
  local ok, swapped = Bx.place(p, held, box(18, 30))
  check("a swap", ok and swapped and swapped.mons[1] == a and Bx.get(p, box(18, 30)) ~= a)
  check("the hand back to a party", Bx.place(p, swapped, party(2)) and p.party[2] == a)
  -- a group keeps its shape
  for i, sp in ipairs({ 10, 11, 12 }) do Bx.place(p, { n = 1, mons = { Pt.make(sp, 5, {}) }, origins = { party(1) }, dx = { 0 }, dy = { 0 } }, box(2, ({ 1, 2, 7 })[i])) end
  held = Bx.take(p, { box(2, 1), box(2, 2), box(2, 7) })
  check("a group that fits", Bx.fits(p, held, box(2, 9)) == true)
  check("not over the edge", select(2, Bx.fits(p, held, box(2, 6))) == "no_room")
  Bx.place(p, held, box(2, 9))
  check("its shape kept", Bx.get(p, box(2, 9)).species == 10 and Bx.get(p, box(2, 10)).species == 11 and Bx.get(p, box(2, 15)).species == 12)
  held = Bx.take(p, { box(2, 9), box(2, 10) })
  Bx.putBack(p, held)
  check("put back", Bx.get(p, box(2, 9)).species == 10 and Bx.get(p, box(2, 10)).species == 11 and next(held.mons) == nil)
  -- the last that can battle
  local all = {}
  for i = 1, #p.party do all[i] = party(i) end
  check("the last that can battle stays", select(2, Bx.take(p, all)) == "last_usable")
  -- items, mail, a capsule
  I.add(p, 234, 2)
  local m = p.party[2]
  m.item = nil
  check("an item given", Bx.giveItem(p, m, "I234") and m.item == 234 and I.count(p, 234) == 1)
  check("only one", select(2, Bx.giveItem(p, m, "I234")) == "holding")
  check("shown", Bx.info(m, T).itemName == "Leftovers")
  local okT, id = Bx.takeItem(p, m)
  check("and taken", okT and id == "I234" and m.item == nil and I.count(p, 234) == 2)
  check("a key item isn't held", select(2, Bx.giveItem(p, m, "I450")) ~= nil and m.item == nil)
  m.item = 137
  m.mail = nil
  held = Bx.take(p, { party(2) })
  check("mail stays out of a box", select(2, Bx.fits(p, held, box(3, 1))) == "mail")
  Bx.putBack(p, held)
  m.item = nil
  m.capsule = 1
  held = Bx.take(p, { party(2) })
  check("a Ball Capsule too", select(2, Bx.fits(p, held, box(3, 1))) == "capsule")
  Bx.putBack(p, held)
  check("back in its place", p.party[2] == m)
  m.capsule = nil
  -- names and wallpapers
  check("a box's own name", Bx.boxName(p, 1):find("1") ~= nil, Bx.boxName(p, 1))
  Bx.rename(p, 1, "Fire") check("renamed", Bx.boxName(p, 1) == "Fire" and p.boxNames["1"] == "Fire")
  check("a wallpaper by default", Bx.wallpaper(p, 3) == 3 and Bx.wallpaperCount(p) == 16)
  Bx.setWallpaper(p, 3, 9) check("set", Bx.wallpaper(p, 3) == 9 and p.boxWallpapers["3"] == 8)
  Bx.setWallpaper(p, 3, 20) check("a locked one isn't", Bx.wallpaper(p, 3) == 9)
  local named
  Bx.openNaming(p, 1, function(v) named = v end)
  check("the game's naming screen", H.asked and H.asked.kind == "box" and H.asked.max == 8 and type(H.asked.prompt) == "string")
  H.asked.name = { "W", "O", "O", "B" } H.asked.onAccept() check("its answer", named == "WOOB")
  -- release
  check("released", Bx.release(p, box(2, 9)) == true and Bx.get(p, box(2, 9)) == nil)
  valid("Boxes")
  -- the summary
  local s = Bx.summary(p, st, T)
  check("a summary", s and #s.rows == 6 and #s.moves > 0 and s.abilityName ~= "" and s.evTotal == 0)
  check("its stats in the page's order", s.rows[1].iv == 31 and s.rows[4].iv == 3 and s.rows[6].iv == 5)
  for i, r in ipairs(s.rows) do check("a stat " .. i, r.value > 0) end
  check("hatched, and traded", s.memo == T("sum.hatchedAt"):format(Bx.placeName(182)) .. " " .. T("sum.traded"), s.memo)
  local mine = Bx.summary(p, p.party[1], T)
  local origin
  for _, r in ipairs(mine.info) do if r.label == T("sum.origin") then origin = r.value end end
  check("where one was met", origin and origin ~= "" and not origin:find("%%"), origin)
  check("the EXP to the next level", s.expNext and s.expNext > 0 and s.expPct >= 0 and s.expPct <= 1)
  local a1, a2 = st.moves[1], st.moves[2]
  check("moves trade places", Bx.swapMoves(st, 1, 2) and st.moves[1] == a2 and Bx.summary(p, st, T).moves[1].id == a2, a1)
  -- (nothing made reading a box over and over)
  local v = Bx.boxMons(p, 2)
  for i = 1, 30 do local _ = v[i] end
  collectgarbage() collectgarbage("stop")
  local k = collectgarbage("count")
  for _ = 1, 2000 do for i = 1, 30 do local _ = Bx.boxMons(p, 2)[i] end end
  check("no garbage reading a box", collectgarbage("count") - k < 8, collectgarbage("count") - k)
  collectgarbage("restart")
end

-- ------- more boxes than the game's own (WoobleDex's Bigger PC): the engine's count is what the model follows
do
  local St = require("src.core.game4.boxes.Storage")
  local own = St.boxes
  local function box(b, i) return Bx.addr("box", i, b) end
  check("the game's own", Bx.BOXES == own and Bx.addr("box", 1, own + 1) == nil and Bx.boxMons(p, own + 1) == nil)
  local stood = {}
  local theirs = { count = function() return own + 16 end,
    open = function() stood[#stood + 1] = "open" St.boxes = own + 16 return true end,
    -- (WoobleDex takes its own Boxes out of the save as it closes)
    close = function()
      stood[#stood + 1] = "close"
      St.boxes = own
      if p.boxes then for b = own + 1, own + 16 do p.boxes[b] = nil end end
      return true
    end }
  local up, given = true, theirs
  local Mb = load("src/ds/more_boxes.lua")({ boxes = function() return given end, up = function() return up end,
    changed = function() Bx.reload() end })
  check("opened once", Mb.open() and Mb.open() and #stood == 1 and Bx.BOXES == own + 16)
  Mb.tick()
  check("kept while one of ours is up", Mb.isOpen())
  local mon = Pt.make(25, 9, {})
  local last = own + 16
  check("into the last one", Bx.place(p, { n = 1, mons = { mon }, origins = { box(1, 1) }, dx = { 0 }, dy = { 0 } }, box(last, 30)))
  Bx.reload()
  check("and it stays there", Bx.get(p, box(last, 30)) == mon and Bx.count(p, last) == 1 and Bx.boxMons(p, last)[30] == mon)
  check("its name has its number", Bx.boxName(p, last):find(tostring(last), 1, true) ~= nil, Bx.boxName(p, last))
  local cur = Bx.current(p)
  Bx.setCurrent(p, last)
  check("opened on it", Bx.current(p) == last)
  Bx.setCurrent(p, last + 1)
  check("round to the first", Bx.current(p) == 1)
  Bx.setCurrent(p, cur)
  local held = Bx.take(p, { box(last, 30) })
  check("out again", held ~= nil and held.mons[1] == mon and Bx.count(p, last) == 0)
  up = false
  Mb.tick()
  Mb.tick()
  check("put away with the last of ours", #stood == 2 and stood[2] == "close" and not Mb.isOpen() and Bx.BOXES == own)
  check("not there any more", Bx.addr("box", 1, last) == nil and Bx.count(p, last) == 0)
  given = nil
  check("nothing without WoobleDex", Mb.open() == false and Bx.BOXES == own)
  given = { open = function() return false end, close = function() end }
  check("nor with its option off", Mb.open() == false and not Mb.isOpen())
  given = { open = function() error("no") end, close = function() end }
  check("an error of theirs is no error of ours", Mb.open() == false)
end

-- ------- the Bag, the Mart, Mail
do
  local rows = Inv.bagRows(p, "MEDICINE")
  I.add(p, 17, 3) I.add(p, 26, 1)
  rows = Inv.bagRows(p, "MEDICINE")
  check("the Medicine pocket", #rows >= 2 and rows[1].name ~= "?" and rows[1].qty > 0)
  for _, pk in ipairs(Inv.pockets(p)) do check("words for " .. pk.id, T("pocket." .. pk.id) ~= "pocket." .. pk.id) end
  check("sorted by name", Inv.sortPocket(p, "MEDICINE", "name"))
  rows = Inv.bagRows(p, "MEDICINE")
  local sorted = true
  for i = 2, #rows do if rows[i].name:lower() < rows[i - 1].name:lower() then sorted = false end end
  check("in order", sorted)
  Gd.setMoney(p, 5000)
  local balls = Mt.inBag(p, "I4")
  local ok, premier = Mt.buy(p, "I4", 10, 8)
  check("ten Poke Balls and a Premier Ball", ok and premier and Mt.inBag(p, "I4") == balls + 10 and Gd.money(p) == 3000, Gd.money(p))
  check("too dear", select(2, Mt.buy(p, "I2", 10, 8)) == "money")
  check("not enough Badges", select(2, Mt.buy(p, "I2", 1, 0)) == "badges")
  local okS, got = Mt.sell(p, "I4", 1) check("sold", okS and got == 100, got)
  for _, t in ipairs(Mt.tabs()) do check("a tab " .. t.key, #t.rows > 3) for _, r in ipairs(t.rows) do check("a price for " .. r.name, r.price > 0 and r.desc ~= "") end end
  local Mail = require("src.core.game4.Mail")
  local holder = p.party[2]
  holder.item = nil
  local L = { kind = 0, author = "Ann", gender = 1, otId = 5, icons = {}, messages = {} }
  Mail.give(holder, L)
  local held = Mb.held(p)
  check("a letter held", #held == 1 and held[1].monName == Gd.monName(holder) and held[1].from == "Ann", #held)
  if held[1] then
    check("taken to the mailbox", Mb.take(p, held[1]) and #Mb.inbox(p) == 1 and #Mb.held(p) == 0)
    local row = Mb.inbox(p)[1]
    check("given again", Mb.give(p, row, holder) and #Mb.inbox(p) == 0 and #Mb.held(p) == 1)
    Mb.take(p, Mb.held(p)[1])
    local before = I.count(p, 137)
    check("its paper to the Bag", Mb.toBag(p, Mb.inbox(p)[1]) and I.count(p, 137) == before + 1 and #Mb.inbox(p) == 0)
  end
  valid("the Bag, the Mart and Mail")
end

-- ------- the play-tied apps
do
  local routes = Play.routes()
  check("routes with grass", routes and #routes > 25, routes and #routes)
  for _, r in ipairs(routes or {}) do
    check("a route's levels", r.min >= 2 and r.max <= 100 and r.min <= r.max, r.key)
    check("and its name", Play.place(r.mapId):find("%d") ~= nil, Play.place(r.mapId))
  end
  p.badges, p.badgeSet = 8, {}
  for i = 0, 7 do p.badgeSet[tostring(i)] = true end
  local today = env.swarm.today(p, 1e9)
  check("a swarm a day", today and Gd.def(today.species) ~= nil and today.min >= 2)
  env.swarm.rng = function() return 0 end
  local day0 = env.swarm.now
  env.swarm.now = function() return 1e9 end
  local enc = env.swarm.encounter({ species = 16, level = 3 }, { mapId = tonumber(today.key), terrain = "grass" })
  check("met on its route", enc.species == today.species, enc.species)
  check("nowhere else", env.swarm.encounter({ species = 16, level = 3 }, { mapId = 1, terrain = "grass" }).species == 16)
  env.swarm.now = day0

  local A, lots = env.auction, 0
  Gd.setMoney(p, 900000)
  for _, l in ipairs(A.list and A.list(p) or {}) do lots = lots + 1 check("a lot's name", (l.name or "") ~= "?") end
  for _, tier in ipairs({ "legendary", "mythical" }) do local pool = A.pools and A.pools() check("R-Bay's pools", pool ~= nil) end
  check("Mewtwo is legendary", A.tierOf(150) == "legendary", A.tierOf(150))
  check("Arceus too, or mythical", A.tierOf(493) == "legendary" or A.tierOf(493) == "mythical", A.tierOf(493))
  check("the GTS makes strangers'", env.gts.make(p, 133, 20, { "Kei", "jp", 0 }, 12345, false).ot == "Kei")
  local seenN = 0
  for _ in pairs(Pt.seen(p)) do seenN = seenN + 1 end
  check("the GTS knows the ones seen", #env.gts.seenSpecies(p) > 0 and #env.gts.seenSpecies(p) <= seenN)
  -- (a trade with a box's Pokemon)
  local Rb = Bx.addr("box", 1, Bx.current(p))
  local mine = Bx.get(p, Rb)
  local recv = env.gts.make(p, 143, 20, { "Kei", "jp", 0 }, 12345, false)
  check("a swap in a box", mine and env.gts.swap(p, Rb, recv, { "Kei", "jp", 0 }) == mine and Bx.get(p, Rb) == recv and recv.pcSlot ~= nil)
  valid("a GTS trade")

  local prizes = env.slots.prizes()
  check("the Vault's prizes", #prizes >= 15, #prizes)
  for _, e in ipairs(prizes) do check("a prize's name", e.name and e.name ~= "?" and e.name ~= "", e.id) end
  I.add(p, 92, 2)
  local gold
  for _, v in ipairs(env.cage.valuables(p)) do check("a valuable's name", v.name ~= "?") if v.id == "I92" then gold = v end end
  check("Nuggets at the Cage", gold and gold.have >= 2 and gold.each > 0)
  check("traded for chips", env.cage.trade(p, "I92", 1) == true)

  local D, tr = env.dojo, p.party[1]
  env.casino.pay(p, 100000)
  check("the Dojo's stats", #D.STATS == 6 and D.TOTAL == 510)
  local atk = Gd.full(tr).attack
  for _ = 1, 6 do D.train(p, tr, 2, 50) end
  check("trained", D.points(tr, 2) == 252 and tr.evs[2] == 252, D.points(tr, 2))
  check("its Attack up", tr.level < 5 or Gd.full(tr).attack > atk, Gd.full(tr).attack)
  check("Special Attack is its own", D.train(p, tr, 4, 10) and tr.evs[5] == 10 and tr.evs[4] == 0)
  valid("the Dojo")

  local J = env.journal
  local function ev(name, e) J.on(name, Play.translate[name](e)) end
  local foe = { species = 19, level = 4 }
  ev("battle.started", { kind = "trainer", trainerClass = 66, speciesId = 19, level = 4,
    battle = { ally = p.party[1], foe = foe, trainer = { name = "FALKNER", title = "LEADER", party = { foe } }, position = function(_, m) return m == foe and 2 or 1 end } })
  local b = { ally = p.party[1], foe = foe, turns = 3, trainer = { name = "FALKNER", title = "LEADER", party = { foe } },
              position = function(_, m) return m == foe and 2 or 1 end }
  ev("battle.damage_dealt", { battle = b, user = p.party[1], target = foe, move = { id = 33 }, crit = true, typeMult = 20 })
  ev("battle.fainted", { battle = b, sideName = "enemy", speciesId = 19, battlerId = 1, turn = 3 })
  ev("battle.ended", { battle = b, result = "win" })
  local g = J.gym()
  check("a Gym's box score", g and g.name == "Falkner" and g.me == 1 and g.fin and g.fin.mv == 33 and g.fin.crit, g and g.name)
  check("counted", env.challenges ~= nil and #env.challenges.list(p) == 5)
  ev("pokemon.caught", { speciesId = 25, mon = p.party[3], isNew = true })
  check("a catch", J.catch() and J.catch().sp == 25)
  -- (the same through the engine's API 3: its converted records in, the game's own kept -- src/api3.lua)
  do
    local EvM, HkM, data = require("src.mods.Events"), require("src.mods.Hooks"), {}
    game.data = data
    require("src.mods.DSRecords").bind(data, game)
    local loader = { generation = 4, version = GAME, events = EvM.new(), hooks = HkM.new(), _game = function() return game end }
    local api = require("src.mods.UnifiedCallbacks").new(loader, "woob_os")
    Play.attach({ events = api.events }, J)
    local caught, wins = J.count("caught"), J.count("trainer")
    loader.events:emit("pokemon.caught", { battle = b, game = game, mon = p.party[2], species = p.party[2].species,
      speciesId = p.party[2].species, isNew = false })
    check("API 3: a catch", J.count("caught") == caught + 1 and J.catch().sp == p.party[2].species, J.catch().sp)
    loader.events:emit("pokemon.evolved", { mon = p.party[2], fromSpecies = 25, toSpecies = 26 })
    check("API 3: an evolution", J.log()[1].k == "evolve" and J.log()[1].from == 25 and J.log()[1].sp == 26, J.log()[1].from)
    loader.events:emit("egg.hatched", { mon = p.party[2], species = 172, slot = 2 })
    check("API 3: a hatch", J.log()[1].k == "hatch" and J.log()[1].sp == p.party[2].species)
    local mine2, foe2 = Gd.full(p.party[1]), Gd.full(p.party[2])
    local bt = { cart = cart, player = p, ally = mine2, foe = foe2, active = 1, enemyIndex = 1, turns = 4,
      trainer = { name = "FALKNER", title = "LEADER", party = { foe2 } },
      position = function(_, m) if m == mine2 then return 1, 1 elseif m == foe2 then return 2, 1 end end,
      indexAt = function() return 1 end }
    game.battle = bt
    loader.events:emit("battle.started", { battle = bt, kind = "trainer", trainerClass = 66, speciesId = foe2.species, level = 4 })
    loader.events:emit("battle.damage_dealt", { battle = bt, user = mine2, target = foe2, move = { id = 33, name = "Tackle" }, damage = 9, crit = true, typeMult = 20 })
    loader.events:emit("battle.fainted", { battle = bt, sideName = "enemy", speciesId = foe2.species, battlerId = 1, turn = 4 })
    loader.events:emit("battle.ended", { battle = bt, result = "win" })
    local g3 = J.gym()
    check("API 3: a win", J.count("trainer") == wins + 1 and g3 and g3.me == 1 and g3.fin and g3.fin.mv == 33 and g3.fin.crit
      and g3.fin.by == p.party[1].species, g3 and g3.fin and g3.fin.mv)
    game.battle = nil
    -- (the swarm, its map and its species by name)
    local names, by = require("src.mods.gen4.MapNames"), {}
    for num, name in pairs(names) do by[name] = num end
    check("API 3: a map by its name", Play.mapKey("ROUTE_33") == tostring(by.ROUTE_33) and Play.mapKey(41) == "41")
    env.swarm.now = function() return 1e9 end
    api.hooks:wrap("encounter.species", function(nxt, enc, ctx) return env.swarm.hook(nxt(enc, ctx), ctx) end)
    local got = loader.hooks:call("encounter.species", function(e) return e end, { species = 16, level = 3 },
      { mapId = names[tonumber(today.key)], terrain = "land" })
    check("API 3: the swarm on its route", got and tonumber(got.species) == today.species, got and got.species)
    env.swarm.now = day0
    local ids = require("src.mods.gen4.Ids").of(cart)
    local off = 0
    for i = 1, 493 do if Gd.speciesId(i) ~= ids:name("species", i) or Gd.speciesNumber(Gd.speciesId(i)) ~= i then off = off + 1 end end
    check("API 3: species' ids are the engine's", off == 0, off)
  end
  for _, e in ipairs(env.challenges.list(p)) do check("a goal's words", not env.challenges.text(e):find("%?") and not env.challenges.text(e):find("%%"), env.challenges.text(e)) end
  check("errands on the board", #env.errands.board(p) > 0)
  -- (sent and home again, its EXP earned)
  local job = env.errands.board(p)[1]
  local spot
  for i = 1, 30 do local m = Bx.get(p, Bx.addr("box", i, Bx.current(p))) if m and not Gd.isEgg(m) then spot = Bx.addr("box", i, Bx.current(p)) end end
  local goer = Bx.get(p, spot)
  local sent, why = env.errands.send(p, job.key, { spot }, os.time())
  check("one sent on an errand", sent and Bx.get(p, spot) == nil, why)
  env.errands.settle(p, os.time() + 2 * 86400)
  local got, whyC = env.errands.collect(p, 1)
  local home = goer.pcSlot ~= nil
  for _, m in ipairs(p.party) do home = home or m == goer end
  check("and back", got and home, tostring(whyC))
  valid("an errand")
  local ok, err = pcall(env.news.tick, p) check("the News ticks", ok, err)
  p.hallOfFame = { total = 1, teams = { { date = "2026-01-01", mons = { { species = 157, level = 60, pid = 1, otId = 1, otSecret = 1, nickname = "", ot = "Ethan", moves = { 1 } } } } } }
  local h = env.hall.teams(p)
  check("the Hall of Fame", #h == 1 and h[1].number == 1 and h[1].members[1].name == "Typhlosion")
  env.hall.cry(h[1].members[1]) check("its cry", cried == 1)
end
-- ------- the Pokedex
do
  local Dx = env.dex
  p.dex, p.nationalDex = true, nil
  p.seen, p.caught = { ["25"] = true, ["152"] = true, ["201"] = true, ["479"] = true }, { ["152"] = true, ["201"] = true }
  p.seenForms = { ["201"] = { 0, 26 }, ["479"] = { 2 } }
  check("the Pokedex is given", Dx.available(p) and not Dx.available({}))
  local b = Dx.open(p)
  check("Johto alone", #b.modes == 1 and #b.lists.johto == 256 and b.lists.johto[1].sp == 152, #b.lists.johto)
  check("counted", b.counts.johto.caught == 2 and b.counts.johto.seen == 3, b.counts.johto.seen)
  p.nationalDex = true
  b = Dx.open(p)
  check("and the National one", #b.modes == 2 and #b.lists.national == 493 and b.lists.national[493].name == "Arceus")
  local METHODS, blank, forms = {}, 0, 0
  for _, code in ipairs({ "de", "en" }) do
    T.set(code)
    for _, e in ipairs(b.lists.national) do
      local ok, pg = pcall(Dx.page, e)
      if not (ok and pg) then check(e.name .. "'s page", false, pg)
      else
        local words = { pg.category, pg.description, pg.heightText, pg.weightText }
        for _, x in ipairs(pg.evolutions) do words[#words + 1] = x.how words[#words + 1] = x.toName end
        for _, x in ipairs(pg.info) do words[#words + 1] = x.label .. "=" .. x.value end
        for _, x in ipairs(pg.where) do words[#words + 1] = x.place .. x.methodText .. x.levels METHODS[x.method] = true end
        for _, k in ipairs({ "level", "tm", "egg", "tutor" }) do for _, m in ipairs(pg.moves[k]) do words[#words + 1] = m.name end end
        for _, x in ipairs(pg.abilities) do words[#words + 1] = x.name words[#words + 1] = x.desc end
        for _, w in ipairs(words) do
          if type(w) ~= "string" or w == "" or w == "?" or w:find("dex%.") or w:find("%%s") or w:find("nil") then
            blank = blank + 1
            if blank < 9 then print("  blank", e.name, w) end
          end
        end
        if #pg.moves.level == 0 or #pg.types == 0 or pg.total < 100 then check(e.name .. "'s facts", false) end
        for _, f in ipairs(Dx.forms(e, p)) do
          forms = forms + 1
          local fe = Dx.formEntry(e, f)
          if not Dx.page(fe) or f.name == "?" and e.sp ~= 201 then check(e.name .. " " .. f.name, false) end
        end
      end
    end
  end
  check("every page's words", blank == 0, blank)
  check("every way of finding one", METHODS.grass and METHODS.surf and METHODS.rock and METHODS.old and METHODS.good and METHODS.super
    and METHODS.headbutt)
  check("the forms", forms > 60, forms)
  local pika = Dx.page(b.lists.national[25])
  check("Pikachu", pika.heightM == "0.4 m" and pika.weightM == "6.0 kg" and pika.heightI == "1'04\"" and pika.stats[6] == 90
    and pika.stats[4] == 50 and pika.category == "Mouse Pok\195\169mon", pika.heightI .. pika.category)
  check("from Pichu, to Raichu", pika.base == 172 and #pika.evolutions == 2 and pika.evolutions[2].how == "Use Thunderstone",
    pika.evolutions[2] and pika.evolutions[2].how)
  check("its level moves", pika.moves.level[1].tag == "1" and pika.moves.level[1].name == "ThunderShock", pika.moves.level[1].name)
  -- (a machine the page names is one the game would teach, and only those)
  local rec = Pt.make(25, 30, {})
  rec.moves = { 1 }
  local tms = 0
  for id = 328, 427 do if (I.canTeach(cart, id, rec)) then tms = tms + 1 end end
  check("its machines are the game's", #pika.moves.tm == tms, #pika.moves.tm .. "/" .. tms)
  local eevee = Dx.page(b.lists.national[133])
  local hows = {}
  for _, x in ipairs(eevee.evolutions) do hows[#hows + 1] = x.how end
  check("Eevee's seven", #hows == 7, table.concat(hows, "; "))
  local deoxys = Dx.formEntry(b.lists.national[386], Dx.forms(b.lists.national[386], p)[2])
  check("Attack Deoxys", Dx.page(deoxys).stats[2] == 180, Dx.page(deoxys).stats[2])
  local un = Dx.forms(b.lists.national[201], p)
  check("Unown's letters", #un == 28 and un[27].name == "!" and un[27].seen and not un[2].seen)
  local rotom = Dx.forms(b.lists.national[479], p)
  check("Rotom's forms", #rotom == 6 and rotom[3].seen and not rotom[2].seen, rotom[3].name)
  -- (WoobleDex: a regional form shares its species' page, named as it names it, else by its id)
  do
    local list, page, id, wd = Gd.addedList, Gd.page, Gd.speciesId, env.wooble
    local names = { [2001] = "SLOWPOKE_GALAR", [2002] = "SLOWPOKE_PHD", [2003] = "SLOWPOKE_RUBY_CREAM" }
    Gd.addedList = function() return { 2001, 2002, 2003 } end
    Gd.page = function(sp) return names[sp] and 79 or page(sp) end
    Gd.speciesId = function(sp) return names[sp] or id(sp) end
    env.wooble = function() return { formLabel = function(sp) return sp == 2001 and "GALARIAN" or sp == 2002 and "PHD" or nil end } end
    local f = Dx.forms(b.lists.national[79], p)
    check("WoobleDex's names for its forms", #f == 4 and f[2].name == "Galarian" and f[3].name == "Ph. D." and f[4].name == "Ruby Cream", f[2] and f[2].name)
    env.wooble = function() return { formLabel = function() error("no") end } end
    check("by its id without one", Dx.forms(b.lists.national[79], p)[2].name == "Galar")
    -- (its size from the words WoobleDex writes, no row in the cart's table; what it wasn't given, its species')
    local text, personal, e79 = Gd.text, Gd.personal, b.lists.national[79]
    Gd.personal = function(sp, ...) return personal(names[sp] and 79 or sp, ...) end
    Gd.text = function(bank, sp)
      if names[sp] then return sp == 2001 and (bank == 814 and "5’03”" or bank == 812 and "155.4 lbs.") or bank == 812 and "0.0 lbs." or "" end
      return text(bank, sp)
    end
    local own79 = Dx.page(e79)
    local g, h = Dx.page(Dx.formEntry(e79, f[2])), Dx.page(Dx.formEntry(e79, f[3]))
    check("a form's own size", g and g.heightM == "1.6 m" and g.weightM == "70.5 kg" and g.heightI == "5'03\"", g and g.heightM .. g.weightM)
    check("its species' where it has none", h and h.heightM == own79.heightM and h.weightM == own79.weightM and h.category == own79.category
      and #h.description > 20 and h.description == own79.description, h and h.heightM .. h.weightM .. h.category)
    Gd.text, Gd.personal = text, personal
    Gd.addedList, Gd.page, Gd.speciesId, env.wooble = list, page, id, wd
  end
  if os.getenv("DEX") then
    for _, sp in ipairs({ 25, 19, 16, 129, 190, 214, 74, 193, 152, 386 }) do
      local e = b.lists.national[sp]
      local pg = Dx.page(e)
      print(e.name, pg.category, pg.weightI)
      for _, x in ipairs(pg.where) do print("   ", x.place, x.methodText, x.levels, x.chanceText) end
      for _, x in ipairs(pg.evolutions) do print("   ->", x.toName, x.how) end
      for _, f in ipairs(Dx.forms(e, p)) do io.write(f.name, ", ") end print()
    end
  end
end
-- ------- the Pokegear's Phone and Radio
do
  local Ph, Calls = env.phone, require("src.core.game4.Calls")
  p.gear, p.contacts = true, {}
  p.vars = p.vars or {}
  for id = 0, Calls.count(cart) - 1 do p.contacts[tostring(id)] = true end
  p.phoneOrder = { 4, 1 }
  local list = Ph.contacts(p)
  check("everybody's number", #list == Calls.count(cart) and list[1].id == 4 and list[2].id == 1, #list)
  local maps, asked, bad4 = require("src.core.game4.Maps").all, 0, 0
  for id, row in pairs(maps) do if row.callOut and row.land then p.map = id break end end
  for _, badge in ipairs({ 0, 16 }) do
    p.badges = badge
    for _, c in ipairs(list) do
      if c.name == "?" or c.name == "" or c.place == "?" then bad4 = bad4 + 1 print("  contact", c.id, c.name, c.place) end
      local text, ok, live = Ph.call(p, c)
      if not (ok and text and text ~= "") or text:find("[\r\f]") then bad4 = bad4 + 1 print("  call", c.name, text) end
      local guard = 0
      while live and not live.done and guard < 12 do
        guard = guard + 1
        if live.choice then
          asked = asked + 1
          for _, l in ipairs(live.choice.labels) do if l == "?" or l == "" then bad4 = bad4 + 1 end end
          live.move(1) live.move(-1)
        end
        local was = live.text
        live.press()
        if not live.step() or live.text == was then bad4 = bad4 + 1 print("  stuck", c.name) end
      end
      if guard >= 12 then bad4 = bad4 + 1 end
    end
  end
  check("calls", bad4 == 0, bad4)
  check("some with a question", asked >= 3, asked)
  check("Mom saves as answered", p.saveMoney == true)
  check("recents kept", #Ph.recents() == 30 and Ph.recents()[1].text ~= "")
  check("a favourite", Ph.toggleFav(p, "h1") and Ph.isFav(p, "h1") and not Ph.toggleFav(p, "h1"))
  local Rd = env.radio
  p.radioCard = nil
  check("no card, no radio", not Rd.available(p) and not Rd.open())
  p.radioCard = true
  local songs = {}
  game.audio.play = function(_, id) songs[#songs + 1] = id end
  game.audio.stopMusic = function() end
  game.font = require("src.core.game4.Font").new(cart)
  check("it opens", Rd.available(p) and Rd.open())
  local st4 = Rd.stations()
  check("Johto's four stations", #st4 == 4 and st4[1].name ~= "" and st4[1].station == "POKEMON_MUSIC", #st4)
  local clock, spoke, feat = 0, 0, nil
  Rd.step(0)
  for _, r in ipairs(st4) do
    Rd.setKnob(r.knob)
    check("on " .. tostring(r.name), Rd.current() == r.station)
    for _ = 1, 60 do clock = clock + 0.9 Rd.step(clock) feat = feat or Rd.featured() end
    spoke = spoke + (Rd.historyCount() >= 4 and 1 or 0)
  end
  check("each has its say", spoke == 4, spoke)
  check("Oak names a Pokemon", feat and Gd.def(feat), feat)
  check("songs played", #songs >= 4)
  Rd.setKnob(20)
  check("nothing between stations", Rd.current() == nil and Rd.historyCount() == 0)
  Rd.setKnob(28)
  Rd.close()
  check("closed on a station: it plays on", game.audio.radio ~= nil and not Rd.isOpen())
  check("the needle's place kept", Rd.open() and Rd.knob() == 28, Rd.knob())
  Rd.close()
end
-- ------- the Photo Album
do
  local Ph, A = env.photos, require("src.core.game4.PhotoAlbum")
  local s = game.player
  check("no photos", Ph.count(s) == 0)
  s.party = s.party or {}
  for i, id in ipairs({ 14, 20, 48 }) do
    local photo = A.record(game, id)
    photo.year, photo.month, photo.day = 2026, i + 1, 9
    table.insert(A.photos(s), photo)
  end
  local list = Ph.list(s)
  check("three, the save's own list", Ph.count(s) == 3 and list == A.photos(s))
  local w = Ph.about(list[1])
  check("where and when", w.place ~= "" and w.month == 2 and w.day == 9 and w.year == 2026 and Ph.about(list[1]) == w, w.place)
  check("who stood there", #w.mons == #(list[1].mons or {}) or #w.mons < #list[1].mons, #w.mons)
  check("nothing to paint with here: said once, no error", Ph.paint(list[1], 0) == false)
  local played = {}
  local was = game.audio
  game.audio = { play = function(_, map) played[#played + 1] = map end }
  local W = load("src/apps/photos.lua")({ session = s }, { photos = Ph, T = T, K = { textCache = function(f) return f end,
    swipeTo = function(_, phase, dx, _, turn) if phase == "released" then turn(dx < 0 and 1 or -1) end end } })
  local st, AR = W.state, W.A
  local function press(k) return W.input({ wasPressed = function(_, b) return b == k end }, {}) end
  local function nav(d) return W.input({ wasPressed = function() return false end }, { [d] = true }) end
  local a, b, c = list[1], list[2], list[3]
  nav("right") check("the next one", st.pick == 2)
  press("a") check("looked at, its place's tune", st.look and played[1] == b.map)
  nav("right") nav("right") check("the last", st.pick == 3 and played[2] == c.map and #played == 2)
  check("a swipe back", W.swipe("begin", 0) == true and (W.swipe("released", 40) or st.pick == 2))
  press("select") check("picked up, off the wall", st.move == 2 and not st.look)
  nav("left") press("a") check("traded places", list[1] == b and list[2] == a and st.move == nil and st.pick == 1)
  press("select") nav("right") press("b") check("B: where it was", st.pick == 1 and st.move == nil and list[1] == b)
  W.tap(AR.PHOTO + 3) check("a tap looks", st.look and st.pick == 3)
  press("start") check("asked first", st.sure and #list == 3)
  press("b") check("kept", not st.sure and st.look and #list == 3)
  W.tap(AR.DEL) W.tap(AR.YES) check("deleted, the one before shown", #list == 2 and st.look and st.pick == 2)
  W.tap(AR.PIC) check("the picture: back", not st.look)
  check("only B closes", press("b") == false)
  st.look = true press("start") press("a") press("start") press("a")
  check("none left", #list == 0 and not st.look and press("b") == false and press("a") == true)
  W.close()
  local months = 0
  for _ in T("photos.months"):gmatch("[^,]+") do months = months + 1 end
  check("twelve months", months == 12)
  game.audio = was
end
-- ------- the Ball Capsules
do
  local Cp, C = env.capsules, require("src.core.game4.BallCapsules")
  local s = game.player
  check("no Seals, no app", Cp.count(s) == 0)
  for id = 1, 12 do C.change(s, id, 2) end
  check("twelve kinds", Cp.count(s) == 12 and Cp.owned(s, 1) == 2 and Cp.name(1) ~= "", Cp.name(1))
  local egg
  for i, mon in ipairs(s.party) do mon.capsule = nil if mon.egg then egg = i end end
  if #s.party == 0 or s.party[1].egg then table.insert(s.party, 1, { species = 155, level = 5 }) end
  local was = game.audio
  game.audio = { effect = function() end, play = function() end }
  local W = load("src/apps/capsules.lua")({ session = s }, { capsules = Cp, T = T, now = os.clock, bx = nil,
    K = { textCache = function(f) return f end, tall = function() return false end } })
  local st, AR, geo = W.state, W.A, W.geo
  local down = nil
  local function input(k) return { wasPressed = function(_, b) return b == k end, isDown = function(_, b) return b == down end } end
  local function press(k) return W.input(input(k), {}) end
  local function nav(d) return W.input(input(), { [d] = true }) end
  nav("right") press("a") check("a capsule's buttons", st.at == 2 and st.mode == "pane")
  nav("right") press("a") check("an empty one isn't worn", st.mode == "pane" and st.toast ~= nil)
  nav("left") press("a") check("decorating", st.mode == "edit" and #st.kinds == 12)
  press("a") check("one in the hand", st.hold and Cp.owned(s, st.kinds[1]) == 1)
  press("b") check("back in the case", not st.hold and Cp.owned(s, st.kinds[1]) == 2 and not Cp.design(s, 2))
  press("a") press("a") check("placed", #Cp.design(s, 2) == 1 and Cp.owned(s, st.kinds[1]) == 1)
  nav("left") check("over on the capsule", st.side == "ball")
  press("a") st.hold.dx, st.hold.dy = 20, 0 press("a")
  local dx, dy = Cp.at(Cp.design(s, 2)[1])
  check("moved", #Cp.design(s, 2) == 1 and dx == 20 and dy == 0, dx)
  -- a finger: the case at 200, the capsule 120 units wide at 100, 100
  geo.bx, geo.by, geo.r, geo.cx, geo.cy, geo.cw, geo.ch = 100, 100, 60, 200, 0, 20, 20
  W.pointer("pressed", 225, 5) W.pointer("moved", 215, 20) check("lifted from the case", st.hold and st.hold.id == st.kinds[2])
  W.pointer("moved", 90, 110) check("dropped on it", W.pointer("released", 90, 110) == true and #Cp.design(s, 2) == 2)
  dx, dy = Cp.at(Cp.design(s, 2)[1]) check("where it was let go", dx == -10 and dy == 10, dx)
  W.pointer("pressed", 90, 110) W.pointer("moved", 90, 104) W.pointer("released", 190, 100)
  check("dragged off it", #Cp.design(s, 2) == 1 and Cp.owned(s, st.kinds[2]) == 2)
  W.pointer("pressed", 90, 110) check("a press that goes nowhere is a tap", not W.pointer("released", 90, 110) and not st.hold)
  for i = 2, 8 do W.tap(AR.KIND + i) end
  check("eight at most", #Cp.design(s, 2) == 8)
  W.tap(AR.KIND + 9) check("not a ninth", #Cp.design(s, 2) == 8 and Cp.owned(s, st.kinds[9]) == 2 and not st.hold)
  local burst = Cp.show(Cp.design(s, 2))
  check("its burst", burst ~= nil and (burst.length or 0) > 0)
  press("b") check("done", st.mode == "pane")
  W.tap(AR.BTN + 2) check("who's to wear it", st.mode == "wear")
  W.tap(AR.WHO + 1) check("worn", s.party[1].capsule == 2 and Cp.wearer(s, 2) == s.party[1])
  W.tap(AR.BTN + 3) W.tap(AR.CAP + 5) check("swapped, its wearer with it", Cp.design(s, 5) and not Cp.design(s, 2) and s.party[1].capsule == 5 and st.at == 5)
  local ok, why = Cp.wear(s, 5, 1) check("one capsule each", not ok and why == "wears", why)
  W.tap(AR.BTN + 1)
  for _ = 1, 8 do st.side, st.on = "ball", 1 press("a") press("b") end
  press("b") check("nothing left on it: off its wearer", not Cp.design(s, 5) and s.party[1].capsule == nil)
  -- closed with one in the hand: never lost
  W.tap(AR.BTN + 1) st.side, st.kind = "case", 1 press("a") W.close()
  check("closing puts it back", Cp.owned(s, st.kinds[1]) == 2)
  st.mode = "shelf" check("only B closes", press("b") == false and nav("up") == true)
  C.store(s, 1, { { id = 1, x = 190, y = 70 } }) for id = 1, 12 do C.change(s, id, -2) end
  check("all of them stuck on: still there", Cp.count(s) == 1 and Cp.owned(s, 1) == 0)
  game.audio = was
end
for name, err in pairs(errors) do check("the engine's " .. name, false, err) end
print(("%d/%d checks passed  (woob_os gen4 models)%s"):format(n - bad, n, bad > 0 and "  FAILURES" or ""))
if bad > 0 then os.exit(1) end
