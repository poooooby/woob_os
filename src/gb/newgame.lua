-- The New Game screens' game side on Red / Blue / Yellow and Gold / Silver / Crystal (src/newgame.lua, whose header has
-- the port's shape): Prof. Oak's speech, a state on the stack with its words, its lists and its screens over it --
-- Crystal's boy or girl, Gold / Silver / Crystal's clock, the names. Read, never stepped: only the names are typed on
-- our keyboard, over the game's own, which is told the one typed. A state over it that isn't known (another mod's) and
-- the page stands aside.
--
--   port = GbNewGame(H, deps)   H: src/gb/host.lua ; deps: K, T, art (src/gb/art.lua: colourSheet)
--   port.wrap(Ng)

local floor, max, min = math.floor, math.max, math.min
-- (the people in colours of their own on Red / Blue / Yellow, whose pictures are four greys)
local OAK = { { 255, 255, 255 }, { 250, 208, 168 }, { 158, 112, 92 }, { 38, 28, 40 } }
local RED = { { 255, 255, 255 }, { 248, 204, 164 }, { 206, 74, 62 }, { 30, 24, 40 } }
local BLUE = { { 255, 255, 255 }, { 250, 208, 168 }, { 84, 104, 196 }, { 30, 24, 48 } }

return function(H, deps)
  local gen, engine, K, T = H.gen, H.engine, deps.K, deps.T
  local port = { prof = "ng.oak" }
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
  end
  local two = gen == 2
  local Speech = engine(two and "src.ui.gen2.OakSpeech" or "src.ui.OakSpeech")
  local Box = engine("src.render.TextBox")
  local Name = engine(two and "src.ui.gen2.NamingScreen" or "src.ui.NamingScreen")
  local Menu = engine("src.ui.Menu")
  local Gender = two and engine("src.ui.gen2.GenderSelect") or nil
  local Clock = two and engine("src.ui.gen2.InitClock") or nil
  local Pick = two and engine("src.ui.gen2.NamePick") or nil

  -- the speech, the words over it, whatever's on top ; nil when it isn't on, or something unknown is over it
  local function find()
    local g = H.game()
    local st = g and g.stack and g.stack.states
    if type(st) ~= "table" or not Speech then return nil end
    for i = #st, 1, -1 do
      if getmetatable(st[i]) == Speech then
        local box, top = nil, st[i]
        for j = i + 1, #st do
          local s = st[j]
          local m = getmetatable(s)
          if m == Box and Box then box, top = s, s
          elseif m ~= nil and (m == Name or m == Menu or m == Gender or m == Clock or m == Pick) then top = s
          -- (Prof. Oak's own: a picture sliding over, the screen going white)
          elseif not (type(s) == "table" and (s.speech == st[i] or s.bytes and s.step)) then return nil end
        end
        return st[i], box, top, g
      end
    end
  end
  function port.game() return H.gameId() end
  function port.at() return find() ~= nil end

  -- ------- what's printed
  local function clean(s)
    if not s:find("<", 1, true) and not s:find("{", 1, true) then return s end
    return (s:gsub("<PK><MN>", K.PKMN):gsub("<PKMN>", K.PKMN):gsub("<[%u_]+>", ""):gsub("{%u+}", ""))
  end
  local Font = engine("src.render.Font")
  local lastLine, lastN, lastCut
  -- (a line's first n letters, made again only as it grows)
  local function cut(line, n)
    if lastLine == line and lastN == n then return lastCut end
    local spans = Font and call(Font.split, line)
    local s = line
    if type(spans) == "table" and n < #spans then s = n > 0 and spans[n] and line:sub(1, spans[n].to) or "" end
    lastLine, lastN, lastCut = line, n, clean(s)
    return lastCut
  end
  local function readBox(R, b)
    if R.bookId ~= b then
      R.bookId = b
      local n = 0
      for _, page in ipairs(b.pages or {}) do
        for _, line in ipairs(page) do
          n = n + 1
          R.book[n] = clean(line)
        end
      end
      R.nBook = n
    end
    local page = b.pages and b.pages[b.pageIndex]
    local n = 0
    for i = 1, #(b.shownSource or {}) do
      local src = b.shownSource[i]
      local line = src and page and page[src]
      if line then
        n = n + 1
        R.lines[n] = i == #b.shownSource and cut(line, b.done and 99 or b.charIndex or 99) or clean(line)
      end
    end
    R.nLines = n
    -- (a last page waits for a button without the game's arrow: ours says so)
    R.arrow = call(b.arrowVisible, b) == true or (b.done and b.waitButton and not (b.auto or b.stay or b.choice or b.sfxWait)) and true or false
  end
  -- (Gold / Silver / Crystal's screens type their own)
  local function readTyper(R, s, waits)
    local ty = s.typer
    if not ty then return end
    if R.bookId ~= ty.page then
      R.bookId = ty.page
      for i, line in ipairs(ty.page) do R.book[i] = clean(line) end
      R.nBook = #ty.page
    end
    local left, n = ty.shown, 0
    for i, line in ipairs(ty.page) do
      local of = ty.spans and ty.spans[i] and #ty.spans[i] or #line
      if left > 0 then
        n = n + 1
        R.lines[n] = left >= of and clean(line) or cut(line, left)
      end
      left = left - of
    end
    R.nLines = n
    R.arrow = waits and ty.shown >= ty.total
  end

  local function blank(R)
    R.kind, R.who, R.female, R.both, R.ball, R.mon = "speech", nil, false, false, false, false
    R.nLines, R.arrow, R.menu, R.nItems, R.sel, R.naming, R.back = 0, false, nil, 0, 1, false, false
    R.gone, R.white, R.phase, R.value, R.rival, R.only = 0, 0, nil, nil, false, nil
  end
  local valueFor, valueIs
  local function value(s)
    local key = s.phase .. ":" .. tostring(s.hour) .. ":" .. tostring(s.minute)
    if valueFor ~= key then
      local v = call(s.display, s) or call(Clock.oclockString, s.hour, call(s.romData, s))
      valueFor, valueIs = key, type(v) == "string" and clean(v) or nil
    end
    return valueIs
  end
  -- (the letters the game's own keyboard has: no others in a name)
  local only
  local function letters(s)
    if only then return only end
    only = {}
    if two then
      for _, key in ipairs({ "upper", "lower" }) do
        for _, row in ipairs(s.boards and s.boards[key] or {}) do for _, c in ipairs(row) do only[c] = true end end
      end
    else
      local was = s.lower
      for i = 1, 2 do
        s.lower = i == 2
        for _, row in ipairs(call(s.grid, s) or {}) do for _, c in ipairs(row) do only[c] = true end end
      end
      s.lower = was
    end
    only[" "] = true
    return only
  end
  local function female(sp) return two and call(sp.gender, sp) == "female" end
  local function rivalStep(sp)
    local st = sp.steps and sp.steps[sp.step]
    return type(st) == "table" and st.who == "rival"
  end

  function port.read(R)
    blank(R)
    local sp, box, top = find()
    if not sp then
      R.kind = nil
      return
    end
    R.female = female(sp)
    local pic = sp.pic
    local mon = sp.demoPic or sp.marillPic
    if pic then
      if pic == sp.oakPic then R.who = "prof"
      elseif mon and pic == mon then
        -- (out of a ball beside Prof. Oak, rather than alone in the white)
        R.who = "prof"
        if sp.picReveal then R.ball = true else R.mon = true end
      elseif sp.rivalPic and pic == sp.rivalPic then R.who = "rival"
      elseif pic == sp.playerPic or pic == sp.playerPicFemale or sp.shrink then R.who = "player"
      else R.who = "prof" end
    end
    if sp.shrink then
      R.who, R.gone = "player", max(0, min(1, sp.shrink.frame / (Speech.SHRINK_END or 77)))
      return
    end
    local m = getmetatable(top)
    if m == Gender and Gender then
      R.who, R.both, R.female = "player", true, top.cursor == 2
      readTyper(R, top, false)
      if not top.exit and call(top.menuOpen, top) then
        local Rt = H.engineFn("src.core.RomText")
        R.menu, R.nItems, R.sel = "gender", 2, top.cursor
        for i, o in ipairs(Gender.OPTIONS or {}) do R.items[i] = Rt and call(Rt, top.data, o.label) or i == 1 and "BOY" or "GIRL" end
      end
      return
    end
    if m == Clock and Clock then
      R.kind, R.who, R.hour, R.minute = "clock", nil, top.hour, top.minute
      local ask = call(top.confirming, top) and not call(top.morePages, top)
      R.phase = (top.phase == "hour" or top.phase == "minute") and top.phase or nil
      R.value = value(top)
      readTyper(R, top, not ask and (R.phase == nil or call(top.morePages, top) == true))
      if ask and top.typer and top.typer.shown >= top.typer.total then
        R.menu, R.nItems, R.sel = "yesno", 2, top.yesNo
        R.items[1], R.items[2] = T("touch.yes"), T("touch.no")
      end
      return
    end
    if box then readBox(R, box) end
    if m == Pick and Pick then
      R.who = "player"
      if top.slide == nil then
        R.menu, R.nItems, R.sel = "names", #top.items, top.cursor
        for i = 1, #top.items do R.items[i] = top.items[i] end
      end
    elseif m == Menu and Menu then
      R.menu, R.nItems, R.sel = "names", #top.items, top.index
      for i = 1, #top.items do R.items[i] = tostring(top.items[i].label or "") end
    elseif m == Name then
      local rival = not two and rivalStep(sp)
      R.who, R.rival = rival and "rival" or "player", rival
      if not top.choosing and (top.whiteout or 0) <= 0 then
        R.naming, R.max, R.nLines = true, tonumber(top.maxLen or top.maxLength) or 7, 0
        R.seed = top.presets and top.presets[1] or two and port.preset(sp) or ""
        R.only = letters(top)
      end
    end
  end
  function port.preset(sp)
    local list = Pick and call(Pick.presetsFor, sp.game and sp.game.data, call(sp.gender, sp))
    return type(list) == "table" and type(list[1]) == "string" and list[1] or ""
  end
  function port.species()
    local sp = find()
    return sp and sp.demoSpecies
  end

  -- ------- the game's cursor
  local function set(top, i)
    local m = getmetatable(top)
    if m == Clock and Clock then top.yesNo = i
    elseif m == Menu then top.index = i
    else top.cursor = i end
  end
  function port.pick(i)
    local sp, _, top = find()
    if not sp then return false end
    set(top, i)
    return true
  end
  function port.move(d)
    local sp, _, top = find()
    if not sp then return end
    local m = getmetatable(top)
    if m == Clock and Clock then top.yesNo = max(1, min(2, top.yesNo + d))
    elseif m == Menu then top.index = max(1, min(#top.items, top.index + d))
    elseif m == Pick or m == Gender then top.cursor = max(1, min(top.items and #top.items or 2, top.cursor + d)) end
  end
  function port.turn(d)
    local _, _, top = find()
    if top and Clock and getmetatable(top) == Clock and (top.phase == "hour" or top.phase == "minute") then call(top.step, top, d) end
  end
  function port.name(name)
    local _, _, top = find()
    if not top or getmetatable(top) ~= Name then return end
    if two then
      top.text = name
      call(top.accept, top)
    else
      local g = {}
      for ch in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do g[#g + 1] = ch end
      top.glyphs = g
      call(top.confirm, top)
    end
  end

  -- ------- the game's own keyboard, as Kanto Gear shows it on its screen
  port.taps = true
  local CASE = { ["lower case"] = true, ["UPPER CASE"] = true, ["lower"] = true, ["UPPER"] = true }
  local function naming()
    local _, _, top = find()
    return top and Name and getmetatable(top) == Name and top or nil
  end
  -- (Gold / Silver / Crystal count from 0, and under the letters have three keys: the other case, DEL, END)
  function port.typed()
    local s = naming()
    if not s then return nil end
    local page = s.lower and "lower" or "upper"
    if two then
      local rows, key = s:rows(), nil
      if s.row >= #rows then key = s.col < 3 and "SHIFT" or s.col < 6 and "DEL" or "OK"
      else key = rows[s.row + 1][s.col + 1] end
      return s.text, page, key == " " and "SPACE" or key, (s.lower and 1000 or 0) + s.row * 20 + s.col
    end
    local key = (s:grid()[s.row] or {})[s.col]
    key = key == "ED" and "OK" or key == " " and "SPACE" or CASE[key] and "SHIFT" or key
    return table.concat(s.glyphs), page, key, (s.lower and 1000 or 0) + s.row * 20 + s.col
  end
  function port.type(text, page, key)
    local s = naming()
    if not s then return false end
    if page ~= "marks" then s.lower = page == "lower" end
    if two then s.text = text
    elseif table.concat(s.glyphs) ~= text then
      local g = {}
      for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do g[#g + 1] = ch end
      s.glyphs = g
    end
    local rows = two and s:rows() or s:grid()
    if two and (key == "SHIFT" or key == "DEL" or key == "OK") then
      s.row, s.col = #rows, key == "SHIFT" and 0 or key == "DEL" and 3 or 6
      return true
    end
    local ch = key == "SPACE" and " " or key == "OK" and "ED" or key
    for i, row in ipairs(rows) do
      for j = 1, #row do
        if row[j] == ch or key == "SHIFT" and CASE[row[j]] then
          s.row, s.col = two and i - 1 or i, two and j - 1 or j
          return true
        end
      end
    end
    return true
  end

  -- ------- the people, each painted once in colour, the paper round them cleared
  local painted = setmetatable({}, { __mode = "k" })
  -- (the four greys -> `cols`, by hand: the game's palette shader has its fade in it while a picture comes on)
  local function sheet(img)
    local G = love.graphics
    local w, h = img:getDimensions()
    local c = G.newCanvas(w, h, { dpiscale = 1 })
    G.push("all")
    local ok, err = pcall(function()
      G.setCanvas(c)
      G.origin()
      G.setScissor()
      G.setShader()
      G.clear(0, 0, 0, 0)
      G.setBlendMode("alpha", "alphamultiply")
      G.setColor(1, 1, 1, 1)
      G.draw(img, 0, 0)
    end)
    G.pop()
    if not ok then error(err, 0) end
    return c
  end
  local function cutOut(im, cols)
    if type(im.newImageData) ~= "function" then return im end
    local d = im:newImageData()
    local w, h = d:getDimensions()
    if cols then
      d:mapPixel(function(_, _, r, _, _, a)
        if a < 0.5 then return 0, 0, 0, 0 end
        local q = cols[max(1, min(4, 4 - floor(r * 3 + 0.5)))]
        return q[1] / 255, q[2] / 255, q[3] / 255, 1
      end)
    end
    local seen, todo = {}, {}
    local function add(x, y)
      if x < 0 or y < 0 or x >= w or y >= h or seen[y * w + x] then return end
      local r, g, b, a = d:getPixel(x, y)
      if a > 0.5 and (r < 0.96 or g < 0.96 or b < 0.96) then return end
      seen[y * w + x] = true
      todo[#todo + 1] = y * w + x
    end
    for x = 0, w - 1 do add(x, 0) end
    for y = 0, h - 1 do
      add(0, y)
      add(w - 1, y)
    end
    while #todo > 0 do
      local at = table.remove(todo)
      local x, y = at % w, floor(at / w)
      d:setPixel(x, y, 0, 0, 0, 0)
      add(x + 1, y) add(x - 1, y) add(x, y + 1) add(x, y - 1)
    end
    local out = love.graphics.newImage(d)
    out:setFilter("nearest", "nearest")
    -- (its feet: the last row with anything in it)
    local foot = h
    while foot > 1 do
      local any = false
      for x = 0, w - 1 do
        local _, _, _, a = d:getPixel(x, foot - 1)
        if a > 0.5 then any = true break end
      end
      if any then break end
      foot = foot - 1
    end
    return out, foot
  end
  local function person(img, cols)
    local p = painted[img]
    if p == nil then
      p = false
      local c = two and cols and deps.art and call(deps.art.colourSheet, img, cols) or call(sheet, img) or img
      local ok, im, foot = pcall(cutOut, c, not two and cols or nil)
      K.rescissor()
      im = ok and im or c
      p = { im, im:getWidth(), foot or im:getHeight() }
      painted[img] = p
    end
    return p or nil
  end
  function port.draw(who, girl, cx, foot, h, alpha, k, shade)
    local sp = find()
    if not sp then return end
    local img, cols
    if who == "prof" then img, cols = sp.oakPic, two and sp.oakColors or not two and not sp.oakTrueColor and OAK
    elseif who == "rival" then img, cols = sp.rivalPic, not sp.rivalTrueColor and BLUE
    elseif girl and sp.playerPicFemale then img, cols = sp.playerPicFemale, sp.playerColorsFemale
    else img, cols = sp.playerPic, two and sp.playerColors or not two and not sp.playerTrueColor and RED end
    if not img then return end
    local p = person(img, cols or nil)
    if not p then return end
    local u = max(1, floor(h * K.sc / max(48, p[3]) + 0.4)) * (k or 1)
    shade = shade or 1
    local G = love.graphics
    G.setColor(shade, shade, shade, alpha)
    G.draw(p[1], floor(K.X(cx) + 0.5), floor(K.Y(foot) + 0.5), 0, u, u, floor(p[2] / 2), p[3])
  end

  -- the names, typed on ours
  function port.wrap(Ng)
    if not (Name and Name.update) then return false end
    local slot = rawget(Name, "__woobOsNewGame")
    if not slot then
      slot = { orig = Name.update }
      Name.__woobOsNewGame = slot
      Name.update = function(self, dt)
        if slot.impl and slot.impl(self) then return end
        return slot.orig(self, dt)
      end
    end
    slot.impl = function(self)
      if not Ng.typing() then return false end
      local _, _, top = find()
      if top ~= self then return false end
      local ok, theirs = pcall(Ng.keys, self.game and self.game.input)
      if not (ok and theirs) then return ok end
      -- (a key ours hasn't is the game's to type ; its two-letter tiles are left out)
      local _, _, key = port.typed()
      return type(key) ~= "string" or key:find("^<") ~= nil
    end
    return true
  end
  return port
end
