-- The GPS's map reader on Black / White (src/gps/graph.lua's reader). Unova is one outdoor matrix of 29 x 27 land blocks,
-- 32 x 32 squares each: a block is a map of the graph's here ("B<cx>_<cz>"), joined to the four round it; a zone with a
-- matrix of its own is one ("Z<zone>"). The squares are read as src/core/game5/Field.lua and Game5:walk take a player:
-- bit 1 of a square's flags blocks, 2 is water; a shore (65, 68) is crossed in one move, from the ground onto the water and
-- back; ledges hopped two on; heights stop nobody but a cliff's (the engine's own rule, from 0.4.35: Elevation.steep).
-- The curved ways (Castelia's streets, Skyarrow Bridge, Victory Road's cliffs, the towers) have squares of their own, by
-- line, distance and lane: laid out in rows under the map's grid, one line under the other, and each step between them,
-- and the logs and decks over others (floor 1), asked of the engine's own Field:step as the map is read.
-- The obstacles: Cut trees and boulders (objects), waterfalls (up them alone), and whoever stands in the only way on, each
-- its own bit (by the flag that hides them: nothing is told by a name).
--
--   R = read5(engine, deps, Gw)   deps: cart() -> the open cart | nil ; player() -> the save's player | nil
--   R.unit(zone, x, y, rail) -> its graph map, x, y there | nil      R.zoneOf(id, x, y) -> the zone there
--   R.origin(id) -> x, y of a block's first square | nil (a room)    R.world(id, x, y) -> where that square is, in squares
--   R.square(id, x, y) -> x, y, rail as the engine has them          R.parentOf / areaOf(zone) ; R.curved(id)
--   R.season() -> the season the land is read in (it opens and shuts ways: the graph is made again)

local floor, abs = math.floor, math.abs

local SIDE, WIDE, TALL, OUT = 32, 29, 27, "town"
local WATER_BIT, FALL, SHORE, SHORE2, PIT = 2, 64, 65, 68, 124
local RIGHT, LEFT, DOWN = 114, 115, 117
local TREE, BOULDER = 10004, 10000
local NONE = 65535
local ROAD, LEAGUE = 214, 136
local WAY = { "up", "down", "left", "right" }
local function set(...)
  local t = {}
  for _, k in ipairs({ ... }) do t[k] = true end
  return t
end
-- (the maps whose steps are asked of the engine: the lines', the log's and the walkways' in Pinwheel Forest,
-- the fallen columns' in Dragonspiral Tower)
local ASKED = set(28, 30, 36, 66, 155, 208, 209, 211, 214, 249, 255, 338, 339, 340, 341)
-- (left out: the Gyms' machines, the Entralink and the copy of Unova beside it, the sea floor, rooms with rules of their own)
local SKIP = set(7, 18, 19, 29, 63, 97, 98, 108, 114, 121, 137, 278, 279)
for id = 241, 248 do SKIP[id] = true end
for id = 280, 316 do SKIP[id] = true end
-- (the ledges hopped down are hopped in these alone, as Field:ledge has it)
local DOWNS = set(160, 161, 223)

return function(engine, deps, Gw)
  local WALL, LAND, WATER, LEDGE, WARP = Gw.WALL, Gw.LAND, Gw.WATER, Gw.LEDGE, Gw.WARP
  local DX, DY = Gw.DX, Gw.DY
  local SURF = 16
  local HOP, BACK = { 1, 2, 4, 8 }, { 2, 1, 4, 3 }
  local breathe = Gw.breathe
  local G = {
    CUT = { bit = 1, key = "CUT", word = "map.hm.cut" },
    STRENGTH = { bit = 2, key = "STRENGTH", word = "map.hm.strength" },
    FALL = { bit = 4, key = "WATERFALL", word = "map.hm.waterfall" },
    WEB = { bit = 8, key = "FLAG", word = "map.gate.web", flag = 583 },
    MOUNTAIN = { bit = 16, key = "FLAG", word = "map.gate.guard", flag = 687 },
    MARVELOUS = { bit = 32, key = "FLAG", word = "map.gate.closed", flag = 740 },
    TUBELINE = { bit = 64, key = "FLAG", word = "map.gate.plasma", flag = 739 },
    FOREST = { bit = 128, key = "VAR", word = "map.gate.plasma", var = 0x408d, shut = set(1, 2) },
    DRAWBRIDGE = { bit = 256, key = "VAR", word = "map.gate.drawbridge", var = 0x4093, shut = set(0) },
    DESERT = { bit = 512, key = "VAR", word = "map.gate.guard", var = 0x409c, shut = set(0) },
    EAST = { bit = 1024, key = "VAR", word = "map.gate.closed", var = 0x40d0, shut = set(0) },
    WEST = { bit = 2048, key = "VAR", word = "map.gate.guard", var = 0x4088, shut = set(0, 2) },
    BADGES = { bit = 4096, key = "BADGES", word = "map.gate.badges", count = 8 },
  }
  local R = { SKIP = SKIP, HMS = { G.CUT, G.STRENGTH, G.FALL, G.WEB, G.MOUNTAIN, G.MARVELOUS, G.TUBELINE, G.FOREST, G.DRAWBRIDGE, G.DESERT, G.EAST,
                      G.WEST, G.BADGES }, G = G }
  -- (where they stand: by the flag that hides somebody, or the squares a scene turns a player back at)
  local STANDS = { [583] = G.WEB, [687] = G.MOUNTAIN, [740] = G.MARVELOUS, [739] = G.TUBELINE }
  local SQUARES = { [155] = { { 70, 28, 7, 1, G.FOREST } }, [329] = { { 331, 431, 1, 5, G.DRAWBRIDGE } }, [326] = { { 430, 564, 3, 1, G.DESERT } },
                    [133] = { { 9, 3, 1, 6, G.EAST } }, [6] = { { 750, 584, 3, 1, G.WEST } } }
  for zone = 356, 363 do SQUARES[zone] = { { 13, 8, 5, 1, G.BADGES } } end
  -- (the train from Gear Station to Anville Town)
  local RIDES = { { "Z74", "Z418", 24 } }

  local F, Maps, Rails, El, all, blockMap, ofCart
  local whole, season = false, 1

  -- (a player nobody is in the way of: the save's own flags and variables, where the engine is asked about)
  local ghost = {}
  local function stand(map, x, y, rail, upper)
    local p = deps.player and deps.player() or nil
    ghost.p = p
    ghost.map, ghost.x, ghost.y, ghost.rail, ghost.upper, ghost.season, ghost.dir = map, x, y, rail, upper, season, "down"
    return ghost
  end
  local HIDE = set("rail", "upper", "motion", "royal")
  setmetatable(ghost, { __index = function(t, k)
    local p = rawget(t, "p")
    if p and not HIDE[k] then return p[k] end
    if k == "party" or k == "flags" or k == "vars" then return {} end
  end })

  local function seasonNow()
    local p = deps.player and deps.player() or nil
    local n = tonumber(p and p.season)
    if n and n >= 1 and n <= 4 then return floor(n) end
    return (os.date("*t").month - 1) % 4 + 1
  end
  R.seasonNow = seasonNow
  function R.season() return season end

  local function blockId(cx, cz) return "B" .. cx .. "_" .. cz end
  local function nameOf(zone) return F.byZone[zone] end

  -- (a map's lines, laid out under its grid: each line's first row, and how many squares wide the whole is)
  local function lay(def)
    local z = F:zone(nameOf(def.zone))
    if not F:supportsRail(nameOf(def.zone)) then return true end
    local data = F:railData(nameOf(def.zone))
    if not data then return false end
    def.rails, def.base, def.half = data, {}, {}
    local y = def.h
    def.gridH = def.h
    for i = 0, data.count - 1 do
      local line = data.lines[i]
      def.base[i], def.half[i] = y, floor(line.width / 2)
      y = y + line.width
      if line.length > def.w then def.w = line.length end
    end
    def.h = y
    return z ~= nil
  end
  local function cellOf(def, x, y, rail)
    if rail then
      local b = def.base and def.base[rail]
      if not b then return nil end
      return x, b + def.half[rail] + y
    end
    return x - def.x0, y - def.z0
  end
  -- (back: a square of the graph's as the engine has it)
  local function engineOf(def, x, y)
    if def.base and y >= def.gridH then
      for i = 0, def.rails.count - 1 do
        local n = y - def.base[i]
        if n >= 0 and n <= def.half[i] * 2 then return x, n - def.half[i], i end
      end
      return nil
    end
    return x + def.x0, y + def.z0
  end

  -- a zone's warps, thrown over the squares they lie on
  local function warpsOf(zone, z)
    local City = engine("src.core.game5.field.BlackCity")
    for i = 0, z.warpCount - 1 do
      local w = z.warps[i]
      -- (Victory Road's top: a scene takes them on to the League)
      if zone == ROAD and w.zone == NONE and i == 10 then w = setmetatable({ zone = LEAGUE, anchor = 0 }, { __index = w }) end
      -- (a house of Black City's that isn't built yet has no door)
      local shut = City and City.shut and City.shut(F, stand(nameOf(zone)), zone, i)
      if w and not shut and w.zone ~= NONE and nameOf(w.zone) then
        for dy = 0, (w.height or 1) - 1 do
          for dx = 0, (w.width or 1) - 1 do
            local id, x, y = R.unit(zone, w.x + dx, w.y + dy, w.rail)
            local def = id and all[id]
            if def and x >= 0 and y >= 0 and x < def.w and y < def.h then
              def.warps[#def.warps + 1] = { x = x, y = y, zone = zone, to = w.zone, anchor = w.anchor }
            end
          end
        end
      end
    end
  end

  local function open()
    local cart = deps.cart and deps.cart()
    local Field = engine("src.core.game5.Field")
    Maps = Maps or engine("src.core.game5.field.Maps")
    Rails = Rails or engine("src.core.game5.field.Rails")
    El = El or engine("src.core.game5.field.Elevation")
    if not (cart and Field and Maps and Rails) then return false end
    if all and ofCart == cart then return whole end
    ofCart, whole = cart, false
    season = seasonNow()
    -- (a field of our own: nobody in it)
    F = Field.new(cart)
    F.actors = function() return {} end
    all, blockMap = {}, {}
    local outdoors = {}
    local town = F:zone(OUT)
    for cz = 0, TALL - 1 do
      for cx = 0, WIDE - 1 do
        local index, owner = Maps.cell(town, cx, cz, season, nil)
        if index and nameOf(owner) then
          local id = blockId(cx, cz)
          all[id] = { id = id, zone = owner, cx = cx, cz = cz, x0 = cx * SIDE, z0 = cz * SIDE, w = SIDE, h = SIDE, warps = {}, objects = {} }
          blockMap[cz * WIDE + cx] = id
          outdoors[owner] = true
        end
      end
    end
    breathe()
    for zone = 0, F.zoneCount - 1 do
      local z = not SKIP[zone] and F:zone(nameOf(zone)) or nil
      if z and not outdoors[zone] and not z.matrix.owners then
        local m = z.matrix
        local w, h = m.width * SIDE, m.height * SIDE
        if m.width == 1 and m.height == 1 then
          local b = F:block((F:cell(stand(nameOf(zone)), 0, 0)))
          if b and b.grid and b.width > w then w, h = b.width, b.height end
        end
        local def = { id = "Z" .. zone, zone = zone, x0 = 0, z0 = 0, w = w, h = h, warps = {}, objects = {} }
        if lay(def) then all[def.id] = def end
        breathe()
      end
    end
    for zone = 0, F.zoneCount - 1 do
      local z = not SKIP[zone] and (outdoors[zone] or all["Z" .. zone]) and F:zone(nameOf(zone)) or nil
      if z then
        warpsOf(zone, z)
        for _, a in ipairs(z.list) do
          local g = a.script == TREE and G.CUT or a.script == BOULDER and G.STRENGTH or STANDS[a.flag]
          if g and not a.rail then
            local id, x, y = R.unit(zone, a.x, a.y)
            if id then table.insert(all[id].objects, { x, y, g.bit }) end
          end
        end
        for _, q in ipairs(SQUARES[zone] or {}) do
          for dy = 0, q[4] - 1 do
            for dx = 0, q[3] - 1 do
              local id, x, y = R.unit(zone, q[1] + dx, q[2] + dy)
              if id then table.insert(all[id].objects, { x, y, q[5].bit }) end
            end
          end
        end
        breathe()
      end
    end
    whole = true
    return true
  end

  function R.unit(zone, x, y, rail)
    x, y = tonumber(x), tonumber(y)
    if type(zone) == "string" then zone = F and F.ids[zone] end
    if not (zone and x and y and all) then return nil end
    x, y = floor(x), floor(y)
    local def = all["Z" .. zone]
    if def then
      local a, b = cellOf(def, x, y, rail or nil)
      if a then return def.id, a, b end
      return nil
    end
    if rail then return nil end
    local id = x >= 0 and y >= 0 and x < WIDE * SIDE and blockMap[floor(y / SIDE) * WIDE + floor(x / SIDE)]
    if id and all[id].zone == zone then return id, x % SIDE, y % SIDE end
  end
  function R.zoneOf(id) return all and all[id] and all[id].zone or nil end
  function R.parentOf(zone)
    local z = F and F:zone(nameOf(zone))
    return z and z.parent or nil
  end
  function R.areaOf(zone)
    local z = F and nameOf(zone) and F:zone(nameOf(zone))
    return z and z.area or nil
  end
  function R.curved(id) return all ~= nil and all[id] ~= nil and all[id].rails ~= nil end
  -- (a square, or a point between two, as the engine has it on its own field)
  function R.square(id, x, y)
    local d = all and all[id]
    if d and not d.rails then return x + d.x0, y + d.z0 end
    if d then return engineOf(d, floor(x + 0.5), floor(y + 0.5)) end
  end
  function R.origin(id)
    local d = all and all[id]
    if d and d.cx then return d.x0, d.z0 end
  end
  -- (where a square is on its zone's own land: the lines' through their curves)
  function R.world(id, x, y)
    local d = all and all[id]
    if not d then return nil end
    local a, b, rail = engineOf(d, floor(x), floor(y))
    if not a then return nil end
    if rail then
      local wx, _, wz = Rails.world(F, stand(nameOf(d.zone), a, b, rail), a, b, rail)
      return wx, wz
    end
    return a + 0.5, b + 0.5
  end

  function R.maps() return open() and all or nil end
  function R.ready()
    local ok, yes = pcall(open)
    if not ok then ofCart = nil end
    return ok and yes == true
  end
  function R.forget() end
  -- (another season: the land read again)
  function R.stale() return all ~= nil and season ~= seasonNow() end
  function R.renew() ofCart, all, whole = nil, nil, false end

  -- ------- a map's squares

  local function gridOf(def, x, y)
    local p = stand(nameOf(def.zone), x, y)
    local index, owner = F:gridCell(p, x, y)
    if not index then return nil end
    local b = F:block(index)
    if not (b and b.grid) then return nil end
    local at = b.grid + (x % b.width + y % b.height * b.width) * 8
    return b.r.u16(at + 4), b.r.u16(at + 6), owner
  end
  local function kindOf(attr, flags)
    if not attr then return WALL end
    if attr == PIT then return WALL end
    if attr == FALL or flags % 4 == WATER_BIT then return WATER end
    if flags % 2 == 1 or attr >= 61 and attr <= 68 then return WALL end
    return LAND
  end
  local function heightOf(def, x, y)
    return El and El.height(F, stand(nameOf(def.zone), x, y), x, y) or 0
  end

  -- (a step as the player takes it: the square, SURF or the floor it's on, the steps)
  local function move(rec, i, e, dir, allowSurf)
    local w = rec.w
    local x = i % w
    local y = (i - x) / w
    local nx, ny = x + DX[dir], y + DY[dir]
    if nx < 0 or ny < 0 or nx >= w or ny >= rec.h then return nil end
    local j = ny * w + nx
    local cls = rec.cls
    local surf = e == SURF
    local c = cls[j]
    if c == LEDGE then
      if rec.ledge[j] ~= HOP[dir] then return nil end
      nx, ny = nx + DX[dir], ny + DY[dir]
      if nx < 0 or ny < 0 or nx >= w or ny >= rec.h then return nil end
      j = ny * w + nx
      if rec.sign[j] then return nil end
      if cls[j] == LAND then return j, 0, 2 end
      if surf and cls[j] == WATER then return j, SURF, 2 end
      return nil
    end
    local shore = rec.shore[j]
    if shore then
      -- (from the ground onto the water beyond it, or back; never along it)
      nx, ny = nx + DX[dir], ny + DY[dir]
      if nx < 0 or ny < 0 or nx >= w or ny >= rec.h then return nil end
      j = ny * w + nx
      if rec.shore[j] or rec.fall[j] then return nil end
      if surf then
        if cls[j] == LAND then return j, 0, 2 end
      elseif allowSurf and cls[j] == WATER then
        return j, SURF, 2
      end
      return nil
    end
    if c == WALL then return nil end
    local fall = rec.fall[j]
    if fall or rec.fall[i] then
      -- (over a waterfall: straight on, from the water to the water)
      if not surf then return nil end
      local axis = fall or rec.fall[i]
      if floor((dir - 1) / 2) ~= floor((axis - 1) / 2) or c ~= WATER then return nil end
      return j, SURF, 1
    end
    if c == WATER then
      if surf or allowSurf then return j, SURF, 1 end
      return nil
    end
    -- (a way out is taken before the ground is looked at)
    if c ~= WARP and rec.steep and rec.steep[i * 4 + dir - 1] then return nil end
    return j, 0, 1
  end

  -- (a map whose steps were asked: each square's four, as they were answered)
  local function asked(rec, i, e, dir)
    local to = rec.go[(i * 2 + (e == 1 and 1 or 0)) * 4 + dir - 1]
    if not to then return nil end
    local e2 = to % 2
    return (to - e2) / 2, e2, 1
  end

  -- (who and what stands on it)
  local function obstruct(rec, def)
    local any = false
    for _, o in ipairs(def.objects) do
      local i = o[2] * rec.w + o[1]
      if rec.cls[i] == LAND or rec.cls[i] == WARP then rec.obst[i], any = o[3], true end
    end
    return any
  end

  local function buildAsked(rec, def)
    local w, cls = rec.w, rec.cls
    local map = nameOf(def.zone)
    rec.go, rec.move = {}, asked
    local go, seen, queue = rec.go, {}, {}
    local function push(i, e)
      local s = i * 2 + e
      if not seen[s] then
        seen[s] = true
        queue[#queue + 1] = s
      end
    end
    for y = 0, rec.h - 1 do
      for x = 0, w - 1 do
        local i = y * w + x
        cls[i], rec.elev[i] = WALL, 0
        local a, b, rail = engineOf(def, x, y)
        if a then
          local k
          if rail then
            k = b and F:tile(stand(map, a, b, rail), a, b, rail)
          else
            local attr, flags, owner = gridOf(def, a, b)
            k = owner == def.zone and kindOf(attr, flags) == LAND and "floor" or "wall"
          end
          if k == "floor" or k == "grass" then
            cls[i] = LAND
            push(i, 0)
          end
        end
      end
      if y % 4 == 3 then breathe() end
    end
    for wi, wp in ipairs(def.warps) do
      local i = wp.y * w + wp.x
      if R.destOf(wp) then
        if cls[i] ~= WARP then rec.warp[i] = wi end
        cls[i] = WARP
      elseif cls[i] == LAND then
        cls[i] = WALL
      end
      R.place(wp, def)
    end
    local at = 1
    while queue[at] do
      local s = queue[at]
      at = at + 1
      local e = s % 2
      local i = (s - e) / 2
      if cls[i] ~= WARP and cls[i] ~= WALL or e == 1 then
        local a, b, rail = engineOf(def, i % w, floor(i / w))
        for d = 1, 4 do
          local kind, nx, ny, nr, _, upper = F:step(stand(map, a, b, rail, e == 1 or nil), WAY[d])
          if kind == "wall" and not rail and nx then
            local k, lx, ly = F:ledge(stand(map, a, b), a + DX[d], b + DY[d])
            if k then kind, nx, ny, nr, upper = k, lx, ly, nil, nil end
          end
          if nx and ny and (kind == "floor" or kind == "grass" or type(kind) == "table") then
            local cx, cy = cellOf(def, nx, ny, nr or nil)
            if cx and cx >= 0 and cy >= 0 and cx < w and cy < rec.h then
              local j = cy * w + cx
              local ne = upper and 1 or 0
              if type(kind) ~= "table" or cls[j] == WARP then
                go[s * 4 + d - 1] = j * 2 + ne
                if cls[j] ~= WARP then
                  if cls[j] == WALL and ne == 1 then cls[j] = LAND end
                  push(j, ne)
                end
              end
            end
          end
        end
      end
      if at % 64 == 0 then breathe() end
    end
    rec.plain = not obstruct(rec, def)
  end

  function R.build(id, def)
    local w, h = def.w, def.h
    local x0, z0 = def.x0, def.z0
    local rec = { id = id, def = def, w = w, h = h, cls = {}, elev = {}, ledge = {}, wall = {}, warp = {}, obst = {}, upOnly = {},
                  shore = {}, fall = {}, sign = {}, move = move }
    if def.rails or ASKED[def.zone] then
      buildAsked(rec, def)
      return rec
    end
    local cls, elev = rec.cls, rec.elev
    -- (nobody jumps down onto a sign, or something lying there)
    for _, s in ipairs(F:zone(nameOf(def.zone)).signs or {}) do
      local x, y = s.x - x0, s.y - z0
      if not s.rail and x >= 0 and y >= 0 and x < w and y < h then rec.sign[y * w + x] = true end
    end
    local wet = false
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local i = y * w + x
        local attr, flags, owner = gridOf(def, x0 + x, z0 + y)
        local c = WALL
        if attr and owner == def.zone then
          if attr == SHORE or attr == SHORE2 then
            rec.shore[i] = true
          elseif attr == RIGHT or attr == LEFT or attr == DOWN and DOWNS[def.zone] then
            c, rec.ledge[i] = LEDGE, attr == RIGHT and 8 or attr == LEFT and 4 or 2
          else
            c = kindOf(attr, flags)
            if attr == FALL then rec.fall[i] = 1 end
          end
          if c == WATER or rec.shore[i] then wet = true end
        end
        cls[i], elev[i] = c, 0
      end
      if y % 4 == 3 then breathe() end
    end
    -- (a waterfall goes the way water lies on both its sides; the way up it is the one to the higher: `dir`)
    for i in pairs(rec.fall) do
      local x = i % w
      local y = (i - x) / w
      local lie
      for d = 1, 4 do
        local a1, f1 = gridOf(def, x0 + x + DX[d], z0 + y + DY[d])
        local a2, f2 = gridOf(def, x0 + x - DX[d], z0 + y - DY[d])
        if a1 and a2 and a1 ~= FALL and a2 ~= FALL and kindOf(a1, f1) == WATER and kindOf(a2, f2) == WATER
          and heightOf(def, x0 + x + DX[d], z0 + y + DY[d]) > heightOf(def, x0 + x - DX[d], z0 + y - DY[d]) then lie = d end
      end
      rec.fall[i] = lie or 1
      if lie then rec.obst[i] = G.FALL.bit else cls[i], rec.fall[i] = WALL, nil end
    end
    -- (what a sign or a thing on the ground shuts)
    for _, s in ipairs(F:zone(nameOf(def.zone)).signs) do
      if s.type == 1 and not s.rail and s.x >= x0 and s.y >= z0 and s.x < x0 + w and s.y < z0 + h then
        cls[(s.y - z0) * w + s.x - x0] = WALL
      end
    end
    for wi, wp in ipairs(def.warps) do
      if wp.x < w and wp.y < h then
        local i = wp.y * w + wp.x
        if R.destOf(wp) then
          if cls[i] ~= WARP then rec.warp[i] = wi end
          cls[i] = WARP
        else
          cls[i] = WALL
        end
        R.place(wp, def)
      end
    end
    -- (too steep a step, either way: where the ground's far apart the engine is asked)
    if El and El.steep then
      local high, map = {}, nameOf(def.zone)
      for y = 0, h - 1 do
        for x = 0, w - 1 do
          local i = y * w + x
          if cls[i] ~= WALL then
            local a = heightOf(def, x0 + x, z0 + y)
            high[i] = a
            for d = 1, 4 do
              local nx, ny = x + DX[d], y + DY[d]
              local j = ny * w + nx
              if nx >= 0 and ny >= 0 and nx < w and high[j] and abs(high[j] - a) >= 20
                and El.steep(F, stand(map, x0 + x, z0 + y), x0 + nx, z0 + ny) then
                rec.steep = rec.steep or {}
                rec.steep[i * 4 + d - 1] = true
                rec.steep[j * 4 + BACK[d] - 1] = true
              end
            end
          end
        end
        if y % 4 == 3 then breathe() end
      end
    end
    rec.plain = not (obstruct(rec, def) or wet)
    return rec
  end

  -- ------- which maps, and how they join

  function R.included(_, def)
    if def.cx then return true end
    if def.zone == LEAGUE or def.zone == 74 then return true end
    local first
    for _, w in ipairs(def.warps) do
      local k = w.to * 1024 + w.anchor
      if first == nil then first = k elseif k ~= first then return true end
    end
    return false
  end

  function R.conns(def)
    local out = {}
    if not def.cx then return out end
    for d = 1, 4 do
      local cx, cz = def.cx + DX[d], def.cz + DY[d]
      if cx >= 0 and cz >= 0 and cx < WIDE and cz < TALL then
        local id = blockMap[cz * WIDE + cx]
        if id then out[#out + 1] = { dir = d, map = id, from = def } end
      end
    end
    return out
  end
  -- (a step over a block's edge: a shore, a ledge or a waterfall on it crossed to the square beyond, in the same zone alone)
  function R.landing(c, x, y)
    local a, b = c.from, all[c.map]
    local dx, dy = DX[c.dir], DY[c.dir]
    local gx, gz = a.x0 + x, a.z0 + y
    local a0, f0 = gridOf(a, gx, gz)
    local from = kindOf(a0, f0)
    if a0 == FALL or not (from == LAND or from == WATER) then return nil end
    local nx, nz = gx + dx, gz + dy
    local attr, flags = gridOf(b, nx, nz)
    if not attr then return nil end
    local same = a.zone == b.zone
    local hop = attr == RIGHT and 4 or attr == LEFT and 3 or attr == DOWN and DOWNS[b.zone] and 2 or nil
    local shore = attr == SHORE or attr == SHORE2
    local gate
    if hop or shore or attr == FALL then
      if not same or hop and hop ~= c.dir then return nil end
      if attr == FALL then
        if from ~= WATER then return nil end
        if heightOf(b, nx + dx, nz + dy) > heightOf(a, gx, gz) then gate = G.FALL.bit end
      end
      nx, nz = nx + dx, nz + dy
      local a2, f2 = gridOf(b, nx, nz)
      if not a2 or a2 == SHORE or a2 == SHORE2 or a2 == FALL then return nil end
      local to = kindOf(a2, f2)
      if hop and to ~= LAND and from ~= WATER or shore and to == from or attr == FALL and to ~= WATER then return nil end
      attr, flags = a2, f2
    end
    local to = kindOf(attr, flags)
    if to ~= LAND and to ~= WATER or attr == FALL then return nil end
    if to == LAND and El and El.steep and El.steep(F, stand(nameOf(a.zone), gx, gz), nx, nz) then return nil end
    -- (into another zone: on foot, or on the water already)
    if not same and to == WATER and from ~= WATER then return nil end
    local lx, ly = nx - b.x0, nz - b.z0
    if lx < 0 or ly < 0 or lx >= SIDE or ly >= SIDE then return nil end
    for _, o in ipairs(b.objects) do if o[1] == lx and o[2] == ly then gate = o[3] end end
    return lx, ly, to, to ~= from, gate
  end

  -- (a shore on a block's last row: from the square before it onto the next block's first, one to a run of them)
  function R.hops(rec)
    local def, out = rec.def, {}
    if not def.cx then return out end
    rec.hopOut = {}
    for d = 1, 4 do
      local id = def.cx + DX[d] >= 0 and def.cx + DX[d] < WIDE and blockMap[(def.cz + DY[d]) * WIDE + def.cx + DX[d]]
      local to = id and all[id]
      if to and to.zone == def.zone then
        local run = 0
        for t = 0, SIDE - 1 do
          local x = d == 3 and 0 or d == 4 and SIDE - 1 or t
          local y = d == 1 and 0 or d == 2 and SIDE - 1 or t
          local i = y * SIDE + x
          local px, py = x - DX[d], y - DY[d]
          local from = rec.cls[py * SIDE + px]
          local lx, ly = (x + DX[d]) % SIDE, (y + DY[d]) % SIDE
          local attr, flags = gridOf(to, to.x0 + lx, to.z0 + ly)
          local c = attr and kindOf(attr, flags)
          if rec.shore[i] and (from == LAND or from == WATER) and (c == LAND or c == WATER) and c ~= from and attr ~= FALL then
            if run % 8 == 0 then
              out[#out + 1] = { px, py, id, lx, ly }
              rec.hopOut[py * SIDE + px] = d
            end
            run = run + 1
          else
            run = 0
          end
        end
      end
    end
    return out
  end

  -- (where a warp puts a player down: the engine's own answer)
  local landed = {}
  local function landingOf(zone, anchor)
    local k = zone * 1024 + anchor
    local t = landed[k]
    if t == nil then
      t = false
      local ok, got = pcall(F.warp, F, stand(nameOf(zone), -9, -9), zone, anchor)
      if ok and type(got) == "table" and got.map then
        local id, x, y = R.unit(F.ids[got.map], got.x, got.y, got.rail or nil)
        if id then t = { id, x, y } end
      end
      landed[k] = t
    end
    return t or nil
  end
  function R.destOf(wp)
    if SKIP[wp.to] or wp.anchor == NONE then return nil end
    local t = landingOf(wp.to, wp.anchor)
    if t then return t[1], t[2], t[3] end
  end
  -- (coming back out by it: in front of it, on its own graph map)
  function R.place(wp, def)
    if wp.placed then return end
    wp.placed = true
    local z = F:zone(nameOf(wp.zone))
    local a, b, rail = engineOf(def, wp.x, wp.y)
    for i = 0, z.warpCount - 1 do
      local w = z.warps[i]
      if a and w.rail == rail and a >= w.x and b >= w.y and a < w.x + w.width and b < w.y + w.height and w.zone == wp.to then
        local t = landingOf(wp.zone, i)
        if t and t[1] == def.id then
          wp.ax, wp.ay = t[2], t[3]
          return
        end
      end
    end
  end

  function R.links(ids)
    local here, out = {}, {}
    for _, id in ipairs(ids) do here[id] = true end
    for _, r in ipairs(RIDES) do
      if here[r[1]] and here[r[2]] then out[#out + 1] = { a = r[1], b = r[2], cost = r[3], gate = 0 } end
    end
    return out
  end

  function R.fingerprint(defs)
    local n, warps, objs = 0, 0, 0
    for _, d in pairs(defs) do n, warps, objs = n + 1, warps + #d.warps, objs + #d.objects end
    return ("g5.4|%d|%d:%d:%d"):format(season, n, warps, objs)
  end

  return R
end
