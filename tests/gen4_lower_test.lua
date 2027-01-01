-- The player's second screen on HeartGold / SoulSilver (src/ds/lower.lua over the engine's own src/core/ds/Companion.lua):
-- whose picture is sent and how often, where a finger lands, what gives it back to the game ; the menu there while it isn't
-- open (src/gen4/startpad.lua) ; the name typed on it (src/ds/namepad.lua).
--   luajit mods/woob_os/tests/gen4_lower_test.lua [heartgold|soulsilver]  (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_lower_test: skipped (HeartGold isn't imported)") return end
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
local g = { made = {}, scales = {} }
local G = setmetatable({}, { __index = function() return quiet end })
function G.newCanvas(w, h, set)
  local c = { w = w, h = h, set = set }
  function c:getDimensions() return w, h end
  function c:release() self.gone = true end
  function c:newImageData() return { getDimensions = function() return w, h end, release = function() end } end
  g.made[#g.made + 1] = c
  return c
end
function G.setCanvas(c) g.canvas = c end
function G.getCanvas() return g.canvas end
function G.scale(x) g.scales[#g.scales + 1] = x end
love.graphics = G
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
local function noop() end
love.timer = { getTime = function() return clock end }

-- ------- a handheld's second display, for the engine
local Bridge = require("src.render.SecondScreen")
local there, takes, sent, queue = true, true, {}, {}
Bridge.detected = function() return there end
Bridge.builtIn = function() return there end
Bridge.setEnabled = noop
Bridge.push = function(_, w, h) sent[#sent + 1] = { w, h } return takes end
Bridge.pollTouch = function() return table.remove(queue, 1) end
local gear = false
require("src.core.ds.FieldLayer").modded = function() return gear end
require("src.core.FaithfulRes").setNativeSize = noop
local LOWER = { 100, 400, 512, 384 }
require("src.core.game4.Preferences").lower = function() return LOWER[1], LOWER[2], LOWER[3], LOWER[4] end
local C = require("src.core.ds.Companion")
local draw0, update0 = C.draw, C.update
game.options = {}
game.dualScreen = true

local on, logged = true, 0
local K = { ox = 7, oy = 9, exactFonts = noop, depth = function() return 0 end, unwind = noop, retro = function() return false end,
            outCubic = function(x) return x end, rescissor = noop, hits = {} }
local A = { id = "a", up = function() return true end, n = 0, heard = {} }
function A.draw(_, vp) A.n = A.n + 1 A.vp = vp if A.fail then error("no") end return not A.empty end
function A.busy() return A.moves end
function A.mark() return A.m end
function A.pointer(ev) A.heard[#A.heard + 1] = { ev.phase, ev.x, ev.y, K.ox } return true end
function A.tick() A.ticks = (A.ticks or 0) + 1 end
local first_up = false
local first = { id = "first", up = function() return first_up end, draw = function() return true end, pointer = function() return true end }
local pages = { first, A }
local function Low() return load("src/ds/lower.lua")(H, { K = K, now = function() return clock end, on = function() return on end,
  log = function() logged = logged + 1 end, pages = pages }) end
local Lw = Low()
local theirs = 0
local function display() theirs = theirs + 1 end
local function frame(k)
  for _ = 1, k or 1 do
    clock = clock + 1 / 60
    C.update(game)
    C.draw({}, display)
  end
end
check("nothing before it's wrapped", Lw.on() == false)
check("wrapped", Lw.wrap() and C.draw ~= draw0 and C.update ~= update0)
do local w = C.draw check("once", Lw.wrap() and C.draw == w) end
frame()
check("the first picture is the game's: the display hasn't taken one", theirs == 1 and A.n == 0, theirs)
frame(3)
check("it takes them: ours", Lw.on() and Lw.page() == A and A.n > 0)
check("a canvas of our size, its pixels its own", #g.made == 1 and g.made[1].w == Lw.W and g.made[1].h == Lw.H and g.made[1].set.dpiscale == 1,
  g.made[1] and g.made[1].w)
check("the page laid out on all of it", A.vp.width == Lw.W and A.vp.height == Lw.H and A.vp.whole == true)
check("the engine's newCanvas as it was", love.graphics.newCanvas == G.newCanvas and G.newCanvas(1, 1).w == 1)

local function rate(s) A.n, theirs, sent = 0, 0, {} frame(s * 60) return A.n / s, #sent / s end
local d, s = rate(2)
check("still: a dozen pictures a second", d >= 10 and d <= 13 and s <= 13, d .. " " .. s)
check("the game's isn't drawn under it", theirs == 0, theirs)
A.moves = true
d = rate(2)
check("moving: as often as the engine sends them", d >= 24 and d <= 31, d)
A.moves = false
frame(30)
A.n, A.m = 0, 1
frame()
check("something else on it: at once", A.n == 1, A.n)
A.ticks = 0
frame(10)
check("its step in the game's", A.ticks == 10, A.ticks)

-- a finger: where the engine says it is in the window, and where that is on the page
local heard
function game:touchpressed(id, x, y) heard = { id, x, y } Lw.pointer({ phase = "pressed", id = id, x = x, y = y }) end
function game:touchmoved(id, x, y) Lw.pointer({ phase = "moved", id = id, x = x, y = y }) end
function game:touchreleased(id, x, y) Lw.pointer({ phase = "released", id = id, x = x, y = y }) end
queue = { "down,384,96", "move,400,96", "up,0,0" }
frame()
check("the engine's own name for it", heard and heard[1] == Lw.ID, heard and heard[1])
check("down where it's touched", #A.heard == 3 and A.heard[1][1] == "pressed" and math.abs(A.heard[1][2] - 384.5) < 0.01 and math.abs(A.heard[1][3] - 96.5) < 0.01,
  A.heard[1] and A.heard[1][2])
check("moved, let go", A.heard[2][1] == "moved" and math.abs(A.heard[2][2] - 400.5) < 0.01 and A.heard[3][1] == "released")
check("from the page's own corner, the other screen's put back", A.heard[1][4] == 0 and K.ox == 7 and K.oy == 9)
A.heard, queue = {}, { "down,10,10" }
frame()
first_up = true
queue = { "up,0,0" }
frame()
check("another page came over it: nothing pressed", #A.heard == 2 and A.heard[2][1] == "cancelled", A.heard[2] and A.heard[2][1])
check("the first one up is shown", Lw.page() == first)
first_up = false

-- what gives it back
A.empty, theirs = true, 0
frame(30)
check("nothing to draw: the game's own, filling it", theirs > 0 and g.scales[#g.scales] == Lw.W / 512, g.scales[#g.scales])
A.empty, on, theirs, A.n, g.scales = false, false, 0, 0, {}
frame(30)
check("the option off: the game's own at its own pace, as large", theirs == 30 and A.n == 0 and g.scales[1] == Lw.W / 512 and not Lw.on(), theirs)
on = true
there = false
frame(60)
check("unplugged: both in the window again", C.apart() == false and not Lw.on())
there = true
frame(60)
check("back: ours again", C.apart() and Lw.page() == A)
gear = true
frame(5)
check("Kanto Gear, or anything that takes the second screen: not ours", not Lw.on() and C.apart() == false)
gear = false
frame(60)
game.dualScreen = false
check("one screen of the game's: no", not Lw.on())
game.dualScreen = true
game.options = { screensPicked = true }
check("one picked, the other lent for a touch: no", not Lw.on())
game.options = {}
frame(60)
check("(ours)", Lw.on())
do
  local again = Low()
  again.wrap()
  A.n = 0
  frame(30)
  check("loaded again: the last one's, once", A.n > 0 and A.n <= 8 and again.on(), A.n)
  Lw.rest()
  A.n = 0
  frame(30)
  check("the one before has nothing to put away", A.n > 0)
  Lw = again
end
A.fail, theirs = true, 0
frame(30)
check("a page that fails: the game's own from then on, said once", theirs == 30 and logged == 1 and Lw.state().failed and not Lw.on(), theirs .. " " .. logged)
check("newCanvas as it was, whatever happened", love.graphics.newCanvas == G.newCanvas)
Lw.rest()
theirs = 0
frame(5)
check("another game: the engine's own", theirs == 5)

-- ------- the menu that's there while none is open
A.fail = false
local low = true
local PV = { PARTY = 1, SAVE = 2, CLOSE = 3, YES = 4, NO = 5, LESS = 6, MORE = 7, TILE = 100, COLS = 4 }
local finger, laid
function PV.layout(...) laid = { ... } return { side = false, full = laid[7] } end
PV.draw, PV.flush = noop, noop
function PV.hitAt() return finger end
function PV.inside() return finger ~= nil end
function PV.unit(x, y) return x, y end
function PV.grid() return 2, 2, 30, 40 end
function PV.slotAt() return 1 end
local Fm = load("src/gen4/startpad.lua")(H, Gd, { T = T, wanted = function() return true end, low = function() return low end, now = function() return clock end })
local sd = { K = {}, T = T, view = PV, now = function() return clock end, on = function() return true end, note = Fm.note,
             hp = function(mon) return Gd.hp(mon), Gd.maxHp(mon) end, egg = Gd.isEgg, log = function(...) print("warn", string.format(...)) end }
local Sp, Sv = load("src/startpad.lua")(Fm.engine, sd), load("src/savepad.lua")(Fm.engine, sd)
local Menu = require("src.core.game4.FieldMenu")
Fm.wrap(Sp, Sv)
p.dex, p.starter, p.bag, p.gear, p.trainerCard, p.canSave, p.optionsButton, p.shoes, p.run = true, true, true, true, true, true, true, true, false
game.font = { draw = noop, width = function() return 10 end }
local keys = {}
function game:isPrinting() return false end
function game:action(key)
  keys[#keys + 1] = key
  if self.menu then return self.menu:action(self, key) end
  if key == "escape" then self.menu = Menu.new(self) end
end
function game:say(_, f) end
local VP = { width = 768, height = 576, whole = true }
local SM = Fm.engine("src.ui.game3.start_menu")
local function look(k)
  for _ = 1, k or 1 do
    clock = clock + 1 / 60
    Fm.tick()
    if game.menu then game.menu:update(1 / 60) end
    if Fm.what() == "menu" then Sp.frame(love.graphics, VP, clock) elseif Fm.what() == "save" then Sv.frame(love.graphics, VP, clock) end
  end
end
local function tap(id)
  finger = id
  Sp.pointer({ phase = "pressed", id = "companion", x = 0, y = 0 }) look(4)
  Sp.pointer({ phase = "released", id = "companion", x = 0, y = 0 }) look(20)
  finger = nil
end
local function tileOf(id) for i, t in ipairs(Sp.state().m.tiles) do if t.id == id then return PV.TILE + i, t end end end
check("nothing till the game has made its own", Fm.what() == nil)
Menu.touchLower(game, 0, 0)
check("there, not open", Fm.what() == "menu" and select(2, Fm.what()) == true)
game.lowerMenu.confirm = "CHECK"
look(5)
check("up", Sp.isUp() and game.menu == nil)
check("all over its screen", laid[7] == true and laid[5] == 768 and laid[6] == 576, laid[7])
check("no EXIT: the game's hasn't one either", tileOf("exit") == nil and tileOf("bag") ~= nil and tileOf("shoes") ~= nil)
check("the A button's word for CLOSE", Sp.state().m.close == "CHECK" and Sp.state().m.check == true, Sp.state().m.close)
game.lowerMenu.confirm = "TALK"
look(2)
check("as it changes", Sp.state().m.close == "TALK", Sp.state().m.close)
keys = {}
tap(PV.CLOSE)
check("and it's the A button", #keys == 1 and keys[1] == "z" and game.menu == nil, table.concat(keys, " "))
tap((tileOf("shoes")))
check("the shoes, no menu opened", p.run == true and game.menu == nil and select(2, tileOf("shoes")).label == T("start.run_on"):upper())
p.run = false
tap((tileOf("pokedex")))
check("a key opens what it says", game.menu ~= nil and game.menu.panel ~= nil)
game.menu = nil look(5)
check("closed: there again", Sp.isUp() and select(2, Fm.what()) == true)

-- on the way somewhere
keys = {}
game.motion, game.lowerTap, game.route = { dest = {} }, nil, {}
tap((tileOf("bag")))
check("mid-step: the game finishes it first, then that key", game.menu == nil and #keys == 0 and game.route == nil
  and game.lowerTap and game.lowerTap[1] >= 24 and game.lowerTap[1] < 84 and game.lowerTap[2] > 120, game.lowerTap and game.lowerTap[2])
game.motion, game.lowerTap = nil, nil

-- opened with a button: the same keys, the ring, CLOSE ; put away: no ring
game:action("escape") look(5)
check("open", Fm.what() == "menu" and select(2, Fm.what()) == false and Sp.state().m.focus == true)
check("CLOSE said", Sp.state().m.close == T("start.close"):upper() and not Sp.state().m.check, Sp.state().m.close)
check("the way to the title screen with it", tileOf("exit") ~= nil)
game:action("x") look(5)
check("put away: no ring on keys no button reaches", game.menu == nil and Sp.isUp() and Sp.state().m.focus == false)

-- a script, a question, a window of ours
game.dialog = {}
game.lowerMenu.dim, game.lowerMenu.confirm = true, "NEXT"
look(2)
check("somebody speaks: dimmed but NEXT", Sp.state().m.dim == "keys" and Sp.state().m.close == "NEXT", Sp.state().m.dim)
game.prompt, game.pages = {}, {}
check("a question: the game's own", Fm.what() == nil)
game.prompt, game.dialog, game.lowerMenu.dim = nil, nil, nil
look(2)
check("over", Sp.state().m.dim == nil and Sp.isUp())
local top0 = H.top
H.top = function() return {} end
look(2)
check("a window of ours on the other screen: dimmed whole, still there", Sp.state().m.dim == "all" and Fm.what() == "menu", Sp.state().m.dim)
H.top = top0
look(2)
for _, k in ipairs({ "battle", "pc", "title", "namingScreen", "list", "choice", "unlock", "dowsing" }) do
  game[k] = {}
  check("the game's own during: " .. k, Fm.what() == nil)
  game[k] = nil
end
low = false
check("no second screen: nothing of ours there", Fm.what() == nil)
low = true

-- a registered item's key comes and goes with it ; another mod's entry waits for the step
do
  local R = require("src.core.game4.field.Registered")
  local reg = require("src.core.game4.Profile").get(p, "registered")
  reg[1] = 450
  look(2)
  check("registered: a key of its own at once", tileOf("registered1") ~= nil)
  local used
  local use = R.use
  R.use = function(_, slot) used = slot return true end
  tap((tileOf("registered1")))
  check("used without the menu", used == 1 and game.menu == nil, used)
  R.use = use
  reg[1] = nil
  look(2)
  check("gone with it", tileOf("registered1") == nil)
  local DS = require("src.mods.DSScreens")
  local ran = 0
  DS.wantsStartRows = function() return true end
  DS.startRows = function(_, items) return items, { { id = "their_row", label = "THEIRS", onSelect = function() ran = ran + 1 end } } end
  game.lowerMenu = nil
  Menu.touchLower(game, 0, 0)
  look(2)
  game.motion = { dest = {} }
  tap((tileOf("their_row")))
  check("another mod's: not in the middle of a step", ran == 0, ran)
  game.motion = nil
  look(2)
  check("then", ran == 1, ran)
  look(30)
  check("once", ran == 1, ran)
end

-- ------- a name
do
  local Naming = require("src.core.game4.field.Naming")
  local Kb = load("src/keyboard.lua")(setmetatable({}, { __index = function() return noop end }), T)
  Kb.height = function() return 60 end
  Kb.draw = function(kb) for i = #K.hits, 1, -1 do K.hits[i] = nil end for i = 1, Kb.keys(kb) do K.hits[i] = { i * 10, 0, 10, 10, kind = "win", arg = 100 + i } end end
  local asked
  local Np = load("src/ds/namepad.lua")(H, { K = K, T = T, Kb = Kb, board = load("src/gen4/nameboard.lua")(H, Gd),
    ground = function() return 128, 96 end, ink = noop, words = { draw = function(s) asked = s end }, now = function() return clock end, se = noop,
    haptic = noop, clean = Gd.clean })
  check("its buttons", Np.wrap(function() return low end) == true)
  do local w = Naming.action check("once", Np.wrap(function() return low end) and Naming.action == w) end
  check("nobody to name", not Np.up())
  local named
  game.namingScreen = Naming.new(game, "player", nil, function(x) named = x game.namingScreen = nil end)
  local scr = game.namingScreen
  check("up", Np.up() and Np.draw(love.graphics, VP, clock) == true and type(asked) == "string" and #asked > 0, asked)
  local function press(what)
    Np.draw(love.graphics, VP, clock)
    local st = Np.state()
    for i = 1, st.nHits do
      local was = st.kb.cur
      st.kb.cur = st.hits[i][5]
      local is = Kb.key(st.kb) == what
      st.kb.cur = was
      if is then
        Np.pointer({ phase = "pressed", x = st.hits[i][1] + 5, y = 5 })
        Np.pointer({ phase = "released", x = 0, y = 0 })
        return true
      end
    end
  end
  check("a letter touched", press("H") and table.concat(scr.name) == "H", table.concat(scr.name))
  check("the next, small", (press("o") or press("O")) and #scr.name == 2, table.concat(scr.name))
  local mark = Np.mark()
  scr:action("z")
  check("A: the key the ring's on, typed on ours and on the game's", #scr.name == 3 and Np.state().kb.text == table.concat(scr.name) and Np.mark() ~= mark, table.concat(scr.name))
  scr:action("x")
  check("B: one off", #scr.name == 2)
  local text = table.concat(scr.name)
  check("OK", press("OK") and named == nil)
  Np.tick()
  check("in the game's step, by its own OK", named ~= nil and game.namingScreen == nil and not Np.up(), named)
  check("the name typed", table.concat(scr.name) == text or named == text, tostring(named))
  game.namingScreen = Naming.new(game, "player", nil, noop)
  low = false
  game.namingScreen:action("z")
  check("no second screen: the game's own keyboard hears it", Np.state().kb == nil or #Np.state().kb.text == 0)
  game.namingScreen = nil
end
print(bad == 0 and ("gen4_lower_test: %d checks passed"):format(n) or ("gen4_lower_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
