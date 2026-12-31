-- HeartGold / SoulSilver's 3D map (src/gen4/map3d.lua, map3d_land.lua) over the real cart, and the host's hold on the
-- game's own map. Needs HeartGold imported (skipped without it).
--   luajit mods/woob_os/tests/gen4_map_test.lua [heartgold|soulsilver]  (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_map_test: skipped (HeartGold isn't imported)") return end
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
local function load(path) return assert(loadfile(ROOT .. path))() end

local p = require("tests.gen4.support.goldenrod_save")(0, 155)
require("src.core.game4.SaveCheck").prepare(cart, p)
p.badgeSet = {}
for i = 0, 40 do p.flags[tostring(0x9B0 + i)] = nil end
local game = { cart = cart, version = GAME, player = p, time = 0, effect = function() end }
game.world = require("src.core.game4.World").new(cart)
local refused = {}
local H = { gen = 4, family = "hgss", game = function() return game end, session = function() return game.player end }
function H.engine(name)
  -- (the loader gives a mod this generation's modules only)
  local other = tonumber(name:match("gen(%d)") or name:match("game(%d)"))
  if other and other ~= 4 then refused[name] = true return nil end
  local ok, m = pcall(require, name)
  return ok and type(m) == "table" and m or nil
end
local logged = {}
local function log(...) logged[#logged + 1] = string.format(...) end
local Gd = load("src/gen4/data.lua")(H, {})
local Wilds, wild = load("src/map3d/wilds.lua"), nil
local Land = load("src/gen4/map3d_land.lua")(H, Gd, { wilds = Wilds, log = log, clock = function() return 12, 0 end })
do
  local region = Land.region
  Land.region = function(cells, w) wild = w return region(cells, w) end
end
local M = load("src/gen4/map3d.lua")(H, Gd, { log = log, land = Land, place = function(id) return "map " .. id end })

-- ------- the regions
check("to scale", M.toScale())
check("Johto and Kanto", #M.regions() == 2 and M.regions()[1].id == "johto" and M.regions()[2].id == "kanto")
local R = {}
for _, id in ipairs({ "johto", "kanto" }) do
  M.prepare(id)
  check(id .. " builds in steps", M.building(id) and not M.ready(id))
  local steps, last = 0, 0
  while M.building(id) and steps < 100000 do
    M.step(0.002, id)
    local s = M.progress(id)
    if s < last then check(id .. "'s bar never goes back", false, s) end
    steps, last = steps + 1, s
  end
  R[id] = M.region(id)
  check(id .. " is built", R[id] ~= nil and M.ready(id) and M.progress(id) == 1, M.failed(id))
end
check("nothing went wrong", #logged == 0, logged[1])
local J, K = R.johto, R.kanto
if not (J and K) then print("gen4_map_test: no regions") os.exit(1) end
check("the land is the cart's own", J.native ~= nil and K.native ~= nil and J.world.native)
check("the view's turn is held", J.turn > 0 and J.turn < math.pi / 2)

local function has(region, map)
  for _, q in ipairs(region.places) do if q.maps[map] then return q end end
end
local ids = {}
for _, region in pairs(R) do
  local towns, gyms, centers = 0, 0, 0
  for _, q in ipairs(region.places) do
    ids[q.id] = (ids[q.id] or 0) + 1
    if not (q.x and q.z and q.x >= region.x0 and q.x <= region.x0 + region.w and q.z >= 0 and q.z <= region.h) then
      check("a place on its region", false, q.id)
    end
    if q.kind == "town" then towns = towns + 1 end
    if q.badge then gyms = gyms + 1 end
    if q.center then centers = centers + 1 end
  end
  check(region.id .. "'s eight Gyms", gyms == 8, gyms)
  check(region.id .. "'s towns", towns >= 10, towns)
end
for id, count in pairs(ids) do if count > 1 then check("one place an id", false, id) end end
local violet, goldenrod, pallet = has(J, 73), has(J, 76), has(K, 49)
check("Violet City", violet and violet.kind == "town" and violet.badge == 0, violet and violet.badge)
check("Goldenrod City", goldenrod and goldenrod.badge == 2, goldenrod and goldenrod.badge)
check("heights are never under the sea", M.heightAt(J, 0.5, 0.5) >= 0 and M.heightAt(J, violet.x, violet.z) >= 0)

-- (the land whole: no town under the sea, none of the blocks of nothing but trees, rock or sea; the land made between)
do
  local C = J.native.cells
  local sea, filler = J.native.sea or 99, 0
  for _, c in ipairs(C) do if c.map == 0 then filler = filler + 1 end end
  check("the sea at its own height", sea <= 1, sea)
  check("none of the fillers drawn", filler == 0 and #C > 90, filler)
  check("what the land between is made of", wild and wild.wood and wild.rock and wild.water and #wild.look > 100 and wild.c0 ~= nil)
  local W = Wilds.make({ cols = wild.cols, rows = wild.rows, seed = wild.seed, sea = 8 / 256, square = wild.square, rise = wild.rise,
    edge = function(cx, cz) return wild.cell(cx, cz).altitude * 8 / 256, false end })
  local rocky, wide, high = 0, 0, 0
  for cz = 0, 16 do for cx = 0, 46 do
    local h, r = wild.rise(cx, cz)
    if h and W.solid(cx * 2 + 1, cz * 2 + 1) then wide = wide + 1 if r == 1 then rocky, high = rocky + 1, math.max(high, W.heightAt(cx * 2 + 1, cz * 2 + 1)) end end
  end end
  check("land where the game has woods and rock", wide > 150 and rocky > 60, wide .. " " .. rocky)
  check("mountains", high > 0.8, high)
  check("woods, not a carpet of them", W.trees.n > 5000 and W.trees.n < 30000, W.trees.n)
end

-- ------- what the save says
p.map, p.x, p.z = 76, 352, 369
check("standing in Johto", M.regionHere(p) == "johto")
local id, x, z = M.player(p)
check("on their own square", id == "johto" and math.abs(x - 352.5 / 16) < 1e-6 and math.abs(z - 369.5 / 16) < 1e-6)
p.mapUnlock = 0 M.live(J, p)
check("nowhere visited, nowhere to fly", not violet.visited and not M.canFlyTo(violet))
check("Kanto not offered yet", M.available(p, "johto") and not M.available(p, "kanto"))
p.mapUnlock = 2
check("offered once it's open", M.available(p, "kanto"))
for i = 0, 40 do p.flags[tostring(0x9B0 + i)] = true end
M.live(J, p) M.live(K, p)
check("visited, and flown to", violet.visited and M.canFlyTo(violet) and M.pickArgs(J, violet) == 73, violet.spawn)
check("Kanto isn't, from Johto", pallet == nil or not M.canFlyTo(pallet))
p.badgeSet["0"] = true M.live(J, p)
check("the Badge there is theirs", violet.badgeOwned and not goldenrod.badgeOwned)

local mine = p.party[1].moves
p.party[1].moves = { 33 }
for i = 2, #p.party do p.party[i].moves = { 33 } end
check("no one knows Fly", select(2, M.flyCheck(p)) == "mon")
p.party[1].moves = { 19 }
check("no Badge for it", select(2, M.flyCheck(p)) == "badge")
p.party[1].moves = mine
check("the weather's a list", type(M.weather(J, p)) == "table")

-- ------- the land's own pictures: without a canvas to draw on, it says so rather than drawing nothing
check("no graphics: no 3D, and no crash", J.native.prepare({}, 0.01) == false and not J.native.good())
check("let go", pcall(J.native.release))

-- ------- the game's own map
do
  local orig = {}
  local FlyMap = { new = function(g, done, wall) return { game = true, wall = wall } end }
  orig.new = FlyMap.new
  local MODULES = { ["src.core.game4.FlyMap"] = FlyMap, ["src.core.game4.field.Events"] = { begin = function() end } }
  local on, asked = true, nil
  local G = { version = GAME, player = p, stack = { states = {} }, events = {} }
  local make = load("src/gen4/host.lua")
  local host = make({ game = G }, { base = load("src/ds/host.lua"), enabled = function() return on end,
    require = function(name) return MODULES[name] or {} end })
  local opens = true
  host.ready({ hostOpen = function() return false end, openMapScreen = function(o) asked = o return opens end })
  check("the map wrapped", FlyMap.new ~= orig.new and FlyMap.__woobOs ~= nil)
  local got, times = nil, 0
  local function done(map) got, times = map or "nil", times + 1 end
  local s = FlyMap.new(G, done, false)
  check("Fly opens ours", s and s.woobOsMap and asked and asked.mode == "fly")
  if asked then
    asked.onPick(nil, { spawn = 73 }) asked.onClose()
    check("and answers once, with the town", got == 73 and times == 1, tostring(got) .. " x" .. times)
    FlyMap.new(G, done, true)
    check("the wall's", asked.mode == "town")
    asked.onClose()
    check("closed: nothing chosen", got == "nil" and times == 2)
    FlyMap.new(G, done, true)
    asked.classic() asked.onClose()
    check("START: the game's own", G.menu and G.menu.game and G.menu.wall and G.fieldPanel)
  end
  opens = false
  check("ours can't open: the game's", FlyMap.new(G, done, true).game)
  opens, on = true, false
  check("Desktop off: the game's", FlyMap.new(G, done, true).game)
  local wrapped = FlyMap.new
  host.ready({ hostOpen = function() return false end, openMapScreen = function() return true end })
  check("wrapped once", FlyMap.new == wrapped)
end
check("only this generation's modules asked for", next(refused) == nil, next(refused))
print(("%d/%d checks passed  (woob_os gen4 map)%s"):format(n - bad, n, bad > 0 and "  FAILURES" or ""))
if bad > 0 then os.exit(1) end
