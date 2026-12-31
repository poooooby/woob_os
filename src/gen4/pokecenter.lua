-- The Pokémon Center on HeartGold / SoulSilver: what the healing machine's monitor (src/healmon.lua) asks of the game.
-- The nurse, her words and the machine are the game's own. The machine is the field's `world.heal` while it runs (its
-- `balls` so far); the Hall of Fame's works the same way but is another prop, and is left alone. The game heals once the
-- machine is done, so the party read as it starts is the team as it came in.
--
--   probe = pokecenter(H, Gd)
--   probe.active() ; probe.lit() ; probe.party() ; probe.read(mon) -> hp, max, egg ; probe.name(mon) ; probe.type(mon)

local MACHINE = 36                     -- (a Pokémon Center's, among the map's props)

return function(H, Gd)
  local P = {}
  local function machine()
    local g = H.game()
    local heal = g and type(g.world) == "table" and g.world.heal or nil
    if type(heal) ~= "table" or heal.machine ~= MACHINE then return nil end
    return heal
  end
  function P.active() return machine() ~= nil end
  function P.lit()
    local heal = machine()
    return heal and tonumber(heal.balls) or nil
  end
  function P.party()
    local g = H.game()
    return g and type(g.player) == "table" and g.player.party or nil
  end
  function P.read(mon) return Gd.hp(mon), Gd.maxHp(mon), Gd.isEgg(mon) end
  function P.name(mon) return Gd.monName(mon) end
  function P.type(mon)
    if Gd.isEgg(mon) then return nil end
    local ty = Gd.typesOf(mon.species, mon.form)[1]
    return ty and ty.id or nil
  end
  return P
end
