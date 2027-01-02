-- Notifications: what the apps' models tell the player while they're away from them (outbid on
-- R-Bay, an auction won, lost or nearly over, a GTS deposit traded). Each is kept in a list (the
-- notifications sheet shows it, newest first) and shown once as a banner: over the field while the
-- player is free to move (src/shell.lua draws it from render.hud), or in the desktop's / WoobPad's
-- screen while one is open. A tap on a banner opens that app on WoobPad.
--
--   Nt = notify(deps)  deps: K (the kit) ; T (the words) ; now() -> seconds (the frame clock) ;
--                      epoch() -> seconds (the device's clock) ; se(name) ; monIcon(sp, x, y, size) ;
--                      glyph(G, kind, cx, cy, size, a) (an app's picture, window pixels) ;
--                      apps (src/apps.lua) ; enabled() -> the banners on (the list always keeps them) ;
--                      setting(key, default) -> an app's own switch (Settings > Notifications)
--   Nt.APPS: the apps that tell the player things, in Settings' order ; Nt.SETTING[app]: its switch's key
--       (on unless turned off; off: nothing from it at all, no banner and nothing in the list)
--   Nt.push(kind, data, quiet) kind "outbid" | "won" | "lost" | "soon" | "gts" | "gps" (the
--       waypoint reached) | "keepBank" | "keepGts" | "keepErrand" (once a save: a cartridge save, .sav, leaves what's
--       in there behind; a longer look than the others') ...; data { name, sp, key, where }; quiet: into the list only (the app the player is looking at said so itself)
--   Nt.list() -> the records, newest first: { kind, app, title, text, sp, at, state }
--   Nt.unread() / Nt.seen() ; Nt.remove(rec) (swiped away: gone from the list) ; Nt.clear() (all of them)
--   Nt.step(clock, canShow) -> the banner showing and how far in (0..1) or nil: banners wait their
--       turn (three at most) until a place can show one
--   Nt.drawCard(rec, b, a, when, glass) (units, the kit's frame; glass: lighter, for the drawer's frost) ; Nt.drawField(G, vp, free, clock) ;
--   Nt.hitField(x, y) -> the record under a tap on the field's banner (it goes) or nil ; Nt.onField(x, y) -> a
--       press on it
--   Nt.dismiss() (the banner showing: gone)
--   Swiping a banner up: Nt.grab() (a finger on it: held in, its time stopped), Nt.pullTo(dy) (units, up < 0:
--       it follows; down a little, as rubber), Nt.letGo() -> true when it went (far enough up: it slides away,
--       out of sight but still in the list, the drawer clears it), else it springs back ; Nt.offset(clock) ->
--       the banner's lift (units) and its opacity, for the places that draw it ; Nt.held()

local floor, max, min = math.floor, math.max, math.min

local KEEP, WAITING = 20, 3
-- a banner: sliding in, held, sliding out (seconds); one left waiting longer than STALE drops to
-- the list only
local IN, HOLD, OUT, STALE = 0.3, 4, 0.35, 600
-- (a word of warning stays longer: it's a line to read)
local LONG = { keepBank = 8, keepGts = 8, keepErrand = 8 }
-- swiped up: past FLICK units it goes, sliding AWAY units more over AWAY_T seconds; short of it, back over BACK_T
local FLICK, AWAY, AWAY_T, BACK_T = 6, 30, 0.2, 0.22
local APP = { outbid = "auction", won = "auction", lost = "auction", soon = "auction", gts = "gts",
              bank = "bank", challenge = "challenges", errand = "errands", swarm = "news", story = "news", gps = "map",
              cageSoon = "slots", cageGone = "slots", keepBank = "bank", keepGts = "gts", keepErrand = "errands" }
local SOUND = { outbid = "SE_FAILURE", won = "SE_SUCCESS", lost = "SE_SELECT", soon = "SE_SELECT", gts = "SE_PC_LOGIN",
                bank = "SE_M_PAY_DAY", challenge = "SE_SUCCESS",
                errand = "SE_BALL_TRAY_BALL", swarm = "SE_PIN", story = "SE_PIN", gps = "SE_SUCCESS",
                cageSoon = "SE_SELECT", cageGone = "SE_FAILURE",
                keepBank = "SE_SELECT", keepGts = "SE_SELECT", keepErrand = "SE_SELECT" }
-- (our own sounds: src/sfx.lua; the game's above with the option off)
local UI = { outbid = "ui.outbid", lost = "ui.lost" }
local TEXT = { outbid = "notify.outbid", won = "notify.won", lost = "notify.lost", soon = "notify.soon", gts = "notify.gts",
               bank = "notify.bank", challenge = "notify.challenge",
               errand = "notify.errand", swarm = "notify.swarm", story = "notify.story", gps = "notify.gps",
               cageSoon = "notify.cageSoon", cageGone = "notify.cageGone",
               keepBank = "notify.keepBank", keepGts = "notify.keepGts", keepErrand = "notify.keepErrand" }
local TITLE = { auction = "app.auction", gts = "app.gts", bank = "app.bank",
                challenges = "app.challenges", errands = "app.errands", news = "app.news", map = "app.map", slots = "app.slots" }
-- each app's own switch (Settings > Notifications), and the order Settings lists them in
local SETTING = { auction = "notifyAuction", gts = "notifyGts", bank = "notifyBank",
                  errands = "notifyErrands", challenges = "notifyChallenges", news = "notifyNews", slots = "notifyCasino" }
local APPS = { "auction", "gts", "bank", "errands", "challenges", "news", "slots" }
-- the field's banner in the game's own pixels, on a 240 x 160 picture (a narrower one: Nt.drawField)
local FIELD = { x = 36, y = 4, w = 168, h = 22 }

local NO_T = setmetatable({ f = string.format }, { __call = function(_, k) return k end })

return function(deps)
  deps = deps or {}
  local K, T = deps.K, deps.T or NO_T
  local Nt = { IN = IN, HOLD = HOLD, OUT = OUT, FIELD = FIELD, APPS = APPS, SETTING = SETTING, FLICK = FLICK,
               AWAY_T = AWAY_T }
  local recs, nUnread = {}, 0
  local queue, nQueue = {}, 0
  local showing, showT = nil, 0
  local fieldHit = { 0, 0, 0, 0 }
  local fieldOn = false
  -- (the swipe: the finger's pull, held while it's down; let go: springing back or sliding away from `from`)
  local sw = { pull = 0, held = false, backAt = nil, awayAt = nil, from = 0, clock = 0 }
  local function swReset() sw.pull, sw.held, sw.backAt, sw.awayAt, sw.from = 0, false, nil, nil, 0 end

  local function now() return deps.now and deps.now() or 0 end
  local function epoch() return deps.epoch and deps.epoch() or os.time() end
  local function se(name, alt) if deps.se then pcall(deps.se, name, alt) end end

  function Nt.push(kind, data, quiet)
    local app = APP[kind]
    if not app then return nil end
    -- (that app's notifications turned off: nothing at all)
    if deps.setting and SETTING[app] and deps.setting(SETTING[app], true) == false then return nil end
    data = data or {}
    local name = tostring(data.name or "?")
    local key = TEXT[kind]
    if kind == "won" then key = data.where == "pc" and "notify.wonPc" or "notify.won" end
    -- (the second word: the stranger's name, or the minutes left)
    local okT, text = pcall(T.f, key, name, data.minutes or tostring(data.who or ""))
    local rec = { kind = kind, app = app, title = TITLE[app],
                  text = okT and text or name, sp = tonumber(data.sp) or data.sp, at = epoch(), t = now(),
                  state = data.state or app == "gts" and { tab = "deposit" }
                    or { tab = (kind == "won" or kind == "lost") and "mine" or "browse", key = data.key } }
    table.insert(recs, 1, rec)
    while #recs > KEEP do recs[#recs] = nil end
    nUnread = nUnread + 1
    local on = deps.enabled == nil or deps.enabled() ~= false
    if on and not quiet then
      if nQueue >= WAITING then
        for i = 1, nQueue - 1 do queue[i] = queue[i + 1] end
        nQueue = nQueue - 1
      end
      nQueue = nQueue + 1
      queue[nQueue] = rec
    end
    return rec
  end
  function Nt.list() return recs end
  function Nt.unread() return nUnread end
  function Nt.seen() nUnread = 0 end
  function Nt.dismiss()
    if showing then showing = nil end
    swReset()
  end
  function Nt.grab()
    if not showing or sw.awayAt then return false end
    sw.held, sw.backAt = true, nil
    return true
  end
  function Nt.held() return sw.held end
  function Nt.pullTo(dy)
    if not sw.held then return end
    dy = tonumber(dy) or 0
    sw.pull = dy < 0 and dy or min(3, dy * 0.3)
  end
  function Nt.letGo()
    if not sw.held then return false end
    sw.held, sw.from = false, sw.pull
    if sw.pull <= -FLICK then
      sw.awayAt = sw.clock
      return true
    end
    sw.backAt = sw.clock
    return false
  end
  local function easeOut(k) k = 1 - k return 1 - k * k * k end
  function Nt.offset(clock)
    if sw.awayAt then
      local k = min(1, max(0, (clock - sw.awayAt) / AWAY_T))
      return sw.from - AWAY * k * k, 1 - k
    end
    if sw.held then return sw.pull, 1 end
    if sw.backAt then
      local k = (clock - sw.backAt) / BACK_T
      if k >= 1 then
        sw.backAt, sw.pull = nil, 0
        return 0, 1
      end
      return sw.from * (1 - easeOut(max(0, k))), 1
    end
    return 0, 1
  end
  local function unqueue(rec)
    for i = nQueue, 1, -1 do
      if rec == nil or queue[i] == rec then
        for j = i, nQueue - 1 do queue[j] = queue[j + 1] end
        queue[nQueue] = nil
        nQueue = nQueue - 1
      end
    end
  end
  function Nt.remove(rec)
    for i = #recs, 1, -1 do
      if recs[i] == rec then table.remove(recs, i) end
    end
    unqueue(rec)
    if showing == rec then showing = nil; swReset() end
  end
  function Nt.clear()
    for i = #recs, 1, -1 do recs[i] = nil end
    unqueue(nil)
    nUnread, showing = 0, nil
    swReset()
  end
  -- (tests: everything forgotten)
  function Nt.reset()
    for i = #recs, 1, -1 do recs[i] = nil end
    for i = 1, nQueue do queue[i] = nil end
    nUnread, nQueue, showing = 0, 0, nil
    swReset()
  end

  -- the banner showing (and how far it's in: 0..1), starting the next one when a place can show it
  function Nt.step(clock, canShow)
    sw.clock = clock
    if showing then
      local age, hold = clock - showT, LONG[showing.kind] or HOLD
      -- (swiped away: gone once it's out of sight; held: its time stands still, fully in)
      if sw.awayAt and clock - sw.awayAt >= AWAY_T then
        showing = nil
        swReset()
        age = -1
      elseif sw.held and age > IN then
        showT = clock - IN
        age = IN
      end
      if not showing then
        -- (it went)
      elseif age >= IN + hold + OUT or age < 0 then
        showing = nil
        swReset()
      elseif not canShow then
        -- (the field gone under it -- the START menu, a summary, the Bag, a message: the banner waits at
        -- the front of the queue and comes back when the field's free again; one already leaving just goes)
        if age < IN + hold and not sw.awayAt then
          for i = nQueue, 1, -1 do queue[i + 1] = queue[i] end
          queue[1] = showing
          nQueue = nQueue + 1
        end
        showing = nil
        swReset()
        return nil
      else
        local k = age < IN and age / IN or (age > IN + hold and 1 - (age - IN - hold) / OUT or 1)
        return showing, k * k * (3 - 2 * k)
      end
    end
    if nQueue == 0 or not canShow then return nil end
    local rec = queue[1]
    for i = 1, nQueue - 1 do queue[i] = queue[i + 1] end
    queue[nQueue] = nil
    nQueue = nQueue - 1
    if clock - rec.t > STALE then return Nt.step(clock, canShow) end
    showing, showT = rec, clock
    -- (its sound once: not again when it comes back after waiting)
    if not rec.sounded then
      rec.sounded = true
      se(UI[rec.kind] or "ui.notify", SOUND[rec.kind])
    end
    return rec, 0
  end
  function Nt.showing() return showing end
  function Nt.waiting() return nQueue end

  -- a notification's line in the room it has: one row, a little smaller if need be; else two rows, as big as two can
  -- be; else two with the end cut. Kept on the record (one for the banner, one for the drawer's card) until the room
  -- or the letters change -> { one = row | nil, two = row | nil, size }
  local UTF8 = "[%z\1-\127\194-\244][\128-\191]*"
  local LINE, LINE1, LINE2, LEAST = 5, 4.2, 4.4, 3.3      -- (one row's size and its smallest, two rows' and theirs)
  local function cutTo(s, size, w)
    while s ~= "" and K.width(s .. "...", size) > w do s = s:gsub("[%z\1-\127\194-\244][\128-\191]*$", "", 1) end
    return (s:gsub("%s+$", "")) .. "..."
  end
  -- (two rows at `size` -> them, and whether it all went in)
  local function twoRows(s, size, w)
    local one, two, at = "", "", 1
    -- (words; one wider than the row -- Japanese has no spaces -- by its letters)
    for gap, word in s:gmatch("(%s*)(%S+)") do
      local row = at == 1 and one or two
      local try = row == "" and word or row .. gap .. word
      if K.width(try, size) <= w then
        row = try
      elseif K.width(word, size) <= w and at == 1 then
        at, row = 2, word
      else
        local first = true
        for ch in word:gmatch(UTF8) do
          try = row .. ((first and row ~= "") and gap or "") .. ch
          first = false
          if K.width(try, size) > w then
            if at == 2 then return one, row, false end
            one, at, try = row, 2, ch
          end
          row = try
        end
      end
      if at == 1 then one = row else two = row end
    end
    return one, two, true
  end
  local function lineFit(rec, w, glass)
    local slot = glass and "fitCard" or "fitBanner"
    local f = rec[slot]
    local full = K.width(rec.text, LINE)
    if f and f.text == rec.text and f.full == full and math.abs(f.w - w) < 0.01 then return f end
    f = { text = rec.text, full = full, w = w }
    rec[slot] = f
    local big = K.textScale()
    f.size = K.fit(rec.text, LINE, w)
    if f.size * big >= LINE1 and K.width(rec.text, f.size) <= w then
      f.one = rec.text
      return f
    end
    local size, least = LINE2 / max(1, big * 0.92), LEAST / big
    while true do
      local one, two, all = twoRows(rec.text, size, w)
      f.one, f.two, f.size = one, two ~= "" and two or nil, size
      if all then return f end
      if size <= least then
        f.two = cutTo(two, size, w)
        return f
      end
      size = max(least, size * 0.94)
    end
  end
  Nt._lineFit = lineFit                 -- (tests)

  -- a notification's card (units, in the frame the kit has): the app's round icon, its name and
  -- "now", the line, the Pokémon's icon at the right
  local INK, SOFT, CARD, EDGE = { 255, 255, 255 }, { 170, 172, 184 }, { 30, 31, 38 }, { 255, 255, 255, 0.1 }
  local DARK, SLATE = { 34, 38, 52 }, { 104, 114, 138 }
  local GLASS, GLASS_EDGE, GLASS_SOFT = { 255, 255, 255, 0.16 }, { 255, 255, 255, 0.14 }, { 225, 228, 238 }
  function Nt.drawCard(rec, b, a, when, glass)
    K.auditLayer()
    a = a or 1
    local G = K.graphics()
    local rad = min(b[4] / 2, 6)
    local lk = K.look()
    if lk then return Nt.drawPlate(lk, rec, b, a, when) end
    if glass then
      K.col(GLASS, a)
      K.box("fill", b, rad)
      K.ring(b, rad, GLASS_EDGE, a, 0.4)
    elseif a < 0.999 or not K.panel(b, "float", CARD) then
      -- (retro: a framed dark panel, once it's fully in)
      K.shadow(b, rad, 1.2, 0.35 * a)
      K.col(CARD, 0.96 * a)
      K.box("fill", b, rad)
      K.ring(b, rad, EDGE, a, 0.4)
    end
    local app = deps.apps and deps.apps.byId(rec.app)
    local s = b[4] - 8
    local cx, cy = b[1] + 4 + s / 2, b[2] + b[4] / 2
    if app then
      local tile = app.color
      if not glass and not K.retro() and K.slant then
        -- (the glass themes' banner: its end in the app's colour, cut on a slant -- the colour under the card's
        -- own rounded end, the card's dark laid back over it from the slant on)
        local lean = b[4] * 0.3
        local xr = b[1] + s + 7 + lean
        K.themeHold(true)
        K.col(tile, a)
        K.box("fill", K.R(b[1], b[2], xr - b[1] + rad + 1, b[4]), rad)
        K.col(CARD, a)
        K.slant(K.R(xr - lean, b[2], rad + lean + 2, b[4]), lean, 0)
        K.themeHold(false)
        tile = K.dark(tile, 0.2)
      end
      K.col(tile, a)
      -- (retro: the app's tile square, as its icon is on the desktop)
      if K.retro() then K.box("fill", K.R(cx - s / 2, cy - s / 2, s, s))
      else G.circle("fill", K.X(cx), K.Y(cy), s / 2 * K.sc) end
      if deps.glyph then pcall(deps.glyph, G, app.glyph, K.X(cx), K.Y(cy), s * K.sc, a, tile) end
    end
    local tx = b[1] + 8 + s + ((app and not glass and not K.retro() and K.slant) and b[4] * 0.3 + 1 or 0)
    local right = b[1] + b[3] - (rec.sp and (b[4] + 1) or 5)
    local ts = min(4.2, b[4] * 0.2)
    local soft = glass and GLASS_SOFT or SOFT
    local whenS = when or T("notify.now")
    -- (at a bigger text size the app's name kept clear of the time)
    local ns = K.textScale() > 1 and K.fit(T(rec.title), ts, right - tx - K.width(whenS, ts) - 2) or ts
    K.bold(T(rec.title), tx, b[2] + 3 + (ts - ns) * 0.5, ns, soft, nil, nil, a)
    K.text(whenS, tx, b[2] + 3, ts, soft, "right", right - tx, a)
    local f = lineFit(rec, right - tx, glass)
    local fs = f.size
    if f.two then
      local lh = fs * K.textScale() * 1.2
      local y = b[2] + b[4] - fs * 1.25 - 1.6
      K.text(f.one, tx, y - lh, fs, INK, nil, nil, a)
      K.text(f.two, tx, y, fs, INK, nil, nil, a)
    else
      K.text(f.one, tx, b[2] + b[4] - fs * 1.25 - 3, fs, INK, nil, nil, a)
    end
    if rec.sp and deps.monIcon then deps.monIcon(rec.sp, b[1] + b[3] - b[4] + 1, b[2] + 1, b[4] - 2) end
  end

  -- the glass themes' card (src/look.lua): paper in a frame of the app's colour, its end a bevelled plate with the
  -- app's picture, the app's name in the display face on it
  function Nt.drawPlate(lk, rec, b, a, when)
    local G = K.graphics()
    local app = deps.apps and deps.apps.byId(rec.app)
    local tile = app and app.color or SLATE
    local P = lk.PAPER[K.themeName()] or lk.PAPER.light
    local dark = not K.pale()
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local f0 = K.getFade()
    K.setFade(f0 * a)
    K.shadow(b, 5, 2.2, 0.26)
    K.say(true)
    lk.box(b, 5, P[1], P[2], tile, 1.3, 1.7, 0, 1)
    K.say(false)
    -- (the plate inside the frame, the same gap all round: leaning, its foot reaches `out` further left than its
    -- middle and its top as far right)
    local gap = 2.9
    local ph = h - gap * 2
    local out = K.retro() and 0 or ph * 0.13
    local px, pw = x + gap + out, h - 2
    lk.box(K.R(px, y + gap, pw, ph), 2.2, tile, tile, tile, 0, 0, out * 2 / ph, 1, 1.12, 0.84)
    -- (the picture settles onto it a moment after the card)
    local s = ph * 0.86
    if app and deps.glyph then
      K.themeHold(true)
      pcall(deps.glyph, G, app.glyph, K.X(px + pw / 2), K.Y(y + h / 2), s * K.sc, K.getFade(), tile)
      K.themeHold(false)
    end
    local tx = px + pw + out + 3.5
    -- (the time in its corner whatever the card holds; the Pokémon under it, the line of words stopping short of it)
    local corner, ps = x + w - 6, h * 0.72
    local right = rec.sp and x + w - ps - 5 or corner
    local ts = min(4.7, h * 0.215)
    local whenS = when or T("notify.now")
    local ws = ts * 0.86
    local ink, soft = dark and INK or DARK, dark and GLASS_SOFT or SLATE
    K.themeHold(true)
    K.text(whenS, tx, y + 3.4, ws, soft, "right", corner - tx)
    local room = corner - tx - K.width(whenS, ws) - 3
    lk.word(T(rec.title), tx, y + 3.2 + ts * 0.6, lk.fit(T(rec.title), ts * 1.06, room), lk.onPaper(tile, 0.5), nil, nil, nil, 1, tile)
    local f = lineFit(rec, right - tx, true)
    local fs = f.size
    if f.two then
      local lh = fs * K.textScale() * 1.2
      local ly = y + h - fs * 1.25 - 2.2
      K.text(f.one, tx, ly - lh, fs, ink)
      K.text(f.two, tx, ly, fs, ink)
    else
      K.text(f.one, tx, y + h - fs * 1.25 - 3.6, fs, ink)
    end
    K.themeHold(false)
    if rec.sp and deps.monIcon then deps.monIcon(rec.sp, x + w - ps - 3.4, y + h - ps - 1.6, ps) end
    K.setFade(f0)
  end

  -- over the field: the banner sliding down from the top of the game's picture
  function Nt.drawField(G, vp, free, clock)
    fieldOn = false
    local rec, k = Nt.step(clock, free)
    if not rec then return false end
    local scale = tonumber(vp.scale) or ((tonumber(vp.gameWidth) or 240) / 240)
    -- (a phone upright: the picture is small on it, so across the window instead, under its status bar)
    local vw, vh = tonumber(vp.width), tonumber(vp.height)
    local tall = vw and vh and vh > vw * 1.2
    local gx, gy = tonumber(vp.gameX) or 0, tonumber(vp.gameY) or 0
    if tall then
      gx, gy = 0, 0
      if K.safeArea then
        local okA, sx, sy, sw = pcall(K.safeArea)
        if okA and sx and sw then gx, gy, vw = sx, sy, min(vw, sw) end
      end
      scale = vw / (FIELD.w + 12)
    end
    K.place(G, gx, gy, scale, clock)
    -- (in the middle of the picture, inside it: a Game Boy's is 160 wide, not 240)
    local pw = (tonumber(vp.gameWidth) or 0) / scale
    if pw <= 0 then pw = 240 end
    if tall then pw = vw / scale end
    -- (and inside the window, where the picture is bigger than it)
    local x1, x2 = 0, pw
    if tonumber(vp.width) then x1, x2 = max(0, -K.ox / scale), min(pw, (vp.width - K.ox) / scale) end
    local w = min(FIELD.w, x2 - x1 - 8)
    local lift, fade = Nt.offset(clock)
    local y = FIELD.y - (1 - k) * (FIELD.h + FIELD.y + 2) + lift
    local b = K.R((x1 + x2 - w) / 2, y, w, FIELD.h)
    Nt.drawCard(rec, b, min(1, k * 1.5) * fade)
    fieldHit[1], fieldHit[2], fieldHit[3], fieldHit[4] = K.X(b[1]), K.Y(b[2]), b[3] * K.sc, b[4] * K.sc
    fieldOn = true
    G.setColor(1, 1, 1, 1)
    return true
  end
  -- (tests: where the field's banner is, window pixels, while it shows)
  function Nt.fieldRect() return fieldOn and showing and fieldHit or nil end
  function Nt.onField(x, y)
    return fieldOn and showing ~= nil and not sw.awayAt and K.inside(fieldHit, x, y)
  end
  -- (window pixels to the banner's units, for a finger dragging it)
  function Nt.fieldScale() return fieldHit[4] / FIELD.h end
  function Nt.hitField(x, y)
    if not (fieldOn and showing) then return nil end
    if not K.inside(fieldHit, x, y) then return nil end
    local rec = showing
    showing, fieldOn = nil, false
    swReset()
    return rec
  end

  -- "5m ago" and the like, for the notifications' list (kept per value)
  local agoText = K.textCache(function(m)
    if m < 1 then return T("notify.now") end
    if m < 60 then return T.f("notify.minutes", m) end
    if m < 1440 then return T.f("notify.hours", floor(m / 60)) end
    return T.f("notify.days", floor(m / 1440))
  end)
  function Nt.ago(rec)
    local m = max(0, floor((epoch() - (rec.at or 0)) / 60))
    if m >= 1440 then m = floor(m / 1440) * 1440 elseif m >= 60 then m = floor(m / 60) * 60 end
    return agoText(m)
  end

  return Nt
end
