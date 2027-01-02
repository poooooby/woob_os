-- WoobOS on the Game Boy games: Red / Blue / Yellow (Gen 1) and Gold / Silver / Crystal (Gen 2). The same
-- kit, desktop, WoobPad, notifications and app windows as Gen 3 (main.lua), over these games' own models
-- (src/gb/*.lua: their save tables, data, sounds and pictures) and host (src/gb/host.lua: their screen stack
-- and PC takeover), handed to the shell (src/shell.lua) as deps.host.
--
--   gb(mod, loadSibling, optionsRow)   called from main.lua when mod.generation is 1 or 2 (optionsRow: the WOOBOS
--                                      row's api, src/options_row.lua)

return function(mod, loadSibling, optionsRow, fontData)
  local gen = mod.generation == 1 and 1 or 2
  local makeKit, makeApps = loadSibling(mod, "src/ui_kit.lua"), loadSibling(mod, "src/apps.lua")
  local makeDesktop, makeShell = loadSibling(mod, "src/desktop.lua"), loadSibling(mod, "src/shell.lua")
  local makeHost = loadSibling(mod, "src/gb/host.lua")
  local makeI18n, makeSettings = loadSibling(mod, "src/i18n.lua"), loadSibling(mod, "src/settings.lua")
  local makeWall, settingsWindow = loadSibling(mod, "src/wallpaper.lua"), loadSibling(mod, "src/apps/settings.lua")
  local Arrange = loadSibling(mod, "src/arrange.lua")
  local makeNotify = loadSibling(mod, "src/notify.lua")
  local makeNotes, makeFrost = loadSibling(mod, "src/notes.lua"), loadSibling(mod, "src/frost.lua")
  local Icons = loadSibling(mod, "src/icons.lua")
  local storeWindow = loadSibling(mod, "src/apps/appstore.lua")
  local makeTownMap = loadSibling(mod, "src/townmap.lua")
  local makeData, makeArt = loadSibling(mod, "src/gb/data.lua"), loadSibling(mod, "src/gb/art.lua")
  local makeBx, makeInv = loadSibling(mod, "src/gb/boxes.lua"), loadSibling(mod, "src/gb/items.lua")
  local makeMb, makeHall = loadSibling(mod, "src/gb/mail.lua"), loadSibling(mod, "src/gb/hall.lua")
  local boxesWindow, boxesView = loadSibling(mod, "src/apps/boxes.lua"), loadSibling(mod, "src/apps/boxes_view.lua")
  local boxesSummary = loadSibling(mod, "src/apps/boxes_summary.lua")
  local itemsWindow, mailWindow = loadSibling(mod, "src/apps/items.lua"), loadSibling(mod, "src/apps/mail.lua")
  local hallWindow, oakWindow = loadSibling(mod, "src/apps/hall.lua"), loadSibling(mod, "src/apps/oak.lua")
  -- the play-tied apps: Gen 3's models over the Game Boy games' port (src/gb/port.lua) and play (src/gb/play.lua)
  local makePort, makePlay = loadSibling(mod, "src/gb/port.lua"), loadSibling(mod, "src/gb/play.lua")
  local makeMart, martWindow = loadSibling(mod, "src/gb/mart.lua"), loadSibling(mod, "src/apps/mart.lua")
  local makeGen3Icons = loadSibling(mod, "src/gb/gen3_icons.lua")
  local makeBank, bankWindow = loadSibling(mod, "src/bank.lua"), loadSibling(mod, "src/apps/bank.lua")
  local makeAuction, auctionWindow = loadSibling(mod, "src/auction.lua"), loadSibling(mod, "src/apps/auction.lua")
  local makeSlots, slotsWindow = loadSibling(mod, "src/slots.lua"), loadSibling(mod, "src/apps/slots.lua")
  local makeGts, gtsWindow = loadSibling(mod, "src/gts.lua"), loadSibling(mod, "src/apps/gts.lua")
  local makeJournal, makeSwarm = loadSibling(mod, "src/journal.lua"), loadSibling(mod, "src/swarm.lua")
  local makeChallenges, challengesWindow = loadSibling(mod, "src/challenges.lua"), loadSibling(mod, "src/apps/challenges.lua")
  local makeErrands, errandsWindow = loadSibling(mod, "src/errands.lua"), loadSibling(mod, "src/apps/errands.lua")
  local makeNews, newsWindow = loadSibling(mod, "src/news.lua"), loadSibling(mod, "src/apps/news.lua")
  local makeDex, dexWindow = loadSibling(mod, "src/gb/dex.lua"), loadSibling(mod, "src/apps/pokedex.lua")
  local makeSpawnArea = loadSibling(mod, "src/spawn_area.lua")
  local dexView = loadSibling(mod, "src/apps/pokedex_view.lua")
  -- the 3D map: the Game Boy maps built to scale (src/gb/map3d.lua), drawn by Gen 3's renderer and window
  local makeGbMap, makeWorld = loadSibling(mod, "src/gb/map3d.lua"), loadSibling(mod, "src/map3d/world.lua")
  local makeMapRender, mapScene = loadSibling(mod, "src/map3d/render.lua"), loadSibling(mod, "src/map3d/scene.lua")
  -- Gold / Silver / Crystal's Pokégear: the Phone (its phone book, the game's calls) and the Radio
  local makePhone, phoneWindow = loadSibling(mod, "src/gb/phone.lua"), loadSibling(mod, "src/apps/phone.lua")
  local makeRadio, radioWindow = loadSibling(mod, "src/gb/radio.lua"), loadSibling(mod, "src/apps/radio.lua")
  -- the real shops: every shop counter opens the Mart full screen
  local makeGbShop, makeShop = loadSibling(mod, "src/gb/realshop.lua"), loadSibling(mod, "src/shop.lua")
  local ShopThemes = loadSibling(mod, "src/shop_themes.lua")
  local makeTowns = loadSibling(mod, "src/map3d/towns.lua")
  local makeMarks = loadSibling(mod, "src/marks.lua")
  -- (the map's objectives: each place's gyms, key items, people, shops and story, read from the cart)
  local makeObjectives, objectivesView = loadSibling(mod, "src/gb/objectives.lua"), loadSibling(mod, "src/map3d/objectives_view.lua")
  -- Gold / Silver / Crystal's GPS: the walk graph over every map, the waypoint's route, the field's arrow
  local makeGpsGraph, makeGpsRoute = loadSibling(mod, "src/gps/graph.lua"), loadSibling(mod, "src/gps/route.lua")
  local makeGpsArrow, makeGpsReader = loadSibling(mod, "src/gps/arrow.lua"), loadSibling(mod, "src/gps/read2.lua")
  -- the Pokémon Center: the healing machine's monitor over the field and what it asks of the game
  local makePokecenter, makeHealmon = loadSibling(mod, "src/gb/pokecenter.lua"), loadSibling(mod, "src/healmon.lua")
  local makeSizeArt = loadSibling(mod, "src/size_art.lua")
  local stallView = loadSibling(mod, "src/apps/stall_view.lua")
  local summaryCtl = loadSibling(mod, "src/apps/summary_ctl.lua")
  local typeArt = loadSibling(mod, "src/apps/type_art.lua")
  -- (the modern screens over the game's own: OPTIONS, and the scene host's moments -- kept in one table)
  local SC = { notice = loadSibling(mod, "src/notice.lua"), noticeWindow = loadSibling(mod, "src/apps/notice.lua"),
               optScreen = loadSibling(mod, "src/options_screen.lua"), optWindow = loadSibling(mod, "src/apps/options.lua"),
               modsScreen = loadSibling(mod, "src/mods_screen.lua"),
               battleSounds = loadSibling(mod, "src/battle_sounds.lua"),
               controlsScreen = loadSibling(mod, "src/controls_screen.lua"),
               touchKeep = loadSibling(mod, "src/touchkeep.lua"), hintKeys = loadSibling(mod, "src/hint_keys.lua"), haptics = loadSibling(mod, "src/haptics.lua"),
               sfx = loadSibling(mod, "src/sfx.lua"),
               gbOptions = loadSibling(mod, "src/gb/options.lua"), keyboard = loadSibling(mod, "src/keyboard.lua"),
               trainerCard = loadSibling(mod, "src/gb/trainercard.lua"),
               trainerCardWindow = loadSibling(mod, "src/apps/trainercard.lua"),
               fx = loadSibling(mod, "src/apps/scene_fx.lua"), scenes = loadSibling(mod, "src/gb/scenes.lua"),
               evolutionWindow = loadSibling(mod, "src/apps/evolution.lua"),
               caughtWindow = loadSibling(mod, "src/apps/caught.lua"),
               party = loadSibling(mod, "src/gb/party.lua"), menus = loadSibling(mod, "src/gb/menus.lua"),
               menusWindow = loadSibling(mod, "src/apps/menus.lua"), partyCtl = loadSibling(mod, "src/apps/party.lua"),
               partyView = loadSibling(mod, "src/apps/party_view.lua"), bag = loadSibling(mod, "src/gb/bag.lua"),
               bagCtl = loadSibling(mod, "src/apps/bag.lua"), bagView = loadSibling(mod, "src/apps/bag_view.lua"),
               -- (a battle's boxes, words and menus: the GBA games' view over a model of its own)
               battleUi = loadSibling(mod, "src/gb/battleui.lua"), battleUiView = loadSibling(mod, "src/apps/battleui_view.lua"),
               lastBall = loadSibling(mod, "src/lastball.lua"), lastPort = loadSibling(mod, "src/gb/lastball.lua"),
               lastView = loadSibling(mod, "src/apps/lastball_view.lua"),
               battleUiShaders = loadSibling(mod, "src/battleui_shaders.lua"), battleView = loadSibling(mod, "src/apps/battlepad_view.lua"),
               battleWords = loadSibling(mod, "src/battle_words.lua"), classMark = loadSibling(mod, "src/class_mark.lua"), battleShaders = loadSibling(mod, "src/battle_shaders.lua"),
               dialogueView = loadSibling(mod, "src/apps/dialogue_view.lua"), dialogueShaders = loadSibling(mod, "src/dialogue_shaders.lua"), grounds = loadSibling(mod, "src/ground_shaders.lua"), look = loadSibling(mod, "src/look.lua"),
               -- (the title's menu)
               titleMenu = loadSibling(mod, "src/titlemenu.lua"), titleLogo = loadSibling(mod, "src/titlelogo.lua"), titleView = loadSibling(mod, "src/apps/titlemenu_view.lua"),
               titleShaders = loadSibling(mod, "src/title_shaders.lua"), titlePort = loadSibling(mod, "src/gb/title.lua"),
               newGame = loadSibling(mod, "src/newgame.lua"), newGameView = loadSibling(mod, "src/apps/newgame_view.lua"), newGamePort = loadSibling(mod, "src/gb/newgame.lua"),
               startView = loadSibling(mod, "src/apps/startpad_view.lua") }
  if not (makeKit and makeApps and makeDesktop and makeShell and makeHost) then return end

  local function warn(fmt, ...) mod.log:warn(fmt, ...) end
  local T = makeI18n and makeI18n({
    read = function(path) return mod:read(path) end,
    list = function(dir) return mod:list(dir) end,
    log = warn,
  })
  local Settings = T and makeSettings and makeSettings({ cache = mod.cache, loadData = T.loadData, log = warn })
  if T and Settings then T.set(Settings.get("language", "en")) end

  local function option(key, default)
    local ok, v = pcall(mod.options.get, mod.options, key)
    if ok and v ~= nil then return v end
    return default
  end
  SC.tree = loadSibling(mod, "src/options_tree.lua")(option)
  local version = "0.1.0"
  pcall(function()
    local m = mod.manifest
    if type(m) == "table" and m.version then version = tostring(m.version) end
  end)

  local Sh
  -- (the Pokédex in the START menu's place: the mod's option, then Settings > Gameplay)
  local function dexOn()
    return SC.tree.menu("pokedex")
      and (not Settings or Settings.get("pokedexApp", true) ~= false)
  end
  local env
  -- (the menus' own sounds, as loud as the game's SFX VOL)
  SC.ui = SC.sfx and SC.sfx({ now = function() return love and love.timer and love.timer.getTime() or 0 end,
    on = function() return option("uiSounds", true) ~= false end,
    read = function(path) return mod:read(path) end,
    volume = function()
      local g = env and env.host and env.host.game() or nil
      local o = g and type(g.save) == "table" and g.save.options
      return (type(o) == "table" and tonumber(o.sfxVol) or 7) / 7
    end }) or nil
  local Host = makeHost(mod, { gen = gen, ui = SC.ui, require = require, log = mod.log, dexOn = dexOn,
                               gearOn = function() return SC.tree.on("pokegear", true) end,
                               padOn = function() return not env or env.padOption() end,
                               enabled = function() return option("desktop", true) ~= false end })
  local engine = Host.engine
  if T then T.strings = function() return engine("src.core.Strings") end end
  -- (the typeface: Inter, or the one Settings > Display chose while it has the language's letters; src/typefaces.lua)
  local Tf = loadSibling(mod, "src/typefaces.lua")
  Tf = type(Tf) == "function" and Tf({
    path = function(rel) return mod.assets:path(rel) end,
    fontData = fontData and function(path) return fontData(mod, path) end or nil,
    setting = function(key, default) if Settings then return Settings.get(key, default) end return default end,
    save = function(key, v) if Settings then Settings.set(key, v) end end,
    code = function() return T and T.code() or "en" end,
    raw = function(code) return T and T.raw(code) end,
    log = warn,
  }) or nil
  local Kit = makeKit({
    fontData = fontData and function(path) return fontData(mod, path) end or nil,
    -- (the face: Inter's Regular and SemiBold, else the chosen one's (assets/fonts, SIL Open Font License, credited in
    -- the README); its ascent and height, to sit and step as Inter's text does)
    fontFile = function(bold)
      if Tf then return Tf.fontFile(bold) end
      return mod.assets:path(bold and "assets/fonts/inter/Inter-SemiBold.ttf" or "assets/fonts/inter/Inter-Regular.ttf")
    end,
    metrics = function() if Tf then return Tf.metrics() end end,
    -- (the atlas, assets/ui_atlas.png with its map src/ui_atlas.lua, loaded the first time one of its pictures is
    -- drawn: mipmapped and smoothed, as they're drawn large and small)
    atlas = function()
      local map = loadSibling(mod, "src/ui_atlas.lua")
      if type(map) ~= "table" then return nil end
      local img = love.graphics.newImage(mod.assets:path(map.file), { mipmaps = true })
      img:setFilter("linear", "linear")
      if img.setMipmapFilter then img:setMipmapFilter("linear") end
      return img, map
    end,
    safeArea = function()
      local SafeArea = engine("src.core.SafeArea")
      if SafeArea and SafeArea.windowRect then return SafeArea.windowRect() end
    end,
    -- (what the face can't draw: Inter's, then the engine's Plain Pixel; main.lua has the why)
    fallback = function(font, px, exact, bold) if Tf then Tf.fallback(font, px, exact, bold) end end,
  })
  -- (a screen moving over another is frosted glass over it: the kit's own frost, apart from the desktops')
  if Kit.setMoveFrost and makeFrost then Kit.setMoveFrost(makeFrost({ log = function(...) mod.log:warn(...) end })) end
  local gameId = Host.gameId
  local session = Host.session
  -- the game's facts and its Pokémon's pictures (src/gb/data.lua, src/gb/art.lua)
  local Gd = makeData and makeData(Host) or nil
  -- (the game's capitals as names, the one way every model does it: the words' T.titled)
  if Gd and Gd.setTitler and T then Gd.setTitler(T.titled) end
  -- (WoobleSpritePack, g9-battle-sprites-gen3, while it's active: its party icons)
  local function spritePack()
    local m = mod.find("g9-battle-sprites-gen3")
    local ex = m and m.exports
    local okA, on = pcall(ex and ex.isActive or error)
    return okA and on == true and ex or nil
  end
  local Art = Gd and makeArt and makeArt(Host, Gd, Kit, { pack = spritePack }) or nil

  local Wall = makeWall and makeWall({
    K = Kit, gameId = gameId,
    list = function(dir) return mod:list(dir) end,
    image = function(path) return mod.assets:image(path) end,
    log = warn,
  })
  local function wallpaper() return Settings and Settings.get("wallpaper", "classic") or "classic" end
  local function wallpaperFit() return Settings and Settings.get("wallpaperFit", "fill") or "fill" end
  env = {
    K = Kit, session = session, now = function() return love and love.timer and love.timer.getTime() or 0 end,
    -- (a sound that means something is felt too: src/haptics.lua; haptic(kind) is the rest)
    se = function(name, alt)
      Host.se(name, alt)
      if SC.hp then SC.hp.sound(name) end
    end,
    haptic = function(kind) if SC.hp then SC.hp.play(kind) end end,
    gen = gen, host = Host,
    prewarm = function() end,
    T = T, wall = Wall, gameId = gameId, wallpaper = wallpaper,
    language = function() return T and T.code() or "en" end,
    setLanguage = function(code)
      if T and T.set(code) and Settings then Settings.set("language", code) end
      if env.dex and env.dex.reset then env.dex.reset() end
      if Tf and Tf.refresh() then Kit.resetFaces() end
    end,
    typefaces = function() return Tf and Tf.choices() or nil end,
    typefaceNames = Tf and Tf.names or nil,
    -- (Settings > Display > Light Strip: the PC's strips' colours)
    lightColors = loadSibling(mod, "src/light_colors.lua"),
    setWallpaper = function(id) if Settings then Settings.set("wallpaper", id) end end,
    wallpaperFit = wallpaperFit,
    setWallpaperFit = function(fit) if Settings then Settings.set("wallpaperFit", fit) end end,
    setting = function(key, default)
      if not Settings then return default end
      return Settings.get(key, default)
    end,
    setSetting = function(key, v)
      if Settings then Settings.set(key, v) end
      if key == "textSize" then Kit.setTextScale((tonumber(v) or 100) / 100) end
      if key == "theme" then
        Kit.setTheme(v)
        -- (a Retro theme brings its pixel face, once; leaving it gives Inter back)
        if Tf and Tf.themeChanged(Kit.style()) then Kit.resetFaces() end
      end
      if key == "typeface" and Tf and Tf.refresh() then Kit.resetFaces() end
    end,
    -- (the Settings app's rows that are the mod's own options: read as the game reads them, set as OPTIONS and
    -- MODS set them -- the engine's ManagerState, kept in the engine's options.lua, mod.options_changed sent ; on: the game, where none has been drawn yet)
    option = function(key, default) return option(key, default) end,
    setOption = function(key, v, on)
      local MS, game = engine("src.mods.ManagerState"), on or Sh and Sh.game and Sh.game()
      if not (MS and MS.new and game) then return false end
      local ok, err = pcall(function() MS.new(game):setOption(mod.id or "woob_os", key, v) end)
      if not ok then mod.log:warn("the option %s couldn't be set: %s", tostring(key), tostring(err)) end
      if ok and key == "buttonHints" then SC.hintMode = v end
      return ok
    end,
  }
  if SC.haptics then
    SC.hp = SC.haptics(engine, { gen = gen, now = env.now, on = function() return option("haptics", true) ~= false end,
      device = function()
        if env.hintKeys then return (env.hintKeys.now()) end
        return "keys"
      end,
      game = function() return Host.game() end })
    env.haptics = SC.hp
    env.sfx = SC.ui
  end
  if Gd then
    env.gd = Gd
    env.money = Gd.money
    -- (an item or a type the shared models name by Gen 3's number: the port's translation)
    env.itemName = function(id) return Gd.itemName(type(id) == "number" and env.port and env.port.item(id) or id) end
    local TYPE_KEY = { [0] = "NORMAL", "FIGHTING", "FLYING", "POISON", "GROUND", "ROCK", "BUG", "GHOST", "STEEL",
                       "CURSE_TYPE", "FIRE", "WATER", "GRASS", "ELECTRIC", "PSYCHIC_TYPE", "ICE", "DRAGON", "DARK" }
    env.typeName = function(t)
      if type(t) == "number" then
        local key = "type." .. t
        if T and T.has and T.has(key) then return T(key) end
        return Gd.typeName(TYPE_KEY[t] or "NORMAL")
      end
      return Gd.typeName(t)
    end
    Gd.typeWord = function(id)
      local key = "type." .. tostring(id)
      return T and T.has and T.has(key) and T(key) or nil
    end
    Gd.wordsCode = function() return T and T.code and T.code() or nil end
    Gd.eggName = function() return T and T("sum.egg") or "Egg" end
    -- a TM's move where the game has no words for it (Red / Blue / Yellow): "Fighting · Power 75 · Acc. 100% · PP 15"
    Gd.moveLine = function(_, m)
      if type(m) ~= "table" or not T then return nil end
      local power = tonumber(m.power) or 0
      return string.format("%s · %s %s · %s %d%% · %s %d", env.typeName(m.type), T("dex.col.power"),
        power > 1 and tostring(power) or "—", T("dex.col.acc"), tonumber(m.accuracy) or 0, T("dex.col.pp"),
        tonumber(m.pp) or 0)
    end
    -- a species' icon (frame 0 / 1, tinted r, g, b, a), a Pokémon's own, a species' front picture
    env.monIcon = function(sp, x, y, size, frame, r, g, b, a) if Art then Art.drawIcon(sp, x, y, size, frame, r, g, b, a) end end
    env.monIconOf = function(mon, x, y, size, frame, a)
      if Art and type(mon) == "table" then return Art.drawIcon(mon.species, x, y, size, frame, 1, 1, 1, a, mon) end
    end
    env.monPic = function(sp, x, y, size, a, mon) return Art ~= nil and Art.drawPic(sp, x, y, size, a, mon) end
  end
  -- an item's picture: the Game Boy games have none, so Gen 3's when a Gen 3 game is imported too
  -- (src/gb/gen3_icons.lua), else a tile in its pocket's colour with one of the desktop's pictures on it
  -- (a TM in its move's type's colour)
  local Gi = Gd and makeGen3Icons and makeGen3Icons(engine, Gd) or nil
  env.gen3Icons = Gi
  local POCKET_TILE = { ITEM = { { 88, 140, 220 }, "bag" }, BALL = { { 226, 70, 72 }, "pokeball" },
                        KEY_ITEM = { { 232, 168, 32 }, "medal" }, TM_HM = { { 140, 120, 200 }, "cube" },
                        MAIL = { { 64, 178, 236 }, "send" } }
  -- (a TM's tile in its move's type's colour: the kit's)
  local TYPE_TILE = Kit and Kit.TYPE or {}
  -- (each Ball its own colour: the Slots' reels show four)
  local BALL_TILE = { POKE_BALL = { 226, 70, 72 }, GREAT_BALL = { 64, 120, 220 }, ULTRA_BALL = { 214, 168, 32 },
                      MASTER_BALL = { 150, 70, 200 }, RARE_CANDY = { 120, 140, 240 } }
  local tileOf = {}
  local Desktop
  env.itemIcon = function(id, x, y, size, a)
    if not Gd then return end
    local t = tileOf[id]
    if not t then
      local key = id
      if type(id) == "number" and env.port then id = env.port.item(id) end
      local it = Gd.item(id)
      local pocket = it and it.pocket or (Gd.gen == 1 and ((it and it.keyItem) and "KEY_ITEM" or
        (tostring(id):match("^[TH]M_") and "TM_HM") or (tostring(id):match("BALL$") and "BALL") or "ITEM")) or "ITEM"
      if tostring(id):find("MAIL", 1, true) then pocket = "MAIL" end
      local base = POCKET_TILE[pocket] or POCKET_TILE.ITEM
      local colour = base[1]
      if pocket == "TM_HM" then
        local move = it and (it.teaches or (it.machine and it.machine.move))
        local d = Gd.data()
        local mv = move and d and d.moves and d.moves[move]
        colour = mv and TYPE_TILE[Gd.typeId(mv.type)] or colour
      end
      colour = BALL_TILE[id] or colour
      t = { colour = colour, glyph = base[2], gb = id }
      tileOf[key] = t
    end
    local G = Kit.graphics()
    -- (`a` is the whole alpha, the kit's fade already in it, as the Gen 3 icons take it; none: the fade)
    if Gi and t.gen3 ~= false then
      local drawn = Gi.draw(G, t.gb, Kit.X(x), Kit.Y(y), size * Kit.sc / 24, a or Kit.getFade())
      if drawn then return true end
      t.gen3 = false
    end
    local b = Kit.R(x + size * 0.06, y + size * 0.06, size * 0.88, size * 0.88)
    -- (`a` is the whole alpha, the kit's fade already in it, as the Gen 3 icons take it; none: the fade)
    local al = a or Kit.getFade()
    local c = t.colour
    G.setColor(c[1] / 255, c[2] / 255, c[3] / 255, (c[4] or 1) * al)
    Kit.box("fill", b, size * 0.24)
    if Desktop and Desktop.glyph then
      pcall(Desktop.glyph, G, t.glyph, Kit.X(x + size / 2), Kit.Y(y + size / 2), size * Kit.sc * 0.62, al, t.colour)
    end
    -- (drawn: the Bag and the party's cards paint nothing of their own over it, as with Gen 3's)
    return true
  end
  env.inv = Gd and makeInv and makeInv(Host, Gd) or nil
  env.bx = Gd and makeBx and makeBx(Host, Gd, Art, { save = mod.save, find = mod.find }) or nil
  env.mb = Gd and Host.gen == 2 and makeMb and makeMb(Host, Gd) or nil
  if Gd and makeHall then env.hall, env.oak = makeHall(Host, Gd) end

  -- ------- the play-tied apps
  local Nt
  local NOTIFY_APP = { gts = "gts", bank = "bank", challenge = "challenges", errand = "errands", swarm = "news",
                       gps = "map", cageSoon = "slots", cageGone = "slots" }
  local Desktop0, Watch0 = nil, nil
  local function looking(id)
    local w = Desktop0 and Desktop0.isOpen() and Desktop0.state()
    if w and w.winApp and w.winApp.id == id then return true end
    local ws = Watch0 and Watch0.isOpen() and Watch0.state()
    -- (`ws` is false, not nil, while the pad is put away: every notification here raised an error -- AUDIT_TODO M52)
    if ws and ws.winApp and ws.winApp.id == id then return true end
    return Sh ~= nil and Sh.showing ~= nil and Sh.showing(id) or false
  end
  local function notify(kind, data, quiet)
    if not Nt then return end
    local app = NOTIFY_APP[kind] or "auction"
    Nt.push(kind, data, quiet or looking(app))
  end
  -- (where the Pokémon handed out are from)
  local makeOrigin = loadSibling(mod, "src/gb/origin.lua")
  local Origin = Gd and makeOrigin and makeOrigin(Host, Gd) or nil
  local Port = Gd and makePort and makePort(Host, Gd, { origin = Origin, bank = function() return env.bank end,
                                                         bx = function() return env.bx end }) or nil
  local Play = Gd and makePlay and makePlay(Host, Gd, { placeWord = T and T.place }) or nil
  env.port = Port
  env.log = warn
  -- (the map's markers: the save's own)
  if makeMarks then env.marks = makeMarks({ save = mod.save }) end
  -- (the Map app: its region built in the background once the player's been in the field a while)
  if makeGbMap and makeWorld and makeMapRender and mapScene and Gd then
    local Wd = makeWorld(function() return nil end, {})
    local Towns = makeTowns and makeTowns() or nil
    local Model = makeGbMap(Host, Gd, { world = Wd, log = warn, place = Play and Play.place or nil })
    if makeObjectives and objectivesView and T then
      local okK, shopKind = pcall(loadSibling(mod, "src/map3d/shop_kind.lua") or error)
      local Ob = makeObjectives(Host, Gd, { T = T, log = warn, shopKind = okK and shopKind or nil })
      env.objectives = {
        at = Ob.at, reset = Ob.reset, index = Ob.index, view = objectivesView(Kit, T),
        mode = function()
          local m = option("mapObjectives", "on")
          return (m == "spoilers" or m == "off") and m or "on"
        end,
      }
    end
    env.map3d = {
      model = Model, towns = Towns,
      render = makeMapRender({ log = warn, towns = Towns }),
      clock = function()
        local t = os.date("*t")
        return t.hour, t.min
      end,
      -- (Gold / Silver / Crystal: Fly from the app, as the party menu's; Red / Blue / Yellow: none)
      flyCheck = function(ctx, s) return Model.flyCheck(s or (ctx and ctx.session) or session()) end,
      fly = function(ctx, region, place)
        local s = ctx.session or session()
        local mon, why = Model.flyCheck(s)
        if not mon then return false, why end
        if not (place and place.spawn) then return false, "none" end
        if Model.canFlyTo and not Model.canFlyTo(place) then return false, "none" end
        ctx.done()
        return Model.flyTo(place, mon), "none"
      end,
      invert = function()
        return option("mapInvertX", false) == true, option("mapInvertY", false) == true
      end,
    }
  end
  -- the GPS (Gold / Silver / Crystal): the walk graph built once in the background (kept on disk), the
  -- waypoint's route, the field's arrow (Settings: fieldGps, off unless turned on)
  local Gps
  if gen == 2 and env.map3d and makeGpsGraph and makeGpsRoute and makeGpsReader then
    local Version = engine("src.core.Version")
    local function gameData()
      local g = Host.game()
      return g and g.data or nil
    end
    local function world()
      local g = Host.game()
      local w = g and g.world
      return type(w) == "table" and w or nil
    end
    local graph = makeGpsGraph(engine, {
      reader = makeGpsReader,
      maps = function() local d = gameData(); return d and d.gen2Maps or nil end,
      tilesets = function() local d = gameData(); return d and d.gen2Tilesets or nil end,
      -- (the blocks Cut, Whirlpool and the scripts changed: their first values, as the World kept them)
      edits = function(id)
        local w = world()
        return w and type(w.blockEdits) == "table" and w.blockEdits[id] or nil
      end,
      cache = mod.cache, gameId = gameId, version = version, engine = Version and Version.engine, log = warn })
    local JOHTO = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
    local eventIds
    local function eventFlag(name)
      local d = gameData()
      if eventIds == nil then
        local FI = engine("src.core.gen2.FlagIds")
        local ok, ids = pcall(FI and FI.events or error, d and d.gen2Constants)
        eventIds = ok and type(ids) == "table" and ids or false
      end
      return eventIds and eventIds[name] or nil
    end
    local function hasItem(s, id)
      local inv = s and s.inventory
      return type(inv) == "table" and (tonumber(inv[id]) or 0) > 0
    end
    local route = makeGpsRoute(engine, {
      graph = graph, save = mod.save, session = session, log = warn,
      -- (where the player stands: the World's own map and square, and whether they're surfing)
      where = function()
        local w = world()
        local g = Host.game()
        if not (w and w.map and w.player) then return nil end
        local FM = engine("src.world.gen2.FieldMoves")
        local okS, surfing = pcall(FM and FM.isSurfing or error, w.playerState)
        return w.map.id, tonumber(w.player.cellX) or 0, tonumber(w.player.cellY) or 0, okS and surfing == true,
          g and g.save
      end,
      -- (a town's maps: those of its landmark, as the 3D map's places are made)
      inSection = function(mapId, sec)
        local d = gameData()
        local def = d and d.gen2Maps and d.gen2Maps[mapId]
        return def ~= nil and ("lm" .. tostring(def.landmark or mapId)) == sec
      end,
      -- (what the player can use or pass: an HM's badge and a Pokemon that knows it; a gate's flag, item, Badges)
      can = function(s, key, h)
        local FM = engine("src.world.gen2.FieldMoves")
        if not (FM and s) then return false end
        local w = world()
        local ev = w and w.events
        if key == "FLAG" then
          if not (ev and h and h.flag) then return false end
          return ev:objectVisible(h.flag) == false
        elseif key == "ITEM" then
          if not (h and hasItem(s, h.item)) then return false end
          if h.event then
            local id = eventFlag(h.event)
            return ev ~= nil and id ~= nil and ev:get(id) == true
          end
          return true
        elseif key == "BADGES" then
          local n = 0
          for _, b in ipairs(JOHTO) do
            local ok, yes = pcall(FM.hasBadge, s, b)
            if ok and yes then n = n + 1 end
          end
          return n >= ((h and h.count) or 8)
        end
        local badge = FM.BADGE and FM.BADGE[key]
        if badge then
          local okB, yes = pcall(FM.hasBadge, s, badge)
          if not (okB and yes) then return false end
        end
        local okU, mon = pcall(FM.partyMoveUser, s.party, key)
        return okU and mon ~= nil and mon ~= false
      end,
      notify = function(kind, data) if Nt then Nt.push(kind, data) end end,
    })
    -- (the arrow: the field's camera and where the World's picture went on the window this frame)
    local arrow = makeGpsArrow and makeGpsArrow({
      K = Kit, route = route,
      on = function() return Settings ~= nil and Settings.get("fieldGps", false) == true end,
      player = function(vp)
        local w = world()
        if not (w and w.map and w.player and w.camera and type(vp) == "table") then return nil end
        local Tilt, Pipes = engine("src.render.Tilt"), engine("src.render.Pipelines")
        local okT, tilted = pcall(Tilt and Tilt.active or error)
        if okT and tilted then return nil end
        local okP, pipe = pcall(Pipes and Pipes.worldPipeline or error)
        if okP and pipe then return nil end
        local Pf = engine("src.render.Playfield")
        if not Pf then return nil end
        local okR, x, y, pw, ph = pcall(Pf.rect, tonumber(vp.width) or 0, tonumber(vp.height) or 0)
        if not okR then return nil end
        local G2 = engine("src.core.Game2")
        local okF, bx, by = pcall(G2 and G2.faithfulBox or error, pw, ph)
        if okF and bx then x, y = x + bx, y + by end
        local okZ, sc = pcall(w.zoomScale, w)
        if not (okZ and tonumber(sc)) then return nil end
        local p = w.player
        return tonumber(p.px), tonumber(p.py), w.map.id, tonumber(w.camera.x), tonumber(w.camera.y), x, y, sc, sc
      end,
    }) or nil
    Gps = { graph = graph, route = route, arrow = arrow, at = nil }
    env.gps = {
      ready = graph.ready,
      work = function(budget)
        graph.prepare()
        graph.step(budget)
      end,
      set = route.set, clear = route.clear, dest = route.dest, line = route.line, spotAt = route.spotAt,
      needs = function() return route.needs end, hms = function() return route.HMS end,
    }
  end
  -- (the shared models' Gen 3 engine: nothing here, the port answers instead)
  local function noEngine() return nil end
  -- (this save's seed: the player's ID and name)
  local function seed(s)
    local p = s and s.player or {}
    local id, name = tonumber(p.id) or 1, tostring(p.name or "")
    local h = id
    for i = 1, #name do h = (h * 131 + name:byte(i)) % 2147483647 end
    return h + 1
  end
  local wallet = Gd and { get = Gd.money, set = Gd.setMoney, cap = Gd.MAX_MONEY } or nil
  local function badges(s) return env.mart and env.mart.badges(s) or (Gd and math.min(8, Gd.badges(s)) or 0) end
  if Port then
    env.mart = makeMart and makeMart(Host, Gd, { save = mod.save, pay = Port.pay }) or nil
    env.bank = makeBank and makeBank(noEngine, { save = mod.save, now = os.time, notify = notify, wallet = wallet,
      commas = T and T.commas }) or nil
    env.auction = makeAuction and makeAuction(noEngine, {
      save = mod.save, now = os.time, seed = seed, badges = badges, notify = notify, port = Port, origin = Origin,
      soon = function() return (tonumber(Settings and Settings.get("soonMinutes", 10)) or 10) * 60 end,
    }) or nil
    local function hasItem(id) return Gd.item(id) ~= nil end
    local PRIZES = Host.gen == 1 and {
      { kind = "item", id = "NUGGET", cost = 5 }, { kind = "item", id = "RARE_CANDY", cost = 8 },
      { kind = "mon", dex = 63, cost = 20 }, { kind = "mon", dex = 35, cost = 20 },
      { kind = "item", id = "TM_ICE_BEAM", cost = 30 }, { kind = "item", id = "TM_THUNDERBOLT", cost = 30 },
      { kind = "item", id = "TM_FIRE_BLAST", cost = 30 }, { kind = "item", id = "TM_EARTHQUAKE", cost = 40 },
      { kind = "mon", dex = 123, cost = 45 }, { kind = "mon", dex = 127, cost = 45 },
      { kind = "item", id = "TM_HYPER_BEAM", cost = 50 }, { kind = "mon", dex = 147, cost = 75 },
      { kind = "mon", dex = 137, cost = 100 }, { kind = "item", id = "MASTER_BALL", cost = 300 },
    } or {
      { kind = "item", id = "NUGGET", cost = 5 }, { kind = "item", id = "RARE_CANDY", cost = 8 },
      { kind = "item", id = "PP_UP", cost = 12 }, { kind = "mon", dex = 63, cost = 20 }, { kind = "mon", dex = 35, cost = 20 },
      { kind = "item", id = "TM_THUNDER", cost = 30 }, { kind = "item", id = "TM_BLIZZARD", cost = 30 },
      { kind = "item", id = "TM_FIRE_BLAST", cost = 30 }, { kind = "item", id = "TM_EARTHQUAKE", cost = 40 },
      { kind = "mon", dex = 123, cost = 45 }, { kind = "mon", dex = 127, cost = 45 },
      { kind = "item", id = "TM_HYPER_BEAM", cost = 50 }, { kind = "mon", dex = 147, cost = 75 },
      { kind = "mon", dex = 137, cost = 100 }, { kind = "item", id = "MASTER_BALL", cost = 300 },
    }
    env.slots = makeSlots and makeSlots(noEngine, { save = mod.save, badges = badges, port = Port, prizes = PRIZES,
                                               hasItem = hasItem, T = T, seed = seed,
                                               day = function(t) return env.journal and env.journal.day(t) or math.floor(t / 86400) end,
                                               untilNext = function(t)
                                                 local lt = env.journal and env.journal.localTime(t) or t
                                                 return 86400 - lt % 86400
                                               end }) or nil
    -- the Casino (the app that was Rocket Slots): its tables' models (src/casino.lua and src/casino/*.lua), the
    -- fighters' and racers' sprites (PMD SpriteCollab's: src/pmd_data.lua, src/pmd_art.lua), the shared drawing
    -- and each game's window, hosted by src/apps/casino.lua
    if env.slots then
      env.pmdData = loadSibling(mod, "src/pmd_data.lua") or {}
      env.pmd = (loadSibling(mod, "src/pmd_art.lua") or function() end)(mod, env.pmdData)
      env.casinoKit = loadSibling(mod, "src/apps/casino_kit.lua")
      env.casinoLobby = loadSibling(mod, "src/apps/casino_lobby.lua")
      env.casinoHost = loadSibling(mod, "src/apps/casino_host.lua")
      env.casinoTour = loadSibling(mod, "src/apps/casino_tour.lua")
      env.slotsRotom = loadSibling(mod, "src/apps/slots_rotom.lua")
      env.casino = (loadSibling(mod, "src/casino.lua") or function() end)(noEngine, {
        save = mod.save, slots = env.slots, pmd = env.pmdData, load = function(path) return loadSibling(mod, path) end,
        log = function(...) mod.log:warn(...) end, titled = T and T.titled,
        port = Port, maxDex = Port.MAX_DEX,
      })
      env.casinoGames = { slots = slotsWindow }
      for _, id in ipairs({ "roulette", "blackjack", "holdem", "race", "fight", "prizes" }) do
        env.casinoGames[id] = loadSibling(mod, "src/apps/casino_" .. id .. ".lua")
      end
      env.casinoWindow = env.casino and env.casinoKit and env.casinoLobby and loadSibling(mod, "src/apps/casino.lua") or nil
    end
    -- (what the player has, party and boxes: R-Bay's and the GTS's mark, src/owned.lua)
    if env.bx then
      env.owned = (loadSibling(mod, "src/owned.lua") or function() end)({ bx = env.bx, now = env.now, isEgg = Gd.isEgg })
    end
    if makeGts and env.auction and env.bx then
      env.gts = makeGts(noEngine, {
        save = mod.save, now = os.time, port = Port, hasItem = hasItem,
        seed = function(s) return env.auction.seedOf and env.auction.seedOf(s) or 1 end,
        pools = env.auction.pools, tierOf = env.auction.tierOf, minLevel = env.auction.minLevel,
        frlg = function() return false end, bx = env.bx, notify = notify,
      })
    end
    -- the Casino's Cage: R-Chips for cash, valuables and pawned Pokémon (src/cage.lua; a pawn's worth is R-Bay's)
    if env.casino and env.gts and env.mart and env.bx then
      env.cage = (loadSibling(mod, "src/cage.lua") or function() end)({
        casino = env.casino, gts = env.gts, mart = env.mart, bx = env.bx, gen = Port.gen, notify = notify, now = os.time,
        spOf = function(mon) return mon and mon.species end,
        value = function(mon) return env.auction.valueOf(mon.species, mon.dvs, Port.shiny(mon) == true) end,
        itemId = function(name) return name end,
      })
      env.casinoGames.cage = loadSibling(mod, "src/apps/casino_cage.lua")
    end
    -- the Casino's Dojo: Stat Exp trained for R-Chips, on the EVs' scale (src/dojo.lua)
    if env.casino and env.bx and env.casinoGames then
      env.dojo = (loadSibling(mod, "src/dojo.lua") or function() end)({
        casino = env.casino, gen = Port.gen, bx = env.bx, refresh = Port.restat,
      })
      env.casinoGames.dojo = env.dojo and loadSibling(mod, "src/apps/casino_dojo.lua") or nil
    end
    env.swarm = makeSwarm and Play and makeSwarm(noEngine, {
      now = os.time, session = session, seed = seed, routes = Play.routes,
      day = function(t) return env.journal and env.journal.day(t) or math.floor(t / 86400) end,
      badges = badges,
      on = function() return env.screenOn() and (not Settings or Settings.get("swarms", true) ~= false) end,
    }) or nil
    env.journal = makeJournal and makeJournal(noEngine, {
      save = mod.save, now = os.time, session = session, badges = badges, port = Port,
      swarm = function() return env.swarm and env.swarm.species() or nil end,
      leader = function(cls) return cls == 1 end,
      map = function() return Play and Play.mapNow(session()) or nil end,
      -- (a legendary or mythical Pokémon, by R-Bay's tiers: its battle is followed for the News)
      legend = function(sp)
        local tier = env.auction and env.auction.tierOf(sp)
        return tier == "legendary" or tier == "mythical"
      end,
    }) or nil
    if makeChallenges and env.journal then
      env.challenges = makeChallenges(noEngine, {
        save = mod.save, now = os.time, journal = env.journal, T = T, notify = notify, port = Port,
        seed = seed, badges = badges, frlg = function() return Host.gen == 1 end, canHatch = Host.gen == 2,
        itemName = env.itemName, typeName = env.typeName,
        swarmOn = function() return env.swarm ~= nil and env.swarm.on() end,
      })
    end
    if makeErrands and env.bx then
      env.errands = makeErrands(noEngine, { save = mod.save, now = os.time, bx = env.bx, T = T, notify = notify, port = Port,
        gen = gen,
                                       seed = seed, badges = badges })
    end
    if makeNews then
      env.news = makeNews(noEngine, {
        save = mod.save, now = os.time, T = T, notify = notify,
        journal = env.journal, swarm = env.swarm, auction = env.auction, gts = env.gts, errands = env.errands,
        challenges = env.challenges, place = Play and Play.place or function(m) return tostring(m) end,
        itemName = env.itemName,
        moveName = function(id) return id and Gd.moveName(id) or nil end,
        monName = function(sp) return Gd.speciesName(sp) end,
      })
    end
  end
  -- the Pokédex (src/gb/dex.lua): the window is Gen 3's; the picture a breathing still with a hop when chosen
  -- (the Pokédex: one of Modern Menus' categories, so off with it)
  env.dexOption = function() return SC.tree.menu("pokedex") end
  -- (the WoobPad option: off, no START row, and the game's own Pokégear from START)
  env.padOption = function() return option("woobpad", true) ~= false end
  -- (somewhere for its news to go: the PC's desktop or WoobPad)
  env.screenOn = function() return option("desktop", true) ~= false or env.padOption() end
  if Gd and makeDex then
    -- (WoobleSpawns, modern_spawns: the wild Pokémon it places, for the Where tab)
    local spawnArea = makeSpawnArea and makeSpawnArea({
      gen = Host.gen,
      spawns = function()
        local m = mod.find("modern_spawns")
        return m and m.exports or nil
      end,
    })
    env.dex = makeDex(Host, Gd, { T = T, place = Play and Play.place or nil, spawnArea = spawnArea,
      wooble = function()
        local nd = mod.find("national_dex_gen3")
        return nd and nd.exports or nil
      end })
    env.cry = function(sp)
      local g, Sound = Host.game(), engine("src.core.Sound")
      if g and g.data and Sound and Sound.playCry then pcall(Sound.playCry, g.data, sp) end
    end
    local measured, measuredPack = {}, {}
    env.dexSprite = {
      start = function() end, stop = function() end,
      -- (where the picture's drawn pixels sit in draw()'s size x size box round cx, cy, as fractions of
      -- size: { fx0, fy0, fx1, fy1 }; read once per species (the Size tab's chart), again when WoobleSpritePack's
      -- picture comes in place of the game's or goes; nil without one)
      measure = function(sp)
        local m = measured[sp]
        local pic = Art and Art.pic(sp)
        local packs = pic ~= nil and pic.ok == true
        if m == nil or packs ~= (measuredPack[sp] == true) then
          m = false
          measuredPack[sp] = packs
          local Sz = env.sizeArt
          if pic and Sz then
            local u0, v0, u1, v1 = Sz.bounds(pic.image)
            local box = pic.box or pic.w
            if u0 and box then
              m = { fx0 = (u0 - pic.w / 2) / box, fx1 = (u1 - pic.w / 2) / box,
                    fy0 = (v0 - pic.h + box / 2) / box, fy1 = (v1 - pic.h + box / 2) / box }
            end
          end
          measured[sp] = m
        end
        return m or nil
      end,
      -- (WoobleSpritePack drawing it: true, its picture now)
      pack = function(sp)
        local pic = Art and sp and Art.livePic(sp)
        return pic ~= nil, pic
      end,
      draw = function(sp, cx, cy, size, clock, chosenAt, scale, alpha, shiny, mon)
        -- (WoobleSpritePack's animation, else the game's picture breathing; `mon`: that Pokémon's own, a
        -- shiny in its colours)
        local packPic = Art and not shiny and Art.livePic(sp)
        local pic = packPic or (Art and Art.pic(sp, mon))
        if not pic then return end
        local G = Kit.graphics()
        local box = pic.box or pic.w
        local k0 = size * Kit.sc / box
        local k = k0 * (scale or 1)
        local t = clock - (chosenAt or -10)
        local hop = (t >= 0 and t < 0.45) and math.sin(t / 0.45 * math.pi) * 2.5 * Kit.sc or 0
        local b = packPic and 1 or 1 + 0.022 * math.sin(clock * 2.3)
        G.setColor(1, 1, 1, alpha or 1)
        -- (its feet on the box's bottom)
        G.draw(pic.image, Kit.X(cx), Kit.Y(cy) + box / 2 * k0 - hop, 0, k * (2 - b), k * b, pic.w / 2, pic.h)
      end,
    }
  end
  -- the Mart's clerk: the game's own overworld sprite (frames down, up, side: the window's order), made
  -- the way the field makes its people (SpriteRenderer.new), so a mod's sprite set (Facets) is his too;
  -- made again after any mod's option changes (a set chosen or turned off)
  local clerkSpr = nil
  -- (a mod's sheet for him, as the field would draw him: its image and frames as they are; nil = the game's)
  local function moddedClerk(spr)
    local SR = engine("src.render.SpriteRenderer")
    if not (SR and SR.new and type(spr) == "table") then return nil end
    local ok, r = pcall(SR.new, spr, "woob_os_clerk")
    if not (ok and type(r) == "table" and r.def ~= nil and r.def ~= spr and r.image and r.frames) then return nil end
    local fw, fh = tonumber(r.frameWidth), tonumber(r.frameHeight)
    if not (fw and fh and r.frames[0]) then return nil end
    return { image = r.image, quads = r.frames, width = fw, height = fh, frameCount = tonumber(r.frameCount) or 1,
             grey = type(r.def) == "table" and not r.def.trueColor and not r.def.gbaArt }
  end
  env.clerk = function()
    if clerkSpr ~= nil then return clerkSpr or nil end
    clerkSpr = false
    local d = Gd and Gd.data()
    local set = d and (Host.gen == 2 and d.gen2Sprites or d.sprites)
    local spr = set and set.SPRITE_CLERK
    local G = love and love.graphics
    local mine = moddedClerk(spr)
    if mine and not mine.grey then
      clerkSpr = mine
      return clerkSpr
    end
    local Assets = engine("src.render.Assets")
    local ok, img = true, mine and mine.image
    if not img then ok, img = pcall(Assets and Assets.image or error, spr and spr.image) end
    -- (the game's grey sheet painted in its colours: Gen 2 the clerk's own palette, Gen 1 a shopkeeper's)
    if ok and img and Art and Art.colourSheet then
      local cols
      if Host.gen == 2 then
        local Pal = engine("src.world.gen2.Palettes")
        local okP, c = pcall(Pal and Pal.spritePalette or error, d.gen2Palettes, "DAY", spr)
        cols = okP and c or nil
      else
        cols = { { 248, 248, 248 }, { 248, 200, 152 }, { 72, 120, 216 }, { 24, 24, 40 } }
      end
      local okC, painted = pcall(Art.colourSheet, img, cols)
      if okC and painted then img = painted end
    end
    if mine and ok and img then
      -- (a mod's grey sheet: painted as the game's would be, its own frames)
      mine.image, mine.grey = img, nil
      clerkSpr = mine
    elseif ok and img and G and G.newQuad then
      local iw, ih = img:getDimensions()
      local n = math.max(1, math.floor(ih / 16))
      local quads = {}
      for i = 0, n - 1 do quads[i] = G.newQuad(0, i * 16, 16, 16, iw, ih) end
      clerkSpr = { image = img, quads = quads, width = 16, height = 16, frameCount = n }
    end
    return clerkSpr or nil
  end
  -- the News's anchor (the mod's own art, as on Gen 3)
  local ANCHOR = { talk = "assets/newscaster.png", cheer = "assets/newscaster-cheer.png",
                   shock = "assets/newscaster-shock.png" }
  local anchorArt = {}
  env.anchor = function(mood)
    local key = mood or "talk"
    local path = ANCHOR[key]
    if not path then return nil end
    if anchorArt[key] == nil then
      anchorArt[key] = false
      local LG = love and love.graphics
      local ok, img = pcall(mod.assets.image, mod.assets, path)
      if ok and img and LG and LG.newQuad then
        pcall(img.setFilter, img, "nearest", "nearest")
        local iw, ih = img:getDimensions()
        local n, quads = math.max(1, math.floor(iw / ih)), {}
        for i = 0, n - 1 do quads[i] = LG.newQuad(i * ih, 0, ih, ih, iw, ih) end
        anchorArt[key] = { image = img, quads = quads, n = n, size = ih, foot = 0 }
      end
    end
    return anchorArt[key] or nil
  end
  -- (the Pokédex's Size tab: the trainer it measures against, and a picture's drawn pixels)
  env.sizeArt = makeSizeArt and makeSizeArt(mod, Kit) or nil
  -- (the Size tab's heights: WoobleDex's measured ones (exports.artHeights, its data/art_heights.lua: each
  -- WoobleSprite picture's height standing, in metres), by species id (the sprite's, as the games' own: PIKACHU, NIDORAN_F), else by National Dex number; nil
  -- without WoobleDex or a row: the Pokédex's own height from the game)
  local artRows = nil
  env.artHeight = function(sp, nat)
    if artRows == nil then
      artRows = false
      local nd = mod.find("national_dex_gen3")
      local okA, all = pcall(nd and nd.exports and nd.exports.artHeights or error)
      if okA and type(all) == "table" then
        artRows = { byKey = {}, byDex = {} }
        for id, r in pairs(all) do
          if type(r) == "table" and tonumber(r.standing) then
            artRows.byKey[id] = r
            local d, sl = tonumber(r.dex), tonumber(r.slot) or math.huge
            local was = d and artRows.byDex[d]
            if d and (not was or (tonumber(was.slot) or math.huge) > sl) then artRows.byDex[d] = r end
          end
        end
      end
    end
    if not artRows then return nil end
    return artRows.byKey[sp] or (nat and artRows.byDex[tonumber(nat)]) or nil
  end

  env.stallView = stallView or nil
  env.summaryCtl = summaryCtl or nil
  env.typeArt = typeArt and env.K and typeArt(env.K) or nil
  -- (the staged scenes' shared pieces, and the keyboard)
  env.sceneFx = SC.fx and env.K and SC.fx(env.K, T) or nil
  env.keyboard = SC.keyboard and env.K and SC.keyboard(env.K, T) or nil

  -- (Gold / Silver / Crystal: the Pokégear's phone book; a tap stands in for A in a call's boxes)
  if gen == 2 and makePhone then
    env.phone = makePhone(Host, { save = mod.save, now = os.time, place = Play and Play.place or nil, titled = T and T.titled,
                                  tap = function(btn)
                                    local g = Host.game()
                                    if g and mod.input and mod.input.tap then mod.input:tap(g, btn) end
                                  end })
  end
  local Watch
  local Apps = makeApps({
    icons = Icons,
    store = storeWindow,
    removed = Settings and function() return Settings.get("removedApps", "") end or nil,
    saveRemoved = Settings and function(text) Settings.set("removedApps", text) end or nil,
    boxes = env.bx and boxesWindow and boxesView
      and function(ctx, e) return boxesWindow(ctx, e, boxesView, boxesSummary) end or nil,
    items = env.inv and itemsWindow or nil,
    mail = env.mb and mailWindow or nil,
    phone = env.phone and phoneWindow or nil,
    phoneAvailable = env.phone and function(ctx) return env.phone.available(ctx.session or session()) end or nil,
    hall = env.hall and hallWindow or nil,
    oak = env.oak and oakWindow or nil,
    oakAvailable = env.oak and function(ctx) return env.oak.available(ctx.session or session()) end or nil,
    hallTeams = env.hall and function(ctx) return env.hall.count(ctx.session or session()) end or nil,
    mart = env.mart and martWindow or nil,
    bank = env.bank and bankWindow or nil,
    auction = env.auction and auctionWindow or nil,
    auctionBadge = env.auction and function() return env.auction.unread() end or nil,
    slots = env.slots and (env.casinoWindow or slotsWindow) or nil,
    gts = env.gts and gtsWindow or nil,
    gtsBadge = env.gts and function() return env.gts.waiting() end or nil,
    challenges = env.challenges and challengesWindow or nil,
    challengesBadge = env.challenges and function(ctx) return env.challenges.waiting(ctx and ctx.session or session()) end
      or nil,
    errands = env.errands and errandsWindow or nil,
    errandsBadge = env.errands and function() return env.errands.waiting() end or nil,
    news = env.news and newsWindow or nil,
    pokedex = env.dex and dexWindow and dexView and function(ctx, e) return dexWindow(ctx, e, dexView) end or nil,
    pokedexAvailable = env.dex and function(ctx)
      return env.dexOption() and env.dex.available(ctx.session or session())
    end or nil,
    map = env.map3d and function(ctx, e) return mapScene(ctx, e, { mode = "app" }) end or nil,
    settings = T and Settings and settingsWindow or nil,
  })
  -- Gen 2's own screens as apps: the bedroom's decorations (the room reloads after the PC when one
  -- moved); the Radio, once the Pokégear has its card (the game's shows and music)
  if gen == 2 and makeRadio and radioWindow then
    env.radio = makeRadio(Host)
    Apps.register({ id = "radio", labelKey = "app.radio", label = "Radio", glyph = "radio",
                    color = { 255, 120, 60 }, order = 31.5,
                    available = function(ctx) return env.radio.available(ctx.session or session()) end,
                    window = radioWindow })
  end
  if gen == 2 then
    Apps.register({ id = "decorate", labelKey = "app.decorate", label = "Decorate", glyph = "home",
                    color = { 156, 112, 220 }, order = 50,
                    available = function(ctx) return ctx.mode == "bedroom" end,
                    open = function(ctx) ctx.over(function(back) Host.decorate(back) end) end })
  end
  Nt = makeNotify and makeNotify({
    K = Kit, T = T, now = env.now, epoch = os.time, apps = Apps, monIcon = env.monIcon,
    -- (a banner's sound alone: nothing felt in the hand while walking about)
    se = function(name, alt) Host.se(name, alt) end,
    glyph = function(...) if Desktop then return Desktop.glyph(...) end end,
    enabled = function() return not Settings or Settings.get("notifications", true) ~= false end,
    setting = function(key, default)
      if not Settings then return default end
      return Settings.get(key, default)
    end,
  }) or nil
  env.notifications = Nt and { apps = Nt.APPS, setting = Nt.SETTING } or nil
  local deskDeps = ({
    kit = Kit, apps = Apps, icons = Icons, version = version, se = env.se, now = env.now,
    session = session, gameId = gameId, env = env,
    T = T, wall = Wall, wallpaper = wallpaper, wallpaperFit = wallpaperFit,
    arrange = Arrange,
    layout = function()
      if not Settings then return nil, nil end
      return Settings.get("dockApps", nil), Settings.get("homeApps", nil)
    end,
    saveLayout = function(dockText, gridText)
      if not Settings then return end
      Settings.set("dockApps", dockText)
      Settings.set("homeApps", gridText)
    end,
    options = function()
      return { boot = option("boot", true) ~= false, clock24 = option("clock24", false) == true }
    end,
    -- the device's time, once a second
    clock = function()
      local t = os.date("*t")
      return t.hour, t.min
    end,
    log = function(fmt, ...) mod.log:warn(fmt, ...) end,
    notify = Nt,
    notes = makeNotes,
    frost = makeFrost,
  })
  local bootLook = loadSibling(mod, "src/boot_look.lua")
  env.titleLook = function()
    local id = gameId()
    return SC.titleShaders and SC.titleShaders.LOOKS[id] or nil
  end
  env.boot = bootLook and bootLook(Kit, { version = version, colour = function()
    local l = env.titleLook()
    return l and l[5] or nil
  end }) or nil
  deskDeps.bootLook = env.boot
  do
    local vp = {}
    env.titleBack = function(sx, sy, t)
      vp.width, vp.height = Kit.ww, Kit.wh
      SC.ttView.backdrop(Kit.graphics(), vp, env.titleLook(), sx, sy, t)
    end
    local previews = loadSibling(mod, "src/apps/look_previews.lua")
    env.lookPreviews = previews and previews(Kit, env) or nil
  end
  Desktop = makeDesktop(deskDeps)
  Watch = makeDesktop(setmetatable({ device = "pad" }, { __index = deskDeps }))
  Desktop0, Watch0 = Desktop, Watch
  local TownMap = makeTownMap and makeTownMap({
    kit = Kit, T = T, env = env, se = env.se, scene = mapScene, log = function(fmt, ...) mod.log:warn(fmt, ...) end,
  }) or nil
  -- the scene host: a mod's options page, an evolution, a catch's page, full screen over the rest
  SC.host = makeTownMap and makeTownMap({
    kit = Kit, T = T, env = env, se = env.se, scene = mapScene, log = function(fmt, ...) mod.log:warn(fmt, ...) end,
  }) or nil
  env.pad = { transfer = function(id, dir, kind)
    if Desktop.isOpen() then Desktop.padTransfer(id, dir, kind) end
  end }
  -- Kanto Gear: the Casino, R-Bay and the GTS as its tiles, and our panel on its screen (src/gear_setup.lua)
  do
    local setup = loadSibling(mod, "src/gear_setup.lua")
    local parts = { townmap = makeTownMap, panel = loadSibling(mod, "src/gear_panel.lua"), gear = loadSibling(mod, "src/kanto_gear.lua") }
    if setup and parts.townmap and parts.panel and parts.gear then
      local okG, got = pcall(setup, parts, { kit = Kit, T = T, env = env, scene = mapScene, apps = Apps, glyph = Desktop.glyph,
        find = mod.find, bridge = function() return engine("src.render.SecondScreen") end,
        warn = function(fmt, ...) mod.log:warn(fmt, ...) end })
      if okG then SC.gear = got else mod.log:warn("no Kanto Gear apps: %s", tostring(got)) end
    end
  end
  -- (Settings' Kanto Gear Battle Menus row only while it's on and took them)
  env.gearBound = function() return SC.gear ~= nil and SC.gear.bound() end
  env.apps = Apps
  env.appIcon = function(app, x, y, size, a) Desktop.appIcon(app, x, y, size, nil, a) end
  env.glyph = Desktop.glyph
  env.amount = function(n, x, y, size, c, measure) return Desktop.amount(n, x, y, size, c, measure) end
  env.purse = function(...) return Desktop.purse(...) end
  -- (an amount drawn at x, y -- x its right edge for align "right" / true, its middle for "center" -- or only
  -- measured with `measureOnly`; -> its width. The one way every window draws money)
  env.drawMoney = function(n, x, y, size, c, align, measureOnly)
    if not env.amount then return 0 end
    local ok, w = pcall(env.amount, n, 0, 0, size, c, true)
    w = ok and tonumber(w) or 0
    if not measureOnly then
      local dx = (align == true or align == "right") and x - w or (align == "center" and x - w / 2 or x)
      pcall(env.amount, n, dx, y, size, c)
    end
    return w
  end
  -- (one of the desktop's pictures, white, centred on cx, cy in units; tile: the colour its holes show)
  env.version = version
  env.icon = function(name, cx, cy, s, a, tile)
    if Icons then pcall(Icons.draw, Kit.graphics(), name, Kit.X(cx), Kit.Y(cy), s * Kit.sc, a, tile) end
  end

  -- the text size (Settings > Display, the mod option), on the kit: at load, once a second, and at once
  -- when the Settings app changes it
  local function applyTextSize()
    SC.hintMode = option("buttonHints", "auto")
    Kit.setScale(option("uiScale", "normal"), option("phoneScale", "normal"))
    local pct = Settings and Settings.textSize(option("textSize", 100)) or tonumber(option("textSize", 100)) or 100
    Kit.setTextScale(pct / 100)
    -- (the theme, the same way: Light, Dark or OLED)
    -- (not over one being tried on the new look's page)
    if not (env.notice and env.notice.trial) then
      Kit.setTheme(Settings and Settings.theme(option("theme", "light")) or option("theme", "light"))
      if Tf and Tf.themeChanged(Kit.style()) then Kit.resetFaces() end
    end
    -- (the Overworld GPS switch: the mod option or Settings > Map, whichever changed last)
    if Settings then Settings.fieldGps(option("fieldGps", false)) end
    if Tf and Tf.refresh() then Kit.resetFaces() end
  end
  applyTextSize()
  mod.events:on("mod.options_changed", function(ev)
    if type(ev) == "table" and ev.mod == mod.id then applyTextSize() end
  end)
  -- once a second: R-Bay's auctions and the GTS settle, challenges and errands, the News's day, a Badge
  -- (is a window of ours carrying a Pokémon: Boxes' hand, on the PC, WoobPad or full screen for another mod)
  local function carrying()
    local function on(w) return type(w) == "table" and type(w.moving) == "function" and w.moving() == true end
    if Desktop.isOpen() and on(Desktop.window()) then return true end
    if Watch and Watch.isOpen() and on(Watch.window()) then return true end
    local st = TownMap and TownMap.isOpen() and TownMap.state()
    return st ~= nil and st ~= false and on(st.win)
  end
  local function tick()
    applyTextSize()
    local open = Desktop.isOpen() and Desktop.state() or (Watch and Watch.isOpen() and Watch.state())
    local s = open and open.ctx and open.ctx.session or session()
    if not s then return end
    -- (a Pokémon being carried in Boxes: nothing that gives Pokémon lands meanwhile -- a party or box changed
    -- under the hand could leave it nowhere to go back to)
    local held = carrying()
    if env.auction and not held then
      local okA, won, _, sp = pcall(env.auction.settle, s, nil, not (Sh and Sh.receiving()))
      if okA and won and won > 0 and sp and Desktop.isOpen() then Desktop.padTransfer(sp, "in", "ball") end
    end
    if env.gts and not held then pcall(env.gts.settle, s) end
    if env.cage and not held then pcall(env.cage.settle) end
    if env.challenges then pcall(env.challenges.check, s) end
    if env.errands and not held then pcall(env.errands.settle, s) end
    if env.news then pcall(env.news.tick, s) end
    if Play then pcall(Play.tick, s) end
  end

  -- the 3D map's region built in the background, a few milliseconds a frame, once the player's been in
  -- the field a few seconds (so the Map opens at once); which region, looked at once a second
  local mapPrep = { at = nil, game = nil, want = nil, nextLook = 0, built = {} }
  local gfx = { serial = false }
  -- (setting the window's mode again -- FaithfulRes's option, the Switch's dock -- empties every canvas: the
  -- pictures Boxes keeps in canvases made again when next shown; a resize alone doesn't, and costs only that)
  function gfx.gfxCheck()
    local gr = love and love.graphics
    if not (gr and gr.getDimensions) then return end
    local FR, k = engine("src.core.FaithfulRes"), gfx
    local s = FR and FR.modeSerial or 0
    local w, h = gr.getDimensions()
    if k.serial == false then k.serial, k.w, k.h = s, w, h return end
    if s == k.serial and w == k.w and h == k.h then return end
    k.serial, k.w, k.h = s, w, h
    if env.bx and env.bx.forgetPictures then env.bx.forgetPictures() end
    if Art and Art.forget then Art.forget() end
  end
  local function frame(game)
    gfx.gfxCheck()
    if env.notice then env.notice.step(game) end
    if SC.hp then SC.hp.step() end
    if SC.ui then SC.ui.step() end
    local m3 = env.map3d
    if not m3 then return end
    local g = gameId()
    if mapPrep.game ~= g then mapPrep.game, mapPrep.at, mapPrep.want, mapPrep.built = g, nil, nil, {} end
    local now = love and love.timer and love.timer.getTime() or 0
    if not (Sh and Sh.free(game)) then return end
    -- (the GPS's walk graph: once the map's region is ready, a few milliseconds a frame; read back from the
    -- disk after the first time)
    if Gps and not mapPrep.want and not Gps.graph.ready() then
      Gps.at = Gps.at or now + 6
      if now >= Gps.at then
        Gps.graph.prepare()
        Gps.graph.step(0.003)
      end
    end
    if not mapPrep.want then
      if now < mapPrep.nextLook then return end
      mapPrep.nextLook = now + 1
      local okH, rid = pcall(m3.model.regionHere, session())
      if not (okH and rid) or mapPrep.built[rid] then return end
      mapPrep.want, mapPrep.at = rid, now + 4
    end
    if now < mapPrep.at then return end
    local rid = mapPrep.want
    m3.model.prepare(rid)
    if m3.model.step(0.004, rid) then return end
    -- (a build that throws never leaves `want` set: it would be tried again every frame)
    local okR, region = pcall(m3.model.region, rid)
    if not okR then warn("the map's region failed: %s", tostring(region)) region = nil end
    if region and region.world and love and love.graphics then
      local okP, more = pcall(m3.render.prepare, love.graphics, region, 0.004)
      if okP and more then return end
      if not okP then warn("the map's meshes failed: %s", tostring(more)) end
    end
    mapPrep.built[rid], mapPrep.want = true, nil
  end

  -- (another mod, asked for once everything is loaded)
  SC.others = {}
  SC.other = function(id)
    if SC.others[id] == nil then
      local ok, m = pcall(mod.find, id)
      if not SC.allLoaded then return ok and m or nil end
      SC.others[id] = ok and m or false
    end
    return SC.others[id] or nil
  end
  env.omniOn = function()
    if not SC.other("omni_ui") then return false end
    local g = Sh.game()
    local o = g and g.mods and g.mods.modOptions and g.mods.modOptions.omni_ui
    return not (type(o) == "table" and o.overlay == false)
  end
  -- a battle's boxes, words and menus in WoobOS's look (src/gb/battleui.lua; the option "battleUi", under Modern UI)
  -- the screens' look (src/look.lua): the kit's shared pieces in the dialogue boxes' frames, keys and lettering
  if SC.look and SC.battleWords and SC.battleShaders and SC.dialogueShaders then
    local okL, errL = pcall(function()
      local function say(fmt, ...) mod.log:warn(fmt, ...) end
      SC.lookWords = SC.battleWords(Kit, { shaders = SC.battleShaders, log = say,
        font = function(rel) return fontData and fontData(mod, mod.assets:path(rel)) or nil end,
        fallback = function(font, px) if Tf then Tf.fallback(font, px, true, true) end end })
      Kit.setGrounds(SC.grounds, say)
      Kit.setLook(SC.look(Kit, { words = SC.lookWords, shaders = SC.dialogueShaders, log = say }))
    end)
    if not okL then mod.log:warn("the plain look: %s", tostring(errL)) end
  end
  SC.ball = { offer = function() return SC.lb and SC.lb.offer() or nil end,
              press = function(sounded) if SC.lb then return SC.lb.press(sounded) end end }
  if SC.battleUi and SC.battleUiView and SC.battleUiShaders and SC.battleView and SC.battleWords and SC.battleShaders and SC.dialogueView
    and SC.dialogueShaders and env.K and Gd and T then
    local okU, errU = pcall(function()
      local function say(fmt, ...) mod.log:warn(fmt, ...) end
      local other = SC.other
      local words = SC.battleWords(Kit, { shaders = SC.battleShaders, log = say, marks = SC.classMark,
        font = function(rel) return fontData and fontData(mod, mod.assets:path(rel)) or nil end,
        fallback = function(font, px) if Tf then Tf.fallback(font, px, true, true) end end })
      local function keys() return SC.battleView(Kit, env, { words = words, shaders = SC.battleShaders, log = say }) end
      local talk = SC.dialogueView(Kit, env, { words = words, keys = keys(), shaders = SC.dialogueShaders, log = say })
      SC.buView = SC.battleUiView(Kit, env, { words = words, keys = keys(), dialogue = talk, shaders = SC.battleUiShaders, log = say })
      SC.buWords = words
      SC.bu = SC.battleUi(Host, Gd, { ball = SC.ball, K = Kit, T = T, view = SC.buView, now = env.now, haptic = env.haptic, log = say, save = mod.save,
        back = function() return SC.keep and SC.keep.back() end,
        on = function() return SC.tree.on("battleUi", false) end,
        -- (WoobleDex's Type Hints off says no to ours as well)
        eff = function()
          local g = Sh.game()
          local dex = g and g.mods and g.mods.modOptions and g.mods.modOptions.national_dex_gen3
          if type(dex) == "table" and dex.type_hints == false and other("national_dex_gen3") then return "off" end
          return option("touchMatchup", "limited")
        end,
        numbers = function() return option("battleNumbers", true) ~= false end,
        moved = function() if SC.bs then SC.bs.moved() end end,
        mult = function(...) if env.party and env.party.mult then return env.party.mult(...) end end,
        omni = env.omniOn,
        class = function(...)
          local m = other("national_dex_gen3")
          local f = m and m.exports and m.exports.moveCategory
          return f and f(...)
        end,
        tap = function(btn) if Sh.game() then mod.input:tap(Sh.game(), btn) end end,
        scene = function() return other("papermon_battles") and true or false end,
        uiMap = function()
          local m = other("gen3-hd-sprites")
          local f = m and m.exports and m.exports.uiMap
          return f and f() or nil
        end })
      mod.events:on("battle.damage_dealt", function(ev) SC.bu.on("battle.damage_dealt", ev) end)
      mod.hooks:wrap("battle.move_grid_navigation", function(nxt, b, ...) return SC.bu.grid(nxt, b, ...) end)
    end)
    if not okU then
      SC.bu = nil
      mod.log:warn("no battle boxes: %s", tostring(errU))
    end
  end
  env.battleUi = function() return SC.bu ~= nil end
  -- the last Ball again, in a wild battle (src/lastball.lua; the option "lastBall", under Modern UI)
  if SC.lastBall and SC.lastPort and SC.bu then
    local okL, errL = pcall(function()
      local keys = SC.battleView(Kit, env, { words = SC.buWords, shaders = SC.battleShaders, log = function(fmt, ...) mod.log:warn(fmt, ...) end })
      SC.lbView = SC.lastView and SC.lastView(Kit, { keys = keys }) or nil
      SC.lb = SC.lastBall(SC.lastPort(Host, Gd, { place = SC.bu.placeOf,
        tap = function(btn) if Sh.game() then mod.input:tap(Sh.game(), btn) end end }), { view = SC.lbView,
        now = env.now, save = mod.save, haptic = env.haptic, log = function(fmt, ...) mod.log:warn(fmt, ...) end, stand = env.omniOn, lent = nil,
        se = function(name) Sh.se(name) end,
        on = function() return SC.tree.on("lastBall", true) end,
        busy = function() return SC.bu.isUp() end })
      mod.events:on("battle.ball_thrown", function(ev) SC.lb.thrown(ev) end)
    end)
    if not okL then
      SC.lb = nil
      mod.log:warn("no last Ball button: %s", tostring(errL))
    end
  end
  env.lastBall = function() return SC.lb ~= nil end
  -- the title menu (src/titlemenu.lua over src/gb/title.lua; the option "titleMenu", under Modern UI)
  if SC.titleMenu and SC.titleView and SC.titleShaders and SC.titlePort and SC.lookWords and SC.battleView and Gd and T then
    local okM, errM = pcall(function()
      local function say(fmt, ...) mod.log:warn(fmt, ...) end
      local keys = SC.battleView(Kit, env, { words = SC.lookWords, shaders = SC.battleShaders, log = say, glyph = Desktop.glyph })
      env.speciesOf = function(nat)
        for _, sp in ipairs(Gd.species()) do if Gd.dex(sp) == nat then return sp end end
      end
      local sheet = SC.startView and SC.startView(Kit, env, { V = keys, words = SC.lookWords })
      SC.ttView = SC.titleView(Kit, env, { V = keys, words = SC.lookWords, shaders = SC.titleShaders, log = say, tag = sheet and sheet.tag })
      local COND = { SLP = 3, PSN = 1, BRN = 5, FRZ = 4, PAR = 2, sleep = 3, poison = 1, toxic = 1, paralyze = 2, burn = 5, freeze = 4 }
      local WORD = { "sum.status.psn", "sum.status.par", "sum.status.slp", "sum.status.frz", "sum.status.brn" }
      SC.ttPort = SC.titlePort(Host, Gd, { T = T, card = function() return SC.tc end, place = Play and Play.place or nil,
        status = function(mon)
          local id = COND[mon.status or ""]
          if id then return id, T(WORD[id]) end
        end,
        options = function() return SC.options ~= nil and SC.tree.menu("menuOptions") end,
        optionsOpen = function() return SC.gbOpt ~= nil and SC.gbOpt.isOpen() end, log = say })
      SC.tt = SC.titleMenu({ K = Kit, T = T, view = SC.ttView, port = SC.ttPort, now = env.now, haptic = env.haptic,
        logo = SC.titleLogo and SC.titleLogo(Kit, { log = say }) or nil,
        omni = env.omniOn, on = function() return SC.tree.on("titleMenu", true) end,
        se = function(name) Sh.se(name) end,
        safe = function()
          local SA = engine("src.core.SafeArea")
          if SA and SA.windowRect then return SA.windowRect() end
        end, log = say })
    end)
    if not okM then
      SC.tt = nil
      mod.log:warn("no title menu: %s", tostring(errM))
    end
  end
  env.titleMenu = function() return SC.tt ~= nil end
  -- (and the New Game screens after it: src/newgame.lua over src/gb/newgame.lua)
  if SC.tt and SC.newGame and SC.newGameView and SC.newGamePort and SC.dialogueView and SC.dialogueShaders and env.keyboard then
    local okN, errN = pcall(function()
      local function say(fmt, ...) mod.log:warn(fmt, ...) end
      local keys = SC.battleView(Kit, env, { words = SC.lookWords, shaders = SC.battleShaders, log = say, glyph = Desktop.glyph })
      local talk = SC.dialogueView(Kit, env, { words = SC.lookWords, keys = keys, shaders = SC.dialogueShaders, log = say })
      SC.ngPort = SC.newGamePort(Host, { K = Kit, T = T, art = Art })
      SC.ngView = SC.newGameView(Kit, env, { V = keys, words = SC.lookWords, looks = SC.titleShaders.LOOKS, title = SC.ttView, talk = talk,
        port = SC.ngPort, keyboard = env.keyboard })
      SC.ng = SC.newGame({ K = Kit, T = T, view = SC.ngView, port = SC.ngPort, keyboard = env.keyboard, now = env.now, haptic = env.haptic,
        omni = env.omniOn, gear = function() return SC.gear ~= nil and SC.gear.on() end,
        on = function() return SC.tree.on("titleMenu", true) end,
        tap = function(btn) if Sh.game() then mod.input:tap(Sh.game(), btn) end end,
        isDown = function(btn) local g = Sh.game() return g and g.input and g.input:isDown(btn) end,
        se = function(name) Sh.se(name) end,
        safe = function()
          local SA = engine("src.core.SafeArea")
          if SA and SA.windowRect then return SA.windowRect() end
        end, log = say })
    end)
    if not okN then
      SC.ng = nil
      mod.log:warn("no New Game screens: %s", tostring(errN))
    end
  end
  env.padSetting = function() return Sh.padSetting() end
  if SC.touchKeep then
    SC.keep = SC.touchKeep({ engine = engine, kit = Kit, T = T, setting = env.padSetting,
      show = function() Sh.showPad() end, se = function(name) Sh.se(name) end,
      touchOnly = function() return env.hintKeys ~= nil and env.hintKeys.touchOnly() end,
      now = function() return love and love.timer and love.timer.getTime() or 0 end,
      log = function(fmt, ...) mod.log:warn(fmt, ...) end })
  end
  Sh = makeShell(mod, { touchKeep = SC.keep, require = require, log = mod.log, desktop = Desktop, apps = Apps, watch = Watch, battleUi = SC.bu, lastBall = SC.lb, titleMenu = SC.tt, newGame = SC.ng,
                        notify = Nt, tick = tick, session = session, townmap = TownMap, host = Host, frame = frame,
                        scenes = SC.host, gearPanel = SC.gear and SC.gear.panel or nil,
                        fieldDraw = function(G, vp, free, t)
                          if Gps and Gps.arrow then Gps.arrow.draw(G, vp, free, t) end
                          if env.pokecenter then env.pokecenter.draw(G, vp, t) end
                        end,
                        map3d = env.map3d, padOn = function() return env.padOption() end,
                        -- (Settings' 3D Town Map: off, the game's own Fly / town map)
                        map3dOn = function() return not Settings or Settings.get("map3d", true) ~= false end,
                        watchRow = function() return not Settings or Settings.get("watchRow", true) ~= false end,
                        watchLabel = function() return T and T("watch.start") or "WATCH" end })
  Sh.enabled = function() return option("desktop", true) ~= false end
  if SC.gear then SC.gear.wire(Sh) end

  Host.install()
  if makeGbShop and makeShop and ShopThemes and env.mart and Gd then
    env.realShop = makeGbShop(Host, Gd, {
      Sh = Sh, base = env.mart, T = T, makeShop = makeShop, themes = ShopThemes, clerk = env.clerk,
      place = Play and Play.place or nil, screens = mod.content and mod.content.screens,
      on = function() return SC.tree.on("realShops", true) end,
      log = function(fmt, ...) mod.log:warn(fmt, ...) end,
    })
    local okS, errS = pcall(env.realShop.install)
    if not okS then mod.log:warn("the shops keep their own screens: %s", tostring(errS)) end
  end
  -- the Pokémon Center: the healing machine's monitor, drawn over the field while the game's own machine runs
  -- (the shell's fieldDraw; the option "pokecenter")
  if makePokecenter and makeHealmon and Gd then
    env.pokecenter = makeHealmon({
      K = env.K, T = T, now = env.now, monIconOf = env.monIconOf,
      on = function() return SC.tree.on("pokecenter", true) end,
      probe = makePokecenter(Host, Gd, { titled = T and T.titled,
        info = function(mon) return env.bx and env.bx.info and env.bx.info(mon, T) or nil end }),
    })
  end
  -- Red / Blue / Yellow: Oak takes his parcel though the Bag holds our Mart's Poké Balls or two species are
  -- owned (src/gb/parcel.lua: his script asks about those first; wrapped at game.ready)
  if gen == 1 then
    SC.makeParcel = loadSibling(mod, "src/gb/parcel.lua")
    SC.parcel = SC.makeParcel and SC.makeParcel(engine, { log = function(fmt, ...) mod.log:warn(fmt, ...) end })
  end
  -- the OPTIONS screen, modern (src/gb/options.lua over src/options_screen.lua): the game's OPTIONS and each mod's
  -- own options page; Modern Menus' "Options" switch
  if SC.optScreen and SC.optWindow and SC.gbOptions and T then
    Apps.register({ id = "options", labelKey = "opt.title", label = "Options", glyph = "pokeball",
                    color = { 142, 142, 147 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return SC.optWindow(ctx, e) end })
    local function optOn() return SC.tree.menu("menuOptions") end
    SC.options = SC.optScreen(engine, { Sh = Sh, on = optOn, family = function() return Host.family end,
                                        log = function(fmt, ...) mod.log:warn(fmt, ...) end })
    env.optionsScreen = SC.options
    SC.gbOpt = SC.gbOptions(Host, SC.options, { Sh = Sh, on = optOn,
      -- (the title screen's: only while its menu is ours)
      fromTitle = function() return SC.tt ~= nil and SC.ttPort.at() ~= nil and SC.tree.on("titleMenu", true) and not SC.tt.state().failed end,
      screens = mod.content and mod.content.screens,
                                                log = function(fmt, ...) mod.log:warn(fmt, ...) end })
    local okO, errO = pcall(SC.gbOpt.install)
    if not okO then mod.log:warn("the game keeps its own OPTIONS: %s", tostring(errO)) end
    -- the trainer card, modern (src/gb/trainercard.lua): the "TrainerCard" / "Gen2TrainerCard" screen
    if SC.trainerCard and SC.trainerCardWindow and env.sceneFx then
      Apps.register({ id = "trainercard", labelKey = "tc.title", label = "Trainer Card", glyph = "pokeball",
                      color = { 255, 184, 40 }, order = 99, pad = false, available = function() return false end,
                      window = function(ctx, e) return SC.trainerCardWindow(ctx, e) end })
      SC.tc = SC.trainerCard(Host, { Sh = Sh, T = T, kit = Kit, dex = env.dex, screens = mod.content and mod.content.screens,
        on = function() return SC.tree.menu("menuTrainerCard") end,
        log = function(fmt, ...) mod.log:warn(fmt, ...) end })
      env.trainerCard = SC.tc
      local okT, errT = pcall(SC.tc.install)
      if not okT then mod.log:warn("the game keeps its own trainer card: %s", tostring(errT)) end
    end
    -- MODS, modern (src/mods_screen.lua): the "ManagerState" screen, in the same window
    if SC.modsScreen then
      env.modsScreen = SC.modsScreen(engine, { Sh = Sh, Os = SC.options, T = T, gen = gen, noId = Host.noId,
        log = function(fmt, ...) mod.log:warn(fmt, ...) end,
        on = function() return SC.tree.menu("menuMods") end })
      local okM, errM = pcall(env.modsScreen.install, mod.content and mod.content.screens)
      if not okM then mod.log:warn("the game keeps its own MODS: %s", tostring(errM)) end
    end
    -- CONTROLS (OPTIONS > Controls), a page of the same window (src/controls_screen.lua): the "BindingsMenu" screen
    if SC.controlsScreen then
      env.controlsScreen = SC.controlsScreen(engine, { Os = SC.options, T = T, gen = gen, noId = Host.noId,
        log = function(fmt, ...) mod.log:warn(fmt, ...) end })
      local okC, errC = pcall(env.controlsScreen.install, mod.content and mod.content.screens)
      if not okC then mod.log:warn("the game keeps its own CONTROLS: %s", tostring(errC)) end
      -- (the hints' buttons: the player's own keys or controller buttons, src/hint_keys.lua)
      if SC.hintKeys and Kit.setHintKeys then
        env.hintKeys = SC.hintKeys(engine, { Ct = env.controlsScreen, gen = gen,
          game = function() return Host.game() end,
          log = function(fmt, ...) mod.log:warn(fmt, ...) end })
        Kit.setHintKeys(env.hintKeys.now)
        -- (shown at all: the option Button Hints, read with the text size; Auto: not while playing by touch alone)
        -- (a phone played by touch alone, whichever way it's held: the kit's small text lifted, its taps forgiving)
        local mobile = love and love.system and love.system.getOS and love.system.getOS()
        mobile = mobile == "Android" or mobile == "iOS"
        Kit.setPhone(function() return mobile and env.hintKeys.touchOnly() end)
        Kit.setHintsShown(function()
          if SC.hintMode == "off" then return false end
          return SC.hintMode == "on" or not env.hintKeys.touchOnly()
        end)
      end
    end
    if type(optionsRow) == "table" then
      optionsRow.inWindow = function(id)
        local f = SC.options.inWindow
        return SC.gbOpt.isOpen() and type(f) == "function" and f(id) == true
      end
    end
  end
  -- the modern menus (src/gb/menus.lua): the party menu and the summary, from START, a battle and the game's other
  -- choosers; Modern Menus' switches
  if SC.party and SC.menus and SC.menusWindow and SC.partyCtl and SC.partyView and boxesSummary and summaryCtl and T then
    local MENU_OPTION = { bag = "menuBag", party = "menuParty", summary = "menuSummary" }
    env.party = SC.party(Host, Gd, { T = T, log = function(fmt, ...) mod.log:warn(fmt, ...) end,
      traits = function(mon) return env.bx and env.bx.traits and env.bx.traits(mon) end,
      hidden = function(mon) return env.bx and env.bx.hiddenAbility and env.bx.hiddenAbility(mon) == true end })
    env.partyCtl = SC.partyCtl
    if SC.bag and SC.bagCtl and SC.bagView and env.inv then
      env.bagRules = SC.bag(Host, Gd, { T = T, inv = env.inv, party = env.party,
                                        log = function(fmt, ...) mod.log:warn(fmt, ...) end })
      env.bagCtl = SC.bagCtl
    end
    Apps.register({ id = "menus", labelKey = "menus.title", label = "Menus", glyph = "pokeball",
                    color = { 10, 132, 255 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return SC.menusWindow(ctx, e, boxesSummary, SC.partyView, SC.bagView) end })
    SC.gbMenus = SC.menus(Host, Gd, {
      Sh = Sh, party = env.party, bag = env.bagRules, screens = mod.content and mod.content.screens,
      gear = function() return SC.tree.menu("gearMenus") == true and SC.gear ~= nil and SC.gear.bound() end,
      log = function(fmt, ...) mod.log:warn(fmt, ...) end,
      on = function(kind, battle)
        if not SC.tree.on("modernMenus", true) then return false end
        local key = MENU_OPTION[kind]
        if key and option(key, true) == false then return false end
        if battle and option("menuBattle", true) == false then return false end
        return true
      end,
    })
    env.party.giveHandler = function(id)
      local c = SC.gbMenus.cur()
      local w = c and c.m and c.m.win
      if w and w.giveFromBag then w.giveFromBag(id, nil, nil) end
    end
    local okM, errM = pcall(SC.gbMenus.install)
    if not okM then mod.log:warn("the game keeps its own menus: %s", tostring(errM)) end
  end
  -- the moments we stage (src/gb/scenes.lua): an evolution, a catch's page and a Pokémon's nickname, full screen on
  -- the scene host; each a switch under Modern Menus
  if SC.scenes and SC.evolutionWindow and SC.caughtWindow and env.sceneFx and T then
    Apps.register({ id = "evolution", labelKey = "evo.title", label = "Evolution", glyph = "pokeball",
                    color = { 120, 90, 220 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return SC.evolutionWindow(ctx, e) end })
    Apps.register({ id = "caught", labelKey = "caught.title", label = "Caught", glyph = "pokeball",
                    color = { 236, 80, 110 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return SC.caughtWindow(ctx, e) end })
    local SCENE_OPTION = { evolution = "menuEvolution", catch = "menuCatch" }
    -- (the Pokédex's words for a species' page)
    local function dexInfo(sp)
      if not (env.dex and env.dex.open and env.dex.page) then return nil end
      local en = env.dex.entryOf(session(), sp)
      if not en then return nil end
      local pg = env.dex.page(en)
      if type(pg) == "table" then
        return { numText = en.numText, category = pg.category, heightText = pg.heightText,
                 weightText = pg.weightText, description = pg.description }
      end
      return { numText = en.numText }
    end
    -- (a catch that isn't its species' first: this one's own facts, from the Boxes' model)
    local function facts(mon)
      local info = env.bx and env.bx.info(mon, T)
      if not info then return nil end
      local rows = {}
      if (info.maxHp or 0) > 0 then rows[1] = { label = T("dex.stat.hp"), value = info.hp .. "/" .. info.maxHp } end
      if info.itemName then rows[#rows + 1] = { label = T("sum.item"), value = info.itemName } end
      -- (its name may change on the page: read afresh by whoever asks next)
      if env.bx.forget then env.bx.forget(mon) end
      return { levelText = info.levelText .. (info.gender == "M" and " \226\153\130" or info.gender == "F" and " \226\153\128" or ""), rows = rows }
    end
    SC.gbScenes = SC.scenes(Host, Gd, Art, {
      Sh = Sh, T = T, kit = Kit, screens = mod.content and mod.content.screens, dexInfo = dexInfo, facts = facts,
      log = function(fmt, ...) mod.log:warn(fmt, ...) end,
      on = function(kind)
        if not SC.tree.on("modernMenus", true) then return false end
        return option(SCENE_OPTION[kind] or "", true) ~= false
      end,
    })
    Host.caughtPage = SC.gbScenes.caughtPage
    local okSc, errSc = pcall(SC.gbScenes.install)
    if not okSc then mod.log:warn("the game keeps its own evolution and naming screens: %s", tostring(errSc)) end
  end
  local okI, errI = pcall(Sh.install)
  if not okI then mod.log:warn("the desktop's hooks failed: %s", tostring(errI)) end
  mod.events:on("game.ready", function(ev)
    -- (the touch battle panel is the GBA games': its options out of the list here)
    pcall(SC.tree.define, mod, loadSibling(mod, "options.lua"),
      { touchBattle = true, touchStart = true, secondScreen = true, dialogueBoxes = true, fieldCalls = true })
    if ev and ev.game then Host.bind(ev.game) end
    pcall(SC.tree.keepNo, ev and ev.game, mod.id or "woob_os", Settings, env.setOption)
    local ok, err = pcall(Sh.ready)
    if not ok then mod.log:warn("the PC keeps its own menu: %s", tostring(err)) end
    SC.allLoaded = true
    if SC.gear then SC.gear.ready() end
    if SC.ng then
      local okN, errN = pcall(SC.ngPort.wrap, SC.ng)
      if not okN then mod.log:warn("the New Game screens' keyboard: %s", tostring(errN)) end
    end
    if SC.tt then
      local okT, gotT = pcall(SC.ttPort.wrap, SC.tt)
      if not (okT and gotT) then mod.log:warn("the game keeps its own title menu: %s", tostring(gotT)) end
    end
    if SC.battleSounds and SC.bu then
      SC.bs = SC.battleSounds(engine, { gen = gen, on = function() return option("uiSounds", true) ~= false end,
        menu = function() return SC.bu.menuUp() end,
        pressed = function(k) local g = Sh.game() return g ~= nil and g.input ~= nil and g.input:wasPressed(k) == true end,
        se = function(name) Sh.se(name) end })
      pcall(SC.bs.wrap)
    end
    if SC.bu then
      if SC.lb then pcall(SC.lb.wrap) end
      local okB, gotB = pcall(SC.bu.wrap)
      if not (okB and gotB) then mod.log:warn("the game keeps its own battle boxes: %s", tostring(gotB)) end
    end
    if SC.gbScenes then
      local okW, errW = pcall(SC.gbScenes.wrap)
      if not okW then mod.log:warn("the game keeps its own evolution: %s", tostring(errW)) end
    end
    -- (a mod's options page, where the mod manager would open it: ours)
    if SC.options then
      local okO, errO = pcall(SC.options.wrap)
      if not okO then mod.log:warn("the mod manager keeps its own options pages: %s", tostring(errO)) end
    end
    if SC.parcel then
      local okQ, gotQ = pcall(SC.parcel.install)
      if not (okQ and gotQ) then mod.log:warn("Oak's talk stays the game's: %s", tostring(gotQ)) end
    end
  end)
  mod.events:on("map.entered", function() Sh.forget() end)
  -- the GPS: each step and each map (there yet? the arrow's next warp); a loaded save's own waypoint; Fly
  -- (the game's or ours: both through World:flyTo, wrapped once per process) clears the waypoint
  if Gps then
    mod.events:on("world.stepped", function(ev)
      if type(ev) == "table" and Gps.route.dest() then
        pcall(Gps.route.step, ev.mapId, tonumber(ev.x) or 0, tonumber(ev.y) or 0)
      end
    end)
    mod.events:on("map.entered", function(ev)
      Gps.route.refresh()
      local g = Host.game()
      local p = g and g.world and g.world.player
      if type(ev) == "table" and Gps.route.dest() and p then
        pcall(Gps.route.step, ev.mapId, tonumber(p.cellX) or 0, tonumber(p.cellY) or 0)
      end
    end)
    local World = engine("src.world.gen2.World")
    if World and World.flyTo then
      local w = rawget(World, "__woobOsGps")
      if not w then
        w = { orig = World.flyTo }
        World.__woobOsGps = w
        World.flyTo = function(...)
          if w.impl then pcall(w.impl) end
          return w.orig(...)
        end
      end
      w.impl = function() Gps.route.clear() end
    end
  end
  -- (a sprite set chosen or turned off in another mod: the clerk made again)
  mod.events:on("mod.options_changed", function() clerkSpr = nil end)
  -- (a restored checkpoint: its own markers and waypoint, as a loaded save's -- Gen 3 does both for both)
  mod.events:on("checkpoint.restored", function()
    if env.marks then pcall(env.marks.load) end
    if Gps and Gps.route and Gps.route.load then pcall(Gps.route.load) end
  end)
  -- a wild battle with the party and the current box full, and after a catch that filled it: the next box
  -- with room becomes the current one (Bx.roomAhead)
  if env.bx then
    local function roomAhead() pcall(env.bx.roomAhead, Host.session()) end
    mod.events:on("battle.started", function(ev)
      if type(ev) == "table" and ev.kind == "wild" then roomAhead() end
    end)
    mod.events:on("pokemon.caught", roomAhead)
  end
  -- (a casino round open while the game saves -- on the Kanto Gear's screen, where the game runs on: a round already
  -- decided paid into the save being written now, a hand in play kept as a stake in it; src/casino.lua settleAll)
  mod.events:on("save.loading", function() if SC.gear then SC.gear.close() end end)
  mod.events:on("save.writing", function(ev)
    local Cs = env.casino
    if Cs and Cs.settleAll then
      local ok, err = pcall(Cs.settleAll, session(), ev and ev.save)
      if not ok then warn("the casino at a save: %s", tostring(err)) end
    end
  end)
  mod.events:on("save.loaded", function(ev)
    Sh.forget()
    if SC.gear then SC.gear.close() end
    if env.marks then pcall(env.marks.load) end
    if Gps then pcall(Gps.route.load) end
    if Play then Play.resetBadges() end
    local s = ev and ev.save or session()
    if env.auction then pcall(env.auction.settle, s, nil, Sh.lent(s)) end
    if env.gts then pcall(env.gts.settle, s) end
    if env.cage then pcall(env.cage.settle) end
    if env.errands then pcall(env.errands.settle, s) end
  end)
  -- the journal's events (the game's own, as the journal reads them) and the daily swarm's encounters
  if Play and env.journal then pcall(Play.attach, mod, env.journal) end
  if env.swarm then
    mod.hooks:wrap("encounter.species", function(nxt, enc, ctx, ...)
      return env.swarm.hook(nxt(enc, ctx, ...), ctx)
    end)
  end

  -- an update's notice (src/notice.lua): the first time free in the field, the newest one not yet seen
  if SC.notice and SC.noticeWindow then
    Apps.register({ id = "notice", labelKey = "notice.title", label = "Notice", glyph = "pokeball",
                    color = { 10, 132, 255 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return SC.noticeWindow(ctx, e) end })
    local HAS = { modernMenus = SC.gbMenus, battleUi = SC.bu, titleMenu = SC.tt }
    env.notice = SC.notice(engine, { Sh = Sh, Settings = Settings, modId = mod.id or "woob_os", session = session,
      kit = Kit, faces = Tf, setSetting = env.setSetting,
      modern = function() return option("modernUi", true) ~= false end,
      option = function(key) return option(key, key == "modernMenus" or key == "titleMenu") == true end,
      has = function(key) return HAS[key] ~= nil and HAS[key] ~= false end,
      touch = function() return env.hintKeys ~= nil and env.hintKeys.touchOnly() == true end,
      log = function(fmt, ...) mod.log:warn(fmt, ...) end })
  end

  mod.exports.apps = {
    register = function(app)
      if type(app) == "table" then app.removable, app.fromMod = true, true end
      local ok, why = Apps.register(app)
      if not ok then mod.log:warn("an app wasn't added: %s", tostring(why)) end
      return ok, why
    end,
    list = function() return Apps.apps end,
    icons = Apps.icons,
  }
  do
    local makePick = loadSibling(mod, "src/pick.lua")
    mod.exports.boxes = makePick and makePick({ shell = function() return Sh end, apps = Apps, session = session, warn = warn })
  end
  mod.exports._test = { gear = SC.gear and SC.gear.gear, gearPanel = SC.gear and SC.gear.panel, gearSetup = SC.gear, titleMenu = SC.tt, titleView = SC.ttView, newGame = SC.ng, newGameView = SC.ngView, townmap = TownMap, battleUi = SC.bu, lastBall = SC.lb, battleUiView = SC.buView, post = notify, desktop = Desktop, shell = Sh, apps = Apps, kit = Kit, typefaces = Tf, env = env, i18n = T, gd = Gd, art = Art,
                        marks = env.marks, gps = Gps,
                        bx = env.bx, inv = env.inv, mb = env.mb, hall = env.hall, oak = env.oak, port = Port, play = Play,
                        mart = env.mart, bank = env.bank, auction = env.auction, slots = env.slots, casino = env.casino, cage = env.cage, gts = env.gts,
                        journal = env.journal, swarm = env.swarm, challenges = env.challenges, errands = env.errands,
                        news = env.news, dex = env.dex, pokecenter = env.pokecenter,
                        settings = Settings, wall = Wall, arrange = Arrange, watch = Watch, pad = Watch,
                        notify = Nt, tick = tick, townmap = TownMap, host = Host, sceneHost = SC.host,
                        optionsScreen = SC.options, gbOptions = SC.gbOpt, modsScreen = env.modsScreen, objectives = env.objectives,
                        scenes = SC.gbScenes, menus = SC.gbMenus, party = env.party, bag = env.bagRules, parcel = SC.parcel }
end
