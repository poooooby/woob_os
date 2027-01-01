-- The START menu for touch (the option `touchStart`): the game's own menu drawn as big keys (src/apps/startpad_view.lua),
-- on an upright screen at its foot, under the thumbs, on a wide one down its right side. FireRed, LeafGreen, Ruby,
-- Sapphire, Emerald.
--
--   Sp = StartPad(engine, deps)   deps: K, T, view (P), on() -> the option ; omni() -> OmniUI draws the menu itself ;
--     se(name) ; haptic(kind) ; now() ; order() -> text | nil ; saveOrder(text) ; place() -> where the player is ;
--     money() -> words ; safe() -> x, y, w, h (window units) ; hp(mon) -> hp, max ; egg(mon) ; status(mon) ->
--     its condition's id and word (src/party.lua's) | nil ; note() -> words in the money's place | nil ; other(entry) -> the
--     mod that added a row, unused ; glyphs (src/icons.lua's has) ; log(fmt, ...)
--   Sp.wrap()                    the game's menu, once per process (game.ready)
--   Sp.frame(G, vp, t) -> true   while it's drawn (the shell: render.hud, nothing else of ours open)
--   Sp.pointer(ev) -> true | nil ; Sp.isUp() ; Sp.state() (tests, drivers)
--   A second screen of the player's (src/ds/lower.lua): vp.whole, the keys all over it, there whether the game's menu is
--   open or not ; the menu then says low (it's that screen's), idle (not open: CLOSE is the A button), word (what that
--   does: TALK, CHECK), dim ("keys": a script's going on ; "all") ; Sp.busy() -> something moves ; Sp.opened() -> the
--   game's menu just opened by a button: the ring shown
--
-- It decides nothing. The rows are the game's `StartMenu.ENTRIES`, as the engine's ui.start_menu.items hook left them --
-- so every other mod's row is there, whoever added it and whenever -- and a key sets the game's cursor and confirms in
-- the game's own menu: what each opens, the Safari Zone's and a link room's shorter lists, SAVE's questions are the
-- game's. A row this file doesn't know (STYLE) gets a key too: its own words over a stand-in picture in a colour of its
-- own, or the `glyph` (src/icons.lua's names) and `color` ({ r, g, b }) its mod put on the row.
-- The game's own menu instead: Emerald's PokéNav lesson (its script waits on a row by its place), OmniUI, or ours
-- failing.
--
-- The ring and the game's cursor go together: Kanto Gear shows the game's on its screen, and a row touched there is that
-- cursor put on it and A.
--
-- Held (or SELECT on it), a key is picked up and put elsewhere: the order is the player's, kept as the rows' ids
-- (src/settings.lua "startOrder"). A row it doesn't name stands after the one it follows in the game's list.

local max, min, floor, abs = math.max, math.min, math.floor, math.abs

local RED, GOLD, BLUE, GREY = { 244, 44, 54 }, { 255, 160, 0 }, { 30, 116, 255 }, { 88, 100, 128 }
local PURPLE, TEAL, ORANGE = { 150, 78, 240 }, { 0, 164, 156 }, { 255, 112, 30 }
-- the rows it knows, by their ids
local STYLE = {
  pokedex = { RED, "dex" }, bag = { GOLD, "bag" }, pyramid_bag = { GOLD, "bag" }, woob_watch = { BLUE, "screen" },
  trainer = { PURPLE, "medal" }, trainer_link = { PURPLE, "medal" }, pokenav = { ORANGE, "radar" }, pokegear = { ORANGE, "phone" }, option = { GREY, "gear" },
  mods = { TEAL, "appstore" }, exit = { GREY, "power" }, retire = { ORANGE, "shoes" }, retire_frontier = { ORANGE, "shoes" },
}
-- (other mods' rows that say nothing of a picture: one that suits them, by the row's key. Only the picture: a row
-- renamed or translated has the stand-in)
local SUITS = { ["=TROPHIES"] = "trophy", kanto_pinball = "gamepad" }
-- (another mod's: one of these, always the same for the same row)
local OTHER = { { 232, 74, 150 }, { 0, 150, 200 }, { 116, 104, 232 }, { 236, 92, 60 }, { 214, 120, 20 }, { 178, 72, 200 } }
local STAND_IN = "cube"
-- the game's own English words: ours then, in WoobOS's language; anything else is a translation mod's, kept
local OURS = { ["POKéDEX"] = "start.pokedex", BAG = "start.bag", SAVE = "start.save",
               OPTION = "start.option", EXIT = "start.exit", MODS = "start.mods", RETIRE = "start.retire",
               ["POKéNAV"] = "start.pokenav", REST = "start.rest" }
local OPEN, SHUT, ENTER = 0.24, 0.16, 0.34
local SWEEP, SWEEP_EVERY = 1.15, 8
local DOWN, HOLD, UP = 0.05, 0.10, 0.10
local FRESH = 0.5            -- (seconds the last frame drawn still counts as up)
local HELD, SLOP = 0.42, 5   -- (seconds a key is held to pick it up; units a finger may drift meanwhile)
local PULL = 26              -- (units the sheet is pulled down to put it away)

return function(engine, deps)
  local Sp = { STYLE = STYLE }
  local K, T, P = deps.K, deps.T, deps.view
  local PARTY, SAVE, CLOSE, YES, NO, TILE, COLS = P.PARTY, P.SAVE, P.CLOSE, P.YES, P.NO, P.TILE
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(f, ...)
    if ok then return a, b, c, d end
  end
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local function menu() return engine("src.ui.game3.start_menu") end
  local function stackTop()
    local St = engine("src.ui.game3.stack")
    return St and call(St.top) or nil
  end
  local function se(name) if deps.se then deps.se(name) end end
  local function haptic(kind) if deps.haptic then deps.haptic(kind) end end

  local M = { scene = "menu", slide = 0, sel = PARTY, focus = false, tiles = {}, nTiles = 0, bars = {}, mons = nil,
              top = 0, enter = 1, step = 0, c1 = { 60, 132, 255 }, c2 = { 30, 190, 170 } }
  local party, saveAt, exitAt, closes = nil, nil, nil, true   -- (the game's rows with a place of their own)
  local madeOf, madeN = nil, 0
  local closeSaid = nil                                      -- (what stands for CLOSE on a second screen)
  local openAt, shutAt, shownAt, factsAt = -10, -10, -10, -10
  local wasUp, failed = false, false
  local press, todo = nil, nil
  local rowWas, selWas = nil, nil                            -- (the game's cursor and the ring as they last agreed)
  local scroll = 0   -- (rows; between two while a finger drags them)
  local lay = nil

  -- the game's menu open, on top, and ours to draw
  local function takes()
    local SM = menu()
    if not (SM and SM.open) or failed or SM._tutorial or not deps.on() then return false end
    if deps.omni and deps.omni() then return false end
    local top = stackTop()
    return top ~= nil and top.id == "start"
  end
  function Sp.isUp() return takes() and now() - shownAt < FRESH end

  -- ------- the rows
  local function shout(s) return K.upper and K.upper(s) or s:upper() end
  local function words(e)
    local s = tostring(e.label or "")
    local k = OURS[s]
    return shout(k and T(k) or (s:gsub("%s*\n%s*", " ")))
  end
  -- (what a row is kept by: its id, else its words)
  local function keyOf(e)
    local id = type(e.id) == "string" and e.id or "=" .. tostring(e.label or "")
    return (id:gsub("[,%c]", " "))
  end
  local function hash(s)
    local h = 7
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000003 end
    return h
  end
  local function colour(c)
    if type(c) ~= "table" then return nil end
    local r, g, b = tonumber(c[1]), tonumber(c[2]), tonumber(c[3])
    if not (r and g and b) then return nil end
    return { max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)) }
  end
  local function dress(t, e)
    local st = type(e.id) == "string" and STYLE[e.id] or nil
    t.color, t.glyph, t.other = st and st[1] or nil, st and st[2] or nil, st == nil
    if not st then
      t.color = colour(e.color) or OTHER[hash(t.key) % #OTHER + 1]
      t.glyph = type(e.glyph) == "string" and deps.glyphs and call(deps.glyphs, e.glyph) and e.glyph or SUITS[t.key] or STAND_IN
    end
  end

  -- the player's order over the game's: the kept ids first in their order, each other row after the one before it
  local function arrange(list)
    local want, at = {}, {}
    local text = deps.order and deps.order() or nil
    if type(text) ~= "string" or text == "" then return list end
    local by = {}
    for _, t in ipairs(list) do by[t.key] = t end
    local out = {}
    for key in text:gmatch("[^,]+") do
      local t = by[key]
      if t and not at[t] then out[#out + 1] = t at[t] = true end
      want[key] = true
    end
    for i, t in ipairs(list) do
      if not at[t] then
        local after = 0
        for j = i - 1, 1, -1 do
          for k, u in ipairs(out) do if u == list[j] then after = k end end
          if after > 0 then break end
        end
        table.insert(out, after + 1, t)
        at[t] = true
      end
    end
    return out
  end
  -- (rows this game or this moment doesn't have keep their places in the text)
  local function keep()
    if not deps.saveOrder then return end
    local ids, has = {}, {}
    for i = 1, M.nTiles do ids[i] = M.tiles[i].key has[ids[i]] = true end
    local old = deps.order and deps.order() or ""
    local prev = nil
    for key in tostring(old or ""):gmatch("[^,]+") do
      if not has[key] then
        local at = #ids
        for i, k in ipairs(ids) do if k == prev then at = i end end
        table.insert(ids, (prev and at or 0) + 1, key)
        has[key] = true
      end
      prev = key
    end
    deps.saveOrder(table.concat(ids, ","))
  end

  local function build(SM)
    local list = SM.ENTRIES or {}
    party, saveAt, exitAt = nil, nil, nil
    -- (FireRed / LeafGreen's and Emerald's EXIT asks to leave for the title screen; Ruby / Sapphire's only closes)
    closes = not (SM._data and SM._data.exitConfirms)
    local made = {}
    for i, e in ipairs(list) do
      if type(e) == "table" then
        if e.id == "pokemon" and not party then party = i
        elseif (e.id == "save" or e.id == "rest_frontier") and not saveAt then
          saveAt = i
          M.save = words(e)
        elseif e.id == "exit" and closes then exitAt = i
        else
          local t = { at = i, key = keyOf(e), label = words(e), id = e.id }
          if e.id == "exit" then t.label = shout(T("start.title")) end
          dress(t, e)
          made[#made + 1] = t
        end
      end
    end
    made = arrange(made)
    M.tiles, M.nTiles = made, #made
    if not saveAt then M.save = nil end
    M.party = party and { label = shout(T("party.title")) } or nil
    M.close, M.ask, M.yes, M.no = shout(T("start.close")), T("start.ask"), shout(T("touch.yes")), shout(T("touch.no"))
    madeOf, madeN, closeSaid = list, #list, nil
  end
  local function facts(SM, t)
    if t - factsAt < 1 then return end
    factsAt = t
    M.place = deps.place and call(deps.place) or nil
    M.money = deps.money and call(deps.money) or nil
    -- (the Safari Zone's steps and Balls, the Pyramid's floor: the game's own words)
    M.note = deps.note and call(deps.note) or nil
    local d = SM._data
    local ex = d and d.extraWindow and SM._ctx and call(d.extraWindow, SM._kind, SM._ctx) or nil
    local R = ex and engine("src.core.game3.rom_text")
    local said = R and call(R.plain, ex.key, { stringVars = ex.vars })
    if type(said) == "string" then
      M.note = said:gsub("{[^}]*}", ""):gsub("%s*\n%s*", "  "):gsub("%s%s%s+", "  "):gsub("^%s+", ""):gsub("%s+$", "")
    end
    local s = SM._session
    M.mons = s and s.party or nil
    for i = 1, 6 do
      local b = M.bars[i] or {}
      M.bars[i] = b
      local mon = M.mons and M.mons[i]
      local hp, most = nil, nil
      if mon then hp, most = call(deps.hp, mon) end
      b.k = most and most > 0 and max(0, min(1, (hp or 0) / most)) or 1
      b.egg = mon ~= nil and deps.egg ~= nil and call(deps.egg, mon) == true
      b.st, b.word = nil, nil
      if mon and not b.egg and b.k > 0 and deps.status then b.st, b.word = call(deps.status, mon) end
    end
  end

  -- where the controller's ring stands when it opens: on the row the game's cursor is on
  local function ring(SM)
    local c = SM.cursor
    if c == party then return PARTY end
    if c == saveAt then return SAVE end
    for i = 1, M.nTiles do if M.tiles[i].at == c then return TILE + i end end
    return M.party and PARTY or M.nTiles > 0 and TILE + 1 or CLOSE
  end
  local function show(sel)
    -- (the row the ring's on kept in the room)
    if sel <= TILE then return end
    local rows, all = P.grid()
    local r = floor((sel - TILE - 1) / P.COLS)
    if r < scroll then scroll = r elseif r + 1 > scroll + rows then scroll = r + 1 - rows end
    scroll = max(0, min(scroll, max(0, all - rows)))
  end

  local function follow(SM)
    if M.scene ~= "menu" or M.held or madeOf ~= SM.ENTRIES then return end
    if rowWas and SM.cursor ~= rowWas then
      M.sel = SM.cursor == exitAt and CLOSE or ring(SM)
      show(M.sel)
    elseif M.sel ~= selWas then
      local id = M.sel
      local at = id == PARTY and party or id == SAVE and saveAt or id == CLOSE and exitAt or id > TILE and M.tiles[id - TILE] and M.tiles[id - TILE].at
      if at then SM.cursor = at end
    end
    rowWas, selWas = SM.cursor, M.sel
  end

  -- ------- moving a key
  local function indexOf(t) for i = 1, M.nTiles do if M.tiles[i] == t then return i end end end
  local function moveTo(t, j)
    local i = indexOf(t)
    if not i or i == j then return end
    table.remove(M.tiles, i)
    table.insert(M.tiles, j, t)
    se("ui.option")
    haptic("tick")
  end
  local function pick(i, byTouch)
    M.held = M.tiles[i]
    if not byTouch then M.hx, M.hy = nil, nil end
    M.focus = not byTouch
    se("ui.pick")
    haptic("select")
  end
  local function put()
    local t = M.held
    M.held, M.hx, M.hy = nil, nil, nil
    if not t then return end
    M.sel = TILE + (indexOf(t) or 1)
    se("ui.put")
    haptic("select")
    keep()
  end

  -- ------- doing it: in the game's step, never from the touch itself
  local inner = {}
  local function choose(id)
    local SM = menu()
    if not SM then return end
    if M.scene == "quit" then
      if id ~= YES and id ~= NO then return end
      -- (its words all out: a press while they type only hurries them)
      if SM._prompt then SM._prompt.revealed = SM._prompt.total end
      SM._confirmCursor = id == YES and 1 or 2
      return inner.confirm()
    end
    if id == CLOSE then
      if exitAt then SM.cursor = exitAt end
      return inner.cancel()
    end
    local at = id == PARTY and party or id == SAVE and saveAt or id > TILE and M.tiles[id - TILE] and M.tiles[id - TILE].at
    if not at then return end
    M.sel = id
    SM.cursor = at
    return inner.confirm()
  end

  local function nav(dir)
    local sel, n, COLS = M.sel, M.nTiles, P.COLS
    if M.scene == "quit" then
      if dir == "left" then M.sel = YES elseif dir == "right" then M.sel = NO
      else M.sel = sel == YES and NO or YES end
      return M.sel ~= sel
    end
    local i = sel > TILE and sel - TILE or nil
    local to = sel
    if M.held then
      i = indexOf(M.held)
      local j = dir == "left" and i - 1 or dir == "right" and i + 1 or dir == "up" and i - COLS or i + COLS
      if j < 1 or j > n then return false end
      moveTo(M.held, j)
      M.sel = TILE + j
      show(M.sel)
      return false
    end
    if dir == "left" or dir == "right" then
      local d = dir == "left" and -1 or 1
      if i then
        -- (round its own row)
        local r = floor((i - 1) / COLS) * COLS
        local len = min(COLS, n - r)
        to = TILE + r + (i - r - 1 + d) % len + 1
      elseif sel == SAVE then to = CLOSE
      elseif sel == CLOSE and M.save then to = SAVE end
    elseif dir == "down" then
      if i and i + COLS <= n then to = TILE + i + COLS
      elseif i and floor((i - 1) / COLS) < floor((n - 1) / COLS) then to = TILE + n
      elseif i then to = M.save and (i - 1) % COLS < 2 and SAVE or CLOSE
      elseif sel == PARTY then to = n > 0 and TILE + 1 or M.save and SAVE or CLOSE
      else to = M.party and PARTY or n > 0 and TILE + 1 or sel end
    else
      if i and i > COLS then to = TILE + i - COLS
      elseif i then to = M.party and PARTY or CLOSE
      elseif sel == PARTY then to = M.save and SAVE or CLOSE
      else
        local r = floor((n - 1) / COLS) * COLS
        to = n > 0 and TILE + min(n, r + (sel == CLOSE and COLS or 1)) or M.party and PARTY or sel
      end
    end
    M.sel = to
    show(to)
    return to ~= sel
  end

  -- ------- the game's menu, stood in for (Sp.wrap)
  function Sp.onDraw(own)
    if takes() then
      -- (never nothing: if ours hasn't been drawn, the game's is)
      local t = now()
      if t - shownAt < FRESH or t - openAt < FRESH then return end
    end
    return own()
  end
  function Sp.onShow(own, ...)
    local r = own(...)
    local t = now()
    -- (on a second screen it stood there all along, behind the page it's back from: its keys don't rise again)
    local stood = t - shownAt < FRESH
    openAt, factsAt, wasUp = stood and t - OPEN - ENTER or t, -10, stood
    madeOf, rowWas, selWas = nil, nil, nil
    M.held, M.hx, M.hy, press, todo = nil, nil, nil, nil, nil
    return r
  end
  function Sp.onMove(own, delta, ...)
    if not Sp.isUp() then return own(delta, ...) end
    M.focus = true
    follow(menu())
    if nav((tonumber(delta) or 0) < 0 and "up" or "down") then se("ui.move") haptic("tick") end
    follow(menu())
  end
  function Sp.onConfirm(own, ...)
    if not Sp.isUp() then return own(...) end
    inner.confirm = own
    if M.held then return put() end
    if not M.focus and M.scene == "menu" then M.focus = true end
    follow(menu())
    return choose(M.sel)
  end
  function Sp.onCancel(own, ...)
    if not Sp.isUp() then return own(...) end
    if M.held then return put() end
    return own(...)
  end
  function Sp.onUpdate(own, ...)
    if Sp.isUp() then
      if todo then
        local id = todo
        todo = nil
        choose(id)
      end
      local SM = menu()
      local input = SM and SM._game and SM._game.input
      if SM then follow(SM) end
      if input and input.wasPressed and Sp.isUp() then
        for _, dir in ipairs({ "left", "right" }) do
          if call(input.wasPressed, input, dir) then
            M.focus = true
            if nav(dir) then se("ui.move") haptic("tick") end
          end
        end
        if M.scene == "menu" and call(input.wasPressed, input, "select") then
          if M.held then put()
          elseif M.sel > TILE and M.nTiles > 1 then pick(M.sel - TILE, false)
          else se("ui.deny") end
        end
        follow(SM)
      end
    end
    return own(...)
  end
  function Sp.wrap()
    local SM = menu()
    if not (SM and SM.show and SM.draw and SM.confirm and SM.cancel and SM.move and SM.update) then return false end
    local slot = SM.__woobOsStart
    if not slot then
      slot = { own = {} }
      SM.__woobOsStart = slot
      for name, method in pairs({ draw = "onDraw", show = "onShow", move = "onMove", confirm = "onConfirm",
                                  cancel = "onCancel", update = "onUpdate" }) do
        local own = SM[name]
        slot.own[name] = own
        SM[name] = function(...) return slot.impl[method](own, ...) end
      end
    end
    -- (once per process; a mod loaded again takes the place of the last one)
    slot.impl = Sp
    inner.confirm, inner.cancel = slot.own.confirm, slot.own.cancel
    return true
  end

  -- ------- the frame
  local function pressK(t)
    M.pressId, M.pressK = nil, 0
    local p = press
    if not p or not p.id then return end
    if not p.out then
      if p.inside and not p.moved then M.pressId, M.pressK = p.id, min(1, (t - p.at) / DOWN) end
      return
    end
    local stay = max(p.out, p.at + DOWN + HOLD)
    if t < stay then M.pressId, M.pressK = p.id, 1
    elseif t < stay + UP then M.pressId, M.pressK = p.id, 1 - (t - stay) / UP end
    if p.act and t >= p.at + DOWN then
      p.act = nil
      todo = p.id
    end
    if t >= stay + UP then press = nil end
  end
  local sizeW, sizeH = nil, nil
  local function draw(G, vp, t)
    local ww, wh = tonumber(vp.width) or 0, tonumber(vp.height) or 0
    if ww < 1 or wh < 1 then return false end
    -- (a window resized: the kept words and pictures may be blank)
    if sizeW and (sizeW ~= ww or sizeH ~= wh) then P.flush() end
    sizeW, sizeH = ww, wh
    local sx, sy, sw, sh = 0, 0, ww, wh
    if deps.safe and not vp.whole then
      local a, b, c, d = call(deps.safe)
      -- (within the game's own part: the rest of the window may be Kanto Gear's)
      if a and b and c and d then c, d = math.min(c, ww - a), math.min(d, wh - b) end
      if a and b and c and d and c > ww * 0.5 and d > wh * 0.5 then sx, sy, sw, sh = a, b, c, d end
    end
    lay = P.layout(ww, wh, sx, sy, sw, sh, vp.whole)
    M.top = K.approach and K.approach(M.top, scroll, 1 / 60, press and press.scrolls and 60 or 16) or scroll
    M.step = floor(t * 3) % 2
    local since = (t - openAt) % SWEEP_EVERY
    M.sweep = since < SWEEP and not (vp.whole and menu().idle) and since / SWEEP or nil
    P.draw(G, vp, lay, M, t)
    return true
  end
  function Sp.frame(G, vp, t)
    t = now()
    if not takes() then
      -- (put away: it slides off, the field already the player's)
      if wasUp then wasUp, shutAt = false, t end
      local SM = menu()
      local gone = (t - shutAt) / SHUT
      if gone < 1 and lay and not lay.full and not failed and SM and not SM.open and stackTop() == nil then
        M.slide = 1 - gone * gone
        M.held, M.pressId = nil, nil
        return draw(G, vp, t)
      end
      return false
    end
    local SM = menu()
    if madeOf ~= SM.ENTRIES or madeN ~= #(SM.ENTRIES or {}) then
      build(SM)
      scroll, M.top = 0, 0
      M.sel = ring(SM)
      rowWas, selWas = SM.cursor, M.sel
    end
    facts(SM, t)
    local word = vp.whole and SM.word or false
    if closeSaid ~= word then
      closeSaid = word
      M.close = shout(word or T("start.close"))
    end
    local still = vp.whole and SM.idle == true
    -- (put away with a button: no ring on keys no button reaches)
    if still and not M.check then M.focus = false end
    M.check, M.dim = still, vp.whole and SM.dim or nil
    local scene = SM._confirmExit and "quit" or "menu"
    if scene ~= M.scene then
      M.scene = scene
      M.sel = scene == "quit" and NO or ring(SM)
      press, todo = nil, nil
      openAt = t - OPEN
    end
    if not wasUp then
      wasUp = true
      -- (back from a screen it opened: already there)
      if t - openAt > FRESH then openAt = t - OPEN end
      factsAt = -10
      facts(SM, t)
    end
    local e = max(0, min(1, (t - openAt) / OPEN))
    M.slide = 1 - (1 - e) ^ 3
    M.enter = max(0, min(1, (t - openAt - OPEN * 0.35) / ENTER))
    -- (a key held where it is long enough: picked up)
    local p = press
    if p and not p.out and p.id and p.id > TILE and not p.moved and not M.held and M.scene == "menu" and M.nTiles > 1
      and t - p.at >= HELD then
      p.carry = true
      pick(p.id - TILE, true)
      M.hx, M.hy = p.ux, p.uy
    end
    pressK(t)
    local ok, got = pcall(draw, G, vp, t)
    if not ok then
      failed = true
      if deps.log then deps.log("the START menu keeps the game's own look: %s", tostring(got)) end
      return false
    end
    shownAt = t
    return got
  end

  -- ------- by touch: every one is ours while it's up
  function Sp.pointer(ev)
    if type(ev) ~= "table" or not Sp.isUp() then return nil end
    local x, y = tonumber(ev.gameX) or tonumber(ev.x) or 0, tonumber(ev.gameY) or tonumber(ev.y) or 0
    local ux, uy = P.unit(x, y)
    local t = now()
    if ev.phase == "pressed" then
      if press and not press.out then return true end
      if press and press.act then todo = press.id end
      M.focus = false
      local inside = P.inside(x, y)
      local id = inside and P.hitAt(x, y) or nil
      press = { ptr = ev.id, id = id, at = t, inside = true, ux = ux, uy = uy, field = not inside, from = scroll }
      if id then haptic("select") end
      return true
    end
    local p = press
    if not p or p.out or p.ptr ~= ev.id then return true end
    if ev.phase == "moved" then
      if p.carry then
        M.hx, M.hy = ux, uy
        if M.held then moveTo(M.held, P.slotAt(ux, uy, M.nTiles)) end
        -- (at the room's edge: on to the rows past it)
        local rows, all, th, gy = P.grid()
        if uy < gy + 3 and scroll > 0 then scroll = max(0, scroll - 1)
        elseif uy > gy + rows * th - 3 and scroll < all - rows then scroll = min(all - rows, scroll + 1) end
        return true
      end
      local dx, dy = ux - p.ux, uy - p.uy
      if abs(dx) > SLOP or abs(dy) > SLOP then
        p.moved = true
        -- (which way it goes is settled as it sets off: rows dragged back down drift sideways, and aren't a pull)
        p.axis = p.axis or (abs(dx) > abs(dy) and "x" or "y")
      end
      p.inside = p.id ~= nil and P.hitAt(x, y) == p.id
      if p.axis == "y" and M.scene == "menu" then
        local rows, all, th, gy = P.grid()
        if all > rows and p.uy >= gy and p.uy <= gy + rows * th then
          p.scrolls = true
          scroll = max(0, min(all - rows, p.from - dy / th))
        end
      end
    elseif ev.phase == "released" then
      if p.carry then
        press = nil
        put()
        return true
      end
      local dx, dy = ux - p.ux, uy - p.uy
      local rows, all, th, gy = P.grid()
      local onList = all > rows and p.uy >= gy and p.uy <= gy + rows * th
      if p.scrolls then
        -- (let go between two rows: on to the nearer, a little the way it was going ; the last whole at the foot)
        local most = all - rows
        local r = scroll + (scroll > p.from and 0.2 or -0.2)
        scroll = r > most - 0.32 and most or max(0, floor(r + 0.5))
      end
      if M.scene == "menu" and p.axis == "y" and dy > PULL and not onList and not (lay and (lay.side or lay.full)) then
        press = nil
        todo = CLOSE
      elseif M.scene == "menu" and p.axis == "x" and lay and lay.side and dx > PULL and dx > abs(dy) then
        press = nil
        todo = CLOSE
      elseif p.field and not p.moved and not P.inside(x, y) then
        -- (the field tapped: put away; the question's No)
        press = nil
        todo = M.scene == "quit" and NO or CLOSE
      elseif (p.id == P.LESS or p.id == P.MORE) and not p.moved then
        p.out = t
        local to = scroll + (p.id == P.MORE and 1 or -1)
        scroll = max(0, min(all - rows, p.id == P.MORE and to or floor(to + 0.5)))
        se("ui.move")
      elseif p.id and not p.moved and P.hitAt(x, y) == p.id then
        p.out, p.act = t, true
        se(p.id == CLOSE and "ui.back" or "ui.confirm")
      else press = nil end
    elseif ev.phase == "cancelled" then
      if p.carry then put() end
      press = nil
    end
    return true
  end

  function Sp.busy()
    return press ~= nil or M.held ~= nil or M.enter < 1 or M.sweep ~= nil or abs(M.top - scroll) > 0.01
  end
  function Sp.opened() M.focus = true end
  function Sp.flush() P.flush() end
  function Sp.state()
    return { up = Sp.isUp(), m = M, press = press, lay = lay, party = party, save = saveAt, exit = exitAt, closes = closes,
             failed = failed, scroll = scroll }
  end
  return Sp
end
