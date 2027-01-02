-- WoobOS on the DS games, HeartGold / SoulSilver (Gen 4) and Black / White (Gen 5): the same kit, desktop, WoobPad, notifications and settings as the other
-- games (main.lua), over the DS games' host (src/ds/host.lua). A generation's own parts are in src/gen4 and src/gen5 under
-- the same names (OWN: what Gen 5 has of them so far): what isn't there leaves the game's own screen, and FEATURES says what
-- the Settings app and the options may offer.
--
--   ds(mod, loadSibling, fontData)   called from main.lua when mod.generation is 4 or 5

-- what Black / White have so far, by file name
local OWN = { host = true, art = true, pixels = true, mail = true, hall = true, prof = true, help = true,
              -- (Gen 4's with what differs put over them, or its very own)
              data = "over", port = "over", items = "over", boxes = "over", play = "over", dex = "over", mart = "gen4",
              party = "over", bag = true, menus = true, offscreen = true, battle = true, battleui = true, battlepad = true, realshop = true, trainercard = "over", options = "over",
              pokecenter = true, scenes = true, dialogue = true, title = true, newgame = true, nameboard = true, startpad = true,
              map3d = true, map3d_land = true, gps = true, objectives = true }

return function(mod, loadSibling, fontData)
  local gen = mod.generation == 5 and 5 or 4
  local function part(path) return loadSibling(mod, path) end
  local function own(name)
    if gen == 5 and not OWN[name] then return nil end
    local how = gen == 5 and OWN[name]
    if how == "gen4" then return part("src/gen4/" .. name .. ".lua") end
    local f = part("src/gen" .. gen .. "/" .. name .. ".lua")
    return how == "over" and f and f(part("src/gen4/" .. name .. ".lua")) or f
  end
  local makeKit, makeApps = part("src/ui_kit.lua"), part("src/apps.lua")
  local makeDesktop, makeShell, makeHost = part("src/desktop.lua"), part("src/shell.lua"), own("host")
  local makeI18n, makeSettings = part("src/i18n.lua"), part("src/settings.lua")
  local makeWall, settingsWindow = part("src/wallpaper.lua"), part("src/apps/settings.lua")
  local Arrange, Icons = part("src/arrange.lua"), part("src/icons.lua")
  local makeNotify, makeNotes, makeFrost = part("src/notify.lua"), part("src/notes.lua"), part("src/frost.lua")
  local makeTownMap = part("src/townmap.lua")
  -- (the 3D map: the shared window and drawing over this game's own land, src/gen4/map3d.lua / map3d_land.lua)
  local MAP = { scene = part("src/map3d/scene.lua"), render = part("src/map3d/render.lua"), marks = part("src/marks.lua"),
                model = own("map3d"), land = own("map3d_land"), wilds = part("src/map3d/wilds.lua") }
  local SC = { notice = part("src/notice.lua"), noticeWindow = part("src/apps/notice.lua"),
               controlsScreen = part("src/controls_screen.lua"), touchKeep = part("src/touchkeep.lua"),
               hintKeys = part("src/hint_keys.lua"), haptics = part("src/haptics.lua"), sfx = part("src/sfx.lua"),
               battleWords = part("src/battle_words.lua"), classMark = part("src/class_mark.lua"), battleShaders = part("src/battle_shaders.lua"),
               dialogueShaders = part("src/dialogue_shaders.lua"), grounds = part("src/ground_shaders.lua"), look = part("src/look.lua"),
               titleShaders = part("src/title_shaders.lua"), titleMenu = part("src/titlemenu.lua"), titleLogo = part("src/titlelogo.lua"), titleView = part("src/apps/titlemenu_view.lua"),
               startPadView = part("src/apps/startpad_view.lua"), startPad = part("src/startpad.lua"),
               savePad = part("src/savepad.lua"), savePadView = part("src/apps/savepad_view.lua"), newGame = part("src/newgame.lua"), newGameView = part("src/apps/newgame_view.lua"),
               battleView = part("src/apps/battlepad_view.lua"), dialogueView = part("src/apps/dialogue_view.lua"), dialogueLooks = part("src/dialogue_looks.lua"),
               battleUiView = part("src/apps/battleui_view.lua"), battleUiShaders = part("src/battleui_shaders.lua"),
               lastBall = part("src/lastball.lua"), lastPort = part(gen == 5 and "src/gen5/lastball.lua" or "src/gen4/lastball.lua"), lastView = part("src/apps/lastball_view.lua") }
  if not (makeKit and makeApps and makeDesktop and makeShell and makeHost) then return end
  -- the apps' models of this game's (src/gen4), and the shared windows and models over them
  local G4, W4, M4 = {}, {}, {}
  for _, k in ipairs({ "data", "art", "port", "boxes", "items", "mail", "mart", "hall", "play", "dex", "phone", "radio",
                       "offscreen", "battle", "battleui", "dialogue", "title", "newgame", "nameboard", "startpad", "battlepad", "scenes", "party", "bag", "menus", "realshop", "trainercard", "options", "photos", "capsules" }) do
    G4[k] = own(k)
  end
  -- (the Johto games' PC has neither a professor on it nor a Help System)
  G4.prof, G4.help = gen == 5 and own("prof") or nil, gen == 5 and own("help") or nil
  for _, k in ipairs({ "boxes", "boxes_view", "boxes_summary", "mail", "hall", "oak", "mart", "bank", "auction", "slots", "gts",
                       "challenges", "errands", "news", "appstore", "summary_ctl", "type_art", "pokedex", "pokedex_view", "phone", "radio",
                       "menus", "party", "party_view", "bag", "bag_view", "trainercard", "scene_fx", "options", "evolution", "caught", "photos", "capsules", "help" }) do
    W4[k] = part("src/apps/" .. k .. ".lua")
  end
  for _, k in ipairs({ "bank", "auction", "slots", "gts", "swarm", "journal", "challenges", "errands", "news" }) do
    M4[k] = part("src/" .. k .. ".lua")
  end

  -- what there is of WoobOS here: the options' rows (the engine's own list and the Settings app's) and that app's sections
  local FEATURES = {}
  local HAS5 = "theme textSize uiScale phoneScale buttonHints clock24 uiSounds haptics desktop boot woobpad "
    .. "language wallpaper display notify watch game features map map3d mapInvertX mapInvertY fieldGps mapObjectives swarms modernUi modernMenus pokedex "
    .. "menuBag menuParty menuSummary menuBattle gearMenus touchBattle battleUi battleNumbers touchMatchup lastBall realShops menuTrainerCard menuOptions pokecenter menuEvolution menuCatch dialogueBoxes titleMenu touchStart secondScreen"
  for k in (gen == 5 and HAS5 or "theme textSize uiScale phoneScale buttonHints clock24 uiSounds haptics desktop boot woobpad "
    .. "language wallpaper display notify watch game features map map3d mapInvertX mapInvertY swarms modernUi modernMenus pokedex "
    .. "menuBag menuParty menuSummary menuBattle gearMenus menuTrainerCard menuOptions realShops fieldGps "
    .. "mapObjectives pokecenter menuEvolution menuCatch touchBattle battleUi battleNumbers touchMatchup lastBall dialogueBoxes titleMenu touchStart secondScreen"):gmatch("%S+") do FEATURES[k] = true end

  local function warn(fmt, ...) mod.log:warn(fmt, ...) end
  if gen == 5 then G4.pixels = own("pixels") end
  G4.gps = { make = own("gps"), graph = part("src/gps/graph.lua"), route = part("src/gps/route.lua"),
             arrow = part("src/gps/arrow.lua"), reader = part(gen == 4 and "src/gps/read4.lua" or "src/gps/read5.lua") }
  G4.center = { probe = own("pokecenter"), monitor = part("src/healmon.lua") }
  G4.objectives = { make = own("objectives"), view = part("src/map3d/objectives_view.lua"),
                    shopKind = part("src/map3d/shop_kind.lua") }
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
  local env
  -- (the menus' own sounds, as loud as the game's SFX VOL)
  SC.ui = SC.sfx and SC.sfx({ now = function() return love and love.timer and love.timer.getTime() or 0 end,
    on = function() return option("uiSounds", true) ~= false end,
    read = function(path) return mod:read(path) end,
    volume = function()
      local g = env and env.host and env.host.game() or nil
      local a = g and g.audio
      return a and tonumber(a.sfxGain) or 1
    end }) or nil
  local Host = makeHost(mod, { base = part("src/ds/host.lua"), ui = SC.ui, require = require, log = mod.log,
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
    -- (what WoobleDex offers, when it's here)
    wooble = function()
      local ok, m = pcall(function() return mod.find and mod.find("national_dex_gen3") end)
      return ok and type(m) == "table" and type(m.exports) == "table" and m.exports or nil
    end,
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
      -- (its game's save holds the options; a DS game's `save` is a function, the options the host's to say)
      local as = setmetatable({ save = { options = Host.options() }, writeOptions = function() return game:writeOptions() end },
                              { __index = game })
      local ok, err = pcall(function() MS.new(as):setOption(mod.id or "woob_os", key, v) end)
      if not ok then mod.log:warn("the option %s couldn't be set: %s", tostring(key), tostring(err)) end
      if ok and key == "buttonHints" then SC.hintMode = v end
      return ok
    end,
  }
  -- (the DS games' options as Gen 3's are, game.options: gen = 3 to the shared readers, Host.optionsGame the game)
  if SC.haptics then
    SC.hp = SC.haptics(engine, { gen = 3, now = env.now, on = function() return option("haptics", true) ~= false end,
      device = function()
        if env.hintKeys then return (env.hintKeys.now()) end
        return "keys"
      end,
      game = Host.optionsGame })
    env.haptics = SC.hp
    env.sfx = SC.ui
  end
  env.log = warn
  env.has = function(key) return FEATURES[key] == true end
  env.dexOption = function() return SC.tree.menu("pokedex") end
  env.padOption = function() return option("woobpad", true) ~= false end
  env.money = function(s) return s and tonumber(s.money) or 0 end

  local Desktop, Watch
  local Nt
  -- (src/ds/apps.lua: every app's model on env, over this game's save)
  local makeModels = part("src/ds/apps.lua")
  local Play = makeModels and makeModels({
    mod = mod, env = env, host = Host, kit = Kit, T = T, settings = Settings, option = option, load = part, warn = warn,
    game = G4, shared = M4, windows = W4,
    -- (a banner, unless its app's window is what's on the screen)
    notify = function(kind, data, quiet, app)
      if not Nt then return end
      local w = Desktop and Desktop.isOpen() and Desktop.state()
      local p = Watch and Watch.isOpen() and Watch.state()
      local seen = w and w.winApp and w.winApp.id == app or p and p.winApp and p.winApp.id == app
        or Sh ~= nil and Sh.showing ~= nil and Sh.showing(app)
      Nt.push(kind, data, quiet or seen or false)
    end,
  }) or nil
  if MAP.scene and MAP.render and MAP.model and MAP.land and Play then
    -- (asked every frame: the table made once a second)
    local at, hour, minute = nil, 12, 0
    local function now()
      local s = os.time()
      if s ~= at then
        local t = os.date("*t", s)
        at, hour, minute = s, t.hour, t.min
      end
      return hour, minute
    end
    local Gd = env.gd
    env.map3d = {
      model = MAP.model(Host, Gd, { place = Play.place, log = warn,
        land = MAP.land(Host, Gd, { log = warn, wilds = MAP.wilds, clock = function() return env.map3d.clock() end }) }),
      render = MAP.render({ log = warn }), clock = now,
      flyCheck = function(ctx, s) return env.map3d.model.flyCheck(s or (ctx and ctx.session) or session()) end,
      fly = function(ctx, _, place)
        local Model = env.map3d.model
        local mon, why = Model.flyCheck(ctx.session or session())
        if not mon then return false, why end
        if not Model.canFlyTo(place) then return false, "none" end
        ctx.done()
        return Model.flyTo(place), "none"
      end,
      invert = function() return option("mapInvertX", false) == true, option("mapInvertY", false) == true end,
    }
    if MAP.marks then env.marks = MAP.marks({ save = mod.save }) end
    -- (the places' objectives, read a little each frame: src/gen4/objectives.lua)
    local o4 = G4.objectives
    if o4.make and o4.view and T then
      local okO, Ob = pcall(o4.make, Host, Gd, { T = T, log = warn, shopKind = o4.shopKind and o4.shopKind() or nil,
        sections = function() return env.map3d.model.sections() end })
      if okO then
        SC.objectives = Ob
        env.objectives = {
          at = Ob.at, reset = Ob.reset, index = Ob.index, view = o4.view(Kit, T),
          mode = function()
            local m = option("mapObjectives", "on")
            return (m == "spoilers" or m == "off") and m or "on"
          end,
        }
      else warn("no objectives: %s", tostring(Ob)) end
    end
    -- (the GPS: src/gen4/gps.lua; the map works without it)
    local g4 = G4.gps
    if g4.make and g4.graph and g4.route and g4.reader then
      local Version, names = engine("src.core.Version"), nil
      local okG, got = pcall(g4.make, Host, Gd, {
        graph = g4.graph, route = g4.route, arrow = g4.arrow, reader = g4.reader, K = Kit, save = mod.save, cache = mod.cache,
        gameId = gameId, version = version, engine = Version and Version.engine, log = warn,
        on = function() return Settings ~= nil and Settings.get("fieldGps", false) == true end,
        center = function(map)
          names = names or engine("src.mods.gen4.MapNames") or {}
          return (names[map] or ""):find("POKECENTER_1F$") ~= nil
        end,
        notify = function(kind, data) if Nt then Nt.push(kind, data) end end })
      if okG then SC.gps, env.gps = got, got.env else warn("no GPS: %s", tostring(got)) end
    end
  end
  local Apps = makeApps({
    map = env.map3d and function(ctx, e) return MAP.scene(ctx, e, { mode = "app" }) end or nil,
    icons = Icons,
    removed = Settings and function() return Settings.get("removedApps", "") end or nil,
    saveRemoved = Settings and function(text) Settings.set("removedApps", text) end or nil,
    -- (the game's own Boxes, the desktop back after them: only without ours)
    openBoxes = function(ctx) ctx.over(Host.boxes) end,
    boxes = env.bx and W4.boxes and W4.boxes_view
      and function(ctx, e) return W4.boxes(ctx, e, W4.boxes_view, W4.boxes_summary) end or nil,
    store = W4.appstore,
    mail = env.mb and W4.mail or nil,
    hall = env.hall and W4.hall or nil,
    hallTeams = env.hall and function(ctx) return env.hall.count(ctx.session or session()) end or nil,
    oak = env.oak and W4.oak or nil, oakKey = "app.prof", oakRow = false,
    oakAvailable = env.oak and function(ctx) return env.oak.available(ctx.session or session()) end or nil,
    mart = env.mart and W4.mart or nil,
    bank = env.bank and W4.bank or nil,
    auction = env.auction and W4.auction or nil,
    auctionBadge = env.auction and function() return env.auction.unread() end or nil,
    slots = env.slots and (env.casinoWindow or W4.slots) or nil,
    gts = env.gts and W4.gts or nil,
    gtsBadge = env.gts and function() return env.gts.waiting() end or nil,
    challenges = env.challenges and W4.challenges or nil,
    challengesBadge = env.challenges and function(ctx) return env.challenges.waiting(ctx and ctx.session or session()) end
      or nil,
    errands = env.errands and W4.errands or nil,
    errandsBadge = env.errands and function() return env.errands.waiting() end or nil,
    news = env.news and W4.news or nil,
    phone = env.phone and W4.phone or nil,
    phoneAvailable = env.phone and function(ctx) return env.phone.available(ctx.session or session()) end or nil,
    pokedex = env.dex and W4.pokedex and W4.pokedex_view and function(ctx, e)
      -- (WoobleDex's Register Owned, when it's on: what's in the party and the Boxes counted as caught)
      local wd = env.wooble()
      if wd and wd.registerOwned then pcall(wd.registerOwned, ctx.session or session()) end
      return W4.pokedex(ctx, e, W4.pokedex_view)
    end or nil,
    pokedexAvailable = env.dex and function(ctx)
      return env.dexOption() and env.dex.available(ctx.session or session())
    end or nil,
    settings = T and Settings and settingsWindow or nil,
  })
  -- (what gives Pokemon or things waits for the game's own first ones: src/gen4/host.lua, src/gen5/host.lua H.begun)
  Apps.hold({ "mart", "auction", "slots", "gts", "errands", "challenges" }, function(ctx)
    return Host.begun(ctx and ctx.session or session())
  end)
  -- what the game's own PC has that no window of ours does: its own screens, the desktop back after each
  local function onPc(id, label, glyph, color, order, open, has)
    if not open then return end
    Apps.register({ id = id, labelKey = "app." .. id, label = label, glyph = glyph, color = color, order = order, pad = false,
                    available = function(ctx) return ctx.mode == "select" and (not has or has(ctx.session or session())) end,
                    open = function(ctx) ctx.over(open) end })
  end
  if env.capsules and W4.capsules then
    Apps.register({ id = "capsules", labelKey = "app.capsules", label = "Ball Capsules", glyph = "pokeball", color = { 255, 95, 109 }, order = 30.2,
                    available = function(ctx) return env.capsules.count(ctx.session or session()) > 0 end, window = W4.capsules })
  else
    onPc("capsules", "Ball Capsules", "pokeball", { 255, 95, 109 }, 30.2, Host.capsules, function(s) return Host.seals(s) > 0 end)
  end
  if env.photos and W4.photos then
    Apps.register({ id = "photos", labelKey = "app.photos", label = "Photo Album", glyph = "camera", color = { 88, 140, 236 }, order = 30.4,
                    available = function(ctx) return env.photos.count(ctx.session or session()) > 0 end, window = W4.photos })
  else
    onPc("photos", "Photo Album", "camera", { 88, 140, 236 }, 30.4, Host.photos, function(s) return Host.photoCount(s) > 0 end)
  end
  if Host.battleBox and env.bx and env.bx.battle and W4.boxes and W4.boxes_view then
    -- (the Boxes app opened on the Battle Box's side: src/apps/boxes.lua `opts.tray`)
    Apps.register({ id = "battlebox", labelKey = "app.battlebox", label = "Battle Box", glyph = "glove", color = { 214, 72, 66 },
                    order = 30.2, pad = false, available = function(ctx) return ctx.mode == "select" end,
                    window = function(ctx, e) return W4.boxes(ctx, e, W4.boxes_view, W4.boxes_summary, { tray = "battle" }) end })
  else
    onPc("battlebox", "Battle Box", "glove", { 214, 72, 66 }, 30.2, Host.battleBox)
  end
  if env.help and W4.help then
    Apps.register({ id = "help", labelKey = "app.help", label = "Help", glyph = "question", color = { 104, 116, 140 }, order = 68, window = W4.help })
  else
    onPc("help", "Help", "question", { 104, 116, 140 }, 68, Host.help)
  end
  -- the Radio, once the Pokegear has its card
  if env.radio and W4.radio then
    Apps.register({ id = "radio", labelKey = "app.radio", label = "Radio", glyph = "radio", color = { 255, 120, 60 }, order = 31.5,
                    available = function(ctx) return env.radio.available(ctx.session or session()) end, window = W4.radio })
  end
  -- the Pokegear (Map, Phone, Radio), once the player has it: WoobPad has its button in the START menu
  if Host.gear then Apps.register({ id = "pokegear", labelKey = "app.pokegear", label = "Pokégear", glyph = "phone", color = { 52, 199, 89 },
                  order = 24, available = function(ctx)
                    local s = ctx.session or session()
                    return ctx.mode == "pad" and s ~= nil and s.gear == true
                  end, open = function(ctx) ctx.over(Host.gear) end }) end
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
    ownSign = Tf and Tf.money,
    currency = Host.sign, currencyWidth = function(px) return Host.sign(nil, 0, 0, px) end,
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
    local previews = part("src/apps/look_previews.lua")
    env.spOf = env.gd and env.gd.spOf or nil
    env.lookPreviews = previews and previews(Kit, env) or nil
  end
  Desktop = makeDesktop(deskDeps)
  Watch = makeDesktop(setmetatable({ device = "pad" }, { __index = deskDeps }))
  local hostDeps = { kit = Kit, T = T, env = env, scene = MAP.scene, se = env.se, log = function(fmt, ...) mod.log:warn(fmt, ...) end }
  local TownMap = makeTownMap and makeTownMap(hostDeps) or nil
  SC.host = makeTownMap and makeTownMap(hostDeps) or nil
  -- Kanto Gear: the Casino, R-Bay and the GTS as its tiles, and our panel on its screen (src/gear_setup.lua)
  do
    local setup = part("src/gear_setup.lua")
    local parts = { townmap = makeTownMap, panel = part("src/gear_panel.lua"), gear = part("src/kanto_gear.lua") }
    if setup and parts.townmap and parts.panel and parts.gear then
      local okG, got = pcall(setup, parts, { kit = Kit, T = T, env = env, scene = MAP.scene, apps = Apps, glyph = Desktop.glyph,
        find = mod.find, bridge = function() return Host.engine("src.render.SecondScreen") end, warn = warn })
      if okG then SC.gear = got else warn("no Kanto Gear apps: %s", tostring(got)) end
    end
  end
  -- (Settings' Kanto Gear Battle Menus row only while it's on and took them)
  env.gearBound = function() return SC.gear ~= nil and SC.gear.bound() end
  env.pad = { transfer = function(id, dir, kind)
    if Desktop.isOpen() then Desktop.padTransfer(id, dir, kind) end
  end }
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
    -- (the theme, the same way: Light, Dark or OLED ; not over one being tried on the new look's page)
    if not (env.notice and env.notice.trial) then
      Kit.setTheme(Settings and Settings.theme(option("theme", "light")) or option("theme", "light"))
      if Tf and Tf.themeChanged(Kit.style()) then Kit.resetFaces() end
    end
    if Tf and Tf.refresh() then Kit.resetFaces() end
  end
  applyTextSize()
  mod.events:on("mod.options_changed", function(ev)
    if type(ev) == "table" and ev.mod == mod.id then applyTextSize() end
  end)
  -- (a Pokemon in Boxes' hand: nothing that gives or takes one meanwhile)
  local function carrying()
    local function on(w) return type(w) == "table" and type(w.moving) == "function" and w.moving() == true end
    return Desktop.isOpen() and on(Desktop.window()) or Watch.isOpen() and on(Watch.window()) or false
  end
  -- once a second: what R-Bay, the GTS, the Cage, challenges, errands and the News have settled meanwhile
  local function tick()
    applyTextSize()
    local open = Desktop.isOpen() and Desktop.state() or (Watch.isOpen() and Watch.state())
    local s = open and open.ctx and open.ctx.session or session()
    if not s then return end
    local held = carrying()
    if env.bx and not held then env.bx.reload() end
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
  -- (the window's mode set again empties every canvas: pictures kept in one made again)
  local gfx = {}
  local function frame(game)
    if env.notice then env.notice.step(game) end
    local gr, FR = love and love.graphics, engine("src.core.FaithfulRes")
    if gr and gr.getDimensions then
      local serial, w, h = FR and FR.modeSerial or 0, gr.getDimensions()
      if gfx.w and (gfx.serial ~= serial or gfx.w ~= w or gfx.h ~= h) and env.forgetPictures then env.forgetPictures() end
      gfx.serial, gfx.w, gfx.h = serial, w, h
    end
    if SC.hp then SC.hp.step() end
    if SC.ui then SC.ui.step() end
    if SC.gps then
      if Settings then Settings.fieldGps(option("fieldGps", false)) end
      local g = Host.game()
      SC.gps.step(g ~= nil and Sh ~= nil and Sh.free(g))
    end
    -- (once the map has asked: a slice a frame until they're all read)
    if SC.objectives then SC.objectives.step(0.003) end
  end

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
  -- (the hints' buttons: the player's own keys or controller buttons, src/hint_keys.lua)
  if SC.controlsScreen and SC.hintKeys and Kit.setHintKeys then
    local makeOs, makeKeyboard = part("src/options_screen.lua"), part("src/keyboard.lua")
    SC.options = makeOs and makeOs(engine, { log = warn }) or nil
    env.keyboard = makeKeyboard and T and makeKeyboard(Kit, T) or nil
    env.optionsScreen = SC.options
    env.controlsScreen = SC.controlsScreen(engine, { Os = SC.options, T = T, gen = 4, log = warn })
    env.hintKeys = SC.hintKeys(engine, { Ct = env.controlsScreen, gen = 3,
      game = Host.optionsGame,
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

  env.padSetting = function() return Sh.padSetting() end
  if SC.touchKeep then
    SC.keep = SC.touchKeep({ engine = engine, kit = Kit, T = T, setting = env.padSetting,
      show = function() Sh.showPad() end, se = function(name) Sh.se(name) end,
      touchOnly = function() return env.hintKeys ~= nil and env.hintKeys.touchOnly() end,
      now = function() return love and love.timer and love.timer.getTime() or 0 end,
      log = function(fmt, ...) mod.log:warn(fmt, ...) end })
  end
  -- WoobleDex's power-ups in a battle: its button, what a Pokemon has become
  SC.power = part("src/ds/power.lua")({ now = env.now, other = function(id) return mod.find and mod.find(id) end })
  -- a battle's boxes, words and menus in WoobOS's look (src/gen4/battleui.lua; the option "battleUi", under Modern UI)
  SC.ball = { offer = function() return SC.lb and SC.lb.offer() or nil end,
              press = function(sounded) if SC.lb then return SC.lb.press(sounded) end end }
  if G4.battleui and SC.battleUiView and SC.battleUiShaders and SC.battleView and SC.battleWords and SC.battleShaders
      and SC.dialogueView and SC.dialogueShaders and env.gd and T then
    local okU, errU = pcall(function()
      local words = SC.battleWords(Kit, { shaders = SC.battleShaders, log = warn, marks = SC.classMark,
        font = function(rel) return fontData and fontData(mod, mod.assets:path(rel)) or nil end,
        fallback = function(font, px) if Tf then Tf.fallback(font, px, true, true) end end })
      local function keys() return SC.battleView(Kit, env, { words = words, shaders = SC.battleShaders, log = warn }) end
      local talk = SC.dialogueView(Kit, env, { words = words, keys = keys(), shaders = SC.dialogueShaders, log = warn })
      SC.buView = SC.battleUiView(Kit, env, { words = words, keys = keys(), dialogue = talk, shaders = SC.battleUiShaders, log = warn })
      SC.buWords = words
      SC.bu = G4.battleui(Host, env.gd, { ball = SC.ball, K = Kit, T = T, view = SC.buView, now = env.now, se = env.se, haptic = env.haptic, log = warn,
        save = mod.save, text = env.gd.text, pad = function() return SC.pad end, power = SC.power,
        covered = function(b) return SC.menus ~= nil and SC.menus.covers(b) end,
        away = function() return SC.gear ~= nil and Sh ~= nil and Sh.gearOpen("battle") end,
        weigh = function(b, kind, foe) return SC.bt and SC.bt.weigh and SC.bt.weigh(b, kind, foe) or nil end,
        back = function() return SC.keep and SC.keep.back(true) end,
        on = function() return SC.tree.on("battleUi", false) end,
        numbers = function() return option("battleNumbers", true) ~= false end,
        -- (WoobleDex's Type Hints off says no to ours as well)
        eff = function()
          local g = Host.game()
          local dex = g and g.mods and g.mods.modOptions and g.mods.modOptions.national_dex_gen3
          if type(dex) == "table" and dex.type_hints == false and env.wooble() then return "off" end
          return option("touchMatchup", "limited")
        end })
      mod.events:on("battle.damage_dealt", function(ev) SC.bu.on("battle.damage_dealt", ev) end)
      -- (asked last of all: what another mod shows itself -- Kanto Gear, on its own screen -- isn't ours to draw)
      mod.hooks:wrap("battle.status_hud_visible", function(nxt, b, ...) return SC.bu.hide("hud", nxt, b, ...) end, 1100)
      mod.hooks:wrap("battle.bottom_ui_visible", function(nxt, b, ...) return SC.bu.hide("text", nxt, b, ...) end, 1100)
    end)
    if not okU then
      SC.bu = nil
      warn("no battle boxes: %s", tostring(errU))
    end
  end
  env.battleUi = function() return SC.bu ~= nil end
  -- the touch battle panel (src/gen4/battlepad.lua; the option "touchBattle"): it reads the battle through the battle UI's
  -- eyes, that option on or not
  if SC.bu and G4.battlepad then
    local okP, errP = pcall(function()
      local words = SC.battleWords(Kit, { shaders = SC.battleShaders, log = warn, marks = SC.classMark,
        font = function(rel) return fontData and fontData(mod, mod.assets:path(rel)) or nil end,
        fallback = function(font, px) if Tf then Tf.fallback(font, px, true, true) end end })
      SC.padView = SC.battleView(Kit, env, { words = words, shaders = SC.battleShaders, log = warn })
      SC.pad = G4.battlepad(Host, env.gd, { ball = SC.ball, K = Kit, T = T, view = SC.padView, now = env.now, se = env.se, haptic = env.haptic, log = warn,
        on = function() return SC.tree.on("touchBattle", false) and not (SC.gear and SC.gear.on()) end, eff = SC.bu.state().deps.eff,
        read = SC.bu.peek, follow = SC.bu.follow, power = SC.power,
        -- (outside every other mod's drawing, for as long as a cut-in plays over the window)
        over = function(fn)
          return mod.hooks:wrap("render.hud", function(nxt, game, viewport)
            local res = nxt(game, viewport)
            local G = love.graphics
            G.push("all")
            G.origin()
            G.setScissor()
            G.setShader()
            G.setBlendMode("alpha")
            local okO, errO = pcall(fn, G)
            G.pop()
            if not okO and not SC.overFailed then
              SC.overFailed = true
              warn("the battle panel over a cut-in: %s", tostring(errO))
            end
            return res
          end, 2000)
        end })
    end)
    if not okP then
      SC.pad = nil
      warn("no touch battle panel: %s", tostring(errP))
    end
  end
  -- (Kanto Gear's screen has a battle's commands already: with it on there's no panel, and no option for one)
  env.touchBattle = function() return SC.pad ~= nil and not (SC.gear and SC.gear.on()) end
  -- the last Ball again, in a wild battle (src/lastball.lua; the option "lastBall", under Modern UI)
  if SC.lastBall and SC.lastPort and SC.bu then
    local okL, errL = pcall(function()
      local keys = SC.battleView(Kit, env, { words = SC.buWords, shaders = SC.battleShaders, log = warn })
      SC.lbView = SC.lastView and SC.lastView(Kit, { keys = keys }) or nil
      SC.lb = SC.lastBall(SC.lastPort(Host, env.gd, { place = SC.bu.placeOf,
        -- (the commands are on the Kanto Gear's screen)
        hidden = function() return SC.gear ~= nil and SC.gear.on() end }), { view = SC.lbView,
        now = env.now, save = mod.save, haptic = env.haptic, log = warn, stand = nil, lent = function() return Sh ~= nil and Sh.lent() end,
        se = function(name) env.se(name) end,
        on = function() return SC.tree.on("lastBall", true) end,
        busy = function() return SC.bu.isUp() or SC.pad ~= nil and SC.pad.isUp() end })
      mod.events:on("battle.ball_thrown", function(ev) SC.lb.thrown(ev) end)
    end)
    if not okL then
      SC.lb = nil
      mod.log:warn("no last Ball button: %s", tostring(errL))
    end
  end
  env.lastBall = function() return SC.lb ~= nil end
  -- what people say, signs and questions in WoobOS's look (src/gen4/dialogue.lua; the option "dialogueBoxes")
  if G4.dialogue and SC.dialogueView and SC.dialogueLooks and SC.dialogueShaders and SC.battleView and SC.battleWords and SC.battleShaders
      and env.gd and T then
    local okD, errD = pcall(function()
      local words = SC.battleWords(Kit, { shaders = SC.battleShaders, log = warn,
        font = function(rel) return fontData and fontData(mod, mod.assets:path(rel)) or nil end,
        fallback = function(font, px) if Tf then Tf.fallback(font, px, true, true) end end })
      SC.dlgView = SC.dialogueView(Kit, env, { words = words, shaders = SC.dialogueShaders, log = warn,
        keys = SC.battleView(Kit, env, { words = words, shaders = SC.battleShaders, log = warn }) })
      SC.dlg = G4.dialogue(Host, env.gd, { K = Kit, T = T, view = SC.dlgView, looks = SC.dialogueLooks, now = env.now,
        haptic = env.haptic, log = warn, has = Tf and Tf.has, people = gen == 4 and part("src/gen4/dialogue_who.lua") or nil,
        on = function() return SC.tree.on("dialogueBoxes", false) end,
        tap = function(btn) if Host.game() then mod.input:tap(Host.game(), btn) end end })
    end)
    if not okD then
      SC.dlg = nil
      warn("no dialogue boxes: %s", tostring(errD))
    end
  end
  env.dialogueBoxes = function() return SC.dlg ~= nil end
  -- the title menu (src/gen4/title.lua; the option "titleMenu", under Modern UI): Continue, New Game and the rest over the
  -- game's own
  function SC.safe()
    local SA = Host.engine("src.core.SafeArea")
    if SA and SA.windowRect then return SA.windowRect() end
  end
  do
    local ST = { poison = { 1, "psn" }, toxic = { 1, "psn" }, paralyze = { 2, "par" }, sleep = { 3, "slp" }, freeze = { 4, "frz" }, burn = { 5, "brn" } }
    function SC.condition(mon)
      local s = ST[mon.status or ""]
      if s then return s[1], T("sum.status." .. s[2]) end
    end
  end
  if G4.title and SC.titleMenu and SC.titleView and SC.titleShaders and SC.battleView and SC.battleWords and SC.battleShaders
      and env.gd and T then
    local okM, errM = pcall(function()
      local words = SC.battleWords(Kit, { shaders = SC.battleShaders, log = warn,
        font = function(rel) return fontData and fontData(mod, mod.assets:path(rel)) or nil end,
        fallback = function(font, px) if Tf then Tf.fallback(font, px, true, true) end end })
      env.speciesOf = env.speciesOf or function(nat) return nat end
      local keys = SC.battleView(Kit, env, { words = words, shaders = SC.battleShaders, log = warn, glyph = Desktop.glyph })
      SC.ttWords = words
      local sheet = SC.startPadView and SC.startPadView(Kit, env, { V = keys, words = words })
      SC.ttView = SC.titleView(Kit, env, { words = words, shaders = SC.titleShaders, log = warn, V = keys, tag = sheet and sheet.tag })
      SC.ttPort = G4.title(Host, env.gd, { now = env.now, log = warn,
        place = function(map) return Play and Play.place and Play.place(map) or nil end,
        status = SC.condition,
        art = function(save) return SC.card and SC.card.pictures and SC.card.pictures(save, 0) or nil end,
        tap = function(btn) if Host.game() then mod.input:tap(Host.game(), btn) end end })
      SC.tt = SC.titleMenu({ K = Kit, T = T, view = SC.ttView, port = SC.ttPort, now = env.now, haptic = env.haptic,
        logo = SC.titleLogo and SC.titleLogo(Kit, { log = warn }) or nil,
        on = function() return SC.tree.on("titleMenu", true) end, se = env.se, log = warn,
        safe = SC.safe })
      env.titleBack = function(sx, sy, t)
        SC.backVp = SC.backVp or {}
        SC.backVp.width, SC.backVp.height = Kit.ww, Kit.wh
        SC.ttView.backdrop(Kit.graphics(), SC.backVp, env.titleLook(), sx, sy, t)
      end
    end)
    if not okM then
      SC.tt = nil
      warn("no title menu: %s", tostring(errM))
    end
  end
  env.titleMenu = function() return SC.tt ~= nil end
  -- the START menu and SAVE for touch (src/startpad.lua, src/savepad.lua over src/gen4/startpad.lua; the option "touchStart")
  if G4.startpad and SC.startPad and SC.startPadView and SC.savePad and SC.savePadView and SC.battleView and SC.battleWords
      and SC.battleShaders and env.gd and T then
    local okS, errS = pcall(function()
      local words = SC.battleWords(Kit, { shaders = SC.battleShaders, log = warn,
        font = function(rel) return fontData and fontData(mod, mod.assets:path(rel)) or nil end,
        fallback = function(font, px) if Tf then Tf.fallback(font, px, true, true) end end })
      local keys = SC.battleView(Kit, env, { words = words, shaders = SC.battleShaders, log = warn, glyph = Desktop.glyph })
      local view = SC.startPadView(Kit, env, { V = keys, words = words })
      view.page = SC.savePadView(Kit, env, { V = keys, words = words, P = view })
      -- (on the player's second screen whatever touchStart says: that screen is for touch)
      local function low() return SC.lower ~= nil and SC.lower.on() end
      local function wanted() return SC.tree.on("touchStart", false) or low() end
      local Fm = G4.startpad(Host, env.gd, { T = T, now = env.now, wanted = wanted, low = low, upper = Kit.upper, log = warn })
      local function player() local g = Host.game() return g and g.player or nil end
      local d = { K = Kit, T = T, view = view, now = env.now, haptic = env.haptic, on = wanted, se = env.se, log = warn, safe = SC.safe,
        note = Fm.note, status = SC.condition, hp = function(mon) return env.gd.hp(mon), env.gd.maxHp(mon) end, egg = env.gd.isEgg,
        glyphs = function(name) return Icons ~= nil and Icons.has(name) end,
        order = function() return Settings and Settings.get("startOrder", nil) or nil end,
        saveOrder = function(text) if Settings then Settings.set("startOrder", text) end end,
        place = Fm.place or function() local p = player() return p and Play and Play.place and Play.place(p.map) or nil end,
        money = function()
          local n = math.floor(tonumber(player().money) or 0)
          return "₽" .. (T.commas and T.commas(n) or tostring(n))
        end }
      SC.fieldMenu, SC.startView, SC.startWords = Fm, view, words
      SC.start, SC.save = SC.startPad(Fm.engine, d), SC.savePad(Fm.engine, d)
    end)
    if not okS then
      SC.start, SC.save = nil, nil
      warn("no touch START menu: %s", tostring(errS))
    end
  end
  env.touchStart = function() return SC.start ~= nil end
  -- the game's lower screen on a second one of the player's (src/ds/lower.lua; the option "secondScreen"): START and SAVE
  -- (src/gen4/startpad.lua, src/gen5/startpad.lua), and the keyboard (src/ds/namepad.lua)
  SC.board = G4.nameboard and env.gd and G4.nameboard(Host, env.gd) or nil
  if SC.start and SC.fieldMenu.what and SC.board and env.keyboard then
    local okW, errW = pcall(function()
      local Fm, view = SC.fieldMenu, SC.startView
      local function up(kind) return function() return Fm.what() == kind end end
      SC.namePad = part("src/ds/namepad.lua")(Host, { K = Kit, T = T, Kb = env.keyboard, board = SC.board, ground = view.ground,
        ink = view.ink, words = SC.startWords, icon = env.monIconOf, now = env.now, se = env.se, haptic = env.haptic,
        clean = env.gd.clean })
      -- (Black / White fade both screens with a name's ; HeartGold / SoulSilver's comes and goes by itself)
      SC.namePad.fades = gen == 5
      SC.lower = part("src/ds/lower.lua")(Host, { K = Kit, now = env.now, log = warn,
        on = function() return SC.tree.on("secondScreen", true) end,
        pages = {
          SC.namePad,
          { id = "save", up = up("save"), draw = function(...) return SC.save.frame(...) end, busy = SC.save.busy,
            pointer = SC.save.pointer, fades = true },
          { id = "start", up = up("menu"), draw = function(...) return SC.start.frame(...) end, busy = SC.start.busy,
            mark = function()
              local m = Fm.engine("src.ui.game3.start_menu")
              return (m.word or "") .. (m.dim or "")
            end,
            -- (a script going on: a tap anywhere is the game's, which reads on)
            pointer = function(ev)
              local dim = Fm.engine("src.ui.game3.start_menu").dim
              if dim == "keys" then return nil end
              return dim == "all" or SC.start.pointer(ev)
            end,
            tick = Fm.tick, fades = true },
        } })
      if not SC.lower.wrap() then SC.lower = nil end
      mod.events:on("session.ending", function() if SC.lower then SC.lower.rest() end end)
    end)
    if not okW then
      SC.lower = nil
      warn("the second screen keeps the game's own look: %s", tostring(errW))
    end
  end
  env.secondScreen = function() return SC.lower ~= nil end
  -- (and the New Game screens after it: src/newgame.lua over src/gen4/newgame.lua)
  if SC.tt and G4.newgame and SC.newGame and SC.newGameView and SC.dialogueView and SC.dialogueShaders and env.keyboard then
    local okN, errN = pcall(function()
      local keys = SC.battleView(Kit, env, { words = SC.ttWords, shaders = SC.battleShaders, log = warn, glyph = Desktop.glyph })
      local talk = SC.dialogueView(Kit, env, { words = SC.ttWords, keys = keys, shaders = SC.dialogueShaders, log = warn })
      SC.ngPort = G4.newgame(Host, env.gd, { K = Kit, T = T, board = SC.board })
      SC.ngView = SC.newGameView(Kit, env, { V = keys, words = SC.ttWords, looks = SC.titleShaders.LOOKS, title = SC.ttView, talk = talk,
        port = SC.ngPort, keyboard = env.keyboard })
      SC.ng = SC.newGame({ K = Kit, T = T, view = SC.ngView, port = SC.ngPort, keyboard = env.keyboard, now = env.now, haptic = env.haptic,
        on = function() return SC.tree.on("titleMenu", true) end, se = env.se, safe = SC.safe, log = warn,
        gear = function() return SC.gear ~= nil and SC.gear.on() end,
        tap = function(btn) if Host.game() then mod.input:tap(Host.game(), btn) end end,
        isDown = function(btn)
          local In = Host.engine("src.core.Input")
          return In ~= nil and In.isDown ~= nil and In:isDown(btn)
        end })
    end)
    if not okN then
      SC.ng = nil
      warn("no New Game screens: %s", tostring(errN))
    end
  end
  Sh = makeShell(mod, { touchKeep = SC.keep, battlePad = SC.pad, lastBall = SC.lb, startPad = SC.start, savePad = SC.save, battleUi = SC.bu, dialogue = SC.dlg, titleMenu = SC.tt, newGame = SC.ng, lower = SC.lower, require = require, log = mod.log, desktop = Desktop, apps = Apps, watch = Watch,
                        notify = Nt, tick = tick, session = session, townmap = TownMap, host = Host, frame = frame,
                        scenes = SC.host, map3d = env.map3d, gearPanel = SC.gear and SC.gear.panel or nil,
                        map3dOn = function() return env.map3d ~= nil and (not Settings or Settings.get("map3d", true) ~= false) end,
                        dexOn = env.dex and function()
                          return env.dexOption() and (not Settings or Settings.get("pokedexApp", true) ~= false)
                        end or nil,
                        padOn = function() return env.padOption() end,
                        watchRow = function() return not Settings or Settings.get("watchRow", true) ~= false end,
                        fieldDraw = function(G, vp, free, t)
                          if SC.gps then SC.gps.draw(G, vp, free, t) end
                          if env.pokecenter then env.pokecenter.draw(G, vp, t) end
                        end,
                        watchLabel = function() return T and T("watch.start") or "WATCH" end })
  Sh.enabled = function() return option("desktop", true) ~= false end
  if SC.gear then SC.gear.wire(Sh) end
  -- the Pokémon Center: the healing machine's monitor over the field (the shell's fieldDraw; the option "pokecenter")
  if G4.center.probe and G4.center.monitor and env.gd then
    SC.healing = G4.center.probe(Host, env.gd, { now = env.now })
    env.pokecenter = G4.center.monitor({ K = Kit, T = T, now = env.now, monIconOf = env.monIconOf,
      on = function() return SC.tree.on("pokecenter", true) end, probe = SC.healing })
  end
  -- the modern menus (src/gen4/menus.lua): the party, the Bag and the pages they share
  if G4.menus and G4.offscreen and G4.party and G4.bag and W4.menus and W4.party and W4.party_view and W4.bag and W4.bag_view
      and env.gd and env.bx and env.inv and env.summaryCtl and T then
    local Mn
    local Off = G4.offscreen(Host, env.gd, { log = warn, bx = env.bx, window = function() return Mn and Mn.window() end,
                                             outside = function(...) return Mn.outside(...) end,
                                             covered = function() return Mn ~= nil and Mn.covered() end })
    local Bt = G4.battle and G4.battle(Host, env.gd, { T = T, os = Off, inv = env.inv, log = warn })
    SC.bt = Bt
    env.party = G4.party(Host, env.gd, { T = T, os = Off, bx = env.bx, battle = Bt, log = warn })
    env.bagRules = G4.bag(Host, env.gd, { T = T, os = Off, inv = env.inv, mart = env.mart, battle = Bt, party = env.party, log = warn })
    env.partyCtl, env.bagCtl = W4.party, W4.bag
    Apps.register({ id = "menus", labelKey = "menus.title", label = "Menus", glyph = "pokeball", color = { 10, 132, 255 },
                    order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return W4.menus(ctx, e, W4.boxes_summary, W4.party_view, W4.bag_view) end })
    local KEY = { party = "menuParty", bag = "menuBag", summary = "menuSummary" }
    local makeShop, Themes = part("src/shop.lua"), part("src/shop_themes.lua")
    local Shop = G4.realshop and makeShop and Themes and env.mart and G4.realshop(Host, env.gd, {
      Sh = Sh, base = env.mart, T = T, makeShop = makeShop, themes = Themes, clerk = env.clerk, place = env.bx.placeName,
      standIn = Off.standIn, log = warn, on = function() return Sh.enabled() and SC.tree.on("realShops", true) end }) or nil
    env.realShop = Shop
    Mn = G4.menus(Host, env.gd, { map = function() return env.map3d ~= nil and Sh.enabled() end, Sh = Sh, os = Off, battle = Bt, party = env.party, T = T, shop = Shop, card = function() return SC.card end, options = function() return SC.gameOptions end, log = warn, now = env.now,
      gear = function() return SC.tree.menu("gearMenus") == true and SC.gear ~= nil and SC.gear.bound() end,
      on = function(kind, battle)
        if battle and SC.tree.menu("menuBattle") ~= true then return false end
        return Sh.enabled() and SC.tree.menu(KEY[kind]) == true
      end })
    env.sceneFx = W4.scene_fx and W4.scene_fx(Kit, T) or nil
    -- (an evolution, a first catch's page and a nickname: src/gen4/scenes.lua)
    if G4.scenes and W4.evolution and W4.caught and env.sceneFx and SC.host then
      Apps.register({ id = "evolution", labelKey = "evo.title", label = "Evolution", glyph = "pokeball", color = { 120, 90, 220 },
                      order = 99, pad = false, available = function() return false end,
                      window = function(ctx, e) return W4.evolution(ctx, e) end })
      Apps.register({ id = "caught", labelKey = "caught.title", label = "Caught", glyph = "pokeball", color = { 236, 80, 110 },
                      order = 99, pad = false, available = function() return false end,
                      window = function(ctx, e) return W4.caught(ctx, e) end })
      local SCENE = { evolution = "menuEvolution", catch = "menuCatch" }
      SC.scenes = G4.scenes(Host, env.gd, { Sh = Sh, T = T, art = env.art, kit = Kit, log = warn, wrap = Mn.wrap,
        on = function(kind) return Sh.enabled() and SC.tree.menu(SCENE[kind]) == true end,
        forget = Mn.forget, facts = function(mon) return env.bx and env.bx.facts and env.bx.facts(mon, T) end,
        boxName = function(s, b) return env.bx and env.bx.boxName(s, b) end,
        dexInfo = function(sp)
          local en = env.dex and env.dex.entryOf and env.dex.entryOf(Host.session(), sp)
          local pg = en and env.dex.page(en)
          if type(pg) ~= "table" then return en and { numText = en.numText } or nil end
          return { numText = en.numText, category = pg.category, heightText = pg.heightText, weightText = pg.weightText,
                   description = pg.description }
        end })
      mod.hooks:wrap("catch.nickname", function(nxt, mon, c)
        local ok, ans = pcall(SC.scenes.nickFor)
        if ok and ans ~= nil then return ans end
        return nxt(mon, c)
      end)
    end
    SC.card = { install = function() end }
    if G4.trainercard and W4.trainercard and env.sceneFx then
      Apps.register({ id = "trainercard", labelKey = "tc.title", label = "Trainer Card", glyph = "pokeball",
                      color = { 255, 184, 40 }, order = 99, pad = false, available = function() return false end,
                      window = function(ctx, e) return W4.trainercard(ctx, e) end })
      SC.card = G4.trainercard(Host, env.gd, { Sh = Sh, T = T, kit = Kit, dex = env.dex, wrap = Mn.wrap, standIn = Off.standIn,
        ask = Mn.ask, fade = Off.fade, pixels = G4.pixels,
        log = warn, on = function() return Sh.enabled() and SC.tree.menu("menuTrainerCard") == true end })
    end
    env.trainerCard = SC.card
    Host.onTick = Mn.tick
    -- (OPTIONS: src/gen4/options.lua)
    if G4.options and W4.options and SC.options then
      Apps.register({ id = "options", labelKey = "opt.title", label = "Options", glyph = "pokeball",
                      color = { 142, 142, 147 }, order = 99, pad = false, available = function() return false end,
                      window = function(ctx, e) return W4.options(ctx, e) end })
      local Go = G4.options(Host, SC.options, { Sh = Sh, T = T, controls = env.controlsScreen, log = warn,
        on = function() return Sh.enabled() and SC.tree.menu("menuOptions") == true end })
      SC.gameOptions = Go
      Host.onTick = function()
        Mn.tick()
        Go.tick()
      end
    end
    SC.menus, SC.off = Mn, Off
  end
  -- (WoobleDex's Bigger PC: its Boxes past the game's own are there while one of ours that shows Boxes is)
  if env.bx then
    SC.more = part("src/ds/more_boxes.lua")({ log = warn, changed = function() env.bx.reload() end,
      boxes = function()
        local wd = env.wooble()
        return wd and wd.boxes or nil
      end,
      up = function()
        if Desktop.isOpen() or Watch.isOpen() or Host.waiting() then return true end
        local r = TownMap and TownMap.isOpen() and TownMap.state()
        return r and r.ctx and r.ctx.app == "storage" or false
      end })
    Host.showing = function(app) if app == "pc" or app == "pad" or app == "storage" then SC.more.open() end end
    local before = Host.onTick
    Host.onTick = function()
      if before then before() end
      SC.more.tick()
    end
  end
  -- an update's notice (src/notice.lua): the first time free in the field, the newest one not yet seen
  if SC.notice and SC.noticeWindow then
    Apps.register({ id = "notice", labelKey = "notice.title", label = "Notice", glyph = "pokeball",
                    color = { 10, 132, 255 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return SC.noticeWindow(ctx, e) end })
    local function has(key)
      if key == "touchBattle" then return env.touchBattle() end
      return (key == "modernMenus" and SC.menus or key == "battleUi" and SC.bu or key == "titleMenu" and SC.tt
        or key == "dialogueBoxes" and SC.dlg or key == "touchStart" and SC.start) ~= nil
    end
    env.notice = SC.notice(engine, { Sh = Sh, Settings = Settings, modId = mod.id or "woob_os", session = session,
      kit = Kit, faces = Tf, setSetting = env.setSetting, set = env.setOption, has = has,
      modern = function() return option("modernUi", true) ~= false end,
      option = function(key) return option(key, key == "modernMenus" or key == "titleMenu") == true end,
      touch = function() return env.hintKeys ~= nil and env.hintKeys.touchOnly() == true end, log = warn })
  end
  Host.install()
  local okI, errI = pcall(Sh.install)
  if not okI then mod.log:warn("the desktop's hooks failed: %s", tostring(errI)) end

  -- (the options that do something here, and no others)
  local leave = {}
  for _, r in ipairs(part("options.lua") or {}) do if not FEATURES[r.key] then leave[r.key] = true end end
  mod.events:on("game.ready", function(ev)
    pcall(SC.tree.define, mod, part("options.lua"), leave)
    if ev and ev.game then Host.bind(ev.game) end
    pcall(SC.tree.keepNo, ev and ev.game, mod.id or "woob_os", Settings, env.setOption)
    if SC.menus then
      local okM, errM = pcall(SC.menus.install)
      if not okM then mod.log:warn("the game keeps its own menus: %s", tostring(errM)) end
    end
    if SC.healing and SC.healing.install then pcall(SC.healing.install) end
    if SC.scenes then
      local okS, errS = pcall(SC.scenes.install)
      if not okS then mod.log:warn("the game keeps its own evolution and naming screens: %s", tostring(errS)) end
    end
    if SC.start and not SC.fieldMenu.wrap(SC.start, SC.save) then mod.log:warn("the START menu keeps its own look") end
    if SC.tt and not SC.ttPort.wrap(SC.tt) then mod.log:warn("the title keeps its own menu") end
    if SC.lower and not SC.namePad.wrap(SC.lower.on) then
      mod.log:warn("the naming screen hears the game's own keyboard")
    end
    if SC.ng and not SC.ngPort.wrap(SC.ng) then mod.log:warn("the introduction keeps its own screens") end
    if SC.dlg and not SC.dlg.wrap() then mod.log:warn("the dialogue boxes keep their own look") end
    if SC.lb and not SC.lb.wrap() then SC.lb = nil end
    if SC.bu and not SC.bu.wrap() then mod.log:warn("some of a battle keeps its own look") end
    local ok, err = pcall(Sh.ready)
    if not ok then mod.log:warn("the PC keeps its own menu: %s", tostring(err)) end
    if SC.gear then SC.gear.ready() end
  end)
  mod.events:on("map.entered", function() Sh.forget() end)
  -- (Kanto Gear's panel closed before the save changes, a round on it settled into the save being left; and a round open
  -- while the game saves above it paid into the one being written: as on the GBA games, main.lua)
  mod.events:on("save.loading", function() if SC.gear then SC.gear.close() end end)
  mod.events:on("save.writing", function(ev)
    local Cs = env.casino
    if Cs and Cs.settleAll then
      local okC, errC = pcall(Cs.settleAll, session(), ev and ev.save)
      if not okC then warn("the casino at a save: %s", tostring(errC)) end
    end
  end)
  mod.events:on("save.loaded", function()
    if SC.dlg then SC.dlg.forget() end
    if SC.scenes then SC.scenes.reset() end
    Sh.forget()
    if SC.gear then SC.gear.close() end
    if env.bx then env.bx.reload() end
    if Play then Play.resetBadges() end
    if SC.gps then pcall(SC.gps.load) end
  end)
  -- (Pokemon on an errand or a deposit held in our data: what came due while the game was off)
  if Play then Play.attach(mod, env.journal) end
  if env.swarm then
    mod.hooks:wrap("encounter.species", function(nxt, enc, ctx, ...)
      return env.swarm.hook(nxt(enc, ctx, ...), ctx)
    end)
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
    local makePick = part("src/pick.lua")
    mod.exports.boxes = makePick and makePick({ shell = function() return Sh end, apps = Apps, session = session, warn = warn })
  end
  mod.exports._test = { gear = SC.gear and SC.gear.gear, gearPanel = SC.gear and SC.gear.panel, gearSetup = SC.gear, desktop = Desktop, watch = Watch, pad = Watch, shell = Sh, kit = Kit, apps = Apps, env = env, T = T,
                        settings = Settings, wall = Wall, notify = Nt, tick = tick, townmap = TownMap, host = Host, moreBoxes = SC.more, power = SC.power,
                        sceneHost = SC.host, scenes = SC.scenes, pokecenter = env.pokecenter, gps = SC.gps, objectives = SC.objectives, tree = SC.tree, battlePad = SC.pad, lastBall = SC.lb, battleView = SC.padView, startPad = SC.start, savePad = SC.save, startView = SC.startView, fieldMenu = SC.fieldMenu, lower = SC.lower, namePad = SC.namePad, menus = SC.menus, off = SC.off, battleUi = SC.bu, battleUiView = SC.buView, dialogue = SC.dlg, dialogueView = SC.dlgView, titleMenu = SC.tt, newGame = SC.ng, newGameView = SC.ngView, newGamePort = SC.ngPort, titleView = SC.ttView, titlePort = SC.ttPort, options = SC.gameOptions, play = Play,
                        post = function(kind, data) if Nt then Nt.push(kind, data) end end }
end
