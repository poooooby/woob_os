-- The Bag behind the modern menus' Bag on Black / White (src/bag_rules.lua's interface): the game's five pockets. USE,
-- GIVE and CHECK are the game's own scripts (src/gen5/offscreen.lua); TOSS asks how many, then in the game's words; REGISTER
-- is the Ready list's (Y); an item is moved and a pocket sorted in the save's own order.
--
--   Bg = bag(host, Gd, deps)   deps: T, inv (items.lua's), mart (env.mart), os (offscreen.lua's), party, battle (its own rules, or nil)

return function(H, Gd, deps)
  local Bg = {}
  local T, Inv, Os, Pt, Bt = deps.T, deps.inv, deps.os, deps.party, deps.battle
  local engine, call = H.engine, Gd.call
  local function Ready() return engine("src.core.game5.menu.Ready") end
  local function Trash() return engine("src.core.game5.menu.Trash") end
  local function isMail(n) local M = engine("src.core.game5.Mail") return M ~= nil and call(M.is, n) == true end
  function Bg.se(name, alt) H.se(name, alt) end
  local function words(id, ...) return H.game().battle:msg(3, id, ...) end
  -- (one of them, or several: the game has a name for each)
  local function named(n, qty) return H.game().text:get(qty == 1 and 54 or 280, n) end

  function Bg.pockets(c)
    local out = {}
    for _, p in ipairs(c.battle and Bt and Bt.pockets(c) or Inv.pockets(c.session)) do
      -- (choosing what to give: a machine or a key item can't be held)
      if not (c.location == "party" and (p.id == "KEY_ITEMS" or p.id == "TM_CASE")) then out[#out + 1] = p.id end
    end
    return out
  end
  function Bg.rows(c, pocket)
    if c.battle and Bt then return Bt.rows(c, pocket) end
    local rows, R = Inv.bagRows(c.session, pocket), Ready()
    if pocket == "KEY_ITEMS" and R then
      for _, r in ipairs(rows) do
        local at = R.items[Gd.num(r.id)]
        r.registered = at ~= nil and R.has(c.session, at)
      end
    end
    return rows
  end

  local WORD = { USE = "bag.act.use", GIVE = "bag.act.give", TOSS = "bag.act.toss", CANCEL = "party.act.cancel",
                 SET = "bag.act.register", UNSET = "bag.act.deselect" }
  local function act(a, text) return { act = a, text = text or T(WORD[a]) } end
  local function own(id) return Gd.title(Gd.clean(Gd.text(3, id))) end
  function Bg.actions(c, _, row)
    local n, I, R, g = row and Gd.num(row.id), Gd.inventory(), Ready(), H.game()
    if not (n and I) then return {} end
    if c.battle then return { act("USE"), act("CANCEL") } end
    local rows, info = {}, I.info(g.cart, n)
    local someone = c.session.party and c.session.party[1]
    if isMail(n) then
      rows[1] = act("CHECK", own(16))
      if someone then rows[2] = act("GIVE") end
    else
      if I.usable(g.cart, n) then rows[1] = act("USE", n == 450 and c.session.cycling and own(6) or nil) end
      if R and R.items[n] then rows[#rows + 1] = act(R.has(c.session, R.items[n]) and "UNSET" or "SET") end
      if someone and info.pocket ~= 4 and not info.machine then rows[#rows + 1] = act("GIVE") end
    end
    if call(Trash().allowed, g, n) then rows[#rows + 1] = act("TOSS") end
    rows[#rows + 1] = act("CANCEL")
    return rows
  end

  function Bg.act(c, a, row, ui)
    local n, R = Gd.num(row.id), Ready()
    if a == "USE" and c.battle then return Bt.use(row.id, ui) end
    if a == "USE" then return Os.use(row.id, ui) end
    if a == "GIVE" then
      if c.location ~= "party" then return ui.party("give", row.id) end
      return ui.chosen(row.id)
    end
    if a == "CHECK" then return Os.check(row.id, ui) end
    local full = a == "SET" and #(c.session.ready or {}) >= R.limit
    if full then return H.se("ui.deny") end
    R.toggle(c.session, R.items[n])
    ui.refresh()
  end

  function Bg.toss(c, row, qty, ui)
    local n = Gd.num(row.id)
    ui.ask(words(55, named(n, qty), qty), function(yes)
      if not yes then return end
      Gd.inventory().remove(c.session, n, qty)
      ui.refresh()
      ui.say(words(54, named(n, qty), qty))
    end)
  end

  -- (the machines and the Berries keep the game's order)
  local function ordered(c, pocket) return not (c.battle or c.location) and pocket ~= "TM_CASE" and pocket ~= "BERRY_POUCH" end
  Bg.canMove, Bg.canSort = ordered, ordered
  function Bg.move(c, pocket, from, to)
    local I, g = Gd.inventory(), H.game()
    if from == to then return false end
    local all, mine = I.list(g.cart, c.session), {}
    for i, n in ipairs(all) do
      local it = Gd.item(Gd.key(n))
      if it and it.pocket == Inv.NUM[pocket] then mine[#mine + 1] = i end
    end
    if not (mine[from] and mine[to]) then return false end
    table.insert(all, mine[to], table.remove(all, mine[from]))
    c.session.bagOrder = all
    return true
  end
  function Bg.sort(c, pocket, how) return Inv.sortPocket(c.session, pocket, how) end

  function Bg.catchChance(c, id) return c.battle and Bt and Bt.chance(id) or nil end
  function Bg.chanceText(p)
    if not p then return nil end
    if p >= 99.95 then return "100%" end
    if p < 1 then return "<1%" end
    return ("%d%%"):format(math.floor(p + 0.5))
  end
  function Bg.giveSource() return nil end
  function Bg.battleParty() if Bt then return Bt.party() end end
  function Bg.battleUse(_, _, order, i, item, ui) return Bt.target(i, ui, item, order) end
  function Bg.deposit() end

  -- (a clerk's "Sell": half the price, paid as the Mart app pays: past a full wallet, the Bank)
  function Bg.sellPrice(_, row)
    local unit = deps.mart and deps.mart.sellPrice(row.id)
    if unit then return unit end
    return 0, words(77, named(Gd.num(row.id), 1))
  end
  function Bg.sell(c, row, qty, ui)
    local unit = Bg.sellPrice(c, row)
    local earn = unit * qty
    ui.sellAsk(row, qty, unit, earn, words(79, earn), function(yes)
      if not yes then return end
      H.se("ui.money")
      deps.mart.sell(c.session, row.id, qty)
      ui.refresh()
      ui.say(words(80, named(Gd.num(row.id), qty), earn))
    end)
  end
  Bg.party = Pt
  return Bg
end
