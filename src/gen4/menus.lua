-- The modern menus on HeartGold / SoulSilver: the party menu and the Bag from START, a script's "Choose a Pokemon.", and
-- the page to forget a move (the Move Deleter's, the Move Relearner's), as src/apps/menus.lua's window over the game's
-- START menu (it stays in game.menu) or in place of a screen of its own (a stand-in there that does nothing).
-- While the game puts up a screen of its own over ours -- a letter, an evolution, the Berry Pots, another mod's -- our
-- state leaves the engine's stack, so that screen has the buttons and the picture, and comes back after it.
--
--   Mn = menus(host, Gd, deps)   deps: Sh, os, battle (battle.lua's), shop (realshop.lua's), card() (trainercard.lua's), options() (options.lua's), on(kind, battle) ("party" | "bag" | "summary"), log, now
--   Mn.open("party" | "bag") -> opened ; Mn.window() -> the window | nil ; Mn.covered() ; Mn.tick() each frame ; Mn.install()

return function(H, Gd, deps)
  local Mn = {}
  local Sh, Os, Bt = deps.Sh, deps.os, deps.battle
  local engine = H.engine
  local cur = nil
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end

  function Mn.window()
    local w = cur and cur.m.win
    return w and not w.state.closed and w or nil
  end
  function Mn.covered() return cur ~= nil and H.covered(Sh.MAP_ID) end

  -- m: the window's (src/apps/menus.lua) ; done(m) once it's closed. root: the START menu it's over
  local function show(m, root, done)
    local g = H.game()
    if cur then return false end
    local c = { m = m, root = root, battle = g.battle }
    cur = c
    local ok = Sh.openFull("menus", g.player, function()
      if cur == c then cur = nil end
      Os.cancel()
      if m.after then
        local okA, err = pcall(m.after)
        if not okA then log("a menu's end: %s", tostring(err)) end
      end
      if done then done(m) end
    end, nil, { menu = m, chrome = false, gear = c.battle ~= nil and deps.gear ~= nil and deps.gear() == true, grow = true })
    if not ok and cur == c then cur = nil end
    return ok == true
  end

  function Mn.open(kind)
    local g = H.game()
    if not (g and g.player and deps.on(kind)) then return false end
    if kind == "party" and not (g.player.party and g.player.party[1]) then return false end
    -- (a call rings on under the menu: put down, as the game's own menu does)
    local Phone = engine("src.core.game4.field.Phone")
    if Phone and Phone.stop then pcall(Phone.stop, g) end
    if kind == "party" then return show({ kind = "party", party = g.player.party, mode = "list" }, g.menu) end
    return show({ kind = "bag" }, g.menu)
  end

  -- the page to forget a move, for an evolution of ours (src/gen4/scenes.lua): over it, or in the window it was started from.
  -- done(slot 1..4 | nil) -> opened
  function Mn.forget(record, move, done)
    local c = cur
    if c then
      local w = Mn.window()
      if not (w and w.forgetFor) then return false end
      local function after(slot)
        c.pick = nil
        done(slot and slot + 1 or nil)
      end
      if not w.forgetFor({ record }, 1, move, after) then return false end
      c.pick = true
      H.cover(Sh.MAP_ID, false)
      return true
    end
    return show({ kind = "summary", list = { record }, index = 1, learn = move, back = "party.title" }, nil, function(m)
      local at = m.result and m.result.picked
      done(type(at) == "number" and at + 1 or nil)
    end)
  end

  local SWITCH = { bag = "bag", party = "party", faint = "party", learn = "summary" }
  local function battle(p, kind)
    if not deps.on(SWITCH[kind], true) then return end
    local ok, shown = pcall(function() return show(Bt.menu(p, kind), nil, Bt.done) end)
    if ok and shown then return end
    if not ok then log("a battle's menu stays the game's: %s", tostring(shown)) end
    Bt.left(p)
  end

  -- the battle's panel is one a window of ours is over, or is about to be (src/gen4/battleui.lua: its field, then, under it)
  function Mn.covers(b)
    if not Bt then return false end
    if Bt.current() == b then return true end
    local p, kind = Bt.panel()
    return not cur and p ~= nil and b.panel == p and deps.on(SWITCH[kind], true) == true
  end
  local last
  function Mn.tick()
    local t = deps.now and deps.now() or 0
    local dt = last and t - last or 0
    last = t
    local c, g = cur, H.game()
    if c and g then
      local over = not c.pick and (g.pc ~= nil or g.battle ~= c.battle or g.namingScreen ~= nil or c.root ~= nil and g.menu ~= nil and g.menu ~= c.root)
      if over ~= H.covered(Sh.MAP_ID) and H.has(Sh.MAP_ID) then H.cover(Sh.MAP_ID, over) end
    end
    Os.tick(dt)
    -- (a battle's Bag or Pokemon, a move to forget there: the game's panel just came up)
    if not cur and Bt then
      local p, kind = Bt.panel()
      if p then battle(p, kind) end
    end
  end

  -- (each once per process on the engine's module, calling this instance)
  local function wrap(name, impl, fn, after)
    fn = fn or "new"
    local M = engine(name)
    if not (M and type(M[fn]) == "function") then return end
    local mark = "__woobOs" .. (fn == "new" and "" or fn)
    local w = rawget(M, mark)
    if not w then
      w = { orig = M[fn] }
      M[mark] = w
      M[fn] = function(...)
        -- (after: ours is made from the game's own)
        if w.impl and after then
          local own = w.orig(...)
          local ok, got = pcall(w.impl, own, ...)
          if not ok and w.log then w.log("a screen stays the game's: %s", tostring(got)) end
          return ok and got or own
        end
        if w.impl then
          local ok, got = pcall(w.impl, ...)
          if ok and got then return got end
          if not ok and w.log then w.log("a menu stays the game's: %s", tostring(got)) end
        end
        return w.orig(...)
      end
    end
    w.impl, w.log = impl, log
    return w
  end
  Mn.wrap = wrap

  function Mn.install()
    if deps.card then deps.card().install() end
    H.menuRow = function(kind)
      if kind == "options" then
        local Go = deps.options and deps.options()
        return Go ~= nil and Go.open()
      end
      return Mn.open(kind)
    end
    -- (300:29, "Choose a Pokemon.": a script's, answered with one or with nobody)
    wrap("src.core.game4.Party", function(_, player, onClose, onTarget, prompt)
      local g = H.game()
      if prompt ~= 29 or onTarget == nil or onClose ~= onTarget or not g or player ~= g.player then return nil end
      if not deps.on("party") or not player.party[1] then return nil end
      local ok = show({ kind = "party", party = player.party, mode = "choose" }, nil, function(m)
        onTarget(m.result and m.result.chosen or nil)
      end)
      return ok and Os.standIn() or nil
    end)
    wrap("src.core.game4.ForgetMove", function(_, record, move, done)
      local stand = Os.forget(record, move, done)
      if stand then return stand end
      if cur or not deps.on("summary") then return nil end
      local m = { kind = "summary", list = { record }, index = 1, learn = move or nil, choose = not move and "sum.pick.delete" or nil,
                  back = "party.title" }
      local ok = show(m, nil, function()
        local at = m.result and m.result.picked
        done(type(at) == "number" and at + 1 or nil)
      end)
      return ok and Os.standIn() or nil
    end)
    -- (a clerk's counter, and selling to one: the Bag)
    wrap("src.core.game4.Mart", function(counter, _, p, done)
      return deps.shop and not cur and deps.shop.open(counter, p, done) or nil
    end, "new", true)
    wrap("src.core.game4.Mart", function(g, done)
      if g ~= H.game() or not deps.on("bag") then return nil end
      return show({ kind = "bag", location = "shop" }, nil, done) and Os.standIn() or nil
    end, "sell")
  end
  return Mn
end
