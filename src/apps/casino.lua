-- R//OCKET.EXE: Team Rocket's casino behind one door (the app that was Rocket Slots; its id is still "slots", so
-- the player's home screen, the App Store and the Kanto Gear tile keep it). A lobby of games -- Volt Switch Slots,
-- Rapid Spin, Murder's Count, Midnight Masquerade, Flame Body Derby, Bone Club -- and the game chosen, hosted inside
-- this window: each is a window of its own (the app contract's: draw / input / tap / scroll / pointer / hints /
-- close), made by env.casinoGames[id](ctx, env) when it's opened and closed when the player goes back. The
-- lobby itself is drawn by src/apps/casino_lobby.lua (env.casinoLobby): the game directory, the monitor, the account
-- feed, the prize drop, the ticker.
--
-- What the host does for a game: the stage (the game's `look`, a Ck.STAGE), the game's colour as the kit's accent
-- (Ck.accent: its tabs, plates and chosen rows take it), the head (a gunmetal bar with hazard trim: the Rocket R or
-- the way back, the name, LIVE while the game's `live()` says a round is on, the R-Chips, the Pokédollars and the
-- Rocket Tickets) and the body under it handed to its draw. Volt Switch Slots has a head of its own (`ownHead`): it gets
-- the whole body and only the way back is drawn over its corner. A B the game doesn't use goes back to the lobby; the
-- lobby's B closes the app. The Prize Vault (src/apps/casino_prizes.lua, env.casinoGames.prizes) and the Cage
-- (src/apps/casino_cage.lua) are hosted the same way but aren't games: START / SELECT, their buttons by the ticker,
-- the tickets (the Vault) open them. The Dojo (src/apps/casino_dojo.lua) opens off the Vault (ctx.casinoOpen("dojo"))
-- and its B goes back there. R (and the feed's LEDGER) opens the Cage at its Ledger: a
-- screen opened with an `arg` finds it in ctx.casinoArg while it's made.
--   buttons  the lobby: the pad a game (round from the last to the first), A play, SELECT the Cage, START the
--            Prize Vault, R the Ledger, B close
--   touch    a game's row (again, or PLAY: it opens); the Cage / Vault buttons, the prize drop, the tickets; LEDGER;
--            the round arrow for the way back
--
--   window(ctx, env) -> win (src/apps.lua)   env.casino (Cs), env.casinoGames, env.casinoKit, env.pmd
-- Hit args 9000..9199 are the host's: a game's own stay under 9000.

local floor, max, min, sin, cos, abs, pi = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi

local HEAD = 11
local GAME, BACK, PRIZES, LAUNCH, CAGE, LEDGER, EXIT = 9000, 9100, 9101, 9102, 9103, 9104, 9105
local SOUNDS = { { 4, { "SE_SELECT", "SE_FAILURE" } } }
local HINTS = {
  lobby = { { "^ v", "hint.choose" }, { "A", "hint.play" }, { "SELECT", "hint.cage" }, { "START", "hint.vault" },
            { "R", "hint.ledger" }, { "B", "hint.close" } },
  game = { { "B", "hint.casino" } },
}
local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Cs, T = env.K, env.casino, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  local C = Ck.C
  -- the tables' hosts (src/apps/casino_host.lua): made once, as the kit is
  if not env.casinoHs and env.casinoHost then env.casinoHs = env.casinoHost(env, Ck) end
  local makers = env.casinoGames or {}
  -- (ownTitle: the desktop draws no title strip of its own over it -- the Casino's head takes that place, with its own
  -- way out: [< EXIT] in the lobby, [< LOBBY] in a game)
  local W = { title = "R//OCKET.EXE", pad = true, ownTitle = true }
  local function session() return ctx.session or (env.session and env.session()) end
  local function se(name) if env.se then pcall(env.se, name) end end
  if env.prewarm then
    for _, group in ipairs(SOUNDS) do pcall(env.prewarm, group[2], group[1]) end
  end

  -- the games there are: Rocket Slots, and each table whose model and window are both here
  local games = {}
  for _, id in ipairs(Cs.GAMES) do
    if makers[id] and (id == "slots" or Cs[id]) then games[#games + 1] = id end
  end
  local st = { cursor = 1, sub = nil, id = nil, back = nil, openedAt = -10, bal = nil, cash = nil, lastT = nil,
               toast = nil, movedAt = -10, chipsR = { 0, 0, 0, 0 } }
  W.state = st
  local nameKey, tagKey = {}, {}
  for _, id in ipairs(games) do nameKey[id], tagKey[id] = "casino.game." .. id, "casino.tag." .. id end
  nameKey.prizes = "casino.game.prizes"
  nameKey.cage = "casino.game.cage"
  nameKey.dojo = "casino.game.dojo"
  local numText = K.textCache(function(n) return tostring(n) end)
  local lobby = env.casinoLobby(env, Ck, Cs, st, games, nameKey, tagKey, session)
  -- Meowth's tour of the lobby (src/apps/casino_tour.lua): the first time, and when his box is tapped (or L)
  local tour = env.casinoTour and env.casinoTour(env, Ck, env.casinoHs, lobby, st, session) or nil
  W.tour = tour

  local open
  -- (the lobby's own: its drum turned by a finger; none of its business while Meowth's showing round)
  lobby.onRow = function() se("ui.move") end
  local function lobbyPointer(phase, x, y, pid)
    if tour and tour.active() then return false end
    if phase == "pressed" then st.down = pid or 1
    elseif phase == "released" or phase == "cancelled" then st.down = nil end
    return lobby.pointer(phase, x, y, pid)
  end
  W.pointer = lobbyPointer
  -- (the game's pointer, followed: a finger still down as the game changes is let go for it, and its release taps
  -- nothing -- not whatever is under it now)
  local function subPointer(phase, x, y, pid)
    if phase == "pressed" then st.down = pid or 1
    elseif phase == "released" or phase == "cancelled" then st.down = nil end
    return st.sub and st.sub.pointer and st.sub.pointer(phase, x, y, pid)
  end
  local function eat(phase)
    if phase == "released" or phase == "cancelled" then
      st.down = nil
      W.pointer = st.sub and (st.sub.pointer and subPointer or nil) or not st.sub and lobbyPointer or nil
    end
    return true
  end
  local function letGo(sub)
    if not sub then lobby.pointer("cancelled", 0, 0) end
    if not st.down then return false end
    if sub and sub.pointer then pcall(sub.pointer, "cancelled", 0, 0, st.down) end
    return true
  end
  local function leave()
    local sub, back = st.sub, st.back
    local held = letGo(sub)
    st.sub, st.id, st.back, W.pointer = nil, nil, nil, lobbyPointer
    if held then W.pointer = eat end
    if sub and sub.close then pcall(sub.close) end
    -- (the Prize Center opened from a game: back to that game)
    if back and makers[back] then return open(back) end
    lobby.refresh()
    st.openedAt = env.now and env.now() or 0
    se("ui.back")
  end
  -- (back: the game to go back to when this one is left, the Prize Vault's; arg: ctx.casinoArg while it's made -- the
  -- Cage's "ledger"; the one open now is closed first)
  function open(id, back, arg)
    local make = makers[id]
    if not make then return end
    local was = st.sub
    local held = letGo(was)
    if was then
      st.sub, st.id, W.pointer = nil, nil, nil
      if was.close then pcall(was.close) end
    end
    ctx.casinoArg = arg
    local ok, sub = pcall(make, ctx, env)
    ctx.casinoArg = nil
    if not ok or type(sub) ~= "table" then
      if env.log then pcall(env.log, "casino: %s didn't open (%s)", id, tostring(sub)) end
      se("ui.deny")
      if held then W.pointer = eat end
      if was then lobby.refresh() end
      return
    end
    st.sub, st.id, st.back = sub, id, back
    st.openedAt = env.now and env.now() or 0
    W.pointer = sub.pointer and subPointer or nil
    if held then W.pointer = eat end
    se("ui.click")
  end
  W.open, W.leave = open, leave
  -- (a game's way to another of the Casino's screens: Rocket Slots' Prize Center button; back to it after)
  local function prizes()
    local sub = st.sub
    if sub and (st.id == "prizes" or (sub.live and sub.live())) then return end
    open("prizes", st.id)
  end
  ctx.casinoOpen = function(id)
    if id == "prizes" then prizes()
    -- (the Dojo: off the Prize Vault, B back to it)
    elseif id == "dojo" then open("dojo", st.id)
    else open(id) end
  end

  function W.input(input, nav)
    local sub = st.sub
    if tour and tour.active() and not sub then return tour.input(input) end
    if sub then
      if sub.input and sub.input(input, nav) then return true end
      if input:wasPressed("b") then leave() end
      return true
    end
    if input:wasPressed("b") then return false end
    local n = #games
    -- (the directory turns round: down from the last is the first)
    local d = (nav.up or nav.left) and -1 or ((nav.down or nav.right) and 1 or 0)
    if d ~= 0 and n > 1 then
      st.cursor = (st.cursor - 1 + d) % n + 1
      lobby.moved()
      se("ui.move")
    end
    if input:wasPressed("l") and tour then tour.start() return true end
    if input:wasPressed("a") then open(games[st.cursor])
    elseif input:wasPressed("start") then prizes()
    elseif input:wasPressed("select") and makers.cage then open("cage")
    elseif input:wasPressed("r") and makers.cage then open("cage", nil, "ledger") end
    return true
  end

  function W.tap(arg, x, y)
    if tour and tour.active() and not st.sub then return tour.tap(arg) end
    if arg == lobby.MEOWTH and tour and not st.sub then return tour.start() end
    if arg == BACK then return leave() end
    if arg == EXIT then
      se("ui.back")
      if ctx.closeWindow then return ctx.closeWindow() end
      if ctx.done then return ctx.done() end
      return
    end
    if arg == PRIZES then return prizes() end
    local sub = st.sub
    if sub then
      if sub.tap then return sub.tap(arg, x, y) end
      return
    end
    -- (a game's row: chosen; again, it opens)
    if type(arg) == "number" and arg > GAME and arg <= GAME + #games then
      if st.cursor == arg - GAME then return open(games[st.cursor]) end
      st.cursor = arg - GAME
      lobby.moved()
      se("ui.move")
    elseif arg == LAUNCH then open(games[st.cursor])
    elseif arg == CAGE and makers.cage then open("cage")
    elseif arg == LEDGER and makers.cage then open("cage", nil, "ledger") end
  end

  function W.scroll(dy, x, y)
    if st.sub and st.sub.scroll then return st.sub.scroll(dy, x, y) end
    if not st.sub and not (tour and tour.active()) and x and y then return lobby.wheel(dy, (x - K.ox) / K.sc, (y - K.oy) / K.sc) end
  end

  function W.hints()
    local sub = st.sub
    if tour and tour.active() and not sub then return tour.hints() end
    if sub then
      local got = sub.hints and sub.hints()
      if got and #got > 0 then return got end
      return T.list(HINTS.game)
    end
    return T.list(HINTS.lobby)
  end

  function W.close()
    if tour and tour.close then pcall(tour.close) end
    if st.sub and st.sub.close then pcall(st.sub.close) end
    st.sub, st.id, W.pointer = nil, nil, nil
    if env.pmd and env.pmd.release then env.pmd.release() end
  end

  -- ------- drawing (no tables made here)

  local function G() return K.graphics() end

  local RK = Ck.ROCKET
  -- a Rocket Ticket: a gold stub with notched ends
  local function ticket(x, y, s)
    K.col(C.gold)
    K.box("fill", K.R(x, y, s * 1.5, s), s * 0.15)
    local g = G()
    K.col(RK.obsidian)
    g.circle("fill", K.X(x), K.Y(y + s / 2), s * 0.22 * K.sc)
    g.circle("fill", K.X(x + s * 1.5), K.Y(y + s / 2), s * 0.22 * K.sc)
    K.col(C.goldDark)
    K.box("fill", K.R(x + s * 0.45, y + s * 0.2, s * 0.6, s * 0.6), s * 0.1)
  end
  -- the way back: a round pane, an arrow
  -- the way out at the head's left: [< EXIT] in the lobby (the app closes), [< LOBBY] in a game (back to the lobby;
  -- [< VAULT] in the Dojo, opened from there);
  -- a chamfered gunmetal plate, a crimson chevron, the word -> its width
  -- (a screen opened from another goes back to it, and says so: the Dojo to the Vault)
  -- (a phone's is a thumb's height, K.navH, and no wider for it: its parts keep the size WAY gives them)
  local BACK_KEY = { prizes = "casino.toVault" }
  local WAY = 7.4
  local function wayWord() return K.tall() and 4.4 or WAY * 0.5 end
  local function wayW()
    local word = st.sub and T(BACK_KEY[st.back] or "casino.toLobby") or T("casino.exit")
    return K.width(word, wayWord()) + WAY * 1.25 + 3, word
  end
  -- (how much taller the head's parts are than WAY)
  local function headMore() return K.navH(WAY) - WAY end
  local function wayOut(x, y, clock)
    local w, word = wayW()
    local h, fs = K.navH(WAY), wayWord()
    local b = K.R(x, y, w, h)
    local hot = st.wayAt and clock - st.wayAt < 0.15
    K.themeHold(true)
    Ck.chamfer(b, 1.6, hot and RK.crimson or RK.obsidian, 0.95, RK.crimson, 0.95)
    K.col(RK.crimson, 0.9)
    G().rectangle("fill", K.X(x + 0.5), K.Y(y + 1.2), 0.7 * K.sc, (h - 2.4) * K.sc)
    K.chevron(x + WAY * 0.55 + 0.6, y + h / 2, WAY * 0.42, RK.white, -1)
    K.bold(word, x + WAY * 0.95 + 1.4, y + (h - fs * 1.2 * (K.tall() and 1 or K.textScale())) / 2, fs, RK.white)
    K.themeHold(false)
    K.addHit(K.R(x - 1, y - 1, w + 2, h + 2), "win", st.sub and BACK or EXIT)
    return w
  end
  -- a counter in the head: a dark chamfered well, what's in it drawn by the caller
  local function well(x, y, w, h)
    Ck.chamfer(K.R(x, y, w, h), 1.6, RK.obsidian, 0.9, RK.slate, 0.9)
  end
  -- (a long name's two lines, broken at the space nearest its middle: a phone's head has the height for them)
  local function breakAt(s)
    local at, best = nil, nil
    for i = 2, #s - 1 do
      if s:sub(i, i) == " " and (not best or math.abs(i - #s / 2) < best) then at, best = i, math.abs(i - #s / 2) end
    end
    return at
  end
  local line1 = K.textCache(function(s) local at = breakAt(s) return at and s:sub(1, at - 1) or s end)
  local line2 = K.textCache(function(s) local at = breakAt(s) return at and s:sub(at + 1) or "" end)

  -- the head (in the window's title strip's place): a gunmetal bar, hazard trim along its foot; the way out
  -- ([< EXIT] / [< LOBBY]), the Rocket R (the lobby), the name, a badge (the lobby: ROCKET CASINO; a game: LIVE while a
  -- round's on), then at the right the R-Chips and the tickets (the Pokédollars are WoobOS's own, by the clock)
  local function drawHead(x, y, w, clock, dt)
    K.themeHold(true)
    local more = headMore()
    local nh, o = WAY + more, more / 2
    local bar = K.R(x - 1, y + 0.6, w + 2, 9.8 + more)
    Ck.chamfer(bar, 2.2, RK.gunmetal, 0.96, RK.slate, 0.9)
    Ck.hazard(K.R(bar[1] + 3, bar[2] + bar[4] - 1.1, bar[3] * 0.38, 0.8), 0.55)
    K.themeHold(false)
    local tx = x + 0.4 + wayOut(x + 0.4, y + 1.8, clock) + 2.5
    if not st.sub then
      Ck.emblem(tx, y + 1.8 + o, 7.4, clock)
      tx = tx + 9.6
    end
    -- (the right: the tickets, the R-Chips)
    K.themeHold(true)
    local tickets = Cs.tickets()
    local tt = numText(tickets)
    local tw = K.width(tt, 4.2) + 10.5
    local tb = K.R(x + w - tw, y + 1.8, tw, nh)
    well(tb[1], tb[2], tw, nh)
    ticket(tb[1] + 2.2, tb[2] + 2.3 + o, 2.9)
    K.text(tt, tb[1] + 7.6, tb[2] + 1.4 + o, 4.2, C.gold)
    if st.id ~= "prizes" and not (st.sub and st.sub.live and st.sub.live()) then K.addHit(tb, "win", PRIZES) end
    local s = session()
    st.bal = Ck.roll(st.bal, Cs.money(s), dt)
    local shown = floor(st.bal + 0.5)
    local mw = Ck.moneyW(shown, 4.6) + 6
    local mb = K.R(tb[1] - 2 - mw, y + 1.8, mw, nh)
    well(mb[1], mb[2], mw, nh)
    Ck.money(shown, mb[1] + mb[3] - 3, mb[2] + 1.2 + o, 4.6, RK.amber, "right")
    -- (where the R-Chips are: Meowth's welcome lights them)
    local cr = st.chipsR
    cr[1], cr[2], cr[3], cr[4] = mb[1], mb[2], mb[3], mb[4]
    local left = mb[1]
    -- (the name, the badge)
    local room = left - 3 - tx
    local title = st.sub and T(nameKey[st.id]) or T("casino.title")
    local live = st.sub and st.sub.live and st.sub.live() or false
    local badge
    if not st.sub then badge = T("casino.badge") elseif live then badge = T("casino.live") end
    local bw = badge and K.width(badge, 2.8) + (live and 7 or 4.5) or 0
    local second = more > 0 and K.width(title, 5) * 1.04 > room and line2(title) or ""
    if room > 16 and second ~= "" then
      -- (a phone: a name too long for its room on two lines, the badge left to the game's own signs)
      local first = line1(title)
      local fs = min(K.fit(first, 4.4, room * 0.96), K.fit(second, 4.4, room * 0.96))
      local mid = y + 1.8 + nh / 2
      K.bold(first, tx, mid - 3 - fs * 0.6, fs, RK.white)
      K.bold(second, tx, mid + 3 - fs * 0.6, fs, RK.white)
    elseif room > 16 then
      local fs = K.fit(title, 5.6, max(10, room - (room - bw > 40 and bw + 3 or 0)))
      -- (K.fit stops at a floor: a narrow phone's goes on to the room there is)
      for _ = 1, 3 do
        local tw = K.boldWidth(title, fs)
        if tw <= room then break end
        fs = fs * room / tw
      end
      K.bold(title, tx, y + 5.5 + o - fs * 0.62, fs, RK.white)
      local nx = tx + K.width(title, fs) + 3
      if badge and nx + bw <= left - 2 then
        local bb = K.R(nx, y + 3.2 + o, bw, 4.4)
        if live then
          Ck.chamfer(bb, 1.2, RK.crimson, 0.9)
          K.col(RK.green, floor(clock * 2) % 2 == 0 and 1 or 0.3)
          G().circle("fill", K.X(bb[1] + 2.4), K.Y(bb[2] + bb[4] / 2), 0.95 * K.sc)
          K.bold(badge, bb[1] + 4.4, bb[2] + 0.55, 2.8, RK.white)
        else
          Ck.chamfer(bb, 1.2, RK.obsidian, 0.8, RK.slate, 0.9)
          K.bold(badge, bb[1], bb[2] + 0.55, 2.8, RK.ash, "center", bw)
        end
      end
    end
    K.themeHold(false)
  end

  function W.draw(body, clock, portrait)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local dt = st.lastT and max(0, min(0.1, clock - st.lastT)) or 0
    st.lastT = clock
    local sub = st.sub
    st.clip = body
    if sub and sub.ownHead then
      -- (Volt Switch Slots: its own stage and head, which leaves the way back's room at its left: ctx.casinoWayW)
      ctx.casinoWayW = wayW()
      sub.draw(body, clock, portrait)
      K.scissor(body)
      wayOut(x + 3, y + 2, clock)
    else
      K.themeHold(true)
      Ck.stage(body, clock, sub and sub.look or Ck.STAGE.lobby)
      K.themeHold(false)
      Ck.accent(sub and sub.look or Ck.STAGE.lobby)
      drawHead(x + 3, y, w - 6, clock, dt)
      local head = HEAD + headMore()
      local inner = K.R(x + 3, y + head, w - 6, h - head - 3)
      if sub then
        sub.draw(inner, clock, portrait)
        K.scissor(body)
      else
        lobby.draw(inner[1], inner[2], inner[3], inner[4], clock, portrait)
        if tour then
          tour.first()
          tour.draw(body, clock)
        end
      end
    end
    -- (a game opening or closing: the stage dips to black a moment)
    local since = (env.now and env.now() or 0) - st.openedAt
    if since >= 0 and since < 0.22 then
      K.col(C.black, 0.7 * (1 - since / 0.22))
      K.box("fill", body, 0)
    end
    K.scissor(body)
  end

  -- (opened at a game: a notification's tap, a test)
  local resume = ctx.resume and ctx.resume.state
  if type(resume) == "table" and resume.game and makers[resume.game] then open(resume.game) end
  return W
end
