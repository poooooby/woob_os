-- The Cage: R//OCKET.EXE's cashier (the model is src/cage.lua, env.cage; the chips src/casino.lua). A teller's
-- booth -- brass bars round a wicket, a counter with its pass dish, a chip rack, a banker's lamp, a cash drawer, the
-- jar the Cage's cut drops into -- and Persian sitting behind it (the shared host, src/apps/casino_host.lua: its
-- sprite at a whole-pixel size, its line in the speech panel with a face for what was just done), beside four tabs
-- (over them, as a counter strip, when there's no room across):
--   Cash       the two balances as objects (a wad of notes, stacks of chips, both growing with what's held), an
--              amount stepped through STEPS, and a tile for each exchange saying what goes and what comes back
--   Valuables  the Bag's Nuggets, Pearls, Star Pieces ... on a velvet tray, each in its compartment with how many
--              are held and what one fetches (60% of its price); the chosen one under the lamp with a count, the
--              total and Trade
--   Pawn       a Pokémon from the party or a box, appraised on a plinth (A twice: the second says yes); and the
--              ones in the Cage (SELECT between them): six numbered deposit drawers, each with its time left as
--              a bar that reddens, and the chosen one behind bars with its claim ticket, bought back in chips or
--              Pokédollars before its week ends
--   Ledger     every chip that moved, newest first (Cs.ledger), printed on a receipt tape: a mark for each kind,
--              the amounts in a column, and what the tape adds up to
-- What's done is seen: notes go under the bars and chips slide back (a buy), the reverse with the cut dropped in the
-- jar (a cash-out), a valuable or a Poké Ball slid across (a trade, a pawn). All of it from one fixed pool (FLY),
-- under a second, and only a picture: the model has acted before any of it moves, and a press never waits for it.
-- Drawn in R//OCKET.EXE's colours (Ck.ROCKET) on chamfered panels, held in every theme.
--   buttons  L / R a tab; the pad a row, an amount, a box, a way to pay; A does it; SELECT pawn | in the Cage; B back
--   touch    a tab, a row, the arrows, the tiles and buttons, the cashier; the wheel scrolls a list
--
--   window(ctx, env) -> win (hosted by src/apps/casino.lua; env.cage, env.casino, env.gts, env.bx, env.casinoHs)
-- Hit args 6000..6999. Words are made when they change (an action, a list rebuilt, the minute turning), never in a
-- draw; nothing in a draw makes a table or a closure.

local floor, max, min, abs, sin, cos, pi, log = math.floor, math.max, math.min, math.abs, math.sin, math.cos, math.pi, math.log

local TABS = { "cash", "valuables", "pawn", "ledger" }
local TAB_KEY = { "cage.tab.cash", "cage.tab.valuables", "cage.tab.pawn", "cage.tab.ledger" }
local STEPS = { 10, 50, 100, 500, 1000, 5000, 10000 }
local A = { TAB = 6000, DOWN = 6010, UP = 6011, BUY = 6012, SELL = 6013, ALL = 6014, QDOWN = 6020, QUP = 6021,
            TRADE = 6022, SUB = 6030, BPREV = 6033, BNEXT = 6034, PAWN = 6040, BYCHIPS = 6041, BYCASH = 6042,
            CASHIER = 6050, VROW = 6100, PROW = 6200, HROW = 6500, LROW = 6600 }
-- the lists: valuables, the Pokémon to pawn, the ones held, the ledger
local L_VAL, L_PAWN, L_HELD, L_LEDGER = 1, 2, 3, 4
local ROW_H = 12
local REST_T = 1e9       -- the tab's own line stays until something else is said
local SOUNDS = { { 2, { "SE_SELECT", "SE_FAILURE", "SE_SHOP", "SE_SUCCESS" } } }
local HINTS = {
  cash = { { "L R", "hint.tab" }, { "+", "hint.choose" }, { "A", "hint.ok" }, { "B", "hint.back" } },
  valuables = { { "L R", "hint.tab" }, { "^ v", "hint.choose" }, { "< >", "hint.amount" }, { "A", "hint.trade" },
                { "B", "hint.back" } },
  pawn = { { "L R", "hint.tab" }, { "< >", "hint.box" }, { "A", "hint.pawn" }, { "SELECT", "hint.held" },
           { "B", "hint.back" } },
  held = { { "L R", "hint.tab" }, { "< >", "hint.pay" }, { "A", "hint.buyBack" }, { "SELECT", "hint.pawn" },
           { "B", "hint.back" } },
  ledger = { { "L R", "hint.tab" }, { "^ v", "hint.scroll" }, { "B", "hint.back" } },
}
local KIND = { buy = "ledger.buy", cash = "ledger.cash", trade = "ledger.trade", pawn = "ledger.pawn",
               redeem = "ledger.redeem", forfeit = "ledger.forfeit", prize = "ledger.prize" }
-- a ledger entry's tag: its word, its colour, its mark (drawn by `mark`)
local TAG = { buy = "ledger.tag.buy", cash = "ledger.tag.cash", round = "ledger.tag.round", trade = "ledger.tag.trade",
              pawn = "ledger.tag.pawn", redeem = "ledger.tag.redeem", forfeit = "ledger.tag.forfeit", prize = "ledger.tag.prize",
              gift = "ledger.tag.gift", dojo = "ledger.tag.dojo" }
local TAG_C = { buy = { 34, 160, 84 }, cash = { 200, 120, 10 }, round = { 70, 110, 190 }, trade = { 170, 110, 30 },
                pawn = { 190, 26, 48 }, redeem = { 34, 160, 84 }, forfeit = { 96, 102, 120 }, prize = { 150, 90, 220 },
                gift = { 200, 146, 16 }, dojo = { 196, 56, 36 } }
local MARK = { buy = 1, cash = 2, round = 3, trade = 4, pawn = 5, redeem = 6, forfeit = 7, prize = 8, gift = 8, dojo = 1 }
-- a round's mark takes its table's colour
local GAME_C = { slots = { 226, 160, 20 }, roulette = { 214, 50, 70 }, blackjack = { 30, 150, 96 }, holdem = { 60, 120, 230 },
                 race = { 230, 124, 30 }, fight = { 200, 44, 56 } }
-- the cashier's face for what it says
local FACE = { hello = "Happy", cash = "Normal", valuables = "Inspired", noValuables = "Sigh", pawn = "Determined",
               held = "Happy", noHeld = "Normal", ledger = "Normal", bought = "Happy", cashed = "Sigh",
               cashedAll = "Surprised", traded = "Joyous", sure = "Determined", pawned = "Joyous", back = "Happy",
               short = "Angry", no = "Worried", poke = "Surprised", idle = "Normal" }
-- the window's colours past the kit's palette
local P = {
  wallTop = { 70, 20, 36 }, wallFoot = { 18, 8, 14 },
  brassTop = { 255, 222, 132 }, brass = { 216, 164, 62 }, brassFoot = { 128, 82, 22 },
  woodTop = { 94, 54, 30 }, woodFoot = { 40, 22, 14 }, wood2Top = { 128, 78, 42 }, wood2Foot = { 72, 42, 22 },
  velvetTop = { 116, 22, 44 }, velvetFoot = { 44, 8, 18 },
  note = { 86, 180, 120 }, noteDark = { 30, 100, 62 }, noteHi = { 180, 232, 194 },
  paper = { 247, 241, 226 }, paperFoot = { 230, 220, 198 }, ink = { 38, 34, 44 }, inkSoft = { 128, 118, 116 },
  inkGreen = { 14, 124, 64 }, inkRed = { 190, 28, 48 }, marker = { 255, 204, 50 },
  steelTop = { 72, 80, 98 }, steelFoot = { 34, 38, 50 },
  lamp = { 255, 206, 120 }, shade = { 22, 112, 76 }, shadeHi = { 74, 184, 124 },
  ballRed = { 226, 48, 60 }, ballWhite = { 244, 244, 248 },
  ok = { 34, 197, 94 }, shadeTop = { 0, 0, 0, 0.6 }, shadeNone = { 0, 0, 0, 0 },
}
-- the chip rack's columns ; the chips a stack is made of, biggest first (Ck.chip's values)
local RACK = { { 222, 48, 70 }, { 60, 120, 230 }, { 40, 170, 100 }, { 150, 80, 230 }, { 252, 204, 60 } }
local DENOMS = { 5000, 1000, 500, 100, 50, 10, 5, 1 }
-- what moves across the counter: a fixed pool. Kinds, and the places it goes between (ax / ay, set by the draw)
local NFLY = 28
local F_NOTE, F_CHIP, F_ITEM, F_BALL = 1, 2, 3, 4
local P_SLOT, P_WAD, P_STACK, P_JAR, P_SHOW = 1, 2, 3, 4, 5

local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Cs, Cg, T = env.K, env.casino, env.cage, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  if not (Cg and Cs) then return nil end
  -- (the hosts' kit: the Casino's window makes it before any screen; made here for a Cage opened alone)
  local Hs = env.casinoHs
  if not Hs and env.casinoHost then
    local okH, got = pcall(env.casinoHost, env, Ck)
    if okH and type(got) == "table" then
      Hs = got
      env.casinoHs = got
    end
  end
  local host = Hs and Hs.new({ key = "persian", name = "host.name.persian", words = "host.cage", idle = false })
  local C, RK, Bx, Gx = Ck.C, Ck.ROCKET, env.bx, env.gts
  local W = { title = "The Cage", look = Ck.STAGE.cage or Ck.STAGE.lobby }
  local function session() return ctx.session or (env.session and env.session()) end
  local function now() return env.now and env.now() or 0 end
  local se = Ck.se
  if env.prewarm then
    for _, group in ipairs(SOUNDS) do pcall(env.prewarm, group[2], group[1]) end
  end
  local qtyText = K.textCache(function(n) return T.f("cage.have", n) end)
  local numText = K.textCache(function(n) return tostring(n) end)
  local cutText = T.f("cage.cut", floor(Cs.CUT * 100 + 0.5))
  local feeText = (T.has and not T.has("cage.fee")) and "" or T.f("cage.fee", floor(Cs.CUT * 100 + 0.5))

  local st = { tab = 1, focus = 1, col = 1, step = 3, qty = 1, sub = 1, box = 0, armed = false,
               cur = { 1, 1, 1, 1 }, top = { 0, 0, 0, 0 }, tickAt = -1, minute = -1, head = false, heldN = -1,
               boxName = "", heldT = "", lastT = "", body = nil, idleAt = now() + 18,
               -- what the cashier says: the words, the face, since when, whether it's a no; the tab's own line and
               -- the face it rests on (back up when the last thing said has had its time)
               say = { text = "", face = "Normal", t = -10, bad = false, rest = "Normal", restText = false },
               sums = { bought = 0, cashed = 0, tables = 0 } }
  W.state = st
  -- the motion (numbers): the tabs' thumbs, each list's cursor and scroll gliding, the wallets rolling, a picture's
  -- pop, the drawer opening, the cut's tag rising, a place bumped as something lands on it
  local mv = { lastT = false, dt = 0, tab = 1, sub = 1, top = { 0, 0, 0, 0 }, cur = { 1, 1, 1, 1 }, chips = false,
               cash = false, picAt = -10, picOf = false, drawerAt = -10, cutAt = -10, cutYen = 0, fidgetAt = now() + 5,
               hopAt = -10, hopN = 0, dirAt = -10, dir = 0,
               bump = { -10, -10, -10, -10, -10 }, far = { false, false, false, false, false },
               rh = { ROW_H, ROW_H, ROW_H, ROW_H }, mText = false, mW = 0, mFs = 0, mH = 0 }
  local vis = { 5, 5, 5, 5 }
  local vals, cands, held, ledger = {}, {}, {}, {}
  local zoom = 1
  local LISTS = { vals, cands, held, ledger }
  -- the layout, made each frame (numbers): the booth beside the tabs, or over them as a strip
  local L = { side = true, up = false, bx = 0, by = 0, bw = 0, bh = 0, cx = 0, cy = 0, cw = 0, ch = 0 }
  local FL, ax, ay = {}, { 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0 }
  for i = 1, NFLY do FL[i] = { live = false, kind = 1, from = 1, to = 1, t0 = 0, dur = 0.3, v = 0, arc = 0, dx = 0 } end

  -- ------- what the cashier says (from actions only: the words are made there)
  local function say(text, face, bad, hold)
    local s = st.say
    s.text, s.face, s.t, s.bad = text or "", face or "Normal", now(), bad == true
    st.idleAt = s.t + 20 + (floor(s.t * 13) % 9)
    if host then
      Hs.quiet(host)
      Hs.show(host, s.text, s.face, 2, hold)
    end
  end
  local function rest(text, face)
    local s = st.say
    s.rest, s.restText = face or "Normal", text
    if host then host.rest = s.rest end
    say(text, face, false, REST_T)
  end
  -- (the tab's line back once the last thing said has had its time; a shimmy now and then. From the draw: nothing made)
  local function stepHost(t)
    if not host then return end
    local s = st.say
    if s.restText and not Hs.talking(host) then
      s.text, s.face, s.bad = s.restText, s.rest, false
      Hs.show(host, s.restText, s.rest, 2, REST_T)
    end
    if t >= mv.fidgetAt then
      mv.fidgetAt = t + 5 + (floor(t * 7) % 6)
      if t - host.animT > 1.2 then Hs.act(host, "Charge", true) end
    end
  end
  -- (with nothing doing for a while: a remark of its own. From the input, once a frame)
  local function chatter()
    if not host then return end
    local t = now()
    if t < st.idleAt then return end
    st.idleAt = t + 22 + (floor(t * 13) % 9)
    if st.armed or host.text ~= st.say.restText then return end
    local line = Hs.pick(host, "idle")
    if line then Hs.show(host, line, FACE.idle, 2) end
  end

  -- ------- what crosses the counter (from actions: numbers into the pool)
  local function fly(kind, from, to, delay, dur, v, arc)
    for i = 1, NFLY do
      local f = FL[i]
      if not f.live then
        f.live, f.kind, f.from, f.to, f.t0, f.dur, f.v, f.arc = true, kind, from, to, now() + delay, dur, v or 0, arc or 6
        f.dx = ((i * 37) % 7 - 3) * 0.9
        return
      end
    end
  end
  local function shower(kind, from, to, n, delay, v)
    for i = 1, n do fly(kind, from, to, delay + (i - 1) * 0.045, 0.3 + (i % 3) * 0.03, v, 5 + (i % 4) * 2.2) end
  end
  -- (how many go for an amount: two for a little, six for a lot)
  local function several(amount) return max(2, min(6, 1 + floor(log(max(1, amount)) / log(10)))) end
  -- (the cashier pleased: a bounce n sprite pixels high, twice; a big one with a glint each side)
  local function hop(n) mv.hopAt, mv.hopN = now(), n end

  -- ------- the rows (made on change)
  local function clampList(k)
    local n = #LISTS[k]
    st.cur[k] = max(1, min(st.cur[k], max(1, n)))
    st.top[k] = max(0, min(st.top[k], max(0, n - vis[k])))
  end
  local function follow(k)
    local c, v = st.cur[k], vis[k]
    if c > st.top[k] + v then st.top[k] = c - v end
    if c <= st.top[k] then st.top[k] = c - 1 end
    clampList(k)
  end
  local function buildVals()
    local s = session()
    for i = #vals, 1, -1 do vals[i] = nil end
    if s then
      for i, r in ipairs(Cg.valuables(s)) do
        r.haveT = qtyText(r.have)
        vals[i] = r
      end
    end
    clampList(L_VAL)
    local r = vals[st.cur[L_VAL]]
    st.qty = max(1, min(st.qty, r and r.have or 1))
  end
  local function buildCands()
    local s = session()
    for i = #cands, 1, -1 do cands[i] = nil end
    if s and Gx and Bx then
      for _, addr in ipairs(Gx.candidates(s, st.box)) do
        local mon = Bx.get(s, addr)
        if mon then
          local okI, info = pcall(Bx.info, mon, T)
          info = okI and info or nil
          local offer, why = Cg.offer(s, addr)
          cands[#cands + 1] = { addr = addr, mon = mon, name = info and info.name or "?",
                                sp = tonumber(mon.species or mon.speciesId or mon.id) or mon.species,
                                levelT = T.f("boxes.level", tonumber(mon.level) or 1), offer = offer,
                                -- (what buying it back would cost: as Cg.costOf will say once it's pawned)
                                back = offer and math.ceil(offer * (1 + Cg.FEE) - 1e-9) or nil,
                                why = (not offer) and T("reason.cage." .. tostring(why)) or nil }
        end
      end
      local okN, name = pcall(Bx.boxName, s, st.box)
      st.boxName = st.box == 0 and T("boxes.party") or (okN and name) or T.f("cage.box", st.box)
    end
    clampList(L_PAWN)
  end
  local function leftText(sec)
    sec = max(0, sec)
    local d, h, m = floor(sec / 86400), floor(sec % 86400 / 3600), floor(sec % 3600 / 60)
    if d > 0 then return T.f("cage.dh", d, h) end
    if h > 0 then return T.f("cage.hm", h, m) end
    return T.f("cage.m", max(1, m))
  end
  local function buildHeld()
    for i = #held, 1, -1 do held[i] = nil end
    local t = Cg.now()
    for i, p in ipairs(Cg.pawns()) do
      local left = (tonumber(p.due) or t) - t
      held[i] = { p = p, name = p.name or "?", sp = p.sp, mon = p.mon, leftT = leftText(left), soon = left < Cg.WARN,
                  frac = max(0, min(1, left / Cg.HOLD)), cost = Cg.costOf(p), cash = Cg.cashCostOf(p) }
    end
    st.heldN = #held
    st.heldT = T.f("cage.heldN", #held, Cg.SLOTS)
    clampList(L_HELD)
  end
  local function agoText(sec)
    if sec < 60 then return T("ledger.now") end
    if sec < 3600 then return T.f("ledger.m", floor(sec / 60)) end
    if sec < 86400 then return T.f("ledger.h", floor(sec / 3600)) end
    return T.f("ledger.d", floor(sec / 86400))
  end
  local function buildLedger()
    local list = Cs.ledger()
    local t = os.time()
    local sums = st.sums
    sums.bought, sums.cashed, sums.tables = 0, 0, 0
    for i = #ledger, 1, -1 do ledger[i] = nil end
    for i, e in ipairs(list) do
      local title
      if e.kind == "round" then title = T("casino.game." .. tostring(e.game))
      elseif e.kind == "trade" then title = T.f("ledger.trade", e.name or "?", e.n or 1)
      elseif e.kind == "gift" then title = T(e.game == "daily" and "ledger.gift.daily" or "ledger.gift.welcome")
      elseif e.kind == "dojo" then
        title = e.game == "reset" and T.f("ledger.dojo.reset", e.name or "?") or T.f("ledger.dojo.train", e.name or "?", e.n or 0)
      elseif KIND[e.kind] then title = T.f(KIND[e.kind], e.name or "?")
      else title = tostring(e.kind) end
      local tickets, chips = tonumber(e.tickets) or 0, tonumber(e.chips) or 0
      if e.kind == "buy" then sums.bought = sums.bought + chips
      elseif e.kind == "cash" then sums.cashed = sums.cashed - chips
      elseif e.kind == "round" then sums.tables = sums.tables + chips end
      local tag = TAG[e.kind] and T(TAG[e.kind]) or tostring(e.kind)
      ledger[i] = { title = title, whenT = agoText(t - (tonumber(e.t) or t)), chips = chips, yen = tonumber(e.yen) or 0,
                    tag = tag, mark = MARK[e.kind] or 7,
                    tagC = (e.kind == "round" and GAME_C[e.game]) or TAG_C[e.kind] or TAG_C.forfeit,
                    ticketsT = tickets ~= 0 and T.f("ledger.tickets", (tickets > 0 and "+" or "") .. tostring(tickets)) or nil }
    end
    st.lastT = T.f("ledger.stat.last", #list)
    st.head = list[1] or false
    clampList(L_LEDGER)
  end
  -- (once a second: the minute turning, a round or a pawn settled while the Cage is open)
  local function tick()
    local t = now()
    if t < st.tickAt then return end
    st.tickAt = t + 1
    local m = floor(os.time() / 60)
    if m ~= st.minute or (Cs.ledger()[1] or false) ~= st.head or #Cg.pawns() ~= st.heldN then
      st.minute = m
      buildHeld()
      buildLedger()
    end
  end
  -- the tab's own line, and the face it rests on
  local function greet()
    local tab = TABS[st.tab]
    if tab == "cash" then rest(T("cage.say.cash"), FACE.cash)
    elseif tab == "valuables" then
      local any = false
      for _, r in ipairs(vals) do if r.have > 0 then any = true end end
      if any then rest(T("cage.say.valuables"), FACE.valuables) else rest(T("cage.say.noValuables"), FACE.noValuables) end
    elseif tab == "pawn" then
      if st.sub == 1 then rest(T("cage.say.pawn"), FACE.pawn)
      elseif #held > 0 then rest(T("cage.say.held"), FACE.held)
      else rest(T("cage.say.noHeld"), FACE.noHeld) end
    else rest(T("cage.say.ledger"), FACE.ledger) end
  end

  -- ------- actions
  local function fail(why)
    -- (short of money or chips: sharp; anything else it won't do: a look)
    say(T("reason.cage." .. tostring(why)), (why == "money" or why == "chips") and FACE.short or FACE.no, true)
    se("ui.deny")
  end
  local function buy()
    local s = session()
    local n = STEPS[st.step]
    local ok, why = Cg.buy(s, n)
    if not ok then return fail(why) end
    se("ui.money")
    say(T.f("cage.say.bought", n), FACE.bought)
    -- (notes under the bars, chips back)
    local k = several(n)
    shower(F_NOTE, P_WAD, P_SLOT, k, 0, 0)
    shower(F_CHIP, P_SLOT, P_STACK, k, 0.26, n)
    mv.drawerAt = now()
    mv.dirAt, mv.dir = now(), 1
    hop(2)
    buildLedger()
  end
  local function sell(all)
    local s = session()
    local n = all and (s and Cs.money(s) or 0) or STEPS[st.step]
    if n <= 0 then return fail("chips") end
    local ok, yen = Cg.sell(s, n)
    if not ok then return fail(yen) end
    se("ui.money")
    say(T.f("cage.say.cashed", n), all and FACE.cashedAll or FACE.cashed)
    -- (chips in, the cut into the jar, notes back)
    local k = several(n)
    shower(F_CHIP, P_STACK, P_SLOT, k, 0, n)
    fly(F_CHIP, P_SLOT, P_JAR, 0.24, 0.32, n, 7)
    shower(F_NOTE, P_SLOT, P_WAD, k, 0.3, 0)
    mv.drawerAt = now()
    mv.cutAt, mv.cutYen = now() + 0.5, max(0, n * Cs.RATE - (tonumber(yen) or 0))
    mv.dirAt, mv.dir = now(), -1
    buildLedger()
  end
  local function trade()
    local r = vals[st.cur[L_VAL]]
    if not r then return end
    if r.have <= 0 then return fail("gone") end
    local ok, got = Cg.trade(session(), r.id, st.qty)
    if not ok then return fail(got) end
    se("ui.money")
    say(T.f("cage.say.traded", got), FACE.traded)
    -- (the piece slides in, chips come back)
    fly(F_ITEM, P_SHOW, P_SLOT, 0, 0.34, r.id, 9)
    shower(F_CHIP, P_SLOT, P_STACK, several(got), 0.3, r.each)
    hop(5)
    buildVals()
    buildLedger()
  end
  local function pawn()
    local r = cands[st.cur[L_PAWN]]
    if not r then return end
    if not r.offer then
      say(r.why or T("reason.cage.invalid"), FACE.no, true)
      return se("ui.deny")
    end
    -- (the first A asks, the second pawns)
    if st.armed ~= r.mon then
      st.armed = r.mon
      say(T.f("cage.say.sure", r.name), FACE.sure, false, REST_T)
      return se("ui.click")
    end
    st.armed = false
    local ok, chips = Cg.pawn(session(), r.addr)
    if not ok then return fail(chips) end
    se("ui.money")
    say(T.f("cage.say.pawned", r.name), FACE.pawned)
    -- (its Poké Ball across the counter, chips back)
    fly(F_BALL, P_SHOW, P_SLOT, 0, 0.36, 0, 10)
    shower(F_CHIP, P_SLOT, P_STACK, several(chips), 0.3, chips)
    hop(5)
    buildCands()
    buildHeld()
    buildLedger()
  end
  local function buyBack(how)
    local i = st.cur[L_HELD]
    local r = held[i]
    if not r then return end
    local ok, where = Cg.buyBack(session(), i, how)
    if not ok then return fail(where) end
    se("ui.success")
    say(T.f(where == "pc" and "cage.say.backPc" or "cage.say.back", r.name), FACE.back)
    -- (what's owed goes in, the Poké Ball comes back out)
    if how == "cash" then shower(F_NOTE, P_WAD, P_SLOT, several(r.cash), 0, 0)
    else shower(F_CHIP, P_STACK, P_SLOT, several(r.cost), 0, r.cost) end
    fly(F_BALL, P_SLOT, P_SHOW, 0.3, 0.4, 0, 10)
    mv.drawerAt = now()
    hop(2)
    buildHeld()
    buildCands()
    buildLedger()
  end
  local function poke()
    local line = host and Hs.pick(host, "poke")
    if not line then return greet() end
    Hs.quiet(host)
    Hs.show(host, line, FACE.poke, 2)
    Hs.act(host, "Charge", true)
  end

  local function listOf()
    local tab = TABS[st.tab]
    if tab == "valuables" then return L_VAL end
    if tab == "pawn" then return st.sub == 1 and L_PAWN or L_HELD end
    if tab == "ledger" then return L_LEDGER end
    return nil
  end
  local function moveList(k, d)
    local n = #LISTS[k]
    if n == 0 then return end
    local c = max(1, min(n, st.cur[k] + d))
    if c == st.cur[k] then return end
    st.cur[k] = c
    if st.armed then st.armed = false; greet() end
    if k == L_VAL then st.qty = 1 end
    follow(k)
    se("ui.move")
  end
  local function setTab(k)
    k = (k - 1) % #TABS + 1
    if k == st.tab then return end
    st.tab, st.focus, st.col, st.armed = k, 1, 1, false
    local tab = TABS[k]
    if tab == "valuables" then buildVals()
    elseif tab == "pawn" then buildCands(); buildHeld()
    elseif tab == "ledger" then buildLedger() end
    greet()
    se("ui.page")
  end
  local function setSub(k)
    if k == st.sub then return end
    st.sub, st.col, st.armed = k, 1, false
    if k == 1 then buildCands() else buildHeld() end
    greet()
    se("ui.page")
  end
  local function setBox(d)
    local n = Bx and Bx.BOXES or 0
    st.box = (st.box + d) % (n + 1)
    st.cur[L_PAWN], st.top[L_PAWN] = 1, 0
    if st.armed then st.armed = false; greet() end
    buildCands()
    se("ui.move")
  end
  local function step(d)
    local s = max(1, min(#STEPS, st.step + d))
    if s ~= st.step then st.step = s; se("ui.move") end
  end
  local function qty(d)
    local r = vals[st.cur[L_VAL]]
    local q = max(1, min(r and r.have or 1, st.qty + d))
    if q ~= st.qty then st.qty = q; se("ui.move") end
  end

  -- ------- the window's contract
  function W.input(input, nav)
    chatter()
    if input:wasPressed("b") then
      if st.armed then
        st.armed = false
        greet()
        se("ui.back")
        return true
      end
      return false
    end
    if input:wasPressed("l") then setTab(st.tab - 1); return true end
    if input:wasPressed("r") then setTab(st.tab + 1); return true end
    local tab = TABS[st.tab]
    local a = input:wasPressed("a")
    if tab == "cash" then
      if nav.up and st.focus == 2 then st.focus = 1; se("ui.move")
      elseif nav.down and st.focus == 1 then st.focus = 2; se("ui.move")
      elseif nav.left or nav.right then
        local d = nav.left and -1 or 1
        if st.focus == 1 then step(d)
        else
          local c = max(1, min(3, st.col + d))
          if c ~= st.col then st.col = c; se("ui.move") end
        end
      end
      if a then
        if st.focus == 1 or st.col == 1 then buy() elseif st.col == 2 then sell(false) else sell(true) end
      end
    elseif tab == "valuables" then
      if nav.up then moveList(L_VAL, -1) elseif nav.down then moveList(L_VAL, 1)
      elseif nav.left then qty(-1) elseif nav.right then qty(1) end
      if a then trade() end
    elseif tab == "pawn" then
      if input:wasPressed("select") then setSub(st.sub == 1 and 2 or 1); return true end
      local k = st.sub == 1 and L_PAWN or L_HELD
      if nav.up then moveList(k, -1) elseif nav.down then moveList(k, 1)
      elseif nav.left or nav.right then
        local d = nav.left and -1 or 1
        if st.sub == 1 then setBox(d)
        else
          local c = max(1, min(2, st.col + d))
          if c ~= st.col then st.col = c; se("ui.move") end
        end
      end
      if a then
        if st.sub == 1 then pawn() else buyBack(st.col == 2 and "cash" or "chips") end
      end
    elseif tab == "ledger" then
      if nav.up then moveList(L_LEDGER, -1) elseif nav.down then moveList(L_LEDGER, 1) end
    end
    return true
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if arg > A.TAB and arg <= A.TAB + #TABS then return setTab(arg - A.TAB) end
    if arg == A.DOWN then st.focus = 1; return step(-1) end
    if arg == A.UP then st.focus = 1; return step(1) end
    if arg == A.BUY then st.focus, st.col = 2, 1; return buy() end
    if arg == A.SELL then st.focus, st.col = 2, 2; return sell(false) end
    if arg == A.ALL then st.focus, st.col = 2, 3; return sell(true) end
    if arg == A.QDOWN then return qty(-1) end
    if arg == A.QUP then return qty(1) end
    if arg == A.TRADE then return trade() end
    if arg == A.SUB + 1 or arg == A.SUB + 2 then return setSub(arg - A.SUB) end
    if arg == A.BPREV then return setBox(-1) end
    if arg == A.BNEXT then return setBox(1) end
    if arg == A.PAWN then return pawn() end
    if arg == A.BYCHIPS then st.col = 1; return buyBack("chips") end
    if arg == A.BYCASH then st.col = 2; return buyBack("cash") end
    if arg == A.CASHIER then poke(); return se("ui.click") end
    -- (a row: chosen)
    local k, base
    if arg > A.LROW then k, base = L_LEDGER, A.LROW
    elseif arg > A.HROW then k, base = L_HELD, A.HROW
    elseif arg > A.PROW then k, base = L_PAWN, A.PROW
    elseif arg > A.VROW then k, base = L_VAL, A.VROW end
    if k and LISTS[k][arg - base] and st.cur[k] ~= arg - base then
      st.cur[k] = arg - base
      if st.armed then st.armed = false; greet() end
      if k == L_VAL then st.qty = 1 end
      se("ui.move")
    end
  end

  function W.scroll(dy)
    local k = listOf()
    if not k then return end
    st.top[k] = max(0, min(max(0, #LISTS[k] - vis[k]), st.top[k] - dy / mv.rh[k]))
  end

  function W.hints()
    local tab = TABS[st.tab]
    if tab == "pawn" and st.sub == 2 then return T.list(HINTS.held) end
    return T.list(HINTS[tab])
  end

  function W.close() st.armed = false end

  -- ------- drawing (no tables made here)

  local function G() return K.graphics() end
  local function rect(x, y, w, h, c, a, rad)
    K.col(c, a)
    K.box("fill", K.R(x, y, w, h), rad or 0)
  end
  local function disc(cx, cy, r, c, a)
    K.col(c, a)
    G().circle("fill", K.X(cx), K.Y(cy), r * K.sc)
  end
  local function oval(cx, cy, rx, ry, c, a)
    K.col(c, a)
    G().ellipse("fill", K.X(cx), K.Y(cy), rx * K.sc, ry * K.sc)
  end
  -- the scissor narrowed to b, and put back (one deep: K.clip would drop the window's own, K.scissor(b) the host's)
  local sx0, sy0, sw0, sh0
  local function clip(b)
    local g = G()
    sx0, sy0, sw0, sh0 = nil, nil, nil, nil
    if g.getScissor then sx0, sy0, sw0, sh0 = g.getScissor() end
    if g.intersectScissor then g.intersectScissor(K.X(b[1]), K.Y(b[2]), max(0, b[3] * K.sc), max(0, b[4] * K.sc)) end
  end
  local function unclip()
    local g = G()
    if sx0 then g.setScissor(sx0, sy0, sw0, sh0) elseif g.setScissor then g.setScissor() end
  end
  -- a text's size made to fit a width (K.fit never goes under 3.5: the small print here does)
  local function fitS(text, size, w)
    -- (measured again: a phone's small words are lifted, so they don't shrink evenly)
    for _ = 1, 6 do
      local tw = K.width(text, size)
      if tw <= w + 0.05 or tw <= 0 then break end
      size = size * w / tw
    end
    return size
  end
  local function panel(b, a)
    Ck.chamfer(b, 2.4, RK.gunmetal, 0.9 * (a or 1), RK.slate, 0.9 * (a or 1))
  end
  local function caption(text, x, y, w, size, c, align)
    K.text(text, x, y, fitS(text, size or 3.6, w), c or RK.ash, align, align and w or nil)
  end
  -- a track of tabs (n of them), its thumb gliding to `shown`: a dark chamfered well, the thumb in crimson
  local function track(x, y, w, h, n, shown, base, k1, k2, k3, k4)
    local sw = w / n
    Ck.chamfer(K.R(x, y, w, h), 2, RK.obsidian, 0.92, RK.slate, 0.9)
    Ck.chamfer(K.R(x + (shown - 1) * sw + 0.6, y + 0.6, sw - 1.2, h - 1.2), 1.6, RK.crimson, 1)
    rect(x + (shown - 1) * sw + 2.4, y + h - 1.5, sw - 6, 0.5, P.brassTop, 0.85)
    for k = 1, n do
      local label = k == 1 and k1 or k == 2 and k2 or k == 3 and k3 or k4
      local sb = K.R(x + (k - 1) * sw, y, sw, h)
      local fs = K.fit(label, 4.4, sw - 3)
      local ty = y + (h - fs) / 2 - fs * 0.1
      if abs(shown - k) < 0.5 then K.bold(label, sb[1], ty, fs, RK.white, "center", sw)
      else K.text(label, sb[1], ty, fs, RK.ash, "center", sw) end
      K.addHit(sb, "win", base + k)
    end
  end
  -- the chosen row of a list: 1 the tray's (brass), 2 the tape's (a marker's stroke), else the game's colour
  local function chosen(b, style)
    if style == 1 then
      rect(b[1], b[2], b[3], b[4], P.brassTop, 0.2, 1.6)
      K.slash(b, 0.1, 0.07)
      K.ring(b, 1.6, P.brassTop, 0.85, 0.35)
    elseif style == 2 then
      rect(b[1], b[2] + 0.6, b[3], b[4] - 1.2, P.marker, 0.42, 0.8)
    else
      Ck.chosen(b, 1.6, 0.34)
    end
  end
  -- a list's frame: the cursor's band gliding, the rows clipped
  -- (the rows share the height out, so a whole number of them shows: ROW_H each, or a little more)
  -- (a phone: never under a thumb's height)
  local function rowsIn(k, h)
    local least = K.tap(ROW_H)
    local n = max(1, floor((h + (K.tall() and 0 or 2.4)) / least))
    vis[k] = n
    mv.rh[k] = min(least + 3.4, h / n)
    return mv.rh[k]
  end
  local function listStart(k, x, y, w, h, style)
    local rh = rowsIn(k, h)
    st.top[k] = max(0, min(st.top[k], max(0, #LISTS[k] - vis[k])))
    mv.top[k] = K.approach(mv.top[k], st.top[k], mv.dt, 20)
    mv.cur[k] = K.approach(mv.cur[k], st.cur[k], mv.dt, 22)
    clip(K.R(x, y, w, h))
    if #LISTS[k] > 0 and style ~= 3 then
      chosen(K.R(x + 0.5, y + (mv.cur[k] - 1 - mv.top[k]) * rh + 0.3, w - 1, rh - 0.6), style)
    end
    return mv.top[k], rh
  end
  local function listEnd(k, x, y, w, h, dark)
    unclip()
    local total, v = #LISTS[k], vis[k]
    if total <= v then return end
    local bh = max(6, h * v / total)
    local by = y + (h - bh) * (mv.top[k] / max(1, total - v))
    rect(x + w - 0.2, by + 0.5, 1, bh - 1, dark and P.ink or P.brassTop, dark and 0.35 or 0.6, 0.5)
  end
  -- an amount of chips with its sign, right-aligned at x (pos / neg: the two inks)
  local function signed(n, x, y, size, pos, neg)
    if n == 0 then return end
    local c = n > 0 and (pos or RK.green) or (neg or RK.crimson)
    local mw = Ck.money(abs(n), x, y, size, c, "right")
    local sign = n > 0 and "+" or "-"
    K.text(sign, x - mw - K.width(sign, size) - size * 0.3, y, size, c)
  end
  -- an amount's size, made to fit a width
  local function fitMoney(n, size, w)
    local mw = Ck.moneyW(n, size)
    return mw > w and size * w / mw or size
  end
  -- an arrow s long from x, its middle at y
  local function arrow(x, y, s, c, a)
    local g = G()
    K.col(c, a)
    g.setLineWidth(max(1, s * 0.17 * K.sc))
    g.line(K.X(x), K.Y(y), K.X(x + s * 0.7), K.Y(y))
    g.polygon("fill", K.X(x + s), K.Y(y), K.X(x + s * 0.52), K.Y(y - s * 0.36), K.X(x + s * 0.52), K.Y(y + s * 0.36))
  end
  -- a stepper: a well, a brass button at each end, what's chosen in the middle (chips, or a count when `count`)
  local function stepper(b, n, count, focused, down, up)
    Ck.well(b, 2.6)
    if focused then Ck.focus(b, 2.6) end
    local r = min(4.2, b[4] * 0.36, b[3] * 0.11)
    local lx, rx, my = b[1] + r + 1.6, b[1] + b[3] - r - 1.6, b[2] + b[4] / 2
    disc(lx, my + 0.4, r, C.black, 0.35)
    disc(rx, my + 0.4, r, C.black, 0.35)
    disc(lx, my, r, P.brass)
    disc(rx, my, r, P.brass)
    K.chevron(lx - r * 0.08, my, r * 1.1, RK.obsidian, -1)
    K.chevron(rx + r * 0.08, my, r * 1.1, RK.obsidian, 1)
    local fs = min(6.4, b[4] * 0.6)
    local room = b[3] - r * 4 - 5
    if count then
      fs = fitS(qtyText(n), fs, room)
      K.bold(qtyText(n), b[1], b[2] + (b[4] - fs) / 2 - fs * 0.1, fs, RK.white, "center", b[3])
    else
      fs = fitMoney(n, fs, room)
      Ck.money(n, b[1] + b[3] / 2, b[2] + (b[4] - fs) / 2 - fs * 0.08, fs, RK.amber, "center")
    end
    K.addHit(K.R(b[1], b[2], b[3] / 2, b[4]), "win", down)
    K.addHit(K.R(b[1] + b[3] / 2, b[2], b[3] / 2, b[4]), "win", up)
  end
  -- one brass bar down from y, lit on its left
  local function brassBar(x, y, h, bw)
    rect(x + 0.4, y, bw, h, C.black, 0.4)
    K.grad(K.R(x, y, bw, h), 0, P.brass, P.brassFoot)
    rect(x, y, bw * 0.34, h, P.brassTop, 0.9)
  end
  -- a banknote, its middle at cx, cy (tilt 0..1: seen edge-on .. flat)
  local function note(cx, cy, w, h, a, tilt)
    local hh = h * (0.45 + 0.55 * abs(tilt or 1))
    rect(cx - w / 2, cy - hh / 2 + 0.45, w, hh, P.noteDark, a, 0.5)
    rect(cx - w / 2, cy - hh / 2, w, hh - 0.25, P.note, a, 0.5)
    disc(cx, cy - 0.1, min(w, hh) * 0.24, P.noteHi, (a or 1) * 0.9)
  end
  -- a Poké Ball
  local function ball(cx, cy, r, a)
    local g = G()
    local X, Y, R = K.X(cx), K.Y(cy), r * K.sc
    a = a or 1
    K.col(C.black, 0.35 * a)
    g.circle("fill", X, Y + max(1, R * 0.16), R)
    K.col(P.ballWhite, a)
    g.circle("fill", X, Y, R)
    K.col(P.ballRed, a)
    g.arc("fill", X, Y, R, pi, 2 * pi)
    K.col(P.ink, a)
    g.rectangle("fill", X - R, Y - max(1, R * 0.11), R * 2, max(1, R * 0.22))
    g.circle("fill", X, Y, R * 0.36)
    K.col(P.ballWhite, a)
    g.circle("fill", X, Y, R * 0.2)
  end
  -- a wad of notes on the counter, its foot at cx, foot: more of them the more there is
  local function wad(cx, foot, z, amount, t)
    local n = amount <= 0 and 0 or min(7, 1 + floor(log(amount + 1) / log(10) * 1.1))
    z = z * 1.18
    local nw, nh = 15 * z, 8.6 * z
    local since = t - mv.bump[P_WAD]
    local hop = since < 0.25 and sin(since / 0.25 * pi) * 1.3 * z or 0
    oval(cx, foot, nw * 0.56, 1.5 * z, C.black, 0.4)
    if n == 0 then
      K.ring(K.R(cx - nw / 2, foot - nh, nw, nh), 0.8 * z, RK.ash, 0.3, 0.3)
      ax[P_WAD], ay[P_WAD] = cx, foot - nh / 2
      return
    end
    local top = foot - nh - (n - 1) * 0.95 * z - hop
    for i = 0, n - 1 do
      local ny = foot - nh - i * 0.95 * z - hop * (i + 1) / n
      local nx = cx - nw / 2 + ((i * 3) % 2) * 0.5 * z
      rect(nx, ny + 0.9 * z, nw, nh, P.noteDark, 1, 0.8 * z)
      rect(nx, ny, nw, nh, i == n - 1 and P.note or K.mix(P.note, P.noteDark, 0.35), 1, 0.8 * z)
    end
    -- (the top note's print, the paper band round the wad)
    local nx = cx - nw / 2 + (((n - 1) * 3) % 2) * 0.5 * z
    K.ring(K.R(nx + 1 * z, top + 1 * z, nw - 2 * z, nh - 2 * z), 0.5 * z, P.noteHi, 0.7, 0.3)
    disc(nx + nw * 0.24, top + nh / 2, 1.9 * z, P.noteHi, 0.85)
    rect(nx + nw * 0.56, top - 0.2 * z, 3.4 * z, nh + (n - 1) * 0.95 * z + 1.1 * z, P.paper, 1, 0.3)
    rect(nx + nw * 0.56, top - 0.2 * z, 0.5 * z, nh + (n - 1) * 0.95 * z + 1.1 * z, C.white, 0.6)
    ax[P_WAD], ay[P_WAD] = cx, top + nh / 2
  end
  -- the chips held, in up to three stacks at cx, foot: more of them, and richer ones, the more there are
  local function stacks(cx, foot, z, amount, t)
    local r = 4.5 * z
    local since = t - mv.bump[P_STACK]
    local hop = since < 0.25 and sin(since / 0.25 * pi) * 1.3 * z or 0
    if amount <= 0 then
      oval(cx, foot - r * 0.4, r * 1.9, r * 0.7, C.black, 0.3)
      K.col(RK.ash, 0.35)
      G().setLineWidth(max(1, 0.3 * K.sc))
      G().ellipse("line", K.X(cx), K.Y(foot - r * 0.5), r * K.sc, r * 0.8 * K.sc)
      ax[P_STACK], ay[P_STACK] = cx, foot - r
      return
    end
    local n = min(16, 1 + floor(log(amount + 1) / log(2.4)))
    local di = #DENOMS
    for i = 1, #DENOMS do
      if amount >= DENOMS[i] then di = i; break end
    end
    local c1 = floor(n * 0.45 + 0.99)
    local c2 = floor((n - c1) * 0.6 + 0.99)
    local c3 = n - c1 - c2
    local step = r * 0.32
    oval(cx, foot - r * 0.2, r * 2.4, r * 0.8, C.black, 0.35)
    for k = 0, c1 - 1 do Ck.chip(cx - r * 1.08, foot - r * 0.75 - k * step - hop, r, DENOMS[di]) end
    for k = 0, c2 - 1 do Ck.chip(cx + r * 1.08, foot - r * 0.75 - k * step - hop * 0.7, r, DENOMS[min(#DENOMS, di + 1)]) end
    for k = 0, c3 - 1 do Ck.chip(cx, foot - r * 0.2 - k * step - hop * 0.5, r, DENOMS[min(#DENOMS, di + 2)]) end
    ax[P_STACK], ay[P_STACK] = cx - r * 0.5, foot - r * 0.75 - c1 * step
  end

  -- ------- the booth: Persian behind the bars, the counter, the line
  -- the height the line wants in a panel w wide: its lines as the font breaks them (measured when the line or the
  -- room changes, never each frame)
  local function talkH(w, fs, face)
    if not host then return 0 end
    local room = w - 6.5 - (face and face + 2.5 or 0)
    if mv.mText ~= host.text or mv.mW ~= room or mv.mFs ~= fs then
      mv.mText, mv.mW, mv.mFs = host.text, room, fs
      local n, lh = 0, K.lineH(fs) * 1.2
      local f = K.font and K.font(fs * K.textScale() * K.sc)
      if f and f.getWrap then
        local _, lines = f:getWrap(host.text, max(1, room * K.sc))
        n = type(lines) == "table" and #lines or 0
        if f.getHeight then lh = f:getHeight() * (f.getLineHeight and f:getLineHeight() or 1) / K.sc end
      end
      if n < 1 then n = max(1, math.ceil(K.width(host.text, fs) * 1.16 / max(1, room))) end
      mv.mH = n * lh + 5.6
    end
    return face and max(mv.mH, face + 4.4) or mv.mH
  end
  -- the line's panel filling b; a refusal shakes it a moment, its edge crimson
  local function drawTalk(b, tailX, tailY, fs, face)
    if not host then return end
    local s = st.say
    local since = now() - s.t
    local dx = (s.bad and since < 0.3) and sin(since * 70) * (1 - since / 0.3) * 1.1 or 0
    local bb = K.R(b[1] + dx, b[2], b[3], b[4])
    Hs.bubble(host, bb, tailX, tailY, fs, 1, face)
    if s.bad and host.text == s.text then
      Ck.chamfer(bb, 2.2, nil, 1, RK.crimson, 0.9 * Hs.alpha(host))
    end
  end
  -- the jar on the counter the Cage's cut drops into (k: its size); the cut rising out of it as it's kept
  local function jar(jx, cy, t, k)
    local since = t - mv.bump[P_JAR]
    local dx = since < 0.3 and sin(since * 60) * (1 - since / 0.3) * 0.5 or 0
    jx = jx + dx
    rect(jx - 2.5 * k, cy - 5.6 * k, 5 * k, 5.6 * k, C.white, 0.14, 1.1 * k)
    rect(jx - 1.9 * k, cy - 1.2 * k, 3.8 * k, 1 * k, RACK[1], 1, 0.4 * k)
    rect(jx - 1.6 * k, cy - 2.3 * k, 3.6 * k, 1 * k, RACK[3], 1, 0.4 * k)
    rect(jx - 2 * k, cy - 3.4 * k, 3.6 * k, 1 * k, RACK[5], 1, 0.4 * k)
    K.ring(K.R(jx - 2.5 * k, cy - 5.6 * k, 5 * k, 5.6 * k), 1.1 * k, C.white, 0.5, 0.3)
    rect(jx - 1.7 * k, cy - 5.1 * k, 0.6 * k, 4 * k, C.white, 0.35)
    rect(jx - 2.9 * k, cy - 6.3 * k, 5.8 * k, 1 * k, P.brass, 1, 0.4 * k)
    ax[P_JAR], ay[P_JAR] = jx, cy - 6 * k
    local p = (t - mv.cutAt) / 1.4
    if p >= 0 and p < 1 and mv.cutYen > 0 then
      local a = min(1, p * 8) * min(1, (1 - p) * 3)
      local c = K.fade(P.brassTop, a)
      local y = cy - 6 * k - 5.5 - K.outCubic(p) * 4
      local pw = K.width("+", 3.6) + 0.4
      local w = Ck.cashW(mv.cutYen, 3.6) + pw
      local x = max(L.bx + 2, min(jx + w / 2, L.bx + L.bw - 2.5) - w)
      rect(x - 1.6, y - 0.5, w + 3.2, 5.4, RK.obsidian, 0.85 * a, 2.7)
      K.bold("+", x, y, 3.6, c)
      Ck.cash(mv.cutYen, x + pw, y, 3.6, c)
    end
  end
  -- the chip rack: columns of chips seen from the side, in a wooden tray
  local function rack(x, cy, n)
    rect(x - 0.6, cy - 1, n * 3.7 + 0.8, 1, P.wood2Top, 1, 0.3)
    for i = 1, n do
      local c = RACK[(i - 1) % #RACK + 1]
      local cx = x + (i - 1) * 3.7
      for k = 0, 3 + (i * 3) % 4 do
        rect(cx, cy - 2 - k * 1.02, 3.2, 0.95, c, 1, 0.3)
        rect(cx + 1.2, cy - 2 - k * 1.02, 0.8, 0.95, C.white, 0.75)
      end
    end
  end
  -- a banker's lamp standing on the counter at lx
  local function lamp(lx, cy, t, k)
    local g = G()
    Ck.glow(lx, cy - 6 * k, 11 * k, 7.5 * k, P.lamp, 0.46 + 0.04 * sin(t * 2.3))
    rect(lx - 3 * k, cy - 1 * k, 6 * k, 1 * k, P.brass, 1, 0.3)
    rect(lx - 3 * k, cy - 1 * k, 6 * k, 0.35 * k, P.brassTop)
    rect(lx - 0.5 * k, cy - 8.4 * k, 1 * k, 7.5 * k, P.brassFoot)
    rect(lx - 0.5 * k, cy - 8.4 * k, 0.4 * k, 7.5 * k, P.brassTop, 0.8)
    K.col(P.shade)
    g.polygon("fill", K.X(lx - 3.6 * k), K.Y(cy - 12 * k), K.X(lx + 3.6 * k), K.Y(cy - 12 * k), K.X(lx + 6 * k), K.Y(cy - 8.2 * k),
      K.X(lx - 6 * k), K.Y(cy - 8.2 * k))
    K.col(P.shadeHi, 0.85)
    g.polygon("fill", K.X(lx - 3.4 * k), K.Y(cy - 11.7 * k), K.X(lx - 1.6 * k), K.Y(cy - 11.7 * k), K.X(lx - 3.4 * k), K.Y(cy - 8.6 * k),
      K.X(lx - 5.3 * k), K.Y(cy - 8.6 * k))
    rect(lx - 3.6 * k, cy - 12.4 * k, 7.2 * k, 0.6 * k, P.brass)
    rect(lx - 5.6 * k, cy - 8.3 * k, 11.2 * k, 0.6 * k, C.white, 0.92)
  end
  -- the teller's window in a box w x h: the back wall, Persian behind the counter, the bars with their wicket, the
  -- counter's slab and its dish; `full`: under a sign, with the counter's front (the drawer, the cut's plaque)
  local function drawScene(x, y, w, h, full, t, wide)
    local g = G()
    local slabH = 3.2
    local frontH = full and max(11, min(15, h * 0.22)) or 1.6
    local cy = y + h - frontH - slabH
    local top = y + (full and 6.6 or 1.6)
    local oh = cy - top
    local cx = wide and x + wide / 2 or x + w / 2
    local rich = full and w >= 70 and oh >= 30
    local roomy = wide or w >= 70
    -- (the sprite: a whole number of screen pixels to each of its own)
    local px = max(1, floor(oh * 0.66 / 21 * K.sc)) / K.sc
    local wk = min(px * 11.5, wide and wide * 0.36 or w * (w >= 70 and 0.3 or 0.27))
    local lx = wide and cx + wk + 10 or x + w - max(8, min(14.5, w * 0.19))
    -- the recess: the wall, its pinstripes, a dado rail and the dark under it
    rect(x, top - 1.4, w, oh + 1.4, P.wallFoot)
    K.grad(K.R(x + 1, top, w - 2, oh), 0, P.wallTop, P.wallFoot)
    local i = 3.2
    while i < w - 2 do
      rect(x + i, top, 0.35, oh * 0.6, P.brass, 0.08)
      i = i + 4.6
    end
    rect(x + 1, top + oh * 0.6, w - 2, 0.6, P.brassFoot, 0.6)
    rect(x + 1, top + oh * 0.6 + 0.6, w - 2, oh * 0.4 - 0.6, C.black, 0.3)
    K.grad(K.R(x + 1, top, w - 2, oh * 0.3), 0, P.shadeTop, P.shadeNone)
    Ck.glow(lx - 3, cy - 5, w * 0.46, oh * 0.55, P.lamp, 0.22)
    Ck.glow(cx, cy - oh * 0.3, wk * 1.25, oh * 0.5, P.lamp, 0.13)
    if rich then
      -- (the wall: a board of the deposit drawers' keys -- one hangs for each Pokémon held -- and the safe)
      local kx, ky = x + 4.5, top + 4.5
      rect(kx - 1, ky - 1.2, 15.4, 7.4, P.woodFoot, 1, 0.5)
      K.ring(K.R(kx - 1, ky - 1.2, 15.4, 7.4), 0.5, P.brassFoot, 0.8, 0.3)
      for k = 1, Cg.SLOTS do
        local hx = kx + 1.2 + (k - 1) * 2.25
        disc(hx, ky + 0.2, 0.42, P.brass)
        if k <= #held then
          K.col(P.brassTop)
          g.setLineWidth(max(1, 0.3 * K.sc))
          g.circle("line", K.X(hx), K.Y(ky + 1.5), 0.8 * K.sc)
          rect(hx - 0.2, ky + 2.2, 0.4, 2.4, P.brassTop)
          rect(hx, ky + 3.7, 0.8, 0.4, P.brassTop)
        end
      end
      local sx, sy = x + w - 10.5, top + 9.5
      disc(sx + 0.4, sy + 0.6, 5.8, C.black, 0.4)
      disc(sx, sy, 5.8, P.steelTop)
      disc(sx, sy, 4.9, P.steelFoot)
      K.col(RK.ash, 0.8)
      g.setLineWidth(max(1, 0.3 * K.sc))
      g.circle("line", K.X(sx), K.Y(sy), 3.3 * K.sc)
      for k = 0, 2 do
        local an = k * pi / 3 + t * 0.05
        g.line(K.X(sx - cos(an) * 2.6), K.Y(sy - sin(an) * 2.6), K.X(sx + cos(an) * 2.6), K.Y(sy + sin(an) * 2.6))
      end
      disc(sx, sy, 1.1, P.brass)
    end
    if roomy and not wide then rack(x + 4.4, cy, 4) end
    if wide then rack(lx + 9, cy, 5) end
    -- Persian, on the far side of the counter
    clip(K.R(x + 1, top, w - 2, oh + 0.4))
    if host then
      local hq, sq = (t - mv.hopAt) / 0.5, (t - st.say.t) / 0.3
      local lift, sway = 0, 0
      if hq >= 0 and hq < 1 then lift = floor(abs(sin(hq * pi * 2)) * (1 - hq * 0.6) * mv.hopN + 0.5) * px end
      if st.say.bad and sq >= 0 and sq < 1 then sway = (floor(sq * 6) % 2 == 0) and px or -px end
      if not Hs.sprite(host, cx + sway, cy + px - lift, px) then Hs.portrait(host, cx - oh * 0.36, cy - oh * 0.74, oh * 0.72) end
      if hq >= 0 and hq < 1 and mv.hopN >= 4 then
        K.sparkle(cx - px * 11, cy - px * 15, 2.2 * sin(hq * pi), C.white, 0.95, hq * 2)
        K.sparkle(cx + px * 11.5, cy - px * 10, 1.7 * sin(hq * pi), P.brassTop, 0.95, -hq * 2)
      end
    end
    if rich then
      -- (a coin it flips, now and then)
      local ph = (t % 8.3) / 0.85
      if ph < 1 then
        local yy = cy - px * 7 - 4 * ph * (1 - ph) * oh * 0.42
        local wob = abs(cos(ph * pi * 5))
        oval(cx + px * 10, yy, max(0.3, 1.5 * wob), 1.5, C.coinEdge)
        oval(cx + px * 10, yy, max(0.2, 1.05 * wob), 1.05, C.coin)
      end
    end
    unclip()
    lamp(lx, cy, t, (roomy and not wide) and 1 or 0.78)
    -- the bars: down to the counter each side, short over the wicket; the rails, the wicket's posts and lintel
    local n = max(4, floor((w - 2) / 6))
    local gap = (w - 2) / n
    local short = top + oh * 0.17
    for k = 1, n - 1 do
      local bxp = x + 1 + gap * k
      if abs(bxp - cx) < wk + 2.6 then
        if abs(bxp - cx) < wk - 1 then brassBar(bxp - 0.55, top, short - top, 1.1) end
      else
        brassBar(bxp - 0.55, top, oh, 1.1)
      end
    end
    brassBar(cx - wk - 0.75, top, oh, 1.5)
    brassBar(cx + wk - 0.75, top, oh, 1.5)
    K.grad(K.R(x + 1, top + oh * 0.52, cx - wk - x - 1, 1), 0, P.brassTop, P.brassFoot)
    K.grad(K.R(cx + wk, top + oh * 0.52, x + w - 1 - cx - wk, 1), 0, P.brassTop, P.brassFoot)
    K.grad(K.R(cx - wk - 0.75, short - 0.7, wk * 2 + 1.5, 1.5), 0.4, P.brassTop, P.brassFoot)
    disc(cx - wk, short, 1.25, P.brassTop)
    disc(cx + wk, short, 1.25, P.brassTop)
    K.grad(K.R(x, top - 1.6, w, 1.9), 0, P.brassTop, P.brassFoot)
    K.grad(K.R(x, top - 1.6, 1.3, oh + 1.6), 0, P.brass, P.brassFoot)
    K.grad(K.R(x + w - 1.3, top - 1.6, 1.3, oh + 1.6), 0, P.brass, P.brassFoot)
    -- the counter's slab, the dish things are passed in (lit a moment as something lands)
    rect(x - 1, cy + slabH, w + 2, 1, C.black, 0.4)
    K.grad(K.R(x - 1, cy, w + 2, slabH), 0.6, P.brassTop, P.brassFoot)
    rect(x - 1, cy, w + 2, 0.45, C.white, 0.5)
    oval(cx, cy + slabH * 0.5, wk * 0.78, slabH * 0.42, P.brassFoot)
    oval(cx, cy + slabH * 0.56, wk * 0.72, slabH * 0.32, RK.obsidian, 0.9)
    local since = t - mv.bump[P_SLOT]
    if since < 0.3 then oval(cx, cy + slabH * 0.56, wk * 0.72, slabH * 0.32, P.lamp, 0.8 * (1 - since / 0.3)) end
    ax[P_SLOT], ay[P_SLOT] = cx, cy + slabH * 0.4
    jar((roomy and not wide) and x + w - 5.2 or x + 6, cy, t, 1)
    if full then
      -- the counter's front: the cash drawer (open a moment when money moves), the cut on a plaque
      local fy = cy + slabH
      K.grad(K.R(x, fy, w, frontH), 0, P.woodTop, P.woodFoot)
      rect(x, fy, w, 0.9, C.black, 0.4)
      local dw, dh = min(36, w * 0.46), frontH - 5.4
      local dx0, dy0 = x + 4, fy + 2.6
      local q = (t - mv.drawerAt) / 0.8
      local o = 0
      if q >= 0 and q < 1 then o = q < 0.18 and K.outCubic(q / 0.18) or (q < 0.6 and 1 or 1 - K.inOut((q - 0.6) / 0.4)) end
      rect(dx0, dy0, dw, dh, RK.obsidian, 0.95, 0.5)
      if o > 0.02 then
        local nwid = (dw - 2.4) / 4
        for k = 0, 3 do rect(dx0 + 1.2 + k * nwid + 0.4, dy0 + 0.5, nwid - 0.8, o * 2.4, P.note, 1, 0.3) end
      end
      local fyy = dy0 + o * 2.7
      K.grad(K.R(dx0, fyy, dw, dh), 0.5, P.wood2Top, P.wood2Foot)
      K.ring(K.R(dx0, fyy, dw, dh), 0.5, P.brassFoot, 0.9, 0.3)
      rect(dx0 + dw / 2 - 4, fyy + dh / 2 - 0.7, 8, 1.4, P.brass, 1, 0.7)
      rect(dx0 + dw / 2 - 3.4, fyy + dh / 2 - 0.5, 6.8, 0.4, P.brassTop, 0.9)
      disc(dx0 + dw - 3, fyy + dh / 2, 0.8, RK.obsidian)
      local pw = feeText ~= "" and min(w - dw - 9, K.width(feeText, 2.8) + 5) or 0
      if pw > 11 then
        local pb = K.R(x + w - pw - 3.4, fy + (frontH - 5) / 2, pw, 5)
        Ck.chamfer(pb, 1.2, RK.obsidian, 0.9, P.brass, 0.9)
        local fs = fitS(feeText, 2.8, pw - 3)
        K.bold(feeText, pb[1], pb[2] + (5 - fs * 1.25) / 2, fs, P.brassTop, "center", pw)
      end
      rect(x - 1, fy + frontH - 1.2, w + 2, 1.2, C.black, 0.45)
      rect(x - 1.6, fy + frontH, w + 3.2, 1.3, P.woodFoot)
      rect(x - 1.6, fy + frontH, w + 3.2, 0.4, P.brassFoot, 0.8)
      -- the sign over the window
      local word = T("cage.cashier")
      local sw = min(w - 8, K.width(word, 3.1) + 9)
      Ck.chamfer(K.R(cx - sw / 2, y, sw, 5.3), 1.4, RK.crimson, 1, P.brassTop, 0.9)
      K.bold(word, cx - sw / 2, y + 0.85, fitS(word, 3.1, sw - 3), RK.white, "center", sw)
    else
      rect(x - 1, cy + slabH, w + 2, frontH, P.woodFoot)
    end
  end
  local function drawBooth(t)
    local x, y, w, h = L.bx, L.by, L.bw, L.bh
    local fs = 3.5
    if L.side then
      -- beside the tabs: the window, and the line under its counter
      local room = 22
      drawScene(x, y, w, h - room - 3, true, t)
      if host then
        local face = 12
        if w < 70 then fs = 3.3 end
        local bh = max(face + 4.4, min(room + 9, talkH(w, fs, face)))
        drawTalk(K.R(x, y + h - bh, w, bh), nil, nil, fs, face)
      end
    elseif h >= 40 then
      -- a strip over the tabs with room for the window: the line beside it, on the same counter
      local sw = min(66, floor(w * 0.4))
      drawScene(x, y, w, h, false, t, sw)
      if host then
        local bw = w - sw - 5.5
        local face = 13
        local room = h - 24
        local bh = talkH(bw, fs, face)
        if bh > room then
          fs = 3.1
          bh = talkH(bw, fs, face)
        end
        bh = max(face + 4.4, min(room, bh))
        drawTalk(K.R(x + sw + 3.5, y + 4.6, bw, bh), x + sw - 4, y + 4.6 + bh * 0.5, fs, face)
      end
    else
      -- the counter as a strip: the line with the cashier's face in it, a wicket at the counter's end
      local slab = 2.6
      local cy = y + h - slab - 1.2
      local ww = max(18, min(26, w * 0.2))
      local wx = x + w - ww
      local oh = cy - y - 1
      rect(wx, y + 1, ww, oh, P.wallFoot)
      K.grad(K.R(wx + 1, y + 2, ww - 2, oh - 1), 0, P.wallTop, P.wallFoot)
      Ck.glow(wx + ww / 2, cy - 3, ww * 0.6, oh * 0.6, P.lamp, 0.3)
      rack(wx + ww * 0.52, cy, 2)
      for k = 1, 3 do brassBar(wx + ww * k / 4 - 0.5, y + 1, k == 2 and oh * 0.3 or oh, 1) end
      K.grad(K.R(wx, y + 0.4, ww, 1.6), 0, P.brassTop, P.brassFoot)
      K.grad(K.R(wx, y + 0.4, 1.1, oh + 0.6), 0, P.brass, P.brassFoot)
      K.grad(K.R(wx + ww - 1.1, y + 0.4, 1.1, oh + 0.6), 0, P.brass, P.brassFoot)
      K.grad(K.R(x - 1, cy, w + 2, slab), 0.5, P.brassTop, P.brassFoot)
      rect(x - 1, cy, w + 2, 0.4, C.white, 0.5)
      rect(x - 1, cy + slab, w + 2, 1.2, P.woodFoot)
      oval(wx + ww / 2, cy + slab * 0.5, ww * 0.3, slab * 0.32, RK.obsidian, 0.82)
      local since = t - mv.bump[P_SLOT]
      if since < 0.3 then oval(wx + ww / 2, cy + slab * 0.5, ww * 0.3, slab * 0.32, P.lamp, 0.8 * (1 - since / 0.3)) end
      ax[P_SLOT], ay[P_SLOT] = wx + ww / 2, cy + slab * 0.4
      jar(wx + ww * 0.27, cy, t, 0.8)
      if host then
        local bw = w - ww - 3
        local room = cy - y - 3.2
        local face = min(14, room - 4.6)
        fs = 3.4
        if talkH(bw, fs, face) > room then fs = 3 end
        drawTalk(K.R(x, y + 2.6, bw, room), nil, nil, fs, face)
      end
    end
    K.addHit(K.R(x, y, w, h), "win", A.CASHIER)
  end

  -- ------- what crosses the counter, drawn over everything (and the place it lands bumped)
  local function drawFlyers(t)
    for i = 1, NFLY do
      local f = FL[i]
      if f.live then
        local p = (t - f.t0) / f.dur
        if p >= 1 then
          f.live = false
          mv.bump[f.to] = t
        elseif p >= 0 then
          local e = K.inOut(p)
          local x0, y0, x1, y1 = ax[f.from], ay[f.from], ax[f.to], ay[f.to]
          local x = x0 + (x1 - x0) * e + f.dx * (1 - e) * (f.from == P_SLOT and 0.2 or 1)
          local y = y0 + (y1 - y0) * e - f.arc * sin(pi * p)
          local a = min(1, p * 8)
          -- (to or from the head's counters: gone as it nears them)
          if mv.far[f.to] then a = a * min(1, (1 - p) * 3) end
          if mv.far[f.from] then a = a * min(1, p * 3) end
          if f.kind == F_NOTE then note(x, y, 6.4, 3.8, a, cos(t * 13 + i))
          elseif f.kind == F_CHIP then Ck.chip(x, y, 2.5, f.v, a)
          elseif f.kind == F_ITEM then
            local s = 14 - 6 * e
            if env.itemIcon then pcall(env.itemIcon, f.v, x - s / 2, y - s / 2, s, a) end
          else ball(x, y, 3.4 - e * 0.6, a) end
        end
      end
    end
  end

  -- ------- Cash: the two balances, the amount, the tiles
  -- a tile: its title, what goes -> what comes (each in Pokédollars when its `Cash`); style 1 crimson, 2 amber,
  -- 3 slate; badge: a sticker on its corner (the cut)
  local function tile(b, title, fromCash, fromN, toCash, toN, style, focused, arg, off, badge)
    local a = off and 0.42 or 1
    local fill = style == 1 and RK.crimson or (style == 2 and RK.amber or RK.slate)
    local ink = style == 2 and RK.obsidian or RK.white
    Ck.chamfer(K.R(b[1] + 0.5, b[2] + 1, b[3], b[4]), 2.4, C.black, 0.35 * a)
    Ck.chamfer(b, 2.4, fill, 0.96 * a, P.brassTop, (focused and 0.95 or 0.28) * a)
    K.slash(b, 0.08 * a, 0.06)
    -- (the exchange on a darker band along its foot)
    local fh = b[4] * 0.44
    Ck.chamfer(K.R(b[1], b[2] + b[4] - fh, b[3], fh), 2.4, C.black, (style == 2 and 0.16 or 0.24) * a)
    local fs = fitS(title, min(4.7 * zoom, (b[4] - fh) * 0.5), b[3] - 4)
    K.bold(title, b[1], b[2] + (b[4] - fh - fs * 1.25) / 2, fs, ink, "center", b[3], a)
    local size = min(3.8 * zoom, fh * 0.5)
    local w1 = fromCash and Ck.cashW(fromN, size) or Ck.moneyW(fromN, size)
    local w2 = toCash and Ck.cashW(toN, size) or Ck.moneyW(toN, size)
    local aw = size * 1.5
    local total = w1 + aw + size * 0.9 + w2
    local both = true
    if total > b[3] - 3 then
      local k = (b[3] - 3) / total
      if size * k < 2.7 then
        both, total = false, aw + size * 0.9 + w2
        k = min(1, (b[3] - 3) / total)
        w1 = -size * 0.45
      end
      size, w1, w2, aw, total = size * k, w1 * k, w2 * k, aw * k, total * k
    end
    local lx = b[1] + (b[3] - total) / 2
    local ly = b[2] + b[4] - fh + (fh - size * 1.22) / 2
    local c = a < 1 and K.fade(ink, a) or ink
    if both then
      if fromCash then Ck.cash(fromN, lx, ly, size, c) else Ck.money(fromN, lx, ly, size, c) end
    end
    arrow(lx + w1 + size * 0.45, ly + size * 0.62, aw, ink, a)
    if toCash then Ck.cash(toN, lx + w1 + aw + size * 0.9, ly, size, c) else Ck.money(toN, lx + w1 + aw + size * 0.9, ly, size, c) end
    if badge and badge ~= "" then
      local bs = (K.tall() and 3.2 or 2.7) * zoom
      local bw = K.width(badge, bs) + 3.2
      local bb = K.R(b[1] + b[3] - bw - 1.6, b[2] - bs * 0.75, bw, bs * 1.55)
      Ck.chamfer(bb, 1, RK.obsidian, 0.96 * a, P.brassTop, 0.8 * a)
      K.bold(badge, bb[1], bb[2] + bs * 0.16, bs, P.brassTop, "center", bw, a)
    end
    if focused then Ck.focus(b, 1.2) end
    if not off then K.addHit(b, "win", arg) end
  end
  local function drawCash(x, y, w, h, t)
    local s = session()
    local chips, cash = s and Cs.money(s) or 0, s and Cs.cash(s) or 0
    mv.chips = Ck.roll(mv.chips or chips, chips, mv.dt)
    mv.cash = Ck.roll(mv.cash or cash, cash, mv.dt)
    -- (everything grows with the room there is; upright with the height for it, the balances one over the other)
    local z = max(0.76, min(1.4, h / 86, w / 122))
    local stacked = L.up and h >= 104 * min(1.4, w / 122)
    if stacked then z = max(0.76, min(1.4, h / 104, w / 122)) end
    zoom = z
    local cardH, stepH, tileH, gap = (stacked and 25 or 28) * z, 16.5 * z, 22 * z, 3 * z
    local cardsH = stacked and cardH * 2 + gap or cardH
    local footH = 5.6 * z
    if cardsH + stepH + tileH + gap * 2 + footH > h then footH = 0 end
    -- (a phone on its side: the note's room to the amount, its words over it; the cut's on Cash Out too)
    local capH = 3.6 * z * 1.4
    if K.side() and z < 1 then
      footH, stepH = 0, stepH + footH
      capH = max(capH, K.lineH(3.6 * z) * 1.3)
    end
    local total = cardsH + stepH + tileH + gap * 2 + footH
    local oy = y + max(0, (h - total) * 0.34)
    -- the balances: Pokédollars as a wad of notes, R-Chips in stacks
    local half = stacked and w or (w - gap) / 2
    local obj = 28 * z
    local widest = 0
    for k = 1, 2 do
      local b = stacked and K.R(x, oy + (k - 1) * (cardH + gap), w, cardH) or K.R(x + (k - 1) * (half + gap), oy, half, cardH)
      Ck.chamfer(b, 2.6, RK.gunmetal, 0.92, RK.slate, 0.9)
      K.grad(K.R(b[1] + 0.5, b[2] + cardH * 0.62, b[3] - 3.2, cardH * 0.38 - 0.5), 0, RK.gunmetal, RK.obsidian, 0.7)
      Ck.brackets(b, 2.6, RK.amber, 0.45)
      local shown = floor((k == 1 and mv.cash or mv.chips) + 0.5)
      local room = b[3] - obj - 4 * z
      if k == 1 then
        Ck.glow(b[1] + obj * 0.5, b[2] + cardH * 0.6, obj * 0.6, cardH * 0.5, P.note, 0.14)
        wad(b[1] + obj * 0.5, b[2] + cardH - 4 * z, z, shown, t)
        caption(T("cage.cash"), b[1] + obj, b[2] + 4 * z, room, 3.5 * z)
        local fs = 6.6 * z
        fs = min(fs, fs * room / max(1, Ck.cashW(shown, fs)))
        widest = max(widest, Ck.cash(shown, b[1] + obj, b[2] + 9.6 * z + (6.6 * z - fs) * 0.6, fs, RK.white))
      else
        Ck.glow(b[1] + b[3] - obj * 0.5, b[2] + cardH * 0.6, obj * 0.6, cardH * 0.5, RK.amber, 0.14)
        stacks(b[1] + b[3] - obj * 0.5, b[2] + cardH - 3.4 * z, z, shown, t)
        caption(T("cage.chips"), b[1] + 4 * z, b[2] + 4 * z, room, 3.5 * z, nil, "right")
        local fs = fitMoney(shown, 7.2 * z, room)
        widest = max(widest, Ck.money(shown, b[1] + b[3] - obj, b[2] + 9.2 * z + (7.2 * z - fs) * 0.6, fs, RK.amber, "right"))
      end
    end
    mv.far[P_WAD], mv.far[P_STACK] = false, false
    if not stacked and half - obj - widest >= 6.4 * z + 4 then
      -- (between them, where there's the room: the exchange's medallion, an arrow each way; the way just taken lit)
      local mx, my, mr = x + w / 2, oy + cardH / 2, 6.4 * z
      local since = t - mv.dirAt
      local lit = since < 0.9 and (1 - since / 0.9) or 0
      disc(mx, my + 0.6, mr + 0.8, C.black, 0.4)
      disc(mx, my, mr + 0.8, P.brassFoot)
      disc(mx, my, mr, RK.obsidian)
      K.col(P.brass, 0.9)
      G().setLineWidth(max(1, 0.3 * K.sc))
      G().circle("line", K.X(mx), K.Y(my), (mr - 1) * K.sc)
      if lit > 0 then Ck.glow(mx, my, mr * 2.2, mr * 2.2, mv.dir > 0 and RK.amber or P.note, 0.5 * lit) end
      arrow(mx - mr * 0.55, my - mr * 0.32, mr * 1.1, (mv.dir > 0 and lit > 0) and C.white or RK.amber, 1)
      local g = G()
      K.col((mv.dir < 0 and lit > 0) and C.white or P.note, 1)
      g.setLineWidth(max(1, mr * 0.19 * K.sc))
      g.line(K.X(mx + mr * 0.55), K.Y(my + mr * 0.32), K.X(mx - mr * 0.22), K.Y(my + mr * 0.32))
      g.polygon("fill", K.X(mx - mr * 0.55), K.Y(my + mr * 0.32), K.X(mx - mr * 0.02), K.Y(my + mr * 0.32 - mr * 0.4),
        K.X(mx - mr * 0.02), K.Y(my + mr * 0.32 + mr * 0.4))
    end
    -- the amount
    local ay0 = oy + cardsH + gap
    local n = STEPS[st.step]
    local cap = 3.6 * z
    caption(T("cage.amount"), x + 1, ay0, w - 2, cap, RK.white)
    stepper(K.R(x, ay0 + capH, w, stepH - capH), n, false, st.focus == 1, A.DOWN, A.UP)
    -- the tiles
    local ty = ay0 + stepH + gap
    local g2 = 2.4 * z
    local allW = max(30 * z, w * (K.side() and 0.29 or 0.25))
    local tw = (w - allW - g2 * 2) / 2
    tile(K.R(x, ty, tw, tileH), T("cage.buyTile"), true, n * Cs.RATE, false, n, 1, st.focus == 2 and st.col == 1, A.BUY,
      cash < n * Cs.RATE)
    tile(K.R(x + tw + g2, ty, tw, tileH), T("cage.sellTile"), false, n, true, Cs.cashFor(n), 2, st.focus == 2 and st.col == 2,
      A.SELL, chips < n, feeText)
    tile(K.R(x + (tw + g2) * 2, ty, allW, tileH), T("cage.sellAll"), false, chips, true, Cs.cashFor(chips), 3,
      st.focus == 2 and st.col == 3, A.ALL, chips <= 0)
    -- the rate and the cut
    if footH > 0 then
      local fy = ty + tileH + 1.8 * z
      local rs = 3.4 * z
      local mw = Ck.money(1, x + 1, fy, rs, RK.white)
      K.text("=", x + 2 + mw, fy, rs, RK.ash)
      local cw = Ck.cash(Cs.RATE, x + 2 + mw + K.width("=", rs) + 1, fy, rs, RK.white)
      local lx = x + 6 + mw + K.width("=", rs) + cw
      K.text(cutText, lx, fy + 0.1, fitS(cutText, rs * 0.95, x + w - lx), RK.ash)
    end
  end

  -- ------- Valuables: the tray, the chosen piece under the lamp
  local function valuableRow(r, i, lx, ry, lw, rh, t)
    local on = r.have > 0
    local sel = i == st.cur[L_VAL]
    rect(lx + 0.7, ry + 0.7, lw - 1.4, rh - 1.4, C.black, sel and 0.12 or 0.3, 1.6)
    rect(lx + 2, ry + rh - 1.2, lw - 4, 0.35, C.white, 0.06)
    ry = ry + (rh - ROW_H) / 2
    oval(lx + 7, ry + ROW_H - 2.4, 4.2, 1.1, C.black, 0.35)
    local lift = sel and on and (0.7 + 0.4 * sin(t * 3)) or 0
    if env.itemIcon then pcall(env.itemIcon, r.id, lx + 1.7, ry + 0.4 - lift, 10.6, on and 1 or 0.4) end
    local mw = Ck.moneyW(r.each, 4.3)
    local tw = K.width(r.haveT, 3.3) + 3.2
    K.text(r.name, lx + 14.5, ry + 3.3, K.fit(r.name, 4.5, lw - mw - tw - 22), on and RK.white or RK.ash)
    if on then
      rect(lx + lw - mw - tw - 6, ry + 3.4, tw, 5.2, P.brass, 1, 2.6)
      K.bold(r.haveT, lx + lw - mw - tw - 6, ry + 4.25, 3.3, RK.obsidian, "center", tw)
    end
    Ck.money(r.each, lx + lw - 3, ry + 3.5, 4.3, on and RK.amber or RK.ash, "right")
  end
  local function drawAppraise(b, t)
    local r = vals[st.cur[L_VAL]]
    Ck.chamfer(b, 3, RK.gunmetal, 0.95, RK.slate, 0.9)
    Ck.brackets(b, 3, RK.amber, 0.6)
    if not r then return end
    local on = r.have > 0
    local tall = b[4] >= 58 or b[3] < b[4] * 1.5
    -- (upright: the piece, its name and worth share the room over the count and Trade; short: the piece at the left)
    local th = K.tap(10)
    local upper = b[4] - 8 - th * 2
    local icon = tall and min(34, b[3] * 0.5, upper - (K.side() and 21 or 17)) or min(30, b[4] - 10)
    local ix = tall and b[1] + (b[3] - icon) / 2 or b[1] + 5
    local iy = tall and b[2] + 3 + max(0, (upper - icon - (K.side() and 20 or 16)) * 0.45) or b[2] + (b[4] - icon) / 2 - 1.2
    local cx = ix + icon / 2
    if mv.picOf ~= r.id then mv.picOf, mv.picAt = r.id, t end
    local e = K.outBack(min(1, (t - mv.picAt) / 0.3))
    -- (the lamp's light, the cushion it sits on, a glint or two)
    Ck.glow(cx, iy + icon * 0.45, icon * 1.1, icon * 0.9, P.lamp, on and 0.3 or 0.12)
    oval(cx, iy + icon * 0.97, icon * 0.68, icon * 0.2, C.black, 0.4)
    oval(cx, iy + icon * 0.94, icon * 0.66, icon * 0.19, P.velvetFoot)
    oval(cx, iy + icon * 0.9, icon * 0.58, icon * 0.15, P.velvetTop)
    local sz = icon * (0.8 + 0.2 * e)
    if env.itemIcon then pcall(env.itemIcon, r.id, cx - sz / 2, iy + icon - sz - (on and 0.6 * sin(t * 2.4) or 0), sz, on and 1 or 0.45) end
    K.rescissor()
    if on then
      local tw1, tw2 = (t * 0.9) % 1, (t * 0.9 + 0.5) % 1
      K.sparkle(cx - icon * 0.34, iy + icon * 0.2, 1.7 * sin(tw1 * pi), C.white, 0.9)
      K.sparkle(cx + icon * 0.38, iy + icon * 0.5, 1.3 * sin(tw2 * pi), P.brassTop, 0.9)
    end
    ax[P_SHOW], ay[P_SHOW] = cx, iy + icon / 2
    local tx, tw = tall and b[1] + 3.5 or ix + icon + 5, tall and b[3] - 7 or b[3] - icon - 13
    local ty = tall and iy + icon + 4 or b[2] + 3
    K.bold(r.name, tx, ty, K.fit(r.name, 4.8, tw), RK.white, tall and "center" or "left", tw)
    local ew = Ck.moneyW(r.each, 3.8) + K.width(T("cage.each"), 3.6) + 2
    local ex = tall and tx + (tw - ew) / 2 or tx
    local mw = Ck.money(r.each, ex, ty + 6, 3.8, RK.amber)
    K.text(T("cage.each"), ex + mw + 1.6, ty + 6.2, 3.6, RK.ash)
    -- the count and the total; Trade under them (beside them when the box is short)
    local by = b[2] + b[4] - 2.5 - th
    local sy = tall and by - 2.5 - th or by
    local qw = tall and min(36, tw * 0.52) or min(28, tw * 0.36)
    if tall then K.hairline(tx, sy - 2.6, tw, RK.slate, 0.9) end
    stepper(K.R(tx, sy, qw, th), st.qty, true, false, A.QDOWN, A.QUP)
    local total = r.each * st.qty
    local bw = tall and tw or min(34, tw * 0.38)
    local room = tall and tw - qw - 3 or tw - qw - bw - 6
    if room > 8 then
      local tsz = fitMoney(total, tall and 5.8 or 5, room)
      Ck.money(total, tall and tx + tw or tx + qw + 3, sy + (th - tsz * 1.2) / 2, tsz, on and RK.amber or RK.ash, tall and "right" or nil)
    end
    Ck.button(K.R(tall and tx or b[1] + b[3] - bw - 4, by, bw, th), T("cage.trade"), "red", true, A.TRADE, not on)
  end
  local function drawValuables(x, y, w, h, t)
    if #vals == 0 then
      panel(K.R(x, y, w, h))
      K.text(T("cage.noValuables"), x + 8, y + h / 2 - 6, 4, RK.ash, "center", w - 16)
      return
    end
    local side = w >= 124 and not L.up
    local ab
    if side then
      local aw = floor(w * 0.41)
      ab = K.R(x + w - aw, y, aw, h)
      w = w - aw - 3
    else
      local ah = h >= 110 and 44 or 27
      ab = K.R(x, y + h - ah, w, ah)
      h = h - ah - 3
    end
    -- the tray: velvet in a brass rim, a compartment for each piece
    Ck.chamfer(K.R(x, y, w, h), 2.6, P.velvetFoot, 0.97, P.brass, 0.85)
    K.grad(K.R(x + 1.2, y + 1.2, w - 2.4, h * 0.5), 0, P.velvetTop, P.velvetFoot, 0.85)
    local lx, ly, lw, lh = x + 2, y + 2, w - 5, h - 4
    local top, rh = listStart(L_VAL, lx, ly, lw, lh, 1)
    local hitClip = K.R(lx, ly, lw, lh)
    for i = floor(top) + 1, min(#vals, floor(top) + vis[L_VAL] + 1) do
      local ry = ly + (i - 1 - top) * rh
      valuableRow(vals[i], i, lx, ry, lw, rh, t)
      K.addHit(K.R(lx, ry, lw, rh), "win", A.VROW + i, hitClip)
    end
    listEnd(L_VAL, lx, ly, lw + 1.6, lh)
    drawAppraise(ab, t)
  end

  -- ------- Pawn: the Pokémon to choose from, the one on the plinth; the ones held, in their drawers
  local function picture(sp, mon, x, y, size, a)
    if env.monPic then
      local ok, drawn = pcall(env.monPic, sp, x, y, size, a, mon)
      if ok and drawn ~= false then return end
    end
    if env.monIcon then pcall(env.monIcon, sp, x + size * 0.2, y + size * 0.2, size * 0.6, 0, 1, 1, 1, a) end
  end
  local function drawStand(b, t)
    local r = cands[st.cur[L_PAWN]]
    Ck.chamfer(b, 3, RK.gunmetal, 0.95, RK.slate, 0.9)
    Ck.grid(K.R(b[1] + 1, b[2] + 1, b[3] - 2, b[4] - 2), 5, RK.slate, 0.2)
    Ck.brackets(b, 3, RK.amber, 0.6)
    if not r then
      K.text(T("cage.pick"), b[1] + 4, b[2] + b[4] / 2 - 4, 3.8, RK.ash, "center", b[3] - 8)
      return
    end
    -- (upright unless the box is much wider than tall: the picture over its name, what it's worth, the button)
    local tall = b[4] >= 60 or b[3] < b[4] * 1.5
    local by = b[2] + b[4] - 2.5 - K.tap(10)
    local ps = tall and min(b[3] - 14, b[4] * 0.38, b[4] - 37.5) or b[4] - 9
    local px = tall and b[1] + (b[3] - ps) / 2 or b[1] + 4.5
    local py = b[2] + 3
    local cx = px + ps / 2
    if mv.picOf ~= r.mon then mv.picOf, mv.picAt = r.mon, t end
    local e = K.outBack(min(1, (t - mv.picAt) / 0.3))
    -- (the appraiser's light, the plinth)
    Ck.glow(cx, py + ps * 0.5, ps * 0.85, ps * 0.75, r.offer and P.lamp or RK.ash, 0.3)
    oval(cx, py + ps - 0.2, ps * 0.5, ps * 0.13, P.brassFoot)
    oval(cx, py + ps - 1, ps * 0.5, ps * 0.13, P.steelTop)
    oval(cx, py + ps - 1, ps * 0.42, ps * 0.1, P.steelFoot)
    local sz = ps * (0.85 + 0.15 * e)
    picture(r.sp, r.mon, px + (ps - sz) / 2, py + ps - sz - 1, sz, r.offer and 1 or 0.5)
    K.rescissor()
    ax[P_SHOW], ay[P_SHOW] = cx, py + ps * 0.5
    local tx, tw = tall and b[1] + 3 or px + ps + 5, tall and b[3] - 6 or b[3] - ps - 12
    local ty = tall and py + ps + 2.2 or b[2] + 3
    local al = tall and "center" or "left"
    local armed = st.armed == r.mon
    local bw = tall and tw or min(44, tw * 0.5)
    K.bold(r.name, tx, ty, K.fit(r.name, 4.8, tw), RK.white, al, tw)
    if tall then
      -- (the lines there's the height for, in turn: its level, "Appraised at", the offer, what buying back costs)
      local y2, left = ty + 5.6, by - ty - 5.6
      if left >= 12.4 then
        K.text(r.levelT, tx, y2, 3.5, RK.ash, al, tw)
        y2, left = y2 + 4.6, left - 4.6
      end
      if r.offer then
        if left >= (K.side() and 14 or 12) then
          caption(T("cage.appraised"), tx, y2 + 0.4, tw, 3.5, nil, "center")
          y2, left = y2 + 4.2, left - 4.2
        end
        Ck.money(r.offer, tx + tw / 2, y2 - 0.2, fitMoney(r.offer, 6.4, tw), RK.amber, "center")
        y2, left = y2 + 7.8, left - 7.8
        if left >= 5.6 then
          local bt = T("hint.buyBack")
          local fs = 3.4
          local lw = K.width(bt, fs) + 2 + Ck.moneyW(r.back, fs)
          if lw > tw then fs, lw = fs * tw / lw, tw end
          K.text(bt, tx + (tw - lw) / 2, y2, fs, RK.ash)
          Ck.money(r.back, tx + (tw + lw) / 2, y2, fs, RK.white, "right")
        end
      else
        K.text(r.why or "", tx, y2 + 0.6, 3.5, RK.crimson, al, tw)
      end
    else
      K.text(r.levelT, tx, ty + 5.6, 3.5, RK.ash, al, tw)
      if r.offer then
        local room = tw - bw - 4
        -- (a low card: the level alone over the offer)
        if ty + 5.6 + K.lineH(3.5) * 1.1 <= by - 0.2 then caption(T("cage.appraised"), tx, by - 0.2, room, 3.3) end
        Ck.money(r.offer, tx, by + 4, fitMoney(r.offer, 5.4, room), RK.amber)
      else
        K.text(r.why or "", tx, ty + 10.4, 3.3, RK.crimson, al, tw - bw - 4)
      end
    end
    local bb = K.R(tall and tx or b[1] + b[3] - bw - 4, by, bw, K.tap(10))
    Ck.button(bb, armed and T("cage.confirm") or T("cage.pawn"), "red", true, A.PAWN, not r.offer)
    if armed then K.ring(K.R(bb[1] - 1.2, bb[2] - 1.2, bb[3] + 2.4, bb[4] + 2.4), 3.6, P.brassTop, 0.5 + 0.5 * K.pulse(), 0.5) end
  end
  local function candRow(r, i, lx, ry, lw, frame)
    local a = r.offer and 1 or 0.45
    if env.monIconOf then pcall(env.monIconOf, r.mon, lx + 0.5, ry, 12, i == st.cur[L_PAWN] and frame or 0, a) end
    K.text(r.name, lx + 15, ry + 1.2, K.fit(r.name, 4.4, lw - 50), r.offer and RK.white or RK.ash)
    if r.why then K.text(r.why, lx + 15, ry + 6.6, fitS(r.why, 3.2, lw - 18), RK.crimson)
    else K.text(r.levelT, lx + 15, ry + 6.6, 3.2, RK.ash) end
    if r.offer then Ck.money(r.offer, lx + lw - 3, ry + 3.4, 4.4, RK.amber, "right") end
    if st.armed and st.armed == r.mon then
      K.ring(K.R(lx + 0.5, ry - 0.4, lw - 1, ROW_H + 0.8), 1.6, P.brassTop, 0.6 + 0.4 * K.pulse(), 0.6)
    end
  end
  local function drawPawnList(x, y, w, h, clock, t)
    local side = w >= 124 and not L.up
    local sb
    if side then
      local sw = floor(w * 0.4)
      sb = K.R(x + w - sw, y, sw, h)
      w = w - sw - 3
    else
      local sh = h >= 110 and 40 or 27
      sb = K.R(x, y + h - sh, w, sh)
      h = h - sh - 3
    end
    panel(K.R(x, y, w, h))
    -- (which box: the party or one of the PC's)
    local hh = K.tabH(8)
    local o = (hh - 8) / 2
    Ck.chamfer(K.R(x + 1, y + 1, w - 2, hh), 1.6, RK.obsidian, 0.7)
    K.chevron(x + 5, y + 5 + o, 2.6 + o * 0.4, P.brassTop, -1)
    K.chevron(x + w - 5, y + 5 + o, 2.6 + o * 0.4, P.brassTop, 1)
    K.bold(st.boxName, x + 9, y + 2.5 + o, K.fit(st.boxName, 4.3, w - 18), RK.white, "center", w - 18)
    K.addHit(K.R(x, y, w / 3, hh + 1.5), "win", A.BPREV)
    K.addHit(K.R(x + w * 2 / 3, y, w / 3, hh + 1.5), "win", A.BNEXT)
    local lx, ly, lw, lh = x + 2, y + hh + 2.5, w - 5, h - hh - 4.5
    local top, rh = listStart(L_PAWN, lx, ly, lw, lh)
    local hitClip = K.R(lx, ly, lw, lh)
    local frame = floor(clock * 3) % 2
    for i = floor(top) + 1, min(#cands, floor(top) + vis[L_PAWN] + 1) do
      local ry = ly + (i - 1 - top) * rh
      candRow(cands[i], i, lx, ry + (rh - ROW_H) / 2, lw, frame)
      K.addHit(K.R(lx, ry, lw, rh), "win", A.PROW + i, hitClip)
    end
    if #cands == 0 then K.text(T("gts.emptyBox"), lx, ly + lh / 2 - 3, 4, RK.ash, "center", lw) end
    K.rescissor()
    listEnd(L_PAWN, lx, ly, lw + 1.6, lh)
    drawStand(sb, t)
  end
  -- the time a pawn has left: a bar, green down to amber, crimson (and beating) in its last day
  local function timeBar(x, y, w, h, r)
    rect(x, y, w, h, RK.obsidian, 0.9, h / 2)
    local c = r.soon and RK.crimson or (r.frac < 0.4 and RK.amber or P.ok)
    local a = r.soon and (0.6 + 0.4 * K.pulse()) or 1
    rect(x, y, max(h, w * r.frac), h, c, a, h / 2)
  end
  -- a pay button's words for its width: "Pay in R-Chips" / "Pay in Pokédollars", or where those don't fit the two
  -- currencies' names alone (the ticket over the buttons says what each costs)
  local function payWords(bw)
    local w1, w2 = T("cage.payChips"), T("cage.payCash")
    if max(K.width(w1, 3.5), K.width(w2, 3.5)) + 2.6 > bw then return T("cage.chips"), T("cage.cash") end
    return w1, w2
  end
  -- the chosen pawn behind its bars, its claim ticket, the two ways to pay
  local function drawClaim(b, t)
    local r = held[st.cur[L_HELD]]
    Ck.chamfer(b, 3, RK.gunmetal, 0.95, RK.crimson, 0.7)
    Ck.brackets(b, 3, RK.amber, 0.6)
    if not r then
      K.text(T("cage.emptyHeld"), b[1] + 4, b[2] + b[4] / 2 - 8, 3.7, RK.ash, "center", b[3] - 8)
      return
    end
    -- (upright unless the box is much wider than tall: the Pokémon behind its bars, the ticket, a button for each
    -- way to pay, one over the other; with no height for the bars, its icon on the ticket)
    local tall = b[4] >= 60 or b[3] < b[4] * 1.5
    local th = (tall or b[4] >= 38) and 21.4 or 16.6
    -- (upright, the two buttons across when even their short words fit so, else one over the other)
    local across = tall and (b[3] - 10) / 2 >= max(K.width(T("cage.cash"), 3.8), K.width(T("cage.chips"), 3.8)) + 3
    local ps = tall and min(b[3] - 18, b[4] * 0.42, b[4] - th - (across and 26 or 35)) or b[4] - 9
    local cell = ps >= 13
    local tx, tw = b[1] + 4, b[3] - 8
    local ty = b[2] + 3.5
    if cell then
      local cb = K.R(tall and b[1] + (b[3] - ps - 8) / 2 or b[1] + 3.5, b[2] + 3.5, ps + 8, ps + 3)
      -- (the drawer's inside: dark, lit from above)
      rect(cb[1], cb[2], cb[3], cb[4], RK.obsidian)
      K.grad(K.R(cb[1] + 0.6, cb[2] + 0.6, cb[3] - 1.2, cb[4] - 1.2), 0, P.wallTop, P.wallFoot)
      Ck.glow(cb[1] + cb[3] / 2, cb[2], cb[3] * 0.6, cb[4] * 0.8, P.lamp, 0.3)
      if mv.picOf ~= r.p then mv.picOf, mv.picAt = r.p, t end
      local e = K.outBack(min(1, (t - mv.picAt) / 0.3))
      local sz = ps * (0.85 + 0.15 * e)
      clip(cb)
      picture(r.sp, r.mon, cb[1] + 4 + (ps - sz) / 2, cb[2] + cb[4] - sz - 0.5, sz, 1)
      K.rescissor()
      local nb = max(3, floor(cb[3] / 6.5))
      for k = 1, nb do brassBar(cb[1] + cb[3] * k / (nb + 1) - 0.5, cb[2], cb[4], 1) end
      unclip()
      K.grad(K.R(cb[1] - 0.8, cb[2] - 0.8, cb[3] + 1.6, 1.6), 0, P.brassTop, P.brassFoot)
      K.grad(K.R(cb[1] - 0.8, cb[2] + cb[4] - 0.8, cb[3] + 1.6, 1.6), 0, P.brassTop, P.brassFoot)
      ax[P_SHOW], ay[P_SHOW] = cb[1] + cb[3] / 2, cb[2] + cb[4] / 2
      if tall then ty = cb[2] + cb[4] + 3
      else tx, tw = cb[1] + cb[3] + 5, b[3] - cb[3] - 12 end
    else
      ax[P_SHOW], ay[P_SHOW] = tx + 8, ty + 6
    end
    -- (the claim ticket: paper, its stub's edge notched; the name, the time left, what buying back costs)
    rect(tx + 0.4, ty + 0.6, tw, th, C.black, 0.35, 0.8)
    K.grad(K.R(tx, ty, tw, th), 0.8, P.paper, P.paperFoot)
    for k = 0, floor(th / 3.5) - 1 do disc(tx, ty + 2 + k * 3.5, 0.8, RK.gunmetal) end
    rect(tx + 4, ty + 1, 0.3, th - 2, P.inkSoft, 0.5)
    local ix, iw = tx + 6, tw - 8.5
    if not cell then
      if env.monIcon then pcall(env.monIcon, r.sp, tx + 5, ty + 0.4, 11, floor(t * 3) % 2, 1, 1, 1, 1) end
      K.rescissor()
      ix, iw = ix + 11, iw - 11
    end
    K.bold(r.name, ix, ty + 1, K.fit(r.name, 4.6, iw), P.ink)
    if th >= 20 then
      timeBar(ix, ty + 6.9, iw, 1.7, r)
      K.text(r.leftT, ix, ty + 9, fitS(r.leftT, 3.3, iw), r.soon and P.inkRed or P.inkSoft)
    else
      local lt = min(iw * 0.5, K.width(r.leftT, 3.1))
      timeBar(ix, ty + 7.4, iw - lt - 2, 1.7, r)
      K.text(r.leftT, ix + iw - lt, ty + 6.2, fitS(r.leftT, 3.1, lt), r.soon and P.inkRed or P.inkSoft)
    end
    local ly = ty + th - 5.7
    ix, iw = tx + 6, tw - 8.5
    local dxr = ix
    while dxr < ix + iw do
      rect(dxr, ly - 0.9, 1, 0.25, P.inkSoft, 0.6)
      dxr = dxr + 2.2
    end
    local fs = 3.9
    local pw = Ck.moneyW(r.cost, fs) + Ck.cashW(r.cash, fs)
    if pw + 4 > iw then fs = fs * iw / (pw + 4) end
    Ck.money(r.cost, ix, ly + (3.9 - fs) * 0.6, fs, P.inkRed)
    Ck.cash(r.cash, ix + iw, ly + (3.9 - fs) * 0.6, fs, P.ink, "right")
    -- the two ways to pay
    local s = session()
    local offC, offY = (s and Cs.money(s) or 0) < r.cost, (s and Cs.cash(s) or 0) < r.cash
    if across then
      local bw = (b[3] - 10) / 2
      local w1, w2 = payWords(bw)
      local bh = K.tap(10)
      local by = b[2] + b[4] - 2.5 - bh
      Ck.button(K.R(b[1] + 4, by, bw, bh), w1, "red", st.col == 1, A.BYCHIPS, offC)
      Ck.button(K.R(b[1] + 6 + bw, by, bw, bh), w2, "gold", st.col == 2, A.BYCASH, offY)
    elseif tall then
      local w1, w2 = payWords(b[3] - 8)
      local bh = min(10, (b[2] + b[4] - 2.5 - (ty + th + 2.5) - 1.4) / 2)
      local by = b[2] + b[4] - 2.5 - bh * 2 - 1.4
      Ck.button(K.R(b[1] + 4, by, b[3] - 8, bh), w1, "red", st.col == 1, A.BYCHIPS, offC)
      Ck.button(K.R(b[1] + 4, by + bh + 1.4, b[3] - 8, bh), w2, "gold", st.col == 2, A.BYCASH, offY)
    else
      local bw = (tw - 2) / 2
      local w1, w2 = payWords(bw)
      local bh = min(K.tap(10), b[2] + b[4] - 2 - (ty + th + 1.4))
      local by = b[2] + b[4] - 2 - bh
      Ck.button(K.R(tx, by, bw, bh), w1, "red", st.col == 1, A.BYCHIPS, offC)
      Ck.button(K.R(tx + bw + 2, by, bw, bh), w2, "gold", st.col == 2, A.BYCASH, offY)
    end
  end
  -- a deposit drawer: its number on a brass plate, the Pokémon behind a barred port, the time it has left, what
  -- buying it back costs; an empty one ajar
  local function drawerRow(r, i, lx, ry, lw, rh, frame)
    local sel = r and i == st.cur[L_HELD]
    local b = K.R(lx + 0.5, ry + 0.6, lw - 1, rh - 1.2)
    ry = ry + (rh - ROW_H) / 2
    if not r then
      Ck.chamfer(b, 1.6, RK.obsidian, 0.55, RK.slate, 0.6)
      rect(b[1] + 1.2, b[2] + 1, b[3] - 2.4, 1.2, C.black, 0.4)
      rect(lx + 2, ry + 3, 6.4, 6, RK.slate, 0.55, 0.6)
      K.bold(numText(i), lx + 2, ry + 3.9, 3.4, RK.ash, "center", 6.4, 0.7)
      disc(lx + 15, ry + ROW_H / 2, 1.5, RK.slate, 0.8)
      rect(lx + 14.6, ry + ROW_H / 2, 0.8, 2.2, RK.slate, 0.8)
      K.text(T("cage.free"), lx + 21, ry + 3.8, fitS(T("cage.free"), 3.5, lw - 24), RK.slate)
      return
    end
    Ck.chamfer(K.R(b[1] + 0.4, b[2] + 0.7, b[3], b[4]), 1.6, C.black, 0.35)
    K.grad(b, 1.2, P.steelTop, P.steelFoot)
    rect(b[1] + 1, b[2] + 0.5, b[3] - 2, 0.35, C.white, 0.22)
    if sel then
      rect(b[1], b[2], b[3], b[4], RK.crimson, 0.3, 1.2)
      K.ring(b, 1.2, P.brassTop, 0.7 + 0.3 * K.pulse(), 0.4)
    end
    -- (its plate, its port)
    rect(lx + 2, ry + 3, 6.4, 6, P.brass, 1, 0.6)
    rect(lx + 2, ry + 3, 6.4, 0.5, P.brassTop)
    K.bold(numText(i), lx + 2, ry + 3.9, 3.4, RK.obsidian, "center", 6.4)
    rect(lx + 10, ry + 1.4, 11, 9.2, RK.obsidian, 1, 1)
    if env.monIcon then pcall(env.monIcon, r.sp, lx + 10.2, ry + 0.4, 10.6, sel and frame or 0, 1, 1, 1, 1) end
    for k = 1, 3 do brassBar(lx + 10 + k * 2.75 - 0.3, ry + 1.4, 9.2, 0.6) end
    K.ring(K.R(lx + 10, ry + 1.4, 11, 9.2), 1, P.brassFoot, 1, 0.35)
    -- (its name over the bar of its time; what it costs)
    local wide = lw >= 96
    local cw = max(Ck.moneyW(r.cost, 4.1), wide and Ck.cashW(r.cash, 3) or 0) + 4
    local tx, tw = lx + 23.5, lw - 25 - cw
    K.bold(r.name, tx, ry + 1.3, K.fit(r.name, 4.2, tw), RK.white)
    local lt = K.width(r.leftT, 3)
    if tw >= lt + 14 then
      local barW = min(tw - lt - 2.5, 34)
      timeBar(tx, ry + 8, barW, 1.7, r)
      K.text(r.leftT, tx + barW + 2, ry + 6.9, 3, r.soon and RK.amber or RK.ash)
    else
      timeBar(tx, ry + 8, max(6, tw - 2), 1.7, r)
    end
    if wide then
      Ck.money(r.cost, lx + lw - 3, ry + 1.5, 4.1, RK.amber, "right")
      Ck.cash(r.cash, lx + lw - 3, ry + 6.9, 3, RK.ash, "right")
    else
      Ck.money(r.cost, lx + lw - 3, ry + 3.6, 4.1, RK.amber, "right")
    end
  end
  local function drawHeld(x, y, w, h, clock, t)
    local side = w >= 124 and not L.up
    local cb
    if side then
      local cw = floor(w * (w >= 160 and 0.46 or 0.43))
      cb = K.R(x + w - cw, y, cw, h)
      w = w - cw - 3
    else
      local chh = h >= 110 and (K.tall() and 44 or 40) or 34
      cb = K.R(x, y + h - chh, w, chh)
      h = h - chh - 3
    end
    -- the bank of drawers
    Ck.chamfer(K.R(x, y, w, h), 2.4, RK.obsidian, 0.9, RK.slate, 0.9)
    local lx, ly, lw, lh = x + 1.5, y + 1.5, w - 4, h - 3
    -- (the empty drawers are part of what scrolls)
    local slots = max(#held, Cg.SLOTS)
    local rh = rowsIn(L_HELD, lh)
    if not K.tall() and lh / slots >= 10.8 and lh / slots < ROW_H then
      -- (a touch tighter, and the whole bank shows)
      vis[L_HELD], mv.rh[L_HELD], rh = slots, lh / slots, lh / slots
    end
    st.top[L_HELD] = max(0, min(st.top[L_HELD], max(0, slots - vis[L_HELD])))
    mv.top[L_HELD] = K.approach(mv.top[L_HELD], st.top[L_HELD], mv.dt, 20)
    local top = mv.top[L_HELD]
    clip(K.R(lx, ly, lw, lh))
    local hitClip = K.R(lx, ly, lw, lh)
    local frame = floor(clock * 3) % 2
    for i = floor(top) + 1, min(slots, floor(top) + vis[L_HELD] + 1) do
      local ry = ly + (i - 1 - top) * rh
      drawerRow(held[i], i, lx, ry, lw, rh, frame)
      if held[i] then K.addHit(K.R(lx, ry, lw, rh), "win", A.HROW + i, hitClip) end
    end
    K.rescissor()
    unclip()
    if slots > vis[L_HELD] then
      local bh = max(6, lh * vis[L_HELD] / slots)
      rect(lx + lw + 1.2, ly + (lh - bh) * (top / max(1, slots - vis[L_HELD])) + 0.5, 1, bh - 1, P.brassTop, 0.6, 0.5)
    end
    drawClaim(cb, t)
  end
  local function drawPawn(x, y, w, h, clock, t)
    mv.sub = K.approach(mv.sub, st.sub, mv.dt, 18)
    local sh = K.tabH(8)
    track(x, y, w, sh, 2, mv.sub, A.SUB, T("cage.pawnTab"), st.heldT)
    if st.sub == 1 then drawPawnList(x, y + sh + 2, w, h - sh - 2, clock, t)
    else drawHeld(x, y + sh + 2, w, h - sh - 2, clock, t) end
  end

  -- ------- Ledger: what it adds up to, the entries on a receipt tape
  -- an entry's mark, in a disc of its colour: 1 a buy (+), 2 a cash-out (a note), 3 a round (a diamond), 4 a trade
  -- (a gem), 5 a pawn (a ball), 6 bought back (an arrow home), 7 sold on (a cross), 8 a prize (a star)
  local function mark(kind, cx, cy, r, c)
    local g = G()
    disc(cx, cy + 0.35, r, C.black, 0.25)
    disc(cx, cy, r, c)
    local X, Y, S = K.X(cx), K.Y(cy), r * K.sc
    K.col(C.white, 0.96)
    g.setLineWidth(max(1, S * 0.2))
    if kind == 1 then
      g.rectangle("fill", X - S * 0.55, Y - S * 0.13, S * 1.1, S * 0.26)
      g.rectangle("fill", X - S * 0.13, Y - S * 0.55, S * 0.26, S * 1.1)
    elseif kind == 2 then
      g.rectangle("line", X - S * 0.6, Y - S * 0.36, S * 1.2, S * 0.72)
      g.circle("fill", X, Y, S * 0.17)
    elseif kind == 3 then
      g.polygon("fill", X, Y - S * 0.62, X + S * 0.46, Y, X, Y + S * 0.62, X - S * 0.46, Y)
    elseif kind == 4 then
      g.polygon("fill", X - S * 0.34, Y - S * 0.46, X + S * 0.34, Y - S * 0.46, X + S * 0.62, Y - S * 0.1, X, Y + S * 0.6, X - S * 0.62, Y - S * 0.1)
    elseif kind == 5 then
      g.circle("line", X, Y, S * 0.56)
      g.line(X - S * 0.56, Y, X + S * 0.56, Y)
      g.circle("fill", X, Y, S * 0.2)
    elseif kind == 6 then
      g.line(X + S * 0.55, Y, X - S * 0.3, Y)
      g.polygon("fill", X - S * 0.66, Y, X - S * 0.1, Y - S * 0.44, X - S * 0.1, Y + S * 0.44)
    elseif kind == 7 then
      g.line(X - S * 0.42, Y - S * 0.42, X + S * 0.42, Y + S * 0.42)
      g.line(X - S * 0.42, Y + S * 0.42, X + S * 0.42, Y - S * 0.42)
    else
      g.polygon("fill", X, Y - S * 0.68, X + S * 0.2, Y, X, Y + S * 0.68, X - S * 0.2, Y)
      g.polygon("fill", X - S * 0.68, Y, X, Y - S * 0.2, X + S * 0.68, Y, X, Y + S * 0.2)
    end
  end
  local function stat(b, word, n, signedN)
    panel(b)
    local small = b[4] < 13
    caption(word, b[1] + 3, b[2] + (small and 1.1 or 1.8), b[3] - 6, small and 3.1 or 3.3)
    local fs = fitMoney(abs(n), small and 4.4 or 4.8, b[3] - 10)
    local ny = b[2] + b[4] - (small and 6 or 6.6)
    if signedN then
      if n == 0 then Ck.money(0, b[1] + b[3] - 3, ny, fs, RK.ash, "right")
      else signed(n, b[1] + b[3] - 3, ny, fs) end
    else Ck.money(n, b[1] + b[3] - 3, ny, fs, RK.white, "right") end
  end
  local function ledgerRow(r, lx, ry, lw, rh)
    -- (a dotted rule under it)
    local dx = lx + 2
    while dx < lx + lw - 2 do
      rect(dx, ry + rh - 0.2, 1, 0.25, P.inkSoft, 0.45)
      dx = dx + 2.2
    end
    ry = ry + (rh - ROW_H) / 2
    mark(r.mark, lx + 6, ry + ROW_H / 2, 3.7, r.tagC)
    local aw = max(Ck.moneyW(abs(r.chips), 4.1) + 4, 22)
    K.bold(r.title, lx + 12.5, ry + 1.5, K.fit(r.title, 4.1, lw - aw - 16), P.ink)
    local ts = K.tall() and 3.1 or 2.7
    local tw = K.width(r.tag, ts)
    K.bold(r.tag, lx + 12.5, ry + 7.3, ts, r.tagC)
    K.text(r.whenT, lx + 14.5 + tw, ry + 7, 3.1, P.inkSoft)
    signed(r.chips, lx + lw - 3, ry + 1.5, 4.1, P.inkGreen, P.inkRed)
    if r.yen ~= 0 then
      local cw = Ck.cash(abs(r.yen), lx + lw - 3, ry + 7, 3.1, P.inkSoft, "right")
      local sign = r.yen > 0 and "+" or "-"
      K.text(sign, lx + lw - 3 - cw - K.width(sign, 3.1) - 0.9, ry + 7, 3.1, P.inkSoft)
    elseif r.ticketsT then
      K.text(r.ticketsT, lx + lw - 43, ry + 7, 3.1, P.brassFoot, "right", 40)
    end
  end
  local function drawLedger(x, y, w, h)
    if #ledger == 0 then
      local inset = min(14, w * 0.08)
      local th = min(h - 14, 40)
      local py = y + max(0, (h - th - 6) * 0.3)
      Ck.chamfer(K.R(x, py, w, 6.4), 1.8, RK.gunmetal, 0.96, RK.slate, 0.9)
      rect(x + inset - 2, py + 4.4, w - inset * 2 + 4, 1.4, RK.obsidian, 1, 0.7)
      disc(x + 4, py + 3.2, 0.9, RK.slate)
      rect(x + inset + 0.6, py + 5.2, w - inset * 2, th, C.black, 0.3)
      K.grad(K.R(x + inset, py + 5.2, w - inset * 2, th - 1.4), 0, P.paper, P.paperFoot)
      local g = G()
      K.col(P.paperFoot)
      local zx = x + inset
      while zx < x + w - inset - 0.01 do
        local zw = min(2.4, x + w - inset - zx)
        g.polygon("fill", K.X(zx), K.Y(py + 5.2 + th - 1.45), K.X(zx + zw), K.Y(py + 5.2 + th - 1.45), K.X(zx + zw / 2), K.Y(py + 5.2 + th))
        zx = zx + 2.4
      end
      rect(x + inset, py + 5.2, w - inset * 2, 1.6, C.black, 0.18)
      K.text(T("ledger.empty"), x + inset + 5, py + 5.2 + th * 0.24, 3.8, P.inkSoft, "center", w - inset * 2 - 10)
      return
    end
    local sums = st.sums
    local sw = (w - 6) / 3
    local sh = h < 90 and 11.5 or 13.5
    stat(K.R(x, y, sw, sh), T("ledger.stat.bought"), sums.bought, false)
    stat(K.R(x + sw + 3, y, sw, sh), T("ledger.stat.cashed"), sums.cashed, false)
    stat(K.R(x + sw * 2 + 6, y, sw, sh), T("ledger.stat.tables"), sums.tables, true)
    -- the printer the tape comes out of, the tape
    local py = y + sh + 2.4
    local ph = y + h - py
    local inset = min(10, w * 0.05)
    Ck.chamfer(K.R(x, py, w, 6.4), 1.8, RK.gunmetal, 0.96, RK.slate, 0.9)
    rect(x + inset - 2, py + 4.4, w - inset * 2 + 4, 1.4, RK.obsidian, 1, 0.7)
    disc(x + 4, py + 3.2, 0.9, floor(K.t * 1.4) % 2 == 0 and P.ok or RK.slate)
    caption(st.lastT, x + 7, py + 1.1, w - 14, 3.1)
    local tx, tyy, tw, th = x + inset, py + 5.2, w - inset * 2, ph - 5.2
    rect(tx + 0.6, tyy, tw, th, C.black, 0.3)
    K.grad(K.R(tx, tyy, tw, th - 1.4), 0, P.paper, P.paperFoot)
    -- (its torn foot)
    local g = G()
    K.col(P.paperFoot)
    local zx = tx
    while zx < tx + tw - 0.01 do
      local zw = min(2.4, tx + tw - zx)
      g.polygon("fill", K.X(zx), K.Y(tyy + th - 1.45), K.X(zx + zw), K.Y(tyy + th - 1.45), K.X(zx + zw / 2), K.Y(tyy + th))
      zx = zx + 2.4
    end
    rect(tx, tyy, tw, 1.6, C.black, 0.18)
    local lx, ly, lw, lh = tx + 1, tyy + 1.6, tw - 3.4, th - 4
    local top, rh = listStart(L_LEDGER, lx, ly, lw, lh, 2)
    local hitClip = K.R(lx, ly, lw, lh)
    for i = floor(top) + 1, min(#ledger, floor(top) + vis[L_LEDGER] + 1) do
      local ry = ly + (i - 1 - top) * rh
      ledgerRow(ledger[i], lx, ry, lw, rh)
      K.addHit(K.R(lx, ry, lw, rh), "win", A.LROW + i, hitClip)
    end
    listEnd(L_LEDGER, lx, ly, lw + 2, lh, true)
  end

  function W.draw(body, clock)
    tick()
    local x, y, w, h = body[1], body[2], body[3], body[4]
    mv.dt = mv.lastT and max(0, min(0.1, clock - mv.lastT)) or 0
    mv.lastT = clock
    st.body = body
    local t = now()
    stepHost(t)
    mv.tab = K.approach(mv.tab, st.tab, mv.dt, 18)
    -- the booth beside the rest when there's the width (not upright), else over it: with its window when there's the
    -- height for one, else the counter alone
    L.side = w >= 190 and h <= w * 0.75
    L.up = h > w * 1.2
    if L.side then
      local bw = max(58, min(86, floor(w * 0.32)))
      L.bx, L.by, L.bw, L.bh = x, y + 1, bw, h - 2
      L.cx, L.cy, L.cw, L.ch = x + bw + 4, y + 1, w - bw - 4, h - 2
    else
      local sh = h >= 170 and max(46, min(58, floor(h * 0.29))) or (h >= 110 and 26 or 24)
      L.bx, L.by, L.bw, L.bh = x, y + 1, w, sh
      L.cx, L.cy, L.cw, L.ch = x, y + sh + 4, w, h - sh - 5
    end
    -- (where chips and notes go when their own objects aren't on screen: the head's counters, over the body's corner)
    ax[P_STACK], ay[P_STACK] = x + w - 30, y - 6
    ax[P_WAD], ay[P_WAD] = x + w - 54, y - 6
    ax[P_SHOW], ay[P_SHOW] = L.cx + L.cw * 0.75, L.cy + L.ch * 0.5
    mv.far[P_WAD], mv.far[P_STACK] = true, true
    K.themeHold(true)
    drawBooth(t)
    local tabH = K.tabH(8)
    track(L.cx, L.cy, L.cw, tabH, #TABS, mv.tab, A.TAB, T(TAB_KEY[1]), T(TAB_KEY[2]), T(TAB_KEY[3]), T(TAB_KEY[4]))
    local tab = TABS[st.tab]
    local cx, cy, cw, ch = L.cx, L.cy + tabH + 2, L.cw, L.ch - tabH - 2
    if tab == "cash" then drawCash(cx, cy, cw, ch, t)
    elseif tab == "valuables" then drawValuables(cx, cy, cw, ch, t)
    elseif tab == "pawn" then drawPawn(cx, cy, cw, ch, clock, t)
    else drawLedger(cx, cy, cw, ch) end
    drawFlyers(t)
    K.themeHold(false)
  end

  -- (tests: the cashier, what's crossing the counter, the motion, the layout)
  W._test = { host = host, pool = FL, mv = mv, layout = L, faces = FACE }
  buildHeld()
  buildLedger()
  -- (opened from a notification about a pawn: straight to the ones held; from the lobby's Ledger: the Ledger)
  local resume = ctx.resume and ctx.resume.state
  if type(resume) == "table" and resume.game == "cage" and resume.tab == "held" then
    st.tab, st.sub, mv.tab, mv.sub = 3, 2, 3, 2
    greet()
  elseif ctx.casinoArg == "ledger" then
    -- (the lobby's R, its feed's LEDGER)
    st.tab, mv.tab = 4, 4
    greet()
  else
    -- (hello, until something's done; then the tab's own line is what it comes back to)
    greet()
    say(T("cage.say.hello"), FACE.hello, false, REST_T)
  end
  return W
end
