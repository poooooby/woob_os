-- Standalone: luajit mods/woob_os/tests/touchbattle_test.lua [game] (from the gen1recomp root; needs that cart
-- imported, Emerald by default).
--
-- The touch battle panel (src/battlepad.lua, src/apps/battlepad_view.lua, src/battle_words.lua): off unless turned on,
-- upright only, never with Kanto Gear (its options out of the list) or a battle that hides its own menu; its buttons
-- press the game's own menu (cursor and A / B), a quick second tap never losing the first, a finger slid off none;
-- a controller's directions go where they point on it; PP, no-PP moves, the type tags (Detailed, Limited by the
-- species met in earlier battles, Off), a double battle's targets, a question's answers; the bar's draw seeing no menu
-- open and the menu put back; next to no garbage. The faces have every letter the languages use.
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
local Bp, V, K, Sh = X._test.battlePad, X._test.battleView, X._test.kit, X._test.shell
T.check(Bp ~= nil and V ~= nil, "the panel's there")
local opts = run.loader.modOptions
opts.woob_os = opts.woob_os or {}
local o = opts.woob_os

local Ui, Battle = require("src.core.game3.battle.ui"), require("src.core.game3.battle")
local Choice = require("src.ui.game3.choice")
local Party, P = require("src.core.game3.party"), require("src.core.game3.pokemon")
local Commands = require("src.core.game3.battle.commands")
T.check(Ui.__woobOsPad and Ui.__woobOsPad.impl == Bp, "wrapped at game.ready, once")
local d0 = Ui.draw
Bp.wrap()
T.check(Ui.draw == d0, "wrapped again: the same wrap")

-- a battle as the engine keeps one, stood in
local s = { party = {}, name = "WOS", dex = { seen = {}, caught = {} }, bag = {} }
local function mon(n, lv, moves)
  local m = P.createMon and P.createMon(P.speciesFromNational(n), lv) or nil
  if not m then
    local list = { party = {} }
    Party.giveMon(list, P.speciesFromNational(n), lv)
    m = list.party[1]
  end
  m.moves, m.pp, m.maxPp = moves or { 33 }, {}, {}
  for i = 1, #m.moves do m.pp[i], m.maxPp[i] = 10, 20 end
  return m
end
local function battler(id, m, t1, t2)
  return { id = id, side = id % 2 == 0 and "player" or "enemy", mon = m, species = P.speciesOf(m), type1 = t1, type2 = t2 or t1 }
end
-- (Torchic -- Ember, Peck, Growl, Dig -- against Seedot, a Grass type)
local torchic = mon(255, 14, { 52, 64, 45, 91 })
local seedot = mon(273, 9)
s.party = { torchic, mon(25, 14), mon(129, 14) }
s.party[2].status1 = 8
s.party[3].hp = 0
local function battle()
  local b = { session = s, dex = s.dex, wild = true, playerParty = s.party, foeParty = { seedot }, absent = {} }
  b.player, b.enemy = battler(0, torchic, 10), battler(1, seedot, 12)
  b.battlers = { [0] = b.player, [1] = b.enemy }
  return b
end
local function start(b, mode)
  Ui._st, Ui._mode, Ui._headless, Ui._menuIndex, Ui._moveIndex, Ui._active = b, mode or "menu", nil, 1, 1, 0
  Ui._target, Ui._pendingCommand, Ui._swap, Ui._wally, Ui._queue = nil, nil, nil, nil, {}
  Battle._active, Battle._st = true, b
end
local VP = { width = 1080, height = 2400, gameX = 60, gameY = 880, gameWidth = 960, gameHeight = 640, scale = 4 }
local R = require("src.render.Renderer")
R.frameRects = function() return { uoy = 880, uvph = 640 } end
local function frames(n, vp)
  local up
  for _ = 1, n or 1 do
    clock = clock + 1 / 60
    up = Bp.frame(G, vp or VP, clock)
  end
  return up
end
-- the game's step: its battle hands its menu the buttons
local function step(key)
  local input = { wasPressed = function(_, k) return k == key end, isDown = function() return false end }
  Ui.handleInput(input)
end
local function down(id)
  local x, y = V.at(id)
  T.check(x ~= nil, "a button " .. id)
  return Bp.pointer({ phase = "pressed", id = 1, x = x, y = y }), x, y
end
local function tap(id)
  local _, x, y = down(id)
  frames(4)
  Bp.pointer({ phase = "released", id = 1, x = x, y = y })
  frames(12)
  step(nil)
end

-- ------- when it's up
start(battle())
T.check(not frames(2), "off unless turned on")
o.touchBattle = true
T.check(frames(40), "on: up")
o.modernUi = false
T.check(not frames(1), "Modern UI off: not up")
o.modernUi = nil
T.check(not frames(1, { width = 2400, height = 1080, gameX = 0, gameY = 0, gameWidth = 960, gameHeight = 640 }), "a wide screen: not up")
T.check(not frames(1, { width = 1080, height = 1640, gameX = 60, gameY = 880, gameWidth = 960, gameHeight = 640 }), "no room under the picture: not up")
local bottom = Ui.bottomUIVisible
Ui.bottomUIVisible = function() return false end
T.check(not frames(1), "a battle that hides its own menu: not up")
Ui.bottomUIVisible = bottom
Ui._mode = "bag"
T.check(not frames(1), "the game's own Bag: not up")
Ui._mode = "menu"
T.check(frames(60), "up again")
local m = Bp.state().m
T.eq(m.scene, "command", "the commands")
T.eq(m.labels[1] .. "|" .. m.labels[2] .. "|" .. m.labels[3] .. "|" .. m.labels[4], "FIGHT|BAG|POKÉMON|RUN", "its words")
T.check(m.mine[1] == "ok" and m.mine[2] == "hurt" and m.mine[3] == "out" and m.mine[4] == nil, "the party's balls")
T.check(m.foes == nil, "a wild battle: no balls for the foe")
for _, id in ipairs({ 1, 2, 3, 4 }) do
  local x, y = V.at(id)
  T.check(x and y > 1520 and y < 2400 and x > 0 and x < 1080, "button " .. id .. " under the picture")
end
T.check(Bp.pointer({ phase = "pressed", id = 5, x = 500, y = 900 }) == nil, "a touch on the battle: not the panel's")

-- ------- taps
tap(1)
T.eq(Ui._mode, "moves", "FIGHT: the game's move menu")
frames(50)
T.eq(m.scene, "moves", "the moves")
T.eq(m.nMoves, 4, "four")
T.check(m.moves[1].n == "Ember" and m.moves[1].t == 10 and m.moves[1].pp == "10/20", "Ember, Fire, its PP: " .. tostring(m.moves[1].n))
T.check(m.moves[1].class == 1 and m.moves[1].power == "40" and m.moves[1].acc == "100%", "special, 40, 100%: " .. tostring(m.moves[1].class))
tap(9)
T.eq(Ui._mode, "menu", "BACK: the commands")
frames(50)
-- (many frames drawn to one step of the game: the press waits for it)
do
  local _, x, y = down(1)
  Bp.pointer({ phase = "released", id = 1, x = x, y = y })
  for _ = 1, 90 do
    clock = clock + 1 / 500
    Bp.frame(G, VP, clock)
  end
  step(nil)
  T.eq(Ui._mode, "moves", "500 frames a second: the press still lands")
  frames(50)
  tap(9)
  frames(50)
end
-- (a finger slid off its button: nothing)
local _, x, y = down(1)
Bp.pointer({ phase = "moved", id = 1, x = x, y = 1530 })
Bp.pointer({ phase = "released", id = 1, x = x, y = 1530 })
frames(12)
step(nil)
T.eq(Ui._mode, "menu", "slid off FIGHT: nothing")
-- (a second tap before the first's press has been seen: the first still counts)
_, x, y = down(1)
Bp.pointer({ phase = "released", id = 1, x = x, y = y })
Bp.pointer({ phase = "pressed", id = 2, x = x, y = y })
step(nil)
T.eq(Ui._mode, "moves", "a quick second tap: the first one's carried out")
Bp.pointer({ phase = "cancelled", id = 2, x = x, y = y })
frames(50)
-- (a move with no PP: the game's own refusal)
local err0 = Commands.selectionError
local asked
Commands.selectionError = function(b, slot) asked = slot return nil end
tap(2)
Commands.selectionError = err0
T.eq(asked, 2, "a move: chosen in the game's menu")
T.check(Ui._pendingCommand and Ui._mode == "none", "the turn's on")
frames(3)
T.eq(m.scene, "wait", "the turn: the panel waits")

-- ------- a controller, or keys
start(battle())
frames(40)
step("down")
T.eq(Ui._menuIndex, 4, "Down from FIGHT: RUN, under it")
step("left")
T.eq(Ui._menuIndex, 2, "Left: BAG")
step("left")
T.eq(Ui._menuIndex, 2, "Left again: nowhere")
step("right")
step("right")
T.eq(Ui._menuIndex, 3, "Right twice: POKéMON")
step("up")
T.eq(Ui._menuIndex, 1, "Up: FIGHT")
frames(1)
T.check(m.focus, "its ring shown")
down(1)
frames(1)
T.check(not m.focus, "a finger: no ring")
Bp.pointer({ phase = "cancelled", id = 1, x = 0, y = 0 })

-- ------- how well a move does
o.touchMatchup = "detailed"
start(battle(), "moves")
frames(40)
T.eq(m.moves[1].k, 2, "Ember on Grass: 2")
T.eq(m.moves[2].k, 2, "Peck on Grass: 2")
T.eq(m.moves[3].k, nil, "Growl, a status move: nothing")
T.eq(m.moves[4].k, 0.5, "Dig on Grass: 0.5")
local b = battle()
b.enemy = battler(1, mon(46, 9), 6, 12)
b.battlers[1] = b.enemy
start(b, "moves")
frames(40)
T.eq(m.moves[1].k, 4, "Ember on Bug / Grass: 4")
T.eq(m.moves[4].k, 0.25, "Dig on it: 0.25")
b = battle()
b.enemy = battler(1, mon(278, 9), 11, 2)
b.battlers[1] = b.enemy
start(b, "moves")
frames(40)
T.eq(m.moves[4].k, 0, "Dig on Flying: 0")
b.ghostBattle = true
frames(40)
T.eq(m.moves[1].k, nil, "a ghost not made out: nothing")
o.touchMatchup = nil
-- (Limited: known by an earlier battle, or caught; the game marks a species seen as its battle starts)
Battle._active = false
frames(2)
s.dex.seen[P.speciesFromNational(293)] = true
local save = run.loader.modSave.woob_os
save.met = nil
s.dex.seen[P.speciesFromNational(273)] = true
start(battle(), "moves")
frames(40)
T.eq(m.eff, "limited", "Limited unless changed")
T.eq(m.moves[1].k, nil, "a species met for the first time: nothing said")
T.check(save.met and save.met[293] and not save.met[273], "the save's record: from its Pokédex, but for this one")
Battle._active = false
frames(2)
T.check(save.met[273], "the battle over: met")
start(battle(), "moves")
frames(40)
T.eq(m.moves[1].k, 2, "met again: Super effective")
save.met[273] = nil
s.dex.caught[P.speciesFromNational(273)] = true
Battle._active = false
frames(2)
save.met[273] = nil
start(battle(), "moves")
frames(40)
T.eq(m.moves[1].k, 2, "caught: known")

-- ------- a double battle
o.touchMatchup = "detailed"
b = battle()
b.double, b.wild = true, false
b.battlers[2] = battler(2, s.party[2], 13)
b.battlers[3] = battler(3, mon(278, 9), 11, 2)
b.foeParty = { seedot, b.battlers[3].mon }
start(b, "moves")
frames(40)
T.check(m.foes and m.foes[1] == "ok" and m.foes[2] == "ok" and not m.foes[3], "a trainer's balls")
T.eq(m.moves[1].k, nil, "a move that does unlike to each foe: no tag on it")
tap(1)
T.eq(Ui._mode, "target", "a move: whom to aim at")
frames(50)
T.eq(m.scene, "target", "the four")
T.check(m.targets[1].id == 3 and m.targets[2].id == 1 and m.targets[3].id == 0 and m.targets[4].id == 2, "as they stand")
T.check(m.targets[1].k == 0.5 and m.targets[2].k == 2, "Ember on each: 0.5, 2")
T.check(not m.targets[3].on and m.targets[4].on, "not itself; its partner")
T.eq(Ui._target.cursor, 1, "the game's first pick")
step("left")
T.eq(Ui._target.cursor, 3, "Left: the other foe")
step("down")
T.eq(Ui._target.cursor, 2, "Down, itself out: the partner")
step("up")
T.eq(Ui._target.cursor, 1, "Up: the foe over it")
tap(1)
T.check(Ui._pendingCommand and Ui._pendingCommand.target == 3, "tapped the far foe: aimed at it")
b.absent = {}
start(b)
Ui._active = 2
frames(40)
T.check(m.canBack and V.at(9) ~= nil, "the second one's turn: a way back")
tap(9)
T.check(Ui._pendingCommand and Ui._pendingCommand.kind == "cancel_partner", "back to the first one's")

-- ------- a question
start(battle(), "none")
frames(5)
local said
Choice.yesNo(function(yes) said = yes end, { style = "battle" })
frames(50)
T.eq(m.scene, "choice", "a question")
T.check(m.choices[1] == "YES" and m.choices[2] == "NO", "Yes and No")
local drawn = false
Ui.__woobOsPad.impl.onChoiceDraw(function() drawn = true end)
T.check(not drawn, "the game's own box isn't drawn over it")
tap(2)
T.eq(said, false, "No")

-- ------- the bar
start(battle())
frames(40)
local seen
Bp.onDraw(function()
  -- (another mod's wrap inside ours; then the game's own draw)
  seen = Ui._mode
  Ui.statusHUDVisible()
  seen = seen .. ">" .. Ui._mode
  Bp.onDim(function() seen = seen .. ">" .. Ui._mode end)
end)
T.eq(seen, "menu>none>menu", "the bar drawn with no menu open, the menu back straight after; other wraps see it")
Ui.statusHUDVisible()
T.eq(Ui._mode, "menu", "asked outside the draw: nothing hidden")
T.check(not pcall(Bp.onDraw, function() Ui.statusHUDVisible() error("x") end) and Ui._mode == "menu", "a draw that fails: the menu still back")
local b2 = battle()
b2.oldManTutorial = true
start(b2)
frames(5)
Bp.onDraw(function() Ui.statusHUDVisible() seen = Ui._mode end)
T.eq(seen, "menu", "the Old Man's lesson: the game's menu left to it")
T.eq(m.scene, "wait", "(the panel waiting)")

-- (another mod's moves in the Pokémon's place while the menu is drawn: a Z-Move, a Max Move)
o.touchMatchup = "detailed"
b2 = battle()
start(b2, "moves")
frames(40)
T.eq(m.moves[1].n, "Ember", "(its own move first)")
local function drawWith(moves)
  local keep = torchic.moves
  torchic.moves = moves or keep
  Bp.onDraw(function() Ui.statusHUDVisible() Bp.onDim(noop) end)
  torchic.moves = keep
end
drawWith({ 53, 64, 45, 91 })
frames(1)
T.eq(m.moves[1].n, "Flamethrower", "the one standing in for it")
frames(20)
T.eq(m.moves[1].n, "Flamethrower", "and it stays, the panel's own reading left out")
drawWith()
frames(1)
T.eq(m.moves[1].n, "Ember", "taken away: its own again")
b2.enemy = battler(1, mon(278, 9), 11, 2)
b2.battlers[1] = b2.enemy
clock = clock + 0.6
drawWith()
frames(1)
T.eq(m.moves[1].k, 0.5, "another foe sent out: the tags its")

-- ------- what a button press did: a move held changes places with the next one tapped (SELECT)
start(battle(), "moves")
frames(60)
T.eq(m.hold, "HOLD TO REORDER", "the hint")
down(1)
frames(32)
step(nil)
T.check(Ui._swap ~= nil and Ui._moveIndex == 1, "held: picked up, as SELECT does")
Bp.pointer({ phase = "released", id = 1, x = 0, y = 2000 })
frames(3)
T.check(m.from == 1 and m.hold == "TAP ITS NEW PLACE", "it stays down; where to")
tap(3)
frames(3)
T.check(torchic.moves[1] == 45 and torchic.moves[3] == 52 and Ui._swap == nil, "tapped: the two change places, their PP with them")
torchic.moves[1], torchic.moves[3] = 52, 45
start(battle(), "moves")
frames(60)
down(2)
frames(32)
step(nil)
frames(20)
tap(9)
T.check(Ui._swap == nil and Ui._mode == "moves" and torchic.moves[2] == 64, "BACK: put back where it was")
-- (START in a double battle: the HP as numbers)
b = battle()
b.double = true
b.battlers[2] = battler(2, s.party[2], 13)
start(b)
frames(60)
T.eq(m.aux, "HP", "a double battle: START's button")
local pressed
local game0 = { mods = run.loader, input = { sourcePress = function(_, k) pressed = k end, sourceRelease = noop } }
require("src.mods.Runtime").call("render.hud", noop, game0, VP)
tap(13)
T.eq(pressed, "start", "a real START")
start(battle())
frames(60)
T.eq(m.aux, nil, "a single one: none")

-- ------- the gimmicks: WoobleDex's button (its hub), then Galar Rising's own
do
  local at, on, drew, tapped = 1, nil, 0, 0
  local kinds = { "z", "tera" }
  local Ud = { card = function() if Ui._mode == "moves" then return on or kinds[at], on ~= nil, kinds[at] == "tera" and 11 or nil end end,
               offers = function() return 2 end, press = function() if on then on = nil else on = kinds[at] end return true end,
               cycle = function() at, on = 3 - at, nil return true end, hudDraw = function() drew = drew + 1 end,
               drawButton = function() drew = drew + 1 end, pointer = function() tapped = tapped + 1 return true end }
  rawset(Ui, "__ndxGimmickUi", { U = Ud })
  start(battle(), "moves")
  frames(60)
  T.check(m.gim.kind == "z" and not m.gim.on and m.gim.n == 2 and m.gimWord == "Z-POWER", "Z-Power to pick, another behind it")
  T.check(V.at(11) and V.at(12) and V.at(9), "its button, the next's, BACK")
  tap(11)
  frames(3)
  T.check(on == "z" and m.gim.on, "tapped: picked")
  T.eq(m.hold, nil, "(no reordering with its moves in place)")
  tap(11)
  frames(3)
  T.check(on == nil and not m.gim.on, "again: put back")
  tap(12)
  frames(3)
  T.check(m.gim.kind == "tera" and m.gim.type == 11 and m.gimWord == "TERA", "the next: Terastallization, its type's")
  Ud.hudDraw()
  Ud.drawButton()
  T.eq(drew, 0, "its own button isn't drawn too")
  T.eq(Ud.pointer(function() return false end, nil, {}), false, "nor tapped")
  start(battle())
  frames(60)
  Ud.hudDraw()
  T.eq(drew, 1, "off the moves: its own again")
  on = nil
  start(battle(), "moves")
  frames(60)
  Ui._swap = { cursor = 1 }
  frames(3)
  Ud.hudDraw()
  T.eq(drew, 1, "a move picked up: its own still away")
  Ui._swap = nil
  Ui._st.player.species = P.speciesFromNational(6)
  frames(40)
  T.eq(m.sp, P.speciesFromNational(6), "changed in the battle: FIGHT shows it so")
  rawset(Ui, "__ndxGimmickUi", nil)
  -- Galar Rising alone
  local picked, host = false, nil
  local loader = run.loader
  loader.mods.max_raids = { enabled = true, id = "max_raids", manifest = { id = "max_raids", version = "1.0.0" } }
  loader.exports.max_raids = { dynamaxButton = { api = 1, shown = function() return Ui._mode == "moves" end, picked = function() return picked end,
    toggle = function() picked = not picked return true end, host = function(f) host = f end } }
  loader.events:emit("game.ready", {})
  start(battle(), "moves")
  frames(60)
  T.check(m.gim.kind == "dynamax" and m.gim.n == 1 and V.at(12) == nil, "Dynamax, nothing to go on to")
  T.check(host and host() == true, "Galar Rising's own button told to stand back")
  tap(11)
  frames(3)
  T.check(picked and m.gim.on, "tapped: Dynamax picked")
  Ui._mode = "menu"
  frames(3)
  T.check(host() == false, "off the moves: its own")
  loader.mods.max_raids, loader.exports.max_raids = nil, nil
  loader.events:emit("game.ready", {})
end

-- ------- what's over it, and back
start(battle())
frames(60)
local _, hx, hy = down(1)
clock = clock + 2                     -- (the Bag opened by a controller, the finger let go over it)
frames(60)
T.check(Bp.state().press == nil, "back from under another screen: nothing held down")
tap(1)
T.eq(Ui._mode, "moves", "and it takes a press")
start(battle(), "none")
frames(60)
Ui._mode = "menu"
frames(1)
local bx, by = V.at(1)
Bp.pointer({ phase = "pressed", id = 1, x = bx, y = by })
Bp.pointer({ phase = "released", id = 1, x = bx, y = by })
frames(12)
step(nil)
T.eq(Ui._mode, "menu", "a last tap on the words as the commands come: not FIGHT")
frames(20)
tap(1)
frames(1)
tap(9)
T.eq(Ui._mode, "menu", "one menu to the next: a press at once is taken")
frames(20)
-- (another mod's share of the window: a tap goes by the game's own part)
Bp.pointer({ phase = "pressed", id = 1, x = bx + 500, y = by + 90, gameX = bx, gameY = by, insideGame = true })
frames(4)
Bp.pointer({ phase = "released", id = 1, x = bx + 500, y = by + 90, gameX = bx, gameY = by, insideGame = true })
frames(12)
step(nil)
T.eq(Ui._mode, "moves", "the game in a part of the window: tapped where it's drawn")
start(battle(), "none")
frames(5)
local long = {}
for i = 1, 9 do long[i] = "ROW " .. i end
Choice.multi(long, 0, noop)
T.check(not frames(1), "a list longer than the panel has buttons for: the touch pad instead")
Choice.active = false
local Evo = require("src.ui.game3.evolution_scene")
Evo.open = true
T.check(not frames(1), "the game's own evolution (B stops it): the touch pad instead")
Evo.open = false
T.check(frames(1), "then up again")

-- ------- OmniUI: its overlay hides the bar, and takes no touches
do
  local loader = run.loader
  local bottom0 = Ui.bottomUIVisible
  Ui.bottomUIVisible = function() return false end
  require("src.mods.Runtime").call("render.hud", noop, { mods = loader }, VP)
  T.check(not frames(1), "the bar hidden by some mod: not up")
  loader.mods.omni_ui = { enabled = true, id = "omni_ui", manifest = { id = "omni_ui", version = "1.0.0" } }
  loader.exports.omni_ui = {}
  loader.events:emit("game.ready", {})
  T.check(frames(1), "by OmniUI: up under its console")
  opts.omni_ui = { overlay = false }
  T.check(not frames(1), "its overlay off, the bar hidden by another: not up")
  opts.omni_ui = nil
  loader.mods.omni_ui, loader.exports.omni_ui = nil, nil
  loader.events:emit("game.ready", {})
  Ui.bottomUIVisible = bottom0
end
o.touchMatchup = nil

-- ------- the shell: the touch pad away under it, back after
do
  local TC = require("src.core.TouchControls")
  local on0 = TC.enabled
  TC.enabled = true
  start(battle())
  local game = { mods = run.loader }
  for _ = 1, 5 do clock = clock + 1 / 60 Sh.frame(game, VP) end
  T.check(Bp.isUp() and TC.enabled == false, "the touch pad's away while it's up")
  Battle._active = false
  for _ = 1, 3 do clock = clock + 1 / 60 Sh.frame(game, VP) end
  T.check(TC.enabled == true, "back with the battle over")
  -- a mod that puts the picture above the touch pad while it's there and at the window's foot when it isn't (WoobleView
  -- before 0.21.0): the panel up and the pad back in turn, every frame -- the player's flashing
  local rects0, vis0, draw0, press0 = R.frameRects, TC.visible, TC.draw, TC.touchpressed
  TC.visible = function(self) return TC.enabled == true end
  R.frameRects = function() return { uoy = TC.enabled and 880 or 1760, uvph = 640 } end
  for _ = 1, 120 do clock = clock + 1 / 60 Sh.frame(game, VP) end
  start(battle())
  local flips, was = 0, nil
  for i = 1, 240 do
    clock = clock + 1 / 60
    Sh.frame(game, VP)
    if was ~= nil and Bp.isUp() ~= was then flips = flips + 1 end
    was = Bp.isUp()
  end
  T.check(flips <= 4, "it doesn't flash: " .. flips .. " changes in four seconds")
  T.check(Bp.isUp(), "...up")
  T.check(TC.enabled == true and TC.draw ~= draw0 and TC.touchpressed ~= press0, "the touch pad left in its place, unseen and untouched")
  Battle._active = false
  for _ = 1, 3 do clock = clock + 1 / 60 Sh.frame(game, VP) end
  T.check(TC.draw == draw0 and TC.touchpressed == press0 and TC.enabled == true, "its drawing and its presses back after")
  R.frameRects, TC.visible = rects0, vis0
  TC.enabled = on0
end

-- ------- garbage: a drawn frame of each
start(battle(), "moves")
for _, sc in ipairs({ "menu", "moves" }) do
  Ui._mode = sc
  frames(400)
  local best = 1e9
  for _ = 1, 8 do
    collectgarbage("collect")
    collectgarbage("stop")
    local k0 = collectgarbage("count")
    -- (within one reading of its state, made twice a second)
    frames(20)
    best = math.min(best, (collectgarbage("count") - k0) / 20)
    collectgarbage("restart")
  end
  T.check(best < 1.0, string.format("%s: next to no garbage (%.2f KB a frame)", sc, best))
end
Battle._active = false
frames(2)

-- ------- the words: every language's, in the faces' letters (their tables of characters read from the files)
do
  local function u16(d, i) local a, c = d:byte(i, i + 1) return a * 256 + c end
  local function u32(d, i) return u16(d, i) * 65536 + u16(d, i + 2) end
  local function cmap(path)
    local f = assert(io.open("mods/woob_os/" .. path, "rb"), path)
    local d = f:read("*a")
    f:close()
    local at
    for i = 0, u16(d, 5) - 1 do if d:sub(13 + i * 16, 16 + i * 16) == "cmap" then at = u32(d, 21 + i * 16) + 1 end end
    local has = {}
    for i = 0, u16(d, at + 2) - 1 do
      local st = at + u32(d, at + 8 + i * 8)
      if u16(d, st) == 4 then
        local n = u16(d, st + 6) / 2
        for k = 0, n - 1 do
          local last, first = u16(d, st + 14 + k * 2), u16(d, st + 16 + n * 2 + k * 2)
          if first <= last and first ~= 0xffff then for c = first, last do has[c] = true end end
        end
      elseif u16(d, st) == 12 then
        for k = 0, u32(d, st + 12) - 1 do
          for c = u32(d, st + 16 + k * 12), u32(d, st + 20 + k * 12) do has[c] = true end
        end
      end
    end
    return has
  end
  local function code(ch)
    local a, c, e = ch:byte(1, 3)
    if a < 0x80 then return a elseif a < 0xE0 then return (a - 0xC0) * 64 + c - 0x80 end
    return (a - 0xE0) * 4096 + (c - 0x80) * 64 + e - 0x80
  end
  local F = require and loadfile("mods/woob_os/src/battle_words.lua")()(K, { shaders = {} }).FACES
  local set = {}
  for k, v in pairs(F) do if v.file then set[k] = cmap(v.file) end end   -- (the engine's own face is not in the mod)
  for _, l in ipairs({ "en", "de", "es", "fr", "it", "ja", "nb", "pt-br" }) do
    local words = dofile("mods/woob_os/lang/" .. l .. ".lua").strings
    local miss = {}
    for key, w in pairs(words) do
      if key:find("^touch%.") or key:find("^type%.") or key == "hint.back" then
        for ch in (w .. K.upper(w)):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
          local jp = l == "ja"
          if ch ~= " " and not (set[jp and "kana" or "latin"][code(ch)] and set[jp and "pixelKana" or "pixel"][code(ch)]) then miss[#miss + 1] = ch end
        end
      end
    end
    T.eq(#miss, 0, l .. ": every letter in both faces " .. table.concat(miss, " "))
  end
end

-- ------- WoobleView told which rows are the panel's, whatever Pokémon is out
do
  local loader, row, n = run.loader, nil, 0
  loader.mods["gen3-hd-sprites"] = { enabled = true, id = "gen3-hd-sprites", manifest = { id = "gen3-hd-sprites", version = "1.0.0" } }
  loader.exports["gen3-hd-sprites"] = { reserveBottom = function(who, y) T.eq(who, "woob_os", "by its name") row, n = y, n + 1 end }
  loader.events:emit("game.ready", {})
  start(battle())
  frames(1)
  T.check(row and 2400 - row >= 0.30 * 1080 and 2400 - row <= 0.75 * 1080, "a phone: its rows kept " .. tostring(row))
  frames(1, { width = 1080, height = 1920, gameX = 0, gameY = 0, gameWidth = 1080, gameHeight = 720, scale = 4 })
  T.check(row and 1920 - row >= 0.45 * 1080, "16:9: kept " .. tostring(row))
  frames(1, { width = 1080, height = 1440, gameX = 0, gameY = 0, gameWidth = 1080, gameHeight = 720, scale = 4 })
  T.check(row and 1440 - row >= 0.30 * 1080, "4:3: kept " .. tostring(row))
  frames(1, { width = 1920, height = 1080, gameX = 0, gameY = 0, gameWidth = 1620, gameHeight = 1080, scale = 4 })
  T.eq(row, nil, "sideways: let go")
  frames(1)
  Ui._mode = "bag"
  frames(1)
  T.check(row ~= nil, "under the Bag: still kept, no jump coming back")
  Battle._active = false
  frames(1)
  T.eq(row, nil, "the battle over: let go")
  local was = n
  frames(3)
  T.eq(n, was, "...once")
  loader.mods["gen3-hd-sprites"], loader.exports["gen3-hd-sprites"] = nil, nil
  loader.events:emit("game.ready", {})
end

-- ------- a gimmick's scene over the whole window: the panel drawn once more round it all, and its tap is A
do
  local loader, on, draws = run.loader, false, 0
  loader.mods.max_raids = { enabled = true, id = "max_raids", manifest = { id = "max_raids", version = "1.0.0" } }
  loader.exports.max_raids = { _test = { dmaxUi = { sceneOn = function() return on end } } }
  loader.events:emit("game.ready", {})
  local chain = function() return #(loader.hooks.chains["render.hud"] or {}) end
  local n0, draw0 = chain(), V.draw
  V.draw = function(...) draws = draws + 1 return draw0(...) end
  local Runtime = require("src.mods.Runtime")
  local function hud() Runtime.call("render.hud", noop, { mods = loader }, VP) end
  start(battle(), "none")
  frames(2)
  Bp.onDraw(noop)
  T.eq(chain(), n0, "no scene: nothing more hooked")
  on = true
  Bp.onDraw(noop)
  T.eq(chain(), n0 + 1, "a scene: the panel's own place outside the rest")
  draws = 0
  frames(1)
  T.eq(draws, 0, "...not drawn in its usual one")
  hud()
  T.eq(draws, 1, "...once, over the scene")
  T.check(Bp.state().m.cut and Bp.state().m.waiting, "its word is Skip")
  on = false
  clock = clock + 1
  frames(1)
  hud()
  T.eq(chain(), n0, "the scene and the black after it over: the hook let go")
  draws = 0
  frames(1)
  T.eq(draws, 1, "drawn in its own place again")
  T.check(not Bp.state().m.cut, "...the word gone")
  V.draw = draw0
  Battle._active = false
  loader.mods.max_raids, loader.exports.max_raids = nil, nil
  loader.events:emit("game.ready", {})
end

-- ------- HeartGold / SoulSilver's keys: FIGHT's foot and the row under it on one wave, a waist on the moves, BACK plain
do
  local K, G = X._test.kit, love.graphics
  local name0, new0, set0 = K.themeName(), G.newShader, G.setShader
  local bows, rects = {}, {}
  local sh = { send = function(_, k, v)
    if k == "bow" then bows[#bows + 1] = { v[1], v[2], v[3], v[4] } elseif k == "rect" then rects[#rects + 1] = { v[1], v[2], v[3], v[4] } end
  end }
  local Wd = setmetatable({ draw = function() end, width = function(t, s) return #tostring(t) * s * 0.5 end, dpi = function() return 1 end,
    texel = function() return 1 end, fit = function(s) return s end, ready = function() return true end }, { __index = function() return function() return 0 end end })
  local canvas0 = G.newCanvas
  local cv = { setFilter = function() end, release = function() end, getWidth = function() return 8 end, getHeight = function() return 8 end }
  G.newShader, G.setShader, G.newCanvas = function() return sh end, function() end, function() return cv end
  local ok, err = pcall(function()
    local view = dofile("mods/woob_os/src/apps/battlepad_view.lua")(K, {}, { words = Wd, shaders = { GLASS_JOHTO = "", GLASS_UNOVA = "", GLASS = "" }, log = function() end })
    local vp, area = { width = 540, height = 1170 }, { 0, 780, 540, 380 }
    local m = { scene = "command", sel = 1, focus = false, pressK = 0, enter = 1, c1 = { 200, 90, 40 }, c2 = { 90, 90, 160 }, mine = { "ok" },
      labels = { "FIGHT", "BAG", "POKEMON", "RUN" }, moves = {}, nMoves = 0, targets = {}, back = "BACK", effWords = {}, eff = "off" }
    local function shot() bows, rects = {}, {} view.draw(G, vp, area, m, 1) return #bows end
    K.setTheme("heartGold")
    T.eq(shot(), 4, "HeartGold's four commands")
    local f, bag, run_, mon = bows[1], bows[2], bows[3], bows[4]
    T.check(f[3] == 0 and f[4] > 0, "FIGHT: its top level, its foot up in the middle")
    T.check(bag[1] == f[1] and run_[1] == f[1] and mon[1] == f[1] and bag[2] == f[2] and bag[3] == f[4] and run_[3] == f[4] and mon[3] == f[4],
      "the row under it: its tops on the same wave")
    T.check(rects[3][2] == rects[2][2] and rects[3][4] == rects[2][4], "RUN as tall as the others, at the wave's top")
    m.scene, m.nMoves = "moves", 4
    for i = 1, 4 do m.moves[i] = { n = "Tackle", t = 1, tn = "NORMAL", pp = "35/35", k = nil } end
    T.eq(shot(), 5, "four moves and BACK")
    local mv, rc, bk = bows[2], rects[2], bows[5]
    T.check(mv[3] < 0 and mv[4] == -mv[3] and mv[4] < rc[4] * 0.06 and math.abs(mv[1] - (rc[1] + rc[3] / 2)) < 0.01,
      "a move: drawn in a little at its own waist")
    T.check(bk[3] == 0 and bk[4] == 0, "BACK: a plain rounded rectangle")
    K.setTheme("white")
    T.eq(shot(), 0, "no curves in another theme")
  end)
  G.newShader, G.setShader, G.newCanvas = new0, set0, canvas0
  K.setTheme(name0)
  T.check(ok, "the curved keys draw (" .. tostring(err) .. ")")
end

-- ------- Kanto Gear on: neither the panel nor its options
do
  local rows = run.loader.optionSchemas.woob_os
  local has = false
  for _, r in ipairs(rows or dofile("mods/woob_os/options.lua")) do if r.key == "touchBattle" then has = true end end
  T.check(has, "its option there without Kanto Gear")
  T.check(X._test.env.touchBattle() == true, "(offered in Settings)")
  local loader = run.loader
  loader.mods.kanto_gear = { enabled = true, id = "kanto_gear", manifest = { id = "kanto_gear", version = "1.0.0" } }
  loader.exports.kanto_gear = {}
  loader.events:emit("game.ready", {})
  T.check(X._test.env.touchBattle() == false, "with Kanto Gear: not offered in Settings")
  local after, n = loader.optionSchemas.woob_os, 0
  T.check(type(after) == "table" and #after > 20, "the other options kept")
  for _, r in ipairs(after or {}) do if r.key == "touchBattle" then n = n + 1 end end
  T.eq(n, 0, "its option out of the list")
  T.check(Ui.draw == d0, "ready again: the same wraps")
  o.touchBattle = true
  start(battle())
  T.check(not frames(5), "turned on before Kanto Gear came: still not up")
  Battle._active = false
  loader.mods.kanto_gear, loader.exports.kanto_gear = nil, nil
end

T.finish("woob_os touch battle (" .. GAME .. ")")
