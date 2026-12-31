-- The staged scenes and the healing machine's monitor on Black / White (src/gen5/scenes.lua, pokecenter.lua) over the
-- engine's own evolutions, catches and nurse:  luajit mods/woob_os/tests/gen5_scenes_test.lua [black|white]
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen5_scenes_test: skipped (Black isn't imported)") return end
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
local wrapped, on, busy, scene, app = {}, { evolution = true, catch = true }, false, nil, nil
local function wrap(name, fn, impl)
  local M = type(name) == "string" and require(name) or name
  local orig = M[fn]
  wrapped[fn] = { orig = orig }
  M[fn] = function(...)
    local got = { impl(...) }
    if got[1] then return unpack(got, 2, 9) end
    return orig(...)
  end
end
local Scenes, Evolution, Story = require("src.core.game5.Scenes"), require("src.core.game5.Evolution"), require("src.core.game5.Story")
local theirs = { run = 0, nickname = 0, cover = 0 }
Evolution.run = function() theirs.run = theirs.run + 1 return "theirs" end
Story.nickname = function() theirs.nickname = theirs.nickname + 1 return "theirs" end
Scenes.cover = function() theirs.cover = theirs.cover + 1 end
local slot = 2
local Sc = load("src/gen5/scenes.lua")(H, Gd, { T = T, art = { pic = function(sp) return { sp = sp } end }, wrap = wrap, log = warn,
  on = function(k) return on[k] end, facts = function(m) return { levelText = "Lv. " .. m.level, rows = {} } end, boxName = function(_, b) return "Box " .. b end,
  dexInfo = function() return { numText = "001" } end,
  forget = function(_, _, done) done(slot) return true end,
  Sh = { sceneFree = function() return not busy end, openScene = function(id, _, _, o) app, scene = id, o.scene return true end } })
Sc.install()

local data = game.battle.data
local Pt = over("port")(H, Gd, {})
local function mon(id, level, moves)
  local m = Pt.make(id, level, {})
  if moves then m.moves = {} for i, v in ipairs(moves) do m.moves[i] = { id = v, pp = 5 } end end
  return m
end
-- (the window's side of a scene: says everything, answers what it's told)
local function ui(answers, said)
  local done = { over = false }
  return { say = function(list, after) for _, s in ipairs(list) do said[#said + 1] = s end if after then after() end end,
           ask = function(list, cb) for _, s in ipairs(list) do said[#said + 1] = s end cb(table.remove(answers, 1) == true) end,
           done = function() done.over = true end }, done
end

-- ------- an evolution, waited for in the event
local P = require("src.core.game5.Progression")
local m = mon(495, 17)
p.party = { m }
local got = "none"
local function evolve(found) got = "none" scene = nil game:event(function(g) got = Evolution.run(g, m, found) end) end
local before = m.maxHp
evolve({ id = 496, method = 4, trigger = "level" })
check("the evolution is ours, the event waits in the dark", app == "evolution" and scene ~= nil and got == "none" and game.mode == "fade" and game.blackHold == "black" and theirs.run == 0)
check("by level: it can be stopped", scene.canStop == true and scene.fromName == "Snivy" and scene.toName == "Servine", scene.toName)
local words = table.concat(scene.say("evolving"), " ")
check("the cart's words", words:find("Snivy") and not words:find("[{}]") and table.concat(scene.say("congrats"), " "):find("Servine"), words)
check("a picture each", scene.pic("from").sp == 495 and scene.pic("to").sp == 496)
game:resume() check("a stray press doesn't let the event by", got == "none" and game.mode == "fade")
scene.apply() check("the change is the engine's", m.id == 496 and m.maxHp > before and #scene.before == 6 and scene.after[1] == m.maxHp and scene.after[1] > scene.before[1])
local said = {}
local u, over = ui({}, said) scene.learn(u) check("the moves after", over.over)
scene.finish("evolved")
check("and on with the event, the screen as it was", got == true and game.script == nil and game.blackHold == nil and game.duration == nil)
check("valid for the engine's save", Profile.valid(p, game.field, game.battle) ~= false, select(2, Profile.valid(p, game.field, game.battle)))
-- stopped
m = mon(495, 17) p.party = { m }
evolve({ id = 496, method = 4, trigger = "level" }) scene.finish("stopped") check("stopped: as it was", got == false and m.id == 495)
evolve({ id = 496, method = 8, trigger = "item" }) check("a stone's can't be stopped", scene.canStop == false) scene.abandon() check("taken away: the event isn't left waiting", got == false and game.script == nil)

-- a move after it, four known: forget one, or keep them
local learn
for _, row in ipairs(data:personal(496).learn) do if row.level > 1 then learn = row break end end
local function full() m = mon(495, learn.level, { 1, 2, 3, 4 }) p.party = { m } evolve({ id = 496, method = 4, trigger = "level" }) scene.apply() said = {} end
full() u, over = ui({ true }, said) scene.learn(u)
check("a move forgotten for the new one", m.moves[2].id == learn.id and over.over, table.concat(said, " | "))
check("its words, no codes left in them", #said >= 3 and not table.concat(said):find("[{}]"), table.concat(said, " | ")) scene.finish("evolved")
full() u, over = ui({ false, false, false, true }, said) scene.learn(u) check("or kept, asked twice", m.moves[2].id == 2 and over.over) scene.finish("evolved")
full() slot = nil u, over = ui({ true, true }, said) scene.learn(u) check("the page left without one: kept", m.moves[2].id == 2 and over.over) scene.finish("evolved") slot = 2

-- the game's own
m = mon(495, 17)
on.evolution = false evolve({ id = 496, trigger = "level" }) check("off: the game's", got == "theirs" and scene == nil) on.evolution = true
game.dualScreen = true evolve({ id = 496, trigger = "level" }) check("both screens shown: the game's", got == "theirs") game.dualScreen = nil
busy = true evolve({ id = 496, trigger = "level" }) check("the host busy: the game's", got == "theirs") busy = false

-- ------- a first catch
local Hooks = require("src.mods.DSHooks")
local foe = mon(504, 5)
game.battle.foe, game.battle.result = foe, "caught"
local function fade(isNew, claimed, box)
  scene, got = nil, "none"
  theirs.cover = 0
  Hooks.caught(game.battle, foe, 4, isNew, box, 1, claimed)
  game.mode = "battle"
  game:event(function(g) Scenes.cover(g, "battle", 16) got = g.mode end)
end
fade(true) check("a first catch: its page, the battle behind it", app == "caught" and scene.kind == "dex" and game.cover.view == "battle" and got == "none" and theirs.cover == 0)
check("the page's facts", scene.info.numText == "001" and scene.registered():find("Patrat") and scene.ask()[1]:find("Patrat"))
scene.finish("Scout") check("named, then the battle's own fade", foe.nickname == "Scout" and theirs.cover == 1 and got == "battle" and game.cover == nil, got)
foe.nickname = nil fade(true) scene.finish(false) check("No: no name", foe.nickname == nil and got == "battle")
check("in the party: no box to tell of", scene.pcPages("Scout") == nil)
fade(false) check("one owned before: the page too, its own facts, straight to the question", app == "caught" and scene.kind == "dex" and scene.first == false
  and scene.registered() == nil and scene.facts.levelText == "Lv. 5" and scene.ask()[1]:find("Patrat"))
scene.finish("Again") check("named", foe.nickname == "Again" and got == "battle") foe.nickname = nil
fade(false, nil, 3)
local line = scene.pcPages("Zip")
check("sent to the PC: the cart's line, its new name and its box", line and line[1]:find("^Zip was transferred to Box 3 in someone's PC") ~= nil, line and line[1])
game.player.flags = game.player.flags or {}
local met = game.player.flags[0x96d]
game.player.flags[0x96d] = true line = scene.pcPages(false)
check("once it has her name", line and line[1]:find("Amanita's PC", 1, true) ~= nil, line and line[1])
game.player.flags[0x96d] = met scene.finish(false)
fade(true, "mod") check("another mod took it: nothing", scene == nil and got == "battle")
fade(true) scene.finish(false) scene = nil game:event(function(g) Scenes.cover(g, "battle", 16) end) check("the next battle's fade: nothing", scene == nil)
on.catch = false fade(true) check("off: nothing", scene == nil and got == "battle") on.catch = true
game.battle.result = "win" fade(true) check("not caught after all: nothing", scene == nil and got == "battle")

-- ------- the naming screen
local function nick() scene, got = nil, "none" game.mode = "field" game:event(function(g) got = Story.nickname(g, foe) end) end
nick() check("a nickname: our keyboard, over the field", app == "caught" and scene.kind == "name" and game.cover.view == "field")
scene.finish("Bitey") check("given", got == "Bitey" and theirs.nickname == 0)
nick() scene.finish("  ") check("nothing written: none", got == nil and game.script == nil)
on.catch = false nick() check("off: the game's", got == "theirs") on.catch = true

-- ------- the nurse
local clock = 100
local Services = require("src.core.game5.Services")
local Probe = load("src/gen5/pokecenter.lua")(H, Gd, { now = function() return clock end })
check("watched", Probe.install() == true)
p.party = { mon(495, 20), mon(504, 10), mon(506, 10) }
p.party[1].hp = 3
check("at rest", Probe.active() == false and #Probe.party() == 3 and Probe.read(p.party[1]) == 3 and Probe.type(p.party[1]) ~= nil)
local shownHp = Probe.read(p.party[1])
Services.heal(game)
check("the heal starts it, the team healed by the engine", Probe.active() and p.party[1].hp == p.party[1].maxHp and shownHp == 3)
clock = clock + 1 check("a ball each", Probe.active()) clock = clock + 1 check("and it's done", not Probe.active())

check("nothing failed on the way", #warned == 0, warned[1])
print(bad == 0 and ("gen5_scenes_test: %d checks passed"):format(n) or ("gen5_scenes_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
