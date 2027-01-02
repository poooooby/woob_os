-- The Boxes app: the Pokémon Storage System in one window. The party on the left, a box in the
-- middle (any of them: 14, or 40 with WoobleDex's Bigger PC), the Pokémon under the cursor on the right. Three cursor modes, SELECT going
-- round them (or a tap on one of the mode icons under the box):
--   Select (red)    A on a Pokémon: Move, Summary, Item (Take / Give), Release; A on the box's name
--                   (or START): Jump to a box, Rename, Wallpaper
--   Swap (blue)     A picks a Pokémon up, A again puts it down (on another, the two trade places)
--   Drag (green)    hold A and move: a rectangle; let go and the Pokémon in it move together, A puts
--                   them down (a box group keeps its shape)
--   buttons  the D-pad the cursor (party, box, the box's name), L / R the box (also while carrying),
--            B puts back what's carried, then closes
--   touch    tap a Pokémon (as A); Swap: drag one onto a slot; Drag: drag a rectangle, then tap where
--            they go; hold a carried Pokémon over < or > to turn the box; tap a mode's icon
-- A Pokémon going between the party and a box crosses the shelf's pad as a Poké Ball. The model is
-- src/boxes.lua (env.bx); the drawing src/apps/boxes_view.lua.
-- Summary (from Select's options): our own page in the window, the Pokédex's glass: the Pokémon, Info
-- (OT, ID, nature, ability, item, Ball, where it was met, Pokérus, Ribbons), Stats (each stat with its IV
-- and EV, the EVs on a radar) and Moves (PP, power, accuracy, what it does; the contest side on Ruby /
-- Sapphire / Emerald; a party Pokémon's moves reordered as the game does); Galar Rising's Dynamax.
--   buttons  Up / Down the Pokémon before / after, Left / Right or L / R the tab, A its cry (Moves: the
--            moves, then Up / Down, A picks one and A another swaps them), B back
--   touch    the tabs, the arrows, a move (twice: swap), the picture (its cry), < back; drag scrolls
-- Its drawing is src/apps/boxes_summary.lua.
-- Black / White's Battle Box: the party's column turns over to it and back (its head, or the switch over it upright: a
-- tap, or Up from the first and A; a carried Pokémon held over it turns it as < and > turn the box). `opts.tray =
-- "battle"` opens on it (the Battle Box's own icon).
-- Choosing (ctx.pick: another mod asking for a Pokémon, exports.boxes.pick in main.lua): the same window
-- with nothing that changes the save. A on a Pokémon: Choose / Summary (read only); START or the box's
-- name: Jump to Box; no modes, no carrying, no items, no release. Pokémon pick.can turns down are dimmed;
-- Choose hands the Pokémon to pick.onSelect and closes (ctx.done). pick.party == false: the boxes alone,
-- as the game's Withdraw (no party column; the box and the preview take its room).
--
--   window(ctx, env, makeView, makeSummary, opts) -> win (src/apps.lua)

local floor, max, min, abs = math.floor, math.max, math.min, math.abs

-- hit args
local A = { PARTY = 100, BOX = 200, PREV = 301, NEXT = 302, NAME = 303, MODE = 310, TRAY = 320,
            DIM = 399, NO = 390, YES = 391, ROW = 400, WALL = 500,
            SUM_BACK = 600, SUM_PREV = 601, SUM_NEXT = 602, SUM_PIC = 603, SUM_TAB = 610, SUM_MOVE = 620 }
local SUM_TABS = { "sum.tab.info", "sum.tab.stats", "sum.tab.moves" }
-- the modes
local SELECT, SWAP, DRAG = 1, 2, 3
local MODE_KEYS = { "boxes.select", "boxes.swap", "boxes.drag" }

-- (the words are keys of lang/*.lua, through env.T)
local HINTS = {
  [SELECT] = { { "A", "hint.options" }, { "SELECT", "hint.mode" }, { "L R", "hint.box" }, { "START", "hint.menu" } },
  [SWAP] = { { "A", "hint.pick" }, { "SELECT", "hint.mode" }, { "L R", "hint.box" }, { "START", "hint.menu" } },
  [DRAG] = { { "A", "hint.grab" }, { "SELECT", "hint.mode" }, { "L R", "hint.box" }, { "START", "hint.menu" } },
  held = { { "A", "hint.drop" }, { "B", "hint.cancel" }, { "L R", "hint.box" }, { "SELECT", "hint.mode" } },
  sheet = { { "A", "hint.choose" }, { "B", "hint.back" } },
}
local ACTIONS = { "boxes.move", "boxes.summary", "boxes.item", "boxes.release" }
local PICK_ACTIONS = { "boxes.choose", "boxes.summary" }
HINTS.pick = { { "A", "hint.choose" }, { "L R", "hint.box" }, { "START", "boxes.jump" }, { "B", "hint.back" } }
local ITEM_ACTIONS = { "boxes.take", "boxes.give" }
local BOX_ACTIONS = { "boxes.jump", "boxes.rename", "boxes.wallpaper" }
local BUTTONS = { "a", "b", "l", "r", "start", "select" }
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env, makeView, makeSummary, opts)
  local K, Bx, T = env.K, env.bx, env.T or NO_T
  local W = { title = "Boxes", pad = true, ball = true }
  local P = type(ctx.pick) == "table" and ctx.pick or nil
  if P then
    W.title, W.pad, W.ball = P.title or T("boxes.pickTitle"), false, false
  end
  local function session() return ctx.session or (env.session and env.session()) end
  local function se(name) if env.se then pcall(env.se, name) end end
  local function haptic(kind) if env.haptic then env.haptic(kind) end end
  local function now() return env.now and env.now() or 0 end
  local cur
  local function pressed(k) return cur:wasPressed(k) end
  if Bx.syncBoxes then pcall(Bx.syncBoxes, session()) end

  local st = {
    mode = SELECT, area = "box", pi = 1, bi = 1, box = Bx.current(session()),
    held = nil, rect = nil, sheet = nil, toast = nil,
    -- the pointer: where it is (units), whether it's in charge of the carried Pokémon
    ptr = { down = false, x = 0, y = 0, sx = 0, sy = 0, moved = false, area = nil, idx = nil },
    usePtr = false, px = 0, py = 0, hoverArea = nil, hoverIdx = nil, arrow = nil, arrowSince = 0,
    -- the layout's numbers (units), filled by the view each frame: geo.*
    geo = { portrait = false, gx = 0, gy = 0, cell = 1, partyX = 0, partyY = 0, partyW = 0, slotH = 1,
            slotW = 1, prev = { 0, 0, 0, 0 }, next = { 0, 0, 0, 0 } },
    names = {},
    -- (what the party's column shows: "party" | "battle"; `trays`: it can turn over)
    tray = "party", trays = Bx.battle ~= nil and not P,
  }
  W.state = st
  if st.trays and opts and opts.tray == "battle" then st.tray, st.area = "battle", "party" end
  -- (choosing: whether the caller takes a Pokémon, asked once each while the window is up)
  if P then
    st.pick = P
    st.noParty = P.party == false
    local seen, why = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
    function st.canPick(mon)
      if not mon then return false end
      local v = seen[mon]
      if v == nil then
        v = true
        if type(P.can) == "function" then
          local ok, yes, reason = pcall(P.can, mon)
          v = ok and yes ~= false and yes ~= nil
          if not v then why[mon] = ok and type(reason) == "string" and reason or nil end
        end
        seen[mon] = v
      end
      return v, why[mon]
    end
  end

  -- (back from the game's summary or naming screen: as it was)
  local resume = ctx.resume
  if resume and resume.app == ctx.app and type(resume.state) == "table" then
    local r = resume.state
    st.mode, st.area, st.pi, st.bi = r.mode or SELECT, r.area or "box", r.pi or 1, r.bi or 1
    st.box = r.box or st.box
    if st.trays then st.tray = r.tray or st.tray end
    Bx.setCurrent(session(), st.box)
  end
  ctx.resume = nil

  local function toast(text, bad)
    st.toast = { text = text, bad = bad, t = now() }
    se(bad and "ui.deny" or "ui.confirm")
  end
  local function why(reason) return T(reason and ("reason.box." .. reason) or "failed") end

  -- ------- places

  local function addrOf(area, idx)
    if area == "party" then return Bx.addr(st.tray, idx) end
    if area == "box" then return Bx.addr("box", idx, st.box) end
    return nil
  end
  local function cursorAddr() return addrOf(st.area, st.area == "party" and st.pi or st.bi) end
  -- the Pokémon the preview shows: the carried one, else under the pointer, else under the cursor
  function W.previewMon()
    local s = session()
    if st.held then return st.held.mons[1] end
    if st.usePtr and st.hoverArea then return Bx.get(s, addrOf(st.hoverArea, st.hoverIdx)) end
    return Bx.get(s, cursorAddr())
  end

  local function setBox(b)
    b = (b - 1) % Bx.BOXES + 1
    if b ~= st.box then
      st.box = b
      Bx.setCurrent(session(), b)
      st.rect = nil
      se("ui.page")
      haptic("tick")
    end
  end

  local function setTray(which)
    if not st.trays or st.tray == which then return end
    st.tray, st.rect = which, nil
    se("ui.page")
    haptic("tick")
  end
  local function turnTray() setTray(st.tray == "party" and "battle" or "party") end
  W.setTray = setTray

  -- ------- carrying

  local function pick(addrs)
    -- (one hand: a second take -- a tap while a held A stretched a rectangle -- would drop the first from it)
    if st.held then return end
    local held, reason = Bx.take(session(), addrs)
    if not held then return toast(why(reason), true) end
    st.held = held
    se("ui.pick")
    haptic("select")
  end
  local function drop(addr)
    local held = st.held
    if not (held and addr) then return end
    local s = session()
    local way = Bx.way(held, addr)
    local first = held.mons[1]
    local ok, nextHeld = Bx.place(s, held, addr)
    if not ok then return toast(why(nextHeld), true) end
    for i = 1, held.n do Bx.forget(held.mons[i]) end
    st.held = nextHeld
    -- (between the party and a box: a Poké Ball crosses the pad)
    if way and env.pad and env.pad.transfer then
      pcall(env.pad.transfer, tonumber(first.species or first.speciesId) or 0, way, "ball")
    end
    -- Swap: the one that was there goes to where the first came from (they trade places); it stays
    -- in the hand only when that place can't take it
    if nextHeld and st.mode == SWAP and held.n == 1 then
      local out, from = nextHeld.mons[1], held.origins[1]
      local back = Bx.way(nextHeld, from)
      nextHeld.origins[1] = from
      Bx.putBack(s, nextHeld)
      if not nextHeld.mons[1] then
        st.held = nil
        Bx.forget(out)
        if back and env.pad and env.pad.transfer then
          pcall(env.pad.transfer, tonumber(out.species or out.speciesId) or 0, back, "ball")
        end
      else
        nextHeld.origins[1] = addr
      end
    end
    se(nextHeld and "ui.swap" or "ui.put")
    haptic("land")
  end
  -- (what's still in the hand after a put-back, closed up -> the hand, or nil when it's empty)
  local function remaining(held)
    local k = 0
    for i = 1, held.n do
      if held.mons[i] then
        k = k + 1
        held.mons[k], held.origins[k], held.dx[k], held.dy[k] = held.mons[i], held.origins[i], held.dx[i], held.dy[i]
      end
    end
    for i = k + 1, held.n do held.mons[i], held.origins[i], held.dx[i], held.dy[i] = nil, nil, nil, nil end
    held.n = k
    return k > 0 and held or nil
  end
  -- (one that can't go back -- holding mail with the party full, everything full -- stays in the hand: never dropped)
  local function putBack()
    if not st.held then return end
    Bx.putBack(session(), st.held)
    st.held = remaining(st.held)
    if st.held then return toast(why("no_room"), true) end
    se("ui.put")
  end
  W.putBack = putBack
  -- (the desktop's pad: its Poké Ball glows red while one is carried)
  function W.moving() return st.held ~= nil end

  -- the cells inside the rectangle that hold a Pokémon
  local function rectAddrs(rect)
    local out, s = {}, session()
    if rect.area == "party" then
      for i = min(rect.a, rect.b), max(rect.a, rect.b) do
        local a = addrOf("party", i)
        if Bx.get(s, a) then out[#out + 1] = a end
      end
      return out
    end
    local c1, r1 = (rect.a - 1) % Bx.COLS, floor((rect.a - 1) / Bx.COLS)
    local c2, r2 = (rect.b - 1) % Bx.COLS, floor((rect.b - 1) / Bx.COLS)
    for r = min(r1, r2), max(r1, r2) do
      for c = min(c1, c2), max(c1, c2) do
        local a = addrOf("box", r * Bx.COLS + c + 1)
        if Bx.get(s, a) then out[#out + 1] = a end
      end
    end
    return out
  end
  local function finishRect()
    local rect = st.rect
    st.rect = nil
    if not rect or st.held then return end
    local addrs = rectAddrs(rect)
    if #addrs > 0 then pick(addrs) end
  end

  -- ------- the sheets

  local function openSheet(kind, rows, extra)
    st.sheet = { kind = kind, rows = rows, cursor = 1, top = 0, extra = extra }
    se("ui.click")
  end
  local function closeSheet()
    st.sheet = nil
    se("ui.back")
  end
  local function words(keys)
    local out = {}
    for i, k in ipairs(keys) do out[i] = T(k) end
    return out
  end
  local function openActions()
    local mon = Bx.get(session(), cursorAddr())
    if not mon then return end
    local info = Bx.info(mon, T)
    openSheet(P and "pick" or "actions", words(P and PICK_ACTIONS or ACTIONS),
      { addr = cursorAddr(), title = info and info.name or "" })
  end
  local function openJump()
    local s, rows = session(), {}
    for b = 1, Bx.BOXES do rows[b] = Bx.boxName(s, b) end
    openSheet("jump", rows, { title = T("boxes.jump") })
    st.sheet.cursor = st.box
  end
  local function openBoxMenu()
    -- (choosing: only the way to another box)
    if P then return openJump() end
    openSheet("box", words(BOX_ACTIONS), { title = Bx.boxName(session(), st.box) })
  end

  local function state()
    return { mode = st.mode, area = st.area, pi = st.pi, bi = st.bi, box = st.box, tray = st.tray }
  end
  -- one of the game's screens over the desktop; the window back as it was after
  local function over(open)
    if not ctx.over then return toast(T("failed"), true) end
    putBack()
    st.sheet = nil
    ctx.over(open, state())
  end

  -- ------- the summary (st.sum while it's up): its state and input src/apps/summary_ctl.lua's (env.summaryCtl)
  local Ctl = env.summaryCtl and env.summaryCtl(env, T, A, SUM_TABS) or nil
  local function summary(addr)
    if not Ctl then return end
    local s = session()
    local list, index
    if addr.loc ~= "box" then
      list, index = {}, nil
      for i, m in ipairs(addr.loc == "battle" and Bx.battle(s) or Bx.party(s)) do
        list[i] = m
        if i == addr.slot then index = i end
      end
    else
      list = {}
      local mons = Bx.boxMons(s, addr.boxId) or {}
      for i = 1, Bx.SLOTS do
        if mons[i] then
          list[#list + 1] = mons[i]
          if i == addr.slot then index = #list end
        end
      end
    end
    if not index then return end
    putBack()
    st.sheet = nil
    -- (the game reorders a party Pokémon's moves from its summary, never a boxed one's)
    st.sum = Ctl.open(list, index, { session = session, party = addr.loc == "party" and not P })
  end
  W.summary = summary
  local function closeSum()
    st.sum = nil
    Ctl.stop()
  end
  local function sumInput(input, nav)
    if Ctl.input(st.sum, input, nav) == "close" then closeSum() end
    return true
  end
  local function sumTap(arg)
    if Ctl.tap(st.sum, arg) == "close" then closeSum() end
  end
  W.SUM_TABS = SUM_TABS
  -- (choosing: the Pokémon handed over, the window closed)
  local function choosePick(addr)
    local mon = Bx.get(session(), addr)
    if not mon then return toast(why("gone"), true) end
    local ok, reason = st.canPick(mon)
    if not ok then return toast(reason or T("boxes.cantPick"), true) end
    st.picked = true
    se("ui.confirm")
    if P.onSelect then
      local okS, err = pcall(P.onSelect, mon)
      if not okS and env.log then env.log("a pick's onSelect failed: %s", tostring(err)) end
    end
    if ctx.done then ctx.done() end
  end
  local function rename()
    local s, b = session(), st.box
    over(function(onClose)
      Bx.openNaming(s, b, function(name)
        Bx.rename(s, b, name)
        onClose()
      end)
    end)
  end

  -- the Bag's items a Pokémon can hold (made when the list opens)
  local function holdables()
    local s, inv = session(), env.inv
    local rows, ids = {}, {}
    if not (inv and s) then return rows, ids end
    for _, pk in ipairs(inv.pockets(s)) do
      for _, row in ipairs(inv.bagRows(s, pk.id)) do
        if Bx.holdable(s, row.id) then
          rows[#rows + 1] = row.name .. "  ×" .. row.qty
          ids[#ids + 1] = row.id
        end
      end
    end
    return rows, ids
  end

  local function choose(i)
    local sh = st.sheet
    if not sh then return end
    local s = session()
    if sh.kind == "pick" then
      local addr = sh.extra.addr
      st.sheet = nil
      if i == 1 then return choosePick(addr) end
      return summary(addr)
    elseif sh.kind == "actions" then
      local addr = sh.extra.addr
      st.sheet = nil
      if i == 1 then pick({ addr })
      elseif i == 2 then summary(addr)
      elseif i == 3 then openSheet("item", words(ITEM_ACTIONS), { addr = addr, title = sh.extra.title })
      elseif i == 4 then
        local mon = Bx.get(s, addr)
        if not mon then return end
        openSheet("release", nil, { addr = addr, title = T.f("boxes.releaseTitle", sh.extra.title) })
        st.sheet.cursor = 1
      end
    elseif sh.kind == "item" then
      local addr = sh.extra.addr
      local mon = Bx.get(s, addr)
      st.sheet = nil
      if i == 1 then
        local ok, got = Bx.takeItem(s, mon)
        if not ok then return toast(why(got), true) end
        local I = env.itemName
        toast(T.f("boxes.took", I and I(got) or tostring(got)))
      else
        local rows, ids = holdables()
        if #rows == 0 then return toast(T("boxes.noHoldable"), true) end
        openSheet("give", rows, { addr = addr, ids = ids, title = T("boxes.giveTitle") })
      end
    elseif sh.kind == "give" then
      local addr, id = sh.extra.addr, sh.extra.ids[i]
      st.sheet = nil
      local mon = Bx.get(s, addr)
      local ok, got = Bx.giveItem(s, mon, id)
      if not ok then return toast(why(got), true) end
      local info = Bx.info(mon, T)
      toast(T.f("boxes.gave", info and info.name or "", info and info.itemName or ""))
    elseif sh.kind == "release" then
      local addr = sh.extra.addr
      st.sheet = nil
      if i ~= 2 then return se("ui.back") end
      local mon = Bx.get(s, addr)
      local name = mon and Bx.info(mon, T).name or ""
      local ok, got = Bx.release(s, addr)
      if not ok then return toast(why(got), true) end
      toast(T.f("boxes.released", name))
    elseif sh.kind == "box" then
      st.sheet = nil
      if i == 1 then openJump()
      elseif i == 2 then rename()
      else
        local n = env.boxWallCount and env.boxWallCount() or 16
        openSheet("wall", nil, { title = T("boxes.wallpaper"), count = n })
        st.sheet.cursor = Bx.wallpaper(s, st.box)
      end
    elseif sh.kind == "jump" then
      st.sheet = nil
      setBox(i)
    elseif sh.kind == "wall" then
      st.sheet = nil
      Bx.setWallpaper(s, st.box, i)
      se("ui.confirm")
    end
  end
  local function sheetCount(sh)
    if sh.kind == "release" then return 2 end
    if sh.kind == "wall" then return sh.extra.count end
    return #sh.rows
  end

  -- ------- the mode

  local function cycleMode()
    if P then return true end
    if st.rect then st.rect = nil end
    st.mode = st.mode % 3 + 1
    se("ui.option")
    return true
  end
  -- a mode at once (a tap on its icon)
  local function setMode(m)
    if P or m == st.mode then return end
    st.rect = nil
    st.mode = m
    se("ui.option")
  end
  W.setMode = setMode

  -- A (or a tap on the cursor's place)
  local function actA()
    if st.area == "tray" then return turnTray() end
    if st.held then return drop(cursorAddr()) end
    if st.area == "head" then return openBoxMenu() end
    local addr = cursorAddr()
    local mon = Bx.get(session(), addr)
    if st.mode == SELECT then
      if mon then openActions() end
    elseif st.mode == SWAP then
      if mon then pick({ addr }) end
    elseif mon or st.area == "box" then
      -- (Drag: a tap takes just that one; a held A stretches a rectangle, see W.input)
      if mon then pick({ addr }) end
    end
  end

  -- ------- buttons

  local function idx() return st.area == "party" and st.pi or st.bi end
  local function moveCursor(nav)
    local portrait = st.geo.portrait
    local area, pi, bi = st.area, st.pi, st.bi
    local col, row = (bi - 1) % Bx.COLS, floor((bi - 1) / Bx.COLS)
    if area == "party" then
      if portrait then
        if nav.left then pi = max(1, pi - 1)
        elseif nav.right then pi = min(Bx.PARTY, pi + 1)
        elseif nav.down then area = "head"
        elseif nav.up and st.trays then area = "tray"
        end
      else
        if nav.up then
          if pi == 1 and st.trays then area = "tray" else pi = max(1, pi - 1) end
        elseif nav.down then pi = min(Bx.PARTY, pi + 1)
        elseif nav.right then area, bi = "box", (min(pi, Bx.ROWS) - 1) * Bx.COLS + 1
        end
      end
    elseif area == "tray" then
      if nav.down then area = "party"
      elseif portrait then
        if nav.left then setTray("party") elseif nav.right then setTray("battle") end
      elseif nav.left then turnTray()
      elseif nav.right then area = "head"
      end
    elseif area == "head" then
      if nav.left then setBox(st.box - 1)
      elseif nav.right then setBox(st.box + 1)
      elseif nav.down then area = "box"
      elseif nav.up and portrait and not st.noParty then area = "party"
      end
    else
      if nav.up then
        if row == 0 then area = "head" else bi = bi - Bx.COLS end
      elseif nav.down then
        if row < Bx.ROWS - 1 then bi = bi + Bx.COLS end
      elseif nav.left then
        if col > 0 then bi = bi - 1
        elseif not portrait and not st.noParty then area, pi = "party", min(Bx.PARTY, row + 1)
        end
      elseif nav.right then
        if col < Bx.COLS - 1 then bi = bi + 1 end
      end
    end
    -- (a rectangle stays in its own part)
    if st.rect and area ~= st.rect.area then return end
    if area ~= st.area or pi ~= st.pi or bi ~= st.bi then
      st.area, st.pi, st.bi = area, pi, bi
      se("ui.move")
    end
  end

  function W.input(input, nav)
    cur = input
    if st.sum then return sumInput(input, nav) end
    local any = nav.up or nav.down or nav.left or nav.right
    for i = 1, #BUTTONS do
      if pressed(BUTTONS[i]) then any = true end
    end
    if any then st.usePtr = false end
    local sh = st.sheet
    if sh then
      local n = sheetCount(sh)
      local cols = sh.kind == "wall" and 6 or (sh.kind == "release" and 2 or 1)
      local step = 0
      if cols > 1 then
        if nav.left then step = -1 elseif nav.right then step = 1
        elseif nav.up and cols < n then step = -cols elseif nav.down and cols < n then step = cols end
      else
        if nav.up then step = -1 elseif nav.down then step = 1 end
      end
      if step ~= 0 then
        sh.cursor = max(1, min(n, sh.cursor + step))
        se("ui.move")
      elseif pressed("a") then choose(sh.cursor)
      elseif pressed("b") then closeSheet()
      end
      return true
    end
    -- a rectangle grows while A is held, and is taken when it's let go
    if st.rect and st.rect.keys then
      if any then moveCursor(nav) end
      if st.area == st.rect.area then st.rect.b = idx() end
      if pressed("b") then
        st.rect = nil
        se("ui.back")
      elseif not input:isDown("a") then finishRect()
      end
      return true
    end
    if pressed("b") then
      if st.held then
        putBack()
        return true
      end
      return false
    end
    if pressed("select") then return cycleMode() end
    if pressed("start") then
      openBoxMenu()
      return true
    end
    if pressed("l") then setBox(st.box - 1)
    elseif pressed("r") then setBox(st.box + 1)
    elseif pressed("a") then
      if st.mode == DRAG and not st.held and st.area ~= "head" and st.area ~= "tray" then
        st.rect = { area = st.area, a = idx(), b = idx(), keys = true }
        se("ui.click")
      else
        actA()
      end
    elseif any then moveCursor(nav)
    end
    return true
  end

  -- ------- touch and the mouse (units)

  -- the place at x, y: "party" | "box", its index; or nil
  local function cellAt(x, y)
    local g = st.geo
    if g.portrait then
      if y >= g.partyY and y < g.partyY + g.slotH and x >= g.partyX and x < g.partyX + g.slotW * Bx.PARTY then
        return "party", min(Bx.PARTY, floor((x - g.partyX) / g.slotW) + 1)
      end
    elseif x >= g.partyX and x < g.partyX + g.partyW and y >= g.partyY and y < g.partyY + g.slotH * Bx.PARTY then
      return "party", min(Bx.PARTY, floor((y - g.partyY) / g.slotH) + 1)
    end
    local c, r = floor((x - g.gx) / g.cell), floor((y - g.gy) / g.cell)
    if x >= g.gx and y >= g.gy and c < Bx.COLS and r < Bx.ROWS then return "box", r * Bx.COLS + c + 1 end
    return nil
  end
  W.cellAt = cellAt
  local function arrowAt(x, y)
    if K.inside(st.geo.prev, x, y) then return -1 end
    if K.inside(st.geo.next, x, y) then return 1 end
    if st.trays and st.geo.tray and K.inside(st.geo.tray, x, y) then return "tray" end
    return nil
  end
  local function track(x, y)
    st.px, st.py = x, y
    st.hoverArea, st.hoverIdx = cellAt(x, y)
    local side = st.held and arrowAt(x, y) or nil
    if side ~= st.arrow then st.arrow, st.arrowSince = side, now() end
  end

  function W.pointer(phase, x, y)
    local P = st.ptr
    -- (the summary: taps through its hits, drags scroll it; the box under it untouched)
    if st.sum then
      P.dragging, P.rect = false, false
      if phase == "pressed" then P.down, P.moved, P.sy, P.ly = true, false, y, y
      elseif phase == "moved" and P.down then
        if abs(y - P.sy) > 4 then P.moved = true end
        if P.moved then
          W.scroll(y - P.ly)
          P.ly = y
        end
      elseif phase ~= "hover" then P.down = false end
      return false
    end
    if phase == "hover" then
      st.usePtr = true
      track(x, y)
      return false
    end
    if phase == "pressed" then
      st.usePtr = true
      track(x, y)
      P.down, P.sx, P.sy, P.moved, P.dragging, P.rect = true, x, y, false, false, false
      P.area, P.idx = cellAt(x, y)
      return false
    end
    if phase == "moved" then
      track(x, y)
      if not P.down then return false end
      if not P.moved and (abs(x - P.sx) > 4 or abs(y - P.sy) > 4) then
        P.moved = true
        if not (st.sheet or st.held) and P.area then
          local addr = addrOf(P.area, P.idx)
          if st.mode == SWAP and Bx.get(session(), addr) then
            pick({ addr })
            P.dragging = st.held ~= nil
          elseif st.mode == DRAG then
            st.rect = { area = P.area, a = P.idx, b = P.idx }
            P.rect = true
          end
        end
      end
      if P.rect and st.rect and st.hoverArea == st.rect.area then st.rect.b = st.hoverIdx end
      return false
    end
    if phase == "released" then
      P.down = false
      track(x, y)
      if P.dragging then
        P.dragging = false
        if st.hoverArea then drop(addrOf(st.hoverArea, st.hoverIdx)) end
        -- (let go anywhere else: it goes back)
        if st.held and not st.hoverArea then putBack() end
        return true
      end
      if P.rect then
        P.rect = false
        finishRect()
        return true
      end
      return P.moved
    end
    if phase == "cancelled" then
      P.down = false
      if P.dragging then putBack() end
      P.dragging, P.rect = false, false
      st.rect = nil
    end
    return false
  end

  -- (a finger sideways on the summary: another of the box's, or of the party's)
  function W.swipe(phase, dx)
    local S = st.sum
    if phase == "begin" then
      st.swiped = S
      return S ~= nil and Ctl.swipe(S, phase, dx)
    end
    if S and S == st.swiped then Ctl.swipe(S, phase, dx) end
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if st.sum then return sumTap(arg) end
    -- (a held A is stretching a rectangle: a tap waits for it)
    if st.rect and st.rect.keys then return end
    local sh = st.sheet
    if sh then
      if arg >= A.ROW and arg < A.ROW + 100 then return choose(arg - A.ROW + 1) end
      if arg >= A.WALL and arg < A.WALL + 100 then return choose(arg - A.WALL + 1) end
      if arg == A.YES then return choose(2) end
      if arg == A.NO then return choose(1) end
      if arg == A.DIM then return closeSheet() end
      return
    end
    if arg > A.MODE and arg <= A.MODE + 3 then return setMode(arg - A.MODE) end
    if st.trays and arg == A.TRAY then return turnTray() end
    if st.trays and (arg == A.TRAY + 1 or arg == A.TRAY + 2) then return setTray(arg == A.TRAY + 1 and "party" or "battle") end
    if arg == A.PREV then return setBox(st.box - 1) end
    if arg == A.NEXT then return setBox(st.box + 1) end
    if arg == A.NAME then
      st.area = "head"
      return openBoxMenu()
    end
    if arg > A.PARTY and arg <= A.PARTY + Bx.PARTY and not st.noParty then
      st.area, st.pi = "party", arg - A.PARTY
    elseif arg > A.BOX and arg <= A.BOX + Bx.SLOTS then
      st.area, st.bi = "box", arg - A.BOX
    else
      return
    end
    actA()
  end

  -- the wheel: the box
  function W.scroll(dy)
    local S = st.sum
    if S then
      S.top = max(0, min(max(0, S.h - S.vis), S.top - dy))
      return
    end
    if st.sheet then return end
    if dy > 0 then setBox(st.box - 1) elseif dy < 0 then setBox(st.box + 1) end
  end

  function W.hints()
    if st.sum and Ctl then return Ctl.hints(st.sum) end
    if st.sheet then return T.list(HINTS.sheet) end
    if P then return T.list(HINTS.pick) end
    if st.held then return T.list(HINTS.held) end
    return T.list(HINTS[st.mode])
  end

  -- B, log off, the desktop closing: nothing stays in the hand; caught Pokémon go to this box
  function W.close()
    if st.sum and Ctl then Ctl.stop() end
    st.sum = nil
    st.rect = nil
    if st.held then
      -- (closing can't keep a hand: what can't go back where it came from goes to any open place, mail or not)
      local s = session()
      Bx.putBack(s, st.held)
      if remaining(st.held) and Bx.forceBack then Bx.forceBack(s, st.held) end
      if remaining(st.held) and env.log then
        pcall(env.log, "Boxes: %d Pokémon had nowhere to go when the window closed", st.held.n)
      end
    end
    st.held = nil
    Bx.sendBox(session())
  end

  -- ------- drawing: src/apps/boxes_view.lua

  local view = makeView(K, env, T, Bx, st, A)
  local sumView = makeSummary and makeSummary(K, env, T, st, A, SUM_TABS) or nil
  local modeColor = view.modeColor
  function W.draw(body, clock, portrait)
    if st.sum and sumView then
      sumView.draw(body, clock, portrait, st.sum)
      return
    end
    -- (carried over < or > for a moment: the box turns)
    if st.held and st.usePtr and st.arrow and clock - st.arrowSince > 0.5 then
      if st.arrow == "tray" then turnTray() else setBox(st.box + st.arrow) end
      st.arrowSince = clock
    end
    view.draw(body, clock, portrait, W.previewMon(), modeColor[st.mode],
      P and (P.prompt or T("boxes.pickPrompt")) or T(MODE_KEYS[st.mode]))
    if st.toast and not K.toast(st.toast, clock, body, view.C.bad, view.C.good, K.UI.hud) then
      st.toast = nil
    end
  end

  W.A, W.SELECT, W.SWAP, W.DRAG = A, SELECT, SWAP, DRAG
  return W
end
