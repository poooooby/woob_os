-- WoobleDex's power-ups on the DS games -- Mega Evolution, Z-Moves, Ultra Burst, Terastallization -- for our battle UI and
-- touch panel: the button its moves menu has, what a Pokemon has become. Its answers and its presses (exports.powerButton,
-- exports.battleHud): nothing of the rules is here. (The GBA games' is src/battle_gimmicks.lua.)
--
--   Pw = Power(deps)     deps: other(id) -> another mod's handle, or nil ; now()
--   Pw.read(out) -> kind   out.kind "mega" | "z" | "ultra" | "tera" | nil ; out.on it's picked ; out.type a Tera Type's id ;
--                        out.n how many the Pokemon choosing can pick from
--   Pw.move(i) -> name | nil, type | nil   what its move i is called and does while that's picked
--   Pw.press() ; Pw.cycle()   R's and L's work -> whether anything changed
--   Pw.scene() ; Pw.skip()    a cut-in plays over the window ; it's over
--   Pw.hosting(fn)       fn(): the button is ours now, theirs is neither drawn nor tapped
--   Pw.mark(mon) -> "MEGA" | "PRIMAL" | "ULTRA" | "TERA" | nil, a Tera Type's id
--   Pw.types(mon) -> one, two | nil   its types now, as they're shown
-- Types by the numbers our views draw them by (src/apps/battleui_view.lua), 18 Fairy.

local TYPE = { NORMAL = 0, FIGHTING = 1, FLYING = 2, POISON = 3, GROUND = 4, ROCK = 5, BUG = 6, GHOST = 7, STEEL = 8, FIRE = 10,
  WATER = 11, GRASS = 12, ELECTRIC = 13, PSYCHIC = 14, ICE = 15, DRAGON = 16, DARK = 17, FAIRY = 18 }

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

  function Pw.hosting(fn) host = fn end
  function Pw.read(out)
    local B = dex("powerButton")
    -- (said again each time: it's forgotten with the battle's session)
    if B and host then ask(B, "host", host) end
    local kind, on, n, tera = ask(B, "shown")
    if type(kind) ~= "string" then kind = nil end
    out.kind, out.on, out.n = kind, kind ~= nil and on == true, kind and tonumber(n) or 0
    out.type = kind == "tera" and TYPE[tera] or nil
    return kind
  end
  function Pw.move(i)
    local name, ty = ask(dex("powerButton"), "moveName", i)
    return type(name) == "string" and name ~= "" and name or nil, TYPE[ty]
  end
  function Pw.press() return ask(dex("powerButton"), "toggle") == true end
  function Pw.cycle() return ask(dex("powerButton"), "cycle") == true end
  function Pw.scene() return ask(dex("powerButton"), "scene") == true end
  function Pw.skip() return ask(dex("powerButton"), "skip") == true end
  function Pw.mark(mon)
    local m = ask(dex("battleHud"), "mark", mon)
    if type(m) == "table" and type(m.label) == "string" then return m.label, TYPE[m.type] end
  end
  function Pw.types(mon)
    local t = ask(dex("battleHud"), "types", mon)
    if type(t) == "table" and TYPE[t[1]] then return TYPE[t[1]], TYPE[t[2]] end
  end
  return Pw
end
