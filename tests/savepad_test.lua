-- Standalone: luajit mods/woob_os/tests/savepad_test.lua [game] (from the gen1recomp root; needs that cart
-- imported, Emerald by default).
--
-- The save screen for touch (src/savepad.lua, src/apps/savepad_view.lua): the game asks, writes and goes on, ours only
-- answers; "Saving" on the screen before the write, one write however often it's tapped; No every way out; a failed
-- write said so. The write itself is stood in for: nothing reaches the disk.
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
local Sp, Sv, V, Sh = X._test.startPad, X._test.savePad, X._test.startView, X._test.shell
T.check(Sv ~= nil and V ~= nil, "it's there")
local Settings = X._test.settings
if Settings then Settings.cache = { read = function() return nil end, write = noop } end
local opts = run.loader.modOptions
opts.woob_os = opts.woob_os or {}
local o = opts.woob_os

local SaveMenu, SM, Stack = require("src.ui.game3.save_menu"), require("src.ui.game3.start_menu"), require("src.ui.game3.stack")
Sp.wrap()
local show0 = SaveMenu.show
Sv.wrap()
T.check(SaveMenu.show == show0 and SaveMenu.__woobOsSave.impl == Sv, "wrapped once")

-- the write, stood in for: nothing reaches the disk
local RT, Bridge = require("src.core.game3.runtime"), require("src.core.game3.bridge")
local wrote, answer, slow = 0, true, 0
local atWrite
Bridge.persistSessionOnly = noop
RT._mod = {}
local game = { input = { wasPressed = function() return false end, isDown = function() return false end },
               saveGame = function() wrote = wrote + 1 clock = clock + slow atWrite = Sv.state().page.kind return answer end }
RT._game = game
local has = false
require("src.core.SaveData").load = function() return has and {} or nil end
local mon = function(hp, most) return { species = 25, hp = hp, maxHp = most, level = 5 } end
local s = { party = { mon(20, 20), mon(3, 20), mon(0, 20) }, name = "RED", money = 1234, options = {}, version = GAME,
            playtime = { hours = 12, minutes = 5 } }
SaveMenu.hasDex = function() return true end
SaveMenu.countDex = function() return 42 end
SaveMenu.countBadges = function() return 3 end
local RSE = GAME == "emerald" or GAME == "ruby" or GAME == "sapphire"
SaveMenu.layout = function() return GAME == "emerald" and "emerald" or RSE and "rs" or "frlg" end

local VP = { width = 1080, height = 2400, gameX = 60, gameY = 880, gameWidth = 960, gameHeight = 640, scale = 4 }
local WIDE = { width = 2400, height = 1080, gameX = 390, gameY = 0, gameWidth = 1620, gameHeight = 1080, scale = 6 }
local st = Sv.state
-- (the game's order: its step, then the draw)
local function frames(n, vp)
  local up
  for _ = 1, n or 1 do
    clock = clock + 1 / 60
    if SaveMenu.open then SaveMenu.update(1 / 60) end
    up = Sv.frame(G, vp or VP, clock)
  end
  return up
end
local closed = 0
local function open()
  if SaveMenu.open then SaveMenu.close() end
  Stack.clear()
  wrote, closed, atWrite = 0, 0, nil
  SaveMenu.show({ session = s, game = game, onClose = function() closed = closed + 1 end })
  return frames(40)
end
local function ptr(phase, x, y) return Sv.pointer({ phase = phase, id = 1, x = x, y = y }) end
local function tapAt(x, y) ptr("pressed", x, y) frames(4) ptr("released", x, y) end
local function tap(id)
  local x, y = V.at(id)
  T.check(x ~= nil, "a key " .. id)
  if x then tapAt(x, y) end
end
local YES, NO = V.SAVE, V.CLOSE

-- ------- when it's up
T.check(not open(), "off unless turned on")
o.touchStart = true
T.check(open() and st().up, "on: up")
T.eq(st().page.kind, "ask", "it asks")
T.eq(st().page.nStats .. "|" .. st().page.stats[1].value .. "|" .. st().page.stats[2].value .. "|" .. st().page.stats[3].value, "3|3|42|12:05", "what's been done")
for _, id in ipairs({ YES, NO }) do
  local x, y = V.at(id)
  T.check(x and y > 1200 and y < 2400 and x > 0 and x < 1080, "answer " .. id .. " in the lower half")
end

-- ------- No, every way
tap(NO)
frames(6)
T.check(not SaveMenu.open and closed == 1 and wrote == 0, "Cancel: put away, nothing written")
T.check(ptr("pressed", 500, 300) == nil, "touches the game's again")
open()
tapAt(500, 300)
frames(3)
T.check(not SaveMenu.open and wrote == 0, "the field tapped: No")
open()
do
  local x, y = V.at(YES)
  ptr("pressed", x, y) frames(3) ptr("moved", x, y + 90) ptr("moved", x, y + 500) ptr("released", x, y + 500)
  frames(6)
  T.check(not SaveMenu.open and wrote == 0, "swept down from Save: No")
end
open()
do
  local x, y = V.at(YES)
  ptr("pressed", x, y) frames(3) ptr("moved", x, y - 700) ptr("released", x, y - 700)
  frames(12)
  T.check(SaveMenu.open and st().page.kind == "ask" and wrote == 0, "a finger slid off Save: nothing")
end

-- ------- saved over
local function toSaved()
  has = true
  open()
  tap(YES)
  frames(6)
  T.eq(st().page.kind, "over", "Save: asks to overwrite")
  T.eq(wrote, 0, "nothing written yet")
  frames(20)
  tap(YES)
end
toSaved()
frames(60)
T.check(wrote == 1, "written once (" .. wrote .. ")")
T.eq(atWrite, "saving", "with Saving on the screen by then")
if RSE then
  frames(40)
  T.check(not SaveMenu.open and closed == 1, "said for a second, then on by itself")
else
  T.check(SaveMenu.open and st().page.kind == "saved", "said until it's answered")
  frames(200)
  T.check(SaveMenu.open, "still")
  tapAt(500, 1500)
  frames(6)
  T.check(not SaveMenu.open and closed == 1, "a tap anywhere: on")
end
-- (twice, fast)
toSaved()
do
  local x, y = V.at(YES)
  for _ = 1, 4 do ptr("pressed", x, y) frames(1) ptr("released", x, y) frames(1) end
  frames(20)
  T.eq(wrote, 1, "tapped again and again: one write")
end
-- (a slow write: the game's own box never seen)
do
  local seen = 0
  slow = 3
  toSaved()
  for _ = 1, 30 do
    clock = clock + 1 / 60
    if SaveMenu.open then SaveMenu.update(1 / 60) end
    Sv.onDraw(function() seen = seen + 1 end)
    Sv.frame(G, VP, clock)
  end
  slow = 0
  T.check(wrote == 1 and seen == 0, "three seconds of writing: ours all along (" .. seen .. ")")
end
-- (no save yet: Ruby / Sapphire / Emerald don't ask twice)
if RSE then
  has = false
  open()
  tap(YES)
  frames(20)
  T.check(wrote == 1, "a first save: one question")
end

-- ------- a write that fails
answer = false
toSaved()
frames(40)
T.eq(st().page.kind, "failed", "it says it wasn't saved")
frames(100)
T.check(SaveMenu.open and V.at(YES) ~= nil, "and waits")
tap(YES)
frames(6)
T.check(not SaveMenu.open, "OK: back")
answer = true

-- ------- by buttons
has = true
open()
SaveMenu.move(1)
frames(1)
T.check(st().m.focus and st().m.sel == NO, "a direction: Cancel, with its ring")
SaveMenu.move(1)
SaveMenu.confirm()
frames(4)
T.eq(st().page.kind, "over", "A: the next question")
SaveMenu.confirm()
SaveMenu.confirm()
SaveMenu.cancel()
frames(20)
T.eq(wrote, 1, "A again: written, B can't stop it halfway")
open()
SaveMenu.cancel()
T.check(not SaveMenu.open, "B: put away")

-- ------- with START under it
open()
SaveMenu.close()
frames(30)
SM.open = true
Stack.push("start", SM)
SaveMenu.show({ session = s, game = game })
frames(1)
T.check(st().m.slide == 1, "from START: the sheet's there already")
SaveMenu.close()
T.check(not frames(1), "No: at once START's")
SM.open = false
Stack.clear()

-- ------- a wide screen ; what's the game's
T.check(open() and frames(20, WIDE), "a wide screen: up")
for _, id in ipairs({ YES, NO }) do
  local x, y = V.at(id)
  T.check(x and x > 1200 and x < 2400 and y > 0 and y < 1080, "answer " .. id .. " at the right")
end
Stack.push("x", { isMenu = true })
T.check(not frames(1) and ptr("pressed", 500, 2000) == nil, "a screen over it: neither drawn nor pressed")
Stack.pop("x")
T.check(frames(3), "back")

-- ------- the touch pad put away while it's up
do
  local TC = require("src.core.TouchControls")
  TC.enabled = true
  Sh.frame({}, VP)
  T.check(TC.enabled == false, "the touch pad stands down")
  SaveMenu.close()
  for _ = 1, 30 do clock = clock + 1 / 60 Sh.frame({}, VP) end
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
    for _ = 1, 100 do clock = clock + 1 / 60 Sv.frame(G, VP, clock) end
    best = math.min(best, (collectgarbage("count") - a) / 100)
    collectgarbage("restart")
  end
  T.check(best < 0.5, ("next to no garbage (%.3f KB a frame)"):format(best))
end
T.check(not st().failed, "never failed")

T.finish("woob_os touch save screen (" .. GAME .. ")")
