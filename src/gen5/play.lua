-- Black and White's side of the play-tied apps: src/gen4/play.lua's (its header) over this game's zones. A map is its
-- zone's number as text ("317") everywhere here; the engine's events name it "ZONE_317".
--
--   Pl = play(under)(host, Gd, deps)

return function(under)
  return function(H, Gd, deps)
    deps = deps or {}
    local engine, call = H.engine, Gd.call
    local max, min = math.max, math.min
    local Pl = under(H, Gd, deps)
    -- (Routes 1 to 16 and 18 in the order they're reached: zone numbers)
    local ROUTES = { 317, 319, 321, 326, 368, 365, 329, 331, 337, 345, 348, 355, 378, 383, 387, 374, 370 }

    local routes, species
    function Pl.routes()
      if routes then return routes, species end
      local g, R = H.game(), Gd.rules()
      if not (g and g.field and R) then return nil end
      local list, everywhere = {}, {}
      for _, id in ipairs(ROUTES) do
        local z = call(g.field.zone, g.field, g.field:mapName(id))
        if z and z.encounter and (call(R.rate, R, z.encounter, 1, 1) or 0) > 0 then
          local here, lo, hi = {}, 100, 1
          for season = 1, 4 do
            for _, sl in ipairs(call(R.wildSlots, R, z.encounter, 1, season) or {}) do
              if Gd.def(sl.species) then
                here[sl.species], everywhere[sl.species] = true, true
                lo, hi = min(lo, sl.minLevel), max(hi, sl.maxLevel)
              end
            end
          end
          if next(here) then list[#list + 1] = { key = tostring(id), mapId = tostring(id), here = here, min = lo, max = max(lo, hi) } end
        end
      end
      local all = {}
      for sp in pairs(everywhere) do all[#all + 1] = sp end
      table.sort(all)
      if #list > 0 then routes, species = list, all end
      return list, all
    end

    local names = {}
    function Pl.place(mapId)
      local got = names[mapId]
      if got then return got end
      local g, n = H.game(), tonumber(mapId)
      local z = n and g and g.field and call(g.field.zone, g.field, g.field:mapName(n))
      local name = z and z.place and Gd.placeName(z.place)
      if not name or name == "" then return "?" end
      got = deps.placeWord and deps.placeWord(name) or name
      -- (the player's own house has their name in it)
      if z.place ~= 3 then names[mapId] = got end
      return got
    end
    local at, atId
    function Pl.mapNow(s)
      local g = H.game()
      if not (s and s.map and g and g.field) then return nil end
      if at ~= s.map then
        local z = call(g.field.zone, g.field, s.map)
        at, atId = s.map, z and tostring(z.id) or nil
      end
      return atId
    end
    function Pl.mapKey(id) return id and tostring(id):match("^ZONE_(%d+)$") or tonumber(id) and tostring(tonumber(id)) or nil end
    function Pl.outbreak(s)
      local O = engine("src.core.game5.field.Outbreak")
      local row = s and call(O and O.current, Gd.cart(), s)
      return row and Gd.def(row.species) and { map = tostring(row.zone), species = row.species } or nil
    end

    -- ------- the events: battlers are the game's own records
    local LEADERS = { [10] = true, [11] = true, [12] = true, [19] = true, [20] = true, [21] = true, [22] = true, [23] = true,
                      [54] = true, [55] = true, [56] = true }
    -- (API 3 hands them over as records of its own, the game's in `native`)
    local function own(mon)
      if type(mon) ~= "table" then return nil end
      if type(mon.native) == "table" then return mon.native end
      return type(mon.mon) == "table" and type(mon.mon.native) == "table" and mon.mon.native or mon
    end
    local function spOf(mon)
      mon = own(mon)
      return mon and Gd.def(tonumber(mon.speciesId) or tonumber(mon.id)) or nil
    end
    local function sideOf(b, mon)
      if type(mon) == "table" and (mon.side == "player" or mon.side == "enemy") then return mon.side end
      mon = own(mon)
      if type(b) ~= "table" or mon == nil then return nil end
      if mon == b.hero then return "player" elseif mon == b.foe then return "enemy" end
      for _, m in ipairs(b.allies or {}) do if m == mon then return "player" end end
      for _, m in ipairs(b.enemies or {}) do if m == mon then return "enemy" end end
      return nil
    end
    local leader, tr = false, Pl.translate
    tr["battle.started"] = function(ev)
      local b = type(ev.battle) == "table" and ev.battle or {}
      leader = ev.kind == "trainer" and LEADERS[ev.trainerClass] == true
      local foe = {}
      for _, m in ipairs(ev.kind == "trainer" and b.foes or {}) do if spOf(m) then foe[#foe + 1] = { species = spOf(m) } end end
      return { kind = ev.kind, speciesId = ev.speciesId, level = ev.level,
               battle = { wild = ev.kind == "wild", player = { species = spOf(b.hero) },
                          enemy = { species = ev.speciesId, level = ev.level, mon = b.foe }, foeParty = foe } }
    end
    tr["battle.ended"] = function(ev)
      local b = type(ev.battle) == "table" and ev.battle or {}
      local nm, cls
      if b.trainer and b.opponent then nm, cls = call(b.owner, b, b.opponent) end
      nm = type(nm) == "string" and nm ~= "" and Gd.title(nm) or nil
      cls = type(cls) == "string" and cls ~= "" and Gd.title((cls:gsub("{%x+:%d+}", ""))) or nil
      return { result = ev.result, battle = { wild = not b.trainer, trainerName = nm or cls, trainerClassName = nm and cls or nil,
                                              trainerClass = leader and 1 or 0, player = { species = spOf(b.hero) },
                                              turn = tonumber(ev.turn) or 0 } }
    end
    tr["battle.damage_dealt"] = function(ev)
      local tside = sideOf(ev.battle, ev.target) or "enemy"
      return { targetId = tside == "enemy" and 2 or 1, typeMult = ev.typeMult, crit = ev.crit,
               user = { side = sideOf(ev.battle, ev.user), species = spOf(ev.user) },
               move = { num = tonumber(type(ev.move) == "table" and (ev.move.num or ev.move.id) or ev.move) },
               battle = { turn = tonumber(type(ev.battle) == "table" and ev.battle.turn) or 0 } }
    end
    return Pl
  end
end
