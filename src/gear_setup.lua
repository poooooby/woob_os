-- Kanto Gear on the Game Boy and the DS games (main.lua wires the GBA ones by itself): the Casino, R-Bay and the GTS as
-- its tiles (src/kanto_gear.lua) and our own panel on its screen (src/gear_panel.lua), over a full-screen host apart from
-- the PC's and WoobPad's.
--
--   S = setup(parts, deps)
--     parts: townmap (src/townmap.lua), panel (src/gear_panel.lua), gear (src/kanto_gear.lua)
--     deps:  kit ; T ; env ; scene (the 3D map's window) ; apps ; glyph ; find(id) (mod.find) ; bridge() -> the engine's
--            SecondScreen | nil ; warn(fmt, ...)
--   S.panel         the shell's `gearPanel` (made before the shell)
--   S.wire(Sh)      once there's a shell ; S.ready() at game.ready (a save's panel closed, the tiles handed over once)
--   S.close()       a save loaded or loading ; S.bound() -> Kanto Gear is on and took them
--   S.on()          -> Kanto Gear is on (asked once every mod has loaded, then kept)

return function(parts, deps)
  local S = {}
  local function warn(fmt, ...) if deps.warn then deps.warn(fmt, ...) end end
  local Sh, there = nil, nil

  S.panel = parts.panel({
    host = parts.townmap({ kit = deps.kit, T = deps.T, env = deps.env, se = deps.env.se, scene = deps.scene, keepHits = true, log = warn }),
    kit = deps.kit, bridge = deps.bridge, log = warn,
  })
  S.gear = parts.gear({
    find = deps.find,
    open = function(id) return Sh ~= nil and Sh.openFromGear(id) end,
    shown = function(id) return Sh ~= nil and Sh.gearOpen(id) end,
    color = function(id) local app = deps.apps.byId(id) return app and app.color end,
    has = function(id) return deps.apps.byId(id) ~= nil end,
    glyph = deps.glyph, log = warn,
  })

  function S.wire(shell) Sh = shell end
  function S.on()
    if there == nil then
      local ok, m = pcall(deps.find, "kanto_gear")
      local yes = ok and m ~= nil and m ~= false
      if not S.loaded then return yes end
      there = yes
    end
    return there
  end
  function S.bound() return S.gear.bound() end
  function S.close() if Sh then Sh.closeGear() end end
  function S.ready()
    S.loaded = true
    S.close()
    pcall(S.gear.bind)
  end
  return S
end
