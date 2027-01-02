-- Standalone: luajit mods/woob_os/tests/gb_test.lua [red|blue|yellow|gold|silver|crystal] (from the gen1recomp
-- root; needs that cart imported, Crystal by default).
--
-- WoobOS on the Game Boy games (src/gb/*.lua): the mod loads for Gen 1 / Gen 2; the PC takeover (Gen 2's
-- Pokémon Center and bedroom PCs through the screen registry, Gen 1's which-PC menu through
-- OverworldState:openPC and its bedroom PC) opens the desktop and hands the game its answer when it logs
-- off; WoobPad's START row; the field's free test.
package.path = "./?.lua;./?/init.lua;" .. package.path

local T = require("tests.modkit")
local GAME = arg[1] or "crystal"
local GEN = (GAME == "red" or GAME == "blue" or GAME == "yellow") and 1 or 2

local clock = 100
local function noop() end
local fontOf = {}
local function newFont(px, size)
  if type(px) ~= "number" then px = size or 12 end  -- (a face's file or its data, then its size)
  local f = fontOf[px]
  if not f then
    f = { getWidth = function(_, s) return #tostring(s) * px * 0.55 end, getHeight = function() return px * 1.2 end,
          getWrap = function(_, s) return 0, { s } end, setFallbacks = noop }
    fontOf[px] = f
  end
  return f
end
local G = setmetatable({ newFont = newFont, getFont = function() return newFont(12) end,
                         newMesh = function() error("no meshes headless") end,
                         newCanvas = function() error("no canvases headless") end },
                       { __index = function() return noop end })
love = require("tests.love_stub")
love.graphics = G
love.timer = { getTime = function() return clock end }

-- ------- the game's data, real
local data
if GEN == 2 then
  local function loadLua(rel) return assert(loadfile(GAME .. "/" .. rel))() end
  data = {
    pokemon = loadLua("data/generated/pokemon.lua"), items = loadLua("data/generated/items.lua"),
    moves = loadLua("data/generated/moves.lua"), type_chart = loadLua("data/generated/type_chart.lua"),
    gen2Pokedex = loadLua("data/generated/pokedex.lua"), gen2Landmarks = loadLua("data/generated/landmarks.lua"),
    gen2Maps = loadLua("data/generated/maps.lua"), gen2Encounters = loadLua("data/generated/encounters.lua"),
    gen2Marts = loadLua("data/generated/marts.lua"), gen2Icons = loadLua("data/generated/icons.lua"),
    gen2Tilesets = loadLua("data/generated/tilesets.lua"), gen2Palettes = loadLua("data/generated/palettes.lua"),
    -- (since the engine's 0.4.6 the Gen 2 screens read these from the cart, with no fallback: the ROM's
    -- lines, the event tables (Oak's ratings, the phone book), the constants)
    text = loadLua("data/generated/rom_text.lua"), gen2EventTables = loadLua("data/generated/events.lua"),
    gen2Constants = loadLua("data/generated/constants.lua"), gen2Scripts = loadLua("data/generated/scripts.lua"), gen2Text = loadLua("data/generated/text.lua"),
    audio = { sfx = {} },
  }
  require("src.core.GameVersion").set(GAME)
  -- (the engine's flags by name, bound from the cart's constants as the game binds them; the phone book and
  -- its calls' scripts from the cart's events, as the game fills them at load)
  pcall(require("src.core.gen2.EngineFlags").bind, data.gen2Constants.engineFlagOrder)
  local GPhone = require("src.core.gen2.Phone")
  pcall(GPhone.useRegistry, data)
  pcall(GPhone.useExtracted, data.gen2EventTables)
else
  require("src.core.GameVersion").set(GAME)
  local Data = require("src.core.Data")
  if not Data.text_pointers then Data:load() end
  data = Data
end

-- (the engine's options as they are, but WoobOS on for the game tested -- whatever mod profile the player has
-- active -- read so in memory; the file itself never touched)
local function testFs()
  local FsIo = require("tests.fs_io")
  local inner = FsIo.new(".")
  local fs = { root = inner.root }
  local SS = require("src.core.SaveSerializer")
  local function patched(body)
    if type(body) ~= "string" then return body end
    local t = SS.decode(body)
    if type(t) ~= "table" then return body end
    t.mods = type(t.mods) == "table" and t.mods or {}
    t.mods.woob_os = true
    t.modsByVersion = type(t.modsByVersion) == "table" and t.modsByVersion or {}
    t.modsByVersion[GAME] = type(t.modsByVersion[GAME]) == "table" and t.modsByVersion[GAME] or {}
    for _, b in pairs(t.modsByVersion) do if type(b) == "table" then b.woob_os = true end end
    return SS.encode(t)
  end
  function fs.read(path)
    if path == "options.lua" then return patched(inner.read(path)) end
    return inner.read(path)
  end
  function fs.write() return true end
  function fs.load(path)
    if path == "options.lua" then
      local body = fs.read(path)
      if not body then return nil, "no options.lua" end
      return (loadstring or load)(body, "@options.lua")
    end
    return inner.load(path)
  end
  function fs.getInfo(path)
    if path == "mods" then return { type = "directory" } end
    return inner.getInfo(path)
  end
  function fs.getDirectoryItems(path)
    if path == "mods" then return { "woob_os" } end
    return inner.getDirectoryItems(path)
  end
  return fs
end
local run = T.sdk.loadMods({ "mods/woob_os" }, { generation = GEN, data = data, fs = testFs() })
T.eq(#run.errors, 0, "loads clean on " .. GAME .. " (" .. tostring(run.errors[1]) .. ")")
local X = run.loader.exports.woob_os
-- (an update's notice stays out of the way)
if X and X._test and X._test.env.notice then X._test.env.notice.WAIT = math.huge end
do
  local No, keys = X._test.env.notice, {}
  for _, f in ipairs(No.features(No.NOTICES[1])) do keys[#keys + 1] = f.key end
  T.check(table.concat(keys, " ") == "theme modernMenus battleUi titleMenu", "the new look's notice: what this game has (" .. table.concat(keys, " ") .. ")")
end
-- (the PC's fade in from the field and the pad's slide take time: off here; desktop_test and pad_test check them)
if X and X._test and X._test.desktop and X._test.desktop.FADE then
  X._test.desktop.FADE.IN = 0
  if X._test.pad and X._test.pad.SLIDE then X._test.pad.SLIDE.IN, X._test.pad.SLIDE.OUT = 0, 0 end
end
T.check(X ~= nil and X._test ~= nil and X._test.host ~= nil, "the Game Boy wiring is made (src/gb/main.lua)")
if not (X and X._test and X._test.host) then return T.finish("woob_os gb (" .. GAME .. ")") end
local Sh, D, Wt, H, Settings = X._test.shell, X._test.desktop, X._test.watch, X._test.host, X._test.settings
Settings.cache = { read = function() return nil end, write = noop }
T.eq(H.gen, GEN, "the host's generation")
do
  -- (game.ready takes the GBA games' touch battle panel out of the options)
  run.loader.events:emit("game.ready", {})
  local rows, touch = run.loader.optionSchemas.woob_os, false
  for _, r in ipairs(rows or {}) do if r.key == "touchBattle" or r.key == "touchStart" or r.key == "dialogueBoxes" then touch = true end end
  T.check(type(rows) == "table" and #rows > 20 and not touch, "no touch battle panel in the options here")
end
T.eq(H.gameId(), GAME, "the game's id")

-- ------- a game: the real stack, a save, the input
local StateStack = require("src.core.StateStack")
local stack = setmetatable({}, { __index = StateStack })
stack:init()
local save
if GEN == 2 then
  save = require("src.core.gen2.Save").newGame()
else
  save = require("src.core.SaveData").newGame()
end
local pressedNow = {}
local input = {
  wasPressed = function(_, k) return pressedNow[k] == true end,
  isDown = function() return false end,
}
local accepts = true
local world = { acceptsMenuInput = function() return accepts end, events = { get = function() return false end },
                playSfxNamed = function() end }
local overworld = setmetatable({ isOverworld = true, player = {}, update = function() end, draw = function() end },
  { __index = require("src.world.OverworldController") })
local game = { data = data, save = save, stack = stack, input = input, phase = "play", mods = run.loader }
if GEN == 2 then game.world = world else game.overworld = overworld; table.insert(stack.states, overworld) end
run.loader.events:emit("game.ready", { game = game })

local VP = { width = 480, height = 432, gameX = 0, gameY = 0, gameWidth = 480, gameHeight = 432, scale = 3 }
local function frame(n)
  for _ = 1, n or 1 do
    clock = clock + 1 / 60
    stack:update(1 / 60)
    Sh.frame(game, VP)
    pressedNow = {}
  end
end
-- (the host's fade through black, a shop counter's: run through its steps at once)
local function unveil()
  local Tm = X._test.townmap
  for _ = 1, 6 do
    local st = Tm and Tm.isOpen() and Tm.state()
    local v = st and st.veil
    if not (v and v.phase and v.phase ~= "gone") then return end
    v.t = v.t - 10
    frame(1)
  end
end
local function press(k)
  pressedNow = { [k] = true }
  stack:update(1 / 60)
  pressedNow = {}
end
local function logOff()
  -- (the desktop's Log Off sheet, as its app does: ctx.logoff)
  local st = D.state()
  if st and st.ctx then st.ctx.logoff() end
end

-- ------- the free test
local base = #stack.states
T.check(H.free(game), "free in the field")
if GEN == 2 then
  accepts = false
  T.check(not H.free(game), "a script running: not free")
  accepts = true
else
  overworld.transitioning = true
  T.check(not H.free(game), "a warp: not free")
  overworld.transitioning = nil
end

-- ------- the PC
local Screens = require("src.ui.Screens")
if GEN == 2 then
  local closedWith
  local opts = { save = save, events = {}, onClose = function(changed)
    stack:pop()
    closedWith = changed == true
  end }
  local c = Screens.push(game, "Gen2CenterPcMenu", opts)
  T.check(type(c) == "table" and c.dopts ~= nil, "the Pokémon Center PC: ours (a carrier)")
  frame(2)
  T.check(D.isOpen(), "the desktop opens over it")
  T.check(H.has(Sh.LAYER_ID), "its layer on the game's stack")
  for _ = 1, 3 do frame() end
  logOff()
  T.check(not D.isOpen() and closedWith == false, "log off: the game's onClose(false)")
  T.eq(#stack.states, base, "the stack as it was")
  -- (the bedroom PC)
  local bedClosed = false
  local bedChanged
  Screens.push(game, "Gen2ItemPcMenu", { save = save, house = true, events = {}, onClose = function(changed)
    stack:pop()
    bedClosed, bedChanged = true, changed
  end })
  frame(2)
  T.check(D.isOpen() and D.state().ctx.mode == "bedroom", "the bedroom PC: ours, the bedroom's desktop")
  -- (Decorate: the game's menu over the desktop; a moved decoration answers `changed` at log off)
  if D.skipBoot then D.skipBoot() end
  frame(30)
  T.check(D.launchApp("decorate"), "Decorate opens")
  local deco = stack:top()
  T.check(type(deco) == "table" and deco.categories ~= nil and not D.isOpen(), "the game's decoration menu")
  if type(deco) == "table" and deco.finish then deco.changed = true; deco:finish() end
  frame(3)
  T.check(D.isOpen(), "the desktop back after it")
  logOff()
  T.check(bedClosed and bedChanged == true and #stack.states == base, "log off: the room reloads (changed)")
  -- (the Pokégear's phone, once the Pokégear has its card)
  save.engineFlags = save.engineFlags or {}
  local phoneApp = X._test.apps and X._test.apps.byId("phone")
  T.check(phoneApp and not phoneApp.available({ session = save }), "no Phone before the Pokégear's card")
  save.engineFlags[4], save.engineFlags[2] = true, true
  T.check(phoneApp and phoneApp.available({ session = save }), "the Phone with it")
  local optsP = { save = save, events = {}, onClose = function() stack:pop() end }
  Screens.push(game, "Gen2CenterPcMenu", optsP)
  frame(2)
  if D.skipBoot then D.skipBoot() end
  frame(30)
  -- (ours: the phone book from the save, a call the game's own -- here, with no map, out of service)
  local GPhone = require("src.core.gen2.Phone")
  pcall(GPhone.addContact, save, GPhone.PHONECONTACT_MOM)
  local Ph = X._test.env.phone
  local book = Ph and Ph.contacts(save) or {}
  T.check(#book >= 1 and book[1].name ~= "?" and book[1].canCall, "the phone book: " .. tostring(book[1] and book[1].name))
  local words, okCall = Ph.call(save, book[1])
  T.check(okCall and type(words) == "string" and words ~= "", "a call: the game's own answer (" .. tostring(words) .. ")")
  T.check(#Ph.recents() >= 1 and Ph.recents()[1].name == book[1].name, "logged in the recents")
  T.check(D.launchApp("phone"), "the Phone opens")
  frame(30)
  local PW = D.window()
  T.check(PW and PW.title == "Phone" and stack:top() ~= nil and not D.state().winFailed, "our Phone window, drawing")
  logOff()
  T.eq(#stack.states, base, "the stack as it was")
  -- (the Pokégear's screen: ours for Fly and the walls' map, the game's with the option off)
  local gearOn = true
  local Opt = run.loader.mods and run.loader.mods.woob_os
  local flyClosed, flown = false, nil
  local fly = Screens.build(game, "Gen2Pokegear", { save = save, fly = { { spawn = "SPAWN_NEW_BARK", landmark = "NEW_BARK_TOWN" } },
                                                     onFly = function(sp) flown = sp end,
                                                     onClose = function() flyClosed = true end })
  T.check(type(fly) == "table" and fly.open ~= nil and fly.update ~= nil, "Fly's Pokégear: ours (a carrier)")
  local town = Screens.build(game, "Gen2Pokegear", { save = save, townMap = true, onClose = noop })
  T.check(type(town) == "table" and town.open ~= nil, "the walls' Town Map: ours too")
  -- (the START menu's row: WoobPad in the Pokégear's place)
  local rows = { { id = "pokedex" }, { id = "pokemon" }, { id = "pack" }, { id = "pokegear" }, { id = "status" },
                 { id = "save" } }
  do
    local was = run.loader.modOptions.woob_os
    run.loader.modOptions.woob_os = { desktop = false }
    local alone = Sh.startRows({ { id = "pokedex" }, { id = "pokemon" }, { id = "pack" }, { id = "pokegear" }, { id = "save" } })
    T.check(alone[4].woobOs and not Sh.enabled() and X._test.env.screenOn(), "the Desktop option off: WoobPad's row stays")
    local map = Screens.build(game, "Gen2Pokegear", { save = save, fly = { { spawn = "SPAWN_NEW_BARK" } }, onClose = noop })
    T.check(type(map) == "table" and map.cancel == nil, "  Fly's map the game's own")
    run.loader.modOptions.woob_os = was
  end
  rows = Sh.startRows(rows)
  T.check(rows[4] and rows[4].woobOs and rows[4].onSelect ~= nil and rows[4].value == nil and #rows == 6,
          "START: WoobPad in the POKéGEAR row's place")
  -- (the WoobPad option off: the game's own POKéGEAR row and Pokégear from it; Fly's still ours)
  do
    local env = X._test.env
    local was = env.padOption
    env.padOption = function() return false end
    local plain = Sh.startRows({ { id = "pokedex" }, { id = "pokemon" }, { id = "pack" }, { id = "pokegear" },
                                 { id = "status" }, { id = "save" } })
    T.check(plain[4].id == "pokegear" and not plain[4].woobOs and #plain == 6, "WoobPad off: the POKéGEAR row the game's")
    local own = Screens.build(game, "Gen2Pokegear", { save = save, onClose = noop })
    T.check(type(own) == "table" and own.cancel == nil and own.opts == nil, "and the game's own Pokégear from START")
    local fly2 = Screens.build(game, "Gen2Pokegear", { save = save, fly = { { spawn = "SPAWN_NEW_BARK" } }, onClose = noop })
    T.check(type(fly2) == "table" and fly2.cancel ~= nil, "Fly's map still ours")
    T.check(not Sh.openWatch(save) and not Wt.isOpen(), "no WoobPad at all")
    env.padOption = was
  end
  -- (the Pokégear option off: the game's own Pokégear, its Fly map too)
  do
    local o = run.loader.modOptions.woob_os or {}
    run.loader.modOptions.woob_os = o
    o.pokegear = false
    local own = Screens.build(game, "Gen2Pokegear", { save = save, fly = { { spawn = "SPAWN_NEW_BARK" } }, onClose = noop })
    T.check(type(own) == "table" and own.cancel == nil and own.opts == nil, "Pokégear off: the game's own, Fly's map too")
    o.pokegear = nil
    local ours = Screens.build(game, "Gen2Pokegear", { save = save, fly = { { spawn = "SPAWN_NEW_BARK" } }, onClose = noop })
    T.check(type(ours) == "table" and ours.cancel ~= nil, "on again: Fly's map ours")
  end
  -- (the Radio: the Pokégear's card, its stations and shows the game's own)
  local Rd = X._test.env.radio
  local radioApp = X._test.apps.byId("radio")
  save.engineFlags[0] = nil
  T.check(radioApp and not radioApp.available({ session = save }), "no Radio before the Radio Card")
  save.engineFlags[0] = true
  T.check(radioApp and radioApp.available({ session = save }), "the Radio with it")
  -- (the time of day pinned to DAY: in the morning the first station is the Pokédex Show, which reads a caught
  -- Pokémon's entry and says nothing with none caught -- these checks failed between 4 and 10 by the clock)
  local radioTime = { gear = X._test.host.gear, tod = 1 }
  X._test.host.gear = function(...)
    local g = radioTime.gear(...)
    if g then g.timeOfDay = radioTime.tod end
    return g
  end
  T.check(Rd.open(), "the radio tunes in")
  local stations = 0
  for _, row in ipairs(Rd.stations()) do if row.station then stations = stations + 1 end end
  T.check(#Rd.stations() > 5 and stations >= 1, "the dial's stations here (" .. stations .. " on the air)")
  local oak
  for _, row in ipairs(Rd.stations()) do if row.station and not oak then oak = row end end
  -- (no station on the air: the shows' checks can't run; the failure above says so)
  if oak then
  Rd.setKnob(oak.knob)
  local sta, nm = Rd.current()
  T.check(sta == oak.station and nm ~= nil, "tuned to " .. tostring(nm))
  for i = 1, 400 do Rd.step(100 + i / 60) end
  local top, bottom = Rd.lines()
  T.check((top .. bottom) ~= "", "the show's lines: " .. top .. " / " .. bottom)
  local nH = Rd.historyCount()
  T.check(nH >= 2 and Rd.history(1) ~= nil and not Rd.history(1):find("<", 1, true),
          "the transcript: " .. nH .. " lines, the newest " .. tostring(Rd.history(1)))
  -- (the game's <PK><MN> as the kit's PkMn mark, never the codes)
  local codes, marks = 0, 0
  for _, row in ipairs(Rd.stations()) do
    if row.name and row.name:find("<", 1, true) then codes = codes + 1 end
    if row.name and row.name:find(X._test.kit.PKMN, 1, true) then marks = marks + 1 end
  end
  T.check(codes == 0, "station names without the game's codes")
  if oak.station == "OAKS_POKEMON_TALK" then
    T.check(marks >= 1 and X._test.kit.hasSign(oak.name) == false, "Oak's talk named with the PkMn mark (not a ♀ / ♂)")
  end
  end
  Rd.close()
  T.check(not Rd.isOpen() and Rd.historyCount() == 0, "closed, the transcript cleared")
  -- (the morning: the Pokédex Show on that station, reading a caught Pokémon's entry)
  do
    radioTime.tod = 0
    save.pokedex = save.pokedex or {}
    local caught0 = save.pokedex.caught
    save.pokedex.caught = { PIKACHU = true }
    T.check(Rd.open(), "the radio tunes in in the morning")
    local show
    for _, row in ipairs(Rd.stations()) do if row.station and not show then show = row end end
    if show then
      Rd.setKnob(show.knob)
      for i = 1, 400 do Rd.step(200 + i / 60) end
      local top, bottom = Rd.lines()
      T.check(show.station ~= "POKEDEX_SHOW" or (top .. bottom) ~= "",
              "the morning's show (" .. tostring(show.station) .. "): " .. top .. " / " .. bottom)
      T.check(show.station ~= "POKEDEX_SHOW" or Rd.featured() == "PIKACHU", "the Pokédex Show on about the one caught")
    end
    Rd.close()
    save.pokedex.caught = caught0
  end
  X._test.host.gear = radioTime.gear
  Screens.push(game, "Gen2CenterPcMenu", { save = save, events = {}, onClose = function() stack:pop() end })
  frame(2)
  if D.skipBoot then D.skipBoot() end
  frame(30)
  T.check(D.launchApp("radio"), "the Radio opens")
  frame(60)
  T.check(D.window() and D.window().title == "Radio" and not D.state().winFailed and Rd.isOpen(), "our Radio, playing")
  logOff()
  T.check(not Rd.isOpen() and #stack.states == base, "log off: the radio off, the stack as it was")
  -- (a wall radio: ours, on its station)
  local wall = Screens.build(game, "Gen2MapRadio", { channel = 0, onDone = noop })
  T.check(type(wall) == "table" and wall.open ~= nil, "a wall radio: ours (a carrier)")
  -- (the player's PC from the which-PC menu stays the game's)
  local plain = Screens.build(game, "Gen2ItemPcMenu", { save = save, events = {}, onClose = noop })
  T.check(plain and plain.dopts == nil, "the item PC from the which-PC menu: the game's own")
  -- (the Desktop option off: the game's own)
else
  local done = false
  overworld:openPC(function() done = true end)
  frame(2)
  T.check(D.isOpen(), "the which-PC menu: ours")
  logOff()
  T.check(done and not D.isOpen(), "log off: the game's onDone")
  T.eq(#stack.states, base, "the stack as it was")
  local c = Screens.push(game, "PlayerPC", { direct = true })
  T.check(type(c) == "table" and c.dopts ~= nil, "the bedroom PC: ours (a carrier)")
  frame(2)
  T.check(D.isOpen() and D.state().ctx.mode == "bedroom", "the bedroom's desktop")
  logOff()
  T.check(not D.isOpen() and #stack.states == base, "log off: back to the field")
end

-- ------- the models
local Bx, Inv, Mb, Hl, Ok, Gd = X._test.bx, X._test.inv, X._test.mb, X._test.hall, X._test.oak, X._test.gd
T.check(Bx and Inv and Hl and Ok and Gd, "the models are made")
local function newMon(sp, level)
  if GEN == 2 then return require("src.battle.gen2.Mon").new(data, sp, level) end
  return require("src.pokemon.Pokemon").new(data, sp, level, math.random)
end
save.party = { newMon(GEN == 2 and "CYNDAQUIL" or "PIKACHU", 10), newMon("PIDGEY", 6) }
local p1, p2 = save.party[1], save.party[2]
T.check(Gd.monName(p1) == (GEN == 2 and "Cyndaquil" or "Pikachu"), "a Pokémon's name, titled (" .. Gd.monName(p1) .. ")")
T.check(Gd.typesOf(p2.species)[1] and Gd.typesOf(p2.species)[1].id == 0 and Gd.typesOf(p2.species)[2].id == 2,
  "Pidgey: Normal / Flying, as the windows' numbers")
T.eq(Bx.BOXES, GEN == 2 and 14 or 12, "the game's boxes")
-- (a move's contest side from Kanto Contests' public exports: its category alone, or all of it when it offers more)
do
  local Ti = X._test.i18n
  Bx.contestSource({ categories = { TACKLE = "TOUGH" } })
  local r = Bx.moveRecord("TACKLE", Ti, 1, 35, 35)
  T.check(r.contest and r.contest.category == 4 and r.contest.appeal == nil and r.contest.categoryName == Ti("sum.contest.tough"),
          "Kanto Contests' category: Tough, the chip alone")
  Bx.contestSource({ categories = {}, contestMove = function(id)
    return id == "TACKLE" and { cat = "COOL", appeal = 40, jam = 10, text = "A highly\nappealing move." } or nil
  end })
  r = Bx.moveRecord("TACKLE", Ti, 1, 35, 35)
  T.check(r.contest and r.contest.category == 0 and r.contest.appeal == 4 and r.contest.jam == 1
          and r.contest.desc == "A highly appealing move.", "its contestMove when offered: hearts and words")
  T.check(Bx.moveRecord("GROWL", Ti, 2, 40, 40).contest == nil, "a move it doesn't list: no contest side")
  Bx.contestSource(false)
  T.check(Bx.moveRecord("TACKLE", Ti, 1, 35, 35).contest == nil, "without it: no contest side")
  Bx.contestSource(nil)
end
-- (WoobleDex's nature, ability, Red's gender / held item / Sp. Def on the summary, from its move mechanics' core)
do
  local Ti = X._test.i18n
  local function rowOf(sum, label)
    for _, r in ipairs(sum.info) do if r.label == label then return r.value end end
  end
  local plain = newMon("PIDGEY", 7)
  Bx.traitSource(false)
  local s0 = Bx.summary(save, plain, Ti)
  T.check(rowOf(s0, Ti("sum.nature")) == nil and (s0.abilityName or "") == "" and #s0.rows == (GEN == 2 and 6 or 5),
          "without WoobleDex: no nature, no ability, the game's own stats")
  Bx.traitSource({
    traits = {
      nature = function() return "ADAMANT" end,
      mods = function() return { attack = 1.1, spAtk = 0.9 } end,
      gender = function() return "F" end,
      spDef = function() return 42 end,
    },
    abilityForMon = function(rec) return rec and "KEENEYE" or nil end,
    abilityName = function() return "KEEN EYE" end,
    facts = { genderRates = setmetatable({}, { __index = function() return 4 end }) },
  })
  local mon = newMon("PIDGEY", 8)
  if GEN == 1 then mon.extra = { national_dex_gen3 = { item = "POTION" } } end
  local s1 = Bx.summary(save, mon, Ti)
  local nat = rowOf(s1, Ti("sum.nature")) or ""
  T.check(nat:find("Adamant", 1, true) and nat:find(Ti("dex.stat.atk"), 1, true) and nat:find(Ti("dex.stat.spa"), 1, true),
          "WoobleDex's nature, with what it raises and lowers (" .. nat .. ")")
  T.eq(s1.abilityName, "Keen Eye", "WoobleDex's ability")
  local up, down
  for _, r in ipairs(s1.rows) do
    if r.nature == 1 then up = r.key elseif r.nature == -1 then down = r.key end
  end
  T.check(up == "dex.stat.atk" and down == "dex.stat.spa", "the stat rows marked by the nature")
  if GEN == 1 then
    T.check(#s1.rows == 6 and s1.rows[4].key == "dex.stat.spa" and s1.rows[5].key == "dex.stat.spd"
            and s1.rows[5].value == 42, "Red: Special as Sp. Atk, WoobleDex's Sp. Def beside it")
    T.check(s1.itemId == "POTION" and rowOf(s1, Ti("sum.item")) == s1.itemName, "Red: WoobleDex's held item")
    T.eq(Bx.info(mon, Ti).gender, "F", "Red: WoobleDex's gender")
  end
  -- (its public traitsOf, when it has one: the ability's words too)
  Bx.traitSource(function(m)
    return { nature = "CALM", natureName = "Calm", raises = "spDef", lowers = "attack", ability = "KEENEYE",
             abilityName = "Keen Eye", abilityText = "Prevents accuracy\nfrom being lowered.", gender = "M",
             item = GEN == 1 and "POTION" or nil, spDef = GEN == 1 and 30 or nil }
  end)
  local mon2 = newMon("PIDGEY", 9)
  local s2 = Bx.summary(save, mon2, Ti)
  local nat2 = rowOf(s2, Ti("sum.nature")) or ""
  T.check(nat2:find("Calm", 1, true) and nat2:find(Ti("dex.stat.spd"), 1, true) and nat2:find(Ti("dex.stat.atk"), 1, true),
          "traitsOf: the nature (" .. nat2 .. ")")
  T.check(s2.abilityName == "Keen Eye" and s2.abilityDesc == "Prevents accuracy from being lowered.",
          "traitsOf: the ability and what it does")
  local up2, down2
  for _, r in ipairs(s2.rows) do
    if r.nature == 1 then up2 = r.key elseif r.nature == -1 then down2 = r.key end
  end
  T.check(up2 == "dex.stat.spd" and down2 == "dex.stat.atk", "traitsOf: the stat rows marked")
  if GEN == 1 then
    T.check(s2.rows[5].value == 30 and s2.itemId == "POTION" and Bx.info(mon2, Ti).gender == "M",
            "traitsOf on Red: Sp. Def, held item, gender")
  end
  -- (a hidden ability: WoobleDex's Ability Patch or Battle Bond, marked on the summary and the party's card)
  local h0 = Bx.hiddenAbility
  T.check(not h0(mon2), "without WoobleDex: no hidden ability")
  Bx.hiddenAbility = function(m) return m == mon2 end
  Bx.forget(mon2)
  Bx.forget(mon)
  T.check(Bx.summary(save, mon2, Ti).abilityHidden == true and not Bx.summary(save, mon, Ti).abilityHidden,
          "a hidden ability: marked on its summary alone")
  local Pt = X._test.env.party
  if Pt then
    local c = Pt.card(mon2)
    T.check(c.ability == "Keen Eye" and c.nature == "Calm" and c.abilityHidden == true,
            "the party's card: WoobleDex's ability (marked) and nature")
    T.check(not Pt.card(mon).abilityHidden, "(the other's not)")
  end
  Bx.hiddenAbility = h0
  Bx.traitSource(nil)
end
-- (the party's last Pokémon that can battle stays)
local held, why = Bx.take(save, { Bx.addr("party", 1), Bx.addr("party", 2) })
T.check(not held and why == "last_usable", "the last one that can battle stays in the party")
held = Bx.take(save, { Bx.addr("party", 2) })
T.check(held and held.n == 1 and #save.party == 1, "one taken from the party: the party packed")
local okP = Bx.place(save, held, Bx.addr("box", 7, 1))
T.check(okP and Bx.count(save, 1) == 1 and Bx.get(save, Bx.addr("box", 1, 1)) == p2,
  "into an empty cell: after the last (the box packed)")
local held2 = Bx.take(save, { Bx.addr("box", 1, 1) })
local okBack = held2 and Bx.place(save, held2, Bx.addr("party", 2))
T.check(okBack and save.party[2] == p2 and Bx.count(save, 1) == 0, "back to the party")
-- (a swap)
local boxed = newMon("RATTATA", 4)
Bx.boxMons(save, 2)[1] = boxed
local h3 = Bx.take(save, { Bx.addr("party", 2) })
local okS, swapped = Bx.place(save, h3, Bx.addr("box", 1, 2))
T.check(okS and swapped and swapped.mons[1] == boxed and Bx.get(save, Bx.addr("box", 1, 2)) == p2,
  "onto another: they swap, the other in the hand")
Bx.putBack(save, swapped)
T.check(Bx.get(save, Bx.addr("box", 1, 2)) == boxed and Bx.get(save, Bx.addr("box", 2, 2)) == p2,
  "put back: where it came from")
local h4 = Bx.take(save, { Bx.addr("box", 2, 2) })
T.check(h4 and Bx.place(save, h4, Bx.addr("party", 2)) and save.party[2] == p2, "and the other back to the party")
local okR = Bx.release(save, Bx.addr("box", 1, 2))
T.check(okR and Bx.count(save, 2) == 0, "released")
local info = Bx.info(p1, X._test.i18n)
T.check(info and info.name == Gd.monName(p1) and #info.moves > 0 and #info.types > 0, "the preview's words")
-- the summary's page: DVs as the IVs (HP's from the others), Stat Exp as the EVs, the moves' PP
do
  p1.dvs = { attack = 15, defense = 14, speed = 1, special = 0 }
  p1.statExp = { hp = 1000, attack = 500, defense = 0, speed = 65535, special = 7 }
  Bx.forget(p1)
  local R = Bx.summary(save, p1, X._test.i18n)
  T.check(R and #R.rows == (GEN == 2 and 6 or 5) and R.ivMax == 15 and R.rows[1].iv == 10 and R.rows[2].iv == 15,
    "the summary: each stat with its DV (HP's 1010 = 10)")
  T.check(#R.radar == 5 and R.radar[4] == 65535 and R.rows[1].ev == 1000 and R.evTotal == 67042,
    "Stat Exp as the EVs, on a radar of five")
  T.check(#R.moves > 0 and R.moves[1].ppText:find("/", 1, true) ~= nil and #R.info >= 3, "the moves with their PP, Info's rows")
  local m1 = R.moves[1].id
  if #R.moves >= 2 then
    local m2 = R.moves[2].id
    T.check(Bx.swapMoves(p1, 1, 2) and Bx.summary(save, p1, X._test.i18n).moves[1].id == m2, "two moves swapped")
    Bx.swapMoves(p1, 1, 2)
    T.eq(Bx.summary(save, p1, X._test.i18n).moves[1].id, m1, "and back")
  end
end
if GEN == 2 then
  save.inventory = save.inventory or {}
  save.inventory.BERRY = 2
  local okG = Bx.giveItem(save, p1, "BERRY")
  T.check(okG and p1.item == "BERRY" and (save.inventory.BERRY or 0) == 1, "an item given to hold")
  local okT = Bx.takeItem(save, p1)
  T.check(okT and p1.item == nil and save.inventory.BERRY == 2, "and taken back to the Bag")
  T.check(not Bx.holdable(save, "BICYCLE"), "a key item can't be held")
end

-- (items: the Bag and the PC)
save.inventory = save.inventory or {}
save.inventory.POTION = 3
local pocket = GEN == 2 and "ITEMS" or "ITEMS"
local rows = Inv.bagRows(save, pocket)
local potionAt
for i, r in ipairs(rows) do if r.id == "POTION" then potionAt = i end end
T.check(potionAt ~= nil and rows[potionAt].qty == 3 and rows[potionAt].name == "Potion", "the Bag's Potions, by name")
local pcBefore = 0
for _, r in ipairs(Inv.pcRows(save)) do if r.id == "POTION" then pcBefore = r.qty end end
local okD = Inv.deposit(save, pocket, potionAt, 2)
local inPc = 0
for _, r in ipairs(Inv.pcRows(save)) do if r.id == "POTION" then inPc = r.qty end end
T.check(okD and inPc == pcBefore + 2 and save.inventory.POTION == 1, "deposited into the PC")
local pcAt
for i, r in ipairs(Inv.pcRows(save)) do if r.id == "POTION" then pcAt = i end end
local okW = Inv.withdraw(save, pcAt, 2)
T.check(okW and save.inventory.POTION == 3, "withdrawn to the Bag")
local key = GEN == 2 and "BICYCLE" or "BICYCLE"
save.inventory[key] = 1
local keyRows = Inv.bagRows(save, GEN == 2 and "KEY_ITEMS" or "ITEMS")
local keyAt
for i, r in ipairs(keyRows) do if r.id == key then keyAt = i end end
local okK, whyK = Inv.deposit(save, GEN == 2 and "KEY_ITEMS" or "ITEMS", keyAt or 1, 1)
if GEN == 2 then
  T.check(not okK and whyK == "important", "a key item stays in the Pack (as the game's own PC keeps it)")
else
  -- (Red / Blue / Yellow: one Bag of 20 slots for everything; the game's own PC stores key items and HMs,
  -- and that's how a player makes room -- for the Secret Key, a drink for Saffron's guards, an HM)
  T.check(okK and save.inventory[key] == nil, "Gen 1: a key item goes into the PC, as the game's own PC takes it (" .. tostring(whyK) .. ")")
  local at
  for i, r in ipairs(Inv.pcRows(save)) do if r.id == key then at = i end end
  T.check(at ~= nil and Inv.pcRows(save)[at].important == true, "it's in the PC")
  local okT, whyT = Inv.toss(save, at or 1, 1)
  T.check(not okT and whyT == "important", "and can't be tossed there")
  T.check(Inv.withdraw(save, at or 1, 1) and save.inventory[key] == 1, "and comes back out")
  -- a Bag full of things that can't be tossed: nothing more fits until one is stored
  local B = require("src.inventory.Bag")
  local kept, order = save.inventory, save.bagOrder
  save.inventory, save.bagOrder = {}, nil
  local full = { "BICYCLE", "TOWN_MAP", "POKE_FLUTE", "SILPH_SCOPE", "COIN_CASE", "ITEMFINDER", "OLD_ROD", "GOOD_ROD", "SUPER_ROD",
                 "CARD_KEY", "LIFT_KEY", "S_S_TICKET", "GOLD_TEETH", "EXP_ALL", "HM_CUT", "HM_FLY", "HM_SURF", "HM_STRENGTH",
                 "HM_FLASH", "DOME_FOSSIL" }
  local put = 0
  for _, id in ipairs(full) do
    if B.add(save, id, 1, data) then put = put + 1 end
  end
  T.eq(put, 20, "twenty things that can't be tossed fill the Bag")
  T.check(not B.add(save, "SECRET_KEY", 1, data), "the game: no room for the Secret Key")
  local fr = Inv.bagRows(save, "ITEMS")
  local stored = 0
  for i = #fr, 1, -1 do
    if fr[i].id == "HM_FLASH" or fr[i].id == "S_S_TICKET" then
      if Inv.deposit(save, "ITEMS", i, 1) then stored = stored + 1 end
    end
  end
  T.eq(stored, 2, "an HM and a key item stored from the Items app")
  T.check(B.add(save, "SECRET_KEY", 1, data) and B.add(save, "FRESH_WATER", 1, data), "then the Secret Key and a drink fit")
  for _, r in ipairs(Inv.pcRows(save)) do
    if r.id == "HM_FLASH" or r.id == "S_S_TICKET" then save.pcItems[r.id] = nil end
  end
  save.inventory, save.bagOrder = kept, order
end
T.eq(#Inv.pockets(save), GEN == 2 and 4 or 1, "the game's pockets")

-- (mail: Gold / Silver / Crystal)
if GEN == 2 then
  local M = require("src.core.gen2.Mail")
  M.state(save).box[1] = M.entry("FLOWER_MAIL", "HELLO THERE\nFRIEND", "KRIS", 1234, "PIKACHU")
  local inbox = Mb.inbox(save)
  T.check(#inbox == 1 and inbox[1].from == "KRIS" and inbox[1].lines[2] == "FRIEND", "the mailbox's letter")
  local okGv = Mb.give(save, inbox[1], p1)
  T.check(okGv and p1.item == "FLOWER_MAIL" and #Mb.inbox(save) == 0, "given to a Pokémon to hold")
  local heldRows = Mb.held(save)
  T.check(#heldRows == 1 and heldRows[1].mon == p1, "held by the party")
  local okTk = Mb.take(save, heldRows[1])
  T.check(okTk and p1.item == nil and #Mb.inbox(save) == 1, "taken back to the mailbox")
  T.check(Mb.toBag(save, Mb.inbox(save)[1]) and (save.inventory.FLOWER_MAIL or 0) == 1, "the stationery to the Bag")
else
  T.check(Mb == nil, "Red / Blue / Yellow: no mail")
end

-- (the Hall of Fame, Oak's PC)
if GEN == 2 then
  local HoF = require("src.core.gen2.HallOfFame")
  pcall(HoF.induct, save, save.party, {})
else
  save.hallOfFame = { { { species = "PIKACHU", level = 50, nickname = "SPARKY" } } }
end
local teams = Hl.teams(save)
T.check(#teams >= 1 and #teams[1].members >= 1, "the Hall of Fame's team (" .. #teams .. ")")
if GEN == 2 then save.engineFlags = save.engineFlags or {}; save.engineFlags[11] = true
else save.flags.EVENT_GOT_POKEDEX = true end
local caughtSet = GEN == 2 and save.pokedex.caught or save.pokedex.owned
for _, sp in ipairs({ "PIDGEY", "RATTATA", "SPEAROW" }) do save.pokedex.seen[sp] = true; caughtSet[sp] = true end
local rating = Ok.rating(save)
T.check(Ok.available(save) and rating.caught == 3 and rating.words ~= "" and rating.map[16] == 2,
  "Oak's rating: " .. tostring(rating.words))
T.eq(Ok.TOTAL, GEN == 2 and 251 or 151, "Oak's Pokédex")
local rowsNow = H.rows({ session = save })
local hasOak, hasHall = false, false
for _, r in ipairs(rowsNow) do
  if r.id == "oak" then hasOak = true end
  if r.id == "hall" then hasHall = true end
end
T.check(hasOak and hasHall, "the PC's rows: Oak's and the Hall's once there")

-- ------- the play-tied apps
local Mt, Bk, Au, Sl, Gx, Er, Ch, Jr, Sw, Nw, Pt = X._test.mart, X._test.bank, X._test.auction, X._test.slots,
  X._test.gts, X._test.errands, X._test.challenges, X._test.journal, X._test.swarm, X._test.news, X._test.port
T.check(Mt and Bk and Au and Sl and Gx and Er and Ch and Jr and Sw and Nw and Pt, "the play apps' models are made")
-- (Errands' jobs name no Steel or Dark on Red / Blue / Yellow: the game has neither -- AUDIT_TODO M14)
do
  local has = false
  for _, j in ipairs(Er.JOBS) do
    for _, t in ipairs(j.types) do if t == 8 or t == 17 then has = true end end
  end
  T.check(has == (GEN ~= 1), GEN == 1 and "Errands: no Steel or Dark jobs' types" or "Errands: Steel and Dark there")
end
-- (the GTS's listings: a Shiny only where the game has them -- AUDIT_TODO H5)
do
  local shinies, seen = 0, 0
  for k = 0, 40 do
    for _, L in ipairs(Gx.offers(save, 1800000000 + k * 1800) or {}) do
      seen = seen + 1
      if L.shiny then shinies = shinies + 1 end
    end
  end
  if GEN == 1 then
    T.check(seen > 100 and shinies == 0, "Red / Blue / Yellow: no Shiny among " .. seen .. " listings")
  else
    T.check(seen > 100 and shinies > 0, "Gold / Silver / Crystal: Shinies among the listings (" .. shinies .. " of " .. seen .. ")")
  end
end
local function money() return Gd.money(save) end
Gd.setMoney(save, 5000)
local potions = save.inventory.POTION or 0
local okB = Mt.buy(save, "POTION", 2, 0)
T.check(okB and money() == 4400 and save.inventory.POTION == potions + 2, "the Mart: two Potions bought")
local okSell, earned = Mt.sell(save, "POTION", 1)
T.check(okSell and earned == 150 and money() == 4550, "and one sold for half")
local okLock, whyLock = Mt.buy(save, "ULTRA_BALL", 1, 0)
T.check(not okLock and whyLock == "badges", "a Badge's goods wait for it")
-- (the Bank)
local okDep = Bk.deposit(save, 1000)
T.check(okDep and money() == 3550 and Bk.balance() == 1000, "the Bank: deposited")
local okWd = Bk.withdraw(save, 400)
T.check(okWd and money() == 3950 and Bk.balance() == 600, "withdrawn")
Gd.setMoney(save, 999000)
Pt.pay(save, 5000)
T.check(money() == 999999 and Bk.balance() == 600 + 4001, "what the wallet can't hold: to the Bank")
Gd.setMoney(save, 200000)
-- (R-Bay: a listing of this game's Pokémon, a bid, the win delivered)
local now0 = os.time()
local ls = Au.listings(save, now0)
-- (the cheapest: which auctions are up depends on the hour, and a legendary's may cost more than the wallet)
local L
for _, l in ipairs(ls or {}) do
  if not L or Au.minBid(l) < Au.minBid(L) then L = l end
end
T.check(L and type(L.sp) == "string" and Gd.def(L.sp) ~= nil, "R-Bay: a listing of this game's Pokémon (" .. tostring(L and L.sp) .. ")")
do
  local Ow, Bx2 = X._test.env.owned, X._test.env.bx
  local box = Bx2.boxMons(save, Bx2.BOXES)
  local n = #box
  box[n + 1] = { species = "SNORLAX", level = 30, hp = 10 }
  Ow.forget()
  Ow.look(save)
  T.check(Ow.has("SNORLAX") and Ow.has(save.party[1].species) and not Ow.has("MEWTWO"),
          "what's in the last box and the party is known as yours")
  box[n + 1] = nil
  Ow.forget()
  Ow.look(save)
  T.check(not Ow.has("SNORLAX"), "and not once it's gone")
end
if L then
  local before = money()
  local okBid = Au.bid(save, L, math.min(money(), Au.minBid(L) + 100000), now0)
  T.check(okBid and money() < before, "a bid holds the money")
  local partyN = #save.party
  T.check(Au.settle(save, L.finish + 10, true) == 0 and #save.party == partyN, "the game busy: the Pokémon waits")
  save.bugContest = save.bugContest or {}
  local stash0 = save.bugContest.stash
  save.bugContest.stash = {}
  T.check(Sh.lent(save), "the Bug-Catching Contest keeps the party aside")
  save.bugContest.stash = stash0
  T.check(not Sh.lent(save), "  and gives it back")
  local won = Au.settle(save, L.finish + 10)
  T.check(won == 1 and (#save.party == partyN + 1 or Bx.count(save, Bx.current(save)) > 0), "won: the Pokémon delivered")
end
-- (Slots)
local reels = { 1, 1, 1, 1, 1 }
local k = 0
Sl.rng = function(n) k = k % 5 + 1; return reels[k] end
-- (the Casino plays in R-Chips: some to spin with; the Pokédollars stay put)
local Cs0 = X._test.casino
if Cs0 then Cs0.data().chips = 1000 end
local cash0 = money()
local okSpin = Sl.spin(save, 1, 1)
Sl.collect(save)
T.check(okSpin and money() == cash0 and (not Cs0 or Cs0.money(save) ~= 1000), "Slots: a spin, in R-Chips")
local prizes = Sl.prizes()
T.check(#prizes >= 8, "the prize corner (" .. #prizes .. ")")
local dS = Sl.store and Sl.store:get("slots")
if dS then dS.tickets = 1000; Sl.store:set("slots", dS) end
local monPrize, itemPrize
for i, pz in ipairs(prizes) do
  if pz.kind == "mon" and not monPrize then monPrize = i end
  if pz.kind == "item" and not itemPrize then itemPrize = i end
end
local okI, whereI = Sl.redeem(save, itemPrize)
T.check(okI and whereI == "bag", "an item prize to the Bag (" .. tostring(prizes[itemPrize].id) .. ")")
local okM, whereM = Sl.redeem(save, monPrize)
T.check(okM and (whereM == "party" or whereM == "pc"), "a Pokémon prize (" .. tostring(prizes[monPrize].id) .. ")")
-- (the limited prizes: a sought-after Pokémon this game has and a held item, the day's; no tickets or
-- event Pokémon here)
Sl.refresh(save, 1800000000)
local lim = {}
for i, pz in ipairs(Sl.prizes()) do if pz.limited then lim[#lim + 1] = i end end
local lm, li = Sl.prizes()[lim[1]], Sl.prizes()[lim[2]]
T.check(#lim == 2 and lm.kind == "mon" and li.kind == "item" and not lm.event,
  "the limited prizes: a Pokémon and an item (" .. tostring(lm and lm.name) .. ", " .. tostring(li and li.name) .. ")")
local okL, whereL = Sl.redeem(save, lim[1])
T.check(okL and (whereL == "party" or whereL == "pc") and not Sl.redeem(save, lim[1]), "the day's Pokémon: once")
-- (the GTS: a Wonder Trade)
local giveAway = newMon("RATTATA", 7)
table.insert(save.party, giveAway)
local slot = #save.party
local okW, recv = Gx.wonder(save, Bx.addr("party", slot))
T.check(okW and save.party[slot] == recv and recv ~= giveAway and recv.traded, "the GTS: a Wonder Trade, theirs in its place")
-- (Errands: a box Pokémon on a job, back with EXP, money and an item)
local boxMon = newMon("GEODUDE", 12)
local box1 = Bx.boxMons(save, 1)
box1[#box1 + 1] = boxMon
local board = Er.board(save, now0)
local okE = Er.send(save, board[1].key, { Bx.addr("box", #box1, 1) }, now0)
T.check(okE and #Er.out() == 1 and Bx.count(save, 1) == #box1, "Errands: a team sent (out of its box)")
Er.settle(save, now0 + 9 * 3600)
local moneyE = money()
local expBefore = tonumber(boxMon.exp or boxMon.experience) or 0
local okC, errand = Er.collect(save, 1)
T.check(okC and money() > moneyE and (tonumber(boxMon.exp or boxMon.experience) or 0) > expBefore,
  "back: money and EXP")
-- (the journal: the game's own events, as it reads them)
local cBefore = Jr.count("caught")
run.loader.events:emit("pokemon.caught", { mon = newMon("PIDGEY", 4), species = "PIDGEY", isNew = true })
T.check(Jr.count("caught") == cBefore + 1 and Jr.count("t2") >= 1, "the journal: a catch, its types counted")
run.loader.events:emit("battle.started", { battle = { player = { species = p1.species }, enemy = { species = "RATTATA" } },
                                            kind = "wild" })
run.loader.events:emit("battle.ended", { battle = {}, result = "win" })
T.check(Jr.count("wild") >= 1, "a wild battle won")
-- a full party and a full current box: a wild battle moves the current box on to the next with room (the
-- carts refuse a Ball then, whatever room the others have)
do
  local party0, cur0 = save.party, save.currentBox
  local fill = {}
  for b = 1, Bx.BOXES do
    local mons = Bx.boxMons(save, b)
    fill[b] = {}
    for i = 1, #mons do fill[b][i] = mons[i] end
  end
  save.party = {}
  for i = 1, 6 do save.party[i] = newMon("PIDGEY", 5) end
  local last = Bx.BOXES
  Bx.setCurrent(save, last)
  local lastMons = Bx.boxMons(save, last)
  for i = #lastMons + 1, Bx.SLOTS do lastMons[i] = newMon("RATTATA", 3) end
  local firstMons = Bx.boxMons(save, 1)
  for i = #firstMons + 1, Bx.SLOTS do firstMons[i] = newMon("RATTATA", 3) end
  -- (each battle ended, run from: the journal follows one from its start)
  local function battle(kind)
    run.loader.events:emit("battle.started", { battle = {}, kind = kind })
    run.loader.events:emit("battle.ended", { battle = {}, result = "run" })
  end
  battle("trainer")
  T.eq(Bx.current(save), last, "a trainer battle: the box left as it is")
  battle("wild")
  T.eq(Bx.current(save), 2, "a wild battle, the box full: the next with room (past the full first box)")
  if GEN == 1 then
    T.check(not require("src.inventory.ItemEffects").ballBoxFull(save, { kind = "wild" }), "the game's Ball check passes")
  else
    T.check(not require("src.core.gen2.Boxes").isFull(save, save.currentBox), "the game's Ball check passes")
  end
  battle("wild")
  T.eq(Bx.current(save), 2, "room there: it stays")
  save.party = { party0[1] }
  Bx.setCurrent(save, last)
  run.loader.events:emit("pokemon.caught", { mon = newMon("PIDGEY", 4), species = "PIDGEY", destination = "party" })
  T.eq(Bx.current(save), last, "room in the party: the box left as it is")
  for b = 1, Bx.BOXES do
    local mons = Bx.boxMons(save, b)
    for i = #mons, 1, -1 do mons[i] = nil end
    for i, m in ipairs(fill[b]) do mons[i] = m end
  end
  save.party = party0
  Bx.setCurrent(save, cur0 or 1)
end
local chList = Ch.list(save)
T.check(#chList == 5, "Challenges: the week's five")
-- (the swarm)
local sw = Sw.today(save, now0)
T.check(sw and type(sw.species) == "string" and tostring(sw.mapId):find("ROUTE"), "the daily swarm: " ..
  tostring(sw and sw.species) .. " on " .. tostring(sw and sw.mapId))
if sw then
  Sw.rng = function() return 0 end
  local got = Sw.encounter({ species = "RATTATA", level = 3 }, { mapId = sw.mapId, terrain = "grass" })
  T.check(got.species == sw.species, "its route's encounters become it")
  Sw.rng = nil
end
-- (the News)
local bc = Nw.build(save)
T.check(bc and #bc.stories > 0, "the News: today's stories (" .. (bc and #bc.stories or 0) .. ")")
do
  -- (the player by the name the Game Boy games keep on save.player)
  save.player = save.player or {}
  local was = save.player.name
  save.player.name = "KRIS"
  local named = false
  for _, st in ipairs((Nw.build(save) or {}).stories or {}) do
    if tostring(st.head):find("KRIS", 1, true) or tostring(st.body):find("KRIS", 1, true) then named = true end
  end
  T.check(named, "the News names the player (save.player.name)")
  save.player.name = was
end

-- ------- WoobleSpritePack's party icons: its own in the windows, for every Pokémon it has one for
do
  local Art = X._test.art
  local drawn, asked = {}, 0
  local fakeImg = { getDimensions = function() return 64, 32 end }
  local fakeQuad = { [0] = {}, [1] = {} }
  local stillImg = { getDimensions = function() return 40, 30 end }
  local liveImg = { getDimensions = function() return 48, 44 end }
  local pack = { iconArt16 = function(mon, f)
    asked = asked + 1
    if mon.species == "MISSINGNO" then return nil end
    return { full = fakeQuad[f] }, fakeImg, 32
  end,
  frontArt = function(mon) if mon.species ~= "MISSINGNO" then return stillImg, 40, 30 end end,
  monPic = function(ctx) if ctx.natural and ctx.mon.species ~= "MISSINGNO" then return liveImg end end }
  local prevPack, prevDraw = Art.pack, G.draw
  Art.pack = function() return pack end
  G.draw = function(img, q) drawn[#drawn + 1] = { img, q } end
  local mon = newMon(GEN == 2 and "CYNDAQUIL" or "PIKACHU", 5)
  X._test.env.monIconOf(mon, 0, 0, 20, 1, 1)
  T.check(drawn[1] and drawn[1][1] == fakeImg and drawn[1][2] == fakeQuad[1], "a Pokémon's icon: the pack's, its frame")
  local before = asked
  for _ = 1, 30 do X._test.env.monIconOf(mon, 0, 0, 20, 0, 1) end
  T.eq(asked, before, "asked once, then kept")
  local n = #drawn
  X._test.env.monIcon("MISSINGNO", 0, 0, 20, 0)
  T.check(#drawn == n or drawn[#drawn][1] ~= fakeImg, "none from the pack: the game's own")
  G.draw = noop
  -- (the lowest of up to eight readings, done at the first quiet one: a trace made late lands in one)
  local kb = math.huge
  for _ = 1, 8 do
    collectgarbage("collect")
    collectgarbage("stop")
    local c0 = collectgarbage("count")
    for _ = 1, 30 do X._test.env.monIconOf(mon, 0, 0, 20, 0, 1) end
    kb = math.min(kb, (collectgarbage("count") - c0) / 30)
    collectgarbage("restart")
    if kb < 0.01 then break end
  end
  T.check(kb < 0.05, ("the pack's icons: next to no garbage (%.3f KB)"):format(kb))
  -- (its pictures: the windows its first frame, the Pokédex its animation)
  local sp1 = GEN == 2 and "CYNDAQUIL" or "PIKACHU"
  local still = Art.pic(sp1, mon)
  T.check(still and still.image == stillImg and still.w == 40 and still.h == 30 and still.box > 40,
          "a Pokémon's picture: the pack's, in a square with a margin")
  local livePic = Art.livePic(sp1)
  T.check(livePic and livePic.image == liveImg, "the Pokédex's: the pack's animation")
  T.check((X._test.env.dexSprite.pack(sp1)), "the Pokédex says so")
  local noPack = Art.pic("MISSINGNO")
  T.check(noPack == nil or noPack.image ~= stillImg, "none from the pack: the game's own")
  Art.pack, G.draw = prevPack, prevDraw
end

-- ------- the 3D map: the outdoor maps built to scale
local M3 = X._test.env.map3d
T.check(M3 ~= nil and M3.model ~= nil, "the Map's model is made")
if M3 then
  local Mdl = M3.model
  local first = Mdl.regions()[1].id
  T.eq(first, GEN == 2 and "johto" or "kanto", "the first region")
  local region = Mdl.region(first)
  local W = region and region.world
  T.check(W and #W.maps >= 30 and W.cols > 100, "built from its maps (" .. (W and #W.maps or 0) .. ")")
  local overlap = 0
  for i = 1, W and #W.maps or 0 do
    for j = i + 1, #W.maps do
      local a, b = W.maps[i], W.maps[j]
      if a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h then overlap = overlap + 1 end
    end
  end
  T.eq(overlap, 0, "no two maps on top of each other")
  local feet, gyms, towns = 0, 0, 0
  for _, d in ipairs(W and W.doors or {}) do if d.foot then feet = feet + 1 end end
  for _, p in ipairs(region and region.places or {}) do
    if p.kind == "town" then towns = towns + 1 end
    if p.hasGym and p.badgeName then gyms = gyms + 1 end
  end
  T.check(feet >= 40, "its buildings, from their doors (" .. feet .. ")")
  T.check(towns >= 9 and gyms >= 7, ("its towns (%d), their Gyms (%d)"):format(towns, gyms))
  if GEN == 2 then
    save.position = { map = "NEW_BARK_TOWN", x = 6, y = 4 }
  else
    save.player = save.player or {}
    save.player.map, save.player.x, save.player.y = "PALLET_TOWN", 5, 6
  end
  local rid, px, pz = Mdl.player(save)
  local home
  for _, p in ipairs(region.places) do if p.sym == (GEN == 2 and "NEW_BARK_TOWN" or "PALLET_TOWN") then home = p end end
  T.check(rid == first and home and px >= home.x0 and px <= home.x1 and pz >= home.z0 and pz <= home.z1,
          "the player where they stand (" .. tostring(rid) .. ")")
  Mdl.live(region, save)
  T.check(Mdl.flyCheck() == nil, "no Fly from it without a save")
  if GEN == 1 then
    -- ------- Red / Blue / Yellow's Fly on our map: the game's own Fly list, its TOWN MAP taken over
    local visited0 = save.visited
    save.visited = { PALLET_TOWN = true, VIRIDIAN_CITY = true, ROUTE_1 = true, ROUTE_4 = true, ROUTE_10 = true }
    Mdl.live(region, save)
    local by = {}
    for _, p in ipairs(region.places) do by[p.sym] = p end
    T.check(by.PALLET_TOWN and by.PALLET_TOWN.canFly and by.PALLET_TOWN.spawn == "PALLET_TOWN"
            and by.VIRIDIAN_CITY and by.VIRIDIAN_CITY.canFly, "Fly: the towns visited, each its map's id")
    T.check(by.PEWTER_CITY and not by.PEWTER_CITY.canFly, "not a town never visited")
    local odd = 0
    for _, p in ipairs(region.places) do if p.canFly and p.kind ~= "town" then odd = odd + 1 end end
    T.eq(odd, 0, "no Fly to a route visited (Route 4's and Route 10's Pokémon Centers too)")
    -- (from the Map app: the overworld's own check -- a stand-in for its partyKnows, as the engine's reads the
    -- running game's save -- then outdoors; the flight its flyTo, what's over the field closed first)
    local party0, map0, knows0, fly0 = save.party, overworld.map, rawget(overworld, "partyKnows"), rawget(overworld, "flyTo")
    local flier = { species = "PIDGEOTTO", moves = { { id = "FLY" } } }
    local badge = false
    overworld.partyKnows = function(_, mv)
      if mv ~= "FLY" or not badge then return nil end
      for _, m in ipairs(save.party) do for _, x in ipairs(m.moves) do if x.id == mv then return m end end end
    end
    save.party = { flier }
    overworld.map = { id = "PALLET_TOWN", def = data.maps.PALLET_TOWN }
    local m, why = Mdl.flyCheck(save)
    T.check(m == nil and why == "badge", "Fly known, no Thunder Badge: the badge (" .. tostring(why) .. ")")
    badge = true
    T.eq(Mdl.flyCheck(save), flier, "with it: the Pokémon that flies")
    overworld.map = { id = "VIRIDIAN_POKECENTER", def = data.maps.VIRIDIAN_POKECENTER }
    m, why = Mdl.flyCheck(save)
    T.check(m == nil and why == "indoors", "indoors: no (" .. tostring(why) .. ")")
    overworld.map = { id = "PALLET_TOWN", def = data.maps.PALLET_TOWN }
    save.party = { { species = "RATTATA", moves = { { id = "TACKLE" } } } }
    m, why = Mdl.flyCheck(save)
    T.check(m == nil and why == "mon", "no Pokémon with Fly: the Pokémon (" .. tostring(why) .. ")")
    local flewTo
    overworld.flyTo = function(self, id) flewTo = id; self.flyDest = { map = id } end
    local startMenu = { update = function() end, draw = function() end }
    local nb = #stack.states
    stack:push(startMenu)
    T.check(Mdl.flyTo(by.VIRIDIAN_CITY, flier) and flewTo == "VIRIDIAN_CITY" and stack:top() == overworld,
            "the flight: the START menu closed, the overworld's flyTo with the town's map")
    overworld.flyDest = nil
    -- (the TOWN MAP: the party menu's FLY -- and another mod's, opened the same way -- on our map)
    local Tm = X._test.townmap
    local flown, own
    -- (the game's own TOWN MAP loads its picture: a stand-in headless)
    local TownMapM = require("src.ui.TownMap")
    local townNew0 = TownMapM.new
    TownMapM.new = function(_, o) return { own = true, fly = o and o.fly, update = function() end, draw = function() end } end
    local function openTown(opts)
      local c = Screens.build(game, "TownMap", opts)
      stack:push(c)
      frame(2)
      return c
    end
    local c = openTown({ fly = true, onFly = function(id) flown = id end })
    T.check(c.open ~= nil and Tm.isOpen() and Tm.state().opts.mode == "fly", "the TOWN MAP's Fly: our map, its Fly mode")
    Tm.state().opts.pick(region, by.VIRIDIAN_CITY)
    frame(1)
    T.check(flown == "VIRIDIAN_CITY" and not Tm.isOpen() and #stack.states == nb, "a town chosen: the screen gone, onFly(its map)")
    flown = nil
    openTown({ fly = true, onFly = function(id) flown = id end })
    Tm.state().opts.cancel()
    frame(1)
    T.check(flown == nil and not Tm.isOpen() and #stack.states == nb, "B: the screen gone, no flight")
    openTown(nil)
    T.check(Tm.isOpen() and Tm.state().opts.mode == "town", "the Bag's TOWN MAP and the walls': our map")
    Tm.state().opts.cancel()
    frame(1)
    T.check(not Tm.isOpen() and #stack.states == nb, "closed, the screen gone")
    own = Screens.build(game, "TownMap", { nestSpecies = "PIDGEY" })
    T.check(type(own) == "table" and own.own == true, "the Pokédex's AREA: the game's own")
    -- (the map switched off in Settings: the game's own, from the carrier)
    Settings.set("map3d", false)
    c = openTown({ fly = true, onFly = function(id) flown = id end })
    T.check(not Tm.isOpen() and stack:top() ~= c and stack:top().fly == true, "the 3D map off: the game's own Fly map")
    stack:pop()
    Settings.set("map3d", true)
    T.eq(#stack.states, nb, "the stack as it was")
    TownMapM.new = townNew0
    overworld.partyKnows, overworld.flyTo, overworld.map, save.party, save.visited = knows0, fly0, map0, party0, visited0
  end
  -- (the map's markers here too; the GPS on Gold / Silver / Crystal, not Red / Blue / Yellow)
  local Mk = X._test.marks
  T.check(Mk ~= nil and Mk.add(first, home.x, home.z, "ball", home.id) ~= nil, "a marker on the map")
  T.eq(Mk and Mk.onPlace(first, home.id) and Mk.onPlace(first, home.id).kind, "ball", "kept for its town")
  if Mk then for i = #Mk.list(), 1, -1 do Mk.remove(Mk.list()[i]) end end
  if GEN == 1 then
    T.eq(X._test.env.gps, nil, "no GPS on Red / Blue / Yellow: the menu has no waypoint")
  else
    -- ------- the GPS on Gold / Silver / Crystal: the walk graph from every map, routes the story's way
    local Gps = X._test.gps
    T.check(Gps ~= nil and X._test.env.gps ~= nil, "the GPS on Gold / Silver / Crystal")
    if Gps then
      local Gw, Rt = Gps.graph, Gps.route
      local disk = {}
      Gw.cache = { read = function(_, k) return disk[k] end, write = function(_, k, v) disk[k] = v; return true end }
      local t0 = os.clock()
      T.check(Gw.buildNow(), "its walk graph builds")
      local nn, ne = Gw.count()
      T.check(nn > 500 and ne > nn, ("its points and ways (%d, %d; %.2f s)"):format(nn, ne, os.clock() - t0))
      T.check(disk["gps/" .. GAME .. ".txt"] ~= nil, "kept on disk")
      -- (the player as the World has them; the story's flags; their badges and party)
      local flags = {}
      local events0 = world.events
      world.map, world.player, world.playerState = { id = "NEW_BARK_TOWN" }, { cellX = 6, cellY = 4 }, "normal"
      world.events = { get = function(_, id) return flags[id] == true end,
                       objectVisible = function(_, f) return f == nil or f == 0xFFFF or not flags[f] end }
      save.player = save.player or {}
      save.player.badges = {}
      local party0 = save.party
      local mon = { species = "PIDGEY", moves = {} }
      save.party = { mon }
      local function teach(...)
        mon.moves = { ... }
        Rt.refresh()
      end
      local function land(id, x, y)
        local rec = Gw.tiles(id)
        if not rec then return x, y end
        for r = 0, 12 do
          for oy = -r, r do
            for ox = -r, r do
              local tx, ty = x + ox, y + oy
              if tx >= 0 and ty >= 0 and tx < rec.w and ty < rec.h and rec.cls[ty * rec.w + tx] == Gw.LAND
                and not rec.obst[ty * rec.w + tx] then
                return tx, ty
              end
            end
          end
        end
        return x, y
      end
      local function at(id)
        local def = data.gen2Maps[id]
        world.map.id = id
        world.player.cellX, world.player.cellY = land(id, def.width, def.height)
        Rt.refresh()
      end
      local function to(id)
        local def = data.gen2Maps[id]
        local sec
        for _, pl in ipairs(region.places) do if pl.sym == id then sec = pl.id end end
        return Rt.set({ map = id, x = def.width, y = def.height, name = id, sec = sec, region = first })
      end
      local function through(id)
        for _, m in ipairs(Rt.chain() or {}) do if m == id then return true end end
        return false
      end
      local function chainText() return table.concat(Rt.chain() or {}, " > ") end
      local G = Gw.reader.G
      at("NEW_BARK_TOWN")
      T.eq(to("CHERRYGROVE_CITY"), "ok", "New Bark Town to Cherrygrove City: a way")
      T.check(through("ROUTE_29") and Rt.needs == 0, "by Route 29, nothing in the way (" .. chainText() .. ")")
      local L = Rt.line(region)
      T.check(L ~= nil and L.n > 2, "its line on the map (" .. tostring(L and L.n) .. " corners)")
      -- (arriving: anywhere in the town)
      Rt.step("CHERRYGROVE_CITY", 2, 2)
      T.eq(Rt.dest(), nil, "arrived: in the town, the waypoint cleared")
      -- (Azalea to Goldenrod: Ilex Forest's Cut tree, signed until the player can Cut)
      at("AZALEA_TOWN")
      T.eq(to("GOLDENROD_CITY"), "ok", "Azalea Town to Goldenrod City: a way")
      T.check(through("ILEX_FOREST") and Gw.band(Rt.needs, G.CUT.bit) ~= 0,
        "through Ilex Forest, its Cut tree in the way (" .. chainText() .. ")")
      L = Rt.line(region)
      local signed = false
      for k = 1, L and L.hn or 0 do if L.hk[k] == G.CUT.bit then signed = true end end
      T.check(signed, "the line signs it")
      save.player.badges.HIVE = true
      teach("CUT")
      Rt.step("AZALEA_TOWN", world.player.cellX, world.player.cellY)
      T.eq(Rt.needs, 0, "with the Hive Badge and Cut: nothing in the way")
      teach()
      -- (Violet to Ecruteak: Sudowoodo, until it's dealt with)
      at("VIOLET_CITY")
      T.eq(to("ECRUTEAK_CITY"), "ok", "Violet City to Ecruteak City: a way")
      T.check(G.SUDOWOODO.flag ~= nil and Gw.band(Rt.needs, G.SUDOWOODO.bit) ~= 0,
        "Sudowoodo in the way (" .. chainText() .. ")")
      flags[G.SUDOWOODO.flag] = true
      Rt.refresh()
      Rt.step("VIOLET_CITY", world.player.cellX, world.player.cellY)
      T.eq(Gw.band(Rt.needs, G.SUDOWOODO.bit), 0, "Sudowoodo gone: the way's open")
      -- (Cherrygrove to Cianwood: over the sea, only with Surf)
      at("CHERRYGROVE_CITY")
      T.eq(to("CIANWOOD_CITY"), "surf", "Cherrygrove City to Cianwood City without Surf: Requires Surf")
      save.player.badges.FOG = true
      teach("SURF")
      T.eq(to("CIANWOOD_CITY"), "ok", "with the Fog Badge and Surf: a way (" .. chainText() .. ")")
      teach()
      -- (Olivine to Vermilion: the S.S. Aqua, its ticket)
      at("OLIVINE_CITY")
      T.eq(to("VERMILION_CITY"), "ok", "Olivine City to Vermilion City: a way")
      T.check(Gw.band(Rt.needs, G.SHIP.bit) ~= 0 and through("OLIVINE_PORT") and through("VERMILION_PORT"),
        "by the S.S. Aqua, its ticket needed (" .. chainText() .. ")")
      save.inventory = save.inventory or {}
      save.inventory.S_S_TICKET = 1
      Rt.refresh()
      Rt.step("OLIVINE_CITY", world.player.cellX, world.player.cellY)
      T.eq(Gw.band(Rt.needs, G.SHIP.bit), 0, "with the S.S. Ticket: the ship's the way")
      save.inventory.S_S_TICKET = nil
      -- (Fly clears it: World:flyTo, wrapped)
      local World = require("src.world.gen2.World")
      T.check(rawget(World, "__woobOsGps") ~= nil, "World:flyTo wrapped (clears the waypoint)")
      Rt.clear()
      -- (a restored checkpoint reads the save's waypoint back, as a loaded save does -- AUDIT_TODO H7)
      -- (Fly from the Map app: what's over the field closed first, then the world's flight -- AUDIT_TODO H4)
      do
        local spawns0, fly0 = world.landmarks, rawget(world, "flyTo")
        local flewTo
        world.landmarks = { spawns = { VIOLET_CITY = { map = "VIOLET_CITY", x = 1, y = 1 } } }
        world.flyTo = function(_, id) flewTo = id return true end
        local kept = {}
        for i, st in ipairs(stack.states) do kept[i] = st end
        local startMenu = { update = function() end, draw = function() end }
        stack:push(startMenu)
        local place = { spawn = "VIOLET_CITY" }
        T.check(Mdl.canFlyTo(place) and not Mdl.canFlyTo({ spawn = "NOWHERE" }), "a place to land: known before anything closes")
        T.check(Mdl.flyTo(place, {}) and flewTo == "VIOLET_CITY", "the flight: the world's flyTo")
        local still = false
        for _, st in ipairs(stack.states) do if st == startMenu then still = true end end
        T.check(not still, "the START menu closed first, so the world steps")
        for i = #stack.states, 1, -1 do stack.states[i] = nil end
        for i, st in ipairs(kept) do stack.states[i] = st end
        world.landmarks, world.flyTo = spawns0, fly0
      end
      local loads, load0 = 0, Rt.load
      Rt.load = function(...) loads = loads + 1 return load0(...) end
      run.loader.events:emit("checkpoint.restored", {})
      Rt.load = load0
      T.eq(loads, 1, "a restored checkpoint: the waypoint read back from the save")
      world.events, save.party, save.player.badges = events0, party0, {}
      world.map, world.player = nil, nil
    end
  end
  if GEN == 2 then
    local k = Mdl.region("kanto")
    T.check(k and #k.world.maps >= 25, "Gold / Silver / Crystal's Kanto, a world of its own")
    T.check(not Mdl.available(save, "kanto"), "Kanto shown once the player's been")
  end
end

-- ------- the Pokédex
local Dx = X._test.dex
T.check(Dx ~= nil, "the Pokédex's model is made")
if Dx then
  local book = Dx.open(save)
  local wantModes = GEN == 2 and "johto,national" or "kanto"
  T.eq(table.concat(book.modes, ","), wantModes, "its lists")
  T.eq(#book.lists[GEN == 2 and "national" or "kanto"], GEN == 2 and 251 or 151, "every Pokémon of the game")
  if GEN == 2 then T.eq(book.lists.johto[1].sp, "CHIKORITA", "Johto's first: Chikorita") end
  local bulba
  for _, e in ipairs(book.lists[GEN == 2 and "national" or "kanto"]) do if e.sp == "BULBASAUR" then bulba = e end end
  local pg = Dx.page(bulba)
  T.check(pg and pg.category:find("Seed") and pg.description ~= "", "Bulbasaur: the Seed Pokémon, its words (" ..
    tostring(pg and pg.category) .. ")")
  T.eq(pg and pg.total, GEN == 2 and 318 or 253, "its base stats' total")
  T.check(pg and pg.moves.level[1] and pg.moves.level[1].name == "Tackle", "its first move: Tackle")
  local toxic = false
  for _, r in ipairs(pg and pg.moves.tm or {}) do if r.name == "Toxic" and r.tag == "TM06" then toxic = true end end
  T.check(toxic, "TM06 Toxic")
  T.check(pg and pg.evolutions[1] and pg.evolutions[1].toName == "Ivysaur" and pg.evolutions[1].how:find("16"),
    "evolves into Ivysaur at 16")
  if GEN == 2 then
    T.check(pg.maleText == "87.5%" and #pg.moves.egg > 0, "87.5% male; egg moves")
  else
    T.check(pg.noGender == true, "Red / Blue / Yellow: no gender")
  end
  local pidgey
  for _, e in ipairs(book.lists[GEN == 2 and "national" or "kanto"]) do if e.sp == "PIDGEY" then pidgey = e end end
  local wp = Dx.page(pidgey)
  T.check(wp and #wp.where > 0 and wp.where[1].methodText ~= "", "Pidgey: where it's found (" ..
    tostring(wp and wp.where[1] and wp.where[1].place) .. ")")
  -- (WoobleSpawns: its places in place of the cart's; Gen 2's grass by the time of day, its rods' rows of a
  -- running chance out of 255; Gen 1's Super Rod a list, each as likely)
  local Sa = Dx.spawnArea
  T.check(Sa ~= nil, "the WoobleSpawns reader is there")
  if Sa then
    local prevS, on, useEnc = Sa.spawns, true, false
    -- (its 0.18.0 export: each map's odds as its hook draws them; Gen 2's grass a section per time of day)
    local function encounters(mapId, opts)
      local function sec(method, chance, lo, time)
        return { method = method, time = time, mons = { { id = "PIDGEY", chance = chance, minLevel = lo, maxLevel = lo + 1 },
                                                         { id = "RATTATA", chance = 100 - chance, minLevel = 2, maxLevel = 3 } } }
      end
      if GEN == 2 and mapId == "ROUTE_29" then
        return { mapId = mapId, sections = { sec("grass", 10, 2, "MORN"), sec("grass", 25, 3, "DAY"), sec("grass", 5, 4, "NITE") } }
      elseif GEN == 2 then
        return { mapId = mapId, sections = { sec("good", 40, 12) } }
      elseif mapId == "ROUTE_1" then
        return { mapId = mapId, sections = { sec("grass", 21, 4) } }
      end
      return { mapId = mapId, sections = { sec("super", 30, 5) } }
    end
    local function list(n, at, lv)
      local out = {}
      for i = 1, n do out[i] = { species = "RATTATA", level = 3 } end
      if at then out[at] = { species = "PIDGEY", level = lv } end
      return out
    end
    Sa.spawns = function()
      return {
        isActive = function() return on end,
        settings = function() return { timeOfDay = "off" } end,
        encounters = useEnc and encounters or nil,
        locate = function(id)
          if id ~= "PIDGEY" then return {} end
          if GEN == 2 then return { ROUTE_29 = { grass = true }, ROUTE_30 = { ["fish.good"] = true } } end
          return { ROUTE_1 = { grass = true }, ROUTE_12 = { superRod = true } }
        end,
        tableFor = function(mapId, kind)
          if GEN == 2 and kind == "grass" then
            return { rates = { MORN = 25, DAY = 25, NITE = 25 }, slots = { MORN = list(7), DAY = list(7), NITE = list(7) } }
          elseif GEN == 2 then
            return { { chance = 89, species = "MAGIKARP", level = 10 }, { chance = 178, species = "PIDGEY", level = 12 },
                     { chance = 255, species = "MAGIKARP", level = 15 } }
          elseif kind == "grass" then
            return { rate = 25, slots = list(10, 1, 4) }
          end
          return { { species = "PIDGEY", level = 5 }, { species = "MAGIKARP", level = 5 },
                   { species = "MAGIKARP", level = 10 }, { species = "MAGIKARP", level = 15 } }
        end,
        -- (Gen 2, COMPLETE: the day's second slot -- pool 9 -- can be Pidgey, one of two)
        poolFor = function(mapId, kind)
          if not (GEN == 2 and kind == "grass") then return nil end
          local p = {}
          for i = 1, 21 do p[i] = { "RATTATA" } end
          p[9] = { "RATTATA", "PIDGEY" }
          return p
        end,
      }
    end
    local function rowOf(w, method)
      for _, r in ipairs(w) do if r.method == method then return r end end
    end
    local sw = Dx.page(pidgey).where
    local grass = rowOf(sw, "grass")
    if GEN == 2 then
      local rod = rowOf(sw, "good")
      T.check(grass and grass.chanceText == "15%" and #sw == 2,
              "Gen 2: the day's pool share (" .. tostring(grass and grass.chanceText) .. ", " .. #sw .. " rows)")
      T.check(rod and rod.chanceText == "35%" and rod.lo == 12, "Gen 2: a Good Rod's row (" ..
              tostring(rod and rod.chanceText) .. ")")
    else
      local rod = rowOf(sw, "super")
      T.check(grass and grass.chanceText == "20%" and #sw == 2,
              "Gen 1: a slot of its own (" .. tostring(grass and grass.chanceText) .. ", " .. #sw .. " rows)")
      T.check(rod and rod.chanceText == "25%" and rod.lo == 5, "Gen 1: the Super Rod's list (" ..
              tostring(rod and rod.chanceText) .. ")")
    end
    -- (WoobleSpawns 0.18.0: its own odds, map by map)
    useEnc = true
    sw = Dx.page(pidgey).where
    grass = rowOf(sw, "grass")
    local rodRow = rowOf(sw, GEN == 2 and "good" or "super")
    if GEN == 2 then
      T.check(grass and grass.chanceText == "25%" and grass.lo == 2 and grass.hi == 5,
              "its encounters export: the best of the morning, day and night (" .. tostring(grass and grass.chanceText) .. ")")
      T.check(rodRow and rodRow.chanceText == "40%" and rodRow.lo == 12, "its Good Rod's odds")
    else
      T.check(grass and grass.chanceText == "21%", "its encounters export: its own odds (" ..
              tostring(grass and grass.chanceText) .. ")")
      T.check(rodRow and rodRow.chanceText == "30%" and rodRow.lo == 5, "its Super Rod's odds")
    end
    -- (a rod's table where there's nowhere to fish: its encounters leave it out, and so does the tab)
    local spawnsWas = Sa.spawns
    Sa.spawns = function()
      local ex = spawnsWas()
      ex.locate = function(id)
        if id ~= "PIDGEY" then return {} end
        if GEN == 2 then return { ICE_PATH_1F = { ["fish.super"] = true } } end
        return { ROUTE_12 = { superRod = true } }
      end
      ex.encounters = function(mapId) return { mapId = mapId, sections = {} } end
      return ex
    end
    T.eq(#(Sa.rows("PIDGEY") or {}), 0, "a rod's table with nowhere to fish: no row")
    Sa.spawns = spawnsWas
    useEnc = false
    on = false
    T.eq(#Dx.page(pidgey).where, #wp.where, "WoobleSpawns off: the cart's own again")
    Sa.spawns = prevS
  end
  -- (the words: a word broken at a line's end whole again, a compound's hyphen kept; a type in the words' language)
  for _, sp in ipairs({ "VULPIX", "PIKACHU", "CATERPIE", "DROWZEE", "DITTO" }) do
    local w = Dx.page({ sp = sp })
    T.check(w and not w.description:find("%a%- %a"), sp .. ": no word broken in two (" .. tostring(w and w.description) .. ")")
  end
  do
    local code = X._test.i18n.code()
    X._test.env.setLanguage("fr")
    T.eq(X._test.gd.typesOf("VULPIX")[1].name, "Feu", "a type in French")
    T.eq(Dx.page({ sp = "VULPIX" }).types[1].name, "Feu", "and on its page")
    X._test.env.setLanguage(code)
    T.eq(Dx.page({ sp = "VULPIX" }).types[1].name, X._test.i18n("type.10"), "back in the first language")
    local place = X._test.i18n.place
    local prevS = X._test.i18n.strings
    X._test.i18n.strings = function()
      return { lookup = function(s) return s == "CHERRYGROVE CITY" and "VILLE GRIOTTE" or s end }
    end
    T.eq(place("CHERRYGROVE\nCITY"), "Ville Griotte", "a place's name listed without its line break")
    X._test.i18n.strings = prevS
  end
  -- (WoobleDex: a later species at the end of Johto's order, as the engine adds it, and a regional form, a species
  -- of its own past every number: the game's own list as it was, the National one longer, the form on its base's tab)
  do
    local d = game.data
    local before, own = book.modes[1], #book.lists[book.modes[1]]
    local function like(sp, over)
      local c = {}
      for k, v in pairs(d.pokemon[sp]) do c[k] = v end
      c.dexEntry = nil
      for k, v in pairs(over) do c[k] = v end
      return c
    end
    d.pokemon.TREECKO_T = like("BULBASAUR", { name = "TREECKO", dex = 252 })
    d.pokemon.VULPIX_ALOLA = like("VULPIX", { dex = 20037, baseSpecies = "VULPIX", baseDex = 37, form = "ALOLA",
                                              evolutions = {} })
    local order = GEN == 2 and d.gen2Pokedex.newOrder or nil
    if order then order[#order + 1] = "TREECKO_T" order[#order + 1] = "VULPIX_ALOLA" end
    X._test.gd.resetSpecies()
    Dx.reset()
    local md, dexWas = save.modData, save.pokedex
    save.pokedex = { seen = { VULPIX = true }, caught = { VULPIX = true }, owned = { VULPIX = true } }
    save.modData = { national_dex_gen3 = { formDex = { seen = { VULPIX_ALOLA = true }, caught = { VULPIX_ALOLA = true } } } }
    local b2 = Dx.open(save)
    T.eq(b2.modes[1], before, "with WoobleDex: the game's own list first")
    T.eq(b2.modes[2], "national", "with WoobleDex: a National list")
    T.eq(#b2.lists[before], own, "with WoobleDex: the game's own list as long as it was")
    T.eq(#b2.lists.national, (GEN == 2 and 251 or 151) + 1, "with WoobleDex: the National list has the species, not the form")
    local vulpix
    for _, e in ipairs(b2.lists.national) do if e.sp == "VULPIX" then vulpix = e end end
    local fs = Dx.forms(vulpix, save)
    T.check(#fs == 2 and fs[1].base and fs[2].sp == "VULPIX_ALOLA" and fs[2].caught and fs[2].seen,
            "Vulpix's forms: itself and the one caught")
    T.eq(#Dx.forms(b2.lists.national[1], save), 0, "no Forms tab without forms")
    save.modData = nil
    T.check(not Dx.forms(vulpix, save)[2].seen, "one not met: not seen")
    local fe = Dx.entryOf(save, "VULPIX_ALOLA")
    T.check(fe and fe.nat == 37 and fe.sp == "VULPIX_ALOLA" and not fe.numText:find("20037"), "the form's entry: its base's number")
    local fp, bp = Dx.page(fe), Dx.page(vulpix)
    T.check(fp and fp.category == bp.category and fp.heightText == bp.heightText and fp.description == bp.description,
            "the form's page: its base's words and size")
    d.pokemon.TREECKO_T, d.pokemon.VULPIX_ALOLA = nil, nil
    if order then order[#order], order[#order - 1] = nil, nil end
    save.modData, save.pokedex = md, dexWas
    X._test.gd.resetSpecies()
    Dx.reset()
  end
  -- (the START menu's Pokédex: ours, the game's flow after)
  local Tm = X._test.townmap
  local backed = false
  local optsD = GEN == 2 and { onClose = function() stack:pop(); backed = true end }
    or { onCancel = function() backed = true end }
  Screens.push(game, GEN == 2 and "Gen2PokedexMenu" or "PokedexMenu", optsD)
  frame(2)
  T.check(Tm and Tm.isOpen() and Tm.state().ctx.app == "pokedex", "the START menu's Pokédex: ours")
  frame(10)
  if Tm and Tm.isOpen() then Tm.state().ctx.done() end
  frame(1)
  T.check(backed and #stack.states == base, "closed: back to the START menu's flow")
end

-- ------- the windows open and draw (the PC's desktop), next to no garbage
-- (the lowest of up to eight readings, done at the first quiet one: when LuaJIT's code cache fills it throws every
-- trace away -- a flush -- and makes them again over the next hundred frames or so, on the heap; with the game's
-- own code in the same process one lands somewhere in these windows (GB_KB counts them))
local function garbageOf(n, fn)
  local best = math.huge
  for _ = 1, 8 do
    collectgarbage("collect")
    collectgarbage("stop")
    local kb = collectgarbage("count")
    for _ = 1, n do fn() end
    best = math.min(best, (collectgarbage("count") - kb) / n)
    collectgarbage("restart")
    if best < 0.05 then break end
  end
  return best
end
-- (GB_KB: what the JIT did, counted: a burst in a reading shows as traces started / stopped / aborted / flushed)
local jitN = { start = 0, stop = 0, abort = 0, flush = 0 }
if os.getenv("GB_KB") and jit and jit.attach then
  jit.attach(function(what) jitN[what] = (jitN[what] or 0) + 1 end, "trace")
end
local function jitLine() return ("traces: %d started, %d done, %d aborted, %d flushes"):format(jitN.start, jitN.stop, jitN.abort, jitN.flush) end
local opened = 0
local closedAll = false
do
  local optsW = { save = save, events = {}, onClose = function() stack:pop(); closedAll = true end }
  if GEN == 2 then Screens.push(game, "Gen2CenterPcMenu", optsW) else overworld:openPC(function() closedAll = true end) end
  frame(2)
  if D.skipBoot then D.skipBoot() end
  frame(30)
  for _, id in ipairs({ "storage", "items", "mail", "hall", "oak", "settings", "mart", "bank", "auction", "slots",
                        "gts", "errands", "challenges", "news", "pokedex", "map", "radio", "phone" }) do
    if (id ~= "mail" and id ~= "radio" and id ~= "phone") or GEN == 2 then
      local okO = D.openApp(id)
      T.check(okO, "the " .. id .. " app opens")
      -- (every window's cards and rows settle in for half a second in glass: frames past that, and past the
      -- JIT compiling their traces, which lands on the heap once, before measuring)
      local okDr, errDr = pcall(function() frame(150) end)
      T.check(okDr, "the " .. id .. " window draws (" .. tostring(errDr) .. ")")
      if okO and okDr then
        opened = opened + 1
        local kb = garbageOf(30, function() frame() end)
        T.check(kb < 0.5, ("the %s window: next to no garbage (%.3f KB/frame)"):format(id, kb))
        if os.getenv("GB_KB") then print(("KB %s %.3f (%s)"):format(id, kb, jitLine())) end
      end
      -- (Boxes: the summary's three tabs draw)
      local W = id == "storage" and D.window()
      if W and W.summary then
        W.summary(Bx.addr("party", 1))
        for tab = 1, 3 do
          W.state.sum.tab = tab
          -- (its cards settle in on the wall clock, which these frames outrun: frames until that's done --
          -- the test's stand-in graphics make garbage of their own on each push the motion makes)
          local now = X._test.env.now
          local t0 = now()
          local okS, errS = pcall(function() repeat frame(1) until now() - t0 > 1.2 end)
          T.check(okS and not D.state().winFailed, "the summary draws, tab " .. tab .. " (" .. tostring(errS) .. ")")
          -- (our draw alone: the game's own update makes garbage of its own here)
          local kbS = garbageOf(30, function() Sh.frame(game, VP) end)
          T.check(kbS < 0.5, ("the summary, tab %d: next to no garbage (%.3f KB/frame)"):format(tab, kbS))
          -- (GB_KB: ten more readings, to tell a steady leak from traces landing late)
          if os.getenv("GB_KB") then
            local parts = {}
            for i = 1, 10 do parts[i] = ("%.2f"):format(garbageOf(30, function() Sh.frame(game, VP) end)) end
            print(("KB summary tab %d: %.3f then %s (%s)"):format(tab, kbS, table.concat(parts, " "), jitLine()))
          end
        end
        W.state.sum = nil
      end
      -- (the Casino: its lobby, then each game it has, drawn; its Pokémon cut to this game's Pokédex)
      local CW = id == "slots" and D.window()
      if CW and CW.open then
        local Cs = X._test.casino
        T.check(CW.title == "R//OCKET.EXE" and CW.state.sub == nil, "R//OCKET.EXE opens at its lobby")
        T.check(Cs and Cs.has(25) and Cs.nameOf(25) == "Pikachu" and not Cs.has(GEN == 1 and 160 or 289),
          "its Pokémon: this game's own (" .. tostring(Cs and Cs.nameOf(25)) .. ")")
        for _, gid in ipairs(Cs and Cs.GAMES or {}) do
          if X._test.env.casinoGames[gid] and (gid == "slots" or Cs[gid]) then
            CW.open(gid)
            local okG, errG = pcall(function() frame(150) end)
            T.check(okG and CW.state.id == gid and not D.state().winFailed,
              "the Casino's " .. gid .. " draws (" .. tostring(errG) .. ")")
            local kbG = garbageOf(30, function() Sh.frame(game, VP) end)
            T.check(kbG < 0.5, ("the Casino's %s: next to no garbage (%.3f KB/frame)"):format(gid, kbG))
            CW.leave()
            frame(2)
          end
        end
        -- (the Cage: this game's valuables, named, and its window drawn)
        local Cg = X._test.cage
        T.check(Cg ~= nil and X._test.env.casinoGames.cage ~= nil, "the Cage is made")
        if Cg and save then
          local rows = Cg.valuables(save)
          local named = #rows > 0
          for _, r in ipairs(rows) do if r.each <= 0 or r.name == tostring(r.id) or r.name == "" then named = false end end
          T.check(named and rows[1].each == 600, ("the Cage: this game's valuables, named and priced (%d; %s %s)"):format(#rows,
            tostring(rows[1] and rows[1].name), tostring(rows[1] and rows[1].each)))
          local offer = Cg.offer(save, X._test.bx.addr("party", 1))
          T.check(#save.party < 2 or (type(offer) == "number" and offer > 0), "the Cage: a Pokémon's worth (" .. tostring(offer) .. ")")
          CW.open("cage")
          for _ = 1, 3 do
            local okC, errC = pcall(function() frame(40) end)
            T.check(okC and CW.state.id == "cage" and not D.state().winFailed, "the Cage's tab draws (" .. tostring(errC) .. ")")
            CW.state.sub.input({ wasPressed = function(_, k) return k == "r" end, isDown = function() return false end }, {})
          end
          CW.leave()
          frame(2)
        end
      end
    end
  end
  -- (the themes here too -- AUDIT_TODO M52: Settings > Display's theme reaches the kit within a second, a window
  -- draws in each, nothing made per frame; a Retro theme brings the pixel typeface and leaving it puts Inter back)
  local Kt, Tf = X._test.kit, X._test.typefaces
  if Settings and Kt and Settings.set then
    -- (headless there's no love.font to ask a face's letters: every face covers them here)
    if Tf then Tf.coverWith(function() return true end); Tf.forget(); Tf.refresh() end
    local th0, face0 = Settings.get and Settings.get("theme"), Tf and Tf.id()
    local okT = D.openApp("settings")
    frame(30)
    for _, th in ipairs({ "dark", "oled", "retro", "retroDark", "heartGold", "soulSilver", "white", "black", "light" }) do
      Settings.set("theme", th)
      local okD, errD = pcall(function() frame(70) end)
      T.check(okT and okD and Kt.themeName() == th and not D.state().winFailed,
        th .. ": the theme reaches the kit and Settings draws in it (" .. tostring(errD) .. ")")
      if th == "retro" and Tf and Settings.get then
        T.check(Tf.id() ~= face0 and Settings.get("typefaceAuto") == Tf.id(),
          "a Retro theme brings the pixel typeface (" .. tostring(Tf.id()) .. ")")
      end
      if (th == "heartGold" or th == "black") and Tf and Settings.get then
        T.eq(Tf.id(), th == "black" and "lexend" or "nunito", th .. ": its own typeface, straight from another style's")
        T.eq(Settings.get("typefaceBack"), face0, "  the player's remembered")
      end
      if th ~= "light" then
        local kbT = garbageOf(30, function() frame() end)
        T.check(kbT < 0.5, ("%s: next to no garbage (%.3f KB/frame)"):format(th, kbT))
      end
    end
    if Tf then T.eq(Tf.id(), face0, "back to Light: the typeface as it was") end
    if Tf and Settings.get then T.eq(Settings.get("typefaceStyle"), "", "  and no style remembered for the next start") end
    Settings.set("theme", th0)
    if Tf then Tf.coverWith(function() return false end); Tf.forget() end
    frame(70)
  end
  logOff()
end
T.check(closedAll and #stack.states == base, "logged off after the apps")
-- ------- a notification over the field (AUDIT_TODO M52): kept for the desktop, its banner drawn while free
do
  local Nt = X._test.notify
  local before = #Nt.list()
  X._test.post("outbid", { name = "Pikachu", key = "gbx" })
  T.eq(#Nt.list(), before + 1, "a notification kept on the Game Boy games")
  local drawn = 0
  local was = Nt.drawField
  Nt.drawField = function() drawn = drawn + 1 end
  frame(3)
  Nt.drawField = was
  T.check(drawn > 0, "its banner drawn over the field (" .. drawn .. ")")
  local okN, errN = pcall(function() frame(400) end)
  T.check(okN, "the banner's own draw, through to its end (" .. tostring(errN) .. ")")
  -- (a long line -- a swarm, its route, where to read of it -- and the narrower picture: the banner inside the
  -- picture, the words inside the banner)
  local K = X._test.kit
  Nt.reset()
  local rec = X._test.post("swarm", { name = "Smeargle", who = "Ruins of Alph Outside" }) or Nt.list()[1]
  local t = X._test.env.now()
  Nt.drawField(G, VP, true, t)
  Nt.drawField(G, VP, true, t + 1)
  local r = Nt.fieldRect()
  T.check(r and r[1] >= VP.gameX and r[1] + r[3] <= VP.gameX + VP.gameWidth,
    "the banner inside the Game Boy's picture (" .. tostring(r and r[1]) .. " .. " .. tostring(r and r[1] + r[3]) .. ")")
  T.check(r and math.abs((r[1] + r[3] / 2) - (VP.gameX + VP.gameWidth / 2)) < 1, "  in its middle")
  rec = Nt.list()[1]
  for _, big in ipairs({ 1, 1.3 }) do
    K.setTextScale(big)
    for _, w in ipairs({ 118, 92, 78 }) do
      for _, s in ipairs({ rec.text, "ドーブルが アルフのいせきで たいりょうはっせい！タップで ニュースへ", "Smeargle", ("long words "):rep(20) }) do
        local f = Nt._lineFit({ text = s }, w)
        T.check(K.width(f.one, f.size) <= w + 0.01 and (not f.two or K.width(f.two, f.size) <= w + 0.01) and f.one ~= "",
          ("its words inside it: %d wide at %d%%, %q"):format(w, big * 100, s:sub(1, 12)))
      end
    end
  end
  K.setTextScale(1)
  local short = Nt._lineFit({ text = "Smeargle" }, 92)
  T.check(short.one == "Smeargle" and short.two == nil and short.size == 5, "a short line: one row, as big as ever")
  local whole = Nt._lineFit(rec, 100)
  T.eq((whole.one .. " " .. tostring(whole.two)), rec.text, "the swarm's: whole, on two rows")
  Nt.reset()
end

-- ------- WoobPad's START row
local rows
if GEN == 2 then
  rows = { { label = "POKéDEX", value = "pokedex" }, { label = "PACK", value = "pack" }, { label = "SAVE", value = "save" },
           { label = "EXIT", value = "quit" } }
else
  rows = { { label = "POKéMON" }, { label = "ITEM" }, { label = "SAVE" }, { label = "OPTION" } }
end
local got = Sh.startRows(rows)
local padRow
for i, r in ipairs(got) do if r.woobOs then padRow = i end end
T.check(padRow ~= nil and got[padRow + 1] and (got[padRow + 1].value == "save" or got[padRow + 1].label == "SAVE"),
  "WoobPad's row, before SAVE")
if padRow then
  got[padRow].onSelect(game)
  frame(2)
  T.check(Wt.isOpen(), "WoobPad opens from it")
  T.check(H.has(Sh.WATCH_ID), "its layer on the game's stack")
  local st = Wt.state()
  if st and st.ctx then st.ctx.done() end
  T.check(not Wt.isOpen() and #stack.states == base, "put away: the stack as it was")
end
do
  local env = X._test.env
  local was = env.padOption
  env.padOption = function() return false end
  local plain = {}
  for i, r in ipairs(rows) do if not r.woobOs then plain[#plain + 1] = r end end
  local n = #plain
  local off = Sh.startRows(plain)
  local any = false
  for _, r in ipairs(off) do if r.woobOs then any = true end end
  T.check(not any and #off == n, "the WoobPad option off: no row")
  env.padOption = was
end

-- ------- the Mart's clerk: made the way the field makes its people (SpriteRenderer.new), so another mod's
-- sprite set (Facets) is his too; made again when a mod's option changes
do
  local SR = require("src.render.SpriteRenderer")
  local own = SR.new
  local fakeImg = { getDimensions = function() return 32, 288 end }
  local frames = {}
  for i = 0, 8 do frames[i] = { i } end
  local gdData = X._test.gd.data()
  local set = gdData and (GEN == 2 and gdData.gen2Sprites or gdData.sprites)
  local clerkDef = set and set.SPRITE_CLERK
  SR.new = function(def, seed, ...)
    if def ~= nil and def == clerkDef then
      return { def = { id = "SPRITE_CLERK", image = "facets/x.png", gbaArt = true }, image = fakeImg, frames = frames,
               frameWidth = 32, frameHeight = 32, frameCount = 9 }
    end
    return own(def, seed, ...)
  end
  run.loader.events:emit("mod.options_changed", { mod = "facets", key = "classicNpcs" })
  local c = X._test.env.clerk()
  -- (the test's data may have no clerk's sprite: nothing to stand in for then)
  T.check(clerkDef == nil or (c and c.image == fakeImg and c.width == 32 and c.height == 32 and c.frameCount == 9
    and c.quads == frames), "the clerk: another mod's sprite set's sheet when it has one")
  SR.new = own
  run.loader.events:emit("mod.options_changed", { mod = "facets", key = "classicNpcs" })
  local c2 = X._test.env.clerk()
  T.check(c2 == nil or (c2.image ~= fakeImg and c2.width == 16), "the set off: the game's own again")
end

-- ------- the real shops: a counter's screen opens our Mart full screen with its own goods; the game hears
-- what its screen would say
do
  local Tm = X._test.townmap
  local Gd = X._test.gd
  -- (a TM names its move, and says what the move does as the game's TM pocket does)
  local tmId
  for id, it in pairs(data.items or {}) do
    if not tmId and type(it) == "table" and tostring(it.name or ""):match("^TM%d") and Gd.tmMove(id) then tmId = id end
  end
  local tmName, tmDesc = tmId and Gd.itemName(tmId) or "", tmId and Gd.itemDesc(tmId) or ""
  T.check(tmId ~= nil and tmName:match("^TM%d+ %a") ~= nil and tmDesc ~= "" and tmDesc ~= "?",
          "a TM: " .. tmName .. " (" .. tmDesc .. ")")
  if os.getenv("GB_KB") then print("TM " .. tmName .. " | " .. tmDesc) end
  -- (a cart or language mod naming it in its own words -- わざマシン41, CT41 -- still names its move)
  do
    local tm = data.items[tmId]
    local fake = {}
    for k, v in pairs(tm or {}) do fake[k] = v end
    fake.name = "わざマシン" .. (tostring(tm and tm.name or ""):match("%d+") or "01")
    data.items.TM_WOOB_TEST = fake
    local n = Gd.itemName("TM_WOOB_TEST")
    data.items.TM_WOOB_TEST = nil
    T.eq(n, fake.name .. " " .. Gd.moveName(Gd.tmMove(tmId)), "a TM named in another language still names its move")
  end
  -- (Gold / Silver / Crystal: the TM / HM pocket in the game's order, whatever order they came in; an HM kept
  -- whatever its name)
  if GEN == 2 then
    local B = require("src.inventory.Bag")
    local kept, order = save.inventory, save.bagOrder
    save.inventory, save.bagOrder = {}, nil
    local mid
    for id, it in pairs(data.items) do
      local n = type(it) == "table" and tonumber(it.tmNumber)
      if not mid and id:match("^TM_") and n and n > 20 and n < 40 then mid = id end
    end
    for _, id in ipairs({ "HM_SURF", mid, "HM_CUT", "TM_DYNAMICPUNCH", "POTION" }) do B.add(save, id, 1, data) end
    local rows = Inv.bagRows(save, "TM_CASE")
    local ids = {}
    for i, r in ipairs(rows) do ids[i] = r.id end
    T.eq(table.concat(ids, " "), "TM_DYNAMICPUNCH " .. tostring(mid) .. " HM_CUT HM_SURF",
         "Gold / Silver / Crystal's TM pocket: TMs by number, HMs after, as the game's")
    local hm = data.items.HM_CUT
    local was = hm.name
    hm.name = "ひでんマシン01"
    local cut
    for _, r in ipairs(Inv.bagRows(save, "TM_CASE")) do if r.id == "HM_CUT" then cut = r end end
    hm.name = was
    T.check(cut and cut.important and not Inv.deposit(save, "TM_CASE", 3, 1), "an HM kept, whatever its name")
    save.inventory, save.bagOrder = kept, order
  end
  local closed = 0
  local c
  if GEN == 2 then
    c = Screens.build(game, "Gen2MartMenu", { save = save, items = data.items, marts = data.gen2Marts, martType = 0,
                                              martId = 0, onClose = function() stack:pop(); closed = closed + 1 end })
  else
    c = Screens.build(game, "ShopMenu", { "POKE_BALL", "POTION", "ANTIDOTE" }, function() closed = closed + 1 end)
  end
  T.check(type(c) == "table" and c.open ~= nil, "a shop counter: ours (a carrier)")
  stack:push(c)
  frame(2)
  T.check(Tm.isOpen() and Tm.state().ctx.shop ~= nil, "the Mart opens full screen")
  T.check(Tm.veiling() and Tm.state().veil.phase == "in", "through black from the field")
  unveil()
  T.check(not Tm.veiling(), "  then the shop, still")
  local shopM = Tm.isOpen() and Tm.state().ctx.shop
  local first = shopM and shopM.tabs()[1].rows[1]
  T.check(first ~= nil and first.price > 0, "its goods: " .. tostring(first and first.name))
  Gd.setMoney(save, 100000)
  local had = X._test.mart.inBag(save, first.id)
  local okB = shopM.buy(save, first.id, 2)
  T.check(okB and X._test.mart.inBag(save, first.id) == had + 2 and Gd.money(save) == 100000 - first.price * 2,
          "two bought, at its price")
  frame(30)
  T.check(not Tm.state().winFailed, "the shop draws")
  Tm.state().ctx.done()
  frame(2)
  T.check(Tm.isOpen() and Tm.veiling() and closed == 0, "closing: back through black, the game waiting")
  unveil()
  frame(2)
  T.check(not Tm.isOpen() and closed == 1 and #stack.states == base, "closed: the game's own answer, the stack as it was")
  if GEN == 2 then
    -- (the Underground's bargain stall: its own prices, one of each, buy only)
    local bc = Screens.build(game, "Gen2MartMenu", { save = save, items = data.items, marts = data.gen2Marts,
                                                     martType = 2, onClose = function() stack:pop() end })
    stack:push(bc)
    frame(2)
    local bm = Tm.isOpen() and Tm.state().ctx.shop
    T.check(bm and bm.buyOnly and bm.oneEach and bm.MAX_QTY == 1, "the bargain stall: buy only, one of each")
    local row = bm and bm.tabs()[1].rows[1]
    if row then
      T.check(bm.buy(save, row.id, 5) and save.bargainShop and save.bargainShop[row.id] == true, "bought: marked, as the game marks it")
      T.check(select(2, bm.buy(save, row.id, 1)) == "gone", "then sold out")
    end
    if Tm.isOpen() then Tm.state().ctx.done() end
    unveil()
    frame(2)
    T.eq(#stack.states, base, "the stack as it was")
  end
  -- (another mod's goods: added as Diamond Digging adds its Mining Tools, by wrapping the game's own screen --
  -- ShopMenu.new's stock on Gen 1, MartMenu.buildEntries on Gen 2 -- are on our counter too; a key item one at a
  -- time, sold out once in the Bag; nothing of the game's screen shown while its list is read)
  do
    local TOOL = "WOOS_TOOLS"
    data.items[TOOL] = GEN == 2 and { name = "WOOS TOOLS", price = 500, pocket = "KEY_ITEM" }
      or { name = "WOOS TOOLS", price = 500, keyItem = true }
    local restore
    if GEN == 2 then
      local M = require("src.ui.gen2.MartMenu")
      local be = M.buildEntries
      M.buildEntries = function(self, ...)
        local r = be(self, ...)
        if self.martType ~= "BARGAIN" then
          self.entries[#self.entries + 1] = { id = TOOL, name = "WOOS TOOLS", price = 500 }
          self.entries[#self.entries + 1] = { id = "NO_SUCH_ITEM", name = "ODD THING", price = 77 }
        end
        return r
      end
      restore = function() M.buildEntries = be end
    else
      local M = require("src.ui.ShopMenu")
      local new = M.new
      M.new = function(g, stock, ...)
        local copy = {}
        for i, id in ipairs(stock) do copy[i] = id end
        copy[#copy + 1] = TOOL
        return new(g, copy, ...)
      end
      restore = function() M.new = new end
    end
    -- (Gen 1's BUY list asks for the game's words as it's made: this test's cart has none of them)
    local lent = {}
    if GEN == 1 then
      data.text = data.text or {}
      for _, k in ipairs({ "CancelTextString", "_PokemartBuyingGreetingText", "_PokemartNotEnoughMoneyText",
                           "_PokemartItemBagFullText", "_PokemartGreetingText", "_PokemartThankYouText" }) do
        if data.text[k] == nil then data.text[k] = k; lent[#lent + 1] = k end
      end
    end
    local said = 0
    local TB = require("src.render.TextBox")
    local tbNew = TB.new
    TB.new = function(...) said = said + 1 return tbNew(...) end
    local mc
    if GEN == 2 then
      mc = Screens.build(game, "Gen2MartMenu", { save = save, items = data.items, marts = data.gen2Marts, martType = 0,
                                                 martId = 0, onClose = function() stack:pop() end })
    else
      mc = Screens.build(game, "ShopMenu", { "POKE_BALL", "POTION" }, function() end)
    end
    TB.new = tbNew
    T.check(#stack.states == base and said == 0, "another mod's goods read: nothing pushed, nothing said")
    stack:push(mc)
    frame(2)
    unveil()
    local m = Tm.isOpen() and Tm.state().ctx.shop
    local tool, odd
    for _, r in ipairs(m and m.tabs()[1].rows or {}) do
      if r.id == TOOL then tool = r end
      if r.id == "NO_SUCH_ITEM" then odd = r end
    end
    T.check(tool ~= nil and tool.one and tool.price == 500 and not tool.soldOut,
            "another mod's key item on the counter, one at a time (" .. tostring(tool and tool.name) .. ")")
    if GEN == 2 then
      T.check(odd ~= nil and odd.price == 77 and odd.name == "Odd Thing", "  an entry with no item of the game's: its own name and price")
    end
    Gd.setMoney(save, 10000)
    local okT = m and m.buy(save, TOOL, 5)
    T.check(okT and X._test.mart.inBag(save, TOOL) == 1 and Gd.money(save) == 9500 and tool.soldOut,
            "  bought: one, for one's price, then sold out")
    if Tm.isOpen() then Tm.state().ctx.done() end
    unveil()
    frame(2)
    T.eq(#stack.states, base, "  the stack as it was")
    local again
    if GEN == 2 then
      again = Screens.build(game, "Gen2MartMenu", { save = save, items = data.items, marts = data.gen2Marts, martType = 0,
                                                    martId = 0, onClose = function() stack:pop() end })
    else
      again = Screens.build(game, "ShopMenu", { "POKE_BALL", "POTION" }, function() end)
    end
    stack:push(again)
    frame(2)
    unveil()
    local m2 = Tm.isOpen() and Tm.state().ctx.shop
    local t2
    for _, r in ipairs(m2 and m2.tabs()[1].rows or {}) do if r.id == TOOL then t2 = r end end
    T.check(t2 and t2.soldOut, "  the next visit, still in the Bag: sold out")
    if Tm.isOpen() then Tm.state().ctx.done() end
    unveil()
    frame(2)
    restore()
    if save.inventory then save.inventory[TOOL] = nil end
    if type(save.bagOrder) == "table" then
      for i = #save.bagOrder, 1, -1 do if save.bagOrder[i] == TOOL then table.remove(save.bagOrder, i) end end
    end
    data.items[TOOL] = nil
    for _, k in ipairs(lent) do data.text[k] = nil end
    T.eq(#stack.states, base, "  the stack as it was")
  end
end

-- ------- the Pokémon Center: the healing machine's monitor over the field while the game's own machine runs
-- (src/healmon.lua, src/gb/pokecenter.lua); these games heal the party in the step that starts the machine, so
-- the team shown is the one read the frame before
do
  local Hm = X._test.pokecenter
  T.check(Hm ~= nil and type(Hm.draw) == "function", "the healing machine's monitor is made")
  local st, TM = Hm.state(), Hm.TIMING
  local field = GEN == 2 and world or overworld
  local function f(n)
    local shown = false
    for _ = 1, n do
      clock = clock + 1 / 60
      shown = Hm.draw(G, VP, clock)
    end
    return shown
  end
  local function maxOf(m) return GEN == 2 and m.maxHp or m.stats.hp end
  local kept = save.party
  save.party = { newMon(GEN == 2 and "CYNDAQUIL" or "PIKACHU", 10), newMon("PIDGEY", 6) }
  for _, m in ipairs(save.party) do m.hp = 1 end
  field.healAnim = nil
  T.check(f(20) == false and st.phase == "off", "the machine idle: nothing over the field")
  -- (the game's step: the party healed, the machine started)
  for _, m in ipairs(save.party) do m.hp = maxOf(m) end
  field.healAnim = { balls = 2, lit = 0, timer = 0 }
  T.check(f(1) == true and st.phase == "on" and st.n == 2, "the machine starts: the monitor on, the two of them")
  T.check(st.team[1].hp == 1 and st.team[1].max == maxOf(save.party[1]) and st.team[1].name ~= "",
    "their health as it came in, though the game healed them in that step")
  f(math.ceil((TM.line + TM.open) * 60) + 2)
  field.healAnim.lit = 1
  f(1)
  T.check(st.lit == 1 and st.fillAt == nil, "a ball lit: its row, the bars waiting")
  field.healAnim.lit = 2
  f(1)
  T.check(st.lit == 2 and st.fillAt ~= nil, "the last ball: the bars about to fill")
  f(math.ceil((TM.wait + TM.fill * 0.5) * 60))
  local kb = math.huge
  for _ = 1, 4 do
    collectgarbage("collect")
    collectgarbage("stop")
    local k0 = collectgarbage("count")
    f(20)
    kb = math.min(kb, (collectgarbage("count") - k0) / 20)
    collectgarbage("restart")
  end
  T.check(kb < 0.5, ("the monitor's draw %.3f KB a frame"):format(kb))
  f(math.ceil((TM.fill + TM.step * 2) * 60))
  T.check(Hm.healthOf(2, clock) == maxOf(save.party[2]) and st.team[2].fullAt ~= nil and st.offAt == nil, "full, the machine still running: it stays")
  field.healAnim = nil
  f(math.ceil(TM.linger * 60) + 4)
  T.check(st.offAt ~= nil, "the machine done: it folds away")
  T.check(f(math.ceil((TM.fold + TM.dot) * 60) + 3) == false and st.phase == "off", "gone: the field alone")
  if GEN == 2 then
    -- (the Hall of Fame's machine isn't a heal)
    field.healAnim = { balls = 2, lit = 0, timer = 0, hof = true }
    T.check(f(10) == false and st.phase == "off", "the Hall of Fame's machine: no monitor")
    field.healAnim = nil
  end
  save.party = kept
  f(2)
end

-- ------- Gen 3's item pictures (src/gb/gen3_icons.lua): these games' items matched to Gen 3's numbers
do
  local Gi = X._test.env.gen3Icons
  T.check(Gi ~= nil, "Gen 3's item pictures: made")
  if Gi then
    T.eq(Gi.number("POTION"), 13, "Potion: by name")
    T.eq(Gi.number("POKE_BALL"), 4, "Poké Ball")
    T.eq(Gi.number("PARLYZ_HEAL"), 18, "Parlyz Heal: Gen 3's Paralyze Heal")
    T.eq(Gi.number("THUNDERSTONE"), 96, "Thunderstone: Thunder Stone")
    T.eq(Gi.number("NOT_AN_ITEM"), nil, "an unknown item: none (its tile)")
    T.eq(Gi.number(nil), nil, "no id: none")
    if GEN == 1 then
      T.eq(Gi.number("TM_MEGA_PUNCH"), 293, "TM01 Mega Punch (Normal): a Normal disc")
      T.eq(Gi.number("TM_ICE_BEAM"), 295, "Ice Beam (Ice): an Ice disc")
      T.eq(Gi.number("HM_SURF"), 341, "HM Surf (Water): HM03's")
    else
      T.eq(Gi.number("TM_DYNAMICPUNCH"), 289, "TM01 DynamicPunch (Fighting): a Fighting disc")
      T.eq(Gi.number("TM_FURY_CUTTER"), nil, "Fury Cutter (Bug): Gen 3 has no Bug disc, its tile")
      T.eq(Gi.number("HM_WHIRLPOOL"), 341, "HM Whirlpool (Water): a Water HM")
      T.eq(Gi.number("MIRACLEBERRY"), 141, "MiracleBerry: the Lum Berry")
    end
    -- (headless: no image module, so no picture is found and the tile is drawn, as with no Gen 3 game)
    T.eq(Gi.source(), nil, "headless: no Gen 3 pictures")
    T.eq(Gi.draw(X._test.kit.graphics(), "POTION", 0, 0, 1, 1), false, "and nothing drawn")
    local ok, drawn = pcall(X._test.env.itemIcon, "POTION", 0, 0, 20, 1)
    T.check(ok and drawn == true, "the item's picture: its tile, told as drawn (the Bag paints nothing over it)")
  end
end

-- ------- the map's objectives (src/gb/objectives.lua): each place's from the cart, ticked from the save
do
  local O = X._test.env.objectives
  T.check(O ~= nil, "the map's objectives: made")
  -- (the option: on / spoilers / off, as the map reads it; off, no card at all)
  do
    local o = run.loader.modOptions.woob_os or {}
    run.loader.modOptions.woob_os = o
    T.eq(O and O.mode(), "on", "Map Objectives: on by default")
    o.mapObjectives = "spoilers"
    T.eq(O and O.mode(), "spoilers", "spoilers")
    o.mapObjectives = "off"
    T.eq(O and O.mode(), "off", "off")
    o.mapObjectives = nil
  end
  local idx = O and O.index()
  T.check(type(idx) == "table" and next(idx) ~= nil, "read from the cart")
  local function find(kind, word)
    for sec, b in pairs(idx or {}) do
      for _, e in ipairs(b[kind] or {}) do
        local w = e.name or e.beat or e.kind
        if tostring(w):find(word, 1, true) then return sec, e end
      end
    end
  end
  local counts = { story = 0, gym = 0, key = 0, people = 0, shops = 0 }
  for _, b in pairs(idx or {}) do for k in pairs(counts) do counts[k] = counts[k] + #b[k] end end
  print(string.format("  objectives: %d story, %d gyms / Elite Four, %d key items, %d people, %d shops",
    counts.story, counts.gym, counts.key, counts.people, counts.shops))
  -- (a department store's floors by what each sells, from the bottom up)
  do
    local store
    for _, b in pairs(idx or {}) do
      local n = 0
      for _, e in ipairs(b.shops or {}) do if e.floor then n = n + 1 end end
      if n >= 3 then store = b end
    end
    local names = {}
    for _, e in ipairs(store and store.shops or {}) do names[#names + 1] = e.name end
    local seq = table.concat(names, " | ")
    print("  the department store: " .. seq)
    local vend = {}
    for sec, b in pairs(idx or {}) do
      for _, e in ipairs(b.shops or {}) do
        if e.name:find("Vendor", 1, true) or e.name:find("Fresh Water", 1, true) then vend[#vend + 1] = sec .. ": " .. e.name end
      end
    end
    table.sort(vend)
    print("  vendors: " .. table.concat(vend, " | "))
    local up, last = true, 0
    for f in seq:gmatch("(%d)F") do
      if tonumber(f) < last then up = false end
      last = tonumber(f)
    end
    T.check(seq:find("TMs", 1, true) and seq:find("Battle Items", 1, true) and up and last >= 4,
            "a department store's floors by what each sells, bottom up")
  end
  if GEN == 2 then
    local sec, g = find("gym", "Falkner")
    T.check(sec == "lm6" and g.flag == "EVENT_BEAT_FALKNER", "Falkner at Violet City, done by beating him ("
      .. tostring(sec) .. ", " .. tostring(g and g.flag) .. ")")
    T.check(counts.gym >= 20, "every Gym Leader and the Elite Four (" .. counts.gym .. ")")
    local ks, k = find("key", "Squirtbottle")
    T.check(ks ~= nil and k.flag == "EVENT_GOT_SQUIRTBOTTLE", "the SquirtBottle, done by its event (" .. tostring(k and k.flag) .. ")")
    T.check(find("key", "HM") ~= nil, "HMs among the key items")
    T.check(find("people", "nameRater") ~= nil, "the Name Rater")
    T.check(find("people", "daycare") ~= nil, "the Day Care")
    T.check(find("story", "elm") ~= nil and find("story", "radioTower") ~= nil, "the story's beats, placed")
    T.check(counts.shops >= 10, "the marts (" .. counts.shops .. ")")
    local fk
    for _, e in ipairs(O.at("lm6", save, false) or {}) do if e.kind == "gym" then fk = e end end
    T.check(fk ~= nil and fk.done == false and fk.label:find("Falkner") ~= nil, "Violet City: Falkner, not yet ("
      .. tostring(fk and fk.label) .. ")")
    local id
    for i, n in ipairs(data.gen2Constants.eventFlagOrder) do if n == "EVENT_BEAT_FALKNER" then id = i - 1 end end
    -- (the World's own flags for the save in play; another save's kept bytes)
    local get = world.events.get
    world.events.get = function(_, i) return i == id end
    for _, e in ipairs(O.at("lm6", save, false) or {}) do if e.kind == "gym" then fk = e end end
    T.check(fk ~= nil and fk.done == true, "and done once beaten (the World's flags)")
    world.events.get = get
    local other = { events = { [math.floor(id / 8)] = 2 ^ (id % 8) } }
    for _, e in ipairs(O.at("lm6", other, false) or {}) do if e.kind == "gym" then fk = e end end
    T.check(fk ~= nil and fk.done == true, "and another save's, from its kept flags")
    -- (Red at Mt. Silver: his flag set again after the Champion's)
    local rs, re = find("story", "red")
    T.check(rs ~= nil and re.all and re.all[1] == "EVENT_RED_IN_MT_SILVER", "Red at Mt. Silver ("
      .. tostring(rs) .. ")")
    if rs then
      local ids = {}
      for i, n in ipairs(data.gen2Constants.eventFlagOrder) do ids[n] = i - 1 end
      local on = {}
      world.events.get = function(_, i) return on[i] == true end
      local function redDone()
        for _, e in ipairs(O.at(rs, save, true) or {}) do
          if e.kind == "story" and e.label == X._test.i18n("map.obj.story.red") then return e.done end
        end
      end
      on[ids.EVENT_RED_IN_MT_SILVER] = true
      T.eq(redDone(), false, "a new game's hidden Red: not yet")
      on[ids.EVENT_RED_IN_MT_SILVER], on[ids.EVENT_BEAT_CHAMPION_LANCE] = nil, true
      T.eq(redDone(), false, "after the Hall of Fame, waiting: not yet")
      on[ids.EVENT_RED_IN_MT_SILVER] = true
      T.eq(redDone(), true, "beaten: done")
      world.events.get = get
    end
    T.check(find("people", "lucky") ~= nil, "the Lucky Number Show, by its name")
  else
    local sec, g = find("gym", "Brock")
    T.check(sec == "PEWTER_CITY" and g.flags[1] == "EVENT_BEAT_BROCK", "Brock at Pewter City, done by beating him ("
      .. tostring(sec) .. ")")
    T.check(counts.gym >= 12, "the Gym Leaders and the Elite Four (" .. counts.gym .. ")")
    T.eq(find("key", "Bicycle"), "CERULEAN_CITY", "the Bicycle at Cerulean City")
    T.check(find("key", "HM01") ~= nil, "HM01 Cut, from the captain's script")
    T.eq(find("people", "nameRater"), "LAVENDER_TOWN", "the Name Rater at Lavender Town")
    T.eq(find("story", "pokedex"), "PALLET_TOWN", "the Pokédex at Pallet Town")
    T.check(counts.shops >= 8, "the marts (" .. counts.shops .. ")")
    local bk
    for _, e in ipairs(O.at("PEWTER_CITY", save, false) or {}) do if e.kind == "gym" then bk = e end end
    T.check(bk ~= nil and bk.done == false, "Pewter City: Brock, not yet")
    save.flags = save.flags or {}
    save.flags.EVENT_BEAT_BROCK = true
    for _, e in ipairs(O.at("PEWTER_CITY", save, false) or {}) do if e.kind == "gym" then bk = e end end
    T.check(bk ~= nil and bk.done == true, "and done once beaten")
    save.flags.EVENT_BEAT_BROCK = nil
  end
  -- (every label made, nothing missing a word)
  local missing = 0
  for sec in pairs(idx or {}) do
    for _, e in ipairs(O.at(sec, save, true) or {}) do
      if type(e.label) ~= "string" or e.label == "" or e.label:find("^map%.obj") then
        missing = missing + 1
        if missing < 4 then print("  no words: " .. tostring(e.label)) end
      end
    end
  end
  T.eq(missing, 0, "every entry has its words")
  -- (the small card: too long, its shops and people run on together)
  local V = O and O.view
  local long = {}
  for k = 1, 3 do long[#long + 1] = { kind = "gym", label = "Leader " .. k, done = false } end
  for k = 1, 8 do long[#long + 1] = { kind = "shop", label = "Shop " .. k } end
  local same = V and V.fit(long, 300, 400)
  T.check(same == long, "room for it all: the list as it is")
  local folded = V and V.fit(long, 86, 40) or {}
  local shops, boxed = 0, 0
  for _, e in ipairs(folded) do
    if e.kind == "shop" then shops = shops + 1 end
    if e.done ~= nil then boxed = boxed + 1 end
  end
  T.check(shops >= 1 and shops < 8 and boxed == 3 and folded[4].label:find("Shop 1 · Shop 2", 1, true) ~= nil,
          "too long: the shops run on together (" .. shops .. " lines), the boxed a line each")
  -- (an entry too long for its column goes on over the next lines, inside the card: words, or characters when
  -- there are no spaces)
  local wordy = "Stop the villains at the very top of the volcano before they wake the legend sleeping under it"
  local cjk = string.rep("\227\129\130", 40)
  local wl = V and V.lines({ { kind = "story", label = wordy, done = false }, { kind = "people", label = cjk } }, 86) or {}
  local words, story, ppl, firstBoxed = {}, 0, 0, false
  for i, e in ipairs(wl) do
    if e.kind == "story" then
      story = story + 1
      words[#words + 1] = e.label
      if i == 1 then firstBoxed = e.done == false and not e.cont end
      if i > 1 and not (e.cont and e.boxed) then firstBoxed = false end
    else
      ppl = ppl + 1
    end
  end
  T.check(story > 1 and firstBoxed and table.concat(words, " ") == wordy,
          "a long objective over " .. story .. " lines, its box on the first, all its words kept")
  T.check(ppl > 1, "a line with no spaces broken between its characters (" .. ppl .. " lines)")
  -- (still too many for a small card: "+N more", counted; the card's room for it all once it's wide)
  do
    local five = { { kind = "key", label = "Powder Jar", done = false }, { kind = "people", label = "Move Tutor" },
                   { kind = "people", label = "Name Rater" }, { kind = "shop", label = "Poke Mart" },
                   { kind = "shop", label = "Market stalls" } }
    -- (a card just tall enough, somewhere a fraction off a whole unit: every entry drawn, no "+N more")
    local f = V.fit(five, 86, 200)
    local hh = V.height(f, 86, 200)
    local okF, left = pcall(V.draw, f, 13.37, 17.913, 86, hh, 0, nil, 1)
    T.check(okF and left == 0, "a card just tall enough holds them all (" .. tostring(left) .. " left over)")
  end
  local many = {}
  for k = 1, 40 do many[#many + 1] = { kind = "gym", label = "Leader " .. k, done = false } end
  local okD, hidden = pcall(V.draw, V.fit(many, 86, 40), 0, 0, 86, 40, 0, nil, 1)
  T.check(okD and type(hidden) == "number" and hidden > 0, "too many for the card: +" .. tostring(hidden) .. " more")
  local wideH = V.height(V.fit(many, 300, 1e6), 300, 1e6)
  local okW, none = pcall(V.draw, V.fit(many, 300, wideH), 0, 0, 300, wideH, 0, nil, 1)
  T.check(okW and none == 0, "opened wide and tall: all of them (" .. tostring(none) .. " left over)")
  if os.getenv("OBJ_DUMP") then
    local secs = {}
    for sec in pairs(idx or {}) do secs[#secs + 1] = sec end
    table.sort(secs)
    for _, sec in ipairs(secs) do
      local parts = {}
      for _, e in ipairs(O.at(sec, save, true) or {}) do parts[#parts + 1] = e.kind:sub(1, 1) .. ":" .. e.label end
      print(sec, table.concat(parts, " | "))
    end
  end
end

-- ------- OPTIONS, modern (src/gb/options.lua): the game's screen's place taken, its rows ours, answered as it would
do
  local Tm = X._test.townmap
  local Go = X._test.gbOptions
  T.check(Go ~= nil, "OPTIONS: the takeover made")
  local id = GEN == 2 and "Gen2OptionsMenu" or "OptionsMenu"
  local base0 = #stack.states
  local done, cancelled = 0, 0
  game.options = game.options or save.options or {}
  save.options = save.options or game.options
  local opts = GEN == 2 and { options = game.options, onDone = function() done = done + 1; stack:pop() end }
    or { onCancel = function() cancelled = cancelled + 1 end }
  local writes = 0
  game.writeOptions = function() writes = writes + 1 end
  game.persistOptions = game.writeOptions
  game.applyOptions = function() end
  local c = Screens.push(game, id, opts)
  T.check(type(c) == "table" and c.opts ~= nil, "OPTIONS: ours (a carrier in its place)")
  frame(2)
  local st = Tm and Tm.isOpen() and Tm.state()
  T.check(st and st.ctx.app == "options", "the window open, full screen")
  local W = st and st.win
  local ws = W and W.state
  local P = ws and ws.pages[#ws.pages]
  T.check(P ~= nil and #P.rows >= 4, "the top page: the game's rows (" .. tostring(P and #P.rows) .. ")")
  local groups, wr = 0, nil
  for _, r in ipairs(P and P.rows or {}) do
    if r.kind == "group" then groups = groups + 1 end
    if r.id == "woob_os" then wr = r end
  end
  T.check(groups >= 3, "the game's pages (speed, video, audio...): " .. groups)
  T.check(wr ~= nil and wr.modName == "Mod" and wr.label == "WoobOS", "WoobOS's row: its name, tagged ("
    .. tostring(wr and wr.label) .. ", " .. tostring(wr and wr.modName) .. ")")
  local tagged = 0
  for _, r in ipairs(P and P.rows or {}) do if r.modName then tagged = tagged + 1 end end
  T.eq(tagged, 1, "only the mod's row tagged")
  -- (the speed page: A opens it; its text speed steps and the game keeps it)
  local gi
  for i, r in ipairs(P and P.rows or {}) do if r.id == "group.speed" then gi = i end end
  T.check(gi ~= nil, "the SPEED page")
  if gi then
    P.cur = gi
    pressedNow = { a = true }
    frame(1)
    frame(2)
    local P2 = ws.pages[#ws.pages]
    T.check(#ws.pages == 2 and P2 ~= P, "A: the page opened (" .. tostring(P2 and P2.title) .. ")")
    local ti
    for i, r in ipairs(P2.rows) do if r.id == "textSpeed" then ti = i end end
    T.check(ti ~= nil and P2.rows[ti].valueText ~= nil, "Text speed with its value ("
      .. tostring(ti and P2.rows[ti].valueText) .. ")")
    if ti then
      P2.cur = ti
      local before = save.options.textSpeed or game.options.textSpeed
      local v0 = P2.rows[ti].valueText
      pressedNow = { right = true }
      frame(1)
      frame(2)
      local after = save.options.textSpeed or game.options.textSpeed
      T.check(after ~= before and P2.rows[ti].valueText ~= v0, "Right: it changes (" .. tostring(before) .. " -> "
        .. tostring(after) .. ", " .. tostring(v0) .. " -> " .. tostring(P2.rows[ti].valueText) .. ")")
      T.check(writes > 0, "and the game keeps it")
      pressedNow = { left = true }
      frame(1)
    end
    pressedNow = { b = true }
    frame(1)
    T.eq(#ws.pages, 1, "B: back to the top")
  end
  -- (CONTROLS: a page of ours in this window -- src/controls_screen.lua over the engine's own rebinding -- not the
  -- game's screen on the stack; on the top page or in one of the game's own)
  do
    local Input = require("src.core.Input")
    local function controlsAt(pg)
      for i, r in ipairs(pg.rows) do if r.id == "controls" then return i end end
    end
    local depth = 1
    local ci = controlsAt(P)
    if not ci then
      for i, r in ipairs(P.rows) do
        if not ci and r.kind == "group" then
          P.cur = i
          pressedNow = { a = true }
          frame(1)
          frame(2)
          local Pg = ws.pages[#ws.pages]
          ci = Pg ~= P and controlsAt(Pg) or nil
          if ci then depth = 2 elseif Pg ~= P then pressedNow = { b = true } frame(1) frame(1) end
        end
      end
    end
    local Pc = ws.pages[#ws.pages]
    T.check(ci ~= nil, "the game's Controls row")
    if ci then
      local stackN = #stack.states
      Pc.cur = ci
      pressedNow = { a = true }
      frame(1)
      frame(3)
      local CP = ws.pages[#ws.pages]
      T.check(#ws.pages == depth + 1 and CP.kind == "controls" and #stack.states == stackN,
              "A on Controls: a page of ours, nothing left on the game's stack")
      local ra
      for _, r in ipairs(CP.rows) do if r.id == "bind.a" then ra = r end end
      T.check(ra and ra.keyText == "Z" and ra.padText == "A" and #CP.rows == (GEN == 2 and 11 or 11),
              "a row for each button (" .. #CP.rows .. " rows; A: " .. tostring(ra and ra.keyText) .. " / "
              .. tostring(ra and ra.padText) .. ")")
      for i, r in ipairs(CP.rows) do if r.id == "bind.a" then CP.cur = i end end
      pressedNow = { a = true }
      frame(1)
      T.check(CP.busy() ~= nil, "A on a button: waiting for a press")
      local ev = Input.captureEvents
      ev[#ev + 1] = { kind = "key", phase = "pressed", value = "k" }
      ev[#ev + 1] = { kind = "key", phase = "released", value = "k" }
      frame(3)
      local b = save.options.bindings and save.options.bindings.a
      T.check(CP.busy() == nil and type(b) == "table" and b.key == "k" and ra.keyText == "K" and ra.isSet,
              "a key pressed and let go: A is on it, in the save's options")
      pressedNow = { select = true }
      frame(1)
      frame(2)
      T.check(ra.keyText == "Z" and not ra.isSet, "SELECT: back on its own key")
      local apply, applied = Input.applyBindings, 0
      Input.applyBindings = function() applied = applied + 1 end
      pressedNow = { b = true }
      frame(1)
      Input.applyBindings = apply
      T.check(#ws.pages == depth and applied == 1, "B: back, the bindings handed to the input")
      frame(2)
    end
    while #ws.pages > 1 do
      pressedNow = { b = true }
      frame(1)
      frame(1)
    end
  end
  pressedNow = { b = true }
  frame(1)
  frame(2)
  T.check(not Tm.isOpen(), "B at the top: closed")
  if GEN == 2 then T.eq(done, 1, "the game told once (onDone; it pops ours)")
  else T.eq(cancelled, 1, "the game told once (onCancel)") end
  T.eq(#stack.states, base0, "the stack as it was")
  -- (the switch off: the game's own)
  run.loader.modOptions.woob_os = { menuOptions = false }
  local own = Screens.build(game, id, GEN == 2 and { options = game.options, onDone = noop } or {})
  T.check(type(own) == "table" and own.opts == nil and own.rows ~= nil, "Options off: the game's own")
  run.loader.modOptions.woob_os = nil
end

-- ------- MODS, modern (src/mods_screen.lua): the "ManagerState" screen ours, START's and OPTIONS' alike
do
  local Tm = X._test.townmap
  local Mm = X._test.modsScreen
  local base0 = #stack.states
  -- (a switch flipped is kept by the loader in the engine's options file: not from a test)
  local saveState = run.loader._saveState
  run.loader._saveState = function() end
  local c = Screens.push(game, "ManagerState")
  T.check(type(c) == "table" and c.screenId == nil, "MODS: a carrier of ours in its place, no screen id")
  frame(2)
  local ws = Tm.isOpen() and Tm.state().win and Tm.state().win.state
  local P = ws and ws.pages[#ws.pages]
  T.check(Mm and Mm.isOpen() and P ~= nil, "the window open, full screen")
  local wr
  for _, r in ipairs(P and P.rows or {}) do if r.id == "woob_os" then wr = r end end
  T.check(wr ~= nil and wr.section == "Interface" and wr.chip and wr.chip.on == true, "WoobOS under Interface, on")
  -- (F10 again: ours closes, as the game's toggles)
  Screens.push(game, "ManagerState")
  frame(3)
  T.check(not Tm.isOpen() and not Mm.isOpen(), "F10 again: closed")
  T.eq(#stack.states, base0, "the stack as it was")
  -- (B: closed, the carrier gone)
  Screens.push(game, "ManagerState")
  frame(2)
  pressedNow = { b = true }
  frame(1)
  frame(2)
  T.check(not Tm.isOpen(), "B: closed")
  T.eq(#stack.states, base0, "the stack as it was")
  -- (the switch off: the game's own)
  run.loader.modOptions.woob_os = { menuMods = false }
  local own = Screens.build(game, "ManagerState")
  T.check(type(own) == "table" and own.screen == "list", "Mods off: the game's own")
  run.loader.modOptions.woob_os = nil
  run.loader._saveState = saveState
end

-- ------- the staged scenes (src/gb/scenes.lua): an evolution, a first catch's page, a nickname -- ours, full screen
do
  local Ts = X._test.sceneHost
  T.check(Ts ~= nil and X._test.scenes ~= nil, "the scenes: made")
  local base0 = #stack.states
  -- (A now and then, until `done`)
  local function drive(done, limit)
    for i = 1, limit or 4000 do
      if done() then return true end
      if i % 12 == 0 then pressedNow = { a = true } end
      frame(1)
    end
    return done()
  end
  local function sceneState() return Ts.isOpen() and Ts.state() and Ts.state().win and Ts.state().win.state end
  -- (the keyboard: a name typed, then OK)
  local function typeName(text)
    local ok = drive(function() local s = sceneState() return s ~= nil and s.kb ~= nil end, 1500)
    local s = sceneState()
    if not (ok and s and s.kb) then return false end
    s.kb.text = text
    pressedNow = { start = true }
    frame(1)
    pressedNow = { a = true }
    frame(1)
    return true
  end

  -- an evolution
  local evoMon = newMon("PIDGEY", 18)
  local evolved, result = 0, nil
  if GEN == 1 then
    require("src.pokemon.Evolution").evolve(game, evoMon, "PIDGEOTTO", function() evolved = evolved + 1 end, "LEVEL", false)
  else
    save.party[3] = evoMon
    Screens.push(game, "Gen2EvolutionAnim", { mon = evoMon, entry = { into = "PIDGEOTTO", method = "EVOLVE_LEVEL" },
      index = 3, party = save.party, save = save, onDone = function(r)
        evolved, result = evolved + 1, r
        stack:pop()
      end })
    frame(2)
  end
  T.check(Sh.sceneOpen("evolution"), "an evolution: ours, full screen")
  T.check(drive(function() return evolved > 0 and not Ts.isOpen() end), "it plays through, the game told once ("
    .. evolved .. ")")
  local now = GEN == 2 and save.party[3] or evoMon
  T.check(now and now.species == "PIDGEOTTO", "and the Pokémon evolved (" .. tostring(now and now.species) .. ")")
  if GEN == 2 then
    T.check(result and result.canceled == false and result.evolved == save.party[3], "the game's result: evolved, its record")
    save.party[3] = nil
  end
  T.eq(#stack.states, base0, "the stack as it was")

  -- a first catch's page, its question answered there (a name), the battle's then not asked
  local caught = newMon("RATTATA", 4)
  local fakeBattle
  if GEN == 1 then
    fakeBattle = setmetatable({ isBattleState = true, enemy = { mon = caught }, game = game },
                              { __index = require("src.battle.BattleState") })
  else
    fakeBattle = setmetatable({ screenId = "Gen2BattleState", isBattle = true, battle = { enemy = caught }, game = game,
                                advanceQueue = function(self) self.advanced = true end,
                                update = function() end },
                              { __index = require("src.ui.gen2.BattleState") })
  end
  table.insert(stack.states, fakeBattle)
  local base1 = #stack.states
  local pageDone = 0
  if GEN == 1 then
    Screens.push(game, "DexEntryMenu", "RATTATA", function() pageDone = pageDone + 1 end)
  else
    Screens.push(game, "Gen2PokedexMenu", { entrySpecies = "RATTATA", newEntry = true, onClose = function()
      pageDone = pageDone + 1
      stack:pop()
    end })
  end
  frame(2)
  T.check(Sh.sceneOpen("caught") and sceneState() and Ts.state().ctx.scene.kind == "dex", "the catch's page: ours")
  T.check(typeName("RATS"), "its question: yes, the keyboard")
  T.check(drive(function() return pageDone > 0 and not Ts.isOpen() end, 600), "the page closes, the game told once")
  T.eq(#stack.states, base1, "the battle on top again")
  local q
  if GEN == 1 then
    q = fakeBattle:askNicknameUI(caught, "RATTATA")
    T.check(type(q) == "table" and q.choice == nil and q.update ~= nil, "the battle's question: not asked")
  else
    fakeBattle:askNickname(caught)
    T.check(fakeBattle.advanced == true and fakeBattle.phase == "resolving", "the battle's question: not asked, on it goes")
  end
  T.eq(caught.nickname, "RATS", "the name from the page")
  -- any other catch: the battle's question on the page, with that one's own facts
  local again = newMon("PIDGEY", 7)
  fakeBattle.advanced, fakeBattle.phase = nil, nil
  local function askAgain(mon)
    if GEN == 1 then stack:push(fakeBattle:askNicknameUI(mon, "PIDGEY")) else fakeBattle:askNickname(mon) end
    frame(2)
  end
  askAgain(again)
  local jobA = Ts.isOpen() and Ts.state().ctx.scene
  T.check(Sh.sceneOpen("caught") and jobA and jobA.first == false and jobA.registered() == nil, "a repeat catch: the page")
  T.check(jobA and jobA.facts and jobA.facts.levelText:find("7") and #jobA.facts.rows >= 1, "with its own level and HP")
  T.check(typeName("ZIP"), "Yes: the keyboard")
  T.check(drive(function() return not Ts.isOpen() and #stack.states == base1 end, 600), "closed, the battle on top again")
  T.eq(again.nickname, "ZIP", "the name on the Pokémon")
  if GEN == 2 then T.check(fakeBattle.advanced == true and fakeBattle.phase == "resolving", "and on it goes") end
  local none = newMon("PIDGEY", 8)
  local nick0 = none.nickname
  fakeBattle.advanced = nil
  askAgain(none)
  T.check(drive(function() local s = sceneState() return s ~= nil and s.words.ask == true end, 1500), "another: asked")
  if sceneState() then sceneState().words.full = true end
  pressedNow = { down = true }
  frame(1)
  T.check(sceneState() and sceneState().words.sel == 2, "Down: No")
  pressedNow = { a = true }
  frame(1)
  T.check(drive(function() return not Ts.isOpen() and #stack.states == base1 end, 900) and none.nickname == nick0, "No: no name, closed")
  -- (our page off: the battle asks as ever)
  local other = newMon("SPEAROW", 4)
  local scenes0 = Sh.openScene
  Sh.openScene = function() return false end
  if GEN == 1 then
    local c = fakeBattle:askNicknameUI(other, "SPEAROW")
    T.check(type(c) == "table" and c.fallback ~= nil, "ours can't open: the game's own to fall back on")
  end
  if GEN == 1 then
    -- (headless the game's own question has no ROM text to say: its error is the game's, not ours)
    local okQ, q2 = pcall(fakeBattle.askNicknameUI, fakeBattle, other, "SPEAROW")
    T.check(okQ and type(q2) == "table", "another catch: ours, or the game's own question")
  else
    fakeBattle.advanced = nil
    fakeBattle:askNickname(other)
    frame(2)
    T.check(not Ts.isOpen() and stack:top() == fakeBattle and fakeBattle.phase == "ask-nickname" and fakeBattle.message ~= nil,
            "ours can't open: the game's own question")
  end
  Sh.openScene = scenes0
  while #stack.states >= base1 do stack:pop() end

  -- a nickname, the naming screen's (a gift, an Egg, the Name Rater)
  local named, gotName = 0, nil
  local gift = newMon("EEVEE", 5)
  if GEN == 1 then
    Screens.push(game, "NamingScreen", { mon = gift, maxLen = 10, onDone = function(n) named, gotName = named + 1, n end })
  else
    Screens.push(game, "Gen2NamingScreen", { type = "nickname", mon = gift, onDone = function(n)
      named, gotName = named + 1, n
      stack:pop()
    end, onCancel = function() named = named + 1 stack:pop() end })
  end
  frame(2)
  T.check(Sh.sceneOpen("caught") and Ts.state().ctx.scene.kind == "name", "a nickname: ours, the keyboard at once")
  T.check(typeName("Vee"), "a name typed")
  T.check(drive(function() return named > 0 and not Ts.isOpen() end, 600), "closed, the game told once")
  T.eq(gotName, "Vee", "with the name")
  T.eq(#stack.states, base0, "the stack as it was")
  -- (the switch off: the game's own)
  run.loader.modOptions.woob_os = { menuCatch = false }
  -- (headless the game's own Gen 2 keyboard can't be built: no menu art -- not ours either way)
  local okOwn, own = pcall(Screens.build, game, GEN == 2 and "Gen2NamingScreen" or "NamingScreen",
                           GEN == 2 and { type = "nickname", mon = gift, onDone = noop } or { mon = gift, onDone = noop })
  T.check(not okOwn or (type(own) == "table" and own.open == nil), "Catch off: the game's own naming screen")
  run.loader.modOptions.woob_os = nil
end

-- ------- the modern menus (src/gb/menus.lua, src/gb/party.lua): the party menu and the summary in the game's places
do
  local Tm = X._test.townmap
  local Mn, Pt = X._test.menus, X._test.party
  T.check(Mn ~= nil and Pt ~= nil, "the modern menus: made")
  local base0 = #stack.states
  local function win() return Tm.isOpen() and Tm.state() and Tm.state().win end
  local function party() local w = win() return w and w.state and w.state.party end
  local function press1(k) pressedNow = { [k] = true } frame(1) frame(1) end
  local keep = save.party
  save.party = { newMon(GEN == 2 and "CYNDAQUIL" or "CHARMANDER", 12), newMon("PIDGEY", 9), newMon("RATTATA", 7) }
  local pty = save.party

  -- START's
  local cancelled = 0
  if GEN == 2 then
    Screens.push(game, "Gen2PartyMenu", { prompt = "choose", submenu = true, onCancel = function()
      cancelled = cancelled + 1
      stack:pop()
    end })
  else
    Screens.push(game, "PartyMenu", { onCancel = function() cancelled = cancelled + 1 end })
  end
  frame(2)
  local P = party()
  T.check(P ~= nil and P.n == 3 and P.c.mode == "list", "START's party menu: ours, the party's cards (" .. tostring(P and P.n) .. ")")
  local card = P and P.cards[1]
  T.check(card and card.t1 == 10 and card.levelText ~= "" and card.maxHp > 1 and card.expText ~= nil,
          "a card: its type, level, HP and the way to the next level")
  -- (its menu: STATS, SWITCH, CANCEL...; SWITCH then another: the order swapped)
  local rows = Pt.actions(P.c, 1)
  local acts = {}
  for _, r in ipairs(rows) do acts[#acts + 1] = r.act end
  T.check(table.concat(acts, ","):find("SUMMARY,SWITCH", 1, true) ~= nil, "its menu: " .. table.concat(acts, ","))
  -- (another mod's rows through ui.party.submenu -- QoL mods' RENAME / RELEARN, a field move the Pokémon doesn't
  -- know: its onSelect called (mon, game) as the game's menus call it, the card read again after)
  do
    local Runtime = require("src.mods.Runtime")
    local real = Runtime.call
    local got, ids
    Runtime.call = function(name, vanilla, ...)
      if name ~= "ui.party.submenu" then return real(name, vanilla, ...) end
      local _, items = ...
      ids = {}
      local out = {}
      for k, r in ipairs(items) do out[k] = r ids[#ids + 1] = tostring(r.id) end
      out[#out + 1] = { id = "QOL_RENAME", label = "RENAME", onSelect = function(m, g)
        got = { m, g }
        if type(m) == "table" then m.nickname = "ZIPPY" end
      end }
      out[#out + 1] = GEN == 2 and { id = "CUT", label = "CUT", fieldMove = true } or { label = "CUT", action = "cut" }
      return out
    end
    local okH, hrows = pcall(Pt.actions, P.c, 1)
    local hook, cut
    for _, r in ipairs(okH and hrows or {}) do
      if r.act == "HOOK" then hook = r end
      if r.act == "CUT" and r.fm then cut = r end
    end
    T.check(hook ~= nil and hook.text == "Rename", "another mod's row: kept, its capitals written as ours ("
            .. tostring(hook and hook.text) .. ")")
    T.check(cut ~= nil, "another mod's field move: kept")
    T.check(table.concat(ids or {}, ","):find("STATS", 1, true) ~= nil, "the rows it's handed carry Gold's ids: "
            .. table.concat(ids or {}, ","))
    local keepName = pty[1].nickname
    press1("a")
    for k, r in ipairs(P.menu and P.menu.rows or {}) do if r.act == "HOOK" then P.menu.sel = k end end
    press1("a")
    Runtime.call = real
    frame(2)
    T.check(got ~= nil and got[1] == pty[1] and type(got[2]) == "table" and got[2].stack ~= nil,
            "its onSelect: (mon, game), as the game's menus call it")
    T.check(P.cards[1] and P.cards[1].name == "ZIPPY", "the card read again after it ran ("
            .. tostring(P.cards[1] and P.cards[1].name) .. ")")
    pty[1].nickname = keepName
    P.view, P.hookRan = "pick", true
    frame(1)
  end
  press1("a")
  T.check(P.view == "menu", "A: the Pokémon's menu")
  local si
  for k, r in ipairs(P.menu.rows) do if r.act == "SWITCH" then si = k end end
  P.menu.sel = si or 1
  press1("a")
  T.check(P.view == "switch", "SWITCH: choosing the other")
  P.cur = 2
  press1("a")
  T.check(pty[1].species == "PIDGEY" and P.view == "pick", "the two traded places")
  T.check(P.swap ~= nil and P.swap.oldA.mon == pty[2] and P.swap.oldB.mon == pty[1], "seen to: the old cards going, the new coming")
  Pt.swap(P.c, 1, 2)
  -- (STATS: the summary inside)
  press1("a")
  for k, r in ipairs(P.menu.rows) do if r.act == "SUMMARY" then P.menu.sel = k end end
  press1("a")
  T.check(P.view == "summary" and P.sum ~= nil, "STATS: the summary, inside the same window")
  press1("b")
  T.check(P.view == "pick", "B: back to the cards")
  press1("b")
  frame(2)
  T.check(not Tm.isOpen() and cancelled == 1, "B: closed, the game told once")
  T.eq(#stack.states, base0, "the stack as it was")

  -- a battle's SWITCH: refused for the one out, a switch for another; the matchups on the cards
  local foe = newMon(GEN == 2 and "TOTODILE" or "SQUIRTLE", 10)
  local fake
  if GEN == 2 then
    fake = { screenId = "Gen2BattleState", isBattle = true, update = function() end, draw = function() end,
             battle = { enemy = foe, player = pty[1], party = pty,
                        battlerTypes = function(_, m) return m.types end } }
  else
    fake = { isBattleState = true, kind = "wild", update = function() end, draw = function() end,
             enemy = { mon = foe, curTypes = { "WATER" } }, player = { mon = pty[1], curTypes = { "FIRE" } } }
  end
  table.insert(stack.states, fake)
  local base1 = #stack.states
  local chosen, refusedOnce = nil, false
  if GEN == 2 then
    local list
    list = Screens.push(game, "Gen2PartyMenu", { prompt = "choose", battle = true, battleSubmenu = true, party = pty,
      save = save, onCancel = function() stack:pop() end,
      onChoose = function(index, mon)
        if mon == fake.battle.player then
          refusedOnce = true
          return list:refuse("Already out!")
        end
        stack:pop()
        chosen = index
      end })
  else
    Screens.push(game, "PartyMenu", { battle = fake, party = pty, keepOpen = true, onSwitch = function(mon, menu)
      if mon == fake.player.mon then
        refusedOnce = true
        return menu:refuse("Already out!")
      end
      menu:close()
      chosen = mon
    end })
  end
  frame(2)
  P = party()
  T.check(P ~= nil and P.c.battle and P.c.mode == "battle_switch", "a battle's party menu: ours")
  local c1 = P and P.cards[1]
  T.check(c1 and c1.defK == 2 and c1.atkK ~= nil, "the matchups: Water on Fire 2x against it, its moves on the foe ("
    .. tostring(c1 and c1.atkK) .. " / " .. tostring(c1 and c1.defK) .. ")")
  -- (the one out: refused, ours stays)
  P.cur = 1
  press1("a")
  P.menu.sel = 1
  press1("a")
  T.check(refusedOnce and Tm.isOpen() and P.prompt ~= nil and P.prompt.kind == "msg", "the one out: the game's words, ours stays")
  press1("a")
  -- (another: switched, ours gone, the battle on top)
  P.cur = 2
  press1("a")
  P.menu.sel = 1
  press1("a")
  frame(2)
  T.check(not Tm.isOpen() and (chosen == 2 or chosen == pty[2]), "another: the game's choice (" .. tostring(chosen) .. ")")
  T.eq(#stack.states, base1, "the battle on top again")
  for i = #stack.states, 1, -1 do if stack.states[i] == fake then table.remove(stack.states, i) end end

  -- the summary from the game's own screens (the PC's STATS)
  local sumClosed = 0
  if GEN == 2 then
    Screens.push(game, "Gen2SummaryMenu", { party = pty, index = 2, onClose = function()
      sumClosed = sumClosed + 1
      stack:pop()
    end })
  else
    Screens.push(game, "SummaryMenu", pty[2])
  end
  frame(2)
  local w = win()
  T.check(w and w.state and w.state.page == "summary" and w.state.sum and w.state.sum.i == 2, "the summary: ours, on that Pokémon")
  press1("b")
  frame(2)
  T.check(not Tm.isOpen() and (GEN == 1 or sumClosed == 1), "B: closed, the game told")
  T.eq(#stack.states, base0, "the stack as it was")
  -- (the switch off: the game's own)
  run.loader.modOptions.woob_os = { menuParty = false }
  local okOwn, own = pcall(Screens.build, game, GEN == 2 and "Gen2PartyMenu" or "PartyMenu",
                           GEN == 2 and { prompt = "choose", submenu = true, onCancel = noop } or { onCancel = noop })
  T.check(not okOwn or (type(own) == "table" and own.woobOsMenu == nil), "Pokémon Menu off: the game's own")
  run.loader.modOptions.woob_os = nil
  save.party = keep
end

-- ------- with the transitions on (a canvas stood in: headless there's none, so everything above closed at once):
-- a close the game asks for is still at once -- its next step pops whatever is on top -- and a scene's answer comes
-- only once the scene is off the stack (AUDIT_TODO C1, C2)
do
  local Tm, Ts = X._test.townmap, X._test.sceneHost
  G.newCanvas = function() return { getDimensions = function() return 480, 432 end } end
  G.getDimensions = function() return 480, 432 end
  Tm._canGrow, Ts._canGrow = nil, nil
  T.check(Tm.canGrow() and Ts.canGrow(), "a canvas stood in: the transitions run")
  local function win() return Tm.isOpen() and Tm.state() and Tm.state().win end
  local function party() local w = win() return w and w.state and w.state.party end
  local function press1(k) pressedNow = { [k] = true } frame(1) frame(1) end
  local keep = save.party
  save.party = { newMon(GEN == 2 and "CYNDAQUIL" or "CHARMANDER", 12), newMon("PIDGEY", 9), newMon("RATTATA", 7) }
  local pty = save.party
  local base0 = #stack.states

  -- (a battle's switch: the game closes ours itself, then its next step)
  local foe = newMon("STARYU", 10)
  local fake
  if GEN == 2 then
    fake = { screenId = "Gen2BattleState", isBattle = true, update = function() end, draw = function() end,
             battle = { enemy = foe, player = pty[1], party = pty, battlerTypes = function(_, m) return m.types end } }
  else
    fake = { isBattleState = true, kind = "wild", update = function() end, draw = function() end,
             enemy = { mon = foe, curTypes = { "WATER" } }, player = { mon = pty[1], curTypes = { "FIRE" } } }
  end
  table.insert(stack.states, fake)
  local base1 = #stack.states
  local chosen, topAtAnswer = nil, nil
  if GEN == 2 then
    Screens.push(game, "Gen2PartyMenu", { prompt = "choose", battle = true, battleSubmenu = true, party = pty,
      save = save, onCancel = function() stack:pop() end,
      onChoose = function(index)
        stack:pop()
        chosen, topAtAnswer = index, stack:top()
      end })
  else
    Screens.push(game, "PartyMenu", { battle = fake, party = pty, keepOpen = true, onSwitch = function(mon, menu)
      menu:close()
      chosen, topAtAnswer = mon, stack:top()
    end })
  end
  frame(20)
  local P = party()
  T.check(P ~= nil and not Tm.growing(), "a battle's party menu with the transitions: ours, grown in")
  P.cur = 2
  press1("a")
  P.menu.sel = 1
  press1("a")
  T.check(chosen ~= nil and not Tm.isOpen(), "the game closes it: gone at once, not after the shrink")
  T.check(topAtAnswer == fake, "the game's next step finds its battle on top, not ours")
  frame(2)
  T.eq(#stack.states, base1, "the battle on top again: no carrier left behind")
  for i = #stack.states, 1, -1 do if stack.states[i] == fake then table.remove(stack.states, i) end end

  -- (Gen 1: a script's own party list -- the Day Care, the Name Rater)
  if GEN == 1 then
    local picked
    stack:push(require("src.ui.PartyMenu").new(game, { pickOnly = true, onSwitch = function(mon) picked = mon end,
                                                        onCancel = function() end }))
    frame(20)
    local Pl = win() and win().state.party
    Pl.cur = 2
    press1("a")
    frame(2)
    T.check(picked == save.party[2] and not Tm.isOpen(), "a script's party list: chosen, ours gone at once")
    T.eq(#stack.states, base0, "the stack as it was: no carrier left behind")
  end

  -- (an evolution: the game hears back only once the scene is off the stack)
  local function drive(done, limit)
    for i = 1, limit or 4000 do
      if done() then return true end
      if i % 12 == 0 then pressedNow = { a = true } end
      frame(1)
    end
    return done()
  end
  local evoMon = newMon("PIDGEY", 18)
  local evolved, sceneAtAnswer = 0, nil
  if GEN == 1 then
    require("src.pokemon.Evolution").evolve(game, evoMon, "PIDGEOTTO", function()
      evolved, sceneAtAnswer = evolved + 1, Ts.isOpen()
    end, "LEVEL", false)
  else
    save.party[3] = evoMon
    Screens.push(game, "Gen2EvolutionAnim", { mon = evoMon, entry = { into = "PIDGEOTTO", method = "EVOLVE_LEVEL" },
      index = 3, party = save.party, save = save, onDone = function()
        evolved, sceneAtAnswer = evolved + 1, Ts.isOpen()
        stack:pop()
      end })
    frame(2)
  end
  T.check(Sh.sceneOpen("evolution") and Ts.state().grow ~= nil and Ts.state().grow.style == "dream",
          "an evolution with the transitions: it comes in as the dream")
  T.check(drive(function() return evolved > 0 and not Ts.isOpen() end), "it plays through, the game told once")
  T.check(sceneAtAnswer == false, "the game heard back once the scene was gone, not during its exit")
  T.eq(#stack.states, base0, "the stack as it was")
  if GEN == 2 then save.party[3] = nil end

  -- (a first catch's page, then a nickname: the same)
  local caught = newMon("RATTATA", 4)
  local fakeBattle
  if GEN == 1 then
    fakeBattle = setmetatable({ isBattleState = true, enemy = { mon = caught }, game = game },
                              { __index = require("src.battle.BattleState") })
  else
    fakeBattle = setmetatable({ screenId = "Gen2BattleState", isBattle = true, battle = { enemy = caught }, game = game,
                                advanceQueue = function() end }, { __index = require("src.ui.gen2.BattleState") })
  end
  table.insert(stack.states, fakeBattle)
  local base2 = #stack.states
  local pageDone, topAtPage = 0, nil
  if GEN == 1 then
    Screens.push(game, "DexEntryMenu", "RATTATA", function() pageDone, topAtPage = pageDone + 1, stack:top() end)
  else
    Screens.push(game, "Gen2PokedexMenu", { entrySpecies = "RATTATA", newEntry = true, onClose = function()
      pageDone = pageDone + 1
      stack:pop()
      topAtPage = stack:top()
    end })
  end
  frame(2)
  T.check(Sh.sceneOpen("caught"), "a first catch's page with the transitions: ours")
  local s0
  T.check(drive(function() s0 = Ts.isOpen() and Ts.state().win and Ts.state().win.state return s0 ~= nil and s0.kb ~= nil end, 1500),
          "its question: yes, the keyboard")
  s0.kb.text = "RATS"
  pressedNow = { start = true } frame(1)
  pressedNow = { a = true } frame(1)
  T.check(drive(function() return pageDone > 0 and not Ts.isOpen() end, 600), "the page closes, the game told once")
  T.check(topAtPage == fakeBattle, "the battle back on top when it hears, no carrier over it")
  T.eq(#stack.states, base2, "the battle on top again")
  while #stack.states >= base2 do stack:pop() end

  local named = 0
  local gift = newMon("EEVEE", 5)
  if GEN == 1 then
    Screens.push(game, "NamingScreen", { mon = gift, maxLen = 10, onDone = function() named = named + 1 end })
  else
    Screens.push(game, "Gen2NamingScreen", { type = "nickname", mon = gift, onDone = function()
      named = named + 1
      stack:pop()
    end, onCancel = function() named = named + 1 stack:pop() end })
  end
  frame(2)
  T.check(drive(function() s0 = Ts.isOpen() and Ts.state().win and Ts.state().win.state return s0 ~= nil and s0.kb ~= nil end, 1500),
          "a nickname with the transitions: the keyboard")
  s0.kb.text = "Vee"
  pressedNow = { start = true } frame(1)
  pressedNow = { a = true } frame(1)
  T.check(drive(function() return named > 0 and not Ts.isOpen() end, 600), "closed, the game told once")
  T.eq(#stack.states, base0, "the stack as it was")

  save.party = keep
  G.newCanvas = function() error("no canvases headless") end
  G.getDimensions = nil
  Tm._canGrow, Ts._canGrow = nil, nil
end

-- ------- the Bag (src/gb/bag.lua, src/gb/menus.lua): in the game's place, USE the game's own
do
  local Tm = X._test.townmap
  local Bg = X._test.bag
  T.check(Bg ~= nil, "the Bag's rules: made")
  local base0 = #stack.states
  local function win() return Tm.isOpen() and Tm.state() and Tm.state().win end
  local function bagSt() local w = win() return w and w.state and w.state.bag end
  local function press1(k) pressedNow = { [k] = true } frame(1) frame(1) end
  local keepParty, keepInv = save.party, save.inventory
  save.party = { newMon(GEN == 2 and "CYNDAQUIL" or "CHARMANDER", 12), newMon("PIDGEY", 9) }
  save.inventory = {}
  local Bag = require("src.inventory.Bag")
  Bag.add(save, "POTION", 3, data)
  Bag.add(save, "POKE_BALL", 5, data)
  Bag.add(save, "ANTIDOTE", 2, data)

  -- START's
  local closedN = 0
  if GEN == 2 then
    -- (START's: its USE goes on to the game's own field item use; the stand-in game lent the game's own spending)
    game.consumeItem = require("src.core.Game2").consumeItem
    Screens.push(game, "Gen2PackMenu", { onClose = function() closedN = closedN + 1 stack:pop() end,
                                         onChoose = function(id) require("src.core.Game2").usePartyItem(game, id) end })
  else
    Screens.push(game, "BagMenu", { onClose = function() end, onCancel = function() closedN = closedN + 1 end })
  end
  frame(2)
  local B = bagSt()
  T.check(B ~= nil and B.c.battle == false, "START's Bag: ours")
  T.eq(#B.pockets, GEN == 2 and 4 or 1, "its pockets")
  local rows = Bg.rows(B.c, B.pockets[1])
  local potion
  for _, r in ipairs(rows) do if r.id == "POTION" then potion = r end end
  T.check(potion and potion.qtyText == "×3" and potion.name ~= nil, "a row: its name and how many")
  local acts = {}
  for _, a in ipairs(Bg.actions(B.c, B.pockets[1], potion)) do acts[#acts + 1] = a.act end
  T.check(table.concat(acts, ","):find("USE", 1, true) == 1 and table.concat(acts, ","):find("TOSS", 1, true) ~= nil,
          "its actions: " .. table.concat(acts, ","))
  -- (TOSS: the game's question, then gone)
  local tossed
  for _, r in ipairs(rows) do if r.id == "ANTIDOTE" then tossed = r end end
  local ui = X._test.env.bagCtl and nil
  local asked, said = nil, nil
  Bg.toss(B.c, tossed, 2, { ask = function(text, after) asked = text after(true) end,
                            say = function(text) said = text end, refresh = function() end })
  T.check((save.inventory.ANTIDOTE or 0) == 0 and asked ~= nil, "TOSS: asked, then thrown away")
  -- (USE: the game's own -- a Potion on a hurt Pokémon, its party list a page of ours)
  local mon = save.party[1]
  local maxHp = Gd.maxHp(mon)
  mon.hp = math.max(1, maxHp - 15)
  local hp0 = mon.hp
  -- (headless, Red / Blue / Yellow's own bag can't be built: no ROM text cache -- the in-game driver covers it)
  local okU, errU = GEN == 1 or pcall(function()
    local P0 = B.pockets[1]
    for i, r in ipairs(Bg.rows(B.c, P0)) do if r.id == "POTION" then B.cur = i end end
    B.rows = {}
    Bg.useHandler(potion, X._test.env.bagCtl and { back = function() end } or { back = function() end })
  end)
  if os.getenv("BAG_DEBUG") then
    for i, st0 in ipairs(stack.states) do
      print("  stack", i, tostring(st0.screenId), tostring(rawget(st0, "woobOs")), tostring(st0.woobOsAbove), tostring(st0.woobOsMenu), tostring(st0.pages and #st0.pages))
    end
    print("  cur", tostring(X._test.menus.cur()), "use err", tostring(errU))
  end
  frame(2)
  local w = win()
  local inner = w and w.state and w.state.gameInner
  if GEN == 2 then
    T.check(okU and inner ~= nil and w.state.page == "party", "USE: the game asks which Pokémon, on a page of ours ("
      .. tostring(okU and "" or errU) .. ")")
  end
  if inner then
    local P = w.state.party
    P.cur = 1
    press1("a")
    for _ = 1, 120 do
      if w.state.party and w.state.party.prompt then press1("a") else frame(1) end
      if mon.hp > hp0 and not w.state.gameInner and not (w.state.party and w.state.party.prompt) then break end
    end
    T.check(mon.hp > hp0, "the Potion healed it, the game's own way (" .. hp0 .. " -> " .. mon.hp .. ")")
    T.check((save.inventory.POTION or 0) == 2, "and one was used")
  end
  -- (B away from wherever it is)
  for _ = 1, 6 do
    if not Tm.isOpen() then break end
    press1("b")
  end
  frame(2)
  T.check(not Tm.isOpen() and (GEN == 1 or closedN == 1), "B: closed, the game told")
  while #stack.states > base0 do stack:pop() end

  -- a battle's: a Ball's catch chance
  local foe = newMon("RATTATA", 3)
  local fake
  if GEN == 2 then
    fake = { screenId = "Gen2BattleState", isBattle = true, update = function() end, draw = function() end,
             battle = { enemy = foe, player = save.party[1], party = save.party, wild = true },
             catchChance = function(_, id) return id == "POKE_BALL" and 37.4 or nil end }
  else
    fake = { isBattleState = true, kind = "wild", update = function() end, draw = function() end,
             enemy = { mon = foe }, player = { mon = save.party[1] },
             catchChance = function(_, id) return id == "POKE_BALL" and 37.4 or nil end }
  end
  table.insert(stack.states, fake)
  if GEN == 2 then
    Screens.push(game, "Gen2PackMenu", { battle = true, world = {}, onClose = function() stack:pop() end,
                                         onChoose = function() stack:pop() end })
  else
    Screens.push(game, "BagMenu", { battle = fake })
  end
  frame(2)
  B = bagSt()
  T.check(B ~= nil and B.c.battle == true, "a battle's Bag: ours")
  local ballRow
  for _, p in ipairs(B and B.pockets or {}) do
    for _, r in ipairs(B.rows[p] or Bg.rows(B.c, p)) do if r.id == "POKE_BALL" then ballRow = r end end
  end
  T.eq(Bg.chanceText(Bg.catchChance(B.c, "POKE_BALL")), "37%", "a Ball's catch chance, the battle's own")
  fake.kind, fake.battle = "trainer", fake.battle and { enemy = foe, wild = false } or nil
  T.eq(Bg.catchChance(B.c, "POKE_BALL"), nil, "none in a trainer's battle")
  press1("b")
  frame(2)
  T.check(not Tm.isOpen(), "B: closed")
  for i = #stack.states, 1, -1 do if stack.states[i] == fake then table.remove(stack.states, i) end end
  while #stack.states > base0 do stack:pop() end
  save.party, save.inventory = keepParty, keepInv
end

-- ------- the rest of the game's choosers (src/gb/menus.lua): SELECT and SEL in the Bag, the scripts' own party lists
-- (Red / Blue / Yellow's Day Care, Name Rater...), Crystal's Move Tutor, a move to forget
do
  local Tm = X._test.townmap
  local Bg, Pt = X._test.bag, X._test.party
  local base0 = #stack.states
  local function win() return Tm.isOpen() and Tm.state() and Tm.state().win end
  local function press1(k) pressedNow = { [k] = true } frame(1) frame(1) end
  local keepParty, keepInv = save.party, save.inventory
  save.party = { newMon(GEN == 2 and "CYNDAQUIL" or "CHARMANDER", 16), newMon("PIDGEY", 9) }
  save.inventory = {}
  local Bag = require("src.inventory.Bag")
  Bag.add(save, "POTION", 3, data)
  Bag.add(save, "ANTIDOTE", 2, data)
  Bag.add(save, "REPEL", 1, data)

  -- SELECT: an item moved in its pocket, the game's own order
  local c = { session = save, battle = false }
  local p1 = GEN == 2 and "ITEMS" or "ITEMS"
  local before = {}
  for i, r in ipairs(Bg.rows(c, p1)) do before[i] = r.id end
  T.check(Bg.canMove(c, p1), "SELECT: items can be moved")
  T.check(Bg.move(c, p1, 1, 3), "moved")
  local after = {}
  for i, r in ipairs(Bg.rows(c, p1)) do after[i] = r.id end
  T.check(after[3] == before[1] and after[1] == before[2], "the first went to third (" .. table.concat(after, ",") .. ")")
  T.check(not Bg.canMove({ session = save, battle = true }, p1), "never in a battle")
  -- (Red / Blue / Yellow: one stack at a time, its count with it)
  if GEN == 1 then
    Bag.add(save, "ESCAPE_ROPE", 150, data)
    local rs, ropes = Bg.rows(c, p1), {}
    for i, r in ipairs(rs) do if r.id == "ESCAPE_ROPE" then ropes[#ropes + 1] = i end end
    T.eq(#ropes, 2, "150 Escape Ropes: two stacks")
    T.check(Bg.move(c, p1, ropes[2], 1), "the second stack moved")
    rs = Bg.rows(c, p1)
    T.check(rs[1].id == "ESCAPE_ROPE" and rs[1].qty == 51,
            "alone, its 51 with it (" .. tostring(rs[1].id) .. " ×" .. tostring(rs[1].qty) .. ")")
    local n = 0
    for _, r in ipairs(rs) do if r.id == "ESCAPE_ROPE" then n = n + r.qty end end
    T.eq(n, 150, "none lost")
    T.eq(save.inventory.ESCAPE_ROPE, 150, "the game's count the same")
    Bag.remove(save, "ESCAPE_ROPE", 150, data)
  end
  -- SEL: Gold / Silver / Crystal's registered item
  if GEN == 2 then
    Bag.add(save, "BICYCLE", 1, data)
    local bike
    for _, r in ipairs(Bg.rows(c, "KEY_ITEMS")) do if r.id == "BICYCLE" then bike = r end end
    local acts = {}
    for _, a in ipairs(Bg.actions(c, "KEY_ITEMS", bike)) do acts[#acts + 1] = a.act end
    T.check(table.concat(acts, ","):find("SET", 1, true) ~= nil, "the Bicycle can be registered: " .. table.concat(acts, ","))
    world.registerItem = function(_, id) save.registeredItem = { id = id } return true end
    local said
    Bg.act(c, "SET", bike, { refresh = function() end, say = function(t) said = t end })
    T.check(save.registeredItem and save.registeredItem.id == "BICYCLE", "SET: registered")
    for _, r in ipairs(Bg.rows(c, "KEY_ITEMS")) do if r.id == "BICYCLE" then bike = r end end
    T.check(bike.registered == true, "and shown so")
    Bg.act(c, "SET", bike, { refresh = function() end, say = function() end })
    T.eq(save.registeredItem, nil, "again: deselected")
    world.registerItem = nil
  end

  -- a script's own party list (Gen 1's Day Care, Name Rater, Fan Club): ours
  if GEN == 1 then
    local picked, cancelled = nil, 0
    local PM = require("src.ui.PartyMenu")
    stack:push(PM.new(game, { pickOnly = true, onSwitch = function(mon) picked = mon end,
                              onCancel = function() cancelled = cancelled + 1 end }))
    frame(2)
    local P = win() and win().state.party
    T.check(P ~= nil and P.c.mode == "choose", "a script's own party list: ours")
    P.cur = 2
    press1("a")
    frame(2)
    T.check(not Tm.isOpen() and picked == save.party[2], "a Pokémon chosen: the script hears it")
    T.eq(#stack.states, base0, "the stack as it was")
    stack:push(PM.new(game, { pickOnly = true, onSwitch = function() end, onCancel = function() cancelled = cancelled + 1 end }))
    frame(2)
    press1("b")
    frame(2)
    T.check(not Tm.isOpen() and cancelled == 1, "B: the script's cancel")
    T.eq(#stack.states, base0, "the stack as it was")
  end

  -- Crystal's Move Tutor: ours, its own rules
  if GEN == 2 and GAME == "crystal" then
    local taught
    Screens.push(game, "Gen2MoveTutor", { move = "FLAMETHROWER", moveName = "FLAMETHROWER", onDone = function(t) taught = t end })
    frame(2)
    local P = win() and win().state.party
    T.check(P ~= nil and P.c.mode == "move_tutor", "the Move Tutor: ours")
    T.check(P and P.cards[1].tag ~= nil, "each Pokémon tagged able or not (" .. tostring(P and P.cards[1].tag) .. ")")
    press1("b")
    frame(2)
    T.check(not Tm.isOpen() and taught == false, "B: the tutor told no")
    T.eq(#stack.states, base0, "the stack as it was")
  end

  -- Gen 2's mail: TAKE asks (to the PC?), then the game's words; the mail goes
  if GEN == 2 then
    local M = require("src.core.gen2.Mail")
    local holder = save.party[2]
    holder.item = "FLOWER_MAIL"
    M.set(save, 2, M.entry("FLOWER_MAIL", "HELLO", "KRIS", 1, "PIDGEY"))
    local asked, said = nil, nil
    local ui = { ask = function(t, cb) asked = t cb(true) end, say = function(t, cb) said = t if cb then cb() end end,
                 back = function() end, refresh = function() end }
    Pt.takeMail({ session = save, party = save.party }, 2, ui)
    T.check(asked ~= nil and asked ~= "" and holder.item == nil, "the mail: TAKE asked, sent to the PC ("
      .. tostring(asked) .. ")")
  end

  -- a move to forget (Gen 2 outside battle): the game's list in the window, its answer the game's
  if GEN == 2 then
    local mon = save.party[1]
    local G2 = require("src.core.Game2")
    -- (learnMoveOn asked, as the game asks it -- its own questions on a stack of their own here)
    local aside = setmetatable({}, { __index = StateStack })
    aside:init()
    local okL = pcall(G2.learnMoveOn, setmetatable({ data = data, save = save, stack = aside, input = input,
                                                     say = function() end }, { __index = G2 }),
                      mon, "FLAMETHROWER", function() end)
    local chose, cancelledF = nil, 0
    Screens.push(game, "Gen2MoveDeleter", { mon = mon, moves = data.moves, layout = "forget",
      onChoose = function(slot) chose = slot stack:pop() end,
      onCancel = function() cancelledF = cancelledF + 1 stack:pop() end })
    frame(2)
    local w = win()
    local S = w and w.state and w.state.sum
    T.check(okL and S ~= nil and S.learn ~= nil, "a move to forget: our summary, the move it would learn below")
    if S then
      S.move = 2
      press1("a")
      frame(2)
    end
    T.check(not Tm.isOpen() and chose == 2, "the one chosen: the game's (" .. tostring(chose) .. ")")
    while #stack.states > base0 do stack:pop() end
  end

  -- a move chosen for something (an Ether's, a PP Up's, the Move Deleter's): the summary's moves
  do
    local mon = save.party[1]
    local chose, cancelledM = nil, 0
    local function pushPick(onChoose, owner)
      chose = nil
      if GEN == 2 then
        Screens.push(game, "Gen2MoveDeleter", { mon = mon, moves = data.moves,
          onChoose = function(slot) chose = slot stack:pop() end,
          onCancel = function() cancelledM = cancelledM + 1 stack:pop() end })
      else
        Screens.push(game, "MoveSelectMenu", mon, "Restore PP of\nwhich technique?",
          function(slot, menu) chose = slot if onChoose then onChoose(slot, menu) end end,
          function() cancelledM = cancelledM + 1 end, owner)
      end
    end
    local function sumNow() local w = win() return w and w.state and w.state.sum end
    pushPick()
    frame(2)
    local S = sumNow()
    T.check(S ~= nil and S.choose == "sum.pick.move" and not S.learn, "a move to choose: our summary's moves ("
      .. tostring(S and S.choose) .. ")")
    T.check(S and S.move == 1 and S.tab == 3, "on the moves, the first chosen")
    if S then S.move = 2 press1("a") frame(2) end
    T.check(not Tm.isOpen() and chose == 2, "the one chosen: the game's (" .. tostring(chose) .. ")")
    T.eq(#stack.states, base0, "the stack as it was")
    pushPick()
    frame(2)
    press1("b")
    frame(2)
    T.check(not Tm.isOpen() and cancelledM == 1 and chose == nil, "B: none, the game told")
    T.eq(#stack.states, base0, "the stack as it was")
    if GEN == 1 then
      -- ("PP is maxed": the game asks again)
      local asks = 0
      pushPick(function(_, menu) asks = asks + 1 if asks == 1 then menu:ask() end end)
      frame(2)
      press1("a")
      frame(2)
      T.check(Tm.isOpen() and asks == 1, "asked again (PP maxed)")
      press1("a")
      frame(2)
      T.check(not Tm.isOpen() and asks == 2, "then chosen")
      T.eq(#stack.states, base0, "the stack as it was")
      -- (held under the game's words until its party list closes, which takes it)
      local owner = setmetatable({ game = game, update = function() end, draw = function() end },
                                 { __index = require("src.ui.PartyMenu") })
      table.insert(stack.states, owner)
      local words = { update = function() end, draw = function() end }
      pushPick(function() table.insert(stack.states, words) end, owner)
      frame(2)
      press1("a")
      frame(2)
      local held = stack.states[#stack.states - 1]
      T.check(stack:top() == words and type(held) == "table" and rawget(held, "woobOsPick") and held.held,
              "held under the game's words")
      table.remove(stack.states)
      owner:close()
      T.eq(#stack.states, base0, "its list's close took it")
    else
      -- (Blackthorn's Move Deleter asks which to delete)
      local World = require("src.world.gen2.World")
      local fw = setmetatable({ game = game, pushScreen = function(_, id, o) Screens.push(game, id, o) return true end },
                              { __index = World })
      local got = "none"
      World.chooseMoveToDelete(fw, mon, function(i) got = i end)
      frame(2)
      S = sumNow()
      T.check(S ~= nil and S.choose == "sum.pick.delete", "the Move Deleter: ours, its question")
      if S then press1("a") frame(2) end
      T.check(not Tm.isOpen() and got == 1, "deleted: the game's (" .. tostring(got) .. ")")
      T.eq(#stack.states, base0, "the stack as it was")
    end
    -- (asked for while our Bag is up: a page of the same window, back to the Bag after)
    if GEN == 2 then
      Screens.push(game, "Gen2PackMenu", { onClose = function() stack:pop() end, onChoose = function() end })
    else
      Screens.push(game, "BagMenu", { onClose = function() end, onCancel = function() end })
    end
    frame(2)
    pushPick()
    frame(2)
    local w = win()
    S = sumNow()
    T.check(w and w.state.page == "summary" and S and S.choose ~= nil, "over our Bag: a page of the same window")
    press1("a")
    frame(2)
    T.check(Tm.isOpen() and w.state.page == "bag" and chose == 1, "chosen: back to the Bag (" .. tostring(chose) .. ")")
    for _ = 1, 4 do
      if not Tm.isOpen() then break end
      press1("b")
    end
    frame(2)
    while #stack.states > base0 do stack:pop() end
  end
  save.party, save.inventory = keepParty, keepInv
end

-- ------- the trainer card (src/gb/trainercard.lua): START's TRAINER card, ours full screen; its pages; B closes
do
  local Tm = X._test.townmap
  local base0 = #stack.states
  local closedC = 0
  local id = GEN == 2 and "Gen2TrainerCard" or "TrainerCard"
  local opts = GEN == 2 and { onClose = function() closedC = closedC + 1 end }
    or { onCancel = function() closedC = closedC + 1 end }
  local c = Screens.push(game, id, opts)
  T.check(type(c) == "table" and c.screenId == nil, "TRAINER card: a carrier of ours in its place")
  frame(2)
  local ws = Tm.isOpen() and Tm.state()
  T.check(ws and ws.ctx.app == "trainercard", "the trainer card: ours, full screen")
  local card = ws and ws.ctx.menu
  T.check(card and card.idText and #card.sets == (GEN == 2 and 2 or 1) and #card.sets[1].badges == 8,
          "its card: the ID, " .. (GEN == 2 and "Johto's and Kanto's" or "Kanto's") .. " eight badges")
  T.check(card and card.art and card.art.portrait and card.art.face, "its pictures: the portrait, the leaders' faces")
  frame(40)
  T.check(ws and not Tm.state().winFailed, "it draws")
  -- (growing in over the field: the carrier under it shows the field too, and is opaque again after)
  H.opaque(Sh.MAP_ID, false)
  T.check(c.isOpaque == false, "the field through: its carrier not opaque")
  H.opaque(Sh.MAP_ID, true)
  T.check(c.isOpaque == true, "and opaque again after")
  local cs = ws and ws.win.state
  pressedNow = { a = true }
  frame(1)
  frame(40)
  T.eq(cs and cs.page, 2, "A: the badges")
  for _ = 1, 3 do
    pressedNow = { a = true }
    frame(1)
    frame(40)
  end
  T.check(pcall(frame, 20), "every page draws")
  pressedNow = { b = true }
  frame(1)
  frame(40)
  T.check(not Tm.isOpen() and closedC == 1, "B: closed, the game told once (" .. closedC .. ")")
  T.eq(#stack.states, base0, "the stack as it was")
  -- (the switch off: the game's own)
  run.loader.modOptions.woob_os = { menuTrainerCard = false }
  -- (Gold / Silver / Crystal's own needs its card art, which a headless run hasn't: then only that it isn't ours)
  local okOwn, own = pcall(Screens.build, game, id, opts)
  T.check(not okOwn or (type(own) == "table" and own.finish == nil), "Trainer Card off: the game's own")
  run.loader.modOptions.woob_os = nil
end

-- ------- Red / Blue / Yellow: Oak takes his parcel though the Bag holds Poké Balls or two species are owned
-- (src/gb/parcel.lua). The game's own talk is walked row by row -- its checks through the engine's verbs as the
-- runner resolves them -- up to the first thing he says.
if GEN == 1 then
  local Pa = X._test.parcel
  local Commands = require("src.script.Commands")
  T.check(Pa ~= nil and rawget(Commands, "__woobOsParcel") ~= nil, "Oak's talk: its two checks wrapped at game.ready")
  local rows = require(GAME == "yellow" and "data.scripts.oaks_lab_yellow" or "data.scripts.oaks_lab").talk.TEXT_OAKSLAB_OAK1
  local labels = {}
  for i, r in ipairs(rows) do
    if r[1] == "label" then labels[r[2]] = i end
  end
  local function oakSays(sv, map)
    local ctx = { game = game, save = sv, overworld = { map = { id = map, def = { label = "OaksLab" } } } }
    local pc = 1
    while pc <= #rows do
      local r = rows[pc]
      local v = r[1]
      if v == "check_flag" or v == "check_item" or v == "check_dex_owned" then
        Commands.resolve(data, v)(ctx, r[2])
      elseif v == "show_text" then
        return r[2]
      elseif v == "jump" or (v == "jump_if_true" and ctx.lastCheck) or (v == "jump_if_false" and not ctx.lastCheck) then
        pc = type(r[2]) == "number" and r[2] - 1 or labels[r[2]] or #rows
      end
      pc = pc + 1
    end
  end
  local function state(flags, items, owned)
    local f, o = {}, {}
    for _, k in ipairs(flags) do f[k] = true end
    for _, k in ipairs(owned or {}) do o[k] = true end
    return { flags = f, inventory = items, pokedex = { owned = o, seen = o } }
  end
  local EARLY = { "EVENT_GOT_STARTER", "EVENT_BATTLED_RIVAL_IN_OAKS_LAB", "EVENT_GOT_OAKS_PARCEL" }
  local DELIVER, COME, RATING = "_OaksLabOak1DeliverParcelText", "_OaksLabOak1ComeSeeMeSometimesText", "_OaksLabOak1HowIsYourPokedexComingText"
  T.eq(oakSays(state(EARLY, { OAKS_PARCEL = 1 }), "OAKS_LAB"), DELIVER, "the parcel alone: he takes it")
  -- (the game's own answer, read where ours doesn't apply: this is what kept the parcel from him)
  T.eq(oakSays(state(EARLY, { OAKS_PARCEL = 1, POKE_BALL = 5 }), "ELSEWHERE"), COME, "the game's own talk with Balls in the Bag: come see me")
  T.eq(oakSays(state(EARLY, { OAKS_PARCEL = 1, POKE_BALL = 5 }), "OAKS_LAB"), DELIVER, "the parcel and our Mart's Balls: he takes it")
  T.eq(oakSays(state(EARLY, { OAKS_PARCEL = 1, POKE_BALL = 5 }, { "PIKACHU", "PIDGEY", "RATTATA" }), "OAKS_LAB"), DELIVER,
       "the parcel, Balls and three species owned: he takes it")
  if GAME == "yellow" then
    T.eq(oakSays(state(EARLY, { OAKS_PARCEL = 1 }, { "PIKACHU", "PIDGEY" }), "ELSEWHERE"), RATING, "Yellow's own talk with two species: the rating")
    T.eq(oakSays(state(EARLY, { OAKS_PARCEL = 1 }, { "PIKACHU", "PIDGEY" }), "OAKS_LAB"), DELIVER, "Yellow, two species owned: he takes it")
  end
  -- (only while the parcel waits: the rest of his talk is the game's)
  T.eq(oakSays(state(EARLY, { POKE_BALL = 5 }), "OAKS_LAB"), COME, "no parcel, Balls: the game's own answer")
  T.eq(oakSays(state({ "EVENT_GOT_STARTER", "EVENT_BATTLED_RIVAL_IN_OAKS_LAB", "EVENT_GOT_OAKS_PARCEL", "EVENT_OAK_GOT_PARCEL",
                       "EVENT_GOT_POKEDEX" }, { POKE_BALL = 5 }), "OAKS_LAB"), COME, "the Pokédex given, Balls: the game's own answer")
  T.eq(oakSays(state({ "EVENT_GOT_STARTER" }, { OAKS_PARCEL = 1, POKE_BALL = 5 }), "OAKS_LAB"), COME,
       "before the lab battle: the game's own answer")
  local ctx = { game = game, save = state(EARLY, { OAKS_PARCEL = 1, POKE_BALL = 5, POTION = 1 }), overworld = { map = { id = "OAKS_LAB", def = { label = "OaksLab" } } } }
  T.check(Pa.waiting(ctx), "waiting: the parcel in the Bag in his lab")
  Commands.resolve(data, "check_item")(ctx, "POTION")
  local potion = ctx.lastCheck
  Commands.resolve(data, "check_item")(ctx, "OAKS_PARCEL")
  T.check(potion == true and ctx.lastCheck == true, "any other item's check is the game's")
  T.check(ctx.save.inventory.POKE_BALL == 5 and ctx.save.inventory.OAKS_PARCEL == 1, "nothing taken from the Bag")
end

-- ------- a translation mod's place names: Gen 2's landmarks patched, Gen 1's Town Map names in the strings catalogue

do
  local S = require("src.core.Strings")
  local makePlay = assert(loadfile("mods/woob_os/src/gb/play.lua"))()
  local P2 = makePlay(X._test.host, Gd, { placeWord = X._test.i18n.place })
  local d = Gd.data()
  if GEN == 2 then
    local lm = d.gen2Landmarks.landmarks.LANDMARK_NEW_BARK_TOWN
    local was = lm.name
    lm.name = "BOURG\nGÉON"
    T.eq(P2.place("NEW_BARK_TOWN"), "Bourg Géon", "a translated landmark, its accents small")
    lm.name = was
  else
    local loc = d.field.townMap.locations.VIRIDIAN_FOREST
    S.load({ strings = { [loc.name] = "FORÊT DE JADE" } })
    T.eq(P2.place("VIRIDIAN_FOREST"), "Forêt De Jade", "the Town Map's name in the translation's words")
    S.load({})
  end
end

-- (Gen 1's START rows are their words: WoobPad's found its place by "SAVE", and was lost with a translation mod on)
if GEN == 1 then
  local S = require("src.core.Strings")
  S.load({ strings = { SAVE = "SAUVER" } })
  local list = require("src.ui.StartMenu").new(game).items
  S.load({})
  local at, sv
  for i, e in ipairs(list) do
    if e.label == "WOOBPAD" then at = i elseif e.label == "SAUVER" then sv = i end
  end
  T.check(at ~= nil and sv == at + 1, "a translated START menu: WoobPad's row still above SAVE (" .. tostring(at) .. ", " .. tostring(sv) .. ")")
end

-- (a line the game scrolls up at is a space in our own box: "This isn't the\vtime to use that!")
do
  local said = "OAK: RED!\nThis isn't the\vtime to use that!"
  local want = "OAK: RED! This isn't the time to use that!"
  T.eq(X._test.party.pages(said)[1], want, "the menus' words: a scrolled line keeps its space")
  T.eq(X._test.scenes.pages(said)[1], want, "the scenes' words: a scrolled line keeps its space")
end

-- Kanto Gear: its tiles, an app on its screen with the game running on above, and a battle's menu there
do
  local Gear, Gp, Tm = X._test.gear, X._test.gearPanel, X._test.townmap
  local got, find0, bridge0, free0 = {}, Gear.find, Gp.bridge, Sh.free
  T.check(not X._test.env.gearBound(), "no Kanto Gear: no row for its battle menus")
  Gear.find = function(id)
    return id == "kanto_gear" and { exports = { modules = { api = 1, register = function(s) got[s.id] = s return true end } } } or nil
  end
  Gear.bind()
  T.check(X._test.env.gearBound(), "its hook taken")
  for _, id in ipairs({ "woob_slots", "woob_rbay", "woob_gts" }) do
    T.check(got[id] ~= nil and got[id].available({ generation = GEN }) == true, id .. ": a tile on this game")
  end
  local n0 = #stack.states
  Gp.bridge = nil
  Sh.free = function() return false end
  T.check(not got.woob_gts.open() and not Gp.isOpen(), "not free in the field: refused")
  Sh.free = function() return true end
  T.check(got.woob_gts.open() and Gp.isOpen() and got.woob_gts.shown() and #stack.states == n0 and not Tm.isOpen(),
    "the GTS there, nothing on the game's stack")
  -- (a traded Pokemon's evolution told twice -- its own callback, then the host's watch -- brings it back once)
  local back
  Gp.hostState().ctx.over(function(f) back = f end, { tab = "deposit" })
  back()
  local w1 = Gp.hostState().win
  back()
  X._test.host.tick(game)
  T.check(Gp.hostState().win == w1, "back from the game's screen once, however often it's told")
  X._test.gearSetup.close()
  T.check(not Gp.isOpen() and not got.woob_gts.shown(), "a save's change closes it")
  Sh.free = free0

  Gp.bridge = function()
    return { available = function() return true end, push = function() end, pollTouch = function() return nil end }
  end
  local ran = 0
  local under = { isOpaque = true, draw = function() end, update = function() ran = ran + 1 end }
  stack:push(under)
  local closed = 0
  local mon = game.save.party[1]
  local ok = Sh.openFull("menus", game.save, function() closed = closed + 1 end, nil,
    { menu = { kind = "summary", list = { mon }, index = 1 }, chrome = false, gear = true, grow = true })
  T.check(ok and Gp.isBattle() and not Tm.isOpen() and got.woob_battle.shown(), "a battle's menu on its screen, the Gear standing down")
  T.check(stack:top() ~= under and stack:top().isOpaque == false and Sh.hostOpen(), "a layer over the battle that shows it")
  local sum = Gp.hostState().win.state.sum
  local tab0 = sum and sum.tab
  press("right") frame(1)
  T.check(ran == 0 and Gp.isBattle(), "the battle waits, its buttons the menu's")
  press("b") frame(2)
  T.check(not Gp.isOpen() and closed == 1 and stack:top() == under and not Sh.hostOpen(), "B: closed, the battle back on top")
  stack:pop()
  T.eq(#stack.states, n0, "nothing left behind")
  Gear.find, Gp.bridge = find0, bridge0
end

T.finish("woob_os gb (" .. GAME .. ")")
