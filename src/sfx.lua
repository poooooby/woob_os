-- The menus' own sounds (assets/sfx/*.ogg; whose each is: credits.txt there). Our screens ask for a part ("ui.move",
-- "ui.back"), never for a file; each part has the game's sound that stands in for it, played instead with the option
-- off (uiSounds), or where ours can't be.
--
--   Sx = Sfx(deps)    deps: read(path) -> the file's bytes or nil ; on() -> the option ; volume() -> 0..1, the game's
--                     own SFX VOL ; now() -> seconds ; engine (src/shell.lua's, Gen 3 only: see "ui.pcOff")
--   Sx.play(name, alt) -> nil once ours has sounded, else the game's sound to play: `name` itself when it's one of the
--                     game's (SE_...), or the part's stand-in (`alt` when the caller has its own, e.g. the game's for
--                     that very moment)
--   Sx.step()         once a frame: the files read one a frame, the quick scroll's loop ended
--   Sx.shut()         whether our log-off sound has just played (asked once: the game's own after it stays quiet)
--   Sx.ROLES, Sx.DIR, Sx.forget(), Sx.state() (the tests)
--
-- A cursor running (a button held down, the list flying by) is one steady ticking, not the cursor's sound fifteen
-- times a second: the third step in a row starts it, and it ends with the last one.

local DIR = "assets/sfx/"
-- each part: its file, the game's sound that stands in (false: none), how many may sound at once (a long one starts
-- over rather than pile up), and quick = the parts a held button runs through
local ROLES = {
  ["ui.move"]     = { file = "cursor_move", game = "SE_SELECT", voices = 3, quick = true },
  ["ui.option"]   = { file = "scratch", game = "SE_SELECT", voices = 3, quick = true },
  ["ui.page"]     = { file = "page_turn", game = "SE_SELECT", voices = 2 },
  ["ui.click"]    = { file = "click", game = "SE_SELECT", voices = 2 },
  ["ui.confirm"]  = { file = "confirm", game = "SE_SELECT", voices = 2 },
  ["ui.back"]     = { file = "cancel", game = "SE_SELECT", voices = 2 },
  ["ui.toggle"]   = { file = "toggle_on", game = "SE_SELECT", voices = 2 },
  ["ui.key"]      = { file = "keypress", game = "SE_SELECT", voices = 3 },
  ["ui.pick"]     = { file = "pick_up", game = "SE_SELECT", voices = 2 },
  ["ui.put"]      = { file = "put_down", game = "SE_SELECT", voices = 2 },
  ["ui.swap"]     = { file = "switch", game = "SE_SELECT", voices = 2 },
  ["ui.deny"]     = { file = "deny", game = "SE_FAILURE", voices = 1 },
  ["ui.success"]  = { file = "success", game = "SE_SUCCESS", voices = 1 },
  ["ui.money"]    = { file = "purchase", game = "SE_SHOP", voices = 1 },
  ["ui.appOpen"]  = { file = "maximize", game = "SE_SELECT", voices = 1 },
  ["ui.appClose"] = { file = "minimize", game = "SE_SELECT", voices = 1 },
  ["ui.padOpen"]  = { file = "pad_open", game = false, voices = 1 },
  ["ui.padClose"] = { file = "pad_close", game = "SE_SELECT", voices = 1 },
  ["ui.pcOn"]     = { file = "pc_log_on", game = "SE_PC_LOGIN", voices = 1 },
  ["ui.pcOff"]    = { file = "pc_log_off", game = "SE_SELECT", voices = 1 },
  ["ui.notify"]   = { file = "notification", game = "SE_PIN", voices = 1 },
  ["ui.outbid"]   = { file = "outbid", game = "SE_FAILURE", voices = 1 },
  ["ui.lost"]     = { file = "notification_bad", game = "SE_SELECT", voices = 1 },
}
local SCROLL = "scroll"
-- (a held button steps every 4 frames, a fifteenth of a second; by hand nobody gets under a tenth)
local QUICK, QUICK_END = 0.1, 0.14
-- (the PC's fade out to the field, the script after it)
local SHUT = 4

local FILES = { SCROLL }
for _, role in pairs(ROLES) do FILES[#FILES + 1] = role.file end
table.sort(FILES)

return function(deps)
  local Sx = { ROLES = ROLES, DIR = DIR, SCROLL = SCROLL, FILES = FILES }
  local pool = {}                 -- a file's sources, the first the one the rest are copies of ; false: can't be had
  local turnOf = {}               -- the one to start over next, when they're all sounding
  local lastQuick, loop, shutAt, warmed = -10, nil, nil, 0

  local function now() return deps.now and deps.now() or os.clock() end
  local function on() return not deps.on or deps.on() end
  local function volume()
    local ok, v = pcall(deps.volume)
    v = ok and tonumber(v) or 1
    return v < 0 and 0 or v > 1 and 1 or v
  end

  local function made(file)
    local path = DIR .. file .. ".ogg"
    local body = deps.read and deps.read(path)
    if type(body) ~= "string" then return nil end
    return love.audio.newSource(love.filesystem.newFileData(body, file .. ".ogg"), "static")
  end
  local function sources(file)
    local list = pool[file]
    if list == nil then
      list = false
      if love and love.audio and love.audio.newSource and love.filesystem and love.filesystem.newFileData then
        local ok, src = pcall(made, file)
        if ok and src then list = { src } end
      end
      pool[file] = list
    end
    return list
  end
  local function voice(file, most)
    local list = sources(file)
    if not list then return nil end
    for i = 1, #list do
      if not list[i]:isPlaying() then return list[i] end
    end
    if #list < most then
      local src = list[1]:clone()
      list[#list + 1] = src
      return src
    end
    local i = (turnOf[file] or 0) % #list + 1
    turnOf[file] = i
    list[i]:stop()
    return list[i]
  end
  local function start(file, most, looping)
    local src = voice(file, most)
    if not src then return nil end
    src:setLooping(looping)
    src:setVolume(volume())
    return src:play() and src or nil
  end
  -- (a source that no longer plays -- the sound device gone and back, a headset pulled out -- is made again, once)
  local function sound(file, most, looping)
    local ok, src = pcall(start, file, most, looping)
    if ok and src then return src end
    if not pool[file] then return nil end
    pool[file] = nil
    ok, src = pcall(start, file, most, looping)
    return ok and src or nil
  end

  local function endLoop()
    if loop then pcall(loop.stop, loop) end
    loop = nil
  end

  -- Gen 3: the PC's own switching off, played by the game's script once the desktop is gone, left out after ours
  local function hushGame()
    local Audio, Ids = deps.engine("src.core.game3.audio"), deps.engine("src.core.game3.se_ids")
    if not (Audio and Audio.playSe and Ids and Ids.SE_PC_OFF) then return end
    local w = rawget(Audio, "__woobOsSfx")
    if not w then
      w = { orig = Audio.playSe }
      Audio.__woobOsSfx = w
      Audio.playSe = function(id, opts)
        if id == w.id and w.impl and w.impl() then return true end
        return w.orig(id, opts)
      end
    end
    w.id, w.impl = Ids.SE_PC_OFF, Sx.shut
  end

  function Sx.play(name, alt)
    local role = ROLES[name]
    if not role then return name end
    local game = alt or role.game or nil
    if not on() then return game end
    if role.quick then
      local t = now()
      local since = t - lastQuick
      lastQuick = t
      if since >= 0 and since < QUICK then
        if loop then return nil end
        loop = sound(SCROLL, 1, true)
        if loop then return nil end
      end
    end
    if not sound(role.file, role.voices, false) then return game end
    if name == "ui.pcOff" then
      shutAt = now()
      if deps.engine then pcall(hushGame) end
    end
    return nil
  end

  function Sx.shut()
    local at = shutAt
    shutAt = nil
    local since = at and now() - at
    return since ~= nil and since >= 0 and since < SHUT
  end

  function Sx.step()
    if loop then
      local since = now() - lastQuick
      if since < 0 or since > QUICK_END then endLoop() end
    end
    if warmed < #FILES and on() then
      warmed = warmed + 1
      sources(FILES[warmed])
    end
  end

  function Sx.forget()
    endLoop()
    for _, list in pairs(pool) do
      if list then for _, src in ipairs(list) do pcall(src.stop, src) end end
    end
    pool, turnOf, lastQuick, shutAt, warmed = {}, {}, -10, nil, 0
  end
  function Sx.state() return pool, loop end

  return Sx
end
