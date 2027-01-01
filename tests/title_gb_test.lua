-- Standalone: luajit mods/woob_os/tests/title_gb_test.lua [red|blue|yellow|gold|silver|crystal] (from the gen1recomp
-- root; needs that cart imported, Crystal by default).
--
-- The title menu and the New Game screens on the Game Boy games (src/gb/title.lua, src/gb/newgame.lua): the engine's own
-- screens on its own stack -- the list, Prof. Oak's text boxes, boy or girl, the clock, the names -- read and answered.
package.path = "./?.lua;./?/init.lua;" .. package.path
local T = require("tests.modkit")
local GAME = arg[1] or "crystal"
local GEN = (GAME == "red" or GAME == "blue" or GAME == "yellow") and 1 or 2

local clock = 100
local function noop() end
local fontOf = {}
local function newFont(px, size)
  if type(px) ~= "number" then px = size or 12 end
  local f = fontOf[px]
  if not f then
    f = { getWidth = function(_, s) return #tostring(s) * px * 0.55 end, getHeight = function() return px * 1.2 end,
          getWrap = function(_, s) return 0, { s } end, setFallbacks = noop }
    fontOf[px] = f
  end
  return f
end
love = require("tests.love_stub")
local function image() return { getWidth = function() return 56 end, getHeight = function() return 56 end, getDimensions = function() return 56, 56 end, setFilter = noop } end
local G = setmetatable({ newFont = newFont, getFont = function() return newFont(12) end,
                         newImage = image, newMesh = function() error("no meshes headless") end, newCanvas = function() error("no canvases headless") end },
                       { __index = function() return noop end })
love.graphics = G
-- (each reading a hair later than the last, as a real clock's are)
love.timer = { getTime = function() clock = clock + 1e-6 return clock end }

local data
require("src.core.GameVersion").set(GAME)
if GEN == 2 then
  local function lua(n) return assert(loadfile(GAME .. "/data/generated/" .. n .. ".lua"))() end
  data = { pokemon = lua("pokemon"), items = lua("items"), moves = lua("moves"), type_chart = lua("type_chart"), gen2Pokedex = lua("pokedex"),
           gen2Landmarks = lua("landmarks"), gen2Maps = lua("maps"), gen2Encounters = lua("encounters"), gen2Marts = lua("marts"),
           gen2Icons = lua("icons"), gen2Tilesets = lua("tilesets"), gen2Palettes = lua("palettes"), text = lua("rom_text"),
           gen2EventTables = lua("events"), gen2Constants = lua("constants"), gen2Scripts = lua("scripts"), gen2Text = lua("text"), audio = { sfx = {} } }
else
  data = require("src.core.Data")
  if not data.text_pointers then data:load() end
  -- (the engine's own data folder may be older than the cart's: the battle's words from the cart)
  for k, v in pairs(assert(loadfile(GAME .. "/data/generated/text.lua"))()) do if data.text[k] == nil then data.text[k] = v end end
end

local FsIo, SS = require("tests.fs_io"), require("src.core.SaveSerializer")
local inner = FsIo.new(".")
local fs = setmetatable({ write = function() return true end }, { __index = inner })
function fs.read(p)
  local body = inner.read(p)
  if p ~= "options.lua" or type(body) ~= "string" then return body end
  local t = SS.decode(body)
  if type(t) ~= "table" then return body end
  t.mods, t.modsByVersion = t.mods or {}, t.modsByVersion or {}
  t.mods.woob_os = true
  t.modsByVersion[GAME] = t.modsByVersion[GAME] or {}
  for _, b in pairs(t.modsByVersion) do if type(b) == "table" then b.woob_os = true end end
  return SS.encode(t)
end
function fs.load(p)
  if p ~= "options.lua" then return inner.load(p) end
  local body = fs.read(p)
  if not body then return nil, "none" end
  return (loadstring or load)(body, "@options.lua")
end
function fs.getInfo(p) if p == "mods" then return { type = "directory" } end return inner.getInfo(p) end
function fs.getDirectoryItems(p) if p == "mods" then return { "woob_os" } end return inner.getDirectoryItems(p) end

local run = T.sdk.loadMods({ "mods/woob_os" }, { generation = GEN, data = data, fs = fs })
T.eq(#run.errors, 0, "loads clean on " .. GAME .. " (" .. tostring(run.errors[1]) .. ")")
local X = run.loader.exports.woob_os._test
-- (an update's notice stays out of the way)
if X and X.env.notice then X.env.notice.WAIT = math.huge end
X.settings.cache = { read = function() return nil end, write = noop }
X.settings.set("noticesSeen", "")
-- (OmniUI beside it, its own screens switched off but where a check below turns them on)
run.loader.mods.omni_ui = { enabled = true, id = "omni_ui", manifest = { id = "omni_ui", version = "1.0.0" } }
run.loader.exports.omni_ui = {}
run.loader.modOptions.omni_ui = { overlay = false }
local omni = run.loader.modOptions.omni_ui
local Ti, TV, Ng, NV = X.titleMenu, X.titleView, X.newGame, X.newGameView
T.check(Ti and TV and Ng and NV, "they're there")
local tapped = {}
local stack = setmetatable({}, { __index = require("src.core.StateStack") })
stack:init()
local save = GEN == 2 and require("src.core.gen2.Save").newGame() or require("src.core.SaveData").newGame()
local down = {}
local input = { wasPressed = function(_, k) return down[k] == true end, isDown = function() return false end, pressQueue = {}, state = {},
                sourcePress = function(_, b) tapped[#tapped + 1] = b end, sourceRelease = noop }
local game = { data = data, save = save, stack = stack, input = input, phase = "play", mods = run.loader, options = save.options or {} }
local world = { acceptsMenuInput = function() return true end, events = { get = function() return false end }, playSfxNamed = noop }
if GEN == 2 then game.world = world else
  game.overworld = setmetatable({ isOverworld = true, player = {}, update = noop, draw = noop }, { __index = require("src.world.OverworldController") })
  stack.states[1] = game.overworld
end
run.loader.events:emit("game.ready", { game = game })
local opts = run.loader.modOptions
opts.woob_os = opts.woob_os or {}
local o = opts.woob_os
o.modernUi = true
stack.states = {}
run.loader.hooks:call("render.hud", noop, game, { width = 0, height = 0, gameX = 0, gameY = 0, gameWidth = 0, gameHeight = 0, scale = 1 })
if GEN == 2 then for k, n in pairs({ gen2MenuGfx = "menu_gfx", gen2Diploma = "diploma" }) do data[k] = assert(loadfile(GAME .. "/data/generated/" .. n .. ".lua"))() end end
local TALL = { width = 1080, height = 2400, gameX = 60, gameY = 880, gameWidth = 960, gameHeight = 640, scale = 4 }
local WIDE = { width = 2400, height = 1080, gameX = 390, gameY = 0, gameWidth = 1620, gameHeight = 1080, scale = 6 }
local function frames(W, n, vp, step)
  local up
  for _ = 1, n or 1 do
    clock = clock + 1 / 60
    if step then step() down = {} end
    up = W.frame(G, vp or TALL)
  end
  return up
end
local function tap(W, V, id, n, step)
  local x, y = V.at(id)
  T.check(x ~= nil, "a key " .. id)
  if not x then return end
  W.pointer({ phase = "pressed", id = 1, x = x, y = y })
  frames(W, 4, nil, step)
  W.pointer({ phase = "released", id = 1, x = x, y = y })
  frames(W, n or 20, nil, step)
end
local function push(s) stack.states[#stack.states + 1] = s return s end

-- ------- the title's menu
local went
local function quit() end
if GEN == 2 then
  local MainMenu = require("src.ui.gen2.MainMenu")
  local m = push(MainMenu.new(game, { hasSave = true, save = save, onContinue = function() went = "continue" end, onNewGame = function() went = "new" end, onOption = quit, onExit = quit }))
  local step = function() m:update(1 / 60) end
  T.check(frames(Ti, 60, nil, step) and Ti.isUp(), "the list: up (" .. tostring(Ti.state().failed) .. ")")
  T.eq(Ti.state().m.rows[1].id .. Ti.state().m.rows[2].id, "continuenew", "its own rows")
  omni.overlay = nil
  T.check(not frames(Ti, 2) and not Ti.isUp(), "OmniUI's screens on: its title menu stays")
  omni.overlay = false
  T.check(frames(Ti, 60, nil, step) and Ti.isUp(), "and ours with them off")
  tap(Ti, TV, 2, 20, step)
  T.check(Ti.state().m.scene == "ask" and not went, "New Game over a save: asked")
  tap(Ti, TV, TV.NO, 20, step)
  T.check(Ti.state().m.scene == "menu" and not went, "no")
  tap(Ti, TV, 1, 60, step)
  T.eq(went, "continue", "Continue: straight in, not asked again")
end
stack.states = {}
frames(Ti, 90)

-- ------- Prof. Oak
local Speech = require(GEN == 2 and "src.ui.gen2.OakSpeech" or "src.ui.OakSpeech")
local Box = require("src.render.TextBox")
local function pic() return { getDimensions = function() return 56, 56 end, getWidth = function() return 56 end, getHeight = function() return 56 end, setFilter = noop } end
local oak, me, her, mon, rival = pic(), pic(), pic(), pic(), pic()
local sp = push(setmetatable({ game = game, oakPic = oak, playerPic = me, playerPicFemale = her, marillPic = GEN == 2 and mon or nil,
  demoPic = GEN == 1 and mon or nil, rivalPic = GEN == 1 and rival or nil, demoSpecies = GEN == 2 and "WOOPER" or "NIDORINO", pic = oak, steps = { { who = "rival" } }, step = 0, texts = {} }, Speech))
local box = push(setmetatable({ isTextBox = true, pages = { { "HELLO THERE", "IT'S <PK><MN>" } }, pageIndex = 1, shownSource = { 1, 2 }, charIndex = 4 }, Box))
o.titleMenu = false
T.check(not frames(Ng, 2), "turned off: not up")
o.titleMenu = nil
omni.overlay = nil
T.check(not frames(Ng, 2), "OmniUI's screens on: not up")
omni.overlay = false
T.check(frames(Ng, 30) and Ng.isUp(), "the speech: up (" .. tostring(Ng.state().failed) .. ")")
local R = Ng.state().r
T.eq(R.who .. "|" .. R.lines[1] .. "|" .. R.lines[2] .. "|" .. tostring(R.arrow), "prof|HELLO THERE|IT'S|false", "Prof. Oak, typed as far as it's got")
T.check(not R.book[2]:find("<"), "the game's codes left out")
box.charIndex, box.waiting = 99, true
frames(Ng, 2)
T.check(R.arrow == true, "it waits")
tapped = {}
tap(Ng, NV, NV.ID.ALL)
T.eq(table.concat(tapped, ","), "a", "a tap: one A")
box.waiting, box.done, box.waitButton = nil, true, true
frames(Ng, 1)
T.check(R.arrow == true, "a last page without the game's arrow: ours says so")
sp.pic = mon
frames(Ng, 30)
T.check(R.who == "prof" and R.mon, "the Pokémon beside Prof. Oak")
sp.pic = me
stack.states[#stack.states] = nil

if GAME == "crystal" then
  local Gender = require("src.ui.gen2.GenderSelect")
  save.player = save.player or {}
  local g = push(Gender.new(game, { save = save }))
  if g.typer then g.typer.shown = g.typer.total end
  g.menuOpen = function() return true end
  frames(Ng, 40)
  T.check(R.both and R.menu == "gender" and R.nItems == 2, "a boy and a girl")
  tapped = {}
  tap(Ng, NV, 2)
  T.eq(g.cursor .. table.concat(tapped, ","), "2a", "the girl, by the game's own A")
  stack.states[#stack.states] = nil
end
if GEN == 2 then
  local c = push(require("src.ui.gen2.InitClock").new(game, { save = save }))
  c.phase = "hour"
  frames(Ng, 40)
  T.eq(R.kind .. tostring(R.phase), "clockhour", "the clock")
  local was = c.hour
  local x, y = NV.at(NV.ID.UP)
  T.check(x ~= nil, "its key up")
  Ng.pointer({ phase = "pressed", id = 1, x = x, y = y })
  frames(Ng, 3)
  T.eq(c.hour, (was + 1) % 24, "an hour on")
  frames(Ng, 60)
  T.check(c.hour ~= (was + 1) % 24, "held, it runs")
  Ng.pointer({ phase = "released", id = 1, x = x, y = y })
  frames(Ng, 20)
  stack.states[#stack.states] = nil
end

-- (a name)
local Name = require(GEN == 2 and "src.ui.gen2.NamingScreen" or "src.ui.NamingScreen")
local named
local n = push(Name.new(game, { type = "player", presets = GEN == 1 and { "RED" } or nil, maxLen = 7, onDone = function(s) named = s end }))
n.whiteout, n.choosing = nil, nil
local theirs = 0
Name.__woobOsNewGame.orig = function() theirs = theirs + 1 end
frames(Ng, 40)
T.check(Ng.typing(), "our keyboard (" .. tostring(Ng.state().failed) .. ")")
T.check(R.only and R.only.A and not R.only["@"], "only the letters the game has")
local kb = Ng.state().kb
tap(Ng, NV, NV.ID.KEY + kb.cur, 2)
T.eq(#kb.text, 1, "a letter")
n:update(1 / 60)
T.eq(theirs, 0, "the game's own gets no buttons")
down.start = true
n:update(1 / 60)
down = { a = true }
local typed = kb.text
n:update(1 / 60)
down = {}
T.eq(named, typed, "OK: the game's told")
-- (Kanto Gear shows the game's own keyboard on its screen: one keyboard, two pictures of it)
do
  -- (what one of its functions keeps, by name)
  local function kept(f, name)
    for i = 1, 60 do
      local k, v = debug.getupvalue(f, i)
      if not k then return nil end
      if k == name then return v end
    end
  end
  local deps, port, Kb = kept(Ng.keys, "deps") or kept(kept(Ng.keys, "follow"), "deps"), kept(Ng.keys, "port") or kept(kept(Ng.keys, "follow"), "port"), kept(Ng.keys, "Kb")
  local gear = deps.gear
  deps.gear = function() return true end
  if stack.states[#stack.states] == n then stack.states[#stack.states] = nil end
  named = nil
  local s = push(Name.new(game, { type = "player", presets = GEN == 1 and { "RED" } or nil, maxLen = 7, onDone = function(x) named = x end }))
  s.whiteout, s.choosing = nil, nil
  frames(Ng, 40)
  local k = Ng.state().kb
  local function both(what)
    local text, page, key = port.typed()
    T.eq(text .. " " .. page .. " " .. tostring(key), k.text .. " " .. k.page .. " " .. tostring(Kb.key(k)), what)
  end
  both("with Kanto Gear: the letters, the page and the key on both")
  down.right = true s:update(1 / 60) down = {}
  both("a step on ours is one on the game's")
  -- (a touch there: the game's cursor on the key and a button, let go before it's read)
  local function put(ch)
    local rows = GEN == 2 and s:rows() or s:grid()
    for i, row in ipairs(rows) do for j = 1, #row do if row[j] == ch then s.row, s.col = GEN == 2 and i - 1 or i, GEN == 2 and j - 1 or j return true end end end
  end
  local function press(btn) down[btn] = true s:update(1 / 60) down = {} frames(Ng, 1) end
  theirs = 0
  T.check(put("M"), "an M")
  press("a")
  T.eq(k.text, "M", "a letter touched there is typed")
  both("on both")
  -- (a name's first letter typed: on to the small ones)
  T.eq(k.page, "lower", "small letters after the first")
  press("select")
  T.eq(k.page, "upper", "its page key: the other case")
  both("on both of them")
  press("select")
  T.eq(k.page, "lower", "and back, never the marks it hasn't")
  press("select")
  T.eq(theirs, 0, "the game's own gets no buttons")
  if GEN == 1 and put("<PK>") then
    press("a")
    T.check(k.text == "M" and theirs == 0, "a two-letter tile: left out")
  end
  put("B")
  press("a")
  T.eq(k.text, "MB", "and on")
  press("start")
  T.eq(named, "MB", "its OK takes the name")
  deps.gear = gear
end

-- (into the world)
stack.states = { sp }
sp.shrink = { frame = (Speech.SHRINK_END or 77) / 2 }
frames(Ng, 3)
T.check(R.who == "player" and R.gone > 0.4 and R.gone < 0.6, "smaller and smaller")
sp.shrink = nil
push({ isOpaque = true, update = noop, draw = noop })
T.check(not frames(Ng, 2), "a screen it doesn't know over it: the game's own look")
stack.states = { sp, box }
sp.pic = oak
for name, vp in pairs({ tall = TALL, wide = WIDE }) do
  frames(Ng, 200, vp)
  local best = 1e9
  for _ = 1, 4 do
    collectgarbage() collectgarbage("stop")
    local k = collectgarbage("count")
    for _ = 1, 60 do clock = clock + 1 / 60 Ng.frame(G, vp) end
    best = math.min(best, (collectgarbage("count") - k) / 60)
    collectgarbage("restart")
  end
  T.check(best < 0.5, ("%s: %.2f KB a frame"):format(name, best))
end
-- ------- on unless it's been turned down: the look's notice answered while the option was off kept no value for it
do
  local wrote = 0
  game.mods, game.options = run.loader, game.options or {}
  game.writeOptions = function() wrote = wrote + 1 end
  local function start(seen, stored)
    o.titleMenu = stored
    X.settings.set("noticesSeen", seen)
    run.loader.events:emit("game.ready", { game = game })
    return tostring(o.titleMenu) .. "|" .. tostring(X.env.option("titleMenu"))
  end
  T.eq(start("", nil), "nil|true", "nothing said yet: on, and nothing stored")
  T.eq(start("modernMenus-1", nil), "nil|true", "an earlier notice's answer isn't about it")
  T.eq(wrote, 0, "the options are left alone")
  T.eq(start("modernMenus-1,newLook-1", nil), "false|false", "turned down: off")
  T.check(wrote > 0, "and kept")
  T.eq(start("newLook-1", true), "true|true", "turned on by hand: on")
  T.eq(start("newLook-1,titleMenu-1", nil), "nil|true", "answered with it on: on")
  local No = X.env.notice
  X.settings.set("noticesSeen", "modernMenus-1")
  No.answer(No.NOTICES[#No.NOTICES], nil, game)
  T.eq(start(X.settings.get("noticesSeen"), nil), "nil|true", "Not now leaves it on")
end
T.finish("woob_os title menu and New Game (" .. GAME .. ")")
