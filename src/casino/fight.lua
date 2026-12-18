-- Live Fights: two Pokémon in a ring, in real time, and a bet on one of them (the Casino's `Cs.fight`).
-- The fighters' numbers are src/casino/fighters.lua's (base stats, types, the chart); a fighter is a species
-- with six IVs at level 50. A bout is simulated in seconds, not turns: each fighter attacks on its own rhythm
-- (quicker with Speed), with its better side (Attack against Defense, or Sp. Atk against Sp. Def) through the
-- better of its own types against the other's (the same-type bonus and the chart; a fighter whose own types do
-- nothing uses a plain Normal hit, and a bare scrap where that does nothing either), an 85-100% roll,
-- critical hits, and dodges that favour the faster one. The damage is scaled bout by bout so the quicker
-- knockout takes about T0 seconds by the numbers; at LIMIT seconds the higher share of HP wins.
--
-- What makes an underdog win (all of it in the one simulation, so the odds know):
--   nap / idle / showoff   the favourite (the one the numbers back; the more lopsided the likelier, and the
--                          longer) doesn't take it seriously: it dozes off, looks the other way or plays to
--                          the crowd. The other gets free hits, quicker than usual and never dodged, the
--                          first a sure critical, each landing clean (at least a set share of the dozer's
--                          HP, however feeble the hitter). It snaps out of it after a few hits or when the
--                          time's up
--   wind                   a fighter low on HP (likelier the underdog) digs deep: quicker and harder a while
--   lucky criticals        the underdog's critical hits come more often
--   slip                   a fighter trips and loses a beat ; fright: once in a while the underdog freezes
--   crowd                  after an underdog's big hit the crowd gets behind it: a small lift
--   quirks                 Slaking and Snorlax loaf and nap whoever they face; Magikarp mostly splashes, with
--                          a wild flail when nearly out; Wobbuffet hits back what it takes
--
--   Fi = fight(Cs, deps)   deps.load("src/casino/fighters.lua"), deps.pmd (a fighter needs a sprite)
--   Fi.STAKES              the stake's steps, in R-Chips: 1 .. 5,000 ; Fi.MIN / Fi.MAX ; Fi.LIMIT (seconds) ;
--                          Fi.MARGIN (0.92: what the odds pay back) ; Fi.F (the fighters' data)
--   Fi.roster() -> { dex, ... }      every fighter this game has (a sprite, and Cs.has), by number
--   Fi.stat(base, iv, isHp) -> the level 50 stat ; Fi.grade(ivSum) -> 1..5 stars
--   Fi.make(dex, ivs) -> fighter     ivs { hp, atk, def, spa, spd, spe } (nil: rolled with Cs.rng)
--       fighter = { dex, key ("68"), name, ivs, ivSum, grade, hp, atk, def, spa, spd, spe, t1, t2 }
--   Fi.attack(a, b) -> type | nil (a bare scrap), the chart's multiplier, same-type (true | false),
--                      physical (true | false), the hit's strength before the roll
--   Fi.match(a, b, sims) -> bout     the matchup priced: { f = { a, b }, side = { .. , .. } (each: type, mult,
--       stab, phys, power (the hit's strength), dmg (the same on the bout's scale), interval (seconds between
--       its attacks), dodge, hp), fav (1 | 2: who the numbers back), ratio (how many times the
--       other's share of a knockout a second), lop (0..1: how lopsided, from it),
--       chance = { p1, p2 }, odds = { hundredths, hundredths } (×3.40 is 340), kind "close" | "clear" | "david",
--       edge (1 | 2 | nil: who has the type edge) }
--       The chances come from the bout simulated `sims` (Fi.SIMS) times with dice of its own, seeded by the
--       matchup: the same matchup is always priced alike, and a test's scripted dice aren't used up.
--   Fi.simulate(bout, record) -> winner (1 | 2), seconds, events | nil   one bout with the Casino's dice
--       (Cs.random); record: its timeline, a list of
--       { t, kind, who, dmg, hp1, hp2 (both after it), crit, eff, dur, flail }   kind: "hit" (who attacks; crit,
--       eff the chart's multiplier, flail: Magikarp's) | "miss" (who attacks, dodged) | "splash" | "counter" (who: Wobbuffet)
--       | "nap" "idle" "showoff" "fright" (who, for at most dur seconds) | "wake" (who) | "wind" (who, dur)
--       | "slip" | "crowd" | "ko" (who: the loser) | "time" (who: the loser)
--   Fi.card() -> { bout, bout, bout }   what's on: a close fight, one with a clear favourite, a long shot
--   Fi.deal(slot)                       a new bout in that place (of its kind)
--   Fi.pays(bout, side, stake) -> what a win pays (the stake × the odds, rounded down)
--   Fi.least(bout, side) -> stake, its step in Fi.STAKES   the least a win there pays more than (×1.05 .. ×1.09:
--                          20 chips, ×1.10 .. ×1.19: 10, ×1.20 .. ×1.49: 5, ×1.50 .. ×1.99: 2, then 1; a stake
--                          a win would only hand back is refused)
--   Fi.bet(s, slot, side, stake) -> result | nil, reason ("busy" | "bout" | "stake" (out of the steps' range, or
--       under Fi.least) | "money" (not enough R-Chips))
--       takes the stake and fights the bout out: result = { bout, slot, side, stake, pays, winner, won,
--       events, seconds }, held until it's collected
--   Fi.result() -> the held result | nil
--   Fi.collect(s) -> paid, tickets | nil   pays a win, counts the round (Cs.record) and deals a new bout
--   Fi.settle(s)                           the same, for a window closed mid-bout
--   Fi.bank(s) -> paid                     the held win paid and counted at once (the game saving: Cs.settleAll);
--                                          Fi.collect then returns the same and pays nothing again

local floor, max, min, log = math.floor, math.max, math.min, math.log

local LEVEL, POWER = 50, 60
local T0 = 21                 -- seconds the quicker knockout takes, by the numbers
local LIMIT = 45              -- the time limit
local GAP = 0.3               -- two beats are never closer than this
local CRIT, CRIT_P = 2, 0.07
local MARGIN = 0.92
local ODDS_MIN, ODDS_MAX = 105, 2500
local SIMS, QUICK = 800, 140
local STAKES = { 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000 }   -- R-Chips
local NORMAL = 0
-- a kind's band: the favourite's chance
local BAND = { close = { 0.5, 0.6 }, clear = { 0.64, 0.79 }, david = { 0.8, 0.93 } }
local KINDS = { "close", "clear", "david" }
local MOST = 0.95             -- no bout whose favourite wins more often than this
-- the wildcards
local LOP_FULL = 6            -- the favourite this many times the underdog by the numbers: as lopsided as it gets
local OUT_P, OUT_LOP = 0.012, 0.09        -- the favourite drifting off, a beat: this + √lop x that
-- a hit on a fighter that's out lands clean: at least this share of its HP (+ lop x that), asleep / looking away
local CLEAN_NAP, CLEAN_NAP_LOP, CLEAN_IDLE, CLEAN_IDLE_LOP = 0.05, 0.03, 0.04, 0.02
local WIND_AT = 0.35          -- a second wind: under this share of HP
local WIND_T, WIND_SPEED, WIND_HARD = 6, 0.6, 1.5
local CROWD_T, CROWD_SPEED, CROWD_HARD = 6, 0.9, 1.15
local FREE_SPEED = 0.62       -- hits on a fighter that's out come this much quicker
local SLIP_P, FRIGHT_P = 0.03, 0.012
local KARP_SPLASH, KARP_AT, KARP_FLAIL = 0.72, 0.25, 0.14
local WOB_P, WOB_BACK = 0.5, 0.65
local SLAKING, SNORLAX, MAGIKARP, WOBBUFFET = 289, 143, 129, 202

return function(Cs, deps)
  deps = deps or {}
  local F = deps.load and deps.load("src/casino/fighters.lua")
  if type(F) ~= "table" then error("no fighters") end
  local pmd = deps.pmd or Cs.pmd or {}
  local Fi = { STAKES = STAKES, MIN = STAKES[1], MAX = STAKES[#STAKES], LIMIT = LIMIT, MARGIN = MARGIN, SIMS = SIMS,
               BAND = BAND, KINDS = KINDS, F = F, T0 = T0 }

  -- ------- the fighters
  local roster
  function Fi.roster()
    if not roster then
      roster = {}
      for dex in pairs(F.STATS) do
        if pmd[tostring(dex)] and Cs.has(dex) then roster[#roster + 1] = dex end
      end
      table.sort(roster)
    end
    return roster
  end
  function Fi.stat(base, iv, isHp)
    return floor((2 * base + iv) * LEVEL / 100) + (isHp and LEVEL + 10 or 5)
  end
  function Fi.grade(sum) return min(5, 1 + floor(sum * 5 / 187)) end
  function Fi.make(dex, ivs)
    local st = F.STATS[dex]
    if not st then return nil end
    if not ivs then
      -- (one in four a scrub, one in four in its prime, the rest anything)
      local tier = Cs.rng(4)
      local lo, hi = 0, 31
      if tier == 1 then hi = 12 elseif tier == 4 then lo = 19 end
      ivs = {}
      for i = 1, 6 do ivs[i] = lo + Cs.rng(hi - lo + 1) - 1 end
    end
    local sum = 0
    for i = 1, 6 do sum = sum + ivs[i] end
    return {
      dex = dex, key = tostring(dex), name = Cs.nameOf(dex), ivs = ivs, ivSum = sum, grade = Fi.grade(sum),
      hp = Fi.stat(st[1], ivs[1], true), atk = Fi.stat(st[2], ivs[2]), def = Fi.stat(st[3], ivs[3]),
      spa = Fi.stat(st[4], ivs[4]), spd = Fi.stat(st[5], ivs[5]), spe = Fi.stat(st[6], ivs[6]),
      t1 = st[7], t2 = st[8],
    }
  end

  -- how a hits b: the better of its own types (a plain Normal hit when they do nothing, a bare scrap when
  -- that does nothing either), its better side, the hit's strength before the roll
  function Fi.attack(a, b)
    local ty, mult = a.t1, F.against(a.t1, b.t1, b.t2)
    if a.t2 and a.t2 ~= a.t1 then
      local m = F.against(a.t2, b.t1, b.t2)
      if m > mult then ty, mult = a.t2, m end
    end
    local stab = true
    if mult <= 0 then
      stab = false
      ty, mult = NORMAL, F.against(NORMAL, b.t1, b.t2)
      if mult <= 0 then ty, mult = nil, 1 end
    end
    local phys = a.atk / b.def >= a.spa / b.spd
    local ratio = phys and a.atk / b.def or a.spa / b.spd
    local power = (floor(2 * LEVEL / 5) + 2) * POWER * ratio / 50 + 2
    return ty, mult, stab, phys, power * (stab and 1.5 or 1) * mult
  end

  -- ------- the simulation
  -- (two kept states, the timeline being written, dice: nothing made per bout but the events)
  local function newState()
    return { hp = 0, next = 0, out = nil, hits = 0, wake = 0, outs = 0, lastOut = 0, free = false,
             fired = 0, crowd = 0, winded = false, scared = false }
  end
  local ST = { newState(), newState() }
  local seed = 1
  local function own()
    seed = seed * 48271 % 2147483647
    return seed / 2147483647
  end
  local function real() return Cs.random() end
  local ev, evN
  local function emit(t, kind, who, dmg, crit, eff, dur, flail)
    if not ev then return end
    evN = evN + 1
    ev[evN] = { t = t, kind = kind, who = who, dmg = dmg or 0, hp1 = ST[1].hp, hp2 = ST[2].hp, crit = crit or false,
                eff = eff or 1, dur = dur or 0, flail = flail or false }
  end

  local function run(bout, rand)
    local sides, fav, lop = bout.side, bout.fav, bout.lop
    for i = 1, 2 do
      local S, sd = ST[i], sides[i]
      S.hp, S.out, S.hits, S.wake, S.outs, S.lastOut, S.free = sd.hp, nil, 0, 0, 0, 0, false
      S.fired, S.crowd, S.winded, S.scared = 0, 0, false, false
      S.next = 1.2 + rand() * sd.interval * 0.7
    end
    local last, winner, t = 0, nil, 0
    while true do
      local xi = ST[1].next <= ST[2].next and 1 or 2
      local yi = 3 - xi
      local X, Y, sx, sy = ST[xi], ST[yi], sides[xi], sides[yi]
      t = X.next
      if t < last + GAP then t = last + GAP end
      if t >= LIMIT then
        -- the time limit: the higher share of HP (a dead heat: a coin)
        t = LIMIT
        local a, b = ST[1].hp / sides[1].hp, ST[2].hp / sides[2].hp
        if a == b then winner = rand() < 0.5 and 1 or 2 else winner = a > b and 1 or 2 end
        emit(t, "time", 3 - winner)
        break
      end
      last = t
      local dog = xi ~= fav
      local acted = false
      if X.out then
        -- (its time's up: it comes round by itself)
        X.out = nil
        X.next = t + 0.45 + 0.3 * rand()
        emit(t, "wake", xi)
        acted = true
      elseif not Y.out then
        -- the wildcards: drifting off, stage fright, a slip, a second wind
        local p = sx.pOut
        if p > 0 and X.outs < sx.maxOuts and t > 2 and t - X.lastOut > 4 and rand() < p then
          local r, kind, dur, wake = rand(), nil, 0, 1
          if r < sx.napShare then
            kind, dur, wake = "nap", 4.5 + 2.5 * rand() + 4 * lop, 2 + floor(lop * 3 + rand())
          elseif r < sx.napShare + (1 - sx.napShare) * 0.55 then
            kind, dur, wake = "idle", 3 + 1.5 * rand() + 2 * lop, 1 + floor(lop * 2 + rand())
          else
            kind, dur, wake = "showoff", 2.6 + 1.2 * rand() + 1.5 * lop, 1 + floor(lop + rand())
          end
          X.out, X.hits, X.wake, X.outs, X.free = kind, 0, wake, X.outs + 1, true
          X.next, X.lastOut = t + dur, t + dur
          emit(t, kind, xi, 0, false, 1, dur)
          acted = true
        elseif dog and not X.scared and t > 1.5 and rand() < FRIGHT_P then
          local dur = 2.4 + 1.2 * rand()
          X.scared, X.out, X.hits, X.wake, X.free = true, "fright", 0, 1, false
          X.next = t + dur
          emit(t, "fright", xi, 0, false, 1, dur)
          acted = true
        elseif rand() < SLIP_P then
          X.next = t + sx.interval * (0.8 + 0.3 * rand())
          emit(t, "slip", xi)
          acted = true
        elseif not X.winded and X.hp < sx.hp * WIND_AT and rand() < (dog and 0.08 + 0.5 * lop or 0.08) then
          local dur = WIND_T + 1.5 * rand()
          X.winded, X.fired = true, t + 0.9 + dur
          X.next = t + 0.9
          emit(t, "wind", xi, 0, false, 1, dur)
          acted = true
        end
      end
      if not acted then
        -- the attack (Magikarp: a splash, mostly; a wild flail when nearly out)
        local flail, splash = false, false
        if sx.karp then
          if X.hp <= sx.hp * KARP_AT and rand() < KARP_FLAIL then flail = true
          elseif rand() < KARP_SPLASH then splash = true end
        end
        local yOut = Y.out
        if splash then
          emit(t, "splash", xi)
        elseif not yOut and rand() < sy.dodge then
          emit(t, "miss", xi)
        else
          local crit = false
          if yOut and Y.free then
            crit, Y.free = true, false
          elseif rand() < CRIT_P + (dog and 0.12 * lop or 0) then
            crit = true
          end
          local dmg
          if flail then
            dmg = sy.hp * (0.25 + 0.2 * rand())
          else
            dmg = sx.dmg * (0.85 + 0.15 * rand())
            if yOut and yOut ~= "fright" then
              local clean = sy.hp * (0.85 + 0.15 * rand())
                * (yOut == "nap" and CLEAN_NAP + CLEAN_NAP_LOP * lop or CLEAN_IDLE + CLEAN_IDLE_LOP * lop)
              if clean > dmg then dmg = clean end
            end
            if crit then dmg = dmg * CRIT end
            if X.fired > t then dmg = dmg * WIND_HARD end
            if X.crowd > t then dmg = dmg * CROWD_HARD end
          end
          dmg = max(1, floor(dmg + 0.5))
          if dmg > Y.hp then dmg = Y.hp end
          Y.hp = Y.hp - dmg
          emit(t, "hit", xi, dmg, crit, sx.mult, 0, flail)
          if Y.hp <= 0 then
            winner = xi
            emit(t, "ko", yi)
            break
          end
          if dog and X.crowd <= t and (crit or dmg >= sy.hp * 0.2) and rand() < 0.15 + 0.5 * lop then
            X.crowd = t + CROWD_T
            emit(t, "crowd", xi, 0, false, 1, CROWD_T)
          end
          if yOut then
            Y.hits = Y.hits + 1
            if Y.hits >= Y.wake then
              Y.out = nil
              Y.next = t + 0.6 + 0.4 * rand()
              emit(t, "wake", yi)
            end
          elseif sy.wob and rand() < WOB_P then
            -- (Wobbuffet hits it back, a moment later)
            local back = max(1, floor(dmg * WOB_BACK + 0.5))
            if back > X.hp then back = X.hp end
            X.hp = X.hp - back
            last = t + GAP
            emit(last, "counter", yi, back)
            if X.hp <= 0 then
              winner, t = yi, last
              emit(last, "ko", xi)
              break
            end
          end
        end
        local wait = sx.interval * (0.8 + 0.4 * rand())
        if X.fired > t then wait = wait * WIND_SPEED end
        if X.crowd > t then wait = wait * CROWD_SPEED end
        if Y.out then wait = wait * FREE_SPEED end
        X.next = t + wait
      end
    end
    return winner, t
  end

  function Fi.simulate(bout, record)
    ev, evN = record and {} or nil, 0
    local winner, t = run(bout, real)
    local out = ev
    ev = nil
    return winner, t, out
  end

  -- ------- a matchup, priced
  local function side(a, b)
    local ty, mult, stab, phys, power = Fi.attack(a, b)
    local sd = { type = ty, mult = mult, stab = stab, phys = phys, power = power, hp = a.hp, dmg = power,
                 interval = 2.4 * (75 / (a.spe + 35)) ^ 0.35,
                 dodge = max(0.02, min(0.18, 0.07 + 0.12 * (a.spe - b.spe) / (a.spe + b.spe))),
                 pOut = 0, maxOuts = 0, napShare = 0.4, karp = a.dex == MAGIKARP, wob = a.dex == WOBBUFFET }
    return sd
  end
  local function seedOf(a, b)
    local h = a.dex * 7919 + b.dex * 104729
    for i = 1, 6 do h = (h * 31 + a.ivs[i] * 37 + b.ivs[i] * 41 + i) % 2147483629 end
    return h % 2147483646 + 1
  end
  local function price(bout, sims)
    seed = bout.seed
    ev = nil
    local wins = 0
    for _ = 1, sims do
      if run(bout, own) == 1 then wins = wins + 1 end
    end
    local p = (wins + 0.5) / (sims + 1)
    local chance, odds = bout.chance, bout.odds
    chance[1], chance[2] = p, 1 - p
    for i = 1, 2 do odds[i] = max(ODDS_MIN, min(ODDS_MAX, floor(MARGIN * 100 / chance[i] + 0.5))) end
    local top = max(p, 1 - p)
    bout.kind = top < 0.62 and "close" or (top < 0.795 and "clear" or "david")
    bout.sims = sims
  end
  function Fi.match(a, b, sims)
    local s1, s2 = side(a, b), side(b, a)
    -- what the numbers say: each side's damage a second (its quirk counted), so its share of a knockout a second
    local d1 = s1.power * 0.925 * (1 + CRIT_P * (CRIT - 1)) * (1 - s2.dodge) / s1.interval
    local d2 = s2.power * 0.925 * (1 + CRIT_P * (CRIT - 1)) * (1 - s1.dodge) / s2.interval
    if s1.karp then d1 = d1 * (1 - KARP_SPLASH) end
    if s2.karp then d2 = d2 * (1 - KARP_SPLASH) end
    local w1, w2 = d1, d2
    if s1.wob then w1 = d1 + d2 * WOB_P * WOB_BACK end
    if s2.wob then w2 = d2 + d1 * WOB_P * WOB_BACK end
    local g1, g2 = w1 / b.hp, w2 / a.hp
    local k = 1 / (max(g1, g2) * T0)
    s1.dmg, s2.dmg = s1.power * k, s2.power * k
    local fav = g1 >= g2 and 1 or 2
    local lop = max(0, min(1, log(max(g1, g2) / max(1e-9, min(g1, g2))) / log(LOP_FULL)))
    local sf = fav == 1 and s1 or s2
    sf.pOut, sf.maxOuts = OUT_P + OUT_LOP * lop ^ 0.5, lop > 0.5 and 3 or 2
    -- (the loafers: whoever they face)
    for i = 1, 2 do
      local f, sd = i == 1 and a or b, i == 1 and s1 or s2
      if f.dex == SLAKING then sd.pOut, sd.maxOuts, sd.napShare = max(sd.pOut, 0.32), 7, 0.45
      elseif f.dex == SNORLAX then sd.pOut, sd.maxOuts, sd.napShare = max(sd.pOut, 0.1), 4, 0.75 end
    end
    local edge = nil
    if s1.mult > s2.mult then edge = 1 elseif s2.mult > s1.mult then edge = 2 end
    local bout = { f = { a, b }, side = { s1, s2 }, fav = fav, lop = lop, chance = { 0.5, 0.5 }, odds = { 184, 184 },
                   kind = "close", edge = edge, seed = seedOf(a, b), ratio = max(g1, g2) / max(1e-9, min(g1, g2)) }
    price(bout, sims or SIMS)
    return bout
  end
  function Fi.pays(bout, sideN, stake)
    return floor(stake * bout.odds[sideN] / 100)
  end
  -- the least of the stakes a win on that side pays more than (a 10-chip win at ×1.05 rounds down to the 10
  -- staked, so a favourite that short is 20 chips at least; a single chip pays more back only from ×2: the odds
  -- stay what they are, and the house's edge with them) -> the stake, its step
  function Fi.least(bout, sideN)
    for i = 1, #STAKES do
      if Fi.pays(bout, sideN, STAKES[i]) > STAKES[i] then return STAKES[i], i end
    end
    return STAKES[#STAKES], #STAKES
  end

  -- ------- the card: three bouts, one of each kind
  local card
  local function onCard(dex, skip)
    if not card then return false end
    for i = 1, 3 do
      local b = card[i]
      if b and i ~= skip and (b.f[1].dex == dex or b.f[2].dex == dex) then return true end
    end
    return false
  end
  local function find(kind, slot)
    local list = Fi.roster()
    local n = #list
    if n < 2 then return nil end
    local band = BAND[kind] or BAND.close
    local mid = (band[1] + band[2]) / 2
    local best, bestD
    for _ = 1, 60 do
      local a, b = list[Cs.rng(n)], list[Cs.rng(n)]
      if a ~= b and not (n >= 8 and (onCard(a, slot) or onCard(b, slot))) then
        local bout = Fi.match(Fi.make(a), Fi.make(b), QUICK)
        local top = max(bout.chance[1], bout.chance[2])
        if top >= band[1] - 0.04 and top <= band[2] + 0.04 then
          price(bout, SIMS)
          top = max(bout.chance[1], bout.chance[2])
          if top >= band[1] and top <= band[2] then
            bout.kind = kind
            return bout
          end
        end
        if top <= MOST then
          local d = top - mid
          if d < 0 then d = -d end
          if not best or d < bestD then best, bestD = bout, d end
        end
      end
    end
    -- (none in its band in sixty tries: the nearest, if it may be offered; else any that may)
    if best then
      if best.sims ~= SIMS then price(best, SIMS) end
      if max(best.chance[1], best.chance[2]) <= MOST then return best end
    end
    for _ = 1, 200 do
      local a, b = list[Cs.rng(n)], list[Cs.rng(n)]
      if a ~= b then
        local bout = Fi.match(Fi.make(a), Fi.make(b))
        if max(bout.chance[1], bout.chance[2]) <= MOST then return bout end
      end
    end
    return nil
  end
  function Fi.deal(slot)
    if not card then card = {} end
    card[slot] = find(KINDS[slot] or "close", slot)
    return card[slot]
  end
  function Fi.card()
    if not card then
      card = {}
      for i = 1, 3 do Fi.deal(i) end
    end
    return card
  end

  -- ------- the stake (R-Chips, through Cs.take / Cs.pay: never the player's Pokédollars)
  local held
  function Fi.result() return held end
  function Fi.bet(s, slot, sideN, stake)
    if held then return nil, "busy" end
    local bout = Fi.card()[slot]
    if not bout or (sideN ~= 1 and sideN ~= 2) then return nil, "bout" end
    stake = floor(tonumber(stake) or 0)
    if stake < Fi.MIN or stake > Fi.MAX then return nil, "stake" end
    -- (a win must pay more than the stake: none taken that would only come back as it went)
    if Fi.pays(bout, sideN, stake) <= stake then return nil, "stake" end
    if not Cs.take(s, stake) then return nil, "money" end
    local winner, seconds, events = Fi.simulate(bout, true)
    held = { bout = bout, slot = slot, side = sideN, stake = stake, pays = Fi.pays(bout, sideN, stake),
             winner = winner, won = winner == sideN, events = events, seconds = seconds }
    return held
  end
  -- (the held bout paid and counted now, still being fought on screen: the game saving. Collect hands back the
  -- same, and deals the next bout then)
  function Fi.bank(s)
    local r = held
    if not r or r.banked then return 0 end
    r.banked = true
    local paid = r.won and r.pays or 0
    if paid > 0 then Cs.pay(s, paid) end
    r.tickets = Cs.record("fight", r.stake, paid)
    return paid
  end
  function Fi.collect(s)
    local r = held
    if not r then return nil end
    Fi.bank(s)
    held = nil
    if card and card[r.slot] == r.bout then Fi.deal(r.slot) end
    return r.won and r.pays or 0, r.tickets
  end
  function Fi.settle(s) return Fi.collect(s) end

  return Fi
end
