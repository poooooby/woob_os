-- The START menu's drawing (its state and the game's side of it: src/startpad.lua), in the touch battle panel's look
-- (src/apps/battlepad_view.lua's buttons, lettering and ground): POKéMON across the top with the party on it, the rest
-- of the game's rows as keys under it, three across, SAVE and CLOSE at the foot. On an upright screen a sheet over
-- the foot of the field, under the thumbs; on a wide one a panel down its right side. On a second screen of the
-- player's (src/ds/lower.lua) the whole of it: four across, no edge, nothing under it.
--
--   P = view(K, env, deps)   deps: V (an instance of battlepad_view's) ; words (Wd)
--   P.layout(ww, wh, safe, full) -> lay   { side, full, x, y, w, h (the keys' room, window units), gx, gy, gw, gh (the
--     ground's) } ; P.COLS: the keys across, as it was laid out
--   P.draw(G, vp, lay, m, t) ; P.hitAt(x, y) -> id | nil ; P.inside(x, y) ; P.at(id) ; P.slotAt(x, y) -> the place in
--     the order nearest a point ; P.unit(x, y) -> its units ; P.flush() ; P.ground(G, vp, m, t, page) -> w, h ; P.ink()
--
-- m: scene "menu" | "quit" | "save" (P.page(m, x0, w, top, foot, ink, t): src/apps/savepad_view.lua) ; slide 0..1 (how far in it is) ; sel, focus, pressId, pressK, enter, sweep, c1, c2 (as the
--   battle's) ; place, money, note (words; note: the Safari's or the Pyramid's own, in the money's place) ; party (a key
--   or nil: { label }), mons, bars[i] { k, egg, st, word } ; tiles[i] { label, color, glyph, other, cx, cy (kept here) }, nTiles ;
--   top (the first row shown, eased) ; held (the tile picked up), hx, hy (the finger, units; nil: by buttons) ;
--   save, close, ask, yes, no (words; save nil: none) ; on a second screen: check (close is the A button: TALK, CHECK),
--   dim ("keys": all but close ; "all")
-- Ids: PARTY, SAVE, CLOSE, YES, NO ; LESS, MORE (rows above, below: the arrow keys, there only when there are some) ;
-- TILE + i

local floor, max, min, ceil, abs, sin = math.floor, math.max, math.min, math.ceil, math.abs, math.sin
local WHITE = { 255, 255, 255 }
local GREEN, BLUE, GREY, RED = { 20, 186, 92 }, { 30, 116, 255 }, { 88, 100, 128 }, { 244, 44, 54 }
local ROSE = { 232, 66, 116 }
local PARTY, SAVE, CLOSE, YES, NO, LESS, MORE, TILE = 1, 2, 3, 4, 5, 6, 7, 100
local M, GAP = 8, 5
local SHEET, WHOLE = { cols = 3, rows = 3, foot = 19 }, { cols = 4, rows = 2, foot = 23 }   -- (keys across, rows at most)
local PEEK = 0.36   -- (more rows than fit: how much of the next one shows)
local RIM = 5       -- (the drawer's edge, over the field)
local PAGE = { portraitAspect = 99, portraitWidth = 180, portraitHeight = 156, height = 100, minWidth = 180, maxWidth = 180 }
-- (a second screen's: 4:3)
local LOWER = { portraitAspect = 0, portraitWidth = 200, portraitHeight = 150, height = 150, minWidth = 200, maxWidth = 200 }
local CONTENT = 208
local DARK, DUSK = { 4, 44, 26 }, { 34, 32, 52 }
-- (a condition's colour: poisoned, paralysed, asleep, frozen, burned ; white words read on each)
local COND = { { 160, 64, 170 }, { 196, 144, 0 }, { 100, 108, 150 }, { 40, 144, 204 }, { 226, 86, 30 } }
local HP = { { 176, 255, 96 }, { 255, 214, 40 }, { 255, 96, 84 } }

-- HeartGold's and SoulSilver's: every key's colour calmed, with some of the theme's own in it (warm gold, cool silver), and
-- the page behind them, two colours
local CALM = {
  heartGold = { tint = { 176, 122, 70 }, sat = 0.74, page = { { 206, 168, 104 }, { 168, 118, 84 } } },
  soulSilver = { tint = { 84, 108, 156 }, sat = 0.66, page = { { 92, 116, 158 }, { 66, 104, 132 } } },
}
local function calm(c, by)
  local out = {}
  for i = 1, 3 do out[i] = c[i] * 0.7 + by.tint[i] * 0.3 end
  local grey = out[1] * 0.3 + out[2] * 0.59 + out[3] * 0.11
  local k = 1 + (106 / max(1, grey) - 1) * 0.5
  for i = 1, 3 do out[i] = floor(max(0, min(255, (grey + (out[i] - grey) * by.sat) * k)) + 0.5) end
  return out
end

return function(K, env, deps)
  local V, Wd = deps.V, deps.words
  -- (each colour once for each theme)
  local calmed = { heartGold = setmetatable({}, { __mode = "k" }), soulSilver = setmetatable({}, { __mode = "k" }) }
  function V.tone(c)
    local name = K.themeName()
    local of = calmed[name]
    if not of or c == nil then return c end
    local got = of[c]
    if not got then got = calm(c, CALM[name]) of[c] = got end
    return got
  end
  local page = {}
  local P = { PARTY = PARTY, SAVE = SAVE, CLOSE = CLOSE, YES = YES, NO = NO, LESS = LESS, MORE = MORE, TILE = TILE, COLS = SHEET.cols }
  local shape = SHEET
  local g = { x = 0, y = 0, w = 1, h = 1, tw = 1, th = 1, rows = 1 }   -- (the tiles' room, for slotAt)

  local lay = {}
  function P.layout(ww, wh, sx, sy, sw, sh, full)
    shape = full and WHOLE or SHEET
    P.COLS = shape.cols
    lay.full = full == true
    if full then
      lay.side, lay.x, lay.y, lay.w, lay.h = false, 0, 0, ww, wh
      lay.gx, lay.gy, lay.gw, lay.gh = 0, 0, ww, wh
      return lay
    end
    local side = ww > wh * 0.95
    lay.side = side
    if side then
      -- (as wide as the keys want, never half the screen's field gone)
      local w = min(sw * 0.44, sh * 0.98)
      lay.x, lay.y, lay.w, lay.h = sx + sw - w, sy, w, sh
      lay.gx, lay.gy, lay.gw, lay.gh = lay.x, 0, ww - lay.x, wh
    else
      local foot = sy + sh
      local h = min(wh * 0.47, sh * 0.6)
      lay.x, lay.y, lay.w, lay.h = sx, foot - h, sw, h
      lay.gx, lay.gy, lay.gw, lay.gh = 0, foot - h, ww, wh - (foot - h)
    end
    return lay
  end

  -- the field under it: dimmed a little, darker towards the menu's edge
  local function shade(G, vp, side, gx, gy, k)
    G.setColor(0, 0, 0, 0.16 * k)
    G.rectangle("fill", 0, 0, vp.width, vp.height)
    local n, reach = 20, (side and vp.width or vp.height) * 0.13
    for i = 1, n do
      G.setColor(0, 0, 0, 0.042 * k * (i / n))
      local d = reach * (1 - (i - 1) / n)
      if side then G.rectangle("fill", gx - d, 0, d, vp.height) else G.rectangle("fill", 0, gy - d, vp.width, d) end
    end
  end

  local function veil(G, vp)
    G.setColor(0, 0, 0, 0.46)
    G.rectangle("fill", 0, 0, vp.width, vp.height)
  end

  local cur
  local function tileLabel(i) return cur.tiles[i].label end

  -- a Pokémon's condition: its word on a tag in the condition's colour, its foot at `foot` (the save page's too)
  function P.tag(b, cx, foot, w, h, a)
    local c = b.word and COND[b.st]
    if not c then return end
    local size = h * 0.86
    local tw = K.boldWidth(b.word, size)
    if tw > w - 1.6 then size = size * (w - 1.6) / tw end
    local r = K.retro() and 0 or h * 0.3
    K.themeHold(true)
    K.col(WHITE, a)
    K.box("fill", K.R(cx - w / 2 - 0.5, foot - h - 0.5, w + 1, h + 1), r + 0.5)
    K.col(c, a)
    K.box("fill", K.R(cx - w / 2, foot - h, w, h), r)
    K.bold(b.word, cx - w / 2, foot - h / 2 - size * 0.6, size, WHITE, "center", w, a)
    K.themeHold(false)
  end

  local function party(m, x0, w, y, h)
    V.button(m, PARTY, x0 + M, y, w - M * 2, h, 8, GREEN, "ball", nil, h * 1.5, 0.86, 0.5, K.retro() and 0.18 or 0.13)
    V.word(m.party.label, x0 + M + 7, y + h * 0.24, h * 0.27, GREEN, nil, nil, w * 0.6, true)
    local drop, e = V.key()
    local n = m.mons and #m.mons or 0
    if n == 0 then return end
    local iw = (w - M * 2 - 10) / 6
    local s = min(iw * 1.02, h * 0.56)
    local foot = y + h - h * 0.13 + drop
    for i = 1, min(6, n) do
      local cx = x0 + M + 5 + (i - 0.5) * iw
      local b = m.bars[i]
      if env.monIconOf then
        env.monIconOf(m.mons[i], cx - s / 2, foot - s - h * 0.03, s, b.k > 0 and m.step or 0, e * (b.k > 0 and 1 or 0.5))
      end
      if not b.egg then
        local bw, bh = iw - 5, max(2.2, h * 0.07)
        K.themeHold(true)
        K.col(DARK, 0.9 * e)
        K.box("fill", K.R(cx - bw / 2 - 0.6, foot - 0.6, bw + 1.2, bh + 1.2), (bh + 1.2) / 2)
        if b.k > 0 then
          K.col(b.k > 0.5 and HP[1] or b.k > 0.2 and HP[2] or HP[3], e)
          K.box("fill", K.R(cx - bw / 2, foot, max(bh, bw * b.k), bh), bh / 2)
        end
        K.themeHold(false)
      end
      if b.st then P.tag(b, cx, foot - 1.6, iw - 6, min(6.4, h * 0.17), e) end
    end
    K.rescissor()
  end

  -- (one key: its picture over its word; another mod's without a look of its own on the placeholder's)
  local function tile(m, t, id, x, y, w, h, size, down)
    local c = t.color
    local s = min(h * 0.60, w * 0.46)
    V.button(m, id, x, y, w, h, 7, c, "glyph", t.glyph, s, 0.5, 0.36, 0.96, down, down)
    V.word(t.label, x, y + h * 0.80, size, c, "center", w, w - 4)
  end

  -- (rows past the edge: an arrow key over it, nudging that way)
  local AW, AH = 34, 11
  local function arrow(m, id, cx, y, t)
    local down = id == MORE and 1 or -1
    local x = cx - AW / 2
    V.button(m, id, x, y, AW, AH, 5, BLUE)
    local drop, e = V.key()
    local cy = y + AH / 2 + drop + down * (max(0, sin(t * 5)) * 1.3 - 0.4)
    K.themeHold(true)
    K.col(WHITE, e)
    if K.retro() then
      for i = -3, 3 do K.box("fill", K.R(cx + i * 1.4 - 0.7, cy + down * (1.9 - abs(i) * 1.3) - 1, 1.5, 2), 0) end
    else
      local G = love.graphics
      G.setLineWidth(max(1, 1.9 * K.sc))
      G.line(K.X(cx - 5), K.Y(cy - down * 1.7), K.X(cx), K.Y(cy + down * 1.9), K.X(cx + 5), K.Y(cy - down * 1.7))
    end
    K.themeHold(false)
  end

  -- the drawer's edge: a raised rim along the side it slides in from, over the field, a grip on its middle
  local function rim(l, gx, gy, gw, gh)
    local Lk = K.look and K.look()
    local P = Lk and Lk.PAPER[K.themeName()]
    local c = Lk and Lk.edge(Lk.frame3(P)) or K.UI.accent
    local x, y, w, h, bx, by, bw, bh
    if l.side then
      x, y, w, h = gx - RIM, gy - 6, RIM, gh + 12
      bx, bw, bh = gx - RIM - 4, RIM + 5, 40
      by = gy + (gh - bh) / 2
    else
      x, y, w, h = gx - 6, gy - RIM + 1, gw + 12, RIM
      by, bh, bw = gy - RIM - 2.5, RIM + 4.5, 44
      bx = gx + (gw - bw) / 2
    end
    K.themeHold(true)
    if not (Lk and Lk.box(K.R(x, y, w, h), 0, c, c, WHITE, 0.7, 0, 0, 1, 1.12, 0.84)) then
      K.col(c, 1)
      K.box("fill", K.R(x, y, w, h), 0)
    end
    if not (Lk and Lk.box(K.R(bx, by, bw, bh), 3.4, c, c, WHITE, 0.7, 0, 0, 1, 1.12, 0.84)) then
      K.col(c, 1)
      K.box("fill", K.R(bx, by, bw, bh), 3)
    end
    K.col(WHITE, 0.95)
    for i = -1, 1 do
      if l.side then K.box("fill", K.R(bx + 2.4, by + bh / 2 + i * 6 - 0.7, bw - 4.8, 1.4), 0.7)
      else K.box("fill", K.R(bx + bw / 2 + i * 6 - 0.7, by + 2.2, 1.4, bh - 4.4), 0.7) end
    end
    K.themeHold(false)
  end

  local function tiles(m, x0, w, y, h, dt, t)
    local COLS, MOST_ROWS = shape.cols, shape.rows
    local n = m.nTiles
    local all = ceil(n / COLS)
    local rows = max(1, min(MOST_ROWS, all))
    if all > rows then rows = rows + PEEK end
    local tw = (w - M * 2 - GAP * (COLS - 1)) / COLS
    local th = min((h - GAP * (all > rows and floor(rows) or rows - 1)) / rows, tw * 0.95)
    g.x, g.y, g.w, g.h, g.tw, g.th, g.rows, g.all, g.top = x0 + M, y, w - M * 2, h, tw, th, rows, all, m.top
    local size = Wd.fit(min(9, th * 0.27), tw - 5, tileLabel, n)
    local clip = all > rows
    -- (cut where the last one in sight is: no gap's worth of the next key under it)
    local room = clip and floor(rows) * (th + GAP) + PEEK * th or rows * (th + GAP)
    if clip then K.scissor(K.R(x0, y - 1, w, room + 1)) end
    local held
    for i = 1, n do
      local t = m.tiles[i]
      local tx = x0 + M + ((i - 1) % COLS) * (tw + GAP)
      local ty = y + floor((i - 1) / COLS) * (th + GAP)
      -- (gliding to its place as the others make room)
      if t.w0 ~= w or not t.cx then t.cx, t.cy, t.w0 = tx, ty, w end
      t.cx, t.cy = K.approach(t.cx, tx, dt, 20), K.approach(t.cy, ty, dt, 20)
      if m.held == t and m.hx then
        held = t
        if K.retro() then K.panel(K.R(tx, ty - m.top * (th + GAP), tw, th), "sunk")
        else K.glass(K.R(tx, ty - m.top * (th + GAP), tw, th), 7, 0.25) end
      else
        local yy = t.cy - m.top * (th + GAP)
        if yy > y - th and yy < y + room then
          -- (one half out of the room isn't pressed)
          local whole = yy > y - th * 0.4 and yy < y + room - th * 0.6
          tile(m, t, whole and TILE + i or nil, t.cx, yy, tw, th, size, m.held == t)
        end
      end
    end
    if clip then
      local over, under = m.top > 0.05, m.top < all - rows - 0.05
      K.themeHold(true)
      if over then K.grad(K.R(x0, y - 1, w, 7), 0, V.SEAM, V.CLEAR, 1) end
      if under then K.grad(K.R(x0, y + room - 9, w, 9), 0, V.CLEAR, V.SEAM, 1) end
      K.scissor()
      -- (how far down it is, in the margin)
      local bh = room * rows / all
      local pale = K.pale()
      K.col(pale and DUSK or WHITE, 0.2)
      K.box("fill", K.R(x0 + w - 4.6, y, 1.8, room), 0.9)
      K.col(pale and DUSK or WHITE, 0.75)
      K.box("fill", K.R(x0 + w - 4.6, y + (room - bh) * max(0, min(1, m.top / (all - rows))), 1.8, bh), 0.9)
      K.themeHold(false)
      if not m.held then
        if over then arrow(m, LESS, x0 + w / 2, y - 1.5, t) end
        if under then arrow(m, MORE, x0 + w / 2, y + room - AH + 2.5, t) end
      end
    end
    if held then
      local x, yy = m.hx - tw / 2, m.hy - th * 0.62
      K.themeHold(true)
      K.shadow(K.R(x, yy + 4, tw, th), 8, 3.4, 0.4)
      K.themeHold(false)
      tile(m, held, nil, x, yy, tw, th, size, false)
      -- (what it's over isn't pressed by it: its place stays where it was drawn)
      held.cx, held.cy = x, yy + m.top * (th + GAP)
    end
  end

  local VP = { width = 0, height = 0 }
  local AREA = { 0, 0, 1, 1 }
  local last = nil
  function P.draw(G, vp, l, m, t)
    cur = m
    local dt = last and max(0, min(0.1, t - last)) or 0
    last = t
    local full = l.full
    local off = full and 0 or 1 - (m.slide or 1)
    -- (its edge and grip off the screen with it)
    local past = (RIM + 5) * (P.sc or 4)
    local dx, dy = l.side and off * (l.gw + past) or 0, l.side and 0 or off * (l.gh + past)
    if not full then shade(G, vp, l.side, l.gx + dx, l.gy + dy, m.slide or 1) end
    VP.width, VP.height = vp.width, vp.height
    AREA[1], AREA[2], AREA[3], AREA[4] = l.x + dx, l.y + dy, l.w, l.h
    local pw, ph = V.begin(G, VP, AREA, m, t, full and LOWER or PAGE)
    local sc = K.sc
    local lip = full and 0 or RIM * sc
    V.setBounds(l.gx + dx - (l.side and lip or 0), l.gy + dy - (l.side and 0 or lip), l.gw + lip, l.gh + lip)
    -- (the ground: from the window's edge to its other, past the last safe row)
    local own = CALM[K.themeName()]
    page.c1, page.c2 = own and own.page[1] or m.c1, own and own.page[2] or m.c2
    V.ground(page, (l.gx + dx - K.ox) / sc, l.gw / sc, (l.gh + 2) / sc, ph, true, (l.gy + dy - K.oy) / sc)
    if not full then rim(l, (l.gx + dx - K.ox) / sc, (l.gy + dy - K.oy) / sc, l.gw / sc, l.gh / sc) end
    local w = min(pw, CONTENT)
    local x0 = (pw - w) / 2
    local retro = K.retro()
    local ink = P.ink()
    -- (Retro's head is a dark strip, its page a pale one)
    local pageInk = K.pale() and DUSK or ink
    -- the head: where you are, your money (or what the Safari Zone says)
    local hy = retro and 7 or 8.5
    V.plain()
    local right = m.note or m.money
    local rw = right and min(Wd.width(right, 6.2), w * 0.5) or 0
    if right then Wd.draw(right, x0 + M, hy, 6.2, nil, "right", w - M * 2, w * 0.5, false, 1, ink) end
    if m.place then Wd.draw(m.place, x0 + M + 1, hy, 6.2, nil, nil, nil, w - M * 2 - rw - 6, false, 0.8, ink) end
    local top, foot = 15, ph - (l.side and 9 or 8)
    if m.scene == "save" and P.page then
      P.page(m, x0, w, top, foot, pageInk, t)
      P.sc = sc
      return
    end
    if m.scene == "quit" then
      local h = foot - top
      Wd.draw(m.ask, x0 + M, top + h * 0.2, 10, nil, "center", w - M * 2, w - M * 2 - 8, false, 1, pageInk)
      local bw, bh = (w - M * 2 - 8) / 2, min(h * 0.42, 46)
      local y = top + h * 0.36
      V.button(m, YES, x0 + M, y, bw, bh, 9, RED, "ball", nil, bh * 1.1, 0.78, 0.64, 0.16)
      V.word(m.yes, x0 + M, y + bh / 2, 15, RED, "center", bw, bw - 8, true)
      V.button(m, NO, x0 + M + bw + 8, y, bw, bh, 9, BLUE, "ball", nil, bh * 1.1, 0.78, 0.64, 0.16)
      V.word(m.no, x0 + M + bw + 8, y + bh / 2, 15, BLUE, "center", bw, bw - 8, true)
      P.sc = sc
      return
    end
    local fh = shape.foot
    local ky = top
    if m.party then
      local kh = min(48, (foot - top - fh) * 0.36)
      party(m, x0, w, top, kh)
      ky = top + kh + GAP + 2
    end
    if m.nTiles > 0 then tiles(m, x0, w, ky, foot - fh - GAP - 2 - ky, dt, t) end
    local y = foot - fh
    local cw = m.save and (w - M * 2) * 0.34 or w - M * 2
    if m.save then
      local sw = w - M * 2 - cw - GAP
      V.flat()
      V.button(m, SAVE, x0 + M, y, sw, fh, 7, BLUE, "glyph", "database", fh * 0.72, 0.9, 0.5, 0.5)
      V.word(m.save, x0 + M, y + fh / 2, 11, BLUE, "center", sw, sw * 0.62)
    end
    -- (what can't be pressed now, darkened: a script's going on, or something of ours is up on the other screen)
    if m.dim == "keys" then veil(G, vp) end
    V.flat()
    local c = m.check and ROSE or GREY
    V.button(m, CLOSE, x0 + w - M - cw, y, cw, fh, 7, c)
    V.word(m.close, x0 + w - M - cw, y + fh / 2, 9, c, "center", cw, cw - 6)
    if m.dim == "all" then veil(G, vp) end
    P.sc = sc
  end

  -- (another page on the second screen, on the same ground, in units of its own)
  function P.ground(G, vp, m, t, units)
    VP.width, VP.height = vp.width, vp.height
    AREA[1], AREA[2], AREA[3], AREA[4] = 0, 0, vp.width, vp.height
    local pw, ph = V.begin(G, VP, AREA, m, t, units)
    V.setBounds(0, 0, vp.width, vp.height)
    local own = CALM[K.themeName()]
    page.c1, page.c2 = own and own.page[1] or m.c1, own and own.page[2] or m.c2
    V.ground(page, 0, pw, ph + 2 / K.sc, ph, true, 0)
    return pw, ph
  end
  -- (words at its head: Retro's is a dark strip)
  function P.ink() return K.pale() and not K.retro() and DUSK or WHITE end
  function P.unit(x, y) return (x - K.ox) / (P.sc or 1), (y - K.oy) / (P.sc or 1) end
  function P.slotAt(x, y, n)
    local COLS = shape.cols
    local c = max(0, min(COLS - 1, floor((x - g.x + GAP / 2) / (g.tw + GAP))))
    local r = max(0, min((g.all or 1) - 1, floor((y - g.y + GAP / 2) / (g.th + GAP) + (g.top or 0))))
    return max(1, min(n, r * COLS + c + 1))
  end
  -- (the tiles' rows that fit (and a part of one more, when there are more), all of them, one's height with its gap:
  -- the model scrolls by them)
  function P.grid() return g.rows, g.all or 1, g.th + GAP, g.y end
  P.inside, P.at = V.inside, V.at
  -- (the row peeking out is its arrow's)
  function P.hitAt(x, y)
    local id = V.hitAt(x, y)
    if id or not cur or cur.scene ~= "menu" or (g.all or 1) <= g.rows then return id end
    local ux, uy = P.unit(x, y)
    if ux < g.x or ux > g.x + g.w then return nil end
    local foot = g.y + floor(g.rows) * (g.th + GAP) + PEEK * g.th
    if uy > foot - PEEK * g.th and uy < foot then return V.at(MORE) and MORE or nil end
    if uy > g.y and uy < g.y + PEEK * g.th then return V.at(LESS) and LESS or nil end
  end
  function P.flush() V.flush() end
  return P
end
