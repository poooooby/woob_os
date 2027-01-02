-- A move's class as a small mark, as the games since Diamond draw them: a burst (physical), rings (special), a turning
-- disc (status). White on a dark edge, like the words beside it. Each is painted once at the size it's asked for.
--
--   M = mark(K, Wd)   M.draw(class, cx, cy, size, a)   class 0 physical, 1 special, 2 status ; centre and size in units
--                     M.size(size)   how wide it comes out (the retro themes': whole dots)

local floor, max, min, abs, sqrt, atan2, pi = math.floor, math.max, math.min, math.abs, math.sqrt, math.atan2, math.pi
local EDGE = { 0.07, 0.08, 0.13 }
-- (the retro themes': seven dots across, a dot of edge round them)
local DOTS = {
  [0] = { "...#...", ".#.#.#.", "..###..", "#######", "..###..", ".#.#.#.", "...#..." },
  { "..###..", ".#...#.", "#.###.#", "#.###.#", "#.###.#", ".#...#.", "..###.." },
  { "..###..", ".###.#.", "####..#", "####..#", "###...#", ".##..#.", "..###.." },
}
local WIDE = 9
-- (how far out the burst's edge is, towards an angle: eight points)
local function star(x, y)
  local t = (atan2(y, x) / (pi / 4)) % 1
  return 0.56 + 0.44 * (abs(t - 0.5) * 2) ^ 1.25
end
-- a point of the mark, 1 its rim: on it, on its dark edge (`e` wide)
local function at(class, x, y, e)
  local r = sqrt(x * x + y * y)
  if class == 0 then
    local s = star(x, y)
    return r <= s, r <= s + e * 1.25
  end
  if r > 1 + e then return false, false end
  if r > 1 then return false, true end
  if class == 1 then return r >= 0.72 or r <= 0.42, true end
  if r >= 0.80 then return true, true end
  -- (two halves that turn into each other)
  local up, low = x * x + (y + 0.4) ^ 2 <= 0.16, x * x + (y - 0.4) ^ 2 <= 0.16
  return up or x < 0 and not low, true
end

return function(K, Wd)
  local M = {}
  local made = {}
  local function paint(class, n, dotted)
    local d = love.image.newImageData(n, n)
    if dotted then
      local rows = DOTS[class]
      local function on(x, y) local r = rows[y] return r ~= nil and r:sub(x, x) == "#" end
      d:mapPixel(function(x, y)
        if on(x, y) then return 1, 1, 1, 1 end
        if on(x - 1, y) or on(x + 1, y) or on(x, y - 1) or on(x, y + 1) or class > 0 and sqrt((x - 4) ^ 2 + (y - 4) ^ 2) < 3.6 then
          return EDGE[1], EDGE[2], EDGE[3], 1
        end
        return 0, 0, 0, 0
      end)
    else
      -- (nine looks at each dot, for a smooth rim)
      local e = max(0.16, 1.4 / (n / 2))
      local r = n / 2 / (1 + e * 1.25)
      d:mapPixel(function(x, y)
        local lit, seen = 0, 0
        for j = 1, 9 do
          local a, b = at(class, (x + ((j - 1) % 3 + 0.5) / 3 - n / 2) / r, (y + (floor((j - 1) / 3) + 0.5) / 3 - n / 2) / r, e)
          if a then lit = lit + 1 end
          if b then seen = seen + 1 end
        end
        if seen == 0 then return 0, 0, 0, 0 end
        local k = lit / seen
        return EDGE[1] + (1 - EDGE[1]) * k, EDGE[2] + (1 - EDGE[2]) * k, EDGE[3] + (1 - EDGE[3]) * k, seen / 9
      end)
    end
    local im = love.graphics.newImage(d)
    im:setFilter(dotted and "nearest" or "linear", dotted and "nearest" or "linear")
    return im
  end
  local function image(class, n, dotted)
    local key = (dotted and -1 or n) * 4 + class
    local im = made[key]
    if im == nil then
      local ok, got = pcall(paint, class, dotted and WIDE or n, dotted)
      im = ok and got or false
      made[key] = im
    end
    return im or nil
  end
  function M.size(size)
    if K.retro() then return WIDE * Wd.texel() / K.sc end
    return size
  end
  function M.draw(class, cx, cy, size, a)
    if not DOTS[class] then return end
    local G, dotted, d = love.graphics, K.retro(), Wd.dpi()
    local n = max(8, min(96, floor(size * K.sc * d + 0.5)))
    local im = image(class, n, dotted)
    if not im then return end
    local k = dotted and Wd.texel() or 1 / d
    local w = (dotted and WIDE or n) * k
    G.setColor(1, 1, 1, a or 1)
    G.draw(im, Wd.snap(K.X(cx) - w / 2), Wd.snap(K.Y(cy) - w / 2), 0, k, k)
  end
  return M
end
