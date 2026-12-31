-- The Pokedex's model on HeartGold / SoulSilver, src/dex.lua's interface (its header) so the window is the same: the
-- Johto list in the game's order and the National one once the player has it, and each page from the cart -- category,
-- height and weight, types, base stats, abilities, its edition's words, evolutions, moves (level, TM / HM, egg, the
-- tutors') and where it's found (grass by the time of day, water, the rods, Rock Smash, Headbutt). Read only.
--
-- A species is its National number; one of its forms the engine's own way of writing one, species +
-- Gd.FORM x form. One a mod added past 493 has a number of its own and shows its National one; a regional form that a mod
-- added shares its species' page, and is one of its forms here.
--
--   Dx = dex(host, Gd, deps)   deps: own(Dx, common) (Black / White's, src/gen5/dex.lua: `own` below names what it gives) ; T ; place(mapId) -> its name ; spawnArea (WoobleSpawns' places, when it's here)

local floor, max, min = math.floor, math.max, math.min

local GROWTH = { [0] = "medium_fast", "erratic", "fluctuating", "medium_slow", "fast", "slow" }
local LAND = { 20, 20, 10, 10, 10, 10, 5, 5, 4, 4, 1, 1 }
local SURF, ROCK, FISH, TREE = { 60, 30, 5, 4, 1 }, { 80, 20 }, { 40, 30, 15, 10, 5 }, { 50, 15, 15, 10, 5, 5 }
-- (a wild table's places: each kind's rate byte and its slots, a pair of levels and a species each)
local WATER = { { "surf", 1, 100, SURF }, { "rock", 2, 0x78, ROCK }, { "old", 3, 0x80, FISH }, { "good", 4, 0x94, FISH, 4 },
                { "super", 5, 0xA8, FISH, 2 } }
local METHOD_ORDER = { grass = 1, dark = 1.2, shaking = 1.4, headbutt = 2, surf = 3, ripple = 3.5, rock = 4, old = 5, good = 6, super = 7, rippleRod = 8 }
-- (the forms' names in the Pokedex's own words, bank 802: the first of each)
local FORM_WORD = { [386] = 145, [412] = 118, [413] = 118, [422] = 116, [423] = 116, [492] = 149, [487] = 151, [479] = 153,
                    [351] = 160, [421] = 164 }

return function(H, Gd, deps)
  deps = deps or {}
  local T, call, engine = deps.T, Gd.call, H.engine
  local Dx = { spawnArea = deps.spawnArea, titled = Gd.title }
  local function word(key, ...)
    if not T then return key end
    if select("#", ...) > 0 then return T.f(key, ...) end
    return T(key)
  end
  -- (the engine's own reader is another generation's module, which a mod here isn't given; at from 0)
  local function readerOf(d)
    local r = { size = #d }
    function r.u8(at) return d:byte(at + 1) or 0 end
    function r.u16(at) return r.u8(at) + r.u8(at + 1) * 256 end
    function r.u32(at) return r.u16(at) + r.u16(at + 2) * 65536 end
    return r
  end
  local function reader(path, member)
    local cart = Gd.cart()
    local d = cart and call(cart.member, cart, path, member)
    return type(d) == "string" and readerOf(d) or nil
  end
  local split = Gd.split
  Dx.split = split

  local own
  local pages, prevOf, whereOf, numbers = {}, nil, nil, nil
  function Dx.reset() pages, prevOf, whereOf, numbers = {}, nil, nil, nil end
  -- (another cart or language: everything read again)
  local madeFor, madeIn
  local function fresh()
    local cart, code = Gd.cart(), Gd.wordsCode and Gd.wordsCode() or nil
    if cart ~= madeFor or code ~= madeIn then
      Dx.reset()
      madeFor, madeIn = cart, code
    end
  end

  function Dx.available(s) return s ~= nil and s.dex ~= nil and s.dex ~= false end

  -- ------- the lists
  local function nameOf(sp)
    local name = Gd.speciesName(sp)
    local sex = sp == 29 and "f" or sp == 32 and "m" or nil
    if sex then name = name:gsub("%s*\226\153[\128\130]", "") end
    return name, sex
  end
  -- (Johto's number of each species; 0: not in it)
  local REGION = "johto"
  local function johtoOf()
    if numbers then return numbers end
    if own then
      numbers = own.numbers() or nil
      return numbers or {}
    end
    local r = reader("a/1/3/8", 0)
    if not r then return {} end
    numbers = {}
    for sp = 1, min(Gd.SPECIES, r.size / 2 - 1) do
      local n = r.u16(sp * 2)
      numbers[sp] = n > 0 and n or nil
    end
    return numbers
  end
  local function entry(s, sp, num)
    local name, sex = nameOf(sp)
    local id = tostring(Gd.page(sp))
    local caught = s and s.caught and s.caught[id] and true or false
    local t = Gd.typesOf(sp)
    return { sp = sp, nat = Gd.dex(sp), num = num, numText = ("%03d"):format(num), name = name, sex = sex, caught = caught,
             seen = caught or s ~= nil and s.seen ~= nil and s.seen[id] and true or false, t1 = t[1] and t[1].id or nil }
  end
  function Dx.open(s)
    fresh()
    local book = { modes = { REGION }, lists = { [REGION] = {} }, counts = {} }
    local by, johto = johtoOf(), book.lists[REGION]
    for sp = 1, Gd.SPECIES do if by[sp] then johto[#johto + 1] = entry(s, sp, by[sp]) end end
    table.sort(johto, function(a, b) return a.num < b.num end)
    if s and s.nationalDex then
      book.modes[2], book.lists.national = "national", {}
      for sp = 1, Gd.SPECIES do book.lists.national[sp] = entry(s, sp, sp) end
      for _, sp in ipairs(Gd.addedList()) do
        if Gd.page(sp) == sp then book.lists.national[#book.lists.national + 1] = entry(s, sp, Gd.dex(sp)) end
      end
    end
    for mode, list in pairs(book.lists) do
      local seen, caught = 0, 0
      for _, e in ipairs(list) do
        if e.seen then seen = seen + 1 end
        if e.caught then caught = caught + 1 end
      end
      book.counts[mode] = { seen = seen, caught = caught }
    end
    return book
  end
  function Dx.entryOf(s, sp)
    local base, form = split(tonumber(sp) or 0)
    if not Gd.def(base) then return nil end
    local by, page = johtoOf(), Gd.page(base)
    local e = entry(s, page, s and s.nationalDex and Gd.dex(page) or by[page] or Gd.dex(page))
    if form == 0 and page == base then return e end
    for _, f in ipairs(Dx.forms(e, s)) do if f.sp == sp then return Dx.formEntry(e, f) end end
    return e
  end

  -- ------- a page's pieces
  local function moveRow(id, tag)
    local m = Gd.move(id) or {}
    local power, acc, t = tonumber(m.power) or 0, tonumber(m.accuracy) or 0, tonumber(m.type) or 0
    return { id = id, name = Gd.moveName(id), typeId = t, typeName = Gd.typeName(t), powerText = power > 1 and tostring(power) or "-",
             accText = acc > 0 and tostring(acc) or "-", ppText = tostring(tonumber(m.maxPP) or 0), physical = m.category == 0,
             status = m.category == 2, tag = tag or "" }
  end
  local function bit(byte, n) return floor((byte or 0) / 2 ^ n) % 2 == 1 end
  local function moves(sp)
    local base, form = split(sp)
    local out, cart, I = { level = {}, tm = {}, egg = {}, tutor = {} }, Gd.cart(), Gd.inventory()
    local F, S = engine("src.core.game4.Forms"), engine("src.core.game4.Species")
    local index = F and F.index(base, form) or base
    local L = engine("src.core.game4.MoveList")
    for _, e in ipairs(L and L.learned and call(L.learned, cart, index) or {}) do
      out.level[#out.level + 1] = moveRow(e[2], tostring(e[1]))
    end
    local d = Gd.personal(base, form)
    for n = 0, 99 do
      if d and bit(d:byte(29 + floor(n / 8)), n % 8) then
        local mv = call(I.move, 328 + n)
        if mv then out.tm[#out.tm + 1] = moveRow(mv, n < 92 and ("TM%02d"):format(n + 1) or ("HM%02d"):format(n - 91)) end
      end
    end
    for _, mv in ipairs(call(cart.eggMoves, cart, base) or {}) do out.egg[#out.egg + 1] = moveRow(mv) end
    local list = cart.table and call(cart.table, cart, "field.tutors")
    local tr = type(list) == "string" and readerOf(list) or nil
    for n = 0, tr and tr.size / 4 - 1 or -1 do
      if call(cart.tutorBit, cart, index ~= base and index - 2 or S and S.base(base) or base, n) then
        out.tutor[#out.tutor + 1] = moveRow(tr.u16(n * 4))
      end
    end
    return out
  end

  local function evosOf(sp) return deps.port and deps.port.evolutions(sp) or {} end
  local function parents()
    if prevOf then return prevOf end
    prevOf = {}
    local function from(sp)
      for _, e in ipairs(evosOf(sp)) do if not prevOf[e.into] then prevOf[e.into] = sp end end
    end
    for sp = 1, Gd.SPECIES do from(sp) end
    for _, sp in ipairs(Gd.addedList()) do from(sp) end
    return prevOf
  end
  local MALE, FEMALE = " \226\153\130", " \226\153\128"
  local function howEvolves(e, from)
    local m, p = e.method, e.param
    local function item() return Gd.itemName(Gd.key(p)) end
    if m == 1 then return word("dex.evo.friendship") end
    if m == 2 then return word("dex.evo.friendDay") end
    if m == 3 then return word("dex.evo.friendNight") end
    if m == 4 or m == 13 then return word("dex.evo.level", p) end
    if m == 5 then return word("dex.evo.trade") end
    if m == 6 then return word("dex.evo.tradeItem", item()) end
    if m == 7 then return word("dex.evo.item", item()) end
    if m == 8 then return word("dex.evo.atkGt", p) end
    if m == 9 then return word("dex.evo.atkEq", p) end
    if m == 10 then return word("dex.evo.atkLt", p) end
    if m == 11 or m == 12 then return word("dex.evo.random", p) end
    if m == 14 then return word("dex.evo.shedinja", p) end
    if m == 15 then return word("dex.evo.beauty") end
    if m == 16 then return word("dex.evo.item", item()) .. MALE end
    if m == 17 then return word("dex.evo.item", item()) .. FEMALE end
    if m == 18 then return word("dex.evo.heldDay", item()) end
    if m == 19 then return word("dex.evo.heldNight", item()) end
    if m == 20 then return word("dex.evo.knows", Gd.moveName(p)) end
    if m == 21 then return word("dex.evo.with", Gd.speciesName(p)) end
    if m == 22 then return word("dex.evo.level", p) .. MALE end
    if m == 23 then return word("dex.evo.level", p) .. FEMALE end
    if m == 24 then return word("dex.evo.magnet") end
    if m == 25 then return word("dex.evo.moss") end
    if m == 26 then return word("dex.evo.ice") end
    if m == 27 then return word("dex.evo.tradeFor", own and own.partner and Gd.speciesName(own.partner(from)) or "?") end
    return word("dex.evo.other")
  end
  local function evolutions(sp)
    local prev, base, guard = parents(), sp, 0
    while prev[base] and guard < 8 do base, guard = prev[base], guard + 1 end
    local out = {}
    local function walk(from, depth)
      if depth > 6 then return end
      for _, e in ipairs(evosOf(from)) do
        out[#out + 1] = { from = from, to = e.into, toName = (nameOf(e.into)), how = howEvolves(e, from), depth = depth }
        walk(e.into, depth + 1)
      end
    end
    walk(base, 1)
    return out, base, (nameOf(base))
  end

  -- ------- where they live
  local function finish(list)
    table.sort(list, function(a, b)
      if a.place ~= b.place then return a.place < b.place end
      return (METHOD_ORDER[a.method] or 9) < (METHOD_ORDER[b.method] or 9)
    end)
    for _, r in ipairs(list) do
      r.methodText = word("dex.where." .. r.method)
      if r.when or r.whenText then r.methodText = r.methodText .. " · " .. (r.whenText or word("dex.where." .. r.when)) end
      r.levels = r.lo == r.hi and word("dex.lv", r.lo) or word("dex.lvRange", r.lo, r.hi)
      if r.rare then r.chanceText = word("dex.where.rare")
      elseif r.chance > 0 and r.chance < 1 then r.chanceText = "<1%"
      else r.chanceText = ("%d%%"):format(min(100, floor(r.chance + 0.5))) end
    end
    return list
  end
  -- (one pass over the wild tables. A map's share of a species is worked out by itself, then maps of one name -- a
  -- cave's floors -- are one row at the best of them)
  local function where()
    if whereOf then return whereOf end
    local Maps, W, Hb = engine("src.core.game4.Maps"), engine("src.core.game4.battle.Wild"), engine("src.core.game4.field.Headbutt")
    local cart = Gd.cart()
    if not (Maps and W and cart) then return {} end
    whereOf = {}
    local place = deps.place or tostring
    local here
    local function slot(method, sp, lo, hi, chance, part)
      if not Gd.def(sp) then return end
      local key = sp .. method
      local r = here[key]
      if not r then
        r = { sp = sp, method = method, lo = lo, hi = hi, parts = { 0, 0, 0 } }
        here[key] = r
      end
      r.lo, r.hi = min(r.lo, lo, hi), max(r.hi, lo, hi)
      if part then r.parts[part] = r.parts[part] + chance
      else for i = 1, 3 do r.parts[i] = r.parts[i] + chance end end
    end
    for map = 0, 600 do
      local row = Maps.all[map]
      if row then
        here = {}
        local t = row.land and call(W.table, cart, row.land)
        if t then
          if t.u8(0) > 0 then
            for i = 0, 11 do
              for part = 0, 2 do slot("grass", t.u16(20 + part * 24 + i * 2), t.u8(8 + i), t.u8(8 + i), LAND[i + 1], part + 1) end
            end
          end
          for _, w in ipairs(WATER) do
            if t.u8(w[2]) > 0 then
              for i = 0, #w[4] - 1 do
                local at = w[3] + i * 4
                local night = w[5] and i == w[5] - 1 and Gd.def(t.u16(0xC0))
                local lo, hi = t.u8(at), t.u8(at + 1)
                if night then
                  slot(w[1], t.u16(at + 2), lo, hi, w[4][i + 1], 1)
                  slot(w[1], t.u16(at + 2), lo, hi, w[4][i + 1], 2)
                  slot(w[1], night, lo, hi, w[4][i + 1], 3)
                else slot(w[1], t.u16(at + 2), lo, hi, w[4][i + 1]) end
              end
            end
          end
        end
        local trees = Hb and call(Hb.table, cart, map)
        if trees then
          for _, kind in ipairs({ trees.regular > 0 and trees.common or false, trees.regular > 0 and trees.rare or false,
                                  trees.secret > 0 and trees.secretSlots or false }) do
            local sum = {}
            for i, sl in ipairs(kind or {}) do
              if Gd.def(sl.species) then
                local e = sum[sl.species] or { lo = sl.minLevel, hi = sl.maxLevel, n = 0 }
                sum[sl.species] = e
                e.lo, e.hi, e.n = min(e.lo, sl.minLevel), max(e.hi, sl.maxLevel), e.n + TREE[i]
              end
            end
            -- (which kind a tree is depends on the player's ID: the best of them)
            for sp, e in pairs(sum) do
              local key = sp .. "headbutt"
              local r = here[key] or { sp = sp, method = "headbutt", lo = e.lo, hi = e.hi, parts = { 0, 0, 0 } }
              here[key] = r
              r.lo, r.hi = min(r.lo, e.lo), max(r.hi, e.hi)
              for i = 1, 3 do r.parts[i] = max(r.parts[i], e.n) end
            end
          end
        end
        if next(here) then
          local name = place(tostring(map))
          for _, r in pairs(here) do
            local list = whereOf[r.sp]
            if not list then
              list = {}
              whereOf[r.sp] = list
            end
            local had
            for _, x in ipairs(list) do if x.place == name and x.method == r.method then had = x end end
            if not had then
              had = { place = name, method = r.method, lo = r.lo, hi = r.hi, chance = 0, parts = { 0, 0, 0 } }
              list[#list + 1] = had
            end
            had.lo, had.hi = min(had.lo, r.lo), max(had.hi, r.hi)
            for i = 1, 3 do
              had.parts[i] = max(had.parts[i], r.parts[i])
              had.chance = max(had.chance, had.parts[i])
            end
          end
        end
      end
    end
    for _, list in pairs(whereOf) do
      for _, r in ipairs(list) do
        local a, b, c = r.parts[1] > 0, r.parts[2] > 0, r.parts[3] > 0
        if c and not (a or b) then r.when = "night"
        elseif a and not (b or c) then r.when = "morning"
        elseif not c then r.when = "day" end
        r.parts = nil
      end
      finish(list)
    end
    return whereOf
  end
  local function whereNow(sp)
    if own and not whereOf then whereOf = own.where(finish) end
    local cart = where()[split(sp)] or {}
    local Sa = Dx.spawnArea
    local rows = Sa and Sa.rows(sp)
    if not rows then return cart end
    local list = {}
    for _, r in ipairs(cart) do if not Sa.replaces(r.method) then list[#list + 1] = r end end
    for _, r in ipairs(rows) do
      list[#list + 1] = { place = (deps.place or tostring)(r.mapId), method = r.method, lo = r.lo, hi = r.hi, chance = r.chance,
                          rare = r.rare, when = r.when }
    end
    return finish(list)
  end
  function Dx.where(e) fresh() return e and e.sp and whereNow(e.sp) or {} end

  -- ------- the forms: the ones seen (Castform's and Cherrim's all, as the game's own page has them)
  function Dx.forms(e, s)
    local F, sp = own and own.forms or engine("src.core.game4.Forms"), e and e.sp and split(e.sp)
    if not (F and sp) then return {} end
    -- (a mod's own that share this page: a regional form is a species here)
    local shared
    for _, own in ipairs(Gd.addedList()) do
      if own ~= sp and Gd.page(own) == sp then
        shared = shared or {}
        shared[#shared + 1] = own
      end
    end
    local n = sp ~= 493 and F.counts[sp] or 0
    if n < 2 and not shared then return {} end
    local id = tostring(sp)
    local seen, any = {}, false
    if own then seen, any = own.forms.seen(s, sp, n) end
    for _, f in ipairs(not own and s and s.seenForms and s.seenForms[id] or {}) do
      -- (Pichu's list counts its two sexes first, then the one with the spiky ear)
      if sp == 172 then f = f == 2 and 1 or 0 end
      seen[f], any = true, true
    end
    if not any or sp == 351 or sp == 421 then seen[0] = true end
    local out = {}
    for f = 0, max(n, 1) - 1 do
      local name
      if n < 2 then name = e.name
      elseif own then name = own.forms.name(sp, f, e)
      elseif sp == 201 then name = f < 26 and string.char(65 + f) or f == 26 and "!" or "?"
      elseif sp == 172 then name = f == 0 and e.name or Gd.text(802, 166)
      else name = FORM_WORD[sp] and Gd.text(802, FORM_WORD[sp] + f) end
      local known = seen[f] == true or e.caught and (sp == 351 or sp == 421) or n < 2 and e.seen
      out[#out + 1] = { sp = sp + Gd.FORM * f, name = Gd.title(name or "?"), base = f == 0 or nil, seen = known,
                        caught = known and e.caught }
    end
    -- (a page's seen and caught marks are the page's: a mod's form goes by them; named as WoobleDex names it, else by its
    -- id, less the species')
    local own = shared and (Gd.speciesId(sp) or "") .. "_" or ""
    for _, k in ipairs(shared or {}) do
      local word = Gd.speciesId(k) or ""
      if word:sub(1, #own) == own then word = word:sub(#own + 1) end
      word = deps.formLabel and deps.formLabel(k) or word:gsub("_", " ")
      word = word == "PHD" and "Ph. D." or word:lower():gsub("%f[%w]%l", string.upper)
      out[#out + 1] = { sp = k, name = word ~= "" and word or Gd.speciesName(k), seen = e.seen, caught = e.caught }
    end
    return out
  end
  function Dx.formEntry(base, f)
    if not (base and f) then return nil end
    if f.base then return base end
    local sp, form = split(f.sp)
    local t = Gd.typesOf(sp, form)
    return { sp = f.sp, nat = base.nat, num = base.num, name = base.name, form = f.name,
             numText = f.seen and (base.numText .. "  ·  " .. tostring(f.name)) or base.numText,
             seen = f.seen, caught = f.caught, t1 = t[1] and t[1].id or base.t1, baseEntry = base }
  end

  -- ------- the page
  local EV = { "dex.stat.hp", "dex.stat.atk", "dex.stat.def", "dex.stat.spe", "dex.stat.spa", "dex.stat.spd" }
  -- (a species' record: Gen 4's places in it, from 1)
  local FIELD = { catch = 9, exp = function(d) return d:byte(10) end, ratio = 17, hatch = 18, steps = 255, friend = 19, growth = 20,
                  groups = 21, abilities = { 23, 24 } }
  local function info(d)
    local out = {}
    local function add(label, value) out[#out + 1] = { label = word(label), value = value } end
    local function names(list) return #list > 0 and table.concat(list, ", ") or word("dex.none") end
    local groups = { word("dex.egg." .. d:byte(FIELD.groups)) }
    if d:byte(FIELD.groups + 1) ~= d:byte(FIELD.groups) then groups[2] = word("dex.egg." .. d:byte(FIELD.groups + 1)) end
    add("dex.info.eggGroups", names(groups))
    add("dex.info.hatch", tostring(d:byte(FIELD.hatch) * FIELD.steps))
    add("dex.info.catch", tostring(d:byte(FIELD.catch)))
    add("dex.info.exp", tostring(FIELD.exp(d)))
    add("dex.info.growth", word("dex.growth." .. (GROWTH[d:byte(FIELD.growth)] or "medium_fast")))
    local evs, bits = {}, d:byte(11) + d:byte(12) * 256
    for i = 1, 6 do
      local n = floor(bits / 4 ^ (i - 1)) % 4
      if n > 0 then evs[#evs + 1] = "+" .. n .. " " .. word(EV[i]) end
    end
    add("dex.info.ev", names(evs))
    local items = {}
    for _, at in ipairs({ 13, 15 }) do
      local n = d:byte(at) + d:byte(at + 1) * 256
      local name = n > 0 and Gd.itemName(Gd.key(n))
      if name and items[#items] ~= name then items[#items + 1] = name end
    end
    add("dex.info.items", names(items))
    add("dex.info.friend", tostring(d:byte(FIELD.friend)))
    return out
  end
  local function measure(which, sp)
    local r = reader("a/2/1/4", which)
    return r and r.size > sp * 4 and r.u32(sp * 4) or 0
  end
  -- (decimetres, hectograms. A mod's species past the cart's own has no row in its size table: WoobleDex puts its size in
  -- the words a battle takes the weight from, in feet and pounds as the cart writes them)
  local function sizeOf(base, d)
    if own then return own.measures(d) end
    local dm, hg = measure(0, base), measure(1, base)
    if dm == 0 then
      local ft, inch = (Gd.text(814, base) or ""):match("(%d+)%D+(%d+)")
      if ft then dm = floor((ft * 12 + inch) / 3.937008 + 0.5) end
    end
    if hg == 0 then
      local lbs = (Gd.text(812, base) or ""):match("%d+%.%d+")
      if lbs then hg = floor(lbs / 0.22046226 + 0.5) end
    end
    return dm, hg
  end

  function Dx.page(e)
    fresh()
    local sp = e and tonumber(e.sp)
    if not sp then return nil end
    local pg = pages[sp]
    if pg then
      pg.where = whereNow(sp)
      return pg
    end
    local base, form = split(sp)
    local d = Gd.personal(base, form)
    if not d then return nil end
    pg = {}
    -- (its edition's own words: SoulSilver's list is the next one)
    local KIND, WORDS = own and own.CATEGORY or 816, own and own.WORDS or H.gameId and H.gameId() == "soulsilver" and 804 or 803
    pg.category = Gd.text(KIND, base) or ""
    pg.description = Gd.clean(Gd.text(WORDS, base))
    local dm, hg = sizeOf(base, d)
    -- (a mod's form is a species of its own there: what it wasn't given is its species')
    local like = e.baseEntry and tonumber(e.baseEntry.sp)
    if like and like ~= sp then
      local b0, f0 = split(like)
      if pg.category == "" then pg.category = Gd.text(KIND, b0) or "" end
      if pg.description == "" then pg.description = Gd.clean(Gd.text(WORDS, b0)) end
      local d0 = (dm == 0 or hg == 0) and Gd.personal(b0, f0)
      if d0 then
        local dm0, hg0 = sizeOf(b0, d0)
        dm, hg = dm > 0 and dm or dm0, hg > 0 and hg or hg0
      end
    end
    local inches = floor(dm * 10 / 2.54 + 0.5)
    pg.heightMeters = dm / 10
    pg.heightM, pg.heightI = ("%.1f m"):format(dm / 10), ("%d'%02d\""):format(floor(inches / 12), inches % 12)
    pg.weightM, pg.weightI = ("%.1f kg"):format(hg / 10), ("%.1f lbs"):format(hg * 0.220462)
    pg.heightText = pg.heightM .. "  ·  " .. pg.heightI
    pg.weightText = pg.weightM .. "  ·  " .. pg.weightI
    pg.types = {}
    for i, t in ipairs(Gd.typesOf(base, form)) do pg.types[i] = { id = t.id, name = t.name } end
    pg.stats = { d:byte(1), d:byte(2), d:byte(3), d:byte(5), d:byte(6), d:byte(4) }
    pg.total, pg.statText = 0, {}
    for i = 1, 6 do
      pg.total = pg.total + pg.stats[i]
      pg.statText[i] = tostring(pg.stats[i])
    end
    pg.totalText = tostring(pg.total)
    local r = d:byte(FIELD.ratio)
    if r < 255 then
      pg.female = r >= 254 and 1 or r == 0 and 0 or (r + 1) / 256
      pg.maleText = ("%g%%"):format(floor((1 - pg.female) * 1000 + 0.5) / 10)
      pg.femaleText = ("%g%%"):format(floor(pg.female * 1000 + 0.5) / 10)
    end
    pg.abilities = {}
    for i, at in ipairs(FIELD.abilities) do
      local a = d:byte(at)
      local again = i > 1 and a == d:byte(FIELD.abilities[1]) or i > 2 and a == d:byte(FIELD.abilities[2])
      if a > 0 and not again then
        pg.abilities[#pg.abilities + 1] = { name = (Gd.text(Gd.BANK.ability, a) or "?") .. (i == 3 and "  ·  " .. word("sum.hidden") or ""), desc = Gd.clean(Gd.text(Gd.BANK.abilityDesc, a)), }
      end
    end
    pg.evolutions, pg.base, pg.baseName = evolutions(base)
    pg.info = info(d)
    pg.moves = moves(sp)
    pg.where = whereNow(sp)
    pg.forms = {}
    pages[sp] = pg
    return pg
  end
  if deps.own then
    own = deps.own(Dx, { moveRow = moveRow, word = word, split = split })
    REGION, FIELD, moves = own.REGION, own.FIELD, own.moves
  end
  return Dx
end
