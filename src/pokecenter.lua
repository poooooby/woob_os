-- The Pokémon Center on FireRed / LeafGreen / Ruby / Sapphire / Emerald: what the healing machine's monitor
-- (src/healmon.lua) asks of the game. The nurse, her words and the machine on the field are the game's own; the
-- machine is FLDEFF_POKECENTER_HEAL (the engine's src.core.game3.pokecenter_heal: running while it has an effect,
-- `placed` the balls on its tray so far), and her script heals the party after it has run -- the party read the
-- frame before it starts is the team as it came in.
--
--   probe = pokecenter(engine, deps)   deps: titled (a name's capitals)
--   probe.active() ; probe.lit() ; probe.party() ; probe.read(mon) -> hp, max, egg ; probe.name(mon)

return function(engine, deps)
  local P = {}
  local nice = deps and deps.titled or tostring
  local function machine() return engine("src.core.game3.pokecenter_heal") end
  function P.active()
    local H = machine()
    return H ~= nil and type(H.isActive) == "function" and H.isActive() == true
  end
  function P.lit()
    local H = machine()
    local fx = H and H._fx
    return type(fx) == "table" and tonumber(fx.placed) or nil
  end
  function P.party()
    local R = engine("src.core.game3.runtime")
    local s = R and R.getSession and R.getSession()
    return s and s.party or nil
  end
  function P.read(mon)
    local Pk = engine("src.core.game3.pokemon")
    return tonumber(mon.hp) or 0, tonumber(mon.maxHp) or 0, Pk.isEgg(mon) == true
  end
  function P.name(mon)
    local Pk = engine("src.core.game3.pokemon")
    local ok, n = pcall(Pk.displayMonName, mon)
    return nice(ok and n or mon.nickname or "?")
  end
  -- (its first type, by the id the kit colours: Boxes' own facts about it)
  function P.type(mon)
    local info = deps and deps.info and deps.info(mon)
    local ty = info and info.types and info.types[1]
    return ty and ty.id or nil
  end
  return P
end
