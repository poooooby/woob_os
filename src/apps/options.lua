-- The OPTIONS screen, modern (src/options_screen.lua the model: ctx.menu for the game's OPTIONS, full screen; ctx.scene
-- for a mod's own page opened where the mod manager would, on the scene host). Glass rows over soft lights: each
-- option's whole name, its control at the right -- a switch for on / off, the value between arrows for a choice,
-- a chevron for a page -- a row another mod put at the top tagged with that mod's name, a mod's options as a tree
-- (an option shown while another has a value, indented under it with a line to it), and the chosen option's
-- description in a card along the foot.
--   buttons  Up / Down an option, Left / Right its value, A to change it or open it, B / START back (out at the top)
--   touch    tap an option (a switch flips, a page opens), its arrows for the value, < back; drag or wheel to scroll
-- MODS (src/mods_screen.lua the model, kind "mods") in the same window: its rows under a divider for each section
-- (row.section), a mod's badge and the word on where it stands under its name (row.badge, row.sub), A on a mod its
-- page (row.open) while its switch flips; the manager's questions on a sheet (OK, or Cancel / OK).

local floor, max, min, abs, sin = math.floor, math.max, math.min, math.abs, math.sin

local A = { ROW = 3000, DEC = 3200, INC = 3400, BACK = 3600, KEY = 3700, SCRIM = 3690, SHEET = 3680, CLR = 3800 }
local M, TOP_H = 4, 15
local C = {
  ink = { 28, 28, 30 }, soft = { 112, 112, 120 }, faint = { 160, 160, 170 }, white = { 255, 255, 255 },
  accent = { 10, 132, 255 }, green = { 52, 199, 89 }, track = { 120, 120, 128, 0.32 }, line = { 120, 124, 140, 0.45 },
  red = { 255, 59, 48 }, black = { 0, 0, 0 },
}
-- (each mod's tag its own colour: from its name)
local TAGS = { { 175, 82, 222 }, { 255, 149, 0 }, { 48, 176, 199 }, { 255, 45, 85 }, { 88, 86, 214 }, { 52, 199, 89 } }
local SOUNDS = { "SE_SELECT" }

return function(ctx, env)
  local K, T = env.K, env.T
  local Os = env.optionsScreen
  local Mm = env.modsScreen
  local Ct = env.controlsScreen
  local model = ctx.menu or ctx.scene
  local function now() return env.now and env.now() or (love and love.timer and love.timer.getTime() or 0) end
  local function se(name) if env.se then pcall(env.se, name) end end
  local W = { title = "" }
  if not (model and Os) then
    function W.draw() if ctx.done then ctx.done() end end
    function W.input() return true end
    return W
  end
  if env.prewarm then pcall(env.prewarm, SOUNDS, 1) end
  local ectx = model.ctx or {}
  local Kb = env.keyboard

  local st = { pages = {}, kb = nil, toast = nil, toastAt = -10, t0 = now(), valuesAt = -1 }
  W.state = st
  local function page() return st.pages[#st.pages] end
  -- (moving between pages: the one opened comes in as a drawer over the one it came from, which darkens; back the
  -- same backwards. st.other: the page under it / the one leaving. A value changed swipes across (st.swipe), the
  -- row answered flashes (st.flash))
  st.turn = K.newTurn and K.newTurn() or nil
  st.swipe = { key = nil, page = nil, from = "", dir = 1, at = -10, dur = 0.15 }
  st.flash = { key = nil, page = nil, at = -10, dur = 0.12 }
  local function keyOf(r) return r and (r.id or r.label) or nil end
  local function flash(p, r)
    local f = st.flash
    f.key, f.page, f.at, f.dur = keyOf(r), p, now(), K.pace and K.pace("pop") or 0.12
  end

  -- (a row's words, kept: the engine's own value() builds a new string each time it's asked -- asked when the
  -- page shows, after a change, and twice a second)
  local function refresh(p)
    p = p or page()
    if not p then return end
    for _, r in ipairs(p.rows) do
      if r.reset then r.valueText = nil
      elseif r.binds then
        -- (CONTROLS: the key and the controller button it's on, and whether that's the player's own doing)
        local ok, key, pad, set = pcall(r.binds)
        r.keyText, r.padText, r.isSet = ok and key or nil, ok and pad or nil, ok and set == true
      elseif r.value then
        local ok, v = pcall(r.value, ectx)
        r.valueText = ok and v ~= nil and Os.sentence(tostring(v)) or nil
        if r.on then
          local okO, yes = pcall(r.on)
          r.isOn = okO and yes == true
        elseif r.kind == "toggle" then
          r.isOn = r.valueText ~= nil and r.valueText:upper() == "ON"
        end
      end
    end
    st.valuesAt = now()
  end
  local function push(p)
    p.cur = p.cur or 1
    p.top = p.top or 0
    p.shown = p.shown or 0
    p.at = now()
    local under = page()
    st.pages[#st.pages + 1] = p
    refresh(p)
    if under and st.turn then
      -- (over another page: the drawer; its rows already in place as it comes)
      p.at = p.at - 1
      st.other = under
      K.turn(st.turn, 1, now(), "push")
    end
  end
  local function openPage(title, rows)
    push({ title = Os.sentence(title), rows = Os.pageRows(ectx, rows) })
    se("ui.click")
  end
  -- (a page made again -- MODS' after a change -- the cursor kept on the same row)
  local function rebuild(p)
    if not (p and p.rebuild) then return end
    local id = p.rows[p.cur] and p.rows[p.cur].id
    pcall(p.rebuild)
    for i, x in ipairs(p.rows) do if x.id == id then p.cur = i end end
    p.cur = max(1, min(p.cur, #p.rows))
  end
  -- (what a model's rows reach in the window: MODS' pages, questions, notes)
  local finish, step
  local ui = {}
  function ui.push(p)
    push(p)
    se("ui.click")
  end
  function ui.ok(text) st.sheet = { text = tostring(text or ""), at = now(), sel = 1 } end
  function ui.confirm(text, yes) st.sheet = { text = tostring(text or ""), yes = yes, at = now(), sel = 2 } end
  function ui.toast(text) st.toast, st.toastAt = tostring(text or ""), now() end
  function ui.close() if finish then finish() end end
  W.ui = ui
  function ui.refresh()
    for _, p in ipairs(st.pages) do rebuild(p) end
    refresh()
  end
  -- (WoobOS's own row at the top: its page here, not through the mod manager)
  function W.openMod(modId)
    local p = Os.modPage(modId, model.game or ectx.game)
    if not p then return false end
    push(p)
    se("ui.click")
    return true
  end
  -- (MODS asked for from OPTIONS: its pages here)
  function W.openMods(mm)
    if not (mm and mm.top) then return false end
    local ok, p = pcall(mm.top, ui)
    if not (ok and p) then return false end
    st.mods = mm
    push(p)
    se("ui.click")
    return true
  end
  -- (CONTROLS asked for from OPTIONS: src/controls_screen.lua's page here)
  function W.openControls(p)
    if type(p) ~= "table" or type(p.rows) ~= "table" then return false end
    p.ui = ui
    push(p)
    se("ui.click")
    return true
  end
  if model.kind == "options" then
    local top = model.build(openPage, ui)
    top.title = T("opt.title")
    push(top)
    Os.inWindow = W.openMod
    if Mm then Mm.inWindow = W.openMods end
    if Ct then Ct.inWindow = W.openControls end
  elseif model.kind == "mods" then
    st.mods = model
    push(model.top(ui))
  else
    push(model.page)
  end

  -- (a page left behind: what it kept for then -- CONTROLS' map handed to the live input)
  local function left(p) if p and p.leave then pcall(p.leave) end end
  local function leftAll()
    for i = #st.pages, 1, -1 do left(st.pages[i]) end
    if Os.inWindow == W.openMod then Os.inWindow = nil end
    if Mm and Mm.inWindow == W.openMods then Mm.inWindow = nil end
    if Ct and Ct.inWindow == W.openControls then Ct.inWindow = nil end
  end
  finish = function()
    leftAll()
    if ctx.done then ctx.done() end
  end
  local function back()
    se("ui.back")
    if #st.pages > 1 then
      local leaving = page()
      st.pages[#st.pages] = nil
      left(leaving)
      rebuild(page())
      refresh()
      if st.turn then
        st.other = leaving
        K.turn(st.turn, -1, now(), "back")
      end
      return
    end
    finish()
  end

  -- (a value changed: saved, a mod's tree made again with the cursor on the same option)
  local function changed(p, r, persisted)
    if persisted and model.persist then model.persist() end
    if p.rebuild then
      local id = r and r.id
      p.rebuild()
      for i, x in ipairs(p.rows) do if x.id == id then p.cur = i end end
      p.cur = max(1, min(p.cur, #p.rows))
    end
    refresh(p)
  end
  function step(p, r, dir, sure)
    if not (r and r.step) then return false end
    -- (the game's own touch pad, turned off by somebody with nothing else to play with: asked first)
    if r.id == "touchControls" and not sure and env.padSetting and env.padSetting() ~= false and env.hintKeys
      and env.hintKeys.touchOnly() then
      ui.confirm(T("touch.hideAsk"), function() step(p, r, dir, true) end)
      return true
    end
    local was, key = r.valueText, keyOf(r)
    local ok, res = pcall(r.step, ectx, dir)
    if not ok then return false end
    se(r.kind == "toggle" and "ui.toggle" or "ui.option")
    if r.kind == "toggle" and env.haptic then env.haptic("select") end
    changed(p, r, res == true)
    -- (its words changed: the old ones swiped out the way it was turned, the new ones in after them)
    local nr = p.rows[p.cur]
    if was and nr and keyOf(nr) == key and nr.valueText and nr.valueText ~= was and nr.kind ~= "toggle" then
      local sw = st.swipe
      sw.key, sw.page, sw.from, sw.dir, sw.at = key, p, was, (dir or 1) < 0 and -1 or 1, now()
      sw.dur = K.pace and K.pace("swipe") or 0.15
    end
    return true
  end
  local function activate(p, r)
    if not r then return end
    if r.reset then
      pcall(r.activate)
      changed(p, r, false)
      st.toast, st.toastAt = T("opt.restored"), now()
      se("ui.confirm")
      return
    end
    -- (CONTROLS: the next key or button pressed is this one's)
    if r.kind == "bind" and r.capture then
      flash(p, r)
      se("ui.click")
      r.capture()
      return
    end
    if r.kind == "text" and Kb then
      st.kb = Kb.new(r.valueText or "", r.maxLen or 7)
      st.kbRow, st.kbAt = r, now()
      se("ui.click")
      return
    end
    -- (a mod: its own page)
    if r.open then
      flash(p, r)
      local ok, np = pcall(r.open)
      if ok and np then ui.push(np) end
      return
    end
    if r.activate then
      flash(p, r)
      se("ui.confirm")
      local ok, err = pcall(r.activate, ectx)
      if not ok and env.log then pcall(env.log, "an OPTIONS row: %s", tostring(err)) end
      Os.lendShaderLayer()
      if p.rebuild and page() == p then rebuild(p) end
      refresh()
      return
    end
    step(p, r, 1)
  end

  -- (the sheet: OK, or Cancel / OK)
  local function sheetAnswer(yes)
    local sh = st.sheet
    st.sheet = nil
    se(yes and "ui.confirm" or "ui.back")
    if yes and sh and sh.yes then
      local ok, err = pcall(sh.yes)
      if not ok and env.log then pcall(env.log, "a MODS answer: %s", tostring(err)) end
    end
    ui.refresh()
  end

  -- ------- input

  local function keyboardInput(input, nav)
    local kb = st.kb
    if nav then
      if nav.left then Kb.nav(kb, -1, 0) elseif nav.right then Kb.nav(kb, 1, 0)
      elseif nav.up then Kb.nav(kb, 0, -1) elseif nav.down then Kb.nav(kb, 0, 1) end
    end
    local function done(text)
      local p, r = page(), st.kbRow
      st.kb, st.kbRow = nil, nil
      if text and r and r.setText then
        pcall(r.setText, text)
        changed(p, r, false)
      end
    end
    if input:wasPressed("a") then
      local res = Kb.type(kb, kb.cur, now())
      if res == "ok" then se("ui.confirm") return done(kb.text) end
      se(res == "full" and "ui.deny" or "ui.key")
    elseif input:wasPressed("b") then
      if Kb.back(kb, now()) == "empty" then st.kb, st.kbRow = nil, nil end
      se("ui.key")
    elseif input:wasPressed("start") then Kb.toOk(kb)
    elseif input:wasPressed("select") then Kb.toggle(kb) end
  end

  function W.input(input, nav)
    if st.kb then
      keyboardInput(input, nav)
      return true
    end
    if st.sheet then
      local sh = st.sheet
      if nav and (nav.left or nav.right) and sh.yes then
        sh.sel = nav.left and 1 or 2
        se("ui.move")
      elseif input:wasPressed("a") then
        sheetAnswer(sh.yes == nil or sh.sel == 2)
      elseif input:wasPressed("b") then
        sheetAnswer(false)
      end
      return true
    end
    local p = page()
    if not p then return true end
    -- (CONTROLS waiting for a press: nothing here answers a button -- the press is the answer -- nor the frame
    -- after it's taken)
    if p.busy and p.busy() then
      st.wasBusy = true
      return true
    end
    if st.wasBusy then
      st.wasBusy = false
      return true
    end
    local n = #p.rows
    if nav and nav.up and n > 0 then
      p.cur = p.cur > 1 and p.cur - 1 or n
      se("ui.move")
    elseif nav and nav.down and n > 0 then
      p.cur = p.cur < n and p.cur + 1 or 1
      se("ui.move")
    elseif nav and (nav.left or nav.right) then
      step(p, p.rows[p.cur], nav.left and -1 or 1)
    elseif input:wasPressed("a") then
      activate(p, p.rows[p.cur])
    elseif input:wasPressed("select") and p.rows[p.cur] and p.rows[p.cur].select then
      -- (CONTROLS: this one back as it came)
      pcall(p.rows[p.cur].select)
      flash(p, p.rows[p.cur])
      se("ui.confirm")
      refresh(p)
    elseif input:wasPressed("start") and p.start then
      se("ui.confirm")
      p.start(ui)
    elseif input:wasPressed("b") or input:wasPressed("start") then
      back()
    end
    return true
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if st.kb then
      if arg == A.SCRIM then st.kb, st.kbRow = nil, nil return end
      if arg > A.KEY and arg <= A.KEY + Kb.keys(st.kb) then
        local res = Kb.type(st.kb, arg - A.KEY, now())
        if res == "ok" then
          local p, r, text = page(), st.kbRow, st.kb.text
          st.kb, st.kbRow = nil, nil
          if r and r.setText then pcall(r.setText, text) changed(p, r, false) end
        end
        se("ui.key")
      end
      return
    end
    if st.sheet then
      if arg == A.SHEET + 2 then return sheetAnswer(true) end
      if arg == A.SHEET + 1 or arg == A.SCRIM then return sheetAnswer(st.sheet.yes == nil) end
      return
    end
    local p = page()
    -- (CONTROLS waiting for a press: a tap anywhere calls it off)
    if p.busy and p.busy() then
      if p.cancel then p.cancel() end
      return
    end
    if arg == A.BACK then return back() end
    if arg > A.CLR and arg <= A.CLR + #p.rows then
      p.cur = arg - A.CLR
      local r = p.rows[p.cur]
      if r and r.select then
        pcall(r.select)
        se("ui.confirm")
        refresh(p)
      end
      return
    end
    if arg > A.INC and arg <= A.INC + #p.rows then
      p.cur = arg - A.INC
      return step(p, p.rows[p.cur], 1)
    end
    if arg > A.DEC and arg <= A.DEC + #p.rows then
      p.cur = arg - A.DEC
      return step(p, p.rows[p.cur], -1)
    end
    if arg > A.ROW and arg <= A.ROW + #p.rows then
      p.cur = arg - A.ROW
      return activate(p, p.rows[p.cur])
    end
  end

  function W.scroll(dy)
    local p = page()
    if p then p.top = max(0, min((p.contentH or 0) - (p.viewH or 0), p.top - dy)) p.dragged = true end
  end
  function W.hints() return nil end
  function W.close()
    leftAll()
    if K.glassRelease then K.glassRelease() end
  end

  -- ------- drawing

  local function tagColour(name)
    local h = 0
    for i = 1, #name do h = (h * 31 + name:byte(i)) % 997 end
    return TAGS[h % #TAGS + 1]
  end
  local G

  -- (a sheet's button: the chosen one ringed)
  local function sheetButton(sh, i, bx, by, bw, bh, word, strong)
    local b = K.R(bx, by, bw, bh)
    if K.key(b, word, strong and C.accent or nil, true, sh.sel == i, 4.6) then return K.addHit(b, "win", A.SHEET + i) end
    K.col(strong and C.accent or C.track, strong and 1 or 0.5)
    K.box("fill", b, bh / 2)
    if sh.sel == i then K.ring(b, bh / 2, C.accent, 0.9, 0.7) end
    K.bold(word, bx, by + (bh - 4.4 * 1.2) / 2, 4.4, strong and C.white or C.ink, "center", bw)
    K.addHit(b, "win", A.SHEET + i)
  end

  local ROW_H = 13
  local function rowH() return K.tall() and 15.5 or ROW_H + (K.textScale() - 1) * 4 end

  local function drawRow(p, i, r, x, y, w, h, sel, clock)
    local depth = r.depth or 0
    local ind = depth * 8
    -- (the tree: a line down from the parent's row and across to this one)
    if depth > 0 then
      local lx = x + ind - 3.5
      K.col(C.line)
      G.setLineWidth(max(1, 0.45 * K.sc))
      G.line(K.X(lx), K.Y(y - 1.5), K.X(lx), K.Y(y + h / 2), K.X(lx + 2.6), K.Y(y + h / 2))
    end
    local b = K.R(x + ind, y, w - ind, h)
    K.glass(b, 4, sel and 0.95 or 0.72, sel and C.white or nil)
    -- (answered: a flash of the accent, gone in a moment)
    local fl = st.flash
    if fl.page == p and fl.key == (r.id or r.label) and clock - fl.at < fl.dur then
      K.col(C.accent, 0.3 * (1 - (clock - fl.at) / fl.dur))
      K.box("fill", b, 4)
    end
    K.addHit(b, "win", A.ROW + i)
    local lx = b[1] + 5
    local ly = y + (h - 4.8 * 1.2) / 2
    -- (a mod's badge: its first letter on its kind's colour)
    local bd = r.badge
    if bd then
      local s = h - 4.4
      K.col(bd.colour)
      K.box("fill", K.R(lx - 1.5, y + 2.2, s, s), s * 0.28)
      K.bold(bd.letter, lx - 1.5, y + 2.2 + (s - 4.4 * 1.2) / 2, 4.4, C.white, "center", s)
      lx = lx + s + 1.5
    end
    if r.reset then
      local word = T("opt.reset")
      K.bold(word, b[1], ly, 4.6, C.red, "center", b[3])
      return
    end
    -- (the control's room at the right, then the label in what's left)
    local right = b[1] + b[3] - 5
    local cw = 0
    local kind = r.kind
    local vt = r.valueText
    if kind == "toggle" then
      cw = 14
      r.knob = K.approach(r.knob or (r.isOn and 1 or 0), r.isOn and 1 or 0, 1 / 60, 14)
      K.switch(right - 14, y + (h - 8) / 2, r.knob)
      K.addHit(K.R(right - 15, y, 17, h), "win", A.INC + i)
    elseif kind == "bind" then
      -- (CONTROLS: the controller's button on a chip at the right, the key on one before it; one the player
      -- set has a cross to put it back)
      local ch = h - 5
      local cy = y + (h - ch) / 2
      local px = right
      local pt = r.padText or "—"
      local pw = max(ch + 2, K.width(pt, 4.2) + 5)
      px = px - pw
      if not K.cell(K.R(px, cy, pw, ch), 2, r.padText ~= nil) then
        K.col(C.accent, r.padText and 0.16 or 0.07)
        K.box("fill", K.R(px, cy, pw, ch), 2)
      end
      K.bold(pt, px, cy + (ch - 4.2 * 1.2) / 2, 4.2, r.padText and C.accent or C.faint, "center", pw)
      local kt = r.keyText or "—"
      local kw = max(ch + 2, K.width(kt, 4.2) + 5)
      px = px - 2 - kw
      local kb = K.R(px, cy, kw, ch)
      if not K.cap(kb, true) then
        K.col(C.track)
        K.box("fill", kb, 2)
        K.ring(kb, 2, C.line, 1, 0.35)
      end
      K.bold(kt, px, cy + (ch - 4.2 * 1.2) / 2, 4.2, r.keyText and C.ink or C.faint, "center", kw)
      cw = right - px
      if r.isSet then
        local xb = K.R(px - 2 - ch, cy, ch, ch)
        K.col(C.red, 0.14)
        K.box("fill", xb, ch / 2)
        local m, cx0, cy0 = ch * 0.2, xb[1] + ch / 2, cy + ch / 2
        K.col(C.red)
        G.setLineWidth(max(1, 0.5 * K.sc))
        G.line(K.X(cx0 - m), K.Y(cy0 - m), K.X(cx0 + m), K.Y(cy0 + m))
        G.line(K.X(cx0 - m), K.Y(cy0 + m), K.X(cx0 + m), K.Y(cy0 - m))
        K.addHit(K.R(xb[1] - 1, y, ch + 2, h), "win", A.CLR + i)
        cw = cw + ch + 2
      end
    elseif kind == "group" or kind == "action" then
      K.chevron(right - 1.5, y + h / 2, 2.6, C.soft, 1)
      cw = 4
      if vt and vt ~= "" then
        local vs = K.fit(vt, 4, b[3] * 0.4)
        K.text(vt, right - 6 - b[3] * 0.4, ly + 0.4, vs, C.soft, "right", b[3] * 0.4)
        cw = cw + min(b[3] * 0.4, K.width(vt, vs)) + 3
      end
    elseif vt and (r.step or kind == "text") then
      -- (the value between arrows; a text option's value alone)
      local vw = min(b[3] * 0.45, K.width(vt, 4.6) + 2)
      local arrows = kind ~= "text" and r.step ~= nil
      local aw = arrows and (K.tall() and 8 or 6) or 0
      local vx = right - aw - vw
      local vs = K.fit(vt, 4.6, vw)
      local sw = st.swipe
      local t = sw.page == p and sw.key == (r.id or r.label) and K.clip and (clock - sw.at) / sw.dur or 1
      if t < 1 and t >= 0 then
        -- (just changed: the old words out one side, these in from the other, inside the value's own room)
        local k = K.outCubic(t)
        local os = K.fit(sw.from, 4.6, b[3] * 0.45)
        local room = max(vw, min(b[3] * 0.45, K.width(sw.from, os) + 2))
        local rx = vx + vw - room
        K.clip(K.R(rx, y, room, h))
        K.bold(sw.from, rx - sw.dir * k * room, ly, os, sel and C.accent or C.ink, "center", room, 1 - k)
        K.bold(vt, vx + sw.dir * (1 - k) * room, ly, vs, sel and C.accent or C.ink, "center", vw, k)
        K.unclip()
      else
        K.bold(vt, vx, ly, vs, sel and C.accent or C.ink, "center", vw)
      end
      if arrows then
        K.chevron(right - 1.5, y + h / 2, 2.4, sel and C.accent or C.faint, 1)
        K.chevron(vx - 4.5, y + h / 2, 2.4, sel and C.accent or C.faint, -1)
        K.addHit(K.R(right - aw - 1, y, aw + 5, h), "win", A.INC + i)
        K.addHit(K.R(vx - aw - (K.tall() and 5 or 1), y, aw + (K.tall() and 6 or 2), h), "win", A.DEC + i)
        cw = vw + aw * 2 + 1
      else
        cw = vw
      end
    elseif vt then
      local vs = K.fit(vt, 4.4, b[3] * 0.4)
      K.text(vt, right - b[3] * 0.4, ly + 0.3, vs, C.soft, "right", b[3] * 0.4)
      cw = min(b[3] * 0.4, K.width(vt, vs))
    end
    -- (another mod's row: its name on a tag after the label)
    local labelW = right - cw - 4 - lx
    local tagW = 0
    if r.modName then
      tagW = K.width(r.modName, 3.2) + 5
      labelW = labelW - tagW - 2
    end
    -- (a mod's chip by its name: a dot, green when it's on, grey when it's off, and the word)
    local chip, chipW = r.chip, 0
    local chipWord = chip and T(chip.key)
    if chip then
      chipW = K.width(chipWord, 3.1) + 8.4
      labelW = labelW - chipW - 2
    end
    local ls = K.fit(r.label, depth > 0 and 4.6 or 4.9, max(10, labelW))
    local ink = (r.tone == "accent" and C.accent) or (r.tone == "red" and C.red) or C.ink
    local lineY
    if r.sub then
      -- (a word under it: where a mod stands)
      local ss = K.fit(r.sub, 3.3, max(10, labelW + chipW))
      local th = ls * 1.2 + ss * 1.2 + 0.4
      local ty = y + (h - th) / 2
      K.bold(r.label, lx, ty, ls, ink)
      local sc = (r.subTone == "accent" and C.accent) or (r.subTone == "red" and C.red)
        or (r.subTone == "green" and C.green) or C.soft
      K.text(r.sub, lx, ty + ls * 1.2 + 0.4, ss, sc)
      lineY = ty + ls * 0.6
    else
      K.bold(r.label, lx, y + (h - ls * 1.2) / 2, ls, ink)
      lineY = y + h / 2
    end
    if r.modName then
      local tx = lx + min(labelW, K.width(r.label, ls)) + 2.5
      local tb = K.R(tx, y + h / 2 - 2.7, tagW, 5.4)
      K.col(tagColour(r.modName), 0.9)
      K.box("fill", tb, 2.7)
      K.text(r.modName, tx, y + h / 2 - 1.95, 3.2, C.white, "center", tagW)
    end
    if chip then
      local tx = lx + min(labelW, K.width(r.label, ls)) + 2.5
      local dot = chip.on and C.green or C.faint
      K.col(dot, 0.16)
      K.box("fill", K.R(tx, lineY - 2.6, chipW, 5.2), 2.6)
      K.col(dot)
      K.box("fill", K.R(tx + 2, lineY - 1, 2, 2), 1)
      K.text(chipWord, tx + 5.4, lineY - 1.86, 3.1, chip.on and C.green or C.soft)
    end
  end

  -- (a page's back word: the page under it; a page that just left: the one it left for)
  local function backWordOf(p)
    local n = #st.pages
    for i = 2, n do
      if st.pages[i] == p then return st.pages[i - 1].title end
    end
    if st.pages[1] == p then return T("opt.done") end
    return st.pages[n] and st.pages[n].title or T("opt.done")
  end
  local GAP = 2.2
  local function rowYOf(p, i, rh, DIV) return (i - 1) * (rh + GAP) + (p.divN[i] or 0) * DIV end

  -- one page: its backdrop, top, rows and the chosen row's description (live: the one that answers)
  local function drawPage(p, body, clock, live)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    if K.backdrop then K.backdrop(body, clock, 0.35, 0.55, 0.95, 0.65, 0.45, 0.9) end
    -- (the top: back, the page's title, its place under the others)
    local backWord = backWordOf(p)
    local title = p.title or ""
    local tall = K.tall()
    local TOP_H = tall and 17 or TOP_H
    -- (where the title goes: the middle, or on a phone what the way back leaves)
    local tx, tw, side = x + w * 0.25, w * 0.5, "center"
    if tall then
      local ph = K.navH(TOP_H)
      -- (another page's name can be long: the arrow alone then)
      local bw = K.pillW(backWord, ph, true)
      if bw > w * 0.42 then
        K.arrowPill("left", x + M, y + 2, ph, "win", A.BACK)
        bw = ph
      else
        K.pill(backWord, x + M, y + 2, ph, "win", A.BACK, true)
      end
      tx = x + M + bw + 4
      tw = x + w - M - tx
      side = "right"
    elseif K.keyed() then
      -- (a name too long for its key beside the title: the arrow alone)
      if K.pillW(backWord, 8, true) > w * 0.24 then K.arrowPill("left", x + M, y + TOP_H / 2 - 4, 8, "win", A.BACK)
      else K.pill(backWord, x + M, y + TOP_H / 2 - 4, 8, "win", A.BACK, true) end
    else
      K.chevron(x + 6, y + TOP_H / 2, 3.4, C.accent, -1)
      K.text(backWord, x + 9.5, y + TOP_H / 2 - 2.9, K.fit(backWord, 4.8, w * 0.3), C.accent)
      K.addHit(K.R(x, y, 12 + K.width(backWord, 4.8), TOP_H), "win", A.BACK)
    end
    if not (K.titlePlate and K.titlePlate(title, tx, y + TOP_H / 2 - 4.5, tw, tall and 10 or 9, 5.4, "center")) then
      if tall then K.bold(title, tx, y + TOP_H / 2 - 3.4, K.fit(title, 5.8, tw), C.ink, side, tw)
      else K.bold(title, x, y + TOP_H / 2 - 3.4, K.fit(title, 5.8, w * 0.5), C.ink, "center", w) end
    end
    -- (the chosen row's own description, in a card along the foot, when it has one: never another row's)
    local r0 = p.rows[p.cur]
    local desc = r0 and r0.desc
    local dh = 0
    if desc and desc ~= "" then
      -- (as tall as its lines, wrapped as the font wraps them: measured when the row, the text size or the window
      -- changes; a new one starts at its top)
      if p.descOf ~= desc or p.descTS ~= K.textScale() or p.descW ~= w or p.descSc ~= K.sc then
        local ww = max(20, w - M * 2 - 10)
        local f = K.font(3.9 * K.textScale() * K.sc)
        local ok, _, wrapped = pcall(f.getWrap, f, desc, ww * K.sc)
        local lines = ok and type(wrapped) == "table" and #wrapped or math.ceil(K.width(desc, 3.9) * 1.1 / ww)
        -- (a line as the font spaces them when it wraps, not the bare size)
        local okH, fh = pcall(f.getHeight, f)
        local okK, fk = pcall(f.getLineHeight, f)
        local lh = okH and type(fh) == "number" and fh / K.sc * (okK and type(fk) == "number" and fk or 1) or K.lineH(3.9) * 1.2
        if p.descOf ~= desc then p.descAt = clock end
        p.descOf, p.descTS, p.descW, p.descSc, p.descLine = desc, K.textScale(), w, K.sc, lh
        p.descH = 6 + max(1, lines) * lh
      end
      -- (four lines at most, never past a quarter of the window, the list kept in view: a longer one scrolls inside
      -- its card)
      dh = min(p.descH, max(6 + p.descLine * 2, min(6 + p.descLine * 4, h * 0.25)))
    end
    if live then
      st.descOf, st.descH, st.descLine, st.descAt = p.descOf, p.descH, p.descLine, p.descAt
      st.descShown, st.bodyH = dh, h
    end
    local top = y + TOP_H + 1
    local listH = y + h - M - (dh > 0 and dh + 3 or 0) - top
    local rh = rowH()
    local n = #p.rows
    -- (a line with words over a row that starts a part: the rows other mods added, apart from the game's; each of
    -- MODS' sections. Worked out when the page's rows change)
    if p.divsOf ~= p.rows then
      p.divsOf, p.divs, p.divN = p.rows, {}, {}
      local fm, prev, count = false, nil, 0
      for i, r in ipairs(p.rows) do
        local word
        if r.section then
          if r.section ~= prev then word = r.section end
          prev = r.section
        elseif r.modName and not fm then
          fm, word = true, T("opt.mods")
        end
        if word then
          p.divs[i] = word
          count = count + 1
        end
        p.divN[i] = count
      end
    end
    local DIV = 11 + (K.textScale() - 1) * 4
    local contentH = n * (rh + GAP) + (p.divN[n] or 0) * DIV
    p.contentH, p.viewH = contentH, listH
    -- (the chosen one kept in view, the list easing to it)
    if p.followed ~= p.cur then
      p.followed = p.cur
      local a = rowYOf(p, p.cur, rh, DIV)
      if a < p.top then p.top = a elseif a + rh > p.top + listH then p.top = a + rh - listH end
    end
    p.top = max(0, min(p.top, max(0, contentH - listH)))
    p.shown = K.approach(p.shown, p.top, 1 / 60, 16)
    local area = K.R(x, top, w, listH)
    if K.clip then K.clip(area) else K.scissor(area) end
    local e = K.outCubic((clock - (p.at or 0)) / 0.25)
    local lx, lw = x + M + (1 - e) * 10, w - M * 2 - 2
    for i = 1, n do
      local ry = top + rowYOf(p, i, rh, DIV) - p.shown
      local word = p.divs[i]
      if word and ry > top - DIV - 2 and ry - DIV < top + listH + 2 then
        local dy = ry - DIV / 2 - 1.5
        local ww = K.width(word, 3.6) + 6
        K.col(C.line)
        G.setLineWidth(max(1, 0.4 * K.sc))
        G.line(K.X(lx + 2), K.Y(dy), K.X(lx + lw / 2 - ww / 2), K.Y(dy))
        G.line(K.X(lx + lw / 2 + ww / 2), K.Y(dy), K.X(lx + lw - 2), K.Y(dy))
        K.text(word, lx, dy - 2.3, 3.6, C.soft, "center", lw)
      end
      if ry + rh > top - 2 and ry < top + listH + 2 then drawRow(p, i, p.rows[i], lx, ry, lw, rh, i == p.cur, clock) end
    end
    -- (the chosen row's ring: it glides from the row it left, in the list's own space, so a scroll doesn't drag it)
    local rc = p.rows[p.cur]
    if rc then
      local ind = (rc.depth or 0) * 8
      local ty = rowYOf(p, p.cur, rh, DIV)
      if p.ringOf ~= p.rows or not p.ringY then p.ringOf, p.ringY, p.ringX = p.rows, ty, ind end
      p.ringY, p.ringX = K.approach(p.ringY, ty, 1 / 60, 28), K.approach(p.ringX, ind, 1 / 60, 28)
      K.ring(K.R(lx + p.ringX, top + p.ringY - p.shown, lw - p.ringX, rh), 4, C.accent, 0.9, 0.7)
    end
    if K.clip then K.unclip() end
    K.scissor(body)
    K.scrollbar(x + w - M + 0.6, top, listH, p.shown, listH, max(listH, contentH))
    if dh > 0 then
      local db = K.R(x + M, y + h - M - dh, w - M * 2, dh)
      K.glass(db, 5, 0.9)
      -- (too long for its card: held at the top, read down slowly, held at the foot, back up; clipped to the card)
      local over, off = p.descH - dh, 0
      if over > 0.5 then
        local run = over / 5
        local t = (clock - (p.descAt or clock)) % (run * 2 + 5)
        if t < 2.5 then off = 0
        elseif t < 2.5 + run then off = (t - 2.5) * 5
        elseif t < 5 + run then off = over
        else off = over - (t - 5 - run) * 5 end
        K.scissor(K.R(db[1], db[2] + 3, db[3], dh - 6))
      end
      K.text(desc, db[1] + 5, db[2] + 3 - off, 3.9, C.ink, "left", db[3] - 10)
      if over > 0.5 then K.scissor(body) end
    end
  end

  -- (how far the page underneath gives way, of the window's width)
  local GIVE = 0.07
  function W.draw(body, clock, portrait)
    G = K.graphics()
    clock = now()
    local p = page()
    if not p then return end
    if clock - st.valuesAt > 0.5 then refresh(p) end
    -- (CONTROLS: the capture's presses taken; once it's over the rows say what they're on now)
    if p.tick then pcall(p.tick) end
    local waiting = p.busy and p.busy() or nil
    if waiting then
      -- (its words made once, as it starts: T.f makes a string)
      if not st.waitAt then st.waitAt, st.waitHead = clock, T.f and T.f("ctl.press", waiting) or waiting end
    elseif st.waitAt then
      st.waitAt = nil
      refresh(p)
      flash(p, p.rows[p.cur])
    end
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local e, own
    if st.turn and st.other then e, own = K.turning(st.turn, clock) end
    if e then
      -- (one page over another: the one underneath darkened and a little aside, the other a drawer from the right
      -- with its edge's shadow on it -- coming in over the page it was opened from, or leaving the one backed out to)
      local o = st.other
      local opening = st.turn.dir > 0
      local under, over = opening and o or p, opening and p or o
      local k = opening and e or 1 - e
      -- (what the page underneath gives up at its right is always under the drawer)
      -- (the glass themes: the drawer is frosted glass over the page underneath until it settles, then its own
      -- backdrop pops in; without it -- Retro, no shaders -- the page underneath darkens under a vignette)
      local glass = K.glassCatch()
      if under ~= p then K.mute(true) end
      -- (under glass it stays where it is: the glass shows what's under it, to its far edge)
      K.slide(body, (glass or K.retro()) and 0 or -k * w * GIVE)
      drawPage(under, body, clock, under == p)
      K.slideEnd()
      if under ~= p then K.mute(false) end
      K.scissor(body)
      if glass then
        K.glassCaught()
        K.col(C.black, 0.14 * k)
        K.box("fill", body)
      else
        K.vignette(body, k)
      end
      K.edgeShade(x + (1 - k) * w, y, h, min(1, (1 - k) * 6) * (glass and 0.6 or 1))
      if over ~= p then K.mute(true) end
      K.slide(body, (1 - k) * w)
      if glass then K.glassOver(own) end
      drawPage(over, body, clock, over == p)
      K.glassOver(nil)
      K.slideEnd()
      if over ~= p then K.mute(false) end
      if opening and e >= 1 and not glass then K.landFlash(body, own or 1) end
    else
      st.other = nil
      drawPage(p, body, clock, true)
    end
    K.scissor(body)
    -- (a note: defaults back)
    if st.toast and clock - st.toastAt < 1.8 then
      local tw = K.width(st.toast, 4.2) + 12
      local a = min(1, (1.8 - (clock - st.toastAt)) * 3)
      local f0 = K.getFade()
      K.setFade(f0 * a)
      K.glass(K.R(x + (w - tw) / 2, y + h - 22, tw, 10), 5, 0.92)
      K.text(st.toast, x, y + h - 19.6, 4.2, C.ink, "center", w)
      K.setFade(f0)
    end
    -- (a question: a sheet over a dim, OK -- or Cancel / OK)
    local sh = st.sheet
    if sh then
      K.col(C.black, 0.25)
      K.box("fill", body)
      K.addHit(body, "win", A.SCRIM)
      local sw = min(w - 16, 170)
      if sh.forW ~= sw or sh.forTS ~= K.textScale() then
        local lines = math.ceil(K.width(sh.text, 4.2) * 1.12 / max(20, sw - 14)) + select(2, sh.text:gsub("\n", ""))
        sh.forW, sh.forTS, sh.textH = sw, K.textScale(), lines * K.lineH(4.2) * 1.06
      end
      local bh = K.tap(11 + (K.textScale() - 1) * 3)
      local shH = 8 + sh.textH + 5 + bh + 6
      local k = K.outBack(min(1, (clock - sh.at) / 0.22))
      local sb = K.R(x + (w - sw) / 2, y + (h - shH) / 2 + (1 - k) * 8, sw, shH)
      K.sayGlass(sb, 7, 0.97, C.white)
      K.text(sh.text, sb[1] + 7, sb[2] + 7, 4.2, C.ink, "center", sw - 14)
      local by = sb[2] + shH - 6 - bh
      if sh.yes then
        local bw = (sw - 14 - 4) / 2
        sheetButton(sh, 1, sb[1] + 7, by, bw, bh, T("opt.cancel"), false)
        sheetButton(sh, 2, sb[1] + 7 + bw + 4, by, bw, bh, T("opt.ok"), true)
      else
        sheetButton(sh, 1, sb[1] + 7, by, sw - 14, bh, T("opt.ok"), true)
      end
    end
    -- (CONTROLS waiting for a press: what to do, over a dim; a tap calls it off)
    if waiting then
      K.col(C.black, 0.3)
      K.box("fill", body)
      K.addHit(body, "win", A.SCRIM)
      local sw = min(w - 16, 170)
      local head = st.waitHead or waiting
      local lh = K.lineH(4.2) * 1.25
      local lines = math.ceil(K.width(T("ctl.release"), 4.2) * 1.12 / max(20, sw - 14))
      local shH = 9 + K.lineH(5.4) * 1.3 + 3 + lines * lh + 8
      local k = K.outBack(min(1, (clock - st.waitAt) / 0.2))
      local sb = K.R(x + (w - sw) / 2, y + (h - shH) / 2 + (1 - k) * 8, sw, shH)
      K.sayGlass(sb, 7, 0.97, C.white)
      K.bold(head, sb[1] + 7, sb[2] + 8, K.fit(head, 5.4, sw - 14), C.accent, "center", sw - 14,
             0.7 + 0.3 * sin(clock * 5))
      K.text(T("ctl.release"), sb[1] + 7, sb[2] + 9 + K.lineH(5.4) * 1.3 + 3, 4.2, C.soft, "center", sw - 14)
    end
    -- (a text option: the keyboard over a dim)
    if st.kb then
      K.col(C.black, 0.25)
      K.box("fill", body)
      K.addHit(body, "win", A.SCRIM)
      local kw = min(w - 8, 236)
      local kh = Kb.height(kw)
      local k = K.outCubic((clock - st.kbAt) / 0.25)
      Kb.draw(st.kb, x + (w - kw) / 2, y + h - 3 - kh * k, kw, clock, A.KEY, T("kb.ok"), nil)
    end
  end

  return W
end
