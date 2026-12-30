-- The Mail app's model on HeartGold / SoulSilver: the PC's mailbox (twenty letters) and the letters the party holds,
-- through the engine's own mail (src/core/game4/Mail.lua). The interface: src/mailbox.lua's header.
--
--   Mb = mail(host, Gd)

return function(H, Gd)
  local engine, call = H.engine, Gd.call
  local Mb = {}
  local function Mail() return engine("src.core.game4.Mail") end

  local function rowOf(rec, slot, mon)
    local M, cart, lines = Mail(), Gd.cart(), {}
    for i = 1, 3 do
      local l = rec.messages and call(M.line, cart, rec.messages[i])
      if type(l) == "string" then
        for part in (l .. "\n"):gmatch("([^\n]*)\n") do if part:find("%S") then lines[#lines + 1] = part end end
      end
    end
    local author = tostring(rec.author or "")
    local first = rec.icons and rec.icons[1]
    return {
      rec = rec, slot = slot, mon = mon, monName = mon and Gd.monName(mon) or nil,
      title = Gd.itemName(Gd.key(M.item(rec))), from = author ~= "" and author or "?",
      lines = lines, preview = lines[1] or "", species = first and first.species or 0, design = tonumber(rec.kind) or 0,
    }
  end
  function Mb.inbox(s)
    local out, M = {}, Mail()
    if not (M and s) then return out end
    for slot = 0, M.slots - 1 do
      local rec = call(M.at, Gd.cart(), s, slot)
      if rec then out[#out + 1] = rowOf(rec, slot) end
    end
    return out
  end
  function Mb.held(s)
    local out, M = {}, Mail()
    if not (M and s) then return out end
    for i, mon in ipairs(s.party or {}) do
      local rec = call(M.held, Gd.cart(), mon)
      if rec then out[#out + 1] = rowOf(rec, i, mon) end
    end
    return out
  end
  local function filed(s, row)
    local M = Mail()
    return M and s and row and not row.mon and call(M.at, Gd.cart(), s, row.slot) == row.rec
  end
  -- to the Bag: the stationery back, the words gone (as the game does)
  function Mb.toBag(s, row)
    if not filed(s, row) then return false, "gone" end
    local M = Mail()
    if call(Gd.inventory().add, s, M.item(row.rec), 1) ~= true then return false, "bag_full" end
    M.discard(Gd.cart(), s, row.slot)
    return true
  end
  function Mb.give(s, row, mon)
    if not filed(s, row) or type(mon) ~= "table" or Gd.isEgg(mon) then return false, "gone" end
    if (tonumber(mon.item) or 0) ~= 0 then return false, "holding" end
    local M = Mail()
    M.give(mon, M.discard(Gd.cart(), s, row.slot))
    return true
  end
  function Mb.take(s, row)
    if not (row and row.mon) or not Mail() then return false, "gone" end
    if call(Mail().held, Gd.cart(), row.mon) ~= row.rec then return false, "gone" end
    if call(Mail().send, Gd.cart(), s, row.mon) ~= true then return false, "box_full" end
    return true
  end
  function Mb.party(s)
    local out = {}
    for _, mon in ipairs(s and s.party or {}) do
      local n = tonumber(mon.item) or 0
      out[#out + 1] = { mon = mon, name = Gd.monName(mon), species = mon.species,
                        item = n ~= 0 and Gd.itemName(Gd.key(n)) or nil, held = n ~= 0 }
    end
    return out
  end
  return Mb
end
