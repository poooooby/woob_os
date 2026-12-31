-- The trainer card, modern, on HeartGold / SoulSilver (src/apps/trainercard.lua the window): START's card
-- (TrainerCard.open) opens ours over the START menu, and closing it is back there. What it says is the game's own: its
-- stars (TrainerCard.stars, 0 to 5, the tier four of them at most), its records, the Pokedex as ours counts it, Johto's
-- Badges and, once the game's card has room for them, Kanto's. The portrait, the Badges and the leaders are the cart's, each cut to its
-- own edges once. The game's own card, the one that can be signed, is a button of the window (card.classic).
--
--   Gt = trainercard(host, Gd, deps)   deps: Sh, on(), T, kit, dex (env.dex), wrap (menus.lua's), standIn(), log
--   Gt.install() (game.ready) ; Gt.read(game) -> the window's model

local floor, min = math.floor, math.min

local JOHTO = {
  { "Zephyr", "Falkner", { 200, 222, 255 } }, { "Hive", "Bugsy", { 255, 204, 60 } },
  { "Plain", "Whitney", { 255, 170, 204 } }, { "Fog", "Morty", { 170, 140, 224 } },
  { "Storm", "Chuck", { 130, 170, 236 } }, { "Mineral", "Jasmine", { 196, 204, 214 } },
  { "Glacier", "Pryce", { 150, 222, 255 } }, { "Rising", "Clair", { 255, 140, 60 } },
}
local KANTO = {
  { "Boulder", "Brock", { 176, 176, 188 } }, { "Cascade", "Misty", { 80, 156, 255 } },
  { "Thunder", "Lt. Surge", { 255, 196, 60 } }, { "Rainbow", "Erika", { 120, 220, 130 } },
  { "Soul", "Janine", { 244, 110, 170 } }, { "Marsh", "Sabrina", { 236, 196, 70 } },
  { "Volcano", "Blaine", { 255, 96, 60 } }, { "Earth", "Blue", { 96, 204, 112 } },
}
local ART, CLEAR = "a/0/4/9", "2404"
local BADGE = { path = ART, tiles = 46, cells = 58, anims = 59, colors = 30, stride = 4 }

return function(H, Gd, deps)
  local Gt = {}
  local engine, call, T = H.engine, Gd.call, deps.T
  local PATH = "src.core.game4.TrainerCard"
  local function num(v) return floor(tonumber(v) or 0) end
  local function grouped(n) return (tostring(num(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end

  -- ------- the pictures: drawn once each into a canvas of the cart's pixels, cut to what's drawn
  local pics, picsFor = {}, nil
  local function cut(key, w, h, paint)
    if picsFor ~= Gd.cart() then pics, picsFor = {}, Gd.cart() end
    if pics[key] ~= nil then return pics[key] or nil end
    pics[key] = false
    local LG = love and love.graphics
    if not (LG and LG.newCanvas) then return nil end
    local ok, err = pcall(function()
      local canvas = LG.newCanvas(w, h, { dpiscale = 1 })
      LG.push("all")
      LG.reset()
      LG.setCanvas(canvas)
      LG.clear(0, 0, 0, 0)
      local okP, errP = pcall(paint, LG)
      LG.setCanvas()
      LG.pop()
      if not okP then error(errP, 0) end
      local data = canvas:newImageData()
      canvas:release()
      local x0, y0, x1, y1 = w, h, -1, -1
      for y = 0, h - 1 do
        for x = 0, w - 1 do
          local _, _, _, a = data:getPixel(x, y)
          if a > 0 then
            if x < x0 then x0 = x end
            if x > x1 then x1 = x end
            if y < y0 then y0 = y end
            if y > y1 then y1 = y end
          end
        end
      end
      if x1 < 0 then return end
      local img = LG.newImage(data)
      img:setFilter("nearest", "nearest")
      pics[key] = { image = img, w = x1 - x0 + 1, h = y1 - y0 + 1,
                    quad = LG.newQuad(x0, y0, x1 - x0 + 1, y1 - y0 + 1, w, h) }
    end)
    if not ok and deps.log then deps.log("the trainer card's pictures: %s", tostring(err)) end
    if deps.kit.rescissor then deps.kit.rescissor() end
    return pics[key] or nil
  end
  local function portrait(p, stars)
    local U, C, Actors = engine("src.core.game4.UiArt"), engine(PATH), engine("src.core.game4.Actors")
    local cart = Gd.cart()
    if not (U and C and Actors and cart) then return nil end
    local male = p.sprite == Actors.male
    return cut((male and "m" or "f") .. stars, 256, 192, function(LG)
      LG.draw(U.screen(cart, ART, 44, male and 54 or 55, C.palette(cart, p)))
    end)
  end
  -- (by the game's card's own hand: the readers behind it aren't a mod's to load)
  local function badge(id)
    if picsFor == Gd.cart() and pics[id] ~= nil then return pics[id] or nil end
    local C, cart = engine(PATH), Gd.cart()
    if not (C and C.sprite and cart) then return nil end
    return cut(id, 128, 128, function() C.sprite({ cart = cart, tick = 0 }, BADGE, id, 64, 64, nil, 0) end)
  end
  -- (the leaders look out of the game's case of both regions' Badges: a square of each)
  local ROW = { 26, 66, 114, 154 }
  local faces = {}
  local function face(n)
    local U, cart = engine("src.core.game4.UiArt"), Gd.cart()
    local case = U and cart and cut("case", 256, 192, function(LG) LG.draw(U.screen(cart, ART, 43, 52, 28)) end)
    if not case then return nil end
    if faces.case ~= case then
      faces = { case = case }
      for i = 0, 15 do
        faces[i] = { image = case.image, w = 28, h = 28,
                     quad = love.graphics.newQuad(62 + 48 * (i % 4), ROW[floor(i / 4) + 1], 28, 28, 256, 192) }
      end
    end
    return faces[n]
  end
  local function put(pic, x, y, s, have)
    local K = deps.kit
    if have == false then K.graphics().setColor(0, 0, 0, 0.55 * K.getFade()) else K.graphics().setColor(1, 1, 1, K.getFade()) end
    K.graphics().draw(pic.image, pic.quad, x, y, 0, s, s)
  end

  -- ------- what it says
  local function badges(p, title, list, from)
    local Profile = engine("src.core.game4.Profile")
    local set, n = { title = T(title), badges = {} }, 0
    for i, def in ipairs(list) do
      local have = Profile ~= nil and Profile.hasBadge(p, from + i - 1) == true
      if have then n = n + 1 end
      set.badges[i] = { name = def[1], leader = def[2], have = have, color = def[3] }
    end
    return set, n
  end

  function Gt.read(game)
    local p, C, R = game and game.player, engine(PATH), engine("src.core.game4.Records")
    if not (p and C and R) then return nil end
    local clear = (p.flags or {})[CLEAR] ~= nil and (p.flags or {})[CLEAR] ~= false
    local time = num(p.playtime)
    local stars = C.stars(p)
    local card = { name = tostring(p.name or ""), female = not (engine("src.core.game4.Actors") or {}).male
                     or p.sprite ~= engine("src.core.game4.Actors").male,
                   idText = string.format("%05d", num(p.trainerId) % 65536), money = Gd.money(p),
                   hours = min(999, floor(time / 3600)), minutes = floor(time / 60) % 60, region = T("tc.region.johto"),
                   stars = stars, maxStars = 5, tier = min(4, stars), sets = {}, records = {}, party = {} }
    if p.dex and deps.dex then
      local book = call(deps.dex.open, p)
      local mode = book and book.modes and book.modes[#book.modes]
      local n = mode and book.counts and book.counts[mode]
      if n then card.dex = { caught = num(n.caught), seen = num(n.seen), total = book.lists[mode] and #book.lists[mode] or 0 } end
    end
    local johto, kanto
    card.sets[1], johto = badges(p, "tc.badges.johto", JOHTO, 0)
    if clear then card.sets[2], kanto = badges(p, "tc.badges.kanto", KANTO, 8) end
    local entries = num(type(p.hallOfFame) == "table" and p.hallOfFame.total)
    if entries > 0 then card.champion = T.f("tc.championTimes", tostring(entries)) end

    local recs = card.records
    local function add(icon, color, label, value, sub)
      recs[#recs + 1] = { icon = icon, color = color, label = T(label), value = value, sub = sub }
    end
    local function sum(...)
      local n = 0
      for _, id in ipairs({ ... }) do n = n + num(R.get(p, id)) end
      return n
    end
    local text = engine("src.core.game4.Dialogue")
    local _, back = call(C.rows, p, text and call(text.new, Gd.cart()))
    if clear and back and back[1] and back[1][4] then add("medal", { 255, 184, 40 }, "tc.rec.debut", Gd.clean(back[1][4])) end
    add("check", { 255, 149, 0 }, "tc.rec.badges", string.format("%d / %d", johto + (kanto or 0), kanto and 16 or 8))
    local link = sum(33, 26, 21, 25, 92, 20)
    if link > 0 then add("network", { 10, 132, 255 }, "tc.rec.link", grouped(link), T.f("tc.winLoss", grouped(sum(22, 27)), grouped(sum(23, 28)))) end
    local trades = sum(20, 25)
    if trades > 0 then add("internet", { 90, 200, 250 }, "tc.rec.trades", grouped(trades)) end
    if card.dex then
      add("pokeball", { 236, 64, 72 }, "tc.rec.owned", grouped(card.dex.caught))
      add("eye", { 90, 200, 250 }, "tc.rec.seen", grouped(card.dex.seen))
    end
    for _, r in ipairs({ { "cube", { 255, 204, 120 }, "tc.rec.eggs", 12 }, { "shoes", { 120, 200, 120 }, "tc.rec.steps", 1 } }) do
      local n = sum(r[4])
      if n > 0 then add(r[1], r[2], r[3], grouped(n)) end
    end
    if num(p.coins) > 0 then add("pokedollar", { 52, 199, 89 }, "tc.rec.coins", grouped(p.coins)) end

    for i, mon in ipairs(p.party or {}) do
      if i <= 6 and not Gd.isEgg(mon) then
        card.party[#card.party + 1] = { sp = mon.species + Gd.FORM * num(mon.form), level = tonumber(mon.level), mon = mon }
      end
    end
    card.art = Gt.pictures(p, stars)
    return card
  end
  -- the pictures alone (the title menu's too: src/gen4/title.lua)
  function Gt.pictures(p, stars)
    return {
      portrait = function(cx, foot, w, h)
        local K, pic = deps.kit, portrait(p, stars)
        if not pic then return false end
        local s = min(w / pic.w, h / pic.h) * K.sc
        if floor(s) >= 1 and floor(s) >= s * 0.85 then s = floor(s) end
        put(pic, K.X(cx) - pic.w * s / 2, K.Y(foot) - pic.h * s, s)
        return true
      end,
      badge = function(set, i, cx, cy, size, _, have)
        local K, pic = deps.kit, badge(((set or 1) - 1) * 8 + i - 1)
        if not pic then return end
        local s = size / math.max(pic.w, pic.h) * K.sc
        put(pic, K.X(cx) - pic.w * s / 2, K.Y(cy) - pic.h * s / 2, s, have)
      end,
      face = function(set, i, cx, cy, size)
        local K, pic = deps.kit, face((set - 1) * 8 + i - 1)
        if not pic then return end
        local s = size / pic.w * K.sc
        put(pic, K.X(cx) - pic.w * s / 2, K.Y(cy) - pic.h * s / 2, s)
      end,
    }
  end

  Gt.cut, Gt.put, Gt.grouped = cut, put, grouped   -- (src/gen5/trainercard.lua's too)

  function Gt.install()
    local w
    w = deps.wrap(PATH, function(game, done)
      if deps.on() ~= true or game ~= H.game() then return nil end
      local card = Gt.read(game)
      if not card then return nil end
      local classic = false
      card.classic = function() classic = true end
      local ok = deps.Sh.openFull("trainercard", game.player, function()
        if classic then return w.orig(game, done) end
        if done then done() end
      end, nil, { menu = card, chrome = false, noHints = true, grow = true })
      return ok and deps.standIn() or nil
    end, "open")
  end
  return Gt
end
