-- The Prize Vault's checks (run by tests/casino_test.lua: luajit mods/woob_os/tests/casino_test.lua <game> prizes).
-- The window (src/apps/casino_prizes.lua) over Volt Switch Slots' prizes (src/slots.lua): where the pad starts, the
-- pad along the wall and a page of it, a prize the tickets don't reach, one redeemed into the Bag (the counter
-- turning down, the plate saying where it went), a Pokémon, a limited one claimed twice, no room, Gholdengo (his
-- hello, a remark by what's under the pad, a tap on him), taps, the wheel, B, every body, the garbage, its sounds
-- and words.
-- CASINO_WORDS=<dir>: the new words (prizes.lua there) read as English by the mod too, until they're merged.
return function(H)
  local T, s, K = H.T, H.s, H.K
  local Sl = H.X._test.slots
  local Bag = require("src.core.game3.bag")
  local CELL, REDEEM, KEEPER = 5000, 5900, 5901
  T.check(Sl and Sl.prizes, "prizes: Volt Switch Slots' prizes are there")
  if not (Sl and Sl.prizes) then return end
  local en = H.en
  local tickets0 = Sl.tickets()
  -- (PRIZES_TELL=1 prints what was measured)
  local function tell(msg) if os.getenv("PRIZES_TELL") then print("  prizes: " .. msg) end end

  -- (the words still to be merged into lang/en.lua: the mod's own T reads them as English for this part, and the
  -- host kit counts its lines again)
  local unlend
  do
    local Tm = H.env.T
    local dir = os.getenv("CASINO_WORDS")
    local chunk = dir and loadfile(dir .. "/prizes.lua")
    local ok, extra = pcall(chunk or error)
    if ok and type(extra) == "table" and Tm and Tm.has and not Tm.has("host.prizes.hello.1") then
      local has0, f0, mt = Tm.has, Tm.f, getmetatable(Tm)
      local call0 = mt.__call
      local hs0 = H.env.casinoHs
      local added = {}
      for k, v in pairs(extra) do
        if en[k] == nil then en[k], added[#added + 1] = v, k end
      end
      Tm.has = function(k) return extra[k] ~= nil or has0(k) end
      Tm.f = function(k, ...)
        if extra[k] then return string.format(extra[k], ...) end
        return f0(k, ...)
      end
      mt.__call = function(self, k)
        local v = extra[k]
        if v then return v end
        return call0(self, k)
      end
      H.env.casinoHs = nil
      unlend = function()
        Tm.has, Tm.f, mt.__call = has0, f0, call0
        H.env.casinoHs = hs0
        for _, k in ipairs(added) do en[k] = nil end
      end
    end
  end
  local hasWords = H.env.T.has ~= nil and H.env.T.has("host.prizes.hello.1") and H.env.T.has("prizes.short")
  T.check(hasWords, "prizes: the Vault's words are in the mod's English (until they're merged: CASINO_WORDS=<their folder>)")
  local function variant(text, event)
    for n = 1, 12 do
      local w = en["host.prizes." .. event .. "." .. n]
      if not w then return false end
      if w == text then return true end
      -- (a line with the prize's name or a number in it)
      local pat = "^" .. w:gsub("%p", "%%%0"):gsub("%%%%s", ".+") .. "$"
      if type(text) == "string" and text:match(pat) then return true end
    end
    return false
  end

  local ok, err = pcall(function()
    -- ------- opening: Gholdengo's hello (a hop with it); the pad on the dearest prize the tickets reach
    Sl.setTickets(0)
    local W, sub = H.open("prizes")
    T.check(sub ~= nil and W.state.id == "prizes" and sub.look == H.env.ck.STAGE.prizes, "prizes: opens in the Casino, on its own stage")
    if not sub then return end
    local st = sub.state
    T.check(st.event == "hello" and (not hasWords or variant(st.say, "hello")), "prizes: Gholdengo says hello (" .. tostring(st.say) .. ")")
    H.draw(W, false, 45)
    T.eq(st.mood, "hop", "prizes: a hop with it, as the door swings")
    T.eq(st.cursor, 1, "prizes: no tickets, the pad on the first")
    local list = Sl.prizes()
    local candy, limItem, cheapest, mon, limAny
    for i, p in ipairs(list) do
      if p.kind == "item" and p.id == 68 and not p.limited then candy = i end
      if p.kind == "item" and p.limited and not p.claimed then limItem = i end
      if p.limited and not p.claimed then limAny = limAny or i end
      if p.kind == "mon" and not p.limited then mon = mon or i end
      if not p.claimed and (not cheapest or p.cost < list[cheapest].cost) then cheapest = i end
    end
    T.check(#list >= 12 and candy ~= nil and cheapest ~= nil, "prizes: the wall's prizes (" .. #list .. ")")
    if not candy then return end
    W.close()
    Sl.setTickets(list[candy].cost)
    W, sub = H.open("prizes")
    st = sub.state
    local want = 1
    for i, p in ipairs(list) do if not p.claimed and p.cost <= list[candy].cost then want = i end end
    T.eq(st.cursor, want, "prizes: the pad on the last prize the tickets reach")

    -- ------- the pad along the wall: never off it; L / R a page of it
    H.draw(W, false, 30)
    local cols = st.cols
    T.check(cols >= 2 and st.rows >= 1, "prizes: the wall in rows (" .. cols .. " across)")
    st.cursor = 1
    H.go(W, "left")
    H.go(W, "up")
    T.eq(st.cursor, 1, "prizes: nothing left of or above the first")
    H.go(W, "right")
    T.eq(st.cursor, 2, "prizes: right, the next")
    H.go(W, "down")
    T.eq(st.cursor, 2 + cols, "prizes: down, the row under")
    for _ = 1, #list do H.go(W, "down") end
    local lastRow = math.floor((#list - 1) / cols)
    T.check(math.floor((st.cursor - 1) / cols) == lastRow, "prizes: down to the last row (never past it)")
    for _ = 1, #list do H.go(W, "right") end
    T.eq(st.cursor, #list, "prizes: right along it to the last (never past it)")
    H.draw(W, false, 20)
    T.check(st.top <= lastRow and lastRow < st.top + st.rows, "prizes: the wall scrolled to it")
    st.cursor = 2
    H.press(W, "l")
    T.eq(st.cursor, 2, "prizes: L at the top: nowhere to go")
    H.press(W, "r")
    local paged = st.cursor
    T.check(paged > 2 and paged <= #list and (paged - 2) % cols == 0, "prizes: R, a page down the same column (" .. paged .. ")")
    for _ = 1, 8 do H.press(W, "r") end
    T.check(st.cursor <= #list and (st.cursor - 2) % cols == 0, "prizes: R again and again: never off the wall")
    for _ = 1, 8 do H.press(W, "l") end
    T.eq(st.cursor, 2, "prizes: L, back up it")
    T.check(H.press(W, "l") and W.state.id == "prizes", "(L in the Vault: still the Vault)")

    -- ------- not enough tickets: the plate says how many more, Gholdengo too; nothing given
    Sl.setTickets(list[candy].cost - 3)
    st.cursor = candy
    local candies0 = Bag.get(s.bag, 68)
    H.press(W, "a")
    T.check(Bag.get(s.bag, 68) == candies0 and Sl.tickets() == list[candy].cost - 3 and st.mood == "shake"
      and st.event == "short", "prizes: three tickets short: nothing given, a shake of the head")
    T.check(st.note == (en["prizes.short"] or "?"):format("3") and st.noteTone == "no",
      "prizes: the plate says how many more (" .. tostring(st.note) .. ")")
    T.check(not hasWords or (variant(st.say, "short") and st.say:find("3", 1, true)), "prizes: Gholdengo says so too (" .. tostring(st.say) .. ")")
    H.draw(W, false, 10)
    T.check(H.hasHit(REDEEM), "prizes: Redeem still pressed with too few (it says why)")
    -- ------- redeemed: into the Bag, the tickets taken, the counter turning down, the plate, his delight
    Sl.setTickets(list[candy].cost + 5)
    H.draw(W, false, 90)
    local mv = sub._test.mv
    T.eq(mv.tix, list[candy].cost + 5, "prizes: the counter shows the tickets")
    H.press(W, "a")
    T.check(Bag.get(s.bag, 68) == candies0 + 1 and Sl.tickets() == 5, "prizes: A redeems a Rare Candy into the Bag")
    T.check(st.mood == "hop" and st.event == "redeem" and st.redeemId == candy and sub.live() == true,
      "prizes: Gholdengo's delight (live while it shows)")
    T.check(st.note == en["slots.toBag"]:format(list[candy].name) and st.noteTone == "ok" and st.noteIcon == "bag",
      "prizes: the plate says where it went (" .. tostring(st.note) .. ")")
    T.check(not hasWords or variant(st.say, "redeem"), "prizes: his line for it (" .. tostring(st.say) .. ")")
    H.draw(W, false, 3)
    -- (Retro, the player's own theme read here too: at once)
    T.check(H.env.K.retro() and mv.tix == 5 or mv.tix > 5 and mv.tix < list[candy].cost + 5, ("prizes: the counter turning down (%.1f)"):format(mv.tix))
    T.check(H.press(W, "start") and W.state.id == "prizes", "(START in the Vault: still the Vault)")
    H.draw(W, false, 120)
    T.check(sub.live() == false and mv.tix == 5, "prizes: then quiet again, the counter at what's left")
    -- ------- a Pokémon: to the party (or the PC), the plate saying which
    if mon then
      local party0 = #s.party
      Sl.setTickets(list[mon].cost)
      st.cursor = mon
      H.press(W, "a")
      if Sl.tickets() == 0 then
        local where = #s.party > party0 and "slots.toParty" or "slots.toPc"
        T.check(st.event == "redeem" and st.note == en[where]:format(list[mon].name)
          and st.noteIcon == (#s.party > party0 and "party" or "pc"), "prizes: a Pokémon redeemed, the plate saying where (" .. tostring(st.note) .. ")")
        while #s.party > party0 do table.remove(s.party) end
      else
        T.check(st.mood == "shake" and st.noteTone == "no", "prizes: a Pokémon that can't be given: refused and told")
      end
      H.draw(W, false, 200)
    end
    -- ------- a limited one: claimed once, then Gholdengo says so
    if limItem then
      Sl.setTickets(list[limItem].cost)
      st.cursor = limItem
      H.press(W, "a")
      local p = Sl.prizes()[limItem]
      T.check(Sl.tickets() == 0 and p and p.claimed, "prizes: a limited one redeemed, marked claimed")
      Sl.setTickets(list[limItem].cost)
      H.press(W, "a")
      T.check(Sl.tickets() == list[limItem].cost and st.mood == "shake" and st.event == "taken"
        and st.note == en["reason.slots.claimed"], "prizes: claimed again, refused and told")
      H.draw(W, false, 30)
    end
    -- ------- no room, or the prize can't be handed over: the model's no, told as plainly
    do
      local real = Sl.redeem
      Sl.setTickets(list[candy].cost)
      st.cursor = candy
      for _, case in ipairs({ { "bag_full", "full", "reason.slots.bag_full" }, { "no_room", "full", "reason.slots.no_room" },
                              { "unavailable", "unavailable", "reason.slots.unavailable" }, { "something_new", "unavailable", "reason.slots.unavailable" } }) do
        Sl.redeem = function() return false, case[1] end
        st.note = nil
        H.press(W, "a")
        T.check(st.mood == "shake" and st.event == case[2] and st.note == en[case[3]] and st.noteTone == "no"
          and Sl.tickets() == list[candy].cost, "prizes: " .. case[1] .. ": refused, the plate says why")
        H.draw(W, false, 20)
      end
      Sl.redeem = real
    end

    -- ------- Gholdengo on the prize under the pad, by its kind (once the pad rests; his hello long over)
    if hasWords then
      H.draw(W, false, 420)
      Sl.setTickets(99999)
      local function rest(i, event, name)
        st.cursor = i == 1 and 2 or 1
        W.tap(CELL + i)
        H.draw(W, false, 10)
        local early = st.event == event
        H.draw(W, false, 60)
        T.check(st.event == event and variant(st.say, event) and not early,
          ("prizes: on %s, a remark once the pad rests (%s)"):format(name, tostring(st.say)))
        H.draw(W, false, 400)
      end
      rest(candy, "item", "an item")
      T.check(st.say:find(list[candy].name, 1, true) ~= nil, "prizes: the item's name in it")
      if mon then rest(mon, "mon", "a Pokémon") end
      if limAny and not list[limAny].claimed then rest(limAny, "limited", "a limited prize") end
      for i, p in ipairs(Sl.prizes()) do
        if p.claimed then
          rest(i, "claimed", "one already claimed")
          break
        end
      end
      Sl.setTickets(list[candy].cost - 2)
      rest(candy, "far", "one the tickets don't reach")
      T.check(st.say:find("2", 1, true) ~= nil, "prizes: how many tickets short in it")
      -- (walking on at once: no speech for every step)
      local said = st.say
      W.tap(CELL + (candy == 1 and 2 or candy - 1))
      W.tap(CELL + candy)
      H.draw(W, false, 20)
      T.eq(st.say, said, "prizes: the pad moving on: nothing new said at every step")
      H.draw(W, false, 300)
    end

    -- ------- by taps: a prize chosen (a tap again never redeems: only Redeem does); Gholdengo; Redeem
    Sl.setTickets(0)
    H.draw(W, false, 2)
    st.cursor = candy
    H.draw(W, false, 5)
    T.check(H.hasHit(REDEEM) and H.hasHit(CELL + candy) and H.hasHit(KEEPER), "prizes: hits for the prize, Redeem and Gholdengo")
    local other = candy == 1 and 2 or candy - 1
    W.tap(CELL + other)
    T.eq(st.cursor, other, "prizes: a tap on a prize chooses it")
    st.note, st.mood = nil, nil
    local tk0 = Sl.tickets()
    Sl.setTickets(list[other].cost + 5)
    W.tap(CELL + other)
    W.tap(CELL + other)
    T.check(st.note == nil and st.mood ~= "shake" and Sl.tickets() == list[other].cost + 5 and not list[other].claimed,
      "prizes: tapping the chosen prize again never redeems it (browsing can't buy by mistake)")
    Sl.setTickets(0)
    W.tap(REDEEM)
    T.check(st.mood == "shake" and st.note ~= nil, "prizes: Redeem redeems the chosen one (no tickets: refused)")
    Sl.setTickets(tk0 > 0 and tk0 or 0)
    sub.tap(KEEPER)
    T.check(st.event == "poke" and st.mood == "hop" and (not hasWords or variant(st.say, "poke")), "prizes: a tap on Gholdengo: a word from him")
    Sl.setTickets(list[candy].cost)
    st.cursor = candy
    W.tap(REDEEM)
    T.check(Bag.get(s.bag, 68) == candies0 + 2 and Sl.tickets() == 0, "prizes: a tap on Redeem")
    -- the wheel scrolls the wall without moving the choice (a body whose wall holds only some of its rows)
    H.drawIn(W, 204, 108, 5)
    st.top = 0
    sub.scroll(-100)
    T.check(math.ceil(#list / st.cols) > st.rows and st.top > 0 and st.cursor == candy, "prizes: the wheel scrolls the wall")
    sub.scroll(1000)
    T.eq(st.top, 0, "prizes: and back to its top, never past it")
    H.go(W, "right")
    H.go(W, "left")
    H.drawIn(W, 204, 108, 5)
    local row = math.floor((st.cursor - 1) / st.cols)
    T.check(st.cursor == candy and st.top <= row and row < st.top + st.rows, "prizes: the pad again: the wall back on the chosen one")
    -- B: back to where it was opened from (here the lobby)
    H.draw(W, false, 120)
    T.check(H.press(W, "b") and W.state.sub == nil, "prizes: B back to the lobby")

    -- ------- every body: everything inside it, nothing over anything else; Redeem big enough; the big text too
    local SIZES = { { 264, 108, "wide" }, { 204, 108, "4:3" }, { 164, 210, "upright" }, { 120, 140, "small" },
                    { 152, 120, "the Kanto Gear's" }, { 204, 108, "4:3, big text", 1.3 }, { 164, 210, "upright, big text", 1.3 } }
    local function over(a, b)
      return a[1] < b[1] + b[3] - 0.5 and b[1] < a[1] + a[3] - 0.5 and a[2] < b[2] + b[4] - 0.5 and b[2] < a[2] + a[4] - 0.5
    end
    local scale0 = K.textScale and K.textScale() or 1
    for _, size in ipairs(SIZES) do
      if K.setTextScale then K.setTextScale(size[4] or 1) end
      W, sub = H.open("prizes")
      st = sub.state
      local bw, bh, name = size[1], size[2], size[3]
      local okD = pcall(H.drawIn, W, bw, bh, 70)
      T.check(okD, "prizes (" .. name .. "): draws")
      local inside, cells, redeem, keeper, clear = true, 0, nil, nil, true
      for i = 1, #K.hits do
        local h = K.hits[i]
        if h.kind == "win" and h.arg >= CELL and h.arg <= KEEPER then
          if h[1] < K.X(0) - 0.5 or h[2] < K.Y(0) - 0.5 or h[1] + h[3] > K.X(bw) + 0.5 or h[2] + h[4] > K.Y(bh) + 0.5 then inside = false end
          if h.arg == REDEEM then redeem = h elseif h.arg == KEEPER then keeper = h else cells = cells + 1 end
        end
      end
      for i = 1, #K.hits do
        local h = K.hits[i]
        if h.kind == "win" and h.arg > CELL and h.arg < REDEEM then
          if (redeem and over(h, redeem)) or (keeper and over(h, keeper)) then clear = false end
        end
      end
      T.check(inside and cells >= 2 and redeem and keeper, ("prizes (%s): the wall (%d shown), Redeem and Gholdengo inside the body"):format(name, cells))
      T.check(cells >= math.min(#Sl.prizes(), st.cols * st.rows), ("prizes (%s): every alcove of %d x %d pressed"):format(name, st.cols, st.rows))
      T.check(redeem and redeem[3] >= 14 * K.sc and redeem[4] >= 7 * K.sc, "prizes (" .. name .. "): Redeem big enough for a finger")
      T.check(clear and redeem and keeper and not over(redeem, keeper), "prizes (" .. name .. "): the alcoves, Redeem and Gholdengo clear of each other")
      W.close()
    end
    if K.setTextScale then K.setTextScale(scale0) end

    -- ------- garbage: on the wall (Gholdengo talking, then quiet), a redeem's show, a refusal, after them
    local realSe = H.env.se
    H.env.se = function() end
    for _, size in ipairs({ { 264, 108, "wide" }, { 164, 210, "upright" } }) do
      W, sub = H.open("prizes")
      st = sub.state
      local bw, bh, name = size[1], size[2], size[3]
      local function frame() H.drawIn(W, bw, bh) end
      H.drawIn(W, bw, bh, 300)
      local kb = H.garbageOf(100, frame)
      T.check(kb < 0.3, ("prizes (%s): the wall, %.2f KB a frame"):format(name, kb))
      tell(("%s: the wall %.3f KB a frame"):format(name, kb))
      Sl.setTickets(list[candy].cost)
      st.cursor = candy
      H.press(W, "a")
      H.drawIn(W, bw, bh, 3)
      kb = H.garbageOf(20, frame, 8)
      T.check(kb < 0.3, ("prizes (%s): a redeem's show and the coins, %.2f KB a frame"):format(name, kb))
      tell(("%s: a redeem %.3f KB a frame"):format(name, kb))
      H.press(W, "a")
      H.drawIn(W, bw, bh, 3)
      kb = H.garbageOf(20, frame, 8)
      T.check(st.mood == "shake" and kb < 0.3, ("prizes (%s): a refusal, %.2f KB a frame"):format(name, kb))
      tell(("%s: a refusal %.3f KB a frame"):format(name, kb))
      H.drawIn(W, bw, bh, 400)
      kb = H.garbageOf(100, frame)
      T.check(kb < 0.3, ("prizes (%s): after them, %.2f KB a frame"):format(name, kb))
      tell(("%s: after them %.3f KB a frame"):format(name, kb))
      W.close()
    end
    H.env.se = realSe

    -- ------- its sounds and words
    local missing, named = H.sounds("prizes")
    T.check(#missing == 0 and named >= 4, "prizes: every sound it plays is queued as it opens (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
    missing, named = H.words({ "src/apps/casino_prizes.lua" }, { "prizes", "casino", "hint", "slots", "boxes" })
    T.check(#missing == 0 and named >= 10, "prizes: its words are in English (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
    -- (Gholdengo's lines: every moment the window has, a few of each, numbered from 1 with no gap; a name or a number
    -- where the window gives one, nowhere else)
    if hasWords then
      local src = H.readFile("src/apps/casino_prizes.lua") or ""
      local ARG = { item = true, mon = true, limited = true, far = true, short = true, redeem = false }
      local lines, bad = 0, {}
      for _, event in ipairs({ "hello", "poke", "item", "mon", "limited", "far", "claimed", "redeem", "short", "full", "taken",
                               "unavailable", "idle" }) do
        local n = 0
        while en["host.prizes." .. event .. "." .. (n + 1)] do n = n + 1 end
        lines = lines + n
        if n < 2 then bad[#bad + 1] = event .. ": " .. n .. " lines" end
        if event ~= "idle" and not src:find('"' .. event .. '"', 1, true) then bad[#bad + 1] = event .. ": never said" end
        for i = 1, n do
          local w = en["host.prizes." .. event .. "." .. i]
          local _, holes = w:gsub("%%s", "")
          if holes > 1 or (holes == 1 and ARG[event] == nil) or (holes == 0 and ARG[event] == true) then
            bad[#bad + 1] = event .. "." .. i .. ": its %s"
          end
          if #w > 64 then bad[#bad + 1] = event .. "." .. i .. ": too long for the panel" end
        end
      end
      T.check(#bad == 0 and lines >= 45, "prizes: Gholdengo's lines (" .. lines .. "; " .. table.concat(bad, ", ") .. ")")
      T.check(en["host.name.gholdengo"] ~= nil, "prizes: his name")
    end

    -- (put back)
    if Bag.get(s.bag, 68) > candies0 then Bag.remove(s.bag, 68, Bag.get(s.bag, 68) - candies0) end
  end)
  Sl.setTickets(tickets0)
  if unlend then unlend() end
  if not ok then error(err, 0) end
end
