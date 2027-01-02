-- The battle UI (src/battleui.lua: what it is, and its rule -- only the drawing is ours) on the Game Boy games: Red, Blue,
-- Yellow (generation 1) and Gold, Silver, Crystal (2), drawn by the same view (src/apps/battleui_view.lua).
--
--   Bu = BattleUi(H, Gd, deps)   H the host (src/gb/host.lua) ; deps: K, T, view (V) ; on() ; omni() ; now() ; tap(btn) ;
--     haptic(kind) ; log(fmt, ...) ; uiMap() -> where WoobleView put the game's picture | nil ; eff() -> "detailed" |
--     "limited" | "off" ; mult(moveType, defTypes, b) -> 4 .. 0 ; save (mod.save: the species met)
--   Bu.wrap() ; Bu.frame(G, vp) -> true while it draws ; Bu.on(name, ev) ; Bu.pointer(ev) ; Bu.isUp() ; Bu.state()
--   deps.back() -> the word for a Back key, nil while there's a B to press (src/touchkeep.lua)
--   deps.scene() -> a mod with a battle scene of its own is there (Papermon's Battle Scenes: Crystal)
--   Bu.grid(next, battle)   the battle.move_grid_navigation hook: the moves are two by two on ours, so are the directions
--
-- These games ask the battle `statusHUDVisible` and `bottomUIVisible` before they draw their boxes, their words and their
-- menus: that's where theirs is left out (no) and where we hear that it would be there (what it answered). What's in them
-- is read from the battle as the game's own drawing reads it. Only while everything over the battle is something we draw
-- too (Yes / No, a level's stats, a text box) or a screen of ours: under a screen of the game's, or anything else's, the battle is the game's own.
-- Two layouts, as the player set the game's BATTLE LAYOUT: 160 x 144, or 304 x 144 (WIDE).

local max, min, floor = math.max, math.min, math.floor
local PASSES = 24                 -- (asked a few times a frame: so many with none of our frames, and it's the game's again)
local BALL = 14                   -- (the last Ball's key, as the touch panel numbers it)
local BACK_KEY = 9                -- (B's, for who has only the screen)
local FRESH = 0.5
local HEAL, LEVEL, ENTER = 0.85, 1.1, 0.30
local LOST = 5                    -- (seconds a hit shown at the flash waits for the game's bar)
local DOWN, HOLD, UP = 0.05, 0.08, 0.10
local STILL = 0.18                -- (a bar at rest this long: its next fall is another hit)
local COND = { SLP = 1, PSN = 2, BRN = 3, FRZ = 4, PAR = 5,
               sleep = 1, poison = 2, burn = 3, freeze = 4, paralyze = 5, toxic = 6 }
local WORD = { "slp", "psn", "brn", "frz", "par", "psn" }
local FX = { [0] = "star", "star", "ring", "ring", "shards", "shards", "leaf", "ring", "shards", "star", "fire", "water", "leaf",
             "electric", "ring", "shards", "star", "star", "ring" }
local BY_COND = { [2] = 3, [6] = 3, [3] = 10 }
local STATS = {
  { { "attack", "ATK" }, { "defense", "DEF" }, { "special", "SPC" }, { "speed", "SPE" }, { "accuracy", "ACC" }, { "evasion", "EVA" } },
  { { "attack", "ATK" }, { "defense", "DEF" }, { "specialAttack", "SPA" }, { "specialDefense", "SPD" }, { "speed", "SPE" },
    { "accuracy", "ACC" }, { "evasion", "EVA" } },
}
local GROW = {
  { { "attack", "dex.stat.atk", "atk" }, { "defense", "dex.stat.def", "def" }, { "speed", "dex.stat.spe", "spe" }, { "special", "dex.stat.spc", "spc" } },
  { { "attack", "dex.stat.atk", "atk" }, { "defense", "dex.stat.def", "def" }, { "specialAttack", "dex.stat.spa", "spa" }, { "specialDefense", "dex.stat.spd", "spd" },
    { "speed", "dex.stat.spe", "spe" } },
}
local PALE = { 255, 250, 224 }
local EFFWORD = { [4] = "4×", [2] = "2×", [0.5] = "0.5×", [0.25] = "0.25×", [0] = "0×" }
-- moves whose damage the type chart doesn't change (generation 2: only whether it lands at all)
local FIXED = { SPECIAL_DAMAGE_EFFECT = true, SUPER_FANG_EFFECT = true, OHKO_EFFECT = true, BIDE_EFFECT = true, EFFECT_STATIC_DAMAGE = true,
                EFFECT_LEVEL_DAMAGE = true, EFFECT_PSYWAVE = true, EFFECT_SUPER_FANG = true, EFFECT_OHKO = true, EFFECT_REVERSAL = false,
                EFFECT_BIDE = true, EFFECT_COUNTER = true, EFFECT_MIRROR_COAT = true }
-- the game's commands: FIGHT, POKéMON, the Bag, RUN (as the view numbers them)
local ORDER = { 1, 3, 2, 4 }
local OURS = { FIGHT = "touch.fight", ITEM = "touch.bag", PACK = "touch.bag", RUN = "touch.run", BALL = "touch.ball", BAIT = "touch.bait",
               ["THROW ROCK"] = "touch.rock" }
-- generation 2's questions: where each keeps its answer
local ASKS = { ["ask-nickname"] = "nicknameIndex", ["ask-shift"] = "shiftIndex", ["ask-next-mon"] = "nextMonIndex",
               ["ask-forget"] = "forgetChoice", ["stop-learning"] = "forgetChoice" }

return function(H, Gd, deps)
  local Bu = {}
  local K, T, V = deps.K, deps.T, deps.view
  local D = V.dialogue
  local engine, gen = H.engine, H.gen
  if gen == 1 then V.LOUD = { 0.35, 0.3 } else V.LOUD = { 0.6, 0.4 } end
  local stats, growRows = STATS[gen], GROW[gen]
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c = pcall(f, ...)
    if ok then return a, b, c end
  end
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local function battleClass() return engine(gen == 1 and "src.battle.BattleState" or "src.ui.gen2.BattleState") end
  local function choiceClass() return engine("src.ui.ChoiceBox") end
  local function boxClass() return gen == 1 and engine("src.render.TextBox") or nil end
  local function learnClass() return gen == 1 and engine("src.ui.MoveLearnMenu") or nil end
  -- (the game's, or as src/gb/menus.lua hands it out: a metatable of its own over the same class)
  local function isLearn(mt, Lm) return Lm ~= nil and mt ~= nil and (mt == Lm or rawget(mt, "__index") == Lm) end
  local function statClass() local B = gen == 1 and battleClass() return B and B.StatBox or nil end

  local failed, passes = false, 99
  local drewHud = false           -- (generation 2: the game's own draw got to its boxes since our last frame)
  local seen, sawHud, sawText = nil, false, false     -- the battle that would have been drawn, and what of it
  local shownAt, askAt, openAt, openKey = -10, -10, -10, nil
  local battleOf, menuAt = nil, false
  local hits = { n = 0 }
  local press = nil
  local panel, asker = nil, nil     -- asker: the state that waits for Yes / No (ours: ChoiceBox) | the battle (generation 2)

  -- ------- may it be ours
  local function isBattle(s)
    if type(s) ~= "table" then return false end
    if gen == 1 then return s.isBattleState == true end
    return s.isGen2BattleState == true or s.screenId == "Gen2BattleState"
  end
  -- (the battle on the stack, and nothing over it that isn't ours to draw)
  local function clearOf(b)
    local g = b.game
    local list = g and g.stack and g.stack.states
    if type(list) ~= "table" then return false end
    local Ch, St, Tb, Lm = choiceClass(), statClass(), boxClass(), learnClass()
    for i = #list, 1, -1 do
      local s = list[i]
      if s == b then return true end
      local mt = type(s) == "table" and getmetatable(s) or nil
      -- (a screen of ours: it covers the battle, or grows in over it with ours still under)
      if not mt or (mt ~= Ch and mt ~= St and not isLearn(mt, Lm) and not (mt == Tb and not s.money) and not H.mine(s)) then return false end
    end
    return false
  end
  local function ours(b)
    if failed or passes > PASSES or not b or not deps.on() or deps.omni and deps.omni() then return false end
    return clearOf(b)
  end
  local function battleUnder(s)
    local list = s.game and s.game.stack and s.game.stack.states
    for i = type(list) == "table" and #list or 0, 1, -1 do if isBattle(list[i]) then return list[i] end end
    return nil
  end

  -- ------- words
  -- the game's tiles as the kit's letters
  local function flat(s)
    s = tostring(s or "")
    if s:find("<", 1, true) then
      s = s:gsub("<PK><MN>", K.PKMN):gsub("<PKMN>", K.PKMN):gsub("<[%u_]+>", "")
    end
    if s:find("#", 1, true) then s = s:gsub("#", "POKé") end
    return s
  end
  local function named(raw, mon)
    local def = mon and Gd.def(mon.species)
    if def and raw == def.name then return Gd.speciesName(mon.species) end
    return flat(raw)
  end
  local function shout(s) return K.upper and K.upper(s) or s:upper() end
  local EMPTY = { lines = { { n = 0, runs = {} } }, n = 0 }
  EMPTY.book = { EMPTY }
  -- a line's letters as the game types them (its own spans), each with what's on the line by then
  local function lineOf(text, spans)
    local run = { n = #spans, cum = {} }
    for k = 1, #spans do run.cum[k] = flat(text:sub(1, spans[k].to)) end
    return { n = run.n, runs = run.n > 0 and { run } or {} }
  end
  local said = { key = nil, all = nil, pages = {} }
  -- the two lines in the box now: which of all of them is being typed, and how much of it -> the page, letters shown
  local function window(cur, left)
    local first = max(1, cur - 1)
    local p = said.pages[cur]
    if not p then
      p = { lines = { said.all.lines[first] }, n = 0, book = said.all.book }
      if cur > first then p.lines[2] = said.all.lines[cur] end
      said.pages[cur] = p
    end
    return p, (cur > first and p.lines[1].n + 1 or 0) + left
  end
  local function keep(key, n, textOf, spansOf)
    if said.key == key then return end
    local all = { lines = {}, n = 0 }
    for i = 1, n do all.lines[i] = lineOf(textOf(i), spansOf(i)) end
    all.book = { all }
    said.key, said.all, said.pages = key, all, {}
  end
  local held = nil               -- (generation 1: a page put up whole, its words)
  -- (generation 1: a box of the game's own over the battle, a move being learned: its words)
  local function boxOver(b)
    local list, Tb = b.game.stack.states, boxClass()
    for i = #list, 1, -1 do
      if list[i] == b then return nil end
      if Tb and getmetatable(list[i]) == Tb then return list[i] end
    end
  end
  -- (generation 1: the game's list of moves to forget, its turn now)
  local function learning(b)
    local list = b.game.stack.states
    local s = list[#list]
    return gen == 1 and s ~= b and isLearn(getmetatable(s), learnClass()) and s.selecting and s or nil
  end
  local function textOne(b)
    local s = boxOver(b)
    if s then
      local page = s.pages and s.pages[s.pageIndex]
      if not (page and page[s.lineIndex] and s.shown and #s.shown > 0) then return EMPTY, 0, false end
      local Font = engine("src.render.Font")
      keep(page, #page, function(i) return page[i] end, function(i) return Font.split(page[i]) end)
      local p, k = window(s.lineIndex, #s.shown[#s.shown])
      return p, k, s:arrowVisible() and true or false
    end
    if b.phase ~= "messages" or not (b.current or b.animPlaying or b.msgHold) or not b.shown or #b.shown == 0 then return EMPTY, 0, false end
    local Font = engine("src.render.Font")
    if held and held.shown == b.shown then
      keep(held, #held.lines, function(i) return held.lines[i] end, function(i) return Font.split(held.lines[i]) end)
      return (window(#held.lines, 1e6)), 1e6, false
    end
    local lines = b.lines
    if type(lines) ~= "table" or not lines[1] or not lines[b.lineIndex or 0] then return EMPTY, 0, false end
    keep(lines, #lines, function(i) return lines[i].text or "" end, function(i) return Font.split(lines[i].text or "") end)
    local p, k = window(b.lineIndex, #b.shown[#b.shown])
    return p, k, (b.msgWaiting or b.msgPrompt) and true or false
  end
  local function textTwo(b)
    if b.message == nil or b.message == "" then return EMPTY, 0, false end
    call(b.syncTyper, b)
    local ty = b.typer
    if not (ty and ty.page and ty.spans and ty.page[1]) then return EMPTY, 0, false end
    keep(ty.page, #ty.page, function(i) return ty.page[i] end, function(i) return ty.spans[i] end)
    local cur, left = #ty.page, ty.shown
    for i = 1, #ty.page do
      local n = #ty.spans[i]
      if left <= n then cur = i break end
      if i < #ty.page then left = left - n end
    end
    local p, k = window(cur, left)
    local done = ty.shown >= ty.total
    return p, k, done and (b.messageTimer or 0) > 0 and not b.waitSfx and (b.messageDelay or 0) <= 0
  end

  -- ------- a box, read as the game would have drawn it
  local function make(id)
    local m = { id = id, foe = id == 1, types = {}, nTypes = 0, chips = {}, nChips = 0, hp = 0, max = 1, a = 1, at = -10, moved = -10, stages = {} }
    for i = 1, #stats do m.chips[i] = { text = "", up = true } end
    return m
  end
  local boxes = { [0] = make(0), [1] = make(1) }
  local bars = { { foe = false, ox = 0, balls = {} }, { foe = true, ox = 0, balls = {} } }
  local stageWords = {}
  local function stageWord(i, n)
    local k = i * 16 + n
    local s = stageWords[k]
    if not s then
      -- (generation 1: accuracy goes by the same steps as the rest)
      local b = gen == 2 and i > #stats - 2 and 3 or 2
      local v = ("%.2f"):format(floor((n >= 0 and (b + n) / b or b / (b - n)) * 100 + 0.5) / 100):gsub("0+$", ""):gsub("%.$", "")
      s = stats[i][2] .. " " .. v .. "x"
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
    -- (the first of its hits worked out and not shown that took as much, or felled it)
    for i = 1, hits.n do
      local e = hits[i]
      if e.id == m.id and not e.used and (e.n == n or to <= 0 and e.n >= n) then ty, eff, crit, e.used, h.move = e.type, e.eff, e.crit, true, true break end
    end
    ty = ty or BY_COND[m.cond or 0]
    h.fx, h.c1, h.c2 = FX[ty or 0] or "star", V.TYPE[ty or 0] or V.TYPE[0], PALE
    h.n, h.crit, h.from, h.to, h.on, h.early, h.at = n, crit, from, to, true, early or false, now()
    h.eff = eff
    V.weigh(h, m.max or from, eff, ty, not eff and BY_COND[m.cond or 0] ~= nil)
    h.word = eff and (eff >= 20 and T("touch.super") or eff > 0 and eff < 10 and T("touch.weak")) or nil
    m.hitAt, m.healAt = now(), nil
    if m.ghost == nil or m.ghost < from then m.ghost = from end
  end
  -- (raw its name as the game has it ; hp what its bar shows, to where it's going ; kind: its status as the game shows it)
  local function fill(m, b, mon, raw, lv, hp, to, top, kind, tag, types, stages, ghost)
    local t = now()
    local fresh = m.mon ~= mon
    if fresh then
      V.forget(m)
      if m.hitNow then m.hitNow.on = false end
      m.hit, m.heal, m.level, m.hitAt, m.healAt, m.levelAt, m.lvWas, m.ghost, m.hpWas = nil, nil, nil, nil, nil, nil, nil, nil, nil
    end
    if fresh or raw ~= m.raw then
      m.name = named(raw, mon)
      m.sex = nil
      local own = Gd.def(mon.species)
      -- (Nidoran's own name has it already)
      if gen == 2 and not ghost and not ((mon.species == "NIDORAN_F" or mon.species == "NIDORAN_M") and own and raw == own.name) then
        m.sex = mon.gender == "male" and "m" or mon.gender == "female" and "f" or nil
      end
    end
    m.mon, m.raw, m.balls = mon, raw, nil
    top = max(1, tonumber(top) or 1)
    -- (more HP to have, a level up: nothing was healed)
    if m.max ~= top then m.hpWas = nil end
    m.max = top
    hp = max(0, tonumber(hp) or 0)
    if m.hpWas and hp < m.hpWas then
      local h = m.hitNow
      -- (the hit shown at the flash: its bar, started)
      if h and h.on and h.early then
      elseif m.way ~= -1 or t - m.moved > STILL then takeHit(m, m.hpWas, max(0, min(hp, to or hp))) end
      m.way, m.moved = -1, t
    elseif m.hpWas and hp > m.hpWas then
      if m.way ~= 1 or t - m.moved > STILL then
        m.healAt, m.hitAt = t, nil
        V.mend(m, max(hp, to or hp) - m.hpWas)
      end
      m.way, m.moved = 1, t
    end
    m.hpWas, m.hp = hp, hp
    -- (the bar goes down as the hit is, in step with the game's own: a blow's most of it at once, the slow kinds steadily)
    local h = m.hitNow
    if h and h.on then
      if hp > h.from or hp <= h.to or h.early and t - h.at > LOST and hp == h.from then h.on = false
      elseif h.early then
        -- (down at the flash, at its own speed; the bar's trailing end with the game's own, which comes after)
        m.hp = h.from + (h.to - h.from) * V.fallen(h, (t - h.at) / h.fall)
        if m.ghost then m.ghost = min(m.ghost, hp) end
      else m.hp = h.from + (h.to - h.from) * V.fallen(h, (h.from - hp) / (h.from - h.to)) end
    end
    m.lv = lv
    if lv and m.lvWas and lv > m.lvWas then m.levelAt = t end
    m.lvWas = lv or m.lvWas
    m.cond = kind and COND[kind] or nil
    if m.cond == 2 and gen == 1 and tag == "toxic" then m.cond = 6 end
    V.watch(m, mon, b, t)
    local code = T.code and T.code() or "en"
    if m.wordOf ~= m.cond or m.wordIn ~= code then m.wordOf, m.wordIn, m.condWord = m.cond, code, m.cond and T("sum.status." .. WORD[m.cond]) or nil end
    m.tag = not m.cond and kind and tag ~= nil and flat(tag) or nil
    m.nTypes = 0
    if not ghost and type(types) == "table" then
      for i = 1, min(2, #types) do
        local ty = Gd.typeId(types[i])
        if ty ~= 9 and not (i == 2 and m.nTypes == 1 and m.types[1] == ty) then
          m.nTypes = m.nTypes + 1
          m.types[m.nTypes] = ty
        end
      end
    end
    -- (a change is said as the game says it, not when it's worked out: read while it waits for a command)
    if fresh or menuAt then
      for i = 1, #stats do m.stages[i] = tonumber(type(stages) == "table" and stages[stats[i][1]]) or 0 end
    end
    m.nChips = 0
    for i = 1, #stats do
      local n = max(-6, min(6, m.stages[i] or 0))
      if n ~= 0 and not ghost then
        m.nChips = m.nChips + 1
        local c = m.chips[m.nChips]
        c.text, c.up = stageWord(i, n), n > 0
      end
    end
  end
  local function levelOf(b, mon, lv, where)
    local L = engine("src.ui.LevelDisplay")
    if L and L.visible and call(L.visible, mon, where, b.game) == false then return nil end
    return floor(tonumber(lv) or 1)
  end
  -- (the caught mark: other mods answer it, and an answer may cost them something: asked four times a second, not every frame)
  local mark = { at = 0 }
  local function marked(b, mon)
    local t = now()
    if mark.b ~= b or mark.mon ~= mon or t < mark.at or t - mark.at >= 0.25 then
      mark.b, mark.mon, mark.at, mark.is = b, mon, t, b:caughtMarkerVisible()
    end
    return mark.is
  end
  local function team(bar, party)
    for i = 1, 6 do
      local p = party and party[i]
      bar.balls[i] = not p and "empty" or (tonumber(p.hp) or 0) <= 0 and "faint" or p.status and "status" or "ok"
    end
    bar.on = true
  end
  local function readOne(b)
    local foe, me = b.enemy, b.player
    local still = (tonumber(b.introSlide) or 0) == 0
    bars[1].on, bars[2].on = false, false
    local showFoe, showMe = false, false
    if b.fieldCleared then return false, false end
    if still then
      if b.showEnemyBalls and b.enemyParty or b.introBalls == true and b.enemyParty and (b.kind == "trainer" or b.kind == "link") then team(bars[2], b.enemyParty) end
      if b.introBalls == true then team(bars[1], call(b.playerPartyView, b) or b.playerParty) end
    end
    if sawHud and still and foe and not (b.showEnemyTrainer or b.enemySendingOut or b.enemyHudPending or b.introBalls or foe.fainted)
      and not b:growInScale(foe) then
      showFoe = true
      local m, mon = boxes[1], foe.mon
      fill(m, b, mon, foe.name, levelOf(b, mon, mon.level, "battle.enemy"), floor(foe.shownHP or mon.hp or 0), max(mon.hp or 0, foe.drainFloor or 0), mon.stats.hp,
        foe.shownStatus, foe.toxicCounter and "toxic" or foe.shownStatus and call(b.statusLabel, b, { status = foe.shownStatus }), foe.curTypes, foe.stages, b.ghost and true or false)
      m.caught = marked(b, mon)
      m.dx = tonumber(b.fx and b.fx.hudShakeX) or 0
    end
    if sawHud and still and b.safari then
      local m = boxes[0]
      if not m.balls then m.name = Gd.itemName("SAFARI_BALL") end
      m.balls, m.lv, m.sex, m.cond, m.tag, m.hp, m.max, m.mon, m.raw, m.hpWas = max(0, tonumber(b.safari.balls) or 0), nil, nil, nil, nil, 1, 1, nil, nil, nil
      m.nTypes, m.nChips, m.hit, m.heal, m.level, m.hitAt, m.healAt, m.levelAt = 0, 0, nil, nil, nil, nil, nil, nil
      showMe = not (b.introBalls or b.showEnemyTrainer)
    elseif sawHud and still and me and not (b.demo or b.showPlayerBack or me.fainted) then
      showMe = true
      local mon = me.mon
      fill(boxes[0], b, mon, me.name, levelOf(b, mon, mon.level, "battle.player"), floor(me.shownHP or mon.hp or 0), max(mon.hp or 0, me.drainFloor or 0), mon.stats.hp,
        me.shownStatus, me.toxicCounter and "toxic" or me.shownStatus and call(b.statusLabel, b, { status = me.shownStatus }), me.curTypes, me.stages, false)
    end
    return showFoe, showMe
  end
  local function readTwo(b)
    bars[1].on, bars[2].on = false, false
    if b.captureScreen or not sawHud then return false, false end
    local bt = b.battle
    local foe, me = b:activeMon("enemy"), b:activeMon("player")
    if b.ballRows and b.ballRows.enemy then team(bars[2], bt and bt.enemyParty) end
    if b.ballRows and b.ballRows.player then team(bars[1], bt and bt.party) end
    local anim = b.hpAnim
    local showFoe = b.showEnemyHud and foe and true or false
    local showMe = b.showPlayerHud and me and true or false
    if showFoe then
      local m = boxes[1]
      local kind = b:hudStatus(foe, "enemy")
      fill(m, b, foe, b:enemyHudName(foe), levelOf(b, foe, foe.level, "battle.enemy"), b:hudHp(foe, "enemy"), anim and anim.side == "enemy" and anim.to or nil,
        foe.maxHp or foe.stats and foe.stats.hp, kind, kind and call(b.statusTag, b, foe, "enemy"), bt and bt:battlerTypes(foe) or foe.types, bt and bt.stages and bt.stages.enemy, false)
      m.caught, m.dx = marked(b, foe), 0
    end
    if showMe then
      local m = boxes[0]
      local kind = b:hudStatus(me, "player")
      fill(m, b, me, b:name(me), levelOf(b, me, b.shownLevel or me.level, "battle.player"), b:hudHp(me, "player"), anim and anim.side == "player" and anim.to or nil,
        me.maxHp or me.stats and me.stats.hp, kind, kind and call(b.statusTag, b, me, "player"), bt and bt:battlerTypes(me) or me.types, bt and bt.stages and bt.stages.player, false)
      local Hud = engine("src.ui.gen2.BattleHud")
      m.exp = (tonumber(b.shownExp) or 0) / (Hud and Hud.EXP_LENGTH_PX or 64)
    end
    return showFoe, showMe
  end

  -- ------- the species met before, for the Limited match-ups (as the touch panel's on the GBA games): kept with the save,
  -- a battle's own put in once it's over ; a save without the record starts it from its Pokédex
  local met, metNow = nil, {}
  local function dexOf(b)
    local s = b.game and b.game.save or H.session()
    return s and s.pokedex or nil
  end
  local function meet(b)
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
      local mon = gen == 1 and b.enemy and b.enemy.mon or gen == 2 and b.battle and b.battle.enemy
      local dex = dexOf(b)
      for sp, on in pairs(dex and type(dex.seen) == "table" and dex.seen or {}) do
        if on and not (mon and sp == mon.species) then met[sp] = true end
      end
      if deps.save then call(deps.save.set, deps.save, "met", met) end
    end
  end
  local function known(b, sp, eff)
    if eff ~= "limited" then return true end
    if met and met[sp] then return true end
    local dex = dexOf(b)
    local got = dex and (dex.owned or dex.caught)
    return type(got) == "table" and got[sp] and true or false
  end

  -- ------- the commands, the moves
  local ask = { sel = 1, labels = { "", "", "", "" }, ask = {}, askSize = 8.4, moves = {}, n = 0, kind = nil, order = ORDER, party = nil }
  for i = 1, 4 do ask.moves[i] = { name = "", pp = "", type = 0 } end
  local pips, askText = {}, nil
  local CONTEST = { [3] = { "ball" } }
  local raw, rawIn, rawN = {}, nil, nil
  local cells, cellsOf = nil, nil
  local function commands(b)
    local n, a1, a2, a3, a4 = nil, nil, nil, nil, nil
    if gen == 2 then
      local l = b:menuLabels()
      a1, a2, a3, a4 = l[1], l[2], l[3], l[4]
      if b.contest then n = tonumber(tostring(a3):match("(%d+)%s*$")) end
    else
      local text = b:romLine(b.safari and "SafariZoneBattleMenuText" or "BattleMenuText")
      if cellsOf ~= text then
        local W = engine("src.battle.WideBattle")
        cellsOf, cells = text, W.menuCells(text, b.safari and 12 or 6)
      end
      a1, a2 = cells[1] and cells[1][1], cells[1] and cells[1][2]
      a3, a4 = cells[2] and cells[2][1], cells[2] and cells[2][2]
      n = b.safari and tonumber(b.safari.balls) or nil
    end
    local code = T.code and T.code() or "en"
    if raw[1] == a1 and raw[2] == a2 and raw[3] == a3 and raw[4] == a4 and rawIn == code and rawN == n then return end
    raw[1], raw[2], raw[3], raw[4], rawIn, rawN = a1, a2, a3, a4, code, n
    for i = 1, 4 do
      local s = tostring(raw[i] or ""):gsub("^%s+", ""):gsub("%s+$", "")
      if n and i == (b.safari and 1 or 3) then s = T("touch.ball") .. " ×" .. n
      elseif s:find("<PK", 1, true) and #s <= 8 then s = T("touch.pokemon")
      elseif OURS[s] then s = T(OURS[s])
      else s = flat(s) end
      ask.labels[i] = shout(s)
    end
  end
  local function question(b, me)
    local S = engine("src.core.Strings")
    local who = boxes[0].name
    local code = T.code and T.code() or "en"
    if ask.who == who and ask.whoIn == code and ask.whoMon == me then return end
    ask.who, ask.whoIn, ask.whoMon = who, code, me
    local function w(s) local ok, got = pcall(S, s) return ok and got or s end
    askText = w("What will") .. " " .. tostring(who or "") .. w(" do?")
  end
  local askKey, askIn = nil, nil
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

  local sig = {}
  -- (one of the moves' own type: Hidden Power's is the Pokémon's)
  local function typeOf(b, mon, def)
    if def.effect == "EFFECT_HIDDEN_POWER" and b.battle and b.battle.hiddenPower then
      local _, ht = call(b.battle.hiddenPower, b.battle, mon)
      return ht or def.type
    end
    return def.type
  end
  -- a move's class as this battle goes by it (0 physical, 1 special, 2 status): its type's, or its own with WoobleDex's
  -- Move Split on
  local function class(b, mon, id, def)
    if (tonumber(def.power) or 0) <= 0 then return 2 end
    local by = deps.class and deps.class(id, gen == 2 and b.battle or b)
    if not by and gen == 1 then
      by = def.category or call(engine("src.battle.TypeChart").category, def.type)
    elseif not by then
      local chart = Gd.data().type_chart
      by = call(engine("src.battle.gen2.Damage").isPhysical, typeOf(b, mon, def), chart and chart.types) and "physical" or "special"
    end
    return by == "special" and 1 or 0
  end
  local function effect(b, mon, def, foe, types, eff)
    if not (def and foe and types) or (tonumber(def.power) or 0) <= 0 or not known(b, foe.species, eff) then return nil end
    local ty = typeOf(b, mon, def)
    local k = deps.mult and call(deps.mult, ty, types, b)
    if k and FIXED[def.effect] and (k > 0 or gen == 1) then k = 1 end
    return k
  end
  local function readMoves(b, list, mon, mode)
    local eff, code = mode == "moves" and deps.eff and deps.eff() or "off", T.code and T.code() or "en"
    local bt = b.battle
    local foe = gen == 1 and (b.enemy and b.enemy.mon) or gen == 2 and bt and bt.enemy or nil
    local types = gen == 1 and b.enemy and b.enemy.curTypes or gen == 2 and foe and bt:battlerTypes(foe) or nil
    if gen == 1 and b.ghost then types = nil end
    local same = sig.list == list and sig.mode == mode and sig.eff == eff and sig.code == code and sig.foe == foe
      and sig.t1 == (types and types[1]) and sig.t2 == (types and types[2]) and sig.count == #list
    for i = 1, 4 do
      local mv = list[i]
      local id, pp = mv and mv.id or false, mv and mv.pp or false
      local off = mv and mode == "moves" and (gen == 1 and b.player.disabledSlot == i or gen == 2 and bt:moveDisabled(bt.player, mv.id)) and true or false
      if sig[i] ~= id or sig[i + 4] ~= pp or sig[i + 8] ~= off then same = false end
      sig[i], sig[i + 4], sig[i + 8] = id, pp, off
    end
    if same then return end
    sig.list, sig.mode, sig.eff, sig.code, sig.foe, sig.t1, sig.t2, sig.count = list, mode, eff, code, foe, types and types[1], types and types[2], #list
    local d = Gd.data()
    ask.n = min(4, #list)
    for i = 1, ask.n do
      local mv, v = list[i], ask.moves[i]
      local def = d and d.moves and d.moves[mv.id]
      v.none, v.off = false, sig[i + 8]
      v.name = Gd.moveName(mv.id)
      v.type = def and Gd.typeId(def.type) or 0
      v.eff, v.effWord, v.class = nil, nil, nil
      if mode == "moves" and def then V.tell(v, class(b, mon, mv.id, def), def.power, def.accuracy) end
      if v.off then
        v.pp = flat(gen == 1 and call(b.romLine, b, "DisabledText") or call(b.rom, b, "MoveInfoBox.Disabled") or "")
      elseif mode == "mimic" then v.pp = Gd.typeName(def and def.type)
      else
        local top
        if gen == 1 then top = call(engine("src.pokemon.Pokemon").maxPP, def and def.pp or 0, mv.ppUps)
        else top = mv.maxPp or call(engine("src.battle.gen2.Mon").maxPpOf, mv, d) end
        v.pp = "PP " .. (tonumber(mv.pp) or 0) .. "/" .. (tonumber(top) or tonumber(mv.pp) or 0)
        if eff ~= "off" then
          v.eff = effect(b, mon, def, foe, types, eff)
          v.effWord = eff == "detailed" and EFFWORD[v.eff] or nil
        end
      end
    end
  end

  -- ------- what the game's foot would hold now
  local M = { infos = {}, nInfos = 0, choices = {}, nChoices = 0, base = 0, nShow = 0, sel = 0, cols = 1, shown = 0,
              enter = 1, rise = 1, fade = 1, pressK = 0, high = 42, foot = 2.8, wide = 156, text = EMPTY }
  local field = nil               -- (where the cursor is: the battle's own field)
  local statsOf, owner = nil, nil  -- (owner: whose cursor it is, when neither the battle's nor a question's)
  local function readPanel(b)
    panel, asker, field, statsOf, owner = nil, nil, nil, nil, nil
    if gen == 2 and b.captureScreen and not b.message then return end
    local g = b.game
    local list = g.stack.states
    local top = list[#list]
    panel = "text"
    local ph = b.phase
    ask.safari, ask.pics, ask.from = b.safari and true or false, nil, nil
    if ph == "menu" then
      panel = "command"
      field = "menuIndex"
      ask.sel = b.menuIndex or 1
      if gen == 1 and b.demo then
        field = nil
        ask.sel = (b.demoTimer or 0) <= (call(b.demoDelays, b) or 0) and 1 or 3
      end
      ask.pics = gen == 2 and b.contest and CONTEST or nil
      commands(b)
      if ask.safari then ask.party = nil
      else
        local party = gen == 1 and call(b.playerPartyView, b) or gen == 2 and b.battle and b.battle.party or nil
        for i = 1, 6 do
          local p = party and party[i]
          pips[i] = p and ((tonumber(p.hp) or 0) <= 0 and "out" or p.status and "hurt" or "ok") or false
        end
        ask.party = party and not b.demo and pips or nil
      end
      question(b, boxes[0].mon)
    elseif gen == 1 and ph == "moveSelect" then
      panel, field, ask.sel, ask.from = "moves", "moveIndex", b.moveIndex or 1, b.moveSwapIndex
      readMoves(b, b.player.curMoves, b.player.mon, "moves")
    elseif gen == 1 and ph == "mimicSelect" then
      panel, field, ask.sel = "moves", "mimicIndex", b.mimicIndex or 1
      readMoves(b, b.mimicMoves or {}, b.player.mon, "mimic")
    elseif gen == 2 and ph == "moves" then
      panel, field, ask.sel, ask.from = "moves", "moveIndex", b.moveIndex or 1, b.moveSwapIndex
      readMoves(b, b:playerMoves(), b.battle.player, "moves")
    elseif gen == 2 and ph == "choose-forget" and (b.messageTimer or 0) <= 0 then
      local learn = b.pendingLearn
      local mon = learn and b.battle.party[learn.index]
      panel, field, ask.sel = "moves", "forgetIndex", b.forgetIndex or 1
      readMoves(b, mon and b.battle:partyMoves(mon) or b:playerMoves(), mon, "forget")
    end
    -- the answers: a state of the game's over the battle (1), the battle's own (2)
    local n = 0
    if top ~= b and getmetatable(top) == choiceClass() then
      asker, field, n = top, "index", 2
      local S = engine("src.core.Strings")
      for i = 1, 2 do
        if M["raw" .. i] ~= top.labels[i] or not M.choices[i] then
          local ok, w = pcall(S, top.labels[i])
          M["raw" .. i], M.choices[i] = top.labels[i], flat(ok and w or top.labels[i])
        end
      end
    elseif gen == 2 and ASKS[ph] and (b.messageTimer or 0) <= 0 then
      asker, field, n = b, ASKS[ph], 2
      M.raw1, M.raw2 = nil, nil
      M.choices[1], M.choices[2] = flat(b:rom("YesNoMenuHeader.MenuData#1")), flat(b:rom("YesNoMenuHeader.MenuData#2"))
    end
    if n > 0 then
      panel = "text"
      M.sel = asker[field] == 1 and 1 or 2
    end
    if n == 0 and gen == 1 and boxOver(b) then panel, field = "text", nil end
    local learn = n == 0 and learning(b)
    if learn then
      owner, panel, field, ask.sel, ask.from, ask.pics = learn, "moves", "index", learn.index or 1, nil, nil
      readMoves(b, learn.mon.moves, learn.mon, "forget")
    end
    -- (Mimic's list is the one B doesn't leave)
    ask.back = panel == "moves" and field ~= "mimicIndex" and deps.back and deps.back() or nil
    M.nChoices, M.nShow, M.yesno = n, n, n > 0
    if gen == 1 and top ~= b and getmetatable(top) == statClass() then statsOf = top.mon
    elseif gen == 2 and ph == "stats-box" then statsOf = b.statsBoxMon end
  end

  -- ------- the game's asking, answered for it
  local function seenOf(b, what)
    passes = passes + 1
    seen = b
    if what == "hud" then sawHud = true else sawText = true end
  end
  local impl = {}
  -- With such a mod there, only the game's own two draws hear "no" from us (generation 2 has just the two): told so
  -- itself, it takes the battle for one another mod already shows and leaves its scene out. While it has the battle
  -- the game's two aren't drawn at all, before its words are asked about: then ours are left out, nothing read or drawn
  local inHud = false
  local function sceneThere() return gen == 2 and deps.scene ~= nil and deps.scene() end
  function impl.hud(o, ...)
    inHud, drewHud = true, true
    local ok, err = pcall(o, ...)
    inHud = false
    if not ok then error(err, 0) end
  end
  function impl.status(o, b, ...)
    local yes = o(b, ...)
    if not inHud and sceneThere() then return yes end
    if yes == false or not isBattle(b) or not ours(b) then return yes end
    seenOf(b, "hud")
    return false
  end
  function impl.bottom(o, b, ...)
    local yes = o(b, ...)
    if yes == false or not isBattle(b) or not ours(b) then return yes end
    if not drewHud and sceneThere() then return yes end
    seenOf(b, "text")
    return false
  end
  -- (generation 1's Poké Balls, and the frame under them: not asked about)
  function impl.balls(o, b, ...)
    if ours(b) then return end
    return o(b, ...)
  end
  function impl.huds(o, b, ...)
    if not (ours(b) and (b.introBalls or b.showEnemyBalls)) then return o(b, ...) end
    local i, e = b.introBalls, b.showEnemyBalls
    b.introBalls, b.showEnemyBalls = nil, nil
    local ok, err = pcall(o, b, ...)
    b.introBalls, b.showEnemyBalls = i, e
    if not ok then error(err, 0) end
  end
  function impl.over(o, s, ...)
    local b = battleUnder(s)
    if b and ours(b) and seen == b then return end
    return o(s, ...)
  end
  -- (a page put up whole keeps only its tiles: its words, as the game cuts them)
  function impl.hold(o, b, text, ...)
    local r = o(b, text, ...)
    pcall(function()
      local lines = {}
      for chunk in (engine("src.render.TextBox").strip(text) .. "\n"):gmatch("([^\n\v]*)[\n\v]") do lines[#lines + 1] = chunk end
      held = { shown = b.shown, lines = { lines[#lines - 1] or lines[#lines], #lines > 1 and lines[#lines] or nil } }
    end)
    return r
  end

  -- the Pokémon flashes (generation 1: shakes, too): what its bar is about to go down by, from what the game has queued
  local function takeFlash(b, hit)
    if b ~= battleOf or type(b.queue) ~= "table" then return end
    if gen == 1 then
      local ty = hit and (hit.animType or hit.blink and (hit.blink.isPlayer and 1 or 4))
      if not (ty == 1 or ty == 2 or ty == 4 or ty == 5) then return end
      local who = ty < 3 and b.player or b.enemy
      for i = 1, min(6, #b.queue) do
        local q = b.queue[i]
        if q.anim or q.hitRow then return end
        if q.drain then
          local from, to = tonumber(who and who.shownHP), tonumber(q.stopAt or who and who.mon and who.mon.hp)
          if (q.battler == nil or q.battler == who) and from and to and to < from then takeHit(boxes[who == b.player and 0 or 1], from, max(0, to), true) end
          return
        end
      end
      return
    end
    local side, to = b.hpAnim and b.hpAnim.side, b.hpAnim and b.hpAnim.to
    for i = 1, side and 0 or min(6, #b.queue) do
      local q = b.queue[i]
      if q.kind == "move" then return end
      if q.kind == "damage" then side, to = q.side, q.hp break end
    end
    local from = side and b.shownHp and tonumber(b.shownHp[side])
    to = tonumber(to)
    if from and to and to < from then takeHit(boxes[side == "player" and 0 or 1], from, max(0, to), true) end
  end
  function impl.flash(o, b, hit, ...)
    if not failed and deps.on() then pcall(takeFlash, b, hit) end
    return o(b, hit, ...)
  end
  function Bu.wrap()
    local B, Ch = battleClass(), choiceClass()
    if not (B and B.statusHUDVisible and B.bottomUIVisible) or (gen == 1 and not (B.drawHUDs and B.drawBallRow and Ch)) then return false end
    local slot = rawget(B, "__woobOsBattleUi")
    if not slot then
      slot = {}
      B.__woobOsBattleUi = slot
      local function around(cls, name, method)
        local inner = cls and cls[name]
        if type(inner) ~= "function" then return end
        cls[name] = function(...) return slot.impl[method](inner, ...) end
      end
      around(B, "statusHUDVisible", "status")
      around(B, "bottomUIVisible", "bottom")
      around(B, gen == 1 and "applyHitFx" or "playHitSound", "flash")
      if gen == 2 then
        around(B, "drawEnemyHud", "hud")
        around(B, "drawPlayerHud", "hud")
      end
      if gen == 1 then
        around(B, "drawBallRow", "balls")
        around(B, "drawHUDs", "huds")
        around(B, "holdPage", "hold")
        around(B.StatBox, "draw", "over")
        around(Ch, "draw", "over")
        around(boxClass(), "draw", "over")
        around(learnClass(), "draw", "over")
      end
    end
    slot.impl = impl
    return true
  end

  -- ------- the frame
  -- where the game's picture is on the window: its left, its top (the foe's box's: with the HUD at the window's edges they
  -- part), where the foot ends, a row's size ; its width, the row its foot begins at
  local place = { x = 0, top = 0, y = 0, bottom = 144, s = 1, w = 160, foot = 96, bare = true }
  -- (the engine makes a new table of its measures each time it's asked: kept until one of them changes, or half a second)
  local rects = { at = -1 }
  local function rectsOf(R, w, h, t)
    local up, uw, uh = call(R.uiScale, R), call(R.uiSize, R)
    if rects.r == nil or rects.R ~= R or rects.w ~= w or rects.h ~= h or rects.up ~= up or rects.uw ~= uw or rects.uh ~= uh
      or rects.fill ~= R.uiFill or rects.shift ~= R.uiShiftRight or rects.mid ~= R.uiCentered or t < rects.at or t - rects.at >= 0.5 then
      rects.R, rects.w, rects.h, rects.up, rects.uw, rects.uh, rects.fill, rects.shift, rects.mid, rects.at =
        R, w, h, up, uw, uh, R.uiFill, R.uiShiftRight, R.uiCentered, t
      rects.r = call(R.frameRects, R)
    end
    return rects.r
  end
  local function placeOf(b, vp)
    local wide = b:wideLayout() and true or false
    place.wide, place.w, place.foot = wide, wide and 304 or 160, wide and gen == 1 and 104 or 96
    local map = deps.uiMap and deps.uiMap()
    if map and tonumber(map.x) and tonumber(map.sx) then
      place.x, place.y, place.s, place.bare = map.x, map.y, map.sx, false
      place.top, place.bottom = map.banded and tonumber(map.topY) or map.y, map.y + 144 * map.sx
      return
    end
    place.bare = true
    local w, h = tonumber(vp.width) or 0, tonumber(vp.height) or 0
    if gen == 1 then
      local R = b.game and b.game.renderer or engine("src.render.Renderer")
      local r = R and R.frameRects and rectsOf(R, w, h, now())
      if type(r) == "table" and tonumber(r.uox) and tonumber(r.uoy) and tonumber(r.Ux) then place.x, place.y, place.s = r.uox, r.uoy, r.Ux
      else place.x, place.y, place.s = tonumber(vp.gameX) or 0, tonumber(vp.gameY) or 0, tonumber(vp.scale) or 1 end
    else
      local C = engine("src.ui.gen2.Chrome")
      place.s = b:battlePanelScale(w, h)
      place.x, place.y = C.fitOriginFor(w, h, place.s, place.w / 8, 18)
    end
    place.top, place.bottom = place.y, place.y + 144 * place.s
    -- (the foot goes on to the window's own, but on a phone upright, half of it empty)
    if w >= h or h - place.bottom < (144 - place.foot) * place.s then place.bottom = h end
    if w >= h and b.extendedHUD and b:extendedHUD() then
      -- (the game's EXTENDED HUD: the foe's box at the window's top -- the game's own only while nothing is over the battle,
      -- and its boxes jump at each question, level up and menu: ours stay there. Yours stays over the foot)
      local P = engine("src.render.Playfield")
      local py = 0
      if P and P.rect then
        local a, c, d, e = P.rect(w, h)
        if tonumber(e) then py = c end
      end
      place.top = py
    end
  end

  function Bu.placeOf(b, vp)
    placeOf(b, vp)
    return place
  end
  local function ageBox(m, t)
    if m.hitAt then
      local u = max(0, t - m.hitAt) / m.hitNow.life -- (stamped after the frame read its clock)
      if u >= 0 and u < 1 then m.hitNow.u, m.hit = u, m.hitNow else m.hitAt, m.hit = nil, nil end
    else m.hit = nil end
    if m.ghost then
      if m.ghost <= m.hp then m.ghost = nil
      elseif not m.hitAt and not (m.hitNow and m.hitNow.on and m.hitNow.early) then m.ghost = max(m.hp, m.ghost - m.max * min(0.1, max(0, t - m.at)) * 1.6) end
    end
    local u = m.healAt and max(0, t - m.healAt) / HEAL
    m.heal = u and u >= 0 and u < 1 and u or nil
    if not m.heal then m.healAt = nil end
    u = m.levelAt and max(0, t - m.levelAt) / LEVEL
    m.level = u and u >= 0 and u < 1 and u or nil
    if not m.level then m.levelAt = nil end
    m.at = t
  end

  local grow = { n = #growRows }
  for i = 1, #growRows do grow[i] = {} end
  local function readStats(mon)
    local st = mon.stats
    if gen == 2 then
      local Mon, d = engine("src.battle.gen2.Mon"), Gd.data()
      local def = d and d.pokemon and d.pokemon[call(Mon.partySpecies, mon) or mon.species]
      if grow.mon ~= mon or grow.lv ~= mon.level then
        grow.mon, grow.lv = mon, mon.level
        grow.st = def and def.baseStats and call(Mon.stats, def.baseStats, mon.dvs, mon.level, mon.statExp) or st
      end
      st = grow.st
    end
    if type(st) ~= "table" then return false end
    for i = 1, #growRows do grow[i].label, grow[i].n, grow[i].plus, grow[i].c = T(growRows[i][2]), tonumber(st[growRows[i][1]]) or 0, false, growRows[i][3] end
    grow.lv = tonumber(mon.level)
    return true
  end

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
      -- (the game's own cursor, then its own A)
      if p.id == "box" then deps.tap("a")
      elseif p.id == BALL then
        if field and deps.ball then deps.ball.press() end
      elseif p.id == BACK_KEY then
        if p.field and p.field == field and p.who == (asker or owner or b) then deps.tap("b") end
      elseif p.field and p.field == field and p.who == (asker or owner or b) then
        p.who[field] = p.id
        deps.tap("a")
      end
    end
    if t >= stay + UP then press = nil end
  end

  -- the end's fade, as the game steps its colours (generation 2; 1's covers the window itself)
  local function clearNow(b)
    if gen == 1 then return 1 end
    local B = battleClass()
    local rows, frames, tick = B.EXIT_FADE_ROWS, B.EXIT_FADE_FRAMES, b.captureFade
    if not tick then
      if b.phase == "done" then return 0 end
      if b.phase ~= "fadeout" then return 1 end
      if b.exitFade then rows, frames = b.exitFade.rows, b.exitFade.frames end
      tick = b.fadeTick or 0
    end
    return max(0, 1 - (floor(tick / frames) + 1) / #rows)
  end

  local W = { width = 1e6, height = 1e6 }
  local PAGE, STATP = {}, {}
  local veil, veilAt, sizeW, sizeH = 0, 0, nil, nil
  -- (a thrown ball flies up behind the foe's box, which is over the whole picture: the box all but clears while it passes)
  local away, awayAt, thrown, thrownAt = 0, 0, nil, 0
  local function ballPast(b, t)
    local toss
    if gen == 1 then toss = b.animPlaying and type(b.animName) == "string" and b.animName:find("TOSS", 1, true) and b.animName or nil
    else toss = b.anim and b.anim.animId == "ANIM_THROW_POKE_BALL" and b.anim or nil end
    if toss ~= thrown then thrown, thrownAt = toss, t end
    local over = toss ~= nil and t - thrownAt < 0.75
    local dt = max(0, min(0.1, t - awayAt))
    awayAt = t
    away = over and min(1, away + dt / 0.07) or max(0, away - dt / 0.18)
    return 1 - 0.88 * away
  end
  -- (a step of the cursor: these games make no sound of it, our menus do)
  local selWas, selKey = nil, nil
  local function stepped()
    local list = asker ~= nil
    local key = list and "answer" or panel ~= "text" and panel or nil
    local sel = key and (list and M.sel or ask.sel) or nil
    if key and key == selKey and sel ~= selWas and not press and deps.moved then deps.moved() end
    selWas, selKey = sel, key
  end
  local function step(G, vp, b)
    local t = now()
    if sizeW and (sizeW ~= vp.width or sizeH ~= vp.height) then V.flush() end
    sizeW, sizeH = vp.width, vp.height
    placeOf(b, vp)
    V.numbers = not deps.numbers or deps.numbers()
    local past = ballPast(b, t)
    menuAt = b.phase == "menu" or b.phase == "moveSelect" or b.phase == "moves"
    if menuAt then hits.n = 0 end
    local showFoe, showMe
    if gen == 1 then showFoe, showMe = readOne(b) else showFoe, showMe = readTwo(b) end
    if sawText then readPanel(b) else panel, asker, statsOf, owner = nil, nil, nil, nil end
    local clear, any, s = clearNow(b), false, place.s
    if clear <= 0 then return true end
    -- the foot's page, its top where the Pokémon's back is cut: down to the picture's foot, or the window's, and as much
    -- larger as that leaves room for (no wider than its words need: the rest makes its keys taller)
    local rows = 144 - place.foot
    local cut = place.y + place.foot * s
    local tall = place.bottom - cut
    local kt = place.wide and rows / 48 or 1
    local km = place.wide and kt or rows / 60
    local ks = max(s * km, min(tall / (place.wide and 48 or 60), place.w * s / (place.wide and 224 or 190)))
    local L = PAGE
    L.w, L.ground, L.h, L.y = place.w * s / ks, 0, tall / ks - 6, 0.8
    L.ask = place.wide and not (b.safari or b.demo) and floor(L.w * 0.40) or 0
    -- the ground, under the boxes too: from side to side of the window
    if panel and place.bare then
      K.place(G, place.x, cut, ks, t)
      L.gx, L.gy, L.gw, L.gh = -place.x / ks, 0, (tonumber(vp.width) or 0) / ks, tall / ks
      local ty = boxes[0].nTypes > 0 and not b.safari and boxes[0].types[1]
      V.ground(ty and V.TYPE[ty] or V.TYPE[11], clear, L)
    end
    -- the boxes: a little smaller than the GBA games', on a page of their own
    -- (and by the player's UI scale ; on the 160 wide picture never so big that ours is over our Pokemon, 64 from its left)
    local kb = (place.wide and 0.95 or 0.8) * K.panelScale(vp)
    if not place.wide then kb = min(kb, (place.w - 64) / (V.SIZE.mine[1] + 5)) end
    local pw, foot = place.w / kb, place.foot / kb
    for i = 1, 2 do
      local r = bars[i]
      if r.on then
        any = true
        r.x, r.y = r.foe and 85 or pw - 93, r.foe and 18 or foot - 8
        K.place(G, place.x, r.foe and place.top or place.y, s * kb, t)
        V.bar(r, clear)
      end
    end
    for id = 1, 0, -1 do
      local m = boxes[id]
      if id == 1 and showFoe or id == 0 and showMe then
        any = true
        if m.foe then m.x, m.y = 5 + (m.dx or 0) / kb, 9
        else m.x, m.y = pw - V.SIZE.mine[1] - 5, foot - V.SIZE.mine[2] - 5 end
        K.place(G, place.x, m.foe and place.top or place.y, s * kb, t)
        ageBox(m, t)
        m.a = m.foe and clear * past or clear
        if m.leftAt then V.forget(m) end
        V.box(m, t)
        m.up = m.balls == nil
      elseif m.up then
        -- (no longer the game's to show. Down to nothing: it fainted, and its box goes)
        if m.hp <= 0 or m.hitNow and m.hitNow.on and m.hitNow.to <= 0 then
          any = true
          m.a, m.hp = clear, 0
          K.place(G, place.x, m.foe and place.top or place.y, s * kb, t)
          if not V.leave(m, t) then m.up = false end
        else m.up = false end
      end
    end
    if panel then
      any = true
      local key = panel == "moves" and field or panel
      if key ~= openKey then openKey, openAt = key, t end
      V.clear()
      pressStep(b, t)
      stepped()
      K.place(G, place.x, cut, ks, t)
      local dt = max(0, min(0.1, t - veilAt))
      veilAt = t
      veil = asker and min(1, veil + dt / 0.22) or max(0, veil - dt / 0.16)
      if veil > 0 then
        K.themeHold(true)
        K.vignette(K.R(-place.x / ks, -cut / ks, (tonumber(vp.width) or 0) / ks, (tonumber(vp.height) or 0) / ks), 1.25 * veil * veil * (3 - 2 * veil) * clear)
        K.themeHold(false)
      end
      if panel == "text" then
        local kw = place.wide and ks or ks / 0.8
        W.gameX, W.gameY, W.gameWidth, W.gameHeight, W.scale = place.x, 0, place.w * s, place.bottom, kw
        M.wide, M.high = place.w * s / kw - 4, tall / kw - 6
        if gen == 1 then M.text, M.shown, M.arrow = textOne(b) else M.text, M.shown, M.arrow = textTwo(b) end
        if not asker then askAt = t end
        M.rise, M.fade = max(0, min(1, (t - askAt) / 0.3)), clear
        D.draw(G, W, nil, M, t)
      else
        M.nChoices = 0
        ask.L, ask.kind, ask.a, ask.enter = L, panel, clear, max(0, min(1, (t - openAt) / ENTER))
        ask.pressId, ask.pressK = M.pressId, M.pressK
        ask.ball = panel == "command" and deps.ball and deps.ball.offer() or nil
        if panel == "command" and L.ask > 0 then askLay(L.ask - 19 - (ask.ball and V.BALL_ROOM or 0)) end
        V.menu(ask, t)
      end
      if statsOf and readStats(statsOf) then
        K.place(G, place.x, place.top, s * km, t)
        STATP.w = place.w / km
        V.stats(grow, STATP, t)
      end
    else openKey, veil = nil, 0 end
    if any then shownAt = t end
    return any
  end

  function Bu.frame(G, vp)
    passes, drewHud = 0, false
    local b = seen
    if b and not failed and not ours(b) then b = nil end
    if not b then
      seen, sawHud, sawText = nil, false, false
      if battleOf then
        -- (over: off the stack)
        local list = battleOf.game and battleOf.game.stack and battleOf.game.stack.states
        local there = false
        for i = 1, type(list) == "table" and #list or 0 do if list[i] == battleOf then there = true end end
        if not there then
          battleOf, press = nil, nil
          meet(nil)
        end
      end
      return false
    end
    if b ~= battleOf then
      battleOf, hits.n, press = b, 0, nil
      boxes[0].mon, boxes[1].mon, boxes[0].balls, ask.who = nil, nil, nil, nil
      for i = 0, 1 do
        V.forget(boxes[i])
        boxes[i].up = false
      end
      meet(b)
    end
    local ok, got = pcall(step, G, vp, b)
    seen, sawHud, sawText = nil, false, false
    if not ok then
      failed = true
      if deps.log then deps.log("the game's own battle boxes are back: %s", tostring(got)) end
      return false
    end
    if boxes[1].mon and boxes[1].mon.species then metNow[boxes[1].mon.species] = true end
    return got
  end
  -- (a screen of ours over the whole battle: nothing to draw, still ours when it goes)
  function Bu.rest() passes, seen, sawHud, sawText, drewHud = 0, nil, false, false, false end
  -- (a menu of ours waits for an answer: its presses sound like our menus', src/battle_sounds.lua)
  function Bu.menuUp() return Bu.isUp() and panel ~= nil and (panel ~= "text" or M.nChoices > 0) end
  function Bu.isUp() return not failed and now() - shownAt < FRESH end
  function Bu.taking() return false end

  function Bu.on(name, ev)
    if name ~= "battle.damage_dealt" or type(ev) ~= "table" or not deps.on() then return end
    local n = floor(tonumber(ev.damage) or 0)
    if n <= 0 then return end
    local id
    if gen == 1 then
      -- (API 3's battler has its side)
      local t = ev.target
      id = t and ((t.isPlayer or t.side == "player") and 0 or 1)
    else id = ev.side == "player" and 0 or ev.side == "enemy" and 1 or nil end
    if not id then return end
    if hits.n >= 24 then hits.n = 0 end
    hits.n = hits.n + 1
    local e = hits[hits.n]
    if not e then e = {} hits[hits.n] = e end
    e.id, e.n, e.used, e.crit, e.eff = id, n, false, ev.crit == true, tonumber(ev.typeMult or ev.effectiveness)
    e.type = type(ev.move) == "table" and ev.move.type and Gd.typeId(ev.move.type) or nil
  end

  function Bu.grid(nxt, b, ...)
    if Bu.isUp() and b == battleOf then return true end
    return nxt(b, ...)
  end

  -- ------- by touch: a command, a move, an answer ; the box goes on
  function Bu.pointer(ev)
    if type(ev) ~= "table" then return nil end
    local x, y = tonumber(ev.gameX) or tonumber(ev.x) or 0, tonumber(ev.gameY) or tonumber(ev.y) or 0
    local function at()
      if not (Bu.isUp() and panel) then return nil end
      if panel == "text" then return D.hitAt(x, y) end
      return V.hitAt(x, y)
    end
    if ev.phase == "pressed" then
      local id = at()
      if not id then return nil end
      if press and not press.out then return true end
      if id == "box" and M.nChoices > 0 or id ~= "box" and not field then return true end
      press = { ptr = ev.id, id = id, at = now(), inside = true, field = id ~= "box" and field or nil, who = asker or owner or battleOf }
      if id ~= "box" and deps.haptic then deps.haptic("select") end
      return true
    end
    local p = press
    if not p or p.out or p.ptr ~= ev.id then return nil end
    if ev.phase == "moved" then p.inside = at() == p.id
    elseif ev.phase == "released" then
      if at() == p.id then p.out, p.act = now(), true else press = nil end
    elseif ev.phase == "cancelled" then press = nil end
    return true
  end

  function Bu.state()
    return { up = Bu.isUp(), failed = failed, passes = passes, panel = panel, ask = ask, m = M, boxes = boxes, bars = bars, hits = hits, press = press, veil = veil, place = place, deps = deps, field = field, asker = asker }
  end
  Bu._ = { impl = impl }
  return Bu
end
