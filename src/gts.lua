-- The GTS app's model: the Global Trade Station and Wonder Trade, with trainers from around the world
-- (made up: names, home regions, IDs). Their Pokémon come with their own Original Trainer, so the
-- game treats them as traded, as a real trade would (more EXP; a high level may not obey yet).
--
-- Wonder Trade: one of yours goes, a stranger's comes back at once (any tier, legends rarely).
-- GTS: post one of yours asking for a species and level; a stranger answers in real time when the
-- ask is fair (never when it's absurd); collect it when it's traded. Or browse the strangers' own
-- listings (ten each half hour, from the save's seed, each a fair trade) and give them what they ask.
-- Kept in the save (mod.save "gts"): the deposit (the Pokémon itself while it's posted), the
-- half hour's listings and those already traded, the last trades.
--
--   Gx = gts(engine, deps)  deps: save (mod.save), now() -> epoch seconds, rng(n) -> 1..n,
--                           seed(s), pools() / tierOf(sp) / minLevel(sp) (R-Bay's), frlg() -> bool,
--                           bx (src/boxes.lua), notify(kind, { name, sp, who }) ("gts": a
--                           deposit traded), shinyPersonality(tid, sid, lo, k) (R-Bay's), origin (src/origin.lua:
--                           where a stranger's Pokémon is from, on Gen 3) ;
--                           port (the Game Boy games: src/gb/port.lua -- their Pokémon, the trades)
--   Gx.REGIONS, Gx.LEVELS (request ranges)
--   Gx.canSend(s, addr) -> true | false, reason        addr: Bx.addr(...)
--   Gx.candidates(s, page, filter) -> { addr ... }      (page 0 or nil: the party; 1..: that box alone)
--   Gx.wonder(s, addr) -> true, recv, stranger | false, reason
--   Gx.deposit(s, addr, species, levels, now) / Gx.withdraw(s) / Gx.settle(s, now) / Gx.collect(s)
--   Gx.takeOut(s, addr) -> mon | nil   the Pokémon lifted out of the party or its box (the GTS deposit's way; the
--       Casino's Cage holds a pawn so) ; Gx.place(s, mon) -> "party" | "pc" | nil (no room)
--   Gx.posted() -> the deposit { mon, species, levels, at, matchAt, received, stranger } | nil
--   Gx.offers(s, now) -> the strangers' listings ; Gx.matching(s, L) -> { addr } ; Gx.accept(s, L, addr)
--   Gx.evolveTarget(s, mon) -> species | nil (a trade evolution) ; Gx.name(sp) ; Gx.types(sp) -> t1, t2 ; Gx.seenSpecies(s)
--   Gx.waiting() -> 1 while a traded deposit waits to be collected
--   reasons: "last" | "egg" | "national" | "mail" | "invalid" | "gone" | "busy" | "traded" |
--       "no_room" | "wrong" (lang/*.lua "reason.gts.<reason>")

local floor, max, min = math.floor, math.max, math.min
local M31 = 2147483647

local REGIONS = { "kanto", "johto", "hoenn", "sinnoh", "unova", "kalos", "alola", "galar", "paldea" }
-- the strangers: a name (seven letters at most, as the game keeps them), a home region, M / F
local STRANGERS = {
  { "Yuki", 2, 1 }, { "Pierre", 6, 0 }, { "Hans", 8, 0 }, { "Lucia", 9, 1 }, { "Giulia", 6, 1 }, { "Mateus", 9, 0 },
  { "Jin", 2, 0 }, { "Amara", 7, 1 }, { "Sven", 4, 0 }, { "Noor", 3, 1 }, { "Kofi", 5, 0 }, { "Mei", 1, 1 },
  { "Ravi", 3, 0 }, { "Ines", 9, 1 }, { "Tomas", 4, 0 }, { "Aiko", 1, 1 }, { "Liam", 5, 0 }, { "Sofia", 6, 1 },
  { "Diego", 7, 0 }, { "Elena", 8, 1 }, { "Kenji", 2, 0 }, { "Maya", 3, 1 }, { "Omar", 5, 0 }, { "Zara", 8, 1 },
  { "Felix", 4, 0 }, { "Nina", 6, 1 }, { "Arjun", 7, 0 }, { "Lea", 6, 1 }, { "Hugo", 8, 0 }, { "Yara", 9, 1 },
  { "Ivan", 4, 0 }, { "Rin", 1, 1 }, { "Theo", 5, 0 }, { "Ada", 7, 1 }, { "Kai", 3, 0 }, { "Luna", 2, 1 },
  { "Mila", 5, 1 }, { "Oscar", 8, 0 }, { "Pia", 4, 1 }, { "Sami", 7, 0 },
}
-- what a stranger's Pokémon might hold (a quarter of the time)
local HELD = { 139, 142, 141, 13, 68, 110, 94, 95, 96, 97, 98 }
-- Wonder Trade's tiers (weights of 1000)
local WEIGHTS = { { "common", 450 }, { "uncommon", 300 }, { "rare", 150 }, { "prized", 80 }, { "legendary", 15 }, { "mythical", 5 } }
local RANK = { common = 1, uncommon = 2, rare = 3, prized = 4, legendary = 5, mythical = 6 }
local TIERS = { "common", "uncommon", "rare", "prized", "legendary", "mythical" }
-- the level ranges a request may ask for (1: any)
local LEVELS = { { 1, 100 }, { 1, 10 }, { 11, 20 }, { 21, 30 }, { 31, 40 }, { 41, 50 }, { 51, 60 }, { 61, 70 },
                 { 71, 80 }, { 81, 90 }, { 91, 100 } }
local OFFERS, WINDOW = 10, 1800
local KEEP = 20

-- the listings' dice (Park-Miller on a table)
local function nextRand(st)
  st.x = (st.x * 48271) % M31
  return st.x
end

return function(engine, deps)
  deps = deps or {}
  -- (a stranger's Pokémon is shiny one time in SHINY: Wonder Trade, a deposit's answer, a listing)
  local Or = deps.origin
  local Gx = { REGIONS = REGIONS, LEVELS = LEVELS, STRANGERS = STRANGERS, store = deps.save,
               now = deps.now or os.time, rng = deps.rng, SHINY = 10 }

  local function P() return engine("src.core.game3.pokemon") end
  local function Trade() return engine("src.core.game3.scripting.natives_trade") end
  local function Storage() return engine("src.core.game3.storage") end
  local Bx = deps.bx

  local function roll(n)
    if Gx.rng then return Gx.rng(n) end
    local R = love and love.math and love.math.random
    return R and R(1, n) or math.random(1, n)
  end

  -- ------- the kept part

  local loose
  local function data()
    local store = Gx.store
    local d = store and store:get("gts") or loose
    if type(d) ~= "table" then
      d = { log = {}, done = {} }
      if store then store:set("gts", d) else loose = d end
    end
    d.log, d.done = d.log or {}, d.done or {}
    return d
  end
  local function save(d) if Gx.store then Gx.store:set("gts", d) end end
  function Gx.posted() return data().deposit end
  function Gx.log() return data().log end
  function Gx.waiting()
    local dep = data().deposit
    return dep and dep.received and 1 or 0
  end
  local function logTrade(d, kind, sent, recv, stranger)
    table.insert(d.log, 1, { kind = kind, sp = tonumber(recv.species or recv.speciesId), level = recv.level,
                             sent = sent and tonumber(sent.species or sent.speciesId) or nil, who = stranger and stranger[1],
                             region = stranger and stranger[2] })
    while #d.log > KEEP do d.log[#d.log] = nil end
  end

  -- ------- the rules: what may go, what may come

  local Port = deps.port
  -- (a Pokémon's species: Gen 3's number; the Game Boy games' string id)
  local function spOf(mon)
    if not mon then return nil end
    if Port then return mon.species or mon.id end
    return tonumber(mon.species or mon.speciesId or mon.id)
  end
  local function isEgg(mon)
    if Port then return Port.isEgg(mon) end
    local Pk = P()
    local ok, egg = pcall(Pk and Pk.isEgg or error, mon)
    return ok and egg == true or (mon and (mon.isEgg or mon.egg)) and true or false
  end
  local function hasMail(mon)
    if Port then return Port.hasMail(mon) end
    local Mail = engine("src.core.game3.mail")
    local ok, has = pcall(Mail and Mail.monHasMail or error, mon)
    return ok and has == true
  end
  local function national(s)
    local Dex = engine("src.core.game3.pokedex_data")
    local ok, yes = pcall(Dex and Dex.isNationalUnlocked or error, s, s and s.dex)
    return ok and yes == true
  end
  -- (FireRed / LeafGreen without the National Dex trade only Kanto's 151, both ways)
  function Gx.allowed(s, sp)
    if Port then return true end
    if not (deps.frlg and deps.frlg()) or national(s) then return true end
    local Pk = P()
    local ok, nat = pcall(Pk and Pk.national or error, sp)
    return ok and nat and nat <= 151 or false
  end
  local STANDIN = { species = 1, hp = 1 }
  local CODES = { [1] = "last", [2] = "national", [3] = "egg", [4] = "invalid", [5] = "egg" }
  function Gx.canSend(s, addr)
    local mon = Bx.get(s, addr)
    if not mon then return false, "gone" end
    if isEgg(mon) then return false, "egg" end
    if hasMail(mon) then return false, "mail" end
    local Tr = Trade()
    local party, idx = { mon, STANDIN }, 0
    if addr.loc == "party" then
      party, idx = Bx.party(s), addr.slot - 1
      -- (and a Pokémon that can still battle stays)
      local other = false
      for i, m in ipairs(party) do
        if i ~= addr.slot and m and not isEgg(m) and (tonumber(m.hp) or 1) > 0 then other = true end
      end
      if not other then return false, "last" end
    end
    if Tr and Tr.canTradeSelectedMon and not Port then
      local frlg = deps.frlg and deps.frlg()
      local ok, code = pcall(Tr.canTradeSelectedMon, party, idx, { session = s, nationalDex = (not frlg) or nil })
      if ok and code and code ~= 0 then return false, CODES[code] or "invalid" end
    end
    return true
  end
  -- the party (b 0 or nil) or box b: the Pokémon there (filter(addr, mon) -> keep?)
  function Gx.candidates(s, b, filter)
    local out = {}
    if not b or b == 0 then
      for i = 1, 6 do
        local addr = Bx.addr("party", i)
        local mon = Bx.get(s, addr)
        if mon and (not filter or filter(addr, mon)) then out[#out + 1] = addr end
      end
    else
      for i = 1, Bx.SLOTS do
        local addr = Bx.addr("box", i, b)
        local mon = Bx.get(s, addr)
        if mon and (not filter or filter(addr, mon)) then out[#out + 1] = addr end
      end
    end
    return out
  end

  -- ------- a stranger and their Pokémon

  local function playerPacked(s)
    return (tonumber(s and (s.trainerId or s.id or s.playerId)) or 0) % 65536 + (tonumber(s and s.secretId) or 0) % 65536 * 65536
  end
  local function stranger(s)
    local who = STRANGERS[roll(#STRANGERS)]
    local id
    repeat id = (roll(65535) - 1) + (roll(65535) - 1) * 65536 until id ~= playerPacked(s)
    return who, id
  end
  local function levelOf(level, sp)
    local lo = deps.minLevel and deps.minLevel(sp) or 0
    return max(2, min(100, max(level, lo)))
  end
  -- the stranger's Pokémon: made on a scratch session (the real party and Pokédex untouched), then
  -- theirs: name, ID, gender, met in a trade, perhaps holding something
  -- (shiny: a personality shiny for the stranger's IDs, the game's own test)
  function Gx.make(s, sp, level, who, id, shiny)
    if Port then
      local mon = Port.make(sp, level, { ot = who[1], otId = id % 65536, shiny = shiny, traded = true })
      if mon and (Port.gen == 2 or Port.gen >= 4) and roll(4) == 1 then
        local item = Port.item(HELD[roll(#HELD)])
        if item and deps.hasItem and deps.hasItem(item) then mon.item = Port.heldId and Port.heldId(item) or item end
      end
      return mon
    end
    local Party, Pk = engine("src.core.game3.party"), P()
    if not (Party and Pk) then return nil end
    local tid, sid = id % 65536, floor(id / 65536)
    local scratch = { party = {}, name = who[1], trainerId = tid, secretId = sid,
                      dex = { seen = {}, owned = {}, caught = {} }, gender = who[3] }
    local opts = nil
    -- (its origin: the personality that goes with it; an event's was never shiny)
    local seed, pid
    if Or then
      shiny = shiny and Or.canShine(sp)
      if Or.fixed(sp) then seed = Or.draw(sp, roll(2147483646), 1, tid, sid, shiny) end
      pid = Or.personality(sp, seed, tid, sid, shiny)
    end
    if pid then
      opts = { fixedPersonality = pid }
    elseif shiny and deps.shinyPersonality then
      opts = { fixedPersonality = deps.shinyPersonality(tid, sid, roll(65536) - 1, roll(8) - 1) }
    end
    local ok, given, _, mon = pcall(Party.giveMon, scratch, sp, level, nil, opts)
    if not (ok and given and type(mon) == "table") then return nil end
    mon.ot, mon.otName, mon.otId, mon.otSecretId, mon.otGender = who[1], who[1], tid, sid, who[3]
    mon.metLocation = 0xFE
    mon.language = 2
    if Or then
      -- (Ruby and Sapphire gave out only some trainer IDs; Emerald any)
      if mon.metGame == 1 or mon.metGame == 2 then mon.metGame = 3 end
      Or.stamp(mon, seed, true)
    end
    if roll(4) == 1 then
      local item = HELD[roll(#HELD)]
      local I = engine("src.core.game3.items_data")
      local okI, info = pcall(I and I.info or error, item)
      if okI and info and info.name then mon.item, mon.heldItem = item, item end
    end
    mon.hp = nil
    pcall(Pk.applyStats, mon)
    mon.hp = mon.maxHp
    return mon
  end

  -- one Pokémon of the player's out, another in, where it was: the party's slot (the game's own
  -- trade swap: mail, friendship, the Pokédex) or the box's cell (healed, the Pokédex too)
  function Gx.swap(s, addr, recv, who)
    if Port then
      local list = addr.loc == "party" and Bx.party(s) or Bx.boxMons(s, addr.boxId)
      local sent = list and list[addr.slot]
      if not sent then return nil end
      list[addr.slot] = recv
      if Bx.forget then Bx.forget(sent) end
      Port.mark(s, recv.species)
      return sent
    end
    local Tr = Trade()
    local sent
    if addr.loc == "party" then
      local ok, got = pcall(Tr.tradeMons, s, addr.slot - 1, recv)
      sent = ok and got or nil
    else
      local St = Storage()
      local box = St and St.ensure(s).boxes[addr.boxId]
      sent = box and box.mons[addr.slot]
      if sent then
        box.mons[addr.slot] = recv
        recv.friendship, recv.happiness = 70, 70
        recv.status = nil
        local sp = tonumber(recv.species or recv.speciesId)
        s.dex = s.dex or { seen = {}, owned = {}, caught = {} }
        s.dex.seen = s.dex.seen or {}
        if sp then
          s.dex.seen[sp] = true
          local Dex = engine("src.core.game3.dex")
          pcall(Dex and Dex.handleSetPokedexFlag or error, s.dex, sp, true, recv.personality)
        end
      end
    end
    if sent and Tr and Tr.noteLinkTrade then pcall(Tr.noteLinkTrade, s, sent, recv, who and who[1]) end
    return sent
  end

  -- a species of a tier, one the player may receive
  local function pickSpecies(s, tier)
    local pools = deps.pools and deps.pools() or {}
    local pool = pools[tier] or {}
    for _ = 1, 24 do
      local e = pool[roll(max(1, #pool))]
      if e and Gx.allowed(s, e.sp) then return e.sp end
    end
    local common = pools.common or {}
    for _ = 1, 48 do
      local e = common[roll(max(1, #common))]
      if e and Gx.allowed(s, e.sp) then return e.sp end
    end
    return nil
  end
  local function pickTier()
    local r = roll(1000)
    for _, w in ipairs(WEIGHTS) do
      r = r - w[2]
      if r <= 0 then return w[1] end
    end
    return "common"
  end
  Gx.pickTier = pickTier

  -- ------- Wonder Trade

  function Gx.wonder(s, addr)
    local ok, why = Gx.canSend(s, addr)
    if not ok then return false, why end
    local mine = Bx.get(s, addr)
    local tier = pickTier()
    local sp = pickSpecies(s, tier)
    if not sp then return false, "invalid" end
    local who, id = stranger(s)
    local level = levelOf((tonumber(mine.level) or 5) + roll(11) - 6, sp)
    local recv = Gx.make(s, sp, level, who, id, roll(Gx.SHINY) == 1)
    if not recv then return false, "invalid" end
    local sent = Gx.swap(s, addr, recv, who)
    if not sent then return false, "gone" end
    local d = data()
    logTrade(d, "wonder", sent, recv, who)
    save(d)
    return true, recv, who, deps.tierOf and deps.tierOf(sp) or "common", sent
  end

  -- ------- the GTS: your deposit

  -- a Pokémon lifted out of the party or its box, kept by the caller (the deposit; the Cage's pawns)
  function Gx.takeOut(s, addr)
    local okT, mon
    if Port then
      local held = Bx.take(s, { addr })
      okT, mon = held ~= nil, held and held.mons[1]
    else
      local St = Storage()
      okT, mon = pcall(St.pickUpMon, s, addr.loc, addr.slot, addr.boxId)
    end
    if not (okT and type(mon) == "table") then return nil end
    return mon
  end

  local function tierRank(sp) return RANK[deps.tierOf and deps.tierOf(sp) or "uncommon"] or 2 end
  function Gx.deposit(s, addr, species, levels, now)
    now = now or Gx.now()
    local d = data()
    if d.deposit then return false, "busy" end
    local ok, why = Gx.canSend(s, addr)
    if not ok then return false, why end
    local mon = Gx.takeOut(s, addr)
    if not mon then return false, "gone" end
    -- (how fair the ask is: a rarer species, a higher level, take longer; an absurd one never comes. The level: the
    -- range's least, or the least the species is found at; a step for each ten past the first ten above yours)
    local range = LEVELS[levels] or LEVELS[1]
    local fair = tierRank(species) - tierRank(spOf(mon))
    local above = max(range[1], deps.minLevel and deps.minLevel(species) or 0) - (tonumber(mon.level) or 1)
    if above > 10 then fair = max(0, fair) + math.ceil((above - 10) / 10) end
    local matchAt = false
    if fair <= 0 then matchAt = now + 300 + roll(3300)
    elseif fair == 1 then matchAt = now + 3600 + roll(10800)
    elseif fair == 2 then matchAt = roll(10) <= 3 and (now + roll(21600)) or false end
    d.deposit = { mon = mon, species = species, levels = levels, at = now, matchAt = matchAt }
    -- (the first time: a cartridge save, .sav, has no place for it)
    if not d.told and deps.notify then
      d.told = true
      pcall(deps.notify, "keepGts", {})
    end
    save(d)
    return true
  end
  -- a Pokémon to the player: the party, else the PC -> "party" | "pc" | nil
  local function place(s, mon)
    if Port then return Port.give(s, mon) end
    local party = Bx.party(s)
    if #party < 6 then
      party[#party + 1] = mon
      return "party"
    end
    local St = Storage()
    local ok, sent = pcall(St.sendMonToPC, s, mon)
    return ok and sent and "pc" or nil
  end
  Gx.place = place
  function Gx.withdraw(s)
    local d = data()
    local dep = d.deposit
    if not dep then return false, "gone" end
    if dep.received then return false, "traded" end
    local where = place(s, dep.mon)
    if not where then return false, "no_room" end
    d.deposit = nil
    save(d)
    return true, dep.mon, where
  end
  function Gx.settle(s, now)
    now = now or Gx.now()
    local d = data()
    local dep = d.deposit
    if not (s and dep) or dep.received or not dep.matchAt or now < dep.matchAt then return false end
    local range = LEVELS[dep.levels] or LEVELS[1]
    local base = dep.levels == 1 and ((tonumber(dep.mon.level) or 5) + roll(11) - 6) or (range[1] + roll(range[2] - range[1] + 1) - 1)
    local who, id = stranger(s)
    local recv = Gx.make(s, dep.species, levelOf(base, dep.species), who, id, roll(Gx.SHINY) == 1)
    if not recv then return false end
    dep.received, dep.stranger = recv, { who[1], who[2], who[3] }
    save(d)
    if deps.notify then
      local sp = spOf(recv)
      pcall(deps.notify, "gts", { name = Gx.name(sp), sp = sp, who = who[1] })
    end
    return true
  end
  function Gx.collect(s)
    local d = data()
    local dep = d.deposit
    if not (dep and dep.received) then return false, "gone" end
    local recv = dep.received
    local where = place(s, recv)
    if not where then return false, "no_room" end
    recv.friendship, recv.happiness = 70, 70
    local sp = not Port and tonumber(recv.species or recv.speciesId) or nil
    if Port then Port.mark(s, recv.species) else
      s.dex = s.dex or { seen = {}, owned = {}, caught = {} }
      s.dex.seen = s.dex.seen or {}
    end
    if sp then
      s.dex.seen[sp] = true
      local Dex = engine("src.core.game3.dex")
      pcall(Dex and Dex.handleSetPokedexFlag or error, s.dex, sp, true, recv.personality)
    end
    local Tr = not Port and Trade() or nil
    if Tr and Tr.noteLinkTrade then pcall(Tr.noteLinkTrade, s, dep.mon, recv, dep.stranger[1]) end
    logTrade(d, "gts", dep.mon, recv, dep.stranger)
    d.deposit = nil
    save(d)
    return true, recv, dep.stranger, where
  end

  -- ------- the GTS: the strangers' listings

  -- (a level's request range: ten levels wide, never "any")
  local function bandOf(level) return floor((max(1, min(100, level)) - 1) / 10) + 2 end
  local function minOf(sp) return deps.minLevel and deps.minLevel(sp) or 0 end
  -- the species the player has (the party and every box), each at its highest level: asked for by some listings;
  -- and the party's highest level
  local function owned(s)
    local at, out, top = {}, {}, 5
    local function add(mon)
      if not mon or isEgg(mon) then return 0 end
      local sp, lv = spOf(mon), tonumber(mon.level) or 1
      if sp and Gx.allowed(s, sp) then
        if not at[sp] then
          at[sp] = { sp = sp, level = lv }
          out[#out + 1] = at[sp]
        elseif lv > at[sp].level then at[sp].level = lv end
      end
      return lv
    end
    for _, m in ipairs(Bx.party(s)) do top = max(top, add(m)) end
    for b = 1, Bx.BOXES do for i = 1, Bx.SLOTS do add(Bx.get(s, Bx.addr("box", i, b))) end end
    table.sort(out, function(x, y) return tostring(x.sp) < tostring(y.sp) end)
    return out, top
  end
  local cache = { key = nil, list = nil }
  local dice = { x = 1 }
  local function droll(n) return nextRand(dice) % n + 1 end
  -- a species a listing offers: found at a level near `near`, its tier's rank from lo to hi -> sp | nil
  local function offered(s, near, lo, hi)
    for _ = 1, 24 do
      local sp = pickSpecies(s, pickTier())
      local rank = sp and tierRank(sp) or 0
      if sp and rank >= lo and rank <= hi and minOf(sp) <= near + 8 then return sp end
    end
    return nil
  end
  -- one listing, a fair trade both ways: what's asked for is within the offer's own ten levels (any level only
  -- when the offer is Lv. 10 or less) and as rare as it, one tier less a quarter of the time
  local function listing(s, have, top)
    local L = { who = droll(#STRANGERS) }
    local slack = droll(4) == 1 and 1 or 0
    if #have > 0 and droll(10) <= 4 then
      -- (for one the player has: offered at its level)
      local mine = have[droll(#have)]
      local rank = tierRank(mine.sp)
      local sp = offered(s, mine.level, max(1, rank - 1), rank + slack)
      if sp and sp ~= mine.sp then
        local band = bandOf(mine.level)
        local lv = levelOf(mine.level + droll(7) - 4, sp)
        lv = max(LEVELS[band][1], min(LEVELS[band][2], lv))
        if lv >= minOf(sp) then L.sp, L.ask, L.level = sp, mine.sp, max(2, lv) end
      end
    end
    if not L.sp then
      -- (else around the party's own strength)
      local near = max(3, top + 4 - droll(15))
      local sp = offered(s, near, 1, 6)
      if not sp then return nil end
      L.level = levelOf(near, sp)
      local want, last = tierRank(sp), LEVELS[bandOf(L.level)][2]
      for _ = 1, 12 do
        local ask = pickSpecies(s, TIERS[max(1, want - slack)])
        if ask and ask ~= sp and tierRank(ask) >= want - slack and minOf(ask) <= last then
          L.sp, L.ask = sp, ask
          break
        end
      end
      if not L.sp then return nil end
    end
    L.levels = bandOf(L.level)
    if L.level <= 10 and droll(3) > 1 then L.levels = 1 end
    -- (the dice rolled either way; Red / Blue / Yellow have no Shinies)
    local sh = droll(Gx.SHINY) == 1
    L.shiny = sh and not (Port and not Port.shinyOk) and not (Or and not Or.canShine(L.sp)) or false
    return L
  end
  local function known(list)
    for _, L in ipairs(list) do
      if not (STRANGERS[L.who] and LEVELS[L.levels] and deps.tierOf and deps.tierOf(L.sp) and deps.tierOf(L.ask)) then
        return false
      end
    end
    return true
  end
  -- (made once a half hour from the party and boxes as they are then, and kept in the save: a catch or a level
  -- gained doesn't change them)
  function Gx.offers(s, now)
    now = now or Gx.now()
    local wnd = floor(now / WINDOW)
    local seed = tonumber(deps.seed and deps.seed(s)) or 1
    local d = data()
    local key = seed .. ":" .. wnd
    if cache.key ~= key then
      local kept = type(d.offers) == "table" and d.offers.key == key and d.offers.list or nil
      if not (kept and known(kept)) then
        kept = {}
        local have, top = owned(s)
        dice.x = (seed * 7919 + wnd * 104729) % M31
        if dice.x == 0 then dice.x = 1 end
        for _ = 1, 3 do nextRand(dice) end
        local saved = Gx.rng
        Gx.rng = droll
        local ok, err = pcall(function()
          for _ = 1, OFFERS * 3 do
            if #kept >= OFFERS then break end
            kept[#kept + 1] = listing(s, have, top)
          end
        end)
        Gx.rng = saved
        if not ok then error(err, 0) end
        d.offers = { key = key, list = kept }
      end
      local list = {}
      for i, K in ipairs(kept) do
        local L = { key = wnd .. ":" .. i, who = STRANGERS[K.who], tier = deps.tierOf and deps.tierOf(K.sp) or "common",
                    sp = K.sp, level = K.level, ask = K.ask, levels = K.levels, shiny = K.shiny == true }
        if L.shiny then L.picMon = { species = L.sp, isShiny = true } end
        list[i] = L
      end
      cache.key, cache.list = key, list
      -- (listings of past windows forgotten)
      for k in pairs(d.done) do
        if tonumber(k:match("^(%d+):")) ~= wnd then d.done[k] = nil end
      end
      save(d)
    end
    for _, L in ipairs(cache.list) do
      L.done = d.done[L.key] == true
      L.canDo = not L.done and #Gx.matching(s, L) > 0
    end
    return cache.list
  end
  -- the player's Pokémon that answer a listing (the party, then every box)
  function Gx.matching(s, L)
    local out = {}
    local range = LEVELS[L.levels] or LEVELS[1]
    local function fits(addr, mon)
      if spOf(mon) ~= L.ask then return false end
      local lv = tonumber(mon.level) or 1
      if lv < range[1] or lv > range[2] then return false end
      return Gx.canSend(s, addr) == true
    end
    for _, addr in ipairs(Gx.candidates(s, nil, fits)) do out[#out + 1] = addr end
    for b = 1, Bx.BOXES do
      for i = 1, Bx.SLOTS do
        local addr = Bx.addr("box", i, b)
        local mon = Bx.get(s, addr)
        if mon and fits(addr, mon) then out[#out + 1] = addr end
      end
    end
    return out
  end
  function Gx.accept(s, L, addr)
    local d = data()
    if d.done[L.key] then return false, "gone" end
    local mon = Bx.get(s, addr)
    local range = LEVELS[L.levels] or LEVELS[1]
    if not mon or spOf(mon) ~= L.ask then return false, "wrong" end
    local lv = tonumber(mon.level) or 1
    if lv < range[1] or lv > range[2] then return false, "wrong" end
    local ok, why = Gx.canSend(s, addr)
    if not ok then return false, why end
    local _, id = stranger(s)
    local recv = Gx.make(s, L.sp, L.level, L.who, id, L.shiny)
    if not recv then return false, "invalid" end
    local sent = Gx.swap(s, addr, recv, L.who)
    if not sent then return false, "gone" end
    d.done[L.key] = true
    logTrade(d, "gts", sent, recv, L.who)
    save(d)
    return true, recv, L.who, sent
  end

  -- a species' name (kept), and the species the player has seen that may be asked for, by name
  local names = {}
  function Gx.name(sp)
    local n = names[sp]
    if n == nil and Port then
      n = Port.name(sp)
      names[sp] = n
    end
    if n == nil then
      local Pk = P()
      local ok, got = pcall(Pk and Pk.name or error, sp)
      n = ok and got and (deps and deps.titled or tostring)(got) or "?"
      names[sp] = n
    end
    return n
  end
  -- a species' types: their ids (the Gen 3 numbers the windows colour by), kept; nil when unknown
  local typeA, typeB = {}, {}
  function Gx.types(sp)
    if sp == nil then return nil, nil end
    local a = typeA[sp]
    if a == nil then
      local ok, t
      if Port then
        ok, t = pcall(Port.types or error, sp)
      else
        local Pk = P()
        ok, t = pcall(Pk and Pk.types or error, sp)
      end
      t = ok and type(t) == "table" and t or nil
      a = t and tonumber(t[1]) or false
      local b = a and tonumber(t[2]) or false
      typeA[sp], typeB[sp] = a, (b and b ~= a) and b or false
    end
    return a or nil, typeB[sp] or nil
  end
  function Gx.seenSpecies(s)
    local out = {}
    -- (HeartGold / SoulSilver keep theirs their own way)
    local seen = Port and Port.seen and Port.seen(s) or s and (Port and s.pokedex or s.dex) and (Port and s.pokedex or s.dex).seen or {}
    for sp, yes in pairs(seen) do
      if not Port then sp = tonumber(sp) end
      if yes and sp and Gx.allowed(s, sp) and Gx.name(sp) ~= "?" then out[#out + 1] = sp end
    end
    table.sort(out, function(a, b) return Gx.name(a) < Gx.name(b) end)
    return out
  end

  -- a trade evolution waiting for the Pokémon just received (Kadabra, a Machoke, an item's ...)
  function Gx.evolveTarget(s, mon)
    if Port then return Port.tradeTarget(mon) end
    local Evo = engine("src.core.game3.evolution")
    local ok, target = pcall(Evo and Evo.tradeTarget or error, mon, s)
    return ok and target or nil
  end

  -- evolved at once, no scene (the window closed before its reveal could show one)
  function Gx.evolveNow(s, mon, target)
    if not (mon and target) then return end
    if Port then return Port.evolve(s, mon, target) end
    local Evo = engine("src.core.game3.evolution")
    pcall(Evo and Evo.apply or error, mon, target, s, s and s.bag, "trade")
  end

  -- the game's evolution scene for it (headless: evolved at once), onDone after
  function Gx.openEvolution(s, mon, target, onDone)
    if Port then
      Port.evolve(s, mon, target)
      if onDone then onDone() end
      return false
    end
    local Scene = engine("src.ui.game3.evolution_scene")
    if Scene and Scene.start and love and love.graphics and love.graphics.newImage then
      local ok = pcall(Scene.start, mon, target, { canStop = false, session = s, via = "trade", onDone = onDone })
      if ok then return true end
    end
    local Evo = engine("src.core.game3.evolution")
    pcall(Evo and Evo.apply or error, mon, target, s, s and s.bag, "trade")
    if onDone then onDone() end
    return false
  end

  return Gx
end
