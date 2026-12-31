-- The Bag of HeartGold / SoulSilver for the shared windows (Boxes' Give, the Mart's Sell, the Bag): the part of
-- src/inventory.lua's interface there is here. These games' PC keeps no items, and their Bag has room for everything,
-- so there's no Items app and no PC rows.
--
--   Inv = items(host, Gd, own)   own: another game's pockets (src/gen5/items.lua)   Inv.pockets(s) ; Inv.bagRows(s, pocket) ; Inv.sortPocket(s, pocket, "name" | "type")
--   Inv.POCKET (the cart's pocket number -> ours) ; Inv.NUM (the other way)

return function(H, Gd, own)
  local Inv = {}
  own = type(own) == "table" and own or {}
  Inv.POCKET = own.POCKET or { "ITEMS", "MEDICINE", "POKE_BALLS", "TM_CASE", "BERRY_POUCH", "MAIL", "BATTLE_ITEMS", "KEY_ITEMS" }
  Inv.NUM = {}
  for i, k in ipairs(Inv.POCKET) do Inv.NUM[k] = i end
  local PLACES = {}
  for i, k in ipairs(Inv.POCKET) do PLACES[i] = { id = k } end

  function Inv.pockets() return PLACES end
  function Inv.row(id, qty)
    local it = Gd.item(id)
    return { id = id, qty = qty, pocket = it and Inv.POCKET[it.pocket], name = Gd.itemName(id), desc = Gd.itemDesc(id),
             important = it and it.kept or false, showQty = not (it and (Inv.POCKET[it.pocket] == "KEY_ITEMS" or it.hm)) }
  end
  local list = own.list or function(I, s, n) return I.list(s, n) end
  local function pocketOf(I, num) return own.POCKET and (Gd.item(Gd.key(num)) or {}).pocket or not own.POCKET and I.pocket(num) or nil end
  function Inv.bagRows(s, pocket)
    local out, I = {}, Gd.inventory()
    for _, n in ipairs(I and s and Gd.call(list, I, s, Inv.NUM[pocket]) or {}) do
      local id = Gd.key(n)
      if Gd.item(id) then out[#out + 1] = Inv.row(id, tonumber(I.count(s, n)) or 0) end
    end
    return out
  end
  function Inv.pcRows() return {} end
  function Inv.pcCount() return 0, 0 end

  -- (the machines and the Berries keep the order of their numbers, as the game has it)
  function Inv.sortPocket(s, pocket, how)
    local I, n = Gd.inventory(), Inv.NUM[pocket]
    if not (I and s and n) then return false, "gone" end
    if pocket == "TM_CASE" or pocket == "BERRY_POUCH" then return false, "fixed" end
    local keyed = {}
    for i, num in ipairs(list(I, s, n)) do keyed[i] = { num = num, name = Gd.itemName(Gd.key(num)):lower() } end
    table.sort(keyed, function(a, b)
      if how ~= "type" and a.name ~= b.name then return a.name < b.name end
      return a.num < b.num
    end)
    local order = {}
    for _, num in ipairs(list(I, s)) do if pocketOf(I, num) ~= n then order[#order + 1] = num end end
    for _, k in ipairs(keyed) do order[#order + 1] = k.num end
    s.bagOrder = order
    return true
  end
  return Inv
end
