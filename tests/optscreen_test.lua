-- Standalone: luajit mods/woob_os/tests/optscreen_test.lua [game] (from the gen1recomp root; needs that cart
-- imported, Emerald by default).
--
-- The OPTIONS screen, modern (src/options_screen.lua, src/apps/options.lua): the game's OPTIONS ours, its rows in a
-- sentence's case, its pages, a value changed and kept, another mod's row tagged, WoobOS's page in it with its
-- options as a tree (folding away and back as Modern Menus goes off and on), the mod manager's way in on the
-- scene host, the switch off: the game's own. Next to no garbage; the text at 130%.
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
local Os = X._test.optionsScreen
local Tm, Ts = X._test.townmap, X._test.sceneHost
local family = (GAME == "firered" or GAME == "leafgreen") and "frlg" or ((GAME == "ruby" or GAME == "sapphire") and "rs" or "rse")
local Screens = require("src.ui.game3.screens")
local FrMenu = require("src.ui.game3.option_menu")
local RseMenu = require("src.ui.game3.rse.option_menu")
local RsMenu = require("src.ui.game3.rs.option_menu")
local MS = require("src.mods.ManagerState")
T.check(Os ~= nil and FrMenu.__woobOsOptions and RseMenu.__woobOsOptions and RsMenu.__woobOsOptions and MS.__woobOsOptions,
        "the OPTIONS screens and the mod manager's options page wrapped")
local wrapped = FrMenu.show
run.loader.events:emit("game.ready", {})
T.check(FrMenu.show == wrapped, "wrapped once, whatever the game.ready count")

local function input(press)
  local p = {}
  for _, k in ipairs(press or {}) do p[k] = true end
  return { wasPressed = function(_, k) return p[k] == true end, isDown = function(_, k) return p[k] == true end }
end
local VP = { width = 480, height = 320 }
local NONE = input()
local function frame(n, press)
  for i = 1, n or 1 do
    clock = clock + 1 / 60
    local inp = i == 1 and press and input({ press }) or NONE
    local top = Stack.top and Stack.top()
    if top and top.id == Sh.SCENE_ID then Sh.sceneLayer.handleInput(inp)
    elseif top and top.id == Sh.MAP_ID then Sh.mapLayer.handleInput(inp) end
    Sh.frame(nil, VP)
  end
end
local function garbageOf(host, n)
  local best = math.huge
  for _ = 1, 4 do
    collectgarbage("collect")
    collectgarbage("stop")
    local kb = collectgarbage("count")
    for _ = 1, n do
      clock = clock + 1 / 60
      host.draw(G, VP)
    end
    best = math.min(best, (collectgarbage("count") - kb) / n)
    collectgarbage("restart")
  end
  return best
end

-- ------- a session, and a game the options are kept on
local Bag, Storage = require("src.core.game3.bag"), require("src.core.game3.storage")
local ItemsData = require("src.core.game3.items_data")
local s = { name = "WOS", playerName = "WOS", bag = Bag.new(), storage = Storage.new(), party = {}, money = 3000,
            flags = {}, vars = {}, gender = 0, gameStats = {} }
ItemsData.ensureModel(s)
require("src.core.game3.runtime").getSession = function() return s end
local writes = 0
local game = { mods = run.loader, save = { options = {} }, options = {}, modStatus = nil,
               writeOptions = function() writes = writes + 1 end }
run.loader.modOptions = run.loader.modOptions or {}
local function win() return Tm.isOpen() and Tm.state().win or nil end
local function st() local w = win() return w and w.state or nil end
local function pg() local x = st() return x and x.pages[#x.pages] or nil end
local function rowAt(p, id) for i, r in ipairs(p.rows) do if r.id == id then return i, r end end end
local function moveTo(p, i) while p.cur ~= i do frame(1, p.cur < i and "down" or "up") end end

-- ------- the game's OPTIONS: ours
local closed = 0
Screens.get("option", s).show({ session = s, game = game, onClose = function() closed = closed + 1 end })
T.check(Tm.isOpen() and Tm.state().ctx.app == "options" and Stack.has(Sh.MAP_ID) and Os.isOpen(),
        "OPTIONS: ours, full screen")
frame(3)
local P0 = pg()
T.check(P0 and #P0.rows > 5, "the top page: the game's rows (" .. tostring(P0 and #P0.rows) .. ")")
local _, ts = rowAt(P0, "buttonMode")
T.check(ts ~= nil and ts.label:find("%l") ~= nil and ts.valueText ~= nil, "Button mode: in a sentence's case, its value ("
  .. tostring(ts and ts.label) .. ": " .. tostring(ts and ts.valueText) .. ")")
local groups = 0
for _, r in ipairs(P0.rows) do if r.kind == "group" then groups = groups + 1 end end
T.check(groups >= 3, "the game's pages (speed, video, audio...): " .. groups)
local _, wr = rowAt(P0, "woob_os")
T.check(wr and wr.modName == "Mod" and wr.label == "WoobOS", "WoobOS's row at the top: its name, tagged a mod (" .. tostring(wr and wr.label) .. ", " .. tostring(wr and wr.modName) .. ")")
local mods = 0
for _, r in ipairs(P0.rows) do if r.modName then mods = mods + 1 end end
T.check(mods == 1, "only the mod's rows tagged (" .. mods .. ")")
frame(2)
local wi0 = rowAt(P0, "woob_os")
local divs = 0
for _ in pairs(P0.divs or {}) do divs = divs + 1 end
T.check(P0.divs and P0.divs[wi0] ~= nil and divs == 1, "the divider above the first row a mod added (row " .. tostring(wi0) .. ")")
-- (a value: Right changes it, and the game keeps it)
local ti = rowAt(P0, "buttonMode")
moveTo(P0, ti)
local before, w0 = ts.valueText, writes
frame(1, "right")
frame(2)
T.check(ts.valueText ~= before, "Right: Button mode changes (" .. tostring(before) .. " -> " .. tostring(ts.valueText) .. ")")
T.check(writes > w0 or family == "rse", "and the game keeps it (" .. (writes - w0) .. " writes)")
-- (its words swipe across: the old ones kept for the move, the way it was turned, a tenth of a second or so)
local sw = st().swipe
T.check(sw.key == "buttonMode" and sw.page == P0 and sw.from == before and sw.dir == 1 and sw.dur >= 0.1 and sw.dur <= 0.3,
        "the value swipes from the old words (" .. tostring(sw.from) .. ", " .. tostring(sw.dur) .. " s)")
frame(1, "left")
T.check(st().swipe.dir == -1 and st().swipe.from ~= before, "Left: the other way")
-- (a page: A opens it, B back)
local gi
for i, r in ipairs(P0.rows) do if r.kind == "group" and not gi then gi = i end end
moveTo(P0, gi)
frame(1, "a")
frame(2)
T.check(#st().pages == 2 and pg() ~= P0 and #pg().rows > 0, "A on a page: opened (" .. tostring(pg().title) .. ")")
-- (it comes in as a drawer over the page it was opened from; back out the same backwards; each move its own length)
local tr = st().turn
T.check(tr and tr.dur >= 0.1 and tr.dur <= 0.3 and (st().other == P0 or tr.dir == 0),
        "a drawer over the top page (" .. tostring(tr and tr.dur) .. " s)")
local d1, opened = tr.dur, pg()
frame(1, "b")
T.check(#st().pages == 1, "B: back to the top")
T.check(st().other == opened and tr.dir == -1 and tr.dur ~= d1, "the page left slides away, at a length of its own ("
  .. tostring(tr.dur) .. " s)")
do
  -- (the kit's pieces: lengths between a tenth and three tenths of a second, not the same twice running; a clip a
  -- scissor can't get past; no hits taken while muted)
  local seen, same = {}, true
  for i = 1, 7 do
    seen[i] = K.pace("push")
    if seen[i] < 0.1 or seen[i] > 0.3 then same = nil end
  end
  T.check(same ~= nil and seen[1] ~= seen[2] and seen[2] ~= seen[3], "K.pace: 0.10 .. 0.30 s, varied")
  local set
  local Gk = K.graphics()
  local was = Gk.setScissor
  Gk.setScissor = function(x, y, w, h) set = { x, y, w, h } end
  K.clip(K.R(10, 10, 20, 20))
  K.scissor(K.R(0, 0, 100, 15))
  local x2, y2 = set[1] + set[3], set[2] + set[4]
  T.check(math.abs(set[1] - K.X(10)) < 0.01 and math.abs(set[2] - K.Y(10)) < 0.01 and math.abs(x2 - K.X(30)) < 0.01
          and math.abs(y2 - K.Y(15)) < 0.01, "K.clip: a scissor inside it stays inside")
  K.unclip()
  Gk.setScissor = was
  local n = #K.hits
  K.mute(true)
  K.addHit(K.R(0, 0, 5, 5), "win", 1)
  K.mute(false)
  T.check(#K.hits == n, "K.mute: the page underneath takes no taps")
  -- (a screen coming in: glass at first, its own backdrop easing in from partway and on past its landing -- one
  -- move, never back a step; one going out: glass over the first part of the way; headless there's no glass to
  -- catch, and the page underneath darkens instead)
  local t2 = K.newTurn()
  K.turn(t2, 1, 100, "push")
  local total = t2.dur + t2.pop
  local e0, own0 = K.turning(t2, 100 + total * 0.1)
  local eL, ownL = K.turning(t2, 100 + t2.dur)
  local rising, lastOwn, lastE = true, -1, -1
  for i = 0, 99 do
    local e, own = K.turning(t2, 100 + total * i / 100)
    if own < lastOwn or e < lastE then rising = false end
    lastOwn, lastE = own, e
  end
  T.check(own0 == 0 and e0 > 0 and eL == 1 and ownL > 0.1 and ownL < 0.9 and rising and lastOwn > 0.98,
          ("a screen in: glass, its backdrop easing in through the landing (%.2f there), one move"):format(ownL))
  T.check(K.turning(t2, 100 + total + 0.01) == nil and t2.dir == 0, "  then still")
  K.turn(t2, -1, 200, "back")
  local _, own3 = K.turning(t2, 200 + t2.dur * 0.7)
  local _, own4 = K.turning(t2, 200 + t2.dur * 0.2)
  T.check(t2.pop == 0 and own3 == 0 and own4 > 0.5 and K.turning(t2, 200 + t2.dur + 0.001) == nil,
          "a screen out: glass as it leaves, no wait")
  T.check(K.glassCatch() == false, "headless: no glass (the vignette instead)")
  -- (Retro: the same drawer, gliding as the others do -- never in steps -- under a dither, with a hard edge and
  -- a flash of its frame as it lands)
  local theme = K.themeName()
  K.setTheme("retro")
  frame(1)
  K.turn(t2, 1, 300, "push")
  local smooth, last = true, -1
  for i = 0, 49 do
    local e = K.turning(t2, 300 + t2.dur * i / 50)
    if e <= last then smooth = false end
    last = e
  end
  T.check(smooth and K.turning(t2, 300) == 0, "Retro: the drawer glides, a little further every frame")
  -- (its dither is gone under the drawer's last quarter: a drawer backing out never leaves it behind)
  do
    local Gk = K.graphics()
    local drew = 0
    local wasR, wasD = Gk.rectangle, Gk.draw
    Gk.rectangle = function(...) drew = drew + 1 end
    Gk.draw = function(...) drew = drew + 1 end
    K.vignette(K.R(0, 0, 50, 50), 0.2)
    local low = drew
    K.vignette(K.R(0, 0, 50, 50), 0.5)
    Gk.rectangle, Gk.draw = wasR, wasD
    T.check(low == 0 and drew > 0, "Retro: no dither left under a drawer that's all but gone")
  end
  T.check(pcall(K.vignette, K.R(0, 0, 50, 50), 0.4) and pcall(K.edgeShade, 20, 0, 50, 1) and pcall(K.landFlash, K.R(0, 0, 50, 50), 0.2),
          "its dither, edge and landing flash draw")
  K.setTheme(theme)
  frame(1)
end
-- (garbage, text size)
frame(30)
local kb = garbageOf(Tm, 60)
T.check(kb < 0.5, ("the OPTIONS screen: next to no garbage (%.3f KB a frame)"):format(kb))
K.setTextScale(1.3)
T.check(pcall(frame, 10), "the text at 130%")
K.setTextScale(1)

-- ------- CONTROLS: a page of ours over the engine's own rebinding (src/controls_screen.lua), not the game's screen
do
  local Input = require("src.core.Input")
  local Controls = require("src.ui.game3.controls_menu")
  local ci = rowAt(P0, "controls")
  T.check(ci ~= nil, "the game's Controls row")
  moveTo(P0, ci)
  frame(1, "a")
  frame(2)
  local CP = pg()
  T.check(#st().pages == 2 and CP.kind == "controls" and not Controls.open and not Stack.has(Controls.ID),
          "A on Controls: a page of ours, the game's own screen not opened")
  local _, ra = rowAt(CP, "bind.a")
  local _, rl = rowAt(CP, "bind.l")
  T.check(#CP.rows == 13 and ra and ra.kind == "bind" and ra.keyText == "Z" and ra.padText == "A" and not ra.isSet
          and rl and rl.padText == "LB", "a row for each button: its key and its controller button (A: "
          .. tostring(ra and ra.keyText) .. " / " .. tostring(ra and ra.padText) .. ")")
  -- (A: the next key pressed and let go is its key; nothing else answers meanwhile)
  moveTo(CP, (rowAt(CP, "bind.a")))
  local w1 = writes
  frame(1, "a")
  T.check(CP.busy() ~= nil and Input.captureArmed == true, "A on a button: waiting for a press")
  local at = CP.cur
  frame(1, "down")
  T.check(CP.cur == at and #st().pages == 2, "  nothing else answers while it waits")
  local ev = Input.captureEvents
  ev[#ev + 1] = { kind = "key", phase = "pressed", value = "k" }
  ev[#ev + 1] = { kind = "key", phase = "released", value = "k" }
  frame(2)
  T.check(CP.busy() == nil and not Input.captureArmed and game.options.bindings and game.options.bindings.a
          and game.options.bindings.a.key == "k" and writes > w1, "a key pressed and let go: A is on it, kept")
  T.check(ra.keyText == "K" and ra.padText == "A" and ra.isSet, "the row says so (" .. tostring(ra.keyText) .. ")")
  -- (a key another button had: they swap, as the game's screen does)
  local _, rb = rowAt(CP, "bind.b")
  moveTo(CP, (rowAt(CP, "bind.b")))
  frame(1, "a")
  ev = Input.captureEvents
  ev[#ev + 1] = { kind = "key", phase = "pressed", value = "k" }
  ev[#ev + 1] = { kind = "key", phase = "released", value = "k" }
  frame(3)
  T.check(rb.keyText == "K" and ra.keyText == "X", "a key another button had: the two swap (A: " .. tostring(ra.keyText)
          .. ", B: " .. tostring(rb.keyText) .. ")")
  -- (a second press while the first is held: called off)
  frame(1, "a")
  ev = Input.captureEvents
  ev[#ev + 1] = { kind = "key", phase = "pressed", value = "j" }
  ev[#ev + 1] = { kind = "key", phase = "pressed", value = "h" }
  frame(2)
  T.check(CP.busy() == nil and rb.keyText == "K", "a second press while the first is held: called off")
  -- (a tap while it waits calls it off too; SELECT puts one back; START asks, then resets them all)
  frame(1, "a")
  T.check(CP.busy() ~= nil, "waiting again")
  win().tap(3690)
  frame(1)
  T.check(CP.busy() == nil, "a tap: called off")
  frame(1, "select")
  frame(1)
  T.check(rb.keyText == "X" and not rb.isSet, "SELECT: B back on its own key (" .. tostring(rb.keyText) .. ")")
  frame(1, "start")
  T.check(st().sheet ~= nil and st().sheet.yes ~= nil, "START: asked first")
  frame(1, "a")
  frame(2)
  T.check(game.options.bindings == nil and ra.keyText == "Z" and not ra.isSet, "OK: every button back as it came")
  local kbC = garbageOf(Tm, 60)
  T.check(kbC < 0.5, ("the CONTROLS page: next to no garbage (%.3f KB a frame)"):format(kbC))
  -- (B: back to OPTIONS; the map handed to the live input as the page is left)
  local applied = 0
  local apply = Input.applyBindings
  Input.applyBindings = function(...) applied = applied + 1 end
  frame(1, "b")
  Input.applyBindings = apply
  T.check(#st().pages == 1 and applied == 1, "B: back to OPTIONS, the bindings handed to the input")
  frame(3)
end

-- ------- OPTIONS from the START menu grows in from the screen's middle, fading in over the field, and goes the
-- same way backwards -- the game told it closed only once it's gone. Headless there's no canvas to draw it into,
-- so it opens and closes at once (everything above); here one is stood in for
do
  frame(1, "b")
  frame(3)
  T.check(not Tm.isOpen(), "OPTIONS closed at once without a canvas")
  T.check(Tm.canGrow() == false, "headless: no growing")
  rawset(G, "newCanvas", function() return { getDimensions = function() return 480, 320 end } end)
  rawset(G, "getDimensions", function() return 480, 320 end)
  Tm._canGrow = nil
  local before = closed
  Screens.get("option", s).show({ session = s, game = game, onClose = function() closed = closed + 1 end })
  T.check(Tm.isOpen() and Tm.growing() and Tm.state().grow.phase == "in", "with one: OPTIONS grows in")
  frame(3)
  T.check(Tm.growing() and pg() ~= nil, "  on its way, its page there already")
  frame(1, "down")
  T.check(pg().cur == 2, "  and it answers as it comes")
  frame(15)
  T.check(Tm.isOpen() and not Tm.growing(), "whole after a fifth of a second")
  frame(1, "b")
  T.check(Tm.isOpen() and Tm.state().grow.phase == "out" and closed == before, "B: shrinking away, the game not told yet")
  local at = pg().cur
  frame(1, "down")
  T.check(Tm.isOpen() and pg().cur == at, "  nothing answers on the way out")
  frame(12)
  T.check(not Tm.isOpen() and closed == before + 1 and not Stack.has(Sh.MAP_ID), "gone: closed, the game told once")
  -- (B while it's still coming in: back out from where it is)
  Screens.get("option", s).show({ session = s, game = game, onClose = function() closed = closed + 1 end })
  frame(4)
  frame(1, "b")
  T.check(Tm.isOpen() and Tm.state().grow.phase == "out", "B partway in: back out from there")
  frame(12)
  T.check(not Tm.isOpen(), "  and gone")
  -- (the next screen opened from the last one's close, as the game does: drawn from its own start -- growing in, in
  -- the canvas -- not whole for a frame -- AUDIT_TODO M2)
  do
    local bound = nil
    rawset(G, "setCanvas", function(c) bound = type(c) == "table" and c or nil end)
    rawset(G, "getCanvas", function() return bound end)
    local firstInto = "never"
    local function watchNext()
      local w = Tm.state() and Tm.state().win
      local d0 = w and w.draw
      if not d0 then return end
      w.draw = function(...)
        if firstInto == "never" then firstInto = bound and "canvas" or "screen" end
        return d0(...)
      end
    end
    Screens.get("option", s).show({ session = s, game = game, onClose = function()
      closed = closed + 1
      Screens.get("option", s).show({ session = s, game = game, onClose = function() closed = closed + 1 end })
      watchNext()
    end })
    frame(15)
    frame(1, "b")
    frame(12)
    T.check(Tm.isOpen() and firstInto == "canvas", "the next screen opened from the last one's close: grows in from its start ("
      .. firstInto .. ")")
    frame(15)
    frame(1, "b")
    frame(12)
    T.check(not Tm.isOpen(), "  and goes")
    rawset(G, "setCanvas", nil)
    rawset(G, "getCanvas", nil)
  end
  rawset(G, "newCanvas", nil)
  rawset(G, "getDimensions", nil)
  Tm._canGrow = nil
  -- (a window whose draw errors between its own push and pop: the graphics stack popped back to where it was,
  -- not a level more each frame)
  do
    local depth = 0
    rawset(G, "push", function() depth = depth + 1 end)
    rawset(G, "pop", function() depth = math.max(0, depth - 1) end)
    rawset(G, "getStackDepth", function() return depth end)
    Screens.get("option", s).show({ session = s, game = game, onClose = function() closed = closed + 1 end })
    frame(2)
    local w = win()
    local draw = w.draw
    w.draw = function(...)
      G.push("all")
      G.push("all")
      error("a window's draw failing halfway")
    end
    frame(5)
    T.check(depth == 0, "a window's draw failing halfway: the graphics stack back where it was (" .. depth .. ")")
    w.draw = draw
    frame(1, "b")
    frame(3)
    rawset(G, "push", nil)
    rawset(G, "pop", nil)
    rawset(G, "getStackDepth", nil)
  end
  -- (the rest as before: OPTIONS up again, at once)
  Screens.get("option", s).show({ session = s, game = game, onClose = function() closed = closed + 1 end })
  frame(3)
  T.check(Tm.isOpen() and not Tm.growing(), "without one again: at once")
  P0 = pg()
  -- (the count of closes as the checks below expect it: none yet)
  closed = 0
end

-- ------- the hints' buttons: the player's own keys on a keyboard, the controller's buttons on a controller
do
  local Hk = X._test.env.hintKeys
  local Input = require("src.core.Input")
  T.check(Hk ~= nil and type(K.hintsWidth) == "function", "the hints' keys: made, handed to the kit")
  -- (the game the shell has: the test's own, for this)
  local shGame = Sh.game
  Sh.game = function() return game end
  local g = game
  local had = g.options
  g.options = g.options or {}
  local kept = g.options.bindings
  g.options.bindings = { a = { key = "return" }, b = "backspace", l = { pad = "x" } }
  Hk.set("keys")
  local dev, N = Hk.now()
  T.check(dev == "keys" and N.key.a == "Enter" and N.key.b == "Bksp" and N.key.start == "Esc" and N.key.select == "Tab"
          and N.arrow.up == "up" and N.arrow.a == nil, "on a keyboard: the keys the player bound (A: " .. tostring(N.key.a)
          .. ", B: " .. tostring(N.key.b) .. "), the defaults for the rest")
  local plain = { { "A", "x" } }
  local wide = { { "B", "x" } }
  local dirs = { { "+", "x" } }
  local wA, wB, wD = K.hintsWidth(plain), K.hintsWidth(wide), K.hintsWidth(dirs)
  T.check(wA > 14 and wB > 14 and wD > 8, ("their caps as wide as their words (Enter %.1f, Bksp %.1f; the arrow keys' block %.1f)"):format(wA, wB, wD))
  Hk.set("pad")
  dev, N = Hk.now()
  T.check(dev == "pad" and N.kind.a == "face" and N.pad.a == "A" and N.kind.l == "face" and N.pad.l == "X"
          and N.kind.r == "shoulder" and N.pad.r == "RB" and N.kind.up == "dpad" and N.arm.up == "up"
          and N.kind.start == "pill" and N.pad.start == "Start" and N.pad.select == "Back",
          "on a controller: each button's own shape, named as the controller names it (R: " .. tostring(N.pad.r)
          .. ", SELECT: " .. tostring(N.pad.select) .. ")")
  -- (the Controls page and the hints name a button the same, from one table; a Nintendo pad's chosen face button by
  -- what's printed on it, on both -- AUDIT_TODO M38)
  do
    local Ct = X._test.env.controlsScreen
    T.check(Ct and Ct.padWords("rightshoulder") == N.pad.r and Ct.padWords("back") == N.pad.select
            and Ct.padWords("x", true) == N.pad.l, "the Controls page's names are the hints'")
    local GM = require("src.core.GamepadMap")
    if GM.gamepadBindings and GM.NX_GAMEPAD_BINDINGS then
      local was = GM.gamepadBindings
      GM.gamepadBindings = function() return GM.NX_GAMEPAD_BINDINGS end
      Hk.set("pad")
      local _, N2 = Hk.now()
      T.check(Ct.padWords("x", true) == "Y" and Ct.padWords("x") == "X" and N2.pad.l == "Y",
        "a Nintendo pad: a chosen face button by its printed letter, on the page and the hints alike")
      GM.gamepadBindings = was
      Hk.set("pad")
      Hk.now()
    end
  end
  T.check(K.hintsWidth(dirs) < wD and K.hintsWidth(plain) < wA, "one cross for the four ways, a round button for A")
  -- (what's held says which: a key, a controller's button, the touch pad -- the plain caps there)
  local src = Input.sources
  Input.sources = { a = { ["key:z"] = true } }
  g.input = nil
  T.check(Hk.now() == "keys", "a key held: the keyboard")
  Input.sources = { up = { ["pad:dpup"] = true } }
  T.check(Hk.now() == "pad", "the D-pad held: the controller")
  Input.sources = { a = { ["touch:a"] = true } }
  T.check(Hk.now() == nil and K.hintsWidth(plain) < wA, "the touch pad: the plain caps")
  Input.sources = {}
  T.check(Hk.now() == nil, "and it stays until another kind presses")
  Input.sources = src
  -- (a label that names no button keeps its plain cap; drawn on each without a hitch, next to no garbage)
  Hk.set("keys")
  T.check(K.hintsWidth({ { "USE", "x" } }) > 8, "a label that names no button: its plain cap")
  local all = { { "A", "x" }, { "B", "x" }, { "L R", "x" }, { "^ v", "x" }, { "< >", "x" }, { "+", "x" },
                { "START", "x" }, { "SELECT", "x" }, { "USE", "x" } }
  local hb = K.R(0, 0, 400, 8)
  local okK = pcall(K.hints, all, hb, K.BLACK, true, K.WHITE, K.WHITE)
  Hk.set("pad")
  local okP = pcall(K.hints, all, hb, K.BLACK, true, K.WHITE, K.WHITE)
  T.check(okK and okP, "every label drawn on a keyboard and on a controller")
  g.options.bindings = kept
  g.options = had
  Sh.game = shGame
  Hk.set(nil)
end

-- ------- WoobOS's row: its page here, its options as a tree
local wi = rowAt(P0, "woob_os")
moveTo(P0, wi)
frame(1, "a")
frame(2)
local MP = pg()
T.check(MP and MP.mod == "woob_os" and #st().pages == 2, "WOOBOS: its page in ours, not the mod manager")
local _, mb = rowAt(MP, "menuBag")
local _, mm = rowAt(MP, "modernMenus")
T.check(mb and mb.depth == 2 and mm and mm.depth == 1, "Modern Menus under Modern UI, Bag under that")
T.check(mb and not mb.label:find("^%-"), "its label without the old screen's \"- \" (" .. tostring(mb and mb.label) .. ")")
T.check(mm and mm.desc and #mm.desc > 20, "Modern Menus' description, for the card along the foot")
local n0 = #MP.rows
local mmi = rowAt(MP, "modernMenus")
moveTo(MP, mmi)
frame(1, "a")
frame(2)
T.check(run.loader.modOptions.woob_os and run.loader.modOptions.woob_os.modernMenus == false, "A: Modern Menus off")
T.check(#MP.rows < n0 and rowAt(MP, "menuBag") == nil, "its options folded away (" .. n0 .. " -> " .. #MP.rows .. ")")
T.check(MP.rows[MP.cur].id == "modernMenus", "the cursor still on it")
frame(1, "a")
frame(2)
T.check(#MP.rows == n0 and rowAt(MP, "menuBag") ~= nil, "on again: back")
-- (Modern UI over them all; the engine's own screen looks one parent up, so the switches name the one that's off)
moveTo(MP, (rowAt(MP, "modernUi")))
frame(1, "a")
frame(2)
T.check(rowAt(MP, "modernMenus") == nil and rowAt(MP, "menuBag") == nil and rowAt(MP, "realShops") == nil, "Modern UI off: all of it folded away")
do
  local ms = require("src.mods.ManagerState").new(ctxGame or run.game or { mods = run.loader, save = { options = {} } })
  local schema = run.loader.optionSchemas.woob_os
  local function shown()
    local n = 0
    for _, r in ipairs(ms:buildOptionRows({ id = "woob_os" }, schema)) do if r.id == "menuBag" or r.id == "modernMenus" or r.id == "realShops" then n = n + 1 end end
    return n
  end
  T.eq(shown(), 0, "the engine's own page: none of it either")
  frame(1, "a")
  frame(2)
  T.eq(shown(), 3, "on: there again")
end
T.check(#MP.rows == n0, "and in ours")
K.setTextScale(1.3)
T.check(pcall(frame, 10), "the page's text at 130%")
K.setTextScale(1)
frame(30)
kb = garbageOf(Tm, 60)
T.check(kb < 0.5, ("a mod's page: next to no garbage (%.3f KB a frame)"):format(kb))
frame(1, "b")
T.check(#st().pages == 1, "B: back to the top")
frame(1, "b")
T.check(not Tm.isOpen() and closed == 1 and not Os.isOpen(), "B at the top: closed, the game told once")
T.check((family ~= "frlg" or FrMenu.open == false) and (family ~= "rs" or RsMenu.open == false), "the game's own flag down")

-- ------- a mod's row added past the hook, by wrapping the engine's grouping (as Vivid Worlds adds its page),
-- with an id that isn't its mod's: tagged all the same, named by the mod whose name it carries
do
  local Rows = require("src.ui.game3.option_rows")
  local group = Rows.group
  Rows.group = function(rows, openPage, ...)
    local view = group(rows, openPage, ...)
    view[#view + 1] = { id = "other_page", label = "WOOBOS", value = function() return "" end, activate = function() end }
    return view
  end
  local okT, rows = pcall(Os.top, { session = s, game = game }, family, function() end)
  Rows.group = group
  local got
  for _, r in ipairs(okT and rows or {}) do if r.id == "other_page" then got = r end end
  T.check(got ~= nil and got.modName == "Mod" and got.label == "WoobOS",
          "a row added by wrapping the grouping: tagged, named for its mod (" .. tostring(got and got.label) .. ", "
          .. tostring(got and got.modName) .. ")")
  local tagged = 0
  for _, r in ipairs(okT and rows or {}) do if r.modName then tagged = tagged + 1 end end
  T.check(tagged == 2, "and still only the mods' rows tagged (" .. tagged .. ")")
end

-- ------- the mod manager's way in: a mod's options page ours, over it
do
  local ms = MS.new(game)
  ms:refresh()
  local entry = ms.byId and ms.byId.woob_os
  T.check(entry ~= nil, "the mod manager knows WoobOS")
  if entry then
    ms:openOptions(entry)
    T.check(Ts.isOpen() and Sh.sceneOpen("options"), "the manager's OPTIONS for a mod: our page, on top")
    frame(5)
    frame(1, "b")
    T.check(not Ts.isOpen(), "B: closed, back to the manager")
    -- (with a canvas: a scene grows in and shrinks away too, what's under it shown meanwhile; one still on its
    -- way out when the next is asked for is gone at once; an evolution's way is the dream)
    rawset(G, "newCanvas", function() return { getDimensions = function() return 480, 320 end } end)
    rawset(G, "getDimensions", function() return 480, 320 end)
    Ts._canGrow = nil
    ms:openOptions(entry)
    T.check(Ts.isOpen() and Ts.growing() and Ts.state().grow.style == "grow", "a scene with a canvas: growing in")
    frame(15)
    T.check(Ts.isOpen() and not Ts.growing(), "  whole")
    frame(1, "b")
    T.check(Ts.isOpen() and Ts.leaving(), "B: shrinking away")
    ms:openOptions(entry)
    T.check(Ts.isOpen() and not Ts.leaving() and Ts.state().grow.phase == "in",
            "the next asked for while it's still going: it's gone at once, the new one coming")
    frame(15)
    frame(1, "b")
    frame(12)
    T.check(not Ts.isOpen() and not Stack.has(Sh.SCENE_ID), "and away")
    -- (the dream: its times its own, white first, the close waiting as long)
    local okD = Sh.openScene("options", s, nil, { scene = Os.modPage and { page = Os.modPage("woob_os", game) } or nil, dream = true })
    if okD then
      local gd = Ts.state().grow
      T.check(gd and gd.style == "dream" and gd.phase == "in", "an evolution's way in: the dream")
      frame(math.ceil(Ts.DREAM.IN * 60) + 3)
      T.check(Ts.isOpen() and not Ts.growing(), "  settled after its " .. Ts.DREAM.IN .. " s")
      Ts.state().ctx.done()
      T.check(Ts.isOpen() and Ts.leaving() and Ts.state().grow.style == "dream", "  closed: up into white first")
      frame(math.ceil(Ts.DREAM.OUT * 60) + 3)
      T.check(not Ts.isOpen(), "  then gone")
    end
    rawset(G, "newCanvas", nil)
    rawset(G, "getDimensions", nil)
    Ts._canGrow = nil
  end
end

-- ------- MODS, modern (src/mods_screen.lua): each mod under its kind's section, its switch, its page
do
  local Mm = X._test.modsScreen
  local MM = require("src.ui.game3.mod_manager")
  T.check(Mm ~= nil and MM.__woobOsMods ~= nil, "MODS: the game's screen wrapped")
  -- (a switch flipped here is kept by the loader in the engine's options file: not from a test)
  local saveState = run.loader._saveState
  run.loader._saveState = function() end
  -- (another mod's own row: the manager opened with no session and at once asked for that mod's page. The page alone,
  -- the game's manager never under it; no page asked for: the list)
  do
    MM.show({ game = game })
    local ms = MM._mgr
    T.check(ms ~= nil and not MM.open and not Stack.has("mod_manager"), "a mod's row: a manager lent, the game's not opened")
    ms:openOptions(ms.byId.woob_os)
    T.check(ms.screen == "options" and Ts.isOpen(), "  its page ours, the mod told it's there")
    Mm.flush()
    T.check(MM._mgr == nil and not Mm.isOpen(), "  the lent one taken back, no list")
    frame(5)
    frame(1, "b")
    frame(20)
    T.check(not Ts.isOpen() and not MM.open and not Stack.has("mod_manager"), "  B: away, nothing of the game's under it")
    MM.show({ game = game })
    Mm.flush()
    T.check(Mm.isOpen() and Tm.isOpen() and not MM.open, "a row that asks for no page: MODS, ours")
    frame(5)
    frame(1, "b")
    frame(20)
    T.check(not Mm.isOpen() and not MM.open, "  B: closed")
  end
  local closedM = 0
  MM.show({ game = game, session = s, onClose = function() closedM = closedM + 1 end })
  T.check(Tm.isOpen() and Tm.state().ctx.app == "options" and Mm.isOpen() and not MM.open, "MODS: ours, full screen")
  frame(3)
  local P = pg()
  local wi, wr = rowAt(P, "woob_os")
  T.check(P and wr and wr.section == "Interface" and wr.badge and wr.badge.letter == "W",
          "WoobOS under Interface, its badge (" .. tostring(wr and wr.section) .. ")")
  T.check(wr and wr.kind == "group" and wr.chip and wr.chip.on == true and wr.chip.key == "mods.st.on" and wr.sub == nil
          and wr.step == nil, "its chip on, an arrow to its page, no switch in the list (" .. tostring(wr and wr.sub) .. ")")
  T.check(P.desc == nil and wr.desc == nil, "no description card under the list")
  T.check(P and P.divs and P.divs[wi] == "Interface", "the section's divider over it")
  -- (A: its own page)
  moveTo(P, wi)
  frame(1, "a")
  frame(2)
  local MP = pg()
  T.check(MP ~= P and MP.title == "WoobOS" and rowAt(MP, "on") and rowAt(MP, "options") and rowAt(MP, "version")
          and rowAt(MP, "perms"), "A: its page (" .. tostring(MP and MP.title) .. ")")
  do
    local _, onr = rowAt(MP, "on")
    local _, ver = rowAt(MP, "version")
    local _, opr = rowAt(MP, "options")
    T.check(onr and onr.desc and #onr.desc > 10, "its description under its switch, for the card along the foot")
    T.check(MP.desc == nil and ver and ver.desc == nil and opr and opr.desc == nil,
            "not repeated under its facts: the card only for a row's own words")
    -- (a long one: its card held to a third of the window, the rest read by scrolling inside it)
    local keep = onr.desc
    onr.desc = ("A mod that says a great deal about itself, line after line after line. "):rep(30)
    moveTo(MP, rowAt(MP, "on"))
    frame(2)
    local W = st()
    T.check(W.descH and W.descShown and W.descH > W.descShown + 1 and W.descShown <= W.bodyH * 0.26,
            "a long description capped (" .. tostring(W.descShown) .. " of " .. tostring(W.descH) .. ", window "
            .. tostring(W.bodyH) .. ")")
    onr.desc = keep
    frame(2)
    T.check(W.descShown <= W.descH and W.descOf == keep, "a short one as tall as its lines")
  end
  local _, pr = rowAt(MP, "perms")
  T.check(pr and pr.valueText and pr.valueText:find("code", 1, true), "what it may touch: " .. tostring(pr and pr.valueText))
  local oi = rowAt(MP, "options")
  moveTo(MP, oi)
  frame(1, "a")
  frame(2)
  T.check(pg().mod == "woob_os", "Options: its options page, here")
  frame(1, "b")
  -- (its switch: off after a restart)
  local ni = rowAt(MP, "on")
  moveTo(MP, ni)
  frame(1, "right")
  frame(2)
  local _, on2 = rowAt(pg(), "on")
  T.check(run.loader.mods.woob_os.enabled == false and on2 and on2.isOn == false and on2.sub == "Off after a restart",
          "its switch: off after a restart (" .. tostring(on2 and on2.sub) .. ")")
  frame(1, "b")
  frame(2)
  P = pg()
  T.check(rowAt(P, "__restart") and rowAt(P, "__discard"), "a change waiting: restart and undo at the top")
  T.check(P.rows[1].id == "__restart" and P.divs[1] ~= nil, "under their own heading, first")
  local di = rowAt(P, "__discard")
  moveTo(P, di)
  frame(1, "a")
  frame(2)
  T.check(run.loader.mods.woob_os.enabled == true and rowAt(pg(), "__restart") == nil, "undone: on again, nothing waiting")
  -- (a question on a sheet: Cancel / OK)
  local said = 0
  win().ui.confirm("Turn it on?", function() said = said + 1 end)
  frame(2)
  T.check(st().sheet ~= nil, "a question: the sheet")
  frame(1, "b")
  T.check(st().sheet == nil and said == 0, "B: no")
  win().ui.confirm("Turn it on?", function() said = said + 1 end)
  frame(2)
  frame(1, "a")
  T.check(st().sheet == nil and said == 1, "A: yes")
  -- (the list the game's own would show: a mod filtering ManagerState.modRows -- Cleaner Mod Options -- hides here too)
  local modRows0 = MS.modRows
  local drop = "woob_os"
  MS.modRows = function(self, ...)
    local out = {}
    for _, r in ipairs(modRows0(self, ...)) do
      if not (r.mod and (drop == "*" or r.mod.id == drop)) then out[#out + 1] = r end
    end
    return out
  end
  win().ui.refresh()
  frame(2)
  T.check(rowAt(pg(), "woob_os") == nil, "a mod modRows leaves out: not listed")
  drop = "*"
  win().ui.refresh()
  frame(2)
  local _, nr = rowAt(pg(), "__none")
  T.check(nr and nr.label:find("hidden", 1, true), "every one left out: a line saying so (" .. tostring(nr and nr.label) .. ")")
  MS.modRows = modRows0
  win().ui.refresh()
  frame(2)
  T.check(rowAt(pg(), "woob_os") ~= nil, "back")
  -- (garbage, text size)
  frame(30)
  local kbM = garbageOf(Tm, 60)
  T.check(kbM < 0.5, ("MODS: next to no garbage (%.3f KB a frame)"):format(kbM))
  K.setTextScale(1.3)
  T.check(pcall(frame, 10), "MODS' text at 130%")
  K.setTextScale(1)
  frame(1, "b")
  T.check(not Tm.isOpen() and closedM == 1 and not Mm.isOpen(), "B: closed, the game told once")
  -- (from our OPTIONS: its pages in the same window)
  Screens.get("option", s).show({ session = s, game = game, onClose = function() end })
  frame(2)
  MM.show({ game = game, session = s })
  frame(2)
  T.check(Tm.isOpen() and #st().pages == 2 and rowAt(pg(), "woob_os") ~= nil, "from OPTIONS: MODS' pages there")
  frame(1, "b")
  frame(1, "b")
  T.check(not Tm.isOpen(), "B, B: closed")
  -- (the switch off: the game's own)
  run.loader.modOptions.woob_os = { menuMods = false }
  pcall(MM.show, { game = game, session = s })
  T.check(not Tm.isOpen() and MM.open == true, "Mods off: the game's own")
  if MM.open then pcall(MM.close) end
  run.loader.modOptions.woob_os = nil
  run.loader._saveState = saveState
end

-- ------- the switch off: the game's own
run.loader.modOptions.woob_os = { menuOptions = false }
local okOwn = pcall(Screens.get("option", s).show, { session = s, game = game, onClose = function() end })
T.check(not Tm.isOpen() and (not okOwn or Stack.has("option")), "Options off: the game's own")
if Stack.has("option") then pcall(Screens.get("option", s).close) end
run.loader.modOptions.woob_os = nil

T.finish("woob_os options screen (" .. GAME .. ")")
