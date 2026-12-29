-- What the hints along a screen's foot show for each button: the player's own, on what they're playing with.
-- On a keyboard, the key each button is bound to (OPTIONS > Controls: the game's `bindings`, else the engine's
-- default), as a keycap; on a controller, the controller button it's on, drawn as that button; on the touch pad
-- (or before anything has been pressed on a phone), the plain caps as before. The kit's K.hints draws them
-- (src/ui_kit.lua); this is only what to draw.
--
--   Hk = HintKeys(engine, deps)   deps: game() -> the game, gen (1 | 2 | 3), Ct (src/controls_screen.lua: the
--                                  bindings read as the game's CONTROLS reads them, its key words)
--   Hk.now() -> device, N         device "keys" | "pad" | nil (touch: the plain caps)
--        N.key[id]   the key's words ("Enter", "Bksp", "Z")      N.arrow[id]  "up" .. when it's an arrow key
--        N.kind[id]  "face" | "shoulder" | "dpad" | "pill"       N.pad[id]    the words on it ("A", "LB", "Start")
--        N.arm[id]   the D-pad's arm ("up" ..)
--        id: up down left right a b start select l r. The same tables every call, filled again twice a second.
--   Hk.touchOnly() -> no controller connected and nothing but the screen touched: the option Button Hints' Auto
--   The device is whatever pressed the button held now (the engine's Input keeps each press's source: key:,
--   pad: / joy: / hat:, touch:), kept until another kind presses; before any: a controller if one is plugged in,
--   the touch pad on a phone, else the keyboard.

local IDS = { "up", "down", "left", "right", "a", "b", "start", "select", "l", "r" }
-- (Red / Blue / Yellow and Gold / Silver / Crystal's CONTROLS has no L / R of its own: the engine's defaults)
local FALLBACK = { l = { id = "l", key = "q", pad = "leftshoulder" }, r = { id = "r", key = "e", pad = "rightshoulder" } }
local ARROW = { up = "up", down = "down", left = "left", right = "right" }
local ARM = { dpup = "up", dpdown = "down", dpleft = "left", dpright = "right" }
-- (the shape each is drawn as; the words on it are the Controls page's: Ct.padWords, the controller's own names)
local SHOULDER = { leftshoulder = true, rightshoulder = true, triggerleft = true, triggerright = true,
                   lefttrigger = true, righttrigger = true }
local FACE = { a = true, b = true, x = true, y = true }

return function(engine, deps)
  local Hk = {}
  local Ct, gen = deps.Ct, deps.gen or 3
  local N = { key = {}, arrow = {}, pad = {}, kind = {}, arm = {} }
  local device, at = nil, -10
  local defs = nil
  local words, wordsLang = {}, nil

  local function now() return love and love.timer and love.timer.getTime() or os.clock() end
  local function gameOf()
    local ok, g = pcall(deps.game)
    return ok and type(g) == "table" and g or nil
  end
  local function optionsOf(game)
    if not game then return nil end
    if gen == 3 then return type(game.options) == "table" and game.options or nil end
    return type(game.save) == "table" and type(game.save.options) == "table" and game.save.options or nil
  end
  local function defsOf()
    if defs then return defs end
    local BM = engine("src.ui.BindingsMenu")
    local list = type(BM) == "table" and (gen == 3 and BM.GEN3_BUTTONS or BM.BUTTONS) or nil
    if type(list) ~= "table" then return nil end
    defs = {}
    for _, d in ipairs(list) do if type(d) == "table" and d.id then defs[d.id] = d end end
    for id, d in pairs(FALLBACK) do defs[id] = defs[id] or d end
    return defs
  end
  -- (a key's words, short, as a cap holds them: kept, asked again in another language)
  local function keyWords(k)
    local lang = Ct.lang and Ct.lang() or nil
    if lang ~= wordsLang then words, wordsLang = {}, lang end
    local w = words[k]
    if w == nil then
      w = Ct.keyWords(k, true) or false
      words[k] = w
    end
    return w or nil
  end

  local function refresh()
    local D = defsOf()
    if not (D and Ct and Ct.raw) then return end
    local options = optionsOf(gameOf())
    for _, id in ipairs(IDS) do
      local def = D[id]
      local key, pad, _, own = nil, nil, nil, false
      if def then key, pad, _, own = Ct.raw(options, def) end
      N.key[id] = key and keyWords(key) or nil
      N.arrow[id] = key and ARROW[key] or nil
      local kind, label, arm = nil, nil, nil
      if pad then
        if ARM[pad] then kind, arm = "dpad", ARM[pad]
        else
          kind = (SHOULDER[pad] and "shoulder") or (FACE[pad] and "face") or "pill"
          label = Ct.padWords(pad, own)
        end
      end
      N.kind[id], N.pad[id], N.arm[id] = kind, label, arm
    end
  end

  -- (what pressed the button that's down now)
  local function seen(game)
    local input = game and type(game.input) == "table" and game.input or engine("src.core.Input")
    local src = type(input) == "table" and input.sources
    if type(src) ~= "table" then return end
    for _, set in pairs(src) do
      if type(set) == "table" then
        for s in pairs(set) do
          local c = type(s) == "string" and s:byte(1)
          if c == 107 then device = "keys" return end                              -- key:
          if c == 112 or c == 106 or c == 104 then device = "pad" return end       -- pad: joy: hat:
          if c == 116 then device = "touch" return end                             -- touch:
        end
      end
    end
  end
  local function guess()
    local J = love and love.joystick
    local okJ, n = pcall(J and J.getJoystickCount or error)
    if okJ and type(n) == "number" and n > 0 then return "pad" end
    local okO, os0 = pcall(love and love.system and love.system.getOS or error)
    if okO and (os0 == "Android" or os0 == "iOS") then return "touch" end
    return "keys"
  end

  function Hk.now()
    local t = now()
    if t - at > 0.5 or t < at then
      at = t
      local ok, err = pcall(refresh)
      if not ok and deps.log then pcall(deps.log, "the hints' keys: %s", tostring(err)) end
    end
    seen(gameOf())
    if device == nil then device = guess() end
    if device == "touch" then return nil, N end
    return device, N
  end
  -- playing by touch alone: no controller connected, and the last thing pressed the touch pad (or nothing yet, on a
  -- phone). A finger on a handheld with buttons of its own changes nothing: its controller is still there
  function Hk.touchOnly()
    Hk.now()
    if device == "keys" then return false end
    local J = love and love.joystick
    local ok, n = pcall(J and J.getJoystickCount or error)
    if ok and type(n) == "number" and n > 0 then return false end
    if device == "touch" then return true end
    local okO, os0 = pcall(love and love.system and love.system.getOS or error)
    return okO and (os0 == "Android" or os0 == "iOS")
  end
  -- (tests: the device as given, the names read again)
  function Hk.set(dev)
    device, at = dev, -10
  end
  Hk.IDS = IDS

  return Hk
end
