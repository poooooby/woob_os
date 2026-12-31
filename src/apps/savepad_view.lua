-- The touch save screen's page (its state: src/savepad.lua), on the START menu's sheet (src/apps/startpad_view.lua's
-- P.draw gives it the room): a card with who's playing, their party and what they've done; what's asked or how it
-- went; the answers at the foot, where SAVE and CLOSE were.
--
--   page(m, x0, w, top, foot, ink, t) = view(K, env, { V, words, P })
-- m.page: kind "ask" | "over" | "saving" | "saved" | "failed" ; since (when it became that) ; name ; stats[i]
--   { label, value }, nStats ; auto (it goes on by itself: no button) ; say ; yes, over, no, ok (words)

local min, max, pi = math.min, math.max, math.pi
local BLUE, GREY, RED, GREEN, ORANGE = { 30, 116, 255 }, { 88, 100, 128 }, { 244, 44, 54 }, { 20, 186, 92 }, { 255, 112, 30 }
local WHITE = { 255, 255, 255 }
local M, GAP = 8, 5

return function(K, env, deps)
  local V, Wd, P = deps.V, deps.words, deps.P

  local stats
  local function statLabel(i) return stats[i].label end
  local function card(m, x, y, w, h, ink)
    local p = m.page
    if K.retro() then K.panel(K.R(x, y, w, h), "sunk") else K.glass(K.R(x, y, w, h), 8, 0.42) end
    -- the name across its head, the party under it, the numbers at its foot
    Wd.draw(p.name, x + 7, y + h * 0.15, min(11, h * 0.17), nil, nil, nil, w - 14, false, 1, ink)
    local n = m.mons and min(6, #m.mons) or 0
    local iw = (w - 10) / 6
    local s = min(iw * 1.04, h * 0.36)
    for i = 1, n do
      if env.monIconOf then
        local b = m.bars[i]
        env.monIconOf(m.mons[i], x + 5 + (i - 0.5) * iw - s / 2, y + h * 0.25, s, b.k > 0 and m.step or 0, b.k > 0 and 1 or 0.5)
      end
    end
    K.rescissor()
    for i = 1, n do
      if m.bars[i].st then P.tag(m.bars[i], x + 5 + (i - 0.5) * iw, y + h * 0.632, iw - 6, min(6.4, h * 0.1), 1) end
    end
    K.col(K.UI.label, 0.16)
    K.box("fill", K.R(x + 7, y + h * 0.655, w - 14, 0.7), 0)
    local cw = (w - 8) / p.nStats
    stats = p.stats
    local size = Wd.fit(min(5.6, h * 0.09), cw - 6, statLabel, p.nStats)
    for i = 1, p.nStats do
      local st, cx = p.stats[i], x + 4 + (i - 1) * cw
      Wd.draw(st.label, cx, y + h * 0.735, size, nil, "center", cw, cw - 6, false, 0.72, ink)
      Wd.draw(st.value, cx, y + h * 0.875, min(10, h * 0.15), nil, "center", cw, cw - 6, false, 1, ink)
    end
  end

  -- (how it went: a tick or a cross in a disc, popping in ; the write: a Poké Ball turning)
  local function mark(p, cx, cy, r, ink, t)
    if p.kind == "saving" then
      -- (the words' own colour, whatever the theme makes of white)
      K.themeHold(true)
      K.ballMark(cx, cy, r, (t * 5) % (pi * 2), ink, 1)
      K.themeHold(false)
      return
    end
    local G, sc = love.graphics, K.sc
    local k = min(1, (t - p.since) / 0.26)
    k = K.retro() and 1 or K.outBack and K.outBack(k) or k
    r = r * max(0.01, k)
    K.themeHold(true)
    K.col(p.kind == "saved" and GREEN or RED, 1)
    K.box("fill", K.R(cx - r, cy - r, r * 2, r * 2), r)
    K.col(WHITE, 1)
    K.themeHold(false)
    G.setLineWidth(max(1, r * 0.26 * sc))
    local x, y, q = K.X(cx), K.Y(cy), r * sc
    if p.kind == "saved" then
      G.line(x - q * 0.44, y + q * 0.02, x - q * 0.12, y + q * 0.34, x + q * 0.46, y - q * 0.32)
    else
      G.line(x - q * 0.34, y - q * 0.34, x + q * 0.34, y + q * 0.34)
      G.line(x - q * 0.34, y + q * 0.34, x + q * 0.34, y - q * 0.34)
    end
    G.setLineWidth(1)
  end

  return function(m, x0, w, top, foot, ink, t)
    local p = m.page
    local x, iw = x0 + M, w - M * 2
    -- (a tall panel: the page kept together, at its middle)
    local room = foot - top
    local h = min(room, 160)
    top = top + (room - h) * 0.5
    foot = top + h
    local bh = min(32, h * 0.26)
    local ch = h * 0.52
    card(m, x, top, iw, ch, ink)
    local by = foot - bh
    local my = (top + ch + by) / 2
    if p.kind == "ask" or p.kind == "over" then
      Wd.draw(p.say, x, my, 9.5, nil, "center", iw, iw - 4, false, 1, ink)
      local nw = iw * 0.36
      local yw = iw - nw - GAP
      local c, yes = BLUE, p.yes
      if p.kind == "over" then c, yes = ORANGE, p.over end
      V.flat()
      V.button(m, P.SAVE, x, by, yw, bh, 9, c, "glyph", "database", bh * 0.7, 0.88, 0.5, 0.5)
      V.word(yes, x, by + bh / 2, 15, c, "center", yw * 0.78, yw * 0.70, true)
      V.flat()
      V.button(m, P.CLOSE, x + yw + GAP, by, nw, bh, 9, GREY)
      V.word(p.no, x + yw + GAP, by + bh / 2, 10, GREY, "center", nw, nw - 7)
      return
    end
    local r = min(10, (by - top - ch) * 0.42)
    if p.kind == "saving" or p.auto then
      -- (nothing to press: the mark over its words, in the answers' room too)
      local cy = (top + ch + foot) / 2
      mark(p, x + iw / 2, cy - r * 0.7, r * 1.25, ink, t)
      Wd.draw(p.say, x, cy + r * 1.35, 9.5, nil, "center", iw, iw - 4, false, 1, ink)
      return
    end
    local tw = min(Wd.width(p.say, 10), iw - r * 2 - 10)
    local lx = x + (iw - tw - r * 2 - 5) / 2
    mark(p, lx + r, my, r, ink, t)
    Wd.draw(p.say, lx + r * 2 + 5, my, 10, nil, nil, nil, tw + 1, false, 1, ink)
    local c = p.kind == "saved" and GREEN or GREY
    V.flat()
    V.button(m, P.SAVE, x, by, iw, bh, 9, c)
    V.word(p.ok, x, by + bh / 2, 15, c, "center", iw, iw - 10, true)
  end
end
