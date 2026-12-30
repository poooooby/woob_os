-- An update's notice (src/notice.lua opens it, full screen over the field: Sh.openFull("notice", ..., { fade,
-- notice })): the screens' own look -- the drifting backdrop in the page's colours, faded in over the field, the title
-- in the display lettering, a framed card, glossy keys. The question's card has what the new look dresses, a tile
-- each (only what this game has: env.notice.features), and a word on other UI mods (none named); then a last note (where to change
-- it: the mod's options) and OK. The answer is given the moment it's chosen (env.notice.answer: the options set, the
-- notice seen), so the note is only words. With all of it on already there's nothing to ask: the note alone.
--   buttons  Left / Right the choice, A choose, B No; the note: A or B
--   touch    a key
--
--   window(ctx, env) -> win (src/apps.lua); ctx.notice = a src/notice.lua notice ; env.omniOn() -> another UI mod is on

local floor, max, min = math.floor, math.max, math.min
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })
local WHITE, INK = { 255, 255, 255 }, { 34, 32, 52 }
local GREEN, GREY = { 20, 170, 88 }, { 88, 100, 128 }
local AMBER, RED = { 236, 140, 12 }, { 214, 40, 60 }
local A_NO, A_YES, A_OK = 1, 2, 3
-- (each page's two colours: the question's blue to violet, "on" green to teal, "as it was" greys)
local LOOK_ASK = { { 30, 116, 255 }, { 136, 76, 226 } }
local LOOK_ON = { { 20, 170, 88 }, { 0, 150, 170 } }
local LOOK_OFF = { { 88, 100, 128 }, { 118, 128, 156 } }

return function(ctx, env)
  local K, T = env.K, env.T or NO_T
  local n = ctx.notice or {}
  local No = env.notice
  local function se(name) if env.se then pcall(env.se, name) end end
  local function now() return env.now and env.now() or 0 end

  local st = { page = "ask", focus = A_YES, t0 = nil, pageAt = nil, yes = nil, feats = {} }
  local W = { title = "" }
  if No and No.features then
    st.feats = No.features(n)
    if not No.asks(n) then
      st.page, st.focus, st.yes = "after", A_OK, true
      No.tell(n)
    end
  end

  -- words in lines of width w: each block's kept until its words, size or width change
  local kept = { body = { lines = {}, n = 0 }, mods = { lines = {}, n = 0 } }
  local fitted = {}   -- (the size the page was found to fit at, and what for)
  local function wrap(slot, s, size, w)
    local c = kept[slot]
    local ts = K.textScale()
    if c.s == s and c.size == size and c.w == w and c.ts == ts then return c end
    c.s, c.size, c.w, c.ts = s, size, w, ts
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
    if st.page == "ask" then return T(n.titleKey or ""), T(n.bodyKey or "") end
    return T(st.yes and n.onKey or n.offKey or ""), T(n.afterKey or "")
  end

  local function choose(yes)
    if st.page ~= "ask" then return end
    se(yes and "ui.confirm" or "ui.back")
    st.yes = yes
    if No then pcall(No.answer, n, yes) end
    st.page, st.pageAt, st.focus = "after", now(), A_OK
  end
  local function finish()
    if st.page ~= "after" then return end
    se("ui.confirm")
    if ctx.done then ctx.done() end
  end

  function W.input(input, nav)
    if st.page == "ask" then
      if nav.left or nav.right then
        st.focus = st.focus == A_YES and A_NO or A_YES
        se("ui.move")
      end
      if input:wasPressed("a") then choose(st.focus == A_YES)
      elseif input:wasPressed("b") then choose(false) end
    elseif input:wasPressed("a") or input:wasPressed("b") then
      finish()
    end
    return true
  end

  function W.tap(arg)
    if arg == A_YES then choose(true)
    elseif arg == A_NO then choose(false)
    elseif arg == A_OK then finish() end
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

  -- one of the things the look dresses: a tile with its picture, its name under it at the size they all fit at
  local function feature(f, x, y, w, h, fs, e)
    K.cell(K.R(x, y, w, h), 4, false)
    local s = min(h * 0.54, 15)
    local tx, ty = x + (w - s) / 2, y + 3.5
    K.themeHold(true)
    if not K.plate(K.R(tx, ty, s, s), 3, f.color, 1) then
      K.col(f.color)
      K.box("fill", K.R(tx, ty, s, s), 3)
    end
    if env.icon then env.icon(f.icon, tx + s / 2, ty + s / 2, s * (0.8 + 0.2 * e), 1, f.color) end
    K.themeHold(false)
    local top = ty + s
    K.bold(T("settings.opt." .. f.key), x + 2, top + (y + h - top - fs * 1.2) / 2 - 0.4, fs, K.UI.label, "center", w - 4)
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

  function W.draw(body, clock)
    if not st.t0 then
      st.t0, st.pageAt = clock, clock
      -- (the field through, once the host's layer is up: asked before it, it's lost)
      if ctx.seeField then pcall(ctx.seeField, true) end
    end
    local e = K.outCubic(min(1, (clock - st.t0) / 0.4))
    local pe = K.outCubic(min(1, (clock - st.pageAt) / 0.32))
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
    local ask = st.page == "ask"
    local M = tall and 7 or 10
    local PAD = tall and 7 or 8
    local title, words = texts()
    local w = min(bw - M * 2, 270)
    local x = bx + (bw - w) / 2
    local inner = w - PAD * 2
    local omni = env.omniOn ~= nil and env.omniOn() == true
    local warn = (ask or omni) and T(omni and "notice.mods.on" or "notice.mods") or nil
    local nf = ask and #st.feats or 0
    local cols = tall and 2 or (nf <= 4 and max(1, nf) or 3)
    local rows = math.ceil(nf / cols)
    local fh = (tall or rows > 1) and 25 or 29
    local kh = K.tap(tall and 21 or 18)
    local lk = K.look()
    local ts = tall and 12 or 13
    local two = tall and ((lk and lk.width(title, ts) or K.width(title, ts)) > w)
    local th = two and 32 or tall and 22 or 20
    local names = 5
    for i = 1, nf do names = min(names, K.fit(T("settings.opt." .. st.feats[i].key), 5, (inner - (cols - 1) * 3) / cols - 4)) end

    -- (as big as the page has room for)
    local size = tall and 6.4 or 6.2
    local scale, F = K.textScale(), fitted
    if F.words == words and F.warn == warn and F.w == w and F.bh == bh and F.scale == scale then size = F.size
    else F.words, F.warn, F.w, F.bh, F.scale = words, warn, w, bh, scale end
    local body1, mods, lh, lm, sm, mh, ch
    while true do
      sm = size * 0.86
      body1 = wrap("body", words, size, inner)
      lh, lm = K.lineH(size) * 1.24, K.lineH(sm) * 1.22
      mods = warn and wrap("mods", warn, sm, inner - 19) or nil
      mh = mods and max(14, mods.n * lm + 5) or 0
      ch = PAD * 2 + body1.n * lh + (rows > 0 and 5 + rows * fh + (rows - 1) * 3 or 0) + (mods and 5 + mh or 0)
      if th + ch + 6 + kh <= bh - M * 1.4 or size <= 3.8 then break end
      size = size - 0.2
    end
    F.size = size
    local y = by + max(3, (bh - (th + ch + 6 + kh)) / 2)

    K.rise(e, 10)
    if two then
      local l1, l2 = split(title)
      word(l1, x, y + 8, ts, INK, "center", w, pe)
      if l2 then word(l2, x, y + 21, ts, INK, "center", w, pe) end
    else word(title, x, y + th * 0.42, ts, INK, tall and "center" or nil, w, pe) end
    local cy = y + th
    if not K.retro() then
      K.themeHold(true)
      K.shadow(K.R(x, cy + 2, w, ch), 9, 3, 0.3)
      K.themeHold(false)
    end
    K.glass(K.R(x, cy, w, ch), 8, 0.96)
    -- (what's on the card, settling in with the page)
    K.rise(pe, 5)
    local ly = cy + PAD
    for k = 1, body1.n do
      K.text(body1.lines[k], x + PAD, ly, size, K.UI.label, "center", inner)
      ly = ly + lh
    end
    if rows > 0 then
      ly = ly + 5
      local fw = (inner - (cols - 1) * 3) / cols
      for i = 1, nf do
        local r, c = floor((i - 1) / cols), (i - 1) % cols
        -- (an odd one out: across its row)
        local last = i == nf and c == 0 and cols == 2
        local ie = K.outCubic(max(0, min(1, (clock - st.pageAt - 0.08 - i * 0.05) / 0.25)))
        feature(st.feats[i], x + PAD + c * (fw + 3), ly + r * (fh + 3), last and inner or fw, fh, names, ie)
      end
      ly = ly + rows * fh + (rows - 1) * 3
    end
    if mods then strip(omni and RED or AMBER, mods, x + PAD, ly + 5, inner, mh, sm, lm) end
    K.settle(pe)

    local ky = cy + ch + 6
    if ask then
      local kw = tall and (w - 5) / 2 or min(84, (w - 5) / 2)
      key(K.R(x + w - kw * 2 - 5, ky, kw, kh), T("notice.no"), GREY, st.focus == A_NO, A_NO, 9)
      key(K.R(x + w - kw, ky, kw, kh), T("notice.yes"), GREEN, st.focus == A_YES, A_YES, 9)
    else
      local kw = tall and w or min(84, w)
      key(K.R(x + w - kw, ky, kw, kh), T("notice.ok"), GREEN, true, A_OK, 9)
    end
    K.settle(e)
  end

  function W.hints() return nil end
  -- (the field shows through, dimmed, the whole time)
  function W.see() return true end

  W.state = st
  return W
end
