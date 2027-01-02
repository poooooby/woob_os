-- Where a Pokémon WoobOS hands out counts as from, on HeartGold, SoulSilver, Black and White: R-Bay's lots, the Casino's
-- prizes, the GTS. src/origin.lua's (its header) with these games' own places, so a cartridge save (.sav) with one holds up
-- in PKHeX:
--   * a kind that breeds: hatched near the Day Care
--   * a legendary one: met where HeartGold, SoulSilver, Diamond, Pearl or Platinum have it, at its level there ; on Black
--     and White come over with the Poké Transfer, or met where these two have it
--   * one only events gave: its event's -- that trainer, ID and level
--   * Ditto and Unown: a wild one's
-- Gen 4's legends and wild ones have their personality and IVs out of one seed ; the events' and Black and White's own
-- don't (`free`).
--
--   Or = origin(numbers)(engine, Gd)   numbers: src/origin.lua ; Gd: the game's facts (src/gen4/data.lua, src/gen5/data.lua)
--   src/origin.lua's Or.hatches, fixed, level, canShine, draw, read, ivs, personality, and
--   Or.start(sp, level, seed, tid, sid, shiny, word, ivs) -> personality | nil (the game's own), seed, shiny
--       word(shiny) -> the game's own personality, for Black and White's ; ivs: src/origin.lua's
--   Or.stamp(mon, seed, s, shiny) -> the same Pokémon with its origin written in (its IVs, its nature and all)

local floor = math.floor
local HG, SS, DIAMOND, PLATINUM = 7, 8, 10, 12
local BLACK, WHITE, WHITE2 = 21, 20, 22
local POKE, CHERISH = 4, 16
-- the ground it stood on, as the games keep it
local GRASS, ROCK, CAVE, WATER, BUILDING, GIVEN = 2, 4, 5, 7, 9, 24
-- a few places: the Poké Transfer's, the two Day Care's and where their Eggs hatch (Route 34, Route 3)
local TRANSFER = 30001
-- the ribbons the events came with
local WISHING, CLASSIC, PREMIER = "77", "78", "79"
local DAYCARE = { [4] = { from = 2000, at = 182, level = 0 }, [5] = { from = 60002, at = 16, level = 1 } }

local function met(level, game, place, ground, fateful)
  return { level = level, game = game, place = place, ground = ground, fateful = fateful }
end
local function event(level, game, place, ot, id, sid, gender, ribbon)
  return { level = level, game = game, place = place, ot = ot, id = id, sid = sid, gender = gender, fateful = true,
           ball = CHERISH, never = true, free = true, ribbon = ribbon or CLASSIC }
end
-- by National Dex number
local FOUR = {
  [132] = { level = 10, game = HG, place = 182, ground = GRASS, wild = "plain", slot = 10 },
  [144] = met(50, HG, 203, CAVE), [145] = met(50, HG, 158), [146] = met(50, HG, 219, CAVE), [150] = met(70, HG, 199, CAVE),
  [151] = event(5, HG, 3073, "FAL2010", 10160, 39598, 1, PREMIER),
  -- (an A: the letters of the Ruins' four walls, ten, seven, five and four, open one after another or not)
  [201] = { level = 5, game = HG, place = 209, ground = CAVE, wild = "plain", first = { 10, 14, 15, 17, 19, 21, 22, 26 } },
  [243] = met(40, HG, 177, GRASS), [244] = met(40, HG, 177, GRASS), [245] = met(40, HG, 206, CAVE),
  [249] = met(45, SS, 218, WATER), [250] = met(45, HG, 205, BUILDING),
  [251] = event(50, HG, 3060, "GAMESTP", 2271, 10415, 1),
  [377] = met(30, PLATINUM, 125, CAVE), [378] = met(30, PLATINUM, 124, CAVE), [379] = met(30, PLATINUM, 123, CAVE),
  [380] = met(40, SS, 140, BUILDING), [381] = met(40, HG, 140, BUILDING),
  [382] = met(50, HG, 232, CAVE), [383] = met(50, SS, 232, CAVE), [384] = met(50, HG, 232, CAVE),
  [385] = event(5, HG, 3060, "SMR2010", 6260, 48628, 1),
  [386] = event(50, DIAMOND, 3060, "Gamestp", 6218, 31630, 0),
  [480] = met(50, PLATINUM, 89, CAVE), [481] = met(50, PLATINUM, 16, GRASS), [482] = met(50, PLATINUM, 88, CAVE),
  [483] = met(1, HG, 231, GIVEN), [484] = met(1, HG, 231, GIVEN), [487] = met(1, HG, 231, GIVEN),
  [485] = met(50, PLATINUM, 84, CAVE), [486] = met(1, PLATINUM, 64, CAVE), [488] = met(50, PLATINUM, 16, GRASS),
  [490] = event(50, DIAMOND, 3060, "TRU", 9297, 60303, 1),
  [491] = met(50, PLATINUM, 79, GRASS), [492] = met(30, PLATINUM, 63, nil, true),
  [493] = event(100, DIAMOND, 3060, "TRU", 11079, 62276, 0),
}
local function here(level, game, place, never)
  return { level = level, game = game, place = place, never = never, free = true }
end
local FIVE = {
  [494] = here(15, BLACK, 62, true),
  [638] = here(42, BLACK, 74), [639] = here(42, BLACK, 73), [640] = here(42, BLACK, 55),
  [641] = here(40, BLACK, 25), [642] = here(40, WHITE, 25), [643] = here(50, BLACK, 45, true), [644] = here(50, WHITE, 45, true),
  [645] = here(70, BLACK, 70), [646] = here(75, BLACK, 61),
  [647] = event(15, BLACK, 40001, "SMR2012", 8272, 0, 0, WISHING), [648] = event(50, BLACK, 40001, "SPR2013", 3013, 0, 1, WISHING),
  [649] = event(15, WHITE2, 40069, "Plasma", 10072, 0, 0),
}
for n, e in pairs(FOUR) do FIVE[n] = e end

return function(numbers)
  return function(engine, Gd)
    local gen = Gd.gen
    local ORIGIN = gen == 4 and FOUR or FIVE
    local care = DAYCARE[gen]
    local function national(sp)
      sp = Gd.def(sp)
      return sp and sp <= Gd.SPECIES and sp or nil
    end
    -- (every other kind comes out of an Egg, Phione out of Manaphy's)
    local function hatches(sp)
      local n = national(sp)
      return n ~= nil and ORIGIN[n] == nil
    end
    -- (an evolved kind of one gender: its first stage was of that one, out of a hundred and so many of 256 female)
    local function fits(n, pid)
      if n == 413 or n == 478 then return pid % 256 < 127 end  -- Wormadam, Froslass
      if n == 416 then return pid % 256 < 31 end  -- Vespiquen
      if n == 414 or n == 475 then return pid % 256 >= 127 end  -- Mothim, Gallade
      -- (Nidoran, Volbeat and Illumise: one bit tells them apart)
      if gen == 4 and (n >= 29 and n <= 31 or n == 314) then return pid % 65536 < 32768 end
      if gen == 4 and (n >= 32 and n <= 34 or n == 313) then return pid % 65536 >= 32768 end
      if n == 266 or n == 267 then return floor(pid / 65536) % 10 <= 4 end
      if n == 268 or n == 269 then return floor(pid / 65536) % 10 > 4 end
      return true
    end
    local Or = numbers(engine, { origins = ORIGIN, national = national, hatches = hatches, fits = fits, hatch = 1 })

    -- Black and White's wild ones and the ones standing somewhere: the top bit goes with the lowest ones of the IDs and
    -- of the personality
    local function paired(pid, tid, sid)
      return (pid >= 2147483648) == ((pid % 2 + tid % 2 + sid % 2) % 2 == 1)
    end

    function Or.start(sp, level, seed, tid, sid, shiny, word, ivs)
      local n = national(sp)
      if not n then return nil, nil, shiny end
      local e = ORIGIN[n]
      shiny = shiny and Or.canShine(sp) or false
      if e and level < e.level then return nil, nil, shiny end
      if e and not e.free then
        if not seed then seed = Or.draw(sp, love and love.math and love.math.random(1, 2147483646) or math.random(1, 2147483646), 1, tid, sid, shiny) end
        return Or.personality(sp, seed, tid, sid, shiny), seed, shiny
      end
      if e and e.id then tid, sid = e.id, e.sid end
      if gen == 4 or e and e.game <= PLATINUM then return Or.personality(sp, nil, tid, sid, shiny, ivs), nil, shiny end
      for _ = 1, 200 do
        local pid = word(shiny, tid, sid)
        if not pid then return nil, nil, shiny end
        -- (an event's: its first ability)
        local right
        if e and e.id then right = floor(pid / 65536) % 2 == 0 else right = not e or paired(pid, tid, sid) end
        if right and fits(n, pid) then return pid, nil, shiny end
      end
      return nil, nil, shiny
    end

    local function today(s, mon)
      if gen == 4 then
        local M = engine("src.core.game4.summary.Memo")
        pcall(M and M.met or error, s, mon)
        return mon.metDate or os.date("%Y-%m-%d")
      end
      local C = engine("src.core.game5.Clock")
      local ok, d = pcall(C and C.date or error, s)
      if not (ok and type(d) == "table") then d = os.date("*t") end
      return { d.year % 100, d.month, d.day }
    end

    function Or.stamp(mon, seed, s, shiny)
      if type(mon) ~= "table" then return mon end
      local sp = tonumber(mon.species or mon.id)
      local n, level = national(sp), tonumber(mon.level) or 0
      if not n then return mon end
      local e = ORIGIN[n]
      if e and level < e.level then return mon end
      local iv
      if e and not e.free then
        iv = seed and Or.ivs(sp, seed) or nil
        -- (one made without its seed: as the game wrote it)
        if not iv then return mon end
        mon.ivs[1], mon.ivs[2], mon.ivs[3], mon.ivs[4], mon.ivs[5], mon.ivs[6] = iv.hp, iv.atk, iv.def, iv.spe, iv.spa, iv.spd
      end
      -- (a shiny hatched one whose IVs go with its personality by chance: one of them a point off)
      if gen == 4 and shiny and not e then
        for i = 1, 6 do
          local v = mon.ivs
          if not Or.byChance(mon.pid, { hp = v[1], atk = v[2], def = v[3], spe = v[4], spa = v[5], spd = v[6] }) then break end
          v[i] = v[i] < 31 and v[i] + 1 or 30
        end
      end
      local day = today(s, mon)
      mon.metLocation, mon.metLevel = e and e.place or care.at, e and e.level or care.level
      mon.fateful = e and e.fateful or nil
      mon.ball = e and e.ball or POKE
      mon.metTerrain = e and e.ground or nil
      if e and e.ribbon then mon.ribbons = { [e.ribbon] = true } end
      if gen == 4 then
        mon.metDate = day
        mon.metGame = e and e.game or nil
        if not e then mon.eggLocation, mon.eggDate = care.from, day end
        -- (Feebas evolves by its Beauty)
        if n == 350 then mon.beauty, mon.sheen = 170, 255 end
      else
        mon.metOn, mon.origin = day, e and e.game or nil
        if not e then
          mon.eggLocation, mon.eggOn = care.from, { day[1], day[2], day[3] }
        elseif e.game <= PLATINUM then
          mon.metLocation, mon.metLevel, mon.nature = TRANSFER, level, mon.pid % 25
        end
      end
      if e and e.ot then
        mon.otId, mon.otSecret, mon.otGender = e.id, e.sid, e.gender
        mon[gen == 4 and "ot" or "otName"] = e.ot
      end
      return mon
    end

    return Or
  end
end
