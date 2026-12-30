-- Driver: the ways WoobOS's screens come and go, started by hand to see them in person. A new game (nothing is
-- saved unless you save it) with a party and a few items; then a key opens a screen from the field, and you
-- close it the usual way (B) to see it leave. Between keys it's the real game: walk about, open things yourself.
--
--   F1  an evolution (the lead evolves; B stops it)     F5  OPTIONS
--   F2  a first catch's Pokedex page                    F6  the Town Map
--   F3  the Bag                                         F7  WoobPad
--   F4  the Pokemon menu                                F8  the PC (its fade through black, then the boot)
--   F9  the list of keys on / off
--
--   POKEPORT_GAME=emerald POKEPORT_VERSION=emerald POKEPORT_DRIVER_PACED=1 \
--   POKEPORT_DRIVER=mods/woob_os/tests/drivers/transitions.lua "/c/Program Files/LOVE/lovec.exe" .
--
-- FireRed, LeafGreen, Ruby, Sapphire and Emerald (the Game Boy games' screens are opened another way).
-- TRANSITIONS_AUTO=1: each in turn by itself, closed again, then it quits, with SHOT_DIR/driver.log saying ok / FAIL:
-- each screen whole within its way in (+ a margin), gone within its way out of when it started leaving, and each of
-- our hosts' draws (wrapped here: the shell's push / pop would hide it at the frame's end) and every frame ending
-- with no canvas, scissor or shader left set (the field first, alone: the game's own frames); the dream's, and the drawer's frosted glass's
-- lighting shaders made (run once more with LOVE_GRAPHICS_USE_OPENGLES=1: Android's). AUDIT_TODO M54.
-- TRANSITIONS_SLOW=<times>: every one of them that many times slower (4: an evolution's way in takes 2 s).

local NOOP = function() end
local KEYS = { "f1", "f2", "f3", "f4", "f5", "f6", "f7", "f8" }
local NAMES = { f1 = "Evolution", f2 = "Catch page", f3 = "Bag", f4 = "Pokemon", f5 = "OPTIONS", f6 = "Town Map",
                f7 = "WoobPad", f8 = "PC" }

local function body(game, log, auto)
  local U = require("tests.drivers.util")
  local function waitFor(pred, limit)
    limit = limit or 600
    local untilT = love.timer.getTime() + limit / 60
    local n = 0
    while n < limit or love.timer.getTime() < untilT do
      if pred() then return true end
      U.wait(1)
      n = n + 1
    end
    return pred() and true or false
  end
  local function settle(t)
    local untilT = love.timer.getTime() + (t or 1)
    waitFor(function() return love.timer.getTime() > untilT end, 2400)
  end
  if not waitFor(function() return game.phase == "boot" and game.boot end, 900) then
    log("the game didn't reach its title")
    return
  end
  game:_handleBootAction({ action = "new_game", name = "WOS", gender = 0 })
  U.wait(90)
  local okR, Runtime = pcall(require, "src.core.game3.runtime")
  if not okR then
    log("this driver is for FireRed, LeafGreen, Ruby, Sapphire and Emerald")
    return
  end
  local Party, P = require("src.core.game3.party"), require("src.core.game3.pokemon")
  local Screens, Bag = require("src.ui.game3.screens"), require("src.core.game3.bag")
  local s = Runtime.getSession()
  local X = game.mods and game.mods.exports and game.mods.exports.woob_os
  -- (an update's notice stays out of the way)
  if X and X._test and X._test.env.notice then X._test.env.notice.WAIT = math.huge end
  if not (X and X._test) then
    log("WoobOS isn't loaded")
    return
  end
  local Sh, Tm, Ts, D, Wt = X._test.shell, X._test.townmap, X._test.sceneHost, X._test.desktop, X._test.pad
  waitFor(function() return Sh.free(game) end, 900)
  local gid = Sh.gameId()
  local rse = gid == "emerald" or gid == "ruby" or gid == "sapphire"
  local FIRST, NEXT = rse and 255 or 4, rse and 256 or 5
  s.party = {}
  for _, n in ipairs({ FIRST, 25, 129, 39 }) do Party.giveMon(s, P.speciesFromNational(n), 14) end
  for _, it in ipairs({ { 13, 5 }, { 4, 10 }, { 68, 2 }, { 139, 3 } }) do pcall(Bag.add, s.bag, it[1], it[2]) end

  -- (slower, to watch: every length multiplied)
  local slow = tonumber(os.getenv("TRANSITIONS_SLOW") or "") or 1
  if slow ~= 1 then
    for _, h in ipairs({ Tm, Ts }) do
      for _, t in ipairs({ h.GROW, h.DREAM }) do t.IN, t.OUT = t.IN * slow, t.OUT * slow end
    end
    D.FADE.IN, D.FADE.OUT = D.FADE.IN * slow, D.FADE.OUT * slow
    Wt.SLIDE.IN, Wt.SLIDE.OUT = Wt.SLIDE.IN * slow, Wt.SLIDE.OUT * slow
  end

  local function busy()
    return Tm.isOpen() or (Ts.isOpen() and not Ts.leaving()) or D.isOpen() or Wt.isOpen() or not Sh.free(game)
  end
  local ACT = {}
  function ACT.f1()
    -- (the lead as it began, so it can evolve every time)
    local fresh = {}
    local kept = s.party
    s.party = fresh
    Party.giveMon(s, P.speciesFromNational(FIRST), 14)
    kept[1] = fresh[1]
    s.party = kept
    require("src.ui.game3.evolution_scene").start(s.party[1], P.speciesFromNational(NEXT), { session = s, onDone = NOOP })
  end
  function ACT.f2()
    local sp = P.speciesFromNational(25)
    if rse then
      require("src.ui.game3.rse.pokedex").showCaughtMon(sp, { session = s, personality = 12345, onDone = NOOP })
    else
      require("src.ui.game3.pokedex").showRegistration(sp, { session = s, onDone = NOOP })
    end
  end
  function ACT.f3() Screens.get("bag", s).show(s.bag, { session = s, onClose = NOOP }) end
  function ACT.f4() Screens.get("party", s).show(s.party, s.move_overlay, { session = s }) end
  function ACT.f5() Screens.get("option", s).show({ session = s, game = game, onClose = NOOP }) end
  function ACT.f6()
    require(gid == "emerald" and "src.ui.game3.rse.region_map" or "src.ui.game3.region_map").show({ session = s })
  end
  function ACT.f7() Sh.openWatch(s) end
  function ACT.f8() require("src.ui.game3.pc_menu").show({ session = s, startMode = "select", onClose = NOOP }) end

  -- ------- the keys, and their list over everything
  local want, shown = nil, true
  local keyWas = love.keypressed
  love.keypressed = function(key, scancode, isrepeat)
    if key == "f9" then
      if not isrepeat then shown = not shown end
      return
    end
    if not ACT[key] then return keyWas(key, scancode, isrepeat) end
    if not isrepeat then want = key end
  end
  local drawWas = love.draw
  local font, said, saidAt = nil, nil, 0
  love.draw = function(...)
    drawWas(...)
    if not shown then return end
    local G = love.graphics
    font = font or G.newFont(12)
    local line = "F1 Evolution   F2 Catch page   F3 Bag   F4 Pokemon   F5 OPTIONS   F6 Town Map   F7 WoobPad   F8 PC   F9 hide"
    if said and love.timer.getTime() - saidAt < 2.5 then line = said end
    G.push("all")
    G.origin()
    G.setScissor()
    G.setFont(font)
    local w = font:getWidth(line) + 16
    G.setColor(0.05, 0.06, 0.1, 0.7)
    G.rectangle("fill", 6, 6, w, 20, 6, 6)
    G.setColor(1, 1, 1, 0.92)
    G.print(line, 14, 9)
    G.pop()
  end
  local function say(words)
    said, saidAt = words, love.timer.getTime()
    log(words)
  end
  local function run(key)
    if busy() then return say(NAMES[key] .. ": close what's open first (B), and wait for the field") end
    local ok, err = pcall(ACT[key])
    if not ok then return say(NAMES[key] .. " couldn't open: " .. tostring(err)) end
    return true
  end

  if auto then
    shown = false
    local G = love.graphics
    local fails = 0
    local function check(ok, what)
      if not ok then fails = fails + 1 end
      log((ok and "ok   " or "FAIL ") .. what)
    end
    -- (what's still set as each of our hosts' draws returns -- the shell pops its own push after, which would hide it
    -- at the frame's end, but everything drawn between is under it -- and at the frame's end; counted per stretch,
    -- the first kind named)
    local frames, dirty, dirtyWhat = 0, 0, nil
    local function left(c0)
      return (G.getCanvas() ~= c0 and "a canvas") or (G.getScissor() and "a scissor") or (G.getShader() and "a shader")
    end
    local function mark(what, where)
      dirty = dirty + 1
      dirtyWhat = dirtyWhat or (what .. " (" .. where .. ")")
    end
    local drawAuto = love.draw
    love.draw = function(...)
      drawAuto(...)
      frames = frames + 1
      local what = left(nil)
      if what then mark(what, "the frame's end") end
    end
    local hostDraws = {}
    for _, h in ipairs({ { Tm, "the full-screen host" }, { Ts, "the scene host" }, { D, "the PC" }, { Wt, "WoobPad" } }) do
      local host, where, was = h[1], h[2], h[1].draw
      hostDraws[#hostDraws + 1] = { host, was }
      host.draw = function(g, vp)
        local c0 = G.getCanvas()
        local a, b = was(g, vp)
        local what = left(c0)
        if what then mark(what, where) end
        return a, b
      end
    end
    local function stretch() dirty, dirtyWhat = 0, nil end
    local function clean(name)
      check(dirty == 0, ("%s: every draw of ours and every frame ends with nothing set (%d left %s)"):format(name, dirty,
        tostring(dirtyWhat or "nothing")))
      stretch()
    end
    local function ours() return Tm.isOpen() or Ts.isOpen() or D.isOpen() or Wt.isOpen() end
    -- (its way in and out, as each host times it; and when it's whole)
    local function lengths(key)
      if key == "f1" then return Ts.DREAM.IN, Ts.DREAM.OUT end
      if key == "f2" then return Ts.GROW.IN, Ts.GROW.OUT end
      if key == "f7" then return Wt.SLIDE.IN, Wt.SLIDE.OUT end
      if key == "f8" then return D.FADE.IN + D.FADE.OUT, D.FADE.LEAVE + D.FADE.LIFT end
      return Tm.GROW.IN, Tm.GROW.OUT
    end
    local pcFaded = false
    local function whole(key)
      if key == "f1" or key == "f2" then return Ts.isOpen() and not Ts.growing() end
      if key == "f7" then return Wt.isOpen() and not Wt.state().riseAt end
      if key == "f8" then
        -- (the black lifted: the desktop clears both marks on the frame it's done, so seen once, then gone)
        local r = D.state()
        if not r then return false end
        if r.fadeAt then pcFaded = true end
        if r.fadeOutAt and love.timer.getTime() - r.fadeOutAt >= D.FADE.OUT then return true end
        return pcFaded and r.fadeAt == nil and r.fadeOutAt == nil
      end
      return Tm.isOpen() and not Tm.growing() and not Tm.veiling()
    end
    local function leaving(key)
      if key == "f1" or key == "f2" then return Ts.isOpen() and Ts.leaving() end
      if key == "f7" then return Wt.isOpen() and Wt.state().leaveAt ~= nil end
      if key == "f8" then return D.isOpen() and D.state().outAt ~= nil end
      return Tm.isOpen() and Tm.leaving()
    end
    local MARGIN = 0.25
    do
      local okR, rName, rVersion = pcall(G.getRendererInfo)
      log("renderer: " .. (okR and (tostring(rName) .. " " .. tostring(rVersion)) or "?"))
    end

    -- (the field alone first: the game's own frames)
    waitFor(function() return not busy() end, 900)
    stretch()
    settle(0.5)
    clean("the field before anything")

    for _, key in ipairs(KEYS) do
      local name = NAMES[key]
      waitFor(function() return not busy() end, 900)
      stretch()
      local inT, outT = lengths(key)
      local t0, f0 = love.timer.getTime(), frames
      pcFaded = false
      local opened = run(key) == true
      local wholeAt, wholeF
      waitFor(function()
        if whole(key) then wholeAt, wholeF = love.timer.getTime(), frames return true end
      end, math.floor((inT * slow + 2) * 60))
      local why = ""
      if not wholeAt then
        local r = key == "f8" and D.state()
        why = r and (" [fadeAt %s, fadeOutAt %s, warm %s, fade %s, now %.2f]"):format(tostring(r.fadeAt),
          tostring(r.fadeOutAt), tostring(r.ctx and r.ctx.warm), tostring(r.ctx and r.ctx.fade), love.timer.getTime())
          or (" [ours open: %s]"):format(tostring(ours()))
      end
      check(opened and wholeAt ~= nil and wholeAt - t0 <= inT * slow + MARGIN,
        ("%s: whole in %s s, %s frames (its way in %.2f s)%s"):format(name,
          wholeAt and ("%.2f"):format(wholeAt - t0) or "never", wholeF and (wholeF - f0) or "-", inT * slow, why))
      settle(key == "f8" and 1.6 * slow or 0.6)
      -- (B until it starts leaving -- an evolution stopped, a boot over, a sheet put away take a few -- then the
      -- way out timed from that start)
      local leftAt, goneAt, leftF, goneF
      local function watch()
        local t = love.timer.getTime()
        if not leftAt and leaving(key) then leftAt, leftF = t, frames end
        if not goneAt and not ours() then
          goneAt, goneF = t, frames
          leftAt, leftF = leftAt or t, leftF or frames
        end
        return goneAt ~= nil
      end
      for _ = 1, 30 do
        if watch() or leftAt then break end
        -- (the PC: B asks to log off, yes and A as the player does -- its fade out is the way being timed)
        local r = key == "f8" and D.state()
        if r and r.sheet == "logoff" then
          r.sheetYes = true
          U.tap(game, "a")
        else
          U.tap(game, "b")
        end
        waitFor(watch, 21)
      end
      waitFor(watch, math.floor((outT * slow + 2) * 60))
      check(goneAt ~= nil and goneAt - leftAt <= outT * slow + MARGIN,
        ("%s: gone in %s s, %s frames of starting to leave (its way out %.2f s)"):format(name,
          goneAt and ("%.2f"):format(goneAt - leftAt) or "never", goneF and (goneF - leftF) or "-", outT * slow))
      settle(0.3)
      clean(name)
      if key == "f1" or key == "f2" then
        local made = Ts.dreamMade and Ts.dreamMade()
        if key == "f1" then check(made == true, "the dream's shader made (" .. tostring(made) .. ")") end
      end
    end

    -- (the notifications drawer on WoobPad: its frosted glass)
    waitFor(function() return not busy() end, 900)
    stretch()
    if run("f7") == true then
      waitFor(function() return whole("f7") end, 300)
      Wt.sheet("notes")
      settle(0.8)
      local made = Wt.frostMade()
      check(made == true, "the drawer's frosted glass made (" .. tostring(made) .. ")")
      Wt.sheet(nil)
      settle(0.6)
      for _ = 1, 10 do
        if not Wt.isOpen() then break end
        U.tap(game, "b")
        settle(0.4)
      end
      waitFor(function() return not Wt.isOpen() end, 300)
      clean("the drawer")
    end

    -- (the Pokemon Center: our monitor over the field, the nurse's own script started as talking to her does)
    local okW, errW = pcall(function()
      local Warp, Map, Profile = require("src.core.game3.warp"), require("src.core.game3.map"),
        require("src.core.game3.profile")
      local Objects, Space, Constants = require("src.core.game3.objects"), require("src.core.game3.scripting.space"),
        require("src.core.game3.constants")
      local mapId = Profile.forSession(s).map.enginePrefix .. (rse and "OLDALE_TOWN_POKEMON_CENTER_1F"
        or "VIRIDIAN_CITY_POKEMON_CENTER_1F")
      waitFor(function() return not busy() end, 900)
      Warp.request(nil, game, mapId, 7, 6, "up", {})
      if not waitFor(function() return Map.current == mapId and not Warp.isBusy() end, 600) then
        return check(false, "the Pokemon Center: got there")
      end
      U.wait(30)
      local gfx = Constants.of(gid):id("event_objects", "OBJ_EVENT_GFX_NURSE")
      local nurse
      for _, lid in ipairs(Objects.listActive()) do
        local eo = Objects.find(lid)
        if eo and eo.def and tonumber(eo.def.graphicsId) == gfx then nurse = eo end
      end
      if not nurse then return check(false, "the Pokemon Center: the nurse found") end
      stretch()
      Space.startScript(nurse.def.scriptKey, nurse.localId or nurse.def.localId, 2)
      -- (her own words and YES / NO are the game's: A through them until her machine runs and our monitor is on)
      local Hm = X._test.pokecenter
      local on = false
      for _ = 1, 40 do
        if Hm and Hm.state().phase == "on" then on = true break end
        U.tap(game, "a")
        settle(0.4)
      end
      check(on, "the Pokemon Center: the monitor on while the machine runs")
      settle(0.6)
      local gone = false
      for _ = 1, 60 do
        if Hm and Hm.state().phase == "off" then gone = true break end
        settle(0.25)
      end
      check(gone, "the Pokemon Center: the monitor away once it's done")
      for _ = 1, 20 do
        if Sh.free(game) then break end
        U.tap(game, "a")
        settle(0.4)
      end
      check(waitFor(function() return Sh.free(game) end, 300), "the Pokemon Center: the field free")
      settle(0.3)
      clean("the Pokemon Center")
    end)
    if not okW then check(false, "the Pokemon Center: " .. tostring(errW)) end

    log(fails .. " failures")
    love.keypressed, love.draw = keyWas, drawWas
    for _, h in ipairs(hostDraws) do h[1].draw = h[2] end
    return
  end

  while true do
    U.wait(1)
    if want then
      local key = want
      want = nil
      run(key)
    end
  end
end

return function(game)
  local auto = os.getenv("TRANSITIONS_AUTO") == "1"
  local dir = os.getenv("SHOT_DIR")
  local logFile = auto and dir and io.open(dir .. "/driver.log", "w") or nil
  local function log(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    local line = table.concat(parts, " ")
    print("[transitions]", line)
    if logFile then
      logFile:write(line, "\n")
      logFile:flush()
    end
  end
  local ok, err = xpcall(function() body(game, log, auto) end, debug.traceback)
  if not ok then log("DRIVER ERROR:", tostring(err)) end
  if logFile then logFile:close() end
  if auto or not ok then love.event.quit() end
end
