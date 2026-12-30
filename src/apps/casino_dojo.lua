-- The Dojo: R//OCKET.EXE's training hall, next door to the Prize Vault (its glove plate, or SELECT there; B comes
-- back). A party Pokémon's effort trained for R-Chips (the rules and the trade are src/dojo.lua's: Dj). Its sensei is
-- Hitmonchan.
--
-- The show: a dojo.
--   The hall    warm wooden walls of planks, two shoji screens lit from behind (their lattice, the paper's glow), a
--               hanging scroll (a red sun, brush strokes), Team Rocket's banner, a heavy beam with paper lanterns
--               swaying on it; tatami on the floor, a pool of light under the bag.
--   The bag     red leather on a chain from the beam: stitched bands, a white tape band, a brass ring at its foot. It
--               swings on a spring when struck and gives where the fist lands; a star of impact, dust off the mats.
--   The trainee the chosen Pokémon at the bag's left: its Bone Club fighter's sprite, its Attack on every punch (else
--               its picture, stepping in).
--   The sensei  Hitmonchan (the host kit, src/apps/casino_host.lua) at the right, under a crimson SENSEI sign: a hello, a
--               word for the Pokémon chosen, a shout on every set, a cheer at a full stat, a frown at no chips; he throws
--               an uppercut into the bag himself to wipe a Pokémon's training; tapped, he answers.
-- The rest after the Cage (src/apps/casino_cage.lua): wide, a booth at the left (the hall in a brass frame, his line in
-- a panel under it with his face); upright, the hall on top with his line in it.
--   The party   framed cubbies, a crimson thumb gliding to the chosen one, a sliver under each of its effort spent.
--   The stats   a pane of rows: a tab in the stat's colour, a bar to 252 marked in quarters with a brass notch, the
--               chosen pack's points pulsing over it, the number; Reset at the foot. The chosen row in brass, gliding.
--   The stand   the Pokémon's name and level; the effort gauge (a ring of each stat's share in its colour, the pack's
--               points pulsing at its end, the total in the middle: x / 510 on Gen 3); the stat now > after, the packs'
--               crimson track (+10, +50, MAX), the cost, the red TRAIN button -- or, on Reset's row, what it does and
--               RESET, then CONFIRM in a pulsing brass ring. Tall beside the stats, or a strip under them.
--   Training    the trainee punches the bag a set (two to eight), each punch's points flying off it in the stat's
--               colour, the bar and the ring filling with them, the head's R-Chips rolling down; the whole set's
--               "+n Stat" at the end. A refusal: the track and his panel shake, a crimson plate says why.
--   buttons  ^ v a stat (then Reset), < > the pack, L R the Pokémon, A train (Reset: A twice), B back to the Vault
--   touch    a Pokémon, a stat's row or Reset's (chosen), a pack (chosen), TRAIN / RESET (Reset: twice), Hitmonchan
--
--   window(ctx, env) -> win (hosted by src/apps/casino.lua; env.dojo the model, env.casinoHs the host kit)
--   win.state: mon, row, pack, armAt, note / noteTone ; win._test: mv, L, host
-- Hit args 6000.. (6000 + a Pokémon, 6100 + a stat's row, 6200 + a pack, 6250 the button, 6300 Reset's row, 6301
-- Hitmonchan). Every sound it plays is queued as it opens. Nothing in a draw makes a table, a closure or a string:
-- words are made when they change.

local floor, max, min, sin, cos, abs, pi = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi

local SOUNDS = { { 2, { "SE_M_COMET_PUNCH", "SE_M_MEGA_KICK", "SE_FAILURE" } }, { 3, { "SE_M_STAT_INCREASE", "SE_SUCCESS" } } }
local PARTY, ROW, PACK, RESET, SENSEI, DO = 6000, 6100, 6200, 6300, 6301, 6250
local SENSEI_KEY = "hitmonchan"
local HINTS = { { "^ v", "hint.choose" }, { "< >", "hint.pack" }, { "L R", "hint.mon" }, { "A", "hint.train" },
                { "B", "hint.back" } }
local ARM_T = 3.2        -- seconds Reset stays armed
local NOTE_T = 2.6       -- seconds the card's plate stays
local GAP = 0.17         -- seconds between punches
local LIVE_T = 0.6       -- the head's LIVE past a set's last punch
-- a set's punches by its points
local function punchesFor(n) return n >= 100 and 8 or (n >= 50 and 5 or (n >= 20 and 3 or 2)) end
-- the stats' colours (by Dj.STATS' id)
local STAT_C = {
  hp = { 255, 96, 96 }, atk = { 250, 160, 90 }, def = { 250, 214, 92 }, spa = { 110, 164, 255 }, spd = { 130, 214, 120 },
  spe = { 250, 120, 178 }, spc = { 150, 140, 255 },
}
-- the hall's colours (held in every theme)
local D = {
  wallTop = { 104, 60, 32 }, wallFoot = { 62, 34, 18 }, plank = { 40, 20, 10 }, grain = { 150, 96, 54 },
  beam = { 46, 24, 12 }, beamHi = { 112, 66, 34 }, beamLo = { 26, 12, 6 },
  paper = { 255, 238, 200 }, paperLo = { 226, 194, 140 }, lattice = { 58, 30, 14 }, glowW = { 255, 210, 140 },
  tatami = { 190, 178, 112 }, tatamiLo = { 150, 138, 82 }, tatamiHi = { 214, 204, 140 }, heri = { 40, 46, 30 },
  floorFoot = { 52, 40, 22 },
  brassTop = { 255, 222, 132 }, brass = { 216, 164, 62 }, brassFoot = { 128, 82, 22 },
  scroll = { 244, 230, 196 }, rod = { 70, 34, 16 }, ink = { 30, 20, 16 }, sun = { 214, 40, 40 },
  banner = { 150, 18, 30 }, bannerHi = { 200, 40, 52 },
  leather = { 172, 28, 34 }, leatherHi = { 226, 78, 72 }, leatherLo = { 104, 12, 20 }, band = { 70, 14, 16 },
  tape = { 240, 236, 226 }, stitch = { 250, 214, 160 }, brass = { 224, 170, 66 }, brassLo = { 120, 80, 24 },
  chain = { 150, 156, 170 }, chainLo = { 70, 74, 86 },
  lantern = { 232, 70, 46 }, lanternHi = { 255, 176, 110 }, light = { 255, 196, 110 },
  card = { 30, 24, 22 }, cardHi = { 60, 44, 36 }, well = { 14, 11, 10 },
}

local NO_T = setmetatable({ list = function(l) return l end, f = string.format }, { __call = function(_, k) return k end })

return function(ctx, env)
  local K, Dj, Cs, T = env.K, env.dojo, env.casino, env.T or NO_T
  local Ck = env.ck
  if not Ck and env.casinoKit then
    Ck = env.casinoKit(env)
    env.ck = Ck
  end
  local C, RK = Ck.C, Ck.ROCKET
  local Hs = env.casinoHs
  if not Hs and env.casinoHost then
    Hs = env.casinoHost(env, Ck)
    env.casinoHs = Hs
  end
  local W = { title = "Dojo", look = Ck.STAGE.dojo or Ck.STAGE.lobby }
  local function session() return ctx.session or (env.session and env.session()) end
  local function now() return env.now and env.now() or 0 end
  local se = Ck.se
  if env.prewarm then
    for _, group in ipairs(SOUNDS) do pcall(env.prewarm, group[2], group[1]) end
  end
  local function G() return K.graphics() end
  local function upper(s) return K.upper and K.upper(s) or tostring(s):upper() end
  local STATS = Dj.STATS
  local NS = #STATS
  local numText = K.textCache(function(n) return tostring(n) end)
  local plusText = K.textCache(function(n) return "+" .. tostring(n) end)
  local capText = K.textCache(function(n) return tostring(n) .. " / " .. tostring(Dj.TOTAL or 0) end)
  -- (words made once)
  local LABEL, LABEL_UP, TRAIN_UP = {}, {}, {}
  for i, stat in ipairs(STATS) do
    LABEL[i] = T(stat.label)
    LABEL_UP[i] = upper(LABEL[i])
    TRAIN_UP[i] = upper(T.f("dojo.train", LABEL[i]))
  end
  local MAX_W, RESET_W, AGAIN_W = upper(T("dojo.max")), upper(T("dojo.reset")), upper(T("dojo.again"))
  local EFFORT_W = upper(T(Dj.TOTAL and "dojo.evs" or "dojo.effort"))
  local FULL_W, EGG_W = upper(T("dojo.full")), T("dojo.egg")
  local COST_W, INFO_W, SENSEI_W = T("dojo.cost"), T("dojo.resetInfo"), upper(T("dojo.sensei"))
  local TRAIN_W, CONFIRM_W = upper(T("hint.train")), upper(T("cage.confirm"))
  local OF_TOTAL = "/ " .. tostring(Dj.TOTAL or 0)
  local host = Hs and Hs.new({ key = SENSEI_KEY, words = "host.dojo", name = "host.name.hitmonchan", idle = { 15, 26 } }) or nil

  local st = {
    mon = 1, row = 2, pack = 1, armAt = -10, note = nil, noteAt = -10, noteTone = "ok", denyAt = -10, denyPack = 0,
    -- (a set: when it began, its punches, its points, the stat, the points before; done: punches landed)
    showAt = -10, showHits = 0, showN = 0, showStat = 0, showFrom = 0, showDone = 0, showFlip = false,
    resetAt = -10, openedAt = now(),
  }
  W.state = st
  -- the party as the card shows it (made on open and after each set)
  local party = {}
  -- the motion: the party frame and the stat frame gliding, the bars easing, the bag's swing, the trainee's step in,
  -- the floats (a fixed pool: words made when they fly)
  local mv = { lastT = false, dt = 0, monX = false, rowY = false, bar = {}, ang = 0, vel = 0, dent = 0, dentAt = -10,
               lunge = -10, star = -10, side = -1, packAt = -10 }
  for i = 1, NS do mv.bar[i] = false end
  local FLOATS = 10
  local float = {}
  for i = 1, FLOATS do float[i] = { t = -10, text = "", c = STAT_C.atk, big = false, dx = 0 } end
  local fNext = 1
  -- the layout, filled each frame (numbers): the bag's face, the trainee's, the sensei's
  local L = { bagX = 0, bagY = 0, bagW = 0, bagH = 0, tx = 0, foot = 0, sx = 0, sfoot = 0, px = 0.3, drawn = false }
  W._test = { mv = mv, L = L, host = host, party = party }

  -- ------- the party, the chosen one

  local function build()
    local s = session()
    local list = Dj.party(s)
    for i = #party, 1, -1 do party[i] = nil end
    for i, mon in ipairs(list) do
      local ok, info = pcall(env.bx and env.bx.info, mon, T)
      info = ok and info or nil
      party[i] = { mon = mon, name = info and info.name or "?", levelT = info and info.levelText or "",
                   sp = info and info.species or mon.species, egg = info and info.egg == true }
      -- (its fighter's sprite, when Bone Club has one: it punches the bag for real)
      local dex = not party[i].egg and Cs.dexOf and Cs.dexOf(party[i].sp)
      local key = dex and tostring(dex)
      party[i].key = (key and Ck.has(key, "Attack")) and key or nil
    end
    st.mon = max(1, min(#party, st.mon))
  end
  local function chosen() return party[st.mon] end
  local function say(event, face, prio, ...)
    if host then Hs.say(host, event, face, prio, ...) end
  end
  local function note(text, tone)
    st.note, st.noteAt, st.noteTone = text, now(), tone or "ok"
  end
  local function chooseMon(i)
    if i < 1 or i > #party or i == st.mon then return end
    st.mon, st.armAt = i, -10
    se("ui.move")
    local p = chosen()
    if p.egg then say("egg", "Surprised", 2) else say("pick", "Normal", 2, p.name) end
  end
  local function chooseRow(r)
    r = max(1, min(NS + 1, r))
    if r == st.row then return end
    st.row = r
    if r ~= NS + 1 then st.armAt = -10 end
    se("ui.move")
  end

  -- a pack's points and price for the chosen stat
  local function quote(k)
    local p = chosen()
    if not p or st.row > NS then return 0, 0 end
    return Dj.quote(p.mon, st.row, Dj.PACKS[k])
  end

  local function refuse(why, k)
    st.denyAt, st.denyPack = now(), k or 0
    se("SE_FAILURE")
    note(T("reason.dojo." .. tostring(why)), "no")
    local p = chosen()
    local name = p and p.name or "?"
    if why == "chips" then say("poor", "Angry", 3)
    elseif why == "full" then say("full", "Normal", 2, name)
    elseif why == "capped" then say("capped", "Sigh", 2, name)
    elseif why == "egg" then say("egg", "Surprised", 2)
    elseif why == "empty" then say("empty", "Normal", 2, name) end
  end

  local function train(k)
    local p = chosen()
    if not p or st.row > NS then return end
    st.pack = k
    local i = st.row
    local from = Dj.points(p.mon, i)
    local ok, n = Dj.train(session(), p.mon, i, Dj.PACKS[k])
    if not ok then return refuse(n, k) end
    -- (the set: its punches, its points shared out over them, the whole as the last float)
    local t = now()
    st.showAt, st.showHits, st.showN, st.showStat, st.showFrom, st.showDone = t, punchesFor(n), n, i, from, 0
    local each = floor(n / st.showHits)
    for h = 1, st.showHits do
      local f = float[(fNext + h - 2) % FLOATS + 1]
      f.text = plusText(h < st.showHits and each or n - each * (st.showHits - 1))
    end
    note(T.f("dojo.trained", n, LABEL[i]), "ok")
    st.armAt = -10
    se("ui.money")
    local full = Dj.room(p.mon, i) == 0 and Dj.points(p.mon, i) >= Dj.CAP
    if Dj.PACKS[k] == "max" or full then
      say("max", "Joyous", 3, p.name)
      if host then Hs.act(host, "Double", true) end
    elseif n >= 50 then
      say("big", "Shouting", 3, p.name)
      if host then Hs.act(host, "Charge", true) end
    else
      say("train", "Determined", 2, p.name)
      if host then Hs.act(host, "Charge", true) end
    end
    build()
  end

  local function reset()
    local p = chosen()
    if not p then return end
    local t = now()
    if p.egg then return refuse("egg") end
    if not Dj.resetCost(p.mon) then return refuse("empty") end
    if t - st.armAt > ARM_T then
      -- (the first press: armed; Hitmonchan asks)
      st.armAt = t
      se("ui.option")
      say("resetAsk", "Worried", 3, p.name)
      return
    end
    local ok, why = Dj.reset(session(), p.mon)
    st.armAt = -10
    if not ok then return refuse(why) end
    st.resetAt, st.showHits, st.showN = t, 0, 0
    note(T("dojo.wiped"), "ok")
    se("ui.money")
    say("reset", "Determined", 3, p.name)
    if host then Hs.act(host, "Uppercut", true) end
    build()
  end

  local function act()
    if st.row > NS then return reset() end
    return train(st.pack)
  end

  -- ------- buttons and touch

  function W.input(input, nav)
    if host then Hs.tick(host) end
    if input:wasPressed("b") then return false end
    if nav.up then chooseRow(st.row - 1)
    elseif nav.down then chooseRow(st.row + 1)
    elseif (nav.left or nav.right) and st.row <= NS then
      local k = max(1, min(#Dj.PACKS, st.pack + (nav.left and -1 or 1)))
      if k ~= st.pack then
        st.pack, mv.packAt = k, now()
        se("ui.move")
      end
    end
    if input:wasPressed("l") then chooseMon(st.mon - 1)
    elseif input:wasPressed("r") then chooseMon(st.mon + 1) end
    if input:wasPressed("a") then act() end
    return true
  end

  function W.tap(arg)
    if type(arg) ~= "number" then return end
    if arg == SENSEI then
      if host then Hs.act(host, "Hop", true) end
      se("ui.click")
      return say("poke", "Happy", 2)
    end
    if arg == DO then return act() end
    if arg == RESET then return chooseRow(NS + 1) end
    if arg > PARTY and arg <= PARTY + #party then return chooseMon(arg - PARTY) end
    if arg > ROW and arg <= ROW + NS then return chooseRow(arg - ROW) end
    if arg > PACK and arg <= PACK + #Dj.PACKS then
      if st.row > NS then st.row = 1 end
      if st.pack ~= arg - PACK then
        st.pack, mv.packAt = arg - PACK, now()
        se("ui.move")
      end
    end
  end

  function W.hints() return T.list(HINTS) end
  function W.live() return now() - st.showAt < st.showHits * GAP + LIVE_T or now() - st.resetAt < 1.2 end
  function W.close() end

  -- ------- drawing (no tables made here)

  -- (a clip inside the window's own: the scissor narrowed, then put back -- K.clip's pop would drop the window's)
  local clip = { x = false, y = 0, w = 0, h = 0, on = false }
  local function clipTo(x, y, w, h)
    local g = G()
    clip.on = false
    if not (g.getScissor and g.intersectScissor) then return end
    clip.x, clip.y, clip.w, clip.h = g.getScissor()
    clip.on = true
    g.intersectScissor(K.X(x), K.Y(y), max(0, w * K.sc), max(0, h * K.sc))
  end
  local function unclip()
    if not clip.on then return end
    clip.on = false
    local g = G()
    if clip.x then g.setScissor(clip.x, clip.y, clip.w, clip.h) else g.setScissor() end
  end
  -- a small text's size made to fit a width (K.fit stops short of the small print)
  local function fitS(text, size, w)
    -- (measured again: a phone's small words are lifted, so they don't shrink evenly)
    for _ = 1, 6 do
      local tw = K.width(text, size)
      if tw <= w + 0.05 or tw <= 0 then break end
      size = size * w / tw
    end
    return size
  end
  local function grad(x, y, w, h, top, foot, a)
    K.grad(K.R(x, y, w, h), 0, top, foot, a)
  end
  local function rect(c, a, x, y, w, h)
    K.col(c, a)
    G().rectangle("fill", K.X(x), K.Y(y), w * K.sc, h * K.sc)
  end

  -- a shoji screen: its frame, the lit paper, the lattice
  local function shoji(x, y, w, h, clock)
    local g = G()
    rect(D.lattice, 1, x - 0.8, y - 0.8, w + 1.6, h + 1.6)
    grad(x, y, w, h, D.paper, D.paperLo, 1)
    Ck.glow(x + w / 2, y + h * 0.45, w * 0.7, h * 0.6, D.glowW, 0.16 + 0.03 * sin(clock * 1.3))
    K.col(D.lattice, 0.85)
    local lw = max(1, 0.45 * K.sc)
    for c = 1, 2 do g.rectangle("fill", K.X(x + w * c / 3) - lw / 2, K.Y(y), lw, h * K.sc) end
    for r = 1, 3 do g.rectangle("fill", K.X(x), K.Y(y + h * r / 4) - lw / 2, w * K.sc, lw) end
    -- (the bottom panel solid wood: a kick plate)
    rect(D.lattice, 0.9, x, y + h * 0.8, w, h * 0.2)
    rect(D.grain, 0.35, x, y + h * 0.8, w, 0.3)
  end

  -- the hanging scroll: rods, paper, a red sun, three brush strokes
  local function scroll(cx, y, w, h)
    local g = G()
    local x = cx - w / 2
    K.col(C.black, 0.25)
    g.rectangle("fill", K.X(x + 0.6), K.Y(y + 0.8), w * K.sc, h * K.sc)
    grad(x, y, w, h, D.scroll, D.paperLo, 1)
    rect(D.rod, 1, x - 0.8, y - 0.8, w + 1.6, 1.2)
    rect(D.rod, 1, x - 0.6, y + h - 0.3, w + 1.2, 1.1)
    K.col(D.sun, 0.9)
    g.circle("fill", K.X(cx), K.Y(y + h * 0.3), w * 0.28 * K.sc)
    K.col(D.ink, 0.88)
    g.setLineWidth(max(1, w * 0.08 * K.sc))
    g.line(K.X(cx - w * 0.14), K.Y(y + h * 0.55), K.X(cx + w * 0.12), K.Y(y + h * 0.6))
    g.line(K.X(cx), K.Y(y + h * 0.5), K.X(cx - w * 0.02), K.Y(y + h * 0.86))
    g.line(K.X(cx - w * 0.16), K.Y(y + h * 0.74), K.X(cx + w * 0.16), K.Y(y + h * 0.7))
    -- (its cord to the nail)
    K.col(D.rod, 0.9)
    g.setLineWidth(max(1, 0.25 * K.sc))
    g.line(K.X(x), K.Y(y - 0.6), K.X(cx), K.Y(y - 3), K.X(x + w), K.Y(y - 0.6))
  end

  -- Team Rocket's banner: crimson cloth with a swallowtail, the R in white
  local function banner(cx, y, w, h)
    local g = G()
    local x = cx - w / 2
    K.col(C.black, 0.25)
    g.rectangle("fill", K.X(x + 0.6), K.Y(y + 0.8), w * K.sc, h * K.sc)
    K.col(D.banner)
    g.polygon("fill", K.X(x), K.Y(y), K.X(x + w), K.Y(y), K.X(x + w), K.Y(y + h), K.X(cx), K.Y(y + h - w * 0.35),
      K.X(x), K.Y(y + h))
    rect(D.bannerHi, 0.55, x, y, w * 0.18, h - w * 0.2)
    rect(D.rod, 1, x - 0.8, y - 0.8, w + 1.6, 1.2)
    local fs = min(w * 0.72, h * 0.4)
    K.bold("R", x, y + h * 0.18, fs, C.white, "center", w)
  end

  -- a paper lantern hanging from the beam, swaying, lit
  local function lantern(cx, top, s, clock, phase)
    local g = G()
    local sway = sin(clock * 1.1 + phase) * 0.06
    local cy = top + s * 1.2
    local lx = cx + sin(sway) * s * 1.2
    K.col(D.beamLo)
    g.setLineWidth(max(1, 0.25 * K.sc))
    g.line(K.X(cx), K.Y(top), K.X(lx), K.Y(cy - s * 0.6))
    Ck.glow(lx, cy, s * 2.4, s * 2.2, D.light, 0.2 + 0.03 * sin(clock * 5 + phase))
    K.col(D.lantern)
    g.ellipse("fill", K.X(lx), K.Y(cy), s * 0.62 * K.sc, s * 0.7 * K.sc)
    K.col(D.lanternHi, 0.75)
    g.ellipse("fill", K.X(lx - s * 0.12), K.Y(cy - s * 0.1), s * 0.3 * K.sc, s * 0.42 * K.sc)
    -- (its ribs, its caps)
    K.col(D.beamLo, 0.5)
    g.setLineWidth(max(1, 0.18 * K.sc))
    for r = -1, 1 do g.line(K.X(lx - s * 0.6), K.Y(cy + r * s * 0.3), K.X(lx + s * 0.6), K.Y(cy + r * s * 0.3)) end
    rect(D.beamLo, 1, lx - s * 0.3, cy - s * 0.78, s * 0.6, s * 0.16)
    rect(D.beamLo, 1, lx - s * 0.3, cy + s * 0.64, s * 0.6, s * 0.16)
  end

  -- the bag: hung at (hx, hy) by a chain of `chain`, its body w x h; swung by mv.ang, given by mv.dent
  local function drawBag(hx, hy, chain, w, h, clock)
    local g = G()
    local X, Y = K.X(hx), K.Y(hy)
    local sc = K.sc
    g.push()
    g.translate(X, Y)
    g.rotate(mv.ang)
    -- (the chain: links, light and dark)
    local links = max(3, floor(chain / 1.6))
    local step = chain / links
    for i = 0, links - 1 do
      K.col(i % 2 == 0 and D.chain or D.chainLo)
      if i % 2 == 0 then g.ellipse("line", 0, (i + 0.5) * step * sc, 0.45 * sc, step * 0.6 * sc)
      else g.rectangle("fill", -0.12 * sc, i * step * sc, 0.24 * sc, step * sc) end
    end
    -- (the body; given where the fist lands: narrower, a lean back)
    local d = mv.dent
    local bw = w * (1 - 0.1 * d)
    local top = chain * sc
    local bx0 = -bw / 2 * sc + d * w * 0.06 * sc
    -- (its shadow side, the leather, the light down its left)
    K.col(D.leatherLo)
    g.rectangle("fill", bx0, top, bw * sc, h * sc, bw * 0.3 * sc, bw * 0.3 * sc)
    K.col(D.leather)
    g.rectangle("fill", bx0, top, bw * 0.78 * sc, h * sc, bw * 0.3 * sc, bw * 0.3 * sc)
    K.col(D.leatherHi, 0.8)
    g.rectangle("fill", bx0 + bw * 0.12 * sc, top + h * 0.08 * sc, bw * 0.14 * sc, h * 0.78 * sc, bw * 0.07 * sc, bw * 0.07 * sc)
    -- (the cap, the bands with their stitches, the tape)
    K.col(D.band)
    g.rectangle("fill", bx0 - 0.2 * sc, top - 0.2 * sc, (bw + 0.4) * sc, h * 0.1 * sc, bw * 0.2 * sc, bw * 0.2 * sc)
    for b = 1, 2 do
      local by = top + h * (b == 1 and 0.24 or 0.78) * sc
      K.col(D.band)
      g.rectangle("fill", bx0, by, bw * sc, h * 0.05 * sc)
      K.col(D.stitch, 0.75)
      for sx = 1, 5 do g.rectangle("fill", bx0 + bw * sc * sx / 6 - 0.15 * sc, by + h * 0.022 * sc, 0.3 * sc, 0.12 * sc) end
    end
    K.col(D.tape, 0.95)
    g.rectangle("fill", bx0, top + h * 0.44 * sc, bw * sc, h * 0.12 * sc)
    K.col(D.sun, 0.9)
    g.circle("fill", bx0 + bw * 0.5 * sc, top + h * 0.5 * sc, h * 0.04 * sc)
    -- (the brass ring at its foot)
    K.col(D.brass)
    g.setLineWidth(max(1, 0.35 * sc))
    g.circle("line", bx0 + bw * 0.5 * sc, top + (h + 0.9) * sc, 0.8 * sc)
    g.pop()
  end

  -- the swing: a spring towards still, a punch's push
  local function swing(dt)
    mv.vel = mv.vel + (-mv.ang * 30 - mv.vel * 2.6) * dt
    mv.ang = mv.ang + mv.vel * dt
    mv.dent = K.approach(mv.dent, 0, dt, 9)
  end
  -- (LÖVE turns clockwise: a blow from the left swings the foot right, a negative turn)
  local function strike(force, fromRight)
    mv.vel = mv.vel + (fromRight and force or -force)
    mv.dent, mv.star, mv.side = 1, now(), fromRight and 1 or -1
  end

  -- a star of impact
  local function star(cx, cy, s, a)
    if a <= 0.01 then return end
    local g = G()
    K.col(C.white, a)
    local X, Y, S = K.X(cx), K.Y(cy), s * K.sc
    g.polygon("fill", X, Y - S, X + S * 0.22, Y - S * 0.22, X + S, Y, X + S * 0.22, Y + S * 0.22, X, Y + S,
      X - S * 0.22, Y + S * 0.22, X - S, Y, X - S * 0.22, Y - S * 0.22)
    K.col(C.goldTop, a * 0.9)
    g.circle("fill", X, Y, S * 0.3)
  end

  -- the floats: a punch's points rising off the bag
  local function launch(text, c, big)
    local f = float[fNext]
    fNext = fNext % FLOATS + 1
    if text then f.text = text end
    f.t, f.c, f.big, f.dx = now(), c, big, (fNext % 3 - 1) * 1.6
  end
  local function drawFloats()
    local t = now()
    for i = 1, FLOATS do
      local f = float[i]
      local age = t - f.t
      if age >= 0 and age < 1.1 then
        local e = K.outCubic(min(1, age / 1.1))
        local a = age < 0.8 and 1 or (1.1 - age) / 0.3
        local fs = f.big and 6.4 or 4.6
        Ck.outlined(f.text, L.bagX - 20 + f.dx, L.bagY + L.bagH * 0.2 - e * (f.big and 12 or 9), fs, f.c, 40, a)
      end
    end
  end

  -- the set playing: its punches land on their beat
  local function stepShow(t)
    if st.showHits <= 0 then return end
    local due = min(st.showHits, floor((t - st.showAt) / GAP) + 1)
    while st.showDone < due do
      st.showDone = st.showDone + 1
      local last = st.showDone == st.showHits
      strike(last and 1.1 or 0.45 + (st.showDone % 2) * 0.15, false)
      mv.lunge = t
      local stat = STATS[st.showStat]
      local c = STAT_C[stat and stat.id or "atk"]
      launch(nil, c, false)
      se(st.showDone % 3 == 0 and "SE_M_MEGA_KICK" or "SE_M_COMET_PUNCH")
      if last then
        -- (the whole set: its points and the stat, big)
        local f = float[fNext]
        f.text = st.note or ""
        launch(nil, c, true)
        se("SE_M_STAT_INCREASE")
      end
    end
  end

  local function drawHall(x, y, w, h, clock)
    local g = G()
    local small = h < 50
    -- (the wall: planks)
    grad(x, y, w, h, D.wallTop, D.wallFoot, 1)
    K.col(D.plank, 0.35)
    local pw = max(4.5, w / 18)
    for px = x + pw, x + w - 0.5, pw do g.rectangle("fill", K.X(px), K.Y(y), max(1, 0.3 * K.sc), h * K.sc) end
    K.col(D.grain, 0.12)
    for px = x + pw * 0.5, x + w, pw * 1.7 do g.rectangle("fill", K.X(px), K.Y(y + h * 0.1), max(1, 0.2 * K.sc), h * 0.45 * K.sc) end
    local beamY, beamH = y + h * 0.07, max(2.4, h * 0.06)
    local floorY = y + h * 0.66
    -- (the screens, the scroll, the banner: where the wall has room)
    local sw = min(w * 0.16, h * 0.32)
    local sTop, sH = beamY + beamH + h * 0.05, floorY - (beamY + beamH + h * 0.05) - h * 0.02
    if not small and sw > 8 then
      shoji(x + w * 0.04, sTop, sw, sH, clock)
      shoji(x + w * 0.96 - sw, sTop, sw, sH, clock)
      scroll(x + w * 0.04 + sw + w * 0.09, sTop + 2.5, min(sw * 0.55, 9), sH * 0.66)
      banner(x + w * 0.96 - sw - w * 0.08, sTop, min(sw * 0.5, 8), sH * 0.55)
    end
    -- (the floor: tatami in rows, their dark edges, a light under the bag)
    grad(x, floorY, w, y + h - floorY, D.tatamiHi, D.tatamiLo, 1)
    local mh = (y + h - floorY) / 2
    K.col(D.heri, 0.7)
    g.rectangle("fill", K.X(x), K.Y(floorY), w * K.sc, max(1, 0.5 * K.sc))
    g.rectangle("fill", K.X(x), K.Y(floorY + mh), w * K.sc, max(1, 0.4 * K.sc))
    local mw = max(14, w / 4)
    for r = 0, 1 do
      local off = r == 0 and 0 or mw / 2
      for mx = x + off, x + w, mw do g.rectangle("fill", K.X(mx), K.Y(floorY + r * mh), max(1, 0.4 * K.sc), mh * K.sc) end
    end
    K.col(D.tatami, 0.25)
    for ly = floorY + 1.2, y + h, 1.2 do g.rectangle("fill", K.X(x), K.Y(ly), w * K.sc, max(1, 0.12 * K.sc)) end
    rect(D.floorFoot, 0.22, x, y + h - h * 0.12, w, h * 0.12)
    rect(D.floorFoot, 0.3, x, y + h - h * 0.05, w, h * 0.05)
    rect(C.black, 0.22, x, floorY, w, 0.9)
    -- (the beam, its light top edge, the lanterns)
    rect(D.beam, 1, x, beamY, w, beamH)
    rect(D.beamHi, 0.6, x, beamY, w, 0.4)
    rect(D.beamLo, 0.8, x, beamY + beamH - 0.5, w, 0.5)
    if not small then
      lantern(x + w * 0.16, beamY + beamH, max(2.6, h * 0.05), clock, 0)
      lantern(x + w * 0.84, beamY + beamH, max(2.6, h * 0.05), clock, 1.7)
    end
    return beamY, beamH, floorY
  end

  local function drawScene(x, y, w, h, clock, talk)
    local t = now()
    swing(mv.dt)
    stepShow(t)
    -- (the frame: dark wood in a brass rim, the sign hung over it)
    y, h = y + 3, h - 3
    K.shadow(K.R(x, y, w, h), 2, 1, 0.3)
    Ck.chamfer(K.R(x - 0.6, y - 0.6, w + 1.2, h + 1.2), 3, D.brassFoot, 1, D.brassTop, 0.9)
    Ck.chamfer(K.R(x, y, w, h), 2.6, D.beam, 1, D.brass, 0.6)
    local ix, iy, iw, ih = x + 1, y + 1, w - 2, h - 2
    clipTo(ix, iy, iw, ih)
    local beamY, beamH, floorY = drawHall(ix, iy, iw, ih, clock)
    -- (one whole-pixel scale for both sprites and the bag: a sprite about a third of the hall's height)
    local foot = iy + ih - max(2.5, ih * 0.07)
    -- (and narrow halls: the trainee, the bag and Hitmonchan side by side take about 80 sprite pixels)
    -- (a phone's low hall: up to nearly half of it)
    local sp = max(1, min(5, floor(ih * K.sc * (K.tall() and 0.45 or 0.3) / 33), floor(iw * K.sc / 84)))
    local px = sp / K.sc
    -- (the bag hanging to a fighter's knee: the trainee at its left, Hitmonchan right)
    local bagW, bagH = 17 * px, 44 * px
    -- (right of the middle, Hitmonchan kept clear of the right edge: the room at the left is the trainee's)
    local hx = max(min(ix + iw * 0.6, ix + iw - bagW * 0.5 - 40 * px), ix + 36 * px)
    local chain = max(3, foot - 7 * px - bagH - (beamY + beamH))
    Hs.spot(hx, foot - 1, bagW * 2.2, 0.35)
    -- (its shadow on the mats, sliding with the swing)
    K.col(C.black, 0.28)
    G().ellipse("fill", K.X(hx - sin(mv.ang) * (chain + bagH) * 0.9), K.Y(foot - 0.8), bagW * 0.8 * K.sc, 1.3 * K.sc)
    drawBag(hx, beamY + beamH, chain, bagW, bagH, clock)
    L.bagX, L.bagY, L.bagW, L.bagH = hx, beamY + beamH + chain, bagW, bagH
    -- (the trainee: its fighter's sprite, its Attack played from the blow on each punch; else its picture, stepping
    -- in)
    local p = chosen()
    local lt = t - mv.lunge
    L.foot = foot
    if p and p.key then
      local hit = Ck.hitAt(p.key, "Attack")
      -- (a wide one stands back by half its width, its fist still reaching the bag)
      local rec = env.pmdData and env.pmdData[p.key]
      local wide = rec and rec.anims.Idle and rec.anims.Idle.w or 26
      local fx = hx - bagW * 0.5 - max(13, wide * 0.45) * px
      L.tx = fx
      Ck.shadow(p.key, fx, foot, px)
      if lt >= 0 and lt < Ck.animLen(p.key, "Attack") - hit then
        Ck.spriteOnce(p.key, "Attack", lt + hit, fx, foot, px, false)
      else
        Ck.sprite(p.key, "Idle", t, fx, foot, px, false)
      end
    elseif p and env.monPic then
      local size = 40 * px
      local step = lt >= 0 and lt < 0.2 and sin(lt / 0.2 * pi) or 0
      local tx = hx - bagW * 0.5 - size * 0.42 + step * size * 0.12
      L.tx = tx
      K.col(C.black, 0.32)
      G().ellipse("fill", K.X(tx), K.Y(foot - 0.6), size * 0.3 * K.sc, size * 0.07 * K.sc)
      pcall(env.monPic, p.sp, tx - size / 2, foot - size + size * 0.04 - step * px * 2, size, p.egg and 0.85 or 1, p.mon)
      K.rescissor()
    end
    -- (Hitmonchan: facing the player at rest; for his uppercut, a step in and turned to the bag)
    if host then
      local uppercut = host.anim == "Uppercut" and t - host.animT < Ck.animLen(SENSEI_KEY, "Uppercut")
      local sx = hx + bagW * 0.5 + (uppercut and 12 or 24) * px
      local tall = Ck.spriteH(SENSEI_KEY) * px
      L.sx, L.sfoot, L.px = sx, foot, px
      Ck.shadow(SENSEI_KEY, sx, foot, px)
      Hs.sprite(host, sx, foot, px, uppercut)
      K.addHit(K.R(sx - 12 * px, foot - tall, 24 * px, tall), "win", SENSEI)
      -- (his uppercut lands: the bag thrown the other way)
      if uppercut and t - host.animT >= Ck.hitAt(SENSEI_KEY, "Uppercut") and not st.resetHit then
        st.resetHit = true
        strike(1.7, true)
        se("SE_M_MEGA_KICK")
      end
      if not uppercut then st.resetHit = false end
    end
    -- (the impact: a star where the fist met the bag; the floats)
    local sa = 1 - (t - mv.star) / 0.16
    if sa > 0 then
      local sy = L.bagY + bagH * 0.42
      star(hx + mv.side * bagW * 0.55 - sin(mv.ang) * (chain + bagH * 0.42), sy, 2.4 + bagW * 0.2, sa)
    end
    drawFloats()
    -- (his line: under the beam, its tail to him -- when it isn't in its own panel)
    if talk and host and Hs.alpha(host) > 0.01 then
      local fs = iw < 110 and 3.2 or 3.5
      -- (clear of the bag where the hall is wide enough; over it where not)
      local right = ix + iw - 2.5
      local bw = right - (L.bagX + L.bagW * 0.5 + 3)
      if bw < 62 then bw = min(iw - 5, max(62, iw * 0.7)) end
      local bh = Hs.bubbleH(host, bw, fs)
      local by = beamY + beamH + 2
      Hs.bubble(host, K.R(right - bw, by, bw, bh), L.sx, foot - Ck.spriteH(SENSEI_KEY) * L.px, fs)
    end
    unclip()
    Ck.brackets(K.R(x + 1.4, y + 1.4, w - 2.8, h - 2.8), 2.6, D.brassTop, 0.35)
    -- (the sign, over Hitmonchan: a tap on it is a tap on him)
    local sw = min(w - 8, K.width(SENSEI_W, 3.1) + 9)
    local sx = max(x + 4, min(x + w - 4 - sw, (L.sx or x + w / 2) - sw / 2))
    Ck.chamfer(K.R(sx, y - 3, sw, 5.3), 1.4, RK.crimson, 1, D.brassTop, 0.9)
    K.bold(SENSEI_W, sx, y - 2.15, fitS(SENSEI_W, 3.1, sw - 3), RK.white, "center", sw)
    K.addHit(K.R(sx, y - 3, sw, 5.3), "win", SENSEI)
  end

  -- ------- the card (after the Cage: chamfered gunmetal panes on a grid, corner brackets, a crimson track, brass on
  -- the chosen)

  local function rectA(c, a, x, y, w, h, rad)
    K.col(c, a)
    K.box("fill", K.R(x, y, w, h), rad or 0)
  end
  local function pane(b, a)
    Ck.chamfer(b, 2.4, RK.gunmetal, 0.92 * (a or 1), RK.slate, 0.9 * (a or 1))
  end

  -- the party: a framed cubby each, a crimson thumb gliding to the chosen one with a brass line under it, each with
  -- a sliver of how much of its effort is spent
  local function drawParty(x, y, w, h, clock)
    local n = max(1, #party)
    local gap = 1.4
    local cw = min(h * 1.25, (w - (max(n, 6) - 1) * gap) / max(n, 6))
    local total = n * cw + (n - 1) * gap
    local x0 = x + (w - total) / 2
    local tx = x0 + (st.mon - 1) * (cw + gap)
    mv.monX = mv.monX and K.approach(mv.monX, tx, mv.dt, 18) or tx
    for i = 1, #party do
      Ck.chamfer(K.R(x0 + (i - 1) * (cw + gap), y, cw, h), 1.6, RK.obsidian, 0.92, RK.slate, 0.9)
    end
    Ck.chamfer(K.R(mv.monX + 0.5, y + 0.5, cw - 1, h - 1), 1.4, RK.crimson, 1)
    rectA(D.brassTop, 0.85, mv.monX + 2, y + h - 1.4, cw - 4, 0.5)
    local denom = Dj.TOTAL or NS * Dj.CAP
    local is = min(cw - 1, h - 2.6)
    for i, p in ipairs(party) do
      local bx = x0 + (i - 1) * (cw + gap)
      local on = i == st.mon
      if env.monIcon then
        pcall(env.monIcon, p.sp, bx + (cw - is) / 2, y + 0.2, is, on and floor(clock * 3) % 2 or 0, 1, 1, 1, p.egg and 0.5 or 1)
      end
      if not p.egg then
        local fw = (cw - 4) * min(1, Dj.total(p.mon) / denom)
        rectA(RK.obsidian, 0.9, bx + 2, y + h - 2.6, cw - 4, 0.8)
        if fw > 0.1 then rectA(RK.amber, 0.95, bx + 2, y + h - 2.6, fw, 0.8) end
      end
      K.addHit(K.R(bx, y, cw, h), "win", PARTY + i)
    end
  end

  -- a stat's row: its colour's tab, its name, its bar (quarters marked, the chosen pack's points pulsing over it, a
  -- brass notch at 252), its number
  local function drawRow(i, x, y, w, h, clock, p)
    local stat = STATS[i]
    local c = STAT_C[stat.id] or STAT_C.atk
    local on = st.row == i
    local fs = min(3.6, h * 0.48)
    rectA(c, on and 1 or 0.75, x + 0.8, y + h * 0.22, 0.9, h * 0.56, 0.3)
    local lw = min(w * (K.side() and 0.38 or 0.3), K.tall() and 29 or K.side() and 26 or 21)
    local ly = y + (h - K.lineH(fs)) / 2
    if on then K.bold(LABEL_UP[i], x + 3, ly, fitS(LABEL_UP[i], fs, lw - 3.4), RK.white)
    else K.text(LABEL_UP[i], x + 3, ly, fitS(LABEL_UP[i], fs, lw - 3.4), RK.ash) end
    local nw = 9
    local bx, bw = x + lw, w - lw - nw - 1.6
    local bh = max(1.8, min(3.2, h * 0.36))
    local by = y + (h - bh) / 2
    local v = p and not p.egg and Dj.points(p.mon, i) or 0
    -- (a set playing on this stat: the bar fills with its punches)
    if st.showHits > 0 and st.showStat == i and st.showDone < st.showHits then
      v = st.showFrom + floor(st.showN * st.showDone / st.showHits)
    end
    mv.bar[i] = mv.bar[i] and K.approach(mv.bar[i], v, mv.dt, 9) or v
    local cap = Dj.CAP
    rectA(RK.obsidian, 0.95, bx, by, bw, bh, bh * 0.4)
    local fw = bw * min(1, mv.bar[i] / cap)
    if fw > 0.2 then K.grad(K.R(bx, by, fw, bh), bh * 0.4, K.light(c, 0.3), c) end
    if on and p and not p.egg then
      local n = quote(st.pack)
      if n > 0 then
        local gx0 = bx + bw * min(1, v / cap)
        local gw = bw * min(1, (v + n) / cap) - (gx0 - bx)
        rectA(c, 0.25 + 0.22 * K.pulse(), gx0, by, gw, bh)
      end
    end
    for q = 1, 3 do rectA(RK.slate, 0.9, bx + bw * q / 4 - 0.15, by, 0.3, bh) end
    rectA(D.brassTop, 0.8, bx + bw - 0.35, by - 0.6, 0.35, bh + 1.2)
    local full = v >= cap
    K.bold(numText(floor(mv.bar[i] + 0.5)), x + w - nw - 0.6, ly, fs, full and D.brassTop or (on and RK.white or RK.amber), "right", nw)
    K.addHit(K.R(x, y, w, h), "win", ROW + i)
  end

  -- the stats' pane: a row each and Reset at its foot, the chosen one in brass gliding between them
  local function drawRows(x, y, w, h, clock, p)
    pane(K.R(x, y, w, h))
    if p and p.egg then
      K.text(EGG_W, x + 3, y + h / 2 - 3, 3.6, RK.ash, "center", w - 6)
      return
    end
    local n = NS + 1
    local rh = (h - 2) / n
    local ry = y + 1
    local ty = ry + (st.row - 1) * rh
    mv.rowY = mv.rowY and K.approach(mv.rowY, ty, mv.dt, 20) or ty
    local cb = K.R(x + 1, mv.rowY + 0.3, w - 2, rh - 0.6)
    if st.row > NS then
      rectA(RK.crimson, 0.24, cb[1], cb[2], cb[3], cb[4], 1.4)
      K.ring(cb, 1.4, RK.crimson, 0.9, 0.35)
    else
      rectA(D.brassTop, 0.16, cb[1], cb[2], cb[3], cb[4], 1.4)
      K.slash(cb, 0.08, 0.07)
      K.ring(cb, 1.4, D.brassTop, 0.85, 0.35)
    end
    for i = 1, NS do
      if i > 1 then rectA(RK.slate, 0.45, x + 3, ry + (i - 1) * rh, w - 6, 0.25) end
      drawRow(i, x + 1, ry + (i - 1) * rh, w - 2, rh, clock, p)
    end
    -- (Reset: armed, it says so and pulses)
    local yy = ry + NS * rh
    rectA(RK.crimson, 0.5, x + 3, yy, w - 6, 0.3)
    local armed = now() - st.armAt < ARM_T
    local can = p and Dj.resetCost(p.mon) ~= nil
    local word = armed and AGAIN_W or RESET_W
    local fs = min(3.4, rh * 0.46)
    local ly = yy + (rh - K.lineH(fs)) / 2
    K.bold(word, x + 4, ly, fitS(word, fs, w * 0.6), can and (armed and RK.white or C.redTop) or RK.ash,
      nil, nil, armed and (0.65 + 0.35 * K.pulse()) or 1)
    if can then Ck.money(Dj.RESET, x + w - 2.6, ly, fs, armed and RK.white or RK.amber, "right") end
    K.addHit(K.R(x, yy, w, rh), "win", RESET)
  end

  -- the effort gauge: a ring of each stat's share in its colour, the chosen pack's points pulsing at its end, the total
  -- in the middle
  local function gauge(cx, cy, r, p)
    local g = G()
    local th = max(1.2, r * 0.26)
    local R = (r - th / 2) * K.sc
    local X, Y = K.X(cx), K.Y(cy)
    g.setLineWidth(th * K.sc)
    K.col(RK.obsidian, 0.95)
    g.circle("line", X, Y, R, 48)
    local denom = Dj.TOTAL or NS * Dj.CAP
    local a0 = -pi / 2
    local tot = 0
    if p and not p.egg then
      for i = 1, NS do
        local f = Dj.points(p.mon, i) / denom
        if f > 0 then
          K.col(STAT_C[STATS[i].id] or STAT_C.atk)
          g.arc("line", "open", X, Y, R, a0, a0 + f * 2 * pi, max(3, floor(48 * f) + 2))
          a0 = a0 + f * 2 * pi
        end
      end
      tot = Dj.total(p.mon)
      local n = st.row <= NS and quote(st.pack) or 0
      if n > 0 then
        local f = n / denom
        K.col(STAT_C[STATS[st.row].id] or STAT_C.atk, 0.3 + 0.25 * K.pulse())
        g.arc("line", "open", X, Y, R, a0, a0 + f * 2 * pi, max(3, floor(48 * f) + 2))
      end
    end
    g.setLineWidth(1)
    -- (the quarters' ticks, the face's glass)
    K.col(RK.slate, 0.9)
    for q = 0, 3 do
      local a = -pi / 2 + q * pi / 2
      g.line(X + cos(a) * (R - th * K.sc * 0.5), Y + sin(a) * (R - th * K.sc * 0.5), X + cos(a) * (R + th * K.sc * 0.5), Y + sin(a) * (R + th * K.sc * 0.5))
    end
    local fs = r * 0.5
    local full = Dj.TOTAL and tot >= Dj.TOTAL
    -- (a small ring on a phone, its small words lifted: the total alone, in the middle)
    if K.big() and K.lineH(r * 0.22) > r * 0.36 then
      fs = r * 0.62
      return K.bold(numText(tot), cx - r, cy - K.lineH(fs) * 0.6, fs, full and D.brassTop or RK.white, "center", r * 2)
    end
    K.bold(numText(tot), cx - r, cy - fs * 0.78, fs, full and D.brassTop or RK.white, "center", r * 2)
    local sub = Dj.TOTAL and OF_TOTAL or EFFORT_W
    K.text(sub, cx - r, cy + fs * 0.32, fitS(sub, r * 0.22, r * 1.3), RK.ash, "center", r * 2)
  end

  -- the pack's track: three segments, the crimson thumb gliding to the chosen
  local function drawPacks(x, y, w, h, p)
    local n = #Dj.PACKS
    local sw = w / n
    mv.packX = K.approach(mv.packX or st.pack, st.pack, mv.dt, 18)
    Ck.chamfer(K.R(x, y, w, h), 1.6, RK.obsidian, 0.92, RK.slate, 0.9)
    -- (refused: the track shakes)
    local dt = now() - st.denyAt
    local shake = (dt >= 0 and dt < 0.35) and sin(dt * 60) * (1 - dt / 0.35) * 1 or 0
    Ck.chamfer(K.R(x + (mv.packX - 1) * sw + 0.5 + shake, y + 0.5, sw - 1, h - 1), 1.3, RK.crimson, 1)
    rectA(D.brassTop, 0.85, x + (mv.packX - 1) * sw + 2 + shake, y + h - 1.3, sw - 4, 0.4)
    for k = 1, n do
      local label = Dj.PACKS[k] == "max" and MAX_W or plusText(Dj.PACKS[k])
      local can = quote(k) > 0
      local fs = fitS(label, min(4, h * 0.56), sw - 2)
      local ty = y + (h - K.lineH(fs)) / 2
      if abs(mv.packX - k) < 0.5 then K.bold(label, x + (k - 1) * sw, ty, fs, RK.white, "center", sw, can and 1 or 0.45)
      else K.text(label, x + (k - 1) * sw, ty, fs, RK.ash, "center", sw, can and 1 or 0.45) end
      K.addHit(K.R(x + (k - 1) * sw, y, sw, h), "win", PACK + k)
    end
  end

  -- what the chosen row does: the stat now and after (or what Reset does), the packs, the price, the button (DO_H
  -- over it: the price clear of the button and of the brass ring round it when armed)
  -- (a phone's packs are a thumb's height, all under them lower by it: doMore)
  local DO_H = 23.5
  local function doMore() return K.tabH(7) - 7 end
  local function drawDo(x, y, w, p, bh)
    local fs = 3.5
    local more = doMore()
    if st.row <= NS then
      local i = st.row
      local c = STAT_C[STATS[i].id] or STAT_C.atk
      local n, cost = quote(st.pack)
      local v = p and Dj.points(p.mon, i) or 0
      local vt, at = numText(v), numText(v + n)
      local aw = K.width(at, fs + 0.6)
      K.bold(LABEL_UP[i], x, y, fitS(LABEL_UP[i], fs, w - aw - K.width(vt, fs) - 8), c)
      K.bold(at, x + w - aw, y - 0.3, fs + 0.6, n > 0 and c or RK.ash)
      K.chevron(x + w - aw - 2.4, y + K.lineH(fs) * 0.5, 1.2, RK.ash, 1)
      K.text(vt, x + w - aw - 4.4 - K.width(vt, fs), y, fs, RK.ash)
      drawPacks(x, y + 5.6, w, 7 + more, p)
      local poor = n > 0 and Cs.money(session()) < cost
      K.text(COST_W, x, y + 15 + more, 3.2, RK.ash)
      if n > 0 then Ck.money(cost, x + w, y + 14.6 + more, 4, poor and C.redTop or RK.amber, "right") end
      Ck.button(K.R(x, y + DO_H + more, w, bh), TRAIN_W, "red", true, DO, n <= 0 or (p and p.egg))
    else
      local armed = now() - st.armAt < ARM_T
      local can = p and Dj.resetCost(p.mon) ~= nil
      K.bold(RESET_W, x, y, fitS(RESET_W, fs, w), C.redTop)
      K.text(INFO_W, x, y + 5.4, fitS(INFO_W, 3.2, w), RK.ash)
      K.text(COST_W, x, y + 15 + more, 3.2, RK.ash)
      Ck.money(Dj.RESET, x + w, y + 14.6 + more, 4, Cs.money(session()) < Dj.RESET and C.redTop or RK.amber, "right")
      local bb = K.R(x, y + DO_H + more, w, bh)
      Ck.button(bb, armed and CONFIRM_W or RESET_W, "red", true, DO, not can)
      if armed then K.ring(K.R(bb[1] - 1.2, bb[2] - 1.2, bb[3] + 2.4, bb[4] + 2.4), 3.6, D.brassTop, 0.5 + 0.5 * K.pulse(), 0.5) end
    end
  end

  -- the stand: the chosen Pokémon's name and level, the gauge, what the row does; tall, or as a strip
  local function drawStand(b, clock, p)
    Ck.chamfer(b, 3, RK.gunmetal, 0.95, RK.slate, 0.9)
    Ck.grid(K.R(b[1] + 1, b[2] + 1, b[3] - 2, b[4] - 2), 5, RK.slate, 0.2)
    Ck.brackets(b, 3, RK.amber, 0.6)
    if not p then return end
    local x, y, w, h = b[1] + 3, b[2] + 2.6, b[3] - 6, b[4] - 5.2
    local bh = K.tap(min(10, max(7, h * 0.12)))
    local doH = DO_H + doMore()
    if h >= w * 1.05 then
      -- (tall: the name, the gauge under a lamp, the rest at the foot)
      K.bold(p.name, x, y, K.fit(p.name, 4.6, w), RK.white, "center", w)
      K.text(p.levelT, x, y + 5.4, 3.2, RK.ash, "center", w)
      local foot = y + h - bh - doH
      local top = y + 10
      local r = max(6, min(w * 0.34, (foot - top) * 0.5 - 1.5))
      local cy = top + (foot - top) / 2
      Ck.glow(x + w / 2, cy, r * 1.8, r * 1.6, D.light, 0.16)
      gauge(x + w / 2, cy, r, p)
      drawDo(x, foot, w, p, bh)
    else
      -- (a strip: the gauge at the left, the name over it, the rest beside)
      local r = max(6, min(h * 0.5 - 4, w * 0.2))
      local gw = r * 2 + 6
      K.bold(p.name, x, y, K.fit(p.name, 3.8, gw), RK.white, "center", gw)
      gauge(x + gw / 2, y + 5 + (h - 5) / 2, r, p)
      local dx = x + gw + 2
      local dw = w - gw - 2
      bh = min(bh, h - doH - 0.6)
      drawDo(dx, y + h - bh - doH, dw, p, bh)
    end
  end

  -- the line in a panel under the hall, Hitmonchan's face in it (the Cage's way); a refusal shakes it, crimson-edged
  local function drawTalk(b, fs, face)
    if not host then return end
    local since = now() - st.denyAt
    local dx = (since >= 0 and since < 0.3) and sin(since * 70) * (1 - since / 0.3) * 1.1 or 0
    local bb = K.R(b[1] + dx, b[2], b[3], b[4])
    Hs.bubble(host, bb, nil, nil, fs, 1, face)
    if since >= 0 and since < 1.2 then Ck.chamfer(bb, 2.2, nil, 1, RK.crimson, 0.9 * Hs.alpha(host)) end
  end

  -- the note: what a set gave, or why not, on a plate over the stats' pane's top
  local function drawNote(x, y, w)
    local na = now() - st.noteAt
    if not st.note or na < 0 or na >= NOTE_T then return end
    local a = min(1, na / 0.15, (NOTE_T - na) / 0.3)
    local nfs = 2.9
    local nw = min(w - 4, K.width(st.note, nfs) + 6)
    local nb = K.R(x + w - nw - 2, y - 2.4, nw, 5)
    local f0 = K.getFade()
    K.setFade(f0 * a)
    Ck.chamfer(nb, 1.2, st.noteTone == "ok" and C.greenDark or C.redDeep, 0.96, st.noteTone == "ok" and C.green or C.redTop, 0.9)
    K.bold(st.note, nb[1], nb[2] + (5 - K.lineH(nfs)) / 2, fitS(st.note, nfs, nw - 2), C.white, "center", nw)
    K.setFade(f0)
  end

  function W.draw(body, clock, portrait)
    local t = now()
    mv.dt = mv.lastT and max(0, min(0.1, t - mv.lastT)) or 0
    mv.lastT = t
    if host then Hs.step(host) end
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local p = chosen()
    K.themeHold(true)
    L.side = not portrait and w >= h * 1.15
    if L.side then
      -- (the booth at the left: the hall, the line under it with his face; the card beside)
      local bw = max(54, min(112, floor(w * 0.38)))
      local fs, face = bw < 80 and 3.1 or 3.4, bw < 80 and 10 or 12
      local th = host and max(face + 4.4, min(30, Hs.bubbleH(host, bw, fs, face))) or 0
      drawScene(x, y + 1, bw, h - th - 3.4, clock, false)
      if host then drawTalk(K.R(x, y + h - th, bw, th), fs, face) end
      local cx, cw = x + bw + 4, w - bw - 4
      local ph = min(14, max(10, h * 0.12))
      drawParty(cx, y + 1, cw, ph, clock)
      local by, bh = y + ph + 3.4, h - ph - 4.4
      if cw >= 124 then
        local sw = floor(cw * 0.42)
        drawRows(cx, by, cw - sw - 3, bh, clock, p)
        drawStand(K.R(cx + cw - sw, by, sw, bh), clock, p)
        drawNote(cx, by, cw - sw - 3)
      else
        local sh = min(bh * 0.52, 44)
        drawRows(cx, by, cw, bh - sh - 2.4, clock, p)
        drawStand(K.R(cx, by + bh - sh, cw, sh), clock, p)
        drawNote(cx, by, cw)
      end
    else
      -- (upright: the hall on top with his line in it, the party, the stats, the stand as a strip by the thumb)
      local sh = max(44, min(96, h * 0.32))
      local ph = K.tap(min(14, max(10, h * 0.07)))
      local stH = min(46, max(36, h * 0.22))
      if K.tall() then
        -- (a phone: a thumb's height for each stat and Reset and for the stand's button first, the hall what's left)
        stH = 6 + DO_H + doMore() + K.tap(10)
        sh = max(44, min(96, h - 4 - ph - 3.4 - (K.tap(10) * (NS + 1) + 2) - 2.4 - stH))
      end
      drawScene(x, y + 1, w, sh, clock, true)
      local py = y + sh + 4
      drawParty(x, py, w, ph, clock)
      local ry = py + ph + 3.4
      drawRows(x, ry, w, y + h - stH - 2.4 - ry, clock, p)
      drawStand(K.R(x, y + h - stH, w, stH), clock, p)
      drawNote(x, ry, w)
    end
    L.drawn = true
    K.themeHold(false)
  end

  -- (opened: the party read, the first that can train chosen, Hitmonchan's hello)
  build()
  for i, p in ipairs(party) do
    if not p.egg then st.mon = i break end
  end
  say("hello", "Determined", 2)
  if host then Hs.act(host, "Double", true) end
  return W
end
