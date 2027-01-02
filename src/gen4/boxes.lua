-- The Boxes app's model on HeartGold / SoulSilver: the party and the PC's 18 boxes of 30, the same interface as
-- src/boxes.lua (its header), so the Boxes window is the same. The save keeps the boxed ones in one list, each with its
-- place (`pcSlot`, 1..540; further with more boxes than the game's, src/ds/more_boxes.lua); here a box is a view of thirty places over it, kept in a table that's filled again when the
-- list changed under us (Bx.reload, once a second and as a window opens).
-- The game's rules (src/core/game4/boxes/Storage.lua): the party keeps one that can battle; mail and a Ball Capsule
-- stay out of the boxes; one going in is healed; a Pokemon alone in knowing Surf, Fly, Waterfall or Rock Climb isn't
-- released; the last eight wallpapers have to be won.
--
--   Bx = boxes(host, Gd, Art, deps)   deps: placeWord(name) ; own(Bx, common) (Black / White: src/gen5/boxes.lua, which
--   gives its own way of keeping them -- the functions of `store` below -- and what its summary says)
--   Bx.battle(s) -> the Battle Box's list, up to six (Black / White alone: nil elsewhere), its places loc "battle" ;
--   Bx.battleLocked(s)   entered in a competition: nothing goes in or out, no item changes hands
--   Bx.putAway(s, mon) -> box, slot | nil   one that's nowhere yet, into the open box (or the next with room)

return function(H, Gd, Art, deps)
  deps = deps or {}
  local engine, call = H.engine, Gd.call
  local floor, max, min = math.floor, math.max, math.min
  -- (how many boxes there are now is the engine's own word: a mod with more raises it while they're there)
  local OWN = deps.boxes or 18
  local Kept
  local function boxesNow(s)
    Kept = Kept or engine(deps.storage or "src.core.game4.boxes.Storage")
    local n = Kept and tonumber(Kept.boxes) or OWN
    return deps.boxesOf and deps.boxesOf(s, n) or n
  end
  local Bx = setmetatable({ SLOTS = 30, COLS = 6, ROWS = 5, PARTY = 6 }, { __index = function(_, k)
    if k == "BOXES" then return boxesNow(H.session()) end
    return nil
  end })
  local function total(s) return boxesNow(s) * Bx.SLOTS end
  local function mods() return engine("src.core.game4.boxes.Storage"), engine("src.core.game4.battle.Roster") end

  -- ------- places
  local PARTY_ADDR, BATTLE_ADDR, BOX_ADDR = {}, {}, {}
  for i = 1, Bx.PARTY do
    PARTY_ADDR[i], BATTLE_ADDR[i] = { loc = "party", slot = i }, { loc = "battle", slot = i }
  end
  local function boxAddrs(b)
    if not b or b < 1 or b % 1 ~= 0 or b > Bx.BOXES then return nil end
    if not BOX_ADDR[b] then
      BOX_ADDR[b] = {}
      for i = 1, Bx.SLOTS do BOX_ADDR[b][i] = { loc = "box", slot = i, boxId = b } end
    end
    return BOX_ADDR[b]
  end
  function Bx.addr(loc, slot, box)
    if loc == "party" then return PARTY_ADDR[slot] end
    if loc == "battle" then return Bx.battle and BATTLE_ADDR[slot] or nil end
    local row = boxAddrs(tonumber(box))
    return row and row[slot]
  end
  function Bx.party(s)
    if not s then return {} end
    s.party = s.party or {}
    return s.party
  end

  -- (who is where: slots[1..540], read from the save's list)
  local slots, slotsFor, slotsOf, slotsN, slotsTo, slotsMost = {}, nil, nil, -1, 0, 0
  function Bx.reload() slotsFor = nil end
  local function read(s)
    local list = s.box
    if type(list) ~= "table" then
      list = {}
      s.box = list
    end
    local TOTAL = total(s)
    if slotsFor == s and slotsOf == list and slotsN == #list and slotsTo == TOTAL then return slots end
    slotsMost = max(slotsMost, TOTAL)
    for i = 1, slotsMost do slots[i] = nil end
    -- (one without a place, or with another's: the first free from the open box on, as the game gives it one)
    local loose
    for i = 1, #list do
      local at = list[i].pcSlot
      if type(at) == "number" and at % 1 == 0 and at >= 1 and at <= TOTAL and not slots[at] then
        slots[at] = list[i]
      else
        loose = loose or {}
        loose[#loose + 1] = list[i]
      end
    end
    if loose then
      local at = (Bx.current(s) - 1) * Bx.SLOTS + 1
      for _, rec in ipairs(loose) do
        local tried = 0
        while slots[at] and tried < TOTAL do at, tried = at % TOTAL + 1, tried + 1 end
        if not slots[at] then rec.pcSlot, slots[at] = at, rec end
      end
    end
    slotsFor, slotsOf, slotsN, slotsTo = s, list, #list, TOTAL
    return slots
  end
  local function sync(s)
    local _, Ro = mods()
    call(Ro and Ro.sync, s)
  end

  -- a Pokemon into a box: rested, as the game puts one away; out of one
  local function intoBox(s, mon)
    local St = mods()
    if St and St.rest and mon.pcSlot == nil then call(St.rest, { cart = Gd.cart() }, mon) end
    Bx.forget(mon)
  end
  local function outOfBox(mon)
    mon.pcSlot = nil
    local F = engine("src.core.game4.Forms")
    call(F and F.fold, Gd.cart(), mon)
    Bx.forget(mon)
  end
  local function lift(s, at)
    local rec = read(s)[at]
    if not rec then return nil end
    for i = 1, #s.box do
      if s.box[i] == rec then table.remove(s.box, i) break end
    end
    slots[at], slotsN = nil, #s.box
    outOfBox(rec)
    return rec
  end
  local function drop(s, at, mon)
    read(s)
    intoBox(s, mon)
    mon.pcSlot = at
    s.box[#s.box + 1] = mon
    slots[at], slotsN = mon, #s.box
  end

  local function toBox(_, mon) return not mon.capsule or nil, "capsule" end
  local function needed(s, addr)
    local St = mods()
    if not (St and St.new and St.needed) then return false end
    local store = call(St.new, Gd.cart(), s)
    if not store then return false end
    local at = addr.loc == "party" and St.party + addr.slot - 1 or addr.slot - 1
    if addr.loc == "box" then store.active = addr.boxId - 1 end
    return call(store.needed, store, at) == true
  end
  -- (may the party do without these, with this one in their place? -> nil or why not)
  local function stays() return nil end
  local own = deps.own and deps.own(Bx) or nil
  if own then
    local st = own.store
    read, lift, drop, sync, toBox, needed, stays = st.read, st.lift, st.drop, st.sync, st.toBox, st.needed, st.stays
    Bx.battle, Bx.battleLocked = st.battle, st.battleLocked
  end
  -- (the two kept packed: the party, and the Battle Box)
  local function pack(s, loc, make) return loc == "battle" and Bx.battle(s, make) or Bx.party(s) end
  local function locked(s) return Bx.battleLocked ~= nil and Bx.battleLocked(s) end
  local function kept(s, mon)
    if not locked(s) then return false end
    for _, m in ipairs(Bx.battle(s)) do if m == mon then return true end end
    return false
  end

  local VIEW, viewOf = {}, nil
  local function viewAt(b)
    if VIEW[b] or type(b) ~= "number" or b < 1 or b % 1 ~= 0 then return b and b <= Bx.BOXES and VIEW[b] or nil end
    if b > Bx.BOXES then return nil end
    local base = (b - 1) * Bx.SLOTS
    VIEW[b] = setmetatable({}, {
      __index = function(_, i)
        return type(i) == "number" and i >= 1 and i <= Bx.SLOTS and viewOf and read(viewOf)[base + i] or nil
      end,
      -- (a trade puts another in the place it took one from)
      __newindex = function(_, i, mon)
        if not (viewOf and type(i) == "number" and i >= 1 and i <= Bx.SLOTS) then return end
        lift(viewOf, base + i)
        if mon then drop(viewOf, base + i, mon) end
      end })
    return VIEW[b]
  end
  function Bx.boxMons(s, b)
    local view = s and viewAt(b)
    if not view then return nil end
    viewOf = s
    return view
  end
  function Bx.get(s, addr)
    if not (s and addr) then return nil end
    if addr.loc ~= "box" then return pack(s, addr.loc)[addr.slot] end
    return read(s)[(addr.boxId - 1) * Bx.SLOTS + addr.slot]
  end
  function Bx.current(s)
    local b = s and tonumber(s.activeBox) or 1
    return max(1, min(Bx.BOXES, floor(b)))
  end
  function Bx.setCurrent(s, b) if s then s.activeBox = (b - 1) % Bx.BOXES + 1 end end
  function Bx.count(s, b)
    if not s or type(b) ~= "number" or b < 1 or b > Bx.BOXES then return 0 end
    local n, all, base = 0, read(s), (b - 1) * Bx.SLOTS
    for i = 1, Bx.SLOTS do if all[base + i] then n = n + 1 end end
    return n
  end
  -- (a caught one goes on to the next box with room by itself here)
  function Bx.roomAhead() return nil end
  function Bx.sendBox() end
  local function firstFree(s)
    local all, at, TOTAL = read(s), (Bx.current(s) - 1) * Bx.SLOTS, total(s)
    for i = 0, TOTAL - 1 do
      local k = (at + i) % TOTAL + 1
      if not all[k] then return k end
    end
    return nil
  end
  function Bx.putAway(s, mon)
    local at = s and mon and firstFree(s)
    if not at then return nil end
    mon.pcSlot = nil
    drop(s, at, mon)
    sync(s)
    return floor((at - 1) / Bx.SLOTS) + 1, (at - 1) % Bx.SLOTS + 1
  end

  -- ------- names and wallpapers (the game's number + 1)
  -- (one past the game's own has the first one's name with its own number)
  local defaults = {}
  function Bx.ownName(b, textOf)
    if b <= OWN then return textOf(b) end
    local first = textOf(1)
    return type(first) == "string" and first:find("1", 1, true) and (first:gsub("1", tostring(b), 1)) or "BOX " .. b
  end
  local function named(b) return Gd.text(24, 5 + b) end
  function Bx.boxName(s, b)
    local own = s and s.boxNames and s.boxNames[tostring(b)]
    if type(own) == "string" and own ~= "" then return own end
    if not defaults[b] then
      local word = Bx.ownName(b, named)
      if not word or word == "" then return "BOX " .. b end
      defaults[b] = word
    end
    return defaults[b]
  end
  function Bx.rename(s, b, name)
    if not s or type(name) ~= "string" or not name:find("%S") then return end
    s.boxNames = s.boxNames or {}
    s.boxNames[tostring(b)] = name
  end
  function Bx.wallpaper(s, b)
    local own = s and s.boxWallpapers and tonumber(s.boxWallpapers[tostring(b)])
    return (own or (b - 1) % 16) + 1
  end
  local function unlocked(s, id) return id < 16 or type(s.wallpapers) == "table" and s.wallpapers[tostring(id - 16)] == true end
  -- (the choices: the first sixteen, and the won ones while there's no gap between them)
  function Bx.wallpaperCount(s)
    local n = 16
    while s and n < 24 and unlocked(s, n) do n = n + 1 end
    return n
  end
  function Bx.setWallpaper(s, b, id)
    id = tonumber(id)
    if not (s and id and id >= 1 and id <= 24 and unlocked(s, id - 1)) then return end
    s.boxWallpapers = s.boxWallpapers or {}
    s.boxWallpapers[tostring(b)] = id - 1
  end

  -- ------- the rules
  local function Mail() return engine("src.core.game4.Mail") end
  local function isEgg(mon) return Gd.isEgg(mon) end
  local function usable(mon) return type(mon) == "table" and not isEgg(mon) and Gd.hp(mon) > 0 end
  local function hasMail(mon)
    local M = Mail()
    return type(mon) == "table" and call(M and M.is, mon.item) == true
  end
  if own then hasMail = own.hasMail end
  Bx.usable, Bx.hasMail, Bx.isEgg = usable, hasMail, isEgg

  local function newHeld() return { n = 0, mons = {}, origins = {}, dx = {}, dy = {} } end
  local function placeOf(a) return (a.boxId - 1) * Bx.SLOTS + a.slot end

  function Bx.take(s, addrs)
    if not s then return nil, "gone" end
    local party = Bx.party(s)
    local leaving, outOf, n = {}, nil, 0
    for _, a in ipairs(addrs) do
      if not Bx.get(s, a) then return nil, "gone" end
      if a.loc == "party" then leaving[a.slot] = true end
      if a.loc == "battle" then
        if locked(s) then return nil, "locked" end
        outOf = outOf or {}
        outOf[a.slot] = true
      end
      n = n + 1
    end
    if n == 0 then return nil, "gone" end
    if next(leaving) then
      local left = false
      for i = 1, #party do if not leaving[i] and usable(party[i]) then left = true end end
      if not left then return nil, "last_usable" end
      local why = stays(s, leaving)
      if why then return nil, why end
    end
    local minC, minR = math.huge, math.huge
    for _, a in ipairs(addrs) do
      if a.loc == "box" then
        minC = min(minC, (a.slot - 1) % Bx.COLS)
        minR = min(minR, floor((a.slot - 1) / Bx.COLS))
      end
    end
    local held = newHeld()
    for i, a in ipairs(addrs) do
      held.n, held.origins[i] = i, a
      if a.loc == "box" then
        held.dx[i], held.dy[i] = (a.slot - 1) % Bx.COLS - minC, floor((a.slot - 1) / Bx.COLS) - minR
        held.mons[i] = lift(s, placeOf(a))
      else
        held.dx[i], held.dy[i] = 0, i - 1
        held.mons[i] = pack(s, a.loc)[a.slot]
      end
    end
    if outOf then
      local team = Bx.battle(s)
      for i = #team, 1, -1 do if outOf[i] then table.remove(team, i) end end
    end
    for i = #party, 1, -1 do if leaving[i] then table.remove(party, i) end end
    sync(s)
    return held
  end

  local function cellFor(held, i, target)
    local c = (target.slot - 1) % Bx.COLS + held.dx[i]
    local r = floor((target.slot - 1) / Bx.COLS) + held.dy[i]
    if c >= Bx.COLS or r >= Bx.ROWS then return nil end
    return r * Bx.COLS + c + 1
  end
  -- (a group out of a box keeps its shape; one out of the party lands as a row)
  local function slotOf(held, i, target)
    for k = 1, held.n do if held.origins[k].loc ~= "box" then return target.slot + i - 1 end end
    return cellFor(held, i, target)
  end

  function Bx.fits(s, held, target)
    if not (s and held and held.n > 0 and target) then return false, "gone" end
    if target.loc == "box" then
      for i = 1, held.n do
        if hasMail(held.mons[i]) then return false, "mail" end
        local ok, why = toBox(s, held.mons[i])
        if not ok then return false, why end
      end
      if held.n == 1 then return true end
      local all, base = read(s), (target.boxId - 1) * Bx.SLOTS
      for i = 1, held.n do
        local slot = slotOf(held, i, target)
        if not slot or slot > Bx.SLOTS or all[base + slot] then return false, "no_room" end
      end
      return true
    end
    if target.loc == "battle" then
      if locked(s) then return false, "locked" end
      for i = 1, held.n do if hasMail(held.mons[i]) then return false, "mail" end end
      local team = Bx.battle(s)
      if held.n == 1 and team[target.slot] then return true end
      if #team + held.n > Bx.PARTY then return false, "no_room" end
      return true
    end
    local party = Bx.party(s)
    if held.n == 1 and party[target.slot] then
      if not usable(held.mons[1]) and usable(party[target.slot]) then
        local any = false
        for i = 1, #party do if i ~= target.slot and usable(party[i]) then any = true end end
        if not any then return false, "last_usable" end
      end
      local why = stays(s, target.slot, held.mons[1])
      if why then return false, why end
      return true
    end
    if #party + held.n > Bx.PARTY then return false, held.n == 1 and "party_full" or "no_room" end
    return true
  end

  function Bx.way(held, target)
    local from = held and held.origins[1] and held.origins[1].loc
    if from == "party" and target.loc ~= "party" then return "out" end
    if from ~= nil and from ~= "party" and target.loc == "party" then return "in" end
    return nil
  end

  function Bx.place(s, held, target)
    local ok, why = Bx.fits(s, held, target)
    if not ok then return false, why end
    local party = pack(s, target.loc, true)
    if held.n == 1 then
      local mon, out = held.mons[1], nil
      if target.loc ~= "box" then
        out = party[target.slot]
        party[out and target.slot or #party + 1] = mon
        Bx.forget(mon)
      else
        out = lift(s, placeOf(target))
        drop(s, placeOf(target), mon)
      end
      sync(s)
      if out then
        local nh = newHeld()
        nh.n, nh.mons[1], nh.origins[1], nh.dx[1], nh.dy[1] = 1, out, target, 0, 0
        return true, nh
      end
      return true
    end
    for i = 1, held.n do
      if target.loc == "box" then
        drop(s, (target.boxId - 1) * Bx.SLOTS + slotOf(held, i, target), held.mons[i])
      else
        party[#party + 1] = held.mons[i]
        Bx.forget(held.mons[i])
      end
    end
    sync(s)
    return true
  end

  -- everything in the hand back where it came from, or the nearest place that takes it
  function Bx.putBack(s, held)
    if not (s and held) then return end
    local party = Bx.party(s)
    for i = 1, held.n do
      local mon, o = held.mons[i], held.origins[i]
      if mon and o then
        local boxable = not hasMail(mon) and toBox(s, mon) == true
        if o.loc == "party" and #party < Bx.PARTY then
          table.insert(party, min(o.slot, #party + 1), mon)
          held.mons[i] = nil
        elseif o.loc == "battle" and boxable and not locked(s) and #Bx.battle(s) < Bx.PARTY then
          local team = Bx.battle(s, true)
          table.insert(team, min(o.slot, #team + 1), mon)
          held.mons[i] = nil
        elseif o.loc == "box" and boxable and not read(s)[placeOf(o)] then
          drop(s, placeOf(o), mon)
          held.mons[i] = nil
        elseif boxable and Bx.putAway(s, mon) then
          held.mons[i] = nil
        elseif #party < Bx.PARTY then
          party[#party + 1] = mon
          held.mons[i] = nil
        end
      end
    end
    sync(s)
  end
  -- (the last resort, the window closing: any open place, mail or not, so it's never lost)
  function Bx.forceBack(s, held)
    if not (s and held) then return end
    local party = Bx.party(s)
    for i = 1, held.n do
      local mon = held.mons[i]
      if mon then
        if #party < Bx.PARTY then
          party[#party + 1] = mon
          held.mons[i] = nil
        elseif Bx.putAway(s, mon) then
          held.mons[i] = nil
        end
      end
    end
    sync(s)
  end

  -- ------- release, items
  function Bx.release(s, addr)
    local mon = Bx.get(s, addr)
    if not mon then return false, "gone" end
    if isEgg(mon) then return false, "egg" end
    if hasMail(mon) then return false, "mail" end
    if toBox(s, mon) ~= true then return false, "capsule" end
    if addr.loc == "battle" and locked(s) then return false, "locked" end
    local party = Bx.party(s)
    if addr.loc == "party" then
      local any = false
      for i = 1, #party do if i ~= addr.slot and usable(party[i]) then any = true end end
      if not any then return false, "last_usable" end
      local why = stays(s, addr.slot)
      if why then return false, why end
    end
    if needed(s, addr) then return false, "needed" end
    if addr.loc ~= "box" then table.remove(pack(s, addr.loc), addr.slot) else lift(s, placeOf(addr)) end
    sync(s)
    return true, mon
  end

  -- (what a Pokemon holds changes some: Giratina's form, Arceus' plate)
  local function heldChanged(mon)
    local F = not own and engine("src.core.game4.Forms")
    call(F and F.held, Gd.cart(), mon)
    Bx.forget(mon)
  end
  function Bx.holdable(s, id)
    local it, I = Gd.item(id), Gd.inventory()
    if not it or it.pocket == 6 then return false end
    return call(I.holdable, Gd.cart(), it.num) == true
  end
  function Bx.takeItem(s, mon)
    if not mon then return false, "gone" end
    if kept(s, mon) then return false, "locked" end
    local n = tonumber(mon.item)
    if not n or n == 0 then return false, "no_item" end
    if hasMail(mon) then return false, "mail" end
    if call(Gd.inventory().add, s, n, 1) ~= true then return false, "bag_full" end
    mon.item = nil
    heldChanged(mon)
    return true, Gd.key(n)
  end
  function Bx.giveItem(s, mon, id)
    if not mon then return false, "gone" end
    if isEgg(mon) then return false, "egg" end
    if kept(s, mon) then return false, "locked" end
    if (tonumber(mon.item) or 0) ~= 0 then return false, "holding" end
    if not Bx.holdable(s, id) then return false, "cant_hold" end
    if call(Gd.inventory().remove, s, Gd.num(id), 1) ~= true then return false, "gone" end
    mon.item = Gd.num(id)
    heldChanged(mon)
    return true, id
  end

  -- ------- the preview (made once per Pokemon, kept until it changes; a page never holds its Pokemon: src/boxes.lua)
  local monOf = setmetatable({}, { __mode = "kv" })
  local WEAKMON = { __index = function(t, k) if k == "mon" then return monOf[t] end end }
  local infos = setmetatable({}, { __mode = "k" })
  local sums = setmetatable({}, { __mode = "k" })
  local shinies = setmetatable({}, { __mode = "k" })
  function Bx.forget(mon) if mon then infos[mon], sums[mon], shinies[mon] = nil, nil, nil end end
  function Bx.forgetPictures() for mon in pairs(infos) do infos[mon] = nil end end

  local function word(T, key, ...)
    if not T then return key end
    if select("#", ...) > 0 then return T.f(key, ...) end
    return T(key)
  end
  function Bx.info(mon, T)
    if not mon then return nil end
    local got = infos[mon]
    if got then return got end
    local egg = isEgg(mon)
    got = { moves = {}, types = {}, egg = egg, name = Gd.monName(mon), species = Gd.spOf(mon), level = Gd.level(mon) }
    got.levelText = T and T.f("boxes.level", got.level) or ("Lv. " .. got.level)
    got.hp, got.maxHp = Gd.hp(mon), Gd.maxHp(mon)
    got.pic = Art and Art.pic(got.species, mon) or nil
    if not egg then
      got.shiny, got.gender = Gd.shiny(mon), Gd.gender(mon)
      got.types = Gd.typesOf(got.species, mon.form)
      for _, m in ipairs(mon.moves or {}) do got.moves[#got.moves + 1] = Gd.moveName(type(m) == "table" and m.id or m) end
      got.nature = Gd.text(Gd.BANK.nature, Gd.nature(mon))
      local ab = Gd.ability(mon)
      got.abilityId = ab
      got.ability = ab and ab > 0 and Gd.text(Gd.BANK.ability, ab) or nil
    end
    local n = tonumber(mon.item)
    if n and n ~= 0 then got.item, got.itemName = Gd.key(n), Gd.itemName(Gd.key(n)) end
    infos[mon] = got
    return got
  end
  -- (a repeat catch's page: this one's own facts, read afresh -- its name may change there)
  function Bx.facts(mon, T)
    infos[mon] = nil
    local info = Bx.info(mon, T)
    infos[mon] = nil
    local rows = {}
    local function row(key, value) if value and value ~= "" then rows[#rows + 1] = { label = T(key), value = value } end end
    row("sum.nature", info.nature)
    row("sum.ability", info.ability)
    row("sum.item", info.itemName)
    return { levelText = info.levelText .. (info.gender == "M" and " \226\153\130" or info.gender == "F" and " \226\153\128" or ""), rows = rows }
  end
  function Bx.shiny(mon)
    if not mon then return false end
    local got = shinies[mon]
    if got == nil then
      got = Gd.shiny(mon)
      shinies[mon] = got
    end
    return got
  end

  -- ------- the summary
  -- (the cart's order: HP, Attack, Defense, Speed, Sp. Atk, Sp. Def; the page's: HP .. Sp. Atk, Sp. Def, Speed)
  local ROWS = {
    { key = "dex.stat.hp", stat = "maxHp", i = 1 }, { key = "dex.stat.atk", stat = "attack", i = 2, nat = 0 },
    { key = "dex.stat.def", stat = "defense", i = 3, nat = 1 }, { key = "dex.stat.spa", stat = "specialAttack", i = 5, nat = 3 },
    { key = "dex.stat.spd", stat = "specialDefense", i = 6, nat = 4 }, { key = "dex.stat.spe", stat = "speed", i = 4, nat = 2 },
  }
  local RADAR_ORDER = { 1, 2, 3, 6, 5, 4 }
  local RADAR_KEYS = { "auction.ivHp", "auction.ivAtk", "auction.ivDef", "auction.ivSpe", "auction.ivSpd", "auction.ivSpa" }
  local STATUS = { poison = "sum.status.psn", toxic = "sum.status.psn", paralyze = "sum.status.par", sleep = "sum.status.slp",
                   freeze = "sum.status.frz", burn = "sum.status.brn" }
  -- (where it was met: a landmark, from 2000 a person, from 3000 a place off the map: the cart's three lists)
  local function placeName(id)
    id = tonumber(id)
    if not id or id <= 0 then return nil end
    local name = id < 2000 and Gd.text(279, id) or Gd.text(id < 3000 and 281 or 280, id % 1000)
    if not name or name == "" then return nil end
    return deps.placeWord and deps.placeWord(name) or name
  end
  Bx.placeName = placeName

  function Bx.moveRecord(id, T, slot, pp, maxPp)
    local m = Gd.move(id) or {}
    maxPp = tonumber(maxPp) or tonumber(m.maxPP) or 5
    pp = tonumber(pp) or maxPp
    local power, acc, t = tonumber(m.power) or 0, tonumber(m.accuracy) or 0, tonumber(m.type) or 0
    return {
      id = id, slot = slot, name = Gd.moveName(id), typeId = t, typeName = Gd.typeName(t), pp = pp, maxPp = maxPp,
      ppText = ("%d/%d"):format(pp, maxPp), powerText = power > 1 and tostring(power) or "—",
      accText = acc > 0 and (acc .. "%") or "—", physical = m.category == 0, status = m.category == 2,
      desc = Gd.moveDesc(id),
    }
  end
  function Bx.isHm(id)
    local I = Gd.inventory()
    return call(I and I.locked, tonumber(id)) == true
  end

  -- what the page says of one, where the two generations keep it apart
  local SHEET = own and own.sheet or {
    -- (whose: the trainer's name, a girl's, ID, the player's own)
    owner = function(s, mon)
      local Memo, Actors = engine("src.core.game4.summary.Memo"), engine("src.core.game4.Actors")
      return tostring(mon.ot or (s and s.name) or ""),
             mon.otGender == 1 or mon.ot == nil and s and Actors and s.sprite == Actors.female,
             tonumber(mon.otId or (s and s.trainerId)) or 0, mon.ot == nil or call(Memo and Memo.mine, s, mon) == true
    end,
    eggLeft = function(mon) return tonumber(mon.eggCycles) or 20 end,
    -- (where it was met, at what level; hatched; in a trade)
    met = function(mon)
      local where, lv = placeName(mon.metLocation), tonumber(mon.metLevel)
      if mon.isStarter and not mon.metLocation then where, lv = placeName(126), 5 end
      return where, lv, mon.eggLocation ~= nil, tonumber(mon.metLocation) == 2001
    end,
    ribbons = function(mon)
      local Rib = engine("src.core.game4.summary.Ribbons")
      return #(call(Rib and Rib.of, mon) or {})
    end,
    friendship = function(mon)
      local _, Ro = mods()
      return tonumber(call(Ro and Ro.friendship, Gd.cart(), mon))
    end,
    status = function(mon) return STATUS[mon.status] end,
    -- (its stats, by the cart's own order and name; its EXP, and what a level takes; its moves: { id, pp, maxPp })
    stats = function(mon)
      local full = Gd.full(mon) or {}
      local moves = {}
      for i, m in ipairs(full.moves or {}) do moves[i] = { m.id, full.pp and full.pp[m.key], m.maxPP } end
      return full, tonumber(full.experience), full.growth and function(lv) return call(full.growth.u32, lv * 4) end or nil, moves
    end,
  }

  function Bx.summary(s, mon, T)
    if not mon then return nil end
    local got = sums[mon]
    if got then return got end
    local info, sp = Bx.info(mon, T), Gd.spOf(mon)
    got = { egg = info.egg, sp = sp, name = info.name, level = info.level, levelText = info.levelText, gender = info.gender,
            shiny = info.shiny, types = info.types, info = {}, rows = {}, radar = {}, radarKeys = RADAR_KEYS, moves = {},
            ivMax = 31, evMax = 252, evTotalMax = 510, hp = info.hp, maxHp = info.maxHp, itemId = info.item,
            itemName = info.itemName, markings = tonumber(mon.markings) or 0 }
    monOf[got] = mon
    setmetatable(got, WEAKMON)
    got.speciesName, got.dexText = Gd.speciesName(sp), ("No. %03d"):format(tonumber(sp) or 0)
    local rows = got.info
    local function row(label, value, tint) rows[#rows + 1] = { label = label, value = tostring(value or ""), tint = tint } end
    local ot, female, otId, mine = SHEET.owner(s, mon)
    otId = ("%05d"):format(otId % 65536)
    if got.egg then
      got.name = word(T, "sum.egg")
      local c = SHEET.eggLeft(mon)
      got.eggText = word(T, c <= 5 and "sum.egg.soon" or c <= 10 and "sum.egg.close" or c <= 40 and "sum.egg.time" or "sum.egg.long")
      row(word(T, "sum.ot"), ot, female and "female" or "male")
      row(word(T, "sum.id"), otId)
      sums[mon] = got
      return got
    end
    row(word(T, "sum.species"), got.dexText .. "  " .. got.speciesName)
    row(word(T, "sum.ot"), ot, female and "female" or "male")
    row(word(T, "sum.id"), otId)
    local nature = Gd.nature(mon)
    local up, down = floor(nature / 5), nature % 5
    local nWord = info.nature or ""
    if up ~= down then
      local a, b
      for _, r in ipairs(ROWS) do
        if r.nat == up then a = r.key end
        if r.nat == down then b = r.key end
      end
      nWord = nWord .. "  (+" .. word(T, a) .. "  −" .. word(T, b) .. ")"
    end
    row(word(T, "sum.nature"), nWord)
    got.abilityName = info.ability or ""
    got.abilityHidden = Gd.hiddenAbility and Gd.hiddenAbility(mon) or nil
    got.abilityDesc = info.abilityId and Gd.clean(Gd.text(Gd.BANK.abilityDesc, info.abilityId)) or ""
    row(word(T, "sum.item"), info.itemName or word(T, "boxes.noItem"))
    local ball = Gd.key(mon.ball or 4)
    if ball and Gd.item(ball) then
      got.ballId, got.ballName = ball, Gd.itemName(ball)
      row(word(T, "sum.ball"), got.ballName)
    end
    -- (where it came from: hatched, met, in a trade, or by the game's own word for a gift)
    local where, lv, hatched, traded = SHEET.met(mon)
    if hatched then
      got.memo = where and word(T, "sum.hatchedAt", where) or word(T, "sum.hatched")
      if not mine then got.memo = got.memo .. " " .. word(T, "sum.traded") end
    elseif mon.fateful then got.memo = word(T, "sum.fateful")
    elseif traded then got.memo = word(T, "sum.trade")
    else
      lv = lv or info.level
      got.memo = where and word(T, "sum.metAt", lv, where) or word(T, "sum.met", lv)
      if not mine then got.memo = got.memo .. " " .. word(T, "sum.traded") end
    end
    row(word(T, "sum.origin"), got.memo)
    local virus = tonumber(mon.pokerus) or 0
    if virus ~= 0 then row(word(T, "sum.pokerus"), word(T, virus % 16 ~= 0 and "sum.pokerus.now" or "sum.pokerus.cured")) end
    local ribbons = SHEET.ribbons(mon)
    if ribbons > 0 then row(word(T, "sum.ribbons"), ribbons) end
    got.friendship = SHEET.friendship(mon)
    if info.hp <= 0 then got.status = word(T, "sum.status.fnt")
    elseif SHEET.status(mon) then got.status = word(T, SHEET.status(mon)) end
    -- (the stats as the game works them out, the EVs as they are now)
    local full, exp, need, known = SHEET.stats(mon)
    local ivs, evs = type(mon.ivs) == "table" and mon.ivs or {}, type(mon.evs) == "table" and mon.evs or {}
    local total = 0
    for i, r in ipairs(ROWS) do
      local ev = floor(tonumber(evs[r.i]) or 0)
      total = total + ev
      got.rows[i] = { key = r.key, value = tonumber(full[r.stat]) or 0, iv = floor(tonumber(ivs[r.i] or mon.iv) or 0), ev = ev,
                      nature = up ~= down and (r.nat == up and 1 or r.nat == down and -1) or nil }
    end
    for j, i in ipairs(RADAR_ORDER) do got.radar[j] = got.rows[i].ev end
    got.evTotal = total
    if exp and need then
      local here = need(info.level)
      local nxt = info.level < 100 and need(info.level + 1) or nil
      got.exp, got.expNext = exp, nxt and max(0, nxt - exp) or 0
      got.expPct = (here and nxt and nxt > here) and max(0, min(1, (exp - here) / (nxt - here))) or 1
    end
    for slot, m in ipairs(known) do got.moves[slot] = Bx.moveRecord(m[1], T, slot, m[2], m[3]) end
    sums[mon] = got
    return got
  end

  -- (its PP and PP Ups go by the move here, so only the order changes)
  function Bx.swapMoves(mon, a, b)
    local mv = mon and mon.moves
    if type(mv) ~= "table" or not (mv[a] and mv[b]) then return false end
    mv[a], mv[b] = mv[b], mv[a]
    Bx.forget(mon)
    return true
  end

  -- the game's own naming screen, asked as its Boxes ask (boxes/Lists.lua)
  function Bx.openNaming(s, b, onDone)
    local game, Naming = H.game(), engine("src.core.game4.field.Naming")
    if not (game and Naming and Naming.new and H.naming) then error("no naming screen here", 0) end
    local screen = Naming.new(game, "rival", nil, function() end)
    screen.kind, screen.max = "box", 8
    screen.prompt = game.dialogue:message(249, 2)
    H.naming(screen, function()
      local name = table.concat(screen.name)
      onDone(name:find("%S") and name or nil)
    end)
  end

  if own and own.finish then own.finish() end
  return Bx
end
