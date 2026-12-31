-- The Bag behind the modern menus' Bag on HeartGold / SoulSilver (src/bag_rules.lua's interface, so src/apps/bag.lua and
-- bag_view.lua are unchanged): the game's eight pockets. USE and GIVE are the game's own Bag's, run off the screen
-- (src/gen4/offscreen.lua); TOSS asks how many, then the game's question and words; REGISTER for the two buttons; CHECK
-- shows a letter's paper; an item is moved and a pocket sorted in the save's own order.
--
--   Bg = bag(host, Gd, deps)   deps: T, inv (items.lua's), mart (env.mart), os (offscreen.lua's), battle (battle.lua's), party, log

return function(H, Gd, deps)
  local Bg = {}
  local T, Inv, Os, Pt, Bt = deps.T, deps.inv, deps.os, deps.party, deps.battle
  local engine, call = H.engine, Gd.call
  local function cart() return Gd.cart() end
  local function reg() return engine("src.core.game4.field.Registered") end
  Bg.se = function(name, alt) H.se(name, alt) end

  -- (a battle's: what the game's own four lists hold, in the pockets they're carried in)
  local function useful(c, pocket)
    local out = {}
    for _, r in ipairs(Inv.bagRows(c.session, pocket)) do if Bt.fits(Gd.num(r.id)) then out[#out + 1] = r end end
    return out
  end
  function Bg.pockets(c)
    local out = {}
    if c.battle then
      for _, p in ipairs(Inv.pockets(c.session)) do
        if p.id == "MEDICINE" or p.id == "POKE_BALLS" or #useful(c, p.id) > 0 then out[#out + 1] = p.id end
      end
      return out
    end
    for _, p in ipairs(Inv.pockets(c.session)) do
      -- (choosing what to give: a key item can't be held)
      if not (c.location == "party" and p.id == "KEY_ITEMS") then out[#out + 1] = p.id end
    end
    return out
  end
  function Bg.rows(c, pocket)
    if c.battle then return useful(c, pocket) end
    local rows, R = Inv.bagRows(c.session, pocket), reg()
    for _, r in ipairs(rows) do
      r.registered = pocket == "KEY_ITEMS" and R ~= nil and call(R.slot, c.session, Gd.num(r.id)) ~= nil
    end
    return rows
  end

  local WORD = { USE = "bag.act.use", GIVE = "bag.act.give", TOSS = "bag.act.toss", CANCEL = "party.act.cancel",
                 SET = "bag.act.register", UNSET = "bag.act.deselect", CHECK = "bag.act.checkTag" }
  local function act(a, text) return { act = a, text = text or T(WORD[a]) } end
  -- (as the game's: riding, the Bicycle's is to walk; the radio's old sounds on, to stop them; a letter's its paper)
  local function first(c, pocket, n)
    if pocket == "MAIL" then return act("CHECK", Gd.title(Gd.clean(Gd.text(10, 16)))) end
    local B, L, Tr = engine("src.core.game4.Bag"), engine("src.core.game4.ItemList"), engine("src.core.game4.field.Travel")
    if not (B and call(B.usable, cart(), n)) then return nil end
    local base, g = L and L.base(n) or n, H.game()
    if Tr and base == Tr.item and call(Tr.riding, c.session) then return act("USE", Gd.title(Gd.clean(Gd.text(10, 6)))) end
    if base == 502 and g.audio and g.audio.gameBoy then return act("USE", Gd.title(Gd.clean(Gd.text(10, 128)))) end
    return act("USE")
  end
  function Bg.actions(c, pocket, row)
    local n, I, R = row and Gd.num(row.id), Gd.inventory(), reg()
    if not (n and I) then return {} end
    if c.battle then return { act("USE"), act("CANCEL") } end
    local rows = {}
    rows[1] = first(c, pocket, n)
    if I.holdable(cart(), n) and c.session.party and c.session.party[1] then rows[#rows + 1] = act("GIVE") end
    if R and call(R.can, cart(), n) then rows[#rows + 1] = act(row.registered and "UNSET" or "SET")
    elseif I.disposable(cart(), n) then rows[#rows + 1] = act("TOSS") end
    rows[#rows + 1] = act("CANCEL")
    return rows
  end

  function Bg.act(c, a, row, ui)
    local n = Gd.num(row.id)
    if a == "USE" and c.battle then return Bt.use(row.id, ui) end
    if a == "USE" then return Os.use(row.id, ui) end
    if a == "GIVE" then
      if c.location ~= "party" then return Os.act(row.id, 3, ui) end
      if not Gd.inventory().holdable(cart(), n) then return ui.say(Os.text(10, 47, Gd.itemName(row.id))) end
      return ui.chosen(row.id)
    end
    if a == "CHECK" then
      local L = engine("src.core.game4.mail.Letter")
      ui.back()
      if L then L.preview(H.game(), n) end
      return
    end
    local R = reg()
    if a == "UNSET" then call(R.remove, c.session, n)
    elseif a == "SET" and not call(R.add, c.session, n) then return ui.say(Os.text(10, 103)) end
    ui.refresh()
  end

  function Bg.toss(c, row, qty, ui)
    local n, I = Gd.num(row.id), Gd.inventory()
    local vars = { Gd.clean(Gd.text(qty > 1 and 224 or 222, n)), tostring(qty) }
    ui.ask(Os.text(10, 55, vars), function(yes)
      if not yes then return end
      I.remove(c.session, n, qty)
      ui.refresh()
      ui.say(Os.text(10, 54, vars))
    end)
  end

  -- (the machines and the Berries keep the order of their numbers)
  local function ordered(c, pocket) return not (c.battle or c.location) and pocket ~= "TM_CASE" and pocket ~= "BERRY_POUCH" end
  Bg.canMove, Bg.canSort = ordered, ordered
  function Bg.move(c, pocket, from, to)
    local I = Gd.inventory()
    local n = I and I.list(c.session, Inv.NUM[pocket])[from]
    if not n or from == to then return false end
    I.place(c.session, n, to)
    return true
  end
  function Bg.sort(c, pocket, how) return Inv.sortPocket(c.session, pocket, how) end

  function Bg.catchChance(c, id) return c.battle and Bt.chance(id) or nil end
  function Bg.chanceText(p)
    if not p then return nil end
    if p >= 99.95 then return "100%" end
    if p < 1 then return "<1%" end
    return ("%d%%"):format(math.floor(p + 0.5))
  end
  function Bg.giveSource() return nil end
  function Bg.battleParty() return Bt.party() end
  function Bg.battleUse(_, _, _, i, item, ui) return Bt.target(i, ui, item) end
  function Bg.deposit() end
  -- (a clerk's "sell": the game's words, half the price, paid as the Mart app pays: past a full wallet, the Bank)
  function Bg.sellPrice(_, row)
    local unit = deps.mart and deps.mart.sellPrice(row.id)
    if unit then return unit end
    return 0, Os.text(10, 76, Gd.itemName(row.id))
  end
  function Bg.sell(c, row, qty, ui)
    local unit = Bg.sellPrice(c, row)
    local earn = unit * qty
    ui.sellAsk(row, qty, unit, earn, Os.text(10, 78, tostring(earn)), function(yes)
      if not yes then return end
      H.se("ui.money")
      deps.mart.sell(c.session, row.id, qty)
      ui.refresh()
      ui.say(Os.text(10, 79, { Gd.clean(Gd.text(qty > 1 and 224 or 222, Gd.num(row.id))), tostring(earn) }))
    end)
  end
  Bg.party = Pt
  return Bg
end
