-- The map's objectives on Black / White (src/gen5/objectives.lua) over the real cart:
--   luajit mods/woob_os/tests/gen5_objectives_test.lua [black|white]
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen5_objectives_test: skipped (Black isn't imported)") return end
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

local M = load("src/gen5/map3d.lua")(H, Gd, { log = print })
local logged = {}
local Ob = load("src/gen5/objectives.lua")(H, Gd, { T = T, log = function(f, ...) logged[#logged + 1] = f:format(...) end,
  shopKind = load("src/map3d/shop_kind.lua")(), sections = M.sections })
local s = { flags = {}, vars = {}, badges = {}, inventory = {}, caught = {}, services = {}, starter = 501 }
check("nothing yet: it's being read", Ob.at("u6", s) == nil)
love.timer = love.timer or { getTime = os.clock }
local slices = 0
while Ob.step(0.002) do slices = slices + 1 end
check("in slices", slices > 5, slices)
check("nothing went wrong", #logged == 0, logged[1])
if os.getenv("DUMP") then
  for _, q in ipairs(M.region("unova").places) do for _, e in ipairs(Ob.at(q.id, s, true) or {}) do print(q.id, q.name, e.kind, e.label, e.done) end end
end

-- (a place's rows by their words)
local function rows(place, spoilers)
  local out = {}
  for _, e in ipairs(Ob.at(place, s, spoilers) or {}) do out[e.label] = e end
  return out
end
local function done(place, label) local e = rows(place, true)[label] return e and e.done end
local white = GAME == "white"
check("Striaton's Leader by the first partner", rows("u6")["Gym Leader Cilan"] and not rows("u6")["Gym Leader Chili"])
s.starter = 495
check("Snivy's: Chili", rows("u6")["Gym Leader Chili"] and not rows("u6")["Gym Leader Cilan"])
check("Opelucid's by the game", rows("u120")[white and "Gym Leader Iris" or "Gym Leader Drayden"] and not rows("u120")[white and "Gym Leader Drayden" or "Gym Leader Iris"])
do
  local g, e, beats, dup = {}, 0, 0, nil
  for place, b in pairs(Ob.index()) do
    beats = beats + #b.story
    for _, x in ipairs(b.gym) do if x.badge then g[x.badge] = true else e = e + 1 end end
    local seen = {}
    for _, x in ipairs(Ob.at(place, s, true) or {}) do if seen[x.label] then dup = place .. " " .. x.label end seen[x.label] = true end
  end
  check("eight Badges and the Elite Four", #g == 8 and e == 4, #g .. " " .. e)
  check("every beat and legend has its place", beats == 13 + 8, beats)
  check("nothing twice", dup == nil, dup)
  local lost
  local places = {}
  for _, q in ipairs(M.region("unova").places) do places[q.id] = true end
  for place in pairs(Ob.index()) do if not places[place] then lost = place end end
  check("each place on the map", lost == nil, lost)
end
s.badges[1] = true
check("the Badge ticks them", done("u6", "Gym Leader Chili") == true and done("u16", "Gym Leader Lenora") == false)
check("an HM by the story's variable", done("u6", "HM01 Cut") == false)
s.vars[0x4086] = 1
check("then ticked", done("u6", "HM01 Cut") == true)
s.inventory[450] = 1
check("a key item by having it", done("u62", "Bicycle") == true)
check("the stone of its game", rows("u16")[white and "Dark Stone" or "Light Stone"] and not rows("u16")[white and "Light Stone" or "Dark Stone"])
local ahead = rows("u152")["Save Munna from Team Plasma"]
check("a beat ahead is hidden", ahead and ahead.hidden and not ahead.done)
check("named with spoilers", rows("u152", true)["Save Munna from Team Plasma"].hidden == false)
s.vars[0x4094] = 4
check("done: shown", rows("u152")["Save Munna from Team Plasma"].done and not rows("u152")["Save Munna from Team Plasma"].hidden)
check("a legend once caught", done("u214", "Catch Terrakion") == false)
s.caught["639"] = true
check("then", done("u214", "Catch Terrakion") == true)
check("the Elite Four before", done("u136", "Elite Four Caitlin") == false)
s.services.postgame = { hallOfFame = { {} } }
check("and after the Hall of Fame", done("u136", "Elite Four Caitlin") == true and done("u136", "Become the Champion") == true)
check("a trade, by its flag", done("u16", "In-game trade") == false)
s.flags[148] = true
check("traded", done("u16", "In-game trade") == true)
check("the mall by what it sells", rows("u348")["Vendor - TMs"] and rows("u348")["Vendor - Vitamins"] and rows("u348")["Vendor - Battle Items"])
check("sold by hand", rows("u28")["Vendor - Casteliacone"] and rows("u96")["Vendor - Moomoo Milk"])
check("people", rows("u28")["Name Rater"] and rows("u107")["Move Deleter"] and rows("u107")["Move Relearner"] and rows("u321")["Day Care"])
-- (a fresh save has nothing ticked)
do
  local fresh = require("src.core.game5.Profile").new(GAME)
  pcall(require("src.core.game5.script.Opening").restore, fresh)
  local early
  for place in pairs(Ob.index()) do for _, x in ipairs(Ob.at(place, fresh, true) or {}) do if x.done then early = place .. " " .. x.label end end end
  check("nothing done in a new game", early == nil, early)
end
for _, code in ipairs({ "de", "fr", "es", "it", "ja", "nb", "pt-br" }) do
  local words = assert(loadfile(ROOT .. "lang/" .. code .. ".lua"))
  setfenv(words, {})
  local t = words()
  t = t.strings or t.words or t
  if t["map.obj.story.catch"] and not t["map.obj.story.catch"]:find("%%s") then check("Catch names whom: " .. code, false) end
end
check("nothing went wrong", #logged == 0, logged[1])
print(bad == 0 and ("gen5_objectives_test: %d checks passed"):format(n) or ("gen5_objectives_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
