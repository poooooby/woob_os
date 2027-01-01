-- A name typed on the player's second screen (a page of src/ds/lower.lua): WoobOS's keyboard (src/keyboard.lua) in place of
-- the game's, for whoever the game is naming -- you, your rival, a Pokémon, a Box, a group. Its question stays on the upper
-- screen, in the game's own box.
--
--   Np = NamePad(H, deps)   deps: K, T, Kb, board (src/gen4/nameboard.lua, src/gen5/nameboard.lua: the game's naming
--     screen), ground(G, vp, m, t, page) -> width, height ; ink() ; words (Wd) ; icon(mon, x, y, size, frame, alpha) ;
--     clean(text) -> the game's words without its codes ; now() ; se(name) ; haptic(kind)
--   Np.wrap(on) -> bool   the buttons too, while it's up and on() ; Np.state() (tests, drivers)
--
-- Every letter goes into the game's own screen as it's typed, and OK is that screen's OK pressed: what a name may be, what
-- an empty one becomes and what comes after are the game's.

local PAGE = { portraitAspect = 0, portraitWidth = 128, portraitHeight = 96, height = 96, minWidth = 128, maxWidth = 128 }
local M, KEY_H, HIT = 3, 11.5, 100
local ENTER = 0.26

return function(H, deps)
  local Np = { id = "name" }
  local K, Kb, Nb, T = deps.K, deps.Kb, deps.board, deps.T
  local M_ = { enter = 1, c1 = { 60, 132, 255 }, c2 = { 30, 190, 170 } }
  local cur, kb, since, ask, seed = nil, nil, 0, nil, nil
  local of, leaving = nil, false                         -- (which name it is ; typed, and fading out)
  local press, done = nil, false
  local hits, nHits = {}, 0
  local min, max, floor = math.min, math.max, math.floor

  -- (a name not seen before: its letters so far, and the screen's own words)
  local function take()
    local s, id, going = Nb.screen()
    leaving = going == true
    if s == cur and id == of then return s end
    cur, of, press, done = s, id, nil, false
    if not s then kb = nil return nil end
    kb, since = Kb.new(Nb.name(s), Nb.max(s)), deps.now()
    kb.only, kb.keyH = Nb.letters(), KEY_H
    ask, seed = (deps.clean(tostring(Nb.ask(s) or "")):gsub("%s+", " ")), Nb.seed(s)
    return s
  end
  function Np.up() return take() ~= nil end
  function Np.busy() return kb ~= nil and (deps.now() - since < ENTER or deps.now() - kb.typedAt < 0.3) end
  -- (drawn again at once for a letter, the ring, the caret's blink)
  function Np.mark() return kb and #kb.text * 4096 + kb.cur * 8 + (kb.page == "upper" and 2 or kb.page == "lower" and 4 or 6) + floor(deps.now() * 2.2) % 2 end

  -- ------- what a key does
  local function told() if cur then Nb.type(cur, kb.text, kb.page, Kb.key(kb)) end end
  local function typed(res)
    if res == "ok" then done = true
    elseif res == "typed" or res == "page" or res == "deleted" then
      deps.se("ui.key")
      deps.haptic("tick")
    elseif res then deps.se("ui.deny") end
    told()
  end
  local function button(k)
    local t = deps.now()
    if k == "left" then Kb.nav(kb, -1, 0) elseif k == "right" then Kb.nav(kb, 1, 0)
    elseif k == "up" then Kb.nav(kb, 0, -1) elseif k == "down" then Kb.nav(kb, 0, 1)
    elseif k == "a" then return typed(Kb.type(kb, kb.cur, t))
    elseif k == "b" then return typed(Kb.back(kb, t))
    elseif k == "select" then Kb.toggle(kb) deps.se("ui.key") return told()
    elseif k == "start" then
      -- (START: to OK; on it already, done)
      if Kb.key(kb) == "OK" then done = true else Kb.toOk(kb) end
    end
    deps.se("ui.move")
    told()
  end
  -- (in the game's step)
  function Np.tick()
    if not (take() and done) or leaving then return end
    done = false
    local s = cur
    Nb.type(s, (kb.text:gsub("%s+$", "")), kb.page, "OK")
    deps.haptic("confirm")
    return Nb.enter(s)
  end

  function Np.pointer(ev)
    if not take() then return nil end
    if leaving then press = nil return true end
    if ev.phase == "pressed" and not press then
      press = true
      for i = nHits, 1, -1 do
        local h = hits[i]
        if ev.x >= h[1] and ev.y >= h[2] and ev.x < h[1] + h[3] and ev.y < h[2] + h[4] then
          if h[5] > 0 then typed(Kb.type(kb, h[5], deps.now())) end
          break
        end
      end
    elseif ev.phase == "released" or ev.phase == "cancelled" then press = nil end
    return true
  end

  -- ------- the page
  function Np.draw(G, vp, t)
    local s = take()
    if not s then return false end
    local pw, ph = deps.ground(G, vp, M_, t, PAGE)
    local e = K.outCubic(min(1, (t - since) / ENTER))
    local w = pw - M * 2
    local h = Kb.height(w, KEY_H)
    local y = ph - M - h
    local head = y - 2
    local x, size, line = 6, min(8.5, head * 0.36), head / 2 + 1
    -- (Retro's head is a strip across its top)
    local strip = K.retro()
    if strip then size, line = 7, 7 end
    local mon = Nb.mon(s)
    if mon and deps.icon then
      local pic = strip and 13 or min(22, head - 2)
      deps.icon(mon, x, line - pic / 2, pic, floor(t * 3) % 2, 1)
      K.rescissor()
      x = x + pic + 4
    end
    deps.words.draw(ask, x, line, size, nil, nil, nil, pw - x - 6, false, 1, deps.ink())
    Kb.draw(kb, M, y + (1 - e) * 10, w, t, HIT, T("kb.ok"), seed)
    nHits = 0
    for i = 1, #K.hits do
      local r = K.hits[i]
      if r.kind == "win" and type(r.arg) == "number" then
        nHits = nHits + 1
        local o = hits[nHits] or {}
        hits[nHits] = o
        o[1], o[2], o[3], o[4], o[5] = r[1], r[2], r[3], r[4], max(0, r.arg - HIT)
      end
    end
    return true
  end

  function Np.wrap(on)
    return Nb.wrap(function(s, key)
      if not on() or take() ~= s then return false end
      if key and not leaving then button(key) end
      return true
    end)
  end
  function Np.state() return { kb = kb, screen = cur, ask = ask, hits = hits, nHits = nHits, done = done } end
  return Np
end
