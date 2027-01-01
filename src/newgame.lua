-- The New Game screens (the option `titleMenu`, with the title's menu): the professor's speech, boy or girl, the names,
-- Gold / Silver / Crystal's clock, FireRed / LeafGreen's pages on the buttons and the world -- the game's own, running as
-- they are underneath, shown as a page of ours over the whole window (src/apps/newgame_view.lua). This is its state; the
-- game's side of it is a port: src/newgame_gen3.lua, src/gb/newgame.lua.
--
--   Ng = NewGame(deps)   deps: K, T, view, port, keyboard (src/keyboard.lua's Kb), tap(btn), on(), omni(), now,
--                        haptic(kind), se(name), safe(), isDown(btn), gear() -> Kanto Gear's on, log(fmt, ...)
--   Ng.frame(G, vp) -> true while the page is up ; Ng.veil(G, vp) ; Ng.pointer(ev) -> true | nil ; Ng.isUp() ; Ng.state()
--   Ng.typing() -> the keyboard's up (the port hands it the buttons) ; Ng.keys(input): a step of them -> true: this one is
--     for the game's own keyboard
--
-- The port:
--   at() -> true while it's on ; read(R): what's showing now, into R (cleared of nothing: every field set each time)
--     kind   "speech" | "guide" (the buttons) | "world" (pages of words) | "clock"
--     who    "prof" | "player" | "rival" | nil ; female ; both: a boy and a girl to pick from
--     ball, mon   a Poké Ball out, a Pokémon out of it ; species() -> which, for env.dexSprite
--     lines[1..nLines] what's printed so far ; book[1..nBook] every line of it, whole ; bookId ; arrow
--     items[1..nItems], sel (1..), menu "gender" | "yesno" | "names" | "topics" | nil
--     alone: the Pokémon by itself in the middle ; title: a word's key over the box in the professor's place
--     naming ; max (letters) ; seed (the name it falls back on) ; rival ; only[letter]: the letters it may have | nil
--     gone 0..1 the player shrinking into the world ; white 0..1
--     hour, minute, phase "hour" | "minute" | nil, value ; page, pages ; rows[i] = { btn, text } ; back
--            (backKey: the button that is, "b" unless it says)
--   pick(i) -> the cursor's on it and listening: A does it ; move(d) ; turn(d) the clock's ; name(s) the typed one
--   typed() -> the game's own keyboard: its letters, its page ("upper" | "lower" | "marks"), the key its cursor is on (as
--     Kb.key), a number for where that is ; type(text, page, key): these on it, without a sound (false: not yet). Kanto
--     Gear shows it on its screen, to be touched there, so the two are one: whichever changed is followed by the other
--   taps: a touch on Kanto Gear's comes as its cursor put there and a button (SELECT its page key, START its OK)
--   draw(who, female, cx, foot, h, alpha, k, shade)   a person, their feet at foot, about h units tall (k: scaled more ;
--     shade 0..1: in the dark)
--
-- It decides nothing and holds nothing up: a tap is the game's own A or B, a key its own cursor first. Anything that
-- fails leaves the game's own screens there.

local max, min = math.max, math.min
local FRESH, TAKEN = 0.5, 2.5
local DOWN, HOLD, UP = 0.05, 0.10, 0.10
local LIFT, REPEAT, FIRST = 0.55, 0.075, 0.38

return function(deps)
  local Ng = {}
  local K, T, P, port, Kb = deps.K, deps.T, deps.view, deps.port, deps.keyboard
  local ID = P.ID
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
  end
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local function haptic(kind) if deps.haptic then deps.haptic(kind) end end
  local function se(name) if deps.se then deps.se(name) end end
  local function shout(s) return K.upper and K.upper(s) or s:upper() end

  local R = { lines = {}, book = {}, items = {}, rows = {}, nLines = 0, nBook = 0, nItems = 0 }
  local M = { r = R, enter = 0, focus = true, pressK = 0, words = {}, c1 = { 60, 132, 255 }, c2 = { 30, 190, 170 } }
  local shownAt, enteredAt, failed, lang, was = -10, -10, false, nil, false
  local press, pend, veilAt, white = nil, nil, nil, false
  local menuWas, itemsWas = nil, {}
  local kb, held = nil, {}
  local their, our, odd = { on = false }, {}, false     -- (the two keyboards as they last agreed ; its cursor on a key ours hasn't)

  local function there()
    if failed or not deps.on() or (deps.omni and deps.omni()) then return false end
    return call(port.at) == true
  end
  function Ng.isUp() return now() - shownAt < FRESH and there() end
  function Ng.typing() return kb ~= nil and R.naming == true and Ng.isUp() end

  local function words()
    M.game = call(port.game)
    M.prof = T(port.prof or "ng.oak")
    M.next, M.back, M.ok, M.tap = shout(T("hint.next")), shout(T("hint.back")), shout(T("button.ok")), T("touch.tap")
    M.yourName, M.rivalName, M.guide, M.world = T("ng.your_name"), T("ng.rival_name"), T("ng.guide"), T("ng.world")
    M.kbOk = T("kb.ok")
    M.titleOf, M.title = nil, nil
    lang = T.code and T.code()
  end

  -- ------- the names, on our keyboard
  local function finish()
    local name = kb and kb.text:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if name == "" then name = R.seed or "" end
    if name == "" then
      se("ui.deny")
      return
    end
    se("ui.confirm")
    haptic("confirm")
    kb = nil
    M.kb = nil
    call(port.name, name)
  end
  local function typed(res)
    if res == "ok" then finish()
    elseif res == "typed" or res == "page" or res == "deleted" then
      se("ui.key")
      haptic("tick")
    elseif res then se("ui.deny") end
  end
  local function agree(t, touched)
    local text, page, key, spot = port.typed()
    if text == nil then their.on = false return end
    if their.on and (touched or text ~= their.text or spot ~= their.spot) then
      odd = not Kb.put(kb, text, page, key, t) and key ~= nil
    elseif not their.on or kb.text ~= our.text or kb.page ~= our.page or kb.cur ~= our.cur then
      odd = false
      their.on = port.type(kb.text, kb.page, Kb.key(kb)) ~= false
      if not their.on then return end
      text, page, key, spot = port.typed()
    else return end
    their.on, their.text, their.spot = true, text, spot
    our.text, our.page, our.cur = kb.text, kb.page, kb.cur
  end
  local function follow(t, touched)
    if not (kb and port.typed and deps.gear and deps.gear()) then return end
    local ok, err = pcall(agree, t, touched)
    if not ok then
      port.typed = nil
      if deps.log then deps.log("the game's own keyboard goes its own way: %s", tostring(err)) end
    end
  end
  -- (pressed and already let go: no finger's or pad's, a touch handed on by Kanto Gear)
  local function tapped(input, k)
    return port.taps and deps.gear and deps.gear() and input:wasPressed(k) and input.isDown ~= nil and call(input.isDown, input, k) == false
  end
  function Ng.keys(input)
    if not (kb and input and input.wasPressed) then return end
    local t = now()
    local function hit(k) return input:wasPressed(k) end
    follow(t, tapped(input, "a"))
    if odd and hit("a") then return true end
    if hit("left") then Kb.nav(kb, -1, 0) se("ui.move")
    elseif hit("right") then Kb.nav(kb, 1, 0) se("ui.move")
    elseif hit("up") then Kb.nav(kb, 0, -1) se("ui.move")
    elseif hit("down") then Kb.nav(kb, 0, 1) se("ui.move")
    elseif hit("a") then typed(Kb.type(kb, kb.cur, t))
    elseif hit("b") then typed(Kb.back(kb, t))
    elseif hit("select") then Kb.toggle(kb, tapped(input, "select")) se("ui.key")
    elseif hit("start") then
      Kb.toOk(kb)
      if tapped(input, "start") then typed("ok") else se("ui.move") end
    end
    follow(t)
  end

  -- ------- a press, carried out
  local function act(id)
    if id == ID.ALL or id == ID.NEXT then deps.tap("a")
    elseif id == ID.BACK then deps.tap(port.backKey or "b")
    elseif id >= ID.KEY then
      if kb then typed(Kb.type(kb, id - ID.KEY, now())) end
    elseif id <= R.nItems then pend = { i = id, menu = R.menu, till = now() + TAKEN } end
  end
  local function carry(t)
    -- (the game's cursor put on it ; A once it's listening again)
    if not pend then return end
    if R.menu ~= pend.menu or t > pend.till then pend = nil return end
    if call(port.pick, pend.i) == true then
      pend = nil
      deps.tap("a")
    end
  end
  local function pressK(t)
    M.pressId, M.pressK = nil, 0
    local p = press
    if not p or not p.id then return end
    -- (the clock's keys: held, they run)
    if (p.id == ID.UP or p.id == ID.DOWN) and p.inside and not p.out and t >= (p.nextAt or 0) then
      p.nextAt = t + (p.nextAt and REPEAT or FIRST)
      call(port.turn, p.id == ID.UP and 1 or -1)
      se("ui.move")
      haptic("tick")
    end
    if not p.out then
      if p.inside then M.pressId, M.pressK = p.id, min(1, (t - p.at) / DOWN) end
      return
    end
    local stay = max(p.out, p.at + DOWN + HOLD)
    if t < stay then M.pressId, M.pressK = p.id, 1
    elseif t < stay + UP then M.pressId, M.pressK = p.id, 1 - (t - stay) / UP end
    if p.act and t >= p.at + DOWN then
      p.act = nil
      if p.id ~= ID.UP and p.id ~= ID.DOWN then act(p.id) end
    end
    if t >= stay + UP then press = nil end
  end
  -- left and right go between two side by side, as up and down do in the game's list
  local function sideways()
    for i = 1, 2 do
      local k = i == 1 and "left" or "right"
      local on = deps.isDown and call(deps.isDown, k) == true or false
      if on and not held[k] and R.menu and R.nItems > 1 and not pend then
        M.focus = true
        call(port.move, i == 1 and -1 or 1)
      end
      held[k] = on
    end
  end

  -- ------- the frame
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
    P.draw(G, vp, sx, sy, sw, sh, M, t)
    return true
  end
  function Ng.frame(G, vp)
    local t = now()
    local on = there()
    if on then
      local ok, err = pcall(port.read, R)
      if not ok then
        failed = tostring(err)
        if deps.log then deps.log("the New Game screens keep the game's own look: %s", failed) end
      end
      on = ok and R.kind ~= nil
    end
    if not on then
      if was then
        was = false
        if not failed then veilAt, white = t, (R.white or 0) > 0.05 or (R.gone or 0) > 0.5 end
        press, pend, kb, M.kb, menuWas = nil, nil, nil, nil, nil
        P.rest()
      end
      return false
    end
    if not was then
      was, enteredAt, veilAt = true, t, nil
      words()
      P.reset(t)
    elseif lang ~= (T.code and T.code()) then words() end
    if R.naming then
      if not kb then
        kb = Kb.new("", R.max or 7)
        kb.only = R.only
        M.kb, M.kbAt = kb, t
        their.on, odd = false, false
      end
      follow(t)
    elseif kb then kb, M.kb = nil, nil end
    if R.menu ~= menuWas then menuWas, M.menuAt = R.menu, t end
    for i = 1, R.nItems do
      if itemsWas[i] ~= R.items[i] then
        itemsWas[i] = R.items[i]
        M.words[i] = shout(tostring(R.items[i]))
      end
    end
    if M.titleOf ~= R.title then M.titleOf, M.title = R.title, R.title and T(R.title) or nil end
    M.sel = R.sel or 1
    M.enter = max(0, min(1, (t - enteredAt) / 0.8))
    sideways()
    carry(t)
    pressK(t)
    M.tall = P.tall(vp)
    local ok, got = pcall(draw, G, vp, t)
    if not ok then
      failed, was = tostring(got), false
      if deps.log then deps.log("the New Game screens keep the game's own look: %s", tostring(got)) end
      return false
    end
    if got then shownAt = t end
    return got
  end
  -- (out of the light into the field: what the page ends on, lifting)
  function Ng.veil(G, vp)
    if not veilAt then return end
    local k = 1 - (now() - veilAt - 0.12) / LIFT
    if k <= 0 then
      veilAt = nil
      return
    end
    local v = white and 1 or 0
    G.setColor(v, v, v, min(1, k))
    G.rectangle("fill", 0, 0, tonumber(vp.width) or 0, tonumber(vp.height) or 0)
    G.setColor(1, 1, 1, 1)
  end

  -- ------- by touch: every one is ours while it's up
  function Ng.pointer(ev)
    if type(ev) ~= "table" or not Ng.isUp() then return nil end
    local x, y = tonumber(ev.gameX) or tonumber(ev.x) or 0, tonumber(ev.gameY) or tonumber(ev.y) or 0
    local t = now()
    if ev.phase == "pressed" then
      -- (typing: the next letter's finger may land before the last one's is up)
      if press and not kb then return true end
      M.focus = false
      local id = P.hitAt(x, y)
      press = { ptr = ev.id, id = id, at = t, inside = true }
      if id and id ~= ID.ALL then haptic("select") end
      -- (a letter as it's touched, like a phone's)
      if id and id >= ID.KEY then
        act(id)
        press = nil
      end
      return true
    end
    local p = press
    if not p or p.out or p.ptr ~= ev.id then return true end
    if ev.phase == "moved" then p.inside = p.id ~= nil and P.hitAt(x, y) == p.id
    elseif ev.phase == "released" then
      if p.id and P.hitAt(x, y) == p.id then p.out, p.act = t, true else press = nil end
    elseif ev.phase == "cancelled" then press = nil end
    return true
  end

  function Ng.flush() P.flush() end
  function Ng.state() return { up = Ng.isUp(), at = there(), m = M, r = R, failed = failed, kb = kb, pend = pend, veil = veilAt ~= nil } end
  return Ng
end
