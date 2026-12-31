-- The GPS on HeartGold / SoulSilver (src/gps/read4.lua, src/gen4/gps.lua) with the cart's own land: every step of the walk
-- against the engine's World:step, every warp against World:warp, routes across Johto and Kanto with the story's gates, the
-- map window's side (a town's spot, the line) and the field's arrow.
--   luajit mods/woob_os/tests/gen4_gps_test.lua [heartgold|soulsilver]  (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_gps_test: skipped (HeartGold isn't imported)") return end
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

local p = require("tests.gen4.support.goldenrod_save")(0, 155)
require("src.core.game4.SaveCheck").prepare(cart, p)
local clock = 100
local stack = { states = {} }
function stack:push(s) self.states[#self.states + 1] = s end
function stack:pop() return table.remove(self.states) end
local sounds = {}
local game = { cart = cart, version = GAME, player = p, dialogue = require("src.core.game4.Dialogue").new(cart), time = 0,
               stack = stack, input = {}, effect = function() end,
               audio = { effect = function(_, id) sounds[#sounds + 1] = id end, cry = function() end, play = function() end } }
require('src.core.Input').state = {}
local tree = { x = 0, z = 0, sprite = 0, id = 1 }
game.world = { tile = function() return 0 end, level = function() return true end, objects = function()
  local d = ({ up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } })[p.dir]
  tree.x, tree.z = p.x + d[1], p.z + d[2]
  return { tree }
end }
local began
game.events = { begin = function(_, id, _, vars) began = { id, vars } end }
local H = load("src/gen4/host.lua")({ game = game }, { base = load("src/ds/host.lua"), require = require, log = { warn = function(_, ...) print("warn", string.format(...)) end } })
local T = load("src/i18n.lua")({ read = function(path) local f = io.open(ROOT .. path, "rb") if not f then return nil end
  local d = f:read("*a") f:close() return d end, list = function() return { "en.lua" } end, log = function() end })
T.set("en")
local Gd = load("src/gen4/data.lua")(H)
if type(Gd) ~= "table" then error("no data") end

local logged = {}
local reader = load("src/gps/read4.lua")
local Map = load("src/gen4/map3d.lua")(H, Gd, { log = function() end })
local settings, told, store = true, {}, {}
local Names = require("src.mods.gen4.MapNames")
local K = setmetatable({ X = function(x) return x end, Y = function(y) return y end }, { __index = function() return function() end end })
local save = { get = function(_, k) return store[k] end, set = function(_, k, v) store[k] = v end }
local Gps = load("src/gen4/gps.lua")(H, Gd, { graph = load("src/gps/graph.lua"), route = load("src/gps/route.lua"),
  arrow = load("src/gps/arrow.lua"), reader = reader, K = K, save = save, version = "t", engine = "t",
  gameId = function() return GAME end, on = function() return settings end,
  center = function(map) return (Names[map] or ""):find("POKECENTER_1F$") ~= nil end,
  notify = function(kind, d) told[#told + 1] = kind .. ":" .. tostring(d.name) end,
  log = function(...) logged[#logged + 1] = string.format(...) end })
local Gw, R, Rt = Gps.graph, Gps.graph.reader, Gps.route
check("built", Gw.buildNow() and #logged == 0, logged[1])
check("the outdoors in blocks, the rooms by map", Gw.mi.B12_7 ~= nil and Gw.mi.M299 ~= nil and #Gw.ids > 300, #Gw.ids)

-- ------- each step as the game takes it
local World = require("src.core.game4.World")
local W = World.new(cart)
W.allObjects, W.player = function() return {} end, {}
local WAY = { "up", "down", "left", "right" }
local steps, wrong, first = 0, 0, nil
local ways, off = 0, 0
for id, def in pairs(R.maps()) do
  local rec = Gw.tiles(id)
  -- (one map with floors of its own: the Gym with the lift; the Safari Zone's rocks have three floors)
  local own = def.map == 135 or def.map >= 343 and def.map <= 356
  for i = 0, rec.w * rec.h - 1 do
    local c = rec.cls[i]
    if not own and (i % 3 == 0 or rec.floors[i]) and (c == Gw.LAND or c == Gw.WATER) and not rec.obst[i] and not rec.warp[i] then
      local x = i % rec.w
      local y = (i - x) / rec.w
      local gx, gz = def.x0 + x, def.z0 + y
      local f, over = rec.floors[i], rec.over[i]
      for mode = 0, 2 do
        local surf = mode == 2
        local fits = surf and (c == Gw.WATER or over) or not surf and c == Gw.LAND and (mode == 0 or f)
        if over == 115 and mode == 0 or over == 34 and mode == 1 then fits = false end
        if fits then
          local at = f and (surf and (over == 34 and f[2] or f[1]) or f[mode + 1]) or W:height(def.map, gx, gz, -0x10000)
          for d = 1, 4 do
            local nx, ny = x + Gw.DX[d], y + Gw.DY[d]
            local jn = ny * rec.w + nx
            if nx >= 0 and ny >= 0 and nx < rec.w and ny < rec.h and not rec.obst[jn] and not rec.ice[jn] and not rec.warp[jn] then
              local s = W:step(def.map, gx, gz, WAY[d], true, nil, { y = at, travel = surf and "surf" or nil })
              local want, out
              if s and not s.warp then
                local u, ux, uy = R.unit(s.map, s.x, s.z)
                if u == id then want = uy * rec.w + ux else out = true end
              end
              if not out and not (s and s.warp) then
                steps = steps + 1
                local j = Gw.move(rec, i, surf and 16 or mode, d, false)
                if j ~= want then
                  wrong = wrong + 1
                  first = first or ("%s %d,%d %s"):format(id, x, y, WAY[d])
                end
              end
            end
          end
        end
      end
    end
  end
  for i, wi in pairs(rec.warp) do
    local x = i % rec.w
    local ok, g = pcall(W.warp, W, def.map, def.x0 + x, def.z0 + (i - x) / rec.w, {})
    local a, b, c = R.destOf(def.warps[wi])
    local ga, gb, gc
    if ok and g then ga, gb, gc = R.unit(g.map, g.x, g.z) end
    ways = ways + 1
    if a ~= ga or b ~= gb or c ~= gc then off = off + 1 end
  end
end
check("every step", steps > 500000 and wrong <= 40, wrong .. " of " .. steps .. ": " .. tostring(first))
check("every warp", ways > 1000 and off == 0, off .. " of " .. ways)

-- ------- routes, as the story opens them
local live = World.new(cart)
game.world = live
live:setPlayer(p)
local doors = {}
for _, def in pairs(R.maps()) do
  for _, w in ipairs(def.warps) do
    if def.cx and w.ax and ((Names[w.to] or ""):find("POKECENTER_1F$") or Names[w.to] == "POKEMON_LEAGUE_ENTRANCE" or w.to == 61) and not doors[w.map] then
      doors[w.map] = { w.map, def.x0 + w.ax, def.z0 + w.ay }
    end
  end
end
local NB, VIOLET, GOLDENROD, ECRUTEAK, MAHOGANY, BLACKTHORN, CIANWOOD, SAFFRON = 60, 73, 76, 78, 87, 89, 75, 59
local HMS = { CUT = { 15, 1 }, SMASH = { 249, 0 }, SURF = { 57, 3 }, PULL = { 250, 6 }, FALL = { 127, 7 }, STRONG = { 70, 2 } }
local function set(...)
  p.badgeSet, p.party = {}, { { species = 1, level = 5, moves = {} } }
  for _, k in ipairs({ ... }) do
    local h = HMS[k]
    if h then
      p.badgeSet[tostring(h[2])] = true
      p.party[#p.party].moves[#p.party[#p.party].moves + 1] = h[1]
      if #p.party[#p.party].moves == 4 then p.party[#p.party + 1] = { species = 1, level = 5, moves = {} } end
    end
  end
  Rt.refresh()
end
p.flags = p.flags or {}
local GATES = { "450", "609", "795", "517" }
local function gates(up) for _, f in ipairs(GATES) do p.flags[f] = not up end end
local function go(from, to)
  local a, b = doors[from], doors[to]
  p.map, p.x, p.z, p.y, p.travel = a[1], a[2], a[3], nil, nil
  Rt.refresh()
  local id, x, y = R.unit(b[1], b[2], b[3])
  local st = Rt.set({ map = id, x = x, y = y })
  local on, need = {}, {}
  for _, m in ipairs(st == "ok" and Rt.chain() or {}) do on[R.mapOf(m)] = true end
  for _, h in ipairs(Rt.HMS) do if Gw.band(Rt.needs, h.bit) ~= 0 then need[h.word] = true end end
  return st, on, need, next(need) == nil
end
gates(true)
set()
local st, on, need, free = go(NB, VIOLET)
check("to Violet City", st == "ok" and free and on[33] and on[67] and on[34] and on[35])
st, on, need = go(NB, GOLDENROD)
check("Sudowoodo in the way", st == "ok" and need["map.gate.sudowoodo"] == true)
gates(false)
Rt.refresh()
st, on, need, free = go(NB, GOLDENROD)
check("gone: a free way", st == "ok" and free and not on[74])
st, on, need, free = go(BLACKTHORN, NB)
check("down the ledges home", st == "ok" and free and on[47] and on[48])
st = go(77, CIANWOOD)
check("over the sea only with Surf", st == "surf", st)
set("SURF")
st, on = go(77, CIANWOOD)
check("with it", st == "ok" and on[95] and on[94] or st == "ok", st)
gates(true)
st, on, need = go(MAHOGANY, BLACKTHORN)
check("Team Rocket's man", need["map.gate.rockets"] == true)
gates(false)
set("CUT", "SMASH", "SURF", "PULL", "FALL", "STRONG")
st, on, need = go(NB, SAFFRON)
check("Kanto by the train or the gate", st == "ok" and (need["map.gate.train"] or need["map.gate.badges"]) == true)
st, on, need = go(NB, 58)
check("eight Badges for Victory Road", st == "ok" and need["map.gate.badges"] == true)
for b = 0, 7 do p.badgeSet[tostring(b)] = true end
st, on, need, free = go(NB, 58)
check("with them", st == "ok" and free)
local Inv = require("src.core.game4.Inventory")
check("an item's gate", Gps.can(p, "ITEM", { item = 480 }) == (Inv.count(p, 480) > 0) and Gps.can(p, "ITEM", { item = 535 }) == false)

-- ------- the map window's side
local region = Map.region("johto")
local town, route29
for _, q in ipairs(region.places) do
  if q.maps[VIOLET] then town = q end
  if q.maps[33] then route29 = q end
end
local id, x, y = Gps.env.spotAt(region, town.x, town.z)
local dv = doors[VIOLET]
local di, dx, dy = R.unit(dv[1], dv[2], dv[3])
check("a town: its Pokemon Center's door", id == di and x == dx and y == dy)
id, x, y = Gps.env.spotAt(region, route29.x, route29.z)
check("a spot on a road", R.mapOf(id) == 33, id)
local a = doors[NB]
p.map, p.x, p.z = a[1], a[2], a[3]
Rt.refresh()
check("set for the town", Gps.env.set({ map = di, x = dx, y = dy, sec = town.id, name = "Violet City", region = "johto" }) == "ok")
check("kept in the save", store.gps and store.gps.dest.map == di)
local L = Gps.env.line(region)
check("a line", L ~= nil and L.n > 10 and math.abs(L.x[1] - (a[2] + 0.5) / 16) < 0.01 and math.abs(L.z[1] - (a[3] + 0.5) / 16) < 0.01)
local far = 0
for i = 2, L.n do if not L.gap[i] then far = math.max(far, math.abs(L.x[i] - L.x[i - 1]) + math.abs(L.z[i] - L.z[i - 1])) end end
check("without a jump", far <= 2.1, far)
check("the arrow's exit", Rt.target.on and Rt.target.map == (R.unit(a[1], a[2], a[3])))
Gps.step(true)
p.map, p.x, p.z = VIOLET, dv[2] + 6, dv[3]
if not R.unit(p.map, p.x, p.z) then p.x = dv[2] end
Gps.step(true)
check("there: told once, the waypoint gone", #told == 1 and told[1] == "gps:Violet City" and Rt.dest() == nil, told[1])

-- (a gatehouse's side door: on its mat already, the way out is a step on)
p.map, p.x, p.z = VIOLET, 511, 269
Gps.env.set({ map = (R.unit(a[1], a[2], a[3])), x = 5, y = 5, name = "x" })
local mat = Rt.target
check("off the mat, not over to the other", mat.on and mat.x == 511 % 32 and mat.y == 269 % 32 and mat.dx == 1 and mat.dy == 0,
  mat.x .. "," .. mat.y .. " " .. mat.dx .. "," .. mat.dy)
Rt.clear()

-- ------- the field's arrow, through the scene's own projection
p.map, p.x, p.z = a[1], a[2], a[3]
Gps.env.set({ map = di, x = dx, y = dy, name = "x" })
local asked = 0
game.scene = { view = { ground = 0 }, project = function(_, px, _, pz)
  asked = asked + 1
  return 256 + (px - p.x * 16 - 8), 192 + (pz - p.z * 16 - 8), 1
end }
package.loaded["src.core.game4.Preferences"] = { field = function() return 10, 20, 2 end }
local G = setmetatable({}, { __index = function() return function() end end })
local vp = { width = 1024, height = 768, scale = 4 }
for i = 1, 60 do Gps.draw(G, vp, true, i / 60) end
check("in the middle of the picture", Gps.arrow.a > 0.9 and Gps.arrow.cx == 10 + 256 * 2 and math.abs(Gps.arrow.cy + 6 - (20 + 192 * 2)) < 7, Gps.arrow.cy)
settings = false
for i = 61, 140 do Gps.draw(G, vp, true, i / 60) end
check("off: gone", Gps.arrow.a < 0.02)
store.gps = { dest = { map = "ROUTE_29", x = 1, y = 1 } }
Gps.load()
check("a place it doesn't know: let go", Rt.dest() == nil)
print(bad == 0 and ("gen4_gps_test: %d checks passed"):format(n) or ("gen4_gps_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
