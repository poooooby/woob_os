-- Black / White's host (src/gen5/host.lua over src/ds/host.lua) over stand-ins for the engine's: no cart needed.
--   luajit mods/woob_os/tests/gen5_host_test.lua        (from the gen1recomp root)
local n, bad = 0, 0
local function check(what, ok, more)
  n = n + 1
  if not ok then bad = bad + 1 print("FAIL " .. what .. (more ~= nil and "  (" .. tostring(more) .. ")" or "")) end
end

local sounds, own, offs, boxesOpen = {}, 0, 0, 0
local Apps = { pc = function() own = own + 1 coroutine.yield() end }
local Scenes = { cover = function() end, reveal = function() end }
local Boxes = { open = function() boxesOpen = boxesOpen + 1 coroutine.yield() return "leave", {} end }
local Computer = { off = function() offs = offs + 1 end }
local Menu = {}
Menu.__index = Menu
local menuKeys, menuTaps, begun, drawn = {}, 0, 0, {}
function Menu:press(k) menuKeys[#menuKeys + 1] = k end
function Menu:tap() menuTaps = menuTaps + 1 end
function Menu:begin() begun = begun + 1 end
function Menu:draw() end
function Menu:scroll() return 0 end
local MODULES = { ["src.core.game5.Apps"] = Apps, ["src.core.game5.Scenes"] = Scenes, ["src.core.game5.menu.Boxes"] = Boxes,
                  ["src.core.game5.field.Computer"] = Computer, ["src.core.game5.Menu"] = Menu }
local stack = { states = {} }
function stack:push(s) self.states[#self.states + 1] = s end
function stack:pop() return table.remove(self.states) end
local game = { version = "black", background = "field", mode = "field", time = 0, stack = stack, input = {}, field = {},
               host = { theirs = true }, options = { menu = true }, player = { money = 5, map = "zone:1", x = 4, y = 12 },
               audio = { effect = function(_, id) sounds[#sounds + 1] = id end } }
game.menu = setmetatable({ buttons = { draw = function(_, label) drawn[#drawn + 1] = label end } }, Menu)
function game:quickSaveAllowed() return self.mode == "field" and not self.script end
function game:resume(...)
  local ok, err = coroutine.resume(self.script, ...)
  if not ok then error(err, 0) end
  if coroutine.status(self.script) == "dead" then
    self.script, self.mode = nil, "field"
    local after = self.afterEvent
    self.afterEvent = nil
    if after then after() end
  end
end
function game:event(fn, ...)
  assert(not self.script, "Overlapping")
  local args = { ... }
  self.script = coroutine.create(function() fn(self, unpack(args)) end)
  self:resume()
end

local on = true
local make = assert(loadfile("mods/woob_os/src/gen5/host.lua"))()
local base = assert(loadfile("mods/woob_os/src/ds/host.lua"))()
local function host()
  return make({ game = game }, { base = base, require = function(name) return assert(MODULES[name], name) end, enabled = function() return on end,
    log = { warn = function(_, ...) print("warn", string.format(...)) end } })
end
local H = host()
local opened, isOpen, desk = 0, false, nil
local Sh = { hostOpen = function() return isOpen end,
             openDesktop = function(o, mode) opened, desk = opened + 1, o check("a Center's PC", mode == "select") isOpen = true return true end }

check("Black", H.gameId() == "black") game.version = "white" check("White", H.gameId() == "white") game.version = "black"
check("the player is the session", H.session() == game.player)
for _, b in ipairs({ "title", "titlesave", "intro", "starter" }) do game.background = b check("none on: " .. b, H.session() == nil) end
game.background = "battle" check("one in a battle", H.session() == game.player) game.background = "field"
check("the engine's options, not its options menu", H.options() == game.host and H.optionsGame().options == game.host and H.optionsGame().player == game.player)
check("one stand-in, not one a frame", H.optionsGame() == H.optionsGame())
check("free", H.free(game)) game.mode = "menu" check("not in a menu", not H.free(game)) game.mode = "field"
game.cruise = {} check("nor on the cruise", not H.free(game)) game.cruise = nil

-- ------- the PC
check("the PC wrapped", H.ready(Sh) and Apps.__woobOs ~= nil)
game:event(function(g) Apps.pc(g) end)
check("the PC is the desktop, its event waiting", opened == 1 and game.script ~= nil and own == 0)
check("its screen lit, with its sound", game.field.computer.clip == 2 and sounds[#sounds] == 1371)
local back = 0
local function over(open)                  -- (as the shell does: ours off, theirs on, ours again)
  isOpen = false
  H.hold(function() back = back + 1 isOpen = true end)
  open(function() end)
end
over(H.boxes) check("the game's Boxes in the same event", boxesOpen == 1 and back == 0)
H.tick(game) check("waited for", back == 0)
game:resume() H.tick(game) check("ours after them", back == 1 and game.script ~= nil)
over(H.gamePc) check("the game's own PC menu, past our own", own == 1 and opened == 1)
game:resume() H.tick(game) check("and back", back == 2)
do    -- the PC's Battle Box and Help System
  local mode, freed
  local open = Boxes.open
  Boxes.open = function(g, m) mode = m return open(g, m) end
  over(H.battleBox) check("the Battle Box", mode == "battle" and back == 2)
  game:resume() H.tick(game) check("ours after it", back == 3 and game.script ~= nil)
  Boxes.open = open
  MODULES["src.core.game5.menu.Help"] = { open = function() coroutine.yield() return "leave", { up = true } end,
    release = function(s) freed = s.up end }
  over(H.help) H.tick(game) check("the Help System", back == 3 and not freed)
  game:resume() H.tick(game) check("ours after it, its pictures let go", back == 4 and freed == true)
  back, boxesOpen = 2, boxesOpen - 1
end
desk.onClose() check("logged off: the event over, the PC dark", game.script == nil and offs == 1 and H.free(game)) isOpen = false
on = false game:event(function(g) Apps.pc(g) end) check("Desktop off: the game's own", own == 2 and opened == 1) game:resume() on = true
Sh.openDesktop = function() error("broken") end
game:event(function(g) Apps.pc(g) end) check("ours can't open: the game's own", own == 3 and game.script ~= nil) game:resume()
Sh.openDesktop = function(o) opened, desk = opened + 1, o return true end
-- (another load of the mod: one wrap, the last instance's)
local wrapped, press = Apps.pc, Menu.press
local H2 = host() H2.ready(Sh)
check("wrapped once", Apps.pc == wrapped and Menu.press == press)
H = H2

-- ------- WoobPad
local pads = 0
local row = { id = "woob_watch", label = "WOOBPAD", onSelect = function() pads = pads + 1 end }
game.mode = "menu" game.menu:begin(game.player)
game.menu:press("select") check("no row asked for: SELECT the game's", pads == 0 and menuKeys[#menuKeys] == "select")
local rows = H.startRows(H.startRows({ { id = "party" } }, row), row)
check("a row, once", #rows == 2 and rows[2].id == "woob_watch" and rows[2].keepOpen)
game.menu:press("select") check("SELECT: WoobPad", pads == 1)
game.menu:press("down") check("the other keys the game's", menuKeys[#menuKeys] == "down")
game.menu:tap(100, 175) check("a tap on its button", pads == 2 and menuTaps == 0) game.menu:tap(150, 175) check("beside it the game's", menuTaps == 1)
game.menu:draw({}, 0) check("the button drawn", drawn[1] == "Pad") game.menu:draw({}, 0, true) check("not on the menu's passive picture", #drawn == 1)
-- (the game's Boxes from WoobPad: an event of its own, the field menu there again after)
over(H.boxes) check("an event of its own", game.script ~= nil and boxesOpen == 2)
game:resume() H.tick(game) check("the menu again under WoobPad", back == 3 and game.mode == "menu" and game.script == nil)
game.menu:begin(game.player) game.menu:press("select") check("rows gone: no WoobPad", pads == 2)
-- (what gives Pokemon or Poke Balls waits for Juniper's: the game won't save with a Ball before)
check("begun at the catching lesson's end", not H.begun(nil) and not H.begun({}) and not H.begun({ stage = 4 }) and H.begun({ stage = 5 }) and H.begun({ stage = 6 }))

print(string.format("%d/%d checks passed%s  (woob_os gen5 host)", n - bad, n, bad > 0 and (", " .. bad .. " FAILURES") or ""))
os.exit(bad == 0 and 0 or 1)
