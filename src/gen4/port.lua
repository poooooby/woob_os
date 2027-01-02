-- HeartGold and SoulSilver's answers for the play-tied models (R-Bay, Slots, the GTS, Errands, Challenges, the journal,
-- the Bank): src/gb/port.lua's interface (its header), over this game's save. An item the models name by its Gen 3
-- number is translated here (ITEM); this game's own go about as "I<number>" (src/gen4/data.lua). A species is its
-- National Dex number.
--   more: Pt.seen(s) -> { [species] = true } ; Pt.ivsOf(mon) -> { hp, atk, def, spa, spd, spe }

return function(H, Gd, deps)
  deps = deps or {}
  local engine, call = H.engine, Gd.call
  local floor, max, min = math.floor, math.max, math.min
  local Pt = { gen = Gd.gen, MAX_DEX = Gd.SPECIES, shinyOk = true }
  local ID = Gd.ID

  -- ------- items: Gen 3's numbers as this game's
  local ITEM = { [1] = 1, [2] = 2, [3] = 3, [4] = 4, [6] = 6, [7] = 7, [8] = 8, [9] = 9, [10] = 10, [11] = 11, [12] = 12,
    [13] = 17, [14] = 18, [15] = 19, [16] = 20, [17] = 21, [18] = 22, [19] = 23, [20] = 24, [21] = 25, [22] = 26, [23] = 27,
    [24] = 28, [25] = 29, [26] = 30, [27] = 31, [28] = 32, [29] = 33, [34] = 38, [35] = 39, [36] = 40, [37] = 41, [45] = 44,
    [63] = 45, [64] = 46, [65] = 47, [66] = 48, [67] = 49, [68] = 50, [69] = 51, [70] = 52, [71] = 53, [73] = 55, [74] = 56,
    [75] = 57, [76] = 58, [77] = 59, [78] = 60, [79] = 61, [80] = 63, [83] = 76, [84] = 77, [85] = 78, [86] = 79,
    [93] = 80, [94] = 81, [95] = 82, [96] = 83, [97] = 84, [98] = 85, [103] = 86, [104] = 87, [106] = 88, [107] = 89,
    [108] = 90, [109] = 91, [110] = 92, [111] = 93 }
  -- (the Berries follow one another on both: Cheri 133 / 149 to Belue 168 / 183 but for one, then the pinch ones)
  for i = 133, 167 do ITEM[i] = i + 16 end
  for i = 168, 174 do ITEM[i] = i + 33 end
  function Pt.item(id)
    if type(id) == "number" then return ITEM[id] and Gd.key(ITEM[id]) or nil end
    if type(id) == "string" then
      local n = ID[id] or ID[id:gsub("^ITEM_", "")]
      if n then return Gd.key(n) end
    end
    return id
  end
  Pt.ITEM = ITEM
  -- (what a record's `item` holds for one of ours: this game's number)
  function Pt.heldId(id) return Gd.num(Pt.item(id)) end
  function Pt.itemName(id) return Gd.itemName(Pt.item(id)) end
  function Pt.itemDesc(id) return Gd.itemDesc(Pt.item(id)) end

  -- ------- money
  function Pt.money(s) return Gd.money(s) end
  function Pt.setMoney(s, n) Gd.setMoney(s, n) end
  function Pt.pay(s, n)
    n = floor(tonumber(n) or 0)
    if n <= 0 then return 0 end
    local took = Gd.addMoney(s, n)
    local Bk = deps.bank and deps.bank()
    if n > took and Bk and Bk.overflow then
      local ok, banked = pcall(Bk.overflow, s, n - took)
      if ok and tonumber(banked) then took = took + banked end
    end
    return took
  end

  -- ------- the Bag
  function Pt.canGive(s, id, n)
    local I, num = Gd.inventory(), Gd.num(Pt.item(id))
    if not (s and I and num and Gd.item(Pt.item(id))) then return false end
    return (tonumber(call(I.space, s, num)) or 0) >= (tonumber(n) or 1)
  end
  function Pt.giveItem(s, id, n)
    if not Pt.canGive(s, id, n) then return false end
    return call(Gd.inventory().add, s, Gd.num(Pt.item(id)), n or 1) == true
  end

  -- ------- species
  function Pt.species(dex) return Gd.def(dex) end
  function Pt.dex(sp) return Gd.dex(sp) end
  function Pt.name(sp) return Gd.speciesName(sp) end
  function Pt.types(sp)
    local out = {}
    for i, t in ipairs(Gd.typesOf(sp)) do out[i] = t.id end
    return out
  end
  -- (the cart's rows: method, parameter, species; method 4 is by level)
  local evos = {}
  local EVO = Gd.EVOLUTIONS or { file = "a/0/3/4" }
  function Pt.evolutions(sp)
    local got = evos[sp]
    if got then return got end
    got = {}
    local cart = Gd.cart()
    local d = Gd.def(sp) and cart and call(cart.member, cart, EVO.file, tonumber(sp))
    if not d then return got end
    for pos = 1, min(#d, 42) - 5, 6 do
      local method, param = d:byte(pos) + d:byte(pos + 1) * 256, d:byte(pos + 2) + d:byte(pos + 3) * 256
      local into = d:byte(pos + 4) + d:byte(pos + 5) * 256
      if EVO.method then method = EVO.method(method) end
      if method ~= 0 and Gd.def(into) then
        got[#got + 1] = { into = into, method = method, param = param,
                          -- (as it gains a level: by friendship, Beauty, the time of day, a move, a place)
                          raised = method <= 3 or method == 15 or method >= 18 and method <= 21 or method >= 24 and method <= 26 or nil,
                          -- (by level: plainly, or by what else it also asks of one -- Attack and Defense, the personality)
                          level = (method == 4 or method >= 8 and method <= 14 or method == 22 or method == 23) and param > 0 and param <= 100 and param or nil }
      end
    end
    evos[sp] = got
    return got
  end

  function Pt.isEgg(mon) return Gd.isEgg(mon) end
  function Pt.usable(mon) return type(mon) == "table" and not Gd.isEgg(mon) and Gd.hp(mon) > 0 end
  function Pt.shiny(mon) return Gd.shiny(mon) end
  function Pt.monName(mon) return Gd.monName(mon) end
  function Pt.hasMail(mon)
    local M = engine("src.core.game4.Mail")
    return type(mon) == "table" and call(M and M.is, mon.item) == true
  end
  function Pt.seen(s)
    local out = {}
    for k, v in pairs(s and s.seen or {}) do if v and Gd.def(k) then out[tonumber(k)] = true end end
    return out
  end
  -- (kept HP, Attack, Defense, Speed, Special Attack, Special Defense)
  local ORDER = { "hp", "atk", "def", "spe", "spa", "spd" }
  Pt.ORDER = ORDER
  function Pt.ivsOf(mon)
    local out = {}
    for i, k in ipairs(ORDER) do out[k] = type(mon) == "table" and type(mon.ivs) == "table" and tonumber(mon.ivs[i]) or 0 end
    return out
  end

  -- ------- a Pokemon made, and given
  local function R(a, b)
    local r = love and love.math and love.math.random
    if r then return r(a, b) end
    return math.random(a, b)
  end
  -- (a record as the save keeps one: the game's own personality and IVs, its level's EXP and moves)
  function Pt.make(sp, level, opts)
    opts = opts or {}
    sp = Gd.def(sp)
    local cart = Gd.cart()
    local Ident, Ro, Sh = engine("src.core.game4.Identity"), engine("src.core.game4.battle.Roster"),
                          engine("src.core.game4.battle.Shiny")
    if not (sp and cart and Ident and Ro) then return nil end
    level = max(1, min(100, floor(tonumber(level) or 5)))
    local s = H.session() or {}
    local tid, sid = tonumber(s.trainerId) or 0, tonumber(s.secretId) or 0
    if opts.ot then tid, sid = (tonumber(opts.otId) or R(0, 65535)) % 65536, tonumber(opts.otSecret) or R(0, 65535) end
    -- (where it's from: src/ds/origin.lua ; none for a kind a cartridge save has no place for)
    local Or = not opts.asListed and deps.origin or nil
    local shiny, seed, pid = opts.shiny, opts.seed, nil
    if Or then pid, seed, shiny = Or.start(sp, level, seed, tid, sid, shiny, nil, opts.ivs) end
    if not pid and shiny then
      pid = call(Sh and Sh.personality, sid * 65536 + tid, R)
    elseif not pid then
      -- (not shiny by chance: what's on show isn't)
      for _ = 1, 8 do
        pid = call(Ident.word, R)
        if not (pid and call(Sh and Sh.check, sid * 65536 + tid, pid)) then break end
      end
    end
    local id = pid and call(Ident.new, cart, sp, R, pid)
    if not id then return nil end
    local rec = { species = sp, level = level, pid = id.pid, gender = id.gender, ivs = id.ivs, ball = opts.ball or 4 }
    if type(opts.ivs) == "table" then
      for i, k in ipairs(ORDER) do rec.ivs[i] = max(0, min(31, floor(tonumber(opts.ivs[k]) or rec.ivs[i]))) end
    end
    if opts.ot then rec.ot, rec.otId, rec.otSecret, rec.otGender = opts.ot, tid, sid, opts.otGender or 0 end
    if opts.ot then
      rec.metLocation, rec.metLevel, rec.metDate = 2001, level, os.date("%Y-%m-%d")
    end
    if Or and id.pid == pid then Or.stamp(rec, seed, s, shiny) end
    local mon = call(Ro.mon, cart, rec)
    if not mon or not pcall(Ro.store, rec, mon) then return nil end
    rec.pp = rec.pp or {}
    return rec
  end
  -- (the player's own has no trainer written on it: a record without one is theirs)
  function Pt.stampOT(s, mon) return s ~= nil and mon ~= nil end

  function Pt.mark(s, sp, mon)
    local S = engine("src.core.game4.dex.Seen")
    if s and Gd.def(sp) then
      s.seen, s.caught = s.seen or {}, s.caught or {}
      if not call(S and S.catch, s, { species = tonumber(sp), gender = mon and mon.gender, form = mon and mon.form,
                                      pid = mon and mon.pid }) then
        s.seen[tostring(sp)], s.caught[tostring(sp)] = true, true
      end
    end
  end
  -- into the party, else the open box (else the next with room) -> "party" | "pc" | nil
  function Pt.give(s, mon)
    if not (s and mon) then return nil end
    local Bx = deps.bx and deps.bx()
    s.party = s.party or {}
    if not mon.metLocation and not Gd.isEgg(mon) then
      local M = engine("src.core.game4.summary.Memo")
      call(M and M.met, s, mon)
    end
    local where
    if #s.party < 6 then
      s.party[#s.party + 1] = mon
      where = "party"
    elseif Bx and Bx.putAway(s, mon) then
      where = "pc"
    end
    if where and not Gd.isEgg(mon) then Pt.mark(s, mon.species, mon) end
    return where
  end

  -- what a Pokemon just traded becomes -> species | nil (nothing done yet)
  function Pt.tradeTarget(mon)
    if type(mon) ~= "table" or Gd.isEgg(mon) or (mon.item == ID.EVERSTONE and mon.species ~= 64) then return nil end
    for _, e in ipairs(Pt.evolutions(mon.species)) do
      if e.method == 5 or e.method == 6 and mon.item == e.param then return e.into end
    end
    return nil
  end
  function Pt.evolve(s, mon, target)
    local E, cart = engine("src.core.game4.Evolution"), Gd.cart()
    if not (s and mon and target and E and cart) then return false end
    local ok, got = pcall(E.traded, cart, s, mon)
    return ok and got == target
  end

  -- EXP out of battle -> levels gained (its stats made again, a level's moves learnt while there's room)
  function Pt.addExp(s, mon, n)
    local Ro, Ru, cart = engine("src.core.game4.battle.Roster"), engine("src.core.game4.battle.Rules"), Gd.cart()
    n = floor(tonumber(n) or 0)
    if not (Ro and Ru and cart and mon and n > 0) or Gd.isEgg(mon) then return 0 end
    local before = Gd.level(mon)
    local full = Gd.full(mon)
    if not full or before >= 100 then return 0 end
    local top = call(full.growth.u32, 400)
    mon.experience = min((tonumber(full.experience) or 0) + n, tonumber(top) or math.huge)
    for _ = before, 99 do
      if not call(Ro.levelUp, cart, s, mon) then break end
      for _, id in ipairs(call(Ro.newMoves, cart, mon) or {}) do
        if #mon.moves < 4 then
          mon.moves[#mon.moves + 1] = id
          call(Ru.move, cart, id, mon.pp)
        end
      end
    end
    return Gd.level(mon) - before
  end

  -- its stats made again from its level, IVs and EVs (the Dojo's training); HP left to the caller
  function Pt.restat(mon)
    local Ro, cart = engine("src.core.game4.battle.Roster"), Gd.cart()
    if not (Ro and cart and mon) or Gd.isEgg(mon) then return end
    local hp = mon.hp
    call(Ro.recount, cart, mon)
    mon.hp = hp
  end

  return Pt
end
