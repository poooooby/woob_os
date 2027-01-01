-- The touch battle panel on Black / White (src/gen5/battlepad.lua) over the real cart's own battles: what's asked, what a
-- press does, when it stands aside; the page noted, not drawn.
--   luajit mods/woob_os/tests/gen5_battlepad_test.lua [black|white]  (from the gen1recomp root)
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen5_battlepad_test: skipped (Black isn't imported)") return end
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

-- the pages, noted instead of drawn
local none = function() end
local K = setmetatable({ panelScale = function() return 1 end, PKMN = "\238\128\128", textScale = function() return 1 end, width = function(s, z) return #tostring(s) * z * 0.5 end, R = function() return {} end,
                         upper = string.upper, TYPE = setmetatable({}, { __index = function() return { 1, 2, 3 } end }) }, { __index = function() return none end })
local BV = setmetatable({ SIZE = { foe = { 106, 28 }, mine = { 106, 36 }, slim = { 98, 21 }, trio = { 78, 18 } }, sizeOf = function(m) return m.trio and { 78, 18 } or m.slim and { 98, 21 } or m.foe and { 106, 28 } or { 106, 36 } end, dialogue = { draw = none, hitAt = none }, TYPE = K.TYPE }, { __index = function() return none end })
local finger, m = nil, nil
local V = { draw = function(_, _, _, x) m = x end, hitAt = function() return finger end, inside = function() return finger ~= nil end, flush = none }
-- (WoobleDex's button and marks, stood in for behind the bridge itself: src/ds/power.lua)
local dex = { kind = nil, on = false, n = 1, tera = "FLYING", names = {}, marks = {}, types = {}, cut = false, pressed = 0, cycled = 0, skipped = 0 }
local Power = load("src/ds/power.lua")({ now = function() return clock end, other = function(id) return id == "national_dex_gen3" and { exports = {
  powerButton = { api = 1,
    shown = function() if dex.ready() and dex.kind then return dex.kind, dex.on, dex.n, dex.tera end end,
    toggle = function() dex.pressed = dex.pressed + 1 dex.on = not dex.on game.battle.audio:effect(0x54d) return true end,
    cycle = function() dex.cycled = dex.cycled + 1 dex.kind = "tera" return true end,
    moveName = function(i) if dex.ready() and dex.on and dex.names[i] then return dex.names[i][1], dex.names[i][2] end end,
    host = function(fn) dex.host = fn return true end, scene = function() return dex.cut end,
    skip = function() if not dex.cut then return false end dex.skipped = dex.skipped + 1 dex.cut = false return true end },
  battleHud = { api = 1, mark = function(mon) return dex.marks[mon] end, types = function(mon) return dex.types[mon] end } } } or nil end })
local hooked, let = nil, 0
local function onTop(fn) hooked = fn return function() hooked, let = nil, let + 1 end end
local on, ours, sounds, Bp = { pad = true, ui = false, eff = "detailed" }, {}, {}, nil
local function se(s) ours[#ours + 1] = s end
local Bt = load("src/gen5/battle.lua")(H, Gd, { T = T, inv = { row = function() end }, log = print })
local Bu = load("src/gen5/battleui.lua")(H, Gd, { K = K, T = T, view = BV, now = function() return clock end, weigh = Bt.weigh, on = function() return on.ui end,
  eff = function() return on.eff end, numbers = function() return true end, se = se, power = Power, covered = function() return false end, pad = function() return Bp end,
  log = function(...) print(string.format(...)) end })
Bp = load("src/gen5/battlepad.lua")(H, Gd, { K = K, T = T, view = V, now = function() return clock end, on = function() return on.pad end, eff = function() return on.eff end,
  se = se, power = Power, over = onTop, read = Bu.peek, follow = Bu.follow, log = function(...) print(string.format(...)) end })
local View, Controls = require("src.core.game5.battle.View"), require("src.core.game5.battle.Controls")
local shown, tapsIn = nil, 0
View.draw = function(_, _, _, screen) shown = screen end
Controls.tap = function() tapsIn = tapsIn + 1 end
dex.ready = function() return game.battle.mode == "moves" end
check("wrapped", Bu.wrap() == true)
local b = game.battle
b.game = game
b.audio = setmetatable({ players = false, script = false, effect = function(_, id) sounds[#sounds + 1] = id end }, { __index = function() return none end })
b.view = setmetatable({ battle = b, controls = setmetatable({}, Controls), art = { atlases = {} },
  font = { wrap = function(_, s) return { s } end } }, View)
local VP = { width = 540, height = 1100, gameX = 0, gameY = 200, gameWidth = 540, gameHeight = 405, scale = 540 / 256 }
local function step(k) for _ = 1, k or 1 do clock = clock + 1 / 60 game.time = clock Bu.frame(love.graphics, VP) Bp.frame(love.graphics, VP, clock) end end
local function tap(id)
  finger = id
  Bp.pointer({ phase = "pressed", id = 1, x = 0, y = 0 }) step(4)
  Bp.pointer({ phase = "released", id = 1, x = 0, y = 0 }) step(20)
  finger = nil
end
local function scene() return Bp.state().scene end
local function to()
  for _ = 1, 20000 do
    if b.mode ~= "message" or not b.script then step(30) return b.mode end
    if b.duration == 0 and b.elapsed > 1 then b:press("a") else b:update(1 / 60) end
  end
  return "stuck"
end
local Pt = over("port")(H, Gd, {})
p.party = {}
for _, one in ipairs({ { 497, 60 }, { 25, 40 }, { 448, 55 }, { 635, 60 } }) do Pt.give(p, Pt.make(one[1], one[2], {})) end
local A = p.party[1]
A.moves = { { id = 33, pp = 35 }, { id = 22, pp = 25 }, { id = 89, pp = 10 }, { id = 52, pp = 25 } }
p.party[2].status = 5
local function begin(kind, o) game.mode, game.background = "battle", "battle" b:begin(p, kind, o) end
local function some(k) local t = { name = "Tester", class = 1, id = 1, party = {}, quotes = {}, items = {}, prize = 1, ai = 0, format = 0 } for i = 1, k do t.party[i] = b:mon(74, 5) end return t end

begin("wild", { species = 74, level = 40 }) step(5)
check("up as it starts: words", Bp.isUp() and scene() == "wait")
to()
check("the commands", scene() == "command" and m.labels[1] == "FIGHT" and m.labels[4] == "RUN", scene())
check("the party's Balls, none for a wild one", m.mine[1] == "ok" and m.mine[2] == "hurt" and m.foes == nil and m.sp == 497)
b:draw(1) check("the whole field, not the squeezed one", shown == 1, shown)
b:press("down") step() check("down: RUN, which stands there", b.cursor == 4 and m.sel == 4 and m.focus)
b:press("right") step() check("right: the Pokemon", b.cursor == 3) b:press("up") step() check("up: FIGHT", b.cursor == 1)
b:tap(5, 5) check("the game's own buttons can't be tapped unseen", tapsIn == 0)
sounds, ours = {}, {}
tap(1) check("a tap on FIGHT: the moves", scene() == "moves" and m.nMoves == 4 and m.moves[1].n == Gd.moveName(33) and m.moves[1].pp == "35/35" and m.moves[2].k == 4, scene())
check("not the ring of a controller", m.focus == false)
check("one sound of ours, none of the game's", #ours == 1 and ours[1] == "ui.confirm" and #sounds == 0, #ours .. " " .. #sounds)
b:press("down") b:press("down") step() check("no farther down with nothing there", b.cursor == 3, b.cursor)
tap(9) check("BACK", scene() == "command" and #sounds == 0)
b.stages[A][2] = 6
tap(1) tap(2) check("a move chosen: its turn", b.mode == "message" and scene() == "wait", b.mode)
b.script = coroutine.create(function() b.answer = b:ask("Is this all right?", { 16, 8 }, { 16, 9 }) b:say("Good.") while true do b:choose("commands", 4) b:choose("moves", 4) end end) b:advance() step(20)
check("a question", scene() == "choice" and m.nChoices == 2 and m.choices[1] ~= "", scene())
b:press("right") step() check("right: No", b.cursor == 2 and m.sel == 2) tap(1) check("Yes", b.answer == true and b.mode == "message", tostring(b.answer))
b.elapsed = 9 step() tap(10) to() check("a tap goes on", b.mode == "commands", b.mode)

-- ------- WoobleDex's power-ups
dex.kind = "mega" step(2)
check("no button but in the moves menu", scene() == "command" and m.gim.kind == nil)
tap(1) step(2)
check("Mega Evolution beside BACK, not picked", scene() == "moves" and m.gim.kind == "mega" and not m.gim.on and m.gimWord == "MEGA EVOLVE", m.gimWord)
check("theirs neither drawn nor tapped", dex.host() == true)
do
  local s, k = #sounds, #ours
  tap(11)
  check("a tap on it: R's work, once, with our sound alone", dex.pressed == 1 and m.gim.on and scene() == "moves" and #sounds == s and #ours == k + 1 and ours[#ours] == "ui.toggle", #sounds - s)
end
dex.n = 2 tap(12)
check("the way on to the next", dex.cycled == 1 and m.gim.kind == "tera" and m.gim.n == 2 and m.gim.type == 2 and m.gimWord == "TERA" and ours[#ours] == "ui.option")
dex.kind, dex.names[1] = "z", { "Z-Test", "FAIRY" } step(2)
check("a Z-Move by its own name and type", m.nExtras == 0 and m.moves[1].n == "Z-Test" and m.moves[1].t == 18 and m.moves[2].n ~= "Z-Test", m.moves[1].n)
dex.on = false step(2)
check("not picked: the move again", m.moves[1].n == Gd.moveName(33), m.moves[1].n)
dex.kind, dex.names, dex.n = nil, {}, 1 step(2)
check("nothing to pick: only BACK", m.gim.kind == nil)
tap(9)
-- a cut-in over the window: the panel once more over it, a tap skips it
local mode = b.mode b.mode = "message" step(3)
dex.cut = true Bp.shows(none, b.view, b) step(1)
check("a cut-in: SKIP on it, drawn over the scene", hooked ~= nil and m.cut and m.waiting and scene() == "wait")
do
  local n2, was = 0, V.draw
  V.draw = function(...) n2 = n2 + 1 return was(...) end
  step(1) check("not under it as well", n2 == 0, n2)
  hooked(love.graphics) check("once over it", n2 == 1, n2)
  hooked(love.graphics) check("and once a frame", n2 == 1, n2)
  V.draw = was
end
tap(10) check("a tap skips it, and presses nothing", dex.skipped == 1 and not dex.cut)
clock = clock + 1 if hooked then hooked(love.graphics) end
check("let go once the black has lifted", hooked == nil and let == 1)
step(2) check("and the panel in its own place again", Bp.isUp() and not m.cut)
b.mode = mode step(20)

-- ------- with our battle boxes on too: they leave what's asked to the panel
on.ui = true clock = clock + 1
for _ = 1, 30 do Bu.hide("hud", function() return true end, b) Bu.hide("text", function() return true end, b) step() end
check("their buttons away, their words there", Bu.state().panel == "text" and scene() == "command", Bu.state().panel)
ours = {} tap(1) check("and a press goes once, one sound", scene() == "moves" and #ours == 1 and #sounds == 0, #ours) tap(9) on.ui = false clock = clock + 1

-- ------- the game's own
VP.width, VP.height = 1280, 800 step(40) check("a wide window: the game's", not Bp.isUp()) b:draw(nil) check("its own picture", shown == nil)
VP.width, VP.height = 540, 1100 step(3) check("upright again: ours", Bp.isUp())
b.mode = "bag" step(40) check("the game's Bag: its own", not Bp.isUp()) b.mode = "commands" step(3)
b.tape = { playing = {} } step(40) check("a Battle Video: its own", not Bp.isUp()) b.tape = nil step(3)
game.dualScreen = true step(40) check("both screens: the game's", not Bp.isUp()) game.dualScreen = nil step(3)
on.pad = false step(40) check("the option off", not Bp.isUp()) on.pad = true

-- ------- two against two
begin("trainer", { facilityTrainer = some(2), format = 1 }) to()
check("theirs in Balls too, no Bag in a facility", m.foes and m.foes[2] == "ok" and not m.foes[3] and m.dead[2])
tap(2) check("the Bag stays shut", b.mode == "commands")
tap(1) tap(1)
check("whom", scene() == "target" and m.cols == 2 and m.targets[1].on and m.targets[2].on and m.targets[1].foe and m.targets[1].k == 0.5, scene())
check("ours stand there, the one that aims can't be", m.targets[3].n ~= nil and m.targets[4].n ~= nil and not m.targets[3].on)
local first = m.targets[1].k b:press("b") step(3) tap(1) tap(2)
check("another move tapped: how well that one does", b.mode ~= "target" or m.targets[1].k ~= first, tostring(m.targets[1].k) .. " " .. b.mode)
b:press("b") step(3) tap(1) tap(1)
local at = m.sel b:press(at == 1 and "right" or "left") step() check("the other one", m.sel == 3 - at, m.sel)
tap(1) check("chosen: the second one's turn, with a way back", b.mode == "commands" and b.hero == b.allies[2] and m.canBack)
tap(9) check("and back", b.hero == b.allies[1])

-- ------- three against three
begin("trainer", { facilityTrainer = some(3), format = 2 }) to() tap(1)
check("Shift beside BACK", m.nExtras == 1 and m.extras[1] == "SHIFT", m.nExtras)
b:press("down") b:press("down") step() check("down: on it", b.cursor == 5 and m.sel == 5, b.cursor) b:press("up") check("and up", b.cursor == 3, b.cursor)
tap(1) check("three a side", scene() == "target" and m.cols == 3 and m.targets[1].n and m.targets[3].n and m.targets[6].n)
local far = 0 for i = 1, 3 do if m.targets[i].on then far = far + 1 end end check("only those within reach", far == 2, far)
tap(9) tap(1) tap(5) check("a tap on Shift: the next one's turn", b.mode == "commands" and b.hero == b.allies[2], b.mode)
A.moves[1] = { id = 89, pp = 10 } begin("trainer", { facilityTrainer = some(3), format = 2 }) to() tap(1) tap(1)
local whole = b.whole local first
for i = 1, 6 do if m.targets[i].on and not first then first = i end end
check("a move for all near it: any of them will do", whole and first ~= nil) tap(first) check("chosen", b.hero == b.allies[2], b.mode)

-- ------- a rotation battle
begin("trainer", { facilityTrainer = some(3), format = 3 }) to() tap(1)
check("the two behind, by name", m.nExtras == 2 and m.extras[1] ~= "" and m.extras[2] ~= "")
local front, name = b.allies[1], m.extras[2] tap(6) check("turned: that one's moves", b.mode == "moves" and b.allies[1] ~= front and b:label(b.allies[1]) == name, b.mode)
tap(3) check("whom: the one in front alone", b.mode ~= "target" or m.targets[1].on or m.targets[2].on, b.mode)
check("nothing failed", not Bp.state().failed and not Bu.state().failed)
print(bad == 0 and ("gen5_battlepad_test: %d checks passed"):format(n) or ("gen5_battlepad_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
