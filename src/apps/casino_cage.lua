-- The Cage: R//OCKET.EXE's cashier (the model is src/cage.lua, env.cage; the chips src/casino.lua). Persian keeps
-- the window -- a PMD portrait behind a teller's bars (src/pmd_data.lua's "53p"), its face and its words in a bubble
-- following what's done -- and four tabs beside it (over them when there's no room across):
--   Cash       R-Chips bought with Pokédollars (1 R-Chip = ₽10) or cashed back for the Cage's cut: the two wallets,
--              an amount stepped through STEPS, Buy / Cash Out / All tiles saying what goes and what comes back
--   Valuables  the Bag's Nuggets, Pearls, Star Pieces ... each at 60% of its price in chips: a list and the chosen
--              one on a velvet tray with a count, the total and Trade
--   Pawn       a Pokémon from the party or a box for its R-Bay worth in chips: a list and the chosen one on a lit
--              stand, appraised (A twice: the second says yes); and the ones in the Cage (SELECT between them),
--              each behind bars with its claim ticket, bought back in chips or Pokédollars before their week ends
--   Ledger     every chip that moved, newest first (Cs.ledger), a tag for each kind, and what the list adds up to
-- Drawn in R//OCKET.EXE's colours (Ck.ROCKET) on chamfered panels, held in every theme.
--   buttons  L / R a tab; the pad a row, an amount, a box, a way to pay; A does it; SELECT pawn | in the Cage; B back
--   touch    a tab, a row, the arrows, the tiles and buttons, the cashier; the wheel scrolls a list
--
--   window(ctx, env) -> win (hosted by src/apps/casino.lua; env.cage, env.casino, env.gts, env.bx)
-- Hit args 6000..6999. Words are made when they change (an action, a list rebuilt, the minute turning), never in a
-- draw; nothing in a draw makes a table or a closure.

local floor, max, min, abs, sin = math.floor, math.max, math.min, math.abs, math.sin

local TABS = { "cash", "valuables", "pawn", "ledger" }
local TAB_KEY = { "cage.tab.cash", "cage.tab.valuables", "cage.tab.pawn", "cage.tab.ledger" }
local STEPS = { 10, 50, 100, 500, 1000, 5000, 10000 }
local A = { TAB = 6000, DOWN = 6010, UP = 6011, BUY = 6012, SELL = 6013, ALL = 6014, QDOWN = 6020, QUP = 6021,
            TRADE = 6022, SUB = 6030, BPREV = 6033, BNEXT = 6034, PAWN = 6040, BYCHIPS = 6041, BYCASH = 6042,
            CASHIER = 6050, VROW = 6100, PROW = 6200, HROW = 6500, LROW = 6600 }
-- the lists: valuables, the Pokémon to pawn, the ones held, the ledger
local L_VAL, L_PAWN, L_HELD, L_LEDGER = 1, 2, 3, 4
local ROW_H = 12
local FACE_T = 4.5       -- seconds a face other than the tab's stays
local PORTRAIT = "53p"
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
-- a ledger entry's tag: its word, its colour
local TAG = { buy = "ledger.tag.buy", cash = "ledger.tag.cash", round = "ledger.tag.round", trade = "ledger.tag.trade",
              pawn = "ledger.tag.pawn", redeem = "ledger.tag.redeem", forfeit = "ledger.tag.forfeit", prize = "ledger.tag.prize" }
local TAG_C = { buy = { 34, 160, 84 }, cash = { 200, 120, 10 }, round = { 70, 110, 190 }, trade = { 170, 110, 30 },
                pawn = { 190, 26, 48 }, redeem = { 34, 160, 84 }, forfeit = { 96, 102, 120 }, prize = { 150, 90, 220 } }
-- the window's colours past the kit's palette
local WALL_TOP, WALL_FOOT = { 70, 18, 32 }, { 18, 8, 14 }
local BRASS_TOP, BRASS_FOOT = { 250, 196, 90 }, { 150, 96, 24 }
local VELVET_TOP, VELVET_FOOT = { 110, 20, 40 }, { 46, 8, 18 }
local NOTE, NOTE_DARK = { 70, 170, 110 }, { 30, 100, 60 }

local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Cs, Cg, T = env.K, env.casino, env.cage, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  if not (Cg and Cs) then return nil end
  local C, RK, Bx, Gx = Ck.C, Ck.ROCKET, env.bx, env.gts
  local W = { title = "The Cage", look = Ck.STAGE.cage or Ck.STAGE.lobby }
  local function session() return ctx.session or (env.session and env.session()) end
  local function now() return env.now and env.now() or 0 end
  local se = Ck.se
  if env.prewarm then
    for _, group in ipairs(SOUNDS) do pcall(env.prewarm, group[2], group[1]) end
  end
  local qtyText = K.textCache(function(n) return T.f("cage.have", n) end)
  local cutText = T.f("cage.cut", floor(Cs.CUT * 100 + 0.5))

  local st = { tab = 1, focus = 1, col = 1, step = 3, qty = 1, sub = 1, box = 0, armed = false,
               cur = { 1, 1, 1, 1 }, top = { 0, 0, 0, 0 }, tickAt = -1, minute = -1, head = false, heldN = -1,
               boxName = "", heldT = "", lastT = "", tagW = 0, body = nil,
               -- what the cashier says: the words, the face, since when, whether it's a no; the face it rests on
               say = { text = "", face = "Normal", t = -10, bad = false, rest = "Normal" },
               sums = { bought = 0, cashed = 0, tables = 0 } }
  W.state = st
  -- the motion (numbers): the tabs' thumbs, each list's cursor and scroll gliding, the wallets rolling, a picture's pop
  local mv = { lastT = false, dt = 0, tab = 1, sub = 1, top = { 0, 0, 0, 0 }, cur = { 1, 1, 1, 1 }, chips = false,
               cash = false, picAt = -10, picOf = false }
  local vis = { 5, 5, 5, 5 }
  local vals, cands, held, ledger = {}, {}, {}, {}
  local zoom = 1
  local LISTS = { vals, cands, held, ledger }
  -- the layout, made each frame (numbers): the booth beside the tabs, or over them
  local L = { side = true, up = false, bx = 0, by = 0, bw = 0, bh = 0, cx = 0, cy = 0, cw = 0, ch = 0 }

  -- ------- what the cashier says (from actions only: the words are made there)
  local function say(text, face, bad)
    local s = st.say
    s.text, s.face, s.t, s.bad = text or "", face or "Normal", now(), bad == true
  end
  local function rest(text, face)
    st.say.rest = face or "Normal"
    say(text, face)
  end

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
                                sp = tonumber(mon.species or mon.speciesId) or mon.species,
                                levelT = T.f("boxes.level", tonumber(mon.level) or 1), offer = offer,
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
                  cost = Cg.costOf(p), cash = Cg.cashCostOf(p) }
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
      elseif KIND[e.kind] then title = T.f(KIND[e.kind], e.name or "?")
      else title = tostring(e.kind) end
      local tickets, chips = tonumber(e.tickets) or 0, tonumber(e.chips) or 0
      if e.kind == "buy" then sums.bought = sums.bought + chips
      elseif e.kind == "cash" then sums.cashed = sums.cashed - chips
      elseif e.kind == "round" then sums.tables = sums.tables + chips end
      local tag = TAG[e.kind] and T(TAG[e.kind]) or tostring(e.kind)
      ledger[i] = { title = title, whenT = agoText(t - (tonumber(e.t) or t)), chips = chips, yen = tonumber(e.yen) or 0,
                    tag = tag, tagC = TAG_C[e.kind] or TAG_C.forfeit,
                    ticketsT = tickets ~= 0 and T.f("ledger.tickets", (tickets > 0 and "+" or "") .. tostring(tickets)) or nil }
    end
    st.tagW = 0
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
    if tab == "cash" then rest(T("cage.say.cash"), "Normal")
    elseif tab == "valuables" then
      local any = false
      for _, r in ipairs(vals) do if r.have > 0 then any = true end end
      if any then rest(T("cage.say.valuables"), "Inspired") else rest(T("cage.say.noValuables"), "Sigh") end
    elseif tab == "pawn" then
      if st.sub == 1 then rest(T("cage.say.pawn"), "Normal")
      elseif #held > 0 then rest(T("cage.say.held"), "Happy")
      else rest(T("cage.say.noHeld"), "Normal") end
    else rest(T("cage.say.ledger"), "Normal") end
  end

  -- ------- actions
  local function coins(n)
    local cx = L.bx + (L.side and L.bw / 2 or 14)
    Ck.burst(cx, L.by + (L.side and L.bh * 0.5 or L.bh * 0.6), n)
  end
  local function fail(why)
    say(T("reason.cage." .. tostring(why)), "Worried", true)
    se("ui.deny")
  end
  local function buy()
    local s = session()
    local n = STEPS[st.step]
    local ok, why = Cg.buy(s, n)
    if not ok then return fail(why) end
    se("ui.money")
    say(T.f("cage.say.bought", n), "Happy")
    coins(10)
    buildLedger()
  end
  local function sell(all)
    local s = session()
    local n = all and (s and Cs.money(s) or 0) or STEPS[st.step]
    if n <= 0 then return fail("chips") end
    local ok, why = Cg.sell(s, n)
    if not ok then return fail(why) end
    se("ui.money")
    say(T.f("cage.say.cashed", n), all and "Surprised" or "Sigh")
    buildLedger()
  end
  local function trade()
    local r = vals[st.cur[L_VAL]]
    if not r then return end
    if r.have <= 0 then return fail("gone") end
    local ok, got = Cg.trade(session(), r.id, st.qty)
    if not ok then return fail(got) end
    se("ui.money")
    say(T.f("cage.say.traded", got), "Joyous")
    coins(14)
    buildVals()
    buildLedger()
  end
  local function pawn()
    local r = cands[st.cur[L_PAWN]]
    if not r then return end
    if not r.offer then
      say(r.why or T("reason.cage.invalid"), "Worried", true)
      return se("ui.deny")
    end
    -- (the first A asks, the second pawns)
    if st.armed ~= r.mon then
      st.armed = r.mon
      say(T.f("cage.say.sure", r.name), "Surprised")
      return se("ui.click")
    end
    st.armed = false
    local ok, chips = Cg.pawn(session(), r.addr)
    if not ok then return fail(chips) end
    se("ui.money")
    say(T.f("cage.say.pawned", r.name), "Joyous")
    coins(16)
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
    say(T.f(where == "pc" and "cage.say.backPc" or "cage.say.back", r.name), "Happy")
    buildHeld()
    buildCands()
    buildLedger()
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
    st.cur[L_PAWN], st.top[L_PAWN], st.armed = 1, 0, false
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
    if arg == A.CASHIER then greet(); return se("ui.click") end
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
    st.top[k] = max(0, min(max(0, #LISTS[k] - vis[k]), st.top[k] - dy / ROW_H))
  end

  function W.hints()
    local tab = TABS[st.tab]
    if tab == "pawn" and st.sub == 2 then return T.list(HINTS.held) end
    return T.list(HINTS[tab])
  end

  function W.close() st.armed = false end

  -- ------- drawing (no tables made here)

  local function G() return K.graphics() end
  local function panel(b, a)
    Ck.chamfer(b, 2.4, RK.gunmetal, 0.9 * (a or 1), RK.slate, 0.9 * (a or 1))
  end
  local function caption(text, x, y, w, size, c)
    K.text(text, x, y, K.fit(text, size or 3.6, w), c or RK.ash)
  end
  -- a track of tabs (n of them), its thumb gliding to `shown`: a dark chamfered well, the thumb in crimson
  local function track(x, y, w, h, n, shown, base, k1, k2, k3, k4)
    local sw = w / n
    Ck.chamfer(K.R(x, y, w, h), 2, RK.obsidian, 0.92, RK.slate, 0.9)
    Ck.chamfer(K.R(x + (shown - 1) * sw + 0.6, y + 0.6, sw - 1.2, h - 1.2), 1.6, RK.crimson, 1)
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
  -- a list's frame: the cursor's band gliding, the rows clipped
  local function listStart(k, x, y, w, h)
    vis[k] = max(1, floor(h / ROW_H))
    st.top[k] = max(0, min(st.top[k], max(0, #LISTS[k] - vis[k])))
    mv.top[k] = K.approach(mv.top[k], st.top[k], mv.dt, 20)
    mv.cur[k] = K.approach(mv.cur[k], st.cur[k], mv.dt, 22)
    K.scissor(K.R(x, y, w, h))
    if #LISTS[k] > 0 then
      Ck.chosen(K.R(x + 0.5, y + (mv.cur[k] - 1 - mv.top[k]) * ROW_H + 0.3, w - 1, ROW_H - 0.6), 1.6, 0.34)
    end
    return mv.top[k]
  end
  local function listEnd(k, x, y, w, h)
    K.scissor(st.body)
    K.scrollbar(x + w, y, h, mv.top[k], vis[k], #LISTS[k])
  end
  -- an amount of chips with its sign, right-aligned at x
  local function signed(n, x, y, size)
    if n == 0 then return end
    local c = n > 0 and RK.green or RK.crimson
    local mw = Ck.money(abs(n), x, y, size, c, "right")
    local sign = n > 0 and "+" or "-"
    K.text(sign, x - mw - K.width(sign, size) - size * 0.3, y, size, c)
  end
  -- an amount's size, made to fit a width
  local function fitMoney(n, size, w)
    local mw = Ck.moneyW(n, size)
    return mw > w and size * w / mw or size
  end
  -- a stepper: a well, two arrows, what's chosen in the middle (chips, or a count when `count`)
  local function stepper(b, n, count, focused, down, up)
    Ck.well(b, 2.6)
    if focused then Ck.focus(b, 2.6) end
    local aw = min(10, b[3] * 0.22)
    K.chevron(b[1] + aw / 2, b[2] + b[4] / 2, min(2.6, b[4] * 0.26), C.gold, -1)
    K.chevron(b[1] + b[3] - aw / 2, b[2] + b[4] / 2, min(2.6, b[4] * 0.26), C.gold, 1)
    local fs = min(6.2, b[4] * 0.6)
    if count then K.bold(qtyText(n), b[1], b[2] + (b[4] - fs) / 2 - fs * 0.1, fs, RK.white, "center", b[3])
    else
      fs = fitMoney(n, fs, b[3] - aw * 2)
      Ck.money(n, b[1] + b[3] / 2, b[2] + (b[4] - fs) / 2 - fs * 0.08, fs, RK.amber, "center")
    end
    K.addHit(K.R(b[1], b[2], b[3] / 2, b[4]), "win", down)
    K.addHit(K.R(b[1] + b[3] / 2, b[2], b[3] / 2, b[4]), "win", up)
  end

  -- ------- the booth: Persian behind the bars, the counter, the bubble
  -- (the window is the portrait's size: PMD's portraits come with their own backdrop, one per face)
  local function window(x, y, ps)
    local s = st.say
    local t = now()
    local face = (t - s.t < FACE_T) and s.face or s.rest
    local w, h = ps + 5, ps + 7
    Ck.chamfer(K.R(x, y, w, h), 3, RK.gunmetal, 1, RK.crimson, 0.9)
    local inner = K.R(x + 2.5, y + 2.5, ps, ps)
    K.grad(inner, 0, WALL_TOP, WALL_FOOT)
    if not Ck.portrait(PORTRAIT, face, inner[1], inner[2], ps, 1) then
      K.bold("?", inner[1], inner[2] + ps / 2 - 4, 8, RK.ash, "center", ps)
    end
    -- (a new face: a flash that fades)
    local e = min(1, (t - s.t) / 0.25)
    if e < 1 then
      K.col(C.white, (1 - e) * 0.35)
      K.box("fill", inner, 0)
    end
    -- (the grille over the window's top, clear of the face)
    local gh = ps * 0.26
    Ck.bars(K.R(inner[1], inner[2], ps, gh), max(3, floor(ps / 8)), 0.9)
    K.grad(K.R(inner[1], inner[2] + gh - 0.6, ps, 1.6), 0, RK.ash, RK.slate)
    -- (the counter under the window, the slot in it)
    local cy = y + h - 4
    K.grad(K.R(x - 1.5, cy, w + 3, 4), 0.8, BRASS_TOP, BRASS_FOOT)
    K.col(RK.obsidian, 0.85)
    K.box("fill", K.R(x + w * 0.3, cy + 1.3, w * 0.4, 1.4), 0.6)
    Ck.brackets(K.R(x - 1.2, y - 1.2, w + 2.4, h + 2.4), 3, RK.amber, 0.7)
    K.addHit(K.R(x, y, w, h), "win", A.CASHIER)
    return w, h
  end
  -- the bubble: its tail up to (tailX, tailY), or -- tailY nil -- left at the height tailX
  local function bubble(x, y, w, h, tailX, tailY)
    local s = st.say
    local a = min(1, (now() - s.t) / 0.15)
    Ck.chamfer(K.R(x, y, w, h), 2.4, RK.obsidian, 0.94, s.bad and RK.crimson or RK.amber, 0.8)
    local g = G()
    K.col(RK.obsidian, 0.94)
    if tailY then
      g.polygon("fill", K.X(tailX - 2.2), K.Y(y + 0.2), K.X(tailX + 2.2), K.Y(y + 0.2), K.X(tailX), K.Y(tailY))
    else
      g.polygon("fill", K.X(x + 0.2), K.Y(tailX - 2.2), K.X(x + 0.2), K.Y(tailX + 2.2), K.X(x - 2.6), K.Y(tailX))
    end
    K.text(s.text, x + 3, y + 2.4, w < 60 and 3.4 or 3.8, RK.white, "left", w - 6, a)
  end
  -- (about how tall the bubble's words are: their lines by width, a little spare for the breaks)
  local function sayH(w)
    local fs = w < 60 and 3.4 or 3.8
    local n = math.ceil(K.width(st.say.text, fs) * 1.12 / max(1, w - 6))
    return max(1, n) * fs * 1.3 + 5
  end
  local function drawBooth()
    local x, y, w, h = L.bx, L.by, L.bw, L.bh
    if L.side then
      local ps = floor(min(w - 7, h * 0.56))
      -- (the plate over the window)
      local word = T("cage.cashier")
      local pw = min(w - 6, K.width(word, 3.2) + 8)
      local _, wh = window(x + (w - ps - 5) / 2, y + 6, ps)
      Ck.chamfer(K.R(x + (w - pw) / 2, y, pw, 5.4), 1.4, RK.crimson, 1, BRASS_TOP, 0.9)
      K.bold(word, x, y + 1, 3.2, RK.white, "center", w)
      bubble(x, y + 6 + wh + 4, w, min(h - wh - 10, sayH(w)), x + w / 2, y + 6 + wh + 1)
    else
      local ps = h - 7
      local ww = window(x, y, ps)
      bubble(x + ww + 5, y + 1, w - ww - 5, h - 2, y + h / 2, nil)
    end
  end

  -- ------- Cash: the two wallets, the amount, the tiles
  -- a tile: its title, what goes -> what comes (each in Pokédollars when its `Cash`), its look
  local function tile(b, title, fromCash, fromN, toCash, toN, fill, ink, focused, arg, off)
    local a = off and 0.4 or 1
    Ck.chamfer(b, 2.4, fill, 0.95 * a, BRASS_TOP, (focused and 0.9 or 0.25) * a)
    K.slash(b, 0.08 * a, 0.06)
    local fs = K.fit(title, min(4.8 * zoom, b[4] * 0.3), b[3] - 4)
    K.bold(title, b[1], b[2] + 2, fs, ink, "center", b[3], a)
    if fromN then
      local size = min(3.8 * zoom, b[4] * 0.24)
      local w1 = fromCash and Ck.cashW(fromN, size) or Ck.moneyW(fromN, size)
      local w2 = toCash and Ck.cashW(toN, size) or Ck.moneyW(toN, size)
      local total = w1 + 6 + w2
      if total > b[3] - 3 then
        local k = (b[3] - 3) / total
        size, w1, w2, total = size * k, w1 * k, w2 * k, b[3] - 3
      end
      local lx = b[1] + (b[3] - total) / 2
      local ly = b[2] + b[4] - size - 2.6
      if fromCash then Ck.cash(fromN, lx, ly, size, ink) else Ck.money(fromN, lx, ly, size, ink) end
      K.chevron(lx + w1 + 3, ly + size * 0.55, size * 0.4, ink, 1, a)
      if toCash then Ck.cash(toN, lx + w1 + 6, ly, size, ink) else Ck.money(toN, lx + w1 + 6, ly, size, ink) end
    end
    if focused then Ck.focus(b, 1.2) end
    if not off then K.addHit(b, "win", arg) end
  end
  local function drawCash(x, y, w, h)
    local s = session()
    local chips, cash = s and Cs.money(s) or 0, s and Cs.cash(s) or 0
    mv.chips = Ck.roll(mv.chips or chips, chips, mv.dt)
    mv.cash = Ck.roll(mv.cash or cash, cash, mv.dt)
    -- (everything grows with the room there is -- an upright screen's height -- and the group sits a little high in it)
    -- (upright: the wallets one over the other, full width)
    local upright = L.up and h >= 140
    local z = max(1, min(1.5, h / 115, w / (upright and 125 or 150)))
    zoom = z
    local cardH, amountH, tileH = 22 * z, 17 * z, min(24 * z, max(17, h * 0.24))
    local cardsH = upright and cardH * 2 + 3 or cardH
    local total = cardsH + 4 + amountH + 4 + tileH + 7
    local oy = y + max(0, (h - total) * 0.4)
    -- the wallets
    local half = upright and w or (w - 3) / 2
    local tx0 = 17 * z
    for k = 1, 2 do
      local b = upright and K.R(x, oy + (k - 1) * (cardH + 3), w, cardH) or K.R(x + (k - 1) * (half + 3), oy, half, cardH)
      panel(b)
      Ck.brackets(b, 2.6, RK.amber, 0.45)
      local tx = b[1] + tx0
      if k == 1 then
        Ck.chips(b[1] + 8.5 * z, b[2] + cardH - 3.5 * z, 4 * z, chips, 5)
        caption(T("cage.chips"), tx, b[2] + 3 * z, half - tx0 - 3, 3.6 * z)
        local shown = floor(mv.chips + 0.5)
        Ck.money(shown, tx, b[2] + 8.6 * z, fitMoney(shown, 7.4 * z, half - tx0 - 3), RK.amber)
      else
        -- (a banknote)
        local nb = K.R(b[1] + 3 * z, b[2] + cardH / 2 - 4.5 * z, 11 * z, 9 * z)
        K.grad(nb, 1, NOTE, NOTE_DARK)
        K.ring(K.R(nb[1] + 1, nb[2] + 1, nb[3] - 2, nb[4] - 2), 0.6, C.white, 0.5, 0.4)
        G().circle("line", K.X(nb[1] + nb[3] / 2), K.Y(nb[2] + nb[4] / 2), 2 * z * K.sc)
        caption(T("cage.cash"), tx, b[2] + 3 * z, half - tx0 - 3, 3.6 * z)
        local shown = floor(mv.cash + 0.5)
        local fs = min(6.4 * z, 6.4 * z * (half - tx0 - 3) / max(1, Ck.cashW(shown, 6.4 * z)))
        Ck.cash(shown, tx, b[2] + 9.2 * z, fs, RK.white)
      end
    end
    -- the amount
    local ay = oy + cardsH + 4
    local n = STEPS[st.step]
    local cap = 3.8 * z
    caption(T("cage.amount"), x + 1, ay, w - 2, cap, RK.white)
    stepper(K.R(x, ay + cap * 1.42, w, amountH - cap * 1.42), n, false, st.focus == 1, A.DOWN, A.UP)
    -- the tiles
    local ty = ay + amountH + 4
    local allW = min(34 * z, w * 0.22)
    local tw = (w - allW - 6) / 2
    tile(K.R(x, ty, tw, tileH), T("cage.buyTile"), true, n * Cs.RATE, false, n, RK.crimson, RK.white,
      st.focus == 2 and st.col == 1, A.BUY, cash < n * Cs.RATE)
    tile(K.R(x + tw + 3, ty, tw, tileH), T("cage.sellTile"), false, n, true, Cs.cashFor(n), RK.amber, RK.obsidian,
      st.focus == 2 and st.col == 2, A.SELL, chips < n)
    tile(K.R(x + tw * 2 + 6, ty, allW, tileH), T("cage.sellAll"), false, nil, false, nil, RK.slate, RK.white,
      st.focus == 2 and st.col == 3, A.ALL, chips <= 0)
    -- the rate and the cut
    local fy = ty + tileH + 2.6
    local rs = 3.6 * z
    if fy + rs <= y + h + 1 then
      local mw = Ck.money(1, x + 1, fy, rs, RK.white)
      K.text("=", x + 2 + mw, fy, rs, RK.ash)
      local cw = Ck.cash(Cs.RATE, x + 2 + mw + K.width("=", rs) + 1, fy, rs, RK.white)
      local lx = x + 5 + mw + K.width("=", rs) + cw
      K.text(cutText, lx, fy + 0.2, K.fit(cutText, rs * 0.95, x + w - lx), RK.ash)
    end
  end

  -- ------- Valuables: the list, the tray
  local function valuableRow(r, lx, ry, lw)
    local on = r.have > 0
    if env.itemIcon then pcall(env.itemIcon, r.id, lx + 1.5, ry + 0.5, 11, on and 1 or 0.45) end
    local mw = Ck.moneyW(r.each, 4.4)
    K.text(r.name, lx + 15, ry + 3.2, K.fit(r.name, 4.6, lw - mw - 34), on and RK.white or RK.ash)
    K.text(r.haveT, lx + lw - mw - 18, ry + 3.6, 3.8, RK.ash, "right", 12)
    Ck.money(r.each, lx + lw - 3, ry + 3.2, 4.4, on and RK.amber or RK.ash, "right")
  end
  local function tray(b)
    local r = vals[st.cur[L_VAL]]
    Ck.chamfer(b, 3, VELVET_FOOT, 0.95, BRASS_TOP, 0.5)
    K.grad(K.R(b[1] + 2, b[2] + 2, b[3] - 4, b[4] * 0.55), 2, VELVET_TOP, VELVET_FOOT, 0.8)
    Ck.brackets(b, 3, RK.amber, 0.6)
    if not r then return end
    local tall = b[4] >= 60
    local icon = tall and min(26, b[3] * 0.4) or min(22, b[4] - 6)
    local ix = tall and b[1] + (b[3] - icon) / 2 or b[1] + 4
    local iy = b[2] + 4
    Ck.glow(ix + icon / 2, iy + icon / 2, icon * 0.9, icon * 0.7, RK.amber, 0.3)
    K.col(C.black, 0.3)
    G().ellipse("fill", K.X(ix + icon / 2), K.Y(iy + icon - 0.5), icon * 0.4 * K.sc, icon * 0.1 * K.sc)
    if env.itemIcon then pcall(env.itemIcon, r.id, ix, iy, icon, r.have > 0 and 1 or 0.5) end
    local tx, tw = tall and b[1] + 3 or ix + icon + 4, tall and b[3] - 6 or b[3] - icon - 11
    local ty = tall and iy + icon + 2 or b[2] + 3
    K.bold(r.name, tx, ty, K.fit(r.name, 4.8, tw), RK.white, tall and "center" or "left", tw)
    local ew = Ck.moneyW(r.each, 3.8) + K.width(T("cage.each"), 3.6) + 2
    local ex = tall and tx + (tw - ew) / 2 or tx
    local mw = Ck.money(r.each, ex, ty + 6, 3.8, RK.amber)
    K.text(T("cage.each"), ex + mw + 1.6, ty + 6.2, 3.6, RK.ash)
    -- the count and the total; Trade under them (beside them when the tray is short)
    local by = b[2] + b[4] - 11.5
    local sy = tall and by - 12 or by
    local qw = min(30, tw * 0.45)
    stepper(K.R(tx, sy, qw, 10), st.qty, true, false, A.QDOWN, A.QUP)
    local total = r.each * st.qty
    local bw = tall and tw or min(40, tw - qw - 4)
    local room = tall and tw - qw - 4 or tw - qw - bw - 8
    local tsz = fitMoney(total, 5.6, room)
    Ck.money(total, tall and tx + tw or tx + qw + 4, sy + (10 - tsz) / 2, tsz, RK.amber, tall and "right" or nil)
    Ck.button(K.R(tall and tx or b[1] + b[3] - bw - 4, by, bw, 10), T("cage.trade"), "red", true, A.TRADE, r.have <= 0)
  end
  local function drawValuables(x, y, w, h)
    if #vals == 0 then
      panel(K.R(x, y, w, h))
      K.text(T("cage.noValuables"), x + 8, y + h / 2 - 6, 4, RK.ash, "center", w - 16)
      return
    end
    local side = w >= 150
    local stack = not side and h >= 120
    local tb
    if side then
      local tw = floor(w * 0.4)
      tb = K.R(x + w - tw, y, tw, h)
      w = w - tw - 3
    elseif stack then
      tb = K.R(x, y, w, 44)
      y, h = y + 47, h - 47
    else
      tb = K.R(x, y + h - 26, w, 26)
      h = h - 29
    end
    panel(K.R(x, y, w, h))
    local lx, ly, lw, lh = x + 2, y + 2, w - 5, h - 4
    local top = listStart(L_VAL, lx, ly, lw, lh)
    local clip = K.R(lx, ly, lw, lh)
    for i = floor(top) + 1, min(#vals, floor(top) + vis[L_VAL] + 1) do
      local ry = ly + (i - 1 - top) * ROW_H
      valuableRow(vals[i], lx, ry, lw)
      K.addHit(K.R(lx, ry, lw, ROW_H), "win", A.VROW + i, clip)
    end
    listEnd(L_VAL, lx, ly, lw, lh)
    tray(tb)
  end

  -- ------- Pawn: the list, the stand; the ones held, behind bars
  local function picture(sp, mon, x, y, size, a)
    if env.monPic then
      local ok, drawn = pcall(env.monPic, sp, x, y, size, a, mon)
      if ok and drawn ~= false then return end
    end
    if env.monIcon then pcall(env.monIcon, sp, x + size * 0.2, y + size * 0.2, size * 0.6, 0, 1, 1, 1, a) end
  end
  local function stand(b)
    local r = cands[st.cur[L_PAWN]]
    Ck.chamfer(b, 3, RK.gunmetal, 0.95, RK.slate, 0.9)
    Ck.grid(K.R(b[1] + 1, b[2] + 1, b[3] - 2, b[4] - 2), 5, RK.slate, 0.25)
    Ck.brackets(b, 3, RK.amber, 0.6)
    if not r then
      K.text(T("cage.pick"), b[1] + 4, b[2] + b[4] / 2 - 4, 3.8, RK.ash, "center", b[3] - 8)
      return
    end
    local tall = b[4] >= 64
    local ps = tall and min(b[3] - 16, b[4] * 0.42) or b[4] - 8
    local px = tall and b[1] + (b[3] - ps) / 2 or b[1] + 4
    local py = b[2] + 3
    if mv.picOf ~= r.mon then mv.picOf, mv.picAt = r.mon, now() end
    local e = K.outBack(min(1, (now() - mv.picAt) / 0.3))
    -- (the spotlight, the stand)
    Ck.glow(px + ps / 2, py + ps * 0.5, ps * 0.8, ps * 0.7, r.offer and RK.amber or RK.ash, 0.28)
    K.col(C.black, 0.35)
    G().ellipse("fill", K.X(px + ps / 2), K.Y(py + ps - 1), ps * 0.38 * K.sc, ps * 0.09 * K.sc)
    local sz = ps * (0.85 + 0.15 * e)
    picture(r.sp, r.mon, px + (ps - sz) / 2, py + ps - sz, sz, r.offer and 1 or 0.5)
    local tx, tw = tall and b[1] + 3 or px + ps + 4, tall and b[3] - 6 or b[3] - ps - 10
    local ty = tall and py + ps + 2 or b[2] + 3
    local al = tall and "center" or "left"
    K.bold(r.name, tx, ty, K.fit(r.name, 4.8, tw), RK.white, al, tw)
    K.text(r.levelT, tx, ty + 5.8, 3.6, RK.ash, al, tw)
    local by = b[2] + b[4] - 12
    if r.offer then
      local word = T("cage.appraised")
      caption(word, tall and tx + (tw - min(tw, K.width(word, 3.6))) / 2 or tx, ty + 11, tw)
      local sz2 = fitMoney(r.offer, 6.2, tw)
      Ck.money(r.offer, tall and tx + tw / 2 or tx, ty + 15.4, sz2, RK.amber, tall and "center" or nil)
    else
      K.text(r.why or "", tx, ty + 11, 3.6, RK.crimson, al, tw)
    end
    local armed = st.armed == r.mon
    local bw = tall and tw or min(44, tw)
    Ck.button(K.R(tall and tx or b[1] + b[3] - bw - 4, by, bw, 10), armed and T("cage.confirm") or T("cage.pawn"), "red",
      true, A.PAWN, not r.offer)
  end
  local function candRow(r, i, lx, ry, lw, frame)
    local a = r.offer and 1 or 0.45
    if env.monIconOf then pcall(env.monIconOf, r.mon, lx + 0.5, ry, 12, i == st.cur[L_PAWN] and frame or 0, a) end
    K.text(r.name, lx + 15, ry + 1.2, K.fit(r.name, 4.4, lw - 50), r.offer and RK.white or RK.ash)
    if r.why then K.text(r.why, lx + 15, ry + 6.6, K.fit(r.why, 3.2, lw - 18), RK.crimson)
    else K.text(r.levelT, lx + 15, ry + 6.6, 3.2, RK.ash) end
    if r.offer then Ck.money(r.offer, lx + lw - 3, ry + 3.4, 4.4, RK.amber, "right") end
    if st.armed and st.armed == r.mon then
      K.ring(K.R(lx + 0.5, ry + 0.3, lw - 1, ROW_H - 0.6), 1.6, RK.crimson, 0.6 + 0.4 * K.pulse(), 0.6)
    end
  end
  local function drawPawnList(x, y, w, h, clock)
    local side = w >= 150
    local stack = not side and h >= 120
    local sb
    if side then
      local sw = floor(w * 0.4)
      sb = K.R(x + w - sw, y, sw, h)
      w = w - sw - 3
    elseif stack then
      sb = K.R(x, y, w, 44)
      y, h = y + 47, h - 47
    else
      sb = K.R(x, y + h - 26, w, 26)
      h = h - 29
    end
    panel(K.R(x, y, w, h))
    -- (which box: the party or one of the PC's)
    K.chevron(x + 4, y + 4.6, 2.4, C.gold, -1)
    K.chevron(x + w - 4, y + 4.6, 2.4, C.gold, 1)
    K.bold(st.boxName, x + 8, y + 2, K.fit(st.boxName, 4.4, w - 16), RK.white, "center", w - 16)
    K.addHit(K.R(x, y, w / 3, 9), "win", A.BPREV)
    K.addHit(K.R(x + w * 2 / 3, y, w / 3, 9), "win", A.BNEXT)
    local lx, ly, lw, lh = x + 2, y + 10, w - 5, h - 12
    local top = listStart(L_PAWN, lx, ly, lw, lh)
    local clip = K.R(lx, ly, lw, lh)
    local frame = floor(clock * 3) % 2
    for i = floor(top) + 1, min(#cands, floor(top) + vis[L_PAWN] + 1) do
      local ry = ly + (i - 1 - top) * ROW_H
      candRow(cands[i], i, lx, ry, lw, frame)
      K.addHit(K.R(lx, ry, lw, ROW_H), "win", A.PROW + i, clip)
    end
    if #cands == 0 then K.text(T("gts.emptyBox"), lx, ly + lh / 2 - 3, 4, RK.ash, "center", lw) end
    listEnd(L_PAWN, lx, ly, lw, lh)
    stand(sb)
  end
  -- a pawn behind bars, its claim ticket, the two ways to pay
  local function cage(b)
    local r = held[st.cur[L_HELD]]
    Ck.chamfer(b, 3, RK.gunmetal, 0.95, RK.crimson, 0.7)
    Ck.brackets(b, 3, RK.amber, 0.6)
    if not r then
      K.text(T("cage.emptyHeld"), b[1] + 4, b[2] + b[4] / 2 - 6, 3.8, RK.ash, "center", b[3] - 8)
      return
    end
    local tall = b[4] >= 64
    -- (the two ways to pay one over the other when they don't fit across: the picture leaves them room)
    local stacked = tall and K.width(T("cage.payCash"), 4.4) + 6 > (b[3] - 8) / 2
    local ps = tall and min(b[3] - 16, b[4] * 0.4, b[4] - (stacked and 25 or 19) - 21) or b[4] - 8
    local cb = K.R(tall and b[1] + (b[3] - ps - 6) / 2 or b[1] + 3, b[2] + 3, ps + 6, ps + 4)
    K.grad(cb, 1, WALL_TOP, WALL_FOOT)
    if mv.picOf ~= r.p then mv.picOf, mv.picAt = r.p, now() end
    local e = K.outBack(min(1, (now() - mv.picAt) / 0.3))
    local sz = ps * (0.85 + 0.15 * e)
    K.scissor(cb)
    picture(r.sp, r.mon, cb[1] + 3 + (ps - sz) / 2, cb[2] + cb[4] - sz - 0.5, sz, 1)
    Ck.bars(cb, max(3, floor(cb[3] / 6)), 0.9)
    K.scissor(st.body)
    K.col(RK.slate)
    K.box("fill", K.R(cb[1] - 0.6, cb[2] - 0.6, cb[3] + 1.2, 1.4), 0)
    K.box("fill", K.R(cb[1] - 0.6, cb[2] + cb[4] - 0.8, cb[3] + 1.2, 1.4), 0)
    -- (the claim ticket)
    local tx, tw = tall and b[1] + 3 or cb[1] + cb[3] + 4, tall and b[3] - 6 or b[3] - cb[3] - 10
    local ty = tall and cb[2] + cb[4] + 2 or b[2] + 3
    local al = tall and "center" or "left"
    K.bold(r.name, tx, ty, K.fit(r.name, 4.8, tw), RK.white, al, tw)
    K.text(r.leftT, tx, ty + 5.8, 3.8, r.soon and RK.amber or RK.ash, al, tw)
    local s = session()
    local w1, w2 = T("cage.payChips"), T("cage.payCash")
    local offC, offY = (s and Cs.money(s) or 0) < r.cost, (s and Cs.cash(s) or 0) < r.cash
    if stacked then
      -- (not room for both across: one over the other, each with its price beside it)
      local pw = max(Ck.moneyW(r.cost, 3.8), Ck.cashW(r.cash, 3.8)) + 3
      local by = b[2] + b[4] - 23
      Ck.money(r.cost, tx, by + 3, 3.8, RK.amber)
      Ck.cash(r.cash, tx, by + 14, 3.8, RK.white)
      Ck.button(K.R(tx + pw, by, tw - pw, 10), w1, "red", st.col == 1, A.BYCHIPS, offC)
      Ck.button(K.R(tx + pw, by + 11, tw - pw, 10), w2, "gold", st.col == 2, A.BYCASH, offY)
    else
      local bw = (tw - 2) / 2
      local by = b[2] + b[4] - 12
      local py = by - 5.4
      Ck.money(r.cost, tx + bw / 2, py, 3.8, RK.amber, "center")
      Ck.cash(r.cash, tx + bw + 2 + bw / 2, py, 3.8, RK.white, "center")
      Ck.button(K.R(tx, by, bw, 10), w1, "red", st.col == 1, A.BYCHIPS, offC)
      Ck.button(K.R(tx + bw + 2, by, bw, 10), w2, "gold", st.col == 2, A.BYCASH, offY)
    end
  end
  local function heldRow(r, i, lx, ry, lw, frame)
    if env.monIcon then pcall(env.monIcon, r.sp, lx + 0.5, ry, 12, i == st.cur[L_HELD] and frame or 0, 1, 1, 1, 1) end
    K.text(r.name, lx + 15, ry + 1.2, K.fit(r.name, 4.4, lw - 50), RK.white)
    K.text(r.leftT, lx + 15, ry + 6.6, 3.2, r.soon and RK.amber or RK.ash)
    Ck.money(r.cost, lx + lw - 3, ry + 3.4, 4.4, RK.amber, "right")
  end
  local function drawHeld(x, y, w, h, clock)
    local side = w >= 150
    local stack = not side and h >= 120
    local cb
    if side then
      local cw = floor(w * 0.46)
      cb = K.R(x + w - cw, y, cw, h)
      w = w - cw - 3
    elseif stack then
      cb = K.R(x, y, w, 56)
      y, h = y + 59, h - 59
    else
      cb = K.R(x, y + h - 30, w, 30)
      h = h - 33
    end
    panel(K.R(x, y, w, h))
    local lx, ly, lw, lh = x + 2, y + 2, w - 5, h - 4
    local top = listStart(L_HELD, lx, ly, lw, lh)
    local clip = K.R(lx, ly, lw, lh)
    local frame = floor(clock * 3) % 2
    for i = floor(top) + 1, min(#held, floor(top) + vis[L_HELD] + 1) do
      local ry = ly + (i - 1 - top) * ROW_H
      heldRow(held[i], i, lx, ry, lw, frame)
      K.addHit(K.R(lx, ry, lw, ROW_H), "win", A.HROW + i, clip)
    end
    for i = #held + 1, min(Cg.SLOTS, floor(top) + vis[L_HELD] + 1) do
      local ry = ly + (i - 1 - top) * ROW_H
      local sb = K.R(lx + 1, ry + 1, lw - 2, ROW_H - 2)
      Ck.chamfer(sb, 1.6, RK.obsidian, 0.5, RK.slate, 0.5)
      Ck.bars(K.R(sb[1] + 1, sb[2], 11, sb[4]), 3, 0.35)
      K.text(T("cage.free"), lx + 15, ry + 3.6, 3.6, RK.slate)
    end
    listEnd(L_HELD, lx, ly, lw, lh)
    cage(cb)
  end
  local function drawPawn(x, y, w, h, clock)
    mv.sub = K.approach(mv.sub, st.sub, mv.dt, 18)
    track(x, y, w, 8, 2, mv.sub, A.SUB, T("cage.pawnTab"), st.heldT)
    if st.sub == 1 then drawPawnList(x, y + 10, w, h - 10, clock)
    else drawHeld(x, y + 10, w, h - 10, clock) end
  end

  -- ------- Ledger: what it adds up to, the entries
  local function stat(b, word, n, signedN)
    panel(b)
    caption(word, b[1] + 3, b[2] + 2, b[3] - 6, 3.4)
    local fs = fitMoney(abs(n), 5, b[3] - 10)
    if signedN then
      if n == 0 then Ck.money(0, b[1] + b[3] - 3, b[2] + 7, fs, RK.ash, "right")
      else signed(n, b[1] + b[3] - 3, b[2] + 7, fs) end
    else Ck.money(n, b[1] + b[3] - 3, b[2] + 7, fs, RK.white, "right") end
  end
  local function drawLedger(x, y, w, h)
    if #ledger == 0 then
      panel(K.R(x, y, w, h))
      K.text(T("ledger.empty"), x + 8, y + h / 2 - 6, 4, RK.ash, "center", w - 16)
      return
    end
    local sums = st.sums
    local sw = (w - 6) / 3
    stat(K.R(x, y, sw, 14), T("ledger.stat.bought"), sums.bought, false)
    stat(K.R(x + sw + 3, y, sw, 14), T("ledger.stat.cashed"), sums.cashed, false)
    stat(K.R(x + sw * 2 + 6, y, sw, 14), T("ledger.stat.tables"), sums.tables, true)
    local py = y + 17
    caption(st.lastT, x + 1, py, w - 2, 3.2)
    py = py + 4.6
    local ph = y + h - py
    panel(K.R(x, py, w, ph))
    local lx, ly, lw, lh = x + 2, py + 2, w - 5, ph - 4
    local top = listStart(L_LEDGER, lx, ly, lw, lh)
    local clip = K.R(lx, ly, lw, lh)
    for i = floor(top) + 1, min(#ledger, floor(top) + vis[L_LEDGER] + 1) do
      local r = ledger[i]
      local ry = ly + (i - 1 - top) * ROW_H
      -- (its tag)
      if st.tagW <= 0 then
        -- (the tags' column, as wide as the widest: measured once the list is new)
        for _, e in ipairs(ledger) do st.tagW = max(st.tagW, K.width(e.tag, 2.8) + 4) end
      end
      local tgw = st.tagW
      Ck.chamfer(K.R(lx + 2, ry + 2.2, tgw, 4.6), 1.2, r.tagC, 0.95)
      K.bold(r.tag, lx + 2, ry + 2.7, K.fit(r.tag, 2.8, tgw - 1), RK.white, "center", tgw)
      K.text(r.title, lx + 5 + tgw, ry + 1.6, K.fit(r.title, 4.2, lw - tgw - 48), RK.white)
      K.text(r.whenT, lx + 5 + tgw, ry + 7, 3.2, RK.ash)
      signed(r.chips, lx + lw - 3, ry + 1.6, 4.2)
      if r.yen ~= 0 then
        local cw = Ck.cash(abs(r.yen), lx + lw - 3, ry + 7, 3.2, RK.ash, "right")
        local sign = r.yen > 0 and "+" or "-"
        K.text(sign, lx + lw - 3 - cw - K.width(sign, 3.2) - 0.9, ry + 7, 3.2, RK.ash)
      elseif r.ticketsT then
        K.text(r.ticketsT, lx + lw - 43, ry + 7, 3.2, C.gold, "right", 40)
      end
      K.addHit(K.R(lx, ry, lw, ROW_H), "win", A.LROW + i, clip)
    end
    listEnd(L_LEDGER, lx, ly, lw, lh)
  end

  function W.draw(body, clock)
    tick()
    local x, y, w, h = body[1], body[2], body[3], body[4]
    mv.dt = mv.lastT and max(0, min(0.1, clock - mv.lastT)) or 0
    mv.lastT = clock
    st.body = body
    mv.tab = K.approach(mv.tab, st.tab, mv.dt, 18)
    -- the booth beside the rest when there's the width (not upright), else over it
    L.side = w >= 196 and h <= w * 0.75
    L.up = h > w * 1.2
    if L.side then
      local bw = min(80, floor(w * 0.29))
      L.bx, L.by, L.bw, L.bh = x + 3, y + 2, bw, h - 4
      L.cx, L.cy, L.cw, L.ch = x + bw + 7, y + 1, w - bw - 9, h - 3
    else
      local sh = h > w * 1.2 and min(52, floor(h * 0.2)) or min(36, floor(h * 0.25))
      L.bx, L.by, L.bw, L.bh = x + 3, y + 2, w - 6, sh
      L.cx, L.cy, L.cw, L.ch = x + 2, y + sh + 5, w - 4, h - sh - 7
    end
    K.themeHold(true)
    drawBooth()
    track(L.cx, L.cy, L.cw, 8, #TABS, mv.tab, A.TAB, T(TAB_KEY[1]), T(TAB_KEY[2]), T(TAB_KEY[3]), T(TAB_KEY[4]))
    local tab = TABS[st.tab]
    local cx, cy, cw, ch = L.cx, L.cy + 10, L.cw, L.ch - 10
    if tab == "cash" then drawCash(cx, cy, cw, ch)
    elseif tab == "valuables" then drawValuables(cx, cy, cw, ch)
    elseif tab == "pawn" then drawPawn(cx, cy, cw, ch, clock)
    else drawLedger(cx, cy, cw, ch) end
    Ck.particles(clock, body)
    K.themeHold(false)
  end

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
    rest(T("cage.say.hello"), "Happy")
  end
  return W
end
