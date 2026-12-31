-- Black / White's land for the 3D map: the game's own outdoor models -- the ground of each 32 x 32 tile block and the
-- buildings, trees and signs on it -- as the engine's own scene decodes them (a scene of ours, never the field's), put
-- together as one mesh a block, their pictures in array textures, lit by the area's own light for the time of day.
--
--   Land = land(host, Gd, { log, clock() -> hour, minute })
--   nat = Land.region(cells, { season, sea = zone, open = { { x0, z0, x1, z1, y }, ... }, field })   handed to src/map3d/render.lua as region.native, the interface
--     of src/gen4/map3d_land.lua: prepare / ready / progress / problem / good / draw / limit / release
--   cells = { { index, zone, x, y, z, scale, cos, sin, save, trim }, ... }: the block, the zone whose pictures it wears,
--     where its middle is (map units), how big it is drawn (1: to scale) and turned, the save its look follows, and what
--     of it to leave out (src/gen5/map3d.lua)
--
-- Map units: 16 tiles are one, a block two; the game's own units (16 a tile) are divided by 256.

local floor, max, min, abs, sqrt = math.floor, math.max, math.min, math.abs, math.sqrt
local UNIT, BLOCK = 256, 2
local LAYERS, SMALL = 256, 3         -- (the layers every GPU with array textures has; how many arrays of small pictures)
local SEA = 106                      -- (the block of nothing but open sea)
local CELL, SHEET = 64, 1024         -- (the pictures read back many at a time, each in a square of a sheet)

-- (40 bytes a vertex; "facing": the normal, then lit (1), water (2), partly seen through (4); "look": the picture's
-- layer and set, the lamps that light it, its wrap (3 x 3); "mat": how it takes light: diffuse, ambient, of its own)
local FORMAT = {
  { "VertexPosition", "float", 3 },
  { "VertexTexCoord", "float", 2 },
  { "VertexColor", "byte", 4 },
  { "VertexFacing", "byte", 4 },
  { "VertexLook", "byte", 4 },
  { "VertexMat", "byte", 4 },
}

local SOURCE = [[
#pragma language glsl3
#ifdef GL_ES
#if defined(VERTEX) || defined(GL_FRAGMENT_PRECISION_HIGH)
#define WHP highp
#else
#define WHP mediump
#endif
#else
#define WHP
#endif
varying WHP vec2 vUV;
varying vec3 vLight;
varying WHP vec4 vLook;   // the picture's layer, its set, the wrap each way
varying vec2 vKind;       // water, partly seen through
varying vec4 vTint;
#ifdef VERTEX
attribute vec4 VertexFacing;
attribute vec4 VertexLook;
attribute vec4 VertexMat;
uniform mat4 uViewProj;
uniform vec4 uOrigin;     // the block's middle, how big
uniform vec2 uTurn;
uniform vec3 uLampDir[4];
uniform vec3 uLampRGB[4];
vec2 turned(vec2 v) { return vec2(v.x * uTurn.x + v.y * uTurn.y, v.y * uTurn.x - v.x * uTurn.y); }
vec4 position(mat4 transform_projection, vec4 p) {
  vec4 f = floor(VertexFacing * 255.0 + 0.5);
  float w = f.w;
  float mixed = floor(w / 4.0 + 0.001);
  w -= mixed * 4.0;
  float water = floor(w / 2.0 + 0.001);
  float lit = w - water * 2.0;
  vec4 l = floor(VertexLook * 255.0 + 0.5);
  float wv = floor(l.w / 3.0 + 0.001);
  vLook = vec4(l.xy, l.w - wv * 3.0, wv);
  vKind = vec2(water, mixed);
  vUV = VertexTexCoord.xy;
  vTint = VertexColor;
  vLight = vec3(1.0);
  if (lit > 0.5) {
    vec3 n = normalize(f.xyz / 127.5 - 1.0);
    n.xz = turned(n.xz);
    vec3 sum = VertexMat.zzz;
    float mask = l.z;
    for (int i = 0; i < 4; i++) {
      float on = mod(mask, 2.0);
      mask = floor(mask / 2.0);
      if (on > 0.5) sum += uLampRGB[i] * (VertexMat.x * max(0.0, -dot(n, uLampDir[i])) + VertexMat.y);
    }
    vLight = min(sum, vec3(1.0));
  }
  vec3 at = p.xyz * uOrigin.w;
  at.xz = turned(at.xz);
  return uViewProj * vec4(at + uOrigin.xyz, 1.0);
}
#endif
#ifdef PIXEL
uniform ArrayImage uSmall0;
uniform ArrayImage uSmall1;
uniform ArrayImage uSmall2;
uniform ArrayImage uBig;
uniform WHP float uTime;
uniform float uPass;      // 1 what is solid, 2 what is seen through
WHP float wrapped(WHP float u, float way, float px) {
  if (way < 0.5) return clamp(u, 0.5 / px, 1.0 - 0.5 / px);
  if (way < 1.5) return u;
  WHP float m = mod(u, 2.0);
  return clamp(m > 1.0 ? 2.0 - m : m, 0.5 / px, 1.0 - 0.5 / px);
}
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  float set = floor(vLook.y + 0.5);
  float px = set > 2.5 ? 64.0 : 32.0;
  WHP vec2 uv = vUV;
  if (vKind.x > 0.5) uv += vec2(sin(uTime * 0.7 + uv.y * 3.1), cos(uTime * 0.55 + uv.x * 2.7)) * 0.045;
  WHP vec3 at = vec3(wrapped(uv.x, floor(vLook.z + 0.5), px), wrapped(uv.y, floor(vLook.w + 0.5), px), floor(vLook.x + 0.5));
  vec4 p;
  if (set > 2.5) p = Texel(uBig, at);
  else if (set > 1.5) p = Texel(uSmall2, at);
  else if (set > 0.5) p = Texel(uSmall1, at);
  else p = Texel(uSmall0, at);
  p.a *= vTint.a;
  if (uPass < 1.5) {
    if (p.a < (vKind.y > 0.5 ? 0.95 : 0.42)) discard;
    p.a = 1.0;
  } else if (p.a < 0.02 || (vKind.y > 0.5 && p.a >= 0.95)) discard;
  return vec4(p.rgb * vTint.rgb * vLight, p.a);
}
#endif
]]

return function(H, Gd, deps)
  deps = deps or {}
  local engine = H.engine
  local Land = {}
  local function clock() return love and love.timer and love.timer.getTime() or os.clock() end

  local shader, tried, trouble = nil, false, nil
  local function getShader(G)
    if tried then return shader end
    tried = true
    local kinds = G.getTextureTypes and G.getTextureTypes()
    if kinds and not kinds.array then
      trouble = "no array textures on this GPU"
      return nil
    end
    local ok, sh = pcall(G.newShader, SOURCE)
    if ok then shader = sh else trouble = "the land's shader: " .. tostring(sh) end
    if trouble and deps.log then deps.log("the map's %s", trouble) end
    return shader
  end

  -- (what's clear given the picture's own colour, or the smaller copies far off would darken at the edges)
  local function fillClear(data, size)
    local n, r, g, b, clear = 0, 0, 0, 0, false
    for y = 0, size - 1 do
      for x = 0, size - 1 do
        local pr, pg, pb, pa = data:getPixel(x, y)
        if pa > 0.5 then n, r, g, b = n + 1, r + pr, g + pg, b + pb elseif pa == 0 then clear = true end
      end
    end
    if not clear or n == 0 then return end
    r, g, b = r / n, g / n, b / n
    for y = 0, size - 1 do
      for x = 0, size - 1 do
        local _, _, _, pa = data:getPixel(x, y)
        if pa == 0 then data:setPixel(x, y, r, g, b, 0) end
      end
    end
  end

  local WRAP = { clamp = 0, clampzero = 0, ["repeat"] = 1, mirroredrepeat = 2 }
  local QUAD = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 0 }, { 1, 1 }, { 0, 1 } }

  function Land.region(cells, o)
    local nat = { cells = cells, season = o.season }
    local job, done, failed, share = nil, false, nil, 0
    local slice = { start = 0, budget = 0.004 }
    local meshes, images, sea = {}, nil, nil

    local function breathe()
      if coroutine.running() and clock() - slice.start > slice.budget then coroutine.yield() end
    end

    local function build(G)
      local Scene, field = engine("src.core.game5.field.Scene"), o.field
      if not (Scene and field) then error("no land here", 0) end
      -- (a scene of our own over the map's own field: the live ones' blocks change with the story)
      local scene = Scene.new(field)
      scene.season = o.season

      -- the blocks, each made once: their parts, and every picture on them
      local order, made, pics, list = {}, {}, {}, {}
      local wet = {}                         -- (the pictures the open sea is made of)
      local function picture(im)
        if im and not pics[im] then
          list[#list + 1] = im
          pics[im] = { n = #list }
        end
        return im
      end
      -- (a place fitted in has what stood round it in the game: its own sea, the sky painted on a wall, roads that lead
      -- nowhere. trim: { under = parts no higher than this, across = { x0, x1 } only what is between them, behind = what
      -- is further north, wide = what is wider })
      local function trimmed(part, m, trim)
        local x0, x1, y0, y1, z0, z1 = 1e9, -1e9, 1e9, -1e9, 1e9, -1e9
        for i = 1, part.mesh:getVertexCount() do
          local x, y, z = part.mesh:getVertex(i)
          x, y, z = x + m.x, y + m.y, z + m.z
          x0, x1, y0, y1, z0, z1 = min(x0, x), max(x1, x), min(y0, y), max(y1, y), min(z0, z), max(z1, z)
        end
        if y1 <= (trim.under or -1e9) or z1 <= (trim.behind or -1e9) or x1 - x0 >= (trim.wide or 1e9) then return true end
        if y1 - y0 > 150 and (x1 - x0 < 10 and z1 - z0 > 400 or z1 - z0 < 10 and x1 - x0 > 400) then return true end
        return trim.across ~= nil and (x0 < trim.across[1] or x1 > trim.across[2])
      end
      local function partsOf(index, zone, save, trim)
        local out = {}
        local ok, models = pcall(scene.block, scene, index, zone, save)
        if not ok then
          if deps.log then deps.log("the map's block %d: %s", index, tostring(models)) end
          return out
        end
        for _, m in ipairs(models) do
          for _, part in ipairs(m.parts) do
            if not (part.alpha and part.alpha <= 0) and not m.smoke and not m.scripted and not (trim and trimmed(part, m, trim)) then
              local im = picture(part.mesh:getTexture())
              local wu, wv = "clamp", "clamp"
              if im then wu, wv = im:getWrap() end
              out[#out + 1] = { part = part, model = m, image = im, wrap = (WRAP[wu] or 0) + 3 * (WRAP[wv or wu] or 0) }
            end
          end
        end
        return out
      end
      local seas = {}
      for i, c in ipairs(cells) do
        local zone = field:zone(field:mapName(c.zone))
        c.key = zone and c.index .. "/" .. zone.area .. (c.trim and "/" .. c.zone or "") or nil
        if zone and not made[c.key] then
          if not seas[zone.area] and not zone.indoor then
            seas[zone.area] = partsOf(SEA, zone, c.save)
            for _, e in ipairs(seas[zone.area]) do if e.image then wet[e.image] = true end end
          end
          made[c.key] = partsOf(c.index, zone, c.save, c.trim)
          order[#order + 1] = c.key
        end
        share = 0.4 * i / #cells
        breathe()
      end

      -- the pictures: drawn many to a sheet, read back a sheet at a time, those alike kept once
      local sets, byPixels = {}, {}
      for s = 0, SMALL do sets[s] = {} end
      local function keep(data, big)
        local px = data:getString()
        local got = byPixels[px]
        if got then
          data:release()
          return got
        end
        local set = SMALL
        if not big then
          set = 0
          while set < SMALL - 1 and #sets[set] >= LAYERS do set = set + 1 end
        end
        if #sets[set] >= LAYERS then
          data:release()
          return { 0, 0, false }
        end
        fillClear(data, big and 64 or 32)
        sets[set][#sets[set] + 1] = data
        got = { #sets[set] - 1, set, false }
        byPixels[px] = got
        return got
      end
      local white = love.image.newImageData(32, 32)
      white:mapPixel(function() return 1, 1, 1, 1 end)
      local blank = keep(white, false)
      local across = SHEET / CELL
      local sheet = #list > 0 and G.newCanvas(SHEET, SHEET, { dpiscale = 1 }) or nil
      for first = 1, #list, across * across do
        local last = min(#list, first + across * across - 1)
        -- (put back by hand before the pop: a pop restores the scissor for whatever canvas is bound)
        local was = G.getCanvas()
        G.push("all")
        G.reset()
        G.setCanvas(sheet)
        G.clear(0, 0, 0, 0)
        G.setBlendMode("replace", "premultiplied")
        for i = first, last do
          local im, at = list[i], i - first
          local w, h = im:getDimensions()
          local size = (w > 32 or h > 32) and 64 or 32
          im:setWrap("clamp", "clamp")
          G.draw(im, at % across * CELL, floor(at / across) * CELL, 0, size / w, size / h)
        end
        G.setCanvas(was)
        G.pop()
        local data = sheet:newImageData()
        for i = first, last do
          local im, at = list[i], i - first
          local w, h = im:getDimensions()
          local big = w > 32 or h > 32
          local size = big and 64 or 32
          local one = love.image.newImageData(size, size)
          one:paste(data, 0, 0, at % across * CELL, floor(at / across) * CELL, size, size)
          pics[im].at = keep(one, big)
          if wet[im] then pics[im].at[3] = true end
        end
        data:release()
        share = 0.4 + 0.2 * last / #list
        breathe()
      end
      if sheet then sheet:release() end

      -- one mesh of a block's parts: the solid ones, or those seen through
      local function counts(e, through)
        local p = e.part
        if through then return p.blended end
        return not p.blended or p.mixed
      end
      local function meshOf(parts, through)
        local n = 0
        for _, e in ipairs(parts) do if counts(e, through) then n = n + e.part.mesh:getVertexCount() end end
        if n == 0 then return nil end
        local m = G.newMesh(FORMAT, n, "triangles", "static")
        local k = 0
        for _, e in ipairs(parts) do
          if counts(e, through) then
            local p, at = e.part, e.model
            local cos, sin = math.cos(at.angle), math.sin(at.angle)
            local pic = e.image and pics[e.image].at or blank
            local wrap = e.wrap or 0
            local code = (p.lit and 1 or 0) + (pic[3] and 2 or 0) + (p.mixed and 4 or 0)
            local d, a, own = p.diffuse, p.ambient, p.emission
            local md, ma, mo = (d[1] + d[2] + d[3]) / 93, (a[1] + a[2] + a[3]) / 93, (own[1] + own[2] + own[3]) / 93
            for i = 1, p.mesh:getVertexCount() do
              local x, y, z, u, v, r, g, b, _, nx, ny, nz = p.mesh:getVertex(i)
              x, z = x * cos + z * sin, z * cos - x * sin
              nx, nz = nx * cos + nz * sin, nz * cos - nx * sin
              k = k + 1
              m:setVertex(k, (x + at.x) / UNIT, (y + at.y) / UNIT, (z + at.z) / UNIT, u, v, r, g, b, p.alpha,
                (nx + 1) / 2, (ny + 1) / 2, (nz + 1) / 2, code / 255,
                pic[1] / 255, pic[2] / 255, (p.lamps or 1) / 255, wrap / 255, md, ma, mo, 0)
              if k % 512 == 0 then breathe() end
            end
          end
        end
        return m
      end
      nat.count = 0
      for i, key in ipairs(order) do
        meshes[key] = { solid = meshOf(made[key], false), through = meshOf(made[key], true) }
        nat.count = nat.count + 1
        share = 0.6 + 0.3 * i / #order
        breathe()
      end
      -- (the open sea's layers, laid where there's no block: some towns' beaches lie lower than it)
      local open
      do
        local z = field:zone(field:mapName(o.sea))
        open = z and seas[z.area]
      end
      if open and #open > 0 then
        local function laid(through)
          local flat = {}
          for _, e in ipairs(open) do if counts(e, through) then flat[#flat + 1] = e end end
          if #flat == 0 then return nil end
          local m, k = G.newMesh(FORMAT, 6 * #flat * #o.open, "triangles", "static"), 0
          for _, e in ipairs(flat) do
            local p, pic = e.part, e.image and pics[e.image].at or blank
            local x1, y1, _, u1, _, r, g, b = p.mesh:getVertex(1)
            local per = 1
            for v = 2, 3 do
              local x2, _, _, u2 = p.mesh:getVertex(v)
              if abs(x2 - x1) > 1 then per = max(per, abs(u2 - u1) / abs(x2 - x1) * UNIT) end
            end
            local d, a, own = p.diffuse, p.ambient, p.emission
            for _, w in ipairs(o.open) do for _, q in ipairs(QUAD) do
              local x, z = w[1] + (w[3] - w[1]) * q[1], w[2] + (w[4] - w[2]) * q[2]
              k = k + 1
              m:setVertex(k, x, (y1 + e.model.y) / UNIT + (w[5] or 0), z, x * per, z * per, r, g, b, p.alpha, 0.5, 1, 0.5,
                ((p.lit and 1 or 0) + 2 + (p.mixed and 4 or 0)) / 255, pic[1] / 255, pic[2] / 255, (p.lamps or 1) / 255, 4 / 255,
                d[1] / 31, a[1] / 31, own[1] / 31, 0)
            end end
          end
          return m
        end
        sea = { solid = laid(false), through = laid(true) }
      end

      -- the pictures' arrays, now that every one is known
      images = {}
      for set = 0, SMALL do
        local layers, size = sets[set], set == SMALL and 64 or 32
        if #layers == 0 then layers[1] = love.image.newImageData(size, size) end
        local img = G.newArrayImage(layers, { mipmaps = true })
        for _, d in ipairs(layers) do d:release() end
        img:setFilter("linear", "nearest")
        pcall(img.setMipmapFilter, img, "linear", 0)
        img:setWrap("repeat", "repeat")
        images[set] = img
        share = 0.9 + 0.1 * (set + 1) / (SMALL + 1)
        breathe()
      end
      nat.pictures = { #list, #sets[0], #sets[1], #sets[2], #sets[SMALL] }
      -- (the engine's own copies, let go)
      local gone = {}
      local function free(x) if x and not gone[x] then gone[x] = true pcall(x.release, x) end end
      for _, parts in pairs(made) do for _, e in ipairs(parts) do free(e.part.mesh) end end
      for _, im in ipairs(list) do free(im) end
    end

    function nat.ready() return done end
    function nat.progress() return done and 1 or share end
    function nat.problem() return failed or trouble end
    function nat.prepare(G, budget)
      if done then return false end
      if not (G and G.newMesh and G.newArrayImage and G.newCanvas) then return false end
      if not getShader(G) then done = true return false end
      if not job then job = coroutine.create(function() build(G) end) end
      slice.start, slice.budget = clock(), budget or 0.004
      local ok, err = coroutine.resume(job)
      if not ok then
        failed = "the land: " .. tostring(err)
        if deps.log then deps.log("the map's land failed: %s", tostring(err)) end
      end
      if coroutine.status(job) == "dead" then job, done = nil, true end
      return not done
    end
    function nat.good() return done and images ~= nil and not failed and shader ~= nil end
    function nat.limit() end
    function nat.release()
      for _, m in pairs(meshes) do
        if m.solid then m.solid:release() end
        if m.through then m.through:release() end
      end
      if sea and sea.solid then sea.solid:release() end
      if sea and sea.through then sea.through:release() end
      for _, img in pairs(images or {}) do img:release() end
      meshes, images, sea, done, job, share = {}, nil, nil, false, nil, 0
    end

    -- ------- the drawing
    local DIR, RGB = { { 0, -1, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }, { { 0.6, 0.6, 0.6 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }
    local list, entryAt = nil, -1
    -- (the game's own table of the area's light, by the clock and the season)
    local function light()
      local h, m = 12, 0
      if deps.clock then h, m = deps.clock() end
      local minute = (tonumber(h) or 12) * 60 + (tonumber(m) or 0)
      if minute == entryAt then return end
      entryAt = minute
      local L, g = engine("src.core.game5.field.Light"), H.game()
      if list == nil then
        local ok, got = pcall(function()
          local z = g.field:zone(g.field:mapName(o.sea))
          return L.table(Gd.cart(), L.tables, L.member(g.field, z, o.season))
        end)
        list = ok and got or false
      end
      if not list then return end
      local ok, i = pcall(L.pick, list, o.season, minute)
      local entry = ok and list[i]
      if not entry then return end
      for k = 1, 4 do
        local l = entry.lamps[k]
        for c = 1, 3 do DIR[k][c], RGB[k][c] = l.dir[c], l.on and l.color[c] / 31 or 0 end
      end
    end
    nat.light = function() light() return RGB, DIR end

    -- (which blocks are in view: the sides of the picture, from the projection's rows)
    local SIDE = { { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 } }
    local REACH = 1.9
    local function sides(vp)
      for i = 1, 4 do
        local row, sign = i <= 2 and 1 or 2, i % 2 == 1 and 1 or -1
        local a, b, c, d = vp[4] + sign * vp[row], vp[8] + sign * vp[4 + row], vp[12] + sign * vp[8 + row], vp[16] + sign * vp[12 + row]
        local l = sqrt(a * a + b * b + c * c)
        if l < 1e-9 then l = 1 end
        local s = SIDE[i]
        s[1], s[2], s[3], s[4] = a / l, b / l, c / l, d / l
      end
    end
    local function seen(x, z)
      for i = 1, 4 do
        local s = SIDE[i]
        if s[1] * x + s[3] * z + s[4] < -REACH then return false end
      end
      return true
    end
    local ORIGIN, TURN = { 0, 0, 0, 1 }, { 1, 0 }
    nat.drawn = 0
    function nat.draw(G, vp, t)
      if not nat.good() then return false end
      light()
      sides(vp)
      local sh = shader
      G.setShader(sh)
      sh:send("uViewProj", "column", vp)
      pcall(sh.send, sh, "uTime", t % 3600)
      sh:send("uLampDir", DIR[1], DIR[2], DIR[3], DIR[4])
      sh:send("uLampRGB", RGB[1], RGB[2], RGB[3], RGB[4])
      sh:send("uSmall0", images[0])
      sh:send("uSmall1", images[1])
      sh:send("uSmall2", images[2])
      sh:send("uBig", images[SMALL])
      G.setColor(1, 1, 1, 1)
      G.setMeshCullMode("none")
      local n = 0
      for pass = 1, 2 do
        sh:send("uPass", pass)
        G.setDepthMode("lequal", pass == 1)
        local s = sea and (pass == 1 and sea.solid or pass == 2 and sea.through)
        if s then
          ORIGIN[1], ORIGIN[2], ORIGIN[3], ORIGIN[4], TURN[1], TURN[2] = 0, 0, 0, 1, 1, 0
          sh:send("uOrigin", ORIGIN)
          sh:send("uTurn", TURN)
          G.draw(s)
        end
        for i = 1, #cells do
          local c = cells[i]
          local m = c.key and meshes[c.key]
          m = m and (pass == 1 and m.solid or pass == 2 and m.through)
          if m and seen(c.x, c.z) then
            ORIGIN[1], ORIGIN[2], ORIGIN[3], ORIGIN[4] = c.x, c.y or 0, c.z, c.scale or 1
            TURN[1], TURN[2] = c.cos or 1, c.sin or 0
            sh:send("uOrigin", ORIGIN)
            sh:send("uTurn", TURN)
            G.draw(m)
            n = n + 1
          end
        end
      end
      nat.drawn = n
      G.setShader()
      return true
    end
    return nat
  end
  Land.BLOCK, Land.SEA = BLOCK, SEA
  return Land
end
