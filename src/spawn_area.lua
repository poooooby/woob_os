-- WoobleSpawns (modern_spawns): where its tables put a species, for the Pokédex's Where tab. While it's on,
-- the wild Pokémon walking in grass, surfing and (where it makes them) biting a Good or Super Rod are its
-- own, not the cart's, so those rows come from here; the rest (the Old Rod, Rock Smash) stay the cart's.
-- Read only, through its public exports (api 2): locate (every map and kind a species can be met on),
-- settings (TIME OF DAY SPAWNS), and each map's odds: since its 0.18.0 its own `encounters(mapId, opts)`
-- (every species on the map, its chance, levels and method, as its encounter hook draws them: the cart's
-- odds per slot, COMPLETE's pools, TIME OF DAY SPAWNS' weights, Gen 2's rods only where there's water);
-- before that worked out here from tableFor (each slot's species and levels) and poolFor (COMPLETE: what
-- each slot can turn into, each equally likely), a little off on Gen 1 and with TIME OF DAY SPAWNS.
--
--   Sa = SpawnArea({ spawns = fn -> exports | nil, gen = 1 | 2 | 3 })
--   Sa.active() -> the exports while it's on, else nil (read when a page is made, never per frame)
--   Sa.rows(id, nat) -> { { mapId, method, lo, hi, chance (0..100), rare?, when? ("day" | "night") } } | nil
--                  (nil: it's off; `id` its species id, "PIKACHU"; `rare`: a legendary's home, met
--                  1 in 1024 or so; `when`: only then, with TIME OF DAY SPAWNS on)
--                  `id` may be a list of ids; `nat`: a species' own National number (nil for a form). On Gen 3
--                  the engine makes a species' id from its name, so with a translation mod WEEDLE is ASPICOT
--                  from the moment the names are read again, while WoobleSpawns' tables keep the ids they were
--                  made with: the id it knows the number by (its candidates) is asked for too
--   Sa.replaces(method) -> true for a method whose cart rows its own stand in for

local floor, max, min = math.floor, math.max, math.min

-- (each slot's share of its table, percent, as each game rolls them)
local G3_LAND = { 20, 20, 10, 10, 10, 10, 5, 5, 4, 4, 1, 1 }
local G3_WATER = { 60, 30, 5, 4, 1 }
local G3_GOOD = { 60, 20, 20 }
local G3_SUPER = { 40, 40, 15, 4, 1 }
local G1_LAND = { 20, 20, 15, 10, 10, 10, 5, 5, 4, 1 }
local G2_LAND = { 30, 30, 20, 10, 5, 4, 1 }
local G2_WATER = { 60, 30, 10 }
local G2_TIMES = { "MORN", "DAY", "NITE" }

-- (its table kinds -> the Where tab's methods; a legendary's home is "grass" / "water" on every game)
local METHOD = {
  [1] = { grass = "grass", water = "surf", superRod = "super" },
  [2] = { grass = "grass", water = "surf", ["fish.good"] = "good", ["fish.super"] = "super" },
  [3] = { land = "grass", grass = "grass", water = "surf", ["fish.good"] = "good", ["fish.super"] = "super" },
}
local WEIGHTS = {
  [1] = { grass = G1_LAND, water = G1_LAND },
  [3] = { land = G3_LAND, grass = G3_LAND, water = G3_WATER, ["fish.good"] = G3_GOOD, ["fish.super"] = G3_SUPER },
}
-- (the cart's rows its own replace: what it generates; Gen 1 and 2 show no other fishing)
local REPLACES = {
  [1] = { grass = true, surf = true, super = true },
  [2] = { grass = true, surf = true, good = true, super = true },
  [3] = { grass = true, surf = true, good = true, super = true },
}

return function(deps)
  local gen = deps.gen or 3
  -- (Sa.spawns: its exports, looked up; the tests swap it)
  local Sa = { spawns = deps.spawns }

  function Sa.active()
    local ex = Sa.spawns and Sa.spawns()
    if type(ex) ~= "table" or type(ex.locate) ~= "function" or type(ex.tableFor) ~= "function" then return nil end
    local ok, on = pcall(ex.isActive or error)
    return ok and on == true and ex or nil
  end

  function Sa.replaces(method) return REPLACES[gen][method] == true end

  -- (`ids`: a set of the species' ids)
  local function has(list, ids)
    for _, v in ipairs(list) do
      if ids[v] then return true end
    end
    return false
  end
  local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, got = pcall(fn, ...)
    return ok and got or nil
  end

  -- WoobleSpawns' own id for each National number (forms left out), read once: its pool is made once
  local natOf, natFrom
  local function ownId(ex, nat)
    if natFrom ~= ex then
      local list = call(ex.candidates, { includeSpecial = true })
      if type(list) ~= "table" or #list == 0 then return nil end
      natOf, natFrom = {}, ex
      for _, c in ipairs(list) do
        local n = tonumber(c.dex)
        if n and c.id and not c.form and not c.baseSpecies and not natOf[n] then natOf[n] = c.id end
      end
    end
    return natOf[nat]
  end

  -- the share of one table (and its pools) that is one of `ids`, percent, and its levels; nil when no slot is
  local function matchSlots(slots, weights, pools, ids, poolBase)
    local chance, lo, hi = 0, nil, nil
    local allLo, allHi
    for i, s in ipairs(slots) do
      local l = tonumber(s.minLevel or s.level) or 0
      local h = tonumber(s.maxLevel or s.level or s.minLevel) or l
      allLo, allHi = min(allLo or l, l), max(allHi or h, h)
      local w = weights and weights[i] or 0
      local pool = pools and pools[(poolBase or 0) + i]
      local share = 0
      if type(pool) == "table" and #pool > 0 then
        if has(pool, ids) then share = w / #pool end
      elseif ids[s.species] then
        share = w
      end
      if share > 0 then
        chance = chance + share
        lo, hi = min(lo or l, l), max(hi or h, h)
      end
    end
    return chance, lo, hi, allLo, allHi
  end

  -- one map's kind at one period -> chance, lo, hi (chance 0: it isn't in the table: a legendary's home),
  -- the table's own level range for that case
  local function oneKind(ex, mapId, kind, period, ids)
    local t = call(ex.tableFor, mapId, kind, period)
    if type(t) ~= "table" then return nil end
    local pools = call(ex.poolFor, mapId, kind, period)
    if gen == 2 and kind == "grass" then
      -- (seven slots for each of the morning, the day and the night, the pools 1-7, 8-14, 15-21: the best
      -- of the three)
      local best, lo, hi, aLo, aHi = 0, nil, nil, nil, nil
      for k, time in ipairs(G2_TIMES) do
        local slots = type(t.slots) == "table" and t.slots[time]
        if type(slots) == "table" then
          local c, l, h, al, ah = matchSlots(slots, G2_LAND, pools, ids, (k - 1) * 7)
          if c > best then best, lo, hi = c, l, h end
          aLo, aHi = min(aLo or al or 0, al or 0), max(aHi or ah or 0, ah or 0)
        end
      end
      return best, lo or aLo, hi or aHi
    end
    if gen == 2 and (kind == "fish.good" or kind == "fish.super") then
      -- (rows of a cumulative chance out of 255)
      local chance, lo, hi, prev = 0, nil, nil, 0
      local aLo, aHi
      for _, r in ipairs(t) do
        local c = tonumber(r.chance) or prev
        local l = tonumber(r.level) or 0
        aLo, aHi = min(aLo or l, l), max(aHi or l, l)
        if ids[r.species] then
          chance = chance + max(0, c - prev) * 100 / 256
          lo, hi = min(lo or l, l), max(hi or l, l)
        end
        prev = c
      end
      return chance, lo or aLo, hi or aHi
    end
    if gen == 1 and kind == "superRod" then
      -- (a bare list, each as likely)
      local list = t.slots or t
      local n, hit, lo, hi, aLo, aHi = #list, 0, nil, nil, nil, nil
      for _, r in ipairs(list) do
        local l = tonumber(r.level) or 0
        aLo, aHi = min(aLo or l, l), max(aHi or l, l)
        if ids[r.species] then
          hit = hit + 1
          lo, hi = min(lo or l, l), max(hi or l, l)
        end
      end
      return n > 0 and hit * 100 / n or 0, lo or aLo, hi or aHi
    end
    local slots = type(t.slots) == "table" and t.slots or nil
    if not slots then return nil end
    local weights = WEIGHTS[gen] and WEIGHTS[gen][kind] or G2_WATER
    local c, l, h, al, ah = matchSlots(slots, weights, pools, ids, 0)
    return c, l or al, h or ah
  end

  -- (the rows made: a legendary's home -- no chance of its own -- Rare; with TIME OF DAY SPAWNS, a row met
  -- only by day or only at night says so)
  local function finish(out, periods)
    for _, r in ipairs(out) do
      if r.chance <= 0 then r.rare = true end
      if periods[1] and not r.rare then
        if r.seenIn.day and not r.seenIn.night then r.when = "day"
        elseif r.seenIn.night and not r.seenIn.day then r.when = "night" end
      end
      r.seenIn = nil
    end
    return out
  end

  -- WoobleSpawns' own odds, map by map (exports.encounters): each section of the methods its tables stand in
  -- for (the Old Rod and Rock Smash stay the cart's rows); Gen 2's morning, day and night sections the best
  -- of the three; a map locate names with no slot of the species its home (Rare)
  local FROM_EXPORT = { grass = "grass", cave = "grass", surf = "surf", good = "good", super = "super" }
  local function fromEncounters(ex, ids, maps, periods)
    local out, byKey = {}, {}
    local function rowFor(mapId, method)
      local key = tostring(mapId) .. "|" .. method
      local r = byKey[key]
      if not r then
        r = { mapId = mapId, method = method, chance = 0, seenIn = {} }
        byKey[key] = r
        out[#out + 1] = r
      end
      return r
    end
    for mapId, kinds in pairs(maps) do
      local want = {}
      for kind in pairs(type(kinds) == "table" and kinds or {}) do
        local m = METHOD[gen][kind]
        if m then want[m] = true end
      end
      for _, period in ipairs(periods) do
        local enc = call(ex.encounters, mapId, { period = period or nil, time = "all" })
        for _, sec in ipairs(type(enc) == "table" and type(enc.sections) == "table" and enc.sections or {}) do
          local method = FROM_EXPORT[sec.method]
          if method and REPLACES[gen][method] then
            local chance, lo, hi, secLo, secHi = 0, nil, nil, nil, nil
            for _, m in ipairs(type(sec.mons) == "table" and sec.mons or {}) do
              local l = tonumber(m.minLevel) or 0
              local h = tonumber(m.maxLevel) or l
              secLo, secHi = min(secLo or l, l), max(secHi or h, h)
              if ids[m.id] and (tonumber(m.chance) or 0) > 0 then
                chance = chance + tonumber(m.chance)
                lo, hi = min(lo or l, l), max(hi or h, h)
              end
            end
            if lo then
              local r = rowFor(mapId, method)
              r.chance = max(r.chance, chance)
              r.lo, r.hi = min(r.lo or lo, lo), max(r.hi or hi, hi)
              if period then r.seenIn[period] = true end
            elseif want[method] and secLo then
              local r = rowFor(mapId, method)
              if r.chance <= 0 then r.lo, r.hi = min(r.lo or secLo, secLo), max(r.hi or secHi, secHi) end
            end
          end
        end
      end
      for m in pairs(want) do
        -- (a rod's table on a map with nowhere to fish -- Ice Path, Dark Cave -- isn't a place: its encounters
        -- leave it out)
        local rod = m == "old" or m == "good" or m == "super"
        if REPLACES[gen][m] and not rod and not byKey[tostring(mapId) .. "|" .. m] then rowFor(mapId, m) end
      end
    end
    for _, r in ipairs(out) do r.lo, r.hi = r.lo or 0, r.hi or r.lo or 0 end
    return finish(out, periods)
  end

  function Sa.rows(id, nat)
    local ex = Sa.active()
    if not ex then return nil end
    local ids = {}
    for _, v in ipairs(type(id) == "table" and id or { id }) do ids[v] = true end
    local own = nat and ownId(ex, nat)
    if own then ids[own] = true end
    -- (every place under any of its ids)
    local maps
    for one in pairs(ids) do
      local here = call(ex.locate, one)
      if type(here) == "table" then
        maps = maps or {}
        for mapId, kinds in pairs(here) do
          maps[mapId] = maps[mapId] or {}
          for kind in pairs(type(kinds) == "table" and kinds or {}) do maps[mapId][kind] = true end
        end
      end
    end
    if not maps then return nil end
    -- (TIME OF DAY SPAWNS: a roster each for the day and the night; off, the one)
    local settings = call(ex.settings)
    local tod = type(settings) == "table" and settings.timeOfDay
    local periods = (tod and tod ~= "off" and tod ~= false) and { "day", "night" } or { false }
    if type(ex.encounters) == "function" then return fromEncounters(ex, ids, maps, periods) end
    local out, byKey = {}, {}
    for mapId, kinds in pairs(maps) do
      for kind in pairs(type(kinds) == "table" and kinds or {}) do
        local method = METHOD[gen][kind]
        if method then
          local key = tostring(mapId) .. "|" .. method
          for _, period in ipairs(periods) do
            local chance, lo, hi = oneKind(ex, mapId, kind, period or nil, ids)
            if chance then
              local r = byKey[key]
              if not r then
                r = { mapId = mapId, method = method, lo = lo or 0, hi = hi or lo or 0, chance = 0, seenIn = {} }
                byKey[key] = r
                out[#out + 1] = r
              end
              if chance > 0 then
                r.chance = max(r.chance, chance)
                if lo then r.lo, r.hi = min(r.lo, lo), max(r.hi, hi or lo) end
                if period then r.seenIn[period] = true end
              end
            end
          end
        end
      end
    end
    return finish(out, periods)
  end

  -- (a chance as the tab shows it: whole percent, "<1%" under one)
  function Sa.chanceText(chance)
    if chance > 0 and chance < 1 then return "<1%" end
    return ("%d%%"):format(min(100, floor(chance + 0.5)))
  end

  return Sa
end
