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
-- TRANSITIONS_AUTO=1: each in turn by itself, closed again, then it quits (a check that every key still works).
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
    local fails = 0
    for _, key in ipairs(KEYS) do
      waitFor(function() return not busy() end, 900)
      local opened = run(key) == true
      settle(0.25)
      local up = Tm.isOpen() or Ts.isOpen() or D.isOpen() or Wt.isOpen()
      settle(1.6 * slow)
      for _ = 1, 30 do
        if not busy() then break end
        if key == "f8" and D.isOpen() and not D.booting() then D.state().ctx.done() else U.tap(game, "b") end
        settle(0.35)
      end
      local closed = waitFor(function() return not busy() end, 600)
      if not (opened and up and closed) then fails = fails + 1 end
      log(((opened and up and closed) and "ok   " or "FAIL ") .. NAMES[key] .. (opened and "" or " (didn't open)")
          .. (up and "" or " (nothing of ours came up)") .. (closed and "" or " (never closed)"))
    end
    log(fails .. " failures")
    love.keypressed, love.draw = keyWas, drawWas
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
