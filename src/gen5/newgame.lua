-- The New Game screens' game side on Black / White (src/newgame.lua, whose header has the port's shape): Professor
-- Juniper's introduction (Story.intro: its scenes "intro", "selector", "gender", "name"), Minccino, boy or girl, the name,
-- Cheren and Bianca. Read, never stepped: only the name is typed on our keyboard, over the game's naming screen.
--
--   port = NewGameGen5(H, Gd, deps)   deps: K, T
--   port.wrap(Ng)

local floor, max, min = math.floor, math.max, math.min
local STAGE = { intro = true, selector = true, gender = true, name = true }
local MODE = { dialogue = true, confirm = true, gender = true, name = true, wipe = true, release = true, fade = true }
-- (its introduction's pictures ; when the Ball opens and Minccino comes out, in the scene's sixtieths)
local PATH, OUT = "a/1/7/0", 138
local MINCCINO = 572

return function(H, Gd, deps)
  local port = { prof = "ng.juniper" }
  local K = deps.K
  local call = Gd.call
  local function scene()
    local g = H.game()
    if type(g) ~= "table" or not STAGE[g.background] or not MODE[g.mode] or g.dualScreen or not g.player then return nil end
    return g
  end
  function port.game() return H.gameId() end
  function port.at() return scene() ~= nil end

  -- ------- what's printed: the game's page of two lines, as many of its letters as it has out
  local pageOf, whole, cutAt, cutN = nil, {}, -1, 0
  local cuts2 = {}
  local function count(s) return select(2, s:gsub("[^\128-\191]", "")) end
  local function cut(s, n)
    if n <= 0 then return "" end
    local at = 0
    for i = 1, #s do
      local b = s:byte(i)
      if b < 128 or b >= 192 then
        at = at + 1
        if at > n then return s:sub(1, i - 1) end
      end
    end
    return s
  end
  local function said(g, R)
    local page = g.page
    if type(page) ~= "table" or not page[1] then return end
    if pageOf ~= page then
      pageOf, cutAt = page, -1
      whole.n = page[2] and 2 or 1
      for i = 1, whole.n do whole[i] = tostring(page[i]) end
      R.nBook = 0
      for i = 1, whole.n do
        R.nBook = R.nBook + 1
        R.book[R.nBook] = Gd.clean(whole[i])
      end
      R.bookId = table.concat(whole, "\n", 1, whole.n)
    end
    local printing = (g.mode == "dialogue" or g.mode == "confirm") and call(g.printing, g) == true
    local shown = printing and max(0, floor((g.printTime or 0) * (g.printRate or 30))) or 9999
    if shown ~= cutAt then
      cutAt, cutN = shown, 0
      for i = 1, whole.n do
        local part = cut(whole[i], shown)
        shown = shown - count(whole[i])
        if part ~= "" then
          cutN = cutN + 1
          cuts2[cutN] = Gd.clean(part)
        end
      end
    end
    for i = 1, cutN do R.lines[i] = cuts2[i] end
    R.nLines, R.arrow = cutN, g.mode == "dialogue" and not printing
    return printing
  end

  local yes, no
  function port.read(R)
    R.kind, R.who, R.female, R.both, R.ball, R.mon, R.alone, R.title = "speech", nil, false, false, false, false, false, nil
    R.nLines, R.arrow, R.menu, R.nItems, R.sel, R.naming, R.back = 0, false, nil, 0, 1, false, false
    R.gone, R.white, R.phase, R.rival = 0, 0, nil, false
    local g = scene()
    if not g then
      R.kind, pageOf = nil, nil
      return
    end
    R.female = g.player.gender == "girl"
    if g.background == "intro" then
      R.who = g.friend and (g.friend ~= "hide" or g.time - g.since < 16 / 60) and "rival" or "prof"
      R.mon = g.minccino == true and (not g.releaseTime or g.releaseTime * 60 >= OUT)
    else
      R.who, R.both = "player", g.background ~= "name"
    end
    if g.mode == "name" then
      R.naming, R.max, R.seed = true, tonumber(g.naming and g.naming.limit) or 7, R.female and "Hilda" or "Hilbert"
      return
    end
    if g.mode == "gender" then
      R.menu, R.nItems, R.sel = "gender", 2, g.cursor or 1
      R.items[1], R.items[2] = deps.T("ng.boy"), deps.T("ng.girl")
      return
    end
    -- (people moving with what was said still up, as the game leaves it)
    if g.mode == "wipe" and not g.presenting and not g.recalling or g.mode == "dialogue" or g.mode == "confirm" then
      local printing = said(g, R)
      if g.mode == "confirm" and not printing then
        yes = yes or Gd.clean(call(g.text.get, g.text, 430, 22, true) or "")
        no = no or Gd.clean(call(g.text.get, g.text, 430, 23, true) or "")
        R.menu, R.nItems, R.sel = "yesno", 2, g.cursor or 1
        R.items[1], R.items[2] = yes, no
      end
    end
  end
  function port.species() return MINCCINO end
  function port.worldSpecies() return MINCCINO end

  -- ------- the game's cursor
  function port.pick(i)
    local g = scene()
    if not g or g.mode ~= "gender" and (g.mode ~= "confirm" or call(g.printing, g)) then return false end
    g.cursor = i
    if g.mode == "gender" then g.player.gender = i == 2 and "girl" or "boy" end
    return true
  end
  -- (left and right between Yes and No: boy or girl is the game's own already)
  function port.move(d)
    local g = scene()
    if g and g.mode == "confirm" and not call(g.printing, g) then g.cursor = d < 0 and 1 or 2 end
  end
  function port.turn() end

  local slot
  function port.name(name)
    local g = scene()
    if not g or g.mode ~= "name" or not g.naming then return end
    -- (four digits at most: the game turns a fifth down)
    local digits = 0
    name = name:gsub("%d", function(d)
      digits = digits + 1
      return digits > 4 and "" or d
    end)
    local chars = {}
    for ch in name:gmatch("[^\128-\191][\128-\191]*") do chars[#chars + 1] = ch end
    g.naming.chars = chars
    local audio = g.naming.audio
    g.naming.audio = nil
    local ok, done, got = pcall(g.naming.press, g.naming, "start")
    g.naming.audio = audio
    if ok then g:acceptName(done, got) else error(done, 0) end
  end

  -- ------- the people
  -- the boy and the girl: the pictures of the model the game turns between them, both there halfway through its turn
  local HALF = 60
  local function player(intro, female)
    local Tr = intro.trainers
    if not (Tr and Tr.images) then return nil end
    local name = female and "int_main_f.2" or "int_main_m.2"
    if not Tr.images[name] and Tr.choice then
      Tr:update(Tr.choice, HALF)
      Tr.anim = nil              -- (posed again for its own next drawing)
      if K.rescissor then K.rescissor() end
    end
    return Tr.images[name]
  end
  local friends = {}
  local stand                   -- (Juniper's own feet: her picture grows as she throws)
  function port.draw(who, female, cx, foot, h, alpha, k, shade)
    local g = H.game()
    local intro = g and g.opening and g.opening.intro
    if not intro then return end
    local G = love.graphics
    shade = shade or 1
    G.setColor(shade, shade, shade, alpha)
    if who == "prof" then
      local b = intro.bounds
      if not (intro.image and b) then return end
      if not stand then stand = { top = b.min_y, foot = b.max_y } end
      local u = max(1, floor(h * K.sc / (stand.foot - stand.top) + 0.4)) * (k or 1)
      G.draw(intro.image, floor(K.X(cx) + 0.5) + b.min_x * u, floor(K.Y(foot) + 0.5) + (b.min_y - stand.foot) * u, 0, u, u)
    elseif who == "rival" then
      -- (Cheren, then Bianca beside, then the player between them)
      if g.friend and g.friend ~= "hide" then friends.at = g.friend end
      local n = friends.at == "trio" and 3 or friends.at == "bianca" and 2 or 1
      local u = max(1, floor(h * 0.8 * K.sc / 80 + 0.3)) * (k or 1)
      -- (each stands in the middle of a picture of 80: close enough for three on a phone)
      local step = 46 * u
      local me = g.player and g.player.gender == "girl" and "girl" or "boy"
      for i = 1, n do
        local id = i == 1 and "cheren" or i == n and "bianca" or me
        if type(intro[id]) == "function" then
          G.push()
          G.translate(floor(K.X(cx) + 0.5) + (i - (n + 1) / 2) * step, floor(K.Y(foot) + 0.5) - 40 * u)
          G.scale(u, u)
          intro[id](0, 0)
          G.pop()
          if K.rescissor then K.rescissor() end
        end
      end
    else
      local image = player(intro, female)
      if not image then return end
      local iw, ih = image:getDimensions()
      -- (fine lines, drawn big: half steps do)
      local u = max(1, floor(h * K.sc / ih * 2 + 0.1) / 2) * (k or 1)
      G.draw(image, floor(K.X(cx) + 0.5), floor(K.Y(foot) + 0.5), 0, u, u, iw / 2, ih)
    end
  end

  -- the names, typed on ours
  local Q = { key = nil }
  function Q:wasPressed(k) return k == self.key end
  function port.wrap(Ng)
    local g = H.game()
    local Game = g and getmetatable(g)
    Game = Game and Game.__index
    if type(Game) ~= "table" or not Game.press then return false end
    slot = rawget(Game, "__woobOsNewGame")
    if not slot then
      slot = {}
      Game.__woobOsNewGame = slot
      local inner = Game.press
      Game.press = function(self, key, ...)
        if slot.press and slot.press(self, key) then return end
        return inner(self, key, ...)
      end
    end
    function slot.press(self, key)
      if self ~= scene() or self.mode ~= "name" or not Ng.typing() then return false end
      Q.key = key
      pcall(Ng.keys, Q)
      return true
    end
    return true
  end
  return port
end
