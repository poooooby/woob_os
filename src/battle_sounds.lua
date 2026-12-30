-- A battle's menus with WoobOS's own sounds (option uiSounds), while its commands, moves and answers are drawn by us
-- (Battle UI, Touch Battle): the game plays its one select sound for every step, choice and way back, and that one is
-- swapped for ours by the button that made it. Everything else a battle plays, the words' own beep too, is the game's.
--
--   Bs = BattleSounds(engine, deps)   deps: gen (1 | 2 | 3) ; on() -> the option ; menu() -> a menu of ours is asking ;
--                                     pressed(button) ; se(part)
--   Bs.wrap() (at game.ready, once per process)
--   Bs.moved()                        the Game Boy games: the cursor stepped, which they do without a sound

return function(engine, deps)
  local Bs = {}
  local busy = false
  local function say(part)
    -- (ours not to be had: the part's stand-in is the game's own sound, played through the same door)
    busy = true
    pcall(deps.se, part)
    busy = false
  end
  local function ready() return not busy and deps.on() and deps.menu() == true end
  local function part()
    if deps.pressed("b") then return "ui.back" end
    if deps.pressed("a") then return "ui.confirm" end
    return "ui.move"
  end
  -- -> true: ours has sounded in its place
  function Bs.instead()
    local ok, yes = pcall(ready)
    if not (ok and yes) then return false end
    local okP, p = pcall(part)
    say(okP and p or "ui.move")
    return true
  end
  function Bs.moved()
    local ok, yes = pcall(ready)
    if ok and yes then say("ui.move") end
  end

  function Bs.wrap()
    local M, name
    if deps.gen == 3 then M, name = engine("src.core.game3.audio"), "playSe" else M, name = engine("src.core.Sound"), "play" end
    if type(M) ~= "table" or type(M[name]) ~= "function" then return false end
    local slot = rawget(M, "__woobOsBattleSe")
    if not slot then
      slot = { orig = M[name] }
      M.__woobOsBattleSe = slot
      if deps.gen == 3 then
        M.playSe = function(id, ...)
          if slot.is(id) and slot.instead() then return true end
          return slot.orig(id, ...)
        end
      else
        M.play = function(data, id, ...)
          if slot.is(id) and slot.instead() then return nil end
          return slot.orig(data, id, ...)
        end
      end
    end
    local Ids = deps.gen == 3 and engine("src.core.game3.se_ids") or nil
    if deps.gen == 3 then slot.is = function(id) return Ids ~= nil and id == Ids.SE_SELECT end
    else slot.is = function(id) return id == "Press_AB" or id == "Sfx_ReadText2" end end
    slot.instead = Bs.instead
    return true
  end
  return Bs
end
