-- Unova's 3D map (src/gen5/map3d.lua, map3d_land.lua) over the cart's own maps, and the game's Town Map taken over:
--   luajit mods/woob_os/tests/gen5_map_test.lua [black|white]
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen5_map_test: skipped (Black isn't imported)") return end
f0:close()
local cart = Cart.new(function(path)
  local f = io.open(GAME .. "/" .. Cart.fileFor(path), "rb")
  if not f then return nil end
  local d = f:read("*a")
  f:close()
  return d
end, GAME)
-- (pictures nobody looks at)
local pic = setmetatable({}, { __index = function(_, k)
  if k == "getDimensions" then return function() return 8, 8 end end
  if k == "getWidth" or k == "getHeight" then return function() return 8 end end
  return function() end
end })
local quiet = function() return pic end
love.graphics = love.graphics or setmetatable({}, { __index = function() return quiet end })
love.image = love.image or { newImageData = quiet }
love.math = love.math or { newTransform = quiet, random = math.random }
love.keyboard = love.keyboard or { isDown = function() return false end }
love.mouse = love.mouse or { isDown = function() return false end, getPosition = function() return 0, 0 end }

local n, bad = 0, 0
local function check(what, ok, more)
  n = n + 1
  if not ok then bad = bad + 1 print("FAIL " .. what .. (more ~= nil and "  (" .. tostring(more) .. ")" or "")) end
end
math.randomseed(7)
local function load(path) return assert(loadfile(ROOT .. path))() end

local Profile = require("src.core.game5.Profile")
local clock = 100
local stack = { states = {} }
function stack:push(s) self.states[#self.states + 1] = s end
function stack:pop() return table.remove(self.states) end
-- (the engine's game, as far as its scripts use it: its event a coroutine, each pause answered here)
local Game = {}
Game.__index = Game
local spoken, asked, opened = {}, nil, 0
function Game:resume(...)
  local ok, err = coroutine.resume(self.script, ...)
  if not ok then error(debug.traceback(self.script, err), 0) end
  if coroutine.status(self.script) == "dead" then
    self.script = nil
    self:scene("field")
    local after = self.afterEvent
    self.afterEvent = nil
    if after then after() end
  end
end
function Game:event(fn, ...)
  assert(not self.script, "Overlapping")
  local args = { ... }
  self.script = coroutine.create(function() fn(self, unpack(args)) end)
  self:resume()
end
function Game:scene(name) self.background, self.mode, self.since = name, name, self.time end
function Game:say(text) spoken[#spoken + 1] = text self.mode = "dialogue" coroutine.yield() end
function Game:ask(text) spoken[#spoken + 1] = text self.mode = "confirm" return coroutine.yield() end
function Game:printAll() end
function Game:notice() end
function Game:music() end
function Game:closeMenu() self.mode = "field" end
function Game:quickSaveAllowed() return self.mode == "field" and not self.script end
function Game:menuAction() self:event(function() opened = opened + 1 end) end
local game = setmetatable({ cart = cart, version = GAME, time = 0, season = 1, host = {}, input = {}, stack = stack,
  text = require("src.core.game5.Text").new(cart), field = require("src.core.game5.Field").new(cart),
  battle = require("src.core.game5.Battle").new(cart),
  audio = setmetatable({}, { __index = function() return function() end end }) }, Game)
game.battle.data.game = game
local begun = 0
game.menu = { begin = function() begun = begun + 1 end }
game.background, game.mode = "field", "field"
local p = Profile.new(GAME)
game.player, p.name, p.stage, p.starter = p, "Hilbert", 6, 495
p.map, p.x, p.y, p.dir = "zone:1", 5, 12, "up"
require("src.core.game5.Services").care(p)
local H = load("src/gen5/host.lua")({ game = game }, { base = load("src/ds/host.lua"), require = require, log = { warn = function(_, ...) print("warn", string.format(...)) end } })
local T = load("src/i18n.lua")({ read = function(path) local f = io.open(ROOT .. path, "rb") if not f then return nil end
  local d = f:read("*a") f:close() return d end, list = function() return { "en.lua" } end, log = function() end })
T.set("en")
local function over(name) return load("src/gen5/" .. name .. ".lua")(load("src/gen4/" .. name .. ".lua")) end
local Gd = over("data")(H)

local logged = {}
local function log(...) logged[#logged + 1] = string.format(...) end
local Wilds, wild = load("src/map3d/wilds.lua"), nil
local Land = load("src/gen5/map3d_land.lua")(H, Gd, { wilds = Wilds, log = log, clock = function() return 12, 0 end })
do
  local region = Land.region
  Land.region = function(cells, o) wild = o.wild return region(cells, o) end
end
local M = load("src/gen5/map3d.lua")(H, Gd, { log = log, land = Land })
p.season = 1

check("to scale", M.toScale())
check("Unova, alone", #M.regions() == 1 and M.regions()[1].id == "unova" and T("map.region.unova") == "Unova")
M.prepare("unova")
check("built in steps", M.building("unova") and not M.ready("unova"))
local steps, last = 0, 0
while M.building() and steps < 100000 do
  M.step(0.002, "unova")
  local s = M.progress("unova")
  if s < last then check("the bar never goes back", false, s) end
  steps, last = steps + 1, s
end
local R = M.region("unova")
check("built", R ~= nil and M.ready("unova") and M.progress("unova") == 1, M.failed("unova"))
if not R then print("gen5_map_test: FAILURES") os.exit(1) end
check("the land is the cart's own, the view's turn held", R.native ~= nil and R.world.native and R.turn < math.pi / 2)

local by, ids, towns, gyms, centers = {}, {}, 0, 0, 0
for _, q in ipairs(R.places) do
  by[q.sym] = q
  if ids[q.id] then check("one place an id", false, q.id) end
  ids[q.id] = true
  if not (q.x >= 0 and q.x <= R.w and q.z >= 0 and q.z <= R.h and #q.cells > 0 and q.name ~= "") then check("a place on the land", false, ("%s %q %s %s of %s %s, %d cells"):format(q.id, q.name, q.x, q.z, R.w, R.h, #q.cells)) end
  if q.kind == "town" then towns = towns + 1 if q.center then centers = centers + 1 end end
  if q.badge then gyms = gyms + 1 end
end
check("the Town Map's places, all of them", #R.places == 61, #R.places)
check("eight Gyms", gyms == 8, gyms)
check("towns with their Centers", towns >= 14 and centers >= 13, towns .. " " .. centers)
local striaton, castelia, dreamyard = by[6], by[28], by[152]
check("Striaton on its own squares", striaton.kind == "town" and #striaton.cells >= 2 and striaton.badge == 1 and striaton.x > 46 and striaton.x < 52, striaton.x)
check("Castelia in the gap south of Route 4", castelia.x > 23 and castelia.x < 30 and castelia.z > by[326].z, castelia.z)
check("a landmark by its door, not in a corner", dreamyard.kind == "landmark" and math.abs(dreamyard.x - striaton.x) < 6 and math.abs(dreamyard.z - striaton.z) < 6, dreamyard.x .. " " .. dreamyard.z)
check("the caves beside their routes", math.abs(by[333].z - by[331].z) < 8 and math.abs(by[338].x - by[337].x) < 8)
check("heights never under the sea", M.heightAt(R, 0.5, 0.5) >= 0 and M.heightAt(R, striaton.x, striaton.z) >= 0)
do
  local high = 0
  for x = 1, 57 do for z = 1, 53 do high = math.max(high, M.heightAt(R, x, z)) end end
  check("and hills", high > 0.2 and high < 4, high)
end

-- the blocks: every place's, none of the fillers, the land made between
do
  local C, filler, bridges, bad5 = R.native.cells, 0, {}, 0
  for _, c in ipairs(C) do
    if not c.scale and (c.index == 104 or c.index == 106 or c.index == 204) then filler = filler + 1 end
    if c.scale then bridges[c.zone] = (bridges[c.zone] or 0) + 1 end
    if not (c.index and c.zone and c.x and c.z) then bad5 = bad5 + 1 end
  end
  check("each with a zone to wear", bad5 == 0, bad5)
  check("none of the blocks of nothing but trees or sea", filler == 0, filler)
  check("what the land between is made of", wild and wild.grass and wild.sand and wild.rock and #wild.woods == 2 and #wild.pads == 2)
  -- (made here with flat edges: the land's drawing reads them from its meshes)
  local t0 = os.clock()
  local W = Wilds.make({ cols = wild.cols, rows = wild.rows, seed = wild.seed, sea = 0, square = wild.square, sort = wild.sort, pads = wild.pads,
    edge = function() return 0.02, false end })
  check("made in good time", os.clock() - t0 < 6, os.clock() - t0)
  local real, land, all = 0, 0, 0
  for cz = 0, 26 do for cx = 0, 28 do
    if wild.square(cx, cz) == "real" then real = real + 1 if not wild.cell(cx, cz) then check("a place with its block", false, cx .. "," .. cz) end
    elseif W.solid(cx * 2 + 1, cz * 2 + 1) then land = land + 1 end
    all = all + 1
  end end
  check("places, land between and sea", real > 120 and land > 120 and all - real - land > 150, real .. " " .. land)
  check("woods, not a carpet of them", W.trees.n > 6000 and W.trees.n < 26000, W.trees.n)
  check("water under the bridges", not W.solid(33, 27) and not W.solid(17, 27) and not W.solid(33, 39))
  check("a wide land west of Nimbasa's strait", W.solid(20, 17) or W.solid(22, 20))
  check("the bridges, Castelia, the League, Black City or White Forest", bridges[28] == 4 and bridges[253] == 8 and bridges[254] == 6 and bridges[255] == 6
    and bridges[263] == 12 and bridges[249] == 3 and bridges[136] == 1 and (bridges[GAME == "white" and 424 or 0] or 0) == 4, tostring(bridges[253]))
end

-- ------- what the save says
p.flags, p.badges = {}, {}
p.map, p.x, p.y = "town", 782, 750
local id, x, z = M.player(p)
check("on their own square", id == "unova" and math.abs(x - 782.5 / 16) < 1e-6 and math.abs(z - 750.5 / 16) < 1e-6)
p.map, p.x, p.y = "home", 4, 4
id, x, z = M.player(p)
check("indoors: at the door they came in by", id == "unova" and math.abs(x - by[389].x) < 2 and math.abs(z - by[389].z) < 2, tostring(x) .. " " .. tostring(z))
p.map, p.x, p.y = "zone:28", 3, 1
id, x, z = M.player(p)
check("in Castelia: Castelia", id == "unova" and x == castelia.x and z == castelia.z)
p.map, p.x, p.y = "town", 782, 750
M.live(R, p)
check("nowhere visited, nowhere to fly", not striaton.visited and not M.canFlyTo(striaton))
check("Liberty Garden a secret without its pass", by[235].shown == false and striaton.shown == true)
for i = 2480, 2495 do p.flags[i] = true end
p.badges[1] = true
M.live(R, p)
check("visited, and flown to", striaton.visited and M.canFlyTo(striaton) and M.pickArgs(R, striaton) == 6)
check("not onto a route", not M.canFlyTo(by[317]))
check("the Badge there is theirs", striaton.badgeOwned and not by[16].badgeOwned)

local Srv = require("src.core.game5.Services")
local user = Srv.user
Srv.user = function() return nil end
check("no one knows Fly", select(2, M.flyCheck(p)) == "mon")
local flier = { id = 519 }
Srv.user = function(_, m) return m == 19 and flier or nil end
check("one that does", M.flyCheck(p) == flier)
p.map = "home" check("not from indoors", select(2, M.flyCheck(p)) == "indoors") p.map = "town"
-- (the app's Fly: the game's own, in an event, under its cover)
do
  local Sc, fly = require("src.core.game5.Scenes"), Srv.fly
  local cover, reveal, went, order = Sc.cover, Sc.reveal, nil, {}
  Sc.cover = function() order[#order + 1] = "cover" end
  Sc.reveal = function() order[#order + 1] = "reveal" end
  Srv.fly = function(_, zone) order[#order + 1] = "fly" went = zone return true end
  game.mode, game.script = "field", nil
  check("flown", M.flyTo(striaton) and went == 6 and table.concat(order, " ") == "cover fly reveal", table.concat(order, " "))
  Sc.cover, Sc.reveal, Srv.fly, game.script = cover, reveal, fly, nil
end
Srv.user = user

-- another season: built again
p.season = 4 M.prepare("unova") check("winter: made again", M.building() and not M.ready()) local W = M.region("unova") check("in winter's pictures", W and W.season == 4) p.season = 1

-- ------- without a canvas to draw on it says so rather than drawing nothing
check("no graphics: no 3D, and no crash", W.native.prepare({}, 0.01) == false and not W.native.good() and pcall(W.native.release))

-- ------- the game's own map
do
  local Town = require("src.core.game5.menu.TownMap")
  local theirs, asked, opens, on, shown = 0, nil, true, true, 0
  rawset(Town, "__woobOs_open", nil)
  Town.open = function(_, mode) theirs = theirs + 1 return "theirs " .. tostring(mode) end
  local Mn = load("src/gen5/menus.lua")(H, Gd, { os = { install = function() end, cancel = function() end, fade = function() end }, T = T, log = log, now = os.clock,
    on = function() return false end, map = function() return on end,
    Sh = { MAP_ID = "m", openMapScreen = function(o) asked = o if opens then shown = shown + 1 end return opens end } })
  Mn.install()
  local got
  local function ask(mode) got, asked, game.script, game.mode = "none", nil, nil, "field" game:event(function(g) got = Town.open(g, mode) end) end
  ask("fly") check("Fly's map is ours", asked and asked.mode == "fly" and got == "none")
  asked.onPick(nil, striaton) for _ = 1, 3 do Mn.tick() end
  check("and answers with the place, as the game's does", type(got) == "table" and got.zone == 6 and theirs == 0, got)
  ask() check("the Bag's is one to look at", asked.mode == "town") asked.onClose() for _ = 1, 3 do Mn.tick() end check("put away: nothing chosen", got == nil)
  ask("fly") asked.classic() for _ = 1, 3 do Mn.tick() end check("START: the game's own", got == "theirs fly" and theirs == 1, got)
  opens = false ask("fly") check("ours can't open: the game's", got == "theirs fly" and theirs == 2, got)
  opens, on = true, false ask("fly") check("Desktop off: the game's", theirs == 3 and shown == 3, shown)
end
check("nothing went wrong", #logged == 0, logged[1])
print(bad == 0 and ("gen5_map_test: %d checks passed"):format(n) or ("gen5_map_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
