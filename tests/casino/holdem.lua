-- The Casino's Texas Hold'em: run by tests/casino_test.lua (luajit mods/woob_os/tests/casino_test.lua firered holdem).
-- The hand evaluator (every category, kickers, the wheel, seven-card cases, against a second evaluator written
-- here and the known odds), the rules with the cards named and the opponents scripted (blinds, who acts first,
-- the least raise, an all-in for less not reopening the betting, a bet nobody called going back, side pots, a
-- split's odd chips, the rake, no flop no drop), sitting / leaving / a rebuy / the save, settle on a close, the
-- opponents (never reading a card they can't see, replaced when broke or rich), thousands of hands of four
-- computer players with every chip counted after every step (and every amount a whole R-Chip at the 1 / 2
-- table), the player's Pokédollars never touched, and the window by buttons and by taps through whole hands,
-- wide and upright, its garbage, sounds and words. Every amount here is R-Chips (H.chips: the chips held).
-- The Midnight Masquerade: the fourteen guests (a Pokémon each, its sprite and portraits there, the styles'
-- counts as they were), their words (every style's thirteen situations, three variants at least, short, never a
-- card named) and Meowscarada's; in the window their faces by what they do, a word about one action in three and
-- always the big moments, one guest at a time, the dealer's commentary (the deal, the streets, an all-in, the
-- showdown, who took it, the player's win and bust, a newcomer, idle), nothing said from the table's dice or by
-- the cards, every window shape laid out with nothing over anything else.
-- Seams (Hd._test): rig (the next deal's cards), brain (the opponents' actions), auto (seat 1 played by a style).
-- The window's (sub._test): guest / dealer (a line now), show (any words), dice (the talk's own), guests, host,
-- faces, layout.
-- CASINO_WORDS=<dir>: the new words (holdem.lua there) read as English by the mod too, until they're merged.

return function(H)
  local T, Cs, s, K, store = H.T, H.Cs, H.s, H.K, H.store
  local Hd = Cs.holdem
  T.check(type(Hd) == "table", "holdem: the model is there (Cs.holdem)")
  if type(Hd) ~= "table" then return end
  -- (the words still to be merged into lang/en.lua: the mod's own T reads them as English for this part)
  local unpatch
  do
    local Tm = H.env.T
    local dir = os.getenv("CASINO_WORDS")
    local chunk = dir and loadfile(dir .. "/holdem.lua")
    local ok, extra = pcall(chunk or error)
    if ok and type(extra) == "table" and Tm and Tm.has and not Tm.has("holdem.guest.1") then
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
  local floor, max, min = math.floor, math.max, math.min
  -- (HOLDEM_TELL=1 prints what was measured: the odds, each style's play, the garbage)
  local function tell(msg) if os.getenv("HOLDEM_TELL") then print("  holdem: " .. msg) end end
  local A, KING, QUEEN, JACK = 14, 13, 12, 11
  local SP, HE, DI, CL = 1, 2, 3, 4
  local function c(rank, suit) return Cs.card(rank, suit or SP) end
  local function ev(...)
    local cards = { ... }
    return Hd.evaluate(cards, #cards)
  end

  -- ------- the hand evaluator: every category
  local score, cat = ev(c(A, HE), c(KING, HE), c(QUEEN, HE), c(JACK, HE), c(10, HE))
  local royal = score
  T.eq(cat, 10, "a royal flush")
  score, cat = ev(c(9, CL), c(8, CL), c(7, CL), c(6, CL), c(5, CL))
  local sflush = score
  T.eq(cat, 9, "a straight flush")
  score, cat = ev(c(9, CL), c(9, HE), c(9, DI), c(9, SP), c(5, CL))
  local quads = score
  T.eq(cat, 8, "four of a kind")
  score, cat = ev(c(9, CL), c(9, HE), c(9, DI), c(5, SP), c(5, CL))
  local full = score
  T.eq(cat, 7, "a full house")
  score, cat = ev(c(A, DI), c(9, DI), c(7, DI), c(5, DI), c(2, DI))
  local flush = score
  T.eq(cat, 6, "a flush")
  score, cat = ev(c(9, CL), c(8, HE), c(7, DI), c(6, SP), c(5, CL))
  local straight = score
  T.eq(cat, 5, "a straight")
  score, cat = ev(c(9, CL), c(9, HE), c(9, DI), c(6, SP), c(5, CL))
  local trips = score
  T.eq(cat, 4, "three of a kind")
  score, cat = ev(c(9, CL), c(9, HE), c(6, DI), c(6, SP), c(5, CL))
  local twoPair = score
  T.eq(cat, 3, "two pair")
  score, cat = ev(c(9, CL), c(9, HE), c(7, DI), c(6, SP), c(5, CL))
  local pair = score
  T.eq(cat, 2, "a pair")
  score, cat = ev(c(A, CL), c(9, HE), c(7, DI), c(6, SP), c(5, CL))
  local high = score
  T.eq(cat, 1, "a high card")
  T.check(royal > sflush and sflush > quads and quads > full and full > flush and flush > straight and straight > trips
    and trips > twoPair and twoPair > pair and pair > high, "the categories in order")

  -- the wheel, and what isn't a straight
  score, cat = ev(c(A, CL), c(2, HE), c(3, DI), c(4, SP), c(5, CL))
  T.check(cat == 5 and score < ev(c(2, CL), c(3, HE), c(4, DI), c(5, SP), c(6, CL)) and score > trips,
    "the wheel (A-2-3-4-5) is a straight, the lowest")
  score, cat = ev(c(A, CL), c(2, CL), c(3, CL), c(4, CL), c(5, CL))
  T.check(cat == 9 and score < sflush and score > quads, "the wheel in one suit: a straight flush, five high")
  score, cat = ev(c(QUEEN, CL), c(KING, HE), c(A, DI), c(2, SP), c(3, CL))
  T.eq(cat, 1, "Q-K-A-2-3 isn't a straight")
  score, cat = ev(c(A, CL), c(KING, HE), c(QUEEN, DI), c(JACK, SP), c(10, CL))
  T.check(cat == 5 and score > straight, "Broadway: the highest straight")
  -- kickers
  T.check(ev(c(A), c(A, HE), c(KING, DI), c(7, CL), c(3)) > ev(c(A, DI), c(A, CL), c(QUEEN), c(JACK, HE), c(10, DI)),
    "a pair of Aces: the King kicker beats Queen-Jack-ten")
  T.check(ev(c(A), c(A, HE), c(KING, DI), c(7, CL), c(3)) > ev(c(A, DI), c(A, CL), c(KING), c(7, HE), c(2, DI)),
    "a pair: down to the last kicker")
  T.check(ev(c(A), c(A, HE), c(KING, DI), c(7, CL), c(3)) == ev(c(A, DI), c(A, CL), c(KING), c(7, HE), c(3, DI)),
    "the same ranks in other suits: the same hand")
  T.check(ev(c(KING), c(KING, HE), c(4, DI), c(4, CL), c(A)) > ev(c(KING, DI), c(KING, CL), c(4), c(4, HE), c(QUEEN, DI)),
    "two pair: the kicker decides")
  T.check(ev(c(KING), c(KING, HE), c(4, DI), c(4, CL), c(2)) > ev(c(QUEEN, DI), c(QUEEN, CL), c(JACK), c(JACK, HE), c(A, DI)),
    "two pair: the higher top pair wins whatever is under it")
  T.check(ev(c(KING), c(KING, HE), c(5, DI), c(5, CL), c(2)) > ev(c(KING, DI), c(KING, CL), c(4), c(4, HE), c(A, DI)),
    "two pair: then the second pair")
  T.check(ev(c(8), c(8, HE), c(8, DI), c(A, CL), c(2)) > ev(c(8, CL), c(8), c(8, HE), c(KING), c(QUEEN, DI)),
    "three of a kind: the kickers")
  T.check(ev(c(8), c(8, HE), c(8, DI), c(8, CL), c(3)) > ev(c(8), c(8, HE), c(8, DI), c(8, CL), c(2)),
    "four of a kind: the kicker")
  T.check(ev(c(3), c(3, HE), c(3, DI), c(A, CL), c(A)) < ev(c(4), c(4, HE), c(4, DI), c(2, CL), c(2)),
    "a full house: the three first")
  T.check(ev(c(4, CL), c(4), c(4, HE), c(A, CL), c(A)) > ev(c(4), c(4, HE), c(4, DI), c(KING, CL), c(KING)),
    "a full house: then the pair")
  T.check(ev(c(A, DI), c(9, DI), c(7, DI), c(5, DI), c(3, DI)) > flush, "a flush: down to the fifth card")
  T.check(ev(c(A), c(KING, HE), c(9, DI), c(5, CL), c(3)) > ev(c(A, HE), c(KING), c(9, CL), c(5, DI), c(2)),
    "a high card: down to the fifth card")
  -- seven cards
  score, cat = ev(c(9, HE), c(8, HE), c(7, HE), c(6, CL), c(5, DI), c(2, HE), c(KING, HE))
  T.check(cat == 6 and score > straight, "seven cards: a flush beats the straight in them")
  score, cat = ev(c(A), c(A, HE), c(KING, DI), c(KING, CL), c(QUEEN), c(QUEEN, HE), c(2, DI))
  T.check(cat == 3 and score == ev(c(A), c(A, HE), c(KING, DI), c(KING, CL), c(QUEEN)),
    "seven cards: three pairs are the best two and the next card as kicker")
  score, cat = ev(c(A), c(A, HE), c(KING, DI), c(KING, CL), c(3), c(3, HE), c(QUEEN, DI))
  T.check(cat == 3 and score == ev(c(A), c(A, HE), c(KING, DI), c(KING, CL), c(QUEEN)),
    "seven cards: the third pair gives way to a higher kicker")
  score, cat = ev(c(9), c(9, HE), c(9, DI), c(5, CL), c(5), c(5, HE), c(2, DI))
  T.check(cat == 7 and score == ev(c(9), c(9, HE), c(9, DI), c(5, CL), c(5)), "seven cards: two threes are a full house, the higher on top")
  score, cat = ev(c(9), c(9, HE), c(9, DI), c(5, CL), c(5), c(KING, HE), c(KING, DI))
  T.check(cat == 7 and score == ev(c(9), c(9, HE), c(9, DI), c(KING, CL), c(KING)), "seven cards: a full house takes the higher pair")
  score, cat = ev(c(2), c(3, HE), c(4, DI), c(5, CL), c(6), c(7, HE), c(KING, DI))
  T.check(cat == 5 and score == ev(c(3), c(4, HE), c(5, DI), c(6, CL), c(7)), "seven cards: six in a row, the top five")
  score, cat = ev(c(A, HE), c(9, HE), c(8, HE), c(7, HE), c(6, HE), c(5, HE), c(2, CL))
  T.check(cat == 9 and score == sflush, "seven cards: a straight flush under a higher flush card")
  score, cat = ev(c(A, HE), c(KING, HE), c(QUEEN, HE), c(JACK, HE), c(10, HE), c(9, HE), c(9, CL))
  T.eq(cat, 10, "seven cards: a royal flush")
  score, cat = ev(c(A, HE), c(2, HE), c(3, HE), c(4, HE), c(5, HE), c(5, DI), c(5, CL))
  T.eq(cat, 9, "seven cards: the wheel in one suit over three fives")
  score, cat = ev(c(A, HE), c(A, DI), c(7, HE), c(4, HE), c(3, HE), c(2, HE), c(A, CL))
  T.eq(cat, 6, "seven cards: a flush over three Aces")
  score, cat = ev(c(8, HE), c(8, DI), c(8, CL), c(8), c(A, HE), c(A, DI), c(A, CL))
  T.check(cat == 8 and score == ev(c(8, HE), c(8, DI), c(8, CL), c(8), c(A, HE)), "seven cards: four of a kind, an Ace beside it")
  -- a board that plays: both hands the same
  local board = { c(A, HE), c(KING, DI), c(QUEEN, CL), c(JACK), c(10, HE) }
  T.check(ev(c(2), c(3, DI), board[1], board[2], board[3], board[4], board[5]) == ev(c(9, CL), c(9, DI), board[1], board[2], board[3], board[4], board[5]),
    "a board that plays: a split")
  -- six cards
  score, cat = ev(c(A), c(A, HE), c(KING, DI), c(KING, CL), c(KING), c(2, HE))
  T.eq(cat, 7, "six cards")

  -- against a second evaluator written here (five cards sorted and grouped; seven: the best of the 21 fives)
  local function rank5(a, b, c5, d, e)
    local r = { Cs.rankOf(a), Cs.rankOf(b), Cs.rankOf(c5), Cs.rankOf(d), Cs.rankOf(e) }
    table.sort(r, function(x, y) return x > y end)
    local sameSuit = Cs.suitOf(a) == Cs.suitOf(b) and Cs.suitOf(b) == Cs.suitOf(c5) and Cs.suitOf(c5) == Cs.suitOf(d) and Cs.suitOf(d) == Cs.suitOf(e)
    local count, groups = {}, {}
    for i = 1, 5 do count[r[i]] = (count[r[i]] or 0) + 1 end
    for rank, n in pairs(count) do groups[#groups + 1] = { n = n, rank = rank } end
    table.sort(groups, function(x, y) return x.n > y.n or (x.n == y.n and x.rank > y.rank) end)
    local run, top = false, r[1]
    if #groups == 5 then
      if r[1] - r[5] == 4 then run = true end
      if r[1] == 14 and r[2] == 5 and r[5] == 2 then run, top = true, 5 end
    end
    local kind
    if run and sameSuit then kind = 9
    elseif groups[1].n == 4 then kind = 8
    elseif groups[1].n == 3 and groups[2].n == 2 then kind = 7
    elseif sameSuit then kind = 6
    elseif run then kind = 5
    elseif groups[1].n == 3 then kind = 4
    elseif groups[1].n == 2 and groups[2].n == 2 then kind = 3
    elseif groups[1].n == 2 then kind = 2
    else kind = 1 end
    local value = kind
    if run then
      value = value * 15 + top
      for _ = 1, 4 do value = value * 15 end
    else
      for i = 1, 5 do value = value * 15 + (groups[i] and groups[i].rank or 0) end
    end
    return value, kind
  end
  local function rank7(h)
    local top, kind = -1, 0
    for i = 1, 6 do
      for j = i + 1, 7 do
        local f = {}
        for k = 1, 7 do if k ~= i and k ~= j then f[#f + 1] = h[k] end end
        local v, kd = rank5(f[1], f[2], f[3], f[4], f[5])
        if v > top then top, kind = v, kd end
      end
    end
    return top, kind
  end
  -- (the dice for everything below: LuaJIT's own generator from a fixed seed -- a plain LCG's shuffles came out
  -- measurably off the known odds)
  math.randomseed(20261204)
  H.rng(function(n)
    if n then return math.random(n) end
    return math.random()
  end)
  local deck, wrong5, wrong7, wrongBest = {}, 0, 0, 0
  local seen = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
  local five, out = {}, {}
  local N7 = 8000
  for _ = 1, N7 do
    Cs.shuffle(deck)
    for k = 1, 5 do five[k] = deck[k] end
    if Hd.evaluate(five, 5) ~= rank5(deck[1], deck[2], deck[3], deck[4], deck[5]) then wrong5 = wrong5 + 1 end
    local v, kd = Hd.evaluate(deck, 7)
    local v2 = rank7(deck)
    if v ~= v2 then wrong7 = wrong7 + 1 end
    local vb, kb = Hd.best(deck, 7, out)
    if vb ~= v or min(kb, 9) ~= min(kd, 9) or Hd.evaluate(out, 5) ~= v then wrongBest = wrongBest + 1 end
  end
  T.eq(wrong5, 0, "five random cards: the same as the second evaluator, " .. N7 .. " hands")
  T.eq(wrong7, 0, "seven random cards: the best of their 21 fives, " .. N7 .. " hands")
  T.eq(wrongBest, 0, "Hd.best: the five cards it names are that hand")
  -- the known odds of seven cards
  local N = 60000
  for _ = 1, N do
    Cs.shuffle(deck)
    local _, kd = Hd.evaluate(deck, 7)
    seen[kd] = seen[kd] + 1
  end
  local ODDS = { 17.41, 43.83, 23.50, 4.83, 4.62, 3.03, 2.60, 0.168, 0.0311 }
  seen[9] = seen[9] + seen[10]
  local okOdds, oddsTold = true, {}
  for k = 1, 9 do
    local got = seen[k] / N * 100
    oddsTold[k] = ("%.2f"):format(got)
    if math.abs(got - ODDS[k]) > max(0.03, ODDS[k] * 0.06) then okOdds = false end
  end
  tell("seven cards' odds %: " .. table.concat(oddsTold, " "))
  T.check(okOdds, "seven cards' odds as known (high card .. straight flush %: " .. table.concat(oddsTold, " ") .. ")")
  local hand7 = { c(A), c(A, HE), c(KING, DI), c(7, CL), c(3), c(9, HE), c(2, DI) }
  for _ = 1, 300 do Hd.evaluate(hand7, 7) end
  local kb = H.garbageOf(2000, function() Hd.evaluate(hand7, 7) end)
  T.check(kb < 0.001, ("the evaluator makes no garbage (%.4f KB a call)"):format(kb))

  -- ------- sitting down
  local function counts()
    local st = Cs.stats("holdem")
    return st.plays, st.staked, st.won
  end
  local S = Hd.state()
  local function kept() return store.data.casino and store.data.casino.holdem end
  T.check(#Hd.TABLES == 4 and Hd.TABLES[1].sb == 1 and Hd.TABLES[1].bb == 2 and Hd.TABLES[1].buy == 100
    and Hd.TABLES[2].sb == 5 and Hd.TABLES[2].bb == 10 and Hd.TABLES[2].buy == 500
    and Hd.TABLES[3].sb == 25 and Hd.TABLES[3].bb == 50 and Hd.TABLES[3].buy == 2500
    and Hd.TABLES[4].sb == 100 and Hd.TABLES[4].bb == 200 and Hd.TABLES[4].buy == 10000,
    "four tables in R-Chips: 1 / 2 for 100, 5 / 10 for 500, 25 / 50 for 2,500, 100 / 200 for 10,000")
  local whole = true
  for i = 1, #Hd.TABLES do
    local tb = Hd.TABLES[i]
    if tb.sb ~= floor(tb.sb) or tb.bb ~= floor(tb.bb) or tb.buy ~= floor(tb.buy) or tb.sb < 1 then whole = false end
  end
  T.check(whole and Hd.TABLES[1].buy * Cs.RATE == 1000, "every blind and buy-in a whole chip; the smallest buy-in still worth ₽1,000")
  local cash0 = s.money
  H.chips(400)
  local ok, why = Hd.sit(s, 2)
  T.check(not ok and why == "money" and H.chips() == 400 and not Hd.seated(), "sitting: not enough R-Chips for the buy-in, nothing taken")
  H.chips(5000)
  ok = Hd.sit(s, 2)
  T.check(ok and H.chips() == 4500 and kept() and kept().table == 2 and kept().stack == 500 and kept().bought == 500,
    "sitting takes the buy-in in R-Chips; the seat is in the save")
  T.eq(s.money, cash0, "the buy-in comes from the R-Chips: the player's Pokédollars untouched")
  -- (a seat kept before the smallest table came first: its table one along, once)
  store.data.casino.holdem = { table = 1, stack = 500, bought = 500 }
  T.check(Hd.seated() and kept().table == 2 and kept().v == 2 and Hd.state().bb == 10, "an older save's seat: the same table under its new number")
  T.check(Hd.seated() and kept().table == 2, "(and only once)")
  ok, why = Hd.sit(s, 3)
  T.check(not ok and why == "seated" and H.chips() == 4500, "sitting: one seat at a time")
  S = Hd.state()
  T.check(S.seated and S.phase == "idle" and not S.on and S.seats[1].stack == 500 and S.sb == 5 and S.bb == 10, "the table set: the player's stack, the blinds")
  local styles, names = {}, {}
  for i = 2, 4 do
    local p = S.seats[i]
    styles[p.kind] = true
    names[p.name] = true
    T.check(p.stack == 500 and H.en[p.name] and H.en[p.style], "seat " .. i .. ": a name, a style, a buy-in (" .. tostring(H.en[p.name]) .. ", " .. tostring(H.en[p.style]) .. ")")
  end
  T.check(styles.loose and styles.wild and (styles.tight or styles.steady), "three opponents: a careful one, a caller, a wild one")
  local b0, t0, r0 = Hd.audit()
  T.check(b0 == 2000 and t0 == 0 and r0 == 0, "the table's chips counted from the start")

  -- ------- the Masquerade's guests: fourteen Pokémon, the styles' counts as they were
  local EVENTS = { "check", "call", "raise", "fold", "allin", "win", "lose", "beat", "bluff", "hero", "big", "sit", "idle" }
  local DEALER = { "hello", "deal", "flop", "turn", "river", "allin", "mine", "show", "take", "win", "big", "bust", "new", "rebuy", "idle" }
  local function variants(prefix)
    local n = 0
    while H.en[prefix .. (n + 1)] do n = n + 1 end
    return n
  end
  -- (is `text` one of English's variants of prefix, with any name in it?)
  local function isLine(prefix, text, name)
    for n = 1, variants(prefix) do
      local line = H.en[prefix .. n]
      if name then line = line:gsub("%%s", function() return name end) end
      if line == text then return true end
    end
    return false
  end
  do
    local SPECIES = { wild = { [571] = "Zoroark", [510] = "Liepard", [553] = "Krookodile", [302] = "Sableye" },
                      tight = { [65] = "Alakazam", [448] = "Lucario", [395] = "Empoleon" },
                      loose = { [327] = "Spinda", [143] = "Snorlax", [54] = "Psyduck", [202] = "Wobbuffet" },
                      steady = { [199] = "Slowking", [115] = "Kangaskhan", [359] = "Absol" } }
    local WAS = { "wild", "tight", "tight", "wild", "loose", "loose", "steady", "wild", "steady", "loose", "tight", "wild", "loose", "steady" }
    local count, okRows, okArt, seenDex, sameStyles = {}, true, true, {}, true
    for k, row in ipairs(Hd.PEOPLE) do
      local name, style, dex = row[1], row[2], row[3]
      count[style] = (count[style] or 0) + 1
      if row[2] ~= WAS[k] then sameStyles = false end
      if not (Hd.STYLES[style] and SPECIES[style] and SPECIES[style][dex] and H.en[name] == SPECIES[style][dex]) or seenDex[dex] then okRows = false end
      seenDex[dex] = true
      local sprite, faces = Cs.pmd["g" .. tostring(dex)], Cs.pmd["g" .. tostring(dex) .. "_f"]
      if not (sprite and sprite.anims.Idle and faces and faces.anims.Normal and faces.anims.Joyous and faces.anims.Sigh
        and faces.anims.Shouting and faces.anims.Angry and faces.anims.Crying and faces.anims.Surprised and faces.anims.Worried
        and faces.anims.Determined and faces.anims.Happy) then okArt = false end
    end
    T.eq(#Hd.PEOPLE, 14, "fourteen guests may sit down")
    T.check(okRows, "each a Pokémon of its style, its name the species' (Zoroark .. Absol)")
    T.check(count.wild == 4 and count.tight == 3 and count.loose == 4 and count.steady == 3 and sameStyles,
      "the styles as they were: four wild, three tight, four loose, three steady, row for row")
    T.check(okArt, "a sprite and the faces for every guest (src/pmd_data.lua g<dex>, g<dex>_f)")
    T.check(Cs.pmd.meowscarada and Cs.pmd.meowscarada.anims.Swing and Cs.pmd.meowscarada_f and H.en["host.name.meowscarada"],
      "Meowscarada's sprite, its spin, its faces and its name")
    local okSeat = true
    for i = 2, 4 do
      local p = S.seats[i]
      local row = Hd.PEOPLE[p.person]
      if not (row and p.dex == row[3] and p.name == row[1] and p.kind == row[2]) then okSeat = false end
    end
    T.check(okSeat and S.seats[1].person == 0 and S.seats[1].dex == 0, "a seat tells its guest (person, dex); the player's none")
    -- the words: every style's thirteen situations, three variants at least, short, nothing about a card
    local lines, few, long, cards, percent = 0, {}, {}, {}, {}
    local CARD = { "ace", "aces", "king", "kings", "queen", "queens", "jack", "jacks", "pair", "pairs", "flush", "straight",
                   "spade", "spades", "heart", "hearts", "diamond", "diamonds", "club", "clubs", "suited", "trips", "kicker" }
    local function scan(prefix, most)
      local n = variants(prefix)
      for k = 1, n do
        local line = H.en[prefix .. k]
        lines = lines + 1
        if #line > most then long[#long + 1] = prefix .. k end
        local low = " " .. line:lower():gsub("[^%a]", " ") .. " "
        for _, w in ipairs(CARD) do
          if low:find(" " .. w .. " ", 1, true) then cards[#cards + 1] = prefix .. k end
        end
      end
      return n
    end
    for style in pairs(Hd.STYLES) do
      for _, ev in ipairs(EVENTS) do
        local prefix = "holdem.say." .. style .. "." .. ev .. "."
        if scan(prefix, 44) < 3 then few[#few + 1] = prefix end
        for k = 1, variants(prefix) do
          if H.en[prefix .. k]:find("%", 1, true) then percent[#percent + 1] = prefix .. k end
        end
      end
    end
    local guestLines = lines
    T.check(#few == 0, "every style has three lines at least for each of its thirteen situations (short of them: " .. table.concat(few, ", ") .. ")")
    T.check(guestLines >= 150, "the guests' sayings: " .. guestLines .. " lines (150 at least)")
    local NAMED = { allin = true, take = true, new = true }
    for _, ev in ipairs(DEALER) do
      local prefix = "host.holdem." .. ev .. "."
      if scan(prefix, 58) < 3 then few[#few + 1] = prefix end
      for k = 1, variants(prefix) do
        local _, marks = H.en[prefix .. k]:gsub("%%s", "")
        if marks ~= (NAMED[ev] and 1 or 0) or H.en[prefix .. k]:gsub("%%s", ""):find("%", 1, true) then percent[#percent + 1] = prefix .. k end
      end
    end
    T.check(#few == 0, "Meowscarada has three lines at least for everything it calls (short of them: " .. table.concat(few, ", ") .. ")")
    T.check(#long == 0, "every line short enough for its bubble (too long: " .. table.concat(long, ", ") .. ")")
    T.check(#cards == 0, "no line names a card or a hand (" .. table.concat(cards, ", ") .. ")")
    T.check(#percent == 0, "a guest's name only where the dealer says one: an all-in, the pot taken, a newcomer (" .. table.concat(percent, ", ") .. ")")
    tell(guestLines .. " guest lines, " .. (lines - guestLines) .. " of the dealer's")
  end

  -- ------- a hand's rules, the cards named and the opponents scripted
  local function script(list)
    local at = {}
    Hd._test.brain = function(seat)
      at[seat] = (at[seat] or 0) + 1
      local step = list[seat] and list[seat][at[seat]]
      if step then return step[1], step[2] end
      return "call"
    end
  end
  -- (everyone's stack; the player's in the save too, as the model keeps it)
  local function stacks(a, b, c2, d)
    S.seats[1].stack, S.seats[2].stack, S.seats[3].stack, S.seats[4].stack = a, b, c2, d
    kept().stack = a
  end
  local function total()
    local n = S.pot
    for i = 1, 4 do n = n + S.seats[i].stack end
    return n
  end
  -- steps until the player's turn or the hand's end -> the last event's kind; `log` gets "seat:action"
  local function run(log)
    for _ = 1, 200 do
      local e = Hd.step()
      if not e then return nil end
      if e.kind == "act" and log then log[#log + 1] = e.seat .. ":" .. e.action end
      if e.kind == "street" and log then log[#log + 1] = e.street end
      if e.kind == "turn" or not S.on then return e.kind end
    end
    return "stuck"
  end
  -- a hand dealt with the button at seat `button`
  local function deal(button, rig)
    S.button = (button - 2) % 4 + 1
    Hd._test.rig(rig)
    local done, reason = Hd.deal()
    Hd.state()
    return done, reason
  end

  -- the blinds, who's first, a hand folded round
  stacks(500, 500, 500, 500)
  script({ [4] = { { "fold" } }, [2] = { { "fold" } } })
  T.check(deal(1), "a hand dealt")
  T.check(S.on and S.phase == "preflop" and S.button == 1 and S.sbSeat == 2 and S.bbSeat == 3 and S.seats[2].bet == 5
    and S.seats[3].bet == 10 and S.seats[2].stack == 495 and S.seats[3].stack == 490 and S.pot == 15 and S.bet == 10,
    "the blinds posted left of the button")
  T.check(S.turn == 4, "before the flop the seat after the big blind is first")
  T.check(S.seats[1].c1 > 0 and S.seats[1].c2 > 0 and S.seats[1].c1 ~= S.seats[1].c2, "the player's two cards are theirs to see")
  T.check(S.seats[2].c1 == 0 and S.seats[3].c2 == 0 and S.seats[4].c1 == 0, "nobody else's are")
  ok, why = Hd.act("fold")
  T.check(not ok and why == "turn", "the player can't act out of turn")
  local log = {}
  T.eq(run(log), "turn", "the opponents act one at a time up to the player")
  T.check(log[1] == "4:fold" and #log == 1 and S.turn == 1 and S.toCall == 10 and not S.canCheck and S.canRaise
    and S.minRaise == 20 and S.maxRaise == 500, "the player's turn: 10 to call, a raise to 20 at least, 500 at most")
  ok, why = Hd.act("check")
  T.check(not ok and why == "bet", "no check with a bet to call")
  T.check(Hd.act("fold"), "the player folds")
  log = {}
  T.eq(run(log), "win", "everyone folds to the big blind")
  T.check(S.winner == 3 and S.seats[3].stack == 505 and S.seats[2].stack == 495 and S.rake == 0 and not S.showdown
    and S.seats[3].c1 == 0 and S.phase == "over" and not S.on and S.net == 0 and total() == 2000,
    "won without showing, the uncalled half of the blind back; no flop, no rake")
  T.check(kept().stack == 500, "the player's stack in the save")

  -- the button moves on; after the flop the seat after the button is first
  script({})
  T.check(Hd.deal() and S.button == 2 and S.sbSeat == 3 and S.bbSeat == 4 and S.turn == 1, "the button moves one seat each hand")
  Hd.state()
  T.check(Hd.act("call") and S.seats[1].bet == 10 and kept().stack == 490, "a call; the save's stack follows every chip")
  log = {}
  T.eq(run(log), "turn", "round to the flop")
  T.check(log[1] == "2:call" and log[2] == "3:call" and log[3] == "4:check" and log[4] == "flop" and log[5] == "3:check"
    and log[6] == "4:check" and S.turn == 1 and S.nBoard == 3 and S.phase == "flop" and S.canCheck,
    "the big blind has the last word before the flop; after it the seat left of the button starts (" .. table.concat(log, " ") .. ")")
  Hd.state()
  T.check(S.nPots == 1 and S.pots[1] == 40 and S.pot == 40, "the pot swept in: 40")
  ok, why = Hd.act("raise", 5)
  T.check(not ok and why == "amount", "a bet under the big blind is refused")
  T.check(not S.seats[1].aggr and not S.seats[2].aggr, "(nobody has bet since the flop)")
  T.check(Hd.act("bet", 10) and S.seats[1].last == "bet", "the least bet: the big blind")
  T.check(S.seats[1].aggr == true and not S.seats[3].aggr, "a bet after the flop is kept for the hand (the window's talk: a bluff shown)")
  log = {}
  run(log)
  T.check(log[1] == "2:call" and S.phase == "turn" and S.nBoard == 4, "the turn")
  T.check(Hd.act("check"), "a check")
  run()
  T.check(S.phase == "river" and S.nBoard == 5, "the river")
  Hd.act("check")
  T.eq(run(), "showdown", "the showdown")
  local rake = floor(80 * 0.05)
  T.check(S.showdown and S.rake == rake and rake == 4 and total() == 2000 - rake and S.seats[2].c1 > 0 and S.seats[3].c1 > 0 and S.seats[4].c2 > 0
    and S.seats[S.winner].won > 0 and S.seats[S.winner].cat >= 1, "at a showdown the hands are shown; 5% of the pot is the rake (" .. S.rake .. ")")
  local shown = {}
  local dupes = false
  for i = 1, 4 do
    for _, card in ipairs({ S.seats[i].c1, S.seats[i].c2 }) do
      if shown[card] then dupes = true end
      shown[card] = true
    end
  end
  for b = 1, 5 do
    if shown[S.board[b]] then dupes = true end
    shown[S.board[b]] = true
  end
  T.check(not dupes, "thirteen different cards on the table")

  -- the least raise; an all-in for less doesn't reopen the betting
  stacks(500, 500, 45, 500)
  script({ [2] = { { "call" }, { "raise", 300 } }, [3] = { { "allin" } }, [4] = { { "fold" } } })
  deal(2)
  T.check(S.turn == 1 and S.sbSeat == 3 and S.bbSeat == 4, "(the player first to act)")
  T.check(not S.seats[1].aggr and not S.seats[2].aggr and not S.seats[3].aggr and not S.seats[4].aggr, "a new hand: nobody has bet yet")
  ok, why = Hd.act("raise", 15)
  T.check(not ok and why == "amount", "a raise must be at least the last bet or raise (to 20)")
  T.check(Hd.act("raise", 30) and S.seats[1].last == "raise" and S.seats[1].lastAmt == 30, "a raise to 30")
  T.check(not S.seats[1].aggr, "(a raise before the flop isn't a bet after it)")
  log = {}
  T.eq(run(log), "turn", "back to the player")
  T.check(log[1] == "2:call" and log[2] == "3:allin" and log[3] == "4:fold" and S.bet == 45 and S.seats[3].stack == 0
    and S.seats[3].allin, "the small blind is all-in for 45: 15 more, less than a raise")
  T.check(S.toCall == 15 and not S.canRaise, "the player may call the 15, not raise again")
  ok, why = Hd.act("raise", 120)
  T.check(not ok and why == "closed", "a raise is refused: the betting wasn't reopened")
  ok, why = Hd.act("allin")
  T.check(not ok and why == "closed" and S.seats[1].stack == 470, "so is an all-in over the call")
  T.check(Hd.act("call") and S.seats[1].bet == 45, "the call")
  log = {}
  local e = Hd.step()
  T.check(e.kind == "act" and e.seat == 2 and e.action == "call" and S.seats[2].bet == 45,
    "the caller behind wanted to raise: only a call is theirs too")
  -- (three in for 45 and the big blind's 10: 145; the flop comes)
  e = Hd.step()
  T.check(e.kind == "street" and e.street == "flop" and e.from == 1 and e.to == 3 and S.pot == 145, "the flop: three cards")
  Hd._test.brain = function() return "check" end
  T.check(S.turn == 1 and Hd.act("check"), "(checked down)")
  run() Hd.act("check") run() Hd.act("check")
  T.eq(run(), "showdown", "to the showdown")
  T.check(total() + S.rake == 1545 and S.rake == 7, "every chip accounted for (rake " .. S.rake .. ")")

  -- a full raise does reopen it
  stacks(500, 500, 500, 500)
  script({ [2] = { { "call" } }, [3] = { { "raise", 60 } }, [4] = { { "fold" } } })
  deal(2)
  Hd.act("raise", 30)
  run()
  T.check(S.turn == 1 and S.bet == 60 and S.canRaise and S.minRaise == 90 and S.toCall == 30,
    "a full raise (30 more) reopens the betting: the next raise is to 90 at least")
  ok, why = Hd.act("raise", 80)
  T.check(not ok and why == "amount", "80 is under it")
  T.check(Hd.act("raise", 90), "90 is a raise")
  Hd._test.brain = function() return "fold" end
  T.eq(run(), "win", "the others fold")
  T.check(S.winner == 1 and S.rake == 0 and S.seats[1].stack == 500 + 30 + 60 + 10 and total() == 2000 and S.net == 100,
    "the raise nobody called comes back; the pot is the player's, unraked")

  -- short all-ins that add up to a full raise reopen it
  stacks(500, 42, 56, 500)
  script({ [2] = { { "allin" } }, [3] = { { "allin" } }, [4] = { { "fold" } } })
  deal(2)
  Hd.act("raise", 30)
  run()
  T.check(S.turn == 1 and S.bet == 56 and S.canRaise and S.minRaise == 76,
    "two short all-ins (12 and 14 more) make a full raise between them: the player may raise, to 76 at least")
  Hd.act("call")
  T.eq(run(), "showdown", "(called; nobody left to bet: straight to the showdown)")
  T.check(total() + S.rake == 1098, "every chip accounted for")

  -- side pots: all-in for 100, 300 and a caller who covers; the best hand has the least chips
  stacks(100, 300, 600, 500)
  script({ [4] = { { "fold" } }, [2] = { { "allin" } }, [3] = { { "call" } } })
  deal(1, { [1] = { c(A, HE), c(A, DI) }, [2] = { c(KING, HE), c(KING, DI) }, [3] = { c(QUEEN, HE), c(QUEEN, DI) },
            board = { c(2, CL), c(7, SP), c(9, HE), c(JACK, DI), c(3, CL) } })
  T.eq(run(), "turn", "(seat 4 folds)")
  T.check(Hd.act("allin") and S.seats[1].allin and S.seats[1].stack == 0 and S.seats[1].last == "allin", "all-in")
  e = Hd.step()
  T.check(e.kind == "act" and e.seat == 2 and e.action == "allin" and S.seats[2].bet == 300, "a bigger all-in behind")
  e = Hd.step()
  T.check(e.kind == "act" and e.seat == 3 and e.action == "call" and S.seats[3].bet == 300 and S.turn == nil, "called by the one who covers")
  e = Hd.step()
  Hd.state()
  T.check(e.kind == "street" and S.nPots == 2 and S.pots[1] == 300 and S.pots[2] == 400 and S.turn == nil,
    "a main pot of 300 (three in for 100) and a side pot of 400; nobody left to bet")
  T.check(S.seats[2].c1 == 0 and S.seats[3].c1 == 0, "all-in or not, the cards stay down until the showdown")
  T.eq(run(), "showdown", "the board runs out")
  T.check(S.rake == 30 and S.seats[1].won == 270 and S.seats[1].stack == 270 and S.seats[2].won == 400 and S.seats[2].stack == 400
    and S.seats[3].stack == 300 and S.seats[3].won == 0 and S.seats[4].stack == 500 and S.net == 170,
    "the main pot (less the rake: three big blinds at most) to the Aces, the side pot to the Kings")
  T.check(S.seats[1].cat == 2 and S.seats[2].cat == 2 and S.seats[2].c1 == c(KING, HE) and S.seats[3].c2 == c(QUEEN, DI), "the hands shown, named")
  local best = {}
  for k = 1, 5 do best[S.seats[1].best[k]] = true end
  T.check(best[c(A, HE)] and best[c(A, DI)] and best[c(JACK, DI)] and best[c(9, HE)] and best[c(7, SP)], "the winner's five cards")
  -- the same, the one who covers holding the best hand: both pots; the one in between: both too, less what they can't win
  stacks(100, 300, 600, 500)
  script({ [4] = { { "fold" } }, [2] = { { "allin" } }, [3] = { { "call" } } })
  deal(1, { [1] = { c(QUEEN, HE), c(QUEEN, DI) }, [2] = { c(KING, HE), c(KING, DI) }, [3] = { c(A, HE), c(A, DI) },
            board = { c(2, CL), c(7, SP), c(9, HE), c(JACK, DI), c(3, CL) } })
  run() Hd.act("allin")
  T.eq(run(), "showdown", "(again)")
  T.check(S.seats[3].stack == 300 + 670 and S.seats[1].stack == 0 and S.seats[2].stack == 0 and S.busted and S.winner == 3 and S.net == -100,
    "the best hand covers everyone: both pots")
  T.check(kept().stack == 0, "busted: nothing left in the save's stack")
  ok, why = Hd.deal()
  T.check(not ok and why == "busted", "no hand without chips")
  H.chips(300)
  ok, why = Hd.rebuy(s)
  T.check(not ok and why == "money" and H.chips() == 300, "a rebuy needs the buy-in in R-Chips")
  H.chips(4500)
  T.check(Hd.rebuy(s) and H.chips() == 4000 and S.seats[1].stack == 500 and kept().stack == 500 and kept().bought == 1000 and not Hd.state().busted,
    "a rebuy: another buy-in, counted in the sitting")
  ok, why = Hd.rebuy(s)
  T.check(not ok and why == "stack", "no rebuy with chips in front")

  -- an uncalled raise over an all-in comes back
  stacks(500, 300, 900, 500)
  script({ [4] = { { "fold" } }, [2] = { { "allin" } }, [3] = { { "raise", 800 } } })
  deal(1, { [1] = { c(2, HE), c(7, DI) }, [2] = { c(KING, HE), c(KING, DI) }, [3] = { c(A, HE), c(A, DI) },
            board = { c(2, CL), c(7, SP), c(9, HE), c(JACK, DI), c(3, CL) } })
  run() Hd.act("fold")
  e = Hd.step() e = Hd.step()
  T.check(e.seat == 3 and e.action == "raise" and S.seats[3].bet == 800, "(a raise to 800 over an all-in of 300)")
  e = Hd.step()
  Hd.state()
  T.check(e.kind == "street" and S.back == 500 and S.backSeat == 3 and S.seats[3].stack == 600 and S.pot == 600,
    "what nobody could call (500) goes back")
  T.eq(run(), "showdown", "to the showdown")
  T.check(S.seats[3].stack == 600 + 600 - 30 and S.seats[2].stack == 0, "the pot, less the rake")

  -- a split: the board plays for three; the odd chips to the first winners left of the button
  stacks(500, 500, 500, 500)
  script({ [4] = { { "fold" } } })
  deal(1, { [1] = { c(2, CL), c(3, DI) }, [2] = { c(4, CL), c(5, DI) }, [3] = { c(6, CL), c(7, DI) },
            board = { c(A, HE), c(KING, DI), c(QUEEN, CL), c(JACK, SP), c(10, HE) } })
  Hd._test.brain = function(seat) return seat == 4 and "fold" or "call" end
  run() Hd.act("call") run() Hd.act("check") run() Hd.act("check") run() Hd.act("check")
  T.eq(run(), "showdown", "(three to the showdown, 10 each)")
  T.check(S.rake == 1 and S.seats[2].won == 10 and S.seats[3].won == 10 and S.seats[1].won == 9 and S.seats[1].cat == 5
    and S.seats[1].stack == 499 and S.net == -1 and total() + S.rake == 2000,
    "29 split three ways: 10, 10 and 9 -- the odd chips left of the button first")

  -- ------- a save loaded under the table, leaving, settle
  kept().stack = 123
  S = Hd.state()
  T.check(S.seats[1].stack == 123 and S.phase == "idle" and not S.on and S.seated, "a save loaded with another stack: the table set again with it")
  local plays0, staked0, won0 = counts()
  H.chips(4000)
  local cashed, tickets, bought = Hd.leave(s)
  local plays1, staked1, won1 = counts()
  T.check(cashed == 123 and bought == 1000 and tickets == 0 and H.chips() == 4123 and not kept() and not Hd.seated() and not Hd.state().seated,
    "leaving pays the stack back in R-Chips; the seat leaves the save")
  T.eq(s.money, cash0, "leaving: the player's Pokédollars untouched")
  T.check(plays1 == plays0 + 1 and staked1 == staked0 + 1000 and won1 == won0 + 123, "the sitting counted once: bought in, cashed out")
  local Lg = H.ledger()[1]
  T.check(Lg and Lg.kind == "round" and Lg.game == "holdem" and Lg.chips == 123 - 1000, "the sitting in the ledger, its net in R-Chips")
  T.check(Hd.leave(s) == nil and H.chips() == 4123, "leaving twice does nothing")
  T.check(not Hd.deal() and Hd.step() == nil and not Hd.act("fold"), "no hand without a seat")

  -- settle with a decision still to make: the hand is given up, played out, the stack stays in the save
  H.chips(5000)
  Hd.sit(s, 3)
  S = Hd.state()
  script({})
  deal(2)
  T.check(S.turn == 1 and Hd.act("raise", 150), "(a raise, the hand on)")
  run()
  T.check(S.on and S.turn == 1, "(the player's turn on the flop)")
  local before = total()
  Hd.settle(s)
  S = Hd.state()
  T.check(not S.on and S.phase == "over" and S.seats[1].folded and S.seats[1].stack == 2350 and kept() and kept().stack == 2350
    and H.chips() == 2500 and total() + S.rake == before, "settle mid-hand: the player's hand folded, what was bet lost, the stack kept; still seated")
  T.check(Hd.seated() and Hd.seated().stack == 2350, "the next visit finds the seat")
  -- settle all-in: nothing left to decide, so the hand is played to its end and the win kept
  stacks(2500, 2500, 2500, 2500)
  script({ [2] = { { "call" } }, [3] = { { "fold" } }, [4] = { { "fold" } } })
  deal(2, { [1] = { c(A, HE), c(A, DI) }, [2] = { c(KING, HE), c(KING, DI) }, board = { c(2, CL), c(7, SP), c(9, HE), c(JACK, DI), c(3, CL) } })
  Hd.act("allin")
  Hd.step()
  T.check(S.on and S.seats[2].allin and S.seats[1].allin, "(all-in and called)")
  Hd.settle(s)
  S = Hd.state()
  T.check(not S.on and S.seats[1].stack == 2500 * 2 + 25 + 50 - 150 and kept().stack == S.seats[1].stack and S.showdown,
    "settle all-in: the hand played out, the win in the stack (a close can't lose it)")
  -- ... nor dodge a loss
  stacks(2500, 2500, 2500, 2500)
  script({ [2] = { { "call" } }, [3] = { { "fold" } }, [4] = { { "fold" } } })
  deal(2, { [1] = { c(KING, HE), c(KING, DI) }, [2] = { c(A, HE), c(A, DI) }, board = { c(2, CL), c(7, SP), c(9, HE), c(JACK, DI), c(3, CL) } })
  Hd.act("allin")
  Hd.step()
  plays0 = counts()
  local chips0 = H.chips()
  Hd.settle(s)
  plays1 = counts()
  T.check(not kept() and not Hd.seated() and H.chips() == chips0 and plays1 == plays0 + 1,
    "settle all-in and beaten: no chips left, the sitting ends and is counted (a close can't dodge it)")
  -- settle after calling an all-in with chips to spare: nobody left to bet against, nothing to decide -- played out
  -- as an all-in's is, never folded (the board running out when the window closed or the way back was taken)
  local function calledAllin()
    H.chips(5000)
    Hd.sit(s, 3)
    S = Hd.state()
    stacks(2500, 1000, 2500, 2500)
    script({ [2] = { { "allin" } }, [3] = { { "fold" } }, [4] = { { "fold" } } })
    deal(2, { [1] = { c(A, HE), c(A, DI) }, [2] = { c(KING, HE), c(KING, DI) }, board = { c(2, CL), c(7, SP), c(9, HE), c(JACK, DI), c(3, CL) } })
    Hd.act("call")
    run()
    T.check(S.turn == 1 and S.toCall == 950, "(an all-in of 1,000 to the player)")
    Hd.act("call")
    local e = Hd.step()
    T.check(e and e.kind == "street" and S.on and S.turn == nil and not S.seats[1].allin and S.seats[1].stack == 1500,
      "(called with 1,500 to spare; the board runs out, nobody to bet)")
  end
  calledAllin()
  Hd.settle(s)
  S = Hd.state()
  T.check(not S.on and S.showdown and not S.seats[1].folded and S.winner == 1
    and S.seats[1].stack == 1500 + 2075 - S.rake and kept() and kept().stack == S.seats[1].stack,
    "settle mid run-out after calling an all-in: the hand played out, the Aces' win in the stack (not folded)")
  Hd.leave(s)
  calledAllin()
  H.chips(0)
  cashed = Hd.leave(s)
  S = Hd.state()
  T.check(cashed == 1500 + 2075 - 100 and H.chips() == cashed and not kept(),
    "leaving mid run-out after calling an all-in: played out, the win cashed out with the stack (" .. tostring(cashed) .. ")")

  -- a game saved mid-hand and loaded: no hand there to finish, so what the player had in it comes back (void, not lost)
  H.chips(5000)
  Hd.sit(s, 3)
  S = Hd.state()
  stacks(2500, 2500, 2500, 2500)
  script({})
  deal(2)
  T.check(S.turn == 1 and Hd.act("raise", 150) and kept().stack == 2350 and kept().pot == 150,
    "a hand on: what the player has in it kept in the save beside the stack (150)")
  local written = {}
  for k, v in pairs(kept()) do written[k] = v end
  for _ = 1, 3 do Hd.state() end
  T.check(S.on and S.seats[1].stack == 2350 and S.seats[1].total == 150, "(the hand goes on as long as the save is the one it was kept in)")
  Hd.settle(s)
  S = Hd.state()
  T.check(not S.on and S.seats[1].folded and kept().stack == 2350 and kept().pot == nil, "(given up: the 150 lost, nothing in a hand)")
  store.data.casino.holdem = written
  S = Hd.state()
  T.check(S.seated and not S.on and S.seats[1].stack == 2500 and kept().stack == 2500 and kept().pot == nil,
    "that save loaded: the table set again, the 150 the player had in the hand given back")
  S = Hd.state()
  T.check(S.seats[1].stack == 2500 and kept().stack == 2500, "(once)")
  deal(2)
  T.check(S.turn == 1 and Hd.act("call") and kept().pot == 50, "(another hand: a call of 50 in it)")
  run()
  if S.on and S.turn == 1 then Hd.act("fold") end
  T.check(kept().pot == nil, "a hand folded isn't kept as one the save could give back")
  if S.on then run() end
  Hd.leave(s)

  -- a long shot's tickets: a stack cashed out at ten times what was bought in
  H.chips(5000)
  Hd.sit(s, 2)
  S = Hd.state()
  stacks(5200, 500, 500, 500)
  local had = Cs.tickets()
  cashed, tickets = Hd.leave(s)
  T.check(cashed == 5200 and tickets == 5 and Cs.tickets() == had + 5, "ten times the buy-in cashed out: Rocket Tickets (" .. tostring(tickets) .. ")")

  -- ------- the opponents
  Hd._test.brain = nil
  H.chips(5000)
  Hd.sit(s, 2)
  S = Hd.state()
  -- a broke one makes way; so does a rich one
  stacks(500, 0, 2510, 500)
  local who2, who3, who4 = S.seats[2].name, S.seats[3].name, S.seats[4].name
  Hd._test.brain = function() return "fold" end
  deal(1)
  T.check(S.seats[2].fresh == S.hand and S.seats[3].fresh == S.hand and S.seats[4].fresh ~= S.hand and S.seats[4].name == who4
    and S.seats[2].stack + S.seats[2].bet == 500 and S.seats[3].stack + S.seats[3].bet == 500,
    "a broke opponent and one past five buy-ins are replaced by new ones with a fresh buy-in")
  local distinct = S.seats[2].name ~= S.seats[3].name and S.seats[3].name ~= S.seats[4].name and S.seats[2].name ~= S.seats[4].name
  T.check(distinct, "three different people at the table")
  run() Hd.act("fold") run()
  -- their own two cards: Chen's count
  local chen = Hd._test.chen
  T.check(chen(c(A), c(A, HE)) == 20 and chen(c(KING), c(KING, HE)) == 16 and chen(c(A), c(KING)) == 12 and chen(c(A), c(KING, HE)) == 10
    and chen(c(JACK), c(10)) == 9 and chen(c(2), c(2, HE)) == 5 and chen(c(7), c(2, HE)) == -1.5 and chen(c(5), c(7)) == 5.5
    and chen(c(7), c(5)) == 5.5 and chen(c(KING), c(QUEEN, HE)) == 8, "two cards judged: pairs, high cards, suited, connected")
  -- their chances: dealt out against random hands, as known
  Hd._test.brain = function() return "call" end
  deal(1, { [2] = { c(A, HE), c(A, DI) }, [3] = { c(7, HE), c(2, DI) } })
  local eq = Hd._test.equity(2, 1, 6000)
  T.check(math.abs(eq - 0.852) < 0.025, ("two Aces against one random hand: %.3f (0.852)"):format(eq))
  eq = Hd._test.equity(3, 1, 6000)
  T.check(math.abs(eq - 0.346) < 0.025, ("7-2 offsuit against one random hand: %.3f (0.346)"):format(eq))
  eq = Hd._test.equity(2, 3, 6000)
  T.check(math.abs(eq - 0.638) < 0.03, ("two Aces against three: %.3f (0.638)"):format(eq))
  run() Hd.act("fold") run()
  -- they never read a card they can't see: the same dice, the others' cards changed, the same decision
  local hole = Hd._test.hole
  local same, tried = true, 0
  for round = 1, 40 do
    deal(1 + round % 4)
    Hd._test.brain = function() return "call" end
    local stopAt = round % 4   -- before the flop, on the flop, the turn, the river
    for _ = 1, 60 do
      if not S.on or (S.nBoard >= (stopAt == 0 and 0 or stopAt + 2) and S.turn and S.turn ~= 1) then break end
      if S.turn == 1 then Hd.act("call") else Hd.step() end
    end
    if S.on and S.turn and S.turn ~= 1 then
      local i = S.turn
      math.randomseed(7000 + round)
      local kind1, to1 = Hd._test.decide(i)
      -- (the other seats' cards swapped for cards nobody has)
      local usedCards = {}
      for k = 1, 8 do usedCards[hole[k]] = true end
      for b = 1, S.nBoard do usedCards[S.board[b]] = true end
      local spare, saved = {}, {}
      for card = 1, 52 do if not usedCards[card] then spare[#spare + 1] = card end end
      for k = 1, 8 do
        saved[k] = hole[k]
        if floor((k - 1) / 2) + 1 ~= i then hole[k] = spare[k] end
      end
      math.randomseed(7000 + round)
      local kind2, to2 = Hd._test.decide(i)
      for k = 1, 8 do hole[k] = saved[k] end
      tried = tried + 1
      if kind1 ~= kind2 or to1 ~= to2 then same = false end
    end
    Hd._test.brain = function() return "fold" end
    for _ = 1, 60 do
      if not S.on then break end
      if S.turn == 1 then Hd.act("fold") else Hd.step() end
    end
  end
  T.check(same and tried >= 30, "an opponent decides the same whatever the others hold (" .. tried .. " spots)")
  Hd._test.brain = nil
  Hd.leave(s)

  -- ------- thousands of hands, four computer players: every chip counted after every step
  -- (a whole number of chips?)
  local function part(n) return type(n) ~= "number" or n ~= floor(n) end
  local function simulate(tableNo, hands, style)
    H.chips(900000)
    local wallet = H.chips()
    local cash = s.money
    T.check(Hd.sit(s, tableNo), "(a seat at table " .. tableNo .. ")")
    S = Hd.state()
    Hd._test.auto = style
    local stat = {}
    local leaks, stuck, negative, over, flops, shows, rebuys, newcomers, raked, fractions = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    local kinds = {}
    local unit = max(1, floor(S.sb / 5))
    for _ = 1, hands do
      if S.busted then
        if H.chips() < S.buy then H.chips(H.chips() + 900000) wallet = wallet + 900000 end
        Hd.rebuy(s)
        rebuys = rebuys + 1
      end
      if not Hd.deal() then stuck = stuck + 1 break end
      for i = 1, 4 do
        kinds[i] = i == 1 and "player" or S.seats[i].kind
        local st = stat[kinds[i]]
        if not st then
          st = { hands = 0, vpip = 0, acts = 0, folds = 0, bets = 0, allin = 0, net = 0 }
          stat[kinds[i]] = st
        end
        st.hands = st.hands + 1
        if i > 1 and S.seats[i].fresh == S.hand then newcomers = newcomers + 1 end
      end
      local inPot = { false, false, false, false }
      local guard = 0
      while S.on do
        guard = guard + 1
        if guard > 300 then stuck = stuck + 1 break end
        local phase = S.phase
        local e2 = Hd.step()
        if e2.kind == "act" then
          local st = stat[kinds[e2.seat]]
          st.acts = st.acts + 1
          if e2.action == "fold" then st.folds = st.folds + 1 end
          if e2.action == "bet" or e2.action == "raise" then st.bets = st.bets + 1 end
          if e2.action == "allin" then st.allin = st.allin + 1 end
          if phase == "preflop" and e2.action ~= "fold" and e2.action ~= "check" then inPot[e2.seat] = true end
        elseif e2.kind == "street" and e2.street == "flop" then
          flops = flops + 1
        elseif e2.kind == "showdown" then
          shows = shows + 1
        end
        local sum = S.pot
        if part(S.pot) or part(S.bet) or part(S.toCall) or part(S.minRaise) or part(S.maxRaise) or part(S.rake)
          or (e2.kind == "act" and part(e2.amount)) then fractions = fractions + 1 end
        for k = 1, S.nPots do if part(S.pots[k]) then fractions = fractions + 1 end end
        for i = 1, 4 do
          local p = S.seats[i]
          sum = sum + p.stack
          if p.stack < 0 or p.bet < 0 then negative = negative + 1 end
          if p.bet > S.bet and S.on then over = over + 1 end
          if part(p.stack) or part(p.bet) or part(p.total) or part(p.won) or part(p.lastAmt) then fractions = fractions + 1 end
        end
        local brought, taken, rk = Hd.audit()
        if sum + taken + rk ~= brought then leaks = leaks + 1 end
      end
      raked = raked + S.rake
      if S.rake > 3 * S.bb or (S.rake > 0 and S.nBoard < 3) or S.rake % unit ~= 0 then over = over + 1 end
      for i = 1, 4 do
        local st = stat[kinds[i]]
        if inPot[i] then st.vpip = st.vpip + 1 end
        st.net = st.net + S.seats[i].stack - S.seats[i].start
      end
    end
    Hd._test.auto = nil
    local brought, taken, rk = Hd.audit()
    local onTable = 0
    for i = 1, 4 do onTable = onTable + S.seats[i].stack end
    local bb = S.bb
    local stack, boughtIn = S.seats[1].stack, kept().bought
    -- (what the sitting cost the chips so far is all it bought in; none held for the payout: they go to Cs.MAX_CHIPS at most)
    local spent = wallet - H.chips()
    H.chips(0)
    local got = Hd.leave(s)
    return { leaks = leaks, stuck = stuck, negative = negative, over = over, flops = flops / hands, shows = shows / hands, stat = stat,
             rebuys = rebuys, newcomers = newcomers, raked = raked, rk = rk, sums = onTable + taken + rk == brought, bb = bb,
             wallet = spent == boughtIn and H.chips() == min(Cs.MAX_CHIPS, stack), stackNet = stack - boughtIn, got = got == stack,
             fractions = fractions, cash = s.money == cash }
  end
  local function told(r)
    local parts = {}
    for _, kind in ipairs({ "player", "tight", "steady", "loose", "wild" }) do
      local st = r.stat[kind]
      if st then
        parts[#parts + 1] = ("%s: in %d%% of pots, folds %d%%, bets %d%%, all-in %.1f%%, %+.0f bb/100"):format(kind,
          st.vpip / st.hands * 100, st.folds / max(1, st.acts) * 100, st.bets / max(1, st.acts) * 100, st.allin / st.hands * 100,
          st.net / r.bb / st.hands * 100)
      end
    end
    return table.concat(parts, "; ")
  end
  local HANDS_RUN = 2000
  for tableNo = 1, 4 do
    local r = simulate(tableNo, HANDS_RUN, ({ "steady", "tight", "steady", "wild" })[tableNo])
    T.check(r.leaks == 0 and r.sums, ("table %d, %d hands: the stacks, the pot, the rake and what left always sum to what was bought in (%d off)"):format(tableNo, HANDS_RUN, r.leaks))
    T.check(r.stuck == 0 and r.negative == 0 and r.over == 0, ("table %d: no hand stuck, no stack under zero, no bet over the round's, the rake within its rules (%d %d %d)"):format(tableNo, r.stuck, r.negative, r.over))
    T.check(r.raked == r.rk and r.wallet and r.got, ("table %d: the R-Chips paid exactly the buy-ins and got exactly the stack back (%+d)"):format(tableNo, r.stackNet))
    T.check(r.fractions == 0, ("table %d (%d / %d): every stack, bet, pot and rake a whole number of chips over %d hands (%d not)")
      :format(tableNo, Hd.TABLES[tableNo].sb, Hd.TABLES[tableNo].bb, HANDS_RUN, r.fractions))
    T.check(r.cash, ("table %d: the player's Pokédollars untouched through %d hands"):format(tableNo, HANDS_RUN))
    T.check(r.flops > 0.2 and r.flops < 0.75 and r.shows > 0.08 and r.shows < 0.5, ("table %d: a believable game: %.0f%% of hands see a flop, %.0f%% a showdown"):format(tableNo, r.flops * 100, r.shows * 100))
    tell(("table %d: flops %.0f%%, showdowns %.0f%%, rake %.1f bb/100; %s"):format(tableNo, r.flops * 100, r.shows * 100, r.raked / r.bb / HANDS_RUN * 100, told(r)))
    local believable = true
    for kind, st in pairs(r.stat) do
      local vpip, folds, allin = st.vpip / st.hands, st.folds / max(1, st.acts), st.allin / st.hands
      if st.hands > 300 and (vpip < 0.1 or vpip > 0.7 or folds < 0.12 or folds > 0.75 or allin > 0.08) then believable = false end
    end
    T.check(believable, "table " .. tableNo .. ": nobody folds everything or shoves every hand (" .. told(r) .. ")")
    local tight, loose, wild = r.stat.tight, r.stat.loose, r.stat.wild
    if tight and loose and wild and tight.hands > 500 and loose.hands > 500 and wild.hands > 500 then
      T.check(tight.vpip / tight.hands < loose.vpip / loose.hands and tight.vpip / tight.hands < wild.vpip / wild.hands,
        "table " .. tableNo .. ": the careful one plays fewer hands than the caller and the wild one")
      T.check(wild.bets / wild.acts > loose.bets / loose.acts * 2, "table " .. tableNo .. ": the wild one bets far more often than the caller")
    end
    T.check(r.newcomers > 3, "table " .. tableNo .. ": opponents came and went (" .. r.newcomers .. ")")
  end
  -- a careful player comes out ahead of them over a long run; a reckless one doesn't
  local LONG = 14000
  local careful = simulate(1, LONG, "tight")
  local reckless = simulate(1, LONG, "wild")
  local cNet = careful.stat.player.net / careful.bb / careful.stat.player.hands * 100
  local wNet = reckless.stat.player.net / reckless.bb / reckless.stat.player.hands * 100
  tell("careful player: " .. told(careful))
  tell("reckless player: " .. told(reckless))
  T.check(cNet > -12 and cNet < 60, ("a careful player over %d hands: %+.1f big blinds a hundred hands (beatable, no pushovers)"):format(LONG, cNet))
  T.check(wNet < cNet, ("a reckless one: %+.1f"):format(wNet))
  T.check(careful.leaks == 0 and reckless.leaks == 0 and careful.sums and reckless.sums, "every chip counted there too")
  T.check(careful.fractions == 0 and reckless.fractions == 0 and careful.cash and reckless.cash,
    ("the 1 / 2 table over %d hands twice: never a part of a chip (%d, %d), the Pokédollars untouched"):format(LONG, careful.fractions, reckless.fractions))
  local rakeShare = careful.raked / careful.bb / LONG * 100
  T.check(rakeShare > 5 and rakeShare < 60, ("the rake: %.1f big blinds a hundred hands from the whole table"):format(rakeShare))
  H.rng(nil)

  -- ------- the window
  local ARG = { TABLE = 5000, CARRY = 5010, CASH = 5011, FOLD = 5021, CALL = 5022, RAISE = 5023, LESS = 5024, MORE = 5025,
                NEXT = 5026, PRESET = 5030, DEAL = 5041, LEAVE = 5042, REBUY = 5043, HURRY = 5050, SKIP = 5051 }
  H.chips(5000)
  local W, sub = H.open("holdem")
  T.check(sub and sub.look and sub.state and sub.state.screen == "tables", "the window opens at the tables")
  local st = sub.state
  H.draw(W, false, 30)
  T.check(H.hasHit(ARG.TABLE + 1) and H.hasHit(ARG.TABLE + 2) and H.hasHit(ARG.TABLE + 3) and H.hasHit(ARG.TABLE + 4), "a card for each table")
  T.check(not H.press(W, "b") or W.state.sub == nil, "B at the tables goes back to the Casino")
  W, sub = H.open("holdem")
  st = sub.state
  H.draw(W, false, 10)
  -- by buttons: the fourth table is too dear
  H.go(W, "right") H.go(W, "right") H.go(W, "right")
  T.eq(st.cursor, 4, "the pad along the tables")
  H.press(W, "a")
  T.check(st.screen == "tables" and H.chips() == 5000 and st.toast, "a table the R-Chips held can't cover: told, nothing taken")
  for _ = 1, 4 do H.go(W, "left") end
  T.eq(st.cursor, 1, "(never off the end)")
  H.go(W, "right")
  H.press(W, "a")
  S = Hd.state()
  T.check(st.screen == "table" and H.chips() == 4500 and S.seated and S.phase == "idle", "A: sat down, the buy-in taken")
  H.draw(W, false, 20)
  T.check(H.hasHit(ARG.DEAL) and H.hasHit(ARG.LEAVE) and not H.hasHit(ARG.FOLD), "between hands: Deal and Leave")
  -- a hand by buttons: the opponents scripted, the cards named
  S.button = 4
  Hd._test.rig({ [1] = { c(A, HE), c(KING, HE) }, [2] = { c(9, SP), c(9, DI) }, [3] = { c(7, CL), c(2, SP) }, [4] = { c(QUEEN, SP), c(JACK, SP) },
                 board = { c(QUEEN, HE), c(9, HE), c(4, DI), c(3, HE), c(2, DI) } })
  script({ [4] = { { "raise", 30 }, { "call" }, { "fold" } }, [3] = { { "fold" } }, [2] = { { "call" }, { "raise", 40 }, { "call" }, { "check" }, { "allin" } } })
  H.press(W, "a")
  local t0c = H.now()
  T.check(S.on and S.phase == "preflop" and st.nextAt, "A: a hand dealt")
  H.draw(W, false, 20)
  T.check(H.press(W, "b") and S.on and st.screen == "table", "B during a hand does nothing")
  -- (until it's the player's turn: drawn frame by frame, the opponents taking their time)
  local function untilMine(limit)
    for _ = 1, limit or 600 do
      if st.mine or not S.on then return end
      H.draw(W, false, 1)
    end
  end
  untilMine()
  T.check(st.mine and S.turn == 1 and S.seats[4].last == "raise", "the opponent before the player raised; the player's turn")
  T.check(H.now() - t0c > 0.8, "the opponents take their time (" .. ("%.2f"):format(H.now() - t0c) .. " s)")
  H.draw(W, false, 5)
  T.check(H.hasHit(ARG.FOLD) and H.hasHit(ARG.CALL) and H.hasHit(ARG.RAISE) and H.hasHit(ARG.LESS) and H.hasHit(ARG.MORE)
    and H.hasHit(ARG.NEXT) and not H.hasHit(ARG.HURRY) and not H.hasHit(ARG.DEAL), "the player's turn: Fold, Call, Raise and the amount's arrows")
  T.check(st.focus == 2 and st.amount == 50, "the focus starts on Call; the raise at its least (50)")
  H.go(W, "up")
  T.check(st.amount == 60 and st.focus == 3, "Up: a bigger raise")
  H.go(W, "down") H.go(W, "down")
  T.eq(st.amount, 50, "Down: never under the least")
  H.press(W, "select")
  T.check(st.amount > 50 and st.amount < 500, "SELECT: the next step (half the pot: " .. st.amount .. ")")
  H.press(W, "select") H.press(W, "select")
  T.eq(st.amount, 500, "... the pot, then everything")
  H.press(W, "select")
  T.eq(st.amount, 50, "... and round to the least")
  H.go(W, "left")
  T.eq(st.focus, 2, "Left: back on Call")
  H.press(W, "a")
  T.check(S.seats[1].bet == 30 and S.seats[1].last == "call" and not st.mine, "A on Call: called")
  untilMine()
  T.check(st.mine and S.phase == "flop" and S.seats[2].last == "bet" and S.toCall == 40, "the flop; a bet to the player")
  H.go(W, "right") H.go(W, "right")
  T.eq(st.focus, 3, "Right: on Raise")
  H.press(W, "a")
  T.check(S.seats[1].bet == 80 and S.seats[1].last == "raise", "A on Raise: raised to the amount shown (80)")
  untilMine()
  T.check(st.mine and S.phase == "turn" and S.canCheck, "the turn; checked to the player")
  -- (A hurries the others along)
  H.press(W, "a")
  T.check(S.seats[1].last == "check", "A on Check")
  local frames = 0
  for _ = 1, 400 do
    if st.mine or not S.on then break end
    H.press(W, "a")
    H.draw(W, false, 1)
    frames = frames + 1
  end
  T.check(st.mine and S.phase == "river" and frames < 12, "A while the others act hurries them (" .. frames .. " frames)")
  T.check(S.seats[2].allin and S.toCall == S.seats[1].stack, "an all-in to call")
  H.press(W, "a")
  untilMine()
  H.draw(W, false, 5)
  T.check(not S.on and S.phase == "over" and S.showdown and S.winner == 1 and S.seats[1].cat == 6 and st.overT and st.showT,
    "the showdown: the player's flush wins")
  T.check(st.resT and not st.resDone, "the win is told a moment after the cards turn")
  H.press(W, "a")
  T.check(not S.on and S.phase == "over", "an A meant for the hand isn't a Deal: the showdown stays a moment")
  H.pass(1.2, W)
  T.check(st.resDone and st.resAmt == S.won and S.won > 900, "then the banner, with what the pot paid (" .. tostring(S.won) .. ")")
  T.check(H.hasHit(ARG.DEAL) and H.hasHit(ARG.LEAVE), "Deal and Leave again")
  H.pass(3, W)
  T.check(st.resT == nil, "the banner goes by itself")
  local stack = S.seats[1].stack
  T.check(kept().stack == stack and stack == 500 + S.net, "the stack in the save")
  -- Left / Right to Leave and back; B cashes out
  H.go(W, "right")
  T.eq(st.focus, 2, "Right: on Leave")
  H.go(W, "left")
  T.eq(st.focus, 1, "Left: on Deal")
  plays0 = counts()
  T.check(H.press(W, "b") and st.screen == "tables" and H.chips() == 4500 + stack and not kept() and st.cashT, "B between hands: cashed out, back at the tables")
  plays1 = counts()
  T.eq(plays1, plays0 + 1, "the sitting counted")
  H.pass(3.2, W)
  T.check(st.cashT == nil, "the cash-out told, then gone")
  H.press(W, "b")
  T.check(W.state.sub == nil, "B at the tables: back to the Casino")

  -- a hand by taps
  H.chips(5000)
  W, sub = H.open("holdem")
  st = sub.state
  H.draw(W, false, 10)
  W.tap(ARG.TABLE + 3)
  S = Hd.state()
  T.check(st.screen == "table" and H.chips() == 2500 and S.bb == 50, "a tap on a table: sat down")
  H.draw(W, false, 10)
  S.button = 4
  script({ [4] = { { "fold" } }, [2] = { { "call" }, { "check" }, { "raise", 200 } }, [3] = { { "check" }, { "check" }, { "fold" } } })
  W.tap(ARG.DEAL)
  T.check(S.on, "a tap on Deal")
  H.draw(W, false, 40)
  T.check(H.hasHit(ARG.HURRY) or st.mine, "the table itself hurries the others")
  for _ = 1, 30 do
    if st.mine then break end
    W.tap(ARG.HURRY)
    H.draw(W, false, 1)
  end
  T.check(st.mine and S.toCall == 50, "(the player's turn, on the button)")
  W.tap(ARG.MORE)
  T.eq(st.amount, 150, "a tap on the amount's right arrow")
  W.tap(ARG.LESS)
  T.eq(st.amount, 100, "... and its left")
  W.tap(ARG.NEXT)
  T.check(st.amount > 100, "a tap on the amount: the next step")
  H.drawIn(W, 254, 116, 2)
  T.check(H.hasHit(ARG.PRESET + 1) and H.hasHit(ARG.PRESET + 4), "wide: Min, 1/2, Pot, Max beside it")
  W.tap(ARG.PRESET + 4)
  T.eq(st.amount, 2500, "Max: everything")
  W.tap(ARG.PRESET + 1)
  T.eq(st.amount, 100, "Min: the least")
  W.tap(ARG.PRESET + 3)
  local potBet = st.amount
  T.eq(potBet, 50 + 125, "Pot: the call and the pot after it again")
  W.tap(ARG.RAISE)
  T.check(S.seats[1].bet == potBet and S.seats[1].last == "raise" and not st.mine, "a tap on Raise")
  for _ = 1, 60 do
    if st.mine or not S.on then break end
    W.tap(ARG.HURRY)
    H.draw(W, false, 1)
  end
  T.check(st.mine and S.phase == "flop" and S.canCheck, "(the flop, checked to the player)")
  W.tap(ARG.CALL)
  T.eq(S.seats[1].last, "check", "a tap on Check")
  for _ = 1, 60 do
    if st.mine or not S.on then break end
    W.tap(ARG.HURRY)
    H.draw(W, false, 1)
  end
  T.check(st.mine and S.phase == "turn" and S.toCall == 200, "(the turn, a bet to the player)")
  W.tap(ARG.FOLD)
  T.check(S.seats[1].folded and S.on, "a tap on Fold")
  H.draw(W, false, 3)
  T.check(H.hasHit(ARG.SKIP), "folded: Skip")
  W.tap(ARG.SKIP)
  T.check(not S.on and S.phase == "over" and S.winner == 2, "a tap on Skip: straight to the hand's end")
  H.draw(W, false, 30)
  stack = S.seats[1].stack
  T.eq(stack, 2500 - potBet, "what was bet is lost")
  -- back to the Casino mid-hand: the hand is settled, the seat waits
  script({})
  S.button = 4
  W.tap(ARG.DEAL)
  H.draw(W, false, 30)
  T.check(S.on, "(another hand on)")
  W.tap(9100)
  T.check(W.state.sub == nil and not S.on and kept() and kept().stack == Hd.state().seats[1].stack, "the way back mid-hand: the hand settled, the stack kept")
  stack = kept().stack
  W.open("holdem")
  sub = W.state.sub
  st = sub.state
  H.draw(W, false, 20)
  T.check(st.screen == "tables" and H.hasHit(ARG.CARRY) and H.hasHit(ARG.CASH) and not H.hasHit(ARG.TABLE + 1), "the next visit: Carry on or Cash out")
  W.tap(ARG.CARRY)
  T.check(st.screen == "table" and Hd.state().seats[1].stack == stack, "Carry on: at the table with the stack")
  H.draw(W, false, 10)
  W.tap(ARG.LEAVE)
  T.check(st.screen == "tables" and H.chips() == 2500 + stack and not kept(), "a tap on Leave: cashed out")
  -- busted: Rebuy or Leave
  W.tap(ARG.TABLE + 2)
  S = Hd.state()
  H.draw(W, false, 5)
  S.button = 4
  Hd._test.rig({ [1] = { c(KING, HE), c(KING, DI) }, [2] = { c(A, HE), c(A, DI) }, board = { c(2, CL), c(7, SP), c(9, HE), c(JACK, DI), c(3, CL) } })
  script({ [4] = { { "fold" } }, [2] = { { "call" } }, [3] = { { "fold" } } })
  W.tap(ARG.DEAL)
  for _ = 1, 200 do
    if st.mine then break end
    H.draw(W, false, 1)
  end
  W.tap(ARG.PRESET + 4)
  W.tap(ARG.RAISE)
  T.check(S.seats[1].allin, "(all-in)")
  for _ = 1, 600 do
    if not S.on then break end
    H.draw(W, false, 1)
  end
  H.draw(W, false, 30)
  T.check(S.busted and H.hasHit(ARG.REBUY) and H.hasHit(ARG.LEAVE) and not H.hasHit(ARG.DEAL), "out of chips: Rebuy or Leave")
  local m0 = H.chips()
  W.tap(ARG.REBUY)
  T.check(H.chips() == m0 - 500 and S.seats[1].stack == 500 and not Hd.state().busted, "a tap on Rebuy")
  H.draw(W, false, 60)
  T.check(H.hasHit(ARG.DEAL), "Deal again")
  -- closing the window mid-hand settles it
  script({})
  W.tap(ARG.DEAL)
  T.check(S.on, "(a hand on)")
  H.draw(W, false, 20)
  W.close()
  T.check(not Hd.state().on and kept() and kept().stack == Hd.state().seats[1].stack, "closing mid-hand: settled, the seat kept")
  -- a hand left on by a window that never closed (a reset under the Kanto Gear's): the next window settles it as it
  -- opens, as the other tables do -- else Carry on sat at a hand that window never steps
  script({})
  S = Hd.state()
  S.button = 4
  T.check(Hd.deal() and S.on and S.turn == 4, "(a hand dealt by the model alone, an opponent to act)")
  W, sub = H.open("holdem")
  st = sub.state
  S = Hd.state()
  T.check(not S.on and S.phase == "over" and S.seats[1].folded and kept() and kept().stack == S.seats[1].stack,
    "a new window settles a hand left on before anything is shown; the seat kept")
  H.draw(W, false, 10)
  W.tap(ARG.CARRY)
  H.draw(W, false, 20)
  T.check(st.screen == "table" and H.hasHit(ARG.DEAL) and H.hasHit(ARG.LEAVE), "Carry on: at the table between hands, Deal and Leave")
  W.close()
  Hd._test.brain = nil
  Hd.leave(s)

  -- ------- the Masquerade in the window: the guests' faces and words, Meowscarada's commentary
  -- (its words must be the mod's English for it: merged, or read from CASINO_WORDS above)
  local wordsThere = H.env.T.has ~= nil and H.env.T.has("holdem.say.wild.raise.1") and H.env.T.has("host.holdem.hello.1")
    and H.env.T.has("holdem.guest.14")
  T.check(wordsThere, "the Masquerade's words are in the mod's English (until they're merged: CASINO_WORDS=<their folder>)")
  if wordsThere then
  do
    local Hs = H.env.casinoHs
    T.check(type(Hs) == "table", "the hosts' kit is there (env.casinoHs)")
    H.chips(20000)
    W, sub = H.open("holdem")
    st = sub.state
    local X = sub._test
    T.check(type(X) == "table" and X.host and X.host.key == "meowscarada" and X.host.name ~= nil, "Meowscarada is the dealer, its name on its panel")
    local okHosts = true
    for k, row in ipairs(Hd.PEOPLE) do
      local g = X.guests[k]
      if not (g and g.key == "g" .. tostring(row[3]) and g.faces == g.key .. "_f" and g.words == "holdem.say." .. row[2]) then okHosts = false end
    end
    T.check(okHosts, "a host for each guest: its sprite, its portraits, its style's words")
    local function guestOf(i) return X.guests[S.seats[i].person] end
    local function faceOf(i, m) return X.faces[S.seats[i].kind][m] end
    -- (the talk's dice: `never` nobody says a word in passing and the dealer keeps quiet where it may; `always`
    -- everybody does)
    local function never(n) return n end
    local function always() return 1 end
    -- frames until the hand is the player's or over
    local function toMine(limit)
      for _ = 1, limit or 900 do
        if st.mine or not S.on then return end
        H.draw(W, false, 1)
      end
    end
    local function toEnd(limit)
      for _ = 1, limit or 1500 do
        if not S.on then return end
        H.draw(W, false, 1)
      end
    end
    H.draw(W, false, 10)
    -- sitting down: the dealer's welcome, then a guest's
    X.dice(never)
    W.tap(ARG.TABLE + 2)
    S = Hd.state()
    T.check(st.screen == "table" and st.dEvent == "hello" and st.dSaid == 1 and Hs.talking(X.host)
      and isLine("host.holdem.hello.", X.host.text), "sitting down: Meowscarada's welcome (" .. tostring(X.host.text) .. ")")
    T.eq(st.said, 0, "(the guests wait their turn)")
    H.pass(2.6, W)
    local greeter = guestOf(st.talkSeat)
    T.check(st.said == 1 and st.talkEvent == "sit" and st.talkSeat >= 2 and greeter and Hs.talking(greeter)
      and isLine("holdem.say." .. S.seats[st.talkSeat].kind .. ".sit.", greeter.text),
      "then one of the guests says hello in its own voice (" .. tostring(greeter and greeter.text) .. ")")
    T.eq(greeter.rest, faceOf(st.talkSeat, "sit"), "its face with it")
    H.pass(4, W)

    -- a hand: the faces follow what each does, nothing said in passing while the dice say no
    stacks(500, 500, 500, 500)
    S.button = 4
    Hd._test.rig({ [1] = { c(A, HE), c(A, DI) }, [2] = { c(7, CL), c(2, SP) }, [3] = { c(9, SP), c(8, DI) }, [4] = { c(KING, SP), c(KING, CL) },
                   board = { c(QUEEN, HE), c(4, DI), c(3, SP), c(10, CL), c(6, HE) } })
    script({ [4] = { { "raise", 20 }, { "raise", 10 }, { "check" }, { "check" } }, [2] = { { "fold" } }, [3] = { { "fold" } } })
    local said0, dSaid0 = st.said, st.dSaid
    W.tap(ARG.DEAL)
    T.check(S.on and X.host.anim == "Swing" and X.host.once, "the deal: Meowscarada's spin")
    T.check(guestOf(2).rest == "Normal" and guestOf(3).rest == "Normal" and guestOf(4).rest == "Normal", "a new hand: every face at rest")
    toMine()
    T.check(st.mine and S.seats[4].last == "raise" and guestOf(4).rest == faceOf(4, "raise")
      and (guestOf(4).rest == "Determined" or guestOf(4).rest == "Happy"), "a raise: Determined or Happy (" .. tostring(guestOf(4).rest) .. ")")
    T.eq(st.acts, 1, "(one action of the guests' seen)")
    W.tap(ARG.CALL)
    toMine()
    T.check(S.phase == "flop" and S.seats[2].last == "fold" and S.seats[3].last == "fold" and guestOf(3).rest == "Sigh" and guestOf(2).rest == "Sigh",
      "a fold: Sigh")
    T.check(S.seats[4].last == "bet" and S.seats[4].aggr, "(the flop: a bet to the player)")
    T.check(st.said == said0 and st.dSaid == dSaid0, "the dice said no: no word in passing, none for the deal or the flop")
    -- (the dice say yes: the next thing a guest does, it says so, in its style's words for that)
    X.dice(always)
    W.tap(ARG.CALL)
    toMine()
    local g4 = guestOf(4)
    T.check(S.phase == "turn" and S.seats[4].last == "check" and st.said == said0 + 1 and st.talkSeat == 4 and st.talkEvent == "check"
      and Hs.talking(g4) and isLine("holdem.say." .. S.seats[4].kind .. ".check.", g4.text),
      "a word in passing: seat 4 checks and says so (" .. tostring(g4.text) .. ")")
    T.check(st.dEvent == "turn" and isLine("host.holdem.turn.", X.host.text), "and Meowscarada calls the turn (" .. tostring(X.host.text) .. ")")
    X.dice(never)
    W.tap(ARG.CALL)
    toMine()
    W.tap(ARG.CALL)
    toEnd()
    -- the showdown: the dealer calls it; the cards turn, then the faces; who lost a good hand says so
    T.check(S.showdown and S.winner == 1 and st.dEvent == "show" and isLine("host.holdem.show.", X.host.text), "the showdown: Meowscarada calls it")
    T.check(g4.rest ~= faceOf(4, "beat") and g4.rest ~= faceOf(4, "out"), "(the faces wait for the cards to turn)")
    H.pass(1.1, W)
    T.check(S.seats[4].cat == 2 and g4.rest == faceOf(4, "out"), "a small pot lost: Sigh")
    H.pass(1.2, W)
    T.check(st.dEvent == "win" and isLine("host.holdem.win.", X.host.text), "then the pot is the player's, and it says so (" .. tostring(X.host.text) .. ")")
    H.pass(3, W)

    -- a guest's all-in: always said, Shouting, the dealer after it with its name; the player's call
    stacks(500, 500, 500, 500)
    S.button = 4
    Hd._test.rig({ [1] = { c(A, HE), c(A, DI) }, [4] = { c(KING, SP), c(KING, CL) }, board = { c(QUEEN, HE), c(4, DI), c(3, SP), c(10, CL), c(6, HE) } })
    script({ [4] = { { "allin" } }, [2] = { { "fold" } }, [3] = { { "fold" } } })
    said0, dSaid0 = st.said, st.dSaid
    W.tap(ARG.DEAL)
    toMine()
    g4 = guestOf(4)
    local name4 = H.en[S.seats[4].name]
    T.check(S.seats[4].allin and g4.rest == "Shouting" and st.said == said0 + 1 and st.talkSeat == 4 and st.talkEvent == "allin"
      and isLine("holdem.say." .. S.seats[4].kind .. ".allin.", g4.text), "an all-in: Shouting, and always said (" .. tostring(g4.text) .. ")")
    H.pass(1.2, W)
    T.check(st.dEvent == "allin" and isLine("host.holdem.allin.", X.host.text, name4), "Meowscarada calls it by name (" .. tostring(X.host.text) .. ")")
    H.pass(1.2, W)
    -- (the player's own all-in: the dealer's line for it, one of those still in has a word)
    said0 = st.said
    W.tap(ARG.CALL)
    T.check(S.seats[1].allin and st.dEvent == "mine" and isLine("host.holdem.mine.", X.host.text), "the player's all-in: Meowscarada's line for it")
    H.pass(0.5, W)
    T.eq(st.said, said0, "(a moment first)")
    for _ = 1, 30 do
      if st.said > said0 then break end
      H.draw(W, false, 1)
    end
    local hero = st.talkSeat
    T.check(st.said == said0 + 1 and hero >= 2 and st.talkEvent == "hero" and guestOf(hero).rest == faceOf(hero, "hero")
      and isLine("holdem.say." .. S.seats[hero].kind .. ".hero.", guestOf(hero).text),
      "and one of the guests has a word about it (" .. tostring(guestOf(hero).text) .. ")")
    toEnd()
    local petals0 = st.petals
    T.check(S.showdown and S.winner == 1 and S.net >= 450, "(the Aces hold: a big pot)")
    H.pass(1.15, W)
    T.check(g4.rest == faceOf(4, "lose") and (g4.rest == "Angry" or g4.rest == "Crying"), "a big pot lost: Angry or Crying (" .. tostring(g4.rest) .. ")")
    H.pass(0.9, W)
    T.check(st.dEvent == "big" and isLine("host.holdem.big.", X.host.text) and st.petals == petals0 + 1,
      "the player's big win: Meowscarada's bravo and its petals (" .. tostring(X.host.text) .. ")")
    said0 = st.said
    H.pass(3.2, W)
    T.check(st.said == said0 + 1 and st.talkSeat == 4 and st.talkEvent == "lose" and isLine("holdem.say." .. S.seats[4].kind .. ".lose.", g4.text),
      "once the banner has gone the one who lost it says so (" .. tostring(g4.text) .. ")")
    H.pass(3, W)

    -- a newcomer: the dealer makes it known, it says hello; then a guest takes a pot, joyous
    local broke = S.seats[4].name
    T.check(S.seats[4].stack == 0, "(seat 4 is broke)")
    S.button = 4
    Hd._test.rig({ [1] = { c(7, CL), c(2, SP) }, [2] = { c(A, HE), c(A, DI) }, [3] = { c(KING, SP), c(KING, CL) },
                   board = { c(QUEEN, HE), c(4, DI), c(3, SP), c(10, CL), c(6, HE) } })
    script({ [4] = { { "fold" } }, [2] = { { "raise", 30 }, { "raise", 100 }, { "allin" } }, [3] = { { "call" }, { "call" }, { "call" } } })
    said0 = st.said
    W.tap(ARG.DEAL)
    local newName = H.en[S.seats[4].name]
    T.check(S.seats[4].fresh == S.hand and S.seats[4].name ~= broke and st.dEvent == "new" and isLine("host.holdem.new.", X.host.text, newName),
      "a newcomer: Meowscarada makes it known (" .. tostring(X.host.text) .. ")")
    T.eq(guestOf(4).rest, faceOf(4, "sit"), "the newcomer's face")
    -- (it says hello before its first turn comes: the hand waits for the player below, the frames don't)
    H.pass(0.9, W)
    T.check(st.said == said0, "(not yet)")
    for _ = 1, 40 do
      if st.said > said0 then break end
      H.draw(W, false, 1)
    end
    T.check(st.said == said0 + 1 and st.talkSeat == 4 and st.talkEvent == "sit", "and it says hello as it sits down")
    toMine()
    W.tap(ARG.FOLD)
    X.dice(never)
    toEnd()
    local winner = S.winner
    T.check(S.showdown and winner == 2 and S.seats[3].stack == 0, "(seat 2's Aces take seat 3's stack)")
    H.pass(1.1, W)
    local g2, g3 = guestOf(2), guestOf(3)
    T.check(g2.rest == "Joyous" and st.talkSeat == 2 and st.talkEvent == "win" and isLine("holdem.say." .. S.seats[2].kind .. ".win.", g2.text),
      "a guest's win: Joyous, and it says so (" .. tostring(g2.text) .. ")")
    T.check(g3.rest == faceOf(3, "lose"), "the one it beat: its face for a big pot lost (" .. tostring(g3.rest) .. ")")
    H.pass(0.8, W)
    T.check(st.dEvent == "take" and isLine("host.holdem.take.", X.host.text, H.en[S.seats[2].name]), "Meowscarada: who took it (" .. tostring(X.host.text) .. ")")
    H.pass(1.6, W)
    T.check(st.talkSeat == 3 and st.talkEvent == "lose" and not Hs.talking(g2), "then the loser's word, the winner's put away (one guest at a time)")
    H.pass(3, W)

    -- a bluff shown: a bet after the flop with nothing, called down
    stacks(500, 500, 500, 500)
    S.button = 4
    Hd._test.rig({ [1] = { c(A, HE), c(QUEEN, DI) }, [4] = { c(7, CL), c(2, SP) }, board = { c(QUEEN, HE), c(4, DI), c(3, SP), c(10, CL), c(6, HE) } })
    script({ [4] = { { "raise", 20 }, { "raise", 20 }, { "check" }, { "check" } }, [2] = { { "fold" } }, [3] = { { "fold" } } })
    W.tap(ARG.DEAL)
    toMine()
    W.tap(ARG.CALL)
    toMine()
    T.check(S.phase == "flop" and S.seats[4].last == "bet" and S.seats[4].aggr, "(a bet on the flop, with nothing)")
    W.tap(ARG.CALL)
    toMine() W.tap(ARG.CALL) toMine() W.tap(ARG.CALL)
    toEnd()
    g4 = guestOf(4)
    T.check(S.showdown and S.winner == 1 and S.seats[4].cat == 1, "(called down: seven high)")
    H.pass(1.2, W)
    T.eq(g4.rest, "Surprised", "a bluff shown: Surprised")
    H.pass(2.4, W)
    T.check(st.talkSeat == 4 and st.talkEvent == "bluff" and isLine("holdem.say." .. S.seats[4].kind .. ".bluff.", g4.text),
      "and it owns up, once the player's banner has gone (" .. tostring(g4.text) .. ")")
    H.pass(3, W)

    -- a careful one's call: Worried; a caller's: its own
    for _ = 1, 30 do
      local tight
      for i = 2, 4 do if S.seats[i].kind == "tight" then tight = i end end
      if tight then break end
      S.seats[2].stack = 0
      kept().stack = S.seats[1].stack
      Hd._test.brain = function() return "fold" end
      W.tap(ARG.DEAL)
      toMine() W.tap(ARG.FOLD) toEnd()
      H.pass(1.2, W)
    end
    local tight
    for i = 2, 4 do if S.seats[i].kind == "tight" then tight = i end end
    T.check(tight ~= nil, "(a careful guest at the table)")
    if tight then
      Hd._test.brain = function(seat) return "call" end
      W.tap(ARG.DEAL)
      toMine()
      for _ = 1, 8 do
        if S.seats[tight].last == "call" or not S.on then break end
        W.tap(ARG.CALL)
        toMine()
      end
      T.check(S.seats[tight].last == "call" and guestOf(tight).rest == "Worried", "a careful one's call: Worried")
      for i = 2, 4 do
        if i ~= tight and S.seats[i].last == "call" then
          T.check(guestOf(i).rest == faceOf(i, "call") and guestOf(i).rest ~= "Worried", "another's call: " .. tostring(guestOf(i).rest))
        end
      end
      Hd._test.brain = function() return "fold" end
      if st.mine then W.tap(ARG.FOLD) end
      toEnd()
      H.pass(1.5, W)
    end

    -- one guest at a time; a big moment cuts in, a word in passing doesn't; nothing from the table's dice
    X.dice(nil)
    H.pass(8, W)
    local calls = 0
    H.rng(function(n)
      calls = calls + 1
      if n then return 1 end
      return 0.5
    end)
    T.check(X.guest(2, "raise", 1) and Hs.talking(guestOf(2)), "a guest's word")
    T.check(not X.guest(3, "call", 1) and not Hs.talking(guestOf(3)) and Hs.talking(guestOf(2)), "another's word in passing doesn't cut in on a line just begun")
    H.pass(1.4, W)
    T.check(X.guest(3, "call", 1) and Hs.talking(guestOf(3)) and not Hs.talking(guestOf(2)), "a moment later it may: the first is put away")
    T.check(X.guest(4, "allin", 2) and Hs.talking(guestOf(4)) and not Hs.talking(guestOf(3)), "a big moment cuts in at once")
    T.check(not X.guest(2, "call", 1), "(and isn't cut short by a word in passing)")
    T.check(X.dealer("deal", 1) and not X.dealer("flop", 1), "the dealer: a line in passing isn't cut short by the next")
    T.check(X.dealer("show", 2) and st.dEvent == "show", "(a call of its own is)")
    T.eq(calls, 0, "the talk draws nothing from the table's dice")
    H.rng(nil)
    -- (three in a row are three different lines)
    H.pass(6, W)
    local seen, repeats = {}, 0
    for _ = 1, 12 do
      X.guest(2, "raise", 3)
      local text = guestOf(2).text
      if seen[1] == text or seen[2] == text then repeats = repeats + 1 end
      seen[2], seen[1] = seen[1], text
    end
    T.eq(repeats, 0, "a guest never says the line it just said, nor the one before")

    -- idle: between hands, with nothing happening, someone has a word now and then
    H.pass(8, W)
    said0, dSaid0 = st.said, st.dSaid
    local idleOnly = true
    for _ = 1, 60 * 60 do
      W.input(H.input(), H.NONE)
      H.draw(W, false, 1)
      if st.said > said0 and st.talkEvent ~= "idle" then idleOnly = false end
      if st.dSaid > dSaid0 and st.dEvent ~= "idle" then idleOnly = false end
    end
    T.check(st.said + st.dSaid - said0 - dSaid0 >= 2 and st.said + st.dSaid - said0 - dSaid0 <= 8 and idleOnly,
      "a minute of nothing: a few idle words (" .. (st.said - said0) .. " the guests', " .. (st.dSaid - dSaid0) .. " the dealer's)")

    -- folded and skipped to the end: the faces change, nobody talks over it
    X.dice(always)
    H.pass(6, W)
    stacks(500, 500, 500, 500)
    S.button = 4
    script({ [4] = { { "raise", 30 } }, [2] = { { "call" } }, [3] = { { "call" } } })
    W.tap(ARG.DEAL)
    toMine()
    W.tap(ARG.FOLD)
    said0, dSaid0 = st.said, st.dSaid
    H.draw(W, false, 2)
    W.tap(ARG.SKIP)
    T.check(not S.on and st.said == said0 and st.dSaid == dSaid0, "Skip: the hand's end at once, nothing said over it")
    T.check(S.winner > 1 and guestOf(S.winner).rest == "Joyous", "(the winner's face all the same)")
    H.pass(1.5, W)
    X.dice(nil)

    -- about one action in three, at the table's own pace (a hundred seconds of it, the computer in the player's seat)
    Hd._test.brain = nil
    Hd._test.auto = "steady"
    H.pass(4, W)
    local acts0
    said0, acts0 = st.said, st.acts
    for _ = 1, 60 * 150 do
      if not S.on then
        st.overT = nil
        if S.busted then W.tap(ARG.REBUY) else W.tap(ARG.DEAL) end
      elseif st.mine then
        st.nextAt = H.now()
      end
      H.draw(W, false, 1)
    end
    Hd._test.auto = nil
    local acts, said = st.acts - acts0, st.said - said0
    tell(("%d lines over %d actions of the guests' (%.0f%%)"):format(said, acts, said / max(1, acts) * 100))
    T.check(acts >= 60 and said / acts > 0.15 and said / acts < 0.62,
      ("the guests have a word about one action in three, more with the big moments (%d lines, %d actions)"):format(said, acts))
    if S.on then
      st.mine = false
      W.close()
    end
    Hd.leave(s)

    -- nothing said by the cards: the same table, the same actions, the same dice -- other cards, the same words
    local function transcript(rig)
      H.chips(20000)
      math.randomseed(4711)
      H.rng(function(n)
        if n then return math.random(n) end
        return math.random()
      end)
      W, sub = H.open("holdem")
      st = sub.state
      local X2 = sub._test
      local k = 0
      X2.dice(function(n)
        k = k + 1
        return (k * 7 + 3) % n + 1
      end)
      H.draw(W, false, 5)
      W.tap(ARG.TABLE + 2)
      S = Hd.state()
      H.rng(nil)
      local out = {}
      local lastSaid, lastD = st.said, st.dSaid
      local function note()
        if st.said ~= lastSaid then
          lastSaid = st.said
          out[#out + 1] = st.talkSeat .. ":" .. tostring(st.talkEvent) .. ":" .. tostring(X2.guests[S.seats[st.talkSeat].person].text)
        end
        if st.dSaid ~= lastD then
          lastD = st.dSaid
          out[#out + 1] = "d:" .. tostring(st.dEvent) .. ":" .. tostring(X2.host.text)
        end
      end
      S.button = 4
      Hd._test.rig(rig)
      script({ [4] = { { "raise", 30 }, { "check" }, { "raise", 40 }, { "check" } }, [2] = { { "call" }, { "check" }, { "call" }, { "check" } },
               [3] = { { "call" }, { "check" }, { "fold" } } })
      W.tap(ARG.DEAL)
      for _ = 1, 2400 do
        if st.mine then W.tap(ARG.CALL) end
        note()
        if not S.on then break end
        H.draw(W, false, 1)
      end
      note()
      local names = S.seats[2].name .. S.seats[3].name .. S.seats[4].name
      Hd._test.brain = nil
      W.close()
      Hd.leave(s)
      return table.concat(out, " | "), names, #out
    end
    local t1, n1, lines1 = transcript({ [1] = { c(5, HE), c(5, DI) }, [2] = { c(A, HE), c(A, DI) }, [3] = { c(KING, SP), c(KING, CL) }, [4] = { c(QUEEN, SP), c(QUEEN, CL) },
                                        board = { c(2, CL), c(7, SP), c(9, HE), c(JACK, DI), c(3, CL) } })
    local t2, n2 = transcript({ [1] = { c(5, HE), c(5, DI) }, [2] = { c(8, CL), c(4, SP) }, [3] = { c(10, SP), c(6, CL) }, [4] = { c(JACK, SP), c(2, HE) },
                                board = { c(2, CL), c(7, SP), c(9, HE), c(JACK, DI), c(3, CL) } })
    T.check(n1 == n2 and lines1 >= 4, "(the same guests, a hand's worth of talk: " .. lines1 .. " lines)")
    T.check(t1 == t2, "up to the showdown nothing said depends on a card nobody can see: other cards, the same words")
    Hd._test.brain = nil
    H.rng(nil)
  end

  -- every window shape: the seats, the board, the player's cards and the bubbles' places inside the table, nothing
  -- over anything else
  do
    H.chips(20000)
    W, sub = H.open("holdem")
    st = sub.state
    local X = sub._test
    local Lw = X.layout
    H.draw(W, false, 5)
    W.tap(ARG.TABLE + 1)
    S = Hd.state()
    local function over(ax, ay, aw, ah, bx, by, bw, bh)
      return ax < bx + bw - 0.01 and bx < ax + aw - 0.01 and ay < by + bh - 0.01 and by < ay + ah - 0.01
    end
    local SHAPES = { { 264, 108, "16:9" }, { 204, 108, "4:3" }, { 164, 210, "tall" }, { 120, 140, "the pad" }, { 152, 120, "the Kanto Gear's" },
                     { 300, 150, "a big window" }, { 186, 100, "narrow 4:3" }, { 254, 116, "the tests' wide" }, { 158, 196, "the tests' tall" } }
    for _, shape in ipairs(SHAPES) do
      H.drawIn(W, shape[1], shape[2], 3)
      local L = Lw
      local x0, x1, y0, y1 = L.x, L.x + L.w, L.y, L.y + L.th
      local bad = {}
      local boardW = L.bcw * 5 + 6
      for i = 2, 4 do
        if L.mx[i] < x0 - 0.01 or L.mx[i] + L.mw > x1 + 0.01 or L.my[i] < L.fy or L.my[i] + L.mh > y1 then bad[#bad + 1] = "seat " .. i .. " off the table" end
        if i < 4 and L.mx[i] + L.mw > L.mx[i + 1] + 0.01 then bad[#bad + 1] = "seats " .. i .. " and " .. (i + 1) .. " meet" end
        if over(L.mx[i], L.my[i], L.mw, L.mh + 6.5, L.boardX, L.boardY, boardW, L.bch) then bad[#bad + 1] = "seat " .. i .. " over the board" end
        if over(L.mx[i], L.my[i], L.mw, L.mh + 6.5, L.myX, L.myY, L.mcw * 2 + 1.5, L.mch) then bad[#bad + 1] = "seat " .. i .. " over the player's cards" end
        if L.och > L.cs + 0.01 or L.ocw * 2 + 0.8 > L.mw - L.cs - 1.4 then bad[#bad + 1] = "seat " .. i .. "'s cards don't fit beside its face" end
        if not L.one then
          -- (a bubble's place: under its seat, room for two lines, clear of the board and the player's cards)
          local bw = L.sbw[i]
          local bx = L.sal[i] < 0 and L.sbx[i] or (L.sal[i] > 0 and L.sbx[i] - bw or L.sbx[i] - bw / 2)
          if bw < 40 or L.sbh[i] < 12 then bad[#bad + 1] = "seat " .. i .. "'s bubble has no room (" .. ("%.1f x %.1f"):format(bw, L.sbh[i]) .. ")" end
          if bx < x0 - 0.01 or bx + bw > x1 + 0.01 then bad[#bad + 1] = "seat " .. i .. "'s bubble off the table" end
          if L.sby[i] < L.my[i] + L.mh then bad[#bad + 1] = "seat " .. i .. "'s bubble over its seat" end
          if over(bx, L.sby[i], bw, 12, L.boardX, L.boardY, boardW, L.bch) then bad[#bad + 1] = "seat " .. i .. "'s bubble over the board" end
          if over(bx, L.sby[i], bw, 12, L.myX, L.myY, L.mcw * 2 + 1.5, L.mch) then bad[#bad + 1] = "seat " .. i .. "'s bubble over the player's cards" end
          if over(bx, L.sby[i], bw, 12, L.myX + L.mcw * 2 + 4, L.plateY, L.plateW, 12.5) then bad[#bad + 1] = "seat " .. i .. "'s bubble over the player's plate" end
        end
        if L.spr and (L.gx[i] < x0 + 4 or L.gx[i] > x1 - 4 or L.gfoot[i] - 30 * L.px < y0 - 0.5) then bad[#bad + 1] = "guest " .. i .. " out of the room" end
      end
      if L.boardX < x0 or L.boardX + boardW > x1 or L.boardY < L.fy or L.boardY + L.bch > L.myY + 0.01 then bad[#bad + 1] = "the board" end
      if L.myY + L.mch > y1 + 0.01 or L.myX < x0 then bad[#bad + 1] = "the player's cards" end
      if over(L.cx - 16, L.potY, 32, 6.4, L.boardX, L.boardY, boardW, L.bch) or over(L.cx - 16, L.potY, 32, 6.4, L.myX, L.myY, L.mcw * 2 + 1.5, L.mch) then
        bad[#bad + 1] = "the pot over the cards"
      end
      -- the dealer in the room, whole; its panel in the room with space for its name's tab and two lines
      if L.dealFoot - 29 * L.px < y0 - 0.01 or L.dealFoot > L.fy + 1.5 or L.px <= 0 then bad[#bad + 1] = "the dealer out of the room" end
      if L.cmW < 44 or L.cmH < 11 or L.cmX < x0 or L.cmX + L.cmW > x1 + 0.01 or L.cmY < y0 then bad[#bad + 1] = ("the dealer's panel (%.1f x %.1f)"):format(L.cmW, L.cmH) end
      if L.spr and L.cols and L.dealFoot > L.gfoot[2] - 20 * L.px then bad[#bad + 1] = "the dealer's gallery not over the guests" end
      T.check(#bad == 0, ("%s (%d x %d): %s; everything in its place (%s)"):format(shape[3], shape[1], shape[2],
        L.cols and (L.spr and "seats in columns under the guests' chairs" or "seats in columns, one panel") or "the room along the top",
        table.concat(bad, ", ")))
    end
    -- (where everybody's words are in the dealer's one panel, a guest's name is on its tab; at its seat, no tab)
    H.drawIn(W, 120, 140, 2)
    T.check(Lw.one and not Lw.spr and X.guests[S.seats[2].person].name ~= nil and X.guests[S.seats[2].person].name == H.K.upper(H.en[S.seats[2].name]),
      "a small window: no chairs, one panel for everybody, a guest's name on its tab")
    X.show(2, "Check.", "Normal")
    X.show(0, H.en["host.holdem.hello.1"], "Happy")
    local kbOne = H.garbageOf(60, function() H.drawIn(W, 120, 140, 1) end)
    H.drawIn(W, 264, 108, 2)
    T.check(not Lw.one and Lw.spr and not Lw.cols and X.guests[S.seats[2].person].name == nil, "a wide one: the guests in their chairs, their words at their seats")
    X.show(2, H.en["holdem.say.loose.beat.4"], "Crying")
    X.show(0, H.en["host.holdem.hello.1"], "Happy")
    H.drawIn(W, 264, 108, 30)
    local kbWide = H.garbageOf(60, function() H.drawIn(W, 264, 108, 1) end)
    H.drawIn(W, 164, 210, 2)
    T.check(Lw.cols and Lw.spr and not Lw.one, "a tall one: the chairs under the dealer's gallery, the bubbles in a row under the seats")
    X.show(3, H.en["holdem.say.loose.beat.4"], "Crying")
    X.show(0, H.en["host.holdem.hello.1"], "Happy")
    H.drawIn(W, 164, 210, 30)
    local kbTall = H.garbageOf(60, function() H.drawIn(W, 164, 210, 1) end)
    T.check(max(kbOne, kbWide, kbTall) < 0.3, ("a line showing at a seat and the dealer's: the draw's garbage %.2f (one panel), %.2f (wide), %.2f (tall) KB a frame")
      :format(kbOne, kbWide, kbTall))
    W.close()
    Hd.leave(s)
  end
  end

  -- every size drawn through a hand played by itself; the garbage of each phase
  H.chips(20000)
  local function watch(w, h, label)
    W, sub = H.open("holdem")
    st = sub.state
    local kbTables = H.garbageOf(60, function() H.drawIn(W, w, h, 1) end)
    H.drawIn(W, w, h, 60)
    kbTables = H.garbageOf(60, function() H.drawIn(W, w, h, 1) end)
    W.tap(ARG.TABLE + 1)
    S = Hd.state()
    H.drawIn(W, w, h, 60)
    local kbIdle = H.garbageOf(60, function() H.drawIn(W, w, h, 1) end)
    -- (hands played by the computer in the player's seat too, hurried to a step every fourth frame -- nine
    -- times the table's pace: the opponents' thinking, the cards, the bets and the sweep are all in these
    -- frames. A step every frame would mostly measure the texts of amounts never shown before, a new one each
    -- frame. The next hand is dealt at once -- the wait after a hand skipped --, so the shared banner's
    -- count-up, a new number's text each frame, isn't in it either)
    Hd._test.auto = "steady"
    local frame = 0
    local function play()
      frame = frame + 1
      if not S.on then
        st.overT = nil
        if S.busted then W.tap(ARG.REBUY) else W.tap(ARG.DEAL) end
      elseif frame % 4 == 0 then
        -- (the player's seat: the window waits for a button; the model plays it when stepped)
        if st.mine then st.nextAt = H.now() else W.tap(ARG.HURRY) end
      end
      H.drawIn(W, w, h, 1)
    end
    for _ = 1, 1200 do play() end
    -- (a sound nearly every frame here: the engine's own call to play one makes garbage headless, so it's stood in for)
    local se0 = H.env.se
    H.env.se = function() end
    -- (up to six readings, done at the first quiet one: with the JIT off these frames read the same as an idle
    -- table's, 0.07; under it the 32-bit LuaJIT the tests run on keeps trying traces through the kit's draws as
    -- new cards and bubbles come up -- "register coalescing too complex" --, each try a little garbage)
    local hand0 = S.hand
    local kbPlay = math.huge
    for _ = 1, 6 do
      kbPlay = min(kbPlay, H.garbageOf(240, play))
      if kbPlay < 0.15 then break end
    end
    H.env.se = se0
    T.check(S.hand - hand0 >= 10, label .. ": (hands went by while measuring: " .. (S.hand - hand0) .. ")")
    Hd._test.auto = nil
    -- (the player's turn, held)
    for _ = 1, 4000 do
      if not S.on then W.tap(S.busted and ARG.REBUY or ARG.DEAL) end
      if st.mine then break end
      W.tap(ARG.HURRY)
      H.drawIn(W, w, h, 1)
    end
    T.check(st.mine, label .. ": (the player's turn)")
    H.drawIn(W, w, h, 60)
    local kbTurn = H.garbageOf(60, function() H.drawIn(W, w, h, 1) end)
    -- (a showdown won: the banner and the coins)
    W.tap(ARG.FOLD)
    for _ = 1, 400 do
      if not S.on then break end
      W.tap(ARG.HURRY)
      H.drawIn(W, w, h, 1)
    end
    H.drawIn(W, w, h, 80)
    stacks(500, 500, 500, 500)
    S.button = 4
    Hd._test.rig({ [1] = { c(A, HE), c(A, DI) }, [2] = { c(KING, HE), c(KING, DI) }, board = { c(2, CL), c(7, SP), c(9, HE), c(JACK, DI), c(3, CL) } })
    script({ [4] = { { "fold" } }, [2] = { { "call" } }, [3] = { { "fold" } } })
    W.tap(ARG.DEAL)
    for _ = 1, 300 do
      if st.mine then break end
      H.drawIn(W, w, h, 1)
    end
    W.tap(ARG.PRESET + 4)
    W.tap(ARG.RAISE)
    for _ = 1, 600 do
      if not S.on then break end
      H.drawIn(W, w, h, 1)
    end
    T.check(S.winner == 1 and S.showdown, label .. ": (a showdown won)")
    local kbShow = H.garbageOf(100, function() H.drawIn(W, w, h, 1) end)
    local kbOver = H.garbageOf(60, function() H.drawIn(W, w, h, 1) end)
    Hd._test.brain = nil
    W.tap(ARG.LEAVE)
    H.drawIn(W, w, h, 30)
    local kbCash = H.garbageOf(60, function() H.drawIn(W, w, h, 1) end)
    local worst = max(kbTables, kbIdle, kbPlay, kbTurn, kbShow, kbOver, kbCash)
    tell(("%s garbage KB/frame: tables %.2f, seated %.2f, hands played %.2f, turn %.2f, showdown %.2f, after %.2f, cashed %.2f"):format(label, kbTables, kbIdle, kbPlay, kbTurn, kbShow, kbOver, kbCash))
    T.check(worst < 0.3, ("%s: the draw's garbage: tables %.2f, seated %.2f, hands played %.2f, the player's turn %.2f, the showdown %.2f, after it %.2f, cashed out %.2f KB a frame")
      :format(label, kbTables, kbIdle, kbPlay, kbTurn, kbShow, kbOver, kbCash))
    W.close()
  end
  watch(254, 116, "wide")
  watch(109, 124, "upright")
  watch(198, 94, "4:3")
  watch(158, 196, "tall")

  -- sounds, words
  local missing, named = H.sounds("holdem")
  T.check(#missing == 0 and named >= 10, "every sound it plays is queued as it opens (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
  missing, named = H.words({ "src/apps/casino_holdem.lua", "src/casino/holdem.lua" }, { "holdem", "hint", "reason" })
  T.check(#missing == 0 and named >= 70, "its words are in English (" .. named .. " named; missing: " .. table.concat(missing, ", ") .. ")")
  if kept() then Hd.leave(s) end
  T.eq(s.money, cash0, "the whole table played: the player's Pokédollars never touched")
  s.money = 50000
  H.chips(5000)
  if unpatch then unpatch() end
end
