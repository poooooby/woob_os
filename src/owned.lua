-- Which species the player has right now, in the party or in the PC's boxes: R-Bay's and the GTS's Poké Ball by a
-- name (a wild Pokémon's caught mark, but for what's kept, not the Pokédex: one traded away or evolved has none).
-- Eggs don't count (they'd give away what's inside), nor one left elsewhere (a GTS deposit, an errand). A form is a
-- species of its own, as the listings are.
--
--   Ow = Owned({ bx = Boxes model, isEgg = fn(mon) -> bool, now = fn -> seconds })
--   Ow.look(s) : from a window's draw; the boxes read again at most once a second, no garbage
--   Ow.has(sp) -> true | false ; Ow.forget() : read again on the next look

local EVERY = 1

return function(deps)
  local Ow, have, at, of = {}, {}, nil, nil
  local Bx = deps.bx

  local function add(mon)
    if type(mon) ~= "table" then return end
    local sp = mon.species or mon.speciesId or mon.id
    if sp == nil or have[tonumber(sp) or sp] or deps.isEgg(mon) then return end
    have[tonumber(sp) or sp] = true
  end
  local function read(s)
    for k in pairs(have) do have[k] = nil end
    local party = Bx.party(s)
    for i = 1, Bx.PARTY do add(party[i]) end
    for b = 1, Bx.BOXES do
      local mons = Bx.boxMons(s, b)
      if mons then
        for i = 1, Bx.SLOTS do add(mons[i]) end
      end
    end
  end

  function Ow.look(s)
    if not s then return end
    local t = deps.now()
    if of == s and at and t >= at and t - at < EVERY then return end
    at, of = t, s
    pcall(read, s)
  end
  function Ow.has(sp) return sp ~= nil and have[tonumber(sp) or sp] == true end
  function Ow.forget() at = nil end

  return Ow
end
