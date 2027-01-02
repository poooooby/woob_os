-- A battle's own screen in WoobOS's look (the option `battleUi`, off by default; under Modern Menus): the HP boxes, what
-- the battle says, its commands, moves, whom a move is for, Yes / No and a level's stats, in the player's theme; the boxes wear what the
-- Pokémon has (a burn, a freeze, low HP, a Mega Evolution, Dynamax ...) and take each hit by its type. Drawn by
-- src/apps/battleui_view.lua. FireRed, LeafGreen, Ruby, Sapphire, Emerald.
--
--   Bu = BattleUi(engine, deps)   deps: K, T, view (V), dlg (src/dialogue.lua: how the game's words are read) ; on() ->
--     the option ; omni() -> OmniUI draws the battle ; now() ; tap(btn) ; haptic(kind) ; log(fmt, ...) ;
--     uiMap() -> where WoobleView put the game's picture | nil ; claim(on) its Battle Text Box stands down ; drop() ->
--     rows it lowers the player's boxes ; hud() -> WoobleDex's battleHud | nil ; dynamax(battler) -> shown, gmax (Galar
--     Rising's) ; pad (src/battlepad.lua | nil) ; eff() -> "detailed" | "limited" | "off" ;
--     back() -> the word for a Back key, nil while there's a B to press (src/touchkeep.lua)
--   Bu.wrap()                 once per process (game.ready)
--   Bu.frame(G, vp) -> true   while it draws (the shell: render.hud, nothing else of ours open)
--   Bu.on(name, ev)           the engine's battle events ; Bu.pointer(ev) ; Bu.isUp() ; Bu.state() (tests, drivers)
--
-- THE RULE HERE, as the dialogue boxes': only the drawing is ours. Every number is what the game shows at that moment
-- (its bars run down, its status shows, when it says so). Each of the game's draws is stood in for and says "I'd draw
-- now"; that is what render.hud draws. The game's own is left out only while our frame runs and every one so far went
-- well: a failure, and it's all the game's again for the session. The stand-ins never throw.
-- Since the game's boxes aren't drawn, what other mods hang on them (WoobleDex's badges, chips and marks, Galar
-- Rising's) isn't either: ours come from those mods' exports.

local max, min, floor = math.max, math.min, math.floor
local PASSES = 3
local BALL = 14                   -- (the last Ball's key, as the touch panel numbers it)
local BACK_KEY = 9                -- (B's, for who has only the screen)
local FRESH = 0.5
local HEAL, LEVEL, ENTER = 0.85, 1.1, 0.30
local LOST = 4               -- (seconds a hit shown at the flash waits for the game's bar)
local DOWN, HOLD, UP = 0.05, 0.08, 0.10
local MOST = 7
local TOKEN = "woob_os"           -- (the menu's mode while the game would draw it: none it knows)
-- the condition the game shows (its number) -> the view's
local COND = { [1] = 2, [2] = 5, [3] = 1, [4] = 4, [5] = 3 }
local WORD = { "slp", "psn", "brn", "frz", "par", "psn" }
-- how a hit of a type looks
local FX = { [0] = "star", "star", "ring", "ring", "shards", "shards", "leaf", "ring", "shards", "star", "fire", "water", "leaf",
             "electric", "ring", "shards", "star", "star", "ring" }
-- what the damage between turns looks like: by the condition shown
local BY_COND = { [2] = 3, [6] = 3, [3] = 10 }
local STATS = { { "attack", "ATK" }, { "defense", "DEF" }, { "spAtk", "SPA" }, { "spDef", "SPD" }, { "speed", "SPE" },
                { "accuracy", "ACC" }, { "evasion", "EVA" } }
local GROW = { { "maxHp", "dex.stat.hp", "hp" }, { "atk", "dex.stat.atk", "atk" }, { "def", "dex.stat.def", "def" }, { "spa", "dex.stat.spa", "spa" },
               { "spd", "dex.stat.spd", "spd" }, { "spe", "dex.stat.spe", "spe" } }
local GOLD, PALE, PINK, VIOLET = { 255, 206, 74 }, { 255, 250, 224 }, { 255, 120, 200 }, { 150, 90, 255 }
local EFFWORD = { [4] = "4×", [2] = "2×", [0.5] = "0.5×", [0.25] = "0.25×", [0] = "0×" }

return function(engine, deps)
  local Bu = {}
  local K, T, V, Dg = deps.K, deps.T, deps.view, deps.dlg
  local D = V.dialogue
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c = pcall(f, ...)
    if ok then return a, b, c end
  end
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local function ui() return engine("src.core.game3.battle.ui") end
  local function anim() return engine("src.core.game3.battle.anim") end
  local function message() return engine("src.ui.game3.message") end
  local function choiceMod() return engine("src.ui.game3.choice") end
  local function growth() return engine("src.ui.game3.stat_growth") end

  local failed, inDraw, passes = false, false, 99
  local boxes = {}                -- [0..3]: a box as the view draws it, kept
  local shown = {}                -- [0..3]: the game would have drawn it since our last frame
  local bars = { {}, {} }
  local panel, spoke, asked, grown = nil, false, false, false
  local held, askWords = nil, false
  local hits = { n = 0 }          -- the damage worked out, not shown yet: { id, type, eff, crit, n }
  local shownAt, openAt, openKey, askAt = -10, -10, nil, -10
  local claimed = false
  local elsewhere = false         -- another mod shows this battle its own way, boxes and all
  local press = nil
  local battleOf = nil

  -- ------- may it be ours
  -- (one of the game's own screens over the battle, or something about to cover it that's drawn under render.hud)
  local MENUS = { "summary_menu", "bag_menu", "party_menu", "pokedex", "naming" }
  local function covered(Ui)
    -- (a screen of WoobOS's own growing in over it: ours under it, not the game's old boxes)
    if deps.seeing and deps.seeing() then return false end
    if Ui._mode == "bag" or Ui._mode == "party" then return true end
    for i = 1, #MENUS do
      local m = engine("src.ui.game3." .. MENUS[i])
      if m and m.isOpen and call(m.isOpen) then return true end
    end
    local Rse, Evo, Stack = engine("src.ui.game3.rse.pokedex"), engine("src.ui.game3.evolution_scene"), engine("src.ui.game3.stack")
    if Rse and Rse.active and call(Rse.active) or Evo and Evo.open == true or Stack and Stack.top and call(Stack.top) ~= nil then return true end
    -- (Oak's voice dims the battle, and says it in a box of its own)
    if Ui._oak and (tonumber(Ui._oak.y) or 0) > 0 then return true end
    local BT = engine("src.core.game3.battle_transition")
    return BT ~= nil and BT.isActive ~= nil and call(BT.isActive) and true or false
  end
  local function wanted()
    if elsewhere then return nil end
    if failed or not deps.on() or deps.omni and deps.omni() then return nil end
    local B, Ui = engine("src.core.game3.battle"), ui()
    if not (B and Ui and B.isActive and call(B.isActive) and Ui._st) or Ui._headless then return nil end
    return Ui, Ui._st
  end
  local function ours()
    if passes > PASSES then return false end
    local Ui = wanted()
    if not Ui then return false end
    return not covered(Ui)
  end

  -- ------- words
  local function flat(s) return Dg and Dg._.flat(s, " (M)") or tostring(s or "") end
  local function rom(key)
    local RT = engine("src.core.game3.rom_text")
    return RT and call(RT.plain, key) or nil
  end
  -- (a species' name in its own case ; a nickname as it was given)
  local function named(b, raw)
    local P = engine("src.core.game3.pokemon")
    local sp = P and b.mon and (tonumber(b.species) or call(P.speciesOf, b.mon))
    local own = sp and call(P.name, sp)
    local base = P and b.mon and call(P.name, call(P.speciesOf, b.mon))
    local s = flat(raw)
    if not s or s == "" then s = tostring(raw or "") end
    if (raw == own or raw == base) and T.titled then s = T.titled(s) end
    return s
  end

  -- ------- a box, read as the game would have drawn it
  local function make(id)
    local m = { id = id, foe = id % 2 == 1, types = {}, nTypes = 0, chips = {}, nChips = 0, hp = 0, max = 1, a = 1, at = -10 }
    for i = 1, #STATS do m.chips[i] = { text = "", up = true } end
    boxes[id] = m
    return m
  end
  local function sexOf(mon)
    local g = mon.gender
    local P = engine("src.core.game3.pokemon")
    if g ~= "M" and g ~= "F" and g ~= "U" and P and P.gender then g = call(P.gender, tonumber(mon.species or mon.speciesId), mon.personality) end
    if g ~= "M" and g ~= "F" then return nil end
    -- (Nidoran's own name has it already)
    local sp = tonumber(mon.species or mon.speciesId) or 0
    local nick = tostring(mon.nickname or "")
    if (sp == 29 or sp == 32) and (nick == "" or nick == tostring(mon.name or "")) then return nil end
    return g == "M" and "m" or "f"
  end
  local function condOf(m, p, b)
    local s
    if p and p.displayStatus ~= nil then s = p.displayStatus else s = b.status or b.mon and (b.mon.status or b.mon.status1) end
    if s == m.statusWas and m.statusRead then return end
    m.statusWas, m.statusRead = s, true
    local H = engine("src.core.game3.battle.healthbox")
    local c = COND[tonumber(H and call(H.shownAilment, p, b)) or 0]
    -- (badly poisoned: a darker one)
    if c == 2 and (type(s) == "string" and s:upper():find("TOX", 1, true) or type(s) == "number" and floor(s / 128) % 2 == 1) then c = 6 end
    m.cond, m.wordOf = c, nil
  end
  local function typeId(v)
    if type(v) == "string" then
      local Ty = engine("src.core.game3.battle.types")
      v = Ty and Ty.ID and Ty.ID[v:upper()]
    end
    return tonumber(v)
  end
  local stageWords = {}
  local function stageWord(i, n)
    local k = i * 16 + n
    local s = stageWords[k]
    if not s then
      local b = i > 5 and 3 or 2
      local v = ("%.2f"):format(floor((n >= 0 and (b + n) / b or b / (b - n)) * 100 + 0.5) / 100):gsub("0+$", ""):gsub("%.$", "")
      s = STATS[i][2] .. " " .. v .. "x"
      stageWords[k] = s
    end
    return s
  end
  -- its types, what it has become, its stats raised and lowered: WoobleDex's and Galar Rising's where they are, their
  -- options with them ; else the game's own
  local function marks(m, st, b, ghost)
    local hud = deps.hud and deps.hud()
    m.nTypes, m.nChips, m.mark, m.wear, m.c1, m.c2 = 0, 0, nil, nil, nil, nil
    if ghost then return end
    local State = engine("src.core.game3.battle.state")
    local real = State and call(State.battler, st, m.id) or b
    if hud then
      local ty = hud.types(real)
      for i = 1, ty and min(3, #ty) or 0 do
        m.nTypes = m.nTypes + 1
        m.types[m.nTypes] = typeId(ty[i])
      end
      local ch = hud.chips(real)
      for i = 1, ch and min(#STATS, #ch) or 0 do
        m.nChips = i
        m.chips[i].text, m.chips[i].up = ch[i].text, ch[i].up
      end
    else
      local t1, t2 = typeId(b.type1), typeId(b.type2)
      if t1 and t1 ~= 9 then m.nTypes = 1 m.types[1] = t1 end
      if t2 and t2 ~= 9 and t2 ~= t1 then m.nTypes = m.nTypes + 1 m.types[m.nTypes] = t2 end
      -- (a change is said as the game says it, not when it's worked out: read between turns)
      local B = engine("src.core.game3.battle")
      local keep = m.stages
      if not keep then keep = {} m.stages = keep end
      if B and B._phase == "command" or m.monWas ~= b.mon then
        for i = 1, #STATS do keep[i] = tonumber(type(real.stages) == "table" and real.stages[STATS[i][1]]) or 0 end
      end
      for i = 1, #STATS do
        local n = max(-6, min(6, keep[i] or 0))
        if n ~= 0 then
          m.nChips = m.nChips + 1
          local c = m.chips[m.nChips]
          c.text, c.up = stageWord(i, n), n > 0
        end
      end
    end
    local t1, t2 = V.TYPE[m.types[1]], V.TYPE[m.types[2]]
    local mk = hud and hud.mark(real)
    if mk then
      m.mark = mk.label
      if mk.label == "TERA" then
        local c = V.TYPE[typeId(mk.type)]
        -- (Stellar: no one type)
        m.wear, m.c1, m.c2 = "tera", c or VIOLET, c or PINK
      elseif mk.label == "ULTRA" then m.wear, m.c1, m.c2 = "mega", GOLD, PALE
      else m.wear, m.c1, m.c2 = "mega", t1 or VIOLET, t2 or t1 or PINK end
    end
    if deps.dynamax then
      local on, gmax = deps.dynamax(real)
      if on then m.mark, m.wear, m.c1, m.c2 = gmax and "G-MAX" or "DYNAMAX", "dynamax", nil, nil end
    end
    if hud and hud.zPower and hud.zPower(real) then m.mark, m.wear, m.c1, m.c2 = m.mark or "Z-POWER", "zpower", GOLD, PALE end
  end

  local function takeBox(side, b, opts)
    if not (inDraw and b and ours()) then return false end
    local Ui = ui()
    local st = Ui._st
    local id = side == "player" and 0 or side == "enemy" and 1 or tonumber(side)
    if not id or id < 0 or id > 3 then return false end
    local m = boxes[id] or make(id)
    local A, State, H = anim(), engine("src.core.game3.battle.state"), engine("src.core.game3.battle.healthbox")
    local stage = A.stage and A.stage()
    local tbl = stage and stage.healthbox
    local hb = tbl and (tbl[id] or tbl[id == 0 and "player" or id == 1 and "enemy" or id]) or nil
    if hb and hb.visible == false then return true end
    local double = st.double and true or false
    local ox = (hb and tonumber(hb.ox) or 0) + (opts and tonumber(opts.ox) or 0)
    local oy = (double and hb and tonumber(hb.oy) or 0) + (opts and tonumber(opts.oy) or 0)
    m.slim = double
    if double then
      local c = H.center(st, id)
      m.x, m.y = c.x - 32 + ox + (m.foe and 1 or 0), c.y - 13 + oy
    elseif m.foe then m.x, m.y = 8 + ox, 14 + oy
    else m.x, m.y = 126 + ox, 71 + oy end
    if not m.foe and deps.drop then m.y = m.y + deps.drop() end
    shown[id] = true
    if st.safari and id == 0 then
      local n = st.safariState and tonumber(st.safariState.balls) or 0
      if not m.balls then
        local s = flat(rom("gText_SafariBalls") or rom("BattleText_SafariBalls") or "")
        m.name = s ~= "" and (T.titled and T.titled(s) or s) or "Safari Balls"
      end
      m.balls, m.lv, m.sex, m.cond, m.tag, m.hp, m.max = max(0, n), nil, nil, nil, nil, 1, 1
      m.nTypes, m.nChips, m.wear, m.mark, m.raw, m.monWas = 0, 0, nil, nil, nil, nil
      return true
    end
    m.balls = nil
    local p = A.present(id)
    local raw = State.displayName(b)
    local ghost = false
    if m.foe and st.ghostBattle and raw == rom("gText_Ghost") then
      if p and p.ghostUnveiled then raw = call(engine("src.core.game3.pokemon").name, b.species) or raw else ghost = true end
    end
    if raw ~= m.raw or m.monWas ~= b.mon or m.speciesWas ~= b.species then
      m.name = named(b, raw)
      m.sex = not ghost and b.mon and sexOf(b.mon) or nil
      m.caught = m.foe and call(H.shouldShowCaughtMarker, st, b) == true
      m.statusRead = false
    end
    marks(m, st, b, ghost)
    if m.leftAt then V.forget(m) end
    if m.monWas ~= b.mon then
      if m.hitNow then m.hitNow.on = false end
      m.hit, m.heal, m.level, m.hitAt, m.healAt, m.levelAt, m.lvWas, m.ghost = nil, nil, nil, nil, nil, nil, nil, nil
    end
    m.raw, m.monWas, m.speciesWas = raw, b.mon, b.species
    condOf(m, p, b)
    local code = T.code and T.code() or "en"
    if m.wordOf ~= code then m.wordOf, m.condWord = code, m.cond and T("sum.status." .. WORD[m.cond]) or nil end
    m.tag = nil
    if not m.cond and b.modStatus then
      local MB = engine("src.core.game3.battle.mod_registries")
      if m.modWas ~= b.modStatus then m.modWas, m.modWord = b.modStatus, tostring(MB and MB.label and call(MB.label, b.modStatus) or ""):upper() end
      if m.modWord ~= "" then m.tag = m.modWord end
    end
    local _, hp, top = A.displayHpRatio(id, b)
    m.hp, m.max = tonumber(hp) or 0, max(1, tonumber(top) or 1)
    m.lv = floor(tonumber(p and p.displayLevel or b.mon and b.mon.level) or 1)
    if m.lvWas and m.lv > m.lvWas then m.levelAt = now() end
    m.lvWas = m.lv
    V.watch(m, b.mon, st, now())
    m.exp = id == 0 and not double and A.displayExpRatio and A.displayExpRatio("player", b) or nil
    return true
  end

  -- ------- the commands, the moves
  local ask = { sel = 1, labels = { "", "", "", "" }, ask = {}, askSize = 8.4, moves = {}, n = 0, kind = nil, targets = {} }
  for i = 1, 4 do ask.moves[i], ask.targets[i] = { name = "", pp = "", type = 0 }, {} end
  local askText, askLang = nil, nil
  local team = {}
  local function active(Ui, st)
    local State = engine("src.core.game3.battle.state")
    return st.double and State and call(State.battler, st, Ui._active or 0) or st.player
  end
  -- what the game asks over its commands
  local function question(Ui, st, moves)
    local Text, Prof = engine("src.core.game3.battle.battle_text"), engine("src.core.game3.battle.profile")
    if moves then return rom("gText_BattleSwitchWhich") end
    local who = active(Ui, st)
    if ask.forMon == (who and who.mon) and ask.forSt == st and ask.said then return ask.said end
    local s
    if st.safari then s = call(Text.get, Prof.of(st).strings.safariPrompt, { playerName = st.playerName })
    elseif st.oldManTutorial then s = call(Text.get, "gText_WhatWillOldManDo")
    elseif st.kinds and st.kinds.tutorial == "wally" then s = call(Text.get, "gText_WhatWillWallyDo")
    else s = call(Text.get, "gText_WhatWillPkmnDo", { active = who, trainer = not st.wild }) end
    ask.forMon, ask.forSt, ask.said = who and who.mon, st, tostring(s or "")
    return ask.said
  end
  local sig = {}
  local function readMoves(Ui, st)
    local who = active(Ui, st)
    local mon = who and who.mon
    if not mon then ask.n = 0 return end
    local eff, code, same = deps.eff and deps.eff() or "off", T.code and T.code() or "en", nil
    local foe = st.enemy
    same = sig.mon == mon and sig.eff == eff and sig.code == code and sig.foe == (foe and foe.mon) and sig.foeSp == (foe and foe.species)
    for i = 1, 4 do
      local mv, pp = mon.moves and mon.moves[i] or false, mon.pp and mon.pp[i] or false
      if sig[i] ~= mv or sig[i + 4] ~= pp then same = false end
      sig[i], sig[i + 4] = mv, pp
    end
    if same then return end
    sig.mon, sig.eff, sig.code, sig.foe, sig.foeSp = mon, eff, code, foe and foe.mon, foe and foe.species
    local Moves, State = engine("src.core.game3.battle.moves"), engine("src.core.game3.battle.state")
    -- (the only one there, or both)
    local one, two = foe, nil
    if st.double then
      one = nil
      for id = 1, 3, 2 do
        if call(State.isAlive, st, id) then
          if one then two = State.battler(st, id) else one = State.battler(st, id) end
        end
      end
    end
    ask.n = 0
    for i = 1, 4 do
      local mv = mon.moves and mon.moves[i]
      local v = ask.moves[i]
      v.none = not mv or mv == 0 or mv == ""
      if not v.none then
        local def = call(Moves.get, mv)
        local s = flat(tostring(call(Moves.displayName, mv) or "")) or ""
        v.none = s == "-" or s == ""
        v.name = T.titled and T.titled(s) or s
        v.type = def and typeId(call(Ui.moveTypeOf, mon, i, def)) or 0
        local pp = mon.pp and tonumber(mon.pp[i]) or 0
        v.pp = "PP " .. pp .. "/" .. (mon.maxPp and tonumber(mon.maxPp[i]) or def and tonumber(def.pp) or pp)
        v.eff = nil
        if eff ~= "off" and one and deps.pad then
          v.eff = deps.pad.effect(st, who, i, def, one)
          if two and deps.pad.effect(st, who, i, def, two) ~= v.eff then v.eff = nil end
          v.effWord = eff == "detailed" and EFFWORD[v.eff] or nil
        end
        V.tell(v, def and deps.class and deps.class(st, who, mv, v.type, def.power), def and def.power, def and def.accuracy)
        ask.n = i
      end
    end
  end

  -- whom a move is for: made anew with each one aimed, and a few times a second
  local aimOf, aimAt = nil, -10
  local function readAims(Ui, st)
    local t = now()
    if aimOf == Ui._target and t - aimAt < 0.2 and t >= aimAt then return end
    aimOf, aimAt = Ui._target, t
    deps.pad.aims(Ui, st, active(Ui, st), ask.targets)
    local full = deps.eff and deps.eff() == "detailed"
    for i = 1, 4 do ask.targets[i].word = full and EFFWORD[ask.targets[i].k] or nil end
  end

  -- ------- what's said: its page, read once
  local EMPTY = { lines = { { n = 0, runs = {} } }, n = 0, skip = 0 }
  EMPTY.book = { EMPTY }
  local function pageOf(s)
    local FF = engine("src.ui.game3.frlg_font")
    local list = Dg._.letters(s, FF.COLOR.WHITE)
    return list and Dg._.lay(list, 0) or nil
  end
  local pagesOf, book, unread = nil, nil, false
  local function readMessage(Msg)
    local pages = Msg._pages
    if not pages then return false end
    if pages == pagesOf then return not unread end
    pagesOf, book, unread = pages, {}, false
    for i = 1, #pages do
      local p = pageOf(pages[i])
      if not p then unread = true return false end
      book[i], p.book = p, book
    end
    return true
  end
  local promptOf, promptPage = nil, nil
  local function promptText(s)
    if promptOf ~= s then
      promptOf, promptPage = s, pageOf(s) or EMPTY
      if promptPage ~= EMPTY then promptPage.book = { promptPage } end
    end
    return promptPage
  end

  local function takePanel(mode)
    panel, held, askWords = nil, nil, false
    if not (inDraw and ours()) then return false end
    local Ui, Msg = ui(), message()
    -- (words only the game can draw: its own box, whole)
    if Msg and Msg.open and Msg._frame == "battle" and not readMessage(Msg) then return false end
    if Msg and Msg.open and Msg._frame ~= "battle" then return false end
    panel = "text"
    local m = Ui._mode
    if m == "menu" or m == "moves" or m == "target" and Ui._target then
      panel, held = m == "menu" and "command" or m, m
      ask.target = m == "target" and Ui._target and not Ui._target.hidden and Ui._target.cursor or nil
      if panel == "command" then
        local words = deps.pad and deps.pad.words(Ui._st.safari) or ask.labels
        for i = 1, 4 do ask.labels[i] = words[i] or "" end
        ask.sel, ask.from = Ui._menuIndex or 1, nil
        ask.safari = Ui._st.safari and true or false
        -- (POKéMON shows how the party is)
        ask.party = not ask.safari and deps.pad and team or nil
        if ask.party then
          local list = Ui._st.playerParty
          for i = 1, 6 do team[i] = deps.pad.status(list and list[i]) or false end
        end
        askText = question(Ui, Ui._st, false)
        -- (a double battle's second Pokemon: back to the first one's turn)
        local b = Ui._st
        ask.back = Ui._active == 2 and b and b.double and not (b.absent and b.absent[0]) and not b.multi and deps.back and deps.back() or nil
      elseif panel == "target" then
        ask.back, ask.sel = deps.back and deps.back() or nil, deps.pad.SPOT_OF[Ui._target.cursor] or 1
        readAims(Ui, Ui._st)
      else
        ask.back = deps.back and deps.back() or nil
        ask.sel, ask.from = Ui._swap and Ui._swap.cursor + 1 or Ui._moveIndex or 1, Ui._swap and Ui._moveIndex or nil
      end
      Ui._mode = TOKEN
    else
      -- (the touch panel has the commands: the question alone)
      local up = deps.pad and deps.pad.asks and deps.pad.asks()
      if up then askWords = question(Ui, Ui._st, up == "moves" and Ui._swap ~= nil) or false end
    end
    return true
  end
  local function putBack()
    local Ui = ui()
    if Ui and Ui._mode == TOKEN then Ui._mode = held or "none" end
    held = nil
  end

  -- ------- the answers
  local C = { list = nil, gen = nil, ok = false }
  local M = { infos = {}, nInfos = 0, choices = {}, nChoices = 0, base = 0, nShow = 0, sel = 0, cols = 1, shown = 0,
              enter = 1, rise = 1, fade = 1, pressK = 0, high = 42, foot = 2.8, wide = 236 }
  local function takeChoice(Ch)
    if not (panel and Ch.active and type(Ch.options) == "table" and #Ch.options > 0) then return false end
    -- (on the touch panel: its buttons)
    if deps.pad and deps.pad.isUp() then return true end
    if not ours() then return false end
    if C.list ~= Ch.options or C.gen ~= Ch.generation then
      C.list, C.gen, C.ok = Ch.options, Ch.generation, true
      press = nil
      for i = 1, #Ch.options do
        local s = Dg._.flat(Ch.options[i], " (M)")
        if not s then C.ok = false end
        M.choices[i] = s or ""
      end
    end
    if not C.ok then return false end
    asked = true
    return true
  end

  -- ------- a hit, a cure: from the game's bar starting to move
  -- (early: at the Pokémon's flash; the game's bar starts only when that's over, and is then the same hit)
  local function takeHit(id, from, to, early)
    local m = boxes[id]
    if not m or not (from and to) or from == to then return end
    local t = now()
    local was = m.hitNow
    if not early and was and was.early and was.on and was.from == from and was.to == to then
      was.early = false
      return
    end
    if to > from then
      m.healAt, m.hitAt = t, nil
      V.mend(m, to - from)
      if m.hitNow then m.hitNow.on = false end
      return
    end
    local n = floor(from + 0.5) - floor(to + 0.5)
    if n <= 0 then return end
    local h = m.hitNow
    if not h then h = {} m.hitNow = h end
    local ty, eff, crit
    h.move = false
    -- (the first of its hits worked out and not shown that took as much, or felled it)
    for i = 1, hits.n do
      local e = hits[i]
      if e.id == id and not e.used and (e.n == n or to <= 0 and e.n >= n) then ty, eff, crit, e.used, h.move = e.type, e.eff, e.crit, true, true break end
    end
    ty = ty or BY_COND[m.cond or 0]
    h.fx, h.c1, h.c2 = FX[ty or 0] or "star", V.TYPE[ty or 0] or V.TYPE[0], PALE
    h.n, h.from, h.to, h.crit = n, from, to, crit
    h.word = eff and (eff >= 20 and T("touch.super") or eff > 0 and eff < 10 and T("touch.weak")) or nil
    h.eff = eff
    V.weigh(h, m.max or from, eff, ty, not eff and BY_COND[m.cond or 0] ~= nil)
    h.on, h.early, h.at = true, early or false, t
    m.hitAt, m.healAt = t, nil
    if m.ghost == nil or m.ghost < from then m.ghost = from end
  end
  -- the Pokémon flashes: what its bar is about to go down by, from the steps that follow (a substitute's: nothing)
  local function takeFlash(id)
    local Q = engine("src.core.game3.battle.anim_seq")
    local steps, at = Q and Q._steps, Q and tonumber(Q._i)
    local d = steps and at and steps[at + 1]
    if not (d and d.kind == "hp" and type(d.data) == "table") then return end
    d = d.data
    local A = anim()
    if A and call(A.idOf, d.battler or d.side) == id then
      local from, to = tonumber(d.from), tonumber(d.to)
      if from and to and to < from then takeHit(id, from, to, true) end
    end
  end
  function Bu.on(name, ev)
    if name ~= "battle.damage_dealt" or type(ev) ~= "table" or not deps.on() then return end
    local n, id = floor(tonumber(ev.damage) or 0), tonumber(ev.targetId)
    if n <= 0 or not id or ev.substitute then return end
    if hits.n >= 24 then hits.n = 0 end
    hits.n = hits.n + 1
    local e = hits[hits.n]
    if not e then e = {} hits[hits.n] = e end
    local mv = ev.move
    e.id, e.n, e.used, e.crit, e.eff = id, n, false, ev.crit == true, tonumber(ev.effectiveness)
    e.type = type(mv) == "table" and typeId(mv.gen3Type or mv.type) or nil
  end

  -- ------- the game's draws, stood in for
  local function guard(f, ...)
    if failed then return false end
    local ok, got = pcall(f, ...)
    if ok then return got end
    failed = true
    putBack()
    if deps.log then deps.log("the game's own battle boxes are back: %s", tostring(got)) end
    return false
  end
  local function takeMessage(Msg)
    if not (panel and Msg.open and Msg._frame == "battle" and readMessage(Msg)) then return false end
    spoke = true
    return true
  end
  local function takeBar(x, y, balls, ox, foe, opts)
    if not (inDraw and ours()) then return false end
    local b = bars[foe and 2 or 1]
    b.on, b.x, b.y, b.ox, b.balls, b.opts, b.foe = true, tonumber(x) or 0, tonumber(y) or 0, tonumber(ox) or 0, balls, opts, foe and true or false
    if not foe and deps.drop then b.y = b.y + deps.drop() end
    return true
  end
  local function takeStats(S)
    if not (panel and S._open and ours()) then return false end
    grown = true
    return true
  end

  local impl = {}
  function impl.uiDraw(o, ...)
    passes = passes + 1
    inDraw, panel = true, nil
    local ok, err = pcall(o, ...)
    inDraw = false
    putBack()
    if not ok then error(err, 0) end
  end
  function impl.box(o, ...)
    if guard(takeBox, ...) then return end
    return o(...)
  end
  function impl.panel(o, ...)
    if guard(takePanel, ...) then return end
    return o(...)
  end
  -- (its menus' frames: not on ours)
  function impl.frames(o, ...)
    if inDraw and panel then return end
    return o(...)
  end
  -- (called right after the menus: the menu's mode given back)
  function impl.dim(o, ...)
    if held == "moves" then guard(readMoves, ui(), ui()._st) end
    putBack()
    return o(...)
  end
  -- (whom a move is for: a direction goes where it points among our keys)
  function impl.input(o, input, ...)
    local Ui = ui()
    if panel == "target" and Ui._mode == "target" and Ui._target and input and input.wasPressed and Bu.isUp() and not deps.pad.isUp()
      and not (input:wasPressed("a") or input:wasPressed("b")) then
      local dir = deps.pad.dirOf(input)
      if dir then
        deps.pad.aimTo(Ui, ask.targets, dir)
        return true
      end
    end
    return o(input, ...)
  end
  function impl.message(o, ...)
    if panel and guard(takeMessage, message()) then return end
    return o(...)
  end
  function impl.choice(o, ...)
    if panel and guard(takeChoice, choiceMod()) then return end
    return o(...)
  end
  function impl.bar(o, ...)
    if guard(takeBar, ...) then return end
    return o(...)
  end
  function impl.stats(o, ...)
    if panel and guard(takeStats, growth()) then return end
    return o(...)
  end
  function impl.blink(o, side, ...)
    if not failed and deps.on() then
      local A = anim()
      local id = A and call(A.idOf, side)
      if id then pcall(takeFlash, id) end
    end
    return o(side, ...)
  end
  function impl.tween(o, side, from, to, ...)
    if not failed and deps.on() then
      local A = anim()
      local id = A and call(A.idOf, side)
      if id then pcall(takeHit, id, tonumber(from), tonumber(to)) end
    end
    return o(side, from, to, ...)
  end

  function Bu.wrap()
    local Ui, H, Chrome, A, Msg, Ch = ui(), engine("src.core.game3.battle.healthbox"), engine("src.ui.game3.battle_chrome"), anim(), message(), choiceMod()
    if not (Ui and Ui.draw and Ui.voiceoverDim and H and H.draw and Chrome and Chrome.drawPanel and A and Msg and Ch) then return false end
    local slot = Ui.__woobOsBattleUi
    if not slot then
      slot = {}
      Ui.__woobOsBattleUi = slot
      local function around(mod, name, method)
        local inner = mod and mod[name]
        if type(inner) ~= "function" then return end
        mod[name] = function(...) return slot.impl[method](inner, ...) end
      end
      around(Ui, "draw", "uiDraw")
      around(Ui, "drawMenuFrames", "frames")
      around(Ui, "voiceoverDim", "dim")
      around(Ui, "handleInput", "input")
      around(H, "draw", "box")
      around(Chrome, "drawPanel", "panel")
      around(Chrome, "drawPartyBar", "bar")
      around(A, "tweenHp", "tween")
      around(A, "blinkMon", "blink")
      around(Msg, "draw", "message")
      around(Ch, "draw", "choice")
      around(growth(), "draw", "stats")
    end
    slot.impl = impl
    return true
  end

  -- ------- the frame
  local W = { width = 1e6, height = 1e6, gameX = 0, gameY = 0, gameWidth = 240, gameHeight = 160, scale = 1 }
  -- where the game's 240 x 160 is on the window: the left, the top (of the boxes above `split`, too), a row's size
  local place = { x = 0, y = 0, topY = 0, split = -1, s = 1 }
  -- (the renderer makes a table each time it's asked: kept until one of its measures changes, or half a second)
  local rects = { at = -10 }
  local function rectsOf(R, vp, t)
    local up, uw, uh = call(R.uiScale, R), call(R.uiSize, R)
    if rects.r == nil or rects.w ~= vp.width or rects.h ~= vp.height or rects.up ~= up or rects.uw ~= uw or rects.uh ~= uh
      or rects.fill ~= R.uiFill or t < rects.at or t - rects.at >= 0.5 then
      rects.w, rects.h, rects.up, rects.uw, rects.uh, rects.fill, rects.at = vp.width, vp.height, up, uw, uh, R.uiFill, t
      rects.r = call(R.frameRects, R)
    end
    return rects.r
  end
  function Bu.rects(vp)
    local R = engine("src.render.Renderer")
    return R and R.frameRects and rectsOf(R, vp, now()) or nil
  end
  local function placeOf(vp)
    local map = deps.uiMap and deps.uiMap()
    if map and tonumber(map.x) and tonumber(map.sx) then
      place.x, place.y, place.s = map.x, map.y, map.sx
      place.bare = false
      -- (the battle's curtain: across WoobleView's whole view, or where the picture is)
      place.winBottom = map.winSerial and map.winSerial == map.serial and tonumber(map.winBottom) or nil
      place.topY, place.split = map.banded and tonumber(map.topY) or map.y, map.banded and tonumber(map.split) or -1
      return
    end
    place.bare = true
    place.winBottom = nil
    local r = Bu.rects(vp)
    if type(r) == "table" and tonumber(r.uox) and tonumber(r.uoy) and tonumber(r.Ux) then place.x, place.y, place.s = r.uox, r.uoy, r.Ux
    else place.x, place.y, place.s = tonumber(vp.gameX) or 0, tonumber(vp.gameY) or 0, tonumber(vp.scale) or 1 end
    place.topY, place.split = place.y, -1
  end
  function Bu.placeOf(vp)
    placeOf(vp)
    return place
  end
  local function onto(G, y, t)
    K.place(G, place.x, y < place.split and place.topY or place.y, place.s, t)
  end
  -- a Pokémon's box, a little smaller than the game's so more of the scene shows: drawn in from its own corner (a foe's
  -- top left, ours bottom right) ; never so high that the marks on its top edge leave the window
  -- (boxK: the player's UI scale ; two a side are PAIR apart, and that with it: the foes' lower one (past the upper's marks), our upper one)
  local MARKS, SMALL, SLIM, PAIR = 8.5, 0.84, 0.90, 25
  local boxK = 1
  local function ontoBox(G, m, t)
    local k, s = (m.slim and SLIM or SMALL) * boxK, place.s
    local z = m.slim and V.SIZE.slim or m.foe and V.SIZE.foe or V.SIZE.mine
    local ax, ay = m.foe and m.x or m.x + z[1], m.foe and m.y or m.y + z[2]
    local oy = max(m.y + 10 < place.split and place.topY or place.y, m.foe and (MARKS * k - m.y) * s or -1e6)
    if m.slim and m.foe == (m.id >= 2) then oy = oy + (m.foe and PAIR + MARKS * SLIM or -PAIR) * (boxK - 1) * s end
    K.place(G, place.x + ax * (1 - k) * s, oy + ay * (1 - k) * s, s * k, t)
    -- (where it is on the window: a move's target is picked by a tap on it)
    local r = m.rect or { 0, 0, 0, 0 }
    m.rect = r
    r[1], r[2], r[3], r[4] = K.X(m.x), K.Y(m.y), z[1] * s * k, z[2] * s * k
  end

  local function ageBox(m, t)
    local h = m.hitNow
    -- (the bar goes down at the hit's own speed; the game's own always takes the same. Never past where the game's stops)
    -- (its bar never came: a battle ended under it)
    if h and h.on and h.early and t - (h.at or t) > LOST then h.on = false end
    if h and h.on then
      local k = (t - h.at) / h.fall
      -- (the bar's trailing end goes down with the game's own, which comes after the flash)
      if m.ghost then m.ghost = min(m.ghost, max(h.to, m.hp)) end
      if k < 1 then m.hp = h.from + (h.to - h.from) * V.fallen(h, k)
      elseif m.hp <= h.to + 0.01 then h.on = false
      else m.hp = h.to end
    end
    if m.hitAt then
      local u = (t - m.hitAt) / h.life
      if u >= 0 and u < 1 then
        h.u, m.hit = u, h
      else m.hitAt, m.hit = nil, nil end
    else m.hit = nil end
    -- (the bar's trailing end: held through the hit, then down after it)
    if m.ghost then
      if m.ghost <= m.hp then m.ghost = nil
      elseif not m.hitAt and not (h and h.on) then m.ghost = max(m.hp, m.ghost - m.max * min(0.1, max(0, t - m.at)) * 1.6) end
    end
    local u = m.healAt and (t - m.healAt) / HEAL
    m.heal = u and u >= 0 and u < 1 and u or nil
    if not m.heal then m.healAt = nil end
    u = m.levelAt and (t - m.levelAt) / LEVEL
    m.level = u and u >= 0 and u < 1 and u or nil
    if not m.level then m.levelAt = nil end
    m.at = t
  end

  local grow = {}
  for i = 1, 6 do grow[i] = {} end
  local function drawStats()
    local S = growth()
    local one = S._page == 1
    for i = 1, 6 do
      local k, r = GROW[i][1], grow[i]
      local new = tonumber(S._newStats and S._newStats[k]) or 0
      r.label, r.plus, r.c = T(GROW[i][2]), one, GROW[i][3]
      r.n = one and new - (tonumber(S._oldStats and S._oldStats[k]) or 0) or new
    end
    grow.lv = tonumber(S._mon and S._mon.level)
    V.stats(grow, nil, now())
  end

  -- what's asked, in as many lines as it takes beside the commands
  local askKey = nil
  local askRoom = nil
  local function askLay()
    local key = askText
    local room = 84 - (ask.ball and V.BALL_ROOM or 0)
    if askKey == key and askLang == K.textScale() and askRoom == room then return end
    askKey, askLang, askRoom = key, K.textScale(), room
    local s = tostring(flat(key or "") or ""):gsub("%s+", " ")
    local size = 8.4
    for _ = 1, 6 do
      local n, line = 0, ""
      for w in s:gmatch("%S+") do
        local more = line == "" and w or line .. " " .. w
        if line ~= "" and K.width(more, size) > room then
          n = n + 1
          ask.ask[n], line = line, w
        else line = more end
      end
      n = n + 1
      ask.ask[n] = line
      for i = #ask.ask, n + 1, -1 do ask.ask[i] = nil end
      local wide = 0
      for i = 1, n do wide = max(wide, K.width(ask.ask[i], size)) end
      if n <= (size > 7 and 2 or 3) and wide <= room + 1 then break end
      size = size - 0.7
    end
    ask.askSize = size
  end

  local function arrow(Msg)
    if not Msg._waiting or Msg._held or Msg._noArrow then return false end
    local more = (Msg._page or 1) < #(Msg._pages or {})
    local Chrome = engine("src.ui.game3.chrome")
    local spec = Chrome and call(Chrome.arrowSpec)
    if spec then return not Msg._autoScroll and (spec.lastPage or more or not Msg._stay) and true or false end
    return not Msg._stay or more
  end
  local function pressStep(t)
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
      local Ui, Ch = ui(), choiceMod()
      if p.id == "box" then deps.tap("a")
      elseif p.kind == "choice" then
        if asked and Ch.active and Ch.options == p.list and p.id <= #Ch.options then Ch.cursor = p.id deps.tap("a") end
      elseif p.kind == panel then
        if p.id == BALL then deps.ball.press()
        elseif p.id == BACK_KEY then deps.tap("b")
        elseif p.kind == "command" then Ui._menuIndex = p.id deps.tap("a")
        elseif p.kind == "target" then
          -- (a key, or the Pokemon's own box)
          local v = Ui._mode == "target" and Ui._target and ask.targets[p.id]
          if v and v.on then
            Ui._target.cursor = v.id
            deps.tap("a")
          end
        elseif Ui._mode == "moves" then
          if Ui._swap then Ui._swap.cursor = p.id - 1 else Ui._moveIndex = p.id end
          deps.tap("a")
        end
      end
    end
    if t >= stay + UP then press = nil end
  end

  -- a question over the battle: the scene behind it dimmed, darker to the window's edges, the words and answers left
  -- bright (not the touch panel's: its answers aren't over the scene)
  local veil, veilAt = 0, 0
  local function dimScene(vp, t, clear)
    local dt = max(0, min(0.1, t - veilAt))
    veilAt = t
    veil = asked and min(1, veil + dt / 0.22) or max(0, veil - dt / 0.16)
    if veil <= 0 or clear <= 0 then return end
    local s = place.s
    K.themeHold(true)
    K.vignette(K.R(-place.x / s, -place.y / s, (tonumber(vp.width) or 0) / s, (tonumber(vp.height) or 0) / s), 1.25 * veil * veil * (3 - 2 * veil) * clear)
    K.themeHold(false)
  end
  -- the battle's curtain as it opens: the game drew its black bars under ours, so the lower one goes over the text box
  -- again (nothing of ours is up yet under the upper one)
  local function curtain(G)
    local A = anim()
    local stage = A and A.stage and call(A.stage)
    local win = stage and stage.win0
    if not win then return end
    local bottom = place.winBottom or place.y + (tonumber(win[2]) or 160) * place.s
    local foot = place.y + 160 * place.s
    G.setColor(0, 0, 0, 1)
    if bottom < foot then G.rectangle("fill", place.x, bottom, 240 * place.s, foot - bottom) end
    G.setColor(1, 1, 1, 1)
  end
  -- a ball thrown at a foe flies up behind its box, which is drawn over the whole picture: the box all but clears while
  -- it passes, wherever the scene has it (WoobleView, a 3D battle), and is back by the time it opens
  local away, awayAt = 0, 0
  local function ballPast(t)
    local A = anim()
    local stage = A and A.stage and call(A.stage)
    local b = stage and stage.ball
    local over = b and b.visible and b.side == "enemy" and (tonumber(b.x) or 999) < 150
    local dt = max(0, min(0.1, t - awayAt))
    awayAt = t
    away = over and min(1, away + dt / 0.07) or max(0, away - dt / 0.18)
    return 1 - 0.88 * away
  end
  local sizeW, sizeH = nil, nil
  local function step(G, vp)
    local t = now()
    V.numbers = not deps.numbers or deps.numbers()
    local past = ballPast(t)
    if sizeW and (sizeW ~= vp.width or sizeH ~= vp.height) then V.flush() end
    sizeW, sizeH = vp.width, vp.height
    placeOf(vp)
    boxK = K.panelScale(vp)
    local F = engine("src.ui.game3.fade")
    local clear = 1 - max(0, min(1, (F and tonumber(F.t) or 0) / 16))
    local any = false
    -- (sliding in from the picture's sides: never over what's beside it)
    if place.bare then G.setScissor(max(0, place.x), 0, 240 * place.s, max(1, tonumber(vp.height) or 0)) end
    for i = 1, 2 do
      local b = bars[i]
      if b.on and clear > 0 then
        onto(G, b.y, t)
        V.bar(b, clear)
        any = true
      end
    end
    -- (the ones behind first, as the game has them)
    for id = 3, 0, -1 do
      local m = boxes[id]
      if m and shown[id] then
        any = true
        ontoBox(G, m, t)
        ageBox(m, t)
        m.a, m.aim = m.foe and clear * past or clear, panel == "target" and ask.target == id
        V.box(m, t)
        m.up = m.balls == nil
      elseif m and m.up then
        -- (no longer the game's to show. Down to nothing: it fainted, its bar runs out and its box goes)
        if m.hp <= 0 or m.hitAt and m.hitNow and m.hitNow.to <= 0 then
          any = true
          m.a, m.aim, m.hp = clear, false, 0
          ontoBox(G, m, t)
          if not m.leftAt then ageBox(m, t) end
          if not m.leftAt and (m.hp > 0 or m.hit and m.hit.u * m.hit.life < m.hit.fall + 0.12) then V.box(m, t)
          elseif clear <= 0 or not V.leave(m, t) then
            V.forget(m)
            m.up = false
          end
        else m.up = false end
      end
    end
    if place.bare then G.setScissor() end
    if panel then
      any = true
      if panel ~= openKey then openKey, openAt = panel, t end
      K.place(G, place.x, place.y, place.s, t)
      V.clear()
      pressStep(t)
      if place.bare then
        local st = ui()._st
        V.ground(not st.safari and st.player and V.TYPE[typeId(st.player.type1) or 0] or V.TYPE[11], clear)
      end
      dimScene(vp, t, clear)
      if panel == "text" or asked then
        W.gameX, W.gameY, W.gameWidth, W.gameHeight, W.scale = place.x, place.y, 240 * place.s, 160 * place.s, place.s
        local Msg = message()
        M.text, M.arrow, M.shown = EMPTY, false, 0
        if spoke then
          M.text = book[Msg._page or 1] or EMPTY
          M.shown = Msg._waiting and M.text.n + 1 or max(0, tonumber(Msg._revealed) or 0)
          M.arrow = arrow(Msg)
        elseif askWords then M.text, M.shown = promptText(askWords), 1e6 end
        if asked then
          local Ch = choiceMod()
          local n = #Ch.options
          M.nChoices, M.sel, M.cols = n, Ch.cursor, Ch.cols or 1
          M.yesno = Ch.kind == "yesno"
          M.nShow = M.cols > 1 and n or min(n, MOST)
          M.base = M.cols > 1 and 0 or max(0, min(n - M.nShow, max(M.sel - M.nShow, min(M.base, M.sel - 1))))
        else
          M.nChoices, M.nShow, M.base = 0, 0, 0
          askAt = t
        end
        M.rise, M.fade = max(0, min(1, (t - askAt) / 0.3)), clear
        if clear > 0 then D.draw(G, W, nil, M, t) end
      elseif clear > 0 then
        ask.kind, ask.a, ask.enter = panel, clear, max(0, min(1, (t - openAt) / ENTER))
        ask.pressId, ask.pressK = M.pressId, M.pressK
        ask.ball = panel == "command" and deps.ball and deps.ball.offer() or nil
        if panel == "command" then askLay() end
        V.menu(ask, t)
      end
      if grown and clear > 0 then
        K.place(G, place.x, place.y, place.s, t)
        drawStats()
      end
    else openKey, veil = nil, 0 end
    if any then
      curtain(G)
      shownAt = t
    end
    return any
  end

  function Bu.frame(G, vp)
    local Ui, st = wanted()
    passes = 0
    if Ui ~= nil or claimed then
      claimed = Ui ~= nil
      if deps.claim then deps.claim(claimed) end
    end
    if st ~= battleOf then
      battleOf, hits.n, press = st, 0, nil
      for _, m in pairs(boxes) do
        V.forget(m)
        m.monWas, m.raw, m.lvWas, m.up = nil, nil, nil, false
      end
      ask.forMon = nil
    end
    if not Ui then return false end
    local B = engine("src.core.game3.battle")
    if B._phase == "command" then hits.n = 0 end
    -- (a menu's mode left ours by a draw that failed midway)
    if Ui._mode == TOKEN then putBack() end
    local ok, got = pcall(step, G, vp)
    for i = 0, 3 do shown[i] = false end
    bars[1].on, bars[2].on = false, false
    spoke, asked, grown = false, false, false
    if not ok then
      failed = true
      if deps.claim then deps.claim(false) end
      if deps.log then deps.log("the game's own battle boxes are back: %s", tostring(got)) end
      return false
    end
    return got
  end
  -- (the game's next draw says again what's there: what's asked stays for the taps in between)
  function Bu.rest() passes = 0 end
  -- the battle.status_hud_visible hook, outside every other mod's: the last word on whether the game's boxes are drawn,
  -- asked at the head of its draw. A no from a mod with a scene of its own (deps.scene: Papermon's Battle Scenes, which
  -- draws its own boxes and menus) and that battle is left to it: nothing noted, nothing drawn
  function Bu.hud(nxt, ...)
    local yes = nxt(...)
    elsewhere = yes == false and deps.scene ~= nil and deps.scene()
    return yes
  end
  -- (a menu of ours waits for an answer: its presses sound like our menus', src/battle_sounds.lua)
  function Bu.menuUp() return Bu.isUp() and panel ~= nil and (panel ~= "text" or M.nChoices > 0) end
  function Bu.isUp() return not failed and now() - shownAt < FRESH end

  -- ------- by touch: a command, a move, an answer ; the box goes on
  function Bu.pointer(ev)
    if type(ev) ~= "table" then return nil end
    local x, y = tonumber(ev.gameX) or tonumber(ev.x) or 0, tonumber(ev.gameY) or tonumber(ev.y) or 0
    local function at()
      if not (Bu.isUp() and panel) then return nil end
      if panel == "text" or M.nChoices > 0 then return D.hitAt(x, y) end
      for i = 1, panel == "target" and 4 or 0 do
        local v = ask.targets[i]
        local r = v.on and boxes[v.id] and boxes[v.id].up and boxes[v.id].rect
        if r and x >= r[1] and y >= r[2] and x < r[1] + r[3] and y < r[2] + r[4] then return i end
      end
      return V.hitAt(x, y)
    end
    if ev.phase == "pressed" then
      if deps.pad and deps.pad.isUp() then return nil end
      local id = at()
      if not id then return nil end
      if press and not press.out then return true end
      if id == "box" and M.nChoices > 0 then return true end
      press = { ptr = ev.id, id = id, at = now(), inside = true, kind = id ~= "box" and (M.nChoices > 0 and "choice" or panel) or nil, list = C.list }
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

  -- (the bar being drawn now is ours: the touch panel leaves the question to it)
  function Bu.taking() return inDraw and panel ~= nil end
  function Bu.state()
    return { up = Bu.isUp(), failed = failed, passes = passes, panel = panel, ask = ask, m = M, boxes = boxes, shown = shown, hits = hits, press = press, veil = veil, place = place, deps = deps }
  end
  Bu._ = { takeHit = takeHit, impl = impl }
  return Bu
end
