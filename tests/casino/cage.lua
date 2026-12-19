-- The Cage (src/cage.lua): R-Chips bought and cashed back, valuables traded in, Pokémon pawned and bought back or
-- forfeited, each in the ledger; and its window: Persian the cashier (the shared host: its line, its face for what
-- was done, the tab's own line back after), what crosses the counter (a fixed pool, done within a second, never
-- waited for), every tab at every shape. Run by tests/casino_test.lua (`cage` alone: luajit ... casino_test.lua
-- firered cage). CASINO_WORDS=<dir>: the new words (cage.lua there) read as English, by the mod too, until merged.
return function(H)
  local T, Cs, s, X = H.T, H.Cs, H.s, H.X
  local Cg = X._test.cage
  T.check(Cg ~= nil, "the Cage is made")
  if not Cg then return end
  local Nt = X._test.notify
  -- (the words still to be merged into lang/en.lua: English for this part, and for the mod's own T)
  local unpatch
  do
    local Tm = H.env.T
    local dir = os.getenv("CASINO_WORDS")
    local chunk = dir and loadfile(dir .. "/cage.lua")
    local ok, extra = pcall(chunk or error)
    if ok and type(extra) == "table" then
      for k, v in pairs(extra) do if H.en[k] == nil then H.en[k] = v end end
      if Tm and Tm.has and not Tm.has("host.cage.idle.1") then
        local has0, f0, mt = Tm.has, Tm.f, getmetatable(Tm)
        local call0 = mt.__call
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
        unpatch = function() Tm.has, Tm.f, mt.__call = has0, f0, call0 end
      end
    end
  end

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
  -- ------- the cashier is Persian, the Casino's shared host: its line in the speech panel, a face for it
  local Hs, tt = H.env.casinoHs, sub._test
  local host = tt and tt.host
  T.check(Hs ~= nil and host ~= nil and host.key == "persian" and host.faces == "persian_f", "the cashier: Persian, through the hosts' kit")
  if not host then return end
  T.check(host.name == H.en["host.name.persian"]:upper(), "the cashier: its name on the panel's tab")
  T.check(host.text == H.en["cage.say.hello"] and Hs.face(host) == "Happy" and Hs.talking(host), "the cashier: hello in the panel, pleased")
  T.check(H.env.pmdData and H.env.pmdData.persian and H.env.pmdData.persian.anims.Idle and H.env.pmdData.persian_f
    and H.env.pmdData.persian_f.anims.Angry and H.env.pmdData.persian_f.anims.Determined, "the cashier: its sprite and faces are in the sprites' data")
  local pool = tt.pool
  local function flying()
    local n = 0
    for _, f in ipairs(pool) do if f.live then n = n + 1 end end
    return n
  end
  T.check(#pool >= 20 and flying() == 0, "the counter: a fixed pool, nothing crossing yet (" .. #pool .. ")")
  -- ------- Cash: A buys the amount shown; across to Cash Out
  s.money = 10000
  H.chips(0)
  H.draw(W, false, 5)
  T.check(H.hasHit(6011) and H.hasHit(6012) and not H.hasHit(6013), "cash: the stepper and Buy; no chips, no Cash Out")
  H.press(W, "a")
  T.check(H.chips() == 100 and s.money == 9000 and H.ledger()[1].kind == "buy", "cash: A buys 100 R-Chips for ₽1,000")
  T.check(cs.say.text == string.format(H.en["cage.say.bought"], 100) and cs.say.face == "Happy", "cash: the cashier says so, happy")
  T.check(host.text == cs.say.text and Hs.face(host) == "Happy", "cash: in the panel, with its pleased face")
  -- (what's seen: notes under the bars, chips back; from the pool, over within a second; a press never waits for it)
  local n1 = flying()
  T.check(n1 >= 4, "a buy: notes and chips cross the counter (" .. n1 .. " from the pool)")
  local kinds = {}
  for _, f in ipairs(pool) do if f.live then kinds[f.kind] = true end end
  T.check(kinds[1] and kinds[2], "a buy: both notes and chips")
  H.draw(W, false, 3)
  H.press(W, "a")
  T.check(H.chips() == 200 and s.money == 8000, "a buy: A again while they're crossing buys again at once")
  T.check(flying() > n1 and #pool == #tt.pool, "a buy: more from the same pool")
  for _ = 1, 40 do H.press(W, "a") end
  T.check(#pool == #tt.pool and flying() <= #pool, "the counter: A held down never grows the pool (" .. flying() .. " of " .. #pool .. ")")
  H.pass(1.0, W)
  T.eq(flying(), 0, "the counter: all of it done within a second")
  s.money = 9000
  H.chips(100)
  H.go(W, "down")
  H.go(W, "right")
  T.eq(cs.col, 2, "cash: down to the buttons, across to Cash Out")
  H.press(W, "a")
  T.check(H.chips() == 0 and s.money == 9950, "cash: A cashes them out, the 5% kept")
  T.check(cs.say.face == "Sigh" and Hs.face(host) == "Sigh", "cash: the cashier put out at a cash-out")
  T.check(tt.mv.cutYen == 50 and flying() >= 5, "cash: the cut seen kept (₽" .. tostring(tt.mv.cutYen) .. " into the jar)")
  H.pass(1.0, W)
  H.go(W, "up")
  H.go(W, "right")
  T.eq(cs.step, 4, "cash: up on the amount, right steps it up")
  s.money = 100
  H.press(W, "a")
  T.check(H.chips() == 0 and cs.say.bad and cs.say.text == H.en["reason.cage.money"] and cs.say.face == "Angry",
    "cash: short of Pokédollars, the cashier says so, sharply")
  T.check(host.text == H.en["reason.cage.money"] and Hs.face(host) == "Angry" and flying() == 0, "cash: a no moves nothing across the counter")
  -- (its time up, the tab's own line is back)
  H.pass(7, W)
  T.check(host.text == H.en["cage.say.cash"] and not cs.say.bad and Hs.talking(host), "the cashier: the tab's own line back after a while")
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
  local item = false
  for _, f in ipairs(pool) do if f.live and f.kind == 3 and f.v == nug.id then item = true end end
  T.check(item and cs.say.face == "Joyous" and tt.mv.hopN >= 4, "valuables: the piece slides in, the cashier delighted")
  H.pass(1.0, W)
  -- ------- Pawn: a Pokémon chosen, A asks, A again pawns; SELECT the ones held; bought back
  Party.giveMon(s, 16, 10)
  H.press(W, "r")
  T.eq(cs.tab, 3, "R: Pawn")
  H.draw(W, false, 5)
  T.check(H.hasHit(6201) and H.hasHit(6040) and H.hasHit(6031) and H.hasHit(6032), "pawn: the party, Pawn and the two lists")
  local nParty = #s.party
  H.press(W, "a")
  T.check(#Cg.pawns() == 0 and cs.armed and not cs.say.bad and cs.say.face == "Determined", "pawn: the first A, the cashier asks, slyly")
  H.pass(8, W)
  T.check(cs.armed and host.text == cs.say.text and Hs.talking(host), "pawn: the question stays up while it's open")
  T.check(H.press(W, "b") and not cs.armed, "pawn: B takes the question back")
  H.press(W, "a")
  H.press(W, "a")
  T.check(#Cg.pawns() == 1 and #s.party == nParty - 1, "pawn: A twice pawns it")
  local ballIn = false
  for _, f in ipairs(pool) do if f.live and f.kind == 4 then ballIn = true end end
  T.check(ballIn and cs.say.face == "Joyous", "pawn: its Poké Ball crosses the counter")
  H.pass(1.0, W)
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
  -- ------- the cashier, tapped; and with nothing doing for a while, a remark of its own
  if H.en["host.cage.poke.1"] and H.env.T.has("host.cage.poke.1") then
    W.tap(6050)
    T.check(host.text ~= H.en["cage.say.cash"] and host.text:find("%a") and Hs.face(host) == "Surprised", "the cashier: tapped, it says so")
    local poked = false
    for i = 1, 9 do if H.en["host.cage.poke." .. i] == host.text then poked = true end end
    T.check(poked, "the cashier: one of its poke lines (" .. tostring(host.text) .. ")")
    H.pass(7, W)
    T.eq(host.text, H.en["cage.say.cash"], "the cashier: then the tab's line again")
    local idle = false
    for _ = 1, 60 * 40 do
      H.draw(W)
      sub.input(H.input(), H.NONE)
      if host.text ~= H.en["cage.say.cash"] then idle = true break end
    end
    local known = false
    for i = 1, 9 do if H.en["host.cage.idle." .. i] == host.text then known = true end end
    T.check(idle and known and cs.say.text == H.en["cage.say.cash"], "the cashier: left alone, an idle line (" .. tostring(host.text) .. ")")
    H.pass(8, W)
    T.eq(host.text, H.en["cage.say.cash"], "the cashier: and back to the tab's line")
  else
    T.check(false, "the cashier's new words are English (CASINO_WORDS=<their folder> until they're merged)")
  end
  T.check(not sub.input(H.input({ "b" }), H.NONE), "B: the Cage hands it back")
  T.check(H.press(W, "b") and W.state.sub == nil, "B: back to the lobby")
  W.close()
  -- ------- a notification opens on the ones held
  local Wn = H.env.casinoWindow({ session = s, resume = { state = { game = "cage", tab = "held" } } }, H.env)
  T.check(Wn.state.sub and Wn.state.sub.state.tab == 3 and Wn.state.sub.state.sub == 2, "a notification: straight to the ones held")
  Wn.close()

  -- ------- every body, every tab: draws, its taps inside
  local SIZES = { { 264, 108, "wide" }, { 204, 108, "4:3" }, { 164, 210, "upright" }, { 120, 140, "small" },
                  { 152, 120, "the Gear's panel" } }
  local sideOf = { wide = true, ["4:3"] = true }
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
      -- (the booth beside the tabs where there's the width, a strip over them otherwise; never more than its share)
      local Lo = sub._test.layout
      if tab == 1 then
        T.check(Lo.side == (sideOf[name] == true), ("window (%s): the booth %s"):format(name, Lo.side and "beside the tabs" or "a strip over them"))
        T.check(Lo.side and Lo.bw <= bw * 0.36 or (not Lo.side and Lo.bh <= bh * 0.3),
          ("window (%s): the booth keeps to its share (%d x %d of %d x %d)"):format(name, Lo.bw, Lo.bh, bw, bh))
      end
      -- (and something done there: it draws on, what crosses the counter stays in the body's reach)
      if tab == 1 then
        s.money = 50000
        H.press(W, "a")
        local okA, errA = pcall(H.drawIn, W, bw, bh, 30)
        T.check(okA, ("window (%s): a buy plays (%s)"):format(name, tostring(errA)))
      end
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
    if os.getenv("CAGE_KB") then print(("  cage: tab %d %.3f KB a frame"):format(tab, kb)) end
    W.close()
  end
  -- (and while things cross the counter: a buy and a cash-out every half second, drawn all the while)
  do
    W, sub = H.open("cage")
    s.money = 500000
    H.chips(5000)
    local k = 0
    local function busy()
      k = k + 1
      if k % 30 == 0 then sub.tap(k % 60 == 0 and 6012 or 6013) end
      H.drawIn(W, 264, 108)
    end
    for _ = 1, 240 do busy() end
    -- (each reading taken over the frames a buy's notes and chips are in the air and the balances roll; the buy
    -- itself -- an action: its words, the ledger's entry and rows -- before the count starts. The money's sign
    -- stubbed as H.garbageOf does: headless the engine's glyph draw allocates)
    local FrlgFont = require("src.ui.game3.frlg_font")
    local realGlyph = FrlgFont.drawGlyph
    FrlgFont.drawGlyph = function() return 7 end
    local function drawOnly() H.drawIn(W, 264, 108) end
    local best = math.huge
    for _ = 1, 4 do
      sub.tap(6012)
      drawOnly()
      collectgarbage("collect")
      collectgarbage("stop")
      local kb0 = collectgarbage("count")
      for _ = 1, 40 do drawOnly() end
      best = math.min(best, (collectgarbage("count") - kb0) / 40)
      collectgarbage("restart")
      for _ = 1, 30 do drawOnly() end
    end
    FrlgFont.drawGlyph = realGlyph
    T.check(best < 0.3, ("window (a buy crossing the counter): %.2f KB a frame"):format(best))
    if os.getenv("CAGE_KB") then print(("  cage: a buy crossing the counter %.3f KB a frame"):format(best)) end
    W.close()
    H.chips(500)
    s.money = 50000
  end
  H.env.se = realSe
  Cg.buyBack(s, 1, "cash")
  -- ------- its sounds and words
  local missing, named = H.sounds("cage")
  T.check(#missing == 0 and named >= 3, "window: every sound queued as it opens (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
  missing, named = H.words({ "src/apps/casino_cage.lua", "src/cage.lua" }, { "cage", "ledger", "hint", "casino", "boxes", "gts", "notify" })
  T.check(#missing == 0 and named >= 30, "window: its words are in English (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
  -- the cashier's own lines: at least three of each, none over a panel's length; the fee's word takes a number
  for _, ev in ipairs({ "idle", "poke" }) do
    local n = 0
    while H.en["host.cage." .. ev .. "." .. (n + 1)] do
      n = n + 1
      local line = H.en["host.cage." .. ev .. "." .. n]
      if #line > 80 or line:find("%%") then T.check(false, "host.cage." .. ev .. "." .. n .. ": short, nothing to fill in") end
    end
    T.check(n >= 3, "the cashier's " .. ev .. " lines (" .. n .. ")")
  end
  T.check(H.en["cage.fee"] and select(2, H.en["cage.fee"]:gsub("%%s", "")) == 1 and string.format(H.en["cage.fee"], 5):find("5"),
    "the fee's word takes the percent")
  T.check(H.en["host.name.persian"] ~= nil, "the cashier's name")
  for _, why in ipairs({ "money", "chips", "full", "gone", "none", "slots", "no_room", "egg", "mail", "last", "national", "invalid" }) do
    if not H.en["reason.cage." .. why] then T.check(false, "reason.cage." .. why .. " in English") end
  end
  T.check(H.en["notify.cageSoon"] and H.en["notify.cageGone"], "its notifications' words")
  if unpatch then unpatch() end
end
