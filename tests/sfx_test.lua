-- Standalone: luajit mods/woob_os/tests/sfx_test.lua [game] (from the gen1recomp root; needs that cart imported,
-- Emerald by default).
--
-- The menus' own sounds (src/sfx.lua): every part's file shipped (and credited), every part the code names known and
-- every part used; the game's sound in its place with the option off or where ours can't be had; a button held down
-- one steady ticking; a device gone made again; the game's own switching off left out right after our log off; and,
-- with the mod loaded, a few screens asking for the right ones.
package.path = "./?.lua;./?/init.lua;" .. package.path
local T = require("tests.modkit")
local GAME = arg[1] or "emerald"
local MOD = "mods/woob_os/"
local FILE = assert(loadfile(MOD .. "src/sfx.lua"))()

local function slurp(path)
  local f = io.open(path, "rb")
  local s = f and f:read("*a")
  if f then f:close() end
  return s
end

-- ------- a device of sources that only count
local clock, dead, log = 0, false, {}
local function newSource(data)
  if dead then error("no device") end
  local s = { file = data.name, n = 0 }
  function s:clone() return newSource(data) end
  function s:isPlaying() return self.on == true end
  function s:setVolume(v) self.vol = v end
  function s:setLooping(v) self.loop = v end
  function s:play()
    if dead or self.gone then return false end
    self.on = true
    log[#log + 1] = self.file:gsub("%.ogg$", "") .. (self.loop and "*" or "")
    return true
  end
  function s:stop() self.on = false end
  return s
end
local audio = { newSource = newSource }
local files = { newFileData = function(body, name) return { body = body, name = name } end }
love = { audio = audio, filesystem = files }

local on, vol, reads = true, 0.5, 0
local function make(engine)
  log, dead, clock, on, vol, reads = {}, false, clock + 100, true, 0.5, 0
  return FILE({ now = function() return clock end, on = function() return on end, volume = function() return vol end,
                read = function(p) reads = reads + 1 return slurp(MOD .. p) end, engine = engine })
end
local function heard()
  local s = table.concat(log, " ")
  log = {}
  return s
end

-- ------- the files
local Sx = make()
local credits = slurp(MOD .. "assets/sfx/credits.txt") or ""
local roles = 0
for name, role in pairs(Sx.ROLES) do
  roles = roles + 1
  local body = slurp(MOD .. Sx.DIR .. role.file .. ".ogg")
  T.check(body and body:sub(1, 4) == "OggS", name .. ": " .. role.file .. ".ogg shipped")
  T.check(credits:find("%f[%w_]" .. role.file .. "%f[^%w_]") ~= nil, "  and credited")
  T.check(role.game == false or role.game:find("^SE_") ~= nil, "  the game's sound that stands in")
end
T.check(slurp(MOD .. Sx.DIR .. Sx.SCROLL .. ".ogg") ~= nil, "the quick scroll's file")

-- ------- the parts the code names
do
  local win = package.config:sub(1, 1) == "\\"
  local p = io.popen(win and ('dir /s /b /a-d "' .. (MOD .. "src"):gsub("/", "\\") .. '\\*.lua"')
    or ('find "' .. MOD .. 'src" -name "*.lua"'))
  local used, unknown, old = {}, {}, {}
  for line in p:lines() do
    local rel = line:gsub("\\", "/"):match("(src/.+%.lua)%s*$")
    if rel and rel ~= "src/sfx.lua" then
      for n in (slurp(MOD .. rel) or ""):gmatch('"(ui%.%a+)"') do
        used[n] = true
        if not Sx.ROLES[n] then unknown[#unknown + 1] = rel .. ": " .. n end
      end
      -- (the cursor's old sound asked for outright: only a card dealt at Hold'em still does)
      for _ in (slurp(MOD .. rel) or ""):gmatch('[^%w]se%("SE_SELECT"%)') do old[#old + 1] = rel end
    end
  end
  p:close()
  T.eq(table.concat(unknown, ", "), "", "every part the code names is one")
  for n in pairs(Sx.ROLES) do T.check(used[n], n .. ": used") end
  T.eq(table.concat(old, ", "), "src/apps/casino_holdem.lua", "no screen left on the game's cursor sound")
end

-- ------- ours, or the game's
T.eq(Sx.play("SE_VEND"), "SE_VEND", "one of the game's sounds: the game's to play")
T.check(Sx.play("ui.click") == nil and heard() == "click", "a part: ours")
on = false
T.eq(Sx.play("ui.back"), "SE_SELECT", "the option off: the game's")
T.eq(Sx.play("ui.notify", "SE_BALL_TRAY_BALL"), "SE_BALL_TRAY_BALL", "  the one for that moment when there is one")
T.check(Sx.play("ui.padOpen") == nil, "  or none: WoobPad opened without one")
T.eq(heard(), "", "  and nothing of ours")
on = true
for name, role in pairs(Sx.ROLES) do
  clock = clock + 5
  T.check(Sx.play(name) == nil and heard() == role.file, name .. ": " .. role.file)
end
do
  local pool = Sx.state()
  T.eq(pool.click[1].vol, 0.5, "as loud as the game's SFX VOL")
  vol = 0
  clock = clock + 5
  pool.click[1]:stop()
  Sx.play("ui.click")
  T.eq(pool.click[1].vol, 0, "SFX VOL off: silent")
  vol = 0.5
  for _ = 1, 12 do Sx.play("ui.deny") Sx.play("ui.key") end
  T.check(#pool.deny == 1 and #pool.keypress == 3, "a key hammered: a few at once at most, a long one starting over")
end

-- ------- a button held down
Sx = make()
T.check(Sx.play("ui.move") == nil, "a step")
clock = clock + 0.33
Sx.play("ui.move")
T.eq(heard(), "cursor_move cursor_move", "held: the first two each heard")
for _ = 1, 10 do
  clock = clock + 4 / 60
  Sx.play("ui.move")
  Sx.step()
end
T.eq(heard(), "scroll*", "running: one steady ticking")
local _, loop = Sx.state()
T.check(loop and loop.on, "  kept up")
clock = clock + 0.2
Sx.step()
_, loop = Sx.state()
T.check(loop == nil, "let go: it ends")
clock = clock + 0.2
Sx.play("ui.move")
T.eq(heard(), "cursor_move", "the next step: the cursor's own again")
clock = clock + 0.15
Sx.play("ui.move")
T.eq(heard(), "cursor_move", "pressed quickly by hand: each its own")

-- ------- what can't be
Sx = make()
Sx.play("ui.click")
local pool = Sx.state()
pool.click[1].gone, pool.click[1].on = true, false
heard()
T.check(Sx.play("ui.click") == nil and heard() == "click", "the sound device gone and back: made again")
pool.click[1].gone, pool.click[1].on, dead = true, false, true
T.eq(Sx.play("ui.click"), "SE_SELECT", "no device at all: the game's")
T.eq(Sx.play("ui.click"), "SE_SELECT", "  again")
love.audio = nil
Sx = make()
T.eq(Sx.play("ui.move"), "SE_SELECT", "no sound in this LÖVE: the game's")
love.audio = audio
Sx = make()
for _ = 1, 60 do Sx.step() end
T.check(reads == #Sx.FILES, "the files read ahead, one a frame, once each (" .. reads .. ")")
collectgarbage() collectgarbage()
-- (the lowest of a few: LuaJIT's own traces land on the heap once)
local low = 1e9
for _ = 1, 6 do
  local k0 = collectgarbage("count")
  for _ = 1, 300 do Sx.step() end
  low = math.min(low, collectgarbage("count") - k0)
end
T.check(low < 0.1, "nothing made in a frame with nothing to play")

-- ------- the PC's switching off
do
  local played = {}
  local Audio = { playSe = function(id) played[#played + 1] = id return true end }
  local mods = { ["src.core.game3.audio"] = Audio, ["src.core.game3.se_ids"] = { SE_PC_OFF = 3 } }
  Sx = make(function(n) return mods[n] end)
  Audio.playSe(3)
  T.eq(#played, 1, "the game's PC off: as ever")
  Sx.play("ui.pcOff")
  Audio.playSe(5)
  Audio.playSe(3)
  T.eq(#played, 2, "after our log off: left out, nothing else")
  Audio.playSe(3)
  T.eq(#played, 3, "  once")
  Sx.play("ui.pcOff")
  clock = clock + 30
  Audio.playSe(3)
  T.eq(#played, 4, "  and not a good while after")
  local w = Audio.playSe
  Sx.play("ui.pcOff")
  T.check(Audio.playSe == w, "the engine's function wrapped once")
end

T.finish("woob_os sounds")
