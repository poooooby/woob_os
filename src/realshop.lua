-- The real shops on FireRed / LeafGreen / Ruby / Sapphire / Emerald: every shop counter's `pokemart` (and
-- Ruby / Sapphire / Emerald's `pokemartdecoration`) opens the game's shop screen through
-- src.ui.game3.shop_menu's show(opts) (opts: items, session, onClose; the VM waits until onClose). That
-- show is wrapped once per process (ShopMenu.__woobOs, as the PC's); with the Real Shops option on, our
-- Mart opens full screen instead (Sh.openFull, the window in shop mode with the shop's own model,
-- src/shop.lua): that counter's goods at its prices, bought as the game's own shop buys them -- the Bag's
-- room, the money; Ruby / Sapphire / Emerald's Premier Ball with ten Poké Balls, its "shopped" game stat,
-- the TV's Smart Shopper (the purchases told on the way out, as the game's quit does), Slateport's half
-- price while the PokéNews says so, the decoration shops one at a time into the PC's decorations;
-- FireRed / LeafGreen's quest log. Only a counter's own shop (the script's `pokemart`): a shop another mod opens
-- itself (Diamond Digging's fossil trader, paid in its spheres) stays the game's. The goods are the list the
-- game's own screen would get, after every other mod's wrap of show has had its say (one may add its own
-- goods: Diamond Digging's Mining Tools): the call goes on down and is caught where the game's screen would be
-- pushed (Stack.push stood in for, the screen's fields put back); a chain that never gets there is another
-- mod's own screen, left to it. A key item is one at a time and sold out while the Bag holds it. Selling is
-- the Mart app's own (half price, nothing important). The
-- counter's place and floor name it (the map's section, as the name popup has it), and its look is
-- src/shop_themes.lua's for that place and its goods. opts.onClose() exactly once when it closes;
-- anything failing: the game's own shop.
--
--   Rs = realshop(engine, deps)   deps: Sh (the shell: openFull) ; base (env.mart) ; T ; on() -> the option ;
--                                 place(mapId) -> a map's name (the save menu's) ;
--                                 clerk() -> the Mart clerk's sprite (env.clerk) ; log(fmt, ...)
--   Rs.wrap() (at game.ready) ; Rs.open(opts) -> true when ours opened (the wrap's, and the tests')
--   Rs.make(opts) -> the shop's model (src/shop.lua) or nil

return function(engine, deps)
  local told = deps and deps.T and deps.T.told or function(s) return tostring(s or "") end
  local Rs = {}
  local makeShop = deps.makeShop
  local Th = deps.themes

  local function session() local R = engine("src.core.game3.runtime"); return R and R.getSession and R.getSession() end
  local function family()
    local Profile = engine("src.core.game3.profile")
    local ok, P = pcall(Profile and Profile.forSession or error, session())
    return ok and type(P) == "table" and P.family or "frlg", ok and P and tostring(P.id or "") or ""
  end
  local function const(s, kind, name)
    local Constants, Profile = engine("src.core.game3.constants"), engine("src.core.game3.profile")
    local ok, id = pcall(function() return Constants.of(Profile.forSession(s).id):id(kind, name) end)
    return ok and id or nil
  end

  -- an item's constant as a name ("SUPER POTION"): what a shelf holds is told by it, not by the item's own
  -- name, which a translation mod changes; nil: a mod's item
  local function constName(s, id)
    local Constants, Profile = engine("src.core.game3.constants"), engine("src.core.game3.profile")
    local ok, name = pcall(function() return Constants.of(Profile.forSession(s).id).items.byId.ITEM_[tonumber(id)] end)
    return ok and type(name) == "string" and (name:gsub("^ITEM_", ""):gsub("_", " ")) or nil
  end

  -- "CELADON CITY" -> "Celadon City" (the game's capitals as a name)
  local function titled(s)
    s = tostring(s or ""):gsub("{[^}]*}", "")
    return deps.T and deps.T.titled and deps.T.titled(s) or s
  end

  -- where the counter is: the map's id, its place's name, the floor
  local function where()
    local Map = engine("src.core.game3.map")
    local def = Map and Map.currentDef and Map.currentDef() or nil
    local mapId = tostring(def and (def.id or def.name) or (Map and Map.current) or "")
    local secId = def and (def.regionMapSectionId or def.region_map_section_id or def.mapsec)
    local floorNum = def and tonumber(def.floorNum or def.floor_num or def.floor) or 0
    local MS = engine("src.import.gba.map_sections_extract")
    local okI, info = pcall(MS and MS.getInfo or error, secId, mapId, floorNum)
    local name = okI and type(info) == "table" and info.resolved ~= false and info.name or nil
    -- (the place in a translation mod's words, the floor after it as it was)
    local raw = name and info.rawName
    if raw and deps.T and deps.T.place and name:sub(1, #raw) == raw then
      return mapId, deps.T.place(raw) .. titled(name:sub(#raw + 1)), floorNum
    end
    -- (else the save menu's name for it, as the News has it)
    if not name and deps.place then
      local okP, n = pcall(deps.place, mapId)
      if okP and n and n ~= "" then return mapId, n, floorNum end
    end
    return mapId, name and titled(name) or nil, floorNum
  end
  local function floorText(n)
    n = tonumber(n) or 0
    if n == 127 then return deps.T and deps.T("shop.rooftop") or "Rooftop" end
    if n < 0 then return string.format("B%dF", -n) end
    if n > 0 then return string.format("%dF", n) end
    return nil
  end

  -- the counter's clerk: the one the player is talking to (the last talked-to object's own sprite), else
  -- the Mart's clerk
  local function clerkHere()
    local Flags, Objects, Ow = engine("src.core.game3.scripting.flags"), engine("src.core.game3.objects"),
      engine("src.core.game3.ow_sprites")
    local s = session()
    local var = const(s, "vars", "VAR_LAST_TALKED") or 0x800F
    local okV, lid = pcall(Flags and Flags.getVar or error, nil, nil, var)
    local eo = okV and Objects and Objects.find and Objects.find(tonumber(lid) or 0) or nil
    local gid = type(eo) == "table" and tonumber(eo.graphicsId) or nil
    if gid and Ow and Ow.getDraw then
      local okS, spr = pcall(Ow.getDraw, gid)
      if okS and type(spr) == "table" and spr.image and spr.quads then return spr end
    end
    return nil
  end

  -- the mart's own entry (its decoration kind), by the item list the VM handed over
  local function entryOf(items)
    local Marts = engine("src.core.game3.marts")
    for _, e in pairs(Marts and Marts._byKey or {}) do
      if type(e) == "table" and e.items == items then return e end
    end
    return nil
  end

  function Rs.make(opts)
    local s = opts.session or session()
    local items = opts.items or {}
    if not (s and #items > 0 and deps.base) then return nil end
    local fam = family()
    local rse = fam == "rse"
    -- (the list the script handed over names the mart: another mod's wrap may hand on a copy)
    local entry = entryOf(opts.counterItems or items) or entryOf(items)
    local mt = opts.martType or (entry and entry.martType)
    local decor = rse and mt ~= nil and mt ~= "NORMAL"
    local ItemsData, Bag = engine("src.core.game3.items_data"), engine("src.core.game3.bag")
    local Dec = decor and engine("src.core.game3.rse.decoration_inventory") or nil
    if not (ItemsData and Bag) or (decor and not Dec) then return nil end

    -- (Slateport's half price, while the PokéNews says so: as the game's own shop asks)
    local half = false
    if rse and not decor then
      local Tv, Rse = engine("src.core.game3.rse.tv"), engine("src.core.game3.rse.init")
      local ok, on = pcall(function()
        return Tv.isPokeNewsActive(s, 1, function(kind)
          return Rse.call("tv", "shouldApplyPokeNews", "ShouldApplyPokeNewsEffect", nil, kind) == true
        end)
      end)
      half = ok and on == true
    end

    local rows, names = {}, {}
    for _, id in ipairs(items) do
      local row
      if decor then
        local okD, d = pcall(Dec.info, id)
        if okD and type(d) == "table" then
          row = { id = id, price = tonumber(d.price) or 0, name = titled(d.name or tostring(id)),
                  desc = tostring(d.description or d.desc or ""), decor = id }
        end
      else
        local okI, info = pcall(ItemsData.info, id)
        if okI and type(info) == "table" then
          local p = math.max(0, math.floor(tonumber(info.price) or 0))
          if half then p = math.floor(p / 2) end
          local okP, pocket = pcall(ItemsData.pocketOf, id)
          local okDs, desc = pcall(ItemsData.description, id)
          desc = told(okDs and type(desc) == "string" and desc or info.description)
          desc = desc:gsub("\\n", " "):gsub("\\p", " "):gsub("\n", " ")
          -- (a TM / HM with its move, as the Bag and the sell list name it)
          local name = deps.base and deps.base.nameOf and deps.base.nameOf(id, info) or info.name or tostring(id)
          row = { id = id, price = p, name = name, pocket = okP and pocket or "ITEMS",
                  desc = desc }
          -- (a key item -- no shop of the game's sells one; a mod's may: one, and gone while the Bag has it)
          if row.pocket == "KEY_ITEMS" then
            row.one = true
            local okH, has = pcall(Bag.has, s.bag, id, 1)
            row.soldOut = okH and has == true or nil
          end
        end
      end
      if row then
        rows[#rows + 1] = row
        names[#names + 1] = not decor and constName(s, id) or row.name
      end
    end
    if #rows == 0 then return nil end

    local history = {}
    local SHOPPED = 38
    local function shopped()
      if not rse then return end
      if type(s.gameStats) ~= "table" then s.gameStats = {} end
      local n = math.floor(tonumber(s.gameStats[SHOPPED]) or 0)
      s.gameStats[SHOPPED] = n < 0xFFFFFF and n + 1 or 0xFFFFFF
    end
    local function remember(id, qty)
      for _, h in ipairs(history) do
        if h.itemId == id and h.quantity ~= 0 then
          h.quantity = math.min(255, h.quantity + qty)
          return
        end
      end
      if #history < 3 then history[#history + 1] = { itemId = id, quantity = qty } end
    end
    -- (the wallet of the session the counter is handed: the one it then writes to)
    local function money(x) return math.max(0, math.floor(tonumber((x or s).money) or 0)) end

    local buy
    if decor then
      buy = function(s2, row)
        if row.price > money(s2) then return false, "money" end
        local ok, added = pcall(Dec.add, row.id, s2)
        if not (ok and added) then return false, "decor_full" end
        s2.money = money(s2) - row.price
        shopped()
        return true, false
      end
    else
      local BALL, PREMIER = const(s, "items", "ITEM_POKE_BALL"), const(s, "items", "ITEM_PREMIER_BALL")
      buy = function(s2, row, qty)
        local cost = row.price * qty
        if cost > money(s2) then return false, "money" end
        local okC, can = pcall(Bag.canAdd, s2.bag, row.id, qty)
        if not (okC and can) then return false, "bag_full" end
        local okA, added = pcall(Bag.add, s2.bag, row.id, qty)
        if not (okA and added) then return false, "bag_full" end
        s2.money = money(s2) - cost
        local bonus = false
        if rse then
          remember(row.id, qty)
          shopped()
          if BALL and PREMIER and row.id == BALL and qty >= 10 then
            local okP, got = pcall(Bag.add, s2.bag, PREMIER, 1)
            bonus = okP and got and true or false
          end
        else
          -- (the quest log: as FireRed / LeafGreen's own shop writes it)
          local Q, R = engine("src.core.game3.quest_log_recorder"), engine("src.core.game3.runtime")
          if Q and Q.event then
            pcall(function()
              Q.event(s2, qty == 1 and "BoughtItem" or "BoughtItemsIncludingItem",
                { D0 = Q.location(R and R._game, s2), D1 = ItemsData.displayName(row.id), D2 = cost })
            end)
          end
        end
        return true, bonus
      end
    end

    local mapId, place, floorNum = where()
    local kind = decor and "decor" or nil
    if mapId:upper():find("HERB", 1, true) then kind = "herb" end
    -- (out in the open -- a town's, a city's or a route's own map, not a building's: Slateport's market)
    local bare = mapId:upper():gsub("^%u%u_", "")
    local outdoor = bare:match("^[%u_]+_CITY$") ~= nil or bare:match("^[%u_]+_TOWN$") ~= nil or bare:match("^ROUTE%d+$") ~= nil
    local theme, kindKey = Th.pick({ map = mapId, kind = kind or "mart", names = names, outdoor = outdoor })
    local T = deps.T
    local sub = T and T("shop.kind." .. kindKey) or kindKey
    local fl = floorText(floorNum)
    -- (Ruby / Sapphire / Emerald's maps carry no floor: the map's own name has it, "..._2F")
    if not fl then
      local f2 = Th.floor(mapId)
      if f2 and f2 ~= "rooftop" then fl = f2 end
    end
    -- (a floor for the stores with floors, unless the place's name has it already: FireRed's "Celadon Dept. 2F")
    local title = place or (T and T("app.mart")) or "Mart"
    if fl and (kindKey == "dept" or kindKey == "decor") and not title:upper():find(fl, 1, true) then
      sub = sub .. " · " .. fl
    end
    return makeShop({
      base = deps.base, rows = rows, buy = buy, buyOnly = decor, maxQty = decor and 1 or 99, kind = kindKey,
      title = title, sub = sub, theme = theme, tabKey = "shop.goods",
      clerk = clerkHere() or (deps.clerk and deps.clerk()) or nil,
      close = rse and not decor and function()
        local Rse = engine("src.core.game3.rse.init")
        if Rse and Rse.call then
          pcall(Rse.call, "tv", "tryPutSmartShopperOnAir", "TryPutSmartShopperOnAir", nil, history)
        end
      end or nil,
    })
  end

  function Rs.open(opts)
    if deps.on and not deps.on() then return false end
    local Sh = deps.Sh
    if not (Sh and Sh.openFull) then return false end
    local okM, model = pcall(Rs.make, opts)
    if not (okM and model) then
      if not okM and deps.log then deps.log("the shop couldn't be made: %s", tostring(model)) end
      return false
    end
    local closed = false
    local function onClose()
      if closed then return end
      closed = true
      model.close()
      if opts.onClose then opts.onClose() end
    end
    -- (veil: through black from the field and back to it, as the nurse's counter)
    local opened = Sh.openFull("mart", opts.session or session(), onClose, nil, { mode = "shop", shop = model,
                                                                                backKey = "hint.close", veil = true }) == true
    if opened then Rs.opened = true end
    return opened
  end

  -- ------- straight to the counter, as the nurse's: every clerk's script greets (`message` / `waitmessage`,
  -- maybe a flag's check) right before its `pokemart`, and says goodbye after it (`loadword` + `callstd 4`,
  -- "Please come again"). With the option on, the greeting is skipped; the goodbye too when ours was the
  -- shop. The `lock` / `faceplayer` before and the `release` after are the script's, as ever.
  local PASS = { waitmessage = true, checkflag = true, compare_var_to_value = true, goto_if = true }
  local function martAt(list, i)
    for j = i, math.min(#list, i + 4) do
      local op = type(list[j]) == "table" and list[j].op or nil
      if type(op) == "string" and op:find("^pokemart") then return true end
      if not PASS[op] then return false end
    end
    return false
  end
  local goodbye = setmetatable({}, { __mode = "k" })   -- vm -> "loadword" | "callstd": the next one skipped
  -- (vm.ctx.pc.index is the row after this one by the time the hook runs, as the shell's skips have it)
  local command
  function Rs.command(nxt, ctx, op, row, ...)
    -- (a counter's own shop opens inside its `pokemart`: the wrap of show takes only those)
    if type(op) == "string" and op:find("^pokemart") then
      Rs.counter = (Rs.counter or 0) + 1
      local ok, res = pcall(command, nxt, ctx, op, row, ...)
      Rs.counter = Rs.counter - 1
      if not ok then error(res, 0) end
      return res
    end
    return command(nxt, ctx, op, row, ...)
  end
  command = function(nxt, ctx, op, row, ...)
    local vm = type(ctx) == "table" and (ctx.runner or ctx.vm) or nil
    local pc = vm and vm.ctx and vm.ctx.pc
    local list = pc and vm.scripts and vm.scripts[pc.listKey]
    if not list then return nxt(ctx, op, row, ...) end
    local bye = goodbye[vm]
    if bye then
      goodbye[vm] = nil
      if op == bye then
        if op == "loadword" then
          local r = list[pc.index]
          if r and r.op == "callstd" and tonumber(r.std or r[1]) == 4 then goodbye[vm] = "callstd" end
          return false
        end
        if tonumber(row and (row.std or row[1])) == 4 then return false end
      end
    end
    if type(op) ~= "string" or (deps.on and not deps.on()) then return nxt(ctx, op, row, ...) end
    if op == "message" or op == "waitmessage" then
      local ok, skip = pcall(martAt, list, pc.index)
      if ok and skip then return false end
    elseif op:find("^pokemart") then
      Rs.opened = false
      local res = nxt(ctx, op, row, ...)
      if Rs.opened then
        Rs.opened = false
        local r = list[pc.index]
        if r and r.op == "loadword" then goodbye[vm] = "loadword" end
      end
      return res
    end
    return nxt(ctx, op, row, ...)
  end

  -- (the game's screen's own fields, as show sets them: put back after the list was caught)
  local KEEP = { "open", "mode", "state", "cursor", "scroll", "row", "qty", "yesNoCursor", "_pending", "_shopSe",
                 "_fading", "_items", "_rowsGen", "_session", "_onClose", "_rse", "_status", "_nativeShopPolicy",
                 "_martType", "_history" }
  -- the call down through every mod's wrap of show to the game's own, caught where the game's screen would go on
  -- the stack: ok, got = { items, session, onClose } (nil: the chain never got there)
  local function catch(ShopMenu, orig, opts)
    local Stack = engine("src.ui.game3.stack")
    if not (Stack and type(Stack.push) == "function") then return false end
    local was = {}
    for i, k in ipairs(KEEP) do was[i] = rawget(ShopMenu, k) end
    local push, got = Stack.push, nil
    Stack.push = function(id, layer, ...)
      if id == "shop" and layer == ShopMenu and not got then
        got = { items = rawget(ShopMenu, "_items"), session = rawget(ShopMenu, "_session"),
                onClose = rawget(ShopMenu, "_onClose") }
        return
      end
      return push(id, layer, ...)
    end
    local ok, err = pcall(orig, opts)
    Stack.push = push
    for i, k in ipairs(KEEP) do rawset(ShopMenu, k, was[i]) end
    return ok, ok and got or err
  end
  Rs._catch = catch

  -- (once per process; this instance's open swapped in)
  function Rs.wrap()
    local ShopMenu = engine("src.ui.game3.shop_menu")
    if not (ShopMenu and type(ShopMenu.show) == "function") then return false end
    local w = rawget(ShopMenu, "__woobOs")
    if not w then
      w = { orig = ShopMenu.show }
      ShopMenu.__woobOs = w
      ShopMenu.show = function(opts)
        opts = opts or {}
        local impl = w.impl
        if not (impl and w.counter and w.counter()) then return w.orig(opts) end
        local ok, got = catch(ShopMenu, w.orig, opts)
        if not ok then
          if w.log then w.log("the shop's goods couldn't be read: %s", tostring(got)) end
          return w.orig(opts)
        end
        -- (another mod's own screen in place of the game's: left to it)
        if not got then return end
        local okI, opened = pcall(impl, { items = got.items, session = got.session or opts.session,
                                          onClose = got.onClose, counterItems = opts.items,
                                          martType = opts.martType })
        if okI and opened then return end
        if not okI and w.log then w.log("the shop failed to open: %s", tostring(opened)) end
        return w.orig(opts)
      end
    end
    w.impl, w.log = Rs.open, deps.log
    w.counter = function() return (Rs.counter or 0) > 0 end
    return true
  end

  return Rs
end
