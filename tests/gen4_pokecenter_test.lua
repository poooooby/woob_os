-- The Pokémon Center's monitor on HeartGold / SoulSilver (src/gen4/pokecenter.lua, src/healmon.lua) over the engine's own
-- machine; skipped without HeartGold:  luajit mods/woob_os/tests/gen4_pokecenter_test.lua
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_pokecenter_test: skipped (HeartGold isn't imported)") return end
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

-- ------- the healing machine's monitor, over the engine's own machine
local function noop() end
local fonts = {}
local function newFont(a, b)
  local px = type(a) == "number" and a or b or 12
  local f = fonts[px]
  if not f then
    f = { getWidth = function(_, s) return #tostring(s) * px * 0.55 end, getHeight = function() return px * 1.2 end,
          getWrap = function(_, s) return 0, { s } end, setFilter = noop, setFallbacks = noop }
    fonts[px] = f
  end
  return f
end
local G = setmetatable({ newFont = newFont, getFont = function() return newFont(12) end,
                         newMesh = function() error("no meshes headless") end }, { __index = function() return noop end })
love.graphics = G
local on = true
local K = load("src/ui_kit.lua")({ graphics = function() return G end, now = function() return clock end })
local Probe = load("src/gen4/pokecenter.lua")(H, Gd)
local Hm = load("src/healmon.lua")({ K = K, T = T, now = function() return clock end, on = function() return on end, probe = Probe })
local VP = { width = 1280, height = 960, gameX = 0, gameY = 0, gameWidth = 1280, gameHeight = 960, scale = 1280 / 240 }
local Heal = require("src.core.game4.field.Heal")
local function frame(k)
  local shown
  for _ = 1, k or 1 do
    clock = clock + 1 / 60
    if game.world.heal then game.world.heal:update(1 / 60) end
    shown = Hm.draw(G, VP, clock)
  end
  return shown
end
local st, TM = Hm.state(), Hm.TIMING
for i = #p.party, 4, -1 do p.party[i] = nil end
local was = {}
for i, mon in ipairs(p.party) do mon.hp = i was[i] = i end
check("the machine idle: nothing", frame(20) == false and st.phase == "off")
Heal.new(game, #p.party)
check("it starts: the monitor on, the team as it came in", frame(1) == true and st.n == #p.party and st.team[1].hp == was[1]
  and st.team[1].max == Gd.maxHp(p.party[1]) and st.team[1].name ~= "")
check("its type's tile", st.team[1].t1 == Gd.typesOf(p.party[1].species, p.party[1].form)[1].id)
check("a ball, a row", st.lit <= 1)
frame(40)
check("each ball its own", st.lit >= 2 or #p.party < 2, st.lit)
frame(60)
check("the last ball: the bars about to fill", st.lit == #p.party and st.fillAt ~= nil)
local k = 0
while game.world.heal and k < 600 do frame(1) k = k + 1 end
-- (the script's own HealParty comes after the machine)
for _, mon in ipairs(p.party) do mon.hp = Gd.maxHp(mon) end
frame(150)
check("every bar full", Hm.healthOf(#p.party, clock) == Gd.maxHp(p.party[#p.party]))
k = 0
while frame(1) and k < 600 do k = k + 1 end
check("then it folds away", st.phase == "off" and k < 200, k)
-- (the Hall of Fame's machine: another prop, not ours)
game.world.heal = setmetatable({ balls = 2, machine = 38, update = noop }, { __index = Heal })
check("the Hall of Fame's left alone", frame(10) == false)
game.world.heal, on = nil, false
frame(2)
Heal.new(game, 2)
check("the option off: the game's machine alone", frame(10) == false and st.phase == "off")
game.world.heal = nil
print(bad == 0 and ("gen4_pokecenter_test: %d checks passed"):format(n) or ("gen4_pokecenter_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
