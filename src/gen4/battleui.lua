-- The battle UI (src/battleui.lua: what it is, and its rule -- only the drawing is ours) on HeartGold / SoulSilver, drawn by
-- the same page as every other game's (src/apps/battleui_view.lua).
--
--   Bu = BattleUi(H, Gd, deps)   H the host (src/gen4/host.lua) ; deps: K, T, view (V) ; on() ; now() ; se(part) ;
--     haptic(kind) ; log(fmt, ...) ; eff() -> "detailed" | "limited" | "off" ; numbers() ; save (mod.save: the species met) ;
--     text(bank, id) -> the cart's words ; covered(battle) -> a window of ours stands for the panel that's up ; away() -> it's on
--     the Kanto Gear's screen ; back() -> the word for a Back key, nil with a controller or a keyboard (src/touchkeep.lua)
--     pad() -> the touch panel (src/gen4/battlepad.lua) | nil: what it asks isn't asked here too
--   Bu.peek(battle) what the game asks, for that panel, the option on or not ; Bu.follow(battle | nil) the species met
--   Bu.wrap() ; Bu.hide(what, next, battle) the hooks battle.status_hud_visible ("hud") / battle.bottom_ui_visible ("text")
--   Bu.frame(G, vp) -> true while it draws ; Bu.on(name, ev) ; Bu.pointer(ev) ; Bu.isUp() ; Bu.state()
--
-- The game has two screens and shows one: its field, or in its place the lower one with the commands. Told by the two hooks
-- that its boxes and its foot are hidden, it draws the field alone all the time -- so ours, over it, leave the Pokemon in
-- sight while you choose. What's in the boxes is read as the game's own drawing reads it (battle/View.lua), a hit from its
-- timeline (battle.anim.bars), which says beforehand when each bar will move.
-- The game's own: with both of its screens shown, in a link battle, a recording, a lesson (its hooks never ask there).

local max, min, floor = math.max, math.min, math.floor
local PASSES = 24                 -- (asked twice a frame: so many with none of our frames, and it's the game's again)
local BALL = 14
local BACK_KEY = 9
local GIMMICK, NEXT = 11, 12   -- (the power-up's keys, as the touch panel numbers them)
local FRESH = 0.5
local HEAL, LEVEL, ENTER = 0.85, 1.1, 0.30
local LOST = 5
local DOWN, HOLD, UP = 0.05, 0.08, 0.10
local STILL = 0.18
local OPENS = 82                 -- (the entrance's tick its message box comes at, a moment before)
local FLICKER = 16                -- (its ticks between a hit's sound and the bar: Animation.lua's flicker)
local COND = { sleep = 1, poison = 2, burn = 3, freeze = 4, paralyze = 5, toxic = 6 }
local WORD = { "slp", "psn", "brn", "frz", "par", "psn" }
local FX = { [0] = "star", "star", "ring", "ring", "shards", "shards", "leaf", "ring", "shards", "star", "fire", "water", "leaf",
             "electric", "ring", "shards", "star", "star", "ring" }
local BY_COND = { [2] = 3, [6] = 3, [3] = 10 }
local STATS = { { "attack", "ATK" }, { "defense", "DEF" }, { "specialAttack", "SPA" }, { "specialDefense", "SPD" }, { "speed", "SPE" },
                { "accuracy", "ACC" }, { "evasion", "EVA" } }
local GROW = { { "maxHp", "dex.stat.hp", "hp" }, { "attack", "dex.stat.atk", "atk" }, { "defense", "dex.stat.def", "def" },
               { "specialAttack", "dex.stat.spa", "spa" }, { "specialDefense", "dex.stat.spd", "spd" }, { "speed", "dex.stat.spe", "spe" } }
local PALE = { 255, 250, 224 }
local EFFWORD = { [4] = "4×", [2] = "2×", [0.5] = "0.5×", [0.25] = "0.25×", [0] = "0×" }
local BALLS = { [0] = "ok", "status", "faint", "empty" }
-- our keys, two by two, as the game's cursor numbers them (FIGHT, BAG, RUN, POKéMON ; the Safari Zone's BALL, BAIT, RUN,
-- MUD): the same both ways
local MAP = { 1, 2, 4, 3 }
local CMD, SAFARI = { 924, 925, 926, 927 }, { 931, 932, 933, 927 }
local CONTEST = { [2] = { "ball" } }
local DIR = { w = "up", a = "left", s = "down", d = "right", up = "up", down = "down", left = "left", right = "right" }
local BACK = { x = true, escape = true, backspace = true }
-- a target's place: whose side, which slot
local SEAT = { { 1, 1 }, { 2, 1 }, { 1, 2 }, { 2, 2 } }
-- whom to aim at, a key each, theirs above, as they stand: its place ; its box ; a place's key
local PLACE, BOX, KEY = { 4, 2, 1, 3 }, { 3, 1, 0, 2 }, { 3, 2, 4, 1 }
local WHOLE = { [1] = true, [2] = true, [3] = true, [5] = true, [7] = true }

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
    local m = parts[name] or engine("src.core.game4.battle." .. name)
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
  local press, panel, asking = nil, nil, false

  -- ------- may it be ours
  local function clearOf(g)
    local list = g.stack and g.stack.states
    for i = 1, type(list) == "table" and #list or 0 do if not H.mine(list[i]) then return false end end
    return true
  end
  local function ours(b)
    if failed or passes > PASSES or not b or not setting("on") then return false end
    local g = H.game()
    return g ~= nil and g.battle == b and not g.dualScreen and not b.transition and clearOf(g)
  end

  -- ------- words
  local function shout(s) return K.upper and K.upper(s) or s:upper() end
  local EMPTY = { lines = { { n = 0, runs = {} } }, n = 0 }
  EMPTY.book = { EMPTY }
  -- a message as the game breaks it (216 across, in its own letters): a line's end is a letter of it too, as in the count
  -- of what's been typed
  local said, page = nil, EMPTY
  local function pageOf(b, s)
    if s == said then return page end
    said = s
    if type(s) ~= "string" or s == "" then page = EMPTY return page end
    local font = b.fieldFont or b.hud and b.hud.font
    local lines = font and call(font.wrap, font, s, 216)
    if type(lines) ~= "table" or not lines[1] then
      lines = {}
      for l in (s .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = l end
    end
    page = { lines = {}, n = 0 }
    for i = 1, #lines do
      local run, all = { n = 0, cum = {} }, ""
      for c in tostring(lines[i]):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        all = all .. (c == "$" and "₽" or c)
        run.n = run.n + 1
        run.cum[run.n] = all
      end
      page.lines[i] = { n = run.n, runs = run.n > 0 and { run } or {} }
    end
    page.book = { page }
    return page
  end
  -- -> the page, letters shown, whether it waits
  local function text(b)
    local refused = b.blockedNotice and b.blockedNotice.text or b.emptyPP and deps.text(197, 823)
    if refused then return pageOf(b, refused), 1e6, false end
    if b.anim and b.anim.kind == "entrance" then return EMPTY, 0, false end
    local p = b.printer
    if not p or p.done then return pageOf(b, b.message), 1e6, not b.anim and (b.levelWindow ~= nil or b.phase == "action") end
    -- (the game keeps its question there a moment longer; it had its answer from our keys)
    if p.previous and p.elapsed < -5 then return EMPTY, 0, false end
    return pageOf(b, b.message), p.elapsed < 0 and 0 or p.visible or 0, false
  end

  -- ------- a box, read as the game would have drawn it
  local function make(id)
    local m = { id = id, foe = id % 2 == 1, types = {}, nTypes = 0, chips = {}, nChips = 0, hp = 0, max = 1, a = 1, at = -10, moved = -10, stages = {},
                x = 0, y = 0, rect = { 0, 0, 0, 0 } }
    for i = 1, #STATS do m.chips[i] = { text = "", up = true } end
    return m
  end
  -- (0 and 2 ours, 1 and 3 theirs)
  local boxes = { [0] = make(0), [1] = make(1), [2] = make(2), [3] = make(3) }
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
  local function takeHit(m, from, to, early)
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
    ty = ty or BY_COND[m.cond or 0]
    h.fx, h.c1, h.c2 = FX[ty or 0] or "star", V.TYPE[ty or 0] or V.TYPE[0], PALE
    h.n, h.crit, h.from, h.to, h.on, h.early, h.at, h.eff = n, crit, from, to, true, early or false, now(), eff
    V.weigh(h, m.max or from, eff, ty, not eff and BY_COND[m.cond or 0] ~= nil)
    h.word = eff and (eff >= 20 and T("touch.super") or eff > 0 and eff < 10 and T("touch.weak")) or nil
    m.hitAt, m.healAt = now(), nil
    if m.ghost == nil or m.ghost < from then m.ghost = from end
  end
  -- the bar the timeline has for it now or next, and whether the hit's flash comes before it
  local took = setmetatable({}, { __mode = "k" })
  local function barOf(b, mon)
    local a = b.anim
    local bar = a and a.bars and a.bars[mon]
    while bar and bar.earlier and a.frame < bar.at - FLICKER do bar = bar.earlier end
    if not bar then return nil end
    local flash = false
    for i = 1, a.flickers and #a.flickers or 0 do if a.flickers[i] == bar.at - FLICKER then flash = true end end
    return bar, flash and a.frame >= bar.at - FLICKER
  end
  local function named(mon)
    local nick = mon.nickname
    if nick and nick ~= "" then return nick end
    local orig = mon.volatile and mon.volatile.original
    return Gd.speciesName(orig and orig.species or mon.species)
  end
  local function typeIn(m, ty)
    if ty and ty ~= 9 and ty >= 0 and not (m.nTypes == 1 and m.types[1] == ty) then
      m.nTypes = m.nTypes + 1
      m.types[m.nTypes] = ty
    end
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
  -- (mon who's there ; shown whose name, level and HP the box has: while EXP is counted, as it was a level ago)
  local function fill(m, b, mon, shown, exp)
    local t, A, W = now(), part("Animation"), part("Widgets")
    -- (a level up makes it anew: the same one all the same)
    local fresh = m.mon ~= mon and not (m.mon and mon.pid ~= nil and m.pid == mon.pid)
    if fresh then
      V.forget(m)
      if m.hitNow then m.hitNow.on = false end
      m.hit, m.heal, m.level, m.hitAt, m.healAt, m.levelAt, m.lvWas, m.ghost, m.hpWas = nil, nil, nil, nil, nil, nil, nil, nil, nil
    end
    m.mon, m.pid, m.balls = mon, mon.pid, nil
    if fresh or m.nick ~= mon.nickname or m.sp ~= mon.species then
      m.nick, m.sp, m.name = mon.nickname, mon.species, named(mon)
      local sex = call(W.gender, mon)
      m.sex = sex == 0 and "m" or sex == 1 and "f" or nil
    end
    local top = max(1, tonumber(shown.maxHp) or 1)
    if m.max ~= top then m.hpWas = nil end
    m.max = top
    local hp = max(0, tonumber((A.hp(b, shown))) or 0)
    local bar, flashed = barOf(b, mon)
    -- (the hit lands as the Pokemon flashes, with its sound; the game's bar follows once it's done blinking)
    if bar and flashed and not took[bar] and bar.after < bar.before then
      took[bar] = true
      takeHit(m, bar.before, bar.after, true)
      m.hpWas = hp
    end
    if m.hpWas and hp < m.hpWas then
      local h = m.hitNow
      if h and h.on and h.early then
      elseif m.way ~= -1 or t - m.moved > STILL then takeHit(m, m.hpWas, bar and min(hp, bar.after) or hp) end
      m.way, m.moved = -1, t
    elseif m.hpWas and hp > m.hpWas then
      if m.way ~= 1 or t - m.moved > STILL then
        m.healAt, m.hitAt = t, nil
        V.mend(m, max(hp, bar and bar.after or hp) - m.hpWas)
      end
      m.way, m.moved = 1, t
    end
    m.hpWas, m.hp = hp, hp
    local h = m.hitNow
    if h and h.on then
      if hp > h.from or hp <= h.to or h.early and t - h.at > LOST and hp == h.from then h.on = false
      elseif h.early then
        m.hp = h.from + (h.to - h.from) * V.fallen(h, (t - h.at) / h.fall)
        if m.ghost then m.ghost = min(m.ghost, hp) end
      else m.hp = h.from + (h.to - h.from) * V.fallen(h, (h.from - hp) / (h.from - h.to)) end
    end
    local lv = tonumber(shown.level)
    if lv and m.lvWas and lv > m.lvWas then m.levelAt = t end
    m.lvWas = lv
    local L = maybe("src.ui.LevelDisplay")
    if L and L.visible and call(L.visible, mon, m.foe and "battle.enemy" or "battle.player", b.game) == false then lv = nil end
    m.lv = lv
    m.exp = nil
    if exp and not m.foe then
      local base = lv and lv < 100 and shown.growth and shown.growth.u32(4 * lv)
      m.exp = base and max(0, (exp - base) / max(1, shown.growth.u32(4 * (lv + 1)) - base)) or 0
    end
    m.cond = COND[A.status(b, mon) or 0]
    V.watch(m, mon, b, t)
    local code = T.code and T.code() or "en"
    if m.wordOf ~= m.cond or m.wordIn ~= code then m.wordOf, m.wordIn, m.condWord = m.cond, code, m.cond and T("sum.status." .. WORD[m.cond]) or nil end
    m.nTypes = 0
    typeIn(m, mon.primary)
    typeIn(m, mon.secondary)
    becomes(m, mon, fresh, t)
    -- (a change is said as the game says it, not when it's worked out: read while it waits for a command)
    if fresh or menuAt then for i = 1, #STATS do m.stages[i] = tonumber(mon.stages and mon.stages[STATS[i][1]]) or 0 end end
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
  -- which boxes the game would show, and how far out of the picture each still is (its pixels): View.lua's field()
  local on = {}
  local function inset(age) return max(0, 160 - 24 * floor(age + 2 + 1e-6)) end
  local function away(b, mon)
    local a = b.anim
    local kind = a and a.kind
    local p = a and a.parts and part("Opening").part(b, mon) or nil
    if p and p.hpAt then return inset(a.frame - p.delay - p.hpAt) end
    if kind == "send" and a.mon == mon and a.hpAt then return inset(a.frame - a.hpAt) end
    if kind == "entrance" and a.hpAt and mon == b.foe and not b.double then return inset(a.frame - a.hpAt) end
    if b.called and b.called[mon] then return 160 end
    p = p or a
    local since = p and p.kind == "recall" and p.mon == mon and p.hpOut
    return since and 24 * max(0, floor(a.frame + 1e-6) - since) or 0
  end
  local function put(b, id, mon)
    -- (one that fainted breaks up where it is: it never slides out)
    if not mon or b.fell and b.fell[mon] or part("Animation").fallen(b, mon) then return end
    local m, dx = boxes[id], away(b, mon)
    if dx >= 120 then return end
    m.slim = b.double and true or false
    local shown, exp = mon, nil
    if mon == b.ally and not b.double then shown, exp = part("Animation").expStatus(b) end
    fill(m, b, mon, shown, exp)
    m.dx = m.foe and -dx or dx
    m.caught = mon == b.foe and b.familiar and marked(b)
    on[id] = true
  end
  -- (the game's panel up: nothing of ours, but under a window of ours that stands for it)
  local function behind(b) return b.panel ~= nil and not (deps.covered and deps.covered(b)) end
  local function readBoxes(b)
    for i = 0, 3 do on[i] = false end
    bars[1].on, bars[2].on = false, false
    if behind(b) or b.nicknaming then return end
    local G = part("Gauge")
    for side = 1, 2 do
      local g = b.gauges and b.gauges[side]
      if g and b.time >= g.at then
        local r = bars[side]
        r.on, r.alpha = true, G.alpha(b, side)
        r.ox = (side == 1 and 1 or -1) * max(0, 78 - 78 * min(1, (b.time - g.at) * 4))
        for i = 1, 6 do r.balls[i] = BALLS[g.states[i]] or "empty" end
      end
    end
    local show = b.anim and b.anim.shows and part("Animation").show(b)
    if not sawHud or show and show.hideBoxes then return end
    local pose = b.playerPose
    if not b.trainerPose then
      if b.double then for s = 1, 2 do put(b, s * 2 - 1, b.foes[s]) end else put(b, 1, b.foe) end
    end
    if b.safari then
      local Z = maybe("src.core.game4.safari.Zone")
      if b.safari.boxAt then
        local m = boxes[0]
        if not m.balls then m.name = Gd.title(Gd.clean(deps.text(197, 950) or "")) end
        m.balls = max(0, tonumber(Z and call(Z.balls, b.player)) or 0)
        m.lv, m.sex, m.cond, m.mon, m.pid, m.hpWas, m.exp, m.slim, m.hp, m.max = nil, nil, nil, nil, nil, nil, nil, false, 1, 1
        m.mark, m.wear = nil, nil
        m.nTypes, m.nChips, m.hit, m.heal, m.level, m.hitAt, m.healAt, m.levelAt = 0, 0, nil, nil, nil, nil, nil, nil
        m.dx = b.animated and inset((b.time - b.safari.boxAt) * 30 - 1) or 0
        on[0] = m.dx < 120
      end
    elseif not pose or pose.throw then
      if b.double then for s = 1, 2 do put(b, s * 2 - 2, b.allies[s]) end else put(b, 0, b.ally) end
    end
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
      for sp, yes in pairs(type(b.player.seen) == "table" and b.player.seen or {}) do
        local mine = false
        for _, f in ipairs(b.foes or { b.foe }) do if tostring(f.species) == tostring(sp) then mine = true end end
        if yes and not mine then met[tostring(sp)] = true end
      end
      if deps.save then call(deps.save.set, deps.save, "met", met) end
    end
  end
  local function known(b, sp, eff)
    if eff ~= "limited" then return true end
    sp = tostring(sp)
    return met ~= nil and met[sp] == true or type(b.player.caught) == "table" and b.player.caught[sp] and true or false
  end

  -- ------- the commands, the moves
  local ask = { sel = 1, labels = { "", "", "", "" }, ask = {}, askSize = 8.4, moves = {}, n = 0, party = nil, gim = { n = 0 }, gimWord = "", gimLines = {}, targets = {} }
  for i = 1, 4 do ask.moves[i], ask.targets[i] = { name = "", pp = "", type = 0 }, { place = PLACE[i], box = BOX[i], foe = i <= 2 } end
  local pips, pipsAt, pipsOf = {}, nil, nil
  local function label(id) return Gd.clean(deps.text(197, id) or "") end
  local labelKey = {}
  local function commands(b)
    local run = b.double and b.commandSlot == 2 and b.allies[1] and b.allies[1].hp > 0 and 929 or 927
    local balls = b.contest and b.player.contest and tonumber(b.player.contest.balls) or false
    local game = Gd.cart()
    if labelKey.run == run and labelKey.balls == balls and labelKey.kind == b.safari and labelKey.cart == game then return end
    labelKey.run, labelKey.balls, labelKey.kind, labelKey.cart = run, balls, b.safari, game
    for i = 1, 4 do
      local id = (b.safari and SAFARI or CMD)[i]
      if i == 4 then id = run elseif i == 2 and b.contest then id = 1270 end
      ask.labels[i] = shout(label(id) .. (i == 2 and balls and " ×" .. balls or ""))
    end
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
  local function monAt(b, place)
    local s = SEAT[place]
    if not s then return nil end
    local list = s[1] == 1 and b.allies or b.foes
    local mon = list and list[s[2]]
    return mon and mon.hp > 0 and mon or nil
  end
  -- how well a move does on one, of 4 2 1 0.5 0.25 0 | nil
  local function against(b, move, foe, eff, ty)
    if not foe or (tonumber(move.power) or 0) <= 0 or move.type < 0 or not known(b, foe.species, eff) then return nil end
    local k = tonumber(call(part("Rules").multiplier, ty or move.type, foe))
    -- (a power of one: its damage is its own, only whether it lands goes by the types)
    if k and move.power == 1 and k > 0 then k = 1 end
    return k
  end
  -- the power-up to pick beside the moves (WoobleDex's; ours stands for its button while we're up)
  local gimFor, gimCode = nil, nil
  local function readPower(b)
    local P, g = deps.power, ask.gim
    if not P then return end
    local kind = P.read(g, b.ally)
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
    local eff, code = setting("eff") or "off", T.code and T.code() or "en"
    local one, two = b.foe, nil
    if b.double then
      one, two = monAt(b, 2), monAt(b, 4)
      if not one then one, two = two, nil end
    end
    local same = sig.moves == b.moves and sig.ally == b.ally and sig.eff == eff and sig.code == code and sig.one == one and sig.two == two
      and sig.t1 == (one and one.primary) and sig.t2 == (one and one.secondary)
    for i = 1, 4 do
      local mv = b.moves[i]
      local pp = mv and mv.key and b.ally.pp[mv.key] or false
      if sig[i] ~= pp then same = false end
      sig[i] = pp
    end
    -- (what a power-up picked makes of them ; while a move is aimed it stays as it was picked)
    if b.menu == "moves" and deps.power then
      for i = 1, 4 do
        local name, ty = deps.power.move(i, b, b.ally, b.moves[i])
        if sig[i + 10] ~= name or sig[i + 20] ~= ty then same = false end
        sig[i + 10], sig[i + 20] = name, ty
      end
    end
    if same then return end
    sig.moves, sig.ally, sig.eff, sig.code, sig.one, sig.two = b.moves, b.ally, eff, code, one, two
    sig.t1, sig.t2 = one and one.primary, one and one.secondary
    ask.n = min(4, #b.moves)
    for i = 1, ask.n do
      local mv, v = b.moves[i], ask.moves[i]
      v.none, v.eff, v.effWord = false, nil, nil
      v.off = mv.key ~= nil and call(part("Rules").moveBlocked, b.ally, mv) and true or false
      v.over = sig[i + 20]
      v.name = sig[i + 10] or (mv.id and Gd.moveName(mv.id) or Gd.moveName(165))
      v.type = v.over or max(0, tonumber(mv.type) or 0)
      v.pp = mv.key and "PP " .. (tonumber(b.ally.pp[mv.key]) or 0) .. "/" .. (tonumber(mv.maxPP) or 0) or ""
      V.tell(v, not sig[i + 10] and tonumber(mv.category) or nil, mv.power, mv.accuracy)
      if eff ~= "off" then
        v.eff = against(b, mv, one, eff, v.over)
        if two and against(b, mv, two, eff, v.over) ~= v.eff then v.eff = nil end
        v.effWord = eff == "detailed" and EFFWORD[v.eff] or nil
      end
    end
  end

  -- whom a move is for: made anew with each one aimed, and a few times a second
  local can, aimOf, aimBy, aimAt = {}, nil, nil, -10
  local function readAims(b)
    local t, mv = now(), b.pendingMove
    ask.sel, ask.whole = KEY[b.cursor] or 1, WHOLE[b.aiming] == true
    if aimOf == mv and aimBy == b.ally and t - aimAt < 0.2 and t >= aimAt then return end
    aimOf, aimBy, aimAt = mv, b.ally, t
    local eff = setting("eff") or "off"
    for i = 1, 4 do can[i] = false end
    for _, place in ipairs(part("Targets").choices(b)) do can[place] = true end
    for i = 1, 4 do
      local v = ask.targets[i]
      local mon = monAt(b, v.place)
      v.on = can[v.place]
      v.n, v.sp = mon and Gd.monName(mon) or nil, mon and mon.species or nil
      v.k = eff ~= "off" and v.on and v.foe and mv and against(b, mv, mon, eff, (ask.moves[b.lastMove or 1] or mv).over) or nil
      v.word = eff == "detailed" and EFFWORD[v.k] or nil
    end
  end

  -- ------- what the game's foot would hold now
  local M = { infos = {}, nInfos = 0, choices = {}, nChoices = 0, base = 0, nShow = 0, sel = 0, cols = 1, shown = 0,
              enter = 1, rise = 1, fade = 1, pressK = 0, high = 42, foot = 2.8, wide = 236, text = EMPTY, yesno = false }
  local optOf = nil
  local function aimed(b, id)
    if b.menu ~= "target" then return false end
    local place = id % 2 == 1 and (id == 1 and 2 or 4) or id == 0 and 1 or 3
    if not WHOLE[b.aiming] then return b.cursor == place end
    if b.aims0 ~= b.aiming then
      b.aims0, b.aims1 = b.aiming, {}
      for _, p in ipairs(part("Targets").choices(b)) do b.aims1[p] = true end
    end
    return b.aims1[place] == true
  end
  local function readPanel(b)
    panel, asking = nil, false
    if behind(b) then return end
    if b.anim and b.anim.kind == "entrance" then
      -- (the game puts its box there, empty, once its black bars are off it)
      if b.anim.frame >= OPENS then panel = "text" end
      M.nChoices, M.nShow, M.yesno = 0, 0, false
      return
    end
    panel = "text"
    ask.safari, ask.pics = b.safari and true or false, b.contest and CONTEST or nil
    if b.phase == "choose" then
      -- (its field asks for a button before the commands come up: here they are)
      if b.menu == "field" and not b.asking and not b.tutorialMode and not (b.ally.volatile and b.ally.volatile.rolling) then
        b.menu, b.cursor = "command", 1
      end
      if b.menu == "options" and b.options then
        asking = true
        if optOf ~= b.options then
          optOf = b.options
          for i = 1, 2 do
            local s = call(part("Rules").message, b.cart, 197, b.options.first + i - 1, b.options.value, true) or deps.text(197, b.options.first + i - 1)
            M.choices[i] = Gd.clean(s)
          end
        end
        M.sel = b.cursor == 1 and 1 or 2
      elseif b.emptyPP or b.blockedNotice or b.asking then panel = "text"
      elseif b.menu == "command" then
        panel, ask.sel, askText = "command", MAP[b.cursor] or 1, b.message
        commands(b)
        ask.party = nil
        if b.safari then
        elseif pipsAt == b.chooseStart and pipsOf == b.ally then ask.party = pips
        else
          pipsAt, pipsOf = b.chooseStart, b.ally
          local n, list = 0, b.lineup and b:lineup(1)[1] or {}
          for i = 1, #list do
            local p = list[i]
            if not p.egg and n < 6 then
              n = n + 1
              pips[n] = (tonumber(p.hp) or 0) <= 0 and "out" or p.status and "hurt" or "ok"
            end
          end
          for i = n + 1, 6 do pips[i] = false end
          ask.party = pips
        end
      elseif b.menu == "moves" then
        panel, ask.sel = "moves", b.cursor
        readPower(b)
        readMoves(b)
      elseif b.menu == "target" then
        panel = "target"
        readMoves(b)
        readAims(b)
      end
    end
    M.nChoices = asking and 2 or 0
    M.nShow, M.yesno = M.nChoices, asking
    ask.back = (panel == "moves" or panel == "target") and deps.back and deps.back() or nil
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
  -- (a level's numbers and the parties' Balls: drawn whatever the hooks say)
  function impl.stats(o, w, b, ...) if seen == b and ours(b) then return end return o(w, b, ...) end
  function impl.balls(o, g, b, ...) if seen == b and ours(b) then return end return o(g, b, ...) end
  -- (its cursor goes about the lower screen's buttons: about ours instead, and never to its CANCEL, which B is)
  local function pad()
    local p = deps.pad and deps.pad()
    return p and p.isUp() and p or nil
  end
  if deps.power then deps.power.hosting(function() return pad() ~= nil or Bu.isUp() end) end
  function impl.key(o, b, key, ...)
    local touch = pad()
    if touch and touch.key(b, key) then return end
    if not (Bu.isUp() and b == battleOf and panel ~= nil and b.phase == "choose" and not b.panel) or b.anim then return o(b, key, ...) end
    local dir, moved = DIR[key], false
    if dir and not b.emptyPP and not b.blockedNotice and (b.menu == "command" or b.menu == "moves") then
      b.touch = false
      local at = b.menu == "command" and (MAP[b.cursor] or 1) or b.cursor
      local n = b.menu == "command" and 4 or #b.moves
      local to = dir == "left" and at % 2 == 0 and at - 1 or dir == "right" and at % 2 == 1 and at + 1
        or dir == "up" and at - 2 or dir == "down" and at + 2 or at
      if to >= 1 and to <= n and to ~= at then
        b.cursor = b.menu == "command" and MAP[to] or to
        if deps.se then deps.se("ui.move") end
      end
      return
    end
    -- (its two menu sounds, as ours: which one is told by the button)
    local audio, asked = b.audio, false
    local real = audio and rawget(audio, "effect")
    local eff = audio and audio.effect
    if eff then
      audio.effect = function(self, id, ...)
        if id == 1500 or id == 1501 then asked = true return end
        return eff(self, id, ...)
      end
    end
    local cursor, column, menu = b.cursor, b.column, b.menu
    local ok, r = pcall(o, b, key, ...)
    if eff then audio.effect = real end
    if not ok then error(r, 0) end
    if menu == "target" and b.menu == "target" and b.cursor == 5 then b.cursor, b.column, moved = cursor, column, true end
    if asked and not moved and deps.se and not (touch and touch.pressing()) then deps.se(BACK[key] and "ui.back" or dir and "ui.move" or "ui.confirm") end
    return r
  end
  -- (its lower screen isn't there to be tapped: a tap beside our keys chooses nothing)
  function impl.tap(o, b, ...)
    local touch = pad()
    if b.phase == "choose" and not b.panel and not b.anim and (touch and touch.menuUp() or not touch and b == battleOf and Bu.menuUp() and ours(b)) then return end
    return o(b, ...)
  end
  function impl.view(o, b, ...)
    local touch = pad()
    if touch and not b.panel then return touch.shows(o, b, ...) end
    if not (b.panel and deps.covered and deps.covered(b) and (away(b) or ours(b))) then return o(b, ...) end
    local p = b.panel
    b.panel = nil
    local ok, err = pcall(o, b, ...)
    b.panel = p
    if not ok then error(err, 0) end
  end
  function impl.step(o, b, ...)
    if deps.power and b.phase == "choose" and b.menu == "moves" and not b.panel and (pad() or b == battleOf and Bu.isUp()) then deps.power.keyed(b) end
    return o(b, ...)
  end
  function Bu.wrap()
    local B, L, G = part("Battle"), part("LevelWindow"), part("Gauge")
    local Vw = part("View")
    if not (B and B.keypressed and L and L.draw and G and G.draw and Vw and Vw.draw) then return false end
    local slot = rawget(B, "__woobOsBattleUi")
    if not slot then
      slot = {}
      B.__woobOsBattleUi = slot
      local function around(cls, name, method)
        local inner = cls[name]
        cls[name] = function(...) return slot.impl[method](inner, ...) end
      end
      around(B, "keypressed", "key")
      if B.mousepressed then around(B, "mousepressed", "tap") end
      if B.update then around(B, "update", "step") end
      around(L, "draw", "stats")
      around(G, "draw", "balls")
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
  local function readStats(w)
    for i = 1, #GROW do
      local r, was, is = grow[i], tonumber(w.old[GROW[i][1]]) or 0, tonumber(w.new[GROW[i][1]]) or 0
      r.label, r.n, r.plus, r.c = T(GROW[i][2]), w.totals and is or is - was, not w.totals, GROW[i][3]
    end
    grow.lv = tonumber(w.new.level)
  end
  local function choose(b, key) call(b.keypressed, b, key) end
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
      if p.id == "box" then choose(b, "z")
      elseif p.id == BALL then
        if p.menu == b.menu and deps.ball then deps.ball.press() end
      elseif p.id == GIMMICK or p.id == NEXT then
        if p.menu == "moves" and b.menu == "moves" and deps.power then
          local a = b.audio
          local real, eff = a and rawget(a, "effect"), a and a.effect
          if eff then a.effect = function() end end
          local did = p.id == GIMMICK and deps.power.press() or p.id == NEXT and deps.power.cycle()
          if eff then a.effect = real end
          if did and deps.se then deps.se(p.id == NEXT and "ui.option" or "ui.toggle") end
        end
      elseif p.menu == b.menu and b.phase == "choose" then
        if p.id == BACK_KEY then choose(b, "x")
        elseif b.menu == "target" then
          -- (a key, or the Pokemon's own box)
          local v = ask.targets[p.id]
          if v and v.on then
            b.cursor, b.column = v.place, p.id % 2 == 1 and 1 or 2
            choose(b, "z")
          end
        else
          b.cursor = b.menu == "command" and MAP[p.id] or p.id
          choose(b, "z")
        end
      end
    end
    if t >= stay + UP then press = nil end
  end
  local function whiter(b, since) return since and 1 - min(16, floor((b.time - since) * 30 + 1e-6)) / 16 or 1 end

  local W = { width = 1e6, height = 1e6 }
  local PAGE, STATP = {}, {}
  local veil, veilAt, sizeW, sizeH = 0, 0, nil, nil
  local away, awayAt = 0, 0
  -- (a Ball flies up behind the foe's box: it clears while it passes)
  local function ballPast(b, t)
    local a = b.anim
    local over = a ~= nil and a.kind == "throw" and a.frame < 24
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
    menuAt = b.phase == "choose"
    if menuAt then hits.n = 0 end
    readBoxes(b)
    if sawText then readPanel(b) else panel = nil end
    -- (its answers are on the touch panel: here only what's asked)
    if panel and pad() then panel, asking, M.nChoices, M.nShow, M.yesno = "text", false, 0, 0, false end
    -- (a cut-in over it all: ours go as it comes)
    local open = deps.power and deps.power.clear() or 1
    if open <= 0 then shownAt = t return true end
    local all = whiter(b, b.whiteAll) * open
    local clear, any, s = min(all, whiter(b, b.white)), false, place.s
    -- the foot: the page's 240 across the picture
    local cut, ks = place.y + FOOT * s, s * WIDE / 240
    local tall = place.bottom - cut
    local L = PAGE
    L.w, L.ground, L.h, L.y, L.ask = 240, 0, tall / ks - 6, 0.8, b.safari and 0 or 103
    if not panel then textAt = t end
    local come = min(1, (t - textAt) / 0.2)
    if panel and all > 0 then
      K.place(G, place.x, cut, ks, t)
      L.gx, L.gy, L.gw, L.gh = -place.x / ks, 0, (tonumber(vp.width) or 0) / ks, tall / ks
      local ty = not b.safari and boxes[1].nTypes > 0 and boxes[1].types[1]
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
    local big = K.panelScale(vp)
    for o = 3, 0, -1 do
      local id = o
      local m = boxes[id]
      local size = m.slim and V.SIZE.slim or m.foe and V.SIZE.foe or V.SIZE.mine
      local kb = (m.slim and 1 or 0.94) * big
      local row, step2 = id < 2 and 0 or 1, 28
      if m.foe then m.x, m.y = 5 + (m.dx or 0) / kb, 9 + row * step2
      else m.x, m.y = WIDE / kb - size[1] - 5 + (m.dx or 0) / kb, FOOT / kb - size[2] - 5 - (m.slim and (1 - row) * step2 or 0) end
      m.rect[1], m.rect[2] = place.x + m.x * s * kb, place.y + m.y * s * kb
      m.rect[3], m.rect[4] = size[1] * s * kb, size[2] * s * kb
      if on[id] then
        any = true
        K.place(G, place.x, place.y, s * kb, t)
        ageBox(m, t)
        m.a = m.foe and clear * past or clear
        m.aim = panel == "target" and aimed(b, id) or false
        if m.leftAt then V.forget(m) end
        V.box(m, t)
        m.up = m.balls == nil
      elseif m.up then
        if m.hp <= 0 or m.hitNow and m.hitNow.on and m.hitNow.to <= 0 or m.mon and m.mon.hp <= 0 then
          any = true
          m.a, m.hp, m.aim = clear, 0, false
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
        if panel == "command" and L.ask > 0 then askLay(L.ask - 19 - (ask.ball and V.BALL_ROOM or 0)) end
        V.menu(ask, t)
      end
      if b.levelWindow then
        readStats(b.levelWindow)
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
      battleOf, hits.n, press, said, optOf, askKey, labelKey.run = b, 0, nil, nil, nil, nil, nil
      for i = 0, 3 do
        V.forget(boxes[i])
        boxes[i].mon, boxes[i].pid, boxes[i].balls, boxes[i].up = nil, nil, nil, false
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
    for i = 1, 3, 2 do if boxes[i].mon then metNow[tostring(boxes[i].mon.species)] = true end end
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
    if b and b.transition then return end
    meet(b)
    for _, f in ipairs(b and (b.foes or { b.foe }) or {}) do if f.species then metNow[tostring(f.species)] = true end end
  end
  function Bu.rest() passes, seen, sawHud, sawText = 0, nil, false, false end
  function Bu.menuUp() return Bu.isUp() and panel ~= nil and (panel ~= "text" or M.nChoices > 0) end
  function Bu.isUp() return not failed and now() - shownAt < FRESH end
  function Bu.taking() return false end

  function Bu.on(name, ev)
    if name ~= "battle.damage_dealt" or type(ev) ~= "table" or not deps.on() then return end
    local n = floor(tonumber(ev.damage) or 0)
    if n <= 0 or not ev.target then return end
    if hits.n >= 24 then hits.n = 0 end
    hits.n = hits.n + 1
    local e = hits[hits.n]
    if not e then e = {} hits[hits.n] = e end
    e.mon, e.n, e.used, e.crit, e.eff = ev.target, n, false, ev.crit == true, tonumber(ev.typeMult)
    e.type = type(ev.move) == "table" and tonumber(ev.move.type) or nil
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
      if b.menu == "target" then
        for i = 1, 4 do
          local id = BOX[i]
          local r = boxes[id].rect
          if on[id] and x >= r[1] and y >= r[2] and x < r[1] + r[3] and y < r[2] + r[4] then return i end
        end
      end
      return V.hitAt(x, y)
    end
    if ev.phase == "pressed" then
      local id = at()
      if not id then return nil end
      if press and not press.out then return true end
      if id == "box" and M.nChoices > 0 then return true end
      press = { ptr = ev.id, id = id, at = now(), inside = true, menu = b.menu }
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
