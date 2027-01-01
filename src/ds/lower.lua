-- The DS games' lower screen in WoobOS's look, on a second screen of the player's own (the option "secondScreen"): a
-- handheld's built-in one, which the engine finds by itself (src/core/ds/Companion.lua). The window has the game's upper
-- screen alone then; what the game draws on its lower one goes to that display, touches come back from it.
--
--   Lw = Lower(H, deps)   deps: K, now(), on() -> the option, log(fmt, ...), pages (the first one up is shown) ; each:
--     { id, up() -> bool, draw(G, vp, t) -> drawn, busy() -> something moves, mark() -> drawn again at once when it changes,
--       pointer(ev) -> true | nil (ev: x, y in the page's pixels), tick() (in the game's step), fades = true (with the game) }
--   Lw.wrap()       the engine's second screen, once per process ; Lw.rest(): another game, maybe without us
--   Lw.on() -> bool a picture of ours may stand there: the option, a display that takes pictures, both screens of the game up
--   Lw.page() -> the page up | nil ; Lw.pointer(ev) -> true | nil (the shell: ev.id == Lw.ID) ; Lw.state()
--
-- Never with Kanto Gear or anything else that takes the second screen: the engine gives it up by itself, and Lw.on() is
-- false. Two displays in one window (a phone, a computer) are left alone too. A page that fails, or has nothing to draw,
-- leaves the game's own lower screen, which is drawn all the while.
--
-- The engine keeps that picture at 512 x 384 and makes its canvas once: ours takes its place, W x H, so that words are sharp;
-- the game's own picture is drawn that much larger on it. It reads the canvas back for each picture sent, so a page is drawn
-- again only as often as it moves: a draw left out sends nothing, and the display keeps what it has.

local W, H_ = 768, 576
local GAME_W, GAME_H = 512, 384
local FAST, SLOW = 1 / 30, 1 / 12

return function(H, deps)
  local Lw = { ID = "companion", W = W, H = H_ }
  local K = deps.K
  local slot = nil                                       -- (the engine's two functions, and ours in them)
  local failed, big = false, false
  local shown, marked, nextAt = nil, nil, 0
  local VP = { width = W, height = H_, noSafeArea = true, whole = true }
  local EV = { id = Lw.ID, phase = "pressed", x = 0, y = 0 }
  local held = nil                                       -- (the page a finger went down on)

  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(f, ...)
    if ok then return a, b, c, d end
  end
  local function now() return deps.now() end
  local function Companion() return H.engine("src.core.ds.Companion") end

  function Lw.on()
    if failed or not slot or deps.on() ~= true then return false end
    local g, C = H.game(), Companion()
    return type(g) == "table" and g.dualScreen == true and C ~= nil and call(C.apart) == true and H.both(g) == true
  end
  function Lw.page()
    if not Lw.on() then return nil end
    for _, p in ipairs(deps.pages) do if call(p.up) == true then return p end end
    return nil
  end

  -- ------- the picture
  local function fading()
    local g = H.game()
    return g ~= nil and H.fading(g) == true
  end
  local function drawPage(p, G, w, h)
    local t = now()
    VP.width, VP.height = w, h
    K.exactFonts(true)
    local ok, got = pcall(p.draw, G, VP, t)
    K.exactFonts(false)
    if not ok then error(got, 0) end
    if got and p.fades and fading() then
      G.push("all")
      G.origin()
      G.scale(w / 256, h / 192)
      pcall(H.drawFade, G, H.game())
      G.pop()
    end
    return got == true
  end
  local makeReal, wanted, theirs = nil, nil, nil
  -- (the engine's canvas for this picture, made on its first draw ; it's kept, the option turned off or not)
  local function make(w, h, ...)
    if w == GAME_W and h == GAME_H and deps.on() == true then w, h, big = W, H_, true end
    return makeReal(w, h, ...)
  end
  local function paint(bottom)
    local G = love.graphics
    G.newCanvas = makeReal
    local c = G.getCanvas()
    local w, h = GAME_W, GAME_H
    if c and c.getDimensions then w, h = c:getDimensions() end
    if wanted then
      local d0 = K.depth(G)
      G.push("all")
      local ok, got = pcall(drawPage, wanted, G, w, h)
      K.unwind(d0 and d0 + 1, G)
      G.pop()
      if ok and got then return end
      if not ok then
        failed = true
        if deps.log then deps.log("the second screen keeps the game's own look: %s", tostring(got)) end
      end
      G.setCanvas(c)
      G.clear(0, 0, 0, 1)
      G.setColor(1, 1, 1, 1)
    end
    if w ~= GAME_W then G.scale(w / GAME_W, h / GAME_H) end
    return theirs(bottom)
  end
  local on = {}
  function on.draw(bottom, display)
    local p, t = Lw.page(), now()
    if p then
      local mark = call(p.mark)
      if p == shown and mark == marked and t < nextAt then return end
      shown, marked = p, mark
      -- (in step with the clock, a late frame not made up for)
      local every = (fading() or call(p.busy) == true) and FAST or SLOW
      nextAt = nextAt + every
      if nextAt < t or nextAt > t + every then nextAt = t + every end
    else shown, marked = nil, nil end
    local G = love.graphics
    wanted, theirs, makeReal = p, display, G.newCanvas
    G.newCanvas = make
    local ok, err = pcall(slot.draw, bottom, paint)
    G.newCanvas = makeReal
    wanted, theirs = nil, nil
    if not ok then error(err, 0) end
  end
  function on.tick()
    if not Lw.on() then held = nil return end
    for _, p in ipairs(deps.pages) do
      if p.tick then
        local ok, err = pcall(p.tick)
        if not ok then
          failed = true
          if deps.log then deps.log("the second screen keeps the game's own look: %s", tostring(err)) end
          return
        end
      end
    end
  end

  -- ------- a finger on it. The engine hands it on with the place its lower screen would have in the window: where it is
  -- on the picture, in that picture's pixels, is noted as the display says it
  local poll, px, py = nil, 0, 0
  local function noted(...)
    local said = poll(...)
    if type(said) == "string" then
      local phase, x, y = said:match("^(%a+),(%-?[%d.]+),(%-?[%d.]+)$")
      if phase == "down" or phase == "move" then px, py = tonumber(x) or px, tonumber(y) or py end
    end
    return said
  end
  function on.update(inner, ...)
    local B = Lw.on() and H.engine("src.render.SecondScreen") or nil
    if not (B and B.pollTouch) then return inner(...) end
    poll = B.pollTouch
    B.pollTouch = noted
    local ok, err = pcall(inner, ...)
    B.pollTouch = poll
    if not ok then error(err, 0) end
  end
  function Lw.pointer(ev)
    local p = Lw.page()
    if ev.phase == "pressed" then held = p end
    if not held then return nil end
    EV.phase, EV.x, EV.y = ev.phase, px + 0.5, py + 0.5
    local to = held
    if ev.phase == "released" or ev.phase == "cancelled" then held = nil end
    if to ~= p then EV.phase = "cancelled" end
    -- (the kit's units are the last page's drawn, one of the other screen's maybe: this one begins at its corner)
    local ox, oy = K.ox, K.oy
    K.ox, K.oy = 0, 0
    local ok, used = pcall(to.pointer, EV)
    K.ox, K.oy = ox, oy
    return ok and used or nil
  end

  -- ------- the engine's, stood in for (once per process ; a mod loaded again takes the last one's place)
  function Lw.wrap()
    local C = Companion()
    if not (C and C.draw and C.update and C.apart) then return false end
    local s = rawget(C, "__woobOsLower")
    if not s then
      s = { draw = C.draw, update = C.update }
      C.__woobOsLower = s
      C.draw = function(...)
        if s.on then return s.on.draw(...) end
        return s.draw(...)
      end
      C.update = function(...)
        if not s.on then return s.update(...) end
        s.on.update(s.update, ...)
        if s.on then s.on.tick() end
      end
    end
    s.on, slot = on, s
    return true
  end
  function Lw.rest() if slot and slot.on == on then slot.on = nil end end
  function Lw.state() return { failed = failed, big = big, shown = shown and shown.id, held = held and held.id } end
  return Lw
end
