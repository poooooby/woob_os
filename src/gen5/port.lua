-- Black and White's answers for the play-tied models: src/gen4/port.lua's (its header; the items' numbers are the same),
-- with this game's own way of making a Pokemon, giving one, trading, levels and the Bag's room.
--
--   Pt = port(under)(host, Gd, deps)

return function(under)
  return function(H, Gd, deps)
    local engine, call = H.engine, Gd.call
    local floor, max, min = math.floor, math.max, math.min
    local Pt = under(H, Gd, deps)
    local function Pr() return engine("src.core.game5.Progression") end

    -- ------- the Bag (999 of each, one of what there's only one of)
    local ONE = { [442] = true, [447] = true, [621] = true, [626] = true }
    function Pt.canGive(s, id, n)
      local I, it = Gd.inventory(), Gd.item(Pt.item(id))
      if not (s and I and it) then return false end
      local has = tonumber(call(I.count, s, it.num)) or 0
      return has + (tonumber(n) or 1) <= ((it.move or ONE[it.num]) and 1 or 999)
    end
    function Pt.hasMail(mon)
      local M = engine("src.core.game5.Mail")
      return type(mon) == "table" and mon.item ~= nil and call(M and M.is, mon.item) == true
    end

    -- ------- a Pokemon made, and given
    local function R(a, b)
      local r = love and love.math and love.math.random or math.random
      return r(a, b)
    end
    function Pt.make(sp, level, opts)
      opts, sp = opts or {}, Gd.def(sp)
      local D, I = Gd.rules(), engine("src.core.game5.Identity")
      local d = sp and D and I and call(D.personal, D, sp)
      if not d then return nil end
      level = max(1, min(100, floor(tonumber(level) or 5)))
      local s = H.session() or {}
      local tid, sid = tonumber(s.trainerId) or 0, tonumber(s.secretId) or 0
      if opts.ot then tid, sid = (tonumber(opts.otId) or R(0, 65535)) % 65536, tonumber(opts.otSecret) or R(0, 65535) end
      -- (its personality for whoever's it is: shiny when asked, else not by chance)
      local function word(shiny, t, x) return call(I.roll, t + x * 65536, d.genderRatio or 0, 2, R(0, 1), shiny and 1 or 0) end
      -- (where it's from: src/ds/origin.lua ; none for a kind a cartridge save has no place for)
      local Or = not opts.asListed and deps and deps.origin or nil
      local shiny, seed, from = opts.shiny, opts.seed, nil
      if Or then from, seed, shiny = Or.start(sp, level, seed, tid, sid, shiny, word) end
      local pid = from or word(shiny, tid, sid)
      local mon = pid and call(D.mon, D, sp, level, nil, nil, pid)
      if not mon then return nil end
      call(I.formless, D, mon)
      mon.shiny = shiny and true or nil
      if type(opts.ivs) == "table" then
        for i, k in ipairs(Pt.ORDER) do mon.ivs[i] = max(0, min(31, floor(tonumber(opts.ivs[k]) or mon.ivs[i]))) end
      end
      mon.ball = opts.ball or 4
      if opts.ot then
        mon.otName, mon.otId, mon.otSecret, mon.otGender = opts.ot, tid, sid, opts.otGender or 0
        mon.metLocation, mon.metLevel = 0x7532, level
        local t = os.date("*t")
        mon.metOn = { t.year % 100, t.month, t.day }
      end
      if from then Or.stamp(mon, seed, s) end
      mon.iv = mon.ivs[1]
      call(Pr().refresh, D, mon)
      return mon
    end
    function Pt.mark(s, sp, mon)
      local P = engine("src.core.game5.Party")
      sp = Gd.def(sp)
      if not (s and sp) then return end
      s.seen, s.caught = s.seen or {}, s.caught or {}
      if not (P and pcall(P.register, s, mon or { id = sp, gender = 0 })) then
        s.seen[tostring(sp)], s.caught[tostring(sp)] = true, true
      end
    end
    function Pt.give(s, mon)
      if not (s and mon) then return nil end
      local Bx = deps and deps.bx and deps.bx()
      s.party = s.party or {}
      if not mon.metLocation and not Gd.isEgg(mon) then call(engine("src.core.game5.Identity").met, H.game(), s, mon) end
      local where
      if #s.party < 6 then
        s.party[#s.party + 1] = mon
        where = "party"
      elseif Bx and Bx.putAway(s, mon) then
        where = "pc"
      end
      if where and not Gd.isEgg(mon) then Pt.mark(s, Gd.spOf(mon), mon) end
      return where
    end

    -- ------- traded, levelled, trained
    function Pt.tradeTarget(mon)
      local D, s = Gd.rules(), H.session()
      if not (D and s) or type(mon) ~= "table" or Gd.isEgg(mon) then return nil end
      local got = call(Pr().target, D, s, mon, { trade = true })
      return got and got.id or nil
    end
    function Pt.evolve(s, mon, target)
      local D = Gd.rules()
      if not (D and s and mon and target) or Pt.tradeTarget(mon) ~= target then return false end
      return call(Pr().evolve, D, s, mon, { trade = true }) == true and mon.id == target
    end
    function Pt.addExp(s, mon, n)
      local D = Gd.rules()
      n = floor(tonumber(n) or 0)
      if not (D and s and mon and n > 0) or Gd.isEgg(mon) then return 0 end
      local before = Gd.level(mon)
      local d = call(D.personal, D, mon.id, mon.form)
      if not d or before >= 100 then return 0 end
      local total = min((tonumber(mon.exp) or d.exp[before]) + n, d.exp[100])
      while mon.level < 100 and total >= d.exp[mon.level + 1] do
        -- (its evolution waits for a battle; the new moves only while there's room)
        if call(Pr().level, D, s, mon, true) ~= true then break end
        for _, row in ipairs(d.learn) do
          if row.level == mon.level and #mon.moves < 4 then call(Pr().learn, D, mon, row.id) end
        end
      end
      mon.exp = total
      return Gd.level(mon) - before
    end
    function Pt.restat(mon)
      local D = Gd.rules()
      if not (D and mon) or Gd.isEgg(mon) then return end
      local hp = mon.hp
      call(Pr().refresh, D, mon)
      mon.hp = hp
    end
    return Pt
  end
end
