-- Where a Pokémon WoobOS hands out counts as from, on Ruby, Sapphire, Emerald, FireRed and LeafGreen: R-Bay's lots, the
-- Casino's prizes, the GTS. The game writes one it gives as met at its level right where the player stands, which no wild
-- one of that kind was; each has an origin that exists here, so a cartridge save (.sav) with it holds up in PKHeX:
--   * a kind that breeds: hatched at the Day Care's route (any IVs; a personality its kind can have)
--   * a legendary one: met where the games have it, at its level there, by the player
--   * one the games never had in the open, or only with next to no IVs: its event's -- that trainer, ID and level
--   * Ditto and Unown: a wild one's
-- All but the first have their personality and IVs out of one number of the game's random numbers, `seed` below: whoever
-- shows the IVs beforehand (R-Bay) keeps it.
--
--   Or = origin(engine [, world])   world: another generation's own table and answers (src/ds/origin.lua): { origins,
--       national(sp) -> its number there | nil, hatches(sp), fits(n, pid), hatch: the level Eggs hatch at } ; its Or.stamp is its own too
--   Or.hatches(sp) -> the species, or one of its line, comes out of an Egg (the cartridge's 386 only)
--   Or.fixed(sp) -> its personality and IVs come from a seed
--   Or.level(sp) -> the least level it can have (0: any)
--   Or.canShine(sp) -> false for the events that never gave a shiny one
--   Or.draw(sp, x, tries, tid, sid, shiny) -> a seed (the best IVs of `tries`), the same one for the same x (1 .. 2^31 - 2)
--   Or.read(sp, seed) -> personality, iv1, iv2 (HP, Attack, Defense ; Speed, Sp. Atk, Sp. Def, five bits each), the OT's gender
--   Or.ivs(sp, seed, into) -> the six IVs
--   Or.personality(sp, seed, tid, sid, shiny, ivs) -> the personality to make it with | nil (not one of the 386) ; ivs: the
--       ones it will have, where they are known already
--   Or.stamp(mon, seed, roll) -> the same Pokémon with its origin written in. roll: IVs of its own for one that hatches (the
--       game draws a given one's along with its personality, as no Egg's are)
--   Or.event(e, x) -> personality, ivs, the OT's gender, for an event's Pokémon e = { dex, id, seeds }

local floor = math.floor
local DITTO, UNDISCOVERED = 13, 15
local NATIONAL, HATCH_LEVEL = 386, 5
local IV_KEYS = { "hp", "atk", "def", "spe", "spa", "spd" }
local U32, M = 4294967296, 2147483647

-- the games, as a cartridge save numbers them
local SAPPHIRE, RUBY, EMERALD, FIRERED, LEAFGREEN = 1, 2, 3, 4, 5
-- where Eggs hatch: Route 117, and Four Island on FireRed and LeafGreen
local DAYCARE = { [SAPPHIRE] = 32, [RUBY] = 32, [EMERALD] = 32, [FIRERED] = 146, [LEAFGREEN] = 146 }
local EVENT = 255

-- by National Dex number: level, the place by game (the first is for the games without it), fateful: the bit a few have
local function kanto(level, place, fateful) return { level = level, game = FIRERED, at = { [FIRERED] = place, [LEAFGREEN] = place }, fateful = fateful } end
local function hoenn(level, place) return { level = level, game = EMERALD, at = { [SAPPHIRE] = place, [RUBY] = place, [EMERALD] = place } } end
local function one(level, game, place, fateful) return { level = level, game = game, at = { [game] = place }, fateful = fateful } end
local function navel() return { level = 70, game = EMERALD, at = { [EMERALD] = 211, [FIRERED] = 174, [LEAFGREEN] = 174 }, fateful = true } end
local function event(level, ot, id, more)
  local e = more or {}
  e.level, e.ot, e.id, e.event = level, ot, id, true
  return e
end
local ORIGIN = {
  [132] = { level = 23, game = FIRERED, at = { [FIRERED] = 114, [LEAFGREEN] = 114 }, wild = "ditto", slot = 4 },
  [144] = kanto(50, 139), [145] = kanto(50, 142), [146] = kanto(50, 175), [150] = kanto(70, 141),
  [151] = event(10, "Aura", 20078, { fateful = true }),
  [201] = { level = 25, game = FIRERED, at = { [FIRERED] = 188, [LEAFGREEN] = 188 }, wild = "unown" },
  [243] = event(70, "10 ANIV", 10), [244] = event(70, "10 ANIV", 10), [245] = event(70, "10 ANIV", 10),
  [249] = navel(), [250] = navel(), [251] = event(70, "10 ANIV", 10),
  [377] = hoenn(40, 82), [378] = hoenn(40, 81), [379] = hoenn(40, 83),
  [380] = one(50, EMERALD, 73, true), [381] = one(50, EMERALD, 73, true),
  -- (Kyogre and Groudon as Emerald has them: on Ruby and Sapphire not every trainer ID can have met them)
  [382] = one(70, EMERALD, 203), [383] = one(70, EMERALD, 205), [384] = hoenn(70, 85),
  [385] = event(5, "WISHMKR", 20043, { gender = 0, shiny = true }),
  [386] = { level = 30, game = EMERALD, at = { [EMERALD] = 200, [FIRERED] = 187, [LEAFGREEN] = 187 }, fateful = true },
}

-- the wild slots, out of a hundred (the land's twelve)
local SLOT_END = { 20, 40, 50, 60, 70, 80, 85, 90, 94, 98, 99, 100 }
-- the Tanoby Ruins' seven chambers (188 on), a letter a slot (A 0 .. Z 25, ! 26, ? 27)
local CHAMBERS = {
  { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 27 }, { 2, 2, 2, 3, 3, 3, 7, 7, 7, 20, 20, 14 }, { 13, 13, 13, 13, 18, 18, 18, 18, 8, 8, 4, 4 },
  { 15, 15, 11, 11, 9, 9, 17, 17, 17, 16, 16, 16 }, { 24, 24, 19, 19, 6, 6, 6, 5, 5, 5, 10, 10 },
  { 21, 21, 21, 22, 22, 22, 23, 23, 12, 12, 1, 1 }, { 25, 25, 25, 25, 25, 25, 25, 25, 25, 25, 25, 26 },
}

-- ------- the cartridge's random numbers

local state = 0
local function roll()
  local lo, hi = state % 65536, floor(state / 65536)
  state = (lo * 0x4E6D + ((lo * 0x41C6 + hi * 0x4E6D) % 65536) * 65536 + 0x6073) % U32
  return floor(state / 65536)
end
local function slotOf(n)
  for i = 1, 12 do if n < SLOT_END[i] then return i end end
  return 12
end
local function letterOf(hi, lo)
  return ((floor(hi / 256) % 4) * 64 + (hi % 4) * 16 + (floor(lo / 256) % 4) * 4 + lo % 4) % 28
end

-- a seed's Pokémon -> personality, iv1, iv2, the OT's gender (events) ; nil: none of that kind comes of it
local function calc(e, seed)
  state = seed
  local lo, hi
  if e.event then
    hi, lo = roll(), roll()
    local iv1, iv2, g = roll() % 32768, roll() % 32768, roll()
    local gender = e.gender
    if not gender then
      if e.seeds then gender = floor(g / 3) % 2 else gender = 1 - floor(g / 128) % 2 end
    end
    return hi * 65536 + lo, iv1, iv2, gender
  elseif e.wild then
    local slot = slotOf(roll() % 100)
    if e.slot and slot ~= e.slot then return nil end
    if e.wild ~= "plain" then roll() end  -- (its level: one only)
    if e.wild ~= "unown" then
      local nature = roll() % 25
      repeat lo, hi = roll(), roll() until (hi * 65536 + lo) % 25 == nature
    else
      local letter = CHAMBERS[seed % 7 + 1][slot]
      repeat hi, lo = roll(), roll() until letterOf(hi, lo) == letter
    end
  else
    lo, hi = roll(), roll()
  end
  local iv1, iv2 = roll() % 32768, roll() % 32768
  -- (`first`: after what it holds a letter is drawn, out of as many as may be open -- the first of them, A)
  if e.first then
    roll()
    local n, open = roll(), false
    for i = 1, #e.first do open = open or n % e.first[i] == 0 end
    if not open then return nil end
  end
  return hi * 65536 + lo, iv1, iv2
end
local function sumOf(iv) return iv % 32 + floor(iv / 32) % 32 + floor(iv / 1024) end

-- shiny for these IDs: the four halves' top 13 bits cancel out (from the top bit down: most end at once)
local function shines(pid, tid, sid)
  local a, b, c, d, v = floor(pid / 65536), pid % 65536, tid % 65536, sid % 65536, 32768
  while v >= 8 do
    local n = 0
    if a >= v then a, n = a - v, n + 1 end
    if b >= v then b, n = b - v, n + 1 end
    if c >= v then c, n = c - v, n + 1 end
    if d >= v then d, n = d - v, n + 1 end
    if n % 2 == 1 then return false end
    v = v / 2
  end
  return true
end

-- a shiny wild one's seed: the numbers run on from x until two in a row are a shiny personality, then the seed it could
-- have come from is looked for in the last ones before it
local RING = 128
local ring = {}
local function wildShiny(e, x, tid, sid)
  state = x * 2 + 1
  local before = 0
  for i = 1, 2000000 do
    ring[i % RING] = state
    local r = roll()
    if i > RING and shines(before * 65536 + r, tid, sid) then
      local on = state
      local pid = e.wild == "unown" and before * 65536 + r or r * 65536 + before
      for back = 3, RING - 1 do
        local seed = ring[(i - back) % RING]
        if calc(e, seed) == pid then return seed end
      end
      state = on
    end
    before = r
  end
end

return function(engine, world)
  local Or = {}
  local lines
  local ORIGIN = world and world.origins or ORIGIN

  local function breeds(Breeding, sp)
    local groups = Breeding.eggGroups(sp)
    return groups[1] ~= UNDISCOVERED and groups[1] ~= DITTO
  end
  -- by the line's first species: an Egg of it exists
  local function build()
    local Breeding, P = engine("src.core.game3.breeding"), engine("src.core.game3.pokemon")
    if not (Breeding and Breeding.eggGroups and Breeding.eggSpecies and P and P.speciesFromNational) then return {} end
    local got = {}
    for n = 1, NATIONAL do
      local sp = P.speciesFromNational(n)
      if sp and breeds(Breeding, sp) then got[Breeding.eggSpecies(sp)] = true end
    end
    return got
  end
  local function national(sp)
    if world then return world.national(sp) end
    sp = tonumber(sp)
    local P = engine("src.core.game3.pokemon")
    local n = sp and P and P.national and tonumber(P.national(sp))
    return n and n >= 1 and n <= NATIONAL and n or nil
  end
  local function originOf(sp)
    local n = national(sp)
    return n and ORIGIN[n] or nil
  end
  local function rnd(n)
    local R = love and love.math and love.math.random or math.random
    return R(0, n)
  end

  function Or.hatches(sp)
    if world then return world.hatches(sp) end
    local Breeding = engine("src.core.game3.breeding")
    if not (national(sp) and Breeding) then return false end
    lines = lines or build()
    return lines[Breeding.eggSpecies(tonumber(sp))] == true
  end
  function Or.fixed(sp)
    local e = originOf(sp)
    return e ~= nil and not e.free
  end
  function Or.level(sp)
    local e = originOf(sp)
    if e then return e.level end
    return national(sp) and (world and world.hatch or HATCH_LEVEL) or 0
  end
  function Or.canShine(sp)
    local e = originOf(sp)
    return not (e and (e.event or e.never) and not e.shiny)
  end

  local function drawOf(e, x, tries, tid, sid, shiny)
    if e.id then tid, sid = e.id, e.sid or 0 end
    x = floor(tonumber(x) or 1) % M
    if x == 0 then x = 1 end
    if shiny and e.wild then return wildShiny(e, x, tid or 0, sid or 0) end
    local best, bestSum, left = nil, -1, tries
    -- (one seed in 8192 is a shiny one's)
    for _ = 1, shiny and 400000 or 4000 do
      x = (x * 48271) % M
      local seed = x % 65536
      if e.seeds then
        seed = e.seeds[x % #e.seeds + 1]
      elseif not e.event then
        local hi = seed
        x = (x * 48271) % M
        seed = hi * 65536 + x % 65536
      end
      -- (a shiny one: its personality alone first, most are turned down)
      local go = true
      if shiny then
        state = seed
        local a, b = roll(), roll()
        go = shines(a * 65536 + b, tid or 0, sid or 0)  -- (either half first: the test is the same)
      end
      local pid, iv1, iv2
      if go then pid, iv1, iv2 = calc(e, seed) end
      if pid and shines(pid, tid or 0, sid or 0) == (shiny == true) then
        local sum = sumOf(iv1) + sumOf(iv2)
        if sum > bestSum then best, bestSum = seed, sum end
        left = left - 1
        if left <= 0 then break end
      end
    end
    return best
  end
  function Or.draw(sp, x, tries, tid, sid, shiny)
    local e = Or.fixed(sp) and originOf(sp)
    return e and drawOf(e, x, tries or 1, tid, sid, shiny) or nil
  end
  function Or.read(sp, seed)
    local e = Or.fixed(sp) and originOf(sp)
    if not (e and tonumber(seed)) then return nil end
    return calc(e, seed)
  end
  local function spread(iv1, iv2, into)
    into.hp, into.atk, into.def = iv1 % 32, floor(iv1 / 32) % 32, floor(iv1 / 1024)
    into.spe, into.spa, into.spd = iv2 % 32, floor(iv2 / 32) % 32, floor(iv2 / 1024)
    return into
  end
  function Or.ivs(sp, seed, into)
    local pid, iv1, iv2 = Or.read(sp, seed)
    return pid and spread(iv1, iv2, into or {}) or nil
  end

  -- a hatched one's personality, by its kind: Nidoran, Volbeat and Illumise are told apart by one bit of it, Wurmple's
  -- two ways by its top half
  local function fits(n, pid)
    if world then return world.fits(n, pid) end
    if (n >= 29 and n <= 31) or n == 314 then return pid % 65536 < 32768 end
    if (n >= 32 and n <= 34) or n == 313 then return pid % 65536 >= 32768 end
    if n == 266 or n == 267 then return floor(pid / 65536) % 10 <= 4 end
    if n == 268 or n == 269 then return floor(pid / 65536) % 10 > 4 end
    return true
  end
  -- a shiny personality and IVs that go together by chance the way a Gen 3 event's do: the IVs are the top halves of two
  -- numbers in a row, and half the personality is one of the three before them
  local function byChance(pid, iv)
    local one, two = iv.hp + iv.atk * 32 + iv.def * 1024, iv.spe + iv.spa * 32 + iv.spd * 1024
    local a, b, more = floor(pid / 65536) % 32768, pid % 32768, one * 0x4E6D
    a, b = floor(a / 8), floor(b / 8)
    for low = 0, 65535 do
      if (floor((low * 0x4E6D + 0x6073) / 65536) + low * 0x41C6 + more) % 32768 == two then
        local lo, hi = low, one
        for _ = 1, 3 do
          local x = (lo * 0xEB65 + ((lo * 0xEEB9 + hi * 0xEB65) % 65536) * 65536 + 0x0A3561A1) % U32
          lo, hi = x % 65536, floor(x / 65536)
          local top = floor(hi % 32768 / 8)
          if top == a or top == b then return true end
        end
      end
    end
    return false
  end
  Or.byChance = byChance
  function Or.personality(sp, seed, tid, sid, shiny, ivs)
    local n = national(sp)
    if not n then return nil end
    if Or.fixed(sp) then return (Or.read(sp, seed)) end
    for _ = 1, shiny and 400000 or 400 do
      local pid = rnd(65535) * 65536 + rnd(65535)
      -- (a shiny one's low half isn't under 256, as the later games' mystery gifts' is)
      if fits(n, pid) and shines(pid, tonumber(tid) or 0, tonumber(sid) or 0) == (shiny == true)
        and not (shiny and (pid % 65536 < 256 or ivs and byChance(pid, ivs))) then return pid end
    end
    return nil
  end

  local function restat(mon)
    local P = engine("src.core.game3.pokemon")
    if P and P.applyStats then
      pcall(P.applyStats, mon)
      mon.hp = mon.maxHp or mon.hp
    end
  end

  function Or.stamp(mon, seed, reroll)
    if type(mon) ~= "table" then return mon end
    local sp, level = mon.species or mon.speciesId, tonumber(mon.level) or 0
    local game = tonumber(mon.metGame) or 0
    local e = originOf(sp)
    if e then
      local pid, iv1, iv2, gender = Or.read(sp, seed)
      -- (one made without its seed, or below its level: as the game wrote it)
      if not pid or pid ~= mon.personality or level < e.level then return mon end
      mon.ivs = spread(iv1, iv2, mon.ivs or {})
      mon.metLevel, mon.modernFatefulEncounter = e.level, e.fateful or false
      if e.event then
        mon.metGame, mon.metLocation, mon.language = RUBY, EVENT, 2
        mon.ot, mon.otName, mon.otId, mon.otSecretId, mon.otGender = e.ot, e.ot, e.id, 0, gender
      else
        if not e.at[game] then game = e.game end
        mon.metGame, mon.metLocation = game, e.at[game]
        if e.wild == "unown" then mon.metLocation = e.at[game] + seed % 7 end
      end
      restat(mon)
      return mon
    end
    if level < HATCH_LEVEL or not DAYCARE[game] then return mon end
    local ok, hatches = pcall(Or.hatches, sp)
    if not (ok and hatches) then return mon end
    mon.metLevel, mon.metLocation = 0, DAYCARE[game]
    -- (Feebas evolves by its Beauty)
    if national(sp) == 350 then
      mon.contest = type(mon.contest) == "table" and mon.contest or {}
      mon.contest.beauty = math.max(tonumber(mon.contest.beauty) or 0, 170)
      mon.contest.sheen = math.max(tonumber(mon.contest.sheen) or 0, 255)
    end
    if reroll then
      mon.ivs = mon.ivs or {}
      local star = shines(tonumber(mon.personality) or 0, tonumber(mon.otId) or 0, tonumber(mon.otSecretId) or 0)
      for _ = 1, 20 do
        for _, key in ipairs(IV_KEYS) do mon.ivs[key] = rnd(31) end
        if not (star and byChance(mon.personality, mon.ivs)) then break end
      end
      restat(mon)
    end
    return mon
  end

  -- an event's Pokémon by its own trainer (the Casino's limited prizes)
  function Or.event(e, x)
    local of = { event = true, id = e.id, sid = e.sid, seeds = e.seeds }
    local seed = drawOf(of, x, 1, e.id, e.sid or 0, false)
    if not seed then return nil end
    local pid, iv1, iv2, gender = calc(of, seed)
    return pid, spread(iv1, iv2, {}), gender
  end

  return Or
end
