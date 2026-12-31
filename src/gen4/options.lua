-- The OPTIONS screen, modern, on HeartGold / SoulSilver (src/apps/options.lua the window): START's OPTIONS. The rows are
-- the game's own: its controller (src.core.game4.Recomp.new) is made and kept unseen, and each row does what it does
-- there. A page one of them opens is shown as ours: a group's rows, CONTROLS (src/controls_screen.lua), a mod's options
-- (Os.modPage, with their descriptions and trees). Any other page -- the palettes, the shaders -- is the game's: its
-- controller is put up in the START menu, ours leaves the engine's stack meanwhile and comes back after it. A row that
-- leaves the menu (a mod's own, Save & Quit) runs once ours has closed. Mods are turned on and off in the launcher here,
-- so there's no MODS screen of ours.
--
--   Go = options(host, Os, deps)   Os: src/options_screen.lua's ; deps: Sh, on(), T, controls (src/controls_screen.lua's), log
--   Go.open() -> opened ; Go.model(game) -> the window's model ; Go.tick() each frame ; Go.isOpen()

return function(H, Os, deps)
  local Go = {}
  local engine, Sh, T = H.engine, deps.Sh, deps.T
  local Port = deps.port or {}   -- (what differs on Black / White: src/gen5/options.lua)
  local cur
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end
  function Go.isOpen() return cur ~= nil end

  -- (what the mod manager's code reads of a game)
  local function forMods(game)
    return setmetatable({ save = { options = H.options and H.options() or game.options }, stack = { push = function() end, pop = function() end } },
                        { __index = game })
  end

  function Go.model(game)
    local R, BM = engine(Port.recomp or "src.core.game4.Recomp"), engine("src.ui.BindingsMenu")
    local root = game and game.menu
    if not (R and BM and root) then return nil end
    local own = R.new(game)
    local first = own and own.pages and own.pages[1]
    local host = first and first.game
    if not (host and type(first.view) == "table") then return nil end
    -- (the engine's list of rows, by the first page's: its module isn't a mod's to load here)
    local OM = getmetatable(first)
    local model = { kind = "options", ctx = game, game = forMods(game), own = own, root = root, host = host }
    local openPage, ui, wrapRows
    local pressed

    -- (a row that needs the menu gone: ours first)
    local function leaving(fn, id)
      model.after = fn
      if Port.leave then Port.leave(model, id) end
      if ui then ui.close() end
    end
    local function wrapRow(row, index)
      local r = { id = row.id, label = tostring(row.label or row.id or "?"), group = row.group }
      if type(row.value) == "function" then
        r.value = function()
          local v = row.value(host)
          -- (a page says how many are in it: ours has its arrow)
          return not row.group and v or nil
        end
      end
      local mod = type(row.id) == "string" and row.id:match("^mod:(.+)$")
      if mod then
        r.kind, r.value = "group", nil
        r.open = function() return Os.modPage(mod, model.game) end
        return r
      end
      -- (a mod's row named for it -- WOOBOS and the like, which open the mod manager at its page -- : that page, ours)
      if index and row.activate and not row.group and type(row.id) == "string" and row.id ~= "mods" then
        local page = Os.modPage(row.id, model.game)
        if page then
          r.label, r.cased, r.kind, r.modName = page.title, true, "group", "Mod"
          r.open = function() return Os.modPage(row.id, model.game) end
          return r
        end
      end
      if row.activate then
        local extra = index and index <= #(root.extra or {}) and root.extra[index]
        local leaves = row.id == "launcher" or extra and not extra.keepOpen
        r.activate = function()
          if leaves then return leaving(function() row.activate(host) end, row.id) end
          pressed = r.label
          -- (a page put up by itself, not through the rows' shelf: Unova's)
          if row.id == "unova" then root.recomp = own end
          row.activate(host)
          if #own.pages > 1 then model.lend() end
        end
        if row.id == "mods" or row.id == "controls" then r.group, r.value = true, nil end
      elseif row.step then
        r.step = function(_, dir) return row.step(host, dir < 0 and -1 or 1) == true end
      end
      return r
    end
    function wrapRows(rows, top)
      local out = {}
      for i, row in ipairs(rows) do out[i] = wrapRow(row, top and i or nil) end
      return out
    end

    -- (where the rows push their pages)
    local shelf = { pop = function() end, top = function() return first end }
    function shelf:push(page)
      local kind = getmetatable(page)
      if kind == BM and deps.controls then
        local p = deps.controls.page(game, Port.recomp and H.options() or nil)
        if p then
          p.ui = ui
          return ui.push(p)
        end
      elseif kind == OM and type(page.view) == "table" then
        return openPage(page.title or pressed or "", wrapRows(page.view))
      end
      -- (the game's own page, on its own screen)
      host.stack = own
      own:push(page)
      model.lend()
    end
    function model.lend()
      if model.lent then return end
      host.stack, root.recomp, model.lent = own, own, true
      model.mode = game.mode
      if Port.lend then Port.lend(game, own) end
      H.cover(Sh.MAP_ID, true)
    end
    host.stack = shelf

    function model.build(open, u)
      openPage, ui = open, u
      local rows = wrapRows(first.view, true)
      -- (the mods' own last, under their heading: the game's LAUNCHER comes after them in its list)
      local list, theirs = {}, {}
      for _, r in ipairs(rows) do
        local to = r.modName and theirs or list
        to[#to + 1] = r
      end
      for _, r in ipairs(theirs) do list[#list + 1] = r end
      return { title = "", rows = Os.pageRows(game, list) }
    end
    function model.persist() host:writeOptions() end
    -- (the game's page put away: ours again)
    function model.back()
      host.stack, model.lent = shelf, nil
      if root.recomp == own then root.recomp = nil end
      if Port.back then Port.back(game, model.mode) end
      if H.has(Sh.MAP_ID) then H.cover(Sh.MAP_ID, false) end
      if ui then ui.refresh() end
    end
    return model
  end

  function Go.ready() return cur == nil and deps.on() == true end
  -- (`done`: told once it has closed, whoever opened it does the rest ; else a row that left the menu runs here)
  function Go.open(done)
    local game = H.game()
    if cur or not (game and game.menu) or deps.on() ~= true then return false end
    local okM, model = pcall(Go.model, game)
    if not (okM and model) then
      if not okM then log("the modern OPTIONS: %s", tostring(model)) end
      return false
    end
    cur = model
    local ok, got = pcall(Sh.openFull, "options", game.player, function()
      if cur == model then cur = nil end
      if model.lent then model.back() end
      if done then return done(model) end
      if model.after then
        local okA, err = pcall(model.after)
        if not okA then log("after OPTIONS: %s", tostring(err)) end
      end
    end, nil, { menu = model, chrome = false, noHints = true, grow = true })
    if not (ok and got) then
      cur = nil
      if not ok then log("the modern OPTIONS failed to open: %s", tostring(got)) end
      return false
    end
    return true
  end

  function Go.tick()
    local m = cur
    if m and m.lent and (#m.own.pages <= 1 or m.own.leaving) then m.back() end
  end
  return Go
end
