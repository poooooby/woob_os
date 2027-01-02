-- The touch battle panel's lettering, after the main games' battle menus: a display face leaning forward, its fill
-- shaded from white to a tint of its button, a dark outline of the button's own colour, and on a big word a light line
-- round that. Each word is painted once into a canvas and kept (by face, size, colour and word: nothing is made while
-- drawing one already painted).
--
--   Wd = Words(K, deps)   deps: font(rel) -> a font file's data (assets/fonts) ; fallback(font, px) (what the face
--                         can't draw) ; shaders (src/battle_shaders.lua) ; log(fmt, ...)
--   Wd.draw(s, x, cy, size, shade, align, box, max, big, a, ink)
--                         its capitals centred on cy, from x, or "center" / "right" in `box` units from x; no wider
--                         than `max` (smaller then); shade: the button's colour {r,g,b} (nil: plain, in `ink`) ; with
--                         shade.halo {r,g,b} (pale paper's): dark letters of that colour, their outline the paper's own
--   Wd.onPaper(c, k)      the shade to write in on a theme's paper: c itself, or on a pale one (HALO) dark
--                         letters of k of it (0.30) in the paper's own outline -- white ones were an outline and nothing in it
--   Wd.width(s, size) ; Wd.fit(size, max, get, n) -> the one size every get(1..n) fits at
--   Wd.dpi() -> device pixels a unit ; Wd.texel() -> the retro grid's texel, in units of the window ; Wd.snap(v)
--   Wd.flush()            the kept words let go (a window resized: their canvases may be blank)
--
-- The faces (assets/fonts, each SIL Open Font License 1.1, credited in the README): Goldman, M PLUS 1p Black for
-- Japanese, Black Han Sans for Korean; in the Retro themes Press Start 2P, x8y12pxDenkiChip, Galmuri 11 Bold, each a dot
-- to a whole number of pixels. Letters none of them has (Chinese): the engine's own PlainPixel, drawn the same way.

local floor, ceil, max, min, cos, sin, pi = math.floor, math.ceil, math.max, math.min, math.cos, math.sin, math.pi
local WHITE = { 255, 255, 255 }

-- lean: slanted so much ; k: its size against the one asked for ; cap: its capitals' height, of its size ;
-- dot: a pixel face's grid, dots to its size ; gap: a dot more between letters (the outline's room)
local FACES = {
  -- (HeartGold / SoulSilver's: round, upright, a heavier stroke)
  round = { file = "assets/fonts/nunito/Nunito-SemiBold.ttf", lean = 0, k = 1.12, cap = 0.705, heavy = 24 },
  roundKana = { file = "assets/fonts/mplus/MPLUS1p-Black.ttf", lean = 0, k = 0.94, cap = 0.76, tall = 0.82 },
  roundHangul = { file = "assets/fonts/blackhansans/BlackHanSans-Regular.ttf", lean = 0, k = 1.04, cap = 0.72, tall = 0.80 },
  latin = { file = "assets/fonts/goldman/Goldman-Bold.ttf", lean = 0.18, k = 0.97, cap = 0.70 },
  kana = { file = "assets/fonts/mplus/MPLUS1p-Black.ttf", lean = 0.18, k = 0.94, cap = 0.76, tall = 0.82 },
  pixel = { file = "assets/fonts/pressstart/PressStart2P-Regular.ttf", lean = 0, cap = 0.875, dot = 8 },
  pixelKana = { file = "assets/fonts/denkichip/x8y12pxDenkiChip.ttf", lean = 0, cap = 0.76, tall = 0.82, dot = 12, gap = true },
  hangul = { file = "assets/fonts/blackhansans/BlackHanSans-Regular.ttf", lean = 0.18, k = 1.04, cap = 0.72, tall = 0.80 },
  pixelHangul = { file = "assets/fonts/galmuri/Galmuri11-Bold.ttf", lean = 0, cap = 0.75, tall = 0.92, dot = 12 },
  any = { engine = "assets/fonts/plainpixel/PlainPixel-Regular.ttf", lean = 0.12, k = 1.1, cap = 0.76, tall = 0.86, heavy = true },
  pixelAny = { engine = "assets/fonts/plainpixel/PlainPixel-Regular.ttf", lean = 0, cap = 0.76, tall = 0.86, dot = 15, heavy = true },
}

-- Press Start 2P squeezes an accented capital into a capital's height: its plain capital at full height instead, the
-- accent's dots drawn over it (rows from `at` dots above the capital's top; a cedilla under it)
local MARK = {
  acute = { at = 3, "...###..", "..###..." }, grave = { at = 3, ".###....", "..###..." },
  circ = { at = 3, "..###...", ".##.##.." }, trema = { at = 3, ".##.##..", ".##.##.." },
  tilde = { at = 3, ".###.##.", "##.###.." }, ring = { at = 3, "..###...", ".##.##..", "..###..." },
  cedil = { at = -7, "...##...", "..##...." }, dot = { at = 3, "...##...", "...##..." },
  breve = { at = 3, ".##..##.", "..####.." }, caron = { at = 3, ".##.##..", "..###..." },
}
local CAPS = {}
for mark, list in pairs({ acute = "ÁA ÉE ÍI ÓO ÚU ÝY ĆC ŃN ŚS ŹZ", grave = "ÀA ÈE ÌI ÒO ÙU", circ = "ÂA ÊE ÎI ÔO ÛU",
    trema = "ÄA ËE ÏI ÖO ÜU ŸY", tilde = "ÃA ÑN ÕO", ring = "ÅA", cedil = "ÇC ŞS", dot = "ŻZ İI ĖE", breve = "ĞG ĂA",
    caron = "ČC ĎD ĚE ŇN ŘR ŠS ŤT ŽZ" }) do
  for w in list:gmatch("%S+") do CAPS[w:sub(1, -2)] = { w:sub(-1), MARK[mark] } end
end
local CHAR = "[%z\1-\127\194-\244][\128-\191]*"

return function(K, deps)
  deps = deps or {}
  local Wd = { FACES = FACES, CAPS = CAPS }
  local dead = false            -- (no canvases or no shader: plain words by the kit)
  local data, fonts, kanaOf, widths = {}, {}, {}, setmetatable({}, { __mode = "k" })
  local inks, nInk = {}, 0
  local fill
  local NONE = {}
  -- (a move's class among them: src/class_mark.lua)
  Wd.mark = deps.marks and deps.marks(K, Wd) or nil

  local HALO, inksOn = { light = { 255, 255, 255 }, retro = { 250, 250, 252 }, heartGold = { 255, 254, 249 }, white = { 255, 255, 255 } }, {}
  function Wd.onPaper(c, k)
    local name = K.themeName and K.themeName()
    local halo = HALO[name]
    if not halo then return c end
    local of = inksOn[name]
    if not of then of = setmetatable({}, { __mode = "k" }) inksOn[name] = of end
    local l = of[c]
    if not l or l.k ~= (k or 0.30) then
      l = { c[1] * (k or 0.30), c[2] * (k or 0.30), c[3] * (k or 0.30), halo = halo, k = k or 0.30 }
      of[c] = l
    end
    return l
  end

  function Wd.dpi()
    local G = love.graphics
    local c = G.getCanvas and G.getCanvas()
    local d = c and type(c) == "userdata" and c.getDPIScale and c:getDPIScale() or G.getDPIScale and G.getDPIScale()
    return tonumber(d) or 1
  end
  -- (on the device's own pixels)
  function Wd.snap(v) local d = Wd.dpi() return floor(v * d + 0.5) / d end
  function Wd.texel() local d = Wd.dpi() return max(1, floor(K.sc * 0.5 * d + 0.5)) / d end

  -- (Japanese: a letter from E3 up -- kana, kanji, full-width; kept per word)
  local function isKana(s)
    local v = kanaOf[s]
    if v == nil then
      v = s:find("[\227-\233\239]") ~= nil
      kanaOf[s] = v
    end
    return v
  end
  local function fontOf(face, p)
    local of = fonts[face]
    if not of then of = {} fonts[face] = of end
    local f = of[p]
    if not f then
      local F = FACES[face]
      if data[face] == nil then data[face] = F.engine or deps.font and deps.font(F.file) or false end
      if not data[face] then return nil end
      -- (sized in the device's pixels: the canvases are too)
      f = love.graphics.newFont(data[face], p, F.dot and "mono" or "normal", 1)
      if deps.fallback then pcall(deps.fallback, f, p) end
      of[p] = f
    end
    return f
  end
  -- the face a word is written in, kept per word: Korean, Japanese and Chinese by its letters, and the engine's own where
  -- that one lacks some of them (a pixel face with any other's letters in it is no size for them; the smooth Latin one
  -- has Inter behind it)
  local probes, faceOf, nFace = {}, {}, 0
  local function faceFor(s)
    local at = K.retro() and 2 or K.shape and K.shape() == "johto" and 3 or 1
    local of = faceOf[at]
    if not of then of = {} faceOf[at] = of end
    local face = of[s]
    if face == nil then
      local hangul = s:find("[\234-\237]") ~= nil
      if at == 2 then face = hangul and "pixelHangul" or isKana(s) and "pixelKana" or "pixel"
      elseif at == 3 then face = hangul and "roundHangul" or isKana(s) and "roundKana" or "round"
      else face = hangul and "hangul" or isKana(s) and "kana" or "latin" end
      if face ~= "latin" and face ~= "round" and s:find("[\128-\255]") then
        local size = FACES[face].dot or 12
        if fontOf(face, size) then
          local f = probes[face]
          if not f then f = love.graphics.newFont(data[face], size, FACES[face].dot and "mono" or "normal", 1) probes[face] = f end
          for ch in s:gmatch(CHAR) do
            if #ch > 1 and not CAPS[ch] and f.hasGlyphs and not f:hasGlyphs(ch) then
              face = at == 2 and "pixelAny" or "any"
              break
            end
          end
        end
      end
      if nFace > 400 then faceOf, nFace = {}, 0 of = {} faceOf[at] = of end
      of[s], nFace = face, nFace + 1
    end
    return face
  end
  -- its size in device pixels, and how many of them a pixel face's dot takes
  local function pick(s, size)
    local dev = size * K.sc * Wd.dpi()
    local face = faceFor(s)
    local dot = FACES[face].dot
    if dot == 8 then return face, 8, max(1, floor(dev * 0.1 + 0.4)) end
    if dot then return face, dot, max(1, floor(dev / dot + 0.2)) end
    return face, max(7, floor(dev * FACES[face].k + 0.5)), 1
  end
  local function lineW(f, s, gap)
    local of = widths[f]
    if not of then of = {} widths[f] = of end
    local w = of[s]
    if not w then
      if gap == 0 then w = f:getWidth(s) else
        w = -gap
        for ch in s:gmatch(CHAR) do w = w + f:getWidth(ch) + gap end
      end
      of[s] = w
    end
    return w
  end
  local function gapOf(face, p) return FACES[face].gap and p / 12 or 0 end

  function Wd.width(s, size)
    local face, p, z = pick(s, size)
    local f = not dead and fontOf(face, p)
    if not f then return K.width(s, size) end
    return lineW(f, s, gapOf(face, p)) * z / (K.sc * Wd.dpi())
  end
  -- (a size s fits in w at)
  local function shrink(s, size, w)
    local n, tw = 0, Wd.width(s, size)
    while tw > w and n < 16 and size > 2.5 do
      size, n = size * max(0.85, min(0.97, w / tw)), n + 1
      tw = Wd.width(s, size)
    end
    return size
  end
  function Wd.fit(size, w, get, n)
    for i = 1, n do
      local s = get(i)
      if s and s ~= "" then size = shrink(s, size, w) end
    end
    return size
  end

  local function paint(s, face, p, z, shade, big)
    local G = love.graphics
    local F, f = FACES[face], fontOf(face, p)
    if not f then return nil end
    local dotted = F.dot ~= nil
    local gap = gapOf(face, p)
    local o = dotted and 1 or max(1.2, p * (big and 0.075 or 0.085))
    local o2 = big and (dotted and 1 or p * 0.035) or 0
    local drop = dotted and 1 or p * (big and 0.07 or 0.05)
    local halo = shade and shade.halo
    if not shade then o, o2, drop = 0, 0, 0 elseif halo then o2, drop = 0, 0 end
    local m = ceil(o + o2 + drop + 2)
    local accents = false
    if face == "pixel" then
      for ch in s:gmatch(CHAR) do if CAPS[ch] then accents = true break end end
      if accents then m = m + p / 2 end
    end
    local w, h = lineW(f, s, gap), f:getHeight()
    local base = f:getBaseline()
    local c = G.newCanvas(ceil(w + m * 2 + h * F.lean), ceil(h + m * 2), { dpiscale = 1 })
    if not c then return nil end
    local old = G.getCanvas()
    local dot = p / 8
    local function put(dx, dy)
      if accents then
        local x, top = 0, m + base - p * 0.875
        for ch in s:gmatch(CHAR) do
          local cap = CAPS[ch]
          G.print(cap and cap[1] or ch, m + dx + x, m + dy)
          if cap then
            for j, bits in ipairs(cap[2]) do
              for i = 1, 8 do
                if bits:sub(i, i) == "#" then
                  G.rectangle("fill", m + dx + x + (i - 1) * dot, top + dy + (j - 1 - cap[2].at) * dot, dot, dot)
                end
              end
            end
          end
          x = x + f:getWidth(ch)
        end
      elseif gap > 0 then
        local x = 0
        for ch in s:gmatch(CHAR) do
          G.print(ch, m + dx + x, m + dy)
          x = x + f:getWidth(ch) + gap
        end
      elseif F.lean ~= 0 then
        -- (leaning about its foot)
        G.print(s, m + dx + base * F.lean, m + dy, 0, 1, 1, 0, 0, -F.lean, 0)
      else
        G.print(s, m + dx, m + dy)
      end
    end
    local function ring(r, dy)
      if dotted then
        for i = -r, r do for j = -r, r do put(i, j + dy) end end
      else
        for q = 1, 2 do
          for i = 0, 23 do put(cos(i * pi / 12) * r * q / 2, sin(i * pi / 12) * r * q / 2 + dy) end
        end
      end
    end
    G.push("all")
    G.origin()
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    G.setCanvas(c)
    G.clear(0, 0, 0, 0)
    G.setFont(f)
    local ok, err = pcall(function()
      if halo then
        G.setColor(halo[1] / 255, halo[2] / 255, halo[3] / 255, 1)
        ring(o, 0)
      elseif shade then
        local r, g, b = shade[1] / 255 * 0.24, shade[2] / 255 * 0.24, shade[3] / 255 * 0.24
        if big then
          G.setColor(r, g, b, 1)
          ring(o + o2, drop)
          G.setColor(1, 1, 1, 1)
          ring(o + o2, 0)
        end
        G.setColor(r, g, b, 1)
        if not big then ring(o, drop) end
        ring(o, 0)
        local cap, k = p * (F.tall or F.cap), big and 0.46 or 0.34
        fill:send("foot", { 1 - (1 - shade[1] / 255) * k, 1 - (1 - shade[2] / 255) * k, 1 - (1 - shade[3] / 255) * k })
        fill:send("y0", m + base - cap)
        fill:send("y1", m + base)
        fill:send("hard", dotted and 1 or 0)
        G.setShader(fill)
      end
      if halo then G.setColor(shade[1] / 255, shade[2] / 255, shade[3] / 255, 1) else G.setColor(1, 1, 1, 1) end
      put(0, 0)
      -- (the engine's face is thin: a second stroke by the first)
      if F.heavy then put(dotted and 1 or p / (F.heavy == true and 15 or F.heavy), 0) end
    end)
    G.setShader()
    -- (the target back before the pop: it would put the scissor back for the wrong one)
    G.setCanvas(old)
    G.pop()
    K.rescissor()
    if not ok then error(err, 0) end
    if dotted then c:setFilter("nearest", "nearest") end
    return { c = c, m = m, w = w, base = base, p = p, z = z, lean = F.lean, cap = F.cap }
  end

  local function ready()
    if dead then return false end
    if fill == nil then
      local G = love.graphics
      local ok, s = pcall(function() return G.newCanvas and G.newShader(deps.shaders.FILL) end)
      if not (ok and s) then
        dead = true
        if not ok and deps.log then deps.log("the battle panel's lettering: %s", tostring(s)) end
        return false
      end
      fill = s
    end
    return true
  end
  function Wd.ready() return ready() end

  local function sub(t, k)
    local v = t[k]
    if v == nil then v = {} t[k] = v end
    return v
  end

  function Wd.draw(s, x, cy, size, shade, align, box, w, big, a, ink)
    if not s or s == "" then return end
    if w then size = shrink(s, size, w) end
    a = a or 1
    if not ready() then
      K.bold(s, x, cy - size * 0.62, size, ink or shade and shade.halo and shade or WHITE, align, align and box or nil, a)
      return
    end
    local face, p, z = pick(s, size)
    -- (a big pixel word painted at twice its dots, its outline half a dot)
    if big and FACES[face].dot and z >= 4 then p, z = p * 2, floor(z / 2) end
    local of = sub(sub(sub(inks, face), p * 1000 + z), shade or NONE)
    of = big and sub(of, 1) or of
    local e = of[s]
    if e == nil then
      if nInk >= 140 then Wd.flush() return Wd.draw(s, x, cy, size, shade, align, box, nil, big, a, ink) end
      local ok, got = pcall(paint, s, face, p, z, shade, big)
      if not ok and deps.log then deps.log("the battle panel's word: %s", tostring(got)) end
      e = ok and got or false
      of[s] = e
      nInk = nInk + 1
    end
    if not e then
      K.bold(s, x, cy - size * 0.62, size, ink or shade and shade.halo and shade or WHITE, align, align and box or nil, a)
      return
    end
    local G, d = love.graphics, Wd.dpi()
    local tw = e.w * e.z / d
    local X = K.X(x)
    if align == "center" then X = X + (box * K.sc - tw) / 2 elseif align == "right" then X = X + box * K.sc - tw end
    X = X - (e.m * e.z + e.cap * e.p * e.lean / 2) / d
    local Y = K.Y(cy) - ((e.m + e.base) * e.z - e.cap * e.p * e.z / 2) / d
    local c = shade and WHITE or ink or WHITE
    G.setColor(c[1] / 255 * a, c[2] / 255 * a, c[3] / 255 * a, a)
    G.setBlendMode("alpha", "premultiplied")
    G.draw(e.c, floor(X * d + 0.5) / d, floor(Y * d + 0.5) / d, 0, e.z / d, e.z / d)
    G.setBlendMode("alpha")
  end

  local function letGo(t)
    for _, v in pairs(t) do
      if type(v) == "table" then
        if v.c and v.base then v.c:release() else letGo(v) end
      end
    end
  end
  function Wd.flush()
    letGo(inks)
    inks, nInk = {}, 0
  end
  function Wd.count() return nInk end
  return Wd
end
