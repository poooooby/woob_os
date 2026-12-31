-- The Help app (Black / White): the PC's Help System as a help centre. The subjects down the left with what's still
-- unread in each, the chosen one's topics beside them; a topic opened is its picture and its words, page by page, and on
-- into the next topic. Upright: the subjects, then the topics, then the page, one at a time.
--   buttons  the lists: Up / Down, A or Right in, B or Left back ; reading: A or Right on, Left back a page, L / R the
--            topic before / after, B back to the list
--   touch    a row ; reading: the arrows, a swipe turns the page
--
--   window(ctx, env) -> win (src/apps.lua)   env.help (src/gen5/help.lua), env.icon (src/icons.lua's pictures)

local floor, max, min, sin = math.floor, math.max, math.min, math.sin

local M, GAP = 3, 3
local ROW, TOPIC_ROW = 11.5, 10.5
local A = { GROUP = 100, TOPIC = 200, BACK = 1, PREV = 2, NEXT = 3 }
local C = {
  ink = { 28, 28, 30 }, soft = { 112, 112, 120 }, white = { 255, 255, 255 }, black = { 0, 0, 0 }, accent = { 10, 132, 255 },
  fresh = { 255, 149, 0 }, second = { 120, 140, 220 },
}
-- the cart's seven subjects, by their place there: a picture and a colour each
local LOOK = {
  { "screen", { 76, 134, 230 } }, { "building", { 226, 74, 84 } }, { "network", { 40, 168, 160 } }, { "bag", { 234, 132, 40 } },
  { "glove", { 206, 70, 110 } }, { "pokeball", { 122, 96, 216 } }, { "letters", { 84, 160, 72 } },
}
local HINTS = {
  groups = { { "^ v", "help.hint.subject" }, { "A", "hint.choose" }, { "B", "hint.close" } },
  topics = { { "^ v", "help.hint.topic" }, { "A", "help.hint.read" }, { "B", "hint.back" } },
  read = { { "< >", "hint.page" }, { "L R", "help.hint.topic" }, { "B", "hint.back" } },
}
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Hp, T = env.K, env.help, env.T or NO_T
  local W = { title = T("app.help") }
  local function session() return ctx.session or (env.session and env.session()) end
  local function se(name) if env.se then pcall(env.se, name) end end
  local function now() return env.now and env.now() or 0 end
  local s = session()

  -- pane "groups" | "topics" | "read" ; group, topic, page: what's chosen ; each list's top row, free once dragged
  local st = { groups = Hp.groups(s), pane = "groups", group = 1, topic = 1, page = 1, top = 0, visible = 6, rowH = TOPIC_ROW,
               gtop = 0, gvisible = 7, growH = ROW, free = false, upright = false }
  W.state = st
  local unread = {}
  local function count()
    for i, g in ipairs(st.groups) do unread[i] = Hp.unread(s, g) end
  end
  count()
  local mv = { openAt = nil, lastT = nil, groupAt = 0, pageAt = 0, dir = 1, top = 0, gtop = 0, selY = nil, gselY = nil, pane = nil,
               paneAt = 0, r = nil, g = 0, b = 0 }
  W.motion = mv

  local function group() return st.groups[st.group] end
  local function topic() return group() and group().topics[st.topic] end
  local function clamp(follow)
    if follow then st.free = false end
    local n = group() and #group().topics or 0
    if not st.free then
      if st.topic > st.top + st.visible then st.top = st.topic - st.visible end
      if st.topic <= st.top then st.top = st.topic - 1 end
      if st.group > st.gtop + st.gvisible then st.gtop = st.group - st.gvisible end
      if st.group <= st.gtop then st.gtop = st.group - 1 end
    end
    st.top = max(0, min(st.top, max(0, n - st.visible)))
    st.gtop = max(0, min(st.gtop, max(0, #st.groups - st.gvisible)))
  end
  local function toGroup(i)
    if i == st.group then return end
    st.group, st.topic, st.top, mv.top, mv.groupAt, mv.selY = i, 1, 0, 0, now(), nil
    clamp(true)
  end
  local function show(i, page, dir)
    st.topic, st.pane = i, "read"
    st.page = max(1, min(page, #topic().pages))
    mv.pageAt, mv.dir = now(), dir or 1
    Hp.read(s, topic())
    count()
    clamp(true)
  end
  -- (a page on or back, past a topic's end into the next one of its subject) -> it turned
  local function turn(d)
    local p = st.page + d
    if p >= 1 and p <= #topic().pages then
      show(st.topic, p, d)
      se("ui.page")
      return true
    end
    local t = group().topics[st.topic + d]
    if not t then return false end
    show(st.topic + d, d > 0 and 1 or #t.pages, d)
    se("ui.page")
    return true
  end
  local function jump(d)
    if not group().topics[st.topic + d] then return end
    show(st.topic + d, 1, d)
    se("ui.page")
  end
  local function back()
    st.pane = st.pane == "read" and "topics" or "groups"
    se("ui.back")
  end

  function W.input(input, nav)
    local function pressed(k) return input:wasPressed(k) end
    if #st.groups == 0 then return not pressed("b") end
    if st.pane == "read" then
      if pressed("b") then back()
      elseif pressed("a") or nav.right then
        if not turn(1) and pressed("a") then back() end
      elseif nav.left then turn(-1)
      elseif pressed("l") then jump(-1)
      elseif pressed("r") then jump(1)
      end
      return true
    end
    if st.pane == "topics" then
      if pressed("b") or nav.left then back()
      elseif pressed("a") or nav.right then
        show(st.topic, 1)
        se("ui.click")
      elseif nav.up or nav.down then
        local to = max(1, min(#group().topics, st.topic + (nav.up and -1 or 1)))
        if to ~= st.topic then
          st.topic = to
          clamp(true)
          se("ui.move")
        end
      end
      return true
    end
    if pressed("b") then return false end
    if pressed("a") or nav.right then
      st.pane = "topics"
      se("ui.click")
    elseif nav.up or nav.down then
      local to = max(1, min(#st.groups, st.group + (nav.up and -1 or 1)))
      if to ~= st.group then
        toGroup(to)
        se("ui.move")
      end
    end
    return true
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if arg == A.BACK then return back() end
    if arg == A.PREV or arg == A.NEXT then
      if st.pane == "read" then turn(arg == A.PREV and -1 or 1) end
      return
    end
    if arg > A.TOPIC and group() and group().topics[arg - A.TOPIC] then
      show(arg - A.TOPIC, 1)
      return se("ui.click")
    end
    if arg > A.GROUP and st.groups[arg - A.GROUP] then
      toGroup(arg - A.GROUP)
      st.pane = "topics"
      se("ui.click")
    end
  end
  function W.scroll(dy)
    if st.pane == "read" then return end
    st.free = true
    if st.upright and st.pane == "groups" then
      st.gtop = max(0, min(max(0, #st.groups - st.gvisible), st.gtop - dy / st.growH))
    else
      st.top = max(0, min(max(0, #(group() and group().topics or {}) - st.visible), st.top - dy / st.rowH))
    end
  end
  function W.swipe(phase, dx)
    if st.pane ~= "read" then return false end
    if phase == "begin" then return true end
    K.swipeTo(st, phase, dx, now(), turn)
  end
  function W.hints() return T.list(HINTS[st.pane]) end
  function W.close() Hp.forget() end

  -- ------- drawing
  local G
  local numText = K.textCache(function(n) return tostring(n) end)
  local pageText = K.textCache(function(k) return floor(k / 100) .. " / " .. k % 100 end)

  local function badge(c, x, y, size, name)
    local b = K.R(x, y, size, size)
    K.themeHold(true)
    K.grad(b, size * 0.28, K.light(c, 0.18), K.dark(c, 0.08))
    if env.icon then env.icon(name, x + size / 2, y + size / 2, size * 0.86, K.getFade(), c) end
    K.themeHold(false)
  end
  local function look(g) return LOOK[g.index] or LOOK[7] end

  -- one list in its pane: the highlight gliding, `row` drawing each (i, x, y, w, h, chosen and focused)
  local function list(x, y, w, h, n, rowH, top, at, selY, focused, arg, row)
    K.glass(K.R(x, y, w, h), 4, 0.55)
    local psx, psy, psw, psh = G.getScissor()
    local area = K.R(x, y + 1, w, h - 2)
    K.scissor(area)
    local hb = K.R(x + 1.2, y + 1 + (selY - 1 - top) * rowH + 0.4, w - 2.4, rowH - 0.8)
    if focused then
      K.col(C.accent)
      K.box("fill", hb, 3)
    else
      K.col(C.white, 0.7)
      K.box("fill", hb, 3)
    end
    local first = floor(top) + 1
    for i = first, min(n, first + floor(h / rowH) + 1) do
      local ry = y + 1 + (i - 1 - top) * rowH
      row(i, x, ry, w, rowH, i == at and focused)
      if i > first and i ~= at and i - 1 ~= at then K.hairline(x + 4, ry, w - 8) end
      K.addHit(K.R(x, ry, w, rowH), "win", arg + i, area)
    end
    if psx then G.setScissor(psx, psy, psw, psh) else G.setScissor() end
    K.scrollbar(x + w, y + 1, h - 2, top, (h - 2) / rowH, n)
  end
  local clockNow = 0
  local function groupRow(i, x, y, w, h, on)
    local g = st.groups[i]
    local l = look(g)
    local e = K.stagger(clockNow - mv.openAt, i, 0.04, 0.3)
    K.rise(e, 4)
    local s = min(h - 2.6, 13)
    badge(l[2], x + 2.6, y + (h - s) / 2, s, l[1])
    local ink = on and C.white or C.ink
    local pw = 0
    if unread[i] > 0 then
      local t = numText(unread[i])
      pw = max(6, K.width(t, 3.6) + 3.4)
      local ph = 5.6 * min(1.2, K.textScale())
      local pb = K.R(x + w - pw - 3.5, y + (h - ph) / 2, pw, ph)
      K.themeHold(true)
      K.col(C.fresh)
      K.box("fill", pb, ph / 2)
      K.bold(t, pb[1], pb[2] + (ph - K.lineH(3.6) * 1.2) / 2, 3.6, C.white, "center", pw)
      K.themeHold(false)
    end
    local tx = x + s + 5.4
    local fs = K.fit(g.title, 4.6, w - s - 9.4 - pw - 2)
    K.bold(g.title, tx, y + (h - fs * 1.2) / 2, fs, ink)
    K.settle(e)
  end
  local function topicRow(i, x, y, w, h, on)
    local t = group().topics[i]
    local e = K.stagger(clockNow - max(mv.openAt, mv.groupAt), i - floor(st.top), 0.025, 0.26)
    K.rise(e, 4)
    if not Hp.isRead(s, t) then
      K.themeHold(true)
      K.col(on and C.white or C.fresh)
      G.circle("fill", K.X(x + 4.2), K.Y(y + h / 2), 1.15 * K.sc)
      K.themeHold(false)
    end
    local fs = K.fit(t.title, 4.4, w - 15)
    K.text(t.title, x + 7.4, y + (h - fs * 1.2) / 2, fs, on and C.white or C.ink)
    K.chevron(x + w - 4.6, y + h / 2, 3, on and C.white or C.soft, 1)
    K.settle(e)
  end

  -- the biggest size up to `size` (the player's text size in it already) at which a page's words fit w x h, laid out once
  local fitted = {}
  local function measure(page, size, w)
    local sc, tall = K.sc, 0
    for i = 1, #page.blocks do
      local b = page.blocks[i]
      local fs = b.kind == "head" and size * 1.08 or size
      local f = K.font(fs * sc)
      local bw = (b.kind == "point" and w - size * 0.9 or w) * sc
      local ok, _, lines = pcall(f.getWrap, f, b.text, bw)
      local n = ok and type(lines) == "table" and #lines or 1
      b.h = n * f:getHeight() * (f.getLineHeight and f:getLineHeight() or 1) / sc
      if i > 1 then tall = tall + ((b.kind == "point" and page.blocks[i - 1].kind == "point") and size * 0.28 or size * 0.75) end
      b.y = tall
      tall = tall + b.h
    end
    return tall
  end
  local function layout(page, size, w, h)
    if fitted.page == page and fitted.w == w and fitted.h == h and fitted.sc == K.sc and fitted.ts == K.textScale()
      and fitted.size == size then return fitted.out, fitted.tall end
    local out = size
    local tall = measure(page, out, w)
    while tall > h and out > 2.4 do
      out = out - 0.15
      tall = measure(page, out, w)
    end
    fitted.page, fitted.w, fitted.h, fitted.sc, fitted.ts, fitted.size = page, w, h, K.sc, K.textScale(), size
    fitted.out, fitted.tall = out, tall
    return out, tall
  end
  local function words(page, x, y, w, h, size, c, since)
    -- (drawn at the size it was laid out at: K.text would keep a line of its own small beside the grown ones)
    local fs, tall = layout(page, size * K.textScale(), w, h)
    K.textAt(1)
    -- (a short one down the middle of its room)
    y = y + max(0, min(8, (h - tall) / 2))
    for i = 1, #page.blocks do
      local b = page.blocks[i]
      local e = K.outCubic((since - 0.04 - i * 0.04) / 0.28)
      K.rise(e, 4)
      if b.kind == "head" then K.bold(b.text, x, b.y + y, fs * 1.08, c, "left", w)
      elseif b.kind == "point" then
        K.bold("•", x, y + b.y, fs, c)
        K.text(b.text, x + fs * 0.9, y + b.y, fs, C.ink, "left", w - fs * 0.9)
      else K.text(b.text, x, y + b.y, fs, C.ink, "left", w) end
      K.settle(e)
    end
    K.textAt(nil)
  end

  local function picture(id, x, y, w, c, since)
    local h = w * 0.75
    local b = K.R(x, y, w, h)
    K.shadow(b, 3, 1.6, 0.14)
    K.col(C.black, 0.85)
    K.box("fill", b, 3)
    local img = Hp.picture(id)
    if img then
      local k = w * K.sc / 256
      local smooth = k < 1.9 or k ~= floor(k)
      if smooth ~= mv.smooth or img ~= mv.img then
        mv.smooth, mv.img = smooth, img
        img:setFilter(smooth and "linear" or "nearest", smooth and "linear" or "nearest")
      end
      G.setColor(1, 1, 1, K.getFade() * min(1, since / 0.2))
      G.draw(img, K.X(x), K.Y(y), 0, k, k)
    end
    K.ring(b, 0.6, c, 0.9, 1.1)
    return h
  end

  local function reader(x, y, w, h, clock)
    local t, g = topic(), group()
    local page = t.pages[st.page]
    local c = look(g)[2]
    local since = clock - mv.pageAt
    local top = K.navH(8.5)
    local label = st.upright and T("help.topics") or g.title
    local pw = K.pill(label, x, y, top, "win", A.BACK, true)
    -- (its pages: the arrows at the right, dimmed at the subject's very ends)
    local first = st.page == 1 and st.topic == 1
    local final = st.page == #t.pages and st.topic == #g.topics
    K.arrowPill("right", x + w - top, y, top, "win", A.NEXT, final)
    K.arrowPill("left", x + w - top * 2 - 2, y, top, "win", A.PREV, first)
    local side = top * 2 + 5
    if #t.pages > 1 then
      local pt = pageText(st.page * 100 + #t.pages)
      local nw = K.width(pt, 4) + 3
      K.bold(pt, x + w - side - nw, y + (top - K.lineH(4) * 1.2) / 2, 4, C.ink, "right", nw)
      side = side + nw + 2
    end
    local slide = K.swipeX(st, clock) * 0.7 + (1 - K.outCubic(since / 0.24)) * 10 * mv.dir
    local by, bh = y + top + GAP, h - top - GAP
    if st.upright then
      local fs = K.fit(t.title, 6.4, w)
      local th = 9.5 * K.textScale()
      K.bold(t.title, x, by, fs, C.ink)
      by, bh = by + th, bh - th
      local picW = min(w, bh * 0.5 / 0.75)
      K.clip(K.R(x - M, by - 1, w + M * 2, bh + 2))
      local ph = page.picture and picture(page.picture, x + (w - picW) / 2 + slide, by, picW, c, since) + GAP or 0
      local pane = K.R(x + slide, by + ph, w, bh - ph)
      K.glass(pane, 4, 0.62)
      words(page, pane[1] + 4, pane[2] + 3.5, w - 8, pane[4] - 7, 5.4, C.ink, since)
      K.unclip()
      return
    end
    local room = w - pw - side - 6
    local fs = K.fit(t.title, 5.6, room)
    K.bold(t.title, x + pw + 4, y + (top - fs * 1.2) / 2, fs, C.ink)
    local picW = min(w * 0.5, bh / 0.75)
    K.clip(K.R(x - M, by - 1, w + M * 2, bh + 2))
    if page.picture then picture(page.picture, x + slide, by + (bh - picW * 0.75) / 2, picW, c, since) else picW = -GAP end
    local pane = K.R(x + picW + GAP + slide, by, w - picW - GAP, bh)
    K.glass(pane, 4, 0.62)
    words(page, pane[1] + 4, pane[2] + 3.5, pane[3] - 8, pane[4] - 7, 5.6, C.ink, since)
    K.unclip()
  end

  function W.draw(body, clock)
    G = K.graphics()
    clockNow = clock
    local dt = mv.lastT and max(0, min(0.1, clock - mv.lastT)) or 0
    mv.lastT = clock
    if not mv.openAt then mv.openAt = clock end
    local g = group()
    local c = g and look(g)[2] or C.second
    if K.accentTo then K.accentTo(c) end
    local rate = mv.r and 8 or 1000
    mv.r = K.approach(mv.r or c[1] / 255, c[1] / 255, dt, rate)
    mv.g, mv.b = K.approach(mv.g, c[2] / 255, dt, rate), K.approach(mv.b, c[3] / 255, dt, rate)
    K.backdrop(body, clock, mv.r, mv.g, mv.b, C.second[1] / 255, C.second[2] / 255, C.second[3] / 255)
    local x, y, w, h = body[1] + M, body[2] + M, body[3] - M * 2, body[4] - M * 2
    st.upright = w <= h * 1.15
    if not g then
      K.text(T("help.none"), x, y + h / 2 - 3, 4.6, C.soft, "center", w)
      return
    end
    if st.pane ~= mv.pane then mv.pane, mv.paneAt = st.pane, clock end
    if st.pane == "read" then return reader(x, y, w, h, clock) end
    st.rowH = K.tap(TOPIC_ROW)
    local function glide(v, to) return v and (st.free and v or K.approach(v, to, dt, 24)) or to end
    if st.upright then
      if st.pane == "groups" then
        -- (the subjects as big as the room lets them be)
        st.growH = min(20, max(K.tap(ROW), (h - 2) / #st.groups))
        local lh = min(h, st.growH * #st.groups + 2)
        st.gvisible = max(1, floor((lh - 2) / st.growH + 0.01))
        clamp()
        mv.gtop = st.free and st.gtop or K.approach(mv.gtop, st.gtop, dt, 20)
        mv.gselY = glide(mv.gselY, st.group)
        list(x, y, w, lh, #st.groups, st.growH, mv.gtop, st.group, mv.gselY, true, A.GROUP, groupRow)
        return
      end
      local top = K.navH(8.5)
      local slide = (1 - K.outCubic((clock - mv.paneAt) / 0.22)) * 10
      local pw = K.pill(T("help.subjects"), x, y, top, "win", A.BACK, true)
      local fs = K.fit(g.title, 5.6, w - pw - 5)
      K.bold(g.title, x + pw + 4, y + (top - fs * 1.2) / 2, fs, C.ink)
      y, h = y + top + GAP, h - top - GAP
      x = x + slide
    else
      local gw = floor(w * 0.42)
      st.growH = max(K.tap(ROW), min(16, (h - 2) / #st.groups))
      st.gvisible = max(1, floor((h - 2) / st.growH + 0.01))
      clamp()
      mv.gtop = K.approach(mv.gtop, st.gtop, dt, 20)
      mv.gselY = mv.gselY and K.approach(mv.gselY, st.group, dt, 24) or st.group
      list(x, y, gw, h, #st.groups, st.growH, mv.gtop, st.group, mv.gselY, st.pane == "groups", A.GROUP, groupRow)
      x, w = x + gw + GAP, w - gw - GAP
    end
    st.visible = max(1, floor((h - 2) / st.rowH + 0.01))
    clamp()
    mv.top = st.free and st.top or K.approach(mv.top, st.top, dt, 20)
    mv.selY = mv.selY and K.approach(mv.selY, st.topic, dt, 24) or st.topic
    list(x, y, w, min(h, #g.topics * st.rowH + 2), #g.topics, st.rowH, mv.top, st.topic, mv.selY, st.pane == "topics", A.TOPIC, topicRow)
  end

  W.A = A
  return W
end
