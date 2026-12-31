-- The staged scenes on HeartGold / SoulSilver (src/gen4/scenes.lua) with the engine's own evolution rules and the cart's
-- words: what the game hears and in what order, the moves after, a stop, a catch's page answering the nickname, the
-- naming screen for a Pokemon, and everything left to the game. The windows aren't here: their part is played.
--   luajit mods/woob_os/tests/gen4_scenes_test.lua [heartgold|soulsilver]  (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_scenes_test: skipped (HeartGold isn't imported)") return end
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

local Evolution, Roster, Dex = require("src.core.game4.Evolution"), require("src.core.game4.battle.Roster"), require("src.core.game4.Dex")
local Game4, Scene = require("src.core.Game4"), require("src.core.game4.EvolutionScene")
require("src.core.Input").reset = function() end
game.audio.fanfare = function(_, id) sounds[#sounds + 1] = id end
game.audio.stopMusic, game.audio.ambient = function() end, function() end
setmetatable(game, { __index = Game4 })
local own = { play = 0, entry = 0, naming = 0 }
local newScene = Scene.new
Scene.new = function(...) local s = newScene(...) s.thread = nil return s end
local entry0 = Dex.entry
Dex.entry = function() own.entry = own.entry + 1 return { own = true } end
Game4.naming = function() own.naming = own.naming + 1 end
Game4.capture = function() end
local Enc = require("src.core.game4.battle.Encounter")
Enc.nickname = function() own.asked = (own.asked or 0) + 1 end
local opened, up, env, forget = nil, true, { evolution = true, catch = true }, nil
local Sh = { sceneFree = function() return up end, sceneClear = function() end,
             openScene = function(app, s, _, o) if not up then return false end opened = { app = app, job = o.scene, s = s } return true end }
local Sc = load("src/gen4/scenes.lua")(H, Gd, { Sh = Sh, T = T, art = nil, on = function(k) return env[k] end,
  dexInfo = function(sp) return { numText = "#" .. sp } end, log = function(...) print("log", string.format(...)) end,
  facts = function(mon) return { levelText = "Lv. " .. mon.level, rows = {} } end,
  forget = function(record, move, done) forget = { record, move, done } return true end })
Sc.install() Sc.install()

-- (the window: it says each line and answers each question with the next of `yes`)
local said, yes
local function window(list)
  said, yes = {}, list or {}
  local ui, open = {}, false
  function ui.say(pages, cb) for _, w in ipairs(pages) do said[#said + 1] = w end if cb then cb() end end
  function ui.ask(pages, cb) said[#said + 1] = pages[1] .. "?" cb(table.remove(yes, 1) == true) end
  function ui.done() open = true end
  return ui, function() return open end
end
local function make(sp, level, moves)
  local m = { species = sp, level = level, moves = moves, pid = 0x12345678, otId = 1, otSecret = 1, exp = nil, friendship = 70, ivs = { 10, 10, 10, 10, 10, 10 }, evs = { 0, 0, 0, 0, 0, 0 } }
  Roster.recount(cart, m)
  p.party = { m }
  return m
end
local ended
local function evolve(m, to, method, opts) ended, opened = nil, nil Evolution.play(game, cart, p, m, to, method, opts or {}, function(e) ended = e end) end

-- ------- an evolution
local eevee = make(133, 30, { 33, 45 })
local before = { "the battle" }
game.battle = before
evolve(eevee, 134, 7)
check("ours", opened ~= nil and opened.app == "evolution")
check("the game waits on a scene of its kind", game.battle ~= before and game.battle.evolution == true and game.battle.woobOs == true)
local job = opened.job
check("who", job.from == 133 and job.to == 134 and job.toName == "VAPOREON", job.toName)
check("a stone can't be stopped", job.canStop == false)
check("What? ...", job.say("evolving")[1]:find("EEVEE") ~= nil, job.say("evolving")[1])
check("nothing changed yet", eevee.species == 133)
job.apply() job.apply()
check("changed once", eevee.species == 134)
check("in the Pokedex", p.caught["134"] == true)
check("its stats either side", job.after[1] > job.before[1] and #job.after == 6)
local line = table.concat(job.say("congrats"), " ")
check("both names", line:find("EEVEE") and line:find("VAPOREON") and true, line)
local moves0 = Roster.newMoves
Roster.newMoves = function() return { 55 } end
local ui, isDone = window()
job.learn(ui)
check("a move with room for it", eevee.moves[3] == 55 and isDone(), said[1])
check("said so", said[1]:find("VAPOREON") ~= nil and said[1]:find("Water Gun") ~= nil, said[1])
job.finish("evolved") job.finish("evolved")
check("told once, the battle back", ended == true and game.battle == before)

-- ------- a full set
local bulba = make(1, 16, { 33, 45, 73, 22 })
Roster.newMoves = function() return { 75 } end
evolve(bulba, 2, 4, { cancel = true, battle = true })
job = opened.job
check("a level's can be stopped", job.canStop == true and #job.say("evolving") >= 1)
job.apply()
ui, isDone = window({ true })
forget = nil
job.learn(ui)
check("which to forget", forget ~= nil and forget[1] == bulba and forget[2] == 75)
check("not before it's chosen", bulba.moves[2] == 45 and not isDone())
forget[3](2)
check("that one replaced", bulba.moves[2] == 75 and isDone(), bulba.moves[2])
job.finish("evolved")
bulba = make(1, 16, { 33, 45, 73, 22 })
evolve(bulba, 2, 4, { cancel = true })
job = opened.job
job.apply()
ui, isDone = window({ true, false, false, true })
job.learn(ui)
forget[3](nil)
check("none chosen, don't give up, no, give up: kept as it was", isDone() and bulba.moves[1] == 33 and bulba.moves[2] == 45, table.concat(said, " | "))
job.finish("evolved")

-- ------- stopped
bulba = make(1, 16, { 33 })
evolve(bulba, 2, 4, { cancel = true })
check("stopped evolving", opened.job.say("stopped")[1]:find("BULBASAUR") ~= nil)
opened.job.finish("stopped")
check("as it was", ended == false and bulba.species == 1 and game.battle == before)
Roster.newMoves = moves0

-- ------- left to the game
local function games(m, to)
  ended, opened = nil, nil
  Evolution.play(game, cart, p, m, to, 4, {}, function() end)
  local its = opened == nil and game.battle ~= before and not game.battle.woobOs
  game.battle = before
  return its
end
env.evolution = false check("off: the game's", games(bulba, 2)) env.evolution = true
up = false check("the host busy: the game's", games(bulba, 2)) up = true
game.dualScreen = true check("both screens: the game's", games(bulba, 2)) game.dualScreen = nil

-- ------- a catch
local pidgey = make(16, 5, { 33 })
local closed = 0
opened = nil
check("no capture: the game's page", Dex.entry(cart, p, 16, function() end, pidgey).own == true and opened == nil)
game:capture(pidgey, true)
local menu = Dex.entry(cart, p, 16, function() closed = closed + 1 end, pidgey)
check("ours", opened and opened.app == "caught" and menu.woobOs == true)
job = opened.job
check("its page", job.kind == "dex" and job.info.numText == "#16" and job.name == "PIDGEY")
check("the question", #job.ask()[1] > 5, job.ask()[1])
job.finish("Bird") job.finish("Bird")
check("the game goes on once", closed == 1)
check("the answer for the battle", Sc.nickFor() == "Bird")
check("asked again: the game's question", Sc.nickFor() == nil)
game:capture(pidgey, true)
Dex.entry(cart, p, 16, function() end, pidgey)
opened.job.finish(false)
check("no nickname", Sc.nickFor() == false)
game:capture(pidgey, true)
Dex.entry(cart, p, 16, function() end, pidgey)
opened.job.finish("Old")
game:capture(make(19, 3, { 33 }), false)
check("an answer isn't the next one's", Sc.nickFor() == nil)

-- ------- any other catch: the battle's question on the page
do
  local battle = setmetatable({ foe = {} }, { __index = Enc })
  game.battle = battle
  game:capture(pidgey, false)
  local said, nick
  local function after(yes)
    said = yes
    if yes then game:naming("pokemon", pidgey, function(got) nick = got end) end
  end
  opened = nil
  battle:nickname(after)
  check("a repeat catch: our page", opened and opened.app == "caught" and opened.job.kind == "dex" and opened.job.first == false)
  check("its own facts, straight to the question", opened.job.facts.levelText == "Lv. 5" and opened.job.registered() == nil and #opened.job.ask()[1] > 5)
  opened.job.finish("Zip") opened.job.finish("Zip")
  check("the name, no second keyboard", said == true and nick == "Zip" and game.namingScreen == nil and own.naming == 0)
  said, nick = nil, nil
  battle:nickname(after)
  opened.job.finish(false)
  check("No", said == false and nick == nil and game.namingScreen == nil)
  check("in the party: no box to tell of", opened.job.pcPages("Zip") == nil)
  -- (sent to the PC: the battle's words on the page, and not again)
  battle.player, battle.cart = p, cart
  battle.foe.name = "PIDGEY"
  p.activeBox, p.flags = p.activeBox or 1, p.flags or {}
  game:capture(pidgey, false, 1)
  battle:nickname(after)
  local told = opened.job.pcPages("Zip")
  check("the box, with its new name", told and told[1]:find("Zip", 1, true) ~= nil, told and table.concat(told, " / "))
  opened.job.finish("Zip")
  local went = 0
  battle._messages = function() went = went + 100 end
  battle:boxNotice(1, function() went = went + 1 end)
  check("not said again in the battle", went == 1)
  battle:boxNotice(1, function() end)
  check("another time it is", went == 101)
  game:capture(pidgey, false)
  up = false battle:nickname(after) up = true
  check("the host busy: the game's question", own.asked == 1)
  said, nick = nil, "none"
  battle:nickname(after) opened.job.abandon() opened.job.abandon()
  check("taken away: nothing held, the battle told no", game.namingScreen == nil and said == false and nick == "none")
  said = nil
  battle:nickname(after) game.battle = nil opened.job.abandon()
  check("the battle gone: nobody told", said == nil)
  game.battle = battle
  game.battle = nil
end

-- ------- the naming screen
local named = "none"
opened = nil
game:naming("pokemon", pidgey, function(nick) named = nick end)
check("the keyboard", opened and opened.job.kind == "name" and game.namingScreen ~= nil)
opened.job.finish("  ")
check("nothing typed: no nickname", named == nil and game.namingScreen == nil)
game:naming("pokemon", pidgey, function(nick) named = nick end)
opened.job.finish("Wing")
check("told the name", named == "Wing")
named = "none"
game:naming("pokemon", pidgey, function(nick) named = nick end)
opened.job.abandon()
check("taken away: no nickname, the script goes on", named == nil and game.namingScreen == nil)
named = "none"
game:naming("pokemon", pidgey, function(nick) named = nick end)
do
  local was = game.player
  game.player = {}
  opened.job.abandon()
  game.player = was
  check("another game by now: nobody told", named == "none" and game.namingScreen == nil)
end
game:naming("rival", nil, function() end)
check("a person's name: the game's", own.naming == 1)
env.catch = false
game:naming("pokemon", pidgey, function() end)
check("off: the game's", own.naming == 2)
print(bad == 0 and ("gen4_scenes_test: %d checks passed"):format(n) or ("gen4_scenes_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
