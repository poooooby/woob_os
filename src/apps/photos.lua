-- The Photo Album app (HeartGold / SoulSilver): the photos taken with Cameron, as prints on a board. Each is the
-- game's own scene of that place, painted once as it comes into view -- the print develops, one after another --
-- and live when it's looked at: the water moves, the place's tune plays.
--   buttons  the D-pad the print, A looks at it, SELECT picks it up to trade places with another, B closes.
--            Looking: Left / Right (or L / R) the next, SELECT Move, START Delete (asked first), B back
--   touch    a print; looking: the arrows or a swipe, Move, Delete, the picture (back to the board); drag scrolls
-- Its motion (numbers in `mv`): the prints dropping onto the board one after another, each at its own slight angle,
-- the chosen one straightening up; a print growing into the big one and back into its place.
--
--   window(ctx, env) -> win (src/apps.lua)   env.photos (src/gen4/photos.lua), env.monIcon

local floor, ceil, max, min, sin, abs = math.floor, math.ceil, math.max, math.min, math.sin, math.abs

local M, GAP, TOP_H = 3, 3, 8
local A = { PHOTO = 100, PREV = 201, NEXT = 202, PIC = 203, MOVE = 204, DEL = 205, YES = 206, NO = 207, BACK = 208, STOP = 209 }
local PW, PH = 512, 384            -- a scene's own units
local TW, TH, COLS = 256, 192, 6   -- a small print on the sheet
local C = {
  ink = { 28, 28, 30 }, soft = { 112, 112, 120 }, white = { 255, 255, 255 }, black = { 0, 0, 0 },
  accent = { 10, 132, 255 }, paper = { 250, 248, 242 }, dark = { 38, 40, 48 }, pen = { 52, 54, 70 },
  wall = { 88, 140, 236 }, wall2 = { 120, 196, 214 },
}
local HINTS = {
  board = { { "+", "photos.hint.photo" }, { "A", "photos.hint.look" }, { "SELECT", "hint.move" }, { "B", "hint.close" } },
  move = { { "+", "photos.hint.photo" }, { "A", "photos.hint.swap" }, { "B", "hint.cancel" } },
  look = { { "< >", "photos.hint.photo" }, { "SELECT", "hint.move" }, { "START", "photos.delete" }, { "B", "hint.back" } },
  sure = { { "A", "photos.delete" }, { "B", "photos.keep" } },
  none = { { "B", "hint.close" } },
}
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Ph, T = env.K, env.photos, env.T or NO_T
  local W = { title = T("app.photos") }
  local function session() return ctx.session or (env.session and env.session()) end
  local function se(name) if env.se then pcall(env.se, name) end end
  local function haptic(kind) if env.haptic then env.haptic(kind) end end
  local function now() return env.now and env.now() or 0 end

  -- pick: the chosen print ; look: it's looked at ; move: the one picked up ; sure: asked whether to delete it
  local st = { list = Ph.list(session()), pick = 1, look = false, move = nil, sure = false, top = 0, follow = true, cols = 4,
               rowH = 50, vis = 100 }
  W.state = st
  local mv = { openAt = nil, lastT = nil, big = 0, lift = 0, dir = 0, turnAt = -10, dropAt = nil }

  -- (the words under each, made once)
  local words = setmetatable({}, { __mode = "k" })
  local months
  local function about(photo)
    local w = words[photo]
    if w then return w end
    w = Ph.about(photo)
    if not months then
      months = {}
      for m in T("photos.months"):gmatch("[^,]+") do months[#months + 1] = m end
    end
    local parts = { d = tostring(w.day), m = months[w.month] or tostring(w.month), y = tostring(w.year) }
    w.date = T("photos.date"):gsub("{(%a)}", parts)
    words[photo] = w
    return w
  end
  local function chosen() return st.list[st.pick] end
  local function pick(i)
    if i == st.pick or not st.list[i] then return false end
    st.pick, st.follow = i, true
    return true
  end

  -- ------- what's done with them
  local function look()
    if not chosen() then return end
    st.look, st.sure = true, false
    Ph.music(chosen())
    se("ui.confirm")
  end
  local function back()
    st.look, st.sure = false, false
    Ph.music(nil)
    se("ui.back")
  end
  local function turn(d)
    if not pick(st.pick + d) then return false end
    st.sure = false
    mv.dir, mv.turnAt = d, now()
    Ph.music(chosen())
    se("ui.page")
    return true
  end
  local function lift()
    if #st.list < 2 then return se("ui.deny") end
    if st.look then back() end
    st.move = st.pick
    se("ui.pick")
    haptic("select")
  end
  local function trade()
    local from = st.move
    st.move = nil
    if from == st.pick then return se("ui.put") end
    if not Ph.swap(session(), from, st.pick) then return se("ui.deny") end
    se("ui.swap")
    haptic("land")
  end
  local function letGo()
    st.pick, st.move, st.follow = st.move, nil, true
    se("ui.back")
  end
  local function remove()
    st.sure = false
    if not Ph.remove(session(), st.pick) then return se("ui.deny") end
    se("ui.put")
    haptic("land")
    if #st.list == 0 then
      st.look, st.pick = false, 1
      return Ph.music(nil)
    end
    st.pick = min(st.pick, #st.list)
    mv.dir, mv.turnAt = 1, now()
    Ph.music(chosen())
  end

  -- ------- buttons
  function W.input(input, nav)
    local function pressed(k) return input:wasPressed(k) end
    if #st.list == 0 then return not pressed("b") end
    if st.sure then
      if pressed("a") then remove()
      elseif pressed("b") then
        st.sure = false
        se("ui.back")
      end
      return true
    end
    if st.look then
      if pressed("b") or pressed("a") then back()
      elseif pressed("select") then lift()
      elseif pressed("start") then
        st.sure = true
        se("ui.click")
      elseif nav.left or pressed("l") then turn(-1)
      elseif nav.right or pressed("r") then turn(1)
      end
      return true
    end
    if pressed("b") then
      if not st.move then return false end
      letGo()
    elseif pressed("a") then
      if st.move then trade() else look() end
    elseif pressed("select") then
      if st.move then letGo() else lift() end
    else
      local d = nav.left and -1 or nav.right and 1 or nav.up and -st.cols or nav.down and st.cols or nil
      if d then
        local to = st.pick + d
        -- (down from the last full row: the last print, not nowhere)
        if d == st.cols and to > #st.list and ceil(st.pick / st.cols) < ceil(#st.list / st.cols) then to = #st.list end
        if pick(to) then se("ui.move") end
      end
    end
    return true
  end

  -- ------- touch and the mouse
  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if arg == A.STOP then return end
    if st.look then
      if arg == A.PREV then turn(-1)
      elseif arg == A.NEXT then turn(1)
      elseif arg == A.PIC or arg == A.BACK then
        if st.sure then st.sure = false se("ui.back") else back() end
      elseif arg == A.MOVE then lift()
      elseif arg == A.DEL then
        st.sure = true
        se("ui.click")
      elseif arg == A.YES and st.sure then remove()
      elseif arg == A.NO and st.sure then
        st.sure = false
        se("ui.back")
      end
      return
    end
    local i = arg - A.PHOTO
    if not st.list[i] then return end
    st.pick = i
    if st.move then trade() else look() end
  end
  function W.scroll(dy)
    if st.look then return end
    st.follow = false
    st.top = max(0, min(max(0, st.rowH * ceil(#st.list / st.cols) - st.vis), st.top - dy))
  end
  function W.swipe(phase, dx)
    if phase == "begin" then return st.look and not st.sure and #st.list > 1 and not st.dragX end
    K.swipeTo(st, phase, dx, now(), turn)
  end
  function W.hints()
    if #st.list == 0 then return T.list(HINTS.none) end
    return T.list(st.sure and HINTS.sure or st.look and HINTS.look or st.move and HINTS.move or HINTS.board)
  end

  -- ------- the prints: a big canvas for the one looked at, a sheet of small ones
  local art = { pic = nil, sheet = nil, dpi = 0, cell = setmetatable({}, { __mode = "k" }), at = setmetatable({}, { __mode = "k" }),
                free = {}, n = 0, quads = {}, live = nil, liveTick = -1, dead = false }
  W.art = art
  local function release()
    for _, k in ipairs({ "pic", "sheet" }) do
      if art[k] and art[k].release then pcall(art[k].release, art[k]) end
      art[k] = nil
    end
    for p in pairs(art.cell) do art.cell[p], art.at[p] = nil, nil end
    art.n, art.live = 0, nil
  end
  function W.close()
    Ph.music(nil)
    release()
  end
  local function canvases(G, dpi)
    if art.pic and art.dpi == dpi then return true end
    if art.pic and art.pic.release then pcall(art.pic.release, art.pic) end
    art.live = nil
    local ok, pic = pcall(G.newCanvas, PW, PH, { dpiscale = dpi })
    if ok and not art.sheet then
      local okS, sheet = pcall(G.newCanvas, TW * COLS, TH * ceil(Ph.CAP / COLS), { dpiscale = 1 })
      art.sheet = okS and sheet or nil
      if art.sheet and art.sheet.setFilter then art.sheet:setFilter("linear", "linear") end
    end
    art.pic, art.dpi = ok and pic or nil, dpi
    if not (art.pic and art.sheet) then
      art.dead = true
      return false
    end
    if art.pic.setFilter then art.pic:setFilter("linear", "linear") end
    return true
  end
  -- the photo's scene into the big canvas
  local function paint(G, photo, tick, dpi)
    if art.dead or not (G.newCanvas and G.setCanvas and canvases(G, dpi)) then return false end
    G.push("all")
    G.origin()
    G.setCanvas(art.pic)
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    G.clear(0, 0, 0, 1)
    G.setColor(1, 1, 1, 1)
    local ok = Ph.paint(photo, tick)
    G.pop()
    K.rescissor()
    art.live = ok and photo or nil
    return ok
  end
  -- (a small one: the big canvas halved onto its place on the sheet)
  local function develop(G, photo, clock)
    art.at[photo] = clock
    if not paint(G, photo, 0, art.pic and art.dpi or 1) then return end
    local n = art.n
    if n >= Ph.CAP then return end
    art.n = n + 1
    art.quads[n] = art.quads[n] or G.newQuad(n % COLS * TW, floor(n / COLS) * TH, TW, TH, TW * COLS, TH * ceil(Ph.CAP / COLS))
    G.push("all")
    G.origin()
    G.setCanvas(art.sheet)
    G.setScissor(n % COLS * TW, floor(n / COLS) * TH, TW, TH)
    G.setShader()
    G.setBlendMode("replace", "premultiplied")
    G.setColor(1, 1, 1, 1)
    G.draw(art.pic, n % COLS * TW, floor(n / COLS) * TH, 0, TW / PW, TH / PH)
    G.pop()
    K.rescissor()
    art.cell[photo] = art.quads[n]
  end

  -- a print in x, y, w, h (its picture's place): the live one, else its small one, developing out of the dark
  local function picture(G, photo, x, y, w, h, clock, live)
    K.col(C.dark)
    G.rectangle("fill", K.X(x), K.Y(y), w * K.sc, h * K.sc)
    if live and art.live == photo then
      K.col(K.WHITE)
      G.draw(art.pic, K.X(x), K.Y(y), 0, w * K.sc / PW, h * K.sc / PH)
      return true
    end
    local quad = art.cell[photo]
    if quad then
      local e = K.outCubic((clock - art.at[photo]) / 0.7)
      K.col(K.WHITE, e)
      G.draw(art.sheet, quad, K.X(x), K.Y(y), 0, w * K.sc / TW, h * K.sc / TH)
      return true
    end
    -- (not drawn, or not yet: who's on it)
    if art.at[photo] and env.monIcon then
      local mons = Ph.about(photo).mons
      local s = min(h * 0.5, w / max(1, #mons))
      for i = 1, #mons do
        pcall(env.monIcon, mons[i].species, x + (w - s * #mons) / 2 + (i - 1) * s, y + (h - s) / 2, s, 0)
      end
      K.rescissor()
    end
    return false
  end
  -- the paper round it, `m` units, its foot `foot`
  local function paper(x, y, w, h, m, foot, lifted)
    K.shadow(K.R(x - m, y - m, w + m * 2, h + m + foot), 0.8, lifted and 3 or 1.2, lifted and 0.3 or 0.18)
    K.col(C.paper)
    K.box("fill", K.R(x - m, y - m, w + m * 2, h + m + foot), 0.8)
  end

  -- ------- the board
  local G
  local posText = K.textCache(function(k) return tostring(floor(k / 1000)) .. " / " .. tostring(k % 1000) end)
  local fromX, fromY, fromW, fromH = 0, 0, 1, 1
  local function board(body, clock, dt, a)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local tall = K.tall()
    local top = K.navH(TOP_H)
    local p = chosen()
    local rec = about(p)
    -- (which one it is, and what's asked while one's picked up)
    local right = K.width(posText(st.pick * 1000 + #st.list), 3.8)
    K.text(posText(st.pick * 1000 + #st.list), x + w - M - right, y + (top - 4.4) / 2 + 0.6, 3.8, C.soft)
    local said = st.move and T("photos.swapWith") or rec.place
    local room = w - M * 2 - right - 4
    local fs = K.fit(said, tall and 5 or 4.4, room * (st.move and 1 or 0.62))
    K.bold(said, x + M, y + (top - fs * 1.2) / 2 + 0.6, fs, C.ink)
    if not st.move then
      local at = K.width(said, fs) * 1.06 + 3
      if at + 14 < room then K.text(rec.date, x + M + at, y + (top - 4.4) / 2 + 0.6, K.fit(rec.date, 3.6, room - at), C.soft) end
    end

    local area = K.R(x, y + top, w, h - top)
    local cols = max(2, min(5, floor((w - M * 2 + GAP) / (tall and 56 or 50))))
    local cw = (w - M * 2 - GAP * (cols - 1)) / cols
    local pad = tall and 2 or 1.6
    local iw = cw - pad * 2
    local ih = iw * 3 / 4
    local foot = (tall and 7.4 or 6) + (K.textScale() - 1) * 4
    local rowH = ih + pad + foot + GAP
    st.cols, st.rowH, st.vis = cols, rowH, h - top - 4
    local rows = ceil(#st.list / cols)
    local most = max(0, rows * rowH - st.vis)
    if st.follow then
      local ry = floor((st.pick - 1) / cols) * rowH
      if ry < st.top then st.top = ry elseif ry + rowH > st.top + st.vis then st.top = ry + rowH - st.vis end
    end
    st.top = max(0, min(most, st.top))
    mv.top = mv.top and K.approach(mv.top, st.top, dt, 18) or st.top
    mv.lift = K.approach(mv.lift, st.move and 1 or 0, dt, 14)

    K.clip(area)
    local since = clock - mv.openAt
    local flat = K.retro()
    local todo
    for pass = 1, 2 do
      for i = 1, #st.list do
        local on = i == st.pick
        -- (the chosen one over the others)
        if on == (pass == 2) then
          local photo = st.list[i]
          local cx, cy = x + M + (i - 1) % cols * (cw + GAP), y + top + 2 + floor((i - 1) / cols) * rowH - mv.top
          if cy + rowH > y + top - 4 and cy < y + h + 4 then
            if not art.at[photo] and not todo then todo = photo end
            local e = K.outCubic((since - 0.1 - min(i, 12) * 0.035) / 0.36)
            if on then fromX, fromY, fromW, fromH = cx + pad, cy + pad, iw, ih end
            local held = st.move == i
            local f0 = K.getFade()
            K.rise(e, -7)
            K.setFade(K.getFade() * a)
            G.push()
            -- (each at its own slight angle, the chosen one straight)
            local mx, my = K.X(cx + cw / 2), K.Y(cy + rowH / 2)
            local z = on and 1.035 or 1
            G.translate(mx, my - (held and 2.5 * mv.lift * K.sc or 0))
            if not flat then
              G.rotate((held and sin(clock * 7) * 0.012 or on and 0 or (i * 37 % 11 - 5) * 0.0042) + (1 - e) * 0.08 * (i % 2 * 2 - 1))
              G.scale(z, z)
            end
            G.translate(-mx, -my)
            K.themeHold(true)
            paper(cx + pad, cy + pad, iw, ih, pad, foot, on)
            picture(G, photo, cx + pad, cy + pad, iw, ih, clock)
            local place = about(photo).place
            local ps = K.fit(place, tall and 4.4 or 3.6, iw - 1)
            K.bold(place, cx + pad, cy + pad + ih + (foot - ps * 1.2) / 2, ps, C.pen, "center", iw)
            K.themeHold(false)
            if on then K.ring(K.R(cx, cy, cw, rowH - GAP), 1.2, C.accent, 0.75 + 0.25 * sin(clock * 5), 1) end
            G.pop()
            K.settle(e)
            K.setFade(f0)
            if not st.look then K.addHit(K.R(cx, max(cy, y + top), cw, rowH - GAP), "win", A.PHOTO + i) end
          end
        end
      end
    end
    K.unclip()
    -- (one print a frame at most, the first once the window stands still)
    return since > 0.45 and todo or nil
  end

  -- ------- one looked at: `e` of the way out of its place on the board
  local function looked(body, clock, e)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local photo = chosen()
    local rec = about(photo)
    local tall = w < h * 1.25
    local m = 2.4
    local bh = K.tap(9)
    local pw, px, py, ix, iy, iw
    if tall then
      pw = min(w - M * 2 - m * 2, (h - 58 - bh) * 4 / 3)
      px, py = x + (w - pw) / 2, y + M + m + 1
      ix, iy, iw = x + M, py + pw * 3 / 4 + m + 5, w - M * 2
    else
      pw = min((h - M * 2 - m * 2 - 1) * 4 / 3, w * 0.66)
      px, py = x + M + m, y + (h - pw * 3 / 4) / 2
      ix = px + pw + m + 5
      iy, iw = py - m, x + w - M - ix
    end
    local ph = pw * 3 / 4
    local f = K.getFade()
    -- (the words, sliding in after it)
    local wt = K.outCubic((e - 0.45) / 0.55)
    if wt > 0 then
      K.setFade(f * wt)
      local oy = iy + (1 - wt) * 4
      local size = K.fit(rec.place, tall and 7 or 6, iw)
      K.bold(rec.place, ix, oy, size, C.ink, tall and "center" or nil, tall and iw or nil)
      oy = oy + size * 1.3 * K.textScale()
      K.text(rec.date, ix, oy, 4.2, C.soft, tall and "center" or nil, tall and iw or nil)
      oy = oy + 6.5 * K.textScale()
      if env.monIcon and #rec.mons > 0 then
        -- (who was there, on a pane)
        local per = tall and 6 or 3
        local n = #rec.mons
        local s = min(tall and 18 or 22, (iw - 4) / per)
        local rowsN = ceil(n / per)
        local pane = K.R(ix, oy, iw, rowsN * s + 3)
        if oy + rowsN * s + 3 < y + h - bh - 6 then
          if not K.cell(pane, 3.5, false) then K.glass(pane, 3.5) end
          for i = 1, n do
            local r, c = floor((i - 1) / per), (i - 1) % per
            local inRow = min(per, n - r * per)
            pcall(env.monIcon, rec.mons[i].species, ix + (iw - inRow * s) / 2 + c * s, oy + 1.5 + r * s, s, floor(clock * 4 + i) % 2)
          end
          K.rescissor()
        end
      end
      -- (its foot: Move and Delete, or the question)
      local by = y + h - M - bh
      if st.sure then
        local q = T("photos.sure")
        local qs = K.fit(q, 4.6, iw)
        K.bold(q, ix, by - qs * 1.2 - 2.5, qs, C.ink, "center", iw)
        K.button(K.R(ix, by, (iw - 3) / 2, bh), T("photos.keep"), "gray")
        K.addHit(K.R(ix, by, (iw - 3) / 2, bh), "win", A.NO)
        K.button(K.R(ix + (iw + 3) / 2, by, (iw - 3) / 2, bh), T("photos.delete"), "danger")
        K.addHit(K.R(ix + (iw + 3) / 2, by, (iw - 3) / 2, bh), "win", A.YES)
      else
        local ah = bh
        local mid = iw - ah * 2 - 4
        K.arrowPill("left", ix, by, ah, "win", A.PREV, st.pick <= 1)
        K.arrowPill("right", ix + iw - ah, by, ah, "win", A.NEXT, st.pick >= #st.list)
        local one = (mid - 2) / 2
        K.button(K.R(ix + ah + 2, by, one, bh), T("hint.move"), "tinted")
        K.addHit(K.R(ix + ah + 2, by, one, bh), "win", A.MOVE)
        K.button(K.R(ix + ah + 4 + one, by, one, bh), T("photos.delete"), "gray")
        K.addHit(K.R(ix + ah + 4 + one, by, one, bh), "win", A.DEL)
      end
      K.setFade(f)
    end
    -- (the print itself, growing out of its place; a turned one in from its side)
    local te = K.outCubic((clock - mv.turnAt) / 0.28)
    local off = (e >= 1 and (1 - te) * mv.dir * 14 or 0) + K.swipeX(st, clock) * 0.6
    local rx, ry = fromX + (px - fromX) * e + off, fromY + (py - fromY) * e
    local rw = fromW + (pw - fromW) * e
    K.themeHold(true)
    paper(rx, ry, rw, rw * 3 / 4, m, m, true)
    picture(G, photo, rx, ry, rw, rw * 3 / 4, clock, true)
    K.themeHold(false)
    if e >= 1 then K.addHit(K.R(px, py, pw, ph), "win", A.PIC) end
  end

  function W.draw(body, clock)
    G = K.graphics()
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local dt = mv.lastT and max(0, min(0.1, clock - mv.lastT)) or 0
    mv.lastT = clock
    if not mv.openAt then mv.openAt = clock end
    if K.accentTo then K.accentTo(C.wall) end
    K.backdrop(body, clock, C.wall[1] / 255, C.wall[2] / 255, C.wall[3] / 255, C.wall2[1] / 255, C.wall2[2] / 255, C.wall2[3] / 255)
    if #st.list == 0 then
      K.bold(T("photos.none"), x, y + h / 2 - 8, 5.6, C.ink, "center", w)
      K.text(T("photos.noneSub"), x + 8, y + h / 2 + 1, 4, C.soft, "center", w - 16)
      return
    end
    st.pick = max(1, min(#st.list, st.pick))
    mv.big = st.look and min(1, mv.big + dt / 0.3) or max(0, mv.big - dt / 0.22)
    local e = K.inOut and K.inOut(mv.big) or mv.big
    -- the one looked at, live: painted fifteen times a second (only textures move on it)
    local photo, todo = chosen(), nil
    if mv.big > 0 then
      local tick = floor(clock * 15)
      if (art.live ~= photo or art.liveTick ~= tick) and not (art.at[photo] and not art.cell[photo]) then
        art.liveTick = tick
        local k = max(1, min(3, ceil(min(w, h * 4 / 3) * 0.66 * K.sc / PW)))
        if not paint(G, photo, tick * 2, k) and not art.at[photo] then art.at[photo] = clock end
      end
    end
    K.scissor(body)
    if e < 1 then todo = board(body, clock, dt, 1 - e) end
    if mv.big > 0 then looked(body, clock, e) elseif todo then develop(G, todo, clock) end
    K.scissor(body)
  end

  W.A = A
  return W
end
