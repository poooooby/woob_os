-- The Cage: R//OCKET.EXE's cashier. Every table plays in R-Chips (src/casino.lua), and this is the one window where
-- they're had and given back: bought with Pokédollars (1 R-Chip = ₽10), cashed back for 5% less, or got for what the
-- player brings -- valuables out of the Bag (a Nugget, a Pearl ...) at 60% of their price, or a Pokémon pawned. A
-- pawn is held for seven days of real time; the player buys it back for what it fetched and a tenth more, in chips
-- or the same in Pokédollars. Unclaimed after that, the Cage sells it on: it's gone (a notification the day before
-- and on the day). The pawns are kept in the Casino's part of the save (Cs.data().pawns), the Pokémon itself in
-- it as the GTS keeps a deposit, so they rewind with the save.
--
--   Cg = cage(deps)   deps: casino (Cs), gts (Gx: canSend, candidates, takeOut, place, name), mart (Mt: price,
--                     inBag, remove, nameOf), value(mon) -> ₽ (R-Bay's market for it: main.lua), itemId(name) -> the
--                     game's item id | nil (a valuable this game doesn't have), gen (1 | 2 | 3), spOf(mon),
--                     notify(kind, data) ("cageSoon" | "cageGone": { name, sp, state = { game = "cage", tab = "held" } }),
--                     now() -> epoch seconds
--   Cg.VALUABLE (0.6 of the price) ; Cg.HOLD (seconds) ; Cg.FEE (0.1) ; Cg.SLOTS (pawns at once) ; Cg.WARN (seconds)
--   Cg.buy(s, chips) / Cg.sell(s, chips)   Cs.buyIn / Cs.cashOut
--   Cg.valuables(s) -> rows { id, name, have, each }   the Bag's valuables (made when asked: an action, the tab
--       opened), `each` what one fetches in R-Chips
--   Cg.trade(s, id, n) -> true, chips | false, reason
--   Cg.offer(s, addr) -> chips | nil, reason   what that Pokémon would fetch (kept per Pokémon: safe to ask each frame)
--   Cg.pawn(s, addr) -> true, chips, entry | false, reason
--   Cg.pawns() -> { { mon, name, sp, chips, at, due, warned } ... } (oldest first)
--   Cg.costOf(p) -> R-Chips to buy it back ; Cg.cashCostOf(p) -> the same in Pokédollars
--   Cg.buyBack(s, i, how) -> true, where ("party" | "pc") | false, reason   how: "chips" | "cash"
--   Cg.settle(now) -> how many went   the day-before word, once; a pawn past its time gone
--   reasons: "money" (Pokédollars short) "chips" (R-Chips short) "full" (no more chips held) "gone" "none" (no such
--       valuable) "slots" (six pawns already) "no_room" (party and PC full) and the GTS's: "egg" "mail" "last"
--       "national" "invalid" (lang/*.lua "reason.cage.<reason>")

local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil

local VALUABLE, HOLD, FEE, SLOTS, WARN = 0.6, 7 * 86400, 0.1, 6, 86400
-- the valuables, by the game's own name for them: what every generation has, and Gold / Silver / Crystal's own
local VALUABLES = {
  [3] = { "ITEM_NUGGET", "ITEM_BIG_PEARL", "ITEM_PEARL", "ITEM_STAR_PIECE", "ITEM_STARDUST", "ITEM_BIG_MUSHROOM",
          "ITEM_TINY_MUSHROOM" },
  [2] = { "NUGGET", "GOLD_LEAF", "SILVER_LEAF", "BIG_PEARL", "PEARL", "STAR_PIECE", "STARDUST", "BIG_MUSHROOM",
          "TINYMUSHROOM", "SLOWPOKETAIL", "BRICK_PIECE" },
  [1] = { "NUGGET" },
  [4] = { "NUGGET", "BIG_PEARL", "PEARL", "STAR_PIECE", "STARDUST", "RARE_BONE", "HEART_SCALE", "BIG_MUSHROOM",
          "TINY_MUSHROOM" },
}

return function(deps)
  deps = deps or {}
  local Cs, Gx, Mt = deps.casino, deps.gts, deps.mart
  local Cg = { VALUABLE = VALUABLE, HOLD = HOLD, FEE = FEE, SLOTS = SLOTS, WARN = WARN, now = deps.now or os.time }
  local RATE = Cs and Cs.RATE or 10

  local function spOf(mon)
    if deps.spOf then return deps.spOf(mon) end
    return mon and tonumber(mon.species or mon.speciesId or mon.id)
  end
  local function nameOf(sp)
    local ok, n = pcall(Gx and Gx.name or error, sp)
    return ok and n or "?"
  end

  -- ------- chips for cash, cash for chips
  function Cg.buy(s, chips) return Cs.buyIn(s, chips) end
  function Cg.sell(s, chips) return Cs.cashOut(s, chips) end

  -- ------- valuables
  local ids
  local function valuableIds()
    if ids then return ids end
    ids = {}
    for _, name in ipairs(VALUABLES[deps.gen or 3] or VALUABLES[3]) do
      local id = deps.itemId and deps.itemId(name)
      if id ~= nil and Mt and Mt.price(id) then ids[#ids + 1] = id end
    end
    return ids
  end
  local function eachOf(id)
    local price = Mt and Mt.price(id)
    return price and floor(price * VALUABLE / RATE) or 0
  end
  Cg.eachOf = eachOf
  function Cg.valuables(s)
    local out = {}
    for _, id in ipairs(valuableIds()) do
      local have = Mt.inBag(s, id)
      local name = Mt.nameOf and Mt.nameOf(id) or tostring(id)
      out[#out + 1] = { id = id, name = name, have = have, each = eachOf(id) }
    end
    return out
  end
  function Cg.trade(s, id, n)
    n = max(1, floor(tonumber(n) or 1))
    local each = eachOf(id)
    local known = false
    for _, v in ipairs(valuableIds()) do if v == id then known = true end end
    if not (s and known and each > 0) then return false, "none" end
    if Mt.inBag(s, id) < n then return false, "gone" end
    local chips = each * n
    if Cs.money(s) + chips > Cs.MAX_CHIPS then return false, "full" end
    if not Mt.remove(s, id, n) then return false, "gone" end
    Cs.pay(s, chips)
    Cs.log("trade", nil, chips, { name = Mt.nameOf and Mt.nameOf(id) or tostring(id), n = n })
    return true, chips
  end

  -- ------- pawns
  local OPEN = { game = "cage", tab = "held" }
  local function data()
    local d = Cs.data()
    if type(d.pawns) ~= "table" then d.pawns = {} end
    return d
  end
  function Cg.pawns() return data().pawns end
  -- (what a Pokémon fetches: R-Bay's value for it in chips; remembered per Pokémon, so a list may ask each frame)
  local offered = setmetatable({}, { __mode = "k" })
  local function worth(mon)
    local got = offered[mon]
    if got == nil then
      local ok, v = pcall(deps.value or error, mon)
      got = ok and floor((tonumber(v) or 0) / RATE) or 0
      offered[mon] = got
    end
    return got
  end
  function Cg.offer(s, addr)
    local ok, why = Gx.canSend(s, addr)
    if not ok then return nil, why end
    local Bx = deps.bx
    local mon = Bx and Bx.get(s, addr)
    if not mon then return nil, "gone" end
    local chips = worth(mon)
    if chips <= 0 then return nil, "invalid" end
    return chips
  end
  function Cg.pawn(s, addr)
    local d = data()
    if #d.pawns >= SLOTS then return false, "slots" end
    local chips, why = Cg.offer(s, addr)
    if not chips then return false, why end
    if Cs.money(s) + chips > Cs.MAX_CHIPS then return false, "full" end
    local mon = Gx.takeOut(s, addr)
    if not mon then return false, "gone" end
    local now = Cg.now()
    local sp = spOf(mon)
    local e = { mon = mon, sp = sp, name = nameOf(sp), chips = chips, at = now, due = now + HOLD }
    d.pawns[#d.pawns + 1] = e
    Cs.pay(s, chips)
    Cs.log("pawn", nil, chips, { name = e.name, dex = sp })
    return true, chips, e
  end
  function Cg.costOf(p) return ceil(p.chips * (1 + FEE) - 1e-9) end
  function Cg.cashCostOf(p) return Cg.costOf(p) * RATE end
  function Cg.buyBack(s, i, how)
    local d = data()
    local p = d.pawns[i]
    if not (s and p) then return false, "gone" end
    local cost = Cg.costOf(p)
    if how == "cash" then
      if Cs.cash(s) < cost * RATE then return false, "money" end
    elseif Cs.money(s) < cost then
      return false, "chips"
    end
    local where = Gx.place(s, p.mon)
    if not where then return false, "no_room" end
    if how == "cash" then Cs.takeCash(s, cost * RATE) else Cs.take(s, cost) end
    table.remove(d.pawns, i)
    Cs.log("redeem", nil, how == "cash" and 0 or -cost, { yen = how == "cash" and -cost * RATE or nil, name = p.name, dex = p.sp })
    return true, where
  end
  function Cg.settle(now)
    now = now or Cg.now()
    local d = Cs.data()
    local list = type(d.pawns) == "table" and d.pawns or nil
    if not list or #list == 0 then return 0 end
    local gone, changed = 0, false
    for i = #list, 1, -1 do
      local p = list[i]
      if now >= (tonumber(p.due) or 0) then
        table.remove(list, i)
        gone, changed = gone + 1, true
        Cs.log("forfeit", nil, 0, { name = p.name, dex = p.sp })
        if deps.notify then pcall(deps.notify, "cageGone", { name = p.name, sp = p.sp, state = OPEN }) end
      elseif not p.warned and now >= (tonumber(p.due) or 0) - WARN then
        p.warned, changed = true, true
        if deps.notify then pcall(deps.notify, "cageSoon", { name = p.name, sp = p.sp, state = OPEN }) end
      end
    end
    if changed then Cs.keep() end
    return gone
  end

  return Cg
end
