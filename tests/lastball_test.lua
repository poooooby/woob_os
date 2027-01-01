-- Standalone: luajit mods/woob_os/tests/lastball_test.lua (from the gen1recomp root; no cart needed).
--
-- The last Ball's rules (src/lastball.lua) over a battle made up here: which Ball is offered, when it's out of the way,
-- what SELECT and a tap do, the Master Ball kept, a failure of ours leaving the game's own. What each game's battle
-- answers is checked over the real carts in the battle UI's suites (battleui, battleui_gb, gen4_ and gen5_battleui).
package.path = "./?.lua;./?/init.lua;" .. package.path
local n, bad = 0, 0
local function check(what, ok, more)
  n = n + 1
  if not ok then bad = bad + 1 print("FAIL " .. what .. (more ~= nil and "  (" .. tostring(more) .. ")" or "")) end
end
local make = assert(loadfile("mods/woob_os/src/lastball.lua"))()

local clock, heard, buzzed, lines = 100, {}, 0, {}
local bag, order, battle, odds, refused, menu = {}, {}, {}, 12.4, false, true
local threw, taps, asked = {}, 0, 0
local P = {
  battle = function() return battle end,
  master = function(id) return id == "MASTER" end,
  count = function(_, id) asked = asked + 1 return bag[id] or 0 end,
  first = function() for _, id in ipairs(order) do if id ~= "MASTER" and (bag[id] or 0) > 0 then return id end end end,
  chance = function() return odds end,
  refused = function() return refused end,
  hidden = function() return not menu end,
  id = function(ev) return ev.ball end,
  spot = function() return 10, 20, 2, { 1, 2, 3, 4 } end,
  wrap = function() return true end,
}
local kept = {}
local drew, over = nil, false
local view = { draw = function(x, y, s, r, o, t, down, anew, size) drew = { x = x, y = y, s = s, r = r, o = o, down = down, anew = anew, size = size } end,
               hitAt = function(x) return over and x < 50 and 14 or nil end, at = function() return 25, 30 end }
local on, stand, lent, busy = true, false, false, false
local Lb
P.throw = function(b, id) threw[#threw + 1] = id bag[id] = bag[id] - 1 Lb.thrown({ ball = id }) return b == battle end
P.press = function() taps = taps + 1 Lb.step(true) end
Lb = make(P, { on = function() return on end, now = function() return clock end, save = { get = function(_, k) return kept[k] end, set = function(_, k, v) kept[k] = v end },
  se = function(s) heard[#heard + 1] = s end, haptic = function() buzzed = buzzed + 1 end, stand = function() return stand end, lent = function() return lent end,
  busy = function() return busy end, view = view, log = function(...) lines[#lines + 1] = string.format(...) end })
local function later(s) clock = clock + (s or 1) end

-- ------- which Ball
check("none in the Bag: no button", Lb.offer() == nil)
check("and SELECT is the game's", Lb.step(true) == false)
bag, order = { MASTER = 1 }, { "MASTER" } later()
check("only the Master Ball: none", Lb.offer() == nil and not Lb.step(true))
bag, order = { MASTER = 1, GREAT = 3, POKE = 120 }, { "MASTER", "GREAT", "POKE" } later()
local o = Lb.offer()
check("nothing thrown yet: the first in the Bag, no Master Ball", o and o.id == "GREAT" and o.count == 3 and o.text == "×3", o and o.id)
check("its chance", o.odds == 12.4 and o.oddsText == "12%", o.oddsText)
Lb.thrown({ ball = "POKE" })
check("thrown from the Bag: that one", Lb.offer().id == "POKE" and Lb.offer().text == "×120" and kept.lastball == "POKE")
Lb.thrown({ ball = "MASTER" })
check("the Master Ball isn't remembered", Lb.offer().id == "POKE" and kept.lastball == "POKE")
Lb.thrown({}) Lb.thrown(nil)
check("nor nothing", kept.lastball == "POKE")
kept.lastball = "GREAT" later()
check("the save's own: another loaded", Lb.offer().id == "GREAT")
kept.lastball = "MASTER" later()
check("a Master Ball in a save: the first instead", Lb.offer().id == "GREAT")
kept.lastball = "POKE" bag.POKE = 0 later()
check("out of them: the first in the Bag", Lb.offer().id == "GREAT")
bag.POKE = 2 later()
for _, c in ipairs({ { 0.2, "<1%" }, { 0.99, "<1%" }, { 1, "1%" }, { 54.5, "55%" }, { 99.9, "100%" }, { 100, "100%" } }) do
  odds = c[1] later() check("chance " .. c[1], Lb.offer().oddsText == c[2], Lb.offer().oddsText)
end
odds = nil later()
check("no chance to tell: none shown", Lb.offer().oddsText == nil and Lb.offer().odds == nil)
odds = 30 later()

-- ------- asked a few times a second, and no garbage
Lb.offer() asked = 0
for _ = 1, 60 do clock = clock + 1 / 60 Lb.offer() end
check("the Bag asked a few times a second", asked > 0 and asked <= 6, asked)
do
  for _ = 1, 400 do Lb.offer() end
  collectgarbage() collectgarbage("stop")
  local k = collectgarbage("count")
  for _ = 1, 400 do Lb.offer() end
  local made = collectgarbage("count") - k
  collectgarbage("restart")
  check("no garbage asking", made < 2, made)
end

-- ------- SELECT
threw, heard = {}, {}
check("SELECT: ours", Lb.step(true) == true and threw[1] == "POKE" and #threw == 1, threw[1])
check("one sound", #heard == 1 and heard[1] == "ui.confirm", table.concat(heard, " "))
check("no press, nothing", Lb.step(false) == false and #threw == 1)
check("one fewer at once", Lb.offer().count == 1, Lb.offer().count)
refused, heard = true, {} later()
check("it can't be thrown now: shown so", Lb.offer().off == true and Lb.offer().odds == nil)
check("SELECT: a no, none thrown", Lb.step(true) == true and #threw == 1 and heard[1] == "ui.deny", heard[1])
refused = false later()

-- ------- out of the way
on = false check("off: no button", Lb.offer() == nil and not Lb.step(true)) on = true
stand = true check("another mod's menu: none", Lb.offer() == nil and not Lb.step(true)) stand = false
lent = true check("a party that isn't the player's: none", Lb.offer() == nil and not Lb.step(true)) lent = false
local b0 = battle battle = nil check("no wild battle's commands: none", Lb.offer() == nil and not Lb.step(true)) battle = b0
check("back", Lb.offer() ~= nil)
check("and none thrown meanwhile", #threw == 1)

-- ------- the button by the game's own menu
local VP = { width = 800, height = 600 }
check("drawn", Lb.frame({}, VP) and drew and drew.o.id == "POKE" and drew.x == 10 and drew.r[3] == 3 and drew.anew == true)
local size = drew.size
clock = clock + 1 / 60 Lb.frame({}, VP) check("still there", drew.anew == false and drew.size == size)
VP.width = 900 clock = clock + 1 / 60 Lb.frame({}, VP) check("a window of another size: its words made again", drew.size ~= size) VP.width = 800
local x, y = Lb.at() check("where it is", x == 25 and y == 30, tostring(x) .. " " .. tostring(y))
check("where: by the game's menu", Lb.state().where == "game")
over, heard, taps = true, {}, 0
local function press(ph, at, id) return Lb.pointer({ phase = ph, id = id or 1, x = at or 20, y = 5 }) end
check("a touch beside it: the game's", press("pressed", 70) == nil)
check("a touch on it", press("pressed") == true and #heard == 1 and buzzed == 1)
clock = clock + 1 / 60 Lb.frame({}, VP) check("pressed down", drew.down == true)
check("another finger: the game's", press("released", 20, 2) == nil)
press("moved", 70) clock = clock + 1 / 60 Lb.frame({}, VP) check("slid off: up", drew.down == false)
press("released", 70) for _ = 1, 20 do clock = clock + 1 / 60 Lb.frame({}, VP) end
check("let go beside it: nothing", taps == 0 and #threw == 1)
press("pressed") press("released") check("not thrown before the key is up", #threw == 1)
for _ = 1, 20 do clock = clock + 1 / 60 Lb.frame({}, VP) end
check("let go on it: thrown, one sound", taps == 1 and #threw == 2 and #heard == 2, #heard)
kept.lastball = nil bag = { GREAT = 4 } later() Lb.frame({}, VP)
press("pressed") press("cancelled") for _ = 1, 20 do clock = clock + 1 / 60 Lb.frame({}, VP) end
check("taken away: nothing", #threw == 2)
press("pressed") battle = nil check("the menu gone under the finger", Lb.frame({}, VP) == false) battle = b0
for _ = 1, 30 do clock = clock + 1 / 60 Lb.frame({}, VP) end check("nothing thrown after", #threw == 2)
drew = nil menu = false later() check("the menu hidden by another mod: not drawn", Lb.frame({}, VP) == false and drew == nil) menu = true later()
busy = true check("our own commands up: theirs", Lb.frame({}, VP) == false and drew == nil)
heard = {} Lb.press(true) check("their tap: one throw, the sound theirs", #threw == 3 and #heard == 0) busy = false
later() heard = {} Lb.press() check("or the game's own", #threw == 4 and #heard == 1)
later() press("pressed") check("nothing there any more: a touch is the game's", press("pressed") == nil)

-- ------- one mistake of ours
bag = { GREAT = 4 } later() P.count = function() error("oops") end
check("a failure: no button", Lb.offer() == nil and Lb.state().failed and #lines == 1 and lines[1]:find("oops") ~= nil, lines[1])
check("SELECT is the game's again, for good", Lb.step(true) == false and Lb.frame({}, VP) == false and #lines == 1)
do
  local two = make(P, { on = function() return true end, now = function() return clock end, save = { get = function() end, set = function() end }, log = function(...) lines[#lines + 1] = string.format(...) end })
  P.count = function() return 4 end
  check("another: there", two.offer() ~= nil)
  two.lost("its picture") two.lost("again")
  check("its drawing failed: none from then on, said once", two.offer() == nil and not two.step(true) and #lines == 2 and lines[2]:find("its picture") ~= nil, #lines)
end
print(bad == 0 and ("lastball_test: %d/%d checks passed"):format(n, n) or ("lastball_test: FAILURES %d of %d (checks passed: %d)"):format(bad, n, n - bad))
if bad > 0 then os.exit(1) end
