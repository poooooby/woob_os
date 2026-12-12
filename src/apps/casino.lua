-- The Casino: Team Rocket's tables behind one door (the app that was Rocket Slots; its id is still "slots", so
-- the player's home screen, the App Store and the Kanto Gear tile keep it). A lobby of games -- Rocket Slots,
-- Roulette, Blackjack, Texas Hold'em, Rapidash Racing, Live Fights -- and the game chosen, hosted inside this
-- window: each is a window of its own (the app contract's: draw / input / tap / scroll / pointer / hints /
-- close), made by env.casinoGames[id](ctx, env) when it's opened and closed when the player goes back. The
-- lobby itself is drawn by src/apps/casino_lobby.lua (env.casinoLobby): the games' doors, the ticker, the lights.
--
-- What the host does for a game: the dark stage (the game's `look`, a Ck.STAGE), the game's colour as the kit's
-- accent (Ck.accent: its tabs, plates and chosen rows take it), the head (the way back, the game's name on a
-- lit sign whose bulbs race while the game's `live()` says a round is on, the balance and the Rocket Tickets)
-- and the body under it handed to its draw. Rocket Slots has
-- a head of its own (`ownHead`): it gets the whole body and only the way back is drawn over its corner. A B
-- the game doesn't use goes back to the lobby; the lobby's B closes the app. The Prize Center
-- (src/apps/casino_prizes.lua, env.casinoGames.prizes) is hosted the same way but isn't a door: START, the tickets,
-- its button by the ticker (the pad's place after the doors) and a game's own way to it (ctx.casinoOpen("prizes"):
-- Rocket Slots' button) open it, and its B goes back to where it was opened from.
--   buttons  the lobby: the pad a game (down from the last row: the Prize Center), A play, START the Prize Center,
--            B close
--   touch    a game's tile; the tickets or the Prize Center's button; the round arrow for the way back
--
--   window(ctx, env) -> win (src/apps.lua)   env.casino (Cs), env.casinoGames, env.casinoKit, env.pmd
-- Hit args 9000..9199 are the host's: a game's own stay under 9000.

local floor, max, min, sin, cos, abs, pi = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi

local HEAD = 11
local GAME, BACK, PRIZES = 9000, 9100, 9101
local SOUNDS = { { 4, { "SE_SELECT", "SE_FAILURE" } } }
local HINTS = {
  lobby = { { "A", "hint.play" }, { "START", "hint.prizes" }, { "B", "hint.close" } },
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
  local makers = env.casinoGames or {}
  local W = { title = "Casino", pad = true }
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
  local st = { cursor = 1, sub = nil, id = nil, back = nil, cols = 3, openedAt = -10, bal = nil, lastT = nil, toast = nil,
               prizeShown = false }
  W.state = st
  local nameKey, tagKey = {}, {}
  for _, id in ipairs(games) do nameKey[id], tagKey[id] = "casino.game." .. id, "casino.tag." .. id end
  nameKey.prizes = "casino.game.prizes"
  local numText = K.textCache(function(n) return tostring(n) end)
  local lobby = env.casinoLobby(env, Ck, Cs, st, games, nameKey, tagKey)

  local open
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
      W.pointer = st.sub and st.sub.pointer and subPointer or nil
    end
    return true
  end
  local function letGo(sub)
    if not st.down then return false end
    if sub and sub.pointer then pcall(sub.pointer, "cancelled", 0, 0, st.down) end
    return true
  end
  local function leave()
    local sub, back = st.sub, st.back
    local held = letGo(sub)
    st.sub, st.id, st.back, W.pointer = nil, nil, nil, nil
    if held then W.pointer = eat end
    if sub and sub.close then pcall(sub.close) end
    -- (the Prize Center opened from a game: back to that game)
    if back and makers[back] then return open(back) end
    lobby.refresh()
    st.openedAt = env.now and env.now() or 0
    se("SE_SELECT")
  end
  -- (back: the game to go back to when this one is left, the Prize Center's; the one open now is closed first)
  function open(id, back)
    local make = makers[id]
    if not make then return end
    local was = st.sub
    local held = letGo(was)
    if was then
      st.sub, st.id, W.pointer = nil, nil, nil
      if was.close then pcall(was.close) end
    end
    local ok, sub = pcall(make, ctx, env)
    if not ok or type(sub) ~= "table" then
      if env.log then pcall(env.log, "casino: %s didn't open (%s)", id, tostring(sub)) end
      se("SE_FAILURE")
      if held then W.pointer = eat end
      if was then lobby.refresh() end
      return
    end
    st.sub, st.id, st.back = sub, id, back
    st.openedAt = env.now and env.now() or 0
    if sub.pointer then W.pointer = subPointer end
    if held then W.pointer = eat end
    se("SE_SELECT")
  end
  W.open, W.leave = open, leave
  -- (a game's way to another of the Casino's screens: Rocket Slots' Prize Center button; back to it after)
  local function prizes()
    local sub = st.sub
    if sub and (st.id == "prizes" or (sub.live and sub.live())) then return end
    open("prizes", st.id)
  end
  ctx.casinoOpen = function(id)
    if id == "prizes" then prizes() else open(id) end
  end

  function W.input(input, nav)
    local sub = st.sub
    if sub then
      if sub.input and sub.input(input, nav) then return true end
      if input:wasPressed("b") then leave() end
      return true
    end
    if input:wasPressed("b") then return false end
    local n, cols = #games, max(1, st.cols)
    local c = st.cursor
    -- (the Prize Center's button: the place after the doors, down from the last row)
    if c > n then
      if nav.up then c = n end
    elseif nav.left then c = c - 1
    elseif nav.right then c = c + 1
    elseif nav.up then c = c - cols
    elseif nav.down then
      c = c + cols
      if c > n then c = (st.prizeShown and floor((st.cursor - 1) / cols) == floor((n - 1) / cols)) and n + 1 or st.cursor end
    end
    if c ~= st.cursor and c >= 1 and (c <= n or (c == n + 1 and st.prizeShown and nav.down)) then
      st.cursor = c
      lobby.moved()
      se("SE_SELECT")
    end
    if input:wasPressed("a") then
      if st.cursor > n then prizes() else open(games[st.cursor]) end
    elseif input:wasPressed("start") then prizes() end
    return true
  end

  function W.tap(arg, x, y)
    if arg == BACK then return leave() end
    if arg == PRIZES then return prizes() end
    local sub = st.sub
    if sub then
      if sub.tap then return sub.tap(arg, x, y) end
      return
    end
    if type(arg) == "number" and arg > GAME and arg <= GAME + #games then
      st.cursor = arg - GAME
      open(games[st.cursor])
    end
  end

  function W.scroll(dy, x, y)
    if st.sub and st.sub.scroll then return st.sub.scroll(dy, x, y) end
  end

  function W.hints()
    local sub = st.sub
    if sub then
      local got = sub.hints and sub.hints()
      if got and #got > 0 then return got end
      return T.list(HINTS.game)
    end
    return T.list(HINTS.lobby)
  end

  function W.close()
    if st.sub and st.sub.close then pcall(st.sub.close) end
    st.sub, st.id, W.pointer = nil, nil, nil
    if env.pmd and env.pmd.release then env.pmd.release() end
  end

  -- ------- drawing (no tables made here)

  local function G() return K.graphics() end

  -- a Rocket Ticket: a gold stub with notched ends
  local function ticket(x, y, s)
    K.col(C.gold)
    K.box("fill", K.R(x, y, s * 1.5, s), s * 0.15)
    local g = G()
    K.col(C.bg)
    g.circle("fill", K.X(x), K.Y(y + s / 2), s * 0.22 * K.sc)
    g.circle("fill", K.X(x + s * 1.5), K.Y(y + s / 2), s * 0.22 * K.sc)
    K.col(C.goldDark)
    K.box("fill", K.R(x + s * 0.45, y + s * 0.2, s * 0.6, s * 0.6), s * 0.1)
  end
  -- the way back: a round pane, an arrow
  local function backChip(x, y, d, clock)
    local g = G()
    K.themeHold(true)
    K.col(C.smoke, 0.92)
    g.circle("fill", K.X(x + d / 2), K.Y(y + d / 2), d / 2 * K.sc)
    K.col(C.gold, 0.9)
    g.setLineWidth(max(1, 0.4 * K.sc))
    g.circle("line", K.X(x + d / 2), K.Y(y + d / 2), d / 2 * K.sc)
    K.chevron(x + d / 2 - 0.3, y + d / 2, d * 0.5, C.gold, -1)
    K.themeHold(false)
    K.addHit(K.R(x - 1.5, y - 1.5, d + 3, d + 3), "win", BACK)
  end

  -- the head: the Rocket R (the lobby) or the way back, the name, the balance and the tickets
  local function drawHead(x, y, w, clock, dt)
    local tx = x + 11
    if st.sub then
      backChip(x, y + 1.5, 8, clock)
    else
      K.themeHold(true)
      K.grad(K.R(x, y + 1.5, 8, 8), 2, C.goldTop, C.goldDark)
      K.bold("R", x, y + 2.4, 5.4, C.red, "center", 8)
      Ck.glaze(K.R(x, y + 1.5, 8, 8), 2)
      K.themeHold(false)
    end
    -- (the right: the tickets, then the balance, each in a well)
    local tickets = Cs.tickets()
    local tt = numText(tickets)
    local tw = K.width(tt, 4.6) + 12
    local tb = K.R(x + w - tw, y + 1.5, tw, 8)
    Ck.well(tb, 2.4)
    ticket(tb[1] + 2.4, tb[2] + 2.4, 3.2)
    K.text(tt, tb[1] + 9, tb[2] + 1.5, 4.6, C.gold)
    if st.id ~= "prizes" and not (st.sub and st.sub.live and st.sub.live()) then K.addHit(tb, "win", PRIZES) end
    local money = Cs.money(session())
    st.bal = Ck.roll(st.bal, money, dt)
    local shown = floor(st.bal + 0.5)
    local mw = Ck.moneyW(shown, 4.6) + 6
    local mb = K.R(tb[1] - 2 - mw, y + 1.5, mw, 8)
    Ck.well(mb, 2.4)
    Ck.money(shown, mb[1] + mb[3] - 3, mb[2] + 1.5, 4.6, C.text, "right")
    local room = mb[1] - 3 - tx
    local title = st.sub and T(nameKey[st.id]) or T("casino.title")
    if room > 20 then
      local sub = st.sub
      Ck.sign(title, tx, y + 1.1, room, 8.8, clock, sub and sub.look or Ck.STAGE.lobby, sub and sub.live and sub.live() or false)
    end
  end

  function W.draw(body, clock, portrait)
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local dt = st.lastT and max(0, min(0.1, clock - st.lastT)) or 0
    st.lastT = clock
    local sub = st.sub
    st.clip = body
    if sub and sub.ownHead then
      -- (Rocket Slots: its own stage and head; the way back over its corner's R)
      sub.draw(body, clock, portrait)
      K.scissor(body)
      backChip(x + 3, y + 2, 8, clock)
    else
      K.themeHold(true)
      Ck.stage(body, clock, sub and sub.look or Ck.STAGE.lobby)
      K.themeHold(false)
      Ck.accent(sub and sub.look or Ck.STAGE.lobby)
      drawHead(x + 3, y, w - 6, clock, dt)
      local inner = K.R(x + 3, y + HEAD, w - 6, h - HEAD - 3)
      if sub then
        sub.draw(inner, clock, portrait)
        K.scissor(body)
      else
        lobby.draw(inner[1], inner[2], inner[3], inner[4], clock, portrait)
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
