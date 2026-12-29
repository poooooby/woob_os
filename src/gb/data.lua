-- The Game Boy games' facts for the models (src/gb/*.lua), the same answers on Gen 1 (Red / Blue / Yellow)
-- and Gen 2 (Gold / Silver / Crystal): the game's data (string ids: species "PIKACHU", items "POTION", moves
-- "THUNDERSHOCK"), a Pokémon's name, level, HP, types, gender, shininess, the money, the Badges.
--
--   Gd = data(host)           host: src/gb/host.lua (H.gen, H.game(), H.engine)
--   Gd.gen ; Gd.data() ; Gd.def(sp) ; Gd.dex(sp) ; Gd.speciesName(sp) (title case) ; Gd.monName(mon)
--   Gd.level(mon) ; Gd.hp(mon) / Gd.maxHp(mon) ; Gd.isEgg(mon) ; Gd.shiny(mon) ; Gd.gender(mon) -> "M" | "F" | nil
--   Gd.typesOf(sp) -> { { id (the Gen 3 number the windows colour by), name }, ... }
--   Gd.typeId(gbType) ; Gd.typeName(gbType) ; Gd.moveName(id) ; Gd.itemName(id) ; Gd.item(id)
--   Gd.money(s) / Gd.setMoney(s, n) (0 .. 999999) ; Gd.addMoney(s, n) -> what went in ; Gd.badges(s) -> count
--   Gd.species() -> the species ids in National Dex order (kept) ; Gd.title(text)

return function(H)
  local Gd = { gen = H.gen, MAX_MONEY = 999999 }
  local engine = H.engine
  local floor, max, min = math.floor, math.max, math.min

  function Gd.data()
    local g = H.game()
    return g and g.data or nil
  end
  function Gd.def(sp)
    local d = Gd.data()
    local p = d and d.pokemon
    local def = p and sp and p[sp]
    return type(def) == "table" and def.baseStats and def or nil
  end
  function Gd.dex(sp)
    local def = Gd.def(sp)
    return def and tonumber(def.dex) or 0
  end

  -- "MR.MIME" -> "Mr.Mime", "NIDORAN_M" handled by the game's own name: the words' T.titled (Gd.setTitler, from
  -- src/gb/main.lua), kept per text
  local titled, titler = {}, tostring
  function Gd.setTitler(fn)
    titler, titled = fn or tostring, {}
  end
  function Gd.title(text)
    text = tostring(text or "")
    local got = titled[text]
    if got then return got end
    got = titler(text)
    titled[text] = got
    return got
  end
  function Gd.speciesName(sp)
    local def = Gd.def(sp)
    local name = def and def.name or tostring(sp or "?")
    return Gd.title(name)
  end
  function Gd.monName(mon)
    if type(mon) ~= "table" then return "?" end
    if Gd.isEgg(mon) then return Gd.eggName and Gd.eggName() or "Egg" end
    local nick = mon.nickname
    if type(nick) == "string" and nick ~= "" then
      local def = Gd.def(mon.species)
      -- (a nickname that's only the species' own name, as the game stores it: titled like it)
      if def and nick == def.name then return Gd.speciesName(mon.species) end
      return nick
    end
    return Gd.speciesName(mon.species)
  end
  function Gd.level(mon) return tonumber(mon and mon.level) or 1 end
  function Gd.hp(mon) return tonumber(mon and mon.hp) or 0 end
  function Gd.maxHp(mon)
    if type(mon) ~= "table" then return 0 end
    local m = tonumber(mon.maxHp)
    if m then return m end
    return tonumber(mon.stats and mon.stats.hp) or 0
  end
  function Gd.isEgg(mon) return type(mon) == "table" and (mon.isEgg == true or mon.egg == true) end
  function Gd.shiny(mon)
    if Gd.gen == 1 or type(mon) ~= "table" or Gd.isEgg(mon) then return false end
    if mon.isShiny ~= nil then return mon.isShiny == true end
    if mon.shiny ~= nil then return mon.shiny == true end
    local Mon = engine("src.battle.gen2.Mon")
    if Mon and Mon.vanillaShiny and type(mon.dvs) == "table" then
      local ok, yes = pcall(Mon.vanillaShiny, mon.dvs)
      return ok and yes == true
    end
    return false
  end
  function Gd.gender(mon)
    if Gd.gen == 1 or type(mon) ~= "table" or Gd.isEgg(mon) then return nil end
    if mon.gender == "male" then return "M" end
    if mon.gender == "female" then return "F" end
    return nil
  end

  -- ------- types: the Game Boy names, as the Gen 3 numbers the windows colour their pills by
  local TYPE_ID = {
    NORMAL = 0, FIGHTING = 1, FLYING = 2, POISON = 3, GROUND = 4, ROCK = 5, BUG = 6, GHOST = 7, STEEL = 8,
    FIRE = 10, WATER = 11, GRASS = 12, ELECTRIC = 13, PSYCHIC = 14, PSYCHIC_TYPE = 14, ICE = 15, DRAGON = 16,
    DARK = 17, FAIRY = 18, BIRD = 2, CURSE_TYPE = 9, CURSE = 9,
  }
  function Gd.typeId(t)
    t = tostring(t or "")
    return TYPE_ID[t] or TYPE_ID[t:gsub("_TYPE$", "")] or 0
  end
  local typeNames = {}
  local typesOf = {}
  -- (a type in the words' language: Gd.typeWord(id) -> the word | nil, and Gd.wordsCode() the language now, set by
  -- src/gb/main.lua)
  Gd.typeWord, Gd.wordsCode = nil, nil
  local typesIn = nil
  local function typeWords()
    local code = Gd.wordsCode and Gd.wordsCode() or nil
    if code ~= typesIn then typeNames, typesOf, typesIn = {}, {}, code end
  end
  function Gd.typeName(t)
    typeWords()
    t = tostring(t or "")
    local got = typeNames[t]
    if got then return got end
    local d = Gd.data()
    local raw
    if Gd.gen == 2 then
      raw = d and d.type_chart and d.type_chart.names and d.type_chart.names[t]
    else
      local TC = engine("src.battle.TypeChart")
      local ok, n = pcall(TC and TC.displayName or error, t, d)
      raw = ok and n or nil
    end
    local id = Gd.typeId(t)
    got = Gd.typeWord and id and (id ~= 0 or t == "NORMAL") and Gd.typeWord(id) or Gd.title(raw or t:gsub("_TYPE$", ""))
    typeNames[t] = got
    return got
  end
  function Gd.typesOf(sp)
    typeWords()
    local got = typesOf[sp]
    if got then return got end
    got = {}
    local def = Gd.def(sp)
    local ts = def and def.types or {}
    for i = 1, 2 do
      local t = ts[i]
      if t and (i == 1 or t ~= ts[1]) then got[#got + 1] = { id = Gd.typeId(t), name = Gd.typeName(t), gb = t } end
    end
    typesOf[sp] = got
    return got
  end

  function Gd.moveName(id)
    local d = Gd.data()
    local m = d and d.moves and d.moves[id]
    return Gd.title(m and m.name or tostring(id or "?"):gsub("_", " "))
  end
  function Gd.item(id)
    local d = Gd.data()
    return d and d.items and d.items[id] or nil
  end
  -- an item's words on one line (the game's breaks, and the hyphens it broke words with, taken out)
  -- the move a TM / HM teaches (Gen 2's `teaches`, Gen 1's `machine.move`) | nil
  function Gd.tmMove(id)
    local it = Gd.item(id)
    if type(it) ~= "table" then return nil end
    return it.teaches or (type(it.machine) == "table" and it.machine.move) or nil
  end
  -- a move's line where the game has none (Gen 1): set by main.lua with the words ("Normal · Power 40 ...")
  Gd.moveLine = nil
  -- (an Egg's name in the player's language: set by src/gb/main.lua)
  Gd.eggName = nil
  local function clean(d)
    d = tostring(d or ""):gsub("%-%s*<NEXT>%s*", ""):gsub("%-\n", ""):gsub("<NEXT>", " "):gsub("[\n\f]", " "):gsub("%s+", " ")
    return (d:gsub("^%s+", ""):gsub("%s+$", ""))
  end
  -- (a TM / HM's: its move's description, as the games' TM pockets and marts show it)
  local tmDesc = {}
  function Gd.itemDesc(id)
    local mv = Gd.tmMove(id)
    if mv then
      local got = tmDesc[id]
      if got then return got end
      local d = Gd.data()
      local m = d and d.moves and d.moves[mv]
      got = m and m.description and clean(m.description) or ""
      if got == "" and Gd.moveLine then got = Gd.moveLine(mv, m) or "" end
      tmDesc[id] = got
      return got
    end
    local it = Gd.item(id)
    return clean(it and it.description)
  end
  -- (TMs and HMs keep their numbers as the game writes them, and name the move they teach: "TM41 Ice Punch";
  -- known by the move they teach, not by their name: a translated cart's or language mod's says わざマシン41, CT41)
  local tmNames = {}
  function Gd.itemName(id)
    local it = Gd.item(id)
    local name = tostring(it and it.name or tostring(id or "?"):gsub("_", " "))
    local mv = Gd.tmMove(id)
    if mv or name:match("^[TH]M%d") then
      local got = tmNames[id]
      if got then return got end
      got = mv and (name .. " " .. Gd.moveName(mv)) or name
      tmNames[id] = got
      return got
    end
    return Gd.title(name)
  end
  -- an HM, by its id (HM_CUT, HM_01) as the games' own bags tell one: its name is the cart's language's
  function Gd.isHm(id) return tostring(id or ""):match("^HM_") ~= nil end
  -- the TM / HM pocket's order, as the game's (engine/items/tmhm.asm:341): TMs by number, HMs after them
  function Gd.tmKey(id)
    local it = Gd.item(id)
    local n = type(it) == "table" and tonumber(it.tmNumber)
    if n then return n end
    return 1000 + (type(it) == "table" and tonumber(it.index) or 0)
  end

  -- ------- money and Badges
  local function wallet(s)
    if not s then return nil end
    if Gd.gen == 2 then return s.player end
    return s
  end
  function Gd.money(s)
    local w = wallet(s)
    return w and tonumber(w.money) or 0
  end
  function Gd.setMoney(s, n)
    local w = wallet(s)
    if w then w.money = max(0, min(Gd.MAX_MONEY, floor(tonumber(n) or 0))) end
  end
  function Gd.addMoney(s, n)
    local before = Gd.money(s)
    Gd.setMoney(s, before + n)
    return Gd.money(s) - before
  end
  function Gd.badges(s)
    if not s then return 0 end
    local n = 0
    if Gd.gen == 2 then
      local p = s.player or {}
      for _, set in ipairs({ p.badges or {}, p.kantoBadges or {} }) do
        for _, v in pairs(set) do if v then n = n + 1 end end
      end
      return n
    end
    for id, v in pairs(s.inventory or {}) do
      if type(id) == "string" and id:find("BADGE", 1, true) and (tonumber(v) or 0) > 0 then n = n + 1 end
    end
    return n
  end

  -- a species that's another's form (WoobleDex's regional forms and the rest: its record names its base) -> the
  -- base's id, its National Dex number, the form's own word ("ALOLA"); nil for any other. Its own dex number is
  -- only a place past every list (20001 on)
  function Gd.formOf(sp)
    local def = Gd.def(sp)
    local base = def and def.baseSpecies
    if type(base) ~= "string" or base == sp then return nil end
    return base, tonumber(def.baseDex) or Gd.dex(base), tostring(def.form or "")
  end
  -- (the number to show)
  function Gd.dexShown(sp)
    local _, nat = Gd.formOf(sp)
    return nat or Gd.dex(sp)
  end

  -- every species, National Dex order (made once per data)
  local list, listFor = nil, nil
  function Gd.resetSpecies() list, listFor = nil, nil end
  function Gd.species()
    local d = Gd.data()
    if list and listFor == d then return list end
    list, listFor = {}, d
    for id, def in pairs(d and d.pokemon or {}) do
      if type(def) == "table" and def.baseStats and tonumber(def.dex) then list[#list + 1] = id end
    end
    table.sort(list, function(a, b) return Gd.dex(a) < Gd.dex(b) end)
    return list
  end

  return Gd
end
