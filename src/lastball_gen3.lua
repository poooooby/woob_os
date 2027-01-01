-- FireRed, LeafGreen, Ruby, Sapphire and Emerald's side of the last Ball (src/lastball.lua has the port's shape). The
-- throw is the Bag's own answer: the game's battle Bag opened with its screen stood in for, and told that Ball.
--
--   P = Port(engine, deps)   deps: session(), tap(btn), place(vp) -> { x, y, s } (src/battleui.lua's), chance(c, id)

local AREA = { 91, 114.5, 25, 42 }   -- (the end of the question's box, over the bar's own colours)

return function(engine, deps)
  local P = {}
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a = pcall(f, ...)
    if ok then return a end
  end
  local function ui() return engine("src.core.game3.battle.ui") end
  local function session()
    local Ui = ui()
    return Ui and Ui._session or deps.session()
  end
  local function alive(st, k)
    local x = st.battlers[k]
    return x and x.mon and (tonumber(x.mon.hp) or 0) > 0
  end

  function P.battle()
    local B, Ui = engine("src.core.game3.battle"), ui()
    if not (B and Ui and B.isActive and B.isActive()) then return nil end
    local st = Ui._st
    -- (the touch panel has the mode put away while the game draws its bar)
    if not st or Ui._mode ~= "menu" or Ui._headless or not Ui.waitingForCommand() then return nil end
    if not st.wild or st.safari or st.ghostBattle or st.oldManTutorial or st.pokedude or st.link or Ui._wally
      or st.kinds and st.kinds.tutorial then return nil end
    if st.double and type(st.battlers) == "table" and alive(st, 1) and alive(st, 3) then return nil end
    return st
  end
  function P.hidden()
    local Ui = ui()
    return Ui.bottomUIVisible ~= nil and call(Ui.bottomUIVisible) == false
  end

  function P.master(id) return tonumber(id) == 1 end
  function P.count(_, id)
    local Bag, s = engine("src.core.game3.bag"), session()
    return Bag and s and s.bag and call(Bag.get, s.bag, id) or 0
  end
  function P.first()
    local Bag, s, Cg = engine("src.core.game3.bag"), session(), engine("src.core.game3.battle.catching")
    local rows = Bag and s and s.bag and call(Bag.listPocket, s.bag, "POKE_BALLS")
    for _, row in ipairs(type(rows) == "table" and rows or {}) do
      if not P.master(row.id) and (tonumber(row.qty) or 0) > 0 and Cg and call(Cg.isBall, row.id) then return row.id end
    end
  end
  local C = { battle = true }
  function P.chance(_, id)
    C.session = session()
    return deps.chance(C, id)
  end

  function P.throw(_, id)
    local Ui, BagMenu = ui(), engine("src.ui.game3.bag_menu")
    if call(BagMenu.partyAndStorageFull, session()) == true then
      -- (as its Safari Zone says it)
      local Text = engine("src.core.game3.battle.battle_text")
      Ui._selCmd, Ui._selReturn, Ui._mode = nil, "menu", "selmsg"
      Ui.push(Text.get("STRINGID_BOXISFULL"))
      return true
    end
    local show, opts = rawget(BagMenu, "show"), nil
    BagMenu.show = function(_, o) opts = o end
    local ok, err = pcall(Ui.openBattleBag)
    BagMenu.show = show
    if not ok then error(err, 0) end
    if opts and opts.onBattleUse then opts.onBattleUse(id) return true end
    return false
  end
  function P.press() deps.tap("select") end

  function P.id(ev)
    local Items = engine("src.core.game3.items_data")
    local n = tonumber(ev.ballId) or tonumber(ev.ball)
    if not n and Items and ev.ball then n = tonumber((call(Items.toNumericId, ev.ball))) end
    return n and n > 0 and n or nil
  end

  function P.spot(vp)
    local p = deps.place(vp)
    return p.x, p.y, p.s, AREA
  end

  function P.wrap(Lb)
    local Ui = ui()
    if not (Ui and Ui.handleInput and Ui.openBattleBag and Ui.waitingForCommand) then return false end
    -- (once per process; a mod loaded again takes the place of the last one)
    local slot = Ui.__woobOsLastBall
    if not slot then
      slot = {}
      Ui.__woobOsLastBall = slot
      local inner = Ui.handleInput
      Ui.handleInput = function(input, ...)
        if Ui._mode == "menu" and input and input.wasPressed and input:wasPressed("select") and slot.impl.step(true) then return true end
        return inner(input, ...)
      end
    end
    slot.impl = Lb
    return true
  end
  return P
end
