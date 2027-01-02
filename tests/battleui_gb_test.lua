-- Standalone: luajit mods/woob_os/tests/battleui_gb_test.lua [red|blue|yellow|gold|silver|crystal] (from the gen1recomp
-- root; needs that cart imported, Crystal by default).
--
-- The Game Boy games' battles in WoobOS's look (src/gb/battleui.lua): the engine's own battle made and run; off unless
-- turned on; the game's own boxes asked not to draw, and drawn again with it off, under another screen or after a failure;
-- what the boxes, commands and moves say; a hit's type, a level up that isn't a cure; taps; the garbage.
package.path = "./?.lua;./?/init.lua;" .. package.path
local T = require("tests.modkit")
local GAME = arg[1] or "crystal"
local GEN = (GAME == "red" or GAME == "blue" or GAME == "yellow") and 1 or 2

local clock = 100
local function noop() end
local fontOf = {}
local function newFont(px, size)
  if type(px) ~= "number" then px = size or 12 end
  local f = fontOf[px]
  if not f then
    f = { getWidth = function(_, s) return #tostring(s) * px * 0.55 end, getHeight = function() return px * 1.2 end,
          getWrap = function(_, s) return 0, { s } end, setFallbacks = noop }
    fontOf[px] = f
  end
  return f
end
love = require("tests.love_stub")
local function image() return { getWidth = function() return 56 end, getHeight = function() return 56 end, getDimensions = function() return 56, 56 end, setFilter = noop } end
local G = setmetatable({ newFont = newFont, getFont = function() return newFont(12) end,
                         newImage = image, newMesh = function() error("no meshes headless") end, newCanvas = function() error("no canvases headless") end },
                       { __index = function() return noop end })
love.graphics = G
-- (each reading a hair later than the last, as a real clock's are)
love.timer = { getTime = function() clock = clock + 1e-6 return clock end }

local data
require("src.core.GameVersion").set(GAME)
if GEN == 2 then
  local function lua(n) return assert(loadfile(GAME .. "/data/generated/" .. n .. ".lua"))() end
  data = { pokemon = lua("pokemon"), items = lua("items"), moves = lua("moves"), type_chart = lua("type_chart"), gen2Pokedex = lua("pokedex"),
           gen2Landmarks = lua("landmarks"), gen2Maps = lua("maps"), gen2Encounters = lua("encounters"), gen2Marts = lua("marts"),
           gen2Icons = lua("icons"), gen2Tilesets = lua("tilesets"), gen2Palettes = lua("palettes"), text = lua("rom_text"),
           gen2EventTables = lua("events"), gen2Constants = lua("constants"), gen2Scripts = lua("scripts"), gen2Text = lua("text"), audio = { sfx = {} } }
else
  data = require("src.core.Data")
  if not data.text_pointers then data:load() end
  -- (the engine's own data folder may be older than the cart's: the battle's words from the cart)
  for k, v in pairs(assert(loadfile(GAME .. "/data/generated/text.lua"))()) do if data.text[k] == nil then data.text[k] = v end end
end

local FsIo, SS = require("tests.fs_io"), require("src.core.SaveSerializer")
local inner = FsIo.new(".")
local fs = setmetatable({ write = function() return true end }, { __index = inner })
function fs.read(p)
  local body = inner.read(p)
  if p ~= "options.lua" or type(body) ~= "string" then return body end
  local t = SS.decode(body)
  if type(t) ~= "table" then return body end
  t.mods, t.modsByVersion = t.mods or {}, t.modsByVersion or {}
  t.mods.woob_os = true
  t.modsByVersion[GAME] = t.modsByVersion[GAME] or {}
  for _, b in pairs(t.modsByVersion) do if type(b) == "table" then b.woob_os = true end end
  return SS.encode(t)
end
function fs.load(p)
  if p ~= "options.lua" then return inner.load(p) end
  local body = fs.read(p)
  if not body then return nil, "none" end
  return (loadstring or load)(body, "@options.lua")
end
function fs.getInfo(p) if p == "mods" then return { type = "directory" } end return inner.getInfo(p) end
function fs.getDirectoryItems(p) if p == "mods" then return { "woob_os" } end return inner.getDirectoryItems(p) end

local run = T.sdk.loadMods({ "mods/woob_os" }, { generation = GEN, data = data, fs = fs })
T.eq(#run.errors, 0, "loads clean on " .. GAME .. " (" .. tostring(run.errors[1]) .. ")")
local X = run.loader.exports.woob_os._test
-- (an update's notice stays out of the way)
if X and X.env.notice then X.env.notice.WAIT = math.huge end
X.settings.cache = { read = function() return nil end, write = noop }
local Bu, V = X.battleUi, X.battleUiView
T.check(Bu ~= nil and V ~= nil, "it's there")

local stack = setmetatable({}, { __index = require("src.core.StateStack") })
stack:init()
local save = GEN == 2 and require("src.core.gen2.Save").newGame() or require("src.core.SaveData").newGame()
local down = {}
local input = { wasPressed = function(_, k) return down[k] == true end, isDown = function() return false end, pressQueue = {}, state = {} }
local game = { data = data, save = save, stack = stack, input = input, phase = "play", mods = run.loader, options = save.options or {} }
local world = { acceptsMenuInput = function() return true end, events = { get = function() return false end }, playSfxNamed = noop }
if GEN == 2 then game.world = world else
  game.overworld = setmetatable({ isOverworld = true, player = {}, update = noop, draw = noop }, { __index = require("src.world.OverworldController") })
  stack.states[1] = game.overworld
end
run.loader.events:emit("game.ready", { game = game })
local rows = {}
for _, r in ipairs(run.loader.optionSchemas.woob_os) do rows[r.key] = r end
T.check(rows.battleUi and rows.touchMatchup and rows.touchMatchup and rows.touchMatchup.visible_if.key == "modernUi" and not rows.touchBattle and not rows.fieldCalls, "its options under Modern UI, the GBA games' left out")
local opts = run.loader.modOptions
opts.woob_os = opts.woob_os or {}
local o = opts.woob_os
o.modernUi, o.battleUi, o.touchMatchup = true, nil, "detailed"

-- ------- the engine's own battle
local function mon(sp, lv)
  if GEN == 2 then return require("src.battle.gen2.Mon").new(data, sp, lv) end
  return require("src.pokemon.Pokemon").new(data, sp, lv, math.random)
end
save.party = { mon("CHARMELEON", 24), mon("PIDGEY", 11), mon("PIKACHU", 10) }
local lead, foe = save.party[1], mon("SQUIRTLE", 20)
lead.moves = {}
for i, id in ipairs({ "EMBER", "THUNDERBOLT", "TOXIC", "SWORDS_DANCE" }) do
  lead.moves[i] = { id = id, pp = data.moves[id].pp, maxPp = GEN == 2 and data.moves[id].pp or nil, ppUps = 0 }
end
save.party[2].hp = 0
local b
if GEN == 2 then
  local bt = require("src.battle.gen2.Battle").new({ data = data, party = save.party, wild = foe, save = save })
  b = require("src.ui.gen2.BattleState").new(game, { battle = bt, save = save })
  b.screenId = "Gen2BattleState" -- (as the screen registry names it)
else
  b = require("src.battle.BattleState").newWild(game, "SQUIRTLE", 20)
  foe = b.enemy.mon
end
stack.states[#stack.states + 1] = b
local VP = { width = 640, height = 576, gameX = 0, gameY = 0, gameWidth = 640, gameHeight = 576, scale = 4 }
require("src.render.Renderer").frameRects = function() return { uox = 0, uoy = 0, Ux = 4 } end
local hud, foot
local function draw()
  hud, foot = b:statusHUDVisible(), b:bottomUIVisible()
  clock = clock + 1 / 60
  return Bu.frame(G, VP)
end
local function draws(n) local up for _ = 1, n or 1 do up = draw() end return up end
T.check(not draws(3) and hud ~= false, "off unless turned on: the game's own")
-- (a ball thrown: the foe's box clears while it flies past, ours stays)
local function ballTest()
  local was = { b.animPlaying, b.animName, b.anim }
  local foeBox, myBox = Bu.state().boxes[1], Bu.state().boxes[0]
  draws(20)
  T.check(foeBox.a > 0.95, "the foe's box whole (" .. tostring(foeBox.a) .. ")")
  if GEN == 1 then b.animPlaying, b.animName = true, "TOSS_ANIM" else b.anim = setmetatable({ animId = "ANIM_THROW_POKE_BALL" }, { __index = function() return noop end }) end
  draws(12)
  T.check(foeBox.a < 0.2 and myBox.a > 0.95, "a ball flying past: it clears, ours stays (" .. tostring(foeBox.a) .. ")")
  b.animPlaying, b.animName, b.anim = was[1], was[2], was[3]
  draws(20)
  T.check(foeBox.a > 0.95, "and back")
end
o.battleUi = true
clock = clock + 3

-- at its menu, everything there
for _, k in ipairs({ "introSlide", "introBalls", "showEnemyBalls", "showEnemyTrainer", "enemySendingOut", "enemyHudPending", "showPlayerBack" }) do b[k] = nil end
b.showEnemyHud, b.showPlayerHud, b.message, b.queue = true, true, nil, {}
b.phase, b.menuIndex, b.moveIndex = "menu", 1, 1
if b.ballRows then b.ballRows = {} end
T.check(draws(40), "on: ours")
T.check(hud == false and foot == false, "the game's own boxes and foot not drawn")
local s = Bu.state()
T.check(not s.failed, "nothing failed")
ballTest()
T.check(not Bu.state().failed, "nor then")
local me, it = s.boxes[0], s.boxes[1]
T.check(me.name == "Charmeleon" and me.lv == 24 and it.name == "Squirtle" and it.lv == 20, "the names, the levels (" .. tostring(me.name) .. ", " .. tostring(it.name) .. ")")
T.check(me.types[1] == 10 and it.types[1] == 11, "the types, by the windows' numbers")
T.eq(s.panel, "command", "the commands")
T.eq(table.concat(s.ask.labels, "|"), "FIGHT|POKÉMON|BAG|RUN", "their words, in the game's order")
T.check(s.ask.party[1] == "ok" and s.ask.party[2] == "out" and not s.ask.party[4], "POKéMON: how the party is")

-- ------- over it: not ours
stack.states[#stack.states + 1] = { update = noop, draw = noop }
draw()
T.check(hud ~= false, "another screen over the battle: the game's own")
stack.states[#stack.states] = nil
draws(2)
T.check(hud == false, "gone: ours")
o.modernUi = false
clock = clock + 3
draws(2)
T.check(hud ~= false, "Modern UI off: the game's own")
o.modernUi = true
clock = clock + 3
draws(30)

-- ------- taps, the moves
local function tap(id)
  local x, y = V.at(id)
  T.check(x and x > 0 and x < 640 and y > 96 * 4 and y < 144 * 4, "key " .. id .. " under the picture")
  Bu.pointer({ phase = "pressed", id = 1, x = x, y = y })
  draws(3)
  Bu.pointer({ phase = "released", id = 1, x = x, y = y })
  draws(16)
end
tap(3)
T.eq(b.menuIndex, 3, "a tap on BAG: the game's own cursor there")
b.phase = GEN == 2 and "moves" or "moveSelect"
draws(20)
s = Bu.state()
T.check(s.panel == "moves" and s.ask.n == 4 and s.ask.moves[1].name == "Ember" and s.ask.moves[1].pp == "PP 25/25", "the moves, their PP")
do
  -- (what each is: its class, its power, its accuracy, as the cart has them)
  local fire = s.ask.moves[1]
  T.check(fire.class == 1 and fire.power == "40" and fire.acc == "100%", "Ember: special, 40, 100%")
  for i, mv in ipairs(GEN == 2 and b.battle.player.moves or b.player.mon.moves) do
    local v, def = s.ask.moves[i], data.moves[mv.id]
    if (def.power or 0) == 0 then T.check(v.class == 2 and v.power == nil, v.name .. ": a status move, no power")
    else T.check(v.class ~= 2 and v.power == (def.power > 1 and tostring(def.power) or "—"), v.name .. ": its power") end
  end
  -- (WoobleDex's Move Split on: the move's own class)
  local deps, class0 = Bu.state().deps, nil
  class0 = deps.class
  local asked
  deps.class = function(id, battle) asked = battle ~= nil and id or nil return "physical" end
  local mv = (GEN == 2 and b.battle.player.moves or b.player.mon.moves)[1]
  mv.pp = mv.pp - 1
  draws(2)
  T.check(fire.class == 0 and asked ~= nil, "Move Split's answer first")
  deps.class = class0
  mv.pp = mv.pp + 1
  draws(2)
  T.check(fire.class == 1, "and its type's without one")
end
T.check(s.ask.moves[1].eff == 0.5 and s.ask.moves[2].eff == 2 and s.ask.moves[4].eff == nil, "how well each does, the ones with no power aside")
T.check(Bu.grid(function() return "own" end, b) == true and Bu.grid(function() return "own" end, {}) == "own", "two by two for this battle alone")
tap(2)
T.eq(b.moveIndex, 2, "a tap on a move: the game's cursor there")
do
  local deps = Bu.state().deps
  local back0, tap0, sent = deps.back, deps.tap, {}
  deps.tap = function(btn) sent[#sent + 1] = btn end
  local word
  deps.back = function() return word end
  b.phase = GEN == 2 and "moves" or "moveSelect"
  draws(20)
  T.check(Bu.state().ask.back == nil and V.at(9) == nil, "a B to press: no Back key")
  word = "BACK"
  draws(3)
  T.check(V.at(9) ~= nil and V.at(9) < V.at(1), "only the screen: one left of the moves")
  tap(9)
  T.check(#sent == 1 and sent[1] == "b" and b.moveIndex == 2, "a tap on it: the game's own B")
  b.phase = "menu"
  draws(20)
  T.check(Bu.state().ask.back == nil, "none beside the commands")
  deps.back, deps.tap = back0, tap0
end

-- ------- a hit, a cure, a level up
local function setHp(m, id, v)
  if GEN == 2 then m.hp = v b.shownHp[id == 1 and "enemy" or "player"] = v
  else
    local who = id == 1 and b.enemy or b.player
    m.hp, who.shownHP = v, v
  end
end
b.phase = GEN == 2 and "resolving" or "messages"
draws(20)
local from = s.boxes[1].hp
Bu.on("battle.damage_dealt", { damage = 6, side = "enemy", target = { isPlayer = false }, move = { type = "FIRE" }, typeMult = 5, effectiveness = 5 })
setHp(foe, 1, from - 6)
draws(2)
T.check(it.hit and it.hit.fx == "fire" and it.hit.n == 6 and it.hit.word, "a Fire hit: flames, its number, its word")
T.check(it.hit.quake == 0 and it.hit.loud == (GEN == 1 and 0.3 or 0.4), "no quake for a weak one; the sound's length is this generation's")
draws(70)
T.check(not it.hit, "over after a moment")
setHp(foe, 1, from - 2)
draws(2)
T.check(it.heal and not it.hit and it.healN == 4, "HP back: its light, how much (" .. tostring(it.healN) .. ")")
draws(70)
lead.level = 25
if GEN == 2 then b.shownLevel, lead.maxHp = 25, (lead.maxHp or lead.stats.hp) + 3 end
if GEN == 1 then lead.stats.hp = lead.stats.hp + 3 end
setHp(lead, 0, lead.hp + 3)
draws(2)
T.check(me.level and not me.heal, "a level up: gold, not a cure")
T.check(not Bu.state().failed, "all drawn")

-- ------- generation 1's states over the battle: a text box of the game's, its list of moves to forget
if GEN == 1 then
  local box = require("src.render.TextBox").new(game, "But, CHARMELEON\ncan't learn more", noop, {})
  stack.states[#stack.states + 1] = box
  for _ = 1, 400 do box:update(1 / 60) end
  draws(3)
  s = Bu.state()
  T.check(hud == false and s.panel == "text" and s.m.shown > 0 and #s.m.text.lines == 2, "a text box over the battle: its words in ours")
  stack.states[#stack.states] = nil
  local learn = require("src.ui.MoveLearnMenu").new(game, lead, "RAGE", noop)
  setmetatable(learn, { __index = require("src.ui.MoveLearnMenu") }) -- (as src/gb/menus.lua hands it out)
  learn.selecting, learn.forgetPrompt = true, "Which move should\nbe forgotten?"
  stack.states[#stack.states + 1] = learn
  draws(20)
  s = Bu.state()
  T.check(hud == false and s.panel == "moves" and s.ask.moves[3].name == "Toxic" and s.ask.moves[1].eff == nil, "a move to forget: our keys")
  tap(3)
  T.eq(learn.index, 3, "a tap there: the game's own cursor")
  stack.states[#stack.states] = nil
end
-- ------- a mod with a battle scene of its own (Papermon's Battle Scenes, Crystal): it hears that the boxes are shown, so
-- its scene comes up ; what it has is left to it, the rest is ours
if GEN == 2 then
  local d, taken = Bu.state().deps, false
  local scene0 = d.scene
  d.scene = function() return true end
  run.loader.hooks:wrap("battle.status_hud_visible", function(nxt, ...) local v = nxt(...) if taken then return false end return v end, 1000)
  T.check(b:statusHUDVisible() == true, "asked by another mod: shown")
  local ask0, heard = b.statusHUDVisible, {}
  b.statusHUDVisible = function(...) local v = ask0(...) heard[#heard + 1] = v return v end
  pcall(b.drawEnemyHud, b) pcall(b.drawPlayerHud, b)
  T.check(#heard == 2 and heard[1] == false and heard[2] == false, "the game's own two draws: not drawn")
  T.check(b:bottomUIVisible() == false and Bu.frame(G, VP), "a battle it leaves: ours")
  taken = true
  T.check(b:bottomUIVisible() == true, "its battle: its own menus")
  T.check(not Bu.frame(G, VP), "and nothing of ours")
  b.statusHUDVisible = nil
  taken, d.scene = false, scene0
  T.check(draws(2), "without it: as before")
end
-- ------- a screen of ours over it: the boxes stay ours under it
do
  stack.states[#stack.states + 1] = X.host.noId({ update = noop, draw = noop })
  draws(2)
  T.check(hud == false, "a screen of WoobOS's over the battle: not the game's old boxes under it")
  for _ = 1, 60 do b:statusHUDVisible() end
  Bu.rest()
  draw()
  T.check(hud == false, "covered for long: still ours as it goes")
  stack.states[#stack.states] = nil
end

-- ------- the extended HUD: at the window's edges, whatever comes up over the battle
do
  local ext, tall, across = b.extendedHUD, VP.height, VP.width
  b.extendedHUD, VP.height, VP.width = function() return true end, 800, 900
  draws(2)
  local p = Bu.state().place
  local y, top, foot0 = p.y, p.top, p.bottom
  local _, ky = V.at(3)
  T.check(foot0 == 800 and top == 0 and (b.phase ~= "menu" or ky > 144 * p.s), "the foot down to the window's bottom, its keys larger")
  stack.states[#stack.states + 1] = require("src.ui.ChoiceBox").new(game, noop, {})
  draws(2)
  T.check(hud == false and p.y == y and p.top == top and p.bottom == foot0, "a question: nothing moves")
  stack.states[#stack.states] = nil
  local ph = b.phase
  b.phase = "stats-box"
  draws(2)
  T.check(p.y == y and p.top == top and p.bottom == foot0, "a level's stats: nothing moves")
  b.phase = ph
  b.extendedHUD, VP.height, VP.width = ext, tall, across
  draws(2)
end

-- (what makes something new at each asking is asked a few times a second: the renderer's measures, the caught mark)
do
  local R, BS = require("src.render.Renderer"), getmetatable(b).__index
  local rects, mark, nr, nm = R.frameRects, b.caughtMarkerVisible, 0, 0
  R.frameRects = function(...) nr = nr + 1 return rects(...) end
  b.caughtMarkerVisible = function(...) nm = nm + 1 return mark(...) end
  draws(60)
  T.check(nr <= 4 and nm <= 6, ("asked a few times a second: %d measures, %d marks"):format(nr, nm))
  T.check(nm >= 1, "and asked at all")
  if nr > 0 then
    local n0 = nr
    VP.width = VP.width + 40 draw() T.check(nr > n0, "a window of another size: measured at once") VP.width = VP.width - 40 draw()
  end
  R.frameRects, b.caughtMarkerVisible = rects, nil
  draws(2)
end

-- ------- the last Ball (src/lastball.lua, its rules in lastball_test.lua): what this engine's battle answers
do
  local Lb = X.lastBall
  local inv0, order0 = save.inventory, save.bagOrder
  save.inventory, save.bagOrder = { MASTER_BALL = 1, GREAT_BALL = 2, POKE_BALL = 12, POTION = 1 }, { "POTION", "MASTER_BALL", "GREAT_BALL", "POKE_BALL" }
  b.phase, b.menuIndex = "menu", 1
  local function later() clock = clock + 1 return Lb.offer() end
  T.check(Lb ~= nil and not Lb.state().failed, "the last Ball: it's there")
  local of = later()
  T.check(of ~= nil and of.id == "GREAT_BALL" and of.count == 2 and of.odds ~= nil, "a wild battle's commands: the first Ball in the Bag, no Master Ball (" .. tostring(of and of.id) .. ", " .. tostring(of and of.oddsText) .. ")")
  draws(3)
  T.check(Bu.state().ask.ball == of, "its key among our commands")
  run.loader.events:emit("battle.ball_thrown", { ball = "POKE_BALL" })
  T.check(later().id == "POKE_BALL", "the last one thrown after that")
  run.loader.events:emit("battle.ball_thrown", { ball = "MASTER_BALL" })
  T.check(later().id == "POKE_BALL", "a Master Ball isn't remembered")
  for _, k in ipairs(GEN == 1 and { "safari", "demo", "ghost" } or { "contest", "tutorial", "link" }) do
    local was = b[k] b[k] = true T.check(later() == nil, "none: " .. k) b[k] = was
  end
  if GEN == 1 then b.kind = "trainer" T.check(later() == nil, "none against a trainer") b.kind = "wild"
  else b.battle.wild = false T.check(later() == nil, "none against a trainer") b.battle.wild = true end
  b.phase = "moves" T.check(later() == nil, "none on the moves") b.phase = "menu"
  o.lastBall = false T.check(later() == nil, "off: none") o.lastBall = nil
  T.check(later() ~= nil, "on: there")
  local depth = #stack.states
  down.select = true
  b:update(1 / 60)
  down.select = nil
  T.check(b.phase ~= "menu" and #stack.states == depth, "SELECT: thrown, no Bag opened (" .. tostring(b.phase) .. ")")
  for _ = 1, 30 do b:update(1 / 60) end
  T.check((save.inventory.POKE_BALL or 0) == 11, "one fewer (" .. tostring(save.inventory.POKE_BALL) .. ")")
  T.check(not Lb.state().failed, "nothing failed")
  save.inventory, save.bagOrder = inv0, order0
end

-- ------- the garbage, then a failure of ours
b.phase = "menu"
draws(250)
local best = 1e9
for _ = 1, 6 do
  collectgarbage() collectgarbage("stop")
  local g0 = collectgarbage("count")
  for _ = 1, 60 do draw() end
  best = math.min(best, (collectgarbage("count") - g0) / 60)
  collectgarbage("restart")
end
T.check(best < 2.5, ("next to no garbage: %.2f KB a frame"):format(best))
io.write(("garbage: %.2f KB a frame\n"):format(best))
local box0 = V.box
V.box = function() error("on purpose") end
draw()
V.box = box0
T.check(Bu.state().failed, "a failure of ours")
draw()
T.check(hud ~= false and foot ~= false, "the game's own boxes back")
T.finish("woob_os battle ui (" .. GAME .. ")")
