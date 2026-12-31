-- The title menu's game side on Black / White (src/titlemenu.lua, whose header has the port's shape; src/gen4/title.lua's
-- there): the engine's own menu after the title (Game5's mode "titlesave", src/core/game5/menu/Title.lua): CONTINUE, NEW
-- GAME, Mystery Gift, Battle Competition. A save it can't open is the game's own to tell of.
--
--   port = TitleGen5(H, Gd, deps)   deps: status(mon) -> id, word ; art(save) ; now() ; log
--   port.wrap(Ti)
--
-- Its keys come through Game5:press: kept for the page while it's up. What the page chose is that press itself.

local floor, max, min = math.floor, math.max, math.min

return function(H, Gd, deps)
  local port = { slow = true }
  local call = Gd.call
  -- -> the game while its menu is what's up, or what comes and goes over it
  local function menu()
    local g = H.game()
    if type(g) ~= "table" or g.background ~= "titlesave" or g.refused or g.leaving then return nil end
    -- (handed over to the save: the season's card, then the field)
    if not g.continue and g.hasFile and not (g.woobNew) then return nil end
    return g
  end

  function port.game() return H.gameId() end
  function port.at()
    local g = H.game()
    if type(g) == "table" and (g.background == "mysterygift" or g.background == "competition") then return "other" end
    g = menu()
    if not g then return nil end
    if g.mode == "titlesave" then return "menu" end
    return (g.mode == "startrow" or g.mode == "fade") and "wait" or nil
  end
  function port.rows(list)
    local g = menu()
    local Title = H.engine("src.core.game5.menu.Title")
    local ids = g and Title and call(Title.rows, g)
    if type(ids) ~= "table" then return 0 end
    for i, id in ipairs(ids) do
      list[i] = list[i] or {}
      list[i].id = id
    end
    return #ids
  end
  function port.index() local g = menu() return g and g.cursor or 1 end
  function port.set(i) local g = menu() if g and g.mode == "titlesave" then g.cursor = i end end

  -- (where the save was made, as the game's own card has it: the first chapters' places go by a word)
  local EARLY = { home = 32, bedroom = 32, lab = 35, bianca = 34 }
  local function place(g, s)
    if s.map == "route" or s.map == "town" then return Gd.placeName(s.map == "town" and 4 or 14) end
    if EARLY[s.map] then
      return Gd.clean((call(g.text.get, g.text, 428, EARLY[s.map], true) or ""):gsub("{0100:0}", function() return tostring(s.name or "") end))
    end
    local z = call(g.field.zone, g.field, s.map)
    return z and z.place and Gd.placeName(z.place) or nil
  end

  function port.card()
    local g = menu()
    local s = g and g.continue
    if not s then return nil end
    local time = floor(tonumber(s.playtime) or 0)
    local c = { name = tostring(s.name or ""), money = floor(tonumber(s.money) or 0), hours = floor(time / 3600),
                minutes = floor(time / 60) % 60, badges = {}, mons = {}, bars = {} }
    c.place = call(place, g, s)
    -- (the Pokedex is Juniper's gift, the story's fourth step: the game's own rule for this card)
    if (tonumber(s.stage) or 0) >= 4 then
      local n = 0
      for _, yes in pairs(s.caught or {}) do if yes then n = n + 1 end end
      c.dex = n
    end
    for i = 1, 8 do c.badges[i] = s.badges ~= nil and s.badges[i] == true end
    for _, mon in ipairs(s.party or {}) do
      if #c.mons >= 6 then break end
      local most = tonumber(call(Gd.maxHp, mon)) or tonumber(mon.maxHp) or 0
      local hp = tonumber(mon.hp) or most
      local e = { k = most > 0 and max(0, min(1, hp / most)) or 1, egg = Gd.isEgg(mon) == true }
      if not e.egg then
        e.lv = tostring(floor(tonumber(mon.level) or 1))
        if e.k > 0 and deps.status then e.st, e.word = call(deps.status, mon) end
      end
      c.mons[#c.mons + 1], c.bars[#c.bars + 1] = mon, e
    end
    c.art = deps.art and call(deps.art, s) or nil
    return c
  end

  -- ------- the game, handed what the page chose
  local Q = { key = nil }
  function Q:wasPressed(k) return k == self.key end
  function Q:isDown() return false end
  local function mine(g, Ti) return g == H.game() and g.background == "titlesave" and g.mode == "titlesave" and Ti.isUp() end
  local function yes(g)
    g.ask = nil
    return true
  end
  function port.wrap(Ti)
    local g = H.game()
    local Game = g and getmetatable(g)
    Game = Game and Game.__index
    if type(Game) ~= "table" or not (Game.press and Game.update) then return false end
    local slot = rawget(Game, "__woobOsTitle")
    if not slot then
      slot = { raw = {} }
      Game.__woobOsTitle = slot
      for _, name in ipairs({ "press", "update" }) do
        local inner = Game[name]
        slot.raw[name] = inner
        Game[name] = function(...)
          local f = slot[name]
          if f then return f(inner, ...) end
          return inner(...)
        end
      end
    end
    function slot.press(o, self, key)
      if not mine(self, Ti) then return o(self, key) end
      Q.key = key
    end
    function slot.update(o, self, dt)
      o(self, dt)
      -- (asked nothing after all, or it's begun)
      if self.woobNew and self.background ~= "titlesave" then self.woobNew, self.ask = nil, nil end
      if not mine(self, Ti) then
        Q.key = nil
        return
      end
      local ok, does = pcall(Ti.step, Q)
      Q.key = nil
      if not (ok and does) then return end
      local rows = H.engine("src.core.game5.menu.Title")
      local row = does ~= "back" and rows and (call(rows.rows, self) or {})[self.cursor]
      -- (the page has its own sounds, and has asked about the save already)
      if row == "new" and self.hasFile then self.woobNew, self.ask = true, yes end
      local audio = self.audio
      local had = audio and rawget(audio, "effect")
      if audio then audio.effect = function() end end
      local okA, err = pcall(slot.raw.press, self, does == "back" and "b" or "a")
      if audio then audio.effect = had end
      if not okA then error(err, 0) end
    end
    return true
  end
  return port
end
