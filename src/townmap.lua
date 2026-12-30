-- The full-screen host: a third host, next to the desktop and WoobPad (src/shell.lua pushes its
-- layer and routes the hooks to it), for the game's own screens WoobOS takes over:
--   - the Town Map in 3D: the game's region map (the Town Map item, the wall maps, Fly from the
--     party menu) replaced by the 3D map (src/map3d/scene.lua) over the whole window; the game's
--     own screen a button away (START: the classic map), and Settings can keep it
--   - the PokéNav's Phone and Condition (src/pokenav.lua): an app's window (`opts.maker`) under a
--     toolbar with "< PokéNav" (`opts.chrome`)
--
--   Tm = TownMap(deps)   deps: kit, T, env (with map3d), scene (src/map3d/scene.lua's maker), se, log
--   Tm.open(ctx, opts) -> true (opts: the scene's { mode = "town" | "fly", pick, classic }, or maker
--                        (window(ctx, env)), app, chrome, backKey (the toolbar's way back; default the PokéNav's); cancel(): B, or that) ; Tm.close() ;
--                        Tm.isOpen() ; Tm.state()
--   Tm.draw(G, vp) ; Tm.input(input) ; Tm.pointer(ev) -> true ; Tm.wheel(dy) -> true
--   opts.grow = see(on): the window fades in over the field as it grows out from the screen's middle (OPTIONS,
--                        MODS from the START menu); Tm.shrink(after) the same backwards, after() once it's gone.
--                        The whole window is drawn into a canvas of the window's size and that laid over the
--                        field, smaller and fainter: one fade for everything in it, no text made at odd sizes.
--                        Where canvases can't be made (headless) it opens and closes at once.
--   opts.dream = see(on): an evolution's way in -- the scene fading in over what's there blurred, brightened (its
--                        gamma lifted) and bigger than the screen, sharpening and settling to its own colours as
--                        it shrinks to its place; out, the same backwards. One shader (a small copy of the
--                        canvas, 25 taps, a power on the colours); without it, as grow. Tm.shrink as for grow.
--                        Tm.leaving() / Tm.finishOut(): one still on its way out is ended at once (the next
--                        screen is asked for before it's gone).
--   opts.veil = see(on): a fade through black from the field and back to it, the host's own (a shop
--                        counter): the field to black, then the window up from it; Tm.leave(after) the
--                        same backwards, after() once the field is back. see(true) shows the field
--                        through while it's under the black. Buttons and fingers wait while it fades.

local floor, max, min, abs = math.floor, math.max, math.min, math.abs

return function(deps)
  local K, T = deps.kit, deps.T
  local Tm = {}
  -- (any shape: the map fills the window; the hints along its foot. Upright, the taller the screen the narrower the
  -- page -- 9:16 about 146 units across, a phone's 9:20 the 132 -- so everything on it is bigger in the hand)
  Tm.PAGE = { height = 160, minWidth = 200, maxWidth = 400, portraitWidth = 132, portraitHeight = 260,
              portraitAspect = 0.9, phone = true, sideHeight = 134 }
  Tm.REPEAT_START, Tm.REPEAT_EVERY = 20, 4
  Tm.FOOT = 14
  -- (the strip for the hints: none while they're not shown -- the option, or playing by touch: K.hintsShown)
  local function foot() return K.hintsShown() and Tm.FOOT or 0 end
  local repeated = K.repeater(Tm.REPEAT_START, Tm.REPEAT_EVERY)
  local INK, KEY, BAR = { 255, 255, 255 }, { 36, 36, 40 }, { 28, 28, 32 }
  -- (an app's toolbar: a phone's as tall as the shared pills need)
  local TOOL_H = 13

  local r = nil
  local function now() return love and love.timer and love.timer.getTime() or 0 end
  local function log(fmt, ...) if deps.log then deps.log(fmt, ...) end end

  local fails = 0      -- (its window's draws that failed in a row)
  function Tm.isOpen() return r ~= nil end
  -- (nothing to be seen or tapped: the shell leaves the game's buttons out, B the way out)
  function Tm.failed() return r ~= nil and fails > 5 end
  function Tm.state() return r end

  function Tm.open(ctx, opts)
    ctx.app = opts.app or "map"
    fails = 0
    -- (the map's card keeps clear of the hints' glass along the foot)
    if not opts.maker then opts.footer = foot() end
    local ok, w
    if opts.maker then ok, w = pcall(opts.maker, ctx, deps.env) else ok, w = pcall(deps.scene, ctx, deps.env, opts) end
    if not (ok and type(w) == "table") then
      log("the full-screen %s failed to open: %s", ctx.app, tostring(w))
      return false
    end
    r = { ctx = ctx, opts = opts, win = w, held = {}, touch = {}, t0 = now(), body = {} }
    -- (the A that chose the Town Map / Fly is still down: waited out)
    r.waitRelease = true
    if opts.veil then
      r.veil = { phase = "in", t = now(), after = nil }
      pcall(opts.veil, true)
    end
    r.see = opts.dream or opts.grow
    if r.see and (opts.dream and Tm.DREAM or Tm.GROW).IN > 0 and Tm.canGrow() then
      r.grow = { phase = "in", t = now(), after = nil, style = opts.dream and "dream" or "grow" }
      pcall(r.see, true)
    end
    return true
  end
  -- (set aside whole -- its window kept as it is, not closed -- while another screen uses this host; put back after)
  function Tm.park()
    local was = r
    r = nil
    return was
  end
  function Tm.unpark(was)
    if r or not was then return false end
    r = was
    for k in pairs(r.touch) do r.touch[k] = nil end
    r.waitRelease = true
    return true
  end
  function Tm.close()
    local w = r and r.win
    -- (closed while on its way out -- its layer taken away by a reset, a quick-load, a battle's end: what the shrink
    -- was waiting to do runs now, as a close did before it waited; a closed modern menu still answers the game)
    local g = r and r.grow
    local after = g and g.phase == "out" and g.after or nil
    if g then g.after = nil end
    -- (the veil's too: a shop closed while fading through black still tells the game -- AUDIT_TODO S3)
    local v = r and r.veil
    local vAfter = v and v.after or nil
    if v then v.after = nil end
    r = nil
    Tm.growDone()
    if w and w.close then pcall(w.close) end
    if after then after() end
    if vAfter then vAfter() end
  end

  -- ------- growing in, shrinking out: `in` (the window from FROM of its size and clear to whole), nil while it
  -- stands, `out` (back the same way; then after())
  Tm.GROW = { IN = 0.2, OUT = 0.16, FROM = 0.88 }
  local growC, growW, growH = nil, 0, 0
  -- (can a canvas be made here: asked once)
  function Tm.canGrow()
    if Tm._canGrow == nil then
      local LG = love and love.graphics
      local ok, c = pcall(function() return LG.newCanvas(1, 1) end)
      Tm._canGrow = ok and c ~= nil and type(LG.setCanvas) == "function" and type(LG.getCanvas) == "function"
      if ok and type(c) == "userdata" and c.release then pcall(c.release, c) end
    end
    return Tm._canGrow
  end
  -- (the dream's small copy and its shader: a blur and the colours lifted. As src/frost.lua's: no precision
  -- statement, constant loops, uniforms in the pixel stage only -- OpenGL ES takes it)
  local growS, growSW, growSH = nil, 0, 0
  local dreamSh, dreamTried = nil, false
  local TEXEL = { 0, 0 }
  local DREAM_GLSL = [[
uniform vec2 uTexel;
uniform float uGamma;
uniform float uGain;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  vec4 sum = vec4(0.0);
  for (int i = -2; i <= 2; i++) {
    for (int j = -2; j <= 2; j++) {
      sum += Texel(tex, tc + vec2(float(i), float(j)) * uTexel);
    }
  }
  vec4 c = sum / 25.0;
  c.rgb = pow(max(c.rgb, vec3(0.0)), vec3(uGamma)) * uGain;
  return c * color;
}
]]
  local function dreamShader(G)
    if not dreamTried then
      dreamTried = true
      local ok, sh = pcall(G.newShader, DREAM_GLSL)
      dreamSh = ok and sh or nil
      if not ok then log("the dream's shader couldn't be made: %s", tostring(sh)) end
    end
    return dreamSh
  end
  -- (the transitions driver: was the dream's shader made -- nil before one has played)
  function Tm.dreamMade()
    if not dreamTried then return nil end
    return dreamSh ~= nil
  end
  -- (the canvases let go: the window's size, held only while something moves)
  function Tm.growDone()
    if growC and type(growC) == "userdata" and growC.release then pcall(growC.release, growC) end
    if growS and type(growS) == "userdata" and growS.release then pcall(growS.release, growS) end
    growC, growW, growH = nil, 0, 0
    growS, growSW, growSH = nil, 0, 0
  end
  -- (an evolution's: from FROM of its size; GAMMA the power on its colours at its softest (under 1: brighter),
  -- GAIN how much brighter still, BLUR the blur's step in the small copy's texels)
  Tm.DREAM = { IN = 0.5, OUT = 0.3, FROM = 1.16, GAMMA = 0.55, GAIN = 1.25, BLUR = 1.5 }
  local function timesOf(style) return style == "dream" and Tm.DREAM or Tm.GROW end
  -- -> true when it's on its way out now (after() comes later), false: nothing to play, close at once
  function Tm.shrink(after)
    if not (r and r.see and Tm.canGrow()) then return false end
    local style = r.opts.dream and "dream" or "grow"
    local T = timesOf(style)
    if T.OUT <= 0 then return false end
    local g = r.grow
    if g and (g.phase == "out" or g.phase == "gone") then return true end
    -- (from partway in: back from where it is)
    local k = 1
    if g and g.phase == "in" and style == "grow" then k = min(1, max(0, (now() - g.t) / T.IN)) end
    r.grow = { phase = "out", t = now() - (1 - k) * T.OUT, after = after, style = style }
    pcall(r.see, true)
    return true
  end
  function Tm.growing() return r ~= nil and r.grow ~= nil and r.grow.phase ~= nil end
  function Tm.leaving() return r ~= nil and r.grow ~= nil and r.grow.phase == "out" end
  -- (still on its way out when the next screen is asked for: gone at once, the game told)
  function Tm.finishOut()
    local g = r and r.grow
    if not (g and g.phase == "out") then return end
    local after = g.after
    g.phase, g.after = "gone", nil
    Tm.growDone()
    if after then after() end
  end
  -- (stepped once a frame from the draw) -> how far through its way in or out, 0 .. 1 | nil while it stands
  local function growStep(clock)
    local g = r.grow
    if not (g and g.phase) then return nil end
    local T = timesOf(g.style)
    if g.phase == "in" then
      local t = (clock - g.t) / T.IN
      if t >= 1 then
        g.phase = nil
        pcall(r.see, false)
        Tm.growDone()
        return nil
      end
      return max(0, t)
    end
    local t = (clock - g.t) / T.OUT
    if g.phase == "gone" or t >= 1 then
      local after = g.after
      g.phase, g.after = "gone", nil
      Tm.growDone()
      if after then after() end
      return 1
    end
    return max(0, t)
  end
  local function smooth(t)
    t = t < 0 and 0 or (t > 1 and 1 or t)
    return t * t * (3 - 2 * t)
  end
  -- (the canvas the window was drawn into, laid on the target: s its size, a how much of it)
  local function lay(G, s, a, add)
    G.setBlendMode(add and "add" or "alpha", "premultiplied")
    G.setColor(a, a, a, a)
    G.draw(growC, K.ww / 2, K.wh / 2, 0, s, s, growW / 2, growH / 2)
    G.setBlendMode("alpha")
  end
  local function wash(G, v, a)
    G.setColor(v, v, v, a)
    G.rectangle("fill", 0, 0, K.ww, K.wh)
  end
  -- (the dream: the canvas laid sharp at `a`, its blurred small copy over that at `a * soft`, both with their
  -- colours lifted by `soft` -- soft 1: all blur and brightest, 0: the scene as it is) -> false without the shader
  local function dream(G, target, s, a, soft)
    local sh = dreamShader(G)
    if not sh then return false end
    local D = Tm.DREAM
    local sw, sh2 = max(1, floor(growW / 6)), max(1, floor(growH / 6))
    if not (growS and growSW == sw and growSH == sh2) then
      if growS and type(growS) == "userdata" and growS.release then pcall(growS.release, growS) end
      local ok, c = pcall(G.newCanvas, sw, sh2)
      growS, growSW, growSH = ok and c or nil, sw, sh2
      if growS and growS.setFilter then pcall(growS.setFilter, growS, "linear", "linear") end
    end
    if not growS then return false end
    G.setCanvas(growS)
    G.clear(0, 0, 0, 0)
    G.setBlendMode("alpha", "premultiplied")
    G.setColor(1, 1, 1, 1)
    G.draw(growC, 0, 0, 0, sw / growW, sh2 / growH)
    G.setCanvas(target)
    G.setShader(sh)
    pcall(sh.send, sh, "uGamma", 1 + (D.GAMMA - 1) * soft)
    pcall(sh.send, sh, "uGain", 1 + (D.GAIN - 1) * soft)
    TEXEL[1], TEXEL[2] = 0, 0
    pcall(sh.send, sh, "uTexel", TEXEL)
    lay(G, s, a)
    if soft > 0 then
      TEXEL[1], TEXEL[2] = D.BLUR / sw, D.BLUR / sh2
      pcall(sh.send, sh, "uTexel", TEXEL)
      local b = a * soft
      G.setBlendMode("alpha", "premultiplied")
      G.setColor(b, b, b, b)
      G.draw(growS, K.ww / 2, K.wh / 2, 0, s * growW / sw, s * growH / sh2, sw / 2, sh2 / 2)
      G.setBlendMode("alpha")
    end
    G.setShader()
    return true
  end
  -- (the window, drawn into the canvas, onto what's under it: p how far through its way in or out)
  local function compose(G, p, target)
    local g = r.grow
    local coming = g.phase == "in"
    if g.style == "dream" then
      local D = Tm.DREAM
      local done
      if coming then
        -- (in over what's there: quickly there but all blur, bright and big; then sharpening, its colours
        -- settling, shrinking to its place. The black it stands on comes up behind it)
        local k = K.outCubic(p)
        local a = smooth(p * 2.2)
        wash(G, 0, a)
        done = dream(G, target, 1 + (D.FROM - 1) * (1 - k), a, 1 - smooth((p - 0.2) / 0.8))
      else
        -- (going: softening and brightening as it swells a little, then fading off what's under)
        local a = 1 - smooth((p - 0.35) / 0.65)
        wash(G, 0, a)
        done = dream(G, target, 1 + (D.FROM - 1) * 0.5 * smooth(p), a, smooth(p * 1.6))
      end
      if done then return end
      -- (no shader here: as any other screen comes and goes)
    end
    -- (a black coming up behind it -- whole, it's the black the window stands on -- then the window itself,
    -- smaller and fainter the less of it there is)
    local k = K.outCubic(coming and p or 1 - p)
    wash(G, 0, k)
    lay(G, Tm.GROW.FROM + (1 - Tm.GROW.FROM) * k, k)
  end

  -- ------- the veil: in (the field to black), up (the window from black), down (the window to black),
  -- out (the field from black); nil while still
  Tm.VEIL = 0.45
  -- -> true when it's going backwards now (after() comes later), false: no veil, close at once
  function Tm.leave(after)
    local v = r and r.veil
    if not v then return false end
    if v.phase == "down" or v.phase == "out" then return true end
    -- (from partway up: down from where it is)
    local k = v.phase == "up" and max(0, 1 - (now() - v.t) / Tm.VEIL) or 0
    if v.phase == "in" then
      -- (the field still showing: straight back out from the black it reached)
      k = min(1, (now() - v.t) / Tm.VEIL)
      v.phase, v.t, v.after = "out", now() - (1 - k) * Tm.VEIL, after
      return true
    end
    v.phase, v.t, v.after = "down", now() - k * Tm.VEIL, after
    return true
  end
  function Tm.veiling() return r ~= nil and r.veil ~= nil and r.veil.phase ~= nil end
  -- (stepped once a frame from the draw: the black's amount; through: the field's under it, not the window)
  local function veilStep()
    local v = r.veil
    if not (v and v.phase) then return 0, false end
    local k = min(1, max(0, (now() - v.t) / Tm.VEIL))
    local ph = v.phase
    if ph == "in" then
      if k >= 1 then
        pcall(r.opts.veil, false)
        v.phase, v.t = "up", now()
        return 1, false
      end
      return k, true
    elseif ph == "up" then
      if k >= 1 then v.phase = nil; return 0, false end
      return 1 - k, false
    elseif ph == "down" then
      if k >= 1 then
        pcall(r.opts.veil, true)
        v.phase, v.t = "out", now()
        return 1, true
      end
      return k, false
    end
    -- (out: the field back up from black; then the window goes and the game hears)
    if k >= 1 then
      local after = v.after
      v.phase, v.after = "gone", nil
      if after then after() end
      return 0, true
    end
    return 1 - k, true
  end

  local cur
  local NAV = {}
  function Tm.input(input)
    if not (r and input) then return end
    cur = input
    if Tm.veiling() or (r.grow and r.grow.phase == "out") then return end
    if r.waitRelease then
      local okD, down = pcall(input.isDown, input, "a")
      if input:wasPressed("a") or (okD and down) then return end
      r.waitRelease = false
    end
    local held = r.held
    NAV.up, NAV.down = repeated(input, "up", held), repeated(input, "down", held)
    NAV.left, NAV.right = repeated(input, "left", held), repeated(input, "right", held)
    local w = r.win
    local ok, used = pcall(w.input, input, NAV)
    if not ok then log("the 3D map's input failed: %s", tostring(used)) end
    if ok and not used and input:wasPressed("b") and r then
      local opts = r.opts
      if deps.se then deps.se("ui.back") end
      if opts.cancel then opts.cancel() end
    end
  end

  -- (a host that shares the kit with another one in the same frame keeps its own copy of its hits:
  -- deps.keepHits, the Gear's panel)
  local kept, keptN, keptOx, keptOy, keptSc = {}, 0, 0, 0, 1
  local function keepHits()
    local hits = K.hits
    keptN = #hits
    keptOx, keptOy, keptSc = K.ox, K.oy, K.sc
    for i = 1, keptN do
      local h, rec = hits[i], kept[i]
      if not rec then
        rec = {}
        kept[i] = rec
      end
      rec[1], rec[2], rec[3], rec[4], rec.kind, rec.arg = h[1], h[2], h[3], h[4], h.kind, h.arg
    end
  end
  local function hitAt(x, y)
    if deps.keepHits then
      return K.hitAt(kept, keptN, x, y, keptSc)
    end
    return K.hitAt(K.hits, nil, x, y)
  end
  local function units(x, y)
    if deps.keepHits then return (x - keptOx) / keptSc, (y - keptOy) / keptSc end
    return (x - K.ox) / K.sc, (y - K.oy) / K.sc
  end
  local function locked() return r.opts.locked ~= nil and r.opts.locked() == true end

  -- every finger to the map (it turns, tilts and pinches); a still one's release is a tap
  function Tm.pointer(ev)
    if not (r and type(ev) == "table") then return true end
    if Tm.veiling() or (r.grow and r.grow.phase == "out") then
      r.touch[ev.id or 1] = nil
      return true
    end
    local x, y, id = tonumber(ev.x) or 0, tonumber(ev.y) or 0, ev.id or 1
    local w = r.win
    local ux, uy = units(x, y)
    local stop = locked()
    local sc = deps.keepHits and keptSc or K.sc
    if ev.phase == "pressed" then
      r.touch[id] = { x = x, y = y, ly = y }
      if w.pointer and not stop then pcall(w.pointer, "pressed", ux, uy, id) end
    elseif ev.phase == "moved" then
      local t = r.touch[id]
      if t and (abs(x - t.x) > 4 * sc or abs(y - t.y) > 4 * sc) then t.drag = true end
      if stop then
        if t then
          t.ly = y
          if K.swipeEnd(t, w, "cancelled", 0, ux, uy) then t.axis = "y" end
        end
      elseif t and K.swipeMove(t, w, (x - t.x) / sc, (y - t.y) / sc, units(t.x, t.y)) then
        -- (sideways: the window's page follows it; its own pointer lets go)
        if w.pointer and not t.let then pcall(w.pointer, "cancelled", ux, uy, id) end
        t.let = true
      elseif w.pointer then
        pcall(w.pointer, "moved", ux, uy, id)
      elseif t and t.drag and w.scroll then
        -- (a window without its own pointer: a drag scrolls it)
        pcall(w.scroll, (y - t.ly) / sc, t.x, t.y)
        t.ly = y
      end
    elseif ev.phase == "released" or ev.phase == "cancelled" then
      local t = r.touch[id]
      r.touch[id] = nil
      if t and K.swipeEnd(t, w, stop and "cancelled" or ev.phase, (x - t.x) / sc, ux, uy) then return true end
      local ok, used = false, false
      if w.pointer then
        -- (locked meanwhile: still let go for the window, as a cancel -- a held button stops stepping)
        if stop then pcall(w.pointer, "cancelled", ux, uy, id)
        else ok, used = pcall(w.pointer, ev.phase, ux, uy, id) end
      end
      if ev.phase == "released" and t and not t.drag and not (ok and used) then
        local h = hitAt(x, y)
        if h and h.kind == "back" then
          if deps.se then deps.se("ui.back") end
          if r.opts.cancel then r.opts.cancel() end
        elseif h and h.kind == "win" and w.tap and not stop then
          local okT, err = pcall(w.tap, h.arg, x, y)
          if not okT then log("the 3D map's tap failed: %s", tostring(err)) end
        end
      end
    end
    return true
  end
  function Tm.wheel(dy)
    if r and r.win.scroll and not Tm.veiling() and not (r.grow and r.grow.phase == "out") then
      pcall(r.win.scroll, dy * 10)
    end
    return true
  end

  function Tm.draw(G, vp)
    if not r then return end
    local clock = now()
    -- (growing in or shrinking out: the window drawn whole into a canvas, laid over the field after)
    local r0 = r
    local gk = growStep(clock)
    -- (gone, or its close opened the next screen: that one drawn from its own start)
    if r ~= r0 then
      if r then return Tm.draw(G, vp) end
      return
    end
    local target = nil
    if gk then
      -- (as big as what it's drawn onto: the window, or the canvas the engine handed the hud)
      local onto = G.getCanvas()
      local ww0, wh0
      if onto then ww0, wh0 = onto:getDimensions() else ww0, wh0 = G.getDimensions() end
      if not (growC and growW == ww0 and growH == wh0) then
        Tm.growDone()
        local ok, c = pcall(G.newCanvas, ww0, wh0)
        if ok and c then growC, growW, growH = c, ww0, wh0 end
      end
      if growC then
        target = G.getCanvas()
        G.setCanvas(growC)
        G.clear(0, 0, 0, 0)
      else
        gk = nil
      end
    end
    local pw, ph = K.frame(G, vp, Tm.PAGE, clock - r.t0)
    local FOOT = foot()
    local TOOL = K.tall() and 17 or K.side() and 14 or TOOL_H
    if not r.opts.maker then r.opts.footer = FOOT end
    local b = r.body
    local w = r.win
    -- (the host's veil: only the black over the field while it's under it)
    local black, under = veilStep()
    if r ~= r0 then
      if gk then G.setCanvas(target) end
      if r then return Tm.draw(G, vp) end
      return
    end
    if under then
      if black > 0 then
        G.setColor(0, 0, 0, black)
        G.rectangle("fill", 0, 0, K.ww, K.wh)
      end
      -- (never the grow's canvas left bound: the veil and the grow together)
      if gk then G.setCanvas(target) end
      return
    end
    -- (a window fading over the field shows it through: win.see() true)
    local through = gk ~= nil
    if w.see and not through then
      local okS, yes = pcall(w.see)
      through = okS and yes == true
    end
    if not through then
      G.setColor(0, 0, 0, 1)
      G.rectangle("fill", 0, 0, K.ww, K.wh)
    end
    local chrome = r.opts.chrome
    if chrome then
      -- (an app: the windows' grey, a toolbar with the way back and its title, the hints below)
      local UI = K.UI
      K.col(UI.grouped)
      K.box("fill", K.R(0, 0, pw, ph))
      local tb = K.R(0, 0, pw, TOOL)
      K.grad(tb, 0, UI.toolbar, UI.toolbarFoot)
      K.hairline(0, TOOL, pw)
      -- (the window's own colour, as it left it a frame ago: the way back, its title's plate)
      if K.accent then K.accent(r.acc) end
      local back = T and T(r.opts.backKey or "pokenav.back") or "PokeNav"
      local bw
      local keyed = K.keyed()
      local pillH, py = K.big() and K.navH(8) or 8, 0
      if keyed then
        py = (TOOL - pillH) / 2
        bw = K.pill(back, 3, py, pillH, "back", nil, true) + 5
      else
        K.chevron(5, TOOL / 2, 3.6, UI.accent, -1)
        K.text(back, 8, TOOL / 2 - 2.8, 4.8, UI.accent)
        bw = K.width(back, 4.8) + 14
        K.addHit(K.R(0, 0, bw, TOOL), "back")
      end
      -- (the window's own action at the toolbar's right, when it has one: win.toolbar() -> its words, its
      -- tap's arg -- the Pokédex's Classic)
      if w.toolbar then
        local okA, label, arg = pcall(w.toolbar)
        if okA and label and arg and keyed then
          local lw = K.pillW(label, pillH)
          K.pill(label, pw - 3 - lw, py, pillH, "win", arg)
          bw = max(bw, lw + 5)
        elseif okA and label and arg then
          local lw = K.width(label, 4.8)
          K.text(label, pw - 5 - lw, TOOL / 2 - 2.8, 4.8, UI.accent)
          K.addHit(K.R(pw - lw - 10, 0, lw + 10, TOOL), "win", arg)
          bw = max(bw, lw + 10)
        end
      end
      local title = w.title or ""
      local tw0 = max(10, pw - bw * 2)
      if K.titlePlate and K.titlePlate(title, (pw - tw0) / 2, TOOL / 2 - 4.5, tw0, 9, 5, "center") then
        -- (the glass themes: on a slanted plate)
      elseif K.textScale() == 1 then
        K.bold(title, 0, TOOL / 2 - 2.9, 5, UI.label, "center", pw)
      else
        -- (bigger text: the title kept clear of the way back, still in the middle)
        local tw = max(10, pw - bw * 2)
        local fs = K.fit(title, 5, tw)
        K.bold(title, (pw - tw) / 2, TOOL / 2 - 2.9 + (5 - fs) * 0.6, fs, UI.label, "center", tw)
      end
      b[1], b[2], b[3], b[4] = 0, TOOL + 0.5, pw, ph - TOOL - 0.5 - (r.opts.noHints and 0 or FOOT)
    else
      -- (no toolbar: the whole page; an app's above its hints when it has some -- the map keeps clear itself)
      b[1], b[2], b[3], b[4] = 0, 0, pw, ph - ((r.opts.noHints or not r.opts.maker) and 0 or FOOT)
    end
    local app = r.ctx.app
    local d0 = K.depth(G)
    local ok, err = pcall(w.draw, b, clock, pw < ph)
    K.unwind(d0, G)
    if not ok and fails == 0 then log("the full-screen %s's draw failed: %s", tostring(app), tostring(err)) end
    fails = ok and 0 or fails + 1
    if r and K.accentNow then r.acc = K.accentNow() end
    K.scissor()
    -- (the window closed itself while drawing -- a lesson's last press, an HP bar's end: nothing more of it)
    if not r then
      if gk then G.setCanvas(target) end
      return
    end
    if locked() then
      -- (the game's busy: nothing here that changes the party or the money until it's done)
      K.col(K.BLACK, 0.6)
      K.box("fill", b)
      local words = T and T("gear.locked") or "Finish up in the game first"
      K.bold(words, b[1] + 6, b[2] + b[4] / 2 - 3, K.fit(words, 6, b[3] - 12), INK, "center", b[3] - 12)
    end
    -- (the hints: in a glass capsule floating along the map's foot; on a dark bar under an app)
    local okH, hints = true, nil
    if not r.opts.noHints and FOOT > 0 then okH, hints = pcall(w.hints) end
    if okH and hints then
      local hb = K.R(3, ph - Tm.FOOT + 1, pw - 6, Tm.FOOT - 4)
      if w.glass then
        pcall(w.glass, hb, hb[4] / 2)
      else
        K.col(BAR)
        K.box("fill", K.R(0, ph - Tm.FOOT, pw, Tm.FOOT))
      end
      K.hints(hints, K.R(hb[1] + 3, hb[2] + 1, hb[3] - 6, 8), KEY, true, INK, INK)
    end
    K.scissor()
    -- (the veil's black over all of it: the toolbar and the hints too)
    if black > 0 then
      G.setColor(0, 0, 0, black)
      G.rectangle("fill", 0, 0, K.ww, K.wh)
    end
    if gk then
      G.setCanvas(target)
      G.setScissor()
      compose(G, gk, target)
      G.setColor(1, 1, 1, 1)
    end
    if deps.keepHits then keepHits() end
  end

  return Tm
end
