-- The engine's mod API 3 on every generation (src/api3.lua): the real loader and its converted records reach the
-- journal, the swarm and the battle's hit numbers in the shape each game's models keep.
--   luajit mods/woob_os/tests/api3_test.lua [emerald|firered|red|crystal|...]      (from the gen1recomp root)
package.path = "./?.lua;./?/init.lua;" .. package.path

local T = require("tests.modkit")
local GAME = arg[1] or "emerald"
local GV = require("src.core.GameVersion")
local GEN = GV.generation(GAME)
local f = io.open(GAME .. "/rom-cache.complete", "rb") or io.open(GAME .. "/data/generated/pokemon.lua", "rb")
if not f then print("api3_test: skipped (" .. GAME .. " isn't imported)") return end
f:close()

local clock = 100
local function noop() end
local fonts = {}
local function newFont(px, size)
  if type(px) ~= "number" then px = size or 12 end
  fonts[px] = fonts[px] or { getWidth = function(_, s) return #tostring(s) * px * 0.55 end, getHeight = function() return px * 1.2 end,
    getWrap = function(_, s) return 0, { s } end, setFallbacks = noop }
  return fonts[px]
end
love = require("tests.love_stub")
love.graphics = setmetatable({ newFont = newFont, getFont = function() return newFont(12) end,
  newMesh = function() error("no meshes headless") end, newCanvas = function() error("no canvases headless") end },
  { __index = function() return noop end })
love.timer = { getTime = function() return clock end }

GV.set(GAME)
local data = {}
if GEN == 3 then
  local CacheBlob = require("src.import.CacheBlob")
  require("src.core.game3.dataset").cache = function()
    local function open(rel) return io.open(GAME .. "/" .. rel, "rb") end
    return { read = function(_, rel) local h = open(rel) if not h then return nil end
        local d = h:read("*a") h:close() return CacheBlob.decode(rel, d) end,
      exists = function(_, rel) local h = open(rel) if h then h:close() end return h ~= nil end }
  end
  -- (the tables API 3 names things from, as the game lends them)
  local P = require("src.core.game3.pokemon")
  P.name(1)
  data.gen3Pokemon = P
else
  for _, k in ipairs({ "pokemon", "items", "moves" }) do
    local g = loadfile(GAME .. "/data/generated/" .. k .. ".lua")
    data[k] = g and g() or nil
  end
end

-- (on whatever the player's mod profile says, read so in memory only)
local function testFs()
  local FsIo = require("tests.fs_io")
  local inner = FsIo.new(".")
  local fs = { root = inner.root }
  local SS = require("src.core.SaveSerializer")
  local function patched(body)
    if type(body) ~= "string" then return body end
    local t = SS.decode(body)
    if type(t) ~= "table" then return body end
    t.mods = type(t.mods) == "table" and t.mods or {}
    t.mods.woob_os = true
    t.modsByVersion = type(t.modsByVersion) == "table" and t.modsByVersion or {}
    t.modsByVersion[GAME] = type(t.modsByVersion[GAME]) == "table" and t.modsByVersion[GAME] or {}
    for _, b in pairs(t.modsByVersion) do if type(b) == "table" then b.woob_os = true end end
    return SS.encode(t)
  end
  function fs.read(path)
    if path == "options.lua" then return patched(inner.read(path)) end
    return inner.read(path)
  end
  function fs.write() return true end
  function fs.load(path)
    if path == "options.lua" then
      local body = fs.read(path)
      if not body then return nil, "no options.lua" end
      return (loadstring or load)(body, "@options.lua")
    end
    return inner.load(path)
  end
  function fs.getInfo(path)
    if path == "mods" then return { type = "directory" } end
    return inner.getInfo(path)
  end
  function fs.getDirectoryItems(path)
    if path == "mods" then return { "woob_os" } end
    return inner.getDirectoryItems(path)
  end
  return fs
end
local run = T.sdk.loadMods({ "mods/woob_os" }, { data = data, generation = GEN, fs = testFs() })
T.eq(#run.errors, 0, "loads clean (" .. tostring(run.errors[1]) .. ")")
local L = run.loader
local game = { data = data }
L._game = function() return game end
local X = L.exports.woob_os._test
T.check(X ~= nil, "it's in")
local env = X.env
local J, Sw = X.journal or env.journal, X.swarm or env.swarm
T.check(J ~= nil and Sw ~= nil, "the journal and the swarm")

local before = #run.errors
local heard = {}
local on = J.on
J.on = function(name, ev) heard[name] = ev return on(name, ev) end

-- ------- one Pokemon, as each game keeps it
local own, sp, kind
if GEN == 3 then
  sp = 277 -- (Treecko's number in the GBA's own order)
  own = { species = sp, level = 7, hp = 20, maxHp = 20, personality = 0x12345678, otId = 0x1111, moves = { 1, 45 }, pp = { 35, 40 } }
  kind = "TREECKO"
else
  sp = "PIKACHU"
  own = { species = sp, level = 7, hp = 20, maxHp = 20, dvs = { attack = 1, defense = 2, speed = 3, special = 4 },
          moves = { { id = "THUNDERSHOCK", pp = 30 } }, stats = { hp = 20, attack = 10, defense = 10, speed = 10, special = 10 } }
  kind = "PIKACHU"
end

local n0 = J.count("caught")
L.events:emit("pokemon.caught", { mon = own, species = kind, speciesId = GEN == 3 and sp or nil, isNew = true, battle = {} })
T.eq(J.count("caught"), n0 + 1, "a catch counted once")
T.check(type(heard["pokemon.caught"].mon.native) == "table", "it came as API 3's record")
T.eq(J.catch() and J.catch().sp, sp, "kept by the game's own species")
T.check(J.catch() and not J.catch().shiny, "and not shiny for want of its own fields")

L.events:emit("egg.hatched", { mon = own, species = kind })
T.eq(J.log()[1].k .. tostring(J.log()[1].sp), "hatch" .. tostring(sp), "a hatch, its species")

-- ------- a trainer battle: the last hit, the knockout, whose side
clock = clock + 10
local foe = GEN == 3 and { species = 19, level = 5, hp = 0, maxHp = 18, personality = 5, otId = 1 }
  or { species = "RATTATA", level = 5, hp = 0, maxHp = 18, dvs = { attack = 1, defense = 1, speed = 1, special = 1 }, moves = {} }
local battle = { turn = 2, sides = { {}, {} } }
local me, them
if GEN == 2 then
  me, them = own, foe
elseif GEN == 1 then
  me, them = { mon = own, isPlayer = true, species = own.species }, { mon = foe, isPlayer = false, species = foe.species }
else
  me, them = { mon = own, side = "player", id = 0 }, { mon = foe, side = "enemy", id = 1 }
end
battle.player, battle.enemy = me, them
L.events:emit("battle.started", { battle = battle, kind = "trainer", trainerId = GEN == 3 and 5 or "OPP_YOUNGSTER1" })
L.events:emit("battle.damage_dealt", { battle = battle, user = me, target = them, damage = 18, crit = true, typeMult = 20,
  move = GEN == 3 and { id = "POUND", num = 1, type = 0 } or { id = "THUNDERSHOCK", type = "ELECTRIC" }, moveId = GEN == 3 and "POUND" or "THUNDERSHOCK", moveNum = 1,
  side = GEN >= 2 and "enemy" or nil, targetId = GEN == 3 and 1 or nil })
L.events:emit("battle.fainted", { battle = battle, battler = them, side = battle.sides[2], sideName = GEN == 3 and "enemy" or nil,
  battlerId = GEN == 3 and 1 or nil })
clock = clock + 10
L.events:emit("battle.ended", { battle = battle, result = "win" })
local w = J.wins()[1]
T.check(w ~= nil, "a win told")
T.check(w and w.me == 1 and w.them == 0, "the knockout is ours (" .. tostring(w and w.me) .. " / " .. tostring(w and w.them) .. ")")
T.eq(w and w.fin and w.fin.by, sp, "by our Pokemon")
T.check(w and w.fin and w.fin.crit and w.fin.sup, "a critical hit, super effective")
T.eq(w and w.mine[1], sp, "our team by the game's own species")
T.eq(w and w.theirs[1], foe.species, "and theirs")

-- ------- the swarm: its species met in the wild, through the hook and back
local met = GEN == 3 and 280 or "MAREEP"
if GEN == 1 then met = "ABRA" end
Sw.encounter = function() return { species = met, level = 9 } end
local got = L.hooks:call("encounter.species", function(e) return e end,
  GEN == 3 and { species = "RATTATA", speciesId = 19, level = 3 } or { species = "RATTATA", level = 3 }, { mapId = "X", terrain = "land" })
T.check(type(got) == "table" and got.species == met and got.level == 9, "the swarm's species as the game reads it (" .. tostring(got and got.species) .. ")")
Sw.encounter = function(e) return e end
local plain = { species = GEN == 3 and "RATTATA" or "RATTATA", level = 3 }
got = L.hooks:call("encounter.species", function(e) return e end, plain, { mapId = "X", terrain = "land" })
T.check(got == plain and got.species == "RATTATA", "any other encounter as it was")

-- (every species of the cart goes there and back)
if GEN == 3 then
  local P, bad = require("src.core.game3.pokemon"), {}
  for i = 1, 411 do
    local id = P.keyName(i)
    if id and not id:find("%?") then
      Sw.encounter = function() return { species = i, level = 5 } end
      local r = L.hooks:call("encounter.species", function(e) return e end, { species = "RATTATA", level = 3 }, { mapId = "X" })
      if not (r and r.species == i) then bad[#bad + 1] = i end
    end
  end
  T.eq(#bad, 0, "every species there and back (" .. tostring(bad[1]) .. ")")
end

-- ------- what other mods find here is the same on every game
do
  local ex = L.exports.woob_os
  T.check(type(ex.apps) == "table" and type(ex.apps.register) == "function" and type(ex.apps.list) == "function", "exports.apps")
  T.check(type(ex.boxes) == "table" and type(ex.boxes.pick) == "function" and ex.boxes.isOpen() == false, "exports.boxes")
  T.check(ex.apps.register({ id = "api3app", label = "Theirs", glyph = "pokeball", color = { 10, 20, 30 }, open = function() end }) == true,
    "an app of another mod's")
end

-- ------- what goes on the engine's own bus, and why
local A = assert(loadfile("mods/woob_os/src/api3.lua"))()({ hooks = nil }, function() return nil end)
for name, why in pairs(A.DIRECT) do
  T.check(#why > 5 and require("src.mods.UnifiedCallbacks").catalog().hooks[name] ~= nil, name .. ": a real hook, with a reason")
end
T.check(A.supports("hooks", "render.hud") == false, "an engine without mod:supports says no")
T.eq(#run.errors, before, "no errors on the way (" .. tostring(run.errors[before + 1]) .. ")")
T.finish("api3 " .. GAME)
