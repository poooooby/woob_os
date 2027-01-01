-- The save screen for touch (the option `touchStart`, with the START menu's keys): the game's own SAVE drawn as a page
-- of the same sheet (src/apps/savepad_view.lua). FireRed, LeafGreen, Ruby, Sapphire, Emerald.
--
--   Sv = SavePad(engine, deps)   deps: K, T, view (startpad_view's P, its page set by savepad_view), on(), omni(),
--     se, haptic, now, place, hp, egg, status, safe, log: as src/startpad.lua's
--   Sv.wrap() ; Sv.frame(G, vp, t) -> true while it's drawn ; Sv.pointer(ev) -> true | nil ; Sv.isUp() ; Sv.state()
--
-- It decides nothing and writes nothing: a key sets the game's cursor and calls its own `confirm` / `cancel`, in the
-- game's step. The questions, the write, what a failed write says and what comes after are the game's
-- (`SaveMenu._phase`: confirm, overwrite, saving_msg, saving, saved, save_failed), whoever opened it: START, a link
-- room, the Battle Frontier. The one thing it adds is a moment: the write holds the game still, so it waits until
-- "Saving" has been drawn.

local max, min, abs = math.max, math.min, math.abs
local OPEN, SHUT, ENTER = 0.24, 0.16, 0.30
local DOWN, HOLD, UP = 0.05, 0.10, 0.10
local FRESH, SLOP, PULL = 0.5, 5, 26
local DRAWN, WAIT = 3, 0.6     -- (frames "Saving" is drawn before the write ; seconds it waits for them at most)

return function(engine, deps)
  local Sv = {}
  local K, T, P = deps.K, deps.T, deps.view
  local YES, NO = P.SAVE, P.CLOSE       -- (where SAVE and CLOSE were: the thumb's already there)
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(f, ...)
    if ok then return a, b, c, d end
  end
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local function menu() return engine("src.ui.game3.save_menu") end
  local function top()
    local St = engine("src.ui.game3.stack")
    return St and call(St.top) or nil
  end
  local function haptic(kind) if deps.haptic then deps.haptic(kind) end end
  local function shout(s) return K.upper and K.upper(s) or s:upper() end

  local page = { stats = { {}, {}, {} }, nStats = 0 }
  local M = { scene = "save", slide = 0, sel = YES, focus = false, tiles = {}, nTiles = 0, bars = {}, mons = nil, top = 0,
              enter = 1, step = 0, c1 = { 60, 132, 255 }, c2 = { 30, 190, 170 }, page = page }
  local own = {}
  local openAt, shutAt, shownAt = -10, -10, -10
  local wasUp, failed, made = false, false, false
  local press, todo, lay = nil, nil, nil
  local writing, drawn, waitFrom = false, 0, 0   -- (a Yes of the game's that writes at once, held till it's drawn)

  local function takes()
    local SM = menu()
    if not (SM and SM.open) or failed or not deps.on() then return false end
    if deps.omni and deps.omni() then return false end
    local l = top()
    return l ~= nil and l.id == "save"
  end
  function Sv.isUp() return takes() and now() - shownAt < FRESH end

  -- what's shown: "ask", "over", "saving", "saved", "failed"
  local KIND = { confirm = "ask", overwrite = "over", saving = "saving", saving_msg = "saving", saved = "saved",
                 save_failed = "failed" }
  local function kind(SM) return writing and "saving" or KIND[SM._phase] or "ask" end

  -- ------- the page's words, made once a screen (the write changes nothing on it)
  local function stat(i, label, value)
    page.stats[i].label, page.stats[i].value = shout(label), value
    page.nStats = i
  end
  local function build(SM)
    made = true
    local s = SM._session or {}
    M.place = deps.place and call(deps.place) or nil
    page.name = tostring(s.name or s.playerName or "")
    stat(1, T("tc.badges"), tostring(call(SM.countBadges, s) or 0))
    if call(SM.hasDex, s) then stat(2, T("start.pokedex"), tostring(call(SM.countDex, s) or 0)) end
    local pt = s.playtime or s.playTime or {}
    stat(page.nStats + 1, T("start.time"), ("%d:%02d"):format(tonumber(pt.hours or s.playTimeHours or s.hours) or 0,
      tonumber(pt.minutes or s.playTimeMinutes or s.minutes) or 0))
    -- (resting in the Battle Pyramid: the game's own question, and a plain Yes / No)
    page.rest = nil
    pcall(function()
      local py = engine("src.core.game3.rse.init").system("pyramid")
      if py and py.inPyramid(s) then
        local said = engine("src.core.game3.scripting.text_ir").toPlain(py.manifest().confirmRest.ir)
        page.rest = said:gsub("%s*\n%s*", " ")
      end
    end)
    page.yes, page.over, page.no, page.ok = shout(T("start.save")), shout(T("start.overwrite")), shout(T("button.cancel")),
      shout(T("button.ok"))
    if page.rest then page.yes = shout(T("touch.yes")) end
    M.mons = s.party
    for i = 1, 6 do
      local b = M.bars[i] or {}
      M.bars[i] = b
      local mon = M.mons and M.mons[i]
      local hp, most
      if mon then hp, most = call(deps.hp, mon) end
      b.k = most and most > 0 and max(0, min(1, (hp or 0) / most)) or 1
      b.egg = mon ~= nil and deps.egg ~= nil and call(deps.egg, mon) == true
      b.st, b.word = nil, nil
      if mon and not b.egg and b.k > 0 and deps.status then b.st, b.word = call(deps.status, mon) end
    end
  end
  local SAY = { ask = "start.save_ask", over = "start.save_over", saving = "start.saving", saved = "start.saved",
                failed = "start.save_failed" }

  -- ------- doing it, in the game's step
  local function hold() writing, drawn, waitFrom = true, 0, now() end
  local function confirm(SM)
    -- (FireRed / LeafGreen write inside this Yes)
    if SM._phase == "overwrite" and SM.cursor == 1 and not SM._rse then
      if deps.se then deps.se("ui.confirm") end
      return hold()
    end
    return own.confirm()
  end
  local function choose(id)
    local SM = menu()
    if not SM or writing then return end
    local k = kind(SM)
    if k == "ask" or k == "over" then
      if id == YES then SM.cursor = 1 elseif id == NO then SM.cursor = 2 else return end
      return confirm(SM)
    elseif k == "saved" and SM._rse then return   -- (it closes by itself in a second)
    elseif k ~= "saving" then return own.confirm() end
  end

  -- ------- the game's screen, stood in for (Sv.wrap)
  function Sv.onDraw(o)
    if takes() then
      local t = now()
      if writing or t - shownAt < FRESH or t - openAt < FRESH then return end
    end
    return o()
  end
  function Sv.onShow(o, ...)
    local r = o(...)
    openAt, wasUp, made = now(), false, false
    writing, press, todo, M.focus, waitFrom = false, nil, nil, false, 0
    return r
  end
  function Sv.onMove(o, ...)
    if Sv.isUp() then
      if writing then return end
      M.focus = true
      haptic("tick")
    end
    return o(...)
  end
  function Sv.onConfirm(o, ...)
    if not Sv.isUp() then return o(...) end
    if writing then return end
    M.focus = true
    return confirm(menu())
  end
  function Sv.onCancel(o, ...)
    if writing then return end
    return o(...)
  end
  function Sv.onUpdate(o, ...)
    local SM = menu()
    if writing then
      if drawn < DRAWN and now() - waitFrom < WAIT then return end
      writing = false
      -- (closed or changed under it: nothing is written)
      if SM and SM.open and SM._phase == "overwrite" and not SM._rse then
        SM.cursor = 1
        own.confirm()
      end
      -- (the write may have taken a while: still up)
      shownAt, waitFrom = now(), 0
      return o(...)
    end
    if Sv.isUp() then
      if todo then
        local id = todo
        todo = nil
        choose(id)
      end
      if SM._phase == "saving_msg" then
        if waitFrom == 0 then drawn, waitFrom = 0, now() end
        if drawn < DRAWN and now() - waitFrom < WAIT then return end
        o(...)
        waitFrom, shownAt = 0, now()
        return
      end
    end
    return o(...)
  end
  function Sv.wrap()
    local SM = menu()
    if not (SM and SM.show and SM.draw and SM.confirm and SM.cancel and SM.move and SM.update) then return false end
    local slot = SM.__woobOsSave
    if not slot then
      slot = { own = {} }
      SM.__woobOsSave = slot
      for name, method in pairs({ draw = "onDraw", show = "onShow", move = "onMove", confirm = "onConfirm",
                                  cancel = "onCancel", update = "onUpdate" }) do
        local o = SM[name]
        slot.own[name] = o
        SM[name] = function(...) return slot.impl[method](o, ...) end
      end
    end
    slot.impl = Sv
    own = slot.own
    return true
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
    if deps.safe and not vp.whole then
      local a, b, c, d = call(deps.safe)
      -- (within the game's own part: the rest of the window may be Kanto Gear's)
      if a and b and c and d then c, d = math.min(c, ww - a), math.min(d, wh - b) end
      if a and b and c and d and c > ww * 0.5 and d > wh * 0.5 then sx, sy, sw, sh = a, b, c, d end
    end
    lay = P.layout(ww, wh, sx, sy, sw, sh, vp.whole)
    M.step = math.floor(t * 3) % 2
    P.draw(G, vp, lay, M, t)
    return true
  end
  function Sv.frame(G, vp, t)
    t = now()
    if not takes() then
      -- (put away with nothing after it: it slides off; back to START, its keys are there at once)
      if wasUp then wasUp, writing, shutAt = false, false, t end
      local SM = menu()
      local gone = (t - shutAt) / SHUT
      if gone < 1 and lay and not lay.full and not failed and SM and not SM.open and top() == nil then
        M.slide, M.pressId = 1 - gone * gone, nil
        return draw(G, vp, t)
      end
      return false
    end
    local SM = menu()
    if not made then
      build(SM)
      page.kind = nil
    end
    local k = kind(SM)
    if k ~= page.kind then
      -- (the sheet's there already when START's keys were: only its page comes in)
      if page.kind == nil then
        local St = engine("src.ui.game3.start_menu")
        if St and St.open then M.sheet = t - OPEN else M.sheet = t end
      end
      page.kind, page.since = k, t
      -- (Ruby / Sapphire / Emerald go on by themselves a second after)
      page.auto = k == "saved" and SM._rse == true
      page.say = k == "ask" and page.rest or T(SAY[k])
      press, todo = nil, nil
      if k == "saved" then haptic("select") end
    end
    wasUp = true
    M.sel = (k == "ask" or k == "over") and SM.cursor ~= 1 and NO or YES
    local e = max(0, min(1, (t - M.sheet) / OPEN))
    M.slide = 1 - (1 - e) ^ 3
    M.enter = max(0, min(1, (t - page.since) / ENTER))
    pressK(t)
    local ok, got = pcall(draw, G, vp, t)
    if not ok then
      failed = true
      if deps.log then deps.log("the save screen keeps the game's own look: %s", tostring(got)) end
      return false
    end
    if k == "saving" then drawn = drawn + 1 end
    shownAt = t
    return got
  end

  -- ------- by touch: every one is ours while it's up
  function Sv.pointer(ev)
    if type(ev) ~= "table" or not Sv.isUp() then return nil end
    local x, y = tonumber(ev.gameX) or tonumber(ev.x) or 0, tonumber(ev.gameY) or tonumber(ev.y) or 0
    local ux, uy = P.unit(x, y)
    local t, k = now(), page.kind
    if ev.phase == "pressed" then
      if press then return true end
      M.focus = false
      local inside = P.inside(x, y)
      local id = inside and k ~= "saving" and P.hitAt(x, y) or nil
      press = { ptr = ev.id, id = id, at = t, inside = true, ux = ux, uy = uy, field = not inside }
      if id then haptic("select") end
      return true
    end
    local p = press
    if not p or p.out or p.ptr ~= ev.id then return true end
    if ev.phase == "moved" then
      if abs(ux - p.ux) > SLOP or abs(uy - p.uy) > SLOP then p.moved = true end
      p.inside = p.id ~= nil and P.hitAt(x, y) == p.id
    elseif ev.phase == "released" then
      local dx, dy = ux - p.ux, uy - p.uy
      -- (the way the menu goes, not a finger that drifted)
      local away = p.moved and not (lay and lay.full) and (lay and lay.side and dx > PULL and dx > math.abs(dy) or not (lay and lay.side) and dy > PULL and dy > math.abs(dx))
      if p.id and P.hitAt(x, y) == p.id then p.out, p.act = t, true
      else
        press = nil
        -- (swept away, or the field tapped: No; once it's said how it went, a tap anywhere)
        if k ~= "saving" and (away or not p.moved and (p.field and not P.inside(x, y) or k == "saved" or k == "failed")) then
          todo = NO
        end
      end
    elseif ev.phase == "cancelled" then press = nil end
    return true
  end

  function Sv.busy() return press ~= nil or M.enter < 1 or writing or page.kind == "saving" or page.auto == true end
  function Sv.flush() P.flush() end
  function Sv.state() return { up = Sv.isUp(), m = M, page = page, writing = writing, lay = lay, failed = failed } end
  return Sv
end
