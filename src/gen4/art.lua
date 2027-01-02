-- HeartGold and SoulSilver's Pokemon and item pictures for the windows: the cart's own, through the engine's readers
-- (a sprite mod's picture is what the engine hands back for one it replaces). The interface is src/gb/art.lua's.
--
--   Art = art(host, Gd, K)
--   Art.icon(sp, mon) -> { image, w, h (32 each, or a mod's own), quads (two, 0 and 1) } | nil ; Art.pic(sp, mon) -> { image, w, h, box, x0 .. } | nil
--   Art.livePic(sp, mon, seconds) -> image, dx, dy, sx, sy : its battle animation at that moment, then still
--   Art.drawIcon(sp, x, y, size, frame, r, g, b, a, mon) ; Art.drawPic(sp, x, y, size, a, mon)   (units, through the kit)
--   Art.drawItem(id, x, y, size, a) -> true when drawn ; Art.forget()

return function(H, Gd, K)
  local engine = H.engine
  local Art = {}
  local icons, pics, items = {}, {}, {}
  function Art.forget() icons, pics, items = {}, {}, {} end

  local function formOf(sp, mon)
    local F = engine("src.core.game4.Forms")
    return F and F.valid(sp, type(mon) == "table" and mon.species == sp and mon.form or 0) or 0
  end

  function Art.icon(sp, mon)
    sp = tonumber(sp)
    local cart, F, U = Gd.cart(), engine("src.core.game4.Forms"), engine("src.core.game4.UiArt")
    if not (sp and cart and F and U and love and love.graphics) then return nil end
    local egg = type(mon) == "table" and Gd.isEgg(mon)
    local form = formOf(sp, mon)
    local key = egg and (sp == 490 and -2 or -1) or sp + Gd.FORM * form
    local got = icons[key]
    if got ~= nil then return got or nil end
    got = false
    -- (an icon a mod has for it comes first: the cart has none for an added species, only its stand-in's)
    local DA, M = engine("src.mods.DSArt"), engine("src.core.game4.Mail")
    local _, sheet = Gd.call(DA and DA.iconSheet, sp, egg and mon or nil)
    local own = type(sheet) == "table" and sheet.image and sheet or nil
    if own then got = { image = own.image, w = own.w, h = own.h, quads = { [0] = own[0], own[1] } } end
    local member, palette
    if not own then member, palette = Gd.call(M and M.icon, cart, { species = sp, form = form, egg = egg or nil }) end
    if member then
      local img = Gd.call(U.tiles, cart, "a/0/2/0", member, 0, 4, 8, { palette = palette or 0 })
      if img then
        got = { image = img, w = 32, h = 32, quads = {} }
        for i = 0, 1 do got.quads[i] = love.graphics.newQuad(0, i * 32, 32, 32, 32, 64) end
      end
    end
    icons[key] = got
    if K.rescissor then K.rescissor() end
    return got or nil
  end
  function Art.drawIcon(sp, x, y, size, frame, r, g, b, a, mon)
    local ic = Art.icon(sp, mon)
    if not ic then return false end
    local G, k = K.graphics(), size * K.sc
    G.setColor(r or 1, g or 1, b or 1, a or K.getFade())
    G.draw(ic.image, ic.quads[(frame or 0) % 2], K.X(x), K.Y(y), 0, k / ic.w, k / ic.h)
    return true
  end

  -- a front picture: 80 x 80, the Pokemon standing in it where the battle has it
  local function portrait(sp, mon, frame)
    local P, F, cart = engine("src.core.game4.battle.Portrait"), engine("src.core.game4.Forms"), Gd.cart()
    if not (P and F and cart) then return nil end
    if type(mon) == "table" and Gd.isEgg(mon) then
      return Gd.call(P.get, cart, F.look(494, sp == 490 and 1 or 0), false, frame or 1, false, false)
    end
    return Gd.call(P.get, cart, F.look(sp, formOf(sp, mon), type(mon) == "table" and mon.pid or 0), false, frame or 1,
                   Gd.female(mon), Gd.shiny(mon))
  end
  function Art.pic(sp, mon)
    sp = tonumber(sp)
    if not (sp and Gd.def(sp)) then return nil end
    -- (Spinda: each its own spots, so the engine keeps those, and only the last few)
    local shy = type(mon) == "table"
    local key = sp == 327 and shy and mon.pid and mon
      or sp + Gd.FORM * formOf(sp, mon) + (shy and Gd.shiny(mon) and 0.5 or 0) + (shy and Gd.female(mon) and 0.25 or 0)
         + (shy and Gd.isEgg(mon) and 0.125 or 0)
    local got = pics[key]
    if got ~= nil then return got or nil end
    local img = portrait(sp, mon, 1)
    got = img and { image = img, w = img:getWidth(), h = img:getHeight(), box = math.max(img:getDimensions()) } or false
    -- (the rows under its feet, as the cart's own height table has them)
    if got and not (type(mon) == "table" and Gd.isEgg(mon)) then
      local P, F = engine("src.core.game4.battle.Portrait"), engine("src.core.game4.Forms")
      local rows = P and F and Gd.call(P.lift, Gd.cart(), F.look(sp, formOf(sp, mon), type(mon) == "table" and mon.pid or 0), false, Gd.female(mon))
      got.foot = (tonumber(rows) or 0) / 80
    end
    if type(key) == "number" then pics[key] = got end
    if K.rescissor then K.rescissor() end
    return got or nil
  end
  function Art.drawPic(sp, x, y, size, a, mon)
    local pic = Art.pic(sp, mon)
    if not pic then return false end
    local G, k = K.graphics(), size * K.sc / pic.box
    G.setColor(1, 1, 1, a or K.getFade())
    G.draw(pic.image, K.X(x + size / 2), K.Y(y + size), 0, k, k, pic.w / 2, pic.h)
    return true
  end
  -- its battle entrance (the cart's own motion and second picture), `seconds` in; still after it
  function Art.livePic(sp, mon, seconds)
    local P, cart = engine("src.core.game4.battle.Portrait"), Gd.cart()
    local pose = P and cart and Gd.call(P.pose, cart, sp, false, seconds)
    if type(pose) ~= "table" then return portrait(sp, mon, 1), 0, 0, 1, 1, 0 end
    return portrait(sp, mon, pose.frame), pose.x or 0, pose.y or 0, pose.sx or 1, pose.sy or 1, pose.rotation or 0
  end

  -- the Pokedex's picture in motion: `t` seconds after it was chosen, `clock` running; its feet at x, y (pixels), k a scale
  local LIVE = 2.6
  local function live(sp, mon, t)
    if t < 0 or t > LIVE then return nil end
    return Art.livePic(sp, mon, t)
  end
  function Art.drawLive(sp, mon, x, y, k, clock, t, scale)
    local pic = Art.pic(sp, mon)
    if not pic then return end
    -- (its battle entrance once chosen, then breathing)
    local ok, img, dx, dy, sx, sy, rot = pcall(live, sp, mon, t)
    if not ok or not img then
      local b = 1 + 0.018 * math.sin(clock * 2.3)
      img, dx, dy, sx, sy, rot = pic.image, 0, 0, 2 - b, b, 0
    end
    -- (turned and stretched round its feet, as the battle does)
    local s = k * scale
    K.graphics().draw(img, x + (dx or 0) * s, y + (dy or 0) * s, rot or 0, s * (sx or 1), s * (sy or 1), pic.w / 2, pic.h)
  end

  -- (a cry, as the game's own Pokedex plays one)
  function Art.cry(sp, mon)
    local g, Sound = H.game(), engine("src.core.game4.field.Sound")
    if g and Sound and Sound.cry and Gd.def(sp) then
      pcall(Sound.cry, g, { species = tonumber(sp), form = mon and mon.form, pid = mon and mon.pid }, nil, 127)
    end
  end

  -- a box's wallpaper (from 1), the game's own: its panel alone, not the name's plate -> { image, quad, w, h } | nil
  local wallKit, wallCart, walls = nil, nil, {}
  local PANEL = { 7, 40, 154, 113 }
  function Art.wall(id)
    local cart = Gd.cart()
    if wallCart ~= cart then
      local DK, Wi, Draw = engine("src.core.game4.dex.Kit"), engine("src.core.game4.battle.Widgets"),
                           engine("src.core.game4.boxes.Draw")
      wallKit = cart and DK and Wi and Draw and DK.new(cart, Wi.new(cart), "a/0/1/9", Draw.sets) or nil
      wallCart, walls = cart, {}
    end
    local q = walls[id]
    if q == nil then
      local img = wallKit and Gd.call(wallKit.layer, wallKit, 15 + id, 15, 39 + id)
      q = img and { image = img, w = PANEL[3], h = PANEL[4],
                    quad = love.graphics.newQuad(PANEL[1], PANEL[2], PANEL[3], PANEL[4], img:getDimensions()) } or false
      walls[id] = q
      if K.rescissor then K.rescissor() end
    end
    return q or nil
  end
  -- the Marts' clerk, looking down, up and to the side -> { { image, width, height } .. }
  local CLERK = 193
  function Art.clerk()
    local cart, Actors, poses = Gd.cart(), engine("src.core.game4.Actors"), {}
    local people = cart and Actors and Gd.call(Actors.new, cart)
    for i, dir in ipairs({ "down", "up", "left" }) do
      poses[i] = people and Gd.call(people.image, people, CLERK, dir, 0) or nil
    end
    return poses
  end

  function Art.drawItem(id, x, y, size, a)
    local img = items[id]
    if img == nil then
      local it, I = Gd.item(id), Gd.inventory()
      img = it and I and love and love.graphics and Gd.call(I.icon, Gd.cart(), it.num) or false
      items[id] = img
      if K.rescissor then K.rescissor() end
    end
    if not img then return false end
    local G, k = K.graphics(), size * K.sc / 32
    G.setColor(1, 1, 1, a or K.getFade())
    G.draw(img, K.X(x), K.Y(y), 0, k, k)
    return true
  end
  return Art
end
