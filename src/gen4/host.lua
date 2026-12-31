-- HeartGold and SoulSilver's pieces for the shell (src/shell.lua's deps.host), as src/gb/host.lua is the Game Boy
-- games': the DS games' stack of mod screens, sounds, the free test, the PC and the START menu's row.
--
--   H = Host(mod, deps)   deps: require, log, ui (src/sfx.lua's), padOn(), enabled() -> the option Desktop
--   H.game() / H.session()   the engine's Game4, its player (the save: party, money, name ...)
--   H.push / pop / has / isTop / top / opaque   one state a layer id on game.stack: while one's there the engine
--                            stops the field and its presses, and hands us the buttons
--   H.hold(reopen, over)     a screen of the game's opened over ours: ours again once over() (else: the field has
--                            nothing up); H.tick(game) each frame
--   H.ready(Sh)              the PC: field/Events.begin of its script (PC_SCRIPT, every PC's) is the desktop
--   H.boxes(back) / H.gamePc(back) / H.gear(back)   the game's own Boxes, whole PC menu and Pokegear, back() after
--   H.startRows(list, row)   WoobPad in the Pokegear's place (the Pokegear is an app on it), else among OPTIONS' rows

return function(mod, deps)
  local H = { gen = 4, family = "gen4" }
  local req, log = deps.require or require, deps.log
  -- (scr_seq 3's script for a PC, whichever Center: src.core.game4.field.Events' tile 131, faced from below)
  H.PC_SCRIPT = 2010
  local Sh

  local kept = {}
  local function engine(name)
    if kept[name] ~= nil then return kept[name] or nil end
    local ok, m = pcall(req, name)
    m = ok and type(m) == "table" and m or nil
    -- (not found while loading isn't not found for good)
    if m then kept[name] = m end
    return m
  end
  H.engine = engine
  local function warn(fmt, ...) if log then log:warn(fmt, ...) end end

  local cur = mod.game
  function H.bind(game) if type(game) == "table" then cur = game end end
  function H.game() return cur end
  function H.session()
    local g = cur
    -- (none on the title: its Continue holds a save not yet in play)
    if type(g) ~= "table" or g.title then return nil end
    return type(g.player) == "table" and g.player or nil
  end
  function H.gameId()
    local v = type(cur) == "table" and tostring(cur.version or "") or ""
    return v:find("soulsilver", 1, true) and "soulsilver" or "heartgold"
  end

  -- ------- sounds: the apps' Gen 3 names as the DS game's sequences; one it hasn't is quiet (our own cover the menus)
  H.SFX = { SE_SELECT = 1500, SE_BAG_CURSOR = 1500, SE_PIN = 1500, SE_BALL_CLICK = 1500, SE_PC_ON = 1547, SE_PC_LOGIN = 1548,
            SE_PC_OFF = 1549, SE_POKENAV_ON = 1548, SE_POKENAV_CALL = 2168, SE_POKENAV_HANG_UP = 2170 }
  function H.sfx(id)
    local a = cur and cur.audio
    if id and a and a.effect then pcall(a.effect, a, id) end
  end
  function H.se(name, alt)
    if deps.ui then
      name = deps.ui.play(name, alt)
      if not name then return end
    end
    H.sfx(H.SFX[name])
  end
  function H.prewarm() end

  -- ------- the stack
  local states = {}
  local function list()
    local s = cur and cur.stack
    return s and s.states or nil
  end
  local function indexOf(st)
    local l = list()
    for i = l and #l or 0, 1, -1 do if l[i] == st then return i end end
    return nil
  end
  local function update(self)
    local input = cur and cur.input
    if input and self.layer and self.layer.handleInput then self.layer.handleInput(input) end
  end
  -- (the game's picture under a full screen of ours: black, by the engine for an opaque state)
  local function draw() end
  local function stateFor(id)
    local st = states[id]
    if not st then
      st = { woobOs = id, dsCanvas = true, update = update, draw = draw }
      states[id] = st
    end
    return st
  end
  function H.push(id, layer, over)
    local st = stateFor(id)
    st.layer, st.isOpaque = layer, not over
    if indexOf(st) then return true end
    local stk = cur and cur.stack
    if not (stk and stk.push) then return false end
    local ok, err = pcall(stk.push, stk, st)
    if not ok then warn("the desktop could not open: %s", tostring(err)) return false end
    return true
  end
  function H.pop(id)
    local st = states[id]
    if st then st.covered = nil end
    local i = st and indexOf(st)
    if not i then return end
    local l = list()
    if i == #l then pcall(cur.stack.pop, cur.stack) else table.remove(l, i) end
  end
  function H.opaque(id, yes)
    local st = states[id]
    if st then st.isOpaque = yes and true or false end
  end
  -- (a screen of the game's over one of ours: ours off the stack, so that one has the buttons, and still open)
  function H.cover(id, yes)
    local st = states[id]
    if not st or (st.covered == true) == yes then return end
    if yes then
      H.pop(id)
      st.covered = true
    else
      st.covered = nil
      H.push(id, st.layer, not st.isOpaque)
    end
  end
  function H.covered(id) return states[id] ~= nil and states[id].covered == true end
  function H.has(id) return states[id] ~= nil and (states[id].covered == true or indexOf(states[id]) ~= nil) end
  function H.top()
    local l = list()
    return l and l[#l] or nil
  end
  function H.isTop(id) return states[id] ~= nil and H.top() == states[id] end
  function H.mine(s)
    for _, st in pairs(states) do if st == s then return true end end
    return false
  end
  function H.noId(t) return t end

  -- the player free to move in the field: the engine's own test, and no mod's screen up
  function H.free(game)
    game = game or cur
    if type(game) ~= "table" or type(game.roaming) ~= "function" then return false end
    local s = game.stack
    if s and s.states and #s.states > 0 then return false end
    local ok, yes = pcall(game.roaming, game)
    return ok and yes == true
  end

  -- ------- the game's screens opened over ours
  local pending = nil
  function H.hold(reopen) pending = { f = reopen } end
  function H.tick(game)
    H.bind(game)
    if H.onTick then H.onTick() end
    local p = pending
    if not p then return end
    -- (its own callback had ours back already)
    if Sh and Sh.hostOpen and Sh.hostOpen() then pending = nil return end
    local ok, over = pcall(p.over or H.free, cur)
    if ok and over then
      pending = nil
      p.f()
    end
  end
  local function holdUntil(over) if pending then pending.over = over end end

  -- (each with back(): the shell's reopen; an error before it's up throws, and the shell has ours back)
  function H.boxes(back)
    local g, PC = cur, engine("src.core.game4.field.PC")
    if not (PC and PC.new) then error("no Boxes", 0) end
    -- (mode 2, Move Pokemon: the party and every box)
    local pc
    pc = PC.new(g, function()
      if g.pc == pc then g.pc = nil end
      local Phone = engine("src.core.game4.field.Phone")
      if Phone and Phone.checkBoxes then pcall(Phone.checkBoxes, g) end
      back()
    end, 2)
    g.pc = pc
    holdUntil(function() return g.pc ~= pc end)
  end
  -- (the naming screen, as the field shows one: a box's name; `done` once it's answered)
  function H.naming(screen, done)
    local g = cur
    screen.onAccept = function(...)
      if g.namingScreen == screen then g.namingScreen = nil end
      done(...)
    end
    g.namingScreen = screen
    holdUntil(function() return g.namingScreen ~= screen end)
  end
  local origBegin
  function H.gamePc()
    local ev = cur and cur.events
    if not (origBegin and ev and origBegin(ev, H.PC_SCRIPT)) then error("the PC's script didn't start", 0) end
    holdUntil(function(g) return not (g.events and g.events.thread) and H.free(g) end)
  end
  local CARDS = { [0] = "settings", "radio", "map", "phone" }
  function H.gear()
    local g, Menu = cur, engine("src.core.game4.FieldMenu")
    -- (from the START menu: it comes back under us as it was)
    local was = g.menu
    g.menu = nil
    -- (on the card used last, as its button opens it)
    if not (Menu and Menu.openGear and Menu.openGear(g, CARDS[g.player.gearCard] or "phone")) then
      g.menu = was
      error("no Pokegear here", 0)
    end
    local up = g.menu
    holdUntil(function()
      if g.menu == up or g.fieldPanel or g.dialog or g.fade then return false end
      -- (the radio or a call may have closed it for a script: that first)
      if g.events and g.events.thread then return false end
      if g.menu == nil then g.menu = was end
      return true
    end)
  end
  function H.original(_, _, back) return H.gamePc(back) end

  -- ------- the PC
  function H.rows() return { { id = "storage" } } end
  function H.openPc()
    if not Sh or (deps.enabled and not deps.enabled()) then return false end
    local s = H.session()
    if not (s and H.free(cur)) then return false end
    local Phone = engine("src.core.game4.field.Phone")
    if Phone and Phone.stop then pcall(Phone.stop, cur) end
    H.sfx(H.SFX.SE_PC_ON)
    return Sh.openDesktop({ session = s, onClose = function()
      if not (deps.ui and deps.ui.shut and deps.ui.shut()) then H.sfx(H.SFX.SE_PC_OFF) end
    end }, "select", nil) == true
  end
  -- (once per process on the engine's module, calling this instance)
  function H.ready(shell)
    Sh = shell
    local Ev = engine("src.core.game4.field.Events")
    if not (Ev and type(Ev.begin) == "function") then
      warn("the PC's script wasn't found: the PC keeps its own menu")
      return false
    end
    local w = rawget(Ev, "__woobOs")
    if not w then
      w = { orig = Ev.begin }
      Ev.__woobOs = w
      Ev.begin = function(self, id, ...)
        if w.impl and id == w.id and not self.thread then
          local ok, opened = pcall(w.impl, self)
          if ok and opened then return true end
        end
        return w.orig(self, id, ...)
      end
    end
    origBegin = w.orig
    H.takeMap()
    w.id = H.PC_SCRIPT
    w.impl = function(ev)
      if not cur or cur.events ~= ev then return false end
      return H.openPc()
    end
    return true
  end

  -- ------- the town map: Fly's from the party menu and the one on a Pokemon Center's wall, ours in their place (START:
  -- the game's own). It sits in game.menu as the game's does, and answers as the game's does: onDone(map | nil)
  function H.takeMap()
    local F = engine("src.core.game4.FlyMap")
    if not (F and type(F.new) == "function") then return end
    local w = rawget(F, "__woobOs")
    if not w then
      w = { orig = F.new }
      F.__woobOs = w
      F.new = function(game, onDone, wall)
        if w.impl then
          local ok, got = pcall(w.impl, game, onDone, wall)
          if ok and got then return got end
        end
        return w.orig(game, onDone, wall)
      end
    end
    local function nothing() end
    w.impl = function(game, onDone, wall)
      if not (Sh and Sh.openMapScreen) or (deps.enabled and not deps.enabled()) then return nil end
      H.bind(game)
      local answered = false
      local function answer(map)
        if answered then return end
        answered = true
        onDone(map)
      end
      local opened = Sh.openMapScreen({ session = game.player, mode = wall and "town" or "fly",
        onPick = function(_, place) answer(place and place.spawn) end,
        onClose = function() answer(nil) end,
        classic = function()
          if answered then return end
          game.menu = w.orig(game, onDone, wall)
          game.fieldPanel = true
        end })
      if not opened then return nil end
      return { woobOsMap = true, update = nothing, draw = nothing, keypressed = nothing, mousepressed = nothing }
    end
  end

  -- ------- the Pokedollar sign, from the cart's own font (its "$"): px a font size -> its width; draw or only measure
  local SIGN_EM, SIGN_DROP = 13, 0.02
  local function signOf()
    local f, Font = cur and cur.font, engine("src.core.game4.Font")
    local id = f and Font and Font.id and Font.id("$")
    if not id then return nil end
    -- (its pictures are made by its first draw)
    if not f.quads then f:draw("$", -99, -99) end
    local q = f.quads and f.quads[id]
    return q and f.atlas, q and q[1], f.r.u8(f.widths + id - 1)
  end
  function H.sign(G, x, y, px, rgba)
    local img, quad, w = signOf()
    if not img then return nil end
    local k = px / SIGN_EM
    if G then
      local r, g, b, a = G.getColor()
      G.setColor(rgba)
      G.draw(img, quad, x, y + (SIGN_DROP - 0.12) * px, 0, k, k)
      G.setColor(r, g, b, a)
    end
    return w * k
  end

  -- ------- the START menu
  local function ringing()
    local Phone = engine("src.core.game4.field.Phone")
    local ok, r = pcall(Phone and Phone.ringing or error, cur)
    return ok and r ~= nil and r ~= false
  end
  function H.startRows(rows, row)
    if type(rows) ~= "table" then return rows end
    for _, e in ipairs(rows) do if e.woobOs then return rows end end
    -- (the Pokedex: ours, the game's own still a button away; asked when it's chosen)
    for _, e in ipairs(rows) do
      if e.id == "dex" and e.onSelect then
        local orig = e.onSelect
        e.onSelect = function(...)
          if Sh and Sh.openDex and Sh.openDex(nil, {}, function() orig() end) then return end
          return orig(...)
        end
      end
    end
    -- (the party, the Bag and OPTIONS: ours over the START menu, else the game's own)
    for _, e in ipairs(rows) do
      if (e.id == "party" or e.id == "bag" or e.id == "options") and e.onSelect then
        local orig, kind = e.onSelect, e.id
        e.onSelect = function(...)
          if H.menuRow and H.menuRow(kind) then return end
          return orig(...)
        end
      end
    end
    for _, e in ipairs(rows) do
      -- (the contest's, the Union Room's: theirs have no Pokegear button of ours to take)
      if e.id == "gear" then
        local orig = e.onSelect
        e.label, e.woobOs = row.label, true
        H.padRow = true                    -- (src/gen4/startpad.lua: its key is WoobPad's)
        -- (a call ringing: it's answered, as the button does)
        e.onSelect = function(...)
          if ringing() then return orig(...) end
          return row.onSelect()
        end
        return rows
      end
    end
    rows[#rows + 1] = { id = row.id, label = row.label, keepOpen = true, woobOs = true, onSelect = function() row.onSelect() end }
    return rows
  end

  function H.install() end
  return H
end
