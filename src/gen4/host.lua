-- HeartGold and SoulSilver's pieces for the shell (src/shell.lua's deps.host), as src/gb/host.lua is the Game Boy
-- games': the DS games' stack of mod screens, sounds, the free test, the PC and the START menu's row.
--
--   H = Host(mod, deps)   deps: base (src/ds/host.lua: what's under these), require, log, ui (src/sfx.lua's),
--                         enabled() -> the option Desktop
--   H.game() / H.session()   the engine's Game4, its player (the save: party, money, name ...)
--   H.push / pop / has / isTop / top / opaque   one state a layer id on game.stack: while one's there the engine
--                            stops the field and its presses, and hands us the buttons
--   H.hold(reopen, over)     a screen of the game's opened over ours: ours again once over() (else: the field has
--                            nothing up); H.tick(game) each frame
--   H.ready(Sh)              the PC: field/Events.begin of its script (PC_SCRIPT, every PC's) is the desktop
--   H.boxes(back) / H.gamePc(back) / H.gear(back)   the game's own Boxes, whole PC menu and Pokegear, back() after
--   H.capsules(back) / H.photos(back)   its Ball Capsules and Photo Album ; H.seals(s) / H.photoCount(s)
--   H.begun(s)   the Pokedex given (Elm's script takes whoever is first in the party for the starter chosen: nobody of
--                ours may be there before) ; H.lent()   the Bug-Catching Contest, the Safari Zone, the Union Room
--   H.startRows(list, row)   WoobPad in the Pokegear's place (the Pokegear is an app on it), else among OPTIONS' rows
--   H.both(g)   the player has both screens up. g.dualScreen alone says so too while Kanto Gear draws the lower one on its own
--               screen, or hands the game a button for it

return function(mod, deps)
  local H = deps.base(mod, deps)
  H.gen, H.family = 4, "gen4"
  local engine, warn, holdUntil = H.engine, H.warn, H.holdUntil
  -- (scr_seq 3's script for a PC, whichever Center: src.core.game4.field.Events' tile 131, faced from below)
  H.PC_SCRIPT = 2010
  local Sh

  -- (none on the title: its Continue holds a save not yet in play)
  function H.playing(g) return not g.title end
  -- (the engine's own test)
  function H.roams(g) return g:roaming() end
  function H.begun(s) return type(s) == "table" and s.dex ~= nil and s.dex ~= false and s.party ~= nil and s.party[1] ~= nil end
  -- (the contest keeps the rest of the party aside and puts it back over whoever is there; none of the three has the
  -- game's own Pokegear jobs to stand in for, or a PC)
  function H.lent(s)
    s = s or H.session()
    if not s then return false end
    if s.contest ~= nil then return true end
    local Sa, Un = engine("src.core.game4.safari.Menu"), engine("src.core.game4.field.UnionRoom")
    local ok, l = pcall(Sa and Sa.layout or error, s)
    return ok and l ~= nil or Un ~= nil and Un.map ~= nil and s.map == Un.map
  end
  function H.both(g)
    if not g.dualScreen then return false end
    local C = engine("src.core.ds.Companion")
    if not (C and C.dual and type(g.options) == "table") then return true end
    local ok, both = pcall(C.dual, g.options)
    return not ok or both == true
  end
  -- (the game's own fades over its lower screen, in that screen's 256 x 192)
  function H.fading(g) return (g.fade or g.shade or g.motion and g.motion.opacity) and true or false end
  function H.drawFade(_, g) if g.hud and g.hud.fade then g.hud:fade(g, true) end end
  function H.gameId()
    local cur = H.game()
    local v = type(cur) == "table" and tostring(cur.version or "") or ""
    return v:find("soulsilver", 1, true) and "soulsilver" or "heartgold"
  end

  -- ------- sounds: the apps' Gen 3 names as the DS game's sequences; one it hasn't is quiet (our own cover the menus)
  H.SFX = { SE_SELECT = 1500, SE_BAG_CURSOR = 1500, SE_PIN = 1500, SE_BALL_CLICK = 1500, SE_PC_ON = 1547, SE_PC_LOGIN = 1548,
            SE_PC_OFF = 1549, SE_POKENAV_ON = 1548, SE_POKENAV_CALL = 2168, SE_POKENAV_HANG_UP = 2170 }
  -- ------- the game's screens opened over ours
  -- (each with back(): the shell's reopen; an error before it's up throws, and the shell has ours back)
  function H.boxes(back)
    local g, PC = H.game(), engine("src.core.game4.field.PC")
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
    local g = H.game()
    screen.onAccept = function(...)
      if g.namingScreen == screen then g.namingScreen = nil end
      done(...)
    end
    g.namingScreen = screen
    holdUntil(function() return g.namingScreen ~= screen end)
  end
  local origBegin
  function H.gamePc()
    local ev = H.game() and H.game().events
    if not (origBegin and ev and origBegin(ev, H.PC_SCRIPT)) then error("the PC's script didn't start", 0) end
    holdUntil(function(g) return not (g.events and g.events.thread) and H.free(g) end)
  end
  -- what its PC has besides: the seals on Ball Capsules, and the photos taken with Cameron
  function H.seals(s)
    local C = engine("src.core.game4.BallCapsules")
    local ok, kinds = pcall(C and C.kinds or error, s)
    return ok and type(kinds) == "table" and #kinds or 0
  end
  function H.photoCount(s)
    local A = engine("src.core.game4.PhotoAlbum")
    local ok, n = pcall(A and A.count or error, s)
    return ok and tonumber(n) or 0
  end
  function H.capsules(back)
    local g, E = H.game(), engine("src.core.game4.BallCapsuleEditor")
    if not (E and E.new) then error("no Ball Capsules", 0) end
    local mine
    mine = E.new(g, function()
      if g.pc == mine then g.pc = nil end
      back()
    end)
    g.pc = mine
    holdUntil(function() return g.pc ~= mine end)
  end
  function H.photos(back)
    local g, A = H.game(), engine("src.core.game4.PhotoAlbum")
    if not (A and A.open) then error("no Photo Album", 0) end
    A.open(g, function()
      -- (the album has a tune of its own: the place's again, as the game's script does)
      local Travel = engine("src.core.game4.field.Travel")
      if Travel and Travel.music then pcall(Travel.music, g) end
      back()
    end)
    local mine = g.pc
    holdUntil(function() return g.pc ~= mine end)
  end
  local CARDS = { [0] = "settings", "radio", "map", "phone" }
  function H.gear()
    local g, Menu = H.game(), engine("src.core.game4.FieldMenu")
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
    if not (s and H.free(H.game())) then return false end
    local Phone = engine("src.core.game4.field.Phone")
    if Phone and Phone.stop then pcall(Phone.stop, H.game()) end
    H.sfx(H.SFX.SE_PC_ON)
    return Sh.openDesktop({ session = s, onClose = function()
      -- (as the PC's script does once it's put away: Bill rings about full Boxes)
      if Phone and Phone.checkBoxes then pcall(Phone.checkBoxes, H.game()) end
      if not (deps.ui and deps.ui.shut and deps.ui.shut()) then H.sfx(H.SFX.SE_PC_OFF) end
    end }, "select", nil) == true
  end
  -- (once per process on the engine's module, calling this instance)
  function H.ready(shell)
    Sh, H.shell = shell, shell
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
      if not H.game() or H.game().events ~= ev then return false end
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
    local f, Font = H.game() and H.game().font, engine("src.core.game4.Font")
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
    local ok, r = pcall(Phone and Phone.ringing or error, H.game())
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
    -- (the contest's, the Safari Zone's, the Union Room's: the Pokegear stays the game's, no WoobPad)
    H.padRow = nil
    if H.lent() then return rows end
    for _, e in ipairs(rows) do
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

  return H
end
