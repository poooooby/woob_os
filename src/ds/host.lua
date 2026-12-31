-- What HeartGold / SoulSilver's host (src/gen4/host.lua) and Black / White's (src/gen5/host.lua) share: the DS games run
-- mods through one host of the engine's (src.mods.DSHost), with one stack of mod screens (src.mods.DSScreens).
--
--   H = Base(mod, deps)   deps: require, log, ui (src/sfx.lua's)
--   the generation's own on it: H.SFX (the apps' Gen 3 sound names -> its own), H.playing(game) (a game being played, not
--   the title), H.roams(game) (the player free to walk), H.shell (src/shell.lua, from H.ready)
--   H.engine(name) ; H.game() / H.session() ; H.sfx / se ; H.push / pop / has / isTop / top / opaque / cover: one state a
--   layer id on game.stack, the engine stopping the field and handing us the buttons while one's there
--   H.free(game) ; H.hold(reopen) / H.holdUntil(over) / H.tick(game): a screen of the game's opened over ours

return function(mod, deps)
  local H = {}
  local req, log = deps.require or require, deps.log

  local kept = {}
  local function engine(name)
    if kept[name] ~= nil then return kept[name] or nil end
    local ok, m = pcall(req, name)
    m = ok and type(m) == "table" and m or nil
    -- (not found while loading isn't not found for good)
    if m then kept[name] = m end
    return m
  end
  H.engine = engine
  local function warn(fmt, ...) if log then log:warn(fmt, ...) end end

  H.warn = warn

  local cur = mod.game
  function H.bind(game) if type(game) == "table" then cur = game end end
  function H.game() return cur end
  function H.session()
    local g = cur
    if type(g) ~= "table" or not H.playing(g) then return nil end
    return type(g.player) == "table" and g.player or nil
  end
  -- (the engine's options, whatever the game calls them; and the game as Gen 3's keep them, for the shared readers)
  function H.options() return cur and cur.options or nil end
  local seen, seenOf
  function H.optionsGame()
    if not cur then return nil end
    local o = H.options()
    if o == cur.options then return cur end
    if seenOf ~= cur or seen.options ~= o then seen, seenOf = setmetatable({ options = o }, { __index = cur }), cur end
    return seen
  end

  function H.sfx(id)
    local a = cur and cur.audio
    if id and a and a.effect then pcall(a.effect, a, id) end
  end
  function H.se(name, alt)
    if deps.ui then
      name = deps.ui.play(name, alt)
      if not name then return end
    end
    H.sfx(H.SFX[name])
  end
  function H.prewarm() end

  -- ------- the stack
  local states = {}
  local function list()
    local s = cur and cur.stack
    return s and s.states or nil
  end
  local function indexOf(st)
    local l = list()
    for i = l and #l or 0, 1, -1 do if l[i] == st then return i end end
    return nil
  end
  local function update(self)
    local input = cur and cur.input
    if input and self.layer and self.layer.handleInput then self.layer.handleInput(input) end
  end
  -- (the game's picture under a full screen of ours: black, by the engine for an opaque state)
  local function draw() end
  local function stateFor(id)
    local st = states[id]
    if not st then
      st = { woobOs = id, dsCanvas = true, update = update, draw = draw }
      states[id] = st
    end
    return st
  end
  function H.push(id, layer, over)
    local st = stateFor(id)
    st.layer, st.isOpaque = layer, not over
    if indexOf(st) then return true end
    local stk = cur and cur.stack
    if not (stk and stk.push) then return false end
    local ok, err = pcall(stk.push, stk, st)
    if not ok then warn("the desktop could not open: %s", tostring(err)) return false end
    return true
  end
  function H.pop(id)
    local st = states[id]
    if st then st.covered = nil end
    local i = st and indexOf(st)
    if not i then return end
    local l = list()
    if i == #l then pcall(cur.stack.pop, cur.stack) else table.remove(l, i) end
  end
  function H.opaque(id, yes)
    local st = states[id]
    if st then st.isOpaque = yes and true or false end
  end
  -- (a screen of the game's over one of ours: ours off the stack, so that one has the buttons, and still open)
  function H.cover(id, yes)
    local st = states[id]
    if not st or (st.covered == true) == yes then return end
    if yes then
      H.pop(id)
      st.covered = true
    else
      st.covered = nil
      H.push(id, st.layer, not st.isOpaque)
    end
  end
  function H.covered(id) return states[id] ~= nil and states[id].covered == true end
  function H.has(id) return states[id] ~= nil and (states[id].covered == true or indexOf(states[id]) ~= nil) end
  function H.top()
    local l = list()
    return l and l[#l] or nil
  end
  function H.isTop(id) return states[id] ~= nil and H.top() == states[id] end
  function H.mine(s)
    for _, st in pairs(states) do if st == s then return true end end
    return false
  end
  function H.noId(t) return t end

  -- the player free to move in the field: the engine's own test, and no mod's screen up
  function H.free(game)
    game = game or cur
    if type(game) ~= "table" then return false end
    local s = game.stack
    if s and s.states and #s.states > 0 then return false end
    local ok, yes = pcall(H.roams, game)
    return ok and yes == true
  end

  -- ------- the game's screens opened over ours
  local pending = nil
  function H.hold(reopen) pending = { f = reopen } end
  function H.tick(game)
    H.bind(game)
    if H.onTick then H.onTick() end
    local p = pending
    if not p then return end
    -- (its own callback had ours back already)
    if H.shell and H.shell.hostOpen and H.shell.hostOpen() then pending = nil return end
    local ok, over = pcall(p.over or H.free, cur)
    if ok and over then
      pending = nil
      p.f()
    end
  end
  -- (one of the game's screens is over ours, which comes back after it)
  function H.waiting() return pending ~= nil end
  function H.holdUntil(over) if pending then pending.over = over end end


  function H.install() end
  return H
end
