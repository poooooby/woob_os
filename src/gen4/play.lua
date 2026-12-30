-- HeartGold / SoulSilver's side of the play-tied apps, as src/gb/play.lua is the Game Boy games': the daily swarm's
-- routes (the cart's grass tables), a place's name, where the player is, and the game's events in the shape the journal
-- (src/journal.lua) reads. A map is its number as text ("41") everywhere here.
--
--   Pl = play(host, Gd, deps)   deps.placeWord ; Pl.routes() ; Pl.place(mapId) ; Pl.mapNow(s) ; Pl.attach(mod, journal)
--   Pl.tick(s) (once a second: a new Badge) ; Pl.outbreak(s) -> { map, species } | nil (the game's own, once it runs them)

local max, min = math.max, math.min

return function(H, Gd, deps)
  deps = deps or {}
  local engine, call = H.engine, Gd.call
  local Pl = {}
  -- (map numbers of the routes in the order they're reached, Johto's before Kanto's: src/mods/gen4/MapNames.lua)
  local ROUTES = {}
  for n = 33, 48 do ROUTES[#ROUTES + 1] = n end      -- Routes 29 to 46 (there's no 40 or 41 on land)
  for n = 30, 32 do ROUTES[#ROUTES + 1] = n end      -- 26 to 28
  for n = 9, 29 do ROUTES[#ROUTES + 1] = n end       -- 1 to 25

  local routes, species
  function Pl.routes()
    if routes then return routes, species end
    local Maps, W, cart = engine("src.core.game4.Maps"), engine("src.core.game4.battle.Wild"), Gd.cart()
    if not (Maps and W and cart) then return nil end
    local list, everywhere = {}, {}
    for _, n in ipairs(ROUTES) do
      local row = Maps.all[n]
      local t = row and row.land and call(W.table, cart, row.land)
      if t and t.u8(0) > 0 then
        local here, lo, hi = {}, 100, 1
        -- (twelve slots: their levels at 8, their species for morning, day and night from 20)
        for i = 0, 11 do
          local lv = t.u8(8 + i)
          if lv > 0 then lo, hi = min(lo, lv), max(hi, lv) end
          for part = 0, 2 do
            local sp = Gd.def(t.u16(20 + part * 24 + i * 2))
            if sp then here[sp], everywhere[sp] = true, true end
          end
        end
        if next(here) then list[#list + 1] = { key = tostring(n), mapId = tostring(n), here = here, min = lo, max = max(lo, hi) } end
      end
    end
    local sp = {}
    for s in pairs(everywhere) do sp[#sp + 1] = s end
    table.sort(sp)
    if #list > 0 then routes, species = list, sp end
    return list, sp
  end

  local names = {}
  function Pl.place(mapId)
    local got = names[mapId]
    if got then return got end
    local Maps, n = engine("src.core.game4.Maps"), tonumber(mapId)
    local row = Maps and n and Maps.all[n]
    local name = row and row.section and Gd.text(279, row.section)
    if not name or name == "" then return "?" end
    got = deps.placeWord and deps.placeWord(Gd.placeCase(name)) or name
    names[mapId] = got
    return got
  end
  function Pl.mapNow(s) return s and s.map and tostring(s.map) or nil end
  -- (an encounter's map: the engine names it, "ROUTE_33", where our routes go by number)
  local numbers
  function Pl.mapKey(id)
    if tonumber(id) then return tostring(tonumber(id)) end
    if not numbers then
      local Names = engine("src.mods.gen4.MapNames")
      if not Names then return Pl.mapNow(H.session()) end
      numbers = {}
      for n, name in pairs(Names) do numbers[name] = tostring(n) end
    end
    return numbers[id]
  end
  function Pl.outbreak(s)
    local Sw = engine("src.core.game4.field.Swarm")
    if not (Sw and s and call(Sw.active, s) == true) then return nil end
    local ok, map, _, sp = pcall(Sw.today, Gd.cart(), s)
    return ok and Gd.def(sp) and { map = tostring(map), species = sp } or nil
  end

  -- ------- the events
  -- (API 3's records: a battler has its side, a Pokemon the game's own fields in `native`)
  local function sideOf(b, mon)
    if type(mon) == "table" and (mon.side == "player" or mon.side == "enemy") then return mon.side end
    local side = type(b) == "table" and b.position and call(b.position, b, mon)
    return side == 1 and "player" or side and "enemy" or nil
  end
  local leader = false
  local function names2(b)
    local t = type(b) == "table" and b.trainer
    if type(t) ~= "table" then return nil end
    local nm = type(t.name) == "string" and t.name ~= "" and Gd.title(t.name) or nil
    local cls = type(t.title) == "string" and t.title ~= "" and Gd.title(t.title) or nil
    return nm or cls, nm and cls or nil
  end
  local function spOf(mon)
    if type(mon) ~= "table" then return nil end
    local own = type(mon.native) == "table" and mon.native or type(mon.mon) == "table" and mon.mon.native
    return type(own) == "table" and Gd.def(own.species) or Gd.speciesNumber(mon.species)
  end
  local translate = {}
  translate["battle.started"] = function(ev)
    local b = type(ev.battle) == "table" and ev.battle or {}
    local wild = ev.kind == "wild"
    local Tr = engine("src.core.game4.battle.Trainer")
    -- (Gym Leaders by their class: the ones with the Leaders' own victory music and none of the League's)
    local LEAGUE = { [86] = true, [87] = true, [88] = true, [89] = true, [109] = true, [112] = true }
    leader = not wild and call(Tr and Tr.league, ev.trainerClass) == true and not LEAGUE[ev.trainerClass]
    local foe = {}
    for _, m in ipairs(type(b.trainer) == "table" and type(b.trainer.party) == "table" and b.trainer.party or {}) do
      if spOf(m) then foe[#foe + 1] = { species = m.species } end
    end
    return { kind = ev.kind, speciesId = ev.speciesId, level = ev.level,
             battle = { wild = wild, player = { species = spOf(b.ally) },
                        enemy = { species = ev.speciesId, level = ev.level, mon = b.foe }, foeParty = foe } }
  end
  translate["battle.ended"] = function(ev)
    local b = type(ev.battle) == "table" and ev.battle or {}
    local nm, cls = names2(b)
    return { result = ev.result, battle = { wild = b.trainer == nil, trainerName = nm, trainerClassName = cls,
                                            trainerClass = leader and 1 or 0, player = { species = spOf(b.ally) },
                                            turn = tonumber(b.turns) or 0 } }
  end
  translate["battle.damage_dealt"] = function(ev)
    local tside = sideOf(ev.battle, ev.target) or "enemy"
    return { targetId = tside == "enemy" and 2 or 1, typeMult = ev.typeMult, crit = ev.crit,
             user = { side = sideOf(ev.battle, ev.user), species = spOf(ev.user) },
             move = { num = tonumber(type(ev.move) == "table" and (ev.move.num or ev.move.id) or ev.move) },
             battle = { turn = tonumber(type(ev.battle) == "table" and ev.battle.turns) or 0 } }
  end
  translate["battle.battler_switched"] = function(ev)
    return { sideName = ev.sideName, speciesId = ev.speciesId, battler = { species = ev.speciesId } }
  end
  translate["battle.fainted"] = function(ev)
    return { sideName = ev.sideName, battlerId = ev.sideName == "enemy" and 2 or 1,
             battler = { species = ev.speciesId, side = ev.sideName }, battle = { turn = tonumber(ev.turn) or 0 } }
  end
  translate["pokemon.caught"] = function(ev)
    return { speciesId = Gd.def(ev.speciesId) or spOf(ev.mon), mon = ev.mon, isNew = ev.isNew, ballId = nil }
  end
  translate["egg.hatched"] = function(ev) return { mon = ev.mon, species = Gd.speciesNumber(ev.species) } end
  translate["pokemon.evolved"] = function(ev)
    return { fromSpeciesId = Gd.speciesNumber(ev.fromSpecies), toSpeciesId = Gd.speciesNumber(ev.toSpecies), mon = ev.mon }
  end
  translate["pokemon.level_up"] = function(ev) return ev end
  translate["map.entered"] = function() return { mapId = Pl.mapNow(H.session()) } end
  translate["world.stepped"] = function() return true end
  Pl.translate = translate

  local Jr
  function Pl.attach(mod, journal)
    Jr = journal
    for name, f in pairs(translate) do
      mod.events:on(name, function(ev)
        if not Jr then return end
        local ok, out = pcall(f, type(ev) == "table" and ev or {})
        if ok and out then
          if out == true then out = nil end
          pcall(Jr.on, name, out)
        end
      end)
    end
  end

  local last, lastFor
  function Pl.tick(s)
    if not (s and Jr) then return end
    local n = Gd.badges(s)
    if lastFor == s and last and n > last then
      pcall(Jr.on, "flag.changed", { name = ("FLAG_BADGE%02d_GET"):format(min(n, 8)), value = true })
    end
    last, lastFor = n, s
  end
  function Pl.resetBadges() last, lastFor = nil, nil end
  return Pl
end
