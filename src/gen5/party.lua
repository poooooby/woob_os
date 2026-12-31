-- The party behind the modern menus' Pokemon screen on Black / White: src/gen4/party.lua's (its header) with this
-- game's menu (its rows from menu/Member.lua, other mods' among them), its field moves and its scripts, run off the
-- screen by src/gen5/offscreen.lua.
--
--   Pt = party(under)(host, Gd, deps)

local STATUS = { 2, 3, 4, 5, 1, 1 }     -- (paralysed, asleep, frozen, burned, poisoned, badly: Gen 4's order)

return function(under)
  return function(H, Gd, deps)
    local T, Os = deps.T, deps.os
    local engine, call = H.engine, Gd.call
    local function Mail() return engine("src.core.game5.Mail") end
    local function isMail(item)
      local M = Mail()
      return item ~= nil and item ~= 0 and M ~= nil and call(M.is, item) == true
    end
    local Pt = under(H, Gd, { T = T, os = Os, bx = deps.bx, battle = deps.battle, log = deps.log, gmax = deps.gmax, own = {
      isMail = isMail,
      status = function(mon) return STATUS[tonumber(mon.status) or 0] or 0 end,
      exp = function(mon, level)
        local d = Gd.rules()
        local own = d and call(d.personal, d, mon.id, mon.form)
        if not (own and own.exp and own.exp[level] and own.exp[level + 1]) then return nil end
        return own.exp[level], own.exp[level + 1], tonumber(mon.exp) or own.exp[level]
      end } })

    -- (under a machine or a stone: whether it's for them)
    function Pt.tag(c, mon)
      local I, g, n = Gd.inventory(), H.game(), Gd.num(c.item)
      local info = I and n and I.info(g.cart, n)
      if not info then return nil end
      if info.machine then
        if Gd.isEgg(mon) then return "party.notAble" end
        for _, m in ipairs(mon.moves) do if m.id == info.machine then return "party.learned" end end
        return call(I.learns, g.cart, mon.id, n) and "party.able" or "party.notAble"
      end
      if info.stone then
        local R = engine("src.core.game5.Progression")
        return not Gd.isEgg(mon) and R and call(R.target, g.battle.data, g.player, mon, { item = n }) and "party.able" or "party.notAble"
      end
      return nil
    end
    -- (a script's own note on each: able to learn from it or not)
    local NOTE = { [137] = "party.able", [138] = "party.notAble" }
    function Pt.choiceTag(c, mon) return NOTE[call(c.note, mon) or 0] end

    -- ------- each one's menu, from the game's own rows
    local WORD = { SUMMARY = "party.act.summary", SWITCH = "party.act.switch", ITEM = "party.act.item", MAIL = "party.act.mail" }
    function Pt.actions(c, i)
      local M, g, rows = engine("src.core.game5.menu.Member"), H.game(), {}
      local mon = c.party[i]
      for _, r in ipairs(M and call(M.rows, g, mon) or {}) do
        if type(r) == "table" then
          local native = r.native or r
          if r.onSelect then rows[#rows + 1] = { act = "HOOK", text = r.label, onSelect = r.onSelect }
          elseif r.move then
            rows[#rows + 1] = { act = "FIELD", fm = true, move = r.move, text = Gd.moveName(r.move) }
          elseif WORD[native.action] and (native.action ~= "SWITCH" or c.party[2]) then
            -- (a mod's own word for one of the game's rows stays)
            local renamed = r.native ~= nil and r.label ~= native.label
            rows[#rows + 1] = { act = native.action, text = renamed and r.label or T(WORD[native.action]) }
          end
        end
      end
      rows[#rows + 1] = { act = "CANCEL", text = T("party.act.cancel") }
      return rows
    end

    function Pt.fieldMove(c, i, _, ui, r)
      local move = r and r.move
      if not (move and c.party[i]) then return ui.back("list") end
      if move == 135 or move == 208 then return Os.share(i, move, ui) end
      local no = Os.refusal(i, move)
      if no then return ui.say(no, function() ui.back("list") end) end
      local mon = c.party[i]
      ui.leave(function(g) engine("src.core.game5.field.Moves").use(g, move, mon, Os.fade) end)
    end
    function Pt.softboiled(c, _, to, ui)
      if Gd.isEgg(c.party[to]) then return H.se("ui.deny") end
      Os.pour(to, ui)
    end

    function Pt.use(c, i, ui) Os.target(i, c.item, ui) end
    function Pt.give(_, i, item, _, ui, after) Os.give(i, item, ui, after) end
    function Pt.take(_, i, ui) Os.take(i, ui) end
    function Pt.takeMail(_, i, ui) Os.mail(i, ui) end
    function Pt.readMail(_, i, ui) Os.read(i, ui) end

    -- (beside a partner: theirs can't be sent out)
    function Pt.ally(c, i) return deps.battle and c.order and deps.battle.partner(c.order[i]) or nil end

    -- ------- choosing a team (the Battle Subway, a tournament): who may go, and the game's words
    function Pt.eligible(c, i)
      local mon = c.party[i]
      if not mon or Gd.isEgg(mon) then return false end
      return c.eligible == nil or call(c.eligible, i, mon) == true
    end
    function Pt.multiActions(c, i, order)
      local rows = {}
      if Pt.eligible(c, i) then
        local inIt = false
        for _, at in ipairs(order or {}) do if at == i then inIt = true end end
        rows[1] = { act = inIt and "NO ENTRY" or "ENTER", text = T(inIt and "party.act.noEntry" or "party.act.enter") }
      end
      rows[#rows + 1] = { act = "SUMMARY", text = T("party.act.summary") }
      rows[#rows + 1] = { act = "CANCEL", text = T("party.act.cancel") }
      return rows
    end
    function Pt.fullText(_, n) return Os.say(92 + n) end
    -- (as the game's: the number it asks for, no two of a kind, no two holding the same)
    function Pt.team(party, list, count)
      if #list ~= count then return Os.say(86 + count) end
      local kinds, items = {}, {}
      for _, at in ipairs(list) do
        local mon = party[at]
        local item = mon.item ~= 0 and mon.item or nil
        if kinds[mon.id] then return Os.say(144) end
        if item and items[item] then return Os.say(145) end
        kinds[mon.id] = true
        if item then items[item] = true end
      end
      return nil
    end
    return Pt
  end
end
