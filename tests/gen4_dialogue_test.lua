-- The dialogue boxes on HeartGold / SoulSilver (src/gen4/dialogue.lua) over the real cart's words and the engine's own say /
-- advance / Hud.draw: what's read, whose words they are, what the game is kept from drawing; the page noted, not drawn.
--   luajit mods/woob_os/tests/gen4_dialogue_test.lua [heartgold|soulsilver]  (from the gen1recomp root)
local GAME = arg and arg[1] or "heartgold"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen4.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen4_dialogue_test: skipped (HeartGold isn't imported)") return end
f0:close()
local cart = Cart.new(function(path)
  local f = io.open(GAME .. "/" .. Cart.fileFor(path), "rb")
  if not f then return nil end
  local d = f:read("*a")
  f:close()
  return d
end, GAME)
-- (pictures nobody looks at)
local pic = setmetatable({}, { __index = function(_, k)
  if k == "getDimensions" then return function() return 8, 8 end end
  if k == "getWidth" or k == "getHeight" then return function() return 8 end end
  return function() end
end })
local quiet = function() return pic end
love.graphics = love.graphics or setmetatable({}, { __index = function() return quiet end })
love.image = love.image or { newImageData = quiet }
love.math = love.math or { newTransform = quiet, random = math.random }
love.keyboard = love.keyboard or { isDown = function() return false end }
love.mouse = love.mouse or { isDown = function() return false end, getPosition = function() return 0, 0 end }

local n, bad = 0, 0
local function check(what, ok, more)
  n = n + 1
  if not ok then bad = bad + 1 print("FAIL " .. what .. (more ~= nil and "  (" .. tostring(more) .. ")" or "")) end
end
math.randomseed(7)
local function load(path) return assert(loadfile(ROOT .. path))() end

local p = require("tests.gen4.support.goldenrod_save")(0, 155)
require("src.core.game4.SaveCheck").prepare(cart, p)
local clock = 100
local stack = { states = {} }
function stack:push(s) self.states[#self.states + 1] = s end
function stack:pop() return table.remove(self.states) end
local sounds = {}
local game = { cart = cart, version = GAME, player = p, dialogue = require("src.core.game4.Dialogue").new(cart), time = 0,
               stack = stack, input = {}, effect = function() end,
               audio = { effect = function(_, id) sounds[#sounds + 1] = id end, cry = function() end, play = function() end } }
require('src.core.Input').state = {}
local tree = { x = 0, z = 0, sprite = 0, id = 1 }
game.world = { tile = function() return 0 end, level = function() return true end, objects = function()
  local d = ({ up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } })[p.dir]
  tree.x, tree.z = p.x + d[1], p.z + d[2]
  return { tree }
end }
local began
game.events = { begin = function(_, id, _, vars) began = { id, vars } end }
local H = load("src/gen4/host.lua")({ game = game }, { base = load("src/ds/host.lua"), require = require, log = { warn = function(_, ...) print("warn", string.format(...)) end } })
local T = load("src/i18n.lua")({ read = function(path) local f = io.open(ROOT .. path, "rb") if not f then return nil end
  local d = f:read("*a") f:close() return d end, list = function() return { "en.lua" } end, log = function() end })
T.set("en")
local Gd = load("src/gen4/data.lua")(H)
if type(Gd) ~= "table" then error("no data") end

local Game4 = require("src.core.Game4")
local Hud, Script = require("src.core.game4.Hud"), require("src.core.game4.field.Script")
local drawn, under, taps, m = 0, nil, {}, nil
local V = { draw = function(_, _, _, model) drawn, m = drawn + 1, model end, hitAt = function() return under end, flush = function() end }
local on, fonts = true, true
local g = setmetatable({ player = p, cart = cart, stack = { states = {} }, events = {}, time = 1, toastTimer = 0, areaTimer = 0, textTime = 0,
  dialogue = require("src.core.game4.Dialogue").new(cart) }, { __index = Game4 })
local wrote = {}
-- the game's own, below: what it would have put on the screen
local inner = Hud.draw
Hud.draw = function(self, game)
  if game.list then wrote.list = true end
  if game.showMoney then wrote.money = true end
  if game.dialog then self:message(game.dialog) if game.prompt then self:yesNo(game.no) end end
  if not game.list and game.toastTimer > 0 then self:message(game.toast) end
  wrote.rest = true
end
for _, k in ipairs({ "message", "yesNo", "arrow", "focusIndicator" }) do Hud[k] = function() wrote[k] = true end end
local hud = setmetatable({ font = { wrap = function(_, s) return { s } end } }, Hud)
g.hud, g.effect = hud, function() end
game = g
H = setmetatable({ game = function() return g end }, { __index = H })
local Dg = load("src/gen4/dialogue.lua")(H, Gd, { K = { PKMN = "<PKMN>" }, T = T, view = V, looks = load("src/dialogue_looks.lua"), now = function() return clock end,
  on = function() return on end, has = function() return fonts end, tap = function(b) taps[#taps + 1] = b end, log = function() end,
  people = load("src/gen4/dialogue_who.lua") })
check("wrapped", Dg.wrap() == true and Dg.wrap() == true)
local function draw(dt)
  clock = clock + (dt or 1 / 60)
  for k in pairs(wrote) do wrote[k] = nil end
  m = nil
  hud:draw(g)
  return Dg.frame(nil, { width = 1280, height = 800 })
end
local function words(tx) local o = {} for _, l in ipairs(tx.lines) do local s = "" for _, r in ipairs(l.runs) do s = s .. (r.cum[r.n] or "") end o[#o + 1] = s end return table.concat(o, "/") end
draw()

-- ------- what's said, as the game types it
g:say("One, \0041two\0040.\nIt cost $50.\rA second page.", nil)
draw() check("ours, and none of the game's", m and not wrote.message and wrote.rest and Dg.isUp())
check("nothing typed yet", m.shown == 0 and not m.arrow)
g.textTime = 9 draw() check("as many letters as the game has shown", m.shown == 9, m.shown)
check("a red word", m.text.lines[1].runs[2].cum[3] == "two" and m.text.lines[1].runs[2].ink.light[1] == 214 and m.text.lines[1].runs[3].ink == nil)
g:advance("z") draw() check("all of it, and more to come", m.shown == m.text.n + 1 and m.arrow == true and words(m.text) == "One, two./It cost ₽50.", words(m.text))
check("one size for both pages", #m.text.book == 2)
g:advance("z") draw() check("the second page", words(m.text) == "A second page.")
g:advance("z") g:advance("z") draw() draw() check("gone: it fades", g.dialog == nil and m and m.fade < 1) draw(0.3) check("then nothing", m == nil)
g:say("₧₦ caf\195\169 ㊚") g.textTime = 1e9 draw() check("signs", words(m.text) == "<PKMN> café ♂", words(m.text))
fonts = false g:say("ぬ") draw() check("a letter no font of ours has: the game's box", m == nil and wrote.message) fonts = true
g.dialog = nil

-- ------- a page that goes on from the last one's line (the cart's \f): that line moves up whole, it isn't typed again
g:say("The first line\nthe second line\fand a third one.") g.textTime = 1e9 draw()
check("two lines", words(m.text) == "The first line/the second line", words(m.text))
g:advance("z") draw()
check("the next: the line above it is out already", words(m.text) == "the second line/and a third one." and m.shown == #"the second line\n" and g.textTime >= #"the second line", m.shown)
g.textTime = g.textTime + 4 draw() check("and it's typed on from there", m.shown == #"the second line\nand ", m.shown)
g:advance("z") draw() check("A: all of it", m.shown == m.text.n + 1)
g.dialog = nil
g:say("One page\nof two lines.\rAnother\npage.") g.textTime = 1e9 draw() g:advance("z") draw()
check("a page of its own is typed from its start", words(m.text) == "Another/page." and m.shown == 0, m.shown)
g.dialog = nil
local pages, count = Gd.rolls("The first line\nthe second line\fand a third one.\rA new page.", g.hud.font)
check("which pages those are", count == 3 and not pages[1] and pages[2] == true and not pages[3], count)

-- ------- whose words
local function script(actor, bank, index, slots)
  g.events = { thread = g.events.thread or {}, actor = actor, id = 5, data = { background = { { id = 9, kind = 0 }, { id = 8, kind = 2 } } } }
  local s = setmetatable({ game = g, buffers = slots or {}, flush = function() end }, { __index = Script })
  s:message(bank, index)
  g:say(s.pending) g.textTime = 1e9 draw()
end
local function look() return m and m.look and m.look.key end
script({ sprite = 352 }, 497, 0)
check("Falkner, by his message", look() == "g_flying" and m.name == "Falkner" and m.text.lines[1].runs[1].cum[6] == "Out of", tostring(look()) .. " " .. tostring(m and m.name))
script({ sprite = 352 }, 497, 1) check("Janine, though he's the one talked to", look() == "g_poison" and m.name == "Janine")
script({ sprite = 99 }, 190, 1) check("Professor Elm: the plain box, his name", look() == nil and m.name == "Professor Elm")
g.events.thread = nil
local cartWords = cart.words
cart.words = { [497] = { [0] = "ALBERT : Bonjour." } }
script({ sprite = 352 }, 497, 0) check("a translation: his look, its name for him", look() == "g_flying" and m.name == "ALBERT" and words(m.text) == "Bonjour.", tostring(m.name) .. "|" .. words(m.text))
cart.words = { [497] = { [0] = "Bonjour." } }
script({ sprite = 352 }, 497, 0) check("one that names nobody", look() == "g_flying" and m.name == nil and words(m.text) == "Bonjour.")
cart.words = cartWords
p.rivalName, p.friendName = "Silver", "Lyra"
g.events.thread = nil script(nil, 60, 0, { "Silver", "Tester" }) check("the rival, by the name put in it", look() == "rival" and m.name == "Silver", tostring(look()) .. tostring(m.name))
g.events.thread = nil script(nil, 60, 0, { "Lyra", "Tester" }) check("the friend isn't", look() == nil and m.name == "Lyra")
g.events.thread = nil script({ sprite = 222 }, 40, 37, { "Tester" }) check("nobody named: by their sprite", look() == "rocket" and m.name == nil)
-- the cart names somebody once, and not again
local a = { sprite = 233 }
g.events.thread = {} script(a, 497, 0) local named = m.name
local later for i = 0, 60 do local s = Dg._.original(497, i) if s and not s:match("^[^:\n%?!]+:%s") and s:sub(1, 1) ~= "{" then later = i break end end
if later then script(a, 497, later) check("and goes on as them", m.name == named and look() == "g_flying", later) end
g.events.thread = nil
-- those the cart never names there: by the message
g.events.thread = nil script(nil, 545, 0, { "Tester" }) check("Mom, in the scene that starts it all", look() == nil and m.name == "Mom" and not m.sign, tostring(m.name))
script({ sprite = 365 }, 545, 20) check("and talked to", m.name == "Mom", tostring(m.name))
script({ sprite = 365 }, 545, 8, { "Tester" }) check("but not what's only told", m.name == nil, tostring(m.name))
g.events.thread = nil script(nil, 377, 0, { "Tester" }) check("Mr. Pok\195\169mon", m.name == "Mr. Pok\195\169mon", tostring(m.name))
g.events.thread = nil script(nil, 373, 2) check("the friend, by the name the save has", m.name == "Lyra", tostring(m.name))
g.events.thread = nil script(nil, 550, 14) check("the rival", look() == "rival" and m.name == "Silver", tostring(m.name))
g.events.thread = nil script({ sprite = 233 }, 571, 3) local kurt = m.name
script({ sprite = 233 }, 571, 15) check("Kurt's granddaughter isn't Kurt", kurt == "Kurt" and m.name == nil, tostring(m.name))
cart.words = { [40] = { [41] = "Maman : Salut !" } } g.events.thread = nil script(nil, 545, 0, { "Tester" }) check("a translation's name for her", m.name == "Maman", tostring(m.name)) cart.words = cartWords
g.events.thread = nil
local Who, wrong, unnamed = load("src/gen4/dialogue_who.lua"), {}, {}
for bank, list in pairs(Who.SAID) do for i, key in pairs(list) do
  local s = Dg._.original(bank, i)
  if type(s) ~= "string" or not s:find("%S") or Dg._.speaker({ bank = bank, index = i, slots = {} }, p) then wrong[#wrong + 1] = bank .. ":" .. i end
  if key and not Who.PEOPLE[key] then wrong[#wrong + 1] = tostring(key) end
end end
check("every message in the table is there, and names nobody itself", #wrong == 0, table.concat(wrong, " "))
for key, who in pairs(Who.PEOPLE) do
  local l, name = Dg._.person(key, p)
  if not name or who.at and not Dg._.NAME[name] or (who.look ~= nil) ~= (l ~= nil) then unnamed[#unnamed + 1] = key .. "=" .. tostring(name) end
end
check("every one of them has a name and the look the table says", #unnamed == 0, table.concat(unnamed, " "))

-- a trainer's own words, from the trainers' text
g.events = { thread = {}, actor = { sprite = 317, trainer = 1 }, id = 3000, data = { background = {} } }
local Tr, id = require("src.core.game4.battle.Trainer"), nil
for k = 1, 700 do local ok, c = pcall(Tr.class, cart, k) if ok and c == 2 then id = k break end end
g.events.actor.trainer = id g:say("I like shorts!") draw()
check("a Youngster, his class and name", look() == "school" and m.name:find("Youngster ", 1, true) == 1, m.name)
g.events = { thread = {}, id = 9, data = { background = { { id = 9, kind = 0 } } } } g:say("New Bark Town") draw() check("a sign", m.sign == true and m.name == nil)
g.dialog, g.events = nil, {}

-- ------- questions
local got
g:say("Really?", function(yes) got = yes end, true) g.textTime = 1e9 draw()
check("Yes and No, the game's own not drawn", m.nChoices == 2 and m.yesno and m.sel == 1 and not wrote.yesNo and m.choices[1]:upper() == "YES" and m.choices[2]:upper() == "NO", tostring(m.choices[1]))
g:advance("down") draw() check("down: No", m.sel == 2)
under = 1 check("a tap", Dg.pointer({ phase = "pressed", id = 1, x = 1, y = 1 }) == true) Dg.pointer({ phase = "released", id = 1, x = 1, y = 1 })
draw(0.1) check("moves the game's own cursor and presses A", g.no == false and taps[1] == "a") g:advance("z") check("yes", got == true) draw(0.5) draw(0.5)
g:say("Which?") g.textTime = 1e9 draw() g:advance("z")
g.list = { items = { { text = "One" }, { text = "Two", hint = "The second." }, { column = { head = "Three", text = "$300", x = 60 } } }, cursor = 1, question = "Which?", left = 100, top = 40 }
g.showMoney = true p.money = 1234 draw()
check("a list's rows, its question, the money", m.nChoices == 3 and words(m.text) == "Which?" and m.choices[3] == "Three ₽300" and m.nInfos == 1 and m.infos[1].value:find("1,?234"), m.choices[3])
check("none of the game's, all given back", not wrote.list and not wrote.money and g.list ~= nil and g.showMoney == true)
g.list.cursor = 2 draw() check("a row's own words", words(m.text) == "The second.")
under = 3 Dg.pointer({ phase = "pressed", id = 1, x = 1, y = 1 }) Dg.pointer({ phase = "released", id = 1, x = 1, y = 1 }) draw(0.1)
check("a tap on the third", g.list.cursor == 3 and taps[2] == "a") g.list, g.showMoney = nil, nil draw(0.5) draw(0.5)
g.toast, g.toastTimer = "A notice.", 2 draw() check("a notice", m and words(m.text) == "A notice." and m.nChoices == 0) g.toastTimer = 0 draw(0.5) draw(0.5)

-- ------- the game's own after all
g:say("Hello.") draw() check("ours", m ~= nil)
g.shade = { time = 0.5, length = 1, out = true } draw() check("it fades with the game", math.abs(m.fade - 0.5) < 0.05, m.fade) g.shade = nil
g.dualScreen = true draw() check("both screens: the game's", wrote.message and m == nil) g.dualScreen = nil
g.stack.states[1] = {} draw() check("something over the field: the game's", wrote.message) g.stack.states[1] = nil
on = false draw(0.3) check("the option off: the game's", wrote.message) on = true draw(0.3) draw()
for _ = 1, 5 do hud:draw(g) end check("no frame of ours: the game's", wrote.message == true)
V.draw = function() error("oops") end draw() draw() check("a failure: the game's own for good", Dg.state().failed and wrote.message == true)
print(bad == 0 and ("gen4_dialogue_test: %d checks passed"):format(n) or ("gen4_dialogue_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
