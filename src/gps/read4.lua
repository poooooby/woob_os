-- The GPS's map reader on HeartGold / SoulSilver (src/gps/graph.lua's reader). Johto and Kanto are one outdoor matrix of
-- 47 x 17 land blocks, 32 x 32 squares each, whose maps border each other in any shape: each block is a map of the graph's
-- here ("B<cx>_<cz>"), joined to the four round it; every room and cave with a matrix of its own is one ("M<map>").
-- The squares are read as src/core/game4/World.lua moves a player: the collision bit, water, ledges hopped two on, railings
-- and stairs' sides (one-way edges), cliffs (a drop of 20 units), two floors over each other (a bridge and what's under it:
-- the walk's elevation is the floor it's on), ice slid on, warps and where they really put a player down.
-- The obstacles: Cut trees, rocks and boulders (objects), whirlpools, waterfalls (both ways), Rock Climb's walls; and the
-- story's gates, each its own bit (map numbers are the cartridge's, nothing is told by a name).
--
--   R = read4(engine, deps, Gw)   deps: cart() -> the open cart | nil
--   R.unit(mapNumber, x, z) -> its graph map, x, y there | nil      R.mapOf(id) -> the cartridge's map number
--   R.origin(id) -> x, z of a block's first square | nil (a room)   R.floorAt(id, x, y, height) -> the floor nearest

local floor, abs = math.floor, math.abs

local SIDE, WIDE, TALL, OUT = 32, 47, 17, 60
local CLIFF, FLOORS = 20, 6        -- (a step this high is a cliff; two floors further apart than this are two)
local CLOSED = 0x8000              -- the collision bit
local WHIRL, FALL, BEHIND, BRIDGE, ICE, WALL_V, WALL_H, MAGMA = 17, 19, 34, 115, 32, 75, 76, 44
local TREE, ROCK, BOULDER = 86, 85, 84
local ANY_WARP = 256               -- (a lift's door: wherever it stands)
local function set(...)
  local t = {}
  for _, k in ipairs({ ... }) do t[k] = true end
  return t
end
local WATERS = set(16, 17, 18, 19, 20, 21, 25, 42, 80, 81, 82, 83, 120, 124)
-- (the ways as the graph has them: 1 up, 2 down, 3 left, 4 right)
local NORTH, SOUTH = set(50, 52, 53, 60, 73), set(51, 54, 55, 61, 73)
local WEST, EAST = set(49, 53, 55, 74), set(48, 52, 54, 74)
local LEAVING, ENTERING = { NORTH, SOUTH, WEST, EAST }, { SOUTH, NORTH, EAST, WEST }
local JUMP = { [58] = 1, [59] = 2, [57] = 4, [56] = 8 }
local DEPARTS = { [98] = 4, [99] = 3, [100] = 1, [101] = 2, [108] = 4, [109] = 3, [111] = 2, [94] = 4, [95] = 3, [60] = 1, [61] = 2 }
local ENTERS = set(62, 103, 105, 106, 107, 110)
local ARRIVES = { [60] = 2, [61] = 1, [62] = 1, [94] = 3, [95] = 4, [98] = 3, [99] = 4, [100] = 2, [101] = 1, [105] = 2,
                  [106] = 3, [108] = 3, [109] = 4, [110] = 2, [111] = 1 }
local STAYS = set(94, 95, 98, 99, 100, 101, 108, 109, 111)     -- (put down on the warp's own square)
local ESCALATOR = 107
local WAY = { "up", "down", "left", "right" }

return function(engine, deps, Gw)
  local WALL, LAND, WATER, LEDGE, WARP = Gw.WALL, Gw.LAND, Gw.WATER, Gw.LEDGE, Gw.WARP
  local DX, DY, LEAVE = Gw.DX, Gw.DY, Gw.LEAVE
  local SURF = 16
  local HOP = { 1, 2, 4, 8 }
  local breathe = Gw.breathe
  -- (the obstacles' bits: kept as they are, the graph on disk holds them)
  local G = {
    CUT = { bit = 1, key = "CUT", word = "map.hm.cut" },
    SMASH = { bit = 2, key = "ROCK_SMASH", word = "map.hm.smash" },
    STRENGTH = { bit = 4, key = "STRENGTH", word = "map.hm.strength" },
    WHIRL = { bit = 8, key = "WHIRLPOOL", word = "map.hm.whirlpool" },
    FALL = { bit = 16, key = "WATERFALL", word = "map.hm.waterfall" },
    CLIMB = { bit = 32, key = "ROCK_CLIMB", word = "map.hm.climb" },
    SUDOWOODO = { bit = 64, key = "FLAG", word = "map.gate.sudowoodo", flag = 450, map = 40 },
    SNORLAX = { bit = 128, key = "FLAG", word = "map.gate.snorlax", flag = 609, map = 19 },
    SNORLAX2 = { bit = 256, key = "FLAG", word = "map.gate.snorlax", flag = 795, map = 20 },
    ROCKETS = { bit = 512, key = "FLAG", word = "map.gate.rockets", flag = 517, map = 87 },
    BADGES = { bit = 1024, key = "BADGES", word = "map.gate.badges", count = 8 },
    SILVER = { bit = 2048, key = "BADGES", word = "map.gate.badges16", count = 16 },
    BIKE = { bit = 4096, key = "ITEM", word = "map.gate.bike", item = 450 },
    TRAIN = { bit = 8192, key = "ITEM", word = "map.gate.train", item = 480 },
    SHIP = { bit = 16384, key = "ITEM", word = "map.gate.ship", item = 456 },
  }
  local R = { HMS = { G.CUT, G.SMASH, G.STRENGTH, G.WHIRL, G.FALL, G.CLIMB, G.SUDOWOODO, G.SNORLAX, G.SNORLAX2, G.ROCKETS,
                      G.BADGES, G.SILVER, G.BIKE, G.TRAIN, G.SHIP }, G = G }
  -- (where they stand: by the flag that hides somebody, or the squares a scene stops a player at)
  local STANDS = { [450] = G.SUDOWOODO, [609] = G.SNORLAX, [795] = G.SNORLAX2, [517] = G.ROCKETS }
  local SQUARES = {
    [87] = { { 540, 176, 1, 2, G.ROCKETS } },
    [299] = { { 11, 16, 1, 1, G.BADGES }, { 8, 8, 1, 4, G.SILVER } },
    [421] = { { 5, 6, 1, 3, G.BIKE } }, [423] = { { 5, 6, 1, 3, G.BIKE } },
  }
  -- (the rides: the two stations, the two ports; the ship's own rooms left out)
  local RIDES = { { "M197", "M400", 24, G.TRAIN }, { "M240", "M386", 24, G.SHIP } }
  local SKIP = set(307, 308, 309, 310, 311, 328, 329)

  local W, Maps, all, blockMap, ofCart
  local whole = false            -- (the list of maps made: a slice of a frame at a time, like the rest)
  local function tileOf(map, x, z)
    if x < 0 or z < 0 then return nil end
    return W:tile(map, x, z)
  end
  -- (somebody or something in the way on a square)
  local function stand(id, x, y, bit)
    local def = all[id]
    def.objects[#def.objects + 1] = { x, y, bit }
    def.stands[y * def.w + x] = bit
  end
  local function blockId(cx, cz) return "B" .. cx .. "_" .. cz end

  local function open()
    local cart = deps.cart and deps.cart()
    local World = engine("src.core.game4.World")
    Maps = Maps or engine("src.core.game4.Maps")
    if not (cart and World and Maps) then return false end
    if all and ofCart == cart then return whole end
    ofCart, whole = cart, false
    -- (a world of our own: nobody in it, nothing a script changed)
    W = World.new(cart)
    W.allObjects = function() return {} end
    local fresh = World.new(cart)
    all, blockMap = {}, {}
    local perMap = {}
    for cz = 0, TALL - 1 do
      for cx = 0, WIDE - 1 do
        local c = W:cell(OUT, cx * SIDE, cz * SIDE)
        if c then
          local id = blockId(cx, cz)
          all[id] = { id = id, map = c.map, cx = cx, cz = cz, x0 = cx * SIDE, z0 = cz * SIDE, w = SIDE, h = SIDE, warps = {}, objects = {},
                      stands = {} }
          blockMap[cz * WIDE + cx] = id
          perMap[c.map] = true
        end
      end
      breathe()
    end
    for n, row in pairs(Maps) do
      if type(n) == "number" and row.matrix ~= 0 and not SKIP[n] and W:renderCell(n, 0, 0) then
        local m = W.matrices[row.matrix]
        local id = "M" .. n
        all[id] = { id = id, map = n, x0 = 0, z0 = 0, w = m.width * SIDE, h = m.height * SIDE, warps = {}, objects = {}, stands = {} }
        perMap[n] = true
        breathe()
      end
    end
    for n in pairs(perMap) do
      breathe()
      local okW, warps = pcall(W.warps, W, n)
      for _, w in ipairs(okW and warps or {}) do
        local id, x, y = R.unit(n, w.x, w.z)
        if id then
          local def = all[id]
          def.warps[#def.warps + 1] = { x = x, y = y, map = n, gx = w.x, gz = w.z, to = w.map, anchor = w.anchor }
        end
      end
      local okO, list = pcall(fresh.allObjects, fresh, n)
      for _, o in ipairs(okO and list or {}) do
        local g = (o.sprite == TREE and G.CUT) or (o.sprite == ROCK and G.SMASH) or (o.sprite == BOULDER and G.STRENGTH)
          or STANDS[o.flag]
        if g then
          local id, x, y = R.unit(n, o.x, o.z)
          if id then stand(id, x, y, g.bit) end
        end
      end
      for _, q in ipairs(SQUARES[n] or {}) do
        for dy = 0, q[4] - 1 do
          for dx = 0, q[3] - 1 do
            local id, x, y = R.unit(n, q[1] + dx, q[2] + dy)
            if id then stand(id, x, y, q[5].bit) end
          end
        end
      end
    end
    whole = true
    return true
  end

  function R.unit(n, x, z)
    x, z = floor(tonumber(x) or 0), floor(tonumber(z) or 0)
    local row = Maps and Maps[n]
    if not row then return nil end
    if row.matrix ~= 0 then
      local def = all and all["M" .. n]
      if def then return def.id, x, z end
      return nil
    end
    local id = blockMap and blockMap[floor(z / SIDE) * WIDE + floor(x / SIDE)]
    if id then return id, x % SIDE, z % SIDE end
  end
  function R.mapOf(id) return all and all[id] and all[id].map or nil end
  function R.origin(id)
    local d = all and all[id]
    if d and d.cx then return d.x0, d.z0 end
  end

  function R.maps() return open() and all or nil end
  function R.ready()
    local ok, yes = pcall(open)
    if not ok then ofCart = nil end
    return ok and yes == true
  end
  -- (the squares and heights read so far; the list of maps stays)
  function R.forget()
    if W then W.terrain, W.permissions = {}, {} end
  end

  -- ------- a map's squares

  -- (one square's lowest and highest floor)
  local function floorsAt(map, x, z)
    local lo = W:height(map, x, z, -0x10000)
    local hi = W:height(map, x, z, 0x10000)
    if hi - lo < FLOORS then hi = lo end
    return lo, hi
  end

  -- (how the player goes on from a square, as graph.lua's own move: the square, the floor -- 0 the lower, 1 the upper --
  -- or SURF, the steps)
  local function move(rec, i, e, dir, allowSurf)
    local w = rec.w
    local x = i % w
    local y = (i - x) / w
    local nx, ny = x + DX[dir], y + DY[dir]
    if nx < 0 or ny < 0 or nx >= w or ny >= rec.h then return nil end
    local j = ny * w + nx
    local surf = e == SURF
    local cls = rec.cls
    local led = rec.ledge[j]
    if led and led == HOP[dir] then
      if surf then return nil end
      nx, ny = nx + DX[dir], ny + DY[dir]
      if nx < 0 or ny < 0 or nx >= w or ny >= rec.h then return nil end
      local k = ny * w + nx
      if cls[k] == LAND or cls[k] == WARP then return k, 0, 2 end
      return nil
    end
    local c = cls[j]
    if c == WALL or c == LEDGE then return nil end
    local b = rec.block[i]
    if b and floor(b / LEAVE[dir]) % 2 == 1 then return nil end
    -- (two floors on either square: the one it goes on at)
    local te = 0
    local fi, fj = rec.floors[i], rec.floors[j]
    if (fi or fj) and not rec.free[i] and not rec.free[j] then
      local from
      if fi then
        from = (surf and (rec.over[i] == BEHIND and fi[2] or fi[1])) or fi[e + 1] or fi[1]
      else
        from = rec.near[i]
      end
      if fj then
        te = abs(fj[2] - from) < abs(fj[1] - from) and 1 or 0
        if abs(fj[te + 1] - from) >= CLIFF then return nil end
      elseif abs((rec.near[j] or from) - from) >= CLIFF then
        return nil
      end
    end
    if c == WARP then
      if surf and rec.door[j] then return nil end
      return j, te, 1
    end
    local over = rec.over[j]
    if over then
      -- (a bridge over water, the path behind a waterfall: ground on one floor, water on the other)
      local wet = (over == BRIDGE) == (te == 0)
      if not wet then return j, te, 1 end
      if surf or (allowSurf and not rec.over[i]) then return j, SURF, 1 end
      return nil
    end
    if c == WATER then
      if surf or (allowSurf and not rec.over[i]) then return j, SURF, 1 end
      return nil
    end
    if rec.ice[j] then
      local extra = 0
      while rec.ice[j] and extra < 64 do
        local kx, ky = nx + DX[dir], ny + DY[dir]
        if kx < 0 or ky < 0 or kx >= w or ky >= rec.h then break end
        local k = ky * w + kx
        local bj = rec.block[j]
        if bj and floor(bj / LEAVE[dir]) % 2 == 1 then break end
        if (cls[k] ~= LAND and cls[k] ~= WARP) or rec.obst[k] then break end
        j, nx, ny, extra = k, kx, ky, extra + 1
        if cls[k] == WARP then break end
      end
      return j, 0, 1 + extra
    end
    return j, te, 1
  end

  local lows, highs, kinds = {}, {}, {}      -- (this map's, used again for the next)
  function R.build(id, def)
    local w, h, map = def.w, def.h, def.map
    local x0, z0 = def.x0, def.z0
    local rec = { id = id, def = def, w = w, h = h, cls = {}, elev = {}, ledge = {}, wall = {}, warp = {}, obst = {}, block = {},
                  floors = {}, near = {}, over = {}, free = {}, ice = {}, door = {}, out = {}, move = move }
    local cls, elev, obst, block = rec.cls, rec.elev, rec.obst, rec.block
    -- (a block's row and square go by its own map: the rest of the matrix answers for its neighbours as well)
    local wetOrHard = false
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local i = y * w + x
        local a = tileOf(map, x0 + x, z0 + y)
        local k = a and a % 256 or -1
        local shut = not a or a >= CLOSED
        local c = WALL
        kinds[i] = k
        if a then
          if k == WHIRL then
            c, obst[i] = WATER, G.WHIRL.bit
          elseif k == FALL then
            c, obst[i], rec.free[i] = WATER, G.FALL.bit, true
          elseif k == WALL_V or k == WALL_H then
            c, obst[i], rec.free[i] = LAND, G.CLIMB.bit, true
          elseif JUMP[k] then
            rec.ledge[i] = JUMP[k]
            c = shut and LEDGE or LAND
          elseif not shut and k ~= MAGMA then
            if k == BRIDGE or k == BEHIND then
              c, rec.over[i] = LAND, k
            else
              c = WATERS[k] and WATER or LAND
            end
            if k == ICE then rec.ice[i] = true end
          end
        end
        cls[i], elev[i] = c, 0
        if c == WATER or obst[i] then wetOrHard = true end
      end
      if y % 4 == 3 then breathe() end
    end
    -- (the warps that fire: a door, a cave's mouth, stairs, a mat on the way out)
    for wi, wp in ipairs(def.warps) do
      local x, y = wp.x, wp.y
      if x >= 0 and y >= 0 and x < w and y < h then
        local i = y * w + x
        local k = kinds[i]
        if (ENTERS[k] or (DEPARTS[k] and cls[i] ~= WALL)) and wp.anchor ~= ANY_WARP and Maps[wp.to] then
          if cls[i] ~= WARP then rec.warp[i] = wi end
          cls[i] = WARP
          if ENTERS[k] then rec.door[i] = true else rec.out[i] = DEPARTS[k] end
        end
        R.place(wp, def)
      end
    end
    -- (the heights of every square that can be stood on, two floors where they lie over each other)
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local i = y * w + x
        lows[i], highs[i] = nil, nil
        if cls[i] ~= WALL and cls[i] ~= LEDGE then
          local lo, hi = floorsAt(map, x0 + x, z0 + y)
          lows[i], highs[i] = lo, hi
          if hi ~= lo then rec.floors[i] = { lo, hi } end
          -- (a bridge's deck with nothing under it is no ground, as in the game)
          if rec.over[i] == BRIDGE and hi == lo then rec.over[i], cls[i] = nil, WATER end
          if rec.over[i] == BEHIND and hi == lo then rec.over[i] = nil end
          if rec.over[i] == BRIDGE then elev[i] = 1 end
          if cls[i] == WATER then wetOrHard = true end
        end
      end
      if y % 4 == 3 then breathe() end
    end
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local i = y * w + x
        if lows[i] then
          local m = 0
          local two = rec.floors[i] ~= nil
          for d = 1, 4 do
            local nx, ny = x + DX[d], y + DY[d]
            if nx >= 0 and ny >= 0 and nx < w and ny < h then
              local j = ny * w + nx
              if lows[j] and not rec.ledge[j] or lows[j] and rec.ledge[j] ~= HOP[d] then
                local a, b = kinds[i], kinds[j]
                local shut = LEAVING[d][a] or ENTERING[d][b]
                if not shut then
                  if a == WALL_V or b == WALL_V then shut = d > 2
                  elseif a == WALL_H or b == WALL_H then shut = d < 3
                  elseif (a == FALL or b == FALL) and d < 3 then shut = false
                  elseif rec.floors[j] or two then
                    if not two then rec.near[i] = lows[i] end
                    if not rec.floors[j] then rec.near[j] = lows[j] end
                    -- (beside a fall or a climb's foot, on its side)
                    if rec.free[i] or rec.free[j] then shut = abs(lows[j] - lows[i]) >= CLIFF end
                  else
                    shut = abs(lows[j] - lows[i]) >= CLIFF
                  end
                end
                if shut then m = m + LEAVE[d] end
              end
            end
          end
          if m ~= 0 then block[i] = m end
        end
      end
      if y % 4 == 3 then breathe() end
    end
    -- (who and what stands on it)
    for _, o in ipairs(def.objects) do
      local x, y = o[1], o[2]
      if x >= 0 and y >= 0 and x < w and y < h then
        local i = y * w + x
        if cls[i] == LAND or cls[i] == WARP then
          obst[i] = o[3]
          wetOrHard = true
        end
      end
    end
    -- (no water and nothing in the way: each way through it is one walk, not four)
    rec.plain = not wetOrHard
    return rec
  end

  function R.floorAt(id, x, y, height)
    local rec = Gw.tiles(id)
    local f = rec and rec.floors[y * rec.w + x]
    if not (f and tonumber(height)) then return nil end
    return abs(f[2] - height) < abs(f[1] - height) and 1 or 0
  end

  -- ------- which maps, and how they join

  function R.included(_, def)
    if def.cx then return true end
    local first
    for _, w in ipairs(def.warps) do
      if w.anchor ~= ANY_WARP and Maps[w.to] then
        local k = w.to * 1024 + w.anchor
        if first == nil then first = k elseif k ~= first then return true end
      end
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
  -- (a step over a block's edge, asked of the game itself; the fourth: only by starting to surf, or
  -- coming ashore; the fifth: what stands on the square)
  local state = {}
  function R.landing(c, x, y)
    local def = c.from
    local gx, gz = def.x0 + x, def.z0 + y
    local a = tileOf(def.map, gx, gz)
    if not a then return nil end
    local k = a % 256
    local wet = WATERS[k] == true
    local lo, hi = floorsAt(def.map, gx, gz)
    state.y, state.travel = (k == BRIDGE) and hi or lo, wet and "surf" or nil
    local step = W:step(def.map, gx, gz, WAY[c.dir], true, nil, state)
    local over = false
    if not step and not wet then
      state.travel = nil
      step = W:canSurf(def.map, gx, gz, WAY[c.dir], state.y)
      over = step ~= nil
    end
    if not step or step.warp or step.play then return nil end
    local id, lx, ly = R.unit(step.map, step.x, step.z)
    if id ~= c.map then return nil end
    if step.land then over = true end
    return lx, ly, wet and WATER or LAND, over, all[id].stands[ly * SIDE + lx]
  end

  -- (where coming in by a warp puts a player down: its own square, or the one in front of a door)
  function R.landingOf(wp)
    local a = tileOf(wp.map, wp.gx, wp.gz)
    if not a then return nil end
    local k = a % 256
    local d = ARRIVES[k]
    if k == ESCALATOR then
      local side = tileOf(wp.map, wp.gx + 1, wp.gz)
      d = side and side < CLOSED and not WATERS[side % 256] and 4 or 3
    end
    if not d or STAYS[k] then return wp.gx, wp.gz end
    return wp.gx + DX[d], wp.gz + DY[d]
  end
  -- (that, on the warp's own graph map: wp.ax, wp.ay)
  function R.place(wp, def)
    local lx, lz = R.landingOf(wp)
    if not lx then return end
    lx, lz = lx - def.x0, lz - def.z0
    if lx >= 0 and lz >= 0 and lx < def.w and lz < def.h then wp.ax, wp.ay = lx, lz end
  end
  function R.destOf(wp)
    if wp.anchor == ANY_WARP or not Maps[wp.to] then return nil end
    local ok, warps = pcall(W.warps, W, wp.to)
    local t = ok and warps[wp.anchor + 1]
    if not t then return nil end
    local lx, lz = R.landingOf({ map = wp.to, gx = t.x, gz = t.z })
    if not lx then return nil end
    return R.unit(wp.to, lx, lz)
  end

  function R.links(ids)
    local here, out = {}, {}
    for _, id in ipairs(ids) do here[id] = true end
    for _, r in ipairs(RIDES) do
      if here[r[1]] and here[r[2]] then out[#out + 1] = { a = r[1], b = r[2], cost = r[3], gate = r[4].bit } end
    end
    return out
  end

  function R.fingerprint(defs)
    local n, warps, objs = 0, 0, 0
    for _, d in pairs(defs) do n, warps, objs = n + 1, warps + #d.warps, objs + #d.objects end
    return ("g4.3|%d:%d:%d"):format(n, warps, objs)
  end

  return R
end
