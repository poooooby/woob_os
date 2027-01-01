-- Standalone: luajit mods/woob_os/tests/startpad_test.lua [game] (from the gen1recomp root; needs that cart
-- imported, Emerald by default).
--
-- The START menu for touch (src/startpad.lua, src/apps/startpad_view.lua): off unless turned on; the game's own menu
-- decides (a key sets its cursor and confirms); every row of the list is a key, other mods' too -- a stand-in for one
-- it doesn't know, the glyph and colour its mod gave it otherwise; held (or SELECT), a key goes elsewhere and the
-- order is kept, rows that come and go keeping their places; a controller's ring; a swipe or a tap on the field puts it
-- away; the title screen's question; Emerald's PokéNav lesson and OmniUI: the game's own; upright and wide; no garbage.
package.path = "./?.lua;./?/init.lua;" .. package.path

local T = require("tests.modkit")
local GAME = arg[1] or "emerald"

local clock = 100
local function noop() end
local fontOf = {}
local function newFont(px, size)
  if type(px) ~= "number" then px = size or 12 end
  local f = fontOf[px]
  if not f then
    f = { getWidth = function(_, s) return #tostring(s) * px * 0.55 end, getHeight = function() return px * 1.2 end,
          getWrap = function(_, s) return 0, { s } end }
    fontOf[px] = f
  end
  return f
end
local G = setmetatable({ newFont = newFont, getFont = function() return newFont(12) end,
                         getDimensions = function() return 1080, 2400 end,
                         newMesh = function() error("no meshes headless") end },
                       { __index = function() return noop end })
love = { timer = { getTime = function() return clock end }, graphics = G }

require("src.core.GameVersion").set(GAME)
do
  local CacheBlob = require("src.import.CacheBlob")
  require("src.core.game3.dataset").cache = function()
    return {
      read = function(_, rel)
        local f = io.open(GAME .. "/" .. rel, "rb")
        if not f then return nil end
        local bytes = f:read("*a")
        f:close()
        return CacheBlob.decode(rel, bytes)
      end,
      exists = function(_, rel)
        local f = io.open(GAME .. "/" .. rel, "rb")
        if f then f:close() end
        return f ~= nil
      end,
    }
  end
end

local run = T.sdk.loadMods({ "mods/woob_os" }, { data = {}, generation = 3 })
T.eq(#run.errors, 0, "loads clean (" .. tostring(run.errors[1]) .. ")")
run.loader.events:emit("game.ready", {})
local X = run.loader.exports.woob_os
-- (an update's notice stays out of the way)
if X and X._test and X._test.env.notice then X._test.env.notice.WAIT = math.huge end
local Sp, V, Sh = X._test.startPad, X._test.startView, X._test.shell
T.check(Sp ~= nil and V ~= nil, "it's there")
local Settings = X._test.settings
if Settings then Settings.cache = { read = function() return nil end, write = noop } end
local opts = run.loader.modOptions
opts.woob_os = opts.woob_os or {}
local o = opts.woob_os

local SM, Stack = require("src.ui.game3.start_menu"), require("src.ui.game3.stack")
local show0 = SM.show
Sp.wrap()
T.check(SM.show == show0 and SM.__woobOsStart.impl == Sp, "wrapped once")

-- the game's list, stood in: what each row does noted down
local did = {}
local extra = {}
local gone = {}
local RSEXIT = false
local own = SM.__woobOsStart.own
local function data()
  return { exitConfirms = not RSEXIT, build = function()
    local out = {}
    for _, r in ipairs({ { "pokedex", "POKéDEX" }, { "pokemon", "POKéMON" }, { "bag", "BAG" }, { "trainer", "RED" }, { "save", "SAVE" },
                         { "option", "OPTION" }, { "exit", "EXIT" } }) do
      if not gone[r[1]] then out[#out + 1] = { id = r[1], label = r[2] } end
    end
    return out, "normal"
  end }
end
package.loaded["tests.start_data"] = data()
local Profile = require("src.core.game3.profile")
Profile.forSession = function() return { ui = { startMenu = "tests.start_data" } } end
run.loader.hooks:wrap("ui.start_menu.items", function(nxt, game, items)
  local list = nxt(game, items)
  for _, e in ipairs(extra) do table.insert(list, #list, e) end
  -- (what the game's rows open isn't this test's: noted)
  for _, e in ipairs(list) do
    local id = e.id or e.label
    if id ~= "exit" and not e.keep then e.onSelect = function() did[#did + 1] = id end end
  end
  return list
end, 5000)

local held = {}
local game = { input = { wasPressed = function(_, k) return held[k] == true end, isDown = function() return false end } }
local mon = function(hp, most) return { species = 25, hp = hp, maxHp = most, level = 5 } end
local s = { party = { mon(20, 20), mon(3, 20), mon(0, 20) }, name = "RED", money = 1234, map = "X", options = {} }
local VP = { width = 1080, height = 2400, gameX = 60, gameY = 880, gameWidth = 960, gameHeight = 640, scale = 4 }
local WIDE = { width = 2400, height = 1080, gameX = 390, gameY = 0, gameWidth = 1620, gameHeight = 1080, scale = 6 }
local function frames(n, vp)
  local up
  for _ = 1, n or 1 do
    clock = clock + 1 / 60
    up = Sp.frame(G, vp or VP, clock)
  end
  return up
end
local function step(key)
  held = key and { [key] = true } or {}
  SM.update()
  if key == "up" then SM.move(-1) elseif key == "down" then SM.move(1) elseif key == "a" then SM.confirm()
  elseif key == "b" or key == "start" then SM.cancel() end
  held = {}
end
local function open()
  if SM.open then SM.close(true) end
  frames(30)
  did = {}
  SM.show({ session = s, game = game })
  return frames(60)
end
local function ptr(phase, x, y) return Sp.pointer({ phase = phase, id = 1, x = x, y = y }) end
local function tap(id)
  local x, y = V.at(id)
  T.check(x ~= nil, "a key " .. id)
  if not x then return end
  ptr("pressed", x, y)
  frames(4)
  ptr("released", x, y)
  frames(12)
  step(nil)
end
local m = Sp.state().m
local function keys() local t = {} for i = 1, m.nTiles do t[i] = m.tiles[i].key end return table.concat(t, " ") end
local function idOf(key) for i = 1, m.nTiles do if m.tiles[i].key == key then return V.TILE + i end end end

-- ------- when it's up
T.check(not open(), "off unless turned on")
local drew = 0
local realDraw = own.draw
o.touchStart = true
T.check(open(), "on: up")
o.modernUi = false
T.check(not frames(1), "Modern UI off: not up")
o.modernUi = nil
T.check(frames(5), "up again")
T.eq(keys(), "pokedex " .. (keys():find("woob_watch") and "bag woob_watch trainer" or "bag trainer") .. " option exit", "the game's rows, in its order")
T.eq(m.party.label .. "|" .. m.save, "PARTY|SAVE", "the party and SAVE have places of their own")
T.check(m.bars[1].k == 1 and m.bars[2].k == 0.15 and m.bars[3].k == 0, "the party's HP")
-- (a condition's tag: each one's, none for a healthy or a fainted one; drawn)
do
  for id, v in ipairs({ 0x08, 0x40, 0x03, 0x20, 0x10 }) do
    s.party[1].status, s.party[3].status = v, v
    open()
    T.check(m.bars[1].st == id and type(m.bars[1].word) == "string", "condition " .. id .. " on its Pokemon")
    T.check(m.bars[2].st == nil and m.bars[3].st == nil, "none on a healthy or a fainted one")
  end
  s.party[1].status, s.party[3].status = nil, nil
  open()
  T.check(m.bars[1].st == nil, "cured: no tag")
end
T.eq(m.tiles[#m.tiles].label, "TITLE SCREEN", "an EXIT that leaves the game says so")
for _, id in ipairs({ V.PARTY, V.SAVE, V.CLOSE, V.TILE + 1, V.TILE + m.nTiles }) do
  local x, y = V.at(id)
  T.check(x and y > 1200 and y < 2400 and x > 0 and x < 1080, "key " .. id .. " in the lower half")
end

-- ------- taps
tap(V.PARTY)
T.eq(did[1], "pokemon", "POKéMON: the game's row")
tap(idOf("bag"))
T.eq(did[2], "bag", "BAG")
T.eq(SM.ENTRIES[SM.cursor].id, "bag", "the game's cursor on it")
tap(V.SAVE)
T.eq(did[3], "save", "SAVE")
do
  local x, y = V.at(V.SAVE)
  ptr("pressed", x, y)
  frames(3)
  ptr("moved", x, y - 700)
  ptr("released", x, y - 700)
  frames(12)
  step(nil)
  T.eq(#did, 3, "a finger slid off: nothing")
end
T.check(ptr("pressed", 500, 300) == true and ptr("released", 500, 300) == true, "a touch on the field is ours")
step(nil)
T.check(not SM.open, "and puts it away")
T.check(frames(2) and not Sp.isUp(), "sliding off, the field the player's already")
T.check(not frames(30), "gone")
T.check(ptr("pressed", 500, 300) == nil, "touches the game's again")
open()
tap(V.CLOSE)
T.check(not SM.open, "CLOSE")
open()
do
  local x, y = V.at(V.PARTY)
  ptr("pressed", x, y)
  frames(2)
  ptr("moved", x, y + 400)
  ptr("released", x, y + 400)
  step(nil)
  T.check(not SM.open and #did == 0, "pulled down: put away, nothing pressed")
end

-- ------- other mods' rows
extra = { { id = "play_nav", label = "NAVIPLAY" }, { label = "No id, row" }, { id = "nice", label = "NICE", glyph = "flame", color = { 10, 20, 30 } } }
T.check(open(), "with other mods' rows")
local nav, bare, nice = m.tiles[idOf("play_nav") - V.TILE], m.tiles[idOf("=No id  row") - V.TILE], m.tiles[idOf("nice") - V.TILE]
T.check(nav and nav.other and nav.glyph == "cube" and nav.label == "NAVIPLAY" and type(nav.color) == "table", "one it doesn't know: a stand-in")
T.check(bare and bare.label == "NO ID, ROW", "one without an id: by its words")
T.check(nice and nice.glyph == "flame" and nice.color[2] == 20, "one with a look of its own: that")
tap(idOf("play_nav"))
T.eq(did[1], "play_nav", "it does what its mod says")
do
  local c = nav.color
  open()
  T.check(m.tiles[idOf("play_nav") - V.TILE].color == c, "the same colour each time")
end
-- (more rows than there's room for: scrolled)
for i = 1, 8 do extra[#extra + 1] = { id = "more" .. i, label = "MORE " .. i } end
T.check(open() and m.nTiles > 9, "a long list")
T.check(V.at(V.TILE + m.nTiles) == nil, "its last not in sight")
do
  local x, y = V.at(V.TILE + 5)
  ptr("pressed", x, y)
  frames(2)
  ptr("moved", x, y - 700)
  frames(40)
  ptr("released", x, y - 700)
  frames(40)
  step(nil)
  T.check(#did == 0 and SM.open and V.at(V.TILE + m.nTiles) ~= nil, "dragged up: there it is, nothing pressed")
  local top = Sp.state().scroll
  T.check(V.at(V.LESS) and not V.at(V.MORE), "at the foot: an arrow up only")
  tap(V.LESS)
  frames(40)
  T.check(#did == 0 and SM.open and Sp.state().scroll < top and Sp.state().scroll > 0, "the arrow: a row up")
  T.check(V.at(V.LESS) and V.at(V.MORE), "in between: both")
  for _ = 1, 6 do if V.at(V.MORE) then tap(V.MORE) frames(40) end end
  T.eq(Sp.state().scroll, top, "down again to the last")
end
-- (on a wide screen the rows dragged back, the finger drifting right: the rows, not the menu put away)
do
  open()
  frames(20, WIDE)
  T.check(V.at(V.MORE) and not V.at(V.LESS), "wide: more below, and an arrow says so")
  local x, y = V.at(V.TILE + 5)
  local function drag(dx, dy)
    ptr("pressed", x, y)
    frames(2, WIDE)
    for i = 1, 10 do ptr("moved", x + dx * i / 10, y + dy * i / 10) frames(1, WIDE) end
    ptr("released", x + dx, y + dy)
    step(nil)
    frames(20, WIDE)
  end
  drag(0, -500)
  T.check(SM.open and Sp.state().scroll > 0, "wide: dragged up")
  drag(300, 500)
  T.check(SM.open and Sp.state().scroll == 0, "wide: dragged back down, drifting right: still open")
  drag(400, 60)
  T.check(not SM.open, "wide: slid right: put away")
  open()
end
extra = { extra[1] }

-- ------- its order
o.x = nil
open()
local first = keys()
do
  local a, b = idOf("pokedex"), idOf("bag")
  local x, y = V.at(a)
  local x2, y2 = V.at(b)
  ptr("pressed", x, y)
  frames(20)
  T.check(m.held == nil, "not held long enough yet")
  frames(12)
  T.check(m.held and m.held.key == "pokedex", "held: picked up")
  ptr("moved", (x + x2) / 2, y)
  frames(2)
  ptr("moved", x2, y2)
  frames(10)
  T.eq(m.tiles[2].key, "pokedex", "carried over the next: they change places")
  ptr("released", x2, y2)
  frames(10)
  step(nil)
  T.check(m.held == nil and #did == 0 and SM.open, "let go: put down, nothing opened")
end
local second = keys()
T.check(second ~= first and second:find("^bag pokedex"), "the order: " .. second)
open()
T.eq(keys(), second, "kept")
tap(idOf("pokedex"))
T.eq(did[1], "pokedex", "each still itself")
-- (a row gone for a while, one new)
gone.bag = true
open()
T.check(not keys():find("bag"), "no Bag for now")
local pd = idOf("pokedex") - V.TILE
do
  local x, y = V.at(V.TILE + pd)
  local x2, y2 = V.at(V.TILE + pd + 1)
  ptr("pressed", x, y) frames(32) ptr("moved", x2, y2) frames(4) ptr("released", x2, y2) frames(4)
end
gone.bag = nil
extra[2] = { id = "fresh", label = "FRESH" }
open()
T.eq(m.tiles[1].key, "bag", "the Bag back where it was")
local list = keys()
T.check(list:find("play_nav fresh"), "a new row after the one it follows in the game's list: " .. list)

-- ------- by buttons
open()
m.focus = false
step("right")
frames(2)
T.check(m.focus, "a direction shows the ring")
m.sel = V.PARTY
step("down")
T.eq(m.sel, V.TILE + 1, "down: the first key")
step("right")
T.eq(m.sel, V.TILE + 2, "right: the next")
step("down")
T.eq(m.sel, V.TILE + 5, "down: under it")
step("left") step("left")
T.eq(m.sel, V.TILE + 6, "left, round its row")
step("a")
T.eq(did[1], m.tiles[6].key, "A: it")
m.sel = V.TILE + 1
local k1 = m.tiles[1].key
step("select")
T.check(m.held and m.held.key == k1, "SELECT: picked up")
step("right")
T.check(m.tiles[2].key == k1 and m.sel == V.TILE + 2, "moved along")
step("a")
T.check(m.held == nil and #did == 1, "A: put down")
m.sel = V.SAVE
step("right")
T.eq(m.sel, V.CLOSE, "from SAVE to CLOSE")
step("down")
T.eq(m.sel, V.PARTY, "down, round to the top")
step("b")
T.check(not SM.open, "B: put away")

-- ------- Kanto Gear shows the game's own list: its cursor and the ring are one
open()
local function rowOf(id) for i, e in ipairs(SM.ENTRIES) do if e.id == id then return i end end end
m.sel = V.TILE + 1
step()
step("right")
T.eq(SM.ENTRIES[SM.cursor].id, m.tiles[2].id, "a step of the ring: the game's cursor there")
SM.cursor = rowOf("option")
step()
T.eq(m.tiles[m.sel - V.TILE] and m.tiles[m.sel - V.TILE].id, "option", "the game's cursor moved: the ring there")
SM.cursor = rowOf("bag")
step()
T.eq(m.tiles[m.sel - V.TILE] and m.tiles[m.sel - V.TILE].id, "bag", "and on to another")
SM.cursor = rowOf("save")
step()
T.eq(m.sel, V.SAVE, "on SAVE, a key of its own")
SM.cursor = rowOf("bag")
step("a")
T.eq(did[#did], "bag", "put on a row and A at once, as a touch there is: that row")

-- ------- the title screen's question
open()
tap(idOf("exit"))
frames(40)
T.check(SM._confirmExit and m.scene == "quit" and m.sel == V.NO, "EXIT asks, on No")
tap(V.NO)
frames(40)
T.check(not SM._confirmExit and SM.open and m.scene == "menu", "No: back")
tap(idOf("exit"))
frames(40)
local left = 0
game.returnToTitle = function() left = left + 1 end
local RT = package.loaded["src.core.game3.runtime"]
local g0 = RT and RT._game
if RT then RT._game = nil end
tap(V.YES)
if RT then RT._game = g0 end
T.eq(left, 1, "Yes: to the title screen")
RSEXIT = true
package.loaded["tests.start_data"] = data()
open()
T.check(idOf("exit") == nil and Sp.state().exit ~= nil, "an EXIT that only closes is CLOSE")
tap(V.CLOSE)
T.check(not SM.open, "CLOSE closes")
RSEXIT = false
package.loaded["tests.start_data"] = data()

-- ------- a wide screen ; what's the game's
open()
T.check(frames(20, WIDE), "a wide screen: up")
for _, id in ipairs({ V.PARTY, V.SAVE, V.CLOSE, V.TILE + 1 }) do
  local x, y = V.at(id)
  T.check(x and x > 1200 and x < 2400 and y > 0 and y < 1080, "key " .. id .. " at the right")
end
SM._tutorial = true
T.check(not frames(1), "Emerald's PokéNav lesson: the game's own menu")
SM._tutorial = false
Stack.push("bag", { isMenu = true })
T.check(not frames(1), "a screen over it: not drawn")
T.check(ptr("pressed", 500, 2000) == nil, "nor pressed")
Stack.pop("bag")
T.check(frames(3), "back under it: up at once")

-- ------- the touch pad put away while it's up
do
  local TC = require("src.core.TouchControls")
  TC.enabled = true
  Sh.frame({}, VP)
  T.check(TC.enabled == false, "the touch pad stands down")
  SM.close(true)
  for _ = 1, 30 do
    clock = clock + 1 / 60
    Sh.frame({}, VP)
  end
  T.check(TC.enabled == true, "and comes back")
end

-- ------- garbage
open()
frames(300)
do
  local best = math.huge
  for _ = 1, 6 do
    collectgarbage("collect") collectgarbage("stop")
    local a = collectgarbage("count")
    frames(100)
    best = math.min(best, (collectgarbage("count") - a) / 100)
    collectgarbage("restart")
  end
  T.check(best < 0.5, ("next to no garbage (%.3f KB a frame)"):format(best))
end

T.finish("woob_os touch START menu (" .. GAME .. ")")
