-- HeartGold / SoulSilver's side of the last Ball (src/lastball.lua has the port's shape): the battle's own item use,
-- which says itself why a Ball can't be thrown.
--
--   P = Port(host, Gd, deps)   deps: place(vp) -> { x, y, s }

local AREA = { 169, 149, 39, 36 }   -- (the message bar's end, short of its two switches)
local LOWER = { 176, 8, 66, 28 }     -- (the lower screen over the whole picture: its head's right end, over FIGHT)

return function(H, Gd, deps)
  local P = {}
  local engine, call = H.engine, Gd.call
  local function inv() return engine("src.core.game4.Inventory") end

  function P.battle()
    local g = H.game()
    local b = g and g.battle
    if type(b) ~= "table" or b.phase ~= "choose" or b.menu ~= "command" and b.menu ~= "field" or b.panel or b.asking or b.anim or b.transition then return nil end
    if b.trainer or b.safari or b.contest or b.tutorialMode or b.duel or b.frontier then return nil end
    if b.double and b.foes then
      local n = 0
      for i = 1, #b.foes do if (tonumber(b.foes[i].hp) or 0) > 0 then n = n + 1 end end
      if n > 1 then return nil end
    end
    return b
  end
  function P.hidden() return deps.hidden ~= nil and deps.hidden(P.battle()) == true end

  function P.master(id) return Gd.num(id) == 1 end
  function P.count(b, id)
    local n = Gd.num(id)
    return n and tonumber(call(inv().count, b.player, n)) or 0
  end
  function P.first(b)
    for _, n in ipairs(call(inv().list, b.player, 3) or {}) do
      if n ~= 1 then return Gd.key(n) end
    end
  end
  function P.chance(b, id)
    local R, C = engine("src.mods.Runtime"), engine("src.core.game4.battle.Capture")
    if R and R.wantsHook and call(R.wantsHook, "catch.rate") then return nil end
    return C and call(C.chance, b, Gd.num(id)) or nil
  end
  function P.throw(b, id) return b:useItem(Gd.num(id)) end
  function P.press()
    local b = P.battle()
    if b then b:keypressed("select") end
  end
  function P.id(ev)
    -- (API 3 names it: the game's own number back)
    local n = tonumber(ev.ball)
    if not n and type(ev.ball) == "string" then
      local g, R = H.game(), engine("src.mods.DSRecords")
      n = g and R and tonumber((call(R.number, ev.ball, "item", 4, g.data)))
    end
    return n and Gd.key(n) or nil
  end
  function P.spot(vp)
    local p = deps.place(vp)
    local b, g = P.battle(), H.game()
    return p.x, p.y, p.s, b and b.menu == "command" and not (g and g.dualScreen) and LOWER or AREA
  end

  function P.wrap(Lb)
    local B = engine("src.core.game4.battle.Battle")
    if not (B and B.keypressed) then return false end
    local slot = rawget(B, "__woobOsLastBall")
    if not slot then
      slot = {}
      B.__woobOsLastBall = slot
      local inner = B.keypressed
      B.keypressed = function(b, key, ...)
        if key == "select" and slot.impl.step(true) then return end
        return inner(b, key, ...)
      end
    end
    slot.impl = Lb
    return true
  end
  return P
end
