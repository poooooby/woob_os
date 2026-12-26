-- The Pokémon Center on the Game Boy games: what the healing machine's monitor (src/healmon.lua) asks of the
-- game. The nurse, her words and the machine are the game's own. The machine is the field's `healAnim` while it
-- runs (Red / Blue / Yellow: game.overworld's; Gold / Silver / Crystal: game.world's, the Hall of Fame's machine
-- left alone), `lit` the balls on it so far. Both heal the party in the step that starts it: the party read the
-- frame before is the team as it came in.
--
--   probe = pokecenter(H, Gd, deps)   deps: titled (a name's capitals)
--   probe.active() ; probe.lit() ; probe.party() ; probe.read(mon) -> hp, max, egg ; probe.name(mon)

return function(H, Gd, deps)
  local engine, gen = H.engine, H.gen
  local P = {}
  local nice = deps and deps.titled or tostring
  local function anim()
    local game = H.game()
    if not game then return nil end
    local field = gen == 1 and game.overworld or game.world
    local ha = type(field) == "table" and field.healAnim or nil
    if type(ha) ~= "table" or ha.hof then return nil end
    return ha
  end
  function P.active() return anim() ~= nil end
  function P.lit()
    local ha = anim()
    return ha and tonumber(ha.lit) or nil
  end
  function P.party()
    local game = H.game()
    return game and game.save and game.save.party or nil
  end
  function P.read(mon)
    if gen == 1 then return tonumber(mon.hp) or 0, tonumber(mon.stats and mon.stats.hp) or tonumber(mon.maxHp) or 0, false end
    local Breeding = engine("src.core.gen2.Breeding")
    local egg = mon.isEgg == true or (Breeding and Breeding.isEgg and Breeding.isEgg(mon) == true) or false
    return tonumber(mon.hp) or 0, tonumber(mon.maxHp) or 0, egg
  end
  function P.name(mon) return nice(Gd.monName(mon)) end
  -- (its first type, by the id the kit colours: Boxes' own facts about it)
  function P.type(mon)
    local info = deps and deps.info and deps.info(mon)
    local ty = info and info.types and info.types[1]
    return ty and ty.id or nil
  end
  return P
end
