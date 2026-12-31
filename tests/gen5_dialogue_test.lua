-- The dialogue boxes on Black / White (src/gen5/dialogue.lua) over the cart's own words, people and trainers:
--   luajit mods/woob_os/tests/gen5_dialogue_test.lua [black|white]
local GAME = arg and arg[1] or "black"
package.path = "./?.lua;" .. package.path
love = love or {}
local ROOT = "mods/woob_os/"
local okC, Cart = pcall(require, "src.import.gen5.Cart")
local f0 = okC and io.open(GAME .. "/rom-cache.complete", "rb")
if not f0 then print("gen5_dialogue_test: skipped (Black isn't imported)") return end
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

local Profile = require("src.core.game5.Profile")
local clock = 100
local stack = { states = {} }
function stack:push(s) self.states[#self.states + 1] = s end
function stack:pop() return table.remove(self.states) end
-- (the engine's game, as far as its scripts use it: its event a coroutine, each pause answered here)
local Game = {}
Game.__index = Game
local spoken, asked, opened = {}, nil, 0
function Game:resume(...)
  local ok, err = coroutine.resume(self.script, ...)
  if not ok then error(debug.traceback(self.script, err), 0) end
  if coroutine.status(self.script) == "dead" then
    self.script = nil
    self:scene("field")
    local after = self.afterEvent
    self.afterEvent = nil
    if after then after() end
  end
end
function Game:event(fn, ...)
  assert(not self.script, "Overlapping")
  local args = { ... }
  self.script = coroutine.create(function() fn(self, unpack(args)) end)
  self:resume()
end
function Game:scene(name) self.background, self.mode, self.since = name, name, self.time end
function Game:say(text) spoken[#spoken + 1] = text self.mode = "dialogue" coroutine.yield() end
function Game:ask(text) spoken[#spoken + 1] = text self.mode = "confirm" return coroutine.yield() end
function Game:printAll() end
function Game:notice() end
function Game:music() end
function Game:closeMenu() self.mode = "field" end
function Game:quickSaveAllowed() return self.mode == "field" and not self.script end
function Game:menuAction() self:event(function() opened = opened + 1 end) end
local game = setmetatable({ cart = cart, version = GAME, time = 0, season = 1, host = {}, input = {}, stack = stack,
  text = require("src.core.game5.Text").new(cart), field = require("src.core.game5.Field").new(cart),
  battle = require("src.core.game5.Battle").new(cart),
  audio = setmetatable({}, { __index = function() return function() end end }) }, Game)
game.battle.data.game = game
local begun = 0
game.menu = { begin = function() begun = begun + 1 end }
game.background, game.mode = "field", "field"
local p = Profile.new(GAME)
game.player, p.name, p.stage, p.starter = p, "Hilbert", 6, 495
p.map, p.x, p.y, p.dir = "zone:1", 5, 12, "up"
require("src.core.game5.Services").care(p)
local H = load("src/gen5/host.lua")({ game = game }, { base = load("src/ds/host.lua"), require = require, log = { warn = function(_, ...) print("warn", string.format(...)) end } })
local T = load("src/i18n.lua")({ read = function(path) local f = io.open(ROOT .. path, "rb") if not f then return nil end
  local d = f:read("*a") f:close() return d end, list = function() return { "en.lua" } end, log = function() end })
T.set("en")
local function over(name) return load("src/gen5/" .. name .. ".lua")(load("src/gen4/" .. name .. ".lua")) end
local Gd = over("data")(H)

local warned, boom = {}, nil
local function warn(fmt, ...) warned[#warned + 1] = string.format(fmt, ...) end
-- (the game's own way of saying: Game5:say / ask, its two lines a page)
local Box = require("src.core.game5.menu.Box")
local function count(s) return select(2, s:gsub("[^\128-\191]", "")) end
game.font = { wrap = function(_, s, w)
  local out = {}
  for l in (s .. "\n"):gmatch("(.-)\n") do
    local line = ""
    for word in l:gmatch("%S+") do
      if #line + #word + 1 > w / 6 then out[#out + 1] = line line = word else line = line == "" and word or line .. " " .. word end
    end
    out[#out + 1] = line
  end
  return out
end }
p.speed = 2
function Game:say(text, stay)
  for part in (text .. "\f"):gmatch("(.-)\f") do
    local lines = self.font:wrap(part, 232)
    for i = 1, #lines > 1 and #lines - 1 or #lines do
      self.mode, self.page = "dialogue", { lines[i], lines[i + 1] }
      self.printRate, self.printTime, self.pageLength = 30, i > 1 and count(lines[i]) / 30 or 0, count(table.concat(self.page))
      if not (stay and i >= #lines - 1) then coroutine.yield() end
    end
  end
end
function Game:ask(text) self:say(text, true) self.mode, self.cursor = "confirm", 1 return coroutine.yield() end
function Game:printing() return Box.printing(self) end
function Game:printAll() Box.printAll(self) end

local View, Render, Host = require("src.core.game5.View"), require("src.mods.DSRender"), require("src.mods.DSHost")
local seen, seenMoney, atHud = nil, nil, nil
Render.begin = function() end
Host.hud = function(g) atHud = g.mode end
View.draw = function(g) Render.begin(g) seen, seenMoney = g.mode, g.moneyBox if boom then error("the game's own") end Host.hud(g) end
local L = load("src/dialogue_looks.lua")
local on, taps, drew, under = true, {}, nil, nil
local V = { flush = function() end, hitAt = function() return under end, draw = function(_, _, _, m) drew = m end }
local Dg = load("src/gen5/dialogue.lua")(H, Gd, { K = env and env.K or { PKMN = "\238\128\128" }, T = T, view = V, looks = L,
  now = function() return clock end, on = function() return on end, log = warn, tap = function(b) taps[#taps + 1] = b end })
check("wrapped", Dg.wrap() == true and Dg.wrap() == true)
local VP = { width = 1280, height = 800 }
local function frame(dt)
  clock = clock + (dt or 0.3)
  drew = nil
  View.draw(game)
  return Dg.frame(love.graphics, VP)
end
local function shown() local s = "" for _, l in ipairs(drew.text.lines) do for _, r in ipairs(l.runs) do s = s .. r.cum[r.n] end s = s .. "|" end return s end

-- ------- who's who, against the cart
local miss = {}
for _, t in ipairs({ Dg._.CLASS, Dg._.MODEL, Dg._.NAME }) do for k, v in pairs(t) do if not L.of(v) then miss[#miss + 1] = v end end end
check("every look there", #miss == 0, table.concat(miss, " "))
for name, key in pairs({ Chili = "g_fire", Cilan = "g_grass", Cress = "g_water", Lenora = "g_normal", Burgh = "g_bug", Elesa = "g_electric", Clay = "g_ground",
  Skyla = "g_flying", Brycen = "g_ice", Drayden = "g_dragon", Iris = "g_dragon", Shauntal = "e_ghost", Marshal = "e_fighting", Grimsley = "e_dark",
  Caitlin = "e_psychic", Alder = "champion", Cheren = "rival", Bianca = "rival", N = "n", Ghetsis = "plasma", Cynthia = "champion" }) do
  local got
  for id = 1, 615 do
    if Gd.text(190, id) == name then got = Dg._.CLASS[cart:member("a/0/9/2", id):byte(2)] break end
  end
  check(name .. ": the class, as the cart has it", got == key, got)
end

-- ------- people talking
local zone = game.field:zone("zone:16")
p.map = "zone:16"
local model = {}
for _, a in ipairs(game.field:actors(p)) do model[a.model] = a end
-- a line of this zone's by how it begins
local function line(start) for id = 0, 400 do local ok, s = pcall(game.text.get, game.text, zone.text, id, true) if not ok then return end if s:sub(1, #start) == start then return id end end end
local function speak(id, a, how)
  game.script = nil
  game:event(function(g)
    g.speaker = a and "#" .. a.id or how
    local s = g.text:get(zone.text, id, true):gsub("{be01:0}\n?", "\f"):gsub("{be00:0}\n?", "\n"):gsub("{%x+:%d+}", "")
    g:say(s)
    g.speaker, g.mode = nil, "field"
  end)
end
local lenora = line("Lenora: ")
frame()
speak(lenora, model[86])
check("ours: drawn, the game's own words left out", frame() == true and drew ~= nil and seen == "woobOs" and atHud == "dialogue" and game.mode == "dialogue", seen)
check("Lenora, by the name the cart puts first", drew.name == "Lenora" and drew.look == L.of("g_normal") and not shown():find("Lenora:"), drew.name)
check("its letters come as the game's do", drew.shown == 0 and not drew.arrow, drew.shown)
game.printTime = 0.5 frame() local mid = drew.shown
game:printAll() frame() check("then all of it, and the arrow", mid > 0 and mid < drew.shown and drew.shown == drew.text.n + 1 and drew.arrow == true, mid)
check("every page known, for one size", #drew.text.book >= 1 and drew.text.book[1] == drew.text)
under = "box" check("a tap on the box goes on", Dg.pointer({ phase = "pressed", id = 1, x = 0, y = 0 }) == true and Dg.pointer({ phase = "released", id = 1, x = 0, y = 0 }) == true)
frame(0.2) check("by the game's A", taps[#taps] == "a", #taps)
-- (a translation: another name shown, the same person)
cart.words = { ["story:" .. zone.text] = { [lenora] = "Aloe: Hallo!" } }
speak(lenora, model[86]) frame() check("a translation's name shown, the person by the cart's", drew.name == "Aloe" and drew.look == L.of("g_normal") and shown():find("Hallo!"), drew.name)
cart.words = nil
-- whoever isn't named: by their model, their trainer, or nobody
local plain
for id = 0, 200 do local ok, s = pcall(game.text.get, game.text, zone.text, id, true) if ok and s:match("^%u%l+ ") and not s:sub(1, 30):find(":") then plain = id break end end
speak(plain, model[86]) frame() check("unnamed: by the model", drew.look == L.of("g_normal") and drew.name == nil)
speak(plain, model[22]) frame() check("somebody: the plain box", drew.look == nil and drew.name == nil and drew.sign == false)
speak(plain, { id = 999 }) check("somebody who isn't there", frame() == true)
speak(plain, nil, "system") game.scriptObject = { kind = "sign" } Dg.forget() game.page = { game.page[1], game.page[2] } frame() check("a sign", drew.sign == true and drew.look == nil) game.scriptObject = nil
-- a trainer
for z = 300, 420 do
  p.map = "zone:" .. z
  local ok, list = pcall(game.field.actors, game.field, p)
  local hit
  for _, a in ipairs(ok and list or {}) do if (a.trainer or 0) > 0 and a.script and a.script > 3000 and a.script <= 3615 then hit = a break end end
  if hit then speak(plain, hit) frame() check("a trainer: their class and name", drew.name == Gd.text(191, cart:member("a/0/9/2", hit.script % 1000):byte(2)) .. " " .. Gd.text(190, hit.script % 1000), drew.name) break end
end
p.map = "zone:16"

-- ------- answers
local answer = "none"
game.script = nil game:event(function(g) g.speaker = "#" .. model[86].id answer = g:ask("Do you want to come along?") g.mode, g.speaker = "field", nil end)
frame() check("a question prints before its answers", drew.nChoices == 0 and drew.shown == 0)
game:printAll() frame() check("Yes and No", drew.nChoices == 2 and drew.yesno == true and drew.choices[1]:lower() == "yes" and drew.choices[2]:lower() == "no" and drew.sel == 1, drew.choices[1])
under = 2 Dg.pointer({ phase = "pressed", id = 1, x = 0, y = 0 }) Dg.pointer({ phase = "released", id = 1, x = 0, y = 0 }) frame(0.2)
check("a tap on No: the game's cursor there, its A", game.cursor == 2 and taps[#taps] == "a")
game.script = nil game.mode = "services" game.service = { title = "Which one?", rows = { "Fresh Water", "Soda Pop", "EXIT" }, index = 2, box = {} } game.moneyBox = true
check("a list with the money", frame() == true and drew.nChoices == 3 and drew.sel == 2 and drew.nInfos == 1 and seenMoney == nil and game.moneyBox == true and shown():find("Which one"), drew.nInfos)
under = 3 Dg.pointer({ phase = "pressed", id = 1, x = 0, y = 0 }) Dg.pointer({ phase = "released", id = 1, x = 0, y = 0 }) frame(0.2)
check("a tap on a row", game.service.index == 3)
game.service = { screen = {}, rows = {} } frame() check("a screen of the game's: not ours", seen == "services")
game.service, game.moneyBox, game.mode = nil, nil, "field"

-- ------- the game's own
local function theirs(what, f, undo) speak(plain, model[22]) f() check(what .. ": the game's", frame() ~= true and seen == "dialogue", seen) undo() end
theirs("off", function() on = false end, function() on = true end)
theirs("both screens", function() game.dualScreen = true end, function() game.dualScreen = nil end)
theirs("a scene", function() game.stage = {} end, function() game.stage = nil end)
theirs("saving", function() game.saveWindow = {} end, function() game.saveWindow = nil end)
theirs("the introduction", function() game.background = "opening" end, function() game.background = "field" end)
clock = clock + 1 speak(plain, model[22]) game.page = { "{f000:1} odd" } check("a letter we can't show: the game's", (frame() ~= true or not drew) and seen == "dialogue")
clock = clock + 1 speak(plain, model[22]) for _ = 1, 6 do View.draw(game) end check("our frame not run: the game's words are back", seen == "dialogue") Dg.frame(love.graphics, VP)
speak(plain, model[22]) frame() boom = true local okB = pcall(View.draw, game) boom = nil check("the game's draw failing: its mode is its own again", not okB and game.mode == "dialogue" and seen == "woobOs", game.mode) Dg.frame(love.graphics, VP)

-- ------- no garbage once it's up
frame() for _ = 1, 100 do frame(1 / 60) end
local best = 99
for _ = 1, 6 do collectgarbage() collectgarbage("stop") local k = collectgarbage("count") for _ = 1, 100 do frame(1 / 60) end best = math.min(best, (collectgarbage("count") - k) / 100) collectgarbage("restart") end
check("no garbage as it stands", best < 0.1, best)
check("nothing failed on the way", #warned == 0 and not Dg.state().failed, warned[1])
print(bad == 0 and ("gen5_dialogue_test: %d checks passed"):format(n) or ("gen5_dialogue_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
