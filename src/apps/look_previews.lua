-- The new look's parts shown before they're chosen (src/apps/notice.lua): a small scene for each, drawn live from the
-- kit -- so it's in the player's own theme and language, with their own party and their game's own title -- and moving.
-- Nothing in one can be pressed.
--
--   Pv = previews(K, env)
--   Pv.draw(key, b, clock, since, party)   b (units) ; since: seconds this one has shown ; party: the player's, a list
--   Pv.rest()                              the sprite put away
--
-- env: monIconOf, dexSprite, bx.info, icon ; titleBack(sx, sy, clock) (the title's moving backdrop over the window, cut
-- to the scissor) ; titleLook() -> the game's { scene, c1, c2, c3, key, legend } ; speciesOf(nat) ; spOf(mon) -> its
-- species, where the game doesn't keep it as mon.species

local floor, max, min, sin, pi = math.floor, math.max, math.min, math.sin, math.pi
local WHITE, INK, DARK = { 255, 255, 255 }, { 34, 32, 52 }, { 14, 16, 28 }
local RED, GREEN, BLUE, GOLD = { 226, 62, 58 }, { 20, 160, 92 }, { 30, 116, 255 }, { 240, 158, 20 }
local GREY, VIOLET, TEAL = { 88, 100, 128 }, { 136, 76, 226 }, { 0, 150, 170 }
local HP = { 60, 214, 92 }
local SKY1, SKY2, GRASS1, GRASS2 = { 112, 190, 246 }, { 214, 238, 252 }, { 124, 200, 112 }, { 76, 158, 84 }

return function(K, env)
  local Pv = {}
  local T = env.T

  -- a screen's ground in two colours, its dots and bands drifting (not K.backdrop: the window's own keeps the accent)
  local function ground(b, clock, c1, c2)
    K.themeHold(true)
    K.grad(b, 0, c1, c2)
    K.themeHold(false)
    if K.pattern then K.pattern(b, clock, c1[1] / 255, c1[2] / 255, c1[3] / 255) end
    K.accent(K.accentOf(c1[1], c1[2], c1[3]))
  end

  local function word(s, x, cy, size, shade, align, w)
    local lk = K.look()
    if lk and lk.word(s, x, cy, lk.fit(s, size, w), shade, align, w, w) then return end
    local fs = K.fit(s, size, w)
    K.bold(s, x, cy - fs * 0.6, fs, WHITE, align, align and w or nil)
  end
  -- a line standing for words, in the ink words have in the theme (a fill's colour would go dark with it)
  local function line(x, y, w, h, a)
    local c = K.toneInk(K.UI.label)
    K.themeHold(true)
    K.col(c, a)
    K.box("fill", K.R(x, y, w, h), h / 2)
    K.themeHold(false)
  end
  -- a key with a picture (or a word) on it
  local function key(x, y, w, h, c, icon, label)
    K.themeHold(true)
    local b = K.R(x, y, w, h)
    if not K.key(b, nil, c, true) then
      K.col(c)
      K.box("fill", b, min(h / 2, 3.4))
    end
    if icon and env.icon then env.icon(icon, x + w / 2, y + h * 0.45, h * 0.86, 1, c) end
    if label then word(label, x, y + h * 0.45, h * 0.48, c, "center", w) end
    K.themeHold(false)
  end
  local function bar(x, y, w, h, k)
    K.themeHold(true)
    K.col(DARK, 0.75)
    K.box("fill", K.R(x - 0.4, y - 0.4, w + 0.8, h + 0.8), h / 2 + 0.4)
    K.col(k > 0.5 and HP or k > 0.2 and GOLD or RED)
    K.box("fill", K.R(x, y, max(h, w * k), h), h / 2)
    K.themeHold(false)
  end
  local function info(mon)
    if not mon or mon.standIn or not (env.bx and env.bx.info) then return nil end
    local ok, i = pcall(env.bx.info, mon, T)
    return ok and i or nil
  end
  -- (nobody in the party yet: Pikachu and the first three stand in, { species, standIn } by National number)
  local stand
  local function standIns()
    if not stand then
      stand = {}
      for _, nat in ipairs({ 25, 1, 4, 7 }) do
        local ok, sp = pcall(env.speciesOf or error, nat)
        if ok and sp then stand[#stand + 1] = { species = sp, standIn = true } end
      end
    end
    return stand
  end
  local function icon(mon, cx, foot, s, clock, phase)
    if not (mon and env.monIconOf) then return false end
    local ok, got
    if mon.standIn then
      ok, got = pcall(env.monIcon, mon.species, cx - s / 2, foot - s, s, floor(clock * 3 + phase) % 2, 1, 1, 1, K.getFade())
    else ok, got = pcall(env.monIconOf, mon, cx - s / 2, foot - s, s, floor(clock * 3 + phase) % 2, K.getFade()) end
    K.rescissor()
    return ok and got ~= false
  end
  -- the one big Pokémon on show (the lead ; the title's legend)
  local on, onAt
  local function big(sp, cx, cy, size, clock)
    local D = env.dexSprite
    if not (sp and D) then return end
    if on ~= sp then
      on, onAt = sp, clock
      pcall(D.start, sp, false)
    end
    pcall(D.draw, sp, cx, cy, size, clock, onAt, 1, K.getFade())
    K.rescissor()
  end

  local S = {}

  -- the theme: a screen in the one worn now, and all of them along its foot in two rows, each drawn in its own
  local THEMES = { "light", "dark", "oled", "heartGold", "soulSilver", "white", "black", "retro", "retroDark" }
  Pv.swatch = { n = #THEMES, cols = math.ceil(#THEMES / 2), x = 0, y = 0, w = 0, h = 0, g = 2.5 }
  local function screen(x, y, w, h, clock)
    K.backdrop(K.R(x, y, w, h), clock, BLUE[1] / 255, BLUE[2] / 255, BLUE[3] / 255, VIOLET[1] / 255, VIOLET[2] / 255, VIOLET[3] / 255)
  end
  function S.theme(b, clock, since)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local cur = K.themeName()
    local sw = Pv.swatch
    sw.h = max(9, h * 0.17)
    sw.w = (w - 6 - (sw.cols - 1) * sw.g) / sw.cols
    sw.x, sw.y = x + 3, y + h - sw.h * 2 - sw.g - 3
    screen(x, y, w, h, clock)
    K.scissor(b)
    word(T("settings.theme"), x + 5, y + 7.5, 7, INK, nil, w - 10)
    -- (a card of rows, the chosen one going down them ; a key)
    local cy, ch = y + 13.5, sw.y - 4 - (y + 13.5)
    K.glass(K.R(x + 4, cy, w - 8, ch), 4, 0.96)
    local rh = (ch - 5 - 3) / 3
    local pick = floor(since / 0.9) % 3
    for i = 0, 2 do
      local r = K.R(x + 6.5, cy + 2.5 + i * (rh + 1.5), w - 13, rh)
      local on = i == pick and K.plate(r, 2.5, BLUE)
      if not on then K.cell(r, 2.5, false) end
      local lx, ly, lw, lh = x + 10, cy + 2.5 + i * (rh + 1.5) + rh * 0.36, w * (0.38 - i * 0.05), rh * 0.24
      if on then
        K.themeHold(true)
        K.col(WHITE, 0.95)
        K.box("fill", K.R(lx, ly, lw, lh), lh / 2)
        K.themeHold(false)
      else line(lx, ly, lw, lh, 0.7) end
    end
    for i, name in ipairs(THEMES) do
      local sx, sy = sw.x + (i - 1) % sw.cols * (sw.w + sw.g), sw.y + floor((i - 1) / sw.cols) * (sw.h + sw.g)
      K.themeHold(true)
      K.col(name == cur and WHITE or DARK, name == cur and 1 or 0.55)
      K.box("fill", K.R(sx - 1, sy - 1, sw.w + 2, sw.h + 2), 1.6)
      K.themeHold(false)
      K.setTheme(name)
      screen(sx, sy, sw.w, sw.h, 0)
      K.scissor(b)
      K.glass(K.R(sx + 2, sy + 2, sw.w - 4, sw.h - 4), 1.8, 0.96)
      line(sx + 4, sy + sw.h * 0.34, sw.w * 0.42, sw.h * 0.1, 0.8)
      K.col(K.UI.accent)
      K.box("fill", K.R(sx + 4, sy + sw.h * 0.56, sw.w - 8, sw.h * 0.14), 0.7)
      K.setTheme(cur)
    end
  end

  -- the menus: the party's cards
  function S.modernMenus(b, clock, since, party)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    ground(b, clock, BLUE, VIOLET)
    word(T("party.title"), x + 5, y + 7.5, 7, INK, nil, w - 10)
    local cols, rows = w > h * 1.25 and 3 or 2, w > h * 1.25 and 2 or 3
    local top, g = y + 14, 2.5
    local cw, ch = (w - 8 - (cols - 1) * g) / cols, (h - 14 - 4 - (rows - 1) * g) / rows
    local pick = floor(since / 1.1) % max(1, min(6, #party)) + 1
    for i = 1, 6 do
      local e = K.outCubic(max(0, min(1, (since - i * 0.05) / 0.25)))
      local cx, cy = x + 4 + (i - 1) % cols * (cw + g), top + floor((i - 1) / cols) * (ch + g) + (1 - e) * 4
      local mon = party[i]
      if not (i == pick and mon and K.plate(K.R(cx, cy, cw, ch), 3, BLUE)) then K.cell(K.R(cx, cy, cw, ch), 3, false) end
      if mon then
        local s = min(cw * 0.7, ch * 0.95)
        if not icon(mon, cx + cw / 2, cy + ch - 3.4, s, i == pick and clock or 0, 0) then
          K.ballMark(cx + cw / 2, cy + ch * 0.45, min(cw, ch) * 0.2, 0, WHITE, 0.9)
        end
        local f = info(mon)
        bar(cx + 3, cy + ch - 3.6, cw - 6, 1.5, f and f.maxHp > 0 and f.hp / f.maxHp or 1)
      end
    end
  end

  -- a battle: the lead across the field, its box losing HP to a hit and getting it back, the commands
  function S.battleUi(b, clock, since, party)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local G = K.graphics()
    K.themeHold(true)
    K.grad(K.R(x, y, w, h * 0.5), 0, SKY1, SKY2)
    K.grad(K.R(x, y + h * 0.5, w, h * 0.5), 0, GRASS1, GRASS2)
    K.col(WHITE, 0.45)
    G.ellipse("fill", K.X(x + w * 0.73), K.Y(y + h * 0.62), w * 0.24 * K.sc, h * 0.075 * K.sc, 32)
    K.themeHold(false)
    local lead = party[1]
    local p = since % 4.2
    local hit = p > 1 and p < 1.4 and sin((p - 1) / 0.4 * pi) or 0
    local sp = lead and (env.spOf and not lead.standIn and env.spOf(lead) or lead.species)
    if sp then big(sp, x + w * 0.73 + hit * 3 * sin(p * 60), y + h * 0.37, h * 0.66, clock) end
    -- its box
    local f = info(lead)
    local k = p < 1 and 1 or p < 1.35 and 1 - (p - 1) / 0.35 * 0.62 or p < 3.2 and 0.38 or p < 3.8 and 0.38 + (p - 3.2) / 0.6 * 0.62 or 1
    local bw, bh = w * 0.47, max(15, h * 0.27)
    local bx, by = x + 4 - hit * 1.5, y + 5 + hit * 1.2
    K.glass(K.R(bx, by, bw, bh), 4, 0.96)
    if f then
      local fs = min(5.4, bh * 0.32)
      fs = K.fit(f.name, fs, bw - 11 - K.width(f.levelText, fs * 0.9))
      K.bold(f.name, bx + 4, by + bh * 0.16, fs, K.UI.label)
      K.text(f.levelText, bx, by + bh * 0.18, fs * 0.9, K.UI.label, "right", bw - 4)
    end
    bar(bx + 4, by + bh * 0.62, bw - 8, bh * 0.14, k)
    if p > 1 and p < 2.1 then word("-62", bx + bw * 0.5, by + bh + 4 - (p - 1) * 3, 7, RED, "center", bw * 0.5) end
    if not f then
      line(bx + 4, by + bh * 0.22, bw * 0.45, bh * 0.16, 0.75)
      line(bx + bw * 0.74, by + bh * 0.22, bw * 0.16, bh * 0.16, 0.35)
    end
    -- the commands
    local kh = min(17, h * 0.26)
    local ky = y + h - kh - 3
    local kw = (w - 8 - 6) / 4
    key(x + 4, ky, kw, kh, RED, "flame")
    key(x + 4 + (kw + 2), ky, kw, kh, GOLD, "bag")
    key(x + 4 + (kw + 2) * 2, ky, kw, kh, GREEN, "pokeball")
    key(x + 4 + (kw + 2) * 3, ky, kw, kh, BLUE, "shoes")
  end

  -- somebody talking: the words typed, a letter at a time
  local typed, ends = nil, {}
  function S.dialogueBoxes(b, clock, since)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    K.themeHold(true)
    K.grad(K.R(x, y, w, h), 0, GRASS1, GRASS2)
    -- (a path, and tufts by it)
    K.col(SKY2, 0.5)
    K.box("fill", K.R(x, y + h * 0.20, w, h * 0.17))
    K.col(GREEN, 0.35)
    for i = 0, 9 do
      K.box("fill", K.R(x + w * ((i * 0.37 + 0.05) % 1), y + h * (i % 2 == 0 and 0.08 or 0.43), 3.4, 2), 1)
    end
    K.themeHold(false)
    local s = T("notice.hello")
    if typed ~= s then
      typed, ends = s, {}
      for i in s:gmatch("[%z\1-\127\194-\244][\128-\191]*()") do ends[#ends + 1] = s:sub(1, i - 1) end
    end
    local bh = h * 0.47
    local bx, by, bw = x + 5, y + h - bh - 5, w - 10
    K.accent(K.accentOf(GREEN[1], GREEN[2], GREEN[3]))
    K.glass(K.R(bx, by, bw, bh), 5, 0.96)
    K.accent(nil)
    key(bx + 4, by - 6, min(46, bw * 0.42), 10.5, GREEN, nil, "WoobOS")
    local n = floor((since % 6) * 26)
    local size = min(6.4, bh * 0.19)
    while size > 3.4 and math.ceil(K.width(s, size) / (bw - 14) * 1.08) * size * 1.25 > bh - 9 do size = size - 0.2 end
    if n > 0 then K.text(ends[min(n, #ends)] or s, bx + 6, by + 7, size, K.UI.label, "left", bw - 12) end
    if n >= #ends then
      K.col(GREEN)
      local ay = by + bh - 5 + sin(clock * 5) * 0.7
      K.graphics().polygon("fill", K.X(bx + bw - 8), K.Y(ay - 1.6), K.X(bx + bw - 4), K.Y(ay - 1.6), K.X(bx + bw - 6), K.Y(ay + 1))
    end
  end

  -- the title: the game's own scene and legend, the card, its keys
  function S.titleMenu(b, clock, since)
    local x, y, w, h = b[1], b[2], b[3], b[4]
    local look = env.titleLook and env.titleLook()
    local c = look and look[5] or GREEN
    if env.titleBack and pcall(env.titleBack, K.X(x + w * 0.75), K.Y(y + h * 0.45), clock) then K.scissor(b)
    else K.grad(b, 0, look and look[3] or SKY1, look and look[2] or DARK) end
    if look and env.speciesOf then
      local ok, sp = pcall(env.speciesOf, look[6])
      if ok then big(sp, x + w * 0.76, y + h * 0.36, h * 0.72, clock) end
    end
    local e = K.outCubic(min(1, since / 0.4))
    local cw = w * 0.55
    local cx = x + 4 - (1 - e) * 20
    K.accent(K.accentOf(c[1], c[2], c[3]))
    K.glass(K.R(cx, y + 5, cw, h - 10), 5, 0.96)
    K.accent(nil)
    local kh = min(16, h * 0.24)
    K.themeHold(true)
    K.hero(K.R(cx + 4, y + 9, cw * 0.3, h - 10 - kh - 11), 3, c[1] / 255, c[2] / 255, c[3] / 255)
    K.ballMark(cx + 4 + cw * 0.15, y + 9 + (h - 21 - kh) / 2, cw * 0.09, 0, WHITE, 0.95)
    K.themeHold(false)
    for i = 0, 2 do
      line(cx + 8 + cw * 0.3, y + 11 + i * h * 0.11, cw * (i == 0 and 0.5 or 0.58 - i * 0.12), h * 0.05, i == 0 and 0.8 or 0.3)
    end
    key(cx + 4, y + h - 5 - kh - 4, cw - 8, kh, c, nil, "")
    local G = K.graphics()
    K.themeHold(true)
    K.col(WHITE)
    local ax, ay = cx + cw / 2 + sin(clock * 4) * 0.8, y + h - 9 - kh * 0.55
    G.polygon("fill", K.X(ax - 2), K.Y(ay - 3), K.X(ax + 3), K.Y(ay), K.X(ax - 2), K.Y(ay + 3))
    K.themeHold(false)
    local rw = w * 0.32
    key(x + w - rw - 4, y + h - 5 - 11 * 2 - 2, rw, 11, GREEN, "medal")
    key(x + w - rw - 4, y + h - 5 - 11, rw, 11, BLUE, "database")
  end

  -- a phone in the middle, the game on its upper part -> the space under the picture
  local function phone(b)
    local h = b[4] - 4
    local w = min(b[3] * 0.62, h * 0.86)
    local x, y = b[1] + (b[3] - w) / 2, b[2] + 2
    K.themeHold(true)
    K.col(DARK)
    K.box("fill", K.R(x - 2, y, w + 4, h), 5)
    local ph = h * 0.40
    K.grad(K.R(x, y + 3, w, ph * 0.55), 0, SKY1, SKY2)
    K.grad(K.R(x, y + 3 + ph * 0.55, w, ph * 0.45), 0, GRASS1, GRASS2)
    K.themeHold(false)
    return x, y + 3, w, ph, y + 3 + ph, h - ph - 6
  end
  -- a finger's touch at cx, cy: a ring spreading, k 0..1
  local function touch(cx, cy, k)
    if k <= 0 or k >= 1 then return end
    local G = K.graphics()
    K.themeHold(true)
    K.col(WHITE, (1 - k) * 0.9)
    G.setLineWidth(max(1, 0.8 * K.sc))
    G.circle("line", K.X(cx), K.Y(cy), (2 + 6 * k) * K.sc, 28)
    K.themeHold(false)
  end

  function S.touchBattle(b, clock, since, party)
    ground(b, clock, GOLD, RED)
    local x, y, w, ph, uy, uh = phone(b)
    icon(party[1], x + w * 0.72, y + ph * 0.72, ph * 0.72, clock, 0)
    bar(x + 4, y + ph * 0.22, w * 0.4, 2, 1)
    local big1 = uh * 0.52
    key(x + 2, uy + 2, w - 4, big1, RED, "flame")
    local kw, ky = (w - 4 - 4) / 3, uy + 4 + big1
    local kh = uh - big1 - 5
    key(x + 2, ky, kw, kh, GOLD, "bag")
    key(x + 4 + kw, ky, kw, kh, GREEN, "pokeball")
    key(x + 6 + kw * 2, ky, kw, kh, BLUE, "shoes")
    touch(x + w / 2, uy + 2 + big1 * 0.5, (since % 2 - 0.5) / 0.7)
  end
  local KEYS = { { RED, "pokeball" }, { GOLD, "bag" }, { GREEN, "internet" }, { BLUE, "database" }, { VIOLET, "medal" }, { GREY, "screen" } }
  function S.touchStart(b, clock, since)
    ground(b, clock, TEAL, BLUE)
    local x, _, w, _, uy, uh = phone(b)
    local e = K.outCubic(min(1, since / 0.35))
    local kw, kh = (w - 4 - 4) / 3, (uh - 5) / 2
    for i = 1, 6 do
      local cx, cy = (i - 1) % 3, floor((i - 1) / 3)
      local ie = K.outCubic(max(0, min(1, (since - i * 0.05) / 0.3)))
      key(x + 2 + cx * (kw + 2), uy + 2 + cy * (kh + 2) + (1 - ie) * 6, kw, kh, KEYS[i][1], KEYS[i][2])
    end
    if e >= 1 then
      local n = floor(since / 1.4) % 6
      touch(x + 2 + n % 3 * (kw + 2) + kw / 2, uy + 2 + floor(n / 3) * (kh + 2) + kh / 2, (since % 1.4 - 0.3) / 0.7)
    end
  end

  function Pv.has(k) return S[k] ~= nil end
  function Pv.draw(k, b, clock, since, party)
    local f = S[k]
    if not f then return end
    local n, accent = #K.hits, K.accentNow()
    K.scissor(b)
    f(b, clock, since, party and party[1] and party or standIns())
    K.accent(accent)
    -- (nothing in it to press)
    for i = #K.hits, n + 1, -1 do K.hits[i] = nil end
    K.scissor(nil)
  end
  function Pv.rest()
    if on and env.dexSprite then pcall(env.dexSprite.stop) end
    on = nil
  end
  return Pv
end
