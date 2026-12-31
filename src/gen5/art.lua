-- Black and White's Pokemon and item pictures for the windows, src/gen4/art.lua's interface (its header). A Pokemon's
-- picture is its standing one, 96 x 96; the Pokedex's and the summary's moves as it does in battle. A sprite mod's
-- picture is shown where the engine has one for it.
--
--   Art = art(host, Gd, K, pixels)     pixels: src/gen5/pixels.lua's

return function(H, Gd, K, pixels)
  local engine, call = H.engine, Gd.call
  local Art = {}
  local Px = pixels(H)
  local icons, pics, items, walls, looks = {}, {}, {}, {}, {}
  local stage, stageFor, posed
  function Art.forget()
    icons, pics, items, walls, looks = {}, {}, {}, {}, {}
    stage = nil
  end
  local function rescissor() if K.rescissor then K.rescissor() end end

  -- (the engine's own keep every pose they have drawn: a stage of ours, struck after a dozen Pokemon)
  local STAGE = 12
  local function acting(key)
    local A, cart = engine("src.core.game5.battle.Art"), Gd.cart()
    if not (A and cart and love and love.graphics) then return nil end
    if not stage or stageFor ~= cart or posed.n >= STAGE and not posed[key] then
      stage, stageFor, posed = A.new(cart), cart, { n = 0 }
    end
    if not posed[key] then posed[key], posed.n = true, posed.n + 1 end
    return stage
  end
  -- a picture's key, and the little record the engine draws one by (an Egg's is a picture of its own)
  local function lookOf(sp, mon)
    local own = type(mon) == "table"
    if own and Gd.isEgg(mon) then
      local n = sp == 490 and 651 or 650
      return n, n
    end
    local form, shiny, female = own and tonumber(mon.form) or 0, own and Gd.shiny(mon), own and Gd.female(mon)
    local key = sp + Gd.FORM * form + (shiny and 0.5 or 0) + (female and 0.25 or 0)
    local look = looks[key]
    if not look then
      look = { id = sp, form = form, gender = female and 1 or 0, shiny = shiny or false }
      looks[key] = look
    end
    return key, look
  end

  -- ------- the small icons: two frames, one over the other
  function Art.icon(sp, mon)
    sp = tonumber(sp)
    local cart, Ic = Gd.cart(), engine("src.core.game5.Icons")
    if not (sp and cart and Ic and Gd.def(sp) and love and love.graphics) then return nil end
    local key, look = lookOf(sp, mon)
    local got = icons[key]
    if got ~= nil then return got or nil end
    got = false
    local egg = type(look) == "number"
    local DA = engine("src.mods.DSArt")
    local _, sheet = call(DA and DA.iconSheet, sp, egg and mon or nil)
    if type(sheet) == "table" and sheet.image then
      got = { image = sheet.image, w = sheet.w, h = sheet.h, quads = { [0] = sheet[0], sheet[1] } }
    else
      local img = call(Ic.tiles, cart, egg and { id = sp, egg = true } or look, 8)
      if img then
        got = { image = img, w = 32, h = 32, quads = {} }
        for i = 0, 1 do got.quads[i] = love.graphics.newQuad(0, i * 32, 32, 32, 32, 64) end
      end
    end
    icons[key] = got
    rescissor()
    return got or nil
  end
  function Art.drawIcon(sp, x, y, size, frame, r, g, b, a, mon)
    local ic = Art.icon(sp, mon)
    if not ic then return false end
    local k = size * K.sc / ic.w
    K.graphics().setColor(r or 1, g or 1, b or 1, a or K.getFade())
    K.graphics().draw(ic.image, ic.quads[(frame or 0) % 2], K.X(x), K.Y(y), 0, k, k)
    return true
  end

  -- ------- the pictures
  -- (the engine only draws its standing picture; kept from the actor it draws it with)
  local function standing(key, look)
    local mon = type(look) == "table" and look or { id = look, form = 0, gender = 0 }
    local DA = engine("src.mods.DSArt")
    local path, game = call(DA and DA.sprite, mon.id, false, nil, nil, mon.shiny)
    local own = path and call(DA.image, path, game)
    if own and own.image then return own.image end
    local A = acting(key)
    if not A then return nil end
    local G = love.graphics
    G.push("all")
    G.setScissor(0, 0, 0, 0)
    local ok = pcall(A.still, A, mon, 0, 0)
    G.pop()
    local actor = ok and call(A.actor, A, mon)
    return actor and actor.still or nil
  end
  function Art.pic(sp, mon)
    sp = tonumber(sp)
    if not (sp and Gd.def(sp) and love and love.graphics) then return nil end
    local key, look = lookOf(sp, mon)
    local got = pics[key]
    if got ~= nil then return got or nil end
    local img = standing(key, look)
    got = img and { image = img, w = img:getWidth(), h = img:getHeight(), box = math.max(img:getDimensions()) } or false
    pics[key] = got
    rescissor()
    return got or nil
  end
  -- the empty rows under a picture's feet, of its height (read back once, kept on it): never from inside a draw
  function Art.foot(sp, mon)
    local pic = Art.pic(sp, mon)
    if not pic then return 0 end
    if pic.foot then return pic.foot end
    pic.foot = 0
    local G = love.graphics
    local okC, c = pcall(G.newCanvas, pic.w, pic.h, { dpiscale = 1 })
    if not (okC and c) then return 0 end
    G.push("all")
    local ok, data = pcall(function()
      G.reset()
      G.setCanvas(c)
      G.clear(0, 0, 0, 0)
      G.draw(pic.image)
      G.setCanvas()
      return c:newImageData()
    end)
    G.pop()
    if ok and data and data.getPixel then
      pcall(function()
        for y = pic.h - 1, 0, -1 do
          for x = 0, pic.w - 1 do
            local _, _, _, a = data:getPixel(x, y)
            if (tonumber(a) or 0) > 0.1 then
              pic.foot = (pic.h - 1 - y) / pic.box
              return
            end
          end
        end
      end)
      if data.release then pcall(data.release, data) end
    end
    if c.release then pcall(c.release, c) end
    rescissor()
    return pic.foot
  end
  function Art.drawPic(sp, x, y, size, a, mon)
    local pic = Art.pic(sp, mon)
    if not pic then return false end
    local G, k = K.graphics(), size * K.sc / pic.box
    G.setColor(1, 1, 1, a or K.getFade())
    G.draw(pic.image, K.X(x + size / 2), K.Y(y + size), 0, k, k, pic.w / 2, pic.h)
    return true
  end
  -- (in motion, its feet at x, y: the battle's own, all of the time; its box is the standing picture's)
  local FOOT = 8
  function Art.drawLive(sp, mon, x, y, k, clock, _, scale)
    local key, look = lookOf(sp, mon)
    local A = acting(key)
    if not (A and pcall(A.sprite, A, look, x, y - FOOT * k, k * scale, clock, false, true)) then
      local pic = Art.pic(sp, mon)
      if pic then K.graphics().draw(pic.image, x, y, 0, k * scale, k * scale, pic.w / 2, pic.h) end
    end
  end
  function Art.cry(sp)
    local g = H.game()
    if g and g.audio and g.audio.cry and Gd.def(sp) then call(g.audio.cry, g.audio, tonumber(sp)) end
  end

  function Art.drawItem(id, x, y, size, a)
    local img = items[id]
    if img == nil then
      local it, I, cart = Gd.item(id), Gd.inventory(), Gd.cart()
      img = false
      if it and I and love and love.graphics then
        local tiles, palette = call(I.icon, cart, it.num)
        img = tiles and call(Px.tiles, cart, "a/0/2/5", tiles, palette, 4, 4) or false
      end
      items[id] = img
      rescissor()
    end
    if not img then return false end
    local G, k = K.graphics(), size * K.sc / 32
    G.setColor(1, 1, 1, a or K.getFade())
    G.draw(img, K.X(x), K.Y(y), 0, k, k)
    return true
  end

  -- a box's wallpaper (from 1), the panel under its name's plate
  local PANEL = { 7, 40, 154, 113 }
  function Art.wall(id)
    local q = walls[id]
    if q == nil then
      local img = Gd.cart() and call(Px.screen, Gd.cart(), "a/1/1/6", 13 + id, 13, 37 + id, 168, 160)
      q = img and { image = img, w = PANEL[3], h = PANEL[4],
                    quad = love.graphics.newQuad(PANEL[1], PANEL[2], PANEL[3], PANEL[4], img:getDimensions()) } or false
      walls[id] = q
      rescissor()
    end
    return q or nil
  end
  -- (the counters' own person in every Center: the sheet's first of each way it looks)
  local CLERK, WAYS = 78, { 3, 0, 6 }
  function Art.clerk()
    local g, poses = H.game(), {}
    local sheet = g and g.field and g.field.models and g.field.models[CLERK]
    for i, at in ipairs(WAYS) do poses[i] = sheet and call(Px.sheet, Gd.cart(), "a/0/4/9", sheet, at) or nil end
    return poses
  end
  return Art
end
