-- Bone Club (once Live Fights): two Pokémon in a ring, in real time, and a bet on one of them (the model is
-- src/casino/fight.lua, Cs.fight: the fighters, the odds, the bout's timeline; this window only shows it). Marowak
-- calls it (src/apps/casino_host.lua: "host.fight.<event>.<n>", a variant for each event, made for the whole bout
-- when it's bet on, each with the face it's said with): where the ring leaves room it sits ringside behind a
-- commentator's desk in a pool of light (hopping at a critical hit, swinging its bone at a knockout), else its face
-- is in a frame at the head of the commentary bar under the ring; the bar has its name on a crimson tab.
--
-- The card: three bouts, each two fighters facing each other (idling sprites, names, types, the IVs' grade as
-- stars, the odds under each), the tale of the tape for the chosen one where there's room (HP, Attack and Speed
-- side by side, each one's attacking type and what it does), the stake's stepper, what it would pay, Bet & Fight.
-- The fight: a ring under spotlights with a crowd behind it, the fighters as big as whole pixels allow, their HP
-- bars and the clock. The timeline is played as it was fought: an attack lunges so that its hit frame lands on
-- the event's time, the other one is knocked back (a spark in the attack's type's colour, the damage popping
-- up, the ring shaking on a critical hit), a nap is the Sleep animation under rising Zs, showing off is Hop, a
-- second wind is Charge and a red ring while it lasts, a slip a stumble. A line under the ring says what's
-- happening. The knockout: the loser tips over, the winner hops, the crowd goes wild, then the result.
-- The glass themes' look (Ck.plate / label / chosen; the Retro themes keep boxes and outlined words): the chosen
-- fighter's half lit, VS and the bout's kind on slanted plates, the odds on a plate of their own (gold for the
-- pick), the tape's bars leaning; in the fight the names on corner-coloured plates over leaning HP bars that
-- flash when hit and drain behind a paler trail, the calls ("Critical hit!", "K.O.!") plates that slam in, the
-- line under the ring a plate its words slide across. W.live(): a bout is on (the head's bulbs race).
--   buttons  the card: Up / Down a bout (then the stake), Left / Right a fighter (the stake's amount), L / R the
--            stake, A or START Bet & Fight, B the lobby; the fight: A or START skips to the last blow;
--            afterwards (once the result shows) A / START / B the card
--   touch    a fighter, the stake's arrows, Bet & Fight; the fight: a tap skips; afterwards a tap, or Next fights
--
--   window(ctx, env) -> win (hosted by src/apps/casino.lua)   env.casino (Cs), env.ck (Ck), env.pmd
-- Hit args: 101..106 a fighter (the bout's place and side), 201.. the controls.

local floor, max, min, sin, cos, abs, pi = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi

-- every sound the window plays, by when it's needed (queued as it opens)
local SOUNDS = {
  { 2, { "SE_EFFECTIVE", "SE_SUPER_EFFECTIVE", "SE_NOT_EFFECTIVE", "SE_M_MEGA_KICK", "SE_M_COMET_PUNCH", "SE_DING_DONG",
         "SE_BALL_BOUNCE_1", "SE_M_DOUBLE_TEAM" } },
  { 3, { "SE_M_YAWN", "SE_BOO", "SE_M_SWAGGER", "SE_PIN", "SE_LEDGE", "SE_M_STAT_INCREASE", "SE_APPLAUSE", "SE_FAINT",
         "SE_M_PAY_DAY" } },
  { 4, { "SE_SELECT", "SE_FAILURE", "SE_BAG_CURSOR" } },
}
local A = { PICK = 100, DOWN = 201, UP = 202, BET = 203, SKIP = 204, AGAIN = 205 }
local HINTS = {
  card = { { "A", "hint.betFight" }, { "+", "hint.fighter" }, { "B", "hint.casino" } },
  fight = { { "A", "hint.skip" } },
  over = { { "A", "hint.ok" } },
}
local TYPE_KEY = {
  [0] = "type.0", [1] = "type.1", [2] = "type.2", [3] = "type.3", [4] = "type.4", [5] = "type.5", [6] = "type.6",
  [7] = "type.7", [8] = "type.8", [10] = "type.10", [11] = "type.11", [12] = "type.12", [13] = "type.13",
  [14] = "type.14", [15] = "type.15", [16] = "type.16", [17] = "type.17",
}
local KIND_KEY = { close = "fight.kind.close", clear = "fight.kind.clear", david = "fight.kind.david" }
-- (Marowak's events: host.fight.<event>; the event kinds it has a line of its own for)
local BONE_ENDS = { -1, 1 }
local MONITOR = { 120, 200, 255 }
local SAY = { nap = true, idle = true, showoff = true, fright = true, wake = true, wind = true, slip = true, crowd = true,
              splash = true, counter = true }
-- (the face it says each with: PMD's portraits)
local FACE = { start = "Shouting", hit = "Determined", crit = "Surprised", super = "Inspired", weak = "Sigh", free = "Happy",
               miss = "Surprised", nap = "Sigh", idle = "Worried", showoff = "Happy", fright = "Worried", wake = "Determined",
               wind = "Inspired", slip = "Pain", crowd = "Joyous", splash = "Sigh", flail = "Stunned", counter = "Surprised",
               ko = "Shouting", upset = "Stunned", time = "Determined", won = "Joyous", lost = "Worried",
               trade = "Shouting" }
-- (the least time a line of the commentary is up before an exchange's next one may take its place)
local READ, TRADE = 1.8, 4
local REASON = { money = "reason.fight.money", busy = "reason.fight.busy", stake = "reason.fight.stake", bout = "reason.fight.bout" }
local EFF_TEXT = { [0.25] = "×0.25", [0.5] = "×0.5", [1] = "×1", [2] = "×2", [4] = "×4" }
local OUT_KIND = { nap = true, idle = true, showoff = true, fright = true }

local CL = {
  pitTop = { 30, 10, 26 }, pitFoot = { 12, 4, 14 }, mat = { 150, 56, 50 }, matHi = { 190, 84, 66 }, matShade = { 40, 10, 16 },
  rope = { 244, 236, 226 }, post = { 60, 54, 70 }, plain = { 150, 146, 160 }, zzz = { 190, 220, 255 },
  crowd = { { 34, 20, 48 }, { 48, 28, 64 }, { 66, 38, 84 } }, fired = { 255, 70, 50 }, sweat = { 120, 200, 255 },
  cornerHi = { { 255, 150, 160 }, { 150, 200, 255 } }, track = { 34, 22, 44 }, hpHi = { 80, 220, 120 }, hpMid = { 252, 204, 60 }, hpLo = { 240, 60, 70 }, light = { 255, 244, 214 },
}
local KIND_C = { close = { 96, 220, 140 }, clear = { 252, 204, 60 }, david = { 255, 110, 90 } }
-- a plate's two tones (its top half, its ground): a bout's kind, the readouts' dark, the calls, the corners
local PL = {
  close = { { 56, 190, 116 }, { 18, 112, 64 } }, clear = { { 232, 166, 36 }, { 158, 100, 8 } },
  david = { { 244, 86, 52 }, { 150, 28, 22 } }, dark = { { 66, 36, 60 }, { 24, 11, 26 } },
  gold = { { 255, 230, 120 }, { 222, 158, 28 } }, grey = { { 132, 126, 152 }, { 72, 66, 92 } },
  green = { { 70, 204, 124 }, { 20, 124, 70 } }, red = { { 250, 78, 78 }, { 164, 18, 40 } },
  corner = { { { 246, 96, 108 }, { 164, 30, 48 } }, { { 104, 168, 255 }, { 30, 84, 190 } } },
}
local HP_PALE = { hi = { 190, 250, 208 }, mid = { 255, 240, 170 }, lo = { 255, 176, 176 } }
local CORNER = { { 236, 70, 86 }, { 80, 150, 255 } }   -- the red corner (the left), the blue (the right)

local HURT_T = 0.32            -- seconds the Hurt animation holds
local WALK_IN = 0.9            -- the fighters walk out to their marks
local KO_HOLD = 0.9            -- the knockout shown this long before the result
local POPS, SPARKS = 8, 4
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Cs, T = env.K, env.casino, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  local C, Fi = Ck.C, Cs.fight
  local RK = Ck.ROCKET
  local F = Fi.F
  local LOOK = Ck.STAGE.fight
  local W = { title = "Bone Club", look = LOOK }
  local function session() return ctx.session or (env.session and env.session()) end
  local function now() return env.now and env.now() or 0 end
  local function G() return K.graphics() end
  local se = Ck.se
  if env.prewarm then
    for _, group in ipairs(SOUNDS) do pcall(env.prewarm, group[2], group[1]) end
  end
  -- (a bout left unsettled by a window that never closed: paid before anything else)
  if Fi.result() then Fi.settle(session()) end
  -- Marowak, calling the bouts
  local Hs = env.casinoHs
  local host = Hs and Hs.new({ key = "marowak", words = "host.fight", name = "host.name.marowak", idle = false })
  local function line(event, ...)
    return host and Hs.pick(host, event, ...) or ""
  end

  -- (st.fx: the two fighters as they're shown, for a test to look at)
  local st = {
    mode = "card", bout = 1, side = 1, focus = "bout", stake = 7, toast = nil,
    res = nil, t0 = 0, ft = 0, at = 1, pre = 1, n = 0, caption = "", capAt = -10,
    endAt = nil, paid = 0, tickets = 0, won = false, shown = false,
  }
  W.state = st
  -- (a line made earlier, up now: the bar's words, Marowak's face and voice)
  local function call(text, face, clock)
    st.caption, st.capAt = text, clock
    if host then Hs.show(host, text, face, 3, 600) end
  end
  -- the motion (numbers only)
  local mv = { lastT = nil, clock = 0, dt = 0, cardAt = nil, tapeAt = -10, pays = nil, hype = 0.15, shake0 = -10, shakeAmp = 0,
               effShown = { 0, 0 }, bell = false, bob = 0, top = 0, left = 0, right = 0, look = nil }
  -- the two fighters as they're shown
  local function newFx()
    return { key = "1", dex = 1, h = 28, w = 24, hpMax = 1, hp = 1, hpT = 1, lag = 1, hitAt = -10, x = 0, head = 0, mid = 0,
             atk0 = -10, atkLen = 0, atkAnim = "Attack", lead = 0, lunge = 1, hurt0 = -10, kb = 1, dodge0 = -10, slip0 = -10,
             charge0 = -10, out = nil, out0 = 0, fired = -10, crowd = -10, ko0 = nil, win0 = nil, lost0 = nil }
  end
  local fx = { newFx(), newFx() }
  st.fx = fx
  local pops, sparks = {}, {}
  for i = 1, POPS do pops[i] = { live = false, text = "", x = 0, y = 0, t0 = 0, c = C.white, size = 5, plate = nil } end
  for i = 1, SPARKS do sparks[i] = { t0 = -10, x = 0, y = 0, c = C.white, big = false } end
  local nextPop, nextSpark = 1, 1

  local numText = K.textCache(function(n) return tostring(n) end)
  local dmgText = K.textCache(function(n) return "-" .. tostring(n) end)
  local oddsText = K.textCache(function(n) return ("×%d.%02d"):format(floor(n / 100), n % 100) end)
  local plusTickets = K.textCache(function(n) return T.f("fight.tickets", n) end)

  local function toast(text, bad)
    st.toast = { text = text, bad = bad, t = now() }
    se(bad and "ui.deny" or "ui.confirm")
  end

  -- ------- the stake: a step the R-Chips held cover, and one a win on the pick pays more than (Fi.least: a
  -- 10-chip win at ×1.05 would only hand the stake back; a favourite that short is 20 chips at least)
  local function stakeNow()
    local chips, top = Cs.money(session()), 0
    for i = 1, #Fi.STAKES do
      if Fi.STAKES[i] <= chips then top = i end
    end
    local bout = st.mode == "card" and Fi.card()[st.bout]
    local low = 1
    if bout then
      local _, i = Fi.least(bout, st.side)
      low = i
    end
    if top < low then return 0 end
    if st.stake > top then st.stake = top end
    if st.stake < low then st.stake = low end
    return Fi.STAKES[st.stake]
  end
  local function step(d)
    local before = stakeNow()
    st.stake = max(1, min(#Fi.STAKES, st.stake + d))
    if stakeNow() ~= before then se("SE_BAG_CURSOR") else se("ui.deny") end
  end

  -- ------- the fight: the timeline made ready, then played
  -- a word or a number popping up over the ring; `plate`: its two tones (a call on a slanted plate)
  local function pop(text, x, y, c, size, plate)
    local p = pops[nextPop]
    nextPop = nextPop % POPS + 1
    -- (inside the ring's frame, under the clock)
    local least = mv.top + (plate and K.lineH(size) * 1.5 + 10 or size + 18)
    if y < least then y = least end
    p.live, p.text, p.x, p.y, p.t0, p.c, p.size, p.plate = true, text, x, y, mv.clock, c, size, plate
  end
  local function spark(x, y, c, big)
    local s = sparks[nextSpark]
    nextSpark = nextSpark % SPARKS + 1
    s.t0, s.x, s.y, s.c, s.big = mv.clock, x, y, c, big
  end

  -- each event's line (made once, here) and how long before it its lunge starts
  local function prepare(res)
    local ev, b = res.events, res.bout
    local n1, n2 = b.f[1].name, b.f[2].name
    local out1, out2, hits = false, false, 0
    for i = 1, #ev do
      local e = ev[i]
      local who, k = e.who, e.kind
      local me, other = who == 1 and n1 or n2, who == 1 and n2 or n1
      local text, ev
      if k == "hit" then
        local free = (who == 1 and out2) or (who == 2 and out1)
        hits = hits + 1
        if e.flail then ev = "flail"
        elseif free then ev = "free"
        elseif e.crit then ev = "crit"
        elseif e.eff > 1 and hits % 3 == 1 then ev = "super"
        elseif e.eff < 1 and hits % 3 == 1 then ev = "weak"
        else ev = "hit" end
        text = line(ev, me)
      elseif k == "miss" then ev, text = "miss", line("miss", other)
      elseif k == "ko" then
        -- (`who` is the one down: the winner the underdog -- the longer odds -- is an upset)
        local o = b.odds
        ev = (o and o[3 - who] > o[who]) and "upset" or "ko"
        text = line(ev, me, other)
      elseif k == "time" then ev, text = "time", line("time", other)
      else
        ev = SAY[k] and k or "hit"
        text = line(ev, me)
      end
      e.face = FACE[ev]
      if OUT_KIND[k] then
        if who == 1 then out1 = true else out2 = true end
      elseif k == "wake" then
        if who == 1 then out1 = false else out2 = false end
      end
      e.text = text
      local key = b.f[who].key
      e.lead = (k == "hit" or k == "miss" or k == "counter") and Ck.hitAt(key, "Attack") or (k == "splash" and 0.2 or 0)
      e.pre = e.t - e.lead
    end
    -- (an exchange quicker than a line can be read -- hits, misses and counters inside READ seconds of the last line
    -- shown -- is one line: the first stays up, and when the other one answered, it's a trade of blows. A critical
    -- hit, a knockout and the story's moments (a nap, the crowd, a slip ...) always have their own)
    -- (a trade line no oftener than every TRADE seconds: between them an exchange keeps its first blow's own line;
    -- a bigger moment landing right after an exchange's line takes its place, that line never seen)
    local lastT, lastE, tradeT = -10, nil, -10
    for i = 1, #ev do
      local e = ev[i]
      local k = e.kind
      local exch = (k == "hit" and not e.crit and not e.flail) or k == "miss" or k == "counter"
      if exch and lastE and lastE.exch and e.t - lastT < READ then
        if lastE.who ~= e.who and not lastE.traded and lastT - tradeT >= TRADE then
          lastE.text, lastE.face, lastE.traded = line("trade", n1, n2), FACE.trade, true
          tradeT = lastT
        end
        e.text = nil
      else
        if not exch and lastE and lastE.exch and e.t - lastT < READ * 0.5 then lastE.text = nil end
        e.exch, e.traded = exch, false
        lastT, lastE = e.t, e
      end
    end
    -- (the last word, once the result is in: the player's pick)
    st.final = line(res.won and "won" or "lost")
    return line("start", n1, n2)
  end

  local function finish()
    local paid, tickets = Fi.collect(session())
    st.paid, st.tickets, st.won = paid or 0, tickets or 0, st.res.won
    st.mode, st.endAt, st.shown = "over", now(), false
    if st.final then call(st.final, FACE[st.won and "won" or "lost"], mv.clock) end
  end

  local function apply(e, quiet)
    local who, k = e.who, e.kind
    local X, Y = fx[who], fx[3 - who]
    fx[1].hpT, fx[2].hpT = e.hp1 / fx[1].hpMax, e.hp2 / fx[2].hpMax
    -- (an event folded into the exchange before it says nothing of its own)
    if e.text then
      if quiet then st.caption = e.text else call(e.text, e.face, mv.clock) end
    end
    if k == "hit" or k == "counter" then
      local side = st.res.bout.side[who]
      if not quiet then
        local c = side.type and F.COLOR[side.type] or C.white
        Y.hurt0, Y.kb, Y.hitAt = e.t, e.flail and 2.4 or (e.crit and 1.7 or 1), mv.clock
        spark(Y.x + (who == 1 and -1 or 1) * Y.w * 0.2, Y.mid, c, e.crit or e.flail)
        pop(dmgText(e.dmg), Y.x, Y.head, e.crit and C.gold or C.white, e.crit and 7 or 5.4)
        mv.hype = max(mv.hype, e.crit and 0.9 or 0.5)
        if e.crit or e.flail then
          mv.shake0, mv.shakeAmp = mv.clock, e.flail and 2.2 or 1.4
          if host then Hs.act(host, "Hop", true) end
          pop(T("fight.pop.crit"), Y.x, Y.head - 9, C.gold, 4.4, PL.gold)
          se("SE_M_MEGA_KICK")
        elseif k == "counter" then
          se("SE_M_COMET_PUNCH")
        elseif e.eff > 1 then
          se("SE_SUPER_EFFECTIVE")
        elseif e.eff < 1 then
          se("SE_NOT_EFFECTIVE")
        else
          se("SE_EFFECTIVE")
        end
        -- (what the type does: said the first two times it lands)
        if k == "hit" and e.eff ~= 1 and not e.flail and mv.effShown[who] < 2 then
          mv.effShown[who] = mv.effShown[who] + 1
          pop(T(e.eff > 1 and "fight.pop.super" or "fight.pop.weak"), Y.x, Y.head - (e.crit and 17.5 or 9), e.eff > 1 and C.green or C.soft, 3.8,
            e.eff > 1 and PL.green or PL.grey)
        end
      end
    elseif k == "miss" then
      if not quiet then
        Y.dodge0 = e.t
        pop(T("fight.pop.miss"), Y.x, Y.head, C.soft, 4.2, PL.grey)
        se("SE_M_DOUBLE_TEAM")
      end
    elseif k == "splash" then
      if not quiet then se("SE_BALL_BOUNCE_1") end
    elseif OUT_KIND[k] then
      X.out, X.out0 = k, e.t
      if not quiet then
        mv.hype = max(mv.hype, 0.6)
        se(k == "nap" and "SE_M_YAWN" or (k == "showoff" and "SE_M_SWAGGER" or "SE_BOO"))
      end
    elseif k == "wake" then
      X.out = nil
      if not quiet then
        pop("!", X.x, X.head - 12, C.gold, 7)
        se("SE_PIN")
      end
    elseif k == "wind" then
      X.fired = e.t + 0.9 + e.dur
      if not quiet then
        X.charge0 = e.t
        mv.hype = max(mv.hype, 0.8)
        se("SE_M_STAT_INCREASE")
      end
    elseif k == "slip" then
      if not quiet then
        X.slip0 = e.t
        se("SE_LEDGE")
      end
    elseif k == "crowd" then
      X.crowd = e.t + e.dur
      if not quiet then
        mv.hype = 1
        se("SE_APPLAUSE")
      end
    elseif k == "ko" or k == "time" then
      -- (who: the loser)
      if k == "ko" then X.ko0 = e.t else X.lost0 = e.t end
      if host and not quiet then Hs.act(host, k == "ko" and "Swing" or "Hop", true) end
      X.out, Y.out = nil, nil
      Y.win0 = e.t
      mv.hype = 1
      for i = 1, POPS do
        if pops[i].plate then pops[i].live = false end   -- (the last call stands alone)
      end
      pop(T(k == "ko" and "fight.pop.ko" or "fight.pop.time"), (fx[1].x + fx[2].x) / 2, min(fx[1].head, fx[2].head) - 12, C.red, 8.6, PL.red)
      if mv.clock - mv.shake0 > 0.36 then mv.shake0, mv.shakeAmp = mv.clock, 1.2 end
      se(k == "ko" and "SE_FAINT" or "SE_DING_DONG")
      finish()
    end
  end

  local function advance(ft)
    local ev, n = st.res.events, st.n
    while st.pre <= n and ev[st.pre].pre <= ft do
      local e = ev[st.pre]
      if e.lead > 0 then
        local f = fx[e.who]
        if e.kind == "splash" then
          f.atkAnim, f.atkLen, f.lunge = "Hop", Ck.animLen(f.key, "Hop"), 0
        else
          f.atkAnim, f.atkLen, f.lunge = "Attack", max(Ck.animLen(f.key, "Attack"), e.lead + 0.2), e.kind == "counter" and 0.5 or 1
        end
        f.atk0, f.lead = e.pre, e.lead
      end
      st.pre = st.pre + 1
    end
    while st.mode == "fight" and st.at <= n and ev[st.at].t <= ft do
      local e = ev[st.at]
      st.at = st.at + 1
      apply(e, false)
    end
  end

  -- to the last blow: everything before it happens at once, unseen
  local function skip()
    if st.mode ~= "fight" then return false end
    local ev, n = st.res.events, st.n
    local target = ev[n].t - 0.4
    if st.ft >= target then return false end
    while st.at <= n and ev[st.at].t < target do
      apply(ev[st.at], true)
      st.at = st.at + 1
    end
    while st.pre <= n and ev[st.pre].t < target do st.pre = st.pre + 1 end
    st.t0, st.ft, mv.bell = now() - target, target, true
    se("ui.click")
    return true
  end

  local function bet()
    if st.mode ~= "card" then return end
    local stake = stakeNow()
    if stake <= 0 then return toast(T("reason.fight.money"), true) end
    local res, why = Fi.bet(session(), st.bout, st.side, stake)
    if not res then return toast(T(REASON[why] or "reason.fight.bout"), true) end
    call(prepare(res), FACE.start, mv.clock)
    st.res, st.mode, st.t0, st.ft, st.at, st.pre, st.n = res, "fight", now(), 0, 1, 1, #res.events
    st.endAt, st.paid, st.tickets, st.won, st.shown = nil, 0, 0, false, false
    for i = 1, 2 do
      local f, who = fx[i], res.bout.f[i]
      local rec = env.pmdData and env.pmdData[who.key]
      f.key, f.dex, f.h, f.w = who.key, who.dex, Ck.spriteH(who.key), rec and rec.anims.Idle and rec.anims.Idle.w or 24
      f.hpMax, f.hp, f.hpT, f.lag, f.hitAt = who.hp, 1, 1, 1, -10
      f.atk0, f.hurt0, f.dodge0, f.slip0, f.charge0, f.fired, f.crowd = -10, -10, -10, -10, -10, -10, -10
      f.out, f.ko0, f.win0, f.lost0 = nil, nil, nil, nil
    end
    for i = 1, POPS do pops[i].live = false end
    mv.hype, mv.shake0, mv.effShown[1], mv.effShown[2], mv.bell = 0.4, -10, 0, 0, false
    se("SE_DING_DONG")
  end

  -- (back to the card: once the result has shown, so a tap meant to skip can't dismiss it unseen)
  local function toCard()
    if st.mode ~= "over" or now() - st.endAt < KO_HOLD + 0.3 then return end
    st.mode, st.res, st.focus = "card", nil, "bout"
    mv.cardAt, mv.pays = nil, nil
    se("ui.click")
  end

  -- ------- input
  function W.input(input, nav)
    if st.mode == "fight" then
      if input:wasPressed("a") or input:wasPressed("start") then skip() end
      return true
    elseif st.mode == "over" then
      if input:wasPressed("a") or input:wasPressed("start") or input:wasPressed("b") then toCard() end
      return true
    end
    if input:wasPressed("b") then return false end
    if nav.up then
      if st.focus == "stake" then st.focus = "bout"
      elseif st.bout > 1 then st.bout, mv.tapeAt = st.bout - 1, mv.clock
      else return true end
      se("ui.move")
    elseif nav.down then
      if st.focus == "stake" then return true end
      if st.bout < 3 then st.bout, mv.tapeAt = st.bout + 1, mv.clock else st.focus = "stake" end
      se("ui.move")
    elseif nav.left or nav.right then
      if st.focus == "stake" then
        step(nav.left and -1 or 1)
      else
        local side = nav.left and 1 or 2
        if side ~= st.side then
          st.side = side
          se("ui.move")
        end
      end
    elseif input:wasPressed("l") then step(-1)
    elseif input:wasPressed("r") then step(1)
    elseif input:wasPressed("a") or input:wasPressed("start") then bet() end
    return true
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if st.mode == "fight" then
      if arg == A.SKIP then skip() end
    elseif st.mode == "over" then
      if arg == A.AGAIN then toCard() end
    elseif arg > A.PICK and arg <= A.PICK + 6 then
      local slot, side = floor((arg - A.PICK - 1) / 2) + 1, (arg - A.PICK - 1) % 2 + 1
      if slot ~= st.bout then mv.tapeAt = mv.clock end
      st.bout, st.side, st.focus = slot, side, "bout"
      se("ui.move")
    elseif arg == A.DOWN then step(-1)
    elseif arg == A.UP then step(1)
    elseif arg == A.BET then bet() end
  end

  function W.hints() return T.list(HINTS[st.mode] or HINTS.card) end
  -- (a bout is on: the head's bulbs race)
  function W.live() return st.mode == "fight" end

  function W.close()
    Fi.settle(session())
    st.res, st.mode = nil, "card"
  end

  -- ------- drawing (no tables made here)

  -- a four-pointed star (two crossed diamonds: a polygon's fill must be convex)
  local function star(cx, cy, r, c, a)
    local g = G()
    local X, Y, R = K.X(cx), K.Y(cy), r * K.sc
    K.col(c, a)
    g.polygon("fill", X, Y - R, X + R * 0.34, Y, X, Y + R, X - R * 0.34, Y)
    g.polygon("fill", X - R, Y, X, Y - R * 0.34, X + R, Y, X, Y + R * 0.34)
  end
  -- a type's pill: its colour, its name where it fits
  local function pill(ty, x, y, w, h, a)
    K.col(ty and F.COLOR[ty] or CL.plain, a)
    K.box("fill", K.R(x, y, w, h), h / 2)
    local name = ty and T(TYPE_KEY[ty] or "fight.scrap") or T("fight.scrap")
    local fs = h * 0.76
    local tw = K.width(name, fs)
    if tw > w - 1.4 then fs = fs * (w - 1.4) / tw end
    -- (a phone draws them bigger than asked: as small as it takes to stay on its one line)
    if K.tall() then
      fs = K.fit(name, h * 0.76, (w - 1.4) * 0.94)
      if K.boldWidth(name, fs) > w then fs = 0 end
    end
    if fs >= 2.2 then K.bold(name, x, y + (h - fs) / 2 - fs * 0.12, fs, C.white, "center", w, a) end
  end
  -- a fighter in `room` units of height, its feet at cx, foot (a picture of the species without its sprite)
  local function drawMon(f, anim, t, cx, foot, room, flip, a)
    local rec = env.pmdData and env.pmdData[f.key]
    local wide = rec and rec.anims.Idle and rec.anims.Idle.w or 24
    local s = max(1, min(3, floor(room * K.sc / max(24, Ck.spriteH(f.key))), floor(room * 1.15 * K.sc / wide)))
    local px = s / K.sc
    Ck.shadow(f.key, cx, foot, px, a)
    if not Ck.sprite(f.key, anim, t, cx, foot, px, flip, a) then
      local id = Cs.speciesOf(f.dex)
      if id and env.monIcon then pcall(env.monIcon, id, cx - room / 2, foot - room, room) end
    end
  end

  -- one side of a bout on the card
  local function drawHalf(bout, side, slot, x, y, w, h, clock, picked)
    local f = bout.f[side]
    local hb = K.R(x + 0.6, y + 0.6, w - 1.2, h - 1.2)
    if picked then
      if K.retro() then
        K.col(C.gold, 0.13)
        K.box("fill", hb, 2.6)
      else
        Ck.chosen(hb, 2.6)
      end
      if st.focus == "bout" then Ck.focus(hb, 2.6) else K.ring(hb, 2.6, C.gold, 0.55, 0.4) end
    end
    -- (a phone: the name across the half's top, the rest under it; two types one over the other)
    local tall = K.tall() and h >= 38
    local hx, hy, hh = x, y, h
    if tall then
      local ns = K.fit(f.name, 5.2, (w - 5) * 0.92)
      K.bold(f.name, x + 2.5, y + 3 + (5.2 - ns) * 0.5, ns, picked and C.goldTop or C.text, side == 1 and "left" or "right", w - 5)
      y, h = y + 7.5, h - 7.5
    end
    local sp = min(h - 5, w * 0.36, 26)
    local sx = side == 1 and x + 2 + sp / 2 or x + w - 2 - sp / 2
    drawMon(f, "Idle", clock + slot * 0.41 + side * 0.23, sx, y + h / 2 + sp / 2 - 0.5, sp, side == 2)
    local tw = w - sp - 7
    local tx = side == 1 and x + sp + 5 or x + 2
    local align = side == 1 and "left" or "right"
    -- (the lines: the name, the types, the grade's stars when there's the height, the odds)
    local stars = h >= 27
    local two = f.t2 and f.t2 ~= f.t1
    local pillH = tall and 5.4 or 4.2
    local stack = tall and two
    local total = (tall and 0 or 5.4) + pillH + (stack and pillH + 0.8 or 0) + (stars and 3.6 or 0) + 7.6
    local gaps = (stars and 3 or 2) - (tall and 1 or 0)
    local gap = min(2.4, (h - 3 - total) / gaps)
    local ly = y + (h - total - gap * gaps) / 2
    -- (drawn in the SemiBold, wider than K.fit measures: room to spare, or the last letter wraps away)
    if not tall then
      local fs = K.fit(f.name, 5, tw * 0.9)
      K.bold(f.name, tx, ly + (5 - fs) * 0.5, fs, picked and C.goldTop or C.text, align, tw)
      ly = ly + 5.4 + gap
    end
    local pw = tall and min(24, tw) or min(19, (tw - 1) / 2)
    if tall then
      local px = side == 1 and tx or tx + tw - pw
      pill(f.t1, px, ly, pw, pillH)
      if two then
        ly = ly + pillH + 0.8
        pill(f.t2, px, ly, pw, pillH)
      end
    elseif side == 1 then
      pill(f.t1, tx, ly, pw, 4.2)
      if two then pill(f.t2, tx + pw + 1, ly, pw, 4.2) end
    else
      -- (the same order as the left one's: the first type first)
      pill(f.t1, two and tx + tw - pw * 2 - 1 or tx + tw - pw, ly, pw, 4.2)
      if two then pill(f.t2, tx + tw - pw, ly, pw, 4.2) end
    end
    ly = ly + pillH + gap
    if stars then
      for i = 1, 5 do
        local cx = side == 1 and tx + 1.8 + (i - 1) * 3.7 or tx + tw - 1.8 - (5 - i) * 3.7
        star(cx, ly + 1.8, 1.7, i <= f.grade and C.gold or C.faint, i <= f.grade and 1 or 0.55)
      end
      ly = ly + 3.6 + gap
    end
    -- the odds, the row's strongest thing: on a plate of their own, gold for the pick
    local odds = oddsText(bout.odds[side])
    if K.retro() then
      K.bold(odds, tx, ly + 0.4, K.fit(odds, 6.4, tw), C.gold, align, tw)
    else
      local oh = 7.4
      local lean = oh * 0.36
      local os = K.fit(odds, 6.2, tw - 4.5 - lean)
      local ow = min(tw, K.width(odds, os) + 4.5 + lean)
      local ox = side == 1 and tx or tx + tw - ow
      local tones = picked and PL.gold or PL.dark
      Ck.plate(K.R(ox, ly, ow, oh), tones[1], tones[2], lean)
      if picked then K.shine(K.R(ox, ly, ow, oh), 2.2, 0.4) end
      K.bold(odds, ox + lean * 0.5 + 2.2, ly + (oh - os * 1.2) / 2, os, picked and C.cardInk or C.gold)
    end
    K.addHit(K.R(hx, hy, w, hh), "win", A.PICK + (slot - 1) * 2 + side)
  end

  local function drawBout(slot, bout, x, y, w, h, clock)
    local chosen = slot == st.bout
    Ck.pane(K.R(x, y, w, h), 3, chosen and 0.17 or 0.07, chosen and 0.5 or 0.24)
    local mid = max(9, min(30, w * 0.19))
    local hw = (w - mid) / 2
    drawHalf(bout, 1, slot, x, y, hw, h, clock, chosen and st.side == 1)
    drawHalf(bout, 2, slot, x + hw + mid, y, hw, h, clock, chosen and st.side == 2)
    -- between them: VS, and the kind of bout it is
    local kc = KIND_C[bout.kind] or C.gold
    local vs = T("fight.vs")
    local kind = T(KIND_KEY[bout.kind] or "fight.kind.close")
    local mx = x + hw + mid / 2
    if K.retro() then
      K.bold(vs, x + hw, y + h / 2 - 5, K.fit(vs, 5, mid), C.text, "center", mid)
      local fs = K.width(kind, 3.2) <= mid - 1.5 and 3.2 or (K.width(kind, 2.8) <= mid - 1.5 and 2.8 or 0)
      if fs > 0 then
        K.text(kind, x + hw - 4, y + h / 2 + 1.6, fs, kc, "center", mid + 8)
      else
        K.col(kc)
        K.box("fill", K.R(mx - 2.2, y + h / 2 + 2.4, 4.4, 1.3), 0.6)
      end
      return
    end
    -- (VS on a plate in the stage's tones; under it the kind on one in its own colour, where its word fits)
    local vh = 6.6
    local vsz = K.fit(vs, 4.4, mid - 5)
    local vw = min(mid - 0.5, K.width(vs, vsz) + 5.5 + vh * 0.36)
    Ck.plate(K.R(mx - vw / 2, y + h / 2 - vh - 1.8, vw, vh), LOOK.plateTop, LOOK.plate)
    K.bold(vs, mx - vw / 2, y + h / 2 - vh - 1.8 + (vh - vsz * 1.2) / 2, vsz, C.white, "center", vw)
    local tones = PL[bout.kind] or PL.clear
    local kh = 4.8
    local ks = 3
    local kw = K.width(kind, ks) + 5 + kh * 0.36
    if kw > mid + 5 then
      ks = 2.6
      kw = K.width(kind, ks) + 5 + kh * 0.36
    end
    if kw <= mid + 5 then
      Ck.label(kind, mx - kw / 2, y + h / 2 - 0.4, kh, tones[1], tones[2], ks)
    else
      Ck.plate(K.R(mx - 4, y + h / 2 + 0.4, 8, 2.6), tones[1], tones[2])
    end
  end

  -- the tale of the tape: a row's two bars from the middle outwards
  -- (the numbers beside the label from the first frame; the bars lean and grow in from the middle)
  local function tapeRow(label, v1, v2, x, y, w, h, e)
    local n1, n2 = numText(floor(v1 + 0.5)), numText(floor(v2 + 0.5))
    local ns = 3.3
    local nw = max(K.width(n1, ns), K.width(n2, ns))
    local lw = w >= 84 and 40 or max(28, min(34, w * 0.4))
    if nw * 2 + 9 > lw then
      ns = ns * (lw - 9) / (nw * 2)
      nw = (lw - 9) / 2
    end
    local bw = (w - lw) / 2
    local most = max(v1, v2, 1)
    local bh = min(3.8, h * 0.5)
    local by = y + (h - bh) / 2
    local lean = bh * 0.5
    local fs = 3.3
    local tw = K.width(label, fs)
    local room = lw - nw * 2 - 5
    if tw > room then fs = fs * room / tw end
    if fs >= 2 then K.text(label, x + bw, y + (h - fs) / 2 - fs * 0.12, fs, C.soft, "center", lw) end
    K.bold(n1, x + bw + 1.8, y + (h - ns) / 2 - ns * 0.12, ns, v1 >= v2 and C.text or C.soft)
    K.bold(n2, x + bw, y + (h - ns) / 2 - ns * 0.12, ns, v2 >= v1 and C.text or C.soft, "right", lw - 1.8)
    K.col(C.well)
    K.slant(K.R(x, by, bw, bh), lean)
    K.slant(K.R(x + bw + lw, by, bw, bh), lean)
    local l1, l2 = max(bh, bw * v1 / most * e), max(bh, bw * v2 / most * e)
    K.col(CORNER[1], v1 >= v2 and 1 or 0.55)
    K.slant(K.R(x + bw - l1, by, l1, bh), lean)
    K.col(CORNER[2], v2 >= v1 and 1 or 0.55)
    K.slant(K.R(x + bw + lw, by, l2, bh), lean)
    K.col(C.white, 0.2)
    K.slant(K.R(x + bw - l1 + lean * 0.6, by, l1 - lean * 0.6, bh * 0.4), lean * 0.4)
    K.slant(K.R(x + bw + lw + lean * 0.6, by, l2 - lean * 0.6, bh * 0.4), lean * 0.4)
  end
  local function drawTape(bout, x, y, w, h, clock)
    Ck.pane(K.R(x, y, w, h), 3, 0.08, 0.26)
    local ix, iw = x + 3, w - 6
    local headH = h >= 38 and 7 or 0
    local namesH = h >= 50 and 7 or 0
    local rh = min(11, (h - 3 - headH - namesH) / 4)
    local top = y + 1.5 + headH + namesH + ((h - 3 - headH - namesH) - rh * 4) / 2
    local e = K.outCubic((clock - mv.tapeAt) / 0.35)
    local a, b, s1, s2 = bout.f[1], bout.f[2], bout.side[1], bout.side[2]
    if K.retro() then
      if headH > 0 then
        local title, kind = T("fight.tape"), T(KIND_KEY[bout.kind] or "fight.kind.close")
        local kw = min(iw * 0.45, K.width(kind, 3.4) + 1)
        K.text(title, ix, y + 2.2, min(3.4, K.fit(title, 3.4, iw - kw - 2)), C.soft)
        K.bold(kind, ix + iw - kw, y + 2.2, min(3.4, K.fit(kind, 3.4, kw)), KIND_C[bout.kind] or C.gold, "right", kw)
      end
      if namesH > 0 then
        local ny = top - namesH + 0.6
        K.bold(a.name, ix, ny, K.fit(a.name, 4.4, iw / 2 - 3), CL.cornerHi[1])
        K.bold(b.name, ix + iw / 2 + 3, ny, K.fit(b.name, 4.4, iw / 2 - 3), CL.cornerHi[2], "right", iw / 2 - 3)
      end
    else
      -- (the heading on a plate in the stage's tones, the bout's kind on one in its colour where both fit; the
      -- two names on plates in their corners' colours)
      if headH > 0 then
        local title, kind = T("fight.tape"), T(KIND_KEY[bout.kind] or "fight.kind.close")
        local hh = 5.2
        local ts = 3.2
        local tw0 = K.width(title, ts) + 5 + hh * 0.36
        if tw0 > iw then
          ts = ts * (iw - 5 - hh * 0.36) / (tw0 - 5 - hh * 0.36)
          tw0 = iw
        end
        Ck.label(title, ix - 0.6, y + 1.5, hh, LOOK.plateTop, LOOK.plate, ts)
        local kw = K.width(kind, 3) + 5 + hh * 0.36
        local tones = PL[bout.kind] or PL.clear
        if tw0 + kw + 2 <= iw + 1.2 then Ck.label(kind, ix + iw + 0.6 - kw, y + 1.5, hh, tones[1], tones[2], 3) end
      end
      if namesH > 0 then
        local nh = 5.6
        local ny = top - namesH + 0.3
        local room = iw / 2 - 2
        local s1n = K.fit(a.name, 3.8, room - 5 - nh * 0.36)
        local s2n = K.fit(b.name, 3.8, room - 5 - nh * 0.36)
        Ck.label(a.name, ix - 0.6, ny, nh, PL.corner[1][1], PL.corner[1][2], s1n)
        Ck.label(b.name, ix + iw + 0.6 - (K.width(b.name, s2n) + 5 + nh * 0.36), ny, nh, PL.corner[2][1], PL.corner[2][2], s2n)
      end
    end
    tapeRow(T("fight.hp"), a.hp, b.hp, ix, top, iw, rh, e)
    tapeRow(T("fight.attack"), s1.power, s2.power, ix, top + rh, iw, rh, e)
    tapeRow(T("fight.speed"), a.spe, b.spe, ix, top + rh * 2, iw, rh, e)
    -- (what each hits with, and what it does)
    local ty = top + rh * 3
    local lw = iw >= 84 and 40 or max(28, min(34, iw * 0.4))
    local bw = (iw - lw) / 2
    local ph = min(K.tall() and 5.4 or 4.4, rh - 1.5)
    local pw = min(K.tall() and 23 or 19, bw * 0.62)
    local label = T("fight.type")
    K.text(label, ix + bw, ty + (rh - 3.3) / 2 - 0.4, min(3.3, K.fit(label, 3.3, lw)), C.soft, "center", lw)
    pill(s1.type, ix + bw - pw, ty + (rh - ph) / 2, pw, ph)
    pill(s2.type, ix + bw + lw, ty + (rh - ph) / 2, pw, ph)
    local e1, e2 = EFF_TEXT[s1.mult] or "", EFF_TEXT[s2.mult] or ""
    local er = bw - pw - 1.5
    K.bold(e1, ix, ty + (rh - 3.6) / 2 - 0.4, min(3.6, K.fit(e1, 3.6, er)), s1.mult > 1 and C.green or (s1.mult < 1 and C.redTop or C.soft), "right", er)
    K.bold(e2, ix + bw + lw + pw + 1.5, ty + (rh - 3.6) / 2 - 0.4, min(3.6, K.fit(e2, 3.6, er)), s2.mult > 1 and C.green or (s2.mult < 1 and C.redTop or C.soft), "left", er)
  end

  -- the stake, what it would pay, the button (28 units tall; more on a phone)
  local function drawControls(bout, x, y, w, h)
    local stake = stakeNow()
    local half = (w - 2) / 2
    local sh = K.tap(10)
    Ck.stepper(K.R(x, y + 5, half, sh), stake, st.focus == "stake", A.DOWN, A.UP, T("fight.stake"))
    local pb = K.R(x + half + 2, y + 5, half, sh)
    Ck.well(pb, 2.4)
    K.text(T("fight.pays"), pb[1], pb[2] - 4.4, 3.2, C.soft, "center", half)
    local pays = stake > 0 and Fi.pays(bout, st.side, stake) or 0
    mv.pays = Ck.roll(mv.pays, pays, mv.dt)
    local shown = floor(mv.pays + 0.5)
    local fs = 5.2
    local mw = Ck.moneyW(shown, fs)
    if mw > half - 3 then fs = fs * (half - 3) / mw end
    Ck.money(shown, pb[1] + half / 2, pb[2] + (sh - fs) / 2 - fs * 0.08, fs, C.gold, "center")
    Ck.button(K.R(x, y + 7 + sh, w, h - 7 - sh), T("fight.go"), "red", false, A.BET, stake <= 0)
  end

  local function drawCard(x, y, w, h, clock, upright)
    local card = Fi.card()
    if not mv.cardAt then mv.cardAt, mv.tapeAt = clock, clock + 0.15 end
    local since = clock - mv.cardAt
    local gap, ctrlH = 2, 7 + K.tap(10) + K.tap(11)
    local chosen = card[st.bout] or card[1]
    if not chosen then return end
    local rx, ry, rw, rh        -- the rows
    local tx, ty, tw, th = 0, 0, 0, 0   -- the tape
    local cx, cy, cw            -- the controls
    if not upright and w >= h * 1.5 then
      rw = floor(w * 0.6)
      rx, ry, rh = x, y, h
      cx, cw, cy = x + rw + gap, w - rw - gap, y + h - ctrlH
      if h - ctrlH - gap >= 26 then tx, ty, tw, th = cx, y, cw, h - ctrlH - gap end
    else
      local rest = h - ctrlH - gap
      rx, ry, rw, rh = x, y, w, rest
      if rest >= 3 * 26 + 2 * gap + gap + 32 then
        th = max(32, min(46, rest - 3 * 36 - 3 * gap))
        rh = rest - gap - th
        tx, ty, tw = x, y + rh + gap, w
      end
      cx, cy, cw = x, y + h - ctrlH, w
    end
    local bh = (rh - gap * 2) / 3
    for i = 1, 3 do
      local bout = card[i]
      if bout then
        local e = K.stagger(since, i - 1, 0.06, 0.3)
        K.rise(e, 5)
        drawBout(i, bout, rx, ry + (i - 1) * (bh + gap), rw, bh, clock)
        K.settle(e)
      end
    end
    if th > 0 then drawTape(chosen, tx, ty, tw, th, clock) end
    drawControls(chosen, cx, cy, cw, ctrlH)
  end

  -- ------- the fight

  -- the stands: rows of heads, bobbing with the noise
  local function drawCrowd(x, y, w, h, hype)
    local g = G()
    local sc = K.sc
    local rows = max(3, min(7, floor(h / 6.5)))
    for r = 1, rows do
      local hr = 1.4 + 1.5 * r / rows
      local spacing = hr * 2.7
      local hy = y + h * (r - 0.4) / rows
      K.col(CL.crowd[math.ceil(r * 3 / rows)])
      local n = floor(w / spacing) + 1
      for i = 0, n do
        local hx = x + (i + (r % 2) * 0.5) * spacing
        local bob = abs(sin(mv.bob + i * 1.7 + r * 2.3)) * (0.25 + hype * 1.7) * (0.6 + ((i * 7 + r * 3) % 5) * 0.1)
        local X, Y = K.X(hx), K.Y(hy - bob)
        g.circle("fill", X, Y, hr * sc)
        g.ellipse("fill", X, Y + hr * 2.1 * sc, hr * 1.45 * sc, hr * 1.7 * sc)
        if hype > 0.55 and (i + r) % 3 == 0 then
          -- (arms up)
          g.setLineWidth(max(1, hr * 0.5 * sc))
          g.line(X - hr * 1.1 * sc, Y + hr * 1.1 * sc, X - hr * 1.6 * sc, Y - hr * 1.1 * sc)
          g.line(X + hr * 1.1 * sc, Y + hr * 1.1 * sc, X + hr * 1.6 * sc, Y - hr * 1.1 * sc)
        end
      end
    end
  end

  -- a fighter's place: its corner, pushed about by the fight (the lunge to its hit, a knock back, a dodge)
  local function place(i, ft, home, reach, lo, hi)
    local f = fx[i]
    local dir = i == 1 and 1 or -1
    local x = home
    local u = ft - f.atk0
    if u >= 0 and u < f.atkLen and f.atkAnim == "Attack" then
      local lead = max(0.05, f.lead)
      local k = u < lead and (u / lead) * (u / lead) or 1 - K.outCubic((u - lead) / 0.28)
      x = x + dir * reach * f.lunge * k
    end
    u = ft - f.hurt0
    if u >= 0 and u < 0.36 then
      local k = 1 - u / 0.36
      x = x - dir * f.kb * 3.2 * k * k
    end
    u = ft - f.dodge0
    if u >= 0 and u < 0.45 then x = x - dir * 5 * sin(pi * u / 0.45) end
    u = ft - f.slip0
    if u >= 0 and u < 0.55 then x = x + dir * 3 * sin(pi * u / 0.55) end
    if f.ko0 then x = x - dir * 5 * K.outCubic((ft - f.ko0) / 0.45) end
    if ft < WALK_IN then x = x - dir * reach * 0.5 * (1 - K.outCubic(ft / WALK_IN)) end
    f.x = max(lo, min(hi, x))
  end

  -- the loser, tipped over about its feet -- a long one dropped flat instead (the kit's sprite can't turn or
  -- squash: drawn here from the same sheet)
  local function drawDown(f, cx, foot, px, flip, a, turn, squash)
    local e = env.pmd and env.pmd(f.key)
    if not e then return false end
    local rec = e.rec
    local name = rec.anims.Hurt and "Hurt" or "Idle"
    local an, q = rec.anims[name], e.quads[name]
    if not an or not q then return false end
    local s = max(1, floor(px * K.sc + 0.5))
    K.col(C.white, a)
    G().draw(e.image, q[an.n], floor(K.X(cx) + 0.5), floor(K.Y(foot) + 0.5), turn, flip and -s or s, s * squash, rec.gx - an.ox, rec.gy - an.oy)
    return true
  end

  local function drawFighter(i, ft, clock, foot, px, room)
    local f = fx[i]
    local g = G()
    local dir = i == 1 and 1 or -1
    local flip = i == 2
    local x, y = f.x, foot
    local top = f.h * px
    f.head, f.mid = foot - top - 3, foot - top * 0.5
    local mine = st.res.side == i
    -- (under it: its shadow, a ring while it's fired up or the crowd's behind it, the player's pick)
    if mine then
      K.col(C.gold, 0.5 + 0.2 * sin(clock * 4))
      g.setLineWidth(max(1, 0.4 * K.sc))
      g.ellipse("line", K.X(x), K.Y(foot), (f.w * px * 0.42 + 2) * K.sc, (f.w * px * 0.15 + 0.8) * K.sc)
    end
    local fired, lifted = f.fired > ft and not f.ko0, f.crowd > ft and not f.ko0
    if fired then
      Ck.glow(x, foot - top * 0.4, top * 0.9, top * 0.9, CL.fired, 0.45 + 0.15 * sin(clock * 9))
      K.col(CL.fired, 0.75)
      g.setLineWidth(max(1, 0.6 * K.sc))
      local k = (clock * 1.6) % 1
      g.ellipse("line", K.X(x), K.Y(foot), (f.w * px * 0.3 + 6 * k) * K.sc, (f.w * px * 0.1 + 2 * k) * K.sc)
      for j = 0, 3 do
        local u = (clock * 1.3 + j * 0.25) % 1
        K.col(j % 2 == 0 and CL.fired or C.gold, 1 - u)
        K.box("fill", K.R(x + sin(j * 2.4 + clock) * f.w * px * 0.4 - 0.4, foot - 1 - u * top * 0.9, 0.9, 1.8), 0)
      end
    end
    if lifted then
      for j = 0, 2 do
        local u = (clock * 0.9 + j / 3) % 1
        star(x + (j - 1) * f.w * px * 0.4, foot - top * (0.3 + 0.8 * u), 1.6, C.gold, sin(pi * u))
      end
    end
    local anim, t, once, a = "Idle", clock + i * 0.37, false, 1
    if f.ko0 then
      local u = min(1, (ft - f.ko0) / 0.45)
      a = 1 - 0.4 * min(1, max(0, (ft - f.ko0 - 0.7) / 0.9))
      local e = K.outCubic(u)
      if f.w > f.h * 1.25 then
        Ck.shadow(f.key, x, foot, px, a)
        if drawDown(f, x, foot, px, flip, a, -dir * e * 0.12, 1 - 0.5 * e) then return end
      else
        Ck.shadow(f.key, x - dir * top * 0.4 * u, foot, px, a)
        if drawDown(f, x, foot - f.w * px * 0.25 * u, px, flip, a, -dir * e * pi * 0.47, 1) then return end
      end
      anim, t, once, y = "Hurt", 1, true, foot + 2 * u
    elseif f.win0 then
      anim, t = "Hop", ft - f.win0
    elseif ft - f.hurt0 < HURT_T then
      anim, t, once = "Hurt", ft - f.hurt0, true
    elseif f.out == "nap" then
      anim, t = "Sleep", ft - f.out0
    elseif f.out == "idle" then
      flip = not flip
    elseif f.out == "showoff" then
      anim, t = "Hop", ft - f.out0
    elseif f.out == "fright" or f.lost0 then
      anim, t, once = "Hurt", 1, true
      if f.out then x = x + sin(clock * 55) * 0.4 end
    elseif ft - f.slip0 < 0.55 then
      anim, t, once = "Hurt", ft - f.slip0, true
      y = y + 1.2 * sin(pi * (ft - f.slip0) / 0.55)
    elseif ft - f.charge0 < 0.9 then
      anim, t = "Charge", ft - f.charge0
    elseif ft - f.atk0 < f.atkLen and ft >= f.atk0 then
      anim, t, once = f.atkAnim, ft - f.atk0, true
    elseif ft < WALK_IN then
      anim, t = "Walk", ft
    end
    if ft - f.dodge0 < 0.45 and ft >= f.dodge0 then y = y - 2.5 * sin(pi * (ft - f.dodge0) / 0.45) end
    if not f.ko0 then Ck.shadow(f.key, x, foot, px, 1) end
    local ok
    if once then ok = Ck.spriteOnce(f.key, anim, t, x, y, px, flip, a)
    else ok = Ck.sprite(f.key, anim, t, x, y, px, flip, a) end
    if not ok then
      local id = Cs.speciesOf(f.dex)
      local size = min(room * 0.7, 30)
      if id and env.monIcon then pcall(env.monIcon, id, x - size / 2, y - size, size) end
      f.head, f.mid = y - size - 3, y - size * 0.5
    end
    -- (over its head: Zs, dots, sparkles, a start)
    if f.out == "nap" then
      for j = 0, 2 do
        local u = ((ft - f.out0) * 0.55 + j / 3) % 1
        -- (each Z grows by the transform, laid out at one size: no font made at every size it passes through)
        local zx, zy = x - dir * (2 + u * 7) - 2, f.head + 3 - u * 10
        local zk = (3 + u * 3.4) / 6.4
        g.push()
        g.translate(K.X(zx), K.Y(zy))
        g.scale(zk, zk)
        g.translate(-K.X(zx), -K.Y(zy))
        K.bold("Z", zx, zy, 6.4, CL.zzz, nil, nil, sin(pi * u))
        g.pop()
      end
    elseif f.out == "idle" then
      for j = 0, 2 do
        local u = ((ft - f.out0) * 1.4 - j * 0.18) % 1.5
        K.col(C.text, u < 1 and 0.9 or 0.25)
        g.circle("fill", K.X(x + (j - 1) * 2.6), K.Y(f.head + 1 - (u < 0.4 and sin(pi * u / 0.4) * 1.2 or 0)), 0.8 * K.sc)
      end
    elseif f.out == "showoff" then
      for j = 0, 3 do
        local u = (clock * 1.1 + j * 0.25) % 1
        star(x + cos(j * 1.7 + 0.6) * (f.w * px * 0.5 + 3), f.mid + sin(j * 2.9) * top * 0.5, 1.2 + 1.4 * sin(pi * u), C.goldTop, sin(pi * u))
      end
    elseif f.out == "fright" then
      K.bold("!", x - 3, f.head - 1, 6, C.redTop, "center", 6)
      K.col(CL.sweat, 0.9)
      local u = (clock * 1.5) % 1
      g.circle("fill", K.X(x + dir * f.w * px * 0.3), K.Y(f.head + 4 + u * 5), 0.8 * K.sc)
    end
    -- (the player's pick: an arrow over it as the bout starts)
    if mine and ft < 3.2 and not f.out then
      K.chevron(x, f.head - 1 + sin(clock * 6) * 0.8, 3.4, C.gold, 2, min(1, (3.2 - ft) * 2))
    end
  end

  local function drawPops(clock)
    for i = 1, SPARKS do
      local s = sparks[i]
      local u = (clock - s.t0) / 0.26
      if u >= 0 and u < 1 then
        local g = G()
        local X, Y = K.X(s.x), K.Y(s.y)
        local r = (s.big and 9 or 6) * K.sc
        Ck.glow(s.x, s.y, r / K.sc, r / K.sc, s.c, 0.7 * (1 - u))
        g.setLineWidth(max(1, (s.big and 0.9 or 0.6) * K.sc * (1 - u)))
        for j = 0, 7 do
          local t = j * pi / 4 + i * 0.4
          local r0, r1 = r * (0.25 + 0.5 * u), r * (0.55 + 0.6 * u) * (j % 2 == 0 and 1 or 0.7)
          K.col(j % 2 == 0 and C.white or s.c, 1 - u * u)
          g.line(X + cos(t) * r0, Y + sin(t) * r0, X + cos(t) * r1, Y + sin(t) * r1)
        end
      end
    end
    for i = 1, POPS do
      local p = pops[i]
      if p.live then
        local age = clock - p.t0
        if age < 0 or age > 1.1 then
          p.live = false
        else
          local a = age > 0.75 and max(0, 1 - (age - 0.75) / 0.35) or 1
          local tones = p.plate
          if tones and not K.retro() then
            -- (a call: its plate slams in, big and from the left, and sits)
            local slam = 1 - K.outCubic(min(1, age / 0.15))
            local size = p.size * (1 + 0.8 * slam)
            local tw = K.width(p.text, size)
            local ph = K.lineH(size) * 1.5
            local lean = ph * 0.36
            local pw = tw + size + lean
            local px = max(mv.left + 1.5, min(mv.right - 1.5 - pw - lean, p.x - pw / 2 - slam * 10))
            local py = p.y - ph - 2.5 * K.outCubic(age / 1.1)
            a = a * min(1, age / 0.05)
            if p.size > 6 then
              K.col(tones[1], 0.5 * a)
              K.slant(K.R(px + pw - lean + 1.4, py, 2 + lean, ph), lean)
              K.slant(K.R(px - 3.4, py, 2 + lean, ph), lean)
            end
            Ck.plate(K.R(px, py, pw, ph), tones[1], tones[2], lean, a)
            K.bold(p.text, px + lean * 0.5 + size * 0.5, py + (ph - size * 1.2) / 2, size, tones == PL.gold and C.cardInk or C.white, nil, nil, a)
          else
            local e = K.outBack(min(1, age / 0.16))
            local size = p.size * (0.6 + 0.4 * e)
            Ck.outlined(p.text, p.x - 40, max(mv.top + 10, p.y - size - (tones and 4 or 0) - 5 * K.outCubic(age / 1.1)), size, p.c, 80, a)
          end
        end
      end
    end
  end

  -- Marowak at his commentary desk behind the ring, the back ropes crossing in front of it: a light cone from the
  -- rig onto him; the desk's top (papers, the monitor's back with its glow on him, his microphone, an ON AIR lamp lit
  -- while he talks) and its front (a gunmetal skirt, a crimson trim, crossed bones and BONE CLUB in amber, a footlight
  -- along its foot) -- base: where the desk stands; ph the ring's post height
  local function bone(x, y, s, c, a)
    -- (a bone: a bar, two knobs at each end)
    local g = G()
    local sc = K.sc
    K.col(c, a)
    g.rectangle("fill", K.X(x - s * 0.5), K.Y(y - s * 0.09), s * sc, s * 0.18 * sc)
    for _, ex in ipairs(BONE_ENDS) do
      g.circle("fill", K.X(x + ex * s * 0.5), K.Y(y - s * 0.11), s * 0.12 * sc)
      g.circle("fill", K.X(x + ex * s * 0.5), K.Y(y + s * 0.11), s * 0.12 * sc)
    end
  end
  -- (fs: the fighters' whole-pixel scale -- he sits behind the ring, so a step smaller than they are, and the desk
  -- fitted to him)
  local function drawDesk(cx, base, ph, rx, clock, fs)
    local g = G()
    local sc = K.sc
    mv.deskX, mv.deskY = cx, base
    local ms = max(1, fs >= 4 and fs - 2 or fs - 1)
    local mpx = ms / sc
    local tall = max(8, Ck.spriteH("marowak")) * mpx
    local phone = K.tall()
    local dw, dh = min(rx * 0.6, max(30, tall * 2.5)), max(phone and 7 or 4.2, min(ph * 0.5, tall * 0.4))
    local x0, top = cx - dw / 2, base - dh
    local talking = Hs.speaking(host)
    -- (the rig's light coming down on him)
    K.col(CL.light, 0.06)
    g.polygon("fill", K.X(cx - dw * 0.12), K.Y(top - tall * 2.2), K.X(cx + dw * 0.12), K.Y(top - tall * 2.2),
      K.X(cx + dw * 0.42), K.Y(top), K.X(cx - dw * 0.42), K.Y(top))
    Ck.glow(cx, top - tall * 0.45, dw * 0.5, tall * 0.9, RK.amber, 0.1)
    -- (the monitor's glow on him, flickering a little)
    local mw, mh = max(4, min(10, tall * 0.5)), max(3, min(6.5, tall * 0.36))
    local mx = x0 + dw * 0.1
    Ck.glow(mx + mw, top - mh * 0.6, mw * 1.6, mh * 1.4, MONITOR, 0.12 + 0.03 * sin(clock * 9))
    -- him: seated, his foot under the desk's top
    Hs.sprite(host, cx, top + dh * 0.32, mpx)
    -- the desk's shadow on the floor behind the ring
    K.col(C.black, 0.4)
    g.ellipse("fill", K.X(cx), K.Y(base + 0.4), dw * 0.58 * sc, 1.6 * sc)
    -- its front: the skirt, the trim, the crossed bones and the name, a footlight
    Ck.chamfer(K.R(x0, top, dw, dh), 1.2, RK.gunmetal, 1, RK.slate, 1)
    K.col(C.black, 0.25)
    g.rectangle("fill", K.X(x0 + 1), K.Y(top + dh * 0.55), (dw - 2) * sc, dh * 0.45 * sc)
    K.col(RK.crimson)
    g.rectangle("fill", K.X(x0), K.Y(top), dw * sc, max(1, 0.9 * sc))
    K.col(C.white, 0.14)
    g.rectangle("fill", K.X(x0 + 0.8), K.Y(top + 0.9), (dw - 1.6) * sc, max(1, 0.28 * sc))
    local word = T("casino.game.fight")
    -- (a phone's desk is narrow for words as big as it draws them: no bones, the name alone)
    local fs = K.fit(word, min(phone and 3.3 or 3.1, dh * 0.48), phone and dw - 4 or dw - 14)
    local ww = K.width(word, fs)
    local bs = phone and -2 or fs * 1.15
    local lx = cx - (ww + bs + 2) / 2
    if not phone then bone(lx + bs / 2, top + dh * 0.55, bs, RK.white, 0.9) end
    K.bold(word, lx + bs + 2, top + dh * 0.55 - fs * 0.62, fs, RK.amber)
    K.col(RK.amber, 0.5)
    g.rectangle("fill", K.X(x0 + 2), K.Y(base - 0.7), (dw - 4) * sc, max(1, 0.35 * sc))
    -- its top: papers at his left, the monitor's back, the microphone at his right, the ON AIR lamp at its end
    K.col(C.white, 0.85)
    g.polygon("fill", K.X(cx - dw * 0.3), K.Y(top - 0.2), K.X(cx - dw * 0.18), K.Y(top - 0.6),
      K.X(cx - dw * 0.16), K.Y(top), K.X(cx - dw * 0.29), K.Y(top + 0.3))
    K.col(RK.obsidian)
    g.rectangle("fill", K.X(mx), K.Y(top - mh), mw * sc, mh * sc)
    K.col(RK.slate)
    g.rectangle("fill", K.X(mx + 0.5), K.Y(top - mh + 0.5), (mw - 1) * sc, max(1, 0.3 * sc))
    g.rectangle("fill", K.X(mx + mw / 2 - 0.5), K.Y(top - 0.9), 1 * sc, 0.9 * sc)
    local mr = max(1, mpx * 0.7)
    local mxx, mtop = cx + dw * 0.16, top - 1 - mr * 3.2
    K.col(RK.amber, 0.95)
    g.rectangle("fill", K.X(mxx - 0.25), K.Y(mtop + mr), max(1, 0.5 * sc), (top - mtop - mr) * sc)
    g.rectangle("fill", K.X(mxx - 1.3), K.Y(top - 0.45), 2.6 * sc, 0.45 * sc)
    K.col(RK.obsidian)
    g.circle("fill", K.X(mxx), K.Y(mtop), mr * sc)
    K.col(RK.slate)
    g.circle("fill", K.X(mxx), K.Y(mtop), mr * 0.72 * sc)
    K.col(C.white, 0.55)
    g.circle("fill", K.X(mxx - mr * 0.3), K.Y(mtop - mr * 0.3), mr * 0.22 * sc)
    -- (the ON AIR lamp: a plate at the desk's right end, its words lit crimson while he talks)
    local air = T("race.onAir")
    local afs = 2.1
    local aw = K.width(air, afs) + 2.6
    local ax0 = x0 + dw - aw - 1
    if ax0 > mxx + mr + 1 then
      K.col(RK.obsidian)
      g.rectangle("fill", K.X(ax0), K.Y(top - 3.4), aw * sc, 3 * sc)
      K.col(talking and RK.crimson or RK.slate, talking and 1 or 0.8)
      g.rectangle("fill", K.X(ax0 + 0.3), K.Y(top - 3.1), (aw - 0.6) * sc, 2.4 * sc)
      K.bold(air, ax0, top - 3.1 + (2.4 - afs * 1.2) / 2, afs, talking and RK.white or RK.ash, "center", aw)
      if talking then Ck.glow(ax0 + aw / 2, top - 1.9, aw * 0.9, 3.5, RK.crimson, 0.3) end
    end
  end

  local function drawArena(ax, ay, w, h, clock, ft)
    local g = G()
    local sc = K.sc
    local clip = K.R(ax, ay, w, h)
    mv.top, mv.left, mv.right = ay, ax, ax + w
    K.grad(clip, 3, CL.pitTop, CL.pitFoot)
    K.ring(clip, 3, C.white, 0.14, 0.3)
    K.scissor(clip)
    -- (a critical hit shakes the ring)
    local x, y = ax, ay
    local su = clock - mv.shake0
    if su >= 0 and su < 0.36 then
      local amp = mv.shakeAmp * (1 - su / 0.36)
      x, y = x + sin(clock * 83) * amp, y + cos(clock * 67) * amp * 0.6
    end
    local cx = x + w / 2
    local ry = min(h * 0.17, w * 0.09)
    local rx = min(w * 0.46, ry * 7.5)
    local my = y + h - ry - max(2.5, h * 0.05)
    local foot = my - ry * 0.05
    local ph = min(h * 0.24, 17)
    local bx1, bx2, by = cx - rx * 0.9, cx + rx * 0.9, my - ry * 0.44
    local fx1, fx2, fy = cx - rx * 0.99, cx + rx * 0.99, my + ry * 0.2
    -- (the stands behind it, up to sixty units of them)
    local standsFoot = by - ph * 0.42
    local standsTop = max(y + 9, standsFoot - 60)
    drawCrowd(ax, standsTop, w, standsFoot - standsTop, mv.hype)
    -- the lights
    K.col(CL.light, 0.05)
    g.polygon("fill", K.X(x + w * 0.16 - 2), K.Y(ay), K.X(x + w * 0.16 + 2), K.Y(ay), K.X(cx + rx * 0.5), K.Y(my), K.X(cx - rx * 0.9), K.Y(my))
    g.polygon("fill", K.X(x + w * 0.84 - 2), K.Y(ay), K.X(x + w * 0.84 + 2), K.Y(ay), K.X(cx + rx * 0.9), K.Y(my), K.X(cx - rx * 0.5), K.Y(my))
    Ck.glow(cx, my, rx * 1.1, ry * 2.4, CL.light, 0.2)
    -- Marowak's commentary desk behind the ring, in the middle: drawn before the mat and the ropes, which cross in
    -- front of it
    if host then
      -- (the fighters' scale, worked out as it is below, so he's drawn smaller than they are)
      local room0 = (my - ry * 0.05) - (y + h * 0.1)
      local tall0 = max(fx[1].h, fx[2].h, 26) + 4
      local s0 = max(1, min(4, floor(room0 * sc / tall0), floor(rx * 1.25 * sc / (min(fx[1].w, 48) + min(fx[2].w, 48)))))
      drawDesk(cx, my - ry * 0.98, ph, rx, clock, s0)
    end
    -- the ring: its mat, the back ropes between their posts
    K.col(CL.matShade, 0.9)
    g.ellipse("fill", K.X(cx), K.Y(my + 1.4), rx * 1.03 * sc, ry * 1.08 * sc)
    K.col(CL.mat)
    g.ellipse("fill", K.X(cx), K.Y(my), rx * sc, ry * sc)
    K.col(CL.matHi, 0.55)
    g.ellipse("fill", K.X(cx), K.Y(my - ry * 0.06), rx * 0.84 * sc, ry * 0.78 * sc)
    K.col(C.gold, 0.45)
    g.setLineWidth(max(1, 0.4 * sc))
    g.ellipse("line", K.X(cx), K.Y(my), rx * 0.6 * sc, ry * 0.56 * sc)
    g.setLineWidth(max(1, 0.45 * sc))
    for j = 1, 3 do
      local k = 0.3 + j * 0.22
      K.col(CL.rope, 0.55)
      g.line(K.X(bx1), K.Y(by - ph * k), K.X(bx2), K.Y(by - ph * k))
      g.line(K.X(bx1), K.Y(by - ph * k), K.X(fx1), K.Y(fy - ph * 1.15 * k))
      g.line(K.X(bx2), K.Y(by - ph * k), K.X(fx2), K.Y(fy - ph * 1.15 * k))
    end
    K.col(CORNER[1])
    K.box("fill", K.R(bx1 - 1, by - ph, 2, ph), 0.8)
    K.col(CORNER[2])
    K.box("fill", K.R(bx2 - 1, by - ph, 2, ph), 0.8)
    -- the fighters: one size for both, in whole pixels
    local room = foot - (y + h * 0.1)
    local tall = max(fx[1].h, fx[2].h, 26) + 4
    -- (a frame wider than 48 is mostly tail: the two of them across about five eighths of the ring)
    local s = max(1, min(4, floor(room * sc / tall), floor(rx * 1.25 * sc / (min(fx[1].w, 48) + min(fx[2].w, 48)))))
    local px = s / sc
    local shift = (fx[1].hp - fx[2].hp) * rx * 0.16
    local h1, h2 = cx - rx * 0.46 + shift, cx + rx * 0.46 + shift
    local reach = max(0, (h2 - h1) - (fx[1].w + fx[2].w) * px * 0.32)
    place(1, ft, h1, reach, cx - rx * 0.86, cx + rx * 0.86)
    place(2, ft, h2, reach, cx - rx * 0.86, cx + rx * 0.86)
    -- (the one being hit behind the one hitting)
    local first = (ft - fx[2].atk0 < fx[2].atkLen and ft >= fx[2].atk0) and 1 or 2
    if fx[1].ko0 then first = 1 elseif fx[2].ko0 then first = 2 end
    drawFighter(first, ft, clock, foot, px, room)
    drawFighter(3 - first, ft, clock, foot, px, room)
    -- the front posts
    K.col(CORNER[1])
    K.box("fill", K.R(fx1 - 1.2, fy - ph * 1.15, 2.4, ph * 1.15), 0.9)
    K.col(CORNER[2])
    K.box("fill", K.R(fx2 - 1.2, fy - ph * 1.15, 2.4, ph * 1.15), 0.9)
    K.col(C.gold)
    K.box("fill", K.R(fx1 - 1.6, fy - ph * 1.15 - 1, 3.2, 1.6), 0.7)
    K.box("fill", K.R(fx2 - 1.6, fy - ph * 1.15 - 1, 3.2, 1.6), 0.7)
    drawPops(clock)
    -- the clock, and the bet in the pick's corner
    local res = st.res
    local left = max(0, min(Fi.LIMIT, math.ceil(Fi.LIMIT - min(ft, res.seconds))))
    local odds = oddsText(res.bout.odds[res.side])
    local ts = 3.8
    local mw, ow = Ck.moneyW(res.stake, ts), K.width(odds, ts)
    if mw + ow + 12 > w / 2 - 11 then
      -- (no room beside the clock: smaller)
      ts = 3.1
      mw, ow = Ck.moneyW(res.stake, ts), K.width(odds, ts)
    end
    local bw = mw + ow + 9.5
    if K.retro() then
      local tb = K.R(ax + w / 2 - 7, ay + 1.5, 14, 7)
      Ck.well(tb, 2.4)
      K.bold(numText(left), tb[1], tb[2] + 1.1, 4.8, left <= 10 and C.redTop or C.text, "center", 14)
      local bb = K.R(res.side == 1 and ax + 2 or ax + w - 2 - bw, ay + 1.5, bw, 7)
      Ck.well(bb, 2.4)
      Ck.chip(bb[1] + 3.6, bb[2] + 3.5, 2.2, res.stake)
      Ck.money(res.stake, bb[1] + 7, bb[2] + 3.5 - ts * 0.5, ts, C.text, "left")
      K.bold(odds, bb[1] + 8 + mw, bb[2] + 3.5 - ts * 0.5, ts, C.gold)
    else
      -- (the clock on a plate, red for the last ten seconds; the bet on one in the pick's corner)
      local tones = left <= 10 and st.mode == "fight" and PL.red or PL.dark
      local tb = K.R(ax + w / 2 - 8, ay + 1.6, 16, 7)
      Ck.plate(tb, tones[1], tones[2], 2.4)
      K.bold(numText(left), tb[1], tb[2] + 1.1, 4.8, C.white, "center", 16)
      local lean = 2.4
      local bb = K.R(res.side == 1 and ax + 2.4 or ax + w - 2.4 - bw - lean, ay + 1.6, bw + lean, 7)
      Ck.plate(bb, PL.dark[1], PL.dark[2], lean)
      Ck.chip(bb[1] + lean / 2 + 3.6, bb[2] + 3.5, 2.2, res.stake)
      Ck.money(res.stake, bb[1] + lean / 2 + 7, bb[2] + 3.5 - ts * 0.5, ts, C.text, "left")
      K.bold(odds, bb[1] + lean / 2 + 8 + mw, bb[2] + 3.5 - ts * 0.5, ts, C.gold)
    end
    K.scissor(st.clip)
  end

  -- the names on plates in their corners' colours over the HP bars (11.5 units tall), as the newer games draw
  -- them: leaning ends, what's left hugging the middle, a flash when hit, a paler trail draining after it; the
  -- player's pick rimmed in gold with a star (the Retro themes: the same in boxes)
  local function drawBars(x, y, w, clock)
    local res = st.res
    local dt = mv.dt
    local mid = 10
    local hw = (w - mid) / 2
    local nh, bh, lean = 5.6, 4.4, 1.8
    local nl = nh * 0.36
    local ih = bh - 1.2
    local il = lean * ih / bh
    local by = y + 7
    for i = 1, 2 do
      local f = fx[i]
      local bx = i == 1 and x or x + hw + mid
      local mine = res.side == i
      local name = res.bout.f[i].name
      local tones = PL.corner[i]
      local extra = mine and 5 or 0
      local fs = K.fit(name, 4.4, hw - 7 - nl - extra)
      local pw = K.width(name, fs) + 5 + nl + extra
      local px = i == 1 and bx or bx + hw - pw
      if mine then
        K.col(C.gold)
        K.slant(K.R(px - 0.7, y - 0.2, pw + 1.4, nh + 1.4), nl)
      end
      Ck.plate(K.R(px, y + 0.5, pw, nh), tones[1], tones[2], nl)
      K.bold(name, px + nl * 0.5 + 2.5, y + 0.5 + (nh - fs * 1.2) / 2, fs, C.white)
      if mine then star(px + pw - nl * 0.5 - 3.4, y + 0.5 + nh / 2, 1.9, C.goldTop) end
      -- the bar: its frame, its track, the trail, what's left
      f.hp = K.approach(f.hp, f.hpT, dt, 14)
      if clock - f.hitAt > 0.4 then f.lag = K.approach(f.lag, f.hpT, dt, 4) end
      if f.lag < f.hp then f.lag = f.hp end
      K.col(C.black, 0.62)
      K.slant(K.R(bx, by, hw, bh), lean)
      K.col(CL.track)
      K.slant(K.R(bx + 0.7, by + 0.6, hw - 1.4, ih), il)
      local full = hw - 1.4
      local lag, len = full * f.lag, full * f.hp
      if f.hpT > 0 and len < 1.6 then len = 1.6 end   -- (still standing: a sliver at least)
      local fill, pale = CL.hpLo, HP_PALE.lo
      if f.hp > 0.5 then fill, pale = CL.hpHi, HP_PALE.hi elseif f.hp > 0.22 then fill, pale = CL.hpMid, HP_PALE.mid end
      if lag > len + 0.3 then
        K.col(pale, 0.92)
        K.slant(K.R(i == 1 and bx + 0.7 + full - lag or bx + 0.7, by + 0.6, lag, ih), il)
      end
      if len > 0.6 then
        local lx = i == 1 and bx + 0.7 + full - len or bx + 0.7
        local lb = K.R(lx, by + 0.6, len, ih)
        K.col(fill)
        K.slant(lb, il)
        K.col(C.white, 0.26)
        K.slant(K.R(lx + il * 0.6, by + 0.6, len - il * 0.6, ih * 0.4), il * 0.4)
        -- (hit: it flashes; full: a light crosses it)
        local u = (clock - f.hitAt) / 0.18
        if u >= 0 and u < 1 then
          K.col(C.white, 0.9 * (1 - u))
          K.slant(lb, il)
        end
        if f.hp >= 0.999 then K.shine(lb, 3.2, 0.3) end
      end
    end
    local vs = T("fight.vs")
    Ck.plate(K.R(x + hw + 1.4, by - 0.3, mid - 2.8, bh + 0.6), PL.dark[1], PL.dark[2], lean)
    K.bold(vs, x + hw, by + (bh - 3.2 * 1.2) / 2, min(3.2, K.fit(vs, 3.2, mid - 4)), C.white, "center", mid)
  end

  -- the commentary under the ring: the panel the Derby's booth talks in (src/apps/casino_host.lua's Hs.bubble), his
  -- name on its tab, his face beside the words; its words smaller when they'd not fit (measured once a line)
  local function drawCaption(x, y, w, h, clock)
    if not host then
      local text = st.caption
      Ck.pane(K.R(x, y, w, h), 2.4, 0.14)
      K.bold(text, x + 3, y + (h - 4.4) / 2, K.fit(text, 4.4, w - 6), C.text, "center", w - 6)
      return
    end
    if Hs.alpha(host) <= 0.01 then return end
    if mv.capText ~= host.text or mv.capW ~= w or mv.capH ~= h then
      local face = h >= 10 and min(12, h - 3) or nil
      local size, bw = 3.9, w
      for try = 1, 3 do
        size = try == 1 and 3.9 or (try == 2 and 3.4 or 3)
        bw = min(w, max(70, K.width(host.text, size) * 1.04 + 9 + (face and face + 2.5 or 0)))
        if Hs.bubbleH(host, bw, size, face) <= h then break end
      end
      mv.capText, mv.capW, mv.capH, mv.capSize, mv.capFace, mv.capBW = host.text, w, h, size, face or false, bw
    end
    -- (centred under the ring, its tail up to him at his desk)
    Hs.bubble(host, K.R(x + (w - mv.capBW) / 2, y, mv.capBW, h), mv.deskX, mv.deskY, mv.capSize, 1, mv.capFace or nil)
  end

  local function drawFight(x, y, w, h, clock, upright)
    local ft = st.ft
    local barsH, capH, gap = 11.5, 12.5, 3
    local ah, ay, by, cy
    if upright then
      -- the ring above; the bars and the line under it
      ah = min(h - barsH - capH - gap * 2, w * (K.tall() and 1.25 or 0.95))
      local spare = h - (ah + barsH + capH + gap * 2)
      capH = capH + min(6, spare * 0.5)
      ay = y + max(0, (h - (ah + barsH + capH + gap * 2)) / 2)
      by, cy = ay + ah + gap, ay + ah + gap + barsH + gap
    else
      ah = h - barsH - capH - gap * 2
      by, ay, cy = y, y + barsH + gap, y + h - capH
    end
    mv.hype = K.approach(mv.hype, st.mode == "over" and 0.9 or 0.15, mv.dt, st.mode == "over" and 3 or 0.7)
    mv.bob = (mv.bob + mv.dt * (2.2 + mv.hype * 5)) % (pi * 200)   -- (the crowd's bobbing: quicker with the noise)
    drawArena(x, ay, w, ah, clock, ft)
    drawBars(x, by, w, clock)
    -- the line: what's happening (afterwards: the way back to the card)
    local cb = K.R(x, cy, w, capH)
    local sinceEnd = st.endAt and now() - st.endAt - KO_HOLD or -1
    if st.mode == "over" and sinceEnd > Ck.RESULT_T - 0.3 then
      Ck.button(cb, T("fight.again"), "gold", true, A.AGAIN)
    else
      drawCaption(x, cy, w, capH, clock)
    end
  end

  function W.draw(body, clock, portrait)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    mv.dt = mv.lastT and max(0, min(0.1, clock - mv.lastT)) or 0
    mv.lastT, mv.clock = clock, clock
    st.clip = body
    local upright = portrait or h > w
    K.themeHold(true)
    if st.mode == "card" then
      drawCard(x, y, w, h, clock, upright)
    else
      st.ft = max(0, now() - st.t0)
      if st.mode == "fight" then
        if not mv.bell and st.ft >= WALK_IN then
          mv.bell = true
          pop(T("fight.pop.go"), (fx[1].x + fx[2].x) / 2, 0, C.gold, 8.6, PL.gold)   -- (as high as a call goes)
        end
        advance(st.ft)
      end
      drawFight(x, y, w, h, clock, upright)
      if st.mode == "fight" then
        K.addHit(body, "win", A.SKIP)
      else
        -- the result, once the knockout has been seen
        local since = now() - st.endAt - KO_HOLD
        if since >= 0 and not st.shown then
          st.shown = true
          if st.won then
            Ck.burst(x + w / 2, y + h / 2, 30)
            se("SE_M_PAY_DAY")
          else
            se("SE_FAILURE")
          end
        end
        Ck.particles(clock, body)
        if Ck.result(body, clock, since, T(st.won and "fight.win" or "fight.lose"), st.paid, st.won and "win" or "lose") and st.tickets > 0 then
          local line = plusTickets(st.tickets)
          Ck.outlined(line, x, y + h / 2 + 15, K.fit(line, 4.6, w - 8), C.gold, w, min(1, since / 0.3))
        end
        K.addHit(body, "win", A.AGAIN)
      end
    end
    K.themeHold(false)
    if st.toast and not K.toast(st.toast, clock, K.R(x, y, w, h), C.red, C.green, K.UI.hud) then st.toast = nil end
  end

  return W
end
