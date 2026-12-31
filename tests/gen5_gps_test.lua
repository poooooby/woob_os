-- The GPS on Black / White (src/gps/read5.lua, src/gen5/gps.lua) with the cart's own land: every step of the walk against the
-- engine's Field, every seam and warp, routes across Unova with the story's gates, the map window's side and the arrow:
--   luajit mods/woob_os/tests/gen5_gps_test.lua [black|white]
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen5_gps_test: skipped (Black isn't imported)") return end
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

local logged, told, store, settings = {}, {}, {}, true
local K = setmetatable({ X = function(x) return x end, Y = function(y) return y end }, { __index = function() return function() end end })
local function make()
  return load("src/gen5/gps.lua")(H, Gd, { graph = load("src/gps/graph.lua"), route = load("src/gps/route.lua"),
    arrow = load("src/gps/arrow.lua"), reader = load("src/gps/read5.lua"), K = K, version = "t", engine = "t",
    save = { get = function(_, k) return store[k] end, set = function(_, k, v) store[k] = v end },
    gameId = function() return GAME end, on = function() return settings end,
    notify = function(kind, d) told[#told + 1] = kind .. ":" .. tostring(d.name) end,
    log = function(...) logged[#logged + 1] = string.format(...) end })
end
p.season, p.flags, p.vars, p.badges = 1, {}, {}, {}
p.services = { visited = {}, claimed = {}, care = {}, objects = {} }
local Gps = make()
local Gw, R, Rt = Gps.graph, Gps.graph.reader, Gps.route
check("built", Gw.buildNow() and #logged == 0, logged[1])
check("the land in blocks, the rooms by zone", Gw.mi.B24_23 ~= nil and Gw.mi.Z28 ~= nil and #Gw.ids > 200, #Gw.ids)
local bits = {}
for _, h5 in ipairs(Rt.HMS) do
  if bits[h5.bit] or T(h5.word) == h5.word then check("each obstacle its own bit and word", false, h5.word) end
  bits[h5.bit] = true
end

-- ------- each step as the game takes it
local F = require("src.core.game5.Field").new(cart)
F.actors = function() return {} end
local Moves = require("src.core.game5.field.Moves")
local WAY = { "up", "down", "left", "right" }
local DX, DY = Gw.DX, Gw.DY
local function ask(def, x, y, d, surf)
  local map = F.byZone[def.zone]
  local g = setmetatable({ map = map, x = x, y = y, dir = WAY[d], vars = setmetatable({ [0x409a] = 2 }, { __index = p.vars }),
    services = setmetatable({ surf = surf and map or nil, objects = {} }, { __index = p.services }) }, { __index = p })
  local nx, ny = x + DX[d], y + DY[d]
  local k = F:tile(g, nx, ny)
  if type(k) == "table" then
    if k.seamless then return F.ids[k.map], k.x, k.y end
    return R.SKIP[F.ids[k.map]] and "shut" or "warp"
  end
  if k == "floor" or k == "grass" then return def.zone, nx, ny end
  if k ~= "wall" then return nil end
  local over, lx, ly = F:ledge(g, nx, ny)
  if over then return def.zone, lx, ly end
  local a = F:attribute(g, nx, ny)
  if surf and (a == 65 or a == 68) and not F:water(g, nx + DX[d], ny + DY[d]) then
    local t = F:tile({ map = map, x = nx + DX[d], y = ny + DY[d], season = 1, flags = {}, vars = {}, services = { objects = {} } }, nx + DX[d], ny + DY[d])
    if t == "floor" or t == "grass" then return def.zone, nx + DX[d], ny + DY[d] end
  end
  if surf and a == 64 then
    local fx, fy = Moves.fall({ player = g, field = F })
    if fx then return def.zone, fx, fy end
  end
end
local steps, wrong, first, seams, off, firstOff = 0, 0, nil, 0, 0, nil
for id, def in pairs(R.maps()) do
  local rec = Gw.tiles(id)
  for i = 0, rec.go and -1 or rec.w * rec.h - 1 do
    local c = rec.cls[i]
    if (c == Gw.LAND or c == Gw.WATER) and not rec.fall[i] then
      local x = i % rec.w
      local y = (i - x) / rec.w
      for d = 1, 4 do
        local z, ex, ey = ask(def, def.x0 + x, def.z0 + y, d, c == Gw.WATER)
        local want = z
        if z and z ~= "warp" and z ~= "shut" then
          local u, ux, uy = R.unit(z, ex, ey)
          want = u and ("%s %d %d"):format(u, ux, uy)
        end
        local inside = x + DX[d] >= 0 and y + DY[d] >= 0 and x + DX[d] < rec.w and y + DY[d] < rec.h
        if want == "shut" then want = nil end
        local over = want and want ~= "warp" and want:match("^%S+") ~= id
        if inside and not over then
          local j = Gw.move(rec, i, c == Gw.WATER and 16 or 0, d, false)
          if j and rec.fall[j] then j = Gw.move(rec, j, 16, d, false) end
          local got = j and (rec.cls[j] == Gw.WARP and "warp" or ("%s %d %d"):format(id, j % rec.w, (j - j % rec.w) / rec.w)) or nil
          -- (the quicksand's a way down, not a way on)
          if F:attribute({ map = F.byZone[def.zone] }, def.x0 + x + DX[d], def.z0 + y + DY[d]) ~= 124 then
            steps = steps + 1
            if got ~= want then wrong = wrong + 1 first = first or ("%s %d,%d %s: %s, not %s"):format(id, x, y, WAY[d], tostring(got), tostring(want)) end
          end
        elseif not inside and def.cx then
          local got
          for _, conn in ipairs(R.conns(def)) do
            if conn.dir == d then
              local lx, ly, _, bySurf = R.landing(conn, x, y)
              -- (from the ground into the water is by Surf alone: not a step)
              if lx and not (bySurf and c == Gw.LAND) then got = ("%s %d %d"):format(conn.map, lx, ly) end
            end
          end
          seams = seams + 1
          if want ~= "warp" and got ~= want then off = off + 1 firstOff = firstOff or ("%s %d,%d %s: %s, not %s"):format(id, x, y, WAY[d], tostring(got), tostring(want)) end
        end
      end
    end
  end
end
check("every step", steps > 400000 and wrong == 0, wrong .. " of " .. steps .. ": " .. tostring(first))
check("every seam", seams > 1000 and off == 0, off .. " of " .. seams .. ": " .. tostring(firstOff))

-- ------- the curved streets, and back from their rows to the engine's
do
  local rec = Gw.tiles("Z28")
  local n5, broken = 0, 0
  for i = 0, rec.w * rec.h - 1 do
    if rec.cls[i] == Gw.LAND then
      n5 = n5 + 1
      local x, y, rail = R.square("Z28", i % rec.w, math.floor(i / rec.w))
      local u, a, c = R.unit(28, x, y, rail)
      if not (rail and u == "Z28" and c * rec.w + a == i and R.world("Z28", a, c)) then broken = broken + 1 end
    end
  end
  check("Castelia's streets", R.curved("Z28") and n5 > 500 and broken == 0, n5 .. " " .. broken)
  check("Skyarrow Bridge", R.curved("Z249") and not R.curved("Z155"))
end

-- ------- routes, as the story opens them
local CENTER, doors = 211, {}
for zone = 0, F.zoneCount - 1 do
  local z = F:zone(F:mapName(zone))
  for i = 0, z.warpCount - 1 do
    local w = z.warps[i]
    local to = w.zone < F.zoneCount and F:zone(F:mapName(w.zone))
    if to and to.area == CENTER and not doors[zone] then
      local at = F:warp({ map = F:mapName(zone), x = 0, y = 0, season = 1, flags = {}, vars = {}, services = { objects = {} } }, zone, i)
      if at then doors[zone] = { zone, at.x, at.y, at.rail or nil } end
    end
  end
end
local STRIATON, NACRENE, CASTELIA, NIMBASA, DRIFTVEIL, MISTRALTON, ICIRRUS, OPELUCID, LACUNOSA, UNDELLA, BLACKCITY, NUVEMA =
  6, 16, 28, 62, 96, 107, 113, 120, 370, 412, 0, 389
doors[NUVEMA] = { NUVEMA, 782, 750 }
local known = {}
local Srv = require("src.core.game5.Services")
local realUser = Srv.user
Srv.user = function(_, m) return known[m] and { id = 1 } or nil end
local STORY = { flags = { 583, 687, 740, 739 }, vars = { [0x408d] = 3, [0x4093] = 3, [0x409c] = 1, [0x40d0] = 1, [0x4088] = 3 } }
local function story(done)
  for _, f in ipairs(STORY.flags) do p.flags[f] = done or nil end
  for v, x in pairs(STORY.vars) do p.vars[v] = done and x or nil end
  p.badges = {}
  if done then for i = 1, 8 do p.badges[i] = true end end
end
local function put(at) p.map, p.x, p.y, p.rail = F:mapName(at[1]), at[2], at[3], at[4] end
local function go(from, to)
  put(doors[from])
  Rt.refresh()
  local b = doors[to]
  local id, x, y = R.unit(b[1], b[2], b[3], b[4])
  local st = Rt.set({ map = id, x = x, y = y })
  local on, need = {}, {}
  for _, m in ipairs(st == "ok" and Rt.chain() or {}) do on[R.zoneOf(m)] = true end
  for _, h5 in ipairs(Rt.HMS) do if Gw.band(Rt.needs, h5.bit) ~= 0 then need[h5.word] = true end end
  return st, on, need, next(need) == nil
end
story(true)
local st, on, need, free = go(NUVEMA, STRIATON)
check("Nuvema to Striaton, on foot", st == "ok" and free and on[317] and on[397] and on[319], st)
st, on, need, free = go(STRIATON, NACRENE)
check("on to Nacrene by Route 3", st == "ok" and free and on[321], st)
st, on, need, free = go(NACRENE, CASTELIA)
check("through the forest and over Skyarrow Bridge", st == "ok" and free and on[155] and on[249] and on[28], st)
st, on, need, free = go(CASTELIA, NIMBASA)
check("up Route 4", st == "ok" and free and on[326], st)
st, on, need, free = go(NIMBASA, DRIFTVEIL)
check("over the Drawbridge", st == "ok" and free and on[329] and on[253], st)
st, on, need, free = go(DRIFTVEIL, MISTRALTON)
check("through Chargestone Cave", st == "ok" and free and on[331] and on[195], st)
st, on, need, free = go(MISTRALTON, ICIRRUS)
check("through Twist Mountain", st == "ok" and free and on[337] and on[200], st)
st, on, need, free = go(ICIRRUS, OPELUCID)
check("by Tubeline Bridge", st == "ok" and free and on[345] and on[254] and on[348], st)
st, on, need, free = go(OPELUCID, UNDELLA)
check("east, once the road is open", st == "ok" and free, st .. " " .. tostring(next(need)))
story(false)
st, on, need = go(STRIATON, NACRENE) check("the west shut before the Trio Badge", st == "ok" and need["map.gate.guard"], st)
st, on, need = go(NACRENE, CASTELIA) check("Team Plasma in the forest: only while they are", st == "ok" and not need["map.gate.plasma"])
p.vars[0x408d] = 2
st, on, need = go(NACRENE, CASTELIA) check("then in the way", st == "ok" and need["map.gate.plasma"], next(need))
st, on, need = go(NIMBASA, DRIFTVEIL) check("the drawbridge up", st == "ok" and need["map.gate.drawbridge"], next(need))
st, on, need = go(DRIFTVEIL, MISTRALTON) check("the web", st == "ok" and need["map.gate.web"], next(need))
st, on, need = go(MISTRALTON, ICIRRUS) check("the guard at Twist Mountain", st == "ok" and need["map.gate.guard"], next(need))
story(true)
do
  -- (the League past its eight gates)
  local def = R.maps().Z136
  local w = def and def.warps[1]
  if w then R.place(w, def) end
  put(doors[OPELUCID])
  p.badges[8] = nil
  Rt.refresh()
  check("seven Badges: the check gates", w and w.ax and Rt.set({ map = "Z136", x = w.ax, y = w.ay }) == "ok" and Gw.band(Rt.needs, R.G.BADGES.bit) ~= 0, Rt.needs)
  p.badges[8] = true
  Rt.refresh()
  check("eight: Victory Road", w and w.ax and Rt.set({ map = "Z136", x = w.ax, y = w.ay }) == "ok" and Rt.needs == 0, Rt.needs)
end

-- ------- the map window's side
local Map = load("src/gen5/map3d.lua")(H, Gd, { log = function() end, land = load("src/gen5/map3d_land.lua")(H, Gd, { log = function() end, clock = function() return 12, 0 end }) })
local region = Map.region("unova")
local by = {}
for _, q in ipairs(region.places) do by[q.sym] = q end
local id, x, y = Gps.env.spotAt(region, by[STRIATON].x, by[STRIATON].z)
local ds = doors[STRIATON]
local di, dx, dy = R.unit(ds[1], ds[2], ds[3])
check("a town: its Pokemon Center's door", id == di and x == dx and y == dy, tostring(id) .. " " .. tostring(x) .. " " .. tostring(y))
id = Gps.env.spotAt(region, by[CASTELIA].x, by[CASTELIA].z)
check("Castelia: on its own streets", id == "Z28", id)
id = Gps.env.spotAt(region, by[253].x, by[253].z)
check("a bridge: on it", id == "Z253", id)
id = Gps.env.spotAt(region, by[321].x, by[321].z)
check("a road: the square on the land", id and R.zoneOf(id) == 321, id)
put(doors[NUVEMA])
Rt.refresh()
check("set for the town", Gps.env.set({ map = di, x = dx, y = dy, sec = by[STRIATON].id, name = "Striaton City", region = "unova" }) == "ok")
check("kept in the save", store.gps and store.gps.dest.map == di)
local Ln = Gps.env.line(region)
check("a line", Ln ~= nil and Ln.n > 10 and math.abs(Ln.x[1] - 782.5 / 16) < 0.01 and math.abs(Ln.z[1] - 750.5 / 16) < 0.01)
local far = 0
for i = 2, Ln and Ln.n or 0 do if not Ln.gap[i] then far = math.max(far, math.abs(Ln.x[i] - Ln.x[i - 1]) + math.abs(Ln.z[i] - Ln.z[i - 1])) end end
check("without a jump", far <= 2.1, far)
check("the arrow's exit", Rt.target.on and Rt.target.map == "B24_23", Rt.target.map)
Gps.step(true)
put(doors[STRIATON])
Gps.step(true)
check("there: told once, the waypoint gone", #told == 1 and told[1] == "gps:Striaton City" and Rt.dest() == nil, told[1])

-- ------- the field's arrow, through the engine's own projection
local Route = require("src.core.game5.field.Route")
local project, asked = Route.project, nil
Route.project = function(_, x5, y5, _, rail) asked = rail return 128 + (x5 - p.x) * 16, 96 + (y5 - p.y) * 16, 1 end
put(doors[NUVEMA])
Gps.env.set({ map = di, x = dx, y = dy, name = "x" })
game.background, game.stage, game.cover, game.motion = "field", nil, nil, nil
local G = setmetatable({}, { __index = function() return function() end end })
local vp = { width = 1024, height = 768, scale = 4, gameX = 10, gameY = 20, gameWidth = 1024 }
for i = 1, 60 do Gps.draw(G, vp, true, i / 60) end
check("round the player, in the picture's middle", Gps.arrow.a > 0.9 and Gps.arrow.cx == 10 + 128 * 4 and math.abs(Gps.arrow.cy - (20 + 96 * 4)) < 16, Gps.arrow.cy)
Gps.env.set({ map = (R.unit(28, doors[28][2], doors[28][3], doors[28][4])), x = 3, y = 3, name = "x" })
put({ 28, 5, 0, 1 })
Gps.step(true)
Gps.arrow.angle = nil
for i = 61, 120 do Gps.draw(G, vp, true, i / 60) end
check("on a curved street too", asked == 1 or Rt.target.on == false, asked)
settings = false
for i = 121, 200 do Gps.draw(G, vp, true, i / 60) end
check("off: gone", Gps.arrow.a < 0.02)
Route.project = project
store.gps = { dest = { map = "ROUTE_1", x = 1, y = 1 } }
Gps.load()
check("a place it doesn't know: let go", Rt.dest() == nil)

-- ------- winter: ways open and shut, the graph made again
p.season = 4
check("another season: stale", R.stale())
Gps.step(true)
check("begun again", not Gw.ready() and Gw.buildNow() and not R.stale() and R.season() == 4)
put(doors[MISTRALTON])
st, on, need, free = go(MISTRALTON, ICIRRUS)
check("Twist Mountain in the snow", st == "ok" and free, st)
p.season = 1
Srv.user = realUser
check("nothing went wrong", #logged == 0, logged[1])
print(bad == 0 and ("gen5_gps_test: %d checks passed"):format(n) or ("gen5_gps_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
