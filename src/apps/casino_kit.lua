-- The Casino's shared drawing: what every table's window draws with, so they look like one place. A dark
-- stage with soft lights (as Rocket Slots'), panes of glass, felt, chips, playing cards, the stake's stepper,
-- buttons, the result's banner with a shower of coins, and the fighters' and racers' sprites (PMD SpriteCollab's,
-- src/pmd_art.lua). Everything in units, on the kit; nothing here makes a table or a closure per call.
--
--   Ck = casinoKit(env)        (made once: the casino's window keeps it as env.ck)
--   Ck.C                       the colours (constants: never changed)
--   Ck.STAGE.<name>            a stage's colours: lobby, roulette, cards, poker, race, fight, prizes (top / foot the
--                              ground, three lights, plate / plateTop a sign's two tones, tint the game's colour)
--   Ck.stage(body, clock, look)            R//OCKET.EXE's ground: gunmetal to obsidian with the game's colour mixed
--                                          in, a faint grid, two of its lights drifting
--   Ck.hazard(b, a)                        amber stripes leaning across b (the head's trim)
--   Ck.emblem(x, y, s, clock)              the Rocket R on a crimson chamfered square
--   The glass themes' look (nothing of it in the Retro themes, where K.slant is a box and the lights are off):
--   Ck.sign(word, x, y, w, h, clock, look, fast, align) -> the plate's right edge   a slanted plate in a gold
--       rim, bulbs stepping along its edges (racing when `fast`), a shine crossing the word; align "center"
--   Ck.plate(b, top, deep, lean, a)        a slanted two-tone plate (a label's ground)
--   Ck.label(text, x, y, h, top, deep, size, a) -> its width   a word on a slanted plate as wide as it needs (Ck.labelW(text, h, size): that width beforehand)
--   Ck.tabs(x, y, w, h, n, shown) -> true | false   K.tabTrack: a slanted track, its thumb in the game's colour
--       at `shown` (1..n, eased by the caller); false in the Retro themes (draw a plain switch)
--   Ck.chosen(b, rad, a)                   the chosen row / card / pane: a wash of the game's colour, two slanted
--                                          bands of light down it, a light crossing it now and then
--   Ck.accent(look)                        the game's colour as the kit's accent from here on (the host does it)
--   Ck.glow(cx, cy, rx, ry, c, a)          one soft additive light (nothing headless / in the Retro themes)
--   Ck.pane(b, rad, a, edge) ; Ck.glaze(b, rad) ; Ck.well(b, rad)   glass, a sheen over a colour, a sunk readout
--   Ck.focus(b, rad)                       a controller's focus: a gold ring round b
--   Ck.felt(b, rad, c)                     a table's felt in a wooden rim (c: Ck.C.felt / feltBlue / feltRed)
--   Ck.chip(cx, cy, r, value, a)           a chip in its value's colour
--   Ck.chips(cx, foot, r, amount, most)    a stack for an amount (at most `most` chips, 6)
--   Ck.suit(suit, cx, cy, size, a)         1 spade, 2 heart, 3 diamond, 4 club (shapes: the fonts have none)
--   Ck.card(x, y, w, h, card, face, a)     a playing card (1..52, Cs.rankOf / suitOf); face 1 up, 0 its back,
--                                          between: turning over ; card nil / 0: a back
--   Ck.rankText(card)                      "A" "K" "Q" "J" "10" .. "2"
--   Ck.money(n, x, y, size, c, align)      an amount of R-Chips: the chip's mark and the number (align "left" |
--                                          "center" | "right" about x) -> its width ; Ck.moneyW(n, size)
--   Ck.chipMark(x, y, size, a)             the R-Chip's mark alone, a size-high disc from x, y
--   Ck.cash(n, x, y, size, c, align)       Pokédollars, with the game's sign -> its width ; Ck.cashW(n, size)
--   Ck.ROCKET                              R//OCKET.EXE's colours: obsidian, gunmetal, slate, crimson, amber, green,
--                                          ash, white (held in every theme: draw them under K.themeHold)
--   Ck.chamfer(b, cut, fill, a, line, la)  a panel with its top-left and bottom-right corners cut at 45 degrees
--                                          (one convex polygon; `line` an edge in that colour)
--   Ck.brackets(b, len, c, a)              corner brackets: an L at each of a box's corners
--   Ck.grid(b, step, c, a)                 a faint grid of lines across a box
--   Ck.bars(b, n, a)                       iron bars down a box (a cage's, a teller's window): n of them, lit on
--                                          one side
--   Ck.portrait(key, face, x, y, size, a)  a PMD portrait (src/pmd_data.lua's "53p": the Cage's cashier) -- `face`
--                                          "Normal" "Happy" ... -- size units square from x, y -> false without it
--   Ck.stepper(b, n, focused, argDown, argUp, label)   < n chips > with its hits ("win", arg) ; label above it, small
--   Ck.button(b, label, style, focused, arg, off)      "gold" | "red" | "green" | "glass" ; off: dimmed, no hit
--   Ck.outlined(s, x, y, size, c, w, a)    a banner's words (centred in w)
--   Ck.result(body, clock, since, word, amount, tone)  the round's result across the body: "win" (gold, the
--       amount counting up), "lose" (grey), "push" (blue); `since` seconds ago. -> true while it shows
--       (Ck.RESULT_T seconds)
--   Ck.burst(x, y, n) ; Ck.particles(clock, body)      coins from x, y ; drawn (and moved) once a frame
--   Ck.sprite(key, anim, t, cx, foot, px, flip, a) -> true | false   a Pokémon's frame `t` seconds into its
--       animation (looping), its ground point at cx, foot; px units to a sprite pixel (Ck.snap(px): whole screen
--       pixels); flip: facing left. false: no sheet (draw env.monIcon instead)
--   Ck.spriteOnce(key, anim, t, ...)       the same, holding the last frame past its end
--   Ck.animLen(key, anim) -> seconds ; Ck.hitAt(key, anim) -> seconds to the Attack's hit ; Ck.has(key, anim)
--   Ck.spriteH(key) -> the idle frame's height in sprite pixels (to size it) ; Ck.shadow(key, cx, foot, px, a)
--   Ck.roll(shown, target, dt)             a readout's number easing to its value
--   Ck.se(name)                            a sound (queue every name in the window's SOUNDS: env.prewarm)

local floor, max, min, sin, cos, abs, pi = math.floor, math.max, math.min, math.sin, math.cos, math.abs, math.pi

local C = {
  bg = { 14, 9, 30 }, text = { 240, 236, 246 }, soft = { 168, 156, 196 }, faint = { 112, 100, 140 },
  glass = { 206, 190, 255 }, smoke = { 30, 18, 58 }, well = { 6, 3, 18, 0.5 },
  white = { 255, 255, 255 }, black = { 0, 0, 0 }, shade = { 0, 0, 0, 0.55 },
  red = { 232, 40, 72 }, redTop = { 244, 66, 86 }, redDark = { 96, 12, 34 }, redDeep = { 158, 20, 48 },
  gold = { 252, 204, 60 }, goldTop = { 255, 232, 130 }, goldDark = { 170, 116, 16 },
  green = { 64, 214, 122 }, greenTop = { 110, 232, 150 }, greenDark = { 22, 140, 74 },
  blue = { 70, 150, 255 }, blueDark = { 30, 70, 160 }, pink = { 255, 92, 170 }, cyan = { 80, 220, 230 },
  purple = { 170, 90, 255 }, violet = { 120, 70, 255 }, violetHi = { 150, 110, 255 },
  coin = { 255, 210, 70 }, coinEdge = { 196, 132, 20 },
  felt = { 24, 120, 72 }, feltHi = { 40, 150, 92 }, feltLo = { 12, 78, 48 },
  feltBlue = { 28, 84, 150 }, feltBlueHi = { 44, 108, 180 }, feltBlueLo = { 14, 50, 100 },
  feltRed = { 140, 34, 50 }, feltRedHi = { 170, 50, 66 }, feltRedLo = { 90, 18, 32 },
  wood = { 112, 66, 34 }, woodHi = { 160, 104, 58 }, woodLo = { 62, 34, 16 },
  cardFace = { 250, 248, 240 }, cardEdge = { 150, 146, 160 }, cardInk = { 34, 30, 48 }, cardRed = { 214, 36, 56 },
  cardBack = { 170, 30, 56 }, cardBackHi = { 214, 60, 80 }, cardBackLo = { 110, 14, 38 },
  grey = { 120, 116, 136 }, greyTop = { 150, 146, 166 }, greyDark = { 60, 56, 76 },
}
-- a stage: the ground's top and foot, three lights
local STAGE = {
  lobby = { top = { 22, 25, 32 }, foot = { 13, 14, 18 }, { 217, 30, 54 }, { 245, 158, 11 }, { 90, 100, 124 },
            plate = { 150, 20, 38 }, plateTop = { 217, 30, 54 }, tint = { 217, 30, 54 } },
  roulette = { top = { 46, 14, 34 }, foot = { 10, 4, 14 }, { 252, 186, 60 }, { 220, 40, 70 }, { 60, 190, 110 },
               plate = { 140, 18, 44 }, plateTop = { 226, 56, 78 }, tint = { 232, 60, 80 } },
  cards = { top = { 10, 44, 40 }, foot = { 4, 12, 16 }, { 60, 200, 130 }, { 252, 196, 80 }, { 70, 150, 255 },
            plate = { 14, 104, 62 }, plateTop = { 44, 168, 102 }, tint = { 40, 170, 110 } },
  poker = { top = { 14, 28, 62 }, foot = { 4, 8, 22 }, { 70, 150, 255 }, { 252, 196, 80 }, { 150, 90, 255 },
            plate = { 24, 66, 150 }, plateTop = { 58, 120, 224 }, tint = { 70, 140, 255 } },
  race = { top = { 54, 28, 12 }, foot = { 14, 8, 6 }, { 255, 150, 50 }, { 252, 210, 90 }, { 240, 80, 50 },
           plate = { 168, 82, 12 }, plateTop = { 240, 140, 40 }, tint = { 255, 150, 50 } },
  fight = { top = { 52, 10, 20 }, foot = { 10, 3, 10 }, { 240, 50, 60 }, { 252, 186, 60 }, { 150, 70, 255 },
            plate = { 150, 28, 22 }, plateTop = { 244, 86, 52 }, tint = { 240, 60, 70 } },
  cage = { top = { 22, 25, 32 }, foot = { 13, 14, 18 }, { 217, 30, 54 }, { 245, 158, 11 }, { 90, 100, 124 },
           plate = { 150, 20, 38 }, plateTop = { 217, 30, 54 }, tint = { 217, 30, 54 } },
  prizes = { top = { 44, 20, 66 }, foot = { 10, 5, 22 }, { 252, 196, 60 }, { 80, 200, 240 }, { 255, 92, 170 },
             plate = { 170, 96, 10 }, plateTop = { 250, 170, 40 }, tint = { 255, 176, 40 } },
  dojo = { top = { 60, 30, 16 }, foot = { 16, 8, 6 }, { 232, 70, 46 }, { 252, 196, 80 }, { 190, 178, 112 },
           plate = { 150, 30, 26 }, plateTop = { 232, 70, 46 }, tint = { 232, 90, 50 } },
}
-- a chip's colour by its value (R-Chips), its edge marks'
local CHIP = {
  { 5000, { 252, 204, 60 }, { 120, 76, 8 } }, { 1000, { 150, 80, 230 }, { 255, 255, 255 } },
  { 500, { 40, 40, 52 }, { 252, 204, 60 } }, { 100, { 40, 170, 100 }, { 255, 255, 255 } },
  { 50, { 60, 120, 230 }, { 255, 255, 255 } }, { 10, { 222, 48, 70 }, { 255, 255, 255 } },
  { 5, { 255, 140, 40 }, { 255, 255, 255 } }, { 1, { 236, 232, 240 }, { 70, 110, 200 } },
  { 0, { 200, 196, 210 }, { 90, 90, 110 } },
}
-- R//OCKET.EXE's colours
local ROCKET = {
  obsidian = { 13, 14, 18 }, gunmetal = { 22, 25, 32 }, slate = { 43, 48, 60 }, crimson = { 217, 30, 54 },
  amber = { 245, 158, 11 }, green = { 34, 197, 94 }, ash = { 139, 147, 167 }, white = { 241, 245, 249 },
}
-- the R-Chip's mark: Rocket crimson, a white inlay
local MARK, MARK_IN = { 217, 30, 54 }, { 255, 255, 255 }
local RANK = { [11] = "J", [12] = "Q", [13] = "K", [14] = "A" }
local PARTICLES = 70
local RESULT_T = 2.6

return function(env)
  local K = env.K
  local Ck = { C = C, STAGE = STAGE, RESULT_T = RESULT_T, ROCKET = ROCKET }
  local function G() return K.graphics() end
  function Ck.brackets(b, len, c, a)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local t = 0.5
    len = min(len or 3, w / 3, h / 3)
    K.col(c or ROCKET.amber, a or 0.9)
    K.box("fill", K.R(x, y, len, t), 0)
    K.box("fill", K.R(x, y, t, len), 0)
    K.box("fill", K.R(x + w - len, y, len, t), 0)
    K.box("fill", K.R(x + w - t, y, t, len), 0)
    K.box("fill", K.R(x, y + h - t, len, t), 0)
    K.box("fill", K.R(x, y + h - len, t, len), 0)
    K.box("fill", K.R(x + w - len, y + h - t, len, t), 0)
    K.box("fill", K.R(x + w - t, y + h - len, t, len), 0)
  end
  function Ck.grid(b, step, c, a)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    step = step or 6
    K.col(c or ROCKET.slate, a or 0.25)
    local i = step
    while i < w do
      K.box("fill", K.R(x + i, y, 0.25, h), 0)
      i = i + step
    end
    i = step
    while i < h do
      K.box("fill", K.R(x, y + i, w, 0.25), 0)
      i = i + step
    end
  end
  function Ck.bars(b, n, a)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    n = max(1, n or 5)
    local gap = w / (n + 1)
    local bw = min(1.4, gap * 0.3)
    for i = 1, n do
      local bx = x + gap * i - bw / 2
      K.col(C.black, 0.35 * (a or 1))
      K.box("fill", K.R(bx + 0.4, y, bw, h), 0)
      K.grad(K.R(bx, y, bw, h), 0, ROCKET.slate, ROCKET.obsidian, a)
      K.col(ROCKET.ash, 0.7 * (a or 1))
      K.box("fill", K.R(bx, y, bw * 0.35, h), 0)
    end
  end
  function Ck.portrait(key, face, x, y, size, a)
    local e = env.pmd and env.pmd(key)
    local q = e and (e.quads[face] or e.quads.Normal)
    if not q then return false end
    local g = G()
    local s = size * K.sc / 40
    K.themeHold(true)
    K.col(C.white, a)
    g.draw(e.image, q[1], floor(K.X(x) + 0.5), floor(K.Y(y) + 0.5), 0, s, s)
    K.themeHold(false)
    return true
  end
  function Ck.chamfer(b, cut, fill, a, line, la)
    local g = G()
    local sc = K.sc
    local x, y, w, h = K.X(b[1]), K.Y(b[2]), b[3] * sc, b[4] * sc
    local c = min(cut or 2, b[3] / 2, b[4] / 2) * sc
    if fill then
      K.col(fill, a)
      g.polygon("fill", x + c, y, x + w, y, x + w, y + h - c, x + w - c, y + h, x, y + h, x, y + c)
    end
    if line then
      K.col(line, la)
      g.setLineWidth(max(1, 0.35 * sc))
      g.polygon("line", x + c, y, x + w, y, x + w, y + h - c, x + w - c, y + h, x, y + h, x, y + c)
    end
  end
  local numText = K.textCache(function(n) return tostring(n) end)

  function Ck.se(name) if env.se then pcall(env.se, name) end end

  function Ck.roll(shown, target, dt)
    if not shown or K.retro() then return target end
    local d = target - shown
    if abs(d) < 1 then return target end
    local step = d * min(1, (dt or 0.016) * 12)
    if abs(step) < 1 then step = d > 0 and 1 or -1 end
    return shown + step
  end

  -- ------- light, glass, the stage
  local glowMesh
  function Ck.glow(cx, cy, rx, ry, c, a)
    if K.retro() then return end
    local g = G()
    if glowMesh == nil then
      glowMesh = false
      if g.newMesh then
        local v = { { 0, 0, 0, 0, 1, 1, 1, 1 } }
        for i = 0, 28 do
          local t = i / 28 * 2 * pi
          v[#v + 1] = { cos(t), sin(t), 0, 0, 1, 1, 1, 0 }
        end
        local ok, m = pcall(g.newMesh, v, "fan", "static")
        glowMesh = ok and m or false
      end
    end
    if not glowMesh then return end
    g.setBlendMode("add")
    K.col(c, a)
    g.draw(glowMesh, K.X(cx), K.Y(cy), 0, rx * K.sc, ry * K.sc)
    g.setBlendMode("alpha")
  end
  function Ck.pane(b, rad, a, edge) K.glass(b, rad, a or 0.1, C.glass, 0.32, edge or 0.3) end
  function Ck.glaze(b, rad) K.glass(b, rad, 0, nil, 0.55, 0.45) end
  -- a controller's focus: a gold ring (pulsing a little)
  function Ck.focus(b, rad)
    K.ring(K.R(b[1] - 0.8, b[2] - 0.8, b[3] + 1.6, b[4] + 1.6), (rad or 0) + 0.8, C.gold, 0.7 + 0.3 * K.pulse(), 0.7)
  end
  function Ck.well(b, rad)
    K.col(C.well)
    K.box("fill", b, rad or 2)
    K.ring(b, rad or 2, C.white, 0.14, 0.3)
  end

  -- the stage: R//OCKET.EXE's ground (gunmetal down to obsidian, the game's own colour mixed in a little), a faint
  -- grid, two of the game's lights drifting slowly
  function Ck.stage(body, clock, look)
    look = look or STAGE.lobby
    local x, y, w, h = body[1], body[2], body[3], body[4]
    K.grad(body, 0, K.mix(ROCKET.gunmetal, look.top, 0.45), K.mix(ROCKET.obsidian, look.foot, 0.3))
    K.scissor(body)
    Ck.grid(body, 8, ROCKET.slate, 0.3)
    Ck.glow(x + w * (0.22 + 0.08 * sin(clock * 0.17)), y + h * (0.32 + 0.08 * cos(clock * 0.13)), w * 0.55, h * 0.75, look[1], 0.13)
    Ck.glow(x + w * (0.78 + 0.08 * cos(clock * 0.11)), y + h * (0.66 + 0.07 * sin(clock * 0.15)), w * 0.5, h * 0.7, look[2], 0.1)
  end
  -- hazard trim: amber and black stripes leaning across b, faint
  function Ck.hazard(b, a)
    local g = G()
    if not (g.getScissor and g.intersectScissor) then return end
    local sx, sy, sw, sh = g.getScissor()
    g.intersectScissor(K.X(b[1]), K.Y(b[2]), max(0, b[3] * K.sc), max(0, b[4] * K.sc))
    K.col(ROCKET.amber, a or 0.35)
    local step, hh = 2.6, b[4]
    local i = -hh
    while i < b[3] do
      local x0 = b[1] + i
      g.polygon("fill", K.X(x0), K.Y(b[2] + hh), K.X(x0 + hh), K.Y(b[2]), K.X(x0 + hh + step / 2), K.Y(b[2]),
        K.X(x0 + step / 2), K.Y(b[2] + hh))
      i = i + step
    end
    if sx then g.setScissor(sx, sy, sw, sh) else g.setScissor() end
  end
  -- the Rocket R: a crimson chamfered square, the white R, a glow
  function Ck.emblem(x, y, s, clock)
    Ck.glow(x + s / 2, y + s / 2, s * 0.9, s * 0.9, ROCKET.crimson, 0.25 + 0.08 * sin((clock or 0) * 2))
    K.themeHold(true)
    Ck.chamfer(K.R(x, y, s, s), s * 0.22, ROCKET.crimson, 1, K.light(ROCKET.crimson, 0.35), 0.9)
    K.bold("R", x, y + s * 0.1, s * 0.68, ROCKET.white, "center", s)
    K.themeHold(false)
  end

  -- a table: felt in a wooden rim
  function Ck.felt(b, rad, c)
    c = c or C.felt
    local hi = c == C.feltBlue and C.feltBlueHi or (c == C.feltRed and C.feltRedHi or C.feltHi)
    local lo = c == C.feltBlue and C.feltBlueLo or (c == C.feltRed and C.feltRedLo or C.feltLo)
    rad = rad or 5
    K.shadow(b, rad, 1.2, 0.4)
    K.grad(b, rad, C.woodHi, C.woodLo)
    local inner = K.R(b[1] + 1.4, b[2] + 1.4, b[3] - 2.8, b[4] - 2.8)
    K.grad(inner, max(0, rad - 1.2), hi, lo)
    K.ring(inner, max(0, rad - 1.2), C.black, 0.35, 0.4)
    K.ring(K.R(inner[1] + 1.6, inner[2] + 1.6, inner[3] - 3.2, inner[4] - 3.2), max(0, rad - 2.4), C.white, 0.1, 0.3)
  end

  -- ------- chips
  local function chipRow(value)
    for i = 1, #CHIP do if value >= CHIP[i][1] then return CHIP[i] end end
    return CHIP[#CHIP]
  end
  function Ck.chip(cx, cy, r, value, a)
    local row = chipRow(tonumber(value) or 0)
    local g = G()
    local X, Y, R = K.X(cx), K.Y(cy), r * K.sc
    K.themeHold(true)
    K.col(C.black, 0.35 * (a or 1))
    g.circle("fill", X, Y + max(1, R * 0.14), R)
    K.col(row[2], a)
    g.circle("fill", X, Y, R)
    -- (the edge's marks: six short dashes)
    K.col(row[3], (a or 1) * 0.9)
    if R >= 4 then
      for i = 0, 5 do
        local t = i * pi / 3
        g.circle("fill", X + cos(t) * R * 0.82, Y + sin(t) * R * 0.82, max(1, R * 0.13))
      end
    end
    g.setLineWidth(max(1, R * 0.1))
    g.circle("line", X, Y, R * 0.58)
    K.col(C.white, 0.18 * (a or 1))
    g.ellipse("fill", X, Y - R * 0.45, R * 0.6, R * 0.3)
    K.themeHold(false)
  end
  -- a stack for an amount: the biggest chips first, one on the other
  function Ck.chips(cx, foot, r, amount, most)
    most = most or 6
    local left, n = max(0, floor(tonumber(amount) or 0)), 0
    for i = 1, #CHIP do
      local v = CHIP[i][1]
      while v > 0 and left >= v and n < most do
        Ck.chip(cx, foot - r * 0.45 - n * r * 0.34, r, v)
        left, n = left - v, n + 1
      end
    end
    if n == 0 and amount and amount > 0 then Ck.chip(cx, foot - r * 0.45, r, 0) end
    return n
  end

  -- ------- cards
  function Ck.suit(suit, cx, cy, size, a)
    local g = G()
    local X, Y, S = K.X(cx), K.Y(cy), size * K.sc
    K.themeHold(true)
    K.col((suit == 2 or suit == 3) and C.cardRed or C.cardInk, a)
    if suit == 3 then
      g.polygon("fill", X, Y - S * 0.5, X + S * 0.36, Y, X, Y + S * 0.5, X - S * 0.36, Y)
    elseif suit == 2 then
      g.circle("fill", X - S * 0.2, Y - S * 0.16, S * 0.24)
      g.circle("fill", X + S * 0.2, Y - S * 0.16, S * 0.24)
      g.polygon("fill", X - S * 0.43, Y - S * 0.06, X + S * 0.43, Y - S * 0.06, X, Y + S * 0.48)
    elseif suit == 1 then
      g.circle("fill", X - S * 0.2, Y + S * 0.08, S * 0.24)
      g.circle("fill", X + S * 0.2, Y + S * 0.08, S * 0.24)
      g.polygon("fill", X - S * 0.43, Y - S * 0.02, X + S * 0.43, Y - S * 0.02, X, Y - S * 0.5)
      g.polygon("fill", X, Y + S * 0.1, X + S * 0.16, Y + S * 0.5, X - S * 0.16, Y + S * 0.5)
    else
      g.circle("fill", X, Y - S * 0.24, S * 0.23)
      g.circle("fill", X - S * 0.24, Y + S * 0.08, S * 0.23)
      g.circle("fill", X + S * 0.24, Y + S * 0.08, S * 0.23)
      g.polygon("fill", X, Y, X + S * 0.16, Y + S * 0.5, X - S * 0.16, Y + S * 0.5)
    end
    K.themeHold(false)
  end
  function Ck.rankText(card)
    local r = (card - 1) % 13 + 2
    return RANK[r] or numText(r)
  end
  function Ck.card(x, y, w, h, card, face, a)
    face = face == nil and 1 or face
    if not card or card <= 0 then face = 0 end
    -- (turning over: squeezed about its middle, the back until halfway)
    local k = abs(face * 2 - 1)
    local up = face >= 0.5
    local cw = max(0.6, w * k)
    local b = K.R(x + (w - cw) / 2, y, cw, h)
    local rad = min(w, h) * 0.12
    K.themeHold(true)
    K.col(C.black, 0.3 * (a or 1))
    K.box("fill", K.R(b[1] + 0.3, b[2] + 0.6, b[3], b[4]), rad)
    if up then
      K.col(C.cardFace, a)
      K.box("fill", b, rad)
      K.ring(b, rad, C.cardEdge, (a or 1) * 0.9, 0.25)
      if k > 0.55 then
        local suit = floor((card - 1) / 13) + 1
        local ink = (suit == 2 or suit == 3) and C.cardRed or C.cardInk
        local fs = min(h * 0.34, w * 0.5)
        K.bold(Ck.rankText(card), b[1] + w * 0.08 * k, b[2] + h * 0.05, fs, ink, nil, nil, a)
        Ck.suit(suit, b[1] + b[3] - min(w, h) * 0.24 * k, b[2] + h * 0.2, min(w, h) * 0.3, a)
        Ck.suit(suit, b[1] + b[3] / 2, b[2] + h * 0.64, min(w * 0.62, h * 0.44), a)
      end
    else
      K.grad(b, rad, C.cardBackHi, C.cardBackLo, a)
      K.ring(b, rad, C.white, (a or 1) * 0.85, 0.5)
      if k > 0.55 then
        local in1 = K.R(b[1] + w * 0.14, b[2] + h * 0.1, b[3] - w * 0.28, b[4] - h * 0.2)
        K.ring(in1, rad * 0.6, C.gold, (a or 1) * 0.8, 0.3)
        local fs = min(h * 0.4, w * 0.6)
        K.bold("R", b[1], b[2] + (h - fs) / 2 - fs * 0.08, fs, C.gold, "center", b[3], a)
      end
    end
    K.themeHold(false)
  end

  -- ------- money (R-Chips, and the Pokédollars at the Cage), the stake, buttons
  local digitsText = K.textCache(function(n)
    local s = tostring(floor(n))
    repeat
      local k
      s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
    until k == 0
    return s
  end)
  Ck.digits = digitsText
  -- (the mark: a disc as high as the words' capitals, a ring of white inlay, its middle a dot)
  function Ck.chipMark(x, y, size, a)
    local g = G()
    local r = size * 0.4
    local cx, cy = x + r, y + size * 0.6
    local X, Y, R = K.X(cx), K.Y(cy), r * K.sc
    K.themeHold(true)
    K.col(MARK, a)
    g.circle("fill", X, Y, R)
    K.col(MARK_IN, (a or 1) * 0.95)
    g.setLineWidth(max(1, R * 0.18))
    g.circle("line", X, Y, R * 0.62)
    g.circle("fill", X, Y, R * 0.22)
    K.themeHold(false)
    return r * 2
  end
  local function markW(size) return size * 0.8 + size * 0.28 end
  function Ck.moneyW(n, size)
    return markW(size) + K.width(digitsText(max(0, floor(tonumber(n) or 0))), size)
  end
  function Ck.money(n, x, y, size, c, align)
    n = max(0, floor(tonumber(n) or 0))
    local digits = digitsText(n)
    local w = markW(size) + K.width(digits, size)
    local dx = align == "right" and x - w or (align == "center" and x - w / 2 or x)
    Ck.chipMark(dx, y, size, c and c[4])
    K.text(digits, dx + markW(size), y, size, c or C.text)
    return w
  end
  function Ck.cashW(n, size)
    if not env.amount then return 0 end
    local ok, w = pcall(env.amount, n, 0, 0, size, C.text, true)
    return ok and tonumber(w) or 0
  end
  function Ck.cash(n, x, y, size, c, align)
    if not env.amount then return 0 end
    local w = Ck.cashW(n, size)
    local dx = align == "right" and x - w or (align == "center" and x - w / 2 or x)
    pcall(env.amount, n, dx, y, size, c or C.text)
    return w
  end
  function Ck.outlined(s, x, y, size, c, w, a)
    for i = 0, 3 do
      local ox, oy = (i % 2 == 0 and -0.5 or 0.5), (i < 2 and -0.5 or 0.5)
      K.bold(s, x + ox, y + oy, size, C.black, "center", w, (a or 1) * 0.8)
    end
    K.bold(s, x, y, size, c, "center", w, a)
  end
  function Ck.button(b, label, style, focused, arg, off)
    local rad = min(b[4] * 0.38, 3.2)
    local top, foot, ink = C.greyTop, C.greyDark, C.white
    if style == "gold" then top, foot, ink = C.goldTop, C.goldDark, C.cardInk
    elseif style == "red" then top, foot = C.redTop, C.redDeep
    elseif style == "green" then top, foot = C.greenTop, C.greenDark end
    local a = off and 0.38 or 1
    if K.key(b, label, style == "gold" and C.goldDark or style == "red" and C.redTop or style == "green" and C.greenDark or nil,
        not off, false, min((K.tall() and b[4] >= 12) and 5.8 or 5, b[4] * 0.56)) then
      if focused then Ck.focus(b, rad) end
      if arg and not off then K.addHit(b, "win", arg) end
      return
    end
    K.themeHold(true)
    if style == "glass" then
      Ck.pane(b, rad, focused and 0.24 or 0.12, 0.4)
      ink = C.text
    else
      K.col(C.black, 0.35 * a)
      K.box("fill", K.R(b[1], b[2] + 0.7, b[3], b[4]), rad)
      K.grad(b, rad, top, foot, a)
      Ck.glaze(b, rad)
    end
    if focused and not off then K.shine(b) end
    -- (a phone's tall one: its word a step bigger)
    local fs = K.fit(label, min((K.tall() and b[4] >= 12) and 5.8 or 5, b[4] * 0.56), b[3] - 3)
    K.bold(label, b[1], b[2] + (b[4] - fs) / 2 - fs * 0.1, fs, ink, "center", b[3], a)
    K.themeHold(false)
    if focused then Ck.focus(b, rad) end
    if arg and not off then K.addHit(b, "win", arg) end
  end
  function Ck.stepper(b, n, focused, argDown, argUp, label)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    Ck.well(b, 2.4)
    if focused then Ck.focus(b, 2.4) end
    local tall = K.tall()
    local aw = min(tall and 11 or 9, w * 0.22)
    local cs = min(tall and 3.2 or 2.2, h * 0.24)
    K.chevron(x + aw / 2, y + h / 2, cs, C.gold, -1)
    K.chevron(x + w - aw / 2, y + h / 2, cs, C.gold, 1)
    local fs = min(5.2, h * 0.6)
    local mw = Ck.moneyW(n, fs)
    if mw > w - aw * 2 then fs = fs * (w - aw * 2) / mw end
    if label then
      K.text(label, x, y - 4.4, 3.2, C.soft, "center", w)
    end
    Ck.money(n, x + w / 2, y + (h - fs) / 2 - fs * 0.08, fs, C.gold, "center")
    if argDown then K.addHit(K.R(x, y - 1, w / 2, h + 2), "win", argDown) end
    if argUp then K.addHit(K.R(x + w / 2, y - 1, w / 2, h + 2), "win", argUp) end
  end

  -- ------- coins: a fixed pool
  local P = {}
  for i = 1, PARTICLES do P[i] = { live = false, x = 0, y = 0, vx = 0, vy = 0, t0 = 0, life = 1, spin = 0 } end
  local lastT
  function Ck.burst(x, y, n)
    local made = 0
    for i = 1, PARTICLES do
      local p = P[i]
      if not p.live then
        p.live, p.x, p.y = true, x, y
        local t = (i * 0.618 + made * 0.37) % 1 * 2 * pi
        local v = 40 + (i * 7 % 50)
        p.vx, p.vy, p.t0, p.life, p.spin = cos(t) * v * 0.7, -abs(sin(t)) * v - 30, K.t or 0, 1.1 + (i % 5) * 0.14, i % 7
        made = made + 1
        if made >= n then break end
      end
    end
  end
  function Ck.particles(clock, body)
    local dt = lastT and max(0, min(0.05, clock - lastT)) or 0
    lastT = clock
    local g = G()
    K.themeHold(true)
    for i = 1, PARTICLES do
      local p = P[i]
      if p.live then
        local age = clock - p.t0
        if age > p.life or age < 0 or p.y > body[2] + body[4] + 6 then
          p.live = false
        else
          p.vy = p.vy + 150 * dt
          p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
          local a = min(1, (p.life - age) * 3)
          local wob = abs(cos(clock * 9 + p.spin))
          K.col(C.coinEdge, a)
          g.ellipse("fill", K.X(p.x), K.Y(p.y), max(1, 1.9 * wob * K.sc), 1.9 * K.sc)
          K.col(C.coin, a)
          g.ellipse("fill", K.X(p.x), K.Y(p.y), max(1, 1.4 * wob * K.sc), 1.4 * K.sc)
        end
      end
    end
    K.themeHold(false)
  end

  -- ------- the round's result, across the body
  function Ck.result(body, clock, since, word, amount, tone)
    if not since or since < 0 or since > RESULT_T then return false end
    local x, y, w, h = body[1], body[2], body[3], body[4]
    local e = K.outBack(min(1, since / 0.3))
    local out = since > RESULT_T - 0.3 and (RESULT_T - since) / 0.3 or 1
    local a = min(1, since / 0.12) * out
    local bh = (amount and amount > 0) and 20 or 13
    local by = y + (h - bh) / 2
    local c = tone == "win" and C.gold or (tone == "push" and C.blue or C.soft)
    K.themeHold(true)
    if K.retro() then
      K.col(C.black, 0.55 * a)
      K.box("fill", K.R(x, by - 1, w, bh + 2), 0)
      K.col(c, 0.9 * a)
      K.box("fill", K.R(x, by - 1, w, 0.6), 0)
      K.box("fill", K.R(x, by + bh + 0.4, w, 0.6), 0)
    else
      -- (a slanted band sliding in from the left, edged in the result's colour, two stripes past each end)
      local lean = (bh + 2) * 0.4
      local slide = (1 - K.outCubic(min(1, since / 0.25))) * w * 0.3
      local bx, bw = x + 5 - slide, w - 10
      K.col(c, 0.9 * a)
      K.slant(K.R(bx - lean / 2 - 0.8, by - 1.8, bw + lean + 1.6, bh + 3.6), lean)
      K.col(C.bg, 0.84 * a)
      K.slant(K.R(bx - lean / 2, by - 1, bw + lean, bh + 2), lean)
      K.col(c, 0.5 * a)
      K.slant(K.R(bx + bw + lean / 2 + 1.6, by - 1.8, 1.8 + lean, bh + 3.6), lean)
      K.slant(K.R(bx - lean / 2 - 3.4 - lean, by - 1.8, 1.8 + lean, bh + 3.6), lean)
      K.col(c, 0.24 * a)
      K.slant(K.R(bx + bw + lean / 2 + 4.6, by - 1.8, 1.2 + lean, bh + 3.6), lean)
      K.slant(K.R(bx - lean / 2 - 5.8 - lean, by - 1.8, 1.2 + lean, bh + 3.6), lean)
      K.slash(K.R(bx, by - 1, bw, bh + 2), 0.1 * a, 0.06)
    end
    if tone == "win" then Ck.glow(x + w / 2, by + bh / 2, w * 0.45, bh * 1.4, C.gold, 0.3 * a) end
    local fs = K.fit(word, 7.6 * (0.7 + 0.3 * e), w - 12)
    Ck.outlined(word, x, by + ((amount and amount > 0) and 1.6 or (bh - fs) / 2 - 1), fs, c, w, a)
    if amount and amount > 0 then
      -- (counted up in twenty steps: twenty amounts made into text a win, not one a frame)
      local shown = floor(amount * floor(K.outCubic(min(1, since / 0.9)) * 20 + 0.5) / 20 + 0.5)
      Ck.money(shown, x + w / 2, by + 11, 6.6, C.white, "center")
    end
    K.themeHold(false)
    return true
  end

  -- ------- the glass themes' look: plates, a sign, tabs, the chosen pane's light
  function Ck.accent(look)
    local t = look and look.tint
    if t then K.accent(K.accentOf(t[1], t[2], t[3])) end
  end
  function Ck.plate(b, top, deep, lean, a)
    lean = lean or b[4] * 0.36
    local lk = K.look()
    if lk and lk.box(K.R(b[1] + lean / 2, b[2], b[3] - lean, b[4]), 1.4, top, deep, deep, 0, 1, lean / b[4], a or 1) then return end
    K.themeHold(true)
    K.col(C.black, 0.3 * (a or 1))
    K.slant(K.R(b[1] + 0.4, b[2] + 0.6, b[3], b[4]), lean)
    K.col(deep, a)
    K.slant(b, lean)
    K.col(top, 0.85 * (a or 1))
    K.slant(K.R(b[1] + lean / 2, b[2], b[3] - lean / 2, b[4] / 2), lean / 2)
    K.themeHold(false)
  end
  function Ck.labelW(text, h, size) return K.width(text, size or h * 0.6) + 5 + h * 0.36 end
  function Ck.label(text, x, y, h, top, deep, size, a)
    size = size or h * 0.6
    local lean = h * 0.36
    local w = K.width(text, size) + 5 + lean
    Ck.plate(K.R(x, y, w, h), top, deep, lean, a)
    K.themeHold(true)
    K.bold(text, x + lean * 0.5 + 2.5, y + (h - size * 1.2) / 2, size, C.white, nil, nil, a)
    K.themeHold(false)
    return w
  end
  function Ck.tabs(x, y, w, h, n, shown) return K.tabTrack(x, y, w, h, n, shown) end
  function Ck.chosen(b, rad, a)
    K.col(K.UI.accent, a or 0.3)
    K.box("fill", b, rad or 2.4)
    K.slash(b, 0.13, 0.08)
    K.shine(b)
  end
  -- the sign: a slanted plate in a gold rim, bulbs along both long edges (every third lit, stepping; racing
  -- when `fast`), the word in gold with a shine crossing it
  function Ck.sign(word, x, y, w, h, clock, look, fast, align)
    look = look or STAGE.lobby
    local size = K.fit(word, min(7, h * 0.8), w - 12)
    local tw = K.width(word, size)
    local ph = min(h, 8.6)
    local lean = ph * 0.34
    local pw = min(w - lean, tw + 9)
    local px = align == "center" and x + (w - pw) / 2 or x + lean / 2
    local py = y + (h - ph) / 2
    local cy = py + ph / 2
    local tx, ty = px + (pw - tw) / 2, cy - size * 0.62
    if K.retro() then
      K.bold(word, tx, ty, size, C.gold)
      return px + pw
    end
    Ck.glow(px + pw / 2, cy, pw * 0.6, ph * 1.5, look.plateTop, 0.4)
    K.themeHold(true)
    K.col(C.gold)
    K.slant(K.R(px - lean / 2, py, pw + lean, ph), lean)
    local ih = ph - 1.6
    local il = lean * ih / ph
    K.col(look.plate)
    K.slant(K.R(px + 0.9 - il / 2, py + 0.8, pw - 1.8 + il, ih), il)
    K.col(look.plateTop, 0.85)
    K.slant(K.R(px + 0.9, py + 0.8, pw - 1.8 + il / 2, ih / 2), il / 2)
    K.bold(word, tx, ty + 0.5, size, C.black, nil, nil, 0.45)
    K.bold(word, tx, ty, size, C.goldTop)
    -- (the shine)
    local g = G()
    local k = (clock % 4.5) / 1.1
    if k < 1 and g.getScissor and g.intersectScissor then
      local sx, sy, sw, sh = g.getScissor()
      g.intersectScissor(K.X(tx - 8 + (tw + 16) * k), K.Y(py + 1), 6 * K.sc, max(0, (ph - 2) * K.sc))
      K.bold(word, tx, ty, size, C.white)
      if sx then g.setScissor(sx, sy, sw, sh) else g.setScissor() end
    end
    -- (the bulbs)
    local n = max(4, floor(pw / 3.6))
    local step = floor(clock * (fast and 10 or 2.4))
    for i = 0, n do
      local t = i / n
      for row = 0, 1 do
        local bx = (row == 0 and px + lean / 2 or px - lean / 2) + pw * t
        local by = row == 0 and py + 0.45 or py + ph - 0.45
        if (i + (row == 0 and -step or step)) % 3 == 0 then
          Ck.glow(bx, by, 2.2, 2.2, C.goldTop, 0.7)
          K.col(C.cardFace)
          g.circle("fill", K.X(bx), K.Y(by), 0.62 * K.sc)
        else
          K.col(C.goldDark)
          g.circle("fill", K.X(bx), K.Y(by), 0.5 * K.sc)
        end
      end
    end
    K.themeHold(false)
    return px + pw + lean / 2
  end

  -- ------- the sprites
  local art = env.pmd
  local function frameOf(a, t, once)
    local d, n = a.d, a.n
    local total = a.total
    if not total then
      total = 0
      for i = 1, n do total = total + d[i] end
      a.total = total
    end
    local f = t * 60
    if once then
      if f >= total then return n end
    else
      f = f % total
    end
    if f < 0 then f = 0 end
    for i = 1, n do
      f = f - d[i]
      if f < 0 then return i end
    end
    return n
  end
  function Ck.snap(px)
    local s = floor(px * K.sc + 0.5)
    return max(1, s) / K.sc
  end
  local function drawSprite(key, anim, t, cx, foot, px, flip, a, once)
    local e = art and art(key)
    if not e then return false end
    local rec = e.rec
    local an = rec.anims[anim] or rec.anims.Idle
    local q = e.quads[rec.anims[anim] and anim or "Idle"]
    if not an or not q then return false end
    local i = frameOf(an, t, once)
    local s = max(1, floor(px * K.sc + 0.5))
    local X = floor(K.X(cx) + 0.5)
    local Y = floor(K.Y(foot) + 0.5) + (an.oy - rec.gy) * s
    local g = G()
    K.themeHold(true)
    K.col(C.white, a)
    if flip then g.draw(e.image, q[i], X - (an.ox - rec.gx) * s, Y, 0, -s, s)
    else g.draw(e.image, q[i], X + (an.ox - rec.gx) * s, Y, 0, s, s) end
    K.themeHold(false)
    return true
  end
  function Ck.sprite(key, anim, t, cx, foot, px, flip, a) return drawSprite(key, anim, t, cx, foot, px, flip, a, false) end
  function Ck.spriteOnce(key, anim, t, cx, foot, px, flip, a) return drawSprite(key, anim, t, cx, foot, px, flip, a, true) end
  local function animOf(key, anim)
    local rec = env.pmdData and env.pmdData[key]
    return rec and rec.anims[anim], rec
  end
  function Ck.has(key, anim) return animOf(key, anim or "Idle") ~= nil end
  function Ck.animLen(key, anim)
    local a = animOf(key, anim)
    if not a then return 0.5 end
    if not a.total then frameOf(a, 0, true) end
    return a.total / 60
  end
  function Ck.hitAt(key, anim)
    local a = animOf(key, anim or "Attack")
    if not a then return 0.2 end
    local f = 0
    for i = 1, min(a.n, a.hit or floor(a.n / 2)) do f = f + a.d[i] end
    return f / 60
  end
  function Ck.spriteH(key)
    local a, rec = animOf(key, "Idle")
    if not a then return 32 end
    return max(8, rec.gy - a.oy)
  end
  function Ck.shadow(key, cx, foot, px, a)
    local _, rec = animOf(key, "Idle")
    local r = (rec and (6 + (rec.shadow or 1) * 3) or 8) * px
    K.col(C.black, 0.35 * (a or 1))
    G().ellipse("fill", K.X(cx), K.Y(foot), r * K.sc, r * 0.36 * K.sc)
  end

  return Ck
end
