-- WoobOS's own dialogue boxes (the option `dialogueBoxes`, off by default; under Modern Menus): what people say, signs,
-- Yes / No, lists of answers, and the little windows by them (money, Coins, Berry Powder, a lift's floor), in the
-- player's theme; a trainer's in a look of their own (src/dialogue_looks.lua). Drawn by src/apps/dialogue_view.lua.
-- FireRed, LeafGreen, Ruby, Sapphire, Emerald, in the field.
--
--   Dg = Dialogue(engine, deps)   deps: K, T, view (V), looks (src/dialogue_looks.lua) ; on() -> the option ; omni() ->
--     OmniUI draws the boxes itself ; has(ch) -> our fonts have that letter ; now() ; tap(btn) (a real press, for the next step) ; haptic(kind) ; log(fmt, ...)
--   Dg.wrap()                once per process (game.ready)
--   Dg.frame(G, vp, area) -> true   while one's up (the shell: render.hud, nothing else of ours open)
--   Dg.pointer(ev) -> true | nil ; Dg.isUp() ; Dg.state() (tests, drivers)
--
-- THE RULE HERE: only the drawing is ours. What's said, how fast, when it goes on and what an answer does stay the
-- game's: a tap presses A in the game's own menu.
--   * each of the game's draws is stood in for; it says "I'd draw now" (`note`), and what was said so is what's drawn
--     by render.hud. Nothing asks the game "are you open?": a box may be open and out of sight (a menu over it);
--   * the game's own is left out only while our frame runs (`passes`) and every one so far went well: a failure, and
--     the game's own box is back for the rest of the session. The stand-ins never throw: the engine calls them bare;
--   * only from the field's own pass over the picture (UiPass.drawUi). A scene drawing the box itself (an egg, an
--     evolution), braille, a battle, a fade by wipe, text this can't read: the game's own box.

local max, min, floor, abs = math.max, math.min, math.floor, math.abs
local ENTER, LEAVE, RISE = 0.26, 0.12, 0.30
local AWAY = 0.30              -- (seconds gone after which it comes in afresh: between two boxes of one talk it stays)
local FRESH = 0.5
local DOWN, HOLD, UP = 0.05, 0.08, 0.10
local MOST = 7                 -- (answers shown at once in a list; more scroll)
local KEYS = 4                 -- (answers with keys of their own; more, or with prices, are rows)
local SLOP = 9                 -- (a finger this far along a list moves it, pixels at 360 across)
local PASSES = 3               -- (the game's draws since our last frame: more, and ours isn't running)
local NEAR = 9                 -- (cells: who's near enough to be the one talking)

-- a letter's colour in the game (its red, green, blue) as it reads on a light paper, on a dark one
local INKS = {
  red = { light = { 214, 30, 44 }, dark = { 255, 128, 128 } },
  green = { light = { 14, 134, 62 }, dark = { 122, 226, 142 } },
  blue = { light = { 32, 86, 214 }, dark = { 140, 190, 255 } },
}
-- glyphs told by their number: the PkMn tiles, "Lv", small letters, the Pokéblock's word
local GLYPH = { [0x34] = "Lv", [0x2C] = "er", [0x84] = "e", [0xA0] = "re", [0x77] = " ", [0x55] = "PO", [0x56] = "Ké",
                [0x57] = "BL", [0x58] = "OC", [0x59] = "K" }
-- words that stay in capitals in an answer: the conditions' marks, the Battle Points
local MARKS = { SLP = true, PSN = true, PAR = true, BRN = true, FRZ = true, BP = true, OK = true }
-- Emerald's scrolling lists that are words alone (the Battle Frontier's counters and tutors have pictures beside theirs)
local SCROLLS = { [1] = true, [2] = true, [7] = true, [8] = true, [11] = true, [12] = true }
local POWDER = 7
-- each cart's list that asks Yes or No (its number, whatever it's written as)
local YES_NO = { firered = 0, leafgreen = 0, emerald = 94 }
-- the game's shared scripts that tell what the player got (nobody's words)
local TELLS = { ["std:0"] = true, ["std:1"] = true, ["std:7"] = true, ["std:8"] = true, ["std:9"] = true }

-- spaces (a plain one, a no-break one, the narrow one, the ideographic one) ; what a name never holds
local BLANK = { [" "] = true, ["\194\160"] = true, ["\226\128\175"] = true, ["\227\128\128"] = true }
local SIGNS = { ["♂"] = true, ["♀"] = true }     -- (the kit draws these itself)
local NOT_NAME = {}
for c in ('! ? , " ( ) ¡ ¿ « » „ “ ” … ！ ？ 、 。 ， （ ） 「 」 『 』'):gmatch("%S+") do NOT_NAME[c] = true end
-- a small letter beyond ASCII: Latin (ß apart), Greek, Cyrillic
local function smallLetter(ch)
  local a, b = ch:byte(1, 2)
  if #ch ~= 2 then return false end
  local cp = (a - 192) * 64 + b - 128
  if cp >= 0xE0 and cp <= 0xFF then return cp ~= 0xF7 end
  if cp >= 0x100 and cp <= 0x17F then
    if cp >= 0x139 and cp <= 0x148 or cp >= 0x179 and cp <= 0x17E then return cp % 2 == 0 end
    return cp ~= 0x178 and cp % 2 == 1
  end
  return cp >= 0x3AC and cp <= 0x3CE or cp >= 0x430 and cp <= 0x45F
end

return function(engine, deps)
  local Dg = { INKS = INKS, tap = deps.tap, has = deps.has, goods = deps.goods }
  local K, T, V, L = deps.K, deps.T, deps.view, deps.looks
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c = pcall(f, ...)
    if ok then return a, b, c end
  end
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local function mod(name) return engine("src.ui.game3." .. name) end

  local M = { infos = {}, nInfos = 0, choices = {}, nChoices = 0, base = 0, nShow = 0, sel = 0, cols = 1, shown = 0,
              enter = 1, rise = 1, fade = 1, pressK = 0 }
  local failed = false
  local inPass, passes = false, 99
  -- what the game would have drawn since our last frame
  local said, asked, listed, infoSaid = false, false, false, {}
  local shownAt, openAt, askAt, goneAt = -10, -10, -10, -10
  local up, press = false, nil
  local out = {}               -- { box = its last frame's sort, for the way out }

  -- ------- may it be ours
  local function battleOn()
    local B = engine("src.core.game3.battle")
    return B ~= nil and call(B.isActive) == true
  end
  -- (something that covers the picture, or is about to, drawn after the boxes and under render.hud)
  local function covered()
    local BT, F, N, S, H = engine("src.core.game3.battle_transition"), mod("fade"), mod("naming"), mod("seagallop"), mod("help_system")
    return BT and call(BT.isActive) or F and F._wipe ~= nil or N and call(N.isOpen) or S and call(S.isActive)
      or H and H.open == true or false
  end
  -- (called by the pass itself, not by a screen or a scene drawn in it)
  local function direct()
    local St = mod("stack")
    if not St then return false end
    local top = call(St.top)
    if top and top.hideBelow then return false end
    return not (call(St.has, "box_storage") or call(St.has, "pc_menu"))
  end
  local function ours()
    return inPass and not failed and passes <= PASSES and deps.on() and not (deps.omni and deps.omni())
      and not battleOn() and not covered() and direct()
  end

  -- ------- reading the game's words
  local function inkOf(fg, base)
    if not fg or fg == base then return nil end
    local r, g, b = fg[1], fg[2], fg[3]
    local hi, lo = max(r, g, b), min(r, g, b)
    if hi - lo < 0.18 then return nil end
    if r == hi and r - max(g, b) > 0.1 then return INKS.red end
    if g == hi then return INKS.green end
    return INKS.blue
  end
  -- a text's letters: list of { s, ink, nl } as the game counts them, or nil (something in it only the game can draw)
  local function letters(text, colors, plain)
    local FF = mod("frlg_font")
    local list, n = {}, 0
    local base = colors and colors.fg or FF.COLOR.NORMAL.fg
    for kind, val, cur in FF.scanTokens(text, colors) do
      local s
      if kind == "nl" then s = "\n"
      elseif kind == "char" then
        s = val == "¥" and "₽" or val
        -- (a letter none of our fonts has: a translation that brings its own font draws it in the game's box)
        if #val > 1 and s == val and not SIGNS[val] and Dg.has and not Dg.has(val) then return nil end
      elseif kind == "glyph" then
        if val == 0x53 then s = plain and "PK" or ""
        elseif val == 0x54 then s = plain and "MN" or K.PKMN
        else s = GLYPH[val] end
      elseif kind == "icon" then s = FF.KEYPAD_WORDS[val]
      elseif kind ~= "ctrl" then return nil end
      if kind ~= "ctrl" then
        if not s then return nil end
        n = n + 1
        list[n] = { s = s, ink = inkOf(cur.fg, base), nl = kind == "nl" }
      end
    end
    list.n = n
    return list
  end
  -- "ARCHIE: ..." -> his name and how many letters it takes (shown on the plate instead). In any language a translation
  -- brings: accented capitals, "MAMAN : ", a full-width colon; letters with no capitals (kana, hangul) by their length
  -- `sure`: the cart has a name there (src/dialogue_who.lua): it may be written with small letters
  local function spoken(list, sure)
    local name, count, wide, spaced, last, colon = "", 0, false, false, nil, nil
    for i = 1, min(list.n, 24) do
      local c = list[i]
      if c.nl then return nil end
      if c.s == ":" or c.s == "\239\188\154" then colon = i break end
      if BLANK[c.s] then
        if count == 0 then return nil end
        last = " "
      else
        if NOT_NAME[c.s] or #c.s == 1 and c.s:find(sure and "%d" or "[%d%l]") or not sure and smallLetter(c.s) and not (c.s == "\195\169" and last == "K") then return nil end
        if last == " " then name, spaced = name .. " ", true end
        name, count, last = name .. c.s, count + 1, c.s
        wide = wide or c.s:byte() >= 227
      end
    end
    if not colon or count < 2 or wide and not sure and (spaced or count > 8) then return nil end
    local nx = list[colon + 1]
    if nx and not nx.nl and not BLANK[nx.s] and not wide and list[colon].s == ":" then return nil end
    local at = colon
    while list[at + 1] and (BLANK[list[at + 1].s] or list[at + 1].nl) do at = at + 1 end
    return name, at
  end
  local function lay(list, skip)
    local tx = { lines = {}, skip = skip, n = list.n - skip }
    local ln, run
    for i = skip + 1, list.n + 1 do
      local c = list[i]
      if not ln then
        ln, run = { n = 0, runs = {} }, nil
        tx.lines[#tx.lines + 1] = ln
      end
      if c and c.nl then ln = nil
      elseif c then
        if not run or run.ink ~= c.ink then
          run = { n = 0, cum = {}, ink = c.ink }
          ln.runs[#ln.runs + 1] = run
        end
        run.n, ln.n = run.n + 1, ln.n + 1
        run.cum[run.n] = (run.cum[run.n - 1] or "") .. c.s
      end
    end
    return tx
  end
  local function flat(text, signs)
    local list = letters(tostring(text or ""), nil, true)
    if not list then return nil end
    local s = ""
    for i = 1, list.n do s = s .. (list[i].nl and " " or list[i].s) end
    -- (the lettering has no signs for male and female)
    s = s:gsub("♂", signs or ""):gsub("♀", signs and " (F)" or "")
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
  end

  -- ------- whose words they are (by the script's own person and trainer, never by a name read off the screen)
  local names, people = nil, nil
  local function constants()
    local C = engine("src.core.game3.constants")
    local s = call(engine("src.core.game3.runtime").getSession)
    return C and s and call(C.of, s.version) or C and call(C.of, call(engine("src.core.GameVersion").get)) or nil
  end
  -- number -> look's key, for the sprites
  local function spriteKeys()
    if people then return people end
    local C = constants()
    if not C then return {} end
    people = {}
    for name, key in pairs(L.GFX) do
      local id = call(C.id, C, "event_objects", "OBJ_EVENT_GFX_" .. name)
      if id then people[id] = key end
    end
    return people
  end
  -- a trainer's look: their class, a Gym Leader's or an Elite Four's by the type most of their Pokémon share
  local function mostly(party)
    local P, count, best = engine("src.core.game3.pokemon"), {}, nil
    for _, mon in ipairs(type(party) == "table" and party or {}) do
      local ty = P and call(P.types, mon.species)
      if ty then
        for i = 1, ty[2] ~= ty[1] and 2 or 1 do
          local k = ty[i]
          count[k] = (count[k] or 0) + (i == 1 and 1 or 0.9)
          if not best or count[k] > count[best] then best = k end
        end
      end
    end
    return best
  end
  -- a class's or a trainer's name as a translation mod has it: under the game's English in the engine's Strings, or the
  -- class's own words put over the cart's; else as the game's data (which a mod may have changed too)
  local function inWords(raw, label, i)
    if type(raw) ~= "string" or raw == "" then return raw end
    local S = engine("src.core.Strings")
    local got = S and call(S.lookup, raw)
    if type(got) == "string" and got ~= "" and got ~= raw then return got end
    local RT = label and i and engine("src.core.game3.rom_text")
    local key = RT and call(RT.key, label, i)
    if key and RT.overrides and RT.overrides[key] ~= nil then
      got = call(RT.plain, key)
      if type(got) == "string" and got ~= "" then return got end
    end
    return raw
  end
  local ofTrainer = {}
  local function trainer(tid)
    local got = ofTrainer[tid]
    if got ~= nil then return got end
    got = false
    local Tr, C = engine("src.core.game3.scripting.trainers"), constants()
    local info = Tr and call(Tr.get, tid)
    if info and C then
      local cls = call(C.name, C, "trainer_classes", tonumber(info.class), "TRAINER_CLASS_")
        or call(C.name, C, "trainer_classes", tonumber(info.class))
      local key = cls and L.CLASS[cls]
      -- (FireRed / LeafGreen's rival is a class, whose name the player gives)
      local rival = call(C.id, C, "trainer_classes", "TRAINER_CLASS_RIVAL_LATE")
      if cls and not key then
        local elite = cls:find("ELITE_FOUR", 1, true)
        -- (Ruby / Sapphire / Emerald's rival, Wally, Steven: "Pokémon Trainer")
        local plain = rival == nil and cls:find("_TRAINER_%d$")
        if elite or plain or cls:find("LEADER", 1, true) then
          -- (one of the cart's own people, by their trainer's number; anybody else by their team)
          local const = call(C.name, C, "trainers", tid, "TRAINER_") or call(C.name, C, "trainers", tid) or ""
          for name, k in pairs(L.GFX) do
            if (plain or k:sub(1, 2) == (elite and "e_" or "g_")) and const:find("_" .. name, 1, true) then key = k end
          end
          key = key or plain and "rival" or elite and L.elite(mostly(info.party)) or L.leader(mostly(info.party))
        end
      end
      got = { key = key, class = flat(inWords(info.className, "gTrainerClassNames", tonumber(info.class))) or "", who = flat(inWords(info.name)) or "", rival = rival ~= nil and (key == "rival" or key == "champion") }
    end
    ofTrainer[tid] = got
    return got
  end
  local function rivalName()
    local Sp = engine("src.core.game3.scripting.space")
    local a = Sp and Sp.vm and Sp.vm.adapters
    local r = a and a.rivalName
    if type(r) == "function" then r = call(r) end
    return type(r) == "string" and r ~= "" and r or nil
  end
  local function title(t)
    local who = t.who
    -- (FireRed / LeafGreen's rival and Champion: the name the player gave)
    if t.rival then
      local Tr = engine("src.core.game3.scripting.trainers")
      local info = Tr and call(Tr.info, t.id, { rivalName = rivalName() })
      who = info and flat(inWords(info.name)) or who
    end
    local s = t.class ~= "" and who ~= "" and t.class .. " " .. who or who ~= "" and who or t.class
    return s ~= "" and s or nil
  end
  -- the script's row that did `op` last, a few rows back from where it's waiting
  local function lastRow(vm, op)
    local pc = vm and vm.ctx and vm.ctx.pc
    local rows = pc and vm.scripts and vm.scripts[pc.listKey]
    if type(rows) ~= "table" then return nil end
    local at = tonumber(pc.index) or 1
    for i = at - 1, max(1, at - 4), -1 do
      local row = rows[i]
      if row and row.op and row.op:sub(1, #op) == op then return row end
    end
  end
  -- who the cart has saying this message, by its address: a look's key | "name" (somebody else) | "none" (nobody: "IN
  -- BAG: ") | "on" (nobody named: whoever was last, in this script) | "a+b" (two people, a page each) | nil (not one of
  -- the cart's, or nobody named)
  local whoAt, whoGame = nil, nil
  local function speaker()
    local Sp, Rt = engine("src.core.game3.scripting.space"), engine("src.core.game3.runtime")
    local vm = Sp and Sp.vm
    if not (deps.who and vm and vm.ctx and call(vm.isRunning, vm)) then return nil end
    local row = lastRow(vm, "message")
    if not row then return nil end
    local key = row.ptr or row[1]
    if key == nil or key == 0 then key = vm.ctx.data and vm.ctx.data[0] end
    if type(key) == "number" then key = ("g3:%08x"):format(key) end
    local at = type(key) == "string" and key:match("^g3:08(%x+)$")
    if not at then return nil end
    local s = Rt and call(Rt.getSession)
    local game = s and s.version or call(engine("src.core.GameVersion").get)
    if whoGame ~= game then
      whoAt, whoGame = {}, game
      for look, list in pairs(deps.who[game] or {}) do
        for a in list:gmatch("%x+") do whoAt[a] = look end
      end
    end
    return whoAt[at]
  end
  -- the trainer a person's own script fights
  local ofScript = {}
  local function fights(key)
    if key == nil then return nil end
    local got = ofScript[key]
    if got == nil then
      got = false
      local Sp = engine("src.core.game3.scripting.space")
      local rows = Sp and Sp.bundle and Sp.bundle.scripts and Sp.bundle.scripts[key]
      for _, row in ipairs(type(rows) == "table" and rows or {}) do
        if row.op == "trainerbattle" then
          got = tonumber(row.trainer or row[1]) or false
          break
        end
      end
      ofScript[key] = got
    end
    return got or nil
  end
  local function spriteOf(eo, ctx, store)
    local g = tonumber(eo and (eo.graphicsId or eo.def and (eo.def.graphicsId or eo.def.graphics)))
    -- (240 to 255: whoever a variable says)
    if g and g >= 240 and g <= 255 then
      local F, Cx = engine("src.core.game3.scripting.flags"), engine("src.core.game3.scripting.ctx")
      local v = F and Cx and call(F.getVar, store, ctx, Cx.GFX_VAR_LO + (g - 240))
      if type(v) == "number" and v > 0 then g = v end
    end
    return g
  end
  local function nameKeys()
    if names then return names end
    names = {}
    local Tr = engine("src.core.game3.scripting.trainers")
    local pack = Tr and engine("src.core.game3.constants") and constants()
    for id = 1, pack and 900 or 0 do
      local info = call(Tr.get, id)
      if info and info.name and info.name ~= "" and names[info.name] == nil then
        local t = trainer(id)
        local look = t and L.of(t.key)
        if look and look.live then
          names[info.name] = t.key
          -- (and as a translation has it: the words name them so)
          if t.who ~= "" and names[t.who] == nil then names[t.who] = t.key end
        end
      end
    end
    return names
  end
  -- a cutscene (no one person's script): somebody with a look of their own stands near, and the words name them
  local function bystander(name, ctx, store)
    local Ob, Pl = engine("src.core.game3.objects"), engine("src.core.game3.player")
    if not (Ob and Ob._order and name) then return nil end
    local keys = spriteKeys()
    for _, id in ipairs(Ob._order) do
      local eo = call(Ob.find, id)
      if eo and eo.visible and not eo.hidden then
        local key = keys[spriteOf(eo, ctx, store) or -1]
        if key and math.abs((eo.cellX or 0) - (Pl and Pl.cellX or 0)) <= NEAR and math.abs((eo.cellY or 0) - (Pl and Pl.cellY or 0)) <= NEAR then
          if key == "rival" and name == rivalName() then return key end
          if nameKeys()[name] == key then return key end
        end
      end
    end
  end
  local pairAt = 0
  local OWN = { rival = true, champion = true, elite = true }
  local function whose(sign, name, by)
    if sign then return nil, nil end
    local Sp, Ob = engine("src.core.game3.scripting.space"), engine("src.core.game3.objects")
    local vm = Sp and Sp.vm
    local ctx = vm and vm.ctx
    -- (Ruby / Sapphire / Emerald: two trainers coming up at once, each says their line before any script)
    local TS = engine("src.core.game3.trainer_sight")
    local pair = TS and TS._pair
    if pair then
      pairAt = pairAt + 1
      local tid = pairAt == 1 and pair.a or pairAt == 2 and pair.b
      local t = tid and trainer(tid)
      if t then t.id = tid return L.of(t.key), title(t) end
    else pairAt = 0 end
    if not (ctx and call(vm.isRunning, vm)) then return nil, nil end
    local tells = ctx.pc and TELLS[ctx.pc.listKey] or false
    for _, at in ipairs(ctx.stack or {}) do tells = tells or TELLS[at.listKey] or false end
    local id = tonumber(ctx.selectedLocalId) or 0
    local eo = id ~= 0 and Ob and not call(Ob.isPlayer, id) and call(Ob.find, id) or nil
    local look, who
    if eo then
      local tid = fights(eo.scriptKey or eo.def and eo.def.scriptKey)
      local t = tid and trainer(tid)
      if t then
        t.id = tid
        look, who = L.of(t.key), title(t)
      end
      look = look or L.of(spriteKeys()[spriteOf(eo, ctx, Sp.store) or -1])
    end
    -- (the cart's own message: whoever says it there, not the person the script began with ; a name read off the words
    -- only for a message that isn't the cart's)
    if by and by ~= "name" and by ~= "none" and by ~= "on" then look = L.of(by:match("^[^+]+")) or look
    -- (named, and nobody with a look of their own: not a Gym Leader's or a rival's because the script began with them)
    elseif by == "name" and look and (OWN[look.key] or look.key:find("^[ge]_")) then look = nil
    elseif by == nil and not look and name then look = L.of(bystander(name, ctx, Sp.store)) end
    if tells then who = nil end
    return look, who
  end

  -- ------- a box's page, read once
  local book, by
  -- (the last one named in the script running: the cart names a person once, and not again after an item's message)
  local last = { on = false, name = nil, look = nil }
  local pagesOf, pageAt, colorsOf, text, unread, whoLook, whoName, nameSaid = nil, nil, nil, nil, false, nil, nil, nil
  local function read(Msg)
    local pages, at = Msg._pages, Msg._page
    if pages == nil then return false end
    if pages == pagesOf and at == pageAt and Msg._colors == colorsOf then return not unread end
    local fresh = pages ~= pagesOf
    pagesOf, pageAt, colorsOf = pages, at, Msg._colors
    local sign = Msg._frame == "sign"
    if fresh then
      -- (one page only the game can draw: all of it the game's, not a box that changes looks halfway)
      unread, nameSaid, book = false, nil, {}
      by = not sign and speaker() or nil
      for i = 1, #pages do
        local list = letters(pages[i], Msg._colors)
        if not list then unread = true break end
        local who, skip
        if not sign and by ~= "none" and by ~= "on" then who, skip = spoken(list, by ~= nil) end
        book[i] = lay(list, skip or 0)
        book[i].name, book[i].book = who, book
      end
    end
    if unread or not book[at] then return false end
    local name = book[at].name
    if fresh then
      whoLook, whoName = whose(sign, name, by)
      if by == "on" and last.on then whoLook, nameSaid = last.look, last.name end
    end
    if name then
      -- (a second one, further on in the same message)
      if nameSaid and nameSaid ~= name and by and by:find("+", 1, true) then whoLook = L.of(by:match("[^+]+$")) end
      nameSaid = name
      last.on, last.name, last.look = true, name, whoLook
    end
    text = book[at]
    M.look, M.name, M.sign = whoLook, nameSaid or whoName, sign
    return true
  end
  local function arrow(Msg)
    if not Msg._waiting or Msg._held or Msg._noArrow then return false end
    local more = (Msg._page or 1) < #(Msg._pages or {})
    local spec = call(mod("chrome").arrowSpec)
    if spec then return not Msg._autoScroll and (spec.lastPage or more) and true or false end
    return not Msg._stay or more
  end

  -- ------- the answers, read once a question
  local askOf, askOk, askGen, askYes = nil, false, nil, false
  local function isWord(s, key)
    local RT, IR = engine("src.core.game3.rom_text"), engine("src.core.game3.scripting.text_ir")
    if not RT then return false end
    return s == call(RT.plain, key) or IR ~= nil and s == call(IR.toPlain, call(RT.ir, key), {})
  end
  -- (a name's case for an answer written in the game's capitals ; its machines' numbers, floors and marks as they are)
  local function cased(s)
    if s:find("%l") or not T.titled then return s end
    return (s:gsub("%S+", function(w) return MARKS[w:match("%a+") or ""] and w or T.titled(w) end))
  end
  -- ("FRESH WATER ₽200" -> "FRESH WATER", "₽200" ; "ABRA 180 COINS" -> "ABRA", "180 COINS")
  local function priced(s)
    local name, tail = s:match("^(.*%S)%s+(₽%s*%d[%d.,]*)$")
    if not name then name, tail = s:match("^(.*%S)%s+(%d[%d.,]*%s+[^%d]+)$") end
    return name, tail
  end
  M.tails, M.dear, M.scroll = {}, {}, 0
  local sellRows = {}
  local scrollTo, scrollSel, scrollN, scrollAt, most, cash = 0, nil, 0, 0, MOST, false
  local function listMenu()
    local N = engine("src.core.game3.scripting.natives_listmenu")
    return N and N.Menu
  end
  local function readAnswers(options, gen, count)
    if options == askOf and gen == askGen then return askOk end
    askOf, askGen, askOk = options, gen, true
    local tails, all = false, true
    local Lm = gen == "list" and listMenu() or nil
    -- (Emerald's Berry Powder man: a price right after each name, the gap between them a control the words lose)
    local glued = Lm and Lm.kind == POWDER and call(engine("src.core.GameVersion").get) == "emerald"
    for i = 1, count do
      local o = options[i]
      local tail
      if type(o) == "table" then
        tail = o.tail and o.tail ~= "" and flat(o.tail, " (M)") or nil
        o = o.text
      end
      local s = flat(o, " (M)")
      if not s then askOk = false end
      s = s or ""
      if not tail then
        local name, rest = priced(s)
        if glued and not name then name, rest = s:match("^(.-%D)(%d[%d.,]*)$") end
        if name then s, tail = name, rest end
      end
      M.choices[i], M.tails[i] = s, tail
      tails = tails or tail ~= nil
      -- (a price on every row but the way out, or it's no list of goods: "LV. 50")
      if i < count and not tail then all = false end
      local r = sellRows[i]
      if not r then r = {} sellRows[i] = r end
      r.price = tail and tonumber((tail:gsub("[^%d]", ""))) or nil
      if tail then cash = tail:find("₽", 1, true) ~= nil end
    end
    for i = #sellRows, count + 1, -1 do sellRows[i] = nil end
    if tails and not all then
      for i = 1, count do
        if M.tails[i] then M.choices[i], M.tails[i] = M.choices[i] .. " " .. M.tails[i], nil end
      end
      tails = false
    end
    -- (FireRed / LeafGreen ask some Yes / No as a list: the same cart words, the same two buttons)
    -- by the list's number ; else (another mod's list) by its words, the cart's or the translated ones
    local Sp = engine("src.core.game3.scripting.space")
    local vm = Sp and Sp.vm
    local row = count == 2 and vm and vm.ctx and call(vm.isRunning, vm) and lastRow(vm, "multichoice")
    local id = row and tonumber(row.listId or row[3])
    askYes = id ~= nil and id == YES_NO[call(engine("src.core.GameVersion").get) or ""] or count == 2 and isWord(options[1], "gText_Yes") and isWord(options[2], "gText_No")
    local Mn = gen == "list" and listMenu() or nil
    local cart = call(engine("src.core.GameVersion").get) or ""
    M.goods = deps.goods and not askYes and deps.goods.of(cart, Mn ~= nil, Mn and Mn.kind or id, sellRows) or nil
    if not askYes then
      for i = 1, count do M.choices[i] = M.goods and M.goods[i] and M.goods[i].name or cased(M.choices[i]) end
      -- (a price's thousands grouped, as the money beside it)
      for i = 1, count do
        local tail = M.tails[i]
        if tail then
          if T.commas and not tail:find("%d[.,]%d") then tail = tail:gsub("%d+", T.commas) end
          M.tails[i] = cased(tail)
        end
      end
    end
    M.rows = not askYes and (tails or count > KEYS) and V.most ~= nil
    M.scroll, scrollTo, scrollSel = 0, 0, nil
    press = nil
    return askOk
  end

  -- ------- the game's draws, stood in for (Dg.wrap)
  local function guard(f, ...)
    if failed then return false end
    local ok, got = pcall(f, ...)
    if ok then return got end
    failed = true
    if deps.log then deps.log("the game's own dialogue boxes are back: %s", tostring(got)) end
    return false
  end
  local function plainBox(Msg)
    local f = Msg._frame
    return Msg.open and f ~= "battle" and f ~= "voiceover" and f ~= "braille" and not call(Msg.isRsFieldAutoScroll)
  end
  local function takeMessage(Msg)
    if not (ours() and plainBox(Msg) and read(Msg)) then return false end
    said = true
    return true
  end
  local function takeChoice(C)
    if not (ours() and C.active and C.options and C.style ~= "battle" and #C.options > 0) then return false end
    if not readAnswers(C.options, C.generation, #C.options) then return false end
    asked = true
    return true
  end
  local function takeList(Mn)
    local kind = tonumber(Mn.kind) or 99
    if call(engine("src.core.GameVersion").get) == "emerald" then
      if not SCROLLS[kind] then return false end
    elseif kind > 6 then return false end
    if not (ours() and Mn.open and Mn.labels) then return false end
    if not readAnswers(Mn.labels, "list", #Mn.labels) then return false end
    listed = true
    return true
  end
  -- the small windows: which value each shows
  local INFO = {
    { "money_box", "_amount", function(n) return "₽" .. (T.commas and T.commas(n) or tostring(n)) end, "tc.money" },
    { "coins_box", "_amount", function(n) return T.commas and T.commas(n) or tostring(n) end, "tc.rec.coins" },
    { "berry_powder_box", "_amount", function(n) return T.commas and T.commas(n) or tostring(n) end, "dialogue.powder" },
    { "elevator_window", "_label", function(s) return flat(s) or "" end, "dialogue.floor" },
  }
  local kept = {}
  local function takeInfo(i, W)
    if not (ours() and W.visible) then return false end
    -- (a shop's own money, drawn by its screen)
    local Shop = mod("shop_menu")
    if i == 1 and Shop and call(Shop.isOpen) then return false end
    infoSaid[i] = true
    return true
  end
  local function onPass(o, ...)
    passes = passes + 1
    local was = inPass
    inPass = true
    local ok, err = pcall(o, ...)
    inPass = was
    if not ok then error(err, 0) end
  end

  function Dg.wrap()
    local Msg, C, P = mod("message"), mod("choice"), mod("ui_pass")
    if not (Msg and Msg.draw and C and C.draw and P and P.drawUi) then return false end
    local slot = P.__woobOsDialogue
    if not slot then
      slot = {}
      P.__woobOsDialogue = slot
      local pass0 = P.drawUi
      P.drawUi = function(...) return slot.impl.onPass(pass0, ...) end
      local function around(m, i)
        local o = m and m.draw
        if type(o) ~= "function" then return end
        m.draw = function(...)
          if slot.impl.take(i, m) then return end
          return o(...)
        end
      end
      around(Msg, "message")
      around(C, "choice")
      around(listMenu(), "list")
      for i, e in ipairs(INFO) do around(mod(e[1]), i) end
    end
    slot.impl = { onPass = onPass, take = function(i, m)
      if not inPass or failed then return false end
      if i == "message" then return guard(takeMessage, m)
      elseif i == "choice" then return guard(takeChoice, m)
      elseif i == "list" then return guard(takeList, m) end
      return guard(takeInfo, i, m)
    end }
    return true
  end

  -- ------- the frame
  -- an answer under the game's own cursor, its list moved along if it must be ; go: then its own A
  local function pick(id, go)
    local C, Mn = mod("choice"), listMenu()
    if asked and C.active and C.options == askOf and id <= #C.options then C.cursor = id
    elseif listed and Mn and Mn.open and Mn.labels == askOf and id <= #Mn.labels then
      local n, top = tonumber(Mn.maxShowed) or 1, tonumber(Mn.scroll) or 0
      top = max(id - n, min(top, id - 1))
      Mn.scroll, Mn.row = top, id - top
    else return end
    if go then return Dg.tap("a") end
    local A, SE = engine("src.core.game3.audio"), engine("src.core.game3.se_ids")
    if A and SE then call(A.playSe, SE.SE_SELECT) end
  end
  local function pressK(t)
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
      if p.id == "box" then Dg.tap("a")
      elseif p.gen ~= askGen then p.act = nil
      elseif p.id == "close" then Dg.tap("b")
      elseif type(p.id) == "number" then
        -- (goods: the first touch shows what it is, the next one takes it)
        pick(p.id, not (M.goods and M.goods[p.id] and p.id ~= M.sel))
      end
    end
    if t >= stay + UP then press = nil end
  end
  local function setScroll(t)
    local n = min(M.nChoices, most)
    local last = M.nChoices - n
    local fresh = scrollSel == nil
    -- (as the game has it, at first)
    if fresh then scrollTo = M.base end
    -- (the phone turned: fewer rows, or more)
    if M.sel ~= scrollSel or n ~= scrollN then
      scrollSel, scrollN = M.sel, n
      scrollTo = max(0, min(last, max(M.sel - n, min(floor(scrollTo + 0.5), M.sel - 1))))
    end
    local p = press
    if p and p.drag and not p.out then
      M.scroll = max(0, min(last, p.from - (p.y - p.y0) / max(1, V.pitch())))
      scrollTo = M.scroll
    else
      scrollTo = max(0, min(last, floor(scrollTo + 0.5)))
      local d = scrollTo - M.scroll
      if fresh or abs(d) < 0.02 then M.scroll = scrollTo
      else M.scroll = max(scrollTo - 1, min(scrollTo + 1, M.scroll + d * min(1, max(0, t - scrollAt) * 16))) end
    end
    scrollAt = t
    M.base, M.nShow = floor(M.scroll + 0.5), n
  end
  -- (a price over what there is, in the same money)
  local function setDear()
    M.purse = nil
    local have
    for i = 1, M.nInfos do
      local k = M.infos[i]
      if k.cash == cash and k.num then M.purse, have = i, k.num end
    end
    for i = 1, M.nChoices do
      local r = sellRows[i]
      M.dear[i] = have ~= nil and r ~= nil and r.price ~= nil and r.price > have
    end
  end
  local function setAnswers(t)
    if asked then
      local C = mod("choice")
      local n = #C.options
      M.nChoices, M.sel, M.cols, M.yesno = n, C.cursor, C.cols or 1, C.kind == "yesno" or askYes
      M.leave = not C.ignoreBPress
      M.nShow = M.cols > 1 and n or min(n, MOST)
      if M.cols > 1 then M.base = 0
      else M.base = max(0, min(n - M.nShow, max(M.sel - M.nShow, min(M.base, M.sel - 1)))) end
    elseif listed then
      local Mn = listMenu()
      M.nChoices, M.cols, M.yesno = #Mn.labels, 1, false
      M.base, M.nShow = tonumber(Mn.scroll) or 0, min(#Mn.labels, tonumber(Mn.maxShowed) or 1)
      M.sel, M.leave = M.base + (tonumber(Mn.row) or 1), true
    else
      M.nChoices, M.nShow, M.base = 0, 0, 0
      askOf = nil
      askAt = t
    end
    if M.cols > 1 or M.yesno then M.rows = false end
    if M.rows and M.nChoices > 0 then setScroll(t) end
    M.rise = max(0, min(1, (t - askAt) / RISE))
  end
  local function setInfos()
    local n = 0
    for i, e in ipairs(INFO) do
      if infoSaid[i] then
        local v = mod(e[1])[e[2]]
        local k = kept[i]
        if not k then k = {} kept[i] = k end
        if k.of ~= v or k.lang ~= (T.code and T.code()) then
          k.of, k.lang = v, T.code and T.code()
          k.value, k.label = v ~= nil and e[3](v) or "", T(e[4])
          k.num, k.cash = tonumber(v), i == 1
        end
        n = n + 1
        M.infos[n] = k
      end
    end
    M.nInfos = n
  end
  local sizeW, sizeH = nil, nil
  local function draw(G, vp, area, t)
    if sizeW and (sizeW ~= vp.width or sizeH ~= vp.height) then V.flush() end
    sizeW, sizeH = vp.width, vp.height
    V.draw(G, vp, area, M, t)
    return true
  end
  local function step(G, vp, area)
    local t = now()
    local any = said or asked or listed
    local infos = false
    for i = 1, #INFO do infos = infos or infoSaid[i] == true end
    if not (any or infos) then
      -- (gone: it fades where it was, quickly)
      if up then up, goneAt = false, t end
      local k = 1 - (t - goneAt) / LEAVE
      if k > 0 and k <= 1 and out.vp == vp.width and not covered() and not battleOn() and direct() then
        M.fade, M.arrow, M.pressId = k, false, nil
        return draw(G, vp, area, t)
      end
      press = nil
      return false
    end
    if not up and t - goneAt > AWAY then openAt = t end
    up, shownAt, out.vp, out.vh = true, t, vp.width, vp.height
    if said then
      local Msg = mod("message")
      M.text = text
      M.shown = Msg._waiting and text.n + 1 or max(0, (tonumber(Msg._revealed) or 0) - text.skip)
      M.arrow = arrow(Msg)
    else M.text, M.arrow = nil, false end
    most = V.most and V.most(vp) or MOST
    setAnswers(t)
    setInfos()
    if M.rows then setDear() end
    pressK(t)
    local F = mod("fade")
    M.fade = 1 - max(0, min(1, (F and tonumber(F.t) or 0) / 16))
    M.enter = max(0, min(1, (t - openAt) / ENTER))
    return draw(G, vp, area, t)
  end
  function Dg.frame(G, vp, area)
    if failed then return false end
    passes = 0
    if last.on then
      local Sp = engine("src.core.game3.scripting.space")
      if not (Sp and Sp.vm and call(Sp.vm.isRunning, Sp.vm)) then last.on = false end
    end
    local ok, got = pcall(step, G, vp, area)
    said, asked, listed = false, false, false
    for i = 1, #INFO do infoSaid[i] = false end
    if not ok then
      failed = true
      if deps.log then deps.log("the game's own dialogue boxes are back: %s", tostring(got)) end
      return false
    end
    return got
  end
  function Dg.isUp() return up and not failed and now() - shownAt < FRESH end

  -- ------- by touch: an answer picks it, the box goes on ; anything else isn't ours
  function Dg.pointer(ev)
    if type(ev) ~= "table" then return nil end
    local x, y = tonumber(ev.gameX) or tonumber(ev.x) or 0, tonumber(ev.gameY) or tonumber(ev.y) or 0
    if ev.phase == "pressed" then
      if not Dg.isUp() then return nil end
      local id = V.hitAt(x, y)
      if not id then return nil end
      if press and not press.out then return true end
      -- (a question up: the words under it take no press)
      if id == "box" and M.nChoices > 0 then return true end
      press = { ptr = ev.id, id = id, gen = askGen, at = now(), inside = true, y0 = y, y = y }
      if id ~= "box" and id ~= "panel" and deps.haptic then deps.haptic("select") end
      return true
    end
    local p = press
    if not p or p.out or p.ptr ~= ev.id then return nil end
    if ev.phase == "moved" then
      p.y = y
      if M.rows and not p.drag and (type(p.id) == "number" or p.id == "panel") and M.nChoices > most
        and abs(y - p.y0) > SLOP * min(out.vp or 360, out.vh or 360) / 360 then
        p.drag, p.y0, p.from = true, y, M.scroll
      end
      p.inside = not p.drag and V.hitAt(x, y) == p.id
    elseif ev.phase == "released" then
      if p.drag or p.id == "panel" then press = nil
      elseif p.id == "up" or p.id == "down" then
        scrollTo, press = scrollTo + (p.id == "up" and -1 or 1) * max(1, most - 1), nil
      elseif Dg.isUp() and V.hitAt(x, y) == p.id then p.out, p.act = now(), true else press = nil end
    elseif ev.phase == "cancelled" then press = nil end
    return true
  end

  -- (another save, another game's data: who's who read again)
  function Dg.forget()
    names, people, ofTrainer, ofScript = nil, nil, {}, {}
    pagesOf, askOf = nil, nil
    last.on = false
  end
  function Dg.state() return { m = M, up = Dg.isUp(), failed = failed, press = press, passes = passes } end
  Dg._ = { letters = letters, spoken = spoken, lay = lay, flat = flat, inWords = inWords, trainer = trainer, speaker = speaker, spriteKeys = spriteKeys, nameKeys = nameKeys }
  return Dg
end
