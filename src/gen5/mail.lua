-- The Mail app's model on Black / White: the PC's mailbox (twenty letters, s.mailbox, packed) and the ones the party
-- holds. A letter is up to three sentences with words put in them, and a word at its end (src/core/game5/Mail.lua). The
-- interface: src/mailbox.lua's header.
--
--   Mb = mail(host, Gd)

return function(H, Gd)
  local engine, call = H.engine, Gd.call
  local Mb = {}
  local function Mail() return engine("src.core.game5.Mail") end

  local function linesOf(rec)
    local Ph, g, out = engine("src.core.game5.script.Phrases"), H.game(), {}
    local text = g and g.text
    if not (Ph and text) then return out end
    local blank = Ph.blank or 0xffff
    local function word(id) return id ~= blank and call(Ph.word, text, id) or "" end
    for _, l in ipairs(rec.lines or {}) do
      local said = l[2] ~= blank and call(Ph.sentence, text, l[1], l[2])
      if type(said) == "string" then
        said = said:gsub("{011c:(%d)}", function(at) return word(l[3 + tonumber(at)] or blank) end):gsub("{%x+:%d+}", "")
        for part in (said .. "\n"):gmatch("([^\n]*)\n") do if part:find("%S") then out[#out + 1] = part end end
      end
    end
    local last = word(rec.word or blank)
    if last ~= "" then out[#out + 1] = last end
    return out
  end
  local function rowOf(rec, slot, mon)
    local lines, author = linesOf(rec), tostring(rec.author or "")
    return { rec = rec, slot = slot, mon = mon, monName = mon and Gd.monName(mon) or nil,
             title = Gd.itemName(Gd.key(Mail().item(rec))), from = author ~= "" and author or "?",
             lines = lines, preview = lines[1] or "", species = 0, design = tonumber(rec.kind) or 0 }
  end
  function Mb.inbox(s)
    local out = {}
    if Mail() then for slot, rec in ipairs(s and s.mailbox or {}) do out[slot] = rowOf(rec, slot) end end
    return out
  end
  function Mb.held(s)
    local out, M = {}, Mail()
    for i, mon in ipairs(M and s and s.party or {}) do
      local rec = call(M.held, mon)
      if rec then out[#out + 1] = rowOf(rec, i, mon) end
    end
    return out
  end
  local function filed(s, row)
    return Mail() and s and row and not row.mon and s.mailbox and s.mailbox[row.slot] == row.rec
  end
  local function discard(s, row)
    local rec = table.remove(s.mailbox, row.slot)
    if #s.mailbox == 0 then s.mailbox = nil end
    return rec
  end
  -- to the Bag: the stationery back, the words gone (as the game does)
  function Mb.toBag(s, row)
    if not filed(s, row) then return false, "gone" end
    if call(Gd.inventory().add, s, Mail().item(row.rec), 1) ~= true then return false, "bag_full" end
    discard(s, row)
    return true
  end
  function Mb.give(s, row, mon)
    if not filed(s, row) or type(mon) ~= "table" or Gd.isEgg(mon) then return false, "gone" end
    if (tonumber(mon.item) or 0) ~= 0 then return false, "holding" end
    Mail().give(mon, discard(s, row))
    return true
  end
  function Mb.take(s, row)
    local M = Mail()
    if not (M and s and row and row.mon and M.is(row.mon.item)) then return false, "gone" end
    if call(M.store, s, row.mon) ~= true then return false, "box_full" end
    return true
  end
  function Mb.party(s)
    local out = {}
    for _, mon in ipairs(s and s.party or {}) do
      local n = tonumber(mon.item) or 0
      out[#out + 1] = { mon = mon, name = Gd.monName(mon), species = Gd.spOf(mon),
                        item = n ~= 0 and Gd.itemName(Gd.key(n)) or nil, held = n ~= 0 }
    end
    return out
  end
  return Mb
end
