-- HeartGold / SoulSilver's host (src/gen4/host.lua) over stand-ins for the engine's: no cart needed.
--   luajit mods/woob_os/tests/gen4_host_test.lua        (from the gen1recomp root)
local n, bad = 0, 0
local function check(what, ok)
  n = n + 1
  if not ok then bad = bad + 1 print("FAIL " .. what) end
end

local began, sounds, rung, checked = {}, {}, false, 0
local Events = { begin = function(self, id) began[#began + 1] = id self.thread = true return true end }
local Phone = { ringing = function() return rung and {} or nil end, stop = function() end, checkBoxes = function() checked = checked + 1 end }
local PC = { new = function(_, onClose, mode) return { close = onClose, mode = mode } end }
local FieldMenu = { openGear = function(g, card) g.menu = { panel = true, card = card } return true end }
local MODULES = { ["src.core.game4.field.Events"] = Events, ["src.core.game4.field.Phone"] = Phone,
                  ["src.core.game4.field.PC"] = PC, ["src.core.game4.FieldMenu"] = FieldMenu,
                  ["src.core.game4.safari.Menu"] = { layout = function(p) return p.safari and {} or nil end },
                  ["src.core.game4.field.UnionRoom"] = { map = 2 } }
local stack = { states = {} }
function stack:push(s) self.states[#self.states + 1] = s end
function stack:pop() return table.remove(self.states) end
local game = { version = "heartgold", stack = stack, player = { money = 5, gear = true, gearCard = 2 },
               input = {}, audio = { effect = function(_, id) sounds[#sounds + 1] = id end } }
game.events = setmetatable({}, { __index = Events })
function game:roaming() return not (self.menu or self.pc or self.events.thread or self.title) end

local on = true
local make = assert(loadfile("mods/woob_os/src/gen4/host.lua"))()
local base = assert(loadfile("mods/woob_os/src/ds/host.lua"))()
local function host()
  return make({ game = game }, { base = base, require = function(name) return assert(MODULES[name], name) end, enabled = function() return on end })
end
local H = host()
local opened, isOpen = 0, false
local desk
local Sh = { hostOpen = function() return isOpen end,
             openDesktop = function(o, mode) opened, desk = opened + 1, o check("a Center's PC", mode == "select") isOpen = true return true end }

check("the game's id", H.gameId() == "heartgold")
game.version = "soulsilver" check("SoulSilver's", H.gameId() == "soulsilver") game.version = "heartgold"
check("the player is the session", H.session() == game.player)
game.title = {} check("none on the title", H.session() == nil and not H.free(game)) game.title = nil

check("the PC wrapped", H.ready(Sh) and Events.__woobOs ~= nil)
game.events:begin(2500)
check("another script is the game's", #began == 1 and opened == 0) game.events.thread = nil
check("the PC's script is the desktop", game.events:begin(2010) == true and opened == 1 and #began == 1)
check("with its sound", sounds[#sounds] == 1547)
desk.onClose() check("and the one of it going off", sounds[#sounds] == 1549) isOpen = false
check("logged off: Bill looks at the Boxes, as after the game's own", checked == 1)
on = false game.events:begin(2010)
check("Desktop off: the game's own", opened == 1 and #began == 2) on, game.events.thread = true, nil
game.pc = {} game.events:begin(2010) check("not free: the game's own", opened == 1) game.pc, game.events.thread = nil, nil
-- (another load of the mod: one wrap, the last instance's)
local wrapped = Events.begin
local H2 = host() H2.ready(Sh)
check("wrapped once", Events.begin == wrapped)
H = H2

-- the stack
local fed = 0
check("a state of ours", H.push("a", { handleInput = function() fed = fed + 1 end }, false) and H.isTop("a") and stack.states[1].isOpaque)
stack.states[1]:update(0) check("handed the buttons", fed == 1)
H.push("a", {}, false) check("once", #stack.states == 1)
H.opaque("a", false) check("the field seen under it", stack.states[1].isOpaque == false)
check("not free under it", not H.free(game))
H.push("b", {}, true) H.pop("a") check("one under another taken out", #stack.states == 1 and H.isTop("b") and not H.has("a"))
H.pop("b") check("all gone, free", #stack.states == 0 and H.free(game))

-- the game's screens over ours
local back = 0
local function reopen() back = back + 1 end
H.hold(reopen) H.boxes(function() reopen() isOpen = true end)
check("Boxes, moving Pokemon", game.pc and game.pc.mode == 2)
H.tick(game) check("kept waiting", back == 0)
game.pc.close() check("back at its close", back == 1 and game.pc == nil and checked == 2)
H.tick(game) check("and only once", back == 1) isOpen = false
H.tick(game) check("nothing left waiting", back == 1)
H.hold(reopen) H.gamePc() check("the game's PC menu, past our own", began[#began] == 2010 and opened == 1)
H.tick(game) check("while it runs", back == 1)
game.events.thread = nil H.tick(game) check("back after it", back == 2)
do    -- the PC's Ball Capsules and Photo Album
  local tunes, kinds, photos = 0, {}, 0
  MODULES["src.core.game4.BallCapsules"] = { kinds = function() return kinds end }
  MODULES["src.core.game4.BallCapsuleEditor"] = { new = function(_, done) return { close = done } end }
  MODULES["src.core.game4.PhotoAlbum"] = { count = function() return photos end,
    open = function(g, done) g.pc = { close = function() g.pc = nil done() end } end }
  MODULES["src.core.game4.field.Travel"] = { music = function() tunes = tunes + 1 end }
  check("no seals, no photos", H.seals(game.player) == 0 and H.photoCount(game.player) == 0)
  kinds, photos = { 1, 7 }, 3
  check("two kinds, three photos", H.seals(game.player) == 2 and H.photoCount(game.player) == 3)
  local at = back
  H.hold(reopen) H.capsules(function() reopen() isOpen = true end)
  check("the capsules up", game.pc ~= nil) H.tick(game) check("waited for", back == at)
  game.pc.close() H.tick(game) check("ours after them", back == at + 1 and game.pc == nil) isOpen = false
  H.hold(reopen) H.photos(function() reopen() isOpen = true end)
  check("the album up", game.pc ~= nil) H.tick(game) check("waited for too", back == at + 1)
  game.pc.close() H.tick(game) check("ours after it, the place's tune again", back == at + 2 and tunes == 1) isOpen = false
  back = at
end
local menu = { start = true }
game.menu = menu H.hold(reopen) H.gear()
check("the Pokegear on its last card", game.menu ~= menu and game.menu.card == "map")
H.tick(game) check("open", back == 2)
game.menu = nil H.tick(game) check("the START menu under WoobPad again", back == 3 and game.menu == menu)
FieldMenu.openGear = function() return false end
check("none here: an error, the menu kept", not pcall(H.gear) and game.menu == menu) game.menu = nil

-- the START menu
local ours, theirs = 0, 0
local row = { id = "woob_watch", label = "WOOBPAD", onSelect = function() ours = ours + 1 end }
local rows = { { id = "bag", label = "BAG" }, { id = "gear", label = "POKEGEAR", onSelect = function() theirs = theirs + 1 end } }
H.startRows(rows, row) H.startRows(rows, row)
check("in the Pokegear's place, once", #rows == 2 and rows[2].label == "WOOBPAD" and rows[2].id == "gear")
rows[2].onSelect() check("it's WoobPad", ours == 1 and theirs == 0)
rung = true rows[2].onSelect() check("a call ringing is answered", ours == 1 and theirs == 1)
local early = H.startRows({ { id = "options", label = "OPTIONS" } }, row)
check("no Pokegear yet: a row of its own", #early == 2 and early[2].id == "woob_watch")
-- (the contest's, the Safari Zone's, the Union Room's: the game's own rows)
for _, at in ipairs({ { "contest", { held = {} } }, { "safari", true }, { "map", 2 } }) do
  game.player[at[1]] = at[2]
  local kept = H.startRows({ { id = "party", onSelect = function() end }, { id = "gear", label = "POKEGEAR" } }, row)
  check(at[1] .. ": the Pokegear the game's, no WoobPad", H.lent() and #kept == 2 and kept[2].label == "POKEGEAR" and not H.padRow)
  game.player[at[1]] = nil
end
check("back in the field: WoobPad's again", not H.lent() and H.startRows({ { id = "gear" } }, row)[1].label == "WOOBPAD")
-- (what gives Pokemon waits for the starter and the Pokedex)
check("before the story: not begun", not H.begun(nil) and not H.begun({ party = {} }) and not H.begun({ party = { {} } })
  and not H.begun({ party = {}, dex = true }))
check("begun", H.begun({ party = { {} }, dex = true }))

print(string.format("%d/%d checks passed%s  (woob_os gen4 host)", n - bad, n, bad > 0 and (", " .. bad .. " FAILURES") or ""))
os.exit(bad == 0 and 0 or 1)
