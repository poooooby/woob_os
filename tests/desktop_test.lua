-- Standalone: luajit mods/woob_os/tests/desktop_test.lua [game] (from the gen1recomp root; needs
-- that cart imported, FireRed by default).
--
-- The desktop in place of the game's PC menu (src/shell.lua, src/desktop.lua, src/apps.lua): the
-- Pokémon Center PC's menu and the bedroom PC open it, every other way in opens the game's own
-- menu; each app hands the game's script the row the game's own list has for it; logging off
-- (B, then Log Off) hands back 127; the next PC menu after an app skips the boot; the bedroom's
-- Items opens the game's player's PC and comes back; buttons, taps and the wheel drive it; it
-- lays out inside every window shape; and its draw makes next to no garbage.
package.path = "./?.lua;./?/init.lua;" .. package.path

local T = require("tests.modkit")
local GAME = arg[1] or "firered"

-- a clock the test moves, and a LÖVE graphics stand-in (no meshes: the flat fallback)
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
-- (the PC's fade in from the field and the pad's slide take time: off here; desktop_test and pad_test check them)
if X and X._test and X._test.desktop and X._test.desktop.FADE then
  X._test.desktop.FADE.IN = 0
  if X._test.pad and X._test.pad.SLIDE then X._test.pad.SLIDE.IN, X._test.pad.SLIDE.OUT = 0, 0 end
end
local D, Sh, Apps = X._test.desktop, X._test.shell, X._test.apps
local PcMenu = require("src.ui.game3.pc_menu")
local Stack = require("src.ui.game3.stack")
T.check(rawget(PcMenu, "__woobOs") ~= nil, "the PC menu is wrapped")

local VP = { width = 480, height = 320 }
-- (a drawn hit's middle, in the window's units: where a finger goes)
local function hitAt(arg)
  local Kt = X._test.kit
  for _, h in ipairs(Kt.hits) do
    if h.kind == "win" and h.arg == arg then return (h[1] + h[3] / 2 - Kt.ox) / Kt.sc, (h[2] + h[4] / 2 - Kt.oy) / Kt.sc end
  end
end
local function draw(n, step)
  for _ = 1, n or 1 do
    clock = clock + (step or 1 / 60)
    D.draw(G, VP)
  end
end
-- KB a frame the draw makes over n frames: measured twice, the lower kept (a trace LuaJIT compiles
-- in the middle of one lands on the heap once; garbage the draw makes shows in both)
-- (the lowest of four: a one-off -- LuaJIT's traces, a first load -- lands in one measure, not in all four)
local function garbageOf(n, setup)
  local best = math.huge
  for _ = 1, 4 do
    if setup then setup() end
    collectgarbage("collect")
    collectgarbage("stop")
    local kb = collectgarbage("count")
    draw(n)
    best = math.min(best, (collectgarbage("count") - kb) / n)
    collectgarbage("restart")
  end
  return best
end
local function input(press, down)
  local p, d = {}, {}
  for _, k in ipairs(press or {}) do p[k] = true end
  for _, k in ipairs(down or {}) do d[k] = true end
  return { wasPressed = function(_, k) return p[k] == true end, isDown = function(_, k) return d[k] == true end }
end
local function press(k)
  D.input(input({ k }, { k }))
  D.input(input({}, {}))
end
local results = {}
local function openPc(opts)
  opts = opts or {}
  opts.onClose = function(res) results[#results + 1] = res == nil and "nil" or res end
  PcMenu.show(opts)
end
local function last() return results[#results] end
local function ids(list)
  local out = {}
  for _, app in ipairs(list) do out[#out + 1] = app.id end
  return table.concat(out, " ")
end

-- ------- the apps

local rowsAll = { { id = "storage" }, { id = "player" }, { id = "oak" }, { id = "hall" }, { id = "quit" } }
local function ctxWith(mode, rows)
  local ctx = { mode = mode, rows = rows or {} }
  ctx.row = function(id) for i, row in ipairs(ctx.rows) do if row.id == id then return i - 1 end end end
  return ctx
end
T.eq(ids(Apps.list(ctxWith("select", rowsAll))), "storage items map mail gts mart bank auction slots errands challenges news oak hall store settings logoff",
  "a cleared game's PC: every app")
T.eq(ids(Apps.list(ctxWith("select", { { id = "storage" }, { id = "player" }, { id = "quit" } }))),
  "storage items map mail gts mart bank auction slots errands challenges news store settings logoff", "early on: no Oak's PC, no Hall of Fame")
do
  -- (held until yes: the DS games' goods before the story hands out its own)
  local yes, was = false, Apps.byId("mart").available
  Apps.hold({ "mart", "nobody" }, function() return yes end)
  T.check(not ids(Apps.list(ctxWith("bedroom"))):find("mart", 1, true) and Apps.held("mart", {}), "held: not on the PC")
  yes = true
  T.check(not Apps.held("mart", {}) and not Apps.held("mail", {}), "  nor held after")
  T.check(ids(Apps.list(ctxWith("bedroom"))):find("mart", 1, true) ~= nil, "  and there once it may be")
  Apps.byId("mart").available = was
end
T.eq(ids(Apps.list(ctxWith("bedroom"))), "items map mail gts mart bank auction slots errands challenges news store settings logoff", "the bedroom PC: Items, Map, Mail, GTS, Mart, Bank, R-Bay, Slots, Settings")
do
  local c = ctxWith("bedroom")
  c.family = "rse"
  T.eq(ids(Apps.list(c)), "items map mail gts mart bank auction slots errands challenges news decorate store settings logoff", "Ruby / Sapphire / Emerald's bedroom: Decorate too")
end
T.check(not Apps.register({ id = "storage", open = noop }), "an id can't be taken twice")
T.check(not Apps.register({ id = "x" }), "an app needs open()")

-- ------- the Pokémon Center PC

openPc({ startMode = "select" })
T.check(D.isOpen() and Stack.has("woob_os"), "the PC menu opens the desktop, on the UI stack")
local st = D.state()
T.check(D.booting(), "it boots first")
do
  local ses = st.ctx.session or {}
  local who = ses.name or ses.playerName
  T.eq(st.hello, who and who ~= "" and X._test.i18n.f("boot.welcome", who) or nil, "with a welcome by name (" .. tostring(st.hello) .. ")")
  T.check(D.BOOT.HELLO > D.BOOT.FILL and D.BOOT.LOGO - D.BOOT.HELLO > 0.7, "  once the bar is full, long enough to read")
end
press("a")
T.check(D.booting(), "the A that turned it on doesn't skip (still held)")
D.input(input({}, {}))
press("b")
T.check(not D.booting(), "a button skips the boot")
draw(40)
local rows = st.ctx.rows
T.check(#rows >= 3, "the game's own rows (" .. #rows .. ")")
T.eq(st.dock[1] and st.dock[1].id, "storage", "Boxes first in the dock")

-- Boxes: zooms up into its own window (no row to the script)
local before0 = #results
st.focus, st.dockCursor = "dock", 1
press("a")
T.check(st.zoom ~= nil, "Boxes zooms up from its icon")
draw(30)
T.check(D.isOpen() and D.window() ~= nil and D.window().title == "Boxes", "into its window, in the desktop")
T.eq(#results, before0, "and hands the script nothing")
press("b")
T.check(D.window() == nil and st.zoom and st.zoom.back and st.zoom.id == "storage", "B: back into its icon")
draw(30)

-- an app handing the script a row (as Oak's PC does): the PC menu again is the desktop, no boot,
-- the app's icon zooming back
st.ctx.app = "storage"
st.ctx.finish(st.ctx.row("storage"))
T.check(not D.isOpen() and not Stack.has("woob_os"), "a row to the script: the desktop closes")
T.eq(last(), st.ctx.row("storage"), "and the script gets the row (" .. tostring(last()) .. ")")
openPc({ startMode = "select" })
st = D.state()
T.check(D.isOpen() and not D.booting(), "the PC menu again: the desktop, without the boot")
T.check(st.zoom and st.zoom.back and st.zoom.id == "storage", "the app zooms back into its icon")
draw(30)
-- Items: our own window, in the desktop (no row to the script)
local before = #results
st.focus, st.dockCursor = "dock", 2
D.input(input({}, {}))
press("a")
draw(30)
T.check(D.isOpen() and D.window() ~= nil and D.window().title == "Items", "Items opens its window in the desktop")
T.eq(#results, before, "and hands the script nothing")
press("b")
T.check(D.window() == nil and D.isOpen(), "B closes it: the desktop")
T.check(st.zoom and st.zoom.back and st.zoom.id == "items", "and it zooms back into its icon")
draw(30)
st.ctx.logoff()

-- log off: B asks, A logs off -> 127
openPc({ startMode = "select" })
st = D.state()
D.skipBoot()
draw(30)
D.input(input({}, {}))
press("b")
T.eq(st.sheet, "logoff", "B asks to log off")
press("b")
T.eq(st.sheet, nil, "B again: not")
press("b")
press("a")
T.check(not D.isOpen(), "A logs off")
T.eq(last(), 127, "the script gets 127")

-- after logging off, the next PC boots again
openPc({ startMode = "select" })
T.check(D.booting(), "the next PC boots")
st = D.state()
D.skipBoot()
draw(40)

-- the D-pad: the grid, the menu bar, the W menu, About
st.focus, st.cursor = "grid", 1
D.input(input({}, {}))
press("up")
T.eq(st.focus, "menubar", "Up from the grid's top row: the menu bar")
press("a")
T.check(st.menuOpen, "A opens the W menu")
press("a")
T.eq(st.sheet, "about", "its first row: About")
press("a")
T.eq(st.sheet, nil, "A closes it")
press("start")
T.check(st.menuOpen, "START opens the W menu")
press("down")
press("a")
T.eq(st.sheet, "notes", "its second row: Notifications")
press("b")
T.eq(st.sheet, nil, "B closes them")
press("start")
press("down")
press("down")
press("a")
T.eq(st.sheet, "logoff", "its third row: Log Off")
press("b")

-- (the DS themes' line across the chin stops short of the hints: it ran through their words on a 4:3 window)
;(function()
  local Kt, w0, h0, th0 = X._test.kit, VP.width, VP.height, X._test.kit.themeName()
  local realLine, realPrint, lines, words = G.line, G.print, {}, {}
  VP.width, VP.height = 1024, 768
  for _, th in ipairs({ "white", "black" }) do
    Kt.setTheme(th)
    draw(3)
    lines, words = {}, {}
    G.line = function(...)
      if select("#", ...) == 8 then lines[#lines + 1] = { ... } end
      if realLine then return realLine(...) end
    end
    G.print = function(s, x, y, ...)
      words[#words + 1] = { tostring(s), x, y, Kt.width(tostring(s), 5) * Kt.sc }
      if realPrint then return realPrint(s, x, y, ...) end
    end
    draw(1)
    G.line, G.print = realLine, realPrint
    local crossed, near = nil, 0
    for _, l in ipairs(lines) do
      local x0, x1, y0, y1 = math.min(l[1], l[7]), math.max(l[1], l[7]), math.min(l[2], l[8]), math.max(l[2], l[8])
      for _, w in ipairs(words) do
        if w[3] < y1 + 2 * Kt.sc and w[3] + 7 * Kt.sc > y0 then
          near = near + 1
          if w[2] < x1 and w[2] + w[4] > x0 then crossed = w[1] end
        end
      end
    end
    T.check(#lines >= 1 and near >= 1, th .. ": a line on the chin, hints in its row (" .. #lines .. ", " .. near .. ")")
    T.check(crossed == nil, th .. ": not through a hint (" .. tostring(crossed) .. ")")
  end
  VP.width, VP.height = w0, h0
  Kt.setTheme(th0)
  draw(2)
end)()

-- taps: the hit list of the last draw
draw(2)
local function hitOf(kind, arg)
  for _, h in ipairs(st.hit) do
    if h.kind == kind and (arg == nil or h.arg == arg) then return h end
  end
end
local wm = hitOf("wmenu")
T.check(wm ~= nil, "the W can be tapped")
D.tap(wm[1] + 1, wm[2] + 1)
T.check(st.menuOpen, "a tap on the W opens its menu")
draw(1)
local dim = hitOf("dim")
D.tap(dim[1] + 1, dim[2] + 1)
T.check(not st.menuOpen, "a tap beside it closes it")
draw(1)
local pw = hitOf("power")
T.check(pw ~= nil, "the power button can be tapped")
D.tap(pw[1] + 1, pw[2] + 1)
T.eq(st.sheet, "logoff", "the power button asks to log off")
draw(1)
local no = hitOf("no")
D.tap(no[1] + 1, no[2] + 1)
T.eq(st.sheet, nil, "Cancel")
draw(1)
local hall = hitOf("grid")
if hall then
  D.pointer({ id = 1, phase = "pressed", x = hall[1] + 2, y = hall[2] + 2 })
  D.pointer({ id = 1, phase = "released", x = hall[1] + 2, y = hall[2] + 2 })
  local app = st.grid[hall.arg]
  T.check(st.zoom ~= nil or st.sheet == app.id, "a tap on a home-screen icon opens its app (" .. app.id .. ")")
  draw(30)
end
if D.isOpen() then
  st.ctx.logoff()
end

-- ------- the bedroom PC

openPc({ startMode = "player_pc", bedroom = true })
st = D.state()
T.check(D.isOpen() and st.ctx.mode == "bedroom", "the bedroom PC opens the desktop")
local rse = st.ctx.family == "rse"
T.eq(#st.grid + #st.dock, rse and 15 or 14, "with Items, Map, Mail, GTS, Mart, Bank, R-Bay, Slots, Errands, Challenges, News, the App Store, Settings and Log Off" .. (rse and ", Decorate" or ""))
D.skipBoot()
draw(40)
if rse then
  T.check(Apps.byId("decorate").window ~= nil, "Decorate is a window (tested further down)")
  st = D.state()
  draw(30)
end
st.ctx.logoff()
T.check(not D.isOpen(), "Log Off closes it")

-- ------- every other way in: the game's own menu
openPc({ startMode = "storage" })
T.check(not D.isOpen() and PcMenu.isOpen(), "the storage menu stays the game's")
PcMenu.close()
Sh.enabled = function() return false end
openPc({ startMode = "select" })
T.check(not D.isOpen() and PcMenu.isOpen(), "with the Desktop option off: the game's PC menu")
PcMenu.close()
Sh.enabled = function() return true end

-- ------- the game's lines before its PC menu: skipped (the boot does their job)
do
  local CacheBlob = require("src.import.CacheBlob")
  local rel = "data/generated/gba/scripts/scripts.lua"
  local f = io.open(GAME .. "/" .. rel, "rb")
  local S = f and CacheBlob.decode(rel, f:read("*a"))
  if f then f:close() end
  if type(S) == "string" then S = assert(loadstring(S))() end
  T.check(type(S) == "table", "the game's scripts")
  local vm = { scripts = S or {}, ctx = { pc = {} } }
  local function walk()
    local skipped, menus = {}, 0
    for key, list in pairs(vm.scripts) do
      for i, row in ipairs(list) do
        vm.ctx.pc.listKey, vm.ctx.pc.index = key, i + 1
        if Sh.skips(vm, row.op, row) then skipped[#skipped + 1] = { key = key, i = i, op = row.op } end
        if row.op == "special" then
          local name = require("src.core.game3.scripting.natives").specialName(row.id)
          if name == "CreatePCMenu" or name == "ScriptMenu_CreatePCMultichoice" or name == "BedroomPC" then
            menus = menus + 1
          end
        end
      end
    end
    return skipped, menus
  end
  local skipped, menus = walk()
  local by = { message = 0, waitmessage = 0, callstd = 0 }
  for _, s in ipairs(skipped) do by[s.op] = (by[s.op] or 0) + 1 end
  T.check(menus >= 2, "the PC menus in the scripts (" .. menus .. ")")
  T.check(by.callstd >= 2, "the boot lines skipped (" .. by.callstd .. ": Center and bedroom)")
  T.check(by.message >= 1 and by.message == by.waitmessage, "the menu's prompt skipped (" .. by.message .. ")")
  T.eq(#skipped, by.message + by.waitmessage + by.callstd, "and nothing else")
  -- through the hook: skipped (no vanilla call); with the Desktop option off, the game's
  local Runtime = require("src.mods.Runtime")
  local s1 = skipped[1]
  local row = vm.scripts[s1.key][s1.i]
  vm.ctx.pc.listKey, vm.ctx.pc.index = s1.key, s1.i + 1
  local ran = false
  local function vanilla() ran = true; return false end
  Runtime.call("script.command", vanilla, { runner = vm }, row.op, row)
  T.check(not ran, "the hook skips it")
  Sh.enabled = function() return false end
  Runtime.call("script.command", vanilla, { runner = vm }, row.op, row)
  T.check(ran, "with the Desktop option off: the game's line")
  Sh.enabled = function() return true end
end

-- ------- the boot bar: full before the reveal
T.check(D.bootFill(0.4) > 0.5, ("quick at first (%.2f at 0.4 s)"):format(D.bootFill(0.4)))
T.eq(D.bootFill(D.BOOT.LOGO - 0.2), 1, "full before the reveal")
T.eq(D.bootFill(D.BOOT.LOGO), 1, "and through it")

-- ------- window shapes
openPc({ startMode = "select" })
st = D.state()
D.skipBoot()
local shapes = { { "3:2", 480, 320 }, { "16:9", 1280, 720 }, { "21:9", 1680, 720 }, { "4:3", 1024, 768 },
                 { "phone upright", 390, 844 }, { "tablet upright", 768, 1024 }, { "tiny", 240, 160 } }
for _, shape in ipairs(shapes) do
  VP.width, VP.height = shape[2], shape[3]
  draw(30)
  local L = st.layout
  T.check(L.cols >= 2 and L.rows >= 1, shape[1] .. ": a grid of " .. L.cols .. " x " .. L.rows)
  local inside = true
  for _, h in ipairs(st.hit) do
    if h[1] < -0.5 or h[2] < -0.5 or h[1] + h[3] > shape[2] + 0.5 or h[2] + h[4] > shape[3] + 0.5 then
      inside = false
    end
  end
  T.check(inside, shape[1] .. ": everything to tap is inside the window")
  T.eq(L.portrait, shape[3] > shape[2] * 1.15 or (shape[2] / shape[3] < 1.15), shape[1] .. ": "
    .. (L.portrait and "portrait" or "landscape"))
  -- the shelf under the monitor: inside the page, the pad in its middle, the monitor on it
  local sh, lip, pb = L.shelf, L.lip, L.pad
  T.check(sh and lip and pb and lip[2] + lip[4] <= L.ph + 0.01 and pb[1] >= 0 and pb[1] + pb[3] <= L.pw
    and math.abs(pb[1] + pb[3] / 2 - L.pw / 2) < 0.01 and L.body[2] + L.body[4] <= L.ph - D.SHELF.h + 2
    and L.body[2] + L.body[4] > sh[2], shape[1] .. ": the shelf under the monitor, the pad in its middle")
  local foot = L.body[2] + L.body[4]
  T.check(pb[2] > foot and pb[2] + pb[4] < lip[2]
    and math.abs((pb[2] - foot) - (lip[2] - pb[2] - pb[4])) < 0.01,
    shape[1] .. ": the pad clear of the monitor and the shelf's front edge, centred between them")
  if not L.portrait then
    T.check(math.abs(L.screen[4] - 124) < 1e-6, shape[1] .. ": the screen as tall as ever (units)")
  end
end
VP.width, VP.height = 480, 320

-- pages: more apps than fit
for i = 1, 14 do
  Apps.register({ id = "test" .. i, label = "Test " .. i, glyph = "gear", order = 60, open = noop })
end
st.ctx.logoff()
openPc({ startMode = "select" })
st = D.state()
D.skipBoot()
draw(30)
T.check(#st.grid > st.perPage, "more apps than one page (" .. #st.grid .. " for " .. st.perPage .. ")")
D.input(input({}, {}))
press("r")
T.eq(st.page, 2, "R: the next page")
D.wheel(1)
T.eq(st.page, 1, "the wheel: back")
local grid1 = hitOf("grid")
D.pointer({ id = 2, phase = "pressed", x = grid1[1] + 5, y = grid1[2] + 5 })
D.pointer({ id = 2, phase = "moved", x = grid1[1] - 80, y = grid1[2] + 5 })
D.pointer({ id = 2, phase = "released", x = grid1[1] - 80, y = grid1[2] + 5 })
T.eq(st.page, 2, "a swipe: the next page")
T.check(st.zoom == nil, "and opens nothing")

-- ------- the item model (the engine's own Storage / Bag)
st.ctx.logoff()
local Inv, Mb = X._test.inv, X._test.mb
local Storage, Bag = require("src.core.game3.storage"), require("src.core.game3.bag")
local ItemsData, Mail = require("src.core.game3.items_data"), require("src.core.game3.mail")
local POTION = 13
local function newSession()
  local s = { name = "WOS", bag = Bag.new(), storage = Storage.new(), party = {} }
  s.storage.items = { { id = POTION, qty = 5 } }
  ItemsData.ensureModel(s)
  return s
end
local s = newSession()
local plain, keyItem = {}, nil
for id = 1, 400 do
  local info = ItemsData.info(id)
  if info and info.name and info.name ~= "" and not Mail.isMailItem(id) then
    if info.pocket == "ITEMS" and (tonumber(info.importance) or 0) == 0 and id ~= POTION then plain[#plain + 1] = id end
    if not keyItem and info.pocket == "KEY_ITEMS" and (tonumber(info.importance) or 0) ~= 0 then keyItem = id end
  end
end
T.check(#plain > 50 and keyItem ~= nil, "plain items and a key item to test with (" .. #plain .. ", " .. tostring(keyItem) .. ")")
T.eq(Inv.pockets(s)[1].id, "ITEMS", "the Bag's pockets, Items first")
T.eq(Inv.pcRows(s)[1].qty, 5, "the PC's rows")
T.check(Inv.withdraw(s, 1, 2), "withdraw 2")
T.eq(Storage.ensure(s).items[1].qty, 3, "the PC keeps 3")
T.eq(Bag.get(s.bag, POTION), 2, "the Bag has 2")
T.check(Inv.withdraw(s, 1, 3), "withdraw the rest")
T.eq(#Storage.ensure(s).items, 0, "the PC's row is gone")
T.check(Inv.deposit(s, "ITEMS", 1, 5), "deposit all 5 back")
T.eq(Storage.ensure(s).items[1] and Storage.ensure(s).items[1].qty, 5, "the PC has 5 again")
T.eq(Bag.get(s.bag, POTION), 0, "the Bag none")
-- a full PC refuses, and nothing moves
local _, cap = Inv.pcCount(s)
for i = 1, cap - 1 do Storage.ensure(s).items[#Storage.ensure(s).items + 1] = { id = plain[i], qty = 1 } end
Bag.add(s.bag, plain[cap], 2)
local ok, why = Inv.deposit(s, "ITEMS", 1, 2)
T.check(not ok and why == "pc_full", "a full PC refuses (" .. tostring(why) .. ")")
T.eq(Bag.get(s.bag, plain[cap]), 2, "and the Bag keeps them")
-- an important item stays in the Bag, and can't be tossed
s = newSession()
Bag.add(s.bag, keyItem, 1)
local pocketRows = Inv.bagRows(s, "KEY_ITEMS")
ok, why = Inv.deposit(s, "KEY_ITEMS", 1, 1)
T.check(#pocketRows == 1 and not ok and why == "important", "an important item stays in the Bag (" .. tostring(why) .. ")")
Storage.ensure(s).items[2] = { id = keyItem, qty = 1 }
ok, why = Inv.toss(s, 2, 1)
T.check(not ok and why == "important", "and can't be tossed from the PC")
T.check(Inv.toss(s, 1, 2) and Storage.ensure(s).items[1].qty == 3, "a Potion can (5 -> 3)")
-- a full Bag refuses a withdrawal
s = newSession()
local n = 0
for _, id in ipairs(plain) do
  if not Bag.canAdd(s.bag, id, 1) then break end
  Bag.add(s.bag, id, 1)
  n = n + 1
end
T.check(not Bag.canAdd(s.bag, POTION, 1), "the Bag's Items pocket filled (" .. n .. ")")
ok, why = Inv.withdraw(s, 1, 1)
T.check(not ok and why == "bag_full", "a full Bag refuses (" .. tostring(why) .. ")")
T.eq(Storage.ensure(s).items[1].qty, 5, "and the PC keeps them")
-- sort
s = newSession()
Storage.ensure(s).items = { { id = plain[3], qty = 1 }, { id = POTION, qty = 1 }, { id = plain[1], qty = 1 } }
Inv.sort(s, "name")
local names = {}
for i, e in ipairs(Storage.ensure(s).items) do names[i] = ItemsData.displayName(e.id):lower() end
T.check(names[1] <= names[2] and names[2] <= names[3], "sorted by name (" .. table.concat(names, ", ") .. ")")
-- sort a Bag pocket: by name, by type (the items' numbers); the pockets the game keeps in order stay
do
  s = newSession()
  for _, id in ipairs({ plain[3], POTION, plain[1], plain[2] }) do Bag.add(s.bag, id, 1) end
  local function order(key)
    local out = {}
    for i, r in ipairs(Inv.bagRows(s, "ITEMS")) do out[i] = key == "name" and r.name:lower() or ItemsData.toNumericId(r.id) end
    return out
  end
  T.check(Inv.sortPocket(s, "ITEMS", "name"), "the Items pocket: sorted")
  local byName = order("name")
  T.check(byName[1] <= byName[2] and byName[2] <= byName[3] and byName[3] <= byName[4],
    "the Bag by name (" .. table.concat(byName, ", ") .. ")")
  T.check(Inv.sortPocket(s, "ITEMS", "type"), "and by type")
  local byNum = order("type")
  T.check(byNum[1] < byNum[2] and byNum[2] < byNum[3] and byNum[3] < byNum[4],
    "the Bag by type: the items' numbers (" .. table.concat(byNum, ", ") .. ")")
  T.eq(Bag.get(s.bag, POTION), 1, "(nothing lost)")
  local okT, whyT = Inv.sortPocket(s, "TM_CASE", "name")
  T.check(not okT and whyT == "fixed", "the TM Case keeps the game's order (" .. tostring(whyT) .. ")")
end

-- ------- the mail model (the engine's own pool)
s = newSession()
local pool = Mail.pool(s)
local function letter(slot, item, from)
  local rec = pool[slot]
  Mail.clear(rec)
  rec.itemId, rec.playerName, rec.species = item, from, 25
  return rec
end
letter(9, 121, "MOM")
letter(12, 122, "DAD")
local pika = { species = 25, item = 0 }
local busy = { species = 1, item = POTION }
s.party = { pika, busy }
local inbox = Mb.inbox(s)
T.eq(#inbox, 2, "the inbox: the PC's two mails")
T.check(inbox[1].slot == 7 and inbox[2].slot == 8, "packed to the front")
T.eq(inbox[1].from, "MOM", "first to last")
ok = Mb.toBag(s, inbox[1])
T.check(ok and Bag.get(s.bag, 121) == 1, "to the Bag: the stationery as an item")
T.eq(#Mb.inbox(s), 1, "and the mail gone from the inbox")
inbox = Mb.inbox(s)
ok, why = Mb.give(s, inbox[1], busy)
T.check(not ok and why == "holding", "a Pokémon holding an item can't take it")
T.check(Mb.give(s, inbox[1], pika), "give it to Pikachu")
T.check(pika.item == 122 and Mail.monHasMail(pika), "Pikachu holds it")
T.eq(#Mb.inbox(s), 0, "the inbox is empty")
local held = Mb.held(s)
T.eq(#held, 1, "the Held folder has it")
T.eq(held[1].from, "DAD", "with its message")
T.check(Mb.take(s, held[1]) and (pika.item or 0) == 0, "Take: back into the inbox")
T.eq(#Mb.inbox(s), 1, "the inbox has it again")
for i = 8, 16 do letter(i, 121, "X") end
T.check(Mail.giveMailToMon2(s, pika, Mail.copy(pool[7])) ~= Mail.MAIL_NONE, "(Pikachu holds another)")
ok, why = Mb.take(s, Mb.held(s)[1])
T.check(not ok and why == "box_full", "a full mailbox refuses (" .. tostring(why) .. ")")

-- ------- the windows over a session: buttons move items, the mail reads
s = newSession()
openPc({ startMode = "select", session = s })
st = D.state()
D.skipBoot()
draw(30)
st.focus, st.dockCursor = "dock", 2
T.eq(select(4, D.padState()), 0, "the shelf's pad: dark on the home screen")
D.input(input({}, {}))
press("a")
draw(30)
local IW = D.window()
T.check(IW and IW.title == "Items", "Items over a session")
draw(20)
T.check(select(4, D.padState()) > 0.99, "the pad lights up with Items open")
do
  local party0 = s.party
  s.party = { { species = 25 }, { speciesId = 1 }, { species = 0 } }
  draw(70)
  T.eq(st.balls, 2, "the party read for the pad's Poké Ball (" .. tostring(st.balls) .. " Pokémon)")
  T.eq(D.ballState(), "off", "Items holds no Pokémon: no ball on the pad")
  s.party = party0
end
press("a")
T.check(IW.state.step and IW.state.step.qty == 5, "A on 5 Potions: how many (all to start)")
press("down")
T.eq(IW.state.step.qty, 1, "Down: ten fewer (no fewer than one)")
press("up")
T.eq(IW.state.step.qty, 5, "Up: ten more (no more than there are)")
press("left")
T.eq(IW.state.step.qty, 4, "Left: one fewer")
press("a")
T.eq(Bag.get(s.bag, POTION), 4, "A: 4 to the Bag")
T.eq(Storage.ensure(s).items[1].qty, 1, "1 left in the PC")
do
  local n, dir, id = D.padState()
  T.check(n == 1 and dir == "in" and id == POTION, "the Potion digitizes in on the pad (" .. tostring(dir) .. ")")
end
press("left")
T.eq(IW.state.focus, "bag", "Left: the Bag")
press("select")
T.eq(Bag.get(s.bag, POTION), 0, "SELECT: the whole stack to the PC")
T.eq(Storage.ensure(s).items[1].qty, 5, "5 in the PC again")
do
  local n, dir = D.padState()
  T.check(n == 2 and dir == "in", "going to the PC waits for the one coming in")
  draw(80)
  local n2, dir2, id2 = D.padState()
  T.check(n2 == 1 and dir2 == "out" and id2 == POTION, "then the Potion digitizes away (" .. tostring(dir2) .. ")")
  -- (a second move the same way while one waits: the last one chosen is shown)
  D.padTransfer(POTION, "in")
  D.padTransfer(13, "in")
  local n3 = D.padState()
  T.eq(n3, 2, "one waiting, the last one chosen")
  T.eq(st.padQ[2].id, 13, "(its item)")
  st.padN = 1
end
press("start")
T.check(IW.state.menu ~= nil, "START: the menu")
press("b")
T.check(IW.state.menu == nil and D.window() == IW, "B: the menu closes, the window stays")
-- the Bag's own sort: START on the Bag, Sort by Name, then the Bag's Sort button
do
  for _, id in ipairs({ plain[3], plain[1], plain[2] }) do Bag.add(s.bag, id, 1) end
  IW.refresh()
  press("left")
  T.eq(IW.state.focus, "bag", "(the Bag in focus)")
  press("start")
  T.check(IW.state.menu and IW.state.menu.pane == "bag" and #IW.state.menu.list == 2, "START on the Bag: the Bag's sort menu")
  draw(2)
  press("a")
  local rows = IW.state.bag.rows
  local sorted = #rows >= 3
  for i = 2, #rows do sorted = sorted and rows[i - 1].name:lower() <= rows[i].name:lower() end
  T.check(IW.state.menu == nil and sorted, "Sort by Name: the pocket in order (" .. #rows .. ")")
  IW.tap(2031)
  T.check(IW.state.menu and IW.state.menu.pane == "bag", "the Bag's Sort button: its menu")
  IW.tap(2021)
  rows = IW.state.bag.rows
  sorted = #rows >= 3
  for i = 2, #rows do sorted = sorted and ItemsData.toNumericId(rows[i - 1].id) <= ItemsData.toNumericId(rows[i].id) end
  T.check(sorted, "Sort by Type: by the items' numbers")
  IW.tap(2030)
  T.check(IW.state.menu and IW.state.menu.pane == "pc" and IW.state.focus == "pc", "the PC's Sort: the PC's menu")
  press("b")
end
draw(30)
local perW = garbageOf(120)
T.check(perW < 0.3, ("the Items window draws next to no garbage (%.3f KB a frame)"):format(perW))
T.eq(D.padState(), 0, "the pad's effects play out")
-- an effect on its own, warm, measured as it plays (each pass a new one)
local perP = garbageOf(60, function()
  draw(120)
  D.padTransfer(POTION, "out")
  draw(2)
end)
T.check(perP < 0.3, ("an item crossing the pad makes next to no garbage (%.3f KB a frame)"):format(perP))
-- (the Retro themes: the console in place of the monitor, the lift in place of the beam -- the same queue and
-- timings, nothing made per frame either)
for _, th in ipairs({ "retro", "retroDark" }) do
  X._test.kit.setTheme(th)
  local okR = pcall(draw, 4)
  T.check(okR and not D.state().winFailed and X._test.kit.retro(), th .. ": the console and the window draw")
  for _, dir in ipairs({ "out", "in" }) do
    local perL = garbageOf(60, function()
      draw(120)
      D.padTransfer(POTION, dir)
      draw(2)
    end)
    T.check(perL < 0.3, ("%s: an item on the lift (%s) makes next to no garbage (%.3f KB a frame)"):format(th, dir, perL))
  end
  draw(160)
  T.eq(D.padState(), 0, th .. ": the lift's effects play out")
end
-- (HeartGold, SoulSilver, White and Black: their own casing round the same screen)
for _, th in ipairs({ "heartGold", "soulSilver", "white", "black" }) do
  X._test.kit.setTheme(th)
  local okS, errS = pcall(draw, 40)
  T.check(okS and not D.state().winFailed and not X._test.kit.retro() and X._test.kit.shape() ~= nil, th .. ": the monitor and the window draw "
    .. tostring(errS))
  local perS = garbageOf(60, function() draw(60) end)
  T.check(perS < 0.3, ("%s: next to no garbage (%.3f KB a frame)"):format(th, perS))
end
X._test.kit.setTheme("light")
for _, shape in ipairs({ { 480, 320 }, { 320, 480 }, { 900, 320 } }) do
  VP.width, VP.height = shape[1], shape[2]
  draw(2)
  T.check(not D.state().winFailed, "the Items window draws " .. shape[1] .. "x" .. shape[2])
end
VP.width, VP.height = 480, 320
press("b")
T.check(D.window() == nil, "B closes Items")
draw(30)
pool = Mail.pool(s)
letter(7, 121, "MOM")
st.focus, st.dockCursor = "dock", 3
D.input(input({}, {}))
press("a")
draw(30)
local MW = D.window()
T.check(MW and MW.title == "Mail", "Mail over a session")
T.eq(#MW.state.inbox, 1, "its inbox")
press("a")
T.eq(MW.state.focus, "reader", "A opens the mail")
-- (opened beside the list, then turned upright: the open mail is the one shown, as A acts on it -- AUDIT_TODO S5)
T.check(not MW.state.reading, "(landscape: the mail beside the list)")
VP.width, VP.height = 320, 480
draw(2)
T.check(MW.state.reading, "turned upright: the open mail is shown, not the list")
VP.width, VP.height = 480, 320
draw(2)
T.check(not MW.state.reading and MW.state.focus == "reader", "turned back: beside the list again, still open")
draw(10)
press("a")
T.eq(MW.state.sheet, "bag", "Move to Bag asks first")
press("left")
press("a")
T.eq(Bag.get(s.bag, 121), 1, "yes: the stationery to the Bag")
T.eq(#MW.state.inbox, 0, "and the inbox is empty")
for _, shape in ipairs({ { 480, 320 }, { 320, 480 } }) do
  VP.width, VP.height = shape[1], shape[2]
  draw(2)
  T.check(not D.state().winFailed, "the Mail window draws " .. shape[1] .. "x" .. shape[2])
end
VP.width, VP.height = 480, 320
press("b")
T.check(D.window() == nil, "B closes Mail")
draw(30)

-- ------- the Mart: the stock by badges, buying, selling (src/mart.lua), then its window
local Mt = X._test.mart
do
  local tabs = Mt.tabs()
  T.eq(#tabs, 4, "the Mart's four tabs")
  T.check(tabs[1].rows[1].id == 4 and tabs[1].rows[1].price == 200, "Poké Balls first, at the game's price")
  local priced = true
  for _, t in ipairs(tabs) do for _, r in ipairs(t.rows) do priced = priced and r.price > 0 end end
  T.check(priced, "everything on sale has a price")
end
local ms = newSession()
ms.money = 5000
ok, why = Mt.buy(ms, 3, 1, 0)
T.check(not ok and why == "badges" and ms.money == 5000, "no badges: no Great Balls (" .. tostring(why) .. ")")
local great = Mt.price(3)
T.check(Mt.buy(ms, 3, 3, 1) and Bag.get(ms.bag, 3) == 3 and ms.money == 5000 - 3 * great,
  "one badge: three Great Balls into the Bag, paid for")
ms.money = 100
ok, why = Mt.buy(ms, POTION, 1, 0)
T.check(not ok and why == "money" and Bag.get(ms.bag, POTION) == 0 and ms.money == 100,
  "too little money: nothing bought (" .. tostring(why) .. ")")
ms.money = 5000
do
  local okB, bonus = Mt.buy(ms, 4, 10, 0)
  T.check(okB and bonus and Bag.get(ms.bag, 4) == 10 and Bag.get(ms.bag, Mt.PREMIER) == 1 and ms.money == 3000,
    "ten Poké Balls: a Premier Ball thrown in")
end
do
  local fs = newSession()
  fs.money = 5000
  for _, id in ipairs(plain) do
    if not Bag.canAdd(fs.bag, id, 1) then break end
    Bag.add(fs.bag, id, 1)
  end
  ok, why = Mt.buy(fs, POTION, 1, 0)
  T.check(not ok and why == "bag_full" and fs.money == 5000, "a full Bag: nothing bought (" .. tostring(why) .. ")")
end
ms.money = 0
Bag.add(ms.bag, POTION, 3)
do
  local okS, earned = Mt.sell(ms, POTION, 2)
  local half = math.floor(Mt.price(POTION) / 2)
  T.check(okS and earned == 2 * half and Bag.get(ms.bag, POTION) == 1 and ms.money == 2 * half,
    "two Potions sold for half their price (" .. tostring(earned) .. ")")
end
Bag.add(ms.bag, keyItem, 1)
ok, why = Mt.sell(ms, keyItem, 1)
T.check(not ok and why == "cant_sell" and Bag.get(ms.bag, keyItem) == 1, "a key item can't be sold")
ok, why = Mt.sell(ms, POTION, 5)
T.check(not ok and why == "gone", "nor more than there are")
ms.money = 999990
T.check(Mt.sell(ms, POTION, 1) and ms.money == 999999, "the money stops at 999,999")
T.eq(Mt.sellRows(ms, "POKE_BALLS")[1].price, Mt.sellPrice(Mt.sellRows(ms, "POKE_BALLS")[1].id), "the Bag's rows, priced to sell")
-- (a TM to sell: named with its move, as the Bag names it)
do
  local ItemsData = require("src.core.game3.items_data")
  local P = require("src.core.game3.pokemon")
  local tmId
  for id = 289, 346 do if ItemsData.isTm(id) and P.moveFromTmItem(id) then tmId = id break end end
  if tmId then
    local name = Mt.nameOf(tmId)
    local move = tostring(P.moveName(P.moveFromTmItem(tmId)) or "")
    T.check(name:find("^" .. ItemsData.info(tmId).name .. " ") ~= nil and name:lower():find(move:lower(), 1, true) ~= nil,
      "a TM's name with its move (" .. name .. ")")
    Bag.add(ms.bag, tmId, 1)
    local shown
    for _, r in ipairs(Mt.sellRows(ms, "TM_CASE")) do if r.id == tmId then shown = r.name end end
    T.eq(shown, name, "the sell list names the TM with its move")
    -- (the Items window: the Bag's side and the PC's)
    local inv = X._test.inv
    local bagName, pcName
    for _, r in ipairs(inv.bagRows(ms, "TM_CASE")) do if r.id == tmId then bagName = r.name end end
    T.eq(bagName, name, "the Items window's Bag names the TM with its move")
    local Storage = require("src.core.game3.storage")
    local stor = Storage.ensure(ms)
    stor.items[#stor.items + 1] = { id = tmId, qty = 1 }
    for _, r in ipairs(inv.pcRows(ms)) do if r.id == tmId then pcName = r.name end end
    T.eq(pcName, name, "and the PC's side")
    stor.items[#stor.items] = nil
    T.eq(Mt.nameOf(POTION), "Potion", "anything else: its own name, in a name's case")
  else
    T.check(false, "a TM in the game's items")
  end
end

-- the window: a locked item, a purchase onto the pad, a sale off it
s.money = 10000
do
  local at
  for i, app in ipairs(st.grid) do if app.id == "mart" then at = i end end
  T.check(at ~= nil, "Mart on the home screen")
  D.launch("grid", at)
end
draw(30)
local MartW = D.window()
T.check(MartW and MartW.title == "Mart", "the Mart opens")
local ms2 = MartW.state
T.check(ms2.say and ms2.say.text ~= "" and not ms2.say.bad, "the clerk greets you (" .. tostring(ms2.say and ms2.say.key) .. ")")
T.eq(Mt.seen(), ms2.badges, "the clerk remembers the Badges seen")
ms2.badges = 0
T.eq(ms2.rows[1].id, 4, "Poké Balls first")
press("down")
press("a")
T.check(ms2.focus == "list" and ms2.say and ms2.say.bad and ms2.say.key == "mart.say.badgesOne",
  "a Great Ball with no badges: the clerk says why not, not how many")
ms2.badges = 8
press("a")
T.eq(ms2.focus, "step", "with the badges: how many")
press("right")
press("right")
press("up")
press("down")
T.eq(ms2.qty, 3, "Right twice: three (Up ten, Down ten)")
local before = Bag.get(s.bag, 3)
press("a")
T.check(Bag.get(s.bag, 3) == before + 3 and s.money == 10000 - 3 * great, "A: three Great Balls bought")
T.check(ms2.say and not ms2.say.bad and ms2.mood == "hop" and ms2.coins and ms2.fly and ms2.fly.id == 3 and ms2.fly.n == 3,
  "the clerk has a word for it, coins and three Great Balls fly (" .. tostring(ms2.say and ms2.say.key) .. ")")
T.eq(ms2.lastTotal, 3 * great, "the till shows what it came to")
do
  local n, dir, id = D.padState()
  T.check(n >= 1 and dir == "in" and id == 3, "they appear on the pad (" .. tostring(dir) .. ")")
end
T.eq(ms2.focus, "list", "back in the list")
press("start")
T.eq(ms2.mode, "sell", "START: Sell")
T.eq(ms2.say.key, "mart.say.toSell", "the clerk asks what you've got")
for i, p in ipairs(ms2.pockets) do if p.id == "POKE_BALLS" then ms2.sellTab = i end end
MartW.refresh()
for i, r in ipairs(ms2.rows) do if r.id == 3 then ms2.cursor = i end end
MartW.refresh()
press("a")
press("a")
T.eq(Bag.get(s.bag, 3), before + 2, "a Great Ball sold")
T.eq(s.money, 10000 - 3 * great + math.floor(great / 2), "for half its price")
T.check(ms2.say.key == "mart.say.sell1" or ms2.say.key == "mart.say.sell2", "the clerk thanks you (" .. ms2.say.key .. ")")
T.check(ms2.coins and ms2.coins.out and ms2.fly and ms2.fly.sell, "the coins come back out of the till, the Great Ball goes over")
draw(90)
do
  local n, dir = D.padState()
  T.check(n >= 1 and dir == "out", "it leaves off the pad (" .. tostring(dir) .. ")")
end
press("start")
draw(30)
-- (short of money: the clerk says so, naming the Bank when it holds the rest)
do
  local Bk = X._test.bank
  local keep = s.money
  s.money = 5000
  T.check(Bk.deposit(s, 5000), "money in the Bank")
  ms2.cursor, ms2.badges = 1, 8
  MartW.refresh()
  press("a")
  press("a")
  T.check(ms2.say.bad and ms2.say.key == "mart.say.shortBank" and ms2.focus == "step",
    "no money on you, some in the Bank: the clerk says to withdraw (" .. ms2.say.key .. ")")
  Bk.withdraw(s, 5000)
  s.money = 0
  local realBal = Bk.balance
  Bk.balance = function() return 0 end
  press("a")
  Bk.balance = realBal
  T.eq(ms2.say.key, "mart.say.short", "and nothing in the Bank: just short")
  press("b")
  s.money = keep
  -- (quiet a while: a tip)
  draw(2)
  ms2.full, ms2.idleAt = true, ms2.idleAt - 100
  D.input(input({}, {}))
  T.check(ms2.say.key:match("^mart%.say%.tip%d$") ~= nil, "quiet a while: the clerk has a tip (" .. ms2.say.key .. ")")
  -- (the clerk, tapped)
  MartW.tap(2013)
  T.check(ms2.say.key:match("^mart%.say%.poke%d$") ~= nil and ms2.mood == "hop", "tapping the clerk")
  -- (by touch: the number tapped for as many as the money buys, as SELECT; - / + held repeating, by tens
  -- after a moment, as Up / Down; a drag still scrolling the list)
  do
    local keepM = s.money
    s.money = 100000
    ms2.mode, ms2.cursor, ms2.focus, ms2.qty, ms2.badges = "buy", 1, "list", 1, 8
    MartW.refresh()
    draw(2)
    MartW.tap(2015)
    T.check(ms2.focus == "step" and ms2.qty > 10, "touch: the number tapped, as many as the money buys (" .. ms2.qty .. ")")
    ms2.qty = 1
    draw(2)
    local px, py = hitAt(2011)
    T.check(px ~= nil and MartW.pointer("pressed", px, py, 1) == false, "+ pressed")
    draw(20)
    T.eq(ms2.qty, 1, "not yet")
    draw(30)
    local mid = ms2.qty
    draw(60)
    T.check(mid > 1 and ms2.qty >= math.min(99, mid + 10), ("held: repeating (%d), then by tens (%d)"):format(mid, ms2.qty))
    T.eq(MartW.pointer("released", px, py, 1), true, "its release no tap as well")
    local q = ms2.qty
    draw(30)
    T.eq(ms2.qty, q, "let go: it stops")
    press("b")
    ms2.top = 0
    local lx, ly = hitAt(1)
    if lx then
      MartW.pointer("pressed", lx, ly, 2)
      MartW.pointer("moved", lx, ly - 30, 2)
      MartW.pointer("released", lx, ly - 30, 2)
      T.check(ms2.top > 0, "a drag still scrolls the list")
    end
    s.money = keepM
  end
  -- (Japanese has no spaces between its words: the bubble's lines still fit)
  local I = X._test.i18n
  I.set("ja")
  ms2.say = { key = "mart.say.shortBank", text = I("mart.say.shortBank"), bad = false, t = 0 }
  ms2.lines = nil
  draw(2)
  local fits = ms2.lines and #ms2.lines.lines >= 2
  for _, l in ipairs(ms2.lines and ms2.lines.lines or {}) do
    fits = fits and X._test.kit.width(l, ms2.lines.size) <= ms2.linesW + 0.01
  end
  T.check(fits, "Japanese in the bubble: " .. (ms2.lines and #ms2.lines.lines or 0) .. " lines, each fitting")
  I.set("en")
  draw(2)
end
-- ♀ / ♂: the fonts have neither, so the kit draws them as marks (R-Bay's and the GTS's NIDORAN♀)
do
  local Kt = X._test.kit
  local f, m, plain = "NIDORAN\226\153\128", "NIDORAN\226\153\130", "NIDORAN"
  T.check(Kt.hasSign(f) and Kt.hasSign(m) and not Kt.hasSign(plain) and not Kt.hasSign("\226\153\160"),
          "the kit tells a name with a sign")
  T.check(Kt.width(f, 5) > Kt.width(plain, 5) and math.abs(Kt.width(f, 5) - Kt.width(m, 5)) < 0.01,
          "a sign takes its own room in a text's width")
  local ok = pcall(function()
    Kt.text(f, 0, 0, 5, Kt.UI.ink)
    Kt.text("Your " .. m .. " sold!", 0, 0, 5, Kt.UI.ink, "center", 80)
    Kt.text(f .. " " .. f .. " " .. f, 0, 0, 5, Kt.UI.ink, "left", 10)
  end)
  T.check(ok, "texts with signs draw: one line, centred, wrapped")
end
-- (what's chosen: a key dark enough for its white words in every theme ; held, its words keep their own ink)
do
  local Kt = X._test.kit
  local was = Kt.themeName()
  local function lum(c)
    local function l(v) v = v / 255 return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
    return 0.2126 * l(c[1]) + 0.7152 * l(c[2]) + 0.0722 * l(c[3])
  end
  local hues = { Kt.UI.accent, { 255, 149, 0 }, { 255, 204, 0 }, { 52, 199, 89 }, { 240, 240, 240 }, { 30, 30, 40 } }
  for _, theme in ipairs(Kt.THEME_LIST) do
    Kt.setTheme(theme)
    local ok = true
    for _, c in ipairs(hues) do ok = ok and 1.05 / (lum(Kt.deep(Kt.accented(c))) + 0.05) >= 3.35 end
    T.check(ok, theme .. ": white reads on a chosen row's key, whatever its colour")
    local b = Kt.R(0, 0, 40, 10)
    T.check(Kt.chosen(b, 3, hues[2], true) == Kt.WHITE and Kt.chosen(b, 3, hues[2], false) == nil
      and Kt.chosen(b, 3, nil, true, "cell") == Kt.WHITE and Kt.chosen(b, 3, nil, false, "card") == nil, theme .. ": chosen and held")
    -- (and the money beside it, in the words' face, which takes a colour as it is)
    local keep, got = Kt.look, nil
    Kt.look = function() return { width = function() return 10 end, word = function(...) got = select(10, ...) return true end } end
    D.purse(1200, 0, 0, 5, { 28, 28, 30 })
    Kt.look = keep
    T.check(got and (Kt.pale() and lum(got) < 0.2 or not Kt.pale() and lum(got) > 0.5), theme .. ": the money in an ink that shows")
  end
  Kt.setTheme(was)
end
-- (headless the cart's font isn't there, and the engine's glyph draw tries loading it again on
-- every call: a stand-in for the Pokédollar sign while measuring; the probe measures the real one)
local FrlgFont = require("src.ui.game3.frlg_font")
local realGlyph = FrlgFont.drawGlyph
FrlgFont.drawGlyph = function() return 7 end
local perM = garbageOf(120)
FrlgFont.drawGlyph = realGlyph
T.check(perM < 0.3, ("the Mart draws next to no garbage (%.3f KB a frame)"):format(perM))
for _, shape in ipairs({ { 480, 320 }, { 320, 480 }, { 900, 320 } }) do
  VP.width, VP.height = shape[1], shape[2]
  draw(2)
  T.check(not D.state().winFailed, "the Mart draws " .. shape[1] .. "x" .. shape[2])
end
VP.width, VP.height = 480, 320
press("b")
T.check(D.window() == nil, "B closes the Mart")
draw(30)
-- (a Badge since the last visit: the clerk says what came in, marked new)
do
  local realB = Mt.badges
  Mt.see(0)
  Mt.badges = function() return 1 end
  local at
  for i, app in ipairs(st.grid) do if app.id == "mart" then at = i end end
  D.launch("grid", at)
  draw(30)
  local w2 = D.window()
  Mt.badges = realB
  local st2 = w2 and w2.state
  T.check(st2 and st2.say and st2.say.key == "mart.say.newStock" and st2.newFrom == 0 and Mt.seen() == 1,
    "a new Badge: the clerk says what came in (" .. tostring(st2 and st2.say and st2.say.key) .. ")")
  press("b")
  draw(30)
end

-- ------- R-Bay: the market from a seed and the clock, bids, settling (src/auction.lua), its window
local Au = X._test.auction
local Party = require("src.core.game3.party")
local PokemonM = require("src.core.game3.pokemon")
local fakeSave = { data = {} }
function fakeSave.get(self, k) return self.data[k] end
function fakeSave.set(self, k, v) self.data[k] = v end
local store0, now0 = Au.store, Au.now
Au.store = fakeSave
local T0 = 1800000000
local tnow = T0
Au.now = function() return tnow end
local as = newSession()
as.meta = { playthroughId = "test-run" }
as.money = 0
do
  local list = Au.listings(as, T0)
  T.eq(#list, 12, "twelve auctions at once")
  local ok3h, spaced = true, true
  for i, L in ipairs(list) do
    ok3h = ok3h and L.finish - L.start == 3 * 3600 and L.start <= T0 and T0 < L.finish
    if i > 1 then spaced = spaced and L.finish - list[i - 1].finish == 900 end
  end
  T.check(ok3h, "each runs three hours, all running now")
  T.check(spaced, "one ends every fifteen minutes")
  local a, b = Au.generate(as, 3, 9000, 0), Au.generate(as, 3, 9000, 0)
  T.check(a.sp == b.sp and a.ivSum == b.ivSum and a.value == b.value and #a.bidders == #b.bidders,
    "the same seed, the same auction")
  local other = { meta = { playthroughId = "another-run" } }
  local c = Au.generate(other, 3, 9000, 0)
  T.check(c.sp ~= a.sp or c.ivSum ~= a.ivSum or c.value ~= a.value, "another save, another auction")
  local keys = {}
  for _, L in ipairs(list) do keys[L.key] = true end
  local changed = 0
  for _, L in ipairs(Au.listings(as, T0 + 900)) do if not keys[L.key] then changed = changed + 1 end end
  T.eq(changed, 1, "fifteen minutes on: one new auction")
end
do
  local pools = Au.pools()
  local legend = {}
  for _, e in ipairs(pools.legendary) do legend[e.sp] = true end
  T.check(legend[PokemonM.speciesFromNational(150)] and legend[PokemonM.speciesFromNational(384)],
    "Mewtwo and Rayquaza are legendary")
  local myth = {}
  for _, e in ipairs(pools.mythical) do myth[e.sp] = true end
  T.check(myth[PokemonM.speciesFromNational(151)] and not legend[PokemonM.speciesFromNational(151)], "Mew is mythical")
  local seen, capped, mono = {}, true, true
  local hiQ, loQ, hiN, loN = 0, 0, 0, 0
  for n = 9000, 9030 do
    for k = 0, 11 do
      local L = Au.generate(as, k, n, 0)
      seen[L.tier] = true
      if L.tier == "legendary" and not legend[L.sp] then mono = false end
      for _, bd in ipairs(L.bidders) do capped = capped and bd.max <= L.value * Au.CAP + 10 end
      if L.tier == "rare" then
        if L.ivSum >= 93 then hiQ, hiN = hiQ + L.value, hiN + 1 else loQ, loN = loQ + L.value, loN + 1 end
      end
      -- (the price only goes up)
      local last = 0
      for t = L.start, L.finish, 600 do
        local p = Au.sim(L, t, nil)
        if p < last then mono = false end
        last = p
      end
    end
  end
  T.check(seen.common and seen.uncommon and seen.rare and seen.prized and seen.legendary and seen.mythical,
    "every tier turns up over a few days")
  T.check(capped, "no fake bidder goes past 1.35 times the value")
  T.check(mono, "prices only go up; legendaries only as legendary")
  T.check(hiN > 0 and loN > 0 and hiQ / hiN > loQ / loN, ("better IVs, a higher value (%d vs %d)"):format(
    math.floor(hiQ / math.max(1, hiN)), math.floor(loQ / math.max(1, loN))))
end
-- a bid: too low, too dear, then a winning maximum; a raise takes only the difference
local Lw
for _, L in ipairs(Au.listings(as, T0)) do
  if not Lw and #L.bidders > 0 and L.tier ~= "legendary" and L.tier ~= "mythical" then Lw = L end
end
T.check(Lw ~= nil, "an auction to bid on")
tnow = Lw.start + 10
Au.listings(as, tnow)
as.money = 10
ok, why = Au.bid(as, Lw, Au.minBid(Lw) - 1, tnow)
T.check(not ok and why == "too_low", "under the least bid: refused (" .. tostring(why) .. ")")
ok, why = Au.bid(as, Lw, Au.minBid(Lw) + 100000, tnow)
T.check(not ok and why == "money" and as.money == 10, "more than the money: refused (" .. tostring(why) .. ")")
local top = 0
for _, bd in ipairs(Lw.bidders) do top = math.max(top, bd.max) end
local myMax = top + 5000
as.money = 900000
T.check(Au.bid(as, Lw, myMax, tnow) and as.money == 900000 - myMax, "a maximum over them all: held from the money")
T.check(Au.bid(as, Lw, myMax + 2000, tnow + 5) and as.money == 900000 - myMax - 2000, "a raise takes only the difference")
myMax = myMax + 2000
ok, why = Au.bid(as, Lw, myMax - 1, tnow + 6)
T.check(not ok and why == "too_low", "a maximum can't come down")
local price = Au.sim(Lw, Lw.finish, fakeSave.data.auction.bids[Lw.key])
T.check(price <= top + Au.step(top) and price >= Lw.startPrice, "the price: one step over the best of the rest (" .. price .. ")")
-- the end: the Pokémon to the party with the listed IVs, the change back
as.party = {}
local before = as.money
local won, lost = Au.settle(as, Lw.finish - 1)
T.check(won == 0 and lost == 0, "not before it ends")
won, lost = Au.settle(as, Lw.finish, true)
T.check(won == 0 and lost == 0 and #as.party == 0, "ended with the game busy: the Pokémon waits")
won, lost = Au.settle(as, Lw.finish, true)
T.check(won == 0 and lost == 0 and #as.party == 0 and Au.unread() == 0, "  and is asked for again")
do
  -- (a Battle Frontier challenge: the party there is only the three chosen)
  local held = { party = {}, money = 0, frontier = { challengeStatus = 1 } }
  T.check(Sh.lent(held) and not Sh.lent({ frontier = { challengeStatus = 0 } }) and not Sh.lent({}), "a Frontier challenge's party isn't the player's")
end
-- (it ended while the game was closed: save.loaded settles it into the save loaded, whatever the session reads)
do
  local GR = require("src.core.game3.runtime")
  local get0, tnow0 = GR.getSession, tnow
  local decoy = { party = {}, money = 0 }
  GR.getSession = function() return decoy end
  tnow = Lw.finish
  run.loader.events:emit("save.loaded", { save = as, meta = as.meta })
  GR.getSession, tnow = get0, tnow0
  T.check(#as.party == 1 and #decoy.party == 0 and decoy.money == 0,
    "it ends: won, settled by save.loaded into the save loaded")
end
local got = as.party[1]
T.check(got and tonumber(got.species) == Lw.sp and got.level == Lw.level, "the Pokémon joins the party")
local same = got ~= nil
for _, key in ipairs(Au.IV_KEYS) do same = same and got.ivs[key] == Lw.ivs[key] end
T.check(same and got.hp == got.maxHp and (got.maxHp or 0) > 0, "with the listed IVs, its stats again, full HP")
T.eq(as.money, before + myMax - price, "the change comes back")
T.eq(Au.results()[1].won, true, "a result: won")
T.check(Au.unread() >= 1, "unread")
won, lost = Au.settle(as, Lw.finish + 60)
T.check(won == 0 and lost == 0 and #as.party == 1, "settled once only")
-- a loss: the whole maximum back
local Ll
for _, L in ipairs(Au.listings(as, Lw.finish)) do
  local hi = 0
  for _, bd in ipairs(L.bidders) do hi = math.max(hi, bd.max) end
  if not Ll and hi > L.startPrice + Au.step(L.startPrice) * 2 then Ll = L end
end
T.check(Ll ~= nil, "an auction to lose")
tnow = math.max(Lw.finish, Ll.start + 5)
Au.listings(as, tnow)
as.money = 500000
local lowMax = Au.minBid(Ll)
local outbidLater = false
for _, bd in ipairs(Ll.bidders) do outbidLater = outbidLater or bd.max > lowMax end
T.check(outbidLater and Au.bid(as, Ll, lowMax, tnow) and as.money == (Ll.leader == 0 and 500000 - lowMax or 500000),
  "a low maximum: held while it leads, back at once if outbid")
won, lost = Au.settle(as, Ll.finish)
T.check(won == 0 and lost == 1 and as.money == 500000, "outbid at the end: all of it back")
T.eq(Au.results()[1].won, false, "a result: lost")
-- (a bid whose listing comes out differently now -- WoobleDex's species changed under it: given back whole, a lost
-- auction, never run on against another Pokémon -- AUDIT_TODO M10)
do
  local Ls
  for _, L in ipairs(Au.listings(as, Ll.finish)) do
    if not Ls and L.start <= Ll.finish and Ll.finish < L.finish - 600 then Ls = L end
  end
  T.check(Ls ~= nil, "an auction running to bid on")
  if Ls then
    as.money = 500000
    local amt = Au.minBid(Ls) + 100000
    T.check(Au.bid(as, Ls, amt, Ll.finish), "a bid")
    local b = fakeSave.data.auction.bids[Ls.key]
    local held = Au.heldOf(b)
    b.sp = (Ls.sp % 300) + 1
    local w2, l2 = Au.settle(as, Ls.finish)
    T.check(w2 == 0 and l2 == 1 and as.money == 500000 - amt + held and fakeSave.data.auction.bids[Ls.key] == nil,
      "its listing changed under it: all of it back, a lost auction (" .. as.money .. ")")
    T.check(#as.party == 1, "  and no Pokémon delivered")
  end
end
-- outbid the moment you bid: the money back at once, the leader's answer the new top bid
do
  local Lo, tt
  for _, at in ipairs({ 0.5, 0.7, 0.9 }) do
    for _, L in ipairs(Au.listings(as, Ll.finish)) do
      local t1 = math.floor(L.start + (L.finish - L.start) * at)
      local _, leader, lmax = Au.sim(L, t1, nil)
      if not Lo and leader and lmax > Au.minBid(L) + Au.step(Au.minBid(L)) and t1 >= Ll.finish then Lo, tt = L, t1 end
    end
    if Lo then break end
  end
  T.check(Lo ~= nil, "an auction led by a high maximum")
  if Lo then
    Au.listings(as, tt)
    as.money = 500000
    local least = Au.minBid(Lo)
    T.check(Au.bid(as, Lo, least, tt) and Lo.leader ~= 0, "a bid under the leader's maximum: outbid at once")
    T.eq(as.money, 500000, "outbid: the money comes back at once")
    local top = (Lo.histN - 1) % 5 + 1
    T.check(Lo.histWho[top] == Lo.leader and Lo.histAmt[top] == Lo.price and Lo.price > least,
      "the top bid is the leader's answer (" .. tostring(Lo.price) .. " over " .. least .. ")")
    Au.listings(as, tt + 2)
    T.eq(as.money, 500000, "nothing taken twice on the next refresh")
    local again = Au.minBid(Lo)
    T.check(Au.bid(as, Lo, again, tt + 3) and as.money == (Lo.leader == 0 and 500000 - again or 500000),
      "bid again: the whole new maximum held (if it leads)")
    Au.settle(as, Lo.finish)
  end
end
-- a win with no room: it waits, then arrives
do
  local Lp = Au.listings(as, Ll.finish)[12]
  tnow = Ll.finish
  as.money = 999999
  T.check(Au.bid(as, Lp, 999000, tnow), "(a bid nobody beats)")
  local give = Party.giveMon
  Party.giveMon = function() return false, 2 end
  won = Au.settle(as, Lp.finish)
  local waiting = fakeSave.data.auction.bids[Lp.key]
  T.check(won == 0 and waiting and waiting.won == true, "no room anywhere: the win waits")
  Party.giveMon = give
  as.party = {}
  won = Au.settle(as, Lp.finish + 10)
  T.check(won == 1 and as.party[1] and fakeSave.data.auction.bids[Lp.key] == nil, "then it arrives")
end
-- WoobleDex's species join the pools (a stand-in for its exports)
do
  local makeAu = dofile("mods/woob_os/src/auction.lua")
  local Au2 = makeAu(function(n) return require(n) end, { dex = function()
    return { exports = { apiVersion = 2,
      listSpecies = function() return { { dex = 480, slot = 999, name = "UXIE", legendary = true },
                                         { dex = 387, slot = 998, name = "TURTWIG" } } end,
      evolutionsOf = function(d) if d == 387 then return { evolvesInto = { { id = "grotle" } } } end end } }
  end })
  local p = Au2.pools()
  local inL, inP = false, false
  for _, e in ipairs(p.legendary) do inL = inL or e.sp == 999 end
  for _, e in ipairs(p.prized) do inP = inP or e.sp == 998 end
  T.check(inL and inP, "WoobleDex's legendaries and starters join the market")
end

-- the window: browse, bid with the buttons, My Bids, the count on the icon
s.money = 900000
tnow = T0
fakeSave.data = {}
do
  local at
  for i, app in ipairs(st.grid) do if app.id == "auction" then at = i end end
  T.check(at ~= nil, "R-Bay on the home screen")
  D.launch("grid", at)
end
draw(30)
local RW = D.window()
T.check(RW and RW.title == "R-Bay", "R-Bay opens")
local rs = RW.state
T.eq(#rs.rows, 12, "twelve auctions listed")
local chosen = rs.rows[1]
press("a")
T.eq(rs.focus, "step", "A: your maximum")
T.eq(rs.amount, Au.minBid(chosen), "starting at the least bid")
press("right")
T.check(rs.amount == Au.minBid(chosen) + Au.step(Au.minBid(chosen)), "Right: one step more")
local money0 = s.money
local bidAmount = rs.amount
press("a")
T.check(fakeSave.data.auction and fakeSave.data.auction.bids[chosen.key]
  and s.money == (chosen.leader == 0 and money0 - bidAmount or money0),
  "A: the bid placed, the maximum held (or back at once, outbid)")
T.eq(rs.focus, "list", "back in the list")
if chosen.leader == 0 then
  local live = 0
  for _, p in ipairs(rs.particles) do if p.live then live = live + 1 end end
  T.check(live > 0, "in the lead: confetti")
end
draw(2)
-- (the Poké Ball by a name: that species in the party or a box now; an Egg of it doesn't say so)
do
  local Ow, Bx2, Kt = X._test.env.owned, X._test.env.bx, X._test.kit
  local L = rs.rows[1]
  local marks, mark0 = 0, Kt.haveMark
  Kt.haveMark = function(...) marks = marks + 1 return mark0(...) end
  local box = Bx2.boxMons(s, Bx2.BOXES)
  local slot = Bx2.SLOTS
  local was, party0 = box[slot], {}
  for i, m in ipairs(s.party) do party0[i] = m.species end
  local function seen(mon)
    box[slot] = mon
    Ow.forget()
    marks = 0
    draw(1)
    return Ow.has(L.sp), marks
  end
  local had = seen(nil)
  local yes, n = seen({ species = L.sp, level = 5, hp = 10 })
  T.check(yes and n >= 1, "R-Bay: a species in the last box has its Poké Ball (" .. n .. ")")
  if not had then
    T.check(not seen({ species = L.sp, level = 5, hp = 10, isEgg = true }), "an Egg of it doesn't")
    T.check(not seen(nil), "nor once it's gone")
  end
  T.check(#s.party == 0 or Ow.has(s.party[1].species), "the party counts too")
  box[slot] = was
  Kt.haveMark = mark0
  Ow.forget()
end
T.check(rs.hotKey ~= nil, "a Hot Auction picked")
press("select")
T.check(rs.key == rs.hotKey and rs.rows[rs.cursor].key == rs.hotKey, "SELECT: to the Hot Auction")
draw(2)
-- (the types in WoobOS's words in the language chosen, not the cart's "ELECTR / FLYING", and their colour by the
-- type's number -- AUDIT_TODO S12; an older words string still drawn and coloured)
do
  local Ti, Kt = X._test.i18n, X._test.kit
  local c0 = Ti.code()
  local okW, okC, n, dual = true, true, 0, false
  for _, L in ipairs(rs.rows) do
    if L.t1 then
      n = n + 1
      Ti.set("en")
      local want = Ti("type." .. L.t1) .. (L.t2 and (" / " .. Ti("type." .. L.t2)) or "")
      local en = RW.typeLine(L)
      Ti.set("fr")
      local wantFr = Ti("type." .. L.t1) .. (L.t2 and (" / " .. Ti("type." .. L.t2)) or "")
      local fr = RW.typeLine(L)
      okW = okW and en == want and fr == wantFr
      okC = okC and RW.typeColour(L) == Kt.TYPE[L.t1]
      dual = dual or L.t2 ~= nil
    end
  end
  Ti.set(c0)
  T.check(n == #rs.rows and dual, "every auction's types by number (" .. n .. ", a dual type: " .. tostring(dual) .. ")")
  T.check(okW, "the types' line in WoobOS's words, following the language")
  T.check(okC, "the light by the first type's number")
  T.check(RW.typeLine({ types = "FIRE / FLYING" }) == "FIRE / FLYING" and RW.typeColour({ types = "FIRE / FLYING" }) ~= nil,
    "an older line of words: drawn and coloured as before")
end
-- a drag or the wheel moves the list and it stays there (it was pulled back to the chosen row each frame)
do
  local RWin = D.window()
  if rs.cursor ~= 1 then RWin.tap(1) end
  draw(2)
  local maxTop = math.max(0, #rs.rows - rs.visible)
  T.check(rs.cursor == 1 and rs.top == 0 and maxTop > 0, "the first auction chosen, more than fit")
  RWin.scroll(-1000)
  draw(5)
  T.eq(rs.top, maxTop, "scrolled to the end, the list stays there")
  RWin.scroll(1000)
  RWin.scroll(-8)
  draw(5)
  T.check(rs.top > 0 and rs.top < maxTop, "and part way")
  press("down")
  draw(2)
  T.check(rs.cursor == 2 and rs.top <= 1, "a press brings the chosen row back into view")
  -- (by touch: the amount tapped for the most you can bid, as SELECT; - / + held repeating, as Up / Down)
  local keepM = s.money
  s.money = 9000000
  draw(2)
  RWin.tap(2010)
  local least = rs.amount
  T.check(rs.focus == "step", "touch: - starts a bid")
  RWin.tap(2013)
  T.check(rs.amount > least, "the amount tapped: the most you can bid")
  rs.amount = least
  draw(2)
  local px, py = hitAt(2011)
  RWin.pointer("pressed", px, py, 1)
  draw(90)
  T.check(rs.amount > least, "+ held: raising it")
  T.eq(RWin.pointer("released", px, py, 1), true, "its release no tap as well")
  press("b")
  s.money = keepM
end
press("r")
T.eq(rs.tab, "mine", "R: My Bids")
draw(2)
T.check(rs.mineN >= 1 and rs.mineRows[1].key == chosen.key, "the bid in My Bids")
local FrlgFont2 = require("src.ui.game3.frlg_font")
local realGlyph2 = FrlgFont2.drawGlyph
FrlgFont2.drawGlyph = function() return 7 end
draw(60)
local perMine = garbageOf(120)
press("l")
draw(60)
local perBrowse = garbageOf(120)
FrlgFont2.drawGlyph = realGlyph2
T.check(perBrowse < 0.3 and perMine < 0.3, ("R-Bay draws next to no garbage (%.3f browsing, %.3f My Bids KB a frame)"):format(
  perBrowse, perMine))
for _, shape in ipairs({ { 480, 320 }, { 320, 480 }, { 900, 320 } }) do
  VP.width, VP.height = shape[1], shape[2]
  draw(2)
  T.check(not D.state().winFailed, "R-Bay draws " .. shape[1] .. "x" .. shape[2])
end
VP.width, VP.height = 480, 320
press("b")
T.check(D.window() == nil, "B closes R-Bay")
-- it ends while the desktop is open: settled on the shell's tick, a count on the icon
tnow = chosen.finish + 1
X._test.tick()
draw(90)
local auApp = Apps.byId("auction")
T.check(#Au.results() >= 1 and (auApp.badgeN or 0) >= 1, "it ends: settled, a count on R-Bay's icon (" ..
  tostring(auApp.badgeN) .. ")")
Au.seen()
draw(70)
T.eq(auApp.badgeN, 0, "seen: no count")
-- an ended auction told again: A on its result in My Bids
do
  local at
  for i, app in ipairs(st.grid) do if app.id == "auction" then at = i end end
  D.launch("grid", at)
  draw(30)
  local RW2 = D.window()
  local rs2 = RW2 and RW2.state
  press("r")
  draw(2)
  local res = Au.results()[1]
  T.check(rs2 and rs2.mineN >= 1 and rs2.mineBids == 0 and rs2.mineRows[1] == res, "the result in My Bids")
  press("a")
  draw(2)
  local R = rs2 and rs2.recap
  T.check(R ~= nil, "A on an ended auction: its recap")
  if R then
    T.check(R.price == res.price and R.won == res.won and R.sp == chosen.sp and R.level == chosen.level,
      "the recap: its Pokémon, the result, the final price")
    T.check(R.histN > 0 and R.histAmt[1] == res.price, "the last bid is the winning one (" .. tostring(R.histAmt[1]) .. ")")
    T.check((R.won and R.winner == 0) or (not R.won and type(R.winner) == "string"), "who won it (" .. tostring(R.winner) .. ")")
    T.check(R.max == fakeSave.data.auction.results[1].max and R.max ~= nil and R.ivSum == chosen.ivSum
      and R.nBidders == #chosen.bidders + 1, "your maximum, the IVs, how many bid")
    local FrlgFont3 = require("src.ui.game3.frlg_font")
    local realGlyph3 = FrlgFont3.drawGlyph
    FrlgFont3.drawGlyph = function() return 7 end
    draw(60)
    local perRecap = garbageOf(120)
    FrlgFont3.drawGlyph = realGlyph3
    T.check(perRecap < 0.3, ("the recap draws next to no garbage (%.3f KB a frame)"):format(perRecap))
    for _, shape in ipairs({ { 480, 320 }, { 320, 480 }, { 900, 320 }, { 260, 200 } }) do
      VP.width, VP.height = shape[1], shape[2]
      draw(2)
      T.check(not D.state().winFailed, "the recap draws " .. shape[1] .. "x" .. shape[2])
    end
    VP.width, VP.height = 480, 320
  end
  press("b")
  T.check(D.window() ~= nil and rs2.recap == nil and rs2.tab == "mine", "B: back to My Bids, R-Bay still open")
  -- (an older result, without the auction's numbers: told from what was kept)
  local old = Au.recap(s, { sp = res.sp, name = res.name, level = 5, price = 1200, won = false, refund = 900, at = res.at })
  T.check(old and old.winner == nil and old.histN == 0 and old.max == 900, "an older result: what was kept")
  press("b")
  T.check(D.window() == nil, "B closes R-Bay")
end
Au.store, Au.now = store0, now0

-- ------- Rocket Slots: the machine's return, spins, the prize corner (src/slots.lua), its window
local Sl = X._test.slots
local slotsSave = { data = {} }
function slotsSave.get(self, k) return self.data[k] end
function slotsSave.set(self, k, v) self.data[k] = v end
local slotsStore0, slotsRng0 = Sl.store, Sl.rng
Sl.store = slotsSave
-- (the machine plays in R-Chips, the Casino's: its save in the same stand-in, kept on it -- this chunk is at
-- Lua's 200 locals; `slotsSave.chips(n)` sets them)
slotsSave.cw = X._test.casino
slotsSave.store0 = slotsSave.cw.store
slotsSave.cw.store = slotsSave
-- (Rotom's events have dice of their own: Sl.eventRng. Here they never roll one -- the most the dice can show --,
-- so a spin is its five stops and nothing else; tests/casino/slots.lua plays the events)
slotsSave.eventRng0 = Sl.eventRng
Sl.eventRng = function(n) return n end
do
  -- the machine's return, exactly: every way five reels can show (by how many of each symbol a
  -- reel has), the Bonus's pays and the free spins
  local NS, tally = #Sl.SYMBOLS, {}
  local right = true
  for r = 1, 5 do
    tally[r] = {}
    for s0 = 1, NS do tally[r][s0] = 0 end
    for _, v in ipairs(Sl.REELS[r]) do tally[r][v] = tally[r][v] + 1 end
    right = right and #Sl.REELS[r] == 30 and tally[r][Sl.BONUS] == 1
    -- (no two the same side by side; at most one Bonus shows on a reel)
    for i = 1, 30 do right = right and Sl.REELS[r][i] ~= Sl.REELS[r][i % 30 + 1] end
  end
  T.check(right, "five reels of thirty, one Bonus each")
  T.check(tally[1][Sl.WILD] == 0 and tally[5][Sl.WILD] == 0 and tally[3][Sl.WILD] > 0, "wilds on the middle three reels")
  local line, jack, five = 0, 0, 0
  for a = 1, NS do for b = 1, NS do for c = 1, NS do for d = 1, NS do for e = 1, NS do
    local w = tally[1][a] * tally[2][b] * tally[3][c] * tally[4][d] * tally[5][e]
    if w > 0 then
      w = w / 30 ^ 5
      local x, _, j, _, n = Sl.payout(a, b, c, d, e)
      line = line + x * w
      if j then jack = jack + w end
      if n == 5 then five = five + w end
    end
  end end end end end
  local seen = { [0] = 1, 0, 0, 0, 0, 0 }
  for _ = 1, 5 do
    for k = 5, 1, -1 do seen[k] = seen[k] * 0.9 + seen[k - 1] * 0.1 end
    seen[0] = seen[0] * 0.9
  end
  local pays, chance, spins = 0, 0, 0
  for k = 3, 5 do
    pays = pays + seen[k] * Sl.BONUS_PAY[k]
    chance = chance + seen[k]
    spins = spins + seen[k] * Sl.FREE[k]
  end
  local each = spins / chance
  local free = chance * (each / (1 - chance * each)) * (line + pays) * Sl.FREE_MULT
  local rtp = line + pays + free
  T.check(rtp > 0.9 and rtp < 0.97, ("the machine pays back %.1f%% of what's bet (lines %.1f, Bonus %.1f, free spins %.1f)"):format(
    rtp * 100, line * 100, pays * 100, free * 100))
  T.check(chance > 1 / 200 and chance < 1 / 60, "free spins about 1 spin in " .. math.floor(1 / chance))
  T.check(jack > 0 and jack < five, "the jackpot can come up, rarely (1 line in " .. math.floor(1 / jack) .. ")")
  -- the lines
  local keys, distinct = {}, #Sl.LINES == 20
  for _, row in ipairs(Sl.LINES) do
    distinct = distinct and #row == 5
    local k = table.concat(row, ",")
    distinct = distinct and not keys[k]
    keys[k] = true
  end
  T.check(distinct, "twenty different lines of five")
  -- what a line pays
  local W_, B_ = Sl.WILD, Sl.BONUS
  T.eq(Sl.payout(1, 1, 1, 2, 3), Sl.PAYS[1].x[1], "three from the left")
  T.eq(Sl.payout(4, W_, 4, W_, 4), Sl.PAYS[4].x[3], "wilds stand in: five of a kind")
  T.eq(Sl.payout(1, W_, 2, 2, 2), 0, "a wild can't join two different symbols")
  T.eq(Sl.payout(1, 1, B_, 1, 1), 0, "a Bonus breaks the line")
  T.eq(Sl.payout(2, 1, 1, 1, 1), 0, "only from the left")
  local _, _, j = Sl.payout(Sl.ROCKET, W_, Sl.ROCKET, W_, Sl.ROCKET)
  T.check(j, "five R's with wilds: the jackpot")
end
-- spins, with the reels told where to stop
local queue = {}
Sl.rng = function(nn) return table.remove(queue, 1) or 1 end
-- (these symbols on the middle row)
local function stopsFor(a, b, c, d, e)
  local function at(r, sym) for i, v in ipairs(Sl.REELS[r]) do if v == sym then return i end end end
  queue = { at(1, a), at(2, b), at(3, c), at(4, d), at(5, e) }
end
local ss = newSession()
function slotsSave.chips(n)
  if n then slotsSave.cw.data().chips = n end
  return slotsSave.cw.money(ss)
end
ss.money = 12345
slotsSave.chips(4)
ok, why = Sl.spin(ss, 3)
T.check(not ok and why == "money" and slotsSave.chips() == 4, "less than the bet: no spin")
slotsSave.chips(1000)
stopsFor(1, 2, 3, 4, 5)
ok = Sl.spin(ss, 4)
T.check(ok and Sl.collect(ss) == 0 and slotsSave.chips() == 990, "a losing spin: only the bet goes")
stopsFor(5, 5, 5, 1, 2)
ok = Sl.spin(ss, 4)
T.eq(slotsSave.chips(), 980, "the win held back while the reels turn")
local pays, tickets = Sl.collect(ss)
T.check(pays == 200 and slotsSave.chips() == 1180, "three Pikachu: 20 times the bet (" .. tostring(pays) .. ")")
T.check(tickets == 2 and Sl.tickets() == 2, "and Rocket Tickets: 1 a 5 R-Chips, ×2 (" .. tostring(tickets) .. ")")
T.eq(ss.money, 12345, "the Pokédollars untouched: the machine plays in R-Chips")
T.check(Sl.result.count[1] == 3 and Sl.result.sym[1] == 5, "the result says what lined up")
T.check(Sl.collect(ss) == 0, "paid once")
stopsFor(Sl.ROCKET, Sl.ROCKET, Sl.ROCKET, Sl.ROCKET, Sl.ROCKET)
slotsSave.chips(slotsSave.cw.MAX_CHIPS - 1000)
local okJ, res = Sl.spin(ss, 7)
Sl.collect(ss)
T.check(okJ and res.jackpot and slotsSave.chips() == slotsSave.cw.MAX_CHIPS, "the jackpot, the chips stop at the most held")
T.eq(Sl.stats().jackpots, 1, "counted")
-- more lines: the bet on each; five Great Balls on the top row pay only when it's played
do
  local function above(r, sym) for i, v in ipairs(Sl.REELS[r]) do if v == sym then return i % 30 + 1 end end end
  local function topRow() return { above(1, 2), above(2, 2), above(3, 2), above(4, 2), above(5, 2) } end
  queue = topRow()
  slotsSave.chips(1000)
  ok = Sl.spin(ss, 4, 1)
  T.check(ok and slotsSave.chips() == 990 and Sl.result.won[2] == 0, "one line: the top row isn't played")
  Sl.collect(ss)
  queue = topRow()
  slotsSave.chips(1000)
  ok = Sl.spin(ss, 4, 5)
  T.check(ok and slotsSave.chips() == 950, "five lines: five bets taken")
  T.check(Sl.result.won[2] == Sl.PAYS[2].x[3], "the top line: five Great Balls")
  local p5, sum = Sl.collect(ss), 0
  for l = 1, 5 do sum = sum + Sl.result.won[l] * 10 end
  T.check(p5 == sum and p5 >= 450, "paid line by line (" .. tostring(p5) .. ")")
  slotsSave.chips(40)
  ok, why = Sl.spin(ss, 4, 5)
  T.check(not ok and why == "money" and slotsSave.chips() == 40, "five lines of 10 R-Chips with 40: no spin")
end
-- free spins: three Bonus anywhere pay on the whole bet and give ten; they keep the bet, cost nothing,
-- triple their wins, can give more, and last in the save until they've run
do
  local B = Sl.BONUS
  slotsSave.chips(1000)
  stopsFor(B, B, B, 1, 2)
  ok, res = Sl.spin(ss, 4, 5)
  T.check(ok and res.scatters == 3 and res.freeAdded == Sl.FREE[3], "three Bonus: free spins")
  local paid = Sl.collect(ss)
  T.eq(paid, Sl.BONUS_PAY[3] * 10 * 5, "and they pay on the whole bet")
  local f = Sl.freeState()
  T.check(f and f.left == Sl.FREE[3] and f.level == 4 and f.lines == 5, "kept with the bet that won them")
  T.check(slotsSave.data.slots.free == f, "in the save")
  local m0 = slotsSave.chips()
  stopsFor(5, 5, 5, 1, 2)
  ok, res = Sl.spin(ss, 7, 1)
  T.check(ok and res.free and res.mult == 3 and res.lines == 5 and res.level == 4 and slotsSave.chips() == m0, "a free spin: no cost, the same bet")
  T.check(Sl.freeState().left == Sl.FREE[3] - 1, "one fewer")
  local p3 = Sl.collect(ss)
  T.check(p3 >= 200 * 3, "its wins tripled (" .. tostring(p3) .. ")")
  stopsFor(B, B, B, 1, 2)
  ok, res = Sl.spin(ss, 4, 5)
  T.check(res.freeAdded == Sl.FREE[3] and Sl.freeState().left == Sl.FREE[3] * 2 - 2, "more Bonus: more free spins")
  Sl.collect(ss)
  Sl.freeState().left = 1
  local total0 = Sl.freeState().total
  stopsFor(1, 2, 3, 4, 5)
  ok, res = Sl.spin(ss, 4, 5)
  local lastPay = Sl.collect(ss)
  T.check(Sl.freeState() == nil and res.freeTotal == total0 + lastPay and total0 > 0, "the last one: over, with what they won")
  T.check(slotsSave.data.slots.free == nil, "gone from the save")
  slotsSave.chips(10)
  ok = Sl.spin(ss, 4, 1)
  T.check(ok and slotsSave.chips() == 0, "then spins cost again")
  Sl.collect(ss)
end
-- the prize corner
local list = Sl.prizes()
local candy, mon
for i, p in ipairs(list) do
  if p.kind == "item" and p.id == 68 then candy = i end
  if p.kind == "mon" and not mon then mon = i end
end
T.check(#list >= 12 and candy and mon, "prizes: items, TMs, Pokémon (" .. #list .. ")")
T.check(list[6].name:find(" ") ~= nil, "a TM named with its move (" .. tostring(list[6].name) .. ")")
Sl.setTickets(5)
ok, why = Sl.redeem(ss, candy)
T.check(not ok and why == "tickets", "too few tickets: refused")
Sl.setTickets(100)
local candies = Bag.get(ss.bag, 68)
ok, why = Sl.redeem(ss, candy)
T.check(ok and why == "bag" and Bag.get(ss.bag, 68) == candies + 1 and Sl.tickets() == 100 - list[candy].cost,
  "a Rare Candy into the Bag, its tickets taken")
ss.party = {}
ok, why = Sl.redeem(ss, mon)
T.check(ok and why == "party" and ss.party[1] and ss.party[1].level == Sl.level(ss), "a Pokémon to the party, at its level")
do
  local give = Party.giveMon
  Party.giveMon = function() return false, 2 end
  local before = Sl.tickets()
  ok, why = Sl.redeem(ss, mon)
  Party.giveMon = give
  T.check(not ok and why == "no_room" and Sl.tickets() == before, "no room for it: refused, the tickets kept")
end
-- the limited prizes: four that change with the day (the same all day), a ticket setting what the game's
-- own distribution sets, an event Pokémon as it was given out, each claimed once
do
  local Space = require("src.core.game3.scripting.space")
  local R = require("src.core.game3.rse.init")
  local P = require("src.core.game3.pokemon")
  local Cs = require("src.core.game3.constants").of(GAME)
  local keptStore = Space.store
  Space.store = keptStore or { flags = {}, vars = {} }
  slotsSave.data = {}
  -- (every move and item they name is the game's)
  local missing = {}
  -- (Ash-Greninja's are WoobleDex's newer moves: it needs that mod)
  for _, e in ipairs(Sl.SPECIALS) do
    for _, mv in ipairs(e.moves or {}) do
      if not e.battleBond and not Cs:id("moves", "MOVE_" .. mv) then missing[#missing + 1] = mv end
    end
  end
  for _, e in ipairs(Sl.ANIV) do
    for _, mv in ipairs(e.moves) do if not Cs:id("moves", "MOVE_" .. mv) then missing[#missing + 1] = mv end end
    if e.item and not Cs:id("items", "ITEM_" .. e.item) then missing[#missing + 1] = e.item end
  end
  for _, e in ipairs(Sl.HIGH_ITEMS) do if not Cs:id("items", e.id) then missing[#missing + 1] = e.id end end
  T.check(#missing == 0, "the limited prizes' moves and items are the game's (" .. table.concat(missing, ", ") .. ")")
  local function limitedAt(t)
    Sl.refresh(ss, t)
    local out = {}
    for _, p in ipairs(Sl.prizes()) do if p.limited then out[#out + 1] = p end end
    return out
  end
  local base = 1800000000
  base = base + Sl.refresh(ss, base) + 3600   -- (an hour into a day)
  local lim = limitedAt(base)
  T.check(#lim == 4 and lim[1].special and lim[2].event and lim[2].level == 70 and lim[3].kind == "mon" and lim[4].kind == "item",
    "four limited prizes: a special, a 10th Anniversary Pokémon, a Pokémon, an item (" .. #lim .. ")")
  T.check(Sl.prizes()[1] == lim[1] and #Sl.prizes() == #lim + #list, "the limited ones first, then the rest")
  local same = limitedAt(base + 7200)
  T.check(same[1].key == lim[1].key and same[2].key == lim[2].key and same[3].key == lim[3].key, "the same all day")
  local changed = false
  for k = 1, 7 do
    local o = limitedAt(base + k * 86400)
    if o[1].key ~= lim[1].key or o[3].key ~= lim[3].key then changed = true end
  end
  T.check(changed, "another day, other prizes")
  -- (a day with a ticket, and one with an event Mew or Deoxys)
  local ticketDay, eventDay
  for k = 0, 120 do
    local o = limitedAt(base + k * 86400)
    if not ticketDay and o[1].special and o[1].special.ticket then ticketDay = k end
    if not eventDay and o[1].special and o[1].special.ot then eventDay = k end
  end
  T.check(ticketDay ~= nil and eventDay ~= nil, "tickets and event Pokémon come round (" .. tostring(ticketDay) .. ", " .. tostring(eventDay) .. ")")
  Sl.setTickets(5000)
  if ticketDay then
    local tp = limitedAt(base + ticketDay * 86400)[1]
    local i
    for k, p in ipairs(Sl.prizes()) do if p == tp then i = k end end
    ok, why = Sl.redeem(ss, i)
    local flags = tp.special.ticket.flags[GAME] or {}
    local allOn = #flags > 0
    for _, f in ipairs(flags) do if not R.flag(f, ss) then allOn = false end end
    T.check(ok and why == "bag" and Bag.get(ss.bag, tp.id) == 1 and allOn,
      "a ticket: into the Bag, its distribution's flags set (" .. tp.special.key .. ": " .. table.concat(flags, ", ") .. ")")
    local stays, later = limitedAt(base + ticketDay * 86400)[1], false
    for k = 1, 60 do if limitedAt(base + (ticketDay + k) * 86400)[1].key == tp.key then later = true end end
    T.check(stays.claimed and not later, "had: shown as claimed today, never offered again")
    for _, f in ipairs(flags) do R.setFlag(f, false, ss) end
  end
  if eventDay then
    local ep = limitedAt(base + eventDay * 86400)[1]
    local e = ep.special
    local i
    for k, p in ipairs(Sl.prizes()) do if p == ep then i = k end end
    ss.party = {}
    ok, why = Sl.redeem(ss, i)
    local m = ss.party[1]
    T.check(ok and why == "party" and m and m.otName == e.ot and m.otId == e.id and m.level == e.level
      and m.moves and m.moves[1] == Cs:id("moves", "MOVE_" .. e.moves[1]) and m.modernFatefulEncounter == true
      and m.metLocation == 0xFF and not P.isShiny(m),
      "an event Pokémon as it was given out (" .. tostring(ep.name) .. ": " .. tostring(m and m.otName) .. " " .. tostring(m and m.otId) .. ")")
    T.check(ep.desc:find(e.ot, 1, true) ~= nil and ep.claimed, "its words name the trainer; claimed")
    ok, why = Sl.redeem(ss, i)
    T.check(not ok and why == "claimed", "claimed: not again")
    local later = false
    for k = 1, 60 do if limitedAt(base + (eventDay + k) * 86400)[1].key == e.key then later = true end end
    T.check(not later, "and never offered again")
  end
  -- (Ash-Greninja: the Sun / Moon Special Demo's, only with WoobleDex's Greninja, newer moves and Battle Bond)
  ;(function()
    local ash
    for _, e in ipairs(Sl.SPECIALS) do if e.key == "ashGreninja" then ash = e end end
    T.check(ash ~= nil and ash.ot == "Ash" and ash.id + 65536 * ash.sid == tonumber(ash.shownId) and ash.shownId == "131017"
      and ash.level == 36 and ash.gender == "M" and ash.battleBond and ash.dex == 658,
      "Ash-Greninja: OT Ash, ID 131017 (65481 and secret ID 1), Lv. 36, male, Battle Bond")
    local offered = false
    for k = 0, 150 do
      local o = limitedAt(base + k * 86400)[1]
      if o and o.special and o.special.key == "ashGreninja" then offered = true end
    end
    T.check(not offered, "without WoobleDex: never offered")
    -- (WoobleDex stood in for: a species this game has, the newer moves' numbers, Battle Bond)
    local kept, bond0, num0, rng0 = {}, Sl.deps.battleBond, Sl.deps.moveNum, Sl.rng
    -- (dice that vary: the scripted ones roll 1, a personality of 0, female every time)
    local seed = 12345
    Sl.rng = function(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
    for i, e in ipairs(Sl.SPECIALS) do kept[i] = e end
    local stand = {}
    for k, v in pairs(ash) do stand[k] = v end
    stand.dex = 6   -- (Charizard: seven in eight male, as Greninja)
    for i = #Sl.SPECIALS, 1, -1 do Sl.SPECIALS[i] = nil end
    Sl.SPECIALS[1] = stand
    local given, answer = {}, true
    Sl.deps.battleBond = function()
      return function(m) given[#given + 1] = m return answer end
    end
    local NUM = { WATER_SHURIKEN = Cs:id("moves", "MOVE_WATER_GUN"), NIGHT_SLASH = Cs:id("moves", "MOVE_SLASH") }
    Sl.deps.moveNum = function(mv) return NUM[mv] end
    slotsSave.data = {}
    Sl.setTickets(5000)
    local day = base + 200 * 86400
    local ap = limitedAt(day)[1]
    T.check(ap and ap.special == stand and ap.desc:find("131017", 1, true) and ap.desc:find(X._test.i18n("slots.event.battleBond"), 1, true),
      "with it: offered, its words with the ID and Battle Bond (" .. tostring(ap and ap.desc) .. ")")
    local ai
    for k, p in ipairs(Sl.prizes()) do if p == ap then ai = k end end
    ss.party = {}
    ok, why = Sl.redeem(ss, ai)
    local m = ss.party[1]
    T.check(ok and why == "party" and m and m.otName == "Ash" and m.otId == 65481 and m.otSecretId == 1 and m.level == 36
      and P.gender(m.species, m.personality) == "M" and not P.isShiny(m) and m.modernFatefulEncounter == true,
      "redeemed: Ash's, ID 65481 / 1, Lv. 36, male, not shiny, a fateful encounter")
    T.check(m and m.moves[1] == NUM.WATER_SHURIKEN and m.moves[2] == Cs:id("moves", "MOVE_AERIAL_ACE")
      and m.moves[3] == Cs:id("moves", "MOVE_DOUBLE_TEAM") and m.moves[4] == NUM.NIGHT_SLASH,
      "its four moves, the newer ones by WoobleDex's numbers")
    T.check(#given == 1 and given[1] == m, "Battle Bond given to it, once")
    -- (Battle Bond refused: nothing made, no tickets taken)
    slotsSave.data = {}
    Sl.setTickets(5000)
    answer = false
    ap = limitedAt(day + 86400)[1]
    for k, p in ipairs(Sl.prizes()) do if p == ap then ai = k end end
    ss.party = {}
    ok, why = Sl.redeem(ss, ai)
    T.check(not ok and why == "unavailable" and #ss.party == 0 and Sl.tickets() == 5000 and not ap.claimed,
      "Battle Bond refused: no Greninja, the tickets kept")
    -- (a newer move the game can't find: not offered)
    Sl.deps.moveNum = function() return nil end
    ap = limitedAt(day + 2 * 86400)[1]
    T.check(not (ap and ap.special == stand), "a newer move unknown: not offered")
    for i = #Sl.SPECIALS, 1, -1 do Sl.SPECIALS[i] = nil end
    for i, e in ipairs(kept) do Sl.SPECIALS[i] = e end
    Sl.deps.battleBond, Sl.deps.moveNum, Sl.rng = bond0, num0, rng0
    slotsSave.data = {}
    Sl.setTickets(5000)
  end)()
  -- (the 10th Anniversary Pokémon and the day's own: once each)
  local an = lim[2]
  Sl.refresh(ss, base)
  local ai
  for k, p in ipairs(Sl.prizes()) do if p.key == an.key then ai = k end end
  ss.party = {}
  ok, why = Sl.redeem(ss, ai)
  T.check(ok and ss.party[1] and ss.party[1].otName == "10 ANIV" and ss.party[1].level == 70, "a 10th Anniversary Pokémon")
  local di
  for k, p in ipairs(Sl.prizes()) do if p.limited and p.kind == "item" then di = k end end
  ok = Sl.redeem(ss, di)
  ok, why = Sl.redeem(ss, di)
  T.check(not ok and why == "claimed", "the day's item: once that day")
  T.check(not limitedAt(base + 86400)[4].claimed, "the next day's: there to claim")
  Space.store = keptStore
  slotsSave.data = {}
end

-- the window: a spin by buttons, the reels stopping in order, the win paid once; the bet; a prize
s.money = 50000
slotsSave.data = {}
slotsSave.cw.data().chips = 5000
-- (every sound it plays queued to be made as it opens: a first play is the engine making it, which
-- stuttered the reels the first time two Bonus came down; the spin's and the tease's first)
local queued, prewarm0 = {}, X._test.env.prewarm
X._test.env.prewarm = function(names, priority)
  for _, n in ipairs(names) do
    if not queued[n] or priority < queued[n] then queued[n] = priority end
  end
end
-- (Meowth's tour of the Casino: seen -- its own checks are tests/casino_test.lua's; never the real Settings)
X._test.env.casinoTourSeen = function() return true end
X._test.env.casinoTourMark = function() end
X._test.env.casinoGifts = false   -- (Meowth's chips: tests/casino_test.lua's; here the bets are counted to the chip)
do
  local at
  for i, app in ipairs(st.grid) do if app.id == "slots" then at = i end end
  T.check(at ~= nil, "Slots on the home screen")
  D.launch("grid", at)
end
draw(30)
-- (the app is the Casino: its lobby, Rocket Slots the first game there)
local SW = D.window()
T.check(SW and SW.title == "R//OCKET.EXE" and SW.state.sub == nil, "R//OCKET.EXE opens at its lobby")
press("a")
draw(30)
X._test.env.prewarm = prewarm0
T.check(SW.state.id == "slots", "A: Rocket Slots, the lobby's first game")
SW = SW.state.sub
T.check(SW and SW.title == "Volt Switch Slots", "Volt Switch Slots opens")
do
  local f = io.open("mods/woob_os/src/apps/slots.lua", "rb")
  local src = f and f:read("*a") or ""
  if f then f:close() end
  local missing, named = {}, 0
  for n in src:gmatch('"(SE_[%u_]+)"') do
    named = named + 1
    if not queued[n] then missing[#missing + 1] = n end
  end
  T.check(named >= 20 and #missing == 0, "Slots: every sound it plays queued as it opens (" .. named .. " named; missing: "
    .. table.concat(missing, ", ") .. ")")
  local first = true
  for n, pr in pairs(queued) do
    local tease = n:find("^SE_NOTE_") or n == "SE_PIN" or n == "SE_BALL_TRAY_ENTER" or n == "SE_BALL_TRAY_BALL"
    if (tease and pr ~= 2) or (not tease and pr <= 2) then first = false end
  end
  T.check(first and queued.SE_NOTE_C_HIGH == 2, "the spin's and the tease's sounds first")
end
local sws = SW.state
T.eq(Sl.BETS[sws.bet], 5, "5 R-Chips a line to begin with")
for _ = 1, 4 do press("left") end
T.eq(sws.bet, 1, "Left: no smaller than the smallest")
T.eq(Sl.BETS[sws.bet], 1, "(1 R-Chip)")
for _ = 1, 5 do press("right") end
T.eq(sws.bet, 6, "Right: a bigger one (50 R-Chips)")
T.eq(Sl.LINE_SETS[sws.lines], 5, "five lines to begin with")
stopsFor(5, 5, 5, 5, 5)
press("a")
T.check(sws.spinning and slotsSave.cw.money(s) == 5000 - 250 and s.money == 50000, "A: spinning, the bet taken")
draw(40)
T.check(sws.stopped[1] == false or sws.stopped[1] == true, "(the reels turning)")
press("a")
draw(1)
T.check(sws.stopped[1] and not sws.stopped[5], "A again: the first reel stops")
for _ = 1, 900 do
  if not sws.spinning then break end
  draw(1)
end
do
  local want = Sl.result.pays
  T.check(not sws.spinning and sws.win and want >= 12500 and slotsSave.cw.money(s) == 4750 + want, "the reels stop: five Pikachu paid (" .. tostring(want) .. ")")
  T.check(sws.win.x >= 20 and sws.win.tier.key ~= "slots.win", "a big win (" .. tostring(sws.win.tier.key) .. ")")
end
draw(5)
T.check(Sl.tickets() >= 80, "and tickets (" .. Sl.tickets() .. ")")
do
  local mid = true
  for r = 1, 5 do mid = mid and Sl.REELS[r][((math.floor(sws.pos[r] + 0.5) - 1) % 30) + 1] == 5 end
  T.check(mid, "the reels show five Pikachu on the line")
end
press("start")
T.check(sws.table, "START: the pay table")
draw(2)
press("b")
T.check(not sws.table and D.window() and D.window().state.sub == SW, "B: back to the machine")
-- the lines: Up / Down, the LINES button going round
press("up")
press("up")
T.eq(Sl.LINE_SETS[sws.lines], 20, "Up: twenty lines")
press("up")
T.eq(Sl.LINE_SETS[sws.lines], 20, "(no more than twenty)")
press("down")
T.eq(Sl.LINE_SETS[sws.lines], 10, "Down: ten")
SW.tap(2008)
T.eq(Sl.LINE_SETS[sws.lines], 20, "LINES: twenty")
SW.tap(2008)
T.eq(Sl.LINE_SETS[sws.lines], 1, "LINES again: round to one")
press("up")
do
  local m0 = slotsSave.cw.money(s)
  stopsFor(1, 2, 3, 4, 5)
  press("a")
  T.check(sws.spinning and slotsSave.cw.money(s) == m0 - 5 * Sl.BETS[sws.bet], "five lines: the bet five times")
  for _ = 1, 900 do
    if not sws.spinning then break end
    draw(1)
  end
  T.check(not sws.spinning, "(stopped)")
end
-- two Bonus down: the rest held back; three: the card, then the free spins run by themselves
do
  local B, wait = Sl.BONUS, 0
  sws.bet = 1
  draw(30)
  stopsFor(B, B, 1, 2, 3)
  press("a")
  T.check(sws.teaseFrom == 3 and sws.stopAt[3] - sws.stopAt[2] > 0.9, "two Bonus: the next reels held back")
  for _ = 1, 900 do
    if not sws.spinning then break end
    draw(1)
  end
  T.check(Sl.freeState() == nil and not sws.intro, "only two: nothing comes of it")
  draw(60)
  stopsFor(B, B, B, 1, 2)
  press("a")
  for _ = 1, 900 do
    if not sws.spinning then break end
    draw(1)
  end
  T.check(Sl.freeState() and Sl.freeState().left == Sl.FREE[3] and sws.intro and sws.intro.n == Sl.FREE[3], "three Bonus: free spins, their card")
  local betBefore = sws.bet
  press("right")
  T.eq(sws.bet, betBefore, "the bet can't change during free spins")
  local money0 = slotsSave.cw.money(s)
  for _ = 1, 3000 do
    if sws.spinning then break end
    draw(1)
  end
  T.check(sws.spinning and Sl.result.free and slotsSave.cw.money(s) >= money0, "the first one starts by itself, free")
  for _ = 1, 9000 do
    if not Sl.freeState() and not sws.spinning and not sws.intro then break end
    queue = { 1, 2, 3, 4, 5 }
    draw(1)
  end
  T.check(Sl.freeState() == nil and not sws.spinning, "they all run")
  T.check(sws.outro and sws.outro.total >= 0, "the card with what they won")
  draw(600)
  T.check(not sws.outro, "and it goes")
  -- Auto
  local m0 = slotsSave.cw.money(s)
  press("select")
  T.check(sws.auto, "SELECT: Auto")
  -- (locked -- the Kanto Gear's panel while the game above isn't free: nothing staked by itself -- AUDIT_TODO M4)
  do
    local cx = D.state().ctx
    cx.locked = function() return true end
    for _ = 1, 600 do
      queue = { 1, 2, 3, 4, 5 }
      draw(1)
    end
    T.check(not sws.spinning and slotsSave.cw.money(s) == m0, "locked: Auto waits, nothing staked")
    cx.locked = nil
  end
  for _ = 1, 3000 do
    if sws.spinning then break end
    queue = { 1, 2, 3, 4, 5 }
    draw(1)
  end
  T.check(sws.spinning and slotsSave.cw.money(s) < m0, "it spins by itself")
  press("select")
  T.check(not sws.auto, "SELECT again: off")
  for _ = 1, 900 do
    if not sws.spinning then break end
    draw(1)
  end
  draw(400)
  T.check(not sws.spinning, "and it stops at that")
  -- the code: 12 free spins on the next spin
  local CODE = { "up", "up", "down", "down", "left", "right", "left", "right", "start" }
  local function enter(list)
    for _, k in ipairs(list) do
      press(k)
      draw(2)
    end
  end
  T.check(not Sl.cheatArmed(), "(no code yet)")
  enter({ "up", "up", "down", "left", "right", "left", "right", "start" })
  T.check(not Sl.cheatArmed() and sws.table, "a wrong order: only what the buttons do, START's pay table")
  press("b")
  draw(2)
  sws.bet, sws.lines = 2, 2
  enter({ "up", "a" })
  draw(400)
  T.check(not Sl.cheatArmed(), "another button in the middle starts it over")
  sws.bet, sws.lines = 2, 2
  enter({ "up", "up", "up" })
  sws.bet, sws.lines = 2, 2
  enter({ "down", "down", "left", "right", "left", "right", "start" })
  T.check(Sl.cheatArmed() and not sws.table, "the code: armed, and its START doesn't open the pay table")
  T.check(sws.toast ~= nil and not sws.toast.bad, "it says so")
  T.check(sws.bet == 2 and sws.lines == 2, "the bet and lines as they were")
  local m1 = slotsSave.cw.money(s)
  stopsFor(1, 2, 3, 4, 5)
  press("a")
  T.check(sws.spinning and slotsSave.cw.money(s) == m1 - Sl.BETS[2] * Sl.LINE_SETS[2], "the next spin costs what it costs")
  T.check(Sl.result.freeAdded == 12 and Sl.freeState() and Sl.freeState().left == 12, "and gives 12 free spins")
  T.check(not Sl.cheatArmed(), "once")
  for _ = 1, 20000 do
    if Sl.freeState() == nil and not sws.spinning then break end
    queue = { 1, 2, 3, 4, 5 }
    draw(1)
  end
  T.check(Sl.freeState() == nil and not sws.spinning, "they all run")
  draw(600)
end
-- the garbage: idle, then spinning (warmed up)
local FrlgFont3 = require("src.ui.game3.frlg_font")
local realGlyph3 = FrlgFont3.drawGlyph
FrlgFont3.drawGlyph = function() return 7 end
draw(60)
local perIdle = garbageOf(120)
local perSpin = garbageOf(60, function()
  draw(150)
  stopsFor(1, 2, 3, 4, 5)
  SW.input(input({ "a" }, { "a" }), {})
  draw(30)
end)
draw(150)
T.check(not sws.spinning, "(the last spin done)")
press("r")
T.check(D.window() and D.window().state.id == "slots", "R: Slots has no way to the Prize Center of its own")
press("b")
press("start")
do
local casinoW = D.window()
T.check(casinoW and casinoW.state.id == "prizes", "B, then START in the lobby: the Casino's Prize Center")
local pws = casinoW.state.sub and casinoW.state.sub.state or {}
draw(60)
local perPrizes = garbageOf(120)
FrlgFont3.drawGlyph = realGlyph3
T.check(perIdle < 0.3 and perSpin < 0.3 and perPrizes < 0.3, ("Slots and the Prize Center draw next to no garbage (%.3f idle, %.3f spinning, %.3f the Prize Center KB a frame)"):format(
  perIdle, perSpin, perPrizes))
for i, p in ipairs(Sl.prizes()) do if p.id == 68 and p.kind == "item" then pws.cursor = i end end
local candies2 = Bag.get(s.bag, 68)
press("a")
T.check(Bag.get(s.bag, 68) == candies2 + 1, "A: a Rare Candy redeemed")
do
  local n, dir, id = D.padState()
  T.check(n >= 1 and dir == "in" and id == 68, "it appears on the pad")
end
for _, shape in ipairs({ { 480, 320 }, { 320, 480 }, { 900, 320 } }) do
  VP.width, VP.height = shape[1], shape[2]
  draw(2)
  T.check(not D.state().winFailed, "the Prize Center draws " .. shape[1] .. "x" .. shape[2])
  press("b")
  draw(2)
  T.check(not D.state().winFailed and casinoW.state.sub == nil, "the lobby draws " .. shape[1] .. "x" .. shape[2])
  press("start")
end
VP.width, VP.height = 480, 320
press("b")
T.check(D.window() and D.window().state.sub == nil, "B: from the Prize Center back to the Casino's lobby")
press("b")
T.check(D.window() == nil, "B again closes the Casino")
end

-- ------- the Hall of Fame: the game's records, newest first
do
  local Hl = X._test.hall
  local before = s.hallOfFameTeams
  s.hallOfFameTeams = nil
  T.eq(#Hl.teams(s), 0, "no team yet")
  local function rec(sp, lv) return { species = sp, level = lv, nickname = "M" .. sp, trainerId = 70000, personality = 5 } end
  s.hallOfFameTeams = { { rec(1, 50), rec(4, 51), rec(7, 52), rec(25, 53) }, { rec(130, 60), rec(6, 61) } }
  local stats0 = s.gameStats
  s.gameStats = { [10] = 7 }
  local teams = Hl.teams(s)
  T.check(#teams == 2 and teams[1].number == 7 and teams[2].number == 6, "newest first, numbered as the game counts them")
  T.check(#teams[1].members == 2 and teams[1].members[1].species == 130 and teams[2].members[4].level == 53, "their members")
  T.eq(teams[1].members[1].trainerId, 70000 % 65536, "the ID as the game shows it")
  T.check(teams[1].members[1].sameName == false, "a nickname: its species shown under it")
  do
    local plain = Hl.teams({ hallOfFameTeams = { { { species = 25, level = 5, nickname = require("src.core.game3.pokemon").name(25) } } } })
    T.check(plain[1].members[1].sameName == true, "no nickname: the name only once")
  end
  T.check(Apps.byId("hall").window ~= nil and Apps.byId("hall").available({ session = s, row = function() return nil end, mode = "pad" }),
    "a window now, wherever there's a team")
  T.check(D.openApp("hall"), "Hall of Fame opens")
  draw(3)
  local HW = D.window()
  local hs = HW.state
  press("right")
  T.eq(hs.pick, 2, "Right: the next Pokémon")
  press("right")
  T.eq(hs.pick, 2, "(the end of the team)")
  press("l")
  T.check(hs.team == 2 and hs.pick == 1, "L: the older team")
  press("down")
  T.eq(hs.pick, 4, "Down: the row below")
  press("l")
  T.eq(hs.team, 2, "(the oldest)")
  press("r")
  T.eq(hs.team, 1, "R: the newer one")
  -- (after the chosen one's animation has played: Emerald's MonAnim steps the engine's own code)
  draw(240)
  local kbHall = garbageOf(120)
  T.check(kbHall < 0.5, ("the Hall of Fame draws next to no garbage (%.3f KB a frame)"):format(kbHall))
  VP.width, VP.height = 320, 480
  draw(3)
  T.check(not D.state().winFailed, "draws in portrait")
  VP.width, VP.height = 480, 320
  draw(2)
  press("b")
  draw(60)
  T.check(D.window() == nil, "B closes it")
  s.hallOfFameTeams, s.gameStats = before, stats0
end

-- ------- Oak's PC (FireRed / LeafGreen): the counts and the game's own rating
if GAME == "firered" or GAME == "leafgreen" then
  local Ok, DexM = X._test.oak, require("src.core.game3.dex")
  local dex0 = s.dex
  s.dex = DexM.new and DexM.new() or {}
  local r0 = Ok.rating(s)
  T.check(r0.seen == 0 and r0.caught == 0 and #r0.words > 10 and not r0.complete, "nothing caught: Oak's first words (" .. r0.words .. ")")
  T.check(#r0.map == 151 and r0.map[1] == 0 and r0.toNext == 10 and r0.toward == 0, "the mosaic and the way to his next rating")
  T.check(Apps.byId("oak").window ~= nil, "a window now")
  D.openApp("oak")
  draw(3)
  T.check(D.window() and not D.state().winFailed, "Oak's PC draws")
  VP.width, VP.height = 320, 480
  draw(3)
  T.check(not D.state().winFailed, "and in portrait")
  VP.width, VP.height = 480, 320
  draw(2)
  press("b")
  draw(60)
  T.check(D.window() == nil, "B closes it")
  s.dex = dex0
end

-- ------- PC Games (another mod's screen): kept in a window instead of on the game's stack
do
  local H = X._test.pcgames
  T.check(H and not H.available(), "without the PC Games mod: no app")
  T.check(Apps.byId("pcgames").available() == false, "(its icon stays away)")
  local seen = { opens = 0, ticks = 0, draws = 0 }
  local ex = { openGames = function(game)
    seen.opens, seen.game = seen.opens + 1, game
    Stack.push("pc_solitaire", {
      isMenu = true,
      draw = function() seen.draws = seen.draws + 1 end,
      handleInput = function(inp)
        seen.a, seen.up, seen.held = inp:wasPressed("a"), inp:wasPressed("up"), inp:isDown("up")
        if inp:wasPressed("b") and seen.top then Stack.pop("pc_solitaire") end
      end,
      update = function(dt) seen.ticks, seen.dt = seen.ticks + 1, dt end,
    }, { fullscreen = true, hideBelow = true })
  end }
  local find0, game0 = H.find, H.game
  local theGame = {}
  H.find, H.game = function() return { exports = ex } end, function() return theGame end
  T.check(H.available() and Apps.byId("pcgames").available() == true, "with it: the app")
  local depth0 = Stack.depth()
  T.check(D.openApp("pcgames"), "PC Games opens in a window")
  draw(3)
  local PW = D.window()
  T.check(PW and PW.state.ok and seen.opens == 1 and seen.game == theGame, "that mod opened itself, for this game")
  T.check(Stack.depth() == depth0 and not Stack.has("pc_solitaire"), "its screen is in the window, not on the game's stack")
  H.draw()
  T.check(seen.draws == 1, "it draws when asked")
  D.input(input({ "a" }, { "a" }))
  T.check(seen.a == true, "A reaches it")
  D.input(input({}, {}))
  draw(2)
  T.check(seen.ticks >= 1 and seen.dt > 0 and seen.dt <= 0.1, "it runs, a frame at a time")
  T.check(PW.fullscreen == true, "across the whole monitor")
  do
    local function closeShown()
      for _, h in ipairs(X._test.kit.hits) do if h.kind == "winclose" then return true end end
      return false
    end
    draw(2)
    T.check(not closeShown(), "no close button until the pointer moves")
    T.check(PW.pointer("hover", 10, 10, 1) == false, "a touch or a move brings it (and goes on to the tap)")
    draw(2)
    T.check(closeShown(), "the close button")
    draw(240)
    T.check(not closeShown(), "and it goes again")
  end
  -- closing only pauses it: the next open carries on
  D.closeWindow()
  draw(60)
  T.check(D.window() == nil and H.open() and seen.opens == 1, "closed and open again: it carries on")
  D.openApp("pcgames")
  draw(3)
  seen.top = true
  press("b")
  draw(60)
  T.check(D.window() == nil, "it closes itself: the window goes")
  T.check(Stack.depth() == depth0, "the game's stack untouched")
  T.check(H.open() and seen.opens == 2, "and it starts afresh next time")
  H.reset()
  -- if it doesn't open the way we know, it's left to itself
  local pushed = false
  local real = ex.openGames
  ex.openGames = function() Stack.push("pc_other", { draw = function() end }, {}); pushed = true end
  T.check(H.open() == false and pushed and Stack.has("pc_other"), "some other way of opening: left alone")
  Stack.pop("pc_other")
  ex.openGames = real
  H.reset()
  H.find, H.game = find0, game0
end
draw(30)
Sl.store, Sl.rng = slotsStore0, slotsRng0
Sl.eventRng = slotsSave.eventRng0
slotsSave.cw.store = slotsSave.store0

-- ------- the GTS: strangers' Pokémon, the rules, Wonder Trade, deposits, listings (src/gts.lua), its window
do
local Gx = X._test.gts
local BxG = X._test.bx
local gtsSave = { data = {} }
function gtsSave.get(self, k) return self.data[k] end
function gtsSave.set(self, k, v) self.data[k] = v end
local gtsStore0, gtsRng0, gtsNow0 = Gx.store, Gx.rng, Gx.now
Gx.store = gtsSave
local lcg = 12345
Gx.rng = function(n)
  lcg = (lcg * 1103515245 + 12345) % 2147483648
  return lcg % n + 1
end
local gnow = 1800000000
Gx.now = function() return gnow end
local PokeG = require("src.core.game3.pokemon")
local function spOf(nat) return PokeG.speciesFromNational(nat) end
local frlgGame = GAME == "firered" or GAME == "leafgreen"
local gs = newSession()
gs.trainerId, gs.secretId, gs.name = 4321, 8765, "WOS"
gs.dex = { seen = {}, owned = {}, caught = {} }
Party.giveMon(gs, spOf(16), 10)
-- a stranger's Pokémon: theirs, with an origin (src/origin.lua)
do
  local recv = Gx.make(gs, spOf(63), 20, Gx.STRANGERS[1], 0x0ABC1234)
  T.check(recv and recv.otName == "Yuki" and recv.metLevel == 0 and recv.metLocation ~= 0xFE and (recv.maxHp or 0) > 0, "a stranger's Abra: their OT, hatched by them")
  T.check(PokeG.isTradedMon(recv, gs), "the game counts it as traded (more EXP; obedience by badges)")
end
-- what may go
ok, why = Gx.canSend(gs, BxG.addr("party", 1))
T.check(not ok and why == "last", "the last Pokémon stays (" .. tostring(why) .. ")")
Party.giveMon(gs, spOf(19), 10)
T.check(Gx.canSend(gs, BxG.addr("party", 2)), "with two, one may go")
do
  local egg = { species = spOf(19), isEgg = true, level = 1, hp = 10 }
  gs.party[3] = egg
  ok, why = Gx.canSend(gs, BxG.addr("party", 3))
  T.check(not ok and why == "egg", "an Egg stays (" .. tostring(why) .. ")")
  gs.party[3] = nil
  local box = Storage.ensure(gs).boxes[1]
  box.mons[1] = { species = spOf(152), level = 5, hp = 10 }
  ok, why = Gx.canSend(gs, BxG.addr("box", 1, 1))
  if frlgGame then
    T.check(not ok and why == "national", "FireRed: Chikorita needs the National Pokédex (" .. tostring(why) .. ")")
  else
    T.check(ok, "Emerald: Chikorita may go")
  end
  box.mons[1] = nil
end
-- Wonder Trade: a party slot, a box cell; again and again, the mix by tier
ok, why = Gx.wonder(gs, BxG.addr("party", 2))
local got = gs.party[2]
T.check(ok and got and PokeG.isTradedMon(got, gs), "Wonder Trade: a stranger's Pokémon in the slot (" .. tostring(why and why.otName) .. ")")
T.check(got.level >= 2 and got.level <= 100 and gs.dex.seen[tonumber(got.species)], "at a level near yours, in the Pokédex")
do
  local box = Storage.ensure(gs).boxes[1]
  local r = Party.giveMon({ party = {}, name = "WOS", trainerId = 4321 }, spOf(16), 12)
  local _, _, mon = Party.giveMon({ party = {}, name = "WOS", trainerId = 4321, dex = { seen = {}, owned = {}, caught = {} } }, spOf(16), 12)
  box.mons[2] = mon
  local okB, recvB = Gx.wonder(gs, BxG.addr("box", 2, 1))
  T.check(okB and box.mons[2] == recvB and recvB ~= mon, "Wonder Trade from a box: the cell holds theirs")
  local _ = r
end
do
  local counts, kanto = {}, true
  for _ = 1, 400 do
    local okW, recv = Gx.wonder(gs, BxG.addr("party", 2))
    if okW then
      local tier = Au.tierOf(tonumber(recv.species)) or "?"
      counts[tier] = (counts[tier] or 0) + 1
      if frlgGame and (PokeG.national(tonumber(recv.species)) or 0) > 151 then kanto = false end
    end
  end
  local legends = (counts.legendary or 0) + (counts.mythical or 0)
  T.check((counts.common or 0) > 100 and legends < 30, ("the mix: %d common, %d legendary or mythical of 400"):format(counts.common or 0, legends))
  T.check(kanto, "without the National Pokédex, FireRed gets only Kanto's 151")
end
-- the GTS: deposit, a fair ask answered, collected; an absurd one never, withdrawn
local pidgey = spOf(16)
local before = #gs.party
ok, why = Gx.deposit(gs, BxG.addr("party", 2), pidgey, 1, gnow)
T.check(ok and #gs.party == before - 1 and Gx.posted() and Gx.posted().matchAt, "deposited, asking for a Pidgey: off the party, a match coming")
ok, why = Gx.deposit(gs, BxG.addr("party", 1), pidgey, 1, gnow)
T.check(not ok and why == "busy", "one at a time")
T.check(not Gx.settle(gs, gnow + 1) and Gx.waiting() == 0, "not yet")
T.check(Gx.settle(gs, Gx.posted().matchAt) and Gx.waiting() == 1, "answered: it waits to be collected")
ok, why = Gx.withdraw(gs)
T.check(not ok and why == "traded", "it can't be withdrawn now")
local okC, recvC = Gx.collect(gs)
T.check(okC and tonumber(recvC.species) == pidgey and PokeG.isTradedMon(recvC, gs) and Gx.waiting() == 0 and not Gx.posted(),
  "collected: a stranger's Pidgey")
local mewtwo = spOf(150)
before = #gs.party
ok = Gx.deposit(gs, BxG.addr("party", #gs.party), mewtwo, 1, gnow)
T.check(ok and Gx.posted().matchAt == false, "asking a Mewtwo for that: nobody answers")
T.check(not Gx.settle(gs, gnow + 10 * 86400), "not even in ten days")
ok = Gx.withdraw(gs)
T.check(ok and #gs.party == before and not Gx.posted(), "withdrawn: it's back")
-- the strangers' listings: the same for the same half hour; answering one
do
  local a = Gx.offers(gs, gnow)
  local keys = {}
  for i, L in ipairs(a) do keys[i] = L.key .. ":" .. tostring(L.sp) .. ":" .. tostring(L.ask) end
  local b = Gx.offers(gs, gnow + 60)
  local same = #a == #b
  for i, L in ipairs(b) do same = same and keys[i] == L.key .. ":" .. tostring(L.sp) .. ":" .. tostring(L.ask) end
  T.check(#a >= 6 and same, "ten listings each half hour, the same within it (" .. #a .. ")")
  -- (one asking for something other than the first in the party: that one is the wrong Pokémon)
  local first = tonumber(gs.party[1].species)
  local L = a[1]
  for _, M in ipairs(a) do if M.ask ~= first then L = M break end end
  local range = Gx.LEVELS[L.levels]
  Party.giveMon(gs, L.ask, math.max(2, range[1]))
  local mineAddr = BxG.addr("party", #gs.party)
  ok, why = Gx.accept(gs, L, BxG.addr("party", 1))
  if first ~= L.ask then T.check(not ok and why == "wrong", "the wrong Pokémon: refused") end
  local list = Gx.offers(gs, gnow + 120)
  local canDo = false
  for _, M in ipairs(list) do if M.key == L.key then canDo = M.canDo end end
  T.check(canDo, "having what it asks: it can be answered")
  ok = Gx.accept(gs, L, mineAddr)
  T.check(ok and tonumber(gs.party[#gs.party].species) == L.sp, "answered: their Pokémon in its place")
  list = Gx.offers(gs, gnow + 180)
  local done = false
  for _, M in ipairs(list) do if M.key == L.key then done = M.done end end
  T.check(done, "and that listing is done")
end
-- fair both ways, whatever the player has: a low Rattata never buys a Lv. 49 Magmar
do
  local party0, n, fair, near, mine = gs.party, 0, true, true, 0
  local RANKS = { common = 1, uncommon = 2, rare = 3, prized = 4, legendary = 5, mythical = 6 }
  local function rank(sp) return RANKS[Au.tierOf(sp) or "uncommon"] end
  -- (the boxes empty: what's in one is asked for at its own level)
  local boxed = Storage.ensure(gs).boxes[1].mons
  Storage.ensure(gs).boxes[1].mons = {}
  for _, lv in ipairs({ 5, 27, 60, 100 }) do
    gs.party = {}
    for _, nat in ipairs({ 16, 19, 50 }) do Party.giveMon(gs, spOf(nat), lv) end
    for k = 1, 60 do
      local list = Gx.offers(gs, gnow + (lv * 100 + k) * 1800)
      for _, L in ipairs(list) do
        if os.getenv("GTS_LIST") and k <= 1 then print(lv, Gx.name(L.sp), L.tier, L.level, "<-", Gx.name(L.ask), L.levels, L.canDo) end
        n = n + 1
        local r = Gx.LEVELS[L.levels]
        if L.levels == 1 and L.level > 10 or L.levels ~= 1 and (L.level < r[1] or L.level > r[2])
          or rank(L.sp) > rank(L.ask) + 1 then
          fair = false
          print("unfair", L.sp, L.level, L.ask, L.levels)
        end
        if L.level > math.max(lv, 5) + 11 then near = false end
        if L.canDo then mine = mine + 1 end
      end
    end
  end
  T.check(n > 2000 and fair, "every listing asks for the offer's own ten levels and at most a tier less (" .. n .. ")")
  T.check(near, "and none far above the party")
  T.check(mine > n * 0.1, "some of them for Pokémon the player has (" .. mine .. " of " .. n .. ")")
  -- (kept for the half hour: a catch, a level gained, change nothing)
  local at = gnow + 99999 * 1800
  local function sig()
    local out = {}
    for i, L in ipairs(Gx.offers(gs, at)) do out[i] = L.sp .. ":" .. L.level .. ":" .. L.ask .. ":" .. L.levels end
    return table.concat(out, " ")
  end
  local one = sig()
  local kept = gtsSave.data.gts.offers
  Party.giveMon(gs, spOf(129), 50)
  T.eq(sig(), one, "a catch changes nothing until the next half hour")
  -- (the game started again: read back from the save)
  Gx.offers(gs, at + 1800)
  gtsSave.data.gts.offers = kept
  T.eq(sig(), one, "nor does starting the game again")
  gs.party = party0
  Storage.ensure(gs).boxes[1].mons = boxed
end
-- a deposit's ask far above its level: nobody answers
do
  Party.giveMon(gs, spOf(19), 5)
  local addr = BxG.addr("party", #gs.party)
  T.check(Gx.deposit(gs, addr, pidgey, #Gx.LEVELS, gnow) and Gx.posted().matchAt == false, "a Lv. 5 for a Lv. 91-100: nobody answers")
  Gx.withdraw(gs)
  T.check(Gx.deposit(gs, addr, pidgey, 2, gnow) and Gx.posted().matchAt, "for a Lv. 1-10: answered")
  Gx.withdraw(gs)
  table.remove(gs.party)
end
-- a trade evolution: Kadabra
do
  local kad = Gx.make(gs, spOf(64), 30, Gx.STRANGERS[2], 0x0BCD2345)
  T.eq(Gx.evolveTarget(gs, kad), spOf(65), "a Kadabra received evolves (Alakazam)")
end

-- the window: Wonder Trade by buttons, the search, the pad, the reveal; the tabs
Gx.store = gtsSave
gtsSave.data = {}
s.party = {}
Party.giveMon(s, spOf(16), 10)
Party.giveMon(s, spOf(19), 12)
local evolve0 = Gx.evolveTarget
Gx.evolveTarget = function() return nil end
do
  local at
  for i, app in ipairs(st.grid) do if app.id == "gts" then at = i end end
  T.check(at ~= nil, "GTS on the home screen")
  D.launch("grid", at)
end
draw(30)
local GW = D.window()
T.check(GW and GW.title == "GTS", "GTS opens")
local gw = GW.state
T.check(#gw.rows >= 2 and gw.tab == "wonder", "Wonder Trade: your Pokémon to choose from")
do
  -- (a page for the party, then one for each box: never the two mixed)
  local function only(loc) for _, r in ipairs(gw.rows) do if r.addr.loc ~= loc then return false end end return true end
  T.check(gw.box == 0 and only("party"), "the Party page first, the party alone")
  press("r")
  draw(2)
  T.check(gw.box == 1 and only("box"), "R: box 1, its Pokémon alone")
  press("l")
  T.check(gw.box == 0 and only("party") and gw.cursor == 1, "L: back to Party")
end
-- (a long list scrolled by hand stays where it's put until the cursor moves -- AUDIT_TODO H6)
do
  local keepRows, padded = gw.rows, {}
  for i = 1, 30 do padded[i] = keepRows[(i - 1) % #keepRows + 1] end
  gw.rows, gw.cursor, gw.top = padded, 1, 0
  draw(1)
  GW.scroll(-10 * 8)
  local put = gw.top
  draw(2)
  T.check(put > 1 and gw.top == put, "the GTS's list scrolled by hand: it stays (" .. tostring(put) .. ", " .. tostring(gw.top) .. ")")
  press("down")
  draw(1)
  T.check(gw.top <= gw.cursor - 1 and gw.cursor <= gw.top + gw.visible, "  the cursor moved: back in view")
  gw.rows, gw.cursor, gw.top = keepRows, 1, 0
  draw(1)
end
press("down")
press("a")
T.check(gw.confirm and gw.confirm.kind == "wonder", "A: send it?")
press("a")
T.check(gw.search and not gw.search.found, "yes: searching the world")
draw(20)
press("a")
draw(2)
T.check(gw.search and gw.search.found, "A skips the search: found")
do
  local n, dir, _, _, kind = D.padState()
  T.check(n >= 1 and kind == "ball", "the Poké Balls cross the pad (" .. tostring(dir) .. ")")
end
for _ = 1, 300 do
  if gw.reveal then break end
  draw(1)
end
T.check(gw.reveal and gw.reveal.mon == s.party[2], "the newcomer revealed, in your party")
press("a")
T.check(not gw.reveal, "A: done")
-- (closed during a reveal with a trade evolution waiting: it still evolves, without its scene -- AUDIT_TODO M3)
do
  local now0, got = Gx.evolveNow, nil
  Gx.evolveNow = function(_, mon, target) got = { mon, target } end
  local m = s.party[2]
  gw.reveal = { mon = m, evolve = 65 }
  GW.close()
  T.check(got and got[1] == m and got[2] == 65 and not gw.reveal, "closed mid-reveal: the trade evolution still happens")
  got = nil
  GW.close()
  T.eq(got, nil, "  once")
  Gx.evolveNow = now0
end
local FrlgFont4 = require("src.ui.game3.frlg_font")
local realGlyph4 = FrlgFont4.drawGlyph
FrlgFont4.drawGlyph = function() return 7 end
draw(60)
local perWonder = garbageOf(120)
press("start")
T.eq(gw.tab, "browse", "START: the GTS listings")
draw(60)
local perBrowseG = garbageOf(120)
press("start")
T.eq(gw.tab, "deposit", "START: My Deposit")
draw(60)
local perDeposit = garbageOf(120)
FrlgFont4.drawGlyph = realGlyph4
T.check(perWonder < 0.3 and perBrowseG < 0.3 and perDeposit < 0.3,
  ("GTS draws next to no garbage (%.3f, %.3f, %.3f KB a frame)"):format(perWonder, perBrowseG, perDeposit))
for _, shape in ipairs({ { 480, 320 }, { 320, 480 }, { 900, 320 } }) do
  VP.width, VP.height = shape[1], shape[2]
  for _ = 1, 3 do
    draw(2)
    press("start")
  end
  T.check(not D.state().winFailed, "GTS draws " .. shape[1] .. "x" .. shape[2])
end
VP.width, VP.height = 480, 320
-- (by touch: a request's sheet closes from its corner or the dim round it, even with nothing to pick; the
-- picker's Back)
do
  gw.sheet, gw.request, gw.species = "species", { name = "X" }, {}
  draw(2)
  local n = 0
  for _, h in ipairs(X._test.kit.hits) do if h.kind == "win" and h.arg == 2014 then n = n + 1 end end
  T.check(n >= 2, "the sheet's Cancel and the dim round it")
  GW.tap(2016)
  T.eq(gw.sheet, "species", "a tap on the card itself: still there")
  GW.tap(2014)
  T.check(gw.sheet == nil and gw.request == nil, "Cancel: closed")
  gw.picking = { purpose = "accept", listing = { offerName = "X" } }
  local hasBox = false
  for _, h in ipairs(GW.hints()) do if h[1] == "L R" then hasBox = true end end
  T.check(not hasBox, "answering a listing: no L R Box in the hints")
  gw.picking = { purpose = "deposit" }
  hasBox = false
  for _, h in ipairs(GW.hints()) do if h[1] == "L R" then hasBox = true end end
  T.check(hasBox, "choosing a deposit: L R Box")
  draw(2)
  T.check(hitAt(2015) ~= nil, "choosing a Pokémon: a Back")
  GW.tap(2015)
  T.eq(gw.picking, nil, "Back: done choosing")
  draw(2)
end
press("b")
T.check(D.window() == nil, "B closes the GTS")
draw(30)
Gx.evolveTarget = evolve0
Gx.store, Gx.rng, Gx.now = gtsStore0, gtsRng0, gtsNow0
end

-- ------- the Pokémon model (src/boxes.lua, on the engine's Storage)
local Bx = X._test.bx
-- (a move's type in WoobOS's words, as the Pokémon's own beside it -- not the cart's six capitals: AUDIT_TODO H9)
do
  local Ti = X._test.i18n
  local rec = Bx.moveRecord(85, Ti)
  T.check(rec and rec.typeId == 13 and rec.typeName == Ti("type.13") and rec.typeName ~= "ELECTR",
          "Thunderbolt's type on the summary: " .. tostring(rec and rec.typeName))
end
-- (the PC's box count: the engine's, raised to 40 by WoobleDex's Bigger PC)
do
  local St = require("src.core.game3.storage")
  local n0 = St.TOTAL_BOXES_COUNT
  T.eq(Bx.BOXES, tonumber(n0) or 14, "the PC's own number of boxes")
  St.TOTAL_BOXES_COUNT = 40
  local bs = { party = {}, storage = St.new() }
  St.ensure(bs)
  T.eq(Bx.BOXES, 40, "WoobleDex's Bigger PC: 40 boxes")
  Bx.setCurrent(bs, 30)
  T.eq(Bx.current(bs), 30, "box 30 can be the current one")
  Bx.setCurrent(bs, 41)
  T.eq(Bx.current(bs), 1, "and past 40 it comes round to 1")
  local addr = Bx.addr("box", 30, 40)
  T.check(addr and addr.boxId == 40 and addr.slot == 30 and Bx.addr("box", 30, 40) == addr, "box 40's places, made once")
  St.TOTAL_BOXES_COUNT = n0
  T.eq(Bx.BOXES, tonumber(n0) or 14, "back to the PC's own")
end
local function newMon(species, hp, extra)
  local m = { species = species, level = 10, hp = hp, maxHp = 30, moves = { 33, 45 }, personality = 1234, otId = 1 }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end
local p1, p2, p3 = newMon(1, 30), newMon(4, 0), newMon(7, 12)
s.party = { p1, p2, p3 }
do
  local b1 = Bx.boxMons(s, 1)
  for i = 1, Bx.SLOTS do b1[i] = nil end
  b1[1], b1[2], b1[7] = newMon(16, 5), newMon(19, 30), newMon(25, 30)
end
local held, why2
held = Bx.take(s, { Bx.addr("party", 3) })
T.check(held and held.n == 1 and #s.party == 2, "take a party Pokémon: the party packs up")
T.check(Bx.place(s, held, Bx.addr("box", 3, 1)), "deposit: into box 1, slot 3")
T.check(Bx.get(s, Bx.addr("box", 3, 1)) == p3 and p3.hp == 30, "there, and healed")
held, why2 = Bx.take(s, { Bx.addr("party", 1) })
T.check(not held and why2 == "last_usable", "the last Pokémon that can battle stays (" .. tostring(why2) .. ")")
held = Bx.take(s, { Bx.addr("box", 2, 1) })
T.check(Bx.place(s, held, Bx.addr("party", 6)) and #s.party == 3, "withdraw: onto the party's end")
do
  local h = Bx.take(s, { Bx.addr("box", 1, 1) })
  local ok, back = Bx.place(s, h, Bx.addr("party", 2))
  T.check(ok and back and back.mons[1] == p2 and s.party[2].species == 16, "a swap: the one there comes to the hand")
  T.check(Bx.place(s, back, Bx.addr("box", 1, 1)) and Bx.get(s, Bx.addr("box", 1, 1)) == p2,
    "and goes down where the first was")
end
do
  s.party[3].heldItem = 121
  local h = Bx.take(s, { Bx.addr("party", 3) })
  local ok, w = Bx.place(s, h, Bx.addr("box", 10, 1))
  T.check(not ok and w == "mail", "a Pokémon holding mail stays out of the boxes")
  Bx.putBack(s, h)
  T.check(#s.party == 3 and s.party[3].heldItem == 121, "put back where it was")
  s.party[3].heldItem = nil
end
-- a group of four keeps its shape
do
  local b2 = Bx.boxMons(s, 2)
  b2[1], b2[2], b2[7], b2[8] = newMon(41, 30), newMon(42, 30), newMon(43, 30), newMon(44, 30)
  local h = Bx.take(s, { Bx.addr("box", 1, 2), Bx.addr("box", 2, 2), Bx.addr("box", 7, 2), Bx.addr("box", 8, 2) })
  T.check(h and h.n == 4 and Bx.count(s, 2) == 0, "a group of four taken")
  local ok, w = Bx.fits(s, h, Bx.addr("box", 6, 3))
  T.check(not ok and w == "no_room", "past the box's edge: no room")
  T.check(Bx.place(s, h, Bx.addr("box", 5, 3)), "into box 3 at the fifth slot")
  local b3 = Bx.boxMons(s, 3)
  T.check(b3[5] and b3[6] and b3[11] and b3[12] and b3[5].species == 41 and b3[12].species == 44,
    "in the same 2 x 2 shape")
end
do
  for i = #s.party + 1, 5 do s.party[i] = newMon(50 + i, 30) end
  local h = Bx.take(s, { Bx.addr("box", 5, 3), Bx.addr("box", 6, 3) })
  local ok, w = Bx.place(s, h, Bx.addr("party", 6))
  T.check(not ok and w == "no_room", "two into a party with one place left: no room")
  Bx.putBack(s, h)
  T.check(Bx.get(s, Bx.addr("box", 5, 3)) ~= nil and Bx.get(s, Bx.addr("box", 6, 3)) ~= nil, "put back in their box")
  for i = 5, 4, -1 do s.party[i] = nil end
end
do
  local b4 = Bx.boxMons(s, 4)
  b4[1], b4[2] = newMon(60, 30, { isEgg = true }), newMon(61, 30)
  local ok, w = Bx.release(s, Bx.addr("box", 1, 4))
  T.check(not ok and w == "egg", "an Egg can't be released")
  T.check(Bx.release(s, Bx.addr("box", 2, 4)) and Bx.count(s, 4) == 1, "Release")
end
do
  Bag.add(s.bag, POTION, 2)
  local m = Bx.get(s, Bx.addr("box", 5, 3))
  T.check(Bx.giveItem(s, m, POTION) and m.heldItem == POTION and Bag.get(s.bag, POTION) == 1, "give a Potion to hold")
  local ok, w = Bx.giveItem(s, m, POTION)
  T.check(not ok and w == "holding", "one item at a time")
  T.check(Bx.takeItem(s, m) and not m.heldItem and Bag.get(s.bag, POTION) == 2, "take it back to the Bag")
  local ok2, w2 = Bx.giveItem(s, m, keyItem)
  T.check(not ok2 and w2 == "cant_hold", "a key item can't be held")
  local info = Bx.info(m, X._test.env.T)
  T.check(info and info.name ~= "" and info.levelText ~= "", "the preview's words (" .. tostring(info and info.name) .. ")")
  T.check(info.dmax == nil and not info.gmax, "no Dynamax row without WoobleDex")
  -- (WoobleDex's exports.dynamax, stood in: kept for the window's draws below, the row and the badge)
  local Dx = { canDynamax = function() return true end, level = function() return 7 end,
               canGigantamax = function(mon) return mon == m end }
  Bx.dynamax = function() return Dx end
  Bx.galar = function() return false end
  Bx.forget(m)
  T.check(Bx.info(m, X._test.env.T).dmax == nil, "WoobleDex without Galar Rising: no Dynamax row (AUDIT_TODO M11)")
  Bx.galar = function() return true end
  Bx.forget(m)
  info = Bx.info(m, X._test.env.T)
  T.check(info.dmax == 7 and info.gmax == true, "the Dynamax Level and the G-Max Factor in the preview")
  Dx.canDynamax = function(mon) return mon ~= m end
  Bx.forget(m)
  T.check(Bx.info(m, X._test.env.T).dmax == nil, "no row for a Pokémon that can't Dynamax")
  Dx.canDynamax = function() return true end
  Bx.forget(m)
  -- (a shiny: the grid's sparkle asks once per Pokémon, forgotten with the rest)
  T.check(Bx.shiny(m) == false, "not shiny: no sparkle on its icon")
  m.isShiny = true
  T.check(Bx.shiny(m) == false, "kept per Pokémon")
  Bx.forget(m)
  T.check(Bx.shiny(m) == true and Bx.info(m, X._test.env.T).shiny == true, "shiny: the sparkle on its icon and in the preview")
  -- (one in box 1 too, so the window's draws below draw a sparkle)
  local first = Bx.get(s, Bx.addr("box", 1, 1))
  if first then first.isShiny = true; Bx.forget(first) end
end
Bx.rename(s, 3, "TEAM")
Bx.setWallpaper(s, 3, 5)
T.check(Bx.boxName(s, 3) == "TEAM" and Bx.wallpaper(s, 3) == 5, "rename a box, its wallpaper")
T.check(pcall(Bx.sendBox, s), "the box caught Pokémon go to")

-- ------- the Boxes window: modes, carrying, a group, the pointer, the pad, coming back
Bx.setCurrent(s, 1)
st.focus, st.dockCursor = "dock", 1
D.input(input({}, {}))
press("a")
draw(30)
local BW = D.window()
T.check(BW and BW.title == "Boxes", "Boxes over a session")
-- the pad's Poké Ball: it drops on, its button glows red
do
  local seen = {}
  for _ = 1, 150 do
    draw(1)
    seen[D.ballState()] = true
    if D.ballState() == "on" then break end
  end
  T.check(seen.drop and D.ballState() == "on", "Boxes: the Poké Ball drops onto the pad and stays")
end
local bst = BW.state
T.eq(bst.mode, BW.SELECT, "Select first")
press("select")
T.eq(bst.mode, BW.SWAP, "SELECT: Swap")
press("select")
T.eq(bst.mode, BW.DRAG, "SELECT again: Drag")
press("select")
T.eq(bst.mode, BW.SELECT, "and round to Select")
bst.area, bst.bi = "box", 1
press("a")
T.check(bst.sheet and bst.sheet.kind == "actions", "Select: A on a Pokémon, its options")
draw(2)
press("b")
T.check(bst.sheet == nil and D.window() == BW, "B: closed, the window stays")
-- Swap: pick up, move, put down
press("select")
local moved = Bx.get(s, Bx.addr("box", 1, 1))
press("a")
T.check(bst.held and bst.held.mons[1] == moved, "Swap: A picks it up")
press("right")
press("right")
press("right")
press("a")
T.check(bst.held == nil and Bx.get(s, Bx.addr("box", 4, 1)) == moved, "A puts it down three along")
-- Swap onto another: the two trade places (twice: back as they were)
do
  local k
  for i = 1, Bx.SLOTS do if i ~= 4 and Bx.get(s, Bx.addr("box", i, 1)) then k = i; break end end
  local other = Bx.get(s, Bx.addr("box", k, 1))
  for round = 1, 2 do
    local a, b = round == 1 and 4 or k, round == 1 and k or 4
    bst.area, bst.bi = "box", a
    press("a")
    bst.bi = b
    press("a")
  end
  T.check(bst.held == nil and Bx.get(s, Bx.addr("box", 4, 1)) == moved and Bx.get(s, Bx.addr("box", k, 1)) == other,
    "Swap onto another: they trade places, nothing left in the hand")
  -- a party Pokémon onto a box one: the box one takes its place in the party
  local p2 = s.party[2]
  bst.area, bst.pi = "party", 2
  press("a")
  bst.area, bst.bi = "box", k
  press("a")
  T.check(bst.held == nil and s.party[2] == other and Bx.get(s, Bx.addr("box", k, 1)) == p2,
    "party onto box: the two trade places, the same party slot")
  bst.area, bst.pi = "party", 2
  press("a")
  bst.area, bst.bi = "box", k
  press("a")
  T.check(s.party[2] == p2 and Bx.get(s, Bx.addr("box", k, 1)) == other, "and back")
end
-- carrying across boxes; B puts back
bst.bi = 4
press("a")
press("r")
T.eq(bst.box, 2, "R: the next box, while carrying")
press("b")
T.check(bst.held == nil and Bx.get(s, Bx.addr("box", 4, 1)) == moved, "B: back where it was")
press("l")
-- a party Pokémon into a box: the pad's Poké Ball glows red while it's carried, green once it's down
bst.area, bst.pi = "party", 3
local pm = s.party[3]
draw(1)
T.eq(select(2, D.ballState()), nil, "the pad's Poké Ball: unlit at rest")
press("a")
draw(1)
T.eq(select(2, D.ballState()), "moving", "carrying: the ball glows red")
bst.area, bst.bi = "box", 30
press("a")
draw(1)
T.check(Bx.get(s, Bx.addr("box", 30, 1)) == pm and select(2, D.ballState()) == "moved" and D.padState() == 0,
  "put down: green, and nothing crosses the pad")
-- Drag: hold A over a rectangle, let go, carry the group to another box
press("select")
T.eq(bst.mode, BW.DRAG, "Drag")
do
  local b3 = Bx.boxMons(s, 3)
  local want = Bx.count(s, 3)
  bst.box = 3
  Bx.setCurrent(s, 3)
  bst.area, bst.bi = "box", 5
  D.input(input({ "a" }, { "a" }))
  D.input(input({ "right" }, { "a", "right" }))
  D.input(input({}, { "a" }))
  D.input(input({ "down" }, { "a", "down" }))
  D.input(input({}, { "a" }))
  T.check(bst.rect and bst.rect.b == 12, "held A: a rectangle (" .. tostring(bst.rect and bst.rect.b) .. ")")
  D.input(input({}, {}))
  T.check(bst.held and bst.held.n == 4 and Bx.count(s, 3) == want - 4, "let go: the four in the hand")
  press("l")
  T.eq(bst.box, 2, "L: box 2")
  bst.area, bst.bi = "box", 15
  press("a")
  local b2 = Bx.boxMons(s, 2)
  T.check(bst.held == nil and b2[15] and b2[16] and b2[21] and b2[22], "A: down together, the same shape")
  T.check(b3[5] == nil, "and gone from box 3")
end
-- (AUDIT_TODO H1, H2: never a Pokémon lost from the hand)
do
  local function total()
    local n = #s.party + (bst.held and bst.held.n or 0)
    for b = 1, Bx.BOXES do n = n + Bx.count(s, b) end
    return n
  end
  local boxWas = bst.box
  -- (Drag: a tap on another Pokémon while a held A stretches a rectangle doesn't take a second hand)
  bst.box = 3
  Bx.setCurrent(s, 3)
  -- (two Pokémon of its own, in empty cells: the rectangle's and the tap's)
  local first, second, made = nil, nil, {}
  for i = 1, Bx.SLOTS do
    if not Bx.get(s, Bx.addr("box", i, 3)) then
      local copy = {}
      for k, v in pairs(s.party[1]) do copy[k] = v end
      Bx.boxMons(s, 3)[i] = copy
      made[#made + 1] = copy
      if not first then first = i else second = i break end
    end
  end
  local n0 = total()
  T.check(first and second, "box 3 has two Pokémon to try it with")
  local other = Bx.get(s, Bx.addr("box", second, 3))
  bst.area, bst.bi = "box", first
  D.input(input({ "a" }, { "a" }))
  T.check(bst.rect and bst.rect.keys, "held A: a rectangle started")
  BW.tap(BW.A.BOX + second)
  D.input(input({}, {}))
  T.eq(total(), n0, "a tap while A stretches a rectangle: no Pokémon lost (" .. n0 .. ")")
  T.check(Bx.get(s, Bx.addr("box", second, 3)) == other or (bst.held and bst.held.mons[1] == other),
          "  the tapped one where it was, or alone in the hand")
  if bst.held then press("b") end
  T.check(bst.held == nil and total() == n0, "  B: all back")
  for b = 1, Bx.BOXES do
    for i = 1, Bx.SLOTS do
      local m = Bx.get(s, Bx.addr("box", i, b))
      for _, c in ipairs(made) do if m == c then Bx.boxMons(s, b)[i] = nil end end
    end
  end
  -- (one holding mail, the party filled while it's in the hand: it stays in the hand, then goes to a box on close)
  local keepParty = {}
  for i, m in ipairs(s.party) do keepParty[i] = m end
  local mailMon = s.party[2]
  local mailWas, itemWas = mailMon.heldItem, mailMon.item
  mailMon.heldItem, mailMon.item = 121, 121
  bst.area, bst.pi = "party", 2
  D.input(input({ "a" }, { "a" }))
  D.input(input({}, {}))
  T.check(bst.held and bst.held.mons[1] == mailMon, "a party Pokémon holding mail in the hand")
  -- (nothing that gives Pokémon is settled meanwhile)
  local settles, settle0 = 0, Au.settle
  Au.settle = function(...) settles = settles + 1 return 0 end
  X._test.tick()
  T.eq(settles, 0, "  the tick holds R-Bay's results back while one is carried")
  local filler = {}
  while #s.party < 6 do
    local m = s.party[1]
    local copy = {}
    for k, v in pairs(m) do copy[k] = v end
    copy.heldItem, copy.item = 0, 0
    s.party[#s.party + 1] = copy
    filler[#filler + 1] = copy
  end
  local n1 = total()
  press("b")
  T.check(bst.held and bst.held.mons[1] == mailMon and total() == n1, "B with nowhere to go: it stays in the hand, not lost")
  BW.close()
  local found = false
  for b = 1, Bx.BOXES do
    for i = 1, Bx.SLOTS do if Bx.get(s, Bx.addr("box", i, b)) == mailMon then found = true end end
  end
  T.check(found and bst.held == nil, "closed: it goes to a box rather than being dropped")
  X._test.tick()
  T.check(settles >= 1, "  and the tick settles again once nothing's carried")
  Au.settle = settle0
  -- (put things back as they were)
  for b = 1, Bx.BOXES do
    for i = 1, Bx.SLOTS do
      if Bx.get(s, Bx.addr("box", i, b)) == mailMon then Bx.boxMons(s, b)[i] = nil end
    end
  end
  for i = #s.party, 1, -1 do s.party[i] = nil end
  for i, m in ipairs(keepParty) do s.party[i] = m end
  mailMon.heldItem, mailMon.item = mailWas, itemWas
  bst.box = boxWas
  Bx.setCurrent(s, boxWas)
end
-- the pointer: Swap, drag one Pokémon onto an empty cell
press("select")
press("select")
T.eq(bst.mode, BW.SWAP, "Swap again")
draw(1)
do
  local function cellHit(i)
    for _, h in ipairs(st.hit) do if h.kind == "win" and h.arg == BW.A.BOX + i then return h end end
  end
  local from, to = cellHit(15), cellHit(1)
  local m = Bx.get(s, Bx.addr("box", 15, 2))
  local fx, fy, tx, ty = from[1] + from[3] / 2, from[2] + from[4] / 2, to[1] + to[3] / 2, to[2] + to[4] / 2
  D.pointer({ id = 9, phase = "pressed", x = fx, y = fy })
  D.pointer({ id = 9, phase = "moved", x = (fx + tx) / 2, y = (fy + ty) / 2 })
  T.check(bst.held and bst.held.mons[1] == m, "a drag lifts it")
  D.pointer({ id = 9, phase = "moved", x = tx, y = ty })
  draw(1)
  D.pointer({ id = 9, phase = "released", x = tx, y = ty })
  T.check(bst.held == nil and Bx.get(s, Bx.addr("box", 1, 2)) == m, "and drops it where it's let go")
  local chip
  for _, h in ipairs(st.hit) do if h.kind == "win" and h.arg == BW.A.MODE + BW.DRAG then chip = h end end
  D.tap(chip[1] + 1, chip[2] + 1)
  T.eq(bst.mode, BW.DRAG, "a tap on Drag's icon: Drag")
  draw(1)
  for _, h in ipairs(st.hit) do if h.kind == "win" and h.arg == BW.A.MODE + BW.SELECT then chip = h end end
  D.tap(chip[1] + 1, chip[2] + 1)
  T.eq(bst.mode, BW.SELECT, "a tap on the pill: on to the next mode (Select)")
end
-- the window's draw makes next to no garbage, warm, with the preview showing
bst.area, bst.bi = "box", 1
for _, shape in ipairs({ { 480, 320 }, { 320, 480 }, { 900, 320 } }) do
  VP.width, VP.height = shape[1], shape[2]
  draw(2)
  T.check(not D.state().winFailed, "the Boxes window draws " .. shape[1] .. "x" .. shape[2])
end
VP.width, VP.height = 480, 320
draw(120)
local perB = garbageOf(120)
T.check(perB < 0.3, ("the Boxes window draws next to no garbage (%.3f KB a frame)"):format(perB))
-- WoobleDex's Bigger PC: R goes on past box 14 to 15 ... 40, then round to 1
do
  local St = require("src.core.game3.storage")
  local n0 = St.TOTAL_BOXES_COUNT
  St.TOTAL_BOXES_COUNT = 40
  St.ensure(s)
  local b0 = bst.box
  bst.box = 14
  Bx.setCurrent(s, 14)
  press("r")
  T.eq(bst.box, 15, "Bigger PC: R from box 14 to box 15")
  draw(2)
  T.check(not D.state().winFailed, "and box 15 draws")
  for _ = 1, 25 do press("r") end
  T.eq(bst.box, 40, "on to box 40")
  press("r")
  T.eq(bst.box, 1, "then box 1 again")
  St.TOTAL_BOXES_COUNT = n0
  bst.box = b0
  Bx.setCurrent(s, b0)
  draw(2)
end
-- the summary: our own page in the window (Info | Stats | Moves), the Pokémon before and after, a party
-- Pokémon's moves swapped
do
  local PkM = require("src.core.game3.pokemon")
  -- (the first box with two Pokémon or more, its first one)
  local fb, fi
  for b = 1, Bx.BOXES do
    if not fb and Bx.count(s, b) >= 2 then
      for i = 1, Bx.SLOTS do if not fi and Bx.get(s, Bx.addr("box", i, b)) then fb, fi = b, i end end
    end
  end
  bst.mode, bst.area, bst.bi = BW.SELECT, "box", fi
  bst.box = fb
  Bx.setCurrent(s, fb)
  local first = Bx.get(s, Bx.addr("box", fi, fb))
  first.ivs = { hp = 31, atk = 20, def = 10, spa = 5, spd = 0, spe = 31 }
  first.evs = { hp = 252, atk = 0, def = 6, spa = 0, spd = 0, spe = 252 }
  -- (Galar Rising off again: the preview's checks above turned it on)
  Bx.galar = function() return false end
  Bx.forget(first)
  press("a")
  bst.sheet.cursor = 2
  press("a")
  local S = bst.sum
  T.check(S ~= nil and S.rec and S.rec.mon == first and D.window() == BW, "Summary: our own page, in the window")
  if S then
    -- (a finger sideways through the desktop: another of the box's; up and down, the page scrolled)
    do
      local tab0, i0, n = S.tab, S.i, #S.list
      local wb, K = D.state().winArea, X._test.kit
      local x, y = wb[1] + wb[3] * 0.4, wb[2] + wb[4] * 0.6
      local function drag(dx, dy)
        D.pointer({ id = 8, phase = "pressed", x = x, y = y })
        D.pointer({ id = 8, phase = "moved", x = x + dx * K.sc / 2, y = y + dy * K.sc / 2 })
        D.pointer({ id = 8, phase = "moved", x = x + dx * K.sc, y = y + dy * K.sc })
        D.pointer({ id = 8, phase = "released", x = x + dx * K.sc, y = y + dy * K.sc })
      end
      if n > 1 then
        drag(-40, 0)
        T.eq(S.i, i0 % n + 1, "a swipe left: the box's next (of " .. n .. ")")
        drag(40, 0)
      end
      T.check(S.i == i0 and S.tab == tab0 and bst.sum == S, "and back")
      local h, vis = S.h, S.vis
      S.h, S.vis, S.top = 200, 100, 0
      drag(0, -30)
      T.check(S.top > 20, "a finger up: the page scrolled")
      S.h, S.vis, S.top = h, vis, 0
    end
    local R = S.rec
    T.check(#R.rows == 6 and R.rows[1].iv == 31 and R.rows[6].ev == 252 and R.evTotal == 510 and R.rows[2].iv == 20,
      "each stat with its IV and EV, the EV total")
    T.check(R.radar[1] == 252 and R.radar[4] == 252 and R.radar[6] == 0 and #R.radarKeys == 6,
      "the radar: HP at the top, Speed fourth (clockwise)")
    T.check(#R.info >= 5 and R.memo ~= nil and #R.moves >= 1 and R.moves[1].ppText:find("/", 1, true) ~= nil,
      "Info's rows, where it was met, the moves with their PP")
    T.eq(R.dmax, nil, "no Dynamax card without Galar Rising")
    -- (Galar Rising on, WoobleDex's Dynamax a stand-in: the level and the G-Max Factor)
    local dyn0, galar0 = Bx.dynamax, Bx.galar
    Bx.dynamax = function()
      return { canDynamax = function() return true end, level = function() return 7 end,
               canGigantamax = function() return true end }
    end
    Bx.galar = function() return true end
    Bx.forget(first)
    S.rec = Bx.summary(s, first, X._test.i18n)
    T.check(S.rec.dmax == 7 and S.rec.gmax == true, "Galar Rising: its Dynamax Level and G-Max Factor")
    draw(3)
    T.check(not D.state().winFailed, "and its card draws")
    Bx.dynamax, Bx.galar = dyn0, galar0
    Bx.forget(first)
    S.rec = Bx.summary(s, first, X._test.i18n)
    local n = #S.list
    press("down")
    T.check(n >= 2 and S.i == 2 and S.rec.mon == S.list[2], "Down: the next Pokémon in the box")
    press("up")
    T.eq(S.i, 1, "Up: back")
    press("r")
    T.eq(S.tab, 2, "R: Stats")
    press("right")
    T.eq(S.tab, 3, "Right: Moves")
    press("a")
    T.eq(S.move, 1, "A: the first move's card")
    press("a")
    T.eq(S.swap, nil, "a boxed Pokémon's moves stay as they are")
    for _, shape in ipairs({ { 480, 320 }, { 320, 480 }, { 900, 320 }, { 260, 200 } }) do
      VP.width, VP.height = shape[1], shape[2]
      for tab = 1, 3 do
        S.tab = tab
        draw(2)
        T.check(not D.state().winFailed, ("the summary draws %dx%d, tab %d"):format(shape[1], shape[2], tab))
      end
    end
    VP.width, VP.height = 480, 320
    for tab = 1, 3 do
      S.tab = tab
      -- (its rows settle in on the wall clock, which these frames outrun: frames until that's done)
      local t0 = X._test.env.now()
      repeat draw(1) until X._test.env.now() - t0 > 1.2
      local per = garbageOf(120)
      T.check(per < 0.3, ("the summary draws next to no garbage (tab %d: %.3f KB a frame)"):format(tab, per))
    end
    press("b")
    T.eq(S.move, nil, "B: out of the moves")
    press("b")
    T.check(bst.sum == nil and D.window() == BW, "B: back to the box, Boxes still open")
  end
  -- a party Pokémon: A on a move picks it up, A on another swaps them (their PP with them)
  local pm = s.party[1]
  local m1, m2 = PkM.moveIdAt(pm, 1), PkM.moveIdAt(pm, 2)
  if m1 and m2 and m1 ~= 0 and m2 ~= 0 then
    local pp1, pp2 = pm.pp and pm.pp[1], pm.pp and pm.pp[2]
    bst.area, bst.pi = "party", 1
    press("a")
    bst.sheet.cursor = 2
    press("a")
    S = bst.sum
    press("r")
    press("r")
    press("a")
    press("a")
    T.eq(S.swap, 1, "a party Pokémon: A again picks the move up")
    press("down")
    press("a")
    T.check(PkM.moveIdAt(pm, 1) == m2 and PkM.moveIdAt(pm, 2) == m1 and (not pp1 or (pm.pp[1] == pp2 and pm.pp[2] == pp1)),
      "A on another: the two swap, their PP with them")
    T.check(S.rec.moves[1].id == m2, "and the page shows it")
    press("a")
    press("up")
    press("a")
    T.check(PkM.moveIdAt(pm, 1) == m1 and PkM.moveIdAt(pm, 2) == m2, "(swapped back)")
    press("b")
    press("b")
    T.eq(bst.sum, nil, "B, B: back to the box")
  end
  bst.area, bst.bi = "box", 1
end
-- one of the game's screens over it (the naming): the window back as it was
bst.mode, bst.box = BW.SWAP, 2
st.ctx.over(function(done) done() end, { mode = BW.SWAP, area = "box", pi = 1, bi = 1, box = 2 })
st = D.state()
draw(1)
local BW2 = D.window()
T.check(BW2 and BW2.title == "Boxes" and BW2 ~= BW, "back from the game's screen: the Boxes window again")
T.check(BW2.state.mode == BW.SWAP and BW2.state.box == 2 and BW2.state.bi == 1, "as it was (mode, box, cursor)")
draw(70)
T.eq(D.ballState(), "on", "and the Poké Ball already on the pad (no second drop)")
-- closing never leaves a Pokémon in the hand
D.input(input({}, {}))
press("a")
T.check(BW2.state.held ~= nil, "(one picked up)")
local heldMon = BW2.state.held.mons[1]
press("b")
press("b")
T.check(D.window() == nil, "B, B: closed")
local found = false
for b = 1, Bx.BOXES do for i = 1, Bx.SLOTS do if Bx.get(s, Bx.addr("box", i, b)) == heldMon then found = true end end end
T.check(found, "and the Pokémon it held is back in a box")
do
  local seen = {}
  for _ = 1, 150 do
    draw(1)
    seen[D.ballState()] = true
    if D.ballState() == "off" then break end
  end
  T.check(seen.done and seen.lift and D.ballState() == "off", "closed: the button flashes green, the ball lifts off")
end
draw(30)
st.ctx.logoff()
openPc({ startMode = "select" })
st = D.state()
D.skipBoot()
draw(30)

-- ------- the words (lang/*.lua through src/i18n.lua)
local I18n, Set, Wall = X._test.i18n, X._test.settings, X._test.wall
local MOD = "mods/woob_os/"
-- (a male's blue is not the accent's, or it's drawn in the screen's own colour: the kit's accOf)
for _, n in ipairs({ "boxes_summary", "boxes_view", "hall", "pokedex_view" }) do
  local h = io.open("mods/woob_os/src/apps/" .. n .. ".lua", "rb")
  local s = h and h:read("*a") or ""
  if h then h:close() end
  T.check(s:find("male = { 24, 124, 250 }", 1, true) ~= nil and not s:find("%f[%a]male = { 10, 132, 255 }"), "a male's blue its own: " .. n)
end
local function readFile(path)
  local f = io.open(MOD .. path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end
local en = I18n.raw("en")
T.check(en and en["app.items"] == "Items", "English loads (lang/en.lua)")
-- every key the code names is in English: every .lua under src/ and main.lua, every first segment English has
local missing, named = {}, 0
do
-- (engine events' names; the Casino's hosts' families of lines -- "host.fight" .. "." .. event .. "." .. n)
-- (and the names of tables on a cart: gear.*)
local NOT_WORDS = { ["gear.fly"] = true, ["gear.places"] = true, ["game.ready"] = true, ["map.entered"] = true, ["host.blackjack"] = true, ["host.fight"] = true,
                    ["host.holdem"] = true, ["host.roulette"] = true, ["host.race.pa"] = true, ["host.race.ci"] = true,
                    ["host.slots"] = true, ["host.cage"] = true,
                    ["host.prizes"] = true, ["host.tour"] = true, ["host.dojo"] = true }
local function codeFiles()
  local out = { "main.lua" }
  local win = package.config:sub(1, 1) == "\\"
  local p = io.popen(win and ('dir /s /b /a-d "' .. (MOD .. "src"):gsub("/", "\\") .. '\\*.lua"')
    or ('find "' .. MOD .. 'src" -name "*.lua"'))
  if p then
    for line in p:lines() do
      local rel = line:gsub("\\", "/"):match("(src/.+%.lua)%s*$")
      if rel then out[#out + 1] = rel end
    end
    p:close()
  end
  return out
end
local PREFIX = {}
for k in pairs(en) do PREFIX[k:match("^([^%.]+)")] = true end
local FILES = codeFiles()
T.check(#FILES > 150, "the word check reads every file of the code (" .. #FILES .. ")")
-- (canvases say their density: on Android a plain one holds more pixels than its size, so whatever reads its pixels
-- back, or keeps pixel art in it, says dpiscale = 1. Those below are drawn back at the screen's own, never read)
do
  local OWN = { ["src/apps/battleui_view.lua"] = 1, ["src/apps/trainercard.lua"] = 1, ["src/apps/type_art.lua"] = 2, ["src/townmap.lua"] = 3,
                ["src/wallpaper.lua"] = 2 }
  local plain = {}
  for _, file in ipairs(FILES) do
    local n = 0
    for line in (readFile(file) or ""):gmatch("[^\n]+") do
      local args = line:match("newCanvas%s*(%(.*)") or line:match("newCanvas%s*(,.*)") or line:match("newCanvas or error(,.*)")
      if args and args:find(",") and not line:match("^%s*%-%-") then
        if not (args:find("dpiscale") or args:find("opts") or args:find("EXACT")) then n = n + 1 end
      end
    end
    if n ~= (OWN[file] or 0) then plain[#plain + 1] = file .. " (" .. n .. ")" end
  end
  T.check(#plain == 0, "no canvas at the screen's density but the known ones: " .. table.concat(plain, ", "))
end
local code = {}
for _, file in ipairs(FILES) do
  local src = readFile(file) or ""
  code[#code + 1] = src
  for key in src:gmatch('"([%a][%w_]*%.[%w_%.]+)"') do
    if PREFIX[key:match("^(%a+)")] and not key:match("%.$") and not key:match("%.lua$") and not NOT_WORDS[key] then
      named = named + 1
      if not en[key] then missing[#missing + 1] = key end
    end
  end
end
-- and every English key is used: named whole, or made from its own prefix ("casino.game." .. id), or one of the
-- families made with a part in the middle
local BUILT = { "news.story.", "news.crisis.", "news.storm.", "host.", "holdem.say." }
do
  local all = table.concat(code, "\n")
  local unused = {}
  for k in pairs(en) do
    local used = all:find('"' .. k .. '"', 1, true) ~= nil
    if not used then
      local pre = k:match("^(.*)%.[^%.]*$")
      used = pre ~= nil and (all:find('"' .. pre .. '."', 1, true) or all:find('"' .. pre .. '.%', 1, true)) ~= nil
    end
    if not used then
      for _, b in ipairs(BUILT) do if k:sub(1, #b) == b then used = true break end end
    end
    if not used then unused[#unused + 1] = k end
  end
  table.sort(unused)
  T.check(#unused == 0, "every English word is used (unused: " .. table.concat(unused, ", ") .. ")")
end
end
-- (and the keys made from codes)
for _, k in ipairs({ "bag_full", "pc_full", "stack_full", "important", "gone" }) do
  if not en["reason.item." .. k] then missing[#missing + 1] = "reason.item." .. k end
end
for _, k in ipairs({ "bag_full", "holding", "box_full", "gone" }) do
  if not en["reason.mail." .. k] then missing[#missing + 1] = "reason.mail." .. k end
end
for _, k in ipairs({ "last", "egg", "national", "mail", "invalid", "gone", "busy", "traded", "no_room", "wrong" }) do
  if not en["reason.gts." .. k] then missing[#missing + 1] = "reason.gts." .. k end
end
for _, k in ipairs({ "kanto", "johto", "hoenn", "sinnoh", "unova", "kalos", "alola", "galar", "paldea" }) do
  if not en["gts.region." .. k] then missing[#missing + 1] = "gts.region." .. k end
end
for _, k in ipairs({ "money", "tickets", "bag_full", "no_room" }) do
  if not en["reason.slots." .. k] then missing[#missing + 1] = "reason.slots." .. k end
end
for _, k in ipairs({ "too_low", "money", "ended" }) do
  if not en["reason.auction." .. k] then missing[#missing + 1] = "reason.auction." .. k end
end
for _, k in ipairs({ "common", "uncommon", "rare", "prized", "legendary", "mythical" }) do
  if not en["auction.tier." .. k] then missing[#missing + 1] = "auction.tier." .. k end
end
for _, k in ipairs({ "cant_sell" }) do
  if not en["reason.mart." .. k] then missing[#missing + 1] = "reason.mart." .. k end
end
for _, k in ipairs({ "ITEMS", "KEY_ITEMS", "POKE_BALLS", "TM_CASE", "BERRY_POUCH" }) do
  if not en["pocket." .. k] then missing[#missing + 1] = "pocket." .. k end
end
for _, k in ipairs({ "firered", "leafgreen", "ruby", "sapphire", "emerald", "red", "blue", "yellow", "gold",
                     "silver", "crystal" }) do
  if not en["game." .. k] then missing[#missing + 1] = "game." .. k end
end
for _, k in ipairs(Wall.BUILTIN) do
  if not en["wall." .. k] then missing[#missing + 1] = "wall." .. k end
end
T.check(named > 60 and #missing == 0, "every key the code names is in English (" .. named .. " named; missing: "
  .. table.concat(missing, ", ") .. ")")
-- the shipped languages: each loads, has a name, every key, and the same %s as English
local langs = I18n.languages()
T.eq(#langs, 8, "eight languages (" .. #langs .. ")")
T.eq(langs[1].code, "en", "English first")
-- (a word's format specifiers in order: %s, %d, %.1f ... -- string.format takes them by place)
local function specs(v)
  local t = {}
  for c in v:gsub("%%%%", ""):gmatch("%%[%-%+ #0]*%d*%.?%d*(%a)") do t[#t + 1] = c end
  return table.concat(t)
end
for _, l in ipairs(langs) do
  local words = I18n.raw(l.code)
  local gaps, bad = 0, {}
  for k, v in pairs(en) do
    local w = words[k]
    if not w then gaps = gaps + 1
    elseif specs(v) ~= specs(w) then
      bad[#bad + 1] = k
    end
  end
  T.check(l.name ~= l.code and gaps == 0 and #bad == 0, l.code .. ": " .. l.name .. ", every word, the same %s / %d ("
    .. gaps .. " missing" .. (#bad > 0 and ("; %s off: " .. table.concat(bad, ", ")) or "") .. ")")
end
-- the shared helpers every model and window uses: a name's case, a number's thousands, a stepper, a sound queue
do
  local tt = I18n.titled
  T.eq(tt("POK\195\169MON LEAGUE"), "Pok\195\169mon League", "titled: POKéMON LEAGUE -> Pokémon League (not PokéMon)")
  T.eq(tt("TM24 THUNDERBOLT") .. "|" .. tt("HO-OH") .. "|" .. tt("MR. MIME") .. "|" .. tt("PROF.ELM") .. "|"
       .. tt("HP UP") .. "|" .. tt("Mr. Mime"), "TM24 Thunderbolt|Ho-Oh|Mr. Mime|Prof.Elm|HP Up|Mr. Mime",
       "titled: digits and HP / PP / TM / HM kept, hyphens and dots split words, a cased name left alone")
  -- (a translation mod's names: accented capitals made small, the first letter kept big, an article's name big too)
  T.eq(tt("ÉTANG GELÉ") .. "|" .. tt("CIUDAD ORQUÍDEA") .. "|" .. tt("SILBERHÖHLE") .. "|" .. tt("RUINES D'ALPHA") .. "|"
       .. tt("L'OCEANE") .. "|" .. tt("FARFETCH'D") .. "|" .. tt("KNOFENSA-TURM") .. "|" .. tt("ワカバタウン") .. "|" .. tt("금빛시티"),
       "Étang Gelé|Ciudad Orquídea|Silberhöhle|Ruines D'Alpha|L'Oceane|Farfetch'd|Knofensa-Turm|ワカバタウン|금빛시티",
       "titled: accented capitals, run-on articles, Japanese and Korean left alone")
  T.eq(I18n.unshout("Le POKéMON À côté d'ÉVOLI a 5 HP."), "Le Pokémon À côté d'Évoli a 5 HP.", "unshout: accented names too")
  do
    local S = require("src.core.Strings")
    S.load({ strings = { ["VIRIDIAN FOREST"] = "FORÊT DE JADE" } })
    T.eq(I18n.place("VIRIDIAN FOREST") .. "|" .. I18n.place("ROUTE 1") .. "|" .. I18n.place("NEW BARK\nTOWN"),
         "Forêt De Jade|Route 1|New Bark Town", "place: a translation mod's name where it has one, else the game's")
    S.load({})
  end
  T.eq(I18n.commas(1234567) .. " " .. I18n.commas(999) .. " " .. I18n.commas(-1000), "1,234,567 999 -1,000",
       "commas: thousands grouped")
  local Kt = X._test.kit
  T.eq(Kt.stepQty(1, -1, 5) .. Kt.stepQty(5, 1, 5) .. Kt.stepQty(1, -1, 5, true) .. Kt.stepQty(5, 1, 5, true)
       .. Kt.stepQty(3, 10, 5, true), "15515", "stepQty: held at the ends; wrap: one step comes round, ten stops")
  local played, clockQ = {}, 0
  local later, tick = Kt.soundQueue(2, function() return clockQ end, function(n) played[#played + 1] = n end)
  later("A", 0.5)
  later("B", 0.2)
  later("C", 0.4)
  T.eq(table.concat(played, ","), "B", "a full sound queue plays the soonest at once (it was dropped)")
  clockQ = 1
  tick(clockQ)
  T.eq(table.concat(played, ","), "B,A,C", "then the rest when due")
  local okS = pcall(Kt.switch, 0, 0, 0.5)
  T.check(okS, "K.switch draws (Settings and OPTIONS share it)")
end
-- a missing word: English; an unknown key: itself; a file with code in it can't reach anything
do
  local makeI18n = dofile(MOD .. "src/i18n.lua")
  local files = {
    ["lang/en.lua"] = 'return { name = "English", strings = { ["hint.open"] = "Open", ["hint.back"] = "Back" } }',
    ["lang/xx.lua"] = 'return { name = "Test", strings = { ["hint.open"] = "Ouvre" } }',
    ["lang/yy.lua"] = 'return { name = tostring(os.time()), strings = {} }',
  }
  local logged = 0
  local t2 = makeI18n({ read = function(p) return files[p] end,
                        list = function() return { "en.lua", "xx.lua", "yy.lua" } end,
                        log = function() logged = logged + 1 end })
  T.check(t2.set("xx") and t2("hint.open") == "Ouvre" and t2("hint.back") == "Back", "a missing word falls back to English")
  T.eq(t2("no.such.key"), "no.such.key", "an unknown key shows itself")
  T.check(not t2.set("yy") and logged == 1, "a language file that reaches for anything is skipped")
end
-- switching: labels and hints follow, then back
local storageApp = Apps.byId("storage")
T.check(I18n.set("fr") and D.labelOf(storageApp) == "Boîtes", "French: Boxes is Boîtes")
T.eq(I18n.list(D.TEXT.hints.grid)[1][2], "Ouvrir", "and the hints follow")
I18n.set("en")
T.eq(D.labelOf(storageApp), "Boxes", "English again")

-- ------- the kept settings (a stand-in for mod.cache)
local function fakeCache()
  local store = {}
  return { store = store, read = function(_, k) return store[k] end,
           write = function(_, k, v) store[k] = v return true end }
end
local cacheA = fakeCache()
Set.cache = cacheA
Set.set("wallpaper", "hills")
T.eq(Set.get("wallpaper"), "hills", "a setting kept")
T.check(type(cacheA.store["settings.lua"]) == "string", "and written")
local Set2 = dofile(MOD .. "src/settings.lua")({ cache = cacheA, loadData = I18n.loadData })
T.eq(Set2.get("wallpaper"), "hills", "and read back")
Set.set("wallpaper", "classic")
-- (a painted wallpaper while the window is resized: the one it has stretched, not a screen-sized canvas a frame; at
-- most three kept per wallpaper)
do
  local live, made = 0, 0
  local function anyObj() return setmetatable({}, { __index = function() return noop end }) end
  local winW, winH = 800, 600
  local meshWas = rawget(G, "newMesh")
  rawset(G, "newCanvas", function(w, h)
    live, made = live + 1, made + 1
    local c = anyObj()
    rawset(c, "getDimensions", function() return w, h end)
    rawset(c, "release", function() live = live - 1 end)
    return c
  end)
  rawset(G, "newMesh", function() return anyObj() end)
  rawset(G, "getDimensions", function() return winW, winH end)
  local drawnAt
  rawset(G, "draw", function(_, _, _, _, sx, sy) drawnAt = sx and sx ~= 1 and "stretched" or "whole" end)
  local function wall(w, h) return Wall.draw("hills", 0, 0, w, h, 4, nil, 1) end
  T.check(wall(400, 300) and live == 1 and drawnAt == "whole", "a painted wallpaper: one canvas, drawn whole")
  wall(400, 300)
  T.eq(made, 1, "  kept: not painted again")
  for i = 1, 20 do
    winW, winH = 800 + i * 7, 600 + i * 3
    clock = clock + 1 / 60
    wall(400 + i * 7, 300 + i * 3)
  end
  T.check(made == 1 and drawnAt == "stretched", "the window being resized: the one it has stretched, nothing painted (" .. made .. ")")
  clock = clock + 0.3
  wall(540, 360)
  T.check(made == 2 and drawnAt == "whole", "  the size settled: painted once at it")
  clock = clock + 0.3
  wall(100, 80)
  clock = clock + 0.3
  wall(560, 380)
  clock = clock + 0.3
  wall(580, 390)
  T.check(live <= 3, "at most three kept for one wallpaper (" .. live .. " alive)")
  rawset(G, "newCanvas", nil)
  rawset(G, "newMesh", meshWas)
  rawset(G, "getDimensions", nil)
  rawset(G, "draw", nil)
end
T.eq(Wall.choices()[1].id, "classic", "the wallpapers: Classic first")
-- (then the five drawn ones, then whatever pictures this installation keeps in wallpapers/)
local nDrawn, nPics = 0, 0
for _, c in ipairs(Wall.choices()) do
  if Wall.isPicture(c.id) then nPics = nPics + 1 else nDrawn = nDrawn + 1 end
end
T.eq(nDrawn, 6, "then the five drawn ones (and " .. nPics .. " pictures from wallpapers/)")
T.check(not Wall.draw("ribbon", 0, 0, 100, 60, 3), "headless (no canvases): the classic colours instead")

-- ------- arranging the desktop (kept in the stand-in cache)
do
  local Ar = X._test.arrange
  local A1 = { { id = "a", dock = true }, { id = "b" }, { id = "c", dock = true }, { id = "d" } }
  local g, d = Ar.place(A1, nil, nil)
  T.eq(ids(d) .. " | " .. ids(g), "a c | b d", "no arrangement: each app where it says")
  g, d = Ar.place(A1, "b,zz", "c,a")
  T.eq(ids(d) .. " | " .. ids(g), "b | c a d", "an arrangement: the named apps in order, the rest after")
  local dt, gt = Ar.encode(d, g, "b,zz", "c,a,yy")
  T.eq(dt .. " | " .. gt, "b,zz | c,a,d,yy", "kept: apps this PC doesn't show keep their place")
  local full = {}
  for i = 1, 8 do full[i] = { id = "x" .. i, dock = true } end
  g, d = Ar.place(full, nil, nil)
  T.eq(#d .. " " .. #g, Ar.DOCK_MAX .. " " .. (8 - Ar.DOCK_MAX), "a full dock: the rest on the home screen")
end
local function reopen()
  st.ctx.logoff()
  openPc({ startMode = "select" })
  st = D.state()
  D.skipBoot()
  draw(30)
  D.input(input({}, {}))
end
reopen()
T.check(D.isOpen() and not D.window() and #st.grid > 0, "(the home screen)")
-- the buttons: SELECT, A picks the first app up, Down into the dock, A puts it there
local firstApp = st.grid[1]
st.focus, st.cursor = "grid", 1
D.setPage(1)
press("select")
T.check(D.arranging(), "SELECT: arranging")
press("a")
T.check(st.carry and st.carry.app == firstApp and not st.carry.ptr, "A picks the app up")
for _ = 1, 5 do if st.carry.list ~= "dock" then press("down") end end
T.eq(st.carry.list, "dock", "Down off the grid's foot: into the dock")
T.eq(st.dock[#st.dock], firstApp, "at its end")
press("left")
T.eq(st.dock[#st.dock - 1], firstApp, "Left: along the dock")
press("a")
T.check(st.carry == nil and D.arranging(), "A puts it down, still arranging")
T.check((Set.get("dockApps") or ""):find(firstApp.id, 1, true) ~= nil, "the dock's arrangement kept")
press("b")
T.check(not D.arranging(), "B: done")
reopen()
T.eq(st.dock[#st.dock - 1], firstApp, "the next PC keeps it")
-- the pointer: a long press on it in the dock, dragged to the home screen's first place
local function hitOf(kind, arg)
  for _, h in ipairs(st.hit) do if h.kind == kind and h.arg == arg then return h end end
end
draw(2)
local dh = hitOf("dock", #st.dock - 1)
local hx, hy = dh[1] + dh[3] / 2, dh[2] + dh[4] / 2
D.pointer({ id = 3, phase = "pressed", x = hx, y = hy })
draw(10)
T.check(not D.arranging(), "a short hold: nothing yet")
draw(30)
T.check(D.arranging() and st.carry and st.carry.app == firstApp and st.carry.ptr, "a long press: arranging, the app in hand")
local g1 = hitOf("grid", 1)
local gx, gy = g1[1] + g1[3] / 2, g1[2] + g1[4] / 2
D.pointer({ id = 3, phase = "moved", x = (hx + gx) / 2, y = (hy + gy) / 2 })
D.pointer({ id = 3, phase = "moved", x = gx, y = gy })
draw(1)
T.eq(st.grid[1], firstApp, "dragged onto the home screen's first place")
D.pointer({ id = 3, phase = "released", x = gx, y = gy })
T.check(st.carry == nil and D.arranging(), "let go: put down, still arranging")
T.eq((Set.get("homeApps") or ""):match("^[^,]+"), firstApp.id, "the home screen's arrangement kept")
-- the draw while arranging makes next to no garbage
draw(60)
local perA = garbageOf(120)
T.check(perA < 0.3, ("arranging draws next to no garbage (%.3f KB a frame)"):format(perA))
D.tap(2, 2)
T.check(not D.arranging(), "a tap on nothing: done")
-- (the defaults again)
Set.set("dockApps", nil)
Set.set("homeApps", nil)
reopen()
T.eq(st.dock[1] and st.dock[1].id, "storage", "no arrangement kept: Boxes first in the dock again")

-- ------- the Settings window: choose French, a wallpaper, back
for i, app in ipairs(st.grid) do if app.id == "settings" then st.focus, st.cursor = "grid", i end end
D.input(input({}, {}))
press("a")
draw(30)
local SW = D.window()
T.check(SW and SW.title == "Settings", "Settings opens its window")
press("a")
T.eq(SW.state.focus, "detail", "A: Language")
for _ = 1, 3 do press("down") end
T.eq(SW.state.langs[SW.state.langCursor].code, "fr", "Down to Français")
press("a")
T.check(I18n.code() == "fr" and Set.get("language") == "fr", "A: French, kept")
T.eq(D.labelOf(storageApp), "Boîtes", "the desktop's words follow")
press("b")
press("down")
press("a")
T.eq(SW.state.section, 2, "Wallpaper")
press("right")
press("a")
T.eq(Set.get("wallpaper"), "ribbon", "A on Ribbon: chosen")
-- a picture: Fill (cover, cropped from the centre) or Stretch (all of it, to the screen's shape)
do
  local px, py, sx, sy = Wall.place(200, 100, 100, 100, "fill")
  T.check(px == -50 and py == 0 and sx == 1 and sy == 1, "Fill: one scale, cropped from the centre")
  px, py, sx, sy = Wall.place(200, 100, 100, 100, "stretch")
  T.check(px == 0 and py == 0 and sx == 0.5 and sy == 1, "Stretch: each side to the screen's")
end
-- (the cache headless may be the player's own: start from Fill whatever theirs says)
Set.set("wallpaperFit", "fill")
X._test.env.setWallpaper("user:picture.png")
T.eq(SW.hints()[2][1], "SELECT", "a picture: SELECT in the hints")
press("select")
T.eq(Set.get("wallpaperFit"), "stretch", "SELECT: Stretch")
draw(2)
T.check(not D.state().winFailed, "the Fill | Stretch switch draws")
press("select")
T.eq(Set.get("wallpaperFit"), "fill", "SELECT again: Fill")
X._test.env.setWallpaper("ribbon")
press("select")
T.eq(Set.get("wallpaperFit"), "fill", "a drawn wallpaper: SELECT does nothing")
-- (the wallpaper open beside the list, then turned upright: the open setting is the one shown, as A acts on it --
-- AUDIT_TODO S5)
T.check(SW.state.focus == "detail" and not SW.state.reading, "(landscape: the wallpapers beside the list)")
VP.width, VP.height = 320, 480
draw(2)
T.check(SW.state.reading, "turned upright: the open setting is shown, not the list")
VP.width, VP.height = 480, 320
draw(2)
-- (the minutes' words follow the language -- AUDIT_TODO S24)
do
  local c0 = I18n.code()
  I18n.set("en")
  local en5 = SW._choiceWords({}, 5)
  I18n.set("de")
  local de5 = SW._choiceWords({}, 5)
  I18n.set(c0)
  T.check(en5 == "5 min" and de5 == "5 Min.", "the minutes' words in the language chosen (" .. en5 .. ", " .. de5 .. ")")
end
for _, shape in ipairs({ { 480, 320 }, { 320, 480 } }) do
  VP.width, VP.height = shape[1], shape[2]
  draw(2)
  T.check(not D.state().winFailed, "the Settings window draws " .. shape[1] .. "x" .. shape[2])
end
VP.width, VP.height = 480, 320
-- (warm: the shapes above made new font sizes and wallpaper keys)
draw(120)
local perS = garbageOf(120)
T.check(perS < 0.3, ("the Settings window draws next to no garbage (%.3f KB a frame)"):format(perS))
-- the text size: Settings > Display steps it, the kit follows at once; the mod option or the app,
-- whichever changed last
do
  local Kt = X._test.kit
  press("b")
  for i, sec in ipairs(SW.SECTIONS) do if sec.id == "display" then SW.state.section = i end end
  SW.state.focus = "side"
  press("a")
  T.eq(SW.state.focus, "detail", "A: Display")
  -- (the theme first: Light, Dark, OLED, round again; the kit in it at once. From Light, whatever the
  -- installation's option says: that option already seen, the app's choice counts)
  X._test.env.setSetting("theme", "light")
  press("a")
  T.check(Set.get("theme") == "dark" and Kt.theme() == "dark", "A: Dark, the kit dark")
  local okD = pcall(draw, 2)
  T.check(okD and not D.state().winFailed, "Settings draws dark")
  press("right")
  T.check(Set.get("theme") == "oled" and Kt.theme() == "oled", "Right: OLED")
  local okO = pcall(draw, 2)
  T.check(okO and not D.state().winFailed, "and OLED")
  -- (each value fits its capsule on one line and each label its room: the capsule as wide as the row's
  -- longest choice -- "Retro Dark" wrapped over its edge at 130%)
  ;(function()
    local over = {}
    for _, sc in ipairs({ 1, 1.3 }) do
      Kt.setTextScale(sc)
      for _, sec in ipairs(SW.SECTIONS) do
        if sec.id == "display" then
          for _, t in ipairs(sec.toggles) do
            t.over = nil
          end
          draw(2)
          for _, t in ipairs(sec.toggles) do if t.over then over[#over + 1] = t.key .. "@" .. sc end end
        end
      end
    end
    Kt.setTextScale(1)
    T.check(#over == 0, "Display's values fit their capsules (" .. table.concat(over, ", ") .. ")")
  end)()
  -- (the Light Strip: Default, Single Colour with a colour row under it, Multicolour with a theme row; the PC's
  -- strips drawn in it with next to no garbage; back to Default)
  ;(function()
    local E = X._test.env
    E.setSetting("lightMode", "default")
    SW.displayRows()
    local rows
    for _, sec in ipairs(SW.SECTIONS) do if sec.id == "display" then rows = sec.toggles end end
    -- (after Theme, Text Size, UI Scale, Phone UI Scale, Typeface, Button Hints, 24-Hour Clock and Boot Screen)
    T.check(#rows == 9 and rows[9].key == "lightMode", "Display: the Light Strip's row, nothing under it at Default")
    local c0 = SW.state.toggleCursor
    SW.state.toggleCursor = 9
    press("a")
    T.check(Set.get("lightMode") == "single" and #rows == 10 and rows[10].key == "lightColor" and rows[10].under,
      "A: Single Colour, its colour under it")
    SW.state.toggleCursor = 10
    press("right")
    T.check(Set.get("lightColor") == "indigo", "Right: the next colour")
    SW.state.toggleCursor = 9
    press("a")
    T.check(Set.get("lightMode") == "multi" and #rows == 10 and rows[10].key == "lightTheme", "A: Multicolour, a theme under it")
    for _, th in ipairs(E.lightColors.THEMES) do
      E.setSetting("lightTheme", th)
      local ok = pcall(draw, 2)
      T.check(ok and not D.state().winFailed, "the strips in " .. th)
    end
    draw(60)
    local per = garbageOf(60)
    T.check(per < 0.3, ("a theme's strips: next to no garbage (%.3f KB a frame)"):format(per))
    press("a")
    T.check(Set.get("lightMode") == "default" and #rows == 9, "A: Default again, the row under it gone")
    SW.state.toggleCursor = c0
  end)()
  -- (the mod's own options in Settings: Display's 24-hour clock and boot screen, Map's objectives and inverts,
  -- Features' takeovers with Modern Menus' switches under it -- each read and set as the mod option, no copy kept)
  ;(function()
    local E = X._test.env
    local opts, sets = {}, {}
    local oOption, oSet = E.option, E.setOption
    E.option = function(key, default)
      local v = opts[key]
      if v == nil then return default end
      return v
    end
    E.setOption = function(key, v) opts[key] = v; sets[#sets + 1] = key; return true end
    local function sectionOf(id)
      for i, sec in ipairs(SW.SECTIONS) do if sec.id == id then return i, sec end end
    end
    local function go(id, row)
      SW.state.section = sectionOf(id)
      SW.state.focus = "detail"
      SW.state.toggleCursor, SW.state.toggleTop = row, 0
    end
    local c0, s0 = SW.state.toggleCursor, SW.state.section
    local _, disp = sectionOf("display")
    T.check(disp.toggles[2].key == "textSize" and disp.toggles[3].key == "uiScale" and disp.toggles[4].key == "phoneScale"
      and disp.toggles[6].key == "buttonHints" and disp.toggles[7].key == "clock24" and disp.toggles[8].key == "boot", "Display: Button Hints, 24-Hour Clock and Boot Screen")
    go("display", 7)
    press("a")
    T.check(opts.clock24 == true and Set.get("clock24") == nil, "A: the 24-hour clock, the mod option itself")
    go("display", 8)
    press("a")
    T.check(opts.boot == false, "A: no boot screen")
    press("a")
    T.check(opts.boot == true, "A: the boot screen again")
    -- Map: the objectives' choice and the camera's inverts
    local _, map = sectionOf("map")
    local mi
    for i, t in ipairs(map.toggles) do if t.key == "mapObjectives" then mi = i end end
    T.check(mi ~= nil and map.toggles[mi + 1].key == "mapInvertX" and map.toggles[mi + 2].key == "mapInvertY",
      "Map: Map Objectives, Invert X, Invert Y")
    go("map", mi)
    press("right")
    T.eq(opts.mapObjectives, "spoilers", "Right: Spoilers")
    press("right")
    T.eq(opts.mapObjectives, "off", "Right: Off")
    press("left")
    T.eq(opts.mapObjectives, "spoilers", "Left: Spoilers again")
    go("map", mi + 1)
    press("a")
    T.check(opts.mapInvertX == true and not opts.mapInvertY, "A: Invert X alone")
    -- Features
    local fi, feat = sectionOf("features")
    T.check(fi ~= nil, "a Features section")
    -- (Kanto Gear Battle Menus only with Kanto Gear's hook taken -- AUDIT_TODO M13)
    local envS = X._test.env
    local gb0 = envS.gearBound
    envS.gearBound = function() return false end
    SW.featureRows()
    local keys = {}
    for _, t in ipairs(feat.toggles) do keys[#keys + 1] = t.key end
    T.check(not table.concat(keys, ","):find("gearMenus", 1, true), "no Kanto Gear: no Kanto Gear Battle Menus row")
    envS.gearBound = function() return true end
    SW.featureRows()
    keys = {}
    for _, t in ipairs(feat.toggles) do keys[#keys + 1] = t.key end
    local list = table.concat(keys, ",")
    -- (Emerald: Phone Calls too)
    local em = X._test.env.phone.family() == "emerald"
    local dn = em and 1 or 0
    T.eq(list, "desktop,woobpad,modernUi,titleMenu,battleUi,touchBattle,lastBall,touchStart,dialogueBoxes,realShops,pokecenter,"
      .. (em and "fieldCalls," or "") .. "modernMenus,pokedex,menuBag,menuParty,menuSummary,menuTrainerCard,menuBattle,"
      .. "gearMenus,menuEvolution,menuCatch,menuOptions,menuMods",
      "Features: the PC, WoobPad, Modern UI's own under it, Modern Menus' under that (no Pokégear on a GBA game)")
    local all = #feat.toggles
    local function at(key) for i, t in ipairs(feat.toggles) do if t.key == key then return i end end end
    local function flip(key)
      local i = at(key)
      T.check(i ~= nil, "a row for " .. key)
      if i then go("features", i) press("a") end
    end
    T.check(feat.toggles[at("modernUi")].deep == 0 and feat.toggles[at("battleUi")].deep == 1
      and feat.toggles[at("menuBag")].deep == 2, "(each drawn as deep as it stands)")
    if em then
      flip("fieldCalls")
      T.check(opts.fieldCalls == false, "A: Phone Calls off")
      press("a")
      T.check(opts.fieldCalls == true, "A: Phone Calls on again")
    end
    flip("pokecenter")
    T.check(opts.pokecenter == false, "A: the Pokémon Center off")
    flip("modernMenus")
    T.check(opts.modernMenus == false and #feat.toggles == 12 + dn, "A: Modern Menus off, its switches gone")
    local ok = pcall(draw, 2)
    T.check(ok and not D.state().winFailed, "Features draws")
    flip("modernUi")
    T.check(opts.modernUi == false and #feat.toggles == 3, "A: Modern UI off, all under it gone")
    T.check(pcall(draw, 2) and not D.state().winFailed, "Features draws")
    press("a")
    T.check(opts.modernUi == true and #feat.toggles == 12 + dn, "A: on, back as they were: Modern Menus still off")
    flip("modernMenus")
    T.check(opts.modernMenus == true and #feat.toggles == all, "A: on, its switches back")
    -- (Type Matchup under Touch Battle and Battle UI, while either's on; not where there's no panel to have)
    flip("touchBattle")
    T.check(opts.touchBattle == true and at("touchMatchup") ~= nil, "A: Touch Battle on, Type Matchup there")
    go("features", at("touchMatchup"))
    press("right")
    T.eq(opts.touchMatchup, "off", "Right: Off")
    press("left")
    press("left")
    T.eq(opts.touchMatchup, "detailed", "Left twice: Detailed")
    flip("touchBattle")
    T.check(opts.touchBattle == false and #feat.toggles == all, "A: off again, its row gone")
    flip("battleUi")
    T.check(at("touchMatchup") ~= nil, "Battle UI alone: Type Matchup there")
    flip("battleUi")
    opts.touchBattle, opts.touchMatchup, opts.battleUi = nil, nil, nil
    local tb0 = envS.touchBattle
    envS.touchBattle = function() return false end
    SW.featureRows()
    T.eq(#feat.toggles, all - 1, "with Kanto Gear: no Touch Battle row")
    envS.touchBattle = tb0
    SW.featureRows()
    envS.gearBound = gb0
    go("features", #feat.toggles)
    press("a")
    T.check(opts.menuMods == false, "A on the last: Mods off")
    -- (every row's label in its room and every value in its capsule, at 100% and 130%)
    local Kt = X._test.kit
    local over = {}
    for _, sc in ipairs({ 1, 1.3 }) do
      Kt.setTextScale(sc)
      for _, id in ipairs({ "display", "map", "features" }) do
        local i, sec = sectionOf(id)
        SW.state.section = i
        for _, t in ipairs(sec.toggles) do t.over = nil end
        draw(2)
        for _, t in ipairs(sec.toggles) do if t.over then over[#over + 1] = t.key .. "@" .. sc end end
      end
    end
    Kt.setTextScale(1)
    T.check(#over == 0, "the option rows fit (" .. table.concat(over, ", ") .. ")")
    -- (the real setter: no game drawn headless, so nothing set and no error)
    E.option, E.setOption = oOption, oSet
    T.check(E.setOption("boot", true) == false, "(headless: the real setter has no game and sets nothing)")
    T.check(Set.get("boot") == nil and Set.get("clock24") == nil, "(nothing kept in Settings for them)")
    SW.state.toggleCursor, SW.state.section, SW.state.toggleTop = c0, s0, 0
  end)()
  -- (the UI's scale: any screen's and a phone's, each its own; pages that aren't a phone's kind left as they are)
  do
    local Kt, G = X._test.kit, love.graphics
    local vpAt = { noSafeArea = true }
    local function unit(w, h, page)
      vpAt.width, vpAt.height = w, h
      local pw = Kt.frame(G, vpAt, page, 0)
      return Kt.sc, pw
    end
    local menus, pc = X._test.townmap.PAGE, X._test.desktop.PAGE
    local gear = { height = 144, minWidth = 160, maxWidth = 160, portraitWidth = 160, portraitHeight = 144, portraitAspect = 0.5 }
    local wide, tall, own, desk = unit(1280, 720, menus), unit(540, 1200, menus), unit(640, 576, gear), unit(1280, 720, pc)
    Kt.setScale("large", "normal")
    local w1, pw1 = unit(1280, 720, menus)
    T.check(w1 > wide * 1.15 and pw1 >= menus.minWidth and Kt.side(), "UI Scale Large: a wide screen's menus bigger, laid out as a phone's on its side")
    local d1 = unit(1280, 720, pc)
    T.check(d1 > desk * 1.08 and 720 / d1 >= pc.least - 0.01, "the PC too, never shorter than it can be")
    T.check(unit(540, 1200, menus) == tall and unit(640, 576, gear) == own, "a phone's own scale, and the Kanto Gear's page, untouched")
    Kt.setScale("small", "small")
    T.check(unit(1280, 720, menus) < wide and unit(540, 1200, menus) < tall and unit(640, 576, gear) == own, "Small: both smaller")
    Kt.setScale("normal", "large")
    T.check(unit(540, 1200, menus) > tall * 1.05 and unit(1280, 720, menus) == wide, "Phone UI Scale Large: a phone's alone")
    Kt.setScale("normal", "normal")
    T.check(unit(540, 1200, menus) == tall and unit(1280, 720, menus) == wide and not Kt.big(), "Normal: as they were")
  end
  -- (dark: a white card goes dark, words go light, a strong colour stays, a held scene keeps its own; the
  -- window's own accent -- its backdrop's colour, still in force after the draw -- put away first)
  Kt.accent(nil)
  local card, words = Kt.toneFill(Kt.UI.card), Kt.toneInk(Kt.UI.label)
  T.check(card[1] < 60 and words[1] > 200 and Kt.toneFill(Kt.UI.accent) == Kt.UI.accent,
    "OLED: the card dark, the words light, the accent as it is")
  -- (a deep gold for prices: a lighter gold, still gold)
  local gold = Kt.toneInk({ 178, 122, 10 })
  T.check(gold[1] > 220 and gold[2] > 170 and gold[3] < gold[2], "OLED: the Mart's deep gold a lighter gold")
  Kt.themeHold(true)
  T.check(Kt.toneFill(Kt.UI.card) == Kt.UI.card and Kt.theme() == "light", "held: the colours as given")
  Kt.themeHold(false)
  -- (the accent: the system blue -- the kit's and a window's own copy -- drawn as the window's colour, a mix or a
  -- fade of it too; made from a colour so white reads on it, none from a grey; the blue again without one)
  do
    local blue, th0 = { 10, 132, 255 }, Kt.themeName()
    Kt.setTheme("light")
    local fire = Kt.accentOf(240, 128, 48)
    T.check(fire ~= nil and Kt.accentOf(240, 128, 48) == fire and fire[1] > fire[3], "an accent from a colour: kept, its hue")
    T.check(Kt.accentOf(128, 128, 128) == nil, "a grey: no accent")
    local function lum(c)
      local function f(v) v = v / 255 return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
      return 0.2126 * f(c[1]) + 0.7152 * f(c[2]) + 0.0722 * f(c[3])
    end
    -- (the cool hues as dark as the blue; the warm ones -- a yellow, a yellow green -- let brighter: a gold, not
    -- a mustard)
    local worst, warm = 99, 99
    for i, c in ipairs({ { 248, 208, 48 }, { 120, 200, 80 }, { 152, 216, 216 }, { 238, 153, 172 }, { 104, 144, 240 } }) do
      local a = Kt.accentOf(c[1], c[2], c[3])
      local k = a and 1.05 / (lum(a) + 0.05) or 0
      if i <= 2 then warm = math.min(warm, k) else worst = math.min(worst, k) end
    end
    T.check(worst >= 3.4, ("white reads on a cool type's accent (%.1f to 1 at worst)"):format(worst))
    T.check(warm >= 2.2 and warm < 3.4, ("a warm type's accent brighter, white still read (%.1f to 1)"):format(warm))
    local gold = Kt.accentOf(248, 208, 48)
    T.check(gold[1] > 205 and gold[2] > 140 and gold[3] < 40, ("a yellow: a gold (%d %d %d)"):format(gold[1], gold[2], gold[3]))
    local lightBlue = Kt.light(blue, 0.5)
    Kt.accent(fire)
    T.check(Kt.accentNow() == fire and Kt.toneFill(blue) == fire and Kt.toneInk(Kt.UI.accent) == fire,
      "an accent set: the blue is drawn as it")
    local soft = Kt.toneFill(Kt.UI.accentSoft)
    T.check(soft[1] == fire[1] and soft[3] == fire[3] and soft[4] < 0.2, "a see-through blue: the accent, as see-through")
    T.check(Kt.toneFill(lightBlue) == Kt.light(fire, 0.5), "a tint of the blue: that tint of the accent")
    T.check(Kt.toneFill(Kt.UI.red) == Kt.UI.red and Kt.toneInk(Kt.UI.label) == Kt.UI.label, "other colours as they are")
    -- (the accent as words in the dark themes: lifted until it reads on black -- Settings > Display's indigo, a
    -- Water blue, the blue itself -- still its hue)
    ;(function() -- (its own function: the file's main one is at Lua's 200 locals)
    for _, th in ipairs({ "dark", "oled", "retroDark", "soulSilver", "black" }) do
      Kt.setTheme(th)
      local least, hueOk = 99, true
      for _, c in ipairs({ { 88, 86, 214 }, { 10, 132, 255 }, { 104, 144, 240 }, { 175, 82, 222 }, { 112, 56, 248 } }) do
        local a = Kt.accentOf(c[1], c[2], c[3])
        Kt.accent(a)
        local ink = Kt.toneInk(Kt.UI.accent)
        least = math.min(least, (lum(ink) + 0.05) / 0.05)
        if a and ink[3] < ink[1] then hueOk = false end
        Kt.accent(nil)
      end
      T.check(least >= 5 and hueOk, ("%s: the accent as words reads on black (%.1f to 1 at worst)"):format(th, least))
    end
    end)()
    Kt.setTheme("light")
    Kt.accent(nil)
    ;(function() -- (its own function: the file's main one is at Lua's 200 locals)
      local t0 = Kt.t
      Kt.t = 1000
      Kt.accentFrom(240 / 255, 128 / 255, 48 / 255)
      T.check(Kt.accentNow() == fire, "a window's colour: its accent")
      -- (a window easing its colour from a Water blue to that orange, as the windows do (one rate a channel, frame by
      -- frame): the accent goes from the one to the other and through nothing else -- not the violet, pink and red a
      -- blue-to-orange colour passes)
      local water = Kt.accentOf(104, 144, 240)
      local function along(c, a, b)
        if c == a or c == b then return true end
        -- (on the straight way between them)
        local best = 1e9
        for i = 0, 64 do
          local k = i / 64
          local d = 0
          for j = 1, 3 do d = d + math.abs(c[j] - (a[j] + (b[j] - a[j]) * k)) end
          best = math.min(best, d)
        end
        return best < 6
      end
      local function ease(from, to, frames, rate)
        local r, g, b = from[1] / 255, from[2] / 255, from[3] / 255
        local seen, off = {}, 0
        for _ = 1, frames do
          Kt.t = Kt.t + 1 / 60
          r = Kt.approach(r, to[1] / 255, 1 / 60, rate)
          g = Kt.approach(g, to[2] / 255, 1 / 60, rate)
          b = Kt.approach(b, to[3] / 255, 1 / 60, rate)
          Kt.accentFrom(r, g, b)
          local c = Kt.accentNow()
          if c and not seen[c] then seen[c] = true end
        end
        return seen
      end
      Kt.t = 2000
      Kt.accentFrom(104 / 255, 144 / 255, 240 / 255)
      T.check(Kt.accentNow() == water, "a Water blue: its accent")
      for _, rate in ipairs({ 6, 9, 16 }) do
        local fromA = Kt.accentNow()
        local toA = rate % 2 == 0 and fire or water
        local toC = rate % 2 == 0 and { 240, 128, 48 } or { 104, 144, 240 }
        local fromC = rate % 2 == 0 and { 104, 144, 240 } or { 240, 128, 48 }
        local seen = ease(fromC, toC, 90, rate)
        local stray, n = 0, 0
        for c in pairs(seen) do
          n = n + 1
          if not along(c, fromA, toA) then stray = stray + 1 end
        end
        T.check(stray == 0 and Kt.accentNow() == toA and n >= 4,
          ("eased at %d: the accent blends straight to the new one (%d shades, %d off the way)"):format(rate, n, stray))
        Kt.t = Kt.t + 0.1
      end
      -- (a grey window: the blue, once its colour has stopped)
      Kt.t = 3000
      Kt.accentFrom(240 / 255, 128 / 255, 48 / 255)
      for _ = 1, 30 do Kt.t = Kt.t + 1 / 60 Kt.accentFrom(0.5, 0.5, 0.5) end
      T.check(Kt.accentNow() == nil, "a grey colour, still: the blue")
      Kt.t = t0
      Kt.accent(nil)
    end)()
    T.check(Kt.toneFill(blue) == blue, "no accent: the blue")
    Kt.setTheme("retro")
    Kt.accent(fire)
    T.check(Kt.accentNow() == nil, "the Retro themes keep the blue")
    Kt.setTheme(th0)
  end
  -- (Retro: the light tone, the retro style; a white card cream, the words and the accent as they are; held by
  -- K.styleHold -- the Pokémon Center, the PC's body -- the glass style again, the colours still Retro's)
  for _, w in ipairs({ { "heartGold", "light", "johto" }, { "soulSilver", "dark", "johto" }, { "white", "light", "unova" },
                       { "black", "dark", "unova" } }) do
    press("right")
    T.check(Set.get("theme") == w[1] and Kt.themeName() == w[1] and Kt.theme() == w[2] and Kt.shape() == w[3] and not Kt.retro()
      and Kt.pale() == (w[2] == "light"), "Right: " .. w[1] .. ", its tone and its shapes")
    local okS = pcall(draw, 2)
    T.check(okS and not D.state().winFailed, "Settings draws in " .. w[1])
    Kt.styleHold(true)
    T.check(Kt.shape() == nil and Kt.style() == w[3], "style held: glass shapes, the theme's own style remembered")
    Kt.styleHold(false)
  end
  press("right")
  T.check(Set.get("theme") == "retro" and Kt.themeName() == "retro" and Kt.theme() == "light" and Kt.retro() == true,
          "Right: Retro, a light tone, the retro style")
  local okR = pcall(draw, 2)
  T.check(okR and not D.state().winFailed, "Settings draws in Retro")
  local cream = Kt.toneFill(Kt.UI.card)
  T.check(cream[1] > 240 and cream[3] < cream[1] - 15 and Kt.toneInk(Kt.UI.label) == Kt.UI.label
          and Kt.toneFill(Kt.UI.accent) == Kt.UI.accent, "Retro: the card cream, the words and the accent as they are")
  Kt.styleHold(true)
  T.check(Kt.retro() == false and Kt.toneFill(Kt.UI.card) == cream, "style held: glass shapes, Retro's colours")
  Kt.styleHold(false)
  Kt.themeHold(true)
  T.check(Kt.retro() == true and Kt.toneFill(Kt.UI.card) == Kt.UI.card, "theme held: the colours as given, still square")
  Kt.themeHold(false)
  press("right")
  T.check(Set.get("theme") == "retroDark" and Kt.theme() == "dark" and Kt.retro() == true, "Right: Retro Dark, a dark tone")
  local okRD = pcall(draw, 2)
  T.check(okRD and not D.state().winFailed, "Settings draws in Retro Dark")
  local navy = Kt.toneFill(Kt.UI.card)
  T.check(navy[1] < 70 and navy[3] > navy[1] + 15 and Kt.toneInk(Kt.UI.label)[1] > 200,
          "Retro Dark: the card navy, the words light")
  press("right")
  T.check(Set.get("theme") == "light" and Kt.theme() == "light" and Kt.retro() == false, "Right: Light again")
  Set.set("themeOpt", nil)
  Set.set("theme", nil)
  T.eq(Set.theme("light"), "light", "nothing chosen: the option's Light")
  Set.set("theme", "dark")
  T.eq(Set.theme("light"), "dark", "the app's Dark over an unchanged option")
  T.eq(Set.theme("oled"), "oled", "the option changed to OLED: it counts")
  X._test.env.setSetting("theme", "light")
  T.check(Kt.theme() == "light", "(back to Light)")
  press("down")
  press("a")
  T.check(Set.get("textSize") == 115 and math.abs(Kt.textScale() - 1.15) < 1e-9, "A: Large, the kit at 115%")
  press("right")
  T.check(Set.get("textSize") == 130 and math.abs(Kt.textScale() - 1.3) < 1e-9, "Right: Larger, 130%")
  local w13 = Kt.width("Pokémon Center", 5)
  Kt.setTextScale(1)
  local w10 = Kt.width("Pokémon Center", 5 * 1.3)
  Kt.setTextScale(1.3)
  T.check(math.abs(w13 - w10) < 1e-9, "the kit measures text at the size")
  local fs = Kt.fit("A long name that won't fit", 5, 70)
  T.check(Kt.width("A long name that won't fit", fs) <= 70.01, "a fitted text still fits at 130%")
  for _, shape in ipairs({ { 480, 320 }, { 320, 480 } }) do
    VP.width, VP.height = shape[1], shape[2]
    draw(2)
    T.check(not D.state().winFailed, "Settings at 130% draws " .. shape[1] .. "x" .. shape[2])
  end
  VP.width, VP.height = 480, 320
  -- (the mod option changed since: it wins; then the app again)
  Set.set("textSizeOpt", nil)
  Set.set("textSize", nil)
  T.eq(Set.textSize(100), 100, "nothing chosen: the option's Normal")
  Set.set("textSize", 130)
  T.eq(Set.textSize(100), 130, "the app's Larger over an unchanged option")
  T.eq(Set.textSize(115), 115, "the option changed to Large: it counts")
  T.eq(Set.get("textSize"), 115, "and the app shows it")
  X._test.env.setSetting("textSize", 100)
  T.check(Kt.textScale() == 1, "(back to Normal)")
end
press("b")
press("b")
T.check(D.window() == nil, "B, B: closed")
X._test.env.setLanguage("en")
X._test.env.setWallpaper("classic")
T.check(I18n.code() == "en" and Set.get("wallpaper") == "classic", "(back to English and Classic)")
draw(30)

-- ------- garbage: the draw, warm
draw(120)
local per = garbageOf(300)
T.check(per < 0.2, ("the draw makes next to no garbage (%.3f KB a frame)"):format(per))

-- ------- Decorate (Ruby / Sapphire / Emerald); a function: the main chunk is at Lua's 200 locals
if rse then (function()
  -- Decorate: our catalogue; placing is the game's cursor, the catalogue again after it
  local Dc, Inv, Core = X._test.decorate, require("src.core.game3.rse.decoration_inventory"), require("src.core.game3.rse.decoration")
  local UiD = require("src.ui.game3.rse.decoration")
  local sess = s
  local inv0, room0, pos0 = sess.decorationInventory, sess.playerRoomDecorations, sess.playerRoomDecorationPositions
  sess.decorationInventory, sess.playerRoomDecorations, sess.playerRoomDecorationPositions = nil, nil, nil
  local function firstOf(cat)
    for d = 1, Core.NUM_DECORATIONS do if Inv.categoryOf(d) == cat then return d end end
  end
  local desk, doll = firstOf(Core.CAT.DESK), firstOf(Core.CAT.DOLL)
  local doll2 = doll + 1
  T.check(Inv.add(desk, sess) and Inv.add(doll2, sess) and Inv.add(doll, sess), "(three decorations)")
  local list = Dc.list(sess)
  T.eq(#list.cats, 8, "the game's eight categories")
  T.check(list.cats[Core.CAT.DESK + 1].count == 1 and not list.cats[Core.CAT.DESK + 1].room, "the desk: not for the bedroom")
  local dolls = list.cats[Core.CAT.DOLL + 1]
  T.check(dolls.room and dolls.count == 2 and dolls.items[1].decor == doll and dolls.items[2].decor == doll2, "the dolls, in the game's order")
  T.check(dolls.items[1].where == "pc" and dolls.countText == "2/40", "in the PC, the count as the game shows it")
  T.check(not dolls.items[1].name:find("%u%u%u") and not dolls.items[1].desc:find("\n"), "words made to read: " .. dolls.items[1].name)
  -- in use: the game's rules
  local roomC = Core.context(sess, true)
  roomC.items[1], roomC.pos[1] = doll, 0
  list = Dc.list(sess)
  T.check(list.used == 1 and list.size == 12, "the room's count")
  T.eq(list.cats[Core.CAT.DOLL + 1].items[1].where, "room", "a doll in the room says so")
  T.check(Dc.toss(sess, list.cats[Core.CAT.DOLL + 1].items[1]) == nil and Inv.has(doll, sess), "and can't be thrown away")
  T.check(Dc.toss(sess, { decor = desk + 1, cat = Core.CAT.DESK, index = 1 }) == nil, "a stale row does nothing")
  -- the window
  local ctxD = D.state().ctx
  local ctxSession0 = ctxD.session
  ctxD.session = sess
  T.check(D.openApp("decorate"), "Decorate opens")
  draw(3)
  local DW = D.window()
  T.check(DW ~= nil and D.isOpen() and DW.state.list ~= nil, "Decorate is a window")
  local ds = DW.state
  local function goCat(cat) while ds.cat ~= cat + 1 do press("r") draw(1) end end
  goCat(Core.CAT.DESK)
  T.eq(#ds.acts, 1, "a desk in the PC: only Toss in the bedroom")
  T.eq(ds.note, "decor.baseOnly", "and says why")
  press("a")
  T.eq(ds.focus, "acts", "A: its actions")
  press("a")
  T.check(ds.confirm ~= nil and ds.confirm.cursor == 2, "Toss asks, Cancel first")
  draw(2)
  press("a")
  T.check(ds.confirm == nil and Inv.has(desk, sess), "Cancel keeps it")
  press("a")
  press("left")
  T.check(ds.confirm.cursor == 1, "over to Toss")
  draw(2)
  press("a")
  T.check(not Inv.has(desk, sess) and ds.focus == "grid", "Toss throws it away")
  draw(2)
  T.check(not D.state().winFailed, "an empty category draws")
  goCat(Core.CAT.DOLL)
  T.eq(ds.acts[1].id, "putAway", "the doll in the room: Put Away")
  local SB = require("src.core.game3.rse.secret_base")
  local hide0, init0 = SB.hideDecorationSprites, SB.initDecorationSprites
  local refreshed = 0
  SB.hideDecorationSprites, SB.initDecorationSprites = function() refreshed = refreshed + 1 end, function() refreshed = refreshed + 10 end
  press("a")
  press("a")
  SB.hideDecorationSprites, SB.initDecorationSprites = hide0, init0
  T.check(roomC.items[1] == 0 and roomC.pos[1] == 0 and refreshed == 11, "it leaves the room, the room set out again")
  T.eq(ds.list.cats[Core.CAT.DOLL + 1].items[1].where, "pc", "and is in the PC")
  T.check(ds.acts[1].id == "place" and ds.acts[2].id == "toss", "in the PC: Place in Room, Toss")
  press("right")
  T.eq(ds.pick, 2, "Right: the next one")
  draw(2)
  draw(120)
  local perD = garbageOf(120)
  T.check(perD < 0.5, ("the window draws next to no garbage (%.3f KB a frame)"):format(perD))
  VP.width, VP.height = 320, 480
  draw(3)
  T.check(not D.state().winFailed, "draws in portrait")
  -- (the categories' strip: slid by its arrows or a finger without choosing one, the chosen one brought back by L / R)
  do
    T.check(ds.tabMost > 0 and ds.tabX > 0, "upright: the tabs a strip slid to the Dolls, the seventh")
    ds.tabTo = false
    for _ = 1, 5 do DW.tap(4005) end
    T.check(ds.tabX == 0 and ds.cat == Core.CAT.DOLL + 1, "its arrow: back to the first ones, the Dolls still chosen")
    DW.tap(4006)
    T.check(ds.tabX > 0, "  and the other way")
    local sx, sy = ds.strip[1] + ds.strip[3] / 2, ds.strip[2] + ds.strip[4] / 2
    local x0, top0 = ds.tabX, ds.top
    DW.pointer("pressed", sx, sy)
    DW.pointer("moved", sx + 20, sy)
    T.check(DW.pointer("released", sx + 20, sy) == true and ds.tabX < x0 and ds.top == top0, "a finger along it slides it, no tap")
    DW.pointer("pressed", sx, sy)
    T.check(DW.pointer("released", sx, sy) == false, "a tap stays a tap")
    press("r")
    press("l")
    draw(2)
    T.check(ds.cat == Core.CAT.DOLL + 1 and ds.tabX > ds.tabMost * 0.5, "L / R: the chosen one in view again")
    ds.pick = 2
    ds.follow = true
    draw(2)
  end
  VP.width, VP.height = 480, 320
  draw(2)
  -- placing: the game's cursor with this doll in hand, and back here after it
  local Fade = require("src.ui.game3.fade")
  local begin0 = Fade.begin
  local fades = {}
  Fade.begin = function(_, _, fn) fades[#fades + 1] = fn end
  local hand0 = UiD.handleInput
  press("a")
  press("a")
  T.check(not D.isOpen() and UiD.isOpen() and UiD.state == "fading" and UiD.category == Core.CAT.DOLL, "Place: the game's screen, past its lists")
  T.eq(UiD.scroll + UiD.row + 1, 2, "on this decoration")
  table.remove(fades, 1)()
  T.check(UiD.mode ~= nil and UiD.mode.kind == "place" and UiD.mode.decor == doll2, "the cursor, holding it")
  if #fades > 0 then table.remove(fades, 1)() end
  T.eq(UiD.state, "place", "and the player moves it")
  local idle = { wasPressed = function() return false end, isDown = function() return false end }
  UiD.handleInput(idle)
  UiD.mode, UiD.state = nil, "fading"   -- (the game's cancel, having faded to black)
  UiD.view = "items"
  UiD.handleInput(idle)
  T.check(not UiD.isOpen() and D.isOpen() and UiD.handleInput == hand0, "over: the game's menu closes without showing its list, the wrap gone")
  T.check(Stack.has("woob_os"), "and the desktop is back")
  draw(3)
  local back = D.window()
  T.check(back ~= nil and back.state.cat == Core.CAT.DOLL + 1 and back.state.pick == 2, "on the same decoration")
  Fade.begin = begin0
  -- (upright, the grid scrolled half a row up under the category chips: a cell's taps kept to the grid -- one
  -- there took the chips' taps -- AUDIT_TODO S17)
  if back then
    local bs = back.state
    local n = 0
    for d = 1, Core.NUM_DECORATIONS do
      if Inv.categoryOf(d) == Core.CAT.DOLL and not Inv.has(d, sess) and Inv.add(d, sess) then n = n + 1 end
    end
    bs.list = Dc.list(sess)
    VP.width, VP.height = 270, 440   -- (narrow enough that they don't all fit)
    draw(3)
    back.scroll(-((bs.cell or 24) + 2) * 0.5)
    draw(1)
    local Kt = X._test.kit
    local over, cells = 0, 0
    for _, a in ipairs(Kt.hits) do
      if a.kind == "win" and type(a.arg) == "number" and a.arg > 2000 and a.arg < 3000 then
        cells = cells + 1
        for _, b in ipairs(Kt.hits) do
          if b.kind == "win" and type(b.arg) == "number" and b.arg > 1000 and b.arg < 2000
             and a[1] < b[1] + b[3] and b[1] < a[1] + a[3] and a[2] < b[2] + b[4] and b[2] < a[2] + a[4] then
            over = over + 1
          end
        end
      end
    end
    T.check(n > 0 and bs.top > 0 and cells > 0, "(upright, many dolls, the grid scrolled: " .. n .. ", " .. tostring(bs.top) .. ")")
    T.eq(over, 0, "a cell scrolled under the chips: its taps stay in the grid")
    VP.width, VP.height = 480, 320
    draw(2)
  end
  press("b")
  draw(60)
  T.check(D.window() == nil, "B closes it")
  sess.decorationInventory, sess.playerRoomDecorations, sess.playerRoomDecorationPositions = inv0, room0, pos0
  ctxD.session = ctxSession0
  st = D.state()
  draw(30)
end)() end

-- ------- other mods' apps: the icons they choose from, their colours, what's refused
;(function()
  local pub = X.apps
  local names = pub.icons()
  T.eq(#names, 33, "33 pictures to choose from")
  names[1] = "changed"
  T.check(pub.icons()[1] ~= "changed", "and the list handed out is a copy")
  names = pub.icons()
  local function refused(app, word, what)
    local ok, why = pub.register(app)
    T.check(ok == false and tostring(why):find(word, 1, true) ~= nil, what .. " (" .. tostring(why) .. ")")
  end
  refused({ id = "ext_nope", glyph = "nope", open = noop }, "nope", "a picture that isn't in the set is refused")
  refused({ id = "ext_none", open = noop }, "no glyph", "so is none at all")
  refused({ id = "ext_frac", glyph = "flame", color = { 0.2, 0.5, 0.9 }, open = noop }, "0..255", "a colour in love's 0..1")
  refused({ id = "ext_big", glyph = "flame", color = { 300, 0, 0 }, open = noop }, "0..255", "a colour out of range")
  refused({ id = "ext_txt", glyph = "flame", color = "red", open = noop }, "{ r, g, b }", "a colour that isn't one")
  T.check(Apps.byId("ext_nope") == nil and Apps.byId("ext_frac") == nil, "and none of those was added")
  local mine = { 255, 90, 10 }
  T.check(pub.register({ id = "ext_flame", label = "Flame", glyph = "flame", color = mine, order = 5, open = noop }),
    "an app with a picture and a colour")
  mine[1] = 0
  T.eq(Apps.byId("ext_flame").color[1], 255, "its colour kept as it was given")
  T.check(pub.register({ id = "ext_black", glyph = "cube", color = { 0, 0, 0 }, open = noop }), "black is a colour")
  T.check(pub.register({ id = "ext_gear", glyph = "gear", open = noop }), "a built-in app's picture still works")
  T.check(pub.register({ id = "ext_fn", glyph = function() end, open = noop }), "and so does drawing its own")
  T.eq(Apps.byId("ext_gear").color[1], 120, "no colour: grey")
  for _, name in ipairs(names) do
    local calls = 0
    local counting = setmetatable({}, { __index = function() return function() calls = calls + 1 end end })
    D.glyph(counting, name, 50, 50, 40, 1, mine)
    T.check(calls > 7, name .. " draws something")
  end
  st.ctx.logoff()
  openPc({ startMode = "select" })
  st = D.state()
  D.skipBoot()
  draw(30)
  local onGrid = false
  for _, app in ipairs(st.grid) do onGrid = onGrid or app.id == "ext_flame" end
  T.check(onGrid, "it's on the home screen")
  local tile = { 200, 60, 90 }
  local best = math.huge
  for _ = 1, 4 do
    collectgarbage("collect")
    collectgarbage("stop")
    local kb = collectgarbage("count")
    for _ = 1, 60 do
      for i = 1, #names do D.glyph(G, names[i], 50, 50, 40, 1, tile) end
    end
    best = math.min(best, (collectgarbage("count") - kb) / 60)
    collectgarbage("restart")
  end
  T.check(best < 0.5, string.format("all 33 together make next to no garbage (%.3f KB/frame)", best))
end)()

-- ------- the App Store: what can be removed, the window, the home screen following it
;(function()
  local function onHome(id)
    for i, app in ipairs(st.grid) do if app.id == id then return i end end
    for i, app in ipairs(st.dock) do if app.id == id then return i end end
  end
  for _, id in ipairs({ "storage", "items", "mail", "map", "oak", "hall", "decorate", "phone", "condition", "ribbons",
                        "settings", "store", "logoff" }) do
    T.check(not Apps.setInstalled(id, false), id .. " can't be removed")
    T.check(Apps.byId(id) == nil or Apps.isInstalled(id), "and stays")
  end
  T.check(Apps.byId("store") ~= nil and not Apps.byId("store").removable, "the App Store can't remove itself")
  T.check(not Apps.setInstalled("test1", false), "an app the registry wasn't told is removable stays")
  local X_S = X._test.settings
  local kept0 = X_S.get("removedApps", nil)
  local home0 = onHome("auction")
  T.check(home0 ~= nil, "R-Bay starts on the home screen")

  T.check(D.openApp("store"), "the App Store opens")
  local W0 = D.window()
  local ss = W0.state
  draw(3)
  local function rowOf(id)
    for i, row in ipairs(ss.rows) do if row.id == id then return i, row end end
  end
  T.check(rowOf("gts") and rowOf("mart") and rowOf("auction") and rowOf("slots"), "WoobOS's extras are in it")
  T.check(rowOf("storage") == nil and rowOf("map") == nil and rowOf("store") == nil, "the game's own apps aren't")
  local iFlame, flame = rowOf("ext_flame")
  T.check(flame ~= nil and flame.app.fromMod == true, "another mod's app is")
  T.check(ss.rows[iFlame - 1].app.fromMod ~= true or iFlame > 1, "after WoobOS's own")
  T.check(ss.hero ~= nil and ss.pick == 0, "a featured app, first in the list")
  T.eq(#ss.cards, 2, "two groups: WoobOS's and the mods'")

  -- by buttons: down to R-Bay, its page, Remove (Cancel first), Remove
  local iAuc = rowOf("auction")
  for _ = 1, iAuc do press("down") end
  T.eq(ss.pick, iAuc, "the D-pad walks the list")
  press("a")
  T.check(ss.page ~= nil and ss.page.id == "auction", "A: its page")
  draw(2)
  press("right")
  T.eq(ss.act, 2, "Remove is next to Open")
  press("a")
  T.check(ss.confirm ~= nil and ss.confirm.cursor == 2, "it asks, Cancel chosen")
  press("a")
  T.check(ss.confirm == nil and Apps.isInstalled("auction"), "Cancel keeps it")
  press("a")
  press("left")
  press("a")
  T.check(not Apps.isInstalled("auction"), "Remove: gone")
  T.eq(X_S.get("removedApps", nil), "auction", "kept with the settings")
  T.check(onHome("auction") == nil, "and off the home screen at once")
  T.check(ss.page ~= nil and not ss.page.installed, "the page stays, ready to GET")
  draw(2)
  local listed = false
  for _, app in ipairs(Apps.list({ mode = "pad", row = function() end })) do listed = listed or app.id == "auction" end
  T.check(not listed, "and off WoobPad")
  T.check(#ss.rows > 0 and rowOf("auction") ~= nil, "still in the store")

  press("a")
  T.check(Apps.isInstalled("auction") and onHome("auction") == home0, "GET: back in its old place")
  T.check(ss.job ~= nil and ss.job.id == "auction", "the ring fills")
  press("a")
  T.check(W0 == D.window(), "and nothing opens until it's done")
  draw(90)
  T.check(ss.job == nil and ss.toast ~= nil, "installed, it says so")
  press("b")
  T.check(ss.page == nil and D.window() == W0, "B: back to the list")

  -- by touch: a row's own GET
  Apps.setInstalled("slots", false)
  T.check(D.openApp("store"), "(opened again, as the player would find it)")
  W0 = D.window()
  ss = W0.state
  draw(3)
  T.check(not select(2, rowOf("slots")).installed, "a removed app shows GET")
  W0.tap(2000 + rowOf("slots"))
  T.check(Apps.isInstalled("slots"), "a tap on GET installs from the list")
  draw(90)
  local kb = garbageOf(120)
  T.check(kb < 0.5, string.format("the list makes next to no garbage (%.3f KB/frame)", kb))
  W0.tap(1000 + rowOf("slots"))
  T.check(ss.page ~= nil and ss.page.id == "slots", "a tap on a row: its page")
  draw(2)
  kb = garbageOf(120)
  T.check(kb < 0.5, string.format("its page makes next to no garbage (%.3f KB/frame)", kb))
  local _, rSlots = rowOf("slots")
  W0.tap(3000 + 1)
  T.check(D.window() ~= W0 and D.state().winApp == rSlots.app, "OPEN: the app, in place of the store")
  D.closeWindow()
  draw(60)

  -- a removed app's notification still opens it, and a new session keeps it removed
  Apps.setInstalled("gts", false)
  st.ctx.logoff()
  openPc({ startMode = "select" })
  st = D.state()
  D.skipBoot()
  draw(30)
  T.check(onHome("gts") == nil, "removed stays removed the next time the PC is on")
  T.check(D.openApp("gts"), "but a notification can still open it")
  D.closeWindow()
  draw(60)
  Apps.setInstalled("gts", true)
  X_S.set("removedApps", kept0)
end)()

st.ctx.logoff()
-- ------- a real shop counter (src/realshop.lua): the game's shop screen opens ours, full screen, that
-- counter's goods at its prices, bought by the game's rules; its onClose once
do
  local Rs, Tm = X._test.env.realShop, X._test.townmap
  -- (the host's fade through black: run through its steps at once)
  local function unveil()
    for _ = 1, 6 do
      local r = Tm.isOpen() and Tm.state()
      local v = r and r.veil
      if not (v and v.phase and v.phase ~= "gone") then return end
      v.t = v.t - 10
      Tm.draw(G, VP)
    end
  end
  T.check(Rs ~= nil, "the real shops are made")
  -- (a department store's floor takes its look from what's on its shelves, whatever language the names are in)
  do
    local Map, Items = require("src.core.game3.map"), require("src.core.game3.items_data")
    local def0, info0 = Map.currentDef, Items.info
    Map.currentDef = function() return { id = "FR_CELADON_DEPARTMENT_STORE_2F" } end
    local en = Rs.make({ items = { POTION }, session = s })
    Items.info = function(id)
      local info = info0(id)
      if info and id == POTION then info.name = "ZTRANK" end
      return info
    end
    local other = Rs.make({ items = { POTION }, session = s })
    Items.info, Map.currentDef = info0, def0
    T.check(en and other and en.theme and other.theme == en.theme, "a translated Potion's floor keeps its look")
    T.check(other and other.tabs()[1].rows[1].name == "Ztrank", "its name is the translation's")
  end
  local closedN = 0
  s.money = 5000
  local balls0 = Bag.get(s.bag, 4) or 0
  local opened = Rs and Rs.open({ items = { 4, POTION }, session = s, onClose = function() closedN = closedN + 1 end })
  T.check(opened and Tm.isOpen(), "a shop counter: ours, full screen")
  local SW = Tm.isOpen() and Tm.state().win
  local shopM = Tm.isOpen() and Tm.state().ctx.shop
  T.check(SW and shopM and SW.state.rows[1] and SW.state.rows[1].id == 4 and #SW.state.rows == 2,
          "its own goods: the counter's two")
  local ok, bonus = shopM.buy(s, 4, 10)
  T.check(ok and (Bag.get(s.bag, 4) or 0) == balls0 + 10 and s.money == 5000 - 2000, "ten Poké Balls bought")
  T.check(bonus == rse, rse and "a Premier Ball with them (Ruby / Sapphire / Emerald)" or "no Premier Ball (FireRed / LeafGreen, as the game)")
  for _ = 1, 30 do clock = clock + 1 / 60; Tm.draw(G, VP) end
  T.check(not Tm.state().winFailed, "the shop draws")
  -- (a row with none left -- a bargain stall's one of each bought: no stepper, the clerk says so, nothing bought;
  -- drawn dimmed with its tag -- AUDIT_TODO S16)
  do
    local ss = SW.state
    local gone = ss.rows[2]
    gone.soldOut = true
    local money0, have0 = s.money, Bag.get(s.bag, gone.id) or 0
    SW.tap(2)
    SW.tap(2)
    T.check(ss.cursor == 2 and ss.focus == "list" and ss.say and ss.say.key == "mart.say.sold",
      "sold out: A on it opens no stepper, the clerk says it's gone (" .. tostring(ss.focus) .. ")")
    SW.tap(2011)
    SW.tap(2015)
    T.eq(ss.focus, "list", "  nor do its - / + or the number")
    SW.tap(2012)
    T.check(s.money == money0 and (Bag.get(s.bag, gone.id) or 0) == have0, "  and Buy buys nothing")
    local sold, Kt = 0, X._test.kit
    local bold0 = Kt.bold
    Kt.bold = function(w, ...) if w == X._test.i18n("mart.sold") then sold = sold + 1 end return bold0(w, ...) end
    for _ = 1, 3 do clock = clock + 1 / 60; Tm.draw(G, VP) end
    Kt.bold = bold0
    T.check(not Tm.state().winFailed and sold >= 2, "  drawn tagged, in its row and on the stand (" .. sold .. ")")
    gone.soldOut = nil
    SW.tap(1)
  end
  Tm.state().ctx.done()
  T.check(Tm.isOpen() and Tm.veiling() and closedN == 0, "closing: back through black first, the game waiting")
  unveil()
  T.check(not Tm.isOpen() and closedN == 1, "closed: the game's onClose, once")
  Tm.close()
  T.eq(closedN, 1, "(not twice)")
  -- (the option off: the game's own shop screen, ours never opening)
  do
    local SM = require("src.ui.game3.shop_menu")
    local w = rawget(SM, "__woobOs")
    T.check(w ~= nil, "the game's shop screen is wrapped")
    if w then
      local orig, origN = w.orig, 0
      w.orig = function() origN = origN + 1 end
      local o = run.loader.modOptions.woob_os or {}
      run.loader.modOptions.woob_os = o
      o.realShops = false
      SM.show({ items = { 4, POTION }, session = s, onClose = function() end })
      T.check(origN == 1 and not Tm.isOpen(), "Real Shops off: the game's own shop, ours closed")
      o.realShops = nil
      -- (a shop another mod opens itself -- Diamond Digging's fossil trader, paid in its spheres -- not a
      -- counter's: the game's own)
      SM.show({ items = { 4, POTION }, session = s, onClose = function() end })
      T.check(origN == 2 and not Tm.isOpen(), "a shop another mod opens itself: the game's own, not ours")
      -- (a counter's: ours, with the goods another mod's wrap of show adds -- as Diamond Digging's Mining
      -- Tools -- read where the game's screen would be pushed, and nothing of the game's screen left behind)
      local BIKE = 360
      local ItemsData = require("src.core.game3.items_data")
      for _, n in ipairs({ 360, 259, 265 }) do
        local okP, p = pcall(ItemsData.pocketOf, n)
        if okP and p == "KEY_ITEMS" then BIKE = n break end
      end
      local Stack3 = require("src.ui.game3.stack")
      -- (the game's own show as far as it matters here -- its fields, then on the stack; Ruby / Sapphire's
      -- needs its art, which this test's cart has none of)
      local function gameShow(o)
        SM.open, SM._items, SM._session, SM._onClose = true, o.items, o.session, o.onClose
        Stack3.push("shop", SM, { hideBelow = false })
      end
      w.orig = function(opts)
        local c = {}
        for k, v in pairs(opts) do c[k] = v end
        c.items = { opts.items[1], opts.items[2], BIKE }
        return gameShow(c)
      end
      local top0 = Stack3.top and Stack3.top()
      local closedC = 0
      Rs.counter = 1
      SM.show({ items = { 4, POTION }, session = s, onClose = function() closedC = closedC + 1 end })
      Rs.counter = 0
      unveil()
      local cm = Tm.isOpen() and Tm.state().ctx.shop
      local rowsC = cm and cm.tabs()[1].rows or {}
      local bike = rowsC[3]
      T.check(#rowsC == 3 and bike and bike.id == BIKE and bike.one,
        "a counter's shop: ours, with another mod's key item, one at a time (" .. #rowsC .. ")")
      T.check(SM.open ~= true and SM._session == nil and (Stack3.top and Stack3.top()) ~= SM,
        "  nothing of the game's own screen left open (" .. tostring(top0 and top0.id) .. ")")
      if Bag.remove then pcall(Bag.remove, s.bag, BIKE, 99) end
      s.money = 100000
      local okK = cm and cm.buy(s, BIKE, 5)
      T.check(okK and (Bag.get(s.bag, BIKE) or 0) == 1 and bike.soldOut, "  bought: one, then sold out")
      if Tm.isOpen() then Tm.state().ctx.done() end
      unveil()
      T.eq(closedC, 1, "  closed: the game's onClose, once")
      if Bag.remove then pcall(Bag.remove, s.bag, BIKE, 99) end
      -- (a chain that never reaches the game's screen: another mod's own screen, left to it)
      w.orig = function() origN = origN + 1 end
      Rs.counter = 1
      SM.show({ items = { 4, POTION }, session = s, onClose = function() end })
      Rs.counter = 0
      T.check(origN == 3 and not Tm.isOpen(), "a counter another mod's own screen takes: left to it")
      w.orig = orig
    end
  end
  -- (out in the open, a town's own map: a market stall -- the tent, the table, the sea behind; a Mart
  -- indoors stays a Mart)
  local Map = require("src.core.game3.map")
  local def0 = Map.currentDef
  local outdoorId = rse and "EM_SLATEPORT_CITY" or "FR_VIRIDIAN_CITY"
  Map.currentDef = function() return { id = outdoorId } end
  local okS = Rs.open({ items = { 4, POTION }, session = s, onClose = noop })
  unveil()
  local stallM = okS and Tm.isOpen() and Tm.state().ctx.shop
  T.check(stallM and stallM.kind == "stall" and stallM.sub == "Market Stall" and stallM.theme and stallM.theme.stripe[1] == 96,
          "a counter out in the open (" .. outdoorId .. "): a market stall (" .. tostring(stallM and stallM.kind) .. ")")
  for _ = 1, 30 do clock = clock + 1 / 60; Tm.draw(G, VP) end
  T.check(Tm.isOpen() and not Tm.state().winFailed, "the stall draws")
  -- (headless the engine's glyph draw allocates, no font: stubbed while measuring, as the Mart's; and the
  -- Mart's own counter measured the same way, beside it)
  local FG = require("src.ui.game3.frlg_font")
  local glyph0 = FG.drawGlyph
  FG.drawGlyph = function() return 7 end
  local function kbOf()
    local kb = math.huge
    for _ = 1, 4 do
      collectgarbage("collect")
      collectgarbage("stop")
      local k0 = collectgarbage("count")
      for _ = 1, 60 do clock = clock + 1 / 60; Tm.draw(G, VP) end
      kb = math.min(kb, (collectgarbage("count") - k0) / 60)
      collectgarbage("restart")
    end
    return kb
  end
  local kbS = kbOf()
  FG.drawGlyph = glyph0
  T.check(kbS < 0.5, ("the stall: next to no garbage (%.3f KB a frame)"):format(kbS))
  if Tm.isOpen() then Tm.state().ctx.done() end
  unveil()
  Map.currentDef = function() return { id = rse and "EM_SLATEPORT_CITY_MART" or "FR_VIRIDIAN_CITY_MART" } end
  local okM = Rs.open({ items = { 4, POTION }, session = s, onClose = noop })
  local martM = okM and Tm.isOpen() and Tm.state().ctx.shop
  T.check(martM and martM.kind == "mart", "the Poké Mart indoors: a Mart (" .. tostring(martM and martM.kind) .. ")")
  if Tm.isOpen() then Tm.state().ctx.done() end
  unveil()
  Map.currentDef = def0
  -- (straight to the counter: a clerk's script as the games have it -- the greeting, a flag's check, the
  -- shop, the goodbye -- runs only its lock / faceplayer / checkflag / goto_if / pokemart / release)
  local function clerk(oursOpens)
    local list = {
      { op = "lock" }, { op = "faceplayer" }, { op = "message", ptr = "hi" }, { op = "waitmessage" },
      { op = "checkflag", flag = 116 }, { op = "goto_if", target = "x" }, { op = "pokemart", ptr = "goods" },
      { op = "loadword", dest = 0, value = "bye" }, { op = "callstd", std = 4 }, { op = "release" },
    }
    local vm = { ctx = { pc = { listKey = "k", index = 1 } }, scripts = { k = list } }
    local ran = {}
    local function nxt(_, op)
      ran[#ran + 1] = op
      if op == "pokemart" and oursOpens then
        Rs.open({ items = { 4, POTION }, session = s, onClose = noop })
        if Tm.isOpen() then Tm.state().ctx.done() end
        unveil()
  unveil()
      end
      return false
    end
    for i, row in ipairs(list) do
      vm.ctx.pc.index = i + 1
      Rs.command(nxt, { runner = vm }, row.op, row)
    end
    return table.concat(ran, ",")
  end
  T.eq(clerk(true), "lock,faceplayer,checkflag,goto_if,pokemart,release",
       "a clerk's script: no greeting or goodbye round ours")
  T.eq(clerk(false), "lock,faceplayer,checkflag,goto_if,pokemart,loadword,callstd,release",
       "the game's own shop (ours not opened): its goodbye kept")
end

-- ------- the face: Inter (assets/fonts/inter), its Regular for words, its SemiBold for bold
do
  for _, f in ipairs({ "Inter-Regular.ttf", "Inter-SemiBold.ttf", "LICENSE.txt" }) do
    local h = io.open("mods/woob_os/assets/fonts/inter/" .. f, "rb")
    T.check(h ~= nil, "assets/fonts/inter/" .. f .. " is there")
    if h then h:close() end
  end
  local Kt = X._test.kit
  local asked, nf0 = {}, G.newFont
  G.newFont = function(a, ...) asked[#asked + 1] = type(a) == "string" and a:match("[^/]+$") or "-" return nf0(a, ...) end
  Kt.frame(G, VP, D.PAGE, 0)
  Kt.width("a size no other check uses", 37.3)
  Kt.bold("and bold at it", 0, 0, 37.3, Kt.WHITE)
  G.newFont = nf0
  T.eq(asked[1], "Inter-Regular.ttf", "words: Inter's Regular")
  T.eq(asked[2], "Inter-SemiBold.ttf", "bold: its SemiBold, drawn once")
end

-- ------- the typefaces (src/typefaces.lua, Settings > Display > Typeface): each one's files and licence; offered
-- only with the language's letters; the chosen one's files on the kit; Inter while the language isn't its
do
  local Tf, Kt, E, I = X._test.typefaces, X._test.kit, X._test.env, X._test.i18n
  T.check(Tf ~= nil and #Tf.FACES == 6, "six typefaces")
  for _, f in ipairs(Tf and Tf.FACES or {}) do
    for _, file in ipairs({ f.regular, f.bold or false, f.id == "inter" and "LICENSE.txt" or "OFL.txt" }) do
      if file then
        local h = io.open("mods/woob_os/assets/fonts/" .. f.dir .. "/" .. file, "rb")
        T.check(h ~= nil, "assets/fonts/" .. f.dir .. "/" .. file .. " is there")
        if h then h:close() end
      end
    end
  end
  local lang0 = I.code()
  T.check(Tf.letters("ja"):find("\227\129", 1, true) ~= nil and Tf.letters("fr"):find("\195\169", 1, true) ~= nil
          and not Tf.letters("en"):find("\227", 1, true), "a language's letters: kana for Japanese, é for French")
  -- (a stand-in for the fonts' own glyphs: only Galmuri11 and DotGothic16 have kana)
  Tf.coverWith(function(face, need) return face.id == "galmuri" or face.id == "dotgothic" or not need:find("[\227-\233]") end)
  Tf.forget()
  E.setLanguage("ja")
  T.eq(table.concat(Tf.choices(), ","), "inter,galmuri,dotgothic", "Japanese: Inter, Galmuri11 and DotGothic16 offered")
  E.setLanguage("en")
  T.eq(#Tf.choices(), 6, "English: all six offered")
  local asked, nf0 = {}, G.newFont
  G.newFont = function(a, ...) asked[#asked + 1] = type(a) == "string" and a:match("[^/]+$") or "-" return nf0(a, ...) end
  E.setSetting("typeface", "galmuri")
  Kt.width("a size no other check uses either", 41.3)
  Kt.bold("and bold at it", 0, 0, 41.3, Kt.WHITE)
  G.newFont = nf0
  T.check(Tf.id() == "galmuri" and asked[1] == "Galmuri11-Regular.ttf", "Galmuri11 chosen: its fonts on the kit ("
          .. tostring(asked[1]) .. ")")
  T.eq(asked[2], "Galmuri11-SemiBold.ttf", "  and its bold's")
  local behind = 0
  local font = { setFallbacks = function(_, ...) behind = select("#", ...) end }
  Tf.fallback(font, 43, false, false)
  T.eq(behind, 2, "behind the regular: Inter and Plain Pixel")
  Tf.fallback(font, 43, false, true)
  T.eq(behind, 3, "behind the bold: the regular too, for kanji and Hangul")
  T.check(Tf.money(), "it has a Pokédollar sign of its own")
  E.setLanguage("ja")
  T.eq(Tf.id(), "galmuri", "Japanese: Galmuri11 writes it")
  E.setSetting("typeface", "nunito")
  T.eq(Tf.id(), "inter", "Japanese, which Nunito can't write: Inter while it's chosen")
  E.setLanguage("en")
  T.eq(Tf.id(), "nunito", "back to English: Nunito again")
  E.setSetting("typeface", "inter")
  T.eq(Tf.id(), "inter", "Inter again")
  -- (none chosen: Rubik, the face in use from the start; Inter in a language it can't write)
  T.eq(Tf.DEFAULT, "rubik", "the face while none was chosen: Rubik")
  E.setSetting("typeface", nil)
  T.eq(Tf.id(), "rubik", "no face chosen: Rubik")
  E.setLanguage("ja")
  T.eq(Tf.id(), "inter", "no face chosen, in Japanese: Inter")
  E.setLanguage("en")
  -- (a Retro theme brings its pixel face once, and leaving gives the face back -- unless the player chose one)
  E.setSetting("theme", "light")
  E.setSetting("theme", "retro")
  T.check(Set.get("typeface") == "galmuri" and Tf.id() == "galmuri", "into Retro with none chosen: Galmuri11")
  E.setSetting("theme", "light")
  T.check(Set.get("typeface") == "rubik" and Tf.id() == "rubik", "out of Retro: Rubik again")
  E.setSetting("typeface", "inter")
  E.setSetting("theme", "retro")
  T.check(Set.get("typeface") == "galmuri" and Tf.id() == "galmuri", "into Retro with Inter: Galmuri11")
  E.setSetting("theme", "retroDark")
  T.eq(Tf.id(), "galmuri", "Retro to Retro Dark: the same face")
  E.setSetting("theme", "dark")
  T.check(Set.get("typeface") == "inter" and Tf.id() == "inter", "out of Retro: Inter again")
  E.setSetting("typeface", "nunito")
  E.setSetting("theme", "retro")
  T.eq(Tf.id(), "nunito", "into Retro with a face chosen: it stays")
  E.setSetting("typeface", "galmuri")
  E.setSetting("theme", "light")
  T.eq(Tf.id(), "galmuri", "out of Retro with a pixel face the player chose: it stays")
  E.setSetting("typeface", "inter")
  E.setLanguage("ja")
  E.setSetting("theme", "retro")
  T.check(Set.get("typeface") == "galmuri" and Tf.id() == "galmuri", "into Retro in Japanese: Galmuri11 too")
  E.setSetting("theme", "light")
  T.eq(Tf.id(), "inter", "and Inter again")
  -- (a language file with letters Galmuri11's file leaves out)
  Tf.coverWith(function(face) return face.id == "dotgothic" end)
  Tf.forget()
  E.setSetting("theme", "retro")
  T.check(Set.get("typeface") == "dotgothic" and Tf.id() == "dotgothic", "into Retro where Galmuri11 lacks a letter: DotGothic16")
  E.setSetting("theme", "light")
  T.eq(Tf.id(), "inter", "and Inter again")
  E.setLanguage(lang0)
end

-- ------- a saved Pixelify Sans is Galmuri11 from the start, however it came to be chosen; the way out of Retro works
do
  local make = dofile("mods/woob_os/src/typefaces.lua")
  local function start(saved)
    local Tf = make({
      setting = function(key, default) if saved[key] == nil then return default end return saved[key] end,
      save = function(key, v) saved[key] = v end, code = function() return "en" end, raw = function() return {} end,
    })
    Tf.coverWith(function() return true end)
    Tf.forget()
    Tf.refresh()
    return Tf
  end
  for _, back in ipairs({ "rubik", "inter" }) do
    local s = { theme = "retro", typeface = "pixelify", typefaceAuto = "pixelify", typefaceBack = back, typefaceStyle = "retro" }
    local Tf = start(s)
    T.check(Tf.id() == "galmuri" and s.typeface == "galmuri", "saved with a Retro theme: Galmuri11, in the settings too")
    Tf.themeChanged("retro")
    T.eq(Tf.id(), "galmuri", "  still, once the theme is applied")
    Tf.themeChanged(false)
    T.check(Tf.id() == back and s.typeface == back and s.typefaceAuto == "", "  out of Retro: " .. back .. " again")
    Tf.themeChanged("retro")
    T.check(Tf.id() == "galmuri" and s.typefaceBack == back, "  and into it: Galmuri11")
  end
  local s = { typeface = "pixelify", typefaceStyle = "retro", typefaceAuto = "" }
  local Tf = start(s)
  T.check(Tf.id() == "galmuri" and s.typeface == "galmuri", "chosen by hand: Galmuri11, in the settings too")
  Tf.themeChanged("retro")
  Tf.themeChanged(false)
  T.check(Tf.id() == "galmuri" and s.typeface == "galmuri", "  out of Retro: it stays")
  s = { typeface = "pixelify" }
  Tf = start(s)
  Tf.themeChanged(false)
  T.check(Tf.id() == "galmuri" and s.typefaceAuto == nil, "chosen by hand in Light: Galmuri11")
  s = { typeface = "nunito", typefaceAuto = "pixelify", typefaceBack = "rubik", typefaceStyle = "retro" }
  Tf = start(s)
  Tf.themeChanged("retro")
  Tf.themeChanged(false)
  T.eq(Tf.id(), "nunito", "another face chosen since, in Retro: it stays")
  s = { typeface = "no such face" }
  T.check(start(s).id() == "rubik" and s.typeface == "no such face", "an id nobody knows: Rubik, the setting left alone")
end

-- ------- the atlas (assets/ui_atlas.png, made by tools/build_atlas.py): its map and the picture agree
do
  local map = dofile("mods/woob_os/src/ui_atlas.lua")
  local f = io.open("mods/woob_os/" .. map.file, "rb")
  local head = f and f:read(24) or ""
  if f then f:close() end
  local function u32(s, i) local a, b, c, d = s:byte(i, i + 3) return ((a * 256 + b) * 256 + c) * 256 + d end
  T.check(head:sub(2, 4) == "PNG", "the atlas is there, a PNG")
  T.check(#head == 24 and u32(head, 17) == map.w and u32(head, 21) == map.h, "the atlas the size its map says")
  local missing = {}
  for id = 0, 18 do
    if not map["type" .. id] then missing[#missing + 1] = "type" .. id end
  end
  for _, n in ipairs({ "typeBadge", "ball", "starFull", "starBlank", "star4", "male", "female", "chipAtk", "chipDef", "pocketItems",
                       "pocketKey", "pocketTm", "pocketBerries", "pocketPyramid" }) do
    if not map[n] then missing[#missing + 1] = n end
  end
  T.eq(table.concat(missing, ","), "", "every picture drawn from it is in the map")
  local outside = {}
  for n, e in pairs(map) do
    if type(e) == "table" and (e[1] < 0 or e[2] < 0 or e[1] + e[3] > map.w or e[2] + e[4] > map.h or e[6] > e[3]
        or e[7] > e[4] or e[5] ~= math.max(e[6], e[7])) then
      outside[#outside + 1] = n
    end
  end
  T.eq(table.concat(outside, ","), "", "each picture inside the atlas, within its cell")
  -- (what each drifting field asks the atlas for: a pocket its own picture or none, never a type's)
  local Kt, Art = X._test.kit, X._test.env.typeArt
  local asked, sprite0 = {}, Kt.sprite
  Kt.sprite = function(name) asked[#asked + 1] = name return false end
  local function field(kind, key)
    for i = #asked, 1, -1 do asked[i] = nil end
    pcall(Art.scatter, kind, key, Kt.R(0, 0, 100, 60), 1, Kt.WHITE, 0.3)
    return asked[1] or "-"
  end
  T.eq(field("pocket", "ITEMS"), "pocketItems", "the Items pocket's field: its potions")
  T.eq(field("pocket", "KEY_ITEMS"), "pocketKey", "the Key Items': its keys")
  T.eq(field("pocket", "TM_HM"), "pocketTm", "the Game Boy games' TMs: the TM case's")
  T.eq(field("pocket", "POKE_BALLS"), "ball", "the Poké Balls': the atlas's ball")
  T.eq(field("type", 10), "type10", "a type's field: its symbol")
  T.eq(field("type", 9), "type9", "the ???: its own symbol")
  T.eq(field("type", 42), "type0", "a type it doesn't know: Normal's")
  Kt.sprite = sprite0
  -- (a badge's name, upper-case in any language: the accented letters and æ ø å too, ÷ and kana left alone)
  T.eq(Kt.upper("Électrik"), "ÉLECTRIK", "a badge's name upper-case: French")
  T.eq(Kt.upper("Fée"), "FÉE", "and its é")
  T.eq(Kt.upper("Overnaturlig æøå"), "OVERNATURLIG ÆØÅ", "Norwegian's æ ø å")
  T.eq(Kt.upper("ほのお"), "ほのお", "kana as they are")
  -- (a type's badge keeps its type's colour in every theme: the Dark themes turn a pale fill dark, and Steel's,
  -- Normal's and Ice's are pale -- a kit of its own with a stand-in atlas, the colour of each draw kept)
  -- (in a function of its own: the main one is at Lua's 200 locals)
  ;(function()
  local K2 = dofile("mods/woob_os/src/ui_kit.lua")({ atlas = function() return {}, map end })
  local now, drawn = { 1, 1, 1, 1 }, {}
  local G2 = setmetatable({
    setColor = function(r, g, b, a) now = { r, g, b, a } end,
    draw = function() drawn[#drawn + 1] = now end,
    rectangle = function() drawn[#drawn + 1] = now end,
    printf = function() drawn[#drawn + 1] = now end,
  }, { __index = G })
  local PAGE2 = { height = 160, minWidth = 220, maxWidth = 300, portraitWidth = 180, portraitHeight = 260, portraitAspect = 1.15 }
  local STEEL, ICE, NORMAL, FIRE = { 184, 184, 208 }, { 152, 216, 216 }, { 168, 168, 120 }, { 240, 128, 48 }
  local function badge(theme, c)
    K2.setTheme(theme)
    K2.frame(G2, { width = 960, height = 640, noSafeArea = true }, PAGE2, 0)
    for i = #drawn, 1, -1 do drawn[i] = nil end
    local w = K2.typeBadge("Steel", c, 10, 10, 6)
    local pill, words = drawn[1], drawn[#drawn]
    return w and pill and words and math.abs(pill[1] * 255 - c[1]) < 1 and math.abs(pill[2] * 255 - c[2]) < 1
      and math.abs(pill[3] * 255 - c[3]) < 1 and words[1] == 1 and words[2] == 1 and words[3] == 1
  end
  for _, theme in ipairs({ "light", "dark", "oled", "retroDark", "heartGold", "soulSilver", "white", "black" }) do
    T.check(badge(theme, STEEL) and badge(theme, ICE) and badge(theme, NORMAL) and badge(theme, FIRE),
      theme .. ": Steel's, Ice's, Normal's and Fire's badges in their own colours, their names white")
  end
  K2.setTheme("oled")
  K2.frame(G2, { width = 960, height = 640, noSafeArea = true }, PAGE2, 0)
  T.check(K2.toneFill(STEEL)[1] < 90 and K2.theme() == "oled", "and the theme in force again after a badge (a pale fill dark)")
  end)()
end

-- ------- the PC's way in from the field: through black (the field under it until it's black), then its boot
do
  if D.isOpen() then D.state().ctx.done() end
  Sh.forget()
  D.FADE.IN = 0.16
  openPc({ startMode = "select" })
  local st = D.state()
  T.check(D.isOpen() and st.fadeAt ~= nil and st.ctx.fade == true, "the PC from the field: through black first")
  local rects, lastA = 0, nil
  local wasR, wasC = G.rectangle, G.setColor
  G.setColor = function(r_, g_, b_, a_) lastA = a_ end
  G.rectangle = function(mode, x, y, w, h) rects = rects + 1 end
  clock = clock + 0.08
  D.draw(G, VP)
  G.rectangle, G.setColor = wasR, wasC
  T.check(rects == 1 and #X._test.kit.hits == 0 and st.fadeOutAt == nil, "halfway: only the black over the field, nothing to tap ("
    .. rects .. " rectangle)")
  press("b")
  T.check(D.isOpen() and st.fadeAt ~= nil, "  and no button answers yet")
  clock = clock + 0.1
  D.draw(G, VP)
  T.check(st.fadeOutAt ~= nil and (D.booting() or st.booted), "black: the PC under it, its boot starting from here")
  draw(30)
  T.check(st.fadeAt == nil and st.fadeOutAt == nil and D.isOpen(), "then the black lifts off it")
  -- (back from an app's errand: no fade, no boot)
  local heard, seWas = {}, Sh.se
  Sh.se = function(name, ...) heard[#heard + 1] = name return seWas(name, ...) end
  st.ctx.app = "storage"
  st.ctx.over(function(reopen) reopen() end)
  Sh.se = seWas
  T.check(D.isOpen() and D.state().fadeAt == nil, "back from one of the game's screens: at once")
  T.check(D.state().zoom ~= nil and D.state().zoom.back and D.state().zoom.id == "storage"
    and table.concat(heard, ","):find("ui.appClose", 1, true) ~= nil,
    "  zooming down into the app's icon with a window's closing sound (" .. table.concat(heard, ",") .. ")")
  -- (logged off: to black first, then the black off the field, the game told only then)
  st = D.state()
  draw(40)
  D.input(input({}, {}))
  local told = #results
  press("b")
  T.eq(st.sheet, "logoff", "B asks to log off")
  press("a")
  T.check(D.isOpen() and st.outAt ~= nil and #results == told, "A: on its way out, the game not told yet")
  press("b")
  T.check(D.isOpen() and st.outAt ~= nil, "  nothing answers on the way")
  local rects = 0
  local wasR = G.rectangle
  clock = clock + D.FADE.LEAVE + 0.01
  G.rectangle = function() rects = rects + 1 end
  D.draw(G, VP)
  G.rectangle = wasR
  T.check(D.isOpen() and st.outSee == true and rects == 1, "under black: the field shown under it, only the black drawn (" .. tostring(D.isOpen()) .. ", " .. tostring(st.outSee) .. ", " .. rects .. ")")
  draw(20)
  T.check(not D.isOpen() and #results == told + 1 and last() == 127, "the black off the field: logged off, the game told")
  D.FADE.IN = 0
end

-- ------- Errands: a Pokémon with nowhere to go stays out with the ones after it (AUDIT_TODO S21); a call back asked
-- for one team isn't asked for the one that slides into its place (S7); the picker follows the board's turn (S27)
;(function()
  local Er, Bx = X._test.errands, X._test.bx
  local PkE = require("src.core.game3.pokemon")
  local function spOf(nat) return PkE.speciesFromNational(nat) end
  T.check(Er ~= nil and Bx ~= nil, "(Errands' model)")
  if not (Er and Bx) then return end
  local store0, now0 = Er.store, Er.now
  local eSave = { data = {} }
  function eSave.get(self, k) return self.data[k] end
  function eSave.set(self, k, v) self.data[k] = v end
  local enow = 1800000000
  Er.store, Er.now = eSave, function() return enow end
  local es = newSession()
  es.meta = { playthroughId = "errands-run" }
  es.money = 1000
  local Rt = require("src.core.game3.runtime")
  local gs0 = Rt.getSession
  Rt.getSession = function() return es end
  for _, n in ipairs({ 16, 19, 25, 41, 74, 92 }) do Party.giveMon(es, spOf(n), 10) end
  local function boxed()
    local n = 0
    for b = 1, Bx.BOXES do for i = 1, Bx.SLOTS do if Bx.get(es, Bx.addr("box", i, b)) then n = n + 1 end end end
    return n
  end
  -- (S21: two out, back; the party with one space; the PC refusing the second)
  local post = Er.board(es)[1]
  local a5, a6 = es.party[5], es.party[6]
  local ok, e = Er.send(es, post.key, { Bx.addr("party", 5), Bx.addr("party", 6) })
  T.check(ok and #es.party == 4, "(two out on an errand)")
  Party.giveMon(es, spOf(1), 5)
  e.back = true
  local money0 = es.money
  local send0 = Storage.sendMonToPC
  Storage.sendMonToPC = function() return false end
  local okC, why = Er.collect(es, 1)
  Storage.sendMonToPC = send0
  local out = Er.out()[1]
  T.check(not okC and why == "no_room", "nowhere for the second: not collected (" .. tostring(why) .. ")")
  T.check(#es.party == 6 and (es.party[6] == a5 or es.party[6] == a6) and out and #out.team == 1
    and (out.team[1] == a5 or out.team[1] == a6) and out.team[1] ~= es.party[6],
    "  the first home, the second still out with the errand -- not lost")
  T.check(es.money == money0 and out.reward.exp[1] == 0, "  nothing paid yet, its EXP not given twice")
  local okC2 = Er.collect(es, 1)
  T.check(okC2 and #Er.out() == 0 and boxed() == 1 and es.money > money0, "room again: home to a box, the reward paid once")
  -- (S7: three out, the first back; a call back asked for the second, the first collected: the team that slid into
  -- the second's place isn't called back on the next tap)
  enow = enow + 6 * 3600
  for k, p in ipairs(Er.board(es)) do
    local okS = Er.send(es, p.key, { Bx.addr("party", 7 - k) })
    T.check(okS, "(team " .. k .. " out)")
  end
  T.eq(#Er.out(), 3, "(three teams out)")
  Er.out()[1].back = true
  local W = Apps.byId("errands").window({ session = es, mode = "pc", app = "errands", rows = {} }, X._test.env)
  local third = Er.out()[3]
  W.tap(5100 + 2)
  T.check(W.state.recallKey == Er.out()[2].key, "Call Back on the second: asked, armed for that team")
  W.tap(5000 + 1)
  T.check(#Er.out() == 2 and Er.out()[2] == third, "(the first collected: the third in the second's place)")
  W.tap(5100 + 2)
  T.check(#Er.out() == 2 and Er.out()[2] == third, "  one tap on it: asked first, not called back at once")
  -- (S27: the picker open as the board turns: its stars and grade for the job now shown, worked out once)
  enow = enow + 6 * 3600
  W.state.tab, W.state.job = "jobs", 1
  W.tap(2003)
  T.check(W.state.picking and W.state.pickKey == Er.board(es)[1].key, "the picker, for the job shown")
  local cand0, built = Er.candidates, 0
  Er.candidates = function(...) built = built + 1 return cand0(...) end
  W.input(input({}, {}), {})
  T.eq(built, 0, "  nothing made again while the board stands")
  enow = enow + 6 * 3600
  W.input(input({}, {}), {})
  W.input(input({}, {}), {})
  Er.candidates = cand0
  local job = Er.job(Er.board(es)[1].job)
  local fits = true
  for _, r in ipairs(W.state.rows) do fits = fits and r.fit == Er.fit(job, r.mon) end
  T.check(built == 1 and W.state.pickKey == Er.board(es)[1].key and fits,
    "  the board turned: the rows' stars for the new job, made again once (" .. built .. ")")
  Er.store, Er.now, Rt.getSession = store0, now0, gs0
end)()

-- ------- the Game Boy Mart (src/gb/mart.lua over src/gb/port.lua, stood up here): Gold / Silver / Crystal pay half
-- the whole sale, Red / Blue / Yellow half each one; a sale the Bank took part of counted whole (AUDIT_TODO S26)
;(function()
  local makeMart, makePort = dofile(MOD .. "src/gb/mart.lua"), dofile(MOD .. "src/gb/port.lua")
  local items = { ODD = { price = 101 }, NUGGET = { price = 10000 } }
  local Bag1 = { remove = function(s1, id, qty) s1.inventory[id] = s1.inventory[id] - qty end }
  local banked = 0
  local Bk = { overflow = function(_, n) banked = banked + n return n end }
  local function stood(gen)
    local Gd = { gen = gen }
    function Gd.item(id) return items[id] end
    function Gd.isHm() return false end
    function Gd.itemName(id) return id end
    function Gd.itemDesc() return "" end
    function Gd.data() return {} end
    function Gd.money(s1) return s1.money end
    function Gd.setMoney(s1, n) s1.money = n end
    function Gd.addMoney(s1, n)
      local took = math.min(n, 999999 - s1.money)
      s1.money = s1.money + took
      return took
    end
    local H = { gen = gen, engine = function(name) if name == "src.inventory.Bag" then return Bag1 end end }
    local Pt = makePort(H, Gd, { bank = function() return Bk end })
    return makeMart(H, Gd, { pay = Pt.pay })
  end
  local M2, M1 = stood(2), stood(1)
  local g = { money = 0, inventory = { ODD = 3, NUGGET = 1 } }
  local okS, got = M2.sell(g, "ODD", 3)
  T.check(okS and got == 151 and g.money == 151, "three at ₽101 sold on Gold / Silver / Crystal: ₽151, as the game ("
    .. tostring(got) .. ")")
  local r = { money = 0, inventory = { ODD = 3 } }
  local okR, gotR = M1.sell(r, "ODD", 3)
  T.check(okR and gotR == 150 and r.money == 150, "  on Red / Blue / Yellow: ₽150, half of each (" .. tostring(gotR) .. ")")
  T.check(M2.sellTotal ~= nil and M2.sellTotal("ODD", 3) == 151 and M1.sellTotal("ODD", 3) == 150,
    "  the window's total the same sums")
  g.money = 999999 - 100
  local okN, gotN = M2.sell(g, "NUGGET", 1)
  T.check(okN and g.money == 999999 and banked == 4900 and gotN == 5000,
    "a full wallet: ₽100 to it, ₽4,900 to the Bank, the sale counted whole (" .. tostring(gotN) .. ")")
end)()

run.release()
T.finish("woob_os desktop (" .. GAME .. ")")
