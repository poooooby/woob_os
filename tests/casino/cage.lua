-- The Cage (src/cage.lua): R-Chips bought and cashed back, valuables traded in, Pokémon pawned and bought back or
-- forfeited, each in the ledger. Run by tests/casino_test.lua (`cage` alone: luajit ... casino_test.lua firered cage).
return function(H)
  local T, Cs, s, X = H.T, H.Cs, H.s, H.X
  local Cg = X._test.cage
  T.check(Cg ~= nil, "the Cage is made")
  if not Cg then return end
  local Nt = X._test.notify

  -- ------- cash
  s.money = 10000
  H.chips(0)
  T.check(Cg.buy(s, 100) and s.money == 9000 and H.chips() == 100, "cash: 100 R-Chips for ₽1,000")
  local ok, yen = Cg.sell(s, 100)
  T.check(ok and yen == 950 and s.money == 9950 and H.chips() == 0, "cash: 100 chips back for ₽950, the Cage's 5% kept")
  T.check(not Cg.buy(s, 1000) and s.money == 9950, "cash: not enough Pokédollars, nothing bought")
  T.check(not Cg.sell(s, 1) and s.money == 9950, "cash: no chips to cash")

  -- ------- valuables
  local Bag = require("src.core.game3.bag")
  local rows = Cg.valuables(s)
  T.check(#rows >= 5, "valuables: the game's (" .. #rows .. ")")
  local nug = rows[1]
  T.check(nug and nug.each == 600 and nug.have == 0, "valuables: a Nugget fetches 600 R-Chips, 60% of ₽10,000 (" ..
    tostring(nug and nug.each) .. ")")
  if nug then
    Bag.add(s.bag, nug.id, 3)
    T.eq(Cg.valuables(s)[1].have, 3, "valuables: what the Bag holds")
    local okT, got = Cg.trade(s, nug.id, 2)
    T.check(okT and got == 1200 and H.chips() == 1200 and Bag.get(s.bag, nug.id) == 1, "valuables: two Nuggets traded for 1,200 chips")
    T.check(not Cg.trade(s, nug.id, 5) and Bag.get(s.bag, nug.id) == 1 and H.chips() == 1200, "valuables: more than the Bag holds, refused")
    local e = H.ledger()[1]
    T.check(e.kind == "trade" and e.chips == 1200 and e.n == 2, "valuables: in the ledger")
  end
  T.check(not Cg.trade(s, 1, 1), "valuables: something that isn't one, refused")

  -- ------- pawns
  local Party = require("src.core.game3.party")
  local Gx = X._test.gts
  s.party = {}
  Party.giveMon(s, 25, 20)
  Party.giveMon(s, 4, 15)
  T.eq(#s.party, 2, "(two in the party)")
  local Bx = X._test.bx
  local a1 = Bx.addr("party", 1)
  local offer = Cg.offer(s, a1)
  T.check(type(offer) == "number" and offer > 0, "a pawn: Pikachu's worth in R-Chips (" .. tostring(offer) .. ")")
  T.eq(Cg.offer(s, a1), offer, "a pawn: asked again, the same")
  local before, cash0 = H.chips(), s.money
  local okP, chips, entry = Cg.pawn(s, a1)
  T.check(okP and chips == offer and H.chips() == before + offer and #s.party == 1 and s.money == cash0,
    "a pawn: Pikachu goes to the Cage, its chips paid")
  T.check(#Cg.pawns() == 1 and entry and entry.due - entry.at == Cg.HOLD and H.store.data.casino.pawns[1].mon ~= nil,
    "a pawn: held seven days, the Pokémon kept in the save")
  T.eq(H.ledger()[1].kind, "pawn", "a pawn: in the ledger")
  local why = select(2, Cg.offer(s, Bx.addr("party", 1)))
  T.eq(why, "last", "a pawn: the last Pokémon that can battle stays")
  -- buying it back: short, then in chips
  local cost = Cg.costOf(Cg.pawns()[1])
  T.eq(cost, math.ceil(offer * 1.1 - 1e-9), "buying back: what it fetched and a tenth more")
  H.chips(cost - 1)
  T.check(select(2, Cg.buyBack(s, 1, "chips")) == "chips" and #Cg.pawns() == 1, "buying back: short of chips, refused")
  H.chips(cost + 5)
  local okB, where = Cg.buyBack(s, 1, "chips")
  T.check(okB and where == "party" and #s.party == 2 and H.chips() == 5 and #Cg.pawns() == 0, "buying back with chips: home again")
  T.eq(H.ledger()[1].kind, "redeem", "buying back: in the ledger")
  -- and in Pokédollars
  Cg.pawn(s, Bx.addr("party", 2))
  local p = Cg.pawns()[1]
  s.money = 100000
  T.check(Cg.buyBack(s, 1, "cash") and s.money == 100000 - Cg.costOf(p) * Cs.RATE and #s.party == 2,
    "buying back with Pokédollars: the same, ten to a chip")
  -- the day before: a word; past seven days: gone
  local now0 = os.time()
  local okQ = Cg.pawn(s, Bx.addr("party", 1))
  T.check(okQ, "(pawned again)")
  local n0 = #Nt.list()
  Cg.settle(Cg.pawns()[1].due - Cg.WARN + 1)
  T.check(#Nt.list() == n0 + 1 and Nt.list()[1].kind == "cageSoon" and Cg.pawns()[1].warned, "a day left: a notification")
  Cg.settle(Cg.pawns()[1].due - 10)
  T.eq(#Nt.list(), n0 + 1, "(said once)")
  T.check(Cg.settle(Cg.pawns()[1].due + 1) == 1 and #Cg.pawns() == 0 and Nt.list()[1].kind == "cageGone"
    and Nt.list()[1].state and Nt.list()[1].state.game == "cage", "seven days gone: the Cage sold it on, a notification that opens the Cage")
  T.eq(H.ledger()[1].kind, "forfeit", "forfeited: in the ledger")
  T.check(os.time() >= now0, "(the clock)")
  -- six at most
  local d = Cs.data()
  for i = 1, Cg.SLOTS do d.pawns[i] = { mon = {}, sp = 25, name = "x", chips = 1, at = 0, due = math.huge } end
  T.eq(select(2, Cg.pawn(s, Bx.addr("party", 1))), "slots", "six pawns at once at most")
  d.pawns = {}
  -- nothing here touched the tables' counts
  T.check(H.chips() >= 0, "(chips never under nothing)")

  -- ======= the window (src/apps/casino_cage.lua)
  local K = H.K
  local W, sub = H.open("cage")
  T.check(sub ~= nil and W.state.id == "cage" and sub.look == H.env.ck.STAGE.cage, "window: opens in the Casino, on its own stage")
  if not sub then return end
  local cs = sub.state
  T.eq(cs.tab, 1, "window: on Cash")
  T.check(cs.say.text == H.en["cage.say.hello"] and cs.say.face == "Happy", "window: the cashier says hello")
  H.draw(W, false, 2)
  T.check(H.hasHit(6050), "window: the cashier can be tapped")
  -- ------- Cash: A buys the amount shown; across to Cash Out
  s.money = 10000
  H.chips(0)
  H.draw(W, false, 5)
  T.check(H.hasHit(6011) and H.hasHit(6012) and not H.hasHit(6013), "cash: the stepper and Buy; no chips, no Cash Out")
  H.press(W, "a")
  T.check(H.chips() == 100 and s.money == 9000 and H.ledger()[1].kind == "buy", "cash: A buys 100 R-Chips for ₽1,000")
  T.check(cs.say.text == string.format(H.en["cage.say.bought"], 100) and cs.say.face == "Happy", "cash: the cashier says so, happy")
  H.go(W, "down")
  H.go(W, "right")
  T.eq(cs.col, 2, "cash: down to the buttons, across to Cash Out")
  H.press(W, "a")
  T.check(H.chips() == 0 and s.money == 9950, "cash: A cashes them out, the 5% kept")
  H.go(W, "up")
  H.go(W, "right")
  T.eq(cs.step, 4, "cash: up on the amount, right steps it up")
  s.money = 100
  H.press(W, "a")
  T.check(H.chips() == 0 and cs.say.bad and cs.say.text == H.en["reason.cage.money"] and cs.say.face == "Worried",
    "cash: short of Pokédollars, the cashier says so, worried")
  H.draw(W, false, 2)
  T.check(not H.hasHit(6012), "cash: Buy off when it can't be paid")
  -- ------- Valuables: the Bag's, a count, Trade
  Bag.add(s.bag, nug and nug.id or 0, 2)
  local have = nug and Bag.get(s.bag, nug.id) or 0
  H.press(W, "r")
  T.eq(cs.tab, 2, "R: Valuables")
  T.check(cs.say.text == H.en["cage.say.valuables"] and cs.say.rest == "Inspired", "valuables: the cashier's line for them")
  H.draw(W, false, 5)
  T.check(H.hasHit(6101) and H.hasHit(6022), "valuables: the rows and Trade")
  H.go(W, "right")
  H.go(W, "right")
  T.eq(cs.qty, math.min(3, have), "valuables: right counts up to what the Bag holds")
  local c0 = H.chips()
  H.press(W, "a")
  local q = math.min(3, have)
  T.check(nug and Bag.get(s.bag, nug.id) == have - q and H.chips() == c0 + nug.each * q, "valuables: A trades them")
  -- ------- Pawn: a Pokémon chosen, A asks, A again pawns; SELECT the ones held; bought back
  Party.giveMon(s, 16, 10)
  H.press(W, "r")
  T.eq(cs.tab, 3, "R: Pawn")
  H.draw(W, false, 5)
  T.check(H.hasHit(6201) and H.hasHit(6040) and H.hasHit(6031) and H.hasHit(6032), "pawn: the party, Pawn and the two lists")
  local nParty = #s.party
  H.press(W, "a")
  T.check(#Cg.pawns() == 0 and cs.armed and not cs.say.bad and cs.say.face == "Surprised", "pawn: the first A, the cashier asks")
  T.check(H.press(W, "b") and not cs.armed, "pawn: B takes the question back")
  H.press(W, "a")
  H.press(W, "a")
  T.check(#Cg.pawns() == 1 and #s.party == nParty - 1, "pawn: A twice pawns it")
  H.press(W, "select")
  T.eq(cs.sub, 2, "pawn: SELECT, the ones held")
  H.draw(W, false, 5)
  T.check(H.hasHit(6501) and H.hasHit(6041), "held: the pawn and its buy-back")
  H.chips(Cg.costOf(Cg.pawns()[1]))
  H.press(W, "a")
  T.check(#Cg.pawns() == 0 and #s.party == nParty and H.chips() == 0, "held: A buys it back in R-Chips")
  -- ------- Ledger
  H.press(W, "r")
  T.eq(cs.tab, 4, "R: Ledger")
  H.draw(W, false, 5)
  local rows = 0
  for _, a in ipairs(H.hits()) do if a > 6600 and a < 6700 then rows = rows + 1 end end
  T.check(rows >= 4, "ledger: the rows (" .. rows .. " shown)")
  T.check(#H.ledger() > 0, "(the ledger has entries)")
  H.press(W, "r")
  T.eq(cs.tab, 1, "R past the last: Cash again")
  T.check(not sub.input(H.input({ "b" }), H.NONE), "B: the Cage hands it back")
  T.check(H.press(W, "b") and W.state.sub == nil, "B: back to the lobby")
  W.close()
  -- ------- a notification opens on the ones held
  local Wn = H.env.casinoWindow({ session = s, resume = { state = { game = "cage", tab = "held" } } }, H.env)
  T.check(Wn.state.sub and Wn.state.sub.state.tab == 3 and Wn.state.sub.state.sub == 2, "a notification: straight to the ones held")
  Wn.close()

  -- ------- every body, every tab: draws, its taps inside
  local SIZES = { { 264, 108, "wide" }, { 204, 108, "4:3" }, { 164, 210, "upright" }, { 120, 140, "small" } }
  s.money = 50000
  H.chips(500)
  Bag.add(s.bag, nug and nug.id or 0, 1)
  Cg.pawn(s, Bx.addr("party", 2))
  for _, size in ipairs(SIZES) do
    local bw, bh, name = size[1], size[2], size[3]
    for tab = 1, 5 do
      W, sub = H.open("cage")
      cs = sub.state
      for _ = 2, math.min(tab, 4) do H.press(W, "r") end
      if tab == 5 then H.press(W, "r"); H.press(W, "r"); H.press(W, "select") end
      local ok, err = pcall(H.drawIn, W, bw, bh, 20)
      local inside, n = true, 0
      for i = 1, #K.hits do
        local h = K.hits[i]
        if h.kind == "win" and h.arg >= 6000 and h.arg < 7000 then
          n = n + 1
          if h[1] < K.X(0) - 0.5 or h[2] < K.Y(0) - 0.5 or h[1] + h[3] > K.X(bw) + 0.5 or h[2] + h[4] > K.Y(bh) + 0.5 then inside = false end
        end
      end
      T.check(ok and inside and n >= 3, ("window (%s, tab %d): draws, %d taps inside%s"):format(name, tab, n, ok and "" or (": " .. tostring(err))))
      W.close()
    end
  end
  -- ------- garbage on each tab
  local realSe = H.env.se
  H.env.se = function() end
  for tab = 1, 5 do
    W, sub = H.open("cage")
    for _ = 2, math.min(tab, 4) do H.press(W, "r") end
    if tab == 5 then H.press(W, "r"); H.press(W, "r"); H.press(W, "select") end
    local function frame() H.drawIn(W, 264, 108) end
    H.drawIn(W, 264, 108, 200)
    local kb = H.garbageOf(100, frame)
    T.check(kb < 0.3, ("window (tab %d): %.2f KB a frame"):format(tab, kb))
    W.close()
  end
  H.env.se = realSe
  Cg.buyBack(s, 1, "cash")
  -- ------- its sounds and words
  local missing, named = H.sounds("cage")
  T.check(#missing == 0 and named >= 3, "window: every sound queued as it opens (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
  missing, named = H.words({ "src/apps/casino_cage.lua", "src/cage.lua" }, { "cage", "ledger", "hint", "casino", "boxes", "gts", "notify" })
  T.check(#missing == 0 and named >= 30, "window: its words are in English (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
  for _, why in ipairs({ "money", "chips", "full", "gone", "none", "slots", "no_room", "egg", "mail", "last", "national", "invalid" }) do
    if not H.en["reason.cage." .. why] then T.check(false, "reason.cage." .. why .. " in English") end
  end
  T.check(H.en["notify.cageSoon"] and H.en["notify.cageGone"], "its notifications' words")
end
