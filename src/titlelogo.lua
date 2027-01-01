-- The game's own logo for the title menu (src/apps/titlemenu_view.lua), from the player's cart: the pictures come from
-- the engine's own loaders (a port's `logo()`, below), put together here as the title screen has them, cut to what's
-- drawn. Nothing of it ships with the mod ; a game without a clean one (Red, Blue, Yellow) keeps its name in letters.
--
--   Lg = Logo(K, { log })
--   Lg.get(key, parts)   key: the game ; parts() -> { { image, x, y } .. }, flat
--                        flat: it stands on one plain colour (its first corner's), taken out
--                        -> { image, w, h } in the game's own dots, or nil ; read once a game, then kept
--   Lg.flush()           let go (the title's gone)

local max, min, abs = math.max, math.min, math.abs

return function(K, deps)
  local Lg = {}
  local kept, keptFor = nil, nil
  local function log(fmt, ...) if deps and deps.log then deps.log(fmt, ...) end end

  -- the parts on one canvas, read back
  local function read(parts)
    local G = love and love.graphics
    if not (G and G.newCanvas and love.image and love.image.newImageData) then return nil end
    local w, h = 0, 0
    for _, p in ipairs(parts) do
      local pw, ph = p[1]:getDimensions()
      w, h = max(w, p[2] + pw), max(h, p[3] + ph)
    end
    if w < 1 or h < 1 or w > 1024 or h > 1024 then return nil end
    local c = G.newCanvas(w, h, { dpiscale = 1 })
    G.push("all")
    local ok, err = pcall(function()
      G.origin()
      G.setScissor()
      G.setShader()
      G.setCanvas(c)
      G.clear(0, 0, 0, 0)
      G.setBlendMode("alpha")
      G.setColor(1, 1, 1, 1)
      for _, p in ipairs(parts) do G.draw(p[1], p[2], p[3]) end
    end)
    G.setCanvas()
    G.pop()
    K.rescissor()
    local data = ok and c:newImageData() or nil
    c:release()
    if not ok then error(err, 0) end
    return data, w, h
  end

  local function make(parts, flat)
    local data, w, h = read(parts)
    if not data then return nil end
    local kr, kg, kb = nil, nil, nil
    if flat then kr, kg, kb = data:getPixel(0, 0) end
    local x0, y0, x1, y1, n = w, h, -1, -1, 0
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local r, g, b, a = data:getPixel(x, y)
        if a > 0.5 and kr and abs(r - kr) + abs(g - kg) + abs(b - kb) < 0.02 then
          a = 0
          data:setPixel(x, y, 0, 0, 0, 0)
        end
        if a > 0.5 then
          x0, x1, y0, y1, n = min(x0, x), max(x1, x), min(y0, y), max(y1, y), n + 1
        end
      end
    end
    -- (nothing, a sliver, or a full block: not a logo)
    local cw, ch = x1 - x0 + 1, y1 - y0 + 1
    if n == 0 or cw < 48 or ch < 24 or n > cw * ch * 0.96 then
      data:release()
      return nil
    end
    -- a dot of nothing round it, in its edge's own colours: smoothed, the edge doesn't go dark
    local out = love.image.newImageData(cw + 2, ch + 2)
    local function at(x, y)
      if x < 0 or y < 0 or x >= w or y >= h then return 0, 0, 0, 0 end
      return data:getPixel(x, y)
    end
    for y = 0, ch + 1 do
      for x = 0, cw + 1 do
        local sx, sy = x0 + x - 1, y0 + y - 1
        local r, g, b, a = at(sx, sy)
        if a <= 0.5 then
          r, g, b, a = 0, 0, 0, 0
          for k = 0, 8 do
            local nr, ng, nb, na = at(sx + k % 3 - 1, sy + math.floor(k / 3) - 1)
            if na > 0.5 then r, g, b = nr, ng, nb break end
          end
        end
        out:setPixel(x, y, r, g, b, a)
      end
    end
    data:release()
    local image = love.graphics.newImage(out)
    out:release()
    image:setFilter("linear", "linear")
    return { image = image, w = cw + 2, h = ch + 2 }
  end

  function Lg.get(key, parts)
    if key == nil or type(parts) ~= "function" then return nil end
    if keptFor ~= key then
      Lg.flush()
      keptFor = key
      local ok, got = pcall(function()
        local list, flat = parts()
        if type(list) ~= "table" or not list[1] then return nil end
        for _, p in ipairs(list) do if not p[1] then return nil end end
        return make(list, flat == true)
      end)
      if not ok then log("the title's logo: %s", tostring(got)) end
      kept = ok and got or nil
    end
    return kept
  end

  function Lg.flush()
    if kept and kept.image then pcall(kept.image.release, kept.image) end
    kept, keptFor = nil, nil
  end
  return Lg
end
