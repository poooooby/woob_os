-- A battle's own Bag and Pokemon screens on Black / White, behind our windows. The battle is a coroutine that stops at each
-- choice (Battle.choose: a mode, and an answer to come): the window shows the choice and gives the answer (b:advance), so
-- what it does, whose turn it costs and every word are the game's. An item for one of the team is three answers -- the item,
-- who, which move -- given one after the other once all are known.
--
--   Bt = battle(host, Gd, deps)   deps: T, inv (items.lua's), log
--   Bt.panel() -> the choice a window of ours may stand for | nil, kind ("bag" | "party" | "faint" | "learn")
--   Bt.menu(panel, kind) -> ctx.menu (src/apps/menus.lua) ; Bt.done(m) once that window has closed
--   Bt.left(panel) -> the game's own after all ; Bt.current() -> the battle our window is over | nil
--   for the Bag and party rules: Bt.pockets(), Bt.rows(c, pocket), Bt.use(id, ui), Bt.party(), Bt.target(i, ui, id),
--   Bt.chance(id), Bt.matchup(mon), Bt.partner(index) ; Bt.weigh(b, kind, foe) -> 0 .. 4

return function(H, Gd, deps)
  local Bt = {}
  local T, Inv = deps.T, deps.inv
  local engine, call = H.engine, Gd.call
  local cur = nil
  local gone = setmetatable({}, { __mode = "k" })
  local function part(name) return engine("src.core.game5.battle." .. name) end

  function Bt.left(panel) gone[panel] = true end
  function Bt.current() return cur and cur.battle or nil end

  -- (the screen's own table, made anew each time it opens: it tells one choice from the next)
  local function screenOf(b) return b.mode == "bag" and b.sack or b.roster end
  function Bt.panel()
    local g = H.game()
    local b = g and g.mode == "battle" and g.battle
    if not (b and b.script) or b.mode ~= "bag" and b.mode ~= "party" and b.mode ~= "learn" then return nil end
    -- (a lesson and a Battle Video play themselves; a link battle's clock runs)
    if b.kind == "tutorial" or b.duel or b.tape and b.tape.playing or b.mode == "party" and b.targeting then return nil end
    local s = screenOf(b)
    if type(s) ~= "table" or gone[s] then return nil end
    return s, b.mode == "party" and b.mustPick and "faint" or b.mode
  end

  -- ------- the team as its screen lists it: who's out first, a partner's in between theirs (their numbers 7 to 9)
  local function lineup(b, s)
    local records, order = {}, {}
    for k = 1, 6 do
      local at = s and s.order and s.order[k]
      local mon = at and (at > 6 and b.allyTrainer and b.allyTrainer.party[at - 6] or b.p.party[at])
      if mon then records[#records + 1], order[#order + 1] = mon, at end
    end
    return records, order
  end
  -- (up to three of them, and beside a partner not the first ones listed)
  local function outNow(b)
    return function(mon)
      for _, one in ipairs(b.allies or { b.hero }) do if one == mon then return true end end
      return false
    end
  end
  function Bt.partner(index)
    local b = Bt.current()
    if not b or (tonumber(index) or 0) <= 6 or not b.allyTrainer then return nil end
    return Gd.title((b:owner(b.allyTrainer)))
  end

  function Bt.menu(s, kind)
    local b = H.game().battle
    cur = { battle = b, screen = s, mode = b.mode }
    -- (the way in the game fades through is under ours)
    b.touch = nil
    if kind == "bag" then return { kind = "bag", battle = true } end
    if kind == "learn" then
      return { kind = "summary", list = { b.learning }, index = 1, learn = b.candidate and b.candidate.id, back = "party.title" }
    end
    local records, order = lineup(b, s)
    local at = 1
    for k, i in ipairs(order) do if i == b.cursor then at = k end end
    return { kind = "party", party = records, order = order, battle = true, isOut = outNow(b), cursor = at,
             mode = kind == "faint" and "battle_faint" or "battle_switch",
             validate = function(i) return part("BattleParty").refused(b, order[i]) end }
  end

  local function still(c)
    local b = c.battle
    return b.script ~= nil and b.mode == c.mode and screenOf(b) == c.screen
  end
  function Bt.done(m)
    local c = cur
    cur = nil
    if not c or not still(c) then return end
    local b, r = c.battle, m.result or {}
    if r.classic then return Bt.left(c.screen) end
    b.touch, b.showCursor = nil, true
    if c.mode == "learn" then
      local at = r.picked
      return b:advance(type(at) == "number" and at + 1 or nil)
    end
    if c.mode == "party" then
      local index = r.chosen and m.order[r.chosen] or nil
      -- (one must come: the game's own asks again)
      if not index and b.mustPick then return Bt.left(c.screen) end
      return b:advance(index)
    end
    local used = r.battle
    local n = used and Gd.num(used.id)
    if not n then return b:advance(nil) end
    local Balls = part("Balls")
    b.lastItem = n
    if not b.dream and Balls and Balls.valid(n) then b.ballId = n end
    b:advance(n)
    if used.slot and b.mode == "party" and b.targeting then b:advance(used.slot) end
    if used.moveSlot and b.mode == "restore" then b:advance(used.moveSlot) end
    b.touch = nil
  end

  -- ------- the Bag: the game's four pockets, its two of medicine as one
  local POCKETS = { { id = "MEDICINE", 1, 2 }, { id = "POKE_BALLS", 3 }, { id = "BATTLE_ITEMS", 4 } }
  function Bt.pockets() return POCKETS end
  function Bt.rows(_, pocket)
    local b, rows = Bt.current(), {}
    local Items = part("Items")
    if not (b and b.sack and Items) then return rows end
    for _, p in ipairs(POCKETS) do
      if p.id == pocket then
        local seen = {}
        for _, list in ipairs(p) do
          for _, n in ipairs(b.sack.lists[list] or {}) do
            local left = Items.left(b, n)
            if not seen[n] and left > 0 then
              seen[n] = true
              rows[#rows + 1] = Inv.row(Gd.key(n), left)
            end
          end
        end
      end
    end
    return rows
  end
  function Bt.use(id, ui)
    local b, n, Items = Bt.current(), Gd.num(id), part("Items")
    if not (b and n and Items) then return ui.back() end
    local no = Items.refused(b, n)
    if no then return ui.say(b:msg(17, no), function() ui.back() end) end
    if Items.kind(b, n) ~= 2 then return ui.battle(id) end
    ui.party("battleUse", id)
  end
  function Bt.party()
    local b = Bt.current()
    if not b then return {} end
    -- (an item is for one's own only)
    local order, records = {}, {}
    for i, mon in ipairs(b.p.party) do order[i], records[i] = i, mon end
    for k, mon in ipairs(b.allies or { b.hero }) do
      for i = k, #records do
        if records[i] == mon then
          records[k], records[i], order[k], order[i] = records[i], records[k], order[i], order[k]
          break
        end
      end
    end
    return records, order, false, outNow(b)
  end
  function Bt.target(i, ui, id, order)
    local b, n, Items = Bt.current(), Gd.num(id), part("Items")
    local at = order and order[i] or i
    local mon = b and b.p.party[at]
    if not (mon and n and Items) then return ui.close() end
    local function no() ui.say(b:msg(18, 91), function() ui.close() end) end
    if mon.egg or not Items.useful(b, n, mon) then return no() end
    if not Items.needsMove(b, n) then return ui.battle(id, at) end
    local names = {}
    for k, mv in ipairs(mon.moves) do names[k] = Gd.moveName(mv.id) end
    ui.pick(T("sum.pick.pp"), names, function(k)
      if not k then return ui.back("list") end
      if not Items.useful(b, n, mon, k + 1) then return no() end
      ui.battle(id, at, k + 1)
    end)
  end

  -- a Ball's chance, 0 .. 100: a wild one's, unless another mod decides it
  function Bt.chance(id)
    local b, n, Balls = Bt.current(), Gd.num(id), part("Balls")
    if not (b and n and Balls) or b.kind ~= "wild" or b.trainer or b.enemies and #b.enemies > 1 then return nil end
    if b.dream then return 100 end
    if not Balls.valid(n) then return nil end
    local R = engine("src.mods.Runtime")
    if R and R.wantsHook and call(R.wantsHook, "catch.rate") then return nil end
    return tonumber(call(Balls.chance, b, n))
  end

  -- ------- match-ups, by the types alone (what an Ability does to them isn't told)
  function Bt.weigh(b, kind, foe)
    local Rules = part("Rules")
    if not (Rules and foe) then return nil end
    local plain = { id = foe.id, form = foe.form, ability = -1 }
    local stage = b.stages and b.stages[foe]
    local view = setmetatable({ stages = { [plain] = { identified = stage and stage.identified } } }, { __index = b })
    return tonumber(call(Rules.multiplier, view, { kind = kind }, plain))
  end
  -- how one fares against those across: its moves on them at best, their types on it at worst
  function Bt.matchup(mon)
    local b = Bt.current()
    if not b or not mon or mon.egg then return nil end
    local atk, def
    for _, foe in ipairs(b.enemies or { b.foe }) do
      if foe.hp > 0 then
        local sp = b.data:personal(foe.id, foe.form)
        def = math.max(def or 0, Bt.weigh(b, sp.kind, mon) or 0, sp.secondary and sp.secondary ~= sp.kind and Bt.weigh(b, sp.secondary, mon) or 0)
        for _, mv in ipairs(mon.moves or {}) do
          local move = b:move(mv.id)
          if (tonumber(move.power) or 0) > 0 then atk = math.max(atk or 0, Bt.weigh(b, move.kind, foe) or 0) end
        end
      end
    end
    if not def then return nil end
    return atk, def
  end

  return Bt
end
