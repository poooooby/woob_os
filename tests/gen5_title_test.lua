-- The title's menu and the New Game screens on Black / White (src/gen5/title.lua, newgame.lua) over the engine's own Game5.press:
--   luajit mods/woob_os/tests/gen5_title_test.lua [black|white]
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen5_title_test: skipped (Black isn't imported)") return end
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

local warned = {}
local function warn(fmt, ...) warned[#warned + 1] = string.format(fmt, ...) end
local Real = require("src.core.Game5")
-- (the engine's own methods: its menu's cursor and its rows' keys)
Game.press, Game.update = Real.press, function() end
local begun = 0
function Game:scene(name) self.background, self.mode, self.since = name, name, self.time end
function Game:event(fn) begun = begun + 1 self.script = fn self.mode = "startrow" end
function Game:printing() return self.printTime * self.printRate < self.pageLength end
function Game:leave() self.leaving = true end
local resumed
function Game:resume(v) resumed = v end
function Game:acceptName(done, name) if done then resumed = name end end
local beeps = 0
game.audio = { effect = function() beeps = beeps + 1 end, fadeMusic = function() end }
game.opening = { resumeTitle = function() end }
local save = {} for k, v in pairs(p) do save[k] = v end
save.map, save.stage, save.money, save.playtime, save.name = "zone:16", 5, 48210, 3600 * 23 + 60 * 7 + 30, "Tester"
save.caught, save.badges = { ["1"] = true, ["495"] = true }, { true, true }

local at
local view = setmetatable({ YES = 21, NO = 22, OK = 23, PAGE = { portraitAspect = 1.15 }, ID = { ALL = 30, NEXT = 31, BACK = 32, UP = 33, DOWN = 34, KEY = 100 },
  tall = function() return false end, hitAt = function() return at end }, { __index = function() return function() end end })
local on = true
local port = load("src/gen5/title.lua")(H, Gd, { status = function(mon) if mon.status then return 1, "PSN" end end, now = function() return clock end })
local Ti = load("src/titlemenu.lua")({ K = { upper = string.upper }, T = T, view = view, port = port, now = function() return clock end,
  on = function() return on end, log = warn })
check("wrapped, once", port.wrap(Ti) == true and port.wrap(Ti) == true)
local nport = load("src/gen5/newgame.lua")(H, Gd, { K = {}, T = T })
local taps = {}
local Kb = load("src/keyboard.lua")(setmetatable({ upper = string.upper, textCache = function(f) return f end }, { __index = function() return function() return 0 end end }), T)
local Ng = load("src/newgame.lua")({ K = { upper = string.upper }, T = T, view = view, port = nport, keyboard = Kb, now = function() return clock end,
  on = function() return on end, log = warn, tap = function(b) taps[#taps + 1] = b end })
check("the introduction too", nport.wrap(Ng) == true and nport.wrap(Ng) == true)
local G, VP = setmetatable({}, { __index = function() return function() end end }), { width = 1280, height = 800 }
local function step(key) clock, game.time = clock + 1 / 60, game.time + 1 / 60 if key then game:press(key) end game:update(1 / 60) Ti.frame(G, VP) Ng.frame(G, VP) end
local function run(s) for _ = 1, math.ceil(s * 60) do step() end end

-- ------- the menu, a save in it
local function menu(p5) game.continue, game.hasFile, game.refused, game.cursor, game.script, game.leaving = p5, p5 ~= nil, nil, 1, nil, nil game:scene("titlesave") run(1.5) return Ti.state() end
local s = menu(save)
local ids = {} for i = 1, s.m.n do ids[i] = s.m.rows[i].id end
check("up, the game's rows", s.up and table.concat(ids, " ") == "continue new gift competition exit", table.concat(ids, " "))
check("the competition in our words", s.m.rows[4].word == T("title.competition"):upper(), s.m.rows[4].word)
local c = s.m.card
check("the card", c and c.name == "Tester" and c.money == 48210 and c.hours == 23 and c.minutes == 7 and c.dex == 2 and c.badges[2] == true and c.badges[3] == false)
check("where it was made", c.place == Gd.placeName(game.field:zone("zone:16").place) and c.place ~= "", c.place)
check("the game's name", s.m.title == T("title.game." .. GAME))
beeps = 0 step("down") check("down: the game's cursor", game.cursor == 2 and beeps == 0, game.cursor) step("up")
step("a") run(0.1) check("the page goes dark first", begun == 0) run(0.4) check("then the game does it", begun == 1 and beeps == 0, begun)
check("coming and going: still ours", port.at() == "wait") game.continue = nil check("the save's own way in: the game's", port.at() == nil)

-- New Game: asked once
s = menu(save) begun = 0 step("down") step("a") run(0.2) check("asked by us", Ti.state().m.scene == "ask" and begun == 0)
step("b") run(0.2) check("no", Ti.state().m.scene == "menu") step("a") run(0.1) step("left") step("a") run(0.6)
if begun == 0 then step("a") run(0.1) step("right") step("a") run(0.6) end
check("yes: begun, and the game's own question answered", begun == 1 and game:ask("Start over?") == true and rawget(game, "ask") == nil, begun)
game.woobNew = true game.ask = function() end game:scene("intro") step() check("nothing left behind", rawget(game, "ask") == nil and game.woobNew == nil)
-- back, no save, one it can't open, the screens after it, off
s = menu(save) step("b") run(0.6) check("B: the title", game.background == "title" and port.at() == nil, game.background)
s = menu(nil) check("no save: New Game and Exit", s.up and s.m.n == 2 and s.m.rows[1].id == "new" and not s.m.card, s.m.n)
game.refused = "damaged" check("a save it can't open: the game's", port.at() == nil) game.refused = nil
game:scene("mysterygift") check("Mystery Gift: its own screen", port.at() == "other")
s = menu(save) on = false run(0.8) check("off: the game's", not Ti.isUp()) step("down") check("its keys too", game.cursor == 2 and beeps > 0) on = true

-- ------- the introduction
game.hasFile, game.continue = false, nil
p.gender, p.name = "boy", ""
local function says(a, b, mode) game.mode, game.page, game.printTime, game.printRate = mode or "dialogue", { a, b }, 0, 30 game.pageLength = #a + #(b or "") end
game:scene("intro") says("Hi there!", "I am Professor Juniper.") run(0.5)
local z = Ng.state() local R = z.r
check("Juniper speaks", z.up and R.who == "prof" and R.nLines == 0 and R.nBook == 2 and not R.arrow, R.nLines)
game.printTime = 11 / 30 run(0.02) check("a letter at a time", R.nLines == 2 and R.lines[1] == "Hi there!" and R.lines[2] == "I", R.lines[2])
game.printTime = 9 run(0.02) check("and the arrow", R.arrow and R.lines[2] == "I am Professor Juniper.")
game.mode, game.releaseTime, game.minccino = "release", 1, true run(0.02) check("the Ball still shut", not R.mon and R.nLines == 0)
game.releaseTime = 3 run(0.02) check("Minccino", R.mon and nport.species() == 572) game.releaseTime = nil
game.minccino = nil game:scene("gender") game.cursor = 1 run(0.02) check("boy or girl", R.who == "player" and R.both and R.menu == "gender" and R.nItems == 2 and not R.female)
check("a tap picks", nport.pick(2) == true and p.gender == "girl" and game.cursor == 2) run(0.02) check("her", R.female and R.sel == 2)
game:scene("name") says("You're a girl, right?", nil, "confirm") run(0.02) check("asked once it's said", R.menu == nil and nport.pick(1) == false)
game.printTime = 9 run(0.02) check("Yes and No", R.menu == "yesno" and R.items[1]:lower() == "yes" and R.items[2]:lower() == "no" and not R.both, R.items[1])
nport.move(1) check("right: No", game.cursor == 2) nport.move(-1) check("left: Yes", game.cursor == 1)
-- the name: typed on ours, taken by the game's
local Naming = require("src.core.game5.Naming")
game.naming = setmetatable({ text = game.text, limit = 7, chars = {}, gender = "girl", rows = { { {} } }, row = 1, col = 1, page = 0, pages = {} }, { __index = Naming })
game.mode = "name" run(0.1) check("typing", Ng.typing() and R.naming and R.max == 7 and R.seed == "Hilda", R.seed)
resumed = nil step("a") step("right") step("a") check("the keys go to ours", #Ng.state().kb.text > 0 and #game.naming.chars == 0)
nport.name("Ab12345") check("four digits at most", resumed == "Ab1234", resumed)
nport.name("Zoë") check("a name with a mark", resumed == "Zoë", resumed)
game:scene("intro") game.friend = "bianca" says("This young woman is Bianca.") run(0.02) check("the friends", R.who == "rival")
game.friend = nil game.mode = "season" run(0.02) check("the season's card is the game's", not Ng.isUp())
game:scene("intro") says("Hi") game.dualScreen = true check("both screens: the game's", nport.at() == false) game.dualScreen = nil
game:scene("field") check("the field", nport.at() == false and port.at() == nil)

-- ------- no garbage as it stands
game:scene("intro") says("Hi there!") game.printTime = 9 run(1)
local best = 99
for _ = 1, 6 do collectgarbage() collectgarbage("stop") local k = collectgarbage("count") for _ = 1, 100 do step() end best = math.min(best, (collectgarbage("count") - k) / 100) collectgarbage("restart") end
check("no garbage as it stands", best < 0.1, best)
check("nothing failed", #warned == 0 and not Ti.state().failed and not Ng.state().failed, warned[1])
print(bad == 0 and ("gen5_title_test: %d checks passed"):format(n) or ("gen5_title_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
