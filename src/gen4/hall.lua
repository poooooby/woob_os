-- The Hall of Fame and Oak's PC apps' models on HeartGold / SoulSilver (src/hall.lua's and src/oak.lua's interfaces).
-- The Hall: the teams the save keeps (p.hallOfFame, oldest first, thirty at most). Oak's PC: the National Pokedex's
-- counts, and his rating in WoobOS's own bar only -- the game's words for it are a script's, said at its own PC.
-- Read only.
--
--   Hl = hall(host, Gd)

return function(H, Gd)
  local Hl = {}
  local function teams(s)
    local h = s and s.hallOfFame
    return type(h) == "table" and type(h.teams) == "table" and h.teams or {}, h
  end
  function Hl.count(s) return #teams(s) end
  local function member(rec)
    local sp = tonumber(rec.species)
    local name = Gd.speciesName(sp)
    local nick = tostring(rec.nickname or "")
    local pic = { species = sp, form = rec.form, pid = rec.pid, otId = rec.otId, otSecret = rec.otSecret, gender = rec.gender }
    return { species = sp, level = tonumber(rec.level) or 0, nickname = nick ~= "" and nick or name, name = name,
             gender = Gd.gender(pic), egg = false, sameName = nick == "" or nick:upper() == name:upper(),
             trainerId = (tonumber(rec.otId) or 0) % 65536, picMon = pic }
  end
  function Hl.teams(s)
    local list, h = teams(s)
    local out, newest = {}, math.max(#list, tonumber(h and h.total) or 0)
    for i = #list, 1, -1 do
      local members = {}
      for _, rec in ipairs(type(list[i]) == "table" and list[i].mons or {}) do
        if type(rec) == "table" and Gd.def(rec.species) then members[#members + 1] = member(rec) end
      end
      if #members > 0 then out[#out + 1] = { number = newest - (#list - i), members = members } end
    end
    return out
  end
  function Hl.stop() end
  function Hl.cry(m) if m and not m.egg and Gd.cry then Gd.cry(m.species, m.picMon) end end
  return Hl
end
