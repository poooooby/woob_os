-- The GPS on HeartGold / SoulSilver: the walk graph (src/gps/graph.lua over src/gps/read4.lua's land blocks and rooms), the
-- waypoint's route and the field's arrow, for the shared map window (env.gps) as on the other games.
--
--   Gps = gps(H, Gd, deps)   deps: graph, route, arrow, reader (the makers) ; map (src/gen4/map3d.lua's model) ; K ; save ;
--                            cache ; gameId() ; version ; engine ; on() -> the arrow's setting ; notify(kind, data) ; log
--   Gps.env -> what the map window asks (env.gps) ; Gps.step(free) (each frame) ; Gps.load() (a save's) ; Gps.draw(G, vp, free, t)
--   Gps.region(region) -> the region, its land blocks known to the route (region.world.byId / maps)

local floor, max, min = math.floor, math.max, math.min
local SIDE, UNIT = 32, 16
local AFTER = 6                    -- (seconds into play before the graph is read or built)
-- a field move's number and the Badge it needs
local MOVES = { CUT = { 15, 1 }, SURF = { 57, 3 }, STRENGTH = { 70, 2 }, ROCK_SMASH = { 249, 0 }, WHIRLPOOL = { 250, 6 },
                WATERFALL = { 127, 7 }, ROCK_CLIMB = { 431, 15 } }

return function(H, Gd, deps)
  local engine = H.engine
  local Gps = {}
  local function game() return H.game() end
  local function player()
    local g = game()
    return g and type(g.player) == "table" and g.player or nil
  end
  local graph = deps.graph(engine, { reader = deps.reader, cart = function() return Gd.cart() end, cache = deps.cache,
    gameId = deps.gameId, version = deps.version, engine = deps.engine, log = deps.log })
  local R = graph.reader
  Gps.graph = graph

  -- where the player is, as the graph has it (the floor they're on, where two lie over each other)
  local function where()
    local p = player()
    if not (p and R.maps()) then return nil end
    local id, x, y = R.unit(p.map, p.x, p.z)
    if not id then return nil end
    return id, x, y, p.travel == "surf", p
  end
  function graph.standing(rec, i)
    local p = player()
    if not p then return nil end
    local id, x, y = R.unit(p.map, p.x, p.z)
    if id ~= rec.id or y * rec.w + x ~= i then return nil end
    return R.floorAt(id, x, y, p.y)
  end

  -- what the player can use, or pass
  local function badge(p, n) return type(p.badgeSet) == "table" and p.badgeSet[tostring(n)] == true end
  local function knows(p, move)
    for _, m in ipairs(p.party or {}) do
      if not Gd.isEgg(m) then
        for _, k in ipairs(m.moves or {}) do if tonumber(k) == move then return true end end
      end
    end
    return false
  end
  local function can(p, key, h)
    local mv = MOVES[key]
    if mv then return badge(p, mv[2]) and knows(p, mv[1]) end
    if key == "ITEM" then
      local ok, n = pcall(Gd.inventory().count, p, h.item)
      return ok and (tonumber(n) or 0) > 0
    elseif key == "BADGES" then
      local n = 0
      for _, on in pairs(type(p.badgeSet) == "table" and p.badgeSet or {}) do if on == true then n = n + 1 end end
      return n >= h.count
    elseif key == "FLAG" then
      -- (whoever stands in the way, by the game's own rule of who is there)
      local g = game()
      local ok, there = pcall(g.world.objects, g.world, h.map)
      if not ok then return false end
      for _, o in ipairs(there) do if o.flag == h.flag then return false end end
      return true
    end
    return false
  end
  Gps.can = can

  local route = deps.route(engine, {
    graph = graph, save = deps.save, session = player, log = deps.log, where = where, can = can,
    inSection = function(id, sec)
      local n = R.mapOf(id)
      local Maps = engine("src.core.game4.Maps")
      local row = n and Maps and Maps.all[n]
      return row ~= nil and "s" .. tostring(row.section) == sec
    end,
    notify = function(kind, data) if deps.notify then deps.notify(kind, data) end end,
  })
  Gps.route = route

  -- ------- the map window's side: the region's land blocks, where the route's line is placed
  function Gps.region(region)
    local W = region and region.world
    if not W or W.byId or not R.maps() then return region end
    W.byId, W.maps = {}, {}
    for id, def in pairs(R.maps()) do
      if def.cx and def.x0 / UNIT >= region.x0 and def.x0 / UNIT < region.x0 + region.w then
        local m = { id = id, x = def.x0, y = def.z0, w = SIDE, h = SIDE }
        W.byId[id], W.maps[#W.maps + 1] = m, m
      end
    end
    return region
  end
  -- (a town's spot: in front of its Pokemon Center, or of any door -- its middle can be a roof or a pond)
  local function doorOf(place)
    local best, first
    for id, def in pairs(R.maps() or {}) do
      if def.cx and place.maps[def.map] then
        for _, w in ipairs(def.warps) do
          if not w.ax then R.place(w, def) end
          if w.ax then
            local key = w.gz * 4096 + w.gx
            if deps.center and deps.center(w.to) and (not best or key < best[4]) then best = { id, w.ax, w.ay, key } end
            if not first or key < first[4] then first = { id, w.ax, w.ay, key } end
          end
        end
      end
    end
    return best or first
  end
  local function spotAt(region, wx, wz)
    Gps.region(region)
    for _, p in ipairs(region and region.places or {}) do
      if p.kind == "town" and p.x == wx and p.z == wz then
        local d = doorOf(p)
        if d then return d[1], d[2], d[3] end
      end
    end
    return route.spotAt(region, wx, wz)
  end

  Gps.env = {
    ready = graph.ready,
    work = function(budget)
      graph.prepare()
      graph.step(budget)
    end,
    set = route.set, clear = route.clear, dest = route.dest, spotAt = spotAt,
    line = function(region) return route.line(Gps.region(region)) end,
    needs = function() return route.needs end, hms = function() return route.HMS end,
  }

  -- ------- each frame
  local from, lastMap, lastX, lastZ
  local function now() return love and love.timer and love.timer.getTime() or os.clock() end
  function Gps.step(free)
    if not graph.ready() then
      if not free then return end
      from = from or now() + AFTER
      if now() >= from then
        graph.prepare()
        graph.step(0.003)
      end
      return
    end
    local p = player()
    if not (p and route.dest()) then
      lastMap = nil
      return
    end
    if p.map == lastMap and p.x == lastX and p.z == lastZ then return end
    if p.map ~= lastMap then route.refresh() end
    lastMap, lastX, lastZ = p.map, p.x, p.z
    local id, x, y = where()
    if id then route.step(id, x, y) else route.target.on = false end
  end
  function Gps.load()
    lastMap = nil
    route.load()
    if route.dest() and R.maps() and not R.maps()[route.dest().map] then route.clear() end
  end

  -- ------- the arrow: the field drawn in perspective, the scene's own projection onto the window
  local function onWindow(g, x, y, z)
    local Pf = engine("src.core.game4.Preferences")
    local sx, sy, size = g.scene:project(x, y, z)
    if not (sx and Pf) then return nil end
    local left, top, scale = Pf.field(g.dualScreen)
    return left + sx * scale, top + sy * scale, size * scale
  end
  Gps.arrow = deps.arrow and deps.arrow({
    K = deps.K, route = route, on = deps.on,
    player = function()
      local g, p = game(), player()
      if not (g and p and g.scene and g.scene.view and not g.scene.shot) then return nil end
      local id = R.unit(p.map, p.x, p.z)
      if not id then return nil end
      local ox, oz = R.origin(id)
      local x, z = p.x, p.z
      -- (between two squares: as far as the step has got)
      local m = g.motion
      if m and m.dest and not m.dest.warp and tonumber(m.elapsed) and (tonumber(m.duration) or 0) > 0 then
        local k = max(0, min(1, m.elapsed / m.duration))
        x, z = x + (m.dest.x - x) * k, z + (m.dest.z - z) * k
      end
      return (x - (ox or 0)) * UNIT, (z - (oz or 0)) * UNIT, id
    end,
    project = function(px, py, id)
      local g = game()
      local ox, oz = R.origin(id)
      local ground = g.scene.view.ground or 0
      return onWindow(g, px + (ox or 0) * UNIT, ground, py + (oz or 0) * UNIT)
    end,
  }) or nil
  function Gps.draw(G, vp, free, t)
    if Gps.arrow and graph.ready() then Gps.arrow.draw(G, vp, free, t) end
  end
  return Gps
end
