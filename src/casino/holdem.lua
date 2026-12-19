-- Texas Hold'em, the Casino's poker table (Cs.holdem): no-limit, four seats -- the player (seat 1) and three
-- computer opponents (2 left, 3 across, 4 right; play goes 1 -> 2 -> 3 -> 4). Every amount is R-Chips (Cs.money:
-- never the player's Pokédollars). The player buys in from the chips held and plays from that stack; the stack
-- is kept in the save while seated (Cs.data().holdem = { table, stack, bought, pot }), written every time the
-- player's chips move, so it rewinds with the save and a game saved at the table finds its chips again (`pot`:
-- what the player has in a hand still on; a save written mid-hand and loaded has no hand to finish, so the table
-- set from it gives those back -- the hand void). Leaving pays the stack back in chips and counts the sitting
-- once (Cs.record("holdem", bought, cashed out)).
--
-- A hand: the button moves on one seat, the small and big blind are posted, two cards each, a betting round
-- from the seat after the big blind, then the flop, the turn and the river, each with a round from the seat
-- after the button, and the showdown. A raise is at least the last bet or raise; an all-in for less is
-- allowed and doesn't reopen the betting for those who acted since the last full raise (short all-ins add up:
-- a full raise's worth between them does). A bet nobody could call goes back. Side pots when players are
-- all-in for different amounts; best five of seven; ties split (the odd chips one each from the first winner
-- left of the button). A hand everyone else folds is won without showing. The rake: 5% of a pot that saw a
-- flop, in the table's small chips (a fifth of the small blind, one R-Chip at least: never half a chip), three big
-- blinds at most. Every amount is a whole number of chips at every table: the opponents' bets are rounded to small
-- blinds, the player's to a chip, a split's odd chips handed out one each.
--
-- The opponents never read anyone's cards: before the flop they judge their own two (Chen's count: high
-- cards, pairs, suited, connected) with their seat and the price; after it they deal the unseen cards out a
-- few dozen times against random hands for whoever is still in (their equity) and weigh it against the pot's
-- odds. Each has a style (STYLES) on top: how many hands, how often a bet, how often a bluff, how much a bet
-- is believed. A broke one makes way for a new one; so does one past five buy-ins. They are the Midnight
-- Masquerade's guests: fourteen Pokémon (PEOPLE: a name, a style, the species -- its sprite and portraits are the
-- window's, src/pmd_data.lua "g<dex>"), each with the style that suits it.
--
--   Hd = holdem(Cs, deps)
--   Hd.TABLES { { sb, bb, buy } x4 } in R-Chips (1 / 2 for 100, 5 / 10 for 500, 25 / 50 for 2,500, 100 / 200 for
--       10,000: ₽10 / ₽20 .. ₽1,000 / ₽2,000 at Cs.RATE) ; Hd.STYLES ; Hd.PEOPLE { { name key, style, dex } ... }
--   Hd.seated() -> { table, stack, bought } (the save's) | nil
--   Hd.sit(s, i) -> true | false, "money" (not enough R-Chips) | "seated" | "table"   (the buy-in taken)
--   Hd.rebuy(s) -> true | false, "money" | "stack" | "hand" | "seat"   (another buy-in, busted, between hands)
--   Hd.leave(s) -> cashed out, tickets, bought | nil   (in R-Chips; a hand on is settled first, as Hd.settle)
--   Hd.deal() -> true | false, "seat" | "hand" | "busted"   a new hand: blinds posted, cards dealt
--   Hd.act(kind, amount) -> true | false, reason   the player's: "fold" | "check" | "call" | "raise" (amount:
--       the bet it makes this round in all -- "raise to") | "allin"
--   Hd.step() -> event | nil   one thing at a time, for the window's timer: an opponent's action, the next
--       street, the showdown. The event (one table, reused): kind "act" (seat, action, amount) | "street"
--       (street "flop" | "turn" | "river", from / to: the board cards dealt) | "showdown" | "win" (the rest
--       folded) | "turn" (the player's: nothing done)
--   Hd.state() -> S (one table, reused; read only; kept up to date by deal / act / step too):
--       seated, on, phase ("idle" | "preflop" | "flop" | "turn" | "river" | "over"), hand (its number), table, sb, bb,
--       buy, button, sbSeat, bbSeat, turn (a seat | nil), board { 5 }, nBoard, bet (the round's), pot (all
--       the chips in the middle, this round's bets too), nPots / pots { } (what's swept in: the main pot, then
--       side pots; after the hand: what each pot paid), rake,
--       toCall, canCheck, canRaise, minRaise, maxRaise (the player's, as "raise to"), busted, showdown (cards
--       were shown), winner (a seat), net / won (the player's for the hand that ended), back / backSeat (an
--       uncalled bet returned),
--       seats[i] = { name (a words key), style, kind (the style's id), person (its row in Hd.PEOPLE; 0 the
--           player), dex (the guest's species), stack, bet, total, folded, allin, c1, c2 (0 until they may be
--           seen: the player's own, the others' at a showdown), shown, last ("sb" "bb" "fold" "check" "call"
--           "bet" "raise" "allin" | nil), lastAmt, won, cat (the hand's category at a showdown), best { 5 cards },
--           fresh (the hand number it sat down at), aggr (it bet or raised after the flop this hand: with
--           nothing but a high card at the showdown, a bluff shown -- for the window's talk, nothing else) }
--   Hd.evaluate(cards, n) -> score, category   5 to 7 cards; a higher score is a better hand; 1 high card,
--       2 pair, 3 two pair, 4 three of a kind, 5 straight, 6 flush, 7 full house, 8 four of a kind, 9 straight
--       flush, 10 royal flush. No garbage.
--   Hd.best(cards, n, out) -> score, category   out[1..5]: the five cards that make it
--   Hd.settle(s)   the window closing: a hand on is folded if the player still has a say in it (all-in already, or
--       an all-in called with nobody left to bet against: nothing to dodge, it's played out and a win kept) and
--       finished among the others, the stack stays in
--       the save -- still seated, the next visit carries on or cashes out; no chips left: the sitting ends
--       (counted)
--   Hd.audit() -> brought, taken, raked   the table's chips since it was set: what was bought in, what left
--       with those who went, the rake (stacks + pots + taken + raked = brought)
--   Hd._test   seams: rig({ [seat] = { c1, c2 }, board = { .. } }) the next deal's cards ; brain (function(seat)
--       -> kind, amount: the opponents', nil: their own) ; auto (a style: seat 1 played by the computer) ;
--       decide(seat, style) -> kind, amount ; chen(c1, c2) ; equity(seat, k, deals)

local floor, max, min = math.floor, math.max, math.min

-- The whole model runs interpreted. A hand's flow and the opponents' choices branch every way there is, and the
-- JIT kept recording traces through them that it couldn't finish (on 32-bit x86: "register coalescing too
-- complex", hundreds of tries a hand), each try a little garbage in the frame that stepped the game. Interpreted
-- it makes none, and is fast enough by far: 5,000 hands of four players in about a second.
do
  local jitlib = rawget(_G, "jit")
  if type(jitlib) == "table" and type(jitlib.off) == "function" then jitlib.off(true, true) end
end

-- (R-Chips: ₽10 each. The smallest table is ₽10 / ₽20 where it was ₽5 / ₽10 -- half a chip can't be bet --, its
-- buy-in still worth ₽1,000; the others the same in Pokédollars as before)
local TABLES = {
  { sb = 1, bb = 2, buy = 100 }, { sb = 5, bb = 10, buy = 500 }, { sb = 25, bb = 50, buy = 2500 }, { sb = 100, bb = 200, buy = 10000 },
}
local SEATS = 4
local RAKE, RAKE_CAP = 0.05, 3    -- of a pot that saw a flop; big blinds at most
local CASH_AT = 5                 -- an opponent past this many buy-ins cashes out
local DEALS = 40                  -- how many times an opponent deals the rest out to weigh a hand
local B1, B2, B3, B4, B5 = 15, 225, 3375, 50625, 759375

-- the opponents' styles. Before the flop, by Chen's count: `open` to come in, `raise` to raise first, `call`
-- to call a raise, `again` to raise one, `shove` to put most of a stack in. After it: `value` how good (as
-- against one hand) to bet, `bets` how often then, `bluff` how often with nothing, `respect` how much a bet
-- takes off its own chances, `margin` how much over the pot's odds a call wants
local STYLES = {
  tight = { key = "holdem.style.tight", open = 7, raise = 7.5, call = 8.5, again = 12, shove = 12.5,
            value = 0.64, bets = 0.85, bluff = 0.07, respect = 0.15, margin = 1.08 },
  loose = { key = "holdem.style.loose", open = 4, raise = 11, call = 6, again = 15, shove = 12,
            value = 0.7, bets = 0.55, bluff = 0.02, respect = 0.09, margin = 0.92 },
  wild = { key = "holdem.style.wild", open = 4, raise = 5, call = 6, again = 9.5, shove = 9.5,
           value = 0.56, bets = 0.9, bluff = 0.3, respect = 0.07, margin = 0.94 },
  steady = { key = "holdem.style.steady", open = 6, raise = 8.5, call = 7.5, again = 12, shove = 12,
             value = 0.66, bets = 0.7, bluff = 0.1, respect = 0.11, margin = 1 },
}
-- who may sit down, the Masquerade's guests: a name (a words key), a style and the species (wild Zoroark, Liepard,
-- Krookodile, Sableye; tight Alakazam, Lucario, Empoleon; loose Spinda, Snorlax, Psyduck, Wobbuffet; steady
-- Slowking, Kangaskhan, Absol). The rows' styles are where they always were: only the faces changed
local PEOPLE = {
  { "holdem.guest.1", "wild", 571 }, { "holdem.guest.2", "tight", 65 }, { "holdem.guest.3", "tight", 448 },
  { "holdem.guest.4", "wild", 510 }, { "holdem.guest.5", "loose", 327 }, { "holdem.guest.6", "loose", 143 },
  { "holdem.guest.7", "steady", 199 }, { "holdem.guest.8", "wild", 553 }, { "holdem.guest.9", "steady", 115 },
  { "holdem.guest.10", "loose", 54 }, { "holdem.guest.11", "tight", 395 }, { "holdem.guest.12", "wild", 302 },
  { "holdem.guest.13", "loose", 202 }, { "holdem.guest.14", "steady", 359 },
}
local STREET = { [0] = "preflop", [3] = "flop", [4] = "turn", [5] = "river" }
-- Chen's count: a card's points by its rank, what the gap between two takes off (tables: a chain of and / or
-- here is more than the 32-bit JIT compiles, and it tried again every hand)
local CHEN_HIGH = { [2] = 1, [3] = 1.5, [4] = 2, [5] = 2.5, [6] = 3, [7] = 3.5, [8] = 4, [9] = 4.5, [10] = 5, [11] = 6, [12] = 7,
                    [13] = 8, [14] = 10 }
local CHEN_GAP = { [0] = 0, 1, 2, 4, 5, 5, 5, 5, 5, 5, 5, 5, 5 }

return function(Cs, deps)
  local Hd = { TABLES = TABLES, STYLES = STYLES, PEOPLE = PEOPLE }
  local test = {}
  Hd._test = test

  -- ------- the hand's worth

  local cnt, fr, sc = {}, {}, { 0, 0, 0, 0 }
  for r = 1, 14 do cnt[r], fr[r] = 0, false end
  local function evaluate(cards, n)
    for r = 2, 14 do cnt[r] = 0 end
    sc[1], sc[2], sc[3], sc[4] = 0, 0, 0, 0
    for i = 1, n do
      local c = cards[i] - 1
      local r, s = c % 13 + 2, floor(c / 13) + 1
      cnt[r] = cnt[r] + 1
      sc[s] = sc[s] + 1
    end
    -- a flush (five of a suit: at most one suit in seven cards), and a straight inside it
    local fs = (sc[1] >= 5 and 1) or (sc[2] >= 5 and 2) or (sc[3] >= 5 and 3) or (sc[4] >= 5 and 4) or 0
    if fs > 0 then
      for r = 1, 14 do fr[r] = false end
      for i = 1, n do
        local c = cards[i] - 1
        if floor(c / 13) + 1 == fs then fr[c % 13 + 2] = true end
      end
      fr[1] = fr[14]
      local run = 0
      for r = 14, 1, -1 do
        if fr[r] then
          run = run + 1
          if run == 5 then return 9 * B5 + (r + 4) * B4, (r + 4 == 14) and 10 or 9 end
        else
          run = 0
        end
      end
    end
    -- four, three, two of a kind: the highest of each
    local quad, t1, t2, p1, p2 = 0, 0, 0, 0, 0
    for r = 14, 2, -1 do
      local k = cnt[r]
      if k == 4 then
        if quad == 0 then quad = r end
      elseif k == 3 then
        if t1 == 0 then t1 = r elseif t2 == 0 then t2 = r end
      elseif k == 2 then
        if p1 == 0 then p1 = r elseif p2 == 0 then p2 = r end
      end
    end
    if quad > 0 then
      for r = 14, 2, -1 do
        if r ~= quad and cnt[r] > 0 then return 8 * B5 + quad * B4 + r * B3, 8 end
      end
      return 8 * B5 + quad * B4, 8
    end
    if t1 > 0 and (t2 > 0 or p1 > 0) then return 7 * B5 + t1 * B4 + max(t2, p1) * B3, 7 end
    if fs > 0 then
      local score, left, mul = 6 * B5, 5, B4
      for r = 14, 2, -1 do
        if fr[r] then
          score, left, mul = score + r * mul, left - 1, mul / 15
          if left == 0 then break end
        end
      end
      return score, 6
    end
    local run = 0
    for r = 14, 1, -1 do
      if cnt[r == 1 and 14 or r] > 0 then
        run = run + 1
        if run == 5 then return 5 * B5 + (r + 4) * B4, 5 end
      else
        run = 0
      end
    end
    if t1 > 0 then
      local score, left, mul = 4 * B5 + t1 * B4, 2, B3
      for r = 14, 2, -1 do
        if r ~= t1 and cnt[r] > 0 then
          score, left, mul = score + r * mul, left - 1, mul / 15
          if left == 0 then break end
        end
      end
      return score, 4
    end
    if p2 > 0 then
      for r = 14, 2, -1 do
        if r ~= p1 and r ~= p2 and cnt[r] > 0 then return 3 * B5 + p1 * B4 + p2 * B3 + r * B2, 3 end
      end
      return 3 * B5 + p1 * B4 + p2 * B3, 3
    end
    if p1 > 0 then
      local score, left, mul = 2 * B5 + p1 * B4, 3, B3
      for r = 14, 2, -1 do
        if r ~= p1 and cnt[r] > 0 then
          score, left, mul = score + r * mul, left - 1, mul / 15
          if left == 0 then break end
        end
      end
      return score, 2
    end
    local score, left, mul = B5, 5, B4
    for r = 14, 2, -1 do
      if cnt[r] > 0 then
        score, left, mul = score + r * mul, left - 1, mul / 15
        if left == 0 then break end
      end
    end
    return score, 1
  end
  Hd.evaluate = evaluate

  -- the five cards that make it: every five of the n tried
  local five = { 0, 0, 0, 0, 0 }
  function Hd.best(cards, n, out)
    local top, cat = -1, 0
    if n <= 5 then
      for i = 1, 5 do out[i] = cards[i] or 0 end
      return evaluate(cards, n)
    end
    for a = 1, n - 4 do
      for b = a + 1, n - 3 do
        for c = b + 1, n - 2 do
          for d = c + 1, n - 1 do
            for e = d + 1, n do
              five[1], five[2], five[3], five[4], five[5] = cards[a], cards[b], cards[c], cards[d], cards[e]
              local score, k = evaluate(five, 5)
              if score > top then
                top, cat = score, k
                out[1], out[2], out[3], out[4], out[5] = five[1], five[2], five[3], five[4], five[5]
              end
            end
          end
        end
      end
    end
    return top, cat
  end

  -- ------- the table

  local seats = {}
  for i = 1, SEATS do
    seats[i] = { seat = i, name = nil, style = nil, kind = nil, person = 0, dex = 0, aggr = false, stack = 0, bet = 0, total = 0, start = 0,
                 folded = false, allin = false, inHand = false, acted = false, saw = 0, c1 = 0, c2 = 0, shown = false,
                 last = nil, lastAmt = 0, won = 0, cat = 0, score = 0, best = { 0, 0, 0, 0, 0 }, fresh = 0 }
  end
  local hole = { 0, 0, 0, 0, 0, 0, 0, 0 }   -- every seat's two cards (the state shows them only when they may be seen)
  local deck, deckAt = {}, 0
  local S = {
    seats = seats, on = false, phase = "idle", hand = 0, table = 0, sb = 0, bb = 0, buy = 0, button = 1, sbSeat = 0,
    bbSeat = 0, turn = nil, board = { 0, 0, 0, 0, 0 }, nBoard = 0, bet = 0, lastRaise = 0, raises = 0, pot = 0, nPots = 0,
    pots = { 0, 0, 0, 0 }, rake = 0, sawFlop = false, toCall = 0, canCheck = false, canRaise = false, minRaise = 0,
    maxRaise = 0, busted = false, showdown = false, winner = 0, net = 0, won = 0, back = 0, backSeat = 0,
  }
  local potElig = {}
  local mem = { seated = false, table = 0 }
  local audit = { brought = 0, taken = 0, raked = 0 }
  local ev = { kind = nil, seat = 0, action = nil, amount = 0, street = nil, from = 0, to = 0 }
  local rig

  -- (the save's stack; and while a hand is on, what the player has put in it (`pot`): a game saved mid-hand
  -- and loaded finds no hand there, and setup gives those chips back -- the hand void, not lost)
  local function inPot()
    local me = seats[1]
    return S.on and me.inHand and not me.folded and me.total or 0
  end
  local function keepStack()
    local d = Cs.data().holdem
    if type(d) == "table" then
      d.stack = seats[1].stack
      local n = inPot()
      d.pot = n > 0 and n or nil
      Cs.keep()
    end
  end

  local function seated(i)
    for k = 2, SEATS do if seats[k].person == i then return true end end
    return false
  end
  -- someone new in seat i (of `style` when asked, anyone not at the table otherwise), a buy-in in front of them
  local function newcomer(i, style)
    local pick
    for _ = 1, 60 do
      local k = Cs.rng(#PEOPLE)
      if not seated(k) and (not style or PEOPLE[k][2] == style) then
        pick = k
        break
      end
    end
    if not pick then
      for k = 1, #PEOPLE do
        if not seated(k) and (not style or PEOPLE[k][2] == style) then
          pick = k
          break
        end
      end
    end
    pick = pick or i
    local p = seats[i]
    p.person, p.name, p.kind, p.style = pick, PEOPLE[pick][1], PEOPLE[pick][2], STYLES[PEOPLE[pick][2]].key
    p.dex, p.aggr = PEOPLE[pick][3], false
    p.stack, p.fresh = S.buy, S.hand + 1
    p.bet, p.total, p.folded, p.allin, p.inHand, p.last, p.won, p.cat, p.shown, p.c1, p.c2 = 0, 0, false, false, false, nil, 0, 0, false, 0, 0
    audit.brought = audit.brought + S.buy
  end

  local function clearHand()
    S.on, S.phase, S.turn, S.nBoard, S.bet, S.pot, S.nPots, S.rake = false, "idle", nil, 0, 0, 0, 0, 0
    S.showdown, S.winner, S.net, S.won, S.back, S.backSeat, S.busted = false, 0, 0, 0, 0, 0, false
    for i = 1, SEATS do
      local p = seats[i]
      p.bet, p.total, p.folded, p.allin, p.inHand, p.last, p.won, p.cat, p.c1, p.c2 = 0, 0, false, false, false, nil, 0, 0, 0, 0
      p.shown, p.aggr = false, false
    end
  end
  -- a table set: the player's stack as kept, three opponents (a careful one, a caller, a wild one)
  local function setup(d)
    local t = TABLES[d.table]
    -- (a hand the save was written in the middle of: what the player had put in comes back)
    local void = tonumber(d.pot) or 0
    if void > 0 then d.stack = d.stack + floor(void) end
    if d.pot ~= nil then
      d.pot = nil
      Cs.keep()
    end
    S.table, S.sb, S.bb, S.buy, S.hand = d.table, t.sb, t.bb, t.buy, 0
    clearHand()
    audit.brought, audit.taken, audit.raked = d.stack, 0, 0
    local me = seats[1]
    me.person, me.name, me.kind, me.style, me.stack, me.fresh, me.dex = 0, "holdem.you", nil, nil, d.stack, 0, 0
    for i = 2, SEATS do seats[i].person = 0 end
    local order = Cs.rng(3)
    newcomer(2 + order % 3, Cs.rng(2) == 1 and "tight" or "steady")
    newcomer(2 + (order + 1) % 3, "loose")
    newcomer(2 + (order + 2) % 3, "wild")
    for i = 2, SEATS do seats[i].fresh = 0 end
    S.button = Cs.rng(SEATS)
    S.busted = me.stack <= 0
    mem.seated, mem.table = true, d.table
  end
  -- the save's seat against the one in memory: a new visit, or a save loaded under us, sets the table again
  local function sync()
    local d = Cs.data().holdem
    -- (a seat kept before the smallest table came first, 2026-12-10: its table one along. `v` 2 marks the new order;
    -- Cs.data() already moved an older seat's stack to R-Chips, its table number untouched)
    if type(d) == "table" and d.v ~= 2 and type(d.table) == "number" then d.table, d.v = d.table + 1, 2 end
    if type(d) ~= "table" or not TABLES[d.table] or type(d.stack) ~= "number" then
      if mem.seated then
        mem.seated = false
        clearHand()
      end
      return nil
    end
    if not mem.seated or mem.table ~= d.table or seats[1].stack ~= d.stack or inPot() ~= (tonumber(d.pot) or 0) then setup(d) end
    return d
  end
  function Hd.seated() return sync() end
  function Hd.audit() return audit.brought, audit.taken, audit.raked end

  function Hd.sit(s, i)
    if sync() then return false, "seated" end
    local t = TABLES[i]
    if not t then return false, "table" end
    if not Cs.take(s, t.buy) then return false, "money" end
    Cs.data().holdem = { table = i, stack = t.buy, bought = t.buy, v = 2 }
    Cs.keep()
    sync()
    return true
  end
  function Hd.rebuy(s)
    local d = sync()
    if not d then return false, "seat" end
    if S.on then return false, "hand" end
    if seats[1].stack > 0 then return false, "stack" end
    if not Cs.take(s, S.buy) then return false, "money" end
    seats[1].stack = S.buy
    d.bought = (tonumber(d.bought) or 0) + S.buy
    audit.brought = audit.brought + S.buy
    S.busted = false
    keepStack()
    return true
  end

  -- ------- a hand's rules

  local function live()
    local n = 0
    for i = 1, SEATS do if seats[i].inHand and not seats[i].folded then n = n + 1 end end
    return n
  end
  local function able()
    local n = 0
    for i = 1, SEATS do
      local p = seats[i]
      if p.inHand and not p.folded and not p.allin then n = n + 1 end
    end
    return n
  end
  -- has this seat something to do: a bet to answer, or its say while there's someone to bet against
  local function needs(i)
    local p = seats[i]
    if not p.inHand or p.folded or p.allin then return false end
    if p.bet < S.bet then return true end
    if p.acted then return false end
    return able() > 1
  end
  local function nextTurn(from)
    for k = 1, SEATS do
      local i = (from + k - 1) % SEATS + 1
      if needs(i) then return i end
    end
    return nil
  end
  -- may it raise: chips past the call, and the betting open to it (it hasn't acted, or a full raise's worth
  -- has come since it did)
  local function canRaise(i)
    local p = seats[i]
    if p.stack <= S.bet - p.bet then return false end
    return not p.acted or S.bet - p.saw >= S.lastRaise
  end
  local function put(p, n)
    n = min(n, p.stack)
    p.stack, p.bet, p.total = p.stack - n, p.bet + n, p.total + n
    if p.stack == 0 then p.allin = true end
    S.pot = S.pot + n
  end
  local function apply(i, kind, to)
    local p = seats[i]
    if kind == "fold" then
      p.folded, p.last, p.lastAmt = true, "fold", 0
    elseif kind == "check" then
      p.last, p.lastAmt = "check", 0
    elseif kind == "call" then
      put(p, S.bet - p.bet)
      p.last, p.lastAmt = p.allin and "allin" or "call", p.bet
    else
      local by, opening = to - S.bet, S.bet == 0
      put(p, to - p.bet)
      if by >= S.lastRaise then S.lastRaise = by end
      S.bet, S.raises = to, S.raises + 1
      p.last, p.lastAmt = p.allin and "allin" or (opening and "bet" or "raise"), to
      if S.nBoard >= 3 then p.aggr = true end
    end
    p.acted, p.saw = true, S.bet
    if i == 1 then keepStack() end
    if live() <= 1 then S.turn = nil else S.turn = nextTurn(i) end
  end

  -- the pots from what each seat has put in (swept: without this round's bets, as the table shows them):
  -- one for each level a seat still in stopped at, those who reached it in for it
  local function buildPots(swept)
    local n, prev = 0, 0
    while n < SEATS do
      local level
      for i = 1, SEATS do
        local p = seats[i]
        if p.inHand and not p.folded then
          local c = p.total - (swept and p.bet or 0)
          if c > prev and (not level or c < level) then level = c end
        end
      end
      if not level then break end
      local amount = 0
      n = n + 1
      for i = 1, SEATS do
        local p = seats[i]
        local c = p.inHand and (p.total - (swept and p.bet or 0)) or 0
        amount = amount + min(c, level) - min(c, prev)
        potElig[(n - 1) * SEATS + i] = p.inHand and not p.folded and c >= level
      end
      S.pots[n] = amount
      prev = level
    end
    local rest = 0
    for i = 1, SEATS do
      local p = seats[i]
      local c = p.inHand and (p.total - (swept and p.bet or 0)) or 0
      if c > prev then rest = rest + c - prev end
    end
    if rest > 0 then
      if n == 0 then
        n = 1
        S.pots[1] = 0
        for i = 1, SEATS do potElig[i] = seats[i].inHand and not seats[i].folded end
      end
      S.pots[n] = S.pots[n] + rest
    end
    S.nPots = n
    return n
  end

  -- a round's end: a bet nobody could call goes back, the bets are swept in
  local function endRound()
    local top, who, second = 0, 0, 0
    for i = 1, SEATS do
      local b = seats[i].inHand and seats[i].bet or 0
      if b > top then
        second, top, who = top, b, i
      elseif b > second then
        second = b
      end
    end
    S.back, S.backSeat = 0, 0
    if who > 0 and top > second then
      local p, back = seats[who], top - second
      p.stack, p.bet, p.total = p.stack + back, second, p.total - back
      p.allin = false
      S.pot = S.pot - back
      S.back, S.backSeat = back, who
      if who == 1 then keepStack() end
    end
    for i = 1, SEATS do
      local p = seats[i]
      p.bet, p.acted, p.saw = 0, false, 0
    end
    S.bet, S.lastRaise, S.raises = 0, S.bb, 0
  end

  local seven = { 0, 0, 0, 0, 0, 0, 0 }
  -- the hand's end: the rake, each pot to the best hand in for it (score: 1 for the last one standing)
  local function finish(show)
    local n = buildPots(false)
    local total = 0
    for k = 1, n do total = total + S.pots[k] end
    local rake = 0
    if S.sawFlop then
      local unit = max(1, floor(S.sb / 5))   -- (a whole chip at least: a fifth of the 1 / 2 table's blind is none)
      rake = min(floor(total * RAKE / unit) * unit, RAKE_CAP * S.bb)
    end
    S.rake = rake
    audit.raked = audit.raked + rake
    for k = 1, n do
      local t = min(rake, S.pots[k])
      S.pots[k], rake = S.pots[k] - t, rake - t
    end
    for i = 1, SEATS do
      local p = seats[i]
      p.won, p.cat, p.score = 0, 0, 0
      if p.inHand and not p.folded then
        if show then
          seven[1], seven[2] = hole[i * 2 - 1], hole[i * 2]
          for b = 1, 5 do seven[2 + b] = S.board[b] end
          p.score, p.cat = Hd.best(seven, 7, p.best)
          p.c1, p.c2, p.shown = seven[1], seven[2], true
        else
          p.score = 1
        end
      end
    end
    for k = 1, n do
      local top, count = -1, 0
      for i = 1, SEATS do
        if potElig[(k - 1) * SEATS + i] then
          local score = seats[i].score
          if score > top then top, count = score, 1 elseif score == top then count = count + 1 end
        end
      end
      if count > 0 then
        local share = floor(S.pots[k] / count)
        local odd = S.pots[k] - share * count
        for j = 1, SEATS do
          local i = (S.button + j - 1) % SEATS + 1
          local p = seats[i]
          if potElig[(k - 1) * SEATS + i] and p.score == top then
            local get = share
            if odd > 0 then get, odd = get + 1, odd - 1 end
            p.won, p.stack = p.won + get, p.stack + get
          end
        end
      end
    end
    local winner, most = 0, 0
    for j = 1, SEATS do
      local i = (S.button + j - 1) % SEATS + 1
      if seats[i].won > most then winner, most = i, seats[i].won end
    end
    S.pot = 0
    S.on, S.phase, S.turn, S.showdown, S.winner = false, "over", nil, show, winner
    S.net, S.won = seats[1].stack - seats[1].start, seats[1].won
    S.busted = seats[1].stack <= 0
    keepStack()
  end

  -- what the state tells of the player's choices and the pots (after anything changed)
  local function derive()
    local p = seats[1]
    local mine = S.on and S.turn == 1
    S.seated = mem.seated
    S.toCall = mine and min(p.stack, max(0, S.bet - p.bet)) or 0
    S.canCheck = mine and S.bet <= p.bet
    S.canRaise = mine and canRaise(1)
    S.maxRaise = p.bet + p.stack
    S.minRaise = min(S.maxRaise, S.bet + S.lastRaise)
    if S.on then buildPots(true) end
  end

  local function draw()
    deckAt = deckAt + 1
    return deck[deckAt]
  end
  local function post(i, n, what)
    local p = seats[i]
    put(p, n)
    p.last, p.lastAmt = what, p.bet
  end
  -- (a test's cards: the seats' and the board's named, the rest of the pack behind them in its shuffled order)
  local function rigged()
    local want, n, used = {}, 0, {}
    local function take(c)
      n = n + 1
      want[n], used[c] = c, true
    end
    local spare = {}
    for i = 1, 52 do
      local c = deck[i]
      local named = false
      for seat = 1, SEATS do
        if rig[seat] and (rig[seat][1] == c or rig[seat][2] == c) then named = true end
      end
      for b = 1, 5 do if rig.board and rig.board[b] == c then named = true end end
      if not named then spare[#spare + 1] = c end
    end
    local at = 0
    local function any()
      at = at + 1
      return spare[at]
    end
    for round = 1, 2 do
      for k = 1, SEATS do
        local seat = (S.sbSeat + k - 2) % SEATS + 1
        take(rig[seat] and rig[seat][round] or any())
      end
    end
    for b = 1, 5 do take(rig.board and rig.board[b] or any()) end
    for i = at + 1, #spare do take(spare[i]) end
    for i = 1, 52 do deck[i] = want[i] end
    rig = nil
  end

  function Hd.deal()
    if not sync() then return false, "seat" end
    if S.on then return false, "hand" end
    local me = seats[1]
    if me.stack <= 0 then return false, "busted" end
    for i = 2, SEATS do
      local p = seats[i]
      if p.stack <= 0 or p.stack > CASH_AT * S.buy then
        audit.taken = audit.taken + p.stack
        p.person = 0
        newcomer(i)
      end
    end
    S.hand = S.hand + 1
    S.button = S.button % SEATS + 1
    S.sbSeat = S.button % SEATS + 1
    S.bbSeat = S.sbSeat % SEATS + 1
    for i = 1, SEATS do
      local p = seats[i]
      p.bet, p.total, p.folded, p.allin, p.inHand, p.acted, p.saw = 0, 0, false, false, true, false, 0
      p.last, p.lastAmt, p.won, p.cat, p.score, p.shown, p.c1, p.c2, p.start = nil, 0, 0, 0, 0, false, 0, 0, p.stack
      p.aggr = false
    end
    S.nBoard, S.pot, S.nPots, S.rake, S.sawFlop, S.showdown, S.winner = 0, 0, 0, 0, false, false, 0
    S.net, S.won, S.back, S.backSeat, S.busted = 0, 0, 0, 0, false
    for b = 1, 5 do S.board[b] = 0 end
    Cs.shuffle(deck)
    deckAt = 0
    if rig then rigged() end
    post(S.sbSeat, S.sb, "sb")
    post(S.bbSeat, S.bb, "bb")
    S.bet, S.lastRaise, S.raises = S.bb, S.bb, 0
    for round = 1, 2 do
      for k = 1, SEATS do
        local seat = (S.sbSeat + k - 2) % SEATS + 1
        hole[(seat - 1) * 2 + round] = draw()
      end
    end
    me.c1, me.c2, me.shown = hole[1], hole[2], true
    S.on, S.phase = true, "preflop"
    S.turn = nextTurn(S.bbSeat)
    keepStack()
    derive()
    return true
  end

  local function act(kind, amount)
    if not sync() or not S.on or S.turn ~= 1 then return false, "turn" end
    local p = seats[1]
    local toCall = max(0, S.bet - p.bet)
    if kind == "fold" then
      apply(1, "fold")
    elseif kind == "check" then
      if toCall > 0 then return false, "bet" end
      apply(1, "check")
    elseif kind == "call" then
      apply(1, toCall > 0 and "call" or "check")
    elseif kind == "raise" or kind == "bet" or kind == "allin" then
      local most = p.bet + p.stack
      amount = kind == "allin" and most or floor(tonumber(amount) or 0)
      if amount > most then amount = most end
      if amount <= S.bet then
        -- (all the chips, and they only call)
        if kind == "allin" and toCall > 0 then
          apply(1, "call")
          return true
        end
        return false, "amount"
      end
      if not canRaise(1) then return false, "closed" end
      if amount < S.bet + S.lastRaise and amount < most then return false, "amount" end
      apply(1, "raise", amount)
    else
      return false, "kind"
    end
    return true
  end
  function Hd.act(kind, amount)
    local ok, why = act(kind, amount)
    derive()
    return ok, why
  end

  -- ------- the opponents

  -- Chen's count for two cards: the high card, a pair doubled, suited, the gap between them
  local function chen(c1, c2)
    local r1, r2 = (c1 - 1) % 13 + 2, (c2 - 1) % 13 + 2
    if r1 < r2 then r1, r2 = r2, r1 end
    local pts = CHEN_HIGH[r1]
    if r1 == r2 then return max(5, pts * 2) end
    if floor((c1 - 1) / 13) == floor((c2 - 1) / 13) then pts = pts + 2 end
    local gap = r1 - r2 - 1
    pts = pts - CHEN_GAP[gap]
    if gap <= 1 and r1 < 12 then pts = pts + 1 end
    return pts
  end

  -- a seat's chances against k random hands: the cards it can't see dealt out `deals` times (its own two and
  -- the board are all it knows)
  local rem, used, mine, theirs = {}, {}, { 0, 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0, 0 }
  local function equity(i, k, deals)
    for c = 1, 52 do used[c] = false end
    local c1, c2 = hole[i * 2 - 1], hole[i * 2]
    used[c1], used[c2] = true, true
    mine[1], mine[2] = c1, c2
    local nb = S.nBoard
    for b = 1, nb do
      local c = S.board[b]
      used[c] = true
      mine[2 + b], theirs[2 + b] = c, c
    end
    local n = 0
    for c = 1, 52 do
      if not used[c] then
        n = n + 1
        rem[n] = c
      end
    end
    local more = 5 - nb
    local need = more + 2 * k
    local wins = 0
    for _ = 1, deals do
      for j = 1, need do
        local r = j + Cs.rng(n - j + 1) - 1
        rem[j], rem[r] = rem[r], rem[j]
      end
      for b = 1, more do
        local c = rem[b]
        mine[2 + nb + b], theirs[2 + nb + b] = c, c
      end
      local my = evaluate(mine, 7)
      local ties, beaten = 0, false
      for o = 1, k do
        theirs[1], theirs[2] = rem[more + o * 2 - 1], rem[more + o * 2]
        local score = evaluate(theirs, 7)
        if score > my then
          beaten = true
          break
        elseif score == my then
          ties = ties + 1
        end
      end
      if not beaten then wins = wins + 1 / (ties + 1) end
    end
    return wins / deals
  end

  -- a raise to about `want` in all: in small blinds (whole chips at every table), the least allowed at least, everything when it would
  -- take most of the stack anyway
  local function raiseTo(p, want)
    local least, most = S.bet + S.lastRaise, p.bet + p.stack
    want = floor(want / S.sb + 0.5) * S.sb
    if want < least then want = least end
    if want >= most or want - p.bet >= p.stack * 0.6 then want = most end
    return "raise", want
  end

  local function decide(i, style)
    local p = seats[i]
    local sty = style or STYLES[p.kind] or STYLES.steady
    local toCall = min(p.stack, max(0, S.bet - p.bet))
    local pot = S.pot
    local may = canRaise(i)
    if S.nBoard == 0 then
      local score = chen(hole[i * 2 - 1], hole[i * 2])
      -- (the seat: the button has the last word after the flop, the small blind the first)
      if i == S.button then score = score + 1 elseif i == S.sbSeat then score = score - 0.5 end
      local r = Cs.random()
      if S.bet <= S.bb then
        -- nobody has raised
        if may and (score >= sty.raise or r < sty.bluff * 0.5) then
          local callers = 0
          for k = 1, SEATS do
            if k ~= i and k ~= S.bbSeat and seats[k].bet >= S.bb and not seats[k].folded then callers = callers + 1 end
          end
          return raiseTo(p, S.bb * (2.5 + Cs.random() + callers))
        end
        if toCall == 0 then return "check" end
        if score >= sty.open - (toCall < S.bb and 1.5 or 0) then return "call" end
        return "fold"
      end
      -- a raise to answer: dearer, better cards
      local price = toCall / S.bb
      local odds = toCall / (pot + toCall)
      local need = sty.call + min(6, max(0, price - 2) * 0.3) - (odds < 0.26 and 1.5 or 0)
      if S.raises >= 2 then need = need + 1.5 end
      if toCall >= p.stack * 0.4 then need = max(need, sty.shove) end
      if may and score >= sty.again + (S.raises - 1) * 1.5 then
        if S.raises >= 2 or score >= sty.shove + 3 and S.bet * 3 >= p.stack * 0.35 then return "raise", p.bet + p.stack end
        return raiseTo(p, S.bet * 3)
      end
      if score >= need then return "call" end
      if may and S.raises < 2 and price <= 6 and r < sty.bluff * 0.2 then return raiseTo(p, S.bet * 3) end
      if toCall == 0 then return "check" end
      return "fold"
    end
    -- after the flop: the chances against whoever is still in
    local k = live() - 1
    if k < 1 then k = 1 end
    local e = equity(i, k, DEALS)
    local h = k == 1 and e or e ^ (1 / k)   -- as if against one hand
    if toCall == 0 then
      if may then
        if h >= sty.value and Cs.random() < sty.bets then
          local part = h > 0.86 and (0.6 + 0.4 * Cs.random()) or (0.38 + 0.3 * Cs.random())
          return raiseTo(p, S.bet + max(S.bb, pot * part))
        end
        if Cs.random() < sty.bluff * (k == 1 and 1 or 0.55) then
          return raiseTo(p, S.bet + max(S.bb, pot * (0.45 + 0.35 * Cs.random())))
        end
      end
      return "check"
    end
    -- a bet to answer: whoever bets has better than a random hand, the more so the bigger the bet
    local size = toCall / max(1, pot - toCall)
    local eff = e - sty.respect * (0.4 + min(1.6, size * 1.5))
    local odds = toCall / (pot + toCall)
    if may and S.raises < 4 and h >= 0.85 + 0.03 * S.raises and Cs.random() < sty.bets then
      return raiseTo(p, S.bet + (pot + toCall) * (0.6 + 0.4 * Cs.random()))
    end
    if eff >= odds * sty.margin then return "call" end
    if may and S.raises < 2 and size < 0.8 and Cs.random() < sty.bluff * 0.25 then
      return raiseTo(p, S.bet + (pot + toCall) * (0.6 + 0.3 * Cs.random()))
    end
    return "fold"
  end

  -- ------- one thing at a time

  local function street()
    local from = S.nBoard + 1
    local to = S.nBoard == 0 and 3 or S.nBoard + 1
    for b = from, to do S.board[b] = draw() end
    S.nBoard, S.phase = to, STREET[to]
    S.sawFlop = true
    S.turn = nextTurn(S.button)
    ev.kind, ev.street, ev.from, ev.to = "street", S.phase, from, to
    return ev
  end

  local function step()
    if not S.on then return nil end
    local i = S.turn
    if i then
      local kind, to
      if i == 1 then
        if not test.auto then
          ev.kind, ev.seat = "turn", 1
          return ev
        end
        kind, to = decide(1, STYLES[test.auto])
      elseif test.brain then
        kind, to = test.brain(i)
      end
      if not kind then kind, to = decide(i) end
      -- (never out of the rules, whatever was decided)
      local p = seats[i]
      if kind == "allin" then kind, to = "raise", p.bet + p.stack end
      if kind == "raise" then
        local most = p.bet + p.stack
        to = min(most, floor(tonumber(to) or 0))
        if not canRaise(i) or to <= S.bet or (to < S.bet + S.lastRaise and to < most) then kind = "call" end
      end
      if kind == "fold" and S.bet <= p.bet then kind = "check" end
      if kind == "check" and S.bet > p.bet then kind = "fold" end
      if kind == "call" and S.bet <= p.bet then kind = "check" end
      apply(i, kind, to)
      ev.kind, ev.seat, ev.action, ev.amount = "act", i, p.last, p.lastAmt
      return ev
    end
    endRound()
    if live() <= 1 then
      finish(false)
      ev.kind, ev.seat = "win", S.winner
      return ev
    end
    if S.nBoard >= 5 then
      finish(true)
      ev.kind, ev.seat = "showdown", S.winner
      return ev
    end
    return street()
  end
  function Hd.step()
    local e = step()
    derive()
    return e
  end

  -- the player's hand given up if they've still a say in it, and the hand played to its end. A say: a bet to
  -- answer, or someone else with chips to bet against them. A call of an all-in with chips to spare leaves
  -- nothing to decide however the board runs out: that hand is played out as an all-in's is
  local function playOut()
    if not S.on then return end
    local me = seats[1]
    if me.inHand and not me.folded and not me.allin and (S.bet > me.bet or able() > 1) then
      me.folded, me.last, me.lastAmt = true, "fold", 0
      if live() <= 1 then S.turn = nil elseif S.turn == 1 or not S.turn or not needs(S.turn) then S.turn = nextTurn(1) end
      keepStack()
    end
    local auto = test.auto
    test.auto = nil
    for _ = 1, 400 do
      if not S.on then break end
      Hd.step()
    end
    test.auto = auto
  end

  function Hd.leave(s)
    local d = sync()
    if not d then return nil end
    playOut()
    local cashed, bought = seats[1].stack, tonumber(d.bought) or 0
    Cs.data().holdem = nil
    mem.seated = false
    audit.taken = audit.taken + cashed
    seats[1].stack = 0
    clearHand()
    Cs.pay(s, cashed)
    local tickets = Cs.record("holdem", bought, cashed)
    return cashed, tickets, bought
  end

  function Hd.settle(s)
    if not sync() then return end
    playOut()
    keepStack()
    if seats[1].stack <= 0 then Hd.leave(s) end
  end

  function Hd.state()
    sync()
    derive()
    return S
  end

  function test.rig(t) rig = t end
  test.decide, test.chen, test.equity, test.hole = decide, chen, equity, hole
  return Hd
end
