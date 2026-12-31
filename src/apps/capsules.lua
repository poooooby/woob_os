-- The Ball Capsules app (HeartGold / SoulSilver): the twelve capsules on a shelf, the chosen one beside them with who
-- wears it, and a page to decorate it: the capsule big, the Seal case beside it (upright: under it).
--   buttons  the shelf: the D-pad a capsule, A its buttons (Decorate, Put On / Take Off, Swap, Try It), B closes.
--            Decorating: A takes a Seal out of the case, the D-pad moves it, A places it, B puts it back; Left from the
--            case (upright: Up) goes over to the capsule, where the D-pad picks a Seal on it and A lifts it; L / R the
--            case's pages, START tries it, B is done
--   touch    drag a Seal onto the capsule, about on it, or off it (back into the case); a tap puts one on by itself
-- Try It: the Ball opens with its Seals bursting, as in a battle, and the one who wears it comes out.
-- Everything is the save's own at once; a capsule with nothing on it comes off whoever wears it as the page closes.
--
--   window(ctx, env) -> win (src/apps.lua)   env.capsules (src/gen4/capsules.lua), env.monIcon, env.monPic

local floor, ceil, max, min, sin, cos, abs, sqrt = math.floor, math.ceil, math.max, math.min, math.sin, math.cos, math.abs, math.sqrt

local M, GAP = 3, 2.5
local A = { CAP = 100, BTN = 200, KIND = 300, SEAL = 500, PREV = 601, NEXT = 602, BACK = 603, TRY = 604, OFF = 605, WHO = 700, STOP = 799 }
local C = {
  ink = { 28, 28, 30 }, soft = { 112, 112, 120 }, white = { 255, 255, 255 }, black = { 0, 0, 0 }, accent = { 10, 132, 255 },
  gold = { 255, 200, 64 }, wall = { 226, 84, 132 }, wall2 = { 255, 176, 120 },
  -- (a capsule's glass, from its rim to its middle: dark, so the Seals stand out)
  rim = { 30, 34, 62 }, mid = { 78, 92, 150 }, shine = { 236, 244, 255 }, night = { 14, 16, 34 }, ball = { 232, 56, 60 },
}
local BUTTONS = { "decorate", "wear", "swap", "try" }
local HINTS = {
  shelf = { { "+", "caps.hint.capsule" }, { "A", "hint.choose" }, { "START", "caps.try" }, { "B", "hint.close" } },
  pane = { { "+", "hint.choose" }, { "A", "hint.ok" }, { "B", "hint.back" } },
  swap = { { "+", "caps.hint.capsule" }, { "A", "caps.swap" }, { "B", "hint.cancel" } },
  wear = { { "+", "hint.choose" }, { "A", "caps.put" }, { "B", "hint.cancel" } },
  case = { { "A", "hint.pick" }, { "L R", "hint.page" }, { "START", "caps.try" }, { "B", "caps.done" } },
  ball = { { "A", "hint.pick" }, { "+", "caps.hint.seal" }, { "START", "caps.try" }, { "B", "caps.done" } },
  hold = { { "+", "hint.move" }, { "A", "hint.drop" }, { "B", "caps.off" } },
  show = { { "A", "hint.close" } },
}
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })
local TICKS = 30        -- the game's own steps a second
local OPEN = 14         -- the Ball drops this many before it opens
local DIRS = { left = { -1, 0 }, right = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 } }
local WAYS = { "left", "right", "up", "down" }

return function(ctx, env)
  local K, Cp, T = env.K, env.capsules, env.T or NO_T
  local W = { title = T("app.capsules") }
  local function session() return ctx.session or (env.session and env.session()) end
  local function se(name) if env.se then pcall(env.se, name) end end
  local function haptic(kind) if env.haptic then env.haptic(kind) end end
  local function now() return env.now and env.now() or 0 end

  -- mode: "shelf" | "pane" (its buttons) | "swap" | "wear" | "edit" ; at: the capsule ; btn, who: what's chosen there
  -- (decorating) side "case" | "ball", kind: the place in the case, on: the Seal on the capsule, hold: { id, dx, dy, new }
  local st = { mode = "shelf", at = 1, btn = 1, who = 1, other = nil, side = "case", kind = 1, on = 1, hold = nil, pad = false,
               kinds = Cp.kinds(session()), per = 8, page = 0, show = nil, toast = nil, changed = false, wide = true, cols = 4, ccols = 2 }
  W.state = st
  local geo = { bx = 0, by = 0, r = 1 }
  W.geo = geo
  local mv = { openAt = nil, lastT = nil, edit = 0, landAt = -10, landX = 0, landY = 0 }
  local press = { down = false, x = 0, y = 0, id = nil, seal = nil, drag = false }

  local function toast(key, bad)
    st.toast = { text = T(key), bad = bad, t = now() }
    if bad then se("ui.deny") end
  end
  local function design(n) return Cp.design(session(), n or st.at) end
  local function wearer(n) return Cp.wearer(session(), n or st.at) end

  -- (what's written of each, made once and again only when it changed)
  local shown = {}
  local function facts(n)
    local d, mon = design(n), wearer(n)
    local count = d and #d or 0
    local f = shown[n]
    if not f then f = { title = T.f("caps.number", n) } shown[n] = f end
    if f.count ~= count or f.mon ~= mon or not f.seals then
      f.count, f.mon = count, mon
      f.seals = count > 0 and T.f("caps.seals", count, Cp.SLOTS) or T("caps.empty")
      local info = mon and env.bx and env.bx.info and env.bx.info(mon, T)
      f.worn = mon and T.f("caps.wears", info and info.name or "") or T("caps.nobody")
    end
    return f
  end
  local function can(btn)
    if btn == 1 then return true end
    if btn == 3 then return true end
    return design() ~= nil
  end

  -- ------- the shelf's buttons
  local function edit()
    st.mode, st.side, st.on, st.hold = "edit", "case", 1, nil
    st.kinds = Cp.kinds(session())
    st.kind = max(1, min(#st.kinds, st.kind))
    st.changed = false
    se("ui.confirm")
  end
  local function try()
    local d = design()
    local mon = Cp.first(session(), st.at)
    local show = d and mon and Cp.show(d)
    if not show then return toast("caps.empty", true) end
    st.show = { show = show, mon = mon, t = now(), species = tonumber(mon.species) or 0, open = false }
    se("ui.click")
  end
  local function closeShow()
    st.show = nil
    se("ui.back")
  end
  local function choose(btn)
    if not can(btn) then return toast("caps.empty", true) end
    st.btn = btn
    if btn == 1 then edit()
    elseif btn == 2 then
      if wearer() then
        Cp.unwear(session(), st.at)
        se("ui.put")
      else
        st.mode, st.who = "wear", 1
        se("ui.click")
      end
    elseif btn == 3 then
      st.mode, st.other = "swap", st.at
      se("ui.pick")
    else try() end
  end
  local function swap()
    local to = st.at
    st.mode = "shelf"
    if Cp.swap(session(), st.other, to) then
      se("ui.swap")
      haptic("land")
    else se("ui.back") end
    st.other = nil
  end
  local function party() return session() and session().party or {} end
  local function put(i)
    local ok, why = Cp.wear(session(), st.at, i)
    if not ok then return toast(why == "egg" and "caps.egg" or why == "wears" and "caps.wearing" or "caps.empty", true) end
    st.mode = "pane"
    se("ui.success")
    haptic("land")
  end

  -- ------- decorating
  local function pages() return max(1, ceil(#st.kinds / st.per)) end
  local function turn(d)
    if pages() < 2 then return end
    st.page = (st.page + d) % pages()
    st.kind = min(#st.kinds, st.page * st.per + 1)
    se("ui.page")
  end
  local function take(id)
    if #(design() or {}) >= Cp.SLOTS then toast("caps.full", true) return false end
    if not Cp.take(session(), id) then toast("caps.none", true) return false end
    st.hold, st.changed = { id = id, dx = 0, dy = 0, new = true }, true
    se("ui.pick")
    haptic("select")
    return true
  end
  local function lift(i)
    local id, dx, dy = Cp.lift(session(), st.at, i)
    if not id then return false end
    st.hold, st.changed = { id = id, dx = dx, dy = dy }, true
    se("ui.pick")
    haptic("select")
    return true
  end
  local function drop()
    local h = st.hold
    st.hold = nil
    if not h then return end
    if Cp.put(session(), st.at, h.id, h.dx, h.dy) then
      mv.landAt, mv.landX, mv.landY = now(), h.dx, h.dy
      st.on = 1
      se("ui.put")
      haptic("land")
    else
      Cp.back(session(), h.id)
      se("ui.back")
    end
  end
  local function letGo()
    local h = st.hold
    st.hold = nil
    if h then Cp.back(session(), h.id) end
    st.on = max(1, min(st.on, #(design() or {})))
    if not design() then st.side = "case" end
    se("ui.back")
  end
  -- (a tap in the case: onto the capsule by itself, round its middle)
  local function throw(id)
    if not take(id) then return end
    local n = #(design() or {})
    local a = n * 2.4 - 1.57
    local r = n == 0 and 0 or 34
    st.hold.dx, st.hold.dy = cos(a) * r, sin(a) * r
    drop()
  end
  local function done()
    if st.hold then letGo() end
    Cp.tidy(session())
    if st.changed then Cp.decorated(session()) end
    st.changed, st.mode = false, "pane"
    st.kinds = Cp.kinds(session())
    se("ui.confirm")
  end
  -- (the next Seal on the capsule in a direction ; nil: none that way)
  local function beside(way)
    local d = design()
    local from = d and d[st.on]
    if not from then return nil end
    local v = DIRS[way]
    local best, near
    for i = 1, #d do
      if i ~= st.on then
        local dx, dy = d[i].x - from.x, d[i].y - from.y
        local ahead, side = dx * v[1] + dy * v[2], abs(dx * v[2] + dy * v[1])
        if ahead > 1 and (not near or ahead + side * 2 < near) then best, near = i, ahead + side * 2 end
      end
    end
    return best
  end

  local cur
  local function pressed(k) return cur:wasPressed(k) end
  local function editInput(input, nav)
    local h = st.hold
    if h then
      if press.drag then return end
      if pressed("a") then return drop() end
      if pressed("b") then return letGo() end
      -- (a pixel at a time, then faster while it's held)
      local dt = max(0, min(0.1, now() - (st.heldT or now())))
      st.heldT = now()
      local moving = false
      for _, way in ipairs(WAYS) do
        if input:isDown(way) then
          local v = DIRS[way]
          st.speed = min(70, (st.speed or 8) + dt * 90)
          h.dx, h.dy = h.dx + v[1] * st.speed * dt, h.dy + v[2] * st.speed * dt
          moving = true
        end
      end
      if not moving then st.speed = 12 end
      -- (never off the capsule by the D-pad: B is what takes it off)
      local far = sqrt(h.dx * h.dx + h.dy * h.dy)
      if far > Cp.R - 1 then h.dx, h.dy = h.dx * (Cp.R - 1) / far, h.dy * (Cp.R - 1) / far end
      return
    end
    if pressed("b") then return done() end
    if pressed("start") then return try() end
    if pressed("l") then return turn(-1) elseif pressed("r") then return turn(1) end
    if pressed("a") then
      st.heldT, st.speed = now(), 12
      if st.side == "case" then
        if st.kinds[st.kind] then take(st.kinds[st.kind]) end
      else lift(st.on) end
      return
    end
    local over = st.wide and "left" or "up"
    local out = st.wide and "right" or "down"
    if st.side == "ball" then
      for _, way in ipairs(WAYS) do
        if nav[way] then
          local to = beside(way)
          if to then
            st.on = to
            se("ui.move")
          elseif way == out then
            st.side = "case"
            se("ui.move")
          end
          return
        end
      end
      return
    end
    local cols, k = st.ccols, st.kind - st.page * st.per - 1
    local col, row = k % cols, floor(k / cols)
    if nav[over] and (st.wide and col == 0 or not st.wide and row == 0) then
      if design() then
        st.side, st.on = "ball", max(1, min(st.on, #design()))
        se("ui.move")
      end
      return
    end
    local d = nav.left and -1 or nav.right and 1 or nav.up and -cols or nav.down and cols or 0
    if d == 0 then return end
    local to = k + d
    if nav.left and col == 0 or nav.right and col == cols - 1 or to < 0 or to >= st.per then
      -- (past the page's side: the next one)
      if nav.right and pages() > 1 then turn(1) elseif nav.left and pages() > 1 then turn(-1) end
      return
    end
    to = st.page * st.per + to + 1
    if st.kinds[to] then
      st.kind = to
      se("ui.move")
    end
  end

  function W.input(input, nav)
    cur = input
    if st.show then
      if pressed("a") or pressed("b") or pressed("start") then closeShow() end
      return true
    end
    if st.mode == "edit" then
      editInput(input, nav)
      return true
    end
    if st.mode == "wear" then
      local n = #party()
      if pressed("b") then
        st.mode = "pane"
        se("ui.back")
      elseif pressed("a") then put(st.who)
      else
        local d = (nav.left and -1 or nav.right and 1 or nav.up and -2 or nav.down and 2) or 0
        local to = st.who + d
        if d ~= 0 and to >= 1 and to <= n then
          st.who = to
          se("ui.move")
        end
      end
      return true
    end
    if st.mode == "pane" then
      if pressed("b") then
        st.mode = "shelf"
        se("ui.back")
      elseif pressed("a") then choose(st.btn)
      else
        local d = (nav.left and -1 or nav.right and 1 or nav.up and -2 or nav.down and 2) or 0
        local to = st.btn + d
        if d ~= 0 and to >= 1 and to <= #BUTTONS then
          st.btn = to
          se("ui.move")
        end
      end
      return true
    end
    if pressed("b") then
      if st.mode == "swap" then
        st.at, st.other, st.mode = st.other, nil, "shelf"
        se("ui.back")
        return true
      end
      return false
    end
    if pressed("a") then
      if st.mode == "swap" then swap()
      else
        st.mode, st.btn = "pane", 1
        se("ui.click")
      end
    elseif pressed("start") and st.mode == "shelf" then
      if design() then try() else toast("caps.empty", true) end
    else
      local d = nav.left and -1 or nav.right and 1 or nav.up and -st.cols or nav.down and st.cols or 0
      local to = st.at + d
      if d ~= 0 and to >= 1 and to <= Cp.COUNT then
        st.at = to
        se("ui.move")
      end
    end
    return true
  end

  -- ------- touch and the mouse
  local function sealAt(x, y)
    local d = design()
    if not d then return nil end
    local u = geo.r / Cp.R
    local reach = max(13 * u, K.tall() and 5 or 3)
    for i = 1, #d do
      local dx, dy = Cp.at(d[i])
      if abs(geo.bx + dx * u - x) <= reach and abs(geo.by + dy * u - y) <= reach then return i end
    end
    return nil
  end
  local function kindAt(x, y)
    if not geo.cw then return nil end
    local c, r = floor((x - geo.cx) / geo.cw), floor((y - geo.cy) / geo.ch)
    if c < 0 or r < 0 or c >= st.ccols or r * st.ccols + c >= st.per then return nil end
    return st.kinds[st.page * st.per + r * st.ccols + c + 1], st.page * st.per + r * st.ccols + c + 1
  end
  local function follow(x, y)
    local u = geo.r / Cp.R
    st.hold.dx, st.hold.dy = (x - geo.bx) / u, (y - geo.by) / u
  end
  function W.pointer(phase, x, y)
    if st.mode ~= "edit" or st.show then
      press.down = false
      return false
    end
    if phase == "pressed" then
      press.down, press.x, press.y, press.drag = true, x, y, false
      press.seal = not st.hold and sealAt(x, y) or nil
      press.id, press.kind = nil, nil
      if not press.seal and not st.hold then press.id, press.kind = kindAt(x, y) end
    elseif phase == "moved" and press.down then
      if not press.drag and (abs(x - press.x) > 3 or abs(y - press.y) > 3) and (press.seal or press.id) then
        if press.seal then press.drag = lift(press.seal)
        else
          st.kind = press.kind
          press.drag = take(press.id)
        end
        press.seal, press.id = nil, nil
      end
      if press.drag and st.hold then follow(x, y) end
    elseif phase == "released" then
      local dragged = press.drag
      press.down, press.drag = false, false
      if dragged and st.hold then
        follow(x, y)
        drop()
        return true
      end
      return dragged
    elseif phase == "cancelled" then
      if press.drag and st.hold then letGo() end
      press.down, press.drag = false, false
    end
    return false
  end
  function W.scroll() end
  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if st.show then return closeShow() end
    if arg == A.STOP then return end
    if st.mode == "edit" then
      if arg == A.BACK then return done() end
      if arg == A.TRY then return try() end
      if arg == A.PREV then return turn(-1) end
      if arg == A.NEXT then return turn(1) end
      if arg == A.OFF then
        if lift(st.on) then letGo() end
        return
      end
      if arg >= A.KIND and arg < A.SEAL then
        local id = st.kinds[arg - A.KIND]
        st.side = "case"
        if id then
          st.kind = arg - A.KIND
          throw(id)
        end
      elseif arg >= A.SEAL and arg < A.PREV then
        st.side, st.on = "ball", arg - A.SEAL
        se("ui.move")
      end
      return
    end
    if st.mode == "wear" then
      if arg > A.WHO and arg <= A.WHO + 6 then
        st.who = arg - A.WHO
        return put(st.who)
      end
      st.mode = "pane"
      return se("ui.back")
    end
    if arg > A.CAP and arg <= A.CAP + Cp.COUNT then
      local was = st.at
      st.at = arg - A.CAP
      if st.mode == "swap" then return swap() end
      st.mode = "shelf"
      -- (the chosen one again: straight to decorating it)
      if was == st.at then return edit() end
      return se("ui.move")
    end
    if arg > A.BTN and arg <= A.BTN + #BUTTONS then return choose(arg - A.BTN) end
  end
  function W.hints()
    if st.show then return T.list(HINTS.show) end
    if st.mode == "edit" then return T.list(st.hold and HINTS.hold or HINTS[st.side]) end
    return T.list(HINTS[st.mode])
  end

  -- ------- drawing
  local G
  -- each Seal's picture once on a sheet of ours: small ones smoothed, big ones in their own pixels
  local CELL, SCOLS = 40, 9
  local sheet = { n = 0, quads = {}, dead = false }
  W.sheet = sheet
  local function bake(id)
    local draw = Cp.seal(id)
    if not draw or sheet.dead or not (G.newCanvas and G.setCanvas and G.newQuad) then return end
    if not sheet.canvas then
      local ok, c = pcall(G.newCanvas, CELL * SCOLS, CELL * SCOLS, { dpiscale = 1 })
      if not ok then sheet.dead = true return end
      sheet.canvas = c
    end
    local n = sheet.n
    if n >= SCOLS * SCOLS then return end
    sheet.n = n + 1
    G.push("all")
    G.origin()
    G.setCanvas(sheet.canvas)
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    G.setColor(1, 1, 1, 1)
    pcall(draw, n % SCOLS * CELL + CELL / 2, floor(n / SCOLS) * CELL + CELL / 2)
    G.pop()
    K.rescissor()
    sheet.quads[id] = G.newQuad(n % SCOLS * CELL, floor(n / SCOLS) * CELL, CELL, CELL, CELL * SCOLS, CELL * SCOLS)
  end
  local smooth = nil
  -- (round x, y, `u` units a pixel)
  local function seal(id, x, y, u, a)
    if not sheet.quads[id] then bake(id) end
    local q = sheet.quads[id]
    if not q then return end
    local k = u * K.sc
    local s = k < 1.4
    if s ~= smooth and sheet.canvas.setFilter then
      smooth = s
      sheet.canvas:setFilter(s and "linear" or "nearest", s and "linear" or "nearest")
    end
    K.col(K.WHITE, a)
    G.setBlendMode("alpha", "premultiplied")
    local f = (a or 1) * K.getFade()
    G.setColor(f, f, f, f)
    G.draw(sheet.canvas, q, K.X(x), K.Y(y), 0, k, k, CELL / 2, CELL / 2)
    G.setBlendMode("alpha")
  end

  -- a capsule of glass, r units round cx, cy: the Seals of n on it
  local function capsule(cx, cy, r, n, a, clock, big)
    local X, Y, R = K.X(cx), K.Y(cy), r * K.sc
    K.themeHold(true)
    K.col(C.black, 0.2 * a)
    G.ellipse("fill", X, Y + R * 1.02, R * 0.72, R * 0.14)
    for i = 0, 5 do
      local e = i / 5
      K.col(K.mix(C.rim, C.mid, e), a * (i == 0 and 0.94 or 0.42))
      G.circle("fill", X - R * 0.1 * e, Y - R * 0.12 * e, R * (1 - 0.62 * e))
    end
    -- (its two halves' seam)
    K.col(C.shine, 0.16 * a)
    G.setLineWidth(max(1, R * 0.03))
    G.line(X - R * 0.98, Y, X + R * 0.98, Y)
    local d = design(n)
    if d then
      local u = r / Cp.R
      for i = #d, 1, -1 do
        local dx, dy = Cp.at(d[i])
        local z = 1
        if big and i == 1 and clock - mv.landAt < 0.3 then z = 1 + 0.3 * (1 - K.outCubic((clock - mv.landAt) / 0.3)) end
        seal(d[i].id, cx + dx * u, cy + dy * u, u * z, a)
      end
    end
    -- (the light on the glass, over the Seals)
    K.col(C.shine, 0.2 * a)
    G.ellipse("fill", X - R * 0.28, Y - R * 0.62, R * 0.42, R * 0.17)
    K.col(C.shine, 0.75 * a)
    G.setLineWidth(max(1, R * 0.045))
    G.circle("line", X, Y, R)
    G.setLineWidth(1)
    K.themeHold(false)
  end

  local function icon(mon, x, y, s, frame) if env.monIconOf and mon then pcall(env.monIconOf, mon, x, y, s, frame or 0) K.rescissor() end end

  local function shelf(x, y, w, h, clock)
    local cols = 4
    local rows = ceil(Cp.COUNT / cols)
    local cw, ch = (w - GAP * (cols - 1)) / cols, (h - GAP * (rows - 1)) / rows
    st.cols = cols
    local since = clock - mv.openAt
    for n = 1, Cp.COUNT do
      local cx, cy = x + (n - 1) % cols * (cw + GAP), y + floor((n - 1) / cols) * (ch + GAP)
      local e = K.stagger(since, n, 0.03, 0.32)
      K.rise(e, 5)
      local b = K.R(cx, cy, cw, ch)
      local on = st.at == n
      if not K.cell(b, 3.5, on) then
        K.glass(b, 3.5, on and 0.85 or 0.42)
      end
      local r = min(cw, ch) / 2 - 2.4
      capsule(cx + cw / 2, cy + ch / 2, r, n, st.other == n and 0.55 or 1, clock)
      local f = facts(n)
      if f.mon then
        local s = min(cw, ch) * 0.52
        icon(f.mon, cx + cw - s * 0.92, cy + ch - s * 0.98, s, on and floor(clock * 4) % 2 or 0)
      end
      if on then K.ring(b, 3.5, C.accent, (st.mode == "pane" and 0.4 or 0.75) + 0.25 * sin(clock * 5), 1) end
      K.settle(e)
      if st.mode ~= "wear" then K.addHit(b, "win", A.CAP + n) end
    end
  end

  local function buttons(x, y, w, bh)
    for i = 1, #BUTTONS do
      local b = K.R(x + (i - 1) % 2 * (w + 2) / 2, y + floor((i - 1) / 2) * (bh + 2), (w - 2) / 2, bh)
      local ok = can(i)
      local key = i == 2 and (wearer() and "caps.off" or "caps.put") or "caps." .. BUTTONS[i]
      local f = K.getFade()
      if not ok then K.setFade(f * 0.45) end
      K.button(b, T(key), i == 1 and "accent" or "gray", st.mode == "pane" and st.btn == i)
      K.setFade(f)
      K.addHit(b, "win", A.BTN + i)
    end
  end

  -- who's to wear it: the party on the pane
  local function whoList(x, y, w, h, clock)
    K.bold(T("caps.who"), x, y, K.fit(T("caps.who"), 5, w), C.ink)
    local top = 8 * K.textScale()
    local list = party()
    local ch = min(20, (h - top - 4) / 3)
    for i = 1, #list do
      local b = K.R(x + (i - 1) % 2 * (w + 2) / 2, y + top + floor((i - 1) / 2) * (ch + 2), (w - 2) / 2, ch)
      local on = st.who == i
      if not K.cell(b, 3, on) then K.glass(b, 3, on and 0.85 or 0.45) end
      local mon = list[i]
      local ok = not mon.capsule and not mon.egg
      local f = K.getFade()
      if not ok then K.setFade(f * 0.4) end
      local info = env.bx and env.bx.info and env.bx.info(mon, T)
      local s = min(ch * 1.05, b[3] * 0.4)
      icon(mon, b[1] + 0.5, b[2] + (ch - s) / 2 - 0.5, s, on and floor(clock * 4) % 2 or 0)
      local name = info and info.name or ""
      local ns = K.fit(name, 4.2, b[3] - s - 2.5)
      K.bold(name, b[1] + s + 1, b[2] + (ch - ns * 1.2) / 2, ns, C.ink)
      K.setFade(f)
      if on then K.ring(b, 3, C.accent, 0.75 + 0.25 * sin(clock * 5), 1) end
      K.addHit(b, "win", A.WHO + i)
    end
  end

  local function pane(x, y, w, h, clock, tall)
    if st.mode == "wear" then return whoList(x, y, w, h, clock) end
    local f = facts(st.at)
    local bh = K.tap(9)
    local foot = bh * 2 + 2
    if st.mode == "swap" then
      K.bold(T("caps.swapWith"), x, y + h - foot, K.fit(T("caps.swapWith"), 4.6, w), C.ink, "center", w)
    else buttons(x, y + h - foot, w, bh) end
    local room = h - foot - 3
    local g = K.textScale() - 1
    local words = 18 + g * 14
    if tall then
      -- (its words beside it)
      local r = min(room / 2 - 1, w * 0.2)
      capsule(x + r + 1, y + room / 2, r, st.at, 1, clock, true)
      local tx, tw = x + r * 2 + 6, w - r * 2 - 6
      local ty = y + max(0, (room - words) / 2)
      K.bold(f.title, tx, ty, K.fit(f.title, 6, tw), C.ink)
      K.text(f.seals, tx, ty + 7.6 * (1 + g), K.fit(f.seals, 4.2, tw), C.ink, nil, nil, 0.75)
      K.text(f.worn, tx, ty + 13 * (1 + g), K.fit(f.worn, 4.2, tw), C.ink)
      return
    end
    local r = max(6, min((room - words) / 2, w * 0.3))
    capsule(x + w / 2, y + r + 0.5, r, st.at, 1, clock, true)
    local ty = y + r * 2 + 2.5
    K.bold(f.title, x, ty, K.fit(f.title, 5, w), C.ink, "center", w)
    K.text(f.seals, x, ty + 6.4 * (1 + g), K.fit(f.seals, 3.8, w), C.ink, "center", w, 0.75)
    K.text(f.worn, x, ty + 11.2 * (1 + g), K.fit(f.worn, 3.8, w), C.ink, "center", w)
  end

  local num = K.textCache(function(n) return "×" .. n end)
  local pageText = K.textCache(function(k) return tostring(floor(k / 100)) .. " / " .. tostring(k % 100) end)
  local function case(x, y, w, h, clock, top)
    -- (the case's own head: its pages)
    local n = pages()
    local ah = top
    if n > 1 then
      K.arrowPill("left", x, y, ah, "win", A.PREV)
      K.arrowPill("right", x + w - ah, y, ah, "win", A.NEXT)
    end
    local id = st.hold and st.hold.id or st.side == "case" and st.kinds[st.kind]
      or st.side == "ball" and design() and design()[st.on] and design()[st.on].id or nil
    local name = id and Cp.name(id) or ""
    local side = n > 1 and ah + 2 or 0
    local fs = K.fit(name, 4.6, w - side * 2)
    K.bold(name, x + side, y + (ah - fs * 1.2) / 2, fs, C.ink, "center", w - side * 2)
    local gy, gh = y + ah + 2, h - ah - 2
    if n > 1 then
      gh = gh - 5
      K.text(pageText((st.page + 1) * 100 + n), x, y + h - 4.6, 3.4, C.ink, "center", w, 0.75)
    end
    local cols = max(2, floor(w / (K.tall() and 30 or 26)))
    local rows = max(1, min(4, floor(gh / (K.tall() and 17 or 14))))
    if st.ccols ~= cols or st.per ~= cols * rows then
      st.ccols, st.per = cols, cols * rows
      st.page = floor((max(1, st.kind) - 1) / st.per)
    end
    local cw, ch = w / cols, min(gh / rows, 24)
    geo.cx, geo.cy, geo.cw, geo.ch = x, gy, cw, ch
    for i = 1, st.per do
      local at = st.page * st.per + i
      local kind = st.kinds[at]
      if not kind then break end
      local b = K.R(x + (i - 1) % cols * cw + 0.6, gy + floor((i - 1) / cols) * ch + 0.6, cw - 1.2, ch - 1.2)
      local on = st.side == "case" and st.kind == at and not st.hold
      if not K.cell(b, 2.6, on) then K.glass(b, 2.6, on and 0.85 or 0.42) end
      local left = Cp.owned(session(), kind)
      local s = min(b[4] - 1, b[3] * 0.55)
      K.themeHold(true)
      K.col(C.rim, 0.5)
      G.circle("fill", K.X(b[1] + 1 + s / 2), K.Y(b[2] + b[4] / 2), s / 2 * 0.94 * K.sc)
      K.themeHold(false)
      seal(kind, b[1] + 1 + s / 2, b[2] + b[4] / 2, s / 34, left > 0 and 1 or 0.3)
      K.bold(num(left), b[1] + s + 1.4, b[2] + (b[4] - 4.6) / 2, K.fit(num(left), 3.8, b[3] - s - 2), left > 0 and C.ink or C.soft)
      if on then K.ring(b, 2.6, C.accent, 0.75 + 0.25 * sin(clock * 5), 1) end
      K.addHit(b, "win", A.KIND + at)
    end
  end

  local function editor(x, y, w, h, clock, e)
    local top = K.navH(8)
    -- (its head: done, which one, how many are on it, try it)
    local f = facts(st.at)
    local pw = K.pill(T("caps.done"), x, y, top, "win", A.BACK, true)
    local tw = K.pillW(T("caps.try"), top)
    K.pill(T("caps.try"), x + w - tw, y, top, "win", A.TRY)
    local room = w - pw - tw - 8
    local ts = K.fit(f.seals, 4.4, room)
    K.bold(f.seals, x + pw + 4, y + (top - ts * 1.2) / 2, ts, C.ink, "center", room)
    local by, bh = y + top + 2.5, h - top - 2.5
    local wide = w > h * 1.15
    st.wide = wide
    local r
    if wide then
      r = min(bh / 2 - 1, w * 0.26)
      geo.bx, geo.by, geo.r = x + r + 4, by + bh / 2, r
      case(x + r * 2 + 12, by, w - r * 2 - 12, bh, clock, K.navH(8))
    else
      r = min(w * 0.36, bh * 0.3)
      geo.bx, geo.by, geo.r = x + w / 2, by + r + 1, r
      case(x, by + r * 2 + 6, w, bh - r * 2 - 6, clock, K.navH(8))
    end
    local u = r / Cp.R
    K.glow(geo.bx, geo.by, r * 1.5, r * 1.5, C.white, 0.3)
    capsule(geo.bx, geo.by, r * (0.9 + 0.1 * e), st.at, 1, clock, true)
    local d = design()
    if d and not st.hold then
      for i = #d, 1, -1 do
        local dx, dy = Cp.at(d[i])
        local s = max(13 * u, K.tall() and 5 or 3)
        local b = K.R(geo.bx + dx * u - s, geo.by + dy * u - s, s * 2, s * 2)
        if st.side == "ball" and st.on == i then K.ring(b, 2.5, C.gold, 0.7 + 0.3 * sin(clock * 6), 1) end
        K.addHit(b, "win", A.SEAL + i)
      end
      -- (a finger's way to take the chosen one off; a drag off the capsule does too)
      if st.side == "ball" and d[st.on] and not K.hintsShown() then
        local ow = K.pillW(T("caps.off"), top)
        K.pill(T("caps.off"), geo.bx - ow / 2, geo.by + r - top * 0.4, top, "win", A.OFF)
      end
    elseif not d and not st.hold then
      local t = T("caps.drag")
      K.themeHold(true)
      K.text(t, geo.bx - r * 0.7, geo.by + 3, K.fit(t, 3.8, r * 2.4), C.shine, "center", r * 1.4, 0.8)
      K.themeHold(false)
    end
    -- the one in the hand
    local hold = st.hold
    if hold then
      local far = sqrt(hold.dx * hold.dx + hold.dy * hold.dy) > Cp.R
      local hx, hy = geo.bx + hold.dx * u, geo.by + hold.dy * u
      K.ring(K.R(geo.bx - r, geo.by - r, r * 2, r * 2), r, far and C.soft or C.gold, 0.55 + 0.3 * sin(clock * 6), 1.1)
      seal(hold.id, hx, hy - 0.8, u * 1.18, far and 0.55 or 1)
    end
  end

  -- Try It: a dark stage, the Ball down and open, the Seals and whoever wears it
  local function stage(body, clock)
    local s = st.show
    local f = floor((clock - s.t) * TICKS)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local e = min(1, (clock - s.t) / 0.15)
    K.themeHold(true)
    K.col(C.night, 0.94 * e)
    G.rectangle("fill", K.X(x), K.Y(y), w * K.sc, h * K.sc)
    local cx, cy = x + w / 2, y + h / 2
    local size = min(h * 0.62, w * 0.5)
    -- (the game's 192 lines over the window's height, or its width upright)
    local u = max(h / 192, min(w / 200, h / 120))
    K.glow(cx, cy + size * 0.3, size, size * 0.5, C.mid, 0.4 * e)
    K.col(C.black, 0.4 * e)
    G.ellipse("fill", K.X(cx), K.Y(cy + size * 0.46), size * 0.34 * K.sc, size * 0.07 * K.sc)
    if f < OPEN then
      local t = f / OPEN
      local fall = (1 - t * t) * -h * 0.55
      local r = 7 + 2 * t
      -- (a Ball in its capsule: red over white, turning as it falls)
      G.push()
      G.translate(K.X(cx), K.Y(cy + fall))
      G.rotate(clock * 7)
      K.col(C.ball, 1)
      G.arc("fill", 0, 0, r * K.sc, -math.pi, 0)
      K.col(K.WHITE, 1)
      G.arc("fill", 0, 0, r * K.sc, 0, math.pi)
      K.col(C.rim, 1)
      G.setLineWidth(max(1, r * 0.16 * K.sc))
      G.line(-r * K.sc, 0, r * K.sc, 0)
      G.circle("line", 0, 0, r * K.sc)
      G.circle("fill", 0, 0, r * 0.3 * K.sc)
      K.col(K.WHITE, 1)
      G.circle("fill", 0, 0, r * 0.17 * K.sc)
      G.pop()
      G.setLineWidth(1)
      K.col(C.shine, 0.5)
      G.circle("line", K.X(cx), K.Y(cy + fall), r * 1.25 * K.sc)
    else
      if not s.open then
        s.open = true
        Cp.sound(1733)
        if env.cry then pcall(env.cry, s.species, s.mon) end
        haptic("land")
      end
      local at = f - OPEN
      local pop = min(1, at / 8)
      pcall(env.monPic, s.species, cx - size / 2 * pop, cy + size * 0.46 - size * pop, size * pop, 1, s.mon)
      K.rescissor()
      G.push()
      G.translate(K.X(cx) - 128 * u * K.sc, K.Y(cy) - 96 * u * K.sc)
      G.scale(u * K.sc, u * K.sc)
      Cp.paint(s.show, at, K.rescissor)
      G.pop()
      K.rescissor()
      if at > (s.show.length or 0) + 45 then st.show = nil end
    end
    K.themeHold(false)
    K.addHit(K.R(x, y, w, h), "win", A.STOP)
  end

  function W.close()
    if st.hold then
      Cp.back(session(), st.hold.id)
      st.hold = nil
    end
    Cp.tidy(session())
    if st.changed then Cp.decorated(session()) end
    st.changed, st.show = false, nil
    if sheet.canvas and sheet.canvas.release then pcall(sheet.canvas.release, sheet.canvas) end
    sheet.canvas, sheet.n = nil, 0
    for id in pairs(sheet.quads) do sheet.quads[id] = nil end
  end

  function W.draw(body, clock)
    G = K.graphics()
    local dt = mv.lastT and max(0, min(0.1, clock - mv.lastT)) or 0
    mv.lastT = clock
    if not mv.openAt then mv.openAt = clock end
    if K.accentTo then K.accentTo(C.wall) end
    K.backdrop(body, clock, C.wall[1] / 255, C.wall[2] / 255, C.wall[3] / 255, C.wall2[1] / 255, C.wall2[2] / 255, C.wall2[3] / 255)
    local x, y, w, h = body[1] + M, body[2] + M, body[3] - M * 2, body[4] - M * 2
    mv.edit = K.approach(mv.edit, st.mode == "edit" and 1 or 0, dt, 12)
    if st.mode == "edit" then
      K.setFade(K.getFade() * min(1, mv.edit * 1.6))
      editor(x, y, w, h, clock, mv.edit)
      K.setFade(1)
    elseif w > h * 1.15 then
      local pw = max(70, w * 0.36)
      shelf(x, y, w - pw - 5, h, clock)
      pane(x + w - pw, y, pw, h, clock, false)
    else
      local sh = min(h * 0.52, w * 0.78)
      shelf(x, y, w, sh, clock)
      pane(x, y + sh + 4, w, h - sh - 4, clock, true)
    end
    if st.show then stage(body, clock) end
    if st.toast and not K.toast(st.toast, clock, body, K.UI.red, K.UI.green, K.UI.hud) then st.toast = nil end
  end

  W.A = A
  return W
end
