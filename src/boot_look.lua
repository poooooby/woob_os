-- How WoobOS starts, drawn: the PC's boot (src/desktop.lua) and a new look being put on (src/apps/notice.lua). A dark
-- screen with a glow of the game's colour rising behind the W, the W folded stroke by stroke like the ribbon it is and
-- a light run along it, the name under it, a bar. In the Retro themes the same on big dots: the W on a grid of its own,
-- the glow in bands, the bar in blocks.
--
--   Bo = boot(K, deps)   deps: colour() -> the game's colour { r, g, b } 0..255 (nil: blue) ; version
--   Bo.back(b, into, a)                   the dark and its glow over b (units), `into` seconds since it came on
--   Bo.mark(cx, cy, size, into, a)        the W, `size` units wide (into past Bo.DRAWN: whole)
--   Bo.name(x, cy, w, size, into, a)      "WoobOS" in the middle of w
--   Bo.bar(x, y, w, h, k, a)              k 0..1
--   Bo.foot(b, a)                         the version in b's corner
--
-- GARBAGE: a draw makes no tables.

local floor, ceil, max, min, sin, pi = math.floor, math.ceil, math.max, math.min, math.sin, math.pi
local WHITE, BLUE, INK = { 255, 255, 255 }, { 30, 116, 255 }, { 8, 10, 20 }
-- the W's four strokes, in the order it's written: from x, to x, from y, to y (0..1)
local STROKES = { { 0, 0.25, 0, 1 }, { 0.25, 0.5, 1, 0.3 }, { 0.5, 0.75, 0.3, 1 }, { 0.75, 1, 1, 0 } }
local ORDER = { 2, 3, 1, 4 }        -- (the inner two under the outer)
local EACH, GAP = 0.17, 0.115       -- (a stroke's time ; from one's start to the next's)
local RUN_AT, RUN = 0.62, 0.5       -- (the light along it)

return function(K, deps)
  local Bo = { DRAWN = GAP * 3 + EACH }

  local function colour() return deps.colour and deps.colour() or BLUE end

  local Q = { 0, 0, 0, 0, 0, 0, 0, 0 }
  -- the part k0..k1 of stroke s of a W with its top left at x, y -> Q
  local function quad(s, x, y, w, k0, k1)
    local h, th, sl = w * 0.62, w * 0.17, w * 0.07
    local span = w - th - sl
    local fx, fy = s[1] * span + (1 - s[3]) * sl, s[3] * h
    local tx, ty = s[2] * span + (1 - s[4]) * sl, s[4] * h
    local ax, ay = x + fx + (tx - fx) * k0, y + fy + (ty - fy) * k0
    local bx, by = x + fx + (tx - fx) * k1, y + fy + (ty - fy) * k1
    Q[1], Q[2], Q[3], Q[4], Q[5], Q[6], Q[7], Q[8] = ax, ay, ax + th, ay, bx + th, by, bx, by
    return Q
  end
  local function shade(c, k, a)
    local m = K.mix(c, k > 0 and WHITE or INK, math.abs(k))
    love.graphics.setColor(m[1] / 255, m[2] / 255, m[3] / 255, a)
  end
  -- the W at x, y, w wide, in the target's own pixels ; soft: its edges smoothed
  local function strokes(G, x, y, w, into, a, soft)
    local c = colour()
    G.setLineWidth(1)
    for pass = 1, 2 do
      for i = 1, 4 do
        local n = ORDER[i]
        local k = min(1, max(0, (into - (n - 1) * GAP) / EACH))
        k = 1 - (1 - k) * (1 - k)
        if k > 0 then
          local outer = n == 1 or n == 4
          if pass == 1 then
            -- (its lip, under all of it)
            shade(c, -0.62, a)
            G.polygon("fill", quad(STROKES[n], x, y + w * 0.045, w, 0, k))
          else
            -- (shaded down the stroke, in steps: lit at the top)
            local steps = soft and 14 or 3
            for j = 0, steps - 1 do
              local j0, j1 = j / steps * k, (j + 1) / steps * k
              local s = STROKES[n]
              local at = s[3] + (s[4] - s[3]) * (j0 + j1) / 2
              if outer then shade(c, 0.94 - 0.24 * at, a) else shade(c, 0.34 - 0.42 * at, a) end
              G.polygon("fill", quad(s, x, y, w, j0, j1))
              if soft then G.polygon("line", Q) end
            end
          end
        end
      end
    end
    -- the light along the ribbon, once it's whole
    local run = (into - RUN_AT) / RUN
    if run > 0 and run < 1 then
      local p, len = run * 4.6 - 0.3, 0.3
      for n = 1, 4 do
        local k0, k1 = max(0, p - len - (n - 1)), min(1, p - (n - 1))
        if k1 > k0 then
          G.setColor(1, 1, 1, 0.85 * a * sin(run * pi))
          G.polygon("fill", quad(STROKES[n], x, y, w, k0, k1))
        end
      end
    end
  end

  -- (through a canvas, so it fades as one thing: its strokes lie over each other. Retro, on dots of its own, about
  -- fifty across)
  local canvas, cw, ch
  function Bo.mark(cx, cy, size, into, a)
    if a <= 0 or into <= 0 then return end
    local G, sc = love.graphics, K.sc
    local X, Y, W = K.X(cx - size / 2), K.Y(cy - size * 0.31), size * sc
    if not G.newCanvas or canvas == false then return strokes(G, X, Y, W, into, a, true) end
    local retro = K.retro()
    local d = retro and max(1, floor(W / 52 + 0.5)) or 1
    -- (in steps: it grows a little on its way out, and isn't made again for that)
    local w, h = ceil((W / d + 4) / 64) * 64, ceil((W * 0.7 / d + 4) / 64) * 64
    if not canvas or cw < w or ch < h or cw > w * 2 then
      if canvas and canvas.release then canvas:release() end
      local ok, got = pcall(G.newCanvas, w, h, { dpiscale = 1 })
      -- (none to be had: drawn plain from then on)
      canvas, cw, ch = ok and got or false, w, h
      if not canvas then return strokes(G, X, Y, W, into, a, true) end
    end
    if canvas.setFilter then canvas:setFilter(retro and "nearest" or "linear", retro and "nearest" or "linear") end
    local old = G.getCanvas and G.getCanvas()
    G.push("all")
    G.setCanvas(canvas)
    G.origin()
    G.setScissor()
    G.clear(0, 0, 0, 0)
    strokes(G, 2, 2, W / d, into, 1, not retro)
    G.setCanvas(old)
    G.pop()
    K.rescissor()
    G.setBlendMode("alpha", "premultiplied")
    G.setColor(a, a, a, a)
    G.draw(canvas, floor(X) - 2 * d, floor(Y) - 2 * d, 0, d, d)
    G.setBlendMode("alpha")
  end

  function Bo.back(b, into, a)
    if a <= 0 then return end
    local G = love.graphics
    local c = colour()
    K.themeHold(true)
    K.col(K.mix(INK, c, 0.05), a)
    K.box("fill", b)
    -- the glow, rising behind the W and breathing after
    local up = K.outCubic(min(1, max(0, into / 0.9)))
    if up > 0 then
      local cx, cy = K.X(b[1] + b[3] / 2), K.Y(b[2] + b[4] * (0.62 - 0.16 * up))
      local r = min(b[3], b[4] * 1.5) * K.sc * 0.62 * (0.7 + 0.3 * up)
      local n = K.retro() and 5 or 22
      local breath = 1 + 0.03 * sin(into * 2.2)
      K.col(c, 0.55 * up * a / n)
      for i = 1, n do
        local q = r * breath * (1 - (i - 1) / n)
        G.ellipse("fill", cx, cy, q, q * 0.72, 64)
      end
      -- (dots of light, a few, drifting up)
      for i = 1, 14 do
        local h1, h2 = (i * 0.618) % 1, (i * 0.377) % 1
        local y = 1 - ((into * (0.05 + 0.05 * h2) + h2) % 1)
        local s = (K.retro() and 0.9 or 0.45 + 0.5 * h1)
        K.col(WHITE, up * a * 0.5 * sin(y * pi) * (0.55 + 0.45 * sin(into * (1.5 + h1 * 2) + i)))
        K.box("fill", K.R(b[1] + b[3] * h1, b[2] + b[4] * y, s, s), K.retro() and 0 or s / 2)
      end
    end
    K.themeHold(false)
  end

  function Bo.name(x, cy, w, size, into, a)
    local e = K.outCubic(min(1, max(0, (into - 0.42) / 0.35)))
    if e <= 0 or a <= 0 then return end
    cy = cy + (1 - e) * 3
    local lk = K.look()
    K.themeHold(true)
    if not (lk and lk.word("WoobOS", x, cy, size, colour(), "center", w, w, a * e)) then
      K.bold("WoobOS", x, cy - size * 0.6, size, WHITE, "center", w, a * e)
    end
    K.themeHold(false)
  end

  -- the player's welcome, `into` seconds since it began: coming up into its place
  function Bo.welcome(s, x, cy, w, size, into, a)
    local e = K.outCubic(min(1, max(0, into / 0.34)))
    if e <= 0 or a <= 0 then return end
    size = K.fit(s, size, w)
    K.themeHold(true)
    K.bold(s, x, cy + (1 - e) * 4 - size * 0.6, size, WHITE, "center", w, a * e)
    K.themeHold(false)
  end

  function Bo.bar(x, y, w, h, k, a)
    if a <= 0 then return end
    local c = colour()
    K.themeHold(true)
    if K.retro() then
      local n = max(8, floor(w / 5))
      local cell = w / n
      for i = 0, n - 1 do
        K.col(i < floor(k * n + 0.5) and K.mix(c, WHITE, 0.25) or WHITE, (i < floor(k * n + 0.5) and 1 or 0.14) * a)
        K.box("fill", K.R(x + i * cell, y, cell - 0.8, h), 0)
      end
    else
      K.col(WHITE, 0.16 * a)
      K.box("fill", K.R(x, y, w, h), h / 2)
      if k > 0 then
        local fw = max(h, w * k)
        K.col(K.mix(c, WHITE, 0.18), a)
        K.box("fill", K.R(x, y, fw, h), h / 2)
        -- (lit along its top, bright at its head)
        K.col(WHITE, 0.42 * a)
        K.box("fill", K.R(x + h * 0.35, y + h * 0.16, max(0.1, fw - h * 0.7), h * 0.26), h * 0.13)
        if k < 1 then
          K.col(WHITE, 0.95 * a)
          K.box("fill", K.R(x + fw - h, y, h, h), h / 2)
        end
      end
    end
    K.themeHold(false)
  end

  local line = deps.version and "v" .. deps.version or nil
  function Bo.foot(b, a)
    if not line or a <= 0 then return end
    K.themeHold(true)
    K.text(line, b[1], b[2] + b[4] - 9, 4, WHITE, "right", b[3] - 5, 0.45 * a)
    K.themeHold(false)
  end
  return Bo
end
