-- The engine's mod API 3 on every game (docs/modding.md "Portable API 3", docs/mod-api-ds.md; the manifest's "api": 3).
-- Its events and hooks hand a listener the same record whatever the game: a Pokemon with its species, item and moves by
-- string ids, its stats named alike, the game's own fields as a copy in `native`; a battler with its `side` and `mon`.
-- A changed answer is turned back into the game's own. So a listener here never asks whose Pokemon it was given.
--
-- A few hooks go on the engine's own bus instead (src.mods.Runtime's, owned by this mod just the same): API 3 has nothing
-- to turn into a portable record there, and what it would do costs or breaks something (DIRECT has the reason for each).
--
--   A = api3(mod, require)      mod.hooks routed from here on ; A.DIRECT
--   A.supports(surface, name) -> bool    (mod:supports, false on an engine without it)
--   A.native(rec) -> the game's own fields of a portable record (a copy, to read) ; the record itself when it's the game's

-- (each frame: the game and a rectangle, handed over as they are either way, but for the few KB of tables made around each
-- call -- several of these a frame would be most of the garbage we allow ourselves)
local FRAME = "each frame"
-- (the script's own context is stepped through while we look at it: a copy of it isn't the one running)
local LIVE = "the script running, not a copy of it"
-- (API 3 stands in for every added row's onSelect and calls it bare: a row another mod of API 1 or 2 added, which expects
-- the game handed to it, would break once our wrap had passed it on)
local OTHERS = "other mods' rows as they made them"

local DIRECT = {
  ["render.hud"] = FRAME, ["render.viewport"] = FRAME, ["render.window"] = FRAME,
  ["input.pointer"] = FRAME, ["input.wheel"] = FRAME,
  ["battle.status_hud_visible"] = FRAME, ["battle.move_grid_navigation"] = FRAME,
  ["script.command"] = LIVE,
  ["ui.start_menu.items"] = OTHERS,
}

return function(mod, req)
  local A = { DIRECT = DIRECT }

  function A.supports(surface, name)
    if type(mod.supports) ~= "function" then return false end
    local ok, yes = pcall(mod.supports, mod, surface, name)
    return ok and yes == true
  end

  function A.native(rec)
    if type(rec) ~= "table" then return nil end
    if type(rec.native) == "table" then return rec.native end
    -- (a battler: its Pokemon's)
    if type(rec.mon) == "table" and type(rec.mon.native) == "table" then return rec.mon.native end
    return rec
  end

  local ok, Runtime = pcall(req, "src.mods.Runtime")
  local bus = ok and type(Runtime) == "table" and Runtime.hooks
  -- (the bus of the load going on: outside one there's only a stand-in that keeps nothing)
  if bus and bus.chains and mod.hooks then
    local portable, id = mod.hooks, mod.id or "woob_os"
    mod.hooks = {
      wrap = function(_, name, fn, priority)
        if DIRECT[name] then return bus:wrap(name, fn, priority, id) end
        return portable:wrap(name, fn, priority)
      end,
    }
  end
  return A
end
