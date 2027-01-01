-- The New Game screens on HeartGold / SoulSilver (src/newgame.lua over src/gen4/newgame.lua) with the engine's own
-- introduction and the cart's words: what's read at each step, what a press does, the name typed on ours.
--   luajit mods/woob_os/tests/gen4_newgame_test.lua [heartgold|soulsilver]  (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_newgame_test: skipped (HeartGold isn't imported)") return end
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

local Title, Naming = require("src.core.game4.Title"), require("src.core.game4.field.Naming")
local Input = require("src.core.Input")
Input.isDown = function() return false end
Input.reset = function() end
game.audio.play = function() end
game.hud = { font = { wrap = function(_, line) return { line } end } }
game.naming = require("src.core.Game4").naming
local born
game.newGame = function(_, sprite, name) born = { sprite, name } end
local tapped, env = {}, { on = true }
local K = { upper = string.upper, rescissor = function() end }
local port = load("src/gen4/newgame.lua")(H, Gd, { K = K, T = T, board = load("src/gen4/nameboard.lua")(H, Gd) })
local at
local view = setmetatable({ ID = { NEXT = 31, BACK = 32, UP = 33, DOWN = 34, ALL = 40, KEY = 100 }, tall = function() return false end,
  hitAt = function() return at end }, { __index = function() return function() end end })
local Kb = load("src/keyboard.lua")(setmetatable({}, { __index = function() return function() end end }), T)
local Ng = load("src/newgame.lua")({ K = K, T = T, view = view, port = port, keyboard = Kb, now = function() return clock end,
  on = function() return env.on end, haptic = function() end, se = function() end, log = function(...) print("log", string.format(...)) end,
  tap = function(btn) tapped[#tapped + 1] = btn end, isDown = function() return false end, gear = function() return env.gear == true end })
check("wrapped", port.wrap(Ng) == true)
check("once", port.wrap(Ng) == true)

local G = setmetatable({}, { __index = function() return function() end end })
local VP, KEYS = { width = 1280, height = 800 }, { a = "z", b = "x", start = "escape" }
local function send(key)
  if game.namingScreen then game.namingScreen:action(key == "escape" and "start" or key)
  elseif game.title then game.title:action(game, key) end
end
local function step(key)
  clock, game.time = clock + 1 / 60, game.time + 1 / 60
  if key then send(key) end
  for i = 1, #tapped do send(KEYS[tapped[i]]) tapped[i] = nil end
  if game.title and game.title.intro then game.title.intro:update() end
  Ng.frame(G, VP)
end
local function run(s) for _ = 1, math.ceil(s * 60) do step() end end
local function touch(id)
  at = id
  Ng.pointer({ phase = "pressed", id = 1, x = 1, y = 1 })
  step()
  Ng.pointer({ phase = "released", id = 1, x = 1, y = 1 })
  run(0.4)
end

local t = setmetatable({ mode = "tutorial", index = 1, trainer = 1, since = 0, labels = {} }, Title)
game.title = t
t.intro = require("src.core.game4.field.Intro").new(game, t)
run(0.2)
local R = Ng.state().r
check("up", Ng.isUp(), Ng.state().failed)
check("three topics", R.menu == "topics" and R.nItems == 3 and R.sel == 1)
check("two lines, nothing about a lower screen", R.nLines == 2 and not table.concat(R.lines, " ", 1, 2):find("lower"), R.lines[2])
check("Ho-Oh, or Lugia", R.mon and R.alone and port.species() == (GAME == "soulsilver" and 249 or 250))
touch(2)
check("the world's pages", t.mode == "guide" and R.kind == "world" and R.pages == 6 and R.page == 1, t.mode)
check("words", R.nRows >= 1 and #R.rows[1].text > 20)
touch(32)
check("Back: the topics", t.mode == "tutorial", t.mode)
touch(1)
check("the controls", R.kind == "guide" and R.pages == 10)
check("a row for each of its parts", R.nRows == 3, R.nRows)
for i = 2, 10 do step("z") check("page " .. i, R.page == i and R.kind == "guide" and R.nRows >= 1) end
step("z") run(0.05)
check("understood?", t.mode == "understood" and R.menu == "yesno" and R.items[1] == "YES" and R.items[2] == "NO", R.items[1])
port.move(1)
check("left and right between them", t.index == 2)
port.move(1)
check("no further", t.index == 2)
touch(1)
check("yes: the topics", t.mode == "tutorial")
touch(3)
run(1.5)
check("Prof. Oak", t.mode == "oak" and R.who == "prof" and R.nLines >= 1)

-- ------- the speech
local sawBall, sawMon, sawArrow, grew = false, false, false, false
local moved, again, lastOf, lastPage = 0, 0, nil, nil
for _ = 1, 6000 do
  if t.mode ~= "oak" then break end
  local before = R.nLines > 0 and #R.lines[R.nLines] or 0
  step()
  sawBall, sawMon, sawArrow = sawBall or R.ball, sawMon or (R.mon and port.species() == 183), sawArrow or R.arrow
  if R.nLines > 0 and before > 0 and #R.lines[R.nLines] > before then grew = true end
  -- (a page that begins with the last one's last line: the whole of it from its first frame)
  local s = t.intro
  local page = tostring(s.id) .. ":" .. tostring(s.page)
  if page ~= lastPage then
    local up = lastOf and (s.page or 1) > 1 and s.pages and (s.pages[s.page - 1] or ""):match("[^\n]*$") or nil
    if up and up ~= "" and tostring(s.pages[s.page]):match("^[^\n]*") == up then
      moved = moved + 1
      if R.lines[1] ~= lastOf then again = again + 1 end
    end
    lastPage = page
  end
  if R.nLines == 2 then lastOf = R.lines[2] end
  if R.arrow then step("z") end
end
check("a Poke Ball, then Marill", sawBall and sawMon)
check("typed as the game types it", grew)
check("an arrow when it waits", sawArrow)
check("every line whole", R.nBook >= 1)
check("a line moved up stays as it was, never typed again", moved >= 2 and again == 0, moved .. " moved, " .. again .. " typed again")
step()
check("boy or girl", t.mode == "trainer" and R.menu == "gender" and R.both and R.items[1] == T("ng.boy"), t.mode)
step("down")
check("down: the girl", t.index == 2 and R.female, t.index)
step("up")
check("up: the boy", t.index == 1)
touch(2)
check("asked again", t.mode == "confirm" and t.trainer == 2 and R.who == "player" and R.female and R.menu == "yesno")
touch(1)
for _ = 1, 600 do if game.namingScreen then break end step() end
step()
check("the name", game.namingScreen ~= nil and R.naming and Ng.typing())
check("seven letters", R.max == 7)
check("one it falls back on", type(R.seed) == "string" and #R.seed > 0)
check("only its letters", R.only["A"] and R.only["é"] ~= nil and not R.only["漢"])
local screen = game.namingScreen
step("z") step("right") step("z")
check("the game's own screen hears nothing", #screen.name == 0)
local typed = Ng.state().kb.text
check("typed on ours", #typed == 2, typed)
-- (Kanto Gear shows the game's own keyboard on its screen: one keyboard, two pictures of it)
do
  local function both()
    local text, page, key = port.typed()
    local k = Ng.state().kb
    return text == k.text and page == k.page and key == Kb.key(k), ("%s/%s %s/%s %s/%s"):format(text, k.text, page, k.page, tostring(key), tostring(Kb.key(k)))
  end
  local k = Ng.state().kb
  env.gear = true
  step()
  check("nothing of it drawn yet: ours goes on alone", port.typed() == typed and Ng.typing() and not Ng.state().failed, Ng.state().failed)
  -- (each page's letters are made as it's drawn)
  local function kept(f, what)
    for i = 1, 60 do
      local name, v = debug.getupvalue(f, i)
      if not name then return nil end
      if name == what then return v end
    end
  end
  local board = kept(kept(assert(loadfile("src/core/game4/field/Naming.lua"))().action, "press"), "board")
  for page = 1, 3 do board(screen, page) end
  step()
  check("with Kanto Gear: the letters, the page and the key on both", both())
  step("right")
  check("a step on ours is one on the game's", both())
  -- (the whole second screen is lent for the length of a touch: dualScreen says so, the options don't)
  local function gear(f) game.dualScreen = true f() game.dualScreen = false step() end
  game.options = { dualScreen = false, screensPicked = true }
  check("lent for a touch isn't both screens up", (function() game.dualScreen = true local b = H.both(game) game.dualScreen = false return b end)() == false)
  local row, col = nil, nil
  for i, r in ipairs(screen.grids[1]) do for j, ch in ipairs(r) do if ch == "M" then row, col = i, j end end end
  gear(function() screen.page, screen.row, screen.col = 1, row, col screen:action("z") end)
  check("a letter touched there is typed on both", k.text == typed .. "M" and both(), k.text)
  gear(function() screen.row, screen.col = 0, 3 screen:action("z") end)
  check("its page key turns both", k.page == "lower" and both(), k.page)
  gear(function() screen.row, screen.col = 0, 9 screen:action("z") end)
  check("its DEL takes one from both", k.text == typed and both(), k.text)
  check("ours is still the one up", Ng.typing() and not Ng.state().failed, Ng.state().failed)
  -- (a mark the game has and ours hasn't: the game's own to type)
  local has = {}
  for _, page in ipairs({ "upper", "lower", "marks" }) do Kb.put(k, k.text, page, nil, clock) for i = 1, 60 do k.cur = i local c = Kb.key(k) if c then has[c] = true end end end
  k.cur = 1
  step()
  local pg, r3, c3
  for g3 = 1, 3 do for i, r in ipairs(screen.grids[g3] or {}) do for j, ch in ipairs(r) do
    if not pg and ch ~= " " and ch ~= "" and not has[ch] then pg, r3, c3 = g3, i, j end
  end end end
  if pg then
    local ch = screen.grids[pg][r3][c3]
    gear(function() screen.page, screen.row, screen.col = pg, r3, c3 screen:action("z") end)
    check("a mark ours hasn't is typed there and shown here", k.text == typed .. ch and table.concat(screen.name) == k.text, k.text)
    gear(function() screen.row, screen.col = 0, 9 screen:action("z") end)
  end
  check("as it was", k.text == typed and both(), k.text)
  env.gear = false
end
step("escape") step("z") run(0.1)
check("told the name", t.intro.name == typed and game.namingScreen == nil, t.intro.name)
check("is it right?", t.mode == "confirmName" and R.menu == "yesno" and R.lines[1]:find(typed, 1, true) ~= nil, R.lines[1])
touch(1)
for _ = 1, 6000 do if t.mode ~= "oak" then break end step() if R.arrow then step("z") end end
check("shrinking", t.mode == "shrink")
local most = 0
for _ = 1, 400 do if not game.title then break end step() most = math.max(most, R.gone or 0) end
check("gone into the world", most > 0.9 and game.title == nil, most)
check("the game begins with them", born ~= nil and born[2] == typed and born[1] == require("src.core.game4.Actors").female)
check("nothing left up", port.at() == false)
check("nothing failed", not Ng.state().failed, Ng.state().failed)

-- ------- off, and both screens: the game's own
game.title, t.mode = t, "tutorial"
env.on = false
run(0.7)
check("off", Ng.isUp() == false)
env.on, game.dualScreen, game.options = true, true, { dualScreen = true }
check("both screens: the game's own", port.at() == false)
game.options = nil
check("nothing to ask: taken for both", H.both(game) == true)
game.dualScreen = false
check("one screen", H.both(game) == false)
print(bad == 0 and ("gen4_newgame_test: %d checks passed"):format(n) or ("gen4_newgame_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
