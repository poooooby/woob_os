-- Errands (the model is src/errands.lua, env.errands). Two tabs:
--   Jobs  the three jobs posted (new every six hours) beside the chosen one: what it is, the types it
--         favours, the level it has in mind, how long, what it pays; Choose Team opens the picker (a page
--         for the party first, then one for each box): up to three, a star on the ones whose types suit it, the grade they'd
--         earn, Send
--   Out   the teams out: how long is left, then Back and Collect (money, the item, EXP for each);
--         Call Back brings a team home early with nothing (asked twice)
--   buttons  L / R the tab (the page: Party, then each box, picking), Up / Down choose, A choose / add / collect, START send,
--            SELECT call back, B back / close
--   touch    the tabs, a row, the buttons; drag (or the wheel) scrolls the picker
--
-- The Pokédex's glass: panes over a backdrop lit by the chosen job's colour (eased as the choice
-- changes). Its motion, numbers only (`mv`): the cards rising in one after another on a tab, the chosen
-- job's highlight gliding, its card sliding in, Jobs | Out's thumb sliding, the picker's rows rising in
-- from the side the box turned to and its highlight gliding, a team's Pokémon popping into their slots,
-- the medal popping and the strength bar filling, the teams' rings filling and a second hand sweeping
-- them, the time left flipping over each minute, a team back glowing.
--
--   window(ctx, env) -> win (src/apps.lua)

local floor, max, min, sin, cos, pi, abs = math.floor, math.max, math.min, math.sin, math.cos, math.pi, math.abs

local M, ROW_H = 3, 12
local TAB_JOBS, TAB_OUT, GO, BOX_PREV, BOX_NEXT, SEND, ROW, JOB, COLLECT, RECALL =
  2001, 2002, 2003, 2004, 2005, 2006, 3000, 4000, 5000, 5100
local HINTS = {
  jobs = { { "^ v", "hint.choose" }, { "A", "errands.chooseTeam" }, { "L R", "hint.tab" }, { "B", "hint.close" } },
  pick = { { "A", "errands.add" }, { "L R", "hint.box" }, { "START", "errands.send" }, { "B", "hint.back" } },
  out = { { "^ v", "hint.choose" }, { "A", "errands.collect" }, { "SELECT", "errands.recall" }, { "L R", "hint.tab" },
          { "B", "hint.close" } },
}
local GRADE_KEY = { great = "errands.grade.great", good = "errands.grade.good", ok = "errands.grade.ok" }
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Er, Bx, T = env.K, env.errands, env.bx, env.T or NO_T
  local UI = K.UI
  local W = { title = T("app.errands"), pad = true }
  local function session() return ctx.session or (env.session and env.session()) end
  local function se(name) if env.se then pcall(env.se, name) end end
  local function now() return env.now and env.now() or 0 end

  local st = { tab = "jobs", job = 1, out = 1, picking = false, box = 0, rows = {}, cursor = 1, top = 0, visible = 6,
               team = {}, grade = nil, score = 0, toast = nil, keys = false, recallAt = -10, recallKey = nil, typeText = {} }
  W.state = st
  local resume = ctx.resume
  if resume and resume.app == ctx.app and type(resume.state) == "table" and resume.state.tab == "out" then st.tab = "out" end
  ctx.resume = nil

  local commas = T and T.commas or tostring
  local levelText = K.textCache(function(n) return T.f("boxes.level", n) end)
  local hoursText = K.textCache(function(h) return T.f("errands.hours", h) end)
  local bestText = K.textCache(function(n) return T.f("errands.best", n) end)
  local leftText = K.textCache(function(mins)
    if mins >= 60 then return T.f("errands.leftH", floor(mins / 60), mins % 60) end
    return T.f("errands.leftM", max(1, mins))
  end)
  local timesText = K.textCache(function(n) return "x" .. n end)
  -- (each job's favoured types, in the game's own words, once)
  local function typeText(job)
    local t = st.typeText[job.id]
    if not t then
      local parts = {}
      for i, id in ipairs(job.types) do
        local ok, name = false, nil
        if env.typeName then ok, name = pcall(env.typeName, id) end
        parts[i] = ok and name or tostring(id)
      end
      t = table.concat(parts, " · ")
      st.typeText[job.id] = t
    end
    return t
  end

  local function toast(text, bad) st.toast = { text = text, bad = bad, t = now() } end
  local function why(reason) return T("reason.errands." .. tostring(reason)) end
  local function post() return Er.board(session())[st.job] end

  -- ------- the picker (rows made on a change, never in a draw)
  local function chosen(addr)
    for i, a in ipairs(st.team) do if a == addr then return i end end
    return nil
  end
  local function rebuild()
    local s = session()
    local rows = st.rows
    local job = post() and Er.job(post().job)
    local n = 0
    for _, addr in ipairs(Er.candidates(s, st.box)) do
      local mon = Bx.get(s, addr)
      if mon then
        n = n + 1
        local r = rows[n] or {}
        rows[n] = r
        local info = Bx.info(mon, T)
        r.addr, r.mon, r.name, r.level, r.party = addr, mon, info.name or "?", info.level or 1, addr.loc == "party"
        local ok, reason = Er.canSend(s, addr)
        r.ok, r.why = ok, (not ok) and why(reason) or nil
        r.fit = job and Er.fit(job, mon) or false
      end
    end
    for i = n + 1, #rows do rows[i] = nil end
    st.cursor = max(1, min(st.cursor, n))
  end
  -- the grade the chosen team would earn (worked out on a change)
  local function regrade()
    local job = post() and Er.job(post().job)
    if not job or #st.team == 0 then st.grade, st.score = nil, 0 return end
    local s = session()
    local score = #st.team - 1
    for _, addr in ipairs(st.team) do
      local mon = Bx.get(s, addr)
      if mon then
        if Er.fit(job, mon) then score = score + 2 end
        if (tonumber(mon.level) or 1) >= job.level then score = score + 1 end
      end
    end
    st.grade = score >= 6 and "great" or (score >= 3 and "good" or "ok")
    st.score = score
  end
  local function openPicker()
    local p = post()
    if not p then return end
    if p.taken then se("ui.deny") return toast(why("taken"), true) end
    if #Er.out() >= Er.MAX then se("ui.deny") return toast(why("busy"), true) end
    st.picking, st.team, st.cursor, st.top, st.box = true, {}, 1, 0, 0
    st.pickKey = p.key
    rebuild()
    regrade()
    se("ui.click")
  end
  local function toggle(i)
    local r = st.rows[i]
    if not r then return end
    local at = chosen(r.addr)
    if at then
      table.remove(st.team, at)
    elseif not r.ok then
      se("ui.deny")
      return toast(r.why, true)
    elseif #st.team >= 3 then
      se("ui.deny")
      return toast(why("team"), true)
    else
      st.team[#st.team + 1] = r.addr
    end
    regrade()
    se("ui.toggle")
  end
  -- (the picker's pages: 0 the party, then 1 .. Bx.BOXES; the team kept across them)
  local function turnPage(d)
    st.box = (st.box + d) % ((Bx.BOXES or 14) + 1)
    st.cursor, st.top = 1, 0
    rebuild()
    se("ui.page")
  end
  local function send()
    if #st.team == 0 then se("ui.deny") return toast(why("team"), true) end
    local p = post()
    -- (addresses are shared records: copied, as the party shifts while they go)
    local addrs = {}
    for i, a in ipairs(st.team) do addrs[i] = Bx.addr(a.loc, a.slot, a.boxId) end
    local ok, e = Er.send(session(), p.key, addrs)
    if not ok then se("ui.deny") return toast(why(e), true) end
    se("SE_BALL_TRAY_BALL")
    if env.pad and env.pad.transfer then
      pcall(env.pad.transfer, tonumber(e.team[1].species or e.team[1].speciesId), "out", "ball")
    end
    st.picking, st.team, st.tab, st.out = false, {}, "out", #Er.out()
    toast(T.f("errands.sent", T("errands.job." .. e.job)), false)
  end
  local function collect(i)
    local e = Er.out()[i]
    if not e then return end
    if not e.back then se("ui.deny") return toast(why("not_back"), true) end
    local ok, done, gained = Er.collect(session(), i)
    -- (the teams below move up a place: a call back asked for one of them isn't asked for the next)
    st.recallKey = nil
    if not ok then se("ui.deny") return toast(why(done), true) end
    se("ui.success")
    st.party = now()
    local lv = 0
    for _, g in ipairs(gained or {}) do lv = lv + g end
    local item = env.itemName and env.itemName(done.reward.item) or tostring(done.reward.item)
    toast(T.f(lv > 0 and "errands.gotLevels" or "errands.got", commas(done.reward.money), item, done.reward.n, lv), false)
    if env.pad and env.pad.transfer then pcall(env.pad.transfer, done.reward.item, "in") end
    st.out = max(1, min(st.out, #Er.out()))
  end
  local function recall(i)
    local e = Er.out()[i]
    if not e or e.back then return collect(i) end
    -- (asked twice for the same team: armed by its errand's key, not by its place in the list)
    if st.recallKey ~= e.key or now() - st.recallAt > 3 then
      st.recallKey, st.recallAt = e.key, now()
      se("ui.click")
      return toast(T("errands.recallAsk"), false)
    end
    st.recallKey = nil
    local ok, reason = Er.recall(session(), i)
    if not ok then se("ui.deny") return toast(why(reason), true) end
    se("ui.confirm")
    toast(T("errands.recalled"), false)
    st.out = max(1, min(st.out, #Er.out()))
  end

  -- ------- buttons and taps

  local cur
  local function pressed(k) return cur:wasPressed(k) end
  function W.input(input, nav)
    cur = input
    local s = session()
    pcall(Er.settle, s)
    if st.picking then
      -- (the board turned while picking -- six hours on: the stars and the grade for the job now shown, the
      -- one Send sends to)
      local p = post()
      if p and p.key ~= st.pickKey then
        st.pickKey = p.key
        rebuild()
        regrade()
      end
      if pressed("b") then st.picking = false se("ui.back") return true end
      if pressed("l") or pressed("r") then
        turnPage(pressed("r") and 1 or -1)
      elseif pressed("start") then send()
      elseif pressed("a") then toggle(st.cursor)
      elseif nav.up or nav.down then
        st.cursor = max(1, min(#st.rows, st.cursor + (nav.down and 1 or -1)))
        se("ui.move")
      end
      return true
    end
    if pressed("b") then return false end
    if pressed("l") or pressed("r") or pressed("start") then
      st.tab = st.tab == "jobs" and "out" or "jobs"
      se("ui.page")
      return true
    end
    if nav.up or nav.down then
      st.keys = true
      local d = nav.down and 1 or -1
      if st.tab == "jobs" then st.job = max(1, min(3, st.job + d)) else st.out = max(1, min(max(1, #Er.out()), st.out + d)) end
      se("ui.move")
    elseif pressed("a") then
      st.keys = true
      if st.tab == "jobs" then openPicker() else collect(st.out) end
    elseif pressed("select") and st.tab == "out" then
      recall(st.out)
    end
    return true
  end

  function W.tap(arg)
    st.keys = false
    if arg == TAB_JOBS then st.tab, st.picking = "jobs", false return se("ui.page") end
    if arg == TAB_OUT then st.tab, st.picking = "out", false return se("ui.page") end
    if arg == GO then return openPicker() end
    if arg == SEND then return send() end
    if arg == BOX_PREV or arg == BOX_NEXT then return turnPage(arg == BOX_NEXT and 1 or -1) end
    if type(arg) ~= "number" then return end
    if arg > RECALL and arg <= RECALL + 3 then return recall(arg - RECALL) end
    if arg > COLLECT and arg <= COLLECT + 3 then return collect(arg - COLLECT) end
    if arg > JOB and arg <= JOB + 3 then
      if st.job == arg - JOB then return openPicker() end
      st.job = arg - JOB
      return se("ui.move")
    end
    if arg > ROW and arg < JOB then
      st.cursor = arg - ROW
      return toggle(arg - ROW)
    end
  end

  function W.scroll(dy)
    if st.picking then
      -- (scrolled by hand: the list stays where it's put until the cursor moves -- the draw won't pull it back)
      st.free = true
      st.top = max(0, min(max(0, #st.rows - st.visible), st.top - dy / (st.rowH or ROW_H)))
    end
  end

  function W.hints()
    if st.picking then return T.list(HINTS.pick) end
    return T.list(st.tab == "jobs" and HINTS.jobs or HINTS.out)
  end


  -- ------- drawing (no tables made here)

  local GAP = 2
  local NARROW = 170          -- narrower than this (units): the jobs across the top, the team over the list
  local C = {
    ink = { 28, 28, 30 }, soft = { 112, 112, 120 }, faint = { 160, 160, 170 }, white = { 255, 255, 255 },
    black = { 0, 0, 0 },
    track = { 118, 118, 128, 0.16 }, grey = { 118, 118, 128, 0.16 }, accent = { 10, 132, 255 },
    green = { 52, 199, 89 }, greenTop = { 96, 222, 128 }, greenFoot = { 28, 156, 68 }, greenInk = { 24, 140, 60 },
    redTop = { 255, 112, 100 }, redFoot = { 214, 44, 40 }, gold = { 206, 140, 8 }, warn = { 230, 60, 50 },
    orange = { 255, 149, 0 }, violet = { 150, 120, 190 }, star = { 255, 186, 30 },
  }
  local GLOSS_TOP, GLOSS_FOOT = { 255, 255, 255, 0.38 }, { 255, 255, 255, 0 }
  local MEDAL = { great = { 240, 178, 28 }, good = { 158, 168, 188 }, ok = { 206, 132, 76 } }
  -- the types' colours (the game's ids; 18 WoobleDex's Fairy)
  local TYPE = K.TYPE
  local NOBODY = { color = C.orange, glyph = "send" }
  -- (the backdrop's eased colour, 0..255: for K.col / K.glow / K.ring only, never K.grad or K.mix, which
  -- keep what they make by the table)
  local TINT = { 160, 160, 160 }
  local num = K.textCache(function(n) return tostring(n) end)

  -- the motion's numbers (see the top)
  local mv = {
    lastT = nil, dt = 0, openAt = nil, tab = nil, tabAt = 0, tabX = st.tab == "out" and 2 or 1,
    job = nil, jobAt = 0, jobY = nil, picking = false, pickAt = 0, box = nil, boxAt = 0, boxDir = 0,
    curY = nil, top = 0, outY = nil, secT = 0, secAt = 0, coloured = false,
    r = 0.6, g = 0.6, b = 0.6, r2 = 0.6, g2 = 0.6, b2 = 0.6, score = 0, grade = nil, gradeAt = -10,
    slot = { false, false, false }, slotAt = { -10, -10, -10 },
    outKey = { false, false, false }, prog = { 0, 0, 0 }, wasBack = { false, false, false }, backAt = { -10, -10, -10 },
    leftMin = { -1, -1, -1 }, leftAt = { -10, -10, -10 }, leftOld = { "", "", "" },
  }
  W.motion = mv

  local CONFETTI_N = 40
  local CONF = { C.orange, C.green, C.star, C.accent, { 255, 55, 95 }, { 175, 82, 222 } }
  local P = {}
  for i = 1, CONFETTI_N do P[i] = { live = false, x = 0, y = 0, vx = 0, vy = 0, t0 = 0, c = nil, spin = 0 } end
  local nextP = 1
  local function confetti(x, y)
    for i = 1, 22 do
      local p = P[nextP]
      nextP = nextP % CONFETTI_N + 1
      local a = (i / 22) * pi * 2 + sin(i * 2.3) * 0.4
      local v = 20 + (i * 13 % 28)
      p.live, p.x, p.y, p.vx, p.vy, p.t0 = true, x, y, cos(a) * v, sin(a) * v - 16, now()
      p.c, p.spin = CONF[i % #CONF + 1], (i * 0.41) % 1
    end
  end
  -- (each type's name, once)
  local typeNames = {}
  local function typeName(id)
    local n = typeNames[id]
    if not n then
      local ok, got = false, nil
      if env.typeName then ok, got = pcall(env.typeName, id) end
      n = ok and got or tostring(id)
      typeNames[id] = n
    end
    return n
  end

  local money = env.drawMoney
  -- a paragraph's size for K.text so that, at the text size, its lines fit `room` tall: smaller when
  -- they must, never drawn under its 100% size (worked out when the words, the room or the size change)
  local fitMemo = {}
  local function fitWrap(s, size, w, room)
    local ts = K.textScale()
    if ts == 1 then return size end
    local m = fitMemo[s]
    if not (m and m.w == w and m.room == room and m.ts == ts and m.sc == K.sc and m.base == size) then
      local sz = size
      for _ = 1, 12 do
        local f = K.font(sz * ts * K.sc)
        local ok, _, lines = pcall(f.getWrap, f, s, w * K.sc)
        local n = ok and type(lines) == "table" and #lines or 1
        local okH, fh = pcall(f.getHeight, f)
        if not (okH and tonumber(fh)) or n * fh / K.sc <= room or sz <= size / ts then break end
        sz = max(size / ts, sz * 0.94)
      end
      m = m or {}
      m.w, m.room, m.ts, m.sc, m.base, m.size = w, room, ts, K.sc, size, sz
      fitMemo[s] = m
    end
    return m.size
  end
  -- a job's tile: its colour, a gloss, its picture
  local function tile(job, x, y, size, a)
    a = a or 1
    local b = K.R(x, y, size, size)
    local rad = size * 0.26
    K.shadow(b, rad, 0.6, 0.16 * a)
    K.grad(b, rad, K.light(job.color, 0.18), K.dark(job.color, 0.2), a)
    K.grad(K.R(x + size * 0.06, y + size * 0.04, size * 0.88, size * 0.46), rad * 0.85, GLOSS_TOP, GLOSS_FOOT, a)
    K.ring(b, rad, C.white, 0.3 * a, 0.4)
    if env.glyph then
      pcall(env.glyph, K.graphics(), job.glyph, K.X(x + size / 2), K.Y(y + size / 2), size * K.sc, a * K.getFade(), job.color)
    end
  end
  -- a type's pill -> its width
  local function pill(id, x, y, h, size)
    local name = typeName(id)
    local pw = K.width(name, size) + 5
    -- (the type's colour as given in every theme)
    K.themeHold(true)
    K.col(TYPE[id] or C.faint)
    K.box("fill", K.R(x, y, pw, h), h / 2)
    K.themeHold(false)
    K.text(name, x, y + (h - size * 1.2) / 2, size, C.white, "center", pw)
    return pw
  end
  -- (a: the whole chip's)
  -- (as much taller as the text size makes its words, its words kept in its middle)
  local function chip(text, x, y, size, ink, a, filled)
    local w = K.width(text, size) + 4
    local g = (K.textScale() - 1) * size
    if filled then K.col(C.black, 0.28) else K.col(C.track, a) end
    K.box("fill", K.R(x, y, w, size + 2.4 + g), (size + 2.4 + g) / 2)
    K.text(text, x + 2, y + 1.2 + g / 2, size, ink or C.soft, nil, nil, a)
    return w
  end
  local function medal(cx, cy, r, grade, clock)
    if r <= 0.05 then return end
    local G = K.graphics()
    local c = MEDAL[grade] or MEDAL.ok
    K.glow(cx, cy, r * 2.2, r * 2.2, c, 0.25)
    K.col(c)
    G.circle("fill", K.X(cx), K.Y(cy), r * K.sc)
    K.col(K.dark(c, 0.25))
    G.setLineWidth(max(1, r * 0.18 * K.sc))
    G.circle("line", K.X(cx), K.Y(cy), r * 0.72 * K.sc)
    K.col(C.white, 0.45 + 0.3 * sin(clock * 3))
    G.circle("fill", K.X(cx - r * 0.3), K.Y(cy - r * 0.35), r * 0.22 * K.sc)
  end
  -- a four-pointed star: two thin diamonds crossed (love's fills are convex)
  local function star(cx, cy, r)
    K.sparkle(cx, cy, r, C.star, 1)
  end
  -- a capsule: filled top to foot when on (a soft light breathing round it), grey when not
  local function button(b, label, on, focused, top, foot, clock)
    if K.key(b, label, foot, on and true or false, focused, 4.6) then return end
    local rad = b[4] / 2
    if on then
      K.glow(b[1] + b[3] / 2, b[2] + b[4] / 2, b[3] * 0.62, b[4] * 1.3, top, 0.14 + 0.08 * sin(clock * 3))
      K.shadow(b, rad, 0.8, 0.16)
      K.grad(b, rad, top, foot)
      K.grad(K.R(b[1] + 0.6, b[2] + 0.4, b[3] - 1.2, b[4] * 0.5), rad * 0.8, GLOSS_TOP, GLOSS_FOOT)
    else
      K.col(C.grey)
      K.box("fill", b, rad)
    end
    if focused then K.focusRing(b, rad) end
    local fs = K.fit(label, 4.4, b[3] - 4)
    K.bold(label, b[1], b[2] + (b[4] - fs * 1.2) / 2, fs, on and C.white or C.faint, "center", b[3])
  end
  -- a ring filling to k (0..1) from the top, on its track
  local function arcRing(cx, cy, r, k, width, c)
    local G = K.graphics()
    G.setLineWidth(max(1, width * K.sc))
    K.col(C.track)
    G.circle("line", K.X(cx), K.Y(cy), r * K.sc)
    if k > 0.002 then
      K.col(c)
      G.arc("line", "open", K.X(cx), K.Y(cy), r * K.sc, -pi / 2, -pi / 2 + 2 * pi * min(1, k), 28)
    end
  end
  -- something popping: drawn `s` times its size round cx, cy until popOut(s) (the transform only: the
  -- kit keeps its meshes by size, so a growing size would make new ones)
  local function popIn(cx, cy, s)
    if s == 1 then return end
    local G = K.graphics()
    G.push()
    G.translate(K.X(cx), K.Y(cy))
    G.scale(s, s)
    G.translate(-K.X(cx), -K.Y(cy))
  end
  local function popOut(s) if s ~= 1 then K.graphics().pop() end end

  -- ------- Jobs | Out: the thumb sliding; the count of teams back on Out
  local function drawTabs(x, y, w, clock)
    mv.tabX = K.approach(mv.tabX, st.tab == "jobs" and 1 or 2, mv.dt, 18)
    local h = K.tabH(8)
    K.glassSwitch(x, y, w, h, mv.tabX, "win", TAB_JOBS, T("errands.jobs"), TAB_OUT, T("errands.out"), nil, nil, 4.2)
    local back = Er.waiting()
    if back > 0 then
      local G = K.graphics()
      local bx, by = x + w - 5, y + h / 2
      K.glow(bx, by, 5, 5, C.green, 0.25 + 0.15 * sin(clock * 4))
      K.col(C.green)
      G.circle("fill", K.X(bx), K.Y(by), (2.7 + 0.2 * sin(clock * 5)) * K.sc)
      K.bold(num(back), bx - 3, by - 3.4 * 0.6, 3.4, C.white, "center", 6)
    end
  end

  -- ------- Jobs: the three posted, the chosen one's card
  local function jobCard(i, p, b, clock, wide)
    local job = Er.job(p.job)
    local a = p.taken and 0.5 or 1
    local on = i == st.job
    -- (white once the key has come to it)
    local key = on and abs(mv.jobY - i) < 0.5
    local soft = key and C.white or C.soft
    local bob = on and sin(clock * 2.2) * 0.6 or 0
    if wide then
      local ts = min(13, b[4] - 6)
      tile(job, b[1] + 3, b[2] + (b[4] - ts) / 2 - bob, ts, a)
      local name = T("errands.job." .. job.id)
      local nx = b[1] + ts + 6
      K.bold(name, nx, b[2] + b[4] / 2 - 5.4, K.fit(name, 4.4, b[1] + b[3] - nx - 3), key and C.white or C.ink, nil, nil, a)
      local cw = chip(hoursText(p.hours), nx, b[2] + b[4] / 2 + 0.6, 3.2, soft, a, key)
      if p.taken then
        K.text(T("errands.taken"), nx + cw + 2, b[2] + b[4] / 2 + 1.8 + (K.textScale() - 1) * 1.6, 3.2, soft)
      end
    else
      local ts = min(12, b[4] - 9)
      tile(job, b[1] + (b[3] - ts) / 2, b[2] + 2 - bob, ts, a)
      local word = p.taken and T("errands.taken") or hoursText(p.hours)
      K.text(word, b[1], b[2] + b[4] - 5.6, K.fit(word, 3.2, b[3] - 2), soft, "center", b[3], a)
    end
    K.addHit(b, "win", JOB + i)
  end
  local function drawDetail(p, x, y, w, h, clock)
    local job = Er.job(p.job)
    local since = clock - mv.jobAt
    K.glass(K.R(x, y, w, h), 6)
    -- (g: what the text size adds to a line of 1 unit; bh the button; a phone's: the lines at the foot 4 more apart in
    -- all (sp), the hero as tall as what's left over them and the words)
    local g = K.textScale() - 1
    local bh, tall = K.tap(10), K.tall()
    local sp = tall and 1 or 0
    -- (a phone on its side, its page shorter: the pay beside the types, not under them)
    local beside = K.side()
    local ty = y + h - (beside and 21.5 or 30) - bh - g * (beside and 10 or 17) - sp * 4
    local hh, ds = 21, 3.5
    if tall then hh, ds = max(21, min(58, ty - y - 28)), 4.2
    elseif beside then
      -- (a low card: the hero gives way to the words, a line or two of them)
      hh = max(13, min(21, ty - y - 5.5 - K.lineH(ds) * 2.6))
    end
    -- (the hero: the job's colour, its tile, its picture big and faint at the right)
    local hero = K.R(x + 2, y + 2, w - 4, hh)
    if not K.plate(hero, 4, job.color) then
      K.grad(hero, 4.5, K.light(job.color, 0.12), K.dark(job.color, 0.22))
      K.grad(K.R(hero[1], hero[2], hero[3], 10), 4.5, GLOSS_TOP, GLOSS_FOOT, 0.6)
    end
    if env.glyph then
      local gs = min(36, hh - 2)
      pcall(env.glyph, K.graphics(), job.glyph, K.X(hero[1] + hero[3] - max(11, gs * 0.6)), K.Y(hero[2] + hero[4] / 2),
        gs * K.sc, 0.2 * K.getFade(), job.color)
    end
    local e0 = 0.7 + 0.3 * K.outBack(since / 0.4)
    local hm = hero[2] + hh / 2
    local ts = min(26, hh - 6)
    popIn(hero[1] + 3 + ts / 2, hm, e0)
    tile(job, hero[1] + 3, hm - ts / 2 - sin(clock * 2.2) * 0.6, ts)
    popOut(e0)
    local name = T("errands.job." .. job.id)
    local tx = hero[1] + 6 + ts
    local e1 = K.stagger(since, 1, 0.04, 0.3)
    K.rise(e1, 0, 5)
    K.label(name, tx, hm - 6.9, tall and K.fit(name, 6.4, hero[1] + hero[3] - tx - 3)
      or K.fit(name, 5.4, hero[1] + hero[3] - tx - 20), C.white)
    K.label(hoursText(p.hours), tx, hm + 1.1 + sp, 3.8, C.white, nil, nil, 0.9)
    K.settle(e1)
    -- (what it is)
    local e2 = K.stagger(since, 2, 0.04, 0.3)
    K.rise(e2, 3)
    -- (the lines at the foot stacked g further apart, from as much higher up; the words above shrunk, when they
    -- must, to stay clear)
    local desc = T("errands.desc." .. job.id)
    K.text(desc, x + 4, y + hh + 5, fitWrap(desc, ds, w - 8, ty - y - hh - 5.5), C.soft, "left", w - 8)
    K.settle(e2)
    -- (the types it favours, popping in in turn; the level; the pay)
    local e3 = K.stagger(since, 3, 0.04, 0.3)
    K.rise(e3, 3)
    K.text(T("errands.favours"), x + 4, ty + g * 1.3, 3.2, C.faint)
    K.settle(e3)
    local cx = x + 4
    for k = 1, #job.types do
      local ek = K.stagger(since, 3 + k, 0.04, 0.26)
      K.rise(ek, 2.5)
      cx = cx + pill(job.types[k], cx, ty + 4.2 + g * 3.2, 5.4 + g * 3.3, 3.3) + 1.5
      K.settle(ek)
    end
    local e4 = K.stagger(since, 5, 0.04, 0.3)
    K.rise(e4, 3)
    chip(bestText(job.level), x + 4, ty + 11.5 + g * 6.5 + sp, 3.3, C.soft)
    local f = p.hours >= 8 and 5 or (p.hours >= 4 and 3 or 1)
    local px = beside and x + w * 0.56 or x + 4
    K.text(T("errands.pays"), px, beside and ty + g * 1.3 or ty + 18.2 + g * 11.1 + sp * 2, 3.2, C.faint)
    local my = beside and ty + 4.6 + g * 3.2 or ty + 22 + g * 14.6 + sp * 2.5
    local lw2 = money(job.money[1] * f, px, my, 4, C.gold)
    K.text("-", px + 1.5 + lw2, my, 4, C.soft)
    money(job.money[2] * f, px + 5 + lw2 + K.width("-", 4) * g / (1 + g) + g * 2, my, 4, C.gold)
    K.settle(e4)
    local gb = K.R(x + 4, y + h - 3 - bh, w - 8, bh)
    local can = not p.taken and #Er.out() < Er.MAX
    button(gb, T(p.taken and "errands.taken" or "errands.chooseTeam"), can, st.keys and can, K.light(job.color, 0.08),
      K.dark(job.color, 0.2), clock)
    K.addHit(gb, "win", GO)
  end
  local function drawJobs(x, y, w, h, clock)
    local board = Er.board(session())
    local n = #board
    if n == 0 then return end
    local wide = w >= NARROW
    local since = clock - mv.tabAt
    -- (list: one under another, each with its name -- beside the chosen one's card, or over it on a tall phone)
    local over = not wide and K.tall() and h >= 150
    local list = wide or over
    local lw = over and w or floor(w * 0.4)
    local ch = wide and (h - (n - 1) * GAP) / n or (over and 20 or 22)
    local cw = (w - (n - 1) * GAP) / n
    if mv.jobY == nil then mv.jobY = st.job end
    mv.jobY = K.approach(mv.jobY, st.job, mv.dt, 20)
    -- (the panes rising in one after another, the highlight gliding over them, then what's on them)
    for i = 1, n do
      local e = K.stagger(since, i - 1, 0.05, 0.3)
      K.rise(e, 5)
      local b = list and K.R(x, y + (i - 1) * (ch + GAP), lw, ch) or K.R(x + (i - 1) * (cw + GAP), y, cw, ch)
      K.glass(b, 5, board[i].taken and 0.3 or 0.5)
      K.settle(e)
    end
    local e0 = K.stagger(since, 1, 0.05, 0.3)
    K.rise(e0, 0)
    -- (the key, in the job's own colour like its card beside it)
    K.chosen(list and K.R(x, y + (mv.jobY - 1) * (ch + GAP), lw, ch) or K.R(x + (mv.jobY - 1) * (cw + GAP), y, cw, ch), 5,
      board[st.job] and Er.job(board[st.job].job).color or C.accent, true)
    K.settle(e0)
    for i = 1, n do
      local e = K.stagger(since, i - 1, 0.05, 0.3)
      K.rise(e, 5)
      local b = list and K.R(x, y + (i - 1) * (ch + GAP), lw, ch) or K.R(x + (i - 1) * (cw + GAP), y, cw, ch)
      jobCard(i, board[i], b, clock, list)
      K.settle(e)
    end
    -- (the chosen job's card sliding in as the choice changes)
    local p = board[st.job]
    if not p then return end
    local dx, dy, dw, dh
    if wide then dx, dy, dw, dh = x + lw + GAP + 1, y, w - lw - GAP - 1, h
    elseif over then dx, dy, dw, dh = x, y + n * (ch + GAP), w, h - n * (ch + GAP)
    else dx, dy, dw, dh = x, y + ch + GAP, w, h - ch - GAP end
    local ed = min(K.stagger(since, 2, 0.05, 0.34), 0.4 + 0.6 * K.outCubic((clock - mv.jobAt) / 0.3))
    K.rise(ed, wide and 0 or 4, wide and 7 or 0)
    drawDetail(p, dx, dy, dw, dh, clock)
    K.settle(ed)
  end

  -- ------- the picker: the box's Pokémon, the team's three slots, how well they suit it, Send
  local function drawPickTop(x, y, w, job)
    local label = T("errands.jobs")
    local side, d = K.width(label, 4.2) + 10, 0
    if K.keyed() then
      local ph = K.tall() and K.navH(9) or 8
      side, d = K.pill(label, x, y + 0.5, ph, "win", TAB_JOBS, true) + 2, (ph - 8) / 2
    else
      K.chevron(x + 2, y + 4.5, 4.2, C.accent, -1)
      K.text(label, x + 4.8, y + 2, 4.2, C.accent)
      K.addHit(K.R(x - 1, y, K.width(label, 4.2) + 9, 9), "win", TAB_JOBS)
    end
    local name = T("errands.job." .. job.id)
    K.bold(name, x + side, y + 2 + d, K.fit(name, 4.6, w - side * 2), C.ink, "center", w - side * 2)
  end
  local function drawList(x, y, w, h, clock)
    local G = K.graphics()
    K.glass(K.R(x, y, w, h), 5)
    -- (hx: what a phone's head is taller by, its arrows round)
    local tall = K.tall()
    local hx = tall and K.navH(10) + 2 - 10 or 0
    if tall then
      K.arrowPill("left", x + 1, y + 1, K.navH(10), "win", BOX_PREV)
      K.arrowPill("right", x + w - 1 - K.navH(10), y + 1, K.navH(10), "win", BOX_NEXT)
    elseif K.keyed() then
      K.arrowPill("left", x + 1.6, y + 1.4, 7.6, "win", BOX_PREV)
      K.arrowPill("right", x + w - 9.2, y + 1.4, 7.6, "win", BOX_NEXT)
    else
      K.chevron(x + 5, y + 5.3, 4, C.accent, -1)
      K.addHit(K.R(x, y, 12, 10), "win", BOX_PREV)
      K.chevron(x + w - 5, y + 5.3, 4, C.accent, 1)
      K.addHit(K.R(x + w - 12, y, 12, 10), "win", BOX_NEXT)
    end
    local since = clock - mv.boxAt
    local eb = K.outCubic(since / 0.26)
    local bname = st.box == 0 and T("boxes.party") or Bx.boxName(session(), st.box) or ""
    K.bold(bname, x + 12 + (1 - eb) * mv.boxDir * 6, y + 2.7 + hx / 2, K.fit(bname, 4.6, w - 26 - hx), C.ink, "center", w - 24, eb)
    K.hairline(x + 2, y + 10 + hx, w - 4)
    local top = y + 10.5 + hx
    local lh = y + h - 1 - top
    -- (a row as much taller as the text size makes its words; the same step for the scroll and the hits)
    local g = K.textScale() - 1
    local rh = K.tap(ROW_H) + g * 6
    st.visible = max(1, floor(lh / rh))
    -- (a phone's: whole rows to the foot)
    if tall and #st.rows > st.visible then rh = lh / st.visible end
    st.rowH = rh
    -- (dr: what a row's words and icon are lower by, in its middle)
    local dr = (rh - ROW_H) / 2
    -- (the cursor kept in view, unless the list was scrolled by hand since it last moved)
    if st.cursor ~= st.followed then st.followed, st.free = st.cursor, false end
    if not st.free then
      if st.cursor > st.top + st.visible then st.top = st.cursor - st.visible end
      if st.cursor <= st.top then st.top = st.cursor - 1 end
    end
    st.top = max(0, min(st.top, max(0, #st.rows - st.visible)))
    mv.top = K.approach(mv.top, st.top, mv.dt, 18)
    local clip = K.R(x, top, w, lh)
    K.scissor(clip)
    -- (the cursor's highlight gliding from row to row)
    if #st.rows > 0 then
      if mv.curY == nil then mv.curY = st.cursor end
      mv.curY = K.approach(mv.curY, st.cursor, mv.dt, 24)
      local hb = K.R(x + 1.5, top + (mv.curY - 1 - mv.top) * rh + 0.4, w - 3, rh - 0.8)
      K.chosen(hb, 3, C.accent, true)
    end
    -- (the rows rising in, from the side the box turned to)
    local first = floor(mv.top) + 1
    local right = x + w - 4
    for i = first, min(#st.rows, first + st.visible + 1) do
      local r = st.rows[i]
      local ry = top + (i - 1 - mv.top) * rh
      local e = K.stagger(since, i - first, 0.025, 0.24)
      K.rise(e, mv.boxDir == 0 and 3 or 0, mv.boxDir * 8)
      local rb = K.R(x + 1.5, ry + 0.4, w - 3, rh - 0.8)
      local at = chosen(r.addr)
      -- (white once the key has come to it)
      local key = i == st.cursor and abs(mv.curY - i) < 0.5
      if at and not key then
        K.col(TINT, 0.24)
        K.box("fill", rb, 3)
      end
      if env.monIconOf then
        pcall(env.monIconOf, r.mon, x + 3, ry + 0.5 + dr, 11, floor(clock * 3) % 2, (r.ok and 1 or 0.4) * K.getFade())
      end
      local put = key and K.bold or K.text
      put(r.name, x + 15, ry + (r.why and 1.2 + dr * 0.5 or 3.4 + dr), K.fit(r.name, 4.4, w - 44), key and C.white or r.ok and C.ink or C.faint)
      if r.why then K.text(r.why, x + 15, ry + 6.6 + dr * 1.5, K.fit(r.why, 3.1, w - 40), key and C.white or C.warn) end
      K.text(levelText(r.level), right - 18, ry + 3.4 + dr, 3.6, key and C.white or C.soft, "right", 18)
      if r.fit then star(right - 22, ry + rh / 2, 1.6 + 0.3 * sin(clock * 5 + i)) end
      if at then
        -- (its place on the team)
        local dcx, dcy = x + 13.2, ry + 2.6 + dr
        K.col(TINT)
        G.circle("fill", K.X(dcx), K.Y(dcy), 2.3 * K.sc)
        K.text(num(at), dcx - 2.5, dcy - 3 * 0.6, 3, C.white, "center", 5)
      end
      K.addHit(rb, "win", ROW + i, clip)
      K.settle(e)
    end
    if #st.rows == 0 then K.text(T("gts.emptyBox"), x, top + lh / 2 - 3, 4.2, C.faint, "center", w) end
    K.scrollbar(x + w, top, lh, mv.top, st.visible, #st.rows)
    K.scissor(st.clip)
  end
  -- the three slots, s units square: each Pokémon popping in as it's added
  local function drawSlots(x, y, s, clock)
    local sess = session()
    for i = 1, 3 do
      local a = st.team[i]
      local want = a or false
      if mv.slot[i] ~= want then mv.slot[i], mv.slotAt[i] = want, clock end
      local sb = K.R(x + (i - 1) * (s + GAP), y, s, s)
      local cx, cy = sb[1] + s / 2, sb[2] + s / 2
      local mon = a and Bx.get(sess, a)
      if mon then
        local pe = K.outBack((clock - mv.slotAt[i]) / 0.36)
        K.glow(cx, cy, s * 0.7, s * 0.7, TINT, 0.22 * min(1, pe))
        K.col(TINT, 0.22)
        K.box("fill", sb, 4)
        K.ring(sb, 4, TINT, 0.85, 0.5)
        local is = min(13, s - 3) * (0.3 + 0.7 * pe)
        local bob = sin(clock * 4 + i) * 0.6
        if env.monIconOf then
          pcall(env.monIconOf, mon, cx - is / 2, cy - is / 2 + bob, is, floor(clock * 3) % 2, K.getFade())
        end
      else
        K.col(C.white, 0.32)
        K.box("fill", sb, 4)
        K.ring(sb, 4, C.faint, 0.5, 0.35)
        K.text("+", sb[1], cy - 3, 5, C.faint, "center", s)
      end
    end
  end
  -- the medal they'd earn popping up, its word, the bar of how well they suit it filling (OK | Good | Great)
  local function drawGrade(x, y, w, clock)
    if mv.grade ~= st.grade then mv.grade, mv.gradeAt = st.grade, clock end
    mv.score = K.approach(mv.score, min(1, (st.score or 0) / 8), mv.dt, 6)
    local by = y + 8.5
    K.col(C.track)
    K.box("fill", K.R(x, by, w, 2), 1)
    if st.grade and mv.score > 0.01 then
      K.col(MEDAL[st.grade])
      K.box("fill", K.R(x, by, max(2, w * mv.score), 2), 1)
    end
    K.col(C.white, 0.9)
    K.box("fill", K.R(x + w * 3 / 8 - 0.2, by, 0.4, 2))
    K.box("fill", K.R(x + w * 6 / 8 - 0.2, by, 0.4, 2))
    if st.grade then
      local pe = K.outBack((clock - mv.gradeAt) / 0.42)
      medal(x + 3.2, y + 3.4, 3.2 * pe, st.grade, clock)
      K.bold(T(GRADE_KEY[st.grade]), x + 8.5, y + 1.4, 4.2, K.dark(MEDAL[st.grade], 0.25), nil, nil, min(1, pe))
    end
  end
  local function drawTeam(x, y, w, h, job, p, clock)
    K.glass(K.R(x, y, w, h), 6)
    local hero = K.R(x + 2, y + 2, w - 4, 15)
    K.grad(hero, 4.5, K.light(job.color, 0.12), K.dark(job.color, 0.22))
    tile(job, hero[1] + 2, hero[2] + 2, 11)
    local name = T("errands.job." .. job.id)
    local g = K.textScale() - 1
    K.label(name, hero[1] + 16, hero[2] + 2.2 - g * 0.8, K.fit(name, 4.6, hero[3] - 19), C.white)
    K.label(hoursText(p.hours), hero[1] + 16, hero[2] + 8.4 + g * 1.6, 3.3, C.white, nil, nil, 0.9)
    K.text(T("errands.team"), x + 4, y + 20, 3.4, C.faint)
    local slot = min(32, (w - 8 - 2 * GAP) / 3)
    drawSlots(x + 4, y + 25, slot, clock)
    drawGrade(x + 4, y + 28 + slot, w - 8, clock)
    local sb = K.R(x + 4, y + h - 13, w - 8, 10)
    button(sb, T("errands.send"), #st.team > 0, false, K.light(job.color, 0.08), K.dark(job.color, 0.2), clock)
    K.addHit(sb, "win", SEND)
  end
  -- (narrow: the team in a strip over the list)
  local function drawStrip(x, y, w, h, job, clock)
    K.glass(K.R(x, y, w, h), 5)
    local s = K.tall() and 21 or 15
    drawSlots(x + 3, K.tall() and y + (h - s) / 2 or y + 3, s, clock)
    local gx = x + 3 + 3 * s + 2 * GAP + 4
    drawGrade(gx, y + 3, x + w - 3 - gx, clock)
    local bh = K.tap(9)
    local sb = K.R(gx, y + h - 3 - bh, x + w - 3 - gx, bh)
    button(sb, T("errands.send"), #st.team > 0, false, K.light(job.color, 0.08), K.dark(job.color, 0.2), clock)
    K.addHit(sb, "win", SEND)
  end
  local function drawPicker(x, y, w, h, clock)
    local p = post()
    if not p then return end
    local job = Er.job(p.job)
    local since = clock - mv.pickAt
    drawPickTop(x, y, w, job)
    local top = y + 10 + (K.tall() and K.navH(9) - 7 or 0)
    local ah = y + h - top
    if w >= NARROW then
      local lw = floor(w * 0.56)
      local e1 = K.stagger(since, 0, 0.06, 0.32)
      K.rise(e1, 6)
      drawList(x, top, lw, ah, clock)
      K.settle(e1)
      local e2 = K.stagger(since, 1, 0.06, 0.32)
      K.rise(e2, 6)
      drawTeam(x + lw + GAP + 1, top, w - lw - GAP - 1, ah, job, p, clock)
      K.settle(e2)
    else
      local sh = K.tall() and 34 or 29
      local e1 = K.stagger(since, 0, 0.06, 0.32)
      K.rise(e1, 6)
      drawStrip(x, top, w, sh, job, clock)
      K.settle(e1)
      local e2 = K.stagger(since, 1, 0.06, 0.32)
      K.rise(e2, 6)
      drawList(x, top + sh + GAP, w, ah - sh - GAP, clock)
      K.settle(e2)
    end
  end

  -- ------- Out: each team's ring filling round its job (a second hand sweeping it), the team walking
  -- its route to the flag, the time left flipping over; back: a glow, the medal popping, Collect
  local function drawTeamOut(i, e, b, tf, t, clock)
    local G = K.graphics()
    local job = Er.job(e.job)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    -- (a phone's: the button a thumb's, the team bigger on a route lower down)
    local tall = K.tall()
    local bh, bw = K.tap(9), tall and 34 or 26
    local ms = tall and max(9, min(16, h - 38)) or 9
    if mv.outKey[i] ~= e.key then
      mv.outKey[i], mv.prog[i], mv.leftMin[i], mv.wasBack[i] = e.key, 0, -1, e.back and true or false
      mv.backAt[i] = e.back and clock or -10
    end
    if e.back and not mv.wasBack[i] then mv.wasBack[i], mv.backAt[i] = true, clock end
    if e.back then
      K.glow(x + w / 2, y + h / 2, w * 0.55, h * 0.9, C.green, 0.1 + 0.06 * sin(clock * 3 + i))
      K.col(C.green, 0.22 + 0.14 * sin(clock * 3 + i))
      K.box("fill", K.R(x - 1, y - 1, w + 2, h + 2), 6)
    end
    K.glass(b, 5)
    local k = e.back and 1 or min(1, max(0, 1 - (e.ends - tf) / max(1, e.ends - e.at)))
    mv.prog[i] = K.approach(mv.prog[i], k, mv.dt, 4)
    local kk = mv.prog[i]
    local rcx, rcy = x + 10, y + 10
    arcRing(rcx, rcy, 7.4, kk, 1.1, e.back and C.green or job.color)
    if not e.back then
      local an = -pi / 2 + 2 * pi * ((tf % 60) / 60)
      K.col(job.color)
      G.circle("fill", K.X(rcx + cos(an) * 7.4), K.Y(rcy + sin(an) * 7.4), 1 * K.sc)
    end
    tile(job, rcx - 5.5, rcy - 5.5, 11)
    local name = T("errands.job." .. job.id)
    K.bold(name, x + 20, y + 3.5, K.fit(name, 4.6, w * 0.42), C.ink)
    local right = x + w - 4
    -- (the route: dotted, a flag at its end, the team walking along it)
    local rx0, rx1, ry = x + 20, right - 32, y + 19
    if tall then rx0, rx1, ry = x + 6 + ms, right - 6, y + h - bh - 6 end
    for d = 0, 24 do
      local on = d / 24 <= kk
      K.col(on and job.color or C.faint, on and 0.95 or 0.5)
      G.circle("fill", K.X(rx0 + (rx1 - rx0) * d / 24), K.Y(ry), (on and 0.5 or 0.4) * K.sc)
    end
    K.col(C.soft, 0.8)
    K.box("fill", K.R(rx1, ry - 5, 0.4, 5))
    K.col(e.back and C.green or C.orange)
    G.polygon("fill", K.X(rx1 + 0.4), K.Y(ry - 5), K.X(rx1 + 4.4 + sin(clock * 4) * 0.4), K.Y(ry - 3.8), K.X(rx1 + 0.4),
      K.Y(ry - 2.6))
    for m = 1, #e.team do
      local px = rx0 + (rx1 - rx0) * kk - (m - 1) * ms * 7 / 9 - ms * 5 / 9
      local hop = e.back and 0 or abs(sin(clock * 6 + m)) * 1.2
      if env.monIconOf then
        pcall(env.monIconOf, e.team[m], px, ry - ms - 0.5 - hop, ms, floor(clock * 4 + m) % 2, K.getFade())
      end
    end
    if e.back then
      local pe = K.outBack((clock - mv.backAt[i]) / 0.45)
      medal(right - 3, y + 6, 2.8 * pe, e.grade, clock)
      K.bold(T("errands.back"), right - 48, y + 4, 4, C.greenInk, "right", 41, min(1, pe))
      local cb = K.R(right - bw, y + h - 3 - bh, bw, bh)
      button(cb, T("errands.collect"), true, false, C.greenTop, C.greenFoot, clock)
      K.addHit(cb, "win", COLLECT + i)
    else
      -- (the time left: the new minute rolling up in place of the last)
      local mins = floor(max(0, e.ends - t) / 60)
      if mv.leftMin[i] ~= mins then
        if mv.leftMin[i] >= 0 then mv.leftOld[i], mv.leftAt[i] = leftText(mv.leftMin[i]), clock end
        mv.leftMin[i] = mins
      end
      local fe = K.outCubic((clock - mv.leftAt[i]) / 0.35)
      if fe < 1 then K.text(mv.leftOld[i], right - 60, y + 3.6 - fe * 3, 3.6, C.soft, "right", 60, 1 - fe) end
      K.text(leftText(mins), right - 60, y + 3.6 + (1 - fe) * 3, 3.6, C.soft, "right", 60, fe)
      local rb = K.R(right - bw, y + h - 3 - bh, bw, bh)
      local armed = st.recallKey == e.key and now() - st.recallAt <= 3
      button(rb, T("errands.recall"), armed, false, C.redTop, C.redFoot, clock)
      K.addHit(rb, "win", RECALL + i)
    end
    -- (what it brings back)
    local wx, wy = x + 20, y + h - 9
    if tall then wx, wy = x + 5, y + h - 3 - bh / 2 - 2.3 end
    local mw = money(e.reward.money, wx, wy, 3.8, C.gold)
    if env.itemIcon then
      pcall(env.itemIcon, e.reward.item, wx + 3 + mw, wy - 2, 7.5, K.getFade())
      K.rescissor()
    end
    K.text(timesText(e.reward.n), wx + 11.5 + mw, wy, 3.4, C.soft)
  end
  local function drawOut(x, y, w, h, clock)
    local out = Er.out()
    local since = clock - mv.tabAt
    if #out == 0 then
      local e = K.stagger(since, 0, 0, 0.4)
      K.rise(e, 4)
      local cx, cy = x + w / 2, y + h / 2 - 8
      K.glow(cx, cy, 22, 16, C.orange, 0.12)
      tile(NOBODY, cx - 8, cy - 10 - sin(clock * 2) * 0.8, 16)
      K.text(T("errands.noneOut"), x + 10, cy + 10, 4.2, C.soft, "center", w - 20)
      K.settle(e)
      return
    end
    local ch = min(K.tall() and 56 or 36, (h - (Er.MAX - 1) * GAP) / Er.MAX)
    -- (the clock: os.time ticks once a second; the frames' clock makes it smooth in between)
    local t = os.time()
    if t ~= mv.secT then mv.secT, mv.secAt = t, clock end
    local tf = t + min(0.999, clock - mv.secAt)
    for i = 1, #out do
      local ein = K.stagger(since, i - 1, 0.06, 0.32)
      K.rise(ein, 5)
      drawTeamOut(i, out[i], K.R(x, y + (i - 1) * (ch + GAP), w, ch), tf, t, clock)
      K.settle(ein)
    end
    -- (the controller's focus gliding from team to team)
    if st.keys then
      if mv.outY == nil then mv.outY = st.out end
      mv.outY = K.approach(mv.outY, min(st.out, #out), mv.dt, 20)
      K.focusRing(K.R(x, y + (mv.outY - 1) * (ch + GAP), w, ch), 5)
    else
      mv.outY = nil
    end
  end

  local function drawConfetti(clock)
    local G = K.graphics()
    for i = 1, CONFETTI_N do
      local p = P[i]
      if p.live then
        local age = now() - p.t0
        if age > 1.4 then
          p.live = false
        else
          local px, py = p.x + p.vx * age, p.y + p.vy * age + 50 * age * age
          G.push()
          G.translate(K.X(px), K.Y(py))
          G.rotate(clock * 8 + p.spin * 6)
          K.col(p.c, min(1, (1.4 - age) / 0.4))
          local f = abs(cos(clock * 6 + p.spin * 4))
          G.rectangle("fill", -1.1 * K.sc, -0.5 * K.sc * f - 0.2 * K.sc, 2.2 * K.sc, 1 * K.sc * f + 0.4 * K.sc)
          G.pop()
        end
      end
    end
  end

  -- (what changed since the last frame starts its motion; the backdrop's colours eased to the chosen job's)
  local function track(clock)
    local dt = mv.lastT and max(0, min(0.1, clock - mv.lastT)) or 0
    mv.lastT, mv.dt = clock, dt
    if not mv.openAt then mv.openAt, mv.tabAt, mv.jobAt, mv.pickAt, mv.boxAt = clock, clock, clock, clock, clock end
    if mv.tab ~= st.tab then
      if mv.tab ~= nil then mv.tabAt = clock end
      mv.tab = st.tab
    end
    if mv.picking ~= st.picking then
      mv.picking, mv.pickAt, mv.boxAt, mv.boxDir, mv.curY, mv.top = st.picking, clock, clock, 0, nil, st.top
      if not st.picking then mv.tabAt, mv.jobAt = clock, clock end
    end
    if mv.box ~= st.box then
      if mv.box ~= nil then
        local d = st.box - mv.box
        if abs(d) > ((Bx.BOXES or 14) + 1) / 2 then d = -d end
        mv.boxAt, mv.boxDir = clock, d > 0 and 1 or -1
      end
      mv.box = st.box
    end
    if mv.job ~= st.job then mv.job, mv.jobAt = st.job, clock end
    local job
    if st.tab == "out" and not st.picking then
      local e = Er.out()[st.out]
      job = e and Er.job(e.job)
    else
      local p = post()
      job = p and Er.job(p.job)
    end
    local c1 = job and job.color or C.orange
    local c2 = job and job.types and TYPE[job.types[1]] or C.violet
    local rate = mv.coloured and 6 or 1000
    mv.coloured = true
    if K.accentTo then K.accentTo(c1) end   -- (the accent: where the colour is heading)
    mv.r, mv.g, mv.b = K.approach(mv.r, c1[1] / 255, dt, rate), K.approach(mv.g, c1[2] / 255, dt, rate),
      K.approach(mv.b, c1[3] / 255, dt, rate)
    mv.r2, mv.g2, mv.b2 = K.approach(mv.r2, c2[1] / 255, dt, rate), K.approach(mv.g2, c2[2] / 255, dt, rate),
      K.approach(mv.b2, c2[3] / 255, dt, rate)
    TINT[1], TINT[2], TINT[3] = mv.r * 255, mv.g * 255, mv.b * 255
  end

  function W.draw(body, clock, portrait)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    st.clip = body
    track(clock)
    K.backdrop(body, clock, mv.r, mv.g, mv.b, mv.r2, mv.g2, mv.b2)
    if st.party and st.party ~= st.partyDone then
      st.partyDone = st.party
      confetti(x + w / 2, y + h * 0.4)
    end
    if st.picking then
      drawPicker(x + M, y + 1, w - M * 2, h - M - 1, clock)
    else
      local tw = min(110, w - M * 2)
      drawTabs(x + (w - tw) / 2, y + 2, tw, clock)
      local top = y + 4.5 + K.tabH(8)
      local ah = y + h - M - top
      if st.tab == "jobs" then drawJobs(x + M, top, w - M * 2, ah, clock)
      else drawOut(x + M, top, w - M * 2, ah, clock) end
    end
    drawConfetti(clock)
    K.scissor(body)
    if st.toast and not K.toast(st.toast, clock, K.R(x, y, w, h), UI.red, UI.green, UI.hud) then st.toast = nil end
  end

  return W
end
