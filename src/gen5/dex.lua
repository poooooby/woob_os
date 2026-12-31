-- The Pokedex's model on Black / White: src/gen4/dex.lua's (its header) with this game's own book -- Unova's numbers
-- (Victini's is 000), what a species' record holds, its moves, its forms and where it lives by the season.
--
--   Dx = dex(under)(host, Gd, deps)

local floor, max, min = math.floor, math.max, math.min

-- (the wild tables in the engine's order, and what the page calls each)
local METHODS = { "grass", "dark", "shaking", "surf", "ripple", "super", "rippleRod" }
local SEASONS = { "spring", "summer", "autumn", "winter" }

return function(under)
  return function(H, Gd, deps)
    local engine, call = H.engine, Gd.call
    local function u16(d, at) return (d:byte(at) or 0) + (d:byte(at + 1) or 0) * 256 end

    local function own(Dx, common)
      local word, moveRow, split = common.word, common.moveRow, common.split
      local O = { REGION = "unova", WORDS = 236, CATEGORY = 260 }
      O.FIELD = { catch = 9, exp = function(d) return u16(d, 35) end, ratio = 19, hatch = 20, steps = 257, friend = 21,
                  growth = 22, groups = 23, abilities = { 25, 26, 27 } }
      function O.measures(d) return u16(d, 37), u16(d, 39) end
      function O.numbers()
        local S, cart, out = engine("src.core.game5.Species"), Gd.cart(), {}
        if not (S and cart) then return nil end
        for sp = 1, Gd.SPECIES do
          local n = call(S.unova, cart, sp)
          if n and n ~= 999 then out[sp] = n end
        end
        return out
      end
      function O.partner(sp) return sp == 588 and 616 or 588 end

      function O.moves(sp)
        local base, form = split(sp)
        local out, R, I, cart = { level = {}, tm = {}, egg = {}, tutor = {} }, Gd.rules(), Gd.inventory(), Gd.cart()
        local d, per = Gd.personal(base, form), R and call(R.personal, R, base, form)
        for _, e in ipairs(per and per.learn or {}) do out.level[#out.level + 1] = moveRow(e.id, tostring(e.level)) end
        local function machine(item, tag)
          local info = I and call(I.info, cart, item)
          if not (d and info and info.machine) then return end
          if floor((d:byte(41 + floor(info.bit / 8)) or 0) / 2 ^ (info.bit % 8)) % 2 == 1 then
            out.tm[#out.tm + 1] = moveRow(info.machine, tag)
          end
        end
        for n = 1, 95 do machine(n <= 92 and 327 + n or 525 + n, ("TM%02d"):format(n)) end
        for n = 1, 6 do machine(419 + n, ("HM%02d"):format(n)) end
        local eggs = call(cart.member, cart, "a/1/2/3", base)
        for i = 1, type(eggs) == "string" and #eggs >= 2 and u16(eggs, 1) or 0 do
          local id = u16(eggs, 1 + i * 2)
          if id > 0 then out.egg[#out.egg + 1] = moveRow(id) end
        end
        return out
      end

      -- the places, a map's share of a species in each season; maps of one name are one row at the best of them
      function O.where(finish)
        local g, R, out = H.game(), Gd.rules(), {}
        local F = g and g.field
        if not (F and R and F.zoneCount) then return nil end
        local place = deps.place or tostring
        for id = 0, F.zoneCount - 1 do
          local zone = call(F.zone, F, F:mapName(id))
          local area = zone and zone.encounter
          if area then
            local here = {}
            for m, method in ipairs(METHODS) do
              for season = 1, 4 do
                for _, sl in ipairs((call(R.rate, R, area, m, season) or 0) > 0 and call(R.wildSlots, R, area, m, season) or {}) do
                  if Gd.def(sl.species) then
                    local key = sl.species * 8 + m
                    local r = here[key]
                    if not r then
                      r = { sp = sl.species, method = method, lo = 100, hi = 1, parts = { 0, 0, 0, 0 } }
                      here[key] = r
                    end
                    r.lo, r.hi = min(r.lo, sl.minLevel), max(r.hi, sl.maxLevel)
                    r.parts[season] = r.parts[season] + sl.chance
                  end
                end
              end
            end
            local name = next(here) and place(tostring(id))
            for _, r in pairs(here) do
              local list = out[r.sp] or {}
              out[r.sp] = list
              local had
              for _, x in ipairs(list) do if x.place == name and x.method == r.method then had = x end end
              if not had then
                had = { place = name, method = r.method, lo = r.lo, hi = r.hi, chance = 0, parts = { 0, 0, 0, 0 } }
                list[#list + 1] = had
              end
              had.lo, had.hi = min(had.lo, r.lo), max(had.hi, r.hi)
              for i = 1, 4 do
                had.parts[i] = max(had.parts[i], r.parts[i])
                had.chance = max(had.chance, had.parts[i])
              end
            end
          end
        end
        for _, list in pairs(out) do
          for _, r in ipairs(list) do
            local when = {}
            for i = 1, 4 do if r.parts[i] > 0 then when[#when + 1] = word("dex.where." .. SEASONS[i]) end end
            r.whenText, r.parts = #when < 4 and table.concat(when, ", ") or nil, nil
          end
          finish(list)
        end
        return out
      end

      local P = engine("src.core.game5.Party")
      O.forms = { counts = P and P.forms or {} }
      -- (the save keeps the ones seen as bits, a shiny one's apart)
      function O.forms.seen(s, sp, n)
        local out, any, id = {}, false, tostring(sp)
        for _, list in ipairs({ s and s.seenForms or {}, s and s.seenShinyForms or {} }) do
          local bits = tonumber(list[id]) or 0
          for f = 0, max(n, 1) - 1 do
            if floor(bits / 2 ^ f) % 2 == 1 then out[f], any = true, true end
          end
        end
        return out, any
      end
      function O.forms.name(sp, f, e)
        if sp == 201 then return f < 26 and string.char(65 + f) or f == 26 and "!" or "?" end
        if sp == 585 or sp == 586 then return word("dex.where." .. SEASONS[f + 1]) end
        local Info, g = engine("src.core.game5.menu.DexInfo"), H.game()
        local at = Info and call(Info.metric, g, sp, f)
        local name = at and Gd.text(244, at)
        if name and name:find("%S") then return name end
        -- (the cart leaves some without a name)
        return f == 0 and e.name or e.name .. " " .. (f + 1)
      end
      return O
    end

    local with = { own = own }
    for k, v in pairs(deps or {}) do with[k] = v end
    deps = with
    local Dx = under(H, Gd, with)
    -- (given with the first Pokemon's errand: from then on it's in the field menu)
    function Dx.available(s) return s ~= nil and (tonumber(s.stage) or 0) >= 4 end
    return Dx
  end
end
