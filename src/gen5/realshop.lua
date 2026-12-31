-- The real shops on Black / White: a clerk's counter (menu/Shop.lua's run, which waits in the script's event) opens our
-- Mart full screen with that counter's model (src/shop.lua), as src/gen4/realshop.lua does. What it sells and its prices
-- are the offer the script hands over (Black City's prices among them), and buying is the game's own function. Selling is
-- a choice of the clerk's of its own: the Bag (src/gen5/menus.lua). The game's own: a counter that takes Battle Points,
-- the option off, anything failing.
--
--   Rs = realshop(host, Gd, deps)   deps: Sh, base (env.mart), T, makeShop, themes, clerk(), on(), log
--   Rs.model(game, offer) -> the counter's model | nil ; Rs.open(game, offer) -> open(done) for Mn.ask | nil

return function(H, Gd, deps)
  local Rs = {}
  local engine, call = H.engine, Gd.call
  local BALL, PREMIER, POTION = 4, 12, 17
  -- (what a shelf mostly holds, in the themes' own words)
  local HOLDS = { MEDICINE = "POTION", POKE_BALLS = "BALL", TM_CASE = "TM", BATTLE_ITEMS = "X " }
  local POCKET = { "ITEMS", "MEDICINE", "TM_CASE", "BERRY_POUCH", "KEY_ITEMS" }
  -- (Energy Powder, Energy Root, Heal Powder, Revival Herb)
  local HERB = { [34] = true, [35] = true, [36] = true, [37] = true }
  -- (the Bag has no pocket for Balls -- 1 to 16, Johto's, the Dream World's -- nor for X Attack and the rest: a shelf has)
  local function shelf(n, pocket)
    if n <= 16 or n >= 492 and n <= 500 or n == 576 then return "POKE_BALLS" end
    if n >= 55 and n <= 62 then return "BATTLE_ITEMS" end
    return POCKET[tonumber(pocket)] or "ITEMS"
  end
  local function holds(n, pocket)
    if n >= 80 and n <= 85 or n >= 107 and n <= 109 then return "STONE" end
    return HOLDS[pocket] or "ITEM"
  end

  function Rs.model(g, offer)
    local I = engine("src.core.game5.Inventory")
    if not I or type(offer) ~= "table" or type(offer.items) ~= "table" or offer.points then return nil end
    local p, cart, prices = g.player, g.cart, offer.prices or {}
    local rows, names, herbs, sells = {}, {}, true, {}
    for _, n in ipairs(offer.items) do
      local id, info = Gd.key(n), call(I.info, cart, n)
      local it = Gd.item(id)
      if not (it and info) then return nil end
      herbs, sells[n] = herbs and HERB[n] == true, true
      local pocket = shelf(n, it.pocket)
      names[#names + 1] = holds(n, pocket)
      local tm = info.machine and true or nil
      rows[#rows + 1] = { id = id, num = n, price = math.floor(tonumber(prices[n] or info.price) or 0), name = Gd.itemName(id),
                          desc = Gd.itemDesc(id), pocket = pocket, one = tm, soldOut = tm and I.count(p, n) > 0 or nil }
    end
    if #rows == 0 then return nil end
    -- (a Mart's first clerk sells Poke Balls and Potions ; the others, and the mall's, look like what's on their shelves)
    local T, Th = deps.T, deps.themes
    local theme, kind = Th.pick({ kind = herbs and "herb" or "mart" })
    if not herbs and not (sells[BALL] and sells[POTION]) then theme = Th.pick({ map = "DEPT", names = names }) end
    local zone = g.field and call(g.field.zone, g.field, p.map)
    local place = zone and Gd.clean(Gd.text(89, zone.place)) or ""
    return deps.makeShop({
      base = deps.base, rows = rows, kind = kind, theme = theme, sub = T("shop.kind." .. kind), tabKey = "shop.goods", buyOnly = true,
      maxQty = 99, title = place ~= "" and place or T("app.mart"), clerk = deps.clerk and deps.clerk() or nil,
      buy = function(_, row, qty)
        if row.price * qty > (tonumber(p.money) or 0) then return false, "money" end
        if I.count(p, row.num) + qty > (row.one and 1 or 999) then return false, "bag_full" end
        if I.buy(cart, p, row.num, qty, prices[row.num]) ~= true then return false, "bag_full" end
        -- (ten Poke Balls at once: a Premier Ball)
        return true, row.num == BALL and qty >= 10 and I.add(p, PREMIER, 1) == true
      end,
    })
  end

  function Rs.open(g, offer)
    if not (deps.on == nil or deps.on() == true) then return nil end
    local model = Rs.model(g, offer)
    if not model then return nil end
    return function(done)
      return deps.Sh.openFull("mart", g.player, done, nil, { mode = "shop", shop = model, backKey = "hint.close", veil = true })
    end
  end
  return Rs
end
