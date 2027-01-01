-- Standalone: luajit mods/woob_os/tests/dialogue_test.lua [game] (from the gen1recomp root; needs that cart
-- imported, Emerald by default).
--
-- WoobOS's dialogue boxes (src/dialogue.lua, src/apps/dialogue_view.lua): off unless turned on; only the drawing is
-- ours. The game's own box is left out only while ours is drawn, and is back for good when ours fails; one drawn by a
-- scene, in a battle, under a transition, or with words only the game can draw stays the game's; a box open but out of
-- sight isn't shown; fades; taps; long lists; the small windows; whose words they are, by ids; no garbage.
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
local Dg, V, Sh = X._test.dialogue, X._test.dialogueView, X._test.shell
T.check(Dg ~= nil and V ~= nil, "it's there")
local Settings = X._test.settings
if Settings then Settings.cache = { read = function() return nil end, write = noop } end
local opts = run.loader.modOptions
opts.woob_os = opts.woob_os or {}
local o = opts.woob_os
local req = require
local Msg, Choice, Pass, Stack, Fade = req("src.ui.game3.message"), req("src.ui.game3.choice"), req("src.ui.game3.ui_pass"),
  req("src.ui.game3.stack"), req("src.ui.game3.fade")
local Money, Coins, Lift = req("src.ui.game3.money_box"), req("src.ui.game3.coins_box"), req("src.ui.game3.elevator_window")
local List = req("src.core.game3.scripting.natives_listmenu")
local FF, Chrome, Window = req("src.ui.game3.frlg_font"), req("src.ui.game3.chrome"), req("src.ui.game3.window")

-- the game's own drawing, counted (each box's frame is drawn once by it)
local own = { msg = 0, win = 0 }
Chrome.dialogueFrame = function() own.msg = own.msg + 1 end
Chrome.signFrame = Chrome.dialogueFrame
Chrome.stdFrame = function() own.win = own.win + 1 end
Window.stdFrame, Window.userFrame, Window.printPx, Window.cursorPx = Chrome.stdFrame, Chrome.stdFrame, noop, noop
FF.draw = function() return 0, 0, 0 end
Chrome.promptArrow = noop
if GAME == "ruby" or GAME == "sapphire" then
  -- (their fonts' faces aren't in a test's cache)
  FF.measure, FF.advance = function(t) return 6 * select(2, tostring(t):gsub("[^\128-\191]", "")) end, function() return 6 end
end
if not pcall(Chrome.arrowSpec) then Chrome._arrowSpec = { lastPage = false, period = 8 } end
for _, name in ipairs({ "map_name_popup", "map_preview_screen", "mon_pic", "museum_fossil_pic", "wireless_icon" }) do pcall(req, "src.ui.game3." .. name) end
local pass0 = Pass.drawUi
T.check(Dg.wrap() and Dg.wrap(), "wrapped, twice over")
local pass1 = Pass.drawUi
T.check(pass1 ~= pass0 or Pass.__woobOsDialogue ~= nil, "the pass")

local VP = { width = 960, height = 640, gameX = 0, gameY = 0, gameWidth = 960, gameHeight = 640, scale = 4 }
local TALL = { width = 1080, height = 2400, gameX = 60, gameY = 880, gameWidth = 960, gameHeight = 640, scale = 4 }
local vpNow = VP
-- a frame as the engine draws one: the picture, then render.hud
local function frame(n, hud)
  local up
  own.msg, own.win = 0, 0
  for _ = 1, n or 1 do
    clock = clock + 1 / 60
    Pass.drawUi()
    if hud ~= false then up = Dg.frame(G, vpNow, nil) end
  end
  return up
end
local m = Dg.state().m
local function line(i)
  local ln, s = m.text and m.text.lines[i], ""
  for _, r in ipairs(ln and ln.runs or {}) do s = s .. r.cum[r.n] end
  return s
end
local function say(text, opt)
  Msg.reset()
  Choice.reset()
  frame(40)
  Msg.show(text, opt)
  Msg.skipReveal()
end
local taps = {}
Dg.tap = function(b) taps[#taps + 1] = b end
local function ptr(phase, x, y) return Dg.pointer({ phase = phase, id = 1, x = x, y = y }) end
local function tap(id)
  local x, y = V.at(id)
  T.check(x ~= nil, "a place for " .. tostring(id))
  if not x then return end
  ptr("pressed", x, y)
  frame(4)
  ptr("released", x, y)
  frame(10)
end

-- ------- the option
frame(3)
say("Hello there!")
T.check(not frame(3) and own.msg == 3, "off unless turned on: the game's box, every frame")
o.dialogueBoxes = true
T.check(frame(1) and own.msg == 0, "on: ours, the game's left out")
o.modernUi = false
T.check(not frame(1) or own.msg == 1, "Modern UI off: the game's")
o.modernUi = nil

-- ------- the words, as the game counts them
Msg.reset() frame(40)
Msg.show("Hi, you!\nSecond line.", { speed = 1 })
frame(1)
T.eq(m.shown, 0, "nothing said yet")
for _ = 1, 400 do Msg.tick() if Msg._revealed == 5 then break end end
frame(1)
T.eq(m.shown, 5, "as many letters as the game has got to")
T.check(not m.arrow, "no arrow while it types")
Msg.skipReveal()
frame(1)
T.eq(line(1) .. "|" .. line(2), "Hi, you!|Second line.", "both lines")
T.check(m.shown >= Msg._total, "all of it")
do
  local want = GAME == "firered" or GAME == "leafgreen"
  local spec = Chrome.arrowSpec()
  if spec then want = spec.lastPage and true or false end
  T.eq(m.arrow, want, "the last page's arrow, as this game has it")
end
Msg.show("One.\fTwo.")
Msg.skipReveal()
frame(1)
T.check(m.arrow and line(1) == "One.", "a page with more after it: an arrow")
Msg.advance()
Msg.skipReveal()
frame(1)
T.eq(line(1), "Two.", "the next page")
do
  local L = Dg._.letters("{COLOR RED}Red{COLOR DARK_GRAY} {PKMN}\nx", FF.COLOR.NORMAL)
  T.eq(L.n, FF.countChars("{COLOR RED}Red{COLOR DARK_GRAY} {PKMN}\nx"), "letters counted as the game does")
  T.check(L[1].ink == Dg.INKS.red and L[4].ink == nil, "red words red, the rest the box's ink")
end

-- ------- a name of theirs before the words: on the plate
say("ARCHIE: We meet again.")
frame(1)
T.eq(tostring(m.name) .. "|" .. line(1), "ARCHIE|We meet again.", "the name on the plate")
T.check(m.shown >= m.text.n, "all the words")
for _, s in ipairs({ "It's 5: late", "Wow! Look: here", "LV: 5?x: 3", "Hello: you" }) do
  local n = Dg._.spoken(Dg._.letters(s, nil))
  if s ~= "LV: 5?x: 3" then T.eq(n, nil, "no name in: " .. s) end
end
say("ROUTE 101: north", { frame = "sign" })
frame(1)
T.check(m.name == nil and m.sign and line(1) == "ROUTE 101: north", "a sign: no name")

-- ------- the game's own box when it has to be
say("In a scene")
frame(2)
own.msg = 0
Msg.draw()
T.eq(own.msg, 1, "a scene drawing the box itself: the game's")
Stack.push("evolution_scene", { draw = function() Msg.draw() end }, { hideBelow = true })
Msg.show("In a scene")
own.msg = 0
frame(2)
T.eq(own.msg, 2, "one on the stack: the same")
T.check(not Dg.isUp() or not frame(20), "and none of ours")
Stack.clear()
do
  say("Hidden")
  T.check(frame(2), "up")
  local top = Stack.push
  Stack.push("bag", { draw = noop }, { hideBelow = true })
  Msg.open, Msg._pages = true, Msg._pages or { "Hidden" }
  T.check(not frame(1), "open but under a menu: not shown, gone at once")
  Stack.clear()
end
say("Behind a battle")
do
  local B = req("src.core.game3.battle")
  local was = B.isActive
  B.isActive = function() return true end
  T.check(frame(3) == false and own.msg == 3, "in a battle: the game's")
  B.isActive = was
  local BT = req("src.core.game3.battle_transition")
  local a, d = BT.isActive, BT.draw
  BT.isActive, BT.draw = function() return true end, noop
  T.check(frame(3) == false and own.msg == 3, "as a battle's coming in: the game's")
  BT.isActive, BT.draw = a, d
  Fade._wipe = { lhs = 1, rhs = 1 }
  local fd = Fade.draw
  Fade.draw = noop
  T.check(frame(3) == false and own.msg == 3, "under a wipe: the game's")
  Fade._wipe = nil
  T.check(frame(1), "ours again")
  Fade.t = 8
  frame(1)
  T.check(math.abs(m.fade - 0.5) < 0.01, "half faded, half there")
  Fade.t, Fade.draw = 0, fd
end
say("Jump\nhere")
Msg._pages[1] = "Far\252\019\080 off"
frame(3)
T.check(own.msg == 3, "words set out by the pen: the game's box")
for _, f in ipairs({ "voiceover", "battle" }) do
  say("Hm", { frame = f })
  T.check(not frame(20), f .. ": the game's")
end
say("No hud")
frame(2)
frame(10, false)
T.check(own.msg >= 6, "our frame not running (a screen over all of it): the game's box after " .. (10 - own.msg))
T.check(frame(2), "and ours back with it")
do
  local gd = Sh.game
  local host = X._test.env
  local C = opts.omni_ui
  say("x")
end

-- ------- answers
say("Really?", { stay = true })
local got
Choice.yesNo(function(yes) got = yes end)
T.check(frame(30) and own.win == 0, "Yes / No: ours")
T.check(m.nChoices == 2 and m.yesno and m.sel == 1, "two answers, on Yes")
Choice.move(1, 0)
frame(1)
T.eq(m.sel, 2, "the game's cursor")
do
  local x, y = V.at("box")
  T.check(ptr("pressed", x, y) == true and ptr("released", x, y) ~= false, "the words under a question take no press")
  frame(12)
  T.eq(#taps, 0, "nothing pressed")
end
tap(1)
T.check(Choice.cursor == 1 and #taps == 1 and taps[1] == "a" and got == nil, "a tap on Yes: the game's cursor there, then its A")
Choice.confirm()
T.eq(got, true, "the game takes it")
T.check(frame(20) and m.nChoices == 0, "the words stay")
do
  -- (the question answered by a button while a finger was down: nothing more)
  taps = {}
  Choice.yesNo(noop)
  frame(20)
  local x, y = V.at(2)
  ptr("pressed", x, y)
  frame(1)
  Choice.cancel()
  Choice.multi({ "A", "B", "C" }, 0, noop, {})
  frame(1)
  ptr("released", x, y)
  frame(12)
  T.eq(#taps, 0, "a press on a question that's gone does nothing")
  Choice.reset()
end
do
  taps = {}
  local many = {}
  for i = 1, 12 do many[i] = "Floor " .. i end
  Choice.multi(many, 0, noop, {})
  frame(10)
  T.check(m.nShow == 7 and V.at(1) and V.at(8) == nil, "a long list: seven of it")
  for _ = 1, 8 do Choice.move(1, 0) end
  frame(30)
  T.check(m.sel == 9 and V.at(9) and V.at(1) == nil, "it follows the cursor")
  tap(5)
  T.check(Choice.cursor == 5 and #taps == 1, "a tap picks the one it's on")
  Choice.multi({ "a", "b", "c", "d" }, 0, noop, { cols = 2 })
  frame(10)
  T.check(m.cols == 2 and m.nShow == 4 and V.at(4), "in columns")
  Choice.multi({ "a", "b\252\019\080c" }, 0, noop, {})
  frame(2)
  T.check(own.win > 0, "answers it can't read: the game's list")
  Choice.reset()
end
if List.Menu and List.LAYOUTS then
  taps = {}
  local labels = {}
  for i = 1, 12 do labels[i] = i == 2 and { text = "B", clearTo = 40, tail = "50" } or "F" .. i end
  Msg.closeStay()
  List.Menu.showItems(1, labels, { maxShowed = 7, count = 12, left = 1, top = 1, height = 12 }, 3, 1, noop)
  T.check(frame(10) and own.win == 0, "a scrolling list: ours")
  T.check(m.base == 3 and m.nShow == 7 and m.sel == 5 and m.choices[2] == "B 50", "where the game has it")
  tap(8)
  T.check(List.Menu.row == 5 and #taps == 1, "a tap on one")
  List.Menu.close()
  Stack.clear()
end
-- (what the cart's sellers have: names in their own case, prices apart, each thing's words)
do
  local frlg = GAME == "firered" or GAME == "leafgreen"
  local Multi = require("src.core.game3.scripting.multichoice")
  local Space = require("src.core.game3.scripting.space")
  local goods = Dg.goods
  T.check(goods ~= nil, "the goods are there to ask")
  local function rowsOf(id)
    local opts = Multi.resolve(id, 3)
    return opts
  end
  -- (every list of the table is that cart's: the number, the prices, the things)
  local lists = goods and goods.CARTS[GAME]
  for _, id in ipairs(frlg and { 13, 14, 26, 30, 41 } or { 42, 47, 48, 55, 72 }) do
    local opts = rowsOf(id)
    local rows = {}
    for i, s in ipairs(opts) do
      local n = tostring(type(s) == "table" and s.text or s):match("%s[^%d%s]*(%d[%d,]*)")
      rows[i] = { price = n and tonumber((n:gsub(",", ""))) or nil }
    end
    local got = goods.of(GAME, false, id, rows)
    T.check(got and #got == #opts - 1, "list " .. id .. ": its goods")
    for i, g in ipairs(got or {}) do
      local label = tostring(type(opts[i]) == "table" and opts[i].text or opts[i]):upper():gsub("[^%u%d]", "")
      local own = tostring(g.name):upper():gsub("[^%u%d]", ""):gsub("^(TM%d%d).*", "%1")
      -- (the glass furniture is called something else on the list)
      T.check(label:sub(1, #own) == own or (g.decor == 13 or g.decor == 6), "list " .. id .. ", " .. label .. ": " .. tostring(g.name))
      T.check(not tostring(g.name):find("%u%u%u%u"), tostring(g.name) .. ": in a name's case")
      T.check(g.species or #g.desc > 8, tostring(g.name) .. ": what it does")
      T.check(g.item == nil or type(g.own) == "string", tostring(g.name) .. ": how many in the Bag")
    end
    rows[1].price = 7
    T.check(id == 47 or id == 72 or goods.of(GAME, false, id, rows) == nil, "list " .. id .. " with another price: no goods")
  end
  T.check(goods.of(GAME, false, 9999, { {}, {} }) == nil, "another list: none")
  local kind = frlg and 5 or GAME == "emerald" and 7 or nil
  local labels
  if frlg then labels = List.labelsFor(5)
  elseif kind then labels = require("src.core.game3.scripting.natives_field_rse").scrollMultichoiceLabels and require("src.core.game3.scripting.natives_field_rse").scrollMultichoiceLabels(7) end
  if kind and labels then
    taps = {}
    say("Which would you like?", { stay = true })
    List.Menu.showItems(kind, labels, { maxShowed = 6, count = 12, left = 15, top = 1, height = 12 }, 0, 0, noop)
    T.check(frame(10) and own.win == 0, "the Berry Powder man's list: ours")
    local seen = {}
    for i = 1, m.nChoices do seen[i] = m.choices[i] .. "=" .. tostring(m.tails[i]) end
    T.check(m.rows and m.goods and #m.goods == 11, "his goods, on rows (" .. table.concat(seen, ", ") .. ")")
    T.eq(m.choices[1]:gsub(" ", ""), "Energypowder", "the first")
    T.eq(m.tails[1], "50", "its price apart")
    T.eq(m.choices[12], "Exit", "the way out")
    T.check(m.leave and V.at("close"), "a key to leave by")
    tap(3)
    T.check(List.Menu.selection() == 2 and #taps == 0, "a touch shows what it is first")
    frame(4)
    tap(3)
    T.check(#taps == 1 and taps[1] == "a", "the next one takes it")
    -- (a finger along the list)
    taps = {}
    local x, y = V.at(4)
    ptr("pressed", x, y)
    frame(2)
    for i = 1, 12 do ptr("moved", x, y - i * 12) frame(1) end
    T.check(m.scroll > 0.5 and m.sel == 3, "it goes along with the finger, the chosen one stays (" .. tostring(m.scroll) .. ")")
    ptr("released", x, y - 144)
    frame(30)
    T.check(#taps == 0 and m.scroll == math.floor(m.scroll), "let go: nothing taken, on a whole row")
    frame(1)
    for _ = 1, 3 do if V.at("down") then tap("down") frame(30) end end
    T.check(V.at(12) ~= nil and V.at("down") == nil, "the arrow takes it to its end")
    tap(12)
    T.check(List.Menu.selection() == 11 and taps[1] == "a", "Exit at once, past the rows the game shows")
    taps = {}
    tap("close")
    T.check(#taps == 1 and taps[1] == "b", "the cross: the game's own B")
    for _, size in ipairs({ vpNow, TALL }) do
      vpNow = size
      frame(30)
      T.check(V.at("close") and V.at(12) or V.at(1), "both ways round")
    end
    List.Menu.close()
    Stack.clear()
    vpNow = VP
  end
  if GAME == "emerald" then
    List.Menu.showItems(4, { "A", "B" }, { maxShowed = 2, count = 2, left = 1, top = 1, height = 4 }, 0, 0, noop)
    frame(3)
    T.check(own.win > 0, "the Battle Frontier's prizes: the game's own list and pictures")
    List.Menu.close()
    Stack.clear()
  end
  -- (no B: no cross)
  Choice.multi({ "SLP", "PSN", "PAR", "BRN", "FRZ", "EXIT" }, 0, noop, { ignoreBPress = true })
  frame(10)
  T.check(m.rows and m.choices[1] == "SLP" and m.choices[6] == "Exit" and V.at("close") == nil, "marks in capitals, words not ; held: no cross")
  Choice.reset()
  -- (a price's thousands as the money beside it ; one the game grouped already as it is)
  Choice.multi({ "50 COINS  ₽1000", "500 COINS  ₽10000", "SODA  ₽1,300", "CANCEL" }, 0, noop)
  frame(10)
  T.eq(tostring(m.tails[1]) .. " " .. tostring(m.tails[2]) .. " " .. tostring(m.tails[3]), "₽1,000 ₽10,000 ₽1,300", "prices grouped")
  Choice.reset()
end
-- (the box itself: A)
taps = {}
say("Tap me")
frame(20)
tap("box")
T.eq(#taps, 1, "a tap on the box: A")
T.check(ptr("pressed", 5, 5) == nil, "elsewhere: the game's")
vpNow = TALL
say("Tall?", { stay = true })
Choice.yesNo(noop)
frame(40)
for _, id in ipairs({ 1, 2, "box" }) do
  local x, y = V.at(id)
  T.check(x and x > 0 and x < 1080 and y > 1400 and y < 2400, "upright: " .. id .. " by the thumb")
end
vpNow = VP
Choice.reset()

-- ------- the small windows
Msg.reset() frame(40)
Money.show(1, 1, 12345)
Coins.show(1, 1, 50)
T.check(frame(3) and own.win == 0 and m.nInfos == 2, "money and Coins: ours")
T.check(m.infos[1].value:find("12,345", 1, true) and m.infos[2].value == "50", "what they say")
Money.update(12000)
frame(1)
T.check(m.infos[1].value:find("12,000", 1, true), "and as it changes")
Money.hide() Coins.hide()
Lift.show("3F")
frame(2)
T.eq(m.infos[1].value, "3F", "a lift's floor")
Lift.hide()
T.check(not frame(20), "all gone")

-- ------- whose words
do
  T.eq(Dg._.flat("SWIMMER♂") .. "|" .. Dg._.flat("NIDORAN♀", " (M)"), "SWIMMER|NIDORAN (F)", "no sign the lettering can't draw")
  local L = Dg._
  local C = req("src.core.game3.constants").of(GAME)
  local looks = 0
  for _ in pairs(L.spriteKeys()) do looks = looks + 1 end
  T.check(looks >= 10, "sprites with a look of their own: " .. looks)
  local by, live, none = {}, 0, {}
  for id = 1, 900 do
    local t = L.trainer(id)
    if t and t.key then
      by[t.key] = (by[t.key] or 0) + 1
    elseif t and t.class ~= "" then none[t.class] = true end
  end
  local rse = GAME ~= "firered" and GAME ~= "leafgreen"
  for _, k in ipairs(rse and { "champion", "rival", "aqua", "magma", "g_rock", "g_fighting", "g_electric", "g_fire", "g_normal", "g_flying", "g_psychic", "g_water",
                               "e_dark", "e_ghost", "e_ice", "e_dragon", "water", "outdoors", "bug" }
                     or { "champion", "rival", "rocket", "g_rock", "g_water", "g_electric", "g_grass", "g_poison", "g_psychic", "g_fire", "g_ground",
                          "e_ice", "e_fighting", "e_ghost", "e_dragon", "bug" }) do
    T.check(by[k], "somebody looks like " .. k)
  end
  local left = {}
  for c in pairs(none) do left[#left + 1] = c end
  table.sort(left)
  if os.getenv("DLG_LIST") then print("plain: " .. table.concat(left, ", ")) end
end
do
  -- a trainer's own script running
  local Sp, Ob, Ctx = req("src.core.game3.scripting.space"), req("src.core.game3.objects"), req("src.core.game3.scripting.ctx")
  local C = req("src.core.game3.constants").of(GAME)
  local leader
  for id = 1, 900 do
    local t = Dg._.trainer(id)
    if t and t.key == "g_rock" then leader = id break end
  end
  local vm0, b0, f0 = Sp.vm, Sp.bundle, Ob.find
  local running = true
  Sp.bundle = { scripts = { brock = { { op = "lock" }, { op = "trainerbattle", trainer = leader } }, clerk = { { op = "lock" } } } }
  Sp.vm = { ctx = { selectedLocalId = 3, pc = { listKey = "brock" }, stack = {} }, adapters = {}, isRunning = function() return running end }
  local eo = { scriptKey = "brock", graphicsId = 5, visible = true, cellX = 0, cellY = 0 }
  Ob.find = function(id) return id == 3 and eo or nil end
  Dg.forget()
  say("I'm the leader.")
  frame(1)
  T.check(m.look and m.look.key == "g_rock" and m.look.live and m.name and #m.name > 3, "a Gym Leader: " .. tostring(m.name))
  Sp.vm.ctx.stack = { { listKey = "std:0" } }
  say("You got a TM!")
  frame(1)
  T.check(m.look and m.name == nil, "what you got: nobody's words")
  Sp.vm.ctx.stack = {}
  eo.scriptKey = "clerk"
  say("Welcome!")
  frame(1)
  T.check(m.look == nil and m.name == nil, "anybody else: the theme's own box")
  eo.graphicsId = C:id("event_objects", GAME:find("r.*d$") and "OBJ_EVENT_GFX_BROCK" or "") or C:id("event_objects", "OBJ_EVENT_GFX_ARCHIE") or C:id("event_objects", "OBJ_EVENT_GFX_BROCK")
  say("Hm.")
  frame(1)
  T.check(m.look ~= nil, "somebody known by their sprite")
  running = false
  say("The end.")
  frame(1)
  T.check(m.look == nil, "no script: nobody")
  eo.scriptKey = "brock"
  local TS = req("src.core.game3.trainer_sight")
  TS._pair = { a = leader, b = 0 }
  say("Two of us!")
  frame(1)
  T.check(m.look and m.look.key == "g_rock", "two at once: the first")
  TS._pair = nil
  Sp.vm, Sp.bundle, Ob.find = vm0, b0, f0
end

-- ------- other languages, and translation mods
do
  local function named(s)
    local L = Dg._.letters(s, nil)
    local n, skip = Dg._.spoken(L)
    return tostring(n) .. "|" .. tostring(n and L[skip + 1] and L[skip + 1].s or nil)
  end
  for _, e in ipairs({
    { "MAMAN : Bonjour!", "MAMAN|B" }, { "ÉVELYNE: Ah!", "ÉVELYNE|A" }, { "MAMAN\194\160: Oui", "MAMAN|O" }, { "LT. SURGE: Hey", "LT. SURGE|H" },
    { "TÊTE D'ŒUF: Oh", "TÊTE D'ŒUF|O" }, { "МИША: Да", "МИША|Д" }, { "ŁUKASZ: Tak", "ŁUKASZ|T" }, { "ヒガナ：ふふ", "ヒガナ|ふ" }, { "ヒガナ:ふふ", "ヒガナ|ふ" },
    { "オダマキ:\nやあ", "オダマキ|や" }, { "민진: 안녕", "민진|안" }, { "POKéMON FAN: Hi", "POKéMON FAN|H" }, { "ARCHIE:\nWe", "ARCHIE|W" },
    { "Écoute: oui", "nil|nil" }, { "ÇA VA? OUI: oui", "nil|nil" }, { "¡OYE, TÚ: ven", "nil|nil" }, { "À côté: ici", "nil|nil" }, { "Да: нет", "nil|nil" },
    { "これは とても: ながい", "nil|nil" }, { "A:B", "nil|nil" }, { "DAS:IST", "nil|nil" }, { " : x", "nil|nil" }, { ":", "nil|nil" },
  }) do T.eq(named(e[1]), e[2], "a name before the words: " .. e[1]) end
  say("MÈRE : Où vas-tu ?\n¡Ñandú! „Größe“ ふしぎ 한국 Привет")
  T.check(frame(2) and own.msg == 0 and m.name == "MÈRE" and line(2) == "¡Ñandú! „Größe“ ふしぎ 한국 Привет", "any letters: ours, whole")
  do
    local has = Dg.has
    Dg.has = function(ch) return ch ~= "馆" end
    say("道馆馆主")
    T.check(not frame(20) and own.msg == 20, "a letter none of our fonts has: the game's box")
    say("道主", { stay = true })
    Choice.multi({ "主", "馆" }, 0, noop, {})
    frame(2)
    T.check(own.win > 0 and own.msg == 0, "among the answers: the game's list")
    Choice.reset()
    Dg.has = has
  end
  say("ひとつめの ぎょう\nふたつめ\fつぎ")
  T.check(frame(2) and line(2) == "ふたつめ" and m.arrow, "kana")

  local S, RT = req("src.core.Strings"), req("src.core.game3.rom_text")
  local tid, info
  for id = 1, 900 do
    local t = Dg._.trainer(id)
    if t and t.key and t.key:sub(1, 2) == "g_" and not t.rival then tid, info = id, req("src.core.game3.scripting.trainers").get(id) break end
  end
  local key = Dg._.trainer(tid).key
  local yes0, no0 = RT.plain("gText_Yes"), RT.plain("gText_No")
  S.load({ strings = { [info.className] = "CHAMPION D'ARÈNE", [info.name] = "PIERRE", [yes0] = "OUI", [no0] = "NON" } })
  Dg.forget()
  local t = Dg._.trainer(tid)
  T.eq(t.class .. " " .. t.who .. " " .. t.key, "CHAMPION D'ARÈNE PIERRE " .. key, "a translation's class and name; the look the same")
  T.eq(Dg._.nameKeys().PIERRE, key, "known by the name the words use")
  local function yn(a, b)
    Choice.reset()
    Choice.multi({ a, b }, 0, noop, {})
    frame(2)
    return m.yesno and own.win == 0
  end
  say("Alors ?", { stay = true })
  T.check(yn("OUI", "NON") and m.choices[1] == "OUI", "Yes / No as a list, translated")
  T.check(yn(yes0, no0), "or left as the cart's")
  T.check(not yn("NON", "OUI") and not yn("A", "B"), "nothing else")
  Choice.reset()
  Choice.yesNo(noop)
  frame(2)
  T.check(m.yesno and m.choices[1] == "OUI" and m.choices[2] == "NON", "the question's own")
  Choice.reset()
  S.load({})
  -- (a class's words put over the cart's)
  local ck = RT.key("gTrainerClassNames", tonumber(info.class))
  RT.overrides[ck] = req("src.core.game3.scripting.text_ir").fromAscii("ARENALEITER")
  Dg.forget()
  T.eq(Dg._.trainer(tid).class, "ARENALEITER", "a class's own words changed by a mod")
  RT.overrides[ck] = nil
  Dg.forget()
  T.eq(Dg._.trainer(tid).class, Dg._.flat(info.className), "and the game's again")
end

-- ------- who's talking and Yes / No by the cart's own numbers, whatever the words are
do
  local who = dofile("mods/woob_os/src/dialogue_who.lua")[GAME]
  local Sp = req("src.core.game3.scripting.space")
  local vm0 = Sp.vm
  local look, at
  for k, list in pairs(who) do if #k > 2 and k ~= "name" and k ~= "none" and not k:find("+", 1, true) then look, at = k, list:match("%x+") break end end
  local function run(rows, i, data0)
    Sp.vm = { ctx = { selectedLocalId = 0, pc = { listKey = "s", index = i }, stack = {}, data = { [0] = data0 } }, adapters = {},
              scripts = { s = rows }, isRunning = function() return true end }
  end
  run({ { op = "message", ptr = "g3:08" .. at }, { op = "waitmessage" } }, 3)
  say("Jemand: Hallo, du!")
  frame(1)
  T.check(m.look and m.look.key == look and m.name == "Jemand" and line(1) == "Hallo, du!", "the cart's message by its address: " .. look .. ", its name in small letters")
  run({ { op = "message", ptr = 0 } }, 2, "g3:08" .. at)
  say("ohne Namen")
  frame(1)
  T.check(m.look and m.look.key == look and m.name == nil, "through a shared script; the name left out of a translation")
  -- named once, then an item's message, then more of the same person's with no name: still theirs, till the script ends
  local on, sys = "g3:08" .. who.on:match("%x+"), "g3:08ffffff"
  local function speak(ptr, words) run({ { op = "message", ptr = ptr } }, 2) say(words) frame(1) end
  speak("g3:08" .. at, "Jemand: Hallo, du!")
  speak(sys, "WOOB erhielt etwas.")
  T.check(m.name == nil and m.look == nil, "an item's message: nobody's")
  speak(on, "Und noch etwas.")
  T.check(m.name == "Jemand" and m.look and m.look.key == look and line(1) == "Und noch etwas.", "no name in the words: whoever was named last, their look too")
  speak("g3:08" .. who.name:match("%x+"), "Anders: Ich auch.")
  T.check(m.name == "Anders" and m.look == nil, "somebody else named: theirs, without the first one's look")
  speak(on, "Gut so.")
  T.check(m.name == "Anders" and m.look == nil, "and theirs what follows")
  Sp.vm.isRunning = function() return false end
  frame(1)
  speak(on, "Ganz allein.")
  T.check(m.name == nil, "another script: nobody named yet")
  speak("g3:08" .. at, "Jemand: Hallo, du!")
  Dg.forget()
  speak(on, "Ganz allein.")
  T.check(m.name == nil, "another save: forgotten")
  for k, list in pairs(who) do
    local a, b = k:match("^(.-)%+(.+)$")
    if a then
      run({ { op = "message", ptr = "g3:08" .. list:match("%x+") } }, 2)
      say("Eins: Danke.\fZwei: Bitte.")
      frame(1)
      local one = m.name == "Eins" and m.look and m.look.key
      Msg._page = 2
      frame(1)
      T.check(one == a and m.name == "Zwei" and m.look and m.look.key == b, "two people in one message, a page each: " .. k)
    end
  end
  run({ { op = "message", ptr = "g3:08" .. who.none:match("%x+") } }, 2)
  say("SAC : 3 objets")
  frame(1)
  T.check(m.name == nil and line(1) == "SAC : 3 objets", "a word and a colon that's nobody's name")
  run({ { op = "message", ptr = "g3:08ffffff" } }, 2)
  say("Jemand: Hallo")
  frame(1)
  T.check(m.look == nil and m.name == nil, "a message that isn't the cart's: told by its letters")
  local yes = ({ firered = 0, leafgreen = 0, emerald = 94 })[GAME]
  if yes then
    say("Hm?", { stay = true })
    run({ { op = "multichoice", 20, 8, yes, 0 } }, 2)
    Choice.multi({ "Aye", "Nay" }, 0, noop, {})
    frame(2)
    T.check(m.yesno, "Yes / No by the list's number")
    run({ { op = "multichoice", 20, 8, yes + 1, 0 } }, 2)
    Choice.reset() frame(1)
    Choice.multi({ "Aye", "Nay" }, 0, noop, {})
    frame(2)
    T.check(not m.yesno, "another list isn't")
    Choice.reset()
  end
  Sp.vm = vm0
end

-- ------- garbage
say("A quiet line of words\nand another one here.")
frame(400)
local least = 1e9
for _ = 1, 6 do
  collectgarbage() collectgarbage("stop")
  local k = collectgarbage("count")
  for _ = 1, 60 do clock = clock + 1 / 60 Dg.frame(G, VP, nil) Pass.drawUi() end
  least = math.min(least, (collectgarbage("count") - k) / 60)
  collectgarbage("restart")
end
T.check(least < 0.6, ("little garbage: %.2f KB a frame"):format(least))

-- ------- a failure of ours: the game's box, for good, and nothing thrown
say("Still here")
T.check(frame(2), "up")
local vd = V.draw
V.draw = function() error("broken") end
T.check(frame(1) == false, "ours failed")
V.draw = vd
T.check(frame(4) == false and own.msg == 4, "the game's box from the next frame on")
T.check(Dg.state().failed and pcall(Pass.drawUi), "nothing thrown")
T.check(ptr("pressed", 480, 560) == nil, "touches the game's")

T.finish("woob_os dialogue boxes (" .. GAME .. ")")
