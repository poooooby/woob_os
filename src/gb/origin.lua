-- Where a Pokémon WoobOS hands out counts as from, on the Game Boy games: R-Bay's lots, the Casino's prizes, the GTS. What
-- a cartridge save (.sav) keeps of it is little -- in Gen 1 the catch rate, on Crystal where and at what level it was
-- caught -- but a kind's least level tells too. Here each has an origin PKHeX knows:
--   * a kind that breeds: out of a Gold, Silver or Crystal Egg (in Gen 1 traded back, its catch rate's place an empty hand)
--   * a legendary one: caught where the games have it, at its level there (Kanto's in Gen 1)
--   * Mew and Celebi: an event's -- that trainer and, for Mew, those DVs
--   * Ditto and Unown: a wild one's
--
--   Or = origin(H, Gd)   H: src/gb/host.lua ; Gd: the game's facts (src/gb/data.lua)
--   Or.level(sp) -> the least level it can have (0: any) ; Or.canShine(sp) ; Or.fixed(sp) -> its DVs are the event's
--   Or.draw(sp) -> true for those ; Or.ivs(sp, seed, into) -> them as Gen 3's six IVs
--   Or.stamp(mon, sp, other) -> the same Pokémon with its origin written in (other: somebody else's, not the player's)

local floor = math.floor
local EGG_LEVEL = 5
-- Crystal's places, as it numbers them
local ROUTE34, RUINS, ROUTE29, WHIRL, TIN, EVENT = 15, 9, 2, 31, 23, 127
local HATCHED, DAY = 1, 2
-- by National Dex number: level (crystal: Crystal's own), place (Crystal's)
local ORIGIN = {
  [132] = { level = 10, place = ROUTE34 }, [201] = { level = 5, place = RUINS },
  [144] = { level = 50 }, [145] = { level = 50 }, [146] = { level = 50 }, [150] = { level = 70 },
  [151] = { level = 5, ot = "YOSHIRA", dvs = { 5, 10, 1, 12, 5 } },
  [243] = { level = 40, place = ROUTE29 }, [244] = { level = 40, place = ROUTE29 },
  [245] = { level = 40, place = TIN },
  [249] = { level = 40, crystal = 60, place = WHIRL }, [250] = { level = 40, crystal = 60, place = TIN },
  [251] = { level = 5, ot = "PCNYa", place = EVENT },
}
-- Gen 1's: a few kinds that hatch as another and grow up at a level of its own, or know a move from that level on
local GROWN = { [25] = 6, [26] = 6, [35] = 6, [36] = 6, [39] = 6, [40] = 6, [31] = 23, [34] = 23, [64] = 20, [65] = 20,
                [106] = 20, [107] = 20, [124] = 30, [125] = 30, [126] = 30 }
-- (the events' trainers had low IDs)
local OT_IDS = 250

return function(H, Gd)
  local Or = {}
  local gen = Gd.gen
  local function crystal() return gen == 2 and H.gameId() == "crystal" end
  local function originOf(sp) return ORIGIN[tonumber(Gd.dex(sp)) or 0] end
  local function levelOf(e) return crystal() and e.crystal or e.level end

  function Or.level(sp)
    local e = originOf(sp)
    return e and levelOf(e) or gen == 1 and GROWN[tonumber(Gd.dex(sp)) or 0] or EGG_LEVEL
  end
  function Or.fixed(sp)
    local e = originOf(sp)
    return e ~= nil and e.dvs ~= nil
  end
  function Or.canShine(sp) return not Or.fixed(sp) end
  function Or.draw(sp) return Or.fixed(sp) or nil end
  function Or.ivs(sp, _, into)
    local e = originOf(sp)
    if not (e and e.dvs) then return nil end
    into = into or {}
    into.hp, into.atk, into.def = e.dvs[1] * 2 + 1, e.dvs[2] * 2 + 1, e.dvs[3] * 2 + 1
    into.spe, into.spa, into.spd = e.dvs[4] * 2 + 1, e.dvs[5] * 2 + 1, e.dvs[5] * 2 + 1
    return into
  end

  function Or.stamp(mon, sp, other)
    if type(mon) ~= "table" then return mon end
    local e = originOf(sp)
    if (tonumber(mon.level) or 0) < Or.level(sp) then return mon end
    if gen == 1 then
      if not e or e.level < 50 and not e.dvs then mon.catchRate = 0 end
    elseif crystal() and (not e or e.place) or e and e.place == EVENT then
      mon.caughtTime = e and e.place == EVENT and 0 or DAY
      mon.caughtLevel = e and levelOf(e) or HATCHED
      mon.caughtLocation = e and e.place or ROUTE34
      local s = not other and not (e and e.ot) and H.session() or nil
      local player = type(s) == "table" and s.player or nil
      mon.caughtByGender = player and (player.gender == "female" or player.gender == "girl") and "girl" or "boy"
      -- (Gold and Silver keep the two bytes as they came)
      if not crystal() then mon.caughtData = mon.caughtLevel * 256 + mon.caughtLocation end
    elseif crystal() then
      -- (come over from Gen 1: nothing known)
      mon.caughtTime, mon.caughtLevel, mon.caughtLocation, mon.caughtByGender = 0, 0, 0, "boy"
    end
    if e and e.ot then
      local R = love and love.math and love.math.random or math.random
      mon.ot, mon.otName, mon.otId, mon.traded = e.ot, e.ot, R(1, OT_IDS), true
    end
    return mon
  end

  return Or
end
