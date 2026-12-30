-- Update notices (every game): something the player should hear about once, after an update brings it. The first
-- time they're free in the field (a moment after: the screen's fade done), the newest notice not yet seen opens full
-- screen over the field (the app "notice", never on the grid; src/apps/notice.lua). Seen ids are kept in Settings
-- "noticesSeen" (comma-separated; the installation's, not a save's), marked as soon as the player answers: it never
-- shows again, even if the game closes on its last page. A new notice is a new id here (and its words).
-- The look's notice asks whether to use it: the answer is the real mod options, set as the mod list's own screen sets
-- them (the engine's src.mods.ManagerState setOption: the options the loader reads, saved to options.lua,
-- mod.options_changed), so START > OPTIONS > MODS > WoobOS shows them and changes them after. The options are every
-- game's at once: Yes sets the ones this game hasn't got too. The touch ones only where it's played by touch alone.
--
--   No = notice(engine, deps)   deps: Sh ; Settings ; modId ; session() ; modern() ; option(key) -> on? ;
--                               has(key) -> has this game got it ; touch() -> played by touch alone ; log(fmt, ...)
--   No.NOTICES = { { id, was, features = { { key, icon, color, touch } }, titleKey, bodyKey, ... } }
--                               was: the notice it takes the place of
--   No.pending() -> the newest unseen notice, or nil
--   No.features(n) -> those this game has, in order ; No.asks(n) -> one of them is off: there's something to ask
--   No.step(game) (each frame: cheap; opens one when it's time) ; No.answer(n, yes, game) ; No.tell(n) (seen, nothing
--   set) ; No.seen(id) ; No.now: the clock (tests swap it)

return function(engine, deps)
  local No = {}
  local Settings = deps.Settings

  No.NOTICES = {
    { id = "newLook-1", was = "modernMenus-1", titleKey = "notice.look.title", bodyKey = "notice.look.body",
      onKey = "notice.look.on", offKey = "notice.look.off", afterKey = "notice.look.after",
      features = {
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

  -- (the mod option, as the mod list's screen sets it)
  local function setOption(game, key, value)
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
      if (not f.touch or touch()) and (deps.has == nil or deps.has(f.key)) then out[#out + 1] = f end
    end
    return out
  end
  function No.asks(n)
    for _, f in ipairs(No.features(n)) do
      if not (deps.option and deps.option(f.key)) then return true end
    end
    return false
  end
  function No.tell(n) if n then markSeen(n.id) end end

  -- the player's answer: the options set, the notice seen (before its last page shows). No leaves everything as it
  -- was: whoever never answered the notice before this one keeps the game's own menus (Modern Menus is on until told)
  function No.answer(n, yes, game)
    if not n then return end
    game = game or No.game
    if yes then
      for _, f in ipairs(n.features or {}) do
        if not f.touch or touch() then setOption(game, f.key, true) end
      end
    elseif not (n.was and No.seen(n.was)) then
      setOption(game, "modernMenus", false)
    end
    markSeen(n.id)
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
