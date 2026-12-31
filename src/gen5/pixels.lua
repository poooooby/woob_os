-- Black and White's pictures out of the cart as images: tiles and tile maps of its screens, and the sheets of its people.
-- The engine's readers unpack and parse the files; what puts them together there belongs to another generation's modules,
-- which a mod isn't given on this one.
--
--   Px = pixels(host)
--   Px.tiles(cart, archive, tiles, palette, cols, rows, { bank, first }) -> an image, `cols` x `rows` tiles in order
--   Px.screen(cart, archive, tiles, map, palette, w, h) -> the top left w x h pixels of a tile map
--   Px.picture(cart, archive, member, w, h)    a screen of plain colours
--   Px.cell(cart, archive, tiles, cells, index, palette, x, y)   an object of a screen's, drawn there and then
--   Px.sheet(cart, archive, member, which) -> { image, width, height } | nil    one texture of a sheet, from 0

return function(H)
  local engine = H.engine
  local floor, min = math.floor, math.min
  local Px = {}

  local function open(cart, archive, id)
    local Lz = engine("src.import.gen5.Lz")
    return Lz.decode(cart:member(archive, id))
  end
  local function image(w, h, pixels)
    local data = love.image.newImageData(w, h, "rgba8", table.concat(pixels))
    local img = love.graphics.newImage(data)
    img:setFilter("nearest", "nearest")
    data:release()
    return img
  end
  -- place(col, row) -> the tile, its bank of colours, turned over in x, in y
  local function lay(cart, archive, tiles, palette, cols, rows, place)
    local Gr = engine("src.import.gen5.Graphics")
    local sheet, colors, out = Gr.ncgr(open(cart, archive, tiles)), {}, {}
    for i, c in ipairs(Gr.nclr(open(cart, archive, palette)).colors) do colors[i - 1] = string.char(c.r, c.g, c.b, 255) end
    local none = "\0\0\0\0"
    for row = 0, rows - 1 do
      for col = 0, cols - 1 do
        local tile, bank, overX, overY = place(col, row)
        for y = 0, 7 do
          local at = (row * 8 + y) * cols * 8 + col * 8
          for x = 0, 7 do
            local c = sheet:getPixel(tile, overX and 7 - x or x, overY and 7 - y or y)
            out[at + x + 1] = c > 0 and colors[(sheet.bpp == 4 and bank * 16 or 0) + c] or none
          end
        end
      end
    end
    return image(cols * 8, rows * 8, out)
  end

  -- a whole screen of 15-bit colours, a pixel after another
  function Px.picture(cart, archive, id, w, h)
    local d = open(cart, archive, id)
    assert(#d == w * h * 2, "not a picture of that size")
    local out, known, n = {}, {}, 0
    for at = 1, #d, 2 do
      local lo, hi = d:byte(at, at + 1)
      local v = lo + hi * 256
      local c = known[v]
      if not c then
        local r, g, b = v % 32, floor(v / 32) % 32, floor(v / 1024) % 32
        c = string.char(r * 8 + floor(r / 4), g * 8 + floor(g / 4), b * 8 + floor(b / 4), 255)
        known[v] = c
      end
      n = n + 1
      out[n] = c
    end
    return image(w, h, out)
  end

  function Px.tiles(cart, archive, tiles, palette, cols, rows, o)
    local first, bank = o and o.first or 0, o and o.bank or 0
    return lay(cart, archive, tiles, palette, cols, rows, function(col, row) return first + row * cols + col, bank end)
  end

  -- one of a screen's objects drawn with its middle at x, y: its parts, the last one at the back
  function Px.cell(cart, archive, tiles, cells, index, palette, x, y)
    local Cells = engine("src.import.gen5.Cells")
    local cell = assert(Cells.parse(open(cart, archive, cells)).cells[index + 1], "no such object")
    for i = #cell.oams, 1, -1 do
      local o = cell.oams[i]
      if not o.disabled then
        local img = Px.tiles(cart, archive, tiles, palette, o.width / 8, o.height / 8, { first = o.tile_index, bank = o.palette })
        love.graphics.draw(img, x + o.x + (o.flip_h and o.width or 0), y + o.y + (o.flip_v and o.height or 0), 0, o.flip_h and -1 or 1, o.flip_v and -1 or 1)
      end
    end
  end

  local function u16(d, at) return d:byte(at + 1) + d:byte(at + 2) * 256 end
  local function u32(d, at) return u16(d, at) + u16(d, at + 2) * 65536 end
  function Px.screen(cart, archive, tiles, map, palette, w, h)
    local d = open(cart, archive, map)
    local at = assert(d:find("NRCS", 1, true), "no tile map") + 7
    local wide, tall = u16(d, at) / 8, u16(d, at + 2) / 8
    return lay(cart, archive, tiles, palette, min(wide, w / 8), min(tall, h / 8), function(col, row)
      local v = u16(d, at + 12 + (row * wide + col) * 2)
      return v % 1024, floor(v / 4096), floor(v / 1024) % 2 == 1, floor(v / 2048) % 2 == 1
    end)
  end

  -- a sheet of textures (16 colours, the first one clear): the names' list, then where each is and how big
  function Px.sheet(cart, archive, member, which)
    local d = cart:member(archive, member)
    local t = u32(d, 12 + u16(d, 14) * 4)
    if d:sub(t + 1, t + 4) ~= "TEX0" then return nil end
    local function row(list, i)
      list = t + list
      if i >= d:byte(list + 2) then return nil end
      local e = list + u16(d, list + 6)
      return e + 4 + i * u16(d, e)
    end
    local tex, pal = row(u16(d, t + 14), which), row(u16(d, t + 52), 0)
    if not (tex and pal) then return nil end
    local how = u16(d, tex + 2)
    local w, h = 8 * 2 ^ (floor(how / 16) % 8), 8 * 2 ^ (floor(how / 128) % 8)
    if floor(how / 1024) % 8 ~= 3 then return nil end
    local from, ink = t + u32(d, t + 20) + u16(d, tex) * 8, t + u32(d, t + 56) + u16(d, pal) * 8
    local colors, out = { [0] = "\0\0\0\0" }, {}
    for i = 1, 15 do
      local v = u16(d, ink + i * 2)
      colors[i] = string.char(floor(v % 32 * 255 / 31), floor(floor(v / 32) % 32 * 255 / 31), floor(floor(v / 1024) % 32 * 255 / 31), 255)
    end
    for i = 0, w * h - 1 do
      local b = d:byte(from + floor(i / 2) + 1)
      out[i + 1] = colors[i % 2 == 0 and b % 16 or floor(b / 16)]
    end
    return { image = image(w, h, out), width = w, height = h }
  end
  return Px
end
