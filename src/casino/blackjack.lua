-- Murder's Count, the Casino's blackjack table against the dealer (its window is src/apps/casino_blackjack.lua; Honchkrow
-- deals, Murkrows keep the count from the rafters). One player, a two-deck shoe dealt down to a cut card (Bj.CUT
-- cards) and shuffled again before the next deal; a player sitting down (Bj.sit) finds a fresh shoe with a few hands
-- already dealt from it (0 to Bj.BURN cards: the count starts somewhere, and it's true). The count is Hi-Lo over every
-- card seen face up: 2-6 +1, 7-9 0, a ten-card or an Ace -1 (the hole card once it's turned). Face cards count 10, an Ace 1 or 11. A blackjack --
-- an Ace and a ten-card as the first two -- pays 3 to 2 (down to a whole chip: a 1-chip blackjack pays 2 back, a 3-chip one 7), a win 1 to 1, a push returns
-- the stake. The dealer stands on every 17 (a soft one too) and peeks under an Ace or a ten-card: a dealer's
-- blackjack ends the hand at once (the player's own then pushes), so a double or a split is never lost to it.
-- The player may hit, stand, double (a hand's first two cards, after a split too: the stake again, one card,
-- and the hand stands) and split a pair of one rank, once (the stake again; split Aces get one card each and
-- stand; 21 on a split hand is not a blackjack). 21 stands by itself. No insurance, no surrender (so nothing is
-- ever halved but the 3 to 2: a double or a split is the stake again, whole chips at any stake).
--
-- Money (R-Chips, Cs.money / take / pay; never the player's Pokédollars): the stake is taken at the deal, the extra at a double or a split. When the player's last hand is
-- done the dealer's whole play is drawn here and the round is decided (phase "dealer"); the win is held until
-- the window has turned the cards over and calls Bj.collect, which pays it and counts the round once
-- (Cs.record "blackjack"). A window closed mid-hand calls Bj.settle: every open hand stands, the dealer plays,
-- the round is paid.
--
--   Bj = blackjack(Cs, deps)   (Cs.blackjack)
--   Bj.STAKES   { 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000 } R-Chips ; Bj.MIN, Bj.MAX (any whole stake
--               between them is taken) ; Bj.DECKS 2 ; Bj.CUT 78 (the cut card) ; Bj.BURN 70
--   Bj.sit(burn)  a fresh shoe and 0..Bj.BURN cards dealt from it before the player sat down (the window, as it
--               opens; not while a hand is in play; burn: that many, for tests)
--   Bj.count() -> the running count (Hi-Lo) of every card seen from this shoe ; Bj.hilo(card) -> +1, 0, -1 ;
--   Bj.left() -> cards left in the shoe
--   Bj.value(card) -> 2..11 (an Ace 11) ; Bj.total(cards, n) -> total, soft   (the first n cards, all without
--               n; soft: an Ace counted 11)
--   Bj.fit(s, stake) -> the biggest of Bj.STAKES no more than `stake` and the chips held, or nil (not even Bj.MIN)
--   Bj.deal(s, stake) -> true | false, reason      a round starts: the stake taken, two cards each (the
--               player, the dealer's shown one, the player, the dealer's hole card). A round already decided
--               is collected first. Bj.last = the stake last dealt at
--   Bj.can(action, s) -> true | false, reason      "deal" | "hit" | "stand" | "double" | "split"
--   Bj.hit(s) ; Bj.stand(s) ; Bj.double(s) ; Bj.split(s) -> true | false, reason   (the hand in play)
--   Bj.state() -> the round (one table, kept: read it, don't change it)
--       phase   "bet" (no round yet) | "player" (a hand in play) | "dealer" (decided: the win held) |
--               "done" (collected)
--       n, hands[1..n] = { cards = { 1..52 ... }, stake, doubled, split (from a split), natural (a blackjack),
--               done, result ("win" | "lose" | "push" | "blackjack" | "bust"; a bust as it happens, the rest
--               when the round is decided), paid }
--       active  the hand in play (0: none) ; dealer = { cards } (1 the shown card, 2 the hole card) ;
--       hidden  the hole card not yet to be shown (phase "player") ; peeked (the dealer looked under an Ace
--               or a ten-card) ; dealerNatural ; dealerBust
--       stake (each hand's, before a double) ; staked, paid (the round's) ; tickets (Cs.record's)
--       countFrom  the count before this round's first card (the window adds each card as it shows it) ;
--       shuffled   this round's deal began a fresh shoe (the cut card came out)
--   Bj.collect(s) -> paid, tickets   pays the decided round and counts it, once (0, 0 without one)
--   Bj.settle(s) -> paid, tickets    a round still open: the hands stand, the dealer plays; then collect
--   Bj.bank(s) -> paid   the game saving (Cs.settleAll): a decided round paid and counted at once (Bj.collect then
--               returns the same, paying nothing again); a hand in play left as it is -- its stake (chips) is kept
--               in the save (Cs.hold "blackjack" from the deal to the payment), and a model that finds it there with
--               no round of its own (that save loaded) gives it back (Cs.void: here, at a deal and at settle)
--   Bj.stacked  a test's seam: a list of cards put on top of the next shoe, in the order they are drawn
--               (player, dealer, player, the hole card, then each card as it's asked for); cleared when used
--   reasons: lang/*.lua "reason.blackjack.<reason>": "money" (the chips held can't cover it), "stake" (not a
--       stake the table takes), "busy" (a hand is in play), "phase" (no hand in play), "cards" (not on these
--       cards: a double past the first two, a split of no pair or a second split)

local floor = math.floor

local STAKES = { 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000 }
local MIN, MAX, DECKS = 1, 5000, 2
local CUT, BURN = 78, 70

return function(Cs, deps)
  local Bj = { STAKES = STAKES, MIN = MIN, MAX = MAX, DECKS = DECKS, CUT = CUT, BURN = BURN, last = nil, stacked = nil }

  local function value(card)
    local r = Cs.rankOf(card)
    if r == 14 then return 11 end
    return r > 10 and 10 or r
  end
  Bj.value = value
  function Bj.total(cards, n)
    local sum, aces = 0, 0
    for i = 1, n or #cards do
      local v = value(cards[i])
      if v == 11 then aces, sum = aces + 1, sum + 1 else sum = sum + v end
    end
    if aces > 0 and sum + 10 <= 21 then return sum + 10, true end
    return sum, false
  end
  local total = Bj.total

  -- the round: one table and two hands, used again each deal
  local function newHand() return { cards = {}, stake = 0, doubled = false, split = false, natural = false, done = false, result = nil, paid = 0 } end
  local H1, H2 = newHand(), newHand()
  local S = { phase = "bet", n = 0, hands = {}, active = 0, dealer = { cards = {} }, hidden = false, peeked = false,
              dealerNatural = false, dealerBust = false, stake = 0, staked = 0, paid = 0, tickets = 0, countFrom = 0,
              shuffled = false }
  function Bj.state() return S end

  -- ------- the shoe and the count
  local function hilo(card)
    local r = Cs.rankOf(card)
    if r <= 6 then return 1 elseif r <= 9 then return 0 end
    return -1
  end
  Bj.hilo = hilo
  local shoe, top, count, sat = {}, 0, 0, false
  local function newShoe()
    Cs.shuffle(shoe, DECKS)
    top, count = 0, 0
  end
  local function seen(card)
    count = count + hilo(card)
    return card
  end
  -- (a card face down: counted when it's turned; the shoe run dry mid-round -- never at the cut card's depth, but
  -- a rule's a rule -- is shuffled again from the start)
  local function drawDown()
    if top >= #shoe then
      newShoe()
      S.shuffled = true
    end
    top = top + 1
    return shoe[top]
  end
  local function draw() return seen(drawDown()) end
  function Bj.count() return count end
  function Bj.left() return #shoe - top end
  function Bj.sit(burn)
    if S.phase == "player" then return false end
    newShoe()
    for _ = 1, burn or (Cs.rng(BURN + 1) - 1) do draw() end
    sat = true
    return true
  end
  local function clear(h, stake)
    local c = h.cards
    for i = #c, 1, -1 do c[i] = nil end
    h.stake, h.doubled, h.split, h.natural, h.done, h.result, h.paid = stake, false, false, false, false, nil, 0
  end

  -- every hand done: the dealer plays (only against a hand still standing), each hand is settled
  local function finish()
    local d = S.dealer.cards
    local live = false
    for i = 1, S.n do
      local h = S.hands[i]
      h.done = true
      if h.result ~= "bust" and not h.natural then live = true end
    end
    -- (the hole card turned: counted now -- a round is finished once)
    seen(d[2])
    if live and not S.dealerNatural then
      while total(d) < 17 do d[#d + 1] = draw() end
    end
    local dt = total(d)
    S.dealerBust = dt > 21
    local paid = 0
    for i = 1, S.n do
      local h = S.hands[i]
      if h.result == "bust" then
        h.paid = 0
      elseif h.natural then
        if S.dealerNatural then h.result, h.paid = "push", h.stake
        else h.result, h.paid = "blackjack", h.stake + floor(h.stake * 3 / 2) end
      elseif S.dealerNatural then
        h.result, h.paid = "lose", 0
      else
        local t = total(h.cards)
        if dt > 21 or t > dt then h.result, h.paid = "win", h.stake * 2
        elseif t == dt then h.result, h.paid = "push", h.stake
        else h.result, h.paid = "lose", 0 end
      end
      paid = paid + h.paid
    end
    S.paid, S.phase, S.hidden, S.active = paid, "dealer", false, 0
  end
  -- the next hand still to play (21 stands by itself), or the round's end
  local function advance()
    for i = 1, S.n do
      local h = S.hands[i]
      if not h.done and total(h.cards) >= 21 then h.done = true end
      if not h.done then
        S.active = i
        return
      end
    end
    finish()
  end

  function Bj.fit(s, stake)
    local most = math.min(tonumber(stake) or 0, Cs.money(s))
    for i = #STAKES, 1, -1 do
      if STAKES[i] <= most then return STAKES[i] end
    end
    return nil
  end

  function Bj.deal(s, stake)
    if S.phase == "player" then return false, "busy" end
    if S.phase == "dealer" then Bj.collect(s) end
    Cs.void(s, "blackjack")
    stake = floor(tonumber(stake) or 0)
    if stake < MIN or stake > MAX then return false, "stake" end
    if not Cs.take(s, stake) then return false, "money" end
    Cs.hold("blackjack", stake)
    -- (the cut card out: a fresh shoe first; a player who never sat down is sat now)
    S.shuffled = false
    if not sat then Bj.sit() end
    if top >= CUT or #shoe - top < 20 then
      newShoe()
      S.shuffled = true
    end
    local rig = Bj.stacked
    if rig then
      for i = 1, #rig do shoe[top + i] = rig[i] end
      Bj.stacked = nil
    end
    S.countFrom = count
    clear(H1, stake)
    clear(H2, stake)
    local d = S.dealer.cards
    for i = #d, 1, -1 do d[i] = nil end
    S.hands[1], S.hands[2], S.n = H1, nil, 1
    S.stake, S.staked, S.paid, S.tickets = stake, stake, 0, 0
    S.dealerBust = false
    Bj.last = stake
    H1.cards[1] = draw()
    d[1] = draw()
    H1.cards[2] = draw()
    d[2] = drawDown()
    -- (the peek: under an Ace or a ten-card)
    S.peeked = value(d[1]) >= 10
    S.dealerNatural = S.peeked and total(d) == 21
    H1.natural = total(H1.cards) == 21
    if S.dealerNatural or H1.natural then
      finish()
    else
      S.phase, S.active, S.hidden = "player", 1, true
    end
    return true
  end

  local function hand()
    if S.phase ~= "player" then return nil end
    return S.hands[S.active]
  end
  function Bj.can(action, s)
    if action == "deal" then
      if S.phase == "player" then return false, "busy" end
      if Cs.money(s) < MIN then return false, "money" end
      return true
    end
    local h = hand()
    if not h then return false, "phase" end
    if action == "hit" or action == "stand" then return true end
    if action == "double" then
      if #h.cards ~= 2 then return false, "cards" end
    elseif action == "split" then
      if S.n ~= 1 or #h.cards ~= 2 or Cs.rankOf(h.cards[1]) ~= Cs.rankOf(h.cards[2]) then return false, "cards" end
    else
      return false, "phase"
    end
    if Cs.money(s) < S.stake then return false, "money" end
    return true
  end

  function Bj.hit(s)
    local h = hand()
    if not h then return false, "phase" end
    h.cards[#h.cards + 1] = draw()
    if total(h.cards) > 21 then h.result, h.done = "bust", true end
    advance()
    return true
  end
  function Bj.stand(s)
    local h = hand()
    if not h then return false, "phase" end
    h.done = true
    advance()
    return true
  end
  function Bj.double(s)
    local ok, why = Bj.can("double", s)
    if not ok then return false, why end
    local h = hand()
    if not Cs.take(s, S.stake) then return false, "money" end
    h.stake, h.doubled, S.staked = h.stake + S.stake, true, S.staked + S.stake
    Cs.hold("blackjack", S.staked)
    h.cards[#h.cards + 1] = draw()
    if total(h.cards) > 21 then h.result = "bust" end
    h.done = true
    advance()
    return true
  end
  function Bj.split(s)
    local ok, why = Bj.can("split", s)
    if not ok then return false, why end
    if not Cs.take(s, S.stake) then return false, "money" end
    local aces = Cs.rankOf(H1.cards[1]) == 14
    S.staked = S.staked + S.stake
    Cs.hold("blackjack", S.staked)
    S.hands[2], S.n = H2, 2
    H1.split, H2.split = true, true
    H2.cards[1] = H1.cards[2]
    H1.cards[2] = draw()
    H2.cards[2] = draw()
    -- (split Aces: one card each, and they stand)
    if aces then H1.done, H2.done = true, true end
    advance()
    return true
  end

  -- (the game saving: a decided round paid and counted now -- collect then hands back the same --; a stake the
  -- save kept for a hand it had no way to finish given back. A hand still in play is left to the player)
  local banked = false
  function Bj.bank(s)
    if S.phase == "player" then return 0 end
    if S.phase ~= "dealer" then return Cs.void(s, "blackjack") end
    if banked then return 0 end
    banked = true
    Cs.hold("blackjack", nil)
    Cs.pay(s, S.paid)
    S.tickets = Cs.record("blackjack", S.staked, S.paid) or 0
    return S.paid
  end
  function Bj.collect(s)
    if S.phase ~= "dealer" then return 0, 0 end
    Bj.bank(s)
    S.phase, banked = "done", false
    return S.paid, S.tickets
  end
  function Bj.settle(s)
    if S.phase == "player" then finish() end
    if S.phase ~= "dealer" then Cs.void(s, "blackjack") end
    return Bj.collect(s)
  end

  return Bj
end
