-- The land made between a DS map's places (src/map3d/wilds.lua), over a small made-up region:
--   luajit mods/woob_os/tests/wilds_test.lua
package.path = "./?.lua;" .. package.path
local ROOT = "mods/woob_os/"
local n, bad = 0, 0
local function check(what, ok, more)
  n = n + 1
  if not ok then bad = bad + 1 print("FAIL " .. what .. (more ~= nil and "  (" .. tostring(more) .. ")" or "")) end
end
local Wilds = assert(loadfile(ROOT .. "src/map3d/wilds.lua"))()

-- # a place, w the game's forest, ~ its open sea, p a block with ground on its west half, i an island, M bare rock
local MAP = {
  "..............",
  "..##wwww###...",
  "..#......M#...",
  "..#......M#...",
  "..p..#...##...",
  "..#####~~~....",
  "..............",
  "...........i..",
  "..............",
}
local COLS, ROWS = #MAP[1], #MAP
local function at(cx, cz) return MAP[cz + 1]:sub(cx + 1, cx + 1) end
local KIND = { ["#"] = "real", w = "wood", M = "wood", ["~"] = "clear", p = "part", i = "isle" }
local breaths = 0
local function made(seed)
  return Wilds.make({ cols = COLS, rows = ROWS, seed = seed, sea = 0,
    square = function(cx, cz) return KIND[at(cx, cz)] end,
    rise = function(cx, cz) if at(cx, cz) == "M" then return 0.8, 1 elseif at(cx, cz) == "w" then return 0.1, 0 end end,
    -- (the place in the north-east stands high; the south side of the row at the foot is by the sea)
    edge = function(cx, cz, s) return cx >= 9 and 0.6 or 0.05, cz == 5 and s == 3 end,
    has = function(_, _, i) if i < 4 then return 0.05, false end end,
    pads = { { 9, 5, 11, 7, 0.02 } }, breathe = function() breaths = breaths + 1 end })
end
local W = made(5)
check("it pauses on the way", breaths > 20, breaths)

-- the land
check("land where the game has forest", W.solid(10, 3))
check("and in a gap with land all round", W.solid(14, 9) or W.solid(12, 8) or W.solid(8, 8))
check("sea past the edge of everything", not W.solid(1, 17) and not W.solid(27, 17) and not W.solid(1, 1))
check("the game's own sea stays sea", not W.solid(17, 11) and not W.solid(18, 11.2))
check("no land about an island", not W.solid(22, 13.6) and not W.solid(22, 16.4) and not W.solid(21.6, 15))
check("heights never under the sea", W.heightAt(0, 0) >= 0 and W.heightAt(-5, 90) >= 0)
do
  local a, b = W.heightAt(20.05, 3.9), W.heightAt(4.2, 4.02)
  check("it starts at a place's own height", math.abs(W.heightAt(17.98, 7.9) - 0.6) < 0.25 or a > 0.3, W.heightAt(17.98, 7.9))
  check("the mountains stand over the rest", W.heightAt(18.6, 6) > 0.45 and W.heightAt(18.6, 6) > W.heightAt(8, 7), W.heightAt(18.6, 6))
end

-- the shore is no square: where it crosses the rows in the west, it's on no block's line
do
  local on, all, turns, last = 0, 0, 0, nil
  for z = 2.1, 11.5, 0.2 do
    for x = 0, 4, 0.05 do
      if W.solid(x, z) then
        all = all + 1
        if math.abs(x / 2 - math.floor(x / 2 + 0.5)) < 0.03 then on = on + 1 end
        if last and math.abs(last - x) > 0.02 then turns = turns + 1 end
        last = x
        break
      end
    end
  end
  check("the shore goes in and out", all > 30 and turns > all * 0.6, turns .. " of " .. all)
  check("it isn't on the squares' lines", on < all * 0.3, on .. " of " .. all)
end

-- the ground and the trees: none on what the game draws, none in the water
local corners, over, under, bare, lone = 0, 0, 0, 0, 0
local bases = {}
for _, c in ipairs(W.chunks) do
  local k, sx, sz = 0, 0, 0
  W.ground(c, function(base, x, y, z, nx, ny, nz, shade, grass)
    corners, k, sx, sz = corners + 1, k + 1, sx + x, sz + z
    bases[base] = (bases[base] or 0) + 1
    if math.abs(nx * nx + ny * ny + nz * nz - 1) > 1e-6 or shade <= 0 or shade > 1 or grass < 0 or grass > 1 then bare = bare + 1 end
    if base == 1 and grass ~= 0 then bare = bare + 1 end
    if k % 3 == 0 then
      local q = at(math.floor(sx / 3 / 2), math.floor(sz / 3 / 2))
      if q == "#" or q == "i" or q == "p" and sx / 3 % 2 < 1 then over = over + 1 end
      sx, sz = 0, 0
    end
  end)
  if c.trees[1] > c.trees[2] + 1 then lone = lone + 1 end
end
check("ground in whole triangles", corners > 3000 and corners % 3 == 0, corners)
check("none of it over the game's own", over == 0, over)
check("and round what a half block lacks", W.solid(5.6, 9))
check("its corners are sound", bare == 0, bare)
check("grass, sand and rock", bases[1] and bases[2] and bases[3], (bases[1] or 0) .. " " .. (bases[2] or 0) .. " " .. (bases[3] or 0))
local T, wrong, wet, pad = W.trees, 0, 0, 0
for i = 1, T.n do
  local x, z = T.x[i], T.z[i]
  local q = at(math.floor(x / 2), math.floor(z / 2))
  if (q == "#" or q == "i") and x % 2 > 0.1 and x % 2 < 1.9 and z % 2 > 0.1 and z % 2 < 1.9 then wrong = wrong + 1 end
  if not W.solid(x, z) then wet = wet + 1 end
  if x > 9 and x < 11 and z > 5 and z < 7 then pad = pad + 1 end
end
check("trees", T.n > 300, T.n)
do
  -- (a tree every two tiles, as the games plant them, is sixteen to a sample)
  local land = 0
  for z = 0.25, ROWS * 2, 0.5 do for x = 0.25, COLS * 2, 0.5 do
    local q = at(math.floor(x / 2), math.floor(z / 2))
    if q ~= "#" and q ~= "i" and W.solid(x, z) then land = land + 1 end
  end end
  check("open country between the woods", T.n < land * 16 * 0.75, T.n .. " of " .. land * 16)
end
check("none in a place", wrong == 0, wrong)
check("none in the water", wet == 0, wet)
check("none on a pad", pad == 0, pad)
check("each chunk with its own", lone == 0 and W.chunks[1].trees[1] == 1 and W.chunks[#W.chunks].trees[2] == T.n)
do
  local again, other, same, differs = made(5), made(6), 0, false
  for i = 1, T.n do if again.trees.x[i] == T.x[i] and again.trees.z[i] == T.z[i] then same = same + 1 end end
  for i = 1, math.min(T.n, other.trees.n) do if other.trees.x[i] ~= T.x[i] then differs = true end end
  check("the same land each time", same == T.n and again.trees.n == T.n)
  check("another cart's is another", differs or other.trees.n ~= T.n)
end

-- a block's edges, from its triangles: a floor half water, a roof with nothing under it, a wall
do
  local E = Wilds.edges()
  E.triangle("a", -256, 0, -256, 256, 0, -256, 256, 0, 256, false)
  E.triangle("a", -256, 0, -256, 256, 0, 256, -256, 0, 256, false)
  E.triangle("a", 128, 64, -256, 256, 64, -256, 256, 64, 256, true)
  E.triangle("a", 128, 64, -256, 256, 64, 256, 128, 64, 256, true)
  E.triangle("a", -200, 0, -256, 200, 0, -256, 200, 90, -256, false)
  local h, w = E.at("a", 1, 0)
  local h2, w2 = E.at("a", 2, 4)
  local h3, w3 = E.at("a", 3, 8)
  check("the floor", h == 0 and w == false, h)
  check("the water over it", h2 == 0.25 and w2 == true and h3 == 0.25 and w3 == true, h2)
  check("covered whole", E.covered("a") == 1, E.covered("a"))
  check("a cell of it", E.has("a", 0, 0) == 0 and select(2, E.has("a", 7, 3)) == true)
  E.triangle("b", -256, 8, -256, 0, 8, -256, 0, 8, 256, false)
  E.triangle("b", -256, 8, -256, 0, 8, 256, -256, 8, 256, false)
  check("half a block", E.covered("b") == 0.5 and E.has("b", 6, 2) == nil and E.has("b", 1, 2) == 8 / 256, E.covered("b"))
  check("nothing known of another", E.at("c", 1, 1) == nil and E.covered("c") == 0)
  check("blue is water, grey and green aren't", Wilds.blue(0.07, 0.4, 0.8) and Wilds.blue(0.42, 0.77, 0.93) and not Wilds.blue(0.68, 0.75, 0.9)
    and not Wilds.blue(0.4, 0.8, 0.5) and not Wilds.blue(0.05, 1, 1))
end
print(bad == 0 and ("wilds_test: %d checks passed"):format(n) or ("wilds_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
