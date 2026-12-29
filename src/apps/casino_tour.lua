-- Meowth's tour of R//OCKET.EXE's lobby: the first time the lobby opens (Settings "casinoTourSeen"), and again
-- whenever Meowth's box in the ticker is tapped (or L pressed). The lobby dims; Meowth scurries out of his box to the
-- middle, growing as he comes, and welcomes the player; then he walks to each part in turn -- the Cage, the Prize
-- Vault, the account feed, the games -- and that part is lit through the dark, a border drawn round it as he gets
-- there, while he says what it's for (his lines "host.tour.<stop>.<n>", the shared speech panel: src/apps/
-- casino_host.lua); last, his own box (tap him for this again), a goodbye, and he scurries back as the dark lifts.
-- A part the window has no room for (the feed on a small screen) is passed over. A or a tap: the next line (or, while
-- he walks, there at once); B: the tour ends there (he goes home).
-- His gifts (the chips: src/casino.lua's Cs.welcome / Cs.daily): the first tour, in a save he never welcomed, has a stop
-- before the goodbye where he hands over Cs.WELCOME on the house (B on that tour goes straight to it; the window closed
-- before it: given quietly); a tour asked for again has none. Any other first opening of the lobby on a day: Cs.DAILY,
-- said from his box (no dark, nothing held up) with a spray of coins. env.casinoGifts == false: neither (the tests'
-- and drivers' Casinos, beside the player's own save).
--
--   tour = casinoTour(env, Ck, Hs, lobby, st, session)   (src/apps/casino.lua: lobby its L, whose L.geo says where each
--                                                  part was drawn; st the Casino's state: st.tourOut while he's out)
--   tour.first()    the tour, if it was never seen (marks it seen as it starts); else the day's gift
--   tour.start(first)  the tour now (first: the welcome's stop in it)
--   tour.active() -> it's on ; tour.input(input) ; tour.tap(arg) ; tour.hints() ; tour.draw(body, clock)
--   tour.close()    the window closing (a welcome not yet handed over: given)
--   tour._test = { state, stops, host }
-- Nothing is made in a draw: the stops are made when the tour starts, the lines are words already there (T(key)).

local floor, max, min, sin, abs = math.floor, math.max, math.min, math.sin, math.abs

local FADE = 0.45      -- the dark coming down, and lifting
local WALK = 0.8       -- from one place to the next
local OUT = 1.0        -- out of his box to the middle
local DRAW = 0.45      -- the border drawn round a part
local DARK = 0.74
local TAP_NEXT = 9107  -- the hit over everything while the tour's on
local STOPS = {
  { id = "hello", lines = 2, faces = { "Joyous", "Happy" }, pose = true },
  { id = "cage", target = "cage", lines = 2, faces = { "Happy", "Determined" } },
  { id = "vault", target = "vault", lines = 2, faces = { "Inspired", "Worried" } },
  { id = "feed", target = "feed", lines = 1, faces = { "Normal" } },
  { id = "games", target = "games", lines = 1, faces = { "Happy" } },
  { id = "again", target = "meowth", lines = 1, faces = { "Joyous" } },
  { id = "gift", target = "chips", lines = 1, faces = { "Joyous" }, gift = true },
  { id = "bye", lines = 1, faces = { "Joyous" }, pose = true },
}
local DAILY_LINES = 3   -- host.tour.daily.1..3
local DAILY_HOLD = 5
local SAY_SIZES = { 3.8, 3.5, 3.2, 3.0 }
local HINTS = { { "A", "hint.next" }, { "B", "hint.skip" } }

return function(env, Ck, Hs, lobby, st, session)
  local K, T = env.K, env.T
  local C, RK = Ck.C, Ck.ROCKET
  local Cs = env.casino
  local function G() return K.graphics() end
  local function now() return env.now and env.now() or 0 end
  local function sess() return session and session() or (env.session and env.session()) end
  local function se(name) if env.se then pcall(env.se, name) end end
  local geo = lobby and lobby.geo
  local host = Hs and Hs.new({ key = "meowth", name = "host.name.meowth", words = "host.tour", idle = false })

  local tour = {}
  -- (the walk: where he was, where he's going, since when; px his size in units a sprite pixel)
  local S = {
    on = false, phase = "off", t0 = 0, stop = 0, line = 0, said = 0, lineKey = nil,
    fx = 0, ffoot = 0, fpx = 0.2, tx = 0, tfoot = 0, tpx = 0.2, walkT0 = 0, walkLen = 0, arrived = true,
    dark = 0, darkTo = 0, holeA = 0, drawT0 = -10, hx = 0, hy = 0, hw = 0, hh = 0, hole = false,
    endAt = 0, inited = false, gift = false, paid = false, giftAt = 0, dailyWant = false, dailyAt = -10,
  }
  local stops = {}
  local lineKeys = {}
  local drawDaily
  tour._test = { state = S, stops = stops, host = host }

  local function seen()
    if env.casinoTourSeen then return env.casinoTourSeen() end
    return env.setting and env.setting("casinoTourSeen", false) == true
  end
  local function markSeen()
    if env.casinoTourMark then return env.casinoTourMark() end
    if env.setSetting then env.setSetting("casinoTourSeen", true) end
  end

  -- a part as the lobby drew it this frame (nil: not on screen)
  local function rectOf(name)
    -- (the head's R-Chips: the Casino window's, where the welcome lands)
    if name == "chips" then return st.chipsR and st.chipsR[3] > 0 and st.chipsR or nil end
    local r = geo and name and geo[name]
    if not r or r.f ~= geo.f or r[3] <= 0 then return nil end
    return r
  end

  -- his place: in his box (tiny), in the middle (big), or beside a part (the foot row's: over it; else beside it,
  -- towards the middle)
  local body = { 0, 0, 1, 1 }
  local function spriteH() return max(8, Ck.spriteH("meowth")) end
  local function boxSpot()
    local r = rectOf("meowth")
    if not r then return body[1] + 8, body[2] + body[4] - 2, Ck.snap(6 / spriteH()) end
    local px = max(1, floor((r[4] - 1.4) / spriteH() * K.sc)) / K.sc
    return r[1] + r[3] / 2, r[2] + r[4] - 0.9, px
  end
  local function middleSpot()
    local h = min(body[4] * 0.34, 42)
    return body[1] + body[3] / 2, body[2] + body[4] * 0.6, Ck.snap(h / spriteH())
  end
  local function partSpot(r)
    local px = Ck.snap(min(body[4] * 0.17, 24) / spriteH())
    local half = 13 * px
    local tall = spriteH() * px
    local bx, by, bw, bh = body[1], body[2], body[3], body[4]
    local x, foot
    if r[2] + r[4] / 2 > by + bh * 0.72 then
      -- (the foot row: standing over it)
      x, foot = r[1] + r[3] / 2, r[2] - 1.2
    elseif r[1] + r[3] / 2 < bx + bw / 2 then
      x, foot = r[1] + r[3] + half + 3, min(by + bh - 2, r[2] + max(tall + 2, r[4] * 0.55))
    else
      x, foot = r[1] - half - 3, min(by + bh - 2, r[2] + max(tall + 2, r[4] * 0.55))
    end
    x = max(bx + half + 1, min(bx + bw - half - 1, x))
    foot = max(by + tall + 2, foot)
    return x, foot, px
  end

  -- where he's going next: a stop's spot; and the hole the dark leaves round its part
  local function goTo(x, foot, px, len)
    local t = now()
    local cx, cfoot, cpx = tour.pos(t)
    S.fx, S.ffoot, S.fpx = cx, cfoot, cpx
    S.tx, S.tfoot, S.tpx = x, foot, px
    S.walkT0, S.walkLen, S.arrived = t, len, false
  end
  function tour.pos(t)
    local k = S.walkLen > 0 and min(1, max(0, (t - S.walkT0) / S.walkLen)) or 1
    local e = K.inOut(k)
    return S.fx + (S.tx - S.fx) * e, S.ffoot + (S.tfoot - S.ffoot) * e - sin(k * math.pi) * (S.arrived and 0 or 1.2),
      S.fpx + (S.tpx - S.fpx) * e, k
  end

  local function showLine()
    local stop = stops[S.stop]
    if not (stop and host) then return end
    local key = lineKeys[S.stop][S.line]
    if stop.gift then
      -- (the welcome: handed over as he says so; the coins from him, the head's count rolling up)
      local n = S.paid and Cs.WELCOME or (Cs and Cs.welcome and Cs.welcome(sess()) or 0)
      if not S.paid and n > 0 then
        S.paid, S.giftAt = true, now()
        local mx, foot, px = tour.pos(S.giftAt)
        Ck.burst(mx, foot - spriteH() * px * 0.6, 22)
        if lobby and lobby.refresh then lobby.refresh() end
        se("ui.money")
      end
      S.paid = true
      if key then Hs.show(host, T.f(key, tostring(n > 0 and n or Cs.WELCOME)), stop.faces[S.line] or "Normal", 3, 600) end
    elseif key then Hs.show(host, T(key), stop.faces[S.line] or "Normal", 3, 600) end
    -- (a flourish at the start and the end: his pose -- a hop at that size would leave a small screen)
    if stop.pose and S.line == 1 then Hs.act(host, "Pose", true) end
    S.said = S.line
  end

  local function enter(i)
    S.stop, S.line, S.said = i, 1, 0
    local stop = stops[i]
    if not stop then return end
    if host then Hs.quiet(host) end
    S.hole = false
    local r = stop.target and rectOf(stop.target)
    if r then
      local x, foot, px = partSpot(r)
      goTo(x, foot, px, WALK)
      S.hx, S.hy, S.hw, S.hh, S.hole = r[1], r[2], r[3], r[4], true
    else
      local x, foot, px = middleSpot()
      goTo(x, foot, px, i == 1 and OUT or WALK)
    end
    S.drawT0 = -10
    se("ui.move")
  end

  local function finish()
    if S.phase == "out" or S.phase == "off" then return end
    S.phase = "out"
    if host then Hs.quiet(host) end
    S.hole = false
    local x, foot, px = boxSpot()
    goTo(x, foot, px, OUT)
    S.darkTo, S.endAt = 0, now() + OUT
    se("ui.back")
  end

  function tour.start(first)
    if S.on then return end
    -- (the welcome: the first tour's, in a save he never welcomed)
    S.gift = first == true and env.casinoGifts ~= false and Cs ~= nil and Cs.welcome ~= nil and not Cs.data().welcomed
    S.paid = false
    -- (the stops this window has room for: a part not drawn last frame is passed over)
    for i = #stops, 1, -1 do stops[i] = nil end
    for _, stop in ipairs(STOPS) do
      if (not stop.target or stop.gift or rectOf(stop.target)) and (S.gift or not stop.gift) then
        stops[#stops + 1] = stop
        local keys = lineKeys[#stops] or {}
        for n = 1, stop.lines do keys[n] = "host.tour." .. stop.id .. "." .. n end
        lineKeys[#stops] = keys
      end
    end
    S.on, S.phase, S.t0, S.darkTo = true, "walk", now(), DARK
    st.tourOut = true
    local x, foot, px = boxSpot()
    S.fx, S.ffoot, S.fpx, S.tx, S.tfoot, S.tpx, S.walkLen, S.arrived = x, foot, px, x, foot, px, 0, true
    enter(1)
    se("ui.appOpen")
  end
  -- (the first time: started from the next draw, which knows the window's size and where the lobby's parts are)
  function tour.first()
    if S.inited then return end
    S.inited = true
    if seen() then
      S.dailyWant = env.casinoGifts ~= false
      return
    end
    S.want = true
  end
  -- (the window closing: a welcome not yet handed over is given all the same)
  function tour.close()
    if S.gift and not S.paid and Cs and Cs.welcome then
      S.paid = true
      Cs.welcome(sess())
    end
  end
  function tour.active() return S.on end

  local function nextStep()
    if not S.on then return end
    if S.phase == "out" then return end
    local t = now()
    local _, _, _, k = tour.pos(t)
    if not S.arrived and k < 1 then
      -- (still walking: there at once)
      S.walkT0 = t - S.walkLen
      return
    end
    local stop = stops[S.stop]
    if stop and S.line < stop.lines then
      S.line = S.line + 1
      showLine()
      se("ui.move")
      return
    end
    if S.stop < #stops then enter(S.stop + 1) else finish() end
  end
  -- (B: the tour ends -- on the first, after the welcome's stop)
  local function skip()
    if S.gift and not S.paid and S.phase ~= "out" then
      for i, stop in ipairs(stops) do
        if stop.gift and i > S.stop then return enter(i) end
      end
    end
    finish()
  end
  function tour.input(input)
    if input:wasPressed("b") then skip()
    elseif input:wasPressed("a") or input:wasPressed("start") then nextStep() end
    return true
  end
  function tour.tap(arg) nextStep() end
  function tour.hints() return T.list(HINTS) end

  -- ------- drawing (nothing made here)

  -- the dark over the body, with the part's hole in it
  local function drawDark(a)
    if a <= 0.005 then return end
    local g = G()
    local bx, by, bw, bh = body[1], body[2], body[3], body[4]
    K.col(C.black, a)
    if S.hole and S.holeA > 0.01 then
      local m = 1.6
      local x0, y0 = max(bx, S.hx - m), max(by, S.hy - m)
      local x1, y1 = min(bx + bw, S.hx + S.hw + m), min(by + bh, S.hy + S.hh + m)
      g.rectangle("fill", K.X(bx), K.Y(by), bw * K.sc, (y0 - by) * K.sc)
      g.rectangle("fill", K.X(bx), K.Y(y1), bw * K.sc, (by + bh - y1) * K.sc)
      g.rectangle("fill", K.X(bx), K.Y(y0), (x0 - bx) * K.sc, (y1 - y0) * K.sc)
      g.rectangle("fill", K.X(x1), K.Y(y0), (bx + bw - x1) * K.sc, (y1 - y0) * K.sc)
      -- (the hole itself only lifts as it opens)
      K.col(C.black, a * (1 - S.holeA))
      g.rectangle("fill", K.X(x0), K.Y(y0), (x1 - x0) * K.sc, (y1 - y0) * K.sc)
    else
      g.rectangle("fill", K.X(bx), K.Y(by), bw * K.sc, bh * K.sc)
    end
  end
  -- the border drawn round the part: its four sides traced in turn, then brackets and a pulse
  local function drawBorder(t)
    if not S.hole then return end
    local p = min(1, (t - S.drawT0) / DRAW)
    if p <= 0 then return end
    local g = G()
    local m = 1.6
    local x, y, w, h = S.hx - m, S.hy - m, S.hw + m * 2, S.hh + m * 2
    local per = (w + h) * 2
    local left = per * K.outCubic(p)
    g.setLineWidth(max(1, 0.75 * K.sc))
    K.col(RK.amber, 0.95)
    -- (top, right, bottom, left, from the top left)
    local seg = min(left, w)
    g.line(K.X(x), K.Y(y), K.X(x + seg), K.Y(y))
    left = left - seg
    if left > 0 then
      seg = min(left, h)
      g.line(K.X(x + w), K.Y(y), K.X(x + w), K.Y(y + seg))
      left = left - seg
    end
    if left > 0 then
      seg = min(left, w)
      g.line(K.X(x + w), K.Y(y + h), K.X(x + w - seg), K.Y(y + h))
      left = left - seg
    end
    if left > 0 then
      seg = min(left, h)
      g.line(K.X(x), K.Y(y + h), K.X(x), K.Y(y + h - seg))
    end
    if p >= 1 then
      local pulse = 0.55 + 0.45 * K.pulse()
      Ck.brackets(K.R(x - 1, y - 1, w + 2, h + 2), min(6, w / 4, h / 3), RK.amber, pulse)
      Ck.glow(x + w / 2, y + h / 2, w * 0.7, h * 0.7, RK.amber, 0.06 * pulse)
    end
  end

  -- the speech panel by him: over his head, else under his feet, else beside him -- never over the part shown
  local function over(x, y, w, h)
    if not S.hole then return false end
    return x < S.hx + S.hw + 1.6 and x + w > S.hx - 1.6 and y < S.hy + S.hh + 1.6 and y + h > S.hy - 1.6
  end
  local function drawPanel(mx, foot, px)
    if not host or Hs.alpha(host) <= 0.01 then return end
    local bx, by, bw, bh = body[1], body[2], body[3], body[4]
    local fs = bw < 150 and 3.4 or 3.8
    local pw = min(bw - 8, max(80, min(140, bw * 0.46)))
    local ph = Hs.bubbleH(host, pw, fs)
    local tall = spriteH() * px
    local half = 13 * px
    local function clampX(x) return max(bx + 3, min(bx + bw - 3 - pw, x)) end
    -- (the candidates, in order)
    local x, y = clampX(mx - pw / 2), foot - tall - ph - 4
    local tailX, tailY = mx, foot - tall - 1
    if y < by + 3 or over(x, y, pw, ph) then
      x, y, tailX, tailY = clampX(mx - pw / 2), foot + 3, mx, foot + 0.5
      if y + ph > by + bh - 2 or over(x, y, pw, ph) then
        -- (beside him: the side with the room)
        local cy = max(by + 3, min(by + bh - 3 - ph, foot - tall / 2 - ph / 2))
        if mx - half - 4 - pw >= bx + 2 and not over(mx - half - 4 - pw, cy, pw, ph) then
          x, y, tailX, tailY = mx - half - 4 - pw, cy, mx - half + 1, foot - tall / 2
        else
          x, y, tailX, tailY = clampX(mx + half + 4), cy, mx + half - 1, foot - tall / 2
          if over(x, y, pw, ph) then x, y, tailX, tailY = clampX(mx - pw / 2), max(by + 3, foot - tall - ph - 4), nil, nil end
        end
      end
    end
    Hs.bubble(host, K.R(x, y, pw, ph), tailX, tailY, fs)
  end

  -- the day's gift: asked for once the lobby's drawn (his box placed); said from his box, coins out of it
  function drawDaily(b, clock)
    if S.dailyWant and geo and geo.f > 0 then
      S.dailyWant = false
      local n = Cs and Cs.daily and Cs.daily(sess()) or 0
      if n > 0 and host then
        local mx, foot = boxSpot()
        S.dailyAt = now()
        Hs.show(host, T.f("host.tour.daily." .. (Cs.dayOf() % DAILY_LINES + 1),
          tostring(n)), "Joyous", 3, DAILY_HOLD)
        Hs.act(host, "Hop", true)
        if lobby and lobby.moved then lobby.moved() end
        if lobby and lobby.refresh then lobby.refresh() end
        Ck.burst(mx, foot - 4, 14)
        se("ui.money")
      end
    end
    local on = now() - S.dailyAt <= DAILY_HOLD + 1.5
    st.meowthSays = on and host ~= nil and Hs.alpha(host) > 0.01
    if not on or st.sub then return end
    local mx, foot, px = boxSpot()
    K.themeHold(true)
    -- (in the monitor host's place, his face in it, the tail down to his box; else over his box)
    local r = rectOf("say")
    if r and st.meowthSays then
      local face = min(r[4] - 3, 12)
      face = face >= 7 and face or nil
      -- (the words' size: the largest that fits the panel, measured once a line and size of panel)
      if S.sayW ~= r[3] or S.sayH ~= r[4] or S.sayText ~= host.text then
        S.sayW, S.sayH, S.sayText = r[3], r[4], host.text
        S.saySize = 2.8
        for _, size in ipairs(SAY_SIZES) do
          if Hs.bubbleH(host, r[3], size, face) <= r[4] then S.saySize = size break end
        end
      end
      Hs.bubble(host, r, mx, foot - spriteH() * px, S.saySize, 1, face)
    else
      drawPanel(mx, foot, px)
    end
    K.themeHold(false)
    Ck.particles(clock, b)
  end

  function tour.draw(b, clock)
    body[1], body[2], body[3], body[4] = b[1], b[2], b[3], b[4]
    if S.want and geo and geo.f > 0 then
      S.want = false
      markSeen()
      tour.start(true)
    end
    if not S.on then
      drawDaily(b, clock)
      return
    end
    local t = now()
    local dt = S.lastT and max(0, min(0.1, t - S.lastT)) or 0
    S.lastT = t
    S.dark = K.approach(S.dark, S.darkTo, dt, 7)
    local mx, foot, px, k = tour.pos(t)
    -- (arrived: the hole opens, the border's drawn, the first line)
    if not S.arrived and k >= 1 then
      S.arrived = true
      if S.phase ~= "out" then
        S.drawT0 = t
        if S.said < S.line then showLine() end
      end
    end
    S.holeA = K.approach(S.holeA, (S.hole and S.arrived) and 1 or 0, dt, 9)
    K.themeHold(true)
    drawDark(S.dark)
    if S.phase ~= "out" then drawBorder(t) end
    -- him: walking (facing the way he goes), or standing facing the player
    Ck.shadow("meowth", mx, foot, px, 0.8)
    if not S.arrived and k < 1 then
      local flip = S.tx < S.fx
      Ck.sprite("meowth", "Walk", t, mx, foot, px, flip)
    elseif host then
      Hs.sprite(host, mx, foot, px)
    else
      Ck.sprite("meowth", "Idle", t, mx, foot, px)
    end
    if S.phase ~= "out" and S.arrived then drawPanel(mx, foot, px) end
    K.themeHold(false)
    -- (the welcome's coins, out of him)
    if S.giftAt > 0 and t - S.giftAt < 2 then Ck.particles(clock, b) end
    -- (over everything: a tap is the next line)
    K.addHit(b, "win", TAP_NEXT)
    -- (home again: the tour's done)
    if S.phase == "out" and S.arrived and S.dark < 0.02 then
      S.on, S.phase = false, "off"
      st.tourOut = false
    end
  end

  return tour
end
