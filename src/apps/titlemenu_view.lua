-- The title menu drawn (its state: src/titlemenu.lua): the game's own weather over the whole window
-- (src/title_shaders.lua), its legend in it, the save's card with CONTINUE on it, and the menu's other rows as keys --
-- beside the card on a wide screen, under it on a tall one.
--
--   P = view(K, env, deps)   deps: V (an instance of the battle panel's view: its keys), words (Wd), shaders
--                            (src/title_shaders.lua), tag (startpad_view's P.tag), log(fmt, ...)
--   P.draw(G, vp, sx, sy, sw, sh, m, t)   the safe area, window units ; P.tall(vp) ; P.hitAt(x, y) ; P.at(id) ; P.flush()
--
-- m: logo { image, w, h } (src/titlelogo.lua: the game's own, in place of `title`) ; rows[i] { id, word }, n, has (the first is Continue), sel, focus, tall, lines ; card (src/title_gen3.lua's
--   port.card and stats[i] { label, value }) ; game, title ; scene "menu" | "ask" | "say" ; ask, yes, no, ok, words,
--   done, askSel, askAt ; enter 0..1, white, dark 0..1, sweep, step, pressId, pressK, go { row }
-- Ids: 1..n the rows ; 21 / 22 the question's yes / no ; 23 OK

local floor, max, min, sin, pi = math.floor, math.max, math.min, math.sin, math.pi
local WHITE, INK, DARK = { 255, 255, 255 }, { 34, 32, 52 }, { 4, 44, 26 }
local GREY, BLUE, RED, GREEN, VIOLET, TEAL = { 88, 100, 128 }, { 30, 116, 255 }, { 214, 40, 60 }, { 20, 170, 88 }, { 136, 76, 226 }, { 0, 150, 170 }
local HP = { { 60, 214, 92 }, { 255, 190, 20 }, { 255, 78, 66 } }
local PAGE = { portraitAspect = 0.9, portraitWidth = 150, portraitHeight = 236, height = 160, minWidth = 214, maxWidth = 330,
               phone = true, sideHeight = 138 }
local YES, NO, OK = 21, 22, 23
local LOOK = { new = { nil, "star" }, gift = { VIOLET, "network" }, events = { TEAL, "network" }, option = { BLUE, "gear" },
               exit = { GREY, "power" }, slot = { BLUE, "folder" }, mod = { TEAL, "cube" }, competition = { TEAL, "trophy" } }

return function(K, env, deps)
  local V, Wd, S = deps.V, deps.words, deps.shaders
  local P = { YES = YES, NO = NO, OK = OK, PAGE = PAGE }
  local function log(fmt, ...) if deps.log then deps.log(fmt, ...) end end

  function P.tall(vp)
    local w, h = tonumber(vp.width) or 1, tonumber(vp.height) or 1
    return w / h < PAGE.portraitAspect
  end

  -- ------- the backdrop
  local made, canvas, cw, ch = {}, nil, 0, 0
  local SIZE, SUN, C = { 0, 0 }, { 0, 0 }, { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }
  local function shader(name)
    if made[name] == nil then
      local ok, s = pcall(function() return love.graphics.newShader(S.src(name)) end)
      if not ok then log("the title's %s: %s", name, tostring(s)) end
      made[name] = ok and s or false
    end
    return made[name]
  end
  local function backdrop(G, vp, look, sx, sy, t)
    local ww, wh = vp.width, vp.height
    local s = G.newCanvas and shader(look[1])
    if s and type(s) == "userdata" then
      local retro = K.retro()
      -- (Retro on dots of its own; the others soft anyway: about 360 of them across the short side)
      local d = retro and max(2, Wd.texel() * 1.5) or max(1.5, min(ww, wh) / 340)
      local w, h = max(8, floor(ww / d)), max(8, floor(wh / d))
      if not canvas or cw ~= w or ch ~= h then
        if canvas then canvas:release() end
        canvas, cw, ch = G.newCanvas(w, h, { dpiscale = 1 }), w, h
      end
      canvas:setFilter(retro and "nearest" or "linear", retro and "nearest" or "linear")
      local short = min(w, h)
      SIZE[1], SIZE[2] = w, h
      SUN[1], SUN[2] = (sx / ww - 0.5) * w / short, (1 - sy / wh) * h / short
      for i = 1, 3 do for j = 1, 3 do C[i][j] = look[i + 1][j] / 255 end end
      s:send("size", SIZE)
      s:send("sun", SUN)
      s:send("t", retro and floor(t * 12) / 12 or t % 3600)
      s:send("steps", retro and 9 or 0)
      s:send("c1", C[1])
      s:send("c2", C[2])
      s:send("c3", C[3])
      local old = G.getCanvas()
      G.push("all")
      G.setCanvas(canvas)
      G.origin()
      G.setScissor()
      G.setBlendMode("replace")
      G.setShader(s)
      G.setColor(1, 1, 1, 1)
      G.rectangle("fill", 0, 0, w, h)
      G.setShader()
      G.setCanvas(old)
      G.pop()
      K.rescissor()
      G.setColor(1, 1, 1, 1)
      G.setBlendMode("replace")
      G.draw(canvas, 0, 0, 0, ww / w, wh / h)
      G.setBlendMode("alpha")
      return
    end
    local a, b = look[2], look[3]
    G.setColor(a[1] / 255 * 0.6 + b[1] / 255 * 0.2, a[2] / 255 * 0.6 + b[2] / 255 * 0.2, a[3] / 255 * 0.6 + b[3] / 255 * 0.2, 1)
    G.rectangle("fill", 0, 0, ww, wh)
  end

  -- the legend: its middle at cx, cy, `size` units across ; a glow under it, a hop when a row's chosen
  local legendOf, spOf
  local WHOLE = { fx0 = -0.5, fy0 = -0.5, fx1 = 0.5, fy1 = 0.5 }
  -- (who it is ; -> where its drawn pixels sit in its square, as fractions of it, nil with nobody to draw)
  local function legendArt(look)
    if legendOf ~= look[6] then
      legendOf = look[6]
      local ok, sp = pcall(env.speciesOf or error, look[6])
      spOf = ok and sp or nil
      if spOf and env.dexSprite then pcall(env.dexSprite.start, spOf, false) end
    end
    if not (spOf and env.dexSprite) then return nil end
    local ok, b = pcall(env.dexSprite.measure or error, spOf)
    return ok and b or WHOLE
  end
  -- (the size it's drawn at for a size asked: whole dots of the game's picture)
  local function legendSize(size)
    local u = 64 / K.sc
    return max(1, floor(size / u + 0.35)) * u
  end
  -- (size: as legendSize has it, or `within`)
  local function legend(cx, cy, size, m, t)
    if not (spOf and env.dexSprite) then return end
    local e = K.outCubic(m.enter * 1.25)
    if e <= 0 then return end
    local go = m.go and m.go.id == "pick" and (t - m.go.at) or nil
    local dx = (1 - e) * (m.tall and 0 or 46)
    local dy = (1 - e) * (m.tall and -20 or 0) + sin(t * 1.1) * 1.3
    env.dexSprite.draw(spOf, cx + dx, cy + dy, size, t, go and m.go.at or nil, go and 1 + 0.10 * K.outCubic(go / 0.25) or 1, e)
    K.rescissor()
  end

  -- ------- the save's card
  local PALE = { 0, 0, 0 }
  local function hpBar(cx, y, w, h, b, a)
    K.themeHold(true)
    K.col(DARK, 0.9 * a)
    K.box("fill", K.R(cx - w / 2 - 0.5, y - 0.5, w + 1, h + 1), (h + 1) / 2)
    if b.k > 0 then
      K.col(b.k > 0.5 and HP[1] or b.k > 0.2 and HP[2] or HP[3], a)
      K.box("fill", K.R(cx - w / 2, y, max(h, w * b.k), h), h / 2)
    end
    K.themeHold(false)
  end
  local stats
  local function statLabel(i) return stats[i].label end
  local function statValue(i) return stats[i].value end
  -- a small word of the card's: the pixel letters come in whole steps, so one that would fall to the smallest on a
  -- sharp screen is the kit's own bold instead
  local function put(plain, s, x, y, size, align, w, a, ink)
    if plain then
      K.bold(s, x, y - size * 0.62, K.fit(s, size, w), ink, align, w, a)
    else Wd.draw(s, x, y, size, nil, align, align and w or nil, align and w - 3 or w, false, a, ink) end
  end
  local function pin(x, cy, r, c, a)
    -- (where they are: a map's pin)
    local G = love.graphics
    K.themeHold(true)
    K.col(c, a)
    K.themeHold(false)
    if K.retro() then
      K.box("fill", K.R(x - r, cy - r * 1.4, r * 2, r * 1.8), 0)
      K.box("fill", K.R(x - r * 0.5, cy + r * 0.4, r, r), 0)
      return
    end
    local X, Y, q = K.X(x), K.Y(cy - r * 0.35), r * K.sc
    G.circle("fill", X, Y, q, 20)
    G.polygon("fill", X - q * 0.86, Y + q * 0.5, X + q * 0.86, Y + q * 0.5, X, Y + q * 2)
    G.setColor(1, 1, 1, a)
    G.circle("fill", X, Y, q * 0.42, 12)
  end

  local function card(m, look, x, y, w, h, t)
    local c = m.card
    local key = look[5]
    local ink = K.pale() and INK or WHITE
    local lit = m.focus and m.sel == 1 and m.scene == "menu"
    -- (coming in from its side, with the keys)
    local e = K.outCubic(min(1, m.enter * 1.5))
    if not m.tall then x = x - (1 - e) * 60 else y = y + (1 - e) * 40 end
    K.setFade(e)
    if not K.retro() then
      K.themeHold(true)
      K.shadow(K.R(x, y + 2, w, h), 9, 3.2, 0.34)
      K.themeHold(false)
    end
    K.accent(key)
    K.glass(K.R(x, y, w, h), 9, 0.96)
    V.hit(1, K.X(x), K.Y(y), w * K.sc, h * K.sc)
    local pad = 6
    local kh = max(15, min(22, h * 0.20))
    local inner = h - kh - pad * 2 - 3
    -- (who, the badges, the party: shares of what's left)
    local a = c and inner * (m.tall and 0.44 or 0.42) or 0
    local bh = c and inner * (m.tall and 0.19 or 0.17) or 0
    if c then
      local pw = min(a * 0.98, w * 0.26)
      -- the trainer in a panel of the game's colour
      local hc = key
      if c.art and c.art.pale then
        hc = PALE
        for i = 1, 3 do hc[i] = floor(key[i] * 0.42 + 255 * 0.58) end
      end
      if not K.hero(K.R(x + pad, y + pad, pw, a), 5, hc[1] / 255, hc[2] / 255, hc[3] / 255) then
        K.themeHold(true)
        K.col(hc, 1)
        K.box("fill", K.R(x + pad, y + pad, pw, a), 5)
        K.themeHold(false)
      end
      local art = c.art
      local drawn = false
      if art and art.portrait then drawn = art.portrait(x + pad + pw / 2, y + pad + a - 1.5, pw - 3, a - 3.5) == true end
      if not drawn then K.ballMark(x + pad + pw / 2, y + pad + a / 2, min(pw, a) * 0.34, 0, WHITE, 0.9) end
      local tx = x + pad + pw + 6
      local tw = x + w - pad - tx
      Wd.draw(c.name, tx, y + pad + a * 0.17, min(13, a * 0.32), nil, nil, nil, tw, false, e, ink)
      if c.place then
        pin(tx + 2.2, y + pad + a * 0.455, 1.75, key, e)
        Wd.draw(c.place, tx + 6.5, y + pad + a * 0.46, min(7, a * 0.18), nil, nil, nil, tw - 6.5, false, 0.86 * e, ink)
      end
      stats = c.stats
      local n = #stats
      if n > 0 then
        local cw = tw / n
        K.col(K.UI.label, 0.14)
        K.box("fill", K.R(tx, y + pad + a * 0.61, tw, 0.6), 0)
        local ls = Wd.fit(min(4.9, a * 0.125), cw - 3, statLabel, n)
        local vs = Wd.fit(min(8, a * 0.21), cw - 3, statValue, n)
        local lw, vw = min(4.9, a * 0.125), min(7, a * 0.18)
        local plain = K.retro() and (ls < lw * 0.8 or vs < vw * 0.8)
        for i = 1, n do
          put(plain, stats[i].label, tx + (i - 1) * cw, y + pad + a * 0.72, plain and lw or ls, nil, cw - 2, 0.66 * e, ink)
          put(plain, stats[i].value, tx + (i - 1) * cw, y + pad + a * 0.90, plain and vw or vs, nil, cw - 2, e, ink)
        end
      end
      -- the badges, those won in colour, on a strip
      local by = y + pad + a + 3
      K.col(K.UI.label, 0.09)
      K.box("fill", K.R(x + pad, by, w - pad * 2, bh - 1), 4)
      local nb = #c.badges
      local cell = (w - pad * 2 - 4) / max(1, nb)
      local bs = min(cell * 0.94, bh - 3) * (art and art.badgeK or 1)
      -- (at whole or half dots of the cart's 16)
      local dots = bs * K.sc / 16
      dots = dots >= 1 and floor(dots * 2) / 2 or dots
      bs = dots * 16 / K.sc
      for i = 1, nb do
        local cx = x + pad + 2 + (i - 0.5) * cell
        local up = c.badges[i] and K.outBack and K.outBack(max(0, min(1, m.enter * 2.4 - 0.9 - i * 0.05))) or 1
        if art and art.badge then art.badge(nil, i, cx, by + (bh - 1) / 2, bs * max(0.01, up), t, c.badges[i]) end
      end
      K.rescissor()
      -- the party
      local py = by + bh + 1.5
      local ph = y + h - kh - 3 - pad - py
      local tag = min(K.retro() and 7.4 or 6, max(5, ph * 0.24))
      local icons = y + h - kh - 3 - pad - 1.5 - tag * 0.8
      local iw = (w - pad * 2) / 6
      local s = min(iw * 1.3, ph * 0.90)
      for i = 1, 6 do
        local mon, b = c.mons[i], c.bars[i]
        local cx = x + pad + (i - 0.5) * iw
        if mon and b then
          local on = b.k > 0
          -- (none to be had -- a Pokémon of a mod that's gone: a ball)
          local ok, got = pcall(env.monIconOf, mon, cx - s / 2, icons - s * 0.94, s, on and m.step or 0, e * (on and 1 or 0.5))
          if not ok or got == false then K.ballMark(cx, icons - s * 0.42, s * 0.2, 0, WHITE, 0.8 * e) end
        else
          K.col(K.UI.label, 0.16)
          K.box("fill", K.R(cx - 1.4, icons - s * 0.42 - 1.4, 2.8, 2.8), 1.4)
        end
      end
      K.rescissor()
      for i = 1, #c.mons do
        local b = c.bars[i]
        local cx = x + pad + (i - 0.5) * iw
        if not b.egg then
          hpBar(cx, y + h - kh - 3 - pad + 0.2, iw - 6, max(1.7, ph * 0.06), b, e)
          if b.st and deps.tag then deps.tag(b, cx, y + h - kh - 3 - pad - 1.6, iw - 8, tag, e)
          elseif b.lv then
            b.line = b.line or m.lvWord .. b.lv
            put(K.retro() and m.tall, b.line, cx - iw / 2, y + h - kh - 4.2 - pad - tag * 0.5, m.tall and K.retro() and 5.6 or tag, "center", iw, 0.85 * e, ink)
          end
        end
      end
    end
    K.setFade(1)
    -- CONTINUE itself, across its foot
    local ky = y + h - kh - pad + 1
    local kx, kw = x + pad - 1, w - pad * 2 + 2
    V.button(m, 1, kx, ky, kw, kh - 1, 7, key, "ball", nil, kh * 1.6, 0.90, 0.5, 0.20, lit and 1 or 0)
    V.word(m.rows[1].word, kx, ky + (kh - 1) / 2, min(15, kh * 0.72), key, "center", kw, kw - 40, true)
    local drop, ke = V.key()
    -- (on it: an arrow either side, coming and going)
    local beat = (sin(t * 4.2) * 0.5 + 0.5) * 1.6
    K.themeHold(true)
    K.col(WHITE, (0.55 + 0.45 * (lit and 1 or 0)) * ke)
    local cy = ky + (kh - 1) / 2 + drop
    for k = 0, 1 do
      local ax = kx + 8 + beat + k * 4.6
      if K.retro() then
        for q = 0, 2 do K.box("fill", K.R(ax + q * 0.8, cy - 2.4 + q * 0.8, 0.9, 4.8 - q * 1.6), 0) end
      else
        love.graphics.polygon("fill", K.X(ax), K.Y(cy - 2.6), K.X(ax + 3), K.Y(cy), K.X(ax), K.Y(cy + 2.6))
      end
    end
    K.themeHold(false)
    K.accent(nil)
  end

  -- one of the other rows
  local cur, first
  local function keyWord(i) return cur.rows[first + i].word end
  local function key(m, look, i, x, y, w, h, main, alone)
    local r = m.rows[i]
    local L = LOOK[r.id] or LOOK.mod
    local c = L[1] or main and look[5] or GREEN
    if r.id == "new" and not main then c = GREEN end
    V.button(m, i, x, y, w, h, 7, c, main and "ball" or "glyph", not main and L[2] or nil, main and h * 1.5 or h * 0.62,
      main and 0.88 or 1 - min(0.24, h * 0.52 / w), 0.5, main and 0.2 or 0.55)
    local room = main and w - 14 or w - h * 0.95 - 7
    V.word(r.word, x + 7, y + h / 2, main and min(17, h * 0.5) or alone and min(12, h * 0.5) or m.keySize or 10, c, nil, nil, room, main)
  end

  -- the game's own name, over it all
  local function head(m, x, y, w, size, align)
    local e = K.outCubic(min(1, m.enter * 1.6))
    K.themeHold(true)
    Wd.draw(m.title, x - (align and 0 or (1 - e) * 20), y, size, INK, align, align and w or nil, w, true, e)
    K.themeHold(false)
  end

  -- the game's own logo: as big as fits a box w x h (whole dots when they're near), then drawn in it
  local function logoSize(m, w, h)
    local l = m.logo
    local k = min(w / l.w, h / l.h) * K.sc
    local whole = floor(k)
    if whole >= 1 and k - whole < whole * 0.10 then k = whole end
    return l.w * k / K.sc, l.h * k / K.sc
  end
  local DOTS = { 0, 0 }
  local function logo(G, m, x, y, w)
    local l = m.logo
    local e = K.outCubic(min(1, m.enter * 1.6))
    local k = w * K.sc / l.w
    if made.LOGO == nil then
      local ok, s = pcall(function() return G.newShader(S.LOGO) end)
      if not ok then log("the logo's edges: %s", tostring(s)) end
      made.LOGO = ok and type(s) == "userdata" and s or false
    end
    local s = made.LOGO
    if s then
      DOTS[1], DOTS[2] = l.w, l.h
      s:send("texSize", DOTS)
      s:send("k", k)
      G.setShader(s)
    end
    G.setColor(1, 1, 1, e)
    G.draw(l.image, floor(K.X(x - (m.tall and 0 or (1 - e) * 20)) + 0.5), floor(K.Y(y - (m.tall and (1 - e) * 10 or 0)) + 0.5), 0, k, k)
    if s then G.setShader() end
    G.setColor(1, 1, 1, 1)
  end

  -- whose screen this is, small in the bottom right corner, under the keys ; M the page's margin
  local who = "WoobOS" .. (env.version and " v" .. env.version or "")
  local function mark(pw, ph, M, a)
    K.themeHold(true)
    Wd.draw(who, M, ph - M * 0.42, M < 10 and 5 or 4.6, INK, "right", pw - M * 2, pw * 0.6, false, a, WHITE)
    K.themeHold(false)
  end

  -- a sheet over the page: a question or the game's word on the save
  local function sheet(m, look, pw, ph, t)
    local G = love.graphics
    local e = K.outCubic((t - (m.askAt or t)) / 0.22)
    G.setColor(0, 0, 0, 0.55 * e)
    G.rectangle("fill", 0, 0, K.ww, K.wh)
    V.clear()
    local ask = m.scene == "ask"
    local w = min(pw - 16, 190)
    local h = ask and 84 or 92
    local x, y = (pw - w) / 2, (ph - h) / 2 + (1 - e) * 14
    local ink = K.pale() and INK or WHITE
    K.setFade(e)
    K.accent(look[5])
    K.themeHold(true)
    K.shadow(K.R(x, y + 2, w, h), 9, 3.4, 0.4)
    K.themeHold(false)
    K.sayGlass(K.R(x, y, w, h), 9, 0.96)
    K.accent(nil)
    local bh = 21
    local by = y + h - bh - 8
    local words = ask and m.ask or m.words
    -- (as big as its room lets it be, in as many lines)
    local size, room = 8.4, by - y - 12
    local tw = w - 20
    local lines = K.width(words, size) / tw
    while size > 4.6 and math.ceil(lines * 1.06) * size * 1.24 > room do
      size = size - 0.4
      lines = K.width(words, size) / tw
    end
    local tall = math.ceil(lines * 1.04) * size * 1.22
    K.text(words, x + 10, y + 7 + max(0, (room - tall) / 2), size, ink, "center", tw)
    K.setFade(1)
    if ask then
      local bw = (w - 16 - 5) / 2
      local yl, nl = m.focus and m.askSel == YES and 1 or 0, m.focus and m.askSel == NO and 1 or 0
      V.button(m, NO, x + 8, by, bw, bh, 7, GREY, nil, nil, nil, nil, nil, nil, nl)
      V.word(m.no, x + 8, by + bh / 2, 11, GREY, "center", bw, bw - 8)
      V.button(m, YES, x + 13 + bw, by, bw, bh, 7, GREEN, "ball", nil, bh * 1.4, 0.88, 0.5, 0.18, yl)
      V.word(m.yes, x + 13 + bw, by + bh / 2, 11, GREEN, "center", bw, bw - 8)
    elseif m.done then
      V.button(m, OK, x + 8, by, w - 16, bh, 7, look[5], nil, nil, nil, nil, nil, nil, m.focus and 1 or 0)
      V.word(m.ok, x + 8, by + bh / 2, 12, look[5], "center", w - 16, w - 30)
    end
  end

  -- where the logo goes, and what makes room for it: over the card (wide, the legend standing on the keys), over the
  -- legend or beside it (upright), beside it with no card -- never one over the other.
  -- b: the legend's drawn pixels -> lx, ly, lw, its cx, cy, size, the card's y, w, h ; nil: no room, the name in letters
  -- (`fine`: quarter steps, when it's to be as big as the room)
  local function within(size, b, w, h, fine)
    local u = 64 / K.sc
    local d, s = legendSize(size), fine and u / 4 or u
    while d > u + s * 0.5 and ((b.fx1 - b.fx0) * d > w or (b.fy1 - b.fy0) * d > h) do d = d - s end
    return d
  end
  local function arrange(m, b, pw, ph, M, has, cx, cy, size, cardY, cardW, cardH, ky)
    local midX, midY = (b.fx0 + b.fx1) / 2, (b.fy0 + b.fy1) / 2
    local lx, ly, lw, lh, x0, x1, d
    if m.tall and has then
      local top = 7
      lw, lh = logoSize(m, pw * 0.48, (cardY - top) * 0.94)
      lx, ly = M - 2, top + (cardY - top - lh) / 2
      x0, x1 = lx + lw + 2, pw - 3
      local big, stand = size + 2 * 64 / K.sc, cardY - 1.5
      d = within(big, b, x1 - x0, stand - top, true)
      cx, cy = (x0 + x1) / 2 - midX * d, stand - b.fy1 * d
      -- (a long phone: the logo over the legend instead, when that leaves the legend near as big)
      local sw, sh = logoSize(m, pw * 0.72, (cardY - top) * 0.40)
      local d2 = within(big, b, pw - 8, stand - (top + sh + 4), true)
      if d2 >= d * 0.7 and sw >= pw * 0.42 then
        d, lw, lh = d2, sw, sh
        lx, ly = (pw - lw) / 2, top + max(0, (stand - top - lh - 4 - (b.fy1 - b.fy0) * d) * 0.45)
        cx, cy = pw / 2 - midX * d, stand - b.fy1 * d
      end
    elseif m.tall then
      lw, lh = logoSize(m, pw - M * 2 - 4, (ky - 8) * 0.34)
      lx, ly = (pw - lw) / 2, 10
      local top = ly + lh + 5
      d = within(size, b, pw - 4, ky - 3 - top)
      cx, cy = pw / 2 - midX * d, (top + ky - 3) / 2 - midY * d
    elseif has then
      d = size
      local foot = ph - M
      lx = M
      lw, lh = logoSize(m, cardW - 2, min(46, foot - (ph < 150 and 92 or 102) - 7.5))
      local left = cx + b.fx0 * d - 3
      if lx + lw > left and cy + b.fy0 * d < 5 + lh then lw, lh = logoSize(m, left - lx, lh) end
      if lh < 24 then return nil end
      cardH = min(cardH, foot - lh - 7.5)
      cardY = foot - cardH
      ly = max(4, (cardY - lh) / 2 + 0.5)
    else
      d = size
      lx = M + 2
      lw, lh = logoSize(m, min(132, cx + b.fx0 * d - 5 - lx), ph * 0.48)
      ly = ph * 0.45 - lh / 2
    end
    if lw < 40 then return nil end
    return lx, ly, lw, cx, cy, d, cardY, cardW, cardH
  end

  -- ------- the page
  -- (the game's name ends here, its outline and the legend's bob counted)
  local NAME_FOOT = 25.5
  local VP, AREA = { width = 0, height = 0 }, { 0, 0, 1, 1 }
  function P.draw(G, vp, sx, sy, sw, sh, m, t)
    local look = S.LOOKS[m.game] or S.LOOKS.emerald
    m.c1, m.c2 = look[5], look[3]
    VP.width, VP.height = vp.width, vp.height
    AREA[1], AREA[2], AREA[3], AREA[4] = sx, sy, sw, sh
    local pw, ph = V.begin(G, VP, AREA, m, t, PAGE)
    V.setBounds(0, 0, vp.width, vp.height)
    m.lvWord = m.lvWord or "Lv"
    local M = m.tall and 8 or 10
    local n, has = m.n, m.has
    local others = has and n - 1 or n
    local cx, cy, size
    local kx, kw, kh, ky, gap, cardH, cardY, cardW
    if m.tall then
      gap = 5
      local lines = #m.lines
      kh = K.tap(19)
      local newH = has and kh or min(34, kh * 1.5)
      local rest = (has and lines - 1 or lines)
      local keys = rest > 0 and (has and rest * (kh + gap) or newH + gap + (rest - 1) * (kh + gap)) or 0
      local foot = ph - 9
      cardH = has and max(104, min(150, (foot - keys) * 0.56)) or 0
      cardY = foot - keys - cardH - (keys > 0 and 1 or 0)
      ky = foot - keys + gap
      kx, kw = M, pw - M * 2
      local top, room = 24, (has and cardY or ky) - 24
      size = min(pw * 1.02, room * 1.24)
      cx, cy = pw / 2, top + room * 0.52
      P.newH = newH
    else
      gap = 4
      kw = max(70, min(104, pw * 0.315))
      kx = pw - M - kw
      local foot = ph - M
      -- (four of them lower: the legend stands on them)
      kh = min(24, max(K.tap(17), 17), (ph * (others > 3 and 0.57 or 0.66) - (others - 1) * gap) / max(1, others))
      if others <= 2 then kh = min(24, kh + 3) end
      cardW = pw - M * 3 - kw + 3
      cardH = min(ph - 34, 124)
      cardY = foot - cardH
      ky = foot - others * kh - (others - 1) * gap
      -- (over the keys, its feet behind them, clear of the card ; no card: bigger, in the middle of the screen)
      size = has and min(kw * 1.26, ph * 0.80) or min(ph * 0.92, 128)
      if has then cx, cy = pw - M - kw * 0.5, max(size * 0.46, ky + 12 - size * 0.5)
      else cx, cy = kx + kw * 0.12, ph * 0.48 end
    end
    -- (the game's name and the legend never one over the other: the name ends where the picture starts, beside the card ;
    -- with no card, or upright, the picture starts under the name, a size smaller when it would go too low for it)
    local nameW = pw - M * 2
    local art = legendArt(look)
    local lx, ly, lw
    if art and has and not m.tall then
      -- (the whole of it on the keys, between the card and the edge)
      local left = M + cardW + 3
      size = within(size + 64 / K.sc, art, pw - 4 - left, ky - 2 - 4.5, true)
      cx = (left + pw - 4) / 2 - (art.fx0 + art.fx1) / 2 * size
      cy = ky - 2 - art.fy1 * size
    else size = legendSize(size) end
    if m.logo then
      local a, b, c, d, e, f, g, h, i = arrange(m, art or WHOLE, pw, ph, M, has, cx, cy, size, cardY, cardW, cardH, ky)
      if a then lx, ly, lw, cx, cy, size, cardY, cardW, cardH = a, b, c, d, e, f, g, h, i end
    end
    if art and not lx then
      local d = size
      if has and not m.tall then
        if cy + art.fy0 * d < NAME_FOOT then nameW = min(nameW, max(pw * 0.3, cx + art.fx0 * d - 4 - (M + 1))) end
      elseif has then
        -- (upright: standing on the card, under the name)
        size = within(size + 64 / K.sc, art, pw - 8, cardY - 1.5 - NAME_FOOT, true)
        cx, cy = pw / 2 - (art.fx0 + art.fx1) / 2 * size, cardY - 1.5 - art.fy1 * size
      else
        local foot = m.tall and ky + 12 or ph - 3
        for _ = 1, 3 do
          if NAME_FOOT + (art.fy1 - art.fy0) * d <= foot or d <= 64 / K.sc then break end
          d = d - 64 / K.sc
        end
        size = d
        cy = max(cy, NAME_FOOT - art.fy0 * d)
      end
    end
    backdrop(G, vp, look, K.X(cx), K.Y(cy), t)
    legend(cx, cy, size, m, t)
    if lx then logo(G, m, lx, ly, lw)
    elseif m.tall then head(m, 5, 13, pw - 10, min(17, pw * 0.105), "center") else head(m, M + 1, 14, nameW, 15) end
    if has then
      if m.tall then card(m, look, kx, cardY, kw, cardH, t) else card(m, look, M, cardY, cardW, cardH, t) end
    end
    -- (the keys' words one size, the narrowest key's)
    local narrow = kw
    for l = 1, m.tall and #m.lines or 0 do if #m.lines[l] > 1 then narrow = (kw - gap) / 2 end end
    cur, first = m, has and 1 or 0
    m.keySize = Wd.fit(min(10.5, kh * 0.48), narrow - kh * 0.95 - 7, keyWord, n - first)
    if m.tall then
      local y = ky
      for l = has and 2 or 1, #m.lines do
        local line = m.lines[l]
        local main = not has and l == 1
        local h = main and P.newH or kh
        local w = (kw - (#line - 1) * gap) / #line
        for j = 1, #line do key(m, look, line[j], kx + (j - 1) * (w + gap), y, w, h, main, #line == 1) end
        y = y + h + gap
      end
    else
      for i = has and 2 or 1, n do
        local j = i - (has and 2 or 1)
        local main = not has and i == 1
        key(m, look, i, kx, ky + j * (kh + gap), kw, kh, main)
      end
    end
    mark(pw, ph, M, 0.9 * K.outCubic(min(1, m.enter * 1.6)))
    if m.scene ~= "menu" then sheet(m, look, pw, ph, t) end
    if m.white > 0 then
      G.setColor(1, 1, 1, m.white * m.white)
      G.rectangle("fill", 0, 0, vp.width, vp.height)
    end
    if m.dark > 0 then
      G.setColor(0, 0, 0, m.dark)
      G.rectangle("fill", 0, 0, vp.width, vp.height)
    end
    G.setColor(1, 1, 1, 1)
  end
  -- (the New Game screens' too: src/apps/newgame_view.lua)
  P.backdrop = backdrop
  P.hitAt, P.at = V.hitAt, V.at

  -- (gone from the title: its canvas and its legend let go)
  function P.rest()
    if canvas then canvas:release() canvas = nil end
    if legendOf and env.dexSprite then pcall(env.dexSprite.stop) end
    legendOf, spOf = nil, nil
  end
  function P.flush()
    V.flush()
    if canvas then canvas:release() canvas = nil end
  end
  return P
end
