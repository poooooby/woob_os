-- Black and White's facts for the models: src/gen4/data.lua's (its header has the interface), with what differs put
-- over them. A Pokemon here is one whole record ({ id, form, level, hp, maxHp, gender 0 | 1, shiny, moves of { id, pp },
-- item, egg ... }: src/core/game5/battle/Data.lua), its species under `id`. Items keep Gen 4's numbers ("I17" is the
-- Potion here too). The cart has no "???" type, so its types from Fire on are one below Gen 3's.
--
--   Gd = data(under)(host)     under: src/gen4/data.lua's
--   more: Gd.rules() -> the engine's tables of this cart (personal, move, stat, pp) ; Gd.spOf(mon)

return function(under)
  return function(H)
    local Gd = under(H, { gen = 5, core = "src.core.game5.", MAX_MONEY = 9999999, SPECIES = 649,
      BANK = { species = 70, type = 199, move = 203, moveDesc = 202, ability = 182, abilityDesc = 183, nature = 24 } })
    local engine, call = H.engine, Gd.call
    local floor = math.floor

    function Gd.rules()
      local g = H.game()
      return g and g.battle and g.battle.data or nil
    end
    -- (the cart's own signs: Pk, Mn, male, female. Its {codes} are for the game's text boxes)
    local SIGNS = { ["\226\146\134"] = "Pk", ["\226\146\135"] = "Mn", ["\226\145\173"] = "\226\153\130", ["\226\145\174"] = "\226\153\128" }
    function Gd.text(bank, id)
      local g = H.game()
      local got = g and g.text and call(g.text.get, g.text, bank, id)
      if type(got) ~= "string" then return nil end
      return (got:gsub("\226[\145\146][\134\135\173\174]", SIGNS):gsub("{%x+:%d+}", ""))
    end

    -- ------- species
    function Gd.addedList()
      local S = engine("src.core.game5.Species")
      return S and call(S.list) or {}
    end
    function Gd.dex(sp)
      sp = Gd.def(sp)
      if not sp or sp <= Gd.SPECIES then return sp or 0 end
      return tonumber(call(engine("src.core.game5.Species").national, sp)) or sp
    end
    Gd.dexShown = Gd.dex
    -- (forms with stats of their own come after the species, from the number their species names)
    local persons = {}
    function Gd.personal(sp, form)
      local cart, D = Gd.cart(), engine("src.core.game5.battle.Data")
      sp = tonumber(sp)
      if not (cart and Gd.def(sp)) then return nil end
      form = D and D.formIndex(sp, tonumber(form)) or 0
      local key = sp + Gd.FORM * form
      local got = persons[key]
      if got == nil then
        got = call(cart.member, cart, "a/0/1/6", sp) or false
        if got and form > 0 then
          local first = got:byte(29) + got:byte(30) * 256
          if first > 0 and form < got:byte(33) then got = call(cart.member, cart, "a/0/1/6", first + form - 1) or got end
        end
        persons[key] = got
      end
      return got or nil
    end

    -- ------- a Pokemon
    function Gd.spOf(mon) return type(mon) == "table" and (mon.id or mon.species) or nil end
    function Gd.isEgg(mon) return type(mon) == "table" and mon.egg == true end
    function Gd.maxHp(mon) return type(mon) == "table" and tonumber(mon.maxHp) or 0 end
    function Gd.hp(mon) return type(mon) == "table" and tonumber(mon.hp) or 0 end
    function Gd.shiny(mon)
      if type(mon) ~= "table" or Gd.isEgg(mon) then return false end
      return mon.shiny == true or mon.isShiny == true
    end
    function Gd.gender(mon)
      if type(mon) ~= "table" or Gd.isEgg(mon) then return nil end
      return mon.gender == 0 and "M" or mon.gender == 1 and "F" or nil
    end
    function Gd.female(mon) return Gd.gender(mon) == "F" end
    -- (its ability: the one kept on it, else its species' in its slot)
    function Gd.ability(mon)
      if type(mon) ~= "table" then return nil end
      if tonumber(mon.ability) and mon.ability > 0 then return mon.ability end
      local d = Gd.personal(Gd.spOf(mon), mon.form)
      if not d then return nil end
      local id = d:byte(24 + (tonumber(mon.abilitySlot) or 1))
      return id and id > 0 and id or d:byte(25)
    end
    -- (hidden: its species' third ability, and not one of its first two)
    function Gd.hiddenAbility(mon)
      local d = type(mon) == "table" and Gd.personal(Gd.spOf(mon), mon.form)
      return d and mon.abilitySlot == 3 and d:byte(27) > 0 and d:byte(27) ~= d:byte(25) and d:byte(27) ~= d:byte(26) or false
    end
    -- (its stats: HP, Attack, Defense, Speed, Special Attack, Special Defense, the cart's order)
    function Gd.stats(mon)
      local R, out = Gd.rules(), {}
      for i = 1, 6 do out[i] = R and tonumber(call(R.stat, R, mon, i)) or 0 end
      return out
    end

    function Gd.typeId(t)
      t = tonumber(t) or 0
      return t >= 9 and t + 1 or t
    end

    -- ------- moves (Gen 4's shape: 0 physical, 1 special, 2 status; an accuracy of 0 never misses)
    local moves, KIND = {}, { [0] = 2, 0, 1 }
    function Gd.move(id)
      id = tonumber(id)
      local R = Gd.rules()
      if not (id and R) then return nil end
      local got = moves[id]
      if got == nil then
        local m = call(R.move, R, id)
        got = m and { power = m.power, accuracy = m.accuracy <= 100 and m.accuracy or 0, type = Gd.typeId(m.kind),
                      category = KIND[m.category] or 2, maxPP = m.pp } or false
        moves[id] = got
      end
      return got or nil
    end

    -- ------- items: { id, num, pocket (Inv.POCKET's), name, price, kept, move, hm }
    local function Inv() return engine("src.core.game5.Inventory") end
    Gd.inventory = Inv
    local items = {}
    function Gd.item(id)
      local got = items[id]
      if got ~= nil then return got or nil end
      local I, cart, n = Inv(), Gd.cart(), Gd.num(id)
      if not (I and cart) then return nil end
      got = false
      local info = n and n <= 626 and call(I.info, cart, n)
      local name = info and Gd.text(54, n)
      if name and name ~= "" and name ~= "???" then
        got = { id = id, num = n, pocket = info.pocket + 1, raw = name, price = tonumber(info.price) or 0, move = info.machine,
                kept = info.pocket == 4 or info.machine ~= nil, hm = n >= 420 and n <= 425 }
      end
      items[id] = got
      return got or nil
    end
    function Gd.itemDesc(id)
      local it = Gd.item(id)
      if not it then return "" end
      if not it.desc then it.desc = Gd.clean(Gd.text(53, it.num)) end
      return it.desc
    end

    -- (where a save stands, as the game's own cards have it: the first chapters' places go by a word)
    local EARLY = { home = 32, bedroom = 32, lab = 35, bianca = 34 }
    function Gd.placeOf(s)
      local g = H.game()
      if s.map == "route" or s.map == "town" then return Gd.placeName(s.map == "town" and 4 or 14) end
      if EARLY[s.map] then
        return Gd.clean((call(g.text.get, g.text, 428, EARLY[s.map], true) or ""):gsub("{0100:0}", function() return tostring(s.name or "") end))
      end
      local z = call(g.field.zone, g.field, s.map)
      return z and z.place and Gd.placeName(z.place) or nil
    end

    -- (where one was met, by the numbers it's kept with; the player's own house has their name in it)
    function Gd.placeName(id)
      local V = engine("src.core.game5.menu.SummaryView")
      local name = call(V and V.place, H.game(), tonumber(id))
      if type(name) ~= "string" then return nil end
      local s = H.session()
      name = name:gsub("{0100:0}", function() return s and s.name or "" end):gsub("{%x+:%d+}", "")
      return name:find("%w") and Gd.clean(name) or nil
    end
    -- (Gen 4's methods by Gen 4's numbers, and 27: traded for its partner)
    Gd.EVOLUTIONS = { file = "a/0/1/9", method = function(m) return m == 7 and 27 or m > 7 and m - 1 or m end }

    function Gd.nature(mon) return tonumber(mon and mon.nature) or 0 end
    function Gd.badges(s)
      local n = 0
      for i = 1, 8 do if s and s.badges and s.badges[i] then n = n + 1 end end
      return n
    end
    local forget = Gd.forget
    function Gd.forget()
      forget()
      persons, moves, items = {}, {}, {}
    end
    return Gd
  end
end
