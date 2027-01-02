-- Standalone: luajit mods/woob_os/tests/savefile_test.lua [game] (from the gen1recomp root; needs that cart imported,
-- Emerald by default).
--
-- What a cartridge save (.sav) gets from WoobOS, written and read back by the engine's own exporter: a Pokémon raised by a
-- Rare Candy keeps its level in a box (src/party.lua, Bx.syncExp); R-Bay's, the Casino's and the GTS's Pokémon have an
-- origin that exists, hatched, met or an event's (src/origin.lua: PKHeX takes every one); what only WoobOS keeps -- the Bank, a Pokémon on
-- the GTS, a team on errands -- isn't in it, and the Bank's and the GTS's pages say so.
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
local env = X._test.env
love.math = { random = function(a, b) return math.random(a, b) end }
math.randomseed(11)

local P, Party = require("src.core.game3.pokemon"), require("src.core.game3.party")
local Exp, Storage = require("src.core.game3.battle.experience"), require("src.core.game3.storage")
local Schema, SaveConvert = require("src.core.game3.save_schema_firered"), require("src.save_convert.SaveConvert")
SaveConvert.setGen3CacheDir(GAME, GAME)
local nat = P.speciesFromNational
local s = Schema.newGame({ version = GAME, name = "WOS" })
s.trainerId, s.secretId, s.regionMapSectionId = 12345, 54321, 7
require("src.core.game3.runtime").getSession = function() return s end

-- ------- the level in a box
local Bx = X._test.bx
Party.giveMon(s, nat(4), 5)
Party.giveMon(s, nat(7), 20)
Party.giveMon(s, nat(1), 20)
local function candied(mon) mon.level = mon.level + 1 P.applyStats(mon) return mon end
local squirtle, bulba = candied(s.party[2]), candied(s.party[3])
T.check(squirtle.exp < Exp.expForLevel(squirtle, 21), "the game's own Rare Candy: a level, the EXP left behind")
local held = Bx.take(s, { Bx.addr("party", 2) })
T.check(held and Bx.place(s, held, Bx.addr("box", 1, 1)), "into a box")
T.eq(squirtle.exp, Exp.expForLevel(squirtle, 21), "its EXP is its level's")
local more = Exp.expForLevel(bulba, 21) + 40
bulba.exp = more
Bx.syncExp(bulba)
T.eq(bulba.exp, more, "EXP past the level's least: left alone")
bulba.exp = Exp.expForLevel(bulba, 20)
Storage.ensure(s).boxes[3].mons[7] = table.remove(s.party, 2)
Bx.syncBoxes(s)
T.eq(bulba.exp, Exp.expForLevel(bulba, 21), "one in a box already: put right as the Boxes open")
local egg = { isEgg = true, level = 5, exp = 0, species = nat(4) }
Bx.syncExp(egg)
T.eq(egg.exp, 0, "an Egg: as it is")

-- ------- where they're from
local Or = X._test.origin
T.check(Or ~= nil, "the origin's there")
for _, n in ipairs({ 16, 26, 31, 131, 172, 236, 298, 350, 360, 376 }) do T.check(Or.hatches(nat(n)), "No. " .. n .. " hatches") end
for _, n in ipairs({ 132, 144, 150, 151, 201, 243, 251, 382, 385, 386 }) do T.check(not Or.hatches(nat(n)), "No. " .. n .. " doesn't") end
T.check(not Or.hatches(nil) and not Or.hatches(0), "nobody: no")
local DAYCARE = (GAME == "firered" or GAME == "leafgreen") and 146 or 32
local function given(n, level, seed, shiny, roll)
  local sp = nat(n)
  local pid = Or.personality(sp, seed, 12345, 54321, shiny)
  local _, _, mon = Party.giveMon({ party = {}, name = s.name, trainerId = 12345, secretId = 54321, regionMapSectionId = 7,
    storage = Storage.new(), dex = s.dex, gender = 0, version = GAME }, sp, level, nil, { fixedPersonality = pid })
  local ivs = {}
  for k, v in pairs(mon.ivs) do ivs[k] = v end
  return Or.stamp(mon, seed, roll), ivs
end
local function sameIvs(a, b)
  for k, v in pairs(b) do if a[k] ~= v then return false end end
  return true
end
local mon, ivs = given(25, 20)
T.check(mon.metLevel == 0 and mon.metLocation == DAYCARE and mon.level == 20, "hatched by the Day Care, at its level now")
T.check(sameIvs(mon.ivs, ivs), "the IVs it was listed with")
mon, ivs = given(25, 20, nil, false, true)
T.check(not sameIvs(mon.ivs, ivs) and mon.hp == mon.maxHp, "IVs of its own when asked, its stats with them")
T.eq(given(25, 3).metLevel, 3, "below an Egg's level: as the game wrote it")
T.check(P.isShiny(given(25, 20, nil, true)), "a shiny one, hatched too")
for _, n in ipairs({ 29, 30, 31, 314 }) do T.check(given(n, 40).personality % 65536 < 32768, "No. " .. n .. ": the bit that tells it from the other") end
for _, n in ipairs({ 32, 33, 34, 313 }) do T.check(given(n, 40).personality % 65536 >= 32768, "No. " .. n .. ": the bit that tells it from the other") end
for n, silk in pairs({ [266] = true, [267] = true, [268] = false, [269] = false }) do
  T.eq(math.floor(given(n, 40).personality / 65536) % 10 <= 4, silk, "No. " .. n .. ": a personality Wurmple turns into it with")
end
T.check(given(350, 40).contest.beauty >= 170, "Milotic: the Beauty Feebas evolves by")

-- (the others: a seed's personality and IVs, where that kind is met, at its level there; the numbers are the cartridge's)
local pid, iv1, iv2 = Or.read(nat(150), 0x12345678)
local state = 0x12345678
local function step()
  state = (require("src.core.game3.rng").mulU32(state, 1103515245) + 24691) % 4294967296
  return math.floor(state / 65536)
end
local lo, hi, c, d = step(), step(), step(), step()
T.check(pid == hi * 65536 + lo and iv1 == c % 32768 and iv2 == d % 32768, "the cartridge's own order of numbers")
local LEAST = { [132] = 23, [144] = 50, [145] = 50, [146] = 50, [150] = 70, [151] = 10, [201] = 25, [243] = 70, [244] = 70, [245] = 70,
  [249] = 70, [250] = 70, [251] = 70, [377] = 40, [378] = 40, [379] = 40, [380] = 50, [381] = 50, [382] = 70, [383] = 70, [384] = 70, [385] = 5, [386] = 30 }
local EVENT = { [151] = "Aura", [243] = "10 ANIV", [244] = "10 ANIV", [245] = "10 ANIV", [251] = "10 ANIV", [385] = "WISHMKR" }
for n, least in pairs(LEAST) do
  local sp = nat(n)
  T.check(Or.fixed(sp) and Or.level(sp) == least, "No. " .. n .. ": from Lv. " .. least)
  T.eq(Or.canShine(sp), not EVENT[n] or n == 385, "No. " .. n .. ": shiny or never")
  for _, shiny in ipairs({ false, Or.canShine(sp) or nil }) do
    local seed = Or.draw(sp, 4711 + n, 3, 12345, 54321, shiny)
    T.check(seed and seed == Or.draw(sp, 4711 + n, 3, 12345, 54321, shiny), "No. " .. n .. ": the same seed for the same number")
    mon = given(n, math.max(least, 48), seed, shiny)
    T.check(mon.metLevel == least and mon.metLocation ~= DAYCARE and sameIvs(mon.ivs, Or.ivs(sp, seed)), "No. " .. n .. ": its level, place and IVs")
    T.eq(P.isShiny(mon) == true, shiny, "No. " .. n .. (shiny and ": shiny" or ": not shiny"))
    T.eq(mon.otName, EVENT[n] or s.name, "No. " .. n .. ": whose it is")
  end
end
mon = given(150, 48, Or.draw(nat(150), 5, 1, 12345, 54321))
T.eq(mon.metLevel, 48, "below its level (a bid from before): as the game wrote it")
T.eq(given(150, 70).metLevel, 70, "no seed: as the game wrote it")

-- R-Bay's lots: the least levels, and a won one is the one listed
local Au = X._test.auction
T.check(Au.minLevel(nat(150)) == 70 and Au.minLevel(nat(169)) == 23 and Au.minLevel(nat(3)) == 32, "the least levels: Mewtwo, Crobat, Venusaur")
local won, shinyWon = 0, 0
for n = 1, 600 do
  for k = 0, 11 do
    local L = Au.generate(s, k, n, 0)
    if Or.fixed(L.sp) and (won < 6 or L.shiny and shinyWon < 2) then
      s.money, s.party = 999999, {}
      if Au.bid(s, L, 999999, L.finish - 60) then
        Au.settle(s, L.finish + 1)
        local got = s.party[1]
        T.check(got and got.species == L.sp and got.level == L.level and sameIvs(got.ivs, L.ivs) and (P.isShiny(got) == true) == (L.shiny == true)
          and got.metLevel == Or.level(L.sp), "won as listed: " .. L.name .. (L.shiny and " (shiny)" or ""))
        won = won + 1
        if L.shiny then shinyWon = shinyWon + 1 end
      end
    end
  end
end
T.check(won >= 6 and shinyWon == 2, "a few won, two of them shiny")

-- the GTS: a stranger's
local Gx = X._test.gts
mon = Gx.make(s, nat(25), 20, Gx.STRANGERS[1], 777 + 888 * 65536, false)
T.check(mon.metLevel == 0 and mon.metLocation == DAYCARE and mon.otId == 777 and mon.otSecretId == 888, "a stranger's: hatched, theirs")
T.check(mon.metGame ~= 1 and mon.metGame ~= 2, "never from Ruby or Sapphire")
mon = Gx.make(s, nat(384), 70, Gx.STRANGERS[1], 777 + 888 * 65536, true)
T.check(P.isShiny(mon) and mon.metLevel == 70 and mon.otId == 777, "a shiny legend for the stranger's IDs")
T.check(not P.isShiny(Gx.make(s, nat(251), 70, Gx.STRANGERS[1], 777, true)), "an event's: never shiny")

-- the Casino: the events' own
local Sl = X._test.slots
local events = 0
for day = 0, 40 do
  Sl.refresh(s, 1.7e9 + day * 86400)
  for i, p in ipairs(Sl.prizes()) do
    local e = p.special
    if p.kind == "mon" and e and e.ot and not p.claimed then
      local store = Sl.store:get("slots")
      store.tickets = 99999
      Sl.store:set("slots", store)
      s.party = {}
      T.check(Sl.redeem(s, i), "redeemed: " .. e.key)
      local got = s.party[1]
      local gender = got.otGender
      T.check(got.otName == e.ot and got.otId == e.id and got.metGame == 2 and got.metLocation == 255 and got.metLevel == e.level
        and (gender == 0 or gender == 1) and not P.isShiny(got) and got.modernFatefulEncounter == (e.dex == 151 or e.dex == 386), "the event's: " .. e.key)
      events = events + 1
    end
  end
end
T.check(events >= 20, "most of them came by (" .. events .. ")")

-- ------- the line at the foot of the Bank and of the GTS
local words = {}
for _, lang in ipairs({ "en", "de", "es", "fr", "it", "ja", "nb", "pt-br" }) do
  local L = assert(loadfile("mods/woob_os/lang/" .. lang .. ".lua"))().strings
  for _, key in ipairs({ "bank.savNote", "gts.savNote" }) do
    T.check(type(L[key]) == "string" and L[key]:find(".sav", 1, true), key .. " names the .sav (" .. lang .. ")")
  end
  if lang == "en" then words.bank, words.gts = L["bank.savNote"], L["gts.savNote"] end
end
do
  local K = X._test.kit
  local note, notes = K.footNote, {}
  K.footNote = function(text, x, foot, w, c)
    local h = note(text, x, foot, w, c)
    notes[#notes + 1] = { text = text, foot = foot, h = h }
    return h
  end
  for _, app in ipairs({ "bank", "gts" }) do
    for _, upright in ipairs({ false, true }) do
      local win = X._test.apps.byId(app).window({ session = s, mode = "pc", family = "rse", rows = {}, app = app }, X._test.env)
      local body = upright and { 0, 14, 130, 240 } or { 0, 14, 300, 130 }
      notes = {}
      K.frame(G, upright and { width = 540, height = 1170 } or { width = 1280, height = 720 },
        { height = 160, minWidth = 200, maxWidth = 300, portraitWidth = 160, portraitHeight = 260, portraitAspect = 0.9 }, clock)
      local ok, err = pcall(win.draw, body, clock, upright)
      T.check(ok, app .. " drawn (" .. tostring(err) .. ")")
      T.check(#notes == 1 and notes[1].text == words[app] and notes[1].foot == body[2] + body[4] and notes[1].h > 4,
        app .. (upright and ", upright" or "") .. ": the line at its foot")
    end
  end
  K.footNote = note
end

-- ------- out to a cartridge save and back
s.modData = { woob_os = { bank = { balance = 5000 } } }
local bytes, why = SaveConvert.exportSav(Schema.toSaveTable(s), GAME)
T.check(type(bytes) == "string" and #bytes == 131072, "exported (" .. tostring(why) .. ")")
local back = bytes and SaveConvert.importSav(bytes, GAME, GAME)
T.check(back ~= nil, "and read again")
if back then
  T.check(not (back.modData and back.modData.woob_os), "the Bank isn't in a cartridge save")
  local again = Schema.fromSaveTable(back)
  local box = Storage.ensure(again).boxes
  T.check(box[1].mons[1] and box[1].mons[1].level == 21 and box[3].mons[7] and box[3].mons[7].level == 21, "both still Lv. 21 ("
    .. tostring(box[1].mons[1] and box[1].mons[1].level) .. ", " .. tostring(box[3].mons[7] and box[3].mons[7].level) .. ")")
end

T.finish("woob_os cartridge saves (" .. GAME .. ")")
