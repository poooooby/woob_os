-- Standalone: luajit mods/woob_os/tests/battleui_test.lua [game] (from the gen1recomp root; needs that cart
-- imported, Emerald by default).
--
-- A battle's boxes, words and menus in WoobOS's look (src/battleui.lua, src/apps/battleui_view.lua): off unless turned
-- on; the game's own draws noted and drawn by ours, its menu's mode given back every time; the boxes' names, HP and
-- conditions; a hit's type and number; the marks inside the window; taps on the game's own cursor; a failure of ours =
-- the game's own boxes back. The game's draw is stood in for (which of its parts it calls, in its order).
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

-- the game's battle draw, its parts called as it calls them
local Ui, Battle = require("src.core.game3.battle.ui"), require("src.core.game3.battle")
local H, Chrome = require("src.core.game3.battle.healthbox"), require("src.ui.game3.battle_chrome")
local Anim, Choice = require("src.core.game3.battle.anim"), require("src.ui.game3.choice")
local own = { box = 0, panel = 0, frames = 0, seen = nil }
H.draw = function() own.box = own.box + 1 end
Chrome.drawPanel = function() own.panel = own.panel + 1 end
Ui.drawMenuFrames = function() own.frames = own.frames + 1 end
Ui.voiceoverDim = function() return 0 end
Anim.tweenHp = function() end
Anim.blinkMon = function() end
Ui.draw = function()
  local st = Ui._st
  -- (asked at the head of the engine's own draw)
  local status = Ui.statusHUDVisible()
  if status then
    H.draw("enemy", st.enemy, {})
    H.draw("player", st.player, {})
    for id = 2, st.double and 3 or 1 do H.draw(id, st.battlers[id], {}) end
  end
  Chrome.drawPanel(Ui._mode == "menu" and "command" or Ui._mode == "moves" and "moves" or "none")
  own.seen = Ui._mode
  Ui.drawMenuFrames("command")
  Ui.voiceoverDim()
  if own.choice then Choice.draw() end
end

local run = T.sdk.loadMods({ "mods/woob_os" }, { data = {}, generation = 3 })
T.eq(#run.errors, 0, "loads clean (" .. tostring(run.errors[1]) .. ")")
run.loader.events:emit("game.ready", {})
local X = run.loader.exports.woob_os._test
-- (an update's notice stays out of the way)
if X and X.env.notice then X.env.notice.WAIT = math.huge end
local Bu, V = X.battleUi, X.battleUiView
T.check(Bu ~= nil and V ~= nil, "it's there")
local opts = run.loader.modOptions
opts.woob_os = opts.woob_os or {}
local o = opts.woob_os
local d0 = Ui.draw
Bu.wrap()
T.check(Ui.draw == d0, "wrapped again: the same wrap")

local Party, P = require("src.core.game3.party"), require("src.core.game3.pokemon")
local function mon(n, lv, moves)
  local list = { party = {} }
  Party.giveMon(list, P.speciesFromNational(n), lv)
  local m = list.party[1]
  m.moves, m.pp, m.maxPp = moves or { 33 }, {}, {}
  for i = 1, #m.moves do m.pp[i], m.maxPp[i] = 10, 20 end
  return m
end
local function battler(id, m, t1)
  return { id = id, side = id % 2 == 0 and "player" or "enemy", mon = m, species = P.speciesOf(m), type1 = t1, type2 = t1 }
end
local torchic, seedot = mon(255, 14, { 52, 64, 45, 91 }), mon(273, 9)
local st = { wild = true, playerParty = { torchic, mon(25, 14), mon(129, 14) }, foeParty = { seedot }, absent = {} }
st.playerParty[2].status1, st.playerParty[3].hp = 8, 0
st.player, st.enemy = battler(0, torchic, 10), battler(1, seedot, 12)
st.battlers = { [0] = st.player, [1] = st.enemy }
Ui._st, Ui._mode, Ui._headless, Ui._menuIndex, Ui._moveIndex, Ui._active, Ui._queue = st, "menu", nil, 1, 1, 0, {}
Battle._active, Battle._st, Battle._phase = true, st, "command"

-- (the boxes slid in already)
for _, hb in pairs(Anim.stage() and Anim.stage().healthbox or {}) do if type(hb) == "table" then hb.visible, hb.ox, hb.oy = true, 0, 0 end end

local S = 4
local VP = { width = 960, height = 640, gameX = 0, gameY = 0, gameWidth = 960, gameHeight = 640, scale = S }
local R = require("src.render.Renderer")
R.frameRects = function() return { uox = 0, uoy = 0, Ux = S } end
local function frames(n)
  local up
  for _ = 1, n or 1 do
    clock = clock + 1 / 60
    Ui.draw()
    up = Bu.frame(G, VP)
  end
  return up
end

-- ------- when it's ours
T.check(not frames(2), "off unless turned on")
T.check(own.box == 4 and own.panel == 2 and own.frames == 2, "off: the game's own draws")
o.battleUi = true
own.box, own.panel, own.frames = 0, 0, 0
T.check(frames(40), "on: ours")
local s = Bu.state()
T.check(not s.failed, "nothing failed")
T.check(own.box == 0 and own.panel == 0 and own.frames == 0, "on: none of the game's boxes")
T.check(own.seen ~= "menu", "the game's menu: not drawn")
T.eq(Ui._mode, "menu", "its mode given back")
o.modernUi = false
T.check(not frames(1), "Modern UI off: the game's")
o.modernUi = nil
Ui._mode = "bag"
frames(1)
T.check(Bu.state().panel == nil, "the game's Bag over it: not ours")
-- (the battle opening: ours from the first frame, the curtain's bars over it)
do
  local stage0, rect0, bars = Anim.stage, G.rectangle, {}
  Anim.stage = function() return { win0 = { 48, 113 }, healthbox = {} } end
  G.rectangle = function(m, x, y, w, h) bars[#bars + 1] = { x, y, w, h } return rect0(m, x, y, w, h) end
  Ui._mode, own.panel = "menu", 0
  frames(1)
  local b = bars[#bars]
  Anim.stage, G.rectangle = stage0, rect0
  T.eq(own.panel, 0, "the curtain opening: not the game's box")
  T.check(b and b[2] == 113 * S and b[4] == 47 * S, "its lower bar over ours")
end
Ui._mode = "menu"
frames(40)

-- ------- the boxes, the commands
s = Bu.state()
local foe, me = s.boxes[1], s.boxes[0]
T.check(foe.name == "Seedot" and foe.lv == 9 and me.name == "Torchic" and me.lv == 14, "the names, the levels")
T.check(me.hp == torchic.hp and me.max > 0, "its HP")
T.check(foe.nTypes == 1 and foe.types[1] == 12 and me.types[1] == 10, "the types")
s = Bu.state()
T.eq(s.panel, "command", "the commands")
T.eq(table.concat(s.ask.labels, "|"), "FIGHT|BAG|POKÉMON|RUN", "their words")
T.check(s.ask.party[1] == "ok" and s.ask.party[2] == "hurt" and s.ask.party[3] == "out" and not s.ask.party[4], "POKéMON: how the party is")
local xs = {}
for i = 1, 4 do
  local x, y = V.at(i)
  T.check(x and x > 0 and x < 960 and y > 112 * S and y < 160 * S, "command " .. i .. " under the picture")
  xs[i] = { x, y }
end
T.check(xs[1] and xs[4] and xs[2][1] > xs[1][1] and xs[3][2] > xs[1][2] and xs[2][2] == xs[1][2], "two by two, as the game's cursor goes")

-- ------- a hit, a cure
Bu.on("battle.damage_dealt", { damage = 7, targetId = 1, move = { type = 10 }, effectiveness = 20 })
Anim.tweenHp("enemy", foe.hp, foe.hp - 7)
T.check(foe.hitNow and foe.hitNow.fx == "fire" and foe.hitNow.n == 7 and foe.hitNow.word, "a Fire hit: flames, its number, its word (" .. tostring(foe.hitNow and foe.hitNow.fx) .. ")")
frames(30)
Anim.tweenHp("enemy", 3, 9)
T.check(foe.healAt ~= nil and foe.hitAt == nil and foe.healN == 6, "HP back: its light, how much")
-- (a condition gone: its own way out ; not for another Pokémon in its place, a new battle, or one that fainted)
do
  local BV = Bu.state().deps.view
  local m, one, two, fight = { hp = 5, cond = 4 }, {}, {}, {}
  BV.watch(m, one, fight, 1)
  T.check(not m.cure, "frozen: nothing gone")
  m.cond = nil
  BV.watch(m, one, fight, 1.1)
  T.check(m.cure == 0 and m.cureOf == 4, "thawed: the ice goes")
  BV.watch(m, one, fight, 1.6)
  T.check(m.cure and m.cure > 0.4 and m.cure < 0.6, "on its way")
  BV.watch(m, one, fight, 2.6)
  T.check(not m.cure, "over after a moment")
  local function gone(what) m.cond = 2 BV.watch(m, one, fight, 3) m.cond = nil what() BV.watch(m, one, fight, 3.1) local c = m.cure m.hp = 5 return c end
  T.check(gone(function() end) and not gone(function() m.hp = 0 end), "poison: cured, but not by fainting")
  m.cond = 2 BV.watch(m, one, fight, 4) m.cond = nil BV.watch(m, two, fight, 4.1)
  T.check(not m.cure, "another Pokémon sent out: nothing was cured")
  m.cond = 2 BV.watch(m, two, fight, 5) m.cond = nil BV.watch(m, two, {}, 5.1)
  T.check(not m.cure, "healed between battles: nothing shown at the next one")
  m.cond = 2 BV.watch(m, two, fight, 6) m.cond = nil BV.watch(m, two, fight, 6.1) m.cond = 1 BV.watch(m, two, fight, 6.2)
  T.check(not m.cure, "asleep before it's over: that's shown")
end
frames(30)
T.check(not Bu.state().failed, "both drawn")
-- (a hit lands with the Pokémon's flash, not when the game's bar gets going after it: once, and down to stay)
do
  local Q = require("src.core.game3.battle.anim_seq")
  local steps, at, disp = Q._steps, Q._i, Anim.displayHpRatio
  local shown = 40
  Anim.displayHpRatio = function(id, b) if id == 1 then return shown / 50, shown, 50 end return disp(id, b) end
  frames(60)
  Q._steps, Q._i = { { kind = "hitfx", data = { battler = 1 } }, { kind = "hp", data = { battler = 1, from = 40, to = 10, maxHp = 50 } } }, 1
  Bu.on("battle.damage_dealt", { damage = 30, targetId = 1, move = { type = 1 }, effectiveness = 10 })
  Anim.blinkMon(1)
  local lands = clock
  T.check(foe.hitAt == lands and foe.hitNow.early and foe.hitNow.n == 30 and foe.hitNow.move, "the flash: the hit, its number")
  frames(31)
  T.check(foe.hp == 10 and foe.ghost and foe.ghost > 39, "the bar down before the game's starts, its trailing end waiting")
  Q._i = 2
  Anim.tweenHp(1, 40, 10)
  T.check(foe.hitNow.at == lands, "the game's bar: the same hit, not another")
  shown = 20
  frames(1)
  T.check(foe.hp == 10 and foe.ghost and foe.ghost <= 20, "the trailing end goes with the game's")
  shown = 10
  frames(2)
  T.check(foe.hp == 10 and not foe.hitNow.on, "and there they meet")
  Q._steps, Q._i = { { kind = "hitfx" }, { kind = "msg", data = {} } }, 1
  foe.hitAt = nil
  Anim.blinkMon(1)
  T.check(foe.hitAt == nil, "a substitute's: nothing on the box")
  Q._steps, Q._i, Anim.displayHpRatio = steps, at, disp
  frames(60)
end
-- (no two hits alike: by how much it took, how well it did, a critical one, what kind of attack)
do
  local BV = Bu.state().deps.view
  local function hit(n, eff, ty, crit, cond)
    local h = { n = n, crit = crit }
    BV.weigh(h, 100, eff, ty, cond)
    return h
  end
  local chip, half, big = hit(5, 10, 0), hit(40, 10, 0), hit(90, 20, 0, true)
  T.check(chip.life < half.life and half.life < big.life and chip.fall < half.fall and half.fall < big.fall and chip.big < half.big and half.big < big.big,
    "a bigger hit: longer, further, larger")
  T.check(hit(40, 5, 0).w < half.w and hit(40, 20, 0).w > half.w and hit(40, 40, 0).w > hit(40, 20, 0).w and hit(40, 10, 0, true).w > half.w,
    "not very effective lighter, super effective and critical heavier")
  T.check(hit(5, 20, 10).big < 0.6 and hit(50, 5, 10).big > 1 and hit(50, 5, 10).big == hit(50, 20, 10).big, "its burst by the damage, not how well it did")
  T.check(chip.quake == 0 and hit(5, 20, 0).quake > 0 and hit(5, 10, 0, true).quake > 0 and hit(5, 5, 0).quake == 0 and big.quake > hit(5, 20, 0).quake,
    "super effective or critical: the box quakes, however little it took; both, harder")
  T.check(hit(5, 20, 0).life >= BV.LOUD[1] and hit(5, 20, 0).loud == BV.LOUD[1] and hit(5, 10, 0, true).loud == BV.LOUD[2], "as long as the hit's sound is loud")
  local burn = hit(40, 10, 10)
  T.check(burn.slow and not half.slow and burn.fall > half.fall * 1.8 and BV.fallen(half, 0.4) > BV.fallen(burn, 0.4) + 0.3,
    "Fire's bar runs down, a blow's drops")
  local function exit(from, to, move, eff, crit) return BV.exit({ max = 100, hitNow = { from = from, to = to, move = move, eff = eff, crit = crit } }) end
  T.check(exit(40, 0, true, 10) == "pop" and exit(40, 0, true, 20) == "shatter" and exit(40, 0, true, 10, true) == "shatter"
    and exit(100, 0, true, 5) == "shatter" and exit(12, 0, false) == "slide" and exit(60, 20, true, 20) == "pop",
    "a knockout's exit: a pop; to pieces when critical, super effective or in one hit; sinking when no move did it")
  T.check(BV.fallen(half, 0) == 0 and BV.fallen(half, 1) == 1 and BV.fallen(burn, 1) == 1 and hit(12, nil, 3, nil, true).slow, "both end where the game's does")
end

-- ------- taps
local function tap(id)
  local x, y = V.at(id)
  Bu.pointer({ phase = "pressed", id = 1, x = x, y = y, gameX = x, gameY = y })
  frames(3)
  Bu.pointer({ phase = "released", id = 1, x = x, y = y, gameX = x, gameY = y })
  frames(14)
end
tap(3)
T.eq(Ui._menuIndex, 3, "a tap on POKéMON: the game's own cursor there")
Ui._menuIndex, Ui._mode = 1, "moves"
frames(20)
s = Bu.state()
T.check(s.panel == "moves" and s.ask.n == 4 and s.ask.moves[1].name == "Ember" and s.ask.moves[1].pp == "PP 10/20", "the moves, their PP")
T.eq(Ui._mode, "moves", "the moves' mode given back")
do
  -- (what each is: its class, its power, its accuracy, as the cart has them)
  local Moves, Types, P3 = require("src.core.game3.battle.moves"), require("src.core.game3.battle.types"), Bu.state()
  for i = 1, 4 do
    local v, def = s.ask.moves[i], Moves.get(Ui._st.player.mon.moves[i])
    local hits = (tonumber(def.power) or 0) > 0
    T.eq(v.class, not hits and 2 or Types.isPhysical(v.type) and 0 or 1, v.name .. ": its class")
    T.eq(v.power, hits and (def.power > 1 and tostring(def.power) or "—") or nil, v.name .. ": its power")
    T.eq(v.acc, def.accuracy > 0 and def.accuracy .. "%" or hits and "—" or nil, v.name .. ": its accuracy")
  end
  local deps, got = P3.deps, {}
  local class0 = deps.class
  deps.class = function(_, _, num) got[#got + 1] = num return nil end
  Ui._st.player.mon.pp[1] = Ui._st.player.mon.pp[1] - 1
  frames(2)
  T.check(#got == 4 and s.ask.moves[1].class == nil and s.ask.moves[1].power == nil and s.ask.moves[1].acc == nil, "a power-up's move: nothing it can't tell")
  deps.class = class0
  Ui._st.player.mon.pp[1] = Ui._st.player.mon.pp[1] + 1
  frames(2)
  T.eq(s.ask.moves[1].class, 1, "Ember again: special")
end
tap(2)
T.eq(Ui._moveIndex, 2, "a tap on a move: the game's cursor there")
do
  local deps = Bu.state().deps
  local back0, tap0, sent = deps.back, deps.tap, {}
  deps.tap = function(btn) sent[#sent + 1] = btn end
  local word
  deps.back = function() return word end
  frames(3)
  T.check(Bu.state().ask.back == nil and V.at(9) == nil, "a B to press: no Back key")
  word = "BACK"
  frames(3)
  local bx, _ = V.at(9)
  local mx = V.at(1)
  T.check(bx ~= nil and mx ~= nil and bx < mx, "only the screen: one left of the moves")
  tap(9)
  T.check(#sent == 1 and sent[1] == "b" and Ui._moveIndex == 2, "a tap on it: the game's own B")
  deps.back, deps.tap = back0, tap0
end

-- ------- a double battle: whom a move is for, by touch and by the buttons
do
  local deps, moved, o = Bu.state().deps, {}, run.loader.modOptions.woob_os
  local back0, tap0, match0, team0, sent = deps.back, deps.tap, o.touchMatchup, st.playerParty, {}
  deps.tap = function(btn) sent[#sent + 1] = btn end
  deps.back = function() return "BACK" end
  o.touchMatchup = "detailed"
  st.double = true
  st.battlers[2], st.battlers[3] = battler(2, st.playerParty[2], 13), battler(3, mon(278, 9), 11)
  st.battlers[3].type2 = 2
  local was = Ui._moveIndex
  Ui._moveIndex, Ui._mode, Ui._target = 1, "target", { battler = 0, slot = 1, cursor = 1, cb = false, blinkCounter = 8 }
  frames(20)
  local s = Bu.state()
  local t = s.ask.targets
  T.check(s.panel == "target" and s.ask.kind == "target" and Ui._mode == "target", "a move to aim: its own page (" .. tostring(s.panel) .. ")")
  T.check(t[1].id == 3 and t[2].id == 1 and t[3].id == 0 and t[4].id == 2 and t[2].n == "Seedot" and t[4].n == "Pikachu", "the four, as they stand")
  T.check(t[1].on and t[2].on and t[4].on and not t[3].on, "not itself ; its partner")
  T.check(t[1].k == 0.5 and t[2].k == 2 and t[2].word == "2×" and t[4].k == nil, "Ember on each: 0.5, 2")
  T.check(s.ask.sel == 2 and s.boxes[1].aim and not s.boxes[3].aim, "the game's first pick, its key and its box")
  T.check(V.at(1) and V.at(2) and V.at(4) and not V.at(3) and V.at(9), "a key each, none for itself, Back")
  T.check(X.shell.padWanted() == false, "no Show Touch Pad over them")
  local function step(k) return Ui.handleInput({ wasPressed = function(_, b) return b == k end, isDown = function() return false end }) end
  step("left") frames(1)
  T.check(Ui._target.cursor == 3 and Bu.state().ask.sel == 1, "Left: the foe at the left")
  step("left") T.eq(Ui._target.cursor, 3, "Left again: nobody there")
  step("down") T.eq(Ui._target.cursor, 2, "Down, itself out: the partner")
  step("up") T.eq(Ui._target.cursor, 1, "Up: the foe over it")
  tap(1)
  T.check(Ui._target.cursor == 3 and sent[#sent] == "a" and #sent == 1, "a tap on the other foe's key: aimed at it, and A")
  local r = Bu.state().boxes[1].rect
  Bu.pointer({ phase = "pressed", id = 1, x = r[1] + r[3] / 2, y = r[2] + r[4] / 2 }) frames(3)
  Bu.pointer({ phase = "released", id = 1, x = r[1] + r[3] / 2, y = r[2] + r[4] / 2 }) frames(14)
  T.check(Ui._target.cursor == 1 and #sent == 2 and sent[2] == "a", "a tap on a foe's box: the same")
  r = Bu.state().boxes[0].rect
  T.check(Bu.pointer({ phase = "pressed", id = 1, x = r[1] + r[3] / 2, y = r[2] + r[4] / 2 }) == nil, "on its own: nothing")
  tap(9)
  T.check(#sent == 3 and sent[3] == "b", "Back: the game's own B")
  Ui._target.slot, Ui._target.cursor = 1, 3
  step("b") frames(2)
  T.check(Ui._mode == "moves" and Ui._target == nil and Bu.state().panel == "moves", "and the moves are back")
  st.double, st.battlers[2], st.battlers[3] = nil, nil, nil
  deps.back, deps.tap, o.touchMatchup, Ui._moveIndex = back0, tap0, match0, was
  Ui._mode = "none" frames(40)
  T.check(X.shell.padWanted() == true, "no menu: the way back to the touch pad may come up")
  Ui._mode = "moves" frames(20)
end

-- ------- a question: the scene dimmed behind it, clear again after
do
  T.eq(Bu.state().veil, 0, "no question: not dimmed")
  Choice.active, Choice.options, Choice.cursor, Choice.kind, Choice.generation = true, { "YES", "NO" }, 1, "yesno", 77
  own.choice = true
  frames(30)
  T.check(Bu.state().m.nChoices == 2 and Bu.state().veil == 1, "a question: dimmed behind its answers")
  own.choice, Choice.active, Choice.options = nil, false, nil
  frames(20)
  T.eq(Bu.state().veil, 0, "answered: clear again")
end

-- ------- WoobleView's bands: the marks on a box never leave the window
Bu.state().deps.uiMap = function() return { x = 0, y = 0, sx = S, banded = true, topY = -14 * S, split = 40 } end
local K, tops = X.kit, {}
local foeBox = Bu.state().boxes[1]
local place0 = K.place
local box1 = V.box
K.place = function(g, x, y, sc, t) tops.y, tops.s = y, sc return place0(g, x, y, sc, t) end
V.box = function(m, t) if m == foeBox then tops[1], tops[2] = tops.y, tops.s end return box1(m, t) end
frames(1)
K.place, V.box = place0, box1
T.check(tops[1] and tops[1] + (foe.y - 6.5) * tops[2] >= 0, "the foe's marks inside the window")
T.check(tops[2] < S, "the box a little smaller than the game's")
-- the player's UI scale: bigger or smaller, still in its own corner ; a phone held upright by its own
do
  local at = {}
  local size = { [0] = V.SIZE.mine, V.SIZE.foe }
  K.place = function(g, x, y, sc, t) at.x, at.y, at.s = x, y, sc return place0(g, x, y, sc, t) end
  V.box = function(m, t)
    local z = size[m.id]
    if z then at[m.id] = { at.x + m.x * at.s, at.y + m.y * at.s, z[1] * at.s, z[2] * at.s } end
    return box1(m, t)
  end
  local set0 = K.setScale
  local function shot(any, phone) K.setScale(any, phone) K.setScale = function() end frames(1) K.setScale = set0 return at[1], at[0] end
  Bu.state().deps.uiMap = nil
  local f0, m0 = shot("normal", "normal")
  local f1, m1 = shot("large", "small")
  local f2, m2 = shot("small", "large")
  K.place, V.box = place0, box1
  K.setScale("normal", "normal")
  T.check(math.abs(f1[3] / f0[3] - 1.16) < 0.001 and math.abs(m2[3] / m0[3] - 0.87) < 0.001, "UI Scale: Large and Small")
  T.check(math.abs(f1[1] - f0[1]) < 0.01 and math.abs(m1[1] + m1[3] - m0[1] - m0[3]) < 0.01 and math.abs(m2[2] + m2[4] - m0[2] - m0[4]) < 0.01,
    "in the corner it was")
  K.setScale("large", "small")
  T.check(K.panelScale({ width = 480, height = 1040 }) == 0.9 and K.panelScale({ width = 960, height = 640 }) == 1.16, "a phone's own when it's held upright")
  K.setScale("normal", "normal")
end
Bu.state().deps.uiMap = nil

-- ------- a battle another mod shows its own way (Papermon's Battle Scenes): left to it, then ours again
do
  local d = Bu.state().deps
  local scene0, there, claims, claim0 = d.scene, false, nil, d.claim
  d.scene = function() return there end
  d.claim = function(on) claims = on end
  local taken = true
  run.loader.hooks:wrap("battle.status_hud_visible", function(nxt, ...) local v = nxt(...) if taken then return false end return v end, 1000)
  T.check(frames(3), "the boxes hidden by a mod with no scene: as before")
  there = true
  own.panel = 0
  T.check(not frames(3), "its battle: nothing of ours")
  T.check(claims == false, "WoobleView's own words given back")
  taken = false
  T.check(frames(3), "a battle it leaves: ours")
  d.scene, d.claim = scene0, claim0
  frames(2)
end

-- ------- the garbage, then a failure of ours
frames(200)
local best = 1e9
for _ = 1, 6 do
  collectgarbage() collectgarbage("stop")
  local g0 = collectgarbage("count")
  for _ = 1, 60 do clock = clock + 1 / 60 Ui.draw() Bu.frame(G, VP) end
  best = math.min(best, (collectgarbage("count") - g0) / 60)
  collectgarbage("restart")
end
T.check(best < 2.5, ("next to no garbage: %.2f KB a frame"):format(best))
-- (a level's stats: what went up, then what they are, the level over them)
do
  local SG = require("src.ui.game3.stat_growth")
  local function show() clock = clock + 1 / 60 Ui.draw() SG.draw() Bu.frame(G, VP) end
  local stats, seen = V.stats, {}
  V.stats = function(g, L, t) seen.g, seen.t = g, t return stats(g, L, t) end
  SG.open({ level = 25 }, { maxHp = 60, atk = 40, def = 30, spa = 41, spd = 32, spe = 50 }, { maxHp = 63, atk = 41, def = 32, spa = 41, spd = 33, spe = 52 }, noop)
  show()
  local g = seen.g
  T.check(g and g.lv == 25 and type(seen.t) == "number", "a level up: ours, its level")
  T.check(g and g[1].plus and g[1].n == 3 and g[4].n == 0 and g[1].c == "hp" and g[6].c == "spe", "what each went up by, in its colour")
  SG._page = 2
  show()
  T.check(g and not g[1].plus and g[1].n == 63, "then what they are")
  for _ = 1, 60 do show() end
  local least = 1e9
  for _ = 1, 6 do
    collectgarbage() collectgarbage("stop")
    local g0 = collectgarbage("count")
    for _ = 1, 60 do show() end
    least = math.min(least, (collectgarbage("count") - g0) / 60)
    collectgarbage("restart")
  end
  T.check(least < 2.5, ("next to no garbage: %.2f KB a frame"):format(least))
  V.stats = stats
  SG.close({ silent = true })
end
-- a menu's presses in our own sounds, everything else the game's ; the numbers' option ; a ball past the foe's box
do
  local Audio, Ids = require("src.core.game3.audio"), require("src.core.game3.se_ids")
  local slot = rawget(Audio, "__woobOsBattleSe")
  T.check(slot ~= nil, "the game's select sound asked about")
  local heard, through, down, menu = {}, 0, nil, true
  local orig = slot.orig
  slot.orig = function() through = through + 1 end
  local on = true
  local Bs = assert(loadfile("mods/woob_os/src/battle_sounds.lua"))()(require, { gen = 3, on = function() return on end,
    menu = function() return menu end, pressed = function(k) return down == k end, se = function(p) heard[#heard + 1] = p end })
  local was = slot.instead
  Bs.wrap()
  Audio.playSe(Ids.SE_SELECT)
  down = "a" Audio.playSe(Ids.SE_SELECT)
  down = "b" Audio.playSe(Ids.SE_SELECT)
  T.eq(table.concat(heard, " "), "ui.move ui.confirm ui.back", "a step, a choice, a way back: ours")
  T.eq(through, 0, "and not the game's on top")
  Audio.playSe(Ids.SE_EXP)
  menu = false Audio.playSe(Ids.SE_SELECT)
  menu, on = true, false Audio.playSe(Ids.SE_SELECT)
  T.check(through == 3 and #heard == 3, "another sound, no menu of ours, Menu Sounds off: the game's (" .. through .. ")")
  slot.instead, slot.orig = was, orig

-- ------- the DS games' themes: a box runs out to a point at the end facing its Pokemon, a message's box and a board's frame
-- take the keys' shape, and letters on pale paper are dark
do
  local K, G = X.kit, love.graphics
  local name0, new0, set0, canvas0 = K.themeName(), G.newShader, G.setShader, G.newCanvas
  local sent, made = {}, {}
  local function shaderOf(src)
    local sh = {}
    function sh:hasUniform(n) return src:find("%f[%w]" .. n .. "%f[%W]") ~= nil end
    function sh:send(n, v) sent[n] = sent[n] or {} local l = sent[n] l[#l + 1] = type(v) == "table" and { v[1], v[2], v[3], v[4] } or v end
    return sh
  end
  local cv = { setFilter = function() end, release = function() end, getWidth = function() return 8 end, getHeight = function() return 8 end }
  G.newShader = function(src) made[#made + 1] = src return shaderOf(src) end
  G.setShader, G.newCanvas = function() end, function() return cv end
  local drawn = {}
  local ok, err = pcall(function()
    local real = dofile("mods/woob_os/src/battle_words.lua")(K, { shaders = {} })
    local Wd = setmetatable({ draw = function(s, _, _, _, shade) drawn[#drawn + 1] = { s, shade } end, width = function(t, s) return #tostring(t) * s * 0.5 end,
      dpi = function() return 1 end, texel = function() return 1 end, onPaper = real.onPaper }, { __index = function() return function() return 0 end end })
    local at = {}
    local keys = { button = function(_, id, x, y, w, h) at[id] = { x, y, w, h, bow = at.bow } at.bow = nil end, bow = function(t, f, x, w) at.bow = { t, f, x, w } end,
      key = function() return 0, 1 end }
    setmetatable(keys, { __index = function() return function() end end })
    local boxes = {}
    local talk = { box = function(x, y, w, h) boxes[#boxes + 1] = { x, y, w, h } end, clear = function() end, flush = function() end }
    local Fx = dofile("mods/woob_os/src/battleui_shaders.lua")
    local view = dofile("mods/woob_os/src/apps/battleui_view.lua")(K, X.env, { words = Wd, keys = keys, dialogue = talk, shaders = Fx, log = function(f, ...) error(f:format(...)) end })
    local function box(foe) return { id = foe and 1 or 0, foe = foe, x = foe and 8 or 126, y = 40, name = "GEODUDE", lv = 12, hp = 30, max = 40, types = { 5 }, nTypes = 1, a = 1 } end
    local function show(m) sent, drawn, boxes = {}, {}, {} K.place(G, 0, 0, 3, 1) view.box(m, 1) end
    K.setTheme("heartGold")
    show(box(true))
    T.check(#boxes == 0 and sent.tail and sent.tail[1] > 10, "HeartGold: a foe's box runs out to the right, to its Pokemon")
    T.check(made[1]:find("#define JOHTO", 1, true) == 1, "in Johto's shape")
    T.check(drawn[1][1] == "GEODUDE" and drawn[1][2].halo ~= nil and drawn[1][2][1] < 60, "its name in dark letters")
    show(box(false))
    T.check(sent.tail[1] < -10, "ours to the left")
    local low = box(false)
    low.hp, low.cond, low.aim = 4, 3, true
    show(low)
    local all = #sent.tail >= 3
    for _, t in ipairs(sent.tail) do all = all and t == sent.tail[1] end
    T.check(all, "what it wears (low HP, a burn) follows the same edge")
    T.check(sent.aim[1] > 1.5, "a target: its line round all of that")
    K.setTheme("black")
    show(box(true))
    T.check(sent.tail[1] > 10 and made[#made]:find("#define UNOVA", 1, true) == 1 and drawn[1][2].halo == nil, "Black: the bolt's edge, light letters")
    K.setTheme("light")
    show(box(true))
    T.check(#boxes == 1 and sent.tail == nil and drawn[1][2].halo ~= nil, "Light: the box it was, its name in dark letters")
    for th, dark in pairs({ retro = true, dark = false, oled = false, retroDark = false }) do
      K.setTheme(th)
      show(box(true))
      T.check((drawn[1][2].halo ~= nil) == dark, th .. (dark and ": dark letters" or ": light ones"))
    end
    -- (a move's class: three marks unlike each other, drawn once a size, whole dots in the retro themes)
    do
      local image0, pic0, drawOf = love.image, G.newImage, G.draw
      local pics, put = {}, 0
      love.image = { newImageData = function(n)
        local d = { n = n, lit = 0, edge = 0, key = {} }
        function d:mapPixel(f) for y = 0, n - 1 do for x = 0, n - 1 do
          local r, _, _, a = f(x, y)
          if a > 0 and r > 0.9 then self.lit = self.lit + 1 self.key[#self.key + 1] = y * n + x elseif a > 0 then self.edge = self.edge + 1 end
        end end end
        return d
      end }
      G.newImage = function(d) pics[#pics + 1] = d return { setFilter = noop } end
      G.draw = function() put = put + 1 end
      local words = { dpi = function() return 1 end, texel = function() return 2 end, snap = function(v) return v end }
      local mark = dofile("mods/woob_os/src/class_mark.lua")(K, words)
      K.place(G, 0, 0, 4, 1)
      for _, th in ipairs({ "light", "retro" }) do
        K.setTheme(th)
        local from = #pics
        for _ = 1, 2 do for c = 0, 2 do mark.draw(c, 10, 10, 6, 1) end end
        T.eq(#pics - from, 3, th .. ": each painted once")
        local seen = {}
        for i = from + 1, #pics do
          local p = pics[i]
          T.check(p.lit > 10 and p.edge > 10, th .. ": a mark on a dark edge")
          seen[table.concat(p.key, " ")] = true
        end
        local n = 0 for _ in pairs(seen) do n = n + 1 end
        T.eq(n, 3, th .. ": none like another")
      end
      T.eq(put, 12, "drawn each time")
      mark.draw(nil, 10, 10, 6, 1)
      T.eq(put, 12, "no class: nothing")
      T.eq(mark.size(6), 4.5, "retro: as wide as its dots")
      love.image, G.newImage, G.draw = image0, pic0, drawOf
    end
    -- (every theme's boards, with a power-up to pick and two keys beside the moves)
    local moves = {}
    for i = 1, 4 do moves[i] = { name = "CUT", pp = "30/30", type = 0, eff = 2, effWord = "2x", class = (i - 1) % 3, power = i < 3 and "100" or nil, acc = "100%" } end
    local function board(m) at, boxes = {}, {} K.place(G, 0, 0, 3, 1) view.menu(m, 1) end
    local B = { kind = "moves", sel = 1, n = 4, moves = moves, a = 1, nExtras = 2, extras = { "A", "B" }, gim = { kind = "mega", n = 2 }, gimLines = { "MEGA" } }
    local C = { kind = "command", sel = 1, a = 1, labels = { "FIGHT", "BAG", "POKEMON", "RUN" }, ask = { "What?" }, askSize = 9, party = { "ok" } }
    for _, th in ipairs({ "light", "dark", "oled", "heartGold", "soulSilver", "black", "white", "retro", "retroDark" }) do
      K.setTheme(th)
      local fine, why = pcall(board, B)
      T.check(fine and at[11] and at[12] and at[6] and at[4], th .. ": the moves, the keys beside them and the power-up's (" .. tostring(why) .. ")")
      local curved = th == "heartGold" or th == "soulSilver"
      T.check((at[1].bow ~= nil) == curved and (at[11].bow ~= nil) == curved, th .. (curved and ": cut from the frame's curve" or ": as they were"))
    end
    K.setTheme("heartGold")
    board(C)
    local f, frame = at, boxes[2]
    T.check(f[1].bow[1] < 0 and f[1].bow[2] == 0 and f[2].bow[1] == f[1].bow[1] and f[2].bow[3] == f[1].bow[3], "FIGHT and BAG: one curve along their tops")
    T.check(f[3].bow[2] == -f[1].bow[1] and math.abs(f[3].bow[1]) < 0.01, "POKEMON and RUN: the same along their feet")
    T.check(f[1].bow[3] == frame[1] and f[1].bow[4] == frame[3] and -f[1].bow[1] == K.waist(frame[3], frame[4]), "the frame's own")
    T.check(f[1][1] - frame[1] > 3.9 and f[1][2] - frame[2] > 3.2, "the lit one's ring stays inside the frame")
    -- a message's box over a page, and a pane that isn't one
    local Lk = dofile("mods/woob_os/src/look.lua")(K, { words = Wd, shaders = dofile("mods/woob_os/src/dialogue_shaders.lua") })
    local ud = newproxy and newproxy(true)
    if ud then
      getmetatable(ud).__index = { send = function(_, n, v) sent[n] = sent[n] or {} local l = sent[n] l[#l + 1] = type(v) == "table" and { v[1], v[2], v[3], v[4] } or v end }
      G.newShader = function() return ud end
      local b = { 10, 10, 80, 40 }
      K.place(G, 0, 0, 3, 1)
      sent = {} Lk.pane(b, 6, 1)
      local pane, r0 = sent.form[1][4], sent.rad[1]
      sent = {} K.say(true) Lk.pane(b, 6, 1) K.say(false)
      T.check(pane == 0 and sent.form[1][4] > 0 and sent.rad[1] < r0, "a question's box: small corners and a waist ; a page's own pane keeps its round ones")
      T.check(K.saying() == false, "only that one")
    end
  end)
  G.newShader, G.setShader, G.newCanvas = new0, set0, canvas0
  K.setTheme(name0)
  T.check(ok, "the DS themes' boxes draw (" .. tostring(err) .. ")")
end

  local mo = run.loader.modOptions
  local o = mo.woob_os
  T.check(Bu.state().deps.numbers() == true, "the numbers on as it comes")
  o.battleNumbers = false
  frames(1)
  T.check(V.numbers == false, "Hit Numbers off: none")
  o.battleNumbers = nil
  local ball = Anim.stage().ball
  local x, vis, side = ball.x, ball.visible, ball.side
  frames(2)
  local foeBox, myBox = Bu.state().boxes[1], Bu.state().boxes[0]
  T.check(foeBox.a > 0.95, "the foe's box whole")
  ball.x, ball.visible, ball.side = 90, true, "enemy"
  frames(12)
  T.check(foeBox.a < 0.2 and myBox.a > 0.95, "a ball flying past: it clears, ours stays (" .. tostring(foeBox.a) .. ")")
  ball.x = 176
  frames(20)
  T.check(foeBox.a > 0.95, "the ball there: back")
  ball.x, ball.visible, ball.side = x, vis, side
end
-- ------- the last Ball (src/lastball.lua, its rules in lastball_test.lua): what this engine's battle answers
do
  local Lb, mo = X.lastBall, run.loader.modOptions.woob_os
  local Bag, Sp = require("src.core.game3.bag"), require("src.core.Input")
  local bag0, session0, mode0, party0, wild0 = Bag.new(), Ui._session, Ui._mode, st.playerParty, st.wild
  Bag.add(bag0, 1, 1) Bag.add(bag0, 3, 2) Bag.add(bag0, 4, 12)
  local session = { bag = bag0, party = st.playerParty, boxes = {}, vars = {}, flags = {} }
  Ui._session, Ui._mode, Ui._active = session, "menu", 0
  local function later() clock = clock + 1 return Lb.offer() end
  T.check(Lb ~= nil and not Lb.state().failed, "the last Ball: it's there")
  local o = later()
  T.check(o ~= nil and o.id == 3 and o.count == 2, "a wild battle's commands: the first Ball in the Bag, no Master Ball (" .. tostring(o and o.id) .. ")")
  frames(4)
  T.check(Bu.state().ask.ball == o, "its key among our commands")
  -- (a foe caught before has the caught mark, a Safari one the Balls left: both small Balls, drawn by the key's own view)
  for _, k in ipairs({ "caught", "balls" }) do
    local m, was = Bu.state().boxes[1], Bu.state().boxes[1][k]
    m[k] = k == "balls" and 30 or true
    local fine, err = pcall(V.box, m, clock)
    m[k] = was
    T.check(fine, "a box with its Ball (" .. k .. "): drawn (" .. tostring(err) .. ")")
  end
  local pressed = { wasPressed = function(_, k) return k == "select" end, isDown = function() return false end }
  T.check(Ui.handleInput(pressed) == true, "SELECT is ours")
  local c = Ui._pendingCommand
  T.check(c and c.kind == "bag" and c.itemId == 3 and Ui._mode == "none", "as the game's own Bag answers (" .. tostring(c and c.itemId) .. ")")
  T.check(rawget(require("src.ui.game3.bag_menu"), "show") ~= nil and Bag.get(bag0, 3) == 2, "the Bag's screen as it was, the Ball the game's to take")
  Ui._pendingCommand, Ui._mode = nil, "menu"
  run.loader.events:emit("battle.ball_thrown", { ball = "ITEM_POKE_BALL", ballId = 4 })
  o = later()
  T.check(o and o.id == 4 and o.count == 12, "the last one thrown after that (" .. tostring(o and o.id) .. ")")
  run.loader.events:emit("battle.ball_thrown", { ball = "ITEM_MASTER_BALL", ballId = 1 })
  T.check(later().id == 4, "a Master Ball isn't remembered")
  for _, k in ipairs({ "safari", "ghostBattle", "oldManTutorial", "pokedude", "link" }) do
    st[k] = true T.check(later() == nil, "none: " .. k) st[k] = nil
  end
  st.wild = false T.check(later() == nil, "none against a trainer") st.wild = wild0
  Ui._mode = "moves" T.check(later() == nil, "none on the moves") Ui._mode = "menu"
  st.double, st.battlers[3] = true, battler(3, mon(273, 9), 12)
  T.check(later() == nil, "none with two foes up")
  st.battlers[3].mon.hp = 0
  T.check(later() ~= nil, "one of them down: there")
  st.double, st.battlers[3] = nil, nil
  mo.lastBall = false T.check(later() == nil and Ui.handleInput(pressed) ~= nil and Ui._pendingCommand == nil, "off: none, and SELECT the game's") mo.lastBall = nil
  T.check(not Lb.state().failed, "nothing failed")
  Ui._session, Ui._mode, Ui._pendingCommand = session0, mode0, nil
  clock = clock + 1
end

local box0 = V.box
V.box = function() error("on purpose") end
frames(1)
V.box = box0
own.box, own.panel = 0, 0
frames(2)
T.check(Bu.state().failed and own.box == 4 and own.panel == 2, "ours failed: the game's own boxes back for good")
T.eq(Ui._mode, "moves", "and its mode")

T.finish("woob_os battle UI (" .. GAME .. ")")
