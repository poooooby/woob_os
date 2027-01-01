-- The START menu and SAVE for touch on HeartGold / SoulSilver (src/gen4/startpad.lua under src/startpad.lua and
-- src/savepad.lua) over the engine's own menu; skipped without HeartGold:
-- luajit mods/woob_os/tests/gen4_startpad_test.lua
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_startpad_test: skipped (HeartGold isn't imported)") return end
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
local function noop() end

-- ------- the game's field menu under the touch sheet (its drawing stood in for: what's pressed is what counts)
local wanted = true
local PV = { PARTY = 1, SAVE = 2, CLOSE = 3, YES = 4, NO = 5, LESS = 6, MORE = 7, TILE = 100, COLS = 3 }
local finger, drawn = nil, 0
local laid
function PV.layout(...) laid = { ... } return { side = false } end
function PV.draw() drawn = drawn + 1 end
function PV.hitAt() return finger end
function PV.inside() return finger ~= nil end
function PV.unit(x, y) return x, y end
function PV.grid() return 3, 3, 30, 40 end
function PV.slotAt() return 1 end
function PV.flush() end
local order, room
local Fm = load("src/gen4/startpad.lua")(H, Gd, { T = T, wanted = function() return wanted end })
local d = { K = {}, T = T, view = PV, now = function() return clock end, on = function() return wanted end, note = Fm.note,
            hp = function(mon) return Gd.hp(mon), Gd.maxHp(mon) end, egg = Gd.isEgg, order = function() return order end,
            safe = function() if room then return 0, 0, room[1], room[2] end end,
            saveOrder = function(s) order = s end, log = function(...) print("warn", string.format(...)) end }
local Sp, Sv = load("src/startpad.lua")(Fm.engine, d), load("src/savepad.lua")(Fm.engine, d)
local Menu = require("src.core.game4.FieldMenu")
local new0 = Menu.new
check("the engine's menu wrapped", Fm.wrap(Sp, Sv) and Menu.new ~= new0)
do local w = Menu.new check("once", Fm.wrap(Sp, Sv) and Menu.new == w) end
game.font = game.font or { draw = noop, width = function() return 10 end }
game.phone = nil
p.dex, p.starter, p.bag, p.gear, p.trainerCard, p.canSave, p.shoes, p.run = true, true, true, true, true, true, true, false
local said, wrote, restarted
function game:say(text, f) said = f end
function game:unsaved(why) said = why end
function game:restart() restarted = true end
local writes, okWrite = 0, true
function game:write() writes = writes + 1 return okWrite, "disk" end
local VP = { width = 540, height = 1100 }
local function step(k)
  for _ = 1, k or 1 do
    clock = clock + 1 / 60
    if game.menu then game.menu:update(1 / 60) end
    if not Sv.frame(love.graphics, VP, clock) then Sp.frame(love.graphics, VP, clock) end
  end
end
local function open() game.menu = Menu.new(game) step(30) end
local function key(k) if game.menu then game.menu:action(game, k) end step(3) end
local function tap(id)
  finger = id
  local up = Sv.isUp() and Sv or Sp
  up.pointer({ phase = "pressed", id = 1, x = 0, y = 0 }) step(4)
  up.pointer({ phase = "released", id = 1, x = 0, y = 0 }) step(20)
  finger = nil
end
local function tileOf(id) for i, t in ipairs(Sp.state().m.tiles) do if t.id == id then return PV.TILE + i, t end end end

open()
check("ours over the field", Sp.isUp() and game.menu.overField == true and drawn > 0)
do
  local own = 0
  local was = Menu.__woobOsStart.own.draw
  Menu.__woobOsStart.own.draw = function() own = own + 1 end
  game.menu:draw(game)
  check("the game's menu not drawn", own == 0, own)
  Menu.__woobOsStart.own.draw = was
end
local s = Sp.state()
check("the party and SAVE in places of their own", s.party ~= nil and s.save ~= nil and s.exit == nil)
for _, id in ipairs({ "pokedex", "bag", "pokegear", "trainer", "option", "shoes", "exit" }) do check("a key: " .. id, tileOf(id) ~= nil) end
check("EXIT last", s.m.tiles[s.m.nTiles].id == "exit")
tap((tileOf("shoes")))
check("the Running Shoes switched, their word with them", p.run == true and game.menu ~= nil and select(2, tileOf("shoes")).label == T("start.run_on"):upper())
key("z")
check("by button, on the same key", select(2, tileOf("shoes")) ~= nil)
p.run = false
tap((tileOf("pokedex")))
check("the Pokedex: the game's own page", game.menu.panel ~= nil and not Sp.isUp() or game.menu.panel ~= nil)
game.menu.panel = nil step(40)
check("back: the keys again", Sp.isUp())
tap(PV.PARTY)
check("the party", game.menu.panel ~= nil)
game.menu = nil step(40)

-- buttons
open()
do
  local was = Sp.state().m.sel
  key("right") key("down")
  check("a controller moves the ring", Sp.state().m.sel ~= was or Sp.state().m.focus)
  key("x")
  check("B: put away", game.menu == nil)
end
open()
tap(PV.CLOSE)
check("CLOSE", game.menu == nil)
open()
tap((tileOf("exit")))
check("the title screen: the game asks", game.menu == nil and type(said) == "function")
said(false)
check("no: the menu again", game.menu ~= nil)

-- Kanto Gear shows the game's menu on its screen: one cursor, whichever screen it's moved on
do
  game.options = { dualScreen = false, screensPicked = true }
  open()
  local m, sm = Sp.state().m, game.menu
  local SM = Fm.engine("src.ui.game3.start_menu") or Fm.engine("start_menu")
  local function place(id) for _, e in ipairs(SM.ENTRIES) do if e.id == id then return e.place end end end
  local was = sm.cursor
  key("up") key("up")
  check("a step of the ring moves the game's cursor", sm.cursor ~= was and SM.ENTRIES[SM.cursor].place == sm.cursor, sm.cursor)
  -- (a touch: the second screen lent for it, the cursor put on the row, then A)
  game.dualScreen = true
  sm.cursor = place("pokedex")
  sm:action(game, "z")
  game.dualScreen = false
  step(3)
  check("a row touched there is the one that opens", game.menu ~= nil and game.menu.panel ~= nil and sm.cursor == place("pokedex"), sm.cursor)
  check("and the ring's on it", m.sel == (tileOf("pokedex")), m.sel)
  game.menu.panel = nil step(40)
  check("ours again, not the game's for having been lent a screen", Sp.isUp())
  key("x")
  -- (the two in one window: the phone's safe area is the whole of it, the game's part the top of it)
  room = { VP.width, VP.height * 2 }
  open()
  check("laid out on the game's part of the window", laid[5] == VP.width and laid[6] == VP.height, laid[6])
  room = nil
  key("x")
end

-- the registered items, another mod's row
require("src.core.game4.Profile").get(p, "registered")[1] = 450
local modded, closed
local wants, startRows = nil, nil
do
  local DS = require("src.mods.DSScreens")
  wants, startRows = DS.wantsStartRows, DS.startRows
  DS.wantsStartRows = function() return true end
  DS.startRows = function(_, items) return items, { { id = "their_row", label = "THEIRS", onSelect = function(g) modded, closed = g, game.menu == nil end } } end
end
open()
check("an item's key by its name", tileOf("registered1") ~= nil and select(2, tileOf("registered1")).label == Gd.itemName(Gd.key(450)):upper(), select(2, tileOf("registered1")) and select(2, tileOf("registered1")).label)
tap((tileOf("their_row")))
check("another mod's row does what it does, the menu closed first", modded == game and closed == true)
do
  local used
  local R = require("src.core.game4.field.Registered")
  local use = R.use
  R.use = function(_, slot) used = slot return true end
  open()
  tap((tileOf("registered1")))
  check("the item used", used == 1 and game.menu == nil)
  R.use = use
end

-- ------- SAVE
local function till(f, k) for _ = 1, k or 300 do if f() then return true end step(1) end return false end
local function kind() return Sv.state().page.kind end
game.hasSave = true
open()
tap(PV.SAVE)
check("SAVE: our page asks", till(function() return kind() == "ask" and Sv.isUp() end), kind())
check("what's on it", Sv.state().page.name == p.name and Sv.state().page.nStats == 3)
tap(PV.SAVE)
check("a save there: over it?", till(function() return kind() == "over" end), kind())
step(40)
check("one tap answers one question", writes == 0 and kind() == "over")
tap(PV.SAVE)
check("saving, then saved", till(function() return kind() == "saving" end) and till(function() return kind() == "saved" end) and writes == 1, writes)
check("it goes on by itself", till(function() return game.menu == nil end))
open()
tap(PV.SAVE) till(function() return kind() == "ask" end)
tap(PV.CLOSE)
check("no: the menu's keys, nothing written", till(function() return game.menu and not game.menu.saving end) and writes == 1)
step(40)
check("they're up", Sp.isUp())
game.hasSave, okWrite = false, false
key("x") open()
tap(PV.SAVE) till(function() return kind() == "ask" end)
key("z")
check("by button; it couldn't be written: it says so", till(function() return kind() == "failed" end) and writes == 2, kind())
tap(PV.SAVE)
check("and on", till(function() return game.menu == nil end) and said == "disk")

-- ------- the game's own
game.dualScreen, game.options = true, { dualScreen = true }
game.menu = Menu.new(game) step(5)
check("both screens shown: the game's own menu", not Sp.isUp() and not game.menu.overField)
game.menu, game.dualScreen = nil, false
wanted = false
game.menu = Menu.new(game) step(5)
check("the option off: the game's own", not Sp.isUp() and not game.menu.overField)
game.menu:action(game, "x")
check("and its own buttons", game.menu == nil)
print(bad == 0 and ("gen4_startpad_test: %d checks passed"):format(n) or ("gen4_startpad_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
