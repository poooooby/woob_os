-- The land between the places on a DS game's 3D map. The games fill the squares between their routes with one block of
-- trees (or of bare rock) over and over, never seen from the ground; from above that's a carpet with square corners. Here
-- the land is made instead: a coast that rounds the real places off, hills that start from their own edges' heights, woods
-- thick beside the routes and thinning out into meadow, a few lakes. Numbers only: the drawing is the two map3d_land.lua's,
-- with the game's own pictures of grass, sand, rock and a single tree.
--
--   Wilds.edges() -> E: a block's edges read from its own drawn ground, the picture on top telling land from water
--     E.triangle(key, x1, y1, z1, x2, y2, z2, x3, y3, z3, water)   in the game's units about the block's middle
--     E.at(key, side, k) -> height (map units) | nil, water    E.covered(key) -> 0 .. 1
--     E.has(key, i, j) -> the height on that cell of its 8 x 8 | nil, water
--   Wilds.blue(r, g, b) -> is a picture of this colour water
--
--   W = Wilds.make({ cols, rows, seed, sea, square(cx, cz) -> kind, rise(cx, cz) -> height | nil, rocky, edge(cx, cz, side, k) -> height, wet,
--               sort(x, z) -> 0 .. 1 | nil, pads = { { x0, z0, x1, z1, y } }, breathe })
--     kind: "real" a block of the game's own, drawn as it is ; "part" one with ground on some of it alone (has(cx, cz, i, j) ->
--       the height of it on a cell of its 8 x 8 | nil, water) ; "isle" one with nothing but sea round it ; "wood" forest or
--       rock filler, land here ; "clear" the game's own open sea, or kept free for a bridge or a
--       city on the water ; nil nothing known: sea, or land when
--       it has land all round
--     rise: how high the filler stood, and how rocky it was (bare rock, 1: the mountains) ; edge: a real block's side (1 north, 2 east, 3 south,
--       4 west) at k = 0 .. 8 along it (west to east, north to south)
--     sort: which of the woods grows there ; pads: rectangles kept free of trees, their ground at y
--   W.heightAt(x, z) -> the ground there, in map units    W.solid(x, z) -> is it land
--   W.chunks -> { { c0, r0, c1, r1, x, z, reach, trees = { first, last } }, ... }: CHUNK x CHUNK blocks each
--   W.ground(chunk, fn)     fn(base, x, y, z, nx, ny, nz, shade, grass) for each corner of each triangle; base 1 grass,
--                           2 sand, 3 rock; grass: how much of it lies over sand or rock (0 when base is 1)
--   W.trees = { n, x = {}, y = {}, z = {}, size = {}, kind = {} (0 .. 1: which of the woods it's of) }
--
-- Map units: a block is two.

local floor, max, min, sqrt, huge = math.floor, math.max, math.min, math.sqrt, math.huge
local BLOCK, N, CHUNK = 2, 8, 3
local STEP = BLOCK / N               -- (a corner of the ground every four tiles)
local LATTICE = BLOCK / 16           -- (a tree every two tiles, as the games plant them)
local REACH = 4.4                    -- (lands closer together than twice this grow into one)

local function smooth(a, b, x)
  local t = max(0, min(1, (x - a) / (b - a)))
  return t * t * (3 - 2 * t)
end

local function make(o)
  local cols, rows, sea = o.cols, o.rows, o.sea or 0
  local breathe = o.breathe or function() end
  local W, H = cols * N + 1, rows * N + 1
  local size = W * H
  local seed = o.seed or 1

  -- ------- noise: the same for the same cart, always
  local function hash(ix, iz)
    local h = (ix * 1619 + iz * 31337 + seed * 6971) % 65521
    h = (h * h + 7919 * (ix % 251) + 104729 * (iz % 241) + 12345) % 2147483647
    h = (h % 46337) * 46349 + floor(h / 46337) * 40693
    h = (h % 65521) * (h % 65521) + floor(h / 65521)
    return h % 65521 / 65521
  end
  local function value(x, z)
    local ix, iz = floor(x), floor(z)
    local fx, fz = x - ix, z - iz
    fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
    local a, b, c, d = hash(ix, iz), hash(ix + 1, iz), hash(ix, iz + 1), hash(ix + 1, iz + 1)
    return a + (b - a) * fx + (c - a) * fz + (a - b - c + d) * fx * fz
  end
  -- (-1 .. 1, three sizes of it; `at` keeps one use's from another's)
  local function noise(x, z, wide, at)
    x, z = x / wide + at * 17.3, z / wide + at * 31.7
    return (value(x, z) * 0.57 + value(x * 2.1 + 5.2, z * 2.1 + 1.3) * 0.29 + value(x * 4.3 + 9.1, z * 4.3 + 3.7) * 0.14) * 2 - 1
  end

  -- ------- the squares: what's real, what's land, what's sea
  local kinds, realAt = {}, {}
  for cz = 0, rows - 1 do
    for cx = 0, cols - 1 do
      local k = o.square(cx, cz)
      kinds[cz * cols + cx] = k
      realAt[cz * cols + cx] = k == "real" or k == "isle"
    end
  end
  local function real(cx, cz) return cx >= 0 and cz >= 0 and cx < cols and cz < rows and realAt[cz * cols + cx] end
  -- (nothing known, and the open sea reaches it)
  local open, queue = {}, {}
  local function reach(cx, cz)
    local i = cz * cols + cx
    if cx < 0 or cz < 0 or cx >= cols or cz >= rows or open[i] or kinds[i] and kinds[i] ~= "clear" then return end
    open[i] = true
    queue[#queue + 1] = i
  end
  for cx = 0, cols - 1 do reach(cx, 0) reach(cx, rows - 1) end
  for cz = 0, rows - 1 do reach(0, cz) reach(cols - 1, cz) end
  while #queue > 0 do
    local i = table.remove(queue)
    local cx, cz = i % cols, floor(i / cols)
    reach(cx - 1, cz) reach(cx + 1, cz) reach(cx, cz - 1) reach(cx, cz + 1)
  end
  -- (land to the north, the south, the west and the east of it: no sea of its own either)
  local function shut(cx, cz)
    local function met(dx, dz)
      local x, z = cx + dx, cz + dz
      while x >= 0 and z >= 0 and x < cols and z < rows do
        local k = kinds[z * cols + x]
        if k == "real" or k == "wood" or k == "part" then return true end
        x, z = x + dx, z + dz
      end
      return false
    end
    return met(0, -1) and met(0, 1) and met(-1, 0) and met(1, 0)
  end
  local closed = {}
  for cz = 0, rows - 1 do
    for cx = 0, cols - 1 do
      local i = cz * cols + cx
      if not kinds[i] and open[i] and shut(cx, cz) then closed[i] = true end
    end
  end
  for i in pairs(closed) do open[i] = nil end
  local function wood(cx, cz)
    if cx < 0 or cz < 0 or cx >= cols or cz >= rows then return false end
    local i = cz * cols + cx
    return kinds[i] == "wood" or kinds[i] == "part" or not kinds[i] and not open[i]
  end

  -- ------- how far each corner is from the nearest of some corners (exact, a row and a column at a time)
  local function distances(from)
    local d = {}
    for i = 0, size - 1 do d[i] = from[i] and 0 or 1e6 end
    local f, v, z = {}, {}, {}
    local function line(n, first, step)
      local k = 0
      v[0], z[0], z[1] = 0, -huge, huge
      for q = 0, n - 1 do f[q] = d[first + q * step] end
      for q = 1, n - 1 do
        local s
        repeat
          local p = v[k]
          s = ((f[q] + q * q) - (f[p] + p * p)) / (2 * q - 2 * p)
          if s <= z[k] then k = k - 1 else break end
        until false
        k = k + 1
        v[k], z[k], z[k + 1] = q, s, huge
      end
      k = 0
      for q = 0, n - 1 do
        while z[k + 1] < q do k = k + 1 end
        d[first + q * step] = (q - v[k]) * (q - v[k]) + f[v[k]]
      end
    end
    for i = 0, W - 1 do line(H, i, W) end
    breathe()
    for j = 0, H - 1 do line(W, j * W, 1) end
    for i = 0, size - 1 do d[i] = sqrt(d[i]) * STEP end
    breathe()
    return d
  end

  -- ------- the real blocks' edges: how high, and whether water comes up to them
  local fixed, dry, wet, pond = {}, {}, {}, {}
  local SIDES = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
  for cz = 0, rows - 1 do
    for cx = 0, cols - 1 do
      if real(cx, cz) then
        local isle = kinds[cz * cols + cx] == "isle"
        for s = 1, 4 do
          local bx, bz = cx + SIDES[s][1], cz + SIDES[s][2]
          if not real(bx, bz) then
            local out = bx < 0 or bz < 0 or bx >= cols or bz >= rows or open[bz * cols + bx]
            for k = 0, N do
              local i = cx * N + (s == 2 and N or s == 4 and 0 or k) + (cz * N + (s == 3 and N or s == 1 and 0 or k)) * W
              local h, water = o.edge(cx, cz, s, k)
              if isle then wet[i] = true
              -- (a lake up on the high ground is a height like any other)
              elseif water and h < sea + 0.12 then
                if out then wet[i] = true else pond[i] = true end
              else
                dry[i] = true
                fixed[i] = max(fixed[i] or -huge, h)
              end
            end
          end
        end
      end
    end
    breathe()
  end
  -- (one with ground on some of it alone: land goes on round what it has)
  local partly = {}
  for cz = 0, rows - 1 do
    for cx = 0, cols - 1 do
      if kinds[cz * cols + cx] == "part" then
        for j = 0, N - 1 do
          for i = 0, N - 1 do
            local h, water = o.has(cx, cz, i, j)
            if h then
              partly[(cz * N + j) * W + cx * N + i] = true
              for c = 0, 3 do
                local at = cx * N + i + c % 2 + (cz * N + j + floor(c / 2)) * W
                if water then wet[at] = true
                else
                  dry[at] = true
                  fixed[at] = max(fixed[at] or -huge, h)
                end
              end
            end
          end
        end
      end
    end
  end
  -- (dry on one side of a corner is dry)
  for i in pairs(dry) do wet[i], pond[i] = nil, nil end

  -- ------- the coast: the lands grown out until they meet and drawn back in again, less than they grew
  local land, inside = {}, {}
  for i in pairs(dry) do land[i] = true end
  for cz = 0, rows - 1 do
    for cx = 0, cols - 1 do
      local isWood, isReal = wood(cx, cz), real(cx, cz)
      if isWood or isReal then
        local a, b = isReal and 0 or 3, isReal and N or N - 3
        for j = a, b do
          for i = a, b do
            local at = cx * N + i + (cz * N + j) * W
            if isReal then inside[at] = (inside[at] or 0) + 1 else land[at] = true end
          end
        end
      end
    end
  end
  local toLand = distances(land)
  local past = {}
  for i = 0, size - 1 do past[i] = toLand[i] >= REACH and not inside[i] end
  local depth = distances(past)
  local toDry, toWet, toPond = distances(dry), distances(wet), distances(pond)
  local clear = {}
  for cz = 0, rows - 1 do
    for cx = 0, cols - 1 do
      if kinds[cz * cols + cx] == "clear" then
        local function free(dx, dz)
          local x, z = cx + dx, cz + dz
          return x >= 0 and z >= 0 and x < cols and z < rows and kinds[z * cols + x] == "clear"
        end
        -- (their middles: the shore's own from there out)
        for j = 0, N do
          for i = 0, N do
            local dx, dz = i < 3 and -1 or i > N - 3 and 1 or 0, j < 3 and -1 or j > N - 3 and 1 or 0
            if free(dx, dz) and free(dx, 0) and free(0, dz) then clear[cx * N + i + (cz * N + j) * W] = true end
          end
        end
      end
    end
  end
  local toClear = distances(clear)

  -- how far in from the shore each corner is (under none: out at sea), in units, more or less
  local inland = {}
  for j = 0, H - 1 do
    for i = 0, W - 1 do
      local at = j * W + i
      local x, z = i * STEP, j * STEP
      local a = toDry[at]
      local fine = noise(x, z, 1.5, 1)
      local v = depth[at] - REACH + 0.75 + noise(x, z, 6, 2) * 1.1 + fine * 0.4
      -- (the edge of the map is no edge of the land)
      v = min(v, min(x, z, (W - 1) * STEP - x, (H - 1) * STEP - z) * 0.9 - 0.5 + fine * 0.45 + noise(x, z, 4, 14) * 0.7)
      v = max(v, 0.5 - a + fine * 0.18)
      -- lakes, well away from anything
      local lake = noise(x, z, 5, 3)
      if a > 1.5 and lake > 0.3 then v = min(v, max((0.42 - lake) * 6, -1.2) + max(0, 2.4 - a) * 2) end
      -- (the water at a real block's edge goes on: the open sea's all the way, a river's a little)
      v = min(v, (toWet[at] - a) * 0.8 + (fine * 0.5 + noise(x, z, 3.5, 17) * 0.6) * min(1, a) + max(0, toWet[at] - 5) * 0.7)
      v = min(v, max(toPond[at] - 0.55 - fine * 0.25, (toPond[at] - a) * 0.8))
      v = min(v, max(toClear[at] - 0.85 + noise(x, z, 3.2, 15) * 0.7 + fine * 0.25, 0.3 - a))
      inland[at] = v
    end
    if j % 16 == 0 then breathe() end
  end

  -- (what's joined to no place at all is a sliver left between two rules: sea)
  do
    local joined, list = {}, {}
    local function join(at)
      if inland[at] > 0 and not joined[at] then joined[at] = true list[#list + 1] = at end
    end
    for i in pairs(dry) do join(i) end
    for _, p in ipairs(o.pads or {}) do join(floor((p[2] + p[4]) / 2 / STEP) * W + floor((p[1] + p[3]) / 2 / STEP)) end
    while #list > 0 do
      local at = table.remove(list)
      local i = at % W
      if i > 0 then join(at - 1) end
      if i < W - 1 then join(at + 1) end
      if at >= W then join(at - W) end
      if at < size - W then join(at + W) end
    end
    for i = 0, size - 1 do if inland[i] > 0 and not joined[i] then inland[i] = -0.4 end end
    breathe()
  end

  -- ------- the ground: from the real edges' own heights out into hills, down to the shore
  local rock, goal = {}, {}
  local risen, rocky = {}, {}
  for cz = -1, rows do
    for cx = -1, cols do
      local h, r
      if cx >= 0 and cz >= 0 and cx < cols and cz < rows and o.rise then h, r = o.rise(cx, cz) end
      risen[(cz + 1) * (cols + 2) + cx + 1], rocky[(cz + 1) * (cols + 2) + cx + 1] = h or false, r or 0
    end
  end
  local pads = o.pads or {}
  for j = 0, H - 1 do
    for i = 0, W - 1 do
      local at = j * W + i
      local x, z = i * STEP, j * STEP
      -- (the mountains: the bare blocks' heights, one into the next)
      local gx, gz = x / BLOCK - 0.5 + noise(x, z, 3, 4) * 0.5, z / BLOCK - 0.5 + noise(x, z, 3, 5) * 0.5
      local cx, cz = floor(gx), floor(gz)
      local up, weight = 0, 0
      for dz = 0, 1 do
        for dx = 0, 1 do
          local bx, bz = cx + dx, cz + dz
          local r = bx >= -1 and bz >= -1 and bx <= cols and bz <= rows and risen[(bz + 1) * (cols + 2) + bx + 1]
          if r then
            local w = (1 - math.abs(gx - bx)) * (1 - math.abs(gz - bz))
            up, weight = up + r * w, weight + w * rocky[(bz + 1) * (cols + 2) + bx + 1]
          end
        end
      end
      local far = smooth(0.6, 3, toDry[at])
      local hills = max(0, noise(x, z, 4.5, 6) + 0.25) * 0.55
      local ridges = 1 - math.abs(noise(x, z, 2.6, 7)) * 1.6
      rock[at] = weight
      goal[at] = sea + 0.05 + far * (hills * (1 - weight) + max(0, ridges) * weight * 0.95) + up * (0.75 + 0.35 * weight)
    end
    if j % 16 == 0 then breathe() end
  end
  local ground = {}
  for i = 0, size - 1 do ground[i] = fixed[i] or goal[i] end
  for _ = 1, 26 do
    for j = 0, H - 1 do
      local row = j * W
      for i = 0, W - 1 do
        local at = row + i
        if not fixed[at] then
          local l, r = i > 0 and ground[at - 1] or ground[at], i < W - 1 and ground[at + 1] or ground[at]
          local u, d = j > 0 and ground[at - W] or ground[at], j < H - 1 and ground[at + W] or ground[at]
          ground[at] = ((l + r + u + d) * 0.25 + goal[at] * 0.05) / 1.05
        end
      end
    end
    breathe()
  end
  for i = 0, size - 1 do
    if not fixed[i] then
      local v = inland[i]
      -- (a beach first, then up; steeper where rock comes down to the sea)
      local shore = v < 0 and v * 1.1 or v * 0.13 + v * v * (0.22 + rock[i] * 0.6)
      ground[i] = max(sea - 0.3, min(ground[i], sea + shore))
    end
  end
  -- (how far a spot is from a pad)
  local function off(p, x, z)
    local dx, dz = max(p[1] - x, x - p[3], 0), max(p[2] - z, z - p[4], 0)
    return sqrt(dx * dx + dz * dz)
  end
  for _, p in ipairs(pads) do
    for j = max(0, floor(p[2] / STEP) - 4), min(H - 1, floor(p[4] / STEP) + 5) do
      for i = max(0, floor(p[1] / STEP) - 4), min(W - 1, floor(p[3] / STEP) + 5) do
        local at = j * W + i
        local d = off(p, i * STEP, j * STEP)
        if not fixed[at] then
          local w = 1 - smooth(0.1, 0.9, d)
          ground[at] = ground[at] + (p[5] - ground[at]) * w
          if w > 0.5 then inland[at] = max(inland[at], 0.5) end
        end
      end
    end
  end

  local out = { chunks = {}, STEP = STEP }
  local function lerp(t, x, z)
    local gx, gz = max(0, min(W - 1.001, x / STEP)), max(0, min(H - 1.001, z / STEP))
    local i, j = floor(gx), floor(gz)
    local fx, fz, at = gx - i, gz - j, j * W + i
    -- (over the same two triangles the ground is drawn as)
    if fx >= fz then return t[at] + (t[at + 1] - t[at]) * fx + (t[at + W + 1] - t[at + 1]) * fz end
    return t[at] + (t[at + W + 1] - t[at + W]) * fx + (t[at + W] - t[at]) * fz
  end
  function out.heightAt(x, z) return max(sea, lerp(ground, x, z)) end
  function out.solid(x, z) return lerp(ground, x, z) > sea end

  -- ------- the woods
  local trees = { n = 0, x = {}, y = {}, z = {}, size = {}, kind = {} }
  local thick = {}                    -- (how wooded each corner is: the ground under trees is in their shade)
  local function woods(x, z)
    local v = lerp(inland, x, z)
    if v < 0.3 then return 0 end
    for _, p in ipairs(pads) do if off(p, x, z) < 0.1 then return 0 end end
    local a = lerp(toDry, x, z)
    local beside = 1 - smooth(0.25, 0.85 + noise(x, z, 2.2, 8) * 0.5, a)
    local clump = max(smooth(0.06, 0.32, noise(x, z, 3.4, 9)), 0.012)
    -- (few on bare rock, none up high)
    return max(beside, clump) * smooth(0.3, 0.5, v) * (1 - smooth(0.25, 0.6, lerp(rock, x, z)) * 0.93)
  end
  for i = 0, size - 1 do
    thick[i] = woods(i % W * STEP, floor(i / W) * STEP)
    if i % 4096 == 0 then breathe() end
  end
  local each = CHUNK * BLOCK / LATTICE
  for r0 = 0, rows - 1, CHUNK do
    for c0 = 0, cols - 1, CHUNK do
      local first = trees.n + 1
      for j = 0, each - 1 do
        for i = 0, each - 1 do
          local x, z = c0 * BLOCK + (i + 0.5) * LATTICE, r0 * BLOCK + (j + 0.5) * LATTICE
          local cx, cz = floor(x / BLOCK), floor(z / BLOCK)
          if cx < cols and cz < rows and not realAt[cz * cols + cx] and not partly[floor(z / STEP) * W + floor(x / STEP)] then
            local p = lerp(thick, x, z)
            local roll = hash(floor(x / LATTICE) + 7001, floor(z / LATTICE) + 3001)
            if p > 0.02 and roll < p then
              -- (in rows beside the routes, as the game's are; anywhere further off)
              local a = min(1, lerp(toDry, x, z) * 1.2)
              local k = trees.n + 1
              trees.n = k
              local jx = (hash(floor(x / LATTICE) + 101, floor(z / LATTICE)) - 0.5) * LATTICE * 0.7 * a
              local jz = (hash(floor(x / LATTICE), floor(z / LATTICE) + 101) - 0.5) * LATTICE * 0.7 * a
              trees.x[k], trees.z[k] = x + jx, z + jz
              trees.y[k] = lerp(ground, x + jx, z + jz)
              trees.size[k] = 1 + (hash(floor(x / LATTICE) + 211, floor(z / LATTICE) + 17) - 0.45) * 0.5 * a
              trees.kind[k] = o.sort and o.sort(x + noise(x, z, 2.5, 10) * 1.2, z + noise(x, z, 2.5, 16) * 1.2) or 0
            end
          end
        end
        breathe()
      end
      local c1, r1 = min(cols, c0 + CHUNK), min(rows, r0 + CHUNK)
      out.chunks[#out.chunks + 1] = { c0 = c0, r0 = r0, c1 = c1, r1 = r1, x = (c0 + c1) / 2 * BLOCK, z = (r0 + r1) / 2 * BLOCK,
                                      reach = sqrt((c1 - c0) ^ 2 + (r1 - r0) ^ 2) / 2 * BLOCK + 0.5, trees = { first, trees.n } }
    end
  end
  out.trees = trees

  -- ------- the ground's triangles
  -- (how it slopes as far as it shows: not on down under the water)
  local top = {}
  for i = 0, size - 1 do top[i] = max(ground[i], sea - 0.02) end
  local function normal(at)
    local i, j = at % W, floor(at / W)
    local l, r = top[i > 0 and at - 1 or at], top[i < W - 1 and at + 1 or at]
    local u, d = top[j > 0 and at - W or at], top[j < H - 1 and at + W or at]
    local x, z = (l - r) / (2 * STEP), (u - d) / (2 * STEP)
    local n = 1 / sqrt(x * x + z * z + 1)
    return x * n, n, z * n
  end
  local function grassOf(at)
    local _, ny = normal(at)
    local x, z = at % W * STEP, floor(at / W) * STEP
    return smooth(0.16, 0.42, inland[at] + noise(x, z, 0.9, 11) * 0.1) * smooth(0.62, 0.84, ny)
      * (1 - smooth(0.3, 0.75, rock[at] + noise(x, z, 1.7, 12) * 0.35))
  end
  local grass, shade = {}, {}
  for i = 0, size - 1 do
    grass[i] = grassOf(i)
    if fixed[i] then grass[i] = max(grass[i], 1 - smooth(0.55, 0.9, rock[i])) end
    local x, z = i % W * STEP, floor(i / W) * STEP
    -- (the game's light comes straight down on flat ground: the hills lit from the north-west, or they'd not be seen)
    local nx, _, nz = normal(i)
    shade[i] = max(0.62, min(1, 0.93 + noise(x, z, 2.4, 13) * 0.05 - (nx + nz) * 0.42)) * (1 - 0.16 * thick[i])
    if i % 4096 == 0 then breathe() end
  end
  local CORNERS = { 0, W + 1, 1, 0, W, W + 1 }
  function out.ground(chunk, fn)
    for j = chunk.r0 * N, chunk.r1 * N - 1 do
      for i = chunk.c0 * N, chunk.c1 * N - 1 do
        if not realAt[floor(j / N) * cols + floor(i / N)] and not partly[j * W + i] then
          local at = j * W + i
          local a, b, c, d = at, at + 1, at + W, at + W + 1
          if max(ground[a], ground[b], ground[c], ground[d]) > sea - 0.12 then
            local most, least = max(grass[a], grass[b], grass[c], grass[d]), min(grass[a], grass[b], grass[c], grass[d])
            local base = 1
            if least < 0.99 then
              local tall = max(top[a], top[b], top[c], top[d]) - min(top[a], top[b], top[c], top[d])
              -- (sand by the water, rock anywhere else the grass is thin)
              base = (tall > 0.17 or rock[a] + rock[d] > 0.8 or min(inland[a], inland[d]) > 0.6) and 3 or 2
            end
            for k = 1, 6 do
              local v = at + CORNERS[k]
              local nx, ny, nz = normal(v)
              fn(base, v % W * STEP, ground[v], floor(v / W) * STEP, nx, ny, nz, shade[v], base > 1 and most > 0.01 and grass[v] or 0)
            end
          end
        end
      end
    end
  end
  return out
end

-- ------- a real block's edges, from its triangles
local HALF, UNIT, INSET, CELL = 256, 256, 2, 512 / N
local AT = { {}, {} }
for s = 1, 4 do
  for k = 0, N do
    local along = max(-HALF + INSET, min(HALF - INSET, (k / N * 2 - 1) * HALF))
    AT[1][s * 16 + k] = s == 2 and HALF - INSET or s == 4 and INSET - HALF or along
    AT[2][s * 16 + k] = s == 3 and HALF - INSET or s == 1 and INSET - HALF or along
  end
end
local function edges()
  local E, tops, waters, covers = {}, {}, {}, {}
  function E.triangle(key, x1, y1, z1, x2, y2, z2, x3, y3, z3, water)
    local top = tops[key]
    if not top then top = {} tops[key], waters[key], covers[key] = top, {}, { n = 0 } end
    local x0, x9, z0, z9 = min(x1, x2, x3), max(x1, x2, x3), min(z1, z2, z3), max(z1, z2, z3)
    local lim = HALF - INSET
    -- (twice its area from above, against its whole: a wall is no ground)
    local d = (z2 - z3) * (x1 - x3) + (x3 - x2) * (z1 - z3)
    if d > -1e-3 and d < 1e-3 then return end
    local nx, nz = (y2 - y1) * (z3 - z1) - (z2 - z1) * (y3 - y1), (x2 - x1) * (y3 - y1) - (y2 - y1) * (x3 - x1)
    if nx * nx + nz * nz > d * d * 3 then return end
    -- (which of its cells have ground at all: the game leaves out what its camera never sees)
    local cover = covers[key]
    for j = max(0, floor((z0 + HALF) / CELL)), min(N - 1, floor((z9 + HALF) / CELL)) do
      for i = max(0, floor((x0 + HALF) / CELL)), min(N - 1, floor((x9 + HALF) / CELL)) do
        do
          local x, z = (i + 0.5) * CELL - HALF, (j + 0.5) * CELL - HALF
          local a = ((z2 - z3) * (x - x3) + (x3 - x2) * (z - z3)) / d
          local b = ((z3 - z1) * (x - x3) + (x1 - x3) * (z - z3)) / d
          if a >= -1e-3 and b >= -1e-3 and a + b <= 1.001 then
            local y, at = a * y1 + b * y2 + (1 - a - b) * y3, j * N + i
            if not cover[at] then cover.n = cover.n + 1 end
            if not cover[at] or y > cover[at] then cover[at], cover[at + N * N] = y, water and true or false end
          end
        end
      end
    end
    if x0 > -lim and x9 < lim and z0 > -lim and z9 < lim then return end
    for s = 1, 4 do
      for k = 0, N do
        local at = s * 16 + k
        local x, z = AT[1][at], AT[2][at]
        if x >= x0 and x <= x9 and z >= z0 and z <= z9 then
          local a = ((z2 - z3) * (x - x3) + (x3 - x2) * (z - z3)) / d
          local b = ((z3 - z1) * (x - x3) + (x1 - x3) * (z - z3)) / d
          if a >= -1e-3 and b >= -1e-3 and a + b <= 1.001 then
            local y = a * y1 + b * y2 + (1 - a - b) * y3
            if not top[at] or y > top[at] then top[at], waters[key][at] = y, water and true or false end
          end
        end
      end
    end
  end
  function E.at(key, s, k)
    local top = tops[key]
    local y = top and top[s * 16 + k]
    if not y then return nil, false end
    return y / UNIT, waters[key][s * 16 + k]
  end
  -- how much of it has ground, 0 .. 1 ; how high a cell of it is (i, j = 0 .. 7)
  function E.covered(key) return covers[key] and covers[key].n / (N * N) or 0 end
  function E.has(key, i, j)
    local cover = covers[key]
    local y = cover and cover[j * N + i]
    if y then return y / UNIT, cover[j * N + i + N * N] end
  end
  return E
end
local function blue(r, g, b) return b - r > 0.3 and b - g > 0.05 end

return { make = make, edges = edges, blue = blue, N = N }
