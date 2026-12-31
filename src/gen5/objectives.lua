-- The 3D map's objectives on Black / White (src/map3d/objectives.lua's answers, so the map's window and
-- objectives_view.lua are unchanged): for each place, what the game has there, read once per cart from its zones' own
-- scripts, a slice a frame (Ob.step) --
--   key items  those a script hands out (the Key Items pocket, or an HM), done by the first flag or story variable it
--              sets after, else by having it
--   gyms       the Leader where they're fought, done by the Badge; the Elite Four by the Hall of Fame
--   story      BEATS, each at its zone, done by its variable (Unova's only count up); the legends, done once caught
--   shops      a clerk's counter by the list it opens, and what's sold by hand
--   people     by their own shared script (the Name Rater, the Day Care, moves), a trade by its command
-- A zone's script file is all its people's, so nothing is followed: what's looked for has a shape of its own (an item in
-- the first variable, how many in the second, the shared script that hands it over).
--
--   Ob = Objectives(H, Gd, deps)   deps: T, log, shopKind (src/map3d/shop_kind.lua's), sections() -> the zones with a place
--   Ob.at(place, s, spoilers) -> { { kind, label, done, hidden }, ... } | nil (nil too while it's being read: the first asking starts it)
--   Ob.step(budget) -> true while there's more to read ; Ob.finish() ; Ob.reset() ; Ob.index()

local LEAGUE = 136
-- { word, zone, variable, from }
local BEATS = {
  { "pokedex", 389, 0x4080, 1 }, { "dreamyard", 152, 0x4094, 4 }, { "stolen", 321, 0x4095, 4 }, { "skull", 154, 0x408d, 3 },
  { "munna", 28, 0x40d9, 2 }, { "wheel", 62, 0x408e, 1 }, { "coldStorage", 191, 0x408b, 8 }, { "bell", 338, 0x40ba, 2 },
  { "dragonspiral", 205, 0x40a7, 9 }, { "relic", 160, 0x409f, 1 }, { "storm", 337, 0x40c0, 3 }, { "castle", LEAGUE, 0x40b6, 6 },
  { "champion", LEAGUE },
}
-- { species, zone, the game with it }
local LEGENDS = { { 494, 235 }, { 638, 335 }, { 639, 229 }, { 640, 156 }, { 645, 376 }, { 646, 234 }, { 637, 182 },
                  { 643, LEAGUE, "black" }, { 644, LEAGUE, "white" } }
-- a Leader's trainer class -> their Badge ; the Elite Four's -> their turn
local LEADER = { [10] = 1, [11] = 1, [12] = 1, [19] = 2, [20] = 3, [21] = 4, [22] = 5, [23] = 6, [54] = 7, [55] = 8, [56] = 8 }
local ELITE = { [78] = 1, [80] = 2, [79] = 3, [81] = 4 }
-- (Striaton's Leader is the one whose type beats the first partner's ; Opelucid's by the game)
local TRIO = { [10] = 495, [12] = 498, [11] = 501 }
local ONLY = { [56] = "black", [55] = "white" }
-- (the stone a game doesn't hand over ; the Dragon Skull is a beat, and handed back)
local NOT = { black = { [617] = true, [579] = true }, white = { [616] = true, [579] = true } }
-- (what's given away again, or shares its first flag: the marks of their own)
local MARK = { [616] = { 0x4092, 7 }, [617] = { 0x4092, 7 }, [623] = { 318 }, [624] = { 763 }, [625] = { 319 } }
local PEOPLE_ORDER = { tutor = 1, relearner = 2, deleter = 3, nameRater = 4, daycare = 5, fossil = 6, trade = 7 }
local PERSON = { [2225] = "nameRater", [2260] = "deleter", [2261] = "relearner", [2280] = "tutor", [2281] = "tutor", [2282] = "tutor",
                 [10280] = "fossil" }
for id = 2200, 2224 do PERSON[id] = "daycare" end
local CENTER = 211                     -- (the area every Pokemon Center is made in)
local COUNTER, OWN = 10110, 255        -- (the clerks' shared script ; the Mart's own list, by the Badges)
local LISTS = 20                       -- (the counters' lists ; past them Battle Points and Black City's daily goods)
local ARG, COUNT = 0x8000, 0x8001
local SET, PUT, CALL, FLAG, STOP, FREE = 0x28, 0x2a, 0x1c, 0x23, 2, 0x2f
local PAY, TRADE, BATTLE = 0xfa, 0x1be, 0x85
local GIVE0, GIVE1 = 2800, 2819        -- (the shared scripts that hand an item over)
local SOLD = { [2801] = true, [2802] = true }
local BALL, BALLS = 7000, 7305         -- (an item lying there: its script's number)
local LAST = 626                       -- (the game's own items)

-- what a stock is, by the items' own numbers, in the words shop_kind.lua reads
local function word(n)
  if n <= 16 or n >= 492 and n <= 500 or n == 576 then return "POKE_BALL" elseif n <= 44 or n == 591 then return "POTION"
  elseif n >= 45 and n <= 53 then return "PROTEIN" elseif n >= 55 and n <= 62 then return "X_ATTACK"
  elseif n >= 80 and n <= 85 or n >= 107 and n <= 109 then return "SUN_STONE" elseif n >= 137 and n <= 148 then return "GRASS_MAIL"
  elseif n >= 328 and n <= 425 or n >= 618 and n <= 620 then return "TM_" end
  return "OTHER"
end

return function(H, Gd, deps)
  local Ob = {}
  local T, engine = deps.T, H.engine
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end
  local function clock() return love and love.timer and love.timer.getTime() or os.clock() end
  local function version()
    local g = H.game()
    return g and (g.version or g.cart and g.cart.version) == "white" and "white" or "black"
  end

  local index, indexOf, job, slice = nil, nil, nil, { start = 0, budget = 0.003 }
  local function breathe()
    if job and coroutine.running() == job and not slice.sync and clock() - slice.start > slice.budget then coroutine.yield() end
  end

  local function build(cart)
    local Field, Binary, Shops = engine("src.core.game5.Field"), engine("src.import.gen5.Binary"), engine("src.core.game5.script.Shops")
    local Rewards = engine("src.core.game5.script.Rewards")
    if not (Field and Binary) then return nil end
    local F = Field.new(cart)
    local sections, bySec, mine = deps.sections() or {}, {}, version()
    local function zone(id) return F:zone(F:mapName(id)) end

    -- a zone's place: its own, else the one it belongs to, else the nearest through its doors
    local placed = {}
    local function placeOf(id)
      if placed[id] ~= nil then return placed[id] or nil end
      local open, seen, at, got = { id }, { [id] = true }, 1, nil
      while open[at] and at < 40 and not got do
        local n = open[at]
        at = at + 1
        local z = n < F.zoneCount and zone(n)
        if sections[n] then got = n
        elseif z and sections[z.parent] then got = z.parent
        elseif z then
          for i = 0, z.warpCount - 1 do
            local to = z.warps[i] and z.warps[i].zone
            if to and to < F.zoneCount and not seen[to] then
              seen[to] = true
              open[#open + 1] = to
            end
          end
        end
      end
      placed[id] = got and "u" .. got or false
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
    -- (once for each: true the first time)
    local function first(b, key)
      if b.seen[key] then return false end
      b.seen[key] = true
      return true
    end
    local function addPerson(b, kind, mark)
      if first(b, "p" .. kind) then b.people[#b.people + 1] = { kind = kind, mark = mark } end
    end
    local function addShop(b, key, e) if first(b, "s" .. key) then b.shops[#b.shops + 1] = e end end

    local r
    -- the first lasting mark a script leaves from here to its end: { flag } or { variable, value }
    local function markAfter(p, far)
      for q = p, math.min(p + far, r.size - 6) do
        local w, a = r.u16(q), r.u16(q + 2)
        if w == STOP and q > 1 and r.u16(q - 2) == FREE then return nil end
        if w == FLAG and a >= 100 and a < 3000 then return { a } end
        if (w == SET or w == PUT) and a >= 0x4060 and a < 0x4100 and r.u16(q + 4) > 0 and r.u16(q + 4) < 32 then return { a, r.u16(q + 4) } end
      end
      return nil
    end

    for id = 0, F.zoneCount - 1 do
      breathe()
      local z = zone(id)
      local sec = z and placeOf(id)
      local ok, got = pcall(function() return Binary.reader(cart:member("a/0/5/7", z.script)) end)
      if sec and ok then
        r = got
        local b, pays, sold = bucket(sec), false, {}
        for _, a in ipairs(z.list or {}) do
          if PERSON[a.script] then addPerson(b, PERSON[a.script])
          elseif Rewards and a.script >= BALL and a.script <= BALLS then
            -- (lying there: gone by its own flag)
            local okH, n = pcall(Rewards.holds, cart, a.script)
            local it = okH and Gd.item(Gd.key(n))
            if it and it.kept and (not it.move or it.hm) and first(b, "k" .. n) then b.key[#b.key + 1] = { item = n, mark = { a.flag } } end
          end
        end
        for p = 0, r.size - 8 do
          local w, a = r.u16(p), r.u16(p + 2)
          if (w == SET or w == PUT) and a == ARG and p + 16 <= r.size and r.u16(p + 8) == COUNT then
            local n = r.u16(p + 4)
            local it = n > 0 and n <= LAST and not NOT[mine][n] and Gd.item(Gd.key(n)) or nil
            if it then
              for q = p + 12, math.min(p + 60, r.size - 4) do
                local e = r.u16(q + 2)
                if r.u16(q) == CALL and e >= GIVE0 and e <= GIVE1 then
                  if it.kept and (not it.move or it.hm) then
                    if first(b, "k" .. n) then b.key[#b.key + 1] = { item = n, mark = MARK[n] or markAfter(q, 400) } end
                  elseif SOLD[e] and not sold[n] then sold[#sold + 1], sold[n] = n, true end
                  break
                end
              end
            end
          elseif w == CALL and PERSON[a] then addPerson(b, PERSON[a])
          elseif w == CALL and a == COUNTER and p >= 12 and r.u16(p - 10) == ARG then
            local n = r.u16(p - 8)
            if n == OWN then addShop(b, "mart", { mart = true })
            elseif n < LISTS and Shops then
              local okS, offer = pcall(Shops.offer, { cart = cart, player = { badges = {} } }, n)
              local list = {}
              for _, m in ipairs(okS and offer.items or {}) do if m <= LAST then list[#list + 1] = word(m) end end
              local cat = #list > 0 and deps.shopKind and deps.shopKind.of(list) or nil
              -- (a Mart's second clerk with nothing of a kind isn't a shop of its own)
              if cat and not (z.area == CENTER and cat == "map.obj.cat.trainer") then addShop(b, cat, { cat = cat }) end
            end
          elseif w == PAY and a > 0 and (a < 10000 or a >= ARG and a < ARG + 64) then pays = true
          elseif w == TRADE and (a < 20 or a >= ARG and a < ARG + 64) and r.u16(p + 4) >= ARG and r.u16(p + 4) < ARG + 64 then
            addPerson(b, "trade", markAfter(p + 6, 200))
          elseif w == BATTLE and a > 0 and a < 616 and r.u16(p + 4) < 616 and r.u16(p + 6) <= 1 then
            local okT, class = pcall(function() return cart:member("a/0/9/2", a):byte(2) end)
            local badge, turn = okT and LEADER[class], okT and ELITE[class]
            if (badge or turn) and not (ONLY[class] and ONLY[class] ~= mine) and first(b, "t" .. class) then
              b.gym[#b.gym + 1] = { who = a, badge = badge or nil, rank = turn or 0, starter = TRIO[class] }
            end
          end
        end
        if pays and #sold > 0 then addShop(b, "v" .. id, { sold = sold }) end
      end
    end
    for _, bt in ipairs(BEATS) do
      local sec = placeOf(bt[2])
      if sec then table.insert(bucket(sec).story, { beat = bt[1], mark = bt[3] and { bt[3], bt[4] } or nil }) end
    end
    for _, l in ipairs(LEGENDS) do
      local sec = (l[3] == nil or l[3] == mine) and placeOf(l[2])
      if sec then table.insert(bucket(sec).story, { species = l[1] }) end
    end
    for _, b in pairs(bySec) do
      table.sort(b.gym, function(a, c)
        if a.rank ~= c.rank then return a.rank < c.rank end
        return a.who < c.who
      end)
      table.sort(b.people, function(a, c) return PEOPLE_ORDER[a.kind] < PEOPLE_ORDER[c.kind] end)
      -- (the Mart first)
      for i, e in ipairs(b.shops) do e.i = e.mart and 0 or i end
      table.sort(b.shops, function(a, c) return a.i < c.i end)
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
    if not m then return false end
    if m[2] then return type(s.vars) == "table" and (tonumber(s.vars[m[1]]) or 0) >= m[2] end
    return type(s.flags) == "table" and s.flags[m[1]] == true
  end
  local function has(s, n)
    local I = Gd.inventory()
    local ok, count = pcall(I and I.count, s, n)
    return ok and (tonumber(count) or 0) > 0
  end
  local function champion(s)
    local after = type(s.services) == "table" and s.services.postgame
    return type(after) == "table" and type(after.hallOfFame) == "table" and #after.hallOfFame > 0
  end
  local function caught(s, sp) return type(s.caught) == "table" and s.caught[tostring(sp)] == true end

  local function shopLabel(e)
    if e.mart then return T("map.obj.shop.mart") end
    local what = e.cat and T(e.cat)
    if e.sold then
      local list = {}
      for i, n in ipairs(e.sold) do list[i] = Gd.itemName(Gd.key(n)) end
      what = table.concat(list, ", ")
    end
    return T.f("map.obj.shop.vendor", what)
  end

  function Ob.at(place, s, spoilers)
    begin()
    local b = index and index[place]
    if not b or type(s) ~= "table" then return nil end
    local out = {}
    for _, e in ipairs(b.story) do
      local done
      if e.species then done = caught(s, e.species) elseif e.mark then done = marked(s, e.mark) else done = champion(s) end
      local label = e.species and T.f("map.obj.story.catch", Gd.speciesName(e.species) or "?") or T("map.obj.story." .. e.beat)
      out[#out + 1] = { kind = "story", label = label, done = done, hidden = not done and not spoilers }
    end
    for _, e in ipairs(b.gym) do
      if not e.starter or e.starter == (tonumber(s.starter) or 495) then
        local done
        if e.badge then done = type(s.badges) == "table" and s.badges[e.badge] == true else done = champion(s) end
        out[#out + 1] = { kind = "gym", label = T.f(e.badge and "map.obj.gym" or "map.obj.elite", Gd.text(190, e.who) or "?"), done = done }
      end
    end
    -- (two of a name, one for each hero: one row)
    local named = {}
    for _, e in ipairs(b.key) do
      local label, done = Gd.itemName(Gd.key(e.item)), has(s, e.item) or marked(s, e.mark)
      if named[label] then named[label].done = named[label].done or done
      else
        named[label] = { kind = "key", label = label, done = done }
        out[#out + 1] = named[label]
      end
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
