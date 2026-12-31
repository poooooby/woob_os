-- The Bag of Black / White for the shared windows: src/gen4/items.lua's (its header) over this game's five pockets.
--
--   Inv = items(under)(host, Gd)

return function(under)
  return function(H, Gd)
    return under(H, Gd, {
      POCKET = { "ITEMS", "MEDICINE", "TM_CASE", "BERRY_POUCH", "KEY_ITEMS" },
      -- (the save's items in the Bag's order; a pocket's alone)
      list = function(I, s, pocket)
        local all = I.list(Gd.cart(), s)
        if not pocket then return all end
        local out = {}
        for _, n in ipairs(all) do
          local it = Gd.item(Gd.key(n))
          if it and it.pocket == pocket then out[#out + 1] = n end
        end
        return out
      end })
  end
end
