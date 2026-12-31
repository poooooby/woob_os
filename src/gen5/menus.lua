-- The modern menus on Black / White: the party and the Bag from the field menu (and the Ready list), a script's "Choose a
-- Pokemon", a team picked for a facility, an item picked or sold, a Pokemon's summary and the page to forget a move, as
-- src/apps/menus.lua's window. The game's screens run in its event (a coroutine), and so does ours: the event waits for
-- the window, and while the window needs a screen of the game's (an evolution, a letter) the event plays that and ours is
-- off the engine's stack until it's over.
--
--   Mn = menus(host, Gd, deps)   deps: Sh, os (offscreen.lua's), party (env.party), battle (battle.lua's), T, on(kind, battle) ("party" | "bag" |
--                                "summary"), log, now
--                                shop (realshop.lua's)
--   Mn.window() -> the window | nil ; Mn.covered() ; Mn.tick() each frame ; Mn.install()
--   Mn.outside(fn(game), done(got))   a screen of the game's over the window
--   Mn.forget(mon, move, done(slot)) -> opened   the page to forget a move, for a scene of ours (scenes.lua)
--   Mn.ask(game, m) -> m, once answered | nil when ours can't open: from inside the game's event only
--   Mn.wrap(name, fn, impl)   a function of the engine's, ours first: impl(...) -> true, answers... | nil (the game's own)

return function(H, Gd, deps)
  local Mn = {}
  local Sh, Os, Pt, T = deps.Sh, deps.os, deps.party, deps.T
  local engine = H.engine
  local Bt = deps.battle
  local cur, answer = nil, nil
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end

  function Mn.window()
    local w = cur and cur.m.win
    return w and not w.state.closed and w or nil
  end
  function Mn.covered() return cur ~= nil and H.covered(Sh.MAP_ID) end

  -- (the event goes on only from where it waits: never from inside itself)
  local function wake(c, job)
    local g = H.game()
    if c.waiting and g.script then
      c.waiting = false
      g:resume(job)
    end
  end
  -- (what's under ours meanwhile: the field or its menu, never a screen that has just closed)
  local function wait(c)
    local g = H.game()
    g.mode, g.service = c.mode, nil
    c.waiting = true
    local job = coroutine.yield()
    c.waiting = false
    return job
  end

  -- (`open(done)` -> true: another window of ours than the menus', a shop's counter)
  function Mn.ask(g, m, open)
    if cur or g ~= H.game() or not g.script then return nil end
    local c = { m = m, mode = (g.mode == "menu" or g.evolution) and g.mode or g.background or "field" }
    cur = c
    local function closed()
      c.over = true
      Os.cancel()
      if cur == c then cur = nil end
      wake(c)
    end
    local ok
    if open then ok = open(closed)
    else ok = Sh.openFull("menus", g.player, closed, nil, { menu = m, chrome = false, grow = true }) end
    if ok ~= true then
      if cur == c then cur = nil end
      return nil
    end
    while not c.over do
      local job = wait(c)
      if type(job) == "function" then job(g) end
    end
    return m
  end

  function Mn.outside(fn, done)
    local c = cur
    if not (c and c.waiting) then return done(nil) end
    H.cover(Sh.MAP_ID, true)
    wake(c, function(g)
      local ok, got = pcall(fn, g)
      if not ok then log("the game's own screen: %s", tostring(got)) end
      c.back = { done = done, got = ok and got or nil }
    end)
  end
  -- a move to forget, asked for by a screen of the game's while our window is under it: the window's own page
  local function forgetOver(c, mon, move)
    local w, over, slot = Mn.window(), false, nil
    if not (w and w.forgetFor and w.forgetFor({ mon }, 1, move, function(at)
      slot, over = at and at + 1 or nil, true
      wake(c)
    end)) then return false end
    H.cover(Sh.MAP_ID, false)
    while not over do wait(c) end
    H.cover(Sh.MAP_ID, true)
    return true, slot
  end

  -- (asked by a scene of ours, which waits by itself: nothing of the event's here) -> opened ; done(slot | nil)
  function Mn.forget(mon, move, done)
    if cur then
      local w = Mn.window()
      if not (w and w.forgetFor and w.forgetFor({ mon }, 1, move, function(at)
        H.cover(Sh.MAP_ID, true)
        done(at and at + 1 or nil)
      end)) then return false end
      H.cover(Sh.MAP_ID, false)
      return true
    end
    local c = { m = { kind = "summary", list = { mon }, index = 1, learn = move, back = "party.title" } }
    cur = c
    local ok = Sh.openFull("menus", H.game().player, function()
      if cur == c then cur = nil end
      local at = c.m.result and c.m.result.picked
      done(type(at) == "number" and at + 1 or nil)
    end, nil, { menu = c.m, chrome = false, grow = true })
    if ok == true then return true end
    if cur == c then cur = nil end
    return false
  end

  -- ------- a battle's: it stops at each choice, and our window answers it once closed
  local SWITCH = { bag = "bag", party = "party", faint = "party", learn = "summary" }
  local function battle(s, kind)
    if not deps.on(SWITCH[kind], true) then return end
    local c = { battle = true }
    local ok, shown = pcall(function()
      c.m = Bt.menu(s, kind)
      cur = c
      return Sh.openFull("menus", H.game().player, function()
        if cur == c then cur = nil end
        Bt.done(c.m)
      end, nil, { menu = c.m, chrome = false, gear = deps.gear ~= nil and deps.gear() == true, grow = true })
    end)
    if ok and shown then return end
    if not ok then log("a battle's menu stays the game's: %s", tostring(shown)) end
    if cur == c then cur = nil end
    Bt.left(s)
  end
  -- the battle's choice is one a window of ours is over, or is about to be (src/gen5/battleui.lua: its field, then, under it)
  function Mn.covers(b)
    if not Bt then return false end
    if Bt.current() == b then return true end
    local s, kind = Bt.panel()
    return not cur and s ~= nil and H.game().battle == b and deps.on(SWITCH[kind], true) == true
  end

  function Mn.tick()
    local c = cur
    if answer and not c then
      local a, g = answer, H.game()
      answer = nil
      if g.menu then g.menu.recomp = nil end
      if a.how == "field" and a.after then a.after() end
      if g.script then return g:resume(a.how == "menu" and "close" or a.how) end
    end
    if not c and Bt then
      local s, kind = Bt.panel()
      if s then return battle(s, kind) end
    end
    local b = c and c.back
    if b and c.waiting then
      c.back = nil
      H.cover(Sh.MAP_ID, false)
      b.done(b.got)
    end
  end

  -- ------- from the field menu, in an event: "menu" (back to it) | nil (on with the game) ; false: not opened
  local function field(g, kind, page)
    local s = g.player
    if not deps.on(kind) or kind == "party" and not s.party[1] then return false end
    local POCKET = { [0] = "ITEMS", "MEDICINE", "TM_CASE", "BERRY_POUCH", "KEY_ITEMS" }
    local m = Mn.ask(g, kind == "party" and { kind = "party", party = s.party, mode = "list" }
                        or { kind = "bag", pocket = page and POCKET[page] })
    if not m then return false end
    if m.after then
      -- (away to the field: a move used there, the Bicycle)
      if g.mode == "menu" and g.closeMenu then g:closeMenu() end
      g.mode = "field"
      m.after(g)
      return nil
    end
    return "menu"
  end

  -- (each once per process on the engine's table, calling this instance)
  function Mn.wrap(M, fn, impl)
    if type(M) == "string" then M = engine(M) end
    if not (M and type(M[fn]) == "function") then return nil end
    local mark = "__woobOs_" .. fn
    local w = rawget(M, mark)
    if not w then
      w = { orig = M[fn] }
      M[mark] = w
      local function pass(ok, mine, ...)
        if ok and mine then return true, ... end
        if not ok and w.log then w.log("a menu stays the game's: %s", tostring(mine)) end
        return false
      end
      M[fn] = function(...)
        if not w.impl then return w.orig(...) end
        local args, n = { ... }, select("#", ...)
        local function answer(mine, ...)
          if mine then return ... end
          return w.orig(unpack(args, 1, n))
        end
        return answer(pass(pcall(w.impl, ...)))
      end
    end
    w.impl, w.log = impl, log
    return w
  end

  -- the OPTIONS, in an event -> how it was left ("menu" | "field" | "launcher"), what a row wants done then | nil: not opened
  local function options(g)
    local Go, model = deps.options and deps.options(), nil
    if not (Go and Go.ready()) then return nil end
    local m = Mn.ask(g, {}, function(done)
      return Go.open(function(left)
        model = left
        done()
      end)
    end)
    if not m then return nil end
    return model and model.how or "menu", model and model.after or nil
  end

  -- the Pokedex, in an event -> "menu" once it's put away | nil: the game's own (ours not opened, or Classic chosen)
  local function dex(g)
    if (tonumber(g.player.stage) or 0) < 4 or not Sh.openDex then return nil end
    local classic = false
    local m = Mn.ask(g, {}, function(done)
      return Sh.openDex(nil, { session = g.player, onClose = done }, function() classic = true done() end)
    end)
    return m and not classic and "menu" or nil
  end

  local CHOICE = { [1] = "party", [2] = "bag" }
  function Mn.install()
    Os.install()
    local g0 = H.game()
    local Game = g0 and getmetatable(g0) and getmetatable(g0).__index
    -- (chosen on the field menu: ours grows over it)
    local plain, inDex = false, false     -- (inDex: the game's own Pokedex, asked for by us)
    Mn.wrap(type(Game) == "table" and Game or nil, "menuAction", function(g, choice)
      local Tc = deps.card and deps.card()
      if choice == 7 and Tc and Tc.ready and Tc.ready() and not g.script and not cur then
        g:event(function(game)
          if engine("src.core.game5.menu.TrainerCard").open(game) == "close" then return game:closeMenu() end
          game.afterEvent = function() H.reopenMenu(game) end
        end)
        return true
      elseif choice == 5 and not plain and not g.script and not cur and deps.options and deps.options() and deps.options().ready() then
        g:event(function(game)
          local how, after = options(game)
          if not how then
            -- (ours didn't open: the game's own, chosen again)
            game.afterEvent = function()
              H.reopenMenu(game)
              plain = true
              pcall(game.menuAction, game, 5)
              plain = false
            end
          elseif how == "launcher" then game:askLauncher()
          elseif how == "field" then
            game:closeMenu()
            if after then after() end
          else game.afterEvent = function() H.reopenMenu(game) end end
        end)
        return true
      end
      if choice == 3 and not g.script and not cur and (tonumber(g.player.stage) or 0) >= 4 then
        g:event(function(game)
          local how = dex(game)
          if not how then
            Os.fade(game)
            inDex = true
            local ok, got = pcall(engine("src.core.game5.Apps").open, game, 3, Os.fade)
            inDex = false
            if not ok then error(got, 0) end
            how = got
          end
          if how == "menu" then game.afterEvent = function() H.reopenMenu(game) end end
        end)
        return true
      end
      local kind = CHOICE[choice]
      if not kind or g.script or cur or not deps.on(kind) or kind == "party" and not g.player.party[1] then return nil end
      g:event(function(game)
        local how = field(game, kind)
        if how == false then
          log("the %s stays the game's", kind)
          Os.fade(game)
          how = engine("src.core.game5.Apps").open(game, choice, Os.fade)
        end
        if how == "menu" then game.afterEvent = function() H.reopenMenu(game) end end
      end)
      return true
    end)
    -- the Town Map: Fly's, and the one in the Bag. Ours answers as it does, with the place to fly to (START: the game's own)
    Mn.wrap("src.core.game5.menu.TownMap", "open", function(g, mode)
      if cur or not (deps.map and deps.map() and Sh.openMapScreen) then return nil end
      local place, classic
      local m = Mn.ask(g, {}, function(done)
        return Sh.openMapScreen({ session = g.player, mode = mode == "fly" and "fly" or "town",
          onPick = function(_, p) place = p and p.spawn and p.entry or nil done() end, onClose = done,
          classic = function() classic = true done() end })
      end)
      if not m or classic then return nil end
      return true, place
    end)
    -- (and from the Ready list, in an event already)
    Mn.wrap("src.core.game5.Apps", "open", function(g, choice)
      if choice == 3 and not cur and not inDex then
        local how = dex(g)
        if not how then return nil end
        return true, how
      end
      if not CHOICE[choice] or cur then return nil end
      local page = g.bagPage
      local how = field(g, CHOICE[choice], page)
      if how == false then return nil end
      g.bagPage = nil
      return true, how
    end)
    if deps.card and deps.card().install then deps.card().install() end
    -- (OPTIONS from the Ready list: the game makes its screen and waits; ours is over by then, and it's answered for it)
    Mn.wrap("src.core.game5.Recomp", "new", function(g)
      if plain or g ~= H.game() or not g.script or g.mode ~= "options" or cur or answer then return nil end
      local how, after = options(g)
      if not how then g.mode = "options" return nil end
      answer = { how = how, after = after }
      return true, {}
    end)
    -- (a battle's own choices are above; once it's over, what follows it -- an evolution's new move -- is a script's again)
    local function script(g)
      return g == H.game() and g.script ~= nil and (g.background ~= "battle" or g.battle ~= nil and g.battle.mode == "done")
    end
    -- a script's, or a facility's: one Pokemon
    Mn.wrap("src.core.game5.menu.Member", "pick", function(g, o)
      if not script(g) or cur or not deps.on("party") or not g.player.party[1] then return nil end
      o = o or {}
      local party = g.player.party
      local m = Mn.ask(g, { kind = "party", party = party, mode = "choose", note = o.note, validate = o.banned and function(i)
        return o.banned(party[i]) and T("party.notAble") or nil
      end })
      if not m then return nil end
      return true, m.result and m.result.chosen or nil
    end)
    -- a team
    Mn.wrap("src.core.game5.menu.Entry", "pick", function(g, count, banned)
      if not script(g) or cur or not deps.on("party") or not g.player.party[1] then return nil end
      local party = g.player.party
      local m = Mn.ask(g, { kind = "party", party = party, mode = "choose_multi", count = count, immediateChooseCancel = true,
        eligible = function(_, mon) return not banned(mon) end,
        validateChosen = function(list) return Pt.team(party, list, count) end })
      if not m then return nil end
      return true, m.result and m.result.list or nil
    end)
    -- one item, and selling
    Mn.wrap("src.core.game5.script.Collectors", "pick", function(g)
      if not script(g) or cur or not deps.on("bag") then return nil end
      local m = Mn.ask(g, { kind = "bag", location = "choose" })
      if not m then return nil end
      return true, m.result and m.result.chosen and Gd.num(m.result.chosen) or nil
    end)
    Mn.wrap("src.core.game5.Bag", "sell", function(g)
      if not script(g) or cur or not deps.on("bag") then return nil end
      return Mn.ask(g, { kind = "bag", location = "shop" }) and true or nil
    end)
    -- a clerk's counter (src/gen5/realshop.lua)
    if deps.shop then
      Mn.wrap("src.core.game5.menu.Shop", "run", function(g, offer)
        if not script(g) or cur then return nil end
        local open = deps.shop.open(g, offer)
        return open and Mn.ask(g, {}, open) and true or nil
      end)
    end
    -- a summary ; the page to forget a move (0: the Move Deleter's)
    Mn.wrap("src.core.game5.menu.Summary", "open", function(g, mon, o)
      if not script(g) or cur or not mon or not deps.on("summary") then return nil end
      local m = Mn.ask(g, { kind = "summary", list = o and o.list or { mon }, index = o and o.list and o.index or 1, back = "party.title" })
      if not m then return nil end
      return true, nil, m.result and m.result.index or 1
    end)
    Mn.wrap("src.core.game5.menu.Summary", "pick", function(g, mon, move)
      if not script(g) or not deps.on("summary") then return nil end
      local learn = move ~= 0 and move or nil
      if cur then
        if not learn then return nil end
        return forgetOver(cur, mon, learn)
      end
      local m = Mn.ask(g, { kind = "summary", list = { mon }, index = 1, learn = learn, choose = not learn and "sum.pick.delete" or nil,
                            back = "party.title" })
      if not m then return nil end
      local at = m.result and m.result.picked
      return true, type(at) == "number" and at + 1 or nil
    end)
  end
  return Mn
end
