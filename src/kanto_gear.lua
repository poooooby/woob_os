-- The Casino (its id still woob_slots), R-Bay and the GTS as Kanto Gear apps, through the hook Kanto Gear offers other mods
-- (exports.modules, api 1). Each is a tile with its own Silph Store listing and opens straight into
-- that app; the full-screen host is the shell's (Sh.openFromGear). Separate from the App Store: the
-- Silph Store says what's on the Gear, the App Store what's on the WoobOS home screen.
--
--   Gear = KantoGear(deps)   deps: find(id) -> mod.find's handle ; open(appId) -> true when it took the
--                            screen ; shown(appId) ; color(appId) -> { r, g, b } ; glyph(G, kind, cx, cy,
--                            size, a, tile) ; log(fmt, ...) ; has(appId) -> this game has that app (nil: all of them)
--   Gear.bind()      (game.ready: at most once, and only if Kanto Gear's there)
--   Gear.bound()     true once Kanto Gear took the specs
--   One more spec never offered (available() false): "woob_battle", shown() while a battle's menu is on the
--   Gear's screen (the option gearMenus, src/gear_panel.lua's battle mode) and while a scene of ours is up (an
--   evolution, a catch's page, a nickname: a controller's buttons are ours then, not the Gear's battle panel's).
--   The Gear stands down while any spec is shown: it draws, pushes and takes input nowhere, and hands its HP
--   boxes back to the game's screen.
--   Gear.specs       what was handed over ; Gear.results[id] = true | the reason it was refused
--   Gear.find        where the hook is looked up (a test swaps it)

local APPS = {
  { app = "slots", id = "woob_slots", label = "R//OCKET.EXE", accent = "amber", glyph = "slots",
    lines = { "SLOTS, CARDS, RACES AND LIVE FIGHTS.", "WIN TICKETS FOR THE PRIZE CORNER." },
    words = {
      de = { "SLOTS, KARTEN, RENNEN UND LIVE-KÄMPFE.", "GEWINNE TICKETS FÜR DIE PREISECKE." },
      es = { "TRAGAPERRAS, CARTAS, CARRERAS Y COMBATES.", "GANA FICHAS PARA EL RINCÓN DE PREMIOS." },
      fr = { "MACHINES, CARTES, COURSES ET COMBATS.", "GAGNEZ DES TICKETS POUR LES LOTS." },
      it = { "SLOT, CARTE, CORSE E LOTTE DAL VIVO.", "VINCI BIGLIETTI PER L'ANGOLO PREMI." },
      ja = { "スロット カード レース ライブバトル", "チケットを あつめて けいひんと こうかん" },
    } },
  { app = "auction", id = "woob_rbay", label = "R-BAY", accent = "red", glyph = "rocket",
    lines = { "TEAM ROCKET'S POKÉMON AUCTIONS.", "BID AGAINST OTHER TRAINERS." },
    words = {
      de = { "TEAM ROCKETS POKÉMON-AUKTIONEN.", "BIETE GEGEN ANDERE TRAINER." },
      es = { "LAS SUBASTAS DEL TEAM ROCKET.", "PUJA CONTRA OTROS ENTRENADORES." },
      fr = { "LES ENCHÈRES DE LA TEAM ROCKET.", "ENCHÉRISSEZ CONTRE D'AUTRES DRESSEURS." },
      it = { "LE ASTE DEL TEAM ROCKET.", "FAI OFFERTE CONTRO ALTRI ALLENATORI." },
      ja = { "ロケットだんの オークション", "ほかの トレーナーと きそって おとす" },
    } },
  { app = "gts", id = "woob_gts", label = "GTS", accent = "blue", glyph = "globe",
    lines = { "WONDER TRADE AND TRADE LISTINGS", "WITH TRAINERS AROUND THE WORLD." },
    words = {
      de = { "WUNDERTAUSCH UND TAUSCHANGEBOTE", "MIT TRAINERN AUS ALLER WELT." },
      es = { "INTERCAMBIO MILAGRO Y ANUNCIOS", "CON ENTRENADORES DE TODO EL MUNDO." },
      fr = { "ÉCHANGE MIRACLE ET OFFRES", "AVEC DES DRESSEURS DU MONDE ENTIER." },
      it = { "SCAMBIO PRODIGIOSO E ANNUNCI", "CON ALLENATORI DI TUTTO IL MONDO." },
      ja = { "ミラクルこうかんと こうかんリスト", "せかいじゅうの トレーナーと" },
    } },
}
local GREY = { 128, 132, 140 }

return function(deps)
  local Gear = { specs = {}, results = {}, find = deps.find }
  local bound = false

  local function specOf(it)
    local translations = {}
    for code, lines in pairs(it.words) do
      translations[code] = { [it.lines[1]] = lines[1], [it.lines[2]] = lines[2] }
    end
    return {
      id = it.id, label = it.label, category = "GAMES", accent = it.accent,
      description = { it.lines[1], it.lines[2] },
      translations = translations,
      icon = function(x, y, grey)
        local G = love.graphics
        local tile = grey and GREY or deps.color(it.app) or GREY
        G.setColor(tile[1] / 255, tile[2] / 255, tile[3] / 255, 1)
        G.rectangle("fill", x, y, 24, 24, 5, 5)
        deps.glyph(G, it.glyph, x + 12, y + 12, 24, 1, tile)
        G.setColor(1, 1, 1, 1)
      end,
      available = function(ctx) return ctx ~= nil and (deps.has == nil or deps.has(it.app) == true) end,
      shown = function() return deps.shown(it.app) == true end,
      open = function() return deps.open(it.app) == true end,
    }
  end

  -- (the battle's menus: no tile, no listing -- only the Gear standing down while one is up)
  local BATTLE = {
    id = "woob_battle", label = "WOOBOS MENUS", category = "GAMES", accent = "slate",
    description = { "THE BATTLE'S BAG AND POKEMON MENU." },
    icon = function(x, y)
      local G = love.graphics
      G.setColor(GREY[1] / 255, GREY[2] / 255, GREY[3] / 255, 1)
      G.rectangle("fill", x, y, 24, 24, 5, 5)
      G.setColor(1, 1, 1, 1)
    end,
    available = function() return false end,
    shown = function() return deps.shown("battle") == true or deps.shown("scene") == true end,
    open = function() return false end,
  }
  function Gear.bound() return bound end

  function Gear.bind()
    if bound then return end
    local handle = Gear.find and Gear.find("kanto_gear")
    local modules = handle and handle.exports and handle.exports.modules
    if not (modules and modules.api == 1 and type(modules.register) == "function") then return end
    bound = true
    for _, it in ipairs(APPS) do
      local spec = specOf(it)
      Gear.specs[#Gear.specs + 1] = spec
      local ok, accepted, why = pcall(modules.register, spec)
      if ok and accepted then
        Gear.results[it.id] = true
      else
        local reason = tostring(ok and why or accepted)
        Gear.results[it.id] = reason
        if deps.log then deps.log("Kanto Gear refused %s: %s", it.id, reason) end
      end
    end
    Gear.specs[#Gear.specs + 1] = BATTLE
    local ok, accepted, why = pcall(modules.register, BATTLE)
    Gear.results[BATTLE.id] = (ok and accepted) and true or tostring(ok and why or accepted)
    if not (ok and accepted) and deps.log then deps.log("Kanto Gear refused %s: %s", BATTLE.id, tostring(ok and why or accepted)) end
  end

  return Gear
end
