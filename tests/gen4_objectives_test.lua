-- The map's objectives on HeartGold / SoulSilver (src/gen4/objectives.lua) over the real cart; skipped without HeartGold:
--   luajit mods/woob_os/tests/gen4_objectives_test.lua
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_objectives_test: skipped (HeartGold isn't imported)") return end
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

-- ------- the map's objectives, read from the cart's own scripts
H.gameId = function() return GAME end
local M = load("src/gen4/map3d.lua")(H, Gd, { place = tostring, log = print })
local logged = {}
local function make()
  return load("src/gen4/objectives.lua")(H, Gd, { T = T, log = function(f, ...) logged[#logged + 1] = f:format(...) end,
    shopKind = load("src/map3d/shop_kind.lua")(), sections = M.sections })
end
local Ob = make()
local s = { flags = {}, vars = {}, badgeSet = {}, bag = {} }
check("nothing yet: it's being read", Ob.at("s131", s) == nil)
local slices = 0
love.timer = love.timer or { getTime = os.clock }
while Ob.step(0.002) do slices = slices + 1 end
check("in slices", slices > 5, slices)
check("nothing went wrong", #logged == 0, logged[1])
-- (a place's rows by their words)
local function rows(place, spoilers)
  local out = {}
  for _, e in ipairs(Ob.at(place, s, spoilers) or {}) do out[e.label] = e end
  return out
end
local gold, violet = rows("s131"), rows("s128")
check("Goldenrod's Leader", gold["Gym Leader Whitney"] and gold["Gym Leader Whitney"].done == false)
check("the Bicycle, to be had", gold.Bicycle and gold.Bicycle.kind == "key" and gold.Bicycle.done == false)
check("its people", gold["Name Rater"] and gold["Lucky Number Show"] and gold["In-game trade"])
check("the store's floors by what they sell", gold["Dept Store - TMs - 5F"] and gold["Dept Store - Vitamins - 4F"])
check("its vending machines", gold["Dept Store - Lemonade, Soda Pop, Fresh Water - 6F"])
check("a Mart once, its second clerk not a shop of its own", violet["Poké Mart"] and not violet["Vendor - Trainer Items"])
check("the farm's milk", rows("s187")["Vendor - Moomoo Milk"])
check("Cianwood's pharmacy", rows("s130")["Vendor - Medicine"])
local dojo = 0
for l in pairs(rows("s148")) do if l:find("^Gym Leader") then dojo = dojo + 1 end end
check("Saffron has one Leader, not the Dojo's sixteen", dojo == 1, dojo)
check("sixteen Leaders and the Elite Four", (function()
  local g, e = 0, 0
  for _, b in pairs(Ob.index()) do for _, x in ipairs(b.gym) do if x.badge then g = g + 1 else e = e + 1 end end end
  return g == 16 and e == 4
end)())
check("every beat has its place", (function()
  local k = 0
  for _, b in pairs(Ob.index()) do k = k + #b.story end
  return k == 15
end)())
-- the save's boxes
s.badgeSet["2"], s.flags["137"] = true, true
gold = rows("s131")
check("the Badge ticks her", gold["Gym Leader Whitney"].done == true and rows("s128")["Gym Leader Falkner"].done == false)
check("the Bicycle ticked", gold.Bicycle.done == true)
check("a beat ahead is hidden", (function() for _, e in ipairs(Ob.at("s211", s)) do if e.kind == "story" then return e.hidden and not e.done end end end)())
check("named with spoilers", rows("s211", true)["Clear the Slowpoke Well"].hidden == false)
s.flags["123"] = true
check("done: shown", rows("s211")["Clear the Slowpoke Well"].done == true)
s.vars["16545"] = 1
check("a beat by its variable", rows("s206")["Wake the legendary beasts"].done == true)
-- (the version: Bell Tower's Leader's gift isn't Pewter's)
local ss = GAME == "soulsilver"
check("the other wing at Pewter: Silver on HeartGold, Rainbow on SoulSilver", rows("s140")[ss and "Rainbow Wing" or "Silver Wing"] and not rows("s140")[ss and "Silver Wing" or "Rainbow Wing"])
H.gameId = function() return "soulsilver" end
Ob = make()
Ob.finish()
check("SoulSilver: the Rainbow Wing", rows("s140")["Rainbow Wing"] and not rows("s140")["Silver Wing"])
-- (another mod's goods on a counter)
local Mart = require("src.core.game4.Mart")
local stock = Mart.stock
Mart.stock = function(...)
  local list = { unpack((stock(...))) }
  for i = 1, 20 do list[#list + 1] = 600 + i end
  return list
end
Ob = make()
Ob.finish()
Mart.stock = stock
check("the floors are the game's own still", rows("s131")["Dept Store - Battle Items - 3F"] and rows("s131")["Dept Store - Vitamins - 4F"])
-- (somebody hidden from the start is no mark)
local starts = { [712] = true, [565] = true, [431] = true, [669] = true, [591] = true, [599] = true }
local wrong
for _, b in pairs(Ob.index()) do for _, e in ipairs(b.key) do for _, m in ipairs(e.marks) do if starts[m] then wrong = e.item end end end end
check("no mark a new game already has", wrong == nil, wrong)
print(bad == 0 and ("gen4_objectives_test: %d checks passed"):format(n) or ("gen4_objectives_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
