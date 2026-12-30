-- Driver: the desktop in the engine. A new game, a Pokémon Center: one A on the PC boots the desktop
-- with no text box on the way (shots through the boot); Boxes runs the game's own storage menu and the PC menu comes back as the
-- desktop without the boot; Items runs the game's player's PC and back; B then A logs off and the
-- player walks again. Then the mouse alone (a dock icon, the power button, Log Off), the bedroom
-- PC's desktop, window shapes, and the garbage its draw makes. Shots d*.png.
--   SHOT_DIR=<dir> POKEPORT_GAME=firered POKEPORT_VERSION=firered \
--   POKEPORT_DRIVER=mods/woob_os/tests/drivers/desktop_probe.lua love .

local CENTER = { frlg = "VIRIDIAN_CITY_POKEMON_CENTER_1F", rse = "OLDALE_TOWN_POKEMON_CENTER_1F" }

local function body(game, log)
  local U = require("tests.drivers.util")
  local dir = os.getenv("SHOT_DIR") or "/tmp/wos"
  -- (the limit in frames, and at least as long on the wall clock at 60 a second: the frames can
  -- run far faster than that, and the effects waited on keep the wall clock's time)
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
  -- (PROBE_TEXT=<percent>: every shot's texts audited at 100% and at that size first, what's new logged as
  -- "TEXT" lines, the shot taken at that size: tests/drivers/textaudit.lua)
  local textPct, audit = tonumber(os.getenv("PROBE_TEXT")), nil
  local function shot(name)
    if textPct then
      local X0 = game.mods and game.mods.exports and game.mods.exports.woob_os
      if not audit and X0 and X0._test then audit = dofile("mods/woob_os/tests/drivers/textaudit.lua")(U, X0) end
      if audit then
        local fresh = audit(textPct)
        for _, line in ipairs(fresh) do log("TEXT " .. name .. ": " .. line) end
      end
    end
    log("shot", name, U.shot(game, dir .. "/" .. name .. ".png") and "ok" or "MISSING")
  end
  local GAME_ID = os.getenv("POKEPORT_GAME") or "firered"
  local fails = 0
  local function check(ok, what) if not ok then fails = fails + 1 end; log((ok and "ok   " or "FAIL ") .. what) end
  if not waitFor(function() return game.phase == "boot" and game.boot end, 900) then log("FAIL boot"); return end
  game:_handleBootAction({ action = "new_game", name = "WOS", gender = 0 })
  U.wait(90)
  local Runtime = require("src.core.game3.runtime")
  local Map = require("src.core.game3.map")
  local Player = require("src.core.game3.player")
  local Warp = require("src.core.game3.warp")
  local Field = require("src.core.game3.field")
  local Stack = require("src.ui.game3.stack")
  local Profile = require("src.core.game3.profile")
  local Collision = require("src.core.game3.collision")
  local I = require("src.core.game3.scripting.interaction_scripts")
  local PcMenu = require("src.ui.game3.pc_menu")
  local s0 = Runtime.getSession()
  s0.money = 12345
  local X = game.mods.exports.woob_os
  -- (an update's notice stays out of the way)
  if X and X._test and X._test.env.notice then X._test.env.notice.WAIT = math.huge end
  -- (Meowth's tour of the Casino: kept from playing here, and from marking the player's own Settings)
  if X and X._test and X._test.env then
    X._test.env.casinoTourSeen = function() return true end
    X._test.env.casinoTourMark = function() end
    X._test.env.casinoGifts = false   -- (nor Meowth's chips into the player's own save)
  end
  local D = X and X._test and X._test.desktop
  if not D then log("FAIL woob_os has no _test.desktop"); return end
  local Sh = X._test.shell
  local gid = Sh.gameId()
  local family = (gid == "firered" or gid == "leafgreen") and "frlg" or "rse"

  -- the Pokémon Center, in front of its PC
  local prefix = Profile.forSession(s0).map.enginePrefix
  local center = prefix .. CENTER[family]
  Warp.request(nil, game, center, 7, 8, "up", {})
  check(waitFor(function() return Map.current == center and not Warp.isBusy() end, 1200), "warped to " .. center)
  U.wait(30)
  local pcKey = I.scriptFor(0x83, "up", true)
  local px, py
  for y = 0, 20 do
    for x = 0, 30 do
      if not px and I.scriptFor(Collision.behavior(x, y), "up", true) == pcKey and pcKey then px, py = x, y end
    end
  end
  check(px ~= nil, "the PC's tile (" .. tostring(px) .. "," .. tostring(py) .. ")")
  if not px then return end
  local function toPc()
    Warp.request(nil, game, center, px, py + 1, "up", {})
    waitFor(function() return Map.current == center and not Warp.isBusy() end, 600)
    U.wait(20)
  end
  local Message = require("src.ui.game3.message")
  -- one A: no "booted up the PC" / "Which PC should be accessed?" on the way (no box, no more A)
  local function pcOn()
    toPc()
    U.tap(game, "a")
    local boxed = false
    local open = waitFor(function()
      if Message.isOpen() then boxed = true end
      return D.isOpen()
    end, 240)
    check(not boxed, "no text box before the desktop")
    return open
  end
  check(pcOn(), "A on the PC: the desktop")
  -- (black to 0.25, the bar full by about 1.05, the reveal from 1.35)
  for i, at in ipairs({ 0.15, 0.6, 1.25, 1.55 }) do
    waitFor(function() return D.state() and (love.timer.getTime() - D.state().t0) >= at end, 240)
    shot("d0" .. i .. "_boot")
  end
  check(waitFor(function() return not D.booting() end, 240), "the boot runs out")
  U.wait(40)
  shot("d1_desktop")
  local st = D.state()
  check(Stack.has("woob_os") and Field.isLocked and Field.isLocked(), "on the UI stack, the field held")

  -- the draw's garbage, measured around each call (warmed up first: LuaJIT compiling the new
  -- paths' traces lands on the heap once)
  U.wait(180)
  local draw, drawKb, draws = D.draw, 0, 0
  D.draw = function(...)
    local was = collectgarbage("isrunning")
    collectgarbage("stop")
    local kb0 = collectgarbage("count")
    draw(...)
    drawKb, draws = drawKb + (collectgarbage("count") - kb0), draws + 1
    if was then collectgarbage("restart") end
  end
  U.wait(120)
  D.draw = draw
  local perFrame = drawKb / math.max(1, draws)
  log(("  the desktop's draw: %.3f KB per frame over %d frames"):format(perFrame, draws))
  check(perFrame < 0.5, "the draw makes next to no garbage")

  -- Boxes (the dock's first): our own window, over a party and boxes lent for the run (the
  -- session's own put back after; nothing is saved)
  check(st.dock[1] and st.dock[1].id == "storage", "Boxes in the dock")
  local Storage, Bag = require("src.core.game3.storage"), require("src.core.game3.bag")
  local Party = require("src.core.game3.party")
  local Bx = X._test.bx
  local stor = Storage.ensure(s0)
  local party0, box0, cur0 = s0.party, {}, stor.currentBox
  for b = 1, 3 do
    box0[b] = stor.boxes[b].mons
    stor.boxes[b].mons = {}
  end
  -- (made in a session of their own: the player's Pokédex untouched)
  local function lend(list)
    local out = {}
    for _, sp in ipairs(list) do
      local tmp = { party = {} }
      local ok, _, m = Party.giveMon(tmp, sp, 18 + #out)
      if ok and m then out[#out + 1] = m end
    end
    return out
  end
  s0.party = lend({ 1, 4, 7 })
  local lent = lend({ 25, 133, 152, 155, 158, 175 })
  for i, slot in ipairs({ 1, 2, 7, 8, 14, 20 }) do stor.boxes[1].mons[slot] = lent[i] end
  -- (one shiny: the sparkle on its icon in the grid)
  if lent[4] then lent[4].isShiny = true end
  stor.currentBox = 1
  -- (Down past the home screen's rows)
  for _ = 1, 4 do
    if st.focus == "dock" then break end
    U.tap(game, "down"); U.wait(4)
  end
  check(st.focus == "dock", "Down: the dock")
  U.tap(game, "a")
  -- (the zoom runs on the clock; the driver's frames run faster than it)
  check(waitFor(function() return D.window() ~= nil end, 600), "A on Boxes: its window, in the desktop")
  local BW = D.window()
  local bst = BW and BW.state
  check(BW and BW.title == "Boxes", "the Boxes window")
  if bst then
    -- (the preview's Dynamax row: WoobleDex's, when it's on, else a stand-in; the lent Pikachu
    -- Dynamax Level 6 with the G-Max Factor)
    local realDx = Bx.dynamax and Bx.dynamax()
    local dynamax0 = Bx.dynamax
    if realDx and realDx.setLevel then
      realDx.setLevel(lent[1], 6); realDx.setFactor(lent[1], true)
    else
      local Dx = { canDynamax = function() return true end, level = function(m) return m == lent[1] and 6 or 0 end,
                   canGigantamax = function(m) return m == lent[1] end }
      Bx.dynamax = function() return Dx end
    end
    log("  Dynamax from " .. (realDx and "WoobleDex" or "a stand-in"))
    -- the pad's Poké Ball: dropped on, unlit until a Pokémon is carried
    check(waitFor(function() return D.ballState() == "drop" or D.ballState() == "on" end, 600), "the Poké Ball drops onto the pad")
    if D.ballState() == "drop" then shot("d2_ball_drop") end
    check(waitFor(function() return D.ballState() == "on" end, 600), "it lands")
    U.wait(20)
    check(select(2, D.ballState()) == nil, "the ball rests unlit")
    Bx.forget(lent[1])
    bst.area, bst.bi = "box", 1
    U.wait(10)
    local pv = Bx.info(lent[1], X._test.env.T)
    check(pv and pv.dmax == 6 and pv.gmax == true, "the preview: Dynamax Level 6, the G-Max Factor")
    shot("d2_boxes")
    Bx.dynamax = dynamax0
    -- (the shiny: its sparkle on the icon and in the preview)
    bst.area, bst.bi = "box", 8
    U.wait(4)
    check(Bx.shiny(Bx.boxMons(s0, 1)[8]) == true, "a shiny: the sparkle on its icon")
    shot("d2_boxes_shiny")
    bst.area, bst.bi = "box", 1
    U.wait(2)
    -- Swap: carry one two along
    U.tap(game, "select"); U.wait(4)
    check(bst.mode == BW.SWAP, "SELECT: Swap")
    bst.area, bst.bi = "box", 1
    U.tap(game, "a"); U.wait(4)
    check(bst.held ~= nil, "A picks it up")
    U.tap(game, "right"); U.wait(4)
    U.tap(game, "right"); U.wait(8)
    shot("d2b_boxes_carry")
    U.tap(game, "a"); U.wait(4)
    check(stor.boxes[1].mons[3] == lent[1], "A puts it down two along")
    -- Swap onto another: they trade places, and back
    do
      local k
      for i = 1, 30 do if i ~= 3 and stor.boxes[1].mons[i] then k = i; break end end
      local other = k and stor.boxes[1].mons[k]
      for round = 1, 2 do
        bst.area, bst.bi = "box", round == 1 and 3 or k
        U.tap(game, "a"); U.wait(4)
        bst.bi = round == 1 and k or 3
        U.tap(game, "a"); U.wait(4)
        if round == 1 then
          check(bst.held == nil and stor.boxes[1].mons[k] == lent[1] and stor.boxes[1].mons[3] == other,
            "Swap onto another: they trade places")
        end
      end
      check(stor.boxes[1].mons[3] == lent[1] and stor.boxes[1].mons[k] == other, "and back")
    end
    -- a party Pokémon into the box and back: a Poké Ball across the pad
    bst.area, bst.pi = "party", 3
    U.tap(game, "a"); U.wait(4)
    check(waitFor(function() return select(2, D.ballState()) == "moving" end, 120), "carrying: the ball glows red")
    U.wait(15)
    shot("d2_ball_glow")
    bst.area, bst.bi = "box", 30
    U.tap(game, "a"); U.wait(2)
    check(#s0.party == 2 and stor.boxes[1].mons[30] ~= nil, "deposit: party to box")
    check(waitFor(function() return select(2, D.ballState()) == "moved" end, 120) and D.padState() == 0,
      "put down: the ball flashes green, nothing crosses the pad")
    shot("d2c_pad_ball")
    U.tap(game, "a"); U.wait(4)
    bst.area, bst.pi = "party", 3
    U.tap(game, "a"); U.wait(4)
    check(#s0.party == 3 and stor.boxes[1].mons[30] == nil, "withdraw: back to the party")
    -- Drag: hold A over a rectangle, let go, carry the group to box 2
    U.tap(game, "select"); U.wait(4)
    check(bst.mode == BW.DRAG, "SELECT: Drag")
    bst.area, bst.bi = "box", 2
    table.insert(game.input.pressQueue, "a")
    game.input.state.a = true
    U.wait(3)
    U.tap(game, "right"); U.wait(3)
    U.tap(game, "down"); U.wait(6)
    check(bst.rect ~= nil, "held A: a rectangle")
    shot("d2d_boxes_rect")
    game.input.state.a = false
    U.wait(4)
    check(bst.held and bst.held.n == 3, "let go: three in the hand (" .. tostring(bst.held and bst.held.n) .. ")")
    U.tap(game, "r"); U.wait(4)
    check(bst.box == 2, "R: box 2, carrying them (the game's help stays shut)")
    bst.area, bst.bi = "box", 1
    U.wait(6)
    shot("d2e_boxes_group")
    U.tap(game, "a"); U.wait(4)
    check(bst.held == nil and Bx.count(s0, 2) == 3, "A: down in box 2, together")
    -- Select: a Pokémon's options, the box menu, the wallpapers
    U.tap(game, "select"); U.wait(4)
    check(bst.mode == BW.SELECT, "SELECT: round to Select")
    U.tap(game, "a"); U.wait(6)
    check(bst.sheet and bst.sheet.kind == "actions", "A: its options")
    shot("d2f_actions")
    U.tap(game, "b"); U.wait(4)
    U.tap(game, "start"); U.wait(6)
    check(bst.sheet and bst.sheet.kind == "box", "START: the box menu")
    shot("d2g_boxmenu")
    U.tap(game, "down"); U.wait(2)
    U.tap(game, "down"); U.wait(2)
    U.tap(game, "a"); U.wait(6)
    check(bst.sheet and bst.sheet.kind == "wall", "Wallpaper: the game's wallpapers")
    shot("d2h_wallpaper")
    U.tap(game, "b"); U.wait(4)
    -- WoobleDex's Bigger PC (on unless its option is off): every box, R round from 40 to 1
    do
      local Bx = X._test.bx
      local St = require("src.core.game3.storage")
      log(("  the PC's boxes: %d (the engine's TOTAL_BOXES_COUNT %s)"):format(Bx.BOXES, tostring(St.TOTAL_BOXES_COUNT)))
      check(Bx.BOXES == (tonumber(St.TOTAL_BOXES_COUNT) or 14), "Boxes has every box the PC has")
      if Bx.BOXES > 14 then
        local box0 = bst.box
        bst.box = Bx.BOXES - 1
        Bx.setCurrent(s0, bst.box)
        U.tap(game, "r"); U.wait(10)
        check(bst.box == Bx.BOXES, "R to the last box (" .. tostring(bst.box) .. ")")
        shot("d2h2_box_last")
        U.tap(game, "r"); U.wait(6)
        check(bst.box == 1, "then round to box 1")
        bst.box = box0
        Bx.setCurrent(s0, box0)
        U.wait(4)
      end
    end
    -- the window's draw garbage
    local drawB, kbB, nB = D.draw, 0, 0
    D.draw = function(...)
      local was = collectgarbage("isrunning")
      collectgarbage("stop")
      local kb0 = collectgarbage("count")
      drawB(...)
      kbB, nB = kbB + (collectgarbage("count") - kb0), nB + 1
      if was then collectgarbage("restart") end
    end
    U.wait(120)
    D.draw = drawB
    log(("  the Boxes window's draw: %.3f KB per frame over %d frames"):format(kbB / math.max(1, nB), nB))
    check(kbB / math.max(1, nB) < 0.5, "the Boxes window makes next to no garbage")
    -- Summary: our own page in the window (Info, Stats, Moves), then back to the box as it was; Galar
    -- Rising stood in for (its Dynamax row, the G-Max Factor) so the wide page's left column is seen full
    local galar0, dynamaxS0 = Bx.galar, Bx.dynamax
    local DxS = { canDynamax = function() return true end, level = function() return 7 end,
                  canGigantamax = function() return true end }
    Bx.galar = function() return true end
    Bx.dynamax = function() return DxS end
    local function forgetBox()
      local ms = Bx.boxMons(s0, bst.box)
      for i = 1, 30 do if ms[i] then Bx.forget(ms[i]) end end
    end
    forgetBox()
    U.tap(game, "a"); U.wait(6)
    U.tap(game, "down"); U.wait(2)
    U.tap(game, "a"); U.wait(40)
    local S = bst.sum
    check(S ~= nil and S.rec ~= nil and D.window() == BW, "Summary: our own page, in the window")
    shot("d2i_summary")
    U.tap(game, "r"); U.wait(40)
    check(S and S.tab == 2, "R: Stats")
    shot("d2i2_summary_stats")
    U.tap(game, "r"); U.wait(20)
    U.tap(game, "a"); U.wait(30)
    check(S and S.tab == 3 and S.move == 1, "Moves, A: the first move's card")
    shot("d2i3_summary_moves")
    do
      local drawS, kbS, nS = D.draw, 0, 0
      D.draw = function(...)
        local was = collectgarbage("isrunning")
        collectgarbage("stop")
        local kb0 = collectgarbage("count")
        drawS(...)
        kbS, nS = kbS + (collectgarbage("count") - kb0), nS + 1
        if was then collectgarbage("restart") end
      end
      U.wait(120)
      D.draw = drawS
      log(("  the summary's draw: %.3f KB per frame over %d frames"):format(kbS / math.max(1, nS), nS))
      check(kbS / math.max(1, nS) < 0.5, "the summary makes next to no garbage")
    end
    U.tap(game, "b"); U.wait(4)
    U.tap(game, "b"); U.wait(10)
    Bx.galar, Bx.dynamax = galar0, dynamaxS0
    forgetBox()
    local BW2 = D.window()
    check(bst.sum == nil and BW2 == BW and BW2.state.box == 2 and BW2.state.mode == BW.SELECT,
      "B, B: back to the box, box 2, Select")
    U.wait(10)
    shot("d2j_boxes_back")
    check(D.ballState() == "on", "the Poké Ball still on the pad after the Summary")
    U.tap(game, "b")
    check(waitFor(function() return D.ballState() == "done" end, 600), "closed: the button flashes green")
    shot("d2k_ball_green")
    check(waitFor(function() return D.ballState() == "lift" end, 600), "then the ball lifts off")
    shot("d2l_ball_lift")
    check(waitFor(function() return D.ballState() == "off" end, 600), "and it's gone")
    waitFor(function() return D.window() == nil and D.state() and D.state().zoom == nil end, 600)
  end
  -- (the session's own party and boxes back)
  s0.party = party0
  for b = 1, 3 do stor.boxes[b].mons = box0[b] end
  stor.currentBox = cur0
  st = D.state()

  -- Items: our own window; the PC's Potion to the Bag and back
  local Storage, Bag = require("src.core.game3.storage"), require("src.core.game3.bag")
  local pcItems = Storage.ensure(s0).items
  local potion = pcItems[1] and pcItems[1].id
  local pcQty0, bagQty0 = pcItems[1] and pcItems[1].qty or 0, potion and Bag.get(s0.bag, potion) or 0
  st.focus, st.dockCursor = "dock", 2
  U.tap(game, "a")
  waitFor(function() return D.window() ~= nil end, 600)
  U.wait(10)
  local IW = D.window()
  check(IW and IW.title == "Items", "Items: its window, in the desktop")
  check(waitFor(function() return select(4, D.padState()) > 0.99 end, 600), "the shelf's pad lights up")
  shot("d4_items")
  -- the Bag's own sort menu (START with the Bag in focus), closed again
  if IW then
    local focus0 = IW.state.focus
    IW.state.focus = "bag"
    U.tap(game, "start"); U.wait(6)
    check(IW.state.menu and IW.state.menu.pane == "bag", "START on the Bag: its sort menu")
    shot("d4s_items_bag_sort")
    U.tap(game, "b"); U.wait(4)
    IW.state.focus = focus0
  end
  -- items other mods add (WoobDex's Exp. Candy, Dynamax Candy, Max Mushrooms): their own pictures,
  -- lent to the PC for a shot, then taken back
  do
    local items0 = {}
    for i, e in ipairs(pcItems) do items0[i] = e end
    for _, id in ipairs({ 950, 955, 956 }) do pcItems[#pcItems + 1] = { id = id, qty = 3 } end
    IW.refresh()
    IW.state.focus = "pc"
    U.wait(10)
    shot("d4m_mod_items")
    local Env0 = X._test.env
    local okMod = love.graphics.newCanvas ~= nil
    for _, id in ipairs({ 950, 955, 956 }) do
      local got = false
      local G = love.graphics
      G.push("all")
      local okC, canvas = pcall(G.newCanvas, 24, 24)
      if okC and canvas then
        G.setCanvas(canvas)
        G.origin()
        G.clear(0, 0, 0, 0)
        -- (drawn as the window draws it, in the kit's units: the canvas's 24 px at its corner)
        local K = Env0.K
        pcall(Env0.itemIcon, id, -K.ox / K.sc, -K.oy / K.sc, 24 / K.sc, 1)
        G.setCanvas()
        local data = canvas:newImageData()
        for py = 0, 23 do for px = 0, 23 do if select(4, data:getPixel(px, py)) > 0 then got = true end end end
      end
      G.pop()
      log(("  item %d: %s"):format(id, got and "a picture" or "none"))
      okMod = okMod and got
    end
    check(okMod, "WoobDex's items have their pictures (950, 955, 956)")
    for i = #pcItems, 1, -1 do pcItems[i] = nil end
    for i, e in ipairs(items0) do pcItems[i] = e end
    IW.refresh()
    U.wait(4)
  end
  -- the pad: the Poké Ball resting on it while there's a party (a party lent for the shot, then put back)
  do
    local party0 = s0.party
    s0.party = { { species = 1 }, { species = 4 }, { species = 7 } }
    check(waitFor(function() return D.state().balls == 3 end, 1200) and D.ballState() == "off",
      "Items holds no Pokémon: no Poké Ball on the pad")
    s0.party = party0
  end
  -- (the pad's effects run on the wall clock: wait for their moments)
  local function padAt(dir, at)
    return waitFor(function()
      local n, d = D.padState()
      return n > 0 and d == dir and love.timer.getTime() - D.state().padQ[1].t0 >= at
    end, 1200)
  end
  if IW and potion then
    U.tap(game, "a"); U.wait(4)
    if IW.state.step then U.tap(game, "a"); U.wait(4) end
    check(Bag.get(s0.bag, potion) == bagQty0 + pcQty0, "the PC's first item to the Bag")
    check(padAt("in", 0.3), "it digitizes in on the pad")
    shot("d4p1_pad_in")
    padAt("in", 0.65)
    shot("d4p2_pad_hold")
    shot("d4b_items_moved")
    U.tap(game, "left"); U.wait(4)
    for i, row in ipairs(IW.state.bag.rows) do if row.id == potion then IW.state.bag.cursor = i end end
    U.tap(game, "select"); U.wait(4)
    check(Bag.get(s0.bag, potion) == 0 and Storage.ensure(s0).items[1].qty == pcQty0 + bagQty0,
      "SELECT: the whole stack back to the PC")
    check(padAt("out", 0.15), "then it drops onto the pad")
    shot("d4p3_pad_drop")
    padAt("out", 0.5)
    shot("d4p4_pad_out")
    check(waitFor(function() return D.padState() == 0 end, 1200), "and digitizes away")
    -- an item crossing, its draw garbage (warm: it just played)
    D.padTransfer(potion, "out")
    local drawP, kbP, nP = D.draw, 0, 0
    D.draw = function(...)
      local was = collectgarbage("isrunning")
      collectgarbage("stop")
      local kb0 = collectgarbage("count")
      drawP(...)
      kbP, nP = kbP + (collectgarbage("count") - kb0), nP + 1
      if was then collectgarbage("restart") end
    end
    waitFor(function() return D.padState() == 0 end, 1200)
    D.draw = drawP
    log(("  an item crossing the pad: %.3f KB per frame over %d frames"):format(kbP / math.max(1, nP), nP))
    check(kbP / math.max(1, nP) < 0.5, "an item crossing the pad makes next to no garbage")
  end
  -- the window's draw garbage (warmed up first: LuaJIT compiling new paths lands on the heap once)
  U.wait(120)
  local drawW, kbW, nW = D.draw, 0, 0
  D.draw = function(...)
    local was = collectgarbage("isrunning")
    collectgarbage("stop")
    local kb0 = collectgarbage("count")
    drawW(...)
    kbW, nW = kbW + (collectgarbage("count") - kb0), nW + 1
    if was then collectgarbage("restart") end
  end
  U.wait(120)
  D.draw = drawW
  log(("  the Items window's draw: %.3f KB per frame over %d frames"):format(kbW / math.max(1, nW), nW))
  check(kbW / math.max(1, nW) < 0.5, "the Items window makes next to no garbage")
  U.tap(game, "b")
  waitFor(function() return D.window() == nil and D.state() and D.state().zoom == nil end, 600)
  check(D.window() == nil and D.isOpen(), "B: the desktop again")

  -- Mail: a letter in the PC's mailbox, read, then to the Bag
  local Mail = require("src.core.game3.mail")
  local rec = Mail.pool(s0)[7]
  Mail.clear(rec)
  rec.itemId, rec.playerName, rec.species = 121, "MOM", 25
  rec.words[1], rec.words[2], rec.words[4] = 0x200, 0x201, 0x400
  st.focus, st.dockCursor = "dock", 3
  U.tap(game, "a")
  waitFor(function() return D.window() ~= nil end, 600)
  U.wait(10)
  local MW = D.window()
  check(MW and MW.title == "Mail" and #MW.state.inbox == 1, "Mail: its inbox, the letter in it")
  U.tap(game, "a"); U.wait(10)
  shot("d4c_mail")
  local mailBag0 = Bag.get(s0.bag, 121)
  U.tap(game, "a"); U.wait(4)
  shot("d4d_mail_sheet")
  U.tap(game, "left"); U.wait(2)
  U.tap(game, "a"); U.wait(10)
  check(Bag.get(s0.bag, 121) == mailBag0 + 1 and Mail.isEmpty(rec), "Move to Bag: the stationery back, the message gone")
  U.tap(game, "b")
  waitFor(function() return D.window() == nil and D.state() and D.state().zoom == nil end, 600)
  check(D.window() == nil and D.isOpen(), "B: the desktop again")
  U.wait(10)
  shot("d4e_dock_focus")
  st = D.state()

  -- Mart: no badges yet (a Great Ball locked), then all eight lent; three Great Balls onto the pad,
  -- one sold back off it; the Bag and the money put back after
  for i, app in ipairs(st.grid) do if app.id == "mart" then st.focus, st.cursor = "grid", i end end
  U.tap(game, "a")
  waitFor(function() return D.window() ~= nil end, 600)
  U.wait(10)
  local TW = D.window()
  check(TW and TW.title == "Mart", "Mart: its window")
  if TW then
    local ts = TW.state
    local money0, great0 = s0.money, Bag.get(s0.bag, 3)
    local great = TW.state.rows[2] and TW.state.rows[2].price or 0
    check(ts.badges == 0 and great > 0, "a new game: no badges (" .. tostring(ts.badges) .. "), a Great Ball's price " .. great)
    shot("d11_mart")
    U.tap(game, "down"); U.wait(2)
    U.tap(game, "a"); U.wait(6)
    check(ts.focus == "list" and ts.toast and ts.toast.bad, "a Great Ball with no badges: locked")
    shot("d11b_mart_locked")
    ts.badges = 8
    U.tap(game, "a"); U.wait(2)
    U.tap(game, "right"); U.wait(2)
    U.tap(game, "right"); U.wait(2)
    check(ts.focus == "step" and ts.qty == 3, "how many: three (" .. tostring(ts.qty) .. ")")
    shot("d11c_mart_step")
    U.tap(game, "a"); U.wait(2)
    check(Bag.get(s0.bag, 3) == great0 + 3 and s0.money == money0 - 3 * great, "three Great Balls bought")
    check(padAt("in", 0.3), "they appear on the pad")
    shot("d11d_mart_pad")
    U.tap(game, "start"); U.wait(4)
    for i, p in ipairs(ts.pockets) do if p.id == "POKE_BALLS" then ts.sellTab = i end end
    TW.refresh()
    for i, r in ipairs(ts.rows) do if r.id == 3 then ts.cursor = i end end
    TW.refresh()
    U.wait(4)
    shot("d11e_mart_sell")
    U.tap(game, "a"); U.wait(2)
    U.tap(game, "a"); U.wait(2)
    check(Bag.get(s0.bag, 3) == great0 + 2 and s0.money == money0 - 3 * great + math.floor(great / 2),
      "one sold back for half its price")
    check(padAt("out", 0.15), "it leaves off the pad")
    shot("d11f_mart_out")
    waitFor(function() return D.padState() == 0 end, 1200)
    -- the window's draw garbage (warmed up first: LuaJIT compiling new paths lands on the heap once)
    U.wait(120)
    local drawM, kbM, nM = D.draw, 0, 0
    D.draw = function(...)
      local was = collectgarbage("isrunning")
      collectgarbage("stop")
      local kb0 = collectgarbage("count")
      drawM(...)
      kbM, nM = kbM + (collectgarbage("count") - kb0), nM + 1
      if was then collectgarbage("restart") end
    end
    U.wait(120)
    D.draw = drawM
    log(("  the Mart window's draw: %.3f KB per frame over %d frames"):format(kbM / math.max(1, nM), nM))
    check(kbM / math.max(1, nM) < 0.5, "the Mart window makes next to no garbage")
    local extra = Bag.get(s0.bag, 3) - great0
    if extra > 0 then Bag.remove(s0.bag, 3, extra) end
    s0.money = money0
    U.tap(game, "b")
    waitFor(function() return D.window() == nil and D.state() and D.state().zoom == nil end, 600)
    check(D.window() == nil and D.isOpen(), "B: the desktop again")
  end
  st = D.state()

  -- R-Bay: the market; a bid nobody beats (lent money), its end (the model's clock moved past it):
  -- the Pokémon arrives, a Poké Ball onto the pad; everything put back after
  local Au = X._test.auction
  for i, app in ipairs(st.grid) do if app.id == "auction" then st.focus, st.cursor = "grid", i end end
  U.tap(game, "a")
  waitFor(function() return D.window() ~= nil end, 600)
  U.wait(10)
  local RW = D.window()
  check(RW and RW.title == "R-Bay" and #RW.state.rows == 12, "R-Bay: its window, twelve auctions")
  if RW then
    local rs = RW.state
    shot("d12_rbay")
    for i, L in ipairs(rs.rows) do
      if L.tier == "legendary" or L.tier == "mythical" or L.tier == "prized" then rs.cursor, rs.key = i, L.key end
    end
    U.wait(4)
    shot("d12b_rbay_pick")
    local money0, party0 = s0.money, #(s0.party or {})
    s0.money = 999999
    U.tap(game, "a"); U.wait(2)
    U.tap(game, "right"); U.wait(2)
    shot("d12c_rbay_step")
    U.tap(game, "select"); U.wait(2)
    local L = rs.rows[rs.cursor]
    U.tap(game, "a"); U.wait(6)
    check(L.mine ~= nil and L.leader == 0, "a bid nobody beats: in the lead")
    shot("d12d_rbay_bid")
    U.tap(game, "r"); U.wait(6)
    check(rs.tab == "mine" and rs.mineN >= 1, "My Bids: the bid")
    shot("d12e_rbay_mine")
    -- the window's draw garbage, on My Bids, then Browse (each warmed up first: LuaJIT compiling
    -- the new paths' traces lands on the heap once)
    local drawA, kbA, nA, on = D.draw, 0, 0, false
    D.draw = function(...)
      if not on then return drawA(...) end
      local was = collectgarbage("isrunning")
      collectgarbage("stop")
      local kb0 = collectgarbage("count")
      drawA(...)
      kbA, nA = kbA + (collectgarbage("count") - kb0), nA + 1
      if was then collectgarbage("restart") end
    end
    U.wait(120)
    on = true
    U.wait(90)
    on = false
    local kbMine, nMine = kbA, nA
    U.tap(game, "l")
    U.wait(120)
    on = true
    U.wait(90)
    D.draw = drawA
    log(("  the R-Bay window's draw: %.3f KB per frame over %d frames (My Bids %.3f, Browse %.3f)"):format(
      kbA / math.max(1, nA), nA, kbMine / math.max(1, nMine), (kbA - kbMine) / math.max(1, nA - nMine)))
    check(kbA / math.max(1, nA) < 0.5, "the R-Bay window makes next to no garbage")
    -- its end
    local now0 = Au.now
    Au.now = function() return L.finish + 1 end
    check(waitFor(function() return #Au.results() > 0 end, 300), "it ends: settled on the desktop's tick")
    local res = Au.results()[1]
    check(res and res.won and res.sp == L.sp, "won: " .. tostring(res and res.name))
    check(#(s0.party or {}) == party0 + 1 and s0.party[#s0.party].ivs.hp == L.ivs.hp, "it joins the party, with its IVs")
    check(waitFor(function() local n, _, _, _, kind = D.padState(); return n > 0 and kind == "ball" end, 120),
      "a Poké Ball onto the pad")
    U.wait(20)
    shot("d12f_rbay_won")
    U.tap(game, "r"); U.wait(6)
    shot("d12g_rbay_result")
    -- A on it: the recap (the auction over, the winning bid, the winner, the last bids)
    U.tap(game, "a"); U.wait(30)
    check(rs.recap ~= nil and rs.recap.won and rs.recap.winner == 0 and rs.recap.histN > 0, "A: the auction's recap")
    shot("d12h_rbay_recap")
    U.tap(game, "b"); U.wait(4)
    check(rs.recap == nil and D.window() ~= nil, "B: back to My Bids")
    -- put back: the party, the money, the save's R-Bay data, the clock
    if #s0.party == party0 + 1 then s0.party[#s0.party] = nil end
    s0.money = money0
    if Au.store then Au.store:set("auction", nil) end
    Au.now = now0
    U.tap(game, "b")
    waitFor(function() return D.window() == nil and D.state() and D.state().zoom == nil end, 600)
    check(D.window() == nil and D.isOpen(), "B: the desktop again")
  end
  st = D.state()

  -- Slots: a spin told to land on the jackpot (lent money), the pay table, a prize redeemed with lent
  -- tickets onto the pad; everything put back after
  local Sl = X._test.slots
  for i, app in ipairs(st.grid) do if app.id == "slots" then st.focus, st.cursor = "grid", i end end
  U.tap(game, "a")
  waitFor(function() return D.window() ~= nil end, 600)
  U.wait(10)
  local SW = D.window()
  -- (the app is the Casino: its lobby first, Rocket Slots the first game there)
  check(SW and SW.title == "R//OCKET.EXE", "R//OCKET.EXE: its lobby")
  if SW then
    U.wait(40)
    shot("d13_casino")
    U.tap(game, "a"); U.wait(20)
    check(SW.state.id == "slots", "Rocket Slots opens from the lobby")
    SW = SW.state.sub
  end
  check(SW and SW.title == "Volt Switch Slots", "Volt Switch Slots: its window")
  if SW then
    local ss = SW.state
    local money0, rng0 = s0.money, Sl.rng
    local tickets0 = Sl.tickets()
    s0.money = 20000
    shot("d13_slots")
    local queue = {}
    local function at(r, sym) for i, v in ipairs(Sl.REELS[r]) do if v == sym then return i end end end
    Sl.rng = function() return table.remove(queue, 1) or 1 end
    local R5 = Sl.ROCKET
    queue = { at(1, Sl.BONUS), at(2, Sl.BONUS), at(3, 1), at(4, 2), at(5, 3) }
    local cost = Sl.BETS[ss.bet] * Sl.LINE_SETS[ss.lines]
    U.tap(game, "a"); U.wait(2)
    check(ss.spinning and s0.money == 20000 - cost, "A: spinning, the bet taken")
    U.wait(20)
    shot("d13b_slots_spin")
    check(waitFor(function() return ss.teaseFrom and ss.stopped[2] and not ss.stopped[3] end, 600), "two Bonus: the next reels held back")
    U.wait(20)
    shot("d13b2_slots_tease")
    check(waitFor(function() return not ss.spinning end, 900), "the reels stop")
    U.wait(30)
    -- the jackpot
    queue = { at(1, R5), at(2, R5), at(3, R5), at(4, R5), at(5, R5) }
    local before = s0.money
    U.tap(game, "a"); U.wait(2)
    check(waitFor(function() return not ss.spinning end, 900), "the reels stop")
    U.wait(40)
    check(ss.win and ss.win.jackpot and Sl.result.jackpot, "the jackpot, paid")
    shot("d13c_slots_jackpot")
    U.wait(90)
    shot("d13c2_slots_jackpot_coins")
    U.tap(game, "start"); U.wait(6)
    check(ss.table, "START: the pay table")
    shot("d13d_slots_table")
    U.tap(game, "b"); U.wait(4)
    local nowS = function() return love.timer.getTime() end
    waitFor(function() return nowS() - ss.win.t > ss.win.tier.count + 2.2 end, 3000)
    -- twenty lines
    U.tap(game, "up"); U.wait(3)
    U.tap(game, "up"); U.wait(12)
    check(Sl.LINE_SETS[ss.lines] == 20, "Up, Up: twenty lines")
    shot("d13d2_slots_twenty_lines")
    -- a small win on a line with a wild
    queue = { at(1, 1), at(2, Sl.WILD), at(3, 1), at(4, 2), at(5, 3) }
    U.tap(game, "a"); U.wait(2)
    check(waitFor(function() return not ss.spinning end, 900), "the reels stop")
    U.wait(30)
    check(Sl.result.won[1] > 0 and ss.win ~= nil, "a wild makes a line")
    shot("d13d3_slots_wild")
    U.wait(100)
    shot("d13d4_slots_wild_line")
    -- free spins
    waitFor(function() return nowS() - ss.win.t > ss.win.tier.count + 1 end, 3000)
    queue = { at(1, Sl.BONUS), at(2, Sl.BONUS), at(3, Sl.BONUS), at(4, 1), at(5, 2) }
    U.tap(game, "a"); U.wait(2)
    check(waitFor(function() return not ss.spinning end, 900), "the reels stop")
    check(Sl.freeState() and Sl.freeState().left == 10, "three Bonus: ten free spins")
    check(waitFor(function() return ss.intro and nowS() >= ss.intro.t + 0.6 end, 1200), "their card")
    shot("d13g_slots_free_card")
    check(waitFor(function() return ss.spinning and Sl.result.free end, 1800), "the first one starts by itself")
    U.wait(30)
    shot("d13h_slots_free_spin")
    Sl.freeState().left = 1
    check(waitFor(function() return Sl.freeState() == nil and ss.outro and nowS() >= ss.outro.t + 0.6 end, 3000), "the last one: the total")
    shot("d13i_slots_free_total")
    waitFor(function() return not ss.outro end, 1200)
    U.tap(game, "down"); U.wait(3)
    U.tap(game, "down"); U.wait(3)
    U.tap(game, "down"); U.wait(3)
    U.tap(game, "up"); U.wait(3)
    ss.nextAt = nil
    U.wait(150)
    -- the draw's garbage: idle, then a spin (each warmed up)
    local drawS, kbS, nS, on = D.draw, 0, 0, false
    D.draw = function(...)
      if not on then return drawS(...) end
      local was = collectgarbage("isrunning")
      collectgarbage("stop")
      local kb0 = collectgarbage("count")
      drawS(...)
      kbS, nS = kbS + (collectgarbage("count") - kb0), nS + 1
      if was then collectgarbage("restart") end
    end
    U.wait(240)
    on = true
    U.wait(60)
    queue = { 1, 2, 3, 4, 5 }
    U.tap(game, "a")
    U.wait(90)
    D.draw = drawS
    log(("  the Slots window's draw: %.3f KB per frame over %d frames"):format(kbS / math.max(1, nS), nS))
    check(kbS / math.max(1, nS) < 0.5, "the Slots window makes next to no garbage")
    waitFor(function() return not ss.spinning end, 600)
    U.tap(game, "r"); U.wait(6)
    local cw = D.window()
    check(cw and cw.state.id == "prizes", "R: the Casino's Prize Center")
    local ps = cw and cw.state.sub and cw.state.sub.state or {}
    Sl.setTickets(500)
    for i, p in ipairs(Sl.prizes()) do if p.kind == "mon" and not p.limited and not ps.picked then ps.cursor, ps.picked = i, true end end
    U.wait(60)
    shot("d13e_slots_prizes")
    local candy
    for i, p in ipairs(Sl.prizes()) do if p.kind == "item" and p.id == 68 then candy = i end end
    ps.cursor = candy or 1
    local candies0 = Bag.get(s0.bag, 68)
    U.tap(game, "a"); U.wait(4)
    check(Bag.get(s0.bag, 68) == candies0 + 1, "a Rare Candy redeemed into the Bag")
    U.wait(6)
    shot("d13f_slots_redeemed")
    check(padAt("in", 0.3), "it appears on the pad")
    -- put back
    if Bag.get(s0.bag, 68) > candies0 then Bag.remove(s0.bag, 68, Bag.get(s0.bag, 68) - candies0) end
    Sl.setTickets(tickets0)
    s0.money = money0
    Sl.rng = rng0
    -- (B: back to Rocket Slots, B to the lobby; B again closes the Casino)
    U.tap(game, "b"); U.wait(20)
    check(D.window() and D.window().state.id == "slots", "B: back to Rocket Slots")
    U.tap(game, "b"); U.wait(20)
    U.tap(game, "b")
    waitFor(function() return D.window() == nil and D.state() and D.state().zoom == nil end, 600)
    check(D.window() == nil and D.isOpen(), "B: the desktop again")
  end
  st = D.state()

  -- GTS: a party lent; a Wonder Trade told to bring a legendary (search, found, reveal), one that
  -- brings a Kadabra (the game's evolution scene, then the window again); the listings; a deposit
  -- (asking a Pidgey) answered and collected; everything put back after
  do
    local Gx, Au = X._test.gts, X._test.auction
    local Party = require("src.core.game3.party")
    local P = require("src.core.game3.pokemon")
    local party0 = s0.party
    local scratch = { party = {}, name = s0.name, trainerId = s0.trainerId, secretId = s0.secretId,
                      dex = { seen = {}, owned = {}, caught = {} } }
    Party.giveMon(scratch, P.speciesFromNational(16), 12)
    Party.giveMon(scratch, P.speciesFromNational(19), 14)
    Party.giveMon(scratch, P.speciesFromNational(21), 15)
    s0.party = scratch.party
    local gtsData0 = Gx.store and Gx.store:get("gts")
    local rng0, now0 = Gx.rng, Gx.now
    local queue = {}
    local R = love.math.random
    Gx.rng = function(n)
      local v = table.remove(queue, 1)
      if v then return math.max(1, math.min(n, v)) end
      return R(1, n)
    end
    local function poolIndex(nat)
      local sp = P.speciesFromNational(nat)
      for tier, pool in pairs(Au.pools()) do
        for i, e in ipairs(pool) do if e.sp == sp then return tier, i end end
      end
    end
    for i, app in ipairs(st.grid) do if app.id == "gts" then st.focus, st.cursor = "grid", i end end
    U.tap(game, "a")
    waitFor(function() return D.window() ~= nil end, 600)
    U.wait(10)
    local GW = D.window()
    check(GW and GW.title == "GTS", "GTS: its window")
    if GW then
      local gw = GW.state
      shot("d14_gts_wonder")
      -- (a legendary: the tier roll, then the first of that pool)
      queue = { 990, 1 }
      gw.cursor = 2
      U.tap(game, "a"); U.wait(4)
      shot("d14b_gts_confirm")
      U.tap(game, "a"); U.wait(40)
      shot("d14c_gts_search")
      check(waitFor(function() return gw.search and gw.search.found end, 600), "the search finds a trainer")
      U.wait(30)
      shot("d14d_gts_found")
      check(waitFor(function() return gw.reveal ~= nil end, 600), "the newcomer revealed")
      U.wait(30)
      shot("d14e_gts_reveal")
      check(gw.reveal and Au.tierOf(tonumber(gw.reveal.mon.species)) == "legendary" and P.isTradedMon(gw.reveal.mon, s0),
        "a legendary, from a stranger")
      U.tap(game, "a"); U.wait(10)
      -- (a Kadabra: the game's evolution scene, then this window again)
      local tier, idx = poolIndex(64)
      local base = { common = 1, uncommon = 451, rare = 751, prized = 901, legendary = 981, mythical = 996 }
      queue = { base[tier] or 451, idx }
      gw.cursor = 1
      U.tap(game, "a"); U.wait(4)
      U.tap(game, "a"); U.wait(4)
      U.tap(game, "a")
      check(waitFor(function() return gw.reveal ~= nil end, 900), "a Kadabra revealed")
      check(gw.reveal and gw.reveal.evolve ~= nil, "it's going to evolve")
      U.wait(20)
      shot("d14f_gts_kadabra")
      U.tap(game, "a")
      local Scene = require("src.ui.game3.evolution_scene")
      check(waitFor(function() return Scene.isOpen() end, 300), "the game's evolution scene")
      U.wait(120)
      shot("d14g_gts_evolving")
      waitFor(function()
        if Scene.isOpen() then U.tap(game, "a") end
        return not Scene.isOpen() and D.window() ~= nil
      end, 3000)
      GW = D.window()
      gw = GW and GW.state
      local alakazam = false
      for _, m in ipairs(s0.party) do if tonumber(m.species) == P.speciesFromNational(65) then alakazam = true end end
      check(alakazam and GW and GW.title == "GTS", "Alakazam, and the GTS again")
      U.wait(20)
      -- the listings
      U.tap(game, "start"); U.wait(30)
      check(gw.tab == "browse" and #gw.listings > 0, "the GTS listings")
      shot("d14h_gts_browse")
      -- the window's draw garbage (warmed up)
      local drawG, kbG, nG, on = D.draw, 0, 0, false
      D.draw = function(...)
        if not on then return drawG(...) end
        local was = collectgarbage("isrunning")
        collectgarbage("stop")
        local kb0 = collectgarbage("count")
        drawG(...)
        kbG, nG = kbG + (collectgarbage("count") - kb0), nG + 1
        if was then collectgarbage("restart") end
      end
      U.wait(120)
      on = true
      U.wait(120)
      D.draw = drawG
      log(("  the GTS window's draw: %.3f KB per frame over %d frames"):format(kbG / math.max(1, nG), nG))
      check(kbG / math.max(1, nG) < 0.5, "the GTS window makes next to no garbage")
      -- a deposit: one of yours for a Pidgey, any level; answered; collected
      s0.dex = s0.dex or { seen = {}, owned = {}, caught = {} }
      s0.dex.seen = s0.dex.seen or {}
      local pidgeySeen0 = s0.dex.seen[P.speciesFromNational(16)]
      s0.dex.seen[P.speciesFromNational(16)] = true
      U.tap(game, "start"); U.wait(10)
      check(gw.tab == "deposit", "My Deposit")
      shot("d14i_gts_deposit_empty")
      U.tap(game, "a"); U.wait(6)
      gw.cursor = #gw.rows
      U.tap(game, "a"); U.wait(6)
      -- (a Pidgey, seen for the run: a fair ask, always answered, nothing to evolve)
      for i, sp in ipairs(gw.species) do if sp == P.speciesFromNational(16) then gw.scursor = i end end
      U.wait(4)
      shot("d14j_gts_species")
      U.tap(game, "a"); U.wait(6)
      shot("d14k_gts_levels")
      U.tap(game, "a"); U.wait(4)
      U.tap(game, "a"); U.wait(20)
      local dep = Gx.posted()
      check(dep and dep.matchAt, "posted, a match coming")
      shot("d14l_gts_waiting")
      if dep and dep.matchAt then
        local at = dep.matchAt
        Gx.now = function() return at + 1 end
        check(waitFor(function() return Gx.waiting() == 1 end, 300), "answered on the desktop's tick")
        U.wait(30)
        shot("d14m_gts_traded")
        U.tap(game, "a")
        check(waitFor(function() return gw.reveal ~= nil end, 600), "collected: revealed")
        U.wait(20)
        U.tap(game, "a"); U.wait(6)
      end
      -- put back
      s0.dex.seen[P.speciesFromNational(16)] = pidgeySeen0
      s0.party = party0
      if Gx.store then Gx.store:set("gts", gtsData0) end
      Gx.rng, Gx.now = rng0, now0
      U.tap(game, "b")
      waitFor(function() return D.window() == nil and D.state() and D.state().zoom == nil end, 600)
      check(D.window() == nil and D.isOpen(), "B: the desktop again")
    end
    s0.party = party0
    Gx.rng, Gx.now = rng0, now0
  end
  st = D.state()

  -- Settings: French, every wallpaper (a picture the run put in wallpapers/ too), then the
  -- installation's settings file back as it was
  local XT = X._test
  local I18n, Set, Wall, Env = XT.i18n, XT.settings, XT.wall, XT.env
  -- the Hall of Fame, from records lent for a moment; Oak's PC on FireRed / LeafGreen
  do
    local PokeW = require("src.core.game3.pokemon")
    local teams0, stats0, dexFlag = s0.hallOfFameTeams, s0.gameStats
    local function rec(nat, lv)
      return { species = PokeW and PokeW.speciesFromNational(nat) or nat, level = lv, nickname = nat == 25 and PokeW.name(PokeW.speciesFromNational(nat)) or "M" .. nat, trainerId = 4242, personality = nat * 7 }
    end
    s0.hallOfFameTeams = {
      { rec(1, 40), rec(4, 41), rec(7, 42) },
      { rec(25, 70), rec(6, 71), rec(9, 72), rec(130, 73), rec(150, 74), rec(143, 75) },
    }
    s0.gameStats = { [10] = 2 }
    check(D.openApp("hall"), "the Hall of Fame opens")
    waitFor(function() return D.window() ~= nil end, 600)
    U.wait(30)
    shot("d16_hall")
    U.tap(game, "right"); U.wait(10)
    U.tap(game, "down"); U.wait(10)
    shot("d16b_hall_pick")
    U.tap(game, "l"); U.wait(10)
    shot("d16c_hall_older")
    D.closeWindow()
    waitFor(function() return D.window() == nil and st.zoom == nil end, 600)
    s0.hallOfFameTeams, s0.gameStats = teams0, stats0
    -- Ribbons in the desktop's window (Ruby / Sapphire / Emerald): a throwaway team shown for the shot
    if GAME_ID ~= "firered" and GAME_ID ~= "leafgreen" then
      local RC, PartyR = require("src.core.game3.rse.ribbons"), require("src.core.game3.party")
      local tmp = { party = {} }
      for _, nat in ipairs({ 25, 6, 9 }) do PartyR.giveMon(tmp, PokeW.speciesFromNational(nat), 40) end
      for _, k in ipairs({ "cool", "cute", "tough" }) do RC.set(tmp.party[1], k, 3) end
      RC.set(tmp.party[1], "champion", 1)
      RC.set(tmp.party[2], "beauty", 2)
      RC.set(tmp.party[3], "winning", 1)
      check(D.openApp("ribbons"), "Ribbons in a window")
      waitFor(function() return D.window() ~= nil end, 600)
      D.window().state.rows = X._test.ribbons.list(tmp)
      U.wait(30)
      shot("d18_ribbons")
      D.closeWindow()
      waitFor(function() return D.window() == nil and st.zoom == nil end, 600)
    end
    if X._test.oak and (GAME_ID == "firered" or GAME_ID == "leafgreen") then
      check(D.openApp("oak"), "Oak's PC opens")
      waitFor(function() return D.window() ~= nil end, 600)
      -- (a third caught, a third seen: only what's shown; then its count-up, on the wall clock)
      local rateMap = D.window().state.rating.map
      for i = 1, 151 do rateMap[i] = (i % 3 == 0 and 2) or (i % 3 == 1 and 1) or 0 end
      local until0 = love.timer.getTime() + 2.2
      waitFor(function() return love.timer.getTime() > until0 end, 600)
      shot("d17_oak")
      D.closeWindow()
      waitFor(function() return D.window() == nil and st.zoom == nil end, 600)
    end
  end
  -- PC Games (only when that mod is on): its screen in a window, crisp; closing pauses it
  do
    local PG = X._test.pcgames
    if PG and PG.available() then
      local Stack3 = require("src.ui.game3.stack")
      local function launch()
        for i, app in ipairs(st.grid) do if app.id == "pcgames" then st.focus, st.cursor = "grid", i end end
        U.tap(game, "a")
        waitFor(function() return D.window() ~= nil end, 600)
        U.wait(20)
      end
      launch()
      local PW = D.window()
      check(PW and PW.title == "PC Games" and PW.state.ok, "PC Games: its window")
      check(not Stack3.has("pc_solitaire"), "in the window, not on the game's stack")
      shot("d15_pcgames")
      PW.pointer("hover", 10, 10, 1)
      U.wait(3)
      shot("d15a_pcgames_close")
      U.tap(game, "down"); U.wait(4)
      U.tap(game, "a"); U.wait(40)
      shot("d15b_pcgames_snake")
      U.tap(game, "b"); U.wait(6)
      shot("d15c_pcgames_pause")
      D.closeWindow()
      waitFor(function() return D.window() == nil and st.zoom == nil end, 600)
      check(PG.open(), "closed: kept, paused")
      launch()
      U.wait(6)
      shot("d15d_pcgames_resumed")
      U.tap(game, "up"); U.wait(4)
      U.tap(game, "a"); U.wait(6)
      shot("d15e_pcgames_after_pause")
      U.tap(game, "b")
      check(waitFor(function() return D.window() == nil and st.zoom == nil end, 600), "back to its menu, B: the window closes itself")
    else
      log("  PC Games not on: skipped")
    end
  end
  local savedSettings = Set.cache and Set.cache.read and Set.cache:read("settings.lua")
  for i, app in ipairs(st.grid) do if app.id == "settings" then st.focus, st.cursor = "grid", i end end
  U.tap(game, "a")
  waitFor(function() return D.window() ~= nil end, 600)
  U.wait(10)
  local SW = D.window()
  check(SW and SW.title == "Settings", "Settings: its window")
  shot("d5a_settings")
  U.tap(game, "a"); U.wait(4)
  for _ = 1, 3 do U.tap(game, "down"); U.wait(3) end
  U.tap(game, "a"); U.wait(6)
  check(I18n.code() == "fr", "A on Français: French")
  shot("d5b_settings_fr")
  U.tap(game, "b"); U.wait(3)
  U.tap(game, "down"); U.wait(3)
  U.tap(game, "a"); U.wait(20)
  shot("d5c_settings_wallpaper")
  U.tap(game, "b"); U.wait(3)
  U.tap(game, "b")
  waitFor(function() return D.window() == nil and D.state().zoom == nil end, 600)
  U.wait(10)
  shot("d5d_desktop_fr")
  -- Japanese (its kana from the engine's Plain Pixel face) and Brazilian Portuguese
  for _, code in ipairs({ "ja", "pt-br" }) do
    Env.setLanguage(code)
    check(I18n.code() == code, code .. ": chosen")
    U.wait(4)
    shot("d5d_desktop_" .. code)
    st = D.state()
    for i, app in ipairs(st.grid) do if app.id == "settings" then st.focus, st.cursor = "grid", i end end
    U.tap(game, "a")
    waitFor(function() return D.window() ~= nil end, 600)
    U.wait(6)
    U.tap(game, "a"); U.wait(6)
    shot("d5d_settings_" .. code)
    U.tap(game, "b"); U.wait(3)
    U.tap(game, "b")
    waitFor(function() return D.window() == nil and D.state().zoom == nil end, 600)
  end
  Env.setLanguage("en")
  local choices = Wall.choices()
  check(#choices >= 7, "the wallpapers: the built-ins and the run's picture (" .. #choices .. ")")
  for _, c in ipairs(choices) do
    Env.setWallpaper(c.id)
    U.wait(4)
    shot("d5e_wall_" .. c.id:gsub("[^%w]", "_"))
  end
  -- a picture: Fill and Stretch, and the switch on the Wallpaper page
  local pic
  for _, c in ipairs(choices) do if Wall.isPicture(c.id) then pic = c.id end end
  if pic then
    Env.setWallpaper(pic)
    Env.setWallpaperFit("stretch")
    U.wait(4)
    shot("d5f_picture_stretch")
    st = D.state()
    for i, app in ipairs(st.grid) do if app.id == "settings" then st.focus, st.cursor = "grid", i end end
    U.tap(game, "a")
    waitFor(function() return D.window() ~= nil end, 600)
    U.wait(6)
    U.tap(game, "down"); U.wait(3)
    U.tap(game, "a"); U.wait(20)
    shot("d5g_settings_fit")
    U.tap(game, "select"); U.wait(4)
    check(Env.wallpaperFit() == "fill", "SELECT on the Wallpaper page: back to Fill")
    U.tap(game, "b"); U.wait(3)
    U.tap(game, "b")
    waitFor(function() return D.window() == nil and D.state().zoom == nil end, 600)
    shot("d5h_picture_fill")
  end
  Env.setWallpaper("ribbon")
  U.wait(10)
  local drawR, kbR, nR = D.draw, 0, 0
  D.draw = function(...)
    local was = collectgarbage("isrunning")
    collectgarbage("stop")
    local kb0 = collectgarbage("count")
    drawR(...)
    kbR, nR = kbR + (collectgarbage("count") - kb0), nR + 1
    if was then collectgarbage("restart") end
  end
  U.wait(120)
  D.draw = drawR
  log(("  the desktop's draw on Ribbon: %.3f KB per frame over %d frames"):format(kbR / math.max(1, nR), nR))
  check(kbR / math.max(1, nR) < 0.5, "a drawn wallpaper makes next to no garbage")
  -- arranging: a long press on the first app, dragged into the dock and let go; Done
  do
    st = D.state()
    local grid0, dock0 = {}, {}
    for i, a in ipairs(st.grid) do grid0[i] = a end
    for i, a in ipairs(st.dock) do dock0[i] = a end
    local function hitOf(kind, arg)
      for _, h in ipairs(st.hit) do if h.kind == kind and h.arg == arg then return h end end
    end
    local g1, d1 = hitOf("grid", 1), hitOf("dock", 1)
    local app = st.grid[1]
    if g1 and d1 then
      local gx, gy = g1[1] + g1[3] / 2, g1[2] + g1[4] / 2
      D.pointer({ id = 7, phase = "pressed", x = gx, y = gy })
      check(waitFor(function() return D.arranging() and st.carry ~= nil end, 600), "a long press: arranging, the app in hand")
      U.wait(20)
      shot("d10_arrange_lift")
      local dx, dy = d1[1] + d1[3] / 2, d1[2] + d1[4] / 2
      for k = 1, 8 do
        D.pointer({ id = 7, phase = "moved", x = gx + (dx - gx) * k / 8, y = gy + (dy - gy) * k / 8 })
        U.wait(2)
      end
      check(st.carry and st.carry.list == "dock", "dragged into the dock")
      shot("d10b_arrange_dock")
      D.pointer({ id = 7, phase = "released", x = dx, y = dy })
      U.wait(10)
      local inDock = false
      for _, a in ipairs(st.dock) do if a == app then inDock = true end end
      check(st.carry == nil and inDock, "let go: it stays in the dock")
      shot("d10c_arranged")
      U.tap(game, "b"); U.wait(6)
      check(not D.arranging(), "B: done")
    end
    -- (the arrangement as it was)
    Set.set("dockApps", nil)
    Set.set("homeApps", nil)
    st.grid, st.dock = grid0, dock0
    st.cursor, st.dockCursor, st.focus = 1, 1, "grid"
  end
  Env.setWallpaper("classic")
  if Set.cache then
    if savedSettings then Set.cache:write("settings.lua", savedSettings) else Set.cache:delete("settings.lua") end
  end
  check(I18n.code() == "en", "(back to English and Classic)")
  st = D.state()

  -- B, then A: logged off, the player walks again
  U.tap(game, "b"); U.wait(10)
  shot("d5_logoff_sheet")
  U.tap(game, "a")
  check(waitFor(function() return not D.isOpen() end, 60), "logged off")
  check(waitFor(function() return not (Field.isLocked and Field.isLocked()) end, 300), "the field free again")
  local y0 = Player.cellY
  U.hold(game, "down", 16); U.wait(20)
  check(Player.cellY == y0 + 1, "the player walks again (" .. tostring(y0) .. " -> " .. tostring(Player.cellY) .. ")")

  -- the mouse alone: a dock icon (Items) and back, the power button, Log Off
  check(pcOn(), "the PC again: the desktop")
  D.skipBoot()
  U.wait(40)
  st = D.state()
  local function click(kind, arg)
    for _, h in ipairs(st.hit) do
      if h.kind == kind and (arg == nil or h.arg == arg) then
        local x, y = h[1] + h[3] / 2, h[2] + h[4] / 2
        game:mousepressed(x, y, 1, false)
        U.wait(2)
        game:mousereleased(x, y, 1, false)
        U.wait(6)
        return true
      end
    end
    log("  no " .. kind .. " to click")
    return false
  end
  click("wmenu")
  check(st.menuOpen, "a click on the W: its menu")
  shot("d6_wmenu")
  click("menuRow", 1)
  check(st.sheet == "about", "About WoobOS")
  shot("d7_about")
  click("ok")
  click("power")
  check(st.sheet == "logoff", "the power button asks")
  click("yes")
  check(waitFor(function() return not D.isOpen() end, 60), "Log Off clicked: logged off")
  waitFor(function() return not (Field.isLocked and Field.isLocked()) end, 300)

  -- the bedroom PC (its script opens the game's menu as player_pc + bedroom)
  local closed = false
  PcMenu.show({ session = s0, startMode = "player_pc", bedroom = true, closeOnExit = true,
                onClose = function() closed = true end })
  check(D.isOpen() and D.state().ctx.mode == "bedroom", "the bedroom PC: the desktop")
  D.skipBoot()
  U.wait(40)
  shot("d8_bedroom")
  D.state().ctx.logoff()
  check(closed and not D.isOpen(), "the bedroom PC logs off")

  -- Decorate (Ruby / Sapphire / Emerald), in the real bedroom: the pictures, Put Away, and the game's cursor
  if GAME_ID ~= "firered" and GAME_ID ~= "leafgreen" then
    local Inv, Core = require("src.core.game3.rse.decoration_inventory"), require("src.core.game3.rse.decoration")
    local SBm, UiD = require("src.core.game3.rse.secret_base"), require("src.ui.game3.rse.decoration")
    local CollD = require("src.core.game3.collision")
    local house = prefix .. "LITTLEROOT_TOWN_BRENDANS_HOUSE_2F"
    Warp.request(nil, game, house, 3, 5, "up", {})
    check(waitFor(function() return Map.current == house and not Warp.isBusy() end, 1200), "the bedroom")
    U.wait(40)
    local inv0, room0, pos0 = s0.decorationInventory, s0.playerRoomDecorations, s0.playerRoomDecorationPositions
    s0.decorationInventory, s0.playerRoomDecorations, s0.playerRoomDecorationPositions = nil, nil, nil
    for cat = 0, 7 do
      local n = 0
      for d = 1, Core.NUM_DECORATIONS do
        if n < (cat == 6 and 14 or 6) and Inv.categoryOf(d) == cat then Inv.add(d, s0); n = n + 1 end
      end
    end
    local grid = SBm.fieldGrid()
    local gw, gh = grid.size()
    local spots = {}
    for y = 0, gh - 1 do
      for x = 0, gw - 1 do
        local b = CollD.behavior(x, y)
        if Core.isBeh(b, "HOLDS_SMALL_DECORATION") or Core.isBeh(b, "HOLDS_LARGE_DECORATION") then spots[#spots + 1] = { x, y } end
      end
    end
    log("spots for a doll in the room: " .. #spots)
    check(#spots >= 2, "the room has places for dolls")
    if #spots >= 2 then
    local dollA = Inv.inventories(s0)[6][3]
    local room = Core.context(s0, true)
    room.items[1], room.pos[1] = dollA, Core.encodePos(spots[1][1], spots[1][2])
    SBm.hideDecorationSprites(s0)
    SBm.initDecorationSprites(0, s0)
    U.wait(5)
    check(grid.visibleDecorationFlagAt(spots[1][1], spots[1][2]) ~= nil, "(a doll set out in the room)")
    local closedD = false
    PcMenu.show({ session = s0, startMode = "player_pc", bedroom = true, closeOnExit = true,
                  onClose = function() closedD = true end })
    D.skipBoot()
    waitFor(function() return not D.booting() end, 600)
    U.wait(40)
    check(D.openApp("decorate"), "Decorate opens")
    waitFor(function() return D.window() ~= nil end, 600)
    do
      local untilD = love.timer.getTime() + 2.2      -- (the boot's reveal runs on the wall clock)
      waitFor(function() return love.timer.getTime() > untilD end, 600)
    end
    local ds = D.window().state
    shot("d19_desks")
    while ds.cat ~= 7 do U.tap(game, "r"); U.wait(3) end
    U.wait(20)
    shot("d19_dolls")
    do
      local W1, H1, f1 = love.window.getMode()
      love.window.setMode(430, 900, f1)
      U.wait(20)
      shot("d19_portrait")
      love.window.setMode(W1, H1, f1)
      U.wait(20)
    end
    local ctxD = D.state().ctx
    while ds.list.cats[7].items[ds.pick].where ~= "room" do U.tap(game, "right"); U.wait(3) end
    U.wait(6)
    shot("d19_inroom")
    U.tap(game, "a"); U.wait(4)
    U.tap(game, "a"); U.wait(8)
    check(room.items[1] == 0 and grid.visibleDecorationFlagAt(spots[1][1], spots[1][2]) == nil, "Put Away: it leaves the real room")
    check(ds.list.cats[7].items[ds.pick].where == "pc", "and is in the PC")
    shot("d19_putaway")
    U.tap(game, "a"); U.wait(4)
    U.tap(game, "a")
    check(waitFor(function() return UiD.mode ~= nil and UiD.state == "place" end, 600), "Place: the game's cursor in the room")
    check(not D.isOpen(), "(the desktop away)")
    U.wait(20)
    shot("d19_place")
    UiD.mode.x, UiD.mode.y = spots[2][1], spots[2][2]
    U.tap(game, "a")
    check(waitFor(function() return UiD.state == "yesno" end, 600), "the game asks to place it")
    shot("d19_ask")
    U.tap(game, "a")
    check(waitFor(function() return D.isOpen() and D.window() ~= nil end, 900), "placed: the catalogue again")
    check(not UiD.isOpen(), "(the game's menu closed)")
    U.wait(30)
    local ds2 = D.window().state
    check(ds2.cat == 7 and ds2.list.cats[7].items[ds2.pick].where == "room", "on the same doll, in the room")
    check(room.items[1] == dollA and grid.visibleDecorationFlagAt(spots[2][1], spots[2][2]) ~= nil, "standing where it was put")
    shot("d19_back")
    D.closeWindow()
    waitFor(function() return D.window() == nil and D.state().zoom == nil end, 600)
    D.state().ctx.logoff()
    check(closedD and not D.isOpen(), "logged off")
    end
    SBm.hideDecorationSprites(s0)
    s0.decorationInventory, s0.playerRoomDecorations, s0.playerRoomDecorationPositions = inv0, room0, pos0
    Warp.request(nil, game, center, 7, 8, "up", {})
    check(waitFor(function() return Map.current == center and not Warp.isBusy() end, 1200), "back at the Center")
    U.wait(30)
  end

  -- Kyogre's and Groudon's storms over the real 3D map (Emerald), the rumour set by hand
  if GAME_ID == "emerald" then
    local Rse = require("src.core.game3.rse.init")
    local closedS = false
    PcMenu.show({ session = s0, startMode = "player_pc", bedroom = true, closeOnExit = true,
                  onClose = function() closedS = true end })
    D.skipBoot()
    Rse.setVar("VAR_ABNORMAL_WEATHER_LOCATION", 11, s0)
    do
      local untilM = love.timer.getTime() + 2.2
      waitFor(function() return love.timer.getTime() > untilM end, 600)
    end
    check(D.openApp("map"), "the Map opens")
    waitFor(function() return D.window() ~= nil end, 600)
    local MW = D.window()
    local ms = MW.state
    check(waitFor(function() return ms.storm.on and ms.storm.grow == 1 end, 600), "Kyogre's rain over its route")
    check(ms.storm.kind == "rain" and ms.storm.place.name == "Route 125", "(Route 125)")
    MW.focus(ms.storm.place)
    local function settle()
      local untilS = love.timer.getTime() + 1.6
      waitFor(function() return love.timer.getTime() > untilS end, 600)
    end
    settle()
    shot("d20_rain")
    local Rd3 = X._test.map3d.render
    waitFor(function() return Rd3.lightning(love.timer.getTime()) > 0.5 end, 420)
    shot("d20_rain_flash")
    U.tap(game, "a"); U.wait(2)
    U.tap(game, "a")
    settle()
    shot("d20_rain_wide")
    U.tap(game, "select")
    settle()
    shot("d20_rain_flat")
    U.tap(game, "select")
    Rse.setVar("VAR_ABNORMAL_WEATHER_LOCATION", 3, s0)
    check(waitFor(function() return ms.storm.kind == "sand" and ms.storm.grow == 1 end, 600), "Groudon's sand")
    check(ms.storm.place.name == "Route 115", "(Route 115)")
    MW.focus(ms.storm.place)
    U.tap(game, "a"); U.wait(2)
    settle()
    shot("d20_sand")
    U.tap(game, "a")
    settle()
    shot("d20_sand_close")
    Rse.setVar("VAR_ABNORMAL_WEATHER_LOCATION", 0, s0)
    check(waitFor(function() return not ms.storm.on and ms.storm.grow == 0 end, 600), "gone with the game's variable")
    -- (the clouds by day and by night, whatever the device's clock says)
    local clock0 = X._test.map3d.clock
    X._test.map3d.clock = function() return 12, 0 end
    ms.liveAt = -10
    U.tap(game, "a"); U.wait(2)
    settle()
    shot("d21_clouds_day_wide")
    U.tap(game, "a")
    settle()
    shot("d21_clouds_day")
    X._test.map3d.clock = function() return 23, 0 end
    ms.liveAt = -10
    settle()
    shot("d21_clouds_night")
    X._test.map3d.clock = clock0
    ms.liveAt = -10
    D.closeWindow()
    waitFor(function() return D.window() == nil and D.state().zoom == nil end, 600)
    D.state().ctx.logoff()
    check(closedS and not D.isOpen(), "logged off")
    X._test.map3d.lastStorm = nil
  end

  -- the App Store: taking an app off the real home screen and getting it back
  do
    local closedA = false
    local Xs = X._test.settings
    local kept = Xs.get("removedApps", nil)
    PcMenu.show({ session = s0, startMode = "player_pc", bedroom = true, closeOnExit = true,
                  onClose = function() closedA = true end })
    D.skipBoot()
    local function settleA(secs)
      local untilA = love.timer.getTime() + (secs or 1.2)
      waitFor(function() return love.timer.getTime() > untilA end, 600)
    end
    settleA(2.2)
    local function home(id)
      for _, app in ipairs(D.state().grid) do if app.id == id then return true end end
      return false
    end
    check(home("slots"), "App Store: Slots on the home screen")
    check(D.openApp("store"), "App Store: opens")
    check(waitFor(function() return D.window() ~= nil end, 600), "App Store: a window")
    local SW = D.window()
    local ss = SW.state
    settleA()
    shot("d22_store")
    local iSlots
    for i, row in ipairs(ss.rows) do if row.id == "slots" then iSlots = i end end
    check(iSlots ~= nil, "App Store: Slots listed")
    for _ = 1, iSlots do U.tap(game, "down"); U.wait(4) end
    settleA(0.4)
    shot("d22_store_row")
    U.tap(game, "a")
    settleA(0.4)
    shot("d22_store_page")
    U.tap(game, "right"); U.wait(4)
    U.tap(game, "a")
    settleA(0.4)
    shot("d22_store_confirm")
    U.tap(game, "left"); U.wait(4)
    U.tap(game, "a")
    check(waitFor(function() return not home("slots") end, 120), "App Store: Remove takes it off")
    settleA(0.5)
    shot("d22_store_removed")
    U.tap(game, "a")
    settleA(0.3)
    shot("d22_store_installing")
    check(waitFor(function() return home("slots") and ss.job == nil end, 240), "App Store: GET puts it back")
    settleA(0.3)
    shot("d22_store_got")
    U.tap(game, "right"); U.wait(4)
    U.tap(game, "left"); U.wait(4)
    U.tap(game, "a")
    check(waitFor(function() return D.window() ~= SW end, 240), "App Store: OPEN runs it")
    settleA(0.6)
    D.closeWindow()
    waitFor(function() return D.window() == nil and D.state().zoom == nil end, 600)
    Xs.set("removedApps", kept)
    D.state().ctx.logoff()
    check(closedA and not D.isOpen(), "App Store: logged off")
  end

  -- Kanto Gear's tiles, when that mod's on: registered with the real one, opened as a tile would
  do
    local Gear = X._test.gear
    local specs = Gear and Gear.specs or {}
    log("Kanto Gear apps registered: " .. #specs)
    if #specs > 0 then
      local function settleG(secs)
        local untilG = love.timer.getTime() + (secs or 1)
        waitFor(function() return love.timer.getTime() > untilG end, 600)
      end
      for _, spec in ipairs(specs) do
        check(Gear.results[spec.id] == true, "Gear: " .. spec.id .. " accepted (" .. tostring(Gear.results[spec.id]) .. ")")
      end
      check(waitFor(function() return Sh.free(game) end, 600), "Gear: free in the field")
      settleG()
      shot("d23_gear_field")
      U.tap(game, "start")
      check(waitFor(function() return not Sh.free(game) end, 240), "Gear: the START menu up")
      check(not specs[1].open() and not specs[1].shown(), "Gear: refused while it's up")
      U.tap(game, "b")
      check(waitFor(function() return Sh.free(game) end, 600), "Gear: free again")
      settleG(0.5)
      local Gp = X._test.gearPanel
      for _, spec in ipairs(specs) do
        check(spec.open() and spec.shown(), "Gear: " .. spec.id .. " opens")
        check(Sh.free(game) and not Stack.has(Sh.MAP_ID), "Gear: the game runs on beside it")
        settleG(1.5)
        log("Gear: " .. spec.id .. " on the " .. tostring(Gp.mode()) .. " screen")
        shot("d23_" .. spec.id)
        Sh.closeGear()
        check(not spec.shown() and not Gp.isOpen(), "Gear: " .. spec.id .. " closed")
        settleG(0.4)
      end
      shot("d23_gear_back")
    end
  end

  -- WoobPad: START, its row, the home screen, the apps (each one), the notifications, B: the
  -- START menu again
  local Wt, Nt = X._test.pad, X._test.notify
  local StartMenu = require("src.ui.game3.start_menu")

  check(waitFor(function() return Sh.free(game) end, 900), "the player free in the field")
  U.tap(game, "start")
  check(waitFor(function() return StartMenu.isOpen() end, 120), "START: the menu")
  local row
  for i, e in ipairs(StartMenu.ENTRIES or {}) do if e.id == "woob_watch" then row = i end end
  local prevId = row and row > 1 and StartMenu.ENTRIES[row - 1].id
  check(prevId == "bag", "the pad's row in it, under BAG")
  U.wait(10)
  shot("w0_start_menu")
  if row then
    StartMenu.cursor = row
    U.tap(game, "a")
    check(waitFor(function() return Wt.isOpen() end, 120), "chosen: WoobPad")
    U.wait(40)
    shot("w1_pad_home")
    local ws = Wt.state()
    -- (the draw's garbage on the home screen, warmed up first)
    local wdraw, wKb, wN = Wt.draw, 0, 0
    U.wait(60)
    Wt.draw = function(...)
      local was = collectgarbage("isrunning")
      collectgarbage("stop")
      local kb0 = collectgarbage("count")
      wdraw(...)
      wKb, wN = wKb + (collectgarbage("count") - kb0), wN + 1
      if was then collectgarbage("restart") end
    end
    U.wait(120)
    Wt.draw = wdraw
    log(("  the pad's draw: %.3f KB per frame over %d frames"):format(wKb / math.max(1, wN), wN))
    check(wKb / math.max(1, wN) < 0.5, "the pad's draw makes next to no garbage")
    local list = {}
    for _, a in ipairs(ws.grid) do list[#list + 1] = a end
    for _, a in ipairs(ws.dock) do list[#list + 1] = a end
    for _, app in ipairs(list) do
      if app.window then
        Wt.openApp(app.id)
        waitFor(function() return Wt.window() ~= nil end, 600)
        U.wait(40)
        shot("w3_pad_" .. app.id)
        check(Wt.window() ~= nil and not ws.winFailed, app.id .. " on the pad")
        Wt.closeWindow()
        waitFor(function() return ws.zoom == nil end, 600)
      end
    end
    U.wait(10)
    Wt.sheet("notes")
    U.wait(20)
    shot("w4_pad_notes")
    U.tap(game, "b"); U.wait(6)
    check(ws.sheet == nil, "B: the notifications go")
    U.tap(game, "b"); U.wait(10)
    check(not Wt.isOpen() and StartMenu.isOpen(), "B on the home screen: put away, the START menu again")
    U.tap(game, "b")
    waitFor(function() return not StartMenu.isOpen() end, 120)
  end
  -- a notification over the field; a tap on it opens the pad on that app
  check(waitFor(function() return Sh.free(game) end, 600), "the field again")
  Nt.push("outbid", { name = "PIKACHU", sp = require("src.core.game3.pokemon").speciesFromNational(25) })
  check(waitFor(function() return Nt.fieldRect() ~= nil end, 120), "a notification: its banner over the field")
  U.wait(30)
  shot("w5_field_banner")
  local fr = Nt.fieldRect()
  if fr then
    Sh.pointer({ id = 1, phase = "pressed", x = fr[1] + fr[3] / 2, y = fr[2] + fr[4] / 2 })
    check(waitFor(function() return Wt.window() ~= nil end, 120) and Wt.state().winApp.id == "auction",
      "tapped: WoobPad, on R-Bay")
    U.wait(40)
    shot("w6_banner_rbay")
    Wt.state().ctx.done()
    check(waitFor(function() return Sh.free(game) end, 120), "closed: the field")
  end

  -- the Town Map and the Fly map: the 3D map in their place (drawn in 3D, next to no garbage), B
  -- back to the field, START the game's own map
  do
    local Tm, M3 = X._test.townmap, X._test.map3d
    local frlgMap = M3.model.family() == "frlg"
    local RM = require(frlgMap and "src.ui.game3.region_map" or "src.ui.game3.rse.region_map")
    check(waitFor(function() return Sh.free(game) end, 600), "the field, for the Town Map")
    RM.show({ session = s0 })
    check(waitFor(function() return Tm.isOpen() end, 60), "the Town Map: the 3D map")
    U.wait(40)
    local mst = Tm.isOpen() and Tm.state().win.state
    check(mst and mst.three == true, "drawn in 3D (a shader, meshes, a depth canvas)")
    shot("t1_townmap")
    local tdraw, tKb, tN = Tm.draw, 0, 0
    U.wait(30)
    Tm.draw = function(...)
      local was = collectgarbage("isrunning")
      collectgarbage("stop")
      local kb0 = collectgarbage("count")
      tdraw(...)
      tKb, tN = tKb + (collectgarbage("count") - kb0), tN + 1
      if was then collectgarbage("restart") end
    end
    U.wait(90)
    Tm.draw = tdraw
    log(("  the 3D map's draw: %.3f KB per frame over %d frames"):format(tKb / math.max(1, tN), tN))
    check(tKb / math.max(1, tN) < 0.5, "the 3D map's draw makes next to no garbage")
    U.tap(game, "l")
    game.input.state.l = true
    U.wait(30)
    game.input.state.l = false
    U.wait(20)
    shot("t2_townmap_turned")
    U.tap(game, "b")
    check(waitFor(function() return not Tm.isOpen() end, 60) and waitFor(function() return Sh.free(game) end, 120),
      "B: back to the field")
    local closedWith = "no"
    RM.show({ session = s0, mode = "fly", onPick = function() end, onClose = function(v) closedWith = v end })
    check(waitFor(function() return Tm.isOpen() end, 60), "the Fly map: the 3D map")
    U.wait(40)
    shot("t3_flymap")
    U.tap(game, "b")
    check(waitFor(function() return not Tm.isOpen() end, 60) and closedWith ~= "no", "B: closed as the game's own")
    -- (START: the game's own map, handed the same options; a stand-in here)
    local w = rawget(RM, "__woobOs")
    local realOrig, handed = w.orig, nil
    w.orig = function(o) handed = o end
    local opts = { session = s0 }
    waitFor(function() return Sh.free(game) end, 120)
    RM.show(opts)
    waitFor(function() return Tm.isOpen() end, 60)
    U.wait(20)
    U.tap(game, "start")
    check(waitFor(function() return handed == opts end, 60) and not Tm.isOpen(), "START: the game's own map")
    w.orig = realOrig
    waitFor(function() return Sh.free(game) end, 120)
  end

  -- the PokéNav (Ruby / Sapphire / Emerald): its Match Call / Trainer's Eyes and Condition open our
  -- Phone and Condition full screen; B is the PokéNav's menu again
  if X._test.phone and X._test.phone.family() then
    local Tm2, Ph2 = X._test.townmap, X._test.phone
    local Flags2, Space2 = require("src.core.game3.scripting.flags"), require("src.core.game3.scripting.space")
    local C2 = require("src.core.game3.constants").of(require("src.core.game3.profile").forSession(s0).id)
    local set = {}
    local function setF(name)
      local id = C2:flag(name)
      if id then
        set[#set + 1] = { id, Flags2.getFlag(Space2.store, nil, id) }
        pcall(Flags2.setFlag, Space2.store, nil, id, true)
      end
    end
    setF("FLAG_SYS_POKENAV_GET")
    local emeraldNav = Ph2.family() == "emerald"
    if emeraldNav then
      setF("FLAG_ADDED_MATCH_CALL_TO_POKENAV")
      setF("FLAG_ENABLE_ROXANNE_MATCH_CALL")
    else
      local man = require("src.ui.game3.rs.pokenav.gfx").manifest("pokenav_detail")
      local id = 0x500 + man.leaders[0].opponentId
      set[#set + 1] = { id, Flags2.getFlag(Space2.store, nil, id) }
      pcall(Flags2.setFlag, Space2.store, nil, id, true)
    end
    check(waitFor(function() return Sh.free(game) end, 600), "the field, for the PokéNav")
    require("src.ui.game3.screens").get("pokenav", s0).show({ session = s0, game = game })
    U.wait(120)
    U.tap(game, "down"); U.wait(8)
    U.tap(game, "down"); U.wait(8)
    U.tap(game, "a")
    check(waitFor(function() return Tm2.isOpen() end, 300) and Tm2.state().ctx.app == "phone",
      emeraldNav and "Match Call: our Phone" or "Trainer's Eyes: our Phone")
    U.wait(30)
    shot("n1_phone")
    local nKb = 0
    if Tm2.isOpen() then
      local tdraw, kb, n = Tm2.draw, 0, 0
      U.wait(20)
      Tm2.draw = function(...)
        local was = collectgarbage("isrunning")
        collectgarbage("stop")
        local kb0 = collectgarbage("count")
        tdraw(...)
        kb, n = kb + (collectgarbage("count") - kb0), n + 1
        if was then collectgarbage("restart") end
      end
      U.wait(90)
      Tm2.draw = tdraw
      nKb = kb / math.max(1, n)
    end
    log(("  the Phone's draw: %.3f KB per frame"):format(nKb))
    check(nKb < 0.5, "the Phone's draw makes next to no garbage")
    U.tap(game, "b")
    check(waitFor(function() return not Tm2.isOpen() end, 120), "B: the PokéNav again")
    U.wait(80)
    U.tap(game, "up"); U.wait(8)
    U.tap(game, "a"); U.wait(60)
    U.tap(game, "a")
    check(waitFor(function() return Tm2.isOpen() end, 300) and Tm2.state().ctx.app == "condition", "Condition: ours")
    U.wait(30)
    shot("n2_condition")
    U.tap(game, "b")
    check(waitFor(function() return not Tm2.isOpen() end, 120), "B: the PokéNav again")
    U.wait(60)
    shot("n3_pokenav_back")
    for _ = 1, 6 do U.tap(game, "b"); U.wait(20) end
    waitFor(function() return Sh.free(game) end, 600)
    -- Ribbons: a lent team in a throwaway session, a Ribbon of each kind on the first
    do
      local RC = require("src.core.game3.rse.ribbons")
      local PokeR = require("src.core.game3.pokemon")
      local tmp = { party = {}, storage = { boxes = {} }, giftRibbons = {} }
      local PartyR = require("src.core.game3.party")
      for _, nat in ipairs({ 25, 6, 9, 130 }) do PartyR.giveMon(tmp, PokeR.speciesFromNational(nat), 40) end
      local a, b, c = tmp.party[1], tmp.party[2], tmp.party[3]
      for _, k in ipairs({ "cool", "beauty", "cute", "smart", "tough" }) do RC.set(a, k, 4) end
      for _, k in ipairs({ "champion", "winning", "victory", "artist", "effort" }) do RC.set(a, k, 1) end
      RC.set(a, "marine", 1)
      RC.set(b, "cool", 2)
      RC.set(c, "champion", 1)
      local closed = false
      check(Sh.openFull("ribbons", tmp, function() closed = true end), "Ribbons opens")
      U.wait(30)
      shot("n4_ribbons")
      U.tap(game, "a"); U.wait(6)
      U.tap(game, "right"); U.wait(6)
      U.tap(game, "down"); U.wait(6)
      shot("n5_ribbons_grid")
      U.tap(game, "b"); U.wait(6)
      U.tap(game, "b")
      check(waitFor(function() return closed end, 300), "B: closed")
      waitFor(function() return Sh.free(game) end, 600)
    end
    -- its Hoenn Map: ours, and back to it
    require("src.ui.game3.screens").get("pokenav", s0).show({ session = s0, game = game })
    U.wait(120)
    U.tap(game, "a")
    check(waitFor(function() return Tm2.isOpen() end, 300) and Tm2.state().ctx.app == "map", "the PokéNav's Map: ours")
    U.wait(30)
    shot("n6_pokenav_map")
    U.tap(game, "b")
    check(waitFor(function() return not Tm2.isOpen() end, 120), "B: the PokéNav again")
    U.wait(60)
    for _ = 1, 6 do U.tap(game, "b"); U.wait(20) end
    waitFor(function() return Sh.free(game) end, 600)
    for _, f in ipairs(set) do pcall(Flags2.setFlag, Space2.store, nil, f[1], f[2] == true) end
  end

  -- window shapes
  check(pcOn(), "the PC again")
  D.skipBoot()
  U.wait(30)
  local W0, H0, flags = love.window.getMode()
  for _, shape in ipairs({ { "w16x9", 1280, 720 }, { "portrait", 430, 900 }, { "w21x9", 1680, 720 },
                          { "w4x3", 1024, 768 }, { "small", 640, 480 } }) do
    love.window.setMode(shape[2], shape[3], flags)
    if love.resize then pcall(love.resize, shape[2], shape[3]) end
    U.wait(20)
    st = D.state()
    local L = st.layout or {}
    log(("  %s: %s, page %.0f x %.0f, grid %d x %d"):format(shape[1], L.portrait and "portrait" or "landscape",
      L.pw or 0, L.ph or 0, L.cols or 0, L.rows or 0))
    shot("d9_" .. shape[1])
    if shape[1] == "w16x9" or shape[1] == "portrait" then
      for _, id in ipairs({ "storage", "items", "mail", "auction", "mart", "slots", "gts", "map",
                            X._test.pcgames.available() and "pcgames" or nil }) do
        for i, app in ipairs(st.dock) do if app.id == id then D.launch("dock", i) end end
        for i, app in ipairs(st.grid) do if app.id == id then D.launch("grid", i) end end
        waitFor(function() return D.window() ~= nil end, 600)
        U.wait(40)
        shot("d9_" .. shape[1] .. "_" .. id)
        check(D.window() ~= nil and not st.winFailed, id .. " draws " .. shape[1])
        D.closeWindow()
        waitFor(function() return st.zoom == nil end, 600)
      end
    end
  end
  love.window.setMode(W0, H0, flags)
  if love.resize then pcall(love.resize, W0, H0) end
  U.wait(10)
  D.state().ctx.logoff()
  waitFor(function() return not D.isOpen() end, 60)

  -- the pad in a tall window
  love.window.setMode(430, 900, flags)
  if love.resize then pcall(love.resize, 430, 900) end
  U.wait(10)
  -- (a party lent for the face's icons, made in a throwaway session; last: a party in the field
  -- brings out another mod's follower, which stands in front of the PC after)
  local partyW0 = s0.party
  do
    local PokeW = require("src.core.game3.pokemon")
    local tmp = { party = {}, name = "WOS", trainerId = s0.trainerId, dex = { seen = {}, owned = {}, caught = {} } }
    for _, nat in ipairs({ 25, 6, 9, 130 }) do Party.giveMon(tmp, PokeW.speciesFromNational(nat), 30) end
    if tmp.party[2] then tmp.party[2].hp = math.floor((tmp.party[2].maxHp or 10) * 0.4) end
    s0.party = tmp.party
  end
  Sh.openWatch(s0)
  U.wait(40)
  shot("w7_pad_portrait")
  if Wt.isOpen() then Wt.state().ctx.done() end
  s0.party = partyW0
  love.window.setMode(W0, H0, flags)
  if love.resize then pcall(love.resize, W0, H0) end
  U.wait(10)
  log(("%d failures"):format(fails))
end

return function(game)
  local dir = os.getenv("SHOT_DIR") or "/tmp/wos"
  local logFile = io.open(dir .. "/driver.log", "w")
  local function log(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    local line = table.concat(parts, " ")
    print("[driver]", line)
    if logFile then logFile:write(line, "\n"); logFile:flush() end
  end
  local ok, err = xpcall(function() body(game, log) end, debug.traceback)
  if not ok then log("DRIVER ERROR:", tostring(err)) end
  log("DONE")
  if logFile then logFile:close() end
  love.event.quit()
end
