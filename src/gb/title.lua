-- The title menu's game side on Red / Blue / Yellow and Gold / Silver / Crystal (src/titlemenu.lua, whose header has the
-- port's shape). Red / Blue / Yellow's list is a plain Menu that TitleState.openMenu puts up: known by catching it there,
-- its rows by the list the game made before any mod's hook. Gold / Silver / Crystal's is a screen of its own (MainMenu).
-- Both leave the moment a row is chosen, so the page goes dark first (`slow`).
--
--   port = GbTitle(H, Gd, deps)   H: src/gb/host.lua ; Gd: src/gb/data.lua ; deps: T, card() -> src/gb/trainercard.lua,
--                                 place(mapId), status(mon) -> id, word ; options() -> OPTIONS from here is ours ;
--                                 optionsOpen() ; log
--   port.wrap(Ti)

local max, min, floor = math.max, math.min, math.floor

return function(H, Gd, deps)
  local gen, engine = H.gen, H.engine
  local port = { slow = true, noBack = gen == 2 }
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
  end
  local IDS = { continue = "continue", new = "new", option = "option", exit = "exit" }

  -- the list that's up: Gen 1's as openMenu left it, Gen 2's the screen itself
  local one, title, tagged = nil, nil, setmetatable({}, { __mode = "k" })
  local function stack()
    local g = H.game()
    return g and g.stack, g
  end
  local function find()
    local st = stack()
    if type(st) ~= "table" or type(st.states) ~= "table" then return nil end
    local M2 = gen == 2 and engine("src.ui.gen2.MainMenu") or nil
    for i = #st.states, 1, -1 do
      local s = st.states[i]
      if gen == 2 and M2 and getmetatable(s) == M2 or gen == 1 and one and s == one then return s, i == #st.states end
    end
    if gen == 1 then one = nil end
    return nil
  end
  local function items(s) return gen == 2 and s.list and s.list.items or s.items or {} end

  function port.game() return H.gameId() end
  -- the title screen's own logo (src/titlelogo.lua): Gold / Silver's on its flat sky ; Red / Blue / Yellow's is four
  -- greys with the version beside it, no picture of its own
  function port.logo()
    if gen ~= 2 then return nil end
    local g = H.game()
    local d = g and g.titleData
    local Assets = engine("src.render.Assets")
    local image = type(d) == "table" and d.image and Assets and call(Assets.image, d.image)
    if not image then return nil end
    return { { image, 0, 0 } }, d.layout ~= "crystal_title"
  end
  function port.at()
    local s, top = find()
    if not s then return nil end
    if not top then return "other" end
    if gen == 2 and s.phase ~= "menu" then return "other" end
    return "menu"
  end
  function port.behind() return deps.optionsOpen ~= nil and deps.optionsOpen() == true and find() ~= nil end
  function port.lightOption() return deps.options ~= nil and deps.options() == true end
  function port.rows(list)
    local s = find()
    if not s then return 0 end
    local its = items(s)
    for i, it in ipairs(its) do
      local r = list[i] or {}
      list[i] = r
      r.id = gen == 2 and IDS[it.value] or gen == 1 and tagged[it] or "mod"
      r.label = Gd.title(tostring(it.label or ""))
    end
    return #its
  end
  function port.index()
    local s = find()
    return s and (gen == 2 and s.list.index or s.index) or 1
  end
  function port.set(i)
    local s = find()
    if not s then return end
    if gen == 2 then
      s.list.index = i
      call(s.list.ensureVisible, s.list)
    else
      s.index = i
      call(s.clampScroll, s)
    end
  end
  function port.say() return nil end

  -- ------- whose save it is
  function port.card()
    local s, _ = find()
    local g = H.game()
    if not (s and g) then return nil end
    local save
    if gen == 2 then save = s.save
    else
      local SaveData = engine("src.core.SaveData")
      save = SaveData and call(SaveData.load) or nil
    end
    if type(save) ~= "table" then return nil end
    -- (the trainer card's own reading of it, the game standing by with this save in it)
    local Tc = deps.card and deps.card()
    local as = setmetatable({ save = save }, { __index = g })
    local got = Tc and call(Tc.read, as) or nil
    local player = type(save.player) == "table" and save.player or {}
    local c = { name = got and got.name or tostring(player.name or ""), money = got and got.money or 0,
                hours = got and got.hours or 0, minutes = got and got.minutes or 0 }
    if got and got.dex and (got.dex.seen or 0) > 0 then c.dex = got.dex.caught end
    local at = player.map
    if gen == 2 then at = type(save.position) == "table" and save.position.map or nil end
    c.place = at and deps.place and call(deps.place, at) or nil
    -- (the badges in a row: Kanto's after Johto's once there's one of them)
    c.badges = {}
    for n, set in ipairs(got and got.sets or {}) do
      if n == 1 or got.kantoStarted then
        for _, b in ipairs(set.badges) do c.badges[#c.badges + 1] = b.have == true end
      end
    end
    local art = got and got.art
    if art then
      -- (Gen 2's: a portrait whose white is clear, so on a pale panel ; badges that fill their 16 dots)
      c.art = { portrait = art.portrait, pale = gen == 2, badgeK = gen == 2 and 0.8 or nil,
                badge = function(_, i, ...) return art.badge(i > 8 and 2 or 1, (i - 1) % 8 + 1, ...) end }
    end
    c.mons, c.bars = {}, {}
    for _, mon in ipairs(type(save.party) == "table" and save.party or {}) do
      if #c.mons >= 6 then break end
      if type(mon) == "table" and mon.species then
        local most = Gd.maxHp(mon) or 0
        local e = { k = most > 0 and max(0, min(1, Gd.hp(mon) / most)) or 1, egg = Gd.isEgg(mon) }
        if not e.egg then
          e.lv = tostring(floor(Gd.level(mon)))
          if e.k > 0 and deps.status then e.st, e.word = call(deps.status, mon) end
        end
        c.mons[#c.mons + 1], c.bars[#c.bars + 1] = mon, e
      end
    end
    return c
  end

  -- ------- what the page chose, done in the game's own list
  local Q = { key = nil }
  function Q:wasPressed(k) return k == self.key end
  function Q:isDown() return false end

  local function wrap2(Ti)
    local M = engine("src.ui.gen2.MainMenu")
    if not (M and M.update and M.choose) then return false end
    local slot = rawget(M, "__woobOsTitle")
    if not slot then
      slot = { orig = M.update }
      M.__woobOsTitle = slot
      M.update = function(self, dt)
        if slot.impl then return slot.impl(self, dt) end
        return slot.orig(self, dt)
      end
    end
    slot.impl = function(self, dt)
      if self.phase ~= "menu" or not Ti.isUp() then return slot.orig(self, dt) end
      local ok, does = pcall(Ti.step, self.game and self.game.input)
      if not ok or does ~= "pick" then return end
      local it = self.list.items[self.list.index]
      -- (CONTINUE: the page has shown whose save it is, so not asked again)
      if it and it.value == "continue" and self.onContinue and self.save then return self.onContinue(self.save) end
      if it and self.list.onChoose then return self.list.onChoose(it.value, self.list.index) end
    end
    return true
  end

  local function wrap1(Ti)
    local TS, Runtime = engine("src.ui.TitleState"), engine("src.mods.Runtime")
    if not (TS and TS.openMenu and Runtime and Runtime.call) then return false end
    local slot = rawget(TS, "__woobOsTitle")
    if not slot then
      slot = { orig = TS.openMenu }
      TS.__woobOsTitle = slot
      TS.openMenu = function(self, ...)
        if slot.impl then return slot.impl(self, ...) end
        return slot.orig(self, ...)
      end
    end
    slot.impl = function(self, ...)
      -- (the game's own rows, seen as it hands them to the mods' hook: CONTINUE only with a save, then the three)
      local real, own = Runtime.call, nil
      Runtime.call = function(name, vanilla, g, list, ...)
        if name == "ui.title_menu.items" and type(list) == "table" and not own then
          own = {}
          for i, it in ipairs(list) do own[i] = it end
          local names = #own == 4 and { "continue", "new", "option", "exit" } or #own == 3 and { "new", "option", "exit" } or {}
          for i, id in ipairs(names) do tagged[own[i]] = id end
          if tagged[own[1]] == "continue" then slot.continue = own[1].onSelect end
        end
        return real(name, vanilla, g, list, ...)
      end
      local ok, err = pcall(slot.orig, self, ...)
      Runtime.call = real
      if not ok then error(err, 0) end
      local st = self.game and self.game.stack
      local menu = st and st:top()
      if not (type(menu) == "table" and menu.titleUiBox and menu.items and menu.update) then return end
      one, title = menu, self
      local update = menu.update
      menu.update = function(m, dt)
        if not Ti.isUp() then return update(m, dt) end
        local okS, does = pcall(Ti.step, m.game and m.game.input)
        if not okS or not (does == "pick" or does == "back") then return end
        local it = m.items[m.index]
        if does == "pick" and it and tagged[it] == "continue" and it.onSelect == slot.continue and title and title.onContinue then
          return title.onContinue()
        end
        -- (its own update, handed that one button)
        local g = m.game
        Q.key = does == "pick" and "a" or "b"
        local quiet = m.noSound
        m.noSound = true
        m.game = setmetatable({ input = Q }, { __index = g })
        local okU, errU = pcall(update, m, dt)
        m.game, m.noSound = g, quiet
        if not okU then error(errU, 0) end
      end
    end
    return true
  end
  function port.wrap(Ti) return (gen == 2 and wrap2 or wrap1)(Ti) end
  return port
end
