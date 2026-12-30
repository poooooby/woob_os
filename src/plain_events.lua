-- The engine's events and hooks as they are, on every game. The DS games take only mods of API 3 (manifest.json), and
-- under it mod.events / mod.hooks hand each listener converted copies of a payload's Pokémon, species and items, made
-- afresh each call -- a few KB of garbage a frame for a screen's hooks alone, and not the shapes our models read.
-- This puts the plain ones in their place (the engine's own buses, src.mods.Runtime, owned by this mod as the
-- converted ones are, so they go with it).
--
--   plain(mod, require) -> true once in place ; false: the engine's are kept

return function(mod, req)
  local ok, Runtime = pcall(req, "src.mods.Runtime")
  local events, hooks = ok and type(Runtime) == "table" and Runtime.events, ok and type(Runtime) == "table" and Runtime.hooks
  -- (the buses of the load going on: outside one there's only a stand-in that keeps nothing)
  if not (events and hooks and events.listeners and hooks.chains) then return false end
  local id, emit = mod.id or "woob_os", mod.events
  mod.events = {
    on = function(_, name, fn, priority) return events:on(name, fn, priority, id) end,
    once = function(_, name, fn, priority) return events:once(name, fn, priority, id) end,
    emit = function(_, ...) return emit:emit(...) end,
  }
  mod.hooks = {
    wrap = function(_, name, fn, priority) return hooks:wrap(name, fn, priority, id) end,
  }
  return true
end
