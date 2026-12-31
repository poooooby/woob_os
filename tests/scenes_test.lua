-- Standalone: luajit mods/woob_os/tests/scenes_test.lua [game] (from the gen1recomp root; needs that cart
-- imported, Emerald by default).
--
-- The moments we stage (src/scenes.lua): an evolution (src/evolve.lua, src/apps/evolution.lua) and a catch's
-- page and a Pokémon's nickname (src/caught.lua, src/apps/caught.lua, src/keyboard.lua) on the scene host.
-- Each wrap made once; the evolution: ours on its own layer, the game told it's open, the change at the point
-- of no return, a move learned after, onDone("evolved"); B stops it (onDone("stopped"), unchanged); a reset
-- closes it quietly. The catch's page: the question answered there goes to the battle's (catch.nickname);
-- Emerald's onDone with the picture. The naming screen for a Pokémon: ours, its flag up while it's open, the
-- name typed (or the species' when nothing is), a catch to the PC saying so; the box's naming the game's;
-- each with its switch off the game's own. Next to no garbage; the text at 130%.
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
          getWrap = function(_, s) return 0, { s } end }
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
local Ts, Sc = X._test.sceneHost, X._test.scenes
local ES = require("src.ui.game3.evolution_scene")
local Naming = require("src.ui.game3.naming")
local family = (GAME == "firered" or GAME == "leafgreen") and "frlg" or "rse"
local DexUi = require(family == "frlg" and "src.ui.game3.pokedex" or "src.ui.game3.rse.pokedex")
T.check(Ts ~= nil and Sc ~= nil, "the scene host and the scenes are made")
T.check(ES.__woobOsEvo and ES.__woobOsEvo.impl and Naming.__woobOsNick and DexUi.__woobOsCaught,
        "the evolution, the naming screen and the catch's page wrapped")
local wrapped = ES.start
run.loader.events:emit("game.ready", {})
T.check(ES.start == wrapped, "wrapped once, whatever the game.ready count")

local function input(press)
  local p = {}
  for _, k in ipairs(press or {}) do p[k] = true end
  return { wasPressed = function(_, k) return p[k] == true end, isDown = function(_, k) return p[k] == true end }
end
local VP = { width = 480, height = 320 }
local NONE = input()
-- a frame as the game runs one: the top layer gets the input, then the HUD's draw (Sh.frame)
local function frame(n, press)
  for i = 1, n or 1 do
    clock = clock + 1 / 60
    local inp = i == 1 and press and input({ press }) or NONE
    local top = Stack.top and Stack.top()
    if top and top.id == Sh.SCENE_ID then Sh.sceneLayer.handleInput(inp) end
    Sh.frame(nil, VP)
  end
end
local function waitFor(pred, limit)
  for _ = 1, limit or 2000 do
    if pred() then return true end
    frame(1)
  end
  return pred() and true or false
end
-- (a press, a few frames apart, until pred)
local function pressUntil(pred, key, limit)
  for _ = 1, limit or 120 do
    if pred() then return true end
    frame(1, key or "a")
    frame(6)
  end
  return pred() and true or false
end
local function garbageOf(n)
  local best = math.huge
  for _ = 1, 4 do
    collectgarbage("collect")
    collectgarbage("stop")
    local kb = collectgarbage("count")
    for _ = 1, n do
      clock = clock + 1 / 60
      Ts.draw(G, VP)
    end
    best = math.min(best, (collectgarbage("count") - kb) / n)
    collectgarbage("restart")
  end
  return best
end
local function win() return Ts.isOpen() and Ts.state().win or nil end
local function wst() local w = win() return w and w.state or nil end
local Fx = X._test.env.sceneFx
local function asking() local w = wst() return w ~= nil and w.words.ask and not Fx.typing(w.words, clock) end

-- ------- a session with a team of three
local Bag, Storage = require("src.core.game3.bag"), require("src.core.game3.storage")
local ItemsData, P, Party = require("src.core.game3.items_data"), require("src.core.game3.pokemon"), require("src.core.game3.party")
local s = { name = "WOS", playerName = "WOS", bag = Bag.new(), storage = Storage.new(), party = {}, money = 3000,
            flags = {}, vars = {}, gender = 0, gameStats = {} }
ItemsData.ensureModel(s)
s.dex = { seen = {}, owned = {}, caught = {} }
require("src.core.game3.runtime").getSession = function() return s end
Party.giveMon(s, P.speciesFromNational(4), 12)
Party.giveMon(s, P.speciesFromNational(25), 9)
Party.giveMon(s, P.speciesFromNational(129), 20)
T.eq(#s.party, 3, "a team of three")
local L = run.loader
L.modOptions = L.modOptions or {}

-- ------- an evolution: Charmander into Charmeleon, at 13 (Charmeleon learns Smokescreen there)
do
  local mon = s.party[1]
  mon.level = 13
  local into = P.speciesFromNational(5)
  local moves0 = P.moveSlotCount(mon)
  local got = {}
  ES.start(mon, into, { session = s, onDone = function(r, m) got[#got + 1] = r .. ":" .. tostring(m == mon) end })
  T.check(Sh.sceneOpen("evolution") and Stack.has(Sh.SCENE_ID) and ES.isOpen(),
          "an evolution: ours, on its own layer, the game told it's open")
  T.check(Sh.sceneTop(), "on top")
  do
    local TC = require("src.core.TouchControls")
    local en0 = TC.enabled
    TC.enabled = true
    frame(1)
    T.check(TC.enabled ~= false, "the touch pad out over it")
    TC.enabled = en0
  end
  T.check(Sh.gearOpen("scene") == true, "Kanto Gear stands down while it's up (a controller's buttons ours)")
  T.check(waitFor(function() return wst() and wst().words.pages ~= nil end, 120), "What? It's evolving: the game's words")
  frame(1, "a")
  frame(30)
  T.check(wst().words.pages ~= nil, "A doesn't take those words away (nothing waits on them)")
  T.check(waitFor(function() return wst().phase == "cycle" end, 400), "the swap starts")
  frame(60)
  local kb = garbageOf(60)
  T.check(kb < 0.5, ("the swap: next to no garbage (%.3f KB a frame)"):format(kb))
  K.setTextScale(1.3)
  T.check(pcall(frame, 10), "the text at 130%")
  K.setTextScale(1)
  T.eq(P.speciesOf(mon), P.speciesFromNational(4), "still itself while it swaps")
  T.check(waitFor(function() return P.speciesOf(mon) == into end, 1500), "the change at the point of no return")
  T.check(ES.isOpen() and wst().phase == "burst", "the flash; still open")
  T.check(pressUntil(function() return wst().phase == "stats" end), "after the congratulations: the stats card")
  local job = Ts.state().ctx.scene
  T.check(job.before and job.after and job.after[2] > job.before[2] and job.after[1] > job.before[1],
          "its stats before and after the change (Attack " .. tostring(job.before and job.before[2]) .. " -> "
          .. tostring(job.after and job.after[2]) .. ")")
  -- (measured once the numbers stop counting: each new one's text is made the first time it shows)
  frame(90)
  local kbS = garbageOf(60)
  T.check(kbS < 0.5, ("the stats card: next to no garbage (%.3f KB a frame)"):format(kbS))
  do
    local wn = win()
    local d0, err = wn.draw, nil
    wn.draw = function(...)
      local ok, e = pcall(d0, ...)
      if not ok then err = e end
    end
    frame(5)
    wn.draw = d0
    T.check(err == nil, "the card draws (" .. tostring(err) .. ")")
  end
  K.setTextScale(1.3)
  T.check(pcall(frame, 10), "the card's text at 130%")
  K.setTextScale(1)
  frame(1, "a")
  T.check(wst().phase == "learn", "A: on to the moves")
  local said, stray = {}, nil
  T.check(pressUntil(function()
    local w = Sh.sceneOpen() and wst() and wst().words
    for _, p in ipairs(w and w.pages or {}) do
      if not said[p] then
        said[p], said[#said + 1] = true, p
        if p:find("\\", 1, true) then stray = p end
      end
    end
    return not Sh.sceneOpen()
  end), "A through the words: closed")
  T.check(#said > 0 and stray == nil, "the move's words without the game's codes (" .. tostring(stray or said[#said]) .. ")")
  T.eq(got[1], "evolved:true", "the game's onDone: evolved, with the Pokémon")
  T.check(#got == 1 and not ES.isOpen() and not Stack.has(Sh.SCENE_ID), "once; the game told it's shut, the layer gone")
  T.check(Sh.gearOpen("scene") == false, "and the Gear back after")
  T.eq(P.moveSlotCount(mon), moves0 + 1, "the move it learns at its level, learned after")
end

-- ------- B stops it: Magikarp stays Magikarp
do
  local mon = s.party[3]
  local from = P.speciesOf(mon)
  local got = nil
  ES.start(mon, P.speciesFromNational(130), { session = s, onDone = function(r) got = r end })
  T.check(waitFor(function() return wst() and wst().phase == "cycle" end, 400), "another: the swap")
  frame(20)
  frame(1, "b")
  T.check(wst().phase == "cancel", "B: stopped")
  T.check(pressUntil(function() return not Sh.sceneOpen() end), "A: closed")
  T.eq(got, "stopped", "the game's onDone: stopped")
  T.eq(P.speciesOf(mon), from, "unchanged")
end

-- ------- with the transitions on (a canvas stood in): the game hears once the scene is gone, and a second evolution
-- asked for while the first is still on its way out is ours too (AUDIT_TODO H16)
do
  rawset(G, "newCanvas", function() return { getDimensions = function() return 480, 320 end } end)
  rawset(G, "getDimensions", function() return 480, 320 end)
  Ts._canGrow = nil
  local mon = s.party[3]
  local got = {}
  ES.start(mon, P.speciesFromNational(130), { session = s, onDone = function(r) got[#got + 1] = "1:" .. r end })
  T.check(waitFor(function() return wst() and wst().phase == "cycle" end, 400), "with the transitions: the swap")
  frame(1, "b")
  T.check(pressUntil(function() return Ts.leaving() end), "B, then A: on its way out")
  T.eq(#got, 0, "  the game not told yet")
  local second
  ES.start(s.party[2], P.speciesFromNational(26), { session = s, onDone = function(r) second = r end })
  T.check(Sh.sceneOpen("evolution") and ES.isOpen() and not Ts.leaving(),
    "a second evolution asked for meanwhile: ours, the first ended at once")
  T.check(#got == 1 and got[1] == "1:stopped", "  the first's answer given, once (" .. table.concat(got, ",") .. ")")
  frame(1)
  T.check(Stack.has(Sh.SCENE_ID) and second == nil, "  the second up")
  Stack.pop(Sh.SCENE_ID)
  frame(2)
  T.check(not Sh.sceneOpen() and #got == 1, "  gone; the first never answered twice")
  rawset(G, "newCanvas", nil)
  rawset(G, "getDimensions", nil)
  Ts._canGrow = nil
end

-- ------- a reset under it: closed quietly, the game told it's shut
do
  local got = nil
  ES.start(s.party[2], P.speciesFromNational(26), { session = s, onDone = function(r) got = r end })
  frame(5)
  Stack.pop(Sh.SCENE_ID)
  frame(2)
  T.check(not Sh.sceneOpen() and not ES.isOpen() and got == nil, "its layer gone: closed, the game told, nothing called")
end

-- ------- its switch off: the game's own
do
  L.modOptions.woob_os = { menuEvolution = false }
  T.eq(Sc.evolution(s.party[2], P.speciesFromNational(26), { session = s }), false, "Evolution off: the game's own")
  L.modOptions.woob_os = { modernMenus = false }
  T.eq(Sc.evolution(s.party[2], P.speciesFromNational(26), { session = s }), false, "Modern Menus off: the game's own")
  L.modOptions.woob_os = nil
end

-- (the keyboard: a key's index by its letter, on the page showing)
local Kb = X._test.env.keyboard
local function keyOf(ch)
  local lay = Kb.layout(wst().kb)
  for k = 1, #lay.keys do if lay.keys[k] == ch then return k end end
end
local function typeWord(word)
  for ch in word:gmatch(".") do
    local at = keyOf(ch)
    if not at then return false end
    win().tap(2200 + at)
  end
  return true
end

-- ------- after a first catch: the page, the question answered there, the battle's question not asked
do
  local sp = P.speciesFromNational(25)
  local done, arg = false, nil
  if family == "frlg" then
    DexUi.showRegistration(sp, { session = s, onDone = function() done = true end })
  else
    DexUi.showCaughtMon(sp, { session = s, personality = 7, onDone = function(c) done, arg = true, c end })
  end
  T.check(Sh.sceneOpen("caught") and wst().kb == nil, "the catch's page: ours, the page first")
  T.check(waitFor(function() return wst().words.pages ~= nil end, 200), "its words")
  T.check(pressUntil(asking), "then the question")
  -- (a controller's D-pad the game's input never hears -- another mod took it in a battle --: read from the pad;
  -- heard both ways, once)
  do
    local held = {}
    local pad = { isGamepadDown = function(_, b) return held[b] == true end }
    local js0 = love.joystick
    love.joystick = { getJoystickCount = function() return 1 end, getJoysticks = function() return { pad } end }
    local w = wst().words
    local sel0 = w.sel
    held.dpdown = true
    frame(1)
    held.dpdown = nil
    frame(3)
    T.check(w.sel ~= sel0, "the controller's Down, from the pad: the other answer (" .. tostring(sel0) .. " -> "
      .. tostring(w.sel) .. ")")
    local sel1 = w.sel
    held.dpup = true
    frame(1, "up")
    frame(1)
    held.dpup = nil
    frame(3)
    T.check(w.sel ~= sel1 and w.sel == sel0, "heard by the game too: once (" .. tostring(sel1) .. " -> " .. tostring(w.sel) .. ")")
    -- (its A from the pad alone too: Yes, the keyboard)
    w.sel = 1
    held.a = true
    frame(1)
    held.a = nil
    frame(3)
    love.joystick = js0
  end
  T.check(wst().kb ~= nil, "Yes by the controller's A, from the pad: the keyboard")
  -- (a phone upright, the touch pad out: the page above the pad's buttons; the keyboard alone, the pad away)
  do
    local TC = require("src.core.TouchControls")
    local en0, vis0, lay0 = TC.enabled, TC.visible, TC.layout
    TC.enabled = true
    TC.visible = function() return true end
    TC.layout = function() return { dpad = { cy = 740, w = 150 }, a = { cy = 690, w = 70 }, b = { cy = 750, w = 70 } } end
    local seen, draw0 = false, Ts.draw
    Ts.draw = function(G, vp) seen = vp.area return draw0(G, vp) end
    local vp0 = VP
    VP = { width = 450, height = 800 }
    frame(2)
    T.check(TC.enabled == false and seen == nil, "the keyboard: no touch pad over it, the whole screen")
    local kb0 = wst().kb
    wst().kb = nil
    TC.enabled = true
    frame(1)
    -- (the pad back as the player had it -- off here -- and the page above where its buttons are)
    T.check(TC.enabled == en0 and type(seen) == "table" and seen[2] + seen[4] <= 690 - 35,
            "the page before it: the pad as it was, the page above its buttons")
    wst().kb = kb0
    frame(1)
    VP = vp0
    Ts.draw = draw0
    TC.enabled, TC.visible, TC.layout = en0, vis0, lay0
  end
  T.check(typeWord("Spark"), "typed")
  T.eq(wst().kb.text, "Spark", "a capital, then small letters")
  frame(1, "b")
  T.eq(wst().kb.text, "Spar", "B: one letter back")
  win().tap(2200 + keyOf("k"))
  frame(20)
  local kb = garbageOf(60)
  T.check(kb < 0.5, ("the keyboard: next to no garbage (%.3f KB a frame)"):format(kb))
  frame(1, "start")
  frame(1, "a")
  T.check(waitFor(function() return not Sh.sceneOpen() end, 60), "OK: closed")
  T.check(done, "the game's onDone")
  if family == "rse" then
    T.check(type(arg) == "table" and arg.species == sp and arg.sprite ~= nil and arg.personality == 7,
            "Emerald's: with the picture it slides back")
  end
  local Runtime = require("src.mods.Runtime")
  local mon = { species = sp }
  T.eq(Runtime.call("catch.nickname", function() return true end, mon, {}), "Spark", "the battle's question: answered")
  T.eq(Runtime.call("catch.nickname", function() return true end, mon, {}), true, "once")
end

-- ------- No on the page: no nickname, not asked again
do
  local sp = P.speciesFromNational(16)
  if family == "frlg" then DexUi.showRegistration(sp, { session = s, onDone = function() end })
  else DexUi.showCaughtMon(sp, { session = s, onDone = function() end }) end
  T.check(pressUntil(asking), "a page: the question")
  local kb = garbageOf(60)
  T.check(kb < 0.5, ("the page: next to no garbage (%.3f KB a frame)"):format(kb))
  K.setTextScale(1.3)
  T.check(pcall(frame, 10), "the page's text at 130%")
  K.setTextScale(1)
  frame(1, "down")
  frame(1, "a")
  T.check(waitFor(function() return not Sh.sceneOpen() end, 60), "No: closed")
  T.eq(require("src.mods.Runtime").call("catch.nickname", function() return true end, { species = sp }, {}), false,
       "the battle keeps the species' name, no question")
end

-- ------- any other catch: the battle's question on the page, the box said there and not twice
do
  local Battle, Ui = require("src.core.game3.battle"), require("src.core.game3.battle.ui")
  local CatchSeq = require("src.core.game3.battle.catch_seq")
  local a0, st0, ph0, hl0, res0, log0 = Battle._active, Battle._st, Battle._phase, Ui._headless, CatchSeq.catchResult, Ui._log
  local sp = P.speciesFromNational(16)
  local kept = {} for i, m in ipairs(s.party) do kept[i] = m end
  s.party = {}
  Party.giveMon(s, sp, 12)
  local mon = s.party[1]
  s.party = kept
  local res = { mon = mon, location = "party" }
  CatchSeq.catchResult = function() return res end
  Battle._active, Battle._st, Ui._headless, Ui._log = true, {}, false, {}
  local function ask(cb)
    Battle._phase = "catch_nickname_prompt"
    Ui.askYesNo("Give a nickname to\nthe captured PIDGEY?", cb)
  end
  local yes, name
  -- (as the engine's own: Yes opens the naming screen, whose name ends it)
  local function engineCb(v)
    yes = v
    if v then
      Battle._phase = "catch_naming"
      Naming.open({ template = "CAUGHT_MON", maxLen = 10, species = sp, seed = "PIDGEY", sentToPc = res.location == "pc",
                    onDone = function(n) name = n Battle._phase = "ending" end })
    else
      Battle._phase = res.location == "pc" and "catch_pc_msg" or "ending"
      if res.location == "pc" then Ui.push("PIDGEY was sent to the PC.") end
    end
  end
  ask(engineCb)
  T.check(Sh.sceneOpen("caught") and yes == nil and wst().kb == nil, "a repeat catch: the page, the battle's question held")
  local job = Ts.state().ctx and Ts.state().ctx.scene
  T.check(job and job.first == false and job.facts and job.facts.levelText:find("12") and #job.facts.rows >= 2, "this one's level, nature, ability")
  T.check(waitFor(asking, 200), "straight to the question")
  local kb = garbageOf(60)
  T.check(kb < 0.5, ("its page: next to no garbage (%.3f KB a frame)"):format(kb))
  K.setTextScale(1.3)
  T.check(pcall(frame, 10), "its page at 130%")
  K.setTextScale(1)
  frame(1, "a")
  T.check(waitFor(function() return wst().kb ~= nil end, 60) and typeWord("Zip"), "Yes: the keyboard")
  frame(1, "start")
  frame(1, "a")
  T.check(waitFor(function() return not Sh.sceneOpen() end, 60) and yes == true and name == "Zip" and not Naming.isOpen(),
          "the name to the game at once, no second keyboard")
  -- (upright: one group -- the Pokémon stays where it is from the question to the keyboard)
  do
    local w0, h0 = VP.width, VP.height
    VP.width, VP.height = 480, 1040
    yes, name = nil, nil
    ask(engineCb)
    T.check(waitFor(asking, 200), "upright: the question")
    frame(20)
    local at, size = wst().place.cy, wst().place.size
    frame(1, "right")
    T.check(wst().words.sel == 2, "Yes / No side by side: Right goes to No")
    frame(1, "left")
    frame(1, "a")
    T.check(waitFor(function() return wst().kb ~= nil end, 60), "the keyboard")
    frame(40)
    T.check(math.abs(wst().place.cy - at) < 0.01 and math.abs(wst().place.size - size) < 0.01, "the Pokémon hasn't moved")
    local kb1 = garbageOf(40)
    T.check(kb1 < 0.5, ("next to no garbage upright (%.3f KB a frame)"):format(kb1))
    K.setTextScale(1.3)
    T.check(pcall(frame, 5), "at 130% too")
    K.setTextScale(1)
    for _, h in ipairs({ 420, 520, 640 }) do
      VP.height = h
      T.check(pcall(frame, 3), "480 x " .. h)
    end
    frame(1, "start")
    frame(1, "a")
    T.check(waitFor(function() return not Sh.sceneOpen() end, 60) and yes == false, "OK with nothing typed: no name")
    VP.width, VP.height = w0, h0
  end
  -- (No, and it went to the PC: said on the page, the battle's line left out; the next line isn't)
  local okSaid, said = pcall(require("src.core.game3.storage").pcTransferMessage, s, "PIDGEY", false)
  res.location, yes, name = "pc", nil, nil
  ask(engineCb)
  T.check(waitFor(asking, 200), "another, to the PC")
  frame(1, "down")
  frame(1, "a")
  local n0 = #Ui._log
  if okSaid and type(said) == "string" and said ~= "" then
    T.check(waitFor(function() return wst() and wst().words.pages ~= nil and not wst().words.ask end, 60) and yes == nil, "No: the box, on the page")
    T.check(pressUntil(function() return not Sh.sceneOpen() end) and yes == false, "then closed, the answer given")
    T.eq(#Ui._log, n0, "the battle's own line: not said twice")
    Battle._phase = "catch_pc_msg"
    Ui.push("A line of its own.")
    T.eq(#Ui._log, n0 + 1, "the next one said")
  else
    T.check(pressUntil(function() return not Sh.sceneOpen() end) and yes == false, "closed, the answer given")
  end
  -- (the battle gone from under it: ours goes too; a question of the battle's that isn't this one is its own)
  res.location, yes = "party", nil
  ask(engineCb)
  Battle._active = false
  frame(3)
  T.check(not Sh.sceneOpen() and yes == nil, "the battle ended from outside: closed quietly")
  Battle._active, Battle._phase = true, "choosing"
  pcall(Ui.askYesNo, "Will you switch?", function() end)
  T.check(not Sh.sceneOpen(), "another question: the battle's")
  Ui._pendingYesNo = nil
  pcall(function() require("src.ui.game3.message").close() end)
  Ui._queue = {}
  Battle._active, Battle._st, Battle._phase, Ui._headless, CatchSeq.catchResult, Ui._log = a0, st0, ph0, hl0, res0, log0
end

-- ------- the naming screen for a Pokémon: ours
do
  local sp = P.speciesFromNational(25)
  local named = nil
  local stand = Naming.open({ template = "CAUGHT_MON", maxLen = 10, species = sp, seed = "PIKACHU",
                              title = "PIKACHU's nickname?", sentToPc = false, session = s,
                              onDone = function(n) named = n end })
  T.check(Sh.sceneOpen("caught") and Naming.isOpen() and Naming._state == stand and stand.woobOs,
          "a catch's nickname: ours, the game's flag up")
  T.check(wst().kb ~= nil, "the keyboard at once")
  T.check(pcall(Naming.draw) and pcall(Naming.update, 1 / 60), "the game's own naming screen drawn or ticked meanwhile: nothing")
  frame(10)
  T.check(typeWord("Zap"), "typed")
  K.setTextScale(1.3)
  T.check(pcall(frame, 10), "the text at 130%")
  K.setTextScale(1)
  frame(1, "start")
  frame(1, "a")
  T.check(waitFor(function() return not Sh.sceneOpen() end, 60), "OK: closed")
  T.check(named == "Zap" and not Naming.isOpen() and Naming._state == nil, "the game's onDone with the name, its flag down")
  -- (nothing typed: the species' name, as the game)
  named = nil
  Naming.open({ template = "NICKNAME", maxLen = 10, species = sp, seed = "PIKACHU", session = s,
                onDone = function(n) named = n end })
  T.check(Sh.sceneOpen("caught"), "an Egg's or a gift's: ours too")
  frame(1, "start")
  frame(1, "a")
  T.check(waitFor(function() return not Sh.sceneOpen() end, 60) and named == "PIKACHU", "nothing typed: its own name")
  -- (a catch sent to the PC: where it went, then closed)
  named = nil
  Naming.open({ template = "CAUGHT_MON", maxLen = 10, species = sp, seed = "PIKACHU", sentToPc = true, session = s,
                onDone = function(n) named = n end })
  typeWord("Volt")
  frame(1, "start")
  frame(1, "a")
  -- (when the game has words for it: its naming screen says nothing without them either)
  local okSaid, said = pcall(Storage.pcTransferMessage, s, "Volt", Storage.isDestinationBoxFull(s))
  if okSaid and type(said) == "string" and said ~= "" then
    T.check(Sh.sceneOpen("caught") and wst().words.pages ~= nil and wst().kb == nil, "to the PC: the game says so")
  end
  T.check(pressUntil(function() return not Sh.sceneOpen() end) and named == "Volt", "then closed, with the name")
  -- (the game letting its screen go from outside: ours goes too)
  named = nil
  Naming.open({ template = "CAUGHT_MON", maxLen = 10, species = sp, seed = "PIKACHU", session = s,
                onDone = function(n) named = n end })
  Naming.dismiss()
  frame(2)
  T.check(not Sh.sceneOpen() and named == nil, "dismissed by the game: closed quietly")
  -- (a box's name: the game's own)
  -- (the game's own may not open headless -- Ruby and Sapphire's want their fonts -- but ours stays out)
  local okOwn, own = pcall(Naming.open, { template = "BOX", maxLen = 8, seed = "BOX 1", session = s,
                                          onDone = function() end })
  T.check(not Sh.sceneOpen() and not (okOwn and own and own.woobOs), "a box's name: the game's own")
  pcall(Naming.dismiss)
  -- (its switch off)
  L.modOptions.woob_os = { menuCatch = false }
  okOwn, own = pcall(Naming.open, { template = "CAUGHT_MON", maxLen = 10, species = sp, seed = "PIKACHU",
                                    session = s, onDone = function() end })
  T.check(not Sh.sceneOpen() and not (okOwn and own and own.woobOs), "Catch & Name off: the game's own")
  pcall(Naming.dismiss)
  L.modOptions.woob_os = nil
end

T.finish("woob_os scenes (" .. GAME .. ")")
