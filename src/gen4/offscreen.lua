-- The game's own item, held-item and form scripts, run off the screen for our Bag and party (HeartGold / SoulSilver):
-- the engine's Bag code over a stand-in with no pictures, its party menu made and never shown, and whatever runs over
-- that (field/Treat.lua, mail/Handing.lua, FormChange.lua) with its words, questions, HP bars, level's numbers, moves to
-- pick and moves to forget handed to our window. So the rules, the sounds and the words are the game's.
--
--   Os = offscreen(host, Gd, deps)   deps: window() -> the open window (src/apps/menus.lua's W) | nil ; log ;
--                                    covered() -> a screen of the game's is over ours
--   Os.use(id, ui) / Os.act(id, action, ui)   an item's USE (GIVE ...) as the game's Bag does it ; ui: the Bag page's
--   Os.target(i, ui, after)   the one chosen for it ; Os.waiting() -> an item waits for one
--   Os.give(i, id, ui, after) ; Os.take(i, ui) ; Os.mail(i, ui)   from the party page
--   Os.share(from, to) -> { amount, a0, a1, b0, b1, text } | nil, why ; Os.tired(i) ;     Softboiled and Milk Drink, done
--   Os.text(bank, id, vars) ; Os.about(id, i) -> the party menu's words about the one in place i ; Os.standIn() ; Os.closeParty() ; Os.cancel() ; Os.busy() ; Os.tick(dt) each frame
--   Os.forget(record, move, done) -> a stand-in for the game's page to forget a move, while one of ours runs

return function(H, Gd, deps)
  deps = deps or {}
  local Os = {}
  local engine, call = H.engine, Gd.call
  local floor = math.floor
  local job, bag = nil, nil
  local USE, GIVE = 0, 3
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end
  local function nothing() end
  -- (overField: the game still paints the field under it, for ours to come in over)
  function Os.standIn() return { overField = true, update = nothing, draw = nothing, keypressed = nothing, mousepressed = nothing, action = nothing, pointer = nothing } end

  local function text(bank, id, vars)
    local g = H.game()
    local D = g and g.dialogue
    -- (the cart's "$" is its Pokedollar sign)
    return (tostring(D and call(D.message, D, bank, id, vars, true) or ""):gsub("%$", "₽"))
  end
  Os.text = text
  -- (the party menu's: each takes the name of the one it's about)
  local function about(id, i)
    local p = H.session()
    local rec = p and p.party[i]
    return text(300, id, { rec and (rec.nickname or Gd.speciesName(rec.species)) or "" })
  end
  Os.about = about

  -- ------- the errand over a party menu, a frame at a time
  -- (counting to the Poof! it types the page a piece at a time, for the pauses)
  local function partial(s) return s:find("^%d, $") or s:find("and$") or s:find("%.%.%. $") end
  local STAT = { maxHp = "maxHp", atk = "attack", def = "defense", spa = "specialAttack", spd = "specialDefense", spe = "speed" }
  local function stats(row)
    if type(row) ~= "table" then return nil end
    local out = {}
    for ours, theirs in pairs(STAT) do out[ours] = tonumber(row[theirs]) or 0 end
    return out
  end
  local function adopt(j, e)
    j.errand = e
    local yield = coroutine.yield
    local function settled() while j.pending or j.unread do yield() end end
    e.dark = 0
    e.fade = nothing
    function e:type(words)
      words = tostring(words or "")
      if partial(words) then return end
      settled()
      j.pending = words
      self.message = { text = words, shown = #words }
    end
    function e:wait()
      if self.stats then
        -- (both pages are one of ours)
        if j.stats == "read" then j.stats = nil return end
        settled()
        j.stats = { old = stats(self.stats.old), new = stats(self.stats.new) }
        while j.stats ~= "read" do yield() end
        return
      end
      settled()
    end
    function e:ask()
      while j.unread do yield() end
      j.question, j.pending = j.pending or "", nil
      j.answer = nil
      while j.answer == nil do yield() end
      local yes = j.answer
      j.answer = nil
      return yes
    end
  end

  local function drop() job, bag = nil, nil end
  local function finish(j)
    if job == j then job = nil end
    local ui, after = j.ui, j.after
    -- ("again": another can be chosen for it)
    local again = bag ~= nil and bag.party ~= nil
    if ui then
      ui.refresh()
      ui.back("list")
    end
    if again then return end
    bag = nil
    if after then after() end
  end
  local function run(ghost, ui, after)
    job = { ghost = ghost, ui = ui, after = after, filled = {}, mons = ghost.mons }
    return job
  end

  -- (what it waits on now, shown)
  local function show(j)
    local ui, ghost, e = j.ui, j.ghost, j.errand
    local p = H.session()
    if ghost.mons ~= j.mons then
      j.mons = ghost.mons
      ui.refresh()
    end
    for i, rec in ipairs(p and p.party or {}) do
      local m = ghost.mons[i]
      if m and rec.hp and m.hp < rec.hp and j.filled[i] ~= m then
        j.filled[i], j.hold = m, true
        ui.refresh()
        ui.hp(i, m.hp, rec.hp, function()
          m.hp = math.max(m.hp, rec.hp - 1)
          j.hold = nil
        end)
        return
      end
    end
    if ghost.buttons and not j.picking then
      j.picking = true
      local names = {}
      for i, b in ipairs(ghost.buttons) do
        if b.field then names[i] = Gd.moveName(b.field.move) end
      end
      ui.pick(Gd.clean(about(ghost.buttons.text or 41, ghost.cursor)), names, function(k)
        ghost.choice = (k or #ghost.buttons - 1) + 1
        e.nextKey = k and "z" or "x"
      end)
    elseif not ghost.buttons then
      j.picking = nil
    end
    if j.pending and not j.unread then
      local words = j.pending
      j.pending, j.unread = nil, true
      ui.refresh()
      ui.say(words, function() j.unread = nil end)
    elseif j.question then
      local words = j.question
      j.question = nil
      ui.ask(words, function(yes) j.answer = yes == true end)
    elseif type(j.stats) == "table" and not j.stats.up then
      j.stats.up = true
      ui.refresh()
      ui.stats(e.record, j.stats.old or j.stats.new, j.stats.new, function() j.stats = "read" end)
    end
  end

  function Os.tick(dt)
    local j = job
    if not j then return end
    local w = deps.window and deps.window()
    if not w then
      -- (ours was closed under it: the rest without a word)
      if not (deps.covered and deps.covered()) then drop() end
      return
    end
    if not j.ui then
      -- (one that asks nobody, Sacred Ash: the party page it was opened over)
      j.ui = w.pageUi and w.pageUi("party") or nil
      if not j.ui then return end
    end
    if j.hold then return end
    local ghost = j.ghost
    local e = ghost.errand
    if e then
      if e ~= j.errand then adopt(j, e) end
      j.live = true
      local ok, err = pcall(e.update, e, math.min(0.05, dt or 0.0167))
      j.live = false
      if not ok then
        log("an item's script: %s", tostring(err))
        if bag then bag.party = nil end
        ghost.errand = nil
        j.pending, j.unread, j.question, j.stats, j.hold = nil, nil, nil, nil, nil
        return finish(j)
      end
      if j.hold then return end
      local okS, errS = pcall(show, j)
      if not okS then log("an item's words: %s", tostring(errS)) end
      return
    end
    if j.pending or j.unread then return show(j) end
    -- (an evolution's scene is over ours: after it)
    if deps.covered and deps.covered() then return end
    if ghost.notice then
      local n = ghost.notice
      ghost.notice = nil
      j.unread = true
      j.ui.refresh()
      j.ui.say(type(n) == "number" and about(n, ghost.cursor) or n, function() j.unread = nil end)
      return
    end
    finish(j)
  end
  function Os.busy() return job ~= nil end
  function Os.waiting() return bag ~= nil and bag.party ~= nil and job == nil end
  function Os.cancel() drop() end

  -- the game's page to forget a move, asked for by the script running: ours in its place
  function Os.forget(record, move, done)
    local j = job
    if not (j and j.live and j.ui and move) then return nil end
    local at = j.ghost.cursor
    for i, r in ipairs(H.session().party) do if r == record then at = i end end
    j.ui.forget(at, move, function(slot) done(slot and slot + 1 or nil) end)
    return Os.standIn()
  end

  -- ------- a party menu that's never shown
  local function ghostParty(i)
    local P, g = engine("src.core.game4.Party"), H.game()
    if not (P and P.new and g) then return nil end
    local ghost = call(P.new, g.cart, g.player, nothing)
    if not ghost then return nil end
    ghost.game, ghost.audio, ghost.refuseEggs, ghost.cursor = g, g.audio, true, i or 1
    return ghost
  end
  local function press(ghost, button)
    ghost.buttons, ghost.choice = { button }, 1
    ghost:keypressed("z")
  end

  -- ------- the game's Bag, with no pictures
  local function words()
    return { show = function(self, t) self.message = t and { text = t } or nil end }
  end
  local function newBag(id)
    local B, I, g = engine("src.core.game4.Bag"), Gd.inventory(), H.game()
    if not (B and I and g) then return nil end
    local pocket = I.pocket(id)
    local b = setmetatable({ cart = g.cart, player = g.player, game = g, audio = g.audio, messages = g.dialogue,
                             words = words(), pocket = pocket, items = I.list(g.player, pocket), selection = 1,
                             places = {}, chosen = id }, B)
    for i, one in ipairs(b.items) do if one == id then b.selection = i end end
    b.onClose = function()
      b.closed = true
      -- (as the START menu does when its Bag closes on an Escape Rope)
      if g.player.escapeRope then g.menu = nil end
    end
    return b
  end
  -- (its words and questions, one after another; then done())
  local function mirror(b, ui, done)
    if b.closed then return done() end
    if b.notice then
      return ui.say(b.notice, function()
        b:keypressed("z")
        mirror(b, ui, done)
      end)
    end
    if b.question then
      return ui.ask(b.question, function(yes)
        b.words.prompt.no = false
        b:keypressed(yes and "z" or "x")
        mirror(b, ui, done)
      end)
    end
    done()
  end

  function Os.act(id, action, ui)
    local g, n = H.game(), Gd.num(id)
    local b = n and newBag(n)
    if not b then return ui.back() end
    drop()
    local menu, dowsing = g.menu, g.dowsing
    b.actions, b.choice = { action }, 1
    local function done()
      if b.closed or g.menu == nil and menu ~= nil or g.dowsing ~= dowsing then
        -- (away, to the field)
        return ui.leave(nothing)
      end
      ui.refresh()
      if b.party then
        bag = b
        if b.party.errand then run(b.party, nil, Os.closeParty) end
        return ui.party(action == GIVE and "give" or "use", id)
      end
      ui.back()
    end
    local ok, err = pcall(function()
      b:keypressed("z")
      mirror(b, ui, done)
    end)
    if not ok then
      log("the game's Bag: %s", tostring(err))
      ui.back()
    end
  end
  function Os.use(id, ui) return Os.act(id, USE, ui) end
  function Os.closeParty()
    local w = deps.window and deps.window()
    local ui = w and w.pageUi and w.pageUi("party")
    if ui then ui.close() end
  end

  -- the one it's for
  function Os.target(i, ui, after)
    if job then return end
    local ghost = bag and bag.party
    if not ghost then return ui.close() end
    ghost.cursor = i
    local p = H.session()
    if p.party[i] and p.party[i].egg then return H.se("ui.deny") end
    local ok, err = pcall(ghost.onTarget, i)
    if not ok then
      log("an item on a Pokemon: %s", tostring(err))
      bag = nil
      return ui.close()
    end
    if ghost.errand then return run(ghost, ui, after) end
    bag = nil
    if after then after() end
  end
  -- (from the party's own ITEM: the Bag's GIVE, straight to this one)
  function Os.give(i, id, ui, after)
    if bag and bag.party then return Os.target(i, ui, after) end
    local n = Gd.num(id)
    local b = n and newBag(n)
    if not b then
      if after then after() end
      return
    end
    b.actions, b.choice = { GIVE }, 1
    b:keypressed("z")
    bag = b
    Os.target(i, ui, after)
  end
  function Os.take(i, ui)
    local ghost = ghostParty(i)
    if not ghost then return ui.back("list") end
    bag = nil
    press(ghost, { 0, 0, 0, 0, 144 })
    run(ghost, ui)
  end
  function Os.mail(i, ui)
    local ghost = ghostParty(i)
    if not ghost then return ui.back("list") end
    bag = nil
    press(ghost, { 0, 0, 0, 0, 133 })
    run(ghost, ui)
  end

  -- a fifth of its HP to another: the game's own menu poured out at once
  function Os.share(from, to)
    local ghost, p = ghostParty(to), H.session()
    if not ghost then return nil end
    local a, b = p.party[from], p.party[to]
    local a0, b0 = ghost.mons[from].hp, ghost.mons[to].hp
    ghost.healer = from
    ghost:keypressed("z")
    if not ghost.pour then return nil, type(ghost.notice) == "number" and about(ghost.notice, to) or ghost.notice end
    -- (records without HP of their own are whole)
    a.hp, b.hp = a0, b0
    local amount = ghost.pour.amount
    for _ = 1, 4000 do
      if not ghost.pour then break end
      ghost:update(1 / 30)
    end
    return { amount = amount, a0 = a0, b0 = b0, a1 = a.hp, b1 = b.hp, text = ghost.notice }
  end
  function Os.tired(i)
    local r = Gd.full(H.session().party[i])
    return not r or r.hp <= floor(r.maxHp / 5)
  end

  return Os
end
