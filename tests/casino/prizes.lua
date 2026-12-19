-- The Prize Center's checks (run by tests/casino_test.lua: luajit mods/woob_os/tests/casino_test.lua <game> prizes).
-- The window (src/apps/casino_prizes.lua) over Rocket Slots' prizes (src/slots.lua): where the pad starts, the
-- pad along the wall, a prize the tickets don't reach, one redeemed into the Bag, a limited one claimed twice,
-- taps, B, every body, the garbage, its sounds and words.
return function(H)
  local T, s, K = H.T, H.s, H.K
  local Sl = H.X._test.slots
  local Bag = require("src.core.game3.bag")
  local CELL, REDEEM, CLERK = 5000, 5900, 5901
  T.check(Sl and Sl.prizes, "prizes: Rocket Slots' prizes are there")
  if not (Sl and Sl.prizes) then return end
  local tickets0 = Sl.tickets()
  -- (the clerk is the game's sprite: headless there may be none, and then no clerk to tap)
  local okC, spr = pcall(function() return H.env.clerk and H.env.clerk() end)
  local hasClerk = okC and type(spr) == "table" and spr.image ~= nil

  -- ------- opening: the clerk says hello; the pad on the dearest prize the tickets reach
  Sl.setTickets(0)
  local W, sub = H.open("prizes")
  T.check(sub ~= nil and W.state.id == "prizes" and sub.look == H.env.ck.STAGE.prizes, "prizes: opens in the Casino, on its own stage")
  if not sub then return end
  local st = sub.state
  T.check(st.say == H.en["prizes.say.hello"] and st.mood == "hop", "prizes: the clerk says hello")
  T.eq(st.cursor, 1, "prizes: no tickets, the pad on the first")
  local list = Sl.prizes()
  local candy, limItem, cheapest
  for i, p in ipairs(list) do
    if p.kind == "item" and p.id == 68 and not p.limited then candy = i end
    if p.kind == "item" and p.limited and not p.claimed then limItem = i end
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

  -- ------- the pad along the wall: never off it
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

  -- ------- not enough tickets: the clerk says how many more; nothing given
  Sl.setTickets(list[candy].cost - 3)
  st.cursor = candy
  local candies0 = Bag.get(s.bag, 68)
  H.press(W, "a")
  T.check(Bag.get(s.bag, 68) == candies0 and Sl.tickets() == list[candy].cost - 3 and st.mood == "shake"
    and st.say == H.en["prizes.say.short"]:format("3"), "prizes: three tickets short, told so, nothing given")
  -- ------- redeemed: into the Bag, the tickets taken, the clerk cheering
  Sl.setTickets(list[candy].cost + 5)
  H.press(W, "a")
  T.check(Bag.get(s.bag, 68) == candies0 + 1 and Sl.tickets() == 5, "prizes: A redeems a Rare Candy into the Bag")
  T.check(st.mood == "hop" and st.redeemId == candy and sub.live() == true, "prizes: the clerk cheers (live while it shows)")
  T.check(H.press(W, "start") and W.state.id == "prizes", "(START in the Prize Center: still the Prize Center)")
  H.draw(W, false, 120)
  T.check(sub.live() == false, "prizes: then quiet again")
  -- ------- a limited one: claimed once, then the clerk says so
  if limItem then
    Sl.setTickets(list[limItem].cost)
    st.cursor = limItem
    H.press(W, "a")
    local p = Sl.prizes()[limItem]
    T.check(Sl.tickets() == 0 and p and p.claimed, "prizes: a limited one redeemed, marked claimed")
    Sl.setTickets(list[limItem].cost)
    H.press(W, "a")
    T.check(Sl.tickets() == list[limItem].cost and st.mood == "shake" and st.say == H.en["prizes.say.claimed"],
      "prizes: claimed again, refused and told")
  end

  -- ------- by taps: a prize chosen, a tap again redeems; the clerk; Redeem
  Sl.setTickets(0)
  H.draw(W, false, 2)
  st.cursor = candy
  H.draw(W, false, 5)
  T.check(H.hasHit(REDEEM) and H.hasHit(CELL + candy) and (H.hasHit(CLERK) or not hasClerk), "prizes: hits for the prize, Redeem and the clerk")
  local other = candy == 1 and 2 or candy - 1
  W.tap(CELL + other)
  T.eq(st.cursor, other, "prizes: a tap on a prize chooses it")
  st.say = nil
  W.tap(CELL + other)
  T.check(st.mood == "shake" and st.say ~= nil, "prizes: a tap on the chosen one redeems it (no tickets: refused)")
  sub.tap(CLERK)
  T.check(st.say == H.en["prizes.say.hello"], "prizes: a tap on the clerk, hello")
  Sl.setTickets(list[candy].cost)
  st.cursor = candy
  W.tap(REDEEM)
  T.check(Bag.get(s.bag, 68) == candies0 + 2 and Sl.tickets() == 0, "prizes: a tap on Redeem")
  -- the wheel scrolls the wall without moving the choice
  st.top = 0
  sub.scroll(-100)
  T.check(st.top > 0 and st.cursor == candy, "prizes: the wheel scrolls the wall")
  -- B: back to where it was opened from (here the lobby)
  H.draw(W, false, 120)
  T.check(H.press(W, "b") and W.state.sub == nil, "prizes: B back to the lobby")

  -- ------- every body: everything inside it, nothing over anything else
  local SIZES = { { 264, 108, "wide" }, { 204, 108, "4:3" }, { 164, 210, "upright" }, { 120, 140, "small" } }
  for _, size in ipairs(SIZES) do
    W, sub = H.open("prizes")
    st = sub.state
    local bw, bh, name = size[1], size[2], size[3]
    local ok = pcall(H.drawIn, W, bw, bh, 30)
    T.check(ok, "prizes (" .. name .. "): draws")
    local inside, cells, redeem, clerk = true, 0, nil, nil
    for i = 1, #K.hits do
      local h = K.hits[i]
      if h.kind == "win" and h.arg >= CELL and h.arg <= CLERK then
        if h[1] < K.X(0) - 0.5 or h[2] < K.Y(0) - 0.5 or h[1] + h[3] > K.X(bw) + 0.5 or h[2] + h[4] > K.Y(bh) + 0.5 then inside = false end
        if h.arg == REDEEM then redeem = h elseif h.arg == CLERK then clerk = h else cells = cells + 1 end
      end
    end
    T.check(inside and cells >= 2 and redeem and (clerk or not hasClerk), ("prizes (%s): the wall (%d shown), Redeem and the clerk inside the body"):format(name, cells))
    T.check(redeem and redeem[3] >= 14 * K.sc and redeem[4] >= 7 * K.sc, "prizes (" .. name .. "): Redeem big enough for a finger")
    if redeem and clerk then
      local apart = not (redeem[1] < clerk[1] + clerk[3] and clerk[1] < redeem[1] + redeem[3]
        and redeem[2] < clerk[2] + clerk[4] and clerk[2] < redeem[2] + redeem[4])
      T.check(apart, "prizes (" .. name .. "): Redeem clear of the clerk")
    end
    W.close()
  end

  -- ------- garbage: on the wall, a redeem's cheer, after it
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
    Sl.setTickets(list[candy].cost)
    st.cursor = candy
    H.press(W, "a")
    H.drawIn(W, bw, bh, 3)
    kb = H.garbageOf(20, frame, 8)
    T.check(kb < 0.3, ("prizes (%s): the cheer and the confetti, %.2f KB a frame"):format(name, kb))
    W.close()
  end
  H.env.se = realSe

  -- ------- its sounds and words
  local missing, named = H.sounds("prizes")
  T.check(#missing == 0 and named >= 4, "prizes: every sound it plays is queued as it opens (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
  missing, named = H.words({ "src/apps/casino_prizes.lua" }, { "prizes", "casino", "hint", "slots", "boxes" })
  T.check(#missing == 0 and named >= 10, "prizes: its words are in English (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")

  -- (put back)
  if Bag.get(s.bag, 68) > candies0 then Bag.remove(s.bag, 68, Bag.get(s.bag, 68) - candies0) end
  Sl.setTickets(tickets0)
end
