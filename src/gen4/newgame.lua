-- The New Game screens' game side on HeartGold / SoulSilver (src/newgame.lua, whose header has the port's shape): the
-- engine's introduction (src/core/game4/field/Intro.lua) -- the topics, their pages, Prof. Oak's speech, boy or girl, the
-- name. Read, never stepped: only the name is typed on our keyboard, over the game's naming screen, which is told it.
--
--   port = NewGameGen4(H, Gd, deps)   deps: K, T
--   port.wrap(Ng)

local floor, max, min = math.floor, math.max, math.min
local BANK = 219
-- (the pages of the two topics, Intro.lua's own order; after the last one it asks whether that was understood)
local GUIDES = { { 9, 10, 11, 12, 23, 13, 14, 15, 16, 17 }, { 28, 29, 30, 31, 32, 33 } }
local TOPICS, ASK, NAME, BALL, AFTER = 7, 26, 40, 35, 36
-- (when Marill's ball opens, when the player starts to shrink and is gone: its own counts)
local RELEASE, SHRINK, GONE = 34, 36, 72
local MODES = { tutorial = true, guide = true, understood = true, oak = true, trainer = true, confirm = true, confirmName = true, shrink = true }
-- the people, each on a whole screen of its own: its tiles, its colours, where they stand on it
local PEOPLE = { prof = { 10, 11, 94, 20, 68, 122 }, boy = { 12, 16, 94, 24, 68, 112 }, girl = { 17, 21, 94, 24, 68, 113 } }
local PATH, TALL = "a/1/2/0", 122

return function(H, Gd, deps)
  local port = { prof = "ng.oak", backKey = "start" }
  local K = deps.K
  local call = Gd.call
  local function scene()
    local g = H.game()
    local t = type(g) == "table" and g.title
    if type(t) ~= "table" or not MODES[t.mode] or type(t.intro) ~= "table" or H.both(g) then return nil end
    return t.intro, t, g
  end
  function port.game() return H.gameId() end
  function port.at() return scene() ~= nil end
  local function ticks(t, g)
    local M = H.engine("src.core.game4.field.Movement")
    return floor((g.time - t.since) * (M and M.rate or 30) + 1e-6)
  end

  -- ------- what's printed
  local function message(s, g, id) return tostring(call(g.dialogue.message, g.dialogue, BANK, id, s.name, true) or "") end
  local function linesInto(list, text)
    local n = 0
    for line in (text .. "\n"):gmatch("(.-)[\r\n\f]") do
      line = Gd.clean(line)
      if line:find("%S") then
        n = n + 1
        list[n] = line
      end
    end
    return n
  end
  local function book(R, id, text)
    if R.bookId ~= id then R.bookId, R.nBook = id, linesInto(R.book, text) end
  end
  -- (the page's first letters, cut between two of them ; made again only as it grows)
  local cutOf, cutAt, cutLines, cutN = nil, -1, {}, 0
  local function cut(R, line, shown)
    local n = min(#line, floor(max(0, shown)))
    while n > 0 and (line:byte(n + 1) or 0) >= 128 and line:byte(n + 1) < 192 do n = n - 1 end
    if cutOf ~= line or cutAt ~= n then
      cutOf, cutAt = line, n
      cutN = n > 0 and linesInto(cutLines, line:sub(1, n)) or 0
    end
    for i = 1, cutN do R.lines[i] = cutLines[i] end
    R.nLines = cutN
  end
  -- (a page that begins with the line the last one ended with: that line is there already, and the game, which would type
  -- it again, goes on from its end)
  local rollsOf, rolls = nil, nil
  local function goOn(s, g)
    local pages, i = s.pages, s.page or 1
    if i < 2 or type(pages) ~= "table" or s.line ~= pages[i] then return end
    if rollsOf ~= pages then
      local n
      rollsOf = pages
      rolls, n = call(Gd.rolls, message(s, g, s.id), g.hud and g.hud.font)
      if n ~= #pages then rolls = nil end
    end
    if not (rolls and rolls[i]) then return end
    local at = min(#s.line, (s.line:find("\n", 1, true) or #s.line))
    if (tonumber(s.shown) or 0) < at then s.shown = at end
  end
  local whole = {}
  local function all(R, id, text)
    if whole.id ~= id then whole.id, whole.n = id, linesInto(whole, text) end
    for i = 1, whole.n do R.lines[i] = whole[i] end
    R.nLines = whole.n
    book(R, id, text)
  end

  local kept = {}
  local function answers(R, menu, t, ...)
    R.menu, R.nItems, R.sel = menu, select("#", ...), t.index or 1
    local g = H.game()
    for i = 1, R.nItems do
      local id = select(i, ...)
      if kept[id] == nil then kept[id] = Gd.clean(call(g.dialogue.message, g.dialogue, BANK, id) or "") end
      R.items[i] = kept[id]
    end
  end
  -- (the names the game falls back on: one for this naming, as it picks)
  local seedOf, seed
  local function seedFor(screen, g, female)
    if seedOf ~= screen then
      seedOf = screen
      seed = Gd.clean(call(g.dialogue.message, g.dialogue, 254,
        (g.version == "soulsilver" and 42 or 0) + (female and 18 or 0) + math.random(18) - 1) or "")
    end
    return seed
  end
  -- (the letters its font has)
  local only
  local function letters()
    if only then return only end
    local Font = H.engine("src.core.game4.Font")
    if not (Font and Font.knows) then return nil end
    only = setmetatable({ [" "] = true }, { __index = function(t, ch)
      local ok = type(ch) == "string" and call(Font.knows, ch) and true or false
      rawset(t, ch, ok)
      return ok
    end })
    return only
  end

  local guideFor
  local function page(s, t, g, R)
    local ids = GUIDES[s.guide] or GUIDES[1]
    local id = ids[s.step] or ids[#ids]
    R.kind, R.page, R.pages, R.back = s.guide == 2 and "world" or "guide", min(s.step or 1, #ids), #ids, true
    if guideFor == id then return end
    guideFor = id
    local n = 0
    for part in (message(s, g, id):gsub("\r", "\n"):gsub("\n%s*\n", "\f") .. "\f"):gmatch("(.-)\f") do
      part = Gd.clean((part:gsub("\n", " "))):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
      if part ~= "" then
        n = n + 1
        R.rows[n] = R.rows[n] or {}
        R.rows[n].btn, R.rows[n].text = nil, part
      end
    end
    R.nRows = n
  end

  local topics
  function port.read(R)
    R.kind, R.who, R.female, R.both, R.ball, R.mon, R.alone, R.title = "speech", nil, false, false, false, false, false, nil
    R.nLines, R.arrow, R.menu, R.nItems, R.sel, R.naming, R.back = 0, false, nil, 0, 1, false, false
    R.gone, R.white, R.phase, R.rival = 0, 0, nil, false
    local s, t, g = scene()
    if not s then
      R.kind = nil
      return
    end
    local mode, female = t.mode, t.trainer == 2
    if mode == "guide" then return page(s, t, g, R) end
    guideFor = nil
    if mode == "tutorial" then
      -- (what it says of the lower screen isn't so on one: its first words)
      topics = topics or message(s, g, TOPICS):gsub("\r", "\n"):match("^(.-)\n%s*\n") or message(s, g, TOPICS)
      R.mon, R.alone, R.title = true, true, "ng.world"
      all(R, TOPICS, topics)
      return answers(R, "topics", t, 44, 45, 46)
    elseif mode == "understood" then
      R.mon, R.alone, R.title = true, true, "ng.world"
      all(R, ASK, message(s, g, ASK))
      return answers(R, "yesno", t, 47, 48)
    end
    if mode == "shrink" then
      R.who, R.female = "player", female
      R.gone = max(0, min(1, (ticks(t, g) - SHRINK) / (GONE - SHRINK)))
      return
    end
    local screen = g.namingScreen
    if mode == "oak" and s.id == NAME and type(screen) == "table" then
      R.who, R.female = "player", female
      if not screen.done then
        R.naming, R.max, R.seed, R.only = true, tonumber(screen.max) or 7, seedFor(screen, g, female), letters()
      end
      return
    end
    local line = type(s.line) == "string" and s.line or nil
    if mode == "oak" then
      R.who = "prof"
      if s.id == BALL then
        local k = ticks(t, g)
        R.ball, R.mon = k < RELEASE, k >= RELEASE
      end
      if s.id == AFTER then R.mon = ticks(t, g) < 8 end
      if line then
        goOn(s, g)
        book(R, s.pages, table.concat(s.pages or {}, "\n"))
        R.arrow = call(s.isPrinting, s) == false and ((s.waits or (s.page or 1) < #(s.pages or {})) and true or false)
      end
    else
      R.who, R.female = "player", female
      if line then book(R, line, line) end
      if mode == "trainer" then
        R.both, R.female = true, t.index == 2
        R.menu, R.nItems, R.sel = "gender", 2, t.index or 1
        R.items[1], R.items[2] = deps.T("ng.boy"), deps.T("ng.girl")
      elseif call(s.isPrinting, s) == false then answers(R, "yesno", t, 47, 48) end
    end
    if line then cut(R, line, s.shown == math.huge and #line or tonumber(s.shown) or 0) end
  end
  -- (Ho-Oh or Lugia over the topics, the title's own ; Oak's Marill)
  function port.species()
    local _, t, g = scene()
    if t and t.mode ~= "oak" then return g.version == "soulsilver" and 249 or 250 end
    return 183
  end
  function port.worldSpecies() return 25 end

  -- ------- the game's cursor
  function port.pick(i)
    local s, t = scene()
    if not s or s.turning or t.mode ~= "tutorial" and t.mode ~= "understood" and call(s.isPrinting, s) then return false end
    t.index = i
    return true
  end
  -- (left and right between two: boy or girl is the game's own already)
  function port.move(d)
    local s, t = scene()
    if not s or t.mode == "trainer" then return end
    t.index = max(1, min(t.mode == "tutorial" and 3 or 2, (t.index or 1) + d))
  end
  function port.turn() end
  local function naming()
    local _, _, g = scene()
    local s = g and g.namingScreen
    return type(s) == "table" and type(s.name) == "table" and not s.done and s or nil
  end
  function port.name(name)
    local screen = naming()
    if not screen or type(screen.onAccept) ~= "function" then return end
    screen.done = true
    screen.onAccept(name)
  end

  -- ------- the game's own keyboard, as Kanto Gear shows it on its screen
  local PAGES, PAGE = { "upper", "lower", "marks" }, { upper = 1, lower = 2, marks = 3 }
  -- (the row of buttons over the letters: which one each of its thirteen places is, and where each stands)
  local HOME = { 1, 1, 2, 2, 3, 3, false, false, 4, 4, 4, 5, 5 }
  local BUTTON = { "ABC", "SHIFT", "MARKS", "DEL", "OK" }
  local PLACE = { ABC = 1, MARKS = 5, DEL = 9, OK = 12 }
  local keyOf, keySpot, keyGrid, asked = nil, nil, nil, nil
  function port.typed()
    local s = naming()
    if not s then return nil end
    -- (its OK with nothing typed: the name ours shows, not one of the game's at random)
    if asked ~= s and seedOf == s and type(s.onAccept) == "function" then
      asked = s
      local accept, mine = s.onAccept, seed
      s.onAccept = function(name) return accept(table.concat(s.name):find("%S") and name or mine ~= "" and mine or name) end
    end
    local page, row, col = s.page, s.row, s.col
    local spot, grid = page * 1000 + row * 20 + col, s.grids and s.grids[page]
    if spot ~= keySpot or grid ~= keyGrid then
      keySpot, keyGrid = spot, grid
      if row == 0 then
        keyOf = BUTTON[HOME[col] or 0]
        if keyOf == "ABC" and page ~= 3 then keyOf = "SHIFT" end
      else
        keyOf = grid and grid[row] and grid[row][col]
        if keyOf == " " then keyOf = "SPACE" end
      end
    end
    return table.concat(s.name), PAGES[page], keyOf, spot
  end
  -- (a space: the emptiest row has them all)
  local function cell(grid, ch)
    for i = #grid, 1, -1 do for j = 1, #grid[i] do if grid[i][j] == ch then return i, j end end end
  end
  function port.type(text, page, key)
    local s = naming()
    if not s then return false end
    if table.concat(s.name) ~= text then
      for i = #s.name, 1, -1 do s.name[i] = nil end
      for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do s.name[#s.name + 1] = ch end
    end
    s.touch, s.flash = false, nil
    local to = PAGE[page] or s.page
    local place = key == "SHIFT" and (to == 1 and 3 or 1) or PLACE[key]
    if place then
      s.page, s.row, s.col = to, 0, place
      return true
    end
    if not (s.grids and s.grids[to]) then
      s.page = to
      return false
    end
    -- (the numbers are under its letters)
    for p = 0, 3 do
      local at = p == 0 and to or p
      local i, j
      if s.grids[at] then i, j = cell(s.grids[at], key == "SPACE" and " " or key) end
      if i then
        s.page, s.row, s.col = at, i, j
        return true
      end
    end
    s.page = to
    return true
  end

  -- ------- the people
  local cuts = {}
  function port.draw(who, female, cx, foot, h, alpha, k, shade)
    local id = who == "prof" and "prof" or female and "girl" or "boy"
    local p = PEOPLE[id]
    local c = cuts[id]
    if c == nil then
      local _, _, g = scene()
      local Art = H.engine("src.core.game4.UiArt")
      local im = g and Art and call(Art.screen, g.cart, PATH, p[1], 9, p[2])
      c = im and { im, love.graphics.newQuad(p[3], p[4], p[5], p[6], 256, 192) } or false
      cuts[id] = c
      if K.rescissor then K.rescissor() end
    end
    if not c then return end
    -- (whole dots, as many as get nearest ; the three to one measure)
    local u = max(1, floor(h * K.sc / TALL + 0.4)) * (k or 1)
    shade = shade or 1
    love.graphics.setColor(shade, shade, shade, alpha)
    love.graphics.draw(c[1], c[2], floor(K.X(cx) + 0.5), floor(K.Y(foot) + 0.5), 0, u, u, floor(p[5] / 2), p[6])
  end

  -- the names, typed on ours ; up and down between the boy and the girl as well (the game hears left and right)
  local Q = { key = nil }
  function Q:wasPressed(k) return k == self.key end
  local KEY = { z = "a", x = "b", backspace = "b", escape = "start", start = "start", ["return"] = "start", select = "select",
                up = "up", down = "down", left = "left", right = "right" }
  local TURN = { up = "left", down = "right" }
  function port.wrap(Ng)
    local Naming, Title = H.engine("src.core.game4.field.Naming"), H.engine("src.core.game4.Title")
    if not (Naming and Naming.action and Title and Title.action) then return false end
    local slot = rawget(Naming, "__woobOsNewGame")
    if not slot then
      slot = {}
      Naming.__woobOsNewGame = slot
      local nameKey, titleKey = Naming.action, Title.action
      Naming.action = function(self, key, ...)
        if slot.name and slot.name(self, key) then return end
        return nameKey(self, key, ...)
      end
      Title.action = function(self, game, key, ...) return titleKey(self, game, slot.title and slot.title(self, key) or key, ...) end
    end
    function slot.name(screen, key)
      local _, _, g = scene()
      if not g or g.namingScreen ~= screen or not Ng.typing() then return false end
      Q.key = KEY[key]
      if Q.key then
        local ok, theirs = pcall(Ng.keys, Q)
        if ok and theirs then return false end
      end
      return true
    end
    function slot.title(t, key)
      if t.mode == "trainer" and TURN[key] and Ng.isUp() then return TURN[key] end
    end
    return true
  end
  return port
end
