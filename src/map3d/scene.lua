-- The 3D map's window: the region (src/map3d/model.lua) drawn by src/map3d/render.lua, a camera
-- that tilts, turns and zooms, and over it the places' pins, the player's beacon and the chosen
-- place's card (its name, visited or not, its weather, Center / Mart, the Gym and its badge, Fly), on
-- Ruby / Sapphire / Emerald the everyday weather where the game puts it (quiet: rain, ash, sand, fog,
-- an overcast), and on Emerald the storm over wherever Kyogre or Groudon is rumoured to be. The same window
-- in every host: the desktop's and WoobPad's Map app, and the game's own Town Map / Fly screen
-- (src/townmap.lua).
--   buttons  the D-pad moves a cursor freely over the land (the way the camera faces; let go right by a
--            town or a landmark and it glides onto it), L / R (or the right stick) turn, the right stick
--            tilts, A the spot's menu (Fly there, Set Waypoint / Clear Waypoint, Place Marker / Remove
--            Marker), START zooms (the region, nearer, near, a close-up of the place; the Town Map's START
--            the classic map, its zoom in the menu), SELECT the flat map (the game's own picture, north up;
--            there L / R change the region), the region's chip the next region (Sevii's), B back
--   touch    drag turns and tilts, two fingers (or the wheel) zoom, a tap on the land moves the cursor
--            there and opens its menu, a tap picks a place (again: its menu) or a marker, the card's Fly
--            button, the region's chip, the "you" chip back to the player, the compass north up
--   the GPS  (env.gps, FireRed / LeafGreen / Ruby / Sapphire / Emerald, Gold / Silver / Crystal, HeartGold / SoulSilver:
--            src/gps/route.lua) a waypoint's line along the walk there, glowing, the obstacles on it signed
--            (env.gps.hms(): each { bit, word }); markers (env.marks: src/marks.lua) on every game
--
--   Scene(ctx, env, opts) -> win (src/apps.lua's window contract)
--     env.map3d = { model, render, clock() -> hour, minute, fly(ctx, region, place) -> ok, reason }
--     env.gps = { ready(), work(budget), set(spec) -> status, clear(), dest(), line(region), spotAt(region, x, z),
--                 needs(), hms() }
--     env.marks = src/marks.lua's Mk
--     opts = { mode = "app" | "fly" | "town", pick(region, place) (Fly mode), classic() (the Town Map's
--              START), footer (units kept clear at the foot: the Town Map's hints) }
--   win.glass(b, rad, a, tint): the overlays' frosted glass, for the host's own pieces

local floor, max, min, abs, sqrt, pi, exp = math.floor, math.max, math.min, math.abs, math.sqrt, math.pi, math.exp

-- hit args
local A_REGION, A_ME, A_FLY, A_NORTH, A_FLAT, A_PLACE = 1001, 1002, 1003, 1004, 1005, 2000
local A_GROUND, A_MENU, A_PICK, A_MARK = 1006, 3000, 3100, 4000
local A_OBJ = 1007
local STICK_DEAD = 0.22    -- the right stick's dead zone
local STICK_TURN, STICK_TILT = 2.2, 1.1   -- radians a second at full tilt
local TURN = 1.7        -- radians a second, L / R held
local EASE = 7          -- the camera's catch-up (per second)
local PITCH_MIN, PITCH_MAX = 0.42, 1.38
-- the set zooms A steps through: the whole region, nearer, near (shares of the region's size), then
-- a close-up of the place itself (a town is one Town Map cell: a fixed distance, a lower angle)
local ZOOMS = 4
local CLOSE_DIST, CLOSE_PITCH = 2.4, 0.62
local MIN_DIST = 1.4                 -- the wheel and two fingers stop here (the tiles' art close)
local SNAP = 0.85       -- let go this near a town or a landmark (units): the cursor glides onto it
local LOAD_SLICE = 0.012   -- seconds a frame given to building a region while its bar shows
local GLIDE = 8         -- how fast it glides (per second): a gentle pull
local CATCH = 0.8       -- the cursor's speed over a town or a landmark (a little slower: it catches there)
local MENU_W, MENU_ROW = 66, 10   -- the spot's menu (units)
local M = 3

local HINTS = {
  flat = { { "+", "map.hint.go" }, { "L R", "map.hint.region" }, { "A", "map.hint.menu" }, { "START", "map.hint.zoom" },
           { "SELECT", "map.hint.3d" }, { "B", "hint.back" } },
  app = { { "+", "map.hint.go" }, { "L R", "map.hint.turn" }, { "A", "map.hint.menu" }, { "START", "map.hint.zoom" },
          { "SELECT", "map.hint.flat" }, { "B", "hint.back" } },
  town = { { "+", "map.hint.go" }, { "L R", "map.hint.turn" }, { "A", "map.hint.menu" }, { "SELECT", "map.hint.flat" },
           { "START", "map.classic" },
           { "B", "hint.back" } },
  menu = { { "+", "hint.choose" }, { "A", "hint.ok" }, { "B", "hint.back" } },
  loading = { { "B", "hint.back" } },
  -- (some objectives don't fit: SELECT opens their card; opened: SELECT or B closes it)
  flatMore = { { "+", "map.hint.go" }, { "L R", "map.hint.region" }, { "A", "map.hint.menu" }, { "START", "map.hint.zoom" },
               { "SELECT", "map.hint.objMore" }, { "B", "hint.back" } },
  appMore = { { "+", "map.hint.go" }, { "L R", "map.hint.turn" }, { "A", "map.hint.menu" }, { "START", "map.hint.zoom" },
              { "SELECT", "map.hint.objMore" }, { "B", "hint.back" } },
  townMore = { { "+", "map.hint.go" }, { "L R", "map.hint.turn" }, { "A", "map.hint.menu" }, { "SELECT", "map.hint.objMore" },
               { "START", "map.classic" }, { "B", "hint.back" } },
  objOpen = { { "+", "map.hint.go" }, { "SELECT", "map.hint.objLess" }, { "B", "map.hint.objLess" } },
}
-- the spot's menu's rows and their words; the markers' kinds, their colours and words
local ROW_WORD = { fly = "map.fly", waypoint = "map.menu.waypoint", clear = "map.menu.clearWaypoint",
                   mark = "map.menu.mark", unmark = "map.menu.unmark", zoom = "map.hint.zoom" }
local MARK_KINDS = { "flag", "star", "berry", "ball" }
-- the obstacles a route can need that the player can't pass yet (src/gps/graph.lua's masks) and their words:
-- the GPS's own list (env.gps.hms), else Gen 3's three HMs
local HM_WORDS = { { bit = 1, word = "map.hm.cut" }, { bit = 2, word = "map.hm.smash" },
                   { bit = 4, word = "map.hm.strength" } }
local MARK_WORD = { flag = "map.mark.flag", star = "map.mark.star", berry = "map.mark.berry", ball = "map.mark.ball" }
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env, opts)
  opts = opts or {}
  local K, T = env.K, env.T or NO_T
  local UI = K.UI
  local Mdl, Rd = env.map3d.model, env.map3d.render
  local mode = opts.mode or "app"
  local W = { title = mode == "fly" and T("map.flyTitle") or T("app.map") }
  local function session() return ctx.session or (env.session and env.session()) end
  -- (the mod's options: the camera's turn and tilt inverted -> -1 or 1 each)
  local function invert()
    local f = env.map3d.invert
    if not f then return 1, 1 end
    local ok, x, y = pcall(f)
    if not ok then return 1, 1 end
    return x and -1 or 1, y and -1 or 1
  end
  local function se(name) if env.se then pcall(env.se, name) end end

  local st = {
    regions = {}, ri = 1, region = nil, nav = {}, sel = 0, player = nil, playerPlace = nil,
    cx = 0, cz = 0, here = nil, snapTo = nil, dirX = 0, dirY = 0, moving = false, flat = false,
    stickX = 0, stickY = 0,
    cam = { x = 0, y = 0, z = 0, yaw = 0.35, pitch = 0.95, dist = 14 },
    goal = { x = 0, y = 0, z = 0, yaw = 0.35, pitch = 0.95, dist = 14 },
    zoom = 2, cardLift = 0, turn = 0, lastT = nil, liveAt = -10, hour = 12, minute = 0, toast = nil,
    touch = {}, nTouch = 0, rect = { x = 0, y = 0, w = 1, h = 1 }, flyMon = nil, flyWhy = nil, three = false,
    storm = { on = false, kind = nil, place = nil, x = 0, z = 0, tx = 0, tz = 0, grow = 0 },
    wx = {}, wxBy = {}, wxRegion = nil,
    sky = { meteor = false },
    problem = nil, problemLines = nil, problemAt = nil,
    -- (the spot's menu: { x, z, place, mark, rows, n, sel, pick, pickSel }; the cursor's and markers' places
    -- on the screen last frame; the route's line and its heights; a waypoint waiting for the routes)
    menu = nil, curX = nil, curY = nil, nearMark = nil, line = nil, lineKey = nil, lineY = {}, lineSX = {}, lineSY = {},
    finding = nil,
  }
  W.state = st

  -- ------- the regions and the places

  -- (the world built to scale is wider for its towns than the Town Map's: its middle zooms come in
  -- nearer, a few towns, then one's neighbourhood)
  local function zoomDist(z)
    local r = st.region
    local size = r and max(r.w, r.h) or 24
    local world = r and r.world
    if z == 1 then
      -- (a region much wider than it's tall: nearer in a wide window, the whole of it still in view)
      if r and r.native then return size * max(0.72, min(1.6, 1.45 * st.rect.h / max(1, st.rect.w))) end
      return size * (world and 1.05 or 1.25)
    end
    if z == 2 then return world and max(12, size * 0.32) or size * 0.55 end
    if z == 3 then return world and max(5.5, size * 0.13) or size * 0.3 end
    return CLOSE_DIST
  end
  local function zoomPitch(z) return z == 1 and 1.05 or (z == 2 and 0.92 or (z == 3 and 0.78 or CLOSE_PITCH)) end

  -- the place under the cursor (a town over its landmarks; nothing over the sea)
  local function place() return st.here end
  local function regionId() local d = st.regions[st.ri]; return d and d.id end
  local function gpsHere()
    return env.gps ~= nil and st.region ~= nil and st.region.world ~= nil
  end
  -- the camera's goal: the cursor (the whole region at the widest zoom, leaning toward it)
  local function follow()
    local r, g = st.region, st.goal
    if not r then return end
    if st.zoom == 1 then
      g.x, g.z, g.y = r.x0 + r.w / 2, r.z0 + r.h / 2, 0
      g.x, g.z = g.x + (st.cx - g.x) * 0.25, g.z + (st.cz - g.z) * 0.25
    else
      g.x, g.z, g.y = st.cx, st.cz, Mdl.heightAt(r, st.cx, st.cz)
      -- (the close-up: aimed that much nearer the camera that the place sits in the middle of the view
      -- above its card, not behind it; the card's share of the view is the last frame's)
      local lift = st.zoom == ZOOMS and not st.flat and st.cardLift or 0
      if lift > 0 then
        local t, sp, cp = math.tan((Rd.FOV or 0.72) / 2), math.sin(g.pitch), math.cos(g.pitch)
        local d = lift * g.dist * t / max(0.1, sp - lift * cp * t)
        local yaw = st.cam.yaw
        g.x, g.z = g.x + math.sin(yaw) * d, g.z + math.cos(yaw) * d
      end
    end
  end
  local function aim(snap)
    local r, g = st.region, st.goal
    if not r then return end
    follow()
    g.dist, g.pitch = zoomDist(st.zoom), zoomPitch(st.zoom)
    if snap then
      local c = st.cam
      c.x, c.y, c.z, c.dist, c.pitch, c.yaw = g.x, g.y, g.z, g.dist, g.pitch, g.yaw
    end
  end

  -- (one cell, several places: a town over a landmark over a route; a cell is a unit square, or its
  -- own size in the world built to scale)
  local RANK = { town = 3, landmark = 2, route = 1 }
  local function placeAt(region, x, z)
    local best
    for _, p in ipairs(region.places) do
      for _, c in ipairs(p.cells) do
        if x >= c[1] and x < c[1] + (c[3] or 1) and z >= c[2] and z < c[2] + (c[4] or 1) then
          if not best or RANK[p.kind] > RANK[best.kind] then best = p end
        end
      end
    end
    return best
  end

  -- what's under the cursor now (its pin's index for the highlight; a sound on reaching a town)
  local function updateHere()
    local r = st.region
    local p = r and placeAt(r, st.cx, st.cz) or nil
    if p and p.shown == false then p = nil end
    if p ~= st.here then
      st.here = p
      if p and p.kind ~= "route" and st.moving then se("ui.move") end
    end
    st.sel = 0
    local want = p and (p.within or p)
    for i, q in ipairs(st.nav) do
      if q == want then st.sel = i end
    end
  end

  -- Kyogre's or Groudon's storm, from the game's own variables. It drifts across from where it was
  -- last seen; gone, it shrinks away
  local function readStorm(s)
    local sm = st.storm
    local ok, got = pcall(Mdl.storm, st.region, s)
    got = ok and got or nil
    if not got then
      sm.on = false
      return
    end
    local p = got.place
    if sm.kind ~= got.kind or sm.grow == 0 then
      local last = env.map3d.lastStorm
      if last and last.kind == got.kind then
        sm.x, sm.z, sm.grow = last.x, last.z, 1
      else
        sm.x, sm.z, sm.grow = p.x, p.z, 0
      end
      sm.kind = got.kind
    end
    sm.on, sm.place, sm.tx, sm.tz = true, p, p.x, p.z
    local mem = env.map3d.lastStorm or {}
    mem.kind, mem.x, mem.z = got.kind, p.x, p.z
    env.map3d.lastStorm = mem
  end

  -- the everyday weather: each place's, as the game has it today; a weather that comes eases in, one
  -- that goes eases out. st.wxBy: a place's weather for its card (the strongest when it has two)
  local WX_RANK = { thunder = 8, sand = 7, ash = 6, snow = 5, rain = 4, fog = 3, shade = 2, clouds = 1 }
  local function readWeather(s)
    if st.wxRegion ~= st.region then
      for i = #st.wx, 1, -1 do st.wx[i] = nil end
      st.wxRegion = st.region
    end
    for p in pairs(st.wxBy) do st.wxBy[p] = nil end
    for _, a in ipairs(st.wx) do a.on = false end
    local ok, list = pcall(Mdl.weather, st.region, s)
    if not (ok and type(list) == "table") then return end
    for _, w in ipairs(list) do
      local a
      for _, b in ipairs(st.wx) do
        if b.key == w.key then a = b end
      end
      if not a then
        a = { key = w.key, grow = 0 }
        st.wx[#st.wx + 1] = a
      end
      a.on, a.kind, a.place, a.x, a.z, a.rx, a.rz, a.y, a.y0 = true, w.kind, w.place, w.x, w.z, w.rx, w.rz, w.y, w.y0
      local had = st.wxBy[w.place]
      if not had or (WX_RANK[w.kind] or 0) > (WX_RANK[had] or 0) then st.wxBy[w.place] = w.kind end
    end
  end

  local function refreshLive()
    local s = session()
    if st.region then pcall(Mdl.live, st.region, s) end
    if st.region then readStorm(s) end
    if st.region then readWeather(s) end
    if st.region and Mdl.meteor then
      local okM, yes = pcall(Mdl.meteor, st.region, s)
      st.sky.meteor = okM and yes or false
    end
    local ok, h, m = pcall(env.map3d.clock)
    if ok and h then st.hour, st.minute = h, m or 0 end
    if mode == "app" and env.map3d.flyCheck then
      local okF, mon, why = pcall(env.map3d.flyCheck, ctx, s)
      st.flyMon, st.flyWhy = okF and mon or nil, okF and why or "none"
    end
    -- (the waypoint's line, from where the player is; kept by the route while nothing moved)
    st.line = nil
    if gpsHere() and env.gps.dest() then
      local okL, L = pcall(env.gps.line, st.region)
      st.line = okL and L or nil
      if not okL and env.log then env.log("the GPS's line failed: %s", tostring(L)) end
    end
  end

  -- a region shown: its places to hop between (towns, then landmarks of their own), the chosen one
  -- kept by its id
  local function setRegion(i, keepId)
    local d = st.regions[i]
    if not d then return end
    st.ri = i
    local ok, region = pcall(Mdl.region, d.id)
    if not (ok and region) then
      if env.log then env.log("the map's region %s failed: %s", d.id, tostring(region)) end
      return
    end
    st.region = region
    refreshLive()
    st.nav = {}
    for _, p in ipairs(region.places) do
      if p.kind == "town" and p.shown ~= false then st.nav[#st.nav + 1] = p end
    end
    for _, p in ipairs(region.places) do
      if p.kind == "landmark" and not p.within and p.shown ~= false then st.nav[#st.nav + 1] = p end
    end
    st.sel, st.snapTo = 0, nil
    local want = keepId
    if not want and st.player and st.player[1] == d.id then
      local here = placeAt(region, st.player[2], st.player[3])
      st.playerPlace = here
      if here then want = here.within and here.within.id or here.id end
      -- (on a route: the town nearest the player)
      if here and here.kind == "route" then
        local best, bd = nil, math.huge
        for _, p in ipairs(st.nav) do
          local dd = (p.x - st.player[2]) ^ 2 + (p.z - st.player[3]) ^ 2
          if p.kind == "town" and dd < bd then best, bd = p, dd end
        end
        want = best and best.id
      end
    elseif not (st.player and st.player[1] == d.id) then
      st.playerPlace = nil
    end
    -- (the cursor: on the place wanted, else where the player stands, else the first town)
    local at = nil
    for _, p in ipairs(region.places) do
      if p.id == want then at = p end
    end
    if keepId == nil and st.player and st.player[1] == d.id then
      st.cx, st.cz = st.player[2], st.player[3]
    elseif at or st.nav[1] then
      at = at or st.nav[1]
      st.cx, st.cz = at.x, at.z
    else
      st.cx, st.cz = region.x0 + region.w / 2, region.z0 + region.h / 2
    end
    updateHere()
  end

  -- ------- a region built to scale not built yet: a bar while it's built (or read back from the disk),
  -- a few milliseconds a frame, then the map. st.loading = { id, after, shown, fresh }
  local function ready(id)
    if not (Mdl.toScale and Mdl.toScale() and Mdl.ready) then return true end
    -- (a region whose build failed waits for nothing)
    if Mdl.failed and Mdl.failed(id) then return true end
    if not Mdl.ready(id) then return false end
    local okR, r = pcall(Mdl.region, id)
    return not (okR and r) or Rd.ready(r)
  end
  local function whenReady(id, after)
    if ready(id) then return after() end
    st.loading = { id = id, after = after, shown = 0, fresh = nil }
  end
  -- (one frame's share of the build; done: what was waiting for it, the frame after, so the two
  -- don't share one)
  local function stepLoading()
    local L = st.loading
    if L.done then
      st.loading = nil
      return L.after()
    end
    Mdl.prepare(L.id)
    if Mdl.building(L.id) then
      -- (this region's build alone: another's in the background goes on at its own pace)
      Mdl.step(LOAD_SLICE, L.id)
      return
    end
    local okR, r = pcall(Mdl.region, L.id)
    if okR and r and r.world and Rd.prepare(K.graphics(), r, LOAD_SLICE) then return end
    L.done, L.shown = true, 1
  end
  -- (how far: the model, then its meshes, half each; whether it's being built afresh (the first time))
  local function loadingProgress(L)
    local m, fresh = Mdl.progress(L.id)
    if m < 1 then return m * 0.5, fresh end
    local okR, r = pcall(Mdl.region, L.id)
    if not (okR and r) then return 1, fresh end
    if fresh == nil and r.cache then fresh = not r.cache.kept end
    return 0.5 + 0.5 * Rd.progress(r), fresh
  end

  local function begin()
    local s = session()
    local okP, rid, px, pz = pcall(Mdl.player, s)
    -- (only on one of the map's places: not, say, in the moving truck before the game begins)
    if okP and rid then
      local okR, region = pcall(Mdl.region, rid)
      if okR and region and placeAt(region, px, pz) then st.player = { rid, px, pz } end
    end
    for _, d in ipairs(Mdl.regions()) do
      local okA, yes = pcall(Mdl.available, s, d.id)
      if (okA and yes) or (st.player and st.player[1] == d.id) then st.regions[#st.regions + 1] = d end
    end
    if #st.regions == 0 then st.regions[1] = Mdl.regions()[1] end
    local first = 1
    for i, d in ipairs(st.regions) do
      if st.player and st.player[1] == d.id then first = i end
    end
    local resume = ctx.resume and ctx.resume.app == ctx.app and ctx.resume.state
    if type(resume) == "table" and resume.region then
      for i, d in ipairs(st.regions) do
        if d.id == resume.region then first = i end
      end
    end
    whenReady(st.regions[first].id, function()
      setRegion(first, type(resume) == "table" and resume.place or nil)
      if mode == "fly" then st.zoom = 1 end
      aim(true)
    end)
  end
  local function start()
    -- (the region the player is in first: where they stand needs it)
    if Mdl.toScale and Mdl.toScale() then
      local okH, rid = pcall(Mdl.regionHere, session())
      if okH and rid and not ready(rid) then return whenReady(rid, begin) end
    end
    begin()
  end

  -- ------- moving about

  -- a place picked (its pin tapped, back to the player): the cursor glides onto it
  local function glideTo(p)
    if not p then return end
    st.snapTo = p
    if st.zoom == 1 then st.zoom = 2 end
    aim()
    se("ui.move")
  end
  local function choose(i) glideTo(st.nav[i]) end
  -- (tests and hosts: the cursor at a place at once)
  function W.focus(p)
    if not p then return end
    st.cx, st.cz, st.snapTo = p.x, p.z, nil
    updateHere()
    follow()
  end

  local function setZoom(z)
    st.zoom = (z - 1) % ZOOMS + 1
    aim()
    se("ui.click")
  end

  local function toastOf(key, bad)
    st.toast = { text = T(key), bad = bad ~= false, t = env.now and env.now() or 0 }
  end

  -- Fly to the chosen place: back to the game's own Fly (its map's callback), or from the app the
  -- game's flight itself (env.map3d.fly)
  local function fly()
    local p, r = place(), st.region
    if not (p and r) then return end
    if p.kind ~= "town" or not p.canFly then
      se("ui.deny")
      return toastOf(p.kind == "town" and "map.notVisited" or "map.cantFlyThere")
    end
    if mode == "fly" then
      se("ui.confirm")
      if opts.pick then opts.pick(r, p) end
      return
    end
    if mode ~= "app" then return end
    if not st.flyMon then
      se("ui.deny")
      return toastOf("map.why." .. tostring(st.flyWhy or "none"))
    end
    local ok, done, why = pcall(env.map3d.fly, ctx, r, p)
    if not (ok and done) then
      se("ui.deny")
      toastOf("map.why." .. tostring(why or "none"))
    end
  end

  local function nextRegion(d)
    if #st.regions < 2 then return end
    local i = (st.ri - 1 + d) % #st.regions + 1
    se("ui.page")
    whenReady(st.regions[i].id, function()
      setRegion(i)
      aim(true)
    end)
  end
  local function toPlayer()
    if not st.player then return end
    for i, d in ipairs(st.regions) do
      if d.id == st.player[1] and i ~= st.ri then setRegion(i) end
    end
    st.snapTo = nil
    st.cx, st.cz = st.player[2], st.player[3]
    updateHere()
    if st.zoom == 1 then st.zoom = 2 end
    aim()
    se("ui.click")
  end

  -- ------- the spot's menu: Fly, the waypoint, a marker

  -- (the waypoint's at this spot: its place, or right by it)
  local function isWaypoint(m)
    local d = gpsHere() and env.gps.dest()
    if not (d and d.region == regionId()) then return false end
    if m.place and m.place.kind ~= "route" then return d.place == m.place.id end
    return d.place == nil and abs((d.wx or 0) - m.x) < 0.2 and abs((d.wz or 0) - m.z) < 0.2
  end
  local function canFlyTo(p)
    return p ~= nil and p.kind == "town" and p.canFly and (mode == "fly" or (mode == "app" and st.flyMon ~= nil))
  end
  local function fillRows(m)
    local rows, n = m.rows, 0
    local p = m.place
    if canFlyTo(p) then n = n + 1; rows[n] = "fly" end
    if gpsHere() then
      if isWaypoint(m) then
        n = n + 1; rows[n] = "clear"
      else
        n = n + 1; rows[n] = "waypoint"
        if env.gps.dest() then n = n + 1; rows[n] = "clear" end
      end
    end
    if env.marks then
      local mk = m.mark or (p and p.kind ~= "route" and env.marks.onPlace(regionId(), p.id)) or nil
      m.mark = mk
      n = n + 1
      rows[n] = mk and "unmark" or "mark"
    end
    if mode == "town" then n = n + 1; rows[n] = "zoom" end
    for i = n + 1, #rows do rows[i] = nil end
    m.n = n
  end
  -- (a spot: the cursor's; the place under it, a marker by it)
  local function openMenu(x, z, mark)
    -- (a marker still there: the one by the cursor may have gone since it was drawn)
    if mark and env.marks then
      local still = false
      for _, k in ipairs(env.marks.list()) do if k == mark then still = true end end
      if not still then mark = nil end
    end
    local m = { x = x, z = z, place = place(), mark = mark, rows = {}, n = 0, sel = 1, pick = false, pickSel = 1,
                at = env.now and env.now() or 0 }
    -- (a marker tapped on a town or a landmark: that place's)
    if mark and mark.place ~= nil then
      for _, p in ipairs(st.region and st.region.places or {}) do
        if p.id == mark.place then m.place = p end
      end
    end
    fillRows(m)
    if m.n == 0 then return end
    st.menu = m
    st.dirX, st.dirY = 0, 0
    se("ui.click")
  end
  local function closeMenu() st.menu = nil end

  -- the waypoint: the place itself (a town anywhere in it), or the spot on a route
  local function specOf(m)
    local p = m.place
    local onPlace = p and p.kind ~= "route"
    local wx, wz = m.x, m.z
    if onPlace then wx, wz = p.x, p.z end
    local id, tx, ty = env.gps.spotAt(st.region, wx, wz)
    if not id and onPlace then id, tx, ty = env.gps.spotAt(st.region, m.x, m.z) end
    if not id then return nil end
    return { map = id, x = tx, y = ty, name = (p and p.name) or T("map.waypoint"), region = regionId(),
             wx = wx, wz = wz, place = onPlace and p.id or nil, sec = p and p.kind == "town" and p.id or nil }
  end
  local STATUS_WORD = { surf = "map.route.surf", none = "map.route.none", here = "map.route.here" }
  local function hmList()
    local l = env.gps and env.gps.hms and env.gps.hms()
    return type(l) == "table" and l or HM_WORDS
  end
  local function hmWord(bit)
    for _, h in ipairs(hmList()) do if h.bit == bit then return h.word end end
    return "map.hm.cut"
  end
  local function setWaypoint(m)
    local spec = specOf(m)
    if not spec then
      se("ui.deny")
      return toastOf("map.route.none")
    end
    local ok, status = pcall(env.gps.set, spec)
    status = ok and status or "none"
    if status == "busy" then
      st.finding = m
      return toastOf("map.route.finding", false)
    end
    if status == "ok" then
      se("ui.success")
      st.liveAt = -10
      -- (the only way goes through an HM's obstacle the player can't move yet: set, and said which)
      local need = env.gps.needs and env.gps.needs() or 0
      if need ~= 0 then
        local names, seen = {}, {}
        for _, h in ipairs(hmList()) do
          if math.floor(need / h.bit) % 2 == 1 and not seen[h.word] then
            seen[h.word] = true
            names[#names + 1] = T(h.word)
          end
        end
        st.toast = { text = T.f("map.route.setHm", table.concat(names, ", ")), bad = false, t = env.now and env.now() or 0 }
        return
      end
      return toastOf("map.route.set", false)
    end
    se("ui.deny")
    toastOf(STATUS_WORD[status] or "map.route.none")
  end
  local function takeRow(m, row)
    if row == "fly" then
      closeMenu()
      return fly()
    elseif row == "waypoint" then
      closeMenu()
      return setWaypoint(m)
    elseif row == "clear" then
      closeMenu()
      pcall(env.gps.clear)
      st.line, st.lineKey = nil, nil
      se("ui.confirm")
      return toastOf("map.route.cleared", false)
    elseif row == "mark" then
      if env.marks and #env.marks.list() >= env.marks.MAX then
        se("ui.deny")
        closeMenu()
        return toastOf("map.mark.full")
      end
      m.pick, m.pickSel = true, 1
      return se("ui.click")
    elseif row == "unmark" then
      closeMenu()
      if m.mark then env.marks.remove(m.mark) end
      st.nearMark = nil
      return se("ui.confirm")
    elseif row == "zoom" then
      closeMenu()
      return setZoom(st.zoom + 1)
    end
  end
  local function placeMark(m, kind)
    local p = m.place
    local onPlace = p and p.kind ~= "route"
    local x, z = m.x, m.z
    if onPlace then x, z = p.x, p.z end
    -- (the one way it fails: the list is full)
    local made = env.marks.add(regionId(), x, z, kind, onPlace and p.id or nil)
    closeMenu()
    if not made then
      se("ui.deny")
      return toastOf("map.mark.full")
    end
    se("ui.success")
  end
  -- (the menu open: the D-pad picks a row (or a marker), A takes it, B goes back)
  local function menuInput(input)
    local m = st.menu
    if m.pick then
      local d = (input:wasPressed("right") or input:wasPressed("down")) and 1 or ((input:wasPressed("left") or input:wasPressed("up")) and -1 or 0)
      if d ~= 0 then
        m.pickSel = (m.pickSel - 1 + d) % #MARK_KINDS + 1
        se("ui.move")
      elseif input:wasPressed("a") then
        placeMark(m, MARK_KINDS[m.pickSel])
      elseif input:wasPressed("b") then
        m.pick = false
        se("ui.back")
      end
      return true
    end
    local d = input:wasPressed("down") and 1 or (input:wasPressed("up") and -1 or 0)
    if d ~= 0 and m.n > 1 then
      m.sel = (m.sel - 1 + d) % m.n + 1
      se("ui.move")
    elseif input:wasPressed("a") then
      takeRow(m, m.rows[m.sel])
    elseif input:wasPressed("b") then
      closeMenu()
      se("ui.back")
    end
    return true
  end
  -- (a tap on the land: the spot under it, on the ground)
  local function groundAt(sx, sy)
    if not Rd.unproject then return nil end
    local r = st.region
    local x, z = Rd.unproject(sx, sy, 0)
    if not x or st.flat then return x, z end
    for _ = 1, 2 do
      local nx, nz = Rd.unproject(sx, sy, Mdl.heightAt(r, x, z))
      if not nx then break end
      x, z = nx, nz
    end
    return x, z
  end

  -- ------- the window's contract

  -- (the objectives' card opened wide and tall -- "+N more" tapped, or SELECT while some don't fit -- or closed again)
  local function objectivesOpen(open)
    if open == (st.objOpen == true) then return false end
    if open and not ((st.objMore or 0) > 0) then return false end
    st.objOpen = open
    se(open and "ui.click" or "ui.back")
    return true
  end

  local cur
  local function pressed(k) return cur:wasPressed(k) end
  local function down(k)
    local ok, d = pcall(cur.isDown, cur, k)
    return ok and d == true
  end
  function W.input(input, nav)
    cur = input
    if st.loading then return not input:wasPressed("b") end
    if st.menu then
      st.dirX, st.dirY, st.turn = 0, 0, 0
      return menuInput(input)
    end
    -- (the objectives' card: SELECT opens it while some don't fit; SELECT or B closes it)
    if st.objOpen and (pressed("select") or pressed("b")) then
      objectivesOpen(false)
      return true
    end
    if not st.objOpen and (st.objMore or 0) > 0 and pressed("select") then
      objectivesOpen(true)
      return true
    end
    st.turn = st.flat and 0 or ((down("l") and -1 or 0) + (down("r") and 1 or 0))
    -- (the right stick: the engine keeps its position)
    local axis = input.rightStickAxis
    local sx, sy = axis and tonumber(axis.x) or 0, axis and tonumber(axis.y) or 0
    st.stickX = abs(sx) > STICK_DEAD and sx or 0
    st.stickY = abs(sy) > STICK_DEAD and sy or 0
    -- (the D-pad held: the cursor moves, free; let go: it settles)
    st.dirX = (down("right") and 1 or 0) - (down("left") and 1 or 0)
    st.dirY = (down("down") and 1 or 0) - (down("up") and 1 or 0)
    if st.dirX ~= 0 or st.dirY ~= 0 then
      st.snapTo = nil
      return true
    end
    if pressed("a") then
      openMenu(st.cx, st.cz, st.nearMark)
    elseif pressed("select") then
      st.flat = not st.flat
      se("ui.toggle")
    elseif st.flat and (pressed("l") or pressed("r")) then nextRegion(pressed("l") and -1 or 1)
    elseif pressed("start") then
      if mode == "town" and opts.classic then opts.classic() else setZoom(st.zoom + 1) end
    elseif pressed("b") then
      return false
    end
    return true
  end

  function W.tap(arg, x, y)
    if st.loading then return end
    local m = st.menu
    if m then
      if type(arg) == "number" and arg > A_PICK and arg <= A_PICK + #MARK_KINDS and m.pick then
        return placeMark(m, MARK_KINDS[arg - A_PICK])
      end
      if type(arg) == "number" and arg > A_MENU and arg <= A_MENU + m.n and not m.pick then
        m.sel = arg - A_MENU
        return takeRow(m, m.rows[m.sel])
      end
      -- (anywhere else: the menu closes)
      closeMenu()
      return se("ui.back")
    end
    if arg == A_GROUND then
      local gx, gz = groundAt(tonumber(x) or 0, tonumber(y) or 0)
      local r = st.region
      if not (gx and r) then return end
      st.cx = max(r.x0, min(r.x0 + r.w, gx))
      st.cz = max(r.z0, min(r.z0 + r.h, gz))
      st.snapTo, st.moving = nil, false
      updateHere()
      follow()
      return openMenu(st.cx, st.cz, nil)
    end
    if type(arg) == "number" and arg > A_MARK and env.marks then
      local mk = env.marks.list()[arg - A_MARK]
      if not mk then return end
      st.cx, st.cz, st.snapTo = mk.x, mk.z, nil
      updateHere()
      follow()
      return openMenu(mk.x, mk.z, mk)
    end
    if arg == A_OBJ then return objectivesOpen(not st.objOpen) end
    if arg == A_REGION then return nextRegion(1) end
    if arg == A_ME then return toPlayer() end
    if arg == A_FLY then return fly() end
    if arg == A_FLAT then
      st.flat = not st.flat
      return se("ui.toggle")
    end
    if arg == A_NORTH then
      -- (north up: the nearest whole turn)
      local g = st.goal
      g.yaw = 2 * pi * floor(g.yaw / (2 * pi) + 0.5)
      return se("ui.click")
    end
    if type(arg) == "number" and arg > A_PLACE then
      local i = arg - A_PLACE
      if st.nav[i] and st.nav[i] == st.here then
        -- (the chosen place tapped again: its menu)
        local p = st.nav[i]
        return openMenu(p.x, p.z, nil)
      end
      return choose(i)
    end
  end

  -- the wheel (and the hosts' scroll): zoom
  function W.scroll(dy)
    if st.loading then return end
    local g = st.goal
    g.dist = max(MIN_DIST, min(zoomDist(1) * 1.2, g.dist * exp(-dy * 0.012)))
  end

  -- drags turn and tilt; two fingers pinch to zoom
  function W.pointer(phase, x, y, id)
    if st.loading then return false end
    id = id or 1
    local tch = st.touch
    if phase == "pressed" then
      if not tch[id] then st.nTouch = st.nTouch + 1 end
      tch[id] = tch[id] or {}
      local t = tch[id]
      t.x, t.y, t.x0, t.y0, t.moved = x, y, x, y, false
      st.pinch = nil
    elseif phase == "moved" then
      local t = tch[id]
      if not t then return false end
      local dx, dy = x - t.x, y - t.y
      t.x, t.y = x, y
      if abs(x - t.x0) > 3 or abs(y - t.y0) > 3 then t.moved = true end
      if st.nTouch >= 2 then
        -- (two fingers: their spread zooms)
        local a, b
        for _, q in pairs(tch) do
          if not a then a = q elseif not b then b = q end
        end
        if a and b then
          local d = sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
          if st.pinch and d > 1 then
            local g = st.goal
            g.dist = max(MIN_DIST, min(zoomDist(1) * 1.2, g.dist * st.pinch / d))
            st.cam.dist = g.dist
          end
          st.pinch = d
        end
        return false
      end
      if t.moved then
        local g, c = st.goal, st.cam
        local ix, iy = invert()
        g.yaw = g.yaw - dx * 0.018 * ix
        g.pitch = max(PITCH_MIN, min(PITCH_MAX, g.pitch + dy * 0.012 * iy))
        c.yaw, c.pitch = g.yaw, g.pitch
      end
    elseif phase == "released" or phase == "cancelled" then
      local t = tch[id]
      if not t then return false end
      tch[id] = nil
      st.nTouch = max(0, st.nTouch - 1)
      st.pinch = nil
      return t.moved
    end
    return false
  end

  function W.hints()
    if st.loading then return T.list(HINTS.loading) end
    if st.menu then return T.list(HINTS.menu) end
    if st.objOpen then return T.list(HINTS.objOpen) end
    local more = (st.objMore or 0) > 0
    if st.flat then return T.list(more and HINTS.flatMore or HINTS.flat) end
    if mode == "town" then return T.list(more and HINTS.townMore or HINTS.town) end
    return T.list(more and HINTS.appMore or HINTS.app)
  end

  function W.close()
    st.touch, st.nTouch = {}, 0
    st.menu, st.finding = nil, nil
    if Rd.release then pcall(Rd.release) end
  end
  -- (for ctx.resume: the region and the place)
  function W.save()
    local p = place()
    return { region = st.regions[st.ri] and st.regions[st.ri].id, place = p and p.id }
  end

  -- ------- drawing (no tables made here)

  local function U(px) return (px - K.ox) / K.sc end
  local function V(py) return (py - K.oy) / K.sc end

  -- the cursor: moved by the held D-pad the way the camera faces (faster zoomed out, a little slower
  -- over a town: it catches there); let go, it glides onto the nearest town or landmark close by
  local function stepCursor(dt)
    local r = st.region
    if not r then return end
    if st.dirX ~= 0 or st.dirY ~= 0 then
      local yaw = st.flat and 0 or st.cam.yaw
      local fx, fz = -math.sin(yaw), -math.cos(yaw)
      local rx, rz = math.cos(yaw), -math.sin(yaw)
      local mx = rx * st.dirX - fx * st.dirY
      local mz = rz * st.dirX - fz * st.dirY
      local l = sqrt(mx * mx + mz * mz)
      if l > 0 then
        local speed = max(2.4, st.cam.dist * 0.3)
        if st.here and st.here.kind ~= "route" then speed = speed * CATCH end
        st.cx = max(r.x0, min(r.x0 + r.w, st.cx + mx / l * speed * dt))
        st.cz = max(r.z0, min(r.z0 + r.h, st.cz + mz / l * speed * dt))
      end
      st.moving = true
    else
      if st.moving and not st.snapTo then
        -- (let go: the nearest town or landmark close by)
        local best, bd = nil, SNAP * SNAP
        for _, p in ipairs(st.nav) do
          local d = (p.x - st.cx) ^ 2 + (p.z - st.cz) ^ 2
          if d < bd then best, bd = p, d end
        end
        st.snapTo = best
      end
      st.moving = false
      local p = st.snapTo
      if p then
        local k = 1 - exp(-GLIDE * dt)
        st.cx, st.cz = st.cx + (p.x - st.cx) * k, st.cz + (p.z - st.cz) * k
        if abs(p.x - st.cx) < 0.005 and abs(p.z - st.cz) < 0.005 then
          st.cx, st.cz, st.snapTo = p.x, p.z, nil
        end
      end
    end
    updateHere()
    follow()
  end

  -- the camera catching up with its goal, and L / R turning it
  local function stepCamera(dt)
    local c, g = st.cam, st.goal
    if st.turn ~= 0 then g.yaw = g.yaw + st.turn * TURN * dt end
    if not st.flat and (st.stickX ~= 0 or st.stickY ~= 0) then
      local ix, iy = invert()
      g.yaw = g.yaw + st.stickX * STICK_TURN * dt * ix
      g.pitch = max(PITCH_MIN, min(PITCH_MAX, g.pitch - st.stickY * STICK_TILT * dt * iy))
      c.yaw, c.pitch = g.yaw, g.pitch
    end
    -- (land made to be seen from one side: region.turn, how far the view turns from it)
    local lim = st.region and st.region.turn
    if lim then
      g.yaw = max(-lim, min(lim, g.yaw))
      c.yaw = max(-lim, min(lim, c.yaw))
    end
    local k = 1 - exp(-EASE * dt)
    c.x, c.y, c.z = c.x + (g.x - c.x) * k, c.y + (g.y - c.y) * k, c.z + (g.z - c.z) * k
    c.dist = c.dist + (g.dist - c.dist) * k
    c.pitch = c.pitch + (g.pitch - c.pitch) * k
    c.yaw = c.yaw + (g.yaw - c.yaw) * min(1, k * 1.6)
  end

  local STORM_DRIFT, STORM_GROW = 0.8, 1.4     -- its catch-up (per second), and how fast it grows or fades
  local function stepStorm(dt)
    local sm = st.storm
    local k = 1 - exp(-STORM_DRIFT * dt)
    sm.x, sm.z = sm.x + (sm.tx - sm.x) * k, sm.z + (sm.tz - sm.z) * k
    sm.grow = max(0, min(1, sm.grow + (sm.on and STORM_GROW or -STORM_GROW) * dt))
  end
  local WX_GROW = 1.1
  local function stepWeather(dt)
    for i = #st.wx, 1, -1 do
      local a = st.wx[i]
      a.grow = max(0, min(1, a.grow + (a.on and WX_GROW or -WX_GROW) * dt))
      if not a.on and a.grow <= 0 then table.remove(st.wx, i) end
    end
  end

  -- ------- the glass (every overlay: the map frosted under it, a dark tint, a gloss, a fine rim)

  local TINT, WHITE, SOFT = { 16, 18, 26 }, { 255, 255, 255 }, { 236, 239, 247, 0.72 }
  local GLOSS, GLOSS0 = { 255, 255, 255, 0.2 }, { 255, 255, 255, 0 }
  local PILL = { 255, 255, 255, 0.13 }
  local GOOD, GOOD_FILL = { 120, 232, 150 }, { 52, 199, 89, 0.24 }
  local LAND_INK, LAND_FILL = { 255, 206, 90 }, { 255, 189, 46, 0.22 }
  local ACCENT, ACCENT_TOP = { 10, 132, 255 }, { 255, 255, 255, 0.32 }
  local SHADOW, BEAM = { 0, 0, 0 }, { 255, 70, 60 }
  local CENTER_C, MART_C, GYM_C = { 255, 92, 80 }, { 80, 150, 255 }, { 170, 196, 186 }

  local function glass(b, rad, a, tint)
    -- (retro: a solid panel in its tint, framed; nothing frosted)
    if K.night(b, rad, nil, tint ~= TINT and tint or nil) then return end
    if K.panel(b, nil, tint or TINT) then return end
    K.shadow(b, rad, 1.4, 0.3)
    local G = K.graphics()
    local frosted = st.three and Rd.frost(G, K.X(b[1]), K.Y(b[2]), b[3] * K.sc, b[4] * K.sc, rad * K.sc)
    K.col(tint or TINT, (a or 0.4) + (frosted and 0 or 0.38))
    K.box("fill", b, rad)
    K.grad(b, rad, GLOSS, GLOSS0)
    K.ring(b, rad, WHITE, 0.3, 0.4)
  end
  W.glass = glass

  -- ------- the pins: a stem from the ground, a glass disc (a city's bigger), the chosen one ringed

  local function drawPins(clock)
    local G = K.graphics()
    local rect = st.rect
    for i, p in ipairs(st.nav) do
      local gx, gy = Rd.project(p.x, p.y or 0, p.z)
      local hx, hy, depth = Rd.project(p.x, (p.y or 0) + 0.6, p.z)
      if gx and hx and hx > rect.x - 20 and hx < rect.x + rect.w + 20 and hy > rect.y - 20 and hy < rect.y + rect.h + 20 then
        local chosen = i == st.sel
        local tierK = p.kind ~= "town" and 0.8 or (p.tier == 3 and 1.25 or (p.tier == 0 and 0.8 or 1))
        local size = max(2.4, min(5.5, 60 / depth)) * tierK * (chosen and 1.3 or 1)
        local rad = size / 2 * K.sc
        K.col(SHADOW, 0.3)
        G.ellipse("fill", gx, gy, rad * 0.7, rad * 0.3)
        K.col(WHITE, 0.55)
        G.setLineWidth(max(1, 0.35 * K.sc))
        G.line(gx, gy, hx, hy + rad)
        if chosen then
          K.col(WHITE, 0.25 * K.pulse())
          G.circle("fill", hx, hy, rad + 2.2 * K.sc)
        end
        K.col(TINT, 0.62)
        if p.kind == "town" then
          G.circle("fill", hx, hy, rad)
          K.col(p.visited and ACCENT or WHITE, p.visited and 1 or 0.75)
          G.circle("fill", hx, hy, rad * 0.5)
        else
          G.polygon("fill", hx, hy - rad, hx + rad, hy, hx, hy + rad, hx - rad, hy)
          K.col(LAND_INK)
          G.polygon("fill", hx, hy - rad * 0.5, hx + rad * 0.5, hy, hx, hy + rad * 0.5, hx - rad * 0.5, hy)
        end
        K.col(WHITE, chosen and 0.95 or 0.6)
        G.setLineWidth(max(1, (chosen and 0.55 or 0.35) * K.sc))
        if p.kind == "town" then
          G.circle("line", hx, hy, rad)
        else
          G.polygon("line", hx, hy - rad, hx + rad, hy, hx, hy + rad, hx - rad, hy)
        end
        local ux, uy = U(hx), V(hy)
        K.addHit(K.R(ux - 5, uy - 5, 10, 10), "win", A_PLACE + i)
      end
    end
    -- (the player: a beam up from where they stand, rings spreading on the ground)
    local pl = st.player
    if pl and st.regions[st.ri] and pl[1] == st.regions[st.ri].id and st.region then
      local h = Mdl.heightAt(st.region, pl[2], pl[3])
      local gx, gy, depth = Rd.project(pl[2], h, pl[3])
      local tx, ty = Rd.project(pl[2], h + 1.1, pl[3])
      if gx and tx then
        local s = max(2, min(6, 70 / depth))
        for k = 0, 1 do
          local wave = (clock * 0.7 + k * 0.5) % 1
          K.col(BEAM, 0.75 * (1 - wave))
          G.setLineWidth(max(1, 0.45 * K.sc))
          G.ellipse("line", gx, gy, s * (0.4 + wave * 1.8) * K.sc, s * (0.18 + wave * 0.8) * K.sc)
        end
        K.col(BEAM, 0.25)
        G.setLineWidth(max(1, s * 0.7 * K.sc))
        G.line(gx, gy, tx, ty)
        K.col(BEAM, 0.8)
        G.setLineWidth(max(1, s * 0.22 * K.sc))
        G.line(gx, gy, tx, ty)
        K.col(BEAM, 0.3)
        G.circle("fill", tx, ty, s * 0.95 * K.sc)
        K.col(WHITE)
        G.circle("fill", tx, ty, s * 0.58 * K.sc)
        K.col(BEAM)
        G.circle("fill", tx, ty, s * 0.42 * K.sc)
      end
    end
  end

  -- the storm's overlays. In 3D: the bolt of lightning, drawn over the map. On the flat map (and with no
  -- shader) the storm itself: a disc of its colour, rain falling through it or sand wheeling round
  local RAIN_C, SAND_C, BOLT_C = { 40, 52, 96 }, { 196, 140, 70 }, { 214, 226, 255 }
  local function drawBolt(sm, clock)
    local flash, ox, oz, n = Rd.lightning(clock)
    if flash <= 0.2 then return end
    local G = K.graphics()
    local bx, bz = sm.x + ox, sm.z + oz
    local ax, ay = Rd.project(bx, 2.0, bz)
    local gx, gy = Rd.project(bx, max(0, Mdl.heightAt(st.region, bx, bz)), bz)
    if not (ax and gx) then return end
    local jag = abs(gy - ay) * 0.1
    local dx, dy = gx - ax, gy - ay
    local x1 = ax + dx * 0.28 + (((n * 7 + 13) % 11) / 5 - 1) * jag
    local x2 = ax + dx * 0.55 + (((n * 7 + 26) % 11) / 5 - 1) * jag
    local x3 = ax + dx * 0.8 + (((n * 7 + 39) % 11) / 5 - 1) * jag
    local y1, y2, y3 = ay + dy * 0.28, ay + dy * 0.55, ay + dy * 0.8
    K.col(BOLT_C, 0.35 * flash * sm.grow)
    G.setLineWidth(max(2, 1.6 * K.sc))
    G.line(ax, ay, x1, y1, x2, y2, x3, y3, gx, gy)
    K.col(WHITE, flash * sm.grow)
    G.setLineWidth(max(1, 0.55 * K.sc))
    G.line(ax, ay, x1, y1, x2, y2, x3, y3, gx, gy)
  end
  local function drawFlatStorm(sm, clock)
    local G = K.graphics()
    local cx, cy = Rd.project(sm.x, 0, sm.z)
    local ex = Rd.project(sm.x + 2, 0, sm.z)
    if not (cx and ex) then return end
    local rad = abs(ex - cx) * sm.grow
    if rad < 1 then return end
    local rain = sm.kind == "rain"
    K.col(rain and RAIN_C or SAND_C, 0.62)
    G.circle("fill", cx, cy, rad)
    K.col(WHITE, 0.8)
    G.setLineWidth(max(1, 0.6 * K.sc))
    G.circle("line", cx, cy, rad)
    for i = 1, 14 do
      local a = i * 2.399
      local d = sqrt(((i * 37) % 14 + 1) / 15) * rad * 0.88
      if rain then
        local fall = ((clock * 1.4 + i * 0.37) % 1) * rad * 0.22
        local px, py = cx + math.cos(a) * d, cy + math.sin(a) * d * 0.9 + fall - rad * 0.1
        K.col(BOLT_C, 0.9)
        G.line(px, py, px - rad * 0.03, py + rad * 0.14)
      else
        local turn = a + clock * (0.8 + 0.42 * rad / (d + rad * 0.3))
        K.col(WHITE, 0.75)
        G.circle("fill", cx + math.cos(turn) * d, cy + math.sin(turn) * d, max(1, 0.45 * K.sc))
      end
    end
  end
  -- the everyday weather on the flat map (and with no shader): a soft patch of its colour over its part
  -- of the place, a few drops, flakes or grains moving in it
  local WX_FLAT = { rain = { 70, 110, 190 }, thunder = { 50, 70, 130 }, snow = { 236, 242, 255 },
                    fog = { 220, 228, 240 }, ash = { 110, 106, 104 }, sand = { 220, 176, 104 },
                    shade = { 60, 70, 96 }, clouds = { 240, 244, 255 } }
  local WX_MARK = { rain = BOLT_C, thunder = BOLT_C, snow = WHITE, ash = { 70, 66, 64 }, sand = { 255, 236, 190 } }
  local function drawFlatWeather(clock)
    local G = K.graphics()
    for _, a in ipairs(st.wx) do
      local c = WX_FLAT[a.kind]
      local ax, ay = Rd.project(a.x - a.rx, 0, a.z - a.rz)
      local bx, by = Rd.project(a.x + a.rx, 0, a.z - a.rz)
      local cx, cy = Rd.project(a.x + a.rx, 0, a.z + a.rz)
      local dx, dy = Rd.project(a.x - a.rx, 0, a.z + a.rz)
      if c and a.grow > 0 and ax and bx and cx and dx then
        K.col(c, 0.26 * a.grow)
        G.polygon("fill", ax, ay, bx, by, cx, cy, dx, dy)
        local mark = WX_MARK[a.kind]
        if mark then
          K.col(mark, 0.7 * a.grow)
          G.setLineWidth(max(1, 0.4 * K.sc))
          for i = 1, 8 do
            local u, v = (i * 0.618) % 1, (i * 0.382 + clock * (a.kind == "sand" and 0 or 0.3)) % 1
            if a.kind == "sand" then u = (u + clock * 0.15) % 1 end
            local px = ax + (bx - ax) * u + (dx - ax) * v
            local py = ay + (by - ay) * u + (dy - ay) * v
            if a.kind == "rain" or a.kind == "thunder" then
              G.line(px, py, px - 0.4 * K.sc, py + 1.6 * K.sc)
            elseif a.kind == "sand" then
              G.line(px, py, px + 1.4 * K.sc, py)
            else
              G.circle("fill", px, py, max(1, 0.35 * K.sc))
            end
          end
        end
      end
    end
  end
  local function drawStorm(clock)
    if not st.three and #st.wx > 0 then drawFlatWeather(clock) end
    local sm = st.storm
    if sm.grow <= 0 then return end
    if not st.three then
      drawFlatStorm(sm, clock)
    elseif sm.kind == "rain" then
      drawBolt(sm, clock)
    end
  end

  -- the cursor: a ring on the ground where it is, a little marker floating over it
  local CURSOR = { 255, 64, 64 }
  local function drawCursor(clock)
    local r = st.region
    st.curX, st.curY = nil, nil
    if not r then return end
    local G = K.graphics()
    local h = Mdl.heightAt(r, st.cx, st.cz)
    local gx, gy, depth = Rd.project(st.cx, h, st.cz)
    local tx, ty = Rd.project(st.cx, h + 0.35, st.cz)
    if not (gx and tx) then return end
    st.curX, st.curY = gx, gy
    local s = max(2.2, min(6, 60 / depth))
    local pulse = 0.75 + 0.25 * math.sin(clock * 6)
    K.col(SHADOW, 0.35)
    G.setLineWidth(max(1, 0.9 * K.sc))
    G.ellipse("line", gx, gy + 0.3 * K.sc, s * 1.1 * K.sc, s * 0.5 * K.sc)
    K.col(CURSOR, 0.95)
    G.setLineWidth(max(1, 0.6 * K.sc))
    G.ellipse("line", gx, gy, s * 1.1 * pulse * K.sc, s * 0.5 * pulse * K.sc)
    K.col(WHITE, 0.9)
    G.ellipse("line", gx, gy, s * 0.55 * K.sc, s * 0.25 * K.sc)
    -- (the marker: a small downward point, bobbing)
    local by = ty - math.abs(math.sin(clock * 3)) * 1.2 * K.sc
    local u = s * 0.45 * K.sc
    K.col(SHADOW, 0.3)
    G.polygon("fill", tx - u, by - u * 1.3 + 0.4 * K.sc, tx + u, by - u * 1.3 + 0.4 * K.sc, tx, by + 0.4 * K.sc)
    K.col(CURSOR)
    G.polygon("fill", tx - u, by - u * 1.3, tx + u, by - u * 1.3, tx, by)
    K.col(WHITE, 0.9)
    G.setLineWidth(max(1, 0.35 * K.sc))
    G.polygon("line", tx - u, by - u * 1.3, tx + u, by - u * 1.3, tx, by)
  end

  -- ------- the waypoint's route: a glowing line along the walk there (a cave or a building between:
  -- dashed), a light running along it; at its end a beacon

  local LINE_GLOW, LINE_CORE, LINE_RUN = { 10, 132, 255 }, { 196, 232, 255 }, { 255, 255, 255 }
  local function drawRoute(clock)
    local L = st.line
    if not (L and L.n and L.n > 1 and st.region) then return end
    local G = K.graphics()
    local xs, zs, gap = L.x, L.z, L.gap
    local ys, sx, sy = st.lineY, st.lineSX, st.lineSY
    if st.lineKey ~= L.key then
      st.lineKey = L.key
      for k = 1, L.n do ys[k] = Mdl.heightAt(st.region, xs[k], zs[k]) + 0.04 end
    end
    for k = 1, L.n do
      local px, py = Rd.project(xs[k], st.flat and 0 or ys[k], zs[k])
      sx[k], sy[k] = px or false, py or false
    end
    local total = 0
    for pass = 1, 3 do
      local w = pass == 1 and 2.8 or (pass == 2 and 1.4 or 0.55)
      K.col(pass == 3 and LINE_CORE or LINE_GLOW, pass == 1 and 0.2 or (pass == 2 and 0.5 or 0.95))
      G.setLineWidth(max(1, w * K.sc))
      for k = 2, L.n do
        local ax, ay, bx, by = sx[k - 1], sy[k - 1], sx[k], sy[k]
        if ax and bx and not gap[k] then
          G.line(ax, ay, bx, by)
          if pass == 1 then total = total + sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) end
          -- (the joins rounded)
          if pass < 3 then G.circle("fill", bx, by, w * 0.5 * K.sc) end
        end
      end
    end
    -- (a stretch underground or indoors -- a cave, a tunnel, a gatehouse -- isn't walked on the map: faint dots
    -- straight between its two doors, never the glow, and a dark mouth at each door)
    for k = 2, L.n do
      local ax, ay, bx, by = sx[k - 1], sy[k - 1], sx[k], sy[k]
      if ax and bx and gap[k] then
        local l = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        local step = 2.6 * K.sc
        local n = max(1, floor(l / step))
        for d = 1, n - 1 do
          local px, py = ax + (bx - ax) * d / n, ay + (by - ay) * d / n
          K.col(SHADOW, 0.35)
          G.circle("fill", px, py + 0.2 * K.sc, max(1, 0.62 * K.sc))
          K.col(LINE_CORE, 0.85)
          G.circle("fill", px, py, max(1, 0.5 * K.sc))
        end
        for e = 0, 1 do
          local mx, my = e == 0 and ax or bx, e == 0 and ay or by
          K.col(SHADOW, 0.55)
          G.ellipse("fill", mx, my, 1.9 * K.sc, 1.2 * K.sc)
          K.col(LINE_CORE, 0.9)
          G.setLineWidth(max(1, 0.4 * K.sc))
          G.ellipse("line", mx, my, 1.9 * K.sc, 1.2 * K.sc)
        end
      end
    end
    -- (a light running along it, toward the waypoint)
    if total > 1 then
      local at = (clock * 60 * K.sc) % total
      for k = 2, L.n do
        local ax, ay, bx, by = sx[k - 1], sy[k - 1], sx[k], sy[k]
        if ax and bx and not gap[k] then
          local l = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
          if at <= l and l > 0 then
            local px, py = ax + (bx - ax) * at / l, ay + (by - ay) * at / l
            K.col(LINE_GLOW, 0.35)
            G.circle("fill", px, py, 2.2 * K.sc)
            K.col(LINE_RUN, 0.95)
            G.circle("fill", px, py, 0.9 * K.sc)
            break
          end
          at = at - l
        end
      end
    end
  end
  -- (where the way needs an HM the player can't use yet: a sign over the spot, the move's name on it)
  local HM_FILL = { 255, 149, 0 }
  local function drawHms()
    local L = st.line
    if not (L and L.hn and L.hn > 0 and st.region) then return end
    local G = K.graphics()
    for k = 1, L.hn do
      local x, z = L.hx[k], L.hz[k]
      local h = st.flat and 0 or Mdl.heightAt(st.region, x, z)
      local gx, gy, depth = Rd.project(x, h, z)
      if gx then
        local s = max(2.6, min(5.5, 70 / depth))
        local word = T(hmWord(L.hk[k]))
        local fs = 3.8
        local tw = K.width(word, fs) + 6
        local ux, uy = U(gx), V(gy) - s * 2.2
        K.col(SHADOW, 0.35)
        G.ellipse("fill", gx, gy, s * 0.5 * K.sc, s * 0.22 * K.sc)
        K.col(HM_FILL)
        G.setLineWidth(max(1, 0.45 * K.sc))
        G.line(gx, gy, gx, K.Y(uy + 3.4))
        local b = K.R(ux - tw / 2, uy - 3.6, tw, 7.2)
        K.shadow(b, 3.6, 1, 0.3)
        K.col(HM_FILL)
        K.box("fill", b, 3.6)
        K.grad(b, 3.6, ACCENT_TOP, GLOSS0)
        K.ring(b, 3.6, WHITE, 0.8, 0.45)
        K.bold(word, b[1], b[2] + 1.1, fs, WHITE, "center", b[3])
      end
    end
  end

  -- (the waypoint itself: a beam up and rings spreading, in the route's colour)
  local function drawDest(clock)
    local d = gpsHere() and env.gps.dest()
    if not (d and d.region == regionId() and d.wx) then return end
    local G = K.graphics()
    local h = st.flat and 0 or Mdl.heightAt(st.region, d.wx, d.wz)
    local gx, gy, depth = Rd.project(d.wx, h, d.wz)
    if not gx then return end
    local s = max(2.4, min(6, 70 / depth))
    local tx, ty = gx, gy - s * 2.6 * K.sc
    for k = 0, 1 do
      local wave = (clock * 0.7 + k * 0.5) % 1
      K.col(LINE_GLOW, 0.8 * (1 - wave))
      G.setLineWidth(max(1, 0.45 * K.sc))
      G.ellipse("line", gx, gy, s * (0.4 + wave * 1.8) * K.sc, s * (0.18 + wave * 0.8) * K.sc)
    end
    K.col(LINE_GLOW, 0.3)
    G.setLineWidth(max(1, s * 0.6 * K.sc))
    G.line(gx, gy, tx, ty)
    K.col(LINE_CORE, 0.9)
    G.setLineWidth(max(1, s * 0.2 * K.sc))
    G.line(gx, gy, tx, ty)
    K.col(LINE_GLOW, 0.35)
    G.circle("fill", tx, ty, s * 1.0 * K.sc)
    K.col(WHITE)
    G.circle("fill", tx, ty, s * 0.62 * K.sc)
    K.col(LINE_GLOW)
    G.circle("fill", tx, ty, s * 0.44 * K.sc)
  end

  -- ------- the markers: a badge standing over its spot, always facing the screen, never smaller than a
  -- few units however far out (it can leave the screen), a halo at night

  local MARK_C = { flag = { 255, 69, 58 }, star = { 255, 184, 0 }, berry = { 175, 82, 222 }, ball = { 255, 59, 48 } }
  local LEAF, DARK = { 52, 199, 89 }, { 28, 28, 34 }
  local function starPoint(x, y, r, k, inner)
    local a = -pi / 2 + k * pi / 5
    local rr = inner and r * 0.42 or r
    return x + math.cos(a) * rr, y + math.sin(a) * rr
  end
  -- (a badge: window pixels, its middle and radius)
  local function drawBadge(kind, x, y, r, a)
    local G = K.graphics()
    K.col(SHADOW, 0.35 * a)
    G.circle("fill", x, y + r * 0.14, r * 1.12)
    if kind == "ball" then
      K.col(MARK_C.ball, a)
      G.arc("fill", x, y, r, pi, 2 * pi)
      K.col(WHITE, a)
      G.arc("fill", x, y, r, 0, pi)
      K.col(DARK, a)
      G.rectangle("fill", x - r, y - r * 0.1, r * 2, r * 0.2)
      G.circle("fill", x, y, r * 0.38)
      K.col(WHITE, a)
      G.circle("fill", x, y, r * 0.22)
      K.col(DARK, a)
      G.setLineWidth(max(1, r * 0.12))
      G.circle("line", x, y, r)
      return
    end
    K.col(MARK_C[kind] or MARK_C.flag, a)
    G.circle("fill", x, y, r)
    K.col(WHITE, 0.22 * a)
    G.ellipse("fill", x, y - r * 0.45, r * 0.62, r * 0.32)
    K.col(WHITE, a)
    if kind == "flag" then
      G.setLineWidth(max(1, r * 0.14))
      G.line(x - r * 0.32, y + r * 0.56, x - r * 0.32, y - r * 0.56)
      G.polygon("fill", x - r * 0.3, y - r * 0.56, x + r * 0.52, y - r * 0.3, x - r * 0.3, y - r * 0.04)
    elseif kind == "star" then
      for k = 0, 8, 2 do
        local ox, oy = starPoint(x, y + r * 0.06, r * 0.66, k, false)
        local ax, ay = starPoint(x, y + r * 0.06, r * 0.66, k - 1, true)
        local bx, by = starPoint(x, y + r * 0.06, r * 0.66, k + 1, true)
        G.polygon("fill", ox, oy, bx, by, ax, ay)
      end
      local x1, y1 = starPoint(x, y + r * 0.06, r * 0.66, 1, true)
      local x2, y2 = starPoint(x, y + r * 0.06, r * 0.66, 3, true)
      local x3, y3 = starPoint(x, y + r * 0.06, r * 0.66, 5, true)
      local x4, y4 = starPoint(x, y + r * 0.06, r * 0.66, 7, true)
      local x5, y5 = starPoint(x, y + r * 0.06, r * 0.66, 9, true)
      G.polygon("fill", x1, y1, x2, y2, x3, y3, x4, y4, x5, y5)
    elseif kind == "berry" then
      G.circle("fill", x, y + r * 0.14, r * 0.44)
      K.col(LEAF, a)
      G.polygon("fill", x + r * 0.02, y - r * 0.26, x + r * 0.5, y - r * 0.58, x + r * 0.2, y - r * 0.18)
      K.col(WHITE, a)
      G.setLineWidth(max(1, r * 0.1))
      G.line(x, y - r * 0.26, x - r * 0.08, y - r * 0.5)
    end
    K.col(WHITE, 0.95 * a)
    G.setLineWidth(max(1, r * 0.15))
    G.circle("line", x, y, r)
    K.col(DARK, 0.55 * a)
    G.setLineWidth(max(1, r * 0.07))
    G.circle("line", x, y, r * 1.12)
  end
  W.drawBadge = drawBadge

  local function drawMarks(clock)
    st.nearMark = nil
    local Mk = env.marks
    if not (Mk and st.region) then return end
    local G = K.graphics()
    local rid = regionId()
    local night = st.flat and 0 or Rd.night(st.hour, st.minute)
    local best = 7 * K.sc
    local cx, cy = st.curX, st.curY
    for i, m in ipairs(Mk.list()) do
      if m.region == rid then
        local h = st.flat and 0 or Mdl.heightAt(st.region, m.x, m.z)
        local gx, gy, depth = Rd.project(m.x, h, m.z)
        if gx then
          local s = max(3.4, min(7, 85 / depth))
          local r = s * 0.55 * K.sc
          local hx, hy = gx, gy - s * 1.45 * K.sc
          -- (its stem down to the spot, and the spot)
          K.col(SHADOW, 0.3)
          G.ellipse("fill", gx, gy, r * 0.55, r * 0.22)
          K.col(WHITE, 0.8)
          G.setLineWidth(max(1, 0.4 * K.sc))
          G.line(gx, gy, hx, hy + r)
          if night > 0.05 then
            G.setBlendMode("add")
            K.col(MARK_C[m.kind] or MARK_C.flag, 0.4 * night)
            G.circle("fill", hx, hy, r * 2.1)
            K.col(WHITE, 0.25 * night)
            G.circle("fill", hx, hy, r * 1.4)
            G.setBlendMode("alpha")
          end
          drawBadge(m.kind, hx, hy, r, 1)
          local ux, uy = U(hx), V(hy)
          K.addHit(K.R(ux - s * 0.7, uy - s * 0.7, s * 1.4, s * 1.4), "win", A_MARK + i)
          if cx then
            local d = sqrt((gx - cx) ^ 2 + (gy - cy) ^ 2)
            if d < best then best, st.nearMark = d, m end
          end
        end
      end
    end
  end

  -- the spot's menu: a glass card beside the spot, a row each (the chosen one in the accent); Place
  -- Marker opens the four markers in it
  local MENU_DOT = { fly = ACCENT, waypoint = LINE_GLOW, clear = { 142, 142, 147 }, mark = MARK_C.star,
                     unmark = MARK_C.flag, zoom = WHITE }
  local function drawMenu(body)
    local m = st.menu
    if not m then return end
    local h0 = st.flat and 0 or Mdl.heightAt(st.region, m.x, m.z)
    local hx, hy = Rd.project(m.x, h0, m.z)
    local ux, uy = hx and U(hx) or body[1] + body[3] / 2, hy and V(hy) or body[2] + body[4] / 2
    local g = K.textScale() - 1
    local rowH = K.tap(MENU_ROW + g * 4)
    local w, h
    if m.pick then
      w, h = 84 + g * 20, 36 + g * 8
    else
      w, h = MENU_W + (K.textScale() - 1) * 22, m.n * rowH + 4
    end
    local x = ux + 8
    if x + w > body[1] + body[3] - M then x = ux - 8 - w end
    x = max(body[1] + M, min(body[1] + body[3] - M - w, x))
    local y = max(body[2] + M + 12, min(body[2] + body[4] - M - h - (opts.footer or 0), uy - h / 2))
    local b = K.R(x, y, w, h)
    glass(b, 5, 0.55)
    if not m.pick then
      for i = 1, m.n do
        local row = m.rows[i]
        local rb = K.R(b[1] + 2, b[2] + 2 + (i - 1) * rowH, b[3] - 4, rowH)
        if i == m.sel then
          K.col(ACCENT, 0.9)
          K.box("fill", rb, 3.5)
          K.grad(rb, 3.5, ACCENT_TOP, GLOSS0)
        end
        K.col(MENU_DOT[row] or WHITE)
        K.box("fill", K.R(rb[1] + 3.5, rb[2] + rowH / 2 - 1.6, 3.2, 3.2), 1.6)
        local words = T(ROW_WORD[row])
        K.bold(words, rb[1] + 9.5, rb[2] + (rowH - 4.6 * K.textScale() * 1.2) / 2 + 0.6,
          K.fit(words, 4.6, rb[3] - 12), WHITE)
        K.addHit(rb, "win", A_MENU + i)
      end
    else
      K.bold(T("map.mark.title"), b[1], b[2] + 2.5, K.fit(T("map.mark.title"), 4.2, b[3] - 6), WHITE, "center", b[3])
      local tile = (b[3] - 10) / 4
      for i, kind in ipairs(MARK_KINDS) do
        local tb = K.R(b[1] + 5 + (i - 1) * tile, b[2] + 10 + g * 2, tile, tile)
        if i == m.pickSel then
          K.col(WHITE, 0.16)
          K.box("fill", tb, 4)
          K.ring(tb, 4, WHITE, 0.7, 0.5)
        end
        local r = tile * 0.32 * K.sc * (i == m.pickSel and (0.95 + 0.08 * K.pulse()) or 0.9)
        drawBadge(kind, K.X(tb[1] + tb[3] / 2), K.Y(tb[2] + tb[4] / 2), r, 1)
        K.addHit(tb, "win", A_PICK + i)
      end
      local word = T(MARK_WORD[MARK_KINDS[m.pickSel]])
      K.text(word, b[1], b[2] + b[4] - 7 - g * 2, 4, SOFT, "center", b[3])
    end
  end

  -- the chosen place's name over its pin: a glass capsule pointing down at it
  local function drawLabel()
    local p = place()
    if not p then return end
    local lx, lz = p.x, p.z
    local ly = p.y or 0
    if p.kind == "route" or st.sel == 0 then lx, lz, ly = st.cx, st.cz, Mdl.heightAt(st.region, st.cx, st.cz) end
    local hx, hy, depth = Rd.project(lx, ly + 0.6, lz)
    if not hx then return end
    local fs = 4.6
    local tw = K.width(p.name, fs) + 8
    local rad = max(2.4, min(5.5, 60 / depth)) * 0.65
    local b = K.R(U(hx) - tw / 2, V(hy) - rad - 12, tw, 8.5)
    glass(b, 4.25, 0.5)
    local G = K.graphics()
    K.col(TINT, 0.7)
    local cx, by = K.X(b[1] + b[3] / 2), K.Y(b[2] + b[4])
    G.polygon("fill", cx - 1.6 * K.sc, by, cx + 1.6 * K.sc, by, cx, by + 1.8 * K.sc)
    K.bold(p.name, b[1], b[2] + 1.5, fs, WHITE, "center", b[3])
  end

  -- a capsule: a coloured dot and words (the card's facts) -> the x after it
  local function pill(x, y, dot, words, fs, fill, ink)
    local tw = K.width(words, fs)
    local w = tw + (dot and 8.4 or 5)
    local b = K.R(x, y, w, fs + 2.6)
    K.col(fill or PILL)
    K.box("fill", b, b[4] / 2)
    local tx = b[1] + 2.5
    if dot then
      K.col(dot)
      K.box("fill", K.R(tx, b[2] + (b[4] - 3) / 2, 3, 3), 1.5)
      tx = tx + 4.4
    end
    K.text(words, tx, b[2] + 1.15, fs, ink or WHITE)
    return x + w + 2
  end
  local function pillWidth(words, fs, dot) return K.width(words, fs) + (dot and 8.4 or 5) + 2 end
  -- a drawn tick (the default face has no check mark)
  local function tick(x, y, s, c)
    local G = K.graphics()
    K.col(c or GOOD)
    G.setLineWidth(max(1, s * 0.45 * K.sc))
    G.line(K.X(x - s), K.Y(y), K.X(x - s * 0.3), K.Y(y + s * 0.7), K.X(x + s), K.Y(y - s * 0.8))
  end
  -- ("Gym · Boulder Badge": made once per badge)
  local badgeWords = K.textCache(function(name) return T.f("map.gymBadge", name) end)

  local WX_WORD = { rain = "map.weather.rain", thunder = "map.weather.thunder", snow = "map.weather.snow",
                    fog = "map.weather.fog", ash = "map.weather.ash", sand = "map.weather.sand",
                    shade = "map.weather.shade", clouds = "map.weather.clouds" }
  local WX_DOT = { rain = { 120, 170, 255 }, thunder = { 160, 150, 255 }, snow = { 236, 242, 255 },
                   fog = { 200, 210, 226 }, ash = { 150, 146, 144 }, sand = { 236, 190, 110 },
                   shade = { 130, 140, 166 }, clouds = { 236, 242, 255 } }
  -- (Fly on its button; bigger text fitted inside the capsule's ends rather than out to its edges)
  local function flyWord(draw, fb, ink)
    local word = T("map.fly")
    if K.textScale() == 1 then return draw(word, fb[1], fb[2] + 2.6, 4.8, ink, "center", fb[3]) end
    local fs = K.fit(word, 4.8, fb[3] - 3)
    draw(word, fb[1] + 1.5, fb[2] + (fb[4] - fs * 1.2) / 2, fs, ink, "center", fb[3] - 3)
  end
  -- (reserve: the room the objectives' column takes at the right, the card narrowed beside it)
  local function drawCard(body, compact, reserve)
    local p = place()
    st.cardW = nil
    if not p then return end
    local x, y, w, h = body[1], body[2], body[3], body[4] - (opts.footer or 0)
    local cw = (w > 190 and not compact) and min(190, w * 0.6) or w - M * 2
    if reserve and reserve > 0 then cw = min(cw, w - M * 2 - reserve) end
    local facts = p.kind == "town" and (p.center or p.mart or p.hasGym or (p.extras and p.extras[1]))
    local ch = facts and 31 or 23
    -- (how far up the middle of the view above the card is, as a share of half the view)
    st.cardLift = ((opts.footer or 0) + M + ch) / max(1, body[4])
    local b = K.R(x + M, y + h - M - ch, cw, ch)
    st.cardX, st.cardY, st.cardW = b[1], b[2], b[3]
    glass(b, 6)
    local tx = b[1] + 5
    local flyable = mode == "fly" or (mode == "app" and st.flyMon ~= nil)
    local fw = (flyable and p.kind == "town") and 24 or 0
    local nw = b[3] - 10 - fw
    local fs = K.fit(p.name, compact and 5.8 or 6.6, nw)
    K.bold(p.name, tx, b[2] + 3, fs, WHITE)
    -- (visited or not; a landmark says what it is)
    local sy = b[2] + 3.6 + fs * 1.22
    local nx
    if p.kind == "route" then
      nx = pill(tx, sy, nil, T("map.route"), 3.8, PILL, SOFT)
    elseif p.kind ~= "town" then
      nx = pill(tx, sy, nil, T("map.landmark"), 3.8, LAND_FILL, LAND_INK)
    elseif p.visited then
      nx = pill(tx, sy, nil, T("map.visited"), 3.8, GOOD_FILL, GOOD)
      tick(nx + 1.5, sy + 3.3, 1.2)
      nx = nx + 5
    else
      nx = pill(tx, sy, nil, T("map.notVisited"), 3.8, PILL, SOFT)
    end
    -- (its weather today, when it has any)
    local wk = st.wxBy[p]
    if wk and WX_WORD[wk] then
      local words = T(WX_WORD[wk])
      if nx + K.width(words, 3.8) + 8.4 < b[1] + b[3] - 4 - fw then pill(nx, sy, WX_DOT[wk], words, 3.8, PILL, SOFT) end
    end
    -- (the facts as capsules: Center, Mart, the Gym and its badge; a town's own landmark)
    if facts then
      local fy = sy + 8.2
      local center, mart = T("map.center"), T("map.mart")
      local gym = p.badgeName and badgeWords(p.badgeName) or T("map.gym")
      local need = (p.center and pillWidth(center, 3.8, true) or 0) + (p.mart and pillWidth(mart, 3.8, true) or 0)
        + (p.hasGym and pillWidth(gym, 3.8, true) + (p.badgeOwned and 3 or 0) or 0)
      if need > b[3] - 10 then center, mart, gym = T("map.centerShort"), T("map.martShort"), T("map.gym") end
      local cx = tx
      if p.center then cx = pill(cx, fy, CENTER_C, center, 3.8) end
      if p.mart then cx = pill(cx, fy, MART_C, mart, 3.8) end
      if p.hasGym then
        cx = pill(cx, fy, p.badgeOwned and UI.yellow or GYM_C, gym, 3.8)
        if p.badgeOwned then tick(cx + 1.5, fy + 3.2, 1.2) end
      end
      if not p.center and not p.mart and not p.hasGym and p.extras and p.extras[1] then
        pill(cx, fy, LAND_INK, p.extras[1].name, 3.8)
      end
    end
    if fw > 0 then
      local fh = K.tap(11)
      local fb = K.R(b[1] + b[3] - fw - 4, b[2] + 4, fw, fh)
      if p.canFly then
        K.col(ACCENT)
        K.box("fill", fb, 5.5)
        K.grad(fb, 5.5, ACCENT_TOP, GLOSS0)
        K.ring(fb, 5.5, WHITE, 0.35, 0.4)
        flyWord(K.bold, fb, WHITE)
      else
        K.col(PILL)
        K.box("fill", fb, 5.5)
        flyWord(K.text, fb, SOFT)
      end
      K.addHit(fb, "win", A_FLY)
    end
  end

  -- (two objectives lists with the same rows, ticked the same)
  local function sameObjectives(a, b)
    if a == b then return true end
    if not (a and b) or #a ~= #b then return false end
    for i = 1, #a do
      local x, y = a[i], b[i]
      if x.kind ~= y.kind or x.label ~= y.label or x.done ~= y.done or x.hidden ~= y.hidden then return false end
    end
    return true
  end
  -- the place's objectives (env.objectives, the mod option Map Objectives): its story, gyms, key items, people and
  -- shops (asked again on another place, and every two seconds: a box ticked meanwhile)
  local function objectivesList(clock)
    local O = env.objectives
    local p = place()
    if not (O and p) then return nil end
    local mode = O.mode()
    if mode == "off" then return nil end
    if st.objOf ~= p or st.objMode ~= mode or clock - (st.objAt or -10) > 2 then
      -- (another place: its card closed again)
      if st.objOf ~= p then st.objOpen, st.objMore = false, 0 end
      st.objOf, st.objMode, st.objAt = p, mode, clock
      local ok, list = pcall(O.at, p.id, session(), mode == "spoilers")
      list = ok and list or nil
      -- (the same rows as before: the old list kept, so its wrapped lines are too)
      if not sameObjectives(st.objList, list) then st.objList = list end
    end
    return st.objList
  end
  local OBJ_TOP, OBJ_W, OBJ_CARD_H, OBJ_CARD_MIN = 18, 86, 31, 100
  -- (wide: when the room above the place's card can't hold them all, a column at the right from under the map's
  -- buttons down to the foot, the card narrowed beside it -> the room it takes; upright, or the card too narrow
  -- then: none)
  local function objectivesReserve(body, list)
    local O = env.objectives
    if not (O and list and #list > 0) then return 0 end
    local x, y, w, h = body[1], body[2], body[3], body[4] - (opts.footer or 0)
    if h > w then return 0 end
    local ow = min(OBJ_W, w * 0.4)
    local above = (h - M - OBJ_CARD_H - 3) - OBJ_TOP
    local okL, lines = pcall(O.view.lines, list, ow)
    local okH, need = pcall(O.view.height, okL and lines or list, ow, 1e6)
    if not okH or need <= above then return 0 end
    if w - M * 3 - ow < OBJ_CARD_MIN then return 0 end
    return ow + M
  end
  -- (a window at the top right, under the map's buttons, down to the place's card, or to the foot when there's
  -- room beside it; upright: across the top, its entries in columns; opened: as wide as the map and down to its
  -- foot, over the place's card)
  local function drawObjectives(body, clock)
    local O = env.objectives
    local list = st.objList
    if not (O and list and place() and st.cardW and st.objOf == place()) then
      st.objMore, st.objOpen = 0, false
      return
    end
    local x, y, w, h = body[1], body[2], body[3], body[4] - (opts.footer or 0)
    local top = y + OBJ_TOP
    local ow, ox, bottom
    if st.objOpen then
      ow, ox, bottom = w - M * 2, x + M, y + h - M
    else
      ow = h > w and w - M * 2 or min(OBJ_W, w * 0.4)
      ox = x + w - M - ow
      bottom = (ox >= st.cardX + st.cardW + M - 0.01) and (y + h - M) or (st.cardY - 3)
    end
    -- (too long for the room: its shops and people run on together, made again only when the list or the room changes)
    local room = bottom - top
    if O.view.fit and (st.objFitOf ~= list or st.objFitW ~= ow or st.objFitH ~= room or st.objFitS ~= K.textScale()) then
      st.objFitOf, st.objFitW, st.objFitH, st.objFitS = list, ow, room, K.textScale()
      local ok, got = pcall(O.view.fit, list, ow, room)
      st.objFit = ok and got or list
    end
    if O.view.fit and st.objFit then list = st.objFit end
    local oh = O.view.height(list, ow, room)
    -- (a single row is just under 22)
    if oh < 20 then
      st.objMore = 0
      return
    end
    -- (a tap on the card: open when some don't fit, closed again when open)
    local hit = (st.objOpen or (st.objMore or 0) > 0) and A_OBJ or nil
    st.objMore = O.view.draw(list, ox, top, ow, oh, clock, glass, hit) or 0
  end

  -- the loading screen: the sky over the sea, a glass card in the middle, its bar filling (eased, so it
  -- never jumps back), and the first time a word on why
  local LOAD_TOP, LOAD_FOOT = { 64, 112, 190 }, { 20, 44, 98 }
  local BAR_BACK, BAR_FILL, BAR_TOP = { 255, 255, 255, 0.16 }, { 10, 132, 255 }, { 255, 255, 255, 0.35 }
  local function drawLoading(body, dt)
    local L = st.loading
    local want, fresh = loadingProgress(L)
    if fresh ~= nil then L.fresh = fresh end
    L.shown = max(L.shown, L.shown + (want - L.shown) * min(1, dt * 8))
    local x, y, w, h = body[1], body[2], body[3], body[4]
    K.grad(K.R(x, y, w, h), 0, LOAD_TOP, LOAD_FOOT)
    local cw = min(150, w - M * 4)
    local first = L.fresh == true
    local ch = first and 31 or 23
    local b = K.R(x + (w - cw) / 2, y + (h - ch) / 2, cw, ch)
    glass(b, 6)
    K.bold(T("map.loading"), b[1], b[2] + 4, 5.6, WHITE, "center", b[3])
    local bar = K.R(b[1] + 8, b[2] + 13.5, b[3] - 16, 3.4)
    K.col(BAR_BACK)
    K.box("fill", bar, 1.7)
    local fw = max(3.4, bar[3] * min(1, L.shown))
    local fill = K.R(bar[1], bar[2], fw, bar[4])
    K.col(BAR_FILL)
    K.box("fill", fill, 1.7)
    -- (its gloss a plain band: a gradient's mesh is kept per size, and this one grows every frame)
    K.col(BAR_TOP)
    K.box("fill", K.R(fill[1] + 0.8, fill[2] + 0.5, max(0, fw - 1.6), 1.1), 0.55)
    if first then
      local words = T("map.loadingFirst")
      K.text(words, b[1] + 4, b[2] + 21, K.fit(words, 3.6, b[3] - 8), SOFT, "center", b[3] - 8)
    end
  end

  -- why the map couldn't be drawn in 3D (render.lua's R.problem: the GPU's or the engine's own words),
  -- for a while after it's first seen, so a device's failure can be read off the screen. Its lines made
  -- once, when the words change
  local PROBLEM_FOR = 12
  local function drawProblem(body, clock)
    local why = Rd.problem and Rd.problem()
    if not why then return end
    local w = min(220, body[3] - M * 4)
    local g = K.textScale() - 1
    if why ~= st.problem or st.problemG ~= g then
      if why ~= st.problem then st.problemAt = clock end
      st.problem, st.problemG = why, g
      local lines, line = {}, ""
      local flat = why:gsub("%s+", " ")
      for word in flat:gmatch("%S+") do
        local try = line == "" and word or (line .. " " .. word)
        if K.width(try, 3.4) > w - 10 and line ~= "" then
          lines[#lines + 1] = line
          line = word
          if #lines == 3 then break end
        else
          line = try
        end
      end
      if #lines < 3 and line ~= "" then lines[#lines + 1] = line end
      st.problemLines = lines
    end
    if clock - st.problemAt > PROBLEM_FOR then return end
    local lines = st.problemLines
    local step = 4.6 + g * 3.4
    local h = 11 + g * 4.4 + #lines * step
    local b = K.R(body[1] + (body[3] - w) / 2, body[2] + M + 16, w, h)
    glass(b, 5, 0.55)
    K.bold(T("map.problem"), b[1] + 5, b[2] + 3 + g * 2.2, g > 0 and K.fit(T("map.problem"), 4.4, w - 10) or 4.4, WHITE)
    for i = 1, #lines do
      K.text(lines[i], b[1] + 5, b[2] + 4 + g * 4.4 + i * step, 3.4, SOFT)
    end
  end

  -- the region's capsule (top left; tap: the next), "Fly to where?" (Fly), "you" and the compass
  -- (top right: back to the player; north up)
  local function drawChips(body)
    local G = K.graphics()
    local x, y, w = body[1], body[2], body[3]
    local d = st.regions[st.ri]
    local name = d and T(d.key) or ""
    local many = #st.regions > 1
    local tw = K.width(name, 4.6) + (many and 14 or 9)
    -- (a phone: a finger's height, all of them)
    local ch = K.navH(10)
    local o = (ch - 10) / 2
    local b = K.R(x + M, y + M, tw, ch)
    glass(b, ch / 2)
    K.bold(name, b[1] + 4.5, b[2] + 2 + o, 4.6, WHITE)
    if many then
      K.chevron(b[1] + b[3] - 5, b[2] + ch / 2, 3.4, SOFT, 1)
      K.addHit(b, "win", A_REGION)
    end
    if mode == "fly" then
      local fw = K.width(W.title, 4.6) + 10
      local fb = K.R(x + w / 2 - fw / 2, y + M, fw, 10)
      glass(fb, 5, 0.55, ACCENT)
      K.bold(W.title, fb[1], fb[2] + 2, 4.6, WHITE, "center", fb[3])
    end
    local right = x + w - M
    if st.player then
      local mb = K.R(right - ch, y + M, ch, ch)
      glass(mb, ch / 2)
      K.col(BEAM)
      G.circle("fill", K.X(mb[1] + ch / 2), K.Y(mb[2] + ch / 2), 1.7 * K.sc)
      K.col(WHITE, 0.9)
      G.setLineWidth(max(1, 0.5 * K.sc))
      G.circle("line", K.X(mb[1] + ch / 2), K.Y(mb[2] + ch / 2), 3 * K.sc)
      K.addHit(mb, "win", A_ME)
      right = right - ch - 2
    end
    -- (3D | 2D: the flat map and back)
    local fb = K.R(right - ch - 3, y + M, ch + 3, ch)
    glass(fb, ch / 2, st.flat and 0.55 or 0.4, st.flat and ACCENT or nil)
    K.bold(st.flat and "2D" or "3D", fb[1], fb[2] + 2.2 + o, 4.4, WHITE, "center", fb[3])
    K.addHit(fb, "win", A_FLAT)
    right = right - ch - 5
    if st.flat then return end
    -- (the compass: the needle points where north is on the screen)
    local cb = K.R(right - ch, y + M, ch, ch)
    glass(cb, ch / 2)
    local c = st.cam
    local ax, ay = Rd.project(c.x, c.y, c.z)
    local nx, ny = Rd.project(c.x, c.y, c.z - 1)
    if ax and nx then
      local dx, dy = nx - ax, ny - ay
      local l = sqrt(dx * dx + dy * dy)
      if l > 0 then dx, dy = dx / l, dy / l end
      local cx, cy, r = K.X(cb[1] + ch / 2), K.Y(cb[2] + ch / 2), 0.36 * ch * K.sc
      local px, py = -dy * r * 0.32, dx * r * 0.32
      K.col(BEAM)
      G.polygon("fill", cx + dx * r, cy + dy * r, cx + px, cy + py, cx - px, cy - py)
      K.col(WHITE, 0.85)
      G.polygon("fill", cx - dx * r, cy - dy * r, cx + px, cy + py, cx - px, cy - py)
    end
    K.addHit(cb, "win", A_NORTH)
  end

  function W.draw(body, clock)
    local dt = st.lastT and max(0, min(0.1, clock - st.lastT)) or 0
    st.lastT = clock
    if st.loading then
      stepLoading()
      if st.loading then
        st.three = false
        K.scissor(body)
        drawLoading(body, dt)
        return
      end
    end
    if not st.region then return end
    -- (its drawing kept on disk couldn't be read here: built afresh, the bar meanwhile)
    if st.region.keptFailed and st.region.world then
      local r, ri = st.region, st.ri
      r.keptFailed = nil
      local p = place()
      if Mdl.forget then
        Mdl.forget(r.id)
        whenReady(r.id, function()
          setRegion(ri, p and p.id or nil)
          aim(true)
        end)
        if st.loading then return end
      end
    end
    if clock - st.liveAt >= 1 or clock < st.liveAt then
      st.liveAt = clock
      refreshLive()
    end
    stepCursor(dt)
    stepCamera(dt)
    stepStorm(dt)
    stepWeather(dt)
    local rect = st.rect
    rect.x, rect.y, rect.w, rect.h = K.X(body[1]), K.Y(body[2]), body[3] * K.sc, body[4] * K.sc
    local G = K.graphics()
    K.scissor(body)
    if st.flat then
      -- (the flat map: the camera's distance as how much of it shows, the cursor in the middle)
      local c = st.cam
      Rd.flatCamera(c.x, c.z, c.dist * 0.42, rect)
      st.three = false
      if not Rd.drawPicture(G, st.region, rect) then Rd.drawLand(G, st.region, rect) end
    else
      Rd.camera(st.cam, rect)
      st.three = Rd.draw(G, st.region, rect, clock, Rd.night(st.hour, st.minute), Rd.dusk(st.hour, st.minute),
        st.storm.grow > 0 and st.storm or nil, st.wx, st.sky)
    end
    -- (its own canvas came and went: the scissor set again for the target we're on)
    K.rescissor()
    -- (a tap on the land anywhere: under every other hit)
    K.addHit(K.R(body[1], body[2], body[3], body[4]), "win", A_GROUND)
    drawStorm(clock)
    -- (the waypoint's line, signs and beacon in their own colours on every theme: dark mode's mapping
    -- turned the line's light core dark)
    K.themeHold(true)
    drawRoute(clock)
    K.themeHold(false)
    drawPins(clock)
    K.themeHold(true)
    drawHms()
    drawDest(clock)
    K.themeHold(false)
    drawCursor(clock)
    drawMarks(clock)
    drawLabel()
    local compact = body[3] < 150 or body[4] < 110
    drawChips(body)
    drawProblem(body, clock)
    st.cardLift = 0
    drawCard(body, compact, objectivesReserve(body, objectivesList(clock)))
    drawObjectives(body, clock)
    drawMenu(body)
    -- (a waypoint set while the routes were still being worked out: on with them, then set)
    if st.finding and env.gps then
      pcall(env.gps.work, LOAD_SLICE)
      if env.gps.ready() then
        local m = st.finding
        st.finding = nil
        setWaypoint(m)
      elseif not st.toast then
        toastOf("map.route.finding", false)
      end
    end
    if st.toast and not K.toast(st.toast, clock, K.R(body[1], body[2], body[3], body[4] - 34 - (opts.footer or 0)),
        UI.red, UI.green, UI.hud) then
      st.toast = nil
    end
  end

  start()
  return W
end
