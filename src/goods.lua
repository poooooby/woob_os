-- What's behind the answers of a field question that sells something (the Berry Powder man's medicine, the Game Corners'
-- prizes, the vending machines, the glass workshop, the shard collector): each row's item, decoration or Pokémon, so that
-- the dialogue boxes' counter can show its picture and say what it does. Ruby to LeafGreen.
--
--   Gs = goods(engine, deps)   deps: T (src/i18n.lua) ; nameOf(itemId, info) ; inBag(itemId) -> how many
--   Gs.of(game, list, id, rows) -> the goods of the cart's list `id` (list: an open scrolling list ; else a multichoice) |
--       nil: not one of them. rows[i] = { price = a number | nil } the answers as the game has them, in order.
--       goods[i] = { item | decor | species, name, desc, c = { r, g, b }, has, own (an item: how many, in words: Gs.count()) }
--       A list is known by its number, how many answers it has and their prices: one another mod changed is no goods
--   Gs.count(goods) ; Gs.forget()

-- colours: a remedy's, a drink's, a held item's, a machine's, by what they are
local HERB, ROOT, LEAF, LIFE = { 120, 96, 190 }, { 196, 120, 60 }, { 70, 140, 110 }, { 60, 150, 90 }
local RED, GREY, SKY, GOLD = { 210, 84, 84 }, { 110, 120, 150 }, { 60, 150, 190 }, { 200, 150, 60 }
local OLIVE, ROSE, BLUE, VIOLET = { 110, 150, 80 }, { 200, 90, 130 }, { 78, 108, 206 }, { 128, 92, 200 }

local function item(id, price, c) return { item = id, price = price, c = c } end
local function mon(nat, price, c) return { nat = nat, price = price, c = c } end
local function decor(id, price, c) return { decor = id, price = price, c = c } end

local BIKE = { item(360, 1000000, RED) }
local DRINKS = { item(26, 200, SKY), item(27, 300, RED), item(28, 350, GOLD) }
local POWDER = { item(30, 50, HERB), item(31, 80, ROOT), item(32, 50, LEAF), item(33, 300, LIFE), item(64, 1000, RED),
  item(65, 1000, GREY), item(66, 1000, SKY), item(67, 1000, GOLD), item(70, 1000, OLIVE), item(63, 1000, ROSE), item(69, 3000, BLUE) }
local HELD = { item(194, 800, GREY), item(205, 1000, LIFE), item(215, 1000, RED), item(209, 1000, BLUE), item(40, 1600, GOLD) }
local MACHINES_KANTO = { item(301, 4000, SKY), item(311, 3500, GREY), item(312, 4000, GOLD), item(318, 4500, VIOLET), item(323, 4000, RED) }
local MACHINES_HOENN = { item(320, 1500, GREY), item(317, 3500, VIOLET), item(323, 4000, RED), item(312, 4000, GOLD), item(301, 4000, SKY) }
local PRIZES_RED = { mon(63, 180, GOLD), mon(35, 500, ROSE), mon(147, 2800, BLUE), mon(123, 5500, OLIVE), mon(137, 9999, ROSE) }
local PRIZES_GREEN = { mon(63, 120, GOLD), mon(35, 750, ROSE), mon(127, 2500, ROOT), mon(147, 4600, BLUE), mon(137, 6500, ROSE) }
local GLASS = { item(39, nil, BLUE), item(40, nil, GOLD), item(41, nil, RED), item(43, nil, GREY), item(42, nil, { 70, 74, 92 }),
  decor(13, nil, SKY), decor(6, nil, SKY) }
local DOLLS = { decor(88, 1000, LIFE), decor(89, 1000, ROOT), decor(90, 1000, BLUE) }
local SHARDS = { item(48, nil, RED), item(50, nil, GOLD), item(49, nil, BLUE), item(51, nil, LIFE) }

local KANTO = { multi = { [13] = BIKE, [14] = PRIZES_RED, [26] = DRINKS, [30] = MACHINES_KANTO, [41] = HELD }, list = { [5] = POWDER } }
local HOENN = { multi = { [42] = DRINKS, [47] = GLASS, [48] = DOLLS, [55] = MACHINES_HOENN, [72] = SHARDS }, list = {} }
local CARTS = {
  firered = KANTO, ruby = HOENN, sapphire = HOENN,
  leafgreen = { multi = setmetatable({ [14] = PRIZES_GREEN }, { __index = KANTO.multi }), list = KANTO.list },
  emerald = { multi = HOENN.multi, list = { [1] = GLASS, [7] = POWDER } },
}

return function(engine, deps)
  local Gs = { CARTS = CARTS }
  local T = deps.T
  local titled, told = T and T.titled or tostring, T and T.told or tostring
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
  end

  local function describe(e)
    if e.item then
      local I = engine("src.core.game3.items_data")
      local info = call(I and I.info, e.item)
      if type(info) ~= "table" then return nil end
      return { item = e.item, name = deps.nameOf and deps.nameOf(e.item, info) or titled(info.name), desc = told(info.description), c = e.c }
    elseif e.decor then
      local D = engine("src.core.game3.rse.decoration_inventory")
      local info = call(D and D.info, e.decor)
      if type(info) ~= "table" then return nil end
      return { decor = e.decor, name = titled(info.name), desc = told(info.description), c = e.c }
    end
    local P = engine("src.core.game3.pokemon")
    local sp = tonumber(call(P and P.speciesFromNational, e.nat))
    if not sp then return nil end
    return { species = sp, name = titled(call(P.name, sp)), desc = "", c = e.c }
  end

  local kept = {}
  function Gs.of(game, list, id, rows)
    local cart = CARTS[game]
    local from = cart and cart[list and "list" or "multi"][tonumber(id) or -1]
    -- (the last answer is the way out)
    if not from or #rows ~= #from + 1 then return nil end
    for i = 1, #from do
      if from[i].price and rows[i].price ~= from[i].price then return nil end
    end
    local code = T and T.code and T.code()
    local got = kept[from]
    if not got or got.code ~= code then
      got = { code = code }
      for i = 1, #from do
        local g = describe(from[i])
        if not g then return nil end
        got[i] = g
      end
      kept[from] = got
    end
    Gs.count(got)
    return got
  end
  function Gs.count(goods)
    for i = 1, #goods do
      local g = goods[i]
      if g.item then
        local n = tonumber(call(deps.inBag, g.item)) or 0
        if n ~= g.has or not g.own then g.has, g.own = n, T and T.f and T.f("mart.inBag", n) or tostring(n) end
      end
    end
  end
  function Gs.forget() kept = {} end
  return Gs
end
