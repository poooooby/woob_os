-- Black / White's modern menus (src/gen5/party.lua, bag.lua, offscreen.lua, menus.lua) over the real cart: the shared
-- window with no pictures, played by its buttons, the engine's own scripts running behind it.
--   luajit mods/woob_os/tests/gen5_menus_test.lua [black|white]  (from the gen1recomp root)
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen5_menus_test: skipped (Black isn't imported)") return end
f0:close()
local cart = Cart.new(function(path)
  local f = io.open(GAME .. "/" .. Cart.fileFor(path), "rb")
  if not f then return nil end
  local d = f:read("*a")
  f:close()
  return d
end, GAME)
-- (pictures nobody looks at)
local pic = setmetatable({}, { __index = function(_, k)
  if k == "getDimensions" then return function() return 8, 8 end end
  if k == "getWidth" or k == "getHeight" then return function() return 8 end end
  return function() end
end })
local quiet = function() return pic end
love.graphics = love.graphics or setmetatable({}, { __index = function() return quiet end })
love.image = love.image or { newImageData = quiet }
love.math = love.math or { newTransform = quiet, random = math.random }
love.keyboard = love.keyboard or { isDown = function() return false end }
love.mouse = love.mouse or { isDown = function() return false end, getPosition = function() return 0, 0 end }

local n, bad = 0, 0
local function check(what, ok, more)
  n = n + 1
  if not ok then bad = bad + 1 print("FAIL " .. what .. (more ~= nil and "  (" .. tostring(more) .. ")" or "")) end
end
math.randomseed(7)
local function load(path) return assert(loadfile(ROOT .. path))() end

local Profile = require("src.core.game5.Profile")
local clock = 100
local stack = { states = {} }
function stack:push(s) self.states[#self.states + 1] = s end
function stack:pop() return table.remove(self.states) end
-- (the engine's game, as far as its scripts use it: its event a coroutine, each pause answered here)
local Game = {}
Game.__index = Game
local spoken, asked, opened = {}, nil, 0
function Game:resume(...)
  local ok, err = coroutine.resume(self.script, ...)
  if not ok then error(debug.traceback(self.script, err), 0) end
  if coroutine.status(self.script) == "dead" then
    self.script = nil
    self:scene("field")
    local after = self.afterEvent
    self.afterEvent = nil
    if after then after() end
  end
end
function Game:event(fn, ...)
  assert(not self.script, "Overlapping")
  local args = { ... }
  self.script = coroutine.create(function() fn(self, unpack(args)) end)
  self:resume()
end
function Game:scene(name) self.background, self.mode, self.since = name, name, self.time end
function Game:say(text) spoken[#spoken + 1] = text self.mode = "dialogue" coroutine.yield() end
function Game:ask(text) spoken[#spoken + 1] = text self.mode = "confirm" return coroutine.yield() end
function Game:printAll() end
function Game:notice() end
function Game:music() end
function Game:closeMenu() self.mode = "field" end
function Game:quickSaveAllowed() return self.mode == "field" and not self.script end
function Game:menuAction() self:event(function() opened = opened + 1 end) end
local game = setmetatable({ cart = cart, version = GAME, time = 0, season = 1, host = {}, input = {}, stack = stack,
  text = require("src.core.game5.Text").new(cart), field = require("src.core.game5.Field").new(cart),
  battle = require("src.core.game5.Battle").new(cart),
  audio = setmetatable({}, { __index = function() return function() end end }) }, Game)
game.battle.data.game = game
local begun = 0
game.menu = { begin = function() begun = begun + 1 end }
game.background, game.mode = "field", "field"
local p = Profile.new(GAME)
game.player, p.name, p.stage, p.starter = p, "Hilbert", 6, 495
p.map, p.x, p.y, p.dir = "zone:1", 5, 12, "up"
require("src.core.game5.Services").care(p)
local H = load("src/gen5/host.lua")({ game = game }, { base = load("src/ds/host.lua"), require = require, log = { warn = function(_, ...) print("warn", string.format(...)) end } })
local T = load("src/i18n.lua")({ read = function(path) local f = io.open(ROOT .. path, "rb") if not f then return nil end
  local d = f:read("*a") f:close() return d end, list = function() return { "en.lua" } end, log = function() end })
T.set("en")
local function over(name) return load("src/gen5/" .. name .. ".lua")(load("src/gen4/" .. name .. ".lua")) end
local Gd = over("data")(H)
local heard = {}
local env = { T = T, now = function() return clock end, se = function(name) heard[#heard + 1] = name end,
              K = { stepQty = function(q, d, m) return math.max(1, math.min(m, q + d)) end } }
env.bx = over("boxes")(H, Gd, nil, {})
env.inv = over("items")(H, Gd)
env.itemName = Gd.itemName
env.forgetMon = env.bx.forget
env.summaryCtl = load("src/apps/summary_ctl.lua")
local warned = {}
local function warn(fmt, ...) warned[#warned + 1] = string.format(fmt, ...) print("warn", warned[#warned]) end
env.log = warn
-- the shell's part: one window, open until it says it's done
local win, closeWin
local Sh = { MAP_ID = "woob_map" }
local geared, onGear = nil, false
function Sh.openFull(_, s, onClose, _, o)
  if win then return false end
  geared = o.gear
  local ctx = { session = s, menu = o.menu }
  closeWin = function()
    if not win then return end
    local w = win
    win = nil
    w.close()
    H.pop(Sh.MAP_ID)
    onClose()
  end
  ctx.done = closeWin
  win = load("src/apps/menus.lua")(ctx, env, nil, nil, nil)
  H.push(Sh.MAP_ID, {}, true)
  return true
end
local on = { party = true, bag = true, summary = true }
local Mn
local Os = load("src/gen5/offscreen.lua")(H, Gd, { log = warn, bx = env.bx, outside = function(...) return Mn.outside(...) end })
env.party = over("party")(H, Gd, { T = T, os = Os, bx = env.bx, log = warn })
env.bagRules = load("src/gen5/bag.lua")(H, Gd, { T = T, os = Os, inv = env.inv, party = env.party, log = warn })
env.partyCtl, env.bagCtl = load("src/apps/party.lua"), load("src/apps/bag.lua")
Mn = load("src/gen5/menus.lua")(H, Gd, { Sh = Sh, os = Os, party = env.party, T = T, log = warn, now = env.now, on = function(k, b) return on[k] and not b end })
Mn.install()

local I = require("src.core.game5.Inventory")
-- a frame, a button
local LIMIT = os.clock() + 60
local function frame(k)
  if os.clock() > LIMIT then print(debug.traceback("gen5_menus_test: over a minute")) os.exit(1) end
  for _ = 1, k or 1 do
    clock = clock + 1 / 60
    game.time = game.time + 1 / 60
    Mn.tick()
    -- (a screen of the game's: its pauses pass, its words are read, its questions answered yes)
    if game.script and (not win or H.covered(Sh.MAP_ID)) then game:resume(asked) end
    if win and not H.covered(Sh.MAP_ID) then
      if win.state.page == "party" or win.state.page == "bag" then
        local st = win.state
        if st.page == "party" and st.party.anim then clock = clock + 2 end
      end
      win.input({ wasPressed = function() return false end, isDown = function() return false end }, {})
      -- (its ticks are the draw's)
      local ok, err = pcall(win.draw, { 0, 0, 200, 100 }, clock, false)
      if not ok then error(err, 0) end
    end
  end
end
local function press(k)
  win.input({ wasPressed = function(_, x) return x == k end, isDown = function() return false end },
            { up = k == "up", down = k == "down", left = k == "left", right = k == "right" })
  if win then frame(2) end
end
local function state() return win and (win.state.page == "party" and win.state.party or win.state.bag) end
-- the words up now, once they come ; every page read, A on each
local function wait(what)
  for _ = 1, 600 do
    if not win or what() then return true end
    frame()
  end
  return false
end
local function said(kind)
  wait(function() local s = state() return s and s.prompt end)
  local pr = state() and state().prompt
  if kind and pr and pr.kind ~= kind then return nil, pr.kind end
  return pr and table.concat(pr.pages, " ")
end
local function row(act)
  local m = state().menu
  for i, r in ipairs(m and m.rows or {}) do if r.act == act then return i end end
end
local function choose(act)
  local i = row(act)
  if not i then return false end
  while state().menu.sel ~= i do press("down") end
  press("a")
  return true
end
local BC
-- (every page read until the Bag is back)
local function through()
  for _ = 1, 40 do
    if not win or win.state.page == "bag" and not win.state.bag.prompt then return true end
    if state() and state().prompt then press("a") else frame(5) end
  end
  return false
end
local function toItem(id)
  BC = BC or env.bagCtl(env, T, {}, { promptInput = function() end })
  local pocket = env.inv.POCKET[Gd.item(Gd.key(id)).pocket]
  for _ = 1, 9 do
    if win.state.bag.currentPocket() == pocket then break end
    press("r")
  end
  local st = win.state.bag
  for i, r in ipairs(BC.rowsOf(st)) do if r.id == "I" .. id then while st.cur ~= i do press(st.cur < i and "down" or "up") end return true end end
  return false
end

local function has(id, qty)
  local have = I.count(p, id)
  if have > 0 then I.remove(p, id, have) end
  if qty > 0 then I.add(p, id, qty) end
end
local function valid(why)
  local fine, reason = Profile.valid(p, game.field, game.battle)
  check("the engine takes the save after " .. why, fine, reason)
end

-- ------- a party to play with
local Pt = over("port")(H, Gd, { })
local a, b = Pt.make(495, 20, {}), Pt.make(25, 12, {})
Pt.give(p, a) Pt.give(p, b)
check("two in the party", #p.party == 2 and p.party[1] == a)
for _, m in ipairs(p.party) do m.item, m.hp = nil, m.maxHp end

-- ------- the field menu's rows
game.mode = "menu"
on.party = false game:menuAction(1) check("off: the game's own", opened == 1 and not win) on.party = true
game.mode = "menu" game:menuAction(1)
check("the field menu's party is ours, its event waiting", win and win.state.page == "party" and game.script ~= nil and opened == 1)
frame(3)
local P = win.state.party
check("its cards", P.n == 2 and P.cards[1].name == "Snivy" and P.cards[2].t1 == 13, P.cards[1] and P.cards[1].name)
check("a level, HP, a nature and an ability", P.cards[1].level == 20 and P.cards[1].maxHp == a.maxHp and P.cards[1].nature and P.cards[1].ability, P.cards[1].ability)
check("the way to the next level", P.cards[1].expNext and P.cards[1].expNext > 0, P.cards[1].expNext)
a.status = 5 b.status = 1 env.partyCtl(env, T, {}, {}).refresh(P)
check("poisoned, paralysed", P.cards[1].statusId == 1 and P.cards[2].statusId == 2, P.cards[1].statusId) a.status, b.status = nil, nil
press("a") check("its menu", row("SUMMARY") and row("SWITCH") and row("ITEM") and row("CANCEL"))
choose("SUMMARY") check("the summary", P.view == "summary" and P.sum.list[P.sum.i] == a) press("b")
press("a") choose("SWITCH") press("right") press("a")
check("two places traded", p.party[1] == b and p.party[2] == a) frame(80)
p.party[1], p.party[2] = a, b press("b")
check("B: away, the field menu back", win == nil and game.script == nil and game.mode == "menu" and begun == 1 and #stack.states == 0)

-- ------- the field moves
local function open(kind) game.mode = "menu" game:menuAction(kind == "party" and 1 or 2) frame(2) return win ~= nil end
local before = a.moves
a.moves = { { id = 57, pp = 15 }, { id = 208, pp = 10 }, { id = 33, pp = 35 } }
open("party") press("a")
check("Surf and Milk Drink on its menu", state().menu.rows[1].text == Gd.moveName(57) and state().menu.rows[2].text == Gd.moveName(208), state().menu.rows[1].text)
press("a") check("no water: the game's words", said("msg") ~= nil and win ~= nil, said()) press("a")
b.hp = 1
press("a") press("down") press("a")
check("Milk Drink: for whom", state().view == "softboiled", state().view) press("right") press("a")
local fifth = math.floor(a.maxHp / 5)
local give = math.min(fifth, b.maxHp - 1)
check("a fifth poured", said("msg") ~= nil and a.hp == a.maxHp - give and b.hp == 1 + give, a.hp .. " " .. b.hp)
for _ = 1, 8 do if state().prompt then press("a") end frame(20) end
if state().view == "softboiled" then press("b") end
press("b") check("closed", win == nil)
a.moves, a.hp, b.hp = before, a.maxHp, b.maxHp
-- one that goes off
local M = require("src.core.game5.field.Moves")
local use, went = M.use, nil
a.moves = { { id = 19, pp = 15 }, { id = 33, pp = 35 } }
local zone = game.field.zone
game.field.zone = function(self, m) local z = zone(self, m) return z and setmetatable({ fly = true }, { __index = z }) or z end
M.use = function(g, id) went = { g, id } end
open("party") press("a") press("a") frame(3)
check("used: closed first, then the field's", went and went[1] == game and went[2] == 19 and win == nil and game.mode == "field")
M.use, game.field.zone, a.moves = use, nil, before

-- ------- the Bag
has(17, 3) has(50, 2) has(4, 5) has(328, 1) has(137, 1) has(44, 1) has(38, 2) has(450, 1) has(45, 2) has(149, 4) has(82, 1) has(355, 1)
open("bag")
check("the Bag is ours", win and win.state.page == "bag" and #win.state.bag.pockets == 5, win and #win.state.bag.pockets)
check("a Potion's menu", toItem(17)) press("a") check("USE, GIVE, TOSS", row("USE") and row("GIVE") and row("TOSS") and not row("SET"))
b.hp = 2
choose("USE") check("for whom", win.state.page == "party" and state().base == "use") press("right") press("a")
check("the bar fills, then the game's words", (said("msg") or ""):find("Pikachu") ~= nil and b.hp == 22 and I.count(p, 17) == 2, said())
press("a") frame(30) check("back in the Bag", win.state.page == "bag")
b.hp = b.maxHp press("a") choose("USE") press("right") press("a")
check("no effect said", (said("msg") or ""):find("effect") ~= nil and I.count(p, 17) == 2, said()) press("a") frame(20)
if win.state.page == "party" then press("b") end
-- PP: which move
b.moves = { { id = 84, pp = 3 }, { id = 45, pp = 40 } }
toItem(38) press("a") choose("USE") press("right") press("a")
wait(function() return state().prompt end)
check("which move", state().prompt and state().prompt.kind == "pick" and state().prompt.names[1] == Gd.moveName(84), state().prompt and state().prompt.kind) press("a")
check("PP back", said("msg") ~= nil and b.moves[1].pp == 13, b.moves[1].pp) press("a") frame(30)
if win.state.page == "party" then press("b") end
-- a Rare Candy: the level's numbers, what it learns
local lv = b.level
b.moves = { { id = 84, pp = 30 } }
toItem(50) press("a") choose("USE") press("right") press("a")
check("a level", (said("msg") or ""):find(tostring(lv + 1)) ~= nil and b.level == lv + 1, said()) press("a")
wait(function() return state().prompt end)
check("its numbers", state().prompt and state().prompt.kind == "stats" and state().prompt.new.maxHp > 0, state().prompt and state().prompt.kind) press("a") press("a")
through()
check("then the Bag", win.state.page == "bag" and not state().prompt)
-- a stone: the game's own evolution over ours
toItem(82)
local E = require("src.core.game5.Evolution")
b.item = nil
-- (its scene is pictures only: the change itself is the game's)
local R = require("src.core.game5.Progression")
local w = rawget(E, "__woobOs")
check("the evolution is watched for", w ~= nil)
local covered = nil
w.run = function(g, mon, found) covered = g == game and H.covered(Sh.MAP_ID) coroutine.yield() R.transform(g.battle.data, p, mon, found) return true end
has(83, 1) BC.refresh(win.state.bag)
toItem(83) press("a") choose("USE")
check("a Thunderstone: who it's for", state().cards and state().cards[2].tag == T("party.able") and state().cards[1].tag == T("party.notAble"), state().cards and state().cards[2].tag)
press("right") press("a")
for _ = 1, 80 do frame(2) if state() and state().prompt then press("a") end if win and win.state.page == "bag" and not H.covered(Sh.MAP_ID) and b.id == 26 then break end end
check("Raichu, on the game's own screen, ours back after", covered == true and b.id == 26 and win ~= nil and #stack.states == 1 and I.count(p, 83) == 0, b.id)
through()
-- a machine: four moves already, one forgotten
a.moves = { { id = 33, pp = 35 }, { id = 43, pp = 30 }, { id = 22, pp = 10 }, { id = 35, pp = 20 } }
local tm
for n = 328, 419 do if I.learns(cart, a.id, n) then tm = n break end end
has(tm, 1) BC.refresh(win.state.bag)
toItem(tm) press("a") choose("USE") frame(2)
for _ = 1, 6 do if win.state.page == "party" then break end if state().prompt then press("a") end frame(5) end
check("able", state().cards and state().cards[1].tag == T("party.able"), state().cards and state().cards[1].tag) press("a")
for _ = 1, 12 do
  if state().view == "summary" then break end
  wait(function() return state().prompt or state().view == "summary" end)
  if state().prompt then press("a") end
end
local move = Gd.item("I" .. tm).move
check("the page to forget one", state().view == "summary" and state().sum.learn and state().sum.learn.id == move) press("down") press("a")
for _ = 1, 14 do
  if win.state.page == "bag" and not state().prompt then break end
  wait(function() return state().prompt or win.state.page == "bag" end) if state().prompt then press("a") end frame(5)
end
check("learned in its place", a.moves[2].id == move, a.moves[2].id)
check("and back", win.state.page == "bag")
-- Sacred Ash: nobody asked
a.hp, b.hp = 0, 0
toItem(44) press("a") choose("USE") through()
check("Sacred Ash wakes them all", a.hp == a.maxHp and b.hp == b.maxHp and I.count(p, 44) == 0 and win.state.page == "bag", a.hp .. " " .. b.hp)
valid("items used")
-- GIVE, SWAP, TOSS
toItem(17) press("a") choose("GIVE") check("to whom", win.state.page == "party" and state().base == "give") press("a")
check("held", (said("msg") or ""):find("Potion") ~= nil and a.item == 17 and I.count(p, 17) == 1, said()) press("a") frame(20)
toItem(149) press("a") choose("GIVE") press("a") said() while state().prompt and state().prompt.kind == "msg" do press("a") end
wait(function() return state().prompt end)
check("holding one already: swapped if you say so", state().prompt and state().prompt.kind == "yesno") press("a") said() press("a") frame(20)
check("swapped", a.item == 149 and I.count(p, 17) == 2 and I.count(p, 149) == 3, a.item)
toItem(45) press("a") choose("TOSS") press("up") press("a")
check("thrown away?", state().prompt and state().prompt.kind == "yesno" and said():find("2") ~= nil, said()) press("a") said() press("a")
check("gone", I.count(p, 45) == 0)
-- a key item's Ready button; moving one; sorting
toItem(450) press("a") check("a key item: no GIVE, no TOSS", not row("GIVE") and not row("TOSS"))
check("REGISTER", row("SET") ~= nil) choose("SET") check("on the Ready list", #(p.ready or {}) == 1)
toItem(17) press("select") local first = BC.rowsOf(win.state.bag)[1].id press("down") press("a")
check("moved in its pocket", BC.rowsOf(win.state.bag)[1].id ~= first or win.state.bag.cur == 1 or #BC.rowsOf(win.state.bag) == 1)
valid("the Bag's order")
-- away to the field
local Apps = require("src.core.game5.Apps")
local useItem, rode = Apps.useItem, nil
Apps.useItem = function(g, id) rode = { g, id } end
toItem(450) press("a") choose("USE") frame(3)
check("the Bicycle closes everything", rode and rode[1] == game and rode[2] == 450 and win == nil and game.mode == "field" and #stack.states == 0)
Apps.useItem = useItem
valid("it all")

-- ------- the party's own ITEM
open("party") press("a") choose("ITEM") choose("TAKE")
check("taken", said("msg") ~= nil and a.item == nil and I.count(p, 149) == 4, said()) press("a") frame(10)
press("a") choose("ITEM") choose("GIVE") frame(2) check("the Bag over it", win.state.page == "bag" and #win.state.bag.pockets == 3, #win.state.bag.pockets)
toItem(17) press("a") frame(2) check("given", (said("msg") or ""):find("Potion") ~= nil and a.item == 17, said()) press("a") frame(10)
check("back on the party", win.state.page == "party" and state().view == "pick") press("b")

-- ------- the game's own askers, in a script
game.mode = "field"
local got = "none"
local Member, Entry, Summary = require("src.core.game5.menu.Member"), require("src.core.game5.menu.Entry"), require("src.core.game5.menu.Summary")
local Collectors, Shop = require("src.core.game5.script.Collectors"), require("src.core.game5.Bag")
local function ask(fn) got = "none" game:event(function(g) got = fn(g) end) frame(2) return win ~= nil end
check("a script's Choose a Pokemon is ours", ask(function(g) return Member.pick(g, { prompt = 9 }) end) and state().base == "choose")
press("right") press("a") check("its answer", got == 2 and win == nil and game.script == nil, got)
ask(function(g) return Member.pick(g, {}) end) press("b") check("or nobody", got == nil and win == nil)
ask(function(g) return Member.pick(g, { banned = function(m) return m == a end, note = function(m) return m == b and 137 or 138 end }) end)
check("a tutor's note on each", state().cards[2].tag == T("party.able") and state().cards[1].tag == T("party.notAble"), state().cards[1].tag)
press("a") check("not that one", win ~= nil and said("msg") ~= nil) press("a") press("b")
a.item, b.item = nil, nil
check("a team", ask(function(g) return Entry.pick(g, 2, function() return false end) end) and state().base == "choose_multi")
press("a") choose("ENTER") press("start") press("a") check("one is too few: the game's words", said("msg") ~= nil and win ~= nil, said()) press("a") frame(2)
if state().confirmFocus then press("up") end
press("right") press("a") choose("ENTER") press("a") check("the two, in order", type(got) == "table" and got[1] == 1 and got[2] == 2 and win == nil, tostring(got))
check("an item for a script", ask(function(g) return Collectors.pick(g) end) and win.state.bag.c.location == "choose")
toItem(17) press("a") check("its number", got == 17 and win == nil, got)
check("the Move Deleter's page", ask(function(g) return Summary.pick(g, a, 0) end) and win.state.sum.choose == "sum.pick.delete") press("down") press("a") check("the second", got == 2 and win == nil, got)
ask(function(g) return Summary.pick(g, a, 85) end) check("a move to learn", win and win.state.sum.learn.id == 85) press("b") check("none forgotten", got == nil and win == nil)
env.mart = load("src/gen4/mart.lua")(H, Gd, env.inv, { save = nil, pay = function(s, k) return Gd.addMoney(s, k) end })
env.bagRules = load("src/gen5/bag.lua")(H, Gd, { T = T, os = Os, inv = env.inv, party = env.party, mart = env.mart, log = warn })
BC = nil
has(17, 3) p.money = 1000
check("selling is our Bag", ask(function(g) Shop.sell(g) return "sold" end) and win.state.bag.c.location == "shop")
toItem(17) press("a") press("up") press("a") check("the price asked", state().prompt and state().prompt.kind == "yesno" and said():find("300") ~= nil, said()) press("a")
check("sold: half price each", I.count(p, 17) == 1 and p.money == 1300, p.money) said() press("a")
press("b") check("and the clerk goes on", got == "sold" and win == nil)
on.summary = false
local orig = 0
local ws = rawget(Summary, "__woobOs_pick")
local so = ws.orig ws.orig = function() orig = orig + 1 end
ask(function(g) return Summary.pick(g, a, 85) end) check("off: the game's page", orig == 1 and win == nil) ws.orig, on.summary = so, true
valid("everything")

-- ------- a battle's own (src/gen5/battle.lua): the real one, its coroutine and all
do
  local fb = game.battle
  fb.game = game
  local Bt = over and load("src/gen5/battle.lua")(H, Gd, { T = T, inv = env.inv, log = warn })
  env.party = over("party")(H, Gd, { T = T, os = Os, bx = env.bx, battle = Bt, log = warn })
  env.bagRules = load("src/gen5/bag.lua")(H, Gd, { T = T, os = Os, inv = env.inv, party = env.party, mart = env.mart, battle = Bt, log = warn })
  local onB = { party = true, bag = true, summary = true }
  Mn = load("src/gen5/menus.lua")(H, Gd, { Sh = Sh, os = Os, party = env.party, battle = Bt, T = T, log = warn, now = env.now, on = function(k) return onB[k] end, gear = function() return onGear end })
  local said5 = {}
  -- on to the next choice, every message read (a question answered as told)
  local function to(answer)
    for _ = 1, 4000 do
      if fb.mode == "done" or not fb.script then return "done" end
      if fb.mode == "message" then
        if fb.message and fb.message ~= said5[#said5] then said5[#said5 + 1] = fb.message end
        if fb.duration == 0 or not fb.effect then fb:advance() else fb:update(10) end
      elseif fb.mode == "ask" and answer then fb:advance(answer)
      else return fb.mode end
    end
    return "stuck"
  end
  local function heard5(w) for _, l in ipairs(said5) do if l:gsub("%s+", " "):find(w, 1, true) then return true end end return false end
  local function begin(kind, o)
    game.mode, game.background = "battle", "battle"
    said5 = {}
    -- (what other battles left on them)
    for _, m in ipairs(p.party) do m.hp, m.status = m.maxHp, nil for _, mv in ipairs(m.moves) do mv.pp = fb.data:pp(mv) end end
    o = o or {}
    o.lead = o.lead or nil
    p.nationalDex = true fb:begin(p, kind, o)
    return to()
  end
  local function at(i) state().cur = i end
  local function wild(id, level) return { species = id, level = level } end
  p.party = {}
  for _, one in ipairs({ { 497, 60 }, { 25, 40 }, { 448, 55 }, { 635, 60 } }) do Pt.give(p, Pt.make(one[1], one[2], {})) end
  local A, B2, C3, D4 = unpack(p.party)
  A.moves = { { id = 33, pp = 35 }, { id = 22, pp = 25 } } C3.moves = { { id = 396, pp = 20 }, { id = 370, pp = 5 } }
  B2.moves = { { id = 84, pp = 30 } } D4.moves = { { id = 242, pp = 15 } }
  for _, m in ipairs(p.party) do m.item = nil m.ability = nil end
  p.box = p.box or 1
  has(4, 6) has(3, 2) has(17, 5) has(18, 2) has(38, 2) has(57, 3) has(63, 1) has(28, 2)

  check("a wild one: its commands", begin("wild", wild(504, 5)) == "commands", fb.mode)
  check("nothing of ours yet", Bt.panel() == nil and not Mn.covers(fb))
  -- the Bag: a Potion on one hurt
  B2.hp = 5
  fb:advance(2)
  check("the Bag asked for: ours is about to be", fb.mode == "bag" and Mn.covers(fb)) frame(2)
  check("our Bag, its three pockets", win and win.state.page == "bag" and #win.state.bag.pockets == 3 and win.state.bag.c.battle == true, win and #win.state.bag.pockets)
  BC = env.bagCtl(env, T, {}, { promptInput = function() end })
  local function pocketTo(id, pocket)
    for _ = 1, 4 do if win.state.bag.currentPocket() == pocket then break end press("r") end
    local st = win.state.bag
    for i, r in ipairs(BC.rowsOf(st)) do if r.id == "I" .. id then for _ = 1, 40 do if st.cur == i then return true end press(st.cur < i and "down" or "up") end end end
    return false
  end
  check("Potions in medicine once, counted", pocketTo(17, "MEDICINE") and BC.rowsOf(win.state.bag)[win.state.bag.cur].qty == 5)
  press("a") choose("USE") frame(2)
  check("for whom: the one out first, marked", win.state.page == "party" and state().cards[1].active == true and not state().cards[2].active)
  press("a") check("a healthy one: the game's words, nothing answered", said("msg") ~= nil and fb.mode == "bag", said()) press("a") frame(20)
  if win.state.page ~= "party" then press("a") choose("USE") frame(2) end
  press("right") press("a") frame(30)
  check("used: closed, the battle goes on with it", win == nil and fb.mode == "message", fb.mode) to()
  check("healed by the game, one gone, the turn taken", I.count(p, 17) == 4 and B2.hp > 5 and fb.turn == 2 and fb.mode == "commands", B2.hp .. " " .. fb.turn .. " " .. tostring(fb.mode))
  -- PP: which move
  A.moves[2].pp = 1 fb:advance(2) frame(2) pocketTo(38, "MEDICINE") press("a") choose("USE") frame(2) press("a")
  wait(function() return state().prompt end)
  check("an Ether: which move", state().prompt and state().prompt.kind == "pick" and state().prompt.names[2] == Gd.moveName(22), state().prompt and state().prompt.kind)
  press("down") press("a") frame(30) check("three answers in one", win == nil) to()
  check("its PP back", A.moves[2].pp == 11 and I.count(p, 38) == 1, A.moves[2].pp)
  -- an X item on the one out ; not on another
  fb:advance(2) frame(2) check("X Attack among the battle's", pocketTo(57, "BATTLE_ITEMS")) press("a") choose("USE") frame(2) press("right") press("a")
  check("not on one waiting", said("msg") ~= nil and fb.mode == "bag") press("a") frame(20)
  if win.state.page ~= "party" then press("a") choose("USE") frame(2) end
  if state().cur ~= 1 then press("left") end press("a") frame(30) to()
  check("Attack up", I.count(p, 57) == 2 and (fb.stages[A][2] or 0) > 0, fb.stages[A][2])
  -- B: back to the commands, no turn taken
  local turn = fb.turn fb:advance(2) frame(2) press("b") frame(2) check("B: back to the commands", win == nil and fb.mode == "commands" and fb.turn == turn, fb.mode)
  frame(5) check("and no window comes back", win == nil)
  -- a Ball: its chance, thrown
  fb:advance(2) frame(2) pocketTo(3, "POKE_BALLS") local c1 = Bt.chance("I3") pocketTo(4, "POKE_BALLS") local c2 = Bt.chance("I4")
  check("each Ball's chance", c1 and c2 and c2 > 0 and c2 <= c1 and c1 <= 100, tostring(c1) .. " " .. tostring(c2))
  local balls = I.count(p, 4) press("a") choose("USE") frame(5) check("thrown", win == nil and fb.ballId == 4 and fb.lastItem == 4, fb.ballId) to(2)
  check("one gone", I.count(p, 4) == balls - 1, I.count(p, 4))

  -- switching
  check("a second one", begin("wild", wild(504, 5)) == "commands")
  fb:advance(3) frame(2)
  check("not on the Kanto Gear's screen, the option off", geared == false)
  check("our party over the battle", win and win.state.page == "party" and state().c.mode == "battle_switch" and state().cards[1].active, win and win.state.page)
  check("how they fare: Lucario on a Normal one", state().cards[3].atkK == 2 and state().cards[3].defK == 0.5, tostring(state().cards[3].atkK) .. " " .. tostring(state().cards[3].defK))
  at(1) press("a") if row("SHIFT") then choose("SHIFT") end check("the one out: refused in the game's words", said("msg") ~= nil and win ~= nil and fb.mode == "party", said()) press("a") frame(10)
  if state().view == "menu" then press("b") end
  at(2) press("a") choose("SHIFT") frame(5) check("sent out", win == nil and fb.mode == "message", fb.mode) to()
  check("Pikachu in", fb.hero == B2 and fb.mode == "commands")
  fb:advance(3) frame(2) check("it leads the list now", state().cards[1].name == "Pikachu" and state().cards[1].active) press("b") frame(2)
  check("B: nobody", win == nil and fb.mode == "commands" and fb.hero == B2)
  -- one faints: another must come
  B2.hp = 1 fb.foe.moves = { { id = 33, pp = 35 } } fb.foe.level = 60 fb.foe.atk = 200
  for _ = 1, 10 do if B2.hp == 0 then break end B2.hp = 1 fb:advance(1) to() if fb.mode == "moves" then B2.moves[1] = { id = 45, pp = 40 } fb:advance(1) end if to(1) == "party" then break end end
  check("fainted: who's next", fb.mode == "party" and fb.mustPick == true, fb.mode) frame(2)
  check("ours, for good", win and state().c.mode == "battle_faint") press("b") frame(5) check("B does nothing: one must come", win ~= nil and fb.mode == "party")
  for _ = 1, 6 do if state().c.party[state().cur].hp > 0 then break end press("right") end
  press("a") if row("SEND OUT") then choose("SEND OUT") end frame(5) to() check("another in", fb.hero ~= B2 and fb.hero.hp > 0 and fb.mode == "commands", fb.mode)
  B2.moves = { { id = 84, pp = 30 } }

  -- a move learned with four known
  check("a third", begin("wild", wild(504, 5)) == "commands")
  A.moves = { { id = 33, pp = 35 }, { id = 43, pp = 30 }, { id = 22, pp = 25 }, { id = 35, pp = 20 } }
  local picked = "none"
  fb.script = coroutine.create(function() fb.learning, fb.candidate = A, { id = 202, pp = 10 } picked = fb:choose("learn", 5) fb.learning, fb.candidate = nil, nil fb:choose("commands", 4) end)
  fb:advance() check("a move to forget", fb.mode == "learn") frame(2)
  check("our page", win and win.state.sum and win.state.sum.learn.id == 202) press("down") press("a") frame(3) check("the second", picked == 2 and win == nil and fb.mode == "commands", picked)
  fb.script = coroutine.create(function() fb.learning, fb.candidate = A, { id = 202, pp = 10 } picked = fb:choose("learn", 5) fb.learning, fb.candidate = nil, nil fb:choose("commands", 4) end)
  fb:advance() frame(2) press("b") frame(3) check("none forgotten", picked == nil and win == nil, picked)

  -- two against two, three against three, and beside a partner
  local function some(n) local t = { name = "Tester", class = 1, id = 1, party = {}, quotes = {}, items = {}, prize = 1, ai = 0, format = 0 } for i = 1, n do t.party[i] = fb:mon(504, 3) end return t end
  check("a triple battle", begin("trainer", { facilityTrainer = some(3), format = 2 }) == "commands", fb.mode)
  check("three of ours out", #fb.allies == 3)
  fb:advance(3) frame(2) check("three marked", state() and state().cards[1].active and state().cards[2].active and state().cards[3].active and not state().cards[4].active)
  check("against all three", state().cards[4].atkK ~= nil)
  at(4)
  press("a") choose("SHIFT") frame(5) check("the fourth promised", win == nil and fb.reserved and fb.reserved[D4] == true, fb.mode) to()
  check("the second's turn to choose", fb.mode == "commands" and fb.hero == fb.allies[2]) fb:advance(3) frame(2)
  at(4)
  press("a") if row("SHIFT") then choose("SHIFT") end check("promised already: the game's words", said("msg") ~= nil and fb.mode == "party", said()) press("a") for _ = 1, 3 do if win then press("b") frame(3) end end
  local mate = some(2) mate.party[1] = fb:mon(551, 30) mate.name, mate.class = "Cheren", 1
  p.party[4] = nil
  check("beside a partner", begin("trainer", { facilityTrainer = some(4), allyTrainer = mate, format = 1 }) == "commands", fb.mode)
  fb:advance(3) frame(2)
  check("theirs between ours", state() and state().cards[2].name == Gd.speciesName(551) and state().cards[2].active and state().cards[1].active and not state().cards[3].active, state() and state().cards[2].name)
  check("named", env.party.ally(state().c, 2) == "Cheren" and env.party.ally(state().c, 1) == nil, env.party.ally(state().c, 2))
  at(2) press("a") if row("SHIFT") then choose("SHIFT") end
  check("theirs can't be sent", said("msg") ~= nil and fb.mode == "party", said()) press("a") frame(5) for _ = 1, 3 do if win then press("b") frame(3) end end
  check("closed", win == nil and fb.mode == "commands", fb.mode)
  p.party[4] = D4

  -- switched off, and what isn't ours
  begin("wild", wild(504, 5)) onB.bag = false fb:advance(2) frame(3) check("off: the game's Bag", win == nil and fb.mode == "bag" and not Mn.covers(fb)) fb:advance(nil) onB.bag = true
  fb.tape = { playing = {} } fb.mode = "bag" check("a Battle Video plays alone", Bt.panel() == nil) fb.tape, fb.mode = nil, "commands"
  fb.script, fb.mode = nil, "done"
  -- (an evolution once it's over: its new move's page)
  Mn.install() got = "none"
  game:event(function(g) g.mode, g.background, g.evolution = "evolution", "battle", {} got = Summary.pick(g, A, 202) g.evolution = nil end) frame(2)
  check("a move after the battle's evolution: our page", win and win.state.sum and win.state.sum.learn.id == 202 and game.mode == "evolution", game.mode)
  press("a") check("the first", got == 1 and win == nil, got)
  game.mode, game.background = "field", "field"
end

-- ------- the shops: a counter's goods, bought as the game sells them
do
  local I, Shops = require("src.core.game5.Inventory"), require("src.core.game5.script.Shops")
  local Buy = require("src.core.game5.menu.Shop")
  local model, closed, opens = nil, nil, true
  local onShop = true
  local ShopSh = { openFull = function(id, _, done, _, o) if not opens then return false end model, closed = o.shop, done return id == "mart" end }
  local Rs = load("src/gen5/realshop.lua")(H, Gd, { Sh = ShopSh, base = env.mart, T = T, makeShop = load("src/shop.lua"),
    themes = load("src/shop_themes.lua"), on = function() return onShop end, log = warn })
  Mn = load("src/gen5/menus.lua")(H, Gd, { Sh = Sh, os = Os, party = env.party, T = T, log = warn, now = env.now, shop = Rs, on = function(k) return on[k] end })
  local theirs = 0
  rawset(Buy, "__woobOs_run", nil)
  local real = Buy.run
  Buy.run = function() theirs = theirs + 1 end
  Mn.install()
  p.money, p.items = 5000, p.items
  local after = false
  local function counter(offer) model, after = nil, false game:event(function(g) Buy.run(g, offer) after = true end) end
  counter({ items = { 4, 17, 18, 22 } })
  check("a Mart's counter is ours", model and model.shop and model.buyOnly and #model.tabs() == 1 and model.price("I4") == 200 and theirs == 0, theirs)
  check("the clerk waits", not after and game.script ~= nil)
  local balls, premier = I.count(p, 4), I.count(p, 12)
  local okB, bonus = model.buy(p, "I4", 10)
  check("ten Poke Balls and a Premier Ball", okB and bonus == true and I.count(p, 4) == balls + 10 and I.count(p, 12) == premier + 1 and p.money == 3000, p.money)
  check("no money, no goods", select(2, model.buy(p, "I17", 99)) == "money" and p.money == 3000)
  closed() check("closed: the clerk goes on", after and game.script == nil)
  counter({ items = { 4, 3, 17, 26, 57, 58, 78, 79, 76, 77, 328 } })
  local keys = {} for i, t in ipairs(model.tabs()) do keys[i] = t.key end
  check("a long stock by its shelves", table.concat(keys, " ") == "pocket.POKE_BALLS pocket.MEDICINE pocket.BATTLE_ITEMS pocket.ITEMS pocket.TM_CASE", table.concat(keys, " ")) closed()
  counter({ items = { 34, 35, 36, 37 } }) check("herbs", model.kind == "herb") closed()
  counter({ items = { 328 + 50, 17 }, prices = { [17] = 100 } })
  local tm = model.tabs()[1].rows[1]
  check("a TM: one, by its move", tm.one and not tm.soldOut and tm.name:find("TM51") ~= nil and model.price("I17") == 100, tm.name)
  p.money = 200000 check("bought once", model.buy(p, "I378", 1) == true and tm.soldOut and select(2, model.buy(p, "I378", 1)) == "gone") closed()
  counter({ items = { 17 }, points = { points = 9 } }) check("Battle Points: the game's", theirs == 1 and model == nil and after)
  onShop = false counter({ items = { 17 } }) check("off: the game's", theirs == 2) onShop = true
  opens = false counter({ items = { 17 } }) check("not opened: the game's", theirs == 3 and after) opens = true
  if Shops.available(cart) then
    local all = true
    for shop = 0, 19 do
      local ok, offer = pcall(Shops.offer, game, shop)
      if ok and not Rs.model(game, offer) then all = false end
    end
    check("every shop of the cart's", all)
  else print("gen5_menus_test: the cart's shop lists aren't in this import") end
  Buy.run = real
end

-- ------- the trainer card
do
  local Card = require("src.core.game5.menu.TrainerCard")
  local real, theirs, shown, shut, lit = Card.open, 0, nil, nil, true
  Card.open = function() theirs = theirs + 1 return nil end
  local Tc = load("src/gen5/trainercard.lua")(load("src/gen4/trainercard.lua"))(H, Gd, { T = T, kit = env.K, wrap = Mn.wrap, ask = Mn.ask, on = function() return lit end,
    pixels = load("src/gen5/pixels.lua"), log = warn, fade = function() end,
    dex = { open = function() return { modes = { "nat" }, counts = { nat = { caught = 7, seen = 9 } }, lists = { nat = { 1, 2, 3 } } } end },
    Sh = { openFull = function(_, _, done, _, o) shown, shut = o.menu, done return true end } })
  Tc.install()
  p.badges, p.stage, p.playtime, p.money, p.starter = { true, true, nil, true }, 5, 3600 * 27 + 65, 1234, 498
  p.services = p.services or {}
  p.services.postgame = { records = { [13] = 5, [14] = 3, [15] = 2, [5] = 1200, [6] = 34 } }
  local after = 0
  local function open() shown = nil game:event(function(g) Card.open(g) after = after + 1 end) end
  open()
  check("the card is ours: who, when, how much", shown and shown.name == p.name and shown.hours == 27 and shown.minutes == 1 and shown.money == 1234 and theirs == 0)
  check("Unova's Badges, and who gave them", #shown.sets == 1 and shown.sets[1].badges[4].have and not shown.sets[1].badges[3].have and shown.sets[1].badges[1].leader == "Cress"
    and shown.sets[1].badges[8].leader == (GAME == "white" and "Iris" or "Drayden"), shown.sets[1].badges[8].leader)
  local rec = {} for _, r in ipairs(shown.records) do rec[r.label] = r.value end
  check("the records", rec[T("tc.rec.link")] == "5" and rec[T("tc.rec.badges")] == "3 / 8" and rec[T("tc.rec.battles")] == "1,234", rec[T("tc.rec.battles")])
  shut() check("closed: back in the event", after == 1 and theirs == 0)
  open() shown.classic() shut() check("Classic: the game's own card", theirs == 1 and after == 2)
  lit = false open() check("off: the game's", theirs == 2 and shown == nil) lit = true
  Card.open = real
end

-- ------- OPTIONS: the game's rows, its pages as ours
do
  local Controls = load("src/controls_screen.lua")(H.engine, { Os = { sentence = tostring }, T = T, gen = 4 })
  local OsM = load("src/options_screen.lua")(H.engine, { log = warn })
  local R = require("src.core.game5.Recomp")
  local shown, done, lit, extra = nil, nil, true, 0
  -- (Unova's page asks which save slot it's on)
  local SD = require("src.core.SaveData")
  SD.live = setmetatable({ registry = function() return { "slot1" }, "slot1" end }, { __index = SD.live })
  game.host, game.text = { modOptions = {} }, game.text or require("src.core.game5.Text").new(cart)
  game.menu = { begin = function() end, extra = { { id = "zz", label = "ZZ", onSelect = function() extra = extra + 10 end } } }
  game.writeOptions = function(s) s.wrote = (s.wrote or 0) + 1 return true end
  game.applyDisplay, game.applyAudio, game.toggleScreens = function() end, function() end, function() end
  local covers = {}
  local Ho = setmetatable({ cover = function(_, yes) covers[#covers + 1] = yes end, has = function() return true end }, { __index = H })
  local Go = load("src/gen5/options.lua")(load("src/gen4/options.lua"))(Ho, OsM, { T = T, controls = Controls, on = function() return lit end, log = warn,
    Sh = { MAP_ID = "m", openFull = function(_, _, d, _, o) shown, done = o.menu, d return true end } })
  Mn = load("src/gen5/menus.lua")(H, Gd, { Sh = Sh, os = Os, party = env.party, T = T, log = warn, now = env.now, options = function() return Go end, on = function(k) return on[k] end })
  -- (this test's game has its methods on itself)
  Mn.install()
  local reopened, asks = 0, 0
  H.reopenMenu = function(g) reopened = reopened + 1 g.mode = "menu" end
  game.askLauncher = function() asks = asks + 1 end
  local opened, pushed
  local function build()
    return shown.build(function(title, rows) opened = { title = title, rows = rows } end,
      { push = function(pg) pushed = pg end, close = function() done() end, refresh = function() end })
  end
  local function row(rows, id) for _, r in ipairs(rows or {}) do if r.id == id then return r end end end
  game.mode = "menu" game:menuAction(5)
  check("OPTIONS is ours, the event waits", shown ~= nil and shown.kind == "options" and game.script ~= nil)
  local top = build()
  check("its groups, Unova's among them", row(top.rows, "group.speed") and row(top.rows, "group.speed").kind == "group" and row(top.rows, "launcher") and row(top.rows, "unova"))
  row(top.rows, "group.speed").activate()
  local ts, was = row(opened.rows, "textSpeed"), p.speed
  check("text speed is the save's", ts and (ts.step(nil, 1) or true) and p.speed ~= was) ts.step(nil, -1)
  row(top.rows, "controls").activate() check("CONTROLS: the DS's buttons, ours", pushed and row(pushed.rows, "bind.x") ~= nil)
  row(top.rows, "unova").activate()
  check("Unova's page: the game's, over ours", covers[1] == true and game.menu.recomp == shown.own and game.mode == "options" and #shown.own.pages == 2)
  shown.own:action("x") Go.tick() check("and ours again", covers[2] == false and game.menu.recomp == nil and game.mode ~= "options" and game.script ~= nil, game.mode)
  done() check("closed: the menu again", game.script == nil and reopened == 1 and game.mode == "menu")
  shown = nil game:menuAction(5) top = build() row(top.rows, "launcher").activate() check("LAUNCHER: ours closed, then it asks", asks == 1 and reopened == 1 and not Go.isOpen())
  shown = nil game:menuAction(5) top = build() local zz for _, r in ipairs(top.rows) do if r.label:lower() == "zz" or r.id == "zz" then zz = r end end
  check("a mod's row", zz ~= nil) if zz then zz.activate() end check("ours closed, then it runs in the field", extra == 10 and game.mode == "field" and reopened == 1, extra)
  -- (from the Ready list: the game makes its own and waits)
  local got = "none"
  shown = nil game:event(function(g) g.mode = "options" g.menu.recomp = R.new(g) got = coroutine.yield() end)
  check("from the Ready list too", shown ~= nil and got == "none") done() check("the game waits, unseen", got == "none") Mn.tick() check("and is answered", got == "close" and game.menu.recomp == nil, got)
  lit = false shown = nil game:event(function(g) g.mode = "options" got = R.new(g) end) check("off: the game's", shown == nil and type(got) == "table" and got.pages ~= nil)
end

-- ------- START's Pokedex
do
  local Ap = require("src.core.game5.Apps")
  rawset(Ap, "__woobOs_open", nil)
  local was, theirs, shown, done, classic, lets, back = Ap.open, 0, 0, nil, nil, true, 0
  Ap.open = function(_, c) if c == 3 then theirs = theirs + 1 end return "menu" end
  H.reopenMenu = function(g) back = back + 1 g.mode = "menu" end
  Mn = load("src/gen5/menus.lua")(H, Gd, { os = Os, party = env.party, T = T, log = warn, now = env.now, on = function(k) return on[k] end,
    Sh = { MAP_ID = "m", openDex = function(_, o, orig) if not lets then return false end shown, done, classic = shown + 1, o.onClose, orig return true end } })
  Mn.install()
  local function settle() for _ = 1, 5 do Mn.tick() end if game.afterEvent and not game.script then local f = game.afterEvent game.afterEvent = nil f() end end
  p.stage, game.mode, game.background, game.script, game.afterEvent = 6, "menu", "field", nil, nil
  Game.menuAction(game, 3) check("START's Pokedex is ours", shown == 1 and theirs == 0 and game.script ~= nil)
  done() settle() check("put away: the menu again", game.script == nil and back == 1 and theirs == 0, back)
  Game.menuAction(game, 3) classic() for _ = 1, 40 do Mn.tick() if game.script and game.mode == "fade" then game:resume() end end
  check("Classic: the game's own, once", theirs == 1 and shown == 2, theirs)
  game.script, game.afterEvent = nil, nil lets = false
  Game.menuAction(game, 3) for _ = 1, 40 do if game.script and game.mode == "fade" then game:resume() end end
  check("off: the game's own", theirs == 2 and shown == 2, theirs)
  game.script, game.afterEvent, lets = nil, nil, true
  local how game:event(function(g) how = Ap.open(g, 3) end) done() settle()
  check("and from the Ready list", shown == 3 and how == "menu" and theirs == 2, how)
  Ap.open = was
end

check("nothing failed on the way", #warned == 0, warned[1])
print(bad == 0 and ("gen5_menus_test: %d checks passed"):format(n) or ("gen5_menus_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
