-- Standalone: luajit mods/woob_os/tests/call_test.lua [game] (from the gen1recomp root; needs that cart
-- imported, Emerald by default).
--
-- The field's phone calls (src/fieldcall.lua) over the engine's own Match Call: a trainer's call rings, is taken or
-- declined, and goes into the Phone's Recents either way; every call the cart's scripts make is taken to its end
-- (with no Decline, whatever is pressed); and the game is told a call is over exactly once on every way out: hung
-- up, declined, a draw or a press of ours failing, never drawn, our layer taken away, a reset, the option off. No
-- call leaves the step's queue or a script waiting. Next to no garbage while one is up. The other games: no calls.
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
                         newMesh = function() error("no meshes headless") end },
                       { __index = function() return noop end })
love = { timer = { getTime = function() return clock end }, graphics = G }

require("src.core.GameVersion").set(GAME)
love.filesystem = {
  getInfo = function(p)
    local f = io.open(GAME .. "/" .. p, "rb")
    if f then f:close() return {} end
  end,
  load = function(p) return loadfile(GAME .. "/" .. p) end,
}
local function readCache(rel)
  local f = io.open(GAME .. "/" .. rel, "rb")
  if not f then return nil end
  local bytes = f:read("*a")
  f:close()
  return require("src.import.CacheBlob").decode(rel, bytes)
end
require("src.core.game3.dataset").cache = function()
  return { read = function(_, rel) return readCache(rel) end, exists = function(_, rel) return readCache(rel) ~= nil end }
end

local run = T.sdk.loadMods({ "mods/woob_os" }, { data = {}, generation = 3 })
T.eq(#run.errors, 0, "loads clean (" .. tostring(run.errors[1]) .. ")")
run.loader.events:emit("game.ready", {})
local X = run.loader.exports.woob_os
-- (an update's notice stays out of the way)
if X and X._test and X._test.env.notice then X._test.env.notice.WAIT = math.huge end
local Fc, Ph, Sh, K = X._test.calls, X._test.phone, X._test.shell, X._test.kit
local Stack = require("src.ui.game3.stack")
T.check(Fc ~= nil, "the calls are made")

if GAME ~= "emerald" then
  -- (no Match Call: nothing ever starts one, and Settings has no row for it)
  T.check(not Fc.isOpen(), "no call")
  local W = X._test.apps.byId("settings").window({ session = {}, mode = "pc", family = "rse", rows = {} }, X._test.env)
  local feats, found
  for i = 1, 60 do
    local name, v = debug.getupvalue(W.featureRows, i)
    if name == "FEATURE_TOGGLES" then feats = v end
  end
  W.featureRows()
  for _, r in ipairs(feats or {}) do found = found or r.key == "fieldCalls" end
  T.check(feats ~= nil and #feats > 0, "Settings has its Features rows")
  T.check(not found, "no row for it in Settings")
  T.finish("woob_os calls (" .. GAME .. ")")
  run.release()
  return
end

local Runtime = require("src.core.game3.runtime")
local Win, MC = require("src.ui.game3.rse.pokenav.call_window"), require("src.core.game3.rse.match_call")
local StepEvents, Rematch = require("src.core.game3.step_events"), require("src.core.game3.rse.rematch")
local C = require("src.core.game3.constants").of("emerald")
-- (the game's window plays its ring through a table of sounds not loaded here)
require("src.ui.game3.rse.scene_kit").playSe = function() end
local saveData = {}
Ph.store = { get = function(_, k) return saveData[k] end, set = function(_, k, v) saveData[k] = v end }
X._test.settings.cache = { read = function() return nil end, write = function() end }

local s = { name = "WOS", playerName = "WOS", party = {}, money = 3000, flags = {}, vars = {}, gender = 0,
            meta = { playthroughId = "call-run" }, dex = { seen = {}, owned = {}, caught = {} } }
local live = s
Runtime.getSession = function() return live end

local VP = { gameX = 120, gameY = 0, gameWidth = 720, gameHeight = 480, scale = 3, width = 960, height = 480 }
local GAMEOBJ = { phase = "field" }
local function input(...)
  local p = {}
  for _, k in ipairs({ ... }) do p[k] = true end
  return { wasPressed = function(_, k) return p[k] == true end, isDown = function() return false end }
end
-- a frame as the engine runs one: the top layer stepped and given the buttons, the HUD drawn
local drawing = true
local function frame(...)
  clock = clock + 1 / 60
  local top = Stack.top()
  if top and top.mod.update then pcall(top.mod.update, 1 / 60) end
  top = Stack.top()
  if top and top.mod.handleInput then top.mod.handleInput(input(...)) end
  if drawing then Sh.frame(GAMEOBJ, VP) end
end
local function frames(sec) for _ = 1, math.ceil(sec * 60) do frame() end end
local ended = 0
local function reset()
  Stack.clear()
  StepEvents.flush()
  ended, live, drawing = 0, s, true
  if Fc.isOpen() then frame() end
end
-- (the step's queue, run as the engine runs it)
local function runQueue()
  local ev = table.remove(StepEvents._queue, 1)
  if ev then ev.run(function() ended = ended + 1 end) end
  return ev ~= nil
end
local CINDY = C.trainers.byName.TRAINER_CINDY_1
MC.mapName = MC.mapName or function() return "?" end
local rolls
MC.rng = function() return rolls and table.remove(rolls, 1) or 1 end
local function ring()
  reset()
  MC.startCall(s, nil, { trainerId = CINDY })
  T.check(runQueue(), "a step's call is queued")
  return Fc.state()
end
-- (the box's words as they read, every page)
local function words(st)
  local out = {}
  for _, p in ipairs(st.pages or {}) do
    for _, pre in ipairs(p) do out[#out + 1] = pre[#pre] end
  end
  return table.concat(out, " ")
end
local function theGames() local top = Stack.top(); return top ~= nil and top.id == Win.ID end

-- ------- a trainer's call

do
  local st = ring()
  T.check(st ~= nil and Fc.isOpen() and Win.isOpen(), "a trainer's call: ours rings (the game's window says one is up)")
  T.eq(Stack.top().id, Fc.ID, "a layer over the field: play stands still")
  T.check(not Stack.fullscreen() and Stack.top().hideBelow == false, "the field still drawn under it")
  T.eq(st.name, "Cindy", "who it is")
  T.check(st.title:find("Incoming call from Cindy", 1, true) ~= nil, "\"" .. st.title .. "\"")
  T.check(st.desc and st.desc ~= "" and tonumber(st.pic) ~= nil, "their class and picture (" .. tostring(st.desc) .. ")")
  local chosen = 0
  local sel = MC.selectMessage
  MC.selectMessage = function(...) chosen = chosen + 1 return sel(...) end
  frame("a")
  T.eq(st.phase, "ring", "a press as it starts to ring is let go by")
  frames(3)
  T.check(st.phase == "ring" and ended == 0 and chosen == 0, "it rings until it's answered, nothing chosen yet")
  T.check(st.rings >= 2, "ringing again (" .. st.rings .. ")")
  local yes, no = Fc._hits()
  T.check(yes[3] > 0 and no[3] > 0, "Accept and Decline to tap")
  frame("a")
  T.eq(st.phase, "talk", "A: taken")
  T.eq(chosen, 1, "their words chosen as it's taken, once")
  frames(0.5)
  T.check(st.pages and #st.pages >= 1, "their words in the box")
  T.check(not words(st):find("CINDY:", 1, true), "without their name before them (" .. words(st):sub(1, 60) .. ")")
  frame("a")
  T.check(st.full, "A: the rest of the page at once")
  local n = #st.pages
  for _ = 1, n * 2 + 2 do
    if st.phase ~= "talk" then break end
    T.eq(ended, 0, "the game still held")
    frame("a")
    frames(0.1)
  end
  T.eq(st.phase, "out", "after the last page it hangs up")
  frames(0.4)
  T.check(not Fc.isOpen() and not Stack.has(Fc.ID), "gone, its layer with it")
  T.eq(ended, 1, "the step's event ended, once")
  T.eq(#Ph.recents(s), 1, "in the Phone's Recents")
  T.check(Ph.recents(s)[1].text ~= "" and not Ph.recents(s)[1].declined, "with the words")
  frames(1)
  T.eq(ended, 1, "and never again")
  MC.selectMessage = sel
end

do
  -- declined
  local st = ring()
  local chosen = 0
  local sel = MC.selectMessage
  MC.selectMessage = function(...) chosen = chosen + 1 return sel(...) end
  frames(0.5)
  frame("b")
  T.eq(st.phase, "out", "B: declined")
  frames(0.4)
  T.check(not Fc.isOpen() and ended == 1, "the game goes on, told once")
  T.eq(chosen, 0, "no words chosen: no rematch asked for")
  local r = Ph.recents(s)[1]
  T.check(r.declined and r.incoming and r.text == "" and type(r.key) == "string", "in Recents as declined")
  MC.selectMessage = sel
  -- (registered: the row is their contact, to call back; else it's only a line)
  local idx = Rematch.tableIdOf(CINDY)
  T.eq(r.key, "t" .. idx, "kept as their contact")
  local W = X._test.apps.byId("phone").window({ session = s, mode = "pad", family = "rse", rows = {}, app = "phone" },
    X._test.env)
  W.state.tab = 2
  W.refresh()
  W.state.cursor = 1
  W.input(input("a"), setmetatable({}, { __index = function() return false end }))
  T.check(W.state.view ~= "call", "nothing to hear again when it's opened")
end

do
  -- by touch: Decline as it's let go, a finger sliding off takes it back
  local st = ring()
  frames(0.5)
  local yes, no = Fc._hits()
  local nx, ny = no[1] + no[3] / 2, no[2] + no[4] / 2
  T.check(not Sh.pointer({ phase = "pressed", id = 1, x = 4, y = 4 }), "a press elsewhere isn't ours")
  T.check(Sh.pointer({ phase = "pressed", id = 1, x = nx, y = ny }), "a press on Decline is")
  Sh.pointer({ phase = "moved", id = 1, x = 4, y = 4 })
  Sh.pointer({ phase = "released", id = 1, x = 4, y = 4 })
  T.eq(st.phase, "ring", "slid off: nothing")
  Sh.pointer({ phase = "pressed", id = 2, x = yes[1] + 4, y = yes[2] + 4 })
  Sh.pointer({ phase = "released", id = 2, x = yes[1] + 4, y = yes[2] + 4 })
  T.eq(st.phase, "talk", "a tap on Accept takes it")
  frames(0.5)
  local _, _, card = Fc._hits()
  for i = 1, 40 do
    if st.phase ~= "talk" then break end
    Sh.pointer({ phase = "pressed", id = 2 + i, x = card[1] + 20, y = card[2] + 8 })
    Sh.pointer({ phase = "released", id = 2 + i, x = card[1] + 20, y = card[2] + 8 })
    frame()
  end
  frames(0.4)
  T.check(not Fc.isOpen() and ended == 1, "taps alone take it to the end")
end

do
  -- a sprite mod's picture can be a canvas, which a window changing size wipes: asked for again, never kept
  local TP = require("src.core.game3.trainer_pic")
  local front, asked = TP.front, 0
  local canvas = { typeOf = function(_, t) return t == "Canvas" end }
  TP.front = function() asked = asked + 1 return { image = canvas } end
  T.check(Ph.picture(77) == canvas and Ph.picture(77) == canvas and asked == 2, "a canvas for a picture: asked for each time")
  TP.front = function() asked = asked + 1 return { image = { typeOf = function() return false end } } end
  local one = Ph.picture(78)
  T.check(one ~= nil and Ph.picture(78) == one and asked == 3, "an image: kept")
  -- (LÖVE 12, the iPhone app's: one type for both, told apart by isCanvas)
  local function texture(is) return { typeOf = function(_, t) return t == "Texture" end, isCanvas = function() return is end } end
  local canvas12, image12 = texture(true), texture(false)
  TP.front = function() asked = asked + 1 return { image = canvas12 } end
  T.check(Ph.picture(79) == canvas12 and Ph.picture(79) == canvas12 and asked == 5, "LÖVE 12, a canvas: asked for each time")
  TP.front = function() asked = asked + 1 return { image = image12 } end
  T.check(Ph.picture(80) == image12 and Ph.picture(80) == image12 and asked == 6, "LÖVE 12, an image: kept")
  TP.front = front
end

-- ------- every call the cart's scripts make

local ids = {}
do
  local scripts = assert(load(readCache("data/generated/gba/scripts/scripts.lua"), "scripts", "t", {}))()
  local texts = assert(load(readCache("data/generated/gba/scripts/text.lua"), "text", "t", {}))()
  local seen = {}
  for _, ops in pairs(scripts) do
    for _, o in ipairs(type(ops) == "table" and ops or {}) do
      local op = type(o) == "table" and (o.op or o[1])
      local ptr = type(o) == "table" and (o.ptr or o[1])
      if op == "pokenavcall" and texts[ptr] and not seen[ptr] then
        seen[ptr] = true
        ids[#ids + 1] = { ptr = ptr, ir = texts[ptr] }
      end
    end
  end
  T.check(#ids >= 7, "the cart's own story calls (" .. #ids .. ")")
  local WHO = { Scott = 0, Dad = 0, Wally = 0, Roxanne = 0, May = 0, Brendan = 0 }
  for _, c in ipairs(ids) do
    reset()
    -- (as the script's command does: the script held on `nativePoll`)
    local vm = { ctx = { stringVars = {} }, getText = function(_, p) return p == c.ptr and c.ir or nil end, adapters = {} }
    T.check(MC.fieldMessage(vm, c.ptr) == true and vm.ctx.nativePoll() == false, "the script waits")
    local st = Fc.state()
    T.check(st ~= nil and st.story, "ours rings")
    if st then
      WHO[st.name or "?"] = (WHO[st.name or "?"] or 0) + 1
      T.check(Ph.picture(st.pic) ~= nil or st.pic ~= nil, tostring(st.name) .. ": their picture (" .. tostring(st.pic) .. ")")
      frames(0.6)
      local yes, no = Fc._hits()
      T.check(yes[3] > 0 and no[3] == 0, "only Accept")
      for _ = 1, 5 do frame("b"); frames(0.1) end
      T.check(st.phase == "ring" and not vm.ctx.nativePoll(), "B can't decline it")
      frame("a")
      frames(0.5)
      T.check(not words(st):find("Beep", 1, true) and not words(st):find(":", 1, true) or st.name == nil,
        "their words alone (" .. words(st):sub(1, 50) .. ")")
      local n = 0
      while Fc.isOpen() and n < 400 do frame(n % 2 == 0 and "a" or nil); frame(); n = n + 1 end
      T.check(vm.ctx.nativePoll() == true, tostring(st.name) .. "'s script goes on")
      T.check(not Stack.busy(), "nothing left on the screen")
    end
  end
  for who, n in pairs(WHO) do T.check(n > 0, who .. " calls, by name") end
end

-- ------- whatever goes wrong, the game is told once

local function storyCall()
  reset()
  local done = 0
  local st = nil
  MC.startCall(s, nil, { fromScript = true, text = { ir = ids[1].ir, ctx = { playerName = "WOS", stringVars = {} } },
                         onDone = function() done = done + 1 end })
  st = Fc.state()
  return st, function() return done end
end
-- (the game's own window, to its end)
local function playGames()
  local n = 0
  while theGames() and n < 4000 do frame(n % 8 == 0 and "a" or nil); n = n + 1 end
end

do
  local st, done = storyCall()
  frames(0.2)
  local tp = K.outCubic
  K.outCubic = function() error("a draw of ours fails") end
  frame()
  K.outCubic = tp
  T.check(not Fc.isOpen() and theGames(), "a draw failing: the game's own window has the call")
  T.eq(done(), 0, "the script still waiting on it")
  playGames()
  T.check(done() == 1 and not Stack.busy(), "and told once as that ends")

  st, done = storyCall()
  frames(0.5)
  frame("a")
  frames(0.4)
  local w = K.width
  K.width = function() error("no widths") end
  st.pages = nil
  frame()
  K.width = w
  T.check(theGames(), "failing halfway through the words: the same")
  playGames()
  T.eq(done(), 1, "told once")

  -- (a trainer's, failing once its words are chosen: those words, not chosen again)
  st = ring()
  frames(0.5)
  local chosen = 0
  local sel = MC.selectMessage
  MC.selectMessage = function(...) chosen = chosen + 1 return sel(...) end
  frame("a")
  K.outCubic = function() error("a draw of ours fails") end
  frame()
  K.outCubic = tp
  T.check(theGames() and chosen == 1, "a trainer's call failing after it's taken: the game's window")
  playGames()
  T.check(ended == 1 and chosen == 1, "its words not chosen twice, the step ended once")
  MC.selectMessage = sel

  -- (no words for a trainer: the call ends)
  st = ring()
  MC.selectMessage = function() error("no row for them") end
  frames(0.5)
  frame("a")
  frames(0.5)
  MC.selectMessage = sel
  T.check(not Fc.isOpen() and not Stack.busy() and ended == 1, "a caller with no words: the call just ends")

  -- (failing as it opens)
  reset()
  local push = Stack.push
  local first = true
  Stack.push = function(...)
    if first then first = false error("no layer") end
    return push(...)
  end
  st, done = storyCall()
  Stack.push = push
  T.check(not Fc.isOpen() and theGames(), "failing as it opens: the game's window")
  playGames()
  T.eq(done(), 1, "told once")

  -- (never drawn)
  st, done = storyCall()
  drawing = false
  frames(2.5)
  T.check(not Fc.isOpen() and theGames(), "never drawn: the game's window instead")
  drawing = true
  playGames()
  T.eq(done(), 1, "told once")

  -- (our layer taken away, the game still running)
  st, done = storyCall()
  frames(0.3)
  Stack.clear()
  frames(0.1)
  T.check(not Fc.isOpen() and done() == 1, "our layer taken away: the script goes on")

  -- (a reset, or another save loaded: nobody to tell, nothing left up)
  st, done = storyCall()
  frames(0.3)
  Stack.clear()
  live = { name = "OTHER" }
  frames(0.1)
  T.check(not Fc.isOpen() and done() == 0, "a reset: the call goes, the old script isn't touched")
  live = s

  -- (the game's end of a call failing is said, not thrown)
  reset()
  MC.startCall(s, nil, { fromScript = true, text = { ir = ids[1].ir, ctx = {} }, onDone = function() error("theirs") end })
  local n = 0
  frames(0.5)
  T.check(pcall(function()
    while Fc.isOpen() and n < 400 do frame(n % 2 == 0 and "a" or nil); n = n + 1 end
  end) and not Fc.isOpen(), "an error in the game's end of it stays out of the way")

  -- (one while a menu's still closing over it can't be: but two in a row can)
  st, done = storyCall()
  frames(0.5)
  local _, done2 = storyCall()
  T.check(Fc.isOpen() and done2() == 0, "a second call after a reset rings as the first did")
end

-- ------- the option

do
  T.check(X._test.env.option("fieldCalls", true) ~= false, "on unless it's turned off")
  local o = run.loader.modOptions.woob_os or {}
  run.loader.modOptions.woob_os = o
  local was = o.fieldCalls
  o.fieldCalls = false
  local _, done = storyCall()
  T.check(not Fc.isOpen() and theGames(), "off: the game's window, as ever")
  playGames()
  T.eq(done(), 1, "its own end")
  o.fieldCalls = was
  local W = X._test.apps.byId("settings").window({ session = s, mode = "pad", family = "rse", rows = {} }, X._test.env)
  local feats, at
  for i = 1, 60 do
    local name, v = debug.getupvalue(W.featureRows, i)
    if name == "FEATURE_TOGGLES" then feats = v end
  end
  W.featureRows()
  for i, r in ipairs(feats or {}) do if r.key == "fieldCalls" then at = i end end
  T.check(at ~= nil, "its switch in Settings > Features")
end

-- ------- the drawing

do
  local st = ring()
  frames(1.2)
  for _ = 1, 200 do frame() end
  local function kbOf(fn)
    local best = math.huge
    for _ = 1, 6 do
      collectgarbage("collect")
      collectgarbage("stop")
      local kb = collectgarbage("count")
      for _ = 1, 60 do clock = clock + 1 / 600; fn() end
      best = math.min(best, (collectgarbage("count") - kb) / 60)
      collectgarbage("restart")
    end
    return best
  end
  local function draw() Fc.frame(G, VP) end
  local kb = kbOf(draw)
  T.check(kb < 0.5, string.format("ringing: next to no garbage (%.3f KB/frame)", kb))
  frame("a")
  frames(0.6)
  kb = kbOf(draw)
  T.check(kb < 0.5, string.format("talking: next to no garbage (%.3f KB/frame)", kb))
  -- (inside the picture and the window at every size of text, wide and upright)
  for _, ts in ipairs({ 1, 1.15, 1.3 }) do
    K.setTextScale(ts)
    for _, vp in ipairs({ VP, { gameX = 0, gameY = 100, gameWidth = 480, gameHeight = 320, scale = 2, width = 480, height = 900 },
                          { gameX = -60, gameY = 0, gameWidth = 600, gameHeight = 400, scale = 2.5, width = 480, height = 400 } }) do
      Fc.frame(G, vp)
      local _, _, c = Fc._hits()
      T.check(c[1] >= 0 and c[1] + c[3] <= vp.width and c[2] >= 0 and c[2] + c[4] <= vp.gameY + vp.gameHeight,
        string.format("the box inside the picture (%d%%, %d wide)", ts * 100, vp.width))
    end
  end
  K.setTextScale(1)
  for _, theme in ipairs({ "dark", "oled", "retro", "retroDark", "heartGold", "soulSilver", "white", "black", "light" }) do
    K.setTheme(theme)
    T.check(pcall(frame) and Fc.isOpen(), "drawn in " .. theme)
  end
  T.check(st ~= nil, "the call still up")
  reset()
end

-- ------- the words of it

do
  local name, text = Fc.parse("\226\128\166 \226\128\166\n\226\128\166 Beep!\n\nSCOTT: Hiya, WOS!\n\nBye: now.")
  T.check(name == "SCOTT" and text == "Hiya, WOS!\n\nBye: now.", "the beep and the name off the front, nothing else")
  name, text = Fc.parse("\194\161Bip!\n\nBLASCO: \194\161Hey, hola!\n\nAdi\195\179s.")
  T.check(name == "BLASCO" and text == "\194\161Hey, hola!\n\nAdi\195\179s.", "Spanish's beep, a word with no dots")
  name, text = Fc.parse("\194\161Bip!\n\nHola.")
  T.check(name == nil and text == "\194\161Bip!\n\nHola.", "a word like it with no name after: left")
  name, text = Fc.parse("Hello there.\n\nIt's me: MAY.")
  T.check(name == nil and text == "Hello there.\n\nIt's me: MAY.", "no name to take off: the words as they are")
  name, text = Fc.parse("")
  T.check(name == nil and text == "", "no words at all")
  text = Ph.wordsOf({ { t = "text", s = "One sentence over" }, { t = "nl" }, { t = "text", s = "three lines of" },
                      { t = "scroll" }, { t = "text", s = "the game's." }, { t = "para" }, { t = "text", s = "Two." },
                      { t = "eos" } }, {})
  T.eq(text, "One sentence over\nthree lines of\nthe game's.\n\nTwo.", "a sentence the game scrolls through stays whole")
  local lines = Fc._wrapText("one two three four five six", 30, 6)
  T.eq(table.concat(lines, " "), "one two three four five six", "wrapped, every word there")
  -- (the game's short pages go on together, whole ones; a long one over as many as it needs)
  local p = Fc._pagesOf("One.\n\nTwo.\n\nThree.\n\nFour.", 200, 3)
  T.check(#p == 2 and #p[1] == 3 and #p[2] == 1, "three short pages on one screen, the fourth on the next")
  p = Fc._pagesOf("One.\n\naaaa bbbb cccc\n\nTwo.", 30, 3)
  local most = 0
  for _, q in ipairs(p) do most = math.max(most, #q) end
  T.check(most <= 3 and #p >= 2, "never more than three lines")
end

T.finish("woob_os calls (" .. GAME .. ")")
run.release()
