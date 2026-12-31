-- HeartGold / SoulSilver's modern menus (src/gen4/party.lua, bag.lua, offscreen.lua, menus.lua) over the real cart: the
-- shared window with no pictures, played by its buttons, the engine's own item scripts running behind it.
--   luajit mods/woob_os/tests/gen4_menus_test.lua [heartgold|soulsilver]  (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_menus_test: skipped (HeartGold isn't imported)") return end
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

local p = require("tests.gen4.support.goldenrod_save")(0, 155)
require("src.core.game4.SaveCheck").prepare(cart, p)
local clock = 100
local stack = { states = {} }
function stack:push(s) self.states[#self.states + 1] = s end
function stack:pop() return table.remove(self.states) end
local sounds = {}
local game = { cart = cart, version = GAME, player = p, dialogue = require("src.core.game4.Dialogue").new(cart), time = 0,
               stack = stack, input = {}, effect = function() end,
               audio = { effect = function(_, id) sounds[#sounds + 1] = id end, cry = function() end, play = function() end } }
require('src.core.Input').state = {}
local tree = { x = 0, z = 0, sprite = 0, id = 1 }
game.world = { tile = function() return 0 end, level = function() return true end, objects = function()
  local d = ({ up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } })[p.dir]
  tree.x, tree.z = p.x + d[1], p.z + d[2]
  return { tree }
end }
local began
game.events = { begin = function(_, id, _, vars) began = { id, vars } end }
local H = load("src/gen4/host.lua")({ game = game }, { base = load("src/ds/host.lua"), require = require, log = { warn = function(_, ...) print("warn", string.format(...)) end } })
local T = load("src/i18n.lua")({ read = function(path) local f = io.open(ROOT .. path, "rb") if not f then return nil end
  local d = f:read("*a") f:close() return d end, list = function() return { "en.lua" } end, log = function() end })
T.set("en")
local Gd = load("src/gen4/data.lua")(H)
local heard = {}
local env = { T = T, now = function() return clock end, se = function(name) heard[#heard + 1] = name end,
              K = { stepQty = function(q, d, m) return math.max(1, math.min(m, q + d)) end } }
env.bx = load("src/gen4/boxes.lua")(H, Gd, nil, {})
env.inv = load("src/gen4/items.lua")(H, Gd)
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
local Os = load("src/gen4/offscreen.lua")(H, Gd, { log = warn, window = function() return Mn and Mn.window() end,
                                                   covered = function() return Mn.covered() end })
local Bt = load("src/gen4/battle.lua")(H, Gd, { T = T, os = Os, log = warn })
env.party = load("src/gen4/party.lua")(H, Gd, { T = T, os = Os, bx = env.bx, battle = Bt, log = warn })
local Bg4 = { T = T, os = Os, inv = env.inv, battle = Bt, party = env.party, log = warn }
env.bagRules = load("src/gen4/bag.lua")(H, Gd, Bg4)
env.partyCtl, env.bagCtl = load("src/apps/party.lua"), load("src/apps/bag.lua")
Mn = load("src/gen4/menus.lua")(H, Gd, { Sh = Sh, os = Os, battle = Bt, log = warn, now = env.now, on = function(k) return on[k] end, gear = function() return onGear end })
Mn.install()

local I = require("src.core.game4.Inventory")
-- a frame, a button
local LIMIT = os.clock() + 60
local function frame(k)
  if os.clock() > LIMIT then print(debug.traceback("gen4_menus_test: over a minute")) os.exit(1) end
  for _ = 1, k or 1 do
    clock = clock + 1 / 60
    Mn.tick()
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
local function has(id, qty) p.inventory[tostring(id)] = qty end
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
  local pocket = env.inv.POCKET[I.pocket(id)]
  for _ = 1, 9 do
    if win.state.bag.currentPocket() == pocket then break end
    press("r")
  end
  local st = win.state.bag
  for i, r in ipairs(BC.rowsOf(st)) do if r.id == "I" .. id then while st.cur ~= i do press(st.cur < i and "down" or "up") end return true end end
  return false
end

-- ------- a party to play with
local Pt = load("src/gen4/port.lua")(H, Gd, {})
local a, b = Pt.make(155, 20, {}), Pt.make(25, 12, {})
p.party = { a, b }
for _, m in ipairs(p.party) do m.hp, m.maxHp = nil, nil m.hp = Gd.maxHp(m) m.maxHp = m.hp m.item = nil end
p.inventory = {}
local menu = { root = true }
game.menu = menu

-- ------- START's rows
local orig = 0
local rows = H.startRows({ { id = "party", onSelect = function() orig = orig + 1 end }, { id = "bag", onSelect = function() orig = orig + 1 end },
                           { id = "gear" } }, { id = "woob_watch", label = "WOOBPAD", onSelect = function() end })
on.party = false rows[1].onSelect() check("off: the game's own", orig == 1 and not win) on.party = true
rows[1].onSelect() check("START's party is ours", orig == 1 and win and win.state.page == "party")
frame(3)
local P = win.state.party
check("its cards", P.n == 2 and P.cards[1].name == "CYNDAQUIL" and P.cards[2].t1 == 13, P.cards[1] and P.cards[1].name)
check("a level, HP, a nature and an ability", P.cards[1].level == 20 and P.cards[1].maxHp == a.hp and P.cards[1].nature and P.cards[1].ability == "Blaze", P.cards[1].ability)
check("the way to the next level", P.cards[1].expNext and P.cards[1].expNext > 0)
press("a") check("its menu", row("SUMMARY") and row("SWITCH") and row("ITEM") and row("CANCEL"))
choose("SUMMARY") check("the summary", P.view == "summary" and P.sum.list[P.sum.i] == a) press("b")
press("a") choose("SWITCH") press("right") press("a")
check("two places traded", p.party[1] == b and p.party[2] == a) frame(80)
p.party[1], p.party[2] = a, b env.partyCtl(env, T, {}, {}) press("b")
check("B: away, the START menu still there", win == nil and game.menu == menu and #stack.states == 0)

-- ------- the field moves
a.moves = { 15, 208, 33 }
p.badgeSet = {}
Mn.open("party") frame(2) press("a")
check("Cut and Milk Drink on its menu", state().menu.rows[1].text == Gd.moveName(15) and state().menu.rows[2].text == Gd.moveName(208))
press("a") check("no Badge: the game's words", (said("msg") or ""):find("Badge") ~= nil) press("a")
local MM = require("src.core.game4.field.MenuMoves")
local refusal = MM.refusal
MM.refusal = function() return nil end
press("a") press("a") frame(2)
check("used: closed first, then the field's script", win == nil and game.menu == nil and began and began[1] == 10007 and began[2][0x8000] == 0)
MM.refusal, game.menu = refusal, menu
b.hp = 1
Mn.open("party") frame(2) press("a") press("down") press("a")
check("Milk Drink: for whom", state().view == "softboiled") press("right") press("a")
local fifth = math.floor(Gd.maxHp(a) / 5)
local give = math.min(fifth, Gd.maxHp(b) - 1)
check("a fifth poured", said("msg") ~= nil and a.hp == Gd.maxHp(a) - give and b.hp == 1 + give, a.hp .. " " .. b.hp) press("a")
press("b") check("closed", win == nil)

-- ------- the Bag
has(17, 3) has(50, 2) has(4, 5) has(328, 1) has(137, 1) has(44, 1) has(38, 2) has(450, 1) has(45, 2) has(149, 4) has(83, 1) has(340, 1)
rows[2].onSelect() frame(2)
check("START's Bag is ours", win and win.state.page == "bag" and #win.state.bag.pockets == 8)
check("a Potion's menu", toItem(17)) press("a") check("USE, GIVE, TOSS", row("USE") and row("GIVE") and row("TOSS") and not row("SET"))
b.hp = 2
choose("USE") check("for whom", win.state.page == "party" and state().base == "use") press("right") press("a")
check("the bar fills, then the game's words", (said("msg") or ""):find("PIKACHU") ~= nil and b.hp == 22 and I.count(p, 17) == 2, said())
press("a") frame(30) check("back in the Bag", win.state.page == "bag") 
check("one fewer shown", env.bagCtl and win.state.bag.rows.MEDICINE[1].qty == 2)
-- no effect
b.hp = Gd.maxHp(b) press("a") choose("USE") press("right") press("a")
check("no effect said", (said("msg") or ""):find("effect") ~= nil and I.count(p, 17) == 2, said()) press("a") frame(20)
if win.state.page == "party" then press("b") end
-- PP: which move
b.moves, b.pp = { 84, 33 }, { ["84"] = 3, ["33"] = 35 }
toItem(38) press("a") choose("USE") press("right") press("a")
wait(function() return state().prompt end)
check("which move", state().prompt and state().prompt.kind == "pick" and state().prompt.names[1] == Gd.moveName(84)) press("a")
check("PP back", said("msg") ~= nil and b.pp["84"] == 13, b.pp["84"]) press("a") frame(30)
-- a Rare Candy: the level's numbers
local lv = b.level
b.moves = { 84 }
toItem(50) press("a") choose("USE") press("right") press("a")
check("a level", (said("msg") or ""):find(tostring(lv + 1)) ~= nil and b.level == lv + 1, said()) press("a")
wait(function() return state().prompt end)
check("its numbers", state().prompt and state().prompt.kind == "stats" and state().prompt.new.maxHp > 0) press("a") press("a")
through()
check("what the level taught said, then the Bag", win.state.page == "bag" and not state().prompt and b.moves[2] == 98, b.moves[2])
-- a machine: its words, its question, four moves already, one forgotten
a.moves, a.pp = { 33, 43, 108, 52 }, {}
toItem(340) press("a") choose("USE")
check("booted up", (said("msg") or ""):find("TM") ~= nil, said()) press("a") press("a") frame(2)
check("teach it?", state().prompt and state().prompt.kind == "yesno", state().prompt and state().prompt.kind) press("a")
check("to whom, able or not", win.state.page == "party" and state().cards[1].tag == T("party.notAble"), state().cards and state().cards[1].tag)
press("a") check("not compatible", (said("msg") or ""):find("compatible") ~= nil, said()) press("a") press("a") frame(20)
if win.state.page == "party" then press("b") end
-- (Dig, TM28 = 355)
has(355, 1) BC.refresh(win.state.bag)
toItem(355) press("a") choose("USE") said() press("a") press("a") frame(2) press("a")
check("able", state().cards[1].tag == T("party.able")) press("a")
for _ = 1, 6 do
  local _ = said()
  if state().prompt.kind == "yesno" then break end
  press("a")
end
check("delete one?", state().prompt.kind == "yesno", state().prompt.kind) press("a")
for _ = 1, 4 do if state().view ~= "summary" then said("msg") if state().prompt then press("a") end frame(5) end end
check("the page to forget one", state().view == "summary" and state().sum.learn.id == Gd.tmMove("I355")) press("down") press("a")
for _ = 1, 12 do
  if win.state.page == "bag" then break end
  said() if state().prompt then press("a") end frame(10)
end
check("learned in its place", a.moves[2] == Gd.tmMove("I355") and I.count(p, 355) == 0, table.concat(a.moves, ",")) 
check("and back", win.state.page == "bag")
-- Sacred Ash: nobody asked
a.hp, b.hp = 0, 0
toItem(44) press("a") choose("USE")
for _ = 1, 12 do
  said() if state().prompt then press("a") end frame(20)
  if win.state.page == "bag" then break end
end
check("Sacred Ash wakes them all", a.hp == Gd.maxHp(a) and b.hp == Gd.maxHp(b) and I.count(p, 44) == 0 and win.state.page == "bag", a.hp .. " " .. b.hp)
-- GIVE, SWAP, TOSS
toItem(17) press("a") choose("GIVE") check("to whom", win.state.page == "party" and state().base == "give") press("a")
check("held", (said("msg") or ""):find("Potion") ~= nil and a.item == 17 and I.count(p, 17) == 1, said()) press("a") frame(20)
toItem(149) press("a") choose("GIVE") press("a") said() while state().prompt and state().prompt.kind == "msg" do press("a") end
wait(function() return state().prompt end)
check("holding one already: swapped if you say so", state().prompt and state().prompt.kind == "yesno") press("a") said() press("a") frame(20)
check("swapped", a.item == 149 and I.count(p, 17) == 2 and I.count(p, 149) == 3)
toItem(45) press("a") choose("TOSS") press("up") press("a")
check("thrown away?", state().prompt and state().prompt.kind == "yesno" and said():find("2") ~= nil, said()) press("a") said() press("a")
check("gone", I.count(p, 45) == 0)
-- a key item's button; moving one
toItem(450) press("a") check("a key item: no GIVE, no TOSS", not row("GIVE") and not row("TOSS"))
if row("SET") then choose("SET") check("registered", p.registered and p.registered[1] == 450 and Bg ~= false) end
toItem(17) local list = I.list(p, 2) press("select") press("down") press("a")
check("moved in its pocket", I.list(p, 2)[1] == list[2] and I.list(p, 2)[2] == list[1])
-- a letter's paper: the game's own reader over ours
toItem(137) press("a") check("a letter: CHECK", row("CHECK")) choose("CHECK")
check("the game's reader over ours", game.pc ~= nil) frame(2)
check("ours off the stack, still open", H.covered(Sh.MAP_ID) and #stack.states == 0 and win ~= nil)
game.pc = nil frame(2) check("and back", not H.covered(Sh.MAP_ID) and #stack.states == 1)
-- away to the field: the Escape Rope
has(78, 1)
Mn.window().state.bag.rows = {} press("b") check("closed", win == nil and #stack.states == 0)
Mn.open("bag") frame(2)
local use = I.use
I.use = function(pl, id, ...) if id == 78 then pl.escapeRope = true return true end return use(pl, id, ...) end
toItem(78) press("a") choose("USE") frame(2)
check("an Escape Rope closes everything", win == nil and game.menu == nil and #stack.states == 0)
I.use, p.escapeRope, game.menu = use, nil, menu

-- ------- the party's own ITEM
Mn.open("party") frame(2) press("a") choose("ITEM") choose("TAKE")
check("taken", (said("msg") or ""):find("Cheri") ~= nil and a.item == nil and I.count(p, 149) == 4, said()) press("a") frame(10)
press("a") choose("ITEM") choose("TAKE") check("nothing held", (said("msg") or ""):find("holding") ~= nil, said()) press("a") frame(10)
press("a") choose("ITEM") choose("GIVE") frame(2) check("the Bag over it", win.state.page == "bag" and #win.state.bag.pockets == 7)
toItem(17) press("a") frame(2) check("given", (said("msg") or ""):find("Potion") ~= nil and a.item == 17, said()) press("a") frame(10)
check("back on the party", win.state.page == "party" and state().view == "pick") press("b")

-- ------- the game's own askers
game.menu = nil
local got = "none"
local function selected(i) game.menu = nil got = i end
local Party = require("src.core.game4.Party")
game.menu = Party.new(cart, p, selected, selected, 29) frame(2)
check("a script's Choose a Pokemon is ours", win and win.state.party.base == "choose" and game.menu.keypressed ~= nil and getmetatable(game.menu) ~= Party)
press("right") press("a") check("its answer", got == 2 and win == nil)
game.menu = Party.new(cart, p, selected, selected, 29) frame(2) press("b") check("or nobody", got == nil and win == nil)
check("another's list stays the game's", getmetatable(Party.new(cart, p, function() end, function() end, 35)) == Party and win == nil)
local Forget = require("src.core.game4.ForgetMove")
local slot = "none"
Forget.new(game, a, nil, function(i) slot = i end) frame(2)
check("the Move Deleter's page", win and win.state.sum.choose == "sum.pick.delete") press("down") press("a") check("the second", slot == 2 and win == nil, slot)
Forget.new(game, a, 85, function(i) slot = i end) frame(2) check("a move to learn", win and win.state.sum.learn.id == 85) press("b") check("none forgotten", slot == nil and win == nil)
on.summary = false check("off: the game's page", getmetatable(Forget.new(game, a, 85, function() end)) == Forget) on.summary = true

-- ------- a battle's: over the game's own panel
Os.cancel() game.menu = nil
local Battle, Rules = require("src.core.game4.battle.Battle"), require("src.core.game4.battle.Rules")
local function advance(bt) for _ = 1, 80 do if bt.phase == "choose" and not bt.asking then return bt end bt:keypressed("z") if bt.anim or bt.printer then bt:update(3) end end error("no choice came") end
local function fresh(bt)
  bt.random = function(k) return math.ceil(k / 2) end
  bt.game, bt.audio = game, nil
  for _, foe in ipairs(bt.double and bt.foes or { bt.foe }) do foe.moves = { Rules.move(cart, 150, foe.pp) } end
  game.battle = bt
  return advance(bt)
end
local function opens(bt, cursor)
  if bt.menu == "field" then bt:keypressed("z") end
  bt.menu, bt.cursor = "command", cursor
  bt:keypressed("z")
  frame(2)
  return win ~= nil
end
local sp = require("src.core.game4.battle.Roster")
a.moves, a.pp, a.item, b.moves, b.pp, b.item = { 33, 43, 52 }, {}, nil, { 84, 33 }, {}, nil
a.level, a.experience, b.level, b.experience = 30, nil, 30, nil
sp.prepare(cart, p)
a.hp, b.hp, a.status, b.status = Gd.maxHp(a), Gd.maxHp(b), nil, nil
p.inventory = {}
has(17, 3) has(4, 5) has(18, 1) has(38, 1) has(57, 2) has(149, 1) has(63, 1) has(328, 1) has(450, 1)
local bt = fresh(Battle.new(cart, p, 74, 30))
on.party = false check("off: the game's own panel", not opens(bt, 4) and bt.panel ~= nil) bt.panel = nil on.party = true
onGear = true check("Pokemon in a battle is ours", opens(bt, 4) and win.state.party.c.mode == "battle_switch" and #stack.states == 1)
check("on the Kanto Gear's screen, the option on", geared == true) onGear = false
check("how each fares against a Geodude", win.state.party.cards[2].atkK and win.state.party.cards[2].defK, win.state.party.cards[2].atkK)
press("a") check("SHIFT, SUMMARY, CANCEL", #state().menu.rows == 3 and row("SHIFT")) press("a")
check("the one that's out can't come in", (said("msg") or ""):find("battle") ~= nil and bt.panel ~= nil, said()) press("a")
press("b") check("put away: the commands again", win == nil and bt.panel == nil and bt.phase == "choose")
opens(bt, 4) press("right") press("a") press("a")
check("the other sent in", win == nil and bt.panel == nil and bt.phase ~= "choose")
advance(bt) check("and it's out", bt:indexAt(1, 1) == 2)
check("the Bag in a battle", opens(bt, 2) and win.state.bag.c.battle) check("off: over the battle", geared == false)
local names = table.concat(win.state.bag.pockets, " ")
check("only what a battle takes", names:find("MEDICINE") and names:find("POKE_BALLS") and names:find("BATTLE_ITEMS") and names:find("BERRY_POUCH") and names:find("ITEMS") and not names:find("TM_CASE") and not names:find("KEY"), names)
check("a Ball's chance", toItem(4) and (BC.rowsOf(win.state.bag)[win.state.bag.cur].chance or 0) > 0)
toItem(17) press("a") check("USE and CANCEL", #state().menu.rows == 2) choose("USE")
check("on whom", win.state.page == "party" and state().base == "battleUse") press("a")
check("no effect: the turn kept", said("msg") ~= nil and I.count(p, 17) == 3 and bt.phase == "choose", said()) press("a") frame(5)
check("the Bag again", win and win.state.page == "bag")
a.hp = 5 press("b") opens(bt, 2) toItem(17) press("a") choose("USE") press("right")
-- (as in the running game: said on the party's screen)
bt.animated = true press("a") bt.animated = nil
check("one that isn't out: its bar, the game's words", (said("msg") or "") ~= "" and a.hp == 25 and I.count(p, 17) == 2, a.hp) press("a")
check("then the battle goes on", win == nil and bt.panel == nil and bt.phase ~= "choose") advance(bt)
b.pp = { ["84"] = 1, ["33"] = 35 } for _, pl in ipairs(bt:places(1)) do pl.mon.pp["84"] = 1 end
opens(bt, 2) toItem(38) press("a") choose("USE") press("a")
check("an Ether asks which move", state().prompt and state().prompt.kind == "pick") press("a") through()
check("its PP", (b.pp["84"] or 0) >= 10 and I.count(p, 38) == 0, b.pp["84"]) advance(bt)
opens(bt, 2) toItem(57) press("a") choose("USE") check("an X item: straight to the field", win == nil and bt.phase ~= "choose" and I.count(p, 57) == 1) advance(bt)
opens(bt, 2) toItem(4) press("a") choose("USE") check("a Ball thrown", win == nil and bt.phase ~= "choose" and I.count(p, 4) == 4)
-- one fainted: somebody must come
bt = fresh(Battle.new(cart, p, 74, 30))
bt.player.settings = bt.player.settings or {}
a.hp, b.hp = Gd.maxHp(a), Gd.maxHp(b)
bt:_ask() bt.replaceSlot = 1 bt.ally.hp, p.party[bt:indexAt(1, 1)].hp = 0, 0
bt.panel = require("src.core.game4.battle.Panels").new(cart, p, "forced", nil, bt)
frame(2) check("one must be sent", win and state().base == "battle_faint") press("b") check("B: no", win ~= nil)
press("a") press("a") check("not the fainted one", said("msg") ~= nil and win ~= nil, said()) press("a")
press("right") press("a") press("a") check("the other comes", win == nil and bt.panel == nil)
-- a move to forget there
local slotB = "none"
bt:_ask() bt.panel = require("src.core.game4.battle.Panels").new(cart, a, "learn", function(i) slotB = i bt.panel = nil end, bt)
bt.panel.newMove, bt.panel.owner = Rules.move(cart, 53, {}), p
frame(2) check("a move to forget in a battle", win and win.state.sum and win.state.sum.learn and win.state.sum.learn.id == 53) press("down") press("a")
check("the second", slotB == 2 and win == nil, slotB)
bt:_ask() bt.panel = require("src.core.game4.battle.Panels").new(cart, p, "party", function() bt.panel = nil end, bt)
bt.tutorialMode = true frame(3) check("a lesson keeps the game's", win == nil) bt.tutorialMode = nil bt.panel, game.battle = nil, nil

-- ------- the shops: a counter's goods, and selling
local base = load("src/gen4/mart.lua")(H, Gd, env.inv, { save = nil, pay = function(s, k) return Gd.addMoney(s, k) end })
Bg4.mart = base
local Shop = load("src/gen4/realshop.lua")(H, Gd, { Sh = Sh, base = base, T = T, makeShop = load("src/shop.lua"), themes = load("src/shop_themes.lua"),
  place = env.bx.placeName, standIn = Os.standIn })
local MartM = require("src.core.game4.Mart")
local function counter(map, clerk) p.map = map return Shop.model(MartM.new(cart, p, function() end, clerk), p) end
local homeMap = p.map
p.badges, p.money, p.inventory = 8, 5000, {}
local m0 = counter(68, "normal")
check("a Poke Mart's counter", m0 and m0.buyOnly and #m0.tabs() > 1 and m0.price("I4") == 200, m0 and #m0.tabs())
local okB, bonus = m0.buy(p, "I4", 10)
check("ten Poke Balls and a Premier Ball", okB and bonus == true and I.count(p, 4) == 10 and I.count(p, 12) == 1 and p.money == 3000, p.money)
check("no money, no goods", select(2, m0.buy(p, "I23", 9)) == "money" and I.count(p, 23) == 0)
check("a floor of Goldenrod's store, the herbs", counter(192, 6).kind == "dept" and counter(68, 8).kind == "herb", counter(68, 8).kind)
p.map = homeMap
has(17, 3) has(450, 1)
local over = 0
MartM.sell(game, function() over = over + 1 end) frame(2)
check("selling is our Bag", win and win.state.bag.c.location == "shop")
toItem(17) press("a") press("up") press("a") check("the price asked", state().prompt and state().prompt.kind == "yesno" and said():find("300") ~= nil, said()) press("a")
check("sold: half price each", I.count(p, 17) == 1 and p.money == 3300, p.money) said() press("a")
toItem(450) press("a") check("not a key item", (said("msg") or "") ~= "" and I.count(p, 450) == 1, said()) press("a") press("b")
check("and the clerk goes on", over == 1 and win == nil)

-- ------- the trainer card
local Tc = require("src.core.game4.TrainerCard")
local shown, closeCard, own = nil, nil, 0
local Card = load("src/gen4/trainercard.lua")(H, Gd, { T = T, kit = env.K, wrap = Mn.wrap, standIn = Os.standIn, on = function() return true end,
  dex = { open = function() return { modes = { "nat" }, counts = { nat = { caught = 7, seen = 9 } }, lists = { nat = { 1, 2, 3 } } } end },
  Sh = { openFull = function(_, _, done, _, o) shown, closeCard = o.menu, done return true end } })
local tcOpen = Tc.open
Tc.open = function() own = own + 1 end
Card.install()
p.badgeSet, p.badges, p.dex, p.playtime, p.money, p.flags["2404"] = { ["0"] = true, ["3"] = true, ["8"] = true }, 3, true, 3600 * 27 + 65, 1234, nil
p.records = p.records or {} p.records["26"], p.records["22"], p.records["12"] = 5, 3, 1200
Tc.open(game)
check("the card is ours: who, when, how much", shown and shown.name == p.name and shown.hours == 27 and shown.minutes == 1 and shown.money == 1234 and own == 0)
check("Johto's Badges until the game's card has Kanto's", shown and #shown.sets == 1 and shown.sets[1].badges[4].have and not shown.sets[1].badges[2].have)
local rec = {} for _, r in ipairs(shown.records) do rec[r.label] = r.value end
check("the records", rec[T("tc.rec.eggs")] == "1,200" and rec[T("tc.rec.link")] == "5" and rec[T("tc.rec.badges")] == "2 / 8", rec[T("tc.rec.link")])
closeCard() check("closed: nothing of the game's", own == 0)
p.flags["2404"], p.hallOfFame = true, { total = 2, teams = { { date = "2026-01-02 13:05", mons = {} } } }
Tc.open(game) check("after the Hall of Fame", #shown.sets == 2 and shown.sets[2].badges[1].have and shown.stars == Tc.stars(p) and shown.champion ~= nil)
shown.classic() closeCard() check("Classic: the game's own card", own == 1)
Tc.open = tcOpen

-- ------- OPTIONS: the game's rows, its pages as ours
local Controls = load("src/controls_screen.lua")(H.engine, { Os = { sentence = tostring }, T = T, gen = 4 })
local OsM = load("src/options_screen.lua")(H.engine, { log = warn })
local covers, optDone = {}, nil
local okG, optGame = pcall(function()
  local g = setmetatable({ options = { modOptions = {} }, menu = { extra = { { id = "zz", label = "ZZ", onSelect = function() own = own + 10 end } } },
    writeOptions = function(s) s.wrote = (s.wrote or 0) + 1 return true end, applyOptions = function() end }, { __index = game })
  g.dialogue = g.dialogue or require("src.core.game4.Dialogue").new(cart)
  return g
end)
check("a game with OPTIONS", okG, optGame)
local Ho = setmetatable({ game = function() return optGame end, cover = function(_, yes) covers[#covers + 1] = yes end, has = function() return true end }, { __index = H })
local Go = load("src/gen4/options.lua")(Ho, OsM, { T = T, controls = Controls, on = function() return true end, log = warn,
  Sh = { MAP_ID = "m", openFull = function(_, _, done, _, o) shown, optDone = o.menu, done return true end } })
check("OPTIONS opens", Go.open() and shown ~= nil and shown.kind == "options")
local opened, pushed, shut = nil, nil, 0
local top = shown and shown.build(function(title, rows) opened = { title = title, rows = rows } end,
  { push = function(pg) pushed = pg end, close = function() shut = shut + 1 optDone() end, refresh = function() end })
local function row(rows, id) for _, r in ipairs(rows or {}) do if r.id == id then return r end end end
check("its groups", top and row(top.rows, "group.speed") and row(top.rows, "group.speed").kind == "group" and row(top.rows, "launcher") ~= nil)
row(top.rows, "group.speed").activate()
local ts = row(opened and opened.rows, "textSpeed")
local was = p.settings[1] ts.step(nil, 1) check("text speed is the save's", p.settings[1] ~= was and ts.value() ~= nil) ts.step(nil, -1)
row(top.rows, "controls").activate() check("CONTROLS: the DS's buttons, ours", pushed and row(pushed.rows, "bind.x") ~= nil and row(pushed.rows, "bind.y") ~= nil)
row(top.rows, "group.graphics").activate() row(opened.rows, "colors").activate()
check("a page of the game's: its own screen up", covers[1] == true and optGame.menu.recomp == shown.own and #shown.own.pages == 2)
shown.own:pop() Go.tick() check("and ours again", covers[2] == false and optGame.menu.recomp == nil)
own = 0 top.rows[1].activate() check("a mod's row: ours closed first", shut == 1 and own == 10 and not Go.isOpen() and optGame.menu == nil, own)

check("nothing failed on the way", #warned == 0, warned[1])
print(bad == 0 and ("gen4_menus_test: %d checks passed"):format(n) or ("gen4_menus_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
