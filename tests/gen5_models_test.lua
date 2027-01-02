-- Black / White's models (src/gen5/*.lua over src/gen4/*.lua, src/ds/apps.lua) over the real cart: the facts, Boxes, the
-- Bag, Mail, the Mart, the port, the play-tied apps and the Pokedex. After each part the engine's own check has to take
-- the save. Needs the cart imported (skipped without it).
--   luajit mods/woob_os/tests/gen5_models_test.lua [black|white]  (from the gen1recomp root)
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and (io.open(GAME .. "/rom-cache.complete", "rb"))
if not f0 then print("gen5_models_test: skipped (" .. GAME .. " isn't imported)") return end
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

local Profile = require("src.core.game5.Profile")
local cried = 0
local game = { cart = cart, version = GAME, time = 0, season = 1, host = {}, text = require("src.core.game5.Text").new(cart),
               field = require("src.core.game5.Field").new(cart), battle = require("src.core.game5.Battle").new(cart),
               audio = { cry = function() cried = cried + 1 end, effect = function() end } }
local p = Profile.new(GAME)
game.player, p.name, p.stage = p, "Hilbert", 6
p.starter = 495
p.map, p.x, p.y, p.dir = "zone:1", 5, 12, "up"

local function load(path)
  local f = assert(loadfile(ROOT .. path))
  local ok, v = pcall(f)
  return ok and v or nil
end
local errors = {}
local H = { gen = 5, game = function() return game end, session = function() return game.player end }
function H.engine(name)
  -- (the loader gives a mod this generation's modules only)
  local other = tonumber(name:match("gen(%d)") or name:match("game(%d)"))
  if other and other ~= 5 then errors[name] = "another generation's" return nil end
  local ok, m = pcall(require, name)
  if not ok and not name:find("^love") then errors[name] = m end
  return ok and type(m) == "table" and m or nil
end
function H.run(fn) fn(game) end
local T = load("src/i18n.lua")({ read = function(path) local f = io.open(ROOT .. path, "rb") if not f then return nil end
  local d = f:read("*a") f:close() return d end,
  list = function() return { "en.lua", "de.lua", "fr.lua", "es.lua", "it.lua", "ja.lua", "nb.lua", "pt-br.lua" } end,
  log = function() end })
T.set("en")

local store = {}
local mod = { id = "woob_os", assets = {}, save = { get = function(_, k) return store[k] end, set = function(_, k, v) store[k] = v end },
              events = { on = function() end } }
local env = { now = os.clock, K = { rescissor = function() end, TYPE = {} }, se = function() end }
local posted, shared, G5 = {}, {}, {}
for _, k in ipairs({ "bank", "auction", "slots", "gts", "swarm", "journal", "challenges", "errands", "news" }) do
  shared[k] = load("src/" .. k .. ".lua")
end
for _, k in ipairs({ "art", "pixels", "mail", "hall", "prof", "help" }) do G5[k] = load("src/gen5/" .. k .. ".lua") end
for _, k in ipairs({ "data", "port", "boxes", "items", "play", "dex" }) do
  G5[k] = load("src/gen5/" .. k .. ".lua")(load("src/gen4/" .. k .. ".lua"))
end
G5.mart = load("src/gen4/mart.lua")
local Play = load("src/ds/apps.lua")({ mod = mod, env = env, host = H, kit = env.K, T = T, settings = nil,
  option = function(_, d) return d end, load = load, warn = function(...) print("warn", string.format(...)) end,
  notify = function(kind, data, _, app) posted[#posted + 1] = { kind, data, app } end, game = G5, shared = shared, windows = {} })
check("the models are made", Play ~= nil)
for _, k in ipairs({ "gd", "port", "bx", "inv", "mb", "hall", "mart", "bank", "auction", "slots", "casino", "gts", "cage",
                     "dojo", "swarm", "journal", "challenges", "errands", "news", "owned", "dex" }) do check("env." .. k, env[k] ~= nil) end
check("no Phone or Radio here", env.phone == nil and env.radio == nil)
local Gd, Pt, Bx, Inv, Mb, Mt = env.gd, env.port, env.bx, env.inv, env.mb, env.mart
local I = require("src.core.game5.Inventory")

-- ------- facts
check("a species' name", Gd.speciesName(495) == "Snivy" and Gd.speciesName(649) == "Genesect", Gd.speciesName(495))
check("no sign in a name twice", Gd.speciesName(29):find("Nidoran") ~= nil, Gd.speciesName(29))
check("a move's", Gd.moveName(1) == "Pound", Gd.moveName(1))
check("an item's", Gd.itemName("I17") == "Potion", Gd.itemName("I17"))
check("a machine names its move", Gd.itemName("I340") == "TM13 Ice Beam" and Gd.itemName("I618"):find("^TM93 ") ~= nil, Gd.itemName("I340"))
check("types by Gen 3's numbers", Gd.typesOf(6)[1].id == 10 and Gd.typesOf(6)[2].id == 2)
check("Dark and Dragon", Gd.typesOf(635)[1].id == 17 and Gd.typesOf(635)[2].id == 16, Gd.typesOf(635)[1].id)
check("a type in WoobOS's words", Gd.typeName(13) == T("type.13"))
check("a move's kind and power", Gd.move(58).category == 1 and Gd.move(58).type == 15 and Gd.move(58).power == 95, Gd.move(58).type)
check("one that never misses", Gd.move(129).accuracy == 0 and Gd.move(14).category == 2)
for name, id in pairs(Gd.ID) do
  if name ~= "GRISEOUS_ORB" then check("item " .. name, Gd.item(Gd.key(id)) ~= nil, id) end
end
do
  local WORDS = { [68] = "Rare Candy", [110] = "Nugget", [1] = "Master Ball", [4] = "Poké Ball", [13] = "Potion",
    [14] = "Antidote", [19] = "Full Restore", [22] = "Super Potion", [24] = "Revive", [34] = "Ether", [69] = "PP Up", [45] = "Sacred Ash",
    [83] = "Super Repel", [85] = "Escape Rope", [98] = "Leaf Stone", [103] = "TinyMushroom", [111] = "Heart Scale", [133] = "Cheri Berry",
    [142] = "Sitrus Berry", [167] = "Belue Berry", [168] = "Liechi Berry", [174] = "Starf Berry", [71] = "PP Max", [80] = "Poké Doll" }
  for g3, word in pairs(WORDS) do check("Gen 3's item " .. g3 .. " is " .. word, Pt.itemName(g3) == word, Pt.itemName(g3)) end
  for g3 in pairs(Pt.ITEM) do check("item " .. g3 .. " here", Gd.item(Pt.item(g3)) ~= nil) end
end
for _, file in ipairs({ "challenges", "errands", "gts", "slots" }) do
  local src = io.open(ROOT .. "src/" .. file .. ".lua", "rb"):read("*a")
  for num in src:gmatch("item = (%d+)") do check(file .. " gives item " .. num, Pt.item(tonumber(num)) ~= nil and Gd.item(Pt.item(tonumber(num))) ~= nil) end
end
for _, e in ipairs(env.slots.HIGH_ITEMS) do check("a sought-after " .. e.id, Gd.item(Pt.item(e.id)) ~= nil) end

-- ------- making and giving
local function valid(why)
  local fine, reason = Profile.valid(p, game.field, game.battle)
  check("the engine takes the save after " .. why, fine, reason)
end
-- (why the shops and the rest wait for stage 5, src/gen5/host.lua H.begun: a Poke Ball before it, and the game won't save)
do
  local Inv5 = require("src.core.game5.Inventory")
  local early = Profile.new(GAME)
  early.name, early.stage, early.starter = "Hilbert", 4, 495
  early.map, early.x, early.y, early.dir = "zone:1", 5, 12, "up"
  early.party[1] = Pt.make(495, 7, {})
  early.seen["495"], early.caught["495"] = true, true
  local fine, why = Profile.valid(early, game.field, game.battle)
  check("stage 4 saves", fine, why)
  Inv5.add(early, 4, 1)
  check("with a Poke Ball it doesn't", not Profile.valid(early, game.field, game.battle))
  early.stage = 5
  check("from stage 5 it does", Profile.valid(early, game.field, game.battle))
end
local own = Pt.make(495, 7, {})
check("the first one", Pt.give(p, own) == "party" and own.metLocation == 16 and own.eggLocation == 60002 and own.otName == nil)
valid("the first Pokemon")
local mon = Pt.make(25, 12, { shiny = true })
check("a shiny made", mon and Pt.shiny(mon) and mon.level == 12 and #mon.moves > 0 and Gd.hp(mon) > 0)
check("shiny by its own numbers", require("src.core.game5.Identity").sparkles(p.trainerId + p.secretId * 65536, mon.pid))
check("a plain one", not Pt.shiny(Pt.make(25, 12, {})))
local st = Pt.make(1, 30, { ot = "Red", otId = 4242, ivs = { hp = 31, atk = 1, def = 2, spa = 3, spd = 4, spe = 5 } })
check("a stranger's, with its IVs", st.otName == "Red" and st.otId == 4242 and Pt.ivsOf(st).hp == 31 and Pt.ivsOf(st).spa == 3 and Pt.ivsOf(st).spe == 5)
check("into the party", Pt.give(p, mon) == "party" and p.party[2] == mon and p.caught["25"] and p.seen["25"])
Pt.give(p, st)
while #p.party < 6 do Pt.give(p, Pt.make(504 + #p.party, 9, {})) end
local seventh = Pt.make(129, 9, {})
check("into the open box", Pt.give(p, seventh) == "pc" and p.boxes[1][1] == seventh)
check("found there", Bx.boxMons(p, 1)[1] == seventh and Bx.count(p, 1) == 1)
valid("giving")
local before = Gd.level(mon)
check("EXP levels it up", Pt.addExp(p, mon, 20000) > 0 and Gd.level(mon) > before)
check("and it's still itself", mon.id == 25 and #mon.moves <= 4 and mon.hp <= mon.maxHp)
valid("EXP")
check("a trade evolution", Pt.tradeTarget(Pt.make(64, 20, {})) == 65)
check("Boldore's", Pt.tradeTarget(Pt.make(525, 30, {})) == 526)
check("Onix without its Metal Coat", Pt.tradeTarget(Pt.make(95, 20, {})) == nil)
do
  local o = Pt.make(95, 20, {})
  o.item = Gd.ID.METAL_COAT
  check("with it", Pt.tradeTarget(o) == 208)
  check("and evolved", Pt.evolve(p, o, 208) and o.id == 208, o.id)
end
check("no room for a second TM", Pt.giveItem(p, "I340", 1) and not Pt.canGive(p, "I340", 1) and Pt.canGive(p, "I17", 999))

-- ------- Boxes
do
  local function party(i) return Bx.addr("party", i) end
  local function box(b, i) return Bx.addr("box", i, b) end
  local a, before = p.party[4], #p.party
  local held = assert(Bx.take(p, { party(4) }))
  check("taken from the party", held.n == 1 and #p.party == before - 1)
  a.hp = 1
  check("put in a box, as it is", Bx.place(p, held, box(4, 17)) and p.boxes[4][17] == a and a.hp == 1)
  valid("a move to a box")
  held = Bx.take(p, { party(2) })
  local ok, swapped = Bx.place(p, held, box(4, 17))
  check("a swap", ok and swapped and swapped.mons[1] == a and p.boxes[4][17] == mon)
  check("the hand back to a party", Bx.place(p, swapped, party(2)) and p.party[2] == a)
  for i, sp in ipairs({ 10, 11, 12 }) do Bx.place(p, { n = 1, mons = { Pt.make(sp, 5, {}) }, origins = { party(1) }, dx = { 0 }, dy = { 0 } }, box(24, ({ 1, 2, 7 })[i])) end
  held = Bx.take(p, { box(24, 1), box(24, 2), box(24, 7) })
  check("a group that fits", Bx.fits(p, held, box(24, 9)) == true)
  check("not over the edge", select(2, Bx.fits(p, held, box(24, 6))) == "no_room")
  Bx.place(p, held, box(24, 9))
  check("its shape kept", p.boxes[24][9].id == 10 and p.boxes[24][10].id == 11 and p.boxes[24][15].id == 12)
  held = Bx.take(p, { box(24, 9), box(24, 10) })
  Bx.putBack(p, held)
  check("put back", p.boxes[24][9].id == 10 and p.boxes[24][10].id == 11 and next(held.mons) == nil)
  local all = {}
  for i = 1, #p.party do all[i] = party(i) end
  check("the last that can battle stays", select(2, Bx.take(p, all)) == "last_usable")
  p.stage = 4
  check("so does the first one, early on", select(2, Bx.take(p, { party(1) })) == "partner" and select(2, Bx.release(p, party(1))) == "partner"
    and T("reason.box.partner") ~= "reason.box.partner")
  check("the others may go", Bx.fits(p, { n = 1, mons = { Pt.make(10, 5, {}) }, origins = { box(1, 2) }, dx = { 0 }, dy = { 0 } }, party(2)) == true
    and select(2, Bx.fits(p, { n = 1, mons = { Pt.make(10, 5, {}) }, origins = { box(1, 2) }, dx = { 0 }, dy = { 0 } }, party(1))) == "partner")
  p.stage = 6
  I.add(p, 234, 2)
  local m = p.party[2]
  m.item = nil
  check("an item given", Bx.giveItem(p, m, "I234") and m.item == 234 and I.count(p, 234) == 1)
  check("only one", select(2, Bx.giveItem(p, m, "I234")) == "holding")
  check("shown", Bx.info(m, T).itemName == "Leftovers")
  local okT, id = Bx.takeItem(p, m)
  check("and taken", okT and id == "I234" and m.item == nil and I.count(p, 234) == 2)
  check("a machine isn't held", select(2, Bx.giveItem(p, m, "I340")) == "cant_hold" and m.item == nil)
  m.item = 137
  held = Bx.take(p, { party(2) })
  check("mail stays out of a box", select(2, Bx.fits(p, held, box(3, 1))) == "mail")
  Bx.putBack(p, held)
  check("back in its place", p.party[2] == m)
  m.item = nil
  local sky = Pt.make(492, 30, {})
  sky.fateful, sky.form = true, 1
  Bx.putAway(p, sky)
  check("Sky Forme goes back to Land in a box", (sky.form or 0) == 0)
  check("a box's own name", Bx.boxName(p, 1):find("1") ~= nil, Bx.boxName(p, 1))
  Bx.rename(p, 1, "Fire") check("renamed", Bx.boxName(p, 1) == "Fire" and p.boxNames["1"] == "Fire")
  check("a wallpaper by default", Bx.wallpaper(p, 3) == 3 and Bx.wallpaper(p, 17) == 1 and Bx.wallpaperCount(p) == 16)
  Bx.setWallpaper(p, 3, 9) check("set", Bx.wallpaper(p, 3) == 9 and p.boxWallpapers["3"] == 8)
  Bx.setWallpaper(p, 3, 20) check("a locked one isn't", Bx.wallpaper(p, 3) == 9)
  p.boxThemes = 3 check("all of them won", Bx.wallpaperCount(p) == 24) p.boxThemes = nil
  local Story, named = require("src.core.game5.Story"), nil
  local was = Story.boxName
  Story.boxName = function(g, name) check("asked with its name", g == game and name == "Fire") return "WOOB" end
  Bx.openNaming(p, 1, function(v) named = v end)
  Story.boxName = was
  check("the game's naming screen answers", named == "WOOB")
  check("released", Bx.release(p, box(24, 9)) == true and Bx.get(p, box(24, 9)) == nil)
  valid("Boxes")

  -- the Battle Box
  local function battle(i) return Bx.addr("battle", i) end
  check("nobody in the Battle Box, and nothing made of it", #Bx.battle(p) == 0 and p.battleBox == nil and Bx.battleLocked(p) == false)
  local n, who = #p.party, p.party[3]
  local b = assert(Bx.take(p, { party(3) }))
  check("over the pad", Bx.way(b, battle(5)) == "out" and Bx.way({ origins = { battle(1) } }, party(1)) == "in"
    and Bx.way({ origins = { battle(1) } }, box(1, 1)) == nil)
  check("into the Battle Box, packed", Bx.place(p, b, battle(5)) and p.battleBox.mons[1] == who and #p.party == n - 1)
  b = Bx.take(p, { box(24, 10), box(24, 15) })
  check("two from a box", Bx.place(p, b, battle(4)) and #Bx.battle(p) == 3 and Bx.get(p, battle(2)).id == 11 and Bx.get(p, box(24, 10)) == nil)
  valid("the Battle Box")
  b = Bx.take(p, { battle(1) })
  check("taken, the rest closed up", b.mons[1] == who and #Bx.battle(p) == 2)
  Bx.putBack(p, b)
  check("back in its place", Bx.get(p, battle(1)) == who and #Bx.battle(p) == 3)
  b = Bx.take(p, { box(4, 17) })
  local okB, out = Bx.place(p, b, battle(1))
  check("a swap", okB and out and out.mons[1] == who and Bx.place(p, out, party(n)) and #p.party == n and p.party[n] == who)
  for i = 1, 3 do Bx.battle(p)[3 + i] = Pt.make(10, 5, {}) end
  b = { n = 1, mons = { Pt.make(11, 5, {}) }, origins = { box(1, 2) }, dx = { 0 }, dy = { 0 } }
  check("no more than six", select(2, Bx.fits(p, { n = 2, mons = { b.mons[1], b.mons[1] }, origins = b.origins, dx = { 0, 1 }, dy = { 0, 0 } }, battle(6))) == "no_room"
    and Bx.fits(p, b, battle(6)) == true)
  b.mons[1].item = 137
  check("no mail", select(2, Bx.fits(p, b, battle(6))) == "mail")
  check("released from it", Bx.release(p, battle(6)) == true and #Bx.battle(p) == 5)
  p.battleBox.locked, b.mons[1].item = true, nil
  local first = Bx.get(p, battle(1))
  check("locked: nothing in or out", select(2, Bx.take(p, { battle(1) })) == "locked" and select(2, Bx.fits(p, b, battle(1))) == "locked"
    and select(2, Bx.release(p, battle(1))) == "locked")
  check("nor an item", select(2, Bx.giveItem(p, first, "I234")) == "locked" and select(2, Bx.takeItem(p, first)) == "locked")
  check("said in words", T("reason.box.locked") ~= "reason.box.locked")
  p.battleBox.locked = nil

  -- (its side of the window)
  do
    local W = dofile("mods/woob_os/src/apps/boxes.lua")({ session = p, app = "battlebox" }, { bx = Bx, T = T, K = { inside = function() return false end } },
      function() return { modeColor = {}, C = {}, draw = function() end } end, nil, { tray = "battle" })
    local st, A, held = W.state, W.A, nil
    local function press(btn) W.input({ wasPressed = function(_, k) return k == btn end, isDown = function() return false end }, {}) end
    local function nav(d) W.input({ wasPressed = function() return false end, isDown = function() return false end }, { [d] = true }) end
    check("opens on it", st.tray == "battle" and st.area == "party" and W.previewMon() == first)
    W.setMode(W.SWAP)
    press("a") held = st.held
    check("picked up", held ~= nil and held.mons[1] == first and #Bx.battle(p) == 4)
    nav("up") check("its head", st.area == "tray")
    press("a") check("turned over, still in the hand", st.tray == "party" and st.held == held)
    W.close() check("closing puts it back", Bx.get(p, battle(1)) == first and st.held == nil)
    W.tap(A.TRAY) check("a tap turns it", st.tray == "battle")
    W.tap(A.TRAY + 1) check("the switch", st.tray == "party") W.tap(A.TRAY + 2) check("and back", st.tray == "battle")
    st.geo.portrait, st.area = true, "tray"
    nav("left") check("upright: left the party", st.tray == "party") nav("right") check("right the Battle Box", st.tray == "battle")
    nav("down") check("down into it", st.area == "party")
    local W2 = dofile("mods/woob_os/src/apps/boxes.lua")({ session = p, app = "storage" }, { bx = Bx, T = T, K = {} },
      function() return { modeColor = {}, C = {}, draw = function() end } end)
    check("the Boxes app opens on the party", W2.state.tray == "party" and W2.state.trays == true)
  end
  p.battleBox = nil

  -- the summary
  local s = Bx.summary(p, st, T)
  check("a summary", s and #s.rows == 6 and #s.moves > 0 and s.abilityName ~= "" and s.evTotal == 0 and s.moves[1].ppText:find("%d/%d"))
  check("its stats in the page's order", s.rows[1].iv == 31 and s.rows[4].iv == 3 and s.rows[6].iv == 5)
  for i, r in ipairs(s.rows) do check("a stat " .. i, r.value > 0) end
  check("hatched, and traded", s.memo == T("sum.hatchedAt"):format(Bx.placeName(16)) .. " " .. T("sum.traded"), s.memo)
  local come = Bx.summary(p, Pt.make(150, 80, {}), T)
  check("one come over from an older game: in a trade", come.memo == T("sum.trade"), come.memo)
  local mine = Bx.summary(p, own, T)
  check("where one was met", mine.memo:find("Pok") ~= nil or mine.memo:find("%u%l+") ~= nil, mine.memo)
  check("the EXP to the next level", s.expNext and s.expNext > 0 and s.expPct >= 0 and s.expPct <= 1)
  check("its friendship", tonumber(s.friendship) ~= nil)
  own.status = 6 Bx.forget(own) check("badly poisoned", Bx.summary(p, own, T).status == T("sum.status.psn")) own.status = nil Bx.forget(own)
  local hid = Pt.make(504, 20, {})
  hid.abilitySlot = 3
  local hs = Bx.summary(p, hid, T)
  check("a hidden ability", hs.abilityHidden == true and hs.abilityName == Gd.text(182, game.battle.data:personal(504).abilities[3]), hs.abilityName)
  check("not on the others", not mine.abilityHidden)
  local egg = Pt.make(504, 1, {})
  egg.egg, egg.hp, egg.friendship = true, 0, 3
  check("an Egg", Bx.summary(p, egg, T).eggText == T("sum.egg.soon") and not Pt.usable(egg))
  local a1, a2 = st.moves[1], st.moves[2]
  check("moves trade places", Bx.swapMoves(st, 1, 2) and st.moves[1] == a2 and Bx.summary(p, st, T).moves[1].id == a2.id, a1.id)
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
  local St = require("src.core.game5.Storage")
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
  I.add(p, 17, 3) I.add(p, 26, 1) I.add(p, 149, 2)
  local rows = Inv.bagRows(p, "MEDICINE")
  check("the Medicine pocket", #rows == 2 and rows[1].name == "Potion" and rows[1].qty == 3 and rows[1].desc ~= "", #rows)
  for _, pk in ipairs(Inv.pockets(p)) do check("words for " .. pk.id, T("pocket." .. pk.id) ~= "pocket." .. pk.id) end
  I.add(p, 18, 1)
  check("sorted by name", Inv.sortPocket(p, "MEDICINE", "name") and Inv.bagRows(p, "MEDICINE")[1].name == "Antidote")
  check("the machines keep their order", select(2, Inv.sortPocket(p, "TM_CASE", "name")) == "fixed" and #Inv.bagRows(p, "TM_CASE") == 1)
  check("nothing lost by it", #Inv.bagRows(p, "BERRY_POUCH") == 1 and #Inv.bagRows(p, "ITEMS") >= 1)
  Gd.setMoney(p, 5000)
  local balls = Mt.inBag(p, "I4")
  local ok, premier = Mt.buy(p, "I4", 10, 8)
  check("ten Poke Balls and a Premier Ball", ok and premier and Mt.inBag(p, "I4") == balls + 10 and Gd.money(p) == 3000, Gd.money(p))
  check("too dear", select(2, Mt.buy(p, "I2", 10, 8)) == "money")
  check("not enough Badges", select(2, Mt.buy(p, "I2", 1, 0)) == "badges")
  local okS, got = Mt.sell(p, "I4", 1) check("sold", okS and got == 100, got)
  check("a machine isn't sold", Mt.sellPrice("I340") == nil)
  for _, t in ipairs(Mt.tabs()) do check("a tab " .. t.key, #t.rows > 3) for _, r in ipairs(t.rows) do check("a price for " .. r.name, r.price > 0 and r.desc ~= "") end end
  Gd.setMoney(p, 99999999) check("the wallet's top", Gd.money(p) == 9999999)
  check("Badges", Gd.badges(p) == 0) p.badges[1], p.badges[2] = true, true check("two", Gd.badges(p) == 2)

  require("src.core.game5.Mail").welcome(game)
  local inbox = Mb.inbox(p)
  check("Bianca's letter", #inbox == 1 and inbox[1].from == "Bianca" and #inbox[1].lines >= 3, #inbox)
  for _, l in ipairs(inbox[1].lines) do check("its words", l:find("{") == nil and l:find("%w") ~= nil, l) end
  local holder = p.party[2]
  check("given to one", Mb.give(p, inbox[1], holder) and #Mb.inbox(p) == 0 and #Mb.held(p) == 1 and Mb.held(p)[1].monName == Gd.monName(holder))
  valid("a letter held")
  check("not to one that's holding", select(2, Mb.give(p, inbox[1], holder)) ~= nil)
  check("back to the mailbox", Mb.take(p, Mb.held(p)[1]) and #Mb.inbox(p) == 1 and holder.item == nil)
  local paper = 137 + Mb.inbox(p)[1].rec.kind
  check("its paper to the Bag", Mb.toBag(p, Mb.inbox(p)[1]) and I.count(p, paper) == 1 and #Mb.inbox(p) == 0)
  check("the party for a letter", #Mb.party(p) == #p.party and Mb.party(p)[1].species == 495)
  valid("the Bag, the Mart and Mail")
end

-- ------- the play-tied apps
do
  local routes, wild = Play.routes()
  check("routes with grass", routes and #routes == 17, routes and #routes)
  for _, r in ipairs(routes or {}) do
    check("a route's levels", r.min >= 2 and r.max <= 100 and r.min <= r.max, r.key)
    check("and its name", Play.place(r.mapId):find("Route %d") ~= nil, Play.place(r.mapId))
  end
  check("many wild ones", #wild > 40, #wild)
  check("where the player is", Play.mapNow(p) == "1" and Play.place("1") ~= "?", Play.place("1"))
  check("their own house", Play.place(tostring(game.field:zone("home") and game.field:zone("home").id)) ~= "?")
  for i = 1, 8 do p.badges[i] = true end
  local today = env.swarm.today(p, 1e9)
  check("a swarm a day", today and Gd.def(today.species) ~= nil and today.min >= 2)
  local day0 = env.swarm.now
  env.swarm.rng, env.swarm.now = function() return 0 end, function() return 1e9 end
  check("met on its route", env.swarm.encounter({ species = 504, level = 3 }, { mapId = "ZONE_" .. today.key, terrain = "land" }).species == today.species)
  check("nowhere else", env.swarm.encounter({ species = 504, level = 3 }, { mapId = "ZONE_1", terrain = "land" }).species == 504)
  env.swarm.now = day0
  p.flags[0x960] = true
  p.services = p.services or {}
  p.services.outbreak = 0
  local out = Play.outbreak(p)
  check("the game's own outbreak", out and Play.place(out.map):find("Route") ~= nil and Gd.speciesName(out.species) ~= "?")
  p.flags[0x960], p.services = nil, nil

  local A = env.auction
  Gd.setMoney(p, 900000)
  for _, l in ipairs(A.list and A.list(p) or {}) do check("a lot's name", (l.name or "") ~= "?") end
  check("Reshiram is legendary", A.tierOf(643) == "legendary", A.tierOf(643))
  check("Victini is mythical", A.tierOf(494) == "mythical", A.tierOf(494))
  check("Snivy is prized or a starter's", A.tierOf(495) ~= nil and A.tierOf(495) ~= "common", A.tierOf(495))
  check("the GTS makes strangers'", env.gts.make(p, 133, 20, { "Kei", "jp", 0 }, 12345, false).otName == "Kei")
  check("the GTS knows the ones seen", #env.gts.seenSpecies(p) > 0)
  local spot = Bx.addr("box", 1, 1)
  local mine = Bx.get(p, spot)
  local recv = env.gts.make(p, 143, 20, { "Kei", "jp", 0 }, 12345, false)
  check("a swap in a box", mine and env.gts.swap(p, spot, recv, { "Kei", "jp", 0 }) == mine and Bx.get(p, spot) == recv)
  check("the last one that can battle isn't sent", env.gts.canSend(p, spot) == true)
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
  local atk = Gd.stats(tr)[2]
  for _ = 1, 6 do D.train(p, tr, 2, 50) end
  check("trained", D.points(tr, 2) == 252 and tr.evs[2] == 252, D.points(tr, 2))
  check("its Attack up", Gd.stats(tr)[2] > atk, Gd.stats(tr)[2])
  check("Special Attack is its own", D.train(p, tr, 4, 10) and tr.evs[5] == 10 and tr.evs[4] == 0)
  D.train(p, tr, 1, 50) check("its HP too", tr.maxHp == Gd.stats(tr)[1] and tr.hp <= tr.maxHp)
  valid("the Dojo")

  local J = env.journal
  local function ev(name, e) J.on(name, Play.translate[name](e)) end
  local foe = Pt.make(506, 12, {})
  local lenora = { class = 11, id = 1, name = "Lenora" }
  local b = { hero = p.party[1], foe = foe, foes = { foe }, trainer = true, opponent = lenora, turn = 3,
              owner = function(_, t) return t.name, "Leader" end }
  ev("battle.started", { battle = b, kind = "trainer", trainerClass = 11, speciesId = 506, level = 12 })
  ev("battle.damage_dealt", { battle = b, user = p.party[1], target = foe, move = { id = 33 }, crit = true, typeMult = 20 })
  ev("battle.fainted", { battle = b, sideName = "enemy", speciesId = 506, battlerId = 1, turn = 3 })
  ev("battle.ended", { battle = b, result = "win", turn = 3 })
  local g = J.gym()
  check("a Gym's box score", g and g.name == "Lenora" and g.me == 1 and g.fin and g.fin.mv == 33 and g.fin.crit, g and g.name)
  check("counted", env.challenges ~= nil and #env.challenges.list(p) == 5)
  -- (the same through the engine's API 3)
  do
    local EvM, HkM, data = require("src.mods.Events"), require("src.mods.Hooks"), {}
    game.data = data
    require("src.mods.DSRecords").bind(data, game)
    local loader = { generation = 5, version = GAME, events = EvM.new(), hooks = HkM.new(), _game = function() return game end }
    local api = require("src.mods.UnifiedCallbacks").new(loader, "woob_os")
    Play.attach({ events = api.events }, J)
    local caught, wins = J.count("caught"), J.count("trainer")
    local party = p.party
    loader.events:emit("pokemon.caught", { battle = game.battle, game = game, mon = party[2], species = party[2].id, speciesId = party[2].id, isNew = false })
    check("API 3: a catch", J.count("caught") == caught + 1 and J.catch().sp == party[2].id, J.catch() and J.catch().sp)
    loader.events:emit("pokemon.evolved", { mon = party[2], fromSpecies = 495, toSpecies = 496 })
    check("API 3: an evolution", J.log()[1].k == "evolve" and J.log()[1].from == 495 and J.log()[1].sp == 496, J.log()[1].from)
    loader.events:emit("egg.hatched", { mon = party[2], species = 172, slot = 2 })
    check("API 3: a hatch", J.log()[1].k == "hatch" and J.log()[1].sp == party[2].id, J.log()[1].k)
    b.turn = 4
    loader.events:emit("battle.started", { battle = b, kind = "trainer", trainerClass = 11, speciesId = 506, level = 12 })
    loader.events:emit("battle.damage_dealt", { battle = b, user = b.hero, target = foe, move = { id = 33, name = "Tackle" }, damage = 9, crit = true, typeMult = 20 })
    loader.events:emit("battle.fainted", { battle = b, sideName = "enemy", speciesId = 506, battlerId = 1, turn = 4 })
    loader.events:emit("battle.ended", { battle = b, result = "win", turn = 4 })
    local g3 = J.gym()
    check("API 3: a win", J.count("trainer") == wins + 1 and g3 and g3.me == 1 and g3.fin and g3.fin.mv == 33 and g3.fin.crit
      and g3.fin.by == b.hero.id, g3 and g3.fin and g3.fin.by)
    env.swarm.now = function() return 1e9 end
    api.hooks:wrap("encounter.species", function(nxt, enc, ctx) return env.swarm.hook(nxt(enc, ctx), ctx) end)
    local got = loader.hooks:call("encounter.species", function(e) return e end, { species = 504, level = 3 },
      { mapId = "ZONE_" .. today.key, terrain = "land" })
    check("API 3: the swarm on its route", got and tonumber(got.species) == today.species, got and got.species)
    env.swarm.now = day0
    local off = 0
    for i = 1, 649 do
      local id = require("src.mods.DSRecords").id(i, "species", 5, data)
      if Gd.speciesId(i) ~= id or Gd.speciesNumber(id) ~= i then off = off + 1 if off < 5 then print("  id", i, id, Gd.speciesId(i)) end end
    end
    check("API 3: species' ids are the engine's", off == 0, off)
  end
  for _, e in ipairs(env.challenges.list(p)) do check("a goal's words", not env.challenges.text(e):find("%?") and not env.challenges.text(e):find("%%"), env.challenges.text(e)) end
  local job = env.errands.board(p)[1]
  check("errands on the board", job ~= nil)
  local goer = Bx.get(p, spot)
  local sent, why = env.errands.send(p, job.key, { spot }, os.time())
  check("one sent on an errand", sent and Bx.get(p, spot) == nil, why)
  env.errands.settle(p, os.time() + 2 * 86400)
  local got, whyC = env.errands.collect(p, 1)
  local home = false
  for _, box in pairs(p.boxes) do for _, m in pairs(box) do home = home or m == goer end end
  for _, m in ipairs(p.party) do home = home or m == goer end
  check("and back", got and home, tostring(whyC))
  valid("an errand")
  local ok, err = pcall(env.news.tick, p) check("the News ticks", ok, err)
  p.services = { postgame = { hallOfFame = { { entry = 4, year = 2026, month = 1, day = 1, party = {
    { id = 497, level = 60, gender = 0, pid = 1, otId = 1, otSecret = 1, otName = "Hilbert", moves = { 1 } } } } } } }
  local h = env.hall.teams(p)
  check("the Hall of Fame", env.hall.count(p) == 1 and #h == 1 and h[1].number == 4 and h[1].members[1].name == "Serperior" and h[1].members[1].gender == "M")
  env.hall.cry(h[1].members[1]) check("its cry", cried == 1)
  p.services.postgame.firstClear = { entry = 1, party = { { id = 503, level = 50, gender = 1, pid = 1, otId = 1, moves = { 1 } } } }
  h = env.hall.teams(p)
  check("and under it the team that finished the story", env.hall.count(p) == 2 and #h == 2 and h[1].number == 4 and h[2].first == true
    and not h[1].first and h[2].members[1].name == "Samurott")
  p.services = nil
end

-- ------- the Professor's PC: her rating, the engine's own count of it
do
  local Ok, E = env.oak, require("src.core.game5.DexEvaluation")
  local flags = p.flags
  p.nationalDex, p.flags = nil, {}
  check("no line to her before the game has one", not Ok.available(p) and not Ok.available(nil))
  p.flags = { [0x962] = true }
  check("and one after", Ok.available(p))
  for _, n in ipairs({ 0, 39, 40, 150, 156 }) do
    p.seen, p.caught = {}, {}
    for id = 494, 493 + n do p.seen[tostring(id)], p.caught[tostring(id)] = true, true end
    p.seen["649"] = true
    local r = Ok.rating(p)
    local line, count, done = E.report(game, 1)
    check("Unova's: " .. n, r.total == 156 and r.caught == count and r.complete == done and #r.words > 20 and not r.words:find("[{}\n]"), r.words)
    check("how far to the next", done and not r.toNext or not r.toNext or E.report(game, 1) == line and r.toNext > 0 and r.toward >= 0 and r.toward < 1, r.toNext)
    if n == 39 then check("one more", r.toNext == 1, r.toNext) end
    if n == 40 then check("forty more", r.toNext == 40 and r.toward == 0, r.toNext) end
  end
  p.nationalDex, p.seen, p.caught = true, {}, {}
  for id = 1, 640 do p.seen[tostring(id)], p.caught[tostring(id)] = true, id <= 300 or nil end
  local r = Ok.rating(p)
  check("everybody's, once the National one is given", r.total == 649 and r.caught == 300 and #r.map == 649 and r.map[300] == 2 and r.map[301] == 1
    and r.map[641] == 0 and r.toNext == 50, r.caught)
  p.nationalDex, p.flags = nil, flags
end

-- ------- the Pokedex
do
  local Dx = env.dex
  p.nationalDex = nil
  p.seen, p.caught = { ["25"] = true, ["494"] = true, ["495"] = true, ["201"] = true, ["585"] = true }, { ["495"] = true, ["201"] = true }
  p.seenForms, p.seenShinyForms = { ["201"] = 1 + 2 ^ 26, ["585"] = 4 }, { ["585"] = 1 }
  check("the Pokedex is given", Dx.available(p) and not Dx.available({ stage = 1 }))
  local b = Dx.open(p)
  local uno = b.lists.unova
  check("Unova alone", b.modes[1] == "unova" and #b.modes == 1 and #uno == 156 and uno[1].sp == 494 and uno[1].numText == "000" and uno[2].sp == 495, #uno)
  check("counted", b.counts.unova.caught == 1 and b.counts.unova.seen == 3, b.counts.unova.seen)
  p.nationalDex = true
  b = Dx.open(p)
  check("and the National one", #b.modes == 2 and #b.lists.national == 649 and b.lists.national[649].name == "Genesect")
  local t0 = os.clock()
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
        for _, x in ipairs(pg.where) do words[#words + 1] = x.place words[#words + 1] = x.methodText .. x.levels METHODS[x.method] = true end
        for _, k in ipairs({ "level", "tm", "egg", "tutor" }) do for _, m in ipairs(pg.moves[k]) do words[#words + 1] = m.name end end
        for _, x in ipairs(pg.abilities) do words[#words + 1] = x.name words[#words + 1] = x.desc end
        for _, w in ipairs(words) do
          if type(w) ~= "string" or w == "" or w == "?" or w:find("dex%.") or w:find("%%s") or w:find("%f[%a]nil%f[%A]") or w:find("{") then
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
  print(("  the whole book, twice: %.1f s"):format(os.clock() - t0))
  check("every page's words", blank == 0, blank)
  check("every way of finding one", METHODS.grass and METHODS.dark and METHODS.shaking and METHODS.surf and METHODS.ripple
    and METHODS.super and METHODS.rippleRod)
  check("the forms", forms > 100, forms)
  local snivy = Dx.page(b.lists.national[495])
  check("Snivy", snivy.heightM == "0.6 m" and snivy.weightM == "8.1 kg" and snivy.stats[6] == 63 and snivy.category == "Grass Snake Pokémon",
    snivy.heightM .. snivy.weightM .. snivy.category)
  check("as the game writes them", snivy.heightI == "2'00\"" and snivy.weightI == "17.9 lbs", snivy.heightI .. snivy.weightI)
  check("to Servine, to Serperior", snivy.base == 495 and #snivy.evolutions == 2 and snivy.evolutions[1].how == T.f("dex.evo.level", 17), snivy.evolutions[1].how)
  check("its hidden ability", #snivy.abilities == 2 and snivy.abilities[2].name:find("Contrary") ~= nil, snivy.abilities[2] and snivy.abilities[2].name)
  local tms = 0
  for id = 328, 620 do local info = I.info(cart, id) if info and info.machine and I.learns(cart, 495, id) then tms = tms + 1 end end
  check("its machines are the game's", #snivy.moves.tm == tms and tms > 10, #snivy.moves.tm .. "/" .. tms)
  check("its egg moves", #snivy.moves.egg > 4 and snivy.moves.egg[1].name ~= "?", #snivy.moves.egg)
  local shel = Dx.page(b.lists.national[616])
  check("Shelmet for Karrablast", shel.evolutions[1].how == T.f("dex.evo.tradeFor", "Karrablast"), shel.evolutions[1].how)
  check("Karrablast for Shelmet", Dx.page(b.lists.national[588]).evolutions[1].how == T.f("dex.evo.tradeFor", "Shelmet"))
  check("Eevee's seven", #Dx.page(b.lists.national[133]).evolutions == 7)
  local deoxys = Dx.formEntry(b.lists.national[386], Dx.forms(b.lists.national[386], p)[2])
  check("Attack Deoxys", Dx.page(deoxys).stats[2] == 180, Dx.page(deoxys).stats[2])
  local un = Dx.forms(b.lists.national[201], p)
  check("Unown's letters", #un == 28 and un[27].name == "!" and un[27].seen and not un[2].seen)
  local deer = Dx.forms(b.lists.national[585], p)
  check("Deerling's seasons, a shiny one's too", #deer == 4 and deer[3].seen and deer[1].seen and not deer[2].seen and deer[3].name == "Autumn", deer[3].name)
  check("Darmanitan's Zen Mode has its own page", Dx.page(Dx.formEntry(b.lists.national[555], Dx.forms(b.lists.national[555], p)[2])).stats[2] == 30)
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
    -- (what it wasn't given, its species')
    local text, personal, e79 = Gd.text, Gd.personal, b.lists.national[79]
    Gd.personal = function(sp, ...)
      local d = personal(names[sp] and 79 or sp, ...)
      return names[sp] and d:sub(1, 36) .. "\0\0\0\0" .. d:sub(41) or d
    end
    Gd.text = function(bank, sp) if names[sp] then return "" end return text(bank, sp) end
    local own79, h = Dx.page(e79), Dx.page(Dx.formEntry(e79, f[3]))
    check("a form without a size or words: its species'", h and h.heightM == own79.heightM and h.heightM ~= "0.0 m" and h.weightM == own79.weightM
      and h.category == own79.category and #h.description > 20 and h.description == own79.description, h and h.heightM .. h.weightM .. h.category)
    Gd.text, Gd.personal = text, personal
    Gd.addedList, Gd.page, Gd.speciesId, env.wooble = list, page, id, wd
  end
  local seasonal
  for _, e in ipairs(b.lists.national) do for _, x in ipairs(Dx.page(e).where) do if x.methodText:find("Winter") then seasonal = true end end end
  check("some only in a season", seasonal)
  if os.getenv("DEX") then
    for _, sp in ipairs({ 504, 509, 522, 585, 613, 130, 550, 636, 529, 588 }) do
      local e = b.lists.national[sp]
      local pg = Dx.page(e)
      print(e.name, pg.category, pg.weightI)
      for _, x in ipairs(pg.where) do print("   ", x.place, x.methodText, x.levels, x.chanceText) end
      for _, x in ipairs(pg.evolutions) do print("   ->", x.toName, x.how) end
      for _, x in ipairs(pg.info) do print("   ", x.label, x.value) end
    end
  end
end
-- ------- the Help app
do
  local Hp, s = env.help, game.player
  local was, dex, flags = s.help, s.nationalDex, s.flags
  s.help, s.nationalDex, s.flags = nil, nil, {}
  local few, most = Hp.groups(s), nil
  local function count(groups) local k = 0 for _, g in ipairs(groups) do k = k + #g.topics end return k end
  s.nationalDex, s.flags = true, { [0x960] = true }
  most = Hp.groups(s)
  check("the subjects and their topics", #most == 7 and count(most) == 58, count(most))
  check("some wait for the National Pokedex", count(few) < 58 and count(few) > 20, count(few))
  check("the same list again", Hp.groups(s) == most)
  check("a name's case", most[1].title == "Main Menu" and most[4].title == "About “Menu”", most[4].title)
  check("small letters left as they are", most[1].topics[7].title == "Nintendo Wi-Fi Connection Settings", most[1].topics[7].title)
  check("what's said by its letters", most[2].topics[2].title == "Move Pokémon In The PC", most[2].topics[2].title)
  local blank, long, loose = 0, 0, 0
  for _, g in ipairs(most) do
    for _, t in ipairs(g.topics) do
      for _, page in ipairs(t.pages) do
        if #page.blocks == 0 then blank = blank + 1 end
        for _, b in ipairs(page.blocks) do
          if b.text == "" or b.text:find("[\n{]") or b.text:find("■", 1, true) then loose = loose + 1 end
          long = math.max(long, #b.text)
        end
      end
    end
  end
  check("every page has words, whole", blank == 0 and loose == 0 and long > 80, blank .. " " .. loose .. " " .. long)
  local kinds = {}
  for i, b in ipairs(Hp.blocks("■ To heal it:\n-Let it rest at a Pokémon Center\n-Use an HM or other moves that can be\n used outside\n\nA line that runs to the side of it\nand on.\n-ITEMS\nSome can be held.")) do kinds[i] = b.kind .. ":" .. b.text end
  check("headings, points, paragraphs", table.concat(kinds, "|") == "head:To heal it:|point:Let it rest at a Pokémon Center|point:Use an HM or other moves that can be used outside|p:A line that runs to the side of it and on.|point:ITEMS|p:Some can be held.", table.concat(kinds, "|"))
  local W = load("src/apps/help.lua")({ session = s }, { help = Hp, T = T, now = os.clock, K = { textCache = function(f) return f end,
    swipeTo = function(_, phase, dx, _, turn) if phase == "released" then turn(dx < 0 and 1 or -1) end end } })
  local st, AR = W.state, W.A
  local function press(k) return W.input({ wasPressed = function(_, b) return b == k end }, {}) end
  local function nav(d) return W.input({ wasPressed = function() return false end }, { [d] = true }) end
  press("a") nav("down") nav("down") press("a")
  check("a topic read", st.pane == "read" and st.topic == 3 and #s.help == 1 and Hp.isRead(s, most[1].topics[3]))
  check("one less unread", Hp.unread(s, most[1]) == 7)
  nav("right") nav("right") check("its last page", st.page == 3 and st.topic == 3)
  nav("right") check("on into the next topic", st.topic == 4 and st.page == 1 and #s.help == 2)
  nav("left") check("and back to the end of it", st.topic == 3 and st.page == 3)
  check("a swipe on", W.swipe("begin", 0) == true and (W.swipe("released", -40) or st.topic == 4))
  press("l") check("L: the topic before", st.topic == 3 and st.page == 1)
  st.topic, st.page = 1, 1 nav("left") check("nothing before the first", st.topic == 1 and st.page == 1)
  st.topic, st.page = 8, 1 press("a") check("A at the very end: back to the list", st.pane == "topics")
  W.tap(AR.GROUP + 2) W.tap(AR.TOPIC + 1) check("by touch", st.group == 2 and st.pane == "read" and st.topic == 1)
  W.tap(AR.BACK) check("the list, then the subjects, then closed", st.pane == "topics" and press("b") == true and st.pane == "groups" and press("b") == false)
  check("the game's own check takes it", require("src.core.game5.menu.Help").valid(s.help))
  W.close()
  s.help, s.nationalDex, s.flags = was, dex, flags
end
for name, why in pairs(errors) do if name ~= "src.mods.DSArt" then check("the engine's " .. name, false, why) end end
print(("%d/%d checks passed  (woob_os gen5 models, %s)"):format(n - bad, n, GAME))
os.exit(bad == 0 and 0 or 1)
