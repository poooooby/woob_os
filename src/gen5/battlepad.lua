-- The touch battle panel (src/battlepad.lua: what it is) on Black / White, drawn by the same page
-- (src/apps/battlepad_view.lua): on an upright window, a battle's commands as big buttons in the space under the picture.
--
--   Bp = BattlePad(H, Gd, deps)   as src/gen4/battlepad.lua's ; deps.read = src/gen5/battleui.lua's Bu.peek, which also
--   hands on the battle's keys (Bp.key), its picture (Bp.shows) and asks whether the press is ours (Bp.pressing)
--
-- It decides nothing: a button puts the game's cursor there and presses A or B in the game's own battle.
-- While it asks, the game squeezes its field over the lower screen's buttons: here the whole field is drawn, with the
-- question under it, and the buttons are ours.
-- The game's own: both screens shown, a window that isn't upright, the lesson, a link battle, a Battle Video, its Bag and party.

local max, min, floor = math.max, math.min, math.floor
local BACK, ALL, GIMMICK, NEXT, BALL = 9, 10, 11, 12, 14
local GREY = { 120, 124, 140 }
local ASKS = { commands = "command", moves = "moves", target = "target", ask = "choice" }
-- FIGHT above, the Bag, RUN and the Pokemon under it
local NAV = { { left = 2, right = 3, down = 4 }, { up = 1, right = 4 }, { up = 1, left = 4 }, { up = 1, left = 2, right = 3 } }
local DIR = { up = "up", down = "down", left = "left", right = "right" }
local MIN_ROOM = 0.30
local RISE, ENTER, SWEEP, SWEEP_EVERY = 0.42, 0.34, 1.15, 7
local DOWN, HOLD, UP = 0.05, 0.10, 0.10
local FRESH, SETTLE = 0.5, 0.15
local LIFT = 0.45            -- the panel kept over everything this long after a cut-in: the black lifting off the battle

return function(H, Gd, deps)
  local Bp = {}
  local K, T, V = deps.K, deps.T, deps.view
  local call = Gd.call
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local function shout(s) return K.upper and K.upper(s) or s:upper() end
  local Form
  local function form()
    Form = Form or H.engine("src.core.game5.battle.Formation")
    return Form
  end

  local st, scene, press = nil, nil, nil
  local upAt, shownAt, sceneAt, ballsAt, aimAt = -10, -10, -10, -10, -10
  local focus, failed, pressing, afterWords = false, false, false, false
  local sizeW, sizeH = nil, nil
  local AREA = { 0, 0, 1, 1 }
  local foes, lit = {}, { GREY, GREY }
  local M = { scene = "wait", sel = 1, focus = false, c1 = { 120, 124, 140 }, c2 = { 120, 124, 140 }, mine = {}, labels = nil,
              moves = { {}, {}, {}, {} }, nMoves = 0, targets = { {}, {}, {}, {}, {}, {} }, cols = 2, choices = nil, nChoices = 0,
              effWords = {}, back = "", tap = "", skip = "", gim = { n = 0 }, gimWord = "", balls = true, canBack = false,
              extras = { "", "" }, nExtras = 0, dead = nil }

  -- WoobleDex's cut-in is drawn over the whole window after everything of ours: the panel is drawn once more over it then,
  -- in its own place, through a hook held only for the scene and the black lifting after it (src/battlepad.lua's way)
  local overOff, cutAt, overDue, overVp = nil, -10, false, nil
  local function drawOver(G)
    if overDue and overVp and Bp.isUp() then
      overDue = false
      V.draw(G, overVp, AREA, M, now())
    elseif now() - cutAt > LIFT and not deps.power.scene() then
      if overOff then overOff() end
      overOff, overDue = nil, false
    end
  end
  local function watchScene()
    if deps.over and deps.power and deps.power.scene() then
      cutAt = now()
      if not overOff then overOff = deps.over(drawOver) end
    end
  end
  function Bp.isUp() return st ~= nil and now() - shownAt < FRESH end
  function Bp.keepsPad() return false end
  function Bp.pressing() return pressing end

  -- the battle it may be up for, or nil ("wait": WoobleDex's, while its cut-in plays)
  local function wanted()
    if failed or not (V and deps.on()) then return nil end
    local g = H.game()
    local b = g and g.battle
    if type(b) ~= "table" or not b.script or g.dualScreen or b.duel or b.kind == "tutorial" or b.tape and b.tape.playing
      or not (ASKS[b.mode] or b.mode == "message" or b.mode == "wait") then return nil end
    local list = g.stack and g.stack.states
    for i = 1, type(list) == "table" and #list or 0 do if not H.mine(list[i]) then return nil end end
    return b
  end
  local function room(vp)
    local ww, wh = tonumber(vp.width) or 0, tonumber(vp.height) or 0
    if ww <= 0 or wh <= ww then return nil end
    local Skin = H.engine("src.core.TouchSkin")
    if Skin and Skin.active then return nil end
    local y, low = floor((tonumber(vp.gameY) or 0) + (tonumber(vp.gameHeight) or 0) + 0.5), wh
    local SA = H.engine("src.core.SafeArea")
    if SA and SA.windowRect then
      local ok, _, sy, _, sh = pcall(SA.windowRect)
      if ok and tonumber(sy) and tonumber(sh) and sy + sh > wh * 0.6 then low = min(wh, sy + sh) end
    end
    if low - y < ww * MIN_ROOM then return nil end
    AREA[1], AREA[2], AREA[3], AREA[4] = 0, y, ww, low - y
    return AREA
  end

  local function status(mon)
    if type(mon) ~= "table" or mon.egg then return nil end
    if (tonumber(mon.hp) or 0) <= 0 then return "out" end
    return mon.status and "hurt" or "ok"
  end
  -- (what changes seldom, twice a second: the words, the option, the parties' Balls)
  local function balls(b)
    M.back, M.tap, M.skip, M.eff = shout(T("hint.back")), shout(T("touch.tap")), shout(T("hint.skip")), deps.eff()
    M.effWords.up, M.effWords.down, M.effWords.none = T("touch.super"), T("touch.weak"), T("touch.none")
    for i = 1, 4 do M.moves[i].t = nil end
    for i = 1, 6 do
      M.mine[i] = status(b.p.party[i])
      foes[i] = b.trainer and status(b.foes and b.foes[i]) or nil
    end
    M.foes = foes[1] and foes or nil
  end
  -- everyone who's there, as they stand on the screen ; a rotation battle's only the one in front can be aimed at
  local function aims(b, got)
    local F = form()
    M.cols = b.format == 2 and 3 or 2
    for i = 1, 6 do local v = M.targets[i] v.n, v.sp, v.on, v.k, v.pick, v.foe = nil, nil, false, nil, nil, i <= M.cols end
    local mv = b.hero.moves[got.ask.sel]
    local move = mv and b:move(mv.id)
    local function put(mon, pick)
      local x, y = F.panel(b, mon)
      local v = M.targets[(y - 1) * M.cols + x]
      if not v or x > M.cols then return end
      v.n, v.sp = b:label(mon), mon.id
      if pick then
        v.on, v.pick = true, b.whole and 1 or pick
        v.k = v.foe and move and not b.used[mon] and got.against(b, move, mon, M.eff, got.ask.moves[got.ask.sel].over) or nil
      end
    end
    if b.format ~= 3 then
      for _, mon in ipairs(b.enemies or {}) do if mon.hp > 0 then put(mon) end end
      for _, mon in ipairs(b.allies or {}) do if mon.hp > 0 then put(mon) end end
    end
    for i, mon in ipairs(b.picks) do put(mon, i) end
  end
  -- what's asked, on our buttons
  local function read(b, got)
    local ask = got.ask
    M.labels, M.dead = ask.labels, ask.dead
    M.sp = b.hero and b.hero.id or nil
    V.shiny = M.sp ~= nil and call(Gd.shiny, b.hero) == true
    M.canBack = b.mode == "commands" and b.canBack and true or false
    M.nMoves, M.extras, M.nExtras = ask.n, ask.extras, b.mode == "moves" and ask.nExtras or 0
    for i = 1, ask.n do
      local from, v = ask.moves[i], M.moves[i]
      if v.src ~= from.pp then
        v.src, v.pp = from.pp, (from.pp:gsub("^PP ", ""))
        v.dry = v.pp:match("^0/") ~= nil
      end
      if v.t ~= from.type then v.t, v.tn = from.type, shout(tostring(T("type." .. from.type) or "")) end
      v.n, v.empty, v.k, v.none = from.name, from.off or v.dry, from.eff, from.name == "" or nil
    end
    if b.mode == "target" and b.picks and now() - aimAt > 0.2 then
      aimAt = now()
      aims(b, got)
    end
    M.choices, M.nChoices = got.choices, got.nChoices
    if ask.gim then M.gim, M.gimWord, M.gimShort = ask.gim, ask.gimWord, ask.gimLines[2] and ask.gimLines[1] or nil end
  end
  local function selOf(b)
    if scene == "target" then
      for i = 1, M.cols * 2 do if M.targets[i].pick == b.cursor then return i end end
      return 1
    elseif scene == "choice" then return b.cursor == 1 and 1 or 2
    elseif scene == "wait" then return 0 end
    return b.cursor
  end

  -- a press carried out: the game's cursor there, its A or B (its own menu sound left out: ours has played)
  local function quiet(b, fn, ...)
    local a = b.audio
    local real, eff = a and rawget(a, "effect"), a and a.effect
    if eff then
      a.effect = function(self, id, ...)
        if id ~= 0x54d and id ~= 0x548 and id ~= 0x552 then return eff(self, id, ...) end
      end
    end
    pressing = true
    local ok, err = pcall(fn, ...)
    pressing = false
    if eff then a.effect = real end
    if not ok then error(err, 0) end
  end
  local function send(b, key) return quiet(b, b.press, b, key) end
  local function act(b, id)
    if id == BALL then
      pressing = true
      pcall(deps.ball.press, true)
      pressing = false
      return
    end
    if id == ALL and deps.power and deps.power.skip() then return end
    if id == GIMMICK or id == NEXT then
      if deps.power then quiet(b, id == GIMMICK and deps.power.press or deps.power.cycle) end
      return
    end
    if id == ALL then return send(b, "a")
    elseif id == BACK then return send(b, "b") end
    if scene == "target" then
      if not M.targets[id].pick then return end
      b.cursor = M.targets[id].pick
    else b.cursor = id end
    return send(b, "a")
  end
  local function pressStep(b, t)
    M.pressId, M.pressK = nil, 0
    if not press then return end
    if press.scene ~= scene then press = nil return end
    local k = min(1, (t - press.at) / DOWN)
    if press.out then
      local from = max(press.out, press.at + HOLD)
      if t >= from then
        if press.act then
          press.act = nil
          act(b, press.id)
        end
        k = 1 - (t - from) / UP
        if k <= 0 then press = nil return end
      end
    elseif not press.inside then k = 0 end
    M.pressId, M.pressK = press.id, k
  end

  -- where a direction leads among our buttons
  local function moveTo(b, at, dir)
    if scene == "command" then return NAV[at] and NAV[at][dir] end
    local n, left, right = M.nMoves, M.nExtras > 0 and M.extras[1] ~= "", M.nExtras > 1 and M.extras[2] ~= ""
    if at > 4 then
      return dir == "up" and min(n, at == 5 and 3 or 4) or dir == "left" and left and 5 or dir == "right" and right and 6 or nil
    end
    local to = dir == "left" and at % 2 == 0 and at - 1 or dir == "right" and at % 2 == 1 and at + 1 or dir == "up" and at - 2 or dir == "down" and at + 2 or nil
    if dir == "down" and to > n and (left or right) then return (at % 2 == 0 and right or not left) and 6 or 5 end
    return to and to >= 1 and to <= n and to or nil
  end
  function Bp.key(b, key)
    if pressing or not Bp.isUp() or b ~= st or not ASKS[b.mode] then return false end
    focus = true
    local dir = DIR[key]
    if not dir or ASKS[b.mode] ~= scene then return false end
    local to
    if scene == "target" then to = form().reachFrom(b, dir)
    elseif scene == "choice" then to = (dir == "left" or dir == "up") and 1 or 2
    else to = moveTo(b, b.cursor, dir) end
    if to and to ~= b.cursor then
      b.cursor = to
      if deps.se then deps.se("ui.move") end
    end
    return true
  end

  function Bp.shows(draw, view, b, time, screen, ...)
    watchScene()
    if screen == nil and ASKS[b.mode] and Bp.isUp() and b == st then screen = 1 end
    return draw(view, b, time, screen, ...)
  end

  local function drop() st, scene, press = nil, nil, nil end
  local function step(G, vp, b, area, t)
    if st ~= b or t - shownAt > FRESH then
      if st ~= b then
        upAt = t
        for i = 1, 3 do M.c1[i], M.c2[i] = GREY[i], GREY[i] end
      end
      st, scene, press, ballsAt = b, nil, nil, -10
      if V.flush then V.flush() end
    end
    if sizeW and (sizeW ~= vp.width or sizeH ~= vp.height) and V.flush then V.flush() end
    sizeW, sizeH = vp.width, vp.height
    local got = deps.read(b)
    local s = ASKS[b.mode] or "wait"
    if s ~= scene then afterWords, scene, sceneAt, aimAt = scene == "wait", s, t, -10 end
    if t - ballsAt > 0.5 or t < ballsAt then ballsAt = t balls(b) end
    read(b, got)
    M.scene, M.focus, M.sel = s, focus, selOf(b)
    M.ball = s == "command" and deps.ball and deps.ball.offer() or nil
    M.cut = s == "wait" and overOff ~= nil and (t - cutAt < 0.1 or deps.power.scene())
    M.waiting = M.cut or s == "wait" and got.waits or false
    local h = b.hero
    if h and (lit.id ~= h.id or lit.form ~= h.form) then
      -- (asked once a Pokemon: the answer is a table made anew)
      local own = b.data:personal(h.id, h.form)
      lit.id, lit.form, lit[1] = h.id, h.form, own and K.TYPE[Gd.typeId(own.kind)] or GREY
      lit[2] = own and own.secondary and K.TYPE[Gd.typeId(own.secondary)] or lit[1]
    end
    local w1, w2 = lit[1], lit[2]
    for i = 1, 3 do
      M.c1[i] = M.c1[i] + (w1[i] - M.c1[i]) * 0.08
      M.c2[i] = M.c2[i] + (w2[i] - M.c2[i]) * 0.08
    end
    pressStep(b, t)
    local since = t - sceneAt
    M.enter = s == "wait" and 1 or min(1, since / ENTER)
    local w = (since - 0.12) % SWEEP_EVERY
    M.sweep = s ~= "wait" and since > 0.12 and w < SWEEP and w / SWEEP or nil
    local e = 1 - (1 - min(1, (t - upAt) / RISE)) ^ 3
    area[2] = area[2] + (vp.height - area[2]) * (1 - e)
    if overOff and (t - cutAt <= LIFT or deps.power.scene()) then overVp, overDue = vp, true
    else V.draw(G, vp, area, M, t) end
    shownAt = t
  end
  function Bp.frame(G, vp, t)
    t = now()
    local g = H.game()
    if deps.follow and deps.on() then deps.follow(g and g.battle or nil) end
    local b = wanted()
    local area = b and room(vp)
    if not area then
      if st and not (g and g.battle == st and st.script) then drop() end
      return false
    end
    local ok, err = pcall(step, G, vp, b, area, t)
    if not ok then
      failed = true
      drop()
      if deps.log then deps.log("the battle keeps the game's own buttons: %s", tostring(err)) end
      return false
    end
    return true
  end

  function Bp.pointer(ev)
    if type(ev) ~= "table" or not Bp.isUp() then return nil end
    local x, y = tonumber(ev.gameX) or tonumber(ev.x) or 0, tonumber(ev.gameY) or tonumber(ev.y) or 0
    if ev.phase == "pressed" then
      if ev.insideGame == false or not V.inside(x, y) then return nil end
      if afterWords and scene ~= "wait" and now() - sceneAt < SETTLE then return true end
      if press and not press.out then return true end
      if press and press.act and press.scene == scene then
        press.act = nil
        act(st, press.id)
      end
      local id = V.hitAt(x, y)
      focus = false
      press = { ptr = ev.id, id = id, scene = scene, at = now(), inside = id ~= nil }
      if id and id ~= ALL then
        if deps.se then deps.se(id == BACK and "ui.back" or id == NEXT and "ui.option" or id == GIMMICK and "ui.toggle" or "ui.confirm") end
        if deps.haptic then deps.haptic("select") end
      end
      return true
    end
    local p = press
    if not p or p.out or p.ptr ~= ev.id then return nil end
    if ev.phase == "moved" then p.inside = p.id ~= nil and V.hitAt(x, y) == p.id
    elseif ev.phase == "released" then
      if p.id and V.hitAt(x, y) == p.id then
        p.out, p.act = now(), true
        if p.id == ALL then p.at = p.at - HOLD end
      else press = nil end
    elseif ev.phase == "cancelled" then press = nil end
    return true
  end
  function Bp.state() return { up = Bp.isUp(), scene = scene, m = M, press = press, failed = failed, battle = st } end
  return Bp
end
