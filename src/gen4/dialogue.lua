-- The dialogue boxes on HeartGold / SoulSilver (the option `dialogueBoxes`, off by default; under Modern UI): what people
-- say, signs, Yes / No, lists of answers and the little windows by them, in the player's theme; the people who matter in
-- a look of their own. The same page as Gen 3's (src/apps/dialogue_view.lua, src/dialogue_looks.lua, the scenes).
--
--   Dg = Dialogue(H, Gd, deps)   deps: K, T, view, looks ; on() -> the option ; has(ch) -> our fonts have that letter ;
--     now() ; tap(btn) (a real press, for the next step) ; haptic(kind) ; log(fmt, ...) ; people (src/gen4/dialogue_who.lua)
--   Dg.wrap()                once per process (game.ready)
--   Dg.frame(G, vp, area) -> true while one's up (the shell: render.hud, nothing else of ours open)
--   Dg.pointer(ev) -> true | nil ; Dg.isUp() ; Dg.forget() ; Dg.state() (tests, drivers)
--
-- Only the drawing is ours: what's said, how fast, when it goes on and what an answer does stay the game's.
--   * The field's `Hud.draw` is stood in for: what it would write is read from the game's own fields (dialog, textTime,
--     pages, prompt, list ...), and it draws everything else (the place's name, the arrows, its fades) as ever.
--   * The game's own box is left out only while our frame runs (`passes`) and every one so far went well.
--   * With both screens shown the answers are buttons on the lower one: the game's own.
--   * Whose words they are: by the message's bank and number in the cart (`Script.message` notes them), whose own text
--     names its speaker, whatever a translation shows; else by that address (`people`: Mom's never say it's her), else by
--     the person talked to (their trainer, their sprite).

local max, min, floor = math.max, math.min, math.floor
local ENTER, LEAVE, RISE = 0.26, 0.12, 0.30
local AWAY, FRESH = 0.30, 0.5
local DOWN, HOLD, UP = 0.05, 0.08, 0.10
local MOST, PASSES = 7, 3
local INKS = {
  ["1"] = { light = { 214, 30, 44 }, dark = { 255, 128, 128 } },
  ["2"] = { light = { 32, 86, 214 }, dark = { 140, 190, 255 } },
  ["3"] = { light = { 14, 134, 62 }, dark = { 122, 226, 142 } },
}
local CHAR = "[%z\1-\127\194-\244][\128-\191]*"
local SIGNS = { ["♂"] = true, ["♀"] = true }
local AS = { ["$"] = "₽", ["㊚"] = "♂", ["㊛"] = "♀", ["\226\128\137"] = " ", ["　"] = " ", ["₧"] = "" }

-- ------- who's who: a trainer class's number, a sprite's number, the name the cart puts before their words
local CLASS, SPRITE, NAME = {}, {}, {}
local function put(to, key, ids) for id in ids:gmatch("%S+") do to[tonumber(id) or id] = key end end
put(CLASS, "g_flying", "66") put(CLASS, "g_bug", "67") put(CLASS, "g_normal", "70") put(CLASS, "g_ghost", "72")
put(CLASS, "g_ice", "73") put(CLASS, "g_steel", "74") put(CLASS, "g_fighting", "75") put(CLASS, "g_dragon", "76")
put(CLASS, "g_rock", "98") put(CLASS, "g_water", "103") put(CLASS, "g_electric", "104") put(CLASS, "g_grass", "105")
put(CLASS, "g_poison", "106") put(CLASS, "g_psychic", "107") put(CLASS, "g_fire", "108")
put(CLASS, "elite", "87 97 99 100 101 102") put(CLASS, "e_dark", "88") put(CLASS, "e_poison", "89") put(CLASS, "e_fighting", "112")
put(CLASS, "champion", "86 109") put(CLASS, "rival", "23 110") put(CLASS, "rocket", "55 62 114 116 117 118 124")
put(CLASS, "bug", "6") put(CLASS, "outdoors", "4 5 7 16 17 18 39 40 71") put(CLASS, "water", "11 42 43 44 45 46 80")
put(CLASS, "mountain", "9 37 48 59 68") put(CLASS, "fighter", "10 14 19 28") put(CLASS, "spirit", "47 79 82 111")
put(CLASS, "mind", "31 49 50 120") put(CLASS, "sky", "30 56 69 115") put(CLASS, "science", "41 51 78 113")
put(CLASS, "street", "12 13 57 63 64 65") put(CLASS, "rich", "15 20 21 32 33 34 35 36") put(CLASS, "school", "2 3 8 22 60 61 77 122")
put(CLASS, "music", "52 58 85") put(CLASS, "dragon", "29") put(CLASS, "ace", "24 25 27 53 54 121")
put(SPRITE, "g_flying", "352") put(SPRITE, "g_bug", "353") put(SPRITE, "g_normal", "354") put(SPRITE, "g_ghost", "355")
put(SPRITE, "g_fighting", "356") put(SPRITE, "g_steel", "357") put(SPRITE, "g_ice", "358") put(SPRITE, "g_dragon", "359")
put(SPRITE, "elite", "360") put(SPRITE, "e_poison", "361") put(SPRITE, "e_fighting", "362") put(SPRITE, "e_dark", "363")
put(SPRITE, "champion", "211 364 421 422 1019") put(SPRITE, "g_electric", "368") put(SPRITE, "g_psychic", "369")
put(SPRITE, "g_water", "370") put(SPRITE, "g_grass", "371") put(SPRITE, "g_poison", "372") put(SPRITE, "g_rock", "373")
put(SPRITE, "g_fire", "374") put(SPRITE, "rival", "375") put(SPRITE, "rocket", "221 222 223 224 294")
put(NAME, "g_flying", "Falkner") put(NAME, "g_bug", "Bugsy") put(NAME, "g_normal", "Whitney") put(NAME, "g_ghost", "Morty")
put(NAME, "g_fighting", "Chuck") put(NAME, "g_steel", "Jasmine") put(NAME, "g_ice", "Pryce") put(NAME, "g_dragon", "Clair")
put(NAME, "g_rock", "Brock") put(NAME, "g_water", "Misty") put(NAME, "g_grass", "Erika") put(NAME, "g_poison", "Janine")
put(NAME, "g_psychic", "Sabrina") put(NAME, "g_fire", "Blaine") NAME["Lt. Surge"] = "g_electric"
put(NAME, "elite", "Will Darach Thorton Argenta Dahlia Palmer") put(NAME, "e_poison", "Koga") put(NAME, "e_fighting", "Bruno") put(NAME, "e_dark", "Karen")
put(NAME, "champion", "Lance Steven Cynthia Red") put(NAME, "rival", "Blue") put(NAME, "rocket", "Petrel Proton Ariana Archer Giovanni")
-- (named, in the plain box)
put(NAME, "name", [[Lyra Ethan Mom Buena Eusine Daisy Kurt Mary Winston Wake Serena Primo Monica Frieda Santos Tuscany Arthur Sunny
  Wesley Copycat Kipp Josh Barry Ed Abby Benny Don Cindy Bill William Samuel Zuki Director Manager Baoba Irene Kate Jenn Riley Cheryl
  Marley Mira Buck Ben Magnus Maximo Maylene Caitlin Elder Amphy Jo Zoe Amy Mimi Ida Elan Cameron]])
for _, s in ipairs({ "Professor Elm", "Professor Oak", "Jo & Zoe", "FARFETCH’D" }) do NAME[s] = "name" end

return function(H, Gd, deps)
  local Dg = { tap = deps.tap, has = deps.has }
  local K, T, V, L = deps.K, deps.T, deps.view, deps.looks
  local engine = H.engine
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
  end
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local mods = {}
  local function mod(name)
    local m = mods[name]
    if m == nil then
      m = engine(name) or false
      mods[name] = m
    end
    return m or nil
  end

  local M = { infos = {}, nInfos = 0, choices = {}, nChoices = 0, base = 0, nShow = 0, sel = 0, cols = 1, shown = 0,
              enter = 1, rise = 1, fade = 1, pressK = 0 }
  local failed, passes, inPass = false, 99, false
  local shownAt, openAt, askAt, goneAt = -10, -10, -10, -10
  local up, press, outW = false, nil, nil
  -- what the game would have written since our last frame
  local S = { said = false, asked = nil, text = nil, shown = 0, arrow = false, money = false, saved = false, coins = false, floor = false }
  local onAt, onNow = -10, false
  local function on()
    local t = now()
    if t - onAt > 0.25 or t < onAt then onAt, onNow = t, deps.on() and true or false end
    return onNow
  end

  -- ------- may it be ours
  local function clearOf(g)
    local list = g.stack and g.stack.states
    return type(list) ~= "table" or #list == 0
  end
  local function ours(g)
    if failed or passes > PASSES or not on() or H.both(g) or g.choice or g.menu or g.title or g.pc or g.battle or g.namingScreen then return false end
    local m = g.motion
    if g.shade and g.shade.cover or m and (m.shutter and m.shutter > 0 or m.wipe) then return false end
    return clearOf(g)
  end

  -- ------- the words
  -- a page's letters: list of { s, ink, nl, at } (at: the game's count, in bytes, once it's shown) ; nil: one no font has
  local function letters(text)
    local list, n, at, ink, i = {}, 0, 0, nil, 1
    text = tostring(text or "")
    while i <= #text do
      if text:byte(i) == 4 then
        ink, i = INKS[text:sub(i + 1, i + 1)], i + 2
      else
        local c = text:match("^" .. CHAR, i)
        if not c or #c == 1 and c:byte() < 32 and c ~= "\n" then return nil end
        i, at = i + #c, at + #c
        local s = AS[c] or c == "₦" and K.PKMN or c
        if #s > 1 and s == c and not SIGNS[s] and Dg.has and not Dg.has(s) then return nil end
        n = n + 1
        list[n] = { s = s, ink = ink, nl = c == "\n", at = at }
      end
    end
    list.n = n
    return list
  end
  -- the name before the words, and the letters it takes
  local function spoken(list)
    local name = ""
    for i = 1, min(list.n, 28) do
      local s = list[i].s
      if list[i].nl then return nil end
      if s == ":" or s == "：" then
        name = name:gsub("%s+$", "")
        if name == "" then return nil end
        while list[i + 1] and (list[i + 1].nl or list[i + 1].s == " " or list[i + 1].s == "\194\160") do i = i + 1 end
        return name, i
      end
      name = name .. s
    end
  end
  local function lay(list, skip)
    local tx = { lines = {}, skip = skip, n = list.n - skip, at = {} }
    local ln, run
    for i = skip + 1, list.n + 1 do
      local c = list[i]
      if not ln then
        ln, run = { n = 0, runs = {} }, nil
        tx.lines[#tx.lines + 1] = ln
      end
      if c then tx.at[i - skip] = c.at end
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
    tx.book = { tx }
    return tx
  end
  local function flat(text)
    local list = letters(text)
    if not list then return nil end
    local s = ""
    for i = 1, list.n do s = s .. (list[i].nl and " " or list[i].s) end
    return (s:gsub("♂", " (M)"):gsub("♀", " (F)"):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
  end

  -- ------- whose words they are
  -- the messages a script has read lately: their text as it's said -> bank, number, what's put in it
  local notes, noteAt = {}, 0
  local function noted(text)
    for i = 1, #notes do if notes[i].text == text then return notes[i] end end
  end
  -- the cart's own text, whatever a translation has put over it ; the text as it's shown
  local raw, rawOf, asShown = nil, nil, nil
  local SLOTS = setmetatable({}, { __index = function(_, k) return "{" .. tostring(k) .. "}" end })
  local LAY = { plain = true }
  local function original(bank, index)
    local cart, D = Gd.cart(), mod("src.core.game4.Dialogue")
    if not (cart and D) then return nil end
    if rawOf ~= cart then
      rawOf = cart
      raw, asShown = call(D.new, { member = function(_, ...) return cart:member(...) end }), call(D.new, cart)
    end
    return raw and call(D.message, raw, bank, index, SLOTS, LAY), asShown and call(D.message, asShown, bank, index, SLOTS, LAY)
  end
  -- -> a look's key | "name" (somebody else) | nil (nobody's named) ; whether it begins with somebody's name put in it
  local function speaker(note, p)
    local s = original(note.bank, note.index)
    if type(s) ~= "string" then return nil end
    local who = s:sub(1, 40):match("^%s*([^:\n%?!]+):%s")
    if not who then return nil, s:sub(1, 1) == "{" end
    local slot = tonumber(who:match("^{(%d+)}$"))
    if slot then
      local v = note.slots and note.slots[slot]
      return v ~= nil and v == p.rivalName and "rival" or "name"
    end
    if NAME[who] then return NAME[who] end
    -- (a Pokémon: its name in capitals)
    if #who >= 3 and not who:find("[%l%d ]") then return "name" end
  end
  local ofTrainer = {}
  local function trainer(id, p)
    local got = ofTrainer[id]
    if not got then
      local Tr = mod("src.core.game4.battle.Trainer")
      local cart = Gd.cart()
      local class = Tr and cart and call(Tr.class, cart, id)
      got = { class = class, key = class and CLASS[class], title = class and flat(Gd.text(730, class)) or "", who = flat(Gd.text(729, id)) or "" }
      ofTrainer[id] = got
    end
    local who = got.class == 23 and flat(p.rivalName) or got.who
    return got.key, got.title ~= "" and who ~= "" and got.title .. " " .. who or who ~= "" and who or got.title
  end
  local function isSign(ev)
    if ev.actor or not ev.id or not ev.data then return false end
    for _, b in ipairs(ev.data.background or {}) do if b.id == ev.id and b.kind ~= 2 then return true end end
    return false
  end
  -- somebody the cart doesn't name there -> their look, their name as the rest of the game has it
  local people = deps.people or { PEOPLE = {}, SAID = {} }
  local called = {}
  local function person(key, p)
    local who = people.PEOPLE[key]
    local name
    if who.player then name = flat(p[who.player])
    elseif who.word then name = T(who.word)
    else
      local _, s = original(who.at[1], who.at[2])
      if called[key] == nil or called[key].from ~= s then
        local list = s and letters(s:match("^[^\r\n\f]*"))
        called[key] = { from = s, name = list and spoken(list) or false }
      end
      name = called[key].name
    end
    return L.of(who.look), name and name ~= "" and name or nil
  end
  local talk = {}              -- (who was named last by the person being talked to: the cart names them once)
  local whoLook, whoName, whoBy, signed = nil, nil, nil, false
  local function whose(text, g)
    local ev, p = g.events or {}, g.player or {}
    local note = noted(text)
    local actor = ev.actor
    whoLook, whoName, whoBy, signed = nil, nil, nil, false
    if talk.thread ~= ev.thread then talk = { thread = ev.thread } end
    local slotted
    if note then whoBy, slotted = speaker(note, p) end
    if whoBy then whoLook = L.of(whoBy) return note end
    local key
    if note and people.SAID[note.bank] then key = people.SAID[note.bank][note.index] end
    if key then whoLook, whoName = person(key, p) end
    if key ~= nil then return note end
    if not ev.thread then return note end
    signed = isSign(ev)
    if signed or slotted or type(actor) ~= "table" then return note end
    if note and talk.name and not talk.more and talk.actor == actor and talk.bank == note.bank then
      whoLook, whoName = talk.look, talk.name
    elseif actor.trainer and (not note or note.bank ~= 40) then
      local key, title = trainer(actor.trainer, p)
      whoLook, whoName = L.of(key), title ~= "" and title or nil
    else whoLook = L.of(SPRITE[actor.sprite]) end
    return note
  end

  -- ------- what's said, read once
  local said, lastSaid = nil, nil       -- (the whole text, from Game4.say)
  local pagesOf, book, unread = nil, nil, false
  local function readBook(g)
    if g.pages ~= pagesOf then
      pagesOf, book, unread = g.pages, {}, false
      local note = whose(said, g)
      local rolls, nRolls = nil, 0
      if type(said) == "string" and g.hud then rolls, nRolls = call(Gd.rolls, said, g.hud.font) end
      for i = 0, #g.pages do
        local text = i == 0 and g.dialog or g.pages[i]
        local list = letters(text)
        if not list then unread = true break end
        local name, skip
        if i == 0 and whoBy then name, skip = spoken(list) end
        -- (the line the last page ended with, moved up: `from`, the game's count once it's out)
        local from
        if i > 0 and rolls and rolls[nRolls - #g.pages + i] and (i == 1 and g.dialog or g.pages[i - 1]):match("[^\n]*$") == text:match("^[^\n]*") then
          for k = 1, list.n do
            from = list[k].at
            if list[k].nl then break end
          end
          if #book[i].lines == 1 then skip = book[i].skip end
        end
        local tx = lay(list, skip or 0)
        tx.from = from
        tx.book = book
        book[i + 1] = tx
        if name then
          whoName = name
          local ev = g.events or {}
          talk.more = talk.more or talk.name ~= nil and talk.name ~= name
          talk.name, talk.look, talk.actor, talk.bank = name, whoLook, ev.actor, note and note.bank
        end
      end
      if not unread then lastSaid = g.pages[#g.pages] or g.dialog end
    end
    if unread then return nil end
    return book[#book - #g.pages]
  end
  local whole, nWhole = {}, 0
  -- a line said all at once (a list's question or a word on its row, an icon's, a notice)
  local function readWhole(s, keep)
    if keep and s == lastSaid and book and not unread and #book > 0 then return book[#book] end
    local tx = whole[s]
    if tx == nil then
      if nWhole > 60 then whole, nWhole = {}, 0 end
      local list = letters(s)
      tx = list and lay(list, 0) or false
      whole[s], nWhole = tx, nWhole + 1
    end
    return tx or nil
  end

  -- ------- the answers
  local askOf, askOk, askGen = nil, false, 0
  local YES, words = {}, {}
  local function readList(l)
    if askOf == l then return askOk end
    askOf, askOk, askGen, press = l, true, askGen + 1, nil
    for i = 1, #l.items do
      local it = l.items[i]
      local c = it.column
      local s = flat(c and (tostring(c.head or "") .. "  " .. tostring(c.text or "")) or it.text or "")
      if not s then askOk = false end
      words[i] = s or ""
    end
    return askOk
  end
  local function readYes(g)
    if askOf ~= g.pages then
      askOf, askGen, press = g.pages, askGen + 1, nil
      words[1], words[2] = flat(Gd.text(191, 46)), flat(Gd.text(191, 47))
      askOk = words[1] ~= nil and words[2] ~= nil and words[1] ~= "" and words[2] ~= ""
    end
    return askOk
  end

  -- ------- the game's own draw, stood in for
  -- reads what it would write into S ; false: something here only the game can draw
  local function take(g)
    local text, shown, arrow, list, yes = nil, 1e9, false, nil, false
    local l = g.list
    if l then
      if not readList(l) then return false end
      list = l
      local it = l.items[l.cursor]
      local s = it and it.hint or l.question
      if s then
        text = readWhole(s, true)
        if not text then return false end
      end
    elseif g.unlock and g.unlock.message then
      text = readWhole(g.unlock.message, true)
      if not text then return false end
    elseif g.dialog and g.pages then
      text = readBook(g)
      if not text then return false end
      -- (the game would type that line again: it goes on from its end)
      if text.from and (g.textTime or 0) < text.from then g.textTime = text.from end
      shown = g.textTime or 0
      if not g:isPrinting() then
        if g.prompt and not g.pages[1] then
          if not readYes(g) then return false end
          yes = true
        else arrow = g.pages[1] ~= nil or g.more == true end
      end
    elseif (g.toastTimer or 0) > 0 and g.toast then
      text = readWhole(g.toast)
      if not text then return false end
      whoLook, whoName, signed = nil, nil, false
    end
    S.said, S.text, S.shown, S.arrow = text ~= nil, text, shown, arrow
    S.list, S.yes = list, yes
    S.money, S.saved = g.showMoney and g.player.money or false, l and g.showSavings and (g.player.savings or 0) or false
    local box = g.floorBox
    S.floor = box and box.map == g.player.map and g.player.vars[tostring(box.var)] ~= 0xffff and box or false
    local B = mod("src.core.game4.field.Boxes")
    local pt = B and B.get(g, "points")
    S.coins = false
    if pt and pt.kind == 0 then
      local _, n = B.count(g.player, 0)
      S.coins = n or 0
    end
    return true
  end
  local function fail(err)
    failed = true
    if deps.log then deps.log("the game's own dialogue boxes are back: %s", tostring(err)) end
  end
  local impl = {}
  function impl.draw(o, hud, g)
    passes = passes + 1
    if inPass or not ours(g) then return o(hud, g) end
    local ok, got = pcall(take, g)
    if not ok then fail(got) end
    if not (ok and got) then
      S.said, S.list, S.yes = false, nil, false
      S.money, S.saved, S.coins, S.floor = false, false, false, false
      -- (the game's box is up: ours isn't left fading over it)
      up, goneAt = false, -10
      return o(hud, g)
    end
    -- (it draws the rest: its lists and money put out of its sight, its words and arrows below left undrawn)
    local list, money, box, pt = g.list, g.showMoney, g.floorBox, nil
    g.list, g.showMoney = nil, nil
    if S.floor then g.floorBox = nil end
    if S.coins then pt = g.boxes.points g.boxes.points = nil end
    inPass = true
    local okD, err = pcall(o, hud, g)
    inPass = false
    g.list, g.showMoney = list, money
    if S.floor then g.floorBox = box end
    if pt then g.boxes.points = pt end
    if not okD then error(err, 0) end
  end
  -- (its words, its buttons, its arrow)
  function impl.part(o, ...) if not inPass then return o(...) end end
  function impl.say(o, g, text, ...)
    said = text
    return o(g, text, ...)
  end
  function impl.message(o, s, bank, index, slots)
    o(s, bank, index, slots)
    if type(s.pending) == "string" then
      noteAt = noteAt % 4 + 1
      local n = notes[noteAt] or {}
      n.text, n.bank, n.index = s.pending, bank, index
      n.slots = {}
      for i, v in pairs(slots or s.buffers or {}) do n.slots[i] = v end
      notes[noteAt] = n
    end
  end
  function Dg.wrap()
    local Hud, Sc = mod("src.core.game4.Hud"), mod("src.core.game4.field.Script")
    local g = H.game()
    local Game = g and getmetatable(g)
    Game = Game and Game.__index
    if not (Hud and Hud.draw and Hud.message and Sc and Sc.message and type(Game) == "table" and Game.say) then return false end
    local slot = rawget(Hud, "__woobOsDialogue")
    if not slot then
      slot = {}
      Hud.__woobOsDialogue = slot
      local function around(cls, name, method)
        local inner = cls[name]
        cls[name] = function(...) return slot.impl[method](inner, ...) end
      end
      around(Hud, "draw", "draw")
      for _, name in ipairs({ "message", "yesNo", "arrow", "focusIndicator" }) do around(Hud, name, "part") end
      around(Sc, "message", "message")
      around(Game, "say", "say")
    end
    slot.impl = impl
    return true
  end

  -- ------- the frame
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
      local g = H.game()
      if p.id == "box" then Dg.tap("a")
      elseif g and p.gen == askGen then
        if S.list and g.list == S.list and S.list.items[p.id] then
          S.list.cursor = p.id
          Dg.tap("a")
        elseif S.yes and g.prompt and p.id <= 2 then
          g.no = p.id == 2
          Dg.tap("a")
        end
      end
    end
    if t >= stay + UP then press = nil end
  end
  local function setAnswers(g, t)
    local n = 0
    if S.list then
      n = #S.list.items
      M.sel, M.yesno = S.list.cursor, false
    elseif S.yes then n, M.sel, M.yesno = 2, g.no and 2 or 1, true end
    M.nChoices, M.cols = n, 1
    if n == 0 then
      M.nShow, M.base, askAt = 0, 0, t
    else
      for i = 1, n do M.choices[i] = words[i] end
      M.nShow = min(n, MOST)
      M.base = max(0, min(n - M.nShow, max(M.sel - M.nShow, min(M.base, M.sel - 1))))
    end
    M.rise = max(0, min(1, (t - askAt) / RISE))
  end
  local money = { key = "tc.money" }
  local saved, coins, onFloor = { key = "dialogue.savings" }, { key = "tc.rec.coins" }, { key = "dialogue.floor" }
  local function info(k, v, how)
    if v == false or v == nil then return end
    local lang = T.code and T.code()
    if k.of ~= v or k.lang ~= lang then
      k.of, k.lang = v, lang
      local num = type(v) == "number" and (T.commas and T.commas(v) or tostring(v))
      k.value, k.label = num and how .. num or flat(v.name) or "", T(k.key)
    end
    M.nInfos = M.nInfos + 1
    M.infos[M.nInfos] = k
  end
  -- how much of the picture the game's own fade leaves (one under the words, a call's black, leaves them)
  local function clearness(g)
    local s = g.shade
    if s then
      if s.under then return 1 end
      if not (s.time and s.length) then return 1 end
      local f = min(1, floor(s.time * 30) / max(1, floor(s.length * 30)))
      return s.out and 1 - f or f
    end
    local o = g.fade and g.fade / 0.22 or g.motion and tonumber(g.motion.opacity) or 0
    return 1 - max(0, min(1, o))
  end
  local sizeW, sizeH = nil, nil
  local function draw(G, vp, area, t)
    if sizeW and (sizeW ~= vp.width or sizeH ~= vp.height) then V.flush() end
    sizeW, sizeH = vp.width, vp.height
    V.draw(G, vp, area, M, t)
    return true
  end
  local function step(G, vp, area)
    local t, g = now(), H.game()
    if not g then return false end
    if not (S.said or S.list or S.yes or S.money or S.saved or S.coins or S.floor) then
      if up then up, goneAt = false, t end
      local k = 1 - (t - goneAt) / LEAVE
      if k > 0 and k <= 1 and outW == vp.width and ours(g) then
        M.fade, M.arrow, M.pressId = k, false, nil
        return draw(G, vp, area, t)
      end
      press = nil
      return false
    end
    if not up and t - goneAt > AWAY then openAt = t end
    up, shownAt, outW = true, t, vp.width
    M.text, M.arrow, M.look, M.name, M.sign = nil, false, nil, nil, false
    if S.said then
      local tx = S.text
      local n = tx.n
      if S.shown < 1e8 then
        n = 0
        local count = floor(S.shown + 1e-6)
        while n < tx.n and tx.at[n + 1] <= count do n = n + 1 end
      end
      M.text, M.shown, M.arrow = tx, n >= tx.n and tx.n + 1 or n, S.arrow
      M.look, M.name, M.sign = whoLook, whoName, signed
    end
    setAnswers(g, t)
    M.nInfos = 0
    info(money, S.money, "₽") info(saved, S.saved, "₽") info(coins, S.coins, "") info(onFloor, S.floor, "")
    pressStep(t)
    M.fade = clearness(g)
    M.enter = max(0, min(1, (t - openAt) / ENTER))
    return draw(G, vp, area, t)
  end
  function Dg.frame(G, vp, area)
    if failed then return false end
    passes = 0
    local ok, got = pcall(step, G, vp, area)
    S.said, S.list, S.yes = false, nil, false
    S.money, S.saved, S.coins, S.floor = false, false, false, false
    if not ok then fail(got) return false end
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
      if id == "box" and M.nChoices > 0 then return true end
      press = { ptr = ev.id, id = id, gen = askGen, at = now(), inside = true }
      if id ~= "box" and deps.haptic then deps.haptic("select") end
      return true
    end
    local p = press
    if not p or p.out or p.ptr ~= ev.id then return nil end
    if ev.phase == "moved" then p.inside = V.hitAt(x, y) == p.id
    elseif ev.phase == "released" then
      if Dg.isUp() and V.hitAt(x, y) == p.id then p.out, p.act = now(), true else press = nil end
    elseif ev.phase == "cancelled" then press = nil end
    return true
  end

  function Dg.forget()
    ofTrainer, notes, noteAt, whole, nWhole, talk, called = {}, {}, 0, {}, 0, {}, {}
    pagesOf, askOf, raw, rawOf = nil, nil, nil, nil
  end
  function Dg.state() return { m = M, up = Dg.isUp(), failed = failed, press = press, passes = passes, by = whoBy, said = S } end
  Dg._ = { letters = letters, spoken = spoken, speaker = speaker, original = original, person = person, CLASS = CLASS, SPRITE = SPRITE, NAME = NAME }
  return Dg
end
