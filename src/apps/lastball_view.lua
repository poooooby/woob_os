-- The last Ball's button by the game's own battle menu (src/lastball.lua): one of the battle panel's keys
-- (src/apps/battlepad_view.lua, V.throwKey), in the part of the game's own box that stands empty.
--
--   Lv = View(K, deps)   deps: keys (an instance of the battle panel's view, its own)
--   Lv.draw(x, y, s, r, o, t, down, anew, size)   the picture's origin and a game pixel's size on the window, the key's place in
--     the game's pixels, what's offered ; Lv.hitAt(x, y) ; Lv.at() ; Lv.flush()

return function(K, deps)
  local Lv = {}
  local keys = deps.keys
  local m = { enter = 1, pressId = nil, pressK = 0 }
  local from, k, was, sizeKey = -10, 0, 0, nil

  function Lv.draw(x, y, s, r, o, t, down, anew, size)
    if anew then from, k = t, 0 end
    -- (a window of another size: what was painted for the old one may have gone blank)
    if sizeKey ~= size then
      if sizeKey then keys.flush() end
      sizeKey = size
    end
    local dt = math.max(0, math.min(0.1, t - was))
    was = t
    k = down and math.min(1, k + dt / 0.05) or math.max(0, k - dt / 0.10)
    m.pressId, m.pressK = k > 0 and keys.BALL or nil, k
    m.enter = math.min(1, 0.4 + (t - from) / 0.22)
    -- (the key's own units: as the battle UI's, whatever the picture's)
    local u = math.min(r[3] / 27, r[4] / 26)
    K.place(love.graphics, x + r[1] * s, y + r[2] * s, s * u, t)
    keys.reset(m, t)
    keys.throwKey(m, o, 0, 0, r[3] / u, r[4] / u, 4.8, 1)
    keys.plain()
    love.graphics.setColor(1, 1, 1, 1)
  end
  function Lv.hitAt(x, y) return keys.hitAt(x, y) end
  function Lv.at() return keys.at(keys.BALL) end
  function Lv.flush() keys.flush() end
  return Lv
end
