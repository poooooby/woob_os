-- The moments we stage ourselves on HeartGold / SoulSilver (src/scenes.lua's there: the same windows, src/apps/evolution.lua
-- and src/apps/caught.lua, over models made here of the engine's own pieces), each under Modern Menus with a switch of its own:
--   "evolution"  Evolution.play (every evolution shown goes through it: after a battle, a stone, a Rare Candy). The change,
--                the Pokedex, the moves after and what follows are the engine's, in the order its own scene has them; that
--                scene itself stands in game.battle meanwhile, asleep, as the game waits on it. A move to forget: our summary
--   "catch"      a first catch's Pokedex page (Dex.entry, asked for by Game4:capture alone) with the question about a
--                nickname, answered for the battle by the engine's catch.nickname hook ; any other catch's question
--                (the battle's nickname) on the same page, with that one's own facts ; the naming screen for a Pokemon
--                (Game4:naming: a catch, an Egg, the Name Rater): the keyboard
-- With the option off, both screens shown, the scene host busy or anything failing: the game's own.
--
--   Sc = scenes(H, Gd, deps)   deps: Sh, T, art, kit, on(kind), dexInfo(sp), forget(record, move, done) -> opened, log
--   Sc.install() (game.ready) ; Sc.nickFor() -> the hook's answer | nil ; Sc.evolveJob (the tests')

local BANK = 197
local MUSIC, CONGRATS, LEARNED, FLASH, REVEAL, SWING, POOF = 1011, 1188, 1184, 1530, 1531, 1529, 1510

return function(H, Gd, deps)
  local Sc = {}
  local engine, call = H.engine, Gd.call
  local Sh, T, Art = deps.Sh, deps.T, deps.art
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end
  local function nothing() end
  local function on(kind)
    local g = H.game()
    return g ~= nil and not g.dualScreen and deps.on(kind) == true and Sh.openScene ~= nil
  end
  -- (free for a scene of ours; one still on its way out ended now, before the next one's job)
  local function free()
    if not Sh.sceneFree() then return false end
    if Sh.sceneClear then Sh.sceneClear() end
    return true
  end

  -- ------- words and sounds
  -- (plain pages: one for each stop of the game's printer)
  local function pages(text)
    local out = {}
    for page in (tostring(text or ""):gsub("\r", "\f") .. "\f"):gmatch("(.-)\f") do
      page = Gd.clean((page:gsub("\n", " "))):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
      if page ~= "" then out[#out + 1] = page end
    end
    if #out == 0 then out[1] = "" end
    return out
  end
  Sc.pages = pages
  local function text(bank, id, vars)
    local g = H.game()
    return (tostring(call(g.dialogue.message, g.dialogue, bank, id, vars, true) or ""):gsub("%$", "₽"))
  end
  local function effect(id)
    local S = engine("src.core.game4.field.Sound")
    if S and S.effect then call(S.effect, H.game(), id) end
  end
  local function audio(f, ...)
    local a = H.game() and H.game().audio
    if a and type(a[f]) == "function" then call(a[f], a, ...) end
  end
  local function cry(sp, form)
    local S = engine("src.core.game4.field.Sound")
    if S and S.cry then call(S.cry, H.game(), { species = sp, form = form }) end
  end
  local function typesOf(sp, form)
    local list = Gd.typesOf(sp, form) or {}
    local a = list[1] and tonumber(list[1].id) or 0
    local b = list[2] and tonumber(list[2].id) or nil
    return a, b ~= a and b or nil
  end
  -- (what each stat was: the engine's own count)
  local function statsOf(record)
    local m = Gd.full(record) or {}
    return { tonumber(m.maxHp) or 0, tonumber(m.attack) or 0, tonumber(m.defense) or 0, tonumber(m.specialAttack) or 0,
             tonumber(m.specialDefense) or 0, tonumber(m.speed) or 0 }
  end

  -- ------- an evolution
  local function learnAll(job, record, ui)
    local g, cart = H.game(), Gd.cart()
    local R, Rules, Hooks = engine("src.core.game4.battle.Roster"), engine("src.core.game4.battle.Rules"), engine("src.mods.DSHooks")
    local moves, i = call(R.newMoves, cart, record) or {}, 0
    local step
    local function say(id, vars, after) ui.say(pages(text(BANK, id, vars)), after) end
    local function one(id)
      local values = { job.said, Gd.text(750, id) }
      if #record.moves < 4 then
        Rules.learn(record.moves, id)
        if Hooks then call(Hooks.learned, g, record, id) end
        R.store(record, R.mon(cart, record))
        audio("fanfare", LEARNED)
        return say(4, values, step)
      end
      local ask
      local function keep()
        ui.ask(pages(text(BANK, 1197, values[2])), function(yes)
          if yes then return say(1198, values, step) end
          ask()
        end)
      end
      local function replace(slot)
        local old = slot and record.moves[slot]
        if not (old and R.replace(cart, record, slot, id)) then return keep() end
        effect(POOF)
        say(1199, nil, function()
          say(1200, { values[1], Gd.text(750, old) }, function()
            say(1201, nil, function()
              audio("fanfare", LEARNED)
              say(1202, values, step)
            end)
          end)
        end)
      end
      function ask()
        say(1193, values, function()
          say(1194, values, function()
            ui.ask(pages(text(BANK, 1195)), function(yes)
              if not yes then return keep() end
              if not deps.forget(record, id, replace) then keep() end
            end)
          end)
        end)
      end
      ask()
    end
    function step()
      i = i + 1
      if not moves[i] then return ui.done() end
      local ok, err = pcall(one, moves[i])
      if not ok then
        log("a move after evolving: %s", tostring(err))
        step()
      end
    end
    step()
  end

  function Sc.evolveJob(g, record, target, method, opts, finish)
    local from, form = record.species, tonumber(record.form) or 0
    local E, R, Hooks = engine("src.core.game4.Evolution"), engine("src.core.game4.battle.Roster"), engine("src.mods.DSHooks")
    local p = g.player
    local named = record.nickname and record.nickname ~= "" and record.nickname or nil
    local job = { mon = record, from = from, to = target, canStop = opts.cancel and true or false, autoCancel = false,
                  battle = opts.battle and true or false, level = tonumber(record.level) or 1, shiny = Gd.shiny(record) == true }
    -- (the names as the cart writes them)
    job.said = named or Gd.text(237, from)
    job.nick, job.fromName, job.toName = Gd.monName(record), Gd.monName(record), Gd.speciesName(target)
    -- (each species' picture of this one: its sex, its colours)
    local looks, pics = {}, {}
    for _, sp in ipairs({ from, target }) do
      looks[sp] = setmetatable({ species = sp }, { __index = record })
    end
    function job.pic(which)
      local sp = which == "to" and target or from
      if pics[sp] == nil then pics[sp] = Art and call(Art.pic, sp, looks[sp]) or false end
      return pics[sp] or nil
    end
    function job.types(which) return typesOf(which == "to" and target or from, form) end
    function job.say(key)
      if key == "congrats" then return pages(text(BANK, 918, { named or Gd.text(237, from), Gd.text(237, target) })) end
      if key == "stopped" or key == "huh" then return pages(text(BANK, 919, job.said)) end
      local list = pages(text(BANK, job.battle and 917 or 915, job.said))
      if job.battle then table.insert(list, 1, pages(text(BANK, 916))[1]) end
      return list
    end
    function job.cry(which) cry(which == "to" and target or from, form) end
    function job.introMusic()
      audio("ambient", nil)
      audio("play", MUSIC, true)
    end
    function job.music() effect(SWING) end
    function job.silence() audio("stopMusic") end
    function job.burst()
      effect(FLASH)
      effect(REVEAL)
    end
    function job.cancelSound() end
    function job.fanfare() audio("fanfare", CONGRATS) end
    function job.restore() end
    function job.pump() end
    local applied = false
    function job.apply()
      if applied then return end
      applied = true
      job.before = statsOf(record)
      E.change(g.cart, p, record, target)
      E.register(p, target, record)
      if Hooks then call(Hooks.evolved, g, record, from, call(E.trigger, method)) end
      if not named then job.said = Gd.text(237, target) end
      job.after = statsOf(record)
      job.fromName = Gd.monName(record)
    end
    function job.learn(ui)
      local ok, err = pcall(learnAll, job, record, ui)
      if not ok then
        log("the moves after evolving: %s", tostring(err))
        ui.done()
      end
    end
    local done = false
    function job.abandon()
      if done then return end
      done = true
      -- (taken away before its end, a reset: the game isn't left waiting)
      if g.battle and rawget(g.battle, "woobOs") then finish(applied) end
    end
    function job.finish(result)
      if done then return end
      done = true
      local evolved = result ~= "stopped"
      if evolved then
        if not applied then pcall(job.apply) end
        call(E.after, g.cart, p, record, method)
        call(R.sync, p)
      end
      finish(evolved)
    end
    return job
  end

  -- in place of Evolution.play -> true when ours took it
  local function evolve(g, cart, p, record, species, method, opts, done)
    if g == nil or g ~= H.game() or p ~= g.player or not on("evolution") or not Gd.def(species) or not free() then return nil end
    local Scene = engine("src.core.game4.EvolutionScene")
    if not (Scene and Scene.new) then return nil end
    local before = g.battle
    local stand = Scene.new(g, record, species, method, opts, nothing)
    local function finish(evolved)
      if g.battle == stand then g.battle = before end
      done(evolved)
    end
    local job = Sc.evolveJob(g, record, species, method, opts, finish)
    stand.woobOs, stand.update, stand.keypressed, stand.mousepressed = true, nothing, nothing, nothing
    -- (what the scene comes in over, a moment: the battle it follows, else the dark)
    function stand.draw()
      if before and before.draw then return before:draw() end
      love.graphics.clear(0, 0, 0, 1)
    end
    g.battle = stand
    if Sh.openScene("evolution", p, nil, { scene = job, dream = true }) then return true end
    g.battle = before
    return nil
  end

  -- ------- a catch: its page and its nickname
  local caught, answer, given = nil, nil, nil
  local function catchJob(kind, record, max)
    local sp = record.species
    local form = tonumber(record.form) or 0
    local job = { kind = kind, sp = sp, mon = record, max = max or 10, seed = "", name = Gd.speciesName(sp), shiny = Gd.shiny(record) == true }
    job.title = job.name
    job.ball = Gd.item(tonumber(record.ball) or -1) and Gd.key(record.ball) or nil
    local pic = nil
    function job.pic()
      if pic == nil then pic = Art and call(Art.pic, sp, record) or false end
      return pic or nil
    end
    function job.types() return typesOf(sp, form) end
    function job.cry() cry(sp, form) end
    function job.registered() return T.f("caught.registered", job.name) end
    function job.ask()
      local got = pages(text(BANK, 868, Gd.text(237, sp)))
      return got[1] ~= "" and got or { T.f("caught.ask", job.name) }
    end
    -- (sent to the PC: the battle's own words for it, on the page; the battle then goes straight on)
    function job.pcPages(nick)
      local c, B = caught, engine("src.core.game4.battle.Encounter")
      local w = B and rawget(B, "__woobOsBox")
      if not (c and c.box and c.record == record and c.battle and not c.battle.claimed and w) then return nil end
      local got
      local stand = { player = c.battle.player, cart = c.battle.cart,
                      foe = { name = type(nick) == "string" and nick:find("%S") and nick or c.battle.foe and c.battle.foe.name } }
      function stand._messages(_, list) got = list end
      call(w.orig, stand, c.box, nothing)
      if type(got) ~= "table" or not got[1] then return nil end
      c.told = true
      local list = {}
      for _, one in ipairs(got) do for _, q in ipairs(pages(one)) do if q ~= "" then list[#list + 1] = q end end end
      return list[1] and list or nil
    end
    function job.alive() return true end
    return job
  end

  local function entry(cart, p, species, onClose, record)
    local g = H.game()
    local c = caught
    if not (c and g and record and c.record == record and p == g.player and on("catch") and free()) then return nil end
    local job = catchJob("dex", record, 10)
    job.seed = Gd.text(237, species)
    job.info = deps.dexInfo and call(deps.dexInfo, species) or nil
    local done = false
    function job.finish(nick)
      if done then return end
      done = true
      answer = { nick = nick }
      onClose()
    end
    local stand
    -- (taken away with no answer: no nickname, the game not left waiting -- unless it's another game by now)
    function job.abandon()
      if not done and g == H.game() and g.player == p and g.menu == stand then return job.finish(nil) end
      done = true
    end
    stand = { update = nothing, keypressed = nothing, mousepressed = nothing, action = nothing, pointer = nothing, woobOs = true }
    function stand.draw()
      local G = love.graphics
      if not c.battle then return G.clear(0, 0, 0, 1) end
      G.push("all")
      G.origin()
      pcall(c.battle.draw, c.battle)
      G.pop()
    end
    if not Sh.openScene("caught", p, nil, { scene = job, grow = true }) then return nil end
    return stand
  end

  -- the battle's question, answered by the page -> a name, false (no), or nil (ask)
  -- (whoever it is: the engine hands mods a record of its own making, and each capture starts with none)
  function Sc.nickFor()
    local a = answer
    answer = nil
    if not a then return nil end
    if type(a.nick) == "string" and a.nick:find("%S") then
      local Rec, g = engine("src.core.game4.Records"), H.game()
      -- (the game counts one given)
      if Rec and Rec.add and g and g.player then call(Rec.add, g.player, 50) end
      return a.nick
    end
    return false
  end

  local naming
  -- any other catch: the battle's question (its own nickname(after)) on the page, with this one's own facts. Yes goes
  -- on through the naming screen, answered there and then
  local function question(battle, after)
    local g, c = H.game(), caught
    if not (g and c and c.battle and battle == c.battle and g.battle == battle and type(after) == "function") then return nil end
    return naming(g, "pokemon", c.record, after, true)
  end

  function naming(g, kind, record, after, again)
    if given and kind == "pokemon" and caught and record == caught.record then
      local nick = given
      given = nil
      after(nick)
      return true
    end
    if kind ~= "pokemon" or g ~= H.game() or type(record) ~= "table" or not Gd.def(record.species) or not on("catch") or not free() then
      return nil
    end
    local job = catchJob(again and "dex" or "name", record, 10)
    function job.registered() return nil end
    if again then
      job.first, job.seed = false, Gd.text(237, record.species)
      job.info = deps.dexInfo and call(deps.dexInfo, record.species) or nil
      job.facts = deps.facts and call(deps.facts, record) or nil
    else
      function job.ask() return nil end
    end
    local stand = { update = nothing, action = nothing, pointer = nothing, woobOs = true }
    -- (Game4:draw shows nothing else under a naming screen: the field, or the battle a catch was in)
    local battle = caught and caught.record == record and caught.battle or nil
    function stand.draw()
      local G = love.graphics
      G.push("all")
      G.origin()
      if battle then pcall(battle.draw, battle) else pcall(g.field, g) end
      G.pop()
    end
    local done = false
    function job.finish(nick)
      if done then return end
      done = true
      if g.namingScreen == stand then g.namingScreen = nil end
      nick = type(nick) == "string" and nick:find("%S") and nick or nil
      if not again then return after(nick) end
      given = nick
      after(nick ~= nil)
      given = nil
    end
    local p = g.player
    function job.abandon()
      if not done and g == H.game() and g.player == p and (again and g.battle == battle or not again and g.namingScreen == stand) then return job.finish(nil) end
      done = true
      if g.namingScreen == stand then g.namingScreen = nil end
    end
    g.buffer = nil
    local In = engine("src.core.Input")
    if In and In.reset then call(In.reset, In) end
    g.namingScreen = stand
    if Sh.openScene("caught", g.player, nil, { scene = job, grow = true }) then
      if again then battle.nicknaming = true end
      return true
    end
    g.namingScreen = nil
    return nil
  end

  -- ------- the takeover: once per process, this instance's code swapped in
  local function wrap(M, fname, key, impl)
    if type(M) ~= "table" or type(M[fname]) ~= "function" then return log("nothing called %s to stand in for", fname) end
    local w = rawget(M, key)
    if not w then
      w = { orig = M[fname] }
      M[key] = w
      M[fname] = function(...)
        if w.impl then
          local ok, took = pcall(w.impl, ...)
          if not ok then
            if w.log then w.log("a scene stays the game's: %s", tostring(took)) end
          elseif took == true then return
          elseif took ~= nil then return took end
        end
        return w.orig(...)
      end
    end
    w.impl, w.log = impl, log
  end
  function Sc.install()
    caught, answer, given = nil, nil, nil
    wrap(engine("src.core.game4.Evolution"), "play", "__woobOsPlay", evolve)
    wrap(engine("src.core.game4.Dex"), "entry", "__woobOsEntry", entry)
    local Game4 = engine("src.core.Game4")
    wrap(Game4, "naming", "__woobOsNaming", function(g, kind, record, after) return naming(g, kind, record, after) end)
    wrap(engine("src.core.game4.battle.Encounter"), "nickname", "__woobOsNickAsk", question)
    wrap(engine("src.core.game4.battle.Encounter"), "boxNotice", "__woobOsBox", function(battle, _, after)
      local c = caught
      if not (c and c.told and battle == c.battle and type(after) == "function") then return nil end
      c.told = nil
      after()
      return true
    end)
    wrap(Game4, "capture", "__woobOsCapture", function(g, record, _, box)
      caught, answer, given = { record = record, battle = g.battle, box = box }, nil, nil
      return nil
    end)
  end
  function Sc.reset() caught, answer, given = nil, nil, nil end
  return Sc
end
