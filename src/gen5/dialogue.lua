-- The dialogue boxes on Black / White (src/gen4/dialogue.lua's there: its header has the interface): what people say,
-- signs, Yes / No, lists of answers and the money beside them, in the player's theme; the people who matter in a look
-- of their own. The option `dialogueBoxes`, off by default, under Modern UI ; the page is every game's
-- (src/apps/dialogue_view.lua, src/dialogue_looks.lua).
--
-- Only the drawing is ours: what's said, how fast, when it goes on and what an answer does stay the game's.
--   * The game draws its words from its mode (View.draw). While ours are up the picture is drawn with a mode it has no
--     words for: put in once DSRender.begin has run, and the game's own back before anything else looks (DSHost.hud).
--   * It's left out only while our frame runs (`passes`) and every one so far went well.
--   * With both screens shown, over anything but the field, in a scene or as it saves: the game's own.
--   * Whose words they are: the cart writes "Cheren: " before what the story's people say, read from its own text whatever
--     a translation shows; else the one the balloon points at (their trainer, their model). Machines and signs: nobody.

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
local AS = { ["\226\145\173"] = "♂", ["\226\145\174"] = "♀", ["\226\146\135"] = "", ["$"] = "₽", ["㊚"] = "♂", ["㊛"] = "♀", ["\226\128\137"] = " ", ["　"] = " ", ["₧"] = "" }

-- ------- who's who: a trainer class's number, a model's number, the name the cart puts before their words
local CLASS, MODEL, NAME = {}, {}, {}
local function put(to, key, ids) for id in ids:gmatch("%S+") do to[tonumber(id) or id] = key end end
put(CLASS, "g_fire", "10") put(CLASS, "g_grass", "11") put(CLASS, "g_water", "12") put(CLASS, "g_normal", "19") put(CLASS, "g_bug", "20")
put(CLASS, "g_electric", "21") put(CLASS, "g_ground", "22") put(CLASS, "g_flying", "23") put(CLASS, "g_ice", "54") put(CLASS, "g_dragon", "55 56")
put(CLASS, "e_ghost", "78") put(CLASS, "e_fighting", "79") put(CLASS, "e_dark", "80") put(CLASS, "e_psychic", "81") put(CLASS, "champion", "89 100")
put(CLASS, "rival", "37 38") put(CLASS, "plasma", "39 77 82") put(CLASS, "n", "40 47 101") put(CLASS, "elite", "88 102")
put(CLASS, "outdoors", "17 18 24 25 27 28") put(CLASS, "school", "2 3 4 5 13 14 15 16") put(CLASS, "street", "57 58 63 72 83 92")
put(CLASS, "fighter", "6 7 45 51 53 64 73 90 91") put(CLASS, "water", "29 84 85") put(CLASS, "mountain", "26 44 74") put(CLASS, "mind", "35 36")
put(CLASS, "sky", "43 65") put(CLASS, "science", "46 52 61 62") put(CLASS, "rich", "41 42 75 76 87 93 94 95 96 98 99")
put(CLASS, "music", "30 31 32 33 68 69") put(CLASS, "ace", "49 50 70 71")
put(MODEL, "rival", "7 134") put(MODEL, "g_grass", "85") put(MODEL, "g_water", "178") put(MODEL, "g_fire", "179") put(MODEL, "g_normal", "86")
put(MODEL, "g_bug", "87") put(MODEL, "g_electric", "88") put(MODEL, "g_ground", "89") put(MODEL, "g_flying", "90") put(MODEL, "g_ice", "91")
put(MODEL, "g_dragon", "92 180") put(MODEL, "e_ghost", "93") put(MODEL, "e_dark", "94") put(MODEL, "e_fighting", "95") put(MODEL, "e_psychic", "96")
put(MODEL, "champion", "97") put(MODEL, "plasma", "98 99 100 101") put(MODEL, "n", "103") put(MODEL, "science", "104 105")
put(NAME, "rival", "Cheren Bianca") put(NAME, "g_grass", "Cilan") put(NAME, "g_water", "Cress") put(NAME, "g_fire", "Chili") put(NAME, "g_normal", "Lenora")
put(NAME, "g_bug", "Burgh") put(NAME, "g_electric", "Elesa") put(NAME, "g_ground", "Clay") put(NAME, "g_flying", "Skyla") put(NAME, "g_ice", "Brycen")
put(NAME, "g_dragon", "Drayden Iris") put(NAME, "e_ghost", "Shauntal") put(NAME, "e_dark", "Grimsley") put(NAME, "e_fighting", "Marshal")
put(NAME, "e_psychic", "Caitlin") put(NAME, "champion", "Alder Cynthia") put(NAME, "n", "N") put(NAME, "science", "Cedric Fennel Amanita")
put(NAME, "plasma", "Ghetsis Giallo Gorm Bronius Rood Zinzolin Ryoku") NAME["Team Plasma"], NAME["Professor Juniper"] = "plasma", "science"
-- (what stands before a colon and is nobody)
local NOBODY = { Aha = true, Ahead = true }
-- (the first chapters' speakers go by a word)
local KIND = { cheren = "rival", bianca = "rival", juniper = "science" }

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
  local S = { said = false, asked = nil, text = nil, shown = 0, arrow = false, money = false }
  local onAt, onNow = -10, false
  local function on()
    local t = now()
    if t - onAt > 0.25 or t < onAt then onAt, onNow = t, deps.on() and true or false end
    return onNow
  end

  -- ------- may it be ours
  local function ours(g)
    if failed or passes > PASSES or not on() or g.dualScreen or g.background ~= "field" or g.cover or g.stage or g.evolution or g.encounter
        or g.global or g.saveWindow or g.receiving or g.menu and (g.menu.recomp or g.menu.closeAt) then return false end
    local list = g.stack and g.stack.states
    return type(list) ~= "table" or #list == 0
  end
  -- (what the mode says of the words up: "say" | "ask" | "list" | "hold" (left up as people move) | "gone" (its balloon closing))
  local function kindOf(g)
    local m = g.mode
    if m == "dialogue" then return g.page and "say" end
    if m == "confirm" then return g.page and "ask" end
    if m == "services" then return g.service and g.service.box and "list" or nil end
    if m == "wipe" and g.page and not g.presenting then return "hold" end
    if m == "closeText" then return "gone" end
  end

  -- ------- the words
  -- a page's letters: list of { s, ink, nl, at } (at: the game's count once it's shown) ; nil: one no font has
  local function letters(text)
    local list, n, at, ink, i = {}, 0, 0, nil, 1
    text = tostring(text or "")
    while i <= #text do
      if text:byte(i) == 123 then return nil
      else
        local c = text:match("^" .. CHAR, i)
        if not c or #c == 1 and c:byte() < 32 and c ~= "\n" then return nil end
        i, at = i + #c, at + (c == "\n" and 0 or 1)
        local s = AS[c] or c == "\226\146\134" and K.PKMN or c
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
  -- the last message read from the cart: its bank, its number ; the cart's own text, whatever a translation has put over it
  local note = { bank = nil, id = nil }
  local raw, rawOf, bare = nil, nil, false
  local function original(bank, id)
    local cart, X = Gd.cart(), mod("src.core.game5.Text")
    if not (cart and X) then return nil end
    if rawOf ~= cart then raw, rawOf = X.new({ member = function(_, ...) return cart:member(...) end }), cart end
    bare = true
    local s = call(raw.get, raw, bank, id, true)
    bare = false
    return s
  end
  -- -> a look's key | "name" (somebody else) | nil (nobody's named)
  local function speaker(bank, id)
    local s = original(bank, id)
    if type(s) ~= "string" then return nil end
    s = s:gsub("^%s+", "")
    if s:find("^%?%?%?:") then return "name" end
    local who = s:sub(1, 30):match("^([^:\n%?!%.,{}]+):%s")
    if not who or NOBODY[who] then return nil end
    return NAME[who] or "name"
  end
  local ofTrainer = {}
  local function trainer(id)
    local got = ofTrainer[id]
    if not got then
      local cart = Gd.cart()
      local row = cart and call(cart.member, cart, "a/0/9/2", id)
      local class = type(row) == "string" and row:byte(2) or nil
      got = { key = class and CLASS[class], title = class and flat(Gd.text(191, class)) or "", who = flat(Gd.text(190, id)) or "" }
      got.name = got.title ~= "" and got.who ~= "" and got.title .. " " .. got.who or got.who ~= "" and got.who or got.title
      ofTrainer[id] = got
    end
    return got.key, got.name
  end
  -- (a trainer's own scripts: the cart's numbers for them)
  local function battles(a)
    local s = tonumber(a.script)
    return (tonumber(a.trainer) or 0) > 0 and s and (s > 3000 and s <= 3615 or s > 5000 and s <= 5615) and s % 1000 or nil
  end
  local function actorOf(g, who)
    local id = who and tonumber(who:match("^#(%d+)"))
    if not id or id == 255 then return nil end
    for _, a in ipairs(call(g.field.actors, g.field, g.player) or {}) do if a.id == id then return a end end
  end
  local talk = {}              -- (who was named last by the person being talked to: the cart names them once)
  local whoLook, whoName, whoBy, signed = nil, nil, nil, false
  local function whose(g)
    local who, obj = g.speaker, g.scriptObject
    whoLook, whoName, whoBy, signed = nil, nil, nil, false
    if talk.script ~= g.script then talk = { script = g.script } end
    if note.bank and who ~= "system" then whoBy = speaker(note.bank, note.id) end
    if whoBy then
      whoLook = L.of(whoBy)
      return
    end
    if who == nil or who == "system" then
      signed = type(obj) == "table" and obj.kind == "sign"
      return
    end
    if KIND[who] then whoLook = L.of(KIND[who]) return end
    if talk.name and not talk.more and talk.who == who and talk.bank == note.bank then
      whoLook, whoName = talk.look, talk.name
      return
    end
    local a = actorOf(g, who)
    if not a then return end
    local id = battles(a)
    if id then
      local key, name = trainer(id)
      whoLook, whoName = L.of(key), name ~= "" and name or nil
    else whoLook = L.of(MODEL[a.model]) end
  end

  -- ------- what's said, read once
  -- (a page is two lines of what's said ; every page of it, so the box keeps one size: put together as the game does)
  local said, saidWho = nil, nil
  local pageOf, page, book, texts = nil, nil, nil, nil
  local function pagesOf(g)
    local out = {}
    for part in ((said or "") .. "\f"):gmatch("(.-)\f") do
      local lines = g.font:wrap(part, 232)
      for i = 1, #lines > 1 and #lines - 1 or #lines do out[#out + 1] = lines[i] .. (lines[i + 1] and "\n" .. lines[i + 1] or "") end
    end
    return out
  end
  local function readPage(g)
    if g.page == pageOf then return page end
    local text = tostring(g.page[1] or "") .. (g.page[2] and "\n" .. g.page[2] or "")
    if not texts then
      texts, book = call(pagesOf, g) or {}, {}
      whose(g)
      for i, s in ipairs(texts) do
        local list = letters(s)
        if not list then texts, book = {}, {} break end
        local name, skip
        if i == 1 and whoBy then name, skip = spoken(list) end
        local tx = lay(list, skip or 0)
        tx.book = book
        book[i] = tx
        if name then
          whoName = name
          talk.more = talk.more or talk.name ~= nil and talk.name ~= name
          talk.name, talk.look, talk.who, talk.bank, talk.id = name, whoLook, g.speaker, note.bank, note.id
        elseif i == 1 and whoBy and talk.id == note.id and talk.bank == note.bank then
          -- (the question at the end of what they said)
          whoName = talk.name
        end
      end
    end
    pageOf, page = g.page, nil
    for i = 1, #texts do
      if texts[i] == text then page = book[i] break end
    end
    if not page then
      local list = letters(text)
      page = list and lay(list, 0) or nil
    end
    return page
  end
  local whole, nWhole = {}, 0
  -- a line said all at once (a list's question or a word on its row)
  local function readWhole(g, s)
    local tx = whole[s]
    if tx == nil then
      if nWhole > 60 then whole, nWhole = {}, 0 end
      local list = letters(table.concat(g.font:wrap(s, 232), "\n"))
      tx = list and lay(list, 0) or false
      whole[s], nWhole = tx, nWhole + 1
    end
    return tx or nil
  end

  -- ------- the answers
  local askOf, askOk, askGen = nil, false, 0
  local words = {}
  local function readList(s)
    if askOf == s.rows then return askOk end
    askOf, askOk, askGen, press = s.rows, true, askGen + 1, nil
    for i = 1, #s.rows do
      words[i] = flat(tostring(s.rows[i]))
      if not words[i] then askOk, words[i] = false, "" end
    end
    return askOk
  end
  local function readYes(g)
    if askOf ~= g.page then
      askOf, askGen, press = g.page, askGen + 1, nil
      words[1], words[2] = flat(g.text:get(430, 22, true)), flat(g.text:get(430, 23, true))
      askOk = words[1] ~= nil and words[2] ~= nil and words[1] ~= "" and words[2] ~= ""
    end
    return askOk
  end

  -- ------- the game's own draw, stood in for
  -- reads what it would write into S ; false: something here only the game can draw
  local function take(g, kind)
    local text, shown, arrow, list, yes = nil, 1e9, false, nil, false
    local prints = kind == "say" or kind == "ask" or kind == "list" and g.service.box.prompt and g.page
    if prints then
      text = readPage(g)
      if not text then return false end
      local printing = g:printing()
      if printing then shown = max(0, floor((g.printTime or 0) * (g.printRate or 30))) end
      arrow = kind == "say" and not printing
      if kind == "ask" and not printing then
        if not readYes(g) then return false end
        yes = true
      elseif kind == "list" and not printing then list = g.service end
    elseif kind == "hold" then
      text = readPage(g)
      if not text then return false end
    elseif kind == "list" then
      local s = g.service
      list = s
      local about = s.box.about and s.box.about[s.index] or s.title ~= "" and s.title
      if about then
        text = readWhole(g, about)
        if not text then return false end
        whoLook, whoName, signed = nil, nil, false
      end
    end
    if list and not readList(list) then return false end
    S.said, S.text, S.shown, S.arrow = text ~= nil, text, shown, arrow
    S.list, S.yes = list, yes
    S.money = g.moneyBox and g.player.money or false
    return true
  end
  local function fail(err)
    failed = true
    if deps.log then deps.log("the game's own dialogue boxes are back: %s", tostring(err)) end
  end
  local function clear() S.said, S.list, S.yes, S.money = false, nil, false, false end
  local impl, held = {}, { g = nil }
  local OUT = "woobOs"         -- (a mode the game has no words for)
  local function back()
    local g = held.g
    if not g then return end
    held.g = nil
    if g.mode == OUT then g.mode = held.mode end
    if held.money ~= nil then g.moneyBox = held.money end
  end
  function impl.begin(o, g, ...)
    back()
    o(g, ...)
    passes = passes + 1
    if g ~= H.game() or not ours(g) then return end
    local kind = kindOf(g)
    if not kind and not g.moneyBox then return end
    local ok, got = pcall(take, g, kind)
    if not ok then fail(got) end
    if not (ok and got) then
      clear()
      -- (the game's box is up: ours isn't left fading over it)
      up, goneAt = false, -10
      return
    end
    held.g, held.mode, held.money = g, g.mode, g.moneyBox
    if kind then g.mode = OUT end
    g.moneyBox = nil
  end
  function impl.hud(o, ...)
    back()
    return o(...)
  end
  function impl.draw(o, ...)
    local ok, err = pcall(o, ...)
    back()
    if not ok then error(err, 0) end
  end
  function impl.say(o, g, text, ...)
    -- (a line of the engine's own, not the cart's: nobody's number is on it)
    if not note.fresh and g.speaker ~= saidWho then note.bank, note.id = nil, nil end
    said, texts, saidWho, note.fresh = text, nil, g.speaker, false
    return o(g, text, ...)
  end
  function impl.get(o, x, bank, id, story)
    if story and not bare then note.bank, note.id, note.fresh = bank, id, true end
    return o(x, bank, id, story)
  end
  function Dg.wrap()
    local View, Render, Host, Text = mod("src.core.game5.View"), mod("src.mods.DSRender"), mod("src.mods.DSHost"), mod("src.core.game5.Text")
    local g = H.game()
    local Game = g and getmetatable(g)
    Game = Game and Game.__index
    if not (View and View.draw and Render and Render.begin and Host and Host.hud and Text and Text.get and type(Game) == "table" and Game.say) then return false end
    local slot = rawget(View, "__woobOsDialogue")
    if not slot then
      slot = {}
      View.__woobOsDialogue = slot
      local function around(cls, name, method)
        local inner = cls[name]
        cls[name] = function(...) return slot.impl[method](inner, ...) end
      end
      around(View, "draw", "draw")
      around(Render, "begin", "begin")
      around(Host, "hud", "hud")
      around(Text, "get", "get")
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
        if S.list and g.service == S.list and S.list.rows[p.id] then
          S.list.index = p.id
          Dg.tap("a")
        elseif S.yes and g.mode == "confirm" and p.id <= 2 then
          g.cursor = p.id
          Dg.tap("a")
        end
      end
    end
    if t >= stay + UP then press = nil end
  end
  local function setAnswers(g, t)
    local n = 0
    if S.list then
      n = #S.list.rows
      M.sel, M.yesno = S.list.index, false
    elseif S.yes then n, M.sel, M.yesno = 2, g.cursor == 2 and 2 or 1, true end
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
  -- how much of the picture the game's own fade leaves
  local function clearness(g)
    local S5 = mod("src.core.game5.Scenes")
    local _, k = call(S5 and S5.brightness, g)
    return 1 - max(0, min(1, tonumber(k) or 0))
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
    if not (S.said or S.list or S.yes or S.money) then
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
    info(money, S.money, "₽")
    pressStep(t)
    M.fade = clearness(g)
    M.enter = max(0, min(1, (t - openAt) / ENTER))
    return draw(G, vp, area, t)
  end
  function Dg.frame(G, vp, area)
    if failed then return false end
    passes = 0
    local ok, got = pcall(step, G, vp, area)
    clear()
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
    ofTrainer, whole, nWhole, talk = {}, {}, 0, {}
    pageOf, page, texts, askOf, raw, rawOf = nil, nil, nil, nil, nil, nil
  end
  function Dg.state() return { m = M, up = Dg.isUp(), failed = failed, press = press, passes = passes, by = whoBy, said = S } end
  Dg._ = { letters = letters, spoken = spoken, speaker = speaker, original = original, CLASS = CLASS, MODEL = MODEL, NAME = NAME }
  return Dg
end
