-- The title menu's game side on HeartGold / SoulSilver (src/titlemenu.lua): the engine's own title (src/core/game4/Title.lua),
-- its page "menu" with a save in the slot. Without one, or with one it can't open, the game's own screens.
--
--   port = TitleGen4(H, Gd, deps)   deps: place(map) ; status(mon) -> id, word ; art(save) (src/gen4/trainercard.lua's
--                                   pictures) ; tap(btn) ; now() ; log
--   port.wrap(Ti)
--
-- Its keys come one at a time (Title:action): kept for the page while it's up, and what the page chose is tapped, so it
-- reaches the game's own action the way a press does.

local floor, max, min = math.floor, math.max, math.min
local KEY = { z = "a", x = "b", escape = "start", up = "up", down = "down", left = "left", right = "right" }
local AGAIN = 0.12             -- (seconds "wait" after a change of slot: the page reads the new save)
local TOLD = 0.5               -- (the game's own hold of its notice)

return function(H, Gd, deps)
  local port = { slow = true }
  local call = Gd.call
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local function title()
    local g = H.game()
    local t = type(g) == "table" and g.title
    if type(t) ~= "table" or t.mode ~= "menu" or not t.save then return nil end
    return t, g
  end
  local againAt = -10

  function port.game() return H.gameId() end
  -- the title screen's own logo (src/titlelogo.lua): the picture the title before it drew
  function port.logo()
    local t = title()
    if t and t.logo then return { { t.logo, 0, 0 } } end
  end
  function port.at()
    local t = title()
    if not t then return nil end
    if t.notice then return "say" end
    return now() - againAt < AGAIN and "wait" or "menu"
  end
  -- (Title.lua's own order: the gift from the first Pokedex on, another slot with a save in it)
  function port.rows(list)
    local t, g = title()
    if not t then return 0 end
    local n = 0
    local function add(id)
      n = n + 1
      list[n] = list[n] or {}
      list[n].id = id
    end
    add("continue") add("new")
    if t.save.dex then add("gift") end
    add("exit")
    if g.nextSlot then add("slot") end
    return n
  end
  function port.index() local t = title() return t and t.index or 1 end
  function port.set(i) local t = title() if t then t.index = i end end
  -- (no Pokedex yet, so no Mystery Gift: the cart says so)
  function port.say()
    local t, g = title()
    if not (t and t.notice) then return nil end
    return Gd.clean(t.news), g.time - t.notice >= TOLD
  end

  function port.card()
    local t = title()
    local s = t and t.save
    if not s then return nil end
    local time = floor(tonumber(s.playtime) or 0)
    local c = { name = tostring(s.name or ""), money = floor(tonumber(s.money) or 0), hours = floor(time / 3600),
                minutes = floor(time / 60) % 60, badges = {}, mons = {}, bars = {} }
    c.place = deps.place and call(deps.place, s.map) or nil
    if s.dex then
      local n = 0
      for _, yes in pairs(s.caught or {}) do if yes then n = n + 1 end end
      c.dex = n
    end
    local Profile = H.engine("src.core.game4.Profile")
    for i = 1, 8 do c.badges[i] = Profile ~= nil and call(Profile.hasBadge, s, i - 1) == true end
    for _, mon in ipairs(s.party or {}) do
      if #c.mons >= 6 then break end
      local most = tonumber(call(Gd.maxHp, mon)) or 0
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

  -- ------- the game's own title, handed what the page chose
  local Q = { key = nil }
  function Q:wasPressed(k) return k == self.key end
  function Q:isDown() return false end
  local send = nil
  function port.wrap(Ti)
    local Title = H.engine("src.core.game4.Title")
    if not (Title and Title.update and Title.action) then return false end
    local slot = rawget(Title, "__woobOsTitle")
    if not slot then
      slot = {}
      Title.__woobOsTitle = slot
      for _, name in ipairs({ "update", "action" }) do
        local inner = Title[name]
        Title[name] = function(...)
          local f = slot[name]
          if f then return f(inner, ...) end
          return inner(...)
        end
      end
    end
    function slot.update(o, self, g, dt)
      o(self, g, dt)
      if g.title ~= self or self.mode ~= "menu" or not Ti.isUp() then
        Q.key = nil
        return
      end
      local ok, does = pcall(Ti.step, Q)
      Q.key = nil
      if ok and does then
        send = does == "back" and "x" or "z"
        deps.tap(send == "x" and "b" or "a")
      end
    end
    function slot.action(o, self, g, key)
      local key2 = send
      send = nil
      if not key2 then
        if g.title ~= self or self.mode ~= "menu" or not Ti.isUp() then return o(self, g, key) end
        Q.key = KEY[key]
        return
      end
      if g.title ~= self then return end
      -- (the page has its own sounds, and has asked about the save already)
      local save, had = self.save, rawget(g, "effect")
      g.effect = function() end
      local okA, err = pcall(function()
        o(self, g, key2)
        if self.mode == "replace" then
          self.index = 1
          o(self, g, "z")
        end
      end)
      g.effect = had
      if not okA then error(err, 0) end
      if g.title == self and self.save ~= save then againAt = now() end
    end
    return true
  end
  return port
end
