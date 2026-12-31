-- The Boxes app's model on Black / White: src/gen4/boxes.lua's (its header) over this save's own boxes. They are 24 of
-- 30 (more with src/ds/more_boxes.lua), each a table of its own by place. The rules here (src/core/game5/Storage.lua): the party keeps one that can battle,
-- and early on its first Pokemon; mail stays out; a Shaymin in Sky Forme goes back to Land; nobody is healed. The Battle
-- Box is a second party of six, locked while it's entered in a competition.
--
--   Bx = boxes(under)(host, Gd, Art, deps)

return function(under)
  return function(H, Gd, Art, deps)
    local engine, call = H.engine, Gd.call
    local floor, max = math.floor, math.max
    local SLOTS = 30
    local function S5() return engine("src.core.game5.Storage") end
    local function Mail() return engine("src.core.game5.Mail") end

    local function sheet()
      local STATUS = { "par", "slp", "frz", "brn", "psn", "psn" }
      local NAMES = { "maxHp", "attack", "defense", "speed", "specialAttack", "specialDefense" }
      local TRADED = { [0x7531] = true, [0x7532] = true }
      return {
        owner = function(s, mon)
          local I = engine("src.core.game5.Identity")
          local mine = mon.otId == nil or call(I and I.own, s, mon) == true
          local girl = mon.otGender == 1 or mon.otName == nil and mine and s ~= nil and s.gender == "girl"
          return tostring(mon.otName or (s and s.name) or ""), girl, tonumber(mon.otId or (s and s.trainerId)) or 0, mine
        end,
        -- (an Egg counts its steps down in its friendship)
        eggLeft = function(mon) return tonumber(mon.friendship) or 20 end,
        met = function(mon)
          local at, egg = tonumber(mon.metLocation), tonumber(mon.eggLocation) or 0
          local where = at and at > 0 and not TRADED[at] and Gd.placeName(at) or nil
          if where and deps and deps.placeWord then where = deps.placeWord(where) or where end
          return where, tonumber(mon.metLevel), egg ~= 0, TRADED[at] == true
        end,
        ribbons = function(mon)
          local R = engine("src.core.game5.Ribbons")
          return #(call(R and R.held, mon) or {})
        end,
        friendship = function(mon) return tonumber(call(engine("src.core.game5.Friendship").of, H.game(), mon)) end,
        status = function(mon) return STATUS[mon.status] and "sum.status." .. STATUS[mon.status] or nil end,
        stats = function(mon)
          local R, out, moves = Gd.rules(), {}, {}
          for i, v in ipairs(Gd.stats(mon)) do out[NAMES[i]] = v end
          out.maxHp = Gd.maxHp(mon)
          local d = R and call(R.personal, R, Gd.spOf(mon), mon.form)
          for i, m in ipairs(mon.moves or {}) do moves[i] = { m.id, m.pp, R and call(R.pp, R, m) } end
          local need = d and d.exp and function(lv) return d.exp[lv] end or nil
          return out, tonumber(mon.exp) or need and need(Gd.level(mon)) or nil, need, moves
        end,
      }
    end

    local function own(Bx)
      -- (the boxes read as one row of places: at -> who's there)
      local of
      local row = setmetatable({}, { __index = function(_, at)
        if type(at) ~= "number" or not of then return nil end
        local box = of[floor((at - 1) / SLOTS) + 1]
        return box and box[(at - 1) % SLOTS + 1] or nil
      end })
      local st = {}
      function st.read(s)
        s.boxes = s.boxes or {}
        of = s.boxes
        return row
      end
      function st.lift(s, at)
        local mon = st.read(s)[at]
        if mon then
          s.boxes[floor((at - 1) / SLOTS) + 1][(at - 1) % SLOTS + 1] = nil
          Bx.forget(mon)
        end
        return mon
      end
      function st.drop(s, at, mon)
        st.read(s)
        local b = floor((at - 1) / SLOTS) + 1
        s.boxes[b] = s.boxes[b] or {}
        s.boxes[b][(at - 1) % SLOTS + 1] = mon
        local Pr, R = engine("src.core.game5.Progression"), Gd.rules()
        call(Pr and R and Pr.land, R, mon)
        Bx.forget(mon)
      end
      function st.sync() end
      -- (the Battle Box: up to six kept together, apart from the party and the boxes; `make`: something's going in)
      local NONE = {}
      function st.battle(s, make)
        local box = s and s.battleBox
        if box and box.mons then return box.mons end
        if not (s and make) then return NONE end
        s.battleBox = box or {}
        s.battleBox.mons = {}
        return s.battleBox.mons
      end
      function st.battleLocked(s) return s ~= nil and s.battleBox ~= nil and s.battleBox.locked == true end
      function st.toBox() return true end
      function st.needed() return false end
      -- (the first Pokemon stays in the party until the story lets it go)
      function st.stays(s, leaving, instead)
        local first = tonumber(s.starter)
        if not first or (tonumber(s.stage) or 5) >= 5 then return nil end
        local function partner(mon) return mon ~= nil and mon.id >= first and mon.id <= first + 2 end
        if partner(instead) then return nil end
        local had = false
        for i, mon in ipairs(s.party) do
          local goes
          if type(leaving) == "table" then goes = leaving[i] else goes = i == leaving end
          if partner(mon) then
            if not goes then return nil end
            had = true
          end
        end
        return had and "partner" or nil
      end
      local function hasMail(mon)
        local M = Mail()
        return type(mon) == "table" and mon.item ~= nil and call(M and M.is, mon.item) == true
      end
      return { store = st, sheet = sheet(), hasMail = hasMail, finish = function()
        local names = {}
        local function named(b) return Gd.text(9, 5 + b) end
        function Bx.boxName(s, b)
          local mine = s and s.boxNames and s.boxNames[tostring(b)]
          if type(mine) == "string" and mine ~= "" then return mine end
          names[b] = names[b] or Bx.ownName(b, named)
          return names[b] or "BOX " .. b
        end
        function Bx.rename(s, b, name)
          if not s or type(name) ~= "string" or not name:find("%S") then return end
          s.boxNames = s.boxNames or {}
          s.boxNames[tostring(b)] = name ~= Bx.ownName(b, named) and name or nil
          if not next(s.boxNames) then s.boxNames = nil end
        end
        -- (the last eight are won, four and four)
        function Bx.wallpaperCount(s)
          local t = s and tonumber(s.boxThemes) or 0
          return t >= 3 and 24 or t > 0 and 20 or 16
        end
        function Bx.setWallpaper(s, b, id)
          id = tonumber(id)
          if not (s and id and id >= 1 and id <= Bx.wallpaperCount(s)) then return end
          s.boxWallpapers = s.boxWallpapers or {}
          s.boxWallpapers[tostring(b)] = id - 1 ~= (b - 1) % 16 and id - 1 or nil
          if not next(s.boxWallpapers) then s.boxWallpapers = nil end
        end
        function Bx.holdable(_, id)
          local it = Gd.item(id)
          local M = Mail()
          return it ~= nil and not it.kept and call(M and M.is, it.num) ~= true
        end
        function Bx.isHm(id)
          local Pr, R = engine("src.core.game5.Progression"), Gd.rules()
          return R ~= nil and call(Pr and Pr.hidden, R, tonumber(id)) == true
        end
        Bx.placeName = Gd.placeName
        -- the game's own naming screen, in its event as its Boxes ask
        function Bx.openNaming(s, b, onDone)
          local Story = engine("src.core.game5.Story")
          if not (Story and Story.boxName) then error("no naming screen here", 0) end
          H.run(function(g)
            local name = Story.boxName(g, Bx.boxName(s, b))
            onDone(type(name) == "string" and name:find("%S") and name or nil)
          end)
        end
      end }
    end
    -- (a save that has yet to be given some of the game's own has its count; past that, the engine's)
    local with = { boxes = 24, own = own, storage = "src.core.game5.Storage", boxesOf = function(s, n)
      local given = s and tonumber(s.boxCount)
      return given and given < 24 and given or n
    end }
    for k, v in pairs(deps or {}) do with[k] = v end
    return under(H, Gd, Art, with)
  end
end
