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
function Sh.openFull(_, s, onClose, _, o)
  if win then return false end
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

check("nothing failed on the way", #warned == 0, warned[1])
print(bad == 0 and ("gen5_menus_test: %d checks passed"):format(n) or ("gen5_menus_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
