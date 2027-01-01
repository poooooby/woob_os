-- Black and White's pieces for the shell (src/shell.lua's deps.host) over the DS games' common ones (src/ds/host.lua).
--
--   H = Host(mod, deps)   deps: base, require, log, ui (src/sfx.lua's), enabled() -> the option Desktop
--   H.ready(Sh)      the PC: src.core.game5.Apps.pc, which every PC asks for, is the desktop
--   H.run(fn, back)  one of the game's own screens over ours, back() after it. They run in the game's event (a coroutine):
--                    at a PC that's the one waiting for our desktop, else (WoobPad) an event of its own
--   H.boxes(back) / H.gamePc(back)   the game's own Boxes, its whole PC menu
--   H.battleBox(back) / H.help(back)   its Battle Box and Help System
--   H.begun(s)   Juniper's first Poke Balls given: until then the game won't save with a Poke Ball in the Bag, or with
--                anybody in the party before the gift box
--   H.startRows(list, row)   WoobPad from the field menu: SELECT, its button at the foot, and a row in OPTIONS
--   H.both(g)   the player has both screens up ; H.fading(g), H.drawFade(G, g)   the game's fades, over 256 x 192

return function(mod, deps)
  local H = deps.base(mod, deps)
  H.gen, H.family = 5, "gen5"
  local engine, warn = H.engine, H.warn
  local Sh

  -- (the opening, the title and what's chosen on it: no adventure in play, though there's a player table)
  local TITLE = { opening = true, title = true, cry = true, titlesave = true, mysterygift = true, competition = true, intro = true,
                  starter = true }
  function H.playing(g) return g.background ~= nil and not TITLE[g.background] end
  -- (its options menu is `game.options`: the options themselves are game.host)
  function H.options()
    local g = H.game()
    return g and g.host or nil
  end
  -- (the engine's own test for a quick save: nothing running, nobody walking)
  function H.roams(g)
    return g.mode == "field" and g:quickSaveAllowed() == true
      and not (g.credits or g.cruise or g.musical or g.castleDemo or g.cannonFlight or g.global or g.unionUi or g.encounter)
  end
  function H.begun(s) return type(s) == "table" and (tonumber(s.stage) or 0) >= 5 end
  function H.both(g) return g.dualScreen == true end
  function H.fading(g) return (g.cover or g.reveal or g.blackHold) and true or false end
  function H.drawFade(G, g)
    local Sc = engine("src.core.game5.Scenes")
    if not (Sc and Sc.brightness) then return end
    local white, a = Sc.brightness(g)
    if not a or a <= 0 then return end
    local c = white and 1 or 0
    G.setColor(c, c, c, a)
    G.rectangle("fill", 0, 0, 256, 192)
  end
  function H.gameId()
    local g = H.game()
    return g and g.version == "white" and "white" or "black"
  end

  -- ------- sounds: the apps' Gen 3 names as the game's own (SEQ_SE from 1350)
  H.SFX = { SE_SELECT = 1356, SE_BAG_CURSOR = 1352, SE_PIN = 1356, SE_BALL_CLICK = 1356, SE_PC_ON = 1371, SE_PC_LOGIN = 1372,
            SE_PC_OFF = 1373, SE_POKENAV_ON = 1372 }

  -- ------- the PC, and the game's own screens
  local waiting = nil          -- (the game whose PC's event waits for our desktop)
  local origPc
  function H.reopenMenu(g)
    g.mode = "menu"
    g.menu:begin(g.player, true, g)
    g.menu.openAt, g.menu.closeAt = nil, nil
  end
  function H.run(fn, back)
    local g = H.game()
    local over = false
    local function job(game)
      local ok, err = pcall(fn, game)
      if not ok then warn("the game's own screen: %s", tostring(err)) end
      over = true
    end
    H.holdUntil(function() return over and H.game() == g end)
    if waiting == g and g.script then return g:resume(job) end
    if g.script then error("the game's busy", 0) end
    -- (from the field menu: it's there again after, as the game's own way back does)
    local menu = g.mode == "menu"
    g:event(function(game)
      job(game)
      if menu then
        game.afterEvent = function() H.reopenMenu(game) end
      end
    end)
  end
  local function faded(g, fn)
    local Sc = engine("src.core.game5.Scenes")
    if not Sc then return fn() end
    Sc.cover(g, "field", 12)
    Sc.reveal(g, 12)
    local _, screen = fn()
    g.service = screen
    Sc.cover(g, screen and "services" or "field", 12)
    g.service = nil
    Sc.reveal(g, 12)
  end
  function H.boxes(back)
    local Boxes = engine("src.core.game5.menu.Boxes")
    if not (Boxes and Boxes.open) then error("no Boxes", 0) end
    H.run(function(g) faded(g, function() return Boxes.open(g, "move") end) end, back)
  end
  function H.battleBox(back)
    local Boxes = engine("src.core.game5.menu.Boxes")
    if not (Boxes and Boxes.open) then error("no Battle Box", 0) end
    H.run(function(g) faded(g, function() return Boxes.open(g, "battle") end) end, back)
  end
  function H.help(back)
    local Help = engine("src.core.game5.menu.Help")
    if not (Help and Help.open) then error("no Help System", 0) end
    H.run(function(g)
      local up
      faded(g, function()
        local result, screen = Help.open(g)
        up = screen
        return result, screen
      end)
      if up and Help.release then Help.release(up) end
    end, back)
  end
  function H.gamePc(back)
    if not origPc then error("no PC", 0) end
    H.run(function(g) origPc(g) end, back)
  end
  function H.original(_, _, back) return H.gamePc(back) end

  function H.rows() return { { id = "storage" } } end
  -- (inside the PC's event: -> true once our desktop's up, the event to wait for it)
  local function openPc(g)
    if not Sh or (deps.enabled and not deps.enabled()) then return false end
    if g ~= H.game() or not H.session() or H.top() then return false end
    local p = g.player
    g.field.computer = { map = p.map, x = p.x, y = p.y, clip = 2, started = g.time }
    H.sfx(H.SFX.SE_PC_ON)
    return Sh.openDesktop({ session = p, onClose = function()
      if waiting ~= g then return end
      waiting = nil
      if g.script then g:resume() end
    end }, "select", nil) == true
  end
  -- (once per process on the engine's module, calling this instance)
  function H.ready(shell)
    Sh, H.shell = shell, shell
    local Apps = engine("src.core.game5.Apps")
    if not (Apps and type(Apps.pc) == "function") then
      warn("the PC wasn't found: it keeps its own menu")
      return false
    end
    local w = rawget(Apps, "__woobOs")
    if not w then
      w = { orig = Apps.pc }
      Apps.__woobOs = w
      Apps.pc = function(g, ...)
        if w.impl then
          local ok, mine = pcall(w.impl, g)
          if ok and mine then return end
        end
        return w.orig(g, ...)
      end
    end
    origPc = w.orig
    w.impl = function(g)
      H.bind(g)
      -- (the desktop may be put away in the very call that opens it: only a wait that's still wanted)
      waiting = g
      local ok, up = pcall(openPc, g)
      if not (ok and up) then
        waiting = nil
        g.field.computer = nil
        if not ok then warn("the desktop could not open: %s", tostring(up)) end
        return false
      end
      while waiting == g do
        local job = coroutine.yield()
        if type(job) == "function" then job(g) end
      end
      local PC = engine("src.core.game5.field.Computer")
      if PC and PC.off then PC.off(g, deps.ui and deps.ui.shut and deps.ui.shut() or false) end
      return true
    end
    H.wrapMenu()
    return true
  end

  -- ------- the Pokedollar sign, from the cart's own font (its "$"): px a font size -> its width; draw or only measure
  local SIGN_EM, SIGN_DROP = 13, 0.02
  local function signOf()
    local f = H.game() and H.game().font
    local q = f and f.glyphs and f.glyphs["$"]
    if not q then return nil end
    -- (its pictures are made by its first draw)
    if not f.atlas then f:draw("$", -99, -99) end
    return f.atlas, q[1], q.width
  end
  function H.sign(G, x, y, px, rgba)
    local img, quad, w = signOf()
    if not img then return nil end
    local k = px / SIGN_EM
    if G then
      local r, g, b, a = G.getColor()
      G.setColor(rgba)
      G.draw(img, quad, x, y + (SIGN_DROP - 0.12) * px, 0, k, k)
      G.setColor(r, g, b, a)
    end
    return w * k
  end

  -- ------- the field menu. Its keys are six at most and all taken once the trainer card's there: WoobPad has a button at
  -- the foot (where nothing is but the Ready list's Y), SELECT, and a row in OPTIONS
  local pad = nil
  local BUTTON = { x = 88, y = 168, w = 48, h = 24 }
  function H.startRows(rows, row)
    if type(rows) ~= "table" then return rows end
    for _, e in ipairs(rows) do if e.woobOs then return rows end end
    pad = row
    rows[#rows + 1] = { id = row.id, label = row.label, keepOpen = true, woobOs = true, onSelect = function() row.onSelect() end }
    return rows
  end
  local function padHere(menu)
    local g = H.game()
    return pad ~= nil and g ~= nil and g.menu == menu and g.mode == "menu" and not g.script and not menu.recomp
  end
  function H.wrapMenu()
    local Menu = engine("src.core.game5.Menu")
    if not (Menu and Menu.press and Menu.tap and Menu.draw and Menu.begin) then return false end
    local w = rawget(Menu, "__woobOs")
    if not w then
      w = { press = Menu.press, tap = Menu.tap, draw = Menu.draw, begin = Menu.begin }
      Menu.__woobOs = w
      Menu.press = function(self, key, ...)
        if w.on and w.on.press(self, key) then return nil end
        return w.press(self, key, ...)
      end
      Menu.tap = function(self, x, y, ...)
        if w.on and w.on.tap(self, x, y) then return nil end
        return w.tap(self, x, y, ...)
      end
      Menu.begin = function(self, ...)
        if w.on then w.on.begin() end
        return w.begin(self, ...)
      end
      Menu.draw = function(self, p, time, passive, ...)
        w.draw(self, p, time, passive, ...)
        if w.on and not passive then w.on.draw(self, time) end
      end
    end
    local function open() pad.onSelect() end
    w.on = {
      -- (asked again by the menu's own rows: none, no button)
      begin = function() pad = nil end,
      press = function(self, key)
        if key ~= "select" or not padHere(self) then return false end
        open()
        return true
      end,
      tap = function(self, x, y)
        if not padHere(self) or x < BUTTON.x or x >= BUTTON.x + BUTTON.w or y < BUTTON.y or y >= BUTTON.y + BUTTON.h then return false end
        open()
        return true
      end,
      draw = function(self, time)
        if not (padHere(self) and self.buttons) or self:scroll(time) > 0 then return end
        self.buttons:draw("Pad", BUTTON.x, BUTTON.y, BUTTON.w, false)
      end,
    }
    return true
  end

  return H
end
