-- HeartGold and SoulSilver's facts for the models (src/gen4/*.lua), as src/gb/data.lua answers for the Game Boy games:
-- a Pokemon's name, level, HP, types, gender, shininess, the items, the money, the Badges, read from the cart through
-- the engine's own readers.
--
-- Two kinds of number meet here. The shared models and windows name items by Gen 3's numbers, and this game's own are
-- others, so an item of this game is always a string outside this folder: "I17" is the Potion (Gd.key / Gd.num). A
-- species is the cart's own number: its National Dex number up to 493, past that one a mod added (WoobleDex's: Gd.dex(sp) is
-- the National number it shows; Gd.added(sp)). A form is packed as the engine packs one, species + Gd.FORM x form (Gd.split).
-- A move is its number, a type Gen 3's (the same list).
--
--   Gd = data(host)
--   Gd.cart() ; Gd.key(n) -> "I17" ; Gd.num(id) -> 17 | nil ; Gd.ID.NUGGET (numbers by name) ; Gd.item(id) -> row | nil
--   Gd.full(rec) -> the engine's whole Pokemon for a saved record (its stats, types, moves; the record untouched)
--   Gd.text(bank, id) ; Gd.personal(sp, form) -> the personal data's bytes ; the rest: src/gb/data.lua's header

--
-- Black and White's (src/gen5/data.lua) are these with what differs put over them: own = { gen, core (where the engine
-- keeps that game), SPECIES, MAX_MONEY, BANK (the message banks) }.

return function(H, own)
  local Gd = own and own.core and own or { gen = 4, core = "src.core.game4.", MAX_MONEY = 999999, SPECIES = 493,
    BANK = { species = 237, type = 735, move = 750, moveDesc = 749, ability = 720, abilityDesc = 722, nature = 34 } }
  Gd.FORM = 10000
  local BANK = Gd.BANK
  local engine = H.engine
  local floor, max, min = math.floor, math.max, math.min

  function Gd.cart()
    local g = H.game()
    return g and g.cart or nil
  end
  Gd.data = Gd.cart
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
    return nil
  end
  Gd.call = call

  -- (a file of the cart's as numbers: little-endian, from 0)
  function Gd.reader(bytes)
    local r = { size = #bytes }
    function r.sub(at, n) return bytes:sub(at + 1, at + n) end
    function r.u8(at) return (bytes:byte(at + 1)) end
    function r.u16(at) local a, b = bytes:byte(at + 1, at + 2) return a + b * 256 end
    function r.u32(at) local a, b, c, d = bytes:byte(at + 1, at + 4) return a + b * 256 + c * 65536 + d * 16777216 end
    function r.s16(at) local n = r.u16(at) return n >= 32768 and n - 65536 or n end
    function r.s32(at) local n = r.u32(at) return n >= 2147483648 and n - 4294967296 or n end
    return r
  end

  -- ------- the cart's words (kept per cart)
  local texts, textFor = nil, nil
  function Gd.text(bank, id)
    local cart = Gd.cart()
    if not cart then return nil end
    if textFor ~= cart then
      texts, textFor = call(engine("src.core.game4.Dialogue") and engine("src.core.game4.Dialogue").new, cart), cart
    end
    local got = texts and call(texts.message, texts, bank, id)
    return type(got) == "string" and got or nil
  end
  local function clean(d)
    d = tostring(d or ""):gsub("%-\n", ""):gsub("[\n\f\v\r]", " "):gsub("%s+", " ")
    -- (the cart's "$" is its Pokedollar sign)
    return (d:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%$", "₽"))
  end
  Gd.clean = clean
  -- a message broken into pages as the game does (Game4.say, Intro.lua: two lines, 216 across) -> [i] = true: page i
  -- begins with the line the one before ended with, moved up ; how many pages
  function Gd.rolls(text, font)
    local out, n, lines, up = {}, 0, 0, false
    for line, stop in (tostring(text):gsub("[\r\n\f]+$", "") .. "\r"):gmatch("([^\r\n\f]*)([\r\n\f])") do
      for _ = 1, #font:wrap(line, 216) do
        if lines == 2 then
          n = n + 1
          out[n], lines, up = up, 0, false
        end
        lines = lines + 1
      end
      if stop ~= "\n" then
        if lines > 0 then
          n = n + 1
          out[n] = up
        end
        up = stop == "\f" and lines > 0
        lines = up and 1 or 0
      end
    end
    return out, n
  end
  local titled, titler = {}, tostring
  function Gd.setTitler(fn) titler, titled = fn or tostring, {} end
  function Gd.title(text)
    text = tostring(text or "")
    local got = titled[text]
    if not got then
      got = titler(text)
      titled[text] = got
    end
    return got
  end

  -- ("SLOWPOKE Well": the cart writes a Pokemon in capitals inside a name in small letters)
  function Gd.placeCase(name)
    if not name:find("%l") then return name end
    return (name:gsub("(%u)(%u%u%u+)", function(a, b) return a .. b:lower() end))
  end

  -- ------- species
  local persons = {}
  function Gd.personal(sp, form)
    local F, cart = engine("src.core.game4.Forms"), Gd.cart()
    sp = tonumber(sp)
    if not (F and cart and Gd.def(sp)) then return nil end
    local at = F.index(sp, form)
    local got = persons[at]
    if got == nil then
      got = call(cart.member, cart, "a/0/0/2", at) or false
      persons[at] = got
    end
    return got or nil
  end
  local function Species() return engine(Gd.core .. "Species") end
  -- (one a mod added while the game runs: a real species with a number of its own)
  function Gd.added(sp)
    local S = Species()
    return S ~= nil and S.added ~= nil and S.added(sp) == true
  end
  function Gd.def(sp)
    sp = tonumber(sp)
    if not sp or sp < 1 or sp % 1 ~= 0 then return nil end
    return (sp <= Gd.SPECIES or Gd.added(sp)) and sp or nil
  end
  -- (the added ones, in the National Pokedex's order)
  function Gd.addedList()
    local S, cart = Species(), Gd.cart()
    return S and S.list and cart and call(S.list, cart) or {}
  end
  -- (the species whose Pokedex page it's on, and what the save's seen / caught lists call it)
  function Gd.page(sp)
    local S = Species()
    return S and S.page and call(S.page, sp) or sp
  end
  function Gd.split(sp)
    sp = tonumber(sp) or 0
    return sp % Gd.FORM, floor(sp / Gd.FORM)
  end
  function Gd.dex(sp)
    sp = Gd.def(sp)
    if not sp or sp <= Gd.SPECIES then return sp or 0 end
    return tonumber(call(Species().national, Gd.cart(), sp)) or sp
  end
  Gd.dexShown = Gd.dex
  local spNames = {}
  function Gd.speciesName(sp)
    local got = spNames[sp]
    if got then return got end
    local raw = Gd.def(sp) and Gd.text(BANK.species, tonumber(sp))
    if not raw or raw == "" then return "?" end
    got = Gd.title(raw)
    spNames[sp] = got
    return got
  end
  -- (the engine's API 3 names species by string ids made from the cart's own names, the same on every game: src/api3.lua)
  local ids, byId
  local function spell(text)
    text = text:gsub("\226\128\153", ""):gsub("'", ""):gsub("\195\169", "E"):gsub("\195\137", "E")
      :gsub("\226\153\128", "_F"):gsub("\226\153\130", "_M")
    return (text:upper():gsub("[^%w]+", "_"):gsub("^_+", ""):gsub("_+$", ""))
  end
  local function named()
    if byId and ids[1] then return end
    ids, byId = {}, {}
    for i = 1, Gd.SPECIES do
      local id = spell(Gd.text(BANK.species, i) or "")
      if id ~= "" then ids[i], byId[id] = id, i end
    end
  end
  local function records() return engine("src.mods.DSRecords") end
  local function gameData()
    local g = H.game()
    return g and g.data or nil
  end
  function Gd.speciesId(sp)
    sp = tonumber(sp)
    if sp and sp > Gd.SPECIES then
      local id = Gd.added(sp) and records() and call(records().id, sp, "species", Gd.gen, gameData())
      return type(id) == "string" and not tonumber(id) and id or nil
    end
    named()
    return ids[sp]
  end
  -- (a species' number: from its id, a number, or a number as text)
  function Gd.speciesNumber(id)
    local n = tonumber(id)
    if n or type(id) ~= "string" then return Gd.def(n) end
    named()
    return byId[id] or records() and Gd.def(call(records().number, id, "species", Gd.gen, gameData())) or nil
  end
  local list
  function Gd.species()
    if not list then
      list = {}
      for i = 1, Gd.SPECIES do list[i] = i end
    end
    return list
  end

  -- ------- a Pokemon (a saved record)
  Gd.eggName = nil
  function Gd.spOf(mon) return type(mon) == "table" and mon.species or nil end
  function Gd.isEgg(mon) return type(mon) == "table" and mon.egg ~= nil and mon.egg ~= false end
  function Gd.monName(mon)
    if type(mon) ~= "table" then return "?" end
    if Gd.isEgg(mon) then return Gd.eggName and Gd.eggName() or "Egg" end
    if type(mon.nickname) == "string" and mon.nickname ~= "" then return mon.nickname end
    return Gd.speciesName(Gd.spOf(mon))
  end
  -- (the engine's reader fills in the record's PP as it goes: a copy for it)
  function Gd.full(rec)
    local R, cart = engine("src.core.game4.battle.Roster"), Gd.cart()
    if not (R and cart and type(rec) == "table" and Gd.def(rec.species)) then return nil end
    local copy = {}
    for k, v in pairs(rec) do copy[k] = v end
    copy.pp = {}
    for k, v in pairs(type(rec.pp) == "table" and rec.pp or {}) do copy.pp[k] = v end
    return call(R.mon, cart, copy)
  end
  function Gd.level(mon) return tonumber(mon and mon.level) or 1 end
  function Gd.nature(mon) return (tonumber(mon and mon.pid) or 0) % 25 end
  function Gd.ability(mon)
    local full = Gd.full(mon)
    return full and tonumber(full.ability)
  end
  function Gd.maxHp(mon)
    if type(mon) ~= "table" then return 0 end
    local m = tonumber(mon.maxHp)
    if m and m > 0 then return m end
    local f = Gd.full(mon)
    return f and tonumber(f.maxHp) or 0
  end
  -- (none kept: whole, as the engine reads one out of a box)
  function Gd.hp(mon)
    if type(mon) ~= "table" then return 0 end
    return tonumber(mon.hp) or Gd.maxHp(mon)
  end
  function Gd.shiny(mon)
    if type(mon) ~= "table" or Gd.isEgg(mon) then return false end
    -- (a picture asked for with no Pokemon behind it: the shared models' own word for it)
    if mon.isShiny ~= nil then return mon.isShiny == true end
    local S = engine("src.core.game4.battle.Shiny")
    return call(S and S.of, H.session(), mon) == true
  end
  function Gd.female(mon)
    if type(mon) ~= "table" then return false end
    if mon.gender ~= nil then return mon.gender == 1 or mon.gender == "female" end
    return Gd.gender(mon) == "F"
  end
  function Gd.gender(mon)
    if type(mon) ~= "table" or Gd.isEgg(mon) then return nil end
    local g = mon.gender
    if g == nil and mon.pid then
      local I = engine("src.core.game4.Identity")
      g = call(I and I.gender, Gd.cart(), mon.species, mon.pid)
    end
    if g == 0 or g == "male" then return "M" end
    if g == 1 or g == "female" then return "F" end
    return nil
  end

  -- ------- types (the numbers are Gen 3's; their words WoobOS's: Gd.typeWord, src/gen4/main.lua)
  Gd.typeWord, Gd.wordsCode = nil, nil
  local typesOf, typesIn = {}, nil
  function Gd.typeId(t) return tonumber(t) or 0 end     -- (the cart's own number -> Gen 3's)
  function Gd.typeName(t)
    t = tonumber(t) or 0
    return Gd.typeWord and Gd.typeWord(t) or Gd.title(Gd.text(BANK.type, t) or "?")
  end
  function Gd.typesOf(sp, form)
    local code = Gd.wordsCode and Gd.wordsCode() or nil
    if code ~= typesIn then typesOf, typesIn = {}, code end
    local key = (tonumber(sp) or 0) + Gd.FORM * (tonumber(form) or 0)
    local got = typesOf[key]
    if got then return got end
    got = {}
    local d = Gd.personal(sp, form)
    if not d then return got end
    local a, b = Gd.typeId(d:byte(7)), Gd.typeId(d:byte(8))
    got[1] = { id = a, name = Gd.typeName(a) }
    if b ~= a then got[2] = { id = b, name = Gd.typeName(b) } end
    typesOf[key] = got
    return got
  end

  -- ------- moves
  function Gd.moveName(id)
    local n = tonumber(id) and Gd.text(BANK.move, tonumber(id))
    return n and n ~= "" and n or "?"
  end
  local moves = {}
  function Gd.move(id)
    id = tonumber(id)
    if not id then return nil end
    local got = moves[id]
    if got == nil then
      local R = engine("src.core.game4.battle.Rules")
      got = call(R and R.move, Gd.cart(), id, {}) or false
      moves[id] = got
    end
    return got or nil
  end
  function Gd.moveDesc(id) return clean(Gd.text(BANK.moveDesc, tonumber(id) or 0)) end

  -- ------- items
  local ID = { MASTER_BALL = 1, ULTRA_BALL = 2, GREAT_BALL = 3, POKE_BALL = 4, NET_BALL = 6, DIVE_BALL = 7, NEST_BALL = 8,
    REPEAT_BALL = 9, TIMER_BALL = 10, LUXURY_BALL = 11, PREMIER_BALL = 12, DUSK_BALL = 13, HEAL_BALL = 14, QUICK_BALL = 15,
    POTION = 17, ANTIDOTE = 18, BURN_HEAL = 19, ICE_HEAL = 20, AWAKENING = 21, PARLYZ_HEAL = 22, FULL_RESTORE = 23,
    MAX_POTION = 24, HYPER_POTION = 25, SUPER_POTION = 26, FULL_HEAL = 27, REVIVE = 28, MAX_REVIVE = 29, FRESH_WATER = 30,
    SODA_POP = 31, LEMONADE = 32, MOOMOO_MILK = 33, ETHER = 38, MAX_ETHER = 39, ELIXIR = 40, MAX_ELIXIR = 41,
    SACRED_ASH = 44, HP_UP = 45, PROTEIN = 46, IRON = 47, CARBOS = 48, CALCIUM = 49, RARE_CANDY = 50, PP_UP = 51,
    ZINC = 52, PP_MAX = 53, GUARD_SPEC = 55, DIRE_HIT = 56, X_ATTACK = 57, X_DEFEND = 58, X_SPEED = 59, X_ACCURACY = 60,
    X_SPECIAL = 61, X_SP_DEF = 62, POKE_DOLL = 63, SUPER_REPEL = 76, MAX_REPEL = 77, ESCAPE_ROPE = 78, REPEL = 79,
    SUN_STONE = 80, MOON_STONE = 81, FIRE_STONE = 82, THUNDER_STONE = 83, WATER_STONE = 84, LEAF_STONE = 85,
    TINY_MUSHROOM = 86, BIG_MUSHROOM = 87, PEARL = 88, BIG_PEARL = 89, STARDUST = 90, STAR_PIECE = 91, NUGGET = 92,
    HEART_SCALE = 93, RARE_BONE = 106, SHINY_STONE = 107, DUSK_STONE = 108, DAWN_STONE = 109, GRISEOUS_ORB = 112,
    CHERI_BERRY = 149, SITRUS_BERRY = 158, BRIGHT_POWDER = 213, MACHO_BRACE = 215, EXP_SHARE = 216, QUICK_CLAW = 217,
    CHOICE_BAND = 220, KINGS_ROCK = 221, AMULET_COIN = 223, EVERSTONE = 229, FOCUS_BAND = 230, LUCKY_EGG = 231,
    SCOPE_LENS = 232, METAL_COAT = 233, LEFTOVERS = 234, SHELL_BELL = 253, LIFE_ORB = 270, FOCUS_SASH = 275,
    CHOICE_SCARF = 287, CHOICE_SPECS = 297 }
  Gd.ID = ID
  local keys = {}
  function Gd.key(n)
    n = tonumber(n)
    if not n or n <= 0 then return nil end
    local k = keys[n]
    if not k then
      k = "I" .. n
      keys[n] = k
    end
    return k
  end
  function Gd.num(id)
    if type(id) ~= "string" then return nil end
    return tonumber(id:match("^I(%d+)$"))
  end
  local function Inv() return engine("src.core.game4.Inventory") end
  Gd.inventory = Inv
  -- (a row per item, made once: { id, num, pocket (1..8), name, price, kept (never tossed or sold), move })
  local items = {}
  function Gd.item(id)
    local got = items[id]
    if got ~= nil then return got or nil end
    local I, cart, n = Inv(), Gd.cart(), Gd.num(id)
    if not (I and cart) then return nil end
    got = false
    local L = engine("src.core.game4.ItemList")
    local pocket = n and (n <= 536 or L and L.added and L.added(n)) and call(I.pocket, n)
    local name = pocket and call(I.name, cart, n)
    if name and name ~= "" and name ~= "???" then
      got = { id = id, num = n, pocket = pocket, raw = name, price = tonumber(call(I.price, cart, n)) or 0,
              kept = call(I.kept, cart, n) == true, move = call(I.move, n) or nil, hm = call(I.hidden, n) == true }
    end
    items[id] = got
    return got or nil
  end
  function Gd.isHm(id)
    local it = Gd.item(id)
    return it ~= nil and it.hm == true
  end
  function Gd.tmMove(id)
    local it = Gd.item(id)
    return it and it.move or nil
  end
  -- (a machine names the move it teaches, as on the other games: "TM13 Ice Beam")
  function Gd.itemName(id)
    local it = Gd.item(id)
    if not it then return "?" end
    if not it.name then it.name = it.move and (it.raw .. " " .. Gd.moveName(it.move)) or it.raw end
    return it.name
  end
  function Gd.itemDesc(id)
    local it = Gd.item(id)
    if not it then return "" end
    if not it.desc then it.desc = clean(call(Inv().description, Gd.cart(), it.num)) end
    return it.desc
  end

  -- ------- money and Badges
  function Gd.money(s) return s and tonumber(s.money) or 0 end
  function Gd.setMoney(s, n)
    if s then s.money = max(0, min(Gd.MAX_MONEY, floor(tonumber(n) or 0))) end
  end
  function Gd.addMoney(s, n)
    local before = Gd.money(s)
    Gd.setMoney(s, before + n)
    return Gd.money(s) - before
  end
  function Gd.badges(s) return s and tonumber(s.badges) or 0 end

  -- (another cart, or its words changed)
  function Gd.forget()
    persons, spNames, typesOf, moves, items, textFor = {}, {}, {}, {}, {}, nil
  end
  return Gd
end
