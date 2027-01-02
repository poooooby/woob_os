-- Where the Pokémon WoobOS hands out are from, off Gen 3 (src/ds/origin.lua, src/gb/origin.lua ; Gen 3's: savefile_test):
-- every kind at its least level has an origin of its game's, hatched, met or an event's ; a legendary one's personality
-- and IVs come out of one seed, found again here the other way round ; and it's all still there after a cartridge save.
-- Needs the cart imported (skipped without it).
--   luajit mods/woob_os/tests/origin_test.lua [red|blue|yellow|gold|silver|crystal|heartgold|soulsilver|black|white]
--   (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;./?/init.lua;" .. package.path
love = love or {}
local GEN = ({ red = 1, blue = 1, yellow = 1, gold = 2, silver = 2, crystal = 2, heartgold = 4, soulsilver = 4, black = 5, white = 5 })[GAME]
local ROOT, floor = "mods/woob_os/", math.floor
local probe = io.open(GAME .. "/rom-cache.complete", "rb") or io.open(GAME .. "/data/generated/pokemon.lua", "rb")
if not probe then print("origin_test: skipped (" .. GAME .. " isn't imported)") return end
probe:close()
math.randomseed(7)

local n, bad = 0, 0
local function check(what, ok, more)
  n = n + 1
  if not ok then bad = bad + 1 print("FAIL " .. what .. (more ~= nil and "  (" .. tostring(more) .. ")" or "")) end
end
local function load(path) return assert(loadfile(ROOT .. path))() end
local function read(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local d = f:read("*a")
  f:close()
  return d
end

-- ------- the game
local game = {}
local H = { gen = GEN, game = function() return game end, session = function() return game.player or game.save end,
            gameId = function() return GAME end }
function H.engine(name)
  local other = tonumber(name:match("gen(%d)") or name:match("game(%d)"))
  if other and other ~= GEN then return nil end
  local ok, m = pcall(require, name)
  return ok and type(m) == "table" and m or nil
end
local s, Gd, Or, makePort
if GEN >= 4 then
  local Cart = require("src.import.gen" .. GEN .. ".Cart")
  local cart = Cart.new(function(path) return read(GAME .. "/" .. Cart.fileFor(path)) end, GAME)
  game.cart, game.version = cart, GAME
  if GEN == 4 then
    s = require("tests.gen4.support.goldenrod_save")(0, 155)
    s.version = GAME
    require("src.core.game4.SaveCheck").prepare(cart, s)
    game.dialogue = require("src.core.game4.Dialogue").new(cart)
    Gd, makePort = load("src/gen4/data.lua")(H), load("src/gen4/port.lua")
  else
    s = require("src.core.game5.Profile").new(GAME)
    s.stage = 6
    s.name, s.starter, s.map, s.x, s.y, s.dir = "Hilbert", 495, "zone:1", 5, 12, "up"
    game.text, game.field = require("src.core.game5.Text").new(cart), require("src.core.game5.Field").new(cart)
    game.battle, game.season = require("src.core.game5.Battle").new(cart), 1
    Gd, makePort = load("src/gen5/data.lua")(load("src/gen4/data.lua"))(H), load("src/gen5/port.lua")(load("src/gen4/port.lua"))
  end
  game.player = s
  require("src.save_convert.ds.DSSave").setCart(cart)
  Or = load("src/ds/origin.lua")(load("src/origin.lua"))(H.engine, Gd)
else
  require("src.core.GameVersion").set(GAME)
  if GEN == 2 then
    game.data = {}
    for _, k in ipairs({ "pokemon", "items", "moves", "type_chart" }) do game.data[k] = assert(loadfile(GAME .. "/data/generated/" .. k .. ".lua"))() end
    s = require("src.core.gen2.Save").newGame()
    s.player.name, s.player.id, s.player.gender = "KRIS", 12345, "female"
  else
    love = require("tests.love_stub")
    local Data = require("src.core.Data")
    if not Data.text_pointers then Data:load() end
    game.data = Data
    s = require("src.core.SaveData").newGame()
  end
  game.save = s
  Gd, makePort = load("src/gb/data.lua")(H), load("src/gb/port.lua")
  Or = load("src/gb/origin.lua")(H, Gd)
end
local Pt = makePort(H, Gd, { origin = Or })

-- ------- the least levels, as R-Bay has them
local Au = load("src/auction.lua")(function() return nil end, { port = Pt, origin = Or, now = os.time })
local function at(dex) return Au.minLevel(Pt.species(dex)) end
if GEN >= 4 then
  check("Mewtwo from Lv. 70, Arceus 100, Rayquaza 50", at(150) == 70 and at(493) == 100 and at(384) == 50, at(150))
  check("Dialga at any", at(483) == 1, at(483))
  check("one friends make evolves after its Egg", at(197) == 2 and at(169) == 23, at(169))
  if GEN == 5 then check("Kyurem, Landorus, Victini", at(646) == 75 and at(645) == 70 and at(494) == 15, at(646)) end
else
  check("Mewtwo from Lv. 70, the birds 50", at(150) == 70 and at(144) == 50 and at(146) == 50, at(150))
  check("out of an Egg at 5", at(1) == 5 and at(3) == 32, at(1))
  if GEN == 1 then check("Magmar, Hitmonlee and Kadabra as they grow up", at(126) == 30 and at(106) == 20 and at(64) == 20)
  else
    local C = GAME == "crystal"
    check("Lugia and Ho-Oh", at(249) == (C and 60 or 40) and at(250) == (C and 60 or 40), at(249))
    check("Hitmontop from Lv. 20, Umbreon from 6", at(237) == 20 and at(197) == 6, at(197))
  end
end

-- ------- every kind
-- the seed a personality and IVs have in common, looked for backwards: the first number's top half is the
-- personality's low one
local function roll(x)
  local lo, hi = x % 65536, floor(x / 65536)
  return (lo * 0x4E6D + ((lo * 0x41C6 + hi * 0x4E6D) % 65536) * 65536 + 0x6073) % 4294967296
end
local function linked(pid, iv)
  local one, two = pid % 65536, floor(pid / 65536)
  local a, b = iv[1] + iv[2] * 32 + iv[3] * 1024, iv[4] + iv[5] * 32 + iv[6] * 1024
  for low = 0, 65535 do
    local x = roll(one * 65536 + low)
    if floor(x / 65536) == two then
      x = roll(x)
      if floor(x / 65536) % 32768 == a and floor(roll(x) / 65536) % 32768 == b then return true end
    end
  end
  return false
end
local EVENTS = { [151] = true, [251] = true, [385] = true, [386] = true, [490] = true, [493] = true, [647] = true, [648] = true, [649] = true }
local function stands(dex)
  return dex == 132 or dex == 201 or dex >= 144 and dex <= 146 or dex == 150 or dex == 151 or dex >= 243 and dex <= 245
    or dex >= 249 and dex <= 251 or dex >= 377 and dex <= 386 or dex >= 480 and dex <= 494 and dex ~= 489 or dex >= 638
end
local kept, wrong, links = {}, {}, 0
for dex = 1, Pt.MAX_DEX do
  local sp = Pt.species(dex)
  local mon = sp and dex ~= 292 and Pt.make(sp, math.max(2, at(dex)), {})
  if mon then
    local ok
    if GEN == 4 then
      if not stands(dex) then ok = mon.eggLocation == 2000 and mon.metLocation == 182 and mon.metLevel == 0 and mon.eggDate ~= nil and not mon.fateful
      elseif EVENTS[dex] then ok = mon.fateful and mon.ot ~= nil and mon.ball == 16 and next(mon.ribbons) ~= nil and mon.metLocation > 3000
      else ok = mon.eggLocation == nil and mon.metGame ~= nil and mon.metLevel <= mon.level and mon.ot == nil end
      if ok and stands(dex) and not EVENTS[dex] and dex ~= 132 and dex ~= 201 then links, ok = links + 1, linked(mon.pid, mon.ivs) end
    elseif GEN == 5 then
      if not stands(dex) then ok = mon.eggLocation == 60002 and mon.metLocation == 16 and mon.metLevel == 1 and mon.eggOn ~= nil and mon.origin == nil
      elseif dex < 494 then ok = mon.metLocation == 30001 and mon.metLevel == mon.level and mon.origin <= 12 and mon.nature == mon.pid % 25
      elseif EVENTS[dex] then ok = mon.fateful and mon.otName ~= nil and mon.ball == 16 and floor(mon.pid / 65536) % 2 == 0
      else ok = mon.metLevel == at(dex) and mon.origin >= 20 and mon.eggLocation == nil end
      if ok and dex < 494 and stands(dex) and not EVENTS[dex] and dex ~= 132 and dex ~= 201 then links, ok = links + 1, linked(mon.pid, mon.ivs) end
    elseif GEN == 1 then
      local own = dex >= 144 and dex <= 146 or dex == 150 or dex == 151
      ok = own == (mon.catchRate ~= 0) and (dex ~= 151 or mon.otName == "YOSHIRA" and mon.dvs.attack == 10 and mon.dvs.defense == 1)
    elseif GAME == "crystal" then
      if not stands(dex) then ok = mon.caughtLevel == 1 and mon.caughtLocation == 15 and mon.caughtTime == 2 and mon.caughtByGender == "girl"
      elseif dex < 152 and dex ~= 132 then ok = mon.caughtLevel == 0 and mon.caughtLocation == 0 and mon.caughtTime == 0
      else ok = mon.caughtLevel == at(dex) and mon.caughtLocation > 0 end
    else
      ok = dex == 251 and mon.caughtData == 5 * 256 + 127 or dex ~= 251 and (mon.caughtData or 0) == 0
    end
    if not ok then wrong[#wrong + 1] = dex end
    kept[#kept + 1] = mon
  else
    if dex ~= 292 then wrong[#wrong + 1] = dex .. "?" end
  end
end
check("every kind has an origin of this game's", #wrong == 0, table.concat(wrong, " "))
if GEN >= 4 then check("the legends' personality and IVs out of one seed", links >= 25, links) end

-- a seed shown beforehand, and shiny ones
if GEN >= 4 then
  for _, dex in ipairs({ 150, 132, 201, 384 }) do
    local seed = Or.draw(dex, 4711, 8, s.trainerId, s.secretId or 0, false)
    local iv = Or.ivs(dex, seed)
    local mon = Pt.make(dex, 80, { seed = seed, ivs = { hp = 1, atk = 1, def = 1, spa = 1, spd = 1, spe = 1 } })
    local got = Pt.ivsOf(mon)
    check("the IVs shown are the ones it has: " .. dex, got.hp == iv.hp and got.atk == iv.atk and got.def == iv.def and got.spa == iv.spa
      and got.spd == iv.spd and got.spe == iv.spe)
    local star = Pt.make(dex, 80, { shiny = true })
    check("a shiny one: " .. dex, Pt.shiny(star) == true and (star.metLocation ~= nil))
  end
  check("an event's never shiny", not Or.canShine(151) and not Pt.shiny(Pt.make(151, 50, { shiny = true })))
  check("a stranger's keeps the stranger", (function()
    local mon = Pt.make(25, 12, { ot = "Mei", otId = 4242 })
    return (mon.ot or mon.otName) == "Mei" and mon.otId == 4242 and mon.eggLocation ~= nil
  end)())
  check("one below its level: as the game writes it", Pt.make(150, 20, {}).metGame == nil and Pt.make(150, 20, {}).origin == nil)
elseif GEN == 2 then
  check("a shiny legend, and Mew never", Pt.shiny(Pt.make(Pt.species(249), 70, { shiny = true })) and not Pt.shiny(Pt.make(Pt.species(151), 50, { shiny = true })))
end

-- ------- shiny ones that hatched: clear of the two patterns a mystery gift's or an event's shiny one shows
if GEN >= 4 then
  check("IVs that go with a personality by chance are told", Or.byChance(0x9AECEDB8, { hp = 20, atk = 12, def = 7, spa = 21, spd = 4, spe = 24 })
    and Or.byChance(0xC6494FEC, { hp = 6, atk = 6, def = 18, spa = 23, spd = 12, spe = 0 })
    and not Or.byChance(0xC6494FEC, { hp = 7, atk = 6, def = 18, spa = 23, spd = 12, spe = 0 }))
end
if GEN == 4 then
  local low = 0
  for i = 1, 600 do
    local pid = Or.personality(16, nil, 23516, 0, true)
    if not pid or pid % 65536 < 256 then low = low + 1 end
  end
  check("a shiny one's low half isn't under 256", low == 0, low)
  local rec = { species = 92, level = 20, pid = 0xC6494FEC, ivs = { 6, 6, 18, 0, 23, 12 } }
  Or.stamp(rec, nil, s, true)
  check("one of its IVs is a point off then", rec.ivs[1] == 7 and rec.ivs[2] == 6 and rec.ivs[4] == 0 and rec.metLocation == 182, rec.ivs[1])
end

-- ------- bids from before a kind had its origin: they arrive the way they were listed
do
  local function bid(dex, level, shiny, roll) return { sp = Pt.species(dex), level = level, shiny = shiny, roll = roll } end
  check("a bid on a bred one", not Au.asListed(bid(1, 50, true)))
  check("a bid with its seed", not Au.asListed(bid(150, 80, false, 4711)))
  check("one under its level", Au.asListed(bid(150, 45, false)))
  check("a shiny Mew from before", Au.asListed(bid(151, 50, true)))
  if GEN >= 4 then check("IVs without their seed", Au.asListed(bid(150, 80, false))) end
  local six = { hp = 31, atk = 7, def = 9, spa = 11, spd = 13, spe = 15 }
  for _, dex in ipairs({ 150, 151 }) do
    local mon = Pt.make(Pt.species(dex), 80, { ivs = six, shiny = true, asListed = true })
    check("shiny as listed: " .. dex, GEN == 1 or Pt.shiny(mon) == true)
    if GEN >= 4 then
      local got = Pt.ivsOf(mon)
      check("its IVs as listed: " .. dex, got.hp == 31 and got.atk == 7 and got.def == 9 and got.spa == 11 and got.spd == 13 and got.spe == 15)
    elseif GEN == 1 then check("its trainer the player: " .. dex, mon.otName ~= "YOSHIRA") end
  end
end

-- ------- out to a cartridge save and back
local SaveConvert = require("src.save_convert.SaveConvert")
local function same(a, b, keys)
  for _, k in ipairs(keys) do
    local x, y = a[k], b[k]
    if type(x) == "table" then x, y = table.concat(x, "-"), type(y) == "table" and table.concat(y, "-") or nil end
    if (x or 0) ~= (y or 0) then return k .. " " .. tostring(x) .. " / " .. tostring(y) end
  end
end
if GEN == 4 then
  local KEYS = { "pid", "ivs", "metGame", "metLocation", "metLevel", "eggLocation", "metTerrain", "ball", "fateful", "ot", "otId" }
  local pick = { 1, 144, 151, 201, 249, 251, 385, 386, 490, 493 }
  for i = 1, #pick, 5 do
    while #s.party > 1 do table.remove(s.party) end
    local sent = {}
    for k = i, math.min(#pick, i + 4) do
      sent[#sent + 1] = Pt.make(pick[k], 100, {})
      s.party[#s.party + 1] = sent[#sent]
    end
    local ok, bytes, why = pcall(SaveConvert.exportSav, s, GAME)
    check("exported", ok and type(bytes) == "string", ok and why or bytes)
    local back, off = nil, nil
    if ok and type(bytes) == "string" then back, off = SaveConvert.importSav(bytes, GAME, GAME) end
    check("and read again", type(back) == "table", off)
    for k, mon in ipairs(type(back) == "table" and sent or {}) do
      local got, own = back.party[k + 1], GAME == "heartgold" and 7 or 8
      if got and mon.metGame == own then got.metGame = own end
      off = got and same(mon, got, KEYS) or not got and "gone"
      check("kept in a .sav: " .. Gd.speciesName(mon.species), not off, off)
    end
  end
elseif GEN == 5 then
  -- (one Pokémon as the exporter writes it, read again ; and the game's own check of a save with it)
  local BlackMon, Mon = require("src.save_convert.ds.BlackMon"), require("src.save_convert.ds.Mon")
  local Profile = require("src.core.game5.Profile")
  local KEYS = { "pid", "ivs", "metLocation", "metLevel", "metOn", "eggLocation", "eggOn", "metTerrain", "ball", "nature", "fateful", "otName", "otId" }
  s.party = { Pt.make(495, 10, {}) }
  for _, dex in ipairs({ 1, 144, 151, 201, 249, 251, 385, 386, 490, 493, 494, 638, 641, 644, 646, 647, 648, 649 }) do
    local mon = Pt.make(dex, 100, {})
    s.party[2] = mon
    local fine, why = Profile.valid(s, game.field, game.battle)
    check("the game takes it: " .. Gd.speciesName(dex), fine, why)
    local bytes, field = BlackMon.pack(game.battle.data, s, mon)
    local got = bytes and BlackMon.fromRaw(game.battle.data, s, Mon.decode(Mon.unpack(bytes, true), 5))
    -- (the game's own way in has no Cherish Ball: it makes one a Poké Ball)
    if got and mon.ball == 16 and got.ball == 4 then got.ball = 16 end
    local off = got and same(mon, got, KEYS) or not got and "gone " .. tostring(field)
    check("kept in a .sav: " .. Gd.speciesName(dex), not off, off)
  end
else
  -- (the Game Boy's: the first Box, read again)
  if GEN == 2 then
    SaveConvert.setGen2DataStub(assert(SaveConvert.gen2DataFromDir(GAME)))
    s.position = { mapGroup = 24, mapNumber = 7, x = 3, y = 3 }
  else
    SaveConvert.setGen1DataStub(assert(SaveConvert.gen1DataFromDir(GAME)), GAME)
  end
  local KEYS = GEN == 1 and { "catchRate", "otId" } or GAME == "crystal" and { "caughtLevel", "caughtLocation", "caughtTime", "otId" } or { "otId" }
  s.party = {}
  local sent = {}
  for _, dex in ipairs(GEN == 1 and { 4, 1, 26, 132, 150, 151 } or { 155, 1, 150, 151, 249, 251 }) do
    local mon = Pt.make(Pt.species(dex), 80, {})
    Pt.give(s, mon)
    sent[#sent + 1] = mon
  end
  local ok, bytes, why = pcall(SaveConvert.exportSav, s, GAME)
  check("exported", ok and type(bytes) == "string", ok and why or bytes)
  local back, off = nil, nil
  if ok and type(bytes) == "string" then back, off = SaveConvert.importSav(bytes, GAME, GAME) end
  check("and read again", type(back) == "table", off)
  for k, mon in ipairs(type(back) == "table" and sent or {}) do
    local got = back.party[k]
    off = got and (got.species ~= mon.species and "another" or same(mon, got, KEYS)) or not got and "gone"
    check("kept in a .sav: " .. tostring(mon.species), not off, off)
    if mon.otName == "PCNYa" or mon.otName == "YOSHIRA" then check("with its trainer", got and (got.ot or got.otName) == mon.otName, got and got.ot) end
  end
end

print(("origin_test (%s): %d checks, %d failed"):format(GAME, n, bad))
if bad > 0 then os.exit(1) end
