-- The Hall of Fame app's model on Black / White: the League's winners the save keeps (fifteen at most, numbered by the
-- game). src/hall.lua's interface. Read only.
--
--   Hl = hall(host, Gd)

return function(H, Gd)
  local Hl = {}
  local function log(s)
    local post = s and s.services and s.services.postgame
    return type(post) == "table" and type(post.hallOfFame) == "table" and post.hallOfFame or {}
  end
  function Hl.count(s) return #log(s) end
  function Hl.teams(s)
    local out, list = {}, log(s)
    for i = #list, 1, -1 do
      local members = {}
      for _, rec in ipairs(list[i].party or {}) do
        if Gd.def(rec.id) then
          local name = Gd.speciesName(rec.id)
          local nick = type(rec.nickname) == "string" and rec.nickname ~= "" and rec.nickname or nil
          members[#members + 1] = { species = rec.id, level = tonumber(rec.level) or 0, nickname = nick or name, name = name,
            gender = Gd.gender(rec), egg = false, sameName = nick == nil or nick:upper() == name:upper(),
            trainerId = (tonumber(rec.otId) or 0) % 65536, picMon = rec }
        end
      end
      if #members > 0 then out[#out + 1] = { number = tonumber(list[i].entry) or i, members = members } end
    end
    return out
  end
  function Hl.stop() end
  function Hl.cry(m) if m and Gd.cry then Gd.cry(m.species, m.picMon) end end
  return Hl
end
