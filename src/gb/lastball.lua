-- Red / Blue / Yellow's and Gold / Silver / Crystal's side of the last Ball (src/lastball.lua has the port's shape). The
-- throw is the game's own Bag's: generation 1's built off the stack and its Ball chosen, generation 2's item use.
--
--   P = Port(host, Gd, deps)   deps: tap(btn), place(b, vp) -> { x, y, s, wide } (src/gb/battleui.lua's)

return function(H, Gd, deps)
  local P = {}
  local engine, gen = H.engine, Gd.gen
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a = pcall(f, ...)
    if ok then return a end
  end
  local function class() return engine(gen == 1 and "src.battle.BattleState" or "src.ui.gen2.BattleState") end
  -- (the menu's box stands empty at its left ; with the wide picture that's the question's, this its end)
  local AREA, WIDE = { 14, 101.5, gen == 1 and 44 or 44, 37 }, { 123, 101.5, 27, 37 }

  function P.battle()
    local g = H.game()
    local b = g and g.stack and g.stack.top and g.stack:top()
    if type(b) ~= "table" or b.phase ~= "menu" or getmetatable(b) == nil then return nil end
    if gen == 1 then
      if b.kind ~= "wild" or b.safari or b.demo or b.ghost or b.isGhost then return nil end
      if not (b.player and b.player.mon and (tonumber(b.player.mon.hp) or 0) > 0) or not b.throwBall then return nil end
      return b
    end
    if not (b.battle and b.battle.wild) or b.contest or b.tutorial or b.link or b.anim or b.hpAnim or not b.useItem then return nil end
    return b
  end
  -- (drawn by its own screen, or by another mod)
  function P.hidden()
    local b = P.battle()
    return b ~= nil and b.bottomUIVisible ~= nil and call(b.bottomUIVisible, b) == false
  end

  local function save(b) return b.save or b.game and b.game.save end
  local function isBall(id)
    if type(id) ~= "string" then return false end
    local it = Gd.item(id)
    return gen == 2 and it ~= nil and it.pocket == "BALL" or gen == 1 and id:find("BALL$") ~= nil
  end
  function P.master(id) return id == "MASTER_BALL" end
  function P.count(b, id)
    local s = save(b)
    return s and s.inventory and tonumber(s.inventory[id]) or 0
  end
  function P.first(b)
    local s = save(b)
    for _, id in ipairs(s and s.bagOrder or {}) do
      if isBall(id) and not P.master(id) and P.count(b, id) > 0 then return id end
    end
    local best
    for id, n in pairs(s and s.inventory or {}) do
      if isBall(id) and not P.master(id) and (tonumber(n) or 0) > 0 and (not best or id < best) then best = id end
    end
    return best
  end
  function P.chance(b, id) return b.catchChance and call(b.catchChance, b, id) or nil end

  function P.throw(b, id)
    if gen == 2 then
      b.phase = "submenu"
      b:useItem(id)
      return true
    end
    local list = engine("src.ui.BagMenu").new(b.game, { battle = b })
    local at
    for i, it in ipairs(list.items or {}) do if it.value == id then at = i break end end
    if not at then return false end
    -- (as the battle opens it ; closed, there's nothing on the stack to close)
    b.phase, b.afterQueue = "messages", "menu"
    list.index, list.close = at, function() end
    list.onChoose(list.items[at], list)
    return true
  end
  function P.press() deps.tap("select") end

  function P.id(ev)
    local id = ev.ball
    if type(id) == "table" then id = id.id end
    return isBall(id) and id or nil
  end

  function P.spot(vp)
    local b = P.battle()
    if not b then return nil end
    local p = deps.place(b, vp)
    return p.x, p.y, p.s, p.wide and WIDE or AREA
  end

  function P.wrap(Lb)
    local B = class()
    if not (B and B.update) then return false end
    local slot = rawget(B, "__woobOsLastBall")
    if not slot then
      slot = {}
      B.__woobOsLastBall = slot
      local inner = B.update
      B.update = function(b, ...)
        if b.phase == "menu" then
          local input = b.game and b.game.input
          if input and input:wasPressed("select") and slot.impl.step(true) then return end
        end
        return inner(b, ...)
      end
    end
    slot.impl = Lb
    return true
  end
  return P
end
