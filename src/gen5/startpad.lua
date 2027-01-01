-- The START menu and SAVE for touch on Black / White (src/gen4/startpad.lua's there): the game's own field menu (the
-- engine's src/core/game5/Menu.lua) and its report (SaveWindow.lua, which waits in the game's event) in the shape
-- src/startpad.lua and src/savepad.lua drive on the Game Boy Advance games, so the sheet, its order, its touches and its
-- save page are the same ones.
--
--   Fm = StartGen5(H, Gd, deps)   deps: T, log, now(), wanted() -> the option ; low() -> ours are on the player's second
--     screen (src/ds/lower.lua) | nil
--   Fm.engine(name)   what those two ask the engine for: the menu, the save screen, the stack
--   Fm.what() -> "menu" | "save" | nil   what there is to draw
--   Fm.wrap(Sp, Sv)   the game's press, update, menu and drawing, once per process (game.ready)
--   Fm.place()        where the player is ; Fm.state() (tests, drivers)
--
-- It decides nothing: a row puts the game's cursor on its button and presses A in the game's own menu. Its Ready list (Y
-- there) and other mods' entries (the game shows those under OPTIONS) are rows here too.
-- The game draws its menu from its mode, so the picture is drawn with one it has no menu for: put in after
-- DSRender.begin, the game's own back at DSHost.hud, before anything else looks (as src/gen5/dialogue.lua's).
-- Both screens shown in the window: the lower one has the game's menu, and it's left alone. On a second screen of the
-- player's own, ours stands there instead while the menu is open, and as it fades into a page or waits under a window of
-- ours ; not open, that screen is the game's (the C-Gear), and a tap on it opens the menu as the game has it.

local floor = math.floor
-- (Menu.lua's buttons, by the number each has in its list: ours, the game's action)
local ROW = { { "pokemon", 1 }, { "pokedex", 3 }, { "bag", 2 }, { "trainer", 7 }, { "save", 4 }, { "option", 5 } }
local LEAVE, READY = 8, 9
-- (the cart's English words as the sheet knows them, to be said in the player's language ; anything else is a
-- translation's, kept)
local OURS = { ["Pokédex"] = "POKéDEX", ["POKÉDEX"] = "POKéDEX", Bag = "BAG", Save = "SAVE", Options = "OPTION", OPTIONS = "OPTION" }
local TEAL = { 0, 164, 156 }
local OUT = "woobOs"         -- (a mode the game has no menu for)
local SAVED = 1.1            -- (seconds "saved" stands)
local YES, NO = 1356, 1361   -- (the game's own sounds for them)

return function(H, Gd, deps)
  local Fm = {}
  local call, T = Gd.call, deps.T
  local impl = { start = nil, save = nil }
  local raw = {}                                        -- (the game's: press, update)
  local keys = {}                                       -- (left, right, select: read once by the sheet's update)
  local input = { wasPressed = function(_, k)
    if not keys[k] then return false end
    keys[k] = nil
    return true
  end }
  local SM = { open = false, cursor = 1, ENTRIES = {}, _data = { exitConfirms = true }, _session = {}, _game = { input = input } }
  local SV = { open = false, cursor = 1, _phase = "confirm", _rse = true, _session = { playtime = {} } }
  local START, SAVING, OTHER = { id = "start" }, { id = "save" }, { id = "other" }
  local built, asking, answer, wrote, saidAt = false, false, nil, false, nil

  -- the game's menu and what of it is up: "menu", "save", or nil ; with it, whether it's only to be seen (second screen)
  local function at()
    local g = H.game()
    if type(g) ~= "table" or g.background ~= "field" or g.stage or g.global or not g.menu or g.menu.recomp then return nil end
    local both = H.both(g)
    if both and not (deps.low and deps.low()) then return nil end
    if g.cover then
      if both and g.cover.view == "menu" and not g.saveWindow then return "menu", g.menu, g, true end
      return nil
    end
    if g.saveWindow then return (g.mode == "confirm" or g.mode == "saving" or g.mode == "dialogue") and "save" or nil, g.menu, g end
    if both then return g.mode == "menu" and "menu" or nil, g.menu, g, g.script ~= nil end
    return g.mode == "menu" and not g.script and "menu" or nil, g.menu, g
  end
  function Fm.what() return (at()) end

  -- ------- the rows
  local function rows(m, g)
    local out = {}
    for _, place in ipairs(m.layout or {}) do
      local r = ROW[place]
      if r then
        local label = m.captions and m.captions[place]
        -- (the game's words for its own: the trainer card's is the player's name)
        label = tostring(label or place == 4 and g.player.name or Gd.clean(call(m.text.get, m.text, 34, ({ 2, 1, 3, 4, 5, 6 })[place]) or ""))
        out[#out + 1] = { id = r[1], place = place, action = r[2], label = place ~= 4 and OURS[label] or label }
      end
    end
    for _, item in ipairs(m.extra or {}) do
      out[#out + 1] = { id = item.id, label = tostring(item.label or ""), glyph = item.glyph, color = item.color, extra = item }
    end
    if g.player.ready then out[#out + 1] = { id = "ready", label = T("start.ready"), color = TEAL, glyph = "cube", ready = true } end
    if not m.hidden then out[#out + 1] = { id = "exit", label = "EXIT", action = LEAVE } end
    return out
  end

  local function sync()
    local what, m, g = at()
    SM.open, SV.open = what ~= nil, what == "save"
    if what ~= "save" then asking = false end
    if not what then return end
    if not built then
      built = true
      SM.ENTRIES = rows(m, g)
      SM.cursor = 1
      for i, e in ipairs(SM.ENTRIES) do if e.action == m.choice then SM.cursor = i end end
    end
    SM._session.party = g.player.party
    -- (a window of ours up on the other screen: nothing here is pressed)
    SM.dim = H.both(g) and H.top() and "all" or nil
    if what == "save" and not asking then SV.show(g) end
  end
  local function top()
    local what, _, up = at()
    if H.top() and not (what and H.both(up)) then return OTHER end
    if what then return what == "save" and SAVING or START end
    local g = H.game()
    if g and (g.background ~= "field" or g.mode ~= "field" and g.mode ~= "fade") then return OTHER end
    return nil
  end
  local stack = { top = top }
  function Fm.engine(name)
    if name == "src.ui.game3.start_menu" then sync() return SM end
    if name == "src.ui.game3.save_menu" then sync() return SV end
    if name == "src.ui.game3.stack" then return stack end
    return nil
  end

  -- ------- pressing the game's own buttons
  local function touched(pad)
    local s = pad and pad.state()
    if not s then return false end
    return s.press ~= nil or s.m ~= nil and s.m.pressId ~= nil
  end
  -- (a tap has had our sound: the game's own isn't played over it)
  local function press(g, key)
    local audio = g.audio
    if not (audio and touched(impl.start)) then return raw.press(g, key) end
    local had = rawget(audio, "effect")
    audio.effect = function() end
    local ok, err = pcall(raw.press, g, key)
    audio.effect = had
    if not ok then error(err, 0) end
  end
  function SM.confirm()
    local what, m, g, still = at()
    local e = what == "menu" and not still and SM.ENTRIES[SM.cursor] or nil
    if not e then return end
    if e.extra then
      if not e.extra.keepOpen then press(g, "b") end
      return e.extra.onSelect(g)
    elseif e.ready then
      return g:menuAction(READY)
    end
    m:focus(e.action)
    return press(g, "a")
  end
  function SM.cancel()
    local what, _, g, still = at()
    if what == "menu" and not still then return press(g, "b") end
  end
  function SM.show() end
  function SM.move() end
  function SM.update() end
  local shown = true           -- (the game's own menu is what's to be seen)
  function SM.draw() shown = true end

  -- ------- SAVE: the game's own report, its question answered
  function SV.show(g)
    asking, answer, wrote, saidAt = true, nil, false, nil
    SV.cursor, SV._phase = 1, "confirm"
    local p = g.player
    local time = floor(tonumber(p.playtime) or 0)
    local s = SV._session
    s.name, s.party = p.name, p.party
    s.playtime.hours, s.playtime.minutes = floor(time / 3600), floor(time / 60) % 60
  end
  local function sound(id)
    local g = H.game()
    if g.audio and not touched(impl.save) then call(g.audio.effect, g.audio, id) end
  end
  function SV.confirm()
    if answer then return end
    if SV._phase == "confirm" then
      sound(SV.cursor == 1 and YES or NO)
      -- (it's written in that very answer: "Saving" is drawn first)
      if SV.cursor == 1 then answer, SV._phase = "yes", "saving_msg" else answer = "no" end
    elseif SV._phase == "saved" or SV._phase == "save_failed" then answer = "on" end
  end
  function SV.cancel()
    if answer then return end
    if SV._phase == "confirm" then
      sound(NO)
      answer = "no"
    elseif SV._phase == "saved" or SV._phase == "save_failed" then answer = "on" end
  end
  function SV.move()
    if SV._phase ~= "confirm" or answer then return end
    SV.cursor = 3 - SV.cursor
    sound(1352)
  end
  -- (its words are on our page: out at once ; a write that went well has its lights first, one that didn't only words)
  function SV.update()
    local what, _, g = at()
    if what ~= "save" then return end
    if g.mode ~= "saving" and g:printing() then g:printAll() end
    if g.mode == "confirm" then
      if answer == "yes" or answer == "no" then
        local yes = answer == "yes"
        answer = nil
        g:resume(yes)
      end
    elseif g.mode == "saving" then SV._phase, wrote = "saving", true
    else
      if not saidAt then SV._phase, saidAt, answer = wrote and "saved" or "save_failed", deps.now(), nil end
      if answer == "on" or wrote and deps.now() - saidAt >= SAVED then
        answer = nil
        g:resume()
      end
    end
  end
  function SV.draw() shown = true end
  function SV.countBadges()
    local k = 0
    for i = 1, 8 do if (H.game().player.badges or {})[i] then k = k + 1 end end
    return k
  end
  -- (the Pokedex is Juniper's gift, the story's fourth step)
  function SV.hasDex() return (tonumber(H.game().player.stage) or 0) >= 4 end
  function SV.countDex()
    local k = 0
    for _, yes in pairs(H.game().player.caught or {}) do if yes then k = k + 1 end end
    return k
  end
  function Fm.place()
    local g = H.game()
    return g and g.player and Gd.placeOf(g.player) or nil
  end

  -- ------- the engine's, stood in for (once per process; a mod loaded again takes the last one's place)
  local on, held = {}, { g = nil }
  local function fingered()
    local C = H.engine("src.core.ds.Companion")
    return C ~= nil and C.mouse ~= nil and call(C.mouse) ~= (love and love.mouse)
  end
  local mine = false           -- (the menu going was ours: neither its last ticks nor its fade are the game's to draw)
  function on.press(inner, g, key, ...)
    local what, _, up, still = at()
    if up ~= g or not what or still then return inner(g, key, ...) end
    if what == "save" and impl.save.isUp() then
      if key == "a" then SV.confirm()
      elseif key == "b" or key == "start" then SV.cancel()
      elseif key == "up" or key == "down" or key == "left" or key == "right" then SV.move() end
      return
    elseif what == "menu" and impl.start.isUp() then
      if key == "y" then return inner(g, key, ...)
      elseif key == "a" then SM.confirm()
      elseif key == "b" or key == "start" or key == "x" then SM.cancel()
      elseif key == "up" or key == "down" then SM.move(key == "up" and -1 or 1)
      else keys[key] = true end
      return
    end
    return inner(g, key, ...)
  end
  function on.update(inner, g, ...)
    inner(g, ...)
    local what, _, up, still = at()
    if up ~= g or still then return end
    if what == "menu" then SM.update() elseif what == "save" then
      sync()
      if impl.save.isUp() then SV.update() end
    end
  end
  function on.begin(inner, m, ...)
    inner(m, ...)
    local g = H.game()
    if not (g and g.menu == m and g.mode == "menu") or not deps.wanted() then return end
    local both = H.both(g)
    if both and not (deps.low and deps.low()) then return end
    keys.left, keys.right, keys.select = nil, nil, nil
    built = false
    sync()
    SM.show()
    -- (opened with a button, not by a finger on that screen: the ring)
    if both and not fingered() and impl.start then impl.start.opened() end
  end
  local function back()
    local g = held.g
    if not g then return end
    held.g = nil
    if g.mode == OUT then g.mode = held.mode end
    if held.window then g.saveWindow = held.window end
    if held.cover then g.cover.view = held.cover end
    if held.closeAt and not g.menu.closeAt then g.menu.closeAt = held.closeAt end
  end
  function on.look(inner, g, ...)
    back()
    inner(g, ...)
    if g ~= H.game() or g.background ~= "field" or not g.menu then return end
    if H.both(g) then
      -- (ours on the second screen: the game's isn't seen sliding off it after)
      if g.menu.closeAt and deps.low and deps.low() then
        held.mode, held.window, held.cover = g.mode, nil, nil
        held.g, held.closeAt, g.menu.closeAt = g, g.menu.closeAt, nil
      end
      return
    end
    local what = at()
    if what then
      sync()
      shown = false
      if what == "save" then SV.draw() else SM.draw() end
      -- (WoobPad or a window of ours over it: the game's menu isn't what's under them either)
      mine = not shown or deps.wanted() and what == "menu" and H.top() ~= nil and H.mine(H.top())
    end
    held.mode, held.window, held.cover, held.closeAt = g.mode, nil, nil, nil
    if not mine then return end
    if what then
      held.g, g.mode = g, OUT
      held.window, g.saveWindow = g.saveWindow, nil
    elseif g.cover and g.cover.view == "menu" then
      held.g, held.cover, g.cover.view = g, "menu", OUT
    end
    if g.menu.closeAt then held.g, held.closeAt, g.menu.closeAt = g, g.menu.closeAt, nil end
  end
  function on.hud(inner, ...)
    back()
    return inner(...)
  end
  function on.draw(inner, ...)
    local ok, err = pcall(inner, ...)
    back()
    if not ok then error(err, 0) end
  end
  function Fm.wrap(Sp, Sv)
    local g = H.game()
    local Game = g and getmetatable(g)
    Game = Game and Game.__index
    local Menu, View = H.engine("src.core.game5.Menu"), H.engine("src.core.game5.View")
    local Render, Host = H.engine("src.mods.DSRender"), H.engine("src.mods.DSHost")
    if not (type(Game) == "table" and Game.press and Game.update and Menu and Menu.begin and View and View.draw and Render and Render.begin
        and Host and Host.hud) then return false end
    local slot = rawget(Game, "__woobOsStart")
    if not slot then
      slot = { raw = {} }
      Game.__woobOsStart = slot
      local function around(cls, name, as)
        local inner = cls[name]
        slot.raw[as] = inner
        cls[name] = function(...)
          local f = slot.on and slot.on[as]
          if f then return f(inner, ...) end
          return inner(...)
        end
      end
      around(Game, "press", "press") around(Game, "update", "update") around(Menu, "begin", "begin")
      around(View, "draw", "draw") around(Render, "begin", "look") around(Host, "hud", "hud")
    end
    raw = slot.raw
    impl.start, impl.save = Sp, Sv
    if not (Sp.wrap() and Sv.wrap()) then return false end
    slot.on = on
    return true
  end
  function Fm.state() return { at = at(), menu = SM, save = SV, answer = answer, mine = mine } end
  return Fm
end
