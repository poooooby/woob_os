-- A phone call in the field (Emerald's Match Call): ours in place of the game's window. It rings as a banner near
-- the foot of the game's picture -- "Incoming call from Cindy", Accept (A) or Decline (B) -- and, taken, the banner
-- becomes a small box there, the caller's picture in it as in an earpiece's display and their words typed out.
-- Field play stands still from the ring to the end, as in the game: ours is a layer of the engine's UI stack, as the
-- game's window is.
--
-- A call the story makes (a script's `pokenavcall`: Dad, Wally, Scott, Roxanne, the rival) has no Decline: its script
-- is held until the call ends. THE RULE HERE: whatever happens, the game is told the call is over exactly once.
--   * the end of every call is `finish`: our layer off the stack first, then the game's onDone;
--   * anything of ours failing (a draw, a press, the words) hands the same call to the game's own window (`fall`), and
--     so does a call never drawn (something over the whole screen, a hook gone): nobody waits on a screen not seen;
--   * our layer taken away with the game still running the same session: the game is told; with the session gone (a
--     reset, a load) there's nobody to tell, the call just goes.
--
-- A random call's words are chosen (and what they do: a trainer asking for a rematch) as it's taken, so a declined one
-- changes nothing but the time until the next.
--
--   Fc = FieldCall(deps)   deps: K, T, engine ; on() -> the option ; now() -> seconds ; phone (src/phone.lua's model) ;
--                          se(name) ; glyph(G, id, x, y, s, a) ; area(viewport) -> the room over the touch
--                          pad (src/shell.lua's touchArea) or nil ; log(fmt, ...)
--   Fc.install() -> true   wraps the engine's call window (once per process; this instance answers)
--   Fc.start(opts, orig, trainerId) -> the call, or nil (not ours: the game's window)
--   Fc.frame(G, viewport)  drawn each frame while one is up (the shell's) ; Fc.pointer(ev) -> true: ours
--   Fc.isOpen() ; Fc.state() ; Fc.update(dt) ; Fc.input(input) ; Fc.ID
--   Fc.parse(text) -> name | nil, text    a script's words: without the "… … Beep!" and "SCOTT:" they open with

local floor, max, min, abs, sin, pi = math.floor, math.max, math.min, math.abs, math.sin, math.pi

local ID = "woob_call"
local IN, MORPH, OUT = 0.28, 0.24, 0.18     -- seconds: up from the foot, the banner into the box, down again
local GUARD = 0.35                          -- seconds a press is let go by (A held to talk, B held to run)
local RINGS, RING_GAP = 4, 1.9              -- how often it rings aloud, seconds apart
local WAIT = 0.3                            -- seconds of "..." before the first words
local UNSEEN, UNSEEN_N = 2, 90              -- seconds and updates with no draw of ours: the game's window instead
-- in the game's own pixels, on its 240 x 160 picture
local RING_W, RING_H, TALK_W, TALK_H, FOOT = 204, 36, 212, 42, 5
local SIZE, STEP = 6, 7.9
local LINES = 3
-- (the caller's tile: their picture from just over their head, a square of it this many of its pixels wide)
local HEAD, NEAR, FAR = 3, 36, 50

local C = {
  card = { 30, 31, 38 }, edge = { 255, 255, 255, 0.12 }, ink = { 255, 255, 255 }, soft = { 170, 172, 184 },
  green = { 48, 190, 86 }, red = { 240, 66, 58 }, well = { 255, 255, 255, 0.08 }, key = { 255, 255, 255, 0.28 },
}
local TINTS = { { 10, 132, 255 }, { 255, 149, 0 }, { 52, 199, 89 }, { 175, 82, 222 }, { 255, 55, 95 },
                { 48, 176, 199 }, { 88, 86, 214 }, { 230, 170, 30 } }
local UTF8 = "[%z\1-\127\194-\244][\128-\191]*"
local DOTS = "\226\128\166"                 -- (the ellipsis)
local NO_T = setmetatable({ f = string.format, list = function(l) return l end }, { __call = function(_, k) return k end })
-- (the player's own button for each, as the hints draw it: no words of its own)
local KEY_YES, KEY_NO = { { "A", "" } }, { { "B", "" } }

return function(deps)
  local K, T, engine = deps.K, deps.T or NO_T, deps.engine
  local Ph = deps.phone
  local Fc = { ID = ID, IN = IN, MORPH = MORPH, OUT = OUT, GUARD = GUARD, WAIT = WAIT, LINES = LINES }
  local cur = nil
  local Host = {}
  local acceptHit, declineHit, cardHit = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }

  local function now() return deps.now and deps.now() or os.clock() end
  local function se(name) if deps.se then pcall(deps.se, name) end end
  local function warn(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end
  local function stack() return engine("src.ui.game3.stack") end

  -- ------- the words

  -- a script's words as the game has them: "… … … … Beep!", then "SCOTT: Hiya!" (in Spanish "¡Bip!" alone, or
  -- "¡Bip, bip!": a short word or two before a name)
  function Fc.parse(text)
    text = tostring(text or ""):gsub("\r", "")
    local first, rest = text:match("^(.-)\n\n(.*)$")
    if first and first:gsub("^%s+", ""):sub(1, #DOTS) == DOTS and not first:find(":", 1, true) and rest:find("%S") then
      text = rest
    elseif first and #first <= 16 and first:sub(-1) == "!" and not first:find("[:\n]") and rest:find("^%s*[^:\n]+:%s") then
      text = rest
    end
    local name, after = text:match("^%s*([^:\n]+):%s*(.*)$")
    if name and #name <= 36 and not name:find(DOTS, 1, true) and after:find("%S") then return name, after end
    return nil, text
  end

  -- `s` in lines no wider than `w` (a word wider than one, or Japanese, by its letters)
  local function wrap(s, w, size, out)
    out = out or {}
    local line = ""
    for gap, word in s:gmatch("(%s*)(%S+)") do
      local try = line == "" and word or line .. (gap ~= "" and " " or "") .. word
      if K.width(try, size) <= w then
        line = try
      elseif K.width(word, size) <= w then
        if line ~= "" then out[#out + 1] = line end
        line = word
      else
        local lead = line ~= "" and " " or ""
        for ch in word:gmatch(UTF8) do
          if K.width(line .. lead .. ch, size) > w and line ~= "" then
            out[#out + 1] = line
            line = ch
          else
            line = line .. lead .. ch
          end
          lead = ""
        end
      end
    end
    if line ~= "" then out[#out + 1] = line end
    return out
  end
  -- the game's pages (a blank line apart; most are a line here) on screens of `most` lines: as many as go on whole,
  -- each from a new line; a line with its typed-out beginnings
  local function pagesOf(text, w, most)
    local out = {}
    local p
    for page in (text .. "\n\n"):gmatch("(.-)\n\n") do
      local lines = wrap(page, w, SIZE)
      for i = 1, #lines, most do
        local to = min(i + most - 1, #lines)
        if not p or #p + to - i + 1 > most then
          p = { n = 0 }
          out[#out + 1] = p
        end
        for j = i, to do
          local pre, k, acc = {}, 0, ""
          for ch in lines[j]:gmatch(UTF8) do
            k = k + 1
            acc = acc .. ch
            pre[k] = acc
          end
          p[#p + 1] = pre
          p.n = p.n + k
        end
      end
    end
    if #out == 0 then out[1] = { n = 3, { ".", "..", "..." } } end
    return out
  end

  -- letters a second, by the player's own text speed
  local function speedOf(s)
    local Options, Kit = engine("src.core.game3.options"), engine("src.ui.game3.rse.scene_kit")
    local ok, d = pcall(function() return Kit.textSpeedDelay(Options.textSpeed(s)) end)
    return ok and tonumber(d) and max(24, min(90, 110 / (d + 0.5))) or 46
  end

  -- ------- the end of a call, once

  local function drop(st)
    if cur == st then cur = nil end
    st.over = true
  end
  local function finish(st)
    if st.over then return end
    drop(st)
    local S = stack()
    if S and S.pop then S.pop(ID) end
    if st.opts.onDone then
      local ok, err = pcall(st.opts.onDone)
      if not ok then warn("a call's end failed: %s", tostring(err)) end
    end
  end
  -- something of ours failed: the game's own window has the same call, from where it is (words already chosen are
  -- kept: choosing them does things)
  local function fall(st, why)
    if st.over then return end
    if st.letGo then st.letGo() end
    warn("our call window failed, the game's instead: %s", tostring(why))
    drop(st)
    local S = stack()
    if S and S.pop then S.pop(ID) end
    local o = {}
    for k, v in pairs(st.opts) do o[k] = v end
    if st.chosen then o.message = function() return st.msg end end
    Fc.declined = false
    local ok, err = pcall(st.orig, o)
    if not ok then
      warn("the game's call window failed too: %s", tostring(err))
      if o.onDone then pcall(o.onDone) end
    end
  end

  -- ------- a call

  local function tintOf(name)
    local n = 0
    for i = 1, #name do n = (n * 31 + name:byte(i)) % 9973 end
    return TINTS[n % #TINTS + 1]
  end

  function Fc.isOpen() return cur ~= nil end
  function Fc.state() return cur end

  function Fc.start(opts, orig, trainerId)
    if type(opts) ~= "table" or not (Ph and stack()) then return nil end
    if deps.on and not deps.on() then return nil end
    local story = opts.text ~= nil
    if not story and type(opts.message) ~= "function" then return nil end
    local st = { opts = opts, orig = orig, story = story, phase = "ring", at = now(), rings = 0, idx = 1, full = false,
                 drawnN = 0, unseen = 0, born = now(), press = nil, shake = -10 }
    local who
    if story then
      local name
      name, st.text = Fc.parse(Ph.wordsOf(opts.text.ir, opts.text.ctx))
      who = Ph.callerNamed(opts.session, name)
    else
      who = trainerId and Ph.callerOf(opts.session, trainerId) or {}
    end
    st.name, st.desc, st.pic = who.name, who.desc, who.pic
    st.title = st.name and T.f("call.incoming", st.name) or T("call.incomingNone")
    -- (the part of it on their tile: where the person is in it, read here and not in a draw)
    local img = st.pic and Ph.picture(st.pic) or nil
    if img then
      local iw, ih = img:getDimensions()
      local x, y, w, h = Ph.bounds(st.pic)
      if not x then x, y, w, h = 0, 0, iw, ih end
      local unit = max(iw, ih) / 64
      st.side = max(NEAR * unit, min(FAR * unit, max(w, h * 0.72) + 2 * unit))
      st.picX, st.picY = x + w / 2, y - HEAD * unit
      -- (a small one's feet at the tile's foot, not over it)
      if y + h - st.picY < st.side then st.picY = y + h - st.side end
    end
    st.tint = tintOf(st.name or "?")
    st.initial = (st.name or "?"):match(UTF8) or "?"
    st.cps = speedOf(opts.session)
    st.letGo = Fc.letGo
    Fc.declined = false
    cur = st
    stack().push(ID, Host, { hideBelow = false })
    return st
  end

  local function accept(st)
    if st.phase ~= "ring" then return end
    if not st.story then
      local ok, msg = pcall(st.opts.message)
      if not ok then
        -- (no words for this caller, in the game's own window either: the call just ends)
        warn("a call has no words: %s", tostring(msg))
        Fc.declined = true
        st.phase, st.at, st.from = "out", now(), "ring"
        return
      end
      st.msg, st.chosen = msg, true
      local text = Ph.textOf(st.msg)
      local _, words = Fc.parse(text or "")
      st.text = words
    end
    st.phase, st.at, st.idx, st.full, st.pages = "talk", now(), 1, false, nil
    se("ui.confirm")
  end
  local function decline(st)
    if st.phase ~= "ring" then return end
    if st.story then
      -- (the story's: it can only be taken)
      st.shake = now()
      return se("ui.deny")
    end
    Fc.declined = true
    st.phase, st.at, st.from = "out", now(), "ring"
    se("SE_POKENAV_HANG_UP")
  end
  local function shown(st, p, t)
    if st.full then return p.n end
    return max(0, min(p.n, floor((t - st.typeAt) * st.cps)))
  end
  -- A / B / a tap: the rest of the page at once, the next one, then the end
  local function advance(st)
    local p = st.pages and st.pages[st.idx]
    if st.phase ~= "talk" or not p then return end
    local t = now()
    if shown(st, p, t) < p.n then
      st.full = true
    elseif st.idx < #st.pages then
      st.idx, st.full, st.typeAt = st.idx + 1, false, t
      se("ui.click")
    else
      st.phase, st.at, st.from = "out", t, "talk"
      se("SE_POKENAV_HANG_UP")
    end
  end

  -- every way in from the engine: ours failing is never the game's trouble
  local function guarded(fn, ...)
    local st = cur
    if not st then return nil end
    local ok, res = pcall(fn, st, ...)
    if not ok then fall(st, res) return nil end
    return res
  end

  local function step(st)
    local t = now()
    if st.phase == "out" then
      if t - st.at >= OUT then finish(st) end
      return
    end
    if st.phase == "ring" and st.rings < RINGS and t - st.born >= st.rings * RING_GAP then
      st.rings = st.rings + 1
      se("SE_POKENAV_CALL")
    end
    -- (never drawn: a screen nobody sees can't be answered)
    if st.drawnN == st.seenN then st.unseen = st.unseen + 1 else st.unseen, st.seenN, st.seenAt = 0, st.drawnN, t end
    if st.unseen >= UNSEEN_N and t - (st.seenAt or st.born) >= UNSEEN then fall(st, "it isn't being drawn") end
  end
  local function press(st, input)
    local a, b = input:wasPressed("a"), input:wasPressed("b")
    if not (a or b) then return end
    if st.phase == "ring" then
      if now() - st.at < GUARD then return end
      if a then accept(st) else decline(st) end
    elseif st.phase == "talk" and now() - st.at >= MORPH then
      advance(st)
    end
  end
  function Fc.update() guarded(step) end
  function Fc.input(input) if input then guarded(press, input) end end
  Host.update = Fc.update
  Host.handleInput = Fc.input
  function Host.draw() end                  -- (over the picture, at the window's own resolution: Fc.frame)

  -- our layer gone from under us -> the call is over too (see the top)
  local function layerGone(st)
    local S = stack()
    if S and S.has and not S.has(ID) then
      local R = engine("src.core.game3.runtime")
      local ok, s = pcall(R and R.getSession or error)
      if ok and s ~= nil and s == st.opts.session then finish(st) else drop(st) end
      return true
    end
    return false
  end

  -- ------- the drawing (nothing made in it but the pages, when their room changes)

  local function setHit(q, b)
    q[1], q[2], q[3], q[4] = K.X(b[1]), K.Y(b[2]), b[3] * K.sc, b[4] * K.sc
  end
  local function noHit(q) q[3], q[4] = 0, 0 end

  -- (the theme's hold for the calls' own colours; a draw that fails under it leaves it as it was)
  local held = false
  local function hold(on)
    if on ~= held then held = on; K.themeHold(on) end
  end
  Fc.letGo = function() hold(false) end

  -- the caller on their tile: the top of their picture, as a small display would show them
  local function portrait(st, x, y, s, a, live, t)
    local G = K.graphics()
    local retro = K.retro()
    local rad = retro and 0 or 4.5
    local b = K.R(x, y, s, s)
    hold(true)
    if live then
      -- (ringing: a ring of their colour opening out of it)
      local k = (t * 0.9) % 1
      local o = k * 3.2
      K.ring(K.R(x - o, y - o, s + o * 2, s + o * 2), rad + o, st.tint, (1 - k) * 0.8 * a, 0.8)
    end
    K.col(K.light(st.tint, 0.55), a)
    K.box("fill", b, rad)
    local img = st.pic and Ph.picture(st.pic) or nil
    K.rescissor()
    if img then
      local k = s / st.side * K.sc
      K.clip(b)
      G.setColor(1, 1, 1, a)
      G.draw(img, K.X(x + s / 2), K.Y(y), 0, k, k, st.picX, st.picY)
      K.unclip()
    else
      K.bold(st.initial, x, y + s * 0.22, s * 0.5 / K.textScale(), C.ink, "center", s, a)
    end
    if not retro then
      -- (the picture's square corners under a rounded frame in the card's own colour)
      K.ring(K.R(x - 0.9, y - 0.9, s + 1.8, s + 1.8), rad + 0.9, C.card, a, 1.9)
    end
    K.ring(b, rad, K.light(st.tint, 0.3), 0.9 * a, 0.5)
    hold(false)
  end

  local function handset(x, y, s, a, turn)
    if not deps.glyph then return end
    local G = K.graphics()
    G.push()
    G.translate(K.X(x), K.Y(y))
    G.rotate(turn or 0)
    pcall(deps.glyph, G, "phone", 0, 0, s * K.sc, a)
    G.pop()
  end

  -- one of the two buttons: the handset, the words and the player's own button for it
  local function button(st, x, y, w, h, yes, a, t)
    local b = K.R(x, y, w, h)
    local held = st.press and st.press.yes == yes and st.press.inside
    local fill = yes and C.green or C.red
    hold(true)
    fill = held and K.dark(fill, 0.18) or fill
    local lk = K.look()
    if lk then
      -- (a glossy key: what's on it goes by its face, above its lip)
      if yes then K.ring(K.R(x - 1, y - 1, w + 2, h + 2), 4.4, C.green, (0.3 + 0.5 * abs(sin(t * 3.4))) * a, 0.9) end
      h = lk.key(b, 3.4, fill, a) or h
    else
      K.col(fill, a)
      K.box("fill", b, K.retro() and 0 or h / 2)
      if yes then K.ring(b, K.retro() and 0 or h / 2, C.ink, (0.25 + 0.35 * abs(sin(t * 3.4))) * a, 0.6) end
    end
    local turn = yes and sin(t * 22) * 0.16 * max(0, sin(t * 3.3)) or 2.35
    handset(x + h / 2 + 0.8, y + h / 2, h * 0.9, a, turn)
    local word = T(yes and "call.accept" or "call.decline")
    local keys = yes and KEY_YES or KEY_NO
    local kw = st.keys and K.hintsWidth(keys) - 2 or 0
    local tx, tw = x + h + 0.8, w - h - 5.5 - kw
    local size = K.fit(word, 5, tw)
    if lk then lk.word(word, tx, y + h / 2, lk.fit(word, 5, tw), fill, nil, nil, nil, a)
    else K.bold(word, tx, y + (h - size * 1.2) / 2, size, C.ink, nil, nil, a) end
    if kw > 0 and a > 0.95 then K.hints(keys, K.R(x + w - kw - 3, y + (h - 8) / 2, kw + 2, 8), C.ink, false, C.ink, C.key) end
    hold(false)
    setHit(yes and acceptHit or declineHit, b)
  end

  -- the voice: bars that move while they talk, a low line when they're done
  local function voice(x, y, w, h, live, a, t)
    local n = 9
    local s = w / n
    K.col(C.green, (live and 0.95 or 0.5) * a)
    for i = 1, n do
      local k = live and 0.22 + 0.78 * abs(sin(t * (6.1 + i % 3 * 1.7) + i * 1.9)) * (0.55 + 0.45 * sin(pi * (i - 0.5) / n))
        or 0.16
      K.box("fill", K.R(x + (i - 1) * s, y + (h - h * k) / 2, s * 0.56, h * k), K.retro() and 0 or s * 0.28)
    end
  end

  local function drawRing(st, b, a, t)
    local s = b[4] - 10
    portrait(st, b[1] + 5, b[2] + 5, s, a, st.phase == "ring", t)
    local bw, bh, gap = 58, 12, 2.4
    -- (the keys beside the words on both buttons, or on neither: a long word or a long key's name needs the room)
    local free = bw - bh - 5.5
    st.keys = K.hintsShown() and K.width(T("call.accept"), 4.6) + K.hintsWidth(KEY_YES) - 2 <= free
      and (st.story or K.width(T("call.decline"), 4.6) + K.hintsWidth(KEY_NO) - 2 <= free)
    local bx = b[1] + b[3] - bw - 5
    if st.story then
      noHit(declineHit)
      button(st, bx, b[2] + (b[4] - bh - 2) / 2, bw, bh + 2, true, a, t)
    else
      local y = b[2] + (b[4] - bh * 2 - gap) / 2
      button(st, bx, y, bw, bh, true, a, t)
      button(st, bx, y + bh + gap, bw, bh, false, a, t)
    end
    -- (who: on one line, else two; their class under it)
    local tx = b[1] + s + 10
    local tw = bx - tx - 4
    if st.titleW ~= tw or st.titleTs ~= K.textScale() then
      st.titleW, st.titleTs = tw, K.textScale()
      local size = 6.2
      while true do
        st.lines = wrap(st.title, tw, size)
        if #st.lines <= 2 or size < 3.4 then break end
        size = size * 0.94
      end
      st.titleSize = size
    end
    local size, lh = st.titleSize, st.titleSize * 1.22 * K.textScale()
    local n = min(2, #st.lines)
    local sub = st.desc and st.desc ~= "" and st.desc or nil
    local subSize = sub and K.fit(sub, 4.6, tw) or 0
    local tall = n * lh + (sub and subSize * 1.3 * K.textScale() or 0)
    local y = b[2] + (b[4] - tall) / 2 + (lh - size * 1.22) / 2
    for i = 1, n do K.bold(st.lines[i], tx, y + (i - 1) * lh, size, C.ink, nil, nil, a) end
    if sub then K.text(sub, tx, y + n * lh + 0.4, subSize, C.soft, nil, nil, a) end
  end

  local function drawTalk(st, b, a, t)
    local s = min(34, b[4] - 10)
    portrait(st, b[1] + 5, b[2] + (b[4] - s) / 2, s, a, false, t)
    local ts = K.textScale()
    local tx, right = b[1] + s + 11, b[1] + b[3] - 6
    local w = right - tx
    if not st.pages or st.pagesW ~= w or st.pagesTs ~= ts then
      -- (its room changed: the same page as near as can be)
      local was, of = st.idx, st.pages and #st.pages or 0
      st.pages, st.pagesW, st.pagesTs = pagesOf(st.text or "", w - 3, LINES), w, ts
      if of > 0 then st.idx = max(1, min(#st.pages, floor((was - 1) * #st.pages / of) + 1)) end
      st.typeAt = st.typeAt or t + WAIT
    end
    local p = st.pages[st.idx]
    local n = shown(st, p, t)
    local talking = n < p.n and t >= st.typeAt
    -- (their name, and the voice after it)
    local name = st.name or T("call.unknown")
    local ns = K.fit(name, 5, w - 30)
    local ny = b[2] + 4.6 + (ts - 1) * 2.5
    K.bold(name, tx, ny, ns, C.green, nil, nil, a)
    voice(right - 22, b[2] + 4.2, 22, 6.4, talking, a, t)
    local y = b[2] + 12.6 + (ts - 1) * 8
    local step = STEP + (ts - 1) * SIZE * 1.2
    local left = n
    if t < st.typeAt and st.idx == 1 then
      for d = 0, 2 do
        K.col(C.soft, (0.4 + 0.6 * abs(sin(t * 6 - d * 0.7))) * a)
        K.graphics().circle("fill", K.X(tx + 2 + d * 4), K.Y(y + 4.4), 1.1 * K.sc)
      end
    end
    for j = 1, #p do
      if left <= 0 then break end
      local pre = p[j]
      K.text(pre[min(left, #pre)], tx, y + (j - 1) * step, SIZE, C.ink, nil, nil, a)
      left = left - #pre
    end
    if n >= p.n and st.phase == "talk" then
      -- (more to say, or the end)
      if st.idx < #st.pages then
        K.chevron(right - 2, b[2] + b[4] - 5 + sin(t * 6) * 0.5, 2.2, C.ink, 2, a)
      else
        K.col(C.red, a)
        K.graphics().circle("fill", K.X(right - 3), K.Y(b[2] + b[4] - 6.6), 3.7 * K.sc)
        handset(right - 3, b[2] + b[4] - 6.6, 6, a, 2.35)
      end
    end
  end

  local function draw(st, G, vp)
    local t = now()
    local scale = tonumber(vp.scale) or ((tonumber(vp.gameWidth) or 240) / 240)
    K.place(G, tonumber(vp.gameX) or 0, tonumber(vp.gameY) or 0, scale, t)
    -- (inside the picture and the window, and over a phone's own buttons)
    local x1, x2 = 0, (tonumber(vp.gameWidth) or 0) / scale
    if x2 <= 0 then x2 = 240 end
    local foot = (tonumber(vp.gameHeight) or 0) / scale
    if foot <= 0 then foot = 160 end
    if tonumber(vp.width) then x1, x2 = max(0, -K.ox / scale), min(x2, (vp.width - K.ox) / scale) end
    if tonumber(vp.height) then foot = min(foot, (vp.height - K.oy) / scale) end
    local area = deps.area and deps.area(vp) or nil
    if area then foot = min(foot, (area[2] + area[4] - K.oy) / scale) end
    local room = x2 - x1 - 6
    local big = (K.textScale() - 1) * 30
    local rw, rh, tw, th = min(RING_W, room), RING_H, min(TALK_W, room), TALK_H + big
    local w, h, k = rw, rh, 1
    local talk = st.phase == "talk" or (st.phase == "out" and st.from == "talk")
    if st.phase == "ring" then
      k = K.outCubic((t - st.at) / IN)
    elseif st.phase == "talk" then
      local m = K.outCubic((t - st.at) / MORPH)
      w, h = rw + (tw - rw) * m, rh + (th - rh) * m
    else
      if talk then w, h = tw, th end
      local o = min(1, max(0, (t - st.at) / OUT))
      k = 1 - o * o
    end
    local dx = 0
    local sh = t - st.shake
    if sh >= 0 and sh < 0.3 then dx = sin(sh * 60) * 2.4 * (1 - sh / 0.3) end
    local b = K.R((x1 + x2 - w) / 2 + dx, foot - FOOT - h + (1 - k) * (h + FOOT + 2), w, h)
    local a = min(1, k * 1.6)
    local rad = 7
    -- (the look's: night's panel in every theme, framed in the caller's colour, or a call's green)
    local lk = K.look()
    if lk then
      K.shadow(b, rad, 1.6, 0.4 * a)
      K.say(true)
      lk.call(b, 5, talk and C.green or st.tint, a)
      K.say(false)
    elseif not (a >= 0.999 and K.panel(b, "float", C.card)) then
      K.shadow(b, rad, 1.6, 0.4 * a)
      K.col(C.card, 0.97 * a)
      K.box("fill", b, rad)
      K.ring(b, rad, C.edge, a, 0.5)
    end
    setHit(cardHit, b)
    if talk then
      noHit(acceptHit)
      noHit(declineHit)
      -- (the words once the box is its size)
      local e = st.phase == "talk" and min(1, max(0, (t - st.at) / MORPH * 1.6 - 0.6)) or 1
      if w >= tw - 0.5 and h >= th - 0.5 then drawTalk(st, b, a * e, t)
      else portrait(st, b[1] + 5, b[2] + 5, min(34, b[4] - 10), a, false, t) end
    else
      drawRing(st, b, a, t)
    end
    G.setColor(1, 1, 1, 1)
    st.drawnN = st.drawnN + 1
  end

  function Fc.frame(G, vp)
    local st = cur
    if not st or layerGone(st) then return false end
    if not (G and type(vp) == "table") then return false end
    guarded(draw, G, vp)
    return true
  end

  -- a finger or the mouse (window pixels): a button as it's let go on it, anywhere on the box the words on
  local function point(st, ev)
    local x, y = tonumber(ev.x) or 0, tonumber(ev.y) or 0
    local pr = st.press
    if ev.phase == "pressed" then
      if pr or not K.inside(cardHit, x, y) then return pr ~= nil and pr.id == ev.id or nil end
      local yes
      if st.phase == "ring" then
        if K.inside(acceptHit, x, y) then yes = true elseif K.inside(declineHit, x, y) then yes = false end
      end
      st.press = { id = ev.id, yes = yes, inside = true, phase = st.phase }
      return true
    end
    if not (pr and pr.id == ev.id) then return nil end
    local q = pr.yes == true and acceptHit or (pr.yes == false and declineHit or cardHit)
    pr.inside = K.inside(q, x, y)
    if ev.phase == "released" or ev.phase == "cancelled" then
      st.press = nil
      if ev.phase == "released" and pr.inside and pr.phase == st.phase then
        if st.phase == "talk" then
          if now() - st.at >= MORPH then advance(st) end
        elseif pr.yes == true then accept(st)
        elseif pr.yes == false then decline(st) end
      end
    end
    return true
  end
  function Fc.pointer(ev)
    if not cur or type(ev) ~= "table" then return nil end
    return guarded(point, ev)
  end

  -- the engine's window: every call comes through its `start`, the story's and the trainers'
  function Fc.install()
    local Win = engine("src.ui.game3.rse.pokenav.call_window")
    if not (Win and type(Win.start) == "function") then return false end
    local w = rawget(Win, "__woobOs")
    if not w then
      w = { orig = Win.start, isOpen = Win.isOpen }
      Win.__woobOs = w
      Win.start = function(opts)
        local f = w.impl
        -- (who's calling: the shell's wrap of startCall leaves it here for a trainer's)
        local who = w.trainerId
        if f and type(opts) == "table" then
          if opts.text == nil then w.trainerId = nil end
          local ok, st = pcall(f, opts, w.orig, opts.text == nil and who or nil)
          if ok and st then return st end
          if not ok and w.failed then w.failed(st) end
        end
        return w.orig(opts)
      end
      if type(w.isOpen) == "function" then
        Win.isOpen = function()
          return (w.shown ~= nil and w.shown()) or w.isOpen()
        end
      end
    end
    w.impl, w.shown = Fc.start, Fc.isOpen
    -- (failed on the way up: nothing of it left behind for the game's to open over)
    w.failed = function(err)
      warn("our call window didn't open: %s", tostring(err))
      local S = stack()
      if cur then drop(cur) end
      if S and S.pop then pcall(S.pop, ID) end
    end
    Fc.wrap = w
    return true
  end

  Fc._wrapText, Fc._pagesOf = wrap, pagesOf  -- (tests)
  Fc._hits = function() return acceptHit, declineHit, cardHit end
  return Fc
end
