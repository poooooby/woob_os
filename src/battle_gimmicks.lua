-- The battle gimmicks other mods add to the move menu -- WoobleDex's Mega Evolution, Z-Power, Ultra Burst and
-- Terastallization, Galar Rising's Dynamax --, for the touch battle panel (src/battlepad.lua), whose player has no R
-- to pick one with nor L to go on to the next. The mods' own answers and presses: nothing of the rules is here.
--
--   Gm = Gimmicks(engine, deps)   deps: other(id) -> another mod's handle, or false ; hosting() -> the panel shows its
--                                 button now ; log(fmt, ...)
--   Gm.read(out) -> kind          out.kind "mega" | "z" | "ultra" | "tera" | "dynamax" | nil ; out.on it's picked ;
--                                 out.type a Tera Type's id ; out.n how many the Pokémon out can choose from
--   Gm.scene()                    a gimmick's scene plays over the window (A, or a tap, skips either mod's)
--   Gm.card(battler)              the move menu has power-ups' moves in its own moves' place: Z-Power picked, Dynamax
--                                 picked or its turns running
--   Gm.class(st, battler, num, type, power)   a move's class as this battle goes by it: 0 physical, 1 special, 2 status ;
--                                 nil for a power-up's move in its place (its strength isn't the move's it's made of)
--   Gm.press() ; Gm.cycle()       R's and L's work -> whether anything changed
--
-- WoobleDex (its `Ui.__ndxGimmickUi` hub, src/gimmicks/gen3_ui.lua) speaks for Galar Rising's button too when both are
-- on; alone, Galar Rising's `exports.dynamaxButton` does. While the panel has the button theirs is neither drawn nor
-- tapped: WoobleDex's three functions asked first whether it's hosted, Galar Rising's own `host`.

-- (the game's own moves ; past them WoobleDex's, and the power-ups')
local OWN_MOVES = 354

return function(engine, deps)
  local Gm = {}
  local dressed = setmetatable({}, { __mode = "k" })
  local hosted = false

  local function hosting()
    local ok, v = pcall(deps.hosting)
    return ok and v == true
  end

  -- WoobleDex's button, its drawing and its taps standing back while ours is up
  local function dex()
    local Ui = engine("src.core.game3.battle.ui")
    local hub = Ui and rawget(Ui, "__ndxGimmickUi")
    local U = type(hub) == "table" and hub.U or nil
    if not (type(U) == "table" and type(U.card) == "function" and type(U.press) == "function") then return nil end
    if not dressed[U] then
      dressed[U] = true
      for _, name in ipairs({ "hudDraw", "drawButton" }) do
        local inner = U[name]
        if type(inner) == "function" then
          U[name] = function(...) if not hosting() then return inner(...) end end
        end
      end
      local pointer = U.pointer
      if type(pointer) == "function" then
        U.pointer = function(nxt, game, ev, ...)
          if hosting() and type(nxt) == "function" then return nxt(game, ev) end
          return pointer(nxt, game, ev, ...)
        end
      end
    end
    return U
  end
  local function button()
    local m = deps.other("max_raids")
    local B = m and type(m.exports) == "table" and m.exports.dynamaxButton or nil
    if not (type(B) == "table" and (tonumber(B.api) or 0) >= 1 and type(B.shown) == "function" and type(B.toggle) == "function") then return nil end
    return B
  end
  -- Galar Rising's, WoobleDex away
  local function galar()
    local B = button()
    if not B then return nil end
    if not hosted and type(B.host) == "function" then
      hosted = true
      pcall(B.host, hosting)
    end
    return B
  end

  -- (a Tera Type by its name, as WoobleDex keeps it: the game's own id)
  local function typeId(t)
    if tonumber(t) then return tonumber(t) end
    local Types = t ~= nil and engine("src.core.game3.battle.types")
    return Types and type(Types.ID) == "table" and tonumber(Types.ID[t]) or nil
  end
  function Gm.read(out)
    out.kind, out.on, out.type, out.n = nil, false, nil, 0
    local U = dex()
    if U then
      local ok, kind, on, t = pcall(U.card)
      if ok and type(kind) == "string" then
        out.kind, out.on, out.type, out.n = kind, on == true, typeId(t), 1
        if kind ~= "dynamax" and type(U.offers) == "function" and type(U.cycle) == "function" then
          local okN, n = pcall(U.offers)
          out.n = okN and tonumber(n) or 1
        end
      end
      return out.kind
    end
    local B = galar()
    if B then
      local ok, yes = pcall(B.shown)
      if ok and yes == true then
        local okP, on = pcall(B.picked)
        out.kind, out.on, out.n = "dynamax", okP and on == true, 1
      end
    end
    return out.kind
  end
  local function dexScene()
    local m = deps.other("national_dex_gen3")
    local G = m and type(m.exports) == "table" and m.exports._gimmicks or nil
    local S = type(G) == "table" and type(G._state) == "table" and G._state.scene or nil
    return type(S) == "table" and type(S.active) == "function" and S.active() == true
  end
  local function galarScene()
    local m = deps.other("max_raids")
    local x = m and type(m.exports) == "table" and m.exports._test or nil
    local U = type(x) == "table" and x.dmaxUi or nil
    return type(U) == "table" and type(U.sceneOn) == "function" and U.sceneOn() == true
  end
  function Gm.scene()
    local ok, yes = pcall(dexScene)
    if ok and yes then return true end
    ok, yes = pcall(galarScene)
    return ok and yes == true
  end
  local seen = {}
  function Gm.card(b)
    local B = button()
    if B then
      for _, name in ipairs({ "active", "picked" }) do
        local ok, yes = pcall(B[name], b)
        if ok and yes == true then return true end
      end
    end
    return Gm.read(seen) == "z" and seen.on
  end
  -- (its type's class, or its own with WoobleDex's Move Split on)
  function Gm.class(st, b, num, ty, power)
    num = tonumber(num) or 0
    if num > OWN_MOVES and Gm.card(b) then return nil end
    if (tonumber(power) or 0) <= 0 then return 2 end
    local m = deps.other("national_dex_gen3")
    local of = m and type(m.exports) == "table" and m.exports.moveCategory
    local by = type(of) == "function" and of(num, st) or nil
    if by then return by == "physical" and 0 or 1 end
    local Types = engine("src.core.game3.battle.types")
    local ok, physical = pcall(Types.isPhysical, ty)
    return ok and physical and 0 or 1
  end
  function Gm.press()
    local U = dex()
    local B = not U and galar() or nil
    local f = U and U.press or B and B.toggle
    if not f then return false end
    local ok, done = pcall(f)
    return ok and done == true
  end
  function Gm.cycle()
    local U = dex()
    if not (U and type(U.cycle) == "function") then return false end
    local ok, done = pcall(U.cycle)
    return ok and done == true
  end
  return Gm
end
