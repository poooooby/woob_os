-- The Hall of Fame app's model on Black / White: the League's winners the save keeps (fifteen at most, numbered by the
-- game), and under them the team that first finished the story (`first`), as its PC's Records have it. src/hall.lua's
-- interface. Read only.
--
--   Hl = hall(host, Gd)

return function(H, Gd)
  local Hl = {}
  local function log(s)
    local post = s and s.services and s.services.postgame
    return type(post) == "table" and type(post.hallOfFame) == "table" and post.hallOfFame or {}
  end
  local function first(s)
    local post = s and s.services and s.services.postgame
    return type(post) == "table" and type(post.firstClear) == "table" and post.firstClear or nil
  end
  function Hl.count(s) return #log(s) + (first(s) and 1 or 0) end
  function Hl.teams(s)
    local out, list, one = {}, log(s), first(s)
    for i = #list, one and 0 or 1, -1 do
      local members, team = {}, i > 0 and list[i] or one
      for _, rec in ipairs(team.party or {}) do
        if Gd.def(rec.id) then
          local name = Gd.speciesName(rec.id)
          local nick = type(rec.nickname) == "string" and rec.nickname ~= "" and rec.nickname or nil
          members[#members + 1] = { species = rec.id, level = tonumber(rec.level) or 0, nickname = nick or name, name = name,
            gender = Gd.gender(rec), egg = false, sameName = nick == nil or nick:upper() == name:upper(),
            trainerId = (tonumber(rec.otId) or 0) % 65536, picMon = rec }
        end
      end
      if #members > 0 then out[#out + 1] = { number = tonumber(team.entry) or i, first = i == 0 or nil, members = members } end
    end
    return out
  end
  function Hl.stop() end
  function Hl.cry(m) if m and Gd.cry then Gd.cry(m.species, m.picMon) end end
  return Hl
end
