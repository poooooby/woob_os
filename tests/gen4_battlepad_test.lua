-- The touch battle panel on HeartGold / SoulSilver (src/gen4/battlepad.lua) over the real cart's own battles: what's asked, what a
-- press does, when it stands aside; the page noted, not drawn.
--   luajit mods/woob_os/tests/gen4_battlepad_test.lua [heartgold|soulsilver]  (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_battlepad_test: skipped (HeartGold isn't imported)") return end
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

-- the pages, noted instead of drawn
local none = function() end
local K = setmetatable({ textScale = function() return 1 end, width = function(s, z) return #tostring(s) * z * 0.5 end, R = function() return {} end,
                         upper = string.upper, TYPE = setmetatable({}, { __index = function() return { 1, 2, 3 } end }) }, { __index = function() return none end })
local BV = setmetatable({ SIZE = { foe = { 106, 28 }, mine = { 106, 36 }, slim = { 98, 21 } }, dialogue = { draw = none, hitAt = none }, TYPE = K.TYPE }, { __index = function() return none end })
local finger, m = nil, nil
local V = { draw = function(_, _, _, x) m = x end, hitAt = function() return finger end, inside = function() return finger ~= nil end, flush = none }
local on, sounds2, Bp = { pad = true, ui = false, eff = "detailed" }, {}, nil
local function se(s) sounds2[#sounds2 + 1] = s end
local Bu = load("src/gen4/battleui.lua")(H, Gd, { K = K, T = T, view = BV, now = function() return clock end, text = Gd.text, on = function() return on.ui end,
  eff = function() return on.eff end, numbers = function() return true end, se = se, covered = function() return false end, pad = function() return Bp end,
  log = function(...) print(string.format(...)) end })
Bp = load("src/gen4/battlepad.lua")(H, Gd, { K = K, T = T, view = V, now = function() return clock end, on = function() return on.pad end, eff = function() return on.eff end,
  se = se, read = Bu.peek, follow = Bu.follow, log = function(...) print(string.format(...)) end })
check("wrapped", Bu.wrap() == true)
local Battle, View = require("src.core.game4.battle.Battle"), require("src.core.game4.battle.View")
local VP = { width = 540, height = 1100, gameX = 0, gameY = 200, gameWidth = 540, gameHeight = 405, scale = 540 / 256 }
local function step(k) for _ = 1, k or 1 do clock = clock + 1 / 60 Bu.frame(love.graphics, VP) Bp.frame(love.graphics, VP, clock) end end
local function tap(id)
  finger = id
  Bp.pointer({ phase = "pressed", id = 1, x = 0, y = 0 }) step(4)
  Bp.pointer({ phase = "released", id = 1, x = 0, y = 0 }) step(20)
  finger = nil
end
local function scene() return Bp.state().scene end

local b = Battle.new(cart, p, 74, 12, function() end)
b.game, b.audio, b.hud, b.animated = game, game.audio, game.hud, true
game.battle, b.trainerPose, b.playerPose, b.anim, b.gauges = b, nil, nil, nil, nil
b.phase, b.message = "action", "Hello!" step(5)
check("up as it starts: words to tap on", Bp.isUp() and scene() == "wait")
b:_choose() step(30)
check("the commands", scene() == "command" and m.labels[1] == "FIGHT" and m.labels[2] == "BAG" and m.labels[4] == "RUN", m.labels and table.concat(m.labels, " "))
check("the party's Balls, none for a wild one", m.mine[1] == "ok" and m.foes == nil)
do
  local seen
  Bp.shows(function(x) seen = x.menu end, b)
  check("its field drawn, not its lower screen, for the draw alone", seen == "field" and b.menu == "command", tostring(seen))
end
b:keypressed("down") step() check("down: RUN, which stands there", b.cursor == 3 and m.sel == 4)
b:keypressed("right") step() check("right: the Pokemon", b.cursor == 4 or b.cursor == 3)
b:keypressed("up") step() check("up: FIGHT", b.cursor == 1 and m.sel == 1 and m.focus)
tap(1)
check("a tap on FIGHT: the moves", scene() == "moves" and m.nMoves == #b.moves and m.moves[1].n ~= "" and not m.moves[1].pp:find("PP"), scene())
check("not the ring of a controller", m.focus == false)
check("one sound of ours, none of the game's", sounds2[#sounds2] == "ui.confirm" and #sounds == 0, #sounds)
tap(9) check("BACK", scene() == "command")
tap(1)
b.ally.pp[b.moves[1].key] = 0 step(40)
check("no PP left: seen", m.moves[1].empty == true)
tap(1)
check("chosen all the same: the game refuses", (b.emptyPP or b.phase == "choose") and b.phase == "choose")
do
  local said
  Bp.shows(function(x) said = x.message end, b)
  check("and what it says is over the field", b.emptyPP == nil or said == Gd.text(197, 823), tostring(said))
end
b.emptyPP = nil b.ally.pp[b.moves[1].key] = 10 step(40)
tap(1) check("a move chosen: its turn", b.phase ~= "choose" and scene() == "wait", b.phase)
b.anim = nil b:_choose() local said b:_options(940, function(a) said = a end) step(20)
check("a question", scene() == "choice" and m.nChoices == 2 and m.choices[1] == "Yes")
b:keypressed("right") step() check("right: No", b.cursor == 2 and m.sel == 2)
tap(1) check("Yes", said == true)

-- ------- with our battle boxes on too: they leave what's asked to the panel
on.ui = true clock = clock + 1 b:_choose()
for _ = 1, 30 do Bu.hide("hud", function() return true end, b) Bu.hide("text", function() return true end, b) step() end
check("their buttons away, their words there", Bu.state().panel == "text" and Bu.state().asking == false and scene() == "command", Bu.state().panel)
tap(1) check("and a press goes once", scene() == "moves")
on.ui = false

-- ------- the game's own
VP.width, VP.height = 1280, 800 step(40) check("a wide window: the game's", not Bp.isUp()) VP.width, VP.height = 540, 1100 step(3) check("upright again: ours", Bp.isUp())
b.panel = { page = "bag" } step(40) check("the game's Bag: its own", not Bp.isUp()) b.panel = nil step(3)
b.tutorialMode = true step(40) check("a lesson: its own", not Bp.isUp()) b.tutorialMode = nil step(3)
game.dualScreen = true step(40) check("both screens: the game's", not Bp.isUp()) game.dualScreen = nil step(3)
on.pad = false step(40) check("the option off", not Bp.isUp()) on.pad = true

-- ------- two against two
local Tr, id = require("src.core.game4.battle.Trainer"), nil
for k = 31, 700 do
  local ok, d = pcall(Tr.isDouble, cart, k)
  if ok and d then local ok2, t = pcall(Tr.load, cart, p, k) if ok2 and t and #t.party >= 2 then id = k break end end
end
local one, two = p.party[1], {}
for k, v2 in pairs(one) do two[k] = v2 end
two.pid, two.moves, two.pp, two.hp, one.hp = (tonumber(one.pid) or 1) + 7, { 33, 52 }, {}, nil, nil
p.party[2] = two
require("src.core.game4.battle.Roster").prepare(cart, p)
if id then
  local d = Battle.trainer(cart, p, id, none)
  d.game, d.audio, d.hud, d.animated = game, game.audio, game.hud, true
  game.battle, d.trainerPose, d.playerPose, d.anim, d.gauges = d, nil, nil, nil, nil
  d:_choose() step(30)
  check("theirs are in Balls too, HP by START", m.foes ~= nil and m.aux == "HP")
  d.moves = d.ally.moves
  tap(1) tap(1)
  check("whom", d.menu == "target" and scene() == "target" and m.targets[1].on and m.targets[2].on and m.targets[1].foe, d.menu)
  check("they stand as in the battle", m.targets[2].n == Gd.monName(d.foes[1]) and m.targets[1].n == Gd.monName(d.foes[2]))
  local at = m.sel d:keypressed(at % 2 == 1 and "right" or "left") step() check("the other one", m.sel ~= at and m.sel <= 2)
  tap(1) check("chosen: the second one's turn, or the turn", d.commandSlot == 2 or d.phase ~= "choose")
else check("a double battle to try", false) end

local Safari = require("src.core.game4.battle.Safari")
local s = Safari.new(cart, p, 74, 12, none)
s.game, s.audio, s.hud, s.animated = game, game.audio, game.hud, true
game.battle = s s.safari.boxAt = -5 s:_choose() step(30)
check("the Safari Zone's own commands", scene() == "command" and m.labels[1] == "BALL" and m.balls == false and m.sp == nil, m.labels[1])
check("nothing failed", not Bp.state().failed)
print(bad == 0 and ("gen4_battlepad_test: %d checks passed"):format(n) or ("gen4_battlepad_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
