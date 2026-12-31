-- An update's notice (src/notice.lua opens it, full screen over the field: Sh.openFull("notice", ..., { fade,
-- notice })), in the screens' own look. Three pages:
--   ask      what the new look has for this game (env.notice.features), each a row with a switch, and the one chosen
--            shown beside them (over them, upright) as a small moving scene with what it is (src/apps/look_previews.lua);
--            a word on other UI mods (none named); Not now | Install
--   install  the choices going on, in the PC boot's look (src/boot_look.lua): each ticked as the bar passes it, then
--            "All set!" and back into the game by itself. They were set the moment Install was chosen (env.notice.answer,
--            the notice seen with them), so this is only shown, and any press goes past it
--   after    a last note (where to change it) and OK: for Not now, and alone where all of it was on already
--   buttons  Up / Down a row or the keys, A its switch, Left / Right the switch or the other key, START Install, B Not now
--            on the theme: A / Right the next, Left the one before, the whole page in it at once (kept by Install only)
--   touch    a row to see it, again (or its switch) to turn it on or off ; a key
--
--   window(ctx, env) -> win (src/apps.lua); ctx.notice = a src/notice.lua notice ; env.omniOn() -> another UI mod is on

local floor, max, min, sin = math.floor, math.max, math.min, math.sin
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })
local WHITE, INK = { 255, 255, 255 }, { 34, 32, 52 }
local GREEN, GREY = { 20, 170, 88 }, { 88, 100, 128 }
local AMBER, RED = { 236, 140, 12 }, { 214, 40, 60 }
-- (hits: a row 1.. ; its switch 100 + (the theme's next) ; the theme before 200 + ; a theme itself 300 + ; the keys)
local A_SW, A_PREV, A_THEME, A_NO, A_YES, A_OK = 100, 200, 300, 51, 52, 53
-- the install (seconds): the W first, each choice's turn, the bar's end to the words, how long they stay, the way out
local INST = { FIRST = 0.85, EACH = 0.5, DONE = 0.2, STAY = 2.1, OUT = 0.45 }
-- (the preview, going round by itself while the keys are chosen)
local ROUND = 3.4
-- (each page's two colours: the question's blue to violet, "on" green to teal, "as it was" greys)
local LOOK_ASK = { { 30, 116, 255 }, { 136, 76, 226 } }
local LOOK_ON = { { 20, 170, 88 }, { 0, 150, 170 } }
local LOOK_OFF = { { 88, 100, 128 }, { 118, 128, 156 } }

return function(ctx, env)
  local K, T = env.K, env.T or NO_T
  local n = ctx.notice or {}
  local No = env.notice
  local function se(name) if env.se then pcall(env.se, name) end end

  local st = { page = "ask", focus = 1, shown = 1, shownAt = nil, keysAt = nil, picks = {}, knob = {}, chosen = {},
               t0 = nil, pageAt = nil, yes = nil, feats = {}, party = {} }
  local W = { title = "" }
  -- (the time the draws are given: every page's is told by it)
  local function now() return st.clock or env.now and env.now() or 0 end
  if No and No.features then
    st.feats = No.features(n)
    for i, f in ipairs(st.feats) do st.picks[f.key], st.knob[i] = f.themes and No.theme() or true, 1 end
    st.theme0 = No.theme()
    if not No.asks(n) then
      st.page, st.focus, st.yes = "after", A_OK, true
      No.tell(n)
    end
  end
  do
    local ok, s = pcall(function() return ctx.session or env.session and env.session() end)
    if ok and type(s) == "table" and type(s.party) == "table" then st.party = s.party end
  end

  -- words in lines of width w: each block's kept until its words, size or width change
  local kept = { body = { lines = {}, n = 0 }, mods = { lines = {}, n = 0 } }
  local function wrap(slot, s, size, w)
    local c = kept[slot]
    local ts = K.textScale()
    local theme = K.themeName and K.themeName()
    if c.s == s and c.size == size and c.w == w and c.ts == ts and c.theme == theme then return c end
    c.s, c.size, c.w, c.ts, c.theme = s, size, w, ts, theme
    local lines, nl, line = c.lines, 0, ""
    local function put(l) nl = nl + 1 lines[nl] = l end
    for word in s:gmatch("%S+") do
      local try = line == "" and word or (line .. " " .. word)
      if line ~= "" and K.width(try, size) > w then
        put(line)
        line = word
      else
        line = try
      end
      -- (a run with no spaces wider than the line: broken between its characters)
      if K.width(line, size) > w then
        local part = ""
        for ch in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
          if part ~= "" and K.width(part .. ch, size) > w then put(part) part = "" end
          part = part .. ch
        end
        line = part
      end
    end
    if line ~= "" then put(line) end
    for k = nl + 1, #lines do lines[k] = nil end
    c.n = nl
    return c
  end

  local function texts()
    if st.page ~= "after" then return T(n.titleKey or ""), T("notice.about." .. st.feats[st.shown].key) end
    return T(st.yes and n.onKey or n.offKey or ""), T(n.afterKey or "")
  end

  -- (what a choice says: a part's name ; on the install page the theme's with the one chosen)
  local function nameOf(f)
    if f.themes then return st.themeWord or T("settings.theme") end
    return T("settings.opt." .. f.key)
  end
  local function toAfter(yes)
    st.yes = yes
    st.page, st.pageAt, st.focus = "after", now(), A_OK
  end
  local function later()
    if st.page ~= "ask" then return end
    se("ui.back")
    if No then pcall(No.answer, n, nil) end
    toAfter(false)
  end
  local function install()
    if st.page ~= "ask" then return end
    local any = st.picks.theme ~= nil and st.picks.theme ~= st.theme0
    for _, f in ipairs(st.feats) do any = any or not f.themes and st.picks[f.key] == true end
    for _, f in ipairs(st.feats) do
      if any and st.picks[f.key] then st.chosen[#st.chosen + 1] = f end
      if f.themes then st.themeWord = T(f.words[st.picks.theme] or "settings.theme") end
    end
    if No then pcall(No.answer, n, st.picks) end
    if env.lookPreviews then env.lookPreviews.rest() end
    -- (all of it switched off: nothing to put on)
    if not any then se("ui.back") return toAfter(false) end
    se("ui.pcOn")
    st.page, st.pageAt, st.ticked = "install", now(), 0
  end
  local function done()
    if st.gone then return end
    st.gone = true
    if ctx.done then ctx.done() end
  end
  local function finish()
    if st.page ~= "after" then return end
    se("ui.confirm")
    done()
  end
  -- (the install's times: the bar's end, the words', the way out)
  local function full() return INST.FIRST + #st.chosen * INST.EACH end
  local function leaveAt() return st.leave or full() + INST.DONE + INST.STAY end
  local function hurry()
    if st.page ~= "install" then return end
    local t = now() - st.pageAt
    -- (never the press that chose Install)
    if t > 0.4 and t < leaveAt() then st.leave = t end
  end

  local function show(i)
    if i ~= st.shown then st.shown, st.shownAt = i, nil end
  end
  local function wear(name)
    if name == st.picks.theme then return end
    st.picks.theme = name
    if No and No.try then No.try(name) end
    se("ui.toggle")
  end
  local function flip(i, on)
    local f = st.feats[i]
    if not f then return end
    if f.themes then
      local at = 1
      for k, name in ipairs(f.themes) do if name == st.picks.theme then at = k end end
      return wear(f.themes[(at - 1 + (on == false and -1 or 1)) % #f.themes + 1])
    end
    if on == nil then on = not st.picks[f.key] end
    if on == st.picks[f.key] then return end
    st.picks[f.key] = on
    se("ui.toggle")
  end
  local function focus(a)
    if a == st.focus then return end
    st.focus = a
    if a <= #st.feats then show(a) st.keysAt = nil else st.keysAt = st.keysAt or now() end
    se("ui.move")
  end

  function W.input(input, nav)
    if st.page == "install" then
      if st.over then done() return true end
      if input:wasPressed("a") or input:wasPressed("b") or input:wasPressed("start") then hurry() end
      return true
    end
    if st.page == "after" then
      if input:wasPressed("a") or input:wasPressed("b") then finish() end
      return true
    end
    local nf, at = #st.feats, st.focus
    local row = at <= nf
    if nav.down then if row then focus(at < nf and at + 1 or A_YES) end
    elseif nav.up then if not row then focus(nf) elseif at > 1 then focus(at - 1) end
    elseif nav.left or nav.right then
      if row then flip(at, nav.right == true) else focus(nav.left and A_NO or A_YES) end
    end
    if input:wasPressed("a") then
      if row then flip(at) elseif at == A_YES then install() else later() end
    elseif input:wasPressed("start") then install()
    elseif input:wasPressed("b") then later() end
    return true
  end

  function W.tap(arg)
    if st.page == "install" then return hurry() end
    if arg == A_OK then return finish() end
    if arg == A_YES then return install() end
    if arg == A_NO then return later() end
    if st.page ~= "ask" or not arg then return end
    if arg > A_THEME then
      local f = st.feats[st.shown]
      if f and f.themes and f.themes[arg - A_THEME] then
        st.focus, st.keysAt = st.shown, nil
        wear(f.themes[arg - A_THEME])
      end
      return
    end
    local back = arg > A_PREV
    local i = back and arg - A_PREV or arg > A_SW and arg - A_SW or arg
    if not st.feats[i] then return end
    if arg > A_SW or st.focus == i then
      st.focus, st.keysAt = i, nil
      show(i)
      if back then flip(i, false) else flip(i) end
    else focus(i) end
  end

  local function colours()
    if st.page == "ask" then return LOOK_ASK end
    return st.yes and LOOK_ON or LOOK_OFF
  end

  -- the display lettering (the text's own bold without the look), its middle at cy
  local function word(s, x, cy, size, shade, align, w, a)
    local lk = K.look()
    if lk and lk.word(s, x, cy, lk.fit(s, size, w), shade, align, w, w, a) then return end
    local fs = K.fit(s, size, w)
    K.bold(s, x, cy - fs * 0.6, fs, WHITE, align, align and w or nil, a)
  end
  -- a title too long for an upright page at a good size: in two lines, broken by its middle
  local halves = {}
  local function split(s)
    if halves.s ~= s then
      halves.s, halves[1], halves[2] = s, s, nil
      local best, mid = nil, #s / 2
      for i in s:gmatch("() ") do if not best or math.abs(i - mid) < math.abs(best - mid) then best = i end end
      if best then halves[1], halves[2] = s:sub(1, best - 1), s:sub(best + 1) end
    end
    return halves[1], halves[2]
  end
  local function key(b, label, c, focused, arg, size)
    if not K.key(b, label, c, true, focused, size) then K.button(b, label, arg == A_NO and "gray" or "accent", focused, size) end
    K.addHit(b, "win", arg)
  end

  -- a part's tile: its picture on its colour
  local function tile(f, x, y, s, a)
    K.themeHold(true)
    if not K.plate(K.R(x, y, s, s), 3, f.color, a) then
      K.col(f.color, a)
      K.box("fill", K.R(x, y, s, s), 3)
    end
    if f.themes then
      -- (the theme: a disc half light, half dark)
      local G, cx, cy, r = K.graphics(), x + s / 2, y + s / 2, s * 0.27
      K.col(WHITE, a)
      if K.retro() then
        K.box("fill", K.R(cx - r, cy - r, r * 2, r * 2))
        K.col(INK, a)
        K.box("fill", K.R(cx, cy - r * 0.72, r * 0.72, r * 1.44))
      else
        G.circle("fill", K.X(cx), K.Y(cy), r * K.sc, 28)
        K.col(INK, a)
        G.arc("fill", K.X(cx), K.Y(cy), r * 0.76 * K.sc, -math.pi / 2, math.pi / 2, 20)
      end
    elseif env.icon then env.icon(f.icon, x + s / 2, y + s / 2, s, (a or 1) * K.getFade(), f.color) end
    K.themeHold(false)
  end
  -- its row: the tile, its name (at the size they all fit at), its switch
  local function feature(i, x, y, w, h, fs)
    local f = st.feats[i]
    local on, focused = st.picks[f.key], st.focus == i
    local shown = st.shown == i
    local b = K.R(x, y, w, h)
    K.cell(b, 4, shown)
    if focused then K.focusRing(b, 4) end
    local s = min(h - 4, 13)
    tile(f, x + 2.5, y + (h - s) / 2 - 0.4, s, on and 1 or 0.45)
    if f.themes then
      -- (its name between two arrows)
      local vw = min(w * 0.46, 54)
      local vx, cy = x + w - vw - 3, y + h / 2 - 0.4
      local l = T("settings.theme")
      local ls = K.fit(l, fs, w - s - vw - 11)
      K.bold(l, x + s + 5.5, y + (h - ls * 1.2) / 2 - 0.4, ls, K.UI.label)
      local v = T(f.words[on] or "settings.theme")
      local vs = K.fit(v, fs, vw - 13)
      K.bold(v, vx + 6, y + (h - vs * 1.2) / 2 - 0.4, vs, K.UI.accent, "center", vw - 12)
      K.chevron(vx + 3, cy, 4, K.UI.accent, -1)
      K.chevron(vx + vw - 3, cy, 4, K.UI.accent, 1)
      K.addHit(b, "win", i)
      K.addHit(K.R(vx + vw / 2, y, w - (vx - x) - vw / 2, h), "win", A_SW + i)
      K.addHit(K.R(vx - 3, y, vw / 2 + 3, h), "win", A_PREV + i)
      return
    end
    K.bold(nameOf(f), x + s + 5.5, y + (h - fs * 1.2) / 2 - 0.4, fs, on and K.UI.label or K.UI.secondary or K.UI.label)
    K.switch(x + w - 17, y + h / 2 - 4.4, st.knob[i])
    K.addHit(b, "win", i)
    K.addHit(K.R(x + w - 22, y, 22, h), "win", A_SW + i)
  end

  -- the word on other UI mods: a strip with a "!" on it, red when one is on
  local function strip(c, words, x, y, w, h, size, lh)
    K.col(c, 0.18)
    K.box("fill", K.R(x, y, w, h), 3.5)
    K.themeHold(true)
    local s = 9.5
    local bx, by = x + 3, y + (h - s) / 2
    if not K.plate(K.R(bx, by, s, s), 3, c, 1) then
      K.col(c)
      K.box("fill", K.R(bx, by, s, s), 3)
    end
    K.col(WHITE)
    K.box("fill", K.R(bx + s / 2 - 0.8, by + 1.9, 1.6, 3.5), K.retro() and 0 or 0.6)
    K.box("fill", K.R(bx + s / 2 - 0.8, by + 6.1, 1.6, 1.6), K.retro() and 0 or 0.8)
    K.themeHold(false)
    local ty = y + (h - words.n * lh) / 2
    for k = 1, words.n do
      K.text(words.lines[k], x + s + 6.5, ty + (k - 1) * lh, size, K.UI.label)
    end
  end

  -- the choices going on: the PC's boot, a line for each as the bar passes it, and out onto the field
  local function drawInstall(body, clock)
    local t = clock - st.pageAt
    local a = 1 - min(1, max(0, (t - leaveAt()) / INST.OUT))
    -- (away by the next input: the host is never closed in the middle of its own draw)
    if a <= 0 then st.over = true return end
    local Bo = env.boot
    local bx, by, bw, bh = body[1], body[2], body[3], body[4]
    local tall = bw < bh * 0.95
    local n0 = #st.chosen
    local fullAt = full()
    local ended = t >= fullAt + INST.DONE
    -- (in from the page: the dark comes over it)
    if Bo then Bo.back(body, t, a * min(1, t / 0.22))
    else
      K.col(INK, a)
      K.box("fill", body)
    end
    K.setFade(a)
    local rows = tall and n0 or math.ceil(n0 / 2)
    local cols = tall and 1 or min(2, n0)
    local rh, g = tall and 16 or 15, 3
    local size = tall and bw * 0.34 or min(bh * 0.30, 46)
    local listH = rows * rh + (rows - 1) * g
    local total = size * 0.62 + 15 + 8 + listH + 9 + 3 + 24
    local y = by + max(4, (bh - total) / 2)
    local cx = bx + bw / 2
    if Bo then
      Bo.mark(cx, y + size * 0.31, size, t, a)
      Bo.name(bx, y + size * 0.62 + 8.5, bw, 8, t, 1)
    end
    y = y + size * 0.62 + 15 + 8
    local w = min(bw - (tall and 16 or 30), tall and 130 or 220)
    local x = cx - w / 2
    local cw = (w - (cols - 1) * g) / cols
    -- (an odd one out: in the middle)
    local fs = 5.4
    for i = 1, n0 do fs = min(fs, K.fit(nameOf(st.chosen[i]), 5.4, cw - rh - 15)) end
    local passed = 0
    for i = 1, n0 do
      local at = INST.FIRST + (i - 0.15) * INST.EACH
      local e = K.outCubic(min(1, max(0, (t - 0.45 - i * 0.07) / 0.3)))
      local k = min(1, max(0, (t - at) / 0.22))
      if k > 0 then passed = i end
      local r, c = floor((i - 1) / cols), (i - 1) % cols
      local rx, ry = x + c * (cw + g), y + r * (rh + g) + (1 - e) * 5
      if cols == 2 and i == n0 and c == 0 then rx = cx - cw / 2 end
      if e > 0 then
        K.setFade(a * e)
        local f = st.chosen[i]
        K.themeHold(true)
        K.col(WHITE, 0.07 + 0.10 * k)
        K.box("fill", K.R(rx, ry, cw, rh), K.retro() and 0 or 4)
        tile(f, rx + 2, ry + 2, rh - 4, 0.4 + 0.6 * k)
        K.bold(nameOf(f), rx + rh + 2, ry + (rh - fs * 1.2) / 2, fs, WHITE, nil, nil, 0.55 + 0.45 * k)
        -- (its tick, popping in ; before it a dot waiting)
        local mx, my = rx + cw - 8, ry + rh / 2
        if k > 0 then
          local q = 4.4 * K.outBack(k)
          K.col(GREEN)
          K.box("fill", K.R(mx - q, my - q, q * 2, q * 2), K.retro() and 0 or q)
          if env.icon then env.icon("check", mx, my, q * 2.1, a * e, GREEN) end
        else
          K.col(WHITE, 0.25 + 0.15 * sin(clock * 5 + i))
          K.box("fill", K.R(mx - 1, my - 1, 2, 2), 1)
        end
        K.themeHold(false)
      end
    end
    if passed > st.ticked and not st.leave then
      st.ticked = passed
      se("ui.toggle")
    end
    K.setFade(a)
    y = y + listH + 9
    local bar = min(w, 120)
    local k = min(1, max(0, (t - 0.4) / (fullAt - 0.4)))
    if Bo then Bo.bar(cx - bar / 2, y, bar, 3, k, 1) end
    K.themeHold(true)
    if ended then
      if not st.told then
        st.told = true
        if not st.leave then se("ui.success") end
      end
      local d = K.outBack(min(1, (t - fullAt - INST.DONE) / 0.3))
      word(T("notice.done"), bx + 6, y + 12 + (1 - d) * 3, 9.5, GREEN, "center", bw - 12, min(1, d))
      local where = T("notice.where")
      K.text(where, bx + 6, y + 19, 4.6, WHITE, "center", bw - 12, 0.7)
    else
      K.text(T("notice.installing"), bx, y + 7, 5, WHITE, "center", bw, 0.75 * min(1, t / 0.6))
    end
    K.themeHold(false)
    K.setFade(1)
    K.addHit(body, "win", 0)
  end

  -- a preview in its frame, b
  local function preview(b, clock)
    local Pv = env.lookPreviews
    st.shownAt = st.shownAt or clock
    local since = clock - st.shownAt
    K.glass(b, 5, 0.96)
    local i = K.R(b[1] + 1.8, b[2] + 1.8, b[3] - 3.6, b[4] - 3.6)
    if not Pv then return end
    local f0 = K.getFade()
    local theme = K.themeName and K.themeName()
    if K.clip then K.clip(i) end
    -- (a change of scene: a short dip through the frame's dark)
    local ok, err = pcall(Pv.draw, st.feats[st.shown].key, i, clock, since, st.party)
    if K.unclip then K.unclip() end
    if theme then K.setTheme(theme) end
    K.setFade(f0)
    -- (the themes along its foot: a tap wears one)
    local sw = ok and st.feats[st.shown].themes and Pv.swatch
    if sw then
      for k = 1, sw.n do 
        K.addHit(K.R(sw.x + (k - 1) % sw.cols * (sw.w + sw.g), sw.y + floor((k - 1) / sw.cols) * (sw.h + sw.g), sw.w, sw.h), "win", A_THEME + k)
      end
    end
    if not ok then
      if env.log then env.log("a preview: %s", tostring(err)) end
      env.lookPreviews = nil
    end
    if since < 0.18 then
      K.themeHold(true)
      K.col(INK, 1 - since / 0.18)
      K.box("fill", i, 3)
      K.themeHold(false)
    end
  end

  function W.draw(body, clock)
    st.clock = clock
    if not st.t0 then
      st.t0, st.pageAt = clock, clock
      -- (the field through, once the host's layer is up: asked before it, it's lost)
      if ctx.seeField then pcall(ctx.seeField, true) end
    end
    if st.page == "install" and clock - st.pageAt > 0.22 then return drawInstall(body, clock) end
    local ask = st.page ~= "after"
    -- the switches' knobs ; the preview going round while the keys have the focus
    local dt = max(0, min(0.1, clock - (st.last or clock)))
    st.last = clock
    for i, f in ipairs(st.feats) do st.knob[i] = K.approach(st.knob[i], st.picks[f.key] and 1 or 0, dt, 16) end
    if ask and st.keysAt and st.shownAt and clock - st.shownAt > ROUND then show(st.shown % #st.feats + 1) end

    local e = K.outCubic(min(1, (clock - st.t0) / 0.4))
    local pe = K.outCubic(min(1, (clock - (ask and st.t0 or st.pageAt)) / 0.32))
    local hc = colours()
    local c1, c2 = hc[1], hc[2]
    local f0 = K.getFade()
    K.setFade(f0 * e * 0.96)
    if K.accentTo then K.accentTo(c1) end
    K.backdrop(body, clock, c1[1] / 255, c1[2] / 255, c1[3] / 255, c2[1] / 255, c2[2] / 255, c2[3] / 255)
    K.setFade(f0)
    K.scissor(body)

    local bx, by, bw, bh = body[1], body[2], body[3], body[4]
    local tall = bw < bh * 0.95
    local M = tall and 6 or 9
    local PAD = tall and 5 or 6
    local title, words = texts()
    local w = min(bw - M * 2, 290)
    local x = bx + (bw - w) / 2
    local inner = w - PAD * 2
    local omni = env.omniOn ~= nil and env.omniOn() == true
    local warn = (ask or omni) and T(omni and "notice.mods.on" or "notice.mods") or nil
    local nf = ask and #st.feats or 0
    local kh = K.tap(tall and 21 or 17)
    local lk = K.look()
    local ts = tall and 12 or 12.5
    -- (the question's gets a little smaller before it takes two)
    local two = tall and (lk and lk.width(title, ts) or K.width(title, ts)) > w * (ask and 1.3 or 1)
    local th = two and 32 or tall and 19 or 18
    local ky, cy, ch
    K.rise(e, 10)
    if ask then
      -- the page whole: the title, the card, the keys along the foot
      local sm = tall and 4.9 or 4.7
      local ab = tall and 5.4 or 5
      local lm, la = K.lineH(sm) * 1.22, K.lineH(ab) * 1.22
      local mods = wrap("mods", warn, sm, inner - 19)
      local mh = max(tall and 14 or 12.5, mods.n * lm + 4)
      local y = by + (tall and 4 or 2.5)
      cy = y + th
      ky = by + bh - kh - (tall and 6 or 5)
      ch = ky - 5 - cy
      local G0 = 4
      local top, room = cy + PAD, ch - PAD * 2 - mh - G0
      if two then
        local l1, l2 = split(title)
        word(l1, x, y + 8, ts, INK, "center", w, pe)
        if l2 then word(l2, x, y + 21, ts, INK, "center", w, pe) end
      else word(title, x, y + th * 0.46, ts, INK, tall and "center" or nil, w, pe) end
      K.themeHold(true)
      if not K.retro() then K.shadow(K.R(x, cy + 2, w, ch), 9, 3, 0.3) end
      K.themeHold(false)
      K.glass(K.R(x, cy, w, ch), 8, 0.96)
      -- the rows and the one shown: side by side, or the scene over them
      local lw = tall and inner or min(126, inner * 0.46)
      local rg = 2.5
      local rh, ry, pb
      if tall then
        rh = min(17, max(13, (room * 0.56 - (nf - 1) * rg) / nf))
        local listH = nf * rh + (nf - 1) * rg
        pb = K.R(x + PAD, top, inner, min(inner * 0.72, room - listH - G0 - la * 2 - 2))
        ry = top + room - listH
      else
        rh = min(19, (room - (nf - 1) * rg) / nf)
        ry = top + (room - nf * rh - (nf - 1) * rg) / 2
        pb = K.R(x + PAD + lw + 5, top, inner - lw - 5, room - la * 2 - 2)
      end
      local px, py, pw, ph = pb[1], pb[2], pb[3], pb[4]
      local fs = min(5.4, rh * 0.38)
      for i = 1, nf do
        if not st.feats[i].themes then fs = min(fs, K.fit(nameOf(st.feats[i]), fs, lw - rh - 21)) end
      end
      for i = 1, nf do feature(i, x + PAD, ry + (i - 1) * (rh + rg), lw, rh, fs) end
      preview(K.R(px, py, pw, ph), clock)
      -- (what it is, in two lines at most: under the scene)
      local size = ab
      local about = wrap("body", words, size, pw - 2)
      while about.n > 2 and size > 3.6 do
        size = size - 0.2
        about = wrap("body", words, size, pw - 2)
      end
      local spare = tall and ry - (py + ph) - G0 * 0.5 or la * 2 + 2
      local ly = py + ph + (spare - about.n * K.lineH(size) * 1.22) / 2 + 0.6
      for k = 1, about.n do
        K.text(about.lines[k], px, ly, size, K.UI.label, "center", pw)
        ly = ly + K.lineH(size) * 1.22
      end
      strip(omni and RED or AMBER, mods, x + PAD, cy + ch - PAD - mh, inner, mh, sm, lm)
      local kw = tall and (w - 5) / 2 or min(84, (w - 5) / 2)
      key(K.R(x + w - kw * 2 - 5, ky, kw, kh), T("notice.later"), GREY, st.focus == A_NO, A_NO, 9)
      key(K.R(x + w - kw, ky, kw, kh), T("notice.install"), GREEN, st.focus == A_YES, A_YES, 9)
    else
      local size = tall and 6.4 or 6.2
      local sm = size * 0.86
      local body1 = wrap("body", words, size, inner - 6)
      local lh, lm = K.lineH(size) * 1.24, K.lineH(sm) * 1.22
      local mods = warn and wrap("mods", warn, sm, inner - 19) or nil
      local mh = mods and max(14, mods.n * lm + 5) or 0
      ch = PAD * 2 + 4 + body1.n * lh + (mods and 5 + mh or 0)
      local y = by + max(3, (bh - (th + ch + 6 + kh)) / 2)
      cy, ky = y + th, y + th + ch + 6
      if two then
        local l1, l2 = split(title)
        word(l1, x, y + 8, ts, INK, "center", w, pe)
        if l2 then word(l2, x, y + 21, ts, INK, "center", w, pe) end
      else word(title, x, y + th * 0.42, ts, INK, tall and "center" or nil, w, pe) end
      K.themeHold(true)
      if not K.retro() then K.shadow(K.R(x, cy + 2, w, ch), 9, 3, 0.3) end
      K.themeHold(false)
      K.glass(K.R(x, cy, w, ch), 8, 0.96)
      local ly = cy + PAD + 2
      for k = 1, body1.n do
        K.text(body1.lines[k], x + PAD, ly, size, K.UI.label, "center", inner)
        ly = ly + lh
      end
      if mods then strip(omni and RED or AMBER, mods, x + PAD, ly + 5, inner, mh, sm, lm) end
      local kw = tall and w or min(84, w)
      key(K.R(x + w - kw, ky, kw, kh), T("notice.ok"), GREEN, true, A_OK, 9)
    end
    K.settle(e)
    -- (Install chosen: the dark coming over it)
    if st.page == "install" and env.boot then env.boot.back(body, clock - st.pageAt, min(1, (clock - st.pageAt) / 0.22)) end
  end

  function W.hints() return nil end
  -- (the field shows through, dimmed, the whole time)
  function W.see() return true end

  function W.close()
    if No and No.try then No.try(nil) end
    if env.lookPreviews then env.lookPreviews.rest() end
  end
  W.INST = INST

  W.state = st
  return W
end
