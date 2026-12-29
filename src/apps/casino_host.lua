-- The tables' hosts: a Pokémon at each table (PMD SpriteCollab's, src/pmd_data.lua) who talks -- Marowak at Bone
-- Club, Meowscarada dealing Midnight Masquerade, Hitmontop at Rapid Spin, Passimian and Cinderace calling Flame Body
-- Derby, Honchkrow dealing Murder's Count, Rotom in Volt Switch Slots -- and Midnight Masquerade's guests. They only
-- talk: nothing a host says changes a game.
--
-- A line is one of an event's variants, "<words>.<event>.<n>" in lang/*.lua (n from 1; as many as English has),
-- never one of the last three said (fewer when there are fewer). The words are made where a game acts (Hs.pick /
-- Hs.say: T.f), never in a draw; Hs.show puts a line made earlier up (a fight's lines are made for the whole
-- bout before it's played back). A line shows for a time by its length; one with a lower priority waits rather
-- than cut a showing one short. While nobody talks for a while, Hs.tick (from a window's input: every frame)
-- says an "idle" line. The variants are drawn with the host's own dice, never a game's (a table's scripted or
-- seeded dice stay its own).
--
-- The look (R//OCKET.EXE's: gunmetal panels, crimson tabs, amber lines): a host stands in a pool of light on its
-- shadow and bobs while it talks; its line is a panel with a crimson name tab (three voice bars moving in it while
-- it speaks), the words wiped in behind a bright edge; its face in a bracketed frame (a flash when it changes).
--
--   Hs = casinoHost(env, Ck)   (src/apps/casino.lua makes it once: env.casinoHs -- not env.host, which is
--   the Game Boy games' screen host)
--   Hs.new{ key (the sprite), faces (its portraits' key; nil: key .. "_f"), words ("host.fight"), name (a words key:
--           the name on its tab), idle (seconds between idle lines, { least, most }; false: none) } -> h
--   Hs.pick(h, event, ...) -> text | nil   a variant, formatted with ... (nil: the event has none)
--   Hs.show(h, text, face, prio, hold)     up now (face a PMD portrait's name, "Normal" when it has none;
--           prio 0 idle .. 3 the big moments; hold seconds, else by its length) -> shown
--   Hs.say(h, event, face, prio, ...) -> shown   pick + show
--   Hs.later(h, text, face, prio, at) ; Hs.step(h)   a line made now, shown at `at` (a result as it lands): step
--           (from a draw: nothing made) puts it up when its time comes
--   Hs.act(h, anim, once)   the sprite's animation from now (once: then back to Idle)
--   Hs.tick(h)   idle lines (call once a frame, outside a draw)
--   Hs.quiet(h)  nothing showing (the line put away)
--   Hs.talking(h) -> the line shows ; Hs.speaking(h) -> its words are still coming ; Hs.face(h) -> the face now ;
--   Hs.alpha(h) -> 0..1 the line's
--   Hs.sprite(h, cx, foot, px, flip, a) -> drawn   the sprite standing at (cx, foot) on its shadow, bobbing as it talks
--   Hs.spot(cx, foot, r, a)   a pool of light on the floor there (under a sprite: before it)
--   Hs.portrait(h, x, y, size, a) -> drawn   the face in a size x size square
--   Hs.cam(h, x, y, size, a)   the face in its frame (gunmetal, amber brackets, a flash when the face changes)
--   Hs.bubble(h, b, tailX, tailY, size, a, face)   the line's panel filling b (K.R), its tail to the point
--           (tailX, tailY) from the side facing it (nil: no tail); face: the host's face that big at the panel's
--           left, the words beside it (where its sprite isn't shown). The name tab sits on the panel's top edge
--   Hs.bubbleH(h, w, size, face) -> the height the line wants in a panel w wide (at least the face's)

local floor, max, min, sin = math.floor, math.max, math.min, math.sin

local FACE_T = 2.6     -- a face held after its line before the host's own rest face
local FADE = 0.35      -- a line put away
local IN = 0.2         -- the panel coming in
local TAB_H, TAB_FS = 4.4, 2.7

return function(env, Ck)
  local K, T = env.K, env.T
  local C, RK = Ck.C, Ck.ROCKET
  local function G() return K.graphics() end
  local function now() return env.now and env.now() or (love and love.timer and love.timer.getTime()) or os.clock() end
  -- (the host's own dice: a small generator, seeded by the clock)
  local seed = (floor((os.time() % 100000) * 7 + (os.clock() * 1000) % 1000) % 2147483646) + 1
  local function rnd(n)
    seed = (seed * 48271) % 2147483647
    return floor(seed / 2147483647 * n) + 1
  end
  local function upper(s) return K.upper and K.upper(s) or tostring(s):upper() end

  local Hs = {}

  -- ------- the variants: how many each event has (English's count; every language has each one)
  local count = {}
  local function variants(prefix)
    local n = count[prefix]
    if not n then
      n = 0
      while T and T.has and T.has(prefix .. (n + 1)) do n = n + 1 end
      count[prefix] = n
    end
    return n
  end
  Hs.variants = function(words, event) return variants(words .. "." .. event .. ".") end

  function Hs.new(spec)
    local idle = spec.idle
    if idle == nil then idle = { 16, 26 } end
    local h = {
      key = spec.key, faces = spec.faces or (spec.key .. "_f"), words = spec.words, idle = idle,
      -- (the name on its tab: made here, once)
      name = (spec.name and T and T.has and T.has(spec.name)) and upper(T(spec.name)) or nil,
      text = "", face = "Normal", rest = spec.rest or "Normal", t = -100, hold = 0, prio = 0, talk = 0,
      r1 = 0, r2 = 0, r3 = 0, lastEvent = nil,
      anim = "Idle", animT = 0, once = false, idleAt = now() + (idle and idle[1] or 0),
      -- (the panel's measure, kept: K.width only when the line or the room changed; the face as last shown)
      mText = nil, mW = 0, mSize = 0, mH = 0, camFace = nil, camAt = -10,
      -- (a line waiting for its moment)
      lText = nil, lFace = nil, lPrio = 1, lAt = 0,
    }
    return h
  end

  function Hs.pick(h, event, ...)
    local prefix = h.words .. "." .. event .. "."
    local n = variants(prefix)
    if n == 0 then return nil end
    -- (never one of the last three said for this event; with three or fewer, never the last)
    local i
    local same = h.lastEvent == event
    for _ = 1, 8 do
      i = rnd(n)
      if not same or n == 1 then break end
      if n > 3 then
        if i ~= h.r1 and i ~= h.r2 and i ~= h.r3 then break end
      elseif i ~= h.r1 then
        break
      end
    end
    if same then h.r3, h.r2, h.r1 = h.r2, h.r1, i
    else h.r3, h.r2, h.r1, h.lastEvent = 0, 0, i, event end
    return T.f(prefix .. i, ...)
  end

  function Hs.show(h, text, face, prio, hold)
    if not text or text == "" then return false end
    local t = now()
    prio = prio or 1
    if t < h.t + h.hold and prio < h.prio then return false end
    h.text, h.face, h.t, h.prio = text, face or "Normal", t, prio
    h.hold = hold or max(2.2, min(6, 1.4 + #text * 0.05))
    -- (how long its words take to come: the wipe, the voice bars, the sprite's bob)
    h.talk = max(0.35, min(1.6, #text * 0.022))
    if h.idle then h.idleAt = t + h.hold + h.idle[1] + rnd(max(1, h.idle[2] - h.idle[1] + 1)) - 1 end
    return true
  end

  function Hs.say(h, event, face, prio, ...)
    local t = now()
    if t < h.t + h.hold and (prio or 1) < h.prio then return false end
    return Hs.show(h, Hs.pick(h, event, ...), face, prio)
  end

  function Hs.later(h, text, face, prio, at)
    if not text then return end
    h.lText, h.lFace, h.lPrio, h.lAt = text, face, prio, at or now()
  end
  function Hs.step(h)
    if h.lText and now() >= h.lAt then
      local text = h.lText
      h.lText = nil
      Hs.show(h, text, h.lFace, h.lPrio)
    end
  end

  function Hs.act(h, anim, once)
    h.anim, h.animT, h.once = anim or "Idle", now(), once == true
  end

  function Hs.tick(h)
    if not h.idle then return end
    local t = now()
    if t >= h.idleAt and t >= h.t + h.hold then
      if not Hs.say(h, "idle", h.rest, 0) then h.idleAt = t + h.idle[1] end
    end
  end

  function Hs.quiet(h) h.hold = min(h.hold, now() - h.t) end
  function Hs.talking(h) return now() < h.t + h.hold end
  function Hs.speaking(h)
    local t = now() - h.t
    return t >= 0 and t < h.talk + 0.15
  end
  function Hs.face(h)
    local t = now()
    return (t < h.t + h.hold + FACE_T) and h.face or h.rest
  end

  -- ------- drawing (nothing made here)

  -- a pool of light on the floor (two soft ellipses)
  function Hs.spot(cx, foot, r, a)
    a = a or 1
    Ck.glow(cx, foot, r * 1.5, r * 0.5, RK.amber, 0.16 * a)
    Ck.glow(cx, foot, r, r * 0.3, C.white, 0.12 * a)
  end

  function Hs.sprite(h, cx, foot, px, flip, a)
    local t = now() - h.animT
    local anim = h.anim
    if h.once and t >= Ck.animLen(h.key, anim) then
      anim, t = "Idle", now()
    elseif anim == "Idle" then
      t = now()
    end
    if not Ck.has(h.key, anim) then anim = "Idle" end
    Ck.shadow(h.key, cx, foot, px, (a or 1) * 0.9)
    -- (talking: a little bob, a sprite's pixel high, on the beat of its words)
    if anim == "Idle" and Hs.speaking(h) and sin((now() - h.t) * 26) > 0.2 then foot = foot - px end
    if h.once and anim ~= "Idle" then return Ck.spriteOnce(h.key, anim, t, cx, foot, px, flip, a) end
    return Ck.sprite(h.key, anim, t, cx, foot, px, flip, a)
  end

  function Hs.portrait(h, x, y, size, a)
    return Ck.portrait(h.faces, Hs.face(h), x, y, size, a)
  end

  -- the face in its frame: gunmetal round the portrait, amber brackets at the corners, a flash when the face changes
  function Hs.cam(h, x, y, size, a)
    a = a or 1
    local face = Hs.face(h)
    local t = now()
    if face ~= h.camFace then h.camFace, h.camAt = face, t end
    K.themeHold(true)
    local m = max(0.6, size * 0.06)
    Ck.chamfer(K.R(x, y, size, size), size * 0.14, RK.gunmetal, a, RK.slate, a)
    local inner = size - m * 2
    if not Ck.portrait(h.faces, face, x + m, y + m, inner, a) then
      K.col(RK.slate, a)
      K.box("fill", K.R(x + m, y + m, inner, inner), 0)
    end
    local e = (t - h.camAt) / 0.28
    if e >= 0 and e < 1 then
      K.col(C.white, (1 - e) * 0.5 * a)
      K.box("fill", K.R(x + m, y + m, inner, inner), 0)
    end
    Ck.brackets(K.R(x - 0.5, y - 0.5, size + 1, size + 1), size * 0.22, RK.amber, 0.85 * a)
    K.themeHold(false)
  end

  -- its words at tx, ty, room wide (a phone's lifted words wrap at the size they're drawn: the kit would shrink a
  -- line that fitted before the lift back onto one line)
  local function words(h, tx, ty, size, room, e)
    if K.tall() then
      local big = K.lineH(size)
      K.textAt(1)
      K.text(h.text, tx, ty - (big - size) * 0.6, big, RK.white, "left", room, e)
      K.textAt(nil)
    else
      K.text(h.text, tx, ty, size, RK.white, "left", room, e)
    end
  end

  -- the line's lines in a panel w wide (the words' width over the room, a little spare for the breaks)
  function Hs.bubbleH(h, w, size, face)
    local room = w - 6.5 - (face and face + 2.5 or 0)
    if h.mText ~= h.text or h.mW ~= room or h.mSize ~= size then
      local n = math.ceil(K.width(h.text, size) * 1.03 / max(1, room))
      h.mText, h.mW, h.mSize, h.mH = h.text, room, size, max(1, n) * K.lineH(size) * 1.18 + (h.name and 6.2 or 4.6)
    end
    return face and max(h.mH, face + 4) or h.mH
  end

  -- the alpha the line shows at: there for its time, then put away
  local function shown(h)
    local t = now() - h.t
    if t < 0 then return 0 end
    if t < h.hold then return 1 end
    return max(0, 1 - (t - h.hold) / FADE)
  end
  Hs.alpha = shown

  function Hs.bubble(h, b, tailX, tailY, size, a, face)
    local e = shown(h) * (a or 1)
    if e <= 0.01 then return end
    local t = now() - h.t
    local x, y, w, hh = b[1], b[2], b[3], b[4]
    -- (coming in: from its tail's side, a short glide, fading up)
    local k = t < IN and K.outCubic(t / IN) or 1
    if k < 1 then
      local dx, dy = 0, 2.4
      if tailX and tailY then
        if tailY < y then dy = -2.4 elseif tailY <= y + hh then dx, dy = tailX < x and -3 or 3, 0 end
      end
      x, y = x + dx * (1 - k), y + dy * (1 - k)
      e = e * k
    end
    K.themeHold(true)
    local g = G()
    -- (its shadow, the panel, a crimson bar down its left, a light along its top)
    K.col(C.black, 0.3 * e)
    g.rectangle("fill", K.X(x + 0.6), K.Y(y + 0.9), w * K.sc, hh * K.sc)
    if tailX and tailY then
      K.col(RK.gunmetal, 0.97 * e)
      if tailY < y or tailY > y + hh then
        local tx = max(x + 4, min(x + w - 4, tailX))
        -- (a short tail: towards the speaker, never a spike across the table)
        local edge = tailY < y and y + 0.3 or y + hh - 0.3
        local tip = max(edge - 4, min(edge + 4, tailY))
        local lean = max(-3, min(3, tailX - tx))
        g.polygon("fill", K.X(tx - 2.2), K.Y(edge), K.X(tx + 2.2), K.Y(edge), K.X(tx + lean), K.Y(tip))
      else
        local ty = max(y + 3, min(y + hh - 3, tailY))
        local edge = tailX < x and x + 0.3 or x + w - 0.3
        g.polygon("fill", K.X(edge), K.Y(ty - 2.2), K.X(edge), K.Y(ty + 2.2), K.X(max(edge - 4.5, min(edge + 4.5, tailX))), K.Y(ty))
      end
    end
    Ck.chamfer(K.R(x, y, w, hh), 2.2, RK.gunmetal, 0.97 * e, RK.amber, 0.75 * e)
    K.col(RK.obsidian, 0.22 * e)
    g.rectangle("fill", K.X(x + 0.5), K.Y(y + hh * 0.55), (w - 2.8) * K.sc, (hh * 0.45 - 0.5) * K.sc)
    K.col(RK.crimson, e)
    g.rectangle("fill", K.X(x + 0.4), K.Y(y + 2.4), 0.9 * K.sc, (hh - 2.8) * K.sc)
    K.col(C.white, 0.1 * e)
    g.rectangle("fill", K.X(x + 2.6), K.Y(y + 0.5), (w - 3.2) * K.sc, 0.35 * K.sc)
    local tx, top = x + 3.2, y + 1.8
    -- the name's tab on the top edge: crimson, the voice's three bars moving while the words come
    if h.name then
      -- (a phone's: a step bigger)
      local th, ts = TAB_H, TAB_FS
      if K.tall() then th, ts = 5.4, 3.3 end
      local nw = K.width(h.name, ts)
      local tw = min(w - 6, nw + 10.5)
      local ty = y - th * 0.55
      Ck.chamfer(K.R(x + 2.6, ty, tw, th), 1.2, RK.crimson, e, RK.white, 0.25 * e)
      K.bold(h.name, x + 4.6, ty + (th - ts * 1.2) / 2, ts, RK.white, nil, nil, e)
      local speaking = t < h.talk + 0.15
      for i = 0, 2 do
        local bh = speaking and (0.7 + 1.9 * (0.5 + 0.5 * sin(t * (17 + i * 5) + i * 2.1))) or 0.7
        K.col(RK.white, (speaking and 0.95 or 0.5) * e)
        g.rectangle("fill", K.X(x + 2.6 + tw - 5.4 + i * 1.25), K.Y(ty + th - 0.9 - bh), 0.7 * K.sc, bh * K.sc)
      end
      top = y + 3.3
    end
    if face then
      Hs.cam(h, x + 2.6, y + (hh - face) / 2 + (h.name and 0.6 or 0), face, e)
      tx = x + face + 5
    end
    -- the words: wiped in from the left behind a bright edge
    local room = x + w - 3 - tx
    local p = min(1, t / h.talk)
    if p < 1 then
      -- (the scissor there is narrowed and put back: K.clip / unclip would drop a window's own)
      local sx, sy, sw, sh
      if g.getScissor then sx, sy, sw, sh = g.getScissor() end
      if g.intersectScissor then
        g.intersectScissor(K.X(tx - 0.5), K.Y(y - TAB_H), max(0, (room + 1) * p * K.sc), (hh + TAB_H) * K.sc)
      end
      words(h, tx, top, size, room, e)
      if sx then g.setScissor(sx, sy, sw, sh) elseif g.setScissor then g.setScissor() end
      K.col(RK.amber, 0.9 * (1 - p) * e)
      g.rectangle("fill", K.X(tx - 0.5 + (room + 1) * p), K.Y(top), 0.6 * K.sc, (hh - (top - y) - 1.6) * K.sc)
    else
      words(h, tx, top, size, room, e)
    end
    K.themeHold(false)
  end

  return Hs
end
