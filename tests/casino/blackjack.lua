-- The Casino's Blackjack: run by tests/casino_test.lua (luajit mods/woob_os/tests/casino_test.lua firered blackjack).
-- The model's rules (totals, a blackjack's 3 to 2, the dealer's rule and peek, double, split, split Aces, bust,
-- push, what's refused), the R-Chips conserved in every branch (the player's Pokédollars never touched) and over thousands of rounds played at random, settle
-- on a close, the return over 200,000 hands of the basic strategy (its own generator), and the window by
-- buttons and by taps through whole rounds, wide and upright, its garbage, sounds and words.
-- The shoe is stacked through the model's seam (Bj.stacked: the next deal's cards in the order they're drawn).

return function(H)
  local T, Cs, s, K = H.T, H.Cs, H.s, H.K
  local chips = H.chips
  local Bj = Cs.blackjack
  T.check(type(Bj) == "table", "blackjack: the model is there (Cs.blackjack)")
  if type(Bj) ~= "table" then return end
  local S = Bj.state()
  local A, KING, QUEEN, JACK = 14, 13, 12, 11
  local function c(rank, suit) return Cs.card(rank, suit or 1) end
  local function deal(cards, stake)
    Bj.stacked = cards
    return Bj.deal(s, stake or 100)
  end
  local function counts()
    local st = Cs.stats("blackjack")
    return st.plays, st.staked, st.won
  end

  -- ------- totals
  local function tot(...) return Bj.total({ ... }) end
  local t, soft = tot(c(A), c(6))
  T.check(t == 17 and soft == true, "totals: an Ace and a 6 are a soft 17")
  t, soft = tot(c(A), c(6), c(KING))
  T.check(t == 17 and soft == false, "totals: with a King the Ace counts 1 (a hard 17)")
  t, soft = tot(c(A), c(A, 2))
  T.check(t == 12 and soft == true, "totals: two Aces are a soft 12")
  t, soft = tot(c(A), c(A, 2), c(9))
  T.check(t == 21 and soft == true, "totals: two Aces and a 9 are 21")
  t, soft = tot(c(A), c(A, 2), c(A, 3), c(8))
  T.check(t == 21 and soft == true, "totals: three Aces and an 8 are 21")
  t, soft = tot(c(A), c(A, 2), c(KING), c(9))
  T.check(t == 21 and soft == false, "totals: two Aces, a King and a 9 are a hard 21")
  t, soft = tot(c(KING), c(QUEEN), c(5))
  T.check(t == 25 and soft == false, "totals: a bust")
  t, soft = tot(c(JACK), c(A))
  T.check(t == 21 and soft == true, "totals: a Jack and an Ace")
  T.check(Bj.total({ c(KING), c(QUEEN), c(5) }, 2) == 20, "totals: the first n cards")
  T.check(Bj.value(c(A)) == 11 and Bj.value(c(KING)) == 10 and Bj.value(c(JACK, 3)) == 10 and Bj.value(c(10, 4)) == 10
    and Bj.value(c(2)) == 2 and Bj.value(c(9, 2)) == 9, "a card's value: faces 10, an Ace 11")
  T.check(#Bj.STAKES >= 5 and Bj.STAKES[1] == 1 and Bj.STAKES[#Bj.STAKES] == 5000 and Bj.MIN == 1 and Bj.MAX == 5000
    and Bj.DECKS == 2 and Bj.CUT == 78, "the stakes: 1 to 5,000 R-Chips, a two-deck shoe dealt to its cut card")
  for _, chip in ipairs(Cs.CHIPS) do
    local found = false
    for _, v in ipairs(Bj.STAKES) do found = found or v == chip end
    T.check(found, "the stakes have the chip " .. chip)
  end

  -- the player's Pokédollars: the table never touches them
  local cash = s.money
  -- one scripted round: its chips, its counts
  local function round(name, cards, stake, acts, want)
    local m0 = Cs.money(s)
    local p0, st0, w0 = counts()
    local ok, why = deal(cards, stake)
    T.check(ok, name .. ": dealt (" .. tostring(why) .. ")")
    T.eq(Cs.money(s), m0 - stake, name .. ": the stake is taken at the deal")
    for _, a in ipairs(acts or {}) do
      local did, no = Bj[a](s)
      T.check(did, name .. ": " .. a .. " (" .. tostring(no) .. ")")
    end
    T.eq(S.phase, "dealer", name .. ": decided, the win held")
    T.eq(Cs.money(s), m0 - S.staked, name .. ": nothing paid before it's collected")
    local paid, tickets = Bj.collect(s)
    T.eq(S.phase, "done", name .. ": collected")
    T.check(paid == S.paid and tickets == 0, name .. ": collect returns what it paid")
    T.eq(Cs.money(s), m0 - S.staked + S.paid, name .. ": the chips (stake out, win in)")
    local p1, st1, w1 = counts()
    T.check(p1 == p0 + 1 and st1 == st0 + S.staked and w1 == w0 + S.paid, name .. ": counted once")
    local again = Bj.collect(s)
    T.check(again == 0 and Cs.money(s) == m0 - S.staked + S.paid, name .. ": never paid twice")
    T.eq(s.money, cash, name .. ": the Pokédollars untouched")
    if want then
      T.eq(S.staked, want.staked, name .. ": staked")
      T.eq(S.paid, want.paid, name .. ": paid")
      for i, r in ipairs(want) do T.eq(S.hands[i].result, r, name .. ": hand " .. i) end
      if want.dealer then T.eq(#S.dealer.cards, want.dealer, name .. ": the dealer's cards") end
    end
  end

  chips(10000)
  -- ------- a blackjack pays 3 to 2 (down to a whole chip)
  round("a blackjack", { c(A), c(9, 2), c(KING, 3), c(7, 4) }, 100, nil, { "blackjack", staked = 100, paid = 250, dealer = 2 })
  T.check(S.hands[1].natural and not S.dealerNatural, "a blackjack: an Ace and a ten-card as the first two")
  round("a blackjack at 1 chip", { c(10), c(9, 2), c(A, 3), c(7, 4) }, 1, nil, { "blackjack", staked = 1, paid = 2 })
  round("a blackjack at 3 chips", { c(A), c(5, 2), c(QUEEN, 3), c(A, 4) }, 3, nil, { "blackjack", staked = 3, paid = 7 })
  round("a blackjack at 33 chips", { c(A), c(5, 2), c(QUEEN, 3), c(A, 4) }, 33, nil, { "blackjack", staked = 33, paid = 82 })
  -- ------- the dealer's rule
  round("the dealer stands on a soft 17", { c(10), c(6, 2), c(8, 3), c(A, 4), c(4) }, 100, { "stand" },
    { "win", staked = 100, paid = 200, dealer = 2 })
  round("the dealer draws to 16", { c(10), c(10, 2), c(8, 3), c(6, 4), c(5) }, 100, { "stand" },
    { "lose", staked = 100, paid = 0, dealer = 3 })
  round("the dealer draws past a soft 16", { c(10), c(A, 2), c(9, 3), c(5, 4), c(KING), c(2, 2) }, 100, { "stand" },
    { "win", staked = 100, paid = 200, dealer = 4 })
  T.check(Bj.total(S.dealer.cards) == 18, "the dealer's soft 16 took a King (16) and a 2 (18)")
  round("the dealer busts", { c(10), c(10, 2), c(2, 3), c(6, 4), c(KING) }, 100, { "stand" },
    { "win", staked = 100, paid = 200, dealer = 3 })
  T.check(S.dealerBust, "the dealer's bust is told")
  round("the dealer draws small cards", { c(10), c(2, 2), c(9, 3), c(2, 4), c(3), c(4), c(5), c(A) }, 100, { "stand" },
    { "win", staked = 100, paid = 200, dealer = 6 })
  T.check(Bj.total(S.dealer.cards) == 17, "2, 2, 3, 4, 5 and an Ace: the dealer stops at 17")
  round("a push", { c(10), c(KING, 2), c(QUEEN, 3), c(10, 4) }, 100, { "stand" }, { "push", staked = 100, paid = 100, dealer = 2 })
  -- ------- bust
  round("a bust", { c(10), c(10, 2), c(6, 3), c(6, 4), c(KING), c(5) }, 100, { "hit" },
    { "bust", staked = 100, paid = 0, dealer = 2 })
  round("21 stands by itself", { c(5), c(10, 2), c(6, 3), c(7, 4), c(KING) }, 100, { "hit" },
    { "win", staked = 100, paid = 200, dealer = 2 })
  -- ------- the peek
  round("the dealer's blackjack under an Ace", { c(10), c(A, 2), c(9, 3), c(KING, 4) }, 100, nil,
    { "lose", staked = 100, paid = 0, dealer = 2 })
  T.check(S.peeked and S.dealerNatural, "the peek: the hand ended at once")
  round("the dealer's blackjack under a ten-card", { c(5), c(QUEEN, 2), c(6, 3), c(A, 4) }, 100, nil,
    { "lose", staked = 100, paid = 0, dealer = 2 })
  round("both have blackjack", { c(A), c(A, 2), c(KING, 3), c(JACK, 4) }, 100, nil, { "push", staked = 100, paid = 100 })
  T.check(deal({ c(5), c(A, 2), c(6, 3), c(5, 4) }) and S.phase == "player" and S.peeked and not S.dealerNatural and S.hidden,
    "the peek: no blackjack under the Ace, the hand is played")
  Bj.settle(s)
  T.check(deal({ c(5), c(6, 2), c(6, 3), c(5, 4) }) and S.phase == "player" and not S.peeked,
    "no peek under a 6")
  Bj.settle(s)
  -- ------- double
  round("a double won", { c(5), c(10, 2), c(6, 3), c(7, 4), c(9) }, 100, { "double" }, { "win", staked = 200, paid = 400 })
  T.check(S.hands[1].doubled and #S.hands[1].cards == 3 and S.hands[1].stake == 200, "a double: the stake again, one card")
  round("a double lost", { c(5), c(10, 2), c(6, 3), c(9, 4), c(2) }, 100, { "double" }, { "lose", staked = 200, paid = 0 })
  round("a double pushed", { c(5), c(10, 2), c(6, 3), c(8, 4), c(7) }, 100, { "double" }, { "push", staked = 200, paid = 200 })
  round("a double bust", { c(10), c(10, 2), c(6, 3), c(8, 4), c(7) }, 100, { "double" },
    { "bust", staked = 200, paid = 0, dealer = 2 })
  round("a double at an odd stake", { c(5), c(10, 2), c(6, 3), c(7, 4), c(9) }, 15, { "double" }, { "win", staked = 30, paid = 60 })
  round("a double at 1 chip", { c(5), c(10, 2), c(6, 3), c(7, 4), c(9) }, 1, { "double" }, { "win", staked = 2, paid = 4 })
  round("a split at 1 chip", { c(9), c(7, 2), c(9, 3), c(10, 4), c(2), c(KING) }, 1, { "split", "stand", "stand" },
    { "lose", "win", staked = 2, paid = 2 })
  -- ------- split
  round("a split", { c(8), c(10, 2), c(8, 3), c(7, 4), c(3), c(KING), c(9), c(2, 2), c(QUEEN, 2) }, 100,
    { "split", "double", "hit", "hit" }, { "win", "bust", staked = 300, paid = 400, dealer = 2 })
  T.check(S.n == 2 and S.hands[1].split and S.hands[2].split and S.hands[1].doubled and #S.hands[1].cards == 3
    and #S.hands[2].cards == 4, "a split: two hands, a double on the first, the second hit twice")
  round("a split hand's 21 is no blackjack", { c(10), c(9, 2), c(10, 3), c(8, 4), c(A), c(A, 2) }, 100, { "split" },
    { "win", "win", staked = 200, paid = 400 })
  T.check(not S.hands[1].natural and not S.hands[2].natural, "a split hand's 21: a win at 1 to 1")
  round("split Aces", { c(A), c(9, 2), c(A, 3), c(8, 4), c(KING), c(5) }, 100, { "split" },
    { "win", "lose", staked = 200, paid = 200, dealer = 2 })
  T.check(#S.hands[1].cards == 2 and #S.hands[2].cards == 2, "split Aces: one card each, and they stand")
  round("split Aces, each another Ace", { c(A), c(6, 2), c(A, 3), c(10, 4), c(A, 2), c(A, 4), c(QUEEN) }, 100, { "split" },
    { "win", "win", staked = 200, paid = 400, dealer = 3 })
  round("a split, both stand", { c(9), c(7, 2), c(9, 3), c(10, 4), c(2), c(KING) }, 100, { "split", "stand", "stand" },
    { "lose", "win", staked = 200, paid = 200 })
  -- ------- what's refused
  local function refused(name, fn, why, ...)
    local m0 = Cs.money(s)
    local ok, got = fn(...)
    T.check(ok == false and got == why and Cs.money(s) == m0, name .. " (" .. tostring(ok) .. ", " .. tostring(got) .. ")")
  end
  refused("no hand in play: hit refused", Bj.hit, "phase", s)
  refused("no hand in play: stand refused", Bj.stand, "phase", s)
  refused("no hand in play: double refused", Bj.double, "phase", s)
  refused("no hand in play: split refused", Bj.split, "phase", s)
  refused("a stake under 1 chip refused", Bj.deal, "stake", s, 0)
  refused("a stake over 5,000 chips refused", Bj.deal, "stake", s, 6000)
  T.check(Bj.can("deal", s) and not Bj.can("hit", s) and not Bj.can("double", s), "between rounds: only a deal")
  T.check(deal({ c(10), c(6, 2), c(QUEEN, 3), c(7, 4), c(2), c(3) }), "a hand of a King-high pair's worth: 10 and Queen")
  refused("10 and Queen are no pair: split refused", Bj.split, "cards", s)
  refused("a deal in the middle of a hand refused", Bj.deal, "busy", s, 100)
  T.check(Bj.can("hit", s) and Bj.can("stand", s) and Bj.can("double", s) and not Bj.can("split", s) and not Bj.can("deal", s),
    "a hand's first two cards: hit, stand, double")
  Bj.settle(s)
  T.check(deal({ c(5), c(6, 2), c(4, 3), c(7, 4), c(2), c(3) }) and Bj.hit(s), "a hand hit once")
  refused("a double past the first two cards refused", Bj.double, "cards", s)
  Bj.settle(s)
  T.check(deal({ c(8), c(6, 2), c(8, 3), c(7, 4), c(8, 2), c(3) }) and Bj.split(s), "a pair split, another 8 on the first hand")
  refused("a second split refused", Bj.split, "cards", s)
  T.check(Bj.can("double", s), "a double after a split is allowed")
  Bj.settle(s)
  -- (the chips held can't cover it: nothing taken, the hand as it was)
  chips(150)
  T.check(deal({ c(8), c(6, 2), c(8, 3), c(7, 4), c(2), c(3), c(4), c(5) }, 100) and chips() == 50, "a 100-chip hand from 150")
  refused("a split the chips can't cover", Bj.split, "money", s)
  refused("a double the chips can't cover", Bj.double, "money", s)
  local ok, why = Bj.can("double", s)
  T.check(ok == false and why == "money" and S.n == 1 and #S.hands[1].cards == 2 and S.staked == 100, "refused: the hand as it was")
  Bj.settle(s)
  chips(0)
  refused("a deal with no chips refused", Bj.deal, "money", s, 10)
  T.check(not Bj.can("deal", s) and Bj.fit(s, 500) == nil, "no chips: no stake fits")
  chips(1)
  T.check(Bj.can("deal", s) and Bj.fit(s, 500) == 1, "one chip: the smallest stake fits")
  chips(70)
  T.check(Bj.fit(s, 500) == 50 and Bj.fit(s, 20) == 20 and Bj.fit(s, 15) == 10, "the stake fitted to the chips held")
  -- (a round decided and not yet collected: the next deal pays it first)
  chips(1000)
  T.check(deal({ c(10), c(10, 2), c(9, 3), c(7, 4) }) and Bj.stand(s) and S.phase == "dealer" and chips() == 900, "a win held")
  T.check(deal({ c(10), c(10, 2), c(9, 3), c(7, 4) }) and chips() == 1000, "the next deal collects it, then takes its stake")
  Bj.settle(s)
  T.eq(chips(), 1200, "and that one settled")

  -- ------- settle: a round closed mid-hand
  chips(1000)
  local p0 = counts()
  T.check(deal({ c(10), c(5, 2), c(6, 3), c(6, 4), c(2), c(KING) }) and Bj.hit(s) and S.phase == "player", "a hand of 18 still open")
  local paid = Bj.settle(s)
  T.check(S.phase == "done" and S.hands[1].result == "lose" and paid == 0 and chips() == 900 and #S.dealer.cards == 3,
    "settle: the hand stands, the dealer plays (21), the loss is not dodged")
  T.check(deal({ c(10), c(10, 2), c(QUEEN, 3), c(7, 4) }) and S.phase == "player", "a hand of 20 open")
  paid = Bj.settle(s)
  T.check(paid == 200 and chips() == 1000 and S.hands[1].result == "win", "settle: a win is paid")
  T.check(deal({ c(8), c(5, 2), c(8, 3), c(6, 4), c(3), c(2), c(KING) }) and Bj.split(s) and S.phase == "player" and chips() == 800,
    "a split open (11 and 10 against 11)")
  paid = Bj.settle(s)
  T.check(S.phase == "done" and paid == 0 and chips() == 800 and S.hands[1].done and S.hands[2].done, "settle: both hands stand")
  local again = Bj.settle(s)
  T.check(again == 0 and chips() == 800 and counts() == p0 + 3, "settle: once (three rounds counted)")

  -- ------- the game saving with a round open (Cs.settleAll, on save.writing)
  local store = H.store
  local function held()
    local o = store.data.casino and store.data.casino.open
    return o and o.blackjack
  end
  chips(1000)
  p0 = counts()
  T.check(deal({ c(10), c(10, 2), c(QUEEN, 3), c(7, 4) }) and Bj.stand(s) and S.phase == "dealer" and chips() == 900,
    "(a win decided, the cards still turning over)")
  local written = { money = s.money }
  local banked = Cs.settleAll(s, written)
  T.check(banked == 200 and chips() == 1100 and s.money == cash and written.money == cash and counts() == p0 + 1
    and S.phase == "dealer" and held() == nil,
    "the game saving: a decided round paid in chips and counted now, the save's Pokédollars as they were; the window still to show it")
  paid = Bj.collect(s)
  T.check(paid == 200 and chips() == 1100 and counts() == p0 + 1 and S.phase == "done", "then its collect: the same win, nothing paid or counted again")
  T.check(Cs.settleAll(s, written) == 0 and chips() == 1100 and written.money == cash, "nothing open: settleAll does nothing")
  -- a hand in play isn't taken from the player: its stake is in the save, given back if that save is loaded
  chips(1000)
  T.check(deal({ c(10), c(5, 2), c(6, 3), c(6, 4), c(2), c(KING) }) and S.phase == "player" and held() == 100,
    "a hand in play: its stake (chips) kept in the save")
  T.check(Cs.settleAll(s, written) == 0 and S.phase == "player" and chips() == 900 and written.money == cash and held() == 100,
    "the game saving: the hand left to the player, its stake kept")
  Bj.hit(s)
  Bj.settle(s)
  T.check(chips() == 900 and held() == nil and counts() == p0 + 2, "(played on: 18 against 21, lost; nothing held)")
  store.data.casino.open = { blackjack = 100 }
  chips(900)
  T.check(Cs.settleAll(s) == 100 and chips() == 1000 and held() == nil and s.money == cash,
    "that save loaded: the hand isn't there to finish, its stake given back in chips")
  T.check(Cs.settleAll(s) == 0 and chips() == 1000, "(once)")
  store.data.casino.open = { blackjack = 200 }
  Bj.settle(s)
  T.check(chips() == 1200 and held() == nil and counts() == p0 + 2, "(or as the table opens: given back, not counted as a round)")

  -- ------- money conserved: thousands of rounds played at random
  do
    local seed = 4242
    local function lcg(n)
      seed = (seed * 48271) % 2147483647
      if not n then return seed / 2147483647 end
      return math.floor(seed / 2147483647 * n) + 1
    end
    local pick = 99
    local function coin(n)
      pick = (pick * 16807) % 2147483647
      return pick % n + 1
    end
    H.rng(lcg)
    local bad, seen = 0, {}
    local acts = { "hit", "stand", "double", "split" }
    for i = 1, 6000 do
      chips((i % 7 == 0) and 15 or 30000)
      local m0 = chips()
      local stake = Bj.STAKES[coin(3)]
      if Bj.deal(s, stake) then
        local guard = 0
        while S.phase == "player" and guard < 60 do
          guard = guard + 1
          local a = acts[coin(4)]
          local can = Bj.can(a, s)
          local did = Bj[a](s)
          if did ~= can then bad = bad + 1 end
        end
        if S.phase ~= "dealer" then bad = bad + 1 end
        if chips() ~= m0 - S.staked then bad = bad + 1 end
        local sum, staked = 0, 0
        for h = 1, S.n do
          local hand = S.hands[h]
          local tt = Bj.total(hand.cards)
          sum, staked = sum + hand.paid, staked + hand.stake
          seen[hand.result] = true
          if (tt > 21) ~= (hand.result == "bust") then bad = bad + 1 end
          local wantPaid = hand.result == "win" and hand.stake * 2 or (hand.result == "push" and hand.stake
            or (hand.result == "blackjack" and hand.stake + math.floor(hand.stake * 3 / 2) or 0))
          if hand.paid ~= wantPaid then bad = bad + 1 end
        end
        local dt = Bj.total(S.dealer.cards)
        if #S.dealer.cards > 2 and Bj.total(S.dealer.cards, #S.dealer.cards - 1) >= 17 then bad = bad + 1 end
        if sum ~= S.paid or staked ~= S.staked then bad = bad + 1 end
        if dt < 17 and #S.dealer.cards > 2 then bad = bad + 1 end
        Bj.collect(s)
        if chips() ~= m0 - S.staked + S.paid then bad = bad + 1 end
      elseif chips() ~= m0 then
        bad = bad + 1
      end
      if s.money ~= cash then bad = bad + 1 end
    end
    T.eq(bad, 0, "6,000 rounds at random: the chips, the pays and the dealer's rule hold in every one, the Pokédollars untouched")
    T.check(seen.win and seen.lose and seen.push and seen.blackjack and seen.bust, "every result came up")
    H.rng(nil)
  end

  -- ------- the shoe and the count (Murder's Count's Murkrows): Hi-Lo over every card seen, the hole card once it's
  -- turned, a fresh shoe at the cut card, a random count when the player sits down
  do
    chips(1000000)
    -- (sat down at random: the count isn't always the same)
    local counts0, lefts = {}, {}
    for _ = 1, 24 do
      Bj.sit()
      counts0[Bj.count()] = true
      lefts[Bj.left()] = true
    end
    local nc, nl = 0, 0
    for _ in pairs(counts0) do nc = nc + 1 end
    for _ in pairs(lefts) do nl = nl + 1 end
    T.check(nc >= 3 and nl >= 6, ("sitting down: the shoe already dealt into, the count somewhere (%d counts, %d depths in 24)"):format(nc, nl))
    T.check(Bj.left() >= 104 - Bj.BURN and Bj.left() <= 104, "sitting down: at most Bj.BURN cards gone (" .. Bj.left() .. " left)")
    -- (no cards burnt: the count from 0, then every card the rounds showed)
    Bj.sit(0)
    T.check(Bj.count() == 0 and Bj.left() == 104, "a fresh shoe: the count 0, 104 cards")
    -- the hole card: not counted until it's turned
    local h = Bj.hilo
    Bj.stacked = { c(5), c(9, 2), c(6, 3), c(2, 4) }
    Bj.deal(s, 10)
    T.check(S.phase == "player" and S.countFrom == 0, "the count before the round is kept (countFrom)")
    T.eq(Bj.count(), h(c(5)) + h(c(9, 2)) + h(c(6, 3)), "dealt: the two cards and the dealer's up card counted, not the hole card")
    Bj.stand(s)
    T.eq(Bj.count(), h(c(5)) + h(c(9, 2)) + h(c(6, 3)) + h(c(2, 4)) + (function()
      local n = 0
      for i = 3, #S.dealer.cards do n = n + h(S.dealer.cards[i]) end
      return n
    end)(), "the hand done: the hole card turned and counted, the dealer's draws too")
    Bj.collect(s)
    T.check(h(c(2)) == 1 and h(c(6)) == 1 and h(c(7)) == 0 and h(c(9)) == 0 and h(c(10)) == -1 and h(c(KING)) == -1
      and h(c(A)) == -1, "Hi-Lo: 2-6 +1, 7-9 0, a ten-card or an Ace -1")
    -- hundreds of rounds at random: the count is always Hi-Lo over what showed since the last fresh shoe
    local want, bad, fresh, deepest = Bj.count(), 0, 0, 0
    for _ = 1, 400 do
      deepest = math.max(deepest, 104 - Bj.left())
      Bj.deal(s, 5)
      if S.shuffled then
        fresh = fresh + 1
        want = 0
      end
      if S.countFrom ~= want then bad = bad + 1 end
      local steps = 0
      while S.phase == "player" and steps < 12 do
        local acts = { "hit", "stand", "double", "split" }
        local a = acts[Cs.rng(4)]
        if Bj.can(a, s) then Bj[a](s) end
        steps = steps + 1
      end
      if S.phase == "player" then Bj.settle(s) end
      for i = 1, S.n do
        for _, card in ipairs(S.hands[i].cards) do want = want + h(card) end
      end
      for _, card in ipairs(S.dealer.cards) do want = want + h(card) end
      if Bj.count() ~= want then bad = bad + 1 end
      Bj.collect(s)
    end
    T.eq(bad, 0, "400 rounds: the count is Hi-Lo over every card shown since the fresh shoe, before and after each round")
    T.check(fresh >= 8, ("the cut card: a fresh shoe %d times in 400 rounds"):format(fresh))
    T.check(deepest >= Bj.CUT and deepest < 104, ("the shoe dealt to its cut card (as deep as %d cards) and never run dry"):format(deepest))
  end

  -- ------- the return: 200,000 hands of the basic strategy, the shoe dealt to its cut card
  do
    local seed = 20261204
    local function lcg(n)
      seed = (seed * 48271) % 2147483647
      if not n then return seed / 2147483647 end
      return math.floor(seed / 2147483647 * n) + 1
    end
    H.rng(lcg)
    local function decide()
      local cards = S.hands[S.active].cards
      local up = Bj.value(S.dealer.cards[1])
      local total, isSoft = Bj.total(cards)
      local two = #cards == 2
      if two and S.n == 1 and Cs.rankOf(cards[1]) == Cs.rankOf(cards[2]) then
        local v = Bj.value(cards[1])
        if v == 11 or v == 8 or (v == 9 and up ~= 7 and up <= 9) or (v == 7 and up <= 7) or (v == 6 and up <= 6)
          or (v == 4 and (up == 5 or up == 6)) or ((v == 2 or v == 3) and up <= 7) then
          return "split"
        end
      end
      if isSoft then
        if total >= 19 then return "stand" end
        if total == 18 then
          if up >= 3 and up <= 6 then return two and "double" or "stand" end
          return up <= 8 and "stand" or "hit"
        end
        if total == 17 then return (two and up >= 3 and up <= 6) and "double" or "hit" end
        if total >= 15 then return (two and up >= 4 and up <= 6) and "double" or "hit" end
        return (two and up >= 5 and up <= 6) and "double" or "hit"
      end
      if total >= 17 then return "stand" end
      if total >= 13 then return up <= 6 and "stand" or "hit" end
      if total == 12 then return (up >= 4 and up <= 6) and "stand" or "hit" end
      if total == 11 then return (two and up <= 10) and "double" or "hit" end
      if total == 10 then return (two and up <= 9) and "double" or "hit" end
      if total == 9 then return (two and up >= 3 and up <= 6) and "double" or "hit" end
      return "hit"
    end
    local HANDS = tonumber(os.getenv("BJ_HANDS")) or 200000
    local staked, got, naturals, splits, doubles = 0, 0, 0, 0, 0
    for _ = 1, HANDS do
      chips(50000)
      Bj.deal(s, 10)
      while S.phase == "player" do
        local a = decide()
        if a == "split" then splits = splits + 1 elseif a == "double" then doubles = doubles + 1 end
        Bj[a](s)
      end
      if S.hands[1].natural then naturals = naturals + 1 end
      Bj.collect(s)
      staked, got = staked + S.staked, got + S.paid
    end
    H.rng(nil)
    local back = got / staked
    local edge = (staked - got) / (HANDS * 10)
    print(("blackjack: %d hands of the basic strategy: %.2f%% back of what was staked (the house's edge %.2f%% of the first stake); "
      .. "blackjacks %.2f%%, doubles %.1f%%, splits %.1f%%"):format(HANDS, back * 100, edge * 100, naturals / HANDS * 100,
      doubles / HANDS * 100, splits / HANDS * 100))
    T.check(back >= 0.96 and back <= 1.005, ("the return over %d hands: %.2f%%"):format(HANDS, back * 100))
    T.check(naturals / HANDS > 0.044 and naturals / HANDS < 0.051, ("blackjacks about 1 in 21 (%.2f%%)"):format(naturals / HANDS * 100))
  end

  -- ------- the window
  local STAKE_DOWN, STAKE_UP, DEAL, HIT, STAND, DOUBLE, SPLIT = 4001, 4002, 4003, 4011, 4012, 4013, 4014
  chips(5000)
  Bj.last = nil
  local W, sub = H.open("blackjack")
  T.check(sub ~= nil and sub.look == H.env.ck.STAGE.cards and sub.state ~= nil, "the window opens in the Casino, on the cards' stage")
  local st = sub.state
  H.draw(W, false, 40)
  T.check(st.phase == "bet" and st.stake == 100, "it opens at the stake's choice (100 R-Chips)")
  T.check(H.hasHit(STAKE_DOWN) and H.hasHit(STAKE_UP) and H.hasHit(DEAL) and not H.hasHit(HIT), "betting: the stake's arrows and Deal")
  T.check(H.hasHit(9100), "the way back is on the screen")
  -- by buttons: the stake, a deal, two hits, a stand
  H.go(W, "right")
  T.eq(st.stake, 200, "Right: the stake up")
  H.go(W, "left")
  H.go(W, "left")
  T.eq(st.stake, 50, "Left: the stake down")
  H.go(W, "up")
  T.eq(st.stake, 100, "Up: the stake up")
  T.check(sub.input(H.input({ "b" }), H.NONE) == false, "B between rounds: back to the Casino (not used)")
  local m0 = chips()
  local p1 = counts()
  Bj.stacked = { c(5), c(9, 2), c(6, 3), c(7, 4), c(4, 2), c(5, 4), c(2) }
  H.press(W, "a")
  T.check(st.phase == "deal" and chips() == m0 - 100 and S.phase == "player", "A: dealt, the stake taken")
  H.draw(W, false, 3)
  T.check(not H.hasHit(DEAL) and not H.hasHit(HIT), "while the cards are dealt: nothing to press")
  T.check(sub.input(H.input({ "b" }), H.NONE) == true and H.press(W, "b") and W.state.sub == sub, "B in a hand: not a way out")
  H.pass(1.6, W)
  T.eq(st.phase, "player", "the cards are down: the player's turn")
  T.check(H.hasHit(HIT) and H.hasHit(STAND) and H.hasHit(DOUBLE) and not H.hasHit(SPLIT), "Hit, Stand, Double; no Split without a pair")
  T.eq(st.focus, 1, "the focus starts on Hit")
  H.press(W, "a")
  T.check(st.phase == "wait" and #S.hands[1].cards == 3, "A: a hit, its card on the way")
  H.press(W, "a")
  T.eq(#S.hands[1].cards, 3, "a press while a card is on its way does nothing")
  H.pass(0.7, W)
  T.check(st.phase == "player" and not H.hasHit(DOUBLE), "after a hit: no Double")
  H.go(W, "right")
  T.eq(st.focus, 2, "Right: Stand")
  H.go(W, "right")
  T.eq(st.focus, 2, "Right again: Double and Split are passed over, nothing past them")
  H.go(W, "left")
  H.press(W, "a")
  H.pass(0.7, W)
  T.check(st.phase == "player" and Bj.total(S.hands[1].cards) == 20, "another hit: 20")
  H.go(W, "right")
  H.press(W, "a")
  T.check(S.phase == "dealer" and st.phase == "dealer" and chips() == m0 - 100, "A on Stand: the dealer's turn, nothing paid yet")
  H.draw(W, false, 2)
  T.check(not H.hasHit(HIT) and not H.hasHit(DEAL), "the dealer's turn: nothing to press")
  H.pass(3, W)
  T.check(st.phase == "done" and S.phase == "done" and chips() == m0 + 100, "the cards shown: the win collected (" .. chips() .. ")")
  T.check(counts() == p1 + 1 and st.popAt[1] and S.hands[1].result == "win" and st.resultAt, "counted once, the result pops, the banner comes")
  H.draw(W, false, 2)
  T.check(H.hasHit(DEAL) and H.hasHit(STAKE_UP), "after the round: Deal and the stake again")
  T.check(sub.input(H.input({ "b" }), H.NONE) == false, "B after the round: back")
  -- (again at the same stake with one press)
  Bj.stacked = { c(A), c(9, 2), c(KING, 3), c(7, 4) }
  H.press(W, "a")
  T.check(st.phase == "deal" and chips() == m0, "A: dealt again at the same stake")
  H.pass(3.2, W)
  T.check(st.phase == "done" and chips() == m0 + 250 and st.natural, "a blackjack shown and paid 3 to 2")
  -- by taps, upright: a split, a double on the first hand, the second hit to a bust
  H.pass(1, W, true)
  m0 = chips()
  Bj.stacked = { c(8), c(10, 2), c(8, 3), c(7, 4), c(3, 2), c(A, 4), c(9), c(4), c(KING, 3) }
  W.tap(STAKE_UP)
  T.check(st.stake == 200 and st.phase == "bet", "a tap on the stake's arrow (the table cleared)")
  W.tap(STAKE_DOWN)
  W.tap(DEAL)
  T.check(st.phase == "deal" and chips() == m0 - 100, "a tap on Deal")
  H.pass(1.6, W, true)
  T.check(st.phase == "player" and st.cols == 2, "upright: the buttons in two rows")
  T.check(H.hasHit(HIT) and H.hasHit(STAND) and H.hasHit(DOUBLE) and H.hasHit(SPLIT), "a pair: all four buttons")
  H.go(W, "down")
  T.eq(st.focus, 3, "Down: the second row (Double)")
  H.go(W, "right")
  T.eq(st.focus, 4, "Right: Split")
  H.go(W, "up")
  T.eq(st.focus, 2, "Up: Stand")
  W.tap(SPLIT)
  T.check(S.n == 2 and chips() == m0 - 200 and st.phase == "wait", "a tap on Split: two hands, the stake again")
  H.pass(1, W, true)
  T.check(st.phase == "player" and st.active == 1 and not H.hasHit(SPLIT), "the first hand in play; no second split")
  W.tap(DOUBLE)
  T.check(S.hands[1].doubled and chips() == m0 - 300, "a tap on Double")
  H.pass(1, W, true)
  T.check(st.phase == "player" and st.active == 2, "the second hand in play")
  W.tap(HIT)
  H.pass(0.8, W, true)
  W.tap(HIT)
  H.pass(0.8, W, true)
  T.check(S.hands[2].result == "bust" and st.popAt[2], "the second hand busts: told as its card lands")
  H.pass(3, W, true)
  T.check(st.phase == "done" and chips() == m0 + 100, "the round: a doubled win and a bust (" .. chips() .. ")")
  H.pass(3, W, true)
  T.check(not st.resultAt, "the banner goes by itself")
  -- no chips: Deal says why, nothing taken
  chips(0)
  H.draw(W, true, 2)
  T.check(H.hasHit(DEAL), "no chips: Deal still takes a tap")
  W.tap(DEAL)
  T.check(st.phase == "done" and chips() == 0 and s.money == cash and st.toast ~= nil, "and says there aren't enough chips")
  -- (the stake never past the chips held)
  chips(150)
  for _ = 1, 8 do H.go(W, "right") end
  T.check(st.stake <= 100, "the stake stops at what the chips cover (" .. st.stake .. ")")
  -- the chips can't cover a double: dimmed, a press says why
  chips(100)
  Bj.stacked = { c(5), c(9, 2), c(6, 3), c(7, 4), c(4, 2) }
  for _ = 1, 8 do H.go(W, "left") end
  T.eq(st.stake, 1, "the stake down to 1 chip")
  for _ = 1, 6 do H.go(W, "right") end
  T.eq(st.stake, 100, "the stake back at 100 chips")
  st.toast = nil
  H.press(W, "a")
  H.pass(1.6, W)
  T.check(st.phase == "player" and chips() == 0, "a hand with no chips left")
  H.go(W, "right")
  H.go(W, "right")
  T.eq(st.focus, 3, "Double can be reached")
  H.press(W, "a")
  T.check(st.toast ~= nil and #S.hands[1].cards == 2 and st.phase == "player", "A on it: refused, the reason shown")
  -- closed mid-hand (the way back): the hand stands, the dealer plays, the round is paid
  local plays = counts()
  W.tap(9100)
  T.check(W.state.sub == nil and S.phase == "done" and counts() == plays + 1, "the way back in a hand: settled")
  T.eq(chips(), S.paid, "and paid what it came to")
  -- closed in the dealer's turn (a win decided, not yet shown): paid all the same
  chips(5000)
  W, sub = H.open("blackjack")
  st = sub.state
  H.draw(W, false, 20)
  Bj.stacked = { c(10), c(10, 2), c(QUEEN, 3), c(7, 4) }
  W.tap(DEAL)
  H.pass(1.7, W)
  W.tap(STAND)
  T.check(st.phase == "dealer" and chips() == 4900, "a win decided, the cards still turning")
  W.close()
  T.eq(chips(), 5100, "the window closed: the win is paid")
  -- a window opened on a round left open: settled first
  T.check(deal({ c(10), c(10, 2), c(9, 3), c(7, 4) }) and S.phase == "player", "a round left open")
  W, sub = H.open("blackjack")
  st = sub.state
  T.check(S.phase == "done" and st.phase == "bet", "a new window settles it before anything")

  -- every size: each phase drawn, the hits there
  chips(5000)
  for _, size in ipairs({ { 258, 94 }, { 198, 94 }, { 158, 196 }, { 114, 126 } }) do
    local w, h = size[1], size[2]
    local name = w .. " x " .. h
    W, sub = H.open("blackjack")
    st = sub.state
    H.drawIn(sub, w, h, 30)
    T.check(H.hasHit(DEAL) and H.hasHit(STAKE_DOWN), name .. ": betting")
    for i = 1, #K.hits do
      local hit = K.hits[i]
      if hit.kind == "win" and hit.arg >= 4001 and hit.arg <= 4003 then
        T.check(hit[4] / K.sc >= 9 and hit[3] / K.sc >= 20, ("%s: the stake's arrows and Deal big enough (%.1f x %.1f)"):format(name,
          hit[3] / K.sc, hit[4] / K.sc))
      end
    end
    Bj.stacked = { c(8), c(10, 2), c(8, 3), c(7, 4), c(3, 2), c(A, 4), c(9), c(4), c(KING, 3) }
    sub.tap(DEAL)
    H.drawIn(sub, w, h, 100)
    T.check(st.phase == "player" and H.hasHit(HIT) and H.hasHit(SPLIT), name .. ": the player's turn")
    for i = 1, #K.hits do
      local hit = K.hits[i]
      if hit.kind == "win" and hit.arg > 4010 and hit.arg <= 4014 then
        -- (a hit is kept in window pixels)
        local bw, bh = hit[3] / K.sc, hit[4] / K.sc
        T.check(bh >= 9 and bw >= 20, ("%s: a button big enough for a finger (%.1f x %.1f)"):format(name, bw, bh))
      end
    end
    sub.tap(SPLIT)
    H.drawIn(sub, w, h, 60)
    sub.tap(STAND)
    H.drawIn(sub, w, h, 10)
    sub.tap(STAND)
    H.drawIn(sub, w, h, 240)
    T.check(st.phase == "done" and H.hasHit(DEAL), name .. ": the round shown to its end")
    W.close()
  end

  -- garbage: betting, a hand in play, and whole rounds (the deal, the dealer's turn, the results, the sweep)
  chips(50000)
  W, sub = H.open("blackjack")
  st = sub.state
  H.draw(W, false, 200)
  local kb = H.garbageOf(120, function() H.draw(W, false) end)
  T.check(kb < 0.3, ("the draw while betting: %.2f KB a frame"):format(kb))
  Bj.stacked = { c(5), c(9, 2), c(6, 3), c(7, 4), c(4, 2), c(5, 4), c(2) }
  W.tap(DEAL)
  H.draw(W, false, 200)
  T.eq(st.phase, "player", "a hand in play")
  kb = H.garbageOf(120, function() H.draw(W, false) end)
  T.check(kb < 0.3, ("the draw in a hand: %.2f KB a frame"):format(kb))
  kb = H.garbageOf(120, function() H.draw(W, true) end)
  T.check(kb < 0.3, ("the draw in a hand, upright: %.2f KB a frame"):format(kb))
  local rounds = 0
  local function play()
    if st.phase == "player" then
      if Bj.total(S.hands[S.active].cards) < 12 then W.tap(HIT) else W.tap(STAND) end
    elseif st.phase == "bet" or st.phase == "done" then
      local was = st.phase
      W.tap(DEAL)
      if st.phase ~= was then rounds = rounds + 1 end
    end
    H.draw(W, false)
  end
  for _ = 1, 900 do play() end
  -- (whole rounds take a great many paths through the draw, and LuaJIT's traces land on the heap: in some runs
  -- its cache fills and the traces are made again and again, 100 to 300 KB every 300 frames for as long as
  -- it's watched, in others none. Measured with the compiler off: what the window itself makes. BJ_KB=1
  -- prints the reading with it on as well)
  local jitOn = jit and jit.status and jit.status()
  if os.getenv("BJ_KB") then print(("blackjack: whole rounds with the JIT on: %.2f KB a frame"):format(H.garbageOf(900, play))) end
  if jit then jit.off() end
  kb = H.garbageOf(900, play)
  if jit and jitOn then jit.on() end
  if os.getenv("BJ_KB") then print(("blackjack: whole rounds with the JIT off: %.3f KB a frame"):format(kb)) end
  T.check(kb < 0.3 and rounds > 8, ("whole rounds, dealt and shown: %.2f KB a frame (%d rounds)"):format(kb, rounds))
  -- the Murkrows: once the birds have landed, one on a perch for each point of the count over -8 (24 at most)
  H.draw(W, false, 120)
  local fl = sub.flock
  local perched = 0
  for i = 1, #fl.perch do if fl.perch[i].mode == 2 then perched = perched + 1 end end
  local shown = fl.count(H.now())
  T.check(type(fl) == "table" and perched == math.max(0, math.min(24, 8 + shown)),
    ("the rafters: %d Murkrows for a count of %d"):format(perched, shown))
  T.eq(shown, Bj.count(), "the count the table shows is the model's once every card is turned")
  W.close()
  T.check(S.phase == "done" or S.phase == "bet", "closed: nothing left open")

  -- its sounds and its words
  local missing, named = H.sounds("blackjack")
  T.check(named >= 6 and #missing == 0, "every sound is queued as it opens (missing: " .. table.concat(missing, ", ") .. ")")
  missing, named = H.words({ "src/apps/casino_blackjack.lua", "src/casino/blackjack.lua" }, { "blackjack", "hint", "reason" })
  for _, why in ipairs({ "money", "stake", "busy", "phase", "cards" }) do
    named = named + 1
    if not H.en["reason.blackjack." .. why] then missing[#missing + 1] = "reason.blackjack." .. why end
  end
  T.check(named >= 20 and #missing == 0, "its words are in English (missing: " .. table.concat(missing, ", ") .. ")")
  T.eq(s.money, cash, "the whole table played in R-Chips: the player's Pokédollars never touched")
  chips(5000)
end
