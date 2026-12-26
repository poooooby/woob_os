-- The healing machine's monitor: a screen over the field while the game's own machine runs. Nothing of the nurse's
-- is taken over -- her words, her YES / NO, the balls on the machine and the jingle are the game's. Ours watches
-- the machine (a probe per generation: is it running, how many balls are on it) and, while it runs, shows the
-- party as it came in and its health filling: the monitor powers on like a tube (a line of light across, opening
-- to the screen), each Pokémon loads onto it as its ball lands (its picture, its health run up to what it has), the bars fill under the jingle, each ticks as it
-- tops up (in the WoobOS theme's colours), and the screen folds back to a line and a dot once the machine is done. It never holds the game: the
-- nurse's next words come up under it.
-- The team "as it came in" is kept from the frame before the machine started (the Game Boy games heal the party
-- in the same step that starts their machine), so nothing in a script is wrapped.
--
--   Hm = healmon(deps)   deps: K (the kit) ; T ; now() ; on() -> the option ; monIconOf(mon, x, y, size, frame, a) ;
--                        probe = { active() -> bool, lit() -> balls on the machine | nil, party() -> list,
--                                  read(mon) -> hp, max, egg ; name(mon) -> its name ; type(mon) -> its
--                                  first type's id (the kit's K.TYPE) }
--   Hm.watch(t) (a frame's look at the machine; Hm.draw does it) ; Hm.draw(G, vp, clock) -> true while it shows ;
--   Hm.state() -> the state (tests) ; Hm.TIMING

local floor, max, min, sin, abs, pi = math.floor, math.max, math.min, math.sin, math.abs, math.pi

-- seconds: the tube on (a line across, then open), a row's light, its health read in, the wait after the last ball, a bar's fill and
-- the step between bars, how long the full screen stays once the machine is done, the tube off; `ball` a ball's
-- time where the machine can't be asked, `cap` the longest it stays whatever the machine says
local TIMING = { line = 0.14, open = 0.22, row = 0.22, load = 0.35, wait = 0.5, fill = 1.2, step = 0.08, linger = 0.9,
                 fold = 0.16, dot = 0.14, ball = 0.45, cap = 14 }

-- the screen's few colours of its own (the rest are the kit's, so the player's WoobOS theme dresses it as it does
-- every screen: glass over the drifting backdrop in Light / Dark / OLED, framed flat panels in Retro / Retro Dark).
-- The backdrop's two lights: the centre's pink and a clinic's teal -- the pink is the screen's accent
local BACK = { 0.93, 0.31, 0.43, 0.36, 0.78, 0.82 }
local C = {
  white = { 255, 255, 255 }, black = { 0, 0, 0 }, cross = { 236, 80, 110 }, body = { 226, 229, 236 },
  bodyHi = { 255, 255, 255 }, bodyLo = { 186, 190, 202 }, hp = { 52, 199, 89 }, mid = { 250, 176, 28 },
  low = { 240, 72, 62 }, grey = { 150, 152, 164 }, faint = { 220, 64, 64 }, track = { 60, 60, 70 },
  tile = { 150, 156, 172 },
}
local SHEEN_TOP, SHEEN_FOOT = { 255, 255, 255, 0.5 }, { 255, 255, 255, 0 }

return function(deps)
  local K, T, probe = deps.K, deps.T, deps.probe or {}
  local Hm = { TIMING = TIMING }
  local function now() return deps.now and deps.now() or 0 end
  local numText = K.textCache(function(n) return tostring(n) end)
  local maxText = K.textCache(function(n) return "/" .. tostring(n) end)

  -- the party as it stands (kept every idle frame) and the team shown (frozen when the machine starts)
  local snap, team = {}, {}
  for i = 1, 6 do
    snap[i] = { mon = nil, hp = 0, max = 0, egg = false, name = "" }
    team[i] = { mon = nil, hp = 0, max = 0, egg = false, name = "", fullAt = nil }
  end
  local st = { phase = "off", n = 0, snapN = 0, t0 = 0, endAt = nil, fillAt = nil, offAt = nil, lit = 0, litAt = { 0, 0, 0, 0, 0, 0 },
               team = team }
  function Hm.state() return st end

  local function ask(f, a)
    if type(f) ~= "function" then return nil end
    local ok, v, w, x = pcall(f, a)
    if ok then return v, w, x end
    return nil
  end

  local function keep()
    local party = ask(probe.party)
    local n = 0
    if type(party) == "table" then
      for i = 1, min(6, #party) do
        local mon = party[i]
        local s = snap[i]
        local hp, mx, egg = ask(probe.read, mon)
        if s.mon ~= mon then
          s.mon = mon
          s.name = tostring(ask(probe.name, mon) or "")
        end
        s.hp, s.max, s.egg = tonumber(hp) or 0, tonumber(mx) or 0, egg == true
        n = i
      end
    end
    for i = n + 1, 6 do snap[i].mon = nil end
    st.snapN = n
  end

  local function start(t)
    st.n = st.snapN
    for i = 1, 6 do
      local s, m = snap[i], team[i]
      m.mon, m.hp, m.max, m.egg, m.name, m.fullAt = s.mon, min(s.hp, s.max), s.max, s.egg, s.name, nil
      -- (its type, for its tile's colour: asked once, as the machine starts)
      local t1 = s.mon and ask(probe.type, s.mon)
      m.t1 = tonumber(t1)
      st.litAt[i] = 0
    end
    st.phase, st.t0, st.endAt, st.fillAt, st.offAt, st.lit = "on", t, nil, nil, nil, 0
  end

  -- when the last bar is full
  local function fillEnd()
    if not st.fillAt then return nil end
    return st.fillAt + TIMING.fill + TIMING.step * max(0, st.n - 1)
  end

  function Hm.watch(t)
    t = t or now()
    if deps.on and not deps.on() then
      st.phase = "off"
      return false
    end
    local active = ask(probe.active) == true
    if st.phase == "off" then
      if active and st.snapN > 0 then start(t) else keep() end
      if st.phase == "off" then return false end
    end
    local e = t - st.t0
    -- (the balls on the machine: the machine's own count, else by the clock)
    local lit = tonumber(ask(probe.lit))
    if not lit or not active then lit = floor(max(0, e - TIMING.line - TIMING.open) / TIMING.ball) + 1 end
    if not active then lit = max(lit, st.endAt and st.n or 0) end
    lit = min(st.n, max(st.lit, lit))
    -- (a ball that landed while the tube was still coming on loads as soon as it's open)
    for i = st.lit + 1, lit do st.litAt[i] = max(t, st.t0 + TIMING.line + TIMING.open) end
    st.lit = lit
    if not st.fillAt and lit >= st.n and e >= TIMING.line + TIMING.open then st.fillAt = t + TIMING.wait end
    if not active and not st.endAt then st.endAt = t end
    -- (done once the machine is and the bars are: it stays a moment, then folds away)
    if not st.offAt then
      local fe = fillEnd()
      if st.endAt and fe and t >= max(st.endAt, fe) + TIMING.linger then st.offAt = t
      elseif e >= TIMING.cap then st.offAt = t end
    end
    if st.offAt and t >= st.offAt + TIMING.fold + TIMING.dot then
      st.phase = "off"
      keep()
      return false
    end
    return true
  end

  -- a Pokémon's health shown now (0..1 of the way from what it had to full) ; -> hp, the fill's k
  local function healthOf(i, t)
    local m = team[i]
    if not st.fillAt then return m.hp, 0 end
    local k = K.inOut(max(0, min(1, (t - st.fillAt - TIMING.step * (i - 1)) / TIMING.fill)))
    if k >= 1 and not m.fullAt then m.fullAt = t end
    return m.hp + (m.max - m.hp) * k, k
  end
  Hm.healthOf = healthOf

  local function rect(G, x, y, w, h) G.rectangle("fill", K.X(x), K.Y(y), w * K.sc, h * K.sc) end
  local TYPE = K.TYPE or {}

  -- a heartbeat's trace beside a Pokémon's name: flat with a spike each beat, in colour `c`, `amp` units tall,
  -- `rate` beats a second across it (`ph` sets one row's apart from the next)
  local function trace(G, x, y, w, t, a, c, amp, rate, ph)
    local n = max(6, floor(w / 1.6))
    local step = w / n
    local px, py = x, y
    G.setLineWidth(max(1, 0.6 * K.sc))
    K.themeHold(true)
    K.col(c, a)
    for i = 1, n do
      local u = (i * step / 26 - t * rate + ph) % 1
      local dy = 0
      if u < 0.12 then dy = -amp * sin(u / 0.12 * pi)
      elseif u < 0.2 then dy = amp * 0.45 * sin((u - 0.12) / 0.08 * pi) end
      local nx, ny = x + i * step, y + dy
      G.line(K.X(px), K.Y(py), K.X(nx), K.Y(ny))
      px, py = nx, ny
    end
    K.themeHold(false)
  end

  -- a Pokémon's card: glass, as the party's are. Empty while its ball isn't on the machine (a Poké Ball's mark
  -- turning in it); then it slides in -- its picture on a tile of its type's colour, its name, its heartbeat, its
  -- health run up to what it had; fainted: a red wash; topped up: a tick on its tile, a light crossing the card
  local function drawRow(G, i, x, y, w, h, t, compact)
    local m = team[i]
    local rad = min(3.2, h * 0.24)
    local e = i <= st.lit and (t - st.litAt[i]) or -1
    local on = e >= 0
    if not m.mon or not on then
      local b = K.R(x, y, w, h)
      if not K.panel(b, "sunk") then K.glass(b, rad, m.mon and 0.26 or 0.12, nil, 0.4, 0.45) end
      if m.mon then
        K.ballMark(x + w / 2, y + h / 2, h * 0.3, t * 0.9 + i, C.white, 0.35 + 0.2 * abs(sin(t * 2.4 + i)))
      end
      return
    end
    local inK = K.outCubic(min(1, e / TIMING.row))
    local f0 = K.getFade()
    K.setFade(f0 * inK)
    x = x + (1 - inK) * 9
    local b = K.R(x, y, w, h)
    local hp, k = healthOf(i, t)
    local loadK = K.outCubic(min(1, e / TIMING.load))
    hp = hp * loadK
    local shown = floor(hp + 0.5)
    local full = m.fullAt ~= nil
    local out = shown <= 0 and not m.egg and m.max > 0
    K.glass(b, rad, 0.56)
    if out then
      K.col(C.faint, 0.16)
      K.box("fill", b, rad)
    end
    -- (as it lands: a light across it)
    if e < TIMING.row * 2 then
      K.col(C.white, 0.5 * (1 - e / (TIMING.row * 2)))
      K.box("fill", b, rad)
    end
    -- its picture on its type's tile
    local ts = h - 3
    local tb = K.R(x + 1.5, y + 1.5, ts, ts)
    local tc = not m.egg and m.t1 and TYPE[m.t1] or C.tile
    K.themeHold(true)
    K.col(out and C.grey or tc, out and 0.55 or 0.92)
    K.box("fill", tb, rad * 0.8)
    K.grad(K.R(tb[1], tb[2], ts, ts * 0.6), rad * 0.8, SHEEN_TOP, SHEEN_FOOT, 0.7)
    K.themeHold(false)
    if deps.monIconOf then
      local hop = e < 0.3 and 1.6 * sin(e / 0.3 * pi) or 0
      pcall(deps.monIconOf, m.mon, tb[1] + 0.5, tb[2] + 0.5 - hop, ts - 1, floor(t * 3) % 2, (out and (0.45 + 0.55 * k) or 1) * inK * f0)
      K.rescissor()
    end
    local tx = x + ts + 4
    local right = x + w - 3
    local fs = compact and 4.3 or 4.9
    if m.egg or m.max <= 0 then
      K.bold(m.egg and T("sum.egg") or m.name, tx, y + h / 2 - fs * 0.6, fs, K.UI.label)
      K.setFade(f0)
      return
    end
    -- (the numbers at the right, the name in what's left, its heartbeat between them)
    local hs = compact and 3.5 or 3.9
    local mt, nt = maxText(m.max), numText(shown)
    local mw, nw = K.width(mt, hs), K.width(nt, hs)
    K.text(mt, right - mw, y + 1.9, hs, K.UI.secondary)
    K.themeHold(full)
    K.bold(nt, right - mw - nw, y + 1.9, hs, full and C.hp or K.UI.label)
    K.themeHold(false)
    local ns = K.fit(m.name, fs, right - mw - nw - 15 - tx)
    K.bold(m.name, tx, y + 1.3 + (fs - ns) * 0.5, ns, K.UI.label)
    local r0 = m.max > 0 and hp / m.max or 0
    local trX = tx + K.width(m.name, ns) + 2.5
    local trW = right - mw - nw - 2.5 - trX
    if trW >= 8 then
      local ty = y + 1.3 + fs * 0.62
      if shown <= 0 then trace(G, trX, ty, trW, t, 0.8, C.grey, 0.45, 0.45, i * 0.37)
      elseif r0 <= 0.2 then trace(G, trX, ty, trW, t, 0.95, C.low, 1.1, 0.8, i * 0.37)
      elseif r0 <= 0.5 then trace(G, trX, ty, trW, t, 0.95, C.mid, 1.8, 1.05, i * 0.37)
      else trace(G, trX, ty, trW, t, 0.95, C.hp, 2.5, 1.3, i * 0.37) end
    end
    -- (the bar: what it had, growing; a bright tip while it fills, a flash as it tops up)
    local bh = compact and 2.4 or 2.9
    local by = y + h - bh - 2.2
    local bw = right - tx
    K.col(C.track, 0.2)
    K.box("fill", K.R(tx, by, bw, bh), bh / 2)
    local r = max(0, min(1, r0))
    K.themeHold(true)
    if bw * r >= 0.9 then
      K.col(r > 0.5 and C.hp or (r > 0.2 and C.mid or C.low))
      K.box("fill", K.R(tx, by, bw * r, bh), bh / 2)
      K.grad(K.R(tx, by, bw * r, bh * 0.55), bh / 2, SHEEN_TOP, SHEEN_FOOT, 0.55)
      if k > 0 and k < 1 then
        K.col(C.white, 0.9)
        K.box("fill", K.R(tx + bw * r - 1.8, by - 0.3, 1.8, bh + 0.6), bh / 2)
      end
    end
    if full then
      local f = (t - m.fullAt) / 0.5
      if f < 1 then
        K.col(C.white, 0.7 * (1 - f))
        K.box("fill", K.R(tx - f, by - f, bw + 2 * f, bh + 2 * f), bh / 2)
      end
      -- (a tick on its tile's corner, popping in)
      local pk = K.outBack(min(1, (t - m.fullAt) / 0.3))
      local cr = (compact and 2.3 or 2.7) * pk
      local ccx, ccy = tb[1] + ts - 1.2, tb[2] + ts - 1.2
      K.col(C.white)
      G.circle("fill", K.X(ccx), K.Y(ccy), (cr + 0.6) * K.sc)
      K.col(C.hp)
      G.circle("fill", K.X(ccx), K.Y(ccy), cr * K.sc)
      K.col(C.white)
      G.setLineWidth(max(1, 0.7 * K.sc))
      G.line(K.X(ccx - cr * 0.5), K.Y(ccy), K.X(ccx - cr * 0.1), K.Y(ccy + cr * 0.4), K.X(ccx + cr * 0.55), K.Y(ccy - cr * 0.4))
    end
    K.themeHold(false)
    if full then K.shine(b, 3.2, 0.2) end
    K.setFade(f0)
  end

  -- the tube's own texture over what it shows: scan lines, a band of light drifting down
  local function tube(G, x, y, w, h, t)
    K.col(C.black, K.theme() == "light" and 0.045 or 0.1)
    local yy = y + 1
    while yy < y + h do
      rect(G, x, yy, w, 0.45)
      yy = yy + 2
    end
    local by = y + ((t * 0.26) % 1.3 - 0.15) * h
    local top, foot = max(y, by), min(y + h, by + h * 0.14)
    if foot > top then
      K.col(C.white, 0.06)
      rect(G, x, top, w, foot - top)
    end
  end

  function Hm.draw(G, vp, clock)
    local t = now()
    if not Hm.watch(t) then return false end
    local scale = tonumber(vp.scale) or ((tonumber(vp.gameWidth) or 240) / 240)
    K.place(G, tonumber(vp.gameX) or 0, tonumber(vp.gameY) or 0, scale, clock)
    local pw = (tonumber(vp.gameWidth) or 0) / scale
    local ph = (tonumber(vp.gameHeight) or 0) / scale
    if pw <= 0 then pw = 240 end
    if ph <= 0 then ph = 160 end
    -- (inside the window, where the picture is bigger than it)
    local x1, x2 = 0, pw
    if tonumber(vp.width) then x1, x2 = max(0, -K.ox / scale), min(pw, (vp.width - K.ox) / scale) end
    local compact = x2 - x1 < 200
    -- (the window in the picture's units: what's above the picture, and how wide and tall the window is)
    local above = max(0, K.oy / scale)
    local winW, winH = tonumber(vp.width) or pw * scale, tonumber(vp.height) or ph * scale
    -- (a wide window: an upright screen in the right third, one Pokémon a row, the player and the nurse in view
    -- beside it; a tall one: the wide screen, two across as the machine's tray holds them, above the picture
    -- where the window has the room, else over the field's middle; one alone has the screen to itself)
    local upright = winW >= winH
    st.upright = upright
    local cols = (upright or st.n <= 1) and 1 or 2
    local rows = max(1, floor((st.n + cols - 1) / cols))
    local rowH = compact and 15 or 17
    local headH, pad, gap = upright and 20 or 11.5, 4, upright and 1.5 or 2
    -- (the window's own edges, in the picture's units)
    local wx1, wy1 = -K.ox / scale, -above
    local wx2, wy2 = wx1 + winW / scale, wy1 + winH / scale
    local w, h, cx, cy
    if upright then
      -- (rows as tall as the room above the words' box allows)
      local room = ph - 52 - pad * 2 - headH - 2 - (rows - 1) * gap
      rowH = max(12, min(17, floor(room / rows)))
      h = pad * 2 + headH + rows * rowH + (rows - 1) * gap + 2
      -- (the window's right third, against its edge; never too narrow for a row, nor wider than one needs)
      w = max(compact and 60 or 76, min(112, (wx2 - wx1) / 3 - 4))
      cx = wx2 - w / 2 - 3.5
      cy = max(wy1 + h / 2 + 2, min((wy1 + wy2) / 2, ph - 50 - h / 2))
    else
      h = pad * 2 + headH + rows * rowH + (rows - 1) * gap + 2
      w = min(cols == 1 and (compact and 124 or 140) or (compact and 152 or 204), x2 - x1 - 8)
      cx = (x1 + x2) / 2
      -- (above the picture, as far up as it must go to stay in the window; into the picture's top where the
      -- room above is short)
      if above >= h * 0.5 then cy = max(wy1 + h / 2 + 2, -h / 2 - 3)
      else cy = max(h / 2 + 4, min(ph / 2, ph - 50 - h / 2)) end
    end
    -- ------- the tube coming on and going off: a line across, then open; back to a line, then a dot
    local e = t - st.t0
    local kw, kh, glow = 1, 1, 0
    if st.offAt then
      local o = t - st.offAt
      kh = 1 - K.outCubic(min(1, o / TIMING.fold))
      kw = 1 - K.inOut(max(0, min(1, (o - TIMING.fold) / TIMING.dot)))
      glow = min(1, o / TIMING.fold)
    else
      kw = K.outCubic(min(1, e / TIMING.line))
      local oe = (e - TIMING.line) / TIMING.open
      kh = oe <= 0 and 0 or min(1.04, K.outBack(min(1, oe)))
      glow = 1 - max(0, min(1, (e - TIMING.line) / (TIMING.open * 1.6)))
    end
    local bw, bh = max(2, w * kw), max(1.2, h * kh)
    local bx, by = cx - bw / 2, cy - bh / 2
    st.theme = K.themeName()
    K.accent(nil)
    -- ------- the monitor's body round the screen: aluminium in the glass themes, a framed panel in the Retro ones
    local body = K.R(bx - 2.2, by - 2.2, bw + 4.4, bh + 4.4)
    if not K.panel(body, "float") then
      K.shadow(body, 5, 1.6, 0.3 * min(1, kh * 2))
      K.col(C.bodyLo)
      K.box("fill", K.R(body[1], body[2] + 0.7, body[3], body[4]), 5)
      K.col(C.body)
      K.box("fill", body, 5)
      K.grad(K.R(body[1], body[2], body[3], min(body[4], 6)), 5, SHEEN_TOP, SHEEN_FOOT, 0.8)
      K.ring(body, 5, C.bodyHi, 0.7, 0.35)
    end
    -- ------- the screen: the kit's backdrop in the centre's colours (its accent from here on), clipped to the
    -- tube as it opens
    local scr = K.R(bx, by, bw, bh)
    K.backdrop(scr, clock or t, BACK[1], BACK[2], BACK[3], BACK[4], BACK[5], BACK[6])
    local ca = st.offAt and max(0, 1 - (t - st.offAt) / (TIMING.fold * 0.7))
      or K.outCubic(max(0, min(1, (e - TIMING.line - TIMING.open * 0.3) / 0.25)))
    if ca > 0.01 and kh > 0.25 then
      local f0 = K.getFade()
      K.setFade(f0 * ca)
      local x, y = cx - w / 2, cy - h / 2
      -- ------- the head: the centre's cross, its name on the accent's slanted plate, what the machine is doing
      local hy = y + pad
      K.themeHold(true)
      K.col(C.white)
      K.box("fill", K.R(x + pad, hy, 9, 9), 2.4)
      K.col(C.cross)
      rect(G, x + pad + 3.6, hy + 1.7, 1.8, 5.6)
      rect(G, x + pad + 1.7, hy + 3.6, 5.6, 1.8)
      K.themeHold(false)
      local title = T("nurse.title")
      local roomT = (upright and w - pad * 2 - 11 or w * 0.56 - 11)
      if not K.titlePlate(title, x + pad + 11, hy + 0.4, roomT, 8.2, 4.5) then
        local ts = K.fit(title, 4.6, roomT)
        K.bold(title, x + pad + 11.5, hy + 2.2 + (4.6 - ts) * 0.5, ts, K.UI.label)
      end
      -- (its word on a capsule with a lamp: glass while it works, green once every one is healed)
      local done = fillEnd() ~= nil and t >= fillEnd()
      local word = done and T("heal.done") or (st.fillAt and t >= st.fillAt and T("heal.restore") or T("heal.read"))
      local ws = K.fit(word, 4, upright and w - pad * 2 - 12 or w * 0.34)
      local ww = K.width(word, ws)
      local pw = ww + 9.5
      local py = upright and hy + 10.6 or hy + 0.9
      local px = upright and x + pad or x + w - pad - pw
      local pill = K.R(px, py, pw, 7.2)
      if done then
        K.themeHold(true)
        K.col(C.hp)
        K.box("fill", pill, 3.6)
        K.themeHold(false)
        K.shine(pill, 2.2, 0.35)
      elseif not K.panel(pill, "raised") then
        K.glass(pill, 3.6, 0.6)
      end
      K.themeHold(true)
      K.col(done and C.white or C.cross, done and 1 or (0.35 + 0.65 * abs(sin(t * 6))))
      G.circle("fill", K.X(px + 3.6), K.Y(py + 3.6), 1.3 * K.sc)
      K.themeHold(false)
      K.themeHold(done)
      K.bold(word, px + 6.4, py + 3.6 - ws * 0.62, ws, done and C.white or K.UI.label)
      K.themeHold(false)
      -- ------- the party
      local cw = (w - pad * 2 - gap * (cols - 1)) / cols
      local top = hy + headH + 1
      for i = 1, rows * cols do
        local col, row = (i - 1) % cols, floor((i - 1) / cols)
        drawRow(G, i, x + pad + col * (cw + gap), top + row * (rowH + gap), cw, rowH, t, compact or rowH < 15)
      end
      K.setFade(f0)
    end
    tube(G, bx, by, bw, bh, t)
    -- (the light it comes on with, and goes off into)
    if glow > 0.01 then
      K.themeHold(true)
      K.col(C.white, 0.75 * glow)
      K.box("fill", scr)
      K.themeHold(false)
    end
    K.scissor(nil)
    K.accent(nil)
    G.setColor(1, 1, 1, 1)
    return true
  end

  return Hm
end
