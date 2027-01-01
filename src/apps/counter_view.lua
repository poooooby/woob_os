-- The dialogue boxes' lists (src/apps/dialogue_view.lua): a question with more answers than keys have room for, or with
-- prices, as rows on the message's own paper ; and when it's known what is sold (src/goods.lua) the Mart's counter: each
-- row with its picture, and what the chosen one does. Wide: its card beside the rows. Upright: a narrow panel at the
-- right, the field still in view beside it, what the chosen one does under its rows. Over its top edge what the player
-- has to spend, and a key to leave by.
--
--   Cv = counter(K, env, p)   p: V (the message's view), words (Wd), keys (the battle panel's view: its keys and hits),
--                             box, more, frame(key) (src/apps/dialogue_view.lua's own), PAPER, DARK, LIP, RAD
--   Cv.most(tall) -> rows shown at once
--   Cv.draw(m, f)   m: choices, sel, nChoices, tails[i] (a price) | nil, dear[i] (more than there is), goods | nil, leave
--                   (may it be left), scroll (rows over the top, a fraction while it moves), infos[purse] ; f: x, bw (the
--                   message's box), foot (the room's end over it), gy (the picture's top), room, tall, a, t
--   Cv.purse(k, x, y, w, h, size, a) -> its width ; Cv.PANEL, Cv.CLOSE, Cv.UP, Cv.DOWN (hits) ; Cv.pitch (a row, pixels)

local floor, max, min = math.floor, math.max, math.min
local WHITE, GREY = { 255, 255, 255 }, { 104, 114, 138 }

return function(K, env, p)
  local Cv = { PANEL = "panel", CLOSE = "close", UP = "up", DOWN = "down", pitch = 1 }
  local Wd, keys, box, more, frame = p.words, p.keys, p.box, p.more, p.frame
  local km = { sel = 0, focus = true, pressId = nil, pressK = 0, enter = 1 }
  local function ease(k) return 1 - (1 - min(1, max(0, k))) ^ 3 end
  local function paper()
    local P = p.PAPER[K.themeName()] or p.PAPER.light
    return P, K.pale() and p.DARK or WHITE
  end

  function Cv.most(tall) return tall and 5 or 7 end

  -- what it is on a plate of the frame's colour, how much on paper after it ; w nil: as wide as it needs
  function Cv.purse(k, x, y, w, h, size, a)
    local P, ink = paper()
    local c = frame()
    local lean = (K.retro() or K.shape() == "johto") and 0 or 0.34
    local cut = h * lean
    local named = k.label and k.label ~= ""
    local lw = named and Wd.width(k.label, size) + 13 + cut or 0
    local vw = Wd.width(k.value, size * 1.12) + 13 + cut
    if w and lw + vw > w then
      size = size * w / (lw + vw)
      lw, vw = named and Wd.width(k.label, size) + 13 + cut or 0, Wd.width(k.value, size * 1.12) + 13 + cut
    end
    local full = w or lw + max(vw, 30)
    if named then
      box(x + lw - cut * 1.6 - 2, y, full - lw + cut * 1.6 + 2, h, 3, P[1], P[2], c, 1.5, lean, nil, a)
      box(x, y, lw, h, 3, c, c, c, 0, lean, nil, a)
      Wd.draw(k.label, x, y + h / 2, size, c, "center", lw, lw - 8, false, a)
    else
      box(x, y, full, h, 3, P[1], P[2], c, 1.5, lean, nil, a)
    end
    Wd.draw(k.value, x + lw, y + h / 2, size * 1.12, nil, "right", full - lw - 7 - cut * 0.3, nil, false, a, ink)
    return full
  end

  local function picture(g, x, y, s, a)
    if g.item then if env.itemIcon then env.itemIcon(g.item, x, y, s, a) end
    elseif g.species then if env.monIcon then env.monIcon(g.species, x - s * 0.1, y - s * 0.16, s * 1.2, nil, nil, nil, nil, a) end
    elseif g.decor and env.decorate then
      local img = env.decorate.picture(g.decor)
      if img then
        local iw, ih = img:getDimensions()
        local k = s * K.sc / max(iw, ih, 1)
        K.col(WHITE, a)
        love.graphics.draw(img, K.X(x + s / 2) - iw * k / 2, K.Y(y + s / 2) - ih * k / 2, 0, k, k)
      end
    end
  end

  -- the rows, `n` of them from y on, each `rh` tall: m.scroll of them over the top ; the chosen one a key
  local function rows(m, x, y, w, n, rh, size, a, out)
    local _, ink = paper()
    local goods, scroll = m.goods, m.scroll or 0
    local first = floor(scroll + 0.001)
    local off = (scroll - first) * rh
    local px = 8 + (goods and rh * 0.98 or 0)
    Cv.pitch = rh * K.sc
    local moving = off > 0.01
    if moving then K.clip(K.R(x - out - 1, y - 0.6, w + out * 2 + 2, n * rh + 0.9)) end
    for pass = 1, 2 do
      for i = 1, moving and n + 1 or n do
        local id, ry = first + i, y + (i - 1) * rh - off
        if id <= m.nChoices then
          local on = id == m.sel
          if pass == 1 then
            if on then
              K.themeHold(true)
              keys.button(km, id, x - out, ry - 0.3, w + out * 2, rh - 0.6, min(4.2, rh * 0.36), frame(true))
              K.themeHold(false)
            elseif id + 1 ~= m.sel and id < m.nChoices and i < n then
              K.hairline(x + px, ry + rh - 0.5, w - px - 8)
            end
            -- (only what shows is touched)
            local top, foot = max(ry, y), min(ry + rh, y + n * rh)
            if foot - top > rh * 0.3 then keys.hit(id, K.X(x), K.Y(top), w * K.sc, (foot - top) * K.sc) end
          else
            local c = on and WHITE or ink
            local yy = ry + (on and -0.5 or -0.4)
            local tail, g = m.tails and m.tails[id], goods and goods[id]
            local tw = tail and K.boldWidth(tail, size) or 0
            K.themeHold(true)
            if g then picture(g, x + 4.5, yy + 0.5, rh - 1, a) end
            local name = m.choices[id]
            local ns = K.fit(name, size, (w - px - 8 - (tail and tw + 6 or 0)) * 0.97)
            K.bold(name, x + px, yy + (rh - ns * 1.2) / 2, ns, c, nil, nil, a)
            if tail then
              K.bold(tail, x + px, yy + (rh - size * 1.2) / 2, size, c, "right", w - px - 8, a * (m.dear and m.dear[id] and (on and 0.66 or 0.45) or 1))
            end
            K.themeHold(false)
          end
        end
      end
      if pass == 1 then keys.plain() end
    end
    if moving then K.unclip() end
  end

  local function panel(x, y, w, h, a)
    local P = paper()
    if not K.retro() then
      K.themeHold(true)
      K.shadow(K.R(x, y + 2.4, w, h), p.RAD, 2, 0.26 * a)
      K.themeHold(false)
    end
    box(x, y, w, h, p.RAD * 0.86, P[1], P[2], frame(), 2, 0, nil, a)
    keys.hit(Cv.PANEL, K.X(x), K.Y(y), w * K.sc, (h + p.LIP) * K.sc)
  end

  -- a cross on a key: out of the question, as the game's own B
  local function close(x, y, s, a)
    keys.button(km, Cv.CLOSE, x, y, s, s, s * 0.34, GREY)
    local drop = keys.key()
    keys.plain()
    local G = love.graphics
    local cx, cy, r = x + s / 2, y + s / 2 + drop, s * 0.19
    K.themeHold(true)
    G.setLineWidth(max(1, s * 0.13 * K.sc))
    K.col(WHITE, a)
    G.line(K.X(cx - r), K.Y(cy - r), K.X(cx + r), K.Y(cy + r))
    G.line(K.X(cx - r), K.Y(cy + r), K.X(cx + r), K.Y(cy - r))
    K.themeHold(false)
  end
  -- (an arrow over the edge: there's more that way ; a finger's room round it)
  local function arrow(id, x, y, dir, t)
    more(x, y, dir, t)
    keys.hit(id, K.X(x - 11), K.Y(y - 5), 22 * K.sc, 10 * K.sc)
  end

  -- what the chosen one does: its lines at `size`, smaller when there isn't the room, kept until the room or the face
  -- is another
  local function split(s, size, w)
    local out, cur = {}, ""
    for word in s:gmatch("%S+") do
      local try = cur == "" and word or cur .. " " .. word
      if K.width(try, size) <= w then cur = try else
        if cur ~= "" then out[#out + 1], cur = cur, "" end
        if K.width(word, size) <= w then cur = word else
          -- (no spaces to break at: by its letters)
          for ch in word:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            if cur ~= "" and K.width(cur .. ch, size) > w then out[#out + 1], cur = cur, "" end
            cur = cur .. ch
          end
        end
      end
    end
    if cur ~= "" then out[#out + 1] = cur end
    return out
  end
  local function told(g, x, y, w, h, size, c, a)
    if g.desc == "" then return end
    local face = K.width("Mw", size) * K.sc
    if g.w ~= w or g.h ~= h or g.face ~= face then
      local s = size
      local lines = split(g.desc, s, w)
      while #lines * K.lineH(s) * 1.24 > h and s > 3.4 do
        s = s * 0.95
        lines = split(g.desc, s, w)
      end
      g.w, g.h, g.face, g.size, g.lines = w, h, face, s, lines
    end
    for i = 1, #g.lines do K.text(g.lines[i], x, y + (i - 1) * K.lineH(g.size) * 1.24, g.size, c, nil, nil, a) end
  end

  -- the chosen one's card, in its own colour
  local function card(m, x, y, w, h, a)
    local g = m.goods[m.sel]
    local c = g and g.c or GREY
    K.themeHold(true)
    if not K.hero(K.R(x, y, w, h), 4, c[1] / 255, c[2] / 255, c[3] / 255) then
      K.col(c, a)
      K.box("fill", K.R(x, y, w, h), 4)
    end
    if g then
      local s = min(30, h * 0.44)
      K.col(WHITE, 0.2 * a)
      love.graphics.circle("fill", K.X(x + 6 + s / 2), K.Y(y + 5 + s / 2), s * 0.56 * K.sc)
      picture(g, x + 6, y + 5, s, a)
      local tx, tw = x + s + 13, w - s - 17
      Wd.draw(g.name, tx, y + 10, 7, c, nil, nil, tw, false, a)
      if g.item then
        K.text(g.own, tx, y + 17, K.fit(g.own, 5, tw), WHITE, nil, nil, 0.9 * a)
      end
      local tail = m.tails and m.tails[m.sel]
      if tail then Wd.draw(tail, tx, y + 30, 8, c, nil, nil, tw, false, a * (m.dear and m.dear[m.sel] and 0.6 or 1)) end
      told(g, x + 6, y + s + 12, w - 12, h - s - 15, 5.6, WHITE, a)
    end
    K.themeHold(false)
  end

  function Cv.draw(m, f)
    km.sel, km.pressId, km.pressK, km.enter = m.sel, m.pressId, m.pressK or 0, 1
    keys.reset(km, f.t)
    local tall, rise = f.tall, ease(m.rise or 1)
    local a = f.a * rise
    local ts = 1 + (K.textScale() - 1) * 0.9
    local goods = m.goods
    local foot = f.foot - (tall and 9 or 6) + (1 - rise) * 8
    local n = min(m.nChoices, Cv.most(tall))
    local head, pad = tall and 11.5 or 9.6, 3.5
    local has = m.purse and m.infos[m.purse] or nil
    -- (upright, what the chosen one does stands under the rows)
    local note = goods and tall and 34 * ts or 0
    local high = foot - f.gy - (tall and 7 or 5.8)
    local rh = min((tall and 18.5 or 12.2) * ts, (high - head - pad * 2 - note) / n)
    local size = min(tall and 7.6 or 7.2, rh / ts * 0.6)
    local nw, tw = 0, 0
    for i = 1, m.nChoices do
      nw = max(nw, K.boldWidth(m.choices[i], size))
      if m.tails and m.tails[i] then tw = max(tw, K.boldWidth(m.tails[i], size)) end
    end
    local w = nw + (tw > 0 and tw + 14 or 0) + 18 + (goods and rh or 0)
    local s = tall and 16 or 12.5
    local pw = has and Wd.width(has.label or "", tall and 7.2 or 6.4) + max(30, Wd.width(has.value, tall and 8 or 7.2) + 14) + 26 or 0
    w = max(w, pw + (m.leave and s or 0) + 12, tall and 104 or 64)
    w = min(w, tall and f.bw * 0.72 or f.bw * 0.56)
    local h = head + pad * 2 - 1 + n * rh + note
    local wide = goods and not tall and f.bw or w
    local x, y = f.x + f.bw - wide, foot - h
    panel(x, y, wide, h, a)
    local rx = x + wide - w
    if goods and not tall then card(m, x + 5, y + 5, wide - w - 7, h - 10.5, a) end
    rows(m, rx, y + head + pad - 1, w, n, rh, size, a, tall and 1.6 or 1.2)
    if note > 0 then
      local g = goods[m.sel]
      local _, ink = paper()
      local ny = y + h - note - 1
      K.themeHold(true)
      K.hairline(rx + 6, ny + 0.6, w - 12)
      if g then
        if g.item then K.bold(g.own, rx + 8, ny + 3.2, 5.2, ink, nil, nil, 0.62 * a) end
        told(g, rx + 8, ny + (g.item and 10.4 or 4) * ts, w - 15, note - (g.item and 12 or 6) * ts, 6.2, ink, a)
      end
      K.themeHold(false)
    end
    local scroll = m.scroll or 0
    if scroll > 0.05 then arrow(Cv.UP, rx + w / 2, y + head - 0.6, -1, f.t) end
    if scroll + n < m.nChoices - 0.05 then arrow(Cv.DOWN, rx + w / 2, y + h - note + (note > 0 and -1.5 or 0.4), 1, f.t) end
    local ph, py = tall and 15 or 12.5, y - (tall and 7 or 5.8)
    local right = x + wide - 4
    if m.leave then
      close(right - s, py + (ph - s) / 2, s, a)
      right = right - s - 4
    end
    if has then
      local full = min(Cv.purse(has, 0, -1e4, nil, ph, tall and 7.2 or 6.4, 0), right - rx - 4)
      full = max(full, min(right - rx - 4, tall and 78 or 84))
      Cv.purse(has, right - full, py, full, ph, tall and 7.2 or 6.4, a)
    end
    -- (upright, what else there is stands over it)
    if tall then
      for i = 1, m.nInfos do
        if i ~= m.purse then
          py = py - ph - 5
          local full = Cv.purse(m.infos[i], 0, -1e4, nil, ph, 7.2, 0)
          Cv.purse(m.infos[i], x + wide - 4 - full, py, nil, ph, 7.2, a)
        end
      end
    end
  end
  return Cv
end
