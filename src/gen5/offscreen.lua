-- The game's own item, held-item, mail and field-move scripts for our Bag and party (Black / White), run off the screen.
-- They are plain coroutines here, so each runs as it is against a stand-in of the game (the real one behind it, so the
-- player, the audio and the cart are the game's) and stops where the game would show something: its words, a question, a
-- list, a move to forget. Our window shows that and the answer goes back in. What is only a pause (a fade, a jingle) is
-- passed at once. What needs a screen of the game's -- an evolution, a letter being written -- is played by the game
-- itself, in its event, with ours out of the way (deps.outside).
--
--   Os = offscreen(host, Gd, deps)   deps: bx (Boxes' model: its kept facts forgotten), log ;
--                                    outside(fn(game) -> got, done(got)): a screen of the game's over our window
--   Os.use(id, ui)          an item's USE from the Bag page (ui: that page's) ; Os.target(i, id, ui) the one it's for
--   Os.give(i, id, ui, after) ; Os.take(i, ui) ; Os.mail(i, ui) ; Os.read(i, ui) ; Os.check(id, ui)
--   Os.share(i, move, ui)   Softboiled / Milk Drink: ui.back("softboiled"), then Os.pour(to, ui)
--   Os.refusal(i, move) -> the game's words when a field move can't be used here | nil
--   Os.say(id, ...) (the party screen's words) ; Os.fade(game) ; Os.isGhost(game) ; Os.cancel() ; Os.install()

return function(H, Gd, deps)
  deps = deps or {}
  local Os = {}
  local engine, call = H.engine, Gd.call
  local TAKE_ROW = 2
  local ghosts = setmetatable({}, { __mode = "k" })
  local cur = nil
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end
  local function nothing() end
  function Os.isGhost(g) return ghosts[g] ~= nil end
  function Os.cancel() cur = nil end
  function Os.busy() return cur ~= nil end

  function Os.say(id, ...)
    local I, g = Gd.inventory(), H.game()
    return I and call(I.say, g.battle.data, id, ...) or ""
  end
  -- (between two of the game's screens, as it does it)
  function Os.fade(g)
    local Sc = engine("src.core.game5.Scenes")
    if not Sc then return end
    Sc.cover(g, "field", 6)
    Sc.reveal(g, 6)
  end

  -- a stand-in of the game: what a script writes stays on it, what it says comes to us
  local function ghostOf(j, audio)
    local g = H.game()
    local ghost = { scene = nothing, printAll = nothing, audio = audio }
    function ghost.say(_, text)
      j.want = { kind = "say", text = text }
      coroutine.yield()
    end
    function ghost.ask(_, text)
      j.want = { kind = "ask", text = text }
      return coroutine.yield()
    end
    ghosts[ghost] = j
    return setmetatable(ghost, { __index = g })
  end

  -- ------- what changed since it was last looked at, shown before the words about it
  local function party() local s = H.session() return s and s.party or {} end
  local function look(j)
    j.hp = {}
    for _, mon in ipairs(party()) do j.hp[mon] = mon.hp end
  end
  local STAT = { "maxHp", "atk", "def", "spe", "spa", "spd" }
  local function numbers(mon)
    local out, st = {}, Gd.stats(mon)
    for i, k in ipairs(STAT) do out[k] = st[i] end
    return out
  end
  local function refresh(j)
    if deps.bx then for _, mon in ipairs(party()) do deps.bx.forget(mon) end end
    j.ui.refresh()
  end
  -- (down first, the giver's, then up)
  local function bars(j, after)
    if j.ui.hp then
      for pass = 1, 2 do
        for i, mon in ipairs(party()) do
          local was = j.hp[mon]
          if was and was ~= mon.hp and (pass == 2 or mon.hp < was) then
            j.hp[mon] = mon.hp
            return j.ui.hp(i, was, mon.hp, function() bars(j, after) end)
          end
        end
      end
    end
    after()
  end

  -- ------- an errand: a script of the game's, played on
  local go
  local function finish(j)
    if cur == j then cur = nil end
    refresh(j)
    if j.after then return j.after(j) end
    j.ui.back("list")
  end
  local function show(j, w)
    local function on(...) if cur == j then go(j, ...) end end
    refresh(j)
    if w.kind == "evolve" then
      if not deps.outside then return on(false) end
      return deps.outside(function(g)
        local Ev, Sc = engine("src.core.game5.Evolution"), engine("src.core.game5.Scenes")
        Sc.cover(g, "field", 16)
        local done = Ev.run(g, w.mon, w.found)
        g:scene("field")
        Sc.reveal(g, 16)
        return done
      end, function(done)
        look(j)
        on(done)
      end)
    end
    bars(j, function()
      if w.kind == "ask" then return j.ui.ask(w.text, on) end
      if w.kind == "forget" then return j.ui.forget(w.at, w.move, function(slot) on(slot and slot + 1 or nil) end) end
      if w.kind == "list" then return j.ui.pick(Gd.clean(w.text), w.rows, function(k) on(k and k + 1 or nil) end) end
      j.ui.say(w.text, function()
        -- (a level: its numbers, after the words)
        if j.grown and j.grown.level ~= j.level and j.ui.stats then
          local old = j.stats
          j.level, j.stats = j.grown.level, numbers(j.grown)
          return j.ui.stats(j.grown, old, j.stats, on)
        end
        on()
      end)
    end)
  end
  -- (a script's own list of moves: their names, without the PP beside them)
  local function names(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = Gd.clean(tostring(r):gsub("   .*$", "")) end
    return out
  end
  function go(j, ...)
    local args, n = { ... }, select("#", ...)
    for _ = 1, 2000 do
      j.want = nil
      local ok, err = coroutine.resume(j.co, unpack(args, 1, n))
      args, n = {}, 0
      if not ok then
        log("an item's script: %s", tostring(err))
        return finish(j)
      end
      if coroutine.status(j.co) == "dead" then return finish(j) end
      if j.want then return show(j, j.want) end
      local g = j.ghost
      local s = g.mode == "services" and rawget(g, "service") or nil
      if s and s.line then return show(j, { kind = s.yes ~= nil and "ask" or "say", text = s.line })
      elseif s and s.learn then
        local at = 1
        for i, mon in ipairs(party()) do if mon == s.mon then at = i end end
        return show(j, { kind = "forget", at = at, move = s.learn })
      elseif s or g.mode == "party" then
        -- (a choice: one we have already, else one to ask for)
        local got, wait = nil, nil
        if j.answer then got, wait = j.answer(s) end
        if wait then return wait() end
        if got == nil and s and s.rows and not s.screen then return show(j, { kind = "list", text = s.title, rows = names(s.rows) }) end
        args, n = { got }, 1
      end
    end
    log("an item's script never ends")
    finish(j)
  end
  -- fn(ghost) played over ui ; opts: answer(service) -> what's chosen in a list, after(j), mon (one a level may grow)
  local function run(fn, ui, opts)
    opts = opts or {}
    local j = { ui = ui, answer = opts.answer, after = opts.after, grown = opts.mon }
    j.ghost = ghostOf(j)
    if j.grown then j.level, j.stats = j.grown.level, numbers(j.grown) end
    look(j)
    j.co = coroutine.create(function() return fn(j.ghost) end)
    cur = j
    go(j)
  end

  -- ------- items
  -- (the hook other mods take an item's use by is asked with the game itself)
  local function using(ghost, id, mon, slot)
    local M, Apps, g = engine("src.mods.DSMenus"), engine("src.core.game5.Apps"), H.game()
    return M.useItem(g, nil, id, mon, function(n) return Apps.useItem(ghost, n, nothing, slot) end)
  end
  -- (played out in the field: the Bicycle, a rod, the Dowsing Machine, a map, the Pal Pad, the Vs. Recorder, Honey, a rope)
  local AWAY = { [450] = true, [447] = true, [471] = true, [442] = true, [437] = true, [465] = true, [94] = true, [78] = true }
  local WHOM = { [466] = true }
  function Os.use(id, ui)
    local n, I, g = Gd.num(id), Gd.inventory(), H.game()
    if not (n and I) then return ui.back() end
    local Me, Rp = engine("src.mods.DSMechanics"), engine("src.core.game5.Repel")
    local own = Me and call(Me.itemEffect, n)
    if AWAY[n] and not own then
      local S = engine("src.core.game5.Services")
      if n == 78 and not (S and call(S.exit, g)) then return ui.say(g.battle:msg(3, 56, g.player.name), function() ui.back() end) end
      return ui.leave(function(real) using(real, n) end)
    end
    local info = I.info(g.cart, n)
    local whom = WHOM[n]
    if own then whom = own.needsTarget
    elseif not whom then whom = not (Rp and Rp.isItem(n)) and not info.reviveAll end
    if whom then return ui.party("use", id) end
    ui.back()
    run(function(ghost) return using(ghost, n) end, ui, { after = function() ui.back() end })
  end
  function Os.target(i, id, ui)
    local n, mon = Gd.num(id), party()[i]
    if not (n and mon) then return ui.close() end
    run(function(ghost) return using(ghost, n, mon, i) end, ui, { mon = mon, after = function() ui.close() end })
  end

  -- ------- what one holds
  local function ended(ui, after) return function() if after then after() else ui.back("list") end end end
  local function letterFor(id) local M = engine("src.core.game5.Mail") return M ~= nil and call(M.is, id) == true end
  function Os.give(i, id, ui, after)
    local n, mon = Gd.num(id), party()[i]
    if not (n and mon) then return ended(ui, after)() end
    if letterFor(n) then
      -- (written first, on the game's own paper)
      return deps.outside(function(g) return engine("src.core.game5.menu.Mail").give(g, mon, n) end, function()
        if deps.bx then deps.bx.forget(mon) end
        ui.refresh()
        ended(ui, after)()
      end)
    end
    local first = true
    run(function(ghost) return engine("src.core.game5.menu.Member").hand(ghost, n) end, ui, {
      answer = function()
        if first then first = false return i end
      end, after = ended(ui, after) })
  end
  function Os.take(i, ui)
    local step = 0
    run(function(ghost) return engine("src.core.game5.menu.Member").open(ghost, nothing) end, ui, { answer = function(s)
      step = step + 1
      if step == 1 then return i end
      if step == 2 then for _, r in ipairs(s.rows or {}) do if type(r) == "table" and r.action == "ITEM" then return r end end end
      if step == 3 then return s.rows and s.rows[TAKE_ROW] end
    end })
  end
  function Os.mail(i, ui)
    local mon = party()[i]
    run(function(ghost) return engine("src.core.game5.menu.Mail").held(ghost, mon) end, ui,
        { answer = function() return 2 end })
  end
  function Os.read(i, ui)
    local mon = party()[i]
    ui.back("list")
    deps.outside(function(g) return engine("src.core.game5.menu.Letter").read(g, engine("src.core.game5.Mail").held(mon)) end, nothing)
  end
  function Os.check(id, ui)
    ui.back()
    deps.outside(function(g) return engine("src.core.game5.menu.Mail").check(g, Gd.num(id)) end, nothing)
  end

  -- ------- field moves
  -- (a fifth of its HP to another: the script stops where the one is chosen, and waits)
  function Os.share(i, move, ui)
    local mon, asked = party()[i], false
    local j
    run(function(ghost)
      j = ghosts[ghost]
      -- (its first words ask for whom: the page does)
      local say = ghost.say
      function ghost.say(self, text)
        if text == Os.say(17) then return end
        return say(self, text)
      end
      return engine("src.core.game5.field.Moves").use(ghost, move, mon, nothing)
    end, ui, { answer = function()
      if asked then return nil end
      asked = true
      return nil, function() ui.back("softboiled", i) end
    end })
    return j
  end
  function Os.pour(to, ui)
    local j = cur
    if not j then return ui.back("list") end
    j.ui = ui
    go(j, to)
  end

  -- the game's own refusal, by letting its script run until it does anything else: that is never carried on
  local quiet = setmetatable({}, { __index = function() return nothing end })
  function Os.refusal(i, move)
    local g, mon, M = H.game(), party()[i], engine("src.core.game5.field.Moves")
    if not (M and mon) then return Os.say(80) end
    if move == 19 then return not g.field:zone(g.player.map).fly and Os.say(80) or nil end
    if move == 230 then return not M.open(g) and Os.say(80) or nil end
    local j = {}
    local ghost = ghostOf(j, quiet)
    local ok, err = coroutine.resume(coroutine.create(function() return M.use(ghost, move, mon, nothing) end))
    if not ok then log("a field move: %s", tostring(err)) return Os.say(80) end
    local text = j.want and j.want.kind == "say" and j.want.text
    return text and (text == Os.say(80) or text == Os.say(79)) and text or nil
  end

  -- (once per process on the engine's module, calling this instance: a script of ours that comes to an evolution)
  function Os.install()
    local Ev = engine("src.core.game5.Evolution")
    if not (Ev and type(Ev.run) == "function") then return false end
    local w = rawget(Ev, "__woobOs")
    if not w then
      w = { run = Ev.run }
      Ev.__woobOs = w
      Ev.run = function(g, mon, found, ...)
        if w.ghost and w.ghost(g) then return w.stop(g, mon, found) end
        return w.run(g, mon, found, ...)
      end
    end
    w.ghost = Os.isGhost
    w.stop = function(g, mon, found)
      ghosts[g].want = { kind = "evolve", mon = mon, found = found }
      return coroutine.yield()
    end
    return true
  end
  return Os
end
