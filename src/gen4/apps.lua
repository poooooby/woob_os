-- Every app's model on HeartGold / SoulSilver: this game's own (src/gen4/*.lua) and the shared ones (src/auction.lua,
-- src/gts.lua, src/slots.lua, the Casino's ...) over src/gen4/port.lua, put on `env` for the windows, as
-- src/gb/main.lua does for the Game Boy games.
--
--   local Play = apps({ mod, env, host, kit, T, settings, option, load(path), warn, notify(kind, data, quiet, appId),
--                       game = { data, art, port, boxes, items, mail, mart, hall, play }, shared = { bank .. news },
--                       windows = { slots, summary_ctl, type_art } })   -> src/gen4/play.lua's, or nil

return function(d)
  local mod, env, Host, Kit, T, Settings = d.mod, d.env, d.host, d.kit, d.T, d.settings
  local option, load, warn = d.option, d.load, d.warn
  local G4, M4, W4 = d.game, d.shared, d.windows
  local engine = Host.engine
  local floor, max, min = math.floor, math.max, math.min
  if not (G4.data and G4.port and G4.art) then return nil end

  -- ------- the game's facts and pictures
  local Gd = G4.data(Host)
  if T and T.titled then Gd.setTitler(T.titled) end
  local Art = G4.art(Host, Gd, Kit)
  env.gd, env.art, env.money = Gd, Art, Gd.money
  env.forgetPictures = function()
    if env.bx then env.bx.forgetPictures() end
    Art.forget()
  end
  env.itemName = function(id) return Gd.itemName(env.port.item(id)) end
  env.forgetMon = function(mon) if env.bx then env.bx.forget(mon) end end
  Gd.typeWord = function(id)
    local key = "type." .. tostring(id)
    return T and T.has and T.has(key) and T(key) or nil
  end
  Gd.wordsCode = function() return T and T.code and T.code() or nil end
  Gd.eggName = function() return T and T("sum.egg") or "Egg" end
  env.typeName = Gd.typeName
  -- (the Pokedex writes a form as species + Gd.FORM x form: -> the species and a stand-in for that one)
  local stand = {}
  local function formed(sp, shiny)
    sp = tonumber(sp) or 0
    if sp < Gd.FORM and not shiny then return sp, nil end
    local key = shiny and -sp or sp
    local got = stand[key]
    if not got then
      local base, form = Gd.split(sp)
      got = { species = base, form = form, isShiny = shiny and true or nil }
      stand[key] = got
    end
    return got.species, got
  end
  env.monIcon = function(sp, x, y, size, frame, r, g, b, a)
    local base, mon = formed(sp)
    Art.drawIcon(base, x, y, size, frame, r, g, b, a, mon)
  end
  env.monIconOf = function(mon, x, y, size, frame, a)
    if type(mon) == "table" then return Art.drawIcon(mon.species, x, y, size, frame, 1, 1, 1, a, mon) end
  end
  env.monPic = function(sp, x, y, size, a, mon)
    local base, one = formed(sp)
    return Art.drawPic(base, x, y, size, a, mon or one)
  end
  env.itemIcon = function(id, x, y, size, a) return Art.drawItem(env.port.item(id), x, y, size, a) end

  -- (a cry, as the game's own Pokedex plays one)
  env.cry = function(sp, mon)
    local g, Sound = Host.game(), engine("src.core.game4.field.Sound")
    if not mon then sp, mon = formed(sp) end
    if g and Sound and Sound.cry and Gd.def(sp) then
      pcall(Sound.cry, g, { species = tonumber(sp), form = mon and mon.form, pid = mon and mon.pid }, nil, 127)
    end
  end
  Gd.cry = env.cry
  -- a Pokemon's picture alive: its battle entrance once it's chosen (the cart's motion, twice as tall as wide a
  -- squash at most), then breathing
  local LIVE = 2.6
  local function live(sp, mon, t)
    if t < 0 or t > LIVE then return nil end
    return Art.livePic(sp, mon, t)
  end
  local measured = {}
  env.dexSprite = {
    -- (where the picture's drawn pixels sit in draw()'s box, as fractions of its size; read once per species)
    measure = function(sp)
      local m = measured[sp]
      if m == nil then
        m = false
        local base, mon = formed(sp)
        local pic, Sz = Art.pic(base, mon), env.sizeArt
        local u0, v0, u1, v1
        if pic and Sz then u0, v0, u1, v1 = Sz.bounds(pic.image) end
        if u0 then
          m = { fx0 = (u0 - pic.w / 2) / pic.box, fx1 = (u1 - pic.w / 2) / pic.box,
                fy0 = (v0 - pic.h) / pic.box + 0.5, fy1 = (v1 - pic.h) / pic.box + 0.5 }
        end
        measured[sp] = m
      end
      return m or nil
    end,
    start = function() end, stop = function() end,
    pack = function() return false end,
    draw = function(sp, cx, cy, size, clock, chosenAt, scale, alpha, shiny, mon)
      local base, one = formed(sp, shiny)
      sp, mon = base, mon or one
      local pic = Art.pic(sp, mon)
      if not pic then return end
      local G, k0 = Kit.graphics(), size * Kit.sc / pic.box
      local k = k0 * (scale or 1)
      local ok, img, dx, dy, sx, sy, rot = pcall(live, sp, mon, clock - (chosenAt or -10))
      if not ok or not img then
        local b = 1 + 0.018 * math.sin(clock * 2.3)
        img, dx, dy, sx, sy, rot = pic.image, 0, 0, 2 - b, b, 0
      end
      G.setColor(1, 1, 1, alpha or 1)
      -- (turned and stretched round its feet, as the battle does)
      G.draw(img, Kit.X(cx) + (dx or 0) * k, Kit.Y(cy) + pic.box / 2 * k0 + (dy or 0) * k, rot or 0, k * (sx or 1), k * (sy or 1),
             pic.w / 2, pic.h)
    end,
  }

  -- ------- the save's own: the Bag, Boxes, Mail, the Hall of Fame
  local placeWord = T and T.place
  env.inv = G4.items and G4.items(Host, Gd) or nil
  env.bx = G4.boxes and G4.boxes(Host, Gd, Art, { placeWord = placeWord }) or nil
  env.mb = G4.mail and G4.mail(Host, Gd) or nil
  env.hall = G4.hall and G4.hall(Host, Gd) or nil
  -- a box's wallpaper, the game's own (its panel alone, not the name's plate), cut to fill a frame
  local wallKit, wallCart, walls = nil, nil, {}
  local PANEL = { 7, 40, 154, 113 }
  env.boxWall = function(id, x, y, w, h)
    local cart = Gd.cart()
    if wallCart ~= cart then
      local DK, Wi, Draw = engine("src.core.game4.dex.Kit"), engine("src.core.game4.battle.Widgets"),
                           engine("src.core.game4.boxes.Draw")
      wallKit = cart and DK and Wi and Draw and DK.new(cart, Wi.new(cart), "a/0/1/9", Draw.sets) or nil
      wallCart, walls = cart, {}
    end
    id = floor(tonumber(id) or 1)
    local q = walls[id]
    if q == nil then
      local img = wallKit and Gd.call(wallKit.layer, wallKit, 15 + id, 15, 39 + id)
      q = img and { image = img, w = PANEL[3], h = PANEL[4],
                    quad = love.graphics.newQuad(PANEL[1], PANEL[2], PANEL[3], PANEL[4], img:getDimensions()) } or false
      walls[id] = q
      Kit.rescissor()
    end
    if not q then return false end
    local G = Kit.graphics()
    local px, py, pw, ph = Kit.X(x), Kit.Y(y), w * Kit.sc, h * Kit.sc
    local k = max(pw / q.w, ph / q.h)
    local sx, sy, sw, sh = G.getScissor()
    G.intersectScissor(floor(px), floor(py), math.ceil(pw), math.ceil(ph))
    G.setColor(1, 1, 1, 1)
    G.draw(q.image, q.quad, px + (pw - q.w * k) / 2, py + (ph - q.h * k) / 2, 0, k, k)
    if sx then G.setScissor(sx, sy, sw, sh) else G.setScissor() end
    return true
  end
  env.boxWallCount = function() return env.bx and env.bx.wallpaperCount(Host.session()) or 16 end

  -- ------- the play-tied models
  local NOTIFY_APP = { gts = "gts", bank = "bank", challenge = "challenges", errand = "errands", swarm = "news",
                       story = "news", cageSoon = "slots", cageGone = "slots" }
  local function notify(kind, data, quiet) d.notify(kind, data, quiet, NOTIFY_APP[kind] or "auction") end
  local Port = G4.port(Host, Gd, { bank = function() return env.bank end, bx = function() return env.bx end })
  env.port = Port
  local Play = G4.play and G4.play(Host, Gd, { placeWord = placeWord }) or nil
  -- the Pokedex (src/gen4/dex.lua), and its Size tab's trainer
  local makeSize = load("src/size_art.lua")
  env.sizeArt = makeSize and makeSize(mod, Kit) or nil
  env.dex = G4.dex and G4.dex(Host, Gd, { T = T, port = Port, place = Play and Play.place or nil }) or nil
  -- the Pokegear's Phone and Radio
  env.phone = G4.phone and G4.phone(Host, Gd, { save = mod.save, now = os.time, place = Play and Play.place or nil,
    jingle = function(id)
      local g = Host.game()
      if g and g.audio and g.audio.fanfare then g.audio:fanfare(id) end
    end }) or nil
  env.radio = G4.radio and G4.radio(Host, Gd) or nil
  local session = Host.session
  -- (the shared models' Gen 3 engine: nothing here, the port answers instead)
  local function noEngine() return nil end
  -- (this save's seed: the player's IDs and name)
  local function seed(s)
    local h, name = (tonumber(s and s.trainerId) or 1) + (tonumber(s and s.secretId) or 0) * 7, tostring(s and s.name or "")
    for i = 1, #name do h = (h * 131 + name:byte(i)) % 2147483647 end
    return h % 2147483647 + 1
  end
  local function badges(s) return min(8, Gd.badges(s)) end
  local function hasItem(id) return Gd.item(Port.item(id)) ~= nil end
  local save = mod.save
  local function day(t) return env.journal and env.journal.day(t) or floor(t / 86400) end

  env.mart = G4.mart and env.inv and G4.mart(Host, Gd, env.inv, { save = save, pay = Port.pay }) or nil
  env.bank = M4.bank and M4.bank(noEngine, { save = save, now = os.time, notify = notify,
    wallet = { get = Gd.money, set = Gd.setMoney, cap = Gd.MAX_MONEY }, commas = T and T.commas }) or nil
  env.auction = M4.auction and M4.auction(noEngine, {
    save = save, now = os.time, seed = seed, badges = badges, notify = notify, port = Port,
    soon = function() return (tonumber(Settings and Settings.get("soonMinutes", 10)) or 10) * 60 end,
  }) or nil
  -- (TMs 01 to 92 are items 328 to 419: Thunder 25, Blizzard 14, Fire Blast 38, Earthquake 26, Hyper Beam 15)
  local function tm(n) return Gd.key(327 + n) end
  local PRIZES = {
    { kind = "item", id = "NUGGET", cost = 5 }, { kind = "item", id = "RARE_CANDY", cost = 8 },
    { kind = "item", id = "PP_UP", cost = 12 }, { kind = "mon", dex = 63, cost = 20 }, { kind = "mon", dex = 35, cost = 20 },
    { kind = "item", id = tm(25), cost = 30 }, { kind = "item", id = tm(14), cost = 30 },
    { kind = "item", id = tm(38), cost = 30 }, { kind = "item", id = tm(26), cost = 40 },
    { kind = "mon", dex = 123, cost = 45 }, { kind = "mon", dex = 127, cost = 45 },
    { kind = "item", id = tm(15), cost = 50 }, { kind = "mon", dex = 147, cost = 75 },
    { kind = "mon", dex = 137, cost = 100 }, { kind = "item", id = "MASTER_BALL", cost = 300 },
  }
  env.slots = M4.slots and M4.slots(noEngine, { save = save, badges = badges, port = Port, prizes = PRIZES,
    hasItem = hasItem, T = T, seed = seed, day = day,
    untilNext = function(t)
      local lt = env.journal and env.journal.localTime(t) or t
      return 86400 - lt % 86400
    end }) or nil
  -- the Casino over the slots: its tables' models and windows, the PMD sprites (src/casino.lua)
  if env.slots then
    env.pmdData = load("src/pmd_data.lua") or {}
    env.pmd = (load("src/pmd_art.lua") or function() end)(mod, env.pmdData)
    env.casinoKit, env.casinoLobby = load("src/apps/casino_kit.lua"), load("src/apps/casino_lobby.lua")
    env.casinoHost, env.casinoTour = load("src/apps/casino_host.lua"), load("src/apps/casino_tour.lua")
    env.slotsRotom = load("src/apps/slots_rotom.lua")
    env.casino = (load("src/casino.lua") or function() end)(noEngine, {
      save = save, slots = env.slots, pmd = env.pmdData, load = load, log = warn, titled = T and T.titled,
      port = Port, maxDex = Port.MAX_DEX,
    })
    env.casinoGames = { slots = W4.slots }
    for _, id in ipairs({ "roulette", "blackjack", "holdem", "race", "fight", "prizes" }) do
      env.casinoGames[id] = load("src/apps/casino_" .. id .. ".lua")
    end
    env.casinoWindow = env.casino and env.casinoKit and env.casinoLobby and load("src/apps/casino.lua") or nil
  end
  if env.bx then
    env.owned = (load("src/owned.lua") or function() end)({ bx = env.bx, now = env.now, isEgg = Gd.isEgg })
  end
  if M4.gts and env.auction and env.bx then
    env.gts = M4.gts(noEngine, {
      save = save, now = os.time, port = Port, hasItem = hasItem,
      seed = function(s) return env.auction.seedOf and env.auction.seedOf(s) or 1 end,
      pools = env.auction.pools, tierOf = env.auction.tierOf, minLevel = env.auction.minLevel,
      frlg = function() return false end, bx = env.bx, notify = notify,
    })
  end
  if env.casino and env.gts and env.mart and env.bx then
    env.cage = (load("src/cage.lua") or function() end)({
      casino = env.casino, gts = env.gts, mart = env.mart, bx = env.bx, gen = 4, notify = notify, now = os.time,
      spOf = function(mon) return mon and mon.species end,
      value = function(mon) return env.auction.valueOf(mon.species, Port.ivsOf(mon), Port.shiny(mon) == true) end,
      itemId = function(name) return Port.item(name) end,
    })
    env.casinoGames.cage = load("src/apps/casino_cage.lua")
  end
  if env.casino and env.bx then
    env.dojo = (load("src/dojo.lua") or function() end)({ casino = env.casino, gen = 4, bx = env.bx, refresh = Port.restat })
    env.casinoGames.dojo = env.dojo and load("src/apps/casino_dojo.lua") or nil
  end
  env.swarm = M4.swarm and Play and M4.swarm(noEngine, {
    now = os.time, session = session, seed = seed, routes = Play.routes, day = day, badges = badges,
    mapKey = Play.mapKey, idOf = Gd.speciesId,
    on = function() return option("desktop", true) ~= false and (not Settings or Settings.get("swarms", true) ~= false) end,
  }) or nil
  env.journal = M4.journal and M4.journal(noEngine, {
    save = save, now = os.time, session = session, badges = badges, port = Port,
    swarm = function() return env.swarm and env.swarm.species() or nil end,
    leader = function(cls) return cls == 1 end,
    map = function() return Play and Play.mapNow(session()) or nil end,
    legend = function(sp)
      local tier = env.auction and env.auction.tierOf(sp)
      return tier == "legendary" or tier == "mythical"
    end,
  }) or nil
  if M4.challenges and env.journal then
    env.challenges = M4.challenges(noEngine, {
      save = save, now = os.time, journal = env.journal, T = T, notify = notify, port = Port,
      seed = seed, badges = badges, frlg = function() return false end, canHatch = true,
      itemName = env.itemName, typeName = env.typeName,
      swarmOn = function() return env.swarm ~= nil and env.swarm.on() end,
    })
  end
  if M4.errands and env.bx then
    env.errands = M4.errands(noEngine, { save = save, now = os.time, bx = env.bx, T = T, notify = notify, port = Port,
                                         gen = 4, seed = seed, badges = badges })
  end
  if M4.news then
    env.news = M4.news(noEngine, {
      save = save, now = os.time, T = T, notify = notify,
      journal = env.journal, swarm = env.swarm, auction = env.auction, gts = env.gts, errands = env.errands,
      challenges = env.challenges, place = Play and Play.place or function(m) return tostring(m) end,
      itemName = env.itemName, moveName = function(id) return id and Gd.moveName(id) or nil end,
      monName = function(sp) return Gd.speciesName(sp) end,
    })
  end
  -- (a round of the Casino's open while the game saves: src/casino.lua settleAll)
  mod.events:on("save.writing", function(ev)
    local Cs = env.casino
    if not (Cs and Cs.settleAll) then return end
    local ok, err = pcall(Cs.settleAll, session(), ev and ev.save)
    if not ok then warn("the casino at a save: %s", tostring(err)) end
  end)

  -- ------- people: the Mart's clerk (the Marts' own, down, up, side), the News's anchor
  local CLERK = 193
  local clerk, clerkFor
  env.clerk = function()
    local cart = Gd.cart()
    if clerkFor == cart then return clerk or nil end
    clerk, clerkFor = false, cart
    local Actors = engine("src.core.game4.Actors")
    local people = cart and Actors and Gd.call(Actors.new, cart)
    local poses = {}
    for i, dir in ipairs({ "down", "up", "left" }) do
      poses[i] = people and Gd.call(people.image, people, CLERK, dir, 0) or nil
    end
    if poses[1] and poses[1].image and love.graphics.newCanvas then
      -- (each pose is a picture of its own: put side by side, the sheet the window reads)
      local w, h = poses[1].width, poses[1].height
      local ok = pcall(function()
        local LG = love.graphics
        local sheet = LG.newCanvas(w * 3, h, { dpiscale = 1 })
        sheet:setFilter("nearest", "nearest")
        LG.push("all")
        LG.reset()
        LG.setCanvas(sheet)
        for i = 1, 3 do if poses[i] and poses[i].image then LG.draw(poses[i].image, (i - 1) * w, 0) end end
        LG.setCanvas()
        LG.pop()
        clerk = { image = LG.newImage(sheet:newImageData()), quads = {}, width = w, height = h, frameCount = 3 }
        clerk.image:setFilter("nearest", "nearest")
        sheet:release()
        for i = 0, 2 do clerk.quads[i] = LG.newQuad(i * w, 0, w, h, w * 3, h) end
      end)
      if not ok then clerk = false end
      Kit.rescissor()
    end
    return clerk or nil
  end
  local ANCHOR = { talk = "assets/newscaster.png", cheer = "assets/newscaster-cheer.png",
                   shock = "assets/newscaster-shock.png" }
  local anchorArt = {}
  env.anchor = function(mood)
    local key = mood or "talk"
    if not ANCHOR[key] then return nil end
    if anchorArt[key] == nil then
      anchorArt[key] = false
      local LG = love and love.graphics
      local ok, img = pcall(mod.assets.image, mod.assets, ANCHOR[key])
      if ok and img and LG and LG.newQuad then
        pcall(img.setFilter, img, "nearest", "nearest")
        local iw, ih = img:getDimensions()
        local n, quads = max(1, floor(iw / ih)), {}
        for i = 0, n - 1 do quads[i] = LG.newQuad(i * ih, 0, ih, ih, iw, ih) end
        anchorArt[key] = { image = img, quads = quads, n = n, size = ih, foot = 0 }
      end
    end
    return anchorArt[key] or nil
  end
  env.summaryCtl = W4.summary_ctl or nil
  env.typeArt = W4.type_art and W4.type_art(Kit) or nil
  return Play
end
