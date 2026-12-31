-- A catch's page and a Pokémon's nickname, full screen (the scene host, src/shell.lua's Sh.openScene; the model
-- ctx.scene is src/caught.lua's job). In glass over lights in the Pokémon's types' colours:
--   "dex"   after a first catch: the Pokémon popping out of its Ball's light among sparkles (its cry), a
--           "Registered" stamp, its Pokédex page (number, name, category, types, height, weight, entry),
--           the game's question -- a nickname? -- and on Yes the keyboard rising (src/keyboard.lua)
--           (any other catch: the same page stamped "Caught", with this one's level, nature, ability and item in
--           place of the entry). A catch that went to the PC says so there, before it closes
--   "name"  a nickname for a catch, an Egg, a gift: the Pokémon and the keyboard at once; a catch that went to
--           the PC says so after
--   buttons  A the words / a key, B No / Delete, Up / Down the question's Yes / No, the D-pad over the keys,
--            START to OK, SELECT the letters' page
--   touch    tap the words, Yes / No, the keys

local floor, max, min, sin, cos, abs, pi = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi

local A = { WORDS = 2101, YES = 2102, NO = 2103, KEY = 2200 }
local OUT = 0.35
local NSP = 18
-- (each type's colour: the kit's K.TYPE, set when the window is made)
local TYPE
local C = { ink = { 28, 28, 30 }, soft = { 112, 112, 120 }, faint = { 160, 160, 170 }, white = { 255, 255, 255 },
            black = { 0, 0, 0 }, accent = { 10, 132, 255 }, red = { 230, 52, 64 }, gold = { 232, 170, 28 },
            stamp = { 214, 40, 56 } }
local SOUNDS = { "SE_SELECT", "SE_FAILURE" }

return function(ctx, env)
  TYPE = env.K.TYPE
  local K, T = env.K, env.T
  local Fx, Kb = env.sceneFx, env.keyboard
  local job = ctx.scene
  local function now() return env.now and env.now() or (love and love.timer and love.timer.getTime() or 0) end
  local function se(name) if env.se then pcall(env.se, name) end end
  local rnd = love and love.math and love.math.random or math.random

  local W = { title = "" }
  if not (job and Fx and Kb) then
    function W.draw() if ctx.done then ctx.done() end end
    function W.input() return true end
    return W
  end
  if env.prewarm then pcall(env.prewarm, SOUNDS, 1) end

  local t0 = now()
  local st = { words = Fx.words(), kb = nil, kbAt = nil, outAt = nil, answer = nil, finished = false,
               cried = false, stampAt = nil, typedSeen = -1 }
  W.state = st
  local t1, t2 = job.types()
  local TOP, FOOT
  local c1, c2 = TYPE[t1] or TYPE[0], TYPE[t2 or t1] or TYPE[t1] or TYPE[0]
  local SP = { a = {}, d = {}, s = {}, at = {} }
  for i = 1, NSP do SP.a[i], SP.d[i], SP.s[i], SP.at[i] = rnd() * 2 * pi, 0.6 + rnd() * 0.6, 1 + rnd() * 1.8, rnd() * 0.5 end

  local function out(answer)
    if st.outAt then return end
    st.answer, st.outAt = answer, now()
  end
  local function openKeyboard()
    st.kb, st.kbAt = Kb.new(job.initial or "", job.max), now()
    Fx.clear(st.words)
  end

  -- (the flow: the page's words, the question; or the keyboard at once)
  if job.kind == "dex" then
    st.stampAt = t0 + 0.75
  else
    openKeyboard()
  end
  local function begin(clock)
    if job.kind ~= "dex" or st.begun then return end
    st.begun = true
    local function ask(at)
      Fx.say(st.words, job.ask(), function(yes)
        if yes then openKeyboard() else st.named(false) end
      end, at, true)
    end
    local first = job.registered()
    if not first then return ask(clock) end
    Fx.say(st.words, { first }, function() ask(now()) end, clock, false)
  end
  -- (answered: where it went, when that's the PC, then out)
  function st.named(answer)
    local pc = job.pcPages(answer or job.seed)
    st.nick = answer or nil
    if not pc then return out(answer) end
    Fx.say(st.words, pc, function() out(answer) end, now(), false)
  end

  -- (OK: the name typed; a catch sent to the PC says where it went)
  local function trimmed(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
  local function confirm()
    local name = trimmed(st.kb and st.kb.text)
    se("ui.confirm")
    if job.kind == "dex" then
      st.kb = nil
      return st.named(name ~= "" and name or false)
    end
    local nick = name ~= "" and name or job.seed
    local pc = job.pcPages(nick)
    st.kb = nil
    if pc then
      Fx.say(st.words, pc, function() out(nick) end, now(), false)
    else
      out(nick)
    end
  end
  local function key(k)
    local res = Kb.type(st.kb, k, now())
    if res == "ok" then return confirm() end
    if res == "full" or res == "empty" then se("ui.deny") else se("ui.key") end
  end

  local function step(clock)
    if not st.finished and not job.alive() then
      -- (the game let its screen go: ours too, quietly)
      st.finished = true
      job.abandon()
      if ctx.done then ctx.done() end
      return
    end
    if job.kind == "dex" and not st.cried and clock - t0 >= 0.45 then
      st.cried = true
      job.cry()
    end
    if clock - t0 >= 1.1 then begin(clock) end
    if st.outAt and not st.finished and clock - st.outAt >= OUT then
      st.finished = true
      local answer = st.answer
      if ctx.done then ctx.done(function() job.finish(answer) end) else job.finish(answer) end
    end
  end

  -- ------- input

  function W.input(input, nav)
    local clock = now()
    step(clock)
    if st.outAt or st.finished then return true end
    local kb = st.kb
    if kb then
      if nav then
        if nav.left then Kb.nav(kb, -1, 0) elseif nav.right then Kb.nav(kb, 1, 0)
        elseif nav.up then Kb.nav(kb, 0, -1) elseif nav.down then Kb.nav(kb, 0, 1) end
      end
      if input:wasPressed("a") then key(kb.cur)
      elseif input:wasPressed("b") then
        if Kb.back(kb, clock) == "empty" then se("ui.deny") else se("ui.key") end
      elseif input:wasPressed("start") then Kb.toOk(kb) se("ui.move")
      elseif input:wasPressed("select") then Kb.toggle(kb) se("ui.key") end
      return true
    end
    local w = st.words
    if w.pages and w.ask and Fx.waiting(w, clock) then
      -- (one over the other, or side by side on a tall screen)
      if nav and (nav.up or nav.down or nav.left or nav.right) then
        w.sel = w.sel == 1 and 2 or 1
        se("ui.move")
      end
      if input:wasPressed("a") then se(w.sel == 1 and "ui.confirm" or "ui.back") Fx.choice(w, w.sel == 1)
      elseif input:wasPressed("b") then se("ui.back") Fx.choice(w, false) end
      return true
    end
    if input:wasPressed("a") or input:wasPressed("b") then
      if not w.pages and job.kind == "dex" then begin(clock) Fx.press(w, clock) else Fx.press(w, clock) end
    end
    return true
  end

  function W.tap(arg)
    local clock = now()
    if st.outAt or st.finished then return end
    if st.kb then
      if type(arg) == "number" and arg > A.KEY and arg <= A.KEY + Kb.keys(st.kb) then key(arg - A.KEY) end
      return
    end
    if arg == A.YES then se("ui.confirm") return Fx.choice(st.words, true) end
    if arg == A.NO then se("ui.back") return Fx.choice(st.words, false) end
    if arg == A.WORDS then
      if not st.begun then begin(clock) end
      Fx.press(st.words, clock)
    end
  end

  function W.hints() return nil end
  -- (the keyboard up: no touch pad over it -- its own keys are the way to type)
  function W.noPad() return st.kb ~= nil end
  function W.close()
    if not st.finished then
      st.finished = true
      job.abandon()
    end
  end

  -- ------- drawing

  -- (the types' names: looked up once)
  local function typeName(id)
    if not id then return "" end
    local k = "type." .. tostring(id)
    return T.has and T.has(k) and T(k) or ""
  end
  local names = { [t1 or 0] = typeName(t1) }
  if t2 then names[t2] = typeName(t2) end
  local function typeChip(id, x, y, h)
    local name = names[id] or ""
    local bw = K.typeBadge(name, TYPE[id] or TYPE[0], x, y, h)
    if bw then return bw end
    local tw = K.width(name, h * 0.62) + h * 1.2
    local c = TYPE[id] or TYPE[0]
    local r = K.R(x, y, tw, h)
    K.col(c, 0.92)
    K.box("fill", r, h / 2)
    if env.typeArt then pcall(env.typeArt.type, id, x + h * 0.55, y + h / 2, h * 0.66, 0, C.white, 0.95) end
    K.bold(name, x + h * 0.95, y + h * 0.17, h * 0.62, C.white)
    return tw
  end

  -- (the backdrop's colours: made once)
  TOP, FOOT = K.light(c1, 0.18), K.dark(K.mix(c1, c2, 0.6), 0.3)
  local MID = K.light(c2, 0.5)

  -- the stage behind it: its type's pictures drifting over the colours, slow rays and a light from behind it,
  -- a Poké Ball's outline turning there, a glass floor under its feet
  local function stage(b, cx, cy, size, clock)
    local G = K.graphics()
    local fa = min(1, max(0, (clock - t0) / 0.5))
    if env.typeArt then
      pcall(env.typeArt.scatter, "type", t1, b, clock, C.white, 0.16 * fa)
      K.rescissor()
    end
    K.glow(cx, cy, b[3] * 0.55, b[4] * 0.7, MID, 0.35 * fa)
    G.setBlendMode("add")
    Fx.rays(cx, cy, max(b[3], b[4]) * 1.2, 18, clock * 0.06, C.white, 0.06 * fa, 0.1)
    G.setBlendMode("alpha")
    Fx.glow(cx, cy, size * 0.9, size * 0.9, C.white, 0.2 * fa)
    -- (the Ball: its ring, its band either side of the button, the button's ring)
    local R = size * 0.78
    local X0 = K.X(cx)
    K.ballMark(cx, cy, R, clock * 0.12, C.white, 0.22 * fa)
    -- (the floor: a disc of glass, lit along its far edge)
    local fy = cy + size * 0.43
    Fx.lit(C.white, 0.22 * fa)
    G.ellipse("fill", X0, K.Y(fy), size * 0.5 * K.sc, size * 0.12 * K.sc)
    Fx.lit(C.white, 0.45 * fa)
    G.setLineWidth(max(1, 0.5 * K.sc))
    G.ellipse("line", X0, K.Y(fy), size * 0.5 * K.sc, size * 0.12 * K.sc)
  end

  -- the Pokémon: on a light in its colours, out of its Ball with a pop, sparkles round it
  local function hero(cx, cy, size, clock)
    local G = K.graphics()
    local t = clock - t0
    local pop = job.kind == "dex" and K.outBack(min(1, max(0, (t - 0.25) / 0.45))) or K.outBack(min(1, t / 0.35))
    local fa = min(1, max(0, t / 0.3))
    K.glow(cx, cy, size * 0.95, size * 0.85, c1, 0.55 * fa)
    Fx.glow(cx, cy + size * 0.1, size * 0.7, size * 0.6, C.white, 0.35 * fa)
    -- (the Ball's flash: a ring opening as it comes out)
    if job.kind == "dex" and t < 0.9 then
      local rt = max(0, (t - 0.2) / 0.7)
      if rt > 0 and rt < 1 then
        G.setBlendMode("add")
        Fx.lit(C.white, (1 - rt) * 0.9)
        G.setLineWidth(max(1, 3 * (1 - rt) * K.sc))
        G.circle("line", K.X(cx), K.Y(cy), size * (0.2 + 0.7 * K.outCubic(rt)) * K.sc)
        G.setBlendMode("alpha")
      end
    end
    K.col(C.black, 0.14 * fa)
    G.ellipse("fill", K.X(cx), K.Y(cy + size * 0.42), size * 0.28 * K.sc, size * 0.06 * K.sc)
    local breathe = 1 + sin(clock * 2.2) * 0.012
    -- (a picture that says where its feet are: on the floor)
    local pic = job.pic()
    local fy = cy + max(0, (pic and pic.foot or 0) - 0.05) * size
    Fx.pic(pic, cx, fy, size, max(0.01, pop) * breathe, 1, 1, 1, fa, false)
    local wa = job.kind == "dex" and max(0, 1 - (t - 0.25) / 0.5) or 0
    if wa > 0 then Fx.pic(pic, cx, fy, size, max(0.01, pop), 1, 1, 1, min(1, wa), true) end
    -- (sparkles: a burst as it comes out, then a few winking; gold for a shiny)
    for i = 1, NSP do
      local tt = t - 0.3 - SP.at[i]
      if tt > 0 then
        local a, d
        if tt < 0.8 then
          a, d = 1 - tt / 0.8, SP.d[i] * (0.4 + 0.6 * K.outCubic(tt / 0.8))
        else
          a, d = max(0, sin((tt * 0.9 + SP.at[i] * 3) * pi)) * (job.shiny and 0.9 or 0.45), SP.d[i]
        end
        if a > 0.02 then
          local x, y = cx + cos(SP.a[i]) * size * 0.62 * d, cy + sin(SP.a[i]) * size * 0.5 * d
          K.glow(x, y, SP.s[i] * 2, SP.s[i] * 2, job.shiny and C.gold or c2, a * 0.4)
          Fx.star(x, y, SP.s[i] * (0.6 + 0.4 * a), job.shiny and C.gold or C.white, a, tt * 2)
        end
      end
    end
    -- (its Ball, at its foot)
    if job.ball and env.itemIcon and fa > 0.5 then
      pcall(env.itemIcon, job.ball, cx + size * 0.32, cy + size * 0.28, 7, K.getFade())
      K.rescissor()
    end
  end

  -- (the page's height for its words at this width: the card no taller than they are)
  local facts = job.facts
  local function pageNeed(w, noDesc)
    local info = job.info
    local g = (K.textScale() - 1) * 2
    local pw = w - 10
    local need = 4 + K.fit(job.name, 6.4, pw) * 1.25 + g + 6.4 + 3 + g + 4
    if info and info.numText then need = need + 4.6 + g end
    if info and info.category and info.category ~= "" then need = need + 5.4 + g end
    if facts then return need + #facts.rows * (5.2 + g) end
    if info and (info.heightText or info.weightText) then need = need + 10.4 + g * 2 end
    if not noDesc and info and info.description and info.description ~= "" then
      local lines = math.ceil(K.width(info.description, 3.7) * 1.1 / pw)
      need = need + 2.2 + lines * K.lineH(3.7) * 1.05
    end
    return need
  end
  -- the page: number and name, category, types, height and weight, the entry
  local function page(x, y, w, h, clock, noDesc)
    local info = job.info
    local e = K.outCubic((clock - t0 - 0.55) / 0.4)
    if e <= 0 then return end
    local f0 = K.getFade()
    K.setFade(f0 * e)
    local b = K.R(x + (1 - e) * 8, y, w, h)
    K.glass(b, 6, 0.86)
    K.scissor(b)
    local px, py, pw = b[1] + 5, b[2] + 4, w - 10
    local g = (K.textScale() - 1) * 2
    if info and info.numText then
      K.text(info.numText, px, py, 3.8, C.soft)
      py = py + 4.6 + g
    end
    local typed = st.kb and st.kb.text
    local shown = st.nick or typed and typed ~= "" and typed or job.name
    local ns = K.fit(shown, 6.4, pw)
    K.bold(shown, px, py, ns, C.ink)
    py = py + ns * 1.25 + g
    if info and info.category and info.category ~= "" then
      K.text(info.category, px, py, 4, C.soft)
      py = py + 5.4 + g
    end
    local tx = px
    local ch = 6.4
    tx = tx + typeChip(t1, tx, py, ch) + 2
    if t2 then tx = tx + typeChip(t2, tx, py, ch) + 2 end
    -- (beside the types: the stamp has the card's top corner)
    if facts and facts.levelText then
      K.bold(facts.levelText, px, py + 0.8, K.fit(facts.levelText, 4.6, max(6, px + pw - tx)), C.ink, "right", pw)
    end
    py = py + ch + 3 + g
    if facts then
      for _, r in ipairs(facts.rows) do
        local kw = min(pw * 0.42, K.width(r.label, 3.6) + 3)
        K.text(r.label, px, py + 0.4, K.fit(r.label, 3.6, kw - 1), C.soft)
        K.bold(r.value, px + kw, py, K.fit(r.value, 4.2, pw - kw), C.ink)
        py = py + 5.2 + g
      end
      K.scissor()
      K.setFade(f0)
      return
    end
    if info and (info.heightText or info.weightText) then
      local half = pw / 2
      K.text(T("caught.height"), px, py, 3.4, C.soft)
      K.text(T("caught.weight"), px + half, py, 3.4, C.soft)
      py = py + 4.2 + g
      K.bold(info.heightText or "?", px, py, 4.4, C.ink)
      K.bold(info.weightText or "?", px + half, py, 4.4, C.ink)
      py = py + 6.2 + g
    end
    if not noDesc and info and info.description and info.description ~= "" then
      K.col(C.ink, 0.1)
      K.graphics().rectangle("fill", K.X(px), K.Y(py), pw * K.sc, max(1, 0.25 * K.sc))
      py = py + 2.2
      K.text(info.description, px, py, 3.7, C.ink, "left", pw)
    end
    K.scissor()
    K.setFade(f0)
  end

  -- ("Registered": a stamp landing on the page's corner)
  local function stamp(x, y, clock)
    if not st.stampAt or clock < st.stampAt then return end
    local k = min(1, (clock - st.stampAt) / 0.28)
    local s = 1.6 - 0.6 * K.outBack(k)
    local label = T(job.first == false and "caught.title" or "caught.stamp")
    -- (laid out at one size and grown by the transform: a font made at every size it passes through was a stutter)
    local fs = 4.4
    local sw = K.width(label, fs) + 8
    local sh = 8.5
    local G = K.graphics()
    G.push()
    G.translate(K.X(x), K.Y(y))
    G.rotate(-0.16)
    G.scale(s, s)
    G.translate(-K.X(x), -K.Y(y))
    local r = K.R(x - sw / 2, y - sh / 2, sw, sh)
    K.col(C.stamp, 0.92 * min(1, k * 2))
    K.box("fill", r, 2)
    K.ring(K.R(r[1] + 0.9, r[2] + 0.9, r[3] - 1.8, r[4] - 1.8), 1.5, C.white, 0.8, 0.35)
    K.bold(label, r[1], r[2] + (sh - fs * 1.2) / 2, fs, C.white, "center", sw)
    G.pop()
  end

  -- upright: the Pokémon, its card, the words and their Yes / No as one group in the middle of the screen, laid out
  -- once for all of it -- the keyboard takes the words' place, and nothing over it moves
  local G9 = { size = 0, top = 0, card = 0, noDesc = false, keep = false }
  local function group(y, w, h, bh, kbTop)
    local dex = job.kind == "dex"
    local rest = (dex and 3 or 0) + 4 + bh + 3 + Fx.belowH()
    G9.noDesc = false
    G9.card = dex and pageNeed(w - 12) or 0
    local size = min(w * 0.66, 84, h - 12 - G9.card - rest)
    if dex and size < 56 then
      G9.noDesc = true
      G9.card = pageNeed(w - 12, true)
      size = min(w * 0.66, 84, h - 12 - G9.card - rest)
    end
    -- (clear of the keyboard, its title over it)
    size = min(size, kbTop - 3 - y - 12)
    if size < 34 then return false end
    local top = dex and y + 12 + (h - 16 - size - G9.card - rest) / 2 or y + 12 + (kbTop - 3 - y - 12 - size) / 2
    -- (up a little when that keeps the card over the keyboard)
    local over = kbTop - 3 - (dex and G9.card + 3 or 0) - size
    G9.keep = dex and over >= y + 11
    if G9.keep then top = min(top, over) end
    G9.size, G9.top = size, max(y + 4, min(top, kbTop - 3 - size))
    return true
  end

  -- (where the Pokémon stands: gliding there when the page gives way to the keyboard)
  local mv = {}
  st.place = mv
  local function glide(cx, cy, size, w, h, clock)
    if mv.w ~= w or mv.h ~= h then
      mv.w, mv.h, mv.cx, mv.cy, mv.size = w, h, cx, cy, size
    else
      local dt = min(0.05, max(0, clock - mv.at))
      mv.cx, mv.cy = K.approach(mv.cx, cx, dt, 14), K.approach(mv.cy, cy, dt, 14)
      mv.size = K.approach(mv.size, size, dt, 14)
    end
    mv.at = clock
    return mv.cx, mv.cy, mv.size
  end

  function W.draw(body, clock, portrait)
    clock = now()
    step(clock)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local b = K.R(x, y, w, h)
    -- (the Pokémon's own colours: its first type's light at the top, its second's, deeper, at the foot)
    K.grad(b, 0, TOP, FOOT)
    K.stripes(b, clock, FOOT, 0.3)
    local bh = Fx.bubbleH()
    local kbW = min(w - 8, 236)
    local kbH = Kb.height(kbW)
    local kbK = 0
    if st.kb then kbK = K.outCubic((clock - st.kbAt) / 0.3) end
    local foot = y + h - 4 - (st.kb and kbH * kbK + 2 or bh + 3)
    local narrow = portrait or w < 200
    local kbTop = y + h - 3 - kbH
    local tall = narrow and group(y, w, h, bh, kbTop)
    local showPage = job.kind == "dex" and (not st.kb or tall and (G9.keep or kbK < 1))
    -- (the Pokémon: beside its page when there's room, alone in the middle when the keyboard's up)
    local cx, cy, size
    if tall then
      size = G9.size
      cx, cy = x + w / 2, G9.top + size / 2
    elseif showPage and not narrow then
      size = min(foot - y - 8, w * 0.38, 86)
      cx, cy = x + w * 0.27, y + (foot - y) / 2 + 2
    elseif showPage then
      size = min((foot - y) * 0.42, w * 0.6, 70)
      cx, cy = x + w / 2, y + 4 + size / 2
    else
      size = min(foot - y - 16, w * 0.5, 80)
      cx, cy = x + w / 2, y + 12 + (foot - y - 12) / 2
    end
    cx, cy, size = glide(cx, cy, size, w, h, clock)
    stage(b, cx, cy, size, clock)
    -- (a nickname: whose, over the Pokémon, white on a dark pill: it reads on any colour)
    if st.kb or not showPage then
      local title = job.title or job.name
      local ts = K.fit(title, 5, w - 24)
      local tw = K.width(title, ts) + 10
      local tb = K.R(x + (w - tw) / 2, tall and max(y + 3, G9.top - 8) or y + 3, tw, ts * 1.2 + 3.4)
      K.col(C.black, 0.32)
      K.box("fill", tb, tb[4] / 2)
      K.bold(title, tb[1], tb[2] + 1.7, ts, C.white, "center", tw)
    end
    hero(cx, cy, size, clock)
    if showPage and tall then
      local f0 = K.getFade()
      if st.kb and not G9.keep then K.setFade(f0 * (1 - kbK)) end
      local py = G9.top + G9.size + 3
      page(x + 6, py, w - 12, G9.card, clock, G9.noDesc)
      stamp(x + w - 22, py + 3, clock)
      K.setFade(f0)
    elseif showPage then
      -- (clear of the question's Yes / No over the words; the entry left out rather than cut off when it can't fit)
      local pfoot = st.words.ask and foot - Fx.choiceH() or foot
      if narrow then
        local py = cy + size / 2 + 3
        local pw = w - 12
        local noDesc = pageNeed(pw) > pfoot - py
        page(x + 6, py, pw, min(pfoot - py, pageNeed(pw, noDesc)), clock, noDesc)
        stamp(x + w - 22, py + 3, clock)
      else
        local px = x + w * 0.52
        local pw = x + w - 6 - px
        local noDesc = pageNeed(pw) > pfoot - y - 8
        local ph = min(pfoot - y - 8, pageNeed(pw, noDesc))
        local py = max(y + 6, min(pfoot - 2 - ph, cy - ph / 2))
        page(px, py, pw, ph, clock, noDesc)
        stamp(x + w - 24, py + 4, clock)
      end
    end
    -- the words, or the keyboard rising
    if st.kb then
      local ky = y + h - 3 - kbH * kbK
      Kb.draw(st.kb, x + (w - kbW) / 2, ky, kbW, clock, A.KEY, T("kb.ok"), job.seed ~= "" and job.seed or nil)
    else
      if st.words.pages and not st.words.ask then K.addHit(K.R(x, y, w, tall and h or foot - y), "win", A.WORDS) end
      local by = tall and G9.top + G9.size + (job.kind == "dex" and G9.card + 3 or 0) + 4 or y + h - bh - 3
      Fx.bubble(st.words, K.R(x + 6, by, w - 12, bh), clock, A.WORDS, A.YES, A.NO, tall)
    end
    -- (in from white -- the Ball's flash -- or black; out to black)
    local fade = 1 - min(1, (clock - t0) / 0.3)
    if fade > 0 then
      Fx.lit(job.kind == "dex" and C.white or C.black, fade)
      K.box("fill", b)
    end
    if st.outAt then
      K.col(C.black, min(1, (clock - st.outAt) / OUT))
      K.box("fill", b)
    end
  end

  return W
end
