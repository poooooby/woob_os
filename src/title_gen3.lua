-- The title menu's game side on FireRed, LeafGreen, Ruby, Sapphire and Emerald (src/titlemenu.lua): FireRed / LeafGreen's
-- list is the boot's own (src.ui.game3.boot, phase "menu"), Ruby / Sapphire's and Emerald's a module at
-- `boot.custom.menu`. Both are stepped by Boot.update, wrapped once: while our page is up it's handed an input that says
-- only what the page chose.
--
--   port = TitleGen3(engine, deps)   deps: game() -> the engine's game ; gameId() ; place(session) ; hp, egg, status
--                                    (a Pokémon's: as src/startpad.lua's) ; art (src/trainercard.lua's Tc.pictures) ; log
--   port.wrap(Ti)

local floor, max, min = math.floor, math.max, math.min
local IDS = { ["CONTINUE"] = "continue", ["NEW GAME"] = "new", ["NEW_GAME"] = "new", ["MYSTERY GIFT"] = "gift",
              ["MYSTERY_GIFT"] = "gift", ["MYSTERY_GIFT2"] = "gift", ["MYSTERY_EVENTS"] = "events", ["OPTION"] = "option",
              ["EXIT"] = "exit" }
-- (their menus' states: with the list up ; with words of its own)
local LIST = { input = true }
local SAY = { save_error = true, battery_error = true, rtc_error = true, invalid_action = true }
local OTHER = { options = true, mystery_gift = true, events = true, closed = true }

return function(engine, deps)
  local port = {}
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(f, ...)
    if ok then return a, b, c, d end
  end
  local function boot()
    local g = deps.game()
    if type(g) ~= "table" or g.phase ~= "boot" or type(g.boot) ~= "table" then return nil end
    if g.boot.phase ~= "menu" then return nil end
    return g.boot, g.boot.custom and g.boot.custom.menu or nil
  end
  local function fading(b) return b.menuFade and call(b.menuFade.fadeActive, b.menuFade) == true end

  function port.game() return deps.gameId() end
  -- the title screen's own logo (src/titlelogo.lua): FireRed / LeafGreen's the boot has loaded ; Ruby / Sapphire's and
  -- Emerald's the name's two halves under it, where the title brings them to rest
  function port.logo()
    local b = boot()
    if not b then return nil end
    if b.titleLogo then return { { b.titleLogo, 0, 0 } } end
    local Kit = engine("src.ui.game3.rse.scene_kit")
    local m = Kit and call(Kit.manifest, "title")
    if type(m) ~= "table" then return nil end
    local function pic(t, key)
      local r = type(t) == "table" and t[key]
      return type(r) == "table" and r.png and call(Kit.image, r.png) or nil
    end
    local logo = pic(m.layers, "logo")
    local left, right = pic(m.sprites, "version_banner_left"), pic(m.sprites, "version_banner_right")
    if not (logo and left and right) then return nil end
    return { { logo, 0, 0 }, { left, 37, 50 }, { right, 101, 50 } }
  end
  function port.at()
    local b, m = boot()
    if not b or b.custom and not m then return nil end
    -- (FireRed / LeafGreen's help over it)
    local Help = engine("src.ui.game3.help_system")
    if Help and Help.isOpen and call(Help.isOpen) then return "other" end
    if m then
      if LIST[m.state] then return "menu" end
      if SAY[m.state] then return (m.errorPrinter or m.printer) and "say" or "wait" end
      return OTHER[m.state] and "other" or "wait"
    end
    if fading(b) or b.fadeThen then return "wait" end
    return b.saveError and "say" or "menu"
  end
  function port.behind()
    local b, m = boot()
    return b ~= nil and m ~= nil and m.state == "options"
  end
  function port.lightOption() return deps.options ~= nil and deps.options() == true end
  function port.rows(list)
    local b, m = boot()
    if not b then return 0 end
    local Boot = engine("src.ui.game3.boot")
    local items = m and m.items or call(Boot.menuItems, b) or {}
    for i, id in ipairs(items) do
      local r = list[i] or {}
      list[i] = r
      r.id, r.label = IDS[id] or "mod", tostring(id)
    end
    return #items
  end
  function port.index()
    local b, m = boot()
    return m and m.cursor or b and b.menuIndex or 1
  end
  function port.set(i)
    local b, m = boot()
    if m then
      m.cursor = i
      call(m._fixScroll, m)
    elseif b then
      b.menuIndex = i
      b.menuScroll = i >= 4 and 4 or 0
    end
  end

  -- what a broken save, a dead battery, ... says: the cart's own words, whole
  local said, saidFor
  local function plain(key)
    local R = engine("src.core.game3.rom_text")
    local s = R and call(R.plain, key) or ""
    return (tostring(s or ""):gsub("\\[npl]", " "):gsub("%s+", " "))
  end
  local KEYS = { invalid = "gText_SaveFileHasBeenDeleted", error = "gText_SaveFileCorrupted" }
  local RS = { save_error = { invalid = "gSaveFileDeletedMessage", error = "gSaveFileCorruptMessage",
                              no_flash = "gBoardNotInstalledMessage" } }
  function port.say()
    local b, m = boot()
    if not b then return nil end
    if not m then
      if saidFor ~= b.saveError then saidFor, said = b.saveError, plain(KEYS[b.saveStatus == "invalid" and "invalid" or "error"]) end
      return said, b.saveError ~= nil and b.saveError.waiting ~= nil
    end
    local p = m.errorPrinter or m.printer
    if saidFor ~= p then
      saidFor = p
      said = plain(m.errorKey or m.state == "rtc_error" and "gBatteryDryMessage" or (RS[m.state] or {})[m.saveStatus] or "")
    end
    return said, p ~= nil and not call(p.isActive, p)
  end

  -- ------- whose save it is: read again from the disk, on a copy of its own
  function port.card()
    local SaveData, Schema = engine("src.core.SaveData"), engine("src.core.game3.save_schema_firered")
    local raw = SaveData and call(SaveData.load)
    if type(raw) ~= "table" or raw.engine ~= "game3" then return nil end
    local s = Schema and call(Schema.fromSaveTable, raw)
    if type(s) ~= "table" then return nil end
    local SM = engine("src.ui.game3.save_menu")
    local c = { name = tostring(s.name or s.playerName or raw.name or ""), money = floor(tonumber(s.money) or 0) }
    local pt = s.playtime or s.playTime or {}
    c.hours, c.minutes = floor(tonumber(pt.hours) or 0), floor(tonumber(pt.minutes) or 0)
    -- (its map's section: the games look it up through a session in play, and there's none yet)
    if not (s.regionMapSectionId or s.mapSec) then
      local g = deps.game()
      local maps = g and g.data and g.data.maps
      local def = maps and s.map and maps[s.map]
      s.regionMapSectionId = def and tonumber(def.regionMapSectionId) or nil
    end
    c.place = deps.place and call(deps.place, s) or nil
    if SM and call(SM.hasDex, s) then c.dex = call(SM.countDex, s) end
    -- (the badges, each by its flag)
    c.badges = {}
    local Flags = engine("src.core.game3.scripting.flags")
    local mask = Flags and SM and tonumber(call(Flags.getBadgesMask, call(SM.flagStore, s))) or 0
    for i = 1, 8 do c.badges[i] = floor(mask / 2 ^ (i - 1)) % 2 == 1 end
    c.mons, c.bars = {}, {}
    for i, mon in ipairs(type(s.party) == "table" and s.party or {}) do
      if i > 6 then break end
      c.mons[i] = mon
      local hp, most = call(deps.hp, mon)
      local e = { k = most and most > 0 and max(0, min(1, (hp or 0) / most)) or 1, egg = call(deps.egg, mon) == true }
      if not e.egg then
        e.lv = tostring(floor(tonumber(mon.level) or 1))
        if e.k > 0 and deps.status then e.st, e.word = call(deps.status, mon) end
      end
      c.bars[i] = e
    end
    c.art = deps.art and call(deps.art, s.gender == 1 or s.gender == "female") or nil
    return c
  end

  -- ------- Boot.update, handed what the page chose
  local Q = { key = nil }
  function Q:wasPressed(k) return k == self.key end
  function Q:isDown() return false end
  local KEY = { pick = "a", ok = "a", back = "b" }
  function port.wrap(Ti)
    local Boot = engine("src.ui.game3.boot")
    if not (Boot and Boot.update) then return false end
    local slot = rawget(Boot, "__woobOsTitle")
    if not slot then
      slot = { orig = Boot.update }
      Boot.__woobOsTitle = slot
      Boot.update = function(state, input, dt)
        if slot.impl then return slot.impl(state, input, dt) end
        return slot.orig(state, input, dt)
      end
    end
    local through
    slot.impl = function(state, input, dt)
      if type(state) ~= "table" or state.phase ~= "menu" or not Ti.isUp() then return slot.orig(state, input, dt) end
      local ok, does = pcall(Ti.step, input)
      Q.key = ok and KEY[does] or nil
      -- (FireRed / LeafGreen's words on a broken save come in pages; ours shows them whole, so one OK is all of them)
      local e = state.saveError
      if e and does == "ok" then through = e end
      if through and through == e then
        if e.waiting then Q.key = "a"
        elseif tonumber(e.total) and e.revealed < e.total - 1 then e.revealed, e.delay = e.total - 1, 0 end
      else through = nil end
      return slot.orig(state, Q, dt)
    end
    return true
  end
  return port
end
