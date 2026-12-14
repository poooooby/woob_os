-- Haptics: a light touch in the hand for the moments that matter in our screens, and nothing for the rest (a buzz
-- on every step of a list is one the player stops feeling, then turns off). On a controller its own motors; on a
-- phone or tablet (or a handheld whose built-in controls have no motors) the device's; on a keyboard nothing.
--
--   Hp = Haptics(engine, deps)   deps: on() -> the option ; device() -> "keys" | "pad" | nil (touch)
--                                (src/hint_keys.lua's) ; game() -> the game ; gen (1 | 2 | 3) ; now() -> seconds
--   Hp.play(kind)     "tick"    something big moved under the cursor: the party's next card, a Pocket, a page
--                     "select"  something opened, was picked up or switched
--                     "land"    something put down: two Pokémon trading places, one set in a box
--                     "good"    it worked: bought, traded, a waypoint set, a win
--                     "deny"    it can't be done (two short ones)
--                     "big"     once in a while: a jackpot, an evolution
--   Hp.sound(name)    the sounds that already mean one of those (every window's env.se comes through here);
--                     the cursor's own sound isn't one
--   Hp.step()         once a frame: the second of two pulses
-- The game's own VIBRATION (OPTIONS) is the strength, off with it; its touch pad buzzes for each press already, so
-- a press of it adds no "tick" or "select" of ours.

-- each kind: how it ranks (a weaker one right after another is left out), the controller's low and high motors
-- (0..1) and seconds, the device's seconds, a second pulse so many seconds after
local KINDS = {
  tick   = { rank = 1, low = 0,    high = 0.25, pad = 0.040, dev = 0.008 },
  select = { rank = 2, low = 0,    high = 0.35, pad = 0.050, dev = 0.012 },
  land   = { rank = 3, low = 0.32, high = 0.25, pad = 0.070, dev = 0.018 },
  good   = { rank = 3, low = 0.12, high = 0.36, pad = 0.080, dev = 0.022 },
  deny   = { rank = 3, low = 0.30, high = 0,    pad = 0.050, dev = 0.014, again = 0.1 },
  big    = { rank = 4, low = 0.45, high = 0.40, pad = 0.180, dev = 0.045 },
}
local SOUNDS = { SE_FAILURE = "deny", SE_SUCCESS = "good", SE_SHOP = "good", SE_BALL_TRADE = "good",
                 SE_M_PAY_DAY = "good", SE_APPLAUSE = "big", SE_EXP_MAX = "big",
                 -- (the menus' own: src/sfx.lua)
                 ["ui.deny"] = "deny", ["ui.success"] = "good", ["ui.money"] = "good", ["ui.outbid"] = "deny" }
-- (seconds with no "tick" after anything, another try at one included: a button held down, its cursor running,
-- is felt once; and with nothing weaker or the same after anything)
local TICK_GAP, GAP = 0.14, 0.06
local STRENGTH = { off = 0, light = 1, normal = 1.6, strong = 2.4 }

return function(engine, deps)
  local Hp = { KINDS = KINDS, SOUNDS = SOUNDS }
  local lastAt, lastRank, triedAt = -10, 0, -10
  local again, againAt = nil, nil

  local function now() return deps.now and deps.now() or os.clock() end
  local function gameOf()
    local ok, g = pcall(deps.game)
    return ok and type(g) == "table" and g or nil
  end
  local function strength(game)
    local o = game and game.options
    if deps.gen ~= 3 then o = game and type(game.save) == "table" and game.save.options end
    return STRENGTH[type(o) == "table" and o.haptics or "light"] or 1
  end
  -- (the game's own touch pad is what's pressed: it has just buzzed)
  local function padPressed(game)
    local input = game and type(game.input) == "table" and game.input or engine("src.core.Input")
    local src = type(input) == "table" and input.sources
    if type(src) ~= "table" then return false end
    for _, set in pairs(src) do
      if type(set) == "table" then
        for s in pairs(set) do
          if type(s) == "string" and s:sub(1, 6) == "touch:" then return true end
        end
      end
    end
    return false
  end

  -- every controller with motors -> true when there was one
  local function rumble(k, f)
    local J = love.joystick
    if not (J and J.getJoysticks) then return false end
    local any = false
    for _, j in ipairs(J.getJoysticks()) do
      if j:isVibrationSupported() and j:setVibration(math.min(1, k.low * f), math.min(1, k.high * f), k.pad) then
        any = true
      end
    end
    return any
  end
  local function buzz(k, f)
    local sys = love.system
    local name = sys and sys.getOS and sys.getOS()
    if (name == "Android" or name == "iOS") and sys.vibrate then sys.vibrate(k.dev * f) end
  end
  local function pulse(k, f)
    local dev = deps.device and deps.device()
    if dev == "keys" or not love then return end
    local done = false
    if dev == "pad" then
      local ok, any = pcall(rumble, k, f)
      done = ok and any
    end
    if not done then pcall(buzz, k, f) end
  end

  function Hp.play(kind)
    local k = KINDS[kind]
    if not k or (deps.on and not deps.on()) then return false end
    local t = now()
    local since = t - lastAt
    if k.rank == 1 then
      local tried = t - triedAt
      triedAt = t
      if (since >= 0 and since < TICK_GAP) or (tried >= 0 and tried < TICK_GAP) then return false end
    elseif since >= 0 and since < GAP and k.rank <= lastRank then
      return false
    end
    local game = gameOf()
    local f = strength(game)
    if f <= 0 or (k.rank <= 2 and padPressed(game)) then return false end
    lastAt, lastRank = t, k.rank
    again, againAt = k.again and k or nil, k.again and t + k.again or nil
    pulse(k, f)
    return true
  end
  function Hp.sound(name)
    local kind = SOUNDS[name]
    if kind then return Hp.play(kind) end
    return false
  end
  function Hp.step()
    if not again or now() < againAt then return end
    local k = again
    again, againAt = nil, nil
    pulse(k, strength(gameOf()))
  end

  return Hp
end
