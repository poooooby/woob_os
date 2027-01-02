-- The battle UI on HeartGold / SoulSilver (src/gen4/battleui.lua) over the real cart's own battles: what it reads of them, what
-- it hides, where its cursor goes; the page it draws on noted, not drawn.
--   luajit mods/woob_os/tests/gen4_battleui_test.lua [heartgold|soulsilver]  (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_battleui_test: skipped (HeartGold isn't imported)") return end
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

-- the page, noted instead of drawn
local drew = {}
local function note(name) return function(m) drew[name] = m return true end end
local none = function() end
local uiScale = 1
local K = setmetatable({ textScale = function() return 1 end, width = function(s, z) return #tostring(s) * z * 0.5 end, R = function() return {} end,
                         upper = string.upper, panelScale = function() return uiScale end }, { __index = function() return none end })
local V = { SIZE = { foe = { 106, 28 }, mine = { 106, 36 }, slim = { 98, 21 } }, TYPE = setmetatable({}, { __index = function() return { 1, 2, 3 } end }),
            weigh = function(h) h.life, h.fall = 0.5, 0.2 end, mend = none, watch = none, fallen = function(_, k) return math.max(0, math.min(1, k)) end,
            forget = function(m) m.leftAt = nil end, leave = function(m) drew.leave = m return false end, ground = none, flush = none, clear = none,
            box = function(m) drew["box" .. m.id] = m end, bar = function(r) drew[r.foe and "bar2" or "bar1"] = r end,
            menu = note("menu"), stats = note("stats") }
local under
V.hitAt = function() return under end
V.dialogue = { draw = function(_, _, _, m) drew.said = m end, hitAt = function() return under end }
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
local on, cover, tapped = { on = true, eff = "detailed" }, false, {}
V.tell = load("src/apps/battlepad_view.lua")(K, {}, { words = {} }).tell
local Bu = load("src/gen4/battleui.lua")(H, Gd, { K = K, T = T, view = V, now = function() return clock end, text = Gd.text,
  on = function() return on.on end, eff = function() return on.eff end, numbers = function() return true end,
  back = function() return backWord end,
  se = function(s) tapped[#tapped + 1] = s end, covered = function() return cover end, away = function() return gone end, power = Power, log = function(...) print(string.format(...)) end })
check("wrapped", Bu.wrap() == true)
local Battle = require("src.core.game4.battle.Battle")
local View, Animation = require("src.core.game4.battle.View"), require("src.core.game4.battle.Animation")
local VP = { width = 1280, height = 800, gameX = 128, gameY = 16, gameWidth = 1024, gameHeight = 768, scale = 4 }
local yes = function() return true end
local hud, foot
local function draw(b, dt)
  clock = clock + (dt or 1 / 60)
  for k in pairs(drew) do drew[k] = nil end
  hud, foot = Bu.hide("hud", yes, b), Bu.hide("text", yes, b)
  return Bu.frame(love.graphics, VP)
end
local function run(b, s) for _ = 1, math.floor(s * 60) do b:update(1 / 60) draw(b) end end
local function ready(b) for _ = 1, 4000 do if b.phase == "choose" and not b.anim then break end b:update(1 / 60) if not b.anim and b.phase ~= "choose" then b:keypressed("z") end end run(b, 0.4) end
local function words(p) local out = {} for _, l in ipairs(p.lines) do out[#out + 1] = l.runs[1] and l.runs[1].cum[l.n] or "" end return table.concat(out, " ") end
local function tap(id, b)
  under = id
  local took = Bu.pointer({ phase = "pressed", id = 1, x = 1, y = 1 })
  Bu.pointer({ phase = "released", id = 1, x = 1, y = 1 })
  clock = clock + 0.1 draw(b) clock = clock + 0.3 draw(b)
  return took
end
for _, m in ipairs(p.party) do m.hp = nil end
p.party[1].moves, p.party[1].pp = { 33, 52, 15, 91 }, {}
local gfx = setmetatable({ font = nil }, { __index = quiet })
game.hud = { font = nil, message = none, window = none, corner = quiet }
game.world.weather = nil

-- ------- a wild one
local b = Battle.new(cart, p, 74, 12, none)
b.game, b.audio, b.hud, b.animated = game, game.audio, game.hud, true
game.battle = b
b:_choose()
draw(b) check("not before a frame of ours is drawn", hud == true) draw(b)
check("the game's boxes and foot are hidden", hud == false and foot == false)
check("ours are up", Bu.isUp() and not Bu.state().failed)
check("both boxes", drew.box0 and drew.box1, tostring(drew.box0) .. tostring(drew.box1))
check("the foe's name, level, types", drew.box1.name == Gd.speciesName(74) and drew.box1.lv == 12 and drew.box1.nTypes == 2, drew.box1.name)
check("the commands at once", drew.menu and drew.menu.kind == "command" and b.menu == "command")
check("in the cart's words", drew.menu.labels[1] == "FIGHT" and drew.menu.labels[2] == "BAG" and drew.menu.labels[3]:find("MON") and drew.menu.labels[4] == "RUN", table.concat(drew.menu.labels, "|"))
check("a menu's up", Bu.menuUp() == true)
-- (the player's UI scale: bigger or smaller, in the corner it was)
do
  local function at(k)
    uiScale = k draw(b)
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

-- ------- WoobleDex's power-ups
check("nothing become: no mark, its own types", drew.box0.mark == nil and drew.box0.wear == nil)
dex.marks[b.ally], dex.types[b.ally] = { label = "MEGA" }, { "FIRE", "DRAGON" } clock = clock + 0.25 draw(b)
check("Mega Evolved: the mark, its types now, its look", drew.box0.mark == "MEGA" and drew.box0.nTypes == 2 and drew.box0.types[1] == 10 and drew.box0.types[2] == 16 and drew.box0.wear == "mega", drew.box0.mark)
check("only it", drew.box1.mark == nil)
dex.marks[b.ally] = { label = "TERA", type = "FLYING" } clock = clock + 0.25 draw(b)
check("Terastallized: that one type", drew.box0.mark == "TERA" and drew.box0.nTypes == 1 and drew.box0.types[1] == 2 and drew.box0.wear == "tera")
dex.marks[b.ally], dex.types[b.ally] = nil, nil clock = clock + 1 draw(b) draw(b)
check("and itself again", drew.box0.mark == nil and drew.box0.wear == nil and drew.box0.nTypes >= 1)
check("the button is ours while we're up", dex.host == nil or dex.host() == true)
tap(1, b)
check("the moves, nothing beside them", drew.menu.kind == "moves" and drew.menu.gim.kind == nil)
dex.kind = "mega" draw(b)
check("Mega Evolution beside them, in two lines", drew.menu.gim.kind == "mega" and not drew.menu.gim.on and drew.menu.gimLines[1] == "MEGA" and drew.menu.gimLines[2] == "EVOLVE", drew.menu.gimWord)
check("theirs neither drawn nor tapped", dex.host() == true)
do
  local k, at = #tapped, b.cursor
  tap(11, b)
  check("a tap on it: R's work, one sound, the move as it was", dex.pressed == 1 and drew.menu.gim.on and #tapped == k + 1 and tapped[#tapped] == "ui.toggle" and b.cursor == at and drew.menu.kind == "moves")
end
tap(12, b) check("the way on to the next", drew.menu.gim.kind == "tera" and tapped[#tapped] == "ui.option")
dex.names[1] = { "Z-Test", "FAIRY" } draw(b)
check("a Z-Move by its own name and type", drew.menu.moves[1].name == "Z-Test" and drew.menu.moves[1].type == 18 and drew.menu.moves[2].name ~= "Z-Test")
check("and nothing of its strength, the others' as they are", drew.menu.moves[1].class == nil and drew.menu.moves[1].power == nil and drew.menu.moves[2].class ~= nil)
dex.on = false draw(b) check("not picked: the move again", drew.menu.moves[1].name ~= "Z-Test")
-- (Galar Rising's Dynamax: among WoobleDex's kinds with both, its own button without)
do
  local X = { on = {}, look = {} }
  local asks, host, picked = 0, nil, false
  gal = { dynamaxButton = { api = 2, active = function(m) return X.on[m] ~= nil end, shown = function() asks = asks + 1 return true end,
    picked = function() return picked end, toggle = function() picked = not picked return true end, host = function(f) host = f end }, _test = { gen4Dmax = X } }
  clock = clock + 1.1
  dex.kind, dex.on, dex.names = "dynamax", true, {}
  local moves = b.moves
  b.moves = {}
  for i, m in ipairs(moves) do local c = {} for k, v in pairs(m) do c[k] = v end b.moves[i] = c end
  b.moves[1].mrMax, b.moves[1].name = {}, "Max Test"
  draw(b) draw(b)
  local v = drew.menu.moves
  check("Dynamax: its word, the Max Moves by name", drew.menu.gim.kind == "dynamax" and drew.menu.gimWord == "DYNAMAX" and drew.menu.gimLines[2] == nil
    and v[1].name == "Max Test" and v[2].name ~= "Max Test" and v[2].name ~= "", v[1].name)
  b.moves = moves
  dex.kind, dex.on = nil, false
  X.on[b.ally] = {} clock = clock + 0.25 draw(b)
  check("Dynamaxed: the mark, its look", drew.box0.mark == "DYNAMAX" and drew.box0.wear == "dynamax", drew.box0.mark)
  X.on[b.ally] = { gmax = {} } clock = clock + 0.25 draw(b)
  check("a Gigantamax", drew.box0.mark == "G-MAX" and drew.box0.wear == "dynamax", drew.box0.mark)
  X.on[b.ally] = nil clock = clock + 0.25 draw(b)
  check("over: itself", drew.box0.mark == nil and drew.box0.wear == nil)
  X.look.scene = { t = 0.1 }
  for _ = 1, 4 do clock = clock + 0.1 draw(b) end
  check("its cut-in: nothing of ours over it, still up", drew.box0 == nil and drew.box1 == nil and drew.menu == nil and Bu.isUp())
  check("not skipped by the press that began it", Power.skip() == true and not X.look.scene.skip)
  X.look.scene.t = 1 Power.skip() check("a tap skips it", X.look.scene.skip == true)
  X.look.scene = nil
  for _ = 1, 5 do clock = clock + 0.1 draw(b) end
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
dex.cut, dex.kind, dex.names = false, nil, {} draw(b)
check("a B to press: no Back key", drew.menu.kind == "moves" and drew.menu.back == nil)
backWord = "BACK" draw(b)
check("only the screen: one beside the moves", drew.menu.back == "BACK")
tapped = {}
check("a tap on it: the commands again", tap(9, b) == true and b.menu == "command" and drew.menu.kind == "command", b.menu)
check("none there, in our sound", drew.menu.back == nil and #tapped == 1 and tapped[1] == "ui.back", table.concat(tapped, " "))
backWord = nil
b:keypressed("z") draw(b) check("the moves again", b.menu == "moves" and drew.menu.kind == "moves")
b:keypressed("x") draw(b) check("back to the commands", b.menu == "command" and drew.menu.kind == "command")
tapped = {}
b:keypressed("down") draw(b) check("down: POKeMON", b.cursor == 4 and drew.menu.sel == 3)
b:keypressed("right") draw(b) check("right: RUN", b.cursor == 3 and drew.menu.sel == 4)
b:keypressed("right") check("no farther", b.cursor == 3)
b:keypressed("up") draw(b) check("up: the Bag", b.cursor == 2 and drew.menu.sel == 2)
b:keypressed("left") check("left: FIGHT", b.cursor == 1)
check("steps in our sound, none of the game's", #tapped == 4 and tapped[1] == "ui.move" and #sounds == 0, #tapped .. " " .. #sounds)
b:keypressed("z") draw(b)
check("the moves", drew.menu and drew.menu.kind == "moves" and drew.menu.n == 4 and tapped[#tapped] == "ui.confirm")
local v = drew.menu.moves
check("their names, PP and match-ups", v[1].name == Gd.moveName(33) and v[1].pp:find("^PP %d+/%d+$") and v[1].eff == 0.5 and v[2].eff == 0.5 and v[4].eff == 2 and v[4].effWord == "2×", v[1].name .. " " .. tostring(v[1].eff) .. " " .. tostring(v[4].eff))
for i = 1, 4 do
  local mv = b.moves[i]
  check("what it is: " .. v[i].name, v[i].class == mv.category and v[i].power == (mv.category ~= 2 and (mv.power > 1 and tostring(mv.power) or "—") or nil)
    and v[i].acc == (mv.accuracy > 0 and mv.accuracy .. "%" or mv.category ~= 2 and "—" or nil), tostring(v[i].class) .. " " .. tostring(v[i].power) .. " " .. tostring(v[i].acc))
end
for _ = 1, 4 do b:keypressed("down") end check("never on the game's CANCEL", b.cursor == 3)
b:keypressed("x") draw(b) check("B: the commands", b.menu == "command" and tapped[#tapped] == "ui.back")
on.eff = "limited" clock = clock + 1 b.menu, b.cursor = "moves", 1 p.caught["74"], p.seen["74"] = nil, nil draw(b)
check("Limited: not one that's never been met", drew.menu.moves[4].eff == nil)
on.eff = "off" clock = clock + 1 draw(b) check("Off: none", drew.menu.moves[4].eff == nil) on.eff = "detailed" clock = clock + 1
b.ally.volatile.disabled = b.moves[2].key b.ally.pp[b.moves[1].key] = 3 draw(b)
check("a move that can't be used", drew.menu.moves[2].off == true and not drew.menu.moves[1].off) b.ally.volatile.disabled = nil
b.menu, b.cursor = "command", 1 draw(b)
check("a tap: FIGHT", tap(1, b) == true and b.menu == "moves", b.menu)

-- ------- a hit
b.ally.pp[b.moves[1].key] = 30
b.random = function(n) return math.ceil(n / 2) end
Bu.on("battle.damage_dealt", { target = b.foe, damage = 5, move = { type = 10 }, typeMult = 20, crit = true })
local was = b.foe.hp
b.phase = "action" b.message = "GEODUDE\nwas hit!" b.timer = nil
b.foe.hp = was - 5
b.anim = { kind = "move", mon = b.ally, frame = 0, length = 90, clouds = {}, sounds = {}, flickers = { 10 }, bars = { [b.foe] = { before = was, after = was - 5, at = 26, frames = 5, step = 1 } } }
draw(b) check("before the flash: whole", drew.box1.hp == was and not drew.box1.hit)
b.anim.frame = 11 draw(b) draw(b)
local h = drew.box1.hit
check("at the flash, not the bar", h and h.n == 5 and h.crit and h.eff == 20 and h.fx == "fire" and h.early, h and h.fx)
check("super effective, said", h and h.word == T("touch.super"))
clock = clock + 0.3 b.anim.frame = 40 draw(b) draw(b) check("down by five, once", math.abs(drew.box1.hp - (was - 5)) < 0.01 and not (drew.box1.hitNow and drew.box1.hitNow.n ~= 5), drew.box1.hp)
check("what's said", drew.said and words(drew.said.text) == "GEODUDE was hit!" and not drew.menu, drew.said and words(drew.said.text))
b.anim = nil
b.message, b.printer = "It cost $50.", { ends = {}, elapsed = 3, visible = 4, previous = nil } draw(b)
check("typed as the game types", drew.said.shown == 4 and not drew.said.arrow and words(drew.said.text) == "It cost ₽50.")
b.printer = nil draw(b) check("then it waits", drew.said.arrow == true)

-- ------- a question
b:_choose() local said b:_options(940, function(a) said = a end) draw(b)
check("a question's answers", drew.said and drew.said.nChoices == 2 and drew.said.choices[1] == "Yes" and drew.said.choices[2] == "No" and drew.said.sel == 1, drew.said and tostring(drew.said.choices[1]))
b:keypressed("down") draw(b) check("down: No", drew.said.sel == 2) b:keypressed("z") check("answered", said == false)

-- ------- a level's numbers, the parties' Balls
local L, G = require("src.core.game4.battle.LevelWindow"), require("src.core.game4.battle.Gauge")
local old, new = { maxHp = 20, attack = 5, defense = 5, specialAttack = 5, specialDefense = 5, speed = 5, level = 9 },
  { maxHp = 23, attack = 6, defense = 7, specialAttack = 6, specialDefense = 6, speed = 8, level = 10 }
b.phase, b.message, b.levelWindow = "action", "Up!", setmetatable({ old = old, new = new }, L)
draw(b) check("how much each went up", drew.stats and drew.stats[1].n == 3 and drew.stats[1].plus and drew.stats.lv == 10)
b.levelWindow.totals = true draw(b) check("then what they are", drew.stats[1].n == 23 and not drew.stats[1].plus) b.levelWindow = nil
G.show(b, 2, 0) draw(b) check("a side's Balls", drew.bar2 and #drew.bar2.balls == 6) b.gauges = nil

-- ------- the caught mark: other mods answer it, and an answer may cost them something, so not every frame
do
  local ok, DS = pcall(require, "src.mods.DSHooks")
  if ok and type(DS) == "table" and DS.markerVisible then
    b:_choose() b.menu, b.cursor = "command", 1
    local real, had, asked, says = DS.markerVisible, b.familiar, 0, false
    b.familiar = true
    DS.markerVisible = function() asked = asked + 1 return says end
    for _ = 1, 60 do draw(b) end
    check("the caught mark: asked a few times a second", asked >= 3 and asked <= 6, asked)
    check("as they say", not drew.box1.caught) says = true clock = clock + 0.3 draw(b) check("either way", drew.box1.caught == true, drew.box1.caught)
    DS.markerVisible, b.familiar = real, had
    clock = clock + 0.3 draw(b)
  end
end

-- ------- a panel of the game's: nothing of ours, but under a window of ours
b:_choose() b.menu, b.cursor = "command", 2 b.panel = { page = "bag" } draw(b)
check("the game's Bag: its own", not drew.box0 and not drew.menu)
cover = true draw(b) check("under ours: the battle", drew.box0 and drew.menu) cover, b.panel = false, nil

-- ------- the game's own after all
game.dualScreen = true draw(b) check("both screens shown: the game's", hud == true and foot == true and not drew.box0) game.dualScreen = nil
stack:push({}) draw(b) check("something over it: the game's", hud == true) stack:pop()
on.on = false clock = clock + 1 draw(b) check("the option off: the game's", hud == true) on.on = true clock = clock + 1
for _ = 1, 40 do Bu.hide("hud", yes, b) end check("none of our frames: the game's again", Bu.hide("hud", yes, b) == true) Bu.rest() draw(b) check("and ours once there are", hud == false)

-- (the menu asked for is up on Kanto Gear's screen: the battle alone on this one, the option on or off)
do
  local on0, cover0 = on.on, cover
  cover = true
  for _, o in ipairs({ true, false }) do
    on.on, gone, clock = o, true, clock + 1
    draw(b)
    check("on the Gear's screen: no commands here, Battle UI " .. (o and "on" or "off"), foot == false and drew.menu == nil)
    check("its boxes " .. (o and "ours" or "the game's"), hud == not o and (drew.box0 ~= nil) == o)
  end
  gone = false draw(b) check("back: the game's own, the option off", foot == true)
  on.on, cover, clock = on0, cover0, clock + 1
  draw(b) check("and ours, on", foot == false and drew.menu ~= nil)
end
-- (another mod shows the commands itself -- Kanto Gear, on its own screen -- and ours aren't drawn a second time: the hooks
-- are wrapped outermost, or its answer would never be heard)
do
  local no = function() return false end
  draw(b) check("the commands ours", foot == false and drew.menu ~= nil)
  Bu.rest() clock = clock + 1
  for _ = 1, 3 do
    clock = clock + 1 / 60 for k in pairs(drew) do drew[k] = nil end
    hud, foot = Bu.hide("hud", yes, b), Bu.hide("text", no, b)
    Bu.frame(love.graphics, VP)
  end
  check("another mod's commands: ours left out, the boxes stay", foot == false and hud == false and drew.box0 ~= nil and drew.menu == nil, tostring(drew.box0) .. " " .. tostring(drew.menu))
  local f = io.open(ROOT .. "src/ds/main.lua", "rb") local src = f:read("*a") f:close()
  check("asked last of all", src:find('hide("hud", nxt, b, ...) end, 1100)', 1, true) and src:find('hide("text", nxt, b, ...) end, 1100)', 1, true))
  Bu.rest() draw(b)
end

-- ------- fainted: its box goes
draw(b) b.foe.hp = 0 b.fell = { [b.foe] = b.time } draw(b) check("a fainted one's box leaves", drew.leave and drew.leave.id == 1 and not drew.box1) b.fell = nil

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
  d:_choose() draw(d)
  check("four boxes", drew.box0 and drew.box1 and drew.box2 and drew.box3 and drew.box1.slim, id)
  check("a run of the battle before is forgotten", drew.box1.mon == d.foes[1])
  d.moves = d.ally.moves d.menu, d.cursor = "moves", 1 d:keypressed("z") draw(d)
  check("whom a move is for", d.menu == "target" and (drew.box1.aim or drew.box3.aim) and not drew.box0.aim, d.menu)
  local four = drew.menu and drew.menu.targets or {}
  check("its own page", drew.menu and drew.menu.kind == "target" and four[1].on and four[2].on and not four[3].on, drew.menu and drew.menu.kind)
  check("as they stand", four[2].n == Gd.monName(d.foes[1]) and four[1].n == Gd.monName(d.foes[2]) and four[1].foe and not four[4].foe)
  check("its key lit is its box", drew.menu.sel == (drew.box3.aim and 1 or 2), drew.menu.sel)
  local at = d.cursor d:keypressed(at == 4 and "right" or "left") draw(d) check("the other one", d.cursor ~= at and (drew.box1.aim ~= drew.box3.aim))
  d:keypressed("down") d:keypressed("down") check("never on CANCEL there", d.cursor ~= 5)
  backWord = "BACK" draw(d) check("aiming by touch: a Back key too", drew.menu.back == "BACK")
  check("a tap on it: the move put back", tap(9, d) == true and d.menu == "moves", d.menu)
  backWord = nil
  -- (the game's own lower screen, out of sight: no tap beside ours reaches it)
  local cur = d.cursor for _, at in ipairs({ { 60, 60 }, { 380, 60 }, { 60, 240 }, { 380, 240 } }) do d:mousepressed(at[1], at[2], 1) end
  check("a tap on the scene picks no move", d.menu == "moves" and d.cursor == cur, d.menu)
  d:keypressed("z") draw(d) check("aimed again", d.menu == "target", d.menu)
  for _, at in ipairs({ { 60, 60 }, { 380, 60 }, { 60, 240 }, { 380, 240 } }) do d:mousepressed(at[1], at[2], 1) end
  check("nor whom it's for", d.menu == "target", d.menu)
  tap(3, d) check("itself: nothing", d.menu == "target" and d.commandSlot ~= 2, d.menu)
  under = nil local r = Bu.state().boxes[3].rect
  check("a tap on its box", Bu.pointer({ phase = "pressed", id = 2, x = r[1] + 5, y = r[2] + 5 }) == true)
  Bu.pointer({ phase = "released", id = 2, x = r[1] + 5, y = r[2] + 5 }) clock = clock + 0.1 draw(d)
  check("is chosen", d.menu ~= "target" or d.commandSlot == 2, d.menu)
else check("a double battle to try", false) end

-- ------- the Safari Zone
local Safari = require("src.core.game4.battle.Safari")
local s = Safari.new(cart, p, 74, 12, none)
s.game, s.audio, s.hud, s.animated = game, game.audio, game.hud, true
game.battle = s s.safari.boxAt = -5 s:_choose() draw(s)
check("the Safari Zone's box and keys", drew.box0 and drew.box0.balls and drew.menu and drew.menu.safari and drew.menu.labels[1] == "BALL" and drew.menu.labels[3] == "MUD", drew.menu and table.concat(drew.menu.labels, "|"))
s:keypressed("down") check("down: MUD", s.cursor == 4)

-- ------- the last Ball (src/lastball.lua, its rules in lastball_test.lua): what this engine's battle answers
do
  local I = require("src.core.game4.Inventory")
  local kept = {}
  local Lb = load("src/lastball.lua")(load("src/gen4/lastball.lua")(H, Gd, { place = Bu.placeOf }), { on = yes, now = function() return clock end,
    save = { get = function(_, k) return kept[k] end, set = function(_, k, v2) kept[k] = v2 end }, log = function(...) print(string.format(...)) end })
  check("SELECT wrapped", Lb.wrap() == true)
  for _, k in ipairs({ 1, 2, 3, 4 }) do local had = I.count(p, k) if had > 0 then I.remove(p, k, had) end end
  I.add(p, 1, 1) I.add(p, 3, 2) I.add(p, 4, 12)
  local function later() clock = clock + 1 return Lb.offer() end
  check("none in the Safari Zone", later() == nil)
  local w = Battle.new(cart, p, 74, 12, none)
  w.game, w.audio, w.hud, w.animated = game, game.audio, game.hud, true
  game.battle = w w:_choose() w.anim, w.transition = nil, nil
  local of = later()
  check("a wild battle's commands: a Ball of the Bag's, no Master Ball", of ~= nil and of.id ~= Gd.key(1) and I.count(p, Gd.num(of.id)) == of.count and of.odds ~= nil, of and of.id)
  Lb.thrown({ ball = "POKE_BALL" }) Lb.thrown({ ball = 4 })
  check("the last one thrown after that", later().id == Gd.key(4) and Lb.offer().count == 12, Lb.offer().id)
  Lb.thrown({ ball = 1 }) check("a Master Ball isn't remembered", later().id == Gd.key(4))
  w.menu = "field" check("the question's page too", later() ~= nil)
  w.menu = "moves" check("none on the moves", later() == nil) w.menu = "command"
  local was = w.contest w.contest = {} check("none in the Bug-Catching Contest", later() == nil) w.contest = was
  was = w.trainer w.trainer = {} check("none against a trainer", later() == nil) w.trainer = was
  local _, _, _, top = load("src/gen4/lastball.lua")(H, Gd, { place = function() return { x = 0, y = 0, s = 1 } end }).spot(VP)
  w.menu = "field"
  local _, _, _, low = load("src/gen4/lastball.lua")(H, Gd, { place = function() return { x = 0, y = 0, s = 1 } end }).spot(VP)
  check("each page its own spot, inside the picture", top ~= low and top[2] < 40 and low[2] > 140 and top[1] + top[3] <= 256 and low[2] + low[4] <= 192)
  w.menu = "command" later()
  w:keypressed("select")
  check("SELECT: thrown", w.phase ~= "choose" or w.anim ~= nil, w.phase)
  check("one fewer", I.count(p, 4) == 11, I.count(p, 4))
  check("nothing failed", not Lb.state().failed)
  game.battle = s s.anim = nil
end

-- ------- one mistake of ours: the game's own for good
V.box = function() error("oops") end
local real = print print = none draw(s) print = real
check("a failure: the game's own", Bu.state().failed and Bu.hide("hud", yes, s) == true)
game.battle = nil
print(bad == 0 and ("gen4_battleui_test: %d checks passed"):format(n) or ("gen4_battleui_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
