-- Standalone: luajit mods/woob_os/tests/menus_test.lua [game] (from the gen1recomp root; needs that cart
-- imported, Emerald by default).
--
-- The modern menus (src/menus.lua, src/apps/menus.lua over src/apps/summary_ctl.lua and the Boxes'
-- summary view), phase 1: the game's Summary. Its openMenu wrapped once; the party menu's SUMMARY opens
-- ours full screen (Up / Down the party, B back: the cursor and onClose(index) as the game's); a battle's
-- way in (SummaryMenu.isOpen / handleInput, the input once a frame even when the field's layer has it
-- too); choosing a move to forget (the new move below; A forgets one: onClose, then onSelectMove(slot0);
-- the new move or B: nil; an HM refused unless forgetMove); closed from outside (SummaryMenu.close: as B);
-- the game's own for its other callers (the PC's boxes, trades) and with the option off; next to no
-- garbage; the text at 130%.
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
local Sh, Tm, K = X._test.shell, X._test.townmap, X._test.kit
local Mn = X._test.menus
local Stack = require("src.ui.game3.stack")
local SM = require("src.ui.game3.summary_menu")
T.check(Mn ~= nil and SM.__woobOs ~= nil and SM.__woobOs.impl ~= nil, "the summary's takeover is made and wrapped")
local wrapped = SM.openMenu
run.loader.events:emit("game.ready", {})
T.check(SM.openMenu == wrapped, "wrapped once, whatever the game.ready count")

local function input(press)
  local p = {}
  for _, k in ipairs(press or {}) do p[k] = true end
  return { wasPressed = function(_, k) return p[k] == true end, isDown = function() return false end }
end
local VP = { width = 480, height = 320 }
local NONE = input()
-- a frame as the game runs one: the field's layer gets the input, then the HUD's draw (Sh.frame)
local function frame(n, press, battle)
  for i = 1, n or 1 do
    clock = clock + 1 / 60
    local inp = i == 1 and press and input({ press }) or NONE
    if battle then SM.handleInput(inp) else Sh.mapLayer.handleInput(inp) end
    Sh.frame(nil, VP)
  end
end
local function garbageOf(n)
  local best = math.huge
  for _ = 1, 4 do
    collectgarbage("collect")
    collectgarbage("stop")
    local kb = collectgarbage("count")
    for _ = 1, n do
      clock = clock + 1 / 60
      Tm.draw(G, VP)
    end
    best = math.min(best, (collectgarbage("count") - kb) / n)
    collectgarbage("restart")
  end
  return best
end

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
Party.giveMon(s, P.speciesFromNational(129), 5)
T.eq(#s.party, 3, "a team of three")

-- ------- the party menu's SUMMARY: ours, full screen
local closedAt, closedN = nil, 0
SM.openMenu(s.party, 2, { session = s, onClose = function(i) closedN, closedAt = closedN + 1, i end })
T.check(Tm.isOpen() and Tm.state().ctx.app == "menus" and Stack.has(Sh.MAP_ID), "the party's Summary: ours, full screen")
T.check(SM.isOpen() == true, "the game asks: it's open")
local W = Tm.state().win
local S = W.state.sum
T.check(S and S.i == 2 and S.rec and S.rec.mon == s.party[2], "on the one chosen (the second)")
T.check(S.party == true, "its moves may be reordered (the party's own, not in battle)")
frame(3)
T.check(not Tm.state().winFailed, "it draws")
frame(1, "down")
T.eq(S.i, 3, "Down: the next one")
frame(1, "down")
T.eq(S.i, 1, "round to the first")
frame(1, "r")
T.eq(S.tab, 2, "R: the next tab")
-- (a finger sideways: another Pokémon, the page with it and in from its side; a short one springs back; up and
-- down stays a scroll; the arrows and Down as before)
do
  local function drag(dx, dy)
    local x, y = K.X(60), K.Y(60)
    Tm.pointer({ id = 7, phase = "pressed", x = x, y = y })
    Tm.pointer({ id = 7, phase = "moved", x = x + dx * K.sc / 2, y = y + dy * K.sc / 2 })
    Tm.pointer({ id = 7, phase = "moved", x = x + dx * K.sc, y = y + dy * K.sc })
    local held = S.dragX
    frame(1)
    Tm.pointer({ id = 7, phase = "released", x = x + dx * K.sc, y = y + dy * K.sc })
    return held
  end
  local held = drag(-40, 3)
  T.check(held and math.abs(held + 40) < 0.01, "a finger sideways: the page goes with it")
  T.check(S.i == 2 and S.tab == 2 and S.dragX == nil and S.slideFrom > 0, "swiped left: the next, in from the right, the same tab")
  frame(2)
  drag(40, -3)
  T.check(S.i == 1 and S.slideFrom < 0, "swiped right: the one before")
  drag(40, 0)
  T.eq(S.i, 3, "round past the first")
  drag(-40, 0)
  T.eq(S.i, 1, "and back")
  drag(-14, 0)
  T.eq(S.i, 1, "a short one: the same one")
  T.eq(drag(-30, 34), nil, "more down than sideways: no swipe")
  T.eq(S.i, 1, "and nobody turned")
  Tm.pointer({ id = 7, phase = "pressed", x = K.X(60), y = K.Y(60) })
  Tm.pointer({ id = 7, phase = "moved", x = K.X(20), y = K.Y(60) })
  Tm.pointer({ id = 7, phase = "cancelled", x = K.X(20), y = K.Y(60) })
  T.check(S.i == 1 and S.dragX == nil, "a finger taken away: back where it was")
  local slides = 0
  local slide0, end0 = K.slide, K.slideEnd
  K.slide = function(...) slides = slides + 1 return slide0(...) end
  K.slideEnd = function(...) slides = slides - 1 return end0(...) end
  S.slideFrom, S.slideAt = 48, love.timer.getTime() + 1000
  frame(1)
  K.slide, K.slideEnd = slide0, end0
  S.slideAt = nil
  T.check(slides == 0 and not Tm.state().winFailed, "drawn while it slides, every slide ended")
end
local kb = garbageOf(60)
T.check(kb < 0.5, ("the summary: next to no garbage (%.3f KB a frame)"):format(kb))
K.setTextScale(1.3)
T.check(pcall(frame, 20), "the text at 130%")
K.setTextScale(1)
frame(1, "b")
T.check(not Tm.isOpen() and not Stack.has(Sh.MAP_ID), "B: closed")
T.check(closedN == 1 and closedAt == 1 and SM._cursor == 1 and not SM.isOpen(),
        "the game's onClose once, with the cursor (as the game's own: " .. tostring(closedAt) .. ")")

-- ------- in a battle: the game asks SummaryMenu.isOpen() and hands it the input itself
closedN = 0
SM.openMenu(s.party, 1, { session = s, onClose = function() closedN = closedN + 1 end })
S = Tm.state().win.state.sum
frame(2, nil, true)
frame(1, "down", true)
T.eq(S.i, 2, "the battle's input reaches ours")
-- (both ways in one frame: the field's layer and the battle's call; only the first counts)
clock = clock + 1 / 60
Sh.mapLayer.handleInput(input({ "down" }))
SM.handleInput(input({ "down" }))
Sh.frame(nil, VP)
T.eq(S.i, 3, "the input once a frame, however it comes")
frame(1, "b", true)
T.check(not Tm.isOpen() and closedN == 1, "B: closed, onClose once")

-- ------- choosing a move to forget
local mon = s.party[1]
local learnId = 89
local order = {}
local function forget(opts)
  order = {}
  opts.mode, opts.moveToLearn = "select_move", learnId
  opts.onClose = function() order[#order + 1] = "close" end
  opts.onSelectMove = function(slot) order[#order + 1] = slot == nil and "none" or slot end
  SM.openMenu({ mon }, 1, opts)
  -- (a frame with nothing pressed: the A that opened it, let go)
  if Tm.isOpen() then frame(1) end
  return Tm.isOpen() and Tm.state().win.state.sum
end
S = forget({})
T.check(S and S.learn and S.learn.id == learnId and S.tab == 3 and S.move == 1 and S.party == false,
        "choosing a move to forget: the moves, the new one below, none reordered")
frame(2)
local nMoves = #S.rec.moves
frame(1, "down")
T.eq(S.move, 2, "Down: the next move")
frame(1, "up")
frame(1, "a")
T.check(not Tm.isOpen() and order[1] == "close" and order[2] == 0,
        "A: the first forgotten -- onClose, then onSelectMove(0) (" .. table.concat(order, " ") .. ")")
S = forget({})
for _ = 1, nMoves do frame(1, "down") end
T.eq(S.move, nMoves + 1, "down to the new move")
frame(1, "a")
T.check(not Tm.isOpen() and order[1] == "close" and order[2] == "none", "on the new move: none forgotten")
S = forget({})
frame(1, "b")
T.check(order[2] == "none", "B: none forgotten")
-- (an HM: refused, unless the caller lets one go -- the Move Deleter)
local keep = mon.moves[1]
mon.moves[1] = type(keep) == "table" and { id = 15, pp = 30, ppUps = 0 } or 15
pcall(require("src.core.game3.pokemon").isHmMove, 15)
S = forget({})
frame(1, "a")
T.check(Tm.isOpen() and S.hm == true and #order == 0, "an HM: refused, still open")
frame(1, "b")
S = forget({ forgetMove = true })
frame(1, "a")
T.check(not Tm.isOpen() and order[2] == 0, "the Move Deleter's: an HM may go")
mon.moves[1] = keep

-- ------- closed from outside (a battle's end): as B, nothing chosen
order = {}
S = forget({})
SM.close()
T.check(not Tm.isOpen() and order[1] == "close" and order[2] == "none", "SummaryMenu.close(): ours closes as B")

-- ------- the game's own for its other callers (Ruby / Sapphire's own summary has no art headless: there,
-- only that ours declines)
local RS = GAME == "ruby" or GAME == "sapphire"
T.check(Mn.openSummary(s.party, 1, { session = s, context = "box" }) == false, "the PC's boxes: not ours")
T.check(Mn.openSummary(s.party, 1, { session = s, mode = "trade", enemyParty = true }) == false, "a trade's: not ours")
T.check(Mn.openSummary(s.party, 1, { session = s, context = "factory" }) == false, "the Battle Factory's: not ours")
T.check(Mn.openSummary(s.party, 1, { session = s, context = "party", onClose = noop }) == false,
        "Ruby / Sapphire's Day Care (its own context): not ours")
if not RS then
  local box = false
  SM.openMenu(s.party, 1, { session = s, context = "box", onClose = function() box = true end })
  T.check(not Tm.isOpen() and SM.isOpen(), "the PC's boxes: the game's own Summary")
  SM.close()
  T.check(box and not SM.isOpen(), "and it closes as the game's")
end
-- (each category's own switch under Modern Menus, Battle Menus for one in a battle, the Pokédex too; Modern
-- Menus off: every one)
do
  local L = run.loader
  L.modOptions = L.modOptions or {}
  local keep = L.modOptions.woob_os
  local o = {}
  L.modOptions.woob_os = o
  T.check(Mn.allowed("bag", false) and Mn.allowed("party", true) and Mn.allowed("summary", false)
          and X._test.env.dexOption(), "all on by default")
  o.menuSummary = false
  T.check(not Mn.allowed("summary", false) and Mn.allowed("bag", false) and Mn.allowed("party", false),
          "Summary off: the summary alone")
  T.eq(Mn.openSummary(s.party, 1, { session = s }), false, "and it isn't ours")
  o.menuSummary = nil
  o.menuBag = false
  T.check(not Mn.allowed("bag", false) and not Mn.allowed("bag", true) and Mn.allowed("party", true), "Bag off: the Bag, in battle too")
  o.menuBag = nil
  o.menuParty = false
  T.check(not Mn.allowed("party", false) and Mn.allowed("bag", false), "Pokémon Menu off: the party alone")
  o.menuParty = nil
  o.menuBattle = false
  T.check(Mn.allowed("bag", false) and not Mn.allowed("bag", true) and not Mn.allowed("party", true)
          and not Mn.allowed("summary", true) and Mn.allowed("summary", false), "Battle Menus off: the game's in a battle only")
  o.menuBattle = nil
  o.pokedex = false
  T.check(not X._test.env.dexOption() and Mn.allowed("bag", false), "Pokédex off: the Pokédex alone")
  o.pokedex = nil
  o.modernMenus = false
  T.check(not Mn.allowed("bag", false) and not Mn.allowed("party", false) and not Mn.allowed("summary", false)
          and not X._test.env.dexOption(), "Modern Menus off: every one, the Pokédex too")
  o.modernMenus, o.modernUi = nil, false
  T.check(not Mn.allowed("bag", false) and not X._test.env.dexOption(), "Modern UI off: Modern Menus' too")
  o.modernUi = nil
  L.modOptions.woob_os = keep
  -- (the options page: each one shown only with Modern Menus on)
  local rows = dofile("mods/woob_os/options.lua")
  local under = {}
  for _, r in ipairs(rows) do
    if r.visible_if and r.visible_if.key == "modernMenus" and r.visible_if.equals == true then under[#under + 1] = r.key end
  end
  T.eq(table.concat(under, " "), "pokedex menuBag menuParty menuSummary menuTrainerCard menuBattle gearMenus menuEvolution menuCatch menuOptions menuMods",
       "under Modern Menus: " .. table.concat(under, " "))
  for _, r in ipairs(rows) do
    local n = #r.label:gsub("[\128-\191]", "")
    T.check(n <= 14 or r.key == "gearMenus", "label fits: " .. r.label)
    -- (a row under another starts "- ", the rest don't)
    T.check((r.visible_if ~= nil) == (r.label:sub(1, 2) == "- "), "a sub-option marked as one: " .. r.label)
  end
end
Mn.on = false
T.check(Mn.openSummary(s.party, 1, { session = s }) == false, "the option off: not ours")
if not RS then
  SM.openMenu(s.party, 1, { session = s })
  T.check(not Tm.isOpen() and SM.isOpen(), "the option off: the game's own")
  SM.close()
end
Mn.on = nil

-- =================== phase 2: the party menu
local PM = require("src.ui.game3.party_menu")
T.check(PM.__woobOs ~= nil and PM.__woobOs.impl ~= nil, "the party menu's takeover is made and wrapped")
local wrappedShow = PM.show
run.loader.events:emit("game.ready", {})
T.check(PM.show == wrappedShow, "the party menu wrapped once")
local I = require("src.core.game3.items_data")
local POTION, RARE_CANDY, TM28, ORAN = 13, 68, 316, 139
-- (Ruby / Sapphire headless have no fonts of their own to lay the game's text boxes out with: its words
-- stand in as their keys)
if RS then
  local RomText = require("src.core.game3.rom_text")
  RomText.box = function(key, ctx) return tostring(key) end
end
-- (a frame for the party: the field's layer, or a battle handing the party menu its input)
local function pframe(n, press, battle)
  for i = 1, n or 1 do
    clock = clock + 1 / 60
    local inp = i == 1 and press and input({ press }) or NONE
    if battle then PM.handleInput(inp) else Sh.mapLayer.handleInput(inp) end
    Sh.frame(nil, VP)
  end
end
local function party() return Tm.isOpen() and Tm.state().win.state.party or nil end
local function open(opts, list)
  PM.show(list or s.party, nil, opts)
  if Tm.isOpen() then pframe(1) end
  return party()
end
-- (every page of what the game says, and its questions, answered A until it's done or `limit`)
local function through(limit, battle)
  for _ = 1, limit or 30 do
    local P = party()
    if not P or not (P.prompt or P.anim) then return end
    pframe(1, "a", battle)
  end
end
local function rowsOf(P)
  local out = {}
  for k, r in ipairs(P.menu and P.menu.rows or {}) do out[k] = r.act end
  return table.concat(out, " ")
end
local function rowAt(P, act)
  for k, r in ipairs(P.menu and P.menu.rows or {}) do if r.act == act then return k end end
end
local function pickRow(P, act, battle)
  local k = rowAt(P, act)
  if not k then return false end
  while P.menu.sel ~= k do pframe(1, "down", battle) end
  pframe(1, "a", battle)
  return true
end

-- ------- the START menu's: ours, full screen
local closes = 0
local P = open({ session = s, onClose = function() closes = closes + 1 end })
T.check(P ~= nil and Tm.state().ctx.app == "menus" and Stack.has(Sh.MAP_ID), "START's party menu: ours, full screen")
T.check(PM.isOpen() == true and PM._party == s.party, "the game asks: it's open, with its party")
T.eq(P.n, 3, "three cards")
pframe(3)
T.check(not Tm.state().winFailed, "it draws")
pframe(1, "down")
T.eq(P.cur, 2, "Down: the next card")
T.eq(PM.cursor, 1, "(the game's cursor follows once it closes)")
pframe(1, "a")
T.check(P.view == "menu" and rowsOf(P):find("^SUMMARY") and rowAt(P, "SWITCH") and rowAt(P, "ITEM") and rowAt(P, "CANCEL"),
        "A: its menu (" .. rowsOf(P) .. ")")
pickRow(P, "SUMMARY")
T.check(P.view == "summary" and P.sum and P.sum.i == 2 and P.sum.party == true, "SUMMARY: the summary inside, on the second")
pframe(1, "down")
T.eq(P.sum.i, 3, "the summary's Down: the next Pokémon")
pframe(1, "b")
T.check(P.view == "pick" and P.cur == 3 and Tm.isOpen(), "B: back on the cards, on the one it ended on")
-- (another mod's rows through ui.party.submenu -- QoL mods' RENAME / RELEARN, a field move the Pokémon doesn't
-- know: its onSelect called (mon, game) as the game's menu calls it, the card read again after)
do
  local Runtime = require("src.mods.Runtime")
  local realCall, realWants = Runtime.call, Runtime.wantsHook
  local got
  Runtime.wantsHook = function(name, ...) return name == "ui.party.submenu" or realWants(name, ...) end
  Runtime.call = function(name, vanilla, ...)
    if name ~= "ui.party.submenu" then return realCall(name, vanilla, ...) end
    local _, items = ...
    local out = {}
    for k, r in ipairs(items) do out[k] = r end
    out[#out + 1] = { label = "RENAME", onSelect = function(m, g)
      got = { m, g }
      if type(m) == "table" then m.nickname = "ZIPPY" end
    end }
    out[#out + 1] = { label = "CUT", move = "CUT" }
    return out
  end
  local keepName = s.party[3].nickname
  pframe(1, "a")
  local hook = rowAt(P, "HOOK") and P.menu.rows[rowAt(P, "HOOK")]
  T.check(hook ~= nil and hook.text == "Rename", "another mod's row: kept, its capitals written as ours ("
          .. tostring(hook and hook.text) .. "; " .. rowsOf(P) .. ")")
  T.check(rowAt(P, "CUT") ~= nil and P.menu.rows[rowAt(P, "CUT")].fm, "another mod's field move: kept")
  pickRow(P, "HOOK")
  Runtime.call, Runtime.wantsHook = realCall, realWants
  pframe(2)
  T.check(got ~= nil and got[1] == s.party[3], "its onSelect: (mon, game), as the game's menu calls it")
  T.check(P.cards[3] and tostring(P.cards[3].name):find("ZIPPY", 1, true) ~= nil, "the card read again after it ran ("
          .. tostring(P.cards[3] and P.cards[3].name) .. ")")
  s.party[3].nickname = keepName
  P.hookRan = true
  pframe(1)
  T.check(P.view == "pick" and P.cur == 3, "back on the cards")
end
-- (switching places)
local first, third = s.party[1], s.party[3]
-- (what each step asks the menus' own sounds for: src/sfx.lua)
local asked = {}
local Sfx = X._test.env.sfx
local play0 = Sfx.play
Sfx.play = function(name, alt) asked[#asked + 1] = name return play0(name, alt) end
pframe(1, "a")
pickRow(P, "SWITCH")
T.check(P.view == "switch" and P.from == 3, "SWITCH: pick where to")
pframe(1, "up")
pframe(1, "up")
pframe(1, "a")
T.check(s.party[1] == third and s.party[3] == first and P.view == "pick", "the two traded places")
Sfx.play = play0
do
  local list = table.concat(asked, " ")
  T.check(list:find("^ui%.click") and list:find("ui.pick ui.move ui.move ui.swap", 1, true) and not list:find("SE_"),
    "its sounds: the menu's click, picked up, two steps, the trade (" .. list .. ")")
end
-- (and they're seen to: the old pictures shrink away, the new ones pop in past their size and settle)
do
  local env = X._test.env
  local pic0, icon0 = env.monPic, env.monIconOf
  local seen = {}
  -- (the third place is a row, its picture an icon; the lead's, a full one, left out)
  env.monPic = function() end
  env.monIconOf = function(mon, _, _, size) seen[#seen + 1] = { mon = mon, size = size } end
  local sw = P.swap
  T.check(sw ~= nil and sw.a == 3 and sw.b == 1 and sw.oldA.mon == third and sw.oldB.mon == first, "the trade is being played")
  -- (what's drawn of `mon` at `t` seconds into it: its size, 0 when it isn't there)
  local function at(t, mon)
    if sw then sw.at, sw.landed = clock - t, true end
    P.swap = sw
    for i = #seen, 1, -1 do seen[i] = nil end
    Sh.frame(nil, VP)
    for _, e in ipairs(seen) do if e.mon == mon then return e.size, #seen end end
    return 0, #seen
  end
  local T_ = sw and sw.T or { OUT = 0.15, GROW = 0.34, EACH = 0.05, ALL = 0.54 }
  -- (the third place, the first of the two to go: the old one there, then the old lead come to it)
  local full = at(0, third)
  local going = at(T_.OUT * 0.8, third)
  T.check(full > 0 and going > 0 and going < full * 0.7, "the old one shrinks where it was (" .. full .. " -> " .. going .. ")")
  local out = at(T_.OUT * 0.999, third) + at(T_.OUT + 0.001, first)
  T.check(out < full * 0.2, "gone before the new one grows (" .. out .. ")")
  local peak = 0
  for k = 1, 20 do peak = math.max(peak, (at(T_.OUT + T_.GROW * k / 20, first))) end
  local rest = at(T_.ALL - 0.0001, first)
  T.check(rest > 0 and peak > rest * 1.04, "the new one pops past its size, then settles (" .. peak .. " / " .. rest .. ")")
  local K = X._test.kit
  T.eq(K.getFade(), 1, "nothing left faded")
  if sw then sw.at = clock - T_.ALL end
  Sh.frame(nil, VP)
  T.check(P.swap == nil, "and it's over")
  -- (SWITCH on itself: nothing to play)
  env.monPic, env.monIconOf = pic0, icon0
  pframe(1, "a")
  pickRow(P, "SWITCH")
  pframe(1, "a")
  T.check(P.view == "pick" and P.swap == nil, "switched with itself: no trade played")
end
-- (the chosen card's border glides to the next card and takes its size)
do
  local K = X._test.kit
  local ring0, rings = K.ring, {}
  K.ring = function(b, rad, c, a, w)
    if c == K.UI.accent or (c and c[1] == 10 and c[2] == 132 and c[3] == 255) then
      rings[#rings + 1] = { b[1], b[2], b[3], b[4] }
    end
    return ring0(b, rad, c, a, w)
  end
  local function border(dt)
    clock = clock + dt
    for i = #rings, 1, -1 do rings[i] = nil end
    Sh.frame(nil, VP)
    return rings[#rings]
  end
  P.cur = 1
  for _ = 1, 40 do border(0.05) end
  local lead = border(0.05)
  P.cur = 2
  local mid = border(0.03)
  for _ = 1, 40 do border(0.05) end
  local row = border(0.05)
  T.check(lead and mid and row and lead[4] > row[4] * 2, "the lead's border is the big card's, a row's a row's")
  if lead and mid and row then
    T.check(mid[1] > lead[1] and mid[1] < row[1] and mid[4] < lead[4] and mid[4] > row[4],
      "between them it's on its way, its size too (" .. table.concat({ lead[1], mid[1], row[1] }, " ") .. ")")
  end
  K.ring = ring0
  P.cur = 1
end
-- (haptics: a controller's motors for what matters, nothing for the rest)
do
  local env = X._test.env
  local Hp, Hk = env.haptics, env.hintKeys
  local love_ = rawget(_G, "love")
  local js0 = love_.joystick
  local pulses = {}
  local padJ = { isVibrationSupported = function() return true end,
                 setVibration = function(_, l, h, d) pulses[#pulses + 1] = { l, h, d } return true end,
                 isGamepadDown = function() return false end }
  love_.joystick = { getJoystickCount = function() return 1 end, getJoysticks = function() return { padJ } end }
  local n
  local function felt(f, wait)
    clock = clock + (wait or 1)
    n = #pulses
    f()
    return #pulses - n
  end
  Hk.set("pad")
  -- (the module keeps the env's clock it was given: a fresh one over the test's)
  local H2 = assert(loadfile((X._test.root or "mods/woob_os") .. "/src/haptics.lua"))()(function() return nil end, {
    gen = 3, now = function() return clock end, device = function() return (Hk.now()) end, game = function() return nil end })
  T.eq(felt(function() H2.play("tick") end), 1, "the next card: felt")
  T.eq(felt(function() H2.play("tick") end, 0.07), 0, "running along: only the first")
  T.eq(felt(function() H2.play("tick") end, 0.07), 0, "still held: still nothing")
  T.eq(felt(function() H2.play("land") end, 0.02), 1, "something put down: felt whatever came before")
  T.eq(felt(function() H2.sound("SE_SELECT") end), 0, "the cursor's own sound: nothing")
  T.eq(felt(function() H2.sound("SE_FAILURE") clock = clock + 0.12 H2.step() H2.step() end), 2, "can't: two short ones")
  for kind, k in pairs(H2.KINDS) do
    T.check(k.low <= 0.5 and k.high <= 0.5 and k.pad <= 0.2, kind .. ": light")
  end
  Hk.set("keys")
  T.eq(felt(function() H2.play("land") end), 0, "on a keyboard: nothing")
  -- (through the window: the party's next card, and the option off)
  clock = clock + 1
  Hk.set("pad")
  local play0, kinds = Hp.play, {}
  Hp.play = function(kind) kinds[#kinds + 1] = kind return play0(kind) end
  pframe(1, "down")
  T.eq(table.concat(kinds, " "), "tick", "the party's next card: a tick")
  pframe(1, "a")
  T.eq(table.concat(kinds, " "), "tick select", "its menu: a select")
  pframe(1, "b")
  pframe(1, "up")
  Hp.play = play0
  local opts0 = run.loader.modOptions.woob_os
  run.loader.modOptions.woob_os = { haptics = false }
  n = #pulses
  Hp.play("big")
  T.eq(#pulses - n, 0, "Haptics off: nothing")
  run.loader.modOptions.woob_os = opts0
  love_.joystick = js0
  Hk.set(nil)
end
-- (an item held: TAKE puts it in the Bag, the game's words)
s.party[1].item, s.party[1].heldItem = ORAN, ORAN
P.cur = 1
pframe(1, "a")
T.check(rowAt(P, "ITEM") ~= nil, "ITEM on the menu")
pickRow(P, "ITEM")
T.check(P.menu and P.menu.kind == "ITEM" and rowAt(P, "GIVE") and rowAt(P, "TAKE"), "ITEM: give / take (" .. rowsOf(P) .. ")")
local bagBefore = Bag.count and Bag.count(s.bag, ORAN) or 0
pickRow(P, "TAKE")
T.check(P.prompt and P.prompt.kind == "msg" and (tonumber(s.party[1].item) or 0) == 0, "TAKE: taken, the game's words")
through()
T.check(P.view == "pick" and not P.prompt, "back on the cards")
T.check(not Bag.count or Bag.count(s.bag, ORAN) == bagBefore + 1, "the Berry in the Bag")
-- (a field move it knows: on its menu by the move's name; chosen, the game's checks answer. Ruby /
-- Sapphire's list is their menu pack's, which isn't there headless)
local cutter = RS and { moves = {} } or s.party[1]
if not RS then
  local keepMove = cutter.moves[4]
cutter.moves[4] = type(cutter.moves[1]) == "table" and { id = 15, pp = 30, ppUps = 0 } or 15
P.cur = 1
pframe(1, "a")
local cutRow = rowAt(P, "CUT")
T.check(cutRow ~= nil and P.menu.rows[cutRow].fm == true and P.menu.rows[cutRow].text ~= "CUT" or cutRow ~= nil,
        "a field move on its menu (" .. rowsOf(P) .. ")")
if cutRow then
  T.check(pcall(pickRow, P, "CUT"), "chosen: no error")
  through()
end
T.check(Tm.isOpen() and party().view == "pick", "nothing to cut here: back on the cards")
cutter.moves[4] = keepMove
end
-- (B on the item menu: back to the Pokémon's)
pframe(1, "a")
pickRow(P, "ITEM")
pframe(1, "b")
T.check(P.menu and P.menu.kind == "main", "B on ITEM's menu: the Pokémon's again")
pframe(1, "b")
T.check(P.view == "pick", "B: the cards")
local pkb = garbageOf(60)
T.check(pkb < 0.5, ("the party: next to no garbage (%.3f KB a frame)"):format(pkb))
K.setTextScale(1.3)
T.check(pcall(pframe, 20), "the party's text at 130%")
VP.width, VP.height = 320, 480
T.check(pcall(pframe, 10) and P.narrow == true, "a narrow screen: one column")
VP.width, VP.height = 480, 320
K.setTextScale(1)
pframe(1, "b")
T.check(not Tm.isOpen() and not PM.isOpen() and closes == 1, "B: closed, onClose once")

-- ------- the G-Max Factor (WoobleDex's, while Galar Rising is on): its mark under the picture, wide and narrow
do
  local env, gm = X._test.env, s.party[2]
  local galar0, dyn0, mark0 = env.bx.galar, env.bx.dynamax, env.gmaxMark
  env.bx.galar = function() return true end
  env.bx.dynamax = function() return { canGigantamax = function(mon) return mon == gm end } end
  local drew = 0
  env.gmaxMark = function(...) drew = drew + 1 return mark0(...) end
  local Pg = open({ session = s, onClose = function() end })
  T.check(Pg and not Pg.cards[1].gmax and Pg.cards[2].gmax == true, "the G-Max Factor: on its own card alone")
  pframe(2)
  T.check(drew > 0 and not Tm.state().winFailed, "its mark drawn under its icon")
  VP.width, VP.height = 320, 480
  drew = 0
  pframe(2)
  T.check(drew > 0 and Pg.narrow == true, "narrow: its mark drawn too")
  VP.width, VP.height = 480, 320
  pframe(1, "b")
  T.check(not Tm.isOpen(), "closed")
  env.bx.galar, env.bx.dynamax, env.gmaxMark = galar0, dyn0, mark0
  T.check(not env.party.card(gm).gmax, "without Galar Rising: no mark")
end

-- ------- a hidden ability (WoobleDex's Ability Patch, Battle Bond): Hidden by it on the lead's card and the summary
do
  local env, hm = X._test.env, s.party[1]
  local h0 = env.bx.hiddenAbility
  env.bx.hiddenAbility = function(mon) return mon == hm end
  env.bx.forget(hm)
  T.check(env.party.card(hm).abilityHidden == true and not env.party.card(s.party[2]).abilityHidden,
          "a hidden ability: marked on its own card alone")
  local Pg = open({ session = s, onClose = function() end })
  T.check(Pg and Pg.cards[1].abilityHidden == true, "the party: the lead's card marked")
  pframe(2)
  T.check(not Tm.state().winFailed, "drawn")
  pframe(1, "b")
  T.check(not Tm.isOpen(), "closed")
  local rec = env.bx.summary(s, hm, X._test.i18n)
  T.check(rec.abilityHidden == true and not env.bx.summary(s, s.party[2], X._test.i18n).abilityHidden,
          "the summary: its ability marked, the others' not")
  SM.openMenu(s.party, 1, { session = s, onClose = function() end })
  frame(3)
  T.check(Tm.isOpen() and Tm.state().win.state.sum.rec.abilityHidden == true and not Tm.state().winFailed,
          "the summary drawn with it")
  frame(1, "b")
  T.check(not Tm.isOpen(), "closed")
  env.bx.hiddenAbility = h0
  env.bx.forget(hm)
  T.check(not env.party.card(hm).abilityHidden, "without WoobleDex's: no mark")
end

-- ------- a battle's switch: the battle hands it input; the game's validate; onClose, then onSelect
local order, why = {}, nil
local function battleOpts(mode)
  order = {}
  return { mode = mode or "battle_switch", session = s, battle = true, activeSlot = 1,
           validate = function(slot) order[#order + 1] = "validate:" .. tostring(slot) return why end,
           onSelect = function(slot, mon) order[#order + 1] = "select:" .. tostring(slot) end,
           onClose = function() order[#order + 1] = "close" end }
end
P = open(battleOpts())
T.check(P and P.c.battle and P.cards[1].active, "a battle's switch: ours; the one in battle marked")
pframe(1, "down", true)
pframe(1, "a", true)
T.eq(rowsOf(P), "SHIFT SUMMARY CANCEL", "its menu: shift, summary, cancel")
why = "It's already in battle!"
pickRow(P, "SHIFT", true)
T.check(P.prompt and P.prompt.pages[1]:find("already") and Tm.isOpen(), "the game's reason: said, still open")
through(5, true)
why = nil
pframe(1, "a", true)
pickRow(P, "SHIFT", true)
T.check(not Tm.isOpen() and table.concat(order, " ") == "validate:2 validate:2 close select:2",
        "SHIFT: closed, onClose, then onSelect(2) (" .. table.concat(order, " ") .. ")")
P = open(battleOpts())
pframe(1, "b", true)
T.check(not Tm.isOpen() and table.concat(order, " ") == "close", "B: closed, onClose only")
-- (the battle's order: the shown first is the real second)
local o = battleOpts()
o.battleOrder = { 2, 1, 3 }
P = open(o)
T.check(P.c.party[1] == s.party[2] and P.c.party[2] == s.party[1], "in the battle's order")
pframe(1, "down", true)
pframe(1, "a", true)
pickRow(P, "SHIFT", true)
T.check(table.concat(order, " ") == "validate:1 close select:1", "the real slot given back (" .. table.concat(order, " ") .. ")")
-- (a fainted one replaced: B can't leave)
P = open(battleOpts("battle_faint"))
pframe(1, "b", true)
T.check(Tm.isOpen() and #order == 0, "a send-out can't be cancelled")
pframe(1, "down", true)
pframe(1, "a", true)
T.eq(rowsOf(P), "SEND OUT SUMMARY CANCEL", "its menu: send out")
pickRow(P, "SEND OUT", true)
T.check(not Tm.isOpen() and order[#order] == "select:2", "SEND OUT: chosen")
-- (closed from outside: a battle's end)
P = open(battleOpts())
PM.close()
T.check(not Tm.isOpen() and table.concat(order, " ") == "close", "PartyMenu.close(): ours closes, onClose")
-- (a battle beside a partner -- Emerald's Steven, the Battle Tower's: the partner's after the player's own
-- (playerHalf); theirs named and not sent out by the player)
do
  local Battle = require("src.core.game3.battle")
  local was = Battle._st
  Battle._st = { double = true, playerHalf = 2, partner = { name = "STEVEN" } }
  local ob = battleOpts()
  ob.layout = "double"
  P = open(ob)
  T.check(P and P.c.battle and not P.cards[1].ally and not P.cards[2].ally and P.cards[3].ally == "Steven",
          "beside a partner: ours; the partner's card named (" .. tostring(P and P.cards[3].ally) .. ")")
  pframe(1, "down", true)
  pframe(1, "down", true)
  T.check(P.cur == 3, "on the partner's")
  pframe(1, "a", true)
  T.eq(rowsOf(P), "SUMMARY CANCEL", "the partner's menu: no SHIFT")
  pframe(1, "b", true)
  T.check(pcall(pframe, 10), "the partner's card drawn")
  pframe(1, "b", true)
  T.check(not Tm.isOpen() and table.concat(order, " ") == "close", "B: closed, onClose only")
  Battle._st = was
end

-- ------- an item used from the Bag: a Potion on a hurt one
Bag.add(s.bag, POTION, 1)
local hurt = s.party[2]
hurt.hp = 1
closes = 0
P = open({ session = s, bag = s.bag, item = POTION, mode = "use", onClose = function() closes = closes + 1 end })
T.check(P and P.base == "use" and P.title:find("Potion") or P.title:find("POTION"), "use: ours, the item named (" .. tostring(P and P.title) .. ")")
pframe(1, "down")
pframe(1, "a")
T.check(P.anim and hurt.hp > 1, "the Potion: HP up, its bar filling")
for _ = 1, 120 do if not P.anim then break end pframe(1) end
T.check(P.prompt and P.prompt.kind == "msg", "then the game's words")
through()
T.check(not Tm.isOpen() and closes == 1, "the last Potion: the menu closes")
-- (a TM: each card says whether it can learn it)
Bag.add(s.bag, TM28, 1)
P = open({ session = s, bag = s.bag, item = TM28, mode = "use" })
local tagged = 0
for i = 1, P.n do if P.cards[i].tag then tagged = tagged + 1 end end
T.eq(tagged, P.n, "a TM: every card says able / not able")
pframe(1, "b")
T.check(not Tm.isOpen(), "B: closed")
-- (a Rare Candy: a level, the stats, onwards)
Bag.add(s.bag, RARE_CANDY, 1)
local mon1 = s.party[1]
local lv = mon1.level
P = open({ session = s, bag = s.bag, item = RARE_CANDY, mode = "use" })
pframe(1, "a")
T.eq(mon1.level, lv + 1, "a Rare Candy: a level")
T.eq(mon1.exp, require("src.core.game3.battle.experience").expForLevel(mon1, lv + 1), "and that level's EXP")
local sawStats = false
for _ = 1, 200 do
  local Pp = party()
  if not Pp then break end
  if Pp.prompt and Pp.prompt.kind == "stats" then sawStats = true end
  if Pp.view == "summary" then pframe(1, "b") else pframe(1, (Pp.prompt or Pp.anim) and "a" or nil) end
  if Pp.view == "pick" and not Pp.prompt and not Pp.anim then break end
end
T.check(sawStats, "the level's stats shown")
if Tm.isOpen() then pframe(1, "b") end
T.check(not Tm.isOpen(), "and away")

-- ------- an item given from the Bag
Bag.add(s.bag, ORAN, 1)
s.party[1].item, s.party[1].heldItem = 0, 0
closes = 0
P = open({ session = s, bag = s.bag, item = ORAN, mode = "give", onClose = function() closes = closes + 1 end })
pframe(1, "a")
T.check(P.prompt and (tonumber(s.party[1].item) or 0) == ORAN, "give: held, the game's words")
through()
T.check(not Tm.isOpen() and closes == 1, "and closed, onClose once")

-- ------- phase 4: choosing one (the Day Care, a trade): A closes with it -- onClose, then onSelect(slot)
order = {}
P = open({ session = s, mode = "choose", onSelect = function(slot) order[#order + 1] = "select:" .. tostring(slot) end,
           onClose = function() order[#order + 1] = "close" end })
T.check(P and P.base == "choose", "choosing one: ours")
pframe(1, "down")
pframe(1, "a")
T.check(not Tm.isOpen() and table.concat(order, " ") == "close select:2", "A: onClose, then onSelect(2) (" .. table.concat(order, " ") .. ")")
order = {}
P = open({ session = s, mode = "choose", onSelect = function() order[#order + 1] = "select" end,
           onClose = function() order[#order + 1] = "close" end })
pframe(1, "b")
T.check(not Tm.isOpen() and table.concat(order, " ") == "close", "B: onClose only")
-- (the caller's words over ours: PartyMenu.showMessage while it's up)
P = open({ session = s, mode = "choose", onSelect = noop })
local dismissed = false
PM.showMessage("Hello there.", function() dismissed = true end)
T.check(P.prompt and P.prompt.pages[1] == "Hello there.", "the caller's words in ours")
pframe(1, "a")
T.check(dismissed and Tm.isOpen(), "dismissed: its callback, still choosing")
pframe(1, "b")

-- ------- choosing a team (the Battle Tower / Frontier): ENTER two, Confirm; the order for the caller
order = {}
local readOrder
P = open({ session = s, mode = "choose_multi", count = 2,
           onSelect = function(list) order[#order + 1] = list and table.concat(list, ",") or "nil" end,
           onClose = function() readOrder = PM.chosenOrder and table.concat(PM.chosenOrder(), ",") end })
T.check(P and P.base == "choose_multi" and P.max == 2, "choosing a team: ours, two to choose")
pframe(1, "a")
T.eq(rowsOf(P), "ENTER SUMMARY CANCEL", "its menu: enter, summary, cancel")
pickRow(P, "ENTER")
T.check(P.order[1] == 1 and P.cards[1].orderN == 1, "the first in, its place on its card")
pframe(1, "down")
pframe(1, "down")
pframe(1, "a")
pickRow(P, "ENTER")
T.check(#P.order == 2 and P.confirmFocus, "the second in: Confirm next")
pframe(1, "up")
pframe(1, "up")
pframe(1, "a")
pickRow(P, "ENTER")
T.check(#P.order == 2 and P.prompt, "a third: the game's words (no more than two)")
through()
pframe(1, "start")
pframe(1, "a")
T.check(not Tm.isOpen() and order[1] == "1,3" and readOrder == "1,3",
        "Confirm: onSelect({1, 3}), PartyMenu.chosenOrder() in onClose (" .. tostring(order[1]) .. " / " .. tostring(readOrder) .. ")")
order = {}
P = open({ session = s, mode = "choose_multi", count = 3, onSelect = function(list) order[#order + 1] = tostring(list) end })
pframe(1, "b")
T.check(P.prompt and P.prompt.kind == "yesno", "B: cancel? (the game's words)")
pframe(1, "a")
T.check(not Tm.isOpen() and order[1] == "nil", "yes: onSelect(nil)")

-- ------- the Move Tutor: each card able / not; the result for the script
local tutorRes
P = open({ session = s, mode = "move_tutor", tutor = 0, onClose = function() tutorRes = PM._tutorResult end })
T.check(P and P.base == "move_tutor" and P.cards[1].tag ~= nil, "the Move Tutor: ours, each card able / not able")
pframe(1, "a")
through(40)
for _ = 1, 20 do
  local Pp = party()
  if not Pp then break end
  if Pp.view == "summary" then pframe(1, "b") else pframe(1, (Pp.prompt or Pp.anim) and "a" or "b") end
end
T.check(not Tm.isOpen() and type(tutorRes) == "boolean", "taught or not: closed, PartyMenu._tutorResult set (" .. tostring(tutorRes) .. ")")

-- ------- the game's own for its other callers
-- (the PC's mailbox giving mail: onChoose answers while ours stays open, through PartyMenu's own calls)
local gaveTo, mbClosed = nil, 0
P = open({ session = s, mode = "choose", promptMode = "give", eggFails = true, fadeIn = true,
           onChoose = function(_, mon)
             gaveTo = mon
             PM.showMessage("The MAIL was transferred.", function() PM.close() end)
           end,
           onClose = function() mbClosed = mbClosed + 1 end })
T.check(P and P.base == "choose", "the mailbox's give: ours")
pframe(1, "a")
T.check(gaveTo == s.party[1] and Tm.isOpen() and P.prompt and P.prompt.pages[1]:find("transferred"),
        "A: its onChoose, still open, its words in ours")
pframe(1, "a")
T.check(not Tm.isOpen() and mbClosed == 1, "the words dismissed: PartyMenu.close(), onClose")
T.check(Mn.openParty(s.party, nil, { session = s, mode = "use", item = POTION, battle = true, onSelect = noop }) == false,
        "an item from the game's bag in battle: not ours (until the Bag is)")
T.check(Mn.openParty(s.party, nil, { session = s, mode = "battle_switch", multi = { [2] = true } }) == false, "a multi battle's: not ours")
Mn.on = false
T.check(Mn.openParty(s.party, nil, { session = s }) == false, "the option off: not ours")
Mn.on = nil

-- =================== phase 3: the Bag
local BM = require("src.ui.game3.bag_menu")
local Screens = require("src.ui.game3.screens")
T.check(BM.__woobOs ~= nil and BM.__woobOs.impl ~= nil and Screens.__woobOs ~= nil, "the bag's takeover is made and wrapped")
local wrappedBag = BM.show
run.loader.events:emit("game.ready", {})
T.check(BM.show == wrappedBag, "the bag wrapped once")
local POKE_BALL = 4
local function count(id)
  local n = 0
  for _, p in ipairs({ "ITEMS", "POKE_BALLS", "KEY_ITEMS", "TM_CASE", "BERRY_POUCH", "BERRIES", "TM_HM" }) do
    local ok, rows = pcall(Bag.listPocket, s.bag, p)
    if ok and rows then for _, r in ipairs(rows) do if tonumber(I.toNumericId(r.id) or r.id) == id then n = n + r.qty end end end
  end
  return n
end
Bag.add(s.bag, POTION, 3)
Bag.add(s.bag, RARE_CANDY, 1)
Bag.add(s.bag, POKE_BALL, 5)
Bag.add(s.bag, ORAN, 2)
local function bag() return Tm.isOpen() and Tm.state().win.state.bag or nil end
local function page() return Tm.isOpen() and Tm.state().win.state.page or nil end
-- (a frame for the Bag: the field's layer, or a battle handing it input through Screens)
local function bframe(n, press, battle)
  for i = 1, n or 1 do
    clock = clock + 1 / 60
    local inp = i == 1 and press and input({ press }) or NONE
    if battle then Screens.handleInput("bag", BM, inp, s) else Sh.mapLayer.handleInput(inp) end
    Sh.frame(nil, VP)
  end
end
local function toRow(B, id)
  for _ = 1, 8 do
    local list = B.rows[B.pockets[B.pi]] or {}
    for k, r in ipairs(list) do
      if tonumber(I.toNumericId(r.id) or r.id) == id then
        while B.cur ~= k do bframe(1, B.cur < k and "down" or "up") end
        return true
      end
    end
    bframe(1, "right")
  end
  return false
end
local function menuPick(B, act)
  for k, r in ipairs(B.menu and B.menu.rows or {}) do
    if r.act == act then
      while B.menu.sel ~= k do bframe(1, "down") end
      bframe(1, "a")
      return true
    end
  end
  return false
end

-- ------- START's BAG: ours, its pockets as pages
closes = 0
BM.show(s.bag, { session = s, onClose = function() closes = closes + 1 end })
local B = bag()
T.check(B ~= nil and page() == "bag" and BM.isOpen() == true, "START's BAG: ours, full screen")
bframe(2)
T.check(not Tm.state().winFailed, "it draws")
T.check(#B.pockets >= 3, "its pockets (" .. table.concat(B.pockets, " ") .. ")")
local pi0 = B.pi
bframe(1, "right")
T.check(B.pi ~= pi0, "Right: the next pocket")
bframe(1, "left")
T.eq(B.pi, pi0, "Left: back")
-- (by touch: a finger sideways turns the pocket, the list going with it; short or up and down it doesn't; not
-- under an item's menu; a tab tapped, the list in from its side)
do
  local function drag(dx, dy)
    local x, y = K.X(90), K.Y(80)
    Tm.pointer({ id = 7, phase = "pressed", x = x, y = y })
    Tm.pointer({ id = 7, phase = "moved", x = x + dx * K.sc / 2, y = y + dy * K.sc / 2 })
    Tm.pointer({ id = 7, phase = "moved", x = x + dx * K.sc, y = y + dy * K.sc })
    local held = B.dragX
    bframe(1)
    Tm.pointer({ id = 7, phase = "released", x = x + dx * K.sc, y = y + dy * K.sc })
    return held
  end
  local n = #B.pockets
  local held = drag(-40, 3)
  T.check(held and math.abs(held + 40) < 0.01, "a finger sideways on the Bag: the list goes with it")
  T.check(B.pi == pi0 % n + 1 and B.slideFrom > 0, "swiped left: the next pocket, in from the right")
  bframe(2)
  drag(40, -3)
  T.check(B.pi == pi0 and B.slideFrom < 0, "swiped right: the one before")
  drag(-14, 0)
  T.eq(B.pi, pi0, "a short one: the same pocket")
  T.eq(drag(-30, 34), nil, "more down than sideways: a scroll")
  T.eq(B.pi, pi0, "and the same pocket")
  toRow(B, POTION)
  local at = B.pi
  bframe(1, "a")
  T.eq(drag(-40, 0), nil, "no swipe under an item's menu")
  T.check(B.pi == at and B.view == "menu", "the menu still up")
  bframe(1, "b")
  -- (pockets are 800 on: a tap on a tab further on, and back)
  local W2, other = Tm.state().win, pi0 < n and pi0 + 1 or 1
  for i = 1, n do if i ~= other and B.pi ~= other then W2.tap(800 + other) end end
  T.check(B.pi == other and B.dir == (other > at and 1 or other < at and -1 or B.dir), "a tab tapped: that pocket, in from its side")
  for _ = 1, 8 do if B.pi == pi0 then break end bframe(1, "right") end
  T.check(not Tm.state().winFailed, "drawn all along")
end
-- (a Potion used: the party over the Bag, then back to it)
T.check(toRow(B, POTION), "the Potions found")
bframe(1, "a")
T.check(B.view == "menu" and B.menu.rows[1].act == "USE", "A: its menu, USE first")
local hurt2 = s.party[2]
hurt2.hp = 1
menuPick(B, "USE")
T.check(page() == "party" and party() and party().base == "use", "USE: the party over the Bag")
local Pu = party()
while Pu.cur ~= 2 do bframe(1, "down") end
bframe(1, "a")
for _ = 1, 120 do if not Pu.anim then break end bframe(1) end
T.check(hurt2.hp > 1 and Pu.prompt ~= nil, "the Potion: HP up, the game's words")
through()
T.check(page() == "party" and Pu.view == "pick", "more Potions: picking again")
bframe(1, "b")
T.check(page() == "bag" and Tm.isOpen(), "B: back on the Bag")
T.eq(count(POTION), 2, "one Potion used")
-- (TOSS: how many, sure?, gone)
toRow(B, POTION)
bframe(1, "a")
menuPick(B, "TOSS")
T.check(B.view == "qty" and B.qty.n == 1, "TOSS: how many")
bframe(1, "up")
T.eq(B.qty.n, 2, "Up: two")
bframe(1, "a")
T.check(B.prompt and B.prompt.kind == "yesno", "sure? (the game's words)")
bframe(1, "a")
T.check(B.prompt and B.prompt.kind == "msg", "thrown away (the game's words)")
bframe(1, "a")
T.eq(count(POTION), 0, "both Potions gone")
-- (GIVE: the party over the Bag, held)
s.party[1].item, s.party[1].heldItem = 0, 0
toRow(B, ORAN)
bframe(1, "a")
menuPick(B, "GIVE")
T.check(page() == "party" and party().base == "give", "GIVE: the party over the Bag")
bframe(1, "a")
T.check((tonumber(s.party[1].item) or 0) == ORAN, "held")
through()
T.check(page() == "bag", "back on the Bag")
-- (moving an item in its pocket: SELECT, down, A)
local okM = Bag.add(s.bag, POTION, 1)
toRow(B, POTION)
local pocketNow = B.pockets[B.pi]
local list0 = B.rows[pocketNow]
if #list0 > 1 and require("src.core.game3.items_data").BAG_MODEL then
  local first = list0[1].id
  while B.cur ~= 1 do bframe(1, "up") end
  bframe(1, "select")
  if B.view == "move" then
    bframe(1, "down")
    bframe(1, "a")
    T.check(B.rows[pocketNow][2].id == first, "SELECT: moved one down")
  end
end
local bkb = garbageOf(60)
T.check(bkb < 0.5, ("the Bag: next to no garbage (%.3f KB a frame)"):format(bkb))
-- (sorting a pocket: START, or the Sort button by Close; by name, by type)
for _, id in ipairs({ 85, 22, 14 }) do Bag.add(s.bag, id, 1) end   -- (an Escape Rope, a Super Potion, an Antidote)
B.rows = {}
T.check(toRow(B, 85), "the Items pocket")
local spk = B.pockets[B.pi]
T.check(B.rows[spk].sortable == true, "it sorts")
bframe(1, "start")
T.check(B.view == "menu" and B.menu.sort and B.menu.rows[1].act == "SORT_NAME" and B.menu.rows[2].act == "SORT_TYPE",
        "START: Sort by Name / by Type")
menuPick(B, "SORT_NAME")
local function inOrder(key)
  local rows, ok = B.rows[spk] or {}, true
  for k = 2, #rows do
    local a, b = rows[k - 1], rows[k]
    if key == "name" then ok = ok and tostring(a.name):lower() <= tostring(b.name):lower()
    else ok = ok and tonumber(I.toNumericId(a.id) or a.id) <= tonumber(I.toNumericId(b.id) or b.id) end
  end
  return ok and #rows >= 4
end
T.check(inOrder("name") and B.view == "list", "by name: A to Z")
T.check(B.cur == 1 and B.toast ~= nil, "the list from its top, and a word for it")
bframe(5)
Tm.state().win.tap(820)   -- (the Sort button's hit: src/apps/menus.lua A.SORT)
T.check(B.view == "menu" and B.menu.sort, "the Sort button: the same")
menuPick(B, "SORT_TYPE")
T.check(inOrder("type"), "by type: the game's own order")
bframe(1, "start")
menuPick(B, "CANCEL")
T.check(B.view == "list" and inOrder("type"), "Cancel: as it was")
bframe(130)
T.check(B.toast == nil, "the word gone after a moment")
-- (Reorder by touch: in an item's menu, as SELECT; Close while moving leaves it as it was; a row tapped
-- puts it there)
do
  while B.cur ~= 1 do bframe(1, "up") end
  local first = B.rows[spk][1].id
  bframe(1, "a")
  local acts = {}
  for k, r in ipairs(B.menu and B.menu.rows or {}) do acts[k] = r.act end
  T.check(acts[#acts - 1] == "MOVE" and acts[#acts] == "CANCEL", "an item's menu: Reorder, before Cancel (" .. table.concat(acts, " ") .. ")")
  menuPick(B, "MOVE")
  T.eq(B.view, "move", "Reorder: moving it")
  Tm.state().win.tap(741)
  T.check(B.view == "list" and B.rows[spk][1].id == first, "Close while moving: as it was")
  bframe(1, "a")
  menuPick(B, "MOVE")
  Tm.state().win.tap(1000 + 2)
  bframe(1)
  T.check(B.view == "list" and B.rows[spk][2].id == first, "a row tapped: put there")
end
-- (a game screen over a modern menu -- the evolution, the mail reader, Check Tag -- waits on A / B: the touch
-- pad out for it on a phone with no controller, and taps not for ours under it)
do
  local TC = require("src.core.TouchControls")
  local en0 = TC.enabled
  TC.enabled = true
  Sh.frame(nil, VP)
  T.check(TC.enabled == false, "our Bag (made for touch): the touch pad put away")
  local GAME = { isMenu = true, handleInput = function() end, update = function() end, draw = function() end }
  Stack.push("test_game_screen", GAME, { hideBelow = true })
  Sh.frame(nil, VP)
  T.check(TC.enabled ~= false, "a game screen over it: the touch pad out")
  T.eq(Sh.pointer({ phase = "pressed", x = 10, y = 10, id = 1 }), false, "its taps not for our Bag under it")
  Sh.pointer({ phase = "released", x = 10, y = 10, id = 1 })
  Stack.pop("test_game_screen")
  Sh.frame(nil, VP)
  T.check(TC.enabled == false and Tm.isOpen(), "gone: put away again, our Bag back")
  -- (a lesson drawn over ours -- Teachy TV's -- the same: its words wait on A)
  local LESSON = { isMenu = true, drawUnder = true, handleInput = function() end, update = function() end,
                   draw = function() end }
  Stack.push("test_lesson", LESSON, { hideBelow = false })
  Sh.frame(nil, VP)
  T.check(TC.enabled ~= false, "a lesson drawn over it: the touch pad out")
  Stack.pop("test_lesson")
  Sh.frame(nil, VP)
  T.check(TC.enabled == false, "and put away after")
  TC.enabled = en0
end
do
  local Bg = X._test.env.bagRules
  T.check(Bg.canSort({ session = s, bag = s.bag }, spk) and not Bg.canSort({ session = s, bag = s.bag, battle = true }, spk)
          and not Bg.canSort({ session = s, bag = s.bag, location = "party" }, spk)
          and not Bg.canSort({ session = s, bag = s.bag, pyramid = true }, "PYRAMID"),
          "not in a battle, choosing what to give, or the Pyramid's Bag")
  local m = I.BAG_MODEL
  if m and m.sortHmsFirst and m.sortHmsFirst.TM_CASE then
    T.check(not Bg.canSort({ session = s, bag = s.bag }, "TM_CASE"), "nor a pocket the game keeps in order (the TM Case)")
  end
end
K.setTextScale(1.3)
T.check(pcall(bframe, 20), "the Bag's text at 130%")
VP.width, VP.height = 320, 480
T.check(pcall(bframe, 10), "a narrow screen")
VP.width, VP.height = 480, 320
K.setTextScale(1)
bframe(1, "b")
T.check(not Tm.isOpen() and not BM.isOpen() and closes == 1, "B: closed, onClose once")

-- ------- a battle's Bag: a Ball thrown (onBattleUse, no onClose); B: onClose, then onBattleUse(nil)
local used = {}
local function battleBag()
  used = {}
  BM.show(s.bag, { session = s, battle = true,
                   onBattleUse = function(id, slot) used[#used + 1] = "use:" .. tostring(id) .. ":" .. tostring(slot) end,
                   onClose = function() used[#used + 1] = "close" end })
  if Tm.isOpen() then bframe(1, nil, true) end
  return bag()
end
B = battleBag()
T.check(B and B.c.battle, "a battle's BAG: ours")
local gotBall = false
for _ = 1, 6 do
  local list = B.rows[B.pockets[B.pi]] or {}
  for k, r in ipairs(list) do
    if tonumber(I.toNumericId(r.id) or r.id) == POKE_BALL then
      while B.cur ~= k do bframe(1, B.cur < k and "down" or "up", true) end
      gotBall = true
    end
  end
  if gotBall then break end
  bframe(1, "right", true)
end
T.check(gotBall, "the Poké Balls")
bframe(1, "a", true)
T.check(B.menu and B.menu.rows[1].act == "USE", "A: USE")
bframe(1, "a", true)
T.check(not Tm.isOpen() and table.concat(used, " ") == "use:4:nil", "USE: the battle told, no onClose (" .. table.concat(used, " ") .. ")")
T.check(BM._battle == false, "USE: BagMenu._battle cleared, as the game's close (the Berry Pouch reads it)")
B = battleBag()
bframe(1, "b", true)
T.check(not Tm.isOpen() and table.concat(used, " ") == "close use:nil:nil", "B: onClose, then onBattleUse(nil) (" .. table.concat(used, " ") .. ")")
T.check(BM._battle == false, "B: BagMenu._battle cleared")
B = battleBag()
BM.close()
T.check(not Tm.isOpen() and used[1] == "close", "BagMenu.close(): ours closes as B")

-- ------- a Ball's catch chance in a wild battle: the game's odds through its four shake checks
do
  local Bt, Pk, Rt = require("src.core.game3.battle"), require("src.core.game3.pokemon"), require("src.mods.Runtime")
  local Cg = require("src.core.game3.battle.catching")
  local Bg = X._test.env.bagRules
  local st0 = Bt._st
  local function foe(nat, hp, maxHp, status)
    local sp = Pk.speciesFromNational(nat)
    return { species = sp, status = status, mon = { species = sp, level = 10, hp = hp, maxHp = maxHp } }
  end
  -- (the shake check as the cart runs it: b = 1048560 / sqrt(sqrt(16711680 / a)), four rolls of 0..65535 under it)
  local function want(a)
    if a >= 255 then return 100 end
    local b = math.floor(1048560 / math.sqrt(math.sqrt(16711680 / a)))
    return (b / 65536) ^ 4 * 100
  end
  local c = { battle = true, session = s }
  Bt._st = { wild = true, enemy = foe(16, 30, 30) }
  local pa = Cg.catchOdds(POKE_BALL, Bt._st.enemy, Bt._st, s)
  local p1 = Bg.catchChance(c, POKE_BALL)
  T.check(p1 and math.abs(p1 - want(pa)) < 1e-9, ("a Pidgey at full HP, a Poké Ball: %.1f%%"):format(p1 or -1))
  local ultra = Bg.catchChance(c, 2)
  T.check(ultra and ultra > p1, "an Ultra Ball better")
  T.eq(Bg.catchChance(c, 1), 100, "the Master Ball: 100%")
  Bt._st.enemy = foe(143, 1, 300, "SLP")
  local low = Bg.catchChance(c, POKE_BALL)
  local la = Cg.catchOdds(POKE_BALL, Bt._st.enemy, Bt._st, s)
  T.check(low and math.abs(low - want(la)) < 1e-9 and low < p1, ("a sleeping Snorlax at 1 HP: %.1f%%"):format(low or -1))
  -- (by roll: the shake checks run as the cart does, with dice)
  local caught, n = 0, 20000
  local b = math.floor(1048560 / math.sqrt(math.sqrt(16711680 / pa)))
  for _ = 1, n do
    local ok = true
    for _ = 1, 4 do if math.random(0, 65535) >= b then ok = false break end end
    if ok then caught = caught + 1 end
  end
  T.check(math.abs(caught / n * 100 - p1) < 1.5, ("and by %d rolls: %.1f%% against %.1f%%"):format(n, caught / n * 100, p1))
  Bt._st = { wild = false, enemy = foe(16, 30, 30) }
  T.eq(Bg.catchChance(c, POKE_BALL), nil, "a trainer's Pokémon: none")
  Bt._st = { wild = true, oldManTutorial = true, enemy = foe(16, 30, 30) }
  T.eq(Bg.catchChance(c, POKE_BALL), nil, "the Old Man's lesson: none")
  Bt._st = { wild = true, enemy = foe(16, 30, 30) }
  T.eq(Bg.catchChance(c, 13), nil, "not a Ball: none")
  local wants0 = Rt.wantsHook
  Rt.wantsHook = function(name) return name == "catch.rate" end
  T.eq(Bg.catchChance(c, POKE_BALL), nil, "another mod deciding the catch: none")
  Rt.wantsHook = wants0
  T.eq(Bg.chanceText(0.4), "<1%", "under 1%")
  T.eq(Bg.chanceText(37.4), "37%", "a whole percent")
  -- (on the Bag's rows: worked out when the pocket's shown)
  B = battleBag()
  local got = nil
  for _ = 1, 6 do
    for _, r in ipairs(B.rows[B.pockets[B.pi]] or {}) do
      if tonumber(I.toNumericId(r.id) or r.id) == POKE_BALL then got = r end
    end
    if got then break end
    bframe(1, "right", true)
  end
  T.check(got and got.chanceText == Bg.chanceText(p1), "the Ball's row says it (" .. tostring(got and got.chanceText) .. ")")
  T.check(pcall(bframe, 5, nil, true), "and draws")
  bframe(1, "b", true)

  -- ------- the option gearMenus: a battle's Bag on the Kanto Gear's screen, the battle left on the game's
  local Gp = X._test.gearPanel
  local bridge0 = Gp.bridge
  local DISPLAY = { available = function() return true end, pollTouch = function() return nil end,
                    push = function() end }
  Gp.bridge = function() return DISPLAY end
  Mn.gear = true
  local function gframe(n, press)
    for i = 1, n or 1 do
      clock = clock + 1 / 60
      Screens.handleInput("bag", BM, i == 1 and press and input({ press }) or NONE, s)
      Gp.viewport(function(c2) return { x = 0, y = 0, width = c2.width, height = c2.height } end, VP)
      Gp.frame()
      Sh.frame(nil, VP)
    end
  end
  local function gbag()
    local st = Gp.isBattle() and Gp.hostState()
    return st and st.win.state.bag or nil
  end
  used = {}
  BM.show(s.bag, { session = s, battle = true,
                   onBattleUse = function(id, slot) used[#used + 1] = "use:" .. tostring(id) .. ":" .. tostring(slot) end,
                   onClose = function() used[#used + 1] = "close" end })
  T.check(Gp.isBattle() and not Tm.isOpen() and not Stack.has(Sh.MAP_ID), "on the Gear's screen: no layer, the battle seen")
  T.check(Sh.gearOpen("battle") and not Sh.gearOpen("slots"), "the Gear stands down for it (woob_battle shown)")
  B = gbag()
  T.check(B and B.c.battle, "the battle's Bag there")
  gframe(2)
  T.check(B.compact == true and Gp.mode() == "external", "laid out for the Gear's screen, on the second display")
  do
    -- (each pocket's picture on its tab at its full strength in a dark theme, not a decoration's half: they couldn't be seen)
    local Kt, Art = X._test.kit, X._test.env.typeArt
    local pocket0, theme0 = Art.pocket, Kt.themeName()
    local seen, dim = 0, 0
    Art.pocket = function(name, cx, cy, size, turn, c, a)
      if a >= 0.5 then
        seen = seen + 1
        if not Kt.held() or c[1] + c[2] + c[3] < 380 then dim = dim + 1 end
      end
      return pocket0(name, cx, cy, size, turn, c, a)
    end
    local set0 = Kt.setTheme
    for _, th in ipairs({ "soulSilver", "black", "retroDark" }) do
    seen, dim = 0, 0
    set0(th)
    Kt.setTheme = function() end
    gframe(2)
    Kt.setTheme = set0
    set0(theme0)
    T.check(seen >= #B.pockets and dim == 0, (th .. ": every pocket's picture readable on its tab (%d drawn, %d dim)"):format(seen, dim))
    end
    Art.pocket = pocket0
  end
  local gotG = false
  for _ = 1, 6 do
    for k, r in ipairs(B.rows[B.pockets[B.pi]] or {}) do
      if tonumber(I.toNumericId(r.id) or r.id) == POKE_BALL then
        while B.cur ~= k do gframe(1, B.cur < k and "down" or "up") end
        gotG = true
      end
    end
    if gotG then break end
    gframe(1, "right")
  end
  T.check(gotG, "the battle's buttons reach it: the Poké Balls")
  gframe(1, "a")
  T.check(B.menu and B.menu.rows[1].act == "USE", "A: USE")
  gframe(1, "a")
  T.check(not Gp.isOpen() and table.concat(used, " ") == "use:4:nil", "USE: the battle told, as ever (" .. table.concat(used, " ") .. ")")
  T.check(not Sh.gearOpen("battle"), "closed: the Gear back")
  -- (the Gear's commands on the larger side, and the game given it back in the frame before our menu's up)
  do
    local function at(k) return function(c2) return { x = 0, y = 0, width = c2.width * k, height = c2.height } end end
    local W = VP.width
    Gp.viewport(at(0.25), VP)
    Gp.viewport(at(0.75), VP)
    BM.show(s.bag, { session = s, battle = true, onBattleUse = function() end, onClose = function() end })
    T.check(Gp.isBattle(), "a menu there again")
    T.eq(Gp.viewport(at(0.75), VP).width, math.floor(W * 0.25), "where the commands were, not in the narrow side")
    Gp.hostState().ctx.done()
    Gp.viewport(function(c2) return { x = 0, y = 0, width = c2.width, height = c2.height } end, VP)
  end
  used = {}
  BM.show(s.bag, { session = s, battle = true,
                   onBattleUse = function(id, slot) used[#used + 1] = "use:" .. tostring(id) .. ":" .. tostring(slot) end,
                   onClose = function() used[#used + 1] = "close" end })
  gframe(2)
  -- (its draw: the Gear's host alone, as the Bag's own check measures the game's)

  local gkb = math.huge
  for _ = 1, 4 do
    collectgarbage("collect")
    collectgarbage("stop")
    local k0 = collectgarbage("count")
    for _ = 1, 60 do
      clock = clock + 1 / 60
      Gp.frame()
    end
    gkb = math.min(gkb, (collectgarbage("count") - k0) / 60)
    collectgarbage("restart")
  end
  T.check(gkb < 0.5, ("the Gear's Bag: next to no garbage (%.3f KB a frame)"):format(gkb))
  K.setTextScale(1.3)
  T.check(pcall(gframe, 10), "the Gear's Bag at 130% text")
  K.setTextScale(1)
  gframe(1, "b")
  T.check(not Gp.isOpen() and table.concat(used, " ") == "close use:nil:nil", "B: as ever (" .. table.concat(used, " ") .. ")")
  BM.show(s.bag, { session = s, battle = true, onBattleUse = function() end, onClose = function() end })
  BM.close()
  T.check(not Gp.isOpen() and not BM.isOpen(), "BagMenu.close() (the battle's end): closed there too")
  -- (a Gear app open under a battle's menu: set aside whole and put back as it was, never closed and made again --
  -- AUDIT_TODO M5)
  do
    local free0 = Sh.free
    Sh.free = function() return true end
    T.check(Sh.openFromGear("auction"), "R-Bay on the Gear")
    local w0 = Gp.hostState().win
    local closes, c0 = 0, w0.close
    w0.close = function(...) closes = closes + 1 if c0 then return c0(...) end end
    BM.show(s.bag, { session = s, battle = true, onBattleUse = function() end, onClose = function() end })
    T.check(Gp.isBattle(), "  a battle's Bag over it, on the Gear's screen")
    gframe(2)
    gframe(1, "b")
    T.check(Gp.isOpen() and not Gp.isBattle() and Gp.hostState().win == w0 and closes == 0,
      "  the Bag closed: R-Bay back as it was, never closed (" .. closes .. ")")
    Sh.closeGear()
    T.check(not Gp.isOpen() and closes == 1, "  closed after, once")
    Sh.free = free0
  end
  -- (no screen of the Gear's own: the game's screen, as ever)
  Gp.bridge = function() return nil end
  BM.show(s.bag, { session = s, battle = true, onBattleUse = function() end, onClose = function() end })
  T.check(Tm.isOpen() and not Gp.isOpen(), "the Gear with no screen of its own: full screen as ever")
  BM.close()
  -- (the field's Bag never goes there)
  Gp.bridge = function() return DISPLAY end
  BM.show(s.bag, { session = s, onClose = function() end })
  T.check(Tm.isOpen() and not Gp.isOpen(), "the field's Bag: on the game's screen")
  BM.close()
  if Tm.isOpen() then bframe(1, "b") end
  -- (the party in a battle: there too)
  local PM = require("src.ui.game3.party_menu")
  PM.show(s.party, nil, { session = s, mode = "battle_switch", battle = true, validate = function() return true end,
                          onSelect = function() end, onClose = function() end })
  T.check(Gp.isBattle(), "a battle's party menu: on the Gear's screen")
  T.check(pcall(gframe, 5), "and draws")
  PM.close()
  T.check(not Gp.isOpen(), "closed with the battle")
  -- (choosing a move to forget there: the page short, the list scrolls with the choice -- all five reachable)
  local lmon = s.party[1]
  local active0 = Bt._active
  Bt._active = true
  SM.openMenu({ lmon }, 1, { mode = "select_move", moveToLearn = 89, onClose = function() end,
                             onSelectMove = function() end })
  local function sframe(n, press)
    for i = 1, n or 1 do
      clock = clock + 1 / 60
      SM.handleInput(i == 1 and press and input({ press }) or NONE)
      Gp.viewport(function(c2) return { x = 0, y = 0, width = c2.width, height = c2.height } end, VP)
      Gp.frame()
      Sh.frame(nil, VP)
    end
  end
  local gs = Gp.isBattle() and Gp.hostState()
  local GS = gs and gs.win.state.sum
  T.check(GS and GS.learn ~= nil, "a battle's forget-a-move summary: on the Gear's screen")
  if GS then
    sframe(30)
    T.check(GS.h > GS.vis and GS.top == 0, ("it opens at the page's top, not pulled down to the list (top %.1f)"):format(GS.top))
    local last = #GS.rec.moves + 1
    for _ = 2, last do sframe(1, "down") sframe(20) end
    sframe(40)
    T.check(GS.detailB and GS.detailB <= 144, ("the chosen move's details in view too (to %.1f of 144)"):format(GS.detailB or -1))
    T.check(GS.move == last and GS.selRow and GS.selRow >= 0 and GS.selB <= 144,
            ("down to the new move: scrolled into view (row %.1f..%.1f of 144, top %.1f)"):format(
              GS.selRow or -1, GS.selB or -1, GS.top or -1))
    -- (a drag back up to the picture: it stays there)
    gs.win.scroll(1000)
    sframe(60)
    T.check(GS.top == 0, ("dragged up to the top: it stays (top %.1f)"):format(GS.top))
    for _ = 2, last do sframe(1, "up") end
    sframe(40)
    T.check(GS.move == 1 and GS.selA and GS.selA >= 0, "and back up to the first: the question in view")
    sframe(1, "b")
  end
  Bt._active = active0
  -- (the option off: the battle's Bag full screen as ever, the Gear's screen left alone)
  Mn.gear = false
  BM.show(s.bag, { session = s, battle = true, onBattleUse = function() end, onClose = function() end })
  T.check(Tm.isOpen() and not Gp.isBattle(), "Kanto Gear Battle Menus off: the battle's Bag full screen, not on the Gear")
  bframe(1, "b", true)
  bframe(10, nil, true)
  T.check(not Tm.isOpen(), "and B closes it")
  Mn.gear = nil
  Gp.bridge = bridge0
  Bt._st = st0
end

-- ------- the party's GIVE: our Bag over the party, the item given at once
s.party[2].item, s.party[2].heldItem = 0, 0
Bag.add(s.bag, ORAN, 1)
P = open({ session = s })
pframe(1, "down")
pframe(1, "a")
pickRow(P, "ITEM")
pickRow(P, "GIVE")
T.check(page() == "bag" and bag().c.location == "party", "the party's GIVE: our Bag over it")
B = bag()
toRow(B, ORAN)
bframe(1, "a")
T.check(page() == "party" and (tonumber(s.party[2].item) or 0) == ORAN, "A: given at once, back on the party")
through()
pframe(1, "b")
T.check(not Tm.isOpen(), "and away")

-- ------- phase 5: a berry tree's Berry (the Berries only; A chooses, B none: onClose, then onChoose)
Bag.add(s.bag, ORAN, 2)
local chose = {}
BM.show(s.bag, { session = s, location = "berry_tree", pocket = "BERRIES",
                 onChoose = function(id) chose[#chose + 1] = "choose:" .. tostring(id) end,
                 onClose = function() chose[#chose + 1] = "close" end })
B = bag()
T.check(B and #B.pockets == 1 and (B.pockets[1] == "BERRY_POUCH" or B.pockets[1] == "BERRIES"), "a berry tree: ours, the Berries only")
bframe(1)
toRow(B, ORAN)
bframe(1, "a")
T.check(not Tm.isOpen() and table.concat(chose, " ") == "close choose:" .. ORAN, "A: onClose, then onChoose(Oran) (" .. table.concat(chose, " ") .. ")")
chose = {}
BM.show(s.bag, { session = s, location = "berry_tree", pocket = "BERRIES", onChoose = function(id) chose[#chose + 1] = tostring(id) end })
bframe(1)
bframe(1, "b")
T.check(not Tm.isOpen() and chose[1] == "0", "B: onChoose(0)")
-- (the Berry Blender: B can't leave; CONFIRM)
chose = {}
BM.show(s.bag, { session = s, location = "blender", pocket = "BERRIES", onChoose = function(id) chose[#chose + 1] = tostring(id) end })
B = bag()
bframe(1)
bframe(1, "b")
T.check(Tm.isOpen(), "the Berry Blender: B can't leave")
toRow(B, ORAN)
bframe(1, "a")
T.check(B.menu and rowAt({ menu = B.menu }, "CONFIRM") ~= nil, "its menu: confirm, check tag, cancel")
menuPick(B, "CONFIRM")
T.check(not Tm.isOpen() and chose[1] == tostring(ORAN), "CONFIRM: that Berry")
-- (the item PC's deposit: how many, the game's words, into the PC)
local St = require("src.core.game3.storage")
Bag.add(s.bag, POTION, 3)
local bagBefore2 = count(POTION)
local pcBefore = 0
for _, e in ipairs(St.ensure(s).items) do if tonumber(I.toNumericId(e.id) or e.id) == POTION then pcBefore = pcBefore + e.qty end end
closes = 0
BM.show(s.bag, { session = s, location = "itempc", onClose = function() closes = closes + 1 end })
B = bag()
bframe(1)
toRow(B, POTION)
bframe(1, "a")
T.check(B.view == "qty" and B.qty.kind == "deposit", "deposit: how many")
bframe(1, "up")
bframe(1, "a")
T.check(B.prompt and B.prompt.kind == "msg", "deposited: the game's words")
bframe(1, "a")
local pcAfter = 0
for _, e in ipairs(St.ensure(s).items) do if tonumber(I.toNumericId(e.id) or e.id) == POTION then pcAfter = pcAfter + e.qty end end
T.check(pcAfter == pcBefore + 2 and count(POTION) == bagBefore2 - 2, "two in the PC, two fewer in the Bag (" .. pcAfter .. ", " .. count(POTION) .. ")")
bframe(1, "b")
T.check(not Tm.isOpen() and closes == 1, "B: onClose")
-- (a shop's selling: what it's worth, sure?, the money)
local money0, potions = s.money, count(POTION)
BM.show(s.bag, { session = s, location = "shop", onClose = noop })
B = bag()
bframe(1)
toRow(B, POTION)
bframe(1, "a")
if B.view == "qty" then
  T.check(B.qty.kind == "sell", "selling: how many")
  bframe(1, "a")
end
T.check(B.prompt and B.prompt.kind == "yesno", "selling a Potion: the price asked")
bframe(1, "a")
T.check(s.money == money0 + 150 and count(POTION) == potions - 1, "sold: 150 (" .. tostring(s.money - money0) .. ")")
for _ = 1, 4 do if bag() and bag().prompt then bframe(1, "a") end end
bframe(1, "b")
T.check(not Tm.isOpen(), "and away")
-- (a sale at a full wallet: what the wallet can't hold goes to the Bank, as the Mart app's does -- AUDIT_TODO H3)
do
  local Bk = X._test.bank
  if Bk then
    local data = {}
    local kept, keptNow = Bk.store, Bk.now
    Bk.store = { get = function(_, k) return data[k] end, set = function(_, k, v) data[k] = v end }
    local bank0 = Bk.balance()
    local money1, potions1 = s.money, count(POTION)
    s.money = 999950
    BM.show(s.bag, { session = s, location = "shop", onClose = noop })
    B = bag()
    bframe(1)
    toRow(B, POTION)
    bframe(1, "a")
    if B.view == "qty" then bframe(1, "a") end
    bframe(1, "a")
    T.check(s.money == 999999 and Bk.balance() - bank0 == 101 and count(POTION) == potions1 - 1,
            "a sale at a full wallet: the wallet full, the other 101 in the Bank (" .. tostring(s.money) .. ", "
            .. tostring(Bk.balance() - bank0) .. ")")
    for _ = 1, 4 do if bag() and bag().prompt then bframe(1, "a") end end
    bframe(1, "b")
    s.money = money1
    Bk.store, Bk.now = kept, keptNow
  end
end

-- ------- the Battle Pyramid's bag (Emerald): its own list in ours; USE on a Pokémon, TOSS, SELECT
if GAME == "emerald" then
  local Py = require("src.core.game3.rse.frontier.pyramid")
  local PB = require("src.ui.game3.rse.pyramid_bag")
  local okP = pcall(function()
    local items, qty = Py.bagLists(s)
    for k = 1, #items do items[k], qty[k] = 0, 0 end
  end)
  if okP and pcall(Py.bagAdd, s, POTION, 2) and pcall(Py.bagAdd, s, 34, 1) then
    local pyClosed = 0
    PB.show({ session = s, location = "field", onClose = function() pyClosed = pyClosed + 1 end })
    B = bag()
    bframe(1)
    T.check(B and B.c.pyramid and #B.pockets == 1 and #(B.rows.PYRAMID or {}) == 2, "the Pyramid's bag: ours, its own two")
    s.party[2].hp = 1
    bframe(1, "a")
    menuPick(B, "USE")
    T.check(page() == "party" and party().base == "use", "a Potion: the party over it (lent)")
    local Pu = party()
    while Pu.cur ~= 2 do bframe(1, "down") end
    bframe(1, "a")
    for _ = 1, 120 do if not Pu.anim then break end bframe(1) end
    through()
    if page() == "party" then bframe(1, "b") end
    T.check(page() == "bag" and Py.bagCount(s, POTION) == 1, "used: one Potion fewer in the Pyramid's bag (" .. Py.bagCount(s, POTION) .. ")")
    bframe(1, "down")
    bframe(1, "a")
    menuPick(B, "TOSS")
    bframe(1, "a")
    bframe(1, "a")
    T.check(Py.bagCount(s, 34) == 0, "tossed from the Pyramid's bag")
    for _ = 1, 3 do if bag() and bag().prompt then bframe(1, "a") end end
    bframe(1, "b")
    T.check(not Tm.isOpen() and pyClosed == 1 and not PB.isOpen(), "B: closed, onClose")
    -- (in a battle: a Potion is the battle's to use: onUse, then onClose)
    local got = {}
    PB.show({ session = s, location = "battle", onUse = function(id) got[#got + 1] = "use:" .. tostring(id) end,
              onClose = function() got[#got + 1] = "close" end })
    bframe(1)
    bframe(1, "b")
    T.check(not Tm.isOpen() and table.concat(got, " ") == "close", "a battle's Pyramid bag: B, onClose")
  else
    T.check(true, "(no Pyramid state headless)")
  end
end

-- ------- the Pokédude (Teachy TV's battles, the Old Man's lesson): the game's plans played on ours
do
  local got
  Bag.add(s.bag, POKE_BALL, 1)
  BM.showPokedude(s.bag, { session = s, plan = "oldman", onItem = function(id) got = "item:" .. tostring(id) end,
                           onCancel = function() got = "cancel" end })
  T.check(bag() and bag().pd and BM.isPokedude(), "the Old Man's Bag: ours, playing its plan")
  bframe(1, "b", true)
  T.check(Tm.isOpen(), "B can't stop the Old Man's")
  do
    local skip = false
    for _, h in ipairs(X._test.kit.hits) do if h.kind == "win" and h.arg == 741 then skip = true end end
    T.check(not skip, "nor a tap: no Skip on it")
    Tm.state().win.tap(1001)
    T.check(Tm.isOpen() and bag().view == "list", "a tap on a row mid-lesson: nothing")
  end
  for _ = 1, 500 do if not Tm.isOpen() then break end bframe(1, nil, true) end
  T.check(not Tm.isOpen() and got == "item:" .. POKE_BALL, "its plan done: the Poké Ball (" .. tostring(got) .. ")")
  got = nil
  BM.showPokedude(s.bag, { session = s, plan = "catching", onItem = function(id) got = "item" end,
                           onCancel = function() got = "cancel" end })
  bframe(1, nil, true)
  bframe(1, "b", true)
  T.check(not Tm.isOpen() and got == "cancel", "Teachy TV's catching lesson: B stops it, onCancel")
  got = nil
  BM.showPokedude(s.bag, { session = s, plan = "catching", onItem = function(id) got = "item" end,
                           onCancel = function() got = "cancel" end })
  bframe(1, nil, true)
  Tm.state().win.tap(741)
  bframe(1, nil, true)
  T.check(not Tm.isOpen() and got == "cancel", "by touch: its Skip (the Close button), as B")
  -- (the party: a switch, then an item on one)
  local sel
  PM.showPokedude(s.party, { plan = "switch", session = s, activeSlot = 1, validate = function() return nil end,
                             onSelect = function(slot) sel = slot end, onCancel = function() sel = "cancel" end })
  T.check(party() and party().pd and PM.isPokedude(), "the Pokédude's switch: ours")
  Tm.state().win.tap(1000 + 2)
  T.check(Tm.isOpen() and party().pd and sel == nil, "a tap on a Pokémon mid-lesson: nothing")
  for _ = 1, 400 do if not Tm.isOpen() then break end pframe(1, nil, true) end
  T.check(not Tm.isOpen() and sel == 2, "its plan: the second sent in (" .. tostring(sel) .. ")")
  sel = nil
  local usedOn
  PM.showPokedude(s.party, { plan = "item", session = s, bag = s.bag, item = 13, activeSlot = 1,
                             onUse = function(slot) usedOn = slot return "It was cured of its poisoning." end,
                             onSelect = function(slot) sel = slot end, onCancel = function() sel = "cancel" end })
  for _ = 1, 120 do if party() and party().prompt then break end pframe(1, nil, true) end
  T.check(usedOn == 1 and party() and party().prompt, "the item on the one chosen: the game's words")
  pframe(1, "a", true)
  T.check(not Tm.isOpen() and sel == 1, "then its onSelect (" .. tostring(sel) .. ")")
  sel = nil
  PM.showPokedude(s.party, { plan = "switch", session = s, activeSlot = 1, validate = function() return nil end,
                             onSelect = function(slot) sel = slot end, onCancel = function() sel = "cancel" end })
  pframe(1, nil, true)
  Tm.state().win.tap(741)
  pframe(1, nil, true)
  T.check(not Tm.isOpen() and sel ~= 2, "by touch: the party lesson's Skip stops it (" .. tostring(sel) .. ")")
end

-- ------- Teachy TV's lessons (FireRed / LeafGreen): its Bag lesson and its TM Case lesson on ours
if GAME == "firered" or GAME == "leafgreen" then
  local Tv = require("src.ui.game3.teachy_tv")
  local TC = require("src.ui.game3.tm_case")
  local open0, susp0 = Tv.open, Tv.suspended
  Tv.open, Tv.suspended = true, true
  Bag.add(s.bag, TM28, 1)
  local tmClosed = false
  TC.show(s, s.bag, { cursor = 1, scroll = 0, onClose = function() tmClosed = true end })
  B = bag()
  T.check(B and B.m.tmDemo and #B.pockets == 1 and B.pockets[1] == "TM_CASE", "the TM Case lesson: ours, the TM page only")
  TC.mode, TC.messageText = "message", "TMs are numbered."
  bframe(1)
  T.check(B and B.prompt and B.prompt.mirror == "TMs are numbered.", "its words shown in ours")
  TC.mode, TC.messageText = "list", nil
  bframe(1)
  T.check(B and not B.prompt, "and gone with them")
  TC.close()
  T.check(not Tm.isOpen() and tmClosed, "its close: ours closes, its onClose")
  -- (the Register lesson's Bag: ours; it sets the cursor and presses keys)
  local regClosed = false
  BM.show(s.bag, { session = s, pocket = "ITEMS", onClose = function() regClosed = true end })
  B = bag()
  T.check(B and B.m.demo, "a lesson's Bag: ours")
  local rows = BM.list()
  T.check(type(rows) == "table" and rows == B.rows[B.pockets[B.pi]], "BagMenu.list(): ours")
  bframe(1)
  BM.cursor = 2
  BM.handleInput(input({ "a" }))
  bframe(1)
  T.check(B.cur == 2 and B.view == "menu", "the lesson's cursor and its press: in ours")
  BM.close()
  T.check(not Tm.isOpen() and regClosed, "its close: ours closes, its onClose")
  Tv.open, Tv.suspended = open0, susp0
end

-- ------- the game's own for its other callers
T.check(Mn.openBag(s.bag, { session = s, location = "party" }) == false, "the game's party's GIVE: not ours")
T.check(Mn.openBag(s.bag, { session = s, onChoose = noop }) == false, "choosing without a place: not ours")
T.check(Mn.openBag(s.bag, { session = s, battle = true }) == false, "the Pokédude's (no onBattleUse): not ours")
Mn.on = false
T.check(Mn.openBag(s.bag, { session = s }) == false, "the option off: not ours")
Mn.on = nil

-- ------- the update's notice: free in the field a moment -> the choices; the answer is the mod options (as
-- the mod list sets them) and the notice seen; the note; never again
do
  local Settings, No = X._test.settings, X._test.env.notice
  local cache0, free0 = Settings.cache, Sh.free
  Settings.cache = { read = function() return nil end, write = function() end }
  -- (from nothing seen, whatever the real settings file says: the player may have answered it already)
  local seen0 = Settings.get("noticesSeen", "")
  Settings.set("noticesSeen", "")
  local MS = require("src.mods.ManagerState")
  local new0, set = MS.new, {}
  MS.new = function() return { setOption = function(_, id, k, v) set[#set + 1] = id .. ":" .. k .. ":" .. tostring(v) end } end
  local t, game = 100, {}
  No.now = function() return t end
  Sh.free = function() return true end
  T.check(No and No.pending() and No.pending().id == "newLook-1", "the new look's notice not yet seen")
  No.step(game)
  T.check(not Tm.isOpen(), "not the moment the field's free")
  t = t + 2
  No.step(game)
  T.check(Tm.isOpen() and Tm.state().ctx.app == "notice", "free a moment: the notice opens")
  local Wn = Tm.state().win.state
  local nf = #Wn.feats
  pframe(5)
  T.check(Wn.page == "ask" and Wn.focus == 1 and Wn.shown == 1 and nf >= 5 and Wn.feats[1].key == "theme", "the choices, the first one shown")
  -- (the theme: worn by the page at once, nothing kept until Install)
  local kept0, name0 = Settings.get("theme"), K.themeName()
  pframe(1, "right")
  T.check(K.themeName() ~= name0 and No.trial == K.themeName() and Settings.get("theme") == kept0, "Right: the next theme tried")
  T.check(X._test.env.lookPreviews ~= nil, "and its preview drawn")
  pframe(1, "left")
  T.check(K.themeName() == name0, "Left: the one before")
  pframe(1, "left")
  T.check(K.themeName() ~= name0, "round the end")
  pframe(1, "down")
  T.check(Wn.focus == 2 and Wn.shown == 2, "Down: the next, shown")
  pframe(1, "a")
  T.check(Wn.picks[Wn.feats[2].key] == false, "A: its switch off")
  for _ = 1, nf do pframe(1, "down") end
  T.check(Wn.focus == 52, "past the last: Install")
  pframe(1, "left")
  T.check(Wn.focus == 51, "Left: Not now")
  pframe(1, "a")
  T.check(Wn.page == "after" and set[1] == "woob_os:modernMenus:false", "Not now: the game's own menus kept (" .. tostring(set[1]) .. ")")
  T.check(#set == 1, "and nothing else touched")
  T.check(K.themeName() == name0 and No.trial == nil and Settings.get("theme") == kept0, "the theme tried is gone")
  T.check(No.seen("newLook-1") and No.seen("titleMenu-1") and No.pending() == nil, "seen the moment it's answered")
  K.setTextScale(1.3)
  T.check(pcall(pframe, 10), "the note at 130%")
  K.setTextScale(1)
  pframe(1, "a")
  T.check(not Tm.isOpen(), "OK: closed")
  t = t + 5
  No.step(game)
  T.check(not Tm.isOpen(), "never again")
  -- (whoever answered the notice before it: No changes nothing ; Yes: every option of the look, the touch ones only
  -- where it's played by touch)
  local n, Hk = No.NOTICES[#No.NOTICES], X._test.env.hintKeys
  local touch0 = Hk.touchOnly
  Hk.touchOnly = function() return false end
  Settings.set("noticesSeen", "modernMenus-1")
  T.check(No.pending() == n, "asked again of whoever answered the last one")
  set = {}
  No.answer(n, nil, game)
  T.check(#set == 0, "Not now: nothing changed")
  local function got(k) for _, v in ipairs(set) do if v == "woob_os:" .. k .. ":true" then return true end end return false end
  local ALL = { modernMenus = true, battleUi = true, dialogueBoxes = true, titleMenu = true, touchBattle = true, touchStart = true }
  No.answer(n, ALL, game)
  T.check(got("battleUi") and got("dialogueBoxes") and not got("titleMenu") and #set == 2, "all of it: those that were off (" .. #set .. ")")
  set = {}
  No.answer(n, { battleUi = true }, game)
  T.check(got("battleUi") and #set == 3 and table.concat(set, " "):find("modernMenus:false", 1, true) and table.concat(set, " "):find("titleMenu:false", 1, true),
    "one of them: it alone, and Modern Menus and Title Menu off as chosen (" .. table.concat(set, " ") .. ")")
  T.check(#No.features(n) == 5 and No.asks(n), "four tiles, something to ask")
  Hk.touchOnly = function() return true end
  set = {}
  No.answer(n, ALL, game)
  T.check(got("touchBattle") and got("touchStart") and #set == 4, "by touch: the touch ones too")
  set = {}
  No.answer(n, { theme = "oled", modernMenus = true, battleUi = X._test.env.option("battleUi", false) == true }, game)
  T.check(set[1] == "woob_os:theme:oled" and Settings.get("theme") == "oled" and K.themeName() == "oled", "a theme chosen: the option and Settings")
  X._test.env.setSetting("theme", name0)
  T.check(#No.features(n) == 7, "and their tiles")
  -- (all of it on already: only told, and seen as it opens)
  local asks0 = No.asks
  No.asks = function() return false end
  Settings.set("noticesSeen", "")
  local told = Sh.openFull("notice", s, nil, nil, { fade = true, chrome = false, noHints = true, notice = n })
  T.check(told and Tm.state().win.state.page == "after" and No.seen("newLook-1"), "all on already: the note alone")
  pframe(3)
  pframe(1, "a")
  T.check(not Tm.isOpen(), "and away")
  No.asks = asks0
  -- (Install: the choices ticked off by themselves, then back in the game)
  Settings.set("noticesSeen", "")
  set = {}
  T.check(Sh.openFull("notice", s, nil, nil, { fade = true, chrome = false, noHints = true, notice = n }), "asked")
  local win = Tm.state().win
  local w = win.state
  pframe(3)
  win.tap(303)
  T.check(K.themeName() == "oled" and w.picks.theme == "oled", "a tap on a theme in the preview wears it")
  for i = 2, 7 do win.tap(i) pframe(2) T.check(w.shown == i and X._test.env.lookPreviews ~= nil, "a tap shows " .. w.feats[i].key) end
  T.check(w.picks.touchStart == true, "the first tap only shows it")
  win.tap(7)
  win.tap(104)
  T.check(w.picks.touchStart == false and w.picks[w.feats[4].key] == false, "again, or its switch: off")
  pframe(1, "start")
  T.check(w.page == "install" and #w.chosen == 5 and #set > 0 and No.seen("newLook-1"), "START: set and seen at once, five going on")
  T.check(Settings.get("theme") == "oled" and No.trial == nil, "the theme kept with them")
  pframe(1, "a")
  T.check(w.leave == nil, "the press that chose it doesn't hurry it")
  for _ = 1, 60 do if not Tm.isOpen() then break end clock = clock + 0.15 pframe(1) end
  T.check(w.ticked == 5 and w.told and not Tm.isOpen(), "each ticked, told, and back in the game by itself")
  Settings.set("noticesSeen", "")
  X._test.env.setSetting("theme", name0)
  Sh.openFull("notice", s, nil, nil, { fade = true, chrome = false, noHints = true, notice = n })
  win = Tm.state().win
  pframe(2)
  for i = 2, 7 do win.tap(100 + i) end
  pframe(1, "start")
  T.check(win.state.page == "after" and win.state.yes == false, "all of it off, the theme as it was: nothing to install")
  pframe(1, "a")
  Hk.touchOnly = touch0
  Settings.set("noticesSeen", seen0)
  Sh.free, Settings.cache, MS.new = free0, cache0, new0
end

-- ------- the OPTIONS menu's WOOBOS row (the ui.options.rows hook): after the others', its options counted
do
  local Runtime = require("src.mods.Runtime")
  local okR, rows = pcall(Runtime.call, "ui.options.rows", function(_, r) return r end, {},
    { { id = "mods", label = "MODS" } })
  local row
  for _, r in ipairs(okR and rows or {}) do if r.id == "woob_os" then row = r end end
  T.check(okR and rows[1].id == "mods" and row ~= nil and row.label == "WOOBOS", "OPTIONS: a WOOBOS row after the rest")
  local fake = { mods = { optionSchemas = { woob_os = { { key = "a" }, { key = "b" }, { key = "c" } } } } }
  -- (as many as options.lua has: visible_if's own `key =` not counted -- AUDIT_TODO M12)
  local nOpts = #dofile("mods/woob_os/options.lua")
  T.eq(row and tostring(row.value({})), nOpts .. " OPTIONS",
       "before the mod manager has loaded the list: counted from options.lua")
  T.eq(row and row.value(fake), "3 OPTIONS", "its value: how many options")
end

-- ------- a battle's switch: each Pokémon's matchup with the foe (its moves on the foe, the foe's types on it)
do
  local Bt, Ty = require("src.core.game3.battle"), require("src.core.game3.battle.types")
  local Pt = X._test.env.party
  local Pk = require("src.core.game3.pokemon")
  local s2 = { name = "WOS", party = {}, storage = Storage.new(), bag = Bag.new(), flags = {}, vars = {}, gameStats = {},
               dex = { seen = {}, owned = {}, caught = {} } }
  ItemsData.ensureModel(s2)
  Party.giveMon(s2, Pk.speciesFromNational(25), 9)    -- Pikachu: Thundershock
  Party.giveMon(s2, Pk.speciesFromNational(4), 12)    -- Charmander: Scratch, Ember
  Party.giveMon(s2, Pk.speciesFromNational(129), 5)   -- Magikarp: Splash alone
  local st0, active0 = Bt._st, Bt._active
  local function foe(t1, t2) return { type1 = t1, type2 = t2 or t1, mon = { hp = 10 } } end
  -- (Pikachu out, as its battler: its types the battler's)
  Bt._st = { battlers = { [0] = { type1 = Ty.ID.ELECTRIC, type2 = Ty.ID.ELECTRIC, mon = s2.party[1] },
                          [1] = foe(Ty.ID.WATER, Ty.ID.FLYING) } }
  local a, d = Pt.matchup({}, s2.party[1])
  T.check(a == 4 and d == 1, ("Pikachu on Gyarados: its moves 4x, Gyarados' types 1x on it (%s, %s)"):format(tostring(a), tostring(d)))
  a, d = Pt.matchup({}, s2.party[2])
  T.check(a == 1 and d == 2, ("Charmander: Scratch's 1x the best (Ember 0.5x), Water 2x on it (%s, %s)"):format(tostring(a), tostring(d)))
  a, d = Pt.matchup({}, s2.party[3])
  T.check(a == nil and d == 1, ("Magikarp: no damaging move, no sword; the shield 1x (%s, %s)"):format(tostring(a), tostring(d)))
  -- (two foes: the worse case -- the shield the worst of both, the sword the best target)
  Bt._st.battlers[3] = foe(Ty.ID.GROUND)
  a, d = Pt.matchup({}, s2.party[1])
  T.check(a == 4 and d == 2, ("two foes: Pikachu's sword 4x, its shield 2x from the Ground type (%s, %s)"):format(tostring(a), tostring(d)))
  Bt._st.battlers[3] = nil
  -- (on the switch screen's cards; the field's party has none)
  Bt._active = true
  local PM = require("src.ui.game3.party_menu")
  PM.show(s2.party, nil, { session = s, mode = "battle_switch", battle = true, activeSlot = 1,
                           validate = function() return nil end, onSelect = function() end, onClose = function() end })
  local PS = Tm.isOpen() and Tm.state().win.state.party
  T.check(PS and PS.cards[1].atkK == 4 and PS.cards[2].defK == 2, "a battle's switch: the matchups on the cards")
  T.check(pcall(pframe, 5), "and they draw")
  K.setTextScale(1.3)
  T.check(pcall(pframe, 5), "at 130%")
  K.setTextScale(1)
  PM.close()
  if Tm.isOpen() then pframe(1, "b") end
  PM.show(s2.party, nil, { session = s, onClose = function() end })
  PS = Tm.isOpen() and Tm.state().win.state.party
  T.check(PS and PS.cards[1].atkK == nil, "the field's Pokémon menu: no matchups")
  PM.close()
  if Tm.isOpen() then pframe(1, "b") end
  Bt._st, Bt._active = st0, active0
end

-- ------- a Pokémon shown once (R-Bay's, the GTS's, a Hall of Fame team's) is let go: Boxes' preview and summary
-- caches are weak by the Pokémon, and a page pointing back at its own key kept it for the session (AUDIT_TODO S6)
do
  local Bx, Tw = X._test.bx, X._test.i18n
  local src = s.party and s.party[1]
  if Bx and src then
    local probe = setmetatable({}, { __mode = "k" })
    local m = {}
    for k, v in pairs(src) do m[k] = v end
    probe[m] = true
    local info = Bx.info(m, Tw)
    local page = Bx.summary and Bx.summary(s, m, Tw)
    T.check(info ~= nil and (page == nil or page.mon == m), "a page still knows its Pokémon while it's about")
    m, info, page = nil, nil, nil
    collectgarbage("collect")
    collectgarbage("collect")
    T.check(next(probe) == nil, "a Pokémon shown once is let go once nothing else holds it")
  else
    T.check(false, "a Pokémon to show (Boxes' model " .. tostring(Bx) .. ", party " .. tostring(src) .. ")")
  end
end

-- ------- the trainer card (src/trainercard.lua): START's TRAINER CARD, ours full screen; its pages turn; B closes
do
  local TC = require("src.ui.game3.trainer_card")
  T.check(TC.__woobOsCard ~= nil, "the trainer card: wrapped")
  local closedC = 0
  s.gameStats = { [5] = 1234, [7] = 40, [11] = 12 }
  TC.show({ session = s, onClose = function() closedC = closedC + 1 end })
  T.check(Tm.isOpen() and Tm.state().ctx.app == "trainercard" and not TC.open, "TRAINER CARD: ours, full screen")
  local cs = Tm.state().win.state
  local card = Tm.state().ctx.menu
  T.check(card and card.name == "WOS" and card.idText and #card.sets == 1 and #card.sets[1].badges == 8,
          "its card: the name, the ID, eight badges")
  T.check(card.party and #card.party == 3, "the party on it (" .. tostring(card.party and #card.party) .. ")")
  local recN = 0
  for _, r in ipairs(card.records or {}) do if r.value then recN = recN + 1 end end
  T.check(recN >= 3, "the records: the game's own stats (" .. recN .. ")")
  frame(40)
  T.check(not Tm.state().winFailed, "it draws")
  -- (the trainer fills its frame: whole steps only when they keep it near its size -- 1.9 drawn at 1 was half the
  -- frame; AUDIT_TODO S30)
  do
    local Tc = X._test.env.trainerCard
    T.check(Tc and Tc.fill and Tc.fill(1.9) == 1.9 and Tc.fill(2.1) == 2 and Tc.fill(4.4) == 4 and Tc.fill(0.7) == 0.7,
      "the trainer's scale in its frame: never floored to half (1.9 -> " .. tostring(Tc and Tc.fill and Tc.fill(1.9)) .. ")")
    -- (on a high-density screen: a canvas not told otherwise holds 2.75 pixels a unit, as on Android. The trainer's
    -- pixels, 18..44 x 3..61 of 64 x 64, must still be found whole: the Thor showed the hand alone)
    local keep = { G.newCanvas, G.getCanvas, G.newQuad }
    G.getCanvas = noop
    G.newQuad = function(x, y, w, h) return { x, y, w, h } end
    G.newCanvas = function(w, h, o)
      local dpi = o and o.dpiscale or 2.75
      return { newImageData = function()
        return { getPixel = function(_, x, y)
          assert(x < math.floor(w * dpi) and y < math.floor(h * dpi), "a pixel outside the canvas")
          local ux, uy = math.floor(x / dpi), math.floor(y / dpi)
          return 1, 1, 1, (ux >= 18 and ux <= 44 and uy >= 3 and uy <= 61) and 1 or 0
        end, release = noop }
      end, release = noop }
    end
    local box = Tc._trimmed({ getDimensions = function() return 64, 64 end })
    G.newCanvas, G.getCanvas, G.newQuad = keep[1], keep[2], keep[3]
    T.eq(box and table.concat(box, " "), "18 3 27 59", "the trainer found whole on a high-density screen")
  end
  frame(1, "a")
  frame(40)
  T.eq(cs.page, 2, "A: the badges")
  frame(1, "a")
  frame(40)
  T.eq(cs.page, 3, "A: the records")
  frame(1, "left")
  frame(40)
  T.eq(cs.page, 2, "Left: back")
  frame(30)
  local tkb = garbageOf(60)
  T.check(tkb < 0.5, ("the trainer card: next to no garbage (%.3f KB a frame)"):format(tkb))
  K.setTextScale(1.3)
  T.check(pcall(frame, 10), "at 130%")
  K.setTextScale(1)
  frame(1, "b")
  frame(40)
  T.check(not Tm.isOpen() and closedC == 1, "B: closed, the game told once (" .. closedC .. ")")
  -- (the switch off: the game's own)
  run.loader.modOptions.woob_os = { menuTrainerCard = false }
  -- (Ruby / Sapphire's own card needs its art, which a headless run hasn't: only that it isn't ours)
  pcall(TC.show, { session = s, onClose = function() end })
  T.check(not Tm.isOpen(), "Trainer Card off: the game's own")
  pcall(TC.close)
  run.loader.modOptions.woob_os = nil
end

-- ------- choosing a Pokémon for another mod (exports.boxes.pick: Galar Rising's den): our Boxes, nothing changed
do
  local XB, Bx = X.boxes, X._test.bx
  local Pk = require("src.core.game3.pokemon")
  T.check(XB and type(XB.pick) == "function", "exports.boxes.pick")
  local sc = { party = {}, storage = Storage.new(), bag = Bag.new(), money = 0 }
  Party.giveMon(sc, Pk.speciesFromNational(143), 30)
  local st0 = Storage.ensure(s)
  local keep1 = st0.boxes[1].mons[1]
  st0.boxes[1].mons[1] = sc.party[1]
  local boxed = sc.party[1]
  local hp2 = s.party[2].hp
  s.party[2].hp = 0
  local got, closedP, asked = {}, {}, 0
  local function opts()
    return { prompt = "Who goes in slot 1?",
      can = function(mon) asked = asked + 1; if mon.hp == 0 then return false, "Fainted" end return true end,
      onSelect = function(mon) got[#got + 1] = mon end,
      onClose = function(picked) closedP[#closedP + 1] = picked end }
  end
  local partyN, boxN = #s.party, Bx.count(s, 1)
  T.check(XB.pick(s, opts()) == true and XB.isOpen(), "pick: opened")
  T.check(Tm.isOpen() and Tm.state().ctx.app == "storage" and Stack.has(Sh.MAP_ID), "our Boxes, full screen")
  T.check(XB.pick(s, opts()) == false, "a second ask while it's up: no")
  local w = Tm.state().win
  local bs = w.state
  T.check(bs.pick ~= nil and w.title ~= "Boxes", "the window choosing, its own title (" .. tostring(w.title) .. ")")
  frame(40)
  T.check(not Tm.state().winFailed, "it draws")
  local before = asked
  frame(30)
  T.eq(asked, before, "can() asked once a Pokémon, not every frame")
  -- (SELECT changes no mode; START is Jump to Box)
  frame(1, "select")
  T.eq(bs.mode, 1, "SELECT: no modes")
  frame(1, "start")
  T.check(bs.sheet and bs.sheet.kind == "jump", "START: Jump to Box")
  frame(1, "b")
  T.check(bs.sheet == nil, "B: the sheet closed")
  -- (the fainted one: turned down, its reason shown)
  bs.area, bs.pi = "party", 2
  frame(1, "a")
  T.check(bs.sheet and bs.sheet.kind == "pick" and #bs.sheet.rows == 2, "A: Choose / Summary")
  frame(1, "a")
  T.check(Tm.isOpen() and #got == 0 and bs.toast and bs.toast.text == "Fainted", "a fainted one: turned down, why shown")
  -- (Summary: read only)
  bs.area, bs.bi = "box", 1
  frame(1, "a")
  frame(1, "down")
  frame(1, "a")
  T.check(bs.sum ~= nil, "Summary: ours")
  frame(20)
  frame(1, "b")
  T.check(bs.sum == nil, "B: back to the box")
  local kb = garbageOf(60)
  T.check(kb < 0.5, ("choosing: next to no garbage (%.3f KB a frame)"):format(kb))
  K.setTextScale(1.3)
  T.check(pcall(frame, 10), "at 130%")
  K.setTextScale(1)
  -- (the boxed Snorlax chosen)
  frame(1, "a")
  frame(1, "a")
  T.check(not Tm.isOpen() and not XB.isOpen(), "Choose: closed")
  T.check(#got == 1 and got[1] == boxed, "the boxed one handed over")
  T.check(#closedP == 1 and closedP[1] == true, "onClose(true), once")
  T.check(#s.party == partyN and Bx.count(s, 1) == boxN and st0.boxes[1].mons[1] == boxed, "nothing moved")
  -- (B: closed with nothing)
  T.check(XB.pick(s, opts()) == true, "pick again")
  frame(10)
  frame(1, "b")
  frame(10)
  T.check(not Tm.isOpen() and #closedP == 2 and closedP[2] == false and #got == 1, "B: closed, onClose(false)")
  -- (party = false: the boxes alone, as the game's Withdraw)
  local o2 = opts()
  o2.party = false
  T.check(XB.pick(s, o2) == true, "pick, the boxes alone")
  local bs2 = Tm.state().win.state
  frame(20)
  T.check(bs2.noParty and bs2.geo.partyW == 0, "no party column")
  bs2.area, bs2.bi = "box", 1
  frame(1, "left")
  T.eq(bs2.area, "box", "Left from the box's edge: stays in the box")
  Tm.state().win.tap(Tm.state().win.A.PARTY + 1)
  T.check(bs2.area == "box" and bs2.sheet == nil, "a party tap: nothing")
  frame(1, "a")
  frame(1, "a")
  T.check(not Tm.isOpen() and got[#got] == boxed, "the boxed one chosen")
  -- (the Desktop off: the caller's own)
  run.loader.modOptions.woob_os = { desktop = false }
  T.check(XB.pick(s, opts()) == false and not Tm.isOpen(), "Desktop off: no")
  run.loader.modOptions.woob_os = nil
  s.party[2].hp = hp2
  st0.boxes[1].mons[1] = keep1
end

-- ------- a soft reset or a quick-load with a modern menu open, the transitions on (a canvas stood in): the layer
-- taken away, ours closes and the game hears back, so its isOpen() lets the field have its input again (AUDIT_TODO C3)
do
  local SMm, PMm = require("src.ui.game3.summary_menu"), require("src.ui.game3.party_menu")
  G.newCanvas = function() return { getDimensions = function() return 480, 320 end } end
  G.getDimensions = function() return 480, 320 end
  Tm._canGrow = nil
  T.check(Tm.canGrow(), "a canvas stood in: the menus grow in")
  -- (reset while it stands)
  local closed = 0
  BM.show(s.bag, { session = s, onClose = function() closed = closed + 1 end })
  frame(20)
  T.check(Tm.isOpen() and not Tm.growing() and BM.isOpen() == true, "the Bag with the transitions: ours, grown in")
  Stack.clear()
  frame(2)
  T.check(not Tm.isOpen() and BM.isOpen() == false, "reset with the Bag open: ours gone, the game's isOpen false again")
  T.eq(closed, 1, "  and the game told it closed, once")
  T.check(not (Mn.isOpen and Mn.isOpen()), "  nothing of ours left open")
  -- (reset while it's on its way out)
  closed = 0
  PMm.show(s.party, s.move_overlay, { session = s, onClose = function() closed = closed + 1 end })
  frame(20)
  frame(1, "b")
  T.check(Tm.isOpen() and Tm.leaving(), "the Pokémon menu: B, on its way out")
  Stack.clear()
  frame(2)
  T.check(not Tm.isOpen() and PMm.isOpen() == false and SMm.isOpen() == false,
          "reset during its exit: gone, the game's isOpen false again")
  T.check(closed <= 1, "  the game told at most once (" .. closed .. ")")
  -- (and the next one still opens)
  BM.show(s.bag, { session = s, onClose = function() closed = closed + 1 end })
  T.check(Tm.isOpen() and BM.isOpen() == true, "the Bag again afterwards: ours")
  frame(20)
  frame(1, "b")
  frame(20)
  T.check(not Tm.isOpen(), "  and B closes it")
  -- (B on the Bag: the game told only once it has shrunk away, and once -- AUDIT_TODO H16)
  closed = 0
  BM.show(s.bag, { session = s, onClose = function() closed = closed + 1 end })
  frame(20)
  frame(1, "b")
  T.check(Tm.isOpen() and Tm.leaving() and closed == 0, "B on the Bag: shrinking away, the game not told yet")
  frame(3)
  T.check(Tm.isOpen() and closed == 0, "  partway: still not")
  frame(20)
  T.check(not Tm.isOpen() and closed == 1 and BM.isOpen() == false, "  gone: told once")
  -- (the same over a battle)
  battleBag()
  bframe(20, nil, true)
  T.check(Tm.isOpen() and not Tm.growing(), "a battle's BAG with the transitions: grown in")
  bframe(1, "b", true)
  T.check(Tm.isOpen() and #used == 0, "  B: on its way out, the battle not told yet")
  -- (fed only while ours is up: a battle told its bag closed stops feeding it)
  for _ = 1, 25 do if Tm.isOpen() then bframe(1, nil, true) end end
  -- (as the game's: onClose(), then onBattleUse(nil))
  T.check(not Tm.isOpen() and #used == 2 and used[1] == "close" and used[2] == "use:nil:nil",
    "  gone: the battle told it closed, once (" .. table.concat(used, ",") .. ")")
  G.newCanvas, G.getDimensions = nil, nil
  Tm._canGrow = nil
end

-- ------- a phone held upright: a narrower page, tall cards, one dragged onto another, the hints hidden by touch
do
  local w0, h0 = VP.width, VP.height
  local env = X._test.env
  VP.width, VP.height = 540, 1200
  s.party = {}
  for _, n in ipairs({ 25, 1, 4, 7 }) do Party.giveMon(s, require("src.core.game3.pokemon").speciesFromNational(n), 20) end
  local Q = open({ session = s })
  pframe(30)
  T.check(Q ~= nil and Q.tall == true and Q.narrow == true, "upright: the tall cards")
  T.check(math.abs(540 / K.sc - 132) < 0.5, ("upright: the page 132 units across (%.1f)"):format(540 / K.sc))
  local a, b, c, d = s.party[1], s.party[2], s.party[3], s.party[4]
  local function at(i) return K.ox + (Q.gx[i] + Q.gw[i] / 2) * K.sc, K.oy + (Q.gy[i] + Q.gh[i] / 2) * K.sc end
  local function finger(phase, x, y, id) Tm.pointer({ phase = phase, id = id or 1, x = x, y = y }) end
  local x1, y1 = at(1)
  local x3, y3 = at(3)
  -- (dragged onto the third: the two trade, no menu opened)
  finger("pressed", x1, y1)
  finger("moved", x1, y1 + 2 * K.sc)
  T.check(Q.drag == nil, "a finger that barely moved: nothing in the hand")
  finger("moved", x1 + 5, (y1 + y3) / 2)
  T.check(Q.drag and Q.drag.i == 1, "dragged: the first in the hand")
  finger("moved", x3, y3)
  T.check(Q.drag and Q.drag.over == 3, "  over the third")
  pframe(3)
  T.eq(K.getFade(), 1, "  drawn, nothing left faded")
  finger("released", x3, y3)
  T.check(s.party[1] == c and s.party[3] == a and s.party[2] == b and s.party[4] == d, "let go: the two traded places")
  T.check(Q.drag == nil and Q.cur == 3 and Q.menu == nil and Q.glide ~= nil, "  chosen where it landed, no menu, sliding there")
  pframe(40)
  T.check(Q.glide == nil, "  and it's over")
  -- (let go over nothing, or with a button: back to its place)
  finger("pressed", x1, y1)
  finger("moved", x3, y3)
  finger("released", 2, 2)
  T.check(s.party[1] == c and s.party[3] == a and Q.drag == nil, "let go off the cards: back in its place")
  pframe(40)
  finger("pressed", x1, y1)
  finger("moved", x3, y3)
  pframe(1, "b")
  T.check(Q.drag == nil and Tm.isOpen(), "B with one in the hand: put back, the menu still open")
  finger("released", x3, y3)
  T.check(s.party[1] == c and s.party[3] == a and Q.menu == nil, "  the finger let go after: nothing")
  -- (a cancelled touch, and a second finger)
  finger("pressed", x1, y1)
  finger("moved", x3, y3)
  finger("cancelled", x3, y3)
  T.check(s.party[1] == c and Q.drag == nil, "a touch taken away: back in its place")
  finger("pressed", x1, y1)
  finger("moved", x3, y3)
  finger("pressed", 5, 5, 2)
  T.check(s.party[1] == c and Q.drag == nil, "a second finger: back in its place")
  finger("released", 5, 5, 2)
  finger("released", x3, y3)
  pframe(40)
  -- (a tap still opens the menu; nothing's dragged under it)
  finger("pressed", x1, y1)
  finger("released", x1, y1)
  T.check(Q.menu ~= nil and Q.view == "menu", "a tap: its menu")
  finger("pressed", x3, y3)
  finger("moved", x1, y1)
  T.check(Q.drag == nil, "  nothing dragged under it")
  finger("released", x1, y1)
  pframe(1, "b")
  pframe(5)
  -- (each switch on the way: SWITCH picking, an item to give, a battle's)
  if Tm.isOpen() then pframe(1, "b") end
  Q = open({ session = s, mode = "give", item = POTION, bag = s.bag })
  if Q then
    pframe(3)
    finger("pressed", x1, y1)
    finger("moved", x3, y3)
    T.check(Q.drag == nil, "giving an item: no dragging")
    finger("released", x3, y3)
    if Tm.isOpen() then Tm.state().ctx.done() end
  end
  Q = open({ session = s })
  pframe(150)
  local kb = garbageOf(60)
  T.check(kb < 0.5, ("upright: next to no garbage (%.3f KB a frame)"):format(kb))
  K.setTextScale(1.3)
  T.check(pcall(pframe, 5), "upright, the text at 130%")
  K.setTextScale(1)
  -- (the hints: their strip the window's while they're hidden)
  local Hk = env.hintKeys
  T.check(Hk ~= nil and type(Hk.touchOnly) == "function", "the hints know who's playing by touch")
  if Hk then
    local J = love.joystick
    love.joystick = { getJoystickCount = function() return 0 end }
    Hk.set("touch")
    pframe(2)
    local tall = Q.gy[6] + Q.gh[6]
    T.check(K.hintsShown() == false, "by touch, no controller: the hints hidden")
    Hk.set("keys")
    pframe(2)
    T.check(K.hintsShown() == true and Q.gy[6] + Q.gh[6] < tall - 10, "a key: shown, the cards given up their strip")
    love.joystick = { getJoystickCount = function() return 1 end }
    Hk.set("touch")
    T.check(K.hintsShown() == true, "a controller connected: shown, whatever was touched")
    love.joystick = J
    Hk.set(nil)
  end
  if Tm.isOpen() then pframe(1, "b") end
  VP.width, VP.height = w0, h0
end

-- ------- a battle's switch: both matchup chips on every card, whatever it holds (a tester's Magneton had none: its
-- held item took the end of the row)
do
  local w0, h0 = VP.width, VP.height
  local Pt, Pk = X._test.env.party, require("src.core.game3.pokemon")
  local PM, Bt = require("src.ui.game3.party_menu"), require("src.core.game3.battle")
  local match0, sprite0, active0 = Pt.matchup, K.sprite3, Bt._active
  s.party = {}
  for _, n in ipairs({ 82, 257, 445, 282, 121, 3 }) do
    local sp = Pk.speciesFromNational(n) or Pk.speciesFromNational(82)
    Party.giveMon(s, sp, 40)
  end
  for _, mon in ipairs(s.party) do mon.heldItem = POTION end
  Pt.matchup = function() return 0.25, 0.25 end   -- (the widest words)
  Bt._active = true
  for _, sz in ipairs({ { 540, 1200 }, { 480, 320 }, { 320, 480 } }) do
    VP.width, VP.height = sz[1], sz[2]
    PM.show(s.party, nil, { session = s, mode = "battle_switch", battle = true, activeSlot = 1,
                            validate = function() return nil end, onSelect = function() end, onClose = function() end })
    local Q = Tm.isOpen() and Tm.state().win.state.party
    T.check(Q ~= nil and Q.cards[1].item ~= nil, sz[1] .. " x " .. sz[2] .. ": the switch, each holding something")
    pframe(60)
    for _, scale in ipairs({ 1, 1.3 }) do
      K.setTextScale(scale)
      pframe(5)
      local chips, out = 0, 0
      K.sprite3 = function(name, x, y, w, h, ...)
        if name == "chipAtk" or name == "chipDef" then
          chips = chips + 1
          for i = 1, Q.n do
            if y >= Q.gy[i] and y < Q.gy[i] + Q.gh[i] and x >= Q.gx[i] and x < Q.gx[i] + Q.gw[i]
              and x + w > Q.gx[i] + Q.gw[i] then out = out + 1 end
          end
        end
        return sprite0(name, x, y, w, h, ...)
      end
      pframe(1)
      K.sprite3 = sprite0
      T.eq(chips, 2 * Q.n, ("%d x %d at %d%%: a sword and a shield on every card"):format(sz[1], sz[2], scale * 100))
      T.eq(out, 0, "  none past its card's edge")
    end
    K.setTextScale(1)
    PM.close()
    if Tm.isOpen() then pframe(1, "b") end
  end
  Pt.matchup, Bt._active = match0, active0
  VP.width, VP.height = w0, h0
end

T.finish("woob_os menus (" .. GAME .. ")")
