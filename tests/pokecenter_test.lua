-- Standalone: luajit mods/woob_os/tests/pokecenter_test.lua [game] (from the gen1recomp root; needs that
-- cart imported, Emerald by default).
--
-- The Pokémon Center (src/healmon.lua, src/pokecenter.lua): the healing machine's monitor over the field. The
-- nurse and her machine stay the game's: in the cart's own scripts the machine (dofieldeffect 25) runs before
-- the heal, so the party read as it starts is the team as it came in. The engine's machine stood in for: nothing
-- shown while it's idle, the monitor on as it starts with the team's health as it was (though the party is healed
-- under it), a row lit for each ball on the tray, the bars filling to full, each topped up, the screen folding
-- away once the machine is done and never before the bars are; an Egg, one Pokémon alone, no party; next to no
-- garbage; the text at 130%.
package.path = "./?.lua;./?/init.lua;" .. package.path

local T = require("tests.modkit")
local GAME = arg[1] or "emerald"
local RSE = not (GAME == "firered" or GAME == "leafgreen")

local clock = 100
local function noop() end
local fontOf = {}
local function newFont(px, size)
  if type(px) ~= "number" then px = size or 12 end  -- (a face's file or its data, then its size)
  local f = fontOf[px]
  if not f then
    f = { getWidth = function(_, s) return #tostring(s) * px * 0.55 end, getHeight = function() return px * 1.2 end,
          getWrap = function(_, s) return 0, { s } end }
    fontOf[px] = f
  end
  return f
end
local G = setmetatable({ newFont = newFont, getFont = function() return newFont(12) end,
                         newMesh = function() error("no meshes headless") end },
                       { __index = function() return noop end })
love = { timer = { getTime = function() return clock end }, graphics = G }

require("src.core.GameVersion").set(GAME)
do
  local CacheBlob = require("src.import.CacheBlob")
  require("src.core.game3.dataset").cache = function()
    return {
      read = function(_, rel)
        local f = io.open(GAME .. "/" .. rel, "rb")
        if not f then return nil end
        local bytes = f:read("*a")
        f:close()
        return CacheBlob.decode(rel, bytes)
      end,
      exists = function(_, rel)
        local f = io.open(GAME .. "/" .. rel, "rb")
        if f then f:close() end
        return f ~= nil
      end,
    }
  end
end

local run = T.sdk.loadMods({ "mods/woob_os" }, { data = {}, generation = 3 })
T.eq(#run.errors, 0, "loads clean (" .. tostring(run.errors[1]) .. ")")
run.loader.events:emit("game.ready", {})
local X = run.loader.exports.woob_os
-- (an update's notice stays out of the way)
if X and X._test and X._test.env.notice then X._test.env.notice.WAIT = math.huge end
-- (the PC's fade in from the field and the pad's slide take time: off here; desktop_test and pad_test check them)
if X and X._test and X._test.desktop and X._test.desktop.FADE then
  X._test.desktop.FADE.IN = 0
  if X._test.pad and X._test.pad.SLIDE then X._test.pad.SLIDE.IN, X._test.pad.SLIDE.OUT = 0, 0 end
end
local K, env = X._test.kit, X._test.env
local Hm = X._test.pokecenter
T.check(Hm ~= nil and type(Hm.draw) == "function", "the healing machine's monitor is made")

-- (the field's picture: 240 x 160 at twice its size)
local VP = { width = 480, height = 320, gameX = 0, gameY = 0, gameWidth = 480, gameHeight = 320, scale = 2 }
local function frame(n)
  local shown = false
  for _ = 1, n or 1 do
    clock = clock + 1 / 60
    shown = Hm.draw(G, VP, clock)
  end
  return shown
end
local function garbageOf(n)
  local best = math.huge
  for _ = 1, 4 do
    collectgarbage("collect")
    collectgarbage("stop")
    local kb = collectgarbage("count")
    for _ = 1, n do
      clock = clock + 1 / 60
      Hm.draw(G, VP, clock)
    end
    best = math.min(best, (collectgarbage("count") - kb) / n)
    collectgarbage("restart")
  end
  return best
end

-- ------- a session with a hurt team
local Bag, Storage = require("src.core.game3.bag"), require("src.core.game3.storage")
local ItemsData, P, Party = require("src.core.game3.items_data"), require("src.core.game3.pokemon"), require("src.core.game3.party")
local function newSession()
  local s = { name = "WOS", playerName = "WOS", bag = Bag.new(), storage = Storage.new(), party = {}, money = 3000,
              flags = {}, vars = {}, gender = 0, gameStats = {} }
  ItemsData.ensureModel(s)
  s.dex = { seen = {}, owned = {}, caught = {} }
  return s
end
local s = newSession()
require("src.core.game3.runtime").getSession = function() return s end
local function sp(nat) return P.speciesFromNational(nat) end
Party.giveMon(s, sp(RSE and 255 or 4), 12)
Party.giveMon(s, sp(25), 9)
Party.giveMon(s, sp(129), 5)
local function hurt()
  for _, mon in ipairs(s.party) do
    mon.hp, mon.status = 1, 0x08
    for k, pp in pairs(mon.pp or {}) do mon.pp[k] = 0 end
  end
end
hurt()
T.eq(#s.party, 3, "a team of three")

-- ------- the cart's own scripts: the machine runs before the heal (the party as it starts is as it came in)
do
  local scripts = dofile(GAME .. "/data/generated/gba/scripts/scripts.lua")
  if type(scripts.scripts) == "table" then scripts = scripts.scripts end
  local lists, before = 0, 0
  for _, list in pairs(scripts) do
    if type(list) == "table" then
      local at
      for i, r in ipairs(list) do
        if r.op == "dofieldeffect" and tonumber(r[1]) == 25 then at = i end
      end
      if at then
        lists = lists + 1
        for i = 1, at - 1 do
          if list[i].op == "special" and tonumber(list[i][1]) == 0 then before = before + 1 end
        end
      end
    end
  end
  T.check(lists >= 1, "the cart's healing machine found (" .. lists .. " list(s))")
  T.eq(before, 0, "no heal before the machine in its own list")
end

-- ------- the engine's machine, stood in for
local Heal = require("src.core.game3.pokecenter_heal")
T.check(type(Heal.isActive) == "function", "the engine's machine can be asked")
local st = Hm.state()
local TM = Hm.TIMING
Heal._fx = nil
T.check(frame(30) == false and st.phase == "off", "the machine idle: nothing over the field")

local was = {}
for i, mon in ipairs(s.party) do was[i] = mon.hp end
Heal._fx = { placed = 0 }
T.check(frame(1) == true and st.phase == "on", "the machine starts: the monitor comes on")
T.eq(st.n, 3, "the team of three on it")
T.check(st.team[1].hp == was[1] and st.team[1].max == s.party[1].maxHp, "its health as it came in")
T.check(st.team[1].name ~= "" and st.team[1].mon == s.party[1], "by name")
-- (the game heals under it: the monitor still shows what they had)
Party.healAll(s.party)
frame(2)
T.check(st.team[1].hp == was[1] and Hm.healthOf(1, clock) == was[1], "the party healed under it: still as it came in")
T.eq(st.lit, 0, "no ball on the tray yet: no row lit")
frame(math.ceil((TM.line + TM.open) * 60) + 2)
Heal._fx.placed = 1
frame(1)
T.eq(st.lit, 1, "a ball on the tray: its row lit")
T.check(st.fillAt == nil, "the bars wait for the last ball")
Heal._fx.placed = 3
frame(1)
T.check(st.lit == 3 and st.fillAt ~= nil, "the last ball: the bars about to fill")
frame(math.ceil((TM.wait + TM.fill * 0.5) * 60))
do
  local hp = Hm.healthOf(1, clock)
  T.check(hp > was[1] and hp < s.party[1].maxHp, ("the first bar on its way (%.1f)"):format(hp))
end
frame(math.ceil((TM.fill + TM.step * 3) * 60))
T.check(Hm.healthOf(3, clock) == s.party[3].maxHp and st.team[3].fullAt ~= nil, "every bar full, each topped up")
T.check(st.offAt == nil, "it stays while the machine runs")
frame(120)
T.check(st.phase == "on" and st.offAt == nil, "and for as long as it does")
-- (warmed up by then: LuaJIT's first traces of its draw land on the heap once)
local perShown = garbageOf(60)
Heal._fx = nil
frame(2)
T.check(st.endAt ~= nil and st.offAt == nil, "the machine done: it stays a moment")
frame(math.ceil(TM.linger * 60) + 2)
T.check(st.offAt ~= nil, "then folds away")
T.check(frame(math.ceil((TM.fold + TM.dot) * 60) + 3) == false and st.phase == "off", "gone: the field alone")
T.check(perShown < 0.5, ("the monitor's draw makes next to no garbage (%.3f KB a frame)"):format(perShown))

-- ------- a machine quicker than the bars: they finish before it goes
hurt()
frame(2)
Heal._fx = { placed = 3 }
frame(3)
Heal._fx = nil
Party.healAll(s.party)
frame(math.ceil((TM.line + TM.open + TM.wait) * 60) + 4)
T.check(st.phase == "on" and st.offAt == nil and st.fillAt ~= nil, "a machine done early: the bars still fill")
frame(math.ceil((TM.fill + TM.step * 3 + TM.linger) * 60) + 4)
T.check(st.offAt ~= nil and st.team[1].fullAt ~= nil, "full, then away")
frame(60)
T.eq(st.phase, "off", "gone")

-- ------- an Egg, one Pokémon alone, no party
do
  local keep = s.party
  local egg = keep[3]
  local isEgg = P.isEgg
  P.isEgg = function(mon) return mon == egg or isEgg(mon) end
  hurt()
  frame(2)
  Heal._fx = { placed = 3 }
  local ok = pcall(frame, 90)
  T.check(ok and st.team[3].egg == true and st.team[2].egg == false, "an Egg on the tray: shown as one")
  Heal._fx = nil
  frame(400)
  P.isEgg = isEgg
  s.party = { keep[1] }
  frame(2)
  Heal._fx = { placed = 1 }
  ok = pcall(frame, 120)
  T.check(ok and st.n == 1 and st.phase == "on", "one Pokémon alone")
  Heal._fx = nil
  frame(400)
  s.party = {}
  frame(2)
  Heal._fx = { placed = 0 }
  T.check(frame(10) == false and st.phase == "off", "no party: no monitor")
  Heal._fx = nil
  s.party = keep
  frame(2)
end

-- ------- the text at 130%, a narrow picture (a Game Boy's 160)
do
  hurt()
  frame(2)
  K.setTextScale(1.3)
  Heal._fx = { placed = 3 }
  local ok, err = pcall(frame, 200)
  T.check(ok, "the monitor at 130% (" .. tostring(err) .. ")")
  K.setTextScale(1)
  local vp = VP
  VP = { width = 480, height = 432, gameX = 0, gameY = 0, gameWidth = 480, gameHeight = 432, scale = 3 }
  ok, err = pcall(frame, 60)
  T.check(ok, "the monitor on a 160-wide picture (" .. tostring(err) .. ")")
  VP = vp
  Heal._fx = nil
  frame(400)
  T.eq(st.phase, "off", "gone")
end

-- ------- every WoobOS theme: the monitor in its colours
do
  local was = K.themeName()
  for _, th in ipairs({ "light", "dark", "oled", "retro", "retroDark", "heartGold", "soulSilver", "white", "black" }) do
    K.setTheme(th)
    hurt()
    frame(2)
    Heal._fx = { placed = 3 }
    local ok, err = pcall(frame, 150)
    T.check(ok and st.theme == th, "the monitor in " .. th .. " (" .. tostring(err) .. ")")
    Heal._fx = nil
    frame(400)
  end
  K.setTheme(was)
end

T.finish("woob_os pokecenter (" .. GAME .. ")")
