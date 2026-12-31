-- The touch START menu and SAVE on Black / White (src/gen5/startpad.lua) over the engine's own Menu.lua and SaveWindow.lua:
--   luajit mods/woob_os/tests/gen5_startpad_test.lua [black|white]
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen5_startpad_test: skipped (Black isn't imported)") return end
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
local Real, Menu = require("src.core.Game5"), require("src.core.game5.Menu")
local View, Render, Host = require("src.core.game5.View"), require("src.mods.DSRender"), require("src.mods.DSHost")
local SaveWindow = require("src.core.game5.SaveWindow")
Game.press = Real.press
function Game:update(dt) self.time = self.time + dt if self.mode == "saving" and self.time - self.since > (self.duration or 0) then self:resume() end end
function Game:printing() return self.printTime * self.printRate < self.pageLength end
function Game:printAll() self.printTime = 99 end
function Game:say(text) self.mode, self.page, self.printTime, self.printRate, self.pageLength = "dialogue", { text }, 0, 30, #text coroutine.yield() end
function Game:ask(text) self.mode, self.page, self.cursor, self.printTime, self.printRate, self.pageLength = "confirm", { text }, 1, 0, 30, #text return coroutine.yield() end
local beeps = 0
game.audio = { effect = function() beeps = beeps + 1 end }
local did, writes, okWrite = nil, 0, true
function Game:menuAction(c)
  if c == nil then return end
  did = c
  if c == 6 then self.mode, self.menu.closeAt = "field", self.time
  elseif c == 4 then
    self:event(function(g)
      SaveWindow.ask(g, function() writes = writes + 1 if not okWrite then g:say("The save failed.") end return okWrite end)
      g.mode = "field"
    end)
  else self.mode = "fade" self.cover = { view = "menu", fade = 0.1 } end
end
local seen
Render.begin = function() end
Host.hud = function(g) seen.hud, seen.hudWindow = g.mode, g.saveWindow end
local boom
View.draw = function(g) seen = {} Render.begin(g) seen.mode, seen.cover, seen.window, seen.closeAt = g.mode, g.cover and g.cover.view, g.saveWindow, g.menu.closeAt if boom then error("the game's own") end Host.hud(g) end

local PV = { PARTY = 1, SAVE = 2, CLOSE = 3, YES = 4, NO = 5, LESS = 6, MORE = 7, TILE = 100, COLS = 3 }
local finger, drawn, wanted = nil, 0, true
function PV.layout() return { side = false } end
function PV.draw() drawn = drawn + 1 end
function PV.hitAt() return finger end
function PV.inside() return finger ~= nil end
function PV.unit(x, y) return x, y end
function PV.grid() return 3, 3, 30, 40 end
function PV.slotAt() return 1 end
function PV.flush() end
local Fm = load("src/gen5/startpad.lua")(H, Gd, { T = T, now = function() return clock end, wanted = function() return wanted end, log = warn })
local d = { K = {}, T = T, view = PV, now = function() return clock end, on = function() return wanted end, place = Fm.place,
            hp = function(mon) return Gd.hp(mon), Gd.maxHp(mon) end, egg = Gd.isEgg, order = function() end, saveOrder = function() end, log = warn }
local Sp, Sv = load("src/startpad.lua")(Fm.engine, d), load("src/savepad.lua")(Fm.engine, d)
game.menu = Menu.new(cart, game.font)
game.menu.audio = game.audio
game.dualScreen, game.mode, game.background, game.stack = nil, "field", "field", nil
p.map, p.stage, p.ready = "zone:16", 5, nil
check("wrapped, once", Fm.wrap(Sp, Sv) == true and Fm.wrap(Sp, Sv) == true)
local VP = { width = 540, height = 1100 }
local function step(k)
  for _ = 1, k or 1 do
    clock = clock + 1 / 60
    game:update(1 / 60)
    View.draw(game)
    if not Sv.frame(love.graphics, VP, clock) then Sp.frame(love.graphics, VP, clock) end
  end
end
local function open() game.cover, game.menu.closeAt, game.mode = nil, nil, "field" did = nil game:press("start") step(30) end
local function key(k) game:press(k) step(3) end
local function tap(id)
  finger = id
  local up = Sv.isUp() and Sv or Sp
  up.pointer({ phase = "pressed", id = 1, x = 0, y = 0 }) step(4)
  up.pointer({ phase = "released", id = 1, x = 0, y = 0 }) step(14)
  finger = nil
end
local function tileOf(id) for i, t in ipairs(Sp.state().m.tiles) do if t.id == id then return PV.TILE + i, t end end end

open()
check("ours over the field", Sp.isUp() and drawn > 0)
check("the game's menu not drawn, its mode its own again", seen.mode == "woobOs" and seen.hud == "menu" and game.mode == "menu", seen.mode)
local s = Sp.state()
check("the party and SAVE in places of their own", s.party ~= nil and s.save ~= nil and s.exit == nil)
for _, id in ipairs({ "pokedex", "bag", "trainer", "option", "exit" }) do check("a key: " .. id, tileOf(id) ~= nil) end
check("the words the sheet has in every language", select(2, tileOf("option")).label == T("start.option"):upper() and select(2, tileOf("bag")).label == T("start.bag"):upper(), select(2, tileOf("option")).label)
check("EXIT last, nothing on the Ready list yet", s.m.tiles[s.m.nTiles].id == "exit" and not tileOf("ready"))
check("the card by the player's name", select(2, tileOf("trainer")).label == tostring(p.name):upper(), select(2, tileOf("trainer")).label)
check("where the player is", Fm.place() == Gd.placeName(game.field:zone("zone:16").place), Fm.place())
beeps = 0
tap((tileOf("pokedex"))) check("the Pokedex: the game's own", did == 3 and beeps == 0, did)
check("as it fades, not a flash of the game's menu", seen.cover == "woobOs" and game.cover.view == "menu")
open() tap(PV.PARTY) check("the party", did == 1, did)
open() tap((tileOf("bag"))) check("the Bag", did == 2, did)
open() tap((tileOf("trainer"))) check("the card", did == 7, did)
open() tap((tileOf("option"))) check("OPTIONS", did == 5, did)
open() tap((tileOf("exit"))) check("the main menu", did == 8, did)
open() tap(PV.CLOSE) check("CLOSE", did == 6 and game.mode == "field" and seen.closeAt == nil and game.menu.closeAt ~= nil, did)
-- buttons
open() do local was = Sp.state().m.sel key("right") key("down") check("a controller moves the ring", Sp.state().m.sel ~= was or Sp.state().m.focus) end
beeps = 0 key("b") check("B: put away, with the game's sound", did == 6 and beeps == 1, beeps)
-- the Ready list, another mod's rows
p.ready = { 442 }
open() check("the Ready list's key", tileOf("ready") ~= nil and select(2, tileOf("ready")).label == T("start.ready"):upper()) tap((tileOf("ready"))) check("opens it", did == 9, did)
open() key("y") check("Y too", did == 9, did) p.ready = nil
local DS = require("src.mods.DSScreens")
local wants, startRows, modded = DS.wantsStartRows, DS.startRows, nil
DS.wantsStartRows = function() return true end
DS.startRows = function(_, items) return items, { { id = "theirs", label = "Theirs", onSelect = function() modded = game.mode end }, { id = "stays", label = "Stays", keepOpen = true, onSelect = function() modded = game.mode end } } end
open() tap((tileOf("theirs"))) check("another mod's row, the menu closed first", modded == "field", modded)
open() tap((tileOf("stays"))) check("one that keeps it open", modded == "menu", modded)
DS.wantsStartRows, DS.startRows = wants, startRows

-- ------- SAVE
local function till(f, k) for _ = 1, k or 300 do if f() then return true end step(1) end return false end
local function kind() return Sv.state().page.kind end
open() tap(PV.SAVE)
check("SAVE: our page asks", till(function() return kind() == "ask" and Sv.isUp() end), kind())
check("the game's report not drawn, its own again after", seen.mode == "woobOs" and seen.window == nil and seen.hudWindow == true and game.saveWindow == true)
check("what's on it", Sv.state().page.name == p.name and Sv.state().page.nStats == 3, Sv.state().page.nStats)
beeps = 0 key("down") check("the ring", Fm.state().save.cursor == 2 and beeps == 1) key("down")
key("a") check("Saving's seen before it's written", kind() == "saving" and writes == 0, kind())
check("then written, once", till(function() return writes == 1 end) and till(function() return kind() == "saved" end) and writes == 1, writes)
check("it goes on by itself", till(function() return game.mode == "field" and not game.saveWindow end))
open() tap(PV.SAVE) till(function() return kind() == "ask" and Sv.isUp() end) step(20) tap(PV.CLOSE)
check("no: nothing written", till(function() return not game.saveWindow end) and writes == 1, writes)
okWrite = false
open() tap(PV.SAVE) till(function() return kind() == "ask" and Sv.isUp() end) key("a")
check("it couldn't be written: it says so", till(function() return kind() == "failed" end) and writes == 2, kind())
step(120) check("and waits", kind() == "failed" and game.saveWindow == true) key("a")
check("and on", till(function() return not game.saveWindow end)) okWrite = true

-- ------- the game's own
open() boom = true check("the game's draw failing: its mode is its own", not pcall(View.draw, game) and game.mode == "menu") boom = nil step() key("b")
game.dualScreen = true open() check("both screens shown: the game's own", not Sp.isUp() and seen.mode == "menu") key("b") game.dualScreen = nil
clock = clock + 1 wanted = false open() check("the option off: the game's own", not Sp.isUp() and seen.mode == "menu") key("b") check("and its last ticks", did == 6 and seen.closeAt ~= nil) wanted = true

open() step(60)
local best = 99
for _ = 1, 6 do collectgarbage() collectgarbage("stop") local k = collectgarbage("count") step(50) best = math.min(best, (collectgarbage("count") - k) / 50) collectgarbage("restart") end
check("no garbage as it stands", best < 0.3, best)
check("nothing failed", #warned == 0 and not Sp.state().failed and not Sv.state().failed, warned[1])
print(bad == 0 and ("gen5_startpad_test: %d checks passed"):format(n) or ("gen5_startpad_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
