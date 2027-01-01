-- The New Game screens' game side on FireRed, LeafGreen, Ruby, Sapphire and Emerald (src/newgame.lua, whose header has
-- the port's shape): FireRed / LeafGreen's are one scene (src.ui.game3.new_game_scene: the buttons, the world, Prof.
-- Oak), Ruby / Sapphire's and Emerald's Prof. Birch's speech at `boot.custom.newGame`. Read, never stepped: only the
-- names are typed on our keyboard, over the game's naming screen, which is told the one typed.
--
--   port = NewGameGen3(engine, deps)   deps: game() -> the engine's game ; gameId() ; K
--   port.wrap(Ng)

local floor, max, min = math.floor, math.max, math.min

return function(engine, deps)
  local port = {}
  local K = deps.K
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
  end
  local function rom(key, i)
    local Rt = engine("src.core.game3.rom_text")
    local s = Rt and (i and call(Rt.at, key, i) or not i and call(Rt.plain, key))
    return type(s) == "string" and s or ""
  end

  -- the speech -> it, FireRed / LeafGreen's
  local function scene()
    local g = deps.game()
    if type(g) ~= "table" or g.phase ~= "boot" or type(g.boot) ~= "table" then return nil end
    local b = g.boot
    if b.custom then
      local s = b.custom.newGame
      if type(s) == "table" and type(s.main) == "table" and type(s.sprites) == "table" then return s, false end
      return nil
    end
    local s = b.newGame
    local on = b.phase == "controls" or b.phase == "pikachu" or b.phase == "oak"
    if type(s) == "table" and s.win and on then return s, true end
  end
  function port.game() return deps.gameId() end
  function port.at()
    local s = scene()
    if not s then return false end
    local Help = engine("src.ui.game3.help_system")
    return not (Help and Help.isOpen and call(Help.isOpen))
  end
  port.prof = "ng.birch"

  local function naming()
    local N = engine("src.ui.game3.naming")
    return N and type(N._state) == "table" and N._state or nil
  end

  -- ------- what's printed
  local function clean(s) return (s:gsub("[%z\1-\9\11-\31]", "")) end
  -- (the lines of a text, whole ; its pages and scrolls each a line's end)
  local function book(R, id, text)
    if R.bookId == id then return end
    R.bookId = id
    local n = 0
    for line in (text .. "\n"):gmatch("(.-)[\n\f]") do
      if line ~= "" then
        n = n + 1
        R.book[n] = clean(line)
      end
    end
    R.nBook = n
  end
  -- (a page's first `count` letters, its line ends counted as the game counts them ; made again only as it grows)
  local cutOf, cutN, cutLines, cutCount = nil, -1, {}, 0
  local function cut(R, text, count)
    if cutOf ~= text or cutN ~= count then
      cutOf, cutN, cutCount = text, count, 0
      local left, from = count, 1
      for i = #cutLines, 1, -1 do cutLines[i] = nil end
      while left > 0 and from <= #text do
        local stop = text:find("\n", from, true) or #text + 1
        local at, line = from, nil
        while at < stop and left > 0 do
          local c = text:byte(at)
          at = at + (c >= 240 and 4 or c >= 224 and 3 or c >= 192 and 2 or 1)
          left = left - 1
        end
        line = text:sub(from, min(at, stop) - 1)
        cutCount = cutCount + 1
        cutLines[cutCount] = clean(line)
        from, left = stop + 1, left - 1
        if at < stop then break end
      end
    end
    for i = 1, cutCount do R.lines[i] = cutLines[i] end
    R.nLines = cutCount
  end

  local function blank(R)
    R.kind, R.who, R.female, R.both, R.ball, R.mon = "speech", nil, false, false, false, false
    R.nLines, R.arrow, R.menu, R.nItems, R.sel, R.naming, R.back = 0, false, nil, 0, 1, false, false
    R.gone, R.white, R.phase = 0, 0, nil
  end
  local function typing(R, s, rival)
    local st = naming()
    if s.naming and s.naming.stage == "input" and st and not st.finished then
      R.naming, R.max, R.rival = true, tonumber(st.maxLen) or 7, rival
      R.seed = type(st.seed) == "string" and st.seed or ""
    end
  end
  local yes, no
  local function yesNo(R, cursor)
    if not yes then
      yes, no = rom("gText_YesNo"):match("^(.-)\n(.*)$")
      if not yes or yes == "" then yes, no = rom("gMenuYesNoItems", 0), rom("gMenuYesNoItems", 1) end
    end
    R.menu, R.nItems, R.sel = "yesno", 2, cursor + 1
    R.items[1], R.items[2] = yes, no
  end
  local function slot(p, i)
    local s = p and p.slots and p.slots[i]
    return s and tonumber(s.y) or 0
  end

  -- (a cross-fade: on its way out once it's falling)
  local evaWas, falling = 16, false
  local function fades(eva)
    eva = tonumber(eva) or 16
    if eva < evaWas then falling = true elseif eva > evaWas then falling = false end
    evaWas = eva
    if eva >= 16 then falling = false end
    return falling or eva <= 0
  end

  -- ------- Ruby / Sapphire / Emerald
  local GONE = { WaitForPlayerShrink = true, FadePlayerToWhite = true, Cleanup = true, Done = true }
  local function toks(p)
    if p.woobOsBook == nil then
      local out = {}
      for i, k in ipairs(p.toks or {}) do
        out[i] = (k.t == "nl" or k.t == "para" or k.t == "scroll") and "\n" or k.s or ""
      end
      p.woobOsBook = table.concat(out)
    end
    return p.woobOsBook
  end
  local function readBirch(s, R)
    local m, sp = s.main, s.sprites
    local out = fades(s.bld and s.bld.eva)
    local function there(x) return x ~= nil and not x.invisible and not (x.blend and out) end
    local mon = sp.lotad or sp.azurill
    if there(sp.birch) then R.who = "prof"
    elseif there(sp.brendan) or there(sp.may) then R.who, R.female = "player", there(sp.may) end
    R.mon = there(mon)
    R.ball = s.ball ~= nil and s.ball.invisible ~= true and not R.mon
    if s.genderMenu or m.func == "WaitToShowGenderMenu" then R.who, R.both = "player", true end
    if s.genderMenu then
      R.menu, R.nItems, R.sel = "gender", 2, s.genderMenu.cursor + 1
      local rs = sp.azurill ~= nil
      R.items[1], R.items[2] = rom(rs and "gBirchText_Boy" or "gText_BirchBoy"), rom(rs and "gBirchText_Girl" or "gText_BirchGirl")
      R.female = s.genderMenu.cursor == 1
    elseif s.nameMenu then
      local names = call(s.presetNames, s) or {}
      R.menu, R.nItems, R.sel = "names", #names, s.nameMenu.cursor + 1
      for i = 1, #names do R.items[i] = names[i] end
    elseif s.yesNo then yesNo(R, s.yesNo.cursor) end
    if s.naming then
      R.who, R.female, R.both, R.mon, R.ball = "player", s.gender == 1, false, false, false
      typing(R, s, false)
      return
    end
    local p = s.showDialogue and s.printer or nil
    if p then
      book(R, p, toks(p))
      local n = 0
      for i = 1, #p.lines do
        if p.lines[i] ~= "" then
          n = n + 1
          R.lines[n] = p.lines[i]
        end
      end
      R.nLines = n
      R.arrow = p.active and (p.state == "clear" or p.state == "scroll_start" or p.state == "wait") or m.func == "WaitPressBeforeNameChoice"
    end
    if GONE[m.func] then
      local who = sp[m.player]
      R.who, R.female = "player", s.gender == 1
      R.gone = max(0, min(1, (1 - (who and who.scale or 1)) / 0.375))
      R.white = m.func == "Done" and 1 or m.func == "Cleanup" and slot(s.pal, 16) / 16 or 0
      R.nLines = 0
    end
  end

  -- ------- FireRed / LeafGreen
  local BTN = { [2] = { "dpad", "a", "b" }, [3] = { "start", "select", "lr" } }
  local PAGES = "sControlsGuide_Pages2And3_Strings"
  local guideFor
  local function flat(s) return (clean((s:gsub("[\n\f]", " "))):gsub("%s+", " "):gsub("^ ", "")) end
  local function readScene(s, R)
    local win = s.win
    if s.section == "controls" or s.section == "pikachu" then
      local g = s.section == "controls"
      R.kind, R.page, R.pages = g and "guide" or "world", s.currentPage or 1, 3
      -- (between the two, and before Prof. Oak: nothing yet)
      if g and not win.guide or not g and not win.pika then
        R.nRows = R.nRows or 0
        if g and (s.currentPage or 1) <= 3 then return end
        R.kind, R.nRows = "speech", 0
        return
      end
      R.nRows = R.nRows or 0
      R.back = g and R.page > 1 or not g and R.page > 1
      local key = g and win.guide.page or win.pika.text
      if guideFor ~= key then
        guideFor = key
        for i = 1, 3 do R.rows[i] = R.rows[i] or {} end
        if g then
          local n = BTN[win.guide.page]
          R.nRows = n and 3 or 1
          for i = 1, R.nRows do
            R.rows[i].btn = n and n[i] or nil
            R.rows[i].text = flat(n and rom(PAGES, (win.guide.page - 2) * 3 + i - 1) or rom("gControlsGuide_Text_Intro"))
          end
        else
          R.nRows, R.rows[1].btn, R.rows[1].text = 1, nil, flat(win.pika.text)
        end
      end
      return
    end
    guideFor = nil
    local A, pic = s.assets or {}, s.pic
    local out = s.bld and s.bld.pic and fades(s.bldAlpha and s.bldAlpha.eva)
    if not (s.bld and s.bld.pic) then evaWas, falling = 16, false end
    if pic and pic.image and not pic.hidden and not out and (s.bgVisible[2] or s.naming) then
      local im = pic.image
      R.who = im == A.oakSprite and "prof" or im == A.rivalSprite and "rival" or "player"
      R.female = im == A.girlSprite
    end
    local d
    for _, t in ipairs(s.tasks or {}) do
      if t.data and (t.data.nidoran or t.data.ball) then d = t.data end
    end
    if d and R.who == "prof" then
      local mon = d.nidoran
      R.mon = mon ~= nil and not mon.invisible and not d.ball
      R.ball = d.ball ~= nil or mon ~= nil and mon.invisible == true and (s._oakStep or 0) == 2 and not call(s.printerActive, s)
    end
    local mu = win.menu
    if mu then
      R.menu, R.nItems, R.sel = mu.kind, #mu.items, mu.cursor + 1
      for i = 1, #mu.items do R.items[i] = mu.items[i][1] end
      if mu.kind == "yesno" then yesNo(R, mu.cursor) end
      if mu.kind == "gender" then R.who, R.both, R.female = "player", true, mu.cursor == 1 end
    end
    if s.naming then
      typing(R, s, s.naming.rival)
      return
    end
    local p = win.dialog and s.printer or nil
    if p then
      if R.bookId ~= p then book(R, p, table.concat(p.pages, "\n")) end
      cut(R, p.pages[p.page] or "", p.revealed or 0)
      R.arrow = p.active and p.state == "clear"
    end
    local aff = s.bg2Affine
    if aff then
      R.gone = max(0, min(1, (1 - 256 / (aff.pa or 256)) / 0.6))
      R.white = R.gone >= 0.95 and slot(s.pal, 4) / 16 or 0
    end
  end

  function port.read(R)
    blank(R)
    local s, frlg = scene()
    if not s then
      R.kind = nil
      return
    end
    port.prof = frlg and "ng.oak" or "ng.birch"
    if frlg then readScene(s, R) else readBirch(s, R) end
  end
  function port.species()
    local s, frlg = scene()
    if frlg then return 29 end
    return s and (s.lotadSpecies or s.azurillSpecies)
  end
  function port.worldSpecies() return 25 end

  -- ------- the game's cursor
  local function cursor()
    local s, frlg = scene()
    if not s then return nil end
    if frlg then return s.win.menu, s end
    return s.genderMenu or s.nameMenu or s.yesNo, s
  end
  function port.pick(i)
    local c, s = cursor()
    if not c then return false end
    -- (Prof. Birch's two change places first: A is heard once they have)
    if s.genderMenu and s.main and s.main.func ~= "ChooseGender" then return false end
    if c.cursor ~= i - 1 then
      c.cursor = i - 1
      return not s.genderMenu
    end
    return true
  end
  function port.move(d)
    local c, s = cursor()
    if not c or s.genderMenu and s.main and s.main.func ~= "ChooseGender" then return end
    local n = s.genderMenu and 2 or s.nameMenu and #(call(s.presetNames, s) or {}) or s.yesNo and 2 or c.items and #c.items or 1
    c.cursor = max(0, min(n - 1, c.cursor + d))
  end
  function port.turn() end
  function port.name(name)
    local N = engine("src.ui.game3.naming")
    if N then call(N.close, name) end
  end

  -- ------- the game's own keyboard, as Kanto Gear shows it on its screen
  port.taps = true
  -- (FireRed / LeafGreen's letters, where the game doesn't hand its pages out)
  local function letters(...)
    local rows = { ... }
    for i, s in ipairs(rows) do
      local row = {}
      for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do row[#row + 1] = ch end
      rows[i] = row
    end
    return rows
  end
  local OWN = { letters("ABCDEF .", "GHIJKL ,", "MNOPQRS", "TUVWXYZ"), letters("abcdef .", "ghijkl ,", "mnopqrs", "tuvwxyz"),
                letters("01234", "56789", "!?\226\153\130\226\153\128/-", "\226\128\166\226\128\156\226\128\157\226\128\152'") }
  local PAGES, PAGE = { "upper", "lower", "marks" }, { upper = 1, lower = 2, marks = 3 }
  local NEXT = { upper = "SHIFT", lower = "MARKS", marks = "ABC" }
  local function rowsOf(st, i) return st.pages and st.pages[i] and st.pages[i].rows or OWN[i] end
  function port.typed()
    local st = naming()
    if not st or st.finished or st.pcPages then return nil end
    local page, row = PAGES[st.page], rowsOf(st, st.page)[st.row]
    local side = st.col > #row
    local key = side and (st.btn == 1 and NEXT[page] or st.btn == 2 and "DEL" or "OK") or row[st.col]
    return st.name, page, key == " " and "SPACE" or key, st.page * 1000 + st.row * 100 + (side and 50 + st.btn or st.col)
  end
  function port.type(text, page, key)
    local st = naming()
    if not st or st.finished or st.pcPages then return false end
    local to = PAGE[page]
    st.name, st.swapT, st.swapTo = text, nil, nil
    local btn = key == "DEL" and 2 or key == "OK" and 3 or (key == "SHIFT" or key == "MARKS" or key == "ABC") and 1
    if btn then
      st.page, st.btn, st.row = to, btn, btn == 3 and 4 or btn
      st.col = #rowsOf(st, to)[st.row] + 1
      return true
    end
    local ch = key == "SPACE" and " " or key == "\226\128\153" and not (st.pages and st.pages[3]) and "'" or key
    for p = 0, 3 do
      local at = p == 0 and to or p
      for i, row in ipairs(rowsOf(st, at)) do
        for j = 1, #row do
          if row[j] == ch then
            st.page, st.row, st.col = at, i, j
            return true
          end
        end
      end
    end
    st.page = to
    st.col = min(st.col, #rowsOf(st, to)[st.row])
    return true
  end

  -- ------- the people
  local quads = setmetatable({}, { __mode = "k" })
  function port.draw(who, female, cx, foot, h, alpha, k, shade)
    local s, frlg = scene()
    if not s then return end
    local im
    if frlg then
      local A = s.assets or {}
      im = who == "prof" and A.oakSprite or who == "rival" and A.rivalSprite or female and A.girlSprite or A.boySprite
    else
      local sp = s.sprites
      local one = who == "prof" and sp.birch or female and sp.may or sp.brendan
      im = one and one.img
    end
    if not im then return end
    local G = love.graphics
    local q = quads[im]
    if not q then
      local w, hh = im:getDimensions()
      if not frlg then hh = min(hh, 64) end
      q = { G.newQuad(0, 0, w, hh, w, im:getHeight()), w, hh }
      quads[im] = q
    end
    -- (whole dots, as many as get nearest)
    local u = max(1, floor(h * K.sc / q[3] + 0.4)) * (k or 1)
    shade = shade or 1
    G.setColor(shade, shade, shade, alpha)
    G.draw(im, q[1], floor(K.X(cx) + 0.5), floor(K.Y(foot) + 0.5), 0, u, u, floor(q[2] / 2), q[3])
  end

  -- the names, typed on ours
  function port.wrap(Ng)
    local N = engine("src.ui.game3.naming")
    if not (N and N.handleInput) then return false end
    local slot0 = rawget(N, "__woobOsNewGame")
    if not slot0 then
      slot0 = { orig = N.handleInput }
      N.__woobOsNewGame = slot0
      N.handleInput = function(input)
        if slot0.impl and slot0.impl(input) then return end
        return slot0.orig(input)
      end
    end
    slot0.impl = function(input)
      if not scene() or not Ng.typing() then return false end
      local ok, theirs = pcall(Ng.keys, input)
      return ok and not theirs
    end
    return true
  end
  return port
end
