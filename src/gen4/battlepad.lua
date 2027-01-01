-- The touch battle panel (src/battlepad.lua: what it is) on HeartGold / SoulSilver, drawn by the same page
-- (src/apps/battlepad_view.lua): on an upright window, a battle's commands as big buttons in the space under the picture.
--
--   Bp = BattlePad(H, Gd, deps)   deps: K, T, view (V) ; on() ; eff() ; se(name) ; haptic(kind) ; now() ; log(fmt, ...) ;
--     read(battle) -> what's asked, read by src/gen4/battleui.lua (Bu.peek) ; follow(battle | nil) its species met
--   Bp.frame(G, vp, t) -> true while it's up ; Bp.pointer(ev) ; Bp.isUp() ; Bp.keepsPad() ; Bp.state()
--   Bp.key(battle, key) -> true: a direction, gone about our buttons ; Bp.pressing() -> our own press goes to the game now
--   Bp.shows(draw, battle, ...)   the game's battle drawn under it: its field, never its lower screen
--
-- It decides nothing: a button puts the game's cursor there and presses A or B in the game's own battle.
-- On one screen the game swaps its field for the lower screen while it asks. Its own step before that ("field", the
-- question over the field) is what it draws here all the time, for the length of the draw only.
-- The game's own: both screens shown, a window that isn't upright, a lesson, a link battle, its Bag and Pokemon panels.

local max, min = math.max, math.min
local BACK, ALL, GIMMICK, NEXT, AUX, BALL = 9, 10, 11, 12, 13, 14
local GREY = { 120, 124, 140 }
local NAV = { { left = 2, right = 3, down = 4 }, { up = 1, right = 4 }, { up = 1, left = 4 }, { up = 1, left = 2, right = 3 } }
-- our commands (FIGHT, BAG, POKéMON, RUN) as the game's cursor numbers them ; whom to aim at, theirs above, as they stand
local CURSOR, COMMAND = { 1, 2, 4, 3 }, { 1, 2, 4, 3 }
local PLACE, BUTTON = { 4, 2, 1, 3 }, { 3, 2, 4, 1 }
local SEAT = { { 1, 1 }, { 2, 1 }, { 1, 2 }, { 2, 2 } }
local DIR = { w = "up", a = "left", s = "down", d = "right", up = "up", down = "down", left = "left", right = "right" }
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

  local st, scene, press = nil, nil, nil
  local upAt, shownAt, sceneAt, ballsAt, aimAt = -10, -10, -10, -10, -10
  local focus, failed, pressing, afterWords = false, false, false, false
  local sizeW, sizeH = nil, nil
  local AREA = { 0, 0, 1, 1 }
  local foes, can = {}, {}
  local M = { scene = "wait", sel = 1, focus = false, c1 = { 120, 124, 140 }, c2 = { 120, 124, 140 }, mine = {}, labels = nil,
              moves = { {}, {}, {}, {} }, nMoves = 0, targets = { {}, {}, {}, {} }, choices = nil, nChoices = 0, effWords = {},
              back = "", tap = "", skip = "", gim = { n = 0 }, gimWord = "", balls = true, canBack = false }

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

  -- the battle it may be up for, or nil
  local function wanted()
    if failed or not (V and deps.on()) then return nil end
    local g = H.game()
    local b = g and g.battle
    if type(b) ~= "table" or g.dualScreen or b.transition or b.panel or b.tutorialMode or b.duel or b.nicknaming or b.phase == "done"
      or g.pc or g.namingScreen then return nil end
    local list = g.stack and g.stack.states
    for i = 1, type(list) == "table" and #list or 0 do if not H.mine(list[i]) then return nil end end
    return b
  end
  local function room(vp)
    local ww, wh = tonumber(vp.width) or 0, tonumber(vp.height) or 0
    if ww <= 0 or wh <= ww then return nil end
    local Skin = H.engine("src.core.TouchSkin")
    if Skin and Skin.active then return nil end
    local y, low = math.floor((tonumber(vp.gameY) or 0) + (tonumber(vp.gameHeight) or 0) + 0.5), wh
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
    local hp = tonumber(mon.hp)
    if hp and hp <= 0 then return "out" end
    return mon.status and "hurt" or "ok"
  end
  -- (what changes seldom, twice a second: the words, the option, the parties' Balls)
  local function balls(b)
    M.back, M.tap, M.skip, M.eff = shout(T("hint.back")), shout(T("touch.tap")), shout(T("hint.skip")), deps.eff()
    M.effWords.up, M.effWords.down, M.effWords.none = T("touch.super"), T("touch.weak"), T("touch.none")
    for i = 1, 4 do M.moves[i].t = nil end
    local mine, theirs = b.lineup and call(b.lineup, b, 1), b.trainer and b.lineup and call(b.lineup, b, 2)
    for i = 1, 6 do
      M.mine[i] = status(mine and mine[1] and mine[1][i])
      foes[i] = status(theirs and theirs[1] and theirs[1][i])
    end
    M.foes = foes[1] and foes or nil
    M.balls = not b.safari
  end
  local function monAt(b, place)
    local s = SEAT[place]
    local list = s[1] == 1 and b.allies or b.foes
    local mon = list and list[s[2]]
    return mon and (tonumber(mon.hp) or 0) > 0 and mon or nil
  end
  -- what's asked, on our buttons
  local function read(b, got)
    local ask = got.ask
    M.labels = ask.labels
    M.sp = not b.safari and b.ally and b.ally.species or nil
    V.shiny = M.sp ~= nil and call(Gd.shiny, b.ally) == true
    M.nMoves = ask.n
    for i = 1, ask.n do
      local from, v = ask.moves[i], M.moves[i]
      if v.src ~= from.pp then
        v.src, v.pp = from.pp, (from.pp:gsub("^PP ", ""))
        v.dry = v.pp:match("^0/") ~= nil
      end
      if v.t ~= from.type then v.t, v.tn = from.type, shout(tostring(T("type." .. from.type) or "")) end
      v.n, v.empty, v.k, v.none = from.name, from.off or v.dry, from.eff, from.name == "" or nil
    end
    if b.menu == "target" and now() - aimAt > 0.2 then
      aimAt = now()
      for i = 1, 4 do can[i] = false end
      local Tg = H.engine("src.core.game4.battle.Targets")
      for _, place in ipairs(Tg and call(Tg.choices, b) or {}) do can[place] = true end
      local mv = b.pendingMove
      for i = 1, 4 do
        local place, v = PLACE[i], M.targets[i]
        local mon = monAt(b, place)
        v.foe, v.on = i <= 2, can[place]
        v.n = mon and Gd.monName(mon) or nil
        v.sp = mon and mon.species or nil
        v.k = v.on and v.foe and mv and got.against(b, mv, mon, M.eff, (ask.moves[ask.sel] or mv).over) or nil
      end
    end
    M.choices, M.nChoices = got.choices, got.nChoices
    if ask.gim then M.gim, M.gimWord, M.gimShort = ask.gim, ask.gimWord, ask.gimLines[2] and ask.gimLines[1] or nil end
  end
  local function selOf(b)
    if scene == "command" then return COMMAND[b.cursor] or 1
    elseif scene == "moves" then return b.cursor
    elseif scene == "target" then return BUTTON[b.cursor] or 1
    elseif scene == "choice" then return b.cursor == 1 and 1 or 2 end
    return 0
  end

  -- a press carried out: the game's cursor there, its A or B (its own menu sound left out: ours has played)
  local function quiet(b, fn, ...)
    local a = b.audio
    local real, eff = a and rawget(a, "effect"), a and a.effect
    if eff then
      a.effect = function(self, id, ...)
        if id ~= 1500 and id ~= 1501 then return eff(self, id, ...) end
      end
    end
    pressing = true
    local ok, err = pcall(fn, ...)
    pressing = false
    if eff then a.effect = real end
    if not ok then error(err, 0) end
  end
  local function send(b, key) return quiet(b, b.keypressed, b, key) end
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
    if id == ALL then return send(b, "z")
    elseif id == BACK then return send(b, "x")
    elseif id == AUX then return send(b, "escape") end
    if scene == "command" then b.cursor = CURSOR[id]
    elseif scene == "target" then
      if not M.targets[id].on then return end
      local place = PLACE[id]
      b.cursor, b.column = place, (place == 4 or place == 1) and 1 or 2
    else b.cursor = id end
    return send(b, "z")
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

  function Bp.key(b, key)
    if pressing or not Bp.isUp() or b ~= st or b.anim or b.phase ~= "choose" or b.panel then return false end
    focus = true
    local dir = DIR[key]
    if not dir or b.emptyPP or b.blockedNotice then return false end
    local at, to = selOf(b), nil
    if scene == "command" then to = NAV[at] and NAV[at][dir]
    elseif scene == "moves" or scene == "target" then
      to = dir == "left" and at % 2 == 0 and at - 1 or dir == "right" and at % 2 == 1 and at + 1 or dir == "up" and at - 2 or dir == "down" and at + 2 or nil
      if scene == "target" and to and M.targets[to] and not M.targets[to].on and (dir == "up" or dir == "down") then
        to = to % 2 == 1 and to + 1 or to - 1
      end
      if to and (to < 1 or to > (scene == "moves" and M.nMoves or 4) or scene == "target" and not M.targets[to].on) then to = nil end
    elseif scene == "choice" then to = (dir == "left" or dir == "up") and 1 or 2
    else return false end
    if to and to ~= at then
      if scene == "command" then b.cursor = CURSOR[to]
      elseif scene == "target" then b.cursor, b.column = PLACE[to], to % 2 == 1 and 1 or 2
      else b.cursor = to end
      if deps.se then deps.se("ui.move") end
    end
    return true
  end

  function Bp.shows(draw, b, ...)
    watchScene()
    if b.phase ~= "choose" or b.panel or not Bp.isUp() or b ~= st then return draw(b, ...) end
    local menu, asking, message, printer = b.menu, b.asking, b.message, b.printer
    -- (what it has to say about a move is said on its lower screen: here it's the question's place)
    local refused = b.blockedNotice and b.blockedNotice.text or b.emptyPP and Gd.text(197, 823)
    b.menu, b.asking = "field", true
    if refused then b.message, b.printer = refused, nil end
    local ok, err = pcall(draw, b, ...)
    b.menu, b.asking, b.message, b.printer = menu, asking, message, printer
    if not ok then error(err, 0) end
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
    local s = got.asking and "choice" or got.panel == "command" and "command" or got.panel == "moves" and b.menu or "wait"
    if b.anim then s = "wait" end
    if s ~= scene then afterWords, scene, sceneAt, aimAt = scene == "wait", s, t, -10 end
    if t - ballsAt > 0.5 or t < ballsAt then ballsAt = t balls(b) end
    read(b, got)
    M.scene, M.focus, M.sel = s, focus, selOf(b)
    M.ball = s == "command" and deps.ball and deps.ball.offer() or nil
    M.aux = s == "command" and b.double and "HP" or nil
    M.cut = s == "wait" and overOff ~= nil and (t - cutAt < 0.1 or deps.power.scene())
    M.waiting = M.cut or s == "wait" and got.waits or false
    local who = not b.safari and b.ally or nil
    local w1 = who and K.TYPE[who.primary] or K.TYPE[12] or GREY
    local w2 = who and who.secondary and K.TYPE[who.secondary] or w1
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
      if st and not (g and g.battle == st) then drop() end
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
