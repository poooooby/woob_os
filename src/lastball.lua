-- The last Ball again (the option `lastBall`): in a wild battle, on its commands, SELECT -- or a tap on the Ball's own
-- button -- throws the last Ball thrown, or the first in the Bag while there's none. The Master Ball is never thrown so,
-- nor remembered. The button stands with the commands of Battle UI (src/apps/battleui_view.lua) and of the touch panel
-- (src/apps/battlepad_view.lua), and by the game's own menu where neither's up (src/apps/lastball_view.lua).
--
--   Lb = LastBall(port, deps)   deps: on() -> the option ; now() ; save (mod.save) ; se(name) ; haptic(kind) ; stand() ->
--     another mod draws the battle's menu: ours stays out ; lent() -> a party that isn't the player's own ; view (the
--     button by the game's menu) ; busy() -> a button of ours is up already ; log(fmt, ...)
--   Lb.offer() -> { id, count, text = "×12", odds | nil, oddsText, off } | nil: the same table, filled again twice a second
--   Lb.step(pressed) -> true: SELECT was ours (the port's wrap of the battle's input asks it)
--   Lb.thrown(ev)          the event battle.ball_thrown ; Lb.quiet(): the press coming has sounded already (touch)
--   Lb.frame(G, vp) ; Lb.pointer(ev) ; Lb.wrap() ; Lb.state() (tests, drivers) ; Lb.at() -> x, y of the button ;
--     Lb.lost(err) its drawing failed
--
--   port: P.battle() -> a wild battle whose commands are up and a Ball may be thrown in | nil, asked each frame (no
--     garbage) ; P.count(b, id) ; P.first(b) -> the first Ball in the Bag, no Master Ball ; P.chance(b, id) -> 0 .. 100 | nil ;
--     P.refused(b, id) -> true: it can't be thrown now ; P.throw(b, id) -> true, by the game's own Bag ; P.master(id) ;
--     P.id(ev) -> the event's Ball as the Bag has it ; P.press() a tap on the button ; P.wrap(Lb) ;
--     P.spot(vp) -> x, y, s (window px, the picture's origin and a pixel's size), { x, y, w, h } in the game's pixels
--
-- Nothing is decided here: the throw, what it costs, a full box and every word are the game's own.

local FRESH = 0.5     -- (seconds an offer stands before the Bag and the chance are asked again)
local HUSH = 0.5      -- (seconds a tap that has sounded keeps the press it makes quiet)

return function(P, deps)
  local Lb = {}
  local now = deps.now
  local O = { id = nil, count = 0, text = "", odds = nil, oddsText = nil, off = false }
  local of, at, last, lastOf, failed, hushTill = nil, -10, nil, false, false, -1

  local function said(err)
    if failed then return end
    failed = true
    if deps.log then deps.log("the last Ball's button is out: %s", tostring(err)) end
  end
  -- (the save's own: another save loaded, or this one wound back, has its own last Ball)
  local function remembered()
    local ok, got = pcall(deps.save.get, deps.save, "lastball")
    return ok and got or nil
  end

  local function read(b)
    last = remembered()
    local id, n = last, 0
    if id ~= nil and not P.master(id) then n = tonumber(P.count(b, id)) or 0 end
    if n <= 0 then
      id = P.first(b)
      n = id ~= nil and tonumber(P.count(b, id)) or 0
    end
    if not id or n <= 0 then O.id = nil return end
    if O.id ~= id or O.count ~= n then O.id, O.count, O.text = id, n, "×" .. n end
    O.off = P.refused ~= nil and P.refused(b, id) == true
    local odds = not O.off and tonumber(P.chance(b, id)) or nil
    if odds ~= O.odds then
      O.odds = odds
      O.oddsText = odds and (odds >= 99.95 and "100%" or odds < 1 and "<1%" or string.format("%d%%", math.floor(odds + 0.5))) or nil
    end
  end

  function Lb.offer()
    if failed or not deps.on() then return nil end
    if deps.stand and deps.stand() or deps.lent and deps.lent() then return nil end
    local ok, b = pcall(P.battle)
    if not ok then said(b) return nil end
    if not b then of = nil return nil end
    local t = now()
    if of ~= b or t - at > FRESH or t < at then
      of, at = b, t
      local okR, err = pcall(read, b)
      if not okR then O.id = nil said(err) return nil end
    end
    return O.id ~= nil and O or nil
  end

  function Lb.quiet() hushTill = now() + HUSH end
  function Lb.step(pressed)
    if not pressed then return false end
    of = nil
    local o = Lb.offer()
    if not o then return false end
    local hush = now() < hushTill
    hushTill = -1
    if o.off then
      if deps.se then deps.se("ui.deny") end
      return true
    end
    if not hush and deps.se then deps.se("ui.confirm") end
    local b = of
    of = nil
    local ok, did = pcall(P.throw, b, o.id)
    if not ok then said(did) end
    return true
  end

  function Lb.thrown(ev)
    if type(ev) ~= "table" then return end
    local ok, id = pcall(P.id, ev)
    if not ok or id == nil or P.master(id) then return end
    last, of = id, nil
    pcall(deps.save.set, deps.save, "lastball", id)
  end

  -- ------- by the game's own menu
  local press, seenAt = nil, -10
  -- (whether the menu is there at all: another mod's word, asked a few times a second)
  local hid, hidAt = false, -10
  local function hidden(t)
    if not P.hidden then return false end
    if t - hidAt > 0.2 or t < hidAt then hid, hidAt = P.hidden() == true, t end
    return hid
  end
  function Lb.frame(G, vp)
    local V = deps.view
    if not V or deps.busy and deps.busy() then press = nil return false end
    local o, t = Lb.offer(), now()
    if not o then hidAt = -10 end
    if not o or hidden(t) then press = nil return false end
    local x, y, s, r = P.spot(vp)
    if not x then press = nil return false end
    if press and press.out and t >= press.out then
      press = nil
      Lb.quiet()
      P.press()
    end
    V.draw(x, y, s, r, o, t, press ~= nil and press.inside == true, t - seenAt > 0.25, vp.width * 10000 + vp.height)
    seenAt = t
    return true
  end
  function Lb.pointer(ev)
    local V = deps.view
    if type(ev) ~= "table" or not V then return nil end
    local x, y = tonumber(ev.gameX) or tonumber(ev.x) or 0, tonumber(ev.gameY) or tonumber(ev.y) or 0
    if ev.phase == "pressed" then
      if press or now() - seenAt > 0.25 or ev.insideGame == false or not V.hitAt(x, y) then return nil end
      press = { ptr = ev.id, inside = true }
      if deps.se then deps.se("ui.confirm") end
      if deps.haptic then deps.haptic("select") end
      return true
    end
    local p = press
    if not p or p.out or p.ptr ~= ev.id then return nil end
    if ev.phase == "moved" then p.inside = V.hitAt(x, y) ~= nil
    elseif ev.phase == "released" then
      if V.hitAt(x, y) then p.out = now() + 0.06 else press = nil end
    elseif ev.phase == "cancelled" then press = nil end
    return true
  end

  -- (a tap on the button among our own commands: theirs has sounded, or will as the game's own does)
  function Lb.press(sounded)
    if sounded then Lb.quiet() end
    return P.press()
  end
  function Lb.wrap() return P.wrap(Lb) end
  Lb.lost = said   -- (its drawing failed: none from then on, said once)
  function Lb.at()
    if deps.view then return deps.view.at() end
  end
  function Lb.state() return { offer = Lb.offer(), last = remembered(), failed = failed, where = now() - seenAt < 0.25 and "game" or nil, press = press } end
  return Lb
end
