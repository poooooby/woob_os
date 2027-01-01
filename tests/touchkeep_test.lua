-- Standalone: luajit mods/woob_os/tests/touchkeep_test.lua [game] (from the gen1recomp root; needs that cart
-- imported, Emerald by default).
--
-- Never locked out of the touch pad (src/touchkeep.lua, src/shell.lua): the game's TOUCH PAD option changed while the
-- pad's put away is what it goes back to, on or off; turned off by touch alone it's asked first; off with nothing else
-- to play with, a touch brings up the key that turns it on again; a screen that can't be drawn leaves the buttons out.
package.path = "./?.lua;./?/init.lua;" .. package.path

local T = require("tests.modkit")
local GAME = arg[1] or "emerald"

local clock = 100
local function noop() end
local fontOf = {}
local function newFont(px, size)
  if type(px) ~= "number" then px = size or 12 end  -- (a face's file or its data, then its size)
  local f = fontOf[px]
  if not f then
    f = { getWidth = function(_, s) return #tostring(s) * px * 0.55 end, getHeight = function() return px * 1.2 end,
          getWrap = function(_, s, wpx)
            -- (by width, as a font wraps: the description card is as tall as its lines)
            s = tostring(s)
            local per = math.max(1, math.floor((wpx or 1e9) / (px * 0.55)))
            local lines = {}
            for i = 1, math.max(1, #s), per do lines[#lines + 1] = s:sub(i, i + per - 1) end
            return 0, lines
          end }
    fontOf[px] = f
  end
  return f
end
local G = setmetatable({ newFont = newFont, getFont = function() return newFont(12) end,
                         newMesh = function() error("no meshes headless") end },
                       { __index = function() return noop end })
G.getDimensions = function() return 1080, 2400 end
G.getWidth, G.getHeight = function() return 1080 end, function() return 2400 end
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
local Sh, Tm, K = X._test.shell, X._test.townmap, X._test.kit
local Stack = require("src.ui.game3.stack")
local TC = require("src.core.TouchControls")
local Tk, env = X._test.touchKeep, X._test.env
local Hk = env.hintKeys
local writes = 0
local game = { options = {}, phase = "field", writeOptions = function() writes = writes + 1 end }
game.applyTouchOptions = function(_, o) TC:applyOptions({ touchControls = o.touchControls, generation = 3 }) end
local VP = { width = 1080, height = 2400, gameX = 0, gameY = 0, gameWidth = 1080, gameHeight = 720, scale = 4.5 }
local function frame(n)
  for _ = 1, n or 1 do
    clock = clock + 1 / 60
    Sh.frame(game, VP)
    Sh.rescue(VP)
  end
end
local function set(on)
  game.options.touchControls = { enabled = on }
  game:applyTouchOptions(game.options)
end
TC.active = true
do
  -- (the row is a phone's: as the engine's own switch for trying it has it)
  local env0 = os.getenv
  os.getenv = function(k) if k == "POKEPORT_TOUCH" then return "1" end return env0(k) end
end
Hk.set("touch")
set(true)
frame(2)
T.check(Sh.padSetting() == true and TC.enabled == true, "the option on: the pad out over the field")

-- ------- the option changed while the pad's put away: the game's OPTIONS, ours, with its TOUCH PAD row
local Screens = require("src.ui.game3.screens")
local s = { player = { name = "WOS", gender = 0, trainerId = 1, secretId = 2 }, party = {}, flags = {}, vars = {}, options = {} }
game.session = s
Sh.game = function() return game end
local function open() Screens.get("option", s).show({ session = s, game = game, onClose = function() end }) end
local okO, errO = pcall(open)
T.check(okO and Tm.isOpen(), "OPTIONS up, ours (" .. tostring(errO) .. ")")
local win = Tm.state().win
local function hide(n) for _ = 1, n or 1 do clock = clock + 1 / 60; Sh.frame(game, VP) end end
hide(40)
T.check(TC.enabled == false and Sh.padSetting() == true, "the pad put away over it, the option still on")
local function find()
  for _, pg in ipairs(win.state.pages) do
    for i, r in ipairs(pg.rows) do if r.id == "touchControls" then return pg, i, r end end
  end
end
local A = { wasPressed = function(_, k) return k == "a" end, isDown = function() return false end }
local pg, at, row = find()
T.check(row ~= nil, "its TOUCH PAD row there")
if row then
  pg.cur = at
  win.input(A, {})
  T.check(win.state.sheet ~= nil and Sh.padSetting() == true, "turned off by touch alone: asked first")
  win.state.sheet.yes()
  win.state.sheet = nil
  T.eq(Sh.padSetting(), false, "yes: off, and known")
  hide(2)
  pg, at = find()
  pg.cur = at
  win.input(A, {})
  T.check(win.state.sheet == nil and Sh.padSetting() == true and TC.enabled == false,
          "on again: not asked, known, the pad still away")
  hide(2)
end
set(false)
hide()

-- ------- a draw that fails: the buttons out
do
  local d0 = win.draw
  win.draw = function() error("a draw that fails") end
  for _ = 1, 8 do hide() end
  T.check(Tm.failed() and Sh.needsButtons(Tm), "nothing to be seen of it: B its way out")
  win.draw = d0
  hide()
  T.check(not Tm.failed(), "drawn again: put away again")
end
Tm.close()
Stack.pop(Sh.MAP_ID)
local writes0 = writes
frame(2)
T.check(TC.enabled == false, "closed: the pad stays off, as the player asked")

-- ------- the way back
local function press(phase, x, y) return Tk.pointer({ phase = phase, id = 1, x = x, y = y }, Sh.padWanted(), game) end
T.check(Tk.stranded() and not Tk.showing(), "off with only the screen to play with: nothing shown until it's touched")
T.eq(press("pressed", 500, 900), nil, "a touch goes on to the game")
T.check(Tk.showing(), "and brings the key up")
frame(30)
T.eq(press("pressed", 540, 2400 - 16 * 1080 / 132), true, "the key pressed")
T.eq(press("released", 540, 2400 - 16 * 1080 / 132), true, "and let go")
T.check(TC.enabled == true and game.options.touchControls.enabled == true and writes == writes0 + 1, "the pad back, the option kept")
frame(2)
T.check(not Tk.showing(), "the key gone")
set(false)
press("pressed", 500, 900)
frame(60 * 6)
T.check(not Tk.showing(), "left alone: gone by itself")
Hk.set("keys")
press("pressed", 500, 900)
T.check(not Tk.showing(), "a keyboard in use: never")
Hk.set("touch")
set(true)
press("pressed", 500, 900)
T.check(not Tk.showing(), "the option on: never")

-- ------- a Back key of ours: only where there's no B to press
do
  local vis0, shown0, sys0, joy0 = TC.visible, TC.shown, love.system, love.joystick
  local pads, there, bShown = 0, true, true
  TC.visible, TC.shown = function() return there end, function(_, name) return name ~= "b" or bShown end
  love.joystick = { getJoystickCount = function() return pads end }
  T.eq(Tk.back(), nil, "the pad's B on the screen: none needed")
  T.eq(Tk.back(true), "BACK", "a DS game's battle, played by tapping: one all the same")
  bShown = false
  T.eq(Tk.back(), "BACK", "its B put away, the picture under it: one")
  there, bShown = false, true
  T.eq(Tk.back(), "BACK", "the pad off: one")
  Hk.set("keys")
  T.eq(Tk.back(), nil, "a keyboard in use: none")
  love.system = { getOS = function() return "Android" end }
  T.eq(Tk.back(), "BACK", "on a phone its Back gesture is no keyboard: still one")
  pads = 1
  T.check(Tk.back() == nil and Tk.back(true) == nil, "a controller there: none")
  TC.visible, TC.shown, love.system, love.joystick = vis0, shown0, sys0, joy0
end

T.finish("woob_os touch pad kept (" .. GAME .. ")")
