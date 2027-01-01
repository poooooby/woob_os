-- Black / White's side of the last Ball (src/lastball.lua has the port's shape). The battle is a coroutine that stops at
-- each choice: the Bag chosen, then that Ball in it, as its own screens answer.
--
--   P = Port(host, Gd, deps)   deps: place(vp) -> { x, y, s }

local AREA = { 198, 131, 42, 26 }    -- (FIGHT's far end, where its picture is)
local BOTH = { 205, 154, 44, 27 }    -- (both screens shown: the question's, at its end under the HP box)

return function(H, Gd, deps)
  local P = {}
  local engine, call = H.engine, Gd.call
  local function part(name) return engine("src.core.game5.battle." .. name) end
  local function inv() return engine("src.core.game5.Inventory") end

  function P.battle()
    local g = H.game()
    local b = g and g.mode == "battle" and g.battle
    if type(b) ~= "table" or not b.script or b.mode ~= "commands" then return nil end
    if b.kind ~= "wild" or b.trainer or b.duel or b.facility or b.dream or b.tape and b.tape.playing then return nil end
    if b.enemies and #b.enemies > 1 then return nil end
    return b
  end
  function P.hidden() return deps.hidden ~= nil and deps.hidden(P.battle()) == true end

  function P.master(id) return Gd.num(id) == 1 end
  function P.count(b, id)
    local n = Gd.num(id)
    return n and tonumber(call(part("Items").left, b, n)) or 0
  end
  function P.first(b)
    local Balls = part("Balls")
    for _, n in ipairs(call(inv().list, b.cart, b.p) or {}) do
      if n ~= 1 and Balls.valid(n) and P.count(b, Gd.key(n)) > 0 then return Gd.key(n) end
    end
  end
  function P.chance(b, id)
    local R = engine("src.mods.Runtime")
    if R and R.wantsHook and call(R.wantsHook, "catch.rate") then return nil end
    return call(part("Balls").chance, b, Gd.num(id))
  end
  function P.refused(b, id) return call(part("Items").refused, b, Gd.num(id)) ~= nil end

  function P.throw(b, id)
    local n = Gd.num(id)
    b.cursor = 2
    b:advance(2)
    if not b.script or b.mode ~= "bag" then return false end
    b.touch, b.showCursor = nil, true
    b.lastItem, b.ballId = n, n
    b:advance(n)
    b.touch = nil
    return true
  end
  function P.press()
    local b = P.battle()
    if b then b:press("select") end
  end
  function P.id(ev)
    -- (API 3 names it: the game's own number back)
    local n = tonumber(ev.ball)
    if not n and type(ev.ball) == "string" then
      local g, R = H.game(), engine("src.mods.DSRecords")
      n = g and R and tonumber((call(R.number, ev.ball, "item", 5, g.data)))
    end
    return n and Gd.key(n) or nil
  end
  function P.spot(vp)
    local p = deps.place(vp)
    local g = H.game()
    return p.x, p.y, p.s, g and g.dualScreen and BOTH or AREA
  end

  function P.wrap(Lb)
    local B = engine("src.core.game5.Battle")
    if not (B and B.press and B.advance) then return false end
    local slot = rawget(B, "__woobOsLastBall")
    if not slot then
      slot = {}
      B.__woobOsLastBall = slot
      local inner = B.press
      B.press = function(b, key, ...)
        if key == "select" and slot.impl.step(true) then return end
        return inner(b, key, ...)
      end
    end
    slot.impl = Lb
    return true
  end
  return P
end
