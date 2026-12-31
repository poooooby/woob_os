-- HeartGold / SoulSilver's land for the 3D map: the game's own outdoor models -- the ground of each 32 x 32 tile block
-- and the buildings, trees and signs standing on it -- decoded from the cart with the engine's own readers, their
-- pictures in array textures, lit by the game's own light for the time of day. One mesh per block of land (a block
-- used in many places is made once), drawn where the outdoor matrix puts it.
--
--   Land = land(host, Gd, { log, clock() -> hour, minute })
--   nat = Land.region(cells, wild)     a region's drawing, handed to src/map3d/render.lua as region.native:
--     nat.prepare(G, budget) -> true while there's more ; nat.ready() ; nat.progress() -> 0..1 ; nat.problem()
--     nat.draw(G, vp, eye, t, night, flat)  into the canvas bound (depth on), vp column-major
--     nat.limit(column | nil)  blocks east of it left out ; nat.release()
--   cells = { { cx, cz, area, model, altitude, edge, beside }, ... } (src/gen4/map3d.lua reads them; edge: how high
--     the block is along its north, east, south and west sides, beside: its neighbour there)
--   wild: the land made between the places (src/map3d/wilds.lua), over both regions, a region drawing its own columns of
--     it: { cols, rows, seed, c0, c1, sea, square(cx, cz), rise(cx, cz), cell(cx, cz), wood = a block of nothing but trees,
--     rock = one of bare rock, water = one of open sea, look = those to find the grass and the beach on (cells),
--     all = the table both regions share, the land kept in it once made }
--
-- Map units: 16 tiles are one, a block two; the game's own units (16 a tile) are divided by 256.

local floor, max, abs, sqrt = math.floor, math.max, math.abs, math.sqrt
local UNIT = 256
local BLOCK = 2
local LAYERS = 256            -- the layers every GPU with array textures has
-- (a square's two triangles; a block's sides: where each starts, its way along, the way it faces)
local QUAD = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 0 }, { 1, 1 }, { 0, 1 } }
local WALL = { { 0, 0, 1, 0, 0, -1 }, { 1, 0, 0, 1, 1, 0 }, { 0, 1, 1, 0, 0, 1 }, { 0, 0, 0, 1, -1, 0 } }
local WHITE_PIXEL = string.rep("\255", 4)

-- (32 bytes a vertex; "look": which picture by day and at night, low byte and set each; "facing": the normal, and in
-- its last byte the picture's wrap (3 x 3), water (9), lit (18))
local FORMAT = {
  { "VertexPosition", "float", 3 },
  { "VertexTexCoord", "float", 2 },
  { "VertexColor", "byte", 4 },
  { "VertexFacing", "byte", 4 },
  { "VertexLook", "byte", 4 },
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
varying float vWater;
varying vec4 vTint;
#ifdef VERTEX
attribute vec4 VertexFacing;
attribute vec4 VertexLook;
uniform mat4 uViewProj;
uniform vec3 uOrigin;
uniform float uNightNow;
uniform vec3 uLightDir[4];
uniform vec3 uLightRGB[4];
uniform vec3 uDiffuse;
uniform vec3 uAmbient;
uniform vec3 uEmission;
vec4 position(mat4 transform_projection, vec4 p) {
  vec4 f = floor(VertexFacing * 255.0 + 0.5);
  float w = f.w;
  float lit = floor(w / 18.0 + 0.001);
  w -= lit * 18.0;
  vWater = floor(w / 9.0 + 0.001);
  w -= vWater * 9.0;
  float wv = floor(w / 3.0 + 0.001);
  vec4 l = floor(VertexLook * 255.0 + 0.5);
  vLook = vec4(uNightNow > 0.5 ? l.zw : l.xy, w - wv * 3.0, wv);
  vUV = VertexTexCoord.xy;
  vTint = VertexColor;
  vLight = vec3(1.0);
  if (lit > 0.5) {
    vec3 n = normalize(f.xyz / 127.5 - 1.0);
    vec3 sum = uEmission;
    for (int i = 0; i < 4; i++)
      sum += uLightRGB[i] * (uDiffuse * max(0.0, -dot(n, uLightDir[i])) + uAmbient);
    vLight = min(sum, vec3(1.0));
  }
  return uViewProj * vec4(p.xyz + uOrigin, 1.0);
}
#endif
#ifdef PIXEL
uniform ArrayImage uSmallA;
uniform ArrayImage uSmallB;
uniform ArrayImage uBig;
uniform WHP float uTime;
uniform float uPass;      // 1 what is solid, 2 what is seen through
uniform vec3 uGrade;
WHP float wrapped(WHP float u, float way, float px) {
  if (way < 0.5) return clamp(u, 0.5 / px, 1.0 - 0.5 / px);
  if (way < 1.5) return u;
  WHP float m = mod(u, 2.0);
  return clamp(m > 1.0 ? 2.0 - m : m, 0.5 / px, 1.0 - 0.5 / px);
}
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  float set = floor(vLook.y + 0.5);
  float px = set > 1.5 ? 64.0 : 32.0;
  WHP vec2 uv = vUV;
  if (vWater > 0.5) uv += vec2(sin(uTime * 0.7 + uv.y * 3.1), cos(uTime * 0.55 + uv.x * 2.7)) * 0.045;
  WHP vec3 at = vec3(wrapped(uv.x, floor(vLook.z + 0.5), px), wrapped(uv.y, floor(vLook.w + 0.5), px), floor(vLook.x + 0.5));
  vec4 p;
  if (set > 1.5) p = Texel(uBig, at);
  else if (set > 0.5) p = Texel(uSmallB, at);
  else p = Texel(uSmallA, at);
  p.a *= vTint.a;
  if (uPass < 1.5) {
    if (p.a < 0.42) discard;
    p.a = 1.0;
  } else if (p.a < 0.02) discard;
  return vec4(p.rgb * vTint.rgb * vLight * uGrade, p.a);
}
#endif
]]

return function(H, Gd, deps)
  deps = deps or {}
  local engine = H.engine
  local Land = { wilds = deps.wilds }
  local function clock() return love and love.timer and love.timer.getTime() or os.clock() end

  -- ------- the shader, once for both regions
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

  -- ------- the pictures: each in a 32 or 64 pixel square (a small one enlarged whole), what's clear given the
  -- picture's own colour, or the smaller copies far off would darken at the edges
  local function filled(px)
    local n, r, g, b, clear = 0, 0, 0, 0, false
    for i = 1, #px, 4 do
      local a1, a2, a3, a4 = px:byte(i, i + 3)
      if a4 > 127 then n, r, g, b = n + 1, r + a1, g + a2, b + a3 elseif a4 == 0 then clear = true end
    end
    if not clear or n == 0 then return px end
    local put = string.char(floor(r / n), floor(g / n), floor(b / n), 0)
    local out, k = {}, 0
    for i = 1, #px, 4 do
      k = k + 1
      out[k] = px:byte(i + 3) == 0 and put or px:sub(i, i + 3)
    end
    return table.concat(out)
  end
  local function squared(px, w, h, size)
    if w == size and h == size then return px end
    local kx, ky, rows, n = size / w, size / h, {}, 0
    for y = 0, h - 1 do
      local row = px:sub(y * w * 4 + 1, (y + 1) * w * 4)
      if kx > 1 then
        local cells = {}
        for x = 0, w - 1 do cells[x + 1] = row:sub(x * 4 + 1, x * 4 + 4):rep(kx) end
        row = table.concat(cells)
      end
      for _ = 1, ky do n = n + 1 rows[n] = row end
    end
    return table.concat(rows)
  end

  function Land.region(cells, W)
    local nat = { cells = cells }
    if not deps.wilds then W = nil end
    local wilds = {}                       -- (the land between: a mesh or two a chunk)
    -- (the open sea's height, the lowest it lies: some of it stands high behind the cliffs west of Cianwood)
    for _, c in ipairs(cells) do
      if c.map == 0 and c.model == 209 and c.altitude < (nat.sea or 1e9) then nat.sea = c.altitude end
    end
    if W then nat.sea = W.sea end
    local job, done, failed, share = nil, false, nil, 0
    local slice = { start = 0, budget = 0.004 }
    local meshes, images, sea, east = {}, nil, nil, nil
    local wall, upTo = nil, {}

    local function breathe()
      if coroutine.running() and clock() - slice.start > slice.budget then coroutine.yield() end
    end

    local function build(G)
      local N = engine("src.core.game4.Nitro")
      local Props, Tracks = engine("src.core.game4.Props"), engine("src.core.game4.field.FieldTextures")
      local cart = Gd.cart()
      if not (N and Props and cart) then error("no land here", 0) end
      local okT, moving = pcall(function() return Tracks.parse(cart:member("a/1/3/9", 0)) end)
      moving = okT and moving or {}

      -- (the pictures' places: sets 0 and 1 the small, 2 the big, 256 each)
      local sets, known, byPixels = { [0] = {}, {}, {} }, {}, {}
      local function place(px, w, h)
        local big = w > 32 or h > 32
        local set = big and 2 or (#sets[0] < LAYERS and 0 or (#sets[1] < LAYERS and 1 or 2))
        local list = sets[set]
        if #list >= LAYERS then return 0, 0 end
        list[#list + 1] = squared(filled(px), w, h, set == 2 and 64 or 32)
        return #list - 1, set
      end
      place(WHITE_PIXEL, 1, 1)
      local function picture(bank, tag, tex, texture, palette)
        if not tex then return 0, 0 end
        local key = tag .. "/" .. texture .. "/" .. tostring(palette)
        local got = known[key]
        if not got then
          local px = N.pixels(bank, tex, bank.palettes[palette])
          local same = tex.width .. "x" .. tex.height .. px
          got = byPixels[same]
          if not got then
            local layer, set = place(px, tex.width, tex.height)
            got = { layer, set }
            byPixels[same] = got
          end
          known[key] = got
          breathe()
        end
        return got[1], got[2]
      end

      local areas = {}
      local function area(id)
        local a = areas[id]
        if not a then
          local r = Gd.reader(cart:member("a/0/4/2", id))
          local p = cart:member("a/0/7/0", r.u16(0))
          a = { id = id, ground = N.textures(cart:member("a/0/4/4", r.u16(2))), props = #p > 4 and N.textures(p) or nil, made = {} }
          areas[id] = a
        end
        return a
      end

      -- a model's parts: { vertices, its picture by day and night, wrap, seen through }
      local function named(mat, name) mat.name = name end
      local function partsOf(bytes, bank, tag, night)
        local out = {}
        N.model(bytes, bank, function(mat, tex, _, vertices)
          if #vertices == 0 then return end
          local l, s = picture(bank, tag, tex, mat.texture, mat.palette)
          local nl, ns = l, s
          local swap = night and night(mat)
          if swap and bank.textures[swap.texture] then
            nl, ns = picture(bank, tag, bank.textures[swap.texture], swap.texture, swap.palette or mat.palette)
          end
          local w = mat.wrap
          local function way(bits) return bits % 2 == 0 and 0 or (floor(bits / 4) % 2 == 1 and 2 or 1) end
          out[#out + 1] = { v = vertices, l = l, s = s, nl = nl, ns = ns, uv = mat.ownUV, alpha = mat.alpha,
                            code = way(w) + 3 * way(floor(w / 2)) + (mat.texture and moving[mat.texture] and 9 or 0),
                            name = mat.texture, water = mat.texture and moving[mat.texture] and true or false,
                            through = mat.alpha < 1 or (tex ~= nil and (tex.format == 1 or tex.format == 6)) }
        end, { normals = true, based = true, untextured = true, material = named })
        return out
      end
      -- (a prop: its joints at rest; its windows' pictures at night, where the game swaps them by the time of day)
      local function propOf(a, id)
        local got = a.made[id]
        if got ~= nil then return got end
        got = false
        if a.props then
          local ok, parts = pcall(function()
            local bytes = cart:member("a/0/4/0", id)
            local night
            local okC, clips = pcall(Props.clips, cart, true, id)
            if okC and clips.flags == 8 and clips[4] then
              local okL, clip = pcall(Props.load, cart, clips[4])
              if okL and clip and clip.tracks and not clip.joints then
                night = function(mat)
                  if not clip.tracks[mat.name] then return nil end
                  local okS, s = pcall(clip.sample, clip, 0, mat.name)
                  return okS and s and s.texture and s or nil
                end
              end
            end
            local list = partsOf(bytes, a.props, a.id .. "p", night)
            if Props.jointed(bytes) then
              for i, pose in ipairs(Props.new(cart, a.props, bytes):pose():skin()) do
                if list[i] and #pose.vertices == #list[i].v then list[i].at = pose.vertices end
              end
            end
            return list
          end)
          if ok then got = parts elseif deps.log then deps.log("the map's prop %d: %s", id, tostring(parts)) end
        end
        a.made[id] = got
        breathe()
        return got
      end

      -- one mesh of a list of { part, x, y, z }: the solid ones, or those seen through
      local function meshOf(list, through)
        local n = 0
        for _, e in ipairs(list) do if e[1].through == through then n = n + #e[1].v end end
        if n == 0 then return nil end
        local m = G.newMesh(FORMAT, n, "triangles", "static")
        local k = 0
        for _, e in ipairs(list) do
          local p, ox, oy, oz = e[1], e[2], e[3], e[4]
          if p.through == through then
            local uv, at = p.uv, p.at
            local sk = uv and uv.skew
            for i, v in ipairs(p.v) do
              local q = at and at[i] or v
              local tu, tv = v[4], v[5]
              if uv then
                tu, tv = tu * uv[1] + (sk and tv * sk[1] or 0) + uv[3], tv * uv[2] + (sk and tu * sk[2] or 0) + uv[4]
              end
              local nx, ny, nz = q[10] or v[10], q[11] or v[11], q[12] or v[12]
              local code = p.code + (nx and 18 or 0)
              k = k + 1
              m:setVertex(k, (q[1] + ox) / UNIT, (q[2] + oy) / UNIT, (q[3] + oz) / UNIT, tu, tv, v[6], v[7], v[8], p.alpha,
                ((nx or 0) + 1) / 2, ((ny or 1) + 1) / 2, ((nz or 0) + 1) / 2, code / 255,
                p.l / 255, p.s / 255, p.nl / 255, p.ns / 255)
              if k % 1024 == 0 then breathe() end
            end
          end
        end
        return m
      end

      -- the blocks, each made once
      local wanted, order = {}, {}
      local open, rock
      -- (a flat part: its height and how many times its picture goes across a map unit)
      local function laid(p, altitude)
        local v1, v2, v3 = p.v[1], p.v[2], p.v[3]
        local du = max(abs(v2[4] - v1[4]), abs(v3[4] - v1[4]))
        local dx = max(abs(v2[1] - v1[1]), abs(v3[1] - v1[1]))
        return { part = p, y = (v1[2] + altitude * 8) / UNIT, per = dx > 0 and du / dx * UNIT or 1 }
      end
      local function put(m, k, p, x, y, z, u, v, nx, ny, nz)
        local c = p.v[1]
        m:setVertex(k + 1, x, y, z, u, v, c[6], c[7], c[8], 1, (nx + 1) / 2, (ny + 1) / 2, (nz + 1) / 2,
          (4 + (p.water and 9 or 0) + (c[10] and 18 or 0)) / 255, p.l / 255, p.s / 255, p.nl / 255, p.ns / 255)
        return k + 1
      end
      for _, c in ipairs(cells) do
        c.key = c.model .. "/" .. c.area
        if not wanted[c.key] then
          wanted[c.key] = c
          order[#order + 1] = c
        end
      end
      for i, c in ipairs(order) do
        local a = area(c.area)
        local r = Gd.reader(cart:member("a/0/6/5", c.model))
        local objects = 20 + r.u16(18) + r.u32(0)
        local ground = objects + r.u32(4)
        local list = {}
        local wet
        for _, p in ipairs(partsOf(r.sub(ground, r.u32(8)), a.ground, a.id .. "g")) do
          list[#list + 1] = { p, 0, 0, 0 }
          wet = wet or p.water
        end
        -- (the block that is only open sea: its layers laid out as far as the eye goes, round the land)
        if not W and c.map == 0 and wet and not open then
          open = {}
          for _, e in ipairs(list) do open[#open + 1] = laid(e[1], nat.sea or c.altitude) end
        end
        -- (the bare rock's picture: the sides of blocks that stand over their neighbours)
        if not rock and list[1] and (list[1][1].name or ""):find("^cliff") then rock = laid(list[1][1], 0) end
        breathe()
        for at = objects, ground - 1, 48 do
          local parts = propOf(a, r.u32(at))
          if parts then
            local x, y, z = r.s32(at + 4) / 4096, r.s32(at + 8) / 4096, r.s32(at + 12) / 4096
            for _, p in ipairs(parts) do list[#list + 1] = { p, x, y, z } end
          end
        end
        meshes[c.key] = { solid = meshOf(list, false), through = meshOf(list, true) }
        share = i / #order * (W and 0.7 or 0.92)
        breathe()
      end
      -- ------- the land between the places
      local function groundOf(c)
        local a = area(c.area)
        local r = Gd.reader(cart:member("a/0/6/5", c.model))
        return partsOf(r.sub(20 + r.u16(18) + r.u32(0) + r.u32(4), r.u32(8)), a.ground, a.id .. "g")
      end
      if W then
        open = {}
        for _, p in ipairs(groundOf(W.water)) do open[#open + 1] = laid(p, nat.sea) end
        for _, p in ipairs(groundOf(W.rock)) do if not rock and (p.name or ""):find("^cliff") then rock = laid(p, 0) end end
      end
      -- (water by its picture's name in the cart, or by what moves; the ground: what has nothing clear in it)
      local clearIn = {}
      local function see(p)
        local id = p.s * 256 + p.l
        if clearIn[id] == nil then
          local px, n = sets[p.s][p.l + 1], 0
          for i = 4, px and #px or 0, 28 do if px:byte(i) < 128 then n = n + 1 end end
          clearIn[id] = n > 0
        end
        return clearIn[id]
      end
      local WET = { "^sea", "^river", "^pond", "^puddle", "^lake", "^water", "^umi", "^taki" }
      local function watery(p)
        if p.water then return true end
        for _, w in ipairs(WET) do if (p.name or ""):find(w) then return true end end
        return false
      end
      local function wildLand()
        local E, read = deps.wilds.edges(), {}
        local function readEdges(c)
          read[c.key or false] = true
          for _, p in ipairs(groundOf(c)) do
            local water = watery(p)
            if water or not see(p) and p.alpha >= 1 then
              for i = 1, #p.v - 2, 3 do
                local a, b, d = p.v[i], p.v[i + 1], p.v[i + 2]
                E.triangle(c.key, a[1], a[2], a[3], b[1], b[2], b[3], d[1], d[2], d[3], water)
              end
            end
            breathe()
          end
        end
        local seaY = (nat.sea or 0) * 8 / UNIT
        local wild = W.all.made
        if not wild then
          wild = deps.wilds.make({ cols = W.cols, rows = W.rows, seed = W.seed, sea = seaY, square = W.square, rise = W.rise, breathe = breathe,
            edge = function(cx, cz, s, k)
              local c = W.cell(cx, cz)
              c.key = c.model .. "/" .. c.area
              if not read[c.key] then readEdges(c) end
              local h, water = E.at(c.key, s, k)
              return (h or 0) + c.altitude * 8 / UNIT, water
            end })
          W.all.made = wild
        end
        nat.wild = wild
        share = 0.76
        breathe()

        -- (its pictures: the grass, the beach and the rock by their names in the cart, wherever they're used; the tree)
        local function named4(p, name) return (p.name or ""):find(name) ~= nil and not see(p) end
        local stuff, tree = {}, nil
        for _, p in ipairs(groundOf(W.rock)) do if named4(p, "^cliff") then stuff[3] = p end end
        for _, p in ipairs(groundOf(W.wood)) do if see(p) and not tree then tree = p end end
        for _, c in ipairs(W.look) do
          for _, p in ipairs(groundOf(c)) do
            if not stuff[1] and named4(p, "^grass01") then stuff[1] = p end
            if not stuff[2] and named4(p, "^beach01") then stuff[2] = p end
          end
          if stuff[1] and stuff[2] then break end
        end
        if not (stuff[1] and tree) then error("no grass, or no tree", 0) end
        stuff[2], stuff[3] = stuff[2] or stuff[1], stuff[3] or stuff[1]
        -- (one tree of the block of them: its picture leaning back, half as wide as the picture's square)
        local q1, y0, y1, zf, zb = tree.v[1], 1e9, -1e9, nil, nil
        for i = 1, 6 do
          local v = tree.v[i]
          if v[2] < y0 then y0, zf = v[2], v[3] end
          if v[2] > y1 then y1, zb = v[2], v[3] end
        end
        local lean, tall, wide = (zf - zb) / UNIT, (y1 - y0) / UNIT, 32 / UNIT

        local function corner(m, k, p, x, y, z, u, v, shade, a, nx, ny, nz, way)
          local c = p.v[1]
          m:setVertex(k, x, y, z, u, v, c[6] * shade, c[7] * shade, c[8] * shade, a, (nx + 1) / 2, (ny + 1) / 2, (nz + 1) / 2,
            ((way or 4) + (c[10] and 18 or 0)) / 255, p.l / 255, p.s / 255, p.nl / 255, p.ns / 255)
          if k % 512 == 0 then breathe() end
        end
        local trees, PER = wild.trees, 8
        local tn = { q1[10] or 0, q1[11] or 1, q1[12] or 0 }
        for i, c in ipairs(wild.chunks) do
          if c.c0 >= W.c0 and c.c1 <= W.c1 + 1 then
            local solid, overlaid, n, some = 0, 0, 0, false
            wild.ground(c, function(_, _, _, _, _, _, _, _, grass)
              solid, some = solid + 1, some or grass > 0
              if solid % 3 == 0 then overlaid, some = overlaid + (some and 3 or 0), false end
            end)
            local all = solid + max(0, c.trees[2] - c.trees[1] + 1) * 6
            if all > 0 then
              local m = G.newMesh(FORMAT, all, "triangles", "static")
              local g = overlaid > 0 and G.newMesh(FORMAT, overlaid, "triangles", "static") or nil
              local k, lap = 0, { {}, {}, {} }
              wild.ground(c, function(base, x, y, z, nx, ny, nz, shade, grass)
                k = k + 1
                corner(m, k, stuff[base], x, y, z, x * PER, (base == 3 and z - y or z) * PER, shade, 1, nx, ny, nz)
                if g then
                  local q = lap[(k - 1) % 3 + 1]
                  q[1], q[2], q[3], q[4], q[5], q[6], q[7], q[8] = x, y, z, nx, ny, nz, shade, grass
                  if k % 3 == 0 and max(lap[1][8], lap[2][8], lap[3][8]) > 0 then
                    for v = 1, 3 do
                      local w = lap[v]
                      n = n + 1
                      corner(g, n, stuff[1], w[1], w[2], w[3], w[1] * PER, w[3] * PER, w[7], w[8], w[4], w[5], w[6])
                    end
                  end
                end
              end)
              for t = c.trees[1], c.trees[2] do
                local s, x, y, z = trees.size[t], trees.x[t], trees.y[t], trees.z[t]
                for _, q in ipairs(QUAD) do
                  k = k + 1
                  corner(m, k, tree, x + (q[1] - 0.5) * wide * s, y + (1 - q[2]) * tall * s, z + lean / 2 - (1 - q[2]) * lean * s,
                    q[1] * 0.5, q[2], 1, 1, tn[1], tn[2], tn[3], 0)
                end
              end
              wilds[#wilds + 1] = { x = c.x, z = c.z, reach = c.reach, c0 = c.c0, solid = m, through = g }
            end
          end
          share = 0.76 + 0.16 * i / #wild.chunks
          breathe()
        end
      end
      if W then
        local ok, err = pcall(wildLand)
        if not ok and deps.log then deps.log("the land between: %s", tostring(err)) end
      end
      if open then
        local far = 400
        local m, k = G.newMesh(FORMAT, 6 * #open, "triangles", "static"), 0
        for _, o in ipairs(open) do
          for _, q in ipairs(QUAD) do
            local x, z = (q[1] * 2 - 1) * far, (q[2] * 2 - 1) * far
            k = put(m, k, o.part, x, o.y - 0.02, z, x * o.per, z * o.per, 0, 1, 0)
          end
        end
        sea = m
      end
      -- (where a block stands over the next one there's nothing in the game, which never looks that way: a wall of rock)
      if rock then
        local walls = {}
        for _, c in ipairs(cells) do
          for side = 1, 4 do
            local top, by = c.edge and c.edge[side], c.beside and c.beside[side]
            if top and top - (by or 0) > 0.01 then walls[#walls + 1] = { c, side, top, max(-0.05, (by or 0) - 0.1) } end
          end
        end
        table.sort(walls, function(p, q)
          if p[1].cx ~= q[1].cx then return p[1].cx < q[1].cx end
          if p[1].cz ~= q[1].cz then return p[1].cz < q[1].cz end
          return p[2] < q[2]
        end)
        if #walls > 0 then
          local m, k = G.newMesh(FORMAT, 6 * #walls, "triangles", "static"), 0
          for _, w in ipairs(walls) do
            local c, s, top, foot = w[1], WALL[w[2]], w[3], w[4]
            for _, q in ipairs(QUAD) do
              local x, z = (c.cx + s[1] + s[3] * q[1]) * BLOCK, (c.cz + s[2] + s[4] * q[1]) * BLOCK
              local y = q[2] == 0 and top or foot
              k = put(m, k, rock.part, x, y, z, (x + z) * rock.per, -y * rock.per, s[5], 0, s[6])
            end
            upTo[c.cx] = k
          end
          wall = m
        end
      end

      -- the pictures, now that every one is known
      images = {}
      for set = 0, 2 do
        local size, layers = set == 2 and 64 or 32, {}
        for i, px in ipairs(sets[set]) do
          layers[i] = love.image.newImageData(size, size, "rgba8", px)
        end
        if #layers == 0 then layers[1] = love.image.newImageData(size, size) end
        local img = G.newArrayImage(layers, { mipmaps = true })
        for _, d in ipairs(layers) do if d.release then d:release() end end
        img:setFilter("linear", "nearest")
        pcall(img.setMipmapFilter, img, "linear", 0)
        img:setWrap("repeat", "repeat")
        images[set] = img
        share = 0.92 + 0.08 * (set + 1) / 3
        breathe()
      end
      if deps.log and Land.PROFILE then
        deps.log("the land: %d blocks, %d + %d + %d pictures", #order, #sets[0], #sets[1], #sets[2])
      end
    end

    function nat.ready() return done end
    function nat.progress() return done and 1 or share end
    function nat.problem() return failed or trouble end
    function nat.prepare(G, budget)
      if done then return false end
      if not (G and G.newMesh and G.newArrayImage) then return false end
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
    -- (drawn at all: made, and nothing went wrong on the way)
    function nat.good() return done and images ~= nil and not failed and shader ~= nil end
    function nat.limit(column) east = column end
    function nat.release()
      for _, m in pairs(meshes) do
        if m.solid then m.solid:release() end
        if m.through then m.through:release() end
      end
      for _, m in ipairs(wilds) do
        m.solid:release()
        if m.through then m.through:release() end
      end
      wilds = {}
      if sea then sea:release() end
      if wall then wall:release() end
      for _, img in pairs(images or {}) do img:release() end
      meshes, images, sea, wall, upTo, done, job, share = {}, nil, nil, nil, {}, false, nil, 0
    end

    -- ------- the drawing

    local lighting, entry, entryAt = nil, nil, -1
    local DIR, RGB = { { 0, -1, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }, { { 1, 1, 1 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }
    local DIFFUSE, AMBIENT, EMISSION, GRADE = { 0.6, 0.6, 0.6 }, { 0.45, 0.45, 0.45 }, { 0, 0, 0 }, { 1, 1, 1 }
    -- (the game's own table of outdoor light, by the clock)
    local function light()
      local h, m = 12, 0
      if deps.clock then h, m = deps.clock() end
      local minute = (tonumber(h) or 12) * 60 + (tonumber(m) or 0)
      if minute == entryAt then return end
      entryAt = minute
      if not lighting then
        local L, cart = engine("src.core.game4.field.Lighting"), Gd.cart()
        lighting = L and cart and L.new(cart) or false
      end
      local ok, e = pcall(function() return lighting:at(1, minute * 60) end)
      if not (ok and type(e) == "table") then return end
      for i = 1, 4 do
        local l = e.lights[i]
        for k = 1, 3 do DIR[i][k], RGB[i][k] = l.dir[k], l.color[k] / 31 end
      end
      for k = 1, 3 do
        DIFFUSE[k], AMBIENT[k], EMISSION[k] = e.diffuse[k] / 31, e.ambient[k] / 31, e.emission[k] / 31
      end
    end
    nat.light = function() light() return DIFFUSE, AMBIENT, EMISSION, RGB, DIR end

    -- (which blocks are in view: the sides of the picture, from the projection's rows)
    local SIDE = { { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 } }
    local REACH = 1.75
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
    local function seen(x, y, z, reach)
      for i = 1, 4 do
        local s = SIDE[i]
        if s[1] * x + s[2] * y + s[3] * z + s[4] < -reach then return false end
      end
      return true
    end
    local ORIGIN = { 0, 0, 0 }
    nat.drawn = 0
    function nat.draw(G, vp, t, night)
      if not nat.good() then return false end
      light()
      sides(vp)
      local sh = shader
      G.setShader(sh)
      sh:send("uViewProj", "column", vp)
      pcall(sh.send, sh, "uTime", t % 3600)
      sh:send("uNightNow", night > 0.6 and 1 or 0)
      sh:send("uLightDir", DIR[1], DIR[2], DIR[3], DIR[4])
      sh:send("uLightRGB", RGB[1], RGB[2], RGB[3], RGB[4])
      sh:send("uDiffuse", DIFFUSE)
      sh:send("uAmbient", AMBIENT)
      sh:send("uEmission", EMISSION)
      sh:send("uGrade", GRADE)
      sh:send("uSmallA", images[0])
      sh:send("uSmallB", images[1])
      sh:send("uBig", images[2])
      G.setColor(1, 1, 1, 1)
      G.setMeshCullMode("none")
      G.setDepthMode("lequal", true)
      sh:send("uPass", 1)
      if sea then
        ORIGIN[1], ORIGIN[2], ORIGIN[3] = 0, 0, 0
        sh:send("uOrigin", ORIGIN)
        G.draw(sea)
        if wall then
          local n = nil
          if east then for cx = east, 0, -1 do n = n or upTo[cx] end end
          if n or not east then
            if n then wall:setDrawRange(1, n) else wall:setDrawRange() end
            G.draw(wall)
          end
        end
      end
      local n = 0
      for pass = 1, 2 do
        if pass == 2 then
          sh:send("uPass", 2)
          G.setDepthMode("lequal", false)
        end
        ORIGIN[1], ORIGIN[2], ORIGIN[3] = 0, 0, 0
        sh:send("uOrigin", ORIGIN)
        for i = 1, #wilds do
          local c = wilds[i]
          local m = pass == 1 and c.solid or pass == 2 and c.through
          if m and (not east or c.c0 <= east) and seen(c.x, 0, c.z, c.reach) then
            G.draw(m)
            n = n + 1
          end
        end
        for i = 1, #cells do
          local c = cells[i]
          local m = meshes[c.key]
          m = m and (pass == 1 and m.solid or pass == 2 and m.through)
          if m and (not east or c.cx <= east) then
            local x, y, z = (c.cx + 0.5) * BLOCK, c.altitude * 8 / UNIT, (c.cz + 0.5) * BLOCK
            if seen(x, y, z, REACH) then
              ORIGIN[1], ORIGIN[2], ORIGIN[3] = x, y, z
              sh:send("uOrigin", ORIGIN)
              G.draw(m)
              n = n + 1
            end
          end
        end
      end
      nat.drawn = n
      G.setShader()
      return true
    end
    return nat
  end

  return Land
end
