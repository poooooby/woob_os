-- Black / White's 3D map, its places and where things are, for the shared window (src/map3d/scene.lua): the interface
-- of src/map3d/model.lua. The land itself is src/gen5/map3d_land.lua's.
--
--   M = map3d(host, Gd, { land, log })
--
-- Unova is one outdoor matrix of 29 x 27 blocks, 32 x 32 tiles each; a map unit is 16 tiles, a block two. Castelia City,
-- the great bridges, Black City (White Forest) and the League have matrices of their own, and the big one leaves a gap
-- for each: they are fitted in (INSETS). The places are the Town Map's 61. A cave's or a tower's is at its door on the
-- land. The land's look follows the season.

local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local MT, BLOCK, TILES, UNIT = 16, 2, 32, 256
local WIDE, TALL = 29, 27
local OUT = "town"                   -- (any map on the outdoor matrix: Nuvema Town's name in the engine)
local TREES, SEA, WOODS = 104, 106, 204     -- (the blocks of nothing but trees, of nothing but open sea, and the round-topped trees')
local TURN = 1.15                    -- (how far the view turns from the south: houses and trees have no backs)
local STEP = 0.5
-- a town's zone -> its Gym's badge (1 .. 8)
local GYMS = { [6] = 1, [16] = 2, [28] = 3, [62] = 4, [96] = 5, [107] = 6, [113] = 7, [120] = 8 }
local BADGES = { "Trio", "Basic", "Insect", "Bolt", "Quake", "Jet", "Freeze", "Legend" }
local CITY = { [6] = true, [16] = true, [28] = true, [62] = true, [96] = true, [107] = true, [113] = true, [120] = true, [0] = true,
               [136] = true }
local CENTER = 211                   -- (the area every Pokemon Center is made in)
-- a matrix of its own: where its middle goes (blocks), how big, turned a quarter or not, raised, what's left out (its
-- blocks by row and column, and trim: src/gen5/map3d_land.lua), the squares kept clear of
-- trees (from, to), where its name stands, whether it's on dry land. The bridges are as long as six blocks where the big
-- matrix leaves them two
local WALLS = { wide = 700 }                  -- (trim: only the sky painted on a wall)
local INSETS = {
  { zone = 28, x = 12.7, y = 19.6, scale = 1, trim = {}, water = { 12, 19, 13, 20 }, mark = { 13.2, 20.8 } },
  { zone = 255, x = 17, y = 5.6, scale = 0.67, trim = { under = -9 }, water = { 16, 4, 17, 6 } },
  { zone = 254, x = 9.35, y = 5.5, scale = 0.25, quarter = 1, trim = { under = -140 }, water = { 8, 4, 9, 6 } },
  { zone = 253, x = 9, y = 13.5, scale = 0.34, rows = { [1] = true }, trim = { under = -200 }, water = { 8, 12, 9, 14 } },
  { zone = 263, x = 17, y = 13.4, scale = 0.34, trim = { under = -200 }, water = { 16, 12, 17, 14 } },
  { zone = 249, x = 16.6, y = 19.4, scale = 0.25, span = 4, quarter = 1, columns = { [0] = true },
    trim = { under = -20, across = { 560, 1060 } }, water = { 14, 18, 17, 20 } },
  { zone = 0, white = 424, x = 21, y = 13, scale = 1, trim = { wide = 1400 }, water = { 20, 12, 21, 13 } },
  { zone = 136, x = 17.6, y = 1.4, scale = 0.42, up = 0.18, trim = { behind = -500, wide = 1400 } },
  -- (Anville Town, by train alone: in its corner of the Town Map, forest round it)
  { zone = 418, x = 2, y = 4, scale = 1, trim = WALLS, water = { 1, 3, 2, 4 }, land = true },
}

local ISLAND = { [235] = true, [147] = true }     -- (Liberty Garden, Unity Tower: nothing but sea round them)
local DEEP = -0.55                   -- (a sheet of sea under all of it: some blocks have holes, seen by no one on the ground)

return function(H, Gd, deps)
  deps = deps or {}
  local engine = H.engine
  local M = {}
  local function game() return H.game() end
  local function warn(...) if deps.log then deps.log(...) end end

  local kept, keptOf = nil, nil
  local function tables()
    local cart = Gd.cart()
    if not cart then return nil end
    if keptOf == cart then return kept or nil end
    keptOf, kept = cart, false
    local ok, got = pcall(function()
      local Field, Maps = engine("src.core.game5.Field"), engine("src.core.game5.field.Maps")
      local Town = engine("src.core.game5.menu.TownMap")
      -- (a field of our own: the live one's zones follow the story's scripts)
      local f = Field.new(cart)
      local t = { field = f, Maps = Maps, Town = Town, El = engine("src.core.game5.field.Elevation"), blocks = {}, byZone = {},
                  outdoors = f:zone(OUT), places = Town.places(cart), at = {} }
      function t.zone(id) return id and f:zone(f:mapName(id)) or nil end
      assert(t.outdoors.matrix.width == WIDE and t.outdoors.matrix.height == TALL, "another Unova")
      for cz = 0, TALL - 1 do
        for cx = 0, WIDE - 1 do
          local index, owner = Maps.cell(t.outdoors, cx, cz, 1, nil)
          if index then
            local c = { cx = cx, cz = cz, index = index, zone = t.zone(owner) and owner or nil }
            t.blocks[cz * WIDE + cx] = c
            if c.zone then
              t.byZone[owner] = t.byZone[owner] or {}
              table.insert(t.byZone[owner], c)
            end
          end
        end
      end
      return t
    end)
    if ok then kept = got else warn("the map's tables: %s", tostring(got)) end
    return kept or nil
  end

  function M.regions() return { { id = "unova", key = "map.region.unova" } } end
  local REGIONS = M.regions()
  function M.regions() return REGIONS end
  function M.toScale() return tables() ~= nil end
  function M.sections()
    local t = tables()
    if not t then return nil end
    local out = {}
    for _, e in ipairs(t.places) do out[e.zone] = true end
    return out
  end
  function M.storm() return nil end
  function M.weatherData() return nil end

  -- ------- the season the land is in: the save's, else the month's, as the field has it
  local function seasonOf(s)
    local n = tonumber(s and s.season)
    if n and n >= 1 and n <= 4 then return floor(n) end
    return (os.date("*t").month - 1) % 4 + 1
  end

  -- ------- the ground's height, in map units
  local function heightTiles(x, z)
    local t = tables()
    local cx, cz = floor(x / TILES), floor(z / TILES)
    if not t or cx < 0 or cz < 0 or cx >= WIDE or cz >= TALL then return 0 end
    local c = t.blocks[cz * WIDE + cx]
    if not c or not t.El then return 0 end
    if t.planes == nil then
      local cart, B = Gd.cart(), engine("src.import.gen5.Binary")
      local ok, got = pcall(function()
        local a = cart:archive(t.El.archive)
        return { normals = B.reader(a.member(0)), planes = B.reader(a.member(1)) }
      end)
      t.planes = ok and got or false
    end
    local block = t.planes and t.field:block(c.index)
    if not (block and block.grid) then return 0 end
    local ok, h = pcall(t.El.sample, t.planes, block, x - cx * TILES - 0.5, z - cz * TILES - 0.5)
    return ok and h / UNIT or 0
  end
  local built, job, failed, share = nil, nil, nil, 0
  function M.heightAt(_, x, z)
    -- (between the places: the land made there)
    local wild = built and built.native and built.native.wild
    local c = wild and kept and kept.blocks[floor(z / BLOCK) * WIDE + floor(x / BLOCK)]
    if wild and x >= 0 and z >= 0 and x < WIDE * BLOCK and z < TALL * BLOCK and (not c or c.index == TREES or c.index == WOODS or c.index == SEA) then
      return max(0, wild.heightAt(x, z))
    end
    return max(0, heightTiles(x * MT, z * MT))
  end

  -- ------- the places
  -- the doors of the land: each zone inside -> where its way in is, on which zone's land
  local function doorsOf(t)
    if t.doors then return t.doors end
    local out = {}
    for id in pairs(t.byZone) do
      local z = t.zone(id)
      for i = 0, z.warpCount - 1 do
        local w = z.warps[i]
        if w and w.x and not w.rail and not t.byZone[w.zone] and not out[w.zone] then
          out[w.zone] = { x = (w.x + 0.5) / MT, z = (w.y + 0.5) / MT, from = id }
        end
      end
    end
    t.doors = out
    return out
  end
  -- (the Town Map's picture onto the land: the places on both say how, the nearest of them most)
  local function fitted(t, x, y)
    if not t.pins then
      t.pins = {}
      for _, e in ipairs(t.places) do
        local l = t.byZone[e.zone]
        if l then
          local sx, sz = 0, 0
          for _, c in ipairs(l) do sx, sz = sx + c.cx + 0.5, sz + c.cz + 0.5 end
          t.pins[#t.pins + 1] = { x = e.x, y = e.y, dx = sx / #l * BLOCK - e.x * 0.236, dz = sz / #l * BLOCK - e.y * 0.3 }
        end
      end
    end
    local wx, wz, w = 0, 0, 0
    for _, q in ipairs(t.pins) do
      local k = 1 / ((q.x - x) ^ 2 + (q.y - y) ^ 2 + 4) ^ 2
      wx, wz, w = wx + q.dx * k, wz + q.dz * k, w + k
    end
    return x * 0.236 + wx / w, y * 0.3 + wz / w
  end
  local function insetOf(zone) for _, i in ipairs(INSETS) do if i.zone == zone or i.white == zone then return i end end end
  M.insets = INSETS

  local function placesOf(t)
    local doors = doorsOf(t)
    -- (a cave's door leads to any of its rooms: each room names the place it's part of)
    local mouths = {}
    for id, d in pairs(doors) do
      local z = t.zone(id)
      local home = z and z.parent
      if home and not mouths[home] then mouths[home] = d end
    end
    local list = {}
    for _, e in ipairs(t.places) do
      local own, inset = t.byZone[e.zone], insetOf(e.zone)
      local z = t.zone(e.zone)
      local kind = e.type == 0 and "town" or e.type == 1 and "route" or "landmark"
      local p = { id = "u" .. e.zone, sym = e.zone, name = Gd.placeName(z and z.place), kind = kind, maps = { [e.zone] = true },
                  cells = {}, section = e.zone, entry = e }
      if own then
        local sx, sz = 0, 0
        p.x0, p.z0, p.x1, p.z1 = math.huge, math.huge, -math.huge, -math.huge
        for _, c in ipairs(own) do
          local x, y = c.cx * BLOCK, c.cz * BLOCK
          p.cells[#p.cells + 1] = { x, y, BLOCK, BLOCK }
          sx, sz = sx + x + BLOCK / 2, sz + y + BLOCK / 2
          p.x0, p.z0, p.x1, p.z1 = min(p.x0, x), min(p.z0, y), max(p.x1, x + BLOCK), max(p.z1, y + BLOCK)
        end
        p.x, p.z = sx / #own, sz / #own
        if kind ~= "town" then
          -- (a bent route's middle can be off it: the nearest of its own blocks)
          local best, bx, bz = math.huge, p.x, p.z
          for _, c in ipairs(p.cells) do
            local x, y = c[1] + BLOCK / 2, c[2] + BLOCK / 2
            local far = (x - p.x) ^ 2 + (y - p.z) ^ 2
            if far < best then best, bx, bz = far, x, y end
          end
          p.x, p.z = bx, bz
        end
      elseif inset then
        local m = z.matrix
        local w, h = m.width * BLOCK * inset.scale * (inset.span or 1), m.height * BLOCK * inset.scale * (inset.span or 1)
        if inset.quarter then w, h = h, w end
        p.x, p.z = inset.x * BLOCK, inset.y * BLOCK
        p.x0, p.z0, p.x1, p.z1 = p.x - w / 2, p.z - h / 2, p.x + w / 2, p.z + h / 2
        -- (out by the piers: the middle of Castelia is between its towers)
        if inset.mark then p.x, p.z = inset.mark[1] * BLOCK, inset.mark[2] * BLOCK end
        p.cells[1] = { p.x0, p.z0, w, h }
      else
        local d = mouths[e.zone]
        if d then p.x, p.z = d.x, d.z else p.x, p.z = fitted(t, e.x, e.y) end
        local R = 0.3
        p.x0, p.z0, p.x1, p.z1 = p.x - R, p.z - R, p.x + R, p.z + R
        p.cells[1] = { p.x0, p.z0, R * 2, R * 2 }
      end
      p.tier = kind == "town" and (CITY[e.zone] and 3 or 1) or nil
      local g = GYMS[e.zone]
      if g then p.hasGym, p.badge, p.badgeName = true, g, BADGES[g] end
      p.y = M.heightAt(nil, p.x, p.z)
      list[#list + 1] = p
    end
    local by = {}
    for _, p in ipairs(list) do by[p.sym] = p end
    -- (a town's Pokemon Center, its Mart's counter inside it: by the rooms made in the Centers' area)
    for id = 0, t.field.zoneCount - 1 do
      local z = t.zone(id)
      if z and z.area == CENTER and by[z.parent] and by[z.parent].kind == "town" then by[z.parent].center, by[z.parent].mart = true, true end
    end
    for _, p in ipairs(list) do
      if p.kind == "landmark" and #p.cells == 1 and p.x1 - p.x0 < 1 then
        for _, q in ipairs(list) do
          if q.kind == "town" and not p.within then
            for _, c in ipairs(q.cells) do
              if p.x >= c[1] and p.x < c[1] + c[3] and p.z >= c[2] and p.z < c[2] + c[4] then p.within = q end
            end
          end
        end
      end
    end
    table.sort(list, function(a, b)
      if a.kind ~= b.kind then return a.kind == "town" or (a.kind == "landmark" and b.kind == "route") end
      if a.z ~= b.z then return a.z < b.z end
      if a.x ~= b.x then return a.x < b.x end
      return a.sym < b.sym
    end)
    return list
  end

  -- ------- building it
  local slice = { start = 0, budget = 0.004 }
  local function clock() return love and love.timer and love.timer.getTime() or os.clock() end
  local function breathe()
    if coroutine.running() and not slice.sync and clock() - slice.start > slice.budget then coroutine.yield() end
  end

  -- (the land as coarse squares: only where it can't be drawn in 3D)
  local function coarse(t)
    local cols, rows = WIDE * BLOCK / STEP, TALL * BLOCK / STEP
    local out = { cols = cols, rows = rows, h = {}, r = {}, g = {}, b = {} }
    for j = 0, rows - 1 do
      for i = 0, cols - 1 do
        local x, z = (i + 0.5) * STEP, (j + 0.5) * STEP
        local c = t.blocks[floor(z / BLOCK) * WIDE + floor(x / BLOCK)]
        local h = c and c.index ~= SEA and max(0.02, M.heightAt(nil, x, z)) or 0
        local k = j * cols + i + 1
        local up = min(1, h * 0.8)
        out.h[k], out.r[k], out.g[k], out.b[k] = h, 0.36 + up * 0.3, 0.62 + up * 0.1, 0.34 + up * 0.2
      end
      share = 0.2 + 0.7 * (j + 1) / rows
      breathe()
    end
    return out
  end

  -- every block to draw: the matrix's own, what fills its gaps, and the places fitted in
  local function landOf(t, s, season)
    local cells, taken = {}, {}
    local function nearest(cx, cz)
      local best, got = math.huge, nil
      for _, c in pairs(t.blocks) do
        if c.zone then
          local far = (c.cx - cx) ^ 2 + (c.cz - cz) ^ 2
          if far < best or far == best and c.zone < got then best, got = far, c.zone end
        end
      end
      return got
    end
    -- (the squares of nothing but trees or sea aren't drawn: the land between the places is made, src/map3d/wilds.lua)
    local kinds, at, woods, pads = {}, {}, {}, {}
    for cz = 0, TALL - 1 do
      for cx = 0, WIDE - 1 do
        local index, owner = t.Maps.cell(t.outdoors, cx, cz, season, s)
        local i = cz * WIDE + cx
        if index == TREES or index == WOODS then
          taken[i], kinds[i] = index, "wood"
          woods[index] = woods[index] or { index, t.zone(owner) and owner or nearest(cx, cz) }
        elseif index == SEA then kinds[i] = "clear"
        elseif index then
          local c = { index = index, zone = t.zone(owner) and owner or nearest(cx, cz), x = (cx + 0.5) * BLOCK, z = (cz + 0.5) * BLOCK,
                      trim = ISLAND[owner] and WALLS or nil }
          cells[#cells + 1] = c
          taken[i], at[i], kinds[i] = index, c, ISLAND[owner] and "isle" or "real"
        end
      end
    end
    -- (where the bridges and the cities on the water go, no land does)
    for _, i in ipairs(INSETS) do
      local w = i.water
      if w then for cz = w[2], w[4] do for cx = w[1], w[3] do
        if not taken[cz * WIDE + cx] then kinds[cz * WIDE + cx] = "clear" end
      end end end
    end
    for _, i in ipairs(INSETS) do
      local id = i.white and Gd.cart().version == "white" and i.white or i.zone
      local z = t.zone(id)
      local live = {}
      for k, v in pairs(s or {}) do live[k] = v end
      live.map, live.season = t.field:mapName(id), season
      local m = z and z.matrix
      if m then
        local size = BLOCK * i.scale * (i.span or 1)
        local cos, sin = 1, 0
        if i.quarter then cos, sin = 0, i.quarter end
        for cy = 0, m.height - 1 do
          for cx = 0, m.width - 1 do
            local ok, index = pcall(t.field.cell, t.field, live, cx, cy)
            if ok and index and (not i.rows or i.rows[cy]) and (not i.columns or i.columns[cx]) then
              local x, y = (cx + 0.5 - m.width / 2) * size, (cy + 0.5 - m.height / 2) * size
              local c = { index = index, zone = id, x = i.x * BLOCK + x * cos + y * sin, z = i.y * BLOCK + y * cos - x * sin,
                          y = i.up, scale = i.scale, cos = cos, sin = sin, save = live, trim = i.trim }
              cells[#cells + 1] = c
              -- (one that fills a square of the land's is a place like the rest)
              local gx, gz = c.x / BLOCK - 0.5, c.z / BLOCK - 0.5
              if i.scale == 1 and gx % 1 == 0 and gz % 1 == 0 then at[gz * WIDE + gx], kinds[gz * WIDE + gx] = c, "real" end
            end
          end
        end
        -- (one on the land that fits no square stands on ground of its own, no trees in it)
        if i.up or i.zone == 0 then
          local rx, rz = m.width / 2 * size, m.height / 2 * size
          pads[#pads + 1] = { i.x * BLOCK - rx, i.y * BLOCK - rz, i.x * BLOCK + rx, i.y * BLOCK + rz, i.up and i.up - 0.03 or -0.04 }
        end
      end
    end
    -- (the open sea: the squares left without a block, a row's side by side together, and as far as the eye goes)
    local W, D, FAR = WIDE * BLOCK, TALL * BLOCK, 400
    local sea = { { 0, 0, W, D, DEEP }, { -FAR, -FAR, W + FAR, 0 }, { -FAR, D, W + FAR, D + FAR }, { -FAR, 0, 0, D }, { W, 0, W + FAR, D } }
    local full = {}
    for _, c in ipairs(cells) do if not c.trim or c.trim == WALLS then full[floor(c.z / BLOCK) * WIDE + floor(c.x / BLOCK)] = true end end
    for cz = 0, TALL - 1 do
      local from
      for cx = 0, WIDE do
        local bare = cx < WIDE and not full[cz * WIDE + cx]
        if bare and not from then from = cx
        elseif from and not bare then
          sea[#sea + 1] = { from * BLOCK, cz * BLOCK, cx * BLOCK, (cz + 1) * BLOCK }
          from = nil
        end
      end
    end
    -- (the pictures the land between is made of: its grass, the beach at Undella, the rock of Route 8's cliffs)
    local function from(index, part)
      for i = 0, WIDE * TALL - 1 do
        local c = t.blocks[i]
        if c and c.index == index then return { index, c.zone or nearest(c.cx, c.cz), part } end
      end
    end
    -- (the round-topped trees grow about the squares the game fills with them)
    local function sort(x, z)
      local best, got = math.huge, 0
      for i, index in pairs(taken) do
        if index == TREES or index == WOODS then
          local d = (i % WIDE * BLOCK + 1 - x) ^ 2 + (floor(i / WIDE) * BLOCK + 1 - z) ^ 2
          if d < best then best, got = d, index == WOODS and 0.75 or 0.25 end
        end
      end
      return got
    end
    local wild = { sort = sort, cols = WIDE, rows = TALL, seed = 5, pads = pads, woods = {}, grass = from(TREES, 1), sand = from(85, 4), rock = from(78, 3),
                   square = function(cx, cz) return kinds[cz * WIDE + cx] end, cell = function(cx, cz) return at[cz * WIDE + cx] end }
    for _, index in ipairs({ TREES, WOODS }) do wild.woods[#wild.woods + 1] = woods[index] end
    return cells, sea, wild
  end

  local function make()
    local t = tables()
    if not t then return nil end
    local s = H.session()
    local season = seasonOf(s)
    local places = placesOf(t)
    share = 0.2
    breathe()
    local cells, sea, wild = landOf(t, s, season)
    breathe()
    return { id = "unova", key = "map.region.unova", family = H.family, terrain = coarse(t), places = places, x0 = 0, z0 = 0,
             w = WIDE * BLOCK, h = TALL * BLOCK, step = STEP, fromPicture = true, unit = MT, world = { native = true }, turn = TURN,
             season = season, native = deps.land and deps.land.region(cells, { season = season, sea = 389, open = sea, wild = wild, field = t.field }) or nil }
  end
  local function resume()
    local ok, err = coroutine.resume(job)
    if not ok then
      warn("the map's build failed: %s", tostring(err))
      failed = tostring(err)
    end
    if coroutine.status(job) == "dead" then job = nil end
  end
  function M.forget()
    if built and built.native then built.native.release() end
    built, failed, share = nil, nil, 0
  end
  -- (another season since: built again)
  local function stale()
    if built and built.season ~= seasonOf(H.session()) then M.forget() end
  end
  function M.prepare(id)
    if id ~= "unova" then return end
    stale()
    if built or job or failed then return end
    job = coroutine.create(function()
      built = make()
      if not built then failed = "none" end
    end)
  end
  function M.region(id)
    if id ~= "unova" then return nil end
    if built or failed then return built end
    M.prepare(id)
    slice.sync = true
    while job do resume() end
    slice.sync = false
    return built
  end
  function M.step(budget)
    slice.start, slice.budget = clock(), budget or 0.004
    if job then resume() end
    return job ~= nil
  end
  function M.building() return job ~= nil end
  function M.ready() return built ~= nil end
  function M.failed() return failed end
  function M.progress()
    if built or failed then return 1, false end
    return share, false
  end

  -- ------- what the save says
  function M.live(region, s)
    local t = tables()
    if not (region and t and s) then return end
    for _, p in ipairs(region.places) do
      local e = p.entry
      local okH, hidden = pcall(t.Town.hidden, s, e)
      p.shown = okH and not hidden
      local okK, known = pcall(t.Town.known, s, e)
      p.visited = p.kind == "town" and okK and known == true
      local okL, land = pcall(t.Town.landing, s, e)
      p.spawn = okL and land and e.zone or nil
      p.canFly = p.spawn ~= nil
      p.badgeOwned = p.badge ~= nil and type(s.badges) == "table" and s.badges[p.badge] == true
    end
  end
  function M.available() return true end
  -- (the player's own square; inside, the door they came in by, else the place on the map)
  function M.player(s)
    local t = tables()
    if not (t and type(s) == "table" and s.map) then return nil end
    local z = t.field:zone(s.map)
    if not z then return nil end
    if z.matrix == t.outdoors.matrix or z.matrix.owners then
      local x, y = tonumber(s.x), tonumber(s.y)
      if x and y and x >= 0 and y >= 0 and x < WIDE * TILES and y < TALL * TILES then return "unova", (x + 0.5) / MT, (y + 0.5) / MT end
    end
    local d = doorsOf(t)[z.id]
    if d then return "unova", d.x, d.z end
    local g = game()
    local ok, e = pcall(t.Town.current, { cart = Gd.cart(), field = t.field, player = s, text = g and g.text })
    if not (ok and e) then return nil end
    -- (a room further in: the door of the place it's part of)
    if built then
      for _, p in ipairs(built.places) do if p.sym == e.zone then return "unova", p.x, p.z end end
    end
    local i = insetOf(e.zone)
    if i then return "unova", i.x * BLOCK, i.y * BLOCK end
    return "unova", fitted(t, e.x, e.y)
  end
  function M.regionHere() return "unova" end
  function M.weather() return {} end

  -- ------- Fly
  local FLY = 19
  -- -> the party's Pokemon that can, its place | nil, why ("mon" | "indoors" | "none")
  function M.flyCheck(s)
    local g = game()
    local Services = engine("src.core.game5.Services")
    if not (g and Services and type(s) == "table") then return nil, "none" end
    local ok, mon = pcall(Services.user, s, FLY)
    if not (ok and mon) then return nil, "mon" end
    local z = g.field and g.field:zone(s.map)
    if not (z and z.fly) then return nil, "indoors" end
    for i, m in ipairs(s.party or {}) do if m == mon then return mon, i end end
    return mon, 1
  end
  function M.pickArgs(_, place) return place and place.spawn or nil end
  function M.canFlyTo(place) return place ~= nil and place.spawn ~= nil and (M.flyOnly == nil or M.flyOnly[place.spawn] == true) end
  -- (from the app: the field menu WoobPad came from closed, then the game's own way of getting there)
  function M.flyTo(place)
    local g = game()
    local Services, Scenes = engine("src.core.game5.Services"), engine("src.core.game5.Scenes")
    if not (g and M.flyCheck(g.player) and M.canFlyTo(place)) or g.script then return false end
    if g.mode == "menu" and g.closeMenu then g:closeMenu() end
    g:event(function(q)
      Scenes.cover(q, "field", 8)
      local ok, went = pcall(Services.fly, q, place.spawn)
      if not (ok and went) then warn("Fly: %s", tostring(ok and "refused" or went)) end
      Scenes.reveal(q, 8)
    end)
    return true
  end

  return M
end
