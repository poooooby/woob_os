-- The Pokemon Center on Black / White: what the healing machine's monitor (src/healmon.lua) asks of the game. The
-- engine has no machine at work here: the nurse heals (Services.heal) between two of her lines. So the monitor runs by
-- its own clock from that moment, over the line that follows, and holds nothing. The party read the frame before is the
-- team as it came in.
--
--   probe = pokecenter(H, Gd, deps)   deps: now()
--   probe.install() (game.ready) ; probe.active() ; probe.party() ; probe.read(mon) -> hp, max, egg ; probe.name(mon) ; probe.type(mon)

local BALL, TUBE = 0.45, 0.36     -- (healmon.lua's: a ball's time, its tube coming on)

return function(H, Gd, deps)
  local P, at, count = {}, nil, 0
  function P.active()
    if at and deps.now() - at >= TUBE + BALL * count then at = nil end
    return at ~= nil
  end
  function P.party()
    local g = H.game()
    return g and type(g.player) == "table" and g.player.party or nil
  end
  function P.read(mon) return Gd.hp(mon), Gd.maxHp(mon), Gd.isEgg(mon) end
  function P.name(mon) return Gd.monName(mon) end
  function P.type(mon)
    if Gd.isEgg(mon) then return nil end
    local ty = Gd.typesOf(mon.id, mon.form)[1]
    return ty and ty.id or nil
  end
  function P.install()
    local S = H.engine("src.core.game5.Services")
    if type(S) ~= "table" or type(S.heal) ~= "function" then return false end
    local w = rawget(S, "__woobOsHeal")
    if not w then
      w = { orig = S.heal }
      S.__woobOsHeal = w
      S.heal = function(g, ...)
        if w.seen then pcall(w.seen, g) end
        return w.orig(g, ...)
      end
    end
    w.seen = function(g)
      if g == H.game() then at, count = deps.now(), math.min(6, #(g.player.party or {})) end
    end
    return true
  end
  return P
end
