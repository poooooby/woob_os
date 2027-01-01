-- The naming screen's own keyboard on HeartGold / SoulSilver (the engine's src/core/game4/field/Naming.lua), read and set
-- while the name is typed on ours (src/keyboard.lua).
--
--   Nb = NameBoard(H, Gd)
--   Nb.screen() -> the naming screen up | nil, what tells this name from the next, leaving   (leaving: still to be seen, deaf)
--   Nb.name(screen), Nb.max(screen), Nb.ask(screen), Nb.mon(screen) -> | nil, Nb.seed(screen) -> the name with nothing typed | nil
--   Nb.enter(screen)   its OK pressed ; Nb.wrap(hears) -> bool   its buttons, asked of hears(screen, button) -> taken first
--   Nb.typed(screen) -> text, page ("upper" | "lower" | "marks"), the key its cursor is on (as Kb.key), a number for where
--   Nb.type(screen, text, page, key) -> bool   these on it, without a sound ; false: it has no such page yet
--   Nb.letters() -> only[letter]   those the game's font has | nil

local PAGES, PAGE = { "upper", "lower", "marks" }, { upper = 1, lower = 2, marks = 3 }
-- (the row of buttons over the letters: which one each of its thirteen places is, and where each stands)
local HOME = { 1, 1, 2, 2, 3, 3, false, false, 4, 4, 4, 5, 5 }
local BUTTON = { "ABC", "SHIFT", "MARKS", "DEL", "OK" }
local PLACE = { ABC = 1, MARKS = 5, DEL = 9, OK = 12 }

-- (the game's keys as buttons)
local KEYS = { z = "a", x = "b", backspace = "b", escape = "start", start = "start", ["return"] = "start", select = "select",
               up = "up", down = "down", left = "left", right = "right" }

return function(H, Gd)
  local Nb = {}
  local call = Gd.call
  local own = nil                                        -- (the game's Naming.action)
  function Nb.screen()
    local g = H.game()
    local s = type(g) == "table" and g.namingScreen
    if type(s) ~= "table" or type(s.name) ~= "table" or s.done or type(s.action) ~= "function" then return nil end
    return s, s, false
  end
  function Nb.name(s) return table.concat(s.name) end
  function Nb.max(s) return s.max end
  function Nb.ask(s) return s.prompt end
  function Nb.mon(s) return s.kind == "pokemon" and type(s.mon) == "table" and s.mon or nil end
  function Nb.seed(s)
    local mon = Nb.mon(s)
    return mon and Gd.text(237, mon.species) or nil
  end
  function Nb.enter(s) return (own or s.action)(s, "z") end
  function Nb.wrap(hears)
    local Naming = H.engine("src.core.game4.field.Naming")
    if not (Naming and Naming.action) then return false end
    local slot = rawget(Naming, "__woobOsNamePad")
    if not slot then
      slot = { action = Naming.action }
      Naming.__woobOsNamePad = slot
      Naming.action = function(self, key, ...)
        if slot.key and slot.key(self, key) then return end
        return slot.action(self, key, ...)
      end
    end
    own = slot.action
    slot.key = function(self, key) return hears(self, KEYS[key]) end
    return true
  end

  local only
  function Nb.letters()
    if only then return only end
    local Font = H.engine("src.core.game4.Font")
    if not (Font and Font.knows) then return nil end
    only = setmetatable({ [" "] = true }, { __index = function(t, ch)
      local ok = type(ch) == "string" and call(Font.knows, ch) and true or false
      rawset(t, ch, ok)
      return ok
    end })
    return only
  end

  local keyOf, keySpot, keyGrid = nil, nil, nil
  function Nb.typed(s)
    local page, row, col = s.page, s.row, s.col
    local spot, grid = page * 1000 + row * 20 + col, s.grids and s.grids[page]
    if spot ~= keySpot or grid ~= keyGrid then
      keySpot, keyGrid = spot, grid
      if row == 0 then
        keyOf = BUTTON[HOME[col] or 0]
        if keyOf == "ABC" and page ~= 3 then keyOf = "SHIFT" end
      else
        keyOf = grid and grid[row] and grid[row][col]
        if keyOf == " " then keyOf = "SPACE" end
      end
    end
    return table.concat(s.name), PAGES[page], keyOf, spot
  end

  -- (a space: the emptiest row has them all)
  local function cell(grid, ch)
    for i = #grid, 1, -1 do for j = 1, #grid[i] do if grid[i][j] == ch then return i, j end end end
  end
  function Nb.type(s, text, page, key)
    if table.concat(s.name) ~= text then
      for i = #s.name, 1, -1 do s.name[i] = nil end
      for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do s.name[#s.name + 1] = ch end
    end
    s.touch, s.flash = false, nil
    local to = PAGE[page] or s.page
    local place = key == "SHIFT" and (to == 1 and 3 or 1) or PLACE[key]
    if place then
      s.page, s.row, s.col = to, 0, place
      return true
    end
    if not (s.grids and s.grids[to]) then
      s.page = to
      return false
    end
    -- (the numbers are under its letters)
    for p = 0, 3 do
      local at = p == 0 and to or p
      local i, j
      if s.grids[at] then i, j = cell(s.grids[at], key == "SPACE" and " " or key) end
      if i then
        s.page, s.row, s.col = at, i, j
        return true
      end
    end
    s.page = to
    return true
  end
  return Nb
end
