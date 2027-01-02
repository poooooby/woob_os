-- The modern menus' Pokémon screen, drawn (its state src/apps/party.lua's, P): six glass cards over the
-- backdrop lit by the chosen Pokémon's types. Wide, the lead's big card on the left with its picture and
-- the other five down the right; narrow, six rows. Each: its icon (hopping while chosen), name, sex, level,
-- HP bar filling and emptying, its status, the item it holds; while an item's used, whether it can (a TM's
-- able / learned). Over them: the chosen one's menu by its card, the game's words in a bubble along the
-- foot (yes / no beside them), a list to pick from, a level's stats. The summary is the Boxes' view.
-- The chosen card's border glides from card to card, growing and shrinking to each (the lead's is the big
-- one). Two trading places (SWITCH): their pictures shrink and their words fade, then each place's new one
-- pops in with a bounce and its words after it (P.swap, its seconds in P.swap.T: src/apps/party.lua).
-- A phone held upright has room to spare: each row is a tall card (tallCard) with its picture large, the types by
-- name and the HP bar the card's width, and the buttons, menus and words are sized for a thumb (P.tall). A card
-- dragged (P.drag) follows the finger over the others, its place left empty, the one under it ringed in green; let
-- go, the two slide to their places (P.glide).
-- Nothing made while drawing but a wrapped text's lines when the text or the width changes.
--
--   View(K, env, T, A, sumView) -> { draw(body, clock, portrait, P) }

local floor, max, min, sin, abs = math.floor, math.max, math.min, math.sin, math.abs

local M, GAP, TOP_H = 3, 2, 12
local TOP_TALL = 14.5
local NARROW = 190
-- the G-Max Factor's mark (env.gmaxMark): its height under the lead's picture, at a row's icon
local GMAX_BIG, GMAX_ROW = 6, 5
local C = {
  ink = { 28, 28, 30 }, soft = { 112, 112, 120 }, white = { 255, 255, 255 }, black = { 0, 0, 0 },
  accent = { 10, 132, 255 }, green = { 52, 199, 89 }, red = { 255, 59, 48 }, hpGood = { 52, 199, 89 },
  hpMid = { 255, 204, 0 }, hpLow = { 255, 59, 48 }, track = { 118, 118, 128, 0.2 }, statusC = { 150, 150, 160 },
  gold = { 232, 170, 28 }, faint = { 230, 70, 70 }, slate = { 120, 132, 178 }, slate2 = { 150, 120, 190 },
  able = { 52, 168, 83 }, notAble = { 150, 150, 160 },
  -- (a hidden ability's badge)
  hidden = { 124, 92, 220 },
}
local STATUS_C = { [1] = { 160, 64, 160 }, [2] = { 216, 176, 32 }, [3] = { 140, 140, 150 }, [4] = { 96, 176, 216 },
                   [5] = { 232, 104, 56 }, [7] = { 220, 64, 64 } }
local SHEEN_TOP, SHEEN_FOOT = { 255, 255, 255, 0.45 }, { 255, 255, 255, 0 }
-- (each type's colour: the kit's K.TYPE, set when the window is made)
local TYPE
local STAT_KEYS = { "dex.stat.hp", "dex.stat.atk", "dex.stat.def", "dex.stat.spa", "dex.stat.spd", "dex.stat.spe" }
local STAT_FIELDS = { "maxHp", "atk", "def", "spa", "spd", "spe" }

return function(K, env, T, A, sumView)
  TYPE = K.TYPE
  local V = {}
  local G = nil
  local outCubic, outBack, approach = K.outCubic, K.outBack, K.approach
  local hpText = K.textCache(function(k) return tostring(floor(k / 1000)) .. " / " .. tostring(k % 1000) end)
  local plus = K.textCache(function(n) return (n >= 0 and "+" or "") .. tostring(n) end)
  local numT = K.textCache(function(n) return tostring(n) end)
  local countT = K.textCache(function(k) return tostring(floor(k / 100)) .. "/" .. tostring(k % 100) end)
  -- (a team's place, 1 2 3, on its card's corner)
  local function orderBadge(card, x, y)
    if not card.orderN then return end
    -- (large: a shadow, the accent disc, a white edge, its number bold)
    local r = 5.4
    local cx, cy = K.X(x + r), K.Y(y + r)
    if K.retro() then
      -- (retro: a square tile, as its ring is)
      K.col(C.accent)
      K.box("fill", K.R(x, y, r * 2, r * 2))
    else
      K.col(C.black, 0.2)
      G.circle("fill", cx, cy + 0.8 * K.sc, (r + 0.4) * K.sc)
      K.col(C.accent)
      G.circle("fill", cx, cy, r * K.sc)
    end
    K.ring(K.R(x, y, r * 2, r * 2), r, C.white, 1, 1)
    local fs = 7
    K.bold(numT(card.orderN), x, y + r - fs * 0.6, fs, C.white, "center", r * 2)
  end
  local bodyNow = nil
  local Art = env.typeArt
  local TYPE_KEY = {}
  for id = 0, 18 do TYPE_KEY[id] = "type." .. id end
  local BADGE_SHADE = { 0, 0, 0, 0.14 }
  -- a type's badge, WoobleDex's look: a rounded square in its colour, a darker rim, its picture in white
  local function typeBadge(id, x, y, s)
    local c = id and TYPE[id]
    if not c then return 0 end
    local rad = s * 0.24
    K.col(BADGE_SHADE)
    K.box("fill", K.R(x, y + 0.45, s, s), rad)
    -- (its colour and its white picture as given: the Dark themes turned Steel's, Normal's and Ice's tile dark
    -- and the picture with it, a blank square)
    K.themeHold(true)
    K.col(c)
    local b = K.R(x, y, s, s)
    K.box("fill", b, rad)
    K.ring(b, rad, K.dark(c, 0.38), 1, max(0.35, s * 0.08))
    if Art then Art.type(id, x + s / 2, y + s / 2, s * 0.64, 0, C.white, 1) end
    K.themeHold(false)
    return s
  end
  -- (the badge with its type's name beside it) -> its width
  local function typeChip(id, x, y, s, size, ink)
    if not (id and TYPE[id]) then return 0 end
    -- (the badge, its name on it; else the square symbol and the name beside it)
    local bw = K.typeBadge(T(TYPE_KEY[id]), TYPE[id], x, y, s)
    if bw then return bw end
    typeBadge(id, x, y, s)
    local name = T(TYPE_KEY[id])
    K.text(name, x + s + 1.2, y + (s - size * 1.2) / 2, size, ink)
    return s + 1.2 + K.width(name, size)
  end
  local function chipW(id, s, size)
    if not (id and TYPE[id]) then return 0 end
    return K.typeBadgeW(T(TYPE_KEY[id]), s) or s + 1.2 + K.width(T(TYPE_KEY[id]), size)
  end
  -- the lead's medal by its picture: a gold disc, a white edge, a crown
  local GOLD, GOLD_D = { 250, 190, 40 }, { 205, 135, 20 }
  local function leadBadge(x, y, r)
    local cx, cy = K.X(x + r), K.Y(y + r)
    if K.retro() then
      K.col(GOLD)
      K.box("fill", K.R(x, y, r * 2, r * 2))
    else
      K.col(C.black, 0.2)
      G.circle("fill", cx, cy + 0.7 * K.sc, (r + 0.4) * K.sc)
      K.col(GOLD)
      G.circle("fill", cx, cy, r * K.sc)
    end
    K.ring(K.R(x, y, r * 2, r * 2), r, C.white, 1, max(0.6, r * 0.16))
    -- (the crown: three points on a band, a jewel on each)
    local w, h = r * 1.15, r * 0.82
    local lx, ty = x + r - w / 2, y + r - h / 2 + r * 0.06
    local bandY = ty + h * 0.64
    K.col(C.white)
    G.polygon("fill", K.X(lx), K.Y(bandY), K.X(lx), K.Y(ty + h * 0.14), K.X(lx + w * 0.36), K.Y(bandY))
    G.polygon("fill", K.X(lx + w * 0.2), K.Y(bandY), K.X(lx + w * 0.5), K.Y(ty), K.X(lx + w * 0.8), K.Y(bandY))
    G.polygon("fill", K.X(lx + w * 0.64), K.Y(bandY), K.X(lx + w), K.Y(ty + h * 0.14), K.X(lx + w), K.Y(bandY))
    G.rectangle("fill", K.X(lx), K.Y(bandY - 0.05), w * K.sc, h * 0.32 * K.sc)
    K.col(GOLD_D)
    G.rectangle("fill", K.X(lx + w * 0.12), K.Y(bandY + h * 0.1), w * 0.76 * K.sc, h * 0.1 * K.sc)
    local jr = max(0.35, r * 0.1) * K.sc
    G.circle("fill", K.X(lx), K.Y(ty + h * 0.14), jr)
    G.circle("fill", K.X(lx + w * 0.5), K.Y(ty), jr)
    G.circle("fill", K.X(lx + w), K.Y(ty + h * 0.14), jr)
  end
  -- (its sex by its name: white on the chosen card, the Dark themes' too)
  local function sexOf(card, x, y, s, sel)
    if sel then K.themeHold(true) end
    K.sexMark(card.gender, x, y, s, 1, sel and C.white or nil)
    if sel then K.themeHold(false) end
  end
  local EXP_C = { 64, 150, 255 }
  -- the backdrop's big Poké Ball: the chosen one's colour (set each frame)
  local BALL_BG = { 255, 255, 255 }
  -- the motion's numbers
  local mv = { r = 0.6, g = 0.6, b = 0.6, r2 = 0.6, g2 = 0.6, b2 = 0.6, coloured = false, lastT = nil,
               menuAt = 0, menu = nil, prompt = nil, promptAt = 0,
               -- (the border's place and size, and the party it's on: another one starts at its own card)
               rx = 0, ry = 0, rw = 0, rh = 0, ringP = nil,
               -- (the card being drawn: its picture's size and its words' opacity, 1 but while two trade places;
               -- the colour its pane is easing from)
               pop = 1, words = 1, was = nil, wasK = 1 }
  V.motion = mv
  -- each slot's place (units), filled by the layout
  local GX, GY, GW, GH = { 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0 }
  local shownHp = { -1, -1, -1, -1, -1, -1 }
  local shownMon = {}

  -- ------- words wrapped to a width (kept per slot until the text, size or width change)
  local wraps = {}
  local function wrap(slot, text, w, size)
    local c = wraps[slot]
    if c and c.text == text and c.w == w and c.size == size then return c.lines end
    local lines, line = {}, ""
    for wd in tostring(text or ""):gmatch("%S+") do
      local try = line == "" and wd or (line .. " " .. wd)
      if line ~= "" and K.width(try, size) > w then
        lines[#lines + 1] = line
        line = wd
      else
        line = try
      end
    end
    if line ~= "" then lines[#lines + 1] = line end
    wraps[slot] = { text = text, w = w, size = size, lines = lines }
    return lines
  end
  local function lineH(size) return K.lineH(size) * 1.25 end

  -- a bar filling to k (0..1) of w
  -- (on a card filled in its type's colour, a dark bed a little wider than the bar: green shows on a Grass type's)
  local function bar(x, y, w, h, k, c, a, filled)
    if filled then
      K.col(C.black, 0.36)
      K.box("fill", K.R(x - 0.45, y - 0.45, w + 0.9, h + 0.9), h / 2 + 0.45)
    else
      K.col(C.track, a)
      K.box("fill", K.R(x, y, w, h), h / 2)
    end
    k = k < 0 and 0 or (k > 1 and 1 or k)
    if k > 0 then
      K.col(c, a)
      -- (a round-ended bar is never shorter than its ends; a square one is as long as it is)
      K.box("fill", K.R(x, y, K.retro() and w * k or max(h, w * k), h), h / 2)
    end
  end
  local function hpColour(k) return k > 0.5 and C.hpGood or (k > 0.2 and C.hpMid or C.hpLow) end
  -- a small capsule with words in it -> its width
  -- a prominent chip: its mark (a check, a cross, a dot) and its words bold -> its width
  local CHIP_EDGE = { 255, 255, 255, 0.55 }
  local function chip(s, x, y, h, size, c, mark)
    local mw = mark and h * 0.75 or 0
    local pw = K.width(s, size) + 5 + mw
    local b = K.R(x, y, pw, h)
    K.col(C.black, 0.14)
    K.box("fill", K.R(x, y + 0.5, pw, h), h / 2)
    K.col(c)
    K.box("fill", b, h / 2)
    K.ring(b, h / 2, CHIP_EDGE, 1, 0.5)
    if mark then
      local mx, my, m = x + 2.2 + mw / 2, y + h / 2, h * 0.22
      K.col(C.white)
      G.setLineWidth(math.max(1, h * 0.11 * K.sc))
      if mark == "check" then
        G.line(K.X(mx - m), K.Y(my), K.X(mx - m * 0.25), K.Y(my + m * 0.8), K.X(mx + m * 1.1), K.Y(my - m * 0.9))
      elseif mark == "cross" then
        G.line(K.X(mx - m), K.Y(my - m), K.X(mx + m), K.Y(my + m))
        G.line(K.X(mx - m), K.Y(my + m), K.X(mx + m), K.Y(my - m))
      else
        G.circle("fill", K.X(mx), K.Y(my), m * 0.9 * K.sc)
      end
    end
    K.bold(s, x + 2 + mw, y + (h - size * 1.2) / 2, size, C.white, nil, nil)
    return pw
  end
  -- (a chip in the room it has: whole, else a dot alone, else nothing) -> its width
  local function fitChip(s, x, y, h, size, c, mark, room)
    local mw = mark and h * 0.75 or 0
    if K.width(s, size) + 5 + mw <= room then return chip(s, x, y, h, size, c, mark) end
    if room >= h * 0.75 + 5 then return chip("", x, y, h, size, c, "dot") end
    return 0
  end
  -- ------- a battle's switch: the matchup's chips, a sword (its moves on the foe) and a shield (the foe's types on it)
  -- (the multiples' words, by four times the multiple: 0x, 0.25x, 0.5x, 1x, 2x, 4x)
  local MULT = { [0] = "0x", [1] = "0.25x", [2] = "0.5x", [4] = "1x", [8] = "2x", [16] = "4x" }
  local GOOD, BAD, EVEN = { 52, 168, 83 }, { 220, 60, 60 }, { 132, 132, 142 }
  local SWORD_C, SHIELD_C = { 230, 52, 52 }, { 10, 112, 230 }
  local function multWord(k) return MULT[floor(k * 4 + 0.5)] or "1x" end
  -- (1x blue, 0x grey; otherwise good for the player green, bad red: a strong sword, a weak shield)
  local NEUTRAL = { 10, 122, 230 }
  local function multColour(k, sword)
    if k == 1 then return NEUTRAL end
    if k == 0 then return EVEN end
    if sword then return k > 1 and GOOD or BAD end
    return k > 1 and BAD or GOOD
  end
  local function swordIcon(cx, cy, r, c)
    K.col(c)
    G.setLineWidth(max(1, r * 0.32 * K.sc))
    G.line(K.X(cx - r * 0.7), K.Y(cy + r * 0.7), K.X(cx + r * 0.8), K.Y(cy - r * 0.8))
    G.line(K.X(cx - r * 0.75), K.Y(cy + r * 0.05), K.X(cx - r * 0.05), K.Y(cy + r * 0.75))
  end
  local function shieldIcon(cx, cy, r, c)
    K.col(c)
    G.polygon("fill", K.X(cx - r * 0.8), K.Y(cy - r * 0.8), K.X(cx + r * 0.8), K.Y(cy - r * 0.8),
      K.X(cx + r * 0.8), K.Y(cy + r * 0.05), K.X(cx), K.Y(cy + r * 0.95), K.X(cx - r * 0.8), K.Y(cy + r * 0.05))
  end
  -- (one chip: its icon in a white disc, the multiple) -> its width
  local function multChip(k, sword, x, y, h, size)
    local word = multWord(k)
    local c = multColour(k, sword)
    local w = K.width(word, size) + h + 2
    K.col(C.black, 0.12)
    K.box("fill", K.R(x, y + 0.45, w, h), h / 2)
    -- (the atlas's chip in the multiple's colour: its dark disc, the sword or shield and the pill in it; else drawn)
    if not K.sprite3(sword and "chipAtk" or "chipDef", x, y, w, h, c, 1) then
      K.col(c)
      K.box("fill", K.R(x, y, w, h), h / 2)
      local r = h / 2 - 0.6
      K.col(C.white)
      G.circle("fill", K.X(x + h / 2), K.Y(y + h / 2), r * K.sc)
      -- (the icons their own colours: a red sword, a blue shield)
      if sword then swordIcon(x + h / 2, y + h / 2, r * 0.62, SWORD_C) else shieldIcon(x + h / 2, y + h / 2, r * 0.62, SHIELD_C) end
    end
    K.bold(word, x + h + 0.6, y + (h - size * 1.2) / 2, size, C.white)
    return w
  end
  local function multW(k, h, size) return K.width(multWord(k), size) + h + 2 end
  local function matchW(card, h, size)
    return (card.atkK and multW(card.atkK, h, size) + 1 or 0) + (card.defK and multW(card.defK, h, size) or 0)
  end
  -- (both chips; with less room than they need, smaller, never left out: a missing pair reads as a bug) -> their width
  local MATCH_MIN = 0.55
  local function matchChips(card, x, y, h, size, room)
    if not (card.atkK or card.defK) then return 0 end
    local need = matchW(card, h, size)
    if need > room then
      local k = max(MATCH_MIN, room / need)
      y, h, size = y + h * (1 - k) / 2, h * k, size * k
    end
    local w = 0
    if card.atkK then w = w + multChip(card.atkK, true, x, y, h, size) + 1 end
    if card.defK then w = w + multChip(card.defK, false, x + w, y, h, size) end
    return w + 1
  end

  local function pill(s, x, y, h, size, c, a)
    local pw = K.width(s, size) + 4
    K.col(c, a)
    K.box("fill", K.R(x, y, pw, h), h / 2)
    K.text(s, x, y + (h - size * 1.2) / 2, size, C.white, "center", pw, a)
    return pw
  end
  -- what it holds: the item's picture, or (Ruby / Sapphire have none) a small mark, mail's blue
  local HELD_C, MAIL_C = { 245, 170, 60 }, { 90, 150, 240 }
  local function heldMark(card, x, y, s)
    if env.itemIcon and env.itemIcon(card.item, x, y, s, 0.95) then return end
    K.col(card.mail and MAIL_C or HELD_C)
    G.circle("fill", K.X(x + s / 2), K.Y(y + s / 2), s * 0.3 * K.sc)
    K.ring(K.R(x + s * 0.2, y + s * 0.2, s * 0.6, s * 0.6), s * 0.3, C.white, 0.9, 0.5)
  end
  -- a four-pointed star (a shiny's): two thin diamonds crossed
  local function star(cx, cy, r, c, a)
    K.sparkle(cx, cy, r, c, a)
  end

  -- the HP a card shows: eased towards the Pokémon's own, or along an HP bar's fill
  local function hpOf(P, i, card, clock, dt)
    local mon = card.mon
    local hp = tonumber(mon.hp) or 0
    local a = P.anim
    if a and a.i == i then
      local k = outCubic((clock - a.t0) / max(0.01, a.dur))
      hp = a.from + (a.to - a.from) * k
      shownHp[i] = hp
      return hp
    end
    if shownMon[i] ~= mon or shownHp[i] < 0 then
      shownMon[i], shownHp[i] = mon, hp
    else
      shownHp[i] = approach(shownHp[i], hp, dt, 10)
      if abs(shownHp[i] - hp) < 0.3 then shownHp[i] = hp end
    end
    return shownHp[i]
  end

  -- ------- the layout: each slot's place
  local function layout(P, x, y, w, h)
    local narrow = w < NARROW
    P.narrow = narrow
    P.gx, P.gy, P.gw, P.gh = GX, GY, GW, GH
    if narrow then
      local rh = (h - GAP * 5) / 6
      for i = 1, 6 do
        GX[i], GY[i], GW[i], GH[i] = x, y + (i - 1) * (rh + GAP), w, rh
      end
      return
    end
    local lw = max(78, min(floor(w * 0.36), 132))
    GX[1], GY[1], GW[1], GH[1] = x, y, lw, h
    local rx, rw = x + lw + GAP + 1, w - lw - GAP - 1
    local rh = (h - GAP * 4) / 5
    for i = 2, 6 do
      GX[i], GY[i], GW[i], GH[i] = rx, y + (i - 2) * (rh + GAP), rw, rh
    end
  end

  -- a card's pane: the glass, its type's colour when it's the one chosen, a fainted one's red
  local function pane(b, rad, card, sel, mark)
    local t = card and not card.egg and card.t1 and TYPE[card.t1] or nil
    local look = K.look()
    if look then
      local c = t or C.slate
      if sel then
        -- (two trading places: the old one's colour easing into the new one's)
        local o = mv.was and mv.wasK < 1 and mv.was or c
        local k = o ~= c and mv.wasK or 1
        look.hero(b, rad, (o[1] + (c[1] - o[1]) * k) / 255, (o[2] + (c[2] - o[2]) * k) / 255, (o[3] + (c[3] - o[3]) * k) / 255)
        if b[3] > b[4] * 2 then K.slash(b, 0.16, 0.7) end
      else
        look.cell(b, rad, false)
        -- (its menu is open over it)
        if mv.held then K.chosen(K.R(b[1] + 0.9, b[2] + 0.9, b[3] - 1.8, b[4] - 1.8), rad - 1, c, false, "card") end
      end
      if card and card.statusId == 7 then
        K.col(C.faint, sel and 0.16 or 0.12)
        K.box("fill", b, rad)
      end
      if mark then K.ring(b, rad, mark, 0.95, 0.9) end
      return
    end
    if K.retro() then
      -- (retro: a framed panel -- the chosen one's solid in its type's colour)
      if sel then K.glass(b, rad, 0.72, t or C.slate) else K.glass(b, rad, 0.5) end
      if card and card.statusId == 7 then
        K.col(C.faint, 0.16)
        K.box("fill", b, rad)
      end
      if mark then K.ring(b, rad, mark, 0.95, 0.9) end
      return
    end
    K.shadow(b, rad, sel and 1.8 or 1.1, sel and 0.12 or 0.07)
    if sel then
      -- (two trading places: the old one's colour going as the new one's comes)
      if mv.was and mv.wasK < 1 then
        K.col(mv.was, 0.72 * (1 - mv.wasK))
        K.box("fill", b, rad)
      end
      local k = mv.was and mv.wasK or 1
      if t then K.col(t, 0.72 * k) else K.col(C.slate, 0.7 * k) end
    else
      K.col(C.white, 0.5)
    end
    K.box("fill", b, rad)
    K.grad(K.R(b[1], b[2], b[3], min(b[4], 16)), rad, SHEEN_TOP, SHEEN_FOOT)
    -- (the chosen one: two slanted bands of light down its far end)
    if sel and b[3] > b[4] * 2 then K.slash(b, 0.2, 0.7) end
    if card and card.statusId == 7 then
      K.col(C.faint, 0.16)
      K.box("fill", b, rad)
    end
    K.ring(b, rad, C.white, 0.8, 0.35)
    if mark then K.ring(b, rad, mark, 0.95, 0.9) end
  end

  -- the words a card shows under its name: an item's tag while one's used, else its HP
  local function vitals(P, i, card, x, y, w, size, clock, dt, onDark)
    local ink = onDark and C.white or C.ink
    if card.egg then return end
    if card.tag then
      chip(card.tag, x, y - 1.6, size * 1.9, size * 1.1, card.tagOk and C.able or C.notAble,
        card.tagOk and "check" or "cross")
      return
    end
    local hp = hpOf(P, i, card, clock, dt)
    local k = hp / card.maxHp
    local bx = x
    if card.status then
      bx = bx + pill(card.status, x, y - 0.6, size * 1.3, size * 0.82, STATUS_C[card.statusId] or C.statusC) + 1.5
    end
    local nw = K.width(hpText(card.maxHp * 1000 + card.maxHp), size * 0.9) + 1
    local bw = max(6, x + w - bx - nw - 2)
    bar(bx, y + size * 0.3, bw, size * 0.5, k, hpColour(k), nil, ink == C.white)
    K.text(hpText(floor(hp + 0.5) * 1000 + card.maxHp), x + w - nw, y - 0.2, size * 0.9, ink, "right", nw, 0.9)
    -- (the way to the next level, a thin blue line under the HP)
    if card.expK then bar(bx, y + size * 0.3 + size * 0.5 + 0.8, bw, max(0.8, size * 0.22), card.expK, EXP_C, 0.95) end
  end

  -- the lead's big card: the picture, the name, the level, HP
  -- (one of the lead's facts: its label, its value at the right) -> the next line's top
  local function fact(label, value, x, y, w, size, ink, soft, hidden)
    if not value or value == "" then return y end
    K.text(label, x, y, size, soft, nil, nil, 0.9)
    local lw = K.width(label, size) + 2
    -- (a hidden ability: its badge at the end of the line, the name before it)
    if hidden then
      local hs, bh = T("sum.hidden"), size * 1.05
      local bw = K.typeBadgeW(hs, bh)
      if bw and w - lw - bw - 1.5 > size * 4 then
        K.typeBadge(hs, C.hidden, x + w - bw, y + (K.lineH(size) - bh) / 2, bh)
        w = w - bw - 1.5
      end
    end
    K.bold(value, x + lw, y, K.fit(value, size, w - lw), ink, "right", w - lw)
    return y + lineH(size)
  end
  local function bigCard(P, i, card, x, y, w, h, clock, dt, sel, mark)
    local b = K.R(x, y, w, h)
    pane(b, 6, card, sel, mark)
    local onDark = sel
    local ink = onDark and C.white or C.ink
    local soft = onDark and C.white or C.soft
    local ps = max(20, min(w - 16, h * 0.4))
    local bob = sel and sin(clock * 5) * 0.8 or 0
    local pcx, pcy = x + w / 2, y + 4 + ps / 2 + (card.active and 5 or 0)
    K.glow(pcx, pcy, ps * 0.6, ps * 0.5, C.white, sel and 0.32 or 0.2)
    -- (while two trade places: shrunk towards its feet, its shadow with it)
    local pop = mv.pop
    if pop > 0.02 then
      K.col(C.black, 0.16)
      G.ellipse("fill", K.X(pcx), K.Y(pcy + ps * 0.44), ps * 0.26 * pop * K.sc, ps * 0.055 * pop * K.sc)
      local s = ps * pop
      if env.monPic then env.monPic(card.sp, pcx - s / 2, pcy + ps * 0.44 - s * 0.94 + bob, s, 1, card.mon) end
      K.rescissor()
    end
    -- (the lead's medal, unless a team's number takes its corner)
    local cx0 = x + 3
    if i == 1 and not card.orderN then
      leadBadge(x + 2.5, y + 2.5, 5.2)
      cx0 = x + 15
    end
    local f0 = K.getFade()
    K.setFade(f0 * mv.words)
    if card.active then cx0 = cx0 + chip(T("party.inBattle"), cx0, y + 3, 7.4, 4.4, C.accent, "dot") + 1 end
    if card.ally then chip(card.ally, cx0, y + 3, 7.4, 4.4, C.slate2, nil) end
    if card.item then heldMark(card, x + w - 11, y + 3, 8) end
    local ty = pcy + ps / 2 + 2 + (K.textScale() - 1) * 2
    -- (the G-Max Factor's mark under the picture, the name below it)
    if card.gmax and env.gmaxMark then
      env.gmaxMark(pcx, pcy + ps / 2 + 1 + GMAX_BIG, GMAX_BIG)
      ty = ty + GMAX_BIG - 1
    end
    local fs = K.fit(card.name, 6, w - 14)
    local nw = K.nameTitleW(card.name, 6, w - 14)
    local nx = x + (w - nw) / 2 - (card.gender and 2.5 or 0)
    K.nameTitle(card.name, nx, ty, 6, not card.egg and card.t1 and TYPE[card.t1] or C.slate, w - 14, 1, not onDark)
    if card.gender and not K.hasSign(card.name) then sexOf(card, nx + nw + 1.2, ty + 0.8, 4.6, onDark) end
    if card.shiny then star(nx - 3.5, ty + 3.2, 2.3 + 0.4 * sin(clock * 5), C.gold) end
    ty = ty + lineH(fs)
    K.text(card.levelText, x, ty, 4.2, soft, "center", w, 0.9)
    ty = ty + lineH(4.2) + 0.5
    -- (its types: a badge each with the type's name, side by side)
    if card.t1 and not card.egg then
      local bs, ts = 6, 3.8
      local w1, w2 = chipW(card.t1, bs, ts), card.t2 and chipW(card.t2, bs, ts) or 0
      local tw = w1 + (w2 > 0 and w2 + 3 or 0)
      local tx = x + (w - tw) / 2
      typeChip(card.t1, tx, ty, bs, ts, ink)
      if w2 > 0 then typeChip(card.t2, tx + w1 + 3, ty, bs, ts, ink) end
      ty = ty + bs + 2.5
      -- (a battle's switch: how it fares against the foe, centred under its types)
      if card.atkK or card.defK then
        local ch, cs = 5.4, 3.6
        local need = (card.atkK and multW(card.atkK, ch, cs) + 1 or 0) + (card.defK and multW(card.defK, ch, cs) or 0)
        if matchChips(card, x + (w - need) / 2, ty - 0.5, ch, cs, w - 8) > 0 then ty = ty + ch + 2 end
      end
    end
    vitals(P, i, card, x + 5, ty, w - 10, 4.2, clock, dt, onDark)
    ty = ty + lineH(4.2) + 0.8
    -- (the EXP still to go; then the facts while there's room)
    if card.expText and not card.tag then
      K.text(card.expText, x + 5, ty, 3.4, soft, "right", w - 10, 0.85)
      ty = ty + lineH(3.4) + 1
    end
    local foot = y + h - 3
    if not card.egg and ty + lineH(3.8) * 2 + 2 <= foot then
      K.col(onDark and C.white or C.ink, 0.12)
      G.rectangle("fill", K.X(x + 5), K.Y(ty), (w - 10) * K.sc, max(1, 0.25 * K.sc))
      ty = ty + 1.8
      local fsz = 3.8
      if ty + lineH(fsz) <= foot then ty = fact(T("sum.ability"), card.ability, x + 5, ty, w - 10, fsz, ink, soft, card.abilityHidden) end
      if ty + lineH(fsz) <= foot then ty = fact(T("sum.nature"), card.nature, x + 5, ty, w - 10, fsz, ink, soft) end
      if ty + lineH(fsz) <= foot then fact(T("sum.item"), card.itemTitle or card.itemName, x + 5, ty, w - 10, fsz, ink, soft) end
    end
    K.setFade(f0)
    orderBadge(card, x + 2, y + 2)
    K.addHit(b, "win", A.CARD + i)
  end

  -- one of the five (or a row on a narrow screen)
  local function rowCard(P, i, card, x, y, w, h, clock, dt, sel, mark)
    local b = K.R(x, y, w, h)
    pane(b, 5, card, sel, mark)
    local onDark = sel
    local ink = onDark and C.white or C.ink
    local soft = onDark and C.white or C.soft
    local is = min(h + 2, 24)
    local hop = sel and abs(sin(clock * 6)) * 1.6 or 0
    local frame = floor(clock * (sel and 6 or 2.5)) % 2
    -- (with the G-Max Factor, the icon a little smaller with its mark under it, centred together; the icon's
    -- last unit is empty)
    local mh = card.gmax and env.gmaxMark and min(GMAX_ROW, h * 0.32) or 0
    local ix = x + 1 + is / 2
    local isz = mh > 0 and max(14, min(is, h + 1 - mh)) or is
    local iy = mh > 0 and max(y - 1, y + (h - isz - mh + 1) / 2) or y + (h - is) / 2
    local pop = mv.pop
    if env.monIconOf and pop > 0.02 then
      local s = isz * pop
      env.monIconOf(card.mon, ix - s / 2, iy + (isz - s) / 2 - hop, s, frame, 1)
    end
    K.rescissor()
    local f0 = K.getFade()
    K.setFade(f0 * mv.words)
    if mh > 0 then env.gmaxMark(ix, min(y + h - 0.3, iy + isz - 1 + mh), mh) end
    if card.item then heldMark(card, x + is - 6, y + h - 7.5, 6.5) end
    local tx = x + is + 2
    local right = max(40, min(w * 0.42, 70))
    -- (a battle's switch: the HP a little shorter, for the matchup's chips beside the types)
    if card.atkK or card.defK then right = max(34, right - 10) end
    local nameW = w - (tx - x) - right - 4
    local ns = K.fit(card.name, P.compact and 4 or 5, nameW - 4)
    local ny = y + h / 2 - lineH(ns) * 0.95
    K.bold(card.name, tx, ny, ns, ink)
    local nx = tx + K.boldWidth(card.name, ns) + 1
    if card.gender and not K.hasSign(card.name) then sexOf(card, nx, ny + 0.7, 4, onDark) nx = nx + 4.5 end
    if card.shiny then star(nx + 1.8, ny + 2.6, 1.9, C.gold) nx = nx + 4 end
    -- (a partner's: whose it is, in the corner over the HP)
    if card.ally then
      local fs = K.fit(card.ally, 3.4, right - 8)
      local chH = min(max(4.4, fs * 1.5), h / 2 - 5)
      chip(card.ally, x + w - 3 - (K.width(card.ally, fs) + 5), y + 2.5, chH, fs, C.slate2, nil)
    end
    -- (nothing on the left runs into the HP: "In battle" a dot alone when there's no room for its words)
    local hpX = x + w - right - 4
    local ly = ny + lineH(ns)
    K.text(card.levelText, tx, ly, 3.8, soft, nil, nil, 0.9)
    local lx = tx + K.width(card.levelText, 3.8) + 2
    -- (its types' badges beside the level)
    if card.t1 and not card.egg then
      local bs = 4.8
      lx = lx + typeBadge(card.t1, lx, ly - 0.1, bs) + 1
      if card.t2 then lx = lx + typeBadge(card.t2, lx, ly - 0.1, bs) + 1 end
      lx = lx + 1
      -- (a battle's switch: how it fares against the foe, beside its types)
      lx = lx + matchChips(card, lx, ly + 0.1, 4.4, 3.0, hpX - lx - 1)
    end
    if card.active then lx = lx + fitChip(T("party.inBattle"), lx, ly - 0.8, 6.2, 3.8, C.accent, "dot", hpX - lx) + 1 end
    vitals(P, i, card, x + w - right - 3, y + h / 2 - 2.2, right, 3.8, clock, dt, onDark)
    K.setFade(f0)
    if i == 1 and not card.orderN then leadBadge(x + 0.5, y + 0.5, 3.4) end
    orderBadge(card, x + 2, y + 2)
    K.addHit(b, "win", A.CARD + i)
  end

  -- a row on a phone held upright: the picture large at the left; the name and level, the types by name (what it
  -- holds at the end), the HP bar and the way to the next level, its HP and status under them
  local TALL_MIN = 31
  local function tallCard(P, i, card, x, y, w, h, clock, dt, sel, mark)
    local b = K.R(x, y, w, h)
    pane(b, 6, card, sel, mark)
    local ink, soft = sel and C.white or C.ink, sel and C.white or C.soft
    local mh = card.gmax and env.gmaxMark and GMAX_ROW or 0
    local is = min(h - 3, 40)
    local isz = is - mh
    local ix, iy = x + 1.5 + is / 2, y + (h - is) / 2
    local hop = sel and abs(sin(clock * 6)) * 1.8 or 0
    local pop = mv.pop
    if env.monIconOf and pop > 0.02 then
      K.col(C.black, 0.14)
      G.ellipse("fill", K.X(ix), K.Y(iy + isz * 0.93), isz * 0.28 * pop * K.sc, isz * 0.05 * pop * K.sc)
      local s = isz * pop
      env.monIconOf(card.mon, ix - s / 2, iy + (isz - s) / 2 - hop, s, floor(clock * (sel and 6 or 2.5)) % 2, 1)
    end
    K.rescissor()
    local f0 = K.getFade()
    K.setFade(f0 * mv.words)
    if mh > 0 then env.gmaxMark(ix, iy + is, mh) end
    local tx = x + is + 4
    local rw = w - is - 8
    local ns, ls = 7, 5
    -- (its lines as one block down the card's middle; bigger text on a shorter card a little closer)
    local h1, h2, h4 = K.lineH(ns) * 1.25, 7.6, K.lineH(ls) * 1.25
    local bar1 = 3.4
    local need = card.egg and h1 or h1 + h2 + bar1 + 2.8 + h4
    local gap = max(0, min(1.6, (h - 5 - need) / 3))
    local yy = y + max(2, (h - need - gap * 3) / 2)
    local lw = card.levelText ~= "" and K.width(card.levelText, ls) or 0
    local sign = card.gender and not K.hasSign(card.name) and 5.5 or 0
    local fs = K.fit(card.name, ns, rw - lw - sign - (card.shiny and 5 or 0) - 3)
    K.bold(card.name, tx, yy + (ns - fs) * 0.6, fs, ink)
    local nx = tx + K.boldWidth(card.name, fs) + 1.2
    if sign > 0 then
      sexOf(card, nx, yy + 1.2, 5, sel)
      nx = nx + 5.5
    end
    if card.shiny then star(nx + 2, yy + 3.8, 2.3, C.gold) end
    K.text(card.levelText, tx, yy + 1.3, ls, soft, "right", rw, 0.95)
    yy = yy + h1 + gap
    if not card.egg then
      local right = tx + rw
      local vs = card.atkK or card.defK
      if card.item then
        -- (a battle's switch: by its picture, as on a wide card; the row's end is the matchup's)
        if vs then
          heldMark(card, x + is - 6, y + h - 9.5, 8)
        else
          heldMark(card, right - 8, yy - 1, 8)
          right = right - 9.5
        end
      end
      local cx = tx
      if card.t1 then
        -- (by name; two long ones -- another language's -- as the square badges)
        local bs, ts = 6.2, 4
        local w1, w2 = chipW(card.t1, bs, ts), card.t2 and chipW(card.t2, bs, ts) + 1.6 or 0
        if w1 + w2 <= right - tx - (vs and matchW(card, 5.4, 3.7) * 0.8 + 2 or 0) then
          typeChip(card.t1, cx, yy, bs, ts, ink)
          if card.t2 then typeChip(card.t2, cx + w1 + 1.6, yy, bs, ts, ink) end
          cx = cx + w1 + w2 + 2
        else
          cx = cx + typeBadge(card.t1, cx, yy, bs) + 1.2
          if card.t2 then cx = cx + typeBadge(card.t2, cx, yy, bs) + 1.2 end
          cx = cx + 1
        end
      end
      matchChips(card, cx, yy + 0.4, 5.4, 3.7, right - cx)
      yy = yy + h2 + gap
      if card.tag then
        -- (an item being used: whether it can)
        chip(card.tag, tx, yy + 1, 8.4, 5, card.tagOk and C.able or C.notAble, card.tagOk and "check" or "cross")
      else
        local hp = hpOf(P, i, card, clock, dt)
        local k = hp / card.maxHp
        bar(tx, yy, rw, bar1, k, hpColour(k), nil, sel)
        if card.expK then bar(tx, yy + bar1 + 0.8, rw, 1, card.expK, EXP_C, 0.95) end
        yy = yy + bar1 + 2.8 + gap
        local lx = tx
        if card.status then lx = lx + pill(card.status, lx, yy - 0.2, 6.2, 4, STATUS_C[card.statusId] or C.statusC) + 1.6 end
        local hw = K.width(hpText(card.maxHp * 1000 + card.maxHp), ls)
        if card.active then lx = lx + fitChip(T("party.inBattle"), lx, yy - 0.2, 6.4, 4, C.accent, "dot", tx + rw - hw - 2 - lx) + 1.4 end
        if card.ally then fitChip(card.ally, lx, yy - 0.2, 6.4, 4, C.slate2, nil, tx + rw - hw - 2 - lx) end
        K.text(hpText(floor(hp + 0.5) * 1000 + card.maxHp), tx, yy - 0.2, ls, ink, "right", rw, 0.95)
      end
    end
    K.setFade(f0)
    if i == 1 and not card.orderN then leadBadge(x + 0.8, y + 0.8, 4.2) end
    orderBadge(card, x + 2, y + 2)
    K.addHit(b, "win", A.CARD + i)
  end

  -- two trading places: how far slot i's along -> the card to draw there now (the old one first), mv's pop,
  -- words and pane colour set for it
  local function swapping(P, i, card, clock)
    mv.pop, mv.words, mv.was = 1, 1, nil
    local s = P.swap
    if not s or (i ~= s.a and i ~= s.b) then return card end
    local old, SWAP = i == s.a and s.oldA or s.oldB, s.T
    local t = clock - s.at - (i == s.b and SWAP.EACH or 0)
    if t < SWAP.OUT then
      local k = max(0, t / SWAP.OUT)
      mv.pop, mv.words = 1 - k * k * k, 1 - outCubic(k)
      return old
    end
    t = t - SWAP.OUT
    mv.pop, mv.words = max(0, outBack(t / SWAP.GROW)), outCubic((t - SWAP.GROW * 0.25) / SWAP.WORDS)
    mv.was, mv.wasK = not old.egg and old.t1 and TYPE[old.t1] or C.slate, outCubic(t / SWAP.WORDS)
    return card
  end

  -- the chosen card's border, gliding from card to card and to each one's size (as the Bag's does)
  local function drawRing(P, dt, e)
    local i = P.cur
    local gx, gy, gw, gh = GX[i], GY[i], GW[i], GH[i]
    if mv.ringP ~= P then
      mv.ringP = P
      mv.rx, mv.ry, mv.rw, mv.rh = gx, gy, gw, gh
    else
      mv.rx, mv.ry = approach(mv.rx, gx, dt, 22), approach(mv.ry, gy, dt, 22)
      mv.rw, mv.rh = approach(mv.rw, gw, dt, 22), approach(mv.rh, gh, dt, 22)
    end
    -- (a card in the hand carries its own)
    -- (in the look the card itself is the key)
    if not P.cards[i] or P.confirmFocus or P.drag or P.glide or K.look() then return end
    K.ring(K.R(mv.rx - 0.9, mv.ry - 0.9, mv.rw + 1.8, mv.rh + 1.8), (i == 1 and not P.narrow) and 6.9 or 5.9,
      C.accent, e, 1)
  end

  -- an empty place: faint glass
  local function emptyCard(i)
    local b = K.R(GX[i], GY[i], GW[i], GH[i])
    K.col(C.white, 0.16)
    K.box("fill", b, i == 1 and 6 or 5)
    K.ring(b, i == 1 and 6 or 5, C.white, 0.35, 0.3)
  end

  -- ------- the top: what the screen's for, and the way out
  local function drawTop(P, x, y, w)
    local title = P.title or ""
    if P.view == "switch" then title = T("party.moveTo")
    elseif P.view == "softboiled" then title = T("party.useOnWhich") end
    local forced = P.base == "battle_faint"
    local bw = 0
    local bh, bs = P.tall and K.navH(11) or 8, P.tall and 5.6 or 4.2
    local topH = P.tall and TOP_TALL or TOP_H
    local base = P.base
    local picking = P.view == "switch" or P.view == "softboiled" or base == "use" or base == "give"
      or base == "battleUse" or base == "choose" or base == "choose_multi" or base == "move_tutor"
    if not forced then
      -- (a lesson's: Skip, as its B)
      local label = T(P.pd and "hint.skip" or (picking and "hint.cancel" or (P.c.battle and "hint.back" or "hint.close")))
      bw = K.pillW(label, bh)
      K.pill(label, x + w - bw, y + 1.5, bh, "win", A.CANCEL)
    end
    -- (choosing a team: Confirm, with how many of how many)
    if base == "choose_multi" then
      local label = T("party.confirm")
      local cnt = countT(#P.order * 100 + P.max)
      local cs = bs - 0.4
      local cw = K.width(label, bs) + K.width(cnt, cs) + 12
      local cb = K.R(x + w - bw - cw - 3, y + 1.5, cw, bh)
      local any = #P.order > 0
      local keyed = K.key(cb, nil, C.accent, any, false)
      if not keyed then
        K.col(any and C.accent or C.white, any and 0.95 or 0.55)
        K.box("fill", cb, bh / 2)
      end
      if P.confirmFocus then K.ring(cb, bh / 2, C.accent, 0.9, 1) K.focusRing(cb, bh / 2) end
      K.text(label, cb[1] + 4, cb[2] + (bh - bs * 1.2) / 2, bs, (any or keyed) and C.white or C.accent)
      K.text(cnt, cb[1], cb[2] + (bh - cs * 1.2) / 2, cs, (any or keyed) and C.white or C.soft, "right", cw - 4)
      K.addHit(cb, "win", A.CONFIRM)
      bw = bw + cw + 3
    end
    -- (the glass themes: on a slanted plate in the screen's colour)
    if not K.titlePlate(title, x, y + 1.5, w - bw - 4, bh, P.compact and 4.4 or (P.tall and 6.4 or 5.2)) then
      local fs = K.fit(title, P.compact and 4.4 or (P.tall and 7 or 6), w - bw - 6)
      K.bold(title, x + 1, y + (topH - fs * 1.2) / 2, fs, C.ink)
    end
  end

  -- ------- the chosen one's menu, by its card
  local function drawMenu(P, clock, body)
    local mm = P.menu
    if mm ~= mv.menu then
      mv.menu, mv.menuAt = mm, clock
    end
    local i = mm.i or P.cur
    K.dim(body, 0.14)
    K.addHit(body, "win", A.SCRIM)
    local rows = mm.rows
    local rh, size = P.tall and K.tap(14) or (8 + (K.textScale() - 1) * 3), P.tall and 6.4 or 4.6
    local mw = P.tall and 56 or 40
    for k = 1, #rows do mw = max(mw, K.width(rows[k].text, size) + 12) end
    mw = min(mw, body[3] - 2 * M)
    local mh = #rows * rh + 3
    local mx, my
    if P.narrow then
      mx = body[1] + (body[3] - mw) / 2
      my = GY[i] + GH[i] + 1
      if my + mh > body[2] + body[4] - M then my = GY[i] - mh - 1 end
    elseif i == 1 then
      mx = GX[1] + GW[1] - mw * 0.35
      my = GY[1] + GH[1] * 0.42
    else
      mx = GX[i] - mw - 2
      my = GY[i] + GH[i] / 2 - mh / 2
    end
    my = max(body[2] + TOP_H, min(my, body[2] + body[4] - mh - M))
    mx = max(body[1] + M, min(mx, body[1] + body[3] - mw - M))
    local e = outBack((clock - mv.menuAt) / 0.22)
    local fa = outCubic((clock - mv.menuAt) / 0.12)
    G.push()
    local cx, cy = K.X(mx + mw / 2), K.Y(my + mh / 2)
    G.translate(cx, cy)
    G.scale(0.9 + 0.1 * e, 0.9 + 0.1 * e)
    G.translate(-cx, -cy)
    local fade0 = K.getFade()
    K.setFade(fade0 * fa)
    local b = K.R(mx, my, mw, mh)
    K.menuGlass(b, 5)
    for k = 1, #rows do
      local rb = K.R(mx + 1.5, my + 1.5 + (k - 1) * rh, mw - 3, rh)
      local on = k == mm.sel
      if on then K.selection(rb, true, 3) end
      local r = rows[k]
      local put = on and K.bold or K.text
      put(r.text, rb[1] + 4, rb[2] + (rh - size * 1.2) / 2, K.fit(r.text, size, mw - 10),
        on and C.white or (r.fm and C.accent or C.ink))
      K.addHit(rb, "win", A.MENU + k)
    end
    K.setFade(fade0)
    G.pop()
  end

  -- ------- the game's words: a bubble along the foot; yes / no beside; a list to pick from; a level's stats
  local function drawPrompt(P, clock, body)
    local p = P.prompt
    if p ~= mv.prompt then
      mv.prompt, mv.promptAt = p, clock
    end
    local e = outCubic((clock - mv.promptAt) / 0.18)
    local x, w = body[1] + M, body[3] - M * 2
    if p.kind == "pick" or p.kind == "stats" then
      K.dim(body, 0.18 * e)
      local size = P.tall and 5.6 or 4.6
      local rh = P.tall and K.tap(14) or (8 + (K.textScale() - 1) * 3)
      local n = p.kind == "pick" and #p.names + 1 or 6
      local sw = min(w, 110)
      local title = p.pages[1] or ""
      local tl = title ~= "" and wrap("pickTitle", title, sw - 10, 4.4) or nil
      local th = tl and #tl * lineH(4.4) + 3 or 3
      local sh = th + n * rh + 4
      local sx, sy = body[1] + (body[3] - sw) / 2, body[2] + (body[4] - sh) / 2 + (1 - e) * 6
      local b = K.R(sx, sy, sw, sh)
      K.sayGlass(b, 6, 0.92)
      K.addHit(b, "win", A.MSG)
      if tl then
        for k = 1, #tl do K.bold(tl[k], sx + 5, sy + 3 + (k - 1) * lineH(4.4), 4.4, C.ink) end
      end
      for k = 1, n do
        local rb = K.R(sx + 2, sy + th + 1 + (k - 1) * rh, sw - 4, rh)
        if p.kind == "pick" then
          local last = k == n
          local on = (last and p.sel == n) or k == p.sel
          if on and not last then K.selection(rb, true, 3) end
          local s = last and T("hint.cancel") or p.names[k]
          K.text(s, rb[1] + 4, rb[2] + (rh - size * 1.2) / 2, size, on and not last and C.white or (last and C.accent or C.ink))
          K.addHit(rb, "win", last and A.NO or (A.PICK + k))
        else
          local f = STAT_FIELDS[k]
          K.text(T(STAT_KEYS[k]), rb[1] + 4, rb[2] + (rh - size * 1.2) / 2, size, C.ink)
          local s
          if p.page == 1 then s = plus((p.new[f] or 0) - (p.old[f] or 0)) else s = numT(p.new[f] or 0) end
          K.bold(s, rb[1], rb[2] + (rh - size * 1.2) / 2, size, p.page == 1 and C.green or C.ink, "right", rb[3] - 4)
          if k < n then K.hairline(rb[1] + 3, rb[2] + rh, rb[3] - 6) end
        end
      end
      return
    end
    local size, small = P.tall and 6 or 5, P.tall and 5 or 4.2
    local yes = p.kind == "yesno"
    local bwid = yes and (P.tall and 34 or 26) or 0
    local text = p.pages[p.page] or ""
    -- (the words kept clear of the yes / no or the arrow at the right; a long page in smaller words, so it
    -- fits the screen -- Teachy TV's lessons speak at length)
    local room = w - 10 - (yes and bwid or 9)
    local lines = wrap("msg", text, room, size)
    if #lines * lineH(size) + 7 > body[4] * 0.45 then
      size = small
      lines = wrap("msgS", text, room, size)
    end
    local bh = min(body[4] - M * 2, max(P.tall and (yes and 35 or 22) or 16, #lines * lineH(size) + 7))
    local by = body[2] + body[4] - bh - M + (1 - e) * 6
    local b = K.R(x, by, w, bh)
    K.sayGlass(b, 6, 0.93)
    K.addHit(b, "win", A.MSG)
    -- (typed out as the game's are, quickly: each line uncovered left to right)
    local left = (clock - (p.at or mv.promptAt)) * 90
    for k = 1, #lines do
      local s = lines[k]
      if left <= 0 then break end
      local ly = by + 3.5 + (k - 1) * lineH(size)
      if left < #s then
        local lw = K.width(s, size) * left / #s
        G.intersectScissor(K.X(x + 4), K.Y(ly - 1), (lw + 1) * K.sc, lineH(size) * 1.4 * K.sc)
        K.text(s, x + 5, ly, size, C.ink)
        K.scissor(bodyNow)
      else
        K.text(s, x + 5, ly, size, C.ink)
      end
      left = left - #s
    end
    if yes then
      local yb = K.R(x + w - bwid - 2, by + 2.5, bwid - 1, (bh - 7) / 2)
      local nb = K.R(x + w - bwid - 2, by + 4.5 + (bh - 7) / 2, bwid - 1, (bh - 7) / 2)
      K.button(yb, T("party.yes"), p.yes and "accent" or "gray", false, small)
      K.button(nb, T("party.no"), p.yes and "gray" or "accent", false, small)
      K.addHit(yb, "win", A.YES)
      K.addHit(nb, "win", A.NO)
    else
      local k = 0.5 + 0.5 * sin(clock * 5)
      K.chevron(x + w - 6, by + bh - 4 + k * 0.8, 2.6, C.accent, 2)
    end
  end

  -- (the Bag's prompts are the same bubble: any state with .prompt)
  function V.drawPrompt(S, clock, body)
    G = K.graphics()
    bodyNow = body
    drawPrompt(S, clock, body)
  end

  function V.draw(body, clock, portrait, P)
    G = K.graphics()
    bodyNow = body
    local dt = mv.lastT and max(0, min(0.1, clock - mv.lastT)) or 0
    mv.lastT = clock
    if P.view == "summary" and P.sum and sumView then
      sumView.draw(body, clock, portrait, P.sum)
      if P.prompt then drawPrompt(P, clock, body) end
      return
    end
    local x, y, w, h = body[1], body[2], body[3], body[4]
    -- (the backdrop's lights: the chosen one's types, eased; slate for an egg)
    local card = P.cards[P.cur]
    local t1 = card and not card.egg and card.t1 and TYPE[card.t1] or nil
    local t2 = t1 and (card.t2 and card.t2 ~= card.t1 and TYPE[card.t2] or t1) or C.slate2
    t1 = t1 or C.slate
    local rate = mv.coloured and 6 or 1000
    mv.coloured = true
    if K.accentTo then K.accentTo(t1) end   -- (the accent: where the colour is heading)
    mv.r, mv.g, mv.b = approach(mv.r, t1[1] / 255, dt, rate), approach(mv.g, t1[2] / 255, dt, rate),
      approach(mv.b, t1[3] / 255, dt, rate)
    local k2 = t2 == t1 and 0.35 or 0
    mv.r2 = approach(mv.r2, (t2[1] + (255 - t2[1]) * k2) / 255, dt, rate)
    mv.g2 = approach(mv.g2, (t2[2] + (255 - t2[2]) * k2) / 255, dt, rate)
    mv.b2 = approach(mv.b2, (t2[3] + (255 - t2[3]) * k2) / 255, dt, rate)
    K.backdrop(body, clock, mv.r, mv.g, mv.b, mv.r2, mv.g2, mv.b2)
    K.scissor(body)
    -- (the party's own: a large Poké Ball turning slowly behind the cards, a smaller one by it, in the
    -- chosen one's colour; HeartGold / SoulSilver's ground has a ball in its middle already)
    if Art and K.shape() ~= "johto" then
      BALL_BG[1], BALL_BG[2], BALL_BG[3] = mv.r * 255 * 0.85, mv.g * 255 * 0.85, mv.b * 255 * 0.85
      local big = min(h * 1.15, w * 0.9)
      Art.pocket("POKE_BALLS", x + w * 0.68, y + h * 0.6, big, clock * 0.035, BALL_BG, 0.2)
      Art.pocket("POKE_BALLS", x + w * 0.1, y + h * 0.18, big * 0.38, -clock * 0.05, BALL_BG, 0.14)
    end
    -- (a phone held upright, its rows tall enough for the large card)
    local pt = y + TOP_TALL + 2
    P.tall = not P.compact and w < NARROW and (y + h - M - pt - GAP * 5) / 6 >= TALL_MIN + (K.textScale() - 1) * 12
    drawTop(P, x + M, y + 1, w - M * 2)
    local top = P.tall and pt or y + TOP_H + 2
    layout(P, x + M, top, w - M * 2, y + h - M - top)
    local drag, glide = P.drag, P.glide
    local under = glide and glide.a ~= glide.b and P.cards[glide.a] or nil
    -- (the two let go: the one dragged from where it was, the other from the place it had)
    local gk = glide and outCubic((clock - glide.at) / glide.T) or 1
    local picking = P.view == "switch" or P.view == "softboiled"
    for i = 1, 6 do
      local c = swapping(P, i, P.cards[i], clock)
      -- (the cards settling in one after another as it opens)
      local e = outCubic((clock - P.openAt - (i - 1) * 0.04) / 0.32)
      K.rise(e, 6)
      if drag and i == drag.i or glide and (i == glide.b or i == glide.a) then
        -- (in the hand, or on its way home: drawn last, over the others)
        if drag then emptyCard(i) end
      elseif c then
        local sel = i == P.cur
        local mark = (picking and i == P.from or drag and i == drag.over) and C.green or nil
        local cx, cy = GX[i], GY[i]
        -- (a partner's faded while it isn't the one chosen)
        local f0 = K.getFade()
        if c.ally and not sel then K.setFade(f0 * 0.6) end
        mv.held = sel and P.view == "menu" and P.menu ~= nil and K.look() ~= nil
        if mv.held then sel = false end
        if P.tall then tallCard(P, i, c, cx, cy, GW[i], GH[i], clock, dt, sel, mark)
        elseif P.narrow or i > 1 then rowCard(P, i, c, cx, cy, GW[i], GH[i], clock, dt, sel, mark)
        else bigCard(P, i, c, GX[i], GY[i], GW[i], GH[i], clock, dt, sel, mark) end
        K.setFade(f0)
      else
        emptyCard(i)
      end
      K.settle(e)
    end
    mv.pop, mv.words, mv.was = 1, 1, nil
    if under then
      local a, b = glide.a, glide.b
      local cx, cy = GX[b] + (GX[a] - GX[b]) * gk, GY[b] + (GY[a] - GY[b]) * gk
      if not K.retro() then
        K.col(K.UI.card, 0.75 * (1 - gk))
        K.box("fill", K.R(cx, cy, GW[a], GH[a]), 6)
      end
      if P.tall then tallCard(P, a, under, cx, cy, GW[a], GH[a], clock, dt, false, nil)
      else rowCard(P, a, under, cx, cy, GW[a], GH[a], clock, dt, false, nil) end
    end
    local top1 = drag and drag.i or glide and glide.b
    local c1 = top1 and P.cards[top1]
    if c1 then
      -- (the one in the hand: as wide as a row -- the lead's big card, wide, taken as one of the five -- under the
      -- finger where it was taken, lifted)
      local row = top1 == 1 and not P.narrow
      local cw, ch = row and GW[2] or GW[top1], row and GH[2] or GH[top1]
      local cx, cy
      if drag then
        cx = drag.x - (row and min(drag.gx, cw * 0.5) or drag.gx)
        cy = drag.y - (row and ch / 2 or drag.gy)
      else
        cx, cy = glide.bx + (GX[top1] - glide.bx) * gk, glide.by + (GY[top1] - glide.by) * gk
      end
      local lift = drag and outCubic((clock - drag.at) / 0.12) or 1 - gk
      local cb = K.R(cx, cy, cw, ch)
      K.shadow(cb, 6, 1 + 3 * lift, 0.1 + 0.16 * lift)
      if not K.retro() then
        -- (over the others: something of its own behind the glass)
        K.col(K.UI.card, 0.75)
        K.box("fill", cb, 6)
      end
      if P.tall then tallCard(P, top1, c1, cx, cy, cw, ch, clock, dt, true, nil)
      else rowCard(P, top1, c1, cx, cy, cw, ch, clock, dt, true, nil) end
      K.ring(K.R(cx - 0.9, cy - 0.9, cw + 1.8, ch + 1.8), 5.9, C.accent, 1, 1)
    end
    drawRing(P, dt, outCubic((clock - P.openAt - (P.cur - 1) * 0.04 - 0.12) / 0.25))
    if P.view == "menu" and P.menu then drawMenu(P, clock, body) else mv.menu = nil end
    if P.prompt then drawPrompt(P, clock, body) else mv.prompt = nil end
    K.scissor(bodyNow)
  end

  return V
end
