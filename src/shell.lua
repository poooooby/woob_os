-- The shell: puts the desktop (src/desktop.lua) where the game's PC menu was. No engine edits:
--   - the game's PC scripts open their menu through src.ui.game3.pc_menu's show(opts) at the time
--     they run (scripting/adapters.lua openPc), so wrapping that one function catches a Pokémon
--     Center PC's menu (startMode "select") and the player's bedroom PC (opts.bedroom). Every other
--     way in (the storage menu, the player's PC menu the scripts open after a choice) goes to the
--     game's own menu as before. The PC's turn-on flicker and sounds stay the game's.
--   - script.command skips the game's "booted up the PC" and "Which PC should be accessed?" lines
--     in front of those two menus (the boot does their job); with the Desktop option off they stay
--   - the wrapper is installed once per process on the module (PcMenu.__woobOs) and calls the
--     current mod instance's `impl`, so loading the mod again (another game) never wraps it twice
--   - the desktop is a Gen 3 UI stack layer (it takes the buttons, holds the script) drawn over the
--     whole window from render.hud; taps and clicks from input.pointer, the wheel from input.wheel;
--     the on-screen touch pad (and FireRed / LeafGreen's L / R help) is put away while it is up and
--     put back as it was
--   - an app hands the game's script the menu row the game's own list has for it (pc_menu's
--     _rootEntries: FireRed / LeafGreen storage, player, Oak, Hall of Fame, log off; Ruby /
--     Sapphire / Emerald storage, player, Hall of Fame, log off), so the script runs on exactly as
--     if the row was chosen, and comes back to the PC menu - the desktop again, without the boot
--
--   - WoobPad (src/desktop.lua as a tablet) is the same apps in the player's hands: its own layer
--     ("woob_watch"), pushed from the START menu's row (over the menu: closing it is the menu again)
--     or from a tap on a notification's banner over the field (closing it is the field again).
--     One of the two is open at a time; the hooks below go to whichever is
--   - the game's Town Map (the item, the wall maps) and its Fly map (the party menu's Fly): the 3D map
--     (src/townmap.lua, layer "woob_map") in their place, through the region map modules' show()
--     (FireRed / LeafGreen's src.ui.game3.region_map, Ruby / Sapphire / Emerald's rse.region_map),
--     wrapped once per process like the PC menu; its choice handed to the game's own callbacks (so
--     Fly flies as the game does); START opens the game's own map instead, Settings can keep it
--   - once a second, whatever is on screen (deps.tick: R-Bay and the GTS settle, notifications
--     come from them), and the notifications' banner over the field while the player is free to
--     move (src/notify.lua)
--
--   Sh = shell(mod, deps)   deps: require ; log ; desktop (made) ; watch (WoobPad: a desktop, made) ; apps ;
--                           notify (src/notify.lua) ; tick() ; session() ; padOn() -> the WoobPad option
--                           (off: no row, no pad, no banner over the field) ; watchRow() -> the START
--                           row shown ; watchLabel() -> its words ; townmap (src/townmap.lua) ;
--                           map3d (env.map3d: its model) ; map3dOn() -> the 3D Town Map wanted ;
--                           pokenav (src/pokenav.lua) ; onCall(session, trainerId, msg) (a field call)
--   Sh.install() (load: the hooks) ; Sh.ready() (game.ready: the PC menu wrap) ; Sh.layer ;
--   Sh.openWatch(session, opts) (opts: { app, state } to open an app at once) ; Sh.free(game) ; Sh.receiving() ; Sh.lent(s) ;
--   Sh.openFromGear(appId, game) -> true (a Kanto Gear tile: the app on the Gear's screen, src/gear_panel.lua,
--   only with the player free in the field) ; Sh.gearOpen(appId) ; Sh.closeGear() ; Sh.showing(id) -> that
--   app is up in a full-screen host or on the Gear's screen ;
--   Sh.openTownMap(opts, orig, family) (the wrapped show()'s)
--
--   deps.host (Red / Blue / Yellow, Gold / Silver / Crystal: src/gb/host.lua): the game's own pieces
--   for the Game Boy games, where the Gen 3 ones above don't exist -- the screen stack (push / pop /
--   has), sounds, the free test, the PC takeover (host.ready(Sh) calls Sh.openDesktop), the START row.
--   Without it, everything is the Gen 3 code here.

-- the graphics stack's depth (nil where it can't be told: the headless stand-in) and a pop back to it: a draw that
-- errored between its own push and pop would otherwise leave its canvas, shader or scissor in force and grow the stack
-- a level a frame
local Gs = {}
function Gs.depth(g)
  local f = g and g.getStackDepth
  if type(f) ~= "function" then return nil end
  local ok, d = pcall(f)
  return ok and tonumber(d) or nil
end
function Gs.unwind(d, g)
  if not d then return end
  for _ = 1, 64 do
    local now = Gs.depth(g)
    if not now or now <= d then return end
    g.pop()
  end
end

return function(mod, deps)
  local req = deps.require or require
  local log = deps.log
  local D, A, Wt, Nt, Tm = deps.desktop, deps.apps, deps.watch, deps.notify, deps.townmap
  -- (the scene host: another full-screen host, for the game's moments we stage ourselves -- an evolution,
  -- a catch's page and its nickname -- on its own layer, over everything else, a modern menu included)
  local Ts = deps.scenes
  local Sh = { LAYER_ID = "woob_os", WATCH_ID = "woob_pad", MAP_ID = "woob_map", SCENE_ID = "woob_scene" }
  Sh.PAD_ID = Sh.WATCH_ID
  local H = deps.host

  local engineMods = {}
  local function engine(name)
    local m = engineMods[name]
    if m then return m end
    local ok
    ok, m = pcall(req, name)
    m = ok and type(m) == "table" and m or nil
    engineMods[name] = m
    return m
  end
  Sh.engine = engine

  -- (the menus' own sounds, "ui.move" and the rest: src/sfx.lua; `alt` the game's one for that moment)
  local function se(name, alt)
    if H then return H.se(name, alt) end
    if deps.sfx then
      name = deps.sfx.play(name, alt)
      if not name then return end
    end
    local Ids, Audio = engine("src.core.game3.se_ids"), engine("src.core.game3.audio")
    local id = Ids and Ids[name]
    if id and Audio and Audio.playSe then pcall(Audio.playSe, id) end
  end
  Sh.se = se
  -- (a sound's first play is the engine making it from the game's music data, 8 to 45 ms; queued
  -- here it's made in the background, a little each frame, lower priority numbers first)
  function Sh.prewarm(names, priority)
    if H then return H.prewarm and H.prewarm(names, priority) end
    local Ids, Audio = engine("src.core.game3.se_ids"), engine("src.core.game3.audio")
    if not (Ids and Audio and Audio.prewarmSe) then return end
    for _, name in ipairs(names) do
      local id = Ids[name]
      if id then pcall(Audio.prewarmSe, id, priority) end
    end
  end

  -- FireRed / LeafGreen's help (L or R in the field opens it, and the game's update stops under
  -- it): off while the desktop is up (L / R are the desktop's pages and the boxes), back after
  local helpPrev, helpOff = nil, false
  local function help(hide)
    if H then return end
    local Help = engine("src.ui.game3.help_system")
    if not Help then return end
    if hide then
      if not helpOff then helpPrev, helpOff = Help.enabled, true end
      Help.enabled = false
    elseif helpOff then
      helpOff = false
      Help.enabled = helpPrev
    end
  end

  -- the on-screen touch pad: put away while the desktop is up, back as it was after (and the help
  -- with it); `keepTouch`: the 3D map's up, the pad left out for a phone with no controller (the engine
  -- shows it only on Android / iOS while no controller's in use, and its buttons take their touches first)
  local padPrev, padHidden = nil, false
  -- (or left on but neither drawn nor pressed, `ghost`: a mod that lays a battle out above the touch pad while it's
  -- there -- WoobleView before 0.21.0 -- would move the picture into the panel's place the moment it went)
  local ghosted = nil
  -- (when the shell last drew: what it leaves in the engine's touch pad stands only while it does -- the game left
  -- in the middle of a battle, the pad's own come back by themselves)
  local aliveAt = nil
  local function wall() return love and love.timer and love.timer.getTime() or 0 end
  local function alive() return aliveAt ~= nil and wall() - aliveAt < 0.5 end
  local function ghostPad(on)
    local TC = engine("src.core.TouchControls")
    if not TC then return end
    if on and not ghosted then
      if TC.reset then pcall(TC.reset, TC) end
      local g = { draw = TC.draw, touchpressed = TC.touchpressed }
      local function back()
        if TC.draw == g.noDraw then TC.draw = g.draw end
        if TC.touchpressed == g.noPress then TC.touchpressed = g.touchpressed end
        if ghosted == g then ghosted = nil end
      end
      g.back = back
      g.noDraw = function(...)
        if alive() then return end
        back()
        return g.draw(...)
      end
      g.noPress = function(...)
        if alive() then return end
        back()
        return g.touchpressed(...)
      end
      ghosted = g
      TC.draw, TC.touchpressed = g.noDraw, g.noPress
    elseif ghosted and not on then
      ghosted.back()
    end
  end
  -- the game's own TOUCH PAD option, as the player left it. Changed while the pad's put away (our own OPTIONS), it's
  -- what the pad goes back to: else turned off it came back all the same, and turned on it stayed away
  local function followSetting()
    local TC = engine("src.core.TouchControls")
    if not (TC and type(TC.applyOptions) == "function") then return end
    local w = rawget(TC, "__woobOs")
    if not w then
      w = { orig = TC.applyOptions }
      TC.__woobOs = w
      TC.applyOptions = function(self, ...)
        local res = w.orig(self, ...)
        if w.impl then pcall(w.impl, self) end
        return res
      end
    end
    w.impl = function(self)
      if not (padHidden and alive()) then return end
      padPrev = self.enabled
      self.enabled = false
    end
  end
  followSetting()
  function Sh.padSetting()
    if padHidden then return padPrev ~= false end
    local TC = engine("src.core.TouchControls")
    return not TC or TC.enabled ~= false
  end
  function Sh.showPad()
    local TC = engine("src.core.TouchControls")
    if padHidden then padPrev = true elseif TC then TC.enabled = true end
  end
  -- (`keepHelp`: the touch battle panel, the battle under it still played by a controller)
  local function pad(hide, keepTouch, keepHelp)
    if not keepHelp then help(hide) end
    local TC = engine("src.core.TouchControls")
    if not TC then return end
    if hide and not keepTouch then
      if not padHidden then
        padPrev, padHidden = TC.enabled, true
      end
      if TC.enabled ~= false then
        TC.enabled = false
        if TC.reset then pcall(TC.reset, TC) end
      end
    elseif padHidden then
      padHidden = false
      TC.enabled = padPrev
      if TC.enabled ~= false and TC.reset then pcall(TC.reset, TC) end
    end
  end

  local Layer = { isMenu = true }
  Sh.layer = Layer
  -- (the PC fading in over the field: the field shown under it while `deskSee`; a scene coming in or going out
  -- over what's under it: `sceneSee`)
  local deskSee = false
  local sceneSee = false
  function Layer.handleInput(input) D.input(input) end
  function Layer.update() end
  function Layer.draw()
    local G = love and love.graphics
    if G and not deskSee then
      G.setColor(0, 0, 0, 1)
      G.rectangle("fill", 0, 0, 240, 160)
      G.setColor(1, 1, 1, 1)
    end
  end

  -- (the pad's: the field stays drawn under it, the pad dims it itself)
  local WatchLayer = { isMenu = true }
  function WatchLayer.handleInput(input) if Wt then Wt.input(input) end end
  function WatchLayer.update() end
  function WatchLayer.draw() end

  -- (the 3D Town Map's: full screen, as the game's own map)
  local MapLayer = { isMenu = true }
  Sh.mapLayer = MapLayer
  -- (its input once a frame: the stack's top layer gets it in the field, and in a battle the game hands it
  -- to a screen we stand in for -- src/menus.lua -- which sends it here; both in one frame, only the first)
  -- (and presses fed from outside -- Teachy TV's lessons and the Pokédude pressing keys on our Bag and
  -- Pokémon menu, an empty input on the frames between: an input that presses nothing doesn't use the frame
  -- up, so the press after it in the same frame still lands)
  local frameN, fedAt = 0, -1
  local KEYS = { "a", "b", "up", "down", "left", "right", "l", "r", "start", "select" }
  local function presses(input)
    local wp = input and input.wasPressed
    if not wp then return false end
    for i = 1, #KEYS do
      local ok, yes = pcall(wp, input, KEYS[i])
      if ok and yes then return true end
    end
    return false
  end
  local anyAt = -1
  local Gp = deps.gearPanel
  local function feed(input, to)
    to = to or Tm
    if not to then return end
    if presses(input) then
      if fedAt == frameN then return end
      fedAt = frameN
    elseif anyAt == frameN then
      return
    end
    anyAt = frameN
    to.input(input)
  end
  function MapLayer.handleInput(input) feed(input) end
  -- (the scene host's layer: its buttons as the map's, the game's screen black under it)
  local SceneLayer = { isMenu = true }
  Sh.sceneLayer = SceneLayer
  -- (in a battle the game hands the top layer no buttons -- only its own evolution and naming screens --:
  -- the frame's draw hands them over then, Sh.frame; sceneFedAt: the frame the game did)
  local sceneFedAt = -1
  -- (a controller's buttons read straight from the pad as well, while a scene is up, by the game's own bindings: in
  -- a battle another mod can take presses off the game's input -- the Kanto Gear's battle panel, thinking the battle
  -- still at its commands, eats A and some of the D-pad -- and "Give a nickname?" and the words before it never
  -- moved. A press heard both ways, a few frames apart, counts once. Nothing made: the pads' list kept by their count)
  local PAD_KEYS = { "a", "b", "up", "down", "left", "right", "start", "select" }
  local PAD_DEFAULT = { dpup = "up", dpdown = "down", dpleft = "left", dpright = "right", a = "a", b = "b",
                        start = "start", back = "select" }
  local padList, padCount, padAt = nil, -1, -1
  local padWas, padNow, padFire, firedAt, firedBy = {}, {}, {}, {}, {}
  local function pollPad(input)
    if padAt == frameN then return end
    padAt = frameN
    for i = 1, #PAD_KEYS do padNow[PAD_KEYS[i]] = false end
    local js = love and love.joystick
    local okC, n = false, 0
    if js and js.getJoystickCount and js.getJoysticks then okC, n = pcall(js.getJoystickCount) end
    if not (okC and type(n) == "number" and n > 0) then
      padList, padCount = nil, 0
    else
      if n ~= padCount or not padList then
        local okL, l = pcall(js.getJoysticks)
        padList, padCount = okL and type(l) == "table" and l or nil, n
      end
      local binds = type(input.padBindings) == "table" and input.padBindings or PAD_DEFAULT
      for k = 1, padList and #padList or 0 do
        local j = padList[k]
        if type(j) == "userdata" or (type(j) == "table" and j.isGamepadDown) then
          for button, key in pairs(binds) do
            if padNow[key] == false then
              local okD, down = pcall(j.isGamepadDown, j, button)
              if okD and down then padNow[key] = true end
            end
          end
        end
      end
    end
    for i = 1, #PAD_KEYS do
      local d = PAD_KEYS[i]
      local edge = padNow[d] and not padWas[d]
      padWas[d] = padNow[d]
      local okE, eng = pcall(input.wasPressed, input, d)
      eng = okE and eng == true
      local fire = false
      if eng then
        fire = not (firedBy[d] == "pad" and frameN - (firedAt[d] or -99) <= 4)
        if fire then firedBy[d] = "game" end
      elseif edge then
        fire = not (firedBy[d] == "game" and frameN - (firedAt[d] or -99) <= 4)
        if fire then firedBy[d] = "pad" end
      end
      if fire then firedAt[d] = frameN end
      padFire[d] = fire
    end
  end
  -- (the input a scene is handed: the game's, its buttons as above)
  local PadInput = { src = nil }
  function PadInput.wasPressed(self, k)
    local f = padFire[k]
    if f ~= nil then return f end
    return self.src:wasPressed(k)
  end
  function PadInput.isDown(self, k)
    local okD, d = pcall(self.src.isDown, self.src, k)
    return (okD and d == true) or padNow[k] == true
  end
  setmetatable(PadInput, { __index = function(t, k) return t.src and t.src[k] end })
  local function sceneInput(input)
    if type(input) ~= "table" or type(input.wasPressed) ~= "function" then return input end
    pollPad(input)
    PadInput.src = input
    return PadInput
  end
  function SceneLayer.handleInput(input)
    sceneFedAt = frameN
    feed(sceneInput(input), Ts)
  end
  function SceneLayer.update() end
  function SceneLayer.draw()
    if not sceneSee then Layer.draw() end
  end
  -- (a battle's menu on the Kanto Gear's screen takes the buttons the battle hands its menus)
  function Sh.feedHost(input)
    if Gp and Gp.isBattle and Gp.isBattle() then feed(input, Gp)
    elseif Tm and Tm.isOpen() then feed(input) end
  end
  function MapLayer.update() end
  -- (a battle's menu on the Kanto Gear's screen, on the DS and the Game Boy games: a layer that shows the battle through
  -- and takes its buttons meanwhile; the GBA games' battles hand theirs over themselves)
  local GearLayer = {}
  function GearLayer.handleInput(input) feed(input, Gp) end
  function GearLayer.update() end
  function GearLayer.draw() end

  -- (the desktop is full screen: the field isn't drawn under it; the pad's field stays, dimmed)
  local FULL, OVER = { hideBelow = true, fullscreen = true }, { hideBelow = true, fullscreen = false }
  -- (a full-screen window that fades in and out over the field: the field drawn under it while `seeField`)
  local seeField = false
  local SEE = { hideBelow = true, fullscreen = function() return not seeField end }
  local SEE_DESK = { hideBelow = true, fullscreen = function() return not deskSee end }
  local SEE_SCENE = { hideBelow = true, fullscreen = function() return not sceneSee end }
  -- (the game's screen black under a full-screen window; nothing while the field shows through)
  function MapLayer.draw()
    if not seeField then Layer.draw() end
  end
  local function push(id, layer, see)
    id, layer = id or Sh.LAYER_ID, layer or Layer
    if H then
      if not H.push(id, layer, layer == WatchLayer) then return false end
      pad(true)
      return true
    end
    local Stack = engine("src.ui.game3.stack")
    if not Stack then return false end
    local ok, err = pcall(Stack.push, id, layer,
      (see and (layer == Layer and SEE_DESK or (layer == SceneLayer and SEE_SCENE or SEE)))
      or (layer == WatchLayer and OVER or FULL))
    if not ok then
      if log then log:warn("the desktop could not open: %s", tostring(err)) end
      return false
    end
    pad(true)
    return true
  end
  local function pop(id)
    id = id or Sh.LAYER_ID
    if H then
      H.pop(id)
      pad(false)
      return
    end
    local Stack = engine("src.ui.game3.stack")
    if Stack and Stack.has and Stack.has(id) then pcall(Stack.pop, id) end
    pad(false)
  end
  -- (a screen of ours that needs the game's buttons, the touch pad left out for a phone with no controller:
  -- the full-screen 3D map -- the Town Map, Fly, the Pokégear's map; B is its only way out -- and PC Games,
  -- another mod's game played on real buttons. Everything else of ours is made for touch: the PC's and
  -- WoobPad's Map app has its close button, the 3D button, pinch and drag)
  local function needsButtons(h)
    if not h then return false end
    local r = h.state and h.state()
    if not r then return false end
    -- (one that can't be drawn has nothing to tap: B is its way out)
    if h.failed and h.failed() then return true end
    if h == Tm then return r.ctx ~= nil and r.ctx.app == "map" end
    return r.winApp ~= nil and r.winApp.id == "pcgames"
  end
  Sh.needsButtons = needsButtons

  -- (where a screen of ours goes while the touch pad's out, as the game's own picture does: in portrait, from
  -- the top of the safe area to just above the highest of the pad's buttons (L / R, else the D-pad, A / B,
  -- START / SELECT); in landscape the whole screen, the buttons along its sides as over a battle; under a skin,
  -- the skin's own cutout. nil: the whole screen, as ever)
  local DECK = { "dpad", "a", "b", "l", "r", "start", "select" }
  local AREA = { 0, 0, 1, 1 }
  local TOUCH_GAP = 8
  local function touchArea(vp)
    local TC = engine("src.core.TouchControls")
    if not (TC and TC.visible and TC.layout) then return nil end
    local okV, vis = pcall(TC.visible, TC)
    if not (okV and vis) then return nil end
    local ww, wh = tonumber(vp.width), tonumber(vp.height)
    if not (ww and wh and ww > 0 and wh > 0) then return nil end
    local Skin = engine("src.core.TouchSkin")
    if Skin and Skin.active then
      local PF = engine("src.render.Playfield")
      local okC, x, y, w, h2 = false, nil, nil, nil, nil
      if PF and PF.cutout then okC, x, y, w, h2 = pcall(PF.cutout, ww, wh) end
      if not (okC and x and y and w and h2 and w > 0 and h2 > 0) then return nil end
      AREA[1], AREA[2], AREA[3], AREA[4] = x, y, w, h2
      return AREA
    end
    if ww >= wh then return nil end
    local okL, L = pcall(TC.layout, TC)
    if not (okL and type(L) == "table") then return nil end
    local top = wh
    for i = 1, #DECK do
      local z = L[DECK[i]]
      if z and z.cy then top = math.min(top, z.cy - (z.h or z.w or 0) / 2) end
    end
    local SA = engine("src.core.SafeArea")
    local sx, sy, sw = 0, 0, ww
    if SA and SA.windowRect then
      local okS, x, y, w = pcall(SA.windowRect)
      if okS and tonumber(x) and tonumber(y) and tonumber(w) then sx, sy, sw = x, y, w end
    end
    local h2 = top - TOUCH_GAP - sy
    if h2 < wh * 0.3 then return nil end
    AREA[1], AREA[2], AREA[3], AREA[4] = sx, sy, sw, h2
    return AREA
  end
  Sh.touchArea = touchArea
  -- (a scene that wants no touch pad over it: the naming keyboard)
  local function scenePadless()
    local r = Ts and Ts.state and Ts.state()
    local w = r and r.win
    if Ts and Ts.failed and Ts.failed() then return false end
    return w ~= nil and type(w.noPad) == "function" and w.noPad() == true
  end
  -- (the viewport handed on with that area: kept, refilled each frame)
  local VPA = {}
  local function withArea(vp, area)
    for k in pairs(VPA) do VPA[k] = nil end
    for k, v in pairs(vp) do VPA[k] = v end
    VPA.area = area
    return VPA
  end
  -- (a game screen over ours this frame -- the evolution, the mail reader, Check Tag, a Teachy TV lesson:
  -- the touch pad out for it, and taps not ours)
  local gameAbove = false

  -- the one open (the desktop, WoobPad or the full-screen host), and its layer's id
  local function host()
    if D.isOpen() then return D, Sh.LAYER_ID end
    if Wt and Wt.isOpen() then return Wt, Sh.WATCH_ID end
    if Tm and Tm.isOpen() then return Tm, Sh.MAP_ID end
    return nil
  end
  Sh.host = host
  -- (a battle's menu on the Kanto Gear's screen counts where it has a layer of its own: openOnGear)
  function Sh.hostOpen() return host() ~= nil or (H ~= nil and Gp ~= nil and Gp.isBattle()) end
  -- (where a modern menu is: the full-screen host, or the Kanto Gear's screen in a battle)
  function Sh.menuHost()
    if Gp and Gp.isBattle and Gp.isBattle() then
      local st = Gp.hostState()
      return { isOpen = Gp.isOpen, state = function() return st end }
    end
    return host()
  end

  local function familyOf(game)
    if H then return H.family end
    game = tostring(game or "")
    if game:find("firered", 1, true) or game:find("leafgreen", 1, true) then return "frlg" end
    return "rse"
  end
  local GAMES = { "firered", "leafgreen", "ruby", "sapphire", "emerald" }
  local function gameId()
    if H then return H.gameId() end
    local GV = engine("src.core.GameVersion")
    local g = GV and GV.current and tostring(GV.current) or ""
    for _, id in ipairs(GAMES) do
      if g:find(id, 1, true) then return id end
    end
    return g
  end
  Sh.gameId = gameId

  -- (back from an app the script ran: the next PC menu skips the boot and zooms back into it)
  local warm = nil
  local curGame = nil
  -- (the game last drawn: the Settings app sets the mod's options through it)
  function Sh.game() return curGame end
  function Sh.forget() warm = nil end

  -- the desktop in place of the game's menu; false: let the game's menu open
  local function openDesktop(opts, mode, original)
    local PcMenu = engine("src.ui.game3.pc_menu")
    local rows = {}
    if H then
      if mode == "select" then rows = H.rows(opts) end
    elseif mode == "select" and PcMenu and PcMenu._rootEntries then
      PcMenu._session = opts.session
      local ok, got = pcall(PcMenu._rootEntries)
      if ok and type(got) == "table" then rows = got end
      if #rows == 0 then return false end
    end
    if H and H.showing then H.showing("pc") end
    local ctx = { session = opts.session, mode = mode, family = familyOf(gameId()), rows = rows }
    function ctx.row(id)
      for i, row in ipairs(rows) do
        if row.id == id then return i - 1 end
      end
      return nil
    end
    local closed = false
    local function close()
      closed = true
      deskSee = false
      D.close()
      pop()
    end
    -- (the PC's way in from the field: the field under it until it's black -- ctx.seeField(false) from the desktop)
    function ctx.seeField(on)
      deskSee = on == true
      if H and H.opaque then H.opaque(Sh.LAYER_ID, not deskSee) end
    end
    -- a row to the game's script (127: logged off)
    function ctx.finish(result)
      if closed then return end
      close()
      warm = (result ~= 127 and ctx.app ~= "hall") and { back = ctx.app } or nil
      if opts.onClose then opts.onClose(result) end
    end
    function ctx.done()
      if closed then return end
      close()
      warm = nil
      if opts.onClose then opts.onClose(mode == "select" and 127 or nil) end
    end
    -- (the game's script plays the PC turning off)
    function ctx.logoff()
      if mode == "select" then ctx.finish(127) else ctx.done() end
    end
    -- one of the game's own screens over the desktop: open(onClose) opens it; the desktop comes
    -- back (no boot, the app's icon zooming back) when it closes. With `resume` (an app window's
    -- state), the window itself comes back, handed ctx.resume = { app, state }
    function ctx.over(open, resume)
      D.close()
      pop()
      local back = ctx.app
      local function reopen()
        if closed then return end
        ctx.warm, ctx.back, ctx.fade = true, back, nil
        ctx.resume = resume ~= nil and { app = back, state = resume } or nil
        D.open(ctx)
        push(nil, nil, true)
      end
      if H and H.hold then H.hold(reopen) end
      local ok, err = pcall(open, reopen)
      if not ok then
        if log then log:warn("the game's screen failed to open: %s", tostring(err)) end
        reopen()
      end
    end
    -- the game's own PC menu over the desktop
    function ctx.original(o)
      ctx.over(function(onClose)
        if H then return H.original(o, opts, onClose) end
        original({ session = opts.session, startMode = o.startMode, bedroom = o.bedroom, closeOnExit = true,
                   silentClose = true, onClose = onClose })
      end)
    end
    function ctx.sheet(kind) D.sheet(kind) end
    if warm then
      ctx.warm, ctx.back = true, warm.back
      warm = nil
    else
      -- (from the field, not back from an app's errand: through black)
      ctx.fade = true
    end
    D.open(ctx)
    local fading = ctx.fade and D.state() and D.state().fadeAt ~= nil
    if fading then deskSee = true end
    -- (always the layer that can show the field: logged off, the black lifts off it)
    if not push(nil, nil, true) then
      deskSee = false
      D.close()
      return false
    end
    if fading and H and H.opaque then H.opaque(Sh.LAYER_ID, false) end
    return true
  end
  Sh.openDesktop = openDesktop

  -- WoobPad: the apps (no PC rows: Oak, the Hall, Decorate and log off stay at the PC); putting it
  -- away goes back to what was under it (the START menu, or the field)
  function Sh.openWatch(s, opts)
    if not Wt or Wt.isOpen() or D.isOpen() then return false end
    if Sh.enabled and not Sh.enabled() then return false end
    if deps.padOn and not deps.padOn() then return false end
    s = s or (deps.session and deps.session())
    if Sh.lent(s) then return false end
    if H and H.showing then H.showing("pad") end
    local ctx = { session = s, mode = "pad", host = "pad", family = familyOf(gameId()), rows = {}, warm = true }
    function ctx.row() return nil end
    local closed = false
    local function close()
      if closed then return end
      closed = true
      Wt.close()
      pop(Sh.WATCH_ID)
    end
    ctx.finish, ctx.done, ctx.logoff = close, close, close
    -- one of the game's screens over the pad (Boxes' Summary, an evolution), the pad back on
    -- the app after
    function ctx.over(open, resume)
      Wt.close()
      pop(Sh.WATCH_ID)
      local back = ctx.app
      local function reopen()
        if closed then return end
        ctx.resume = { app = back, state = resume }
        ctx.back, ctx.rise = back, nil
        Wt.open(ctx)
        push(Sh.WATCH_ID, WatchLayer)
      end
      if H and H.hold then H.hold(reopen) end
      local ok, err = pcall(open, reopen)
      if not ok then
        if log then log:warn("the game's screen failed to open: %s", tostring(err)) end
        reopen()
      end
    end
    function ctx.original() end
    function ctx.sheet(kind) if Wt.sheet then Wt.sheet(kind) end end
    if opts and opts.app then ctx.resume = { app = opts.app, state = opts.state } end
    -- (taken out: up from under the screen's foot)
    ctx.rise = true
    Wt.open(ctx)
    if not push(Sh.WATCH_ID, WatchLayer) then
      Wt.close()
      return false
    end
    return true
  end

  -- the 3D map in place of the game's region map (opts: show()'s own: session, mode, onPick, onClose);
  -- family "frlg" | "rse" (which module asked); false: let the game's map open
  function Sh.openTownMap(opts, orig, family)
    if Tm and Tm.leaving and Tm.leaving() then Tm.finishOut() end
    if not Tm or Tm.isOpen() or D.isOpen() or (Wt and Wt.isOpen()) then return false end
    if Sh.enabled and not Sh.enabled() then return false end
    if deps.map3dOn and not deps.map3dOn() then return false end
    if familyOf(gameId()) ~= family then return false end
    local fly = opts.mode == "fly"
    local ctx = { session = opts.session, mode = "townmap", family = family, rows = {} }
    function ctx.row() return nil end
    local closed = false
    -- (it grows in over the field and shrinks away before the game hears: see, leave)
    local function see(on)
      seeField = on == true
      if H and H.opaque then H.opaque(Sh.MAP_ID, not seeField) end
    end
    local function close()
      if closed then return false end
      closed = true
      Tm.close()
      see(false)
      pop(Sh.MAP_ID)
      return true
    end
    local function leave(after)
      if closed then return end
      local function gone() if close() then after() end end
      if not (Tm.shrink and Tm.shrink(gone)) then gone() end
    end
    ctx.finish, ctx.done, ctx.logoff = close, close, close
    function ctx.over() end
    function ctx.original() end
    function ctx.sheet() end
    local Model = deps.map3d and deps.map3d.model
    local so = { mode = fly and "fly" or "town" }
    -- (Fly: the game's own callback, as its map hands it: it flies)
    function so.pick(region, place)
      leave(function()
        local a, b = Model.pickArgs(region, place)
        if family == "frlg" then
          if opts.onPick then opts.onPick(a, b) elseif opts.onClose then opts.onClose(nil) end
        else
          if opts.onPick then opts.onPick(a, b) end
          if opts.onClose then opts.onClose(true) end
        end
      end)
    end
    -- (B: closed as the game's own map closes; its Fly map goes back to the party menu)
    function so.cancel()
      leave(function()
        if family == "frlg" then
          if opts.onClose then opts.onClose(nil) end
          if fly then
            local PartyMenu = engine("src.ui.game3.party_menu")
            if PartyMenu and PartyMenu.returnFromFlyMap then pcall(PartyMenu.returnFromFlyMap) end
          end
        elseif opts.onClose then
          opts.onClose(false)
        end
      end)
    end
    -- (START: the game's own map, as it would have opened)
    function so.classic()
      if not close() then return end
      orig(opts)
    end
    so.grow = see
    if not Tm.open(ctx, so) then return false end
    if not push(Sh.MAP_ID, MapLayer, true) then
      Tm.close()
      see(false)
      return false
    end
    if seeField then see(true) end
    return true
  end

  -- the 3D map over one of the host's own screens (Gold / Silver / Crystal's Pokégear: its Fly map and the
  -- walls' Town Map). o: { session, mode = "fly" | "town", onPick(region, place) (fly: the place chosen),
  -- onClose() (B; not after a pick) } -> true when it opened
  function Sh.openMapScreen(o)
    if Tm and Tm.leaving and Tm.leaving() then Tm.finishOut() end
    if not Tm or Tm.isOpen() or D.isOpen() or (Wt and Wt.isOpen()) then return false end
    if deps.map3dOn and not deps.map3dOn() then return false end
    local ctx = { session = o.session, mode = "townmap", family = familyOf(gameId()), rows = {} }
    function ctx.row() return nil end
    local closed = false
    -- (it grows in over the field and shrinks away before the game hears: see, leave)
    local function see(on)
      seeField = on == true
      if H and H.opaque then H.opaque(Sh.MAP_ID, not seeField) end
    end
    local function close()
      if closed then return false end
      closed = true
      Tm.close()
      see(false)
      pop(Sh.MAP_ID)
      return true
    end
    ctx.finish, ctx.done, ctx.logoff = close, close, close
    function ctx.over() end
    function ctx.original() end
    function ctx.sheet() end
    local so = { mode = o.mode == "fly" and "fly" or "town" }
    -- (Fly: only where the game's own Fly map would go, o.only = { [spawn] = true })
    local Model = deps.map3d and deps.map3d.model
    if Model then Model.flyOnly = o.only end
    local close0 = close
    close = function()
      if Model then Model.flyOnly = nil end
      return close0()
    end
    ctx.finish, ctx.done, ctx.logoff = close, close, close
    local function leave(after)
      if closed then return end
      local function gone() if close() then after() end end
      if not (Tm.shrink and Tm.shrink(gone)) then gone() end
    end
    function so.pick(region, place)
      leave(function() if o.onPick then o.onPick(region, place) end end)
    end
    function so.cancel()
      leave(function() if o.onClose then o.onClose() end end)
    end
    -- (START: the game's own map, as it would have opened)
    if o.classic then
      function so.classic()
        if not close() then return end
        o.classic()
      end
    end
    so.grow = see
    if not Tm.open(ctx, so) then return false end
    if not push(Sh.MAP_ID, MapLayer, true) then
      Tm.close()
      see(false)
      return false
    end
    if seeField then see(true) end
    return true
  end

  -- an app full screen over one of the game's screens (the PokéNav's Phone and Condition,
  -- src/pokenav.lua; the START menu's Pokédex); onClose() when it closes -> true when it opened.
  -- o: { mode (ctx.mode, "pokenav" by default), backKey (the toolbar's way back), classic (the game's
  -- own screen instead: ctx.classic() closes ours and calls it), shop (a real shop counter's model,
  -- src/shop.lua: the Mart in shop mode, ctx.shop),
  -- chrome (false: no toolbar, the window the whole screen), noHints }
  local openOnGear
  function Sh.openFull(appId, s, onClose, state, o)
    if o and o.gear and openOnGear then
      local okG, opened = pcall(openOnGear, appId, s, onClose, o)
      if okG and opened then return true end
      if not okG and log then log:warn("the Kanto Gear's screen couldn't take the menu: %s", tostring(opened)) end
    end
    -- (the last one still on its way out: gone at once, the game told, before this one comes)
    if Tm and Tm.leaving and Tm.leaving() then Tm.finishOut() end
    if not Tm or Tm.isOpen() or D.isOpen() or (Wt and Wt.isOpen()) then return false end
    local app = A.byId(appId)
    if not (app and app.window) then return false end
    o = o or {}
    if H and H.showing then H.showing(appId) end
    local ctx = { session = s, mode = o.mode or "pokenav", family = familyOf(gameId()), rows = {}, app = appId,
                  shop = o.shop, menu = o.menu, notice = o.notice, pick = o.pick, full = true }
    if state then ctx.resume = { app = appId, state = state } end
    function ctx.row() return nil end
    local closed = false
    -- (o.fade: the window fades in over the field and back out to it; it shows the field through while
    -- it says so: ctx.seeField(on))
    local function see(on)
      seeField = on == true
      if H and H.opaque then H.opaque(Sh.MAP_ID, not seeField) end
    end
    local function close()
      if closed then return end
      closed = true
      Tm.close()
      if o.fade or o.veil or o.grow then see(false) end
      pop(Sh.MAP_ID)
      if onClose then onClose() end
    end
    -- (o.grow: the host fades the window in over the field as it grows from the middle, and back the same way;
    -- the close waits for it)
    if o.grow then
      local shut = close
      close = function()
        if closed then return end
        if not (Tm.shrink and Tm.shrink(shut)) then shut() end
      end
    end
    -- (o.veil: the host fades through black from the field and back to it; the close waits for it)
    if o.veil then
      local shut = close
      close = function()
        if closed then return end
        if not (Tm.leave and Tm.leave(shut)) then shut() end
      end
      ctx.veilDelay = Tm.VEIL and Tm.VEIL * 2 or 0
    end
    ctx.finish, ctx.done, ctx.logoff = close, close, close
    if o.fade then ctx.seeField = see end
    function ctx.over() end
    function ctx.original() end
    function ctx.sheet() end
    if o.classic then
      function ctx.classic()
        if closed then return end
        closed = true
        Tm.close()
        -- (asked for while it was still coming in over the field: the field's not shown under the game's own)
        if o.fade or o.veil or o.grow then see(false) end
        pop(Sh.MAP_ID)
        o.classic()
      end
    end
    local so = { maker = app.window, app = appId, chrome = o.chrome ~= false, cancel = close, backKey = o.backKey,
                 noHints = o.noHints, veil = o.veil and see or nil, grow = o.grow and see or nil }
    if not Tm.open(ctx, so) then return false end
    if not push(Sh.MAP_ID, MapLayer, o.fade or o.veil or o.grow) then
      Tm.close()
      if o.veil or o.grow then see(false) end
      return false
    end
    -- (the field asked for while opening, before the layer was there: the Game Boy host hears it now)
    if (o.fade or o.veil or o.grow) and seeField then see(true) end
    return true
  end

  -- ------- the scene host: the game's moments we stage ourselves (an evolution, a catch's page and its
  -- nickname), full screen on their own layer over whatever's up -- a modern menu waits under it. Drawn
  -- only while its layer is the top one: a game screen it opens (the game's summary, to forget a move)
  -- draws itself over it
  local function sceneTop()
    if not (Ts and Ts.isOpen()) then return false end
    if H then return H.isTop(Sh.SCENE_ID) end
    local Stack = engine("src.ui.game3.stack")
    local top = Stack and Stack.top and Stack.top()
    return top ~= nil and top.id == Sh.SCENE_ID
  end
  Sh.sceneTop = sceneTop
  -- -> true while that scene (or any, appId nil) is open
  function Sh.sceneOpen(appId)
    if not (Ts and Ts.isOpen()) then return false end
    local r = Ts.state()
    return appId == nil or (r ~= nil and r.ctx ~= nil and r.ctx.app == appId)
  end
  -- -> true when a scene can be opened: none up, or one only on its way out (Sh.openScene ends that one first --
  -- an evolution right after another, after a catch's page). Who asks "may I open one" asks this, not sceneOpen
  function Sh.sceneFree()
    if not (Ts and Ts.isOpen()) then return true end
    return Ts.leaving ~= nil and Ts.leaving() == true
  end
  -- (a scene still on its way out ended now: the next one's job is made after the last one's answer -- that answer
  -- clears the game's own state, which the next job has just set)
  function Sh.sceneClear()
    if Ts and Ts.leaving and Ts.leaving() then Ts.finishOut() end
  end
  -- -> true when it opened; onClose after ctx.done()
  function Sh.openScene(appId, s, onClose, o)
    -- (the last one still on its way out -- an evolution right after another, after a catch's page: gone at once)
    if Ts and Ts.leaving and Ts.leaving() then Ts.finishOut() end
    if not Ts or Ts.isOpen() then return false end
    local app = A.byId(appId)
    if not (app and app.window) then return false end
    o = o or {}
    local ctx = { session = s, mode = "scene", family = familyOf(gameId()), rows = {}, app = appId,
                  scene = o.scene }
    function ctx.row() return nil end
    local closed = false
    -- (o.grow / o.dream: the host brings it in over what's under it -- the field, a battle, a menu of ours -- and
    -- takes it away the same way; what's under shows through meanwhile)
    local moving = o.grow or o.dream
    local function see(on)
      sceneSee = on == true
      if H and H.opaque then H.opaque(Sh.SCENE_ID, not sceneSee) end
    end
    -- (what the window asked to run once it's gone: the game's answer -- a Game Boy battle pops whatever is on top,
    -- so it must not hear back while the scene is still there)
    local pending = nil
    local function close()
      if closed then return end
      closed = true
      Ts.close()
      if moving then see(false) end
      pop(Sh.SCENE_ID)
      if onClose then onClose() end
      local a = pending
      pending = nil
      if a then a() end
    end
    local leave = close
    if moving then
      local shut = close
      leave = function()
        if closed then return end
        if not (Ts.shrink and Ts.shrink(shut)) then shut() end
      end
    end
    -- ctx.done(after): closes; after() once the scene is off the stack (at once when it already is)
    local function done(after)
      if type(after) == "function" then
        if closed then return after() end
        local prev = pending
        pending = prev and function() prev() after() end or after
      end
      return leave()
    end
    ctx.finish, ctx.done, ctx.logoff = done, done, done
    function ctx.over() end
    function ctx.original() end
    function ctx.sheet() end
    local so = { maker = app.window, app = appId, chrome = false, cancel = function() end, noHints = true,
                 grow = o.grow and not o.dream and see or nil, dream = o.dream and see or nil }
    if not Ts.open(ctx, so) then return false end
    if not push(Sh.SCENE_ID, SceneLayer, moving) then
      Ts.close()
      if moving then see(false) end
      return false
    end
    if moving and sceneSee then see(true) end
    return true
  end

  -- ------- the Kanto Gear apps: their own host on the Gear's screen (src/gear_panel.lua), no layer on
  -- the game's stack; the PC's and WoobPad's windows are the other hosts', and don't change
  local closeGear = nil
  local gearApp = nil   -- (the Gear app open: its ctx and options, to bring back after a battle's menu)
  function Sh.gearOpen(appId)
    -- ("scene": one of ours up -- the evolution, a catch's page, a nickname -- which the Gear stands down for)
    if appId == "scene" then return Ts ~= nil and Ts.isOpen() end
    if not (Gp and Gp.isOpen()) then return false end
    -- ("battle": a battle's menu there, which the Gear stands down for)
    if appId == "battle" then return Gp.isBattle() end
    if Gp.isBattle() then return false end
    return appId == nil or Gp.app() == appId
  end

  -- a battle's menu (the modern Bag, Pokémon menu, summary) on the Kanto Gear's screen, the battle left on
  -- the game's: no layer on the stack (the battle asks its menus itself, and hands them its buttons:
  -- Sh.feedHost), the Gear standing down while it's up. A Gear app open there (locked in a battle) waits
  -- under it and comes back after
  -- (the DS and the Game Boy games: a see-through layer, GearLayer)
  function openOnGear(appId, s, onClose, o)
    if not (Gp and Gp.openBattle and Gp.battleReady()) then return false end
    if Tm and Tm.isOpen() or D.isOpen() or (Wt and Wt.isOpen()) then return false end
    local parked, kept = nil, nil
    if Gp.isOpen() then
      if Gp.isBattle() or not gearApp then return false end
      parked = gearApp
    end
    -- (the parked app back as it was -- a Hold'em hand, R-Bay's page -- else made again; closed meanwhile (a reset):
    -- its window told, so what it holds settles)
    local function unpark()
      if not parked then return end
      local was = kept
      kept = nil
      if gearApp == parked then
        if not (was and Gp.unpark(was)) then Gp.reopen(parked.ctx, parked.so) end
      elseif was and was.win and was.win.close then
        pcall(was.win.close)
      end
    end
    local app = A.byId(appId)
    if not (app and app.window) then return false end
    local ctx = { session = s, mode = "gear", family = familyOf(gameId()), rows = {}, app = appId,
                  menu = o.menu, gear = true }
    function ctx.row() return nil end
    local closed = false
    local function close()
      if closed then return end
      closed = true
      Gp.closeBattle()
      if H then H.pop(Sh.MAP_ID) end
      help(false)
      unpark()
      if onClose then onClose() end
    end
    ctx.finish, ctx.done, ctx.logoff = close, close, close
    function ctx.over() end
    function ctx.original() end
    function ctx.sheet() end
    local so = { maker = app.window, app = appId, chrome = false, cancel = close, noHints = true }
    if parked then kept = Gp.park() end
    if not Gp.openBattle(ctx, so) then
      unpark()
      return false
    end
    if H then
      if not H.push(Sh.MAP_ID, GearLayer, true) then
        closed = true
        Gp.closeBattle()
        unpark()
        return false
      end
      -- (and through the game's stand-in under it, where there is one: the Game Boy games)
      H.opaque(Sh.MAP_ID, false)
    end
    -- (FireRed / LeafGreen's Help off while it's up: L / R are the summary's tabs, not the Help's)
    help(true)
    return true
  end
  function Sh.closeGear() if closeGear then closeGear() end end
  function Sh.showing(id)
    local st = Tm and Tm.isOpen() and Tm.state()
    return (st and st.ctx.app == id) or (Gp ~= nil and Gp.isOpen() and Gp.app() == id) or false
  end

  -- a Kanto Gear tile: R-Bay, Slots or the GTS. They change the party and the money, so they open only
  -- with the player free in the field, and lock (opts.locked) while the game above them is busy
  function Sh.openFromGear(appId, game)
    if not Gp or Gp.isOpen() or not Sh.free(game or curGame) then return false end
    local app = A.byId(appId)
    local s = deps.session and deps.session()
    if not (app and app.window and s) then return false end
    local ctx = { session = s, mode = "gear", family = familyOf(gameId()), rows = {}, app = appId }
    function ctx.row() return nil end
    local closed, over = false, false
    local so
    local function close()
      if closed then return end
      closed = true
      closeGear, gearApp = nil, nil
      if not Gp.isBattle() then Gp.close() end
    end
    ctx.finish, ctx.done, ctx.logoff = close, close, close
    -- one of the game's screens (a traded Pokémon evolving) up on the game's own screen, this one
    -- locked meanwhile and made again after it
    function ctx.over(open, resume)
      over = true
      local came = false
      local function back()
        if closed or came then return end
        came, over = true, false
        ctx.resume = { app = appId, state = resume }
        Gp.reopen(ctx, so)
      end
      if H and H.hold then H.hold(back) end
      local ok, err = pcall(open, back)
      if not ok then
        if log then log:warn("the game's screen failed to open: %s", tostring(err)) end
        back()
      end
    end
    function ctx.original() end
    function ctx.sheet() end
    so = { maker = app.window, app = appId, chrome = true, backKey = "gear.back", cancel = close, noHints = true,
           locked = function() return over or not Sh.free(curGame) end }
    -- (the app asks too: what goes on by itself -- Slots' Auto and free spins -- waits while it's locked)
    ctx.locked = so.locked
    if not Gp.open(ctx, so) then return false end
    closeGear, gearApp = close, { ctx = ctx, so = so }
    return true
  end

  -- the region map modules' show(), wrapped once per process (each calls this instance's `impl`)
  local function wrapMap(name, family)
    local RM = engine(name)
    if not (RM and type(RM.show) == "function") then return false end
    local w = rawget(RM, "__woobOs")
    if not w then
      w = { orig = RM.show }
      RM.__woobOs = w
      RM.show = function(opts)
        local impl = w.impl
        if impl then
          local ok, opened = pcall(impl, opts or {}, w.orig)
          if ok and opened then return nil end
          if not ok and w.log then w.log:warn("the 3D map failed to open: %s", tostring(opened)) end
        end
        return w.orig(opts)
      end
    end
    w.log = log
    w.impl = function(opts, original) return Sh.openTownMap(opts, original, family) end
    return true
  end

  -- the START menu's Pokédex: ours full screen (the game's own still a START away), when it's on;
  -- WoobleDex's Register Owned run first, as before its own
  function Sh.openDex(dex, opts, original)
    if Sh.enabled and not Sh.enabled() then return false end
    if not (deps.dexOn and deps.dexOn()) then return false end
    local s = opts.session or (deps.session and deps.session())
    if not s then return false end
    if deps.registerOwned then pcall(deps.registerOwned, s) end
    return Sh.openFull("pokedex", s, opts.onClose, nil,
      { mode = "dex", backKey = "dex.toMenu", grow = true, classic = function() original(dex, opts) end })
  end
  -- the Pokédex screens' show(dex, opts), wrapped once per process -- and again when another mod has
  -- put its own in since (WoobleDex re-makes them as the game starts)
  local function wrapDex(name)
    local Dm = engine(name)
    if not (Dm and type(Dm.show) == "function") then return false end
    local w = rawget(Dm, "__woobOs")
    if not w or Dm.show ~= w.fn then
      w = w or {}
      w.orig = Dm.show
      w.fn = function(dex, opts)
        local impl = w.impl
        if impl then
          local ok, opened = pcall(impl, dex, opts or {}, w.orig)
          if ok and opened then return nil end
          if not ok and w.log then w.log:warn("the Pokédex failed to open: %s", tostring(opened)) end
        end
        return w.orig(dex, opts)
      end
      Dm.__woobOs = w
      Dm.show = w.fn
    end
    w.log = log
    w.impl = function(dex, opts, original) return Sh.openDex(dex, opts, original) end
    return true
  end

  -- the field's Match Calls (Emerald): the call window's message caught when it's chosen, handed to
  -- deps.onCall(session, trainerId, msg) when the call ends; once per process
  function Sh.wrapCalls()
    local MC, Win = engine("src.core.game3.rse.match_call"), engine("src.ui.game3.rse.pokenav.call_window")
    if not (MC and Win and type(MC.startCall) == "function") then return false end
    local w = rawget(MC, "__woobOs")
    if not w then
      w = { orig = MC.startCall }
      MC.__woobOs = w
      MC.startCall = function(session, game, opts)
        opts = opts or {}
        local f = w.impl
        if f and not opts.fromScript and opts.trainerId then
          local done = opts.onDone
          local o = {}
          for k, v in pairs(opts) do o[k] = v end
          w.lastMsg = nil
          o.onDone = function()
            -- (no words chosen: a call declined, or one that had none)
            pcall(f, session, opts.trainerId, w.lastMsg)
            if done then done() end
          end
          opts = o
          -- (the call window is told only the words: who it is, left for ours)
          local Fc = deps.calls
          if Fc and Fc.wrap then Fc.wrap.trainerId = opts.trainerId end
        end
        return w.orig(session, game, opts)
      end
      -- (the window's chosen message: kept as it's made)
      local Sel = MC.selectMessage
      MC.selectMessage = function(...)
        local m = Sel(...)
        w.lastMsg = m
        return m
      end
    end
    w.impl = deps.onCall
    return true
  end

  -- the player free to move in the field (the engine's own test for its quicksave): no script,
  -- no menu, no message, no battle
  function Sh.free(game)
    if H then return H.free(game) end
    if not (type(game) == "table" and game.phase == "field") then return false end
    local Hud = engine("src.ui.game3.hud")
    if not (Hud and Hud.busy and Hud.startButtonAllowed) then return false end
    local ok, busy = pcall(Hud.busy)
    if not ok or busy then return false end
    local ok2, allowed = pcall(Hud.startButtonAllowed)
    return ok2 and allowed == true
  end

  -- a Pokemon of ours may join the party now: the player free in the field, or at our PC or pad. A script that has just
  -- counted the party, a battle, a contest that keeps the others aside: never under their feet
  -- (Sh.lent(s): the party is part of theirs only -- a contest, a Frontier challenge -- and the rest comes back over it)
  function Sh.lent(s)
    local ask = H and H.lent or not H and deps.lent
    if not ask then return false end
    local ok, yes = pcall(ask, s or deps.session and deps.session())
    return ok and yes == true
  end
  function Sh.receiving()
    if Sh.lent() or H and H.begun and not H.begun(deps.session and deps.session()) then return false end
    if D.isOpen() or (Wt and Wt.isOpen()) then return true end
    return Sh.free(curGame) == true
  end

  -- the wrap of pc_menu.show: once per process, calling this instance
  function Sh.ready()
    if H then return H.ready(Sh) end
    local PcMenu = engine("src.ui.game3.pc_menu")
    if Tm then
      wrapMap("src.ui.game3.region_map", "frlg")
      wrapMap("src.ui.game3.rse.region_map", "rse")
      -- (the Pokédex: FireRed / LeafGreen's, and Ruby / Sapphire / Emerald's, one table)
      if deps.dexOn then
        wrapDex("src.ui.game3.pokedex")
        wrapDex("src.ui.game3.rse.pokedex")
      end
    end
    -- (the PokéNav's Match Call / Trainer's Eyes and Condition: WoobOS's Phone and Condition)
    if deps.pokenav then pcall(deps.pokenav.install) end
    -- (the field's Match Calls: logged in the Phone, a notification)
    if deps.onCall then pcall(Sh.wrapCalls) end
    if deps.calls then pcall(deps.calls.install) end
    if not (PcMenu and type(PcMenu.show) == "function") then
      if log then log:warn("the game's PC menu wasn't found: the PC keeps its own menu") end
      return false
    end
    local w = rawget(PcMenu, "__woobOs")
    if not w then
      w = { orig = PcMenu.show }
      PcMenu.__woobOs = w
      PcMenu.show = function(opts)
        local impl = w.impl
        if impl then
          local ok, opened = pcall(impl, opts or {}, w.orig)
          if ok and opened then return end
          if not ok and w.log then w.log:warn("the desktop failed to open: %s", tostring(opened)) end
        end
        return w.orig(opts)
      end
    end
    w.log = log
    w.impl = function(opts, original)
      if Sh.enabled and not Sh.enabled() then return false end
      local mode = (opts.startMode == "select" and "select") or (opts.bedroom == true and "bedroom") or nil
      if not mode then return false end
      return openDesktop(opts, mode, original)
    end
    return true
  end

  -- the game's two lines before its PC menu ("X booted up the PC." and "Which PC should be
  -- accessed?"): the boot does their job, so they're skipped. In the scripts (msgbox = loadword +
  -- callstd 4): a Center PC is msgbox, goto <menu>; the menu is message, waitmessage, special
  -- CreatePCMenu / ScriptMenu_CreatePCMultichoice; the bedroom PC is msgbox, special BedroomPC.
  local PC_SPECIALS = { CreatePCMenu = true, ScriptMenu_CreatePCMultichoice = true, BedroomPC = true }
  local function pcMenuAt(list, i)
    local row = list and list[i]
    if not (row and row.op == "special") then return false end
    local N = engine("src.core.game3.scripting.natives")
    local ok, name = pcall(N and N.specialName or error, row.id or row[1])
    return ok and PC_SPECIALS[name] == true
  end
  local function promptAt(list, i)
    local row = list and list[i]
    if not row then return false end
    if row.op == "message" then
      return list[i + 1] ~= nil and list[i + 1].op == "waitmessage" and pcMenuAt(list, i + 2)
    end
    if row.op == "waitmessage" then return pcMenuAt(list, i + 1) end
    return pcMenuAt(list, i)
  end
  -- (vm.ctx.pc.index is the row after this one by the time the hook runs)
  function Sh.skips(vm, op, row)
    if op ~= "message" and op ~= "waitmessage" and op ~= "callstd" then return false end
    local pc = vm and vm.ctx and vm.ctx.pc
    local list = pc and vm.scripts and vm.scripts[pc.listKey]
    if not list then return false end
    local i = pc.index
    if op == "message" or op == "waitmessage" then return promptAt(list, i - 1) end
    if tonumber(row and (row.std or row[1])) ~= 4 then return false end
    if pcMenuAt(list, i) then return true end
    local nxt = list[i]
    return nxt ~= nil and nxt.op == "goto" and promptAt(vm.scripts[nxt.target], 1)
  end

  -- each frame (render.hud): the once-a-second tick; the desktop or the pad drawn over the
  -- whole window, else a notification's banner over the field once the player is free
  local tickAt = -1
  local battleUp, battleFailed = false, false
  -- (a scene coming in or going out over a menu of ours -- an evolution from the Bag's Rare Candy: the menu drawn
  -- under it, as it stood: ctx.frozen, nothing of it stepped)
  local function battleUnder(G, viewport)
    if not (deps.battleUi and G and type(viewport) == "table") then return end
    local d0 = Gs.depth(G)
    G.push("all")
    G.origin()
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    pcall(deps.battleUi.frame, G, viewport)
    Gs.unwind(d0 and d0 + 1, G)
    G.pop()
  end
  -- (a screen of ours up, the game's picture still seen under it)
  function Sh.seeing() return seeField or sceneSee end
  local function underScene(G, viewport)
    if not (Tm and Tm.isOpen()) and deps.battleUi then
      if seeField or sceneSee then battleUnder(G, viewport) else deps.battleUi.rest() end
    end
    if not (Ts.growing and Ts.growing() and Tm and Tm.isOpen()) then return end
    local st = Tm.state()
    local c = st and st.ctx
    if c then c.frozen = true end
    pcall(Tm.draw, G, viewport)
    if c then c.frozen = nil end
  end
  function Sh.frame(game, viewport)
    frameN = frameN + 1
    aliveAt = wall()
    local G = love and love.graphics
    local t = love and love.timer and love.timer.getTime() or 0
    if deps.tick and (t - tickAt >= 1 or t < tickAt) then
      tickAt = t
      local ok, err = pcall(deps.tick)
      if not ok and log then log:warn("the tick failed: %s", tostring(err)) end
    end
    -- (the Game Boy games: a game screen opened over ours gone, ours back)
    if H and H.tick then pcall(H.tick, game) end
    -- (and every frame: work done a slice at a time in the background, the map's build)
    if deps.frame then
      local ok, err = pcall(deps.frame, game)
      if not ok and log then log:warn("the frame's work failed: %s", tostring(err)) end
    end
    -- (the layer taken away under it, a reset: the desktop or the pad goes too)
    local Stack = not H and engine("src.ui.game3.stack") or nil
    -- (a scene: its layer gone -> closed (the window lets the game go); on top -> it alone is drawn, the touch
    -- pad out over it, the scene above its buttons (not over the naming keyboard); under a game screen it opened ->
    -- that's drawn, the pad out for it)
    -- (the Game Boy games: their own stack; a state of ours gets the buttons while it's on top)
    if Ts and Ts.isOpen() and H then
      if not H.has(Sh.SCENE_ID) then
        Ts.close()
        pad(false)
      elseif sceneTop() then
        -- (the touch pad left out over it: a phone with no controller plays it -- the text, B to stop an
        -- evolution -- the scene in the room above the pad's buttons; not over the naming keyboard, whose own
        -- keys are the way to type: `noPad`)
        local noPad = scenePadless()
        pad(true, not noPad)
        if G and type(viewport) == "table" then
          local d0 = Gs.depth(G)
          G.push("all")
          G.origin()
          G.setScissor()
          G.setShader()
          G.setBlendMode("alpha")
          local area = not noPad and touchArea(viewport) or nil
          underScene(G, viewport)
          local okS, errS = pcall(Ts.draw, G, area and withArea(viewport, area) or viewport)
          Gs.unwind(d0 and d0 + 1, G)
          G.pop()
          if not okS and log then log:warn("the scene's draw failed: %s", tostring(errS)) end
        end
        return
      elseif H.isTop(Sh.MAP_ID) then
        -- (a menu of ours over the scene -- a move to forget: drawn below, as any)
        pad(true, true)
      else
        pad(true, true)
        return
      end
    end
    if Ts and Ts.isOpen() and Stack then
      if Stack.has and not Stack.has(Sh.SCENE_ID) then
        Ts.close()
        pad(false)
      elseif sceneTop() then
        -- (the touch pad left out over it: a phone with no controller plays it -- the text, B to stop an
        -- evolution -- the scene in the room above the pad's buttons; not over the naming keyboard, whose own
        -- keys are the way to type: `noPad`)
        local noPad = scenePadless()
        pad(true, not noPad)
        if sceneFedAt ~= frameN - 1 and sceneFedAt ~= frameN and type(game) == "table" and game.input then
          feed(sceneInput(game.input), Ts)
        end
        if G and type(viewport) == "table" then
          local d0 = Gs.depth(G)
          G.push("all")
          G.origin()
          G.setScissor()
          G.setShader()
          G.setBlendMode("alpha")
          local area = not noPad and touchArea(viewport) or nil
          underScene(G, viewport)
          local okS, errS = pcall(Ts.draw, G, area and withArea(viewport, area) or viewport)
          Gs.unwind(d0 and d0 + 1, G)
          G.pop()
          if not okS and log then log:warn("the scene's draw failed: %s", tostring(errS)) end
        end
        return
      else
        pad(true, true)
      end
    end
    -- (a phone call in the field: over the picture, as the game's own window is; nothing else of ours is up then)
    local Fc = deps.calls
    if Fc and Fc.isOpen() then
      local up = G and type(viewport) == "table"
      local d0 = up and Gs.depth(G)
      if up then
        G.push("all")
        G.origin()
        G.setScissor()
        G.setShader()
        G.setBlendMode("alpha")
      end
      local okC, shown = pcall(Fc.frame, G, viewport)
      if up then
        Gs.unwind(d0 and d0 + 1, G)
        G.pop()
      end
      if okC and shown then return end
    end
    local h, id = host()
    local gone
    if H then gone = h ~= nil and not H.has(id) else gone = h and Stack and Stack.has and not Stack.has(id) end
    if gone then
      -- (one Sh.openFull made -- a modern menu, a shop, the update notice: closed through its own
      -- close, so the game hears back (a shop's model) and the field stops showing through;
      -- anything else just closes. AUDIT_TODO S3)
      local r = h == Tm and Tm.state and Tm.state() or nil
      if r and r.ctx and r.ctx.full and r.opts and r.opts.cancel then
        local okC, errC = pcall(r.opts.cancel)
        if not okC and log then log:warn("the screen's close failed: %s", tostring(errC)) end
        if Tm.isOpen() then Tm.close() end
      else
        h.close()
      end
      seeField = false
      pad(false)
      h = nil
    end
    -- (a full-screen game screen of ours -- the modern menus, the 3D map, the Pokémon Center -- shows no banner:
    -- one that was up waits for the field again; the PC and WoobPad show their own)
    if h and h == Tm and Nt then pcall(Nt.step, t, false) end
    -- (a game screen opened over a modern menu -- the bag to give from, the mail reader, an evolution:
    -- ours waits under it, not drawn, until it's gone)
    gameAbove = false
    -- (the Game Boy games: a game screen a modern menu opened -- the mod manager, the palette picker -- over it)
    -- (a state of ours over it -- the game's chooser or words routed into the same window: `woobOsAbove` -- isn't)
    if h and h == Tm and H and H.isTop and not H.isTop(id) then
      local r = Tm.state and Tm.state()
      local above = H.top and H.top()
      if r and r.ctx and r.ctx.menu and not (type(above) == "table" and rawget(above, "woobOsAbove")) then
        gameAbove = true
        pad(true, true)
        return
      end
    end
    if h and h == Tm and Stack and Stack.top then
      local r = Tm.state and Tm.state()
      local top = r and r.ctx and r.ctx.menu and Stack.top()
      if top and top.id ~= id then
        -- (it waits on A / B: the touch pad out for it, the help still off)
        gameAbove = true
        pad(true, true)
        -- (a layer that draws what's under it -- Teachy TV's lessons over our Bag -- leaves ours drawn)
        if not top.drawUnder then return end
      end
    end
    -- (a battle's own boxes, words and menus in our look: src/battleui.lua; under the touch panel)
    -- (and under a screen of ours still growing in over it, or going: the game's old boxes never show through)
    if not h or seeField then battleUnder(G, viewport) elseif deps.battleUi then deps.battleUi.rest() end
    -- (a battle's touch panel, under the picture on an upright screen: src/battlepad.lua; the touch pad, whose place
    -- it takes, put away while it's up)
    -- (and the START menu's keys and SAVE's page, over the field: src/startpad.lua, src/savepad.lua)
    -- (and the title's menu, over the whole window: src/titlemenu.lua)
    -- (and the New Game screens, the same way: src/newgame.lua)
    for i = 1, 5 do
      local panel = i == 1 and deps.battlePad or i == 2 and deps.startPad or i == 3 and deps.savePad
        or i == 4 and deps.titleMenu or i == 5 and deps.newGame or nil
      local up = false
      -- (START and SAVE are on the player's second screen: src/ds/lower.lua draws them there)
      if (i == 2 or i == 3) and deps.lower and deps.lower.on() then panel = nil end
      if panel and G and type(viewport) == "table" and not h then
        local d0 = Gs.depth(G)
        G.push("all")
        G.origin()
        G.setScissor()
        G.setShader()
        G.setBlendMode("alpha")
        local okB, got = pcall(panel.frame, G, viewport, t)
        Gs.unwind(d0 and d0 + 1, G)
        G.pop()
        up = okB and got == true
        if not okB and log and not battleFailed then
          battleFailed = true
          log:warn("a touch panel failed: %s", tostring(got))
        end
      end
      if up then
        if i == 1 and panel.keepsPad and panel.keepsPad() then
          -- (from the pad put away to left there: back first)
          if padHidden then pad(false) end
          ghostPad(true)
        else
          ghostPad(false)
          pad(true, false, true)
        end
        battleUp = true
        return
      end
    end
    if battleUp then
      battleUp = false
      ghostPad(false)
      if not h then pad(false) end
    end
    -- (a wild battle's own menu, neither panel of ours on it: the last Ball's button beside it, src/lastball.lua)
    if not h and deps.lastBall and G and type(viewport) == "table" then
      local d0 = Gs.depth(G)
      G.push("all")
      G.origin()
      G.setScissor()
      G.setShader()
      G.setBlendMode("alpha")
      local okL, errL = pcall(deps.lastBall.frame, G, viewport)
      if not okL then deps.lastBall.lost(errL) end
      Gs.unwind(d0 and d0 + 1, G)
      G.pop()
    end
    -- (over the field, nothing of ours open: the GPS's arrow, the WoobPad option or not)
    if not h and deps.fieldDraw and G and type(viewport) == "table" then
      local d0 = Gs.depth(G)
      G.push("all")
      G.origin()
      G.setScissor()
      G.setShader()
      G.setBlendMode("alpha")
      local okF, errF = pcall(deps.fieldDraw, G, viewport, Sh.free(game), t)
      Gs.unwind(d0 and d0 + 1, G)
      G.pop()
      if not okF and log then log:warn("the GPS's arrow failed: %s", tostring(errF)) end
    end
    -- (what people say, in our own boxes: src/dialogue.lua)
    if not h and deps.dialogue and G and type(viewport) == "table" then
      local d0 = Gs.depth(G)
      G.push("all")
      G.origin()
      G.setScissor()
      G.setShader()
      G.setBlendMode("alpha")
      pcall(deps.dialogue.frame, G, viewport, touchArea(viewport))
      Gs.unwind(d0 and d0 + 1, G)
      G.pop()
    end
    -- (the WoobPad option off, or the Desktop's: no banner over the field -- its tap would open WoobPad; the PC's
    -- desktop still shows them)
    if not h and ((deps.padOn and not deps.padOn()) or (Sh.enabled and not Sh.enabled())) then return end
    if not (G and type(viewport) == "table" and (h or Nt)) then return end
    local d0 = Gs.depth(G)
    G.push("all")
    G.origin()
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    local ok, err
    if h then
      local keep = gameAbove or needsButtons(h)
      pad(true, keep)
      local area = keep and touchArea(viewport) or nil
      -- (Options from the title's menu: the menu under it as it comes and goes)
      if seeField and deps.titleMenu then pcall(deps.titleMenu.under, G, viewport) end
      ok, err = pcall(h.draw, G, area and withArea(viewport, area) or viewport)
    else
      ok, err = pcall(Nt.drawField, G, viewport, Sh.free(game), t)
    end
    Gs.unwind(d0 and d0 + 1, G)
    G.pop()
    if not ok and log then log:warn("the desktop's draw failed: %s", tostring(err)) end
  end
  -- the way back to the touch pad (src/touchkeep.lua): where the game itself waits on buttons
  local function padWanted()
    if sceneTop() or battleUp then return false end
    local h = host()
    -- (Battle UI's keys waiting for a tap: it would lie over them)
    if not h and deps.battleUi and deps.battleUi.menuUp() then return false end
    return not h or gameAbove or needsButtons(h)
  end
  Sh.padWanted = padWanted
  function Sh.rescue(viewport)
    local Tk = deps.touchKeep
    local G = love and love.graphics
    if not (Tk and Tk.showing() and G and type(viewport) == "table") then return end
    local d0 = Gs.depth(G)
    G.push("all")
    G.origin()
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    local ok, err = pcall(Tk.frame, G, viewport, padWanted(), host() ~= nil)
    Gs.unwind(d0 and d0 + 1, G)
    G.pop()
    if not ok and log then log:warn("the touch pad's way back failed: %s", tostring(err)) end
  end
  local fieldSw = { press = nil }
  -- a press, a move, a release: the one open takes it; a tap on the field's banner opens the
  -- pad on that notification's app, a swipe up puts it away (still in the drawer's list); nil: not ours
  function Sh.pointer(ev)
    if Gp and Gp.pointer(ev) then return true end
    -- (a banner held when something of ours opened over the field: let go, back where it was)
    if fieldSw.press and (sceneTop() or host()) then
      fieldSw.press = nil
      Nt.pullTo(0)
      Nt.letGo()
    end
    -- (a finger on the player's second screen: a page of ours there, else the game's ; nothing while a window of ours is up
    -- on the other one)
    local low = deps.lower and deps.lower.on()
    local there = low and type(ev) == "table" and ev.id == deps.lower.ID
    if sceneTop() then return there or Ts.pointer(ev) end
    local h = host()
    -- (a game screen over ours: its taps aren't for the one waiting under it)
    if h and gameAbove then return false end
    if h then return there or h.pointer(ev) end
    if there then return deps.lower.pointer(ev) end
    if deps.battlePad then
      local used = deps.battlePad.pointer(ev)
      if used ~= nil then return used end
    end
    if deps.startPad and not low then
      local used = deps.startPad.pointer(ev)
      if used ~= nil then return used end
    end
    if deps.savePad and not low then
      local used = deps.savePad.pointer(ev)
      if used ~= nil then return used end
    end
    if deps.titleMenu then
      local used = deps.titleMenu.pointer(ev)
      if used ~= nil then return used end
    end
    if deps.newGame then
      local used = deps.newGame.pointer(ev)
      if used ~= nil then return used end
    end
    if deps.calls and deps.calls.isOpen() then return deps.calls.pointer(ev) end
    if deps.battleUi and deps.battleUi.pointer(ev) then return true end
    if deps.lastBall and deps.lastBall.pointer(ev) then return true end
    if deps.dialogue then
      local used = deps.dialogue.pointer(ev)
      if used ~= nil then return used end
    end
    -- (a finger on the banner: up, it follows and may go; let go where it was, WoobPad opens on its app. Not
    -- with the WoobPad option off: no banner then, the tap the game's)
    if Nt and type(ev) == "table" and not (deps.padOn and not deps.padOn()) and not (Sh.enabled and not Sh.enabled()) then
      local x, y = tonumber(ev.x) or 0, tonumber(ev.y) or 0
      local fp = fieldSw.press
      if ev.phase == "pressed" and not fp and Nt.onField(x, y) and Nt.grab() then
        fieldSw.press = { id = ev.id, x = x, y = y, moved = false, k = Nt.fieldScale() }
        return true
      end
      if fp and ev.id == fp.id then
        local dy = (y - fp.y) / (fp.k > 0 and fp.k or 1)
        if ev.phase == "moved" then
          if math.abs(dy) > 3 or math.abs(x - fp.x) > 3 * fp.k then fp.moved = true end
          if fp.moved then Nt.pullTo(dy) end
        elseif ev.phase == "released" or ev.phase == "cancelled" then
          fieldSw.press = nil
          if ev.phase == "released" and not fp.moved then
            Nt.letGo()
            local rec = Nt.hitField(x, y)
            if rec then Sh.openWatch(nil, { app = rec.app, state = rec.state }) end
          else
            if ev.phase == "cancelled" then Nt.pullTo(0) end
            Nt.letGo()
          end
        end
        return true
      end
    end
    return nil
  end
  -- the START menu's rows with the pad's where the PokéNav's is or would be, under BAG (the Desktop
  -- option and the Settings choice on)
  function Sh.startRows(list)
    if not (Wt and type(list) == "table" and #list > 0) then return list end
    if Sh.enabled and not Sh.enabled() then return list end
    -- (the WoobPad option off: the game's own rows, its PokéNav / Pokégear among them)
    if deps.padOn and not deps.padOn() then return list end
    if deps.watchRow and not deps.watchRow() then return list end
    -- (Emerald's PokéNav tutorial, Rustboro's Devon scientist: the game's fixed START list, its script
    -- waiting for the POKéNAV row by its place: left exactly as it is, or the script waits forever)
    if not H then
      local SM = engine("src.ui.game3.start_menu")
      if SM and SM._tutorial then return list end
    end
    if H then
      local label = deps.watchLabel and deps.watchLabel() or "WATCH"
      return H.startRows(list, { id = "woob_watch", label = label, onSelect = function() Sh.openWatch(nil) end })
    end
    -- (the game's own START menu only: one with SAVE in it, not a link room's or the Safari Zone's)
    local at, normal, nav, bag = #list, false, nil, nil
    for i, e in ipairs(list) do
      if e.id == "save" then normal = true end
      if e.id == "pokenav" then nav = i end
      if e.id == "bag" then bag = i end
      if (e.id == "exit" or e.id == "mods") and at == #list then at = i end
    end
    if bag then at = bag + 1 end
    if not normal then return list end
    local label = deps.watchLabel and deps.watchLabel() or "WATCH"
    local row = { id = "woob_watch", label = label, onSelect = function(_, s) Sh.openWatch(s) end }
    -- (Ruby / Sapphire / Emerald: in the PokéNav's place, whose Phone, Condition and Ribbons WoobPad has as apps --
    -- unless Settings' Phone and Condition apps is off: the game's own PokéNav then, its row kept)
    if nav and deps.pokenavOn and not deps.pokenavOn() then nav = nil end
    if nav then list[nav] = row else table.insert(list, at, row) end
    return list
  end

  -- the hooks (at load)
  function Sh.install()
    if not H then mod.hooks:wrap("script.command", function(nxt, ctx, op, row, ...)
      if (op == "message" or op == "waitmessage" or op == "callstd") and not (Sh.enabled and not Sh.enabled()) then
        local ok, skip = pcall(Sh.skips, type(ctx) == "table" and (ctx.runner or ctx.vm), op, row)
        if ok and skip then return false end
      end
      return nxt(ctx, op, row, ...)
    end) end
    mod.hooks:wrap("render.hud", function(nxt, game, viewport)
      curGame = game
      local res = nxt(game, viewport)
      if Gp then
        local okG, errG = pcall(Gp.frame)
        if not okG and log then log:warn("the Gear's screen failed: %s", tostring(errG)) end
      end
      Sh.frame(game, viewport)
      if deps.titleMenu and type(viewport) == "table" and love and love.graphics then
        pcall(deps.titleMenu.veil, love.graphics, viewport)
        if deps.newGame then pcall(deps.newGame.veil, love.graphics, viewport) end
      end
      Sh.rescue(viewport)
      return res
    end)
    -- (the Kanto Gear apps' screen: outside the Gear's own wraps, which stand down while it's up)
    if Gp then
      mod.hooks:wrap("render.viewport", function(nxt, ctx) return Gp.viewport(nxt, ctx) end, 1100)
      mod.hooks:wrap("render.window", function(nxt, game, ctx) return Gp.window(nxt, game, ctx) end, 1100)
    end
    mod.hooks:wrap("input.pointer", function(nxt, game, ev)
      local Tk = deps.touchKeep
      if Tk and Tk.pointer(ev, padWanted(), game) then return true end
      local used = Sh.pointer(ev)
      if used ~= nil then return used end
      return nxt(game, ev)
    end)
    mod.hooks:wrap("input.wheel", function(nxt, game, dy)
      if Gp and Gp.wheel(dy) then return end
      if sceneTop() then return Ts.wheel(dy) end
      local h = host()
      if h then return h.wheel(dy) end
      return nxt(game, dy)
    end)
    -- the pad's row in the START menu, above EXIT
    mod.hooks:wrap("ui.start_menu.items", function(nxt, game, items)
      return Sh.startRows(nxt(game, items))
    end)
    return true
  end

  return Sh
end
