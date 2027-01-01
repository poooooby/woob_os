-- The way back to the touch pad: with the game's own TOUCH PAD option off and nothing to play with but the screen --
-- a phone, no controller, no keyboard -- there'd be no way to reach OPTIONS again. A touch then brings up a key at
-- the screen's foot, "Show Touch Pad", that turns the option on again and keeps it.
--   Tk(deps) -> Tk
--   Tk.frame(G, vp, can, over, game) (every frame, after all else ; can: nothing of ours, itself played by touch,
--     is up ; over: one of our screens was drawn this frame, whose taps are to be kept)
--   Tk.pointer(ev, can, game) -> true when the key took it
--   Tk.showing()
--   Tk.back(always) -> the word for a Back key of ours, nil while there's a B to press: a controller's, a keyboard's, the
--     touch pad's own (off, or put away where the game's picture needs its place: none on the screen) ; `always`: beside
--     the touch pad's too (the DS games, whose battles are played by tapping)
-- deps: engine(name), kit, T, setting() (the option as the player left it), touchOnly(), se(name), now(), log

local STAY, FADE = 5, 0.3
local H, FOOT = 15, 9

return function(deps)
  local Tk = {}
  local K, T = deps.kit, deps.T
  local at, seen, press = nil, 0, nil
  local rect = { 0, 0, 0, 0 }

  -- (the option off, on a screen the pad would be on, nothing else to play with)
  local function stranded()
    if deps.setting() ~= false then return false end
    local TC = deps.engine("src.core.TouchControls")
    if not (TC and TC.active) then return false end
    return deps.touchOnly() == true
  end
  Tk.stranded = stranded

  local function options(game)
    if type(game) ~= "table" then return nil end
    if game.applyTouchOptions or game.persistOptions then return game.options end
    return type(game.save) == "table" and game.save.options or nil
  end
  local function bringBack(game)
    local TC = deps.engine("src.core.TouchControls")
    if not TC then return end
    local opts = options(game)
    if type(opts) == "table" then
      local tc = type(opts.touchControls) == "table" and opts.touchControls or {}
      tc.enabled = true
      opts.touchControls = tc
      local ok, err = pcall(function()
        if game.applyTouchOptions then game:applyTouchOptions(opts) else TC:applyOptions(opts) end
        if game.writeOptions then game:writeOptions() end
      end)
      if not ok and deps.log then deps.log("the touch pad's option wasn't kept: %s", tostring(err)) end
    end
    -- (whatever became of the option: the pad out now)
    if deps.setting() == false then deps.show() end
    if deps.se then deps.se("ui.confirm") end
  end

  function Tk.showing() return at ~= nil end

  -- (a phone's own Back gesture counts as a key pressed: there only a controller says there's more than the screen)
  local function bare()
    local ok, os0 = pcall(love and love.system and love.system.getOS or error)
    if not (ok and (os0 == "Android" or os0 == "iOS")) then return deps.touchOnly() == true end
    local okJ, n = pcall(love.joystick and love.joystick.getJoystickCount or error)
    return not (okJ and type(n) == "number" and n > 0)
  end
  local word, wordOf = "", nil
  function Tk.back(always)
    if not bare() then return nil end
    local TC = not always and deps.engine("src.core.TouchControls")
    if TC and TC.visible then
      local ok, there = pcall(TC.visible, TC)
      if ok and there and TC.shown then ok, there = pcall(TC.shown, TC, "b") end
      if ok and there then return nil end
    end
    local code = T.code and T.code() or "en"
    if wordOf ~= code then
      local s = T("hint.back")
      wordOf, word = code, K.upper and K.upper(s) or s:upper()
    end
    return word
  end

  function Tk.frame(G, vp, can, over)
    if not at then return end
    local t = deps.now()
    if not can or t < at or t - at > STAY or not stranded() then
      at, press = nil, nil
      return
    end
    local ww, wh = tonumber(vp.width), tonumber(vp.height)
    if not (G and ww and wh) then return end
    local x0, y0, w0, h0 = 0, 0, ww, wh
    local SA = deps.engine("src.core.SafeArea")
    if SA and SA.windowRect then
      local ok, x, y, w, h = pcall(SA.windowRect)
      if ok and tonumber(x) and tonumber(y) and tonumber(w) and tonumber(h) then x0, y0, w0, h0 = x, y, w, h end
    end
    local sc = math.min(ww, wh) / 132
    local label = T("touch.show")
    local psc, pox, poy
    if over then psc, pox, poy = K.transform(sc, 0, 0) else K.place(G, 0, 0, sc, t) end
    local w = K.pillW(label, H)
    local x, y = (x0 + w0 / 2) / sc - w / 2, (y0 + h0) / sc - FOOT - H
    local a = math.min(1, (t - at) / FADE + 0.01, (STAY - (t - at)) / FADE)
    if t - seen < FADE and seen > at then a = 1 end
    local f0 = K.getFade()
    K.setFade(f0 * a)
    K.shadow(K.R(x, y, w, H), H / 2, 1.6, 0.3)
    K.pill(label, x, y, H, nil, nil, nil, true)
    K.setFade(f0)
    rect[1], rect[2], rect[3], rect[4] = (x - 3) * sc, (y - 3) * sc, (w + 6) * sc, (H + 6) * sc
    if over then K.transform(psc, pox, poy) end
  end

  function Tk.pointer(ev, can, game)
    if type(ev) ~= "table" or ev.phase == nil then return nil end
    local x, y = tonumber(ev.x) or -1, tonumber(ev.y) or -1
    if press ~= nil and ev.id == press then
      if ev.phase == "released" or ev.phase == "cancelled" then
        press = nil
        if ev.phase == "released" and K.inside(rect, x, y) then
          at = nil
          bringBack(game)
        end
      end
      return true
    end
    if ev.phase ~= "pressed" then return nil end
    if not can or not stranded() then return nil end
    local t = deps.now()
    if at and rect[3] > 0 and K.inside(rect, x, y) then
      press, at, seen = ev.id, t - FADE, t
      return true
    end
    -- (any other touch: the key comes up, or stays; the touch goes on to whoever wants it)
    if at then at, seen = t - FADE, t else at, rect[3] = t, 0 end
    return nil
  end

  return Tk
end
