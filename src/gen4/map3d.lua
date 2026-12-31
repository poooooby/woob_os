-- HeartGold / SoulSilver's 3D map, its places and where things are, for the shared window (src/map3d/scene.lua): the
-- interface of src/map3d/model.lua. The land itself is src/gen4/map3d_land.lua's.
--
--   M = map3d(host, Gd, { land, place(mapId) -> its name, log })
--
-- Johto and Kanto are one outdoor matrix of 47 x 17 blocks, 32 x 32 tiles each; a map unit is 16 tiles, a block two.
-- How far east the map goes follows the game's own (the save's mapUnlock: to New Bark Town's east, Indigo Plateau, all
-- of Kanto). A cave's or a tower's place is at its door on the land.

local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local MT, BLOCK, TILES, UNIT = 16, 2, 32, 256
local WIDE, TALL = 47, 17
local OUT = 60                       -- (any open map on the outdoor matrix)
-- (the columns a region shows; Kanto's window begins at Victory Road)
local REGIONS = {
  { id = "johto", key = "map.region.johto", c0 = 0, c1 = 29 },
  { id = "kanto", key = "map.region.kanto", c0 = 27, c1 = 46 },
}
local KANTO_FROM = 29                -- a place at this column or east of it is Kanto's
local SHOWN_TO = { [0] = 26, [1] = 29, [2] = 46 }   -- the last column drawn, by mapUnlock
local FLY_MOVE, FLY_BADGE = 19, 4
local PLATEAU, ROUTE26 = 58, 30
-- a town's map -> its Gym's badge: the bit in the save's badgeSet, its name (the card words it)
local GYMS = {
  [73] = { 0, "ZEPHYR" }, [74] = { 1, "HIVE" }, [76] = { 2, "PLAIN" }, [78] = { 3, "FOG" }, [75] = { 4, "STORM" },
  [77] = { 5, "MINERAL" }, [87] = { 6, "GLACIER" }, [89] = { 7, "RISING" }, [51] = { 8, "BOULDER" }, [52] = { 9, "CASCADE" },
  [54] = { 10, "THUNDER" }, [55] = { 11, "RAINBOW" }, [56] = { 12, "SOUL" }, [59] = { 13, "MARSH" }, [57] = { 14, "VOLCANO" },
  [50] = { 15, "EARTH" },
}
local CITY = { [50] = true, [51] = true, [52] = true, [54] = true, [55] = true, [56] = true, [59] = true, [67] = true,
               [73] = true, [75] = true, [76] = true, [77] = true, [78] = true, [89] = true }
-- (hidden on the game's own map too: the two rooms its table keeps for the Frontier's and the Safari's insides)
local WOODS, SEA = 208, 209          -- (the blocks of nothing but trees, and of nothing but open sea)
local UNNAMED = { [521] = true, [307] = true }
local TURN = 1.15                    -- (how far the view turns from the south: the game only ever looks north, and its
                                     -- houses and trees have no backs)
local WEATHER = { [1] = "rain" }

return function(H, Gd, deps)
  deps = deps or {}
  local engine = H.engine
  local M = {}
  local function game() return H.game() end
  local function warn(...) if deps.log then deps.log(...) end end

  -- ------- the cart's own tables, kept per cart
  local kept, keptOf = nil, nil
  local function tables()
    local cart = Gd.cart()
    if not cart then return nil end
    if keptOf == cart then return kept or nil end
    keptOf, kept = cart, false
    local ok, got = pcall(function()
      local World, Maps = engine("src.core.game4.World"), engine("src.core.game4.Maps")
      local Spawns = engine("src.core.game4.field.Spawns")
      local Terrain = engine("src.core.game4.field.Terrain")
      local names = engine("src.mods.gen4.MapNames") or {}
      -- (a world of our own: the live one's blocks change with a script)
      local w = World.new(cart)
      local t = { cart = cart, world = w, Maps = Maps, Spawns = Spawns, names = names, blocks = {}, bySection = {},
                  ground = {}, towns = {} }
      for cz = 0, TALL - 1 do
        for cx = 0, WIDE - 1 do
          local c = w:renderCell(OUT, cx * TILES, cz * TILES)
          if c then
            t.blocks[cz * WIDE + cx] = c
            local row = c.map ~= 0 and Maps.all[c.map]
            if row then
              local s = t.bySection[row.section]
              if not s then
                s = { section = row.section, map = c.map, maps = {}, cells = {}, kind = row.kind }
                t.bySection[row.section] = s
              end
              s.maps[c.map] = true
              s.cells[#s.cells + 1] = c
              -- (a town's own map over a gate's or a route's piece with its name)
              if row.kind == 1 and s.kind ~= 1 then s.kind, s.map = 1, c.map end
            end
          end
        end
      end
      -- (squares the matrix leaves empty between lands, never seen from the ground: the forest or bare rock beside them
      -- goes on over them. Land to the west, the east and the south of one: the sea is the south's and the edges')
      local out, woods = {}, nil
      -- (bare rock kept at the sea's own height, unseen from the ground, is a hole as well)
      -- (what the land between the places is made from, src/map3d/wilds.lua: the squares as the matrix has them)
      local kinds, rises, real = {}, {}, {}
      local wild = { cols = WIDE, rows = TALL, seed = 3, sea = nil, look = {} }
      for i = 0, WIDE * TALL - 1 do
        local c = t.blocks[i]
        if c and c.map ~= 0 then
          kinds[i], real[i] = "real", c
          -- (the grass and the beach are looked for on these first)
          if c.model == 59 or c.model == 146 then table.insert(wild.look, 1, c) else wild.look[#wild.look + 1] = c end
        elseif c and c.model == SEA then
          wild.water = wild.water or c
          wild.sea = min(wild.sea or c.altitude, c.altitude)
          -- (some of it stands high behind the cliffs west of Cianwood: no sea)
          if c.altitude <= 1 then kinds[i] = "clear" end
        elseif c and c.altitude > 1 then
          kinds[i], rises[i] = "wood", { c.altitude * 8 / UNIT, c.model == WOODS and 0 or 1 }
          if c.model == WOODS then wild.wood = wild.wood or c else wild.rock = wild.rock or c end
        end
      end
      function wild.square(cx, cz) return kinds[cz * WIDE + cx] end
      function wild.cell(cx, cz) return real[cz * WIDE + cx] end
      function wild.rise(cx, cz)
        local r = rises[cz * WIDE + cx]
        if r then return r[1], r[2] end
      end
      if wild.water and wild.wood and wild.rock then t.wild = wild end
      for i = 0, WIDE * TALL - 1 do
        local c = t.blocks[i]
        if c and c.map == 0 then
          if c.model == WOODS then woods = woods or c end
          if c.model ~= SEA and c.altitude <= 1 then t.blocks[i] = nil end
        end
      end
      for cz = 0, TALL - 1 do
        for cx = 0, WIDE - 1 do
          local i = cz * WIDE + cx
          if not t.blocks[i] then
            local west, east, south = false, false, false
            for x = 0, cx - 1 do west = west or t.blocks[cz * WIDE + x] ~= nil end
            for x = cx + 1, WIDE - 1 do east = east or t.blocks[cz * WIDE + x] ~= nil end
            for z = cz + 1, TALL - 1 do south = south or t.blocks[z * WIDE + cx] ~= nil end
            out[i] = not (west and east and south)
          end
        end
      end
      -- (a square of that sea with land all round it is no sea)
      local open, queue = {}, {}
      local function reach(cx, cz)
        local i = cz * WIDE + cx
        if cx < 0 or cz < 0 or cx >= WIDE or cz >= TALL or open[i] or not out[i] then return end
        open[i] = true
        queue[#queue + 1] = i
      end
      for cx = 0, WIDE - 1 do reach(cx, 0) reach(cx, TALL - 1) end
      for cz = 0, TALL - 1 do reach(0, cz) reach(WIDE - 1, cz) end
      while #queue > 0 do
        local i = table.remove(queue)
        local cx, cz = i % WIDE, floor(i / WIDE)
        reach(cx - 1, cz) reach(cx + 1, cz) reach(cx, cz - 1) reach(cx, cz + 1)
      end
      out = open
      local more, ring = true, 0
      while more do
        more, ring = false, ring + 1
        local add = {}
        for cz = 0, TALL - 1 do
          for cx = 0, WIDE - 1 do
            local i = cz * WIDE + cx
            if not t.blocks[i] and not out[i] then
              for _, j in ipairs({ i - WIDE, i - 1, i + 1, i + WIDE }) do
                local c = t.blocks[j]
                -- (woods before bare rock, where both are beside it)
                if c and c.map == 0 and c.altitude > 1 and (not add[i] or c.model == WOODS and add[i].model ~= WOODS) then
                  add[i] = { cx = cx, cz = cz, map = 0, area = c.area, model = c.model, altitude = c.altitude }
                end
              end
            end
          end
        end
        for i, c in pairs(add) do
          -- (bare rock for a square beside the land's own, woods past that)
          if ring > 1 and woods then c.model, c.area, c.altitude = woods.model, woods.area, woods.altitude end
          t.blocks[i], more = c, true
        end
      end
      function t.plates(c)
        local g = t.ground[c.model]
        if not g then
          g = Terrain.new(Terrain.plates(Gd.reader(cart:member("a/0/6/5", c.model))))
          t.ground[c.model] = g
        end
        return g
      end
      local r = Gd.reader(cart:table("gear.fly"))
      for i = 1, 27 do
        local at = (i - 1) * 14
        t.towns[i] = { name = r.u16(at), map = r.u16(at + 2), flag = tostring(0x9B0 + r.u8(at + 4)) }
      end
      t.places = {}
      r = Gd.reader(cart:table("gear.places"))
      for i = 1, 100 do
        local at = (i - 1) * 16
        t.places[i] = { map = r.u16(at), cx = r.u8(at + 2), cz = r.u8(at + 3) - 2, w = r.u8(at + 4) % 16, h = floor(r.u8(at + 4) / 16) }
      end
      return t
    end)
    if ok then kept = got else warn("the map's tables: %s", tostring(got)) end
    return kept or nil
  end

  function M.regions() return REGIONS end
  function M.toScale() return tables() ~= nil end
  -- the sections (the names of places) with a place on the map, in either region
  function M.sections()
    local t = tables()
    if not t then return nil end
    local out = {}
    for sec in pairs(t.bySection) do out[sec] = true end
    for _, e in ipairs(t.places) do
      local row = t.Maps.all[e.map]
      if row and row.section and not UNNAMED[e.map] then out[row.section] = true end
    end
    return out
  end
  function M.storm() return nil end
  function M.weatherData() return nil end

  -- ------- the ground's height, in map units (the top floor where there are two)
  local function heightTiles(x, z)
    local t = tables()
    local cx, cz = floor(x / TILES), floor(z / TILES)
    if not t or cx < 0 or cz < 0 or cx >= WIDE then return 0 end
    local c = t.blocks[cz * WIDE + cx]
    local made = t.wild and t.wild.made
    if made and (not c or c.map == 0) then return made.heightAt(x / MT, z / MT) end
    if not c then return 0 end
    local ok, g = pcall(t.plates, c)
    local h
    if ok then ok, h = pcall(g.height, g, x * 16 - cx * 512 - 256, z * 16 - cz * 512 - 256, 4096) end
    return ((ok and h or 0) + c.altitude * 8) / UNIT
  end
  function M.heightAt(_, x, z) return max(0, heightTiles(x * MT, z * MT)) end

  -- ------- the places
  local function regionOf(cx) return cx >= KANTO_FROM and "kanto" or "johto" end
  -- the doors of the land: each outdoor map's warps -> { [the section they lead to] = { x, z } }
  local function doorsOf(t)
    if t.doors then return t.doors end
    local out, inside = {}, {}
    for _, s in pairs(t.bySection) do
      for id in pairs(s.maps) do
        local ok, warps = pcall(t.world.warps, t.world, id)
        for _, w in ipairs(ok and warps or {}) do
          local to = t.Maps.all[w.map]
          if to and to.matrix ~= 0 and to.section then
            inside[#inside + 1] = { from = s, to = w.map, x = w.x, z = w.z }
            if to.section ~= s.section and not out[to.section] then out[to.section] = { x = w.x, z = w.z } end
          end
        end
      end
    end
    t.doors, t.inside = out, inside
    return out
  end

  local function placesOf(d)
    local t = tables()
    local doors = doorsOf(t)
    local list, bySection = {}, {}
    for _, s in pairs(t.bySection) do
      local first = s.cells[1]
      if regionOf(first.cx) == d.id then
        local town = s.kind == 1 or s.map == PLATEAU
        local p = { id = "s" .. s.section, sym = s.map, name = deps.place and deps.place(s.map) or tostring(s.map),
                    kind = town and "town" or "route", maps = s.maps, cells = {}, section = s.section }
        if s.map == 88 or s.map == 113 then p.kind = "landmark" end
        local sx, sz = 0, 0
        p.x0, p.z0, p.x1, p.z1 = math.huge, math.huge, -math.huge, -math.huge
        for _, c in ipairs(s.cells) do
          local x, z = c.cx * BLOCK, c.cz * BLOCK
          p.cells[#p.cells + 1] = { x, z, BLOCK, BLOCK }
          sx, sz = sx + x + BLOCK / 2, sz + z + BLOCK / 2
          p.x0, p.z0, p.x1, p.z1 = min(p.x0, x), min(p.z0, z), max(p.x1, x + BLOCK), max(p.z1, z + BLOCK)
        end
        p.x, p.z = sx / #s.cells, sz / #s.cells
        -- (a bent route's middle can be off it: the nearest of its own blocks)
        if p.kind == "route" then
          local best, bx, bz = math.huge, p.x, p.z
          for _, c in ipairs(p.cells) do
            local x, z = c[1] + BLOCK / 2, c[2] + BLOCK / 2
            local far = (x - p.x) ^ 2 + (z - p.z) ^ 2
            if far < best then best, bx, bz = far, x, z end
          end
          p.x, p.z = bx, bz
        end
        p.tier = town and (CITY[s.map] and 3 or 1) or nil
        p.column = floor(p.x / BLOCK)
        list[#list + 1] = p
        bySection[s.section] = p
      end
    end
    -- (a town's Pokemon Center, Mart and Gym: by the buildings its doors lead to)
    for _, w in ipairs(t.inside) do
      local p = bySection[w.from.section]
      local name = t.names[w.to]
      if p and name then
        if name:find("POKECENTER_1F$") then p.center = true end
        if name:find("POKEMART$") or name:find("DEPARTMENT_STORE_1F$") then p.mart = true end
      end
    end
    for _, p in ipairs(list) do
      local g = p.kind == "town" and GYMS[p.sym]
      if g then p.hasGym, p.badge, p.badgeName = true, g[1], Gd.title(g[2]) end
    end
    -- (caves, towers, forests: the game's own list of named squares, each at its door on the land)
    for _, e in ipairs(t.places) do
      local row = t.Maps.all[e.map]
      if row and row.section and not bySection[row.section] and not UNNAMED[e.map] and regionOf(e.cx) == d.id then
        local door = doors[row.section]
        local x, z = (e.cx + e.w / 2) * BLOCK, (e.cz + e.h / 2) * BLOCK
        if door then
          local dx, dz = (door.x + 0.5) / MT, (door.z + 0.5) / MT
          -- (the door on or beside its square: a cave with a mouth far off keeps its square)
          if abs(dx - x) < BLOCK * (e.w / 2 + 1) and abs(dz - z) < BLOCK * (e.h / 2 + 1) then x, z = dx, dz end
        end
        local R = 0.3
        local p = { id = "s" .. row.section, sym = e.map, name = deps.place and deps.place(e.map) or tostring(e.map),
                    kind = "landmark", maps = { [e.map] = true }, cells = { { x - R, z - R, R * 2, R * 2 } }, section = row.section,
                    x = x, z = z, x0 = x - R, z0 = z - R, x1 = x + R, z1 = z + R, column = e.cx }
        for _, q in ipairs(list) do
          if q.kind == "town" and not p.within then
            for _, c in ipairs(q.cells) do
              if x >= c[1] and x < c[1] + c[3] and z >= c[2] and z < c[2] + c[4] then p.within = q end
            end
          end
        end
        list[#list + 1] = p
        bySection[row.section] = p
      end
    end
    for _, p in ipairs(list) do p.y = M.heightAt(nil, p.x, p.z) end
    table.sort(list, function(a, b)
      if a.kind ~= b.kind then return a.kind == "town" or (a.kind == "landmark" and b.kind == "route") end
      if a.z ~= b.z then return a.z < b.z end
      if a.x ~= b.x then return a.x < b.x end
      return a.section < b.section
    end)
    return list
  end

  -- ------- building a region
  local built, jobs, failed, share = {}, {}, {}, {}
  local slice = { start = 0, budget = 0.004 }
  local function clock() return love and love.timer and love.timer.getTime() or os.clock() end
  local function breathe()
    if coroutine.running() and not slice.sync and clock() - slice.start > slice.budget then coroutine.yield() end
  end
  local function descOf(id) for _, d in ipairs(REGIONS) do if d.id == id then return d end end end

  -- (the land as coarse squares: only where it can't be drawn in 3D)
  local STEP = 0.5
  local function coarse(d, t)
    local cols, rows = (d.c1 - d.c0 + 1) * BLOCK / STEP, TALL * BLOCK / STEP
    local out = { cols = cols, rows = rows, h = {}, r = {}, g = {}, b = {} }
    for j = 0, rows - 1 do
      for i = 0, cols - 1 do
        local x, z = d.c0 * BLOCK + (i + 0.5) * STEP, (j + 0.5) * STEP
        local c = t.blocks[floor(z / BLOCK) * WIDE + floor(x / BLOCK)]
        local h = c and c.map ~= 0 and max(0.02, M.heightAt(nil, x, z)) or 0
        local k = j * cols + i + 1
        local up = min(1, h * 0.8)
        out.h[k], out.r[k], out.g[k], out.b[k] = h, 0.36 + up * 0.3, 0.62 + up * 0.1, 0.34 + up * 0.2
      end
      share[d.id] = 0.2 + 0.8 * (j + 1) / rows
      breathe()
    end
    return out
  end
  local function make(id)
    local d, t = descOf(id), tables()
    if not (d and t) then return nil end
    local places = placesOf(d)
    share[id] = 0.2
    breathe()
    local cells = {}
    local between = deps.land and deps.land.wilds and t.wild
    -- (how high a block's side is: its lowest point along it, so a wall under it never stands over the ground)
    local function side(cx, cz, k, back)
      local c = cx >= 0 and cz >= 0 and cx < WIDE and cz < TALL and t.blocks[cz * WIDE + cx]
      if not c then return nil end
      local low
      for i = 0, 7 do
        local a = i * 4 + 2
        local x = (k == 1 or k == 3) and a or (k == 2) == (not back) and 31.4 or 0.4
        local z = (k == 2 or k == 4) and a or (k == 3) == (not back) and 31.4 or 0.4
        local h = heightTiles(cx * TILES + x, cz * TILES + z)
        low = low and min(low, h) or h
      end
      return low
    end
    local NEXT = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
    for cz = 0, TALL - 1 do
      for cx = d.c0, d.c1 do
        local c = t.blocks[cz * WIDE + cx]
        if c and between and c.map == 0 then c = nil end
        local edge, beside = {}, {}
        if c then
          for k = 1, 4 do
            edge[k] = side(cx, cz, k)
            local nx, nz = cx + NEXT[k][1], cz + NEXT[k][2]
            local by = nx >= 0 and nz >= 0 and nx < WIDE and nz < TALL
            -- (the land between comes up to it by itself)
            if between and by and not between.cell(nx, nz) then beside[k] = edge[k]
            else beside[k] = side(nx, nz, k, true) end
          end
          breathe()
        end
        if c then cells[#cells + 1] = { cx = c.cx, cz = c.cz, map = c.map, area = c.area, model = c.model, altitude = c.altitude,
                                         edge = edge, beside = beside } end
      end
    end
    local region = { id = id, key = d.key, family = H.family, terrain = coarse(d, t), places = places, x0 = d.c0 * BLOCK, z0 = 0,
                     w = (d.c1 - d.c0 + 1) * BLOCK, h = TALL * BLOCK, step = STEP, fromPicture = true, unit = MT,
                     world = { native = true }, turn = TURN, native = deps.land and deps.land.region(cells, between and setmetatable({ c0 = d.c0, c1 = d.c1, all = between }, { __index = between })) or nil }
    return region
  end
  local function resume(id)
    local ok, err = coroutine.resume(jobs[id])
    if not ok then
      warn("the map's build failed: %s", tostring(err))
      failed[id] = tostring(err)
    end
    if coroutine.status(jobs[id]) == "dead" then jobs[id] = nil end
  end
  function M.prepare(id)
    if built[id] or jobs[id] or failed[id] then return end
    jobs[id] = coroutine.create(function()
      built[id] = make(id)
      if not built[id] then failed[id] = "none" end
    end)
  end
  function M.region(id)
    if built[id] or failed[id] then return built[id] end
    M.prepare(id)
    slice.sync = true
    while jobs[id] do resume(id) end
    slice.sync = false
    return built[id]
  end
  function M.step(budget, id)
    slice.start, slice.budget = clock(), budget or 0.004
    if id then
      if jobs[id] then resume(id) end
      return jobs[id] ~= nil
    end
    for k in pairs(jobs) do resume(k) return next(jobs) ~= nil end
    return false
  end
  function M.building(id) return jobs[id] ~= nil end
  function M.ready(id) return built[id] ~= nil end
  function M.failed(id) return failed[id] end
  function M.progress(id)
    if built[id] or failed[id] then return 1, false end
    return share[id] or 0, false
  end
  function M.forget(id)
    if built[id] and built[id].native then built[id].native.release() end
    built[id], failed[id] = nil, nil
  end

  -- ------- what the save says
  local function flagOn(s, id) return type(s) == "table" and type(s.flags) == "table" and s.flags[id] == true end
  local function columnOf(s)
    local row = s and tables() and tables().Maps.all[s.map]
    return row and row.matrix == 0 and floor((tonumber(s.x) or 0) / TILES) or 0
  end
  -- (where Fly goes from here: Johto and Kanto apart, Indigo Plateau and Route 26 from both, all from there)
  local function side(cx, cz)
    if cx <= 21 or (cx == 25 and cz == 8) then return "johto" end
    if cx == 28 and (cz == 6 or (cz > 8 and cz < 13)) then return "indigo" end
    return "kanto"
  end
  local function here(s)
    local Gear = engine("src.core.game4.Gear")
    local ok, x, z = pcall(Gear and Gear.location or error, s)
    if ok then return x, z end
  end
  function M.live(region, s)
    local t = tables()
    if not (region and t) then return end
    local level = max(0, min(2, tonumber(s and s.mapUnlock) or 0))
    if region.native then region.native.limit(max(SHOWN_TO[level], region.id == "kanto" and WIDE or 0, columnOf(s))) end
    local hx, hz = here(s)
    local mine = hx and side(hx, hz) or "johto"
    for _, p in ipairs(region.places) do
      -- (Kanto a secret until it's opened, all but Mt. Silver, as on the game's map)
      p.shown = not (level == 0 and p.column >= 22 and not p.maps[90])
      p.visited, p.spawn = false, nil
      if p.kind == "town" then
        for _, town in ipairs(t.towns) do
          if p.maps[town.name] and flagOn(s, town.flag) then
            p.visited = true
            local reach = town.map == PLATEAU or town.map == ROUTE26 or mine == "indigo"
              or side(floor(p.x / BLOCK), floor(p.z / BLOCK)) == mine
            if reach then p.spawn = town.map end
          end
        end
        p.badgeOwned = p.badge ~= nil and type(s and s.badgeSet) == "table" and s.badgeSet[tostring(p.badge)] == true
      end
      p.canFly = p.spawn ~= nil
    end
  end
  function M.available(s, id)
    if id == "johto" then return true end
    return (tonumber(s and s.mapUnlock) or 0) > 1 or M.regionHere(s) == "kanto"
  end
  -- (the player's own square; inside, the door they came in by, else the building's place on the game's map)
  function M.player(s)
    local t = tables()
    if not (t and type(s) == "table") then return nil end
    local row = t.Maps.all[s.map]
    if not row then return nil end
    local x, z
    if row.matrix == 0 then
      x, z = tonumber(s.x), tonumber(s.z)
    else
      local cx, cz = here(s)
      local e = s.ropeExit
      if type(e) == "table" and tonumber(e.x) and tonumber(e.z)
          and (row.worldX == 0 and row.worldY == 0 or abs(floor(e.x / TILES) - cx) <= 1 and abs(floor(e.z / TILES) - cz) <= 1) then
        x, z = e.x, e.z
      elseif cx then
        x, z = (cx + 0.5) * TILES, (cz + 0.5) * TILES
      end
    end
    if not (x and z) or not t.blocks[floor(z / TILES) * WIDE + floor(x / TILES)] then return nil end
    return regionOf(floor(x / TILES)), (x + 0.5) / MT, (z + 0.5) / MT
  end
  function M.regionHere(s) return (M.player(s)) or "johto" end

  -- the everyday weather: the maps' own, as the field has it now
  function M.weather(region, s)
    local out, t = {}, tables()
    local g = game()
    local w = g and g.world
    if not (region and t and w and w.weather) then return out end
    for _, p in ipairs(region.places) do
      if p.shown and p.kind ~= "town" then
        for id in pairs(p.maps) do
          local row = t.Maps.all[id]
          local ok, n = pcall(w.weather, w, id)
          local kind = row and row.matrix == 0 and ok and WEATHER[n]
          if kind then
            local a = { key = p.id .. kind, kind = kind, place = p, x = (p.x0 + p.x1) / 2, z = (p.z0 + p.z1) / 2,
                        rx = (p.x1 - p.x0) / 2, rz = (p.z1 - p.z0) / 2 }
            if not p.over then
              p.under = M.heightAt(region, a.x, a.z)
              p.over = p.under
              for i = -1, 1 do for j = -1, 1 do
                p.over = max(p.over, M.heightAt(region, a.x + i * a.rx * 0.7, a.z + j * a.rz * 0.7))
              end end
            end
            a.y0, a.y = p.under, p.over
            out[#out + 1] = a
            break
          end
        end
      end
    end
    return out
  end

  -- ------- Fly
  local function moveOf()
    local MM = engine("src.core.game4.field.MenuMoves")
    if not (MM and MM.of) then return nil end
    local ok, found = pcall(MM.of, { moves = { FLY_MOVE } })
    return MM, ok and found and found[1] or nil
  end
  -- -> the party's Pokemon that can, its place | nil, why ("mon" | "badge" | "indoors" | "none")
  function M.flyCheck(s)
    local g = game()
    if not (g and type(s) == "table") then return nil, "none" end
    local mon, slot
    for i, m in ipairs(s.party or {}) do
      if not mon and not Gd.isEgg(m) then
        for _, mv in ipairs(m.moves or {}) do if tonumber(mv) == FLY_MOVE then mon, slot = m, i end end
      end
    end
    if not mon then return nil, "mon" end
    if not (type(s.badgeSet) == "table" and s.badgeSet[tostring(FLY_BADGE)]) then return nil, "badge" end
    local MM, field = moveOf()
    if not field then return nil, "none" end
    local ok, no = pcall(MM.refusal, g, field)
    if not ok then return nil, "none" end
    if no then return nil, "indoors" end
    return mon, slot
  end
  function M.pickArgs(_, place) return place and place.spawn or nil end
  function M.canFlyTo(place)
    local t = tables()
    return place ~= nil and place.spawn ~= nil and t ~= nil and t.Spawns.town(place.spawn) ~= nil
  end
  -- (from the app: the START menu WoobPad came from closed, then the game's own flight)
  function M.flyTo(place)
    local g = game()
    local mon, slot = M.flyCheck(g and g.player)
    local Fly = engine("src.core.game4.field.Fly")
    if not (mon and Fly and M.canFlyTo(place)) then return false end
    g.menu, g.fieldPanel = nil, nil
    local ok, err = pcall(Fly.start, g, slot, place.spawn)
    if not ok then warn("Fly: %s", tostring(err)) end
    return ok
  end

  return M
end
