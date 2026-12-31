-- The game's CONTROLS screen (OPTIONS > Controls: each button's key and controller button, changed by pressing the
-- one wanted), as a page of our OPTIONS window. The rules are the engine's own BindingsMenu (src/ui/BindingsMenu.lua),
-- made off the stack and never drawn: its capture (armed through the engine's Input, a press kept until it's
-- released, a second press or Esc backing out), its swap -- never a steal -- of a key another button had, its
-- clearing of one row, and the map reaching the live input only as the page is left, as its own screen does it.
-- What a button is bound to is read from the game's options (`bindings`: a key's name, { key, pad }, or false for
-- an action left off) as the engine's screen reads it.
--
--   Ct = ControlsScreen(engine, deps)   deps: Os (src/options_screen.lua's, for its sentence case), T, gen
--                                       (1 | 2 | 3 | 4), noId (src/gb/host.lua's H.noId, Game Boy), log
--   Ct.raw(options, def) -> key, pad, changed, the pad the player's own (SDL's names; def one of the engine's
--        BindingsMenu buttons) ; Ct.keyWords(key, short) / Ct.padWords(pad, own) -> their words, the one set of names (src/hint_keys.lua uses them)
--   Ct.page(game, options) -> the window's page | nil
--        rows  { id, label, kind = "bind", binds() -> key's words, pad's words, changed ; capture() ; select() }
--              and a last one that resets them all (asked first)
--        tick() (once a frame: the capture's presses) ; busy() -> the button being set | nil ; cancel() ;
--        start(ui) (START: reset all) ; leave() (the map handed to the live input)
--   Ct.wrap() (Gen 3, at game.ready: src.ui.game3.controls_menu.show) ; Ct.install(screens) (Game Boy: the
--   "BindingsMenu" screen) ; Ct.inWindow (set by an open OPTIONS window: fn(page) -> true when it took it). With no
--   OPTIONS window of ours up, the game's own screen.

-- a key's and a controller button's words (SDL's names), roomier than the game's five letters: in the player's
-- language (ctl.key.<id> / ctl.pad.<id>) where a name isn't the same everywhere; letters, F-keys and a pad's A, LB, RT
-- as they are
local KEYS = { escape = "escape", ["return"] = "return", kpenter = "return", backspace = "backspace", space = "space",
               tab = "tab", lshift = "lshift", rshift = "rshift", lctrl = "lctrl", rctrl = "rctrl", lalt = "lalt",
               ralt = "ralt", capslock = "capslock", delete = "delete", insert = "insert", pageup = "pageup",
               pagedown = "pagedown", up = "up", down = "down", left = "left", right = "right", home = "home",
               ["end"] = "end" }
-- (a hint's cap is small: the long names short, ctl.key.short.<id>)
local SHORT = { backspace = "backspace", lshift = "shift", rshift = "shift", lctrl = "ctrl", rctrl = "ctrl",
                lalt = "alt", ralt = "alt" }
local PADS = { a = "A", b = "B", x = "X", y = "Y", leftshoulder = "LB", rightshoulder = "RB", triggerleft = "LT",
               triggerright = "RT", lefttrigger = "LT", righttrigger = "RT", leftstick = "LS", rightstick = "RS",
               paddle1 = "P1", paddle2 = "P2", paddle3 = "P3", paddle4 = "P4" }
local PAD_WORDS = { dpup = true, dpdown = true, dpleft = true, dpright = true, start = true, back = true, guide = true,
                    misc1 = true, touchpad = true }
local STICK = { up = true, down = true, left = true, right = true }
-- (Nintendo's pads: a button the player chose is named by SDL's place for it, a letter away from what's printed)
local NX_FACE = { a = "B", b = "A", x = "Y", y = "X" }

return function(engine, deps)
  local Ct = {}
  local Os, T, gen = deps.Os, deps.T, deps.gen or 3
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end

  local function word(key, fallback)
    if T and T.has and T.has(key) then return T(key) end
    return fallback
  end
  local function capital(k) return (k:gsub("^%l", string.upper)) end
  -- (short: a hint's cap, the long names cut down)
  local function keyWords(k, short)
    if type(k) ~= "string" or k == "" then return nil end
    if short and SHORT[k] then return word("ctl.key.short." .. SHORT[k], capital(SHORT[k])) end
    if KEYS[k] then return word("ctl.key." .. KEYS[k], capital(KEYS[k])) end
    if #k == 1 then return k:upper() end
    return capital(k)
  end
  -- (own: the player chose it, so on a Nintendo pad it's named by what's printed there; the hints use the same names)
  local function nintendo()
    local GM = engine("src.core.GamepadMap")
    return type(GM) == "table" and GM.gamepadBindings ~= nil and GM.NX_GAMEPAD_BINDINGS ~= nil
      and GM.gamepadBindings() == GM.NX_GAMEPAD_BINDINGS
  end
  local function padWords(p, own)
    if type(p) ~= "string" or p == "" then return nil end
    if own and NX_FACE[p] and nintendo() then return NX_FACE[p] end
    if PADS[p] then return PADS[p] end
    if PAD_WORDS[p] then return word("ctl.pad." .. p, capital(p)) end
    local n = p:match("^joy(%d+)$")
    if n then return T and T.f and T.has and T.has("ctl.pad.button") and T.f("ctl.pad.button", n) or ("Button " .. n) end
    -- (a stick's push: leftstick_up, lsup, rsdown)
    local side, dir = p:match("^(%a+)stick_(%a+)$")
    if not side then
      local s, d = p:match("^([lr])s(%a+)$")
      if s then side, dir = s == "l" and "left" or "right", d end
    end
    if side and STICK[dir] then return (side == "left" and "LS " or "RS ") .. word("ctl.key." .. dir, capital(dir)) end
    return capital(p)
  end
  Ct.keyWords, Ct.padWords = keyWords, padWords
  -- (the language the words are in: whoever keeps them knows when to ask again)
  function Ct.lang() return T and T.code and T.code() or "en" end

  -- what a button is on, by SDL's names, read as the engine's screen reads it -> key, pad, changed (the player's
  -- own doing), the pad the player's own
  function Ct.raw(options, def)
    local ov = type(options) == "table" and options.bindings or nil
    local b = type(ov) == "table" and ov[def.id] or nil
    local key, pad, own = def.key, def.pad, false
    if type(b) == "table" then
      key = b.key or def.key
      if b.pad then pad, own = b.pad, true end
    elseif type(b) == "string" then
      key = b
    elseif b == false then
      pad = nil
    end
    -- (an action -- the speed up / down -- keeps its key: only its controller button is set)
    if def.action then key = def.key end
    return key, pad, b ~= nil, own
  end

  -- the options the bindings live in: Gen 3's engine options, the Game Boy games' save's
  local function optionsOf(game, given)
    if gen >= 3 then
      if type(game) == "table" and type(game.options) == "table" then return game.options end
      return type(given) == "table" and given or nil
    end
    return type(game) == "table" and type(game.save) == "table" and game.save.options or nil
  end

  function Ct.page(game, given)
    local BM = engine("src.ui.BindingsMenu")
    if not (type(BM) == "table" and BM.new and type(game) == "table") then return nil end
    local options = optionsOf(game, given)
    if type(options) ~= "table" then return nil end
    local function write()
      if game.writeOptions then pcall(game.writeOptions, game)
      elseif game.persistOptions then pcall(game.persistOptions, game) end
    end
    -- (the engine's screen's game: its options under save.options, as its own Gen 3 screen hands them; nothing of
    -- it is ever pushed)
    local proxy = game
    if gen >= 3 then
      proxy = setmetatable({ save = { options = options }, input = game.input, data = false, writeOptions = write,
                             stack = { pop = function() end, top = function() return nil end, push = function() end } },
                           { __index = game })
    end
    local ok, bm = pcall(BM.new, proxy, gen >= 3 and { buttons = gen == 4 and BM.DS_BUTTONS or BM.GEN3_BUTTONS } or nil)
    if not (ok and type(bm) == "table" and type(bm.items) == "table") then
      log("the modern CONTROLS: %s", tostring(bm))
      return nil
    end
    local page = { title = T("ctl.title"), kind = "controls", rows = {}, bm = bm }
    local function bound(def)
      local key, pad, changed, own = Ct.raw(options, def)
      return keyWords(key), padWords(pad, own), changed
    end
    for i, item in ipairs(bm.items) do
      local def = item.button or {}
      page.rows[i] = {
        id = "bind." .. tostring(def.id), label = Os.sentence(item.label or def.label or "?"), kind = "bind",
        desc = T(def.action and "ctl.descAction" or "ctl.desc"), item = item,
        binds = function() return bound(def) end,
        capture = function() pcall(bm.beginCapture, bm, item) end,
        select = function() pcall(bm.clearBinding, bm, item) end,
      }
    end
    local function resetAll()
      options.bindings = nil
      write()
    end
    local function ask(ui)
      ui.confirm(T("ctl.resetAsk"), function()
        resetAll()
        ui.toast(T("ctl.restored"))
      end)
    end
    page.rows[#page.rows + 1] = { id = "bind.reset", label = T("ctl.reset"), kind = "action", tone = "red",
                                  activate = function() if page.ui then ask(page.ui) end end }
    function page.tick() if bm.capture then pcall(bm.drainCapture, bm) end end
    function page.busy()
      local it = bm.capture
      return it and Os.sentence(it.label or "?") or nil
    end
    function page.cancel() if bm.capture then pcall(bm.endCapture, bm) end end
    function page.start(ui) ask(ui) end
    function page.leave()
      page.cancel()
      pcall(bm.commitBindings, bm)
    end
    return page
  end

  -- Gen 3: the game's CONTROLS asked for while our OPTIONS window is up
  function Ct.wrap()
    local M = engine("src.ui.game3.controls_menu")
    if type(M) ~= "table" or type(M.show) ~= "function" then return end
    local w = rawget(M, "__woobOsControls")
    if not w then
      w = { orig = M.show }
      M.__woobOsControls = w
      M.show = function(opts, ...)
        local cw = rawget(M, "__woobOsControls")
        if cw.impl then
          local ok, took = pcall(cw.impl, opts)
          if ok and took then return end
          if not ok and cw.log then pcall(cw.log, "the modern CONTROLS failed to open: %s", tostring(took)) end
        end
        return cw.orig(opts, ...)
      end
    end
    w.log = log
    w.impl = function(opts)
      if not (Ct.inWindow and type(opts) == "table") then return false end
      local p = Ct.page(opts.game, opts.options)
      return p ~= nil and Ct.inWindow(p) == true
    end
  end

  -- Game Boy: the "BindingsMenu" screen; from our OPTIONS window, a state that only gets out of the way
  function Ct.install(screens)
    if not (screens and screens.register and deps.noId) then return false end
    screens:register("BindingsMenu", { new = function(game, opts)
      local BM = engine("src.ui.BindingsMenu")
      local p = Ct.inWindow and Ct.page(game) or nil
      if not (p and Ct.inWindow(p) == true) then return BM.new(game, opts) end
      local s = deps.noId({ isOpaque = false, draw = function() end })
      s.update = function(me)
        local stk = game.stack
        if stk and stk:top() == me then pcall(stk.pop, stk) end
      end
      return s
    end })
    return true
  end

  return Ct
end
