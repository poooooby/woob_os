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
--        N.kind[id]  "face" | "shoulder" | "dpad" | "pill"       N.pad[id]    the words on it ("A", "L", "START")
--        N.arm[id]   the D-pad's arm ("up" ..)
--        id: up down left right a b start select l r. The same tables every call, filled again twice a second.
--   The device is whatever pressed the button held now (the engine's Input keeps each press's source: key:,
--   pad: / joy: / hat:, touch:), kept until another kind presses; before any: a controller if one is plugged in,
--   the touch pad on a phone, else the keyboard.

local IDS = { "up", "down", "left", "right", "a", "b", "start", "select", "l", "r" }
-- (Red / Blue / Yellow and Gold / Silver / Crystal's CONTROLS has no L / R of its own: the engine's defaults)
local FALLBACK = { l = { id = "l", key = "q", pad = "leftshoulder" }, r = { id = "r", key = "e", pad = "rightshoulder" } }
local ARROW = { up = "up", down = "down", left = "left", right = "right" }
local ARM = { dpup = "up", dpdown = "down", dpleft = "left", dpright = "right" }
local SHOULDER = { leftshoulder = "L", rightshoulder = "R", triggerleft = "LT", triggerright = "RT",
                   lefttrigger = "LT", righttrigger = "RT" }
local PILL = { start = "START", back = "SELECT", guide = "HOME" }
local FACE = { a = "A", b = "B", x = "X", y = "Y" }
-- (Nintendo's pads: a button the player chose is named by SDL's place for it, a letter away from what's printed)
local NX_FACE = { a = "B", b = "A", x = "Y", y = "X" }
-- (a hint's cap is small: the long names short)
local SHORT = { Backspace = "Bksp", ["L Shift"] = "Shift", ["R Shift"] = "Shift", ["L Ctrl"] = "Ctrl",
                ["R Ctrl"] = "Ctrl", ["L Alt"] = "Alt", ["R Alt"] = "Alt" }

return function(engine, deps)
  local Hk = {}
  local Ct, gen = deps.Ct, deps.gen or 3
  local N = { key = {}, arrow = {}, pad = {}, kind = {}, arm = {} }
  local device, at = nil, -10
  local defs = nil
  local words = {}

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
  local function keyWords(k)
    local w = words[k]
    if w == nil then
      w = Ct.keyWords(k) or false
      if w then w = SHORT[w] or w end
      words[k] = w
    end
    return w or nil
  end

  local function refresh()
    local D = defsOf()
    if not (D and Ct and Ct.raw) then return end
    local options = optionsOf(gameOf())
    local GM = engine("src.core.GamepadMap")
    local nx = type(GM) == "table" and GM.gamepadBindings and GM.NX_GAMEPAD_BINDINGS ~= nil
      and GM.gamepadBindings() == GM.NX_GAMEPAD_BINDINGS
    for _, id in ipairs(IDS) do
      local def = D[id]
      local key, pad, _, own = nil, nil, nil, false
      if def then key, pad, _, own = Ct.raw(options, def) end
      N.key[id] = key and keyWords(key) or nil
      N.arrow[id] = key and ARROW[key] or nil
      local kind, label, arm = nil, nil, nil
      if pad then
        if ARM[pad] then kind, arm = "dpad", ARM[pad]
        elseif SHOULDER[pad] then kind, label = "shoulder", SHOULDER[pad]
        elseif FACE[pad] then kind, label = "face", (nx and own and NX_FACE[pad]) or FACE[pad]
        else kind, label = "pill", PILL[pad] or Ct.padWords(pad) end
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
  -- (tests: the device as given, the names read again)
  function Hk.set(dev)
    device, at = dev, -10
  end
  Hk.IDS = IDS

  return Hk
end
