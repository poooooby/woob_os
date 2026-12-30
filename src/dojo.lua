-- The Dojo (R//OCKET.EXE, off the Prize Vault; Hitmonchan the sensei): a party Pokémon's effort trained for R-Chips.
-- Gen 3 trains its EVs (255 a stat, 510 in all; the game's own `mon.evs`); the Game Boy games train Stat Exp
-- (0..65535 a stat, no total), shown and sold on the same scale as EVs: a stat's points are floor(sqrt(Stat Exp)) --
-- the part a stat gets from it at level 100 is the same as from that many EVs -- and n points more is the square of
-- the points after. Either way a pack is +10, +50 or as many as the stat still takes (to CAP; Gen 3: what the 510
-- still allows), at PER_EV R-Chips a point; RESET puts every stat back to 0. The stats are made again after (the HP
-- missing stays missing; a Pokémon at full HP stays full). Each in the Ledger as kind "dojo", its game "train" /
-- "reset", the Pokémon's name and the points (n). Eggs can't train.
--
--   Dj = makeDojo({ casino = Cs, gen = 3 | 1 | 2, bx = Bx (the party, a Pokémon's name / egg), pokemon = () -> the
--                   engine's Gen 3 pokemon module, refresh = function(mon) (the Game Boy games: its stats again) })
--   Dj.PER_EV ; Dj.RESET ; Dj.CAP ; Dj.TOTAL (nil: no total) ; Dj.PACKS { 10, 50, "max" }
--   Dj.STATS -> { { key (the save's), label (a word: "dex.stat.<id>"), id } ... } (six on Gen 3, five on the Game Boy)
--   Dj.party(s) -> the party's Pokémon ; Dj.points(mon, i) -> a stat's points ; Dj.total(mon)
--   Dj.room(mon, i) -> how many more the stat takes ; Dj.quote(mon, i, pack) -> n, cost (n 0: none)
--   Dj.train(s, mon, i, pack) -> true, n, cost | false, reason ("egg" "full" "capped" "chips" "gone")
--   Dj.resetCost(mon) -> cost | nil (nothing to reset) ; Dj.reset(s, mon) -> true, cost | false, reason ("egg"
--   "empty" "chips" "gone")

local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

local PER_EV, RESET, CAP = 50, 2500, 252
local STATS3 = {
  { key = "hp", id = "hp", label = "dex.stat.hp" }, { key = "atk", id = "atk", label = "dex.stat.atk" },
  { key = "def", id = "def", label = "dex.stat.def" }, { key = "spa", id = "spa", label = "dex.stat.spa" },
  { key = "spd", id = "spd", label = "dex.stat.spd" }, { key = "spe", id = "spe", label = "dex.stat.spe" },
}
-- (HeartGold / SoulSilver: a list on the record, HP, Attack, Defense, Speed, Special Attack, Special Defense)
local STATS4 = {
  { key = 1, id = "hp", label = "dex.stat.hp" }, { key = 2, id = "atk", label = "dex.stat.atk" },
  { key = 3, id = "def", label = "dex.stat.def" }, { key = 5, id = "spa", label = "dex.stat.spa" },
  { key = 6, id = "spd", label = "dex.stat.spd" }, { key = 4, id = "spe", label = "dex.stat.spe" },
}
local STATS_GB = {
  { key = "hp", id = "hp", label = "dex.stat.hp" }, { key = "attack", id = "atk", label = "dex.stat.atk" },
  { key = "defense", id = "def", label = "dex.stat.def" }, { key = "special", id = "spc", label = "dex.stat.spc" },
  { key = "speed", id = "spe", label = "dex.stat.spe" },
}
local EMPTY = {}

return function(deps)
  deps = deps or {}
  local Cs, Bx = deps.casino, deps.bx
  local gb = deps.gen == 1 or deps.gen == 2
  local Dj = { PER_EV = PER_EV, RESET = RESET, CAP = CAP, TOTAL = (not gb) and 510 or nil, PACKS = { 10, 50, "max" },
               STATS = gb and STATS_GB or deps.gen == 4 and STATS4 or STATS3 }
  local STATS = Dj.STATS

  function Dj.party(s)
    if not (s and Bx and Bx.party) then return EMPTY end
    local ok, p = pcall(Bx.party, s)
    return ok and type(p) == "table" and p or EMPTY
  end
  local function isEgg(mon)
    local ok, info = pcall(Bx.info, mon)
    return ok and info and info.egg == true
  end
  local function nameOf(mon)
    local ok, info = pcall(Bx.info, mon)
    return ok and info and info.name or "?"
  end

  -- a stat's points, its raw value from points
  local function raw(mon)
    if gb then
      if type(mon.statExp) ~= "table" then mon.statExp = { hp = 0, attack = 0, defense = 0, speed = 0, special = 0 } end
      return mon.statExp
    end
    if type(mon.evs) ~= "table" then mon.evs = deps.gen == 4 and { 0, 0, 0, 0, 0, 0 } or {} end
    return mon.evs
  end
  function Dj.points(mon, i)
    local stat = STATS[i]
    if not (mon and stat) then return 0 end
    local v = tonumber(raw(mon)[stat.key]) or 0
    if gb then return min(255, floor(sqrt(max(0, v)) + 1e-9)) end
    return max(0, min(255, floor(v)))
  end
  function Dj.total(mon)
    local t = 0
    for i = 1, #STATS do t = t + Dj.points(mon, i) end
    return t
  end
  local function set(mon, i, points)
    local stat = STATS[i]
    if gb then raw(mon)[stat.key] = min(65535, points * points)
    else raw(mon)[stat.key] = points end
  end

  function Dj.room(mon, i)
    if not mon or isEgg(mon) then return 0 end
    local r = max(0, CAP - Dj.points(mon, i))
    if Dj.TOTAL then r = min(r, max(0, Dj.TOTAL - Dj.total(mon))) end
    return r
  end
  function Dj.quote(mon, i, pack)
    local room = Dj.room(mon, i)
    local n = pack == "max" and room or min(room, tonumber(pack) or 0)
    return n, n * PER_EV
  end

  -- its stats made again: the HP missing stays missing
  local function remake(s, mon)
    local before = tonumber(mon.maxHp or (type(mon.stats) == "table" and mon.stats.hp)) or 0
    local hp = tonumber(mon.hp) or 0
    if gb then
      if deps.refresh then pcall(deps.refresh, mon) end
    else
      local P = deps.pokemon and deps.pokemon()
      if P and P.applyStats then pcall(P.applyStats, mon, s) end
    end
    local after = tonumber(mon.maxHp or (type(mon.stats) == "table" and mon.stats.hp)) or before
    if hp > 0 then mon.hp = max(1, min(after, hp + (after - before))) end
    if Bx and Bx.forget then pcall(Bx.forget, mon) end
  end
  local function inParty(s, mon)
    for _, m in ipairs(Dj.party(s)) do if m == mon then return true end end
    return false
  end

  function Dj.train(s, mon, i, pack)
    if not (s and mon and STATS[i]) or not inParty(s, mon) then return false, "gone" end
    if isEgg(mon) then return false, "egg" end
    local n, cost = Dj.quote(mon, i, pack)
    if n <= 0 then
      if Dj.TOTAL and Dj.total(mon) >= Dj.TOTAL then return false, "capped" end
      return false, "full"
    end
    if not Cs.take(s, cost) then return false, "chips" end
    set(mon, i, Dj.points(mon, i) + n)
    remake(s, mon)
    Cs.log("dojo", "train", -cost, { name = nameOf(mon), n = n })
    return true, n, cost
  end

  function Dj.resetCost(mon)
    if not mon or isEgg(mon) or Dj.total(mon) <= 0 then return nil end
    return RESET
  end
  function Dj.reset(s, mon)
    if not (s and mon) or not inParty(s, mon) then return false, "gone" end
    if isEgg(mon) then return false, "egg" end
    if Dj.total(mon) <= 0 then return false, "empty" end
    if not Cs.take(s, RESET) then return false, "chips" end
    -- (the Game Boy games: every Stat Exp to 0, a battle's leftovers under a point too)
    local r = raw(mon)
    for _, stat in ipairs(STATS) do r[stat.key] = 0 end
    remake(s, mon)
    Cs.log("dojo", "reset", -RESET, { name = nameOf(mon) })
    return true, RESET
  end

  return Dj
end
