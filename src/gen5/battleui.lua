-- The battle UI (src/battleui.lua: what it is, and its rule -- only the drawing is ours) on Black / White, drawn by the same
-- page as every other game's (src/apps/battleui_view.lua). Two, four or six boxes: double, triple and rotation battles.
--
--   Bu = BattleUi(H, Gd, deps)   as src/gen4/battleui.lua's, and deps.weigh(battle, type, foe) -> 0 .. 4 (battle.lua's)
--
-- The game shows one screen: while it asks, its picture squeezed over the lower screen's buttons. Drawn as the upper screen
-- of two (View.draw's `screen` = 1) and with the two hooks saying its boxes and its foot are hidden, it's the whole field
-- instead, its camera on the menu's view -- so ours, over it, leave the Pokemon in sight while you choose. What happens is
-- read from the effect being played (battle.effect, battle.elapsed) with the game's own timing.
-- The game's own: with both of its screens shown, in a link battle, a Battle Video, a lesson.

local max, min, floor = math.max, math.min, math.floor
local PASSES = 24                 -- (asked twice a frame: so many with none of our frames, and it's the game's again)
local BALL = 14
local BACK_KEY = 9
local GIMMICK, NEXT = 11, 12   -- (the power-up's keys, as the touch panel numbers them)
local FRESH = 0.5
local HEAL, LEVEL, ENTER = 0.85, 1.1, 0.30
local DOWN, HOLD, UP = 0.05, 0.08, 0.10
local STILL = 0.18
local SHY = 0.10                  -- (a box clears this fast while a move plays, and comes back)
-- the game's conditions (paralysed, asleep, frozen, burned, poisoned, badly) as the page numbers them ; their words
local COND = { 5, 1, 4, 3, 2, 6 }
local WORD = { "slp", "psn", "brn", "frz", "par", "psn" }
local FX = { [0] = "star", "star", "ring", "ring", "shards", "shards", "leaf", "ring", "shards", "star", "fire", "water", "leaf",
             "electric", "ring", "shards", "star", "star", "ring" }
local BY_COND = { [2] = 3, [6] = 3, [3] = 10 }
local STATS = { { 2, "ATK" }, { 3, "DEF" }, { 5, "SPA" }, { 6, "SPD" }, { 4, "SPE" }, { 7, "ACC" }, { 8, "EVA" } }
local GROW = { { 1, "dex.stat.hp", "hp" }, { 2, "dex.stat.atk", "atk" }, { 3, "dex.stat.def", "def" }, { 5, "dex.stat.spa", "spa" },
               { 6, "dex.stat.spd", "spd" }, { 4, "dex.stat.spe", "spe" } }
local PALE = { 255, 250, 224 }
local EFFWORD = { [4] = "4×", [2] = "2×", [0.5] = "0.5×", [0.25] = "0.25×", [0] = "0×" }
local ASKS = { commands = true, moves = true, target = true, ask = true }
local DIR = { up = true, down = true, left = true, right = true }
local LAST = 5                    -- (the boxes: 0, 2, 4 ours, 1, 3, 5 theirs, from the top)

return function(H, Gd, deps)
  local Bu = {}
  local K, T, V = deps.K, deps.T, deps.view
  local D = V.dialogue
  local engine = H.engine
  V.LOUD = { 0.5, 0.35 }
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
  end
  -- (one that isn't to be had is asked for once: each time costs an error)
  local none, parts = {}, {}
  local function maybe(name)
    if none[name] then return nil end
    local m = engine(name)
    if not m then none[name] = true end
    return m
  end
  local function part(name)
    local m = parts[name] or engine("src.core.game5.battle." .. name)
    parts[name] = m
    return m
  end
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local function log(fmt, ...) if deps.log then deps.log(fmt, ...) end end

  -- (the options, four times a second: each read of one costs a little)
  local kept = {}
  local function setting(key)
    local k, t = kept[key], now()
    if not k then
      k = { at = -10 }
      kept[key] = k
    end
    if t - k.at > 0.25 or t < k.at then k.at, k.v = t, deps[key] and deps[key]() end
    return k.v
  end
  local failed, passes = false, 99
  local seen, sawHud, sawText = nil, false, false
  local shownAt, askAt, textAt, openAt, openKey = -10, -10, -10, -10, nil
  local battleOf, menuAt = nil, false
  local hits = { n = 0 }
  local press, panel, asking, picked = nil, nil, false, 1

  -- ------- may it be ours
  local function clearOf(g)
    local list = g.stack and g.stack.states
    for i = 1, type(list) == "table" and #list or 0 do if not H.mine(list[i]) then return false end end
    return true
  end
  local function ours(b)
    if failed or passes > PASSES or not b or not setting("on") then return false end
    local g = H.game()
    return g ~= nil and g.battle == b and not g.dualScreen and not b.duel and b.kind ~= "tutorial" and not (b.tape and b.tape.playing)
      and clearOf(g)
  end

  -- ------- words
  local function shout(s) return K.upper and K.upper(s) or s:upper() end
  local EMPTY = { lines = { { n = 0, runs = {} } }, n = 0 }
  EMPTY.book = { EMPTY }
  -- a message as the game breaks it (240 across, in its own letters) ; three lines and more: two at a time, as it rolls
  local said, page = nil, EMPTY
  local function lineOf(s)
    local run, all = { n = 0, cum = {} }, ""
    for c in tostring(s):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
      -- (the game's small PkMn is two letters of its own: ours one sign)
      if c == "\226\146\134" then c = K.PKMN or "PKMN" end
      if c ~= "\226\146\135" then
        all = all .. c
        run.n = run.n + 1
        run.cum[run.n] = all
      end
    end
    return { n = run.n, runs = run.n > 0 and { run } or {} }
  end
  local function pageOf(b, s)
    if s == said then return page end
    said = s
    if type(s) ~= "string" or s == "" then page = EMPTY return page end
    local lines, font = nil, b.view and b.view.font
    local rolled = select(2, s:gsub("\n", "")) > 1
    if rolled or not font then
      lines = {}
      for l in (s .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = l end
    else
      lines = call(font.wrap, font, s, 240)
      if type(lines) == "table" and #lines > 2 then lines = call(font.wrap, font, (s:gsub("%s+", " ")), 240) end
      if type(lines) ~= "table" or not lines[1] then lines = { s } end
    end
    page = { lines = {}, n = 0 }
    for i = 1, #lines do page.lines[i] = lineOf(lines[i]) end
    page.book = { page }
    if #lines > 2 then
      page.wins = {}
      for i = 2, #lines do
        local w = { lines = { page.lines[i - 1], page.lines[i] }, n = 0 }
        w.book = { w }
        page.wins[i] = w
      end
    end
    return page
  end
  -- -> the page, letters shown at that age, whether they all are
  local function typed(b, s, age)
    local pg, rate = pageOf(b, s), part("Message").rate(b.p.speed)
    if not pg.wins then
      local n, all = floor(age * rate + 1e-6) + 1, 0
      for i = 1, #pg.lines do all = all + pg.lines[i].n end
      return pg, n, n >= all
    end
    local tick, start, last, n = floor(age * 60 + 1e-6), 0, 1, 0
    for i = 1, #pg.lines do
      if i > 2 then start = start + part("Message").roll end
      if tick < start then break end
      last, n = i, min(pg.lines[i].n, floor((tick - start) * rate / 60 + 1e-6) + 1)
      start = start + pg.lines[i].n * 60 / rate
    end
    if last < 2 then return pg.wins[2], n, false end
    return pg.wins[last], pg.lines[last - 1].n + n, last == #pg.lines and n >= pg.lines[last].n
  end
  -- what will it do: kept, asked again for another Pokemon or twice a second (making it makes garbage)
  local askedOf, askedAt, asks = nil, -10, ""
  local function promptOf(b)
    local t = now()
    if askedOf ~= b.hero or t - askedAt > 0.5 or t < askedAt then askedOf, askedAt, asks = b.hero, t, part("Formation").prompt(b) end
    return asks
  end
  local function text(b)
    if b.mode == "ask" then
      local pg, n = typed(b, b.question, b.elapsed)
      return pg, n, false
    end
    if b.mode ~= "message" then return pageOf(b, b.mode == "done" and b.message or promptOf(b)), 1e6, false end
    local e, t, M5 = b.effect, b.elapsed, part("Motion")
    if not b.message or b.message == "" then return EMPTY, 0, false end
    -- (EXP counted on into the next level: what was said stays)
    if e and (e.again or e.kind == "stats") then
      local pg = pageOf(b, b.message)
      return pg.wins and pg.wins[#pg.lines] or pg, 1e6, e.kind == "stats"
    end
    local age
    if not e then age = part("Message").look(b)
    elseif e.kind == "challenge" then age = t - M5.challenge
    elseif e.firstThrow then age = t - M5.go
    elseif e.wild then age = t - 80 / 60
    else age = part("Message").look(b) end
    if age < 0 then return EMPTY, 0, false end
    local pg, n, all = typed(b, b.message, age)
    return pg, n, all and b.duration == 0
  end

  -- ------- a box, read as the game would have drawn it
  local function make(id)
    local m = { id = id, foe = id % 2 == 1, types = {}, nTypes = 0, chips = {}, nChips = 0, hp = 0, max = 1, a = 1, at = -10, moved = -10, stages = {},
                x = 0, y = 0, rect = { 0, 0, 0, 0 } }
    for i = 1, #STATS do m.chips[i] = { text = "", up = true } end
    return m
  end
  local boxes = {}
  for i = 0, LAST do boxes[i] = make(i) end
  local bars = { { foe = false, ox = 0, balls = {} }, { foe = true, ox = 0, balls = {} } }
  local stageWords = {}
  local function stageWord(i, n)
    local k = i * 16 + n
    local s = stageWords[k]
    if not s then
      local b = i > 5 and 3 or 2
      s = STATS[i][2] .. " " .. ("%.2f"):format(floor((n >= 0 and (b + n) / b or b / (b - n)) * 100 + 0.5) / 100):gsub("0+$", ""):gsub("%.$", "") .. "x"
      stageWords[k] = s
    end
    return s
  end
  local function takeHit(m, from, to, move)
    local n = floor(from + 0.5) - floor(to + 0.5)
    if n <= 0 then return end
    local h = m.hitNow
    if not h then h = {} m.hitNow = h end
    local ty, eff, crit
    h.move = false
    for i = 1, hits.n do
      local e = hits[i]
      if e.mon == m.mon and not e.used and (e.n == n or to <= 0 and e.n >= n) then ty, eff, crit, e.used, h.move = e.type, e.eff, e.crit, true, true break end
    end
    if not ty and move then ty, h.move = Gd.typeId(move.kind), true end
    ty = ty or BY_COND[m.cond or 0]
    h.fx, h.c1, h.c2 = FX[ty or 0] or "star", V.TYPE[ty or 0] or V.TYPE[0], PALE
    h.n, h.crit, h.from, h.to, h.on, h.early, h.at, h.eff = n, crit, from, to, true, false, now(), eff
    V.weigh(h, m.max or from, eff, ty, not eff and BY_COND[m.cond or 0] ~= nil)
    h.word = eff and (eff >= 20 and T("touch.super") or eff > 0 and eff < 10 and T("touch.weak")) or nil
    m.hitAt, m.healAt = now(), nil
    if m.ghost == nil or m.ghost < from then m.ghost = from end
  end
  local function typeIn(m, ty)
    if ty and not (m.nTypes == 1 and m.types[1] == ty) then
      m.nTypes = m.nTypes + 1
      m.types[m.nTypes] = ty
    end
  end
  local function aimedAt(e, mon)
    if not e then return false end
    if e.target == mon then return true end
    for i = 1, e.targets and #e.targets or 0 do if e.targets[i] == mon then return true end end
    return false
  end
  -- its HP on the bar now (battle/View.lua's creature()): a hit's from its moment on, a pixel a frame
  local function hpOf(b, mon)
    local e = b.effect
    if e and (e.kind == "hit" or e.kind == "heal" or e.kind == "drain") and aimedAt(e, mon) then
      local old = e.olds and e.olds[mon] or e.old or mon.hp
      local from = e.kind == "hit" and part("Timing").impact(e, b.p.noScene) or 0
      return part("Gauge").drained(mon, old, floor((b.elapsed - from) * 60 + 1e-6))
    end
    return mon.hp
  end
  local GOLD, PALE, PINK, VIOLET = { 255, 206, 74 }, { 255, 250, 224 }, { 255, 120, 200 }, { 150, 90, 255 }
  -- what it has become, and its types as they're shown (WoobleDex's; asked a few times a second: an answer can be a table)
  local function becomes(m, mon, fresh, t)
    local P = deps.power
    m.mark, m.wear, m.c1, m.c2 = nil, nil, nil, nil
    if not P then return end
    if fresh or t - (m.typesAt or -1) > 0.2 or t < m.typesAt then
      m.typesAt = t
      m.markWas, m.tera = P.mark(mon)
      m.dex1, m.dex2 = P.types(mon)
      if m.tera then m.dex1, m.dex2 = m.tera, nil end
    end
    local label, tera = m.markWas, m.tera
    if m.dex1 then
      m.nTypes = 0
      typeIn(m, m.dex1)
      if m.dex2 then typeIn(m, m.dex2) end
    end
    if not label then return end
    local t1, t2 = V.TYPE[m.types[1]], m.nTypes > 1 and V.TYPE[m.types[2]] or nil
    m.mark = label
    -- (Stellar: no one type)
    if label == "TERA" then m.wear, m.c1, m.c2 = "tera", V.TYPE[tera] or VIOLET, V.TYPE[tera] or PINK
    elseif label == "ULTRA" then m.wear, m.c1, m.c2 = "mega", GOLD, PALE
    elseif label == "DYNAMAX" or label == "G-MAX" then m.wear, m.c1, m.c2 = "dynamax", nil, nil
    else m.wear, m.c1, m.c2 = "mega", t1 or VIOLET, t2 or t1 or PINK end
  end
  local lastSeen = setmetatable({}, { __mode = "k" })
  local function fill(m, b, mon)
    local t = now()
    local fresh = m.mon ~= mon
    if fresh then
      V.forget(m)
      if m.hitNow then m.hitNow.on = false end
      m.hit, m.heal, m.level, m.hitAt, m.healAt, m.levelAt, m.lvWas, m.ghost, m.hpWas = nil, nil, nil, nil, nil, nil, nil, nil, nil
      -- (new here: it slides in ; one that only changed places doesn't)
      m.inAt = t - (lastSeen[mon] or -10) > 1 and t or nil
    end
    lastSeen[mon] = t
    m.mon = mon
    if fresh or m.nick ~= mon.nickname or m.sp ~= mon.id or m.form ~= mon.form then
      m.nick, m.sp, m.form, m.name = mon.nickname, mon.id, mon.form, b:label(mon)
      local own = b.data:personal(mon.id, mon.form)
      m.sex = own.genderRatio ~= 255 and (mon.gender == 1 and "f" or "m") or nil
      m.own1, m.own2 = Gd.typeId(own.kind), own.secondary and Gd.typeId(own.secondary) or nil
    end
    m.nTypes = 0
    typeIn(m, m.own1)
    typeIn(m, m.own2)
    becomes(m, mon, fresh, t)
    local top = max(1, tonumber(mon.maxHp) or 1)
    if m.max ~= top then m.hpWas = nil end
    m.max = top
    local hp = max(0, tonumber(hpOf(b, mon)) or 0)
    if m.hpWas and hp < m.hpWas then
      local e = b.effect
      if m.way ~= -1 or t - m.moved > STILL then
        local mine = e and aimedAt(e, mon)
        takeHit(m, m.hpWas, mine and min(hp, mon.hp) or hp, mine and e.kind == "hit" and e.move or nil)
      end
      m.way, m.moved = -1, t
    elseif m.hpWas and hp > m.hpWas then
      if m.way ~= 1 or t - m.moved > STILL then
        m.healAt, m.hitAt = t, nil
        V.mend(m, max(hp, mon.hp) - m.hpWas)
      end
      m.way, m.moved = 1, t
    end
    m.hpWas, m.hp = hp, hp
    local h = m.hitNow
    if h and h.on then
      if hp > h.from or hp <= h.to then h.on = false
      else m.hp = h.from + (h.to - h.from) * V.fallen(h, (h.from - hp) / (h.from - h.to)) end
    end
    local lv = tonumber(mon.level)
    if lv and m.lvWas and lv > m.lvWas then m.levelAt = t end
    m.lvWas = lv
    local L = maybe("src.ui.LevelDisplay")
    if L and L.visible and call(L.visible, mon, m.foe and "battle.enemy" or "battle.player", b.game) == false then lv = nil end
    m.lv = lv
    m.exp = nil
    if not m.foe and not m.slim then
      local e = b.effect
      local k = (tonumber(mon.level) or 1) < 100 and b:progress(mon) or 0
      if e and e.kind == "exp" and e.target == mon then k = min(k, e.old + max(0, b.elapsed) * 60 * (e.again and 0.75 or 1) / 80)
      elseif e and e.mon == mon then k = 0 end
      m.exp = max(0, k)
    end
    m.cond = mon.hp > 0 and COND[mon.status or 0] or nil
    V.watch(m, mon, b, t)
    local code = T.code and T.code() or "en"
    if m.wordOf ~= m.cond or m.wordIn ~= code then m.wordOf, m.wordIn, m.condWord = m.cond, code, m.cond and T("sum.status." .. WORD[m.cond]) or nil end
    -- (a change is said as the game says it, not when it's worked out: read while it waits for a command)
    local stages = b.stages and b.stages[mon]
    if fresh or menuAt then for i = 1, #STATS do m.stages[i] = stages and tonumber(stages[STATS[i][1]]) or 0 end end
    m.nChips = 0
    for i = 1, #STATS do
      local n = max(-6, min(6, m.stages[i] or 0))
      if n ~= 0 then
        m.nChips = m.nChips + 1
        m.chips[m.nChips].text, m.chips[m.nChips].up = stageWord(i, n), n > 0
      end
    end
  end

  -- (other mods answer it, and an answer may cost them something: asked four times a second, not every frame)
  local markFor, markAt, markIs = nil, 0, true
  local function marked(b)
    local t = now()
    if markFor == b and t >= markAt and t - markAt < 0.25 then return markIs end
    local Hooks = maybe("src.mods.DSHooks")
    markFor, markAt, markIs = b, t, not (Hooks and Hooks.markerVisible) or call(Hooks.markerVisible, b) ~= false
    return markIs
  end
  -- which boxes the game would show (View.lua's gauge() and creature())
  local on = {}
  local function put(b, id, mon)
    local e, t = b.effect, b.elapsed
    if not mon or b.mode == "message" and e and e.kind == "challenge" then return end
    local mine, at = id % 2 == 0, e and aimedAt(e, mon)
    if b.fallen and b.fallen[mon] and not at then return end
    if e then
      if e.kind == "faint" and e.target == mon and t >= 0 then return end
      if e.kind == "enter" then
        if at and (e.wild or t < part("Motion").panel(e)) then return end
        if mine and e.target == b.foe and not e.replacement then return end
      end
    end
    if mine and (b.caught or e and e.kind == "throw" and t >= 0) then return end
    local m = boxes[id]
    m.slim, m.trio = (b.format or 0) ~= 0, (b.format or 0) > 1
    m.shy = e ~= nil and e.move ~= nil and t >= 0 and t < part("Timing").impact(e, b.p.noScene)
    fill(m, b, mon)
    m.dim = b.format == 3 and part("Gauge").row(b, mon) ~= 1
    m.caught = not mine and b.kind == "wild" and b:owned(mon.id) and marked(b)
    on[id] = true
  end
  -- (the game's Bag or party up: nothing of ours, but under a window of ours that stands for it)
  local function behind(b) return b.script ~= nil and not ASKS[b.mode] and b.mode ~= "message" and not (deps.covered and deps.covered(b)) end
  local function ballsOf(r, list)
    for i = 1, 6 do
      local mon = list and list[i]
      r.balls[i] = not mon and "empty" or mon.hp <= 0 and not mon.egg and "faint" or mon.status and "status" or "ok"
    end
  end
  local function readBoxes(b)
    for i = 0, LAST do on[i] = false end
    bars[1].on, bars[2].on = false, false
    if behind(b) then return end
    local e, t = b.effect, b.elapsed
    if e and b.trainer and b.mode == "message" then
      -- (the parties' Balls: theirs at the challenge, ours as we send out our own)
      local ch = part("Motion").challenge
      local age = e.kind == "challenge" and t - ch or e.kind == "enter" and e.target == b.foe and not e.replacement and t < 0 and 1 or -1
      if age >= 0 then
        bars[2].on, bars[2].ox = true, -max(0, 78 - 78 * min(1, age * 4))
        ballsOf(bars[2], b.foes)
      end
      if e.firstThrow and t >= 0 and t < 166 / 60 then
        bars[1].on, bars[1].ox = true, max(0, 78 - 78 * min(1, t * 4))
        ballsOf(bars[1], b.p.party)
      end
    end
    if not sawHud then return end
    if (b.format or 0) == 0 then
      put(b, 1, b.foe)
      put(b, 0, b.hero)
      return
    end
    local row = part("Gauge").row
    for i = 1, #(b.enemies or {}) do put(b, 2 * row(b, b.enemies[i]) + 1, b.enemies[i]) end
    for i = 1, #(b.allies or {}) do put(b, 2 * row(b, b.allies[i]), b.allies[i]) end
  end

  -- ------- the species met before, for the Limited match-ups (src/gb/battleui.lua's, by their numbers)
  local met, metNow, metOf = nil, {}, nil
  local function meet(b)
    if metOf == b then return end
    metOf = b
    if next(metNow) and deps.save then
      local store = call(deps.save.get, deps.save, "met")
      if type(store) == "table" then
        for sp in pairs(metNow) do store[sp] = true end
        call(deps.save.set, deps.save, "met", store)
      end
    end
    metNow, met = {}, nil
    if not b then return end
    met = deps.save and call(deps.save.get, deps.save, "met") or nil
    if type(met) ~= "table" then
      met = {}
      for sp, yes in pairs(type(b.p.seen) == "table" and b.p.seen or {}) do
        local mine = false
        for _, f in ipairs(b.foes or { b.foe }) do if tostring(f.id) == tostring(sp) then mine = true end end
        if yes and not mine then met[tostring(sp)] = true end
      end
      if deps.save then call(deps.save.set, deps.save, "met", met) end
    end
  end
  local function known(b, sp, eff)
    if eff ~= "limited" then return true end
    sp = tostring(sp)
    return met ~= nil and met[sp] == true or type(b.p.caught) == "table" and b.p.caught[sp] and true or false
  end

  -- ------- the commands, the moves
  local ask = { sel = 1, labels = { "", "", "", "" }, ask = {}, askSize = 8.4, moves = {}, n = 0, party = nil, dead = {}, extras = { "", "" }, nExtras = 0,
                gim = { n = 0 }, gimWord = "", gimLines = {}, targets = {}, cols = 2 }
  for i = 1, 4 do ask.moves[i] = { name = "", pp = "", type = 0 } end
  for i = 1, 6 do ask.targets[i] = {} end
  local pips = {}
  local LABEL = { "touch.fight", "touch.bag", "touch.pokemon", "touch.run" }
  local labelKey = {}
  local function commands(b)
    local code = T.code and T.code() or "en"
    if labelKey.code == code and labelKey.back == b.canBack then return end
    labelKey.code, labelKey.back = code, b.canBack
    for i = 1, 4 do ask.labels[i] = shout(T(i == 4 and b.canBack and "hint.back" or LABEL[i])) end
  end
  local askText, askKey, askIn = "", nil, nil
  local askRoom = nil
  local function askLay(wide)
    if askKey == askText and askIn == K.textScale() and askRoom == wide then return end
    askKey, askIn, askRoom = askText, K.textScale(), wide
    local s, size = tostring(askText or ""):gsub("%s+", " "), 8.4
    for _ = 1, 6 do
      local n, line = 0, ""
      for w in s:gmatch("%S+") do
        local more = line == "" and w or line .. " " .. w
        if line ~= "" and K.width(more, size) > wide then
          n = n + 1
          ask.ask[n], line = line, w
        else line = more end
      end
      n = n + 1
      ask.ask[n] = line
      for i = #ask.ask, n + 1, -1 do ask.ask[i] = nil end
      local far = 0
      for i = 1, n do far = max(far, K.width(ask.ask[i], size)) end
      if n <= 2 and far <= wide then break end
      size = size - 0.7
    end
    ask.askSize = size
  end
  -- how well a move does on one, of 4 2 1 0.5 0.25 0 | nil
  local function against(b, move, foe, eff, ty)
    if not foe or not move or (tonumber(move.power) or 0) <= 0 or not known(b, foe.id, eff) then return nil end
    local k = deps.weigh and tonumber(call(deps.weigh, b, ty and (ty > 9 and ty - 1 or ty) or move.kind, foe))
    -- (a power of one: its damage is its own, only whether it lands goes by the types)
    if k and move.power == 1 and k > 0 then k = 1 end
    return k
  end
  -- the power-up to pick beside the moves (WoobleDex's; ours stands for its button while we're up)
  local gimFor, gimCode = nil, nil
  local function readPower(b)
    local P, g = deps.power, ask.gim
    if not P then return end
    local kind = P.read(g, b.hero)
    local code = T.code and T.code() or "en"
    if kind and (gimFor ~= kind or gimCode ~= code) then
      gimFor, gimCode = kind, code
      ask.gimWord = shout(T("touch.gim." .. kind))
      local a, b = ask.gimWord:match("^(%S+)[ -](.+)$")
      ask.gimLines[1], ask.gimLines[2] = a or ask.gimWord, b
    end
  end
  local sig = {}
  local function readMoves(b)
    local eff, code, mon = setting("eff") or "off", T.code and T.code() or "en", b.hero
    local same = sig.mon == mon and sig.eff == eff and sig.code == code and sig.n == #mon.moves
    for i = 1, 3 do
      local foe = b.enemies and b.enemies[i] or not b.enemies and i == 1 and b.foe or nil
      if sig[i + 10] ~= foe then same = false end
      sig[i + 10] = foe
    end
    for i = 1, 4 do
      local mv = mon.moves[i]
      if sig[i] ~= (mv and mv.pp) or sig[i + 5] ~= (mv and mv.id) then same = false end
      sig[i], sig[i + 5] = mv and mv.pp, mv and mv.id
    end
    -- (what a power-up picked makes of them ; while a move is aimed it stays as it was picked)
    if b.mode == "moves" and deps.power then
      for i = 1, 4 do
        local name, ty = deps.power.move(i, b, mon, mon.moves[i])
        if sig[i + 20] ~= name or sig[i + 30] ~= ty then same = false end
        sig[i + 20], sig[i + 30] = name, ty
      end
    end
    -- (what stops a move is told when they come up)
    if same and sig.turn == b.turn and b.elapsed > 0.05 then return end
    sig.mon, sig.eff, sig.code, sig.n, sig.turn = mon, eff, code, #mon.moves, b.turn
    ask.n = min(4, #mon.moves)
    for i = 1, ask.n do
      local mv, v = mon.moves[i], ask.moves[i]
      local move = b:move(mv.id)
      v.none, v.eff, v.effWord = false, nil, nil
      v.off = not call(b.canUse, b, mon, mv)
      v.over = sig[i + 30]
      v.name, v.type = sig[i + 20] or Gd.moveName(mv.id), v.over or Gd.typeId(move.kind)
      v.pp = "PP " .. (tonumber(mv.pp) or 0) .. "/" .. (tonumber(b.data:pp(mv)) or 0)
      -- (the game's 0 is a status move, 1 physical, 2 special ; over 100 it never misses)
      V.tell(v, not sig[i + 20] and ((tonumber(move.category) or 0) + 2) % 3 or nil, move.power, (tonumber(move.accuracy) or 0) <= 100 and move.accuracy or 0)
      if eff ~= "off" then
        -- (over all it may reach: only when it does the same on each)
        local first = true
        if not b.enemies then v.eff = against(b, move, b.foe, eff, v.over)
        else
          for _, foe in ipairs(part("Formation").targets(b, mon, move)) do
            if not b.used[foe] then
              local k = against(b, move, foe, eff, v.over)
              if first then v.eff, first = k, false elseif k ~= v.eff then v.eff = nil end
            end
          end
        end
        v.effWord = eff == "detailed" and EFFWORD[v.eff] or nil
      end
    end
  end
  -- whom a move is for, everyone who's there as they stand, theirs above (a rotation battle's: the one in front alone):
  -- made anew with each move aimed, and a few times a second
  local aimOf, aimAt = nil, -10
  local function readAims(b)
    local t = now()
    if aimOf ~= b.picks or t - aimAt >= 0.2 or t < aimAt then
      aimOf, aimAt = b.picks, t
      local F, eff, cols = part("Formation"), setting("eff") or "off", b.format == 2 and 3 or 2
      local mv = b.hero.moves[picked]
      local move = mv and b:move(mv.id)
      ask.cols, ask.whole = cols, b.whole and true or false
      for i = 1, 6 do
        local v = ask.targets[i]
        v.n, v.sp, v.mon, v.on, v.k, v.word, v.pick, v.foe = nil, nil, nil, false, nil, nil, nil, i <= cols
      end
      local function put(mon, pick)
        local x, y = F.panel(b, mon)
        local v = ask.targets[(y - 1) * cols + x]
        if not v or x > cols then return end
        v.n, v.sp, v.mon = b:label(mon), mon.id, mon
        if pick then
          v.on, v.pick = true, b.whole and 1 or pick
          v.k = eff ~= "off" and v.foe and move and not b.used[mon] and against(b, move, mon, eff, ask.moves[picked].over) or nil
          v.word = eff == "detailed" and EFFWORD[v.k] or nil
        end
      end
      if b.format ~= 3 then
        for _, mon in ipairs(b.enemies or {}) do if mon.hp > 0 then put(mon) end end
        for _, mon in ipairs(b.allies or {}) do if mon.hp > 0 then put(mon) end end
      end
      for i, mon in ipairs(b.picks) do put(mon, i) end
    end
    ask.sel = 1
    for i = 1, ask.cols * 2 do if ask.targets[i].pick == b.cursor then ask.sel = i break end end
  end
  -- (a triple battle's step to the middle ; a rotation battle's two behind, by name)
  local function readExtras(b)
    ask.nExtras = 0
    if b.canShift then ask.extras[1], ask.extras[2], ask.nExtras = shout(T("party.act.shift")), "", 1
    elseif b.canTurn then
      local left, right = b.allies[b.canTurn[2] or 0], b.allies[b.canTurn[3] or 0]
      ask.extras[1], ask.extras[2] = left and b:label(left) or "", right and b:label(right) or ""
      ask.nExtras = (left or right) and 2 or 0
    end
  end

  -- ------- what the game's foot would hold now
  local M = { infos = {}, nInfos = 0, choices = {}, nChoices = 0, base = 0, nShow = 0, sel = 0, cols = 1, shown = 0,
              enter = 1, rise = 1, fade = 1, pressK = 0, high = 42, foot = 2.8, wide = 236, text = EMPTY, yesno = false }
  local function aimed(b, id)
    if b.mode ~= "target" or not b.picks then return false end
    if not b.whole then return b.picks[b.cursor] == boxes[id].mon end
    for i = 1, #b.picks do if b.picks[i] == boxes[id].mon then return true end end
    return false
  end
  local function readPanel(b)
    panel, asking = nil, false
    M.nChoices, M.nShow, M.yesno = 0, 0, false
    if behind(b) then return end
    local e = b.effect
    if b.mode == "message" and e and (e.kind == "challenge" and b.elapsed < part("Motion").challenge or e.kind == "enter" and e.wild and b.elapsed < 78 / 60) then return end
    panel = "text"
    if b.mode == "commands" then
      -- (the game's first button only brings up its cursor: ours is there)
      b.showCursor = true
      panel, ask.sel, askText = "command", b.cursor, promptOf(b)
      commands(b)
      ask.dead[2] = b.facility and true or false
      for i = 1, 6 do
        local p = b.p.party[i]
        pips[i] = p and not p.egg and (p.hp <= 0 and "out" or p.status and "hurt" or "ok") or false
      end
      ask.party, ask.back = pips, nil
    elseif b.mode == "moves" then
      picked, b.showCursor = b.cursor, true
      panel, ask.sel = "moves", picked
      readPower(b)
      readMoves(b)
      readExtras(b)
      ask.back = deps.back and deps.back() or nil
    elseif b.mode == "target" and b.picks then
      panel = "target"
      readMoves(b)
      readAims(b)
      ask.back = deps.back and deps.back() or nil
    elseif b.mode == "ask" and b.picks then
      asking = true
      for i = 1, 2 do M.choices[i] = b.picks[i] and b.picks[i].label or "" end
      M.sel, M.nChoices, M.nShow, M.yesno = b.cursor == 1 and 1 or 2, 2, 2, true
    end
  end

  -- ------- the game's asking, answered for it
  local function away(b) return type(b) == "table" and deps.away ~= nil and deps.away() == true end
  function Bu.hide(what, nxt, b, ...)
    local yes = nxt(b, ...)
    -- (what was asked for is up on the Kanto Gear's screen: the battle alone here, Battle UI on or not)
    if what == "text" and away(b) then return false end
    if yes == false or type(b) ~= "table" or not ours(b) then return yes end
    passes = passes + 1
    seen = b
    if what == "hud" then sawHud = true else sawText = true end
    return false
  end
  local impl = {}
  -- (the parties' Balls: drawn whatever the hooks say)
  function impl.balls(o, c, b, ...) if seen == b and ours(b) or battleOf == b and Bu.isUp() and ours(b) then return end return o(c, b, ...) end
  local function pad()
    local p = deps.pad and deps.pad()
    return p and p.isUp() and p or nil
  end
  if deps.power then deps.power.hosting(function() return pad() ~= nil or Bu.isUp() end) end
  -- (its lower screen isn't there to be tapped: ours takes its own taps ; what's said goes on by one)
  function impl.tap(o, c, b, ...)
    if b.script and ASKS[b.mode] and (pad() or Bu.isUp() and b == battleOf and ours(b)) then return end
    return o(c, b, ...)
  end
  -- (its cursor goes about its own buttons: about ours instead)
  function impl.key(o, b, key, ...)
    -- (a move tapped is aimed in this same step: which one it was)
    if b.mode == "moves" and b.cursor <= 4 then picked = b.cursor end
    local touch = pad()
    if touch and touch.key(b, key) then return end
    if not (Bu.isUp() and b == battleOf and panel ~= nil and b.script and ASKS[b.mode]) then return o(b, key, ...) end
    if DIR[key] and (b.mode == "commands" or b.mode == "moves") then
      local at, n = b.cursor, b.mode == "commands" and 4 or #b.hero.moves
      local to = key == "left" and at % 2 == 0 and at - 1 or key == "right" and at % 2 == 1 and at + 1 or key == "up" and at - 2 or key == "down" and at + 2 or at
      if b.mode == "moves" and (b.canShift or b.canTurn) then
        -- (the keys at the board's right, one over the other)
        local up, low = b.canShift or b.canTurn[2], b.canTurn and b.canTurn[3]
        if at > 4 then to = key == "left" and min(n, at == 5 and 2 or 4) or key == "up" and up and 5 or key == "down" and low and 6 or at
        elseif key == "right" and (at % 2 == 0 or to > n) then to = (at > 2 and low or not up) and 6 or 5
        elseif to > n then to = at end
      elseif to > n then to = at end
      if to >= 1 and to ~= at then
        b.cursor = to
        if deps.se then deps.se("ui.move") end
      end
      return
    end
    local audio, cursor, mode = b.audio, b.cursor, b.mode
    local real, eff = audio and rawget(audio, "effect"), audio and audio.effect
    local asked = false
    if eff then
      audio.effect = function(self, id, ...)
        if id == 0x54d or id == 0x548 or id == 0x552 then asked = true return end
        return eff(self, id, ...)
      end
    end
    local ok, r = pcall(o, b, key, ...)
    if eff then audio.effect = real end
    if not ok then error(r, 0) end
    if asked and deps.se and not (touch and touch.pressing()) and not (DIR[key] and b.mode == mode and b.cursor == cursor) then
      deps.se(key == "b" and "ui.back" or DIR[key] and "ui.move" or "ui.confirm")
    end
    return r
  end
  -- the whole field while it asks, and under a window of ours
  function impl.view(o, v, b, time, screen, ...)
    if screen == nil and b.script and b.mode ~= "message" and (away(b) or ours(b) and (ASKS[b.mode] or deps.covered and deps.covered(b))) then
      return o(v, b, time, 1, ...)
    end
    local touch = pad()
    if touch then return touch.shows(o, v, b, time, screen, ...) end
    return o(v, b, time, screen, ...)
  end
  function impl.step(o, b, ...)
    if deps.power and b.mode == "moves" and (pad() or b == battleOf and Bu.isUp()) then deps.power.keyed(b) end
    return o(b, ...)
  end
  function Bu.wrap()
    local B, C, Vw = engine("src.core.game5.Battle"), part("Controls"), part("View")
    if not (B and B.press and C and C.trainerBalls and C.tap and Vw and Vw.draw) then return false end
    local slot = rawget(B, "__woobOsBattleUi")
    if not slot then
      slot = {}
      B.__woobOsBattleUi = slot
      local function around(cls, name, method)
        local inner = cls[name]
        cls[name] = function(...) return slot.impl[method](inner, ...) end
      end
      around(B, "press", "key")
      if B.update then around(B, "update", "step") end
      around(C, "trainerBalls", "balls")
      around(C, "tap", "tap")
      around(Vw, "draw", "view")
    end
    slot.impl = impl
    return true
  end

  -- ------- the frame
  local ROWS, FOOT, WIDE = 192, 144, 256
  local place = { x = 0, y = 0, s = 1, bottom = 192 }
  local function placeOf(vp)
    local w, h = tonumber(vp.width) or 0, tonumber(vp.height) or 0
    place.x, place.y = tonumber(vp.gameX) or 0, tonumber(vp.gameY) or 0
    place.s = (tonumber(vp.gameWidth) or w) / WIDE
    place.bottom = place.y + ROWS * place.s
    if w >= h then place.bottom = max(place.bottom, h) end
  end
  function Bu.placeOf(vp)
    placeOf(vp)
    return place
  end
  local function ageBox(m, t)
    if m.hitAt then
      local u = max(0, t - m.hitAt) / m.hitNow.life
      if u < 1 then m.hitNow.u, m.hit = u, m.hitNow else m.hitAt, m.hit = nil, nil end
    else m.hit = nil end
    if m.ghost then
      if m.ghost <= m.hp then m.ghost = nil
      elseif not m.hitAt and not (m.hitNow and m.hitNow.on and m.hitNow.early) then m.ghost = max(m.hp, m.ghost - m.max * min(0.1, max(0, t - m.at)) * 1.6) end
    end
    local u = m.healAt and max(0, t - m.healAt) / HEAL
    m.heal = u and u < 1 and u or nil
    if not m.heal then m.healAt = nil end
    u = m.levelAt and max(0, t - m.levelAt) / LEVEL
    m.level = u and u < 1 and u or nil
    if not m.level then m.levelAt = nil end
    m.at = t
  end
  local grow = { n = #GROW }
  for i = 1, #GROW do grow[i] = {} end
  local function readStats(b, e)
    for i = 1, #GROW do
      local r = grow[i]
      r.label, r.n, r.plus, r.c = T(GROW[i][2]), tonumber(e.values[GROW[i][1]]) or 0, e.page == 16, GROW[i][3]
    end
    local mon = e.target or e.mon or b.hero
    grow.lv = mon and tonumber(mon.level)
  end
  local function choose(b, key) call(b.press, b, key) end
  local function pressStep(b, t)
    M.pressId, M.pressK = nil, 0
    local p = press
    if not p then return end
    if not p.out then
      if p.inside then M.pressId, M.pressK = p.id, min(1, (t - p.at) / DOWN) end
      return
    end
    local stay = max(p.out, p.at + DOWN + HOLD)
    if t < stay then M.pressId, M.pressK = p.id, 1
    elseif t < stay + UP then M.pressId, M.pressK = p.id, 1 - (t - stay) / UP end
    if p.act and t >= p.at + DOWN then
      p.act = nil
      if p.id == "box" then choose(b, "a")
      elseif p.id == BALL then
        if p.menu == b.mode and deps.ball then deps.ball.press() end
      elseif p.id == GIMMICK or p.id == NEXT then
        if p.menu == "moves" and b.mode == "moves" and deps.power then
          local a = b.audio
          local real, eff = a and rawget(a, "effect"), a and a.effect
          if eff then a.effect = function() end end
          local did = p.id == GIMMICK and deps.power.press() or p.id == NEXT and deps.power.cycle()
          if eff then a.effect = real end
          if did and deps.se then deps.se(p.id == NEXT and "ui.option" or "ui.toggle") end
        end
      elseif p.menu == b.mode and b.script then
        if p.id == BACK_KEY then choose(b, "b")
        elseif b.mode == "target" then
          -- (a key, or the Pokemon's own box)
          local v = ask.targets[p.id]
          if v and v.pick then
            b.cursor = v.pick
            choose(b, "a")
          end
        else
          b.cursor = p.id
          choose(b, "a")
        end
      end
    end
    if t >= stay + UP then press = nil end
  end
  -- (the game's own fade, in and out of it)
  local function clearness()
    local S, g = maybe("src.core.game5.Scenes"), H.game()
    if not (S and S.brightness) then return 1 end
    local _, k = S.brightness(g)
    return 1 - max(0, min(1, tonumber(k) or 0))
  end

  local W = { width = 1e6, height = 1e6 }
  local PAGE, STATP = {}, {}
  local veil, veilAt, sizeW, sizeH = 0, 0, nil, nil
  local away, awayAt = 0, 0
  -- (a Ball flies up behind the foe's box: it clears while it passes)
  local function ballPast(b, t)
    local e = b.effect
    local over = e ~= nil and e.kind == "throw" and b.elapsed >= 0 and b.elapsed < 0.6
    local dt = max(0, min(0.1, t - awayAt))
    awayAt = t
    away = over and min(1, away + dt / 0.07) or max(0, away - dt / 0.18)
    return 1 - 0.88 * away
  end
  local function step(G, vp, b)
    local t = now()
    if sizeW and (sizeW ~= vp.width or sizeH ~= vp.height) then V.flush() end
    sizeW, sizeH = vp.width, vp.height
    placeOf(vp)
    V.numbers = setting("numbers") ~= false
    local past = ballPast(b, t)
    menuAt = b.mode ~= "message" and b.mode ~= "done"
    if menuAt then hits.n = 0 end
    readBoxes(b)
    if sawText then readPanel(b) else panel = nil end
    -- (its answers are on the touch panel: here only what's asked)
    if panel and pad() then panel, asking, M.nChoices, M.nShow, M.yesno = "text", false, 0, 0, false end
    -- (a cut-in over it all: ours go as it comes)
    local open = deps.power and deps.power.clear() or 1
    if open <= 0 then shownAt = t return true end
    local all = clearness() * open
    local clear, any, s = all, false, place.s
    -- the foot: the page's 240 across the picture
    local cut, ks = place.y + FOOT * s, s * WIDE / 240
    local tall = place.bottom - cut
    local L = PAGE
    L.w, L.ground, L.h, L.y, L.ask = 240, 0, tall / ks - 6, 0.8, 103
    if not panel then textAt = t end
    local come = min(1, (t - textAt) / 0.2)
    if panel and all > 0 then
      K.place(G, place.x, cut, ks, t)
      L.gx, L.gy, L.gw, L.gh = -place.x / ks, 0, (tonumber(vp.width) or 0) / ks, tall / ks
      local ty = b.format == 0 and boxes[1].nTypes > 0 and boxes[1].types[1]
      V.ground(ty and V.TYPE[ty] or V.TYPE[11], all * come, L)
    end
    for i = 1, 2 do
      local r = bars[i]
      if r.on then
        any = true
        r.x, r.y = r.foe and 85 or 240 - 93, r.foe and 18 or FOOT * 240 / WIDE - 8
        K.place(G, place.x, place.y, ks, t)
        V.bar(r, clear)
      end
    end
    -- the boxes, on a page of their own ; theirs down from the top left, ours up from the foot's right
    local rows, big = b.format == 1 and 2 or 3, K.panelScale(vp)
    for o = LAST, 0, -1 do
      local id = o
      local m = boxes[id]
      local size = V.sizeOf(m)
      local kb = (m.slim and 1 or 0.94) * big
      -- (one over the other, theirs and ours alike)
      local row, step2 = floor(id / 2), rows == 2 and 28 or 22
      m.dx = m.inAt and max(0, 160 - 24 * floor((t - m.inAt) * 60)) * (m.foe and -1 or 1) or 0
      if m.dx == 0 then m.inAt = nil end
      if m.foe then m.x, m.y = 5 + (m.dx or 0) / kb, (rows == 3 and 7 or 9) + row * step2
      else m.x, m.y = WIDE / kb - size[1] - 5 + (m.dx or 0) / kb, FOOT / kb - size[2] - (m.trio and 3 or 5) - (m.slim and (rows - 1 - row) * step2 or 0) end
      m.rect[1], m.rect[2] = place.x + m.x * s * kb, place.y + m.y * s * kb
      m.rect[3], m.rect[4] = size[1] * s * kb, size[2] * s * kb
      if on[id] then
        any = true
        K.place(G, place.x, place.y, s * kb, t)
        ageBox(m, t)
        local d = max(0, min(0.1, t - (m.shyAt or t))) / SHY
        m.shyAt = t
        m.vis = max(0, min(1, (m.vis or 1) + (m.shy and -d or d)))
        m.a = (m.foe and past or 1) * clear * m.vis * (m.dim and 0.6 or 1)
        m.aim = panel == "target" and aimed(b, id) or false
        if m.leftAt then V.forget(m) end
        if m.a > 0 then V.box(m, t) end
        m.up = true
      elseif m.up then
        if m.hp <= 0 or m.hitNow and m.hitNow.on and m.hitNow.to <= 0 or m.mon and m.mon.hp <= 0 then
          any = true
          m.a, m.hp, m.aim, m.vis = clear, 0, false, 1
          K.place(G, place.x, place.y, s * kb, t)
          if not V.leave(m, t) then m.up = false end
        else m.up = false end
      end
    end
    if panel and all > 0 then
      any = true
      if panel ~= openKey then openKey, openAt = panel, t end
      V.clear()
      pressStep(b, t)
      K.place(G, place.x, cut, ks, t)
      local dt = max(0, min(0.1, t - veilAt))
      veilAt = t
      veil = asking and min(1, veil + dt / 0.22) or max(0, veil - dt / 0.16)
      if veil > 0 then
        K.themeHold(true)
        K.vignette(K.R(-place.x / ks, -cut / ks, (tonumber(vp.width) or 0) / ks, (tonumber(vp.height) or 0) / ks), 1.25 * veil * veil * (3 - 2 * veil) * all)
        K.themeHold(false)
      end
      if panel == "text" then
        W.gameX, W.gameY, W.gameWidth, W.gameHeight, W.scale = place.x, 0, WIDE * s, place.bottom, ks
        M.wide, M.high = 236, tall / ks - 6
        M.text, M.shown, M.arrow = text(b)
        if not asking then askAt = t end
        M.rise, M.fade, M.enter = max(0, min(1, (t - askAt) / 0.3)), all, come
        D.draw(G, W, nil, M, t)
      else
        ask.L, ask.kind, ask.a, ask.enter = L, panel, all, max(0, min(1, (t - openAt) / ENTER))
        ask.pressId, ask.pressK = M.pressId, M.pressK
        ask.ball = panel == "command" and deps.ball and deps.ball.offer() or nil
        if panel == "command" then askLay(L.ask - 19 - (ask.ball and V.BALL_ROOM or 0)) end
        V.menu(ask, t)
      end
      local e = b.effect
      if b.mode == "message" and e and e.kind == "stats" and e.values then
        readStats(b, e)
        K.place(G, place.x, place.y, ks, t)
        STATP.w = 240
        V.stats(grow, STATP, t)
      end
    else openKey, veil = nil, 0 end
    if any then shownAt = t end
    return any
  end

  function Bu.frame(G, vp)
    passes = 0
    local b = seen
    if b and not ours(b) then b = nil end
    if not b then
      seen, sawHud, sawText = nil, false, false
      local g = H.game()
      if battleOf and not (g and g.battle == battleOf) then
        battleOf, press, said = nil, nil, nil
        meet(nil)
      end
      return false
    end
    if b ~= battleOf then
      battleOf, hits.n, press, said, askKey, labelKey.code, picked = b, 0, nil, nil, nil, nil, 1
      for i = 0, LAST do
        V.forget(boxes[i])
        boxes[i].mon, boxes[i].up, boxes[i].vis, boxes[i].inAt = nil, false, 1, nil
      end
      meet(b)
    end
    local ok, got = pcall(step, G, vp, b)
    seen, sawHud, sawText = nil, false, false
    if not ok then
      failed = true
      log("the game's own battle boxes are back: %s", tostring(got))
      return false
    end
    for i = 1, LAST, 2 do if boxes[i].mon then metNow[tostring(boxes[i].mon.id)] = true end end
    return got
  end
  local PEEK = { ask = ask }
  function Bu.peek(b)
    -- (what this frame drew stays as it was: a key is answered by it)
    local p, a, n, s, y = panel, asking, M.nChoices, M.nShow, M.yesno
    readPanel(b)
    PEEK.panel, PEEK.asking, PEEK.choices, PEEK.nChoices = panel, asking, M.choices, M.nChoices
    PEEK.waits = panel == "text" and select(3, text(b)) or false
    panel, asking, M.nChoices, M.nShow, M.yesno = p, a, n, s, y
    return PEEK
  end
  function Bu.follow(b)
    if b and not b.script then b = nil end
    meet(b)
    for _, f in ipairs(b and (b.enemies or { b.foe }) or {}) do metNow[tostring(f.id)] = true end
  end
  function Bu.rest() passes, seen, sawHud, sawText = 0, nil, false, false end
  function Bu.menuUp() return Bu.isUp() and panel ~= nil and (panel ~= "text" or M.nChoices > 0) end
  function Bu.isUp() return not failed and now() - shownAt < FRESH end
  function Bu.taking() return false end

  function Bu.on(name, ev)
    if name ~= "battle.damage_dealt" or type(ev) ~= "table" or not deps.on() then return end
    local n = floor(tonumber(ev.damage) or 0)
    if n <= 0 or type(ev.target) ~= "table" then return end
    if hits.n >= 24 then hits.n = 0 end
    hits.n = hits.n + 1
    local e = hits[hits.n]
    if not e then e = {} hits[hits.n] = e end
    e.mon, e.n, e.used, e.crit, e.eff = ev.target.native or ev.target, n, false, ev.crit == true, tonumber(ev.typeMult)
    e.type = type(ev.move) == "table" and tonumber((ev.move.native or ev.move).kind) and Gd.typeId((ev.move.native or ev.move).kind) or nil
  end

  -- ------- by touch: a command, a move, an answer, whom a move is for ; the box goes on
  function Bu.pointer(ev)
    -- (a cut-in over it all: a tap is its own)
    if type(ev) ~= "table" or deps.power and deps.power.scene() then return nil end
    local x, y = tonumber(ev.gameX) or tonumber(ev.x) or 0, tonumber(ev.gameY) or tonumber(ev.y) or 0
    local b = battleOf
    local function at()
      if not (b and Bu.isUp() and panel) then return nil end
      if panel == "text" then return D.hitAt(x, y) end
      if b.mode == "target" then
        for id = 0, LAST do
          local r = boxes[id].rect
          if on[id] and x >= r[1] and y >= r[2] and x < r[1] + r[3] and y < r[2] + r[4] then
            for i = 1, 6 do if ask.targets[i].mon == boxes[id].mon then return i end end
            return 0
          end
        end
      end
      return V.hitAt(x, y)
    end
    if ev.phase == "pressed" then
      local id = at()
      if not id then return nil end
      if press and not press.out then return true end
      if id == "box" and M.nChoices > 0 then return true end
      press = { ptr = ev.id, id = id, at = now(), inside = true, menu = b.mode }
      if id ~= "box" and deps.haptic then deps.haptic("select") end
      return true
    end
    local p = press
    if not p or p.out or p.ptr ~= ev.id then return nil end
    if ev.phase == "moved" then p.inside = at() == p.id
    elseif ev.phase == "released" then if at() == p.id then p.out, p.act = now(), true else press = nil end
    elseif ev.phase == "cancelled" then press = nil end
    return true
  end

  function Bu.state()
    return { up = Bu.isUp(), failed = failed, passes = passes, panel = panel, ask = ask, m = M, boxes = boxes, on = on, bars = bars,
             hits = hits, press = press, place = place, grow = grow, asking = asking, deps = deps }
  end
  return Bu
end
