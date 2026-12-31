-- The title's menu on HeartGold / SoulSilver (src/titlemenu.lua over src/gen4/title.lua) with the engine's own Title.action and
-- a real save: the rows in the game's own order, the card, what a press does to the game, New Game asked once, another slot,
-- Mystery Gift's notice, the screens left to the game.
--   luajit mods/woob_os/tests/gen4_title_test.lua [heartgold|soulsilver]  (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_title_test: skipped (HeartGold isn't imported)") return end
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

local Title = require("src.core.game4.Title")
local heard = 0
game.effect = function() heard = heard + 1 end
game.audio.play = function() end
game.label, game.textTime = "HeartGold", 0
p.money, p.playtime = 48210, 3600 * 23 + 60 * 7 + 30
p.caught = { ["1"] = true, ["4"] = true, ["7"] = true }
p.dex = true
local tapped = {}
local env = { on = true, omni = false }
local slow, said = {}, {}
local function newTitle(save)
  return setmetatable({ mode = "menu", index = 1, trainer = 1, since = game.time, save = save, news = "Get\na Pokédex first.",
                        labels = {}, font = game.font }, Title)
end
local port = load("src/gen4/title.lua")(H, Gd, { now = function() return clock end, log = function(...) print("log", string.format(...)) end,
  place = function(map) return "map " .. tostring(map) end, status = function(mon) if mon.status then return 1, "PSN" end end,
  art = function() return { portrait = function() return true end } end,
  tap = function(btn) tapped[#tapped + 1] = btn end })
-- a page that notes instead of drawing
local at
local view = setmetatable({ YES = 21, NO = 22, OK = 23, PAGE = { portraitAspect = 1.15 }, tall = function() return false end,
  hitAt = function() return at end, flush = function() end, rest = function() end, reset = function() end, draw = function() end },
  { __index = function() return function() end end })
local Ti = load("src/titlemenu.lua")({ K = { upper = string.upper }, T = T, view = view, port = port, now = function() return clock end,
  on = function() return env.on end, omni = function() return env.omni end, haptic = function() end,
  se = function(name) said[#said + 1] = name end, log = function(...) print("log", string.format(...)) end })
check("the title's wrapped", port.wrap(Ti) == true)
check("once", port.wrap(Ti) == true and rawget(Title, "__woobOsTitle") ~= nil)

local G = setmetatable({}, { __index = function() return function() end end })
local VP = { width = 1280, height = 800 }
local KEYS = { a = "z", b = "x", start = "escape" }
-- the engine's step: the keys first, then the title's own (its drawing isn't there headless)
local ups = 0
local function step(key)
  clock, game.time = clock + 1 / 60, game.time + 1 / 60
  if key and game.title then game.title:action(game, key) end
  if game.title then Title.__woobOsTitle.update(function() ups = ups + 1 end, game.title, game, 1 / 60) end
  for i = 1, #tapped do if game.title then game.title:action(game, KEYS[tapped[i]]) end end
  for i = #tapped, 1, -1 do tapped[i] = nil end
  Ti.frame(G, VP)
end
local function run(s) for _ = 1, math.ceil(s * 60) do step() end end

-- ------- a save
game.title = newTitle(p)
run(1.5)
local s = Ti.state()
check("up", s.up and s.at == "menu", tostring(s.at) .. " " .. tostring(s.failed))
local ids = {}
for i = 1, s.m.n do ids[i] = s.m.rows[i].id end
check("the game's rows", table.concat(ids, " ") == "continue new gift exit", table.concat(ids, " "))
local c = s.m.card
check("a card", type(c) == "table")
check("its name", c.name == tostring(p.name))
check("its place", c.place == "map " .. tostring(p.map))
check("its money", c.money == 48210)
check("its time", c.hours == 23 and c.minutes == 7)
check("its Pokedex", c.dex == 3, c.dex)
check("its party", #c.mons == math.min(6, #p.party) and #c.bars == #c.mons)
check("its Badges are eight yes / no", #c.badges == 8 and type(c.badges[1]) == "boolean")
check("the game's name", s.m.title == T("title.game." .. GAME), s.m.title)

-- ------- the keys
heard = 0
step("down") step("down")
check("down, down", s.m.sel == 3, s.m.sel)
check("the game's own cursor waits", heard == 0)
step("up") step("up") step("up")
check("up again", s.m.sel >= 1)

-- ------- New Game: asked once, by us
local function go(id) for i = 1, s.m.n do if s.m.rows[i].id == id then
  while s.m.sel ~= i do step(s.m.sel < i and "down" or "up") end end end end
go("new")
step("z") run(0.3)
check("asked", s.m.scene == "ask", s.m.scene)
check("the game not yet", game.title.mode == "menu")
step("x") run(0.3)
check("no", s.m.scene == "menu" and game.title.mode == "menu")
go("new") step("z") run(0.3)
step("right") step("z")
local intro = require("src.core.game4.field.Intro")
heard = 0
run(1.5)
if game.title.mode ~= "tutorial" then step("left") step("z") run(1.5) end
check("yes: the introduction, the game's question skipped", game.title.mode == "tutorial", game.title.mode)
check("without its beep", heard == 0, heard)
run(0.1)
check("the introduction isn't the menu's", Ti.isUp() == false and port.at() == nil)

-- ------- another slot
local other = require("tests.gen4.support.goldenrod_save")(0, 155)
other.name, other.dex = "Other", nil
game.nextSlot = 2
game.changeSlot = function(self) self.nextSlot = 1 return other end
game.title = newTitle(p)
run(1.5)
s = Ti.state()
check("a row to change slots", s.m.rows[s.m.n].id == "slot", s.m.rows[s.m.n].id)
check("in words", s.m.rows[s.m.n].word == T("title.slot"):upper(), s.m.rows[s.m.n].word)
go("slot") step("z") run(1.2)
s = Ti.state()
check("the other save is the card's", game.title.save == other and s.m.card and s.m.card.name == "Other", s.m.card and s.m.card.name)
check("no Pokedex, no Mystery Gift", s.m.rows[3].id == "exit", s.m.rows[3].id)

-- ------- the notice
game.title = newTitle(other)
game.title.notice = game.time
run(0.2)
check("the notice", port.at() == "say")
local w, done = port.say()
check("its words", w == "Get\na Pokédex first." or w == "Get a Pokédex first.", w)
check("held a moment", done == false)
step("z") run(0.1)
check("not gone at once", game.title.notice ~= nil)
run(0.6) step("z") run(0.3)
check("gone", not game.title.notice and port.at() == "menu", game.title.mode)

-- ------- back, and what stays the game's
run(1)
step("x") run(1)
check("B: back to the title", game.title.mode == "title", game.title.mode)
check("not up there", port.at() == nil)
game.title = newTitle(nil)
check("no save: the game's own", port.at() == nil)
game.title = newTitle(p)
game.title.mode = "refused"
check("a save it can't open: the game's own", port.at() == nil)
game.title = newTitle(p)
env.on = false
run(0.8)
check("off: not up", Ti.isUp() == false)
step("down")
check("off: the game's own cursor", game.title.index == 2, game.title.index)
env.on = true
game.title = newTitle(p)
run(1.2)
Ti.state()
check("nothing failed", Ti.state().failed == false or Ti.state().failed == nil, Ti.state().failed)

-- ------- continue
local placed = false
game.place = function() placed = true end
local U = require("src.core.game4.field.UnionRoom")
local resume = U.resume
U.resume = function() end
s = Ti.state()
go("continue") step("z") run(1.5)
check("Continue: into the field", placed and game.title == nil and game.player == p)
U.resume = resume
print(bad == 0 and ("gen4_title_test: %d checks passed"):format(n) or ("gen4_title_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
os.exit(bad == 0 and 0 or 1)
