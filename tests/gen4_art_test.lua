-- HeartGold and SoulSilver's small icons (src/gen4/art.lua) without the game: a mod's icon for a species comes
-- before the cart's, at its own size ; an Egg's is asked for with the Egg ; the cart's own otherwise.
--   luajit mods/woob_os/tests/gen4_art_test.lua        (from the gen1recomp root)
local ROOT = ((arg and arg[0] or ""):gsub("\\", "/"):match("^(.*)tests/") or "")
local n, bad = 0, 0
local function check(what, ok, more)
  n = n + 1
  if not ok then bad = bad + 1 print("FAIL " .. what .. (more ~= nil and "  (" .. tostring(more) .. ")" or "")) end
end

local drawn
love = { graphics = {
  newQuad = function(x, y, w, h) return { x = x, y = y, w = w, h = h } end, setColor = function() end,
  draw = function(image, quad, x, y, r, sx, sy) drawn = { image = image, quad = quad, x = x, y = y, sx = sx, sy = sy } end,
} }
local asked, reads = {}, 0
local theirs = { image = "theirs", w = 24, h = 24, [0] = "first", [1] = "second" }
local mods = {
  ["src.core.game4.Forms"] = { valid = function(_, form) return form end },
  ["src.core.game4.UiArt"] = { tiles = function(_, _, member) return "cart " .. member end },
  ["src.core.game4.Mail"] = { icon = function(_, icon) reads = reads + 1 return icon.egg and "egg" or icon.species, 0 end },
  ["src.mods.DSArt"] = { iconSheet = function(sp, mon)
    asked[#asked + 1] = { sp, mon }
    if sp == 970 and not (mon and mon.egg) then return true, theirs end
    return false
  end },
}
local Gd = { FORM = 4096, cart = function() return {} end, isEgg = function(mon) return mon.egg == true end,
             call = function(fn, ...) if type(fn) == "function" then return fn(...) end end }
local K = { sc = 2, X = function(x) return x end, Y = function(y) return y end, getFade = function() return 1 end,
            graphics = function() return love.graphics end }
local Art = assert(loadfile(ROOT .. "src/gen4/art.lua"))()({ engine = function(name) return mods[name] end }, Gd, K)

local ic = Art.icon(970, { species = 970 })
check("a mod's icon", ic and ic.image == "theirs" and ic.w == 24 and ic.quads[0] == "first" and ic.quads[1] == "second")
check("the cart is not read for it", reads == 0, reads)
check("drawn at the size asked for", Art.drawIcon(970, 1, 2, 12, 1) and drawn.image == "theirs" and drawn.quad == "second"
  and drawn.sx * 24 == 24 and drawn.sy * 24 == 24, drawn and drawn.sx)
ic = Art.icon(25, { species = 25 })
check("the cart's own otherwise", ic and ic.image == "cart 25" and ic.w == 32 and ic.quads[1].y == 32)
Art.drawIcon(25, 0, 0, 16, 0)
check("at the size asked for too", drawn.sx * 32 == 32, drawn.sx)
local egg = { species = 970, egg = true }
ic = Art.icon(970, egg)
check("an Egg is an Egg", ic and ic.image == "cart egg" and asked[#asked][2] == egg)
local before = #asked
Art.icon(970, { species = 970 })
check("kept", #asked == before)
Art.forget()
Art.icon(970)
check("asked again once forgotten", #asked == before + 1)
mods["src.mods.DSArt"] = nil
Art.forget()
ic = Art.icon(970)
check("an engine without mod icons: the cart's", ic and ic.image == "cart 970")

print(("%d of %d checks passed (gen4 art)"):format(n - bad, n))
if bad > 0 then os.exit(1) end
