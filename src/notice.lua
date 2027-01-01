-- Update notices (every game): something the player should hear about once, after an update brings it. The first
-- time they're free in the field (a moment after: the screen's fade done), the newest notice not yet seen opens full
-- screen over the field (the app "notice", never on the grid; src/apps/notice.lua). Seen ids are kept in Settings
-- "noticesSeen" (comma-separated; the installation's, not a save's), marked as soon as the player answers: it never
-- shows again, even if the game closes on its last page. A new notice is a new id here (and its words).
-- The look's notice asks which parts of it to use: the answers are the real mod options, set as the mod list's own screen sets
-- them (the engine's src.mods.ManagerState setOption: the options the loader reads, saved to options.lua,
-- mod.options_changed), so START > OPTIONS > MODS > WoobOS shows them and changes them after. The options are every
-- game's at once: with all of it chosen, the ones this game hasn't got too. The touch ones only where it's played by
-- touch alone.
--
-- The theme is one of them, a choice (`themes`): tried on the page itself as it's gone through (No.try: nothing kept),
-- kept only by the answer, as the mod option and Settings > Display's both.
--
--   No = notice(engine, deps)   deps: Sh ; Settings ; modId ; session() ; modern() ; option(key) -> on? ;
--                               kit ; faces (src/typefaces.lua) ; setSetting(key, v) ;
--                               set(key, value, game) (the DS games: how an option is set there) ;
--                               has(key) -> has this game got it ; touch() -> played by touch alone ; log(fmt, ...)
--   No.NOTICES = { { id, was, mark, features = { { key, icon, color, touch } }, titleKey, ... } }
--                               was: the notice it takes the place of ; mark: kept among the seen ids with its own (the
--                               Title Menu was on as it was asked about: src/options_tree.lua, keepNo)
--   No.pending() -> the newest unseen notice, or nil
--   No.features(n) -> those this game has, in order ; No.asks(n) -> one of them is off: there's something to ask
--   No.theme() -> the theme in force ; No.try(name | nil) (nil: the real one back) ; No.trial: the one being tried
--   No.step(game) (each frame: cheap; opens one when it's time) ; No.answer(n, picks, game) ; No.tell(n) (seen, nothing
--   set) ; No.seen(id) ; No.now: the clock (tests swap it)

return function(engine, deps)
  local No = {}
  local Settings = deps.Settings

  No.NOTICES = {
    { id = "newLook-1", was = "modernMenus-1", mark = "titleMenu-1", titleKey = "notice.look.title",
      onKey = "notice.look.on", offKey = "notice.look.off", afterKey = "notice.look.after",
      features = {
        { key = "theme", color = { 88, 86, 214 }, themes = { "light", "dark", "oled", "heartGold", "soulSilver", "white", "black", "retro", "retroDark" },
          words = { light = "settings.themeLight", dark = "settings.themeDark", oled = "settings.themeOled",
                    heartGold = "settings.themeHeartGold", soulSilver = "settings.themeSoulSilver",
                    white = "settings.themeWhite", black = "settings.themeBlack",
                    retro = "settings.themeRetro", retroDark = "settings.themeRetroDark" } },
        { key = "modernMenus", icon = "bag", color = { 30, 116, 255 } },
        { key = "battleUi", icon = "flame", color = { 226, 62, 58 } },
        { key = "dialogueBoxes", icon = "speech", color = { 20, 160, 92 } },
        { key = "titleMenu", icon = "screen", color = { 136, 76, 226 } },
        { key = "touchBattle", icon = "controller", color = { 234, 120, 20 }, touch = true },
        { key = "touchStart", icon = "glove", color = { 0, 150, 170 }, touch = true },
      } },
  }
  No.WAIT = 1.5   -- (seconds free in the field before it opens)

  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end
  function No.now() return love and love.timer and love.timer.getTime() or os.clock() end

  local function seenSet()
    local out = {}
    local v = Settings and Settings.get("noticesSeen", "") or ""
    for id in tostring(v):gmatch("[^,]+") do out[id] = true end
    return out
  end
  function No.seen(id) return seenSet()[id] == true end

  function No.pending()
    local seen = seenSet()
    for i = #No.NOTICES, 1, -1 do
      local n = No.NOTICES[i]
      if not seen[n.id] then return n end
    end
    return nil
  end

  local function markSeen(id)
    if not Settings or No.seen(id) then return end
    local v = tostring(Settings.get("noticesSeen", "") or "")
    Settings.set("noticesSeen", v == "" and id or (v .. "," .. id))
  end

  -- (the mod option, as the mod list's screen sets it ; set: env.setOption, where the game isn't what holds the options)
  local function setOption(game, key, value)
    if deps.set then return game ~= nil and deps.set(key, value, game) == true end
    local MS = engine("src.mods.ManagerState")
    if not (MS and MS.new and game) then return false end
    local ok, err = pcall(function() MS.new(game):setOption(deps.modId, key, value) end)
    if not ok then log("the notice couldn't set %s: %s", tostring(key), tostring(err)) end
    return ok
  end

  local function touch() return deps.touch ~= nil and deps.touch() == true end
  function No.features(n)
    local out = {}
    for _, f in ipairs(n and n.features or {}) do
      if (not f.touch or touch()) and (f.themes and deps.kit or not f.themes and (deps.has == nil or deps.has(f.key))) then out[#out + 1] = f end
    end
    return out
  end
  function No.asks(n)
    for _, f in ipairs(No.features(n)) do
      if not f.themes and not (deps.option and deps.option(f.key)) then return true end
    end
    return false
  end
  function No.theme() return deps.kit and deps.kit.themeName() or "light" end
  local real = nil
  function No.try(name)
    local K, Tf = deps.kit, deps.faces
    if not K or name == nil and not No.trial then return end
    if not No.trial then real = K.themeName() end
    No.trial = name
    K.setTheme(name or real)
    -- (the face follows only from one style of theme to another, as when the theme's really changed)
    local want = nil
    if name and K.styleOf(name) ~= K.styleOf(real) then want = K.styleOf(name) or false end
    if Tf and Tf.try and Tf.try(want) then K.resetFaces() end
  end
  local function answered(n)
    markSeen(n.id)
    if n.mark then markSeen(n.mark) end
  end
  function No.tell(n) if n then answered(n) end end

  -- what the player chose: picks[key] true / false (the theme: its name) for each of No.features(n) (nil: none of it, "not now"). Only what
  -- differs from how it is gets set; the notice is seen first -> how many were set. All of it on: the other games' too.
  -- Not now leaves everything as it was, and whoever never answered the notice before this one keeps the game's own
  -- menus (Modern Menus is on until told).
  function No.answer(n, picks, game)
    if not n then return 0 end
    game = game or No.game
    No.try(nil)
    local before = n.was and No.seen(n.was)
    answered(n)
    if not picks then
      if not before then setOption(game, "modernMenus", false) end
      return 0
    end
    local all, count = true, 0
    for _, f in ipairs(No.features(n)) do
      local want = picks[f.key] == true
      if f.themes then
        local v = picks[f.key]
        if v and v ~= No.theme() then
          setOption(game, f.key, v)
          if deps.setSetting then deps.setSetting(f.key, v) end
          count = count + 1
        end
        want = nil
      else all = all and want end
      if want ~= nil and want ~= (deps.option ~= nil and deps.option(f.key)) then
        if setOption(game, f.key, want) then count = count + 1 end
      end
    end
    if all then
      for _, f in ipairs(n.features or {}) do
        if not f.touch and not f.themes and deps.has and not deps.has(f.key) then setOption(game, f.key, true) end
      end
    end
    return count
  end

  -- each frame: free in the field for a moment with one unseen -> open it (once this run; nothing more to
  -- check after it's been answered)
  local freeSince, done, nextLook = nil, false, 0
  function No.step(game)
    if done then return end
    local Sh = deps.Sh
    if not (Sh and Sh.free and Sh.openFull) then return end
    -- (Modern UI off: nothing to ask about)
    if deps.modern and not deps.modern() then return end
    local t = No.now()
    if not Sh.free(game) then freeSince = nil return end
    if not freeSince then freeSince = t end
    if t - freeSince < No.WAIT or t < nextLook then return end
    nextLook = t + 1
    local n = No.pending()
    if not n then done = true return end
    No.game = game
    local okS, s = pcall(deps.session)
    local ok, opened = pcall(Sh.openFull, "notice", okS and s or nil, nil, nil,
      { fade = true, chrome = false, noHints = true, notice = n })
    if ok and opened then done = true
    elseif not ok then log("the notice couldn't open: %s", tostring(opened)) end
  end

  return No
end
