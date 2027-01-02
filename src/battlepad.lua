-- The touch battle panel (the option `touchBattle`, off by default): on an upright screen, a battle's commands as big
-- buttons in the empty space under the picture (drawn by src/apps/battlepad_view.lua), the game's bar kept for its
-- words. FireRed, LeafGreen, Ruby, Sapphire, Emerald. Never with Kanto Gear on (its screen has a battle's commands),
-- nor while another mod keeps the battle's own menu away (the engine's battle.bottom_ui_visible).
--
--   Bp = BattlePad(engine, deps)   deps: K, T, view (V), on() -> the option ; eff() -> "detailed" | "limited" | "off" ;
--     gear() -> Kanto Gear's on ; typeName(id) ; se(name) ; haptic(kind) ; now() ; tap(btn) (a real press, for the
--     next step) ; uiMap() -> where WoobleView put the game's picture, or nil ; sprite { start(sp, shiny), stop() } ;
--     reserve(y) -> false when WoobleView's there but can't keep rows free (before 0.21.0) ;
--     gimmicks (src/battle_gimmicks.lua) ; save (mod.save) ; log(fmt, ...)
--   Bp.wrap()                    the game's pieces it stands in, once per process (game.ready)
--   Bp.frame(G, vp, t) -> true   while it's up (the shell: render.hud, nothing else of ours open)
--   Bp.keepsPad() -> true: the touch pad to be left in its place, unseen, while it's up
--   Bp.pointer(ev) -> true | nil ; Bp.isUp() ; Bp.state() (tests, drivers)
--
-- It decides nothing: a button sets the game's own cursor and presses A (or B) in the game's own menu, so PP, Choice
-- Bands, what a move aims at, running and every message are the game's. The commands leave the bar by the battle's
-- draw seeing no menu open while it draws the bar (`_mode` "none" from Ui.draw's first question (Ui.statusHUDVisible) to Ui.voiceoverDim, which it
-- calls right after its menus), the question put back in the bar's one wide window.

local max, min, floor = math.max, math.min, math.floor

-- (moves of a set damage: the types only say whether they hit at all)
local FIXED = { BIDE = true, OHKO = true, SUPER_FANG = true, DRAGON_RAGE = true, LEVEL_DAMAGE = true, PSYWAVE = true,
                COUNTER = true, SONICBOOM = true, MIRROR_COAT = true, ENDEAVOR = true }
-- the game's own words for its commands, in English: ours then, in WoobOS's language; anything else is a translation
-- mod's (or a proper name): kept
local OURS = { FIGHT = "touch.fight", BAG = "touch.bag", ["POKéMON"] = "touch.pokemon", ["POKEMON"] = "touch.pokemon",
               RUN = "touch.run", BALL = "touch.ball", BAIT = "touch.bait", ROCK = "touch.rock",
               ["GO NEAR"] = "touch.near", YES = "touch.yes", NO = "touch.no", Yes = "touch.yes", No = "touch.no" }
-- where a direction goes from each command, as they stand here: FIGHT over BAG, RUN, POKéMON
local NAV = { [1] = { left = 2, right = 3, down = 4 }, [2] = { up = 1, right = 4 },
              [3] = { up = 1, left = 4 }, [4] = { up = 1, left = 2, right = 3 } }
-- a double battle's four as they stand: the foes' far side first, ours under them
local SPOT = { 3, 1, 0, 2 }
local SPOT_OF = { [3] = 1, [1] = 2, [0] = 3, [2] = 4 }
local DIRS = { "left", "right", "up", "down" }
local BACK, ALL, GIMMICK, NEXT, AUX, BALL = 9, 10, 11, 12, 13, 14
local LIFT = 0.45            -- the panel kept over everything this long after a scene: the black lifting off the battle
local MIN_ROOM = 0.30        -- the room under the picture it needs, of the window's width
-- the room asked of WoobleView (`deps.reserve`), of the window's width: this share of the rows the picture (3:2) leaves
-- free, so that the picture keeps its place whatever stands on it, no more than MOST_ROOM
local SHARE, MOST_ROOM = 0.47, 0.75
local RISE, ENTER = 0.42, 0.34
local SWEEP, SWEEP_EVERY = 1.15, 7
local DOWN, HOLD, UP = 0.05, 0.10, 0.10
local FRESH = 0.5            -- (seconds the last frame drawn still counts as up)
local OMNI_FOOT = 0.032
local MOST = 6               -- the most answers it has buttons for
local SETTLE = 0.15          -- (seconds the commands are there after the words before they take a press: a last tap on isn't FIGHT)
local TAKEN = 0.4             -- (seconds a press waits for the game's menu to take it: by the clock, however many frames)
local HELD = 0.45            -- (seconds a move is held to pick it up)
local AWAY = 0.25            -- (seconds undrawn after which it comes back afresh: a screen of ours was over it)
local GREY = { 120, 124, 140 }

return function(engine, deps)
  local Bp = {}
  local K, T, V = deps.K, deps.T, deps.view
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
  end
  local function now() return deps.now and deps.now() or love.timer.getTime() end
  local function ui() return engine("src.core.game3.battle.ui") end
  local function battle() return engine("src.core.game3.battle") end
  local function choiceMod() return engine("src.ui.game3.choice") end

  local st = nil               -- the battle it's up for
  local upAt, shownAt = -10, -10
  local sceneAt, scene, afterWords = -10, nil, false
  local press = nil            -- { ptr, id, scene, at, inside, out (let go at), act (still to do) }
  local pend = nil             -- the button to press in the game's menu, at its next input
  local focus = false
  local dataAt, dataKey = -10, nil
  local foot, footAt = nil, -10
  local hintHold, hintPut = "", ""
  local metIn, metNow, met = nil, {}, nil   -- the battle followed, the species out in it, those of battles before
  local sizeKey = nil
  local spriteSp, spriteShiny = nil, nil

  -- what's drawn (src/apps/battlepad_view.lua says what each is)
  local M = { scene = "wait", sel = 1, focus = false, c1 = { 120, 124, 140 }, c2 = { 120, 124, 140 },
              mine = {}, labels = { "", "", "", "" }, moves = { {}, {}, {}, {} }, nMoves = 0,
              targets = { {}, {}, {}, {} }, choices = {}, nChoices = 0, effWords = {}, back = "", tap = "",
              gim = { n = 0 }, gimWord = "" }
  local foes = {}
  local WANT1, WANT2 = GREY, GREY

  function Bp.isUp() return st ~= nil and now() - shownAt < FRESH end

  -- (the tutorials that play themselves -- the Old Man, Wally, the Pokédude: the game's menu shows what they pick)
  local function auto(Ui, b)
    return Ui._wally ~= nil and Ui._wally ~= false or b ~= nil and (b.oldManTutorial or b.pokedude) and true or false
  end
  -- "command" | "moves" | "target" while the game waits for one, else nil
  local function asking(Ui)
    if not Ui or Ui._headless or auto(Ui, Ui._st) then return nil end
    local m = Ui._mode
    return m == "menu" and "command" or m == "moves" and "moves" or m == "target" and Ui._target and "target" or nil
  end

  -- ------- the words
  local labelKey, labelMade = nil, nil
  local function shout(s) return K.upper and K.upper(s) or s:upper() end
  local function mine(s)
    local k = OURS[s]
    return shout(k and T(k) or s)
  end
  -- the four commands as the game has them (its menu's text, a translation mod's where there is one)
  local function commandWords(safari)
    local key = safari and "gText_SafariZoneMenu" or "gText_BattleMenu"
    local code = T.code and T.code() or "en"
    if labelMade and labelKey == key .. code then return labelMade end
    local Rom, Strings = engine("src.core.game3.rom_text"), engine("src.core.Strings")
    local list, buf = {}, ""
    local function put()
      if buf ~= "" then list[#list + 1] = mine(tostring(Strings and call(Strings.get, buf, key) or buf)) end
      buf = ""
    end
    for _, seg in ipairs(Rom and call(Rom.ir, key) or {}) do
      if seg.t == "text" then buf = buf .. tostring(seg.s)
      elseif seg.t == "tag" and seg.tag then
        -- (Hoenn's Safari Zone: the item's name in the game's small letters, a tag of its own)
        buf = buf .. (tostring(seg.tag):find("POKEBLOCK", 1, true) and "POKéBLOCK" or tostring(seg.tag))
      elseif seg.t == "nl" or (seg.t == "ext" and seg.cmd == 19) then put() end
    end
    put()
    if #list < 4 then
      list = safari and { mine("BALL"), mine("BAIT"), mine("ROCK"), mine("RUN") }
        or { mine("FIGHT"), mine("BAG"), mine("POKéMON"), mine("RUN") }
    end
    labelKey, labelMade = key .. code, list
    return list
  end

  -- ------- how well a move does on a foe: 4, 2, 1, 0.5, 0.25, 0 ; nil: nothing to say (a status move, a foe not
  -- known yet with Limited). By the type chart alone, as the party's matchups: no abilities, weather or items
  local function known(b, foe)
    if deps.eff() ~= "limited" then return true end
    local P, Dex = engine("src.core.game3.pokemon"), engine("src.core.game3.dex")
    local dex = b.session and b.session.dex or b.dex
    local sp = P and foe.mon and call(P.speciesOf, foe.mon)
    if not sp then return false end
    if met and met[call(P.national, sp) or sp] then return true end
    return Dex ~= nil and dex ~= nil and call(Dex.isCaught, dex, sp) == true
  end
  -- the species met in battles, kept with the save (National numbers): the Pokédex's own "seen" is no guide -- the game
  -- sets it as a battle starts, WoobleSpawns for one spotted on a route. A save without the record yet starts it from
  -- its Pokédex. A battle's own go in once it's over
  local function follow(b)
    if metIn and metIn ~= b then
      local store = deps.save and call(deps.save.get, deps.save, "met")
      if type(store) == "table" and next(metNow) then
        for n in pairs(metNow) do store[n] = true end
        call(deps.save.set, deps.save, "met", store)
      end
      for n in pairs(metNow) do metNow[n] = nil end
      metIn, met = nil, nil
    end
    if not b then return end
    local P = engine("src.core.game3.pokemon")
    if metIn ~= b then
      metIn = b
      met = deps.save and call(deps.save.get, deps.save, "met") or nil
      if type(met) ~= "table" then
        met = {}
        -- (all but the ones just met: the game has marked them already)
        local dex = b.session and b.session.dex or b.dex
        local now1, now2 = b.enemy and b.enemy.mon, b.battlers and b.battlers[3] and b.battlers[3].mon
        now1, now2 = now1 and P and call(P.speciesOf, now1), now2 and P and call(P.speciesOf, now2)
        for sp, on in pairs(dex and type(dex.seen) == "table" and dex.seen or {}) do
          sp = tonumber(sp)
          if sp and on and on ~= 0 and sp ~= now1 and sp ~= now2 and P then met[call(P.national, sp) or sp] = true end
        end
        if deps.save then call(deps.save.set, deps.save, "met", met) end
      end
    end
    for i = 1, b.double and 3 or 1, 2 do
      local f = i == 1 and b.enemy or b.battlers and b.battlers[i]
      local sp = f and f.mon and P and call(P.speciesOf, f.mon)
      if sp and sp ~= 0 then metNow[call(P.national, sp) or sp] = true end
    end
  end
  local fixedIds
  local function effect(b, mover, slot, def, foe)
    if not (def and foe and foe.mon) or b.ghostBattle then return nil end
    if (tonumber(def.power) or 0) <= 0 or not known(b, foe) then return nil end
    local Types, Ui = engine("src.core.game3.battle.types"), ui()
    local Ids, Damage = engine("src.core.game3.battle.effect_ids"), engine("src.core.game3.battle.damage")
    if not Types then return nil end
    if not fixedIds and Ids then
      fixedIds = {}
      for name in pairs(FIXED) do if Ids[name] then fixedIds[Ids[name]] = true end end
    end
    local t = tonumber(call(Ui.moveTypeOf, mover.mon, slot, def)) or tonumber(def.type) or 0
    local e = tonumber(def.effect)
    if Ids and Damage and e and e == Ids.HIDDEN_POWER then
      local _, ht = call(Damage.hiddenPower, mover.mon)
      t = tonumber(ht) or t
    end
    local k = tonumber(call(Types.effectiveness, t, foe.type1, foe.type2))
    if not k then return nil end
    if e and fixedIds and fixedIds[e] and k > 0 then k = 1 end
    return k
  end

  local function status(mon)
    local P = engine("src.core.game3.pokemon")
    if not mon or (tonumber(mon.species) or 0) == 0 then return nil end
    if mon.isEgg or (P and call(P.isEgg, mon) == true) then return nil end
    if (tonumber(mon.hp) or 0) <= 0 then return "out" end
    local s = mon.status1 or mon.status
    if (s and s ~= 0 and s ~= "" and s ~= "none") or (tonumber(mon.sleep) or 0) > 0 then return "hurt" end
    return "ok"
  end
  local function active(Ui, b)
    local State = engine("src.core.game3.battle.state")
    return b.double and State and call(State.battler, b, Ui._active or 0) or b.player
  end
  local function nameOf(mon)
    local P = engine("src.core.game3.pokemon")
    local s = tostring(P and call(P.displayName, mon) or mon.nickname or mon.name or "")
    -- (a species' name in its own case; a nickname as it was given)
    local own = P and call(P.name, call(P.speciesOf, mon))
    return s == own and T.titled and T.titled(s) or s
  end

  -- the moves, as the game's menu has them while it draws it (Bp.onDim): Galar Rising's Max Moves and WoobleDex's
  -- Z-Moves are in the Pokémon's place only then. Made again when they, or their PP, change, and twice a second
  -- (a foe sent out)
  local movesAt, movesMade, movesSig = -10, -10, {}
  local function readMoves(Ui, b, who)
    local mon = who and who.mon
    local State, Moves = engine("src.core.game3.battle.state"), engine("src.core.game3.battle.moves")
    M.nMoves = 0
    if mon and mon.moves and Moves then
      -- (the foes a move could meet: tagged in a double battle only when it does the same to both)
      local one, two
      if b.double then
        for id = 1, 3, 2 do
          if State and call(State.isAlive, b, id) then
            if one then two = State.battler(b, id) else one = State.battler(b, id) end
          end
        end
      else one = b.enemy end
      for i = 1, 4 do
        local mv = mon.moves[i]
        if not mv or mv == 0 or mv == "" then break end
        local def = call(Moves.get, mv)
        local v = M.moves[i]
        local pp = mon.pp and tonumber(mon.pp[i]) or 0
        local full = mon.maxPp and tonumber(mon.maxPp[i]) or (def and tonumber(def.pp)) or pp
        local name = tostring(call(Moves.displayName, mv) or "")
        v.n = T.titled and T.titled(name) or name
        -- (with Z-Power picked, a move with no Z-Move is a dash: an empty place)
        v.none = name == "-" or name == ""
        v.t = def and tonumber(call(Ui.moveTypeOf, mon, i, def)) or 0
        v.tn = shout(deps.typeName and deps.typeName(v.t) or "")
        v.pp = pp .. "/" .. full
        v.empty = pp <= 0
        if def and V.tell then V.tell(v, deps.class and deps.class(b, who, mv, v.t, def.power), def.power, def.accuracy) end
        v.k = one and effect(b, who, i, def, one) or nil
        if two and effect(b, who, i, def, two) ~= v.k then v.k = nil end
        M.nMoves = i
      end
    end
  end
  local function movesChanged(mon, eff)
    local same = movesSig.mon == mon and movesSig.eff == eff
    for i = 1, 4 do
      local mv, pp = mon.moves and mon.moves[i] or false, mon.pp and mon.pp[i] or false
      if movesSig[i] ~= mv or movesSig[i + 4] ~= pp then same = false end
      movesSig[i], movesSig[i + 4] = mv, pp
    end
    movesSig.mon, movesSig.eff = mon, eff
    return not same
  end

  -- a double battle's four, as they stand (list[i], i as in SPOT): who may be aimed at, how well the move does on each
  local function readAims(Ui, b, who, list)
    local State, P = engine("src.core.game3.battle.state"), engine("src.core.game3.pokemon")
    local Moves, mon, slot = engine("src.core.game3.battle.moves"), who and who.mon, Ui._target.slot
    local mv = mon and mon.moves and mon.moves[slot]
    local def = mv and Moves and call(Moves.get, mv)
    -- (the user itself: only for a move that may pick it)
    local own = def and floor((tonumber(def.target) or 0) / 2) % 2 == 1
    for i = 1, 4 do
      local id, v = SPOT[i], list[i]
      local x = State and State.battler(b, id)
      local here = x and x.mon and not call(State.isAbsent, b, id)
      v.id, v.foe = id, id % 2 == 1
      v.n = here and nameOf(x.mon) or nil
      v.sp = here and P and call(P.speciesOf, x.mon) or nil
      v.on = here and (id ~= Ui._target.battler or own) and true or false
      v.k = v.on and v.foe and effect(b, who, slot, def, x) or nil
    end
  end
  -- a direction among those four: the game's own cursor goes where it points
  local function aimTo(Ui, list, dir)
    local at = SPOT_OF[Ui._target.cursor] or 1
    local to = (dir == "left" or dir == "right") and (at % 2 == 1 and at + 1 or at - 1) or (at <= 2 and at + 2 or at - 2)
    local side = dir == "left" and at % 2 == 1 or dir == "right" and at % 2 == 0
      or dir == "up" and at <= 2 or dir == "down" and at > 2
    if not side and not list[to].on and (dir == "up" or dir == "down") then to = to % 2 == 1 and to + 1 or to - 1 end
    if not side and list[to].on then
      Ui._target.cursor, Ui._target.hidden, Ui._target.blinkCounter = SPOT[to], false, 8
      deps.se("ui.move")
    end
  end

  -- the state drawn, made again when what's asked changes and twice a second (HP, PP, a status)
  local function read(Ui, b, t)
    local P = engine("src.core.game3.pokemon")
    local who = active(Ui, b)
    local mon = who and who.mon
    M.eff = deps.eff()
    M.back, M.tap, M.skip = shout(T("hint.back")), shout(T("touch.tap")), shout(T("hint.skip"))
    hintHold, hintPut = shout(T("touch.hold")), shout(T("touch.put"))
    M.effWords.up, M.effWords.down, M.effWords.none = T("touch.super"), T("touch.weak"), T("touch.none")
    local list = commandWords(b.safari)
    for i = 1, 4 do M.labels[i] = list[i] or "" end
    for i = 1, 6 do
      M.mine[i] = status(b.playerParty and b.playerParty[i])
      -- (the Safari Zone: the party stays out of it)
      if b.safari then M.mine[i] = nil end
      foes[i] = not b.wild and status(b.foeParty and b.foeParty[i]) or nil
    end
    M.foes = not b.wild and foes or nil
    M.balls = not b.safari
    -- (the ground in the colours of the Pokémon out)
    local t1, t2 = who and tonumber(who.type1), who and tonumber(who.type2)
    WANT1 = not b.safari and t1 and K.TYPE[t1] or K.TYPE[12] or GREY
    WANT2 = not b.safari and t2 and K.TYPE[t2] or WANT1
    M.sp = nil
    if not b.safari and mon and P then
      -- (as it stands in the battle: Mega Evolved, a form, transformed)
      M.sp = tonumber(who.species) or call(P.speciesOf, mon)
      if M.sp == 0 then M.sp = call(P.speciesOf, mon) end
      local shiny = call(P.isShiny, mon) == true
      V.shiny = shiny
      if M.sp and deps.sprite and (spriteSp ~= M.sp or spriteShiny ~= shiny) then
        spriteSp, spriteShiny = M.sp, shiny
        pcall(deps.sprite.start, M.sp, shiny, true)
      end
    end
    M.canBack = b.double and Ui._active == 2 and not (b.absent and b.absent[0]) and not b.multi or false
    if t - movesAt > FRESH then readMoves(Ui, b, who) end
    if Ui._target then readAims(Ui, b, who, M.targets) end
  end

  -- ------- each frame
  -- (the renderer makes a table each time it's asked: kept until one of its measures changes, or half a second)
  local rects = { at = -10 }
  local function rectsOf(R, vp, t)
    local up, uw, uh = call(R.uiScale, R), call(R.uiSize, R)
    if rects.r == nil or rects.w ~= vp.width or rects.h ~= vp.height or rects.up ~= up or rects.uw ~= uw or rects.uh ~= uh
      or rects.fill ~= R.uiFill or t < rects.at or t - rects.at >= 0.5 then
      rects.w, rects.h, rects.up, rects.uw, rects.uh, rects.fill, rects.at = vp.width, vp.height, up, uw, uh, R.uiFill, t
      rects.r = call(R.frameRects, R)
    end
    return rects.r
  end
  local function footOf(vp, t)
    local map = deps.uiMap and deps.uiMap()
    if map and tonumber(map.y) and tonumber(map.sy) then
      foot, footAt = map.y + 160 * map.sy, t
    elseif not (foot and t - footAt < FRESH) then
      foot, footAt = nil, -10
      -- (where the renderer puts it: the hud's own viewport is laid out for the touch pad on an upright screen)
      local R = engine("src.render.Renderer")
      local r = R and R.frameRects and rectsOf(R, vp, t)
      if type(r) == "table" and tonumber(r.uoy) and tonumber(r.uvph) then return r.uoy + r.uvph end
      return (tonumber(vp.gameY) or 0) + (tonumber(vp.gameHeight) or 0)
    end
    return foot
  end
  local AREA = { 0, 0, 1, 1 }
  -- (the last row it may use: above a phone's gesture bar)
  local function lowOf(wh)
    local SA = engine("src.core.SafeArea")
    if SA and SA.windowRect then
      local ok, _, sy, _, sh = pcall(SA.windowRect)
      if ok and tonumber(sy) and tonumber(sh) and sy + sh > wh * 0.6 then return min(wh, sy + sh), max(0, sy) end
    end
    return wh, 0
  end
  -- WoobleView told which rows are the panel's, a whole battle long (the Bag over it too: no jump coming back). Without it
  -- its picture stands centred by the foe's HP box, and a big Pokémon, pushing that up, sinks the bar into the panel
  local reserved = false
  -- A mod may lay the battle out by the touch pad (above it while it's there, down to the window's foot when it isn't):
  -- the pad put away for the panel then takes the panel's room, the panel goes, the pad's back, and so on every frame.
  -- `padStays`: the pad left in its place, unseen (the shell) -- at once under a WoobleView that can't keep rows free,
  -- else from the first time the room goes right after the panel came. Still no room then: not in this battle
  local padStays, lostAt, noRoomFor = false, -10, nil
  function Bp.keepsPad() return padStays end
  local function lostRoom(b, t)
    if t - lostAt > 1.5 then
      lostAt = t
    elseif not padStays then
      padStays, lostAt = true, -10
    else
      noRoomFor = b
    end
  end
  local function reserve(vp)
    if not deps.reserve then return end
    local ww, wh = tonumber(vp.width) or 0, tonumber(vp.height) or 0
    local B, Ui = battle(), ui()
    local y
    if V and deps.on() and not (deps.gear and deps.gear()) and ww > 0 and wh > ww and B and Ui and B.isActive and B.isActive()
      and Ui._st and not Ui._headless and not (deps.omni and deps.omni()) then
      local Skin = engine("src.core.TouchSkin")
      local low, high = lowOf(wh)
      local share = min(MOST_ROOM, ((low - high) / ww - 2 / 3) * SHARE)
      if not (Skin and Skin.active) and share >= MIN_ROOM then y = floor(low - share * ww) end
    end
    if (y or reserved) and deps.reserve(y) == false then padStays = true end
    reserved = y ~= nil
  end
  -- whether it goes up, and where: the window's width under the picture, down to the last safe row
  local function room(vp, t, lower)
    local ww, wh = tonumber(vp.width) or 0, tonumber(vp.height) or 0
    if ww <= 0 or wh <= ww then return nil end
    local Skin = engine("src.core.TouchSkin")
    if Skin and Skin.active then return nil end
    -- (OmniUI's console comes a little under the picture's foot)
    local y = floor(footOf(vp, t) + (lower and ww * OMNI_FOOT or 0) + 0.5)
    local low = lowOf(wh)
    -- (a row of rounding, where WoobleView kept just that much)
    if low - y + 2 < ww * MIN_ROOM then return nil end
    AREA[1], AREA[2], AREA[3], AREA[4] = 0, y, ww, low - y
    return AREA
  end
  -- (one of the game's own screens over the battle: its Bag, its Pokémon menu, a summary, the naming screen)
  local function gameScreen(Ui)
    if Ui._mode == "bag" or Ui._mode == "party" then return true end
    for i = 1, 3 do
      local m = engine(i == 1 and "src.ui.game3.summary_menu" or i == 2 and "src.ui.game3.bag_menu" or "src.ui.game3.party_menu")
      if m and m.isOpen and call(m.isOpen) then return true end
    end
    -- (its evolution: B stops one, and a move learned asks; a list longer than the panel has room for)
    local Evo, C = engine("src.ui.game3.evolution_scene"), choiceMod()
    if Evo and Evo.open == true then return true end
    if C and C.active and type(C.options) == "table" and #C.options > MOST then return true end
    local Stack = engine("src.ui.game3.stack")
    return Stack ~= nil and Stack.top ~= nil and Stack.top() ~= nil
  end
  local omni = false
  local function wanted()
    if not (V and deps.on()) or (deps.gear and deps.gear()) then return nil end
    local B, Ui = battle(), ui()
    if not (B and Ui and B.isActive and B.isActive()) then return nil end
    local b = Ui._st
    if not b or Ui._headless or gameScreen(Ui) then return nil end
    -- (another mod has the battle's menu: it stands aside -- but for OmniUI, which has no touch of its own: its console
    -- is the info over the panel's buttons)
    omni = false
    if Ui.bottomUIVisible and call(Ui.bottomUIVisible) == false then
      omni = deps.omni ~= nil and deps.omni() == true
      if not omni then return nil end
    end
    return b, Ui
  end

  local gimFor, gimCode = nil, nil
  -- (SELECT's own rule, and not with a gimmick's moves in the Pokémon's place)
  local function canMove(Ui, b)
    local Swap = engine("src.core.game3.battle.move_swap")
    return Swap ~= nil and not M.gim.on and call(Swap.canStart, b, active(Ui, b)) == true
  end
  -- (START on a battle's commands: another mod's, by the engine's hook)
  local function auxWanted()
    local Run = engine("src.mods.Runtime")
    return Run ~= nil and call(Run.wantsHook, "battle.menu_auxiliary") == true
  end
  local function sceneNow(Ui)
    local C = choiceMod()
    if C and C.active and type(C.options) == "table" and #C.options > 0 and #C.options <= MOST then return "choice", C end
    return asking(Ui) or "wait", C
  end
  local function selOf(Ui, C)
    if scene == "command" then return Ui._menuIndex or 1
    elseif scene == "moves" then return Ui._swap and Ui._swap.cursor + 1 or Ui._moveIndex or 1
    elseif scene == "target" then return Ui._target and SPOT_OF[Ui._target.cursor] or 1
    elseif scene == "choice" then return C.cursor or 1 end
    return 0
  end
  local function drop()
    if st and deps.sprite then pcall(deps.sprite.stop) end
    st, scene, press, pend, dataKey, spriteSp, foot = nil, nil, nil, nil, nil, nil, nil
  end
  Bp.drop = drop

  -- (a press carried out: the game's cursor put on it and A, or B, at its menu's next input)
  local function act(id)
    if id == BALL then
      deps.ball.press(true)
      return
    end
    if id == ALL or id == AUX then
      deps.tap(id == ALL and "a" or "start")
      return
    end
    pend = { id = id, scene = scene, till = now() + TAKEN }
  end

  local function pressStep(t)
    M.pressId, M.pressK = nil, 0
    if not press then return end
    if press.scene ~= scene then press = nil return end
    local k = min(1, (t - press.at) / DOWN)
    if press.out then
      -- (a quick tap is still seen going down)
      local from = max(press.out, press.at + HOLD)
      if t >= from then
        if press.act then
          press.act = nil
          act(press.id)
        end
        k = 1 - (t - from) / UP
        if k <= 0 then press = nil return end
      end
    elseif not press.inside then
      k = 0
    end
    M.pressId, M.pressK = press.id, k
    -- (a move held: picked up, to change places with the next one tapped -- SELECT's work)
    if scene == "moves" and press.inside and not press.out and not M.from and press.id and press.id <= M.nMoves
      and M.nMoves > 1 and t - press.at >= HELD and M.hold then
      pend = { id = press.id, scene = scene, till = t + TAKEN, lift = true }
      press = nil
      deps.se("ui.pick")
      if deps.haptic then deps.haptic("land") end
    end
  end

  -- A gimmick's scene (Mega Evolution, Dynamax) is drawn over the whole window after everything of ours: the panel is
  -- drawn once more round it all then, not in its own place. The outer hook is held only for the scene and the black
  -- lifting after it (a hook wrapped makes garbage every frame), and put on from the battle's draw: never while the
  -- hooks are being walked
  local overOff, cutAt, overDue, overVp = nil, -10, false, nil
  local function letGo()
    if overOff then overOff() end
    overOff, overDue = nil, false
  end
  local function drawOver(G)
    if overDue and overVp and Bp.isUp() then
      overDue = false
      V.draw(G, overVp, AREA, M, now())
    elseif now() - cutAt > LIFT then
      letGo()
    end
  end
  local function watchScene()
    if not (deps.over and deps.gimmicks and deps.gimmicks.scene) then return end
    if deps.gimmicks.scene() then
      cutAt = now()
      if not overOff then overOff = deps.over(drawOver) end
    end
  end

  function Bp.frame(G, vp, t)
    t = t or now()
    -- (which species it has met: followed upright or not, while the option's on)
    if deps.on() then
      local B, U = battle(), ui()
      follow(B and U and B.isActive and B.isActive() and U._st or nil)
    end
    reserve(vp)
    local b, Ui = wanted()
    if noRoomFor and noRoomFor ~= b then noRoomFor = nil end
    local area = b and noRoomFor ~= b and room(vp, t, omni)
    if not area then
      if b and st == b and noRoomFor ~= b then lostRoom(b, t) end
      if st then drop() end
      return false
    end
    if st == b and t - shownAt > AWAY then
      -- (back from under the Bag, the party, a scene: what was held down is long let go, the Pokémon's picture theirs)
      press, pend, spriteSp, dataKey, scene = nil, nil, nil, nil, nil
    end
    if st ~= b then
      drop()
      st, upAt = b, t
      M.c1[1], M.c1[2], M.c1[3] = GREY[1], GREY[2], GREY[3]
      M.c2[1], M.c2[2], M.c2[3] = GREY[1], GREY[2], GREY[3]
      if V.flush then V.flush() end
    end
    -- (a window of another size: what was painted for the old one may have gone blank)
    local size = vp.width * 10000 + vp.height
    if sizeKey ~= size then
      if sizeKey and V.flush then V.flush() end
      sizeKey = size
    end
    local s, C = sceneNow(Ui)
    if s ~= scene then
      afterWords = scene == "wait"
      scene, sceneAt, dataKey = s, t, nil
      if s ~= "wait" then pend = nil end
    end
    local key = (Ui._active or 0) + 1
    if dataKey ~= key or t - dataAt > 0.5 or t < dataAt then
      dataKey, dataAt = key, t
      local ok, err = pcall(read, Ui, b, t)
      if not ok and deps.log then deps.log("the battle panel's state: %s", tostring(err)) end
    end
    if s == "choice" then
      M.nChoices = #C.options
      for i = 1, M.nChoices do
        local o = C.options[i]
        if M.choices[-i] ~= o then M.choices[-i], M.choices[i] = o, mine(tostring(o)) end
      end
    end
    M.scene, M.focus, M.sel = s, focus, selOf(Ui, C)
    -- (a move picked up ; the gimmick to pick, WoobleDex's or Galar Rising's, asked as the menu's open)
    M.from = s == "moves" and Ui._swap and Ui._moveIndex or nil
    M.gim.kind = nil
    if s == "moves" and deps.gimmicks and not M.from then
      local kind = deps.gimmicks.read(M.gim)
      if kind and (gimFor ~= kind or gimCode ~= M.back) then
        gimFor, gimCode, M.gimWord = kind, M.back, shout(T("touch.gim." .. kind))
      end
    end
    M.hold = s == "moves" and (M.from and hintPut or canMove(Ui, b) and hintHold) or nil
    M.ball = s == "command" and deps.ball and deps.ball.offer() or nil
    M.aux = s == "command" and (b.double and "HP" or auxWanted() and "START") or nil
    local Msg = engine("src.ui.game3.message")
    local Grow = engine("src.ui.game3.stat_growth")
    M.waiting = s == "wait" and ((Msg and Msg.isWaiting and call(Msg.isWaiting) and true)
      or (Grow and Grow.isOpen and call(Grow.isOpen) and true)) or false
    M.cut = s == "wait" and overOff ~= nil and t - cutAt < 0.1
    if M.cut then M.waiting = true end
    for i = 1, 3 do
      M.c1[i] = M.c1[i] + (WANT1[i] - M.c1[i]) * 0.08
      M.c2[i] = M.c2[i] + (WANT2[i] - M.c2[i]) * 0.08
    end
    pressStep(t)
    local since = t - sceneAt
    M.enter = s == "wait" and 1 or min(1, since / ENTER)
    local w = (since - 0.12) % SWEEP_EVERY
    M.sweep = s ~= "wait" and since > 0.12 and w < SWEEP and w / SWEEP or nil
    -- (up from under the screen as the battle starts)
    local e = min(1, (t - upAt) / RISE)
    e = 1 - (1 - e) ^ 3
    area[2] = area[2] + (vp.height - area[2]) * (1 - e)
    -- (a press the menu never took -- it closed under it: a question's answer as a real button then)
    if pend then
      if t > pend.till then
        local p = pend
        pend = nil
        if p.scene == "choice" and s == "choice" and C.active then
          C.cursor = p.id
          deps.tap("a")
        end
      end
    end
    if overOff and t - cutAt <= LIFT then
      overVp, overDue = vp, true
    else
      V.draw(G, vp, area, M, t)
    end
    shownAt = t
    return true
  end

  function Bp.pointer(ev)
    if type(ev) ~= "table" or not Bp.isUp() then return nil end
    -- (in the game's own part of the window, where it's drawn: another mod may have given it a part)
    local x, y = tonumber(ev.gameX) or tonumber(ev.x) or 0, tonumber(ev.gameY) or tonumber(ev.y) or 0
    if ev.phase == "pressed" then
      if ev.insideGame == false or not V.inside(x, y) then return nil end
      if afterWords and scene ~= "wait" and now() - sceneAt < SETTLE then return true end
      if press and not press.out then return true end
      -- (a quick second tap: the first one's press still to be carried out goes now, never lost)
      if press and press.act and press.scene == scene then act(press.id) end
      local id = V.hitAt(x, y)
      focus = false
      if id then
        press = { ptr = ev.id, id = id, scene = scene, at = now(), inside = true }
        if id ~= ALL then
          deps.se(id == BACK and "ui.back" or id == NEXT and "ui.option" or id == GIMMICK and "ui.toggle"
            or M.from and "ui.put" or "ui.confirm")
          if deps.haptic then deps.haptic("select") end
        end
      else
        press = { ptr = ev.id, scene = scene, at = now(), inside = false }
      end
      return true
    end
    local p = press
    if not p or p.out or p.ptr ~= ev.id then return nil end
    if ev.phase == "moved" then
      p.inside = p.id ~= nil and V.hitAt(x, y) == p.id
    elseif ev.phase == "released" then
      -- (the words tapped along: at once; a button once it's been seen going down)
      if p.id == ALL and V.inside(x, y) then
        press = nil
        act(ALL)
      elseif p.id and V.hitAt(x, y) == p.id then p.out, p.act = now(), true
      else press = nil end
    elseif ev.phase == "cancelled" then
      press = nil
    end
    return true
  end

  -- ------- the game's side
  -- (an input with one press in it, everything else the real one's)
  local SYN = { key = nil, real = nil }
  function SYN.wasPressed(_, k) return k == SYN.key end
  function SYN.isDown() return false end
  setmetatable(SYN, { __index = function(_, k)
    local r = rawget(SYN, "real")
    return type(r) == "table" and r[k] or nil
  end })
  -- (our button has already sounded: not the game's select sound on top)
  local quietOrig
  local function quiet(id, ...)
    local Ids = engine("src.core.game3.se_ids")
    if Ids and id == Ids.SE_SELECT then return end
    return quietOrig(id, ...)
  end
  local function feed(inner, input, key, hush, ...)
    SYN.real, SYN.key = input, key
    local Audio = hush and engine("src.core.game3.audio") or nil
    local orig = Audio and Audio.playSe
    if orig then quietOrig, Audio.playSe = orig, quiet end
    local ok, r = pcall(inner, SYN, ...)
    if orig and Audio.playSe == quiet then Audio.playSe = orig end
    SYN.real, SYN.key = nil, nil
    if not ok then error(r, 0) end
    return r
  end
  -- (another mod's press, its select sound left out as the game's is)
  local function hushed(f)
    local Audio = engine("src.core.game3.audio")
    local orig = Audio and Audio.playSe
    if orig then quietOrig, Audio.playSe = orig, quiet end
    pcall(f)
    if orig and Audio.playSe == quiet then Audio.playSe = orig end
  end
  local function dirOf(input)
    for i = 1, 4 do if input:wasPressed(DIRS[i]) then return DIRS[i] end end
  end
  function Bp.onInput(inner, input, ...)
    if not (input and input.wasPressed and Bp.isUp()) then return inner(input, ...) end
    local Ui, C = ui(), choiceMod()
    local p = pend
    if p then
      pend = nil
      local s = sceneNow(Ui)
      if s == p.scene then
        local id = p.id
        if id == BACK then return feed(inner, input, "b", true, ...) end
        if id == GIMMICK or id == NEXT then
          if deps.gimmicks then hushed(id == GIMMICK and deps.gimmicks.press or deps.gimmicks.cycle) end
          movesMade = -10
          return feed(inner, input, nil, false, ...)
        end
        if s == "command" then
          Ui._menuIndex = id
        elseif s == "moves" then
          if Ui._swap then
            Ui._swap.cursor = id - 1
          else
            Ui._moveIndex = id
            if Ui._moveCursor and Ui._st and Ui._st.double then Ui._moveCursor[Ui._active or 0] = id end
            if p.lift then return feed(inner, input, "select", true, ...) end
          end
        elseif s == "target" then
          Ui._target.cursor = SPOT[id]
        elseif s == "choice" then
          C.cursor = id
        end
        return feed(inner, input, "a", true, ...)
      end
    end
    local dir = dirOf(input)
    if dir or input:wasPressed("a") or input:wasPressed("b") then focus = true end
    if not dir then return inner(input, ...) end
    -- (the buttons aren't where the game's menu had them: a direction goes where it points here)
    local s = sceneNow(Ui)
    if s == "command" then
      local to = NAV[Ui._menuIndex or 1] and NAV[Ui._menuIndex or 1][dir]
      if to then
        Ui._menuIndex = to
        if Ui._actionCursor then Ui._actionCursor[Ui._active or 0] = to end
        deps.se("ui.move")
      end
      return feed(inner, input, nil, false, ...)
    elseif s == "target" then
      aimTo(Ui, M.targets, dir)
      return feed(inner, input, nil, false, ...)
    elseif s == "choice" and M.nChoices <= 2 and (dir == "left" or dir == "right") then
      return feed(inner, input, dir == "left" and "up" or "down", false, ...)
    end
    return inner(input, ...)
  end

  local hidden, drawing = nil, false
  -- the question, where the bar's one window has its words
  local function prompt(Ui)
    local Chrome, Text, Prof = engine("src.ui.game3.battle_chrome"), engine("src.core.game3.battle.battle_text"),
      engine("src.core.game3.profile")
    local b = Ui._st
    if not (Chrome and Text and Prof and b) then return end
    local s
    if hidden == "moves" and Ui._swap then
      local Rom = engine("src.core.game3.rom_text")
      s = Rom and call(Rom.plain, "gText_BattleSwitchWhich")
    elseif b.safari then
      local BP = engine("src.core.game3.battle.profile")
      s = Text.get(BP.of(b).strings.safariPrompt, { playerName = b.playerName })
    else
      s = Text.get("gText_WhatWillPkmnDo", { active = active(Ui, b), trainer = not b.wild })
    end
    s = tostring(s or "")
    local font = engine(Prof.forSession(Ui._session).font.module)
    local L = Chrome.layout()
    if L == "emerald" then
      local x, y = Chrome.textOrigin(Chrome.WIN.ACTION_PROMPT)
      font.draw(s, x, y, { colors = Chrome.textboxColors(1, 6) })
    elseif L == "rs" then
      font.draw(s, 16, 120, { colors = Chrome.textboxColors(1, 8) })
    else
      local Frlg = engine("src.ui.game3.frlg_font")
      Frlg.draw(s, 10, 122, { colors = Frlg.COLOR.WHITE })
    end
  end

  -- (the battle's draw: no menu open for it until its menus are drawn)
  local function putBack(Ui)
    if hidden then Ui._mode, hidden = hidden, nil end
  end
  function Bp.onDraw(inner, ...)
    drawing = Bp.isUp()
    if drawing then watchScene() end
    local ok, err = pcall(inner, ...)
    drawing = false
    putBack(ui())
    if not ok then error(err, 0) end
  end
  -- (from inside it: Ui.draw asks this before anything else of its own, after every other mod's wrap round it -- theirs
  -- see the menu that's open, whichever was loaded first)
  function Bp.onStatus(inner, ...)
    if drawing then
      local Ui = ui()
      drawing = false
      if not hidden and asking(Ui) then hidden, Ui._mode = Ui._mode, "none" end
    end
    return inner(...)
  end
  function Bp.onFrames(inner, ...)
    inner(...)
    -- (our own battle boxes ask it themselves: src/battleui.lua)
    if hidden and not (deps.asked and deps.asked()) then
      local ok, err = pcall(prompt, ui())
      if not ok and deps.log and not Bp.promptFailed then
        Bp.promptFailed = true
        deps.log("the battle's question: %s", tostring(err))
      end
    end
  end
  function Bp.onDim(inner, ...)
    local Ui = ui()
    if hidden == "moves" then
      local b = Ui._st
      local who = b and active(Ui, b)
      local t = now()
      if who and who.mon and (movesChanged(who.mon, deps.eff()) or t - movesMade > 0.5 or t < movesMade) then
        pcall(readMoves, Ui, b, who)
        movesMade = t
      end
      movesAt = t
    end
    putBack(Ui)
    return inner(...)
  end
  -- (a question's own box: its answers are on the panel)
  function Bp.onChoiceDraw(inner, ...)
    if Bp.isUp() and scene == "choice" then return end
    return inner(...)
  end
  function Bp.wrap()
    local Ui, C = ui(), choiceMod()
    if not (Ui and Ui.draw and Ui.drawMenuFrames and Ui.voiceoverDim and Ui.handleInput) then return false end
    -- (once per process; a mod loaded again takes the place of the last one)
    local slot = Ui.__woobOsPad
    if slot then slot.impl = Bp return true end
    slot = { impl = Bp }
    Ui.__woobOsPad = slot
    local function around(mod, name, method)
      local inner = mod[name]
      if type(inner) ~= "function" then return end
      mod[name] = function(...) return slot.impl[method](inner, ...) end
    end
    around(Ui, "draw", "onDraw")
    around(Ui, "drawMenuFrames", "onFrames")
    around(Ui, "statusHUDVisible", "onStatus")
    around(Ui, "voiceoverDim", "onDim")
    around(Ui, "handleInput", "onInput")
    if C then around(C, "draw", "onChoiceDraw") end
    return true
  end

  function Bp.menuUp() return Bp.isUp() and scene ~= "wait" end
  function Bp.state()
    return { up = Bp.isUp(), scene = scene, m = M, press = press, pend = pend, hidden = hidden, met = met, metNow = metNow }
  end
  -- the menu it has on its buttons while the game draws the bar: "menu" | "moves" | "target" | nil ; the commands' words
  function Bp.asks() return hidden end
  Bp.words, Bp.status = commandWords, status
  Bp.follow = follow
  -- (the gimmick's button is on the panel now: the other mods' own stands back)
  -- (under OmniUI theirs is in its console, and stays)
  function Bp.hosting() return Bp.isUp() and not omni and scene == "moves" and (M.gim.kind ~= nil or M.from ~= nil) end
  Bp.effect, Bp.NAV, Bp.SPOT, Bp.SPOT_OF, Bp.aims, Bp.aimTo, Bp.dirOf = effect, NAV, SPOT, SPOT_OF, readAims, aimTo, dirOf
  return Bp
end
