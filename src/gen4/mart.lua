-- The Mart app's shop on HeartGold / SoulSilver: src/gb/mart.lua's interface (src/mart.lua's header) over this game's
-- Bag and prices, a Premier Ball with ten Poke Balls as its own shops give.
--
--   Mt = mart(host, Gd, Inv, deps)   deps.save ("mart") ; deps.pay(s, n) -> what the player got

local floor, max, min = math.floor, math.max, math.min

return function(H, Gd, Inv, deps)
  deps = deps or {}
  local ID, call = Gd.ID, Gd.call
  local Mt = { MAX_QTY = 99, store = deps.save }
  local STOCK = {
    { key = "mart.balls", items = { { ID.POKE_BALL, 0 }, { ID.GREAT_BALL, 1 }, { ID.HEAL_BALL, 2 }, { ID.NEST_BALL, 3 },
      { ID.NET_BALL, 3 }, { ID.ULTRA_BALL, 5 }, { ID.DIVE_BALL, 5 }, { ID.DUSK_BALL, 5 }, { ID.REPEAT_BALL, 5 },
      { ID.TIMER_BALL, 5 }, { ID.QUICK_BALL, 6 }, { ID.LUXURY_BALL, 6 } } },
    { key = "mart.medicine", items = { { ID.POTION, 0 }, { ID.ANTIDOTE, 0 }, { ID.PARLYZ_HEAL, 0 }, { ID.AWAKENING, 0 },
      { ID.BURN_HEAL, 0 }, { ID.ICE_HEAL, 0 }, { ID.SUPER_POTION, 1 }, { ID.HYPER_POTION, 3 }, { ID.REVIVE, 3 },
      { ID.FULL_HEAL, 5 }, { ID.MAX_POTION, 7 }, { ID.FULL_RESTORE, 8 } } },
    { key = "mart.battle", items = { { ID.X_ATTACK, 2 }, { ID.X_DEFEND, 2 }, { ID.X_SPEED, 2 }, { ID.X_ACCURACY, 2 },
      { ID.X_SPECIAL, 2 }, { ID.X_SP_DEF, 2 }, { ID.GUARD_SPEC, 2 }, { ID.DIRE_HIT, 2 } } },
    { key = "mart.field", items = { { ID.REPEL, 0 }, { ID.ESCAPE_ROPE, 0 }, { ID.SUPER_REPEL, 3 }, { ID.MAX_REPEL, 5 } } },
  }
  local needs = {}
  for _, t in ipairs(STOCK) do for _, e in ipairs(t.items) do needs[Gd.key(e[1])] = e[2] end end

  function Mt.price(id)
    local it = Gd.item(id)
    return it and it.price > 0 and it.price or nil
  end
  function Mt.nameOf(id) return Gd.itemName(id) end
  function Mt.sellPrice(id)
    local it = Gd.item(id)
    if not it or it.kept then return nil end
    local p = floor(it.price / 2)
    return p > 0 and p or nil
  end
  function Mt.sellTotal(id, qty)
    local unit = Mt.sellPrice(id)
    return unit and unit * max(1, floor(tonumber(qty) or 1)) or nil
  end
  local tabs
  function Mt.tabs()
    if tabs then return tabs end
    local made = {}
    for i, t in ipairs(STOCK) do
      local rows = {}
      for _, e in ipairs(t.items) do
        local id = Gd.key(e[1])
        local price = Mt.price(id)
        if price then
          rows[#rows + 1] = { id = id, badges = e[2], price = price, name = Gd.itemName(id), desc = Gd.itemDesc(id) }
        end
      end
      made[i] = { key = t.key, rows = rows }
    end
    if #made[1].rows > 0 then tabs = made end
    return made
  end
  function Mt.badges(s) return min(8, Gd.badges(s)) end
  function Mt.inBag(s, id)
    local n = Gd.num(id)
    return n and s and tonumber(call(Gd.inventory().count, s, n)) or 0
  end
  function Mt.money(s) return Gd.money(s) end

  function Mt.buy(s, id, qty, badges)
    qty = max(1, floor(tonumber(qty) or 1))
    local I = Gd.inventory()
    if not (s and I) then return false, "bag_full" end
    if not needs[id] then return false, "gone" end
    if needs[id] > (badges or 0) then return false, "badges" end
    local price = Mt.price(id)
    if not price then return false, "gone" end
    if price * qty > Gd.money(s) then return false, "money" end
    if call(I.add, s, Gd.num(id), qty) ~= true then return false, "bag_full" end
    Gd.setMoney(s, Gd.money(s) - price * qty)
    return true, Gd.num(id) == ID.POKE_BALL and qty >= 10 and call(I.add, s, ID.PREMIER_BALL, 1) == true
  end
  function Mt.remove(s, id, qty)
    local n = Gd.num(id)
    return n ~= nil and s ~= nil and call(Gd.inventory().remove, s, n, max(1, floor(tonumber(qty) or 1))) == true
  end
  function Mt.sell(s, id, qty)
    qty = max(1, floor(tonumber(qty) or 1))
    local earned = Mt.sellTotal(id, qty)
    if not s then return false, "gone" end
    if not earned then return false, "cant_sell" end
    if not Mt.remove(s, id, qty) then return false, "gone" end
    return true, deps.pay and deps.pay(s, earned) or Gd.addMoney(s, earned)
  end
  function Mt.sellRows(s, pocket)
    local out = Inv.bagRows(s, pocket)
    for _, r in ipairs(out) do r.price = Mt.sellPrice(r.id) end
    return out
  end

  local loose
  function Mt.seen()
    local d = Mt.store and Mt.store:get("mart") or loose
    return type(d) == "table" and tonumber(d.seen) or nil
  end
  function Mt.see(n)
    local d = { seen = floor(tonumber(n) or 0) }
    if Mt.store then Mt.store:set("mart", d) else loose = d end
  end
  return Mt
end
