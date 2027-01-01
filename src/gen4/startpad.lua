-- The START menu and SAVE for touch on HeartGold / SoulSilver: the game's own field menu (the engine's
-- src/core/game4/FieldMenu.lua, and field/Saving.lua over it) in the shape src/startpad.lua and src/savepad.lua drive on
-- the Game Boy Advance games, so the sheet, its order, its touches and its save page are the same ones.
--
--   Fm = StartGen4(H, Gd, deps)   deps: T, log, wanted() -> the option (nothing drawn under the game's menu otherwise) ;
--     low() -> ours are on the player's second screen (src/ds/lower.lua) | nil
--   Fm.engine(name)   what those two ask the engine for: the menu, the save screen, the stack
--   Fm.wrap(Sp, Sv)   the game's menu, once per process (game.ready)
--   Fm.what() -> "menu" | "save" | nil, idle   what there is to draw ; idle: the game's menu isn't open
--   Fm.tick()         an idle key's press carried out, in the game's step
--   Fm.note()         what stands in the money's place: who's ringing, the contest's or the Safari Zone's Balls
--   Fm.state()        (tests, drivers)
--
-- It decides nothing: a row puts the game's cursor on its button and presses A in the game's own menu. What that menu
-- keeps beside its buttons -- the Running Shoes' switch, the two registered items, other mods' entries (the game shows
-- those under OPTIONS) -- are rows here too, so nothing is out of a finger's reach.
-- Both screens shown in the window: the lower one has the game's menu all the time, and it's left alone. On a second
-- screen of the player's own, ours stands there instead, open or not: not open ("idle"), a key is a tap on the game's
-- lower screen where its button is, so what may be pressed when, and a step finished first, is the game's. Its contests,
-- the Safari Zone, the Union Room, a question or a list there: the game's own lower screen.
-- Kanto Gear shows that menu on its own screen: it's drawn there as the game draws it, and its cursor and the sheet's
-- ring are the same one.

local DEX, PARTY, BAG, GEAR, CARD, SAVE, OPTIONS, EXIT, RETIRE = 1, 2, 3, 4, 5, 6, 7, 8, 9
local ID = { [DEX] = "pokedex", [PARTY] = "pokemon", [BAG] = "bag", [GEAR] = "pokegear", [CARD] = "trainer", [SAVE] = "save",
             [OPTIONS] = "option", [EXIT] = "exit", [RETIRE] = "retire" }
local TEAL, GREEN = { 0, 164, 156 }, { 20, 170, 90 }
local SHOES = 1504                                       -- (the sound of the game's own switch)
-- the save's words (the cart's bank 40), by what they mean
local PHASE = { [81] = "confirm", [82] = "overwrite", [15] = "saving_msg", [16] = "saved", [18] = "save_failed" }

return function(H, Gd, deps)
  local Fm = {}
  local call, T = Gd.call, deps.T
  local impl = { start = nil, save = nil }
  local own = {}                                        -- (the game's: new, action, draw, update)
  local keys = {}                                       -- (left, right, select: read once by the sheet's update)
  local input = { wasPressed = function(_, k)
    if not keys[k] then return false end
    keys[k] = nil
    return true
  end }
  local SM = { open = false, cursor = 1, ENTRIES = {}, _data = { exitConfirms = true }, _session = {}, _game = { input = input } }
  local SV = { open = false, cursor = 1, _phase = "confirm", _rse = true, _session = { playtime = {} } }
  local START, SAVING, OTHER = { id = "start" }, { id = "save" }, { id = "other" }
  local builtFor, builtIcons = nil, nil
  local saving, answer, sent = nil, nil, nil            -- (sent: the question already answered, till the next)

  local function Menu() return H.engine("src.core.game4.FieldMenu") end
  -- (the menu the game keeps on its lower screen while none is open)
  local function idle(g)
    if g.list or g.choice or g.unlock or g.dowsing or g.unionUi then return nil end
    if g.prompt and not (g.pages and g.pages[1]) and not call(g.isPrinting, g) then return nil end
    if call(H.engine("src.core.game4.field.Choices").shown, g) then return nil end
    local m = g.lowerMenu
    if type(m) ~= "table" or getmetatable(m) ~= Menu() or m.lower ~= g.player then return nil end
    return m
  end
  -- the game's menu and what of it is up: "menu", "save", or nil ; with it, whether it's the lower screen's own, not open
  local function at()
    local g = H.game()
    if type(g) ~= "table" or g.title or g.battle or g.pc or g.namingScreen or g.fieldPanel then return nil end
    local low = H.both(g)
    if low and not (deps.low and deps.low()) then return nil end
    local m = g.menu
    if low and m == nil then
      m = idle(g)
      if not m or m.contest or m.places then return nil end
      return "menu", m, g, true
    end
    if type(m) ~= "table" or getmetatable(m) ~= Menu() or m.panel or m.recomp or low and (m.contest or m.places) then return nil end
    return m.saving and "save" or "menu", m, g
  end
  function Fm.what()
    local what, _, _, still = at()
    return what, still == true
  end

  -- ------- the rows
  local function rows(m, g)
    local p, out = g.player, {}
    for place = 1, 8 do
      local icon = m.icons[place]
      if icon then
        local id = ID[icon.slot]
        local e = { id = id or "union" .. place, label = tostring(icon.caption or ""), place = place }
        if icon.slot == GEAR then
          if H.padRow then e.id = "woob_watch" end
        elseif not id then e.color, e.glyph = TEAL, "letters" end
        if e.label == "OPTIONS" then e.label = "OPTION" end
        out[#out + 1] = e
      end
    end
    local last = #out
    local function add(e)
      -- (EXIT stays at the foot)
      if out[last] and out[last].id == "exit" then table.insert(out, #out, e) last = #out else out[#out + 1] = e end
    end
    for _, item in ipairs(m.extra or {}) do
      add({ id = item.id, label = tostring(item.label or ""), glyph = item.glyph, color = item.color, extra = item })
    end
    if p.shoes and not call(H.engine("src.core.game4.field.Travel").riding, p) then
      add({ id = "shoes", label = T(p.run and "start.run_on" or "start.run_off"), color = GREEN, glyph = "shoes", shoes = true })
    end
    if p.bag then
      local Rods = H.engine("src.core.game4.field.Fishing").rods or {}
      for slot, item in ipairs(call(H.engine("src.core.game4.field.Registered").list, p) or {}) do
        add({ id = "registered" .. slot, label = tostring(Gd.itemName(Gd.key(item)) or ""), color = TEAL, glyph = Rods[item] and "hook" or "cube", item = slot })
      end
    end
    return out
  end

  -- (its word changed where it stands: the list, and where it's scrolled to, stay)
  local running = nil
  local function shoes(run)
    if running == run then return end
    running = run
    for _, e in ipairs(SM.ENTRIES) do
      if e.shoes then
        e.label = T(run and "start.run_on" or "start.run_off")
        local s = impl.start and impl.start.state()
        for _, t in ipairs(s and s.m.tiles or {}) do
          if t.id == "shoes" then t.label = deps.upper and deps.upper(e.label) or e.label:upper() end
        end
      end
    end
  end
  -- the game's cursor on the button ours is on, and ours on the one touched on Kanto Gear
  local theirs, mine = nil, nil
  local function pair(m)
    if m.lower then return end
    if m.cursor ~= theirs then
      for i, e in ipairs(SM.ENTRIES) do if e.place == m.cursor then SM.cursor = i end end
    elseif SM.cursor ~= mine then
      local e = SM.ENTRIES[SM.cursor]
      if e and e.place then m.cursor = e.place end
    end
    theirs, mine = m.cursor, SM.cursor
  end
  -- (the lower screen's menu stays the same one while the registered items and the shoes come and go)
  local listed = { nil, nil, nil, nil }
  local function changed(g)
    local p = g.player
    local items = p.bag and call(H.engine("src.core.game4.field.Registered").list, p) or nil
    local a, b, c = items and items[1] or false, items and items[2] or false, p.shoes and true or false
    local d = c and call(H.engine("src.core.game4.field.Travel").riding, p) and true or false
    if listed[1] == a and listed[2] == b and listed[3] == c and listed[4] == d then return false end
    listed[1], listed[2], listed[3], listed[4] = a, b, c, d
    return true
  end
  local function sync()
    local what, m, g, still = at()
    SM.open, SV.open = what ~= nil, what == "save"
    SM.idle = still == true
    if not what then return end
    local both = H.both(g)
    SM.word = still and m.confirm or nil
    -- (something of ours up on the other screen: nothing here is pressed)
    SM.dim = both and (H.top() and "all" or still and m.dim and "keys") or nil
    local new = builtFor ~= m or builtIcons ~= m.icons
    if both and changed(g) then new = true end
    if new then
      local opened = both and not still and builtFor ~= m
      builtFor, builtIcons = m, m.icons
      SM.ENTRIES = rows(m, g)
      SM.cursor, theirs, running = 1, nil, g.player.run
      if opened and impl.start then impl.start.opened() end
    end
    pair(m)
    shoes(g.player.run)
    SM._session.party = g.player.party
    if what == "save" and saving ~= m.saving then SV.show(m, g) end
  end
  local function top()
    local what, _, g0 = at()
    if H.top() and not (what and H.both(g0)) then return OTHER end
    if what then return what == "save" and SAVING or START end
    local g = H.game()
    if g and (g.menu or g.pc or g.battle or g.title or g.namingScreen) then return OTHER end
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
  local function touched()
    local s = impl.start and impl.start.state()
    return s ~= nil and s.press ~= nil
  end
  -- (a tap has had our sound: the game's own isn't played over it)
  local function press(m, g, key)
    if not touched() then return own.action(m, g, key) end
    local had = rawget(g, "effect")
    g.effect = function() end
    local ok, err = pcall(own.action, m, g, key)
    g.effect = had
    if not ok then error(err, 0) end
  end
  -- ------- not open, on the lower screen: a tap on the game's own, where that button is
  local through, later = false, nil                     -- (later: another mod's entry, the step finished first)
  local WAIT = 1                                        -- (seconds it waits for that)
  local function clock() return deps.now and deps.now() or 0 end
  local function tap(g, x, y, mute)
    local had = rawget(g, "effect")
    if mute then g.effect = function() end end
    through = true
    local ok, err = pcall(Menu().touchLower, g, x, y)
    through = false
    if mute then g.effect = had end
    if not ok then error(err, 0) end
  end
  local function free(g) return not (g.fade or g.unlock or g.dialog or g.events and g.events.thread) end
  local function still(e, g)
    if e.place then return tap(g, (e.place <= 4 and 24 or 104) + 20, 42 + (e.place - 1) % 4 * 40, true)
    elseif e.shoes then return tap(g, 210, 110)
    elseif e.item then return tap(g, 229, e.item == 1 and 24 or 62)
    elseif e.extra and free(g) then
      later = { e = e.extra, till = clock() + WAIT }
      g.route = nil
    end
  end
  function Fm.tick()
    local what, _, g, idling = at()
    if not idling then later = nil return end
    SM.update()
    if later and (not free(g) or clock() > later.till) then later = nil end
    if later and not g.motion then
      local e = later.e
      later = nil
      return e.onSelect(g)
    end
  end
  function SM.confirm()
    local what, m, g, idling = at()
    local e = what == "menu" and SM.ENTRIES[SM.cursor] or nil
    if not e then return end
    if idling then return still(e, g) end
    if e.place then
      m.cursor = e.place
      return press(m, g, "z")
    elseif e.shoes then
      g.player.run = not g.player.run
      H.sfx(SHOES)
      shoes(g.player.run)
    elseif e.item then
      g.menu = nil
      return H.engine("src.core.game4.field.Registered").use(g, e.item)
    elseif e.extra then
      -- (as the game's OPTIONS does with it)
      if not e.extra.keepOpen then g.menu = nil end
      return e.extra.onSelect(g)
    end
  end
  function SM.cancel()
    local what, m, g, idling = at()
    if idling then return tap(g, 210, 166) end
    if what == "menu" then return press(m, g, "x") end
  end
  function SM.show() end
  function SM.move() end
  function SM.update() end
  function SM.draw()
    local _, m, g = at()
    if m then return own.draw(m, g) end
  end

  -- ------- SAVE: the game's own script, its questions answered
  function SV.show(m, g)
    saving, answer, sent = m.saving, nil, nil
    SV.cursor, SV._phase = 1, "confirm"
    local p = g.player
    local time = math.floor(tonumber(p.playtime) or 0)
    local s = SV._session
    s.name, s.party = p.name, p.party
    s.playtime.hours, s.playtime.minutes = math.floor(time / 3600), math.floor(time / 60) % 60
    -- (what it says is how it goes: its words asked for by number)
    local text = saving.text
    local ask = text.message
    text.message = function(self, bank, id, ...)
      if bank == 40 and PHASE[id] then
        SV._phase = PHASE[id]
        if id == 82 then SV.cursor = 1 end
      end
      return ask(self, bank, id, ...)
    end
  end
  function SV.confirm()
    if sent == SV._phase then return end
    if SV._phase == "save_failed" then answer = "on" else answer = SV.cursor == 1 and "yes" or "no" end
  end
  function SV.cancel()
    if sent == SV._phase then return end
    answer = SV._phase == "save_failed" and "on" or "no"
  end
  function SV.move() if saving then SV.cursor = 3 - SV.cursor call(H.sfx, 1500) end end
  -- (its words are on our page: typed out at once, and a question answered as soon as it stands)
  function SV.update(m, dt)
    local s = m.saving
    if s and s.message and s.message.text then s.message.shown = #s.message.text end
    if s and answer then
      if s.prompt then
        s.prompt.no = answer == "no"
        s:action("z")
        answer, sent = nil, SV._phase
      elseif answer == "on" then
        s:action("z")
        answer = nil
      end
    elseif s and s.prompt and sent ~= SV._phase then s.prompt.no = SV.cursor == 2 end
    return own.update(m, dt)
  end
  function SV.draw()
    local _, m, g = at()
    if m then return own.draw(m, g) end
  end
  function SV.countBadges() local g = H.game() return tonumber(g.player.badges) or 0 end
  function SV.hasDex() local g = H.game() return g.player.dex and true or false end
  function SV.countDex()
    local k = 0
    for _, yes in pairs(H.game().player.caught or {}) do if yes then k = k + 1 end end
    return k
  end

  function Fm.note()
    local g = H.game()
    if type(g) ~= "table" or not g.player then return nil end
    local ring = call(H.engine("src.core.game4.field.Phone").ringing, g)
    if ring then
      local who = call(H.engine("src.core.game4.Gear").callerName, g, ring.contact)
      if who then return T.f("call.incoming", tostring(who)) end
    end
    local p = g.player
    local balls = p.contest and p.contest.balls
    local Zone = H.engine("src.core.game4.safari.Zone")
    if Zone and call(Zone.active, p) then balls = call(Zone.balls, p) end
    if not tonumber(balls) then return nil end
    return tostring(call(g.dialogue.message, g.dialogue, 196, 32) or "") .. " " .. tostring(call(g.dialogue.message, g.dialogue, 196, 31, { tostring(balls) }) or balls)
  end

  -- ------- the engine's menu, stood in for (once per process; a mod loaded again takes the last one's place)
  local on = {}
  function on.new(inner, g, ...)
    H.padRow = nil
    local m = inner(g, ...)
    if not H.both(g) and deps.wanted() then
      keys.left, keys.right, keys.select = nil, nil, nil
      builtFor = nil
      SM.show()
      -- (the field stays under the keys, not the menu's own ground)
      m.overField = true
    end
    return m
  end
  function on.action(inner, m, g, key)
    local what, up = at()
    if through or what == nil or up ~= m then return inner(m, g, key) end
    if key == "return" or key == "space" then key = "z" elseif key == "backspace" then key = "x" end
    if what == "save" and impl.save.isUp() then
      if key == "z" then return SV.confirm()
      elseif key == "x" or key == "escape" then return SV.cancel()
      elseif key == "up" or key == "down" or key == "left" or key == "right" then return SV.move() end
      return
    elseif what == "menu" and impl.start.isUp() then
      if key == "z" then SM.confirm()
      elseif key == "x" or key == "escape" then SM.cancel()
      elseif key == "up" or key == "down" then SM.move(key == "up" and -1 or 1)
      elseif key == "left" or key == "right" or key == "select" then keys[key] = true end
      return
    end
    return inner(m, g, key)
  end
  function on.update(inner, m, dt)
    local what, up = at()
    if up == m then
      if deps.wanted() then m.overField = true end
      if what == "save" then
        if saving ~= m.saving then sync() end
        if impl.save.isUp() then return SV.update(m, dt) end
      else
        inner(m, dt)
        return SM.update()
      end
    elseif m.overField then m.overField = nil end
    return inner(m, dt)
  end
  function on.draw(inner, m, g)
    local what, up = at()
    if what and up == m and not g.dualScreen then return (what == "save" and SV or SM).draw() end
    return inner(m, g)
  end
  function Fm.wrap(Sp, Sv)
    local M = Menu()
    if not (M and M.new and M.action and M.update and M.draw and M.isRoot) then return false end
    local slot = rawget(M, "__woobOsStart")
    if not slot then
      slot = { own = {} }
      M.__woobOsStart = slot
      for _, name in ipairs({ "new", "action", "update", "draw" }) do
        local inner = M[name]
        slot.own[name] = inner
        M[name] = function(...)
          local f = slot.on and slot.on[name]
          if f then return f(inner, ...) end
          return inner(...)
        end
      end
    end
    own = slot.own
    impl.start, impl.save = Sp, Sv
    if not (Sp.wrap() and Sv.wrap()) then return false end
    slot.on = on
    return true
  end
  function Fm.state() return { at = at(), menu = SM, save = SV, answer = answer } end
  return Fm
end
