-- The battle UI on Black / White (src/gen5/battleui.lua) over the real cart's own battles: what it reads of them, what it
-- hides, where its cursor goes; the page it draws on noted, not drawn.
--   luajit mods/woob_os/tests/gen5_battleui_test.lua [black|white]  (from the gen1recomp root)
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen5_battleui_test: skipped (Black isn't imported)") return end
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

-- the page, noted instead of drawn
local drew = {}
local function note(name) return function(m) drew[name] = m return true end end
local none = function() end
local uiScale = 1
local K = setmetatable({ textScale = function() return 1 end, width = function(s, z) return #tostring(s) * z * 0.5 end, R = function() return {} end,
                         upper = string.upper, panelScale = function() return uiScale end }, { __index = function() return none end })
local V = { SIZE = { foe = { 106, 28 }, mine = { 106, 36 }, slim = { 98, 21 }, trio = { 78, 18 } }, sizeOf = function(m) return m.trio and { 78, 18 } or m.slim and { 98, 21 } or m.foe and { 106, 28 } or { 106, 36 } end, TYPE = setmetatable({}, { __index = function() return { 1, 2, 3 } end }),
            weigh = function(h) h.life, h.fall = 0.5, 0.2 end, mend = none, watch = none, fallen = function(_, k) return math.max(0, math.min(1, k)) end,
            forget = function(m) m.leftAt = nil end, leave = function(m) drew.leave = m return false end, ground = none, flush = none, clear = none,
            box = function(m) drew["box" .. m.id] = m end, bar = function(r) drew[r.foe and "bar2" or "bar1"] = r end,
            menu = note("menu"), stats = note("stats") }
local under
V.hitAt = function() return under end
V.dialogue = { draw = function(_, _, _, m) drew.said = m end, hitAt = function() return under end }
K.PKMN = "\238\128\128"
local Bt = load("src/gen5/battle.lua")(H, Gd, { T = T, inv = { row = function() end }, log = print })
-- (WoobleDex's button and marks, stood in for behind the bridge itself: src/ds/power.lua)
local gal
local dex = { n = 1, marks = {}, types = {}, names = {}, pressed = 0 }
local Power = load("src/ds/power.lua")({ now = function() return clock end, other = function(id) if id == "max_raids" then return gal and { exports = gal } or nil end return { exports = {
  powerButton = { api = 1, shown = function() if dex.kind then return dex.kind, dex.on == true, dex.n, dex.tera end end,
    toggle = function() dex.pressed, dex.on = dex.pressed + 1, not dex.on return true end, cycle = function() dex.kind = "tera" return true end,
    moveName = function(i) if dex.on and dex.names[i] then return dex.names[i][1], dex.names[i][2] end end,
    host = function(fn) dex.host = fn return true end, scene = function() return dex.cut == true end, skip = function() return false end },
  battleHud = { api = 1, mark = function(mon) return dex.marks[mon] end, types = function(mon) return dex.types[mon] end } } } end })
local gone, backWord = false, nil
local on, cover, tapped, sounds = { on = true, eff = "detailed" }, false, {}, {}
V.tell = load("src/apps/battlepad_view.lua")(K, {}, { words = {} }).tell
local Bu = load("src/gen5/battleui.lua")(H, Gd, { K = K, T = T, view = V, now = function() return clock end, weigh = Bt.weigh,
  on = function() return on.on end, eff = function() return on.eff end, numbers = function() return true end,
  back = function() return backWord end,
  se = function(s) tapped[#tapped + 1] = s end, covered = function() return cover end, away = function() return gone end, power = Power, log = function(...) print(string.format(...)) end })
-- (its pictures: only who asked for the upper screen's)
local View, Controls = require("src.core.game5.battle.View"), require("src.core.game5.battle.Controls")
local shown, balls, tapsIn = nil, 0, 0
View.draw = function(_, _, _, screen) shown = screen end
Controls.trainerBalls = function() balls = balls + 1 end
Controls.tap = function() tapsIn = tapsIn + 1 end
check("wrapped", Bu.wrap() == true)
local b = game.battle
-- (the engine's event, as the mod gets it)
require("src.mods.DSHooks").damageDealt = function(_, _, target, move, damage, crit, factor)
  Bu.on("battle.damage_dealt", { target = target, move = move, damage = damage, crit = crit, typeMult = math.floor(factor * 10) })
end
b.game = game
b.audio = { players = false, script = false, effect = function(_, id) sounds[#sounds + 1] = id end, cry = function() end, play = function() end, update = function() end }
setmetatable(b.audio, { __index = function() return function() return nil end end })
b.view = setmetatable({ battle = b, controls = setmetatable({}, Controls), art = { atlases = {} },
  font = { wrap = function(_, s) local out = {} for l in (s .. "\n"):gmatch("(.-)\n") do out[#out + 1] = l end return out end } }, View)
local VP = { width = 1280, height = 800, gameX = 128, gameY = 16, gameWidth = 1024, gameHeight = 768, scale = 4 }
local yes = function() return true end
local hud, foot
local function draw(dt)
  clock = clock + (dt or 1 / 60)
  game.time = clock
  for k in pairs(drew) do drew[k] = nil end
  hud, foot = Bu.hide("hud", yes, b), Bu.hide("text", yes, b)
  return Bu.frame(love.graphics, VP)
end
local function words(p) local out = {} for _, l in ipairs(p.lines) do out[#out + 1] = l.runs[1] and l.runs[1].cum[l.n] or "" end return table.concat(out, " ") end
local function to(answer, each)
  for _ = 1, 20000 do
    if b.mode == "done" or not b.script then return "done" end
    if b.mode == "message" then
      if each and each() then return "stopped" end
      if b.duration == 0 and b.elapsed > 1 then b:press("a") else b:update(1 / 60) if each then draw() end end
    elseif b.mode == "ask" and answer then b:advance(answer)
    else return b.mode end
  end
  return "stuck"
end
local function tap(id)
  under = id
  local took = Bu.pointer({ phase = "pressed", id = 1, x = 1, y = 1 })
  Bu.pointer({ phase = "released", id = 1, x = 1, y = 1 })
  clock = clock + 0.1 draw() clock = clock + 0.3 draw()
  return took
end
local Pt = over("port")(H, Gd, {})
p.party = {}
for _, one in ipairs({ { 497, 60 }, { 25, 40 }, { 448, 55 }, { 635, 60 } }) do Pt.give(p, Pt.make(one[1], one[2], {})) end
local A, B2 = p.party[1], p.party[2]
A.moves = { { id = 33, pp = 35 }, { id = 22, pp = 25 }, { id = 89, pp = 10 }, { id = 52, pp = 25 } }
p.nationalDex = true
local function begin(kind, o)
  game.mode, game.background = "battle", "battle"
  for _, m in ipairs(p.party) do m.hp, m.status = m.maxHp, nil end
  b:begin(p, kind, o)
end

-- ------- a wild one
begin("wild", { species = 74, level = 12 })
draw() draw()
check("the game's boxes and foot are hidden", hud == false and foot == false)
check("before it's there: no box of it", not drew.box1 and not drew.box0)
local slid, typing
to(nil, function()
  if drew.box1 and drew.box1.dx and drew.box1.dx < 0 then slid = true end
  if drew.said and drew.said.shown > 0 and drew.said.shown < 8 then typing = true end
end)
check("they slide in", slid) check("typed as the game types", typing)
draw()
check("ours are up", Bu.isUp() and not Bu.state().failed)
check("both boxes", drew.box0 and drew.box1, b.mode)
check("the foe's name, level, types", drew.box1.name == Gd.speciesName(74) and drew.box1.lv == 12 and drew.box1.nTypes == 2 and drew.box1.types[1] == 5, drew.box1.name)
check("ours: HP, EXP", drew.box0.hp == A.maxHp and drew.box0.max == A.maxHp and drew.box0.exp ~= nil and drew.box1.exp == nil)
check("the commands", drew.menu and drew.menu.kind == "command" and drew.menu.labels[1] == "FIGHT" and drew.menu.labels[4] == "RUN", b.mode)
-- (the menu asked for is up on Kanto Gear's screen: the battle alone on this one, the option on or off)
do
  local on0, cover0 = on.on, cover
  cover = true
  for _, o in ipairs({ true, false }) do
    on.on, gone, clock = o, true, clock + 1
    draw()
    check("on the Gear's screen: no commands here, Battle UI " .. (o and "on" or "off"), foot == false and drew.menu == nil)
    check("its boxes " .. (o and "ours" or "the game's"), hud == not o and (drew.box0 ~= nil) == o)
  end
  gone = false draw() check("back: the game's own, the option off", foot == true)
  on.on, cover, clock = on0, cover0, clock + 1
  draw() check("and ours, on", foot == false and drew.menu ~= nil)
end
-- (another mod shows the commands itself -- Kanto Gear, on its own screen -- and ours aren't drawn a second time: the hooks
-- are wrapped outermost, or its answer would never be heard)
do
  local no = function() return false end
  draw() check("the commands ours", foot == false and drew.menu ~= nil)
  Bu.rest() clock = clock + 1
  for _ = 1, 3 do
    clock = clock + 1 / 60 for k in pairs(drew) do drew[k] = nil end
    hud, foot = Bu.hide("hud", yes, b), Bu.hide("text", no, b)
    Bu.frame(love.graphics, VP)
  end
  check("another mod's commands: ours left out, the boxes stay", foot == false and hud == false and drew.box0 ~= nil and drew.menu == nil, tostring(drew.box0) .. " " .. tostring(drew.menu))
  local f = io.open(ROOT .. "src/ds/main.lua", "rb") local src = f:read("*a") f:close()
  check("asked last of all", src:find('hide("hud", nxt, b, ...) end, 1100)', 1, true) and src:find('hide("text", nxt, b, ...) end, 1100)', 1, true))
  Bu.rest() draw()
end
check("what it asks", table.concat(drew.menu.ask, " "):find(b:label(A), 1, true) ~= nil, table.concat(drew.menu.ask, " "))
check("the first button counts", b.showCursor == true) check("a menu's up", Bu.menuUp() == true)
-- (the player's UI scale: bigger or smaller, in the corner it was)
do
  local function at(k)
    uiScale = k draw()
    local f, m = Bu.state().boxes[1].rect, Bu.state().boxes[0].rect
    return { f[1], f[2], f[3], m[1] + m[3], m[2] + m[4], m[3] }
  end
  local n, l, s = at(1), at(1.16), at(0.87)
  at(1)
  check("UI Scale: Large, Small", math.abs(l[3] / n[3] - 1.16) < 0.001 and math.abs(l[6] / n[6] - 1.16) < 0.001 and math.abs(s[6] / n[6] - 0.87) < 0.001)
  -- (its margins go with it: a unit or so)
  local u = n[3] / 106
  local far = 0
  for _, i in ipairs({ 1, 2, 4, 5 }) do far = math.max(far, math.abs(l[i] - n[i]) / u, math.abs(s[i] - n[i]) / u) end
  check("each in its own corner", far < 1.6, far)
end
-- (the caught mark is other mods' to answer, and Kanto Gear's answer made 13 KB: not asked every frame)
do
  local ok, DS = pcall(require, "src.mods.DSHooks")
  if ok and type(DS) == "table" and DS.markerVisible then
    local real, asked, says, had = DS.markerVisible, 0, false, p.caught["74"]
    p.caught["74"] = true
    DS.markerVisible = function() asked = asked + 1 return says end
    for _ = 1, 60 do draw() end
    check("the caught mark: asked a few times a second", asked >= 3 and asked <= 6, asked)
    check("and as they say", not drew.box1.caught) says = true clock = clock + 0.3 draw() check("either way", drew.box1.caught == true, drew.box1.caught)
    DS.markerVisible, p.caught["74"] = real, had
    clock = clock + 0.3 draw()
  end
end
b:draw(1) check("the whole field while it asks", shown == 1, shown)
tapped, sounds = {}, {}
b:press("down") draw() check("down: Pokemon", b.cursor == 3 and drew.menu.sel == 3)
b:press("right") draw() check("right: Run", b.cursor == 4) b:press("right") check("no farther", b.cursor == 4)
b:press("up") check("up: the Bag", b.cursor == 2) b:press("left") check("left: Fight", b.cursor == 1)
check("steps in our sound, none of the game's", #tapped == 4 and tapped[1] == "ui.move" and #sounds == 0, #tapped .. " " .. #sounds)
b:press("a") draw()
check("the moves", drew.menu and drew.menu.kind == "moves" and drew.menu.n == 4 and tapped[#tapped] == "ui.confirm" and #sounds == 0, b.mode)
local v = drew.menu.moves
check("their names, PP and match-ups", v[1].name == Gd.moveName(33) and v[1].pp == "PP 35/35" and v[1].eff == 0.5 and v[2].eff == 4 and v[2].effWord == "4×" and v[3].eff == 2 and v[4].type == 10, v[1].pp .. " " .. tostring(v[1].eff) .. " " .. tostring(v[2].eff) .. " " .. tostring(v[3].eff))
check("what each is", v[1].class == 0 and v[1].power == "50" and v[1].acc == "100%" and v[4].class == 1, tostring(v[1].class) .. " " .. tostring(v[1].power) .. " " .. tostring(v[4].class))
for i = 1, 4 do
  local mv = b:move(b.hero.moves[i].id)
  check("its class by the game's: " .. v[i].name, v[i].class == (mv.category == 0 and 2 or mv.category - 1) and (v[i].acc == nil or v[i].acc == "—" or v[i].acc == mv.accuracy .. "%"))
end
for _ = 1, 4 do b:press("down") end check("no farther than the last", b.cursor == 3)
on.eff = "limited" clock = clock + 1 p.caught["74"], p.seen["74"] = nil, nil draw()
check("Limited: not one that's never been met", drew.menu.moves[2].eff == nil)
on.eff = "off" clock = clock + 1 draw() check("Off: none", drew.menu.moves[2].eff == nil) on.eff = "detailed" clock = clock + 1
draw() b:press("b") draw() check("B: the commands", b.mode == "commands" and tapped[#tapped] == "ui.back", b.mode .. " " .. tostring(tapped[#tapped]))
b:tap(5, 5) check("its own buttons can't be tapped unseen", tapsIn == 0)

-- ------- WoobleDex's power-ups
check("nothing become: no mark, its own types", drew.box0.mark == nil and drew.box0.wear == nil)
dex.marks[b.hero], dex.types[b.hero] = { label = "MEGA" }, { "FIRE", "DRAGON" } clock = clock + 0.25 draw()
check("Mega Evolved: the mark, its types now, its look", drew.box0.mark == "MEGA" and drew.box0.nTypes == 2 and drew.box0.types[1] == 10 and drew.box0.types[2] == 16 and drew.box0.wear == "mega", drew.box0.mark)
check("only it", drew.box1.mark == nil)
dex.marks[b.hero] = { label = "TERA", type = "FLYING" } clock = clock + 0.25 draw()
check("Terastallized: that one type", drew.box0.mark == "TERA" and drew.box0.nTypes == 1 and drew.box0.types[1] == 2 and drew.box0.wear == "tera")
dex.marks[b.hero], dex.types[b.hero] = nil, nil clock = clock + 1 draw() draw()
check("and itself again", drew.box0.mark == nil and drew.box0.wear == nil and drew.box0.nTypes >= 1)
check("the button is ours while we're up", dex.host == nil or dex.host() == true)
tap(1)
check("the moves, nothing beside them", drew.menu.kind == "moves" and drew.menu.gim.kind == nil)
dex.kind = "mega" draw()
check("Mega Evolution beside them, in two lines", drew.menu.gim.kind == "mega" and not drew.menu.gim.on and drew.menu.gimLines[1] == "MEGA" and drew.menu.gimLines[2] == "EVOLVE", drew.menu.gimWord)
check("theirs neither drawn nor tapped", dex.host() == true)
do
  local k, at = #tapped, b.cursor
  tap(11)
  check("a tap on it: R's work, one sound, the move as it was", dex.pressed == 1 and drew.menu.gim.on and #tapped == k + 1 and tapped[#tapped] == "ui.toggle" and b.cursor == at and drew.menu.kind == "moves")
end
tap(12) check("the way on to the next", drew.menu.gim.kind == "tera" and tapped[#tapped] == "ui.option")
dex.names[1] = { "Z-Test", "FAIRY" } draw()
check("a Z-Move by its own name and type", drew.menu.moves[1].name == "Z-Test" and drew.menu.moves[1].type == 18 and drew.menu.moves[2].name ~= "Z-Test")
check("and nothing of its strength", drew.menu.moves[1].class == nil and drew.menu.moves[2].class ~= nil)
dex.on = false draw() check("not picked: the move again", drew.menu.moves[1].name ~= "Z-Test")
-- (Galar Rising's Dynamax: among WoobleDex's kinds with both, its own button without)
do
  local X = { on = {}, look = {} }
  local asks, host, picked = 0, nil, false
  gal = { dynamaxButton = { api = 2, active = function(m) return X.on[m] ~= nil end, shown = function() asks = asks + 1 return true end,
    picked = function() return picked end, toggle = function() picked = not picked return true end, host = function(f) host = f end }, _test = { gen4Dmax = X } }
  clock = clock + 1.1
  dex.kind, dex.on, dex.names = "dynamax", true, {}
  X.going = function(_, m) return m == b.hero end
  X.maxOf = function(_, _, id) return id == b.hero.moves[1].id and { name = "Max Test" } or nil end
  draw() draw()
  local v = drew.menu.moves
  check("Dynamax: its word, the Max Moves by name", drew.menu.gim.kind == "dynamax" and drew.menu.gimWord == "DYNAMAX" and drew.menu.gimLines[2] == nil
    and v[1].name == "Max Test" and v[2].name ~= "Max Test" and v[2].name ~= "", v[1].name)
  X.going = function() return false end
  dex.kind, dex.on = nil, false
  X.on[b.hero] = {} clock = clock + 0.25 draw()
  check("Dynamaxed: the mark, its look", drew.box0.mark == "DYNAMAX" and drew.box0.wear == "dynamax", drew.box0.mark)
  X.on[b.hero] = { gmax = {} } clock = clock + 0.25 draw()
  check("a Gigantamax", drew.box0.mark == "G-MAX" and drew.box0.wear == "dynamax", drew.box0.mark)
  X.on[b.hero] = nil clock = clock + 0.25 draw()
  check("over: itself", drew.box0.mark == nil and drew.box0.wear == nil)
  X.look.scene = { t = 0.1 }
  for _ = 1, 4 do clock = clock + 0.1 draw() end
  check("its cut-in: nothing of ours over it, still up", drew.box0 == nil and drew.box1 == nil and drew.menu == nil and Bu.isUp())
  check("not skipped by the press that began it", Power.skip() == true and not X.look.scene.skip)
  X.look.scene.t = 1 Power.skip() check("a tap skips it", X.look.scene.skip == true)
  X.look.scene = nil
  for _ = 1, 5 do clock = clock + 0.1 draw() end
  check("and all of it back", drew.box0 ~= nil and drew.box1 ~= nil and drew.menu ~= nil and Power.clear() == 1)

  local P = load("src/ds/power.lua")({ now = function() return clock end, other = function(id) return id == "max_raids" and { exports = gal } or nil end })
  P.hosting(function() return true end)
  local out = {}
  asks = 0
  for _ = 1, 9 do P.read(out, 1) end
  check("WoobleDex away: Dynamax alone, asked now and then", out.kind == "dynamax" and out.n == 1 and out.on == false and asks == 1 and host() == true, asks)
  P.keyed({ game = { input = { wasPressed = function(_, k) return k == "r" end } } }) P.read(out, 1)
  check("R is ours to do then", out.on == true)
  P.keyed({ game = { input = { wasPressed = function() return false end } } }) P.read(out, 1)
  check("only R", out.on == true)
  Power.keyed({ game = { input = { wasPressed = function() return true end } } })
  check("with WoobleDex it's WoobleDex's", picked == true)
  gal = nil
end
dex.cut = true under = 1
check("a cut-in: a tap isn't ours", Bu.pointer({ phase = "pressed", id = 1, x = 1, y = 1 }) == nil)
dex.cut, dex.kind, dex.names = false, nil, {} draw()
check("a B to press: no Back key", drew.menu.kind == "moves" and drew.menu.back == nil)
backWord = "BACK" draw()
check("only the screen: one beside the moves", drew.menu.back == "BACK")
tapped = {}
check("a tap on it: the commands again", tap(9) == true and b.mode == "commands" and drew.menu.kind == "command", b.mode)
check("none there, in our sound", drew.menu.back == nil and #tapped == 1 and tapped[1] == "ui.back", table.concat(tapped, " "))
backWord = nil
check("the moves again", tap(1) == true and b.mode == "moves", b.mode)
b:press("b") draw() check("back to the commands", b.mode == "commands" and drew.menu.kind == "command")
check("a tap: Fight", tap(1) == true and b.mode == "moves", b.mode)

-- ------- a hit
local was, hit, hid, low = b.foe.hp, nil, nil, nil
b.stages[A][2] = 6
check("a tap: Vine Whip", tap(2) == true and b.mode == "message", b.mode)
check("what's said", drew.said ~= nil and not drew.menu)
to(1, function()
  local box = drew.box1
  local e = b.effect
  if e and e.kind == "hit" and e.target == b.foe then
    if not box and b.elapsed > 0.3 and Bu.state().boxes[1].vis == 0 then hid = true end
    if box and box.hit then hit = hit or { n = box.hit.n, fx = box.hit.fx, eff = box.hit.eff, word = box.hit.word } end
  end
  if drew.leave then low = drew.leave.id return true end
end)
check("the boxes clear while the move plays", hid)
check("the hit: how much, its kind, how it did", hit and hit.n > 0 and hit.fx == "leaf" and hit.eff == 40 and hit.word == T("touch.super"), hit and tostring(hit.n) .. " " .. tostring(hit.fx) .. " " .. tostring(hit.eff))
check("fainted: its box goes", low == 1, low)

-- ------- a condition, stages, one that isn't knocked out ; a level's numbers
begin("wild", { species = 143, level = 40 }) to()
b.foe.status = 5 b.stages[b.foe][3] = -2 b.stages[A][2] = 1 draw()
check("poisoned, its Defense down", drew.box1.cond == 2 and drew.box1.nChips == 1 and drew.box1.chips[1].text == "DEF 0.5x" and not drew.box1.chips[1].up, drew.box1.nChips)
check("ours up", drew.box0.nChips == 1 and drew.box0.chips[1].text == "ATK 1.5x", drew.box0.chips[1].text)
b.script = coroutine.create(function()
  b:say("Up!", { kind = "stats", values = { 3, 1, 2, 5, 4, 6 }, page = 16, target = A })
  b:say("Up!", { kind = "stats", values = { 103, 81, 72, 65, 54, 46 }, page = 17, target = A })
  b.answer = b:ask("Is this all right?", { 16, 8 }, { 16, 9 })
  b:choose("bag", 1)
  b:choose("commands", 4)
end)
b:advance() draw()
check("how much each went up", drew.stats and drew.stats[1].n == 3 and drew.stats[1].plus and drew.stats[4].n == 4 and drew.stats[6].n == 5 and drew.stats.lv == A.level, drew.stats and drew.stats[4].n)
check("and it waits", drew.said and drew.said.arrow == true)
check("a tap on the box goes on", tap("box") == true and b.effect.page == 17, b.mode) draw() check("then what they are", drew.stats and drew.stats[1].n == 103 and not drew.stats[1].plus)
b:press("a") draw() check("a question's answers", b.mode == "ask" and drew.said and drew.said.nChoices == 2 and drew.said.sel == 1, drew.said and table.concat(drew.said.choices, "|"))
b:press("down") draw() check("down: No", drew.said.sel == 2) b:press("a") check("answered", b.answer == false)
-- its Bag: nothing of ours, but under a window of ours
check("the game's Bag", b.mode == "bag") draw() check("its own", not drew.box0 and not drew.menu) b:draw(1) check("drawn as it is", shown == nil)
cover = true draw() b:draw(1) check("under ours: the battle", drew.box0 and shown == 1) cover = false b:advance(nil)
-- ------- a long line rolls
b.script = coroutine.create(function() b:say("One\nTwo\nThree") b:choose("commands", 4) end) b:advance() b.elapsed = 9 draw()
check("three lines: the last two", words(drew.said.text) == "Two Three", words(drew.said.text)) b:advance()

b.script = coroutine.create(function() b:say("\226\146\134\226\146\135 Trainer") b:choose("commands", 4) end) b:advance() b.elapsed = 9 draw()
check("the small PkMn is ours", words(drew.said.text) == K.PKMN .. " Trainer", words(drew.said.text)) b:advance()
-- ------- the game's own after all
game.dualScreen = true draw() check("both screens shown: the game's", hud == true and foot == true and not drew.box0) game.dualScreen = nil
stack:push({}) draw() check("something over it: the game's", hud == true) stack:pop()
on.on = false clock = clock + 1 draw() check("the option off: the game's", hud == true) on.on = true clock = clock + 1
b.tape = { playing = {} } draw() check("a Battle Video: the game's", hud == true) b.tape = nil
for _ = 1, 40 do Bu.hide("hud", yes, b) end check("none of our frames: the game's again", Bu.hide("hud", yes, b) == true) Bu.rest() draw() check("and ours once there are", hud == false)

-- ------- more than one a side
local function some(n, dex) local t = { name = "Tester", class = 1, id = 1, party = {}, quotes = {}, items = {}, prize = 1, ai = 0, format = 0 } for i = 1, n do t.party[i] = b:mon(dex or 74, 5) end return t end
local seenBalls
begin("trainer", { facilityTrainer = some(2), format = 1 }) balls = 0 b.view.controls:trainerBalls(b)
to(nil, function() if drew.bar2 then seenBalls = #drew.bar2.balls end end)
check("the parties' Balls are ours", seenBalls == 6 and balls == 0, tostring(seenBalls) .. " " .. balls) draw()
check("two against two: four boxes", drew.box0 and drew.box1 and drew.box2 and drew.box3 and not drew.box4 and drew.box1.slim and drew.box0.exp == nil)
check("no Bag in a facility", drew.menu.dead[2] == true)
b:advance(1) draw() check("the same on both: shown", drew.menu.moves[2].eff == 4, drew.menu.moves[2].eff)
b:press("a") draw()
check("whom a move is for, its own page", b.mode == "target" and drew.menu and drew.menu.kind == "target" and drew.menu.cols == 2, b.mode)
local four = drew.menu.targets
check("as they stand", four[1].on and four[2].on and four[1].foe and not four[3].on and four[3].n and four[4].n and four[1].mon ~= four[2].mon)
local function aims() local s = "" for i = 0, 5 do if drew["box" .. i] and drew["box" .. i].aim then s = s .. i end end return s end
local one = aims() check("one of them", #one == 1, one)
b:press("left") b:press("left") draw() local two = aims() b:press("right") draw() check("the other", aims() ~= two or two ~= one, one .. two .. aims())
backWord = "BACK" draw() check("aiming by touch: a Back key too", b.mode == "target" and drew.menu.back == "BACK", b.mode)
check("a tap on it: the commands, as the game's own B has it", tap(9) == true and b.mode == "commands", b.mode)
backWord = nil b:advance(1) draw() b.cursor = 1 draw() tap(2)
check("a move tapped: how well that one does", b.mode == "target" and drew.menu.targets[1].k == 4 and drew.menu.targets[1].word == "4×", b.mode .. " " .. tostring(drew.menu and drew.menu.targets[1].k))
do
  local at = drew.menu.sel == 1 and 2 or 1
  local mon = drew.menu.targets[at].mon
  b:press(at == 1 and "left" or "right") draw()
  check("the buttons go where they point", drew.menu.sel == at and b.picks[b.cursor] == mon, drew.menu.sel)
  tap(3) check("itself: nothing", b.mode == "target", b.mode)
end
b:press("b") draw() b:advance(1) draw() b:press("a") draw() check("aimed again", b.mode == "target", b.mode)
under = nil draw() local r = Bu.state().boxes[3].rect
check("a tap on its box", Bu.pointer({ phase = "pressed", id = 2, x = r[1] + 5, y = r[2] + 5 }) == true)
local foe3 = Bu.state().boxes[3].mon
Bu.pointer({ phase = "released", id = 2, x = r[1] + 5, y = r[2] + 5 }) clock = clock + 0.1 draw()
check("is chosen, and the next one asked", b.mode == "commands" and b.hero == b.allies[2], b.mode) draw()
check("who may go back", drew.menu.labels[4] == "BACK", drew.menu.labels[4])

begin("trainer", { facilityTrainer = some(3), format = 2 }) to() draw()
check("three against three: six boxes", drew.box0 and drew.box1 and drew.box2 and drew.box3 and drew.box4 and drew.box5, b.mode)
local ys = {} for i = 0, 5 do ys[i] = Bu.state().boxes[i].rect end
check("none over another", ys[1][2] + ys[1][4] <= ys[3][2] and ys[3][2] + ys[3][4] <= ys[5][2] and ys[0][2] + ys[0][4] <= ys[2][2] and ys[2][2] + ys[2][4] <= ys[4][2])
uiScale = 1.16 draw()
check("nor at Large", ys[1][2] + ys[1][4] <= ys[3][2] and ys[3][2] + ys[3][4] <= ys[5][2] and ys[0][2] + ys[0][4] <= ys[2][2] and ys[2][2] + ys[2][4] <= ys[4][2] and ys[1][2] >= 0)
uiScale = 1 draw()
check("narrow, and seen through", drew.box1.trio and drew.box0.trio and not drew.box0.foe and math.abs(ys[1][3] / ys[1][4] - 78 / 18) < 0.1, ys[1][3] / ys[1][4])
b:advance(1) draw() check("Shift beside the moves", drew.menu.nExtras == 1 and drew.menu.extras[1] == "SHIFT", drew.menu.nExtras)
b:press("right") b:press("right") check("right, right: on it", b.cursor == 5, b.cursor) b:press("left") check("and back", b.cursor == 2, b.cursor)
b.cursor = 5 b:press("a") draw() check("a step: the next one's turn", b.mode == "commands" and b.hero == b.allies[2], b.mode)
b:advance(1) draw() check("the middle one can't", drew.menu.nExtras == 0)
b:press("a") draw()
do
  local there = 0 for i = 1, 6 do if drew.menu.targets[i].n then there = there + 1 end end
  check("three a side: six places", b.mode == "target" and drew.menu.kind == "target" and drew.menu.cols == 3 and there == 6, b.mode .. " " .. there)
end
b:press("b") draw()

begin("trainer", { facilityTrainer = some(3), format = 3 }) to() draw()
check("a rotation battle: six, those behind dimmed", drew.box2 and not drew.box2.dim and drew.box0.dim and drew.box4.dim, b.mode)
b:advance(1) draw() check("the two behind, by name", drew.menu.nExtras == 2 and drew.menu.extras[1] ~= "" and drew.menu.extras[2] ~= "", table.concat(drew.menu.extras, "|"))
local front, name = b.allies[1], drew.menu.extras[1] b.cursor = 5 b:press("a") draw()
check("turned: that one in front, its own moves", b.mode == "moves" and b.allies[1] ~= front and b:label(b.allies[1]) == name, b.mode)

-- ------- the last Ball (src/lastball.lua, its rules in lastball_test.lua): what this engine's battle answers
do
  local I = require("src.core.game5.Inventory")
  local kept, port = {}, load("src/gen5/lastball.lua")(H, Gd, { place = Bu.placeOf })
  local heard = {}
  local Lb = load("src/lastball.lua")(port, { on = yes, now = function() return clock end, se = function(s) heard[#heard + 1] = s end,
    save = { get = function(_, k) return kept[k] end, set = function(_, k, v2) kept[k] = v2 end }, log = function(...) print(string.format(...)) end })
  check("SELECT wrapped", Lb.wrap() == true)
  local function later() clock = clock + 1 return Lb.offer() end
  check("none against a trainer", later() == nil)
  p.inventory = {} p.balls = 12 I.add(p, 1, 1) I.add(p, 3, 2)
  begin("wild", { species = 74, level = 12 }) to()
  local of = later()
  check("a wild battle's commands: a Ball of the Bag's, no Master Ball", b.mode == "commands" and of ~= nil and of.id ~= Gd.key(1) and of.count > 0 and of.odds ~= nil, of and of.id)
  Lb.thrown({ ball = 4 })
  check("the last one thrown after that", later().id == Gd.key(4) and Lb.offer().count == port.count(b, Gd.key(4)), Lb.offer().id)
  Lb.thrown({ ball = 1 }) check("a Master Ball isn't remembered", later().id == Gd.key(4))
  b:advance(1) check("none on the moves", b.mode == "moves" and later() == nil, b.mode) b:press("b")
  check("back: there", b.mode == "commands" and later() ~= nil, b.mode)
  local had = port.count(b, Gd.key(4))
  b:press("select")
  check("SELECT: thrown, no Bag left open", b.mode ~= "bag" and b.mode ~= "commands", b.mode)
  to()
  check("one fewer", port.count(b, Gd.key(4)) == had - 1, port.count(b, Gd.key(4)))
  check("nothing failed", not Lb.state().failed)
end

-- ------- one mistake of ours: the game's own for good
V.box = function() error("oops") end
local real = print print = none draw() print = real
check("a failure: the game's own", Bu.state().failed and Bu.hide("hud", yes, b) == true)
print(bad == 0 and ("gen5_battleui_test: %d checks passed"):format(n) or ("gen5_battleui_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
