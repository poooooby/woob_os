-- The title menu (the option `titleMenu`, under Modern UI): the game's own CONTINUE / NEW GAME screen, after the title,
-- drawn as a page of ours over the whole window (src/apps/titlemenu_view.lua), on every game. This is its state; the
-- game's side of it is a port: src/title_gen3.lua, src/gb/title.lua.
--
--   Ti = TitleMenu(deps)   deps: K, T, view, port, logo (src/titlelogo.lua), on(), omni(), now, haptic(kind), se(name), safe(), log(fmt, ...)
--   Ti.frame(G, vp) -> true while the page is up ; Ti.veil(G, vp): the dark it leaves behind, over what came after
--   Ti.under(G, vp): the page as it stands, under a screen of ours opened from it (its Options)
--   Ti.pointer(ev) -> true | nil ; Ti.isUp() ; Ti.state()
--   to the port, once a step of the game's: Ti.step(input) -> "pick" | "back" | "ok" | nil, what's to be done in it
--
-- The port:
--   at() -> "menu" its list is up and listening ; "wait" fading in or out, looking the save over ; "say" words with a
--     button to press ; "other" a screen of its own over the list ; nil no menu
--   rows(list) -> n   list[i] = { id = "continue" | "new" | "gift" | "events" | "competition" | "option" | "exit" | "slot" |
--                   "mod", label }
--   logo() -> the title screen's own logo, in parts (src/titlelogo.lua) ; nil: the game's name in letters
--   index() ; set(i) ; say() -> words, done ; card() -> who's save it is (below) ; slow: the game leaves at once, so
--     the page goes dark first ; behind() -> its options are what's over it ; lightOption() -> those are our own window
--
-- It decides nothing: the list, what a row does, what a broken save says are the game's. A press sets the game's own
-- cursor and is handed on as that game's A or B. Anything that fails leaves the game's own menu there.

local max, min, abs = math.max, math.min, math.abs
local ENTER, WHITE_IN, DARK, LIFT = 0.70, 0.40, 0.27, 0.45
local DOWN, HOLD, UP = 0.05, 0.10, 0.10
local FRESH, SLOP, STUCK = 0.5, 6, 2.5
local SWEEP, EVERY = 1.1, 6.5
local DIRS = { "up", "down", "left", "right" }

return function(deps)
  local Ti = {}
  local K, T, P, port = deps.K, deps.T, deps.view, deps.port
  local ASK_YES, ASK_NO, OK = P.YES, P.NO, P.OK
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(f, ...)
    if ok then return a, b, c, d end
  end
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local function haptic(kind) if deps.haptic then deps.haptic(kind) end end
  local function se(name) if deps.se then deps.se(name) end end
  local function shout(s) return K.upper and K.upper(s) or s:upper() end

  local rows = {}
  local M = { scene = "menu", rows = rows, n = 0, sel = 1, focus = false, enter = 0, step = 0, card = nil, lines = {}, pressK = 0,
              c1 = { 60, 132, 255 }, c2 = { 30, 190, 170 } }
  local shownAt, enteredAt, white, failed, lang = -10, -10, false, false, nil
  local leaving, veilAt, dark = nil, nil, 0
  local press, todo = nil, nil
  local askSel = ASK_NO

  local function where()
    if failed or not deps.on() or (deps.omni and deps.omni()) then return nil end
    return call(port.at)
  end
  local function ours(at) return at == "menu" or at == "wait" or at == "say" end
  function Ti.isUp() return now() - shownAt < FRESH and ours(where()) end

  -- ------- the page's words, made as it comes up
  local LABEL = { continue = "title.continue", new = "title.new", gift = "title.gift", events = "title.events", competition = "title.competition",
                  option = "start.option", exit = "start.exit", slot = "title.slot" }
  local function build()
    M.n = call(port.rows, rows) or 0
    for i = 1, M.n do
      local r = rows[i]
      r.word = shout(LABEL[r.id] and T(LABEL[r.id]) or tostring(r.label or ""))
    end
    M.has = rows[1] ~= nil and M.n > 0 and rows[1].id == "continue"
    M.game = call(port.game)
    M.title = T("title.game." .. tostring(M.game))
    M.logo = deps.logo and deps.logo.get(M.game, port.logo) or nil
    M.ask, M.yes, M.no, M.ok = T("title.ask_new"), shout(T("title.begin")), shout(T("button.cancel")), shout(T("button.ok"))
    M.card = nil
    local c = M.has and call(port.card) or nil
    if type(c) == "table" then
      c.stats = {}
      local function add(label, value) if value then c.stats[#c.stats + 1] = { label = shout(T(label)), value = value } end end
      add("tc.money", c.money and "₽" .. (T.commas and T.commas(c.money) or tostring(c.money)))
      add("start.time", c.hours and ("%d:%02d"):format(c.hours, c.minutes or 0))
      add("tc.dex", c.dex and tostring(c.dex))
      M.card = c
    end
    lang = T.code and T.code()
  end

  -- where each row stands: lines of one or two on a tall screen, the card and a column beside it on a wide one
  local function lay()
    local L = M.lines
    for i = #L, 1, -1 do L[i] = nil end
    local i = 1
    while i <= M.n do
      -- (Continue and New Game a line each; the rest in pairs)
      local two = i > (M.has and 2 or 1) and i < M.n
      L[#L + 1] = two and { i, i + 1 } or { i }
      i = i + (two and 2 or 1)
    end
  end
  local function move(dir)
    local at, to = M.sel, nil
    if M.tall then
      for y, line in ipairs(M.lines) do
        for x, id in ipairs(line) do
          if id == at then
            if dir == "left" then to = line[x - 1] elseif dir == "right" then to = line[x + 1]
            else
              local next = M.lines[y + (dir == "down" and 1 or -1)]
              to = next and (next[x] or next[#next])
            end
          end
        end
      end
    elseif dir == "left" then to = at > 1 and 1 or nil
    elseif dir == "right" then to = at == 1 and M.n > 1 and 2 or nil
    else to = at + (dir == "down" and 1 or -1) end
    if not to or to < 1 or to > M.n then return false end
    call(port.set, to)
    M.sel = to
    se("ui.move")
    haptic("tick")
    return true
  end

  -- ------- choosing
  local function leave(id)
    -- (Options of ours grow over the page: it stays lit under them)
    local light = id == "pick" and rows[M.sel] and rows[M.sel].id == "option" and call(port.lightOption) == true
    leaving = { id = id, at = now(), seen = false, sent = false, row = M.sel, light = light }
    M.go = leaving
    haptic("select")
  end
  local function choose(i)
    local r = rows[i]
    if not r or leaving then return end
    call(port.set, i)
    M.sel = i
    if r.id == "new" and M.has then
      M.scene, askSel, M.askAt = "ask", ASK_NO, now()
      se("ui.click")
      return
    end
    if port.slow then se("ui.confirm") end
    leave("pick")
  end
  local function answer(id)
    if id == ASK_YES then
      M.scene = "menu"
      if port.slow then se("ui.confirm") end
      leave("pick")
    else
      M.scene = "menu"
      se("ui.back")
    end
  end

  -- ------- a step of the game's
  function Ti.step(input)
    if not Ti.isUp() then return nil end
    local at = where()
    if leaving then
      if leaving.sent then return nil end
      if port.slow and now() - leaving.at < (leaving.light and DOWN + HOLD or DARK) then return nil end
      if at ~= "menu" then return nil end
      leaving.sent = true
      return leaving.id
    end
    local id = todo
    todo = nil
    local function hit(k) return input and input.wasPressed and input:wasPressed(k) end
    if at == "say" then
      local _, done = call(port.say)
      if id == OK or hit("a") or hit("b") or hit("start") then
        if done ~= false then haptic("select") end
        return "ok"
      end
      return nil
    end
    if at ~= "menu" then return nil end
    if M.scene == "ask" then
      if id then answer(id)
      elseif hit("a") or hit("start") then answer(askSel)
      elseif hit("b") then answer(ASK_NO)
      else
        for _, d in ipairs(DIRS) do
          if hit(d) then
            askSel, M.focus = askSel == ASK_YES and ASK_NO or ASK_YES, true
            se("ui.move")
            break
          end
        end
      end
      return nil
    end
    if id then
      if rows[id] then choose(id) end
      return nil
    end
    for _, d in ipairs(DIRS) do
      if hit(d) then
        M.focus = true
        move(d)
        return nil
      end
    end
    if hit("a") or hit("start") then
      M.focus = true
      choose(M.sel)
    elseif hit("b") and not port.noBack then
      if port.slow then se("ui.back") end
      leave("back")
    end
    return nil
  end

  -- ------- the frame
  local function pressK(t)
    M.pressId, M.pressK = nil, 0
    local p = press
    if not p or not p.id then return end
    if not p.out then
      if p.inside then M.pressId, M.pressK = p.id, min(1, (t - p.at) / DOWN) end
      return
    end
    local stay = max(p.out, p.at + DOWN + HOLD)
    if t < stay then M.pressId, M.pressK = p.id, 1
    elseif t < stay + UP then M.pressId, M.pressK = p.id, 1 - (t - stay) / UP end
    if p.act and t >= p.at + DOWN then
      p.act = nil
      todo = p.id
    end
    if t >= stay + UP then press = nil end
  end

  local sizeW, sizeH = nil, nil
  local function draw(G, vp, t)
    local ww, wh = tonumber(vp.width) or 0, tonumber(vp.height) or 0
    if ww < 1 or wh < 1 then return false end
    if sizeW and (sizeW ~= ww or sizeH ~= wh) then P.flush() end
    sizeW, sizeH = ww, wh
    local sx, sy, sw, sh = 0, 0, ww, wh
    if deps.safe then
      local a, b, c, d = call(deps.safe)
      -- (within the game's own part: the rest of the window may be Kanto Gear's)
      if a and b and c and d then c, d = math.min(c, ww - a), math.min(d, wh - b) end
      if a and b and c and d and c > ww * 0.5 and d > wh * 0.5 then sx, sy, sw, sh = a, b, c, d end
    end
    M.step = math.floor(t * 3) % 2
    P.draw(G, vp, sx, sy, sw, sh, M, t)
    return true
  end
  local function try(G, vp, t)
    local ok, got = pcall(draw, G, vp, t)
    if ok then return got end
    failed = true
    if deps.log then deps.log("the title menu keeps the game's own look: %s", tostring(got)) end
    return false
  end

  local function begin(t, from)
    build()
    lay()
    enteredAt, M.at, white = t, t, from == nil
    leaving, M.go, press, todo, M.scene, veilAt = nil, nil, nil, nil, "menu", nil
    M.sel = call(port.index) or 1
  end
  local was
  function Ti.frame(G, vp)
    local t = now()
    local at = where()
    if not ours(at) then
      -- (gone: dark until what comes after has had a frame or two of its own, then lifting)
      if was and leaving and not leaving.light and not failed then veilAt = t end
      if was == nil and at == "other" then white = false end
      if was then
        was = nil
        if at == "other" then Ti.back = true else Ti.back = nil P.rest() if deps.logo then M.logo = nil deps.logo.flush() end end
      elseif at == nil then Ti.back = nil end
      return false
    end
    if not was then
      begin(t, Ti.back)
      Ti.back = nil
    elseif lang ~= (T.code and T.code()) then
      build()
      lay()
    end
    if leaving and leaving.sent then
      if at ~= "menu" then leaving.seen = true end
      -- (back to its list, or words of its own about it ; or nothing came of it)
      if leaving.seen and (at == "menu" or at == "say") or t - leaving.at > STUCK and at == "menu" then begin(t, true) end
    end
    was = at
    if at == "menu" and M.scene == "menu" and not leaving then M.sel = call(port.index) or M.sel end
    if at == "say" then
      local words, done = call(port.say)
      if M.scene ~= "say" then M.scene, M.askAt = "say", t end
      M.words, M.done = words or "", done ~= false
    elseif M.scene == "say" then M.scene = "menu" end
    M.askSel = askSel
    M.enter = max(0, min(1, (t - enteredAt) / ENTER))
    M.white = white and max(0, 1 - (t - enteredAt) / WHITE_IN) or 0
    M.dark = leaving and not leaving.light and min(1, (t - leaving.at) / DARK) or 0
    local since = t - enteredAt - ENTER
    M.sweep = leaving and min(1, (t - leaving.at) / 0.4) or since > 0 and since % EVERY < SWEEP and since % EVERY / SWEEP or nil
    pressK(t)
    M.tall = P.tall(vp)
    local got = try(G, vp, t)
    if got then shownAt = t end
    return got
  end
  function Ti.veil(G, vp)
    if not veilAt then return end
    local k = 1 - (now() - veilAt - 0.12) / LIFT
    if k <= 0 then
      veilAt = nil
      return
    end
    G.setColor(0, 0, 0, min(1, k))
    G.rectangle("fill", 0, 0, tonumber(vp.width) or 0, tonumber(vp.height) or 0)
    G.setColor(1, 1, 1, 1)
  end
  function Ti.under(G, vp)
    if failed or not deps.on() or not call(port.behind) or M.n == 0 then return end
    M.dark, M.white, M.sweep, M.enter, M.pressId, M.go, M.scene = 0, 0, nil, 1, nil, nil, "menu"
    try(G, vp, now())
  end

  -- ------- by touch: every one is ours while it's up
  function Ti.pointer(ev)
    if type(ev) ~= "table" or not Ti.isUp() then return nil end
    local x, y = tonumber(ev.gameX) or tonumber(ev.x) or 0, tonumber(ev.gameY) or tonumber(ev.y) or 0
    local t = now()
    if ev.phase == "pressed" then
      if press or leaving then return true end
      M.focus = false
      local id = P.hitAt(x, y)
      press = { ptr = ev.id, id = id, at = t, inside = true, x = x, y = y }
      if id then haptic("select") end
      return true
    end
    local p = press
    if not p or p.out or p.ptr ~= ev.id then return true end
    if ev.phase == "moved" then
      if abs(x - p.x) > SLOP * 3 or abs(y - p.y) > SLOP * 3 then p.moved = true end
      p.inside = p.id ~= nil and P.hitAt(x, y) == p.id
    elseif ev.phase == "released" then
      if p.id and P.hitAt(x, y) == p.id then p.out, p.act = t, true
      else
        press = nil
        -- (outside a question: no)
        if M.scene == "ask" and not p.id and not p.moved then todo = ASK_NO end
      end
    elseif ev.phase == "cancelled" then press = nil end
    return true
  end

  function Ti.flush() P.flush() end
  function Ti.state() return { up = Ti.isUp(), at = where(), m = M, leaving = leaving, failed = failed, veil = veilAt ~= nil } end
  return Ti
end
