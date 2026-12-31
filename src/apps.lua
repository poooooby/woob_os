-- The apps on the desktop: a registry other mods can add to (mod.exports.apps), and the built-in
-- ones: Oak's PC and Hall of Fame open the game's own PC screens; Boxes, Items, Mail, Mart and
-- Settings are our own windows, as is Decorate (Ruby / Sapphire / Emerald, the bedroom).
--
--   A = Apps(deps)   deps: boxes / items / mail / mart / gts / auction / slots / map / phone / condition / settings =
--                    window(ctx, env) makers ; phoneAvailable(ctx) / conditionAvailable(ctx) ;
--                    auctionBadge(ctx) / gtsBadge(ctx) -> n ; decorate = a window(ctx, env)
--                    maker. Built-ins name themselves with labelKey (a lang/*.lua key)
--   A.register(app) -> true | false, why    app = {
--       id       unique string
--       label    under its icon (short: about 10 letters) ; labelKey: a word of lang/*.lua instead
--       glyph    the icon's picture: a name from src/icons.lua's set (A.icons()), one of the built-in
--                apps' own (BUILT_IN below), or a function(K, cx, cy, size, a) drawing it (window
--                pixels, white on the tile)
--       color    { r, g, b } 0..255: the tile's colour (nil: grey)
--       order    sorts the apps (lower first; built-ins 10..90)
--       dock     true: in the dock, not the home grid
--       pad      false: not on WoobPad (Log Off: the pad is put away, not logged off)
--       removable true: the App Store can take it off the home screen (WoobOS's extras; every other
--                mod's app, which main.lua's exports mark) ; fromMod true: another mod's
--       tagline, description, by   the App Store's words (taglineKey / descKey: lang/*.lua keys instead)
--       badge(ctx) -> n   a count on the icon's corner (read once a second; nil / 0: none)
--       available(ctx) -> bool   (nil: always)
--       open(ctx)                ctx below; an app ends with ctx.finish / ctx.done / its own screen
--       window(ctx, env) -> win  instead of open: a window in the desktop's screen (src/desktop.lua)
--                win = { title, draw(body, clock, portrait), input(input, nav) -> handled,
--                        tap(arg, x, y), scroll(dyUnits, x, y), hints() -> { { key, words } }, close(),
--                        pointer(phase, x, y) (units; takes presses, moves, hover and releases itself,
--                        -> true for a release it used), pad = true (the shelf's pad lit) }
--                draw adds its hits as K.addHit(rect, "win", arg); nav = { up, down, left, right }
--                (repeating); env = { K, session(), se(name), now(), itemIcon(id, x, y, size),
--                monIcon(species, x, y, size), inv, mb, mart, amount(n, x, y, size, c, measure)
--                (money with the game's sign -> its width) } }
--   A.list(ctx) -> the available apps, sorted, without the removed ones ; A.byId(id)
--   A.catalog(ctx) -> the removable apps available here, installed or not (the App Store's) ;
--   A.isInstalled(id) ; A.setInstalled(id, on) -> true when it changed (deps.removed() -> the removed
--   ids, comma-separated ; deps.saveRemoved(text))
--
--   ctx (handed by the desktop): session ; mode ("select": a Pokémon Center PC's menu, "bedroom":
--   the player's own PC, "pad": WoobPad, anywhere) ; family ("frlg" | "rse") ; row(id) -> the PC menu's row index for one of
--   the game's own rows ("storage", "player", "oak", "hall", "quit") or nil ; finish(result) hands
--   a row back to the game's PC script and closes the desktop ; done() closes the desktop as
--   cancelled ; over(open) opens one of the game's screens over the desktop (open(onClose)), the
--   desktop back when it closes ; original(opts) the same for the game's own PC menu
--   (pc_menu.show) ; sheet(kind) shows one of the desktop's sheets ("about", "logoff")

return function(deps)
  deps = deps or {}
  local A = { apps = {} }
  local byId = {}
  local Icons = deps.icons
  -- (the pictures only the built-in apps draw, in src/desktop.lua)
  local BUILT_IN = { ball = true, mail = true, cart = true, rocket = true, slots = true, globe = true, map = true,
                     phone = true, radar = true, ribbon = true, gamepad = true, home = true, trophy = true,
                     dex = true, power = true, logo = true, gear = true, radio = true }

  local function badGlyph(g)
    if type(g) == "function" then return nil end
    if type(g) ~= "string" then return "no glyph" end
    if BUILT_IN[g] or not Icons or Icons.has(g) then return nil end
    return "no icon called " .. g
  end
  -- the colour as the tile will use it, or nil and why
  local function tileColor(c)
    if c == nil then return { 120, 130, 150 } end
    local isT = type(c) == "table"
    local r, g, b = isT and tonumber(c[1]), isT and tonumber(c[2]), isT and tonumber(c[3])
    if not (r and g and b) then return nil, "color must be { r, g, b }" end
    local top = math.max(r, g, b)
    if top > 255 or math.min(r, g, b) < 0 or (top > 0 and top <= 1) then return nil, "color must be 0..255" end
    return { r, g, b }
  end

  -- the names an app can choose its picture from (a copy)
  function A.icons()
    local out = {}
    for i, name in ipairs(Icons and Icons.NAMES or out) do out[i] = name end
    return out
  end

  function A.register(app)
    if type(app) ~= "table" or type(app.id) ~= "string" or app.id == "" then return false, "no id" end
    if type(app.open) ~= "function" and type(app.window) ~= "function" then return false, "no open()" end
    if byId[app.id] then return false, "an app " .. app.id .. " is already registered" end
    local bad = badGlyph(app.glyph)
    if bad then return false, app.id .. ": " .. bad end
    local tile, why = tileColor(app.color)
    if not tile then return false, app.id .. ": " .. why end
    app.color = tile
    app.label = tostring(app.label or app.id)
    app.order = tonumber(app.order) or 50
    byId[app.id] = app
    A.apps[#A.apps + 1] = app
    table.sort(A.apps, function(a, b)
      if a.order ~= b.order then return a.order < b.order end
      return a.id < b.id
    end)
    return true
  end
  function A.byId(id) return byId[id] end

  -- ------- what the App Store has taken off the home screen (ids, kept with the arrangement)
  local removedText, removedSet = nil, {}
  local keptHere = ""   -- (no Settings: this run only)
  local function removed()
    local text = deps.removed and deps.removed() or keptHere
    if text ~= removedText then
      removedText, removedSet = text, {}
      for id in tostring(text):gmatch("[^,]+") do removedSet[id] = true end
    end
    return removedSet
  end
  function A.isInstalled(id)
    local app = byId[id]
    return app ~= nil and not (app.removable and removed()[id])
  end
  function A.setInstalled(id, on)
    local app = byId[id]
    if not (app and app.removable) or A.isInstalled(id) == (on == true) then return false end
    local ids = {}
    for other in pairs(removed()) do
      if other ~= id then ids[#ids + 1] = other end
    end
    if not on then ids[#ids + 1] = id end
    table.sort(ids)
    local text = table.concat(ids, ",")
    if deps.saveRemoved then deps.saveRemoved(text) else keptHere = text end
    return true
  end

  local function shownHere(app, ctx)
    local ok, yes = true, not (ctx and ctx.mode == "pad" and app.pad == false)
    if yes and app.available then ok, yes = pcall(app.available, ctx) end
    return ok and yes
  end
  -- (these only once yes(ctx): the DS games, before the story is ready for what they give)
  -- A.held(id, ctx): held now, so a notification's tap doesn't open it either
  local holds = {}
  function A.held(id, ctx)
    local yes = holds[id]
    return yes ~= nil and not yes(ctx)
  end
  function A.hold(ids, yes)
    for _, id in ipairs(ids) do
      local app = byId[id]
      if app then
        holds[id] = yes
        local was = app.available
        app.available = function(ctx) return yes(ctx) and (was == nil or was(ctx)) end
      end
    end
  end
  -- the apps this PC shows (a list made per opening, not per frame; WoobPad leaves out pad = false)
  function A.list(ctx)
    local out = {}
    for _, app in ipairs(A.apps) do
      if A.isInstalled(app.id) and shownHere(app, ctx) then out[#out + 1] = app end
    end
    return out
  end
  function A.catalog(ctx)
    local out = {}
    for _, app in ipairs(A.apps) do
      if app.removable and shownHere(app, ctx) then out[#out + 1] = app end
    end
    return out
  end

  -- ------- the built-ins

  local function hasRow(id) return function(ctx) return ctx.mode == "select" and ctx.row(id) ~= nil end end
  local function toRow(id) return function(ctx) ctx.finish(ctx.row(id)) end end

  -- the Pokémon Storage System (SOMEONE'S / BILL'S / LANETTE'S PC): our own window, the party and
  -- every box; the game's own screens when it can't be made
  A.register({ id = "storage", labelKey = "app.storage", label = "Boxes",
               glyph = "ball", color = { 226, 70, 72 }, order = 10, dock = true,
               available = function(ctx)
                 -- (on WoobPad: our window, there's no PC script to hand a row)
                 if ctx.mode == "pad" then return deps.boxes ~= nil end
                 return ctx.mode == "select" and ctx.row("storage") ~= nil
               end, window = deps.boxes,
               open = not deps.boxes and (deps.openBoxes or toRow("storage")) or nil })
  -- the player's PC, our own: item storage (PC | Bag) and the mailbox (an inbox)
  if deps.items then
    A.register({ id = "items", labelKey = "app.items", label = "Items",
                 glyph = "bag", color = { 74, 150, 236 }, order = 20, dock = true,
                 window = deps.items })
  end
  if deps.mail then
    A.register({ id = "mail", labelKey = "app.mail", label = "Mail",
                 glyph = "mail", color = { 64, 178, 236 }, order = 25, dock = true,
                 window = deps.mail })
  end
  -- the Mart: the Poké Mart's goods into the Bag (more with each Gym Badge), the Bag's items sold
  if deps.mart then
    A.register({ id = "mart", labelKey = "app.mart", label = "Mart",
                 glyph = "cart", color = { 72, 190, 120 }, order = 27, removable = true,
                 taglineKey = "store.tag.mart", descKey = "store.desc.mart",
                 window = deps.mart })
  end
  -- GTS: the Global Trade Station and Wonder Trade, with trainers from around the world (a count on
  -- its icon: a deposit traded, waiting to be collected)
  if deps.gts then
    A.register({ id = "gts", labelKey = "app.gts", label = "GTS",
                 glyph = "globe", color = { 30, 120, 220 }, order = 26, removable = true,
                 taglineKey = "store.tag.gts", descKey = "store.desc.gts",
                 window = deps.gts, badge = deps.gtsBadge })
  end
  -- R-Bay: Team Rocket's auctions for Pokémon (a count on its icon: ended auctions not looked at)
  if deps.auction then
    A.register({ id = "auction", labelKey = "app.auction", label = "R-Bay",
                 glyph = "rocket", color = { 196, 30, 44 }, order = 28, removable = true,
                 taglineKey = "store.tag.auction", descKey = "store.desc.auction",
                 window = deps.auction, badge = deps.auctionBadge })
  end
  -- Rocket Slots: a slot machine played with money, and a prize corner for its tickets
  if deps.slots then
    A.register({ id = "slots", labelKey = "app.slots", label = "Slots",
                 glyph = "slots", color = { 232, 168, 32 }, order = 29, removable = true,
                 taglineKey = "store.tag.slots", descKey = "store.desc.slots",
                 window = deps.slots })
  end
  -- the Bank: money kept beside the wallet, and what the full wallet can't take
  if deps.bank then
    A.register({ id = "bank", labelKey = "app.bank", label = "Bank",
                 glyph = "pokedollar", color = { 22, 128, 98 }, order = 27.5, removable = true,
                 taglineKey = "store.tag.bank", descKey = "store.desc.bank",
                 window = deps.bank })
  end
  -- Errands: teams sent on jobs in real time, back with money, items and EXP (a count on its icon:
  -- teams back, waiting to be collected)
  if deps.errands then
    A.register({ id = "errands", labelKey = "app.errands", label = "Errands",
                 glyph = "shoes", color = { 0, 150, 136 }, order = 29.2, removable = true,
                 taglineKey = "store.tag.errands", descKey = "store.desc.errands",
                 window = deps.errands, badge = deps.errandsBadge })
  end
  -- News: the day's stories, read by the WoobOS News anchor (today's swarm, the region, you)
  if deps.news then
    A.register({ id = "news", labelKey = "app.news", label = "News",
                 glyph = "mic", color = { 230, 40, 50 }, order = 29.6, removable = true,
                 taglineKey = "store.tag.news", descKey = "store.desc.news",
                 window = deps.news })
  end
  -- Challenges: the week's five goals from real play, paid in money and items (a count on its icon:
  -- rewards waiting)
  if deps.challenges then
    A.register({ id = "challenges", labelKey = "app.challenges", label = "Challenges",
                 glyph = "medal", color = { 255, 159, 10 }, order = 29.4, removable = true,
                 taglineKey = "store.tag.challenges", descKey = "store.desc.challenges",
                 window = deps.challenges, badge = deps.challengesBadge })
  end
  -- Map: the region in 3D, made from the game's own Town Map (Fly from it, outdoors)
  if deps.map then
    A.register({ id = "map", labelKey = "app.map", label = "Map",
                 glyph = "map", color = { 46, 170, 120 }, order = 24,
                 window = deps.map })
  end
  -- the PokéNav's (Ruby / Sapphire / Emerald, once the game has given them): the Phone (Match Call's
  -- contacts, or Trainer's Eyes') and Condition (the contest conditions, Pokéblocks)
  if deps.phone then
    A.register({ id = "phone", labelKey = "app.phone", label = "Phone",
                 glyph = "phone", color = { 52, 199, 89 }, order = 31,
                 available = function(ctx) return not deps.phoneAvailable or deps.phoneAvailable(ctx) end,
                 window = deps.phone })
  end
  if deps.condition then
    A.register({ id = "condition", labelKey = "app.condition", label = "Condition",
                 glyph = "radar", color = { 255, 92, 160 }, order = 32,
                 available = function(ctx) return not deps.conditionAvailable or deps.conditionAvailable(ctx) end,
                 window = deps.condition })
  end
  if deps.ribbons then
    A.register({ id = "ribbons", labelKey = "app.ribbons", label = "Ribbons",
                 glyph = "ribbon", color = { 226, 76, 112 }, order = 32.5,
                 available = function(ctx) return not deps.ribbonsAvailable or deps.ribbonsAvailable(ctx) end,
                 window = deps.ribbons })
  end
  -- the PC Games mod's games, in a window, when it's installed
  if deps.pcgames then
    A.register({ id = "pcgames", labelKey = "app.pcgames", label = "PC Games",
                 glyph = "gamepad", color = { 104, 86, 214 }, order = 35, removable = true, by = "PC Games",
                 taglineKey = "store.tag.pcgames", descKey = "store.desc.pcgames",
                 available = deps.pcgamesAvailable, window = deps.pcgames })
  end
  -- the bedroom's decorations (Ruby / Sapphire / Emerald): our catalogue, the game's cursor to place one
  if deps.decorate then
    A.register({ id = "decorate", labelKey = "app.decorate", label = "Decorate",
                 glyph = "home", color = { 156, 112, 220 }, order = 50,
                 available = function(ctx) return ctx.mode == "bedroom" and ctx.family == "rse" end,
                 window = deps.decorate })
  end
  -- the Pokédex (every game, once the game has given it): ours, the dex as a modern app
  if deps.pokedex then
    A.register({ id = "pokedex", labelKey = "app.pokedex", label = "Pokédex",
                 glyph = "dex", color = { 230, 64, 58 }, order = 29,
                 available = function(ctx) return not deps.pokedexAvailable or deps.pokedexAvailable(ctx) end,
                 window = deps.pokedex })
  end
  -- (deps.oakKey: another professor's; deps.oakRow: the PC has no row to ask, deps.oakAvailable says)
  A.register({ id = "oak", labelKey = deps.oakKey or "app.oak", label = "Oak's PC",
               glyph = "dex", color = { 232, 120, 64 }, order = 30,
               available = function(ctx)
                 return hasRow("oak")(ctx) or ((ctx.mode == "pad" or deps.oakRow == false) and deps.oakAvailable ~= nil and deps.oakAvailable(ctx))
               end,
               window = deps.oak, open = not deps.oak and toRow("oak") or nil })
  A.register({ id = "hall", labelKey = "app.hall", label = "Hall of Fame",
               glyph = "trophy", color = { 236, 176, 48 }, order = 40,
               available = function(ctx)
                 return hasRow("hall")(ctx) or (deps.hallTeams ~= nil and deps.hallTeams(ctx) > 0)
               end,
               window = deps.hall, open = not deps.hall and toRow("hall") or nil })
  -- the App Store: the removable apps, to add to the home screen or take off it
  if deps.store then
    A.register({ id = "store", labelKey = "app.store", label = "App Store", glyph = "appstore",
                 color = { 10, 132, 255 }, order = 69, window = deps.store })
  end
  if deps.settings then
    A.register({ id = "settings", labelKey = "app.settings", label = "Settings", glyph = "gear",
                 color = { 132, 140, 158 }, order = 70, window = deps.settings })
  end
  A.register({ id = "logoff", labelKey = "app.logoff", label = "Log Off",
               glyph = "power", color = { 120, 128, 146 }, order = 90, dock = true, pad = false,
               open = function(ctx) ctx.sheet("logoff") end })

  return A
end
