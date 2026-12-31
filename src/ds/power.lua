-- WoobleDex's power-ups on the DS games -- Mega Evolution, Z-Moves, Ultra Burst, Terastallization -- and Galar Rising's
-- Dynamax, for our battle UI and touch panel: the button the moves menu has, what a Pokemon has become. Their answers and
-- their presses (WoobleDex's exports.powerButton, Dynamax among its kinds, and exports.battleHud; Galar Rising's
-- exports.dynamaxButton): nothing of the rules is here. (The GBA games' is src/battle_gimmicks.lua.)
--
--   Pw = Power(deps)     deps: other(id) -> another mod's handle, or nil ; now()
--   Pw.read(out, mon) -> kind   (mon the one choosing) out.kind "mega" | "z" | "ultra" | "tera" | "dynamax" | nil ; out.on it's picked ; out.type a Tera Type's id ;
--                        out.n how many the Pokemon choosing can pick from
--   Pw.move(i, b, mon, move) -> name | nil, type | nil   what its move i is called and does while that's picked, or a
--                        Dynamaxed one's (b the battle, move the game's record of it)
--   Pw.press() ; Pw.cycle()   R's and L's work -> whether anything changed
--   Pw.keyed(b)          a step of the battle's with its moves menu ours: R, where the button's owner leaves it to whoever
--                        stands for it (Galar Rising alone; WoobleDex sees to its own R and L)
--   Pw.scene() ; Pw.skip()    a cut-in plays over the window ; it's over
--   Pw.clear() -> 1..0   how much of a battle's boxes to draw: none under a cut-in. Not left to who draws last: the
--                        engine sorts its hooks anew at each wrap, and those of one priority may change places
--   Pw.hosting(fn)       fn(): the button is ours now, theirs is neither drawn nor tapped
--   Pw.mark(mon) -> "MEGA" | "PRIMAL" | "ULTRA" | "TERA" | "DYNAMAX" | "G-MAX" | nil, a Tera Type's id
--   Pw.types(mon) -> one, two | nil   its types now, as they're shown
-- Types by the numbers our views draw them by (src/apps/battleui_view.lua), 18 Fairy.

local TYPE = { NORMAL = 0, FIGHTING = 1, FLYING = 2, POISON = 3, GROUND = 4, ROCK = 5, BUG = 6, GHOST = 7, STEEL = 8, FIRE = 10,
  WATER = 11, GRASS = 12, ELECTRIC = 13, PSYCHIC = 14, ICE = 15, DRAGON = 16, DARK = 17, FAIRY = 18 }

local max, min = math.max, math.min

return function(deps)
  local Pw = {}
  local found, asked, host = nil, -10, nil
  -- (kept once it's there; looked for again now and then until it is)
  local function dex(name)
    if not found then
      local t = deps.now()
      if t >= asked and t - asked < 1 then return nil end
      asked = t
      local ok, m = pcall(deps.other, "national_dex_gen3")
      local x = ok and type(m) == "table" and m.exports or nil
      if type(x) ~= "table" or not (x.powerButton or x.battleHud) then return nil end
      found = x
    end
    local part = found[name]
    return type(part) == "table" and part.api == 1 and part or nil
  end
  local function ask(part, name, ...)
    local f = part and part[name]
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(f, ...)
    if ok then return a, b, c, d end
  end

  -- Galar Rising's button, and its battle half (what it says to others is the button alone: the Max Moves' names, a
  -- Gigantamax and its cut-in are read there, each guarded)
  local giant, half, looked = nil, nil, -10
  local function galar()
    if giant then return giant end
    local t = deps.now()
    if t >= looked and t - looked < 1 then return nil end
    looked = t
    local ok, m = pcall(deps.other, "max_raids")
    local x = ok and type(m) == "table" and m.exports or nil
    local B = type(x) == "table" and x.dynamaxButton or nil
    if not (type(B) == "table" and type(B.active) == "function") then return nil end
    local X = type(x._test) == "table" and x._test.gen4Dmax or nil
    giant, half = B, type(X) == "table" and X or nil
    return giant
  end
  local function galarScene()
    local look = galar() and half and half.look
    return type(look) == "table" and type(look.scene) == "table" and look.scene or nil
  end
  local function maxName(b, mon, move)
    -- (HeartGold: the list it swaps in ; Black: asked by the move's number, kept there)
    if type(move) ~= "table" then return nil end
    if move.mrMax then return move.name end
    if not (galar() and half and half.going and half.maxOf) or half.going(b, mon) ~= true then return nil end
    local m = half.maxOf(b, mon, move.id)
    return m and m.name
  end

  function Pw.hosting(fn) host = fn end
  -- (its answers make garbage, over a KB: asked ten times a second, and at once for another Pokemon or a press)
  local was = { at = -10 }
  function Pw.read(out, mon)
    local B = dex("powerButton")
    if not B and galar() then
      -- (WoobleDex away: Dynamax alone, its own button)
      local t = deps.now()
      if was.mon ~= mon or t < was.at or t - was.at > 0.1 then
        if host then ask(giant, "host", host) end
        was.at, was.mon, was.there = t, mon, ask(giant, "shown") == true
        was.on = was.there and ask(giant, "picked") == true
      end
      out.kind, out.on, out.n, out.type = was.there and "dynamax" or nil, was.on, was.there and 1 or 0, nil
      return out.kind
    end
    -- (said again each time: it's forgotten with the battle's session)
    if B and host then ask(B, "host", host) end
    local kind, on, n, tera = ask(B, "shown")
    if type(kind) ~= "string" then kind = nil end
    out.kind, out.on, out.n = kind, kind ~= nil and on == true, kind and tonumber(n) or 0
    out.type = kind == "tera" and TYPE[tera] or nil
    return kind
  end
  function Pw.move(i, b, mon, move)
    local name, ty = ask(dex("powerButton"), "moveName", i)
    if name == nil and b then
      local ok, max = pcall(maxName, b, mon, move)
      if ok then name = max end
    end
    return type(name) == "string" and name ~= "" and name or nil, TYPE[ty]
  end
  function Pw.press()
    was.at = -10
    return ask(dex("powerButton") or galar(), "toggle") == true
  end
  function Pw.keyed(b)
    if dex("powerButton") or not galar() then return end
    local input = b.game and b.game.input
    if input and ask(input, "wasPressed", input, "r") == true then Pw.press() end
  end
  function Pw.cycle() return ask(dex("powerButton"), "cycle") == true end
  function Pw.scene() return ask(dex("powerButton"), "scene") == true or galarScene() ~= nil end
  local cover, coverAt = 0, 0
  function Pw.clear()
    local t = deps.now()
    local dt = max(0, min(0.1, t - coverAt))
    coverAt = t
    cover = Pw.scene() and min(1, cover + dt / 0.2) or max(0, cover - dt / 0.3)
    return 1 - cover
  end
  function Pw.skip()
    if ask(dex("powerButton"), "skip") == true then return true end
    local sc = galarScene()
    -- (not on the press that began it, as there)
    if sc and (tonumber(sc.t) or 0) > 0.25 then sc.skip = true end
    return sc ~= nil
  end
  function Pw.mark(mon)
    if mon and galar() and ask(giant, "active", mon) == true then
      local d = half and type(half.on) == "table" and half.on[mon]
      return type(d) == "table" and d.gmax and "G-MAX" or "DYNAMAX"
    end
    local m = ask(dex("battleHud"), "mark", mon)
    if type(m) == "table" and type(m.label) == "string" then return m.label, TYPE[m.type] end
  end
  function Pw.types(mon)
    local t = ask(dex("battleHud"), "types", mon)
    if type(t) == "table" and TYPE[t[1]] then return TYPE[t[1]], TYPE[t[2]] end
  end
  return Pw
end
