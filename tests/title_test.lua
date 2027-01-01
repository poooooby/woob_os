-- Standalone: luajit mods/woob_os/tests/title_test.lua [game] (from the gen1recomp root; needs that cart imported,
-- Emerald by default).
--
-- The title menu and the New Game screens (src/titlemenu.lua, src/newgame.lua) over the GBA games': off unless turned
-- on, the game's own list and speech read as they stand (their states stood in for), every button and tap handed on as
-- the game's own, a question before a save is started over, the names typed on our keyboard, a failure leaving the
-- game's own screens there, the garbage.
package.path = "./?.lua;./?/init.lua;" .. package.path

local T = require("tests.modkit")
local GAME = arg[1] or "emerald"

local clock = 100
local function noop() end
local fontOf = {}
local function newFont(px, size)
  if type(px) ~= "number" then px = size or 12 end
  local f = fontOf[px]
  if not f then
    f = { getWidth = function(_, s) return #tostring(s) * px * 0.55 end, getHeight = function() return px * 1.2 end,
          getWrap = function(_, s) return 0, { s } end }
    fontOf[px] = f
  end
  return f
end
local G = setmetatable({ newFont = newFont, getFont = function() return newFont(12) end,
                         getDimensions = function() return 1080, 2400 end,
                         newMesh = function() error("no meshes headless") end },
                       { __index = function() return noop end })
love = { timer = { getTime = function() return clock end }, graphics = G }

require("src.core.GameVersion").set(GAME)
do
  local CacheBlob = require("src.import.CacheBlob")
  require("src.core.game3.dataset").cache = function()
    return {
      read = function(_, rel)
        local f = io.open(GAME .. "/" .. rel, "rb")
        if not f then return nil end
        local bytes = f:read("*a")
        f:close()
        return CacheBlob.decode(rel, bytes)
      end,
      exists = function(_, rel)
        local f = io.open(GAME .. "/" .. rel, "rb")
        if f then f:close() end
        return f ~= nil
      end,
    }
  end
end


local run = T.sdk.loadMods({ "mods/woob_os" }, { data = {}, generation = 3 })
T.eq(#run.errors, 0, "loads clean (" .. tostring(run.errors[1]) .. ")")
local tapped = {}
local down = {}
local input = { wasPressed = function(_, k) return down[k] == true end, isDown = function() return false end,
                sourcePress = function(_, b) tapped[#tapped + 1] = b end, sourceRelease = noop }
local game = { input = input, phase = "boot", boot = { phase = "title" }, data = {} }
local Boot, Naming = require("src.ui.game3.boot"), require("src.ui.game3.naming")
local got
Boot.update = function(_, inp) got = inp:wasPressed("a") and "a" or inp:wasPressed("b") and "b" or nil end
run.loader.events:emit("game.ready", { game = game })
local X = run.loader.exports.woob_os._test
-- (an update's notice stays out of the way)
if X and X.env.notice then X.env.notice.WAIT = math.huge end
X.settings.cache = { read = function() return nil end, write = noop }
local Ti, TV, Ng, NV = X.titleMenu, X.titleView, X.newGame, X.newGameView
T.check(Ti and TV and Ng and NV, "they're there")
run.loader.hooks:call("render.hud", noop, game, { width = 0, height = 0, gameX = 0, gameY = 0, gameWidth = 0, gameHeight = 0, scale = 1 })
T.check(X.shell.game() == game, "the game")
local opts = run.loader.modOptions
opts.woob_os = opts.woob_os or {}
local o = opts.woob_os
o.modernUi = true
local RSE = GAME == "emerald" or GAME == "ruby" or GAME == "sapphire"
local TALL = { width = 1080, height = 2400, gameX = 60, gameY = 880, gameWidth = 960, gameHeight = 640, scale = 4 }
local WIDE = { width = 2400, height = 1080, gameX = 390, gameY = 0, gameWidth = 1620, gameHeight = 1080, scale = 6 }
local function framesOf(W, n, vp, step)
  local up
  for _ = 1, n or 1 do
    clock = clock + 1 / 60
    if step then Boot.update(game.boot, input, 1 / 60) down = {} end
    up = W.frame(G, vp or TALL)
  end
  return up
end
local function tap(W, V, id, n, vp, step)
  local x, y = V.at(id)
  T.check(x ~= nil, "a key " .. id)
  if not x then return end
  W.pointer({ phase = "pressed", id = 1, x = x, y = y })
  framesOf(W, 4, vp, step)
  W.pointer({ phase = "released", id = 1, x = x, y = y })
  framesOf(W, n or 20, vp, step)
end

-- ------- the title's menu
require("src.core.SaveData").load = function() return nil end
local list = { "CONTINUE", RSE and "NEW_GAME" or "NEW GAME", RSE and "OPTION" or "MYSTERY GIFT" }
Boot.menuItems = function() return list end
local menu
local function toTitle()
  menu = { state = "input", items = list, cursor = 1 }
  game.boot = { phase = "menu", menuIndex = 1, custom = RSE and { menu = menu } or nil }
end
local function at() return RSE and menu.cursor or game.boot.menuIndex end
toTitle()
o.titleMenu = false
T.check(not framesOf(Ti, 3, nil, true), "turned off: not up")
down.a = true
framesOf(Ti, 1, nil, true)
down.a = true
Boot.update(game.boot, input, 0)
T.eq(got, "a", "off: the game hears its own buttons")
o.titleMenu = nil
T.check(framesOf(Ti, 60, nil, true) and Ti.isUp(), "on unless turned off: up")
T.eq(Ti.state().m.n .. Ti.state().m.rows[1].id .. Ti.state().m.rows[2].id, "3continuenew", "the game's own rows")
for i = 1, 3 do
  local x, y = TV.at(i)
  T.check(x and x > 0 and x < 1080 and y > 0 and y < 2400, "row " .. i .. " on the page")
end
down.down = true
framesOf(Ti, 2, nil, true)
T.eq(at(), 2, "down: the game's own cursor")
got = nil
down.a = true
framesOf(Ti, 2, nil, true)
T.check(Ti.state().m.scene == "ask" and got == nil, "New Game over a save: asked first")
down.a = true
framesOf(Ti, 2, nil, true)
T.check(Ti.state().m.scene == "menu" and got == nil and not Ti.state().leaving, "Cancel is what's chosen")
local sent
local function watch(n) for _ = 1, n do framesOf(Ti, 1, nil, true) sent = sent or got end end
tap(Ti, TV, 2, 20, nil, true)
T.eq(Ti.state().m.scene, "ask", "by touch too")
tap(Ti, TV, TV.YES, 0, nil, true)
watch(40)
T.eq(sent, "a", "yes: the game's own A on it")
T.eq(at(), 2, "on New Game")
game.boot = { phase = "title" }
framesOf(Ti, 2, nil, true)
T.check(not Ti.isUp() and Ti.state().veil, "gone, dark over what comes next")
framesOf(Ti, 60)
for _ = 1, 60 do clock = clock + 1 / 60 Ti.veil(G, TALL) end
T.check(not Ti.state().veil, "the dark lifts")
toTitle()
framesOf(Ti, 60, WIDE, true)
sent = nil
tap(Ti, TV, 1, 0, WIDE, true)
watch(40)
T.eq(sent .. at(), "a1", "wide: a tap on Continue")
local p = Ti.pointer({ phase = "pressed", id = 3, x = 2, y = 2 })
T.check(p == true, "every touch is ours while it's up")

if not RSE then
  -- (a broken save: the game's words in two pages, ours whole and one OK)
  game.boot = { phase = "menu", menuIndex = 1, saveError = { pages = { "a", "b" }, page = 1, revealed = 3, total = 9, delay = 1 } }
  local e, orig = game.boot.saveError, Boot.__woobOsTitle.orig
  Boot.__woobOsTitle.orig = function(b, inp)
    if e.waiting == "prompt" and inp:wasPressed("a") then e.page, e.revealed, e.waiting = 2, 0, nil
    elseif e.waiting == "done" and inp:wasPressed("a") then b.saveError = nil
    elseif not e.waiting then e.revealed = e.revealed + 1 if e.revealed >= e.total then e.waiting = e.page == 1 and "prompt" or "done" end end
  end
  framesOf(Ti, 40, nil, true)
  T.check(Ti.state().m.scene == "say" and e.page == 1, "a broken save: said, and waited on")
  tap(Ti, TV, TV.OK, 16, nil, true)
  T.check(game.boot.saveError == nil and Ti.state().at == "menu", "one OK: through both pages")
  Boot.__woobOsTitle.orig = orig
  toTitle()
end

-- ------- the speech
local function newGame(t)
  if RSE then game.boot = { phase = "menu", custom = { newGame = t } } else game.boot = { phase = "oak", newGame = t } end
end
local pic = { getDimensions = function() return 64, 64 end, getHeight = function() return 64 end }
local pic2 = { getDimensions = function() return 64, 64 end, getHeight = function() return 64 end }
local pic3 = { getDimensions = function() return 64, 64 end, getHeight = function() return 64 end }
local s
local function speech()
  if RSE then
    s = { main = { func = "WaitPress" }, gender = 0, presetNames = function() return { "NEW NAME", "ONE", "TWO" } end,
          sprites = { birch = { img = pic }, brendan = { img = pic2, invisible = true }, may = { img = pic3, invisible = true },
                      lotad = { img = pic, invisible = true } }, showDialogue = true,
          printer = { active = true, state = "clear", toks = { { s = "Hello" }, { t = "nl" }, { s = "there" } }, lines = { "Hello", "th" } } }
  else
    s = { section = "oak", win = { dialog = true }, bgVisible = { true, true, true }, assets = { oakSprite = pic, boySprite = pic2, girlSprite = pic3, rivalSprite = pic },
          pic = { image = pic }, tasks = {}, printerActive = function() return false end,
          printer = { active = true, state = "clear", page = 1, revealed = 8, pages = { "Hello\nthere" } } }
  end
  newGame(s)
end
speech()
o.titleMenu = false
T.check(not framesOf(Ng, 3), "the speech: turned off, not up")
o.titleMenu = nil
T.check(framesOf(Ng, 30) and Ng.isUp(), "on: up (" .. tostring(Ng.state().failed) .. ")")
local R = Ng.state().r
T.eq(R.who .. R.nLines .. R.lines[1] .. R.lines[2] .. tostring(R.arrow), "prof2Helloth" .. "true", "the professor, and what's printed so far")
T.eq(R.nBook .. R.book[2], "2there", "the whole of it")
tapped = {}
tap(Ng, NV, NV.ID.ALL)
T.eq(table.concat(tapped, ","), "a", "a tap anywhere: one A")
-- (boy or girl)
local mu
if RSE then
  mu = { cursor = 0 }
  s.genderMenu, s.main.func, s.sprites.birch.invisible = mu, "Sliding", true
else
  mu = { kind = "gender", cursor = 0, items = { { "BOY" }, { "GIRL" } } }
  s.win.menu = mu
end
framesOf(Ng, 40)
T.check(R.both and R.menu == "gender" and R.nItems == 2 and R.sel == 1, "a boy and a girl")
tapped = {}
tap(Ng, NV, 2, 10)
if RSE then
  T.eq(#tapped, 0, "the game's still sliding them in: not yet")
  s.main.func = "ChooseGender"
end
framesOf(Ng, 10)
T.eq(mu.cursor .. table.concat(tapped, ","), "1a", "the girl, then the game's own A, once")
T.check(R.female == true, "it's her")
-- (a name)
s.genderMenu, s.win = nil, s.win and { dialog = true } or nil
if RSE then s.gender = 1 end
s.naming = { stage = "input", rival = false }
Naming._state = { maxLen = 7, seed = "ONE" }
local named
Naming.close = function(n) named = n Naming._state = nil s.naming = nil end
local theirs = 0
Naming.__woobOsNewGame.orig = function() theirs = theirs + 1 end
framesOf(Ng, 40)
T.check(Ng.typing() and R.seed == "ONE", "our keyboard")
Naming.handleInput(input)
T.eq(theirs, 0, "the game's gets no buttons")
local first = NV.ID.KEY + Ng.state().kb.cur
tap(Ng, NV, first, 2)
T.eq(#Ng.state().kb.text, 1, "a letter by touch")
down.a = true
Naming.handleInput(input)
down = {}
T.eq(#Ng.state().kb.text, 2, "and by button")
down.start = true
Naming.handleInput(input)
down = { a = true }
local typed = Ng.state().kb.text
Naming.handleInput(input)
down = {}
T.eq(named, typed, "OK: the game's told")
framesOf(Ng, 5)
T.check(not Ng.typing(), "the keyboard's put away")
s.naming, Naming._state = { stage = "input", rival = true }, { maxLen = 7, seed = "ONE" }
framesOf(Ng, 5)
down.start = true
Naming.handleInput(input)
down = { a = true }
Naming.handleInput(input)
down = {}
T.eq(named, "ONE", "nothing typed: the game's own suggestion")
-- (Kanto Gear shows the game's own keyboard on its screen: one keyboard, two pictures of it)
do
  -- (what one of its functions keeps, by name)
  local function kept(f, name)
    for i = 1, 60 do
      local k, v = debug.getupvalue(f, i)
      if not k then return nil end
      if k == name then return v end
    end
  end
  local deps, port, Kb = kept(Ng.keys, "deps") or kept(kept(Ng.keys, "follow"), "deps"), kept(Ng.keys, "port") or kept(kept(Ng.keys, "follow"), "port"), kept(Ng.keys, "Kb")
  local gear = deps.gear
  deps.gear = function() return true end
  named = nil
  framesOf(Ng, 5)
  s.naming, Naming._state = { stage = "input", rival = false }, { maxLen = 7, seed = "ONE", name = "", page = 1, row = 1, col = 1, btn = 1 }
  framesOf(Ng, 40)
  local st, k = Naming._state, Ng.state().kb
  local function both(what)
    local text, page, key = port.typed()
    T.eq(text .. " " .. page .. " " .. tostring(key), k.text .. " " .. k.page .. " " .. tostring(Kb.key(k)), what)
  end
  both("with Kanto Gear: the letters, the page and the key on both")
  down.right = true Naming.handleInput(input) down = {}
  both("a step on ours is one on the game's")
  local function press(btn) down[btn] = true Naming.handleInput(input) down = {} framesOf(Ng, 1) end
  theirs = 0
  st.page, st.row, st.col = 1, 1, 3
  press("a")
  T.eq(k.text, "C", "a letter touched there is typed")
  both("on both")
  T.eq(k.page, "lower", "small letters after the first")
  press("select")
  T.eq(k.page, "upper", "its page key: the other case")
  both("on both of them")
  st.row, st.col, st.btn = 2, 99, 2
  press("a")
  T.eq(k.text, "", "its BACK takes one from both")
  st.page, st.row, st.col = 1, 1, 1
  press("a")
  T.eq(theirs, 0, "the game's own gets no buttons")
  press("start")
  T.eq(named, "A", "its OK takes the name")
  deps.gear = gear
end

if not RSE then
  s.section, s.win, s.currentPage = "controls", {}, 1
  game.boot.phase = "controls"
  T.check(framesOf(Ng, 5) and not Ng.state().failed, "the buttons' page before the game has it")
  s.win = { guide = { page = 1 } }
  framesOf(Ng, 20)
  T.check(R.kind == "guide" and R.nRows == 1 and not NV.at(NV.ID.BACK), "the first: only on")
  s.win, s.currentPage = { guide = { page = 2 } }, 2
  framesOf(Ng, 20)
  T.eq(R.nRows .. R.rows[1].btn, "3dpad", "the buttons")
  tapped = {}
  tap(Ng, NV, NV.ID.BACK)
  T.eq(table.concat(tapped, ","), "b", "Back: the game's own B")
  tap(Ng, NV, NV.ID.NEXT)
  T.eq(table.concat(tapped, ","), "b,a", "Next: its A")
  speech()
end

-- ------- the garbage, quiet
local function quiet(W, vp)
  framesOf(W, 200, vp)
  local best = 1e9
  for _ = 1, 4 do
    collectgarbage() collectgarbage("stop")
    local k = collectgarbage("count")
    for _ = 1, 60 do clock = clock + 1 / 60 W.frame(G, vp) end
    best = math.min(best, (collectgarbage("count") - k) / 60)
    collectgarbage("restart")
  end
  return best
end
speech()
for name, vp in pairs({ tall = TALL, wide = WIDE }) do
  local k = quiet(Ng, vp)
  T.check(k < 0.5, ("the speech, %s: %.2f KB a frame"):format(name, k))
end
toTitle()
framesOf(Ng, 2)
for name, vp in pairs({ tall = TALL, wide = WIDE }) do
  local k = quiet(Ti, vp)
  T.check(k < 0.5, ("the title, %s: %.2f KB a frame"):format(name, k))
end

-- ------- the game's name or its logo, and the legend: never one over the other. A picture that fills its square
-- (Ho-Oh's wings did, over "HeartGold Version"), the longest name there is, in every shape, with a save and without
do
  local E, Kt = X.env, X.kit
  local draw0, measure0, dims0 = E.dexSprite.draw, E.dexSprite.measure, G.getDimensions
  local box, sprite, name, font, mark
  local LOGOS = { { image = {}, w = 228, h = 121 }, { image = {}, w = 146, h = 56 } }
  E.dexSprite.draw = function(_, cx, cy, size) sprite = { cx + box.fx0 * size, cy + box.fy0 * size, cx + box.fx1 * size, cy + box.fy1 * size } end
  E.dexSprite.measure = function() return box end
  G.setFont = function(f) font = f end
  G.print = function(s, x, y)
    if s == Ti.state().m.title then name = { (x - Kt.ox) / Kt.sc, (y - Kt.oy) / Kt.sc, font:getWidth(s) / Kt.sc } end
  end
  G.printf = function(s, x, y, w)
    local fw = font:getWidth(s)
    if s == Ti.state().m.title then name = { (x + (w - fw) / 2 - Kt.ox) / Kt.sc, (y - Kt.oy) / Kt.sc, fw / Kt.sc } end
  end
  G.draw = function(image, x, y, _, k)
    local l = Ti.state().m.logo
    if l and image == l.image then mark = { (x - Kt.ox) / Kt.sc, (y - Kt.oy) / Kt.sc, l.w * k / Kt.sc, l.h * k / Kt.sc } end
  end
  local both = list
  for _, shape in ipairs({ { 1024, 768 }, { 1280, 720 }, { 2400, 1080 }, { 2400, 1080, true }, { 1280, 720, true }, { 1080, 2400 },
                           { 1080, 2000, true }, { 768, 1024 } }) do
    Kt.setPhone(function() return shape[3] == true end)
    G.getDimensions = function() return shape[1], shape[2] end
    for _, saved in ipairs({ true, false }) do
      for _, b in ipairs({ { fx0 = -0.5, fy0 = -0.5, fx1 = 0.5, fy1 = 0.5 }, { fx0 = -0.3, fy0 = -0.1, fx1 = 0.4, fy1 = 0.5 } }) do
        list = saved and both or { both[2], both[3] }
        box = b
        toTitle()
        framesOf(Ng, 2)
        local vp = { width = shape[1], height = shape[2], gameX = 0, gameY = 0, gameWidth = shape[1], gameHeight = shape[2], scale = 3 }
        framesOf(Ti, 90, vp)
        local m = Ti.state().m
        local what = ("%dx%d%s%s, a picture %s"):format(shape[1], shape[2], shape[3] and " (a phone)" or "", saved and "" or " without a save",
          b.fy0 == -0.5 and "to its edges" or "low in its square")
        m.title, m.logo, sprite, name, mark = "SoulSilver Version!", nil, nil, nil, nil
        framesOf(Ti, 1, vp)
        T.check(sprite and name and not mark, what .. ": the name in letters")
        if sprite and name then
          T.check(name[1] + name[3] <= sprite[1] or sprite[2] >= 22,
            ("%s: the name ends at %.0f, the picture from %.0f, %.0f down"):format(what, name[1] + name[3], sprite[1], sprite[2]))
          T.check(name[3] >= 50, ("%s: and still a title (%.0f units)"):format(what, name[3]))
        end
        for _, l in ipairs(LOGOS) do
          m.logo, sprite, name, mark = l, nil, nil, nil
          framesOf(Ti, 1, vp)
          T.check(sprite and mark and not name, what .. ": the logo in its place")
          if sprite and mark then
            T.check(mark[1] + mark[3] <= sprite[1] + 0.5 or sprite[3] <= mark[1] + 0.5 or mark[2] + mark[4] <= sprite[2] + 0.5,
              ("%s: the logo %.0f,%.0f %.0fx%.0f clear of the picture %.0f,%.0f to %.0f,%.0f"):format(what, mark[1], mark[2], mark[3], mark[4],
                sprite[1], sprite[2], sprite[3], sprite[4]))
            T.check(mark[3] >= 40 and mark[1] >= 0 and mark[2] >= 0, ("%s: big enough, on the page (%.0f units)"):format(what, mark[3]))
          end
        end
        m.logo = nil
      end
    end
  end
  Kt.setPhone(function() return false end)
  list = both
  G.print, G.printf, G.setFont, G.draw = nil, nil, nil, nil
  G.getDimensions = dims0
  E.dexSprite.draw, E.dexSprite.measure = draw0, measure0
  T.check(not Ti.state().failed, "and nothing failed")
  toTitle()
  framesOf(Ti, 2)
end

-- ------- the logo read from the game's picture (src/titlelogo.lua): put together, its flat sky taken out, cut to what's drawn
do
  local function data(w, h)
    local d = { p = {} }
    function d:getPixel(x, y) local q = self.p[y * w + x] if q then return q[1], q[2], q[3], q[4] end return 0, 0, 0, 0 end
    function d:setPixel(x, y, r, g, b, a) self.p[y * w + x] = { r, g, b, a } end
    function d:release() end
    return d
  end
  -- (a picture: a colour for each dot, or none)
  local function image(w, h, at) return { getDimensions = function() return w, h end, at = at, w = w, h = h } end
  local target, made
  G.newCanvas = function(w, h) local d = data(w, h) return { d = d, newImageData = function() return d end, release = noop } end
  G.setCanvas = function(c) target = c and c.d or nil end
  G.draw = function(img, x, y)
    for v = 0, img.h - 1 do for u = 0, img.w - 1 do
      local r, g, b = img.at(u, v)
      if r then target:setPixel(x + u, y + v, r, g, b, 1) end
    end end
  end
  G.newImage = function(d) made = d return { setFilter = noop, release = noop } end
  love.image = { newImageData = data }
  local Lg = X.titleLogo
  T.check(Lg ~= nil, "the logo's reader")
  -- (an "o" on a flat sky, its middle sky too)
  local function ring(u, v) return not (u >= 30 and u < 50 and v >= 20 and v < 30) and u >= 10 and u < 70 and v >= 8 and v < 40 end
  local sky = image(80, 56, function(u, v) if ring(u, v) then return 1, 0.5, 0 end return 0.4, 0.6, 1 end)
  local l = Lg.get("a", function() return { { sky, 0, 0 } }, true end)
  T.check(l and l.w == 62 and l.h == 34, "cut to what's drawn, a dot of room round it")
  local _, _, _, a1 = made:getPixel(1, 1)
  local r0, g0, _, a0 = made:getPixel(0, 0)
  local _, _, _, a2 = made:getPixel(25, 16)
  T.check(a1 == 1 and a0 == 0 and a2 == 0, "the sky gone, in its middle too")
  T.check(r0 == 1 and g0 == 0.5, "the room round it in its edge's colour: no dark seam")
  T.check(Lg.get("a", error) == l, "read once a game")
  Lg.flush()
  local half = image(40, 30, function() return 1, 1, 1 end)
  l = Lg.get("b", function() return { { half, 0, 0 }, { half, 60, 20 } } end)
  T.check(l and l.w == 102 and l.h == 52, "two parts, each in its place")
  T.check(Lg.get("c", function() return { { image(80, 40, function() return 1, 1, 1 end), 0, 0 } } end) == nil, "a full block: no logo")
  T.check(Lg.get("d", function() return { { nil, 0, 0 } } end) == nil and Lg.get("e", function() error("x") end) == nil
    and Lg.get("f", function() return nil end) == nil, "nothing to read: the name in letters")
  Lg.flush()
  G.newCanvas, G.setCanvas, G.draw, G.newImage, love.image = nil, nil, nil, nil, nil
end

-- ------- broken, the game's own
speech()
framesOf(Ng, 5)
if RSE then s.main, s.printer = { func = "x" }, { active = true, lines = 5, toks = {} } else s.printer = { pages = 5 } end
T.check(not framesOf(Ng, 1) and Ng.state().failed, "a read that fails: the game's own speech")
T.check(Ng.pointer({ phase = "pressed", id = 1, x = 5, y = 5 }) == nil and not Ng.typing(), "and its own touches")
-- ------- on unless it's been turned down: the look's notice answered while the option was off kept no value for it
do
  local wrote = 0
  game.mods, game.options = run.loader, game.options or {}
  game.writeOptions = function() wrote = wrote + 1 end
  local function start(seen, stored)
    o.titleMenu = stored
    X.settings.set("noticesSeen", seen)
    run.loader.events:emit("game.ready", { game = game })
    return tostring(o.titleMenu) .. "|" .. tostring(X.env.option("titleMenu"))
  end
  T.eq(start("", nil), "nil|true", "nothing said yet: on, and nothing stored")
  T.eq(start("modernMenus-1", nil), "nil|true", "an earlier notice's answer isn't about it")
  T.eq(wrote, 0, "the options are left alone")
  T.eq(start("modernMenus-1,newLook-1", nil), "false|false", "turned down: off")
  T.check(wrote > 0, "and kept")
  T.check(game.save == nil and game.options.modOptions.woob_os.titleMenu == false, "in the options the game saves, no save loaded yet")
  T.eq(start("newLook-1", true), "true|true", "turned on by hand: on")
  X.env.setOption("titleMenu", true)
  T.check(game.options.modOptions.woob_os.titleMenu == true, "a switch in Settings, at the title: kept too")
  local real = require("src.mods.ManagerState").new
  local asked
  require("src.mods.ManagerState").new = function(g) asked = g return real(g) end
  pcall(X.env.optionsScreen.modPage, "woob_os", game)
  require("src.mods.ManagerState").new = real
  T.check(asked and asked.save and asked.save.options == game.options, "and OPTIONS' pages there hold the same ones")
  T.eq(start("newLook-1,titleMenu-1", nil), "nil|true", "answered with it on: on")
  local No = X.env.notice
  X.settings.set("noticesSeen", "modernMenus-1")
  No.answer(No.NOTICES[#No.NOTICES], nil, game)
  T.eq(start(X.settings.get("noticesSeen"), nil), "nil|true", "Not now leaves it on")
end
T.finish("woob_os title menu and New Game (" .. GAME .. ")")
