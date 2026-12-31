-- The GPS on Black / White: the walk graph (src/gps/graph.lua over src/gps/read5.lua's land blocks and rooms), the waypoint's
-- route and the field's arrow, for the shared map window (env.gps) as on the other games.
--
--   Gps = gps(H, Gd, deps)   deps: graph, route, arrow, reader (the makers) ; K ; save ; cache ; gameId() ; version ;
--                            engine ; on() -> the arrow's setting ; notify(kind, data) ; log
--   Gps.env -> what the map window asks (env.gps) ; Gps.step(free) (each frame) ; Gps.load() (a save's) ; Gps.draw(G, vp, free, t)
--   Gps.region(region) -> the region, its land blocks known to the route (region.world.byId / maps)

local floor, max, min = math.floor, math.max, math.min
local SIDE, UNIT = 32, 16
local AFTER = 6                    -- (seconds into play before the graph is read or built)
local CENTER = 211                 -- (the area every Pokemon Center is made in)
-- a field move's number (no Badge goes with it here)
local MOVES = { CUT = 15, SURF = 57, STRENGTH = 70, WATERFALL = 127 }

return function(H, Gd, deps)
  local engine = H.engine
  local Gps = {}
  local function game() return H.game() end
  local function player()
    local g = game()
    return g and type(g.player) == "table" and g.player or nil
  end
  local graph = deps.graph(engine, { reader = deps.reader, cart = function() return Gd.cart() end, player = player, cache = deps.cache,
    gameId = deps.gameId, version = deps.version, engine = deps.engine, log = deps.log })
  local R = graph.reader
  Gps.graph = graph

  -- where the player is, as the graph has it (the floor they're on, over a log or a walkway)
  local function where()
    local p = player()
    if not (p and R.maps()) then return nil end
    local id, x, y = R.unit(p.map, p.x, p.y, p.rail or nil)
    if not id then return nil end
    return id, x, y, p.services ~= nil and p.services.surf == p.map, p
  end
  function graph.standing(rec, i)
    local p = player()
    if not (p and p.upper) then return nil end
    local id, x, y = R.unit(p.map, p.x, p.y)
    if id == rec.id and y * rec.w + x == i then return 1 end
  end

  -- what the player can use, or pass
  local function can(p, key, h)
    local mv = MOVES[key]
    if mv then
      local Srv = engine("src.core.game5.Services")
      return Srv ~= nil and Srv.user(p, mv) ~= nil
    end
    if key == "BADGES" then
      local n = 0
      for _, on in pairs(type(p.badges) == "table" and p.badges or {}) do if on then n = n + 1 end end
      return n >= h.count
    elseif key == "FLAG" then
      return type(p.flags) == "table" and p.flags[h.flag] == true
    elseif key == "VAR" then
      return not h.shut[tonumber(type(p.vars) == "table" and p.vars[h.var]) or 0]
    end
    return false
  end
  Gps.can = can

  local route = deps.route(engine, {
    graph = graph, save = deps.save, session = player, log = deps.log, where = where, can = can,
    -- (anywhere in a town: its houses and its streets are its own)
    inSection = function(id, sec)
      local zone = R.zoneOf(id)
      return zone ~= nil and (sec == "u" .. zone or sec == "u" .. tostring(R.parentOf(zone)))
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
      if def.cx then
        local m = { id = id, x = def.x0, y = def.z0, w = SIDE, h = SIDE }
        W.byId[id], W.maps[#W.maps + 1] = m, m
      end
    end
    return region
  end
  -- (a town's spot: in front of its Pokemon Center, or of any door -- its middle can be a roof)
  local function doorOf(zone)
    local best, first
    for id, def in pairs(R.maps() or {}) do
      if def.zone == zone then
        for i, w in ipairs(def.warps) do
          R.place(w, def)
          if w.ax and R.destOf(w) then
            local key = (def.z0 + w.y) * 4096 + def.x0 + w.x + i / 4096
            if R.areaOf(w.to) == CENTER and (not best or key < best[4]) then best = { id, w.ax, w.ay, key } end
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
      if p.x == wx and p.z == wz and (p.kind == "town" or R.maps() and R.maps()["Z" .. p.sym]) then
        local d = doorOf(p.sym)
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
  local from, lastMap, lastX, lastY, lastRail
  local function now() return love and love.timer and love.timer.getTime() or os.clock() end
  function Gps.step(free)
    -- (another season opens and shuts ways)
    if R.stale() and not graph.building() then
      R.renew()
      graph.reset()
      route.renew()
      lastMap = nil
    end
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
    if p.map == lastMap and p.x == lastX and p.y == lastY and p.rail == lastRail then return end
    if p.map ~= lastMap then route.refresh() end
    lastMap, lastX, lastY, lastRail = p.map, p.x, p.y, p.rail
    local id, x, y = where()
    if id then route.step(id, x, y) else route.target.on = false end
  end
  function Gps.load()
    lastMap = nil
    route.load()
    if route.dest() and R.maps() and not R.maps()[route.dest().map] then route.clear() end
  end

  -- ------- the arrow: the field drawn in perspective, the engine's own projection onto the window
  local vx, vy, vs = 0, 0, 0
  local function place(g, px, py, id)
    local Rt = engine("src.core.game5.field.Route")
    if not Rt then return nil end
    -- (the middle of a square: the engine counts from there)
    local x, y, rail = R.square(id, px / UNIT - 0.5, py / UNIT - 0.5)
    if not x then return nil end
    local ok, sx, sy, size = pcall(Rt.project, g, x, y, 0, rail)
    if not (ok and sx) then return nil end
    return vx + sx * 2 * vs, vy + sy * 2 * vs, (tonumber(size) or 1) * 2 * vs
  end
  -- (a curved street's camera is made again at each question: the two squares asked about are kept while nothing moves,
  -- for a moment, and for the one step of a walk)
  local KEEP = 0.2
  local kept, turn = { {}, {} }, 1
  local function project(px, py, id)
    local g = game()
    if not (R.curved(id)) then return place(g, px, py, id) end
    local m, t = g.motion, now()
    local e = m and m.elapsed or -1
    local p = g.player
    for k = 1, 2 do
      local q = kept[k]
      if q.id == id and q.px == px and q.py == py and q.e == e and q.x == p.x and q.y == p.y and q.rail == p.rail and q.vs == vs
        and t - q.at < KEEP and t >= q.at then return q.sx, q.sy, q.size end
    end
    local q = kept[turn]
    turn = 3 - turn
    q.id, q.px, q.py, q.e, q.x, q.y, q.rail, q.vs, q.at = id, px, py, e, p.x, p.y, p.rail, vs, t
    q.sx, q.sy, q.size = place(g, px, py, id)
    return q.sx, q.sy, q.size
  end
  Gps.arrow = deps.arrow and deps.arrow({
    K = deps.K, route = route, on = deps.on,
    player = function(vp)
      local g, p = game(), player()
      if not (g and p and g.background == "field" and not g.stage and not g.cover) then return nil end
      vx, vy, vs = tonumber(vp.gameX) or 0, tonumber(vp.gameY) or 0, (tonumber(vp.gameWidth) or 512) / 512
      local id, x, y = R.unit(p.map, p.x, p.y, p.rail or nil)
      if not id then return nil end
      -- (between two squares: as far as the step has got)
      local m = g.motion
      if m and not p.rail and tonumber(m.elapsed) and (tonumber(m.duration) or 0) > 0 then
        local k = 1 - max(0, min(1, m.elapsed / m.duration))
        x, y = x + (tonumber(m.x) or 0) * k, y + (tonumber(m.y) or 0) * k
      end
      return x * UNIT, y * UNIT, id
    end,
    project = project,
    -- (a curved street's squares lie in rows of their own: the way there is the one on the picture)
    aim = function(px, py, t, dx, dy)
      if not R.curved(t.map) then return dx, dy end
      local ax, ay = project(px + 8, py + 8, t.map)
      local bx, by = project(t.x * UNIT + 8, t.y * UNIT + 8, t.map)
      if ax and bx then return bx - ax, by - ay end
      local wx, wy = R.world(t.map, px / UNIT, py / UNIT)
      local tx, ty = R.world(t.map, t.x, t.y)
      if wx and tx then return tx - wx, ty - wy end
      return dx, dy
    end,
  }) or nil
  function Gps.draw(G, vp, free, t)
    if Gps.arrow and graph.ready() then Gps.arrow.draw(G, vp, free, t) end
  end
  return Gps
end
