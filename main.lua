-- WoobOS (woob_os): the PC as a modern desktop (Gen 3 here; the Game Boy games: src/gb/main.lua).
--   src/ui_kit.lua   the drawing kit (layout on the window, cached gradients, pools, text, the W)
--   src/apps.lua     the app registry (mod.exports.apps) and the built-in apps
--   src/desktop.lua  the desktop: monitor, boot, menu bar, home grid, dock, sheets, input
--   src/shell.lua    the PC menu takeover, the UI stack layer, the render / pointer / wheel hooks
--   src/inventory.lua, src/mailbox.lua   the item and mail models (the engine's Storage, Bag, Mail)
--   src/apps/items.lua, src/apps/mail.lua the Items (Bag | PC) and Mail (inbox) windows
--   src/apps/settings.lua               the Settings window (Language, Wallpaper)
--   src/mart.lua, src/apps/mart.lua     the shop model (badge-gated stock, buy, sell), the Mart window
--   src/auction.lua, src/apps/auction.lua   R-Bay: the auction market (worked out from a seed and the
--                                       clock; the player's bids in the save), its window
--   src/slots.lua, src/apps/slots.lua   Rocket Slots: the machine, its tickets and prize corner, its window
--   src/casino.lua, src/casino/*.lua, src/apps/casino*.lua   the Casino: the lobby that hosts Rocket Slots and the
--                                       tables (Roulette, Blackjack, Texas Hold'em, Flame Body Derby, Live Fights)
--   src/pcgames.lua, src/apps/pcgames.lua   the PC Games mod's screen in a window
--   src/ribbons.lua, src/apps/ribbons.lua   the Ribbons app
--   src/hall.lua, src/apps/hall.lua   the Hall of Fame app
--   src/oak.lua, src/apps/oak.lua   the Oak's PC app
--   src/dex.lua, src/apps/pokedex.lua, src/apps/pokedex_view.lua   the Pokédex (the game's own taken over)
--   src/gts.lua, src/apps/gts.lua       the GTS: Wonder Trade and the Global Trade Station, its window
--   src/boxes.lua, src/apps/boxes.lua, src/apps/boxes_view.lua, src/apps/boxes_summary.lua   the Pokémon
--     model, the Boxes window and its summary
--   src/i18n.lua, lang/*.lua            the words, by language ; src/settings.lua the kept choices
--   src/wallpaper.lua                   the drawn wallpapers and the wallpapers/ folder's pictures
--   WoobPad: src/desktop.lua again (deps.device "pad"), from the START menu
--   src/notify.lua                      the notifications (R-Bay, the GTS): a list and banners
--   src/map3d/model.lua, render.lua, scene.lua, towns.lua   the region in 3D (from the game's Town
--                                       Map), its drawing, its window (the Map app), its towns' buildings
--   src/map3d/world.lua, cache.lua      the region built to scale from the game's maps; kept on disk
--   src/townmap.lua                     the full-screen host: the 3D Town Map, the PokéNav's apps
--   src/phone.lua, src/apps/phone.lua   the Phone: the PokéNav's Match Call / Trainer's Eyes contacts
--   src/condition.lua, src/apps/condition.lua   Condition: the contest conditions, Pokéblocks
--   src/pokenav.lua                     the PokéNav's Match Call / Trainer's Eyes and Condition: ours

local function loadSibling(mod, name)
  local source = mod:read(name)
  if not source then
    mod.log:error("%s is missing -- reinstall the mod", name)
    return nil
  end
  local chunk, err = load(source, "@" .. mod.path .. "/" .. name)
  if not chunk then
    mod.log:error("%s failed to compile (%s) -- reinstall the mod", name, tostring(err))
    return nil
  end
  local ok, result = pcall(chunk)
  if not ok then
    mod.log:error("%s errored while loading (%s) -- reinstall the mod", name, tostring(result))
    return nil
  end
  return result
end

-- a font file of this mod's (a path from mod.assets:path) as FileData, read once through mod:read and shared by every
-- size made from it; nil for anything else (the engine's own fonts: their path, as before). The one-argument
-- love.filesystem.newFileData is a call the mod sandbox has removed: it would log and land in the mod's report
local fontDatas = {}
local function fontData(mod, path)
  if type(path) ~= "string" then return nil end
  local d = fontDatas[path]
  if d == nil then
    d = false
    local rel = path:match("(assets/fonts/.+)$")
    local LF = love and love.filesystem
    if rel and LF and LF.newFileData and mod.assets and mod.assets:path(rel) == path then
      local okR, body = pcall(mod.read, mod, rel)
      if okR and type(body) == "string" then
        local ok, got = pcall(LF.newFileData, body, rel)
        if ok and got then d = got end
      end
    end
    fontDatas[path] = d
  end
  return d or nil
end

return function(mod)
  -- (the engine's mod API 3, the same events, hooks and records on every game: src/api3.lua)
  do
    local api3 = loadSibling(mod, "src/api3.lua")
    if api3 then pcall(api3, mod, require) end
  end
  -- (every game: a WOOBOS row in the OPTIONS menu, straight to this mod's options)
  local optionsRow = loadSibling(mod, "src/options_row.lua")
  if optionsRow then
    local ok, err = pcall(optionsRow, mod, require)
    if not ok then mod.log:warn("the options' WOOBOS row couldn't be added: %s", tostring(err)) end
    -- (kept: its api, which the modern OPTIONS screen tells to open our page in itself)
    optionsRow = ok and type(err) == "table" and err or nil
  end
  -- (Red / Blue / Yellow, Gold / Silver / Crystal: the Game Boy games' own wiring, src/gb/main.lua -- the
  -- same kit, desktop and windows over their own models and host)
  if mod.generation == 1 or mod.generation == 2 then
    local gb = loadSibling(mod, "src/gb/main.lua")
    if gb then return gb(mod, loadSibling, optionsRow, fontData) end
    return
  end
  -- (HeartGold, SoulSilver, Black, White: src/ds/main.lua, the same again over the DS games' host)
  if mod.generation == 4 or mod.generation == 5 then
    local ds = loadSibling(mod, "src/ds/main.lua")
    if ds then return ds(mod, loadSibling, fontData) end
    return
  end
  if mod.generation ~= nil and mod.generation ~= 3 then return end
  local makeKit, makeApps = loadSibling(mod, "src/ui_kit.lua"), loadSibling(mod, "src/apps.lua")
  local makeDesktop, makeShell = loadSibling(mod, "src/desktop.lua"), loadSibling(mod, "src/shell.lua")
  local makeInv, makeMb = loadSibling(mod, "src/inventory.lua"), loadSibling(mod, "src/mailbox.lua")
  local itemsWindow, mailWindow = loadSibling(mod, "src/apps/items.lua"), loadSibling(mod, "src/apps/mail.lua")
  local makeI18n, makeSettings = loadSibling(mod, "src/i18n.lua"), loadSibling(mod, "src/settings.lua")
  local makeWall, settingsWindow = loadSibling(mod, "src/wallpaper.lua"), loadSibling(mod, "src/apps/settings.lua")
  local makeBx, boxesWindow = loadSibling(mod, "src/boxes.lua"), loadSibling(mod, "src/apps/boxes.lua")
  local boxesView = loadSibling(mod, "src/apps/boxes_view.lua")
  local boxesSummary = loadSibling(mod, "src/apps/boxes_summary.lua")
  local summaryCtl = loadSibling(mod, "src/apps/summary_ctl.lua")
  local typeArt = loadSibling(mod, "src/apps/type_art.lua")
  local makeMenus, menusWindow = loadSibling(mod, "src/menus.lua"), loadSibling(mod, "src/apps/menus.lua")
  -- (an update's notice, once: src/notice.lua the list and when, src/apps/notice.lua the card)
  local makeNotice, noticeWindow = loadSibling(mod, "src/notice.lua"), loadSibling(mod, "src/apps/notice.lua")
  local makeParty, partyCtl = loadSibling(mod, "src/party.lua"), loadSibling(mod, "src/apps/party.lua")
  local partyView = loadSibling(mod, "src/apps/party_view.lua")
  local makeBagRules, bagCtl = loadSibling(mod, "src/bag_rules.lua"), loadSibling(mod, "src/apps/bag.lua")
  local bagView = loadSibling(mod, "src/apps/bag_view.lua")
  -- (the moments we stage: an evolution, a catch's page and its nickname -- src/scenes.lua the wraps)
  -- (kept in one table: this function is near Lua's 200 locals)
  local SC = { make = loadSibling(mod, "src/scenes.lua"), evolve = loadSibling(mod, "src/evolve.lua"),
               caught = loadSibling(mod, "src/caught.lua"), keyboard = loadSibling(mod, "src/keyboard.lua"),
               evolutionWindow = loadSibling(mod, "src/apps/evolution.lua"),
               caughtWindow = loadSibling(mod, "src/apps/caught.lua"), fx = loadSibling(mod, "src/apps/scene_fx.lua"),
               optScreen = loadSibling(mod, "src/options_screen.lua"), optWindow = loadSibling(mod, "src/apps/options.lua"),
               modsScreen = loadSibling(mod, "src/mods_screen.lua"),
               battleSounds = loadSibling(mod, "src/battle_sounds.lua"),
               controlsScreen = loadSibling(mod, "src/controls_screen.lua"),
               touchKeep = loadSibling(mod, "src/touchkeep.lua"), hintKeys = loadSibling(mod, "src/hint_keys.lua"), haptics = loadSibling(mod, "src/haptics.lua"),
               origin = loadSibling(mod, "src/origin.lua"), sfx = loadSibling(mod, "src/sfx.lua"), fieldCall = loadSibling(mod, "src/fieldcall.lua"),
               objectives = loadSibling(mod, "src/map3d/objectives.lua"),
               objectivesView = loadSibling(mod, "src/map3d/objectives_view.lua"),
               shopKind = loadSibling(mod, "src/map3d/shop_kind.lua"),
               trainerCard = loadSibling(mod, "src/trainercard.lua"),
               trainerCardWindow = loadSibling(mod, "src/apps/trainercard.lua"),
               battlePad = loadSibling(mod, "src/battlepad.lua"), battleView = loadSibling(mod, "src/apps/battlepad_view.lua"),
               battleWords = loadSibling(mod, "src/battle_words.lua"), classMark = loadSibling(mod, "src/class_mark.lua"), battleGimmicks = loadSibling(mod, "src/battle_gimmicks.lua"),
               battleShaders = loadSibling(mod, "src/battle_shaders.lua"),
               startPad = loadSibling(mod, "src/startpad.lua"), startView = loadSibling(mod, "src/apps/startpad_view.lua"),
               titleMenu = loadSibling(mod, "src/titlemenu.lua"), titleLogo = loadSibling(mod, "src/titlelogo.lua"), titleView = loadSibling(mod, "src/apps/titlemenu_view.lua"),
               titleShaders = loadSibling(mod, "src/title_shaders.lua"), titlePort = loadSibling(mod, "src/title_gen3.lua"),
               newGame = loadSibling(mod, "src/newgame.lua"), newGameView = loadSibling(mod, "src/apps/newgame_view.lua"), newGamePort = loadSibling(mod, "src/newgame_gen3.lua"),
               savePad = loadSibling(mod, "src/savepad.lua"), saveView = loadSibling(mod, "src/apps/savepad_view.lua"),
               dialogue = loadSibling(mod, "src/dialogue.lua"), dialogueView = loadSibling(mod, "src/apps/dialogue_view.lua"), counter = loadSibling(mod, "src/apps/counter_view.lua"), goods = loadSibling(mod, "src/goods.lua"),
               dialogueLooks = loadSibling(mod, "src/dialogue_looks.lua"), dialogueWho = loadSibling(mod, "src/dialogue_who.lua"), dialogueShaders = loadSibling(mod, "src/dialogue_shaders.lua"), grounds = loadSibling(mod, "src/ground_shaders.lua"), look = loadSibling(mod, "src/look.lua"),
               battleUi = loadSibling(mod, "src/battleui.lua"), battleUiView = loadSibling(mod, "src/apps/battleui_view.lua"),
               battleUiShaders = loadSibling(mod, "src/battleui_shaders.lua"),
               lastBall = loadSibling(mod, "src/lastball.lua"), lastPort = loadSibling(mod, "src/lastball_gen3.lua"),
               lastView = loadSibling(mod, "src/apps/lastball_view.lua") }
  local Arrange = loadSibling(mod, "src/arrange.lua")
  local makeMart, martWindow = loadSibling(mod, "src/mart.lua"), loadSibling(mod, "src/apps/mart.lua")
  -- the real shops: every shop counter opens the Mart full screen (src/realshop.lua; src/shop.lua the
  -- counter's model, src/shop_themes.lua its look)
  local makeRealShop, makeShop = loadSibling(mod, "src/realshop.lua"), loadSibling(mod, "src/shop.lua")
  local ShopThemes = loadSibling(mod, "src/shop_themes.lua")
  local makeAuction, auctionWindow = loadSibling(mod, "src/auction.lua"), loadSibling(mod, "src/apps/auction.lua")
  local makeSlots, slotsWindow = loadSibling(mod, "src/slots.lua"), loadSibling(mod, "src/apps/slots.lua")
  local makePcGames, pcGamesWindow = loadSibling(mod, "src/pcgames.lua"), loadSibling(mod, "src/apps/pcgames.lua")
  local makeGts, gtsWindow = loadSibling(mod, "src/gts.lua"), loadSibling(mod, "src/apps/gts.lua")
  local makeNotify = loadSibling(mod, "src/notify.lua")
  local makeBank, bankWindow = loadSibling(mod, "src/bank.lua"), loadSibling(mod, "src/apps/bank.lua")
  local makeJournal = loadSibling(mod, "src/journal.lua")
  local makeErrands, errandsWindow = loadSibling(mod, "src/errands.lua"), loadSibling(mod, "src/apps/errands.lua")
  local makeSwarm = loadSibling(mod, "src/swarm.lua")
  local makeNews, newsWindow = loadSibling(mod, "src/news.lua"), loadSibling(mod, "src/apps/news.lua")
  local makeStory = loadSibling(mod, "src/story.lua")
  local makeChallenges, challengesWindow = loadSibling(mod, "src/challenges.lua"), loadSibling(mod, "src/apps/challenges.lua")
  local makeNotes, makeFrost = loadSibling(mod, "src/notes.lua"), loadSibling(mod, "src/frost.lua")
  local Icons = loadSibling(mod, "src/icons.lua")
  local storeWindow = loadSibling(mod, "src/apps/appstore.lua")
  local makeGear, makeGearPanel = loadSibling(mod, "src/kanto_gear.lua"), loadSibling(mod, "src/gear_panel.lua")
  local makeMapModel, makeMapRender = loadSibling(mod, "src/map3d/model.lua"), loadSibling(mod, "src/map3d/render.lua")
  local mapScene, makeTownMap = loadSibling(mod, "src/map3d/scene.lua"), loadSibling(mod, "src/townmap.lua")
  local makeTowns, makeWorld = loadSibling(mod, "src/map3d/towns.lua"), loadSibling(mod, "src/map3d/world.lua")
  local makeMapCache = loadSibling(mod, "src/map3d/cache.lua")
  -- the map's GPS (a waypoint's walk, the field's arrow) and its markers
  local makeGpsGraph, makeGpsRoute = loadSibling(mod, "src/gps/graph.lua"), loadSibling(mod, "src/gps/route.lua")
  local makeGpsArrow, makeMarks = loadSibling(mod, "src/gps/arrow.lua"), loadSibling(mod, "src/marks.lua")
  local makeGpsReader = loadSibling(mod, "src/gps/read3.lua")
  local makePhone, phoneWindow = loadSibling(mod, "src/phone.lua"), loadSibling(mod, "src/apps/phone.lua")
  local makeCondition, conditionWindow = loadSibling(mod, "src/condition.lua"), loadSibling(mod, "src/apps/condition.lua")
  local makeRibbons, ribbonsWindow = loadSibling(mod, "src/ribbons.lua"), loadSibling(mod, "src/apps/ribbons.lua")
  local makeHall, hallWindow = loadSibling(mod, "src/hall.lua"), loadSibling(mod, "src/apps/hall.lua")
  local makeOak, oakWindow = loadSibling(mod, "src/oak.lua"), loadSibling(mod, "src/apps/oak.lua")
  local makeDex, dexWindow = loadSibling(mod, "src/dex.lua"), loadSibling(mod, "src/apps/pokedex.lua")
  local dexView = loadSibling(mod, "src/apps/pokedex_view.lua")
  local makeSpawnArea = loadSibling(mod, "src/spawn_area.lua")
  local makeDecorate, decorateWindow = loadSibling(mod, "src/decorate.lua"), loadSibling(mod, "src/apps/decorate.lua")
  local makePokenav = loadSibling(mod, "src/pokenav.lua")
  -- the Pokémon Center: the healing machine's monitor over the field (src/healmon.lua) and what it asks of the
  -- game (src/pokecenter.lua)
  local makePokecenter, makeHealmon = loadSibling(mod, "src/pokecenter.lua"), loadSibling(mod, "src/healmon.lua")
  local makeSizeArt = loadSibling(mod, "src/size_art.lua")
  local stallView = loadSibling(mod, "src/apps/stall_view.lua")
  if not (makeKit and makeApps and makeDesktop and makeShell) then return end

  local function warn(fmt, ...) mod.log:warn(fmt, ...) end
  -- the words (lang/*.lua) and the Settings app's kept choices (mod.cache: the installation's)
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
  -- (each modern menu's own option, under Modern Menus)
  local MENU_OPTION = { bag = "menuBag", party = "menuParty", summary = "menuSummary", evolution = "menuEvolution",
                        catch = "menuCatch" }
  local version = "0.1.0"
  pcall(function()
    local m = mod.manifest
    if type(m) == "table" and m.version then version = tostring(m.version) end
  end)

  local Sh
  -- engine modules, kept: the mod's require checks every call, and the desktop asks each frame
  local engineMods = {}
  local function engine(name)
    local m = engineMods[name]
    if m ~= nil then return m or nil end
    local ok
    ok, m = pcall(require, name)
    m = ok and type(m) == "table" and m or false
    engineMods[name] = m
    return m or nil
  end
  if T then T.strings = function() return engine("src.core.Strings") end end
  -- (the typeface: Inter, or the one Settings > Display chose while it has the language's letters; src/typefaces.lua)
  local Tf = loadSibling(mod, "src/typefaces.lua")
  Tf = type(Tf) == "function" and Tf({
    path = function(rel) return mod.assets:path(rel) end,
    fontData = function(path) return fontData(mod, path) end,
    setting = function(key, default) if Settings then return Settings.get(key, default) end return default end,
    save = function(key, v) if Settings then Settings.set(key, v) end end,
    code = function() return T and T.code() or "en" end,
    raw = function(code) return T and T.raw(code) end,
    log = warn,
  }) or nil
  local Kit = makeKit({
    fontData = function(path) return fontData(mod, path) end,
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
    -- (what the face can't draw: Inter's (another face's arrows and such), then the engine's own Plain Pixel (kana and
    -- CJK for Japanese), as its launcher does it, at the font's own size: snapped to Plain Pixel's 15 px grid, kana
    -- came out half the size of the words around them)
    fallback = function(font, px, exact, bold) if Tf then Tf.fallback(font, px, exact, bold) end end,
  })
  -- (a screen moving over another is frosted glass over it: the kit's own frost, apart from the desktops')
  if Kit.setMoveFrost and makeFrost then Kit.setMoveFrost(makeFrost({ log = function(...) mod.log:warn(...) end })) end
  local function gameId() return Sh and Sh.gameId() or "" end
  local function frlg()
    local g = gameId()
    return g == "firered" or g == "leafgreen"
  end
  local function session()
    local Runtime = engine("src.core.game3.runtime")
    return Runtime and Runtime.getSession and Runtime.getSession() or nil
  end
  -- the game's own item icon (24 px art), `size` units square at x, y (units), alpha `a`; FireRed / LeafGreen's
  -- images kept here (the engine's lookup makes garbage every call)
  local frlgIcons, rseSheet, rseQuads = {}, nil, {}
  -- an item the game has no picture for (another mod's: WoobDex's Exp. Candies, Dynamax Candy,
  -- Max Mushrooms ...): the Bag's own drawItemIcon, which such a mod wraps to draw its items,
  -- painted once into a 24 px canvas and kept (false: nobody drew it)
  local modIcons = {}
  local function modIcon(id, rse)
    local got = modIcons[id]
    if got ~= nil then return got end
    got = false
    local G = love and love.graphics
    local Chrome = engine(rse and "src.ui.game3.rse.bag_chrome" or "src.ui.game3.bag_chrome")
    local okC, canvas = pcall(G and G.newCanvas or error, 24, 24, { dpiscale = 1 })   -- (its pixels are read)
    if okC and canvas and Chrome and Chrome.drawItemIcon then
      G.push("all")
      local ok, drawn = pcall(function()
        G.setCanvas(canvas)
        G.origin()
        G.setScissor()
        G.clear(0, 0, 0, 0)
        if rse then
          Chrome.drawItemIcon(id, 0, 0)
          return true
        end
        return Chrome.drawItemIcon(id, 0, 0, 1)
      end)
      G.pop()
      Kit.rescissor()
      local okD, data = false, nil
      if ok and drawn then okD, data = pcall(canvas.newImageData, canvas) end
      if okD and data then
        for py = 0, 23 do
          for px = 0, 23 do
            local _, _, _, alpha = data:getPixel(px, py)
            if alpha > 0 then got = canvas break end
          end
          if got then break end
        end
      end
      if got then pcall(canvas.setFilter, canvas, "nearest", "nearest") end
    end
    modIcons[id] = got
    return got
  end
  local function itemIcon(id, x, y, size, a)
    local G = Kit.graphics()
    local k = size * Kit.sc / 24
    if frlg() then
      local img = frlgIcons[id]
      if img == nil then
        local Chrome = engine("src.ui.game3.bag_chrome")
        local ok, got = pcall(Chrome and Chrome.iconImage or error, id)
        img = ok and got or false
        if not img then img = modIcon(id, false) end
        frlgIcons[id] = img
      end
      if img then
        G.setColor(1, 1, 1, a or 1)
        G.draw(img, Kit.X(x), Kit.Y(y), 0, k, k)
        return true
      end
      return false
    end
    -- (Ruby / Sapphire / Emerald: one sheet of 24 px icons, by item id; its quads kept here)
    if rseSheet == nil then
      local Chrome, SceneKit = engine("src.ui.game3.rse.bag_chrome"), engine("src.ui.game3.rse.scene_kit")
      local ok, m = pcall(Chrome and Chrome.manifest or error)
      local icons = ok and m and m.icons
      local img = icons and SceneKit and SceneKit.rgbaImage(icons.rgba, icons.w, icons.h)
      rseSheet = img and { img = img, count = icons.count, w = icons.w, h = icons.h } or false
    end
    if not rseSheet then return false end
    -- (an item by name -- another mod's own, Diamond Digging's MINING_TOOLS -- isn't on the sheet: the mod's art)
    local n = tonumber(id) or -1
    if n < 0 or n >= rseSheet.count then
      local img = modIcon(id, true)
      if img then
        G.setColor(1, 1, 1, a or 1)
        G.draw(img, Kit.X(x), Kit.Y(y), 0, k, k)
        return true
      end
      n = tonumber(id) and rseSheet.count - 1 or 0
    end
    local q = rseQuads[n]
    if not q then
      q = love.graphics.newQuad(0, n * 24, 24, 24, rseSheet.w, rseSheet.h)
      rseQuads[n] = q
    end
    G.setColor(1, 1, 1, a or 1)
    G.draw(rseSheet.img, q, Kit.X(x), Kit.Y(y), 0, k, k)
    return true
  end
  -- a Pokémon's menu icon, `size` units square: frame 0 / 1, tinted r, g, b, a (white by default; the
  -- Pokédex's unseen are dark) (kept per species: the engine's lookup makes garbage every call; a species
  -- without one is remembered too, and answered false: a caller may draw its picture instead)
  local iconFor = {}
  local function monIcon(species, x, y, size, frame, r, g, b, a)
    local e = iconFor[species]
    if e == nil then
      local P = engine("src.core.game3.pokemon")
      local ok, got = pcall(P and P.icon or error, species)
      Kit.rescissor()
      e = ok and type(got) == "table" and got.image and got.quads and got or false
      iconFor[species] = e
    end
    if not e then return false end
    local q = e.quads[frame or 0] or e.quads[0]
    local G = Kit.graphics()
    G.setColor(r or 1, g or 1, b or 1, a or 1)
    G.draw(e.image, q, Kit.X(x), Kit.Y(y), 0, size * Kit.sc / e.w, size * Kit.sc / e.h)
    return true
  end
  -- a Pokémon's own menu icon (eggs, forms), `size` units square, frame 0 / 1, alpha a (kept per
  -- Pokémon: the engine's lookup builds names)
  local iconOf = setmetatable({}, { __mode = "k" })
  local function monIconOf(mon, x, y, size, frame, a)
    local e = iconOf[mon]
    if e == nil then
      local P = engine("src.core.game3.pokemon")
      local ok, got = pcall(P and P.monIcon or error, mon)
      Kit.rescissor()
      e = ok and type(got) == "table" and got.image and got.quads and got or false
      iconOf[mon] = e
    end
    if not e then return false end
    local q = e.quads[frame or 0] or e.quads[0]
    if not q then return end
    local G = Kit.graphics()
    G.setColor(1, 1, 1, a or 1)
    G.draw(e.image, q, Kit.X(x), Kit.Y(y), 0, size * Kit.sc / e.w, size * Kit.sc / (e.h or e.w))
  end
  -- a box's wallpaper, the game's own picture covering x, y, w, h (units) -> true when drawn. The
  -- picture (160 x 144) is the box-name banner over the framed panel the Pokémon sit on: inside
  -- the panel's frame only (our header has the name, our bezel is the frame), a quad kept per picture
  local PANEL = { 8 / 160, 32 / 144, 142 / 160, 104 / 144 }
  local panels = setmetatable({}, { __mode = "k" })
  local function boxWall(id, x, y, w, h)
    local Chrome = engine("src.ui.game3.pc_chrome")
    if not Chrome then return false end
    local ok = pcall(Chrome.ensure)
    local img = ok and Chrome._wallpapers and Chrome._wallpapers[tonumber(id) or 1]
    if not img then return false end
    local G = Kit.graphics()
    local q = panels[img]
    if not q then
      local iw, ih = img:getDimensions()
      q = { quad = love.graphics.newQuad(PANEL[1] * iw, PANEL[2] * ih, PANEL[3] * iw, PANEL[4] * ih, iw, ih),
            w = PANEL[3] * iw, h = PANEL[4] * ih }
      panels[img] = q
    end
    local px, py, pw, ph = Kit.X(x), Kit.Y(y), w * Kit.sc, h * Kit.sc
    local k = math.max(pw / q.w, ph / q.h)
    local sx, sy, sw, sh = G.getScissor()
    G.intersectScissor(math.floor(px), math.floor(py), math.ceil(pw), math.ceil(ph))
    G.setColor(1, 1, 1, 1)
    G.draw(img, q.quad, px + (pw - q.w * k) / 2, py + (ph - q.h * k) / 2, 0, k, k)
    if sx then G.setScissor(sx, sy, sw, sh) else G.setScissor() end
    return true
  end
  local function boxWallCount()
    local Chrome = engine("src.ui.game3.pc_chrome")
    local ok, names = pcall(function()
      Chrome.ensure()
      return Chrome.wallpaperNames()
    end)
    return ok and type(names) == "table" and #names > 0 and #names or 16
  end
  -- a species' front picture (64 px), `size` units square at x, y -> true when drawn (kept per
  -- species); with `mon`, that Pokémon's own (shiny when it is; kept per Pokémon)
  local pics = {}
  local picOf = setmetatable({}, { __mode = "k" })
  local function monPic(species, x, y, size, a, mon)
    local pic
    if type(mon) == "table" then
      pic = picOf[mon]
      if pic == nil then
        local P = engine("src.core.game3.pokemon")
        local ok, got = pcall(P and P.monFrontPic or error, mon, nil, "box")
        Kit.rescissor()
        pic = ok and type(got) == "table" and got.image and got or false
        picOf[mon] = pic
      end
    else
      pic = pics[species]
    end
    if pic == nil then
      local P = engine("src.core.game3.pokemon")
      -- (a species, not a Pokémon: told it isn't shiny, else no personality and no OT ID read as
      -- the shiny one; the listing's Pokémon is made later with its own)
      local ok, got = pcall(P and P.monFrontPic or error, { species = species, isShiny = false }, nil, "box")
      Kit.rescissor()
      pic = ok and type(got) == "table" and got.image and got or false
      pics[species] = pic
    end
    if not pic then return false end
    local G = Kit.graphics()
    local k = size * Kit.sc / (pic.w or 64)
    G.setColor(1, 1, 1, a or 1)
    G.draw(pic.image, Kit.X(x), Kit.Y(y), 0, k, k)
    return true
  end
  -- (a Pokémon changed -- it evolved, an egg hatched: its icon and picture made again)
  local function forgetMon(mon)
    if type(mon) ~= "table" then return end
    iconOf[mon], picOf[mon] = nil, nil
  end
  local function itemName(id)
    local I = engine("src.core.game3.items_data")
    local ok, name = pcall(I and I.displayName or error, id)
    return ok and name and (T and T.titled or tostring)(name) or tostring(id)
  end
  local Wall = makeWall and makeWall({
    gameId = gameId,
    list = function(dir) return mod:list(dir) end,
    image = function(path) return mod.assets:image(path) end,
    log = warn,
  })
  local function wallpaper() return Settings and Settings.get("wallpaper", "classic") or "classic" end
  -- (a picture of the player's: "fill" covers the screen, cropped; "stretch" shows all of it)
  local function wallpaperFit() return Settings and Settings.get("wallpaperFit", "fill") or "fill" end
  local env = {
    K = Kit, session = session, now = function() return love and love.timer and love.timer.getTime() or 0 end,
    -- (a sound that means something is felt too: src/haptics.lua; haptic(kind) is the rest)
    se = function(name, alt)
      if Sh then Sh.se(name, alt) end
      if SC.hp then SC.hp.sound(name) end
    end,
    haptic = function(kind) if SC.hp then SC.hp.play(kind) end end,
    itemIcon = itemIcon, monIcon = monIcon,
    prewarm = function(names, priority) if Sh then Sh.prewarm(names, priority) end end,
    inv = makeInv and makeInv(engine, { titled = T and T.titled, told = T and T.told }), mb = makeMb and makeMb(engine, { T = T }), bx = makeBx and makeBx(engine, { titled = T and T.titled, told = T and T.told, placeWord = T and T.place }),
    mart = makeMart and makeMart(engine, { save = mod.save, told = T and T.told }),
    monIconOf = monIconOf, monPic = monPic, forgetMon = forgetMon, log = warn, boxWall = boxWall, boxWallCount = boxWallCount, itemName = itemName,
    T = T, wall = Wall, gameId = gameId, wallpaper = wallpaper,
    language = function() return T and T.code() or "en" end,
    setLanguage = function(code)
      if T and T.set(code) and Settings then Settings.set("language", code) end
      -- (a typeface without the language's letters: Inter while it's chosen)
      if Tf and Tf.refresh() then Kit.resetFaces() end
    end,
    -- (Settings > Display > Typeface: the faces offered for the language, and their names)
    typefaces = function() return Tf and Tf.choices() or nil end,
    typefaceNames = Tf and Tf.names or nil,
    -- (Settings > Display > Light Strip: the PC's strips' colours)
    lightColors = loadSibling(mod, "src/light_colors.lua"),
    setWallpaper = function(id) if Settings then Settings.set("wallpaper", id) end end,
    wallpaperFit = wallpaperFit,
    setWallpaperFit = function(fit) if Settings then Settings.set("wallpaperFit", fit) end end,
    -- (the Settings app's switches: WoobPad's START row, the notifications' banners)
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
      -- (the title, no save loaded: the options are the game's own, as the engine's MODS screen has it)
      if not (game.save and game.save.options) and type(game.options) == "table" then
        game = setmetatable({ save = { options = game.options } }, { __index = game })
      end
      local ok, err = pcall(function() MS.new(game):setOption(mod.id or "woob_os", key, v) end)
      if not ok then mod.log:warn("the option %s couldn't be set: %s", tostring(key), tostring(err)) end
      if ok and key == "buttonHints" then SC.hintMode = v end
      return ok
    end,
  }
  -- (the Mart names a TM with its move as the Bag and the Items window do: the item model's name)
  if env.mart and env.inv then env.mart.nameOf = env.inv.nameOf end
  if SC.haptics then
    SC.hp = SC.haptics(engine, { gen = 3, now = env.now, on = function() return option("haptics", true) ~= false end,
      device = function()
        if env.hintKeys then return (env.hintKeys.now()) end
        return "keys"
      end,
      game = function() return Sh and Sh.game and Sh.game() or nil end })
    env.haptics = SC.hp
  end
  -- (the menus' own sounds, as loud as the game's SFX VOL)
  if SC.sfx then
    SC.ui = SC.sfx({ engine = engine, now = env.now, on = function() return option("uiSounds", true) ~= false end,
      read = function(path) return mod:read(path) end,
      volume = function()
        local A = engine("src.core.game3.audio")
        return A and A._sfxVolume or 1
      end })
    env.sfx = SC.ui
  end
  -- the notifications: pushed by the models below, made once the apps are (Nt set further down);
  -- quiet (the list only) while the player is looking at that app already
  local Nt, Desktop, Watch
  local function looking(id)
    local w = Desktop and Desktop.isOpen() and Desktop.state()
    if w and w.winApp and w.winApp.id == id then return true end
    local ws = Watch and Watch.isOpen() and Watch.state()
    if ws and ws.winApp and ws.winApp.id == id then return true end
    return Sh ~= nil and Sh.showing(id)
  end
  -- (which app a kind of notification belongs to; R-Bay's are the rest)
  local NOTIFY_APP = { gts = "gts", bank = "bank", challenge = "challenges", errand = "errands",
                       swarm = "news", story = "news", gps = "map", cageSoon = "slots", cageGone = "slots" }
  local function notify(kind, data, quiet)
    if not Nt then return end
    local app = NOTIFY_APP[kind] or "auction"
    Nt.push(kind, data, quiet or looking(app))
  end
  -- R-Bay's market: this save's seed (its playthrough), the device's clock, WoobleDex's species
  if makeAuction then
    SC.origin = SC.origin and SC.origin(engine) or nil
    env.auction = makeAuction(engine, {
      titled = T and T.titled, origin = SC.origin,
      save = mod.save,
      now = os.time,
      seed = function(s)
        local id = s and s.meta and s.meta.playthroughId
        if type(id) == "string" and id ~= "" then
          local h = 0
          for i = 1, #id do h = (h * 131 + id:byte(i)) % 2147483647 end
          return h
        end
        return (tonumber(s and s.trainerId) or 0) * 65536 + (tonumber(s and s.secretId) or 0) + 1
      end,
      dex = function() return mod.find("national_dex_gen3") end,
      badges = function(s) return env.mart and env.mart.badges(s) or 0 end,
      notify = notify,
      -- (the ending-soon alert: Settings > WoobPad, 5 / 10 / 15 / 30 minutes before the end)
      soon = function() return (tonumber(Settings and Settings.get("soonMinutes", 10)) or 10) * 60 end,
    })
  end
  -- Rocket Slots: its tickets kept in the save; a Pokémon prize's level from the badges
  if makeSlots then
    env.slots = makeSlots(engine, {
      save = mod.save, T = T, gameId = gameId, origin = SC.origin,
      badges = function(s) return env.mart and env.mart.badges(s) or 0 end,
      -- (the limited prizes: the playthrough's seed, the local day, the game's own ids and flags)
      seed = function(s) return env.auction and env.auction.seedOf and env.auction.seedOf(s) or 1 end,
      day = function(t) return env.journal and env.journal.day(t) or math.floor(t / 86400) end,
      untilNext = function(t)
        local lt = env.journal and env.journal.localTime(t) or t
        return 86400 - lt % 86400
      end,
      const = function(kind, name)
        local Constants = engine("src.core.game3.constants")
        local C = Constants and Constants.of(gameId())
        return C and C:id(kind, name)
      end,
      flag = function(name)
        local R = engine("src.core.game3.rse.init")
        return R and R.flag(name, session()) or false
      end,
      setFlag = function(name, on)
        local R = engine("src.core.game3.rse.init")
        if R then R.setFlag(name, on, session()) end
      end,
      -- (a mod's newer move by its name: WoobleDex's, for Ash-Greninja's)
      moveNum = function(name)
        local G3 = engine("src.mods.Gen3Compat")
        return G3 and G3.moveId and tonumber(G3.moveId(name)) or nil
      end,
      battleBond = function()
        local nd = mod.find("national_dex_gen3")
        local ab = nd and type(nd.exports) == "table" and nd.exports.abilities
        return type(ab) == "table" and ab.giveBattleBond or nil
      end,
    })
  end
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
    env.casino = (loadSibling(mod, "src/casino.lua") or function() end)(engine, {
      save = mod.save, slots = env.slots, pmd = env.pmdData, load = function(path) return loadSibling(mod, path) end,
      log = function(...) mod.log:warn(...) end, titled = T and T.titled,
    })
    env.casinoGames = { slots = slotsWindow }
    for _, id in ipairs({ "roulette", "blackjack", "holdem", "race", "fight", "prizes" }) do
      env.casinoGames[id] = loadSibling(mod, "src/apps/casino_" .. id .. ".lua")
    end
    env.casinoWindow = env.casino and env.casinoKit and env.casinoLobby and loadSibling(mod, "src/apps/casino.lua") or nil
  end
  -- (what the player has, party and boxes: R-Bay's and the GTS's mark, src/owned.lua)
  if env.bx then
    env.owned = (loadSibling(mod, "src/owned.lua") or function() end)({ bx = env.bx, now = env.now,
      isEgg = function(mon)
        local P = engine("src.core.game3.pokemon")
        local ok, yes = pcall(P and P.isEgg or error, mon)
        return ok and yes == true or mon.isEgg == true
      end })
  end
  -- the GTS: strangers' Pokémon (R-Bay's species and tiers), the deposit kept in the save
  if makeGts and env.auction and env.bx then
    env.gts = makeGts(engine, {
      titled = T and T.titled,
      save = mod.save,
      now = os.time,
      seed = function(s) return env.auction and env.auction.seedOf and env.auction.seedOf(s) or 1 end,
      pools = env.auction.pools, tierOf = env.auction.tierOf, minLevel = env.auction.minLevel,
      frlg = frlg, bx = env.bx, notify = notify, origin = SC.origin, shinyPersonality = env.auction.shinyPersonality,
    })
  end
  -- the Casino's Cage: R-Chips for cash, valuables and pawned Pokémon (src/cage.lua; a pawn's worth is R-Bay's)
  if env.casino and env.gts and env.mart and env.bx then
    env.cage = (loadSibling(mod, "src/cage.lua") or function() end)({
      casino = env.casino, gts = env.gts, mart = env.mart, bx = env.bx, gen = 3, notify = notify, now = os.time,
      value = function(mon)
        local sp = tonumber(mon.species or mon.speciesId)
        local okS, shiny = pcall(env.bx.shiny, mon)
        return env.auction.valueOf(sp, mon.ivs, okS and shiny == true)
      end,
      itemId = function(name)
        local Constants = engine("src.core.game3.constants")
        local C = Constants and Constants.of(gameId())
        local ok, id = pcall(C and C.id or error, C, "items", name)
        return ok and tonumber(id) or nil
      end,
    })
    env.casinoGames.cage = loadSibling(mod, "src/apps/casino_cage.lua")
  end
  -- the Casino's Dojo (off the Prize Vault): a party Pokémon's EVs trained for R-Chips, Hitmonchan the sensei
  if env.casino and env.bx and env.casinoGames then
    env.dojo = (loadSibling(mod, "src/dojo.lua") or function() end)({
      casino = env.casino, gen = 3, bx = env.bx, pokemon = function() return engine("src.core.game3.pokemon") end,
    })
    env.casinoGames.dojo = env.dojo and loadSibling(mod, "src/apps/casino_dojo.lua") or nil
  end
  -- the Bank: money kept beside the wallet; what the wallet can't hold goes there (the engine's
  -- Prize.apply, which every gain goes through, wrapped once per process: impl swapped per instance)
  if makeBank then
    env.bank = makeBank(engine, { save = mod.save, now = os.time, notify = notify, commas = T and T.commas })
    local Prize = engine("src.core.game3.battle.prize")
    if Prize and Prize.apply then
      local w = rawget(Prize, "__woobOs")
      if not w then
        w = { orig = Prize.apply }
        Prize.__woobOs = w
        Prize.apply = function(s, amount, ...)
          if w.impl then return w.impl(w.orig, s, amount, ...) end
          return w.orig(s, amount, ...)
        end
      end
      local bank = env.bank
      w.impl = function(orig, s, amount, ...)
        local gained, total = orig(s, amount, ...)
        local over = math.max(0, math.floor(tonumber(amount) or 0)) - (tonumber(gained) or 0)
        if s and over > 0 then
          local ok, banked = pcall(bank.overflow, s, over)
          -- (what the bank took counts as gained: the player has it)
          if ok and tonumber(banked) then gained = (tonumber(gained) or 0) + banked end
        end
        return gained, total
      end
    end
  end
  -- the daily swarm (a species all over one route; Settings: swarms) and the journal (what the player does,
  -- from the engine's events), the week's Challenges counted from it
  if makeSwarm then
    env.swarm = makeSwarm(engine, {
      now = os.time, session = session,
      seed = function(s) return env.auction and env.auction.seedOf and env.auction.seedOf(s) or 1 end,
      day = function(t) return env.journal and env.journal.day(t) or math.floor(t / 86400) end,
      badges = function(s) return env.mart and env.mart.badges(s) or 0 end,
      idOf = function(sp)
        local P = engine("src.core.game3.pokemon")
        return P and P.keyName and P.keyName(sp) or tostring(sp)
      end,
      -- (the Desktop and WoobPad both off: no swarm either -- the News that tells of it is one of their apps)
      on = function() return env.screenOn() and (not Settings or Settings.get("swarms", true) ~= false) end,
    })
  end
  if makeJournal then
    -- (a Gym Leader: the game's own class, its number asked once per game)
    local leaderCls, leaderFor = nil, nil
    env.journal = makeJournal(engine, {
      save = mod.save, now = os.time, session = session,
      badges = function(s) return env.mart and env.mart.badges(s) or 0 end,
      swarm = function() return env.swarm and env.swarm.species() or nil end,
      -- (a legendary or mythical Pokemon, by R-Bay's tiers: its battle is followed for the News)
      legend = function(sp)
        local tier = env.auction and env.auction.tierOf(sp)
        return tier == "legendary" or tier == "mythical"
      end,
      leader = function(cls)
        local g = gameId()
        if leaderFor ~= g then
          leaderFor, leaderCls = g, false
          local Constants = engine("src.core.game3.constants")
          local okC, C = pcall(Constants and Constants.of or error, g)
          if okC and C then
            local okI, id = pcall(C.id, C, "trainer_classes", "TRAINER_CLASS_LEADER")
            if okI and tonumber(id) then leaderCls = tonumber(id) end
          end
        end
        return leaderCls ~= false and cls ~= nil and cls == leaderCls
      end,
    })
  end
  -- (a type's name in WoobOS's words, "type.<id>"; else the game's own, shortened as it keeps them)
  env.typeName = function(id)
    local key = "type." .. tostring(id)
    if T and T.has and T.has(key) then return T(key) end
    local Types = engine("src.core.game3.battle.types")
    local ok, name = pcall(Types and Types.name or error, id)
    if not (ok and type(name) == "string" and name ~= "") then return tostring(id) end
    return name:sub(1, 1) .. name:sub(2):lower()
  end
  if makeChallenges and env.journal then
    env.challenges = makeChallenges(engine, {
      save = mod.save, now = os.time, journal = env.journal, T = T, notify = notify,
      seed = function(s) return env.auction and env.auction.seedOf and env.auction.seedOf(s) or 1 end,
      badges = function(s) return env.mart and env.mart.badges(s) or 0 end,
      frlg = frlg, itemName = env.itemName, typeName = env.typeName,
      swarmOn = function() return env.swarm ~= nil and env.swarm.on() end,
    })
  end
  -- Errands: teams sent out on jobs in real time, held in the save while they're out
  if makeErrands and env.bx then
    env.errands = makeErrands(engine, {
      save = mod.save, now = os.time, bx = env.bx, T = T, notify = notify,
      seed = function(s) return env.auction and env.auction.seedOf and env.auction.seedOf(s) or 1 end,
      badges = function(s) return env.mart and env.mart.badges(s) or 0 end,
    })
  end
  -- the News: the day's stories, the WoobOS News anchor reading them
  local titled = T and T.titled or tostring
  -- (a map's name, the save menu's way: a session that's only that map)
  local function placeName(mapId)
    local SaveMenu = engine("src.ui.game3.save_menu")
    local s = session() or {}
    local probe = setmetatable({ map = mapId, mapName = "", regionMapSectionId = false, mapSec = false },
      { __index = s })
    local ok, n = pcall(SaveMenu and SaveMenu.locationName or error, probe)
    -- (PALLET TOWN is also what a map with no section reads as: believed only for Pallet's own maps)
    if ok and type(n) == "string" and n ~= ""
       and (n ~= "PALLET TOWN" or tostring(mapId):upper():find("PALLET", 1, true)) then return T and T.place(n) or titled(n) end
    return titled((tostring(mapId or "?"):gsub("^%u%u_", ""):gsub("_", " ")))
  end
  -- the Mart's clerk: the game's own overworld sprite (FireRed / LeafGreen's clerk, Ruby / Sapphire /
  -- Emerald's Mart employee). His graphics id is kept per game; the sprite is asked of OwSprites.getDraw
  -- each time, as the field does (a table lookup once loaded), so a mod's sprite set (Facets) is his too,
  -- and a set chosen later shows at once; until it loads, asked once a second at most
  local clerkId, clerkFor, clerkTry, clerkMiss = nil, nil, -10, nil
  env.clerk = function()
    local g = gameId()
    local Ow = engine("src.core.game3.ow_sprites")
    if not (Ow and Ow.getDraw) then return nil end
    if clerkFor ~= g then
      local t = env.now()
      if t - clerkTry < 1 then return nil end
      clerkTry = t
      local Constants = engine("src.core.game3.constants")
      if not Constants then return nil end
      local okC, C = pcall(Constants.of, g)
      if not (okC and C) then return nil end
      local okI, id = pcall(C.id, C, "event_objects", "OBJ_EVENT_GFX_CLERK")
      if not (okI and id) then okI, id = pcall(C.id, C, "event_objects", "OBJ_EVENT_GFX_MART_EMPLOYEE") end
      if not (okI and id) then return nil end
      clerkId, clerkFor = id, g
    end
    local t = env.now()
    if clerkMiss and t - clerkMiss < 1 then return nil end
    local okS, spr = pcall(Ow.getDraw, clerkId)
    if okS and type(spr) == "table" and spr.image and spr.quads then
      clerkMiss = nil
      return spr
    end
    clerkMiss = t
    return nil
  end
  -- the News's anchor: a sheet per mood (assets/newscaster.png her everyday read, newscaster-cheer.png,
  -- newscaster-shock.png), square frames side by side (0 at rest), each loaded the first time it's
  -- asked for, for whole-pixel scaling, its frames cut with it; `foot` = the empty rows under every
  -- frame (the bust is drawn that much lower, to meet the shot's edge). env.anchor(mood): nil for a
  -- mood with no sheet (the window falls back on the everyday one)
  local ANCHOR = { talk = "assets/newscaster.png", cheer = "assets/newscaster-cheer.png",
                   shock = "assets/newscaster-shock.png" }
  local anchorArt = {}
  env.anchor = function(mood)
    local key = mood or "talk"
    local path = ANCHOR[key]
    if not path then return nil end
    if anchorArt[key] == nil then
      anchorArt[key] = false
      local LG, LI = love and love.graphics, love and love.image
      local ok, img = pcall(mod.assets.image, mod.assets, path)
      if ok and img and LG and LG.newQuad then
        pcall(img.setFilter, img, "nearest", "nearest")
        local iw, ih = img:getDimensions()
        local n, quads = math.max(1, math.floor(iw / ih)), {}
        for i = 0, n - 1 do quads[i] = LG.newQuad(i * ih, 0, ih, ih, iw, ih) end
        local foot = 0
        local okP, full = pcall(mod.assets.path, mod.assets, path)
        local okD, data = false, nil
        if okP and LI and LI.newImageData then okD, data = pcall(LI.newImageData, full) end
        if okD and data then
          for y = ih - 1, 0, -1 do
            local empty = true
            for x = 0, iw - 1 do
              local _, _, _, a = data:getPixel(x, y)
              if a > 0 then
                empty = false
                break
              end
            end
            if not empty then break end
            foot = foot + 1
          end
          pcall(data.release, data)
        end
        anchorArt[key] = { image = img, quads = quads, n = n, size = ih, foot = foot }
      end
    end
    return anchorArt[key] or nil
  end
  -- the G-Max Factor's mark (assets/gmax.png, from Lucidious89's Dynamax plugin), loaded the first time it's
  -- drawn: centred on cx, its foot at `foot`, `h` units tall -> its width in units (0 with no picture)
  local gmaxArt = nil
  env.gmaxMark = function(cx, foot, h)
    if gmaxArt == nil then
      gmaxArt = false
      local ok, img = pcall(mod.assets.image, mod.assets, "assets/gmax.png")
      if ok and img then
        pcall(img.setFilter, img, "linear", "nearest")
        gmaxArt = img
      end
    end
    if not gmaxArt then return 0 end
    local iw, ih = gmaxArt:getDimensions()
    local k = h * Kit.sc / ih
    local G = Kit.graphics()
    G.setColor(1, 1, 1, Kit.getFade())
    G.draw(gmaxArt, math.floor(Kit.X(cx) - iw * k / 2 + 0.5), math.floor(Kit.Y(foot) - ih * k + 0.5), 0, k, k)
    return iw * h / ih
  end
  -- (the Pokédex's Size tab: the trainer it measures against, and a picture's drawn pixels)
  env.sizeArt = makeSizeArt and makeSizeArt(mod, Kit) or nil
  -- (the Size tab's heights: WoobleDex's measured ones (exports.artHeights, its data/art_heights.lua: each
  -- WoobleSprite picture's height standing, in metres), by species slot (the engine's), else by National Dex number; nil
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
            artRows.byKey[tonumber(r.slot) or id] = r
            local d, sl = tonumber(r.dex), tonumber(r.slot) or math.huge
            local was = d and artRows.byDex[d]
            if d and (not was or (tonumber(was.slot) or math.huge) > sl) then artRows.byDex[d] = r end
          end
        end
      end
    end
    if not artRows then return nil end
    return artRows.byKey[tonumber(sp) or sp] or (nat and artRows.byDex[tonumber(nat)]) or nil
  end

  env.summaryCtl = summaryCtl or nil
  env.typeArt = typeArt and env.K and typeArt(env.K) or nil
  -- (the staged scenes' shared pieces, and the nickname keyboard)
  env.sceneFx = SC.fx and env.K and SC.fx(env.K, T) or nil
  env.keyboard = SC.keyboard and env.K and SC.keyboard(env.K, T) or nil
  env.stallView = stallView or nil
  -- (a species by the game's own name for it, "KYOGRE")
  local function speciesNamed(id)
    local Constants = engine("src.core.game3.constants")
    local ok, C = pcall(Constants and Constants.of or error, gameId())
    local byName = ok and C and C.species and C.species.byName
    return byName and tonumber(byName["SPECIES_" .. tostring(id)]) or nil
  end
  -- Ruby / Sapphire / Emerald's story for the News, from the game's own flags and variables
  if makeStory then
    env.story = makeStory(engine, {
      save = mod.save, now = os.time, gameId = gameId, species = speciesNamed, notify = notify,
      flag = function(name)
        local R = engine("src.core.game3.rse.init")
        return R and R.flag(name, session()) or false
      end,
      var = function(name)
        local R = engine("src.core.game3.rse.init")
        return R and R.var(name, session()) or 0
      end,
      head = function(s, rec) return env.news and env.news.storyHead(s, rec) or tostring(rec.id) end,
    })
  end
  if makeNews then
    env.news = makeNews(engine, {
      save = mod.save, now = os.time, T = T, notify = notify, story = env.story, species = speciesNamed,
      gameId = gameId,
      journal = env.journal, swarm = env.swarm, auction = env.auction, gts = env.gts, errands = env.errands,
      challenges = env.challenges, place = placeName, itemName = env.itemName,
      moveName = function(num)
        local Pk = engine("src.core.game3.pokemon")
        local ok, n = pcall(Pk and Pk.moveName or error, num)
        if not (ok and type(n) == "string" and n ~= "" and n ~= "-------") then return nil end
        return titled(n)
      end,
      monName = function(sp)
        local Pk = engine("src.core.game3.pokemon")
        local ok, n = pcall(Pk and Pk.name or error, sp)
        if not (ok and n) then return tostring(sp) end
        -- (Nidoran's sign kept: the kit draws it)
        return titled(tostring(n))
      end,
      storm = function(s)
        if gameId() ~= "emerald" or not (env.map3d and env.map3d.model) then return nil end
        local M = env.map3d.model
        local okR, region = pcall(M.region, "hoenn")
        if not (okR and region) then return nil end
        local ok, st = pcall(M.storm, region, s)
        if ok and st and st.place then return { kind = st.kind, place = titled(st.place.name or "") } end
        return nil
      end,
    })
  end
  -- the 3D map: the region from the game's Town Map (its picture read back once through a canvas),
  -- its drawing, the device's clock for day and night, and Fly from the app (outdoors, the party's
  -- Fly and the badge: the game's own flight)
  local function pixels(img, x, y, w, h)
    local G = love and love.graphics
    if not (G and G.newCanvas and img) then return nil end
    local okC, c = pcall(G.newCanvas, w, h, { dpiscale = 1 })
    if not (okC and c) then return nil end
    G.push("all")
    local okD = pcall(function()
      G.origin()
      G.setScissor()
      G.setShader()
      G.setCanvas(c)
      G.clear(0, 0, 0, 0)
      G.setColor(1, 1, 1, 1)
      G.draw(img, -x, -y)
    end)
    G.setCanvas()
    G.pop()
    local okI, data = pcall(c.newImageData, c)
    if not (okD and okI and data) then return nil end
    return function(px, py)
      if px < 0 or py < 0 or px >= w or py >= h then return nil end
      local r, g, b, a = data:getPixel(px, py)
      if a < 0.5 then return nil end
      return r * 255, g * 255, b * 255
    end
  end
  if makeMapModel and makeMapRender and mapScene then
    -- (the maps' definitions, for the weather: the live game's)
    local function mapDefs()
      local g = mod.game
      return g and g.data and g.data.maps or nil
    end
    -- (Ruby / Sapphire / Emerald: Hoenn built to scale from those maps)
    local World = makeWorld and makeWorld(engine, { maps = mapDefs }) or nil
    -- (a region built to scale kept on disk: the next start reads it back instead of building it)
    local Version = engine("src.core.Version")
    local MapCache = makeMapCache and mod.cache and makeMapCache({
      cache = mod.cache, loadData = T and T.loadData, version = version, engine = Version and Version.engine,
      data = love and love.data, log = warn }) or nil
    local Model = makeMapModel(engine, { pixels = pixels, gameId = gameId, maps = mapDefs, world = World, log = warn,
      titled = T and T.titled, placeWord = T and T.place,
                                         mapCache = MapCache })
    -- (the places' objectives, the mod option Map Objectives: the story's beats, gyms, key items, people, shops)
    if SC.objectives and SC.objectivesView then
      local Ob = SC.objectives(engine, {
        maps = mapDefs, gameId = gameId, T = T, log = warn,
        shopKind = SC.shopKind and SC.shopKind() or nil,
        family = function()
          local g = gameId()
          return (g == "firered" or g == "leafgreen") and "frlg" or "rse"
        end,
        flag = function(name, s)
          local R = engine("src.core.game3.rse.init")
          local ok, on = pcall(R and R.flag or error, name, s or session())
          return ok and on == true
        end,
        hasItem = function(s, id)
          local Bag = engine("src.core.game3.bag")
          local bag = (s or session() or {}).bag
          local ok, has = pcall(Bag and Bag.has or error, bag, id, 1)
          return ok and has == true
        end,
        reached = function(s)
          local set = {}
          local ok, list = pcall(env.story and env.story.reached or error, s or session())
          for _, r in ipairs(ok and type(list) == "table" and list or {}) do set[r.id] = true end
          return set
        end,
      })
      env.objectives = {
        at = Ob.at, reset = Ob.reset, view = SC.objectivesView(Kit, T),
        mode = function()
          local m = option("mapObjectives", "on")
          return (m == "spoilers" or m == "off") and m or "on"
        end,
      }
    end
    local Towns = makeTowns and makeTowns() or nil
    env.map3d = {
      model = Model,
      towns = Towns,
      render = makeMapRender({ log = warn, towns = Towns, mapCache = MapCache }),
      clock = function()
        local Rtc = engine("src.core.game3.rtc")
        if not (Rtc and Rtc.hostInfo) then return 12, 0 end
        local info = Rtc.hostInfo(nil)
        return info.hour, info.minute
      end,
      flyCheck = function(ctx, s)
        -- (over the PokéNav there's no flying off: it has to be closed first)
        if ctx and ctx.mode == "pokenav" then return nil, "none" end
        return Model.flyCheck(s)
      end,
      -- (the mod's options: the camera's turn and tilt inverted)
      invert = function()
        return option("mapInvertX", false) == true, option("mapInvertY", false) == true
      end,
      -- (the host closed, the START menu with it, then the game's own Fly: the take-off, the map, the landing)
      fly = function(ctx, region, place)
        local s = ctx.session or session()
        local mon, why = Model.flyCheck(s)
        if not mon then return false, why end
        local Field = engine("src.core.game3.field")
        if not (Field and Field.flyTo) then return false, "none" end
        local info
        if region.family == "rse" then
          local RseMap = engine("src.ui.game3.rse.region_map")
          local sec, pick = Model.pickArgs(region, place)
          info = pick
          info.dest = RseMap and RseMap.flyWarpDestination(s, sec, 0) or nil
          if not info.dest then return false, "none" end
        end
        ctx.done()
        local StartMenu = engine("src.ui.game3.start_menu")
        if StartMenu and StartMenu.isOpen and StartMenu.isOpen() then pcall(StartMenu.close, true) end
        Field.flyTo(region.family == "rse" and place.id or place.sym, mon, info)
        return true
      end,
    }
  end
  -- the map's markers (every game) and its GPS: the walk graph built once in the background (kept on disk),
  -- the waypoint's route, the field's arrow (Settings: fieldGps, off unless turned on)
  if makeMarks then env.marks = makeMarks({ save = mod.save }) end
  local Gps
  if env.map3d and makeGpsGraph and makeGpsRoute and makeGpsReader then
    local Version = engine("src.core.Version")
    local function mapDefs()
      local g = mod.game
      return g and g.data and g.data.maps or nil
    end
    local graph = makeGpsGraph(engine, {
      reader = makeGpsReader, maps = mapDefs, game = function() return mod.game end, cache = mod.cache, gameId = gameId, version = version,
      engine = Version and Version.engine, log = warn })
    local Player = engine("src.core.game3.player")
    local route = makeGpsRoute(engine, {
      graph = graph, save = mod.save, session = session, log = warn,
      surfing = function() return Player ~= nil and Player.surfing == true end,
      -- (a field move the player can use: its badge, and a Pokémon in the party that knows it; an item's way --
      -- the desert's Go-Goggles -- while it's in the Bag)
      can = function(s, key, h)
        if type(h) == "table" and h.item then
          local Bag = engine("src.core.game3.bag")
          local okH, has = pcall(Bag.has, s and s.bag, h.item, 1)
          return okH and has == true
        end
        local FM, Space = engine("src.core.game3.field_moves"), engine("src.core.game3.scripting.space")
        if not (FM and s) then return false end
        local okB, badge = pcall(FM.hasBadge, { store = Space and Space.store, session = s }, key)
        if not (okB and badge) then return false end
        local okU, mon = pcall(FM.partyMoveUser, s.party, key)
        return okU and mon ~= nil and mon ~= false
      end,
      mapDef = function(id) local all = mapDefs(); return all and all[id] end,
      notify = function(kind, data) if Nt then Nt.push(kind, data) end end,
    })
    local arrow = makeGpsArrow and makeGpsArrow({
      K = Kit, route = route,
      on = function() return Settings ~= nil and Settings.get("fieldGps", false) == true end,
      -- (the player, the field's camera, and where the engine put its world canvas this frame)
      player = function()
        local Map = engine("src.core.game3.map")
        if not (Player and Map) then return nil end
        local FV, R = engine("src.core.game3.field_view"), engine("src.render.Renderer")
        local camX, camY = FV and tonumber(FV._lastCamX), FV and tonumber(FV._lastCamY)
        local ox, oy, sx, sy
        if R and camX then ox, oy, sx, sy = tonumber(R.wipeWox), tonumber(R.wipeWoy), tonumber(R.wipeSx), tonumber(R.wipeSy) end
        return tonumber(Player.px), tonumber(Player.py), Map.current, camX, camY, ox, oy, sx, sy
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
  -- the PokéNav's apps: the Phone (its contacts, the game's calls, recents and favourites in the
  -- save) and Condition (the contest conditions, the Pokéblock case)
  if makePhone then
    env.phone = makePhone(engine, { save = mod.save, now = os.time, titled = T and T.titled, placeWord = T and T.place,
                                    image = function(path) return mod.assets:image(path) end })
  end
  if makeCondition and env.bx then env.condition = makeCondition(engine, { bx = env.bx, titled = T and T.titled }) end
  if makeHall then env.hall = makeHall(engine, { T = T }) end
  if makeOak then env.oak = makeOak(engine) end
  -- the Pokédex: the model (WoobleDex's Pokémon, forms and Gigantamax when it's on), the picture
  -- (Emerald's own front animation, else a breathing still) and the cry
  local function wooble()
    local nd = mod.find("national_dex_gen3")
    return nd and nd.exports or nil
  end
  -- (WoobleDex's Register Owned: its own step, run before our Pokédex opens as before its own)
  local function registerOwned(s)
    local wd = wooble()
    if wd and wd.registerOwned then pcall(wd.registerOwned, s) end
  end
  -- (the mod's option: off, the game's own Pokédex everywhere and no app; read when asked, never per frame)
  -- (the Pokédex: one of Modern Menus' categories, so off with it)
  env.dexOption = function() return SC.tree.menu("pokedex") end
  -- (the WoobPad option: off, no START row, and the game's own PokéNav)
  env.padOption = function() return option("woobpad", true) ~= false end
  -- (somewhere for its news and calls to go: the PC's desktop or WoobPad)
  env.screenOn = function() return option("desktop", true) ~= false or env.padOption() end
  -- (WoobleSpawns, modern_spawns: the wild Pokémon it places, for the Where tab; its species by id, a
  -- slot's id from the content registry, read once and again after the species pack is (on Gen 3 an id is made
  -- from the name, which a translation mod changes); a map's group and number from its encounter record)
  local function registry(name)
    local reg = mod.content and mod.content[name]
    return type(reg) == "table" and reg or nil
  end
  local idOfSlot
  local function speciesId(sp)
    if not idOfSlot then
      idOfSlot = {}
      local reg = registry("pokemon")
      local okE, it = pcall(function() return reg:each() end)
      local ids = {}
      if okE and type(it) == "function" then
        for id in it do ids[#ids + 1] = id end
      elseif okE and type(it) == "table" then
        ids = it
      end
      for _, id in ipairs(ids) do
        local okG, rec = pcall(reg.get, reg, id)
        local index = okG and type(rec) == "table" and tonumber(rec.index)
        if index and idOfSlot[index] == nil then idOfSlot[index] = id end
      end
    end
    return idOfSlot[tonumber(sp)]
  end
  local function mapGroupNum(mapId)
    local reg = registry("encounters")
    local ok, rec = pcall(reg and reg.get or error, reg, mapId)
    if ok and type(rec) == "table" and rec.mapGroup then return tonumber(rec.mapGroup), tonumber(rec.mapNum) end
    reg = registry("maps")
    ok, rec = pcall(reg and reg.get or error, reg, mapId)
    if ok and type(rec) == "table" and rec.mapGroup then return tonumber(rec.mapGroup), tonumber(rec.mapNum) end
    return nil
  end
  local spawnArea = makeSpawnArea and makeSpawnArea({
    gen = 3,
    spawns = function()
      local m = mod.find("modern_spawns")
      return m and m.exports or nil
    end,
  })
  if makeDex then
    env.dex = makeDex(engine, { T = T, typeName = env.typeName, placeName = placeName, itemName = env.itemName,
                                wooble = wooble, gameId = gameId, spawnArea = spawnArea, speciesId = speciesId,
                                mapGroupNum = mapGroupNum })
    local P = engine("src.core.game3.pokemon")
    if P and P.onReload then pcall(P.onReload, function() idOfSlot = nil env.dex.reset() end, "woob_os_dex") end
    -- (its pages hold words: made again in another language)
    do
      local set = env.setLanguage
      env.setLanguage = function(code)
        set(code)
        env.dex.reset()
      end
    end
    env.cry = function(sp)
      local Audio = engine("src.core.game3.audio")
      if Audio and Audio.playCry then pcall(Audio.playCry, sp) end
    end
    local anim = { sp = nil, sprite = nil, acc = 0, last = nil, pack = false, packAt = -1, packPic = nil, shiny = false }
    -- (the pictures kept per species, a shiny's apart: the Boxes' summary shows a shiny in its colours)
    local stills, frames, stillsS, framesS, measured = {}, {}, {}, {}, {}
    -- (WoobleSpritePack, g9-battle-sprites-gen3: its art comes through the engine's frontPic, one frame
    -- of its animated sheet per call by a shared clock (8 a second); a species it draws is asked again
    -- while it's shown, 16 times a second, instead of kept)
    local PACK_EVERY = 1 / 16
    local function spritePack()
      local m = mod.find("g9-battle-sprites-gen3")
      local ex = m and m.exports
      local okA, on = pcall(ex and ex.isActive or error)
      return okA and on == true and ex or nil
    end
    local function still(sp, shiny)
      local kept = shiny and stillsS or stills
      local e = kept[sp]
      if e == nil then
        local Pk = engine("src.core.game3.pokemon")
        local ok, got = pcall(Pk and Pk.frontPic or error, sp, 0, shiny == true, 0, "dex")
        Kit.rescissor()
        e = ok and type(got) == "table" and got.image and got or false
        kept[sp] = e
      end
      return e or nil
    end
    local function framePic(sp, frame, shiny)
      local kept = shiny and framesS or frames
      local f = kept[sp]
      if not f then
        f = {}
        kept[sp] = f
      end
      local e = f[frame]
      if e == nil then
        local MA = engine("src.core.game3.mon_anim")
        local ok, got = pcall(MA and MA.framePic or error, sp, frame, shiny == true)
        Kit.rescissor()
        e = ok and type(got) == "table" and got.image and got or false
        f[frame] = e
      end
      return e or nil
    end
    env.dexSprite = {
      -- (chosen: the game's animation from the start, where the game has one)
      -- (`calm`: only the picture's own frames -- with a sprite pack's, not the game's moves on top of them; draw's
      -- `calm` neither breathes nor hops)
      start = function(sp, shiny, calm)
        anim.sp, anim.sprite, anim.acc, anim.last, anim.shiny = sp, nil, 0, nil, shiny == true
        anim.pack, anim.packAt, anim.packPic = false, -1, nil
        local ex = spritePack()
        if ex and ex.hasSprite then
          local Pk = engine("src.core.game3.pokemon")
          local okN, nat = pcall(Pk and Pk.national or error, sp)
          local okH, has = pcall(ex.hasSprite, okN and nat or sp, "front")
          anim.pack = okH and has == true
        end
        if calm and anim.pack then return end
        local MA = engine("src.core.game3.mon_anim")
        local okE, on = pcall(MA and MA.enabled or error)
        if not (okE and on) then return end
        local ok, sprite = pcall(MA.newSprite, sp, { affineMode = "off", hFlip = false })
        if not (ok and type(sprite) == "table") then return end
        sprite.data[0] = sp
        sprite.callback = function(spr)
          spr.data[1] = 1
          MA.summary(spr, sp, false)
        end
        anim.sprite = sprite
      end,
      stop = function() anim.sp, anim.sprite, anim.pack, anim.packPic = nil, nil, false, nil end,
      -- (where the still picture's drawn pixels sit in draw()'s size x size box round cx, cy, as fractions
      -- of size: { fx0, fy0, fx1, fy1 }; read once per species (the Size tab's chart); nil without a picture
      -- or a canvas to read it through)
      measure = function(sp)
        local m = measured[sp]
        if m == nil then
          m = false
          local base = still(sp, false)
          local Sz = env.sizeArt
          if base and Sz then
            local u0, v0, u1, v1 = Sz.bounds(base.image)
            local bw = base.w or 64
            if u0 then m = { fx0 = (u0 - 32) / bw, fy0 = (v0 - 32) / bw, fx1 = (u1 - 32) / bw, fy1 = (v1 - 32) / bw } end
          end
          measured[sp] = m
        end
        return m or nil
      end,
      -- (tests: whether the chosen one is the pack's, and the picture last drawn from it)
      pack = function() return anim.pack, anim.packPic end,
      -- (centred on cx, cy, size units: the animation stepped at the game's 60 a second, its frames'
      -- pictures kept here and drawn without the engine's per-draw tables; done, or none, the still
      -- picture breathing from its feet, with a hop just after it's chosen; `scale` and `alpha` the
      -- Pokédex's pop as it's chosen; `shiny` its shiny colours, as started)
      draw = function(sp, cx, cy, size, clock, chosenAt, scale, alpha, shiny, _, calm)
        local base
        shiny = shiny == true
        if anim.pack and anim.sp == sp and anim.shiny == shiny then
          if not anim.packPic or clock - anim.packAt >= PACK_EVERY or clock < anim.packAt then
            local Pk = engine("src.core.game3.pokemon")
            local ok, got = pcall(Pk and Pk.frontPic or error, sp, 0, shiny, 0, "dex")
            -- (the pack makes a frame's canvas the first time it's shown: the scissor set again after it)
            Kit.rescissor()
            if ok and type(got) == "table" and got.image then anim.packPic = got end
            anim.packAt = clock
          end
          base = anim.packPic or still(sp, shiny)
        else
          base = still(sp, shiny)
        end
        if not base then return end
        local G = Kit.graphics()
        local k0 = size * Kit.sc / (base.w or 64)
        local k = k0 * (scale or 1)
        alpha = alpha or 1
        local px, py = Kit.X(cx), Kit.Y(cy)
        local sprite = anim.sp == sp and anim.shiny == shiny and anim.sprite or nil
        if sprite then
          local MA = engine("src.core.game3.mon_anim")
          local dt = anim.last and math.max(0, math.min(0.1, clock - anim.last)) or 0
          anim.last = clock
          anim.acc = anim.acc + dt
          local n = 0
          while anim.acc >= 1 / 60 and n < 4 do
            anim.acc, n = anim.acc - 1 / 60, n + 1
            if not pcall(MA.step, sprite, true) then
              anim.sprite = nil
              break
            end
          end
          if anim.sprite and MA.done(sprite) then anim.sprite = nil end
          if anim.sprite then
            if sprite.invisible then return end
            local pic = (tonumber(sprite.frame) or 0) ~= 0 and framePic(sp, sprite.frame, shiny) or base
            local sx, sy, rot = 1, 1, 0
            local m = sprite.matrix
            if sprite.affineMode ~= "off" and m then
              local xs = (m.xScale or 0) ~= 0 and m.xScale or 256
              local ys = (m.yScale or 0) ~= 0 and m.yScale or 256
              sx, sy, rot = 256 / xs, 256 / ys, -(math.floor((m.rotation or 0) / 256) * 2 * math.pi / 256)
            end
            G.setColor(1, 1, 1, alpha)
            G.draw(pic.image, px + (sprite.x2 or 0) * k, py + (sprite.y2 or 0) * k, rot, sx * k, sy * k, 32, 32)
            return
          end
        end
        local t = clock - (chosenAt or -10)
        local hop = (t >= 0 and t < 0.45) and math.sin(t / 0.45 * math.pi) * 2.5 * Kit.sc or 0
        local b = 1 + 0.022 * math.sin(clock * 2.3)
        if calm then hop, b = 0, 1 end
        G.setColor(1, 1, 1, alpha)
        G.draw(base.image, px, py + 32 * k0 - hop, 0, k * (2 - b), k * b, 32, 64)
      end,
    }
  end
  if makeDecorate then env.decorate = makeDecorate(engine, { told = T and T.told }) end
  if makeRibbons and env.condition and env.phone then
    env.ribbons = makeRibbons(engine, { family = env.phone.family, available = env.condition.available })
  end
  -- (the Boxes preview's Dynamax row: WoobleDex's levels and factors, when it's on)
  if env.bx then
    env.bx.dynamax = function()
      local nd = mod.find("national_dex_gen3")
      return nd and nd.exports and nd.exports.dynamax or nil
    end
    -- (the summary's Dynamax row: while Galar Rising, the raids that hand the levels out, is on)
    env.bx.galar = function() return mod.find("max_raids") ~= nil end
    -- (the Hidden mark by an ability: WoobleDex's exports.abilities, its Ability Patch and Battle Bond)
    env.bx.hiddenAbility = function(mon)
      local nd = mod.find("national_dex_gen3")
      local ab = nd and type(nd.exports) == "table" and nd.exports.abilities
      return type(ab) == "table" and type(ab.hasHidden) == "function" and ab.hasHidden(mon) == true
    end
  end
  if makePcGames and pcGamesWindow then
    env.pcgames = makePcGames(engine, {
      find = function() return mod.find("pc_solitaire") end,
      game = function()
        local Runtime = engine("src.core.game3.runtime")
        return Runtime and Runtime._game
      end,
      log = function(...) mod.log:warn(...) end,
    })
  end
  local Apps = makeApps({
    icons = Icons,
    store = storeWindow,
    removed = Settings and function() return Settings.get("removedApps", "") end or nil,
    saveRemoved = Settings and function(text) Settings.set("removedApps", text) end or nil,
    boxes = env.bx and boxesWindow and boxesView
      and function(ctx, e) return boxesWindow(ctx, e, boxesView, boxesSummary) end or nil,
    items = env.inv and itemsWindow or nil,
    mail = env.mb and mailWindow or nil,
    mart = env.mart and martWindow or nil,
    auction = env.auction and auctionWindow or nil,
    slots = env.slots and (env.casinoWindow or slotsWindow) or nil,
    pcgames = env.pcgames and pcGamesWindow or nil,
    pcgamesAvailable = env.pcgames and env.pcgames.available or nil,
    gts = env.gts and gtsWindow or nil,
    bank = env.bank and bankWindow or nil,
    challenges = env.challenges and challengesWindow or nil,
    errands = env.errands and errandsWindow or nil,
    errandsBadge = env.errands and function() return env.errands.waiting() end or nil,
    news = env.news and newsWindow or nil,
    challengesBadge = env.challenges and function(ctx) return env.challenges.waiting(ctx and ctx.session or session()) end
      or nil,
    map = env.map3d and function(ctx, e) return mapScene(ctx, e, { mode = "app" }) end or nil,
    phone = env.phone and phoneWindow or nil,
    condition = env.condition and conditionWindow or nil,
    ribbons = env.ribbons and ribbonsWindow or nil,
    hall = env.hall and hallWindow or nil,
    oak = env.oak and oakWindow or nil,
    pokedex = env.dex and dexWindow and dexView and function(ctx, e)
      registerOwned(ctx.session or session())
      return dexWindow(ctx, e, dexView)
    end or nil,
    pokedexAvailable = env.dex and function(ctx)
      return env.dexOption() and env.dex.available(ctx.session or session())
    end or nil,
    oakAvailable = env.oak and function(ctx) return env.oak.available(ctx.session or session()) end or nil,
    hallTeams = env.hall and function(ctx) return env.hall.count(ctx.session or session()) end or nil,
    ribbonsAvailable = env.ribbons and function(ctx) return env.ribbons.available(ctx.session or session()) end or nil,
    phoneAvailable = env.phone and function(ctx) return env.phone.available(ctx.session or session()) end or nil,
    conditionAvailable = env.condition and function(ctx) return env.condition.available(ctx.session or session()) end
      or nil,
    gtsBadge = env.gts and function() return env.gts.waiting() end or nil,
    auctionBadge = env.auction and function() return env.auction.unread() end or nil,
    settings = T and Settings and settingsWindow or nil,
    decorate = env.decorate and decorateWindow or nil,
  })
  local glyphOpts = setmetatable({}, { __mode = "k" })
  local NONE = { 0, 0, 0, 0 }
  local CURRENCY_GLYPH, CURRENCY_EM, CURRENCY_DROP, CURRENCY_BOLD = 0xB7, 11, -0.04, 0.6
  local signAdvance, signAdvanceFor
  Nt = makeNotify and makeNotify({
    K = Kit, T = T, now = env.now, epoch = os.time, monIcon = monIcon, apps = Apps,
    -- (a banner's sound alone: nothing felt in the hand while walking about)
    se = function(name, alt) if Sh then Sh.se(name, alt) end end,
    glyph = function(...) if Desktop then return Desktop.glyph(...) end end,
    enabled = function() return not Settings or Settings.get("notifications", true) ~= false end,
    setting = function(key, default)
      if not Settings then return default end
      return Settings.get(key, default)
    end,
  }) or nil
  -- (Settings > Notifications: which apps tell the player things, and each one's switch)
  env.notifications = Nt and { apps = Nt.APPS, setting = Nt.SETTING } or nil
  local deskDeps = ({
    kit = Kit,
    apps = Apps,
    icons = Icons,
    version = version,
    se = env.se,
    now = env.now,
    session = session,
    gameId = gameId,
    env = env,
    T = T, wall = Wall, wallpaper = wallpaper, wallpaperFit = wallpaperFit,
    -- the player's arrangement of the dock and the home screen (src/arrange.lua), kept in Settings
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
    -- the device's time (the engine's reading; POKEPORT_RTC overrides it for tests)
    clock = function()
      local Rtc = engine("src.core.game3.rtc")
      if not (Rtc and Rtc.hostInfo) then return nil end
      local info = Rtc.hostInfo(nil)
      return info.hour, info.minute
    end,
    -- the game's Pokédollar sign: glyph 0xB7 of the cart's own font, as tall as a px font
    ownSign = Tf and Tf.money,
    currency = function(G, x, y, px, rgba)
      local Font = engine("src.ui.game3.frlg_font")
      if not (Font and Font.drawGlyph) then return nil end
      local k = px / CURRENCY_EM
      G.push()
      G.translate(x, y + px * CURRENCY_DROP)
      G.scale(k, k)
      local opts = glyphOpts[rgba]
      if not opts then
        opts = { colors = { fg = rgba, shadow = NONE, bg = NONE } }
        glyphOpts[rgba] = opts
      end
      local adv = Font.drawGlyph(CURRENCY_GLYPH, 0, 0, opts)
      Font.drawGlyph(CURRENCY_GLYPH, CURRENCY_BOLD, 0, opts)
      G.pop()
      return ((tonumber(adv) or 7) + CURRENCY_BOLD) * k
    end,
    currencyWidth = function(px)
      local game = Sh and Sh.gameId() or ""
      if signAdvanceFor ~= game then
        local Font = engine("src.ui.game3.frlg_font")
        if not (Font and Font.advance) then return nil end
        local ok, adv = pcall(Font.advance, CURRENCY_GLYPH)
        signAdvance, signAdvanceFor = (ok and tonumber(adv) or 7) + CURRENCY_BOLD, game
      end
      return signAdvance * px / CURRENCY_EM
    end,
    log = function(fmt, ...) mod.log:warn(fmt, ...) end,
    notify = Nt,
    -- (the notifications drawer and its frosted glass: each desktop makes its own)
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
  -- WoobPad: the same desktop as a tablet, from the START menu anywhere (the same apps, arrangement
  -- and notifications; no boot, no shelf)
  Watch = makeDesktop(setmetatable({ device = "pad" }, { __index = deskDeps }))
  -- the 3D map in place of the game's Town Map and Fly map (Settings: map3d)
  local TownMap = makeTownMap and makeTownMap({
    kit = Kit, T = T, env = env, se = env.se,
    scene = mapScene, log = function(fmt, ...) mod.log:warn(fmt, ...) end,
  }) or nil
  -- the scene host: an evolution, a catch's page and its nickname (src/scenes.lua), full screen over the rest
  SC.host = makeTownMap and makeTownMap({
    kit = Kit, T = T, env = env, se = env.se,
    scene = mapScene, log = function(fmt, ...) mod.log:warn(fmt, ...) end,
  }) or nil
  -- the shelf's item pad, for the apps: an item crossing it ("out" to the PC, "in" to the Bag);
  -- WoobPad has no shelf
  env.pad = { transfer = function(id, dir, kind)
    if Desktop.isOpen() then Desktop.padTransfer(id, dir, kind) end
  end }
  -- (the App Store: the registry, and an app's icon in a window)
  env.apps = Apps
  env.appIcon = function(app, x, y, size, a) Desktop.appIcon(app, x, y, size, nil, a) end
  -- (a desktop glyph in window pixels, white: the Phone's handset)
  env.glyph = Desktop.glyph
  -- (money in a window, with the game's sign: the Mart)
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
  -- (the wallet, as the Game Boy games' env.money reads theirs)
  env.money = function(s) return math.max(0, math.floor(tonumber(s and s.money) or 0)) end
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
    -- (the Overworld GPS switch: the mod option or Settings > Map, whichever changed last; the arrow reads
    -- the setting each frame)
    if Settings then Settings.fieldGps(option("fieldGps", false)) end
    -- (the typeface: Settings > Display's, while it has the language's letters)
    if Tf and Tf.refresh() then Kit.resetFaces() end
  end
  applyTextSize()
  mod.events:on("mod.options_changed", function(ev)
    if type(ev) == "table" and ev.mod == mod.id then applyTextSize() end
  end)
  -- once a second, wherever the player is: R-Bay's auctions and the GTS settle (their
  -- notifications come from it); a win's Poké Ball onto the desktop's pad
  -- (is a window of ours carrying a Pokémon: Boxes' hand, on the PC, WoobPad or full screen for another mod)
  -- (in SC: this function is at Lua's 200 locals)
  function SC.carrying()
    local function on(w) return type(w) == "table" and type(w.moving) == "function" and w.moving() == true end
    if Desktop.isOpen() and on(Desktop.window()) then return true end
    if Watch and Watch.isOpen() and on(Watch.window()) then return true end
    local st = TownMap and TownMap.isOpen() and TownMap.state()
    return st ~= nil and st ~= false and on(st.win)
  end
  local function tick()
    applyTextSize()
    -- (the open desktop's or pad's session first: the one the PC was opened with)
    local open = Desktop.isOpen() and Desktop.state() or (Watch and Watch.isOpen() and Watch.state())
    local s = open and open.ctx and open.ctx.session or session()
    if not s then return end
    -- (a Pokémon being carried in Boxes: nothing that gives Pokémon lands meanwhile -- a party or box changed
    -- under the hand could leave it nowhere to go back to)
    local held = SC.carrying()
    if env.auction and not held then
      local okA, won, _, sp = pcall(env.auction.settle, s, nil, not (Sh and Sh.receiving()))
      if okA and won and won > 0 and sp and Desktop.isOpen() then Desktop.padTransfer(sp, "in", "ball") end
    end
    if env.gts and not held then pcall(env.gts.settle, s) end
    if env.cage and not held then pcall(env.cage.settle) end
    if env.challenges then pcall(env.challenges.check, s) end
    if env.errands and not held then pcall(env.errands.settle, s) end
    if env.news then pcall(env.news.tick, s) end
  end
  -- each frame: the region the player is in (Hoenn; Kanto or one of the Sevii Islands' pictures) built
  -- to scale in the background, a few milliseconds a frame once they've been out in the field a few
  -- seconds (so the map opens at once; opened sooner, it finishes the build itself). Which region,
  -- looked at once a second; each built once
  local mapPrep = { at = nil, game = nil, want = nil, nextLook = 0, built = {} }
  -- (setting the window's mode again -- FaithfulRes's option, the Switch's dock -- empties every canvas: the
  -- pictures Boxes keeps in canvases made again when next shown; a resize alone doesn't, and costs only that)
  SC.gfx = { serial = false }
  function SC.gfxCheck()
    local gr = love and love.graphics
    if not (gr and gr.getDimensions) then return end
    local FR, k = engine("src.core.FaithfulRes"), SC.gfx
    local s = FR and FR.modeSerial or 0
    local w, h = gr.getDimensions()
    if k.serial == false then k.serial, k.w, k.h = s, w, h return end
    if s == k.serial and w == k.w and h == k.h then return end
    k.serial, k.w, k.h = s, w, h
    if env.bx and env.bx.forgetPictures then env.bx.forgetPictures() end
  end
  local function frame(game)
    if env.modsScreen then env.modsScreen.flush() end
    SC.gfxCheck()
    if SC.hp then SC.hp.step() end
    if SC.ui then SC.ui.step() end
    if env.notice then env.notice.step(game) end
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
      if Settings and Settings.get("map3d", true) == false then return end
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
    if region and region.world then
      local okP, more = pcall(m3.render.prepare, love.graphics, region, 0.004)
      if okP and more then return end
      if not okP then warn("the map's meshes failed: %s", tostring(more)) end
    end
    mapPrep.built[rid], mapPrep.want = true, nil
  end
  -- the PokéNav's Match Call / Trainer's Eyes and Condition: our apps instead (Settings: pokenavApps)
  local Pokenav = makePokenav and makePokenav(engine, {
    -- (grow: the PokéNav's Phone / Condition / Ribbons come in over the field as the START menu's screens do)
    open = function(appId, s, onClose, state)
      return Sh and Sh.openFull(appId, s, onClose, state, { grow = true }) or false
    end,
    enabled = function()
      return env.padOption() and (not Settings or Settings.get("pokenavApps", true) ~= false)
    end,
    log = function(fmt, ...) mod.log:warn(fmt, ...) end,
  }) or nil
  -- (a call in the field: who, and their words, into the Phone's recents)
  local function onCall(s, trainerId, msg)
    if not env.phone then return end
    local who = env.phone.callerOf(s, trainerId)
    -- (no words: declined, kept with whose contact it is to call back)
    env.phone.incoming(s, who.name or "?", msg and env.phone.textOf(msg) or "", who.pic, not msg and who.key or nil)
  end
  -- the calls themselves, ringing in the field: ours in place of the game's window (src/fieldcall.lua)
  if SC.fieldCall and env.phone and Kit then
    SC.calls = SC.fieldCall({
      K = Kit, T = T, engine = engine, now = env.now, se = env.se, phone = env.phone, glyph = Desktop.glyph,
      on = function() return env.screenOn() and SC.tree.on("fieldCalls", true) end,
      area = function(vp) return Sh and Sh.touchArea and Sh.touchArea(vp) or nil end,
      log = function(fmt, ...) mod.log:warn(fmt, ...) end,
    })
  end
  -- the Kanto Gear apps' own screen, apart from the PC's and WoobPad's
  local GearPanel = makeTownMap and makeGearPanel and makeGearPanel({
    host = makeTownMap({ kit = Kit, T = T, env = env, se = env.se, scene = mapScene, keepHits = true,
                         log = function(fmt, ...) mod.log:warn(fmt, ...) end }),
    kit = Kit,
    bridge = function() return engine("src.render.SecondScreen") end,
    log = function(fmt, ...) mod.log:warn(fmt, ...) end,
  }) or nil
  -- a battle's touch panel (src/battlepad.lua; the option "touchBattle", under Modern UI). Kanto Gear's screen has a
  -- battle's commands already: with it on there's no panel, and no option for one
  -- (asked once every mod's loaded, then kept: mod.find makes a handle a call)
  SC.other = function(id)
    SC.others = SC.others or {}
    if SC.others[id] ~= nil then return SC.others[id] end
    local ok, m = pcall(mod.find, id)
    m = ok and m or false
    if SC.allLoaded then SC.others[id] = m end
    return m
  end
  SC.kantoGear = function() return SC.other("kanto_gear") ~= false end
  -- (how well a move does: our option, and WoobleDex's Type Hints off says no to ours as well)
  SC.moveHints = function()
    local g = Sh and Sh.game and Sh.game()
    local dex = g and g.mods and g.mods.modOptions and g.mods.modOptions.national_dex_gen3
    if type(dex) == "table" and dex.type_hints == false and SC.other("national_dex_gen3") then return "off" end
    return option("touchMatchup", "limited")
  end
  SC.numbers = function() return option("battleNumbers", true) ~= false end
  SC.omniOn = function()
    if not SC.other("omni_ui") then return false end
    local g = Sh.game()
    local o = g and g.mods and g.mods.modOptions and g.mods.modOptions.omni_ui
    return not (type(o) == "table" and o.overlay == false)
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
  SC.ball = { offer = function() return SC.lb and SC.lb.offer() or nil end,
              press = function(sounded) if SC.lb then return SC.lb.press(sounded) end end }
  if SC.battlePad and SC.battleView and SC.battleWords and SC.battleShaders and T then
    local okB, errB = pcall(function()
      local say = function(fmt, ...) mod.log:warn(fmt, ...) end
      SC.say = say
      local words = SC.battleWords(Kit, { shaders = SC.battleShaders, log = say, marks = SC.classMark,
        font = function(rel) return fontData(mod, mod.assets:path(rel)) end,
        fallback = function(font, px) if Tf then Tf.fallback(font, px, true, true) end end })
      local view = SC.battleView(Kit, env, { words = words, shaders = SC.battleShaders, log = say })
      SC.padView, SC.padWords = view, words
      SC.gimmicks = SC.battleGimmicks and SC.battleGimmicks(engine, { other = SC.other, log = say,
        hosting = function() return SC.pad ~= nil and SC.pad.hosting() end }) or nil
      SC.pad = SC.battlePad(engine, { ball = SC.ball, K = Kit, T = T, view = view, now = env.now, typeName = env.typeName,
        on = function() return SC.tree.on("touchBattle", false) end,
        eff = SC.moveHints,
        -- (OmniUI's overlay on: it keeps the battle's bar away for its own console, which takes no touches)
        omni = SC.omniOn,
        gimmicks = SC.gimmicks,
        class = SC.gimmicks and SC.gimmicks.class,
        asked = function() return SC.asked ~= nil and SC.asked() end,
        gear = SC.kantoGear, save = mod.save, sprite = env.dexSprite, haptic = env.haptic,
        se = function(name, alt) Sh.se(name, alt) end,
        tap = function(btn) if Sh.game() then mod.input:tap(Sh.game(), btn) end end,
        -- (where WoobleView put the game's picture on the screen this frame)
        uiMap = function()
          local hd = SC.other("gen3-hd-sprites")
          local f = hd and hd.exports and hd.exports.uiMap
          return f and f() or nil
        end,
        -- (outside every other mod's drawing, for as long as a gimmick's scene plays over the window)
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
              say("the battle panel over a scene: %s", tostring(errO))
            end
            return res
          end, 2000)
        end,
        -- (and which rows it's to leave the panel)
        reserve = function(y)
          local hd = SC.other("gen3-hd-sprites")
          local f = hd and hd.exports and hd.exports.reserveBottom
          if f then f("woob_os", y) end
          -- (one from before it could: false)
          return not (hd and hd.exports and hd.exports.uiMap) or f ~= nil
        end, log = say })
    end)
    if not okB then
      SC.pad = nil
      mod.log:warn("no touch battle panel: %s", tostring(errB))
    end
  end
  env.touchBattle = function() return SC.pad ~= nil and not SC.kantoGear() end
  -- the START menu for touch (src/startpad.lua; the option "touchStart", under Modern UI): the same buttons, a view
  -- of its own
  if SC.startPad and SC.startView and SC.padWords then
    SC.CONDITION = { "sum.status.psn", "sum.status.par", "sum.status.slp", "sum.status.frz", "sum.status.brn" }
    local okS, errS = pcall(function()
      local keys = SC.battleView(Kit, env, { words = SC.padWords, shaders = SC.battleShaders, log = SC.say, glyph = Desktop.glyph })
      local view = SC.startView(Kit, env, { V = keys, words = SC.padWords })
      SC.startPadView = view
      local P3 = function() return engine("src.core.game3.pokemon") end
      local padDeps = { K = Kit, T = T, view = view, now = env.now, haptic = env.haptic, omni = SC.omniOn,
        on = function() return SC.tree.on("touchStart", false) end,
        se = function(name) Sh.se(name) end, log = SC.say,
        glyphs = function(name) return Icons ~= nil and Icons.has(name) end,
        order = function() return Settings and Settings.get("startOrder", nil) or nil end,
        saveOrder = function(text) if Settings then Settings.set("startOrder", text) end end,
        place = function()
          -- (as the game's save screen says it)
          local SaveMenu, s = engine("src.ui.game3.save_menu"), session()
          local n = SaveMenu and s and SaveMenu.locationName(s)
          return type(n) == "string" and n ~= "" and T.place(n) or nil
        end,
        money = function()
          local s = session()
          return s and "₽" .. (T.commas and T.commas(tonumber(s.money) or 0) or tostring(s.money or 0)) or nil
        end,
        hp = function(mon) return tonumber(mon.hp) or 0, tonumber(mon.maxHp or mon.maxHP or (mon.stats and mon.stats.hp)) or 0 end,
        egg = function(mon) return P3().isEgg(mon) end,
        -- (as the party menu's cards: src/party.lua)
        status = function(mon)
          local SD = engine("src.core.game3.summary_data")
          local id = SD and SD.statusAilment(mon)
          local key = SC.CONDITION[id]
          if key then return id, T(key) end
        end,
        safe = function()
          local SA = engine("src.core.SafeArea")
          if SA and SA.windowRect then return SA.windowRect() end
        end }
      SC.padDeps = padDeps
      SC.start = SC.startPad(engine, padDeps)
      -- (SAVE, on the same sheet)
      if SC.savePad and SC.saveView then
        view.page = SC.saveView(Kit, env, { V = keys, words = SC.padWords, P = view })
        SC.save = SC.savePad(engine, padDeps)
      end
    end)
    if not okS then
      SC.start, SC.save = nil, nil
      mod.log:warn("no touch START menu: %s", tostring(errS))
    end
  end
  env.touchStart = function() return SC.start ~= nil end
  -- the dialogue boxes in WoobOS's look (src/dialogue.lua; the option "dialogueBoxes", under Modern UI): its answers
  -- on buttons of their own
  if SC.dialogue and SC.dialogueView and SC.dialogueLooks and SC.dialogueShaders and SC.padWords then
    local okD, errD = pcall(function()
      local keys = SC.battleView(Kit, env, { words = SC.padWords, shaders = SC.battleShaders, log = SC.say })
      SC.dlgView = SC.dialogueView(Kit, env, { words = SC.padWords, keys = keys, shaders = SC.dialogueShaders, counter = SC.counter, log = SC.say })
      local goods = SC.goods and SC.goods(engine, { T = T, nameOf = env.inv and env.inv.nameOf,
        inBag = function(id) return env.mart and env.mart.inBag(env.session and env.session(), id) or 0 end }) or nil
      SC.dlg = SC.dialogue(engine, { K = Kit, T = T, goods = goods, view = SC.dlgView, looks = SC.dialogueLooks, who = SC.dialogueWho, now = env.now,
        haptic = env.haptic, omni = SC.omniOn, log = SC.say, has = Tf and Tf.has,
        on = function() return SC.tree.on("dialogueBoxes", false) end,
        tap = function(btn) if Sh.game() then mod.input:tap(Sh.game(), btn) end end })
    end)
    if not okD then
      SC.dlg = nil
      mod.log:warn("no dialogue boxes: %s", tostring(errD))
    end
  end
  env.dialogueBoxes = function() return SC.dlg ~= nil end
  -- a battle's boxes, words and menus in WoobOS's look (src/battleui.lua; the option "battleUi", under Modern UI)
  if SC.battleUi and SC.battleUiView and SC.battleUiShaders and SC.dlg and SC.padWords then
    local okU, errU = pcall(function()
      local function part(id, name)
        local m = SC.other(id)
        return m and m.exports and m.exports[name] or nil
      end
      local function keys() return SC.battleView(Kit, env, { words = SC.padWords, shaders = SC.battleShaders, log = SC.say }) end
      local talk = SC.dialogueView(Kit, env, { words = SC.padWords, keys = keys(), shaders = SC.dialogueShaders, log = SC.say })
      SC.buView = SC.battleUiView(Kit, env, { words = SC.padWords, keys = keys(), dialogue = talk, shaders = SC.battleUiShaders, log = SC.say })
      SC.bu = SC.battleUi(engine, { seeing = function() return Sh ~= nil and Sh.seeing() end, K = Kit, T = T, view = SC.buView, dlg = SC.dlg, now = env.now, haptic = env.haptic,
        omni = SC.omniOn, log = SC.say, pad = SC.pad, ball = SC.ball,
        scene = function() return SC.other("papermon_battles") ~= false end,
        back = function() return SC.keep and SC.keep.back() end,
        on = function() return SC.tree.on("battleUi", false) end,
        eff = SC.moveHints, numbers = SC.numbers,
        tap = function(btn) if Sh.game() then mod.input:tap(Sh.game(), btn) end end,
        uiMap = function() local f = part("gen3-hd-sprites", "uiMap") return f and f() or nil end,
        claim = function(on) local f = part("gen3-hd-sprites", "claimBattleText") if f then f("woob_os", on) end end,
        drop = function() local f = part("gen3-hd-sprites", "boxDrop") return f and f() or 0 end,
        hud = function() return part("national_dex_gen3", "battleHud") end,
        class = SC.gimmicks and SC.gimmicks.class,
        dynamax = function(b) local f = part("max_raids", "dynamaxShown") if f then return f(b) end return false end })
      mod.hooks:wrap("battle.status_hud_visible", SC.bu.hud, 1100)
      SC.asked = function() return SC.bu.taking() end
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
      local keys = SC.battleView(Kit, env, { words = SC.padWords, shaders = SC.battleShaders, log = SC.say })
      SC.lbView = SC.lastView and SC.lastView(Kit, { keys = keys }) or nil
      SC.lb = SC.lastBall(SC.lastPort(engine, { session = function() return session() end,
        tap = function(btn) if Sh.game() then mod.input:tap(Sh.game(), btn) end end, place = SC.bu.placeOf,
        chance = function(c, id) return env.bagRules and env.bagRules.catchChance(c, id) or nil end }), { view = SC.lbView,
        now = env.now, save = mod.save, haptic = env.haptic, log = SC.say, stand = SC.omniOn, lent = function() return Sh ~= nil and Sh.lent() end,
        se = function(name, alt) Sh.se(name, alt) end,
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
  -- the title menu (src/titlemenu.lua; the option "titleMenu", under Modern UI): Continue, New Game and the rest over
  -- the game's own
  if SC.titleMenu and SC.titleView and SC.titleShaders and SC.titlePort and SC.padWords and T then
    local okM, errM = pcall(function()
      local keys = SC.battleView(Kit, env, { words = SC.padWords, shaders = SC.battleShaders, log = SC.say, glyph = Desktop.glyph })
      env.speciesOf = function(nat)
        local P = engine("src.core.game3.pokemon")
        return P and P.speciesFromNational(nat) or nil
      end
      SC.ttView = SC.titleView(Kit, env, { V = keys, words = SC.padWords, shaders = SC.titleShaders, log = SC.say,
        tag = SC.startPadView and SC.startPadView.tag or nil })
      local pd = SC.padDeps or {}
      SC.ttPort = SC.titlePort(engine, { game = function() return Sh and Sh.game() end,
        gameId = function() return Sh.gameId and Sh.gameId() or "firered" end,
        place = function(s)
          local SaveMenu = engine("src.ui.game3.save_menu")
          local n = SaveMenu and SaveMenu.locationName(s)
          return type(n) == "string" and n ~= "" and T.place(n) or nil
        end,
        hp = pd.hp, egg = pd.egg, status = pd.status,
        options = function() return SC.options ~= nil and SC.tree.menu("menuOptions") end,
        art = function(female) return SC.tc and SC.tc.pictures(female) or nil end })
      SC.logo = SC.titleLogo and SC.titleLogo(Kit, { log = SC.say }) or nil
      SC.tt = SC.titleMenu({ K = Kit, T = T, view = SC.ttView, port = SC.ttPort, now = env.now, haptic = env.haptic,
        logo = SC.logo,
        omni = SC.omniOn, on = function() return SC.tree.on("titleMenu", true) end,
        se = function(name) Sh.se(name) end, safe = pd.safe, log = SC.say })
    end)
    if not okM then
      SC.tt = nil
      mod.log:warn("no title menu: %s", tostring(errM))
    end
  end
  env.titleMenu = function() return SC.tt ~= nil end
  -- (and the New Game screens after it: src/newgame.lua)
  if SC.tt and SC.newGame and SC.newGameView and SC.newGamePort and SC.dialogueView and SC.dialogueShaders and env.keyboard then
    local okN, errN = pcall(function()
      local keys = SC.battleView(Kit, env, { words = SC.padWords, shaders = SC.battleShaders, log = SC.say, glyph = Desktop.glyph })
      local talk = SC.dialogueView(Kit, env, { words = SC.padWords, keys = keys, shaders = SC.dialogueShaders, log = SC.say })
      SC.ngPort = SC.newGamePort(engine, { K = Kit, game = function() return Sh and Sh.game() end,
        gameId = function() return Sh.gameId and Sh.gameId() or "firered" end })
      SC.ngView = SC.newGameView(Kit, env, { V = keys, words = SC.padWords, looks = SC.titleShaders.LOOKS, title = SC.ttView, talk = talk,
        port = SC.ngPort, keyboard = env.keyboard })
      SC.ng = SC.newGame({ K = Kit, T = T, view = SC.ngView, port = SC.ngPort, keyboard = env.keyboard, now = env.now, haptic = env.haptic,
        omni = SC.omniOn, gear = SC.kantoGear, on = function() return SC.tree.on("titleMenu", true) end,
        tap = function(btn) if Sh.game() then mod.input:tap(Sh.game(), btn) end end,
        isDown = function(btn) local g = Sh.game() return g and g.input and g.input:isDown(btn) end,
        se = function(name) Sh.se(name) end, safe = SC.padDeps and SC.padDeps.safe, log = SC.say })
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
  -- (lent: a Battle Frontier challenge, the party the three chosen for it and the player's own put back after)
  Sh = makeShell(mod, { lent = function(s)
    local f = type(s) == "table" and s.frontier
    return type(f) == "table" and (tonumber(f.challengeStatus) or 0) ~= 0
  end, touchKeep = SC.keep, sfx = SC.ui, battlePad = SC.pad, lastBall = SC.lb, startPad = SC.start, savePad = SC.save, titleMenu = SC.tt, newGame = SC.ng, dialogue = SC.dlg, battleUi = SC.bu, require = require, log = mod.log, desktop = Desktop, apps = Apps, watch = Watch,
                        gearPanel = GearPanel,
                        notify = Nt, tick = tick, frame = frame, session = session,
                        townmap = TownMap, scenes = SC.host, map3d = env.map3d, pokenav = Pokenav,
                        onCall = env.phone and onCall or nil, calls = SC.calls,
                        map3dOn = function() return not Settings or Settings.get("map3d", true) ~= false end,
                        dexOn = env.dex and function()
                          return env.dexOption() and (not Settings or Settings.get("pokedexApp", true) ~= false)
                        end or nil,
                        registerOwned = registerOwned,
                        padOn = function() return env.padOption() end,
                        pokenavOn = function() return not Settings or Settings.get("pokenavApps", true) ~= false end,
                        fieldDraw = function(G, vp, free, t)
                          if Gps and Gps.arrow then Gps.arrow.draw(G, vp, free, t) end
                          if env.pokecenter then env.pokecenter.draw(G, vp, t) end
                        end,
                        watchRow = function() return not Settings or Settings.get("watchRow", true) ~= false end,
                        watchLabel = function() return T and T("watch.start") or "WATCH" end })
  Sh.enabled = function() return option("desktop", true) ~= false end

  -- Slots, R-Bay and the GTS as Kanto Gear apps, when that mod's on (src/kanto_gear.lua)
  local Gear = makeGear and makeGear({
    find = mod.find,
    open = function(id) return Sh.openFromGear(id) end,
    shown = function(id) return Sh.gearOpen(id) end,
    color = function(id) local app = Apps.byId(id); return app and app.color end,
    glyph = Desktop.glyph,
    log = function(fmt, ...) mod.log:warn(fmt, ...) end,
  }) or nil
  -- (Kanto Gear on and its hook taken: Settings' Kanto Gear Battle Menus row only then)
  env.gearBound = function() return Gear ~= nil and #Gear.specs > 0 end

  local okI, errI = pcall(Sh.install)
  if not okI then mod.log:warn("the desktop's hooks failed: %s", tostring(errI)) end
  local RealShop = makeRealShop and makeShop and ShopThemes and env.mart and makeRealShop(engine, {
    Sh = Sh, base = env.mart, T = T, makeShop = makeShop, themes = ShopThemes, clerk = env.clerk, place = placeName,
    on = function() return SC.tree.on("realShops", true) end,
    log = function(fmt, ...) mod.log:warn(fmt, ...) end,
  }) or nil
  env.realShop = RealShop
  -- (the clerk's greeting and goodbye skipped: the counter opens straight away)
  if RealShop then
    mod.hooks:wrap("script.command", function(nxt, ctx, op, row, ...)
      return RealShop.command(nxt, ctx, op, row, ...)
    end)
  end
  -- the Pokémon Center: the healing machine's monitor, drawn over the field while the game's own machine runs
  -- (the shell's fieldDraw; the option "pokecenter")
  if makePokecenter and makeHealmon then
    env.pokecenter = makeHealmon({
      K = env.K, T = T, now = env.now, monIconOf = env.monIconOf,
      on = function() return SC.tree.on("pokecenter", true) end,
      probe = makePokecenter(engine, { titled = T and T.titled,
        info = function(mon) return env.bx and env.bx.info and env.bx.info(mon, T) or nil end }),
    })
  end
  -- the modern menus (src/menus.lua): the game's Summary, party menu and Bag, in our glass (the option
  -- "modernMenus"; src/party.lua the party's rules, src/apps/party.lua + party_view.lua its screen;
  -- src/bag_rules.lua the Bag's, src/apps/bag.lua + bag_view.lua)
  local Menus = nil
  if makeMenus and menusWindow and boxesSummary and summaryCtl then
    if makeParty and partyCtl then
      env.party = makeParty(engine, { T = T, ui = function(name, alt) Sh.se(name, alt) end, log = function(fmt, ...) mod.log:warn(fmt, ...) end,
        -- (the G-Max Factor, as the summary shows it: WoobleDex's, while Galar Rising is on)
        gmax = function(mon)
          local Dx = env.bx and env.bx.galar and env.bx.galar() and env.bx.dynamax and env.bx.dynamax()
          return type(Dx) == "table" and type(Dx.canGigantamax) == "function" and Dx.canGigantamax(mon) == true
        end,
        -- (the lead's ability marked Hidden: as the summary)
        hidden = function(mon) return env.bx and env.bx.hiddenAbility and env.bx.hiddenAbility(mon) == true end })
      env.partyCtl = partyCtl
      if makeBagRules and bagCtl and env.inv then
        env.bagRules = makeBagRules(engine, { T = T, ui = function(name, alt) Sh.se(name, alt) end, inv = env.inv, moveRecord = env.bx and env.bx.moveRecord,
                                              log = function(fmt, ...) mod.log:warn(fmt, ...) end })
        env.bagCtl = bagCtl
      end
    end
    Apps.register({ id = "menus", labelKey = "menus.title", label = "Menus", glyph = "pokeball",
                    color = { 10, 132, 255 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return menusWindow(ctx, e, boxesSummary, partyView, bagView) end })
    Menus = makeMenus(engine, {
      -- (Modern Menus, then the category's own -- Bag / Pokémon Menu / Summary -- and Battle Menus for one in a
      -- battle: each shown in the options only while Modern Menus is on)
      Sh = Sh, on = function(kind, battle)
        if not SC.tree.on("modernMenus", true) then return false end
        local key = MENU_OPTION[kind]
        if key and option(key, true) == false then return false end
        if battle and option("menuBattle", true) == false then return false end
        return true
      end,
      feed = function(input) Sh.feedHost(input) end,
      -- (a battle's menus on the Kanto Gear's screen: the option, with Kanto Gear there to stand down)
      gear = function() return SC.tree.menu("gearMenus") and Gear ~= nil and Gear.bound() end,
      partyUi = function(s) return env.party and env.party.partyUi(s) or nil end,
      log = function(fmt, ...) mod.log:warn(fmt, ...) end,
    })
    env.menus = Menus
  end
  -- an update's notice (src/notice.lua): the first time free in the field, the newest one not yet seen
  if makeNotice and noticeWindow then
    Apps.register({ id = "notice", labelKey = "notice.title", label = "Notice", glyph = "pokeball",
                    color = { 10, 132, 255 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return noticeWindow(ctx, e) end })
    local HAS = { modernMenus = env.menus, battleUi = SC.bu, titleMenu = SC.tt, dialogueBoxes = SC.dlg,
                  touchBattle = not SC.kantoGear() and SC.pad, touchStart = SC.start }
    env.notice = makeNotice(engine, { Sh = Sh, Settings = Settings, modId = mod.id or "woob_os", session = session,
      kit = Kit, faces = Tf, setSetting = env.setSetting,
      modern = function() return option("modernUi", true) ~= false end,
      option = function(key) return option(key, key == "modernMenus" or key == "titleMenu") == true end,
      has = function(key) return HAS[key] ~= nil and HAS[key] ~= false end,
      touch = function() return env.hintKeys ~= nil and env.hintKeys.touchOnly() == true end,
      log = function(fmt, ...) mod.log:warn(fmt, ...) end })
  end
  env.omniOn = SC.omniOn
  -- the moments we stage (src/scenes.lua): an evolution, a catch's page and a Pokémon's nickname, full screen
  -- on the scene host; each a switch under Modern Menus
  if SC.make and SC.evolve and SC.caught and SC.evolutionWindow and SC.caughtWindow and env.sceneFx then
    Apps.register({ id = "evolution", labelKey = "evo.title", label = "Evolution", glyph = "pokeball",
                    color = { 120, 90, 220 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return SC.evolutionWindow(ctx, e) end })
    Apps.register({ id = "caught", labelKey = "caught.title", label = "Caught", glyph = "pokeball",
                    color = { 236, 80, 110 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return SC.caughtWindow(ctx, e) end })
    local function dexInfo(sp)
      if not (env.dex and env.dex.open and env.dex.page) then return nil end
      local book = env.dex.open(session())
      for _, mode in ipairs(book and book.modes or {}) do
        for _, en in ipairs(book.lists[mode] or {}) do
          if en.sp == sp then
            local pg = env.dex.page(en)
            if type(pg) == "table" then
              return { numText = en.numText, category = pg.category, heightText = pg.heightText,
                       weightText = pg.weightText, description = pg.description }
            end
            return { numText = en.numText }
          end
        end
      end
      return nil
    end
    -- (a catch that isn't its species' first: this one's own facts, from the Boxes' model)
    local function facts(mon)
      local info = env.bx and env.bx.info(mon, T)
      if not info then return nil end
      local rows = {}
      local function row(key, value) if value and value ~= "" then rows[#rows + 1] = { label = T(key), value = value } end end
      row("sum.nature", info.nature and T.titled(info.nature))
      row("sum.ability", info.ability and T.titled(info.ability))
      row("sum.item", info.itemName)
      -- (its name may change on the page: read afresh by whoever asks next)
      if env.bx.forget then env.bx.forget(mon) end
      return { levelText = info.levelText .. (info.gender == "M" and " \226\153\130" or info.gender == "F" and " \226\153\128" or ""), rows = rows }
    end
    local warn = function(fmt, ...) mod.log:warn(fmt, ...) end
    local Scenes = SC.make(engine, {
      Sh = Sh, log = warn,
      on = function(kind)
        if not SC.tree.on("modernMenus", true) then return false end
        return option(MENU_OPTION[kind] or "", true) ~= false
      end,
      evolve = SC.evolve(engine, { kit = Kit, log = warn }),
      caught = SC.caught(engine, { kit = Kit, T = T, log = warn, dexInfo = dexInfo, facts = facts }),
      family = function()
        local g = Sh.gameId and Sh.gameId() or ""
        return (g == "firered" or g == "leafgreen") and "frlg" or "rse"
      end,
    })
    env.scenes, SC.scenes = Scenes, Scenes
    -- (a nickname given on the catch's page: the battle's question answered, not asked again)
    mod.hooks:wrap("catch.nickname", function(nxt, mon, cctx)
      local ok, ans = pcall(Scenes.nickFor, mon)
      if ok and ans ~= nil then return ans end
      return nxt(mon, cctx)
    end)
  end
  -- the OPTIONS screen, modern (src/options_screen.lua): the game's OPTIONS and each mod's own options page
  if SC.optScreen and SC.optWindow then
    Apps.register({ id = "options", labelKey = "opt.title", label = "Options", glyph = "pokeball",
                    color = { 142, 142, 147 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return SC.optWindow(ctx, e) end })
    SC.options = SC.optScreen(engine, { Sh = Sh, log = function(fmt, ...) mod.log:warn(fmt, ...) end,
      family = function()
        local g = Sh.gameId and Sh.gameId() or ""
        if g == "ruby" or g == "sapphire" then return "rs" end
        return (g == "firered" or g == "leafgreen") and "frlg" or "rse"
      end,
      on = function()
        return SC.tree.menu("menuOptions")
      end,
      -- (from the title: only while its menu is ours)
      fromTitle = function(game)
        return SC.tt ~= nil and type(game) == "table" and game.phase == "boot" and SC.tree.on("titleMenu", true) and not SC.tt.state().failed
      end })
    env.optionsScreen = SC.options
    if type(optionsRow) == "table" then
      optionsRow.inWindow = function(id)
        local f = SC.options.inWindow
        return SC.options.isOpen() and type(f) == "function" and f(id) == true
      end
    end
    -- MODS, modern (src/mods_screen.lua), in the same window
    if SC.modsScreen then
      env.modsScreen = SC.modsScreen(engine, { Sh = Sh, Os = SC.options, T = T, gen = 3,
        log = function(fmt, ...) mod.log:warn(fmt, ...) end,
        on = function() return SC.tree.menu("menuMods") end })
    end
    -- CONTROLS (OPTIONS > Controls), a page of the same window (src/controls_screen.lua)
    if SC.controlsScreen then
      env.controlsScreen = SC.controlsScreen(engine, { Os = SC.options, T = T, gen = 3,
        log = function(fmt, ...) mod.log:warn(fmt, ...) end })
      -- (the hints' buttons: the player's own keys or controller buttons, src/hint_keys.lua)
      if SC.hintKeys and Kit.setHintKeys then
        env.hintKeys = SC.hintKeys(engine, { Ct = env.controlsScreen, gen = 3,
          game = function() return Sh and Sh.game and Sh.game() or nil end,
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
  end
  -- the trainer card, modern (src/trainercard.lua; the window an app that's never on the grid): Modern Menus'
  -- "Trainer Card" switch
  if SC.trainerCard and SC.trainerCardWindow and env.sceneFx then
    Apps.register({ id = "trainercard", labelKey = "tc.title", label = "Trainer Card", glyph = "pokeball",
                    color = { 255, 184, 40 }, order = 99, pad = false, available = function() return false end,
                    window = function(ctx, e) return SC.trainerCardWindow(ctx, e) end })
    SC.tc = SC.trainerCard(engine, {
      Sh = Sh, T = T, kit = Kit, dex = env.dex, gameId = function() return Sh.gameId and Sh.gameId() or "firered" end,
      on = function() return SC.tree.menu("menuTrainerCard") end,
      log = function(fmt, ...) mod.log:warn(fmt, ...) end,
    })
    env.trainerCard = SC.tc
  end
  mod.events:on("game.ready", function(ev)
    SC.allLoaded, SC.others = true, nil
    if SC.pad then
      local okB, errB = pcall(SC.pad.wrap)
      if not okB then mod.log:warn("the battle keeps its own menu: %s", tostring(errB)) end
    end
    if SC.start then
      local okS, errS = pcall(SC.start.wrap)
      if okS and SC.save then okS, errS = pcall(SC.save.wrap) end
      if not okS then mod.log:warn("the START menu keeps its own look: %s", tostring(errS)) end
    end
    if SC.ng then
      local okN, errN = pcall(SC.ngPort.wrap, SC.ng)
      if not okN then mod.log:warn("the New Game screens' keyboard: %s", tostring(errN)) end
    end
    if SC.tt then
      local okM, errM = pcall(SC.ttPort.wrap, SC.tt)
      if not okM then mod.log:warn("the title keeps its own menu: %s", tostring(errM)) end
    end
    if SC.dlg then
      local okD, errD = pcall(SC.dlg.wrap)
      if not okD then mod.log:warn("the dialogue boxes keep their own look: %s", tostring(errD)) end
    end
    if SC.battleSounds and (SC.bu or SC.pad) then
      SC.bs = SC.battleSounds(engine, { gen = 3, on = function() return option("uiSounds", true) ~= false end,
        menu = function() return SC.bu ~= nil and SC.bu.menuUp() or SC.pad ~= nil and SC.pad.menuUp() end,
        pressed = function(k) local g = Sh.game() return g ~= nil and g.input ~= nil and g.input:wasPressed(k) == true end,
        se = function(name) Sh.se(name) end })
      pcall(SC.bs.wrap)
    end
    if SC.bu then
      if SC.lb then pcall(SC.lb.wrap) end
      local okU, errU = pcall(SC.bu.wrap)
      if not okU then mod.log:warn("the battle's boxes keep their own look: %s", tostring(errU)) end
    end
    -- (the options as a tree, without what this game hasn't got -- and, Kanto Gear on, the touch panel's)
    pcall(function()
      SC.tree.define(mod, loadSibling(mod, "options.lua"), { pokegear = true, secondScreen = true, touchBattle = not env.touchBattle(),
        fieldCalls = not (env.phone and env.phone.family and env.phone.family() == "emerald") })
      SC.tree.keepNo(ev and ev.game, mod.id or "woob_os", Settings, env.setOption)
    end)
    if SC.tc then
      local okT, errT = pcall(SC.tc.wrap)
      if not okT then mod.log:warn("the game keeps its own trainer card: %s", tostring(errT)) end
    end
    if SC.options then
      local okO, errO = pcall(SC.options.wrap)
      if not okO then mod.log:warn("the game keeps its own OPTIONS: %s", tostring(errO)) end
    end
    if env.modsScreen then
      local okM, errM = pcall(env.modsScreen.wrap)
      if not okM then mod.log:warn("the game keeps its own MODS: %s", tostring(errM)) end
    end
    if env.controlsScreen then
      local okC, errC = pcall(env.controlsScreen.wrap)
      if not okC then mod.log:warn("the game keeps its own CONTROLS: %s", tostring(errC)) end
    end
    if SC.scenes then
      local okS, errS = pcall(SC.scenes.wrap)
      if not okS then mod.log:warn("the game keeps its own evolution and catch screens: %s", tostring(errS)) end
    end
    if Menus then pcall(Menus.wrap) end
    if RealShop then
      local okR, errR = pcall(RealShop.wrap)
      if not okR then mod.log:warn("the shops keep their own menus: %s", tostring(errR)) end
    end
    if env.pcgames then env.pcgames.reset() end
    if env.decorate then env.decorate.reset() end
    if env.map3d then env.map3d.lastStorm = nil end
    local ok, err = pcall(Sh.ready)
    if not ok then mod.log:warn("the PC keeps its own menu: %s", tostring(err)) end
    Sh.closeGear()
    if Gear then pcall(Gear.bind) end
  end)
  -- (a flag's change: the engine names it from FireRed's table whatever the game, so Ruby / Sapphire /
  -- Emerald's own name is looked up from its id -- a Badge's flag, a story flag)
  local function flagEvent(ev)
    local id = type(ev) == "table" and tonumber(ev.id)
    if not id then return ev end
    local F = engine("src.core.game3.scripting.flags")
    local ok, t = pcall(F and F.active or error, session())
    local nm = ok and type(t) == "table" and t.NAMES and t.NAMES[id]
    if type(nm) ~= "string" or nm == ev.name then return ev end
    return { name = nm, id = id, value = ev.value }
  end
  -- the journal's events (observed only), and an item used from the Bag or the field (the hook's
  -- answer passed on as it came)
  if env.journal then
    for _, name in ipairs({ "battle.started", "battle.damage_dealt", "battle.battler_switched", "battle.fainted",
                            "battle.ended", "pokemon.caught", "egg.hatched", "pokemon.evolved", "pokemon.level_up",
                            "map.entered", "world.stepped", "flag.changed" }) do
      if name == "flag.changed" then
        mod.events:on(name, function(ev) env.journal.on(name, flagEvent(ev)) end)
      else
        mod.events:on(name, function(ev) env.journal.on(name, ev) end)
      end
    end
    -- (the daily swarm: on its route, some of the encounters become it)
    if env.swarm then
      mod.hooks:wrap("encounter.species", function(nxt, enc, ctx, ...)
        return env.swarm.hook(nxt(enc, ctx, ...), ctx)
      end)
    end
    mod.hooks:wrap("item.use", function(nxt, ...)
      local ok, kind, text = nxt(...)
      if ok then pcall(env.journal.on, "item.used") end
      return ok, kind, text
    end)
  end
  -- the story's beats: a story flag changed, a new map (variables send no event), a save loaded (its own
  -- beats, kept without a notification the first time)
  if env.story then
    for _, name in ipairs({ "flag.changed", "map.entered" }) do
      mod.events:on(name, function(ev)
        pcall(env.story.on, name, name == "flag.changed" and flagEvent(ev) or ev, session())
      end)
    end
  end
  -- the GPS: each step and each map (there yet? the arrow's next warp); a loaded save's own waypoint and
  -- markers; Fly (the game's or ours: both through Field.flyTo, wrapped once per process) clears the waypoint
  if Gps then
    local Player = engine("src.core.game3.player")
    mod.events:on("world.stepped", function(ev)
      if type(ev) == "table" and Gps.route.dest() then
        pcall(Gps.route.step, ev.mapId, tonumber(ev.x) or 0, tonumber(ev.y) or 0)
      end
    end)
    mod.events:on("map.entered", function(ev)
      Gps.route.refresh()
      if type(ev) == "table" and Gps.route.dest() and Player then
        pcall(Gps.route.step, ev.mapId, tonumber(Player.cellX) or 0, tonumber(Player.cellY) or 0)
      end
    end)
    local Field = engine("src.core.game3.field")
    if Field and Field.flyTo then
      local w = rawget(Field, "__woobOsGps")
      if not w then
        w = { orig = Field.flyTo }
        Field.__woobOsGps = w
        Field.flyTo = function(...)
          if w.impl then pcall(w.impl) end
          return w.orig(...)
        end
      end
      w.impl = function() Gps.route.clear() end
    end
  end
  local function reloadSaved()
    if Gps then pcall(Gps.route.load) end
    if env.marks then pcall(env.marks.load) end
  end
  mod.events:on("checkpoint.restored", reloadSaved)
  -- (a new map or a loaded save: the next PC boots again)
  mod.events:on("map.entered", function() Sh.forget() end)
  if SC.bu then mod.events:on("battle.damage_dealt", function(ev) SC.bu.on("battle.damage_dealt", ev) end) end
  -- (the Kanto Gear panel closed before the save changes: by save.loaded the engine has swapped the new session in, and
  -- a table's held win settled on close would be paid into the save just loaded. On Gen 3 the field is already torn
  -- down at save.loading -- no session -- and its windows settle into the session they were opened with, the one being
  -- left)
  mod.events:on("save.loading", function() Sh.closeGear() end)
  -- (a casino round open while the game saves -- on the Kanto Gear's screen, where the game runs on: a round already
  -- decided paid into the save being written now, a hand in play kept as a stake in it; src/casino.lua settleAll)
  mod.events:on("save.writing", function(ev)
    local Cs = env.casino
    if Cs and Cs.settleAll then
      local ok, err = pcall(Cs.settleAll, session(), ev and ev.save)
      if not ok then warn("the casino at a save: %s", tostring(err)) end
    end
  end)
  mod.events:on("save.loaded", function(ev)
    if SC.dlg then SC.dlg.forget() end
    Sh.forget()
    Sh.closeGear()
    reloadSaved()
    -- (auctions that ended while the game was closed: settled with the save they belong to)
    if env.auction then pcall(env.auction.settle, ev and ev.save or session(), nil, Sh.lent(ev and ev.save)) end
    if env.gts then pcall(env.gts.settle, ev and ev.save or session()) end
    if env.cage then pcall(env.cage.settle) end
    if env.errands then pcall(env.errands.settle, ev and ev.save or session()) end
    -- (the story reads the game's flags, which are the session's: FireRed / LeafGreen's quest log plays before the
    -- loaded save's field starts, its flags not in yet -- the last save's or none; map.entered checks once they are,
    -- AUDIT_TODO S4)
    local loaded = ev and ev.save or session()
    if env.story and loaded ~= nil and session() == loaded then pcall(env.story.check, loaded) end
  end)

  -- other mods add apps (DEVELOPMENT.md "Adding an app"): exports.apps.register{ id, label, glyph,
  -- color, order, dock, available, open | window } ; exports.apps.icons() -> the pictures to choose from
  mod.exports.apps = {
    register = function(app)
      -- (another mod's app is always the player's to keep or remove)
      if type(app) == "table" then app.removable, app.fromMod = true, true end
      local ok, why = Apps.register(app)
      if not ok then mod.log:warn("an app wasn't added: %s", tostring(why)) end
      return ok, why
    end,
    list = function() return Apps.apps end,
    icons = Apps.icons,
  }
  -- another mod asking the player for a Pokémon (Galar Rising's den: DEVELOPMENT.md "Choosing a Pokémon for
  -- another mod"): our Boxes window full screen, the party and every box, nothing in the save changed.
  -- src/pick.lua, the same on every game
  do
    local makePick = loadSibling(mod, "src/pick.lua")
    mod.exports.boxes = makePick and makePick({ shell = function() return Sh end, apps = Apps, session = session, warn = warn })
  end
  mod.exports._test = { lastBall = SC.lb, titleLogo = SC.logo, touchKeep = SC.keep, battleUi = SC.bu, battleUiView = SC.buView, dialogue = SC.dlg, dialogueView = SC.dlgView, startPad = SC.start, savePad = SC.save, titleMenu = SC.tt, titleView = SC.ttView, newGame = SC.ng, newGameView = SC.ngView, startView = SC.startPadView, battlePad = SC.pad, battleView = SC.padView, post = notify, desktop = Desktop, shell = Sh, apps = Apps, kit = Kit, typefaces = Tf, inv = env.inv, mb = env.mb, bx = env.bx,
                        mart = env.mart, auction = env.auction, origin = SC.origin, slots = env.slots, casino = env.casino, cage = env.cage, pcgames = env.pcgames, gts = env.gts,
                        bank = env.bank, journal = env.journal, challenges = env.challenges, errands = env.errands,
                        swarm = env.swarm, news = env.news, story = env.story, pokecenter = env.pokecenter, menus = env.menus, scenes = SC.scenes, sceneHost = SC.host, optionsScreen = SC.options, modsScreen = env.modsScreen, objectives = env.objectives,
                        env = env, i18n = T, settings = Settings, wall = Wall, arrange = Arrange,
                        watch = Watch, pad = Watch, notify = Nt, tick = tick, map3d = env.map3d, townmap = TownMap,
                        phone = env.phone, condition = env.condition, ribbons = env.ribbons, hall = env.hall, oak = env.oak, decorate = env.decorate, pokenav = Pokenav, onCall = onCall, calls = SC.calls, gear = Gear, gearPanel = GearPanel,
                        gps = Gps, marks = env.marks }
end
