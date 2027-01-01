-- The player's second screen on Black / White (src/ds/lower.lua over the engine's own src/core/ds/Companion.lua): where a
-- finger lands ; START and SAVE there (src/gen5/startpad.lua) ; a name typed there (src/gen5/nameboard.lua) ; the fades.
-- How often its picture is sent, and what gives it back to the game: gen4_lower_test.lua.
--   luajit mods/woob_os/tests/gen5_lower_test.lua [black|white]  (from the gen1recomp root)
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen5_lower_test: skipped (Black isn't imported)") return end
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
local H = load("src/gen5/host.lua")({ game = game }, { base = load("src/ds/host.lua"), log = { warn = function(_, ...) print("warn", string.format(...)) end },
  require = function(name)
    if name:find("game4", 1, true) then error(name .. " is a Gen 4 engine module and this is a Gen 5 game") end
    return require(name)
  end })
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
local finger, drawn, wanted, low = nil, 0, true, true
function PV.layout() return { side = false, full = true } end
function PV.draw() drawn = drawn + 1 end
function PV.hitAt() return finger end
function PV.inside() return finger ~= nil end
function PV.unit(x, y) return x, y end
function PV.grid() return 3, 3, 30, 40 end
function PV.slotAt() return 1 end
function PV.flush() end
local Fm = load("src/gen5/startpad.lua")(H, Gd, { T = T, now = function() return clock end, wanted = function() return wanted end, low = function() return low end, log = warn })
local d = { K = {}, T = T, view = PV, now = function() return clock end, on = function() return wanted end, place = Fm.place,
            hp = function(mon) return Gd.hp(mon), Gd.maxHp(mon) end, egg = Gd.isEgg, order = function() end, saveOrder = function() end, log = warn }
local Sp, Sv = load("src/startpad.lua")(Fm.engine, d), load("src/savepad.lua")(Fm.engine, d)
game.menu = Menu.new(cart, game.font)
game.menu.audio = game.audio
game.dualScreen, game.mode, game.background, game.stack = true, "field", "field", nil
p.map, p.stage, p.ready = "zone:16", 5, nil
check("wrapped, once", Fm.wrap(Sp, Sv) == true and Fm.wrap(Sp, Sv) == true)
local VP = { width = 768, height = 576, whole = true }
local function step(k)
  for _ = 1, k or 1 do
    clock = clock + 1 / 60
    game:update(1 / 60)
    View.draw(game)
    local what = Fm.what()
    if what == "save" then Sv.frame(love.graphics, VP, clock) elseif what == "menu" then Sp.frame(love.graphics, VP, clock) end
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


-- (a finger on that screen: the engine hands the game a mouse of its own while it's down)
local C = require("src.core.ds.Companion")
local mouse = C.mouse
local function touch(f) C.mouse = function() return {} end f() C.mouse = mouse end
local function m() return Sp.state().m end

-- ------- START
step(2)
check("closed: that screen is the game's (the C-Gear)", Fm.what() == nil and not Sp.isUp())
touch(open)
check("opened by a finger there: ours, no ring", Fm.what() == "menu" and Sp.isUp() and m().focus == false, tostring(Fm.what()))
check("the game's own menu stays what it is: nothing of it is hidden in the window", seen.mode == "menu" and game.mode == "menu", seen.mode)
check("the same keys", tileOf("pokedex") and tileOf("bag") and tileOf("trainer") and tileOf("option") and tileOf("exit"))
tap(PV.CLOSE)
check("CLOSE: the game's own", did == 6 and game.mode == "field", did)
check("gone at once, and the game's isn't seen sliding off under it", Fm.what() == nil and seen.closeAt == nil and game.menu.closeAt ~= nil)
open()
check("opened with a button: the ring", m().focus == true)
do local was = m().sel key("right") key("down") check("moved", m().sel ~= was) end
key("b")
check("B: put away", did == 6 and Fm.what() == nil, did)

-- into a page and back
open()
tap((tileOf("bag")))
check("a key opens its page", did == 2, did)
check("still there as it fades, deaf", Fm.what() == "menu" and game.cover.view == "menu")
did = nil
tap((tileOf("pokedex"))) key("a") key("b")
check("nothing more pressed", did == nil, did)
game.cover = nil
local top0, over5 = H.top, {}
H.top = function() return over5 end
game.mode, game.script = "menu", coroutine.create(function() end)
step(3)
check("a window of ours on the upper screen: dimmed, still there", m().dim == "all" and Sp.isUp(), m().dim)
tap((tileOf("pokedex")))
check("deaf", did == nil, did)
H.top, game.script = top0, nil
game.menu:begin(p, true, game)
step(1)
check("back: its keys stand where they stood", m().enter == 1 and m().dim == nil, m().enter)
key("b")
step(60)
touch(open)
game.cover = { view = "battle", fade = 0.1 }
step(1)
check("a battle's fade isn't a page's: the game's", Fm.what() == nil)
game.cover = nil
low = false
step(1)
check("no second screen: the lower one in the window is left to the game", Fm.what() == nil)
low = true
step(1)
key("b")

-- ------- SAVE
local function till(f, k) for _ = 1, k or 300 do if f() then return true end step(1) end return false end
local function kind() return Sv.state().page.kind end
touch(open) tap(PV.SAVE)
check("SAVE asks there", Fm.what() == "save" and till(function() return kind() == "ask" and Sv.isUp() end), kind())
tap(PV.CLOSE)
check("no: nothing written", till(function() return game.mode == "field" end) and writes == 0, writes)
touch(open) tap(PV.SAVE) till(function() return kind() == "ask" end) tap(PV.SAVE)
check("yes: written once, and said", till(function() return kind() == "saved" end) and writes == 1, writes)
check("then the field", till(function() return game.mode == "field" and not game.saveWindow end) and Fm.what() == nil)
okWrite = false
touch(open) tap(PV.SAVE) till(function() return kind() == "ask" end) tap(PV.SAVE)
check("one that fails says so, and waits", till(function() return kind() == "failed" end) and not till(function() return game.mode == "field" end, 120), kind())
key("a")
check("read", till(function() return game.mode == "field" end))
okWrite = true

-- ------- the fades
do
  local filled
  local G = setmetatable({ setColor = function(r, _, _, a) filled = { r, a } end, rectangle = function(_, x, y, w, h) filled[3], filled[4] = w, h end },
    { __index = function() return quiet end })
  check("no fade", H.fading(game) == false)
  local Sc = require("src.core.game5.Scenes")
  local brightness = Sc.brightness
  game.cover = { view = "menu", fade = 0.1 }
  Sc.brightness = function() return false, 0.5 end
  H.drawFade(G, game)
  check("the game's own, over the whole of it", H.fading(game) and filled[1] == 0 and filled[2] == 0.5 and filled[3] == 256 and filled[4] == 192, filled and filled[1])
  Sc.brightness = function() return true, 1 end
  H.drawFade(G, game)
  check("white too", filled[1] == 1 and filled[2] == 1)
  filled, Sc.brightness = nil, function() return false, 0 end
  H.drawFade(G, game)
  check("none of it left: nothing drawn", filled == nil)
  Sc.brightness, game.cover = brightness, nil
end

-- ------- a finger, from the display to the page
local K = { ox = 7, oy = 9, exactFonts = noop, depth = function() return 0 end, unwind = noop, retro = function() return false end,
            outCubic = function(x) return x end, rescissor = noop, hits = {} }
for _, k in ipairs({ "exactFonts", "unwind", "rescissor" }) do K[k] = function() end end
do
  local Bridge = require("src.render.SecondScreen")
  local queue, canvas = {}, nil
  Bridge.detected = function() return true end
  Bridge.builtIn = function() return true end
  Bridge.setEnabled = function() end
  Bridge.push = function() return true end
  Bridge.pollTouch = function() return table.remove(queue, 1) end
  require("src.core.ds.FieldLayer").modded = function() return false end
  require("src.core.FaithfulRes").setNativeSize = function() end
  require("src.core.game4.Preferences").lower = function() return 100, 400, 512, 384 end
  local G = setmetatable({}, { __index = function() return quiet end })
  function G.newCanvas(w, h)
    return { getDimensions = function() return w, h end, release = function() end,
             newImageData = function() return { getDimensions = function() return w, h end, release = function() end } end }
  end
  function G.setCanvas(c) canvas = c end
  function G.getCanvas() return canvas end
  love.graphics = G
  love.timer = { getTime = function() return clock end }
  local heard = {}
  local A = { id = "a", up = function() return true end, draw = function() return true end,
              pointer = function(ev) heard[#heard + 1] = { ev.phase, ev.x, ev.y } return true end }
  local Lw = load("src/ds/lower.lua")(H, { K = K, now = function() return clock end, on = function() return true end, log = warn, pages = { A } })
  game.options = game.options or {}
  local poll = Bridge.pollTouch
  check("wrapped", Lw.wrap())
  local took
  function game:touchpressed(id, x, y) took = Lw.pointer({ phase = "pressed", id = id, x = x, y = y }) end
  function game:touchmoved(id, x, y) Lw.pointer({ phase = "moved", id = id, x = x, y = y }) end
  function game:touchreleased(id, x, y) Lw.pointer({ phase = "released", id = id, x = x, y = y }) end
  local function frame(k) for _ = 1, k or 1 do clock = clock + 1 / 60 C.update(game) C.draw({}, function() end) end end
  frame(60)
  check("ours there", Lw.on() and Lw.page() == A)
  queue = { "down,254,505", "move,300,505", "up,0,0" }
  frame()
  check("down where it's touched: ours hears it, the game doesn't", took == true and #heard == 3 and heard[1][1] == "pressed" and heard[1][2] == 254.5 and heard[1][3] == 505.5,
    heard[1] and heard[1][2])
  check("moved ; let go where it was last", heard[2][2] == 300.5 and heard[3][1] == "released" and heard[3][2] == 300.5 and heard[3][3] == 505.5)
  check("the display's own as it was", Bridge.pollTouch == poll)
  Lw.rest()
end

-- ------- a name
do
  local Naming = require("src.core.game5.Naming")
  local Kb = load("src/keyboard.lua")(setmetatable({}, { __index = function() return function() end end }), T)
  Kb.height = function() return 60 end
  Kb.draw = function(kb) for i = #K.hits, 1, -1 do K.hits[i] = nil end for i = 1, Kb.keys(kb) do K.hits[i] = { i * 10, 0, 10, 10, kind = "win", arg = 100 + i } end end
  local font = require("src.core.game5.Font")
  game.font = font.new and select(2, pcall(font.new, cart)) or nil
  if type(game.font) ~= "table" or type(game.font.glyphs) ~= "table" then game.font = { glyphs = setmetatable({}, { __index = function(_, ch) return #ch == 1 and {} or nil end }) } end
  game.naming = Naming.new(cart, game.font, game.font)
  game.naming.audio = game.audio
  local named
  function game:acceptName(done, name) if done then named = name self.mode = "field" end end
  local asked
  local Nb = load("src/gen5/nameboard.lua")(H, Gd)
  local Np = load("src/ds/namepad.lua")(H, { K = K, T = T, Kb = Kb, board = Nb, ground = function() return 128, 96 end, ink = function() end,
    words = { draw = function(t) asked = t end }, now = function() return clock end, se = function() end, haptic = function() end, clean = Gd.clean })
  check("its buttons", Np.wrap(function() return low end) == true)
  do local w = Game.press check("once", Np.wrap(function() return low end) and Game.press == w) end
  check("nobody to name", not Np.up())
  local function draw() return Np.draw(love.graphics, VP, clock) end
  local function press(what)
    draw()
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
  local function theirs() return table.concat(game.naming.chars) end
  local function begin(...) named, game.mode = nil, "name" game.naming:begin(...) return draw() end
  check("a Pokemon's", begin(p, 498, nil, { id = 498 }) == true and Np.up() and type(asked) == "string" and asked:find("Tepig", 1, true) ~= nil, asked)
  check("a letter touched, on the game's own screen too", press("T") and theirs() == "T", theirs())
  check("the next, small", press("e") and theirs() == "Te", theirs())
  local mark = Np.mark()
  game:press("a")
  check("A: the key the ring's on", #game.naming.chars == 3 and Np.state().kb.text == theirs() and Np.mark() ~= mark, theirs())
  game:press("b")
  check("B: one off", theirs() == "Te", theirs())
  game:press("start")
  check("START: to OK first", named == nil and Kb.key(Np.state().kb) == "OK")
  game:press("start") Np.tick()
  check("then done, in the game's step, by its own OK", named == "Te" and game.mode == "field" and not Np.up(), named)
  begin(p, 498, nil, { id = 498 })
  press("OK") Np.tick()
  check("nothing typed: as the game has it", named == nil and game.mode == "field", named)
  p.gender = "girl"
  check("the player's: the name it'd be is shown", begin(p) and Nb.seed(game.naming) == "Hilda")
  press("OK") Np.tick()
  check("and is the one given", named == "Hilda", named)
  begin(p, nil, "Box 1")
  check("a Box's: the name it has", Np.state().kb.text == "Box 1" and Nb.max(game.naming) == 8, Np.state().kb.text)
  press("OK") Np.tick()
  check("kept", named == "Box 1", named)
  begin(p, nil, "Box 1")
  game.mode, game.cover = "fade", { view = "name", fade = 0.1 }
  check("fading out: still there", Np.up() and draw() == true)
  named = nil
  press("OK") Np.tick()
  check("deaf", named == nil)
  game.cover, game.mode = nil, "field"
  check("gone", not Np.up())
  begin(p, 498, nil, { id = 498 })
  low = false
  game:press("a")
  check("no second screen: the game's own keyboard hears it", Np.state().kb.text == "" and #game.naming.chars <= 1)
end
check("nothing to say about it", #warned == 0, warned[1])
print(bad == 0 and ("gen5_lower_test: %d checks passed"):format(n) or ("gen5_lower_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
