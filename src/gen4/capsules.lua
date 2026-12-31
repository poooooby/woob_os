-- The Ball Capsules app's model on HeartGold / SoulSilver: the twelve capsules, the Seals on them and in the case, and
-- who wears which, all the save's own (src/core/game4/BallCapsules.lua). A Seal's place is kept as the game keeps it,
-- in pixels of its editor's screen; here it's dx, dy from the capsule's middle, within Cp.R of it.
--
--   Cp = capsules(host, Gd, deps)   deps.log
--   Cp.COUNT ; Cp.SLOTS ; Cp.R
--   Cp.count(s) -> how many kinds there are, in the case or on a capsule (the app shows with one) ; Cp.kinds(s) -> ids, the case's order
--   Cp.owned(s, id) -> how many in the case ; Cp.name(id)
--   Cp.design(s, n) -> the seals on it, the front one first ({ id, x, y }), or nil ; Cp.at(seal) -> dx, dy
--   Cp.lift(s, n, i) -> id, dx, dy (off the capsule, in the hand) ; Cp.take(s, id) -> true | false, "none"
--   Cp.put(s, n, id, dx, dy) -> true | false, "full" | "outside" (in front) ; Cp.back(s, id) (the hand's into the case)
--   Cp.wearer(s, n) -> the one that wears it, its place ; Cp.wear(s, n, slot) -> true | false, "egg" | "wears" | "empty"
--   Cp.unwear(s, n) ; Cp.swap(s, a, b) ; Cp.tidy(s) (an empty one comes off) ; Cp.decorated(s) (the game's score for it)
--   Cp.first(s, n) -> who shows it: its wearer, else the first that isn't an Egg
--   Cp.seal(id) -> draw(x, y), its picture round x, y ; Cp.show(design) -> its burst ; Cp.paint(show, frame) -> true
--   while it lasts (256 x 192, the Ball in its middle) ; Cp.sound(id)

return function(H, Gd, deps)
  deps = deps or {}
  local Cp = { COUNT = 12, SLOTS = 8, R = 60 }
  local engine, call = H.engine, Gd.call
  local floor, sqrt = math.floor, math.sqrt
  local function C() return engine("src.core.game4.BallCapsules") end
  local function warn(fmt, ...) if deps.log then deps.log(fmt, ...) end end

  function Cp.kinds(s)
    local M = C()
    return s and call(M and M.kinds, s) or {}
  end
  function Cp.count(s) return #Cp.kinds(s) end
  function Cp.owned(s, id)
    local M = C()
    return s and tonumber(call(M and M.owned, s, id)) or 0
  end
  local names = {}
  function Cp.name(id)
    if names[id] == nil then
      local M = C()
      local ok, _, line = pcall(M and M.seal or error, Gd.cart(), id)
      names[id] = ok and line and Gd.text(15, line) or ""
    end
    return names[id]
  end
  function Cp.design(s, n)
    local M = C()
    return s and call(M and M.design, s, n) or nil
  end
  function Cp.at(seal)
    local M = C()
    return seal.x - (M and M.x or 190), seal.y - (M and M.y or 70)
  end

  local function store(s, n, list) C().store(s, n, list) end
  function Cp.lift(s, n, i)
    local now = Cp.design(s, n)
    local seal = now and now[i]
    if not seal then return nil end
    local list = {}
    for k = 1, #now do if k ~= i then list[#list + 1] = now[k] end end
    store(s, n, list)
    return seal.id, Cp.at(seal)
  end
  function Cp.take(s, id)
    if C().change(s, id, -1) then return true end
    return false, "none"
  end
  function Cp.back(s, id)
    -- (the case holds 99 of a kind: one more is let go, as the game's does)
    C().change(s, id, 1)
  end
  function Cp.put(s, n, id, dx, dy)
    local now = Cp.design(s, n) or {}
    if #now >= Cp.SLOTS then return false, "full" end
    dx, dy = floor(dx + 0.5), floor(dy + 0.5)
    if floor(sqrt(dx * dx + dy * dy)) > Cp.R then return false, "outside" end
    local M, list = C(), nil
    list = { { id = id, x = math.max(0, math.min(255, M.x + dx)), y = math.max(0, math.min(191, M.y + dy)) } }
    for k = 1, #now do list[k + 1] = now[k] end
    store(s, n, list)
    return true
  end

  function Cp.wearer(s, n)
    local M = C()
    local i = s and call(M and M.wearer, s, n)
    return i and s.party[i] or nil, i
  end
  function Cp.wear(s, n, slot)
    local mon = s and s.party and s.party[slot]
    if not mon then return false, "none" end
    if Gd.isEgg(mon) then return false, "egg" end
    if mon.capsule then return false, "wears" end
    if not Cp.design(s, n) then return false, "empty" end
    Cp.unwear(s, n)
    mon.capsule = n
    return true
  end
  function Cp.unwear(s, n) C().remove(s, n) end
  function Cp.swap(s, a, b)
    if a == b then return false end
    C().switch(s, a, b)
    return true
  end
  function Cp.tidy(s)
    local M = C()
    call(M and M.tidy, s)
  end
  function Cp.decorated(s)
    local R = engine("src.core.game4.Records")
    call(R and R.score, s, 7)
  end
  function Cp.first(s, n)
    local mon = Cp.wearer(s, n)
    for _, m in ipairs(s and s.party or {}) do if not mon and not Gd.isEgg(m) then mon = m end end
    return mon
  end

  -- ------- pictures and the burst
  local seals = {}
  function Cp.seal(id)
    if seals[id] == nil then
      local M, A = C(), engine("src.core.game4.UiArt")
      local ok, draw = pcall(function()
        local cart = Gd.cart()
        return A.cell(cart, "a/0/8/7", (M.seal(cart, id)), 38, 0, 6, 0)
      end)
      if not ok then warn("a Seal has no picture: %s", tostring(draw)) end
      seals[id] = ok and draw or false
    end
    return seals[id] or nil
  end
  function Cp.show(design)
    local M = C()
    local list = {}
    for i, seal in ipairs(design or {}) do list[i] = { id = seal.id, x = seal.x, y = seal.y } end
    local ok, show = pcall(M and M.show or error, Gd.cart(), list, 128, 96, 0)
    if ok and type(show) == "table" then return show end
    warn("a Capsule can't be shown: %s", tostring(show))
    return nil
  end
  -- (the engine takes its canvas away and draws it before the scissor is right again -- the kit's `rescissor` -- so its
  -- `pop` is stood in for ; after: what puts it right)
  local lent, right = nil, nil
  function Cp.paint(show, frame, after)
    local at = show and show.record[frame + 1]
    if not at then return false end
    local D = engine("src.core.game4.battle.anim.Draw")
    local G = love.graphics
    local depth = G.getStackDepth()
    lent = lent or setmetatable({ pop = function()
      love.graphics.pop()
      if right then right() end
    end }, { __index = G })
    right = after
    local ok = pcall(D and D.sparkle or error, lent, show, at)
    right = nil
    while G.getStackDepth() > depth do G.pop() end
    return ok
  end
  function Cp.sound(id)
    local S = engine("src.core.game4.field.Sound")
    pcall(S and S.effect or error, H.game(), id)
  end
  return Cp
end
