-- The moments we stage ourselves on Black / White (src/gen4/scenes.lua's there), over src/apps/evolution.lua and
-- src/apps/caught.lua, each under Modern Menus with a switch of its own:
--   "evolution"  Evolution.run (after a battle, a stone, a Rare Candy, a script's): it runs in the game's event from a black
--                screen to a black screen, and so does ours. The change is Progression's, the words and the order the cart's
--   "catch"      a catch's page (its Pokedex page the first time, else that one's own facts), with the question about a
--                nickname and, sent to the PC, the cart's line for its box. The engine asks and says nothing here, so it
--                comes as the battle fades (Scenes.cover of "battle"), the battle still behind it ; and the naming screen for a
--                Pokemon (Story.nickname: an Egg, the Name Rater): the keyboard
-- The event waits on a fade that never ends (`hold`): the game draws what's under and takes no buttons. With the option
-- off, both screens shown, the scene host busy or anything failing: the game's own.
--
--   Sc = scenes(H, Gd, deps)   deps: Sh, T, art, wrap (menus.lua's), on(kind), dexInfo(sp), facts(mon), boxName(s, box), forget(mon, move, done) -> opened, log
--   Sc.install() (game.ready) ; Sc.nickFor() -> nil ; Sc.reset() ; Sc.evolveJob, Sc.pages (the tests')

local MUSIC, SHOW, CONGRATS, LEARNED = 0x3f2, 0x3f3, 0x519, 0x515
local PC, BOXED = 234, 176              -- ("... was transferred to ... in someone's PC!", the next one Amanita's)
local AMANITA = 0x96d                    -- (the PC is hers by name from here on: its own script's flag)
local LIGHT, SHATTER, FLASH = 0x7dc, 0x7dd, 0x7df

return function(H, Gd, deps)
  local Sc = {}
  local engine, call = H.engine, Gd.call
  local Sh, T, Art = deps.Sh, deps.T, deps.art
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end
  local function on(g, kind)
    return g ~= nil and g == H.game() and g.script ~= nil and not g.dualScreen and deps.on(kind) == true and Sh.openScene ~= nil
  end
  local function free()
    if not Sh.sceneFree() then return false end
    if Sh.sceneClear then Sh.sceneClear() end
    return true
  end

  -- the event waits for a scene of ours: open(done) -> true once it's up. `view`: what's drawn under it | nil: black
  local function hold(g, view, open)
    local over, waiting, mode, held, cover = false, false, g.mode, g.blackHold, g.cover
    local shown = open(function()
      over = true
      if waiting and g.script then
        waiting = false
        g:resume()
      end
    end)
    if shown ~= true then return false end
    g.reveal = nil
    while not over do
      g.mode, g.since, g.duration = "fade", g.time, math.huge
      if view then g.cover = { view = view, fade = 1e9 } else g.blackHold = "black" end
      waiting = true
      coroutine.yield()
      waiting = false
    end
    g.mode, g.duration, g.blackHold, g.cover = mode, nil, held, cover
    return true
  end

  -- ------- words and sounds
  local function pages(bank, id, ...)
    local g, slots, out = H.game(), { ... }, {}
    local line = g.text:get(bank, id):gsub("{be01:0}\n?", "\f"):gsub("{be%x%x:%d+}", "")
    line = line:gsub("{%x+:(%d+)}", function(n) return tostring(slots[tonumber(n) + 1] or "") end)
    for page in line:gmatch("[^\f]+") do
      page = Gd.clean((page:gsub("\n", " "))):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
      if page ~= "" then out[#out + 1] = page end
    end
    if #out == 0 then out[1] = "" end
    return out
  end
  Sc.pages = pages
  local function audio(f, ...)
    local a = H.game() and H.game().audio
    if a and type(a[f]) == "function" then call(a[f], a, ...) end
  end
  local function music(id) local g = H.game() if g and g.music then call(g.music, g, id) end end
  local function typesOf(sp, form)
    local list = Gd.typesOf(sp, form) or {}
    local a, b = list[1] and tonumber(list[1].id) or 0, list[2] and tonumber(list[2].id) or nil
    return a, b ~= a and b or nil
  end
  -- (HP, Attack, Defense, Sp. Atk, Sp. Def, Speed: the window's order)
  local ORDER = { 1, 2, 3, 5, 6, 4 }
  local function statsOf(mon)
    local data, out = Gd.rules(), {}
    for i, k in ipairs(ORDER) do out[i] = tonumber(call(data.stat, data, mon, k)) or 0 end
    return out
  end

  -- ------- an evolution
  local WORDS = { bank = 204, learned = 3, full = 4, forgot = 5, after = 6, give = 7, kept = 8 }
  local function learnAll(g, mon, ui)
    local data, P = g.battle.data, engine("src.core.game5.Progression")
    local moves = {}
    for _, row in ipairs(data:personal(mon.id, mon.form).learn) do
      if row.level == mon.level then moves[#moves + 1] = row.id end
    end
    local i, step = 0, nil
    local function one(id)
      for _, m in ipairs(mon.moves) do if m.id == id then return step() end end
      local name, move = g.battle:label(mon), data:move(id).name
      local function say(key, after, a, b) ui.say(pages(WORDS.bank, WORDS[key], a or name, b or move), after) end
      if #mon.moves < 4 then
        P.learn(data, mon, id)
        audio("fanfare", LEARNED)
        return say("learned", step)
      end
      local ask
      local function keep()
        ui.ask(pages(WORDS.bank, WORDS.give, name, move), function(yes)
          if yes then return say("kept", step) end
          ask()
        end)
      end
      local function replace(slot)
        local old = slot and mon.moves[slot]
        old = old and old.id
        if not (old and P.learn(data, mon, id, slot)) then return keep() end
        say("forgot", function()
          audio("fanfare", LEARNED)
          say("after", step)
        end, name, data:move(old).name)
      end
      function ask()
        ui.ask(pages(WORDS.bank, WORDS.full, name, move), function(yes)
          if not yes or not deps.forget(mon, id, replace) then keep() end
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

  function Sc.evolveJob(g, mon, found, finish)
    local from, to, form = mon.id, found.id, tonumber(mon.form) or 0
    local data = g.battle.data
    local name = g.battle:label(mon)
    local job = { mon = mon, from = from, to = to, canStop = found.trigger == "level", autoCancel = false, battle = false,
                  level = tonumber(mon.level) or 1, shiny = Gd.shiny(mon) == true, nick = Gd.monName(mon),
                  fromName = Gd.monName(mon), toName = Gd.speciesName(to) }
    -- (a form the new species hasn't: its plain one)
    local toForm = form < (tonumber(data:personal(to).forms) or 1) and form or 0
    local looks, pics = {}, {}
    looks[from] = setmetatable({ id = from, form = form }, { __index = mon })
    looks[to] = setmetatable({ id = to, form = toForm }, { __index = mon })
    function job.pic(which)
      local sp = which == "to" and to or from
      if pics[sp] == nil then pics[sp] = Art and call(Art.pic, sp, looks[sp]) or false end
      return pics[sp] or nil
    end
    function job.types(which)
      if which == "to" then return typesOf(to, toForm) end
      return typesOf(from, form)
    end
    function job.say(key)
      if key == "congrats" then return pages(172, 2, name, Gd.text(70, to)) end
      if key == "stopped" or key == "huh" then return pages(172, 1, name) end
      return pages(172, 0, name)
    end
    function job.cry(which) audio("cry", which == "to" and to or from) end
    function job.introMusic() music(MUSIC) end
    function job.music()
      music(SHOW)
      audio("effect", LIGHT)
    end
    function job.silence() audio("hold", true) end
    function job.burst()
      audio("effect", SHATTER)
      audio("effect", FLASH)
    end
    function job.cancelSound() end
    function job.fanfare() audio("fanfare", CONGRATS) end
    function job.restore()
      audio("hold", false)
      audio("fadeMusic", 127, 3, true)
    end
    function job.pump() end
    local applied = false
    function job.apply()
      if applied then return end
      applied = true
      job.before = statsOf(mon)
      engine("src.core.game5.Progression").transform(data, g.player, mon, found)
      job.after = statsOf(mon)
      job.fromName = Gd.monName(mon)
    end
    function job.learn(ui)
      local ok, err = pcall(learnAll, g, mon, ui)
      if not ok then
        log("the moves after evolving: %s", tostring(err))
        ui.done()
      end
    end
    local done = false
    local function close()
      done = true
      audio("hold", false)
      if not applied then music(nil) end
      audio("fadeMusic", 0, 30)
      finish(applied)
    end
    function job.abandon() if not done then close() end end
    function job.finish(result)
      if done then return end
      if result ~= "stopped" and not applied then pcall(job.apply) end
      close()
    end
    return job
  end

  local function evolve(g, mon, found)
    if type(found) ~= "table" or not Gd.def(found.id) or not on(g, "evolution") or not free() then return nil end
    local evolved, speaker = false, g.speaker
    g.speaker = nil
    music(nil)
    local shown = hold(g, nil, function(done)
      local job = Sc.evolveJob(g, mon, found, function(yes)
        evolved = yes
        done()
      end)
      return Sh.openScene("evolution", g.player, nil, { scene = job, dream = true })
    end)
    g.speaker = speaker
    if not shown then return nil end
    return true, evolved
  end

  -- ------- a catch: its page and its nickname
  local caught = nil
  local function catchJob(kind, mon, c)
    local sp, form = mon.id, tonumber(mon.form) or 0
    local job = { kind = kind, sp = sp, mon = mon, max = 10, seed = Gd.text(70, sp), name = Gd.speciesName(sp), shiny = Gd.shiny(mon) == true }
    job.title = job.name
    job.ball = tonumber(mon.ball) and Gd.item(tonumber(mon.ball)) and Gd.key(mon.ball) or nil
    local pic = nil
    function job.pic()
      if pic == nil then pic = Art and call(Art.pic, sp, mon) or false end
      return pic or nil
    end
    function job.types() return typesOf(sp, form) end
    function job.cry() audio("cry", sp) end
    -- (where its feet are: measured now, before anything draws)
    if Art and Art.foot then call(Art.foot, sp, mon) end
    job.first = not c or c.first
    function job.registered() return kind == "dex" and job.first and T.f("caught.registered", job.name) or nil end
    function job.ask() return kind == "dex" and { T.f("caught.ask", job.name) } or nil end
    function job.pcPages(nick)
      local g = H.game()
      local s = g and g.player
      if not (c and c.box and s and g.text) then return nil end
      local met = type(s.flags) == "table" and s.flags[AMANITA] == true
      local line = call(g.text.get, g.text, PC, met and BOXED + 1 or BOXED)
      local box = deps.boxName and call(deps.boxName, s, c.box)
      if type(line) ~= "string" or type(box) ~= "string" then return nil end
      local who = type(nick) == "string" and nick:find("%S") and nick or job.seed
      line = line:gsub("{0102:%d+}", function() return who end):gsub("{010b:%d+}", function() return box end)
      line = line:gsub("{%x+:%d+}", ""):gsub("%s+", " ")
      return { line }
    end
    function job.alive() return true end
    return job
  end
  -- -> shown, the name given | nil
  local function name(g, kind, mon, view, c)
    local nick
    local shown = hold(g, view, function(done)
      local job, over = catchJob(kind, mon, c), false
      if kind == "dex" then job.info = deps.dexInfo and call(deps.dexInfo, mon.id) or nil end
      if c and not c.first then job.facts = deps.facts and call(deps.facts, mon) or nil end
      function job.finish(got)
        if over then return end
        over, nick = true, type(got) == "string" and got:find("%S") and got or nil
        done()
      end
      function job.abandon() job.finish(nil) end
      return Sh.openScene("caught", g.player, nil, { scene = job, grow = true })
    end)
    return shown, nick
  end

  -- (Gen 4's answer to the engine's hook: here the page comes after)
  function Sc.nickFor() return nil end
  function Sc.reset() caught = nil end

  function Sc.install()
    caught = nil
    deps.wrap("src.core.game5.Evolution", "run", evolve)
    -- (who was caught, and whether it's a first)
    deps.wrap("src.mods.DSHooks", "caught", function(b, mon, _, isNew, box, _, claimed)
      local g = H.game()
      caught = g and b == g.battle and not claimed and { mon = mon, first = isNew == true, box = tonumber(box) } or nil
      return nil
    end)
    deps.wrap("src.core.game5.Scenes", "cover", function(g, view)
      local c = caught
      if view ~= "battle" or not c then return nil end
      caught = nil
      if g.battle.result ~= "caught" or g.battle.foe ~= c.mon or not on(g, "catch") or not free() then return nil end
      local _, nick = name(g, "dex", c.mon, "battle", c)
      if nick then c.mon.nickname = nick end
      return nil
    end)
    deps.wrap("src.core.game5.Story", "nickname", function(g, mon)
      if type(mon) ~= "table" or not Gd.def(mon.id) or not on(g, "catch") or not free() then return nil end
      local shown, nick = name(g, "name", mon, "field")
      if not shown then return nil end
      return true, nick
    end)
  end
  return Sc
end
