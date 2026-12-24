-- Volt Switch Slots' Rotom: the machine's host and its events' show (the events themselves are the model's,
-- src/slots.lua: this only plays back what a spin already decided, and nothing Rotom says changes a spin).
--
-- Rotom lives on the marquee over the reels: a dock at its left (a gunmetal pad, a ring of light), where it floats
-- and talks -- the tables' shared host (src/apps/casino_host.lua): lines "host.slots.<event>.<n>", its panel in the
-- marquee beside it, over the sign. It comes in when the machine opens (zips to the middle of the reels, says
-- hello, goes home), comments on the bet, the lines, wins by their size, dry spells and free spins, and plays its
-- events: for its own (Nudge, Overcharge, Volt Switch) it flies to the reel / the pay ladder and strikes, or runs
-- off the edge and comes back huge over the reels; for the others it turns into the form whose event it is -- one
-- Rotom, as the Pokémon is -- and that form plays it: Mow Rotom rides along each line, Wash Rotom takes the cells
-- that don't fit and gives new ones back, Heat Rotom sits at home by the heat meter while a Hot Streak runs, Fan
-- Rotom blows the low symbols off the reels, Frost Rotom ices the cells that stay. An event's name comes up on a
-- plate in the marquee (its face, what it does), and the reels' cells show each step.
--
--   Ro = slotsRotom(ctx, env, deps)   deps: st (the window's state), geo (its layout this frame: below), Sl, symbol
--        (i, x, y, s, a), glow (cx, cy, rx, ry, c, a), se, seLater, lineAt (x, line) -> the line's height there
--   geo: bx by bw bh (the body) ; rx ry rw rh cw ch gap sym (the reels: the first cell, a cell, a symbol's size) ;
--        bandX bandY bandW bandH (the marquee) ; homeX homeY (Rotom's dock: its feet) ;
--        ladOn ladRh ladCW, ladY[sym] ladRX[sym] (the pay ladder's rows -- their top, their right end -- when it's
--        drawn) ; px (units a sprite pixel) ;
--        contX contW (set here: the marquee's room for the sign)
--   Ro.SOUNDS (queued by the window as it opens) ; Ro.PRE[kind] ; Ro.NUDGE_AT, Ro.NUDGE_T ; Ro.VOLT_ROLL
--   Ro.open(t, stops) ; Ro.input() (once a frame, outside the draw: idle lines) ; Ro.close()
--   Ro.betChanged(dir, top) ; Ro.linesChanged(dir) ; Ro.broke()   (what the player did: a line about it)
--   Ro.spun(res, t) -> seconds the reels wait (Overcharge and Hot Streak play before they stop)
--   Ro.tease(r, t) (a reel is held back after two Bonus: Rotom goes to watch it) ;
--   Ro.landed(r, col) (a reel stopped: its three cells) ; Ro.event(res, t) -> seconds (what plays after the reels
--        stop; 0: nothing) ; Ro.voltRoll(t) ; Ro.voltLanded(res, t) -> seconds ; Ro.skip(t)
--   Ro.finish(res, t, pays, tier, wait) (the spin is over: the cells as they ended, Rotom home, its line)
--   Ro.cell(r, i, clock) -> symbol (0: nothing), scale, alpha, dy (units), stretch   a stopped reel's cell now
--   Ro.frozen(r, i) -> the symbol frozen there, or 0 ; Ro.charge() -> sym, left, age ; Ro.heatShown() -> mult, left
--   Ro.band(clock) -> how much of the sign is covered (0..1; sets geo.contX / contW) ; Ro.drawBand(clock) ;
--   Ro.drawOver(clock) (over the reels: frost, the event, Rotom itself, sparks)

local floor, max, min, sin, cos, abs, pi = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi

local SOUNDS = { { 4, { "SE_M_THUNDER_WAVE", "SE_M_CHARGE", "SE_M_THUNDERBOLT", "SE_THUNDER", "SE_WARP_OUT", "SE_WARP_IN",
                        "SE_M_CUT", "SE_M_WHIRLPOOL", "SE_M_BUBBLE", "SE_M_EMBER", "SE_M_FLAME_WHEEL", "SE_M_GUST",
                        "SE_M_ICY_WIND", "SE_ICE_CRACK", "SE_ICE_BREAK" } } }
-- the families of lines Rotom has ("host.slots.<event>.<n>": lang/*.lua), and the face each is said with
local SAYS = {
  hello = "host.slots.hello.", idle = "host.slots.idle.", betUp = "host.slots.betUp.", betDown = "host.slots.betDown.",
  betMax = "host.slots.betMax.", linesUp = "host.slots.linesUp.", linesDown = "host.slots.linesDown.",
  win = "host.slots.win.", big = "host.slots.big.", mega = "host.slots.mega.", jackpot = "host.slots.jackpot.",
  dry = "host.slots.dry.", tease = "host.slots.tease.", free = "host.slots.free.", freeEnd = "host.slots.freeEnd.",
  broke = "host.slots.broke.", nudge = "host.slots.nudge.", charge = "host.slots.charge.", volt = "host.slots.volt.",
  mow = "host.slots.mow.", wash = "host.slots.wash.", heat = "host.slots.heat.", wind = "host.slots.wind.",
  cold = "host.slots.cold.", oops = "host.slots.oops.", heatUp = "host.slots.heatUp.", heatOut = "host.slots.heatOut.",
}
local FACE = {
  hello = "Happy", idle = "Normal", betUp = "Inspired", betDown = "Normal", betMax = "Surprised", linesUp = "Happy",
  linesDown = "Normal", win = "Happy", big = "Joyous", mega = "Joyous", jackpot = "Shouting", dry = "Worried",
  tease = "Pain", free = "Joyous", freeEnd = "Happy", broke = "Sigh", nudge = "Determined", charge = "Inspired",
  volt = "Shouting", mow = "Happy", wash = "Happy", heat = "Determined", wind = "Happy", cold = "Happy", oops = "Sigh",
  heatUp = "Inspired", heatOut = "Sigh",
}
-- the form that plays an event (the rest are Rotom's own), each event's colour
local FORM = { mow = "rotom_mow", wash = "rotom_wash", heat = "rotom_heat", wind = "rotom_fan", cold = "rotom_frost" }
local PLATE_FACE = { nudge = "rotom_f", charge = "rotom_f", volt = "rotom_f", mow = "rotom_mow_f", wash = "rotom_wash_f",
                     heat = "rotom_heat_f", wind = "rotom_fan_f", cold = "rotom_frost_f" }
-- an event's name on its plate, and what it does under it (words)
local NAME = { nudge = "slots.ev.nudge", charge = "slots.ev.charge", volt = "slots.ev.volt", mow = "slots.ev.mow",
               wash = "slots.ev.wash", heat = "slots.ev.heat", wind = "slots.ev.wind", cold = "slots.ev.cold" }
local EC = {
  nudge = { 255, 196, 72 }, charge = { 255, 232, 96 }, volt = { 96, 232, 255 }, mow = { 118, 224, 96 },
  wash = { 96, 176, 255 }, heat = { 255, 124, 52 }, wind = { 156, 240, 222 }, cold = { 176, 228, 255 },
}
local ICE, ICE_HI, HOT, HOT_HI, BOLT, BOLT_HI = { 150, 214, 255 }, { 236, 250, 255 }, { 255, 108, 40 }, { 255, 226, 120 },
  { 120, 236, 255 }, { 255, 255, 255 }
local GRASS_C, GRASS_HI, WATER, DARK = { 96, 200, 84 }, { 190, 244, 130 }, { 120, 196, 255 }, { 8, 6, 20 }

local LEAD = 0.75                    -- an event's form made and in its place
local NUDGE_AT, NUDGE_T = 0.62, 0.3
local PASS, PASS_GAP = 0.85, 1.0     -- Mow: one line's ride, and from one's start to the next
local GUST = 1.3                     -- Tailwind: one gust (blown 0.55, dropping from 0.5 to 0.95)
local PRE = { charge = 1.35, heat = 1.25 }
local VOLT_ROLL = 1.35               -- the takeover, before the respin starts
local DOCK_W, HEAT_W, CHIP_W = 21, 19, 21
local FLOAT = 4                      -- sprite pixels of air under a Rotom in its sheet
local NP = 64
local SPARK, GRASS, BUBBLE, FLAME, SNOW, WIND = 1, 2, 3, 4, 5, 6

return function(ctx, env, D)
  local K, T, Ck, Hs = env.K, D.T, D.ck, D.host
  local st, geo, Sl = D.st, D.geo, D.Sl
  local symbol, glow, se, lineAt = D.symbol, D.glow, D.se, D.lineAt
  local RK = Ck.ROCKET
  local REELS, LINES = Sl.REELS, Sl.LINES
  local function G() return K.graphics() end
  local function now() return env.now and env.now() or 0 end
  local Ro = { SOUNDS = SOUNDS, SAYS = SAYS, NAME = NAME, PRE = PRE, NUDGE_AT = NUDGE_AT, NUDGE_T = NUDGE_T, VOLT_ROLL = VOLT_ROLL }

  local h = Hs and Hs.new({ key = "rotom", words = "host." .. "slots", name = "host.name.rotom", idle = { 22, 38 } }) or nil
  Ro.host, Ro.talk = h, Hs
  local numText = K.textCache(function(n) return tostring(n) end)
  local timesText = K.textCache(function(n) return "×" .. tostring(n) end)

  -- ------- what's shown: the cells of the stopped reels, the frost, the charge, the heat
  local disp, was = {}, {}
  for r = 1, 5 do disp[r], was[r] = { 1, 1, 1 }, { 1, 1, 1 } end
  local frostOn, frost, frostSym = {}, {}, {}
  local sw, fall = {}, {}            -- (an event's cells: when each changes, how far it falls)
  for k = 1, 15 do frostOn[k], frost[k], frostSym[k], sw[k], fall[k] = false, 0, 0, -1, 0 end
  local S = { frostLeft = 0, chargeSym = 0, chargeLeft = 0, chargeT = -10, heat = 0, heatLeft = 0, heatT = -10, heatOn = 0,
              dry = 0, betAt = nil, betEvent = nil, lastT = nil, dt = 0, wildT = -10,
              wild = { false, false, false, false, false } }
  -- the event playing (nil: none): its start, how long, the plate
  local P = { kind = nil, t0 = 0, dur = 0, res = nil, plate = nil, plateT = -10, plateEnd = nil, note = "", noteSym = 0,
              n = 0, emitAt = 0, land = nil, vsw = 0, bubW = 0, bubText = nil }
  -- Rotom itself: where it is (its feet), where it's going, its form and animation
  local A = { x = 0, y = 0, fx = 0, fy = 0, kind = "home", ka = 0, t0 = -10, dur = 0.5, moving = false, form = "rotom",
              anim = "Idle", animT = 0, once = false, pose = nil, flip = false, hidden = false, formT = -10, placed = false,
              intro = nil, big = 0, shake = 0 }

  local function homeForm() return S.heat > 0 and "rotom_heat" or "rotom" end

  -- ------- lines
  local function say(event, prio, at, ...)
    if not (h and SAYS[event]) then return end
    local text = Hs.pick(h, event, ...)
    if not text then return end
    if at then Hs.later(h, text, FACE[event], prio, at) else Hs.show(h, text, FACE[event], prio) end
  end

  -- ------- a few things kept for later in an event (made once: an event only fills them)
  local Q = {}
  for i = 1, 12 do Q[i] = { at = 0, op = false, a = false, b = false, c = false } end
  local function later(at, op, a, b, c)
    for i = 1, #Q do
      local q = Q[i]
      if not q.op then
        q.at, q.op, q.a, q.b, q.c = at, op, a or false, b or false, c or false
        return
      end
    end
  end
  local function clearLater() for i = 1, #Q do Q[i].op = false end end

  -- ------- sparks, grass, bubbles, flames, snow, wind (a fixed pool)
  local PT = {}
  for i = 1, NP do PT[i] = { live = false, kind = 0, x = 0, y = 0, vx = 0, vy = 0, t0 = 0, life = 0, s = 1 } end
  local nextP = 1
  local function puff(kind, x, y, vx, vy, life, s, t)
    local p = PT[nextP]
    nextP = nextP % NP + 1
    p.live, p.kind, p.x, p.y, p.vx, p.vy, p.t0, p.life, p.s = true, kind, x, y, vx, vy, t, life, s or 1
  end
  -- (a number 0..1 from two others: the same each time, no dice in a draw)
  local function hash(a, b)
    local v = sin(a * 12.9898 + b * 78.233) * 43758.5453
    return v - floor(v)
  end
  local function burst(kind, x, y, n, speed, t)
    for i = 1, n do
      local a = hash(i, t) * 2 * pi
      local v = speed * (0.5 + hash(t, i))
      puff(kind, x, y, cos(a) * v, sin(a) * v, 0.35 + 0.3 * hash(i, i + t), 1, t)
    end
  end

  -- ------- Rotom's places (its feet)
  local function where(kind, a)
    local g = geo
    if kind == "mid" then return g.rx + g.rw / 2, g.ry + g.rh * 0.66 end
    if kind == "reel" then return g.rx + (a - 1) * (g.cw + g.gap) + g.cw / 2, g.ry + g.ch * 0.9 end
    if kind == "watch" then return g.rx + (a - 1) * (g.cw + g.gap) + g.cw / 2, g.ry + 1 end
    if kind == "perch" then return g.rx + g.rw + 2, g.ry + g.rh * 0.62 end
    if kind == "fan" then return g.rx - 2, g.ry + g.rh * 0.62 end   -- (Fan Rotom's side; "perch": the other)
    if kind == "ladder" then
      if g.ladOn and g.ladY[a] then return g.ladRX[a] + 5, g.ladY[a] + g.ladRh / 2 + 7 end
      return g.rx + g.rw - g.cw / 2, g.ry + g.ch * 0.9
    end
    if kind == "off" then return g.bx - 22, g.ry + g.rh * 0.3 end
    if kind == "in" then return g.bx + g.bw + 22, g.ry + g.rh * 0.5 end
    if kind == "line" then
      -- (the start of a mowed line: its left end on the odd rides, its right on the even)
      local x = a % 2 == 1 and g.rx - 9 or g.rx + g.rw + 9
      return x, lineAt(x, LINES[P.res and P.res.ev.lines[a] or 1]) + g.ch * 0.3
    end
    return g.homeX, g.homeY
  end
  local function go(kind, a, dur, t)
    A.fx, A.fy, A.kind, A.ka, A.t0, A.dur, A.moving = A.x, A.y, kind, a or 0, t, max(0.05, dur or 0.5), true
    A.anim, A.animT, A.once = "Walk", t, false
  end
  local function act(anim, once, t)
    if A.moving then A.pose, A.poseOnce = anim, once return end
    A.anim, A.animT, A.once = anim, t, once == true
  end
  local function transform(key, t)
    if A.form == key then return end
    A.form, A.formT = key, t
    burst(SPARK, A.x, A.y - 7, 8, 26, t)
    se("SE_M_CHARGE")
  end
  local function exec(q, t)
    local op = q.op
    q.op = false
    if op == "go" then go(q.a, q.b, q.c, t)
    -- (the intro's way home: once the hello has been read (q.b the latest it waits), its line ended as it goes, so it
    -- isn't said again at home -- the bubble hides while Rotom moves and came back with the same line)
    elseif op == "helloHome" then
      if h and Hs.talking(h) and t < q.b then later(t + 0.1, "helloHome", q.a, q.b)
      else
        if h then Hs.quiet(h) end
        go("home", 0, q.a, t)
      end
    elseif op == "act" then act(q.a, q.b, t)
    elseif op == "form" then transform(q.a, t)
    elseif op == "hide" then A.hidden = true
    elseif op == "show" then A.hidden = false
    elseif op == "se" then se(q.a)
    elseif op == "say" then say(q.a, q.b)
    elseif op == "charge" then
      S.chargeSym, S.chargeLeft, S.chargeT = q.a, q.b, t
      local x, y = where("ladder", q.a)
      burst(SPARK, x - 8, y - 7, 10, 30, t)
    elseif op == "heat" then
      S.heat, S.heatLeft, S.heatT = 2, q.a, t
    elseif op == "frost" then
      local res = P.res
      for k = 1, 15 do
        if res and res.ev.cells[k] then frostOn[k], frostSym[k] = true, disp[floor((k - 1) / 3) + 1][(k - 1) % 3 + 1] end
      end
      S.frostLeft = q.a
    end
  end
  local function runLater(t)
    for i = 1, #Q do
      local q = Q[i]
      if q.op and t >= q.at then exec(q, t) end
    end
  end

  -- ------- the machine tells what happened

  function Ro.open(t, stops)
    for r = 1, 5 do
      for i = 1, 3 do disp[r][i] = Sl.at(r, stops[r], i - 2) end
    end
    local cold, charge, heat = Sl.cold and Sl.cold(), Sl.charged and Sl.charged(), Sl.heat and Sl.heat()
    if cold then
      S.frostLeft = cold.left
      for k = 1, 15 do
        local f = tonumber(cold.cells[k]) or 0
        frostOn[k], frostSym[k], frost[k] = f ~= 0, f, f ~= 0 and 1 or 0
        if f ~= 0 then disp[floor((k - 1) / 3) + 1][(k - 1) % 3 + 1] = f end
      end
    end
    if charge then S.chargeSym, S.chargeLeft = charge.sym, charge.left end
    if heat then S.heat, S.heatLeft, S.heatOn = heat.mult, heat.left, 1 end
    A.form = homeForm()
    A.intro = t
  end
  function Ro.close() clearLater() end

  function Ro.input()
    if not h then return end
    local t = now()
    if S.betAt and t >= S.betAt then
      say(S.betEvent, 1)
      S.betAt = nil
    end
    -- (idle lines only at home with the machine at rest)
    if A.kind == "home" and not A.moving and not st.spinning and not P.kind then Hs.tick(h) end
  end
  -- (the bet or the lines changed: a word about it once the player has settled on one)
  function Ro.betChanged(dir, top)
    S.betEvent, S.betAt = top and "betMax" or (dir > 0 and "betUp" or "betDown"), now() + 0.7
  end
  function Ro.linesChanged(dir)
    S.betEvent, S.betAt = dir > 0 and "linesUp" or "linesDown", now() + 0.7
  end
  function Ro.broke() say("broke", 2) end

  -- an event's name on its plate, what it does under it
  local function plate(kind, note, sym, t)
    P.plate, P.plateT, P.plateEnd, P.note, P.noteSym = kind, t, nil, note or "", sym or 0
  end
  local function endIntro(t)
    if not A.intro then return end
    A.intro = nil
    clearLater()
    if h then Hs.quiet(h) end
    if A.placed then go("home", 0, 0.4, t) end
  end

  -- a spin began: what's frozen stays where it is; Overcharge and Hot Streak play while the reels turn
  function Ro.spun(res, t)
    endIntro(t)
    S.betAt = nil
    P.kind, P.land, P.plateEnd = nil, nil, P.plateEnd or t
    for r = 1, 5 do S.wild[r] = false end
    for k = 1, 15 do
      frostOn[k] = res.frozen[k]
      if frostOn[k] then frostSym[k] = res.grid0[floor((k - 1) / 3) + 1][(k - 1) % 3 + 1] end
    end
    local kind = res.event
    if kind == "charge" then
      clearLater()
      P.kind, P.t0, P.dur, P.res = kind, t, PRE.charge, res
      plate(kind, T.f("slots.note.charge", Sl.CHARGE_SPINS), res.ev.sym, t)
      go("ladder", res.ev.sym, 0.45, t)
      later(t + 0.46, "act", "Attack", true)
      later(t + NUDGE_AT, "charge", res.ev.sym, Sl.CHARGE_SPINS)
      later(t + NUDGE_AT, "se", "SE_M_THUNDERBOLT")
      later(t + 1.0, "go", "home", 0, 0.4)
      say("charge", 3, t + 1.5)
      P.plateEnd = t + PRE.charge - 0.4
      return PRE.charge
    elseif kind == "heat" then
      clearLater()
      P.kind, P.t0, P.dur, P.res = kind, t, PRE.heat, res
      plate(kind, T.f("slots.note.heat", Sl.HEAT_SPINS), 0, t)
      if A.kind ~= "home" or A.moving then go("home", 0, 0.3, t) end
      later(t + 0.3, "form", "rotom_heat")
      later(t + 0.32, "act", "Charge", false)
      later(t + 0.45, "heat", Sl.HEAT_SPINS)
      later(t + 0.45, "se", "SE_M_EMBER")
      later(t + 1.1, "act", "Idle", false)
      say("heat", 3, t + PRE.heat + 0.4)
      P.plateEnd = t + PRE.heat - 0.4
      return PRE.heat
    end
    return 0
  end

  -- two Bonus are down and a reel is held back: Rotom goes over to watch it come (it changes nothing)
  function Ro.tease(r, t)
    if P.kind or A.intro then return end
    if A.kind == "watch" then
      if A.ka ~= r then
        go("watch", r, 0.25, t)
        A.pose, A.poseOnce = "Charge", false
      end
    elseif A.kind == "home" and not A.moving then
      go("watch", r, 0.35, t)
      A.pose, A.poseOnce = "Charge", false
    end
  end
  function Ro.landed(r, col)
    local d = disp[r]
    d[1], d[2], d[3] = col[1], col[2], col[3]
  end

  -- the cell that changes at `at` (the first time it's asked wins)
  local function switch(k, at) if sw[k] < 0 or at < sw[k] then sw[k] = at end end

  -- what plays once the reels have stopped -> how long
  function Ro.event(res, t)
    local kind = res.event
    if not kind or PRE[kind] then return 0 end
    clearLater()
    local ev = res.ev
    P.kind, P.t0, P.res, P.emitAt, P.land = kind, t, res, t, nil
    for r = 1, 5 do
      local a, b = disp[r], was[r]
      b[1], b[2], b[3] = a[1], a[2], a[3]
    end
    for k = 1, 15 do sw[k], fall[k] = -1, 0 end
    local form = FORM[kind]
    if form then
      later(t, "form", form)
    end
    if kind == "nudge" then
      plate(kind, T.f("slots.note.nudge", ev.reel), 0, t)
      go("reel", ev.reel, 0.45, t)
      later(t + 0.46, "act", "Attack", true)
      later(t + NUDGE_AT, "se", "SE_M_THUNDER_WAVE")
      P.dur = NUDGE_AT + NUDGE_T + 0.3
    elseif kind == "mow" then
      plate(kind, ev.n == 1 and T("slots.note.mow1") or T.f("slots.note.mow", ev.n), 0, t)
      later(t + 0.25, "go", "line", 1, LEAD - 0.27)
      for i = 1, ev.n do
        local s0 = LEAD + (i - 1) * PASS_GAP
        later(t + s0, "se", "SE_M_CUT")
        local row = LINES[ev.lines[i]]
        for r = 1, 5 do
          local k = (r - 1) * 3 + row[r] + 2
          if not res.frozen[k] then
            local f = (r - 0.5) / 5
            if i % 2 == 0 then f = 1 - f end
            switch(k, s0 + PASS * (0.08 + 0.84 * f))
          end
        end
      end
      P.dur = LEAD + (ev.n - 1) * PASS_GAP + PASS + 0.55
    elseif kind == "wash" then
      plate(kind, T("slots.note.wash"), ev.sym, t)
      later(t + 0.25, "go", "perch", 0, LEAD - 0.27)
      later(t + LEAD, "se", "SE_M_WHIRLPOOL")
      later(t + 1.35, "act", "Charge", false)
      later(t + 2.15, "act", "Attack", true)
      later(t + 2.15, "se", "SE_M_BUBBLE")
      local row = LINES[ev.line]
      for i = 1, ev.n do
        local r = ev.reels[i]
        switch((r - 1) * 3 + row[r] + 2, 2.65)
      end
      P.dur = 3.0
    elseif kind == "wind" then
      plate(kind, T("slots.note.wind"), 0, t)
      later(t + 0.25, "go", "fan", 0, LEAD - 0.27)
      for i = 1, ev.gusts do
        later(t + LEAD + (i - 1) * GUST, "act", "Attack", true)
        later(t + LEAD + (i - 1) * GUST, "se", "SE_M_GUST")
      end
      P.dur = LEAD + ev.gusts * GUST + 0.15
    elseif kind == "cold" then
      plate(kind, T.f("slots.note.cold", Sl.COLD_SPINS), 0, t)
      later(t + 0.25, "go", "perch", 0, LEAD - 0.27)
      later(t + LEAD, "act", "Attack", true)
      later(t + LEAD, "se", "SE_M_ICY_WIND")
      later(t + LEAD + 0.25, "frost", Sl.COLD_SPINS)
      later(t + LEAD + 0.6, "se", "SE_ICE_CRACK")
      P.dur = LEAD + 1.15
    elseif kind == "volt" then
      plate(kind, T("slots.note.volt"), 0, t)
      if A.kind ~= "home" or A.moving then go("home", 0, 0.2, t) end
      later(t + 0.02, "act", "Emit", false)
      later(t + 0.02, "se", "SE_M_CHARGE")
      later(t + 0.4, "go", "off", 0, 0.4)
      later(t + 0.45, "se", "SE_WARP_OUT")
      later(t + 0.82, "hide")
      later(t + 0.95, "se", "SE_THUNDER")
      P.dur = VOLT_ROLL
    end
    return P.dur
  end
  -- (a Volt Switch's respin started; it landed -> how long the reels going wild takes)
  function Ro.voltRoll(t) P.land = nil end
  function Ro.voltLanded(res, t)
    local v = res.volt
    P.land, P.vsw, S.wildT = t, v.switched, t
    local n = 0
    for k = 1, 15 do sw[k] = -1 end
    for r = 1, 5 do
      local a, b = disp[r], was[r]
      b[1], b[2], b[3] = a[1], a[2], a[3]
      S.wild[r] = v.wild[r]
      if v.wild[r] then
        local at = 0.2 + n * 0.42
        n = n + 1
        for i = 1, 3 do sw[(r - 1) * 3 + i] = (t - P.t0) + at + 0.1 end
        later(t + at, "se", "SE_M_THUNDERBOLT")
      end
    end
    P.n = n
    P.dur = (t - P.t0) + 0.2 + n * 0.42 + 0.45
    return 0.2 + n * 0.42 + 0.45
  end
  -- (the player won't wait: the event as it ends)
  function Ro.skip(t)
    if not P.kind or P.kind == "volt" then return false end
    for i = 1, #Q do
      local q = Q[i]
      if q.op and q.op ~= "go" and q.op ~= "act" then exec(q, t) end
      q.op = false
    end
    P.t0 = t - P.dur
    return true
  end

  -- the spin is over: the cells as the model left them, Rotom on its way home, a line for what came of it
  function Ro.finish(res, t, pays, tier, wait)
    local kind = res.event
    local v = kind == "volt"
    local g = v and res.volt.grid or res.grid
    for r = 1, 5 do
      local a, b = g[r], disp[r]
      b[1], b[2], b[3] = a[1], a[2], a[3]
      S.wild[r] = v and res.volt.wild[r] or false
    end
    -- (a win: a spark of its own at home)
    if tier and tier <= 4 and A.kind == "home" and not A.moving and not P.kind then
      act((tier <= 3 and A.form == "rotom") and "Emit" or "Charge", true, t)
    end
    if P.kind and PRE[P.kind] then
      P.kind = nil
    elseif P.kind then
      P.kind, P.plateEnd, P.land = nil, t, nil
      clearLater()
      A.shake, A.big = 0, 0
      if v then
        -- (back from the reels: it's there on its dock again, in a flash)
        A.hidden = false
        A.x, A.y = where("home")
        A.kind, A.moving, A.anim, A.animT, A.once = "home", false, "Emit", t, true
        burst(SPARK, A.x, A.y - 7, 12, 34, t)
        se("SE_WARP_IN")
      else
        go("home", 0, 0.5, t)
      end
    elseif A.kind == "watch" then
      go("home", 0, 0.45, t)
    end
    -- (what's kept, as the model has it now: the charge and the frost a spin shorter, the streak a step on)
    if res.charge then
      S.chargeLeft = res.chargeLeft
      if res.chargeLeft <= 0 then S.chargeSym = 0 end
    end
    if res.heat > 1 then
      if res.heatNext ~= S.heat then S.heatT = t end
      S.heat, S.heatLeft = res.heatNext, res.heatLeft
      if res.heatNext > res.heat and res.heatNext > 0 then se("SE_M_FLAME_WHEEL") end
    end
    local thawed = false
    for k = 1, 15 do
      if frostOn[k] and res.coldLeft <= 0 then frostOn[k], thawed = false, true end
    end
    if kind ~= "cold" then S.frostLeft = res.coldLeft end
    if thawed then se("SE_ICE_BREAK") end
    -- (its line: the event's when it came to something, a shrug when it didn't; then the win by its size)
    local back = t + (P.plate and 0.75 or 0.1)
    S.dry = pays > 0 and 0 or S.dry + 1
    local said = false
    if kind and not PRE[kind] then
      if kind == "cold" then say("cold", 3, back) said = true
      elseif pays > res.base then say(kind, 3, back) said = true
      else say("oops", 2, back) said = true end
    end
    if tier == 1 then say("jackpot", 3, back)
    elseif tier == 2 then say("mega", 3, back)
    elseif said then return
    elseif res.freeAdded > 0 then say("free", 3, t + (wait or 0) + 0.4)
    elseif res.freeTotal then say("freeEnd", 2, t + (wait or 0) + 0.4)
    elseif res.heat > 1 and res.heatNext == 0 then say("heatOut", 2, back)
    elseif res.heat > 1 and res.heatNext > res.heat then say("heatUp", 2, back)
    elseif tier == 3 then say("big", 2, back)
    elseif tier == 4 and hash(t, 3) < 0.6 then say("win", 1, back)
    elseif st.teaseFrom and res.scatters < 3 and pays == 0 then say("tease", 2, back)
    elseif pays == 0 and S.dry > 0 and S.dry % 9 == 0 then say("dry", 1, back)
    end
  end

  -- ------- a stopped reel's cell, now

  function Ro.frozen(r, i)
    local k = (r - 1) * 3 + i
    return frostOn[k] and frostSym[k] or 0
  end
  function Ro.charge() return S.chargeSym, S.chargeLeft, now() - S.chargeT end
  function Ro.heatShown() return S.heat, S.heatLeft end
  function Ro.playing() return P.kind end

  -- (a symbol turning over: something else of its reel each moment)
  local function blurSym(r, i, clock)
    local reel = REELS[r]
    return reel[(floor(clock * 17) + r * 7 + i * 3) % #reel + 1]
  end
  function Ro.cell(r, i, clock)
    local kind = P.kind
    if not kind or PRE[kind] then return disp[r][i], 1, 1, 0, 1 end
    local res = P.res
    local k = (r - 1) * 3 + i
    local tau = clock - P.t0
    if kind == "wind" then
      local ev = res.ev
      local gust = max(1, min(ev.gusts, floor((tau - LEAD) / GUST) + 1))
      local u = tau - LEAD - (gust - 1) * GUST
      if tau < LEAD then return was[r][i], 1, 1, 0, 1 end
      if u < 0.5 then
        local g0 = gust == 1 and was or ev.g[gust - 1]
        if ev.blown[gust][k] and u > 0.04 * r then return 0, 1, 1, 0, 1 end
        return g0[r][i], 1, 1, 0, 1
      end
      local f = ev.fall[gust][k]
      if f == 0 then return ev.g[gust][r][i], 1, 1, 0, 1 end
      local e = K.outCubic((u - 0.5 - 0.03 * r) / 0.4)
      return ev.g[gust][r][i], 1, 1, -f * geo.ch * (1 - e), 1
    end
    local at = sw[k]
    if at < 0 then return disp[r][i], 1, 1, 0, 1 end
    local g = kind == "volt" and res.volt.grid or res.grid
    if kind == "mow" then
      if tau < at then return was[r][i], 1, 1, 0, 1 end
      if tau < at + 0.32 then return blurSym(r, i, clock), 1, 0.75, 0, 1.45 end
      local e = min(1, (tau - at - 0.32) / 0.2)
      return g[r][i], 1.22 - 0.22 * e, 1, 0, 1
    elseif kind == "wash" then
      -- (taken at LEAD, back at `at`: in between it's in the wash, drawn over the reels)
      if tau < LEAD then return was[r][i], 1, 1, 0, 1 end
      if tau < at then return 0, 1, 1, 0, 1 end
      local e = min(1, (tau - at) / 0.22)
      return g[r][i], 1.3 - 0.3 * e, 1, 0, 1
    elseif kind == "volt" then
      if not P.land or tau < at then return disp[r][i], 1, 1, 0, 1 end
      local e = min(1, (tau - at) / 0.22)
      return g[r][i], 1.3 - 0.3 * e, 1, 0, 1
    end
    return disp[r][i], 1, 1, 0, 1
  end

  -- ------- drawing (nothing made here)

  local function cellX(r) return geo.rx + (r - 1) * (geo.cw + geo.gap) end
  local function cellY(i) return geo.ry + (i - 1) * geo.ch end

  -- a jagged bolt from one point to another (six steps; `seed` its shape, which flickers)
  local function bolt(x1, y1, x2, y2, seed, c, a, w, clock)
    local g = G()
    local f = floor(clock * 24)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.5 then return end
    local nx, ny = -dy / len, dx / len
    local j = min(4.5, len * 0.13)
    local o1, o2, o3 = (hash(seed, f) - 0.5) * 2 * j, (hash(seed + 1, f) - 0.5) * 2 * j, (hash(seed + 2, f) - 0.5) * 2 * j
    local o4, o5 = (hash(seed + 3, f) - 0.5) * 2 * j, (hash(seed + 4, f) - 0.5) * 2 * j
    local X, Y = K.X, K.Y
    for pass = 1, 2 do
      if pass == 1 then
        K.col(c, a * 0.45)
        g.setLineWidth(max(2, w * 2.6 * K.sc))
      else
        K.col(BOLT_HI, a)
        g.setLineWidth(max(1, w * K.sc))
      end
      g.line(X(x1), Y(y1),
        X(x1 + dx / 6 + nx * o1), Y(y1 + dy / 6 + ny * o1), X(x1 + dx / 3 + nx * o2), Y(y1 + dy / 3 + ny * o2),
        X(x1 + dx / 2 + nx * o3), Y(y1 + dy / 2 + ny * o3), X(x1 + dx * 2 / 3 + nx * o4), Y(y1 + dy * 2 / 3 + ny * o4),
        X(x1 + dx * 5 / 6 + nx * o5), Y(y1 + dy * 5 / 6 + ny * o5), X(x2), Y(y2))
    end
  end

  local function drawParticles(clock)
    local g = G()
    for i = 1, NP do
      local p = PT[i]
      if p.live then
        local age = clock - p.t0
        if age > p.life then
          p.live = false
        elseif age >= 0 then
          local k = age / p.life
          local x, y = p.x + p.vx * age, p.y + p.vy * age
          local a = 1 - k
          local kind = p.kind
          if kind == SPARK then
            K.col(k < 0.4 and BOLT_HI or BOLT, a)
            g.setLineWidth(max(1, 0.4 * K.sc))
            g.line(K.X(x), K.Y(y), K.X(x - p.vx * 0.05), K.Y(y - p.vy * 0.05))
          elseif kind == GRASS then
            y = y + 46 * age * age
            K.col(i % 2 == 0 and GRASS_C or GRASS_HI, a)
            g.rectangle("fill", K.X(x), K.Y(y), 1.1 * K.sc, 0.6 * K.sc)
          elseif kind == BUBBLE then
            K.col(WATER, 0.7 * a)
            g.setLineWidth(max(1, 0.3 * K.sc))
            g.circle("line", K.X(x + sin(age * 9 + i) * 0.8), K.Y(y), (0.7 + p.s * 0.9) * K.sc)
          elseif kind == FLAME then
            local r = (1.5 - k) * p.s
            K.col(k < 0.45 and HOT_HI or HOT, 0.85 * a)
            g.circle("fill", K.X(x + sin(age * 11 + i) * 0.5), K.Y(y), max(0.3, r) * K.sc)
          elseif kind == SNOW then
            K.col(ICE_HI, a)
            g.rectangle("fill", K.X(x), K.Y(y + sin(age * 7 + i) * 0.6), 0.8 * K.sc, 0.8 * K.sc)
          else
            K.col(ICE_HI, 0.8 * a)
            g.rectangle("fill", K.X(x), K.Y(y), (8 + p.s * 9) * K.sc, max(1, 0.5 * K.sc))
            K.col(EC.wind, 0.35 * a)
            g.rectangle("fill", K.X(x - 3), K.Y(y + 0.7), (6 + p.s * 6) * K.sc, max(1, 0.35 * K.sc))
          end
        end
      end
    end
  end

  -- the frost on the cells that stay: a pane of ice, crystals at its corners, a pip for each spin left
  local function drawFrost(clock)
    local g = G()
    local dt = S.dt
    for k = 1, 15 do
      local lvl = K.approach(frost[k], frostOn[k] and 1 or 0, dt, 7)
      frost[k] = lvl
      if lvl > 0.01 then
        local r, i = floor((k - 1) / 3) + 1, (k - 1) % 3 + 1
        local x, y, w, hh = cellX(r) + 0.5, cellY(i) + 0.5, geo.cw - 1, geo.ch - 1
        local b = K.R(x, y, w, hh)
        K.col(ICE, 0.3 * lvl)
        K.box("fill", b, 1.8)
        K.col(ICE_HI, 0.14 * lvl)
        K.box("fill", K.R(x, y, w, hh * 0.38), 1.8)
        K.ring(b, 1.8, ICE_HI, 0.85 * lvl, 0.55)
        -- (crystals growing in from the corners)
        local c = min(w, hh) * 0.3 * lvl
        K.col(ICE_HI, 0.9 * lvl)
        g.setLineWidth(max(1, 0.35 * K.sc))
        local X, Y = K.X, K.Y
        for q = 0, 3 do
          local cx, cy = q % 2 == 0 and x or x + w, q < 2 and y or y + hh
          local sx, sy = q % 2 == 0 and 1 or -1, q < 2 and 1 or -1
          g.line(X(cx), Y(cy), X(cx + sx * c), Y(cy + sy * c))
          g.line(X(cx + sx * c * 0.45), Y(cy + sy * c * 0.45), X(cx + sx * c * 0.9), Y(cy + sy * c * 0.28))
          g.line(X(cx + sx * c * 0.45), Y(cy + sy * c * 0.45), X(cx + sx * c * 0.28), Y(cy + sy * c * 0.9))
        end
        glow(x + w * 0.5, y + hh * 0.5, w * 0.6, hh * 0.6, ICE, 0.16 * lvl * (0.7 + 0.3 * sin(clock * 2 + k)))
        -- (the spins it has left)
        local n = S.frostLeft
        for q = 1, n do
          local px = x + w / 2 + (q - (n + 1) / 2) * 2.6
          K.col(DARK, 0.6 * lvl)
          g.circle("fill", K.X(px), K.Y(y + hh - 1.9), 1.15 * K.sc)
          K.col(ICE_HI, lvl)
          g.circle("fill", K.X(px), K.Y(y + hh - 1.9), 0.75 * K.sc)
        end
      end
    end
  end

  -- a reel gone wild (a Volt Switch): a live frame round it
  local function drawWild(clock)
    local since = clock - S.wildT
    for r = 1, 5 do
      if S.wild[r] and (P.kind ~= "volt" or (P.land and clock - P.t0 >= sw[(r - 1) * 3 + 1])) then
        local x, y, w, hh = cellX(r), geo.ry, geo.cw, geo.rh
        local p = 0.6 + 0.4 * sin(clock * 9 + r)
        glow(x + w / 2, y + hh / 2, w * 0.9, hh * 0.62, BOLT, 0.3 * p)
        K.ring(K.R(x + 0.3, y + 0.3, w - 0.6, hh - 0.6), 2, BOLT, 0.55 + 0.4 * p, 0.8)
        if since < 0 or since > 0.3 then
          bolt(x + 0.6, y + hh * hash(r, floor(clock * 3)), x + w - 0.6, y + hh * hash(r + 5, floor(clock * 3)), r * 11, BOLT,
            0.5 * p, 0.3, clock)
        end
      end
    end
  end

  -- Nudge: the bolt down the reel, the way it's pushed
  local function drawNudge(clock, tau)
    local ev = P.res.ev
    local u = tau - NUDGE_AT
    if u < -0.04 or u > 0.42 then return end
    local x, y, w, hh = cellX(ev.reel), geo.ry, geo.cw, geo.rh
    local a = 1 - max(0, u) / 0.42
    K.col(EC.nudge, 0.16 * a)
    K.box("fill", K.R(x, y, w, hh), 2)
    bolt(x + w / 2, y + geo.ch * 0.5, x + w / 2, ev.dir > 0 and y + 1 or y + hh - 1, 31, EC.nudge, a, 0.45, clock)
    -- (three arrows the way the reel goes)
    local g = G()
    local up = ev.dir > 0
    for q = 0, 2 do
      local cy = y + hh * (0.3 + 0.2 * q) + (up and -1 or 1) * u * 16
      local s = 2.2
      K.col(BOLT_HI, a * (0.9 - q * 0.2))
      if up then g.polygon("fill", K.X(x + w / 2), K.Y(cy - s), K.X(x + w / 2 - s), K.Y(cy + s * 0.6), K.X(x + w / 2 + s), K.Y(cy + s * 0.6))
      else g.polygon("fill", K.X(x + w / 2), K.Y(cy + s), K.X(x + w / 2 - s), K.Y(cy - s * 0.6), K.X(x + w / 2 + s), K.Y(cy - s * 0.6)) end
    end
  end

  -- Overcharge: the bolt from Rotom to the symbol it charges
  local function drawCharge(clock, tau)
    local u = tau - NUDGE_AT
    if u < 0 or u > 0.4 then return end
    local sym = P.res.ev.sym
    local a = 1 - u / 0.4
    if geo.ladOn and geo.ladY[sym] then
      bolt(A.x - 4, A.y - 8, geo.ladRX[sym] - geo.ladCW * 0.5, geo.ladY[sym] + geo.ladRh / 2, 47, EC.charge, a, 0.5, clock)
    else
      bolt(A.x - 4, A.y - 8, geo.bandX + geo.bandW - CHIP_W / 2, geo.bandY + geo.bandH / 2, 47, EC.charge, a, 0.5, clock)
    end
  end

  -- Mow: each line's path cut as the mower passes, grass flying behind it
  local function drawMow(clock, tau)
    local g = G()
    local ev = P.res.ev
    local x0, x1 = geo.rx - 9, geo.rx + geo.rw + 9
    K.scissor(K.R(geo.rx, geo.ry, geo.rw, geo.rh))
    for i = 1, ev.n do
      local u = (tau - LEAD - (i - 1) * PASS_GAP) / PASS
      if u > 0 then
        local line = LINES[ev.lines[i]]
        local p = min(1, u)
        local from, to = x0, x0 + (x1 - x0) * p
        if i % 2 == 0 then from, to = x1 - (x1 - x0) * p, x1 end
        local fade = u > 1 and max(0, 1 - (u - 1) * 0.8) or 1
        -- (the cut: short steps along the line, a wide soft band and a bright thread)
        local steps = 24
        for pass = 1, 2 do
          if pass == 1 then
            K.col(GRASS_C, 0.3 * fade)
            g.setLineWidth(geo.ch * 0.42 * K.sc)
          else
            K.col(GRASS_HI, 0.9 * fade)
            g.setLineWidth(max(1, 0.5 * K.sc))
          end
          local px, py = from, lineAt(from, line)
          for q = 1, steps do
            local qx = from + (to - from) * q / steps
            local qy = lineAt(qx, line)
            g.line(K.X(px), K.Y(py), K.X(qx), K.Y(qy))
            px, py = qx, qy
          end
        end
      end
    end
    K.scissor(nil)
    -- (grass off the mower while it rides)
    if A.kind == "ride" and clock >= P.emitAt then
      P.emitAt = clock + 0.03
      puff(GRASS, A.x + (A.flip and 5 or -5), A.y - 3, (A.flip and 1 or -1) * (10 + 20 * hash(clock, 1)), -18 - 22 * hash(clock, 2),
        0.55, 1, clock)
    end
  end
  -- (the mower's place on its ride -> true while it rides)
  local function mowRide(clock)
    local ev = P.res.ev
    local tau = clock - P.t0
    local i = floor((tau - LEAD) / PASS_GAP) + 1
    if tau < LEAD or i > ev.n then
      if A.kind == "ride" then A.kind, A.moving = "stay", false end
      return false
    end
    local u = (tau - LEAD - (i - 1) * PASS_GAP) / PASS
    local x0, x1 = geo.rx - 9, geo.rx + geo.rw + 9
    local odd = i % 2 == 1
    local p = K.inOut(min(1, u))
    local x = odd and x0 + (x1 - x0) * p or x1 - (x1 - x0) * p
    A.kind, A.moving, A.flip = "ride", false, not odd
    A.x, A.y = x, lineAt(x, LINES[ev.lines[i]]) + geo.ch * 0.3
    if A.anim ~= "Walk" then A.anim, A.animT, A.once = "Walk", clock, false end
    -- (between two rides: up or down to the next line's end)
    if u > 1 and i < ev.n then
      local e = K.inOut((u - 1) / (PASS_GAP / PASS - 1))
      local ny = lineAt(x, LINES[ev.lines[i + 1]]) + geo.ch * 0.3
      A.y = A.y + (ny - A.y) * e
      A.flip = odd
    end
    return true
  end

  -- Wash: the line it works on, its cells drawn into the washer and given back
  local function drawWash(clock, tau)
    local g = G()
    local ev = P.res.ev
    local line = LINES[ev.line]
    local a = min(1, tau / 0.3) * (tau > 2.7 and max(0, 1 - (tau - 2.7) / 0.3) or 1)
    -- (the line: a thread of water through its cells)
    K.scissor(K.R(geo.rx, geo.ry, geo.rw, geo.rh))
    local x0, x1 = geo.rx, geo.rx + geo.rw
    for pass = 1, 2 do
      if pass == 1 then
        K.col(WATER, 0.22 * a)
        g.setLineWidth(geo.ch * 0.34 * K.sc)
      else
        K.col(ICE_HI, 0.8 * a)
        g.setLineWidth(max(1, 0.45 * K.sc))
      end
      local px, py = x0, lineAt(x0, line)
      for q = 1, 20 do
        local qx = x0 + (x1 - x0) * q / 20
        local qy = lineAt(qx, line) + sin(clock * 6 + q * 0.9) * 0.5
        g.line(K.X(px), K.Y(py), K.X(qx), K.Y(qy))
        px, py = qx, qy
      end
    end
    K.scissor(nil)
    local wx, wy = A.x - 3, A.y - 11
    local s = geo.sym
    for i = 1, ev.n do
      local r = ev.reels[i]
      local row = line[r] + 2
      local cx, cy = cellX(r) + geo.cw / 2, cellY(row) + geo.ch / 2
      K.ring(K.R(cellX(r) + 0.6, cellY(row) + 0.6, geo.cw - 1.2, geo.ch - 1.2), 2, WATER, 0.85 * a, 0.7)
      if tau >= LEAD and tau < 1.35 then
        -- (in: a turn round the way there, getting smaller)
        local e = K.inOut((tau - LEAD - 0.06 * i) / 0.52)
        local k = 1 - 0.8 * e
        local x = cx + (wx - cx) * e + sin(e * pi) * 7 * (i == 1 and 1 or -1)
        local y = cy + (wy - cy) * e - sin(e * pi) * 6
        if e < 1 then symbol(was[r][row], x - s * k / 2, y - s * k / 2, s * k, 1) end
      elseif tau >= 2.15 and tau < 2.65 then
        local e = K.outCubic((tau - 2.15 - 0.05 * i) / 0.42)
        local k = 0.2 + 0.8 * e
        local x = wx + (cx - wx) * e - sin(e * pi) * 5 * (i == 1 and 1 or -1)
        local y = wy + (cy - wy) * e - sin(e * pi) * 8
        if e > 0 then symbol(P.res.grid[r][row], x - s * k / 2, y - s * k / 2, s * k, 1) end
      elseif tau >= 2.65 and tau < 3.0 and ev.hit[i] then
        local e = (tau - 2.65) / 0.35
        K.ring(K.R(cx - geo.cw * (0.4 + 0.3 * e), cy - geo.ch * (0.4 + 0.3 * e), geo.cw * (0.8 + 0.6 * e), geo.ch * (0.8 + 0.6 * e)),
          3, ICE_HI, 1 - e, 0.9)
        K.sparkle(cx, cy - geo.ch * 0.3, 2.4 * (1 - e) + 1, ICE_HI, 1 - e)
      end
    end
    -- (the wash: bubbles off the washer while it turns)
    if tau >= 1.2 and tau < 2.3 and clock >= P.emitAt then
      P.emitAt = clock + 0.05
      puff(BUBBLE, wx + (hash(clock, 5) - 0.5) * 10, wy - 2, (hash(clock, 6) - 0.5) * 8, -9 - 8 * hash(clock, 7), 0.7, hash(clock, 8), clock)
    end
    A.shake = (tau >= 1.35 and tau < 2.15) and 0.7 or 0
  end

  -- Tailwind: wind across the reels, the low symbols carried off
  local function drawWind(clock, tau)
    if tau < LEAD then return end
    local ev = P.res.ev
    local gust = max(1, min(ev.gusts, floor((tau - LEAD) / GUST) + 1))
    local u = tau - LEAD - (gust - 1) * GUST
    local g = G()
    if u < 0.7 and clock >= P.emitAt then
      P.emitAt = clock + 0.016
      puff(WIND, geo.rx - 4 + hash(clock, 9) * geo.rw * 0.3, geo.ry + geo.rh * hash(clock, 10), 150 + 90 * hash(clock, 11),
        -6 + 12 * hash(clock, 12), 0.55, hash(clock, 13), clock)
    end
    if u >= 0.55 then return end
    local g0 = gust == 1 and was or ev.g[gust - 1]
    local s = geo.sym
    K.scissor(K.R(geo.bx, geo.ry - 2.6, geo.bw, geo.rh + 5.2))
    for r = 1, 5 do
      for i = 1, 3 do
        local k = (r - 1) * 3 + i
        local v = u - 0.04 * r
        if ev.blown[gust][k] and v > 0 then
          local e = v / 0.5
          local cx = cellX(r) + geo.cw / 2 + e * e * (geo.rw * 0.9 + 30)
          local cy = cellY(i) + geo.ch / 2 - sin(e * 2.2) * (5 + 6 * hash(k, gust)) * (i == 1 and 0.4 or 1)
          local sc = 1 - 0.35 * e
          g.push()
          g.translate(K.X(cx), K.Y(cy))
          g.rotate(e * (3 + 4 * hash(k, 3)) * (k % 2 == 0 and 1 or -1))
          g.translate(-K.X(cx), -K.Y(cy))
          symbol(g0[r][i], cx - s * sc / 2, cy - s * sc / 2, s * sc, max(0, 1 - e * e))
          g.pop()
        end
      end
    end
    K.scissor(nil)
  end

  -- Cold Storage: the cold breath from Frost Rotom to each cell it keeps
  local function drawCold(clock, tau)
    local u = tau - LEAD
    if u < 0 or u > 0.9 then return end
    local ev = P.res.ev
    if clock >= P.emitAt then
      P.emitAt = clock + 0.03
      local k = 1 + floor(hash(clock, 14) * 15)
      for _ = 1, 15 do
        if ev.cells[k] then break end
        k = k % 15 + 1
      end
      if ev.cells[k] then
        local r, i = floor((k - 1) / 3) + 1, (k - 1) % 3 + 1
        local tx, ty = cellX(r) + geo.cw * hash(clock, 15), cellY(i) + geo.ch * hash(clock, 16)
        local fx, fy = A.x - 8, A.y - 11
        puff(SNOW, fx, fy, (tx - fx) / 0.45, (ty - fy) / 0.45, 0.45, 1, clock)
      end
    end
  end

  -- Volt Switch: the reels darkened, Rotom huge over them, bolts down the reels it takes
  local function drawVolt(clock, tau)
    local g = G()
    local x, y, w, hh = geo.rx, geo.ry, geo.rw, geo.rh
    local cx, cy = x + w / 2, y + hh / 2
    local inK = K.outCubic((tau - 0.8) / 0.5)
    local land = P.land and clock - P.land or nil
    local out = land and K.outCubic((land - 0.1) / 0.5) or 0
    local a = inK * (1 - out)
    if tau > 0.7 then
      K.col(DARK, 0.38 * a)
      K.box("fill", K.R(x - 1, y - 1, w + 2, hh + 2), 2.6)
      glow(cx, cy, w * 0.6, hh * 0.7, BOLT, 0.3 * a * (0.7 + 0.3 * sin(clock * 12)))
    end
    -- (Rotom over the reels: three times its size; into the reel it takes once they've stopped)
    if a > 0.01 then
      local px = geo.px * 3
      local bx, by = cx, cy + 12 * px
      if P.vsw > 0 and land then
        local e = K.inOut(land / 0.3)
        px = geo.px * (3 - 2 * e)
        bx = cx + (cellX(P.vsw) + geo.cw / 2 - cx) * e
        by = cy + 12 * px
      end
      Ck.sprite("rotom", "Emit", clock, bx, by, Ck.snap(px), false, 0.62 * a + 0.2 * a * sin(clock * 30))
    end
    -- (bolts round the frame while it holds the reels)
    if tau > 0.9 and not land then
      for q = 0, 3 do
        local k = hash(q, floor(clock * 7))
        local k2 = hash(q + 9, floor(clock * 7))
        bolt(x + w * k, q % 2 == 0 and y or y + hh, x + w * k2, q % 2 == 0 and y + hh * 0.35 or y + hh * 0.65, q * 7 + 3, BOLT,
          0.7 * a, 0.35, clock)
      end
    end
    -- (each reel it takes: a bolt down it, a flash)
    if land then
      local n = 0
      for r = 1, 5 do
        if P.res.volt.wild[r] then
          local u = land - (0.2 + n * 0.42)
          n = n + 1
          if u >= 0 and u < 0.4 then
            local f = 1 - u / 0.4
            local rx = cellX(r)
            K.col(BOLT_HI, 0.55 * f)
            K.box("fill", K.R(rx, y, geo.cw, hh), 2)
            bolt(rx + geo.cw / 2, y - 3, rx + geo.cw / 2, y + hh + 1, r * 5, BOLT, f, 0.7, clock)
            bolt(rx + geo.cw * 0.3, y - 3, rx + geo.cw * 0.7, y + hh + 1, r * 5 + 2, BOLT, f * 0.7, 0.4, clock)
            if u < 0.05 and clock >= P.emitAt then
              P.emitAt = clock + 0.2
              burst(SPARK, rx + geo.cw / 2, y + hh / 2, 10, 44, clock)
            end
          end
        end
      end
    end
  end

  -- Rotom itself: floating at its feet's place, turned the way it goes, two faint copies behind it as it zips
  local function drawRotom(clock)
    if A.hidden or not A.placed then return end
    -- (away from its dock it's a size bigger: it has to read over the reels)
    local away = A.kind ~= "home"
    local px = away and Ck.snap(geo.px * 1.34) or geo.px
    local key, anim = A.form, A.anim
    local t = clock - A.animT
    local once = A.once
    if once and t >= Ck.animLen(key, anim) then
      A.anim, A.animT, A.once = "Idle", clock, false
      anim, t, once = "Idle", 0, false
    end
    if not Ck.has(key, anim) then anim = "Idle" end
    -- (it floats: the sheet's own gap under it taken out, so its place is where its body ends)
    local bob = sin(clock * 2.6) * 0.5
    local x, y = A.x, A.y + FLOAT * px - 0.6 + bob
    if A.shake > 0 then x = x + sin(clock * 60) * A.shake end
    -- (talking at home: a little hop on the beat of its words)
    if h and A.kind == "home" and not A.moving and anim == "Idle" and Hs.speaking(h) and sin((clock - h.t) * 26) > 0.2 then y = y - px end
    if away and not A.moving then
      -- (a dark pool and the event's light behind it, so it stands out from the symbols)
      local g = G()
      local c = P.kind and EC[P.kind] or BOLT
      -- (round the frame's middle, which isn't its feet)
      local rec = env.pmdData and env.pmdData[key]
      local an = rec and (rec.anims[anim] or rec.anims.Idle)
      local mx = an and (an.ox + an.w / 2 - rec.gx) * px * (A.flip and -1 or 1) or 0
      K.col(DARK, 0.34)
      g.ellipse("fill", K.X(x + mx), K.Y(y - 14 * px), 14 * px * K.sc, 12 * px * K.sc)
      glow(x + mx, y - 14 * px, 20 * px, 17 * px, c, 0.3)
    end
    if A.moving and not K.retro() then
      local k = (clock - A.t0) / A.dur
      for q = 1, 2 do
        local e = K.inOut(max(0, k - 0.09 * q))
        local tx, ty = where(A.kind, A.ka)
        Ck.sprite(key, anim, t, A.fx + (tx - A.fx) * e, A.fy + (ty - A.fy) * e + FLOAT * px - 0.6, px, A.flip, 0.28 - 0.1 * q)
      end
    end
    if once then Ck.spriteOnce(key, anim, t, x, y, px, A.flip, 1) else Ck.sprite(key, anim, t, x, y, px, A.flip, 1) end
    -- (changing form: a flash of light closing on it)
    local f = (clock - A.formT) / 0.32
    if f >= 0 and f < 1 then
      local g = G()
      glow(x, y - 8, 16 * (1 - f) + 4, 16 * (1 - f) + 4, BOLT, 0.8 * (1 - f))
      K.col(BOLT_HI, 0.85 * (1 - f))
      g.setLineWidth(max(1, 0.5 * K.sc))
      g.circle("line", K.X(x), K.Y(y - 8), (3 + 11 * f) * K.sc)
    end
  end

  -- where Rotom is this frame (its orders kept for later first)
  local function step(clock)
    S.dt = S.lastT and max(0, min(0.1, clock - S.lastT)) or 0
    S.lastT = clock
    local t = now()
    if not A.placed then
      -- (the first frame: in from the right edge to the middle of the reels, hello, then home)
      A.placed = true
      if A.intro then
        A.x, A.y = where("in")
        go("mid", 0, 0.55, t)
        A.pose, A.poseOnce = "Hop", true
        later(t + 0.5, "say", "hello", 2)
        later(t + 1.25, "act", "Hop", true)
        later(t + 2.5, "helloHome", 0.6, t + 6)
        se("SE_M_CHARGE")
      else
        A.x, A.y = where("home")
      end
    end
    runLater(t)
    if P.kind and PRE[P.kind] and t >= P.t0 + P.dur then P.kind = nil end
    if P.kind == "mow" and mowRide(clock) then return end
    local tx, ty = where(A.kind, A.ka)
    if A.kind == "stay" then tx, ty = A.x, A.y end
    if A.moving then
      local k = (t - A.t0) / A.dur
      if k >= 1 then
        A.moving, A.x, A.y = false, tx, ty
        A.anim, A.animT, A.once = A.pose or "Idle", t, A.pose ~= nil and A.poseOnce == true
        A.pose = nil
        -- (facing the reels from where it works)
        if A.kind == "fan" or A.kind == "mid" then A.flip = false elseif A.kind == "perch" then A.flip = true end
        if A.kind == "home" then
          A.flip = false
          if A.intro then A.intro = nil end
          if not P.kind and A.form ~= homeForm() then transform(homeForm(), t) end
        end
      else
        local e = K.inOut(k)
        A.x, A.y = A.fx + (tx - A.fx) * e, A.fy + (ty - A.fy) * e - sin(k * pi) * 3
        if abs(tx - A.fx) > 1 then A.flip = tx < A.fx end
      end
    else
      A.x, A.y = tx, ty
      if A.kind == "home" and not P.kind and A.form ~= homeForm() and clock - A.formT > 0.5 then transform(homeForm(), t) end
    end
  end

  -- the dock: a gunmetal pad with two lamps, a ring of light on it and a beam going up from it (Rotom floats in it)
  local function drawDock(clock)
    local g = G()
    local hx, hy = geo.homeX, geo.homeY
    local home = A.kind == "home" and not A.moving and not A.hidden
    local p = 0.6 + 0.4 * sin(clock * 3.2)
    local c = S.heat > 0 and HOT or BOLT
    K.themeHold(true)
    -- (the beam: wider as it rises, two soft steps)
    local top = geo.bandY + 1
    K.col(c, (home and 0.07 or 0.035) * (0.8 + 0.2 * p))
    g.polygon("fill", K.X(hx - 6.4), K.Y(hy + 0.6), K.X(hx + 6.4), K.Y(hy + 0.6), K.X(hx + 9.4), K.Y(top), K.X(hx - 9.4), K.Y(top))
    g.polygon("fill", K.X(hx - 4.2), K.Y(hy + 0.6), K.X(hx + 4.2), K.Y(hy + 0.6), K.X(hx + 6.4), K.Y(top), K.X(hx - 6.4), K.Y(top))
    glow(hx, hy - 6, 10.5, 9, c, (home and 0.24 or 0.1) * p)
    -- (the pad: a chamfered base, the ring on top, its lamps)
    K.col(DARK, 0.4)
    g.ellipse("fill", K.X(hx), K.Y(hy + 3.4), 10.2 * K.sc, 1.1 * K.sc)
    Ck.chamfer(K.R(hx - 10, hy + 0.6, 20, 2.8), 1.1, RK.gunmetal, 0.97, RK.amber, 0.8)
    K.col(RK.slate, 1)
    g.ellipse("fill", K.X(hx), K.Y(hy + 0.7), 7.2 * K.sc, 1.35 * K.sc)
    K.col(RK.obsidian, 1)
    g.ellipse("fill", K.X(hx), K.Y(hy + 0.7), 6 * K.sc, 1.0 * K.sc)
    K.col(c, 0.55 + 0.45 * p)
    g.setLineWidth(max(1, 0.35 * K.sc))
    g.ellipse("line", K.X(hx), K.Y(hy + 0.7), 6 * K.sc, 1.0 * K.sc)
    glow(hx, hy + 0.7, 7, 1.6, c, 0.5 * p)
    for q = -1, 1, 2 do
      K.col(home and RK.green or RK.amber, home and 0.95 or (floor(clock * 4) % 2 == 0 and 0.95 or 0.3))
      g.rectangle("fill", K.X(hx + q * 8.6 - 0.5), K.Y(hy + 1.7), 1 * K.sc, 0.8 * K.sc)
    end
    K.themeHold(false)
  end

  -- the heat meter beside the dock: four bars (x2 to x5), the spins left under them, the x in force
  local function drawHeat(x, y, w, hh, clock)
    local g = G()
    local on = K.approach(S.heatOn, S.heat > 0 and 1 or 0, S.dt, 6)
    S.heatOn = on
    if on < 0.02 then return 0 end
    local f0 = K.getFade()
    K.setFade(f0 * on)
    K.themeHold(true)
    local b = K.R(x, y + 1, w, hh - 2)
    Ck.chamfer(b, 1.6, RK.obsidian, 0.9, HOT, 0.85)
    local since = clock - S.heatT
    local pop = since >= 0 and since < 0.3 and 1 + 0.5 * (1 - since / 0.3) or 1
    local mult = max(2, S.heat)
    local n = Sl.HEAT_MAX - 1
    local bw, bh = 2.1, (hh - 9.5) / n
    for q = 1, n do
      local by = y + hh - 5.2 - q * bh
      local lit = q <= mult - 1
      if lit then
        K.grad(K.R(x + 2, by + 0.35, bw + q * 0.5, bh - 0.7), 0.4, HOT_HI, HOT)
      else
        K.col(RK.slate, 0.9)
        K.box("fill", K.R(x + 2, by + 0.35, bw + q * 0.5, bh - 0.7), 0.4)
      end
    end
    glow(x + 4, y + hh * 0.5, 6, hh * 0.6, HOT, 0.3 * (0.7 + 0.3 * sin(clock * 11)))
    local tx = x + 7.2
    local label = timesText(mult)
    local fs = 6.2 * pop
    K.bold(label, tx - (fs - 6.2) * 0.4, y + hh * 0.5 - fs * 0.74, fs, HOT_HI, "center", w - 8.4)
    -- (the spins left: pips under the x)
    local left = S.heatLeft
    for q = 1, Sl.HEAT_SPINS do
      local px = x + 7.6 + (q - 1) * 2.3
      K.col(q <= left and HOT_HI or RK.slate, q <= left and 1 or 0.8)
      g.circle("fill", K.X(px + 0.7), K.Y(y + hh - 3.6), 0.75 * K.sc)
    end
    K.themeHold(false)
    K.setFade(f0)
    -- (flames off its top while it burns)
    if S.heat > 0 and clock >= (S.flameAt or 0) then
      S.flameAt = clock + 0.07
      puff(FLAME, x + 3 + hash(clock, 17) * 3, y + hh - 6 - (mult - 1) * bh, (hash(clock, 18) - 0.5) * 3, -7 - 5 * hash(clock, 19), 0.5,
        0.7 + 0.5 * hash(clock, 20), clock)
    end
    return (w + 1.5) * on
  end
  -- the charged symbol, where there's no ladder to show it on: the symbol, x2, the spins left
  local function drawChip(x, y, w, hh, clock)
    if S.chargeSym <= 0 then return 0 end
    local since = clock - S.chargeT
    local p = since >= 0 and since < 0.4 and 1 - since / 0.4 or 0
    K.themeHold(true)
    local b = K.R(x, y + 2.5, w, hh - 5)
    Ck.chamfer(b, 1.6, RK.obsidian, 0.9, EC.charge, 0.85)
    if p > 0 then
      K.col(BOLT_HI, 0.6 * p)
      K.box("fill", b, 1)
    end
    local s = min(hh - 7, 9)
    symbol(S.chargeSym, x + 1.4, y + (hh - s) / 2, s, 1)
    K.bold(timesText(2), x + s + 2, y + hh / 2 - 4.6, 4.4, EC.charge)
    K.text(numText(S.chargeLeft), x + s + 2, y + hh / 2 + 0.3, 3.2, RK.ash)
    K.themeHold(false)
    return w + 1.5
  end

  -- how much of the marquee's sign is covered: the plate, or Rotom's line
  local function plateAlpha(clock)
    if not P.plate then return 0 end
    local a = min(1, (clock - P.plateT) / 0.22)
    if P.plateEnd then
      local o = (clock - P.plateEnd - 0.45) / 0.25
      if o >= 1 then
        P.plate = nil
        return 0
      end
      if o > 0 then a = a * (1 - o) end
    end
    return max(0, a)
  end
  local function bubbleShown()
    if not h then return false end
    return (A.kind == "home" or A.kind == "mid") and not A.hidden and (A.kind == "mid" or not A.moving)
  end
  function Ro.band(clock)
    step(clock)
    local x0, x1 = geo.bandX + DOCK_W, geo.bandX + geo.bandW
    geo.heatX = x0
    if S.heat > 0 or S.heatOn > 0.02 then x0 = x0 + (HEAT_W + 1.5) * max(S.heatOn, S.heat > 0 and 0.02 or 0) end
    if S.chargeSym > 0 and not geo.ladOn then x1 = x1 - CHIP_W - 1.5 end
    geo.contX, geo.contW = x0, max(10, x1 - x0)
    local cover = plateAlpha(clock)
    if h then Hs.step(h) end
    if h and bubbleShown() then cover = max(cover, Hs.alpha(h)) end
    return cover
  end

  -- the event's plate: its form's face in a frame, the name, what it does
  local function drawPlate(clock, a)
    local g = G()
    local kind = P.plate
    local c = EC[kind]
    local e = K.outBack((clock - P.plateT) / 0.3)
    local x, y = geo.contX + 1 - (1 - e) * 10, geo.bandY + 1.4
    local w, hh = geo.contW - 2, geo.bandH - 2.8
    local f0 = K.getFade()
    K.setFade(f0 * a)
    K.themeHold(true)
    K.col(DARK, 0.35)
    g.rectangle("fill", K.X(x + 0.7), K.Y(y + 1), w * K.sc, hh * K.sc)
    Ck.chamfer(K.R(x, y, w, hh), 2.4, RK.gunmetal, 0.97, c, 0.95)
    K.col(c, 0.16)
    g.rectangle("fill", K.X(x + 0.5), K.Y(y + hh * 0.5), (w - 3) * K.sc, (hh * 0.5 - 0.5) * K.sc)
    -- (the face: the form's, in brackets of the event's colour)
    local fs = hh - 3
    local fx = x + 2.2
    Ck.chamfer(K.R(fx, y + 1.5, fs, fs), fs * 0.14, RK.obsidian, 1, RK.slate, 1)
    Ck.portrait(PLATE_FACE[kind], kind == "volt" and "Shouting" or "Determined", fx + 0.5, y + 2, fs - 1, 1)
    Ck.brackets(K.R(fx - 0.4, y + 1.1, fs + 0.8, fs + 0.8), fs * 0.24, c, 0.95)
    local tx = fx + fs + 2.6
    local room = x + w - 2.5 - tx
    local name = T(NAME[kind])
    local ns = K.fit(name, min(6.6, hh * 0.46), room)
    K.bold(name, tx, y + 1.1 + (6.6 - ns) * 0.4, ns, c)
    -- (what it does: the symbol it's about first)
    local nx = tx
    local ny = y + hh - 5.6
    if P.noteSym > 0 then
      symbol(P.noteSym, tx - 0.4, ny - 0.9, 5.6, 1)
      nx = tx + 6.4
    end
    local fsz = K.fit(P.note, 3.5, x + w - 2.5 - nx)
    K.text(P.note, nx, ny + (3.5 - fsz) * 0.5, fsz, RK.white, nil, nil, 0.92)
    -- (a light crossing it as it lands)
    local sh = (clock - P.plateT - 0.15) / 0.5
    if sh > 0 and sh < 1 then
      K.col(RK.white, 0.22 * sin(sh * pi))
      g.polygon("fill", K.X(x + w * sh), K.Y(y), K.X(x + w * sh + 5), K.Y(y), K.X(x + w * sh + 1), K.Y(y + hh), K.X(x + w * sh - 4), K.Y(y + hh))
    end
    K.themeHold(false)
    K.setFade(f0)
  end

  function Ro.drawBand(clock)
    if not geo.ok then return end
    drawDock(clock)
    local by, bh = geo.bandY, geo.bandH
    drawHeat(geo.heatX, by, HEAT_W, bh, clock)
    if not geo.ladOn then drawChip(geo.bandX + geo.bandW - CHIP_W, by, CHIP_W, bh, clock) end
    local pa = plateAlpha(clock)
    if pa > 0.01 then
      drawPlate(clock, pa)
    elseif h and bubbleShown() and Hs.alpha(h) > 0.01 then
      local size = geo.contW < 110 and 3.2 or 3.5
      local face = geo.contW >= 84 and min(9.5, bh - 7) or nil
      if P.bubText ~= h.text then
        P.bubText = h.text
        P.bubW = K.width(h.text, size) * 1.04 + 8 + (face and face + 3 or 0)
      end
      local w = max(44, min(geo.contW - 2, P.bubW))
      local hh = min(bh - 1.6, Hs.bubbleH(h, w, size, face))
      local y = by + (bh - hh) / 2 + 1.1
      if A.kind == "mid" then
        Hs.bubble(h, K.R(geo.contX + (geo.contW - w) / 2, y, w, hh), A.x, A.y - 20, size, 1, face)
      else
        Hs.bubble(h, K.R(geo.contX + 1.5, y, w, hh), geo.homeX + 7, by + bh * 0.55, size, 1, face)
      end
    end
  end

  function Ro.drawOver(clock)
    if not geo.ok then return end
    K.themeHold(true)
    drawFrost(clock)
    drawWild(clock)
    local kind = P.kind
    if kind then
      local tau = clock - P.t0
      if kind == "nudge" then drawNudge(clock, tau)
      elseif kind == "charge" then drawCharge(clock, tau)
      elseif kind == "mow" then drawMow(clock, tau)
      elseif kind == "wash" then drawWash(clock, tau)
      elseif kind == "wind" then drawWind(clock, tau)
      elseif kind == "cold" then drawCold(clock, tau)
      elseif kind == "volt" then drawVolt(clock, tau) end
    end
    drawRotom(clock)
    drawParticles(clock)
    K.themeHold(false)
  end

  -- (tests: where Rotom is, what plays)
  Ro.actor, Ro.play, Ro.kept = A, P, S
  return Ro
end
