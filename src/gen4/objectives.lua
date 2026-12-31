-- The 3D map's objectives on HeartGold / SoulSilver (src/map3d/objectives.lua's answers, so the map's window and
-- objectives_view.lua are unchanged): for each place, what the game has there, read from the cart's own maps and scripts
-- once per cart, a slice a frame (Ob.step) --
--   key items  those a script hands out (the Key Items pocket, or an HM) and those lying about, done by the flag set after
--              (else the variable it moves on, else by having it)
--   gyms       the Leader where they're first fought, done by the Badge; the Elite Four by the flag their room's script sets
--   story      BEATS, each at its map, done by the flag or variable its own script sets
--   shops      the clerks' counters (the shared scripts that open one), a department store's floors by what they sell,
--              and the vendors: a script that takes money and hands over an item
--   people     by the command only they use (a trade, the Lucky Number, relearning, forgetting), or by their house
-- A script is followed down every branch but the other version's (GetGameVersion): a Rainbow Wing here, a Silver one there.
-- Shared scripts (2000 and up) aren't followed. A map whose name has no place on the map goes to the place its doors lead to.
--
--   Ob = Objectives(H, Gd, deps)   deps: T, log, shopKind (src/map3d/shop_kind.lua's), sections() -> the sections with a place
--   Ob.at(place, s, spoilers) -> { { kind, label, done, hidden }, ... } | nil (nil too while it's being read: the first asking starts it)
--   Ob.step(budget) -> true while there's more to read ; Ob.finish() ; Ob.reset() ; Ob.index()

local floor = math.floor

-- { word, map, flag | { variable, from } }
local BEATS = {
  { "elm", 61, 106 }, { "egg", 143, 107 }, { "slowpoke", 177, 123 }, { "sudowoodo", 40, 181 }, { "beasts", 217, { 16545, 1 } },
  { "hideout", 248, 202 }, { "lighthouse", 225, 2410 }, { "radioTower", 190, 198 }, { "hoOh", 340, 264 },
  { "lugia", 244, 265 }, { "champion", 306, 2430 }, { "snorlax", 19, 609 }, { "powerPlant", 489, 288 },
  { "suicune", 29, { 16521, 3 } }, { "red", 465, 607 },
}
-- a Leader's trainer class -> their Badge ; the Elite Four's -> their turn, the flag their room sets
local LEADER = { [66] = 0, [67] = 1, [70] = 2, [72] = 3, [75] = 4, [74] = 5, [73] = 6, [76] = 7, [98] = 8, [103] = 9,
                 [104] = 10, [105] = 11, [106] = 12, [107] = 13, [108] = 14, [110] = 15 }
local ELITE = { [87] = { 1, 228 }, [89] = { 2, 229 }, [112] = { 3, 230 }, [88] = { 4, 231 } }
local CHAMPION = 2430
local DOJO = 398                       -- (the Leaders' rematches)
-- people by a command of their own, and by their house's name in the game's own constants
local BY_OP = { [473] = "trade", [503] = "lucky", [467] = "relearner", [468] = "tutor", [653] = "tutor", [656] = "tutor",
                [394] = "deleter" }
local BY_HOUSE = { NAME_RATER = "nameRater", DAYCARE = "daycare", MOVE_TUTOR_HOUSE = "tutor" }
local PEOPLE_ORDER = { tutor = 1, relearner = 2, deleter = 3, nameRater = 4, daycare = 5, trade = 6, lucky = 7 }
local GIVES = { [2008] = true, [2033] = true }
local CLERK = { [2048] = true, [2049] = true, [2050] = true }
local COUNTER = { [2052] = true, [2053] = true, [2054] = true }
local BALL, BALLS = 7000, 141          -- (an item lying there: its script's number, their script file)
local OPENING = 149                    -- (the script file of a new game's first settings: the flags that start set)
local GIFT_SHOP = 518                  -- (Mt. Moon Square's: no Mart)
local LAST = 536                       -- (the game's own items)
local KEYS = 8                         -- (the Key Items pocket)
local ITEM, SPARE, ANSWER = 0x8004, 0x8001, 0x4000   -- (what's handed over; a machine's choice, copied to it; literals under this)
local VERSION = { heartgold = 7, soulsilver = 8 }
local FORMAT_ENTER = 5                 -- (kinds of a map's own arrival scripts)

-- what a stock is, by the items' own numbers, in the words shop_kind.lua reads
local function word(n)
  if n <= 16 then return "POKE_BALL" elseif n <= 44 then return "POTION" elseif n <= 53 then return "PROTEIN"
  elseif n >= 55 and n <= 62 then return "X_ATTACK" elseif n >= 80 and n <= 85 or n >= 107 and n <= 109 then return "SUN_STONE"
  elseif n >= 137 and n <= 148 then return "GRASS_MAIL" elseif n >= 328 and n <= 427 then return "TM_" end
  return "OTHER"
end

return function(H, Gd, deps)
  local Ob = {}
  local T, engine = deps.T, H.engine
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end
  local function clock() return love and love.timer and love.timer.getTime() or os.clock() end

  local index, indexOf, job, slice = nil, nil, nil, { start = 0, budget = 0.003 }
  local function breathe()
    if job and coroutine.running() == job and not slice.sync and clock() - slice.start > slice.budget then coroutine.yield() end
  end

  local function build(cart)
    local Ops, More = engine("src.core.game4.field.Opcodes"), engine("src.core.game4.field.ops.Index")
    local Maps, World = engine("src.core.game4.Maps"), engine("src.core.game4.World")
    local Events, Mart = engine("src.core.game4.field.Events"), engine("src.core.game4.Mart")
    local names = engine("src.mods.gen4.MapNames") or {}
    if not (Ops and More and Maps and World and Events) then return nil end
    local world, events = World.new(cart), Events.new({ cart = cart })
    local version = VERSION[H.gameId and H.gameId() or ""] or 7
    local sections = deps.sections() or {}
    local bySec = {}

    -- a map's place: its section's, else the nearest one through its doors
    local function through(id)
      local open, seen, at = { id }, { [id] = true }, 1
      while open[at] and at < 60 do
        local m = open[at]
        at = at + 1
        local row = Maps.all[m]
        if row and sections[row.section] then return "s" .. row.section end
        local ok, warps = pcall(world.warps, world, m)
        for _, w in ipairs(ok and warps or {}) do
          if w.map and not seen[w.map] then
            seen[w.map] = true
            open[#open + 1] = w.map
          end
        end
      end
      return nil
    end
    -- (a floor only a lift goes to: with the rest of its building)
    local placed, sameName = {}, {}
    for id, row in pairs(Maps.all) do sameName[row.section] = sameName[row.section] or {} table.insert(sameName[row.section], id) end
    for _, list in pairs(sameName) do table.sort(list) end
    local function placeOf(id)
      if placed[id] == nil then
        placed[id] = through(id) or false
        if not placed[id] then
          for _, other in ipairs(sameName[Maps.all[id].section]) do placed[id] = placed[id] or through(other) or false end
        end
      end
      return placed[id] or nil
    end
    local function bucket(sec)
      local b = bySec[sec]
      if not b then
        b = { story = {}, gym = {}, key = {}, people = {}, shops = {}, seen = {} }
        bySec[sec] = b
      end
      return b
    end
    local function isKey(n)
      local it = Gd.item(Gd.key(n))
      return it ~= nil and (it.pocket == KEYS or it.hm == true)
    end
    -- (the same item from two of a place's scripts: one row, done by either's mark)
    local function addKey(b, n, mark)
      local e = b.seen["k" .. n]
      if not e then
        e = { item = n, marks = {} }
        b.seen["k" .. n] = e
        b.key[#b.key + 1] = e
      end
      if mark then e.marks[#e.marks + 1] = mark end
    end
    local function addPerson(b, kind, mark)
      if b.seen["p" .. kind] then return end
      b.seen["p" .. kind] = true
      b.people[#b.people + 1] = { kind = kind, mark = mark }
    end
    local function addShop(b, key, e)
      if b.seen["s" .. key] then return end
      b.seen["s" .. key] = true
      b.shops[#b.shops + 1] = e
    end

    -- a command and its arguments ; nil for one nobody knows
    local args = {}
    local pc, r = 0, nil
    local read = { b = function() pc = pc + 1 return r.u8(pc - 1) end, h = function() pc = pc + 2 return r.u16(pc - 2) end,
                   w = function() pc = pc + 4 return r.s32(pc - 4) end }
    local function command()
      if pc + 2 > r.size then return nil end
      local op = r.u16(pc)
      local spec = More.ops[op] or Ops[op]
      if not spec then return nil end
      pc = pc + 2
      if spec.read then args[1], args[2], args[3] = spec.read(read)
      else
        local n = 0
        for k in spec[2]:gmatch(".") do n = n + 1 args[n] = read[k]() end
      end
      return op
    end
    -- (somebody hidden from the start is a flag set in a new game: no mark of anything done)
    local early = {}
    r = Gd.reader(cart:member("a/0/1/2", OPENING))
    pc = 4 + r.u32(0)
    for _ = 1, 2000 do
      local op = command()
      if not op or op == 2 then break end
      if op == 30 then early[args[1]] = true end
    end
    -- the mark a script leaves from here on, down its own way: the first flag that stays, else a variable moved on (the
    -- day's flags, the system's and a visit's own left out)
    local function markAfter(at)
      local back, var = pc, nil
      local home, mark = nil, nil
      pc = at
      for _ = 1, 60 do
        local op = command()
        if not op or op == 2 or op == 21 then break end
        if op == 30 and args[1] >= 64 and args[1] < 2400 and args[1] ~= 164 and not early[args[1]] then mark = args[1] break
        elseif op == 41 and not var and args[1] >= ANSWER + 32 and args[1] < 0x8000 and args[2] > 0 then var = { args[1], args[2] }
        elseif op == 22 then pc = pc + args[1]
        elseif op == 26 and not home then home, pc = pc, pc + args[1]
        elseif op == 27 then
          if not home then break end
          home, pc = nil, home
        end
      end
      pc = back
      return mark or var
    end

    local ids = {}
    for id in pairs(Maps.all) do ids[#ids + 1] = id end
    table.sort(ids)
    local balls = Gd.reader(cart:member("a/0/1/2", BALLS))
    for _, id in ipairs(ids) do
      breathe()
      local row, name = Maps.all[id], tostring(names[id] or "")
      local sec = not (name:find("_JP$") or name:find("UNUSED")) and placeOf(id)
      local okD, data = pcall(events.mapData, events, id)
      if sec and okD then
        local b = bucket(sec)
        local starts, known = {}, {}
        local function add(n)
          n = tonumber(n)
          if n and n > 0 and n < 2000 and not known[n] then known[n] = true starts[#starts + 1] = n end
        end
        local okO, people = pcall(world.allObjects, world, id)
        for _, o in ipairs(okO and people or {}) do
          add(o.script)
          -- (an item lying there: its ball is gone by its own flag)
          local k = tonumber(o.script)
          if k and k >= BALL and k < BALL + 1000 then
            r, pc = balls, (k - BALL) * 4
            pc = pc + 4 + r.u32(pc)
            if command() == 41 and args[2] > 0 and isKey(args[2]) then addKey(b, args[2], tonumber(o.flag)) end
          end
        end
        for _, e in ipairs(data.background) do add(e.id) end
        for _, e in ipairs(data.tiles) do add(e.id) end
        for _, c in ipairs(data.conditions) do add(c[3]) end
        for kind = 1, FORMAT_ENTER do add(data.init[kind]) end
        for part, kind in pairs(BY_HOUSE) do if name:find(part, 1, true) then addPerson(b, kind) end end
        local level = name:match("DEPARTMENT_STORE_(%w+)$")
        if level == "BASEMENT" then level = "B1F" end
        local sold, soldSeen = {}, {}
        local okS, file = pcall(function() return Gd.reader(cart:member("a/0/1/2", row.script)) end)
        for _, n in ipairs(okS and file and starts or {}) do
          r = file
          -- (each way through the script with what it knows: the item it holds ready, and how a test of the version went --
          -- 0 not asked, 1 less, 2 the same, 3 more)
          local at0 = (n - 1) * 4
          local sum = false                -- (a price worked out as it goes: one kind of thing, by the piece)
          local open, seen, pays, gives = { at0 + 4 + r.u32(at0), 0, 0, 0, 0 }, {}, {}, {}
          while #open > 0 do
            local o = #open
            local item, spare, ver, cmp = open[o - 3], open[o - 2], open[o - 1], open[o]
            pc = open[o - 4]
            for i = o, o - 4, -1 do open[i] = nil end
            while true do
              local key = pc + 262144 * (item + 1024 * (spare + 1024 * (cmp + 4 * ver)))
              if seen[key] then break end
              seen[key] = true
              local op = command()
              if not op or op == 2 or op == 21 or op == 27 then break end
              local a1, a2 = args[1], args[2]
              if op == 22 then pc = pc + a1
              elseif op == 26 then
                o = #open
                open[o + 1], open[o + 2], open[o + 3], open[o + 4], open[o + 5] = pc + a1, item, spare, ver, cmp
              elseif op == 28 or op == 29 then
                -- (0 less, 1 the same, 2 more, 3 not more, 4 not less, 5 other)
                local yes = cmp == 0 and 2 or ((a1 == 0 and cmp == 1 or a1 == 1 and cmp == 2 or a1 == 2 and cmp == 3
                  or a1 == 3 and cmp ~= 3 or a1 == 4 and cmp ~= 1 or a1 == 5 and cmp ~= 2) and 1 or 0)
                if yes == 1 and op == 28 then pc = pc + a2
                elseif yes ~= 0 then
                  o = #open
                  open[o + 1], open[o + 2], open[o + 3], open[o + 4], open[o + 5] = pc + a2, item, spare, ver, cmp
                end
              elseif op == 495 then ver, cmp = a1 - 0x8000, 0
              elseif op == 17 then
                cmp = (ver > 0 and a1 == ver + 0x8000) and (version < a2 and 1 or version == a2 and 2 or 3) or 0
              elseif op == 18 or op == 32 then cmp = 0
              elseif op == 41 or op == 43 or op == 42 then
                local now = a2 == SPARE and op ~= 41 and spare or op ~= 42 and a2 < 1024 and a2 or 0
                if a1 == ITEM then item = now elseif a1 == SPARE then spare = now end
                if a1 == ver + 0x8000 then ver = 0 end
              elseif op == 111 then pays[#pays + 1] = a1
              elseif op == 360 then sum = true
              elseif op == 125 or op == 20 and GIVES[a1] then
                local got = op == 125 and a1 < ANSWER and a1 or item
                if got > 0 and Gd.item(Gd.key(got)) then
                  if isKey(got) then addKey(b, got, markAfter(pc)) else gives[#gives + 1] = got end
                end
              elseif op == 20 and CLERK[a1] then addShop(b, level or "mart", { floor = level, mart = not level })
              elseif op == 20 and COUNTER[a1] and Mart then
                local okM, stock = pcall(Mart.stock, { badges = 16, eggReturned = true, map = 0 }, item)
                -- (by the game's own goods: another mod's beside them don't change what the counter is)
                local list = {}
                for _, m in ipairs(okM and stock or {}) do if m <= LAST then list[#list + 1] = word(m) end end
                local cat = #list > 0 and deps.shopKind and deps.shopKind.of(list) or nil
                -- (a Mart's second clerk; a shop of nothing special is a Mart too)
                if not level and cat == "map.obj.cat.trainer" and id ~= GIFT_SHOP then addShop(b, "mart", { mart = true })
                elseif cat then addShop(b, (level or "") .. cat, { floor = level, cat = cat }) end
              elseif op == 213 and id ~= DOJO then
                local okT, cls = pcall(function() return Gd.reader(cart:member("a/0/5/5", a1)).u8(1) end)
                local badge, elite = okT and LEADER[cls], okT and ELITE[cls]
                if (badge or elite) and not b.seen["t" .. cls] then
                  b.seen["t" .. cls] = true
                  b.gym[#b.gym + 1] = { who = a1, badge = badge or nil, rank = elite and elite[1] or 0, flag = elite and elite[2] }
                end
              elseif BY_OP[op] then addPerson(b, BY_OP[op], op == 473 and markAfter(pc) or nil) end
            end
          end
          -- (sold: handed over at its price, or the one thing a price is asked for; anything else is a prize or thanks)
          local price, kinds, seenG = {}, 0, {}
          for _, p in ipairs(pays) do price[p] = true end
          for _, g in ipairs(gives) do if not seenG[g] then seenG[g], kinds = true, kinds + 1 end end
          for _, g in ipairs(gives) do
            if not soldSeen[g] and (price[Gd.item(Gd.key(g)).price] or kinds == 1 and (sum or #pays == 1)) then
              soldSeen[g] = true
              sold[#sold + 1] = g
            end
          end
        end
        if #sold > 0 then addShop(b, "v" .. id, { floor = level, sold = sold }) end
      end
    end
    for _, bt in ipairs(BEATS) do
      local sec = Maps.all[bt[2]] and placeOf(bt[2])
      if sec then
        local b = bucket(sec)
        b.story[#b.story + 1] = { beat = bt[1], mark = bt[3] }
      end
    end
    for _, b in pairs(bySec) do
      table.sort(b.gym, function(a, c)
        if a.rank ~= c.rank then return a.rank < c.rank end
        return a.who < c.who
      end)
      table.sort(b.people, function(a, c) return PEOPLE_ORDER[a.kind] < PEOPLE_ORDER[c.kind] end)
      -- (the Mart, a store's floors from the bottom up and its roof, then the rest)
      local function rank(e)
        if e.mart then return 0 end
        local f = e.floor
        if not f then return 200 end
        if f == "ROOF" then return 100 end
        local down, n = f:match("^(B?)(%d+)F$")
        return n and (down == "B" and 10 - tonumber(n) or 10 + tonumber(n)) or 150
      end
      for i, e in ipairs(b.shops) do e.i = i end
      table.sort(b.shops, function(a, c)
        local ra, rc = rank(a), rank(c)
        if ra ~= rc then return ra < rc end
        return a.i < c.i
      end)
      b.seen = nil
    end
    return bySec
  end

  local function begin()
    local cart = Gd.cart()
    if not cart or indexOf == cart then return end
    indexOf, index = cart, nil
    job = coroutine.create(function()
      local ok, got = pcall(build, cart)
      if not ok then log("the map's objectives: %s", tostring(got)) end
      index = ok and got or false
    end)
  end
  function Ob.step(budget)
    if not job then return false end
    slice.start, slice.budget = clock(), budget or 0.003
    local ok, err = coroutine.resume(job)
    if not ok then log("the map's objectives: %s", tostring(err)) index = false end
    if coroutine.status(job) == "dead" then job = nil end
    return job ~= nil
  end
  function Ob.finish()
    begin()
    slice.sync = true
    while Ob.step() do end
    slice.sync = false
    return index or nil
  end
  function Ob.reset() index, indexOf, job = nil, nil, nil end
  function Ob.index() return index or nil end

  -- ------- the save
  local function marked(s, m)
    if type(m) == "table" then return type(s.vars) == "table" and (tonumber(s.vars[tostring(m[1])]) or 0) >= m[2] end
    return type(s.flags) == "table" and s.flags[tostring(m)] == true
  end
  local function has(s, n)
    local I = Gd.inventory()
    local ok, count = pcall(I and I.count, s, n)
    return ok and (tonumber(count) or 0) > 0
  end
  local function badge(s, n) return type(s.badgeSet) == "table" and s.badgeSet[tostring(n)] == true end

  local function floorWord(f) return f == "ROOF" and T("map.obj.shop.roof") or f end
  local function shopLabel(e)
    if e.mart then return T("map.obj.shop.mart") end
    local what = e.cat and T(e.cat)
    if e.sold then
      local list = {}
      for i, n in ipairs(e.sold) do list[i] = Gd.itemName(Gd.key(n)) end
      what = table.concat(list, ", ")
    end
    if e.floor then
      if what then return T.f("map.obj.shop.floorKind", what, floorWord(e.floor)) end
      return T.f("map.obj.shop.floor", floorWord(e.floor))
    end
    return T.f("map.obj.shop.vendor", what)
  end

  function Ob.at(place, s, spoilers)
    begin()
    local b = index and index[place]
    if not b or type(s) ~= "table" then return nil end
    local out = {}
    for _, e in ipairs(b.story) do
      local done = marked(s, e.mark)
      out[#out + 1] = { kind = "story", label = T("map.obj.story." .. e.beat), done = done, hidden = not done and not spoilers }
    end
    for _, e in ipairs(b.gym) do
      local done
      if e.badge then done = badge(s, e.badge) else done = marked(s, e.flag) or marked(s, CHAMPION) end
      out[#out + 1] = { kind = "gym", label = T.f(e.badge and "map.obj.gym" or "map.obj.elite", Gd.text(729, e.who) or "?"), done = done }
    end
    for _, e in ipairs(b.key) do
      local done = has(s, e.item)
      for _, m in ipairs(e.marks) do done = done or marked(s, m) end
      out[#out + 1] = { kind = "key", label = Gd.itemName(Gd.key(e.item)), done = done }
    end
    for _, e in ipairs(b.people) do
      local row = { kind = "people", label = T("map.obj.people." .. e.kind) }
      if e.mark then row.done = marked(s, e.mark) end
      out[#out + 1] = row
    end
    for _, e in ipairs(b.shops) do out[#out + 1] = { kind = "shop", label = shopLabel(e) } end
    if #out == 0 then return nil end
    return out
  end

  return Ob
end
