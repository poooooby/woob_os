-- The naming screen on Black / White (the engine's src/core/game5/Naming.lua, the game's mode "name"), in
-- src/gen4/nameboard.lua's shape: the name is typed on our keyboard (src/ds/namepad.lua) and put on it.
--
--   Nb = NameBoard(H, Gd)   (the one screen is used for every name: its pages, made anew for each, tell them apart)

local BUTTONS = { a = "a", b = "b", start = "start", select = "select", up = "up", down = "down", left = "left", right = "right" }

return function(H, Gd)
  local Nb = {}
  local press = nil                                      -- (the game's own)
  function Nb.screen()
    local g = H.game()
    local s = type(g) == "table" and g.naming
    if type(s) ~= "table" or type(s.chars) ~= "table" or type(s.pages) ~= "table" then return nil end
    if g.mode == "name" then return s, s.pages, false end
    if g.cover and g.cover.view == "name" then return s, s.pages, true end
    return nil
  end
  function Nb.name(s) return table.concat(s.chars) end
  function Nb.max(s) return s.limit end
  function Nb.ask(s) return s.prompt end
  function Nb.mon(s) return s.species and type(s.mon) == "table" and s.mon or nil end
  function Nb.seed(s)
    if s.species or s.box then return s.base ~= "" and s.base or nil end
    return s.gender == "girl" and "Hilda" or "Hilbert"
  end
  local only
  function Nb.letters()
    if only then return only end
    local g = H.game()
    local glyphs = g and g.font and g.font.glyphs
    if type(glyphs) ~= "table" then return nil end
    only = setmetatable({ [" "] = true }, { __index = function(_, ch) return glyphs[ch] ~= nil end })
    return only
  end
  function Nb.type(s, text)
    if table.concat(s.chars) ~= text then
      for i = #s.chars, 1, -1 do s.chars[i] = nil end
      for ch in text:gmatch("[^\128-\191][\128-\191]*") do s.chars[#s.chars + 1] = ch end
      s.error = nil
    end
    s.touch, s.change = false, nil
    return true
  end
  -- (its OK turns a name of nothing down where START gives the player the one that's shown)
  function Nb.enter(s)
    local g = H.game()
    local send = press or g.press
    if Nb.name(s) == "" and not s.species and not s.box then return send(g, "start") end
    for i, row in ipairs(s.rows) do
      for j, key in ipairs(row) do
        if key.action == "ok" then
          s.row, s.col, s.x = i, j, nil
          return send(g, "a")
        end
      end
    end
    return send(g, "start")
  end
  function Nb.wrap(hears)
    local g = H.game()
    local Game = g and getmetatable(g)
    Game = Game and Game.__index
    if not (type(Game) == "table" and Game.press) then return false end
    local slot = rawget(Game, "__woobOsNamePad")
    if not slot then
      slot = { press = Game.press }
      Game.__woobOsNamePad = slot
      Game.press = function(self, key, ...)
        if slot.key and slot.key(self, key) then return end
        return slot.press(self, key, ...)
      end
    end
    press = slot.press
    slot.key = function(self, key)
      if self ~= H.game() or self.mode ~= "name" then return false end
      return hears(self.naming, BUTTONS[key])
    end
    return true
  end
  return Nb
end
