-- The real shops on HeartGold / SoulSilver: a clerk's counter (Mart.new, begun by a script's "mart") opens our Mart full
-- screen with that counter's model (src/shop.lua), as src/gb/realshop.lua does. The game's own counter is made first and
-- kept unseen: what it lists, its prices, its room, its payment and the Premier Ball are asked of it (`goods`), so a
-- counter another mod changed is the one shown. These counters only sell: selling is a choice of the clerk's of its own,
-- and that is the Bag (src/gen4/bag.lua "shop"). The option off, or anything failing: the game's own.
--
--   Rs = realshop(host, Gd, deps)   deps: Sh, base (env.mart), T, makeShop, themes, clerk(), place(section) -> its name,
--                                   standIn(), on(), log
--   Rs.model(counter, player) -> the counter's model ; Rs.open(counter, player, done) -> a stand-in for game.menu | nil

return function(H, Gd, deps)
  local Rs = {}
  local engine, call = H.engine, Gd.call
  local floor = math.floor
  local POCKET = { "ITEMS", "MEDICINE", "POKE_BALLS", "TM_CASE", "BERRY_POUCH", "MAIL", "BATTLE_ITEMS", "KEY_ITEMS" }
  -- (what a shelf mostly holds, for a department store's floor: by the pocket, in the themes' own words)
  local HOLDS = { MEDICINE = "POTION", POKE_BALLS = "BALL", TM_CASE = "TM", BATTLE_ITEMS = "X ", MAIL = "MAIL" }
  -- (Energy Powder, Energy Root, Heal Powder, Revival Herb)
  local HERB = { [34] = true, [35] = true, [36] = true, [37] = true }

  function Rs.model(counter, p)
    local goods = counter and counter.goods
    local I, Maps = Gd.inventory(), engine("src.core.game4.Maps")
    if type(goods) ~= "table" or type(goods.items) ~= "table" or not I then return nil end
    -- (points, stickers and the like: not a shop's)
    if goods.points or goods.single or goods.gone then return nil end
    local rows, names, herbs = {}, {}, true
    for _, n in ipairs(goods.items) do
      local id = Gd.key(n)
      local it = Gd.item(id)
      if not it then return nil end
      local pocket = POCKET[call(I.pocket, n) or 1] or "ITEMS"
      herbs = herbs and HERB[n] == true
      names[#names + 1] = HOLDS[pocket] or "ITEM"
      rows[#rows + 1] = { id = id, num = n, price = floor(tonumber(goods.price(n)) or 0), name = Gd.itemName(id),
                          desc = Gd.itemDesc(id), pocket = pocket }
    end
    if #rows == 0 then return nil end
    local map = Maps and Maps[p.map] or {}
    -- (the engine's own name of the map, never one on screen)
    local key = tostring(map.name or ""):upper():gsub("[^%w]+", "_")
    local T, Th = deps.T, deps.themes
    local theme, kind = Th.pick({ map = key, kind = herbs and "herb" or "mart", names = names })
    local sub = T("shop.kind." .. kind)
    local fl = Th.floor(key)
    if kind == "dept" and fl and fl ~= "rooftop" then sub = sub .. " · " .. fl end
    return deps.makeShop({
      base = deps.base, rows = rows, kind = kind, theme = theme, sub = sub, tabKey = "shop.goods", buyOnly = true,
      title = deps.place and deps.place(map.section) or T("app.mart"), clerk = deps.clerk and deps.clerk() or nil,
      buy = function(_, row, qty)
        local cost = row.price * qty
        if cost > goods.money() then return false, "money" end
        if not goods.room(row.num, qty) then return false, "bag_full" end
        goods.take(row.num, qty)
        goods.pay(cost)
        local Records = engine("src.core.game4.Records")
        if Records then call(Records.add, p, 36, cost) end
        return true, goods.bonus ~= nil and goods.bonus(row.num, qty) == true
      end,
    })
  end

  function Rs.open(counter, p, done)
    if not (deps.on == nil or deps.on() == true) then return nil end
    local model = Rs.model(counter, p)
    if not model then return nil end
    local ok = deps.Sh.openFull("mart", p, done, nil, { mode = "shop", shop = model, backKey = "hint.close", veil = true })
    return ok and deps.standIn() or nil
  end
  return Rs
end
